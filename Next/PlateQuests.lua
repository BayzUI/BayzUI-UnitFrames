local ADDON, ns = ...

local type, pairs, rawget, setmetatable = type, pairs, rawget, setmetatable
local GetTime, debugprofilestop = GetTime, debugprofilestop
local issecretvalue = rawget(_G, "issecretvalue")

local Core = ns.Core
local Game, GamePlates = ns.Game, ns.GamePlates

local PlateQuests = Core.Module("PlateQuests", {})

local CACHE, KEEP = 300, 5
local SIZE = 18
local QUEST_ATLAS, QUEST_PICTURE = "QuestNormal", "Interface\\GossipFrame\\AvailableQuestIcon"
local BURST, BUDGET, BUDGET_COMBAT, STEP = 0.5, 2, 1, 10
PlateQuests.CACHE, PlateQuests.KEEP = CACHE, KEEP

local started = false
local answers, times, cached = {}, {}, 0
local shown = {}
local holder = setmetatable({}, { __mode = "k" })
local marks = setmetatable({}, { __mode = "k" })
local cameFor = setmetatable({}, { __mode = "k" })
local dressed = setmetatable({}, { __mode = "k" })
local placed = setmetatable({}, { __mode = "k" })
local side = setmetatable({}, { __mode = "k" })
local walkClock

local function objective(token)
    local guid = Game.GUID(token)
    local now = GetTime()
    if guid then
        local at = times[guid]
        if at and now - at < KEEP then return answers[guid] end
    end
    local found = GamePlates.QuestObjective(token, Game.InInstance() == true)
    if found == nil or not guid then return found end
    if times[guid] == nil then
        if cached >= CACHE then
            answers, times, cached = {}, {}, 0
        end
        cached = cached + 1
    end
    answers[guid], times[guid] = found, now
    return found
end

local function wanted(token)
    return Core.Option("plateQuest") and Game.CanAttack(token) == true and Game.IsDead(token) ~= true
        and objective(token) == true
end

local onHealth

local function hide(token)
    local mark = shown[token]
    if not mark then return end
    shown[token] = nil
    if holder[mark] == token then
        holder[mark] = nil
        mark:Hide()
    end
    Core.OffUnit(token, "UNIT_HEALTH", onHealth)
    Core.OffUnit(token, "UNIT_FACTION", onHealth)
end

local function rowInUse(w)
    if not w.row or not Core.Option("plateDebuffs") then return false end
    local Auras = ns.Auras
    return not (Auras and Auras.Available and Auras.Available() == false)
end

local function place(token, plate, mark)
    local Plates = ns.Plates
    local w = Plates and Plates.Enemy(token)
    local anchor, beside = nil, false
    if w and w.plate == plate then
        beside = rowInUse(w)
        anchor = beside and w.frame or w.name
    else
        anchor = GamePlates.Anchor(plate)
    end
    local gap = 2
    if not anchor then anchor, gap = plate, 0 end
    if placed[mark] == anchor and side[mark] == beside then return end
    placed[mark], side[mark] = anchor, beside
    mark:ClearAllPoints()
    if beside then
        mark:SetPoint("BOTTOMRIGHT", anchor, "TOPLEFT", -2, 1)
    else
        mark:SetPoint("BOTTOM", anchor, "TOP", 0, gap)
    end
end

function PlateQuests.Update(token)
    if not started or type(token) ~= "string" then return false end
    local plate = GamePlates.PlateOf(token)
    if plate then

        local now = cameFor[plate]
        if now and now ~= token then
            hide(token)
            return false
        end
    end
    local mark = plate and wanted(token) and GamePlates.Mark(plate) or nil
    if not mark then
        hide(token)

        local old = plate and marks[plate]
        if old and holder[old] then hide(holder[old]) end
        return false
    end
    marks[plate] = mark
    if not dressed[mark] then
        dressed[mark] = true
        mark:SetSize(SIZE, SIZE)
        if GamePlates.HasAtlas(QUEST_ATLAS) then mark:SetAtlas(QUEST_ATLAS) else mark:SetTexture(QUEST_PICTURE) end
    end
    place(token, plate, mark)
    local before = shown[token]
    if before ~= mark then
        if before then
            if holder[before] == token then
                holder[before] = nil
                before:Hide()
            end
        else
            Core.OnUnit(token, "UNIT_HEALTH", onHealth)
            Core.OnUnit(token, "UNIT_FACTION", onHealth)
        end
        shown[token] = mark
    end
    if holder[mark] ~= token then
        holder[mark] = token
        mark:Show()
    end
    return true
