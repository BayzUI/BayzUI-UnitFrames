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

local GameAuras = Core.Module("GameAuras", {})

local CLIENT = "C_Secrets.ShouldAurasBeSecret C_AddOns.IsAddOnLoaded C_AddOns.LoadAddOn CreateFrame UnitIsVisible"
    .. " UnitHealthPercent C_CurveUtil.CreateColorCurve CreateColor"
local MODULE = "Blizzard_AuraContainer"
local FLOW
local KEEP
local supported
local spare
local curve

local function probe()
    ask(CLIENT)
    FLOW = client("AnchorUtil", "FlowDirection")
    if type(FLOW) ~= "table" then FLOW = nil end
    KEEP = client("Enum", "CustomAuraButtonDispelTypeTextureStyle", "PreserveAsset")
    has.auraSecrets = there(api.ShouldAurasBeSecret)
    has.auraFlow = FLOW ~= nil and there(FLOW.Right, FLOW.Down)
    has.auraFlowLeft = has.auraFlow and there(FLOW.Left)
    has.auraFlowUp = has.auraFlow and there(FLOW.Up)
    has.auraTint = KEEP ~= nil
    has.sight = there(api.UnitIsVisible)
    has.lowHealth = there(api.UnitHealthPercent, api.CreateColorCurve, api.CreateColor)
    if supported == nil then
        has.auraLive = false
        has.auraSlots = false
    end
end
probe()

function GameAuras.Start() probe() end

function GameAuras.Restricted()
    if has.auraSecrets then return flag(try(api.ShouldAurasBeSecret)) end
    if Core.InCombat() then return true end
    local inside = Game.InInstance()
    return inside
end

function GameAuras.InSight(unit)
    if type(unit) ~= "string" then return nil end
    return flag(try(api.UnitIsVisible, unit))
end

local function make(parent)
    local made = plain(try(api.CreateFrame, "AuraContainer", nil, parent, "CustomAuraContainerTemplate"))
    if type(made) ~= "table" or type(made.AddAuraGroup) ~= "function" then return nil end
    return made
end

local function learn(made)
    supported = true
    has.auraLive = there(made.SetAuraGroupFilterString, made.SetAuraGroupLayout, made.SetAuraGroupMaxFrameCount)
    has.auraSlots = there(made.AddAuraSlot)
end

function GameAuras.Supported()
    if supported ~= nil then return supported end
    if flag(try(api.IsAddOnLoaded, MODULE)) == false then try(api.LoadAddOn, MODULE) end
    if not has.auraFlow then probe() end
    if not has.auraFlow then
        supported = false
        return false
    end
    local made = make(client("UIParent"))
    if made then
        learn(made)
        pass("Hide", made)
        spare = made
    elseif not Core.InCombat() then
        supported = false
    end
    return supported
end

function GameAuras.NewContainer(parent)
    if type(parent) ~= "table" or GameAuras.Supported() == false then return nil, "never" end
    local made = spare
    spare = nil
    if made then
        pass("SetParent", made, parent)
    else
        made = make(parent)
        if not made then
            if Core.InCombat() then return nil, "combat" end
            if supported == nil then supported = false end
            return nil, "never"
        end
        if supported == nil then learn(made) end
    end
    pass("Show", made)
    return made
end

function GameAuras.Flow(container, anchor, across, down, line)
    if not FLOW or type(container) ~= "table" then return false end
    local done = pass("SetFlowLayoutAnchorPoint", container, anchor)
    done = pass("SetFlowLayoutGrowthDirection", container, FLOW[across or "Right"] or FLOW.Right,
        FLOW[down or "Down"] or FLOW.Down) and done
    if line then done = pass("SetFlowLayoutMaximumLineSize", container, line) and done end
    return done
end

local function layoutOf(size, gap, newLine)
    return { elementWidth = size, elementHeight = size, elementSpacing = gap, lineSpacing = gap,
        forceNewLine = newLine and true or nil }
end

local function guarded(style)
    if type(style) ~= "function" then return nil end
    return function(button) Core.Call(style, button) end
end

local function added(container, key, filter, options)
    if pass("AddAuraGroup", container, key, filter, options) then return true end
    return flag(try(container.HasAuraGroup, container, key)) == true
end

function GameAuras.AddGroup(container, key, filters, look)
    if type(container) ~= "table" or type(look) ~= "table" or key == nil then return nil end
    local single = type(filters) == "string" and filters or nil
    if not single and type(filters) ~= "table" then return nil end
    local list
    if type(look.exclude) == "table" then
        list = { excludeSpellIDs = look.exclude }
    elseif type(look.include) == "table" then
        list = { includeSpellIDs = look.include }
    end
    local options = { maxFrameCount = number(look.count) or 0, layout = layoutOf(look.size, look.gap, look.newLine),
        initializeFrame = guarded(look.style) }
    local i = 1
    while true do
        local filter = single or filters[i]
        if type(filter) ~= "string" then return nil end
        if list then
            options.candidateFilters = list
            if added(container, key, filter, options) then return filter, true end
            options.candidateFilters = nil
        end
        if not (list and look.listed) and added(container, key, filter, options) then return filter, list == nil end
        if single then return nil end
        i = i + 1
    end
end

function GameAuras.AddSlot(container, key, filter, dispel, style)
    if type(container) ~= "table" or type(filter) ~= "string" or type(dispel) ~= "string" then return false end
    if not has.auraSlots then return false end
    return pass("AddAuraSlot", container, key, filter,
        { candidateFilters = { includeDispelTypes = { [dispel] = true } }, initializeFrame = guarded(style) })
