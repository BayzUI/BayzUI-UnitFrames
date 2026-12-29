local ADDON, ns = ...

local Core = ns.Core
local Game, GameGroup, GameInspect = ns.Game, ns.GameGroup, ns.GameInspect
local type, pairs = type, pairs
local max, min, ceil = math.max, math.min, math.ceil
local GetTime = GetTime

local Readiness = Core.Module("Readiness", {})

local MAX_ROWS = 40
local PERIOD, PER_TURN = 0.2, 4
local OWN_AGAIN, OWN_SOON = 60, 2
local GEAR_AGAIN, GEAR_SOON = 75, 15
local GEAR_WAIT = 15
local GEAR_OLD = 90
local CLOCK_KEY, FIRST_KEY = "BayzUIUF.readiness", "BayzUIUF.readiness.first"
Readiness.MAX_ROWS = MAX_ROWS

local FOOD, FLASK = {}, {}
do
    local food = {
        15852, 18125, 18141, 18191, 18192, 18193, 18194, 18222, 19705, 19706, 19708, 19709, 19710, 19711, 22730,
        24799, 24870, 25661, 25694, 25941, 1225778, 1225779, 1225780, 1225782, 1248406, 1248420, 1248421, 1248422,
        1248688, 1249519, 1249520, 1249521, 1249523, 1249907, 1249926, 1249927, 1283082, 1294007, 1302064, 1319310,
    }
    local flask = {
        17624, 17626, 17627, 17628, 17629, 1213886, 1213892, 1213897, 1213901, 1293740, 1293741, 1293742, 1293743,
    }
    for i = 1, #food do FOOD[food[i]] = true end
    for i = 1, #flask do FLASK[flask[i]] = true end
end

local ELIXIR, CLASS_BUFFS, PARTY_AURAS = {}, {}, {}
do
    local elixirs = {
        673, 2367, 2374, 2378, 3160, 3164, 3166, 3219, 3220, 3222,
        3223, 3593, 7844, 11328, 11334, 11348, 11349, 11390, 11396, 11405,
        11474, 17535, 17537, 17538, 17539, 21920, 24361, 24363, 26276, 1245244,
        1245249, 1250918, 1250920, 1250922, 1250924, 1250925, 1250926, 1250928, 1250931, 1250932,
        1250940, 1250941, 1250942, 1250944, 1250948, 1250971, 1250972, 1250974, 1250976, 1250978,
        1250979, 1250981, 1250984, 1250985, 1250986, 1250988, 1250989, 1310077, 1327736, 1327737,
        1327738, 1327751, 1327753, 1328032,
    }
    for i = 1, #elixirs do ELIXIR[elixirs[i]] = true end
    local function toSet(ids)
        local t = {}
        for i = 1, #ids do t[ids[i]] = true end
        return t
    end
    CLASS_BUFFS.fort    = toSet({ 1243, 1244, 1245, 2791, 10937, 10938, 21562, 21564 })
    CLASS_BUFFS.int     = toSet({ 1459, 1460, 1461, 10156, 10157, 23028 })
    CLASS_BUFFS.motw    = toSet({ 1126, 5232, 6756, 5234, 8907, 9884, 9885, 21849, 21850 })
    CLASS_BUFFS.paladin = toSet({ 19740, 19834, 19835, 19836, 19837, 19838, 25291, 25782, 25916, 19742, 19850, 19852, 19853, 19854, 25290, 25894, 25918, 20217, 25898 })
    CLASS_BUFFS.spirit  = toSet({ 14752, 14818, 14819, 27841, 27681 })

    local partyIds = { 1299346, 1299348, 19506, 20905, 20906, 6673, 5242, 6192, 11549, 11550, 11551, 25289, 17007, 24907, 8515, 10608, 10610, 25360 }
    for i = 1, #partyIds do PARTY_AURAS[partyIds[i]] = true end
end
local BUFF_GROUPS = {
    elixir = ELIXIR,
    fort = CLASS_BUFFS.fort,
    int = CLASS_BUFFS.int,
    motw = CLASS_BUFFS.motw,
    paladin = CLASS_BUFFS.paladin,
    spirit = CLASS_BUFFS.spirit,
    partyAura = PARTY_AURAS,
}
local RAID_BUFF_KEYS = { "fort", "int", "motw", "paladin", "spirit" }
Readiness.ELIXIR, Readiness.CLASS_BUFFS, Readiness.PARTY_AURAS = ELIXIR, CLASS_BUFFS, PARTY_AURAS
local SLOTS = {
    { 1, "readyHead" }, { 3, "readyShoulders" }, { 15, "readyBack" }, { 5, "readyChest" }, { 9, "readyWrists" },
    { 10, "readyHands" }, { 7, "readyLegs" }, { 8, "readyFeet" }, { 16, "readyMainHand" },
}
Readiness.FOOD, Readiness.FLASK, Readiness.SLOTS = FOOD, FLASK, SLOTS
Readiness.FILTERS = { "all", "food", "flask", "enchant", "unknown" }

