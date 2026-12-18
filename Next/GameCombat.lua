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

local GameCombat = Core.Module("GameCombat", {})

local CLIENT = "UnitThreatSituation UnitDetailedThreatSituation C_CurveUtil.EvaluateColorValueFromBoolean"
    .. " UnitInRange UnitPhaseReason C_Spell.IsSpellInRange UnitHealthMax CreateUnitHealPredictionCalculator"
    .. " UnitGetDetailedHealPrediction UnitGetIncomingHeals UnitGetTotalAbsorbs"
local CLAMP
local calculator

local function probe()
    ask(CLIENT)
    CLAMP = client("Enum", "UnitIncomingHealClampMode", "MaximumHealth")
    has.threat = there(api.UnitThreatSituation)
    has.tanking = there(api.UnitDetailedThreatSituation, api.EvaluateColorValueFromBoolean)
    has.range = there(api.UnitInRange)
    has.phase = there(api.UnitPhaseReason)
    has.corpseRange = there(api.IsSpellInRange)
    has.healCalculator = there(api.CreateUnitHealPredictionCalculator, api.UnitGetDetailedHealPrediction)
    has.incomingHeals = there(api.UnitGetIncomingHeals)
    has.absorbs = there(api.UnitGetTotalAbsorbs)
    if not calculator then calculator = nil end
end
probe()

function GameCombat.Start() probe() end

function GameCombat.Threat(who, mob)
    if type(who) == "table" then return number(who.threat) or 0 end
    if not has.threat or type(who) ~= "string" then return nil end
    local s_status = try(api.UnitThreatSituation, who, mob)
    if not given(s_status) then return 0 end
    return number(s_status)
end

function GameCombat.TankingColor(widget, method, who, mob, hot, cold, alpha)
    if not has.tanking or type(who) ~= "string" or type(mob) ~= "string" then return false end
    local s_tanking = try(api.UnitDetailedThreatSituation, who, mob)
    if not given(s_tanking) then return false end
    local s_r = try(api.EvaluateColorValueFromBoolean, s_tanking, hot[1], cold[1])
    local s_g = try(api.EvaluateColorValueFromBoolean, s_tanking, hot[2], cold[2])
    local s_b = try(api.EvaluateColorValueFromBoolean, s_tanking, hot[3], cold[3])
    if not (given(s_r) and given(s_g) and given(s_b)) then return false end
    return pass(method, widget, s_r, s_g, s_b, alpha)
end

local RESURRECTION = { PRIEST = 2006, SHAMAN = 2008, PALADIN = 7328, DRUID = 20484 }

function GameCombat.FadeByRange(frame, unit, near, far)
    near, far = near or 1, far or 0.45
    if type(unit) ~= "string" or unit == "player" or Game.Exists(unit) == false or Game.Same(unit, "player") == true
        or Game.IsOffline(unit) == true then
        frame:SetAlpha(near)
        return
    end
    if plain(try(api.UnitPhaseReason, unit)) ~= nil then
        frame:SetAlpha(far)
        return
    end
    if Game.IsDead(unit) == true then
        local spell = RESURRECTION[Game.MyClass() or ""]
        if spell then
            local s_reach = try(api.IsSpellInRange, spell, unit)
            if given(s_reach) and pass("SetAlphaFromBoolean", frame, s_reach, near, far) then return end
        end
    end
    local s_inRange, s_checked = try(api.UnitInRange, unit)
    if not given(s_inRange) or flag(s_checked) == false then
        frame:SetAlpha(near)
        return
    end
    if pass("SetAlphaFromBoolean", frame, s_inRange, near, far) then return end
    if flag(s_inRange) == false then frame:SetAlpha(far) else frame:SetAlpha(near) end
end

local function feed(bar, s_most, s_value)
    if given(s_most) and given(s_value) and pass("SetMinMaxValues", bar, 0, s_most) and pass("SetValue", bar, s_value) then
        return true
    end
    bar:SetValue(0)
    return false
end

function GameCombat.FillHeals(mine, others, unit)
    if type(unit) ~= "string" then
        mine:SetValue(0)
        others:SetValue(0)
        return false
    end
    local s_most = try(api.UnitHealthMax, unit)
    if calculator == nil then
        calculator = false
        if has.healCalculator then
            local made = plain(try(api.CreateUnitHealPredictionCalculator))
            if made ~= nil then
                if CLAMP ~= nil then pass("SetIncomingHealClampMode", made, CLAMP) end
                calculator = made
            end
        end
    end
    if calculator and pass(api.UnitGetDetailedHealPrediction, unit, "player", calculator) then
        local s_all, s_mine, s_others = try(calculator.GetIncomingHeals, calculator)
        if given(s_mine) or given(s_others) then
            local a, b = feed(mine, s_most, s_mine), feed(others, s_most, s_others)
            return a or b
        end
    end

    local s_total = try(api.UnitGetIncomingHeals, unit)
    local total = plain(s_total)
    if type(total) == "number" then
        local s_own = try(api.UnitGetIncomingHeals, unit, "player")
        local rest = total - (number(s_own) or 0)
        local a, b = feed(mine, s_most, s_own), feed(others, s_most, rest > 0 and rest or 0)
        return a or b
    end

    local a, b = feed(mine, s_most, s_total), feed(others, s_most, nil)
    return a or b
end

function GameCombat.FillShield(bar, unit)
    if type(unit) ~= "string" then
        bar:SetValue(0)
        return false
    end
    return feed(bar, try(api.UnitHealthMax, unit), try(api.UnitGetTotalAbsorbs, unit))
end
