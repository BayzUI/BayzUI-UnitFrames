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
local PALETTE = Core.PALETTE
local floor = math.floor

local Game = Core.Module("Game", {})
local has = {}
Game.has = has
local POWER = { MANA = 0, RAGE = 1, ENERGY = 3, COMBO = 4 }
Game.POWER = POWER

local CLIENT = "UnitExists UnitGUID UnitIsUnit UnitName NameUtil.FormatUnitNameForDisplay GetRealmName"
    .. " UnitIsPlayer UnitPlayerControlled UnitIsDeadOrGhost UnitIsGhost UnitIsConnected UnitCanAttack"
    .. " UnitIsTapDenied UnitReaction UnitClass UnitLevel UnitClassification UnitAffectingCombat"
    .. " InCombatLockdown IsResting IsInInstance UnitHealth UnitHealthMax UnitHealthPercent UnitHealthMissing"
    .. " UnitPower UnitPowerMax UnitPowerPercent UnitPowerType AbbreviateNumbers C_StringUtil.TruncateWhenZero"
    .. " C_StringUtil.WrapString C_ClassColor.GetClassColor GetCreatureDifficultyColor GetQuestDifficultyColor"
    .. " SetPortraitTexture GetRaidTargetIndex SetRaidTargetIconTexture GetShapeshiftForm GetShapeshiftFormID"
    .. " GetInventoryItemID C_Item.GetItemInfoInstant C_SpellBook.IsSpellKnownOrInSpellBook"
    .. " C_SpellBook.IsSpellInSpellBook IsSpellKnown IsPlayerSpell"
local SCALE100
local BANK_PLAYER, BANK_PET
local CLASS_COLORS, REACTION_COLORS, POWER_COLORS

local function probe()
    ask(CLIENT)
    local known = client("C_SpellBook", "IsSpellKnown")
    api.IsSpellKnownInBook = type(known) == "function" and known or false
    SCALE100 = client("CurveConstants", "ScaleTo100")
    BANK_PLAYER, BANK_PET = client("Enum", "SpellBookSpellBank", "Player"), client("Enum", "SpellBookSpellBank", "Pet")
    CLASS_COLORS, REACTION_COLORS = client("RAID_CLASS_COLORS"), client("FACTION_BAR_COLORS")
    POWER_COLORS = client("PowerBarColor")
    POWER.MANA = client("Enum", "PowerType", "Mana") or 0
    POWER.RAGE = client("Enum", "PowerType", "Rage") or 1
    POWER.ENERGY = client("Enum", "PowerType", "Energy") or 3
    POWER.COMBO = client("Enum", "PowerType", "ComboPoints") or 4
    has.secrets = issecretvalue ~= nil
    has.healthPercent = there(api.UnitHealthPercent, SCALE100)
    has.powerPercent = there(api.UnitPowerPercent, SCALE100)
    has.deficit = there(api.UnitHealthMissing, api.TruncateWhenZero)
    has.wrap = there(api.WrapString)
    has.abbreviate = there(api.AbbreviateNumbers)
    has.nameFormat = there(api.FormatUnitNameForDisplay)
    has.classColor = there(api.GetClassColor)
    has.raidMark = there(api.GetRaidTargetIndex, api.SetRaidTargetIconTexture)
    has.portrait = there(api.SetPortraitTexture)
    has.offHand = there(api.GetInventoryItemID, api.GetItemInfoInstant)
end
probe()

function Game.Start() probe() end

function Game.Exists(unit)
    if type(unit) == "table" then return true end
    if type(unit) ~= "string" then return false end
    return flag(try(api.UnitExists, unit))
end

function Game.GUID(unit)
    if type(unit) == "table" then return text(unit.guid) end
    return text(try(api.UnitGUID, unit))
end

function Game.Same(a, b)
    if type(a) == "table" or type(b) == "table" then return a == b end
    if type(a) ~= "string" or type(b) ~= "string" then return false end
    return flag(try(api.UnitIsUnit, a, b))
