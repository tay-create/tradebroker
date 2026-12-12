-- What this character can actually offer: class, level, professions, spells.
local _, addon = ...

local professionKeysByName = {}
local spellbookNames = {}
local spellbookDisplay = {}
local spellbookIDs = {}
local spellbookCount = 0
local spellbookReady = false
local spellbookAPIs = {
    isSpellKnown = false,
    isPlayerSpell = false,
    book = false,
}

local function buildProfessionIndex()
    for key, names in pairs(addon.professionNames) do
        for _, name in ipairs(names) do
            professionKeysByName[addon.Normalize(name)] = key
        end
    end
end

function addon.RefreshProfessions()
    if not addon.db then
        addon.InitDB()
    end
    if not next(professionKeysByName) then
        buildProfessionIndex()
    end

    local found = {}
    if type(GetProfessions) == "function" then
        local indices = { GetProfessions() }
        for _, index in ipairs(indices) do
            if index then
                local name, _, rank, maxRank = GetProfessionInfo(index)
                if name then
                    local key = professionKeysByName[addon.Normalize(name)]
                    if key then
                        found[key] = {
                            name = name,
                            rank = rank or 0,
                            maxRank = maxRank or 0,
                        }
                    end
                end
            end
        end
    end
    addon.professions = found
    return found
end

function addon.GetProfession(key)
    if not addon.professions then
        addon.RefreshProfessions()
    end
    return addon.professions[key]
end

local function normalizeSpellName(name)
    if type(name) ~= "string" then
        return nil
    end
    -- Modern clients may append the rank to the name; the base name is enough.
    local base = name:gsub("%s+[Rr]ank%s*%d+$", "")
    return addon.Normalize(base)
end

local function addSpellName(name)
    local key = normalizeSpellName(name)
    if key and key ~= "" then
        spellbookNames[key] = true
        if type(name) == "string" and name ~= "" and not spellbookDisplay[key] then
            spellbookDisplay[key] = name
        end
        spellbookCount = spellbookCount + 1
    end
end

local function addSpellLink(link)
    if type(link) ~= "string" then
        return
    end
    local id = link:match("spell:(%d+)")
    if id then
        spellbookIDs[tonumber(id)] = true
    end
end

-- Scans the spellbook once. The classic API is the one this client actually
-- exposes; the C_SpellBook branch keeps the addon working if the client ever
-- moves to the modern API.
function addon.RefreshSpellbook()
    for key in pairs(spellbookNames) do
        spellbookNames[key] = nil
        spellbookDisplay[key] = nil
    end
    for key in pairs(spellbookIDs) do
        spellbookIDs[key] = nil
    end
    spellbookCount = 0
    spellbookReady = false
    spellbookAPIs.isSpellKnown = type(IsSpellKnown) == "function"
    spellbookAPIs.isPlayerSpell = type(IsPlayerSpell) == "function"
    spellbookAPIs.book = false

    local bookType = _G.BOOKTYPE_SPELL or "spell"
    local getTab = _G.GetSpellTabInfo
    local getSpellName = _G.GetSpellName or _G.GetSpellBookItemName
    local getSpellLink = _G.GetSpellLink

    if type(getTab) == "function" and type(getSpellName) == "function" then
        spellbookAPIs.book = true
        for tab = 1, 20 do
            local ok, name, _, offset, numSpells = pcall(getTab, tab)
            if not ok or not name or not numSpells or numSpells <= 0 then
                break
            end
            for index = (offset or 0) + 1, (offset or 0) + numSpells do
                local nameOk, spellName = pcall(getSpellName, index, bookType)
                if nameOk then
                    addSpellName(spellName)
                end
                if type(getSpellLink) == "function" then
                    local linkOk, link = pcall(getSpellLink, index, bookType)
                    if linkOk then
                        addSpellLink(link)
                    end
                end
            end
        end
    end

    if not spellbookAPIs.book and type(C_SpellBook) == "table" then
        local getLines = C_SpellBook.GetNumSpellBookSkillLines
        local getLine = C_SpellBook.GetSpellBookSkillLineInfo
        local getItem = C_SpellBook.GetSpellBookItemInfo
        if type(getLines) == "function" and type(getLine) == "function" and type(getItem) == "function" then
            spellbookAPIs.book = true
            local bank = _G.Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or bookType
            local lineCount = tonumber(getLines()) or 0
            for line = 1, lineCount do
                local info = getLine(line)
                if info then
                    local offset = info.itemIndexOffset or 0
                    local count = info.numSpellBookItems or 0
                    for index = offset + 1, offset + count do
                        local item = getItem(index, bank)
                        if item and item.spellID then
                            spellbookIDs[item.spellID] = true
                            if type(C_Spell) == "table" and type(C_Spell.GetSpellName) == "function" then
                                addSpellName(C_Spell.GetSpellName(item.spellID))
                            end
                        end
                    end
                end
            end
        end
    end

    spellbookReady = spellbookCount > 0 or next(spellbookIDs) ~= nil
    return spellbookReady
