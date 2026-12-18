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
local Game = ns.Game
local has = Game.has
local pairs, tonumber = pairs, tonumber

local GameGroup = Core.Module("GameGroup", {})

local CLIENT = "IsInGroup IsInRaid GetNumGroupMembers UnitInParty UnitInRaid GetRaidRosterInfo UnitIsGroupLeader"
    .. " UnitGroupRolesAssigned UnitFrameUtil.UpdateUnitFrameRoleIcon GetReadyCheckStatus GetReadyCheckTimeLeft"
    .. " C_IncomingSummon.HasIncomingSummon C_IncomingSummon.IncomingSummonStatus UnitHasIncomingResurrection"
local SUMMON = {}

local function probe()
    ask(CLIENT)
    for key in pairs(SUMMON) do SUMMON[key] = nil end
    SUMMON[client("Enum", "SummonStatus", "Pending") or 1] = "pending"
    SUMMON[client("Enum", "SummonStatus", "Accepted") or 2] = "accepted"
    SUMMON[client("Enum", "SummonStatus", "Declined") or 3] = "declined"
    has.roles = there(api.UnitGroupRolesAssigned)
    has.rolePainter = there(api.UpdateUnitFrameRoleIcon)
    has.readyCheck = there(api.GetReadyCheckStatus)
    has.summon = there(api.HasIncomingSummon, api.IncomingSummonStatus)
    has.resurrection = there(api.UnitHasIncomingResurrection)
end
probe()

function GameGroup.Start() probe() end

function GameGroup.InGroup()
    return flag(try(api.IsInGroup))
end

function GameGroup.InRaid()
    return flag(try(api.IsInRaid))
end

function GameGroup.Size()
    return number(try(api.GetNumGroupMembers))
end

function GameGroup.IsMember(unit)
    if type(unit) == "table" then return unit.member == true end
    local party = flag(try(api.UnitInParty, unit))
    if party == true then return true end
    local s_index = try(api.UnitInRaid, unit)
    if not given(s_index) then return party end
    if plain(s_index) ~= nil then return true end
    return nil
end

function GameGroup.Subgroup(unit)
    if type(unit) == "table" then return number(unit.subgroup) end
    if type(unit) ~= "string" then return nil end

    local index = tonumber((unit:match("^raid(%d+)$")))
    if not index then index = number(try(api.UnitInRaid, unit)) end
    if not index then return nil end
    local _, _, subgroup = plain(try(api.GetRaidRosterInfo, index))
    return number(subgroup)
end

function GameGroup.IsLeader(unit)
    if type(unit) == "table" then return unit.leader == true end
    local grouped = flag(try(api.IsInGroup))
    if grouped == false then return false end
    local leader = flag(try(api.UnitIsGroupLeader, unit))
    if leader == false then return false end
    if leader == true and grouped == true then return true end
    return nil
end

local ROLES = { TANK = true, HEALER = true, DAMAGER = true }
local ROLE_ATLAS = { TANK = "roleicon-tiny-tank", HEALER = "roleicon-tiny-healer", DAMAGER = "roleicon-tiny-dps" }
GameGroup.ROLE_ATLAS = ROLE_ATLAS

local OPTIONS = {
    displayRoleIcon = true, displayRaidRoleIcon = false,
    textureMap = { TANK = ROLE_ATLAS.TANK, HEALER = ROLE_ATLAS.HEALER, DAMAGER = ROLE_ATLAS.DAMAGER, VEHICLE = "" },
}
local standIns = setmetatable({}, { __mode = "k" })

function GameGroup.Role(unit)
    if type(unit) == "table" then return unit.role and ROLES[unit.role] and unit.role or "NONE" end
    if not has.roles then return nil end
    return text(try(api.UnitGroupRolesAssigned, unit))
end

function GameGroup.PaintRole(texture, unit)
    if not has.rolePainter or type(unit) ~= "string" then return false end
    local standIn = standIns[texture]
    if not standIn then
        standIn = { roleIcon = texture, optionTable = OPTIONS }
        standIns[texture] = standIn
    end
    standIn.unit = unit
    return pass(api.UpdateUnitFrameRoleIcon, standIn)
end

function GameGroup.ReadyStatus(unit)
    if type(unit) == "table" then return text(unit.ready) or false end
    if not has.readyCheck then return nil end
    local s_status = try(api.GetReadyCheckStatus, unit)
    if not given(s_status) then return false end
    return text(s_status)
end

function GameGroup.ReadyTimeLeft()
    return number(try(api.GetReadyCheckTimeLeft))
end

function GameGroup.Summon(unit)
    if type(unit) == "table" then return text(unit.summon) or false end
    local coming = flag(try(api.HasIncomingSummon, unit))
    if coming ~= true then return coming end
    local status = number(try(api.IncomingSummonStatus, unit))
    if not status then return nil end
    return SUMMON[status] or false
end

function GameGroup.Resurrecting(unit)
    if type(unit) == "table" then return unit.resurrecting == true end
    return flag(try(api.UnitHasIncomingResurrection, unit))
end
