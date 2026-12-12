-- TradeBroker core: events, slash commands and the channel listener.
local addonName, addon = ...

local L = addon.L

function addon.Print(message)
    print("|cff4ea3ffTradeBroker:|r " .. tostring(message))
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
    if player == (UnitName and UnitName("player")) then
        return
    end
    if not addon.IsWatchedChannel(channelName, channelIndex) then
        return
    end

    local result = addon.Classify(message)
    if not result.request or result.sell or not result.service then
        return
    end

    addon.Respond(result.service, player)
end

eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        local name = ...
        if name ~= addonName then
            return
        end
        addon.InitDB()
        addon.RefreshProfessions()
        addon.RefreshChannels()
        return
    end

    if event == "PLAYER_LOGIN" then
        addon.RefreshProfessions()
        addon.RefreshChannels()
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
        local message, player, _, channelName, _, _, _, channelIndex, channelBase = ...
        onChannelMessage(message, player, channelName or channelBase, channelIndex)
        return
    end
end)

safeRegister(eventFrame, "ADDON_LOADED")
safeRegister(eventFrame, "PLAYER_LOGIN")
safeRegister(eventFrame, "PLAYER_ENTERING_WORLD")
safeRegister(eventFrame, "ZONE_CHANGED_NEW_AREA")
safeRegister(eventFrame, "CHANNEL_COUNT_UPDATE")
safeRegister(eventFrame, "CHANNEL_UI_UPDATE")
safeRegister(eventFrame, "CHAT_MSG_CHANNEL")

-- Slash commands -------------------------------------------------------------

local function printHelp()
    addon.Print(L.helpHeader)
    addon.Print(L.helpOn)
    addon.Print(L.helpStatus)
    addon.Print(L.helpDry)
    addon.Print(L.helpSound)
    addon.Print(L.helpSoundVolume)
    addon.Print(L.helpChannels)
    addon.Print(L.helpChannel)
    addon.Print(L.helpTest)
    addon.Print(L.helpDump)
    addon.Print(L.helpHelp)
end

local function printStatus()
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
    local player = UnitName and UnitName("player") or "?"
    addon.Respond(result.service, player, { test = true })
end

local function onSlash(message)
    if not addon.db then
        addon.InitDB()
    end
    local command, rest = string.match(message or "", "^%s*(%S*)%s*(.-)%s*$")
    command = string.lower(command or "")
    rest = rest or ""

    if command == "" or command == "status" then
        printStatus()
    elseif command == "on" or command == "ligar" then
        addon.db.enabled = true
        addon.RefreshChannels()
        addon.Print(L.statusOn .. " | " .. (addon.activeChannelName and L.statusChannel:format(addon.activeChannelName) or L.statusChannelNone))
    elseif command == "off" or command == "desligar" then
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
        local sub, arg = string.match(rest, "^(%S*)%s*(.-)%s*$")
        sub = string.lower(sub or "")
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
    elseif command == "dump" then
        printDump()
    elseif command == "help" or command == "ajuda" or command == "ayuda" then
        printHelp()
    elseif command == "debug" then
        addon.Print(("v%s | enabled=%s | dry=%s | channel=%s | services=%d"):format(
            addon.version,
            tostring(addon.db.enabled),
            tostring(addon.db.dryRun),
            tostring(addon.activeChannelName or "none"),
            #addon.services))
    else
        addon.Print(L.unknownCommand)
    end
end

SLASH_TRADEBROKER1 = "/tradebroker"
SLASH_TRADEBROKER2 = "/tb"
SLASH_TRADEBROKER3 = "/plantao"
SlashCmdList["TRADEBROKER"] = onSlash
