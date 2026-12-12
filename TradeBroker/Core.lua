-- TradeBroker core: events, slash commands and the channel listener.
local addonName, addon = ...

local L = addon.L

function addon.Print(message)
    print("|cff4ea3ffTradeBroker:|r " .. tostring(message))
end

local function isSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value) or false
end

local function safeRegister(frame, event)
    if not event then
        return
    end
    pcall(frame.RegisterEvent, frame, event)
end

local eventFrame = CreateFrame("Frame")

local function onChannelMessage(message, player, channelName, channelIndex)
    if not addon.db or not addon.db.enabled then
        return
    end
    if not message or not player then
        return
    end
    if isSecret(message) or isSecret(player) then
        return
    end
    local myName = UnitName and UnitName("player") or nil
    if myName and addon.PlayerKey(player) == addon.PlayerKey(myName) then
        return
    end
    if not addon.IsWatchedChannel(channelName, channelIndex) then
        return
    end

    local result = addon.Classify(message)
    if not result.request or result.sell then
        return
    end

    local service = addon.BestOfferable(result)
    if not service then
        return
    end

    addon.Respond(service, player)
end

eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        local name = ...
        if name ~= addonName then
            return
        end
        addon.InitDB()
        addon.RefreshProfessions()
        addon.RefreshSpellbook()
        addon.RefreshChannels()
        return
    end

    if event == "PLAYER_LOGIN" then
        addon.RefreshProfessions()
        addon.RefreshSpellbook()
        addon.RefreshChannels()
        addon.ResetDaily()
        if addon.RefreshHUD then
            addon.RefreshHUD()
        end
        if addon.db.lastSeenVersion ~= addon.version then
            addon.db.lastSeenVersion = addon.version
            addon.Print(L.loaded:format(addon.version))
        end
        return
    end

    if event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_ENTERING_WORLD"
        or event == "CHANNEL_COUNT_UPDATE" or event == "CHANNEL_UI_UPDATE" then
        addon.RefreshChannels()
        return
    end

    if event == "CHAT_MSG_CHANNEL" then
        local message, player, _, channelName, _, _, _, channelIndex, _, channelBase = ...
        onChannelMessage(message, player, channelName or channelBase, channelIndex)
        return
    end

    if event == "GROUP_ROSTER_UPDATE" then
        addon.CheckAcceptedInvites()
        return
    end

    if event == "PLAYER_REGEN_ENABLED" then
        addon.FlushQueue()
        return
    end

    if event == "SPELLS_CHANGED" or event == "SKILL_LINES_CHANGED" or event == "PLAYER_LEVEL_UP" then
        addon.RefreshProfessions()
        addon.RefreshSpellbook()
    end
end)

for _, event in ipairs({
    "ADDON_LOADED",
    "PLAYER_LOGIN",
    "PLAYER_ENTERING_WORLD",
    "ZONE_CHANGED_NEW_AREA",
    "CHANNEL_COUNT_UPDATE",
    "CHANNEL_UI_UPDATE",
    "CHAT_MSG_CHANNEL",
    "GROUP_ROSTER_UPDATE",
    "PLAYER_REGEN_ENABLED",
    "SPELLS_CHANGED",
    "SKILL_LINES_CHANGED",
    "PLAYER_LEVEL_UP",
}) do
    safeRegister(eventFrame, event)
end

-- Slash commands -------------------------------------------------------------

local function printHelp()
    addon.Print(L.helpHeader)
    addon.Print(L.helpOn)
    addon.Print(L.helpStatus)
    addon.Print(L.helpDry)
    addon.Print(L.helpSound)
    addon.Print(L.helpSoundVolume)
    addon.Print(L.helpTips)
    addon.Print(L.helpTipsTest)
    addon.Print(L.helpTipsMsg)
    addon.Print(L.helpPrice)
    addon.Print(L.helpMsg)
    addon.Print(L.helpServices)
    addon.Print(L.helpService)
    addon.Print(L.helpInvite)
    addon.Print(L.helpBlacklist)
    addon.Print(L.helpStats)
    addon.Print(L.helpChannels)
    addon.Print(L.helpChannel)
    addon.Print(L.helpUI)
    addon.Print(L.helpHUD)
    addon.Print(L.helpTest)
    addon.Print(L.helpDump)
    addon.Print(L.helpDumpSpells)
    addon.Print(L.helpHelp)
