local ADDON, ns = ...

local Core = ns.Core
local Game, GameGroup, GameInspect = ns.Game, ns.GameGroup, ns.GameInspect
local type, pairs, rawget, tonumber = type, pairs, rawget, tonumber
local max, min, remove = math.max, math.min, table.remove
local GetTime = GetTime
local issecretvalue = rawget(_G, "issecretvalue")

local Roles = Core.Module("Roles", {})

local PREFIX = "BayzUIUFRole"
local MIN_GAP = 1.1
local WAIT = 3
local RETRY = 30
local TRIES = 3
local KEEP = 7 * 24 * 3600
local MAX_KEPT = 300
local SAY_GAP = 10
local MAX_POINTS = 51
local MAX_MESSAGE = 120
local HEARD_GAP = 5
local BUDGET, BUDGET_SPAN = 80, 5
local SESSION_CAP = 300
local PUMP_KEY, SAY_KEY = "BayzUIUF.roles.pump", "BayzUIUF.roles.say"
local PUMP_COMBAT, SAY_COMBAT = "BayzUIUF.roles", "BayzUIUF.rolesay"
Roles.PREFIX, Roles.MIN_GAP, Roles.WAIT, Roles.RETRY, Roles.TRIES = PREFIX, MIN_GAP, WAIT, RETRY, TRIES
Roles.KEEP, Roles.MAX_KEPT, Roles.SAY_GAP = KEEP, MAX_KEPT, SAY_GAP

local PURE_DAMAGE = { ROGUE = true, HUNTER = true, MAGE = true, WARLOCK = true }

