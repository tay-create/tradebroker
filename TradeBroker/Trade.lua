-- Trade completion, tip confirmation and the thank-you whisper.
--
-- The client reports a finished trade through UI_INFO_MESSAGE /
-- ERR_TRADE_COMPLETE; TRADE_CLOSED alone also fires when a trade is cancelled.
-- The completion message can arrive after the window closed, so the closing
-- trade is kept for a short while and the money is checked a few times.
local _, addon = ...

local trade
local lastClosed
local pendingThanks = {}

local function isSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value) or false
end

local function safeNumber(call)
    if type(call) ~= "function" then
        return 0
    end
    local ok, value = pcall(call)
    if not ok or isSecret(value) then
        return 0
    end
    return tonumber(value) or 0
end

local function getMoney()
    return safeNumber(GetMoney)
end

local function getTargetMoney()
    return safeNumber(GetTargetTradeMoney)
end

local function tradePartner()
    local name, realm

    -- The trade window is the source of truth for a player-to-player trade.
    if TradeFrameRecipientNameText and type(TradeFrameRecipientNameText.GetText) == "function" then
        local ok, text = pcall(TradeFrameRecipientNameText.GetText, TradeFrameRecipientNameText)
        if ok and type(text) == "string" and text ~= "" and not isSecret(text) then
            name = text
        end
    end

    if type(UnitName) == "function" then
        local ok, unitName, unitRealm = pcall(UnitName, "NPC")
        if ok and type(unitName) == "string" and unitName ~= "" and not isSecret(unitName) then
            if not name then
                name = unitName
            end
            if addon.ShortName(name) == addon.ShortName(unitName) then
                realm = unitRealm
            end
        end
    end

    return name, realm
end

local function fullName(name, realm)
    if type(name) ~= "string" or name == "" then
        return name
    end
    if realm and realm ~= "" and not name:find("-", 1, true) then
        return name .. "-" .. realm
    end
    return name
end

function addon.TradeReset()
    trade = nil
    lastClosed = nil
    pendingThanks = {}
end

-- The money of a completed trade can arrive just after the window closes, so
-- check it a few times instead of trusting a single read. Every check is
-- idempotent: once the tip is confirmed, later calls return.
local function scheduleTipChecks()
    for _, delay in ipairs({ 0.6, 1.5, 3, 4 }) do
        addon.After(delay, function()
            addon.ResolveTip("money check", delay >= 4)
        end)
    end
end

-- Called by tests and by the event frame.
function addon.TradeOnEvent(event, ...)
    if event == "TRADE_SHOW" then
        -- A new trade starts: if the previous tip is still waiting for its
        -- money check, resolve it now and never mix both trades' gold.
        if lastClosed and not lastClosed.done then
            addon.ResolveTip("new trade", false)
        end
        lastClosed = nil
        local name, realm = tradePartner()
        if not name or name == "" then
            return
        end
        trade = {
            name = addon.ShortName(name),
            fullName = fullName(name, realm),
            startMoney = getMoney(),
            offered = 0,
            handled = false,
        }
        return
    end

    if event == "TRADE_MONEY_CHANGED" or event == "TRADE_ACCEPT_UPDATE" then
        if trade then
            trade.offered = getTargetMoney()
        end
        return
    end

    if event == "UI_INFO_MESSAGE" then
        local first, second = ...
        local message = (type(second) == "string" and second) or (type(first) == "string" and first) or nil
        if not message or isSecret(message) then
            return
        end
        local complete = _G.ERR_TRADE_COMPLETE or "Trade complete."
        if message == complete then
            addon.CompleteTrade("completion message")
        end
        return
    end

    if event == "TRADE_CLOSED" then
        local closing = trade
        trade = nil
        if not closing then
            return
        end
        if not closing.handled then
            lastClosed = {
                name = closing.name,
                fullName = closing.fullName,
                startMoney = closing.startMoney,
                offered = closing.offered or 0,
                at = addon.Now(),
                done = false,
                polled = false,
            }
            if (closing.offered or 0) > 0 then
                scheduleTipChecks()
            end
        end
        return
    end

    if event == "PLAYER_MONEY" then
        addon.ResolveTip("money change")
        return
    end

    if event == "PLAYER_LEAVING_WORLD" or event == "PLAYER_LOGOUT" then
        addon.TradeReset()
    end
end

function addon.CompleteTrade(why)
    local info = trade
    if not info then
        if lastClosed and (addon.Now() - lastClosed.at) < 15 then
            info = lastClosed
        end
        if not info then
            return
        end
    end

    if info == lastClosed then
        if info.completed then
            return
        end
        info.completed = true
    else
        if info.handled then
            return
        end
        info.handled = true
    end

    local short = addon.ShortName(info.name or "?")
    local served, serviceID = addon.WasServed(info.name, 10)
    local offered = info.offered or 0
    if offered <= 0 and info == trade then
        -- Some clients only fire TRADE_MONEY_CHANGED before the completion
        -- message; read the window once more so the tip is not lost.
        offered = getTargetMoney()
        info.offered = offered
    end

    if not served then
        -- A sale, a transmute, a trade with a friend: not a broker customer.
        if offered > 0 then
            addon.Print(addon.L.thanksNotServed:format(short))
        end
        return
    end

    -- Money can be confirmed before the completion message arrives. Count the
    -- trade only once, no matter which signal comes first.
    if not info.counted then
        addon.db.stats.trades = (addon.db.stats.trades or 0) + 1
        addon.db.stats.tradesByService = addon.db.stats.tradesByService or {}
        if serviceID then
            addon.db.stats.tradesByService[serviceID] = (addon.db.stats.tradesByService[serviceID] or 0) + 1
        end
        info.counted = true
        addon.Print(addon.L.tradeComplete:format(short))
    end
    info.serviceID = serviceID

    if offered <= 0 then
        addon.Print(addon.L.tradeNoTip:format(short))
        return
    end

    if info ~= lastClosed then
        lastClosed = {
            name = info.name,
            fullName = info.fullName,
            startMoney = info.startMoney,
            offered = offered,
            at = addon.Now(),
            done = false,
            polled = false,
            completed = true,
            counted = true,
        }
        scheduleTipChecks()
    end
    lastClosed.serviceID = serviceID
    addon.ResolveTip(why, false)