end

local function printStatus()
    addon.ResetDaily()
    addon.Print(addon.db.enabled and L.statusOn or L.statusOff)
    addon.Print(addon.db.dryRun and L.statusDry or L.statusLive)
    if addon.db.channel.forced then
        addon.Print(L.channelForcedNumber:format(tonumber(addon.db.channel.forced) or 0))
    elseif addon.activeChannelName then
        addon.Print(L.statusChannel:format(addon.activeChannelName))
    else
        addon.Print(L.statusChannelNone)
    end
    local limits = addon.db.limits
    addon.Print(L.statusLimits:format(limits.perPlayerMinutes, limits.perMinute, limits.perDay))
    addon.Print(L.statusPerDay:format(addon.db.stats.dayContacts or 0, limits.perDay or 200))
    addon.Print(addon.db.tipThanks and L.statusTipsOn or L.statusTipsOff)
    local blacklisted = #addon.BlacklistList()
    if blacklisted > 0 then
        addon.Print(L.statusBlacklist:format(blacklisted))
    end
    if addon.db.sound and addon.db.sound.enabled then
        addon.Print(L.statusSoundOn:format(addon.SoundPresetName(), addon.SoundVolume()))
    else
        addon.Print(L.statusSoundOff)
    end
end

local function printChannels()
    addon.RefreshChannels()
    addon.Print(L.channelHeader)
    if not addon.joinedChannels or #addon.joinedChannels == 0 then
        addon.Print(L.channelNone)
        return
    end
    for _, channel in ipairs(addon.joinedChannels) do
        local suffix = channel.trade and L.channelTrade or ""
        addon.Print(L.channelRow:format(tonumber(channel.id) or 0, channel.name, suffix))
    end
    if addon.db.channel.forced then
        addon.Print(L.channelForcedNumber:format(tonumber(addon.db.channel.forced) or 0))
    else
        addon.Print(L.channelAuto)
    end
end

local function printSounds()
    addon.Print(L.soundListHeader)
    local current = addon.SoundPresetName()
    for _, key in ipairs(addon.soundPresetOrder) do
        local suffix = (current == key) and L.soundCurrent or ""
        addon.Print(L.soundListRow:format(key, addon.SoundFileFor(key, 100), suffix))
    end
    if addon.db.sound.file and addon.db.sound.file ~= "" then
        addon.Print(L.soundListRow:format("custom", addon.db.sound.file, L.soundCurrent))
    end
    addon.Print(L.soundVolumeCurrent:format(addon.SoundVolume()))
    if addon.SoundVolume() == 0 then
        addon.Print(L.soundMuted)
    end
end

local function printDump()
    local name = UnitName and UnitName("player") or "?"
    local class = addon.PlayerClass() or "?"
    local level = UnitLevel and UnitLevel("player") or 0
    addon.Print(L.dumpHeader:format(name, class, level))

    addon.RefreshProfessions()
    addon.Print(L.dumpProfessions)
    local any = false
    for key, profession in pairs(addon.professions or {}) do
        any = true
        addon.Print(("  %s (%s) %d/%d"):format(key, profession.name, profession.rank, profession.maxRank))
    end
    if not any then
        addon.Print(L.dumpNoProfession)
    end

    addon.Print(L.dumpServices)
    local offered = addon.OfferedServices()
    if #offered == 0 then
        addon.Print(L.dumpNone)
        return
    end
    for _, service in ipairs(offered) do
        addon.Print(L.dumpLine:format(service.id, addon.ServiceName(service)))
    end
end

