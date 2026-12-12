-- Reads a chat line and decides whether it is a request we can answer.
local _, addon = ...

local requestWords = {
    "lf", "lfg", "lfm", "need", "want", "looking", "seeking", "paying",
    "procuro", "preciso", "quero", "alguem", "busco", "pago", "contrato",
    "necesito", "busco", "quiero", "alguien", "pago", "contrato",
}

local sellWords = {
    "wts", "selling", "sell", "vendo", "vende", "vendas", "barato", "barata",
    "cheap", "promo", "promocao", "desconto",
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

-- Returns a table with:
--   request  - true when the line asks for something
--   sell     - true when the line is a sale offer
--   service  - best matching service (or nil)
--   score    - matched cue length, used only to break ties
function addon.Classify(text)
    local normalized = addon.Normalize(text)
    local result = {
        text = normalized,
        request = containsAny(normalized, requestWords),
        sell = containsAny(normalized, sellWords),
        score = 0,
    }

    for _, service in ipairs(addon.services) do
        local best = 0
        for _, cue in ipairs(service.normalizedCues) do
            if cue ~= "" and containsWord(normalized, cue) and #cue > best then
                best = #cue
            end
        end
        if best > result.score then
            result.score = best
            result.service = service
        end
    end

    return result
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