end

function GameAuras.SetFilter(container, key, filter)
    if not has.auraLive then return false end
    return pass("SetAuraGroupFilterString", container, key, filter)
end

function GameAuras.SetLayout(container, key, size, gap, newLine)
    if not has.auraLive then return false end
    return pass("SetAuraGroupLayout", container, key, layoutOf(size, gap, newLine))
end

local SORTS = { debuffs = "UnitFrameDebuff" }
function GameAuras.Sort(container, key, how)
    if type(container) ~= "table" or SORTS[how] == nil then return false end
    local enum = rawget(_G, "Enum")
    local methods = type(enum) == "table" and rawget(enum, "AuraContainerSortMethod")
    local directions = type(enum) == "table" and rawget(enum, "AuraContainerSortDirection")
    local method = type(methods) == "table" and number(rawget(methods, SORTS[how])) or nil
    if method == nil then return false end
    local direction = type(directions) == "table" and number(rawget(directions, "Normal")) or nil
    return pass("SetAuraGroupSortMethod", container, key, method, direction)
end

function GameAuras.SetCount(container, key, count)
    if not has.auraLive then return false end
    return pass("SetAuraGroupMaxFrameCount", container, key, count)
end

function GameAuras.SetLine(container, line)
    if type(container) ~= "table" then return false end
    return pass("SetFlowLayoutMaximumLineSize", container, line)
end

function GameAuras.SetUnit(container, unit)
    if type(container) ~= "table" then return false end
    return pass("SetUnit", container, type(unit) == "string" and unit or "none")
end

function GameAuras.Unit(container)
    if type(container) ~= "table" then return nil end
    return text(try(container.GetUnit, container))
end

function GameAuras.Read(container)
    if type(container) ~= "table" then return false end
    return pass("UpdateAllAuras", container)
end

function GameAuras.Wire(button, icon, cooldown, count, tint)
    if type(button) ~= "table" then return false end
    local wired = pass("SetIcon", button, icon)
    if cooldown then pass("SetDurationCooldown", button, cooldown) end
    if count then pass("SetApplicationCount", button, count, {}) end
    if tint and KEEP ~= nil then
        pass("AddDispelTypeTexture", button, tint,
            { style = KEEP, showWhenHarmful = true, showWhenHelpful = false, showWithoutDispelType = true })
    end
    return wired
end

function GameAuras.Resize(button, size)
    if type(button) ~= "table" or type(size) ~= "number" then return false end
    if GameAuras.Restricted() ~= false then return nil end
    return pass("SetSize", button, size, size)
end

function GameAuras.Mouse(frame, mode)
    if type(frame) ~= "table" then return false end
    if mode == "off" then return pass("EnableMouse", frame, false) end
    local done = pass("SetMouseClickEnabled", frame, false)
    done = pass("SetMouseMotionEnabled", frame, true) and done
    if mode == "pass" or mode == "hit" then
        -- the client blocks both propagate calls in a fight, and pcall does not hide a block
        if Core.InCombat() then return false end
        done = pass("SetPropagateMouseClicks", frame, true) and done
        if mode == "hit" then done = pass("SetPropagateMouseMotion", frame, true) and done end
    end
    return done
end

function GameAuras.Level(frame)
    if type(frame) ~= "table" then return nil end
    return number(try(frame.GetFrameLevel, frame))
end

function GameAuras.Shown(frame)
    if type(frame) ~= "table" then return nil end
    return flag(try(frame.IsShown, frame))
end

function GameAuras.Visible(frame)
    if type(frame) ~= "table" then return nil end
    return flag(try(frame.IsVisible, frame))
end

GameAuras.DISPEL = { "Magic", "Curse", "Disease", "Poison" }
GameAuras.DISPEL_COLOR = {
    Magic = { 0.20, 0.60, 1.00 }, Curse = { 0.60, 0.00, 1.00 }, Disease = { 0.60, 0.40, 0.00 }, Poison = { 0.00, 0.60, 0.00 },
}

local LOW = 0.35

local function lowCurve()
    if curve ~= nil then return curve end
    curve = false
    if not has.lowHealth then return false end
    local made = plain(try(api.CreateColorCurve))
    if type(made) ~= "table" then return false end
    local linear = client("Enum", "LuaCurveType", "Linear")
    if linear ~= nil then pass("SetType", made, linear) end
    if pass("AddPoint", made, 0, plain(try(api.CreateColor, 0.9, 0.9, 0.9, 1)))
        and pass("AddPoint", made, LOW, plain(try(api.CreateColor, 0.35, 0.35, 0.35, 1)))
        and pass("AddPoint", made, LOW + 0.001, plain(try(api.CreateColor, 0, 0, 0, 1)))
        and pass("AddPoint", made, 1, plain(try(api.CreateColor, 0, 0, 0, 1))) then
        curve = made
    end
    return curve
end

function GameAuras.LowHealth(texture, unit)
    if type(unit) ~= "string" or type(texture) ~= "table" then return false end
    local with = lowCurve()
    if not with then return false end
    return pass("SetVertexColor", texture, rgb(try(api.UnitHealthPercent, unit, true, with)))
end

function GameAuras.Blow(action)
    local word = text(action)
    if word == "WOUND" then return "hit" end
    if word == "HEAL" then return "heal" end
    return nil
end
