-- Whisper queue, invites, cooldowns and daily limits.
local _, addon = ...

local queue = {}
local inviteQueue = {}
local sendTimes = {}
local lastSent = -100
local queueFrame
local pendingAccepted = {}

local function clearList(list)
    for index = #list, 1, -1 do
        list[index] = nil
    end
end

local function sendWhisper(text, target)
    local sender = (type(C_ChatInfo) == "table" and C_ChatInfo.SendChatMessage) or SendChatMessage
    if type(sender) ~= "function" then
        return false, "SendChatMessage is not available"
    end
    local ok, err = pcall(sender, text, "WHISPER", nil, target)
    return ok, err
end

local function inCombat()
    return type(InCombatLockdown) == "function" and InCombatLockdown()
end

local function ensureQueueFrame()
    if queueFrame or type(CreateFrame) ~= "function" then
        return
    end
    queueFrame = CreateFrame("Frame")
    queueFrame:SetScript("OnUpdate", function(self, elapsed)
        self.elapsed = (self.elapsed or 0) + elapsed
        if self.elapsed < 0.5 then
            return
        end
        self.elapsed = 0
        addon.FlushQueue()
    end)
end

function addon.InvitePlayer(player)
    if type(player) ~= "string" or player == "" then
        return false
    end
    if type(C_PartyInfo) == "table" and type(C_PartyInfo.InviteUnit) == "function" then
        local ok = pcall(C_PartyInfo.InviteUnit, player)
        if ok then
            return true
        end
    end
    if type(InviteUnit) == "function" then
        return pcall(InviteUnit, player)
    end
    return false
end

function addon.IsPlayerInGroup(name)
    local key = addon.PlayerKey(name)
    if key == "" then
        return false
    end
    if type(UnitName) == "function" then
        if addon.PlayerKey(UnitName("player") or "") == key then
            return true
        end
        local party = type(GetNumPartyMembers) == "function" and GetNumPartyMembers() or 0
        for index = 1, party do
            if addon.PlayerKey(UnitName("party" .. index) or "") == key then
                return true
            end
        end
        local raid = type(GetNumRaidMembers) == "function" and GetNumRaidMembers() or 0
        for index = 1, raid do
            if addon.PlayerKey(UnitName("raid" .. index) or "") == key then
                return true
            end
        end
    end
    return false
end

function addon.BuildMessage(service, player)
    return addon.Format(addon.GetMessage(service), {
        player = addon.ShortName(player),
        service = addon.ServiceName(service),
        price = addon.GetPrice(service),
    })
end

-- Answers one request. opts.test keeps everything local (used by /tb test).
function addon.Respond(service, player, opts)
    opts = opts or {}
    local L = addon.L

    if not service then
        addon.Print(L.testNoService)
        return false
    end

    local canOffer, reason = addon.CanOffer(service)
    if not canOffer then
        addon.Print(L.testCannot:format(L[reason] or reason))
        return false
    end

    local requesterInGroup = addon.IsPlayerInGroup(player)
    if not opts.test then
        if addon.IsBlacklisted(player) then
            addon.Print(L.blacklisted:format(addon.ShortName(player)))
            return false
        end

        local grouped = type(IsInGroup) == "function" and IsInGroup()
        if addon.db.skipIfGrouped and grouped and not requesterInGroup then
            addon.Print(L.alreadyGroup:format(addon.ShortName(player)))
            return false
        end

        if addon.IsOnCooldown(player) then
            addon.Print(L.cooldown:format(addon.ShortName(player)))
            return false
        end

        if not addon.CanContactToday() then
            if not addon.db.stats.dayLimitNotified then
                addon.db.stats.dayLimitNotified = true
                addon.Print(L.perDayReached:format(addon.db.limits.perDay or 200))
            end
            return false
        end
    end

    local message = addon.BuildMessage(service, player)

    -- A real client was found and you can serve: beep so you never miss it.
    -- /tb test stays silent; /tb sound test plays on demand.
    if not opts.test then
        addon.PlayAlert()
        addon.MarkAnswered(player)
        addon.hudLastService = ("%s -> %s"):format(addon.ServiceName(service), addon.ShortName(player))
        addon.RefreshHUD()
    end

    if addon.db.dryRun or opts.test then
        addon.Print(L.testMatch:format(addon.ServiceName(service), service.id))
        addon.Print("  " .. message)
        addon.Print("  " .. L.testDry)
        return true
    end

    addon.QueueWhisper(message, player, addon.ServiceName(service), {
        serviceID = service.id,
        invite = addon.db.invite and not requesterInGroup,
    })
    return true
end

function addon.QueueWhisper(text, target, serviceName, options)
    options = options or {}
    ensureQueueFrame()
    table.insert(queue, {
        text = text,
        target = target,
        serviceName = serviceName,
        serviceID = options.serviceID,
        invite = options.invite and true or false,
        record = options.record ~= false,
        attempts = 0,
        notBefore = 0,
        expires = addon.Now() + 120,
    })
    addon.FlushQueue()
