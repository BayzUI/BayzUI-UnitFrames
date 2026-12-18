local ADDON, ns = ...

local type, pairs, rawget, pcall, tostring = type, pairs, rawget, pcall, tostring
local format, find, concat = string.format, string.find, table.concat

local Core = ns.Core

local Bridge = {}

local PROVIDER = "BayzUI-UnitFrames"
local WINDOWS = { "BayzUIUnitFramesConfig", "BayzUIUnitFramesDonate" }
local SLASH = { "BAYZUIUNITFRAMES" }
local HEADER = "BayzUIUF_PartyHeader"
local HEADER_KEYS = { "showPlayer", "groupBy", "groupingOrder", "sortMethod", "point", "xOffset", "yOffset" }
local RANKED = { target = true, focus = true, targettarget = true }
local DEPTH = 8
local MOUSE_KEY, MOUSE_LINES, MOUSE_CHAIN = "Bridge.mouse", 10, 4

local started = false

local function isSecret(value)
    local fn = rawget(_G, "issecretvalue")
    if type(fn) == "function" and fn(value) == true then return true end
    fn = rawget(_G, "issecrettable")
    return type(fn) == "function" and type(value) == "table" and fn(value) == true
end

local function plain(value)
    if isSecret(value) then return nil end
    return value
end

local function show(value)
    if value == nil or isSecret(value) then return "?" end
    return tostring(value)
end

local function method(object, name, ...) return object[name](object, ...) end

local function read(frame, name, ...)
    local kind = type(frame)
    if kind ~= "table" and kind ~= "userdata" then return nil end
    local ok, value = pcall(method, frame, name, ...)
    if ok then return value end
    return nil
end

local function member(object, name) return object[name] end

local function isWidget(value)
    if type(rawget(value, 0)) == "userdata" then return true end
    local ok, fn = pcall(member, value, "GetObjectType")
    return ok and type(fn) == "function"
end

local function copy(value, depth, seen)
    if isSecret(value) then return "secret" end
    local kind = type(value)
    if kind == "table" then
        if depth > DEPTH or seen[value] or isWidget(value) then return nil end
        seen[value] = true
        local out = {}
        for key, inner in pairs(value) do
            local keyKind = type(key)
            if not isSecret(key) and (keyKind == "string" or keyKind == "number" or keyKind == "boolean") then
                out[key] = copy(inner, depth + 1, seen)
            end
        end
        seen[value] = nil
        return out
    elseif kind == "string" or kind == "number" or kind == "boolean" then
        return value
    end
    return nil
end

local function ask(moduleName, name, ...)
    local module = ns[moduleName]
    local fn = type(module) == "table" and module[name] or nil
    if type(fn) ~= "function" then return nil end
    local ok, value = Core.Call(fn, ...)
    if ok then return value end
    return nil
end

local function real(view)
    local Skeleton = ns.Skeleton
    if Skeleton and type(Skeleton.Button) == "function" then return Skeleton.Button(view.key) == view.button end
    return not find(view.key, "^preview%.")
end

local function each(fn, group)
    local View = ns.View
    if View and type(View.Each) == "function" then View.Each(fn, group) end
end

