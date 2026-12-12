-- Whisper queue, cooldowns and invites.
local _, addon = ...

local queue = {}
local sendTimes = {}
local lastAnswered = {}
local queueFrame

local function sendNow(text, target)
    if type(SendChatMessage) ~= "function" then
        return false
    end
    local ok = pcall(SendChatMessage, text, "WHISPER", nil, target)
    return ok
end

local function drainQueue()
    if #queue == 0 then
        return
    end
    local now = GetTime()
    if now - (sendTimes.last or 0) < 2 then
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

    local message = table.remove(queue, 1)
    if message then
        table.insert(sendTimes, now)
        sendTimes.last = now
        if sendNow(message.text, message.target) then
            addon.Print(addon.L.whisperSent:format(message.target, message.serviceName))
        else
            addon.Print(addon.L.whisperQueued:format(message.target))
        end
    end
end

local function ensureQueueFrame()
    if queueFrame then
        return
    end
    queueFrame = CreateFrame("Frame")
    queueFrame:SetScript("OnUpdate", function(self, elapsed)
        self.elapsed = (self.elapsed or 0) + elapsed
        if self.elapsed < 0.5 then
            return
        end
        self.elapsed = 0
        drainQueue()
    end)
end

function addon.QueueWhisper(text, target, serviceName)
    ensureQueueFrame()
    table.insert(queue, { text = text, target = target, serviceName = serviceName })
end

function addon.IsOnCooldown(player)
    local key = string.lower(player or "")
    if key == "" then
        return false
    end
    local minutes = addon.db.limits.perPlayerMinutes or 10
    local last = lastAnswered[key]
    if last and (GetTime() - last) < minutes * 60 then
        return true
    end
    lastAnswered[key] = GetTime()
    return false
end

function addon.BuildMessage(service, player)
    local settings = addon.db.services[service.id]
    local template = settings and settings.message
    if not template or template == "" then
        template = addon.L.whisperTemplate
    end
    return addon.Format(template, {
        player = player,
        service = addon.ServiceName(service),
        price = addon.GetPrice(service),
    })
end

function addon.InvitePlayer(player)
    local ok = false
    if type(InviteUnit) == "function" then
        ok = pcall(InviteUnit, player)
    end
    if not ok and type(C_PartyInfo) == "table" and type(C_PartyInfo.InviteUnit) == "function" then
        ok = pcall(C_PartyInfo.InviteUnit, player)
    end
    return ok
end

-- Answers one request. opts.test keeps everything local (used by /tb test).
function addon.Respond(service, player, opts)
    opts = opts or {}
    local L = addon.L

    local canOffer, reason = addon.CanOffer(service)
    if not canOffer then
        addon.Print(L.testCannot:format(L[reason] or reason))
        return false
    end

    if addon.db.skipIfGrouped and IsInGroup and IsInGroup() and not opts.test then
        addon.Print(L.alreadyGroup:format(player))
        return false
    end

    if not opts.test and addon.IsOnCooldown(player) then
        addon.Print(L.cooldown:format(player))
        return false
    end

    local message = addon.BuildMessage(service, player)

    -- A real client was found and you can serve: beep so you never miss it.
    -- /tb test stays silent; /tb sound test plays on demand.
    if not opts.test then
        addon.PlayAlert()
    end

    if addon.db.dryRun or opts.test then
        addon.Print(L.testMatch:format(addon.ServiceName(service), service.id))
        addon.Print("  " .. message)
        addon.Print("  " .. L.testDry)
        return true
    end

    addon.QueueWhisper(message, player, addon.ServiceName(service))

    if addon.db.invite then
        if addon.InvitePlayer(player) then
            addon.Print(L.inviteSent:format(player))
        else
            addon.Print(L.inviteFailed:format(player))
        end
    end

    addon.db.stats.contacts = (addon.db.stats.contacts or 0) + 1
    addon.db.stats.byService[service.id] = (addon.db.stats.byService[service.id] or 0) + 1
    return true
end