end

function addon.PendingContacts()
    local count = 0
    for _, item in ipairs(queue) do
        if item.record then
            count = count + 1
        end
    end
    return count
end

function addon.QueueInvite(target, serviceName)
    if not addon.db.invite then
        return
    end
    table.insert(inviteQueue, {
        target = target,
        serviceName = serviceName,
        attempts = 0,
        notBefore = 0,
        expires = addon.Now() + 60,
    })
    addon.FlushQueue()
end

local function drainQueue()
    if #queue == 0 then
        return
    end
    if not addon.db or not addon.db.enabled or addon.db.dryRun then
        clearList(queue)
        return
    end
    if inCombat() then
        return
    end

    local now = addon.Now()
    if now - lastSent < 2 then
        return
    end

    local perMinute = addon.db.limits.perMinute or 8
    local recent = {}
    for _, stamp in ipairs(sendTimes) do
        if now - stamp < 60 then
            table.insert(recent, stamp)
        end
    end
    sendTimes = recent
    if #sendTimes >= perMinute then
        return
    end

    local chosen
    for index, item in ipairs(queue) do
        if now >= (item.notBefore or 0) then
            chosen = index
            break
        end
    end
    if not chosen then
        return
    end

    local item = table.remove(queue, chosen)
    if now > (item.expires or now) then
        addon.Print(addon.L.queueExpired:format(addon.ShortName(item.target)))
        return
    end
    if addon.IsBlacklisted(item.target) then
        return
    end

    local ok = sendWhisper(item.text, item.target)
    lastSent = now
    table.insert(sendTimes, now)

    if ok then
        if item.record then
            addon.RecordContact(item.target, item.serviceID and addon.servicesByID[item.serviceID] or nil)
            addon.db.stats.contacts = (addon.db.stats.contacts or 0) + 1
            addon.db.stats.dayContacts = (addon.db.stats.dayContacts or 0) + 1
            addon.db.stats.byService = addon.db.stats.byService or {}
            if item.serviceID then
                addon.db.stats.byService[item.serviceID] = (addon.db.stats.byService[item.serviceID] or 0) + 1
            end
        end
        addon.Print(addon.L.whisperSent:format(addon.ShortName(item.target), item.serviceName or "?"))
        addon.RefreshHUD()
        if item.invite then
            addon.QueueInvite(item.target, item.serviceName)
        end
    else
        item.attempts = (item.attempts or 0) + 1
        if item.attempts < 3 then
            item.notBefore = now + 5 * item.attempts
            table.insert(queue, item)
            addon.Print(addon.L.whisperRetry:format(addon.ShortName(item.target)))
        else
            addon.Print(addon.L.whisperFailed:format(addon.ShortName(item.target), item.attempts))
            -- Do not leave a dead cooldown behind: the player may whisper again.
            local key = addon.PlayerKey(item.target)
            addon.db.cooldowns[key] = nil
        end
    end
end

local function drainInvites()
    if #inviteQueue == 0 then
        return
    end
    if not addon.db or not addon.db.invite then
        clearList(inviteQueue)
        return
    end
    if inCombat() then
        return
    end

    local now = addon.Now()
    local chosen
    for index, item in ipairs(inviteQueue) do
        if now >= (item.notBefore or 0) then
            chosen = index
            break
        end
    end
    if not chosen then
        return
    end

    local item = table.remove(inviteQueue, chosen)
    if now > (item.expires or now) then
        return
    end
    if addon.IsPlayerInGroup(item.target) then
        return
    end

    if addon.InvitePlayer(item.target) then
        addon.Print(addon.L.inviteSent:format(addon.ShortName(item.target)))
        pendingAccepted[addon.PlayerKey(item.target)] = {
            at = addon.Epoch(),
            counted = false,
        }
    else
        item.attempts = (item.attempts or 0) + 1
        if item.attempts < 3 then
            item.notBefore = now + 2 * item.attempts
            table.insert(inviteQueue, item)
            addon.Print(addon.L.inviteRetry:format(addon.ShortName(item.target)))
        else
            addon.Print(addon.L.inviteFailed:format(addon.ShortName(item.target)))
        end
    end
end

function addon.FlushQueue()
    drainQueue()
    drainInvites()
end

function addon.CheckAcceptedInvites()
    local now = addon.Epoch()
    for key, entry in pairs(pendingAccepted) do
        if addon.IsPlayerInGroup(key) then
            if not entry.counted then
                entry.counted = true
                addon.db.stats.accepted = (addon.db.stats.accepted or 0) + 1
            end
            pendingAccepted[key] = nil
        elseif now - entry.at > 120 then
            pendingAccepted[key] = nil
        end
    end
end
