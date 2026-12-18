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
local has, POWER = Game.has, Game.POWER
local GetTime = GetTime

local GameCast = Core.Module("GameCast", {})

local CLIENT = "UnitCastingInfo UnitChannelInfo UnitCastingDuration UnitChannelDuration"
    .. " C_CurveUtil.EvaluateColorValueFromBoolean C_Spell.GetSpellCooldown C_Spell.GetSpellCooldownDuration"
    .. " C_Spell.GetSpellPowerCost GetComboPoints UnitPower UnitPowerMax UnitPowerPercent HasPetUI"
    .. " C_Item.GetItemIconByID GetItemIcon"
local ELAPSED, REMAINING
local SCALE100
local percent = false
local GCD = 1.5
local SAMPLE_POINTS = 3

local function probe()
    ask(CLIENT)

    ask("C_Item.GetItemCount")
    if not api.GetItemCount then ask("GetItemCount") end
    ask("C_PetInfo.GetPetHappiness")
    if not api.GetPetHappiness then ask("GetPetHappiness") end
    ELAPSED = client("Enum", "StatusBarTimerDirection", "ElapsedTime")
    REMAINING = client("Enum", "StatusBarTimerDirection", "RemainingTime")
    SCALE100 = client("CurveConstants", "ScaleTo100")
    percent = there(api.UnitPowerPercent, SCALE100)
    has.castTimer = there(api.UnitCastingDuration, api.UnitChannelDuration)
    has.castFold = there(api.EvaluateColorValueFromBoolean)
    has.cooldown = there(api.GetSpellCooldown) or there(api.GetSpellCooldownDuration)
    has.spellCost = there(api.GetSpellPowerCost)
    has.happiness = there(api.HasPetUI, api.GetPetHappiness)
end
probe()

function GameCast.Start() probe() end

local function answer(object, name)
    return object[name](object)
end

local function fold(widget, method, s_flag, yes, no)
    local s_r = try(api.EvaluateColorValueFromBoolean, s_flag, yes[1], no[1])
    local s_g = try(api.EvaluateColorValueFromBoolean, s_flag, yes[2], no[2])
    local s_b = try(api.EvaluateColorValueFromBoolean, s_flag, yes[3], no[3])
    if not (given(s_r) and given(s_g) and given(s_b)) then return false end
    return pass(method, widget, s_r, s_g, s_b)
end

function GameCast.Casting(unit)
    if type(unit) ~= "string" then return nil end
    if given(try(api.UnitCastingInfo, unit)) then return "cast" end
    if given(try(api.UnitChannelInfo, unit)) then return "channel" end
    return nil
end

local function draw(to, colors, kind, s_name, s_icon, s_start, s_finish, s_locked)
    if not pass("SetText", to.text, s_name) then to.text:SetText("") end
    pass("SetTexture", to.icon, s_icon)
    local normal, grey = colors[kind], colors.locked
    local locked
    if secret(s_locked) then

        if not (has.castFold and fold(to.bar, "SetStatusBarColor", s_locked, grey, normal)) then
            to.bar:SetStatusBarColor(normal[1], normal[2], normal[3])
        end
        if not pass("SetAlphaFromBoolean", to.shield, s_locked, 1, 0) then to.shield:SetAlpha(0) end
    else
        locked = flag(s_locked) == true
        local color = locked and grey or normal
        to.bar:SetStatusBarColor(color[1], color[2], color[3])
        to.shield:SetAlpha(locked and 1 or 0)
    end
    local start, finish = number(s_start), number(s_finish)
    if start and finish then return kind, locked, start / 1000, finish / 1000 end
    return kind, locked, nil, nil
end

function GameCast.Draw(unit, to, colors)
    if type(unit) ~= "string" then return nil end

    local s_name, s_text, s_icon, s_start, s_finish, s_trade, s_cast, s_locked = try(api.UnitCastingInfo, unit)
    if given(s_name) then return draw(to, colors, "cast", s_name, s_icon, s_start, s_finish, s_locked) end

    local s_what, s_words, s_picture, s_from, s_till, s_craft, s_shut = try(api.UnitChannelInfo, unit)
    if given(s_what) then return draw(to, colors, "channel", s_what, s_picture, s_from, s_till, s_shut) end
    return nil