local RAID_TOKENS, PARTY_TOKENS = {}, { "player", "party1", "party2", "party3", "party4" }
for i = 1, MAX_ROWS do RAID_TOKENS[i] = "raid" .. i end

local members, byGUID, spare = {}, {}, {}
local idle = {}
local taken = {}
local cursor = 1
local watching, fighting = false, false
local clock
local listeners = {}
local hooked = false

local function clear(list)
    for key in pairs(list) do list[key] = nil end
end

local function fire(what)
    for i = 1, #listeners do Core.Call(listeners[i], what) end
end

local function observable(m)
    if fighting or Core.InCombat() or not m.guid then return false end
    if Game.GUID(m.unit) ~= m.guid or GameInspect.Connected(m.unit) ~= true then return false end
    if m.own then return true end

    return GameInspect.Visible(m.unit) == true and GameInspect.Near(m.unit) ~= false
end

local function inspectable(m)
    return GameInspect.CanInspect(m.unit) == true and GameInspect.InReach(m.unit) == true
end

local function clearBuffs(m, state)
    m.food, m.flask, m.foodEnd, m.flaskEnd = state, state, nil, nil
    m.elixir, m.elixirEnd = state, nil
    m.raidBuffs, m.partyAura = nil, nil
end

local function dropGear(m)
    m.count, m.worn, m.incomplete, m.slots, m.gearAt, m.ilvl = nil, nil, nil, nil, nil, nil
end

local function clearGear(m, state)
    if m.gear ~= state or m.count ~= nil then m.stamp = (m.stamp or 0) + 1 end
    dropGear(m)
    m.retryAt, m.askAt, m.missed, m.answers, m.reads = nil, nil, nil, nil, nil
    m.gear = state
end

local function gearState(m)
    if m.count ~= nil then return "known" end
    if m.own then return (m.reads or 0) < 3 and "loading" or "unknown" end
    return (m.missed or (m.answers or 0) >= 2) and "unknown" or "loading"
end

-- My own slot without an enchant that Best Gear has nothing worth points for: not a missing one, as in its window.
-- Without Best Gear, or when it cannot tell, the slot counts.
function Readiness.NothingToGain(slot)
    local gear = rawget(_G, "BayzUI_BestGear")
    if type(gear) ~= "table" or type(gear.SlotHasEnchantGain) ~= "function" then return false end
    local ok, gain = pcall(gear.SlotHasEnchantGain, slot)
    return ok and gain == false
end

local function readGear(m)
    local count, worn, incomplete = 0, 0, false
    local slots = {}
    for i = 1, #SLOTS do
        local slot = SLOTS[i][1]
        local state = GameInspect.Slot(m.own and "player" or m.unit, slot, m.own)
        if state == "enchanted" then
            worn, count = worn + 1, count + 1
        elseif state == "bare" then
            if not (m.own and Readiness.NothingToGain(slot)) then
                worn = worn + 1
                slots[slot] = "missing"
            end
        elseif state ~= "empty" then

            slots[slot] = "unknown"
            incomplete = true
        end
    end
    if worn == 0 and incomplete then count, worn = nil, nil end
    m.count, m.worn, m.incomplete, m.slots = count, worn, incomplete, slots
    if GameInspect.AverageItemLevel then
        local avg = GameInspect.AverageItemLevel(m.own and "player" or m.unit, m.own)
        if avg then m.ilvl = avg end
    end
    m.stamp = (m.stamp or 0) + 1
end

local function answer(has)
    if has == true then return "yes" end
    if has == false then return "no" end
    return "unknown"
end