local function resolveService(token)
    if type(token) ~= "string" or token == "" then
        return nil
    end
    local exact = addon.servicesByID[token]
    if exact then
        return exact
    end

    local key = addon.Normalize(token)
    local best, bestScore
    for _, service in ipairs(addon.services) do
        local names = { service.id, service.name }
        if service.namePT then
            table.insert(names, service.namePT)
        end
        if service.nameES then
            table.insert(names, service.nameES)
        end
        for _, cue in ipairs(service.normalizedCues) do
            table.insert(names, cue)
        end
        for _, name in ipairs(names) do
            if type(name) == "string" and name ~= "" then
                local normalized = addon.Normalize(name)
                if normalized == key or normalized:find(key, 1, true) then
                    local score = #key
                    if not bestScore or score > bestScore then
                        best, bestScore = service, score
                    end
                end
            end
        end
    end
    return best
end

local function printServices()
    addon.Print(L.serviceHeader)
    for _, service in ipairs(addon.services) do
        local enabled = addon.IsServiceEnabled(service)
        local can = addon.CanOffer(service)
        local suffix = (enabled and "" or L.serviceOff) .. (can and L.serviceCan or "")
        addon.Print(L.serviceRow:format(service.id, addon.ServiceName(service), suffix))
    end
end

local function printPrices()
    addon.Print(L.priceHeader)
    addon.Print(L.priceGlobal:format(addon.db.price or L.priceDefault))
    for _, service in ipairs(addon.services) do
        local settings = addon.db.services[service.id]
        if settings and settings.price and settings.price ~= "" then
            addon.Print(L.priceRow:format(service.id, settings.price))
        end
    end
end

local function printMessages()
    addon.Print(L.msgHeader)
    addon.Print(L.msgGlobal:format(addon.db.message ~= "" and addon.db.message or L.whisperTemplate))
    for _, service in ipairs(addon.services) do
        local settings = addon.db.services[service.id]
        if settings and settings.message and settings.message ~= "" then
            addon.Print(L.msgRow:format(service.id, settings.message))
        end
    end
end

local function printBlacklist()
    addon.Print(L.blacklistHeader)
    local list = addon.BlacklistList()
    if #list == 0 then
        addon.Print(L.blacklistEmpty)
        return
    end
    for _, key in ipairs(list) do
        addon.Print(L.blacklistRow:format(key))
    end
end