end

local timers = setmetatable({}, { __mode = "k" })

local function run(bar, s_duration, direction)
    if not given(s_duration) then return false end
    if not pass("SetTimerDuration", bar, s_duration, nil, direction) then return false end
    local kept = plain(s_duration)
    local kind = type(kept)
    if kind == "table" or kind == "userdata" then timers[bar] = kept else timers[bar] = nil end
    return true
end

function GameCast.Run(bar, unit, kind)
    if not has.castTimer or type(unit) ~= "string" then return false end
    if kind == "channel" then return run(bar, try(api.UnitChannelDuration, unit), REMAINING) end
    return run(bar, try(api.UnitCastingDuration, unit), ELAPSED)
end

function GameCast.Stop(bar)
    timers[bar] = nil
    pass("ClearTimerDuration", bar)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
end

function GameCast.WriteLeft(fontString, bar)
    local duration = timers[bar]
    if duration ~= nil then
        local s_left = try(answer, duration, "GetRemainingDuration")
        if given(s_left) and pass("SetFormattedText", fontString, "%.1f", s_left) then return true end
    end
    fontString:SetText("")
    return false
end

local function showIfOpen(frame, s_locked)
    if not secret(s_locked) then return false end
    return pass("SetAlphaFromBoolean", frame, s_locked, 0, 1)
end

function GameCast.ShowIfOpen(frame, unit, kind)
    if type(unit) ~= "string" then return false end
    if kind == "channel" then
        local s_what, s_words, s_picture, s_from, s_till, s_craft, s_shut = try(api.UnitChannelInfo, unit)
        return showIfOpen(frame, s_shut)
    end
    local s_name, s_text, s_icon, s_start, s_finish, s_trade, s_cast, s_locked = try(api.UnitCastingInfo, unit)
    return showIfOpen(frame, s_locked)
end

local function cooldownObject(id)
    if not api.GetSpellCooldownDuration then return nil end
    local object = plain(try(api.GetSpellCooldownDuration, id, true))
    if object == nil then object = plain(try(api.GetSpellCooldownDuration, id)) end
    local kind = type(object)
    if kind == "table" or kind == "userdata" then return object end
    return nil
end

function GameCast.KickState(id)
    if type(id) ~= "number" then return nil end
    local info = plain(try(api.GetSpellCooldown, id))
    if type(info) == "table" then
        local start, duration = number(info.startTime), number(info.duration)
        if start and duration then
            if duration <= GCD or flag(info.isOnGCD) == true then return "ready" end
            local left = start + duration - GetTime()
            if left <= 0 then return "ready" end
            return "cooldown", left
        end
        if secret(info.isActive) then return nil end
        local active = flag(info.isActive)
        if active ~= nil then return active and "cooldown" or "ready" end
    end
    local object = cooldownObject(id)
    if object ~= nil then
        local s_zero = try(answer, object, "IsZero")
        if secret(s_zero) then return nil end
        local zero = flag(s_zero)
        if zero ~= nil then return zero and "ready" or "cooldown" end
    end
    return nil
end

local function tintAll(marks, count, s_flag, yes, no)
    if not has.castFold then return false end
    local s_r = try(api.EvaluateColorValueFromBoolean, s_flag, yes[1], no[1])
    local s_g = try(api.EvaluateColorValueFromBoolean, s_flag, yes[2], no[2])
    local s_b = try(api.EvaluateColorValueFromBoolean, s_flag, yes[3], no[3])
    if not (given(s_r) and given(s_g) and given(s_b)) then return false end
    for i = 1, count do
        local mark = marks[i]
        local strong, faint = mark.strong, mark.faint
        for n = 1, #strong do pass("SetVertexColor", strong[n], s_r, s_g, s_b, 1) end
        for n = 1, #faint do pass("SetVertexColor", faint[n], s_r, s_g, s_b, mark.dim) end
        pass("SetTextColor", mark.label, s_r, s_g, s_b)
    end
    return true
end