local function sample(m, now)
    local food, flask, foodEnd, flaskEnd = m.food, m.flask, m.foodEnd, m.flaskEnd
    local elixir, elixirEnd = m.elixir, m.elixirEnd
    local raidBuffs, partyAura = m.raidBuffs, m.partyAura
    local gear, stamp = m.gear, m.stamp
    if not observable(m) then
        clearBuffs(m, "unknown")
        clearGear(m, "unknown")
    else
        local hasFood, hasFlask, endFood, endFlask = GameInspect.Lasting(m.unit, FOOD, FLASK, now)
        m.food, m.foodEnd = answer(hasFood), hasFood == true and endFood or nil
        m.flask, m.flaskEnd = answer(hasFlask), hasFlask == true and endFlask or nil
        if GameInspect.InspectBuffGroups then
            local found, complete = GameInspect.InspectBuffGroups(m.unit, BUFF_GROUPS, now)
            if type(found) == "table" then
                if found.elixir ~= nil then
                    m.elixir, m.elixirEnd = "yes", found.elixir
                elseif complete then
                    m.elixir, m.elixirEnd = "no", nil
                else
                    m.elixir, m.elixirEnd = "unknown", nil
                end
                local rbCount = 0
                for i = 1, #RAID_BUFF_KEYS do
                    if found[RAID_BUFF_KEYS[i]] ~= nil then rbCount = rbCount + 1 end
                end
                m.raidBuffs = complete and rbCount or (rbCount > 0 and rbCount or nil)
                m.partyAura = found.partyAura ~= nil and true or (complete and false or nil)
            else
                m.elixir, m.elixirEnd = "unknown", nil
                m.raidBuffs, m.partyAura = nil, nil
            end
        end
        if m.own then
            if now >= (m.retryAt or 0) then
                readGear(m)
                m.reads = (m.reads or 0) + 1
                m.retryAt = now + ((m.count ~= nil and not m.incomplete) and OWN_AGAIN or OWN_SOON)
            end
            m.gear = gearState(m)
        elseif not inspectable(m) then
            clearGear(m, "unknown")
        else
            if m.gearAt and now - m.gearAt >= GEAR_OLD then
                dropGear(m)
                m.missed = true
                m.stamp = (m.stamp or 0) + 1
            end
            if now >= (m.retryAt or 0) then
                if m.askAt then m.missed = true end
                local Roles = ns.Roles
                if Roles and Roles.AskGear(m.guid, m.unit) then
                    m.retryAt, m.askAt = now + GEAR_WAIT, now
                end
            end
            m.gear = gearState(m)
        end
    end
    return food ~= m.food or flask ~= m.flask or foodEnd ~= m.foodEnd or flaskEnd ~= m.flaskEnd
        or elixir ~= m.elixir or elixirEnd ~= m.elixirEnd
        or raidBuffs ~= m.raidBuffs or partyAura ~= m.partyAura
        or gear ~= m.gear or stamp ~= m.stamp
end

local function onInspected(guid)
    local m = watching and byGUID[guid]
    if not m or m.own or not observable(m) or not inspectable(m) then return end
    readGear(m)
    m.askAt, m.missed = nil, nil
    m.answers = (m.answers or 0) + 1
    m.gearAt = GetTime()
    m.retryAt = m.gearAt + ((m.count ~= nil and not m.incomplete) and GEAR_AGAIN or GEAR_SOON)
    m.gear = gearState(m)
    fire("cells")
end

local function record()
    local n = #idle
    if n == 0 then return {} end
    local m = idle[n]
    idle[n] = nil
    return m
end