local function printStats()
    addon.ResetDaily()
    local stats = addon.db.stats
    addon.Print(L.statsHeader)
    addon.Print(L.statsContacts:format(stats.contacts or 0))
    addon.Print(L.statsAccepted:format(stats.accepted or 0))
    addon.Print(L.statsTrades:format(stats.trades or 0))
    addon.Print(L.statsTips:format(addon.MoneyString(stats.tips or 0), stats.tipCount or 0))
    addon.Print(L.statsDay:format(stats.dayContacts or 0))

    local top = {}
    for id, count in pairs(stats.byService or {}) do
        table.insert(top, { id = id, count = count })
    end
    table.sort(top, function(left, right)
        if left.count ~= right.count then
            return left.count > right.count
        end
        return left.id < right.id
    end)
    if #top == 0 then
        addon.Print(L.statsNone)
        return
    end
    addon.Print(L.statsTop)
    for index = 1, math.min(#top, 5) do
        local service = addon.servicesByID[top[index].id]
        local name = service and addon.ServiceName(service) or top[index].id
        addon.Print(L.statsRow:format(name, top[index].count))
    end
end

local function runTest(text)
    if not text or text == "" then
        addon.Print(L.testHeader:format(""))
        addon.Print(L.testNoService)
        return
    end
    addon.Print(L.testHeader:format(text))
    local result = addon.Classify(text)
    if result.sell then
        addon.Print(L.testSell)
        return
    end
    if not result.request then
        addon.Print(L.testNotRequest)
        return
    end
    if not result.service then
        addon.Print(L.testNoService)
        return
    end

    local service, reason = addon.BestOfferable(result)
    if not service then
        addon.Print(L.testCannot:format(L[reason] or reason))
        return
    end

    local player = UnitName and UnitName("player") or "?"
    addon.Respond(service, player, { test = true })
end

-- The configuration panel runs the same simulation from a text box.
addon.RunTest = runTest

local function splitFirst(text)
    text = (text or ""):gsub("^%s+", "")
    local first, rest = string.match(text, "^(%S*)%s*(.-)%s*$")
    return first or "", rest or ""
end

local function onTipsCommand(rest)
    local sub, arg = splitFirst(rest)
    sub = string.lower(sub)
    if sub == "" then
        addon.Print(addon.db.tipThanks and L.tipThanksOn or L.tipThanksOff)
        addon.Print(addon.GetThanksMessage())
    elseif sub == "on" or sub == "1" then
        addon.db.tipThanks = true
        addon.Print(L.tipThanksOn)
    elseif sub == "off" or sub == "0" then
        addon.db.tipThanks = false
        addon.Print(L.tipThanksOff)
    elseif sub == "test" or sub == "teste" or sub == "probar" then
        if not addon.SimulateTip(arg) then
            addon.Print(L.tipTestInvalid)
        end
    elseif sub == "msg" or sub == "mensagem" or sub == "mensaje" then
        if arg == "" then
            addon.Print(addon.GetThanksMessage())
        elseif string.lower(arg) == "reset" then
            addon.db.thanksMessage = L.thanksDefault
            addon.Print(L.thanksReset)
        else
            addon.db.thanksMessage = arg
            addon.Print(L.thanksMsgSet)
        end
    else
        addon.Print(L.unknownCommand)
    end
end

local function onPriceCommand(rest)
    local token, text = splitFirst(rest)
    local lowerToken = string.lower(token)
    if token == "" then
        printPrices()
        return
    end
    if lowerToken == "default" or lowerToken == "padrao" or lowerToken == "defecto" then
        if text == "" then
            addon.Print(addon.db.price or L.priceDefault)
        else
            addon.db.price = text
            addon.Print(L.priceSet:format("default", text))
        end
        return
    end
    if lowerToken == "reset" then
        addon.db.price = L.priceDefault
        addon.Print(L.priceDefaultReset:format(addon.db.price))
        return
    end

    local service = resolveService(token)
    if not service then
        addon.Print(L.serviceNotFound:format(token))
        return
    end
    local settings = addon.ServiceSettings(service.id)
    if text == "" then
        addon.Print(settings.price or addon.db.price or L.priceDefault)
    elseif string.lower(text) == "reset" then
        settings.price = nil
        addon.Print(L.priceReset:format(service.id))
    else
        settings.price = text
        addon.Print(L.priceSet:format(service.id, text))
    end
end

local function onMessageCommand(rest)
    local token, text = splitFirst(rest)
    local lowerToken = string.lower(token)
    if token == "" then
        printMessages()
        return
    end
    if lowerToken == "default" or lowerToken == "padrao" or lowerToken == "defecto" then
        addon.db.message = text
        addon.Print(L.msgDefaultSet)
        return
    end
    if lowerToken == "reset" then
        addon.db.message = ""
        addon.Print(L.msgDefaultSet)
        return
    end

    local service = resolveService(token)
    if not service then
        addon.Print(L.serviceNotFound:format(token))
        return
    end
    local settings = addon.ServiceSettings(service.id)
    if text == "" then
        local current = settings.message
        if current == nil or current == "" then
            current = addon.db.message
        end
        if current == nil or current == "" then
            current = L.whisperTemplate
        end
        addon.Print(current)
    elseif string.lower(text) == "reset" then
        settings.message = nil
        addon.Print(L.msgReset:format(service.id))
    else
        settings.message = text
        addon.Print(L.msgSet:format(service.id))
    end
end

local function onServiceCommand(rest)
    local token, value = splitFirst(rest)
    local service = resolveService(token)
    if not service then
        addon.Print(L.serviceNotFound:format(token))
        return
    end
    local settings = addon.ServiceSettings(service.id)
    value = string.lower(value)
    if value == "on" or value == "1" then
        settings.enabled = true
        addon.Print(L.serviceOn:format(service.id))
    elseif value == "off" or value == "0" then
        settings.enabled = false
        addon.Print(L.serviceOffMsg:format(service.id))
    else
        settings.enabled = not addon.IsServiceEnabled(service)
        addon.Print((settings.enabled and L.serviceOn or L.serviceOffMsg):format(service.id))
    end
end

local function onBlacklistCommand(rest)
    local sub, arg = splitFirst(rest)
    sub = string.lower(sub)
    if sub == "" or sub == "list" or sub == "lista" then
        printBlacklist()
        return
    end
    if sub == "clear" or sub == "limpar" or sub == "limpiar" then
        addon.db.blacklist = {}
        addon.Print(L.blacklistCleared)
        return
    end
    if arg == "" then
        addon.Print(L.unknownCommand)
        return
    end
    if sub == "add" or sub == "adicionar" or sub == "agregar" then
        addon.BlacklistAdd(arg)
        addon.Print(L.blacklistAdded:format(addon.ShortName(arg)))
    elseif sub == "remove" or sub == "remover" or sub == "quitar" then
        if addon.BlacklistRemove(arg) then
            addon.Print(L.blacklistRemoved:format(addon.ShortName(arg)))
        else
            addon.Print(L.blacklistUnknown:format(addon.ShortName(arg)))
        end
    else
        addon.Print(L.unknownCommand)
    end
end

local function onSlash(message)
    if not addon.db then
        addon.InitDB()
    end
    local command, rest = splitFirst(message)
    command = string.lower(command)

    if command == "status" then
        printStatus()
    elseif command == "" then
        -- Bare /tb is the main entry point now: open the panel.
        if addon.ToggleUI then
            addon.ToggleUI()
        else
            printStatus()
        end
    elseif command == "on" or command == "ligar" or command == "activar" then
        addon.db.enabled = true
        addon.RefreshChannels()
        addon.Print(L.statusOn .. " | " .. (addon.activeChannelName and L.statusChannel:format(addon.activeChannelName) or L.statusChannelNone))
    elseif command == "off" or command == "desligar" or command == "desactivar" then
        addon.db.enabled = false
        addon.Print(L.statusOff)
    elseif command == "dry" or command == "seco" then
        local value = string.lower(rest)
        if value == "on" or value == "1" then
            addon.db.dryRun = true
        elseif value == "off" or value == "0" then
            addon.db.dryRun = false
        else
            addon.db.dryRun = not addon.db.dryRun
        end
        addon.Print(addon.db.dryRun and L.statusDry or L.statusLive)
    elseif command == "sound" or command == "som" or command == "sonido" then
        local sub, arg = splitFirst(rest)
        sub = string.lower(sub)
        arg = (arg or ""):gsub("%%", "")

        if sub == "on" or sub == "1" then
            addon.db.sound.enabled = true
            addon.Print(L.statusSoundOn:format(addon.SoundPresetName(), addon.SoundVolume()))
        elseif sub == "off" or sub == "0" then
            addon.db.sound.enabled = false
            addon.Print(L.statusSoundOff)
        elseif sub == "test" or sub == "teste" or sub == "testar" or sub == "probar" then
            if addon.SoundVolume() == 0 then
                addon.Print(L.soundMuted)
            elseif addon.PlayAlert(true) then
                addon.Print(L.soundTest:format(addon.SoundPresetName(), addon.SoundVolume(), addon.SoundDetail()))
            else
                addon.Print(L.soundUnavailable)
            end
        elseif sub == "volume" or sub == "vol" or sub == "volumen" then
            if arg == "" then
                addon.Print(L.soundVolumeCurrent:format(addon.SoundVolume()))
            else
                local number = tonumber(arg)
                if not number then
                    addon.Print(L.soundVolumeInvalid)
                else
                    addon.db.sound.volume = math.max(0, math.min(100, math.floor(number + 0.5)))
                    addon.Print(L.soundVolumeSet:format(addon.db.sound.volume))
                end
            end
        elseif sub == "list" or sub == "lista" then
            printSounds()
        elseif sub ~= "" then
            if addon.soundPresets[sub] then
                addon.db.sound.preset = sub
                addon.db.sound.file = ""
                addon.Print(L.soundSet:format(sub))
            else
                addon.Print(L.soundUnknown)
            end
        else
            addon.db.sound.enabled = not addon.db.sound.enabled
            if addon.db.sound.enabled then
                addon.Print(L.statusSoundOn:format(addon.SoundPresetName(), addon.SoundVolume()))
            else
                addon.Print(L.statusSoundOff)
            end
        end
    elseif command == "tips" or command == "gorjetas" or command == "propinas" then
        onTipsCommand(rest)
    elseif command == "price" or command == "preco" or command == "precio" then
        onPriceCommand(rest)
    elseif command == "msg" or command == "mensagem" or command == "mensaje" then
        onMessageCommand(rest)
    elseif command == "services" or command == "servicos" or command == "servicios" then
        printServices()
    elseif command == "service" or command == "servico" or command == "servicio" then
        onServiceCommand(rest)
    elseif command == "invite" or command == "convite" or command == "invitacion" then
        local value = string.lower(rest)
        if value == "on" or value == "1" then
            addon.db.invite = true
        elseif value == "off" or value == "0" then
            addon.db.invite = false
        else
            addon.db.invite = not addon.db.invite
        end
        addon.Print(addon.db.invite and L.inviteOn or L.inviteOff)
    elseif command == "blacklist" or command == "negra" then
        onBlacklistCommand(rest)
    elseif command == "stats" or command == "estatisticas" or command == "estadisticas" then
        printStats()
    elseif command == "channels" or command == "canais" or command == "canales" then
        printChannels()
    elseif command == "channel" or command == "canal" then
        local value = string.lower(rest)
        if value == "auto" or value == "" then
            addon.db.channel.forced = nil
            addon.RefreshChannels()
            addon.Print(L.channelAuto)
        else
            local number = tonumber(value)
            if number then
                addon.db.channel.forced = number
                addon.RefreshChannels()
                addon.Print(L.channelForcedNumber:format(number))
            else
                addon.db.channel.forced = value
                addon.RefreshChannels()
                addon.Print(L.channelForced:format(value))
            end
        end
    elseif command == "test" or command == "teste" or command == "probar" then
        runTest(rest)
    elseif command == "ui" or command == "config" or command == "interface" or command == "painel" then
        if addon.ToggleUI then
            addon.ToggleUI()
        else
            addon.Print(L.uiUnavailable)
        end
    elseif command == "hud" then
        if addon.ToggleHUD then
            local value = string.lower(rest)
            if value == "on" or value == "1" then
                addon.ToggleHUD(true)
            elseif value == "off" or value == "0" then
                addon.ToggleHUD(false)
            else
                addon.ToggleHUD()
            end
        end
    elseif command == "dump" then
        local sub = string.lower(rest)
        if sub == "spells" or sub == "feiticos" or sub == "hechizos" then
            addon.DumpSpellbook()
        else
            printDump()
        end
    elseif command == "help" or command == "ajuda" or command == "ayuda" then
        printHelp()
    elseif command == "debug" then
        addon.Print(("v%s | enabled=%s | dry=%s | tips=%s | channel=%s | services=%d | today=%d"):format(
            addon.version,
            tostring(addon.db.enabled),
            tostring(addon.db.dryRun),
            tostring(addon.db.tipThanks),
            tostring(addon.activeChannelName or "none"),
            #addon.services,
            addon.db.stats.dayContacts or 0))
    else
        addon.Print(L.unknownCommand)
    end
    if addon.RefreshUI then
        addon.RefreshUI()
    end
end

SLASH_TRADEBROKER1 = "/tradebroker"
SLASH_TRADEBROKER2 = "/tb"
SLASH_TRADEBROKER3 = "/plantao"
SlashCmdList["TRADEBROKER"] = onSlash