function GameCast.KickTint(id, ready, busy, marks, count)
    if type(id) ~= "number" then return false end
    local info = plain(try(api.GetSpellCooldown, id))
    if type(info) == "table" then
        if number(info.startTime) and number(info.duration) then return false end
        if secret(info.isActive) then return tintAll(marks, count, info.isActive, busy, ready) end
        if flag(info.isActive) ~= nil then return false end
    end
    local object = cooldownObject(id)
    if object ~= nil then
        local s_zero = try(answer, object, "IsZero")
        if secret(s_zero) then return tintAll(marks, count, s_zero, ready, busy) end
    end
    return false
end

local function feedPips(pips, s_count)
    local count = number(s_count)
    if count == nil and not secret(s_count) then return false, nil end
    local fed = true
    for i = 1, #pips do
        if not pass("SetValue", pips[i], s_count) then
            pips[i]:SetValue(0)
            fed = false
        end
    end
    return fed, count
end

function GameCast.FillCombo(pips, unit)
    if type(unit) == "table" then return feedPips(pips, SAMPLE_POINTS) end
    if type(unit) ~= "string" then return false, nil end

    local s_count = try(api.GetComboPoints, unit, "target")
    if given(s_count) then return feedPips(pips, s_count) end
    return feedPips(pips, try(api.UnitPower, unit, POWER.COMBO))
end

local top = setmetatable({}, { __mode = "k" })

local function setRange(bar, most)
    if top[bar] ~= most then
        bar:SetMinMaxValues(0, most)
        top[bar] = most
    end
end

function GameCast.FillMana(bar)
    if percent then
        local s_share = try(api.UnitPowerPercent, "player", POWER.MANA, true, SCALE100)
        if given(s_share) then
            setRange(bar, 100)
            if pass("SetValue", bar, s_share) then return true end
        end
    end
    local s_most = try(api.UnitPowerMax, "player", POWER.MANA)
    local most = plain(s_most)
    if type(most) == "number" then
        setRange(bar, most > 0 and most or 1)
    elseif given(s_most) and pass("SetMinMaxValues", bar, 0, s_most) then
        top[bar] = nil
    else
        setRange(bar, 1)
    end
    local s_value = try(api.UnitPower, "player", POWER.MANA)
    if given(s_value) and pass("SetValue", bar, s_value) then return true end
    bar:SetValue(0)
    return false
end

function GameCast.Power(kind)
    if type(kind) ~= "number" then return nil, nil end
    return number(try(api.UnitPower, "player", kind)), number(try(api.UnitPowerMax, "player", kind))
end

function GameCast.CostsMana(spell)
    local id = number(spell)
    if not id or not has.spellCost then return nil end
    local costs = plain(try(api.GetSpellPowerCost, id))
    if type(costs) ~= "table" then return nil end
    local unknown = false
    for i = 1, #costs do
        local cost = plain(costs[i])
        local kind = type(cost) == "table" and number(cost.type) or nil
        if kind == POWER.MANA then return true end
        if kind == nil then unknown = true end
    end
    if unknown then return nil end
    return false
end

function GameCast.Word(value)
    return text(value)
end

function GameCast.ItemCount(id)
    if type(id) ~= "number" then return nil end
    return number(try(api.GetItemCount, id))
end

local function picture(texture, s_icon)
    return given(s_icon) and pass("SetTexture", texture, s_icon)
end

function GameCast.ItemIcon(texture, id, fallback)
    if type(id) == "number" then
        if picture(texture, try(api.GetItemIconByID, id)) then return true end
        if picture(texture, try(api.GetItemIcon, id)) then return true end
    end
    if fallback == nil then return false end
    return pass("SetTexture", texture, fallback)
end

function GameCast.Happiness()
    if not has.happiness then return nil, nil end
    local petUI, hunters = plain(try(api.HasPetUI))
    if flag(petUI) ~= true or flag(hunters) ~= true then return nil, nil end
    local level, damage = plain(try(api.GetPetHappiness))
    if type(level) ~= "number" or (level ~= 1 and level ~= 2 and level ~= 3) then return nil, nil end
    return level, number(damage)
end
