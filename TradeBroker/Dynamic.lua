-- What this character can actually offer: class, level, professions, spells.
local _, addon = ...

local professionKeysByName = {}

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

function addon.HasSpell(spellID)
    if type(spellID) ~= "number" then
        return false
    end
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

    if service.spells then
        for _, spellID in ipairs(service.spells) do
            if addon.HasSpell(spellID) then
                return true
            end
        end
        return false, "cannotSpell"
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
