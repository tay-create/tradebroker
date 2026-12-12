-- Saved settings, defaults and small shared helpers.
local _, addon = ...

local L = addon.L

addon.version = "0.2.0"
addon.dbVersion = 2

addon.defaults = {
    enabled = false,
    dryRun = true,
    invite = true,
    tipThanks = true,
    skipIfGrouped = true,
    price = L.priceDefault,
    -- Empty means "use the localized default".
    message = "",
    thanksMessage = L.thanksDefault,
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
    -- Set of normalized player names that must never be answered.
    blacklist = {},
    -- Configuration panel state (last tab, window position).
    ui = {
        tab = "general",
    },
    -- Small on-screen status HUD.
    hud = false,
    -- Persistent per-player cooldowns (epoch seconds).
    cooldowns = {},
    -- Recent successful contacts (epoch seconds + service id).
    contacts = {},
    stats = {
        contacts = 0,
        accepted = 0,
        trades = 0,
        -- Copper, not a count.
        tips = 0,
        tipCount = 0,
        byService = {},
        tradesByService = {},
        day = nil,
        dayContacts = 0,
        dayLimitNotified = false,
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
    { "Á", "a" }, { "À", "a" }, { "Â", "a" }, { "Ã", "a" }, { "Ä", "a" }, { "Å", "a" },
    { "É", "e" }, { "È", "e" }, { "Ê", "e" }, { "Ë", "e" },
    { "Í", "i" }, { "Ì", "i" }, { "Î", "i" }, { "Ï", "i" },
    { "Ó", "o" }, { "Ò", "o" }, { "Ô", "o" }, { "Õ", "o" }, { "Ö", "o" },
    { "Ú", "u" }, { "Ù", "u" }, { "Û", "u" }, { "Ü", "u" },
    { "Ç", "c" }, { "Ñ", "n" },
}

function addon.Normalize(text)
    text = string.lower(text or "")
    for _, pair in ipairs(accentPairs) do
        text = text:gsub(pair[1], pair[2])
    end
    text = text:gsub("%s+", " ")
    return text
end

function addon.Now()
    return GetTime and GetTime() or 0
end

function addon.Epoch()
    return time and time() or 0
end

function addon.ShortName(name)
    if type(name) ~= "string" then
        return ""
    end
    -- Player names cannot contain a dash in this client; the part after it is
    -- the realm. Keeping the short form makes cooldowns and blacklists stable.
    return name:match("^([^%-]+)") or name
end

function addon.PlayerKey(name)
    return addon.Normalize(addon.ShortName(name))
end

function addon.MoneyString(copper)
    copper = tonumber(copper) or 0
    if copper < 0 then
        copper = 0
    end
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local rest = copper % 100
    if gold > 0 then
        return ("%dg %ds %dc"):format(gold, silver, rest)
    end
    if silver > 0 then
        return ("%ds %dc"):format(silver, rest)
    end
    return ("%dc"):format(rest)
end

function addon.Today()
    if type(date) == "function" then
        local ok, value = pcall(date, "%Y-%m-%d")
        if ok and value then
            return value
        end
    end
    return "?"
end

-- C_Timer.After in the game; immediate in the smoke tests and any client that
-- does not expose timers.
function addon.After(seconds, callback)
    if type(callback) ~= "function" then
        return
    end
    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        local ok = pcall(C_Timer.After, seconds, callback)
        if ok then
            return
        end
    end
    callback()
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

function addon.ResetDaily()
    local stats = addon.db and addon.db.stats
    if type(stats) ~= "table" then
        return
    end
    local today = addon.Today()
    if stats.day ~= today then
        stats.day = today
        stats.dayContacts = 0
        stats.dayLimitNotified = false
    end
end

local function pruneMap(map, cutoff)
    if type(map) ~= "table" then
        return
    end
    for key, value in pairs(map) do
        local at = type(value) == "table" and value.at or value
        if type(at) ~= "number" or at < cutoff then
            map[key] = nil
        end
    end
end

function addon.PruneDB()
    local now = addon.Epoch()
    if now <= 0 then
        return
    end
    local cutoff = now - 24 * 60 * 60
    pruneMap(addon.db.cooldowns, cutoff)
    pruneMap(addon.db.contacts, cutoff)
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
    addon.ResetDaily()
    addon.PruneDB()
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

function addon.IsServiceEnabled(service)
    if not service then
        return false
    end
    local settings = addon.db and addon.db.services and addon.db.services[service.id]
    return not (settings and settings.enabled == false)
end

function addon.GetPrice(service)
    local settings = service and addon.db.services[service.id]
    if settings and settings.price and settings.price ~= "" then
        return settings.price
    end
    if addon.db.price and addon.db.price ~= "" then
        return addon.db.price
    end
    return addon.L.priceDefault
end

function addon.GetMessage(service)
    local settings = service and addon.db.services[service.id]
    local template = settings and settings.message
    if type(template) ~= "string" or template == "" then
        template = addon.db.message
    end
    if type(template) ~= "string" or template == "" then
        template = addon.L.whisperTemplate
    end
    return template
end

function addon.GetThanksMessage()
    local template = addon.db and addon.db.thanksMessage
    if type(template) ~= "string" or template == "" then
        template = addon.L.thanksDefault
    end
    return template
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

function addon.BuildThanksMessage(player, service, tip)
    if type(service) == "string" then
        service = addon.servicesByID and addon.servicesByID[service]
    end
    local serviceName = service and addon.ServiceName(service) or "service"
    local money = addon.MoneyString(tip or 0)
    return addon.Format(addon.GetThanksMessage(), {
        player = addon.ShortName(player),
        service = serviceName,
        price = money,
        tip = money,
    })
end

-- Blacklist ------------------------------------------------------------------

function addon.IsBlacklisted(name)
    local key = addon.PlayerKey(name)
    return key ~= "" and addon.db.blacklist[key] == true
end

function addon.BlacklistAdd(name)
    local key = addon.PlayerKey(name)
    if key == "" then
        return false
    end
    addon.db.blacklist[key] = true
    return true
end

function addon.BlacklistRemove(name)
    local key = addon.PlayerKey(name)
    if key == "" then
        return false
    end
    if addon.db.blacklist[key] == nil then
        return false
    end
    addon.db.blacklist[key] = nil
    return true
end

function addon.BlacklistList()
    local list = {}
    for key in pairs(addon.db.blacklist) do
        table.insert(list, key)
    end
    table.sort(list)
    return list
end

-- Cooldowns ------------------------------------------------------------------

function addon.IsOnCooldown(name)
    local key = addon.PlayerKey(name)
    if key == "" then
        return false
    end
    local stamp = addon.db.cooldowns[key]
    if type(stamp) ~= "number" then
        return false
    end
    local minutes = addon.db.limits.perPlayerMinutes or 10
    return (addon.Epoch() - stamp) < minutes * 60
end

function addon.MarkAnswered(name)
    local key = addon.PlayerKey(name)
    if key ~= "" then
        addon.db.cooldowns[key] = addon.Epoch()
    end
end

-- Recent contacts, used by the tip/thanks logic --------------------------------

function addon.RecordContact(name, service)
    local key = addon.PlayerKey(name)
    if key == "" then
        return
    end
    addon.db.contacts[key] = {
        at = addon.Epoch(),
        service = service and service.id or nil,
    }
end

function addon.GetContact(name)
    return addon.db.contacts[addon.PlayerKey(name)]
end

function addon.WasServed(name, minutes)
    local entry = addon.GetContact(name)
    if type(entry) ~= "table" or type(entry.at) ~= "number" then
        return false
    end
    local window = (minutes or addon.db.limits.perPlayerMinutes or 10) * 60
    if addon.Epoch() - entry.at > window then
        return false
    end
    return true, entry.service
end

function addon.CanContactToday()
    addon.ResetDaily()
    local limit = addon.db.limits.perDay or 200
    local count = addon.db.stats.dayContacts or 0
    local pending = addon.PendingContacts and addon.PendingContacts() or 0
    if count + pending < limit then
        addon.db.stats.dayLimitNotified = false
        return true
    end
    return false
end
