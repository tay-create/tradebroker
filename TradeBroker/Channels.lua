-- Channel discovery and city trade detection.
local _, addon = ...

local function channelNameFromIndex(index)
    if type(GetChannelName) ~= "function" then
        return nil
    end
    local first, second = GetChannelName(index)
    if type(first) == "number" and type(second) == "string" then
        return first, second
    end
    if type(first) == "string" then
        return index, first
    end
    return nil
end

function addon.RefreshChannels()
    local list = {}
    if type(GetChannelList) == "function" then
        local ok, channels = pcall(GetChannelList)
        if ok and type(channels) == "table" then
            for _, entry in ipairs(channels) do
                local id = entry.id or entry.channelID or entry.index
                local name = entry.name or entry.channelName
                if name then
                    table.insert(list, { id = id, name = name })
                end
            end
        end
    end

    if #list == 0 then
        for index = 1, 25 do
            local id, name = channelNameFromIndex(index)
            if name then
                table.insert(list, { id = id or index, name = name })
            end
        end
    end

    addon.joinedChannels = list
    addon.activeChannelName = nil

    for _, channel in ipairs(list) do
        channel.trade = addon.IsTradeChannelName(channel.name)
        if channel.trade and not addon.activeChannelName then
            addon.activeChannelName = channel.name
        end
    end

    local forced = addon.db and addon.db.channel and addon.db.channel.forced
    if forced then
        for _, channel in ipairs(list) do
            if tostring(channel.id) == tostring(forced) then
                addon.activeChannelName = channel.name
                break
            end
        end
    end

    return list
end

function addon.IsTradeChannelName(name)
    if not name or name == "" then
        return false
    end
    local normalized = addon.Normalize(name)
    local config = addon.db and addon.db.channel or addon.defaults.channel
    for _, ignored in ipairs(config.ignore or {}) do
        if ignored ~= "" and normalized:find(addon.Normalize(ignored), 1, true) then
            return false
        end
    end
    for _, pattern in ipairs(config.patterns or {}) do
        if pattern ~= "" and normalized:find(addon.Normalize(pattern), 1, true) then
            return true
        end
    end
    return false
end

-- True when the message came from the channel we are listening to.
function addon.IsWatchedChannel(channelName, channelIndex)
    if not channelName then
        return false
    end
    local forced = addon.db and addon.db.channel and addon.db.channel.forced
    if forced then
        local id = tonumber(forced)
        if id and channelIndex and tonumber(channelIndex) == id then
            return true
        end
        return addon.Normalize(channelName) == addon.Normalize(addon.activeChannelName or "")
    end
    return addon.IsTradeChannelName(channelName)
end
