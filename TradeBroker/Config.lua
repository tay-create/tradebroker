-- Saved settings, defaults and small shared helpers.
local _, addon = ...

local L = addon.L

addon.version = "0.1.4"

addon.defaults = {
    enabled = false,
    dryRun = true,
    invite = true,
    tipThanks = true,
    skipIfGrouped = true,
    price = L.priceDefault,
    sound = {
        enabled = true,
        preset = "chime",
        volume = 100,
        -- Optional full path; when set it overrides the preset and its volume.
        file = "",
    },
    channel = {
        -- Plain lowercase words, accents removed before comparing.
        patterns = {
            "trade", "comercio", "servico", "servicos", "services",
            "comercial", "mercado",
        },
        ignore = {},
        forced = nil,
    },
    limits = {
        perPlayerMinutes = 10,
        perMinute = 8,
        perDay = 200,
    },
    services = {},
    blacklist = {},
    stats = {
        contacts = 0,
        accepted = 0,
        tips = 0,
        byService = {},
        day = nil,
    },
}

-- Folds common accented characters so "Comércio", "comercio" and "COMERCIO"
-- all match the same pattern. Patterns are byte based in Lua 5.1, so each
-- accented character is listed as a whole sequence instead of a class.
local accentPairs = {
    { "á", "a" }, { "à", "a" }, { "â", "a" }, { "ã", "a" }, { "ä", "a" }, { "å", "a" },
    { "é", "e" }, { "è", "e" }, { "ê", "e" }, { "ë", "e" },
    { "í", "i" }, { "ì", "i" }, { "î", "i" }, { "ï", "i" },
    { "ó", "o" }, { "ò", "o" }, { "ô", "o" }, { "õ", "o" }, { "ö", "o" },
    { "ú", "u" }, { "ù", "u" }, { "û", "u" }, { "ü", "u" },
    { "ç", "c" }, { "ñ", "n" },
}

function addon.Normalize(text)
    text = string.lower(text or "")
    for _, pair in ipairs(accentPairs) do
        text = text:gsub(pair[1], pair[2])
    end
    text = text:gsub("%s+", " ")
    return text
end

local function copyDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then
                target[key] = {}
            end
            copyDefaults(target[key], value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
end

function addon.InitDB()
    if type(TradeBrokerDB) ~= "table" then
        TradeBrokerDB = {}
    end
    copyDefaults(TradeBrokerDB, addon.defaults)
    addon.db = TradeBrokerDB
    if addon.MigrateSound then
        addon.MigrateSound()
    end
    return TradeBrokerDB
end

function addon.ServiceSettings(serviceID)
    local services = addon.db.services
    local settings = services[serviceID]
    if type(settings) ~= "table" then
        settings = {}
        services[serviceID] = settings
    end
    return settings
end

function addon.GetPrice(service)
    local settings = addon.db.services[service.id]
    if settings and settings.price and settings.price ~= "" then
        return settings.price
    end
    if addon.db.price and addon.db.price ~= "" then
        return addon.db.price
    end
    return addon.L.priceDefault
end

function addon.Format(template, values)
    return (template:gsub("{(%w+)}", function(key)
        local value = values[key]
        if value == nil then
            return ""
        end
        return tostring(value)
    end))
end