local TREE_ROLES = {
    WARRIOR = { "DAMAGER", "DAMAGER", "TANK" },
    PALADIN = { "HEALER", "TANK", "DAMAGER" },
    PRIEST = { "HEALER", "HEALER", "DAMAGER" },
    SHAMAN = { "DAMAGER", "DAMAGER", "HEALER" },
    DRUID = { "DAMAGER", "FERAL", "HEALER" },
}
Roles.TREE_ROLES = TREE_ROLES
local SHORT = { TANK = "T", HEALER = "H", DAMAGER = "D", FERAL = "F" }
local LONG = { T = "TANK", H = "HEALER", D = "DAMAGER", F = "FERAL" }
local GAME_ROLES = { TANK = true, HEALER = true, DAMAGER = true }
local TALENT_EVENTS = {
    "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED", "ACTIVE_COMBAT_CONFIG_CHANGED", "PLAYER_LEVEL_UP",
    "CHARACTER_POINTS_CHANGED",
}
local FORM_TOKENS = { "player", "party1", "party2", "party3", "party4" }
local GROUP_TOKENS = { "party1", "party2", "party3", "party4" }
local MARK_TOKENS = { "player", "target", "focus", "targettarget", "party1", "party2", "party3", "party4" }
for i = 1, 40 do
    GROUP_TOKENS[#GROUP_TOKENS + 1] = "raid" .. i
    MARK_TOKENS[#MARK_TOKENS + 1] = "raid" .. i
end

local order, wanted = {}, {}
local pending
local lastSend = -100
local asked, answered
local timerAt
local session, sessionCount = {}, 0
local byToken = {}
local members, spare = {}, {}
local said, saidAt = nil, -100
local own, ownAt = nil, -100
local sends, gearSends = 0, 0
local budgetAt, budgetLeft = -100, BUDGET
local freshAt, sayFor
local combatForce = false
local changeListeners, inspectListeners = {}, {}
local pump

local function clear(list)
    for key in pairs(list) do list[key] = nil end
end

local function enabled()
    return Core.Option("roleIcons") ~= false
end

local function note(guid)
    local rec = session[guid]
    if rec then return rec end
    if sessionCount >= SESSION_CAP then

        for key in pairs(session) do
            if not members[key] and not wanted[key] and not (pending and pending.guid == key) then
                session[key] = nil
                sessionCount = sessionCount - 1
            end
        end
    end
    rec = { tries = 0 }
    session[guid] = rec
    sessionCount = sessionCount + 1
    return rec
end

local function tries(guid)
    local rec = session[guid]
    return rec and rec.tries or 0
end

local counted, keptCount

local function store()
    local db = Core.db
    if not db then return nil end
    local list = db.roles
    if type(list) ~= "table" then
        list = {}
        db.roles = list
    end
    if list ~= counted then
        counted, keptCount = list, 0
        for _ in pairs(list) do keptCount = keptCount + 1 end
    end
    return list
end

local function stamp(entry)
    return type(entry) == "table" and tonumber(entry.t) or 0
end

local function kept(guid)
    local list = store()
    local entry = list and guid and list[guid]
    if type(entry) ~= "table" or not SHORT[entry.r or ""] then return nil end
    if GameInspect.Epoch() - stamp(entry) > KEEP then
        list[guid] = nil
        keptCount = keptCount - 1
        return nil
    end
    return entry
end

local function dropOldest(list)
    local oldest, at
    for guid, entry in pairs(list) do
        local when = stamp(entry)
        if not at or when < at then oldest, at = guid, when end
    end
    if oldest ~= nil then
        list[oldest] = nil
        keptCount = keptCount - 1
    end
end

local function keep(guid, role)
    local list = store()
    if not (list and guid and SHORT[role]) then return false end
    local entry = list[guid]
    if type(entry) ~= "table" then
        if entry == nil then
            if keptCount >= MAX_KEPT then dropOldest(list) end
            keptCount = keptCount + 1
        end
        entry = {}
        list[guid] = entry
    end
    local changed = entry.r ~= role
    entry.r, entry.t = role, GameInspect.Epoch()
    return changed
end

local function prune()
    local list = store()
    if not list then return end
    local limit = GameInspect.Epoch() - KEEP
    for guid, entry in pairs(list) do
        if type(guid) ~= "string" or type(entry) ~= "table" or not SHORT[entry.r or ""] or stamp(entry) < limit then
            list[guid] = nil
            keptCount = keptCount - 1
        end
    end
    while keptCount > MAX_KEPT do dropOldest(list) end
end

local function maxPoints(unit)
    local level = Game.Level(unit)
    if level and level > 0 then return max(0, min(MAX_POINTS, level - 9)) end
    return MAX_POINTS
end

local function total(points)
    return points[1] + points[2] + points[3]
end

local function ownPoints(readings)
    local most = maxPoints("player")
    for i = 1, #readings do
        if total(readings[i]) <= most then return readings[i] end
    end
    return nil
end

function Roles.ReadOwn()
    return ownPoints(GameInspect.Talents(false))
end

local function readInspect(unit, class)
    local ownClass = Game.MyClass()
    local mine = GameInspect.Talents(false)
    local my = ownPoints(mine)
    local myTrees, myNames
    for i = 1, #mine do
        if mine[i].trees and not myTrees then myTrees = mine[i].trees end
        if mine[i].names and not myNames then myNames = mine[i].names end
    end
    local most = maxPoints(unit)
    local readings = GameInspect.Talents(true)
    for i = 1, #readings do
        local points = readings[i]
        local sum = total(points)

        local mirrored = class == ownClass and my and my[1] == points[1] and my[2] == points[2] and my[3] == points[3]
        if sum > 0 and sum <= most and not mirrored then
            if points.trees then
                if not (class ~= ownClass and myTrees ~= nil and points.trees == myTrees) then return points end
            else
                local names = points.names
                if class ~= ownClass and myNames and names and names[1] and myNames[1] == names[1]
                    and myNames[2] == names[2] then
                    return nil
                end
                return points
            end
        end
    end
    return nil
end

local function primary(a, b, c)
    if b > a and b >= c then return 2 end
    if c > a and c > b then return 3 end
    return 1
end

function Roles.TreeRole(class, points)
    if PURE_DAMAGE[class or ""] then return "DAMAGER" end
    local roles = TREE_ROLES[class or ""]
    if not roles or type(points) ~= "table" or total(points) <= 0 then return nil end
    return roles[primary(points[1], points[2], points[3])]
end

local function feral(unit, entry)
    local kind = Game.PowerType(unit)
    local role
    if kind == Game.POWER.RAGE then role = "TANK" elseif kind == Game.POWER.ENERGY then role = "DAMAGER" end
    if role then
        if entry then entry.f = role end
        return role
    end
    return entry and GAME_ROLES[entry.f or ""] and entry.f or nil
end

local function ownTalentRole()
    local now = GetTime()
    if now - ownAt >= 2 then
        ownAt = now
        local class = Game.MyClass()
        if PURE_DAMAGE[class or ""] then
            own = "DAMAGER"
        else
            own = class and Roles.TreeRole(class, Roles.ReadOwn()) or nil
        end
    end
    return own
end

local function isMe(unit)
    return Game.Same(unit, "player") == true
end

local function member(unit)
    if type(unit) ~= "string" or GameGroup.InGroup() ~= true then return false end
    return isMe(unit) or GameGroup.IsMember(unit) == true
end

local function unitOf(guid, hint)
    if not guid then return nil end
    if hint and Game.GUID(hint) == guid then return hint end
    local token = GameInspect.TokenOf(guid)
    if token and Game.GUID(token) == guid then return token end
    local raid = GameGroup.InRaid() == true
    for i = 1, #GROUP_TOKENS do
        if (i <= 4) ~= raid and Game.GUID(GROUP_TOKENS[i]) == guid then return GROUP_TOKENS[i] end
    end
    if Game.GUID("player") == guid then return "player" end
    return nil
end

local function mark(guid)
    local View = ns.View
    if View then
        for i = 1, #MARK_TOKENS do
            if Game.GUID(MARK_TOKENS[i]) == guid then View.MarkToken(MARK_TOKENS[i], "role") end
        end
    end
    for i = 1, #changeListeners do Core.Call(changeListeners[i], guid) end
end

local function learned(guid)
    mark(guid)
end

local function refresh()
    local View = ns.View
    if View then View.MarkAll("role") end
    for i = 1, #changeListeners do Core.Call(changeListeners[i], nil) end
end

function Roles.OnChange(fn)
    if type(fn) ~= "function" then return end
    for i = 1, #changeListeners do
        if changeListeners[i] == fn then return end
    end
    changeListeners[#changeListeners + 1] = fn
end

local function unqueue(guid)
    if not wanted[guid] then return end
    wanted[guid] = nil
    for i = 1, #order do
        if order[i] == guid then
            remove(order, i)
            return
        end
    end
end

local function onTimer()
    timerAt = nil
    pump()
end

local function later(seconds)
    local at = GetTime() + seconds
    if timerAt and timerAt <= at + 0.01 then return end
    timerAt = at
    Core.After(seconds, PUMP_KEY, onTimer)
end

local function canAsk(unit)
    return not Core.InCombat() and GameInspect.CanAsk(unit)
end

local function requested(guid)
    lastSend = GetTime()
    if guid ~= answered then answered = nil end
    asked = guid
end

local function readNow(guid, unit)
    local class = Game.Class(unit)
    local points = class and readInspect(unit, class)
    if not points then return false end
    unqueue(guid)
    note(guid).askedAt = nil
    local role = Roles.TreeRole(class, points)
    if role and keep(guid, role) then learned(guid) end
    return true
end

function pump()
    local now = GetTime()
    local request = pending
    if request then
        if now - request.sentAt < WAIT then
            later(WAIT - (now - request.sentAt) + 0.05)
            return
        end
        if not request.gear then note(request.guid).askedAt = now end
        pending = nil
    end
    if #order == 0 then return end
    if Core.InCombat() then
        Core.AfterCombat(PUMP_COMBAT, pump)
        return
    end
    local pick, pickUnit, waiting = nil, nil, false
    local i = 1
    while i <= #order do
        local guid = order[i]
        local unit = unitOf(guid, wanted[guid])
        local rec = session[guid]
        if not unit or kept(guid) or tries(guid) >= TRIES then
            remove(order, i)
            wanted[guid] = nil
        else
            if rec and rec.askedAt and now - rec.askedAt < RETRY then
                waiting = true
            elseif canAsk(unit) then
                pick, pickUnit = guid, unit
                break
            else
                waiting = true
            end
            i = i + 1
        end
    end
    if not pick then
        if waiting then later(5) end
        return
    end

    if asked == pick and answered == pick and readNow(pick, pickUnit) then
        if #order > 0 then later(0.1) end
        return
    end
    local gap = now - lastSend
    if gap < MIN_GAP then
        later(MIN_GAP - gap + 0.05)
        return
    end
    pending = { guid = pick, unit = pickUnit, sentAt = now }
    local rec = note(pick)
    rec.tries = rec.tries + 1
    sends = sends + 1
    GameInspect.Ask(pickUnit)
    requested(pick)
    later(WAIT + 0.05)
end

local function want(guid, unit)
    if wanted[guid] or tries(guid) >= TRIES then return end
    if (Game.Level(unit) or 0) < 10 then return end
    wanted[guid] = unit
    order[#order + 1] = guid
    later(0.5)
end

function Roles.AskGear(guid, unit)
    local now = GetTime()
    if pending or now - lastSend < MIN_GAP or type(guid) ~= "string" or type(unit) ~= "string" then return false end
    if Game.GUID(unit) ~= guid or not canAsk(unit) then return false end
    pending = { guid = guid, unit = unit, sentAt = now, gear = true }
    if not GameInspect.Ask(unit) then
        pending = nil
        return false
    end
    gearSends = gearSends + 1
    requested(guid)
    later(WAIT + 0.05)
    return true
end

function Roles.Holds(guid)
    return guid ~= nil and asked == guid and answered == guid
end

function Roles.OnInspected(fn)
    if type(fn) ~= "function" then return end
    for i = 1, #inspectListeners do
        if inspectListeners[i] == fn then return end
    end
    inspectListeners[#inspectListeners + 1] = fn
end

local function onInspect(what, guid)
    if what == "asked" then

        requested(guid)
    elseif what == "cleared" then
        asked, answered = nil, nil
    elseif what == "answer" then

        if asked and asked ~= guid then return end
        local fresh = asked == guid
        asked, answered = guid, guid
        local request = pending
        local ours = request and request.guid == guid
        if (ours and not request.gear) or wanted[guid] then
            local unit = unitOf(guid, ours and request.unit or wanted[guid])
            if unit and not readNow(guid, unit) then note(guid).askedAt = GetTime() end
        end
        if ours then pending = nil end
        if fresh then
            for i = 1, #inspectListeners do Core.Call(inspectListeners[i], guid) end
        end
        if #order > 0 then later(0.1) end
    end
end

local function sayChannel()
    if GameInspect.InstanceGroup() == true then return "INSTANCE_CHAT" end
    if GameGroup.InRaid() == true then return "RAID" end
    if GameGroup.InGroup() == true then return "PARTY" end
    return nil
end

local function ownSaid()
    local role = GameGroup.Role("player")
    if GAME_ROLES[role or ""] then return role end
    return ownTalentRole()
end

local say

local function sayAfterCombat()
    say(combatForce)
end

function say(force)
    if not enabled() then return end
    local channel = sayChannel()
    local guid = Game.GUID("player")
    local role = ownSaid()
    if not (channel and guid and role) then return end
    if Core.InCombat() then
        combatForce = force and true or false
        Core.AfterCombat(SAY_COMBAT, sayAfterCombat)
        return
    end
    local now = GetTime()
    if not force and role == said and now - saidAt < SAY_GAP then return end
    if GameInspect.Send(PREFIX, "1," .. guid .. "," .. SHORT[role], channel) then
        said, saidAt = role, now
    end
end

local function sayToNew()
    say(true)
    if freshAt and sayFor and freshAt > sayFor then
        sayFor = freshAt
        Core.After(max(0.1, freshAt + 2 - GetTime()), SAY_KEY, sayToNew)
    end
end

local function onMessage(message, _, sender)
    if not message or #message > MAX_MESSAGE or not enabled() then return end
    local guid, letter = message:match("^1,([%w%-]+),([THDF])$")
    if not guid then return end
    local now = GetTime()
    local rec = session[guid]
    if rec and rec.heardAs == letter and rec.heardAt and now - rec.heardAt < HEARD_GAP then return end
    if now - budgetAt >= BUDGET_SPAN then budgetAt, budgetLeft = now, BUDGET end
    if budgetLeft <= 0 then return end
    budgetLeft = budgetLeft - 1
    if guid == Game.GUID("player") then return end
    local unit = unitOf(guid, members[guid])
    if not unit or isMe(unit) or not member(unit) then return end

    if GameInspect.SenderIs(sender, unit) ~= true then return end
    rec = note(guid)
    rec.heardAs, rec.heardAt = letter, now
    unqueue(guid)
    if keep(guid, LONG[letter]) then learned(guid) end
end

local function onRoster()
    clear(byToken)
    if GameGroup.InGroup() ~= true then
        clear(members)
        clear(order)
        clear(wanted)
        return
    end
    local fresh, seen = false, spare
    clear(seen)
    for i = 1, #GROUP_TOKENS do
        local guid = Game.GUID(GROUP_TOKENS[i])
        if guid then
            if not seen[guid] then seen[guid] = GROUP_TOKENS[i] end
            if not members[guid] then fresh = true end
        end
    end
    spare, members = members, seen
    for i = #order, 1, -1 do
        local guid = order[i]
        if not members[guid] then
            remove(order, i)
            wanted[guid] = nil
        end
    end
    if fresh then
        freshAt = GetTime()
        if not Core.Waiting(SAY_KEY) then
            sayFor = freshAt
            Core.After(2, SAY_KEY, sayToNew)
        end
    end
end

local function onOwnTalents()
    ownAt = -100
    say(false)
    refresh()
end

local function onRolesAssigned()
    say(false)
    refresh()
end

local function onPower(_, token)
    local class = Game.Class(token)
    if class and class ~= "DRUID" then return end
    local guid = Game.GUID(token)
    if guid then
        mark(guid)
    elseif ns.View then
        ns.View.MarkToken(token, "role")
    end
end

local function onOption(_, on)
    if not on then
        clear(order)
        clear(wanted)
    end
    refresh()
end

function Roles.Game(unit)
    if type(unit) ~= "string" then return nil end
    local guid = Game.GUID(unit)
    local rec = guid and session[guid]
    return rec and rec.game or nil
end

function Roles.NoteGame(unit, role)
    if type(unit) ~= "string" or type(role) ~= "string" then return end
    if issecretvalue and issecretvalue(role) then return end
    local guid = Game.GUID(unit)
    if guid then note(guid).game = role end
end

function Roles.Of(unit)
    if not enabled() or not member(unit) then return nil end
    local guid = Game.GUID(unit)
    if not guid then return byToken[unit] end
    local class = Game.Class(unit)
    local role
    if isMe(unit) then
        role = ownTalentRole()
        if role == "FERAL" then role = feral(unit, kept(guid)) end
    else
        local entry = kept(guid)
        role = entry and entry.r
        if role == "FERAL" then role = feral(unit, entry) end
        if not role and class and TREE_ROLES[class] and not entry then want(guid, unit) end
    end
    if not role and PURE_DAMAGE[class or ""] then role = "DAMAGER" end
    byToken[unit] = role
    return role
end

function Roles.For(unit)
    if type(unit) ~= "string" or not enabled() then return nil end
    local role = GameGroup.Role(unit)
    if role then
        Roles.NoteGame(unit, role)
    else
        role = Roles.Game(unit)
    end
    if GAME_ROLES[role or ""] then return role end
    return Roles.Of(unit)
end

function Roles.Summary()
    return {
        sends = sends, gearSends = gearSends, queued = #order, pending = pending and pending.guid or nil,
        said = said, kept = store() and keptCount or 0, session = sessionCount,
    }
end

function Roles.Start()
    prune()
    GameInspect.Prefix(PREFIX)
    GameInspect.Listen(PREFIX, onMessage)
    GameInspect.OnInspect(onInspect)
    Core.On("GROUP_ROSTER_UPDATE", onRoster)
    Core.On("PLAYER_ROLES_ASSIGNED", onRolesAssigned)

    for i = 1, #TALENT_EVENTS do Core.On(TALENT_EVENTS[i], onOwnTalents) end
    for i = 1, #FORM_TOKENS do Core.OnUnit(FORM_TOKENS[i], "UNIT_DISPLAYPOWER", onPower) end
    Core.OnOption("roleIcons", onOption)
    onRoster()
end