local function frames()
    local out = {}
    local registry = rawget(_G, "ClickCastFrames")
    local ranks = Core.Option("classification") == true
    each(function(view)
        if not real(view) then return end
        local button = view.button
        local row = {
            key = view.key, unit = view.token, name = read(button, "GetName"),
            shown = read(button, "IsShown"), visible = read(button, "IsVisible"), alpha = read(button, "GetAlpha"),
            contentAlpha = view.content and read(view.content, "GetAlpha") or nil,
            inHeader = view.group ~= nil and not view.pet, slot = view.slot,
            enabled = Core.Enabled(view.root) == true,
            clickCast = type(registry) == "table" and registry[button] == true,
            mouseWheel = read(button, "IsMouseWheelEnabled"),
        }
        local facts = ask("Paint", "Facts", view)
        if type(facts) == "table" then
            row.rank, row.rankBorder = facts.rank, facts.rankBorder
        elseif ranks and RANKED[view.key] and view.shown and view.token then
            row.rank = ask("Game", "Rank", view.token)
        end
        out[#out + 1] = row
    end)
    return out
end

local function auras()
    local out = {}
    out.supported = ask("Auras", "Available")
    if out.supported == nil then out.supported = ask("GameAuras", "Supported") end
    out.restricted = ask("Auras", "Restricted")
    if out.restricted == nil then out.restricted = ask("GameAuras", "Restricted") end
    if type(ns.Auras) ~= "table" then return out end
    each(function(view)
        if real(view) then out[view.key] = ask("Auras", "Facts", view) end
    end)
    return out
end

local function party()
    local out = { slots = {} }
    local header = rawget(_G, HEADER)
    if header then
        for i = 1, #HEADER_KEYS do out[HEADER_KEYS[i]] = read(header, "GetAttribute", HEADER_KEYS[i]) end
        out.shown = read(header, "IsShown")
    end
    local holder = ask("Skeleton", "Root", "party")
    if holder then out.holderShown = read(holder, "IsShown") end
    each(function(view)
        if real(view) and not view.pet and view.slot then
            out.slots[view.slot] = { unit = view.token, shown = read(view.button, "IsShown") }
        end
    end, "party")
    return out
end

local function raid()
    local out = { groups = {} }
    local holder = ask("Skeleton", "Root", "raid")
    if holder then out.holderShown = read(holder, "IsShown") end
    each(function(view)
        if real(view) and not view.pet and view.sub and view.slot then
            local group = out.groups[view.sub]
            if not group then
                group = {}
                out.groups[view.sub] = group
            end
            group[view.slot] = { unit = view.token, shown = read(view.button, "IsShown") }
        end
    end, "raid")
    return out
end

local function state()
    local out = {
        started = started,
        locked = Core.Option("locked"),
        clickCaster = rawget(_G, "ClickCastHeader") ~= nil,
        editing = ask("Arrange", "Editing"),
        testing = ask("Arrange", "Testing"),
        kick = ask("Cast", "Summary"),
        blizzard = ask("Native", "Describe"),
        plates = ask("Plates", "Describe"),
        overlapCVar = ask("Plates", "OverlapCVar"),
        roles = ask("Roles", "Summary"),
        resources = ask("Resources", "Summary"),
    }
    if type(ns.Skeleton) == "table" then
        local made = ask("Skeleton", "Root", "player") ~= nil
        local waits = ask("Skeleton", "Pending") == true
        out.configured, out.waitingAfterCombat = made, waits
        out.laidOut, out.visibility = made and not waits, made and not waits
    end
    local db = Core.db
    if type(db) == "table" and type(db.cvars) == "table" then out.cvars = db.cvars end
    return out
end

local function provide(fn)
    return function()
        local ok, value = Core.Call(fn)
        if not ok then return nil end
        return copy(value, 1, {})
    end
end

local provider = {
    api = 1,
    Windows = provide(function() return WINDOWS end),
    Slash = provide(function() return SLASH end),
    Frames = provide(frames),
    Auras = provide(auras),
    Party = provide(party),
    Raid = provide(raid),
    State = provide(state),
}

local function handOver()
    local api = rawget(_G, "BayzUI_DevAPI")
    if type(api) ~= "table" then
        api = {}
        rawset(_G, "BayzUI_DevAPI", api)
    end
    if type(api.addons) ~= "table" then api.addons = {} end
    api.addons[PROVIDER] = provider
end
handOver()

local ticks = 0

local function chain(frame)
    if frame == nil then return "-" end
    local parts, current = {}, frame
    for _ = 1, MOUSE_CHAIN do
        if current == nil then break end
        local name = plain(read(current, "GetName"))
        if type(name) ~= "string" then name = plain(read(current, "GetObjectType")) end
        if type(name) ~= "string" then name = "?" end
        if plain(read(current, "IsMouseEnabled")) == true then name = name .. "*" end
        parts[#parts + 1] = name
        current = plain(read(current, "GetParent"))
    end
    return concat(parts, " < ")
end

local function mouseTick(_, clock)
    ticks = ticks + 1
    local token = "mouseover"
    local exists = ask("Game", "Exists", token)
    local name, info = "", ""
    if exists == true then
        name = plain(ask("Game", "Name", token))
        if type(name) ~= "string" then name = "" end
        info = format(" help=%s dead=%s visible=%s connected=%s phase=%s pvp=%s",
            show(ask("GameBridge", "CanAssist", token)), show(ask("Game", "IsDead", token)),
            show(ask("GameInspect", "Visible", token)), show(ask("GameInspect", "Connected", token)),
            show(ask("GameBridge", "Phase", token)), show(ask("GameBridge", "IsPvP", token)))
    end
    Core.Print(format("%d) mouseover=%s %s%s | %s", ticks, show(exists), name, info,
        chain(ask("GameBridge", "Focus"))))
    if ticks >= MOUSE_LINES then clock:Stop() end
end

function Bridge.Mouse()
    ticks = 0
    Core.Print("mouse check: 10 s (* = takes the mouse)")
    local clock = Core.Clock(MOUSE_KEY, 1, mouseTick)
    clock:Stop()
    clock:Start()
end

function Bridge.Plates()
    local answer = ask("Plates", "Describe", "target")
    if type(answer) ~= "table" or isSecret(answer) or answer[1] == nil then
        Core.Print("no nameplate for the target")
        return
    end
    for i = 1, #answer do
        local row = answer[i]
        if type(row) == "table" and not isSecret(row) then
            local name = plain(row.name)
            Core.Print(format("%s %s forbidden=%s visible=%s alpha=%s", show(row.label),
                type(name) == "string" and name or "?", show(row.forbidden), show(row.visible), show(row.alpha)))
        else
            Core.Print(show(row))
        end
    end
    Core.Print("blocked=" .. show(answer.blocked))
end

function Bridge.Start()
    started = true
    handOver()
end

Core.Module("Bridge", Bridge)