end

local realm
local function myRealm()
    if not realm then
        local name = plain(try(api.GetRealmName))
        if type(name) == "string" and name ~= "" then realm = name end
    end
    return realm
end

function Game.Name(unit)
    if type(unit) == "table" then return text(unit.name) end
    local full = plain(try(api.FormatUnitNameForDisplay, unit))
    if type(full) == "string" and full ~= "" then return full end
    local s_first, s_second = try(api.UnitName, unit)
    local first, second = plain(s_first, s_second)
    if type(first) ~= "string" or (second == nil and given(s_second)) then return nil end
    if type(second) == "string" and second ~= "" and second ~= myRealm() then return first .. " " .. second end
    return first
end

function Game.IsPlayer(unit)
    if type(unit) == "table" then return unit.player == true end
    return flag(try(api.UnitIsPlayer, unit))
end

function Game.IsPlayerControlled(unit)
    if type(unit) == "table" then return unit.player == true end
    return flag(try(api.UnitPlayerControlled, unit))
end

function Game.IsDead(unit)
    if type(unit) == "table" then return unit.dead == true or unit.ghost == true end
    return flag(try(api.UnitIsDeadOrGhost, unit))
end

function Game.IsGhost(unit)
    if type(unit) == "table" then return unit.ghost == true end
    return flag(try(api.UnitIsGhost, unit))
end

function Game.IsOffline(unit)
    if type(unit) == "table" then return unit.offline == true end
    local connected = flag(try(api.UnitIsConnected, unit))
    if connected == true then return false end
    local player = flag(try(api.UnitIsPlayer, unit))
    if player == false then return false end
    if connected == false and player == true then return true end
    return nil
end

function Game.CanAttack(unit)
    if type(unit) == "table" then return unit.attackable == true end
    return flag(try(api.UnitCanAttack, "player", unit))
end

function Game.IsTapped(unit)
    if type(unit) == "table" then return unit.tapped == true end
    return flag(try(api.UnitIsTapDenied, unit))
end

function Game.InCombat(unit)
    if type(unit) == "table" then return unit.combat == true end
    if unit == "player" and flag(try(api.InCombatLockdown)) == true then return true end
    return flag(try(api.UnitAffectingCombat, unit))
end

function Game.Resting()
    return flag(try(api.IsResting))
end

function Game.Reaction(unit)
    local reaction
    if type(unit) == "table" then reaction = unit.reaction else reaction = plain(try(api.UnitReaction, unit, "player")) end
    if type(reaction) == "number" and reaction >= 1 and reaction <= 8 then return reaction end
    return nil
end

function Game.Class(unit)
    if type(unit) == "table" then return text(unit.class) end
    local _, class = plain(try(api.UnitClass, unit))
    return text(class)
end

function Game.Level(unit)
    if type(unit) == "table" then return number(unit.level) or 60 end
    return number(try(api.UnitLevel, unit))
end

function Game.Classification(unit)
    if type(unit) == "table" then return text(unit.classification) or "normal" end
    return text(try(api.UnitClassification, unit))
end

local RANKS = { elite = "elite", rare = "rare", rareelite = "rareelite" }
function Game.Rank(unit)
    if Game.IsPlayer(unit) ~= false or Game.IsPlayerControlled(unit) == true then return nil end
    local kind, level = Game.Classification(unit), Game.Level(unit)
    if kind == "worldboss" or (level and level < 0) then return "boss" end
    return kind and RANKS[kind] or nil
end

function Game.InInstance()
    local inside, kind = plain(try(api.IsInInstance))
    return flag(inside), text(kind)
end

local myClass
function Game.MyClass()
    if not myClass then myClass = Game.Class("player") end
    return myClass
end

function Game.FormID()
    return number(try(api.GetShapeshiftFormID))
end

function Game.FormIndex()
    return number(try(api.GetShapeshiftForm))
end