end

function addon.ResolveTip(why, final)
    local info = lastClosed
    if not info or info.done then
        return
    end
    if (addon.Now() - info.at) > 15 then
        return
    end
    if (info.offered or 0) <= 0 then
        info.done = true
        return
    end

    -- Only a recent customer can tip. A random trade with gold is a sale.
    local served, serviceID = addon.WasServed(info.name, 10)
    if not served then
        info.done = true
        return
    end
    info.serviceID = serviceID

    local nowMoney = getMoney()
    if nowMoney >= (info.startMoney or 0) + (info.offered or 0) then
        info.done = true
        -- The completion message is the normal path and already counted the
        -- trade. Without it (the client skipped UI_INFO_MESSAGE), count the
        -- trade here so the statistics still match the tips.
        if not info.counted then
            info.counted = true
            addon.db.stats.trades = (addon.db.stats.trades or 0) + 1
            addon.db.stats.tradesByService = addon.db.stats.tradesByService or {}
            if info.serviceID then
                addon.db.stats.tradesByService[info.serviceID] =
                    (addon.db.stats.tradesByService[info.serviceID] or 0) + 1
            end
        end
        addon.ConfirmTip(info, info.offered or 0)
    elseif final and not info.polled then
        info.polled = true
        if addon.db.debug then
            addon.Print(addon.L.tipNotConfirmed:format(addon.ShortName(info.name or "?")))
        end
    end
end

function addon.ConfirmTip(info, tip)
    local stats = addon.db.stats
    stats.tips = (stats.tips or 0) + tip
    stats.tipCount = (stats.tipCount or 0) + 1
    addon.Print(addon.L.tipReceived:format(addon.ShortName(info.name or "?"), addon.MoneyString(tip)))
    addon.RefreshHUD()
    addon.ScheduleThanks(info, tip)
end

function addon.ScheduleThanks(info, tip)
    if not addon.db.tipThanks then
        return
    end
    local key = addon.PlayerKey(info.name)
    if key == "" then
        return
    end

    local entry = pendingThanks[key]
    if not entry then
        entry = {
            name = addon.ShortName(info.name),
            fullName = info.fullName or info.name,
            serviceID = info.serviceID,
            tip = 0,
            token = 0,
        }
        pendingThanks[key] = entry
    end
    entry.tip = entry.tip + tip
    entry.serviceID = info.serviceID or entry.serviceID
    entry.token = entry.token + 1
    local token = entry.token

    -- The money of a trade can arrive a moment after the window closes; five
    -- seconds is the same minimum the tested addons use. A second tip from the
    -- same customer restarts the wait and is thanked once.
    addon.After(5, function()
        local current = pendingThanks[key]
        if not current or current.token ~= token then
            return
        end
        addon.SendThanks(key)
    end)
end

function addon.SendThanks(key)
    local entry = pendingThanks[key]
    if not entry then
        return
    end
    pendingThanks[key] = nil

    if not addon.db.tipThanks then
        return
    end

    local service = entry.serviceID and addon.servicesByID[entry.serviceID] or nil
    local text = addon.BuildThanksMessage(entry.name, service, entry.tip)
    if not text or text == "" then
        return
    end

    if addon.db.dryRun then
        addon.Print(addon.L.thanksDry:format(entry.name, addon.MoneyString(entry.tip)))
        return
    end

    addon.QueueWhisper(text, entry.fullName or entry.name, "tip", {
        invite = false,
        record = false,
    })
    addon.Print(addon.L.thanksQueued:format(entry.name))
end

function addon.SimulateTip(gold)
    local amount = math.floor((tonumber(gold) or 0) * 10000 + 0.5)
    if amount <= 0 then
        return false
    end
    local name = (UnitName and UnitName("player")) or "Tester"
    local text = addon.BuildThanksMessage(name, nil, amount)
    addon.Print(addon.L.tipTest:format(addon.ShortName(name), addon.MoneyString(amount), text))
    return true
end

-- Event frame -----------------------------------------------------------------

local function registerEvents(frame)
    local events = {
        "TRADE_SHOW",
        "TRADE_MONEY_CHANGED",
        "TRADE_ACCEPT_UPDATE",
        "TRADE_CLOSED",
        "UI_INFO_MESSAGE",
        "PLAYER_MONEY",
        "PLAYER_LEAVING_WORLD",
        "PLAYER_LOGOUT",
    }
    for _, event in ipairs(events) do
        pcall(frame.RegisterEvent, frame, event)
    end
end

if type(CreateFrame) == "function" then
    local frame = CreateFrame("Frame")
    frame:SetScript("OnEvent", function(_, event, ...)
        addon.TradeOnEvent(event, ...)
    end)
    registerEvents(frame)
end