end

function addon.HasSpellData()
    return spellbookReady
        or spellbookAPIs.isSpellKnown
        or spellbookAPIs.isPlayerSpell
end

local function bookHasName(name)
    local key = normalizeSpellName(name)
    if not key or key == "" then
        return false
    end
    if spellbookNames[key] then
        return true
    end
    -- Prefix matching lets "Blessing of" and "Ritual of Summoning" work even
    -- when the client only exposes the full spell name.
    for known in pairs(spellbookNames) do
        if known:find(key, 1, true) == 1 then
            return true
        end
    end
    return false
end

-- Accepts either a spell id or a localized spell name (or both).
function addon.HasSpell(spellID, spellName)
    if type(spellID) == "number" then
        if type(IsSpellKnown) == "function" then
            local ok, known = pcall(IsSpellKnown, spellID)
            if ok and known then
                return true
            end
        end
        if type(IsPlayerSpell) == "function" then
            local ok, known = pcall(IsPlayerSpell, spellID)
            if ok and known then
                return true
            end
        end
        if type(HasSpell) == "function" then
            local ok, known = pcall(HasSpell, spellID)
            if ok and known then
                return true
            end
        end
        if spellbookIDs[spellID] then
            return true
        end
    end

    if type(spellName) == "string" and bookHasName(spellName) then
        return true
    end
    return false
end

function addon.HasSpellList(spellIDs, spellNames)
    if type(spellIDs) == "table" then
        for _, spellID in ipairs(spellIDs) do
            if addon.HasSpell(spellID) then
                return true
            end
        end
    end
    if type(spellNames) == "table" then
        for _, spellName in ipairs(spellNames) do
            if addon.HasSpell(nil, spellName) then
                return true
            end
        end
    end
    return false
end

function addon.PlayerClass()
    local _, classFile = UnitClass("player")
    if type(classFile) == "string" and classFile ~= "" then
        return classFile
    end
    return nil
end

-- Returns ok, reasonKey. reasonKey is nil when the service can be offered.
function addon.CanOffer(service)
    if not service then
        return false, "cannotClass"
    end
    if not addon.IsServiceEnabled(service) then
        return false, "cannotDisabled"
    end

    local level = UnitLevel and UnitLevel("player") or 1
    if service.minLevel and level < service.minLevel then
        return false, "cannotLevel"
    end

    if service.kind == "class" then
        local class = addon.PlayerClass()
        if not class or class ~= service.class then
            return false, "cannotClass"
        end
    elseif service.kind == "profession" then
        local profession = addon.GetProfession(service.profession)
        if not profession then
            return false, "cannotProfession"
        end
        if service.minSkill and (profession.rank or 0) < service.minSkill then
            return false, "cannotSkill"
        end
    end

    if service.spells or service.spellNames then
        if addon.HasSpellList(service.spells, service.spellNames) then
            return true
        end
        -- With no readable spell data, class/level/profession is the best
        -- available signal; blocking everything would make the addon useless
        -- on a client that hides IsSpellKnown.
        if addon.HasSpellData() then
            return false, "cannotSpell"
        end
    end

    return true
end

function addon.OfferedServices()
    local list = {}
    for _, service in ipairs(addon.services) do
        local ok = addon.CanOffer(service)
        if ok then
            table.insert(list, service)
        end
    end
    return list
end

function addon.DumpSpellbook()
    local L = addon.L
    addon.Print(L.dumpSpellsHeader)
    addon.Print(L.dumpSpellsApi:format(
        tostring(spellbookAPIs.isSpellKnown),
        tostring(spellbookAPIs.isPlayerSpell),
        tostring(spellbookAPIs.book)))
    local names = {}
    for key in pairs(spellbookNames) do
        table.insert(names, spellbookDisplay[key] or key)
    end
    table.sort(names)
    for index = 1, math.min(#names, 40) do
        addon.Print(L.dumpSpellsLine:format(names[index], ""))
    end
    local idCount = 0
    for _ in pairs(spellbookIDs) do
        idCount = idCount + 1
    end
    if #names == 0 and idCount == 0 then
        addon.Print(L.dumpSpellsNone)
    else
        addon.Print(("  %d name(s), %d spell id(s)"):format(#names, idCount))
    end
end