function Game.SpellKnown(id, pet)
    local bank = BANK_PLAYER
    if pet then bank = BANK_PET end
    local a, b, c, d, e
    if bank ~= nil then
        a = flag(try(api.IsSpellKnownOrInSpellBook, id, bank))
        b = flag(try(api.IsSpellInSpellBook, id, bank))
        c = flag(try(api.IsSpellKnownInBook, id, bank))
    end
    if pet then
        d = flag(try(api.IsSpellKnown, id, true))
    else
        d = flag(try(api.IsPlayerSpell, id))
        e = flag(try(api.IsSpellKnown, id))
    end
    if a or b or c or d or e then return true end
    if a == false or b == false or c == false or d == false or e == false then return false end
    return nil
end

function Game.HasShield()
    if not has.offHand then return nil end
    local s_id = try(api.GetInventoryItemID, "player", 17)
    if not given(s_id) then return false end
    local id = plain(s_id)
    if type(id) ~= "number" then return nil end
    local _, _, _, _, _, class, sub = plain(try(api.GetItemInfoInstant, id))
    if type(class) ~= "number" then return nil end
    return class == 4 and sub == 6
end

local function writeName(fontString, s_name, before, after)
    local written
    if before or after then
        written = pass("SetFormattedText", fontString, "%s%s%s", before or "", s_name, after or "")
    else
        written = pass("SetText", fontString, s_name)
    end
    if not written then pass("SetText", fontString, "") end
    return written
end

function Game.WriteName(fontString, unit, before, after)
    local name = Game.Name(unit)
    if name then return writeName(fontString, name, before, after) end
    if type(unit) == "string" then

        local s_full = try(api.FormatUnitNameForDisplay, unit)
        if given(s_full) and plain(s_full) == nil then return writeName(fontString, s_full, before, after) end
        local s_first = try(api.UnitName, unit)
        if given(s_first) then return writeName(fontString, s_first, before, after) end
    end
    pass("SetText", fontString, "")
    return false
end

local SUFFIX = { elite = "+", rare = "R", rareelite = "R+", worldboss = "B" }

function Game.WriteLevel(fontString, unit, gold, suffix)
    local level = Game.Level(unit)
    if not level then
        fontString:SetText("")
        return false
    end
    local player = Game.IsPlayer(unit)
    local shown, r, g, b
    if level <= 0 then
        shown, r, g, b = "??", 1, 0.1, 0.1
    else
        shown, r, g, b = tostring(floor(level)), 1, 0.82, 0
        if type(unit) == "string" and not (gold and (player == true or unit == "player")) then
            local dr, dg, db = plain(rgb(try(api.GetCreatureDifficultyColor, level)))
            if type(dr) ~= "number" then dr, dg, db = plain(rgb(try(api.GetQuestDifficultyColor, level))) end
            if type(dr) == "number" and type(dg) == "number" and type(db) == "number" then r, g, b = dr, dg, db end
        end
    end
    if suffix and player ~= true then
        local mark = SUFFIX[Game.Classification(unit) or ""]
        if mark then shown = shown .. mark end
    end
    fontString:SetText(shown)
    fontString:SetTextColor(r, g, b)
    return true
end

local top = setmetatable({}, { __mode = "k" })
local smooth = true

local function setRange(bar, most)
    if top[bar] ~= most then
        bar:SetMinMaxValues(0, most)
        top[bar] = most
    end
end

local function setValue(bar, s_value, interpolation)
    if interpolation ~= nil and smooth then
        if pass("SetValue", bar, s_value, interpolation) then return true end
        if pass("SetValue", bar, s_value) then
            smooth = false
            return true
        end
        return false
    end
    return pass("SetValue", bar, s_value)
end

local function fillPercent(bar, s_percent, interpolation)
    if not given(s_percent) then return false end
    setRange(bar, 100)
    return setValue(bar, s_percent, interpolation)
end