local function build(reset)
    local previous, fresh = byGUID, spare
    clear(fresh)
    if reset then
        for i = 1, #members do
            if #idle < MAX_ROWS then
                clear(members[i])
                idle[#idle + 1] = members[i]
            end
        end
        clear(previous)
    end
    local raid = GameGroup.InRaid() == true
    local tokens = raid and RAID_TOKENS or PARTY_TOKENS
    local most = #tokens
    local expected = min(most, max(1, GameGroup.Size() or 1))
    local found = 0
    for slot = 1, most do
        local here = Game.Exists(tokens[slot]) == true or (raid and GameInspect.RaidSlot(slot)) or false
        taken[slot] = here and tokens[slot] or false
        if here then found = found + 1 end
    end

    for slot = 1, most do
        if found >= expected then break end
        if not taken[slot] then
            taken[slot] = tokens[slot]
            found = found + 1
        end
    end
    local count = 0
    for slot = 1, most do
        local unit = taken[slot]
        if unit then
            local guid = Game.GUID(unit)
            local m = guid and previous[guid] or nil
            local carried = m ~= nil
            if not m then m = record() end
            m.unit, m.guid = unit, guid
            m.own = unit == "player" or Game.Same(unit, "player") == true
            m.name = Game.Name(unit)
            m.fallback = nil
            if not m.name then
                m.fallback = unit
                if raid then
                    local _, listed = GameInspect.RaidSlot(slot)
                    m.fallback = listed or unit
                end
            end
            if guid then fresh[guid] = m end
            if not observable(m) then
                clearBuffs(m, "unknown")
                clearGear(m, "unknown")
            elseif not carried then
                clearBuffs(m, "loading")
                clearGear(m, (m.own or inspectable(m)) and "loading" or "unknown")
            end
            count = count + 1
            members[count] = m
        end
    end
    for i = #members, count + 1, -1 do members[i] = nil end
    byGUID, spare = fresh, previous
    if reset or cursor > count then cursor = 1 end
end

local function tick()
    if not watching then return end
    local count = #members
    local now = GetTime()
    local changed = false
    for _ = 1, min(PER_TURN, count) do
        if cursor > count then cursor = 1 end
        if sample(members[cursor], now) then changed = true end
        cursor = cursor % count + 1
    end

    fire(changed and "cells" or "time")
end

local function onRoster(event)
    build(event ~= "GROUP_ROSTER_UPDATE")
    fire("rows")
end

local function onCombat(event)
    fighting = event == "PLAYER_REGEN_DISABLED"
    build(true)
    if fighting then
        clock:Stop()
        Core.Cancel(FIRST_KEY)
    else
        clock:Start()
        Core.Next(FIRST_KEY, tick)
    end
    fire("rows")
end

local function onUnit(event, unit)
    local guid
    if event == "PLAYER_EQUIPMENT_CHANGED" then
        guid = Game.GUID("player")
    elseif type(unit) == "string" then
        guid = Game.GUID(unit)
    end
    local m = guid and byGUID[guid]
    if not m then return end
    local seen = observable(m)
    clearGear(m, seen and (m.own or inspectable(m)) and "loading" or "unknown")
    if event == "UNIT_CONNECTION" then clearBuffs(m, seen and "loading" or "unknown") end
    local Roles = ns.Roles
    if event == "UNIT_INVENTORY_CHANGED" and not m.own and Roles and Roles.Holds(guid) then
        onInspected(guid)
    else
        fire("cells")
    end
end

local EVENTS = {
    GROUP_ROSTER_UPDATE = onRoster, PLAYER_ENTERING_WORLD = onRoster,
    PLAYER_REGEN_DISABLED = onCombat, PLAYER_REGEN_ENABLED = onCombat,
    UNIT_INVENTORY_CHANGED = onUnit, PLAYER_EQUIPMENT_CHANGED = onUnit, UNIT_CONNECTION = onUnit,
}

function Readiness.Watch(on)
    on = on and true or false
    if on == watching then return end
    watching = on
    if on then
        if not hooked and ns.Roles then
            hooked = true
            ns.Roles.OnInspected(onInspected)
        end
        if not clock then clock = Core.Clock(CLOCK_KEY, PERIOD, tick) end
        for event, fn in pairs(EVENTS) do Core.On(event, fn) end
        fighting = Core.InCombat()
        build(true)
        if not fighting then
            clock:Start()
            Core.Next(FIRST_KEY, tick)
        end
    else
        for event, fn in pairs(EVENTS) do Core.Off(event, fn) end
        clock:Stop()
        Core.Cancel(FIRST_KEY)
        for i = #members, 1, -1 do
            if #idle < MAX_ROWS then
                clear(members[i])
                idle[#idle + 1] = members[i]
            end
            members[i] = nil
        end
        clear(byGUID)
        clear(spare)
    end
end

function Readiness.Watching()
    return watching
end

function Readiness.Rows()
    return members
end

function Readiness.Matches(row, filter)
    if filter == "food" then return row.food == "no" end
    if filter == "flask" then return row.flask == "no" end
    if filter == "enchant" then return row.count ~= nil and row.count < row.worn end
    if filter == "unknown" then
        return row.food == "unknown" or row.flask == "unknown" or row.gear == "unknown"
            or (row.gear == "known" and row.incomplete == true)
    end
    return true
end

function Readiness.Count(filter)
    local count = 0
    for i = 1, #members do
        if Readiness.Matches(members[i], filter) then count = count + 1 end
    end
    return count
end

function Readiness.TimeLeft(endsAt, now)
    if type(endsAt) ~= "number" or endsAt <= 0 then return nil end
    local seconds = max(0, ceil(endsAt - (now or GetTime())))
    local warn = Core.Option("readyWarnMinutes")
    return seconds, type(warn) == "number" and warn > 0 and seconds <= warn * 60
end

function Readiness.OnChange(fn)
    if type(fn) ~= "function" then return end
    for i = 1, #listeners do
        if listeners[i] == fn then return end
    end
    listeners[#listeners + 1] = fn
end
