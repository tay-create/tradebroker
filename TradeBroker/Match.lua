-- Reads a chat line and decides whether it is a request we can answer.
local _, addon = ...

local requestWords = {
    "lf", "lfg", "lfm", "need", "want", "looking", "seeking", "paying",
    "any", "anyone", "someone", "can someone",
    "procuro", "preciso", "quero", "alguem", "algum", "alguma", "busco", "pago", "contrato", "quem",
    "necesito", "busco", "quiero", "alguien", "algun", "alguno", "pago", "contrato",
}

local sellWords = {
    "wts", "selling", "sell", "vendo", "vende", "vendas", "barato", "barata",
    "cheap", "promo", "promocao", "desconto",
}

-- Strong "I am selling my service" phrases. Contact phrases such as "whisper
-- me" are intentionally absent: customers use them too ("LF rogue, /w me").
local adWords = {
    "lfw", "for hire", "looking for work",
}

local function escapePattern(text)
    return (text:gsub("([^%w])", "%%%1"))
end

local function containsWord(text, word)
    if word == "" then
        return false
    end
    if #word <= 4 then
        return text:find("%f[%a]" .. escapePattern(word) .. "%f[%A]") ~= nil
    end
    return text:find(word, 1, true) ~= nil
end

local function containsAny(text, words)
    for _, word in ipairs(words) do
        if containsWord(text, word) then
            return true
        end
    end
    return false
end

function addon.ExtractItemID(text)
    if type(text) ~= "string" then
        return nil
    end
    local id = text:match("item:(%d+)")
    return id and tonumber(id) or nil
end

-- Returns a table with:
--   request    - true when the line asks for something
--   sell       - true when the line is a sale offer
--   service    - best matching service (kept for older callers)
--   score      - best matched cue length
--   candidates - every matching service, best score first
--   itemID     - item id from an item link, when present
function addon.Classify(text)
    local normalized = addon.Normalize(text)
    local result = {
        text = normalized,
        request = containsAny(normalized, requestWords),
        sell = containsAny(normalized, sellWords) or containsAny(normalized, adWords),
        score = 0,
        itemID = addon.ExtractItemID(text),
        candidates = {},
    }

    for _, service in ipairs(addon.services) do
        local best = 0
        for _, cue in ipairs(service.normalizedCues) do
            if cue ~= "" and containsWord(normalized, cue) and #cue > best then
                best = #cue
            end
        end
        if best > 0 then
            table.insert(result.candidates, {
                service = service,
                score = best,
                order = service.order or 0,
            })
        end
    end

    table.sort(result.candidates, function(left, right)
        if left.score ~= right.score then
            return left.score > right.score
        end
        return left.order < right.order
    end)

    if result.candidates[1] then
        result.service = result.candidates[1].service
        result.score = result.candidates[1].score
    end

    return result
end

-- Picks the first service the character can actually offer among the best
-- scoring matches. Equal scores are common ("rez" for priest, druid and
-- shaman); weaker matches are not used, so a mage never answers "water
-- walking" with conjured water.
function addon.BestOfferable(result)
    local candidates = result and result.candidates
    if not candidates or #candidates == 0 then
        return nil, "cannotClass"
    end

    local top = candidates[1].score
    local reason
    for _, candidate in ipairs(candidates) do
        if candidate.score < top then
            break
        end
        local ok, why = addon.CanOffer(candidate.service)
        if ok then
            return candidate.service
        end
        if not reason then
            reason = why
        end
    end
    return nil, reason or "cannotClass"
end

-- Short human readable summary used by /tb test and by the debug output.
function addon.DescribeClassification(result)
    local L = addon.L
    if result.sell then
        return L.testSell
    end
    if not result.service then
        return result.request and L.testNoService or L.testNotRequest
    end
    local serviceName = addon.ServiceName(result.service)
    if not result.request then
        return L.testNotRequest .. " " .. L.testMatch:format(serviceName, result.service.id)
    end
    return L.testMatch:format(serviceName, result.service.id)
end