local function fillPlainly(bar, s_value, s_most, interpolation)
    local most = plain(s_most)
    if type(most) == "number" then
        setRange(bar, most > 0 and most or 1)
    elseif given(s_most) and pass("SetMinMaxValues", bar, 0, s_most) then
        top[bar] = nil
    else
        setRange(bar, 1)
    end
    if given(s_value) and setValue(bar, s_value, interpolation) then return true end
    bar:SetValue(0)
    return false
end

function Game.FillHealth(bar, unit, interpolation)
    if type(unit) == "table" then return fillPercent(bar, number(unit.health) or 72, interpolation) end
    if has.healthPercent and fillPercent(bar, try(api.UnitHealthPercent, unit, true, SCALE100), interpolation) then
        return true
    end
    return fillPlainly(bar, try(api.UnitHealth, unit), try(api.UnitHealthMax, unit), interpolation)
end

function Game.PowerType(unit)
    if type(unit) == "table" then return number(unit.powerType) or 0, text(unit.powerToken) or "MANA" end
    local kind, token = plain(try(api.UnitPowerType, unit))
    return number(kind), text(token)
end

function Game.PowerColor(unit)
    local mana = PALETTE.mana
    if type(unit) == "table" then return mana[1], mana[2], mana[3] end
    local kind, token = Game.PowerType(unit)
    if type(POWER_COLORS) == "table" then
        local r, g, b = plain(rgb((token and POWER_COLORS[token]) or (kind and POWER_COLORS[kind]) or nil))
        if type(r) == "number" and type(g) == "number" and type(b) == "number" then return r, g, b end
    end
    return mana[1], mana[2], mana[3]
end

function Game.FillPower(bar, unit)
    if type(unit) == "table" then return fillPercent(bar, number(unit.power) or 55) end
    if has.powerPercent then
        local kind = plain(try(api.UnitPowerType, unit))
        if fillPercent(bar, try(api.UnitPowerPercent, unit, kind, true, SCALE100)) then return true end
    end
    return fillPlainly(bar, try(api.UnitPower, unit), try(api.UnitPowerMax, unit))
end

local CURPCT = "%s \194\183 %.0f%%"

local function writeDeficit(fontString, unit)
    if not has.deficit then return false end
    local s_missing = try(api.TruncateWhenZero, try(api.UnitHealthMissing, unit, true))
    if not given(s_missing) then return false end
    local s_wrapped = try(api.WrapString, s_missing, "-", "")
    if given(s_wrapped) then return pass("SetText", fontString, s_wrapped) end
    return pass("SetText", fontString, s_missing)
end

function Game.WriteHealth(fontString, unit, mode)
    if type(unit) == "table" then
        fontString:SetFormattedText("%.0f%%", number(unit.health) or 72)
        return true
    end
    if mode == "none" then
        fontString:SetText("")
        return true
    end
    local health, most = plain(try(api.UnitHealth, unit)), plain(try(api.UnitHealthMax, unit))
    if type(health) == "number" and type(most) == "number" then
        local percent = most > 0 and floor(health / most * 100 + 0.5) or 0
        if mode == "percent" then
            fontString:SetFormattedText("%.0f%%", percent)
        elseif mode == "current" then
            fontString:SetText(Core.Short(health))
        elseif mode == "both" then
            fontString:SetFormattedText("%s / %s", Core.Short(health), Core.Short(most))
        elseif mode == "deficit" then
            if health < most then
                fontString:SetFormattedText("-%s", Core.Short(most - health))
            else
                fontString:SetText("")
            end
        else
            fontString:SetFormattedText(CURPCT, Core.Short(health), percent)
        end
        return true
    end

    local s_percent = try(has.healthPercent and api.UnitHealthPercent, unit, true, SCALE100)
    local written
    if mode == "both" then
        written = pass("SetFormattedText", fontString, "%s / %s", try(api.AbbreviateNumbers, try(api.UnitHealth, unit)),
            try(api.AbbreviateNumbers, try(api.UnitHealthMax, unit)))
    elseif mode == "deficit" then
        written = writeDeficit(fontString, unit)
    elseif mode == "percent" and given(s_percent) then
        written = pass("SetFormattedText", fontString, "%.0f%%", s_percent)
    elseif mode ~= "current" and mode ~= "percent" and given(s_percent) then
        written = pass("SetFormattedText", fontString, CURPCT, try(api.AbbreviateNumbers, try(api.UnitHealth, unit)), s_percent)
    else
        written = pass("SetFormattedText", fontString, "%s", try(api.AbbreviateNumbers, try(api.UnitHealth, unit)))
    end
    if not written then fontString:SetText("") end
    return written
