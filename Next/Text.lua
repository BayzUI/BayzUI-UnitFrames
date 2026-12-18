local ADDON, ns = ...

local type, pairs, select, tostring, unpack, pcall = type, pairs, select, tostring, unpack, pcall
local format, char, sort = string.format, string.char, table.sort

local Core = ns.Core
local Text = Core.Module("Text", {})

local CODES = { "koKR", "enUS", "deDE", "frFR", "esES", "ruRU", "zhCN", "zhTW" }
Text.CODES = CODES
Text.LANGUAGES = {
    { "auto", "Auto" },
    { "koKR", "한국어" },
    { "enUS", "English" },
    { "deDE", "Deutsch" },
    { "frFR", "Français" },
    { "esES", "Español" },
    { "ruRU", "Русский" },
    { "zhCN", "简体中文" },
    { "zhTW", "繁體中文" },
}

local WORDS = {
    auto = "auto", ["자동"] = "auto",
    ko = "koKR", kokr = "koKR",
    en = "enUS", enus = "enUS", engb = "enUS",
    de = "deDE", dede = "deDE",
    fr = "frFR", frfr = "frFR",
    es = "esES", eses = "esES", esmx = "esES",
    ru = "ruRU", ruru = "ruRU",
    cn = "zhCN", zhcn = "zhCN",
    tw = "zhTW", zhtw = "zhTW",
}

local SHOWN = { esMX = "esES", enGB = "enUS" }
local sentences = {}
for i = 1, #CODES do
    SHOWN[CODES[i]] = CODES[i]
    sentences[CODES[i]] = {}
end

local function chosen()
    local choice = Core.Option("language")
    if choice == "auto" or type(choice) ~= "string" then choice = GetLocale() end
    return SHOWN[choice] or "enUS"
end

local active = chosen()
local listeners = {}

function Text.Language() return active end

function Text.Start() active = chosen() end

function Text.OnLanguage(fn)
    if type(fn) ~= "function" then return end
    for i = 1, #listeners do
        if listeners[i] == fn then return end
    end
    listeners[#listeners + 1] = fn
end

Core.OnOption("language", function()
    local now = chosen()
    if now == active then return end
    active = now
    for i = 1, #listeners do Core.Call(listeners[i], now) end
end)

local function small(letter) return char(letter:byte() + 32) end

function Text.SetLanguage(value)
    if type(value) ~= "string" then return false end

    local word = WORDS[(value:gsub("^[ \t\r\n]+", ""):gsub("[ \t\r\n]+$", ""):gsub("[A-Z]", small))]
    if not word then return false end
    return Core.SetOption("language", word)
end

function Text.Add(more)
    if type(more) ~= "table" then return end
    for code, list in pairs(more) do
        local have = sentences[code]
        if not have or type(list) ~= "table" then
            Core.Error("BayzUI - Unit Frames: Text.Add, no language " .. tostring(code))
        else
            for key, text in pairs(list) do
                if type(key) ~= "string" or type(text) ~= "string" then
                    Core.Error("BayzUI - Unit Frames: Text.Add, " .. code .. "." .. tostring(key) .. " is no text")
                elseif have[key] ~= nil and have[key] ~= text then
                    Core.Error("BayzUI - Unit Frames: Text.Add, " .. code .. "." .. key .. " is there already")
                else
                    have[key] = text
                end
            end
        end
    end
end

function Text.Keys()
    local seen, keys = {}, {}
    for i = 1, #CODES do
        for key in pairs(sentences[CODES[i]]) do
            if not seen[key] then
                seen[key] = true
                keys[#keys + 1] = key
            end
        end
    end
    sort(keys)
    return keys
end

function Text.In(code, key)
    local have = sentences[code]
    return have and have[key] or nil
end

local reported = {}

local function complain(key, what)
    if reported[key] then return end
    reported[key] = true
    Core.Error("BayzUI - Unit Frames: " .. what .. " " .. key)
end

local INT_MAX, INT_MIN = 2147483647, -2147483648

local function whole(value)
    if type(value) ~= "number" or (type(issecretvalue) == "function" and issecretvalue(value)) then return value end
    if value ~= value then return 0 end
    if value > INT_MAX then return INT_MAX elseif value < INT_MIN then return INT_MIN end
    return value
end

local function fill(text, ...)
    local ok, out = pcall(format, text, ...)
    if ok then return out end

    local count = select("#", ...)
    local values = { ... }
    for i = 1, count do values[i] = whole(values[i]) end
    ok, out = pcall(format, text, unpack(values, 1, count))
    return ok and out or nil
end

function Text.Get(key, ...)
    local text = sentences[active][key] or sentences.enUS[key] or sentences.koKR[key]
    if not text then
        key = tostring(key)
        complain(key, "no sentence")
        return key
    end
    if select("#", ...) == 0 then return text end
    local out = fill(text, ...)
    if out then return out end

    local english = sentences.enUS[key]
    out = english and english ~= text and fill(english, ...) or nil
    if out then return out end
    complain(key, "the values do not fit the sentence")
    return text
end
