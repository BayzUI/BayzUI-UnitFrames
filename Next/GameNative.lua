local ADDON, ns = ...

local type, select, pcall, rawget, error, tostring, setmetatable = type, select, pcall, rawget, error, tostring, setmetatable
local issecretvalue, issecrettable = rawget(_G, "issecretvalue"), rawget(_G, "issecrettable")

local function secret(value)
    if issecretvalue and issecretvalue(value) then return true end
    return issecrettable ~= nil and type(value) == "table" and issecrettable(value) == true
end
local function given(value)
    return secret(value) or value ~= nil
end
local function plain(...)
    local n = select("#", ...)
    if n == 0 then return end
    local value = ...
    if secret(value) then value = nil end
    if n == 1 then return value end
    return value, plain(select(2, ...))
end
local function flag(value)
    if secret(value) then return nil end
    if value == true or value == false then return value end
    if type(value) == "number" then return value ~= 0 end
    return nil
end
local function results(ok, ...)
    if ok then return ... end
end
local function try(fn, ...)
    if type(fn) ~= "function" then return end
    return results(pcall(fn, ...))
end
local function pass(method, widget, ...)
    local fn = method
    if type(method) == "string" then
        local kind = type(widget)
        if kind ~= "table" and kind ~= "userdata" then return false end
        fn = widget[method]
    end
    if type(fn) ~= "function" then return false end
    return (pcall(fn, widget, ...))
end
local function number(value) return not secret(value) and type(value) == "number" and value or nil end
local function text(value) return not secret(value) and type(value) == "string" and value or nil end
local function channels(color) return color.r, color.g, color.b end
local function rgb(color)
    if type(color) ~= "table" or secret(color) then return end
    return results(pcall(channels, color))
end
local function client(name, ...)
    local found = rawget(_G, name)
    for i = 1, select("#", ...) do
        if type(found) ~= "table" then return nil end
        found = rawget(found, (select(i, ...)))
    end
    return found
end
local function there(...)
    for i = 1, select("#", ...) do
        local value = select(i, ...)
        if value == nil or value == false then return false end
    end
    return true
end
local api = setmetatable({}, { __index = function(_, name)
    error("the client function " .. tostring(name) .. " was never asked for", 2)
end })
local function ask(names)
    for name in names:gmatch("%S+") do
        local space, member = name:match("^(.+)%.([^.]+)$")
        local found
        if space then found = client(space, member) else found = client(name) end
        api[member or name] = type(found) == "function" and found or false
    end
end

local Core = ns.Core

local GameNative = Core.Module("GameNative", {})

local CLIENT = "UnitIsEnemy UnitIsFriend IsTargetLoose C_PlayerInteractionManager.IsReplacingUnit"

local function probe()
    ask(CLIENT)
end
probe()

function GameNative.Start() probe() end

function GameNative.IsEnemy(unit)
    if type(unit) == "table" then return unit.attackable == true end
    if type(unit) ~= "string" then return false end
    return flag(try(api.UnitIsEnemy, unit, "player"))
end

function GameNative.IsFriend(unit)
    if type(unit) == "table" then
        return unit.attackable ~= true and type(unit.reaction) == "number" and unit.reaction >= 5
    end
    if type(unit) ~= "string" then return false end
    return flag(try(api.UnitIsFriend, "player", unit))
end

function GameNative.Replacing()
    return flag(try(api.IsReplacingUnit))
end

function GameNative.TargetLoose()
    return flag(try(api.IsTargetLoose))
end
