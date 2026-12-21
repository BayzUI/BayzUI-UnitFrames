local ADDON, ns = ...

local type, rawget, rawset = type, rawget, rawset
local gsub, match, find, lower = string.gsub, string.match, string.find, string.lower

local Core = ns.Core

local Commands = {}

local SLASH = { "/bzuf", "/유닛프레임", "/bayzuiunitframes" }
local LANG_USAGE = "/bzuf lang auto | ko | en | de | fr | es | ru | cn | tw"
local WORDS = {
    ready = "ready", ["준비표"] = "ready",
    prepull = "prepull", ["출격"] = "prepull", ["출격체크"] = "prepull",
    unlock = "unlock", move = "unlock", ["이동"] = "unlock",
    lock = "lock", ["잠금"] = "lock",
    test = "test", ["테스트"] = "test",
    reset = "reset", ["초기화"] = "reset",
    plates = "plates", ["이름표"] = "plates",
    mouse = "mouse", ["마우스"] = "mouse",
    privacy = "privacy", ["촬영"] = "privacy", ["촬영모드"] = "privacy",
}

local started = false

local function isSecret(value)
    local fn = rawget(_G, "issecretvalue")
    return type(fn) == "function" and fn(value) == true
end

local function hand(moduleName, name, ...)
    local module = ns[moduleName]
    local fn = type(module) == "table" and module[name] or nil
    if type(fn) ~= "function" then return nil end
    local ok, answer = Core.Call(fn, ...)
    if ok then return answer end
    return nil
end

function Commands.Run(text)
    if not started or not Core.db then
        local waiting = hand("Text", "Get", "waiting")
        if type(waiting) == "string" then Core.Print(waiting) end
        return
    end
    if type(text) ~= "string" or isSecret(text) then text = "" end

    text = gsub(gsub(gsub(text, "^ +", ""), " +$", ""), "[A-Z]", lower)
    local word = WORDS[text]
    if word == "ready" then
        hand("ReadinessWindow", "Toggle")
    elseif word == "prepull" then
        hand("ReadinessWindow", "TogglePrePull")
    elseif word == "unlock" then
        Core.SetOption("locked", false)
    elseif word == "lock" then
        Core.SetOption("locked", true)
        hand("Arrange", "Test", false)
    elseif word == "test" then
        hand("Arrange", "Test", hand("Arrange", "Testing") ~= true)
    elseif word == "reset" then
        hand("Skeleton", "ResetSpots")
    elseif word == "plates" then
        hand("Bridge", "Plates")
    elseif word == "mouse" then
        hand("Bridge", "Mouse")
    elseif word == "privacy" then
        local nextOn = Core.Option("privacyEnabled") ~= true
        Core.SetOption("privacyEnabled", nextOn)
        local msg = hand("Text", "Get", nextOn and "privacyToggledOn" or "privacyToggledOff")
        if type(msg) == "string" then Core.Print(msg) end
    elseif find(text, "^lang") then
        local Text = ns.Text
        if type(Text) ~= "table" or type(Text.SetLanguage) ~= "function" then return end
        local alias = match(text, "^[^ ]+ +([^ ]+)")
        if not alias or hand("Text", "SetLanguage", alias) ~= true then Core.Print(LANG_USAGE) end
    else
        hand("Options", "Toggle")
    end
end

function Commands.Start()
    started = true
end

do
    local list = rawget(_G, "SlashCmdList")
    if type(list) == "table" then
        for i = 1, #SLASH do rawset(_G, "SLASH_BAYZUIUNITFRAMES" .. i, SLASH[i]) end
        list.BAYZUIUNITFRAMES = function(text) Commands.Run(text) end
    end
end

Core.Module("Commands", Commands)