end

function PlateQuests.Place(token)
    local mark = shown[token]
    if not mark or holder[mark] ~= token then return end
    local plate = GamePlates.PlateOf(token)
    if plate then place(token, plate, mark) else hide(token) end
end

function PlateQuests.Hide(token) hide(token) end

function PlateQuests.Shown(token)
    local mark = shown[token]
    return mark ~= nil and holder[mark] == token
end

function PlateQuests.Cached() return cached end

onHealth = function(_, token)
    if shown[token] and (Game.IsDead(token) == true or Game.CanAttack(token) == false) then hide(token) end
    return nil
end

local queue, queued, at = {}, 0, 0

local function enqueue(token, plate)
    if plate then cameFor[plate] = token end
    queued = queued + 1
    queue[queued] = token
end

local function walk()
    local budget = Core.InCombat() and BUDGET_COMBAT or BUDGET
    local began = debugprofilestop()
    local done = 0
    while at < queued do
        at = at + 1
        PlateQuests.Update(queue[at])
        queue[at] = nil
        done = done + 1
        if done >= STEP or debugprofilestop() - began >= budget then break end
    end
    if at >= queued then
        queued, at = 0, 0
        walkClock:Stop()
    end
end

local function all()
    for i = queued, 1, -1 do queue[i] = nil end
    queued, at = 0, 0
    GamePlates.Each(enqueue)
    if queued > 0 then walkClock:Start() else walkClock:Stop() end
end

local hiding = {}
local function none()
    local n = 0
    for token in pairs(shown) do
        n = n + 1
        hiding[n] = token
    end
    for i = 1, n do
        hide(hiding[i])
        hiding[i] = nil
    end
end

local function afterBurst()
    answers, times, cached = {}, {}, 0
    if Core.Option("plateQuest") then all() end
    local Plates = ns.Plates
    if Plates and Plates.ServiceIcons then Plates.ServiceIcons() end
end

local function onQuestLog()
    if not Core.Waiting("PlateQuests.burst") then Core.After(BURST, "PlateQuests.burst", afterBurst) end
end

local BURST_SYNC = 2
local burstAt, burstCount = -1, 0

local function onAdded(_, token)
    if issecretvalue and issecretvalue(token) then return end
    if type(token) ~= "string" then return end
    local plate = GamePlates.PlateOf(token)
    if plate then cameFor[plate] = token end
    if started and Core.Option("plateQuest") and Game.CanAttack(token) == true and Game.IsDead(token) ~= true then
        local now = GetTime()
        local guid = Game.GUID(token)
        local at = guid and times[guid]
        if not (at and now - at < KEEP) then
            if now ~= burstAt then
                burstAt, burstCount = now, 1
            else
                burstCount = burstCount + 1
            end
            if burstCount > BURST_SYNC then
                enqueue(token, plate)
                walkClock:Start()
                return
            end
        end
    end
    PlateQuests.Update(token)
end

local function onRemoved(_, token)
    if issecretvalue and issecretvalue(token) then return end
    if type(token) ~= "string" then return end
    hide(token)
    local plate = GamePlates.PlateOf(token)
    if plate and cameFor[plate] == token then cameFor[plate] = nil end

    enqueue(token)
    walkClock:Start()
end

local function onOption(_, on)
    if not started then return end
    if on then
        all()
    else
        walkClock:Stop()
        none()
    end
end

function PlateQuests.Start()
    if started or not Game.has.plates then return end
    walkClock = Core.Clock("PlateQuests.walk", 0, walk)
    started = true
    Core.On("NAME_PLATE_UNIT_ADDED", onAdded)
    Core.On("NAME_PLATE_UNIT_REMOVED", onRemoved)
    Core.On("QUEST_LOG_UPDATE", onQuestLog)
    Core.OnUnit("player", "UNIT_QUEST_LOG_CHANGED", onQuestLog)
    Core.OnOption("plateQuest", onOption)

    if Core.Option("plateQuest") then all() end
end