end

function Game.WritePower(fontString, unit)
    if type(unit) == "string" and Game.IsDead(unit) ~= true then
        local power = plain(try(api.UnitPower, unit))
        if type(power) == "number" then
            fontString:SetText(Core.Short(power))
            return true
        end
        if pass("SetFormattedText", fontString, "%s", try(api.AbbreviateNumbers, try(api.UnitPower, unit))) then return true end
    end
    fontString:SetText("")
    return false
end

function Game.ClassColor(widget, method, unit, alpha)
    local class = Game.Class(unit)
    if class then
        local r, g, b = plain(rgb(try(api.GetClassColor, class)))
        if type(r) ~= "number" and type(CLASS_COLORS) == "table" then r, g, b = plain(rgb(CLASS_COLORS[class])) end
        if type(r) == "number" and type(g) == "number" and type(b) == "number" then
            return pass(method, widget, r, g, b, alpha), r, g, b
        end
        return false
    end
    if type(unit) ~= "string" then return false end

    local s_name, s_class = try(api.UnitClass, unit)
    if not given(s_class) then return false end
    local s_r, s_g, s_b = rgb(try(api.GetClassColor, s_class))
    if not (given(s_r) and given(s_g) and given(s_b)) then return false end
    return pass(method, widget, s_r, s_g, s_b, alpha), plain(s_r, s_g, s_b)
end

function Game.ReactionColor(widget, method, unit, alpha)
    local reaction = Game.Reaction(unit)
    if not reaction or type(REACTION_COLORS) ~= "table" then return false end
    local r, g, b = plain(rgb(REACTION_COLORS[reaction]))
    if type(r) == "number" and type(g) == "number" and type(b) == "number" then
        return pass(method, widget, r, g, b, alpha), r, g, b
    end
    return false
end

local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local STATE_ICON = "Interface\\CharacterFrame\\UI-StateIcon"

function Game.Portrait(texture, unit)
    if type(unit) == "table" then

        if unit.own == true and not unit.portrait and pass(api.SetPortraitTexture, texture, "player") then return true end
        texture:SetTexture(unit.portrait or QUESTION)
        return true
    end
    if type(unit) ~= "string" then return false end
    return pass(api.SetPortraitTexture, texture, unit)
end

function Game.RaidMark(texture, unit)
    if type(unit) == "table" then
        return number(unit.mark) ~= nil and pass(api.SetRaidTargetIconTexture, texture, unit.mark)
    end
    local s_index = try(api.GetRaidTargetIndex, unit)
    if not given(s_index) then return false end
    return pass(api.SetRaidTargetIconTexture, texture, s_index)
end

function Game.StateIcon(texture, unit)
    local state
    if type(unit) == "table" then
        state = unit.state
    elseif unit == "player" then
        if Game.InCombat(unit) == true then
            state = "combat"
        elseif Game.Resting() == true then
            state = "resting"
        end
    end
    if state == "combat" then
        texture:SetTexture(STATE_ICON)
        texture:SetTexCoord(0.5, 1, 0, 0.49)
    elseif state == "resting" then
        texture:SetTexture(STATE_ICON)
        texture:SetTexCoord(0, 0.5, 0, 0.421875)
    else
        return nil
    end
    return state
end
