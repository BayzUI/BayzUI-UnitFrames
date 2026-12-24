local ADDON, ns = ...

local type, pairs, next, rawget, pcall = type, pairs, next, rawget, pcall
local setmetatable, remove, lower, min = setmetatable, table.remove, string.lower, math.min
local GetTime = GetTime
local issecretvalue = rawget(_G, "issecretvalue")

local Core = ns.Core
local Game, GamePlates, Text = ns.Game, ns.GamePlates, ns.Text

local Plates = Core.Module("Plates", {})

local CAP, FRIEND_CAP, PREWARM, PREWARM_INSTANCE, PREWARM_STEP = 40, 120, 20, 28, 2
local LOOK_DELAY, TEND_PERIOD, TEND_BATCH = 0.3, 0.5, 8
local BLANK_RETRIES, BLANK_FIRST, BLANK_PERIOD = 8, 0.25, 0.5
Plates.CAP, Plates.FRIEND_CAP, Plates.PREWARM, Plates.PREWARM_INSTANCE = CAP, FRIEND_CAP, PREWARM, PREWARM_INSTANCE

local Looks, Quests
local started, blocked, warned = false, false, false
local enemies, friends = {}, {}
local enemyPool, friendPool = {}, {}
local made, friendsMade = {}, 0
local byPlate = setmetatable({}, { __mode = "k" })
local cameFor = setmetatable({}, { __mode = "k" })
local attached, serial = 0, 0
local targetWidget, hadTarget = nil, false
local tendClock, warmClock
local take, retake, applySettings

local function plainText(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return type(value) == "string" and value or nil
end

local function alphaOf(frame, effective)
    local read = effective and frame.GetEffectiveAlpha or frame.GetAlpha
    if type(read) ~= "function" then return nil end
    local ok, alpha = pcall(read, frame)
    if not ok or (issecretvalue and issecretvalue(alpha)) or type(alpha) ~= "number" then return nil end
    return alpha
end

local function inDungeon()
    local inside, kind = Game.InInstance()
    return inside == true and (kind == "party" or kind == "raid")
end

local onEnemyEvent, onFriendEvent
local lookAt, lookSerial, lookSecond = {}, {}, {}
local recheck = {}
local blanks, blankList, retryingBlank = {}, {}, nil
local runBlanks

local function clearBlank(token)
    if blanks[token] == nil then return end
    blanks[token] = nil
    if not next(blanks) then Core.Cancel("Plates.blank") end
end

local function clearAllBlanks()
    for token in pairs(blanks) do blanks[token] = nil end
    Core.Cancel("Plates.blank")
end

local function deferBlank(token, left)
    local nextLeft = left or BLANK_RETRIES
    if nextLeft <= 0 then
        clearBlank(token)
        return
    end
    blanks[token] = nextLeft
    if not Core.Waiting("Plates.blank") then
        Core.After(left == nil and BLANK_FIRST or BLANK_PERIOD, "Plates.blank", runBlanks)
    end
end

local function listen(token, events, fn)
    for i = 1, #events do Core.OnUnit(token, events[i], fn) end
end

local function unlisten(token, events, fn)
    for i = 1, #events do Core.OffUnit(token, events[i], fn) end
end

local function pooled(w, pool)
    local frame = w.frame
    frame:Hide()
    frame:ClearAllPoints()
    frame:SetParent(UIParent)
    w.unit, w.plate = nil, nil
    pool[#pool + 1] = w
end

local function unhook(w)
    local plate = w.plate
    Looks.Clear(w)
    if plate then
        if byPlate[plate] == w then byPlate[plate] = nil end
        GamePlates.Restore(plate)
    end
    if targetWidget == w then targetWidget = nil end
    attached = attached - 1
end

local function release(token)
    local had = false
    local w = enemies[token]
    if w then
        had = true
        enemies[token] = nil
        unlisten(token, Looks.ENEMY_EVENTS, onEnemyEvent)
        unhook(w)
        pooled(w, enemyPool)
    end
    w = friends[token]
    if w then
        had = true
        friends[token] = nil
        unlisten(token, Looks.FRIEND_EVENTS, onFriendEvent)
        if w.barEvents then unlisten(token, Looks.FRIEND_BAR_EVENTS, onFriendEvent) end
        unhook(w)
        w.kind, w.barEvents = nil, nil
        pooled(w, friendPool)
    end
    if had then
        lookAt[token], lookSerial[token], lookSecond[token] = nil, nil, nil
        if attached <= 0 then
            attached = 0
            tendClock:Stop()
            Core.Cancel("Plates.look")
        end
        if Quests then Quests.Place(token) end
    end
    return had
end

local releasing = {}
local function releaseAll(map, kind)
    local n = 0
    for token, w in pairs(map) do
        if not kind or w.kind == kind then
            n = n + 1
            releasing[n] = token
        end
    end
    for i = 1, n do
        release(releasing[i])
        releasing[i] = nil
    end
end

local function stillValid(token, w)
    return w.plate ~= nil and GamePlates.PlateOf(token) == w.plate and Game.Exists(token) ~= false
end

local function sweepStale()
    local n = 0
    for token, w in pairs(enemies) do
        if not stillValid(token, w) then
            n = n + 1
            releasing[n] = token
        end
    end
    for token, w in pairs(friends) do
        if not stillValid(token, w) then
            n = n + 1
            releasing[n] = token
        end
    end
    for i = 1, n do
        release(releasing[i])
        releasing[i] = nil
    end
    for token in pairs(blanks) do
        if not GamePlates.PlateOf(token) or Game.Exists(token) == false then
            blanks[token] = nil
        end
    end
    if not next(blanks) then Core.Cancel("Plates.blank") end
end

local function say()
    Core.Print(Text.Get("platesBlocked"))
end

local function giveUp()
    if blocked then return end
    blocked = true
    releaseAll(enemies)
    releaseAll(friends)
    clearAllBlanks()
    Core.Cancel("Plates.look")
    Core.Cancel("Plates.retake")
    warmClock:Stop()
    if not warned then
        warned = true
        Core.Next("Plates.blocked", say)
    end
    applySettings()
end

local function spoiled(w)
    local token = w.unit
    if not token then return end
    if enemies[token] == w then
        giveUp()
    else
        release(token)
    end
end

local due = {}
local runLooks

local function lookLater(w, second)
    local token = w.unit
    lookAt[token], lookSerial[token], lookSecond[token] = GetTime() + LOOK_DELAY, w.serial, second or nil
    if not Core.Waiting("Plates.look") then Core.After(LOOK_DELAY, "Plates.look", runLooks) end
end

runLooks = function()
    local now = GetTime() + 0.001
    local n = 0
    for token, at in pairs(lookAt) do
        if at <= now then
            n = n + 1
            due[n] = token
        end
    end
    for i = 1, n do
        local token = due[i]
        due[i] = nil
        local wanted, second = lookSerial[token], lookSecond[token]
        lookAt[token], lookSerial[token], lookSecond[token] = nil, nil, nil
        local w = enemies[token] or friends[token]
        if w and wanted and w.serial == wanted and w.plate then
            if not stillValid(token, w) then
                release(token)
            else
                local seen = GamePlates.Look(w.plate, w.frame, alphaOf)
                if seen == "stuck" or (seen == "shown" and second) then
                    spoiled(w)
                elseif seen == "shown" then
                    if GamePlates.Fade(w.plate, w.frame, alphaOf) then lookLater(w, true) else spoiled(w) end
                end
            end
        end
    end
    local soonest
    for _, at in pairs(lookAt) do
        if not soonest or at < soonest then soonest = at end
    end
    if soonest and not Core.Waiting("Plates.look") then
        local wait = soonest - GetTime()
        Core.After(wait > 0 and wait or 0, "Plates.look", runLooks)
    end
end

local function refade(w)
    if not w.unit or not w.plate then return end
    if GamePlates.Fade(w.plate, w.frame, alphaOf) then lookLater(w) else spoiled(w) end
end

local turn, turnAt = {}, 0
local function tend()
    if turnAt >= #turn then
        for i = #turn, 1, -1 do turn[i] = nil end
        for token in pairs(enemies) do turn[#turn + 1] = token end
        for token in pairs(friends) do turn[#turn + 1] = token end
        turnAt = 0
    end
    for _ = 1, TEND_BATCH do
        if turnAt >= #turn then break end
        turnAt = turnAt + 1
        local token = turn[turnAt]
        local w = enemies[token] or friends[token]
        if w and w.plate then
            if not stillValid(token, w) then
                release(token)
            elseif GamePlates.Tend(w.plate, w.frame, alphaOf) then
                lookLater(w)
            elseif not lookAt[token] and GamePlates.Look(w.plate, w.frame, alphaOf) ~= "gone" then
                refade(w)
            end
        end
    end
end

local function haveTarget()
    return Game.Exists("target") == true
end

local function newEnemy()
    if #made >= CAP then return nil end
    local w = Looks.NewEnemy()
    made[#made + 1] = w
    return w
end

local function takeEnemy(token, plate)
    local w = remove(enemyPool) or newEnemy()
    if not w then return end
    if not w.cast or not w.row then Looks.Mend(w) end
    serial = serial + 1
    w.unit, w.plate, w.serial = token, plate, serial
    if not GamePlates.Hold(w.frame, plate, Core.Option("plateScale")) then
        pooled(w, enemyPool)
        return
    end
    enemies[token], byPlate[plate] = w, w
    attached = attached + 1
    listen(token, Looks.ENEMY_EVENTS, onEnemyEvent)

    if not GamePlates.Fade(plate, w.frame, alphaOf) then
        giveUp()
        return
    end
    Looks.Enemy(w)
    local isTarget = Game.Same(token, "target") == true
    if isTarget then targetWidget = w end
    Looks.Target(w, isTarget, hadTarget)
    w.frame:Show()
    lookLater(w)
    tendClock:Start()
end

local function friendKind(token)
    local mode = Core.Option("friendlyPlates")
    if mode ~= "name" and mode ~= "bar" then return nil end
    if Game.Same(token, "player") == true then return nil end
    if GamePlates.WidgetsOnly(token) == true then return nil end
    local kind = GamePlates.Kind(token) or "npc"
    if kind == "pet" and (not Core.Option("plateFriendlyPets") or inDungeon()) then return nil end
    if kind == "npc" and not Core.Option("plateFriendlyNPCs") then return nil end
    return kind
end

local runRechecks

local function takeFriend(token, plate, kind)
    local w = remove(friendPool)
    if not w then
        if friendsMade >= FRIEND_CAP then return end
        w = Looks.NewFriend()
        friendsMade = friendsMade + 1
    end
    serial = serial + 1
    w.unit, w.plate, w.kind, w.serial = token, plate, kind, serial
    Looks.Friend(w)
    if w.nameBlank then
        Looks.Clear(w)
        w.kind = nil
        pooled(w, friendPool)
        deferBlank(token, retryingBlank)
        return
    end

    if not GamePlates.Hold(w.frame, plate, Core.Option("plateScale"))
        or not GamePlates.Fade(plate, w.frame, alphaOf) then
        Looks.Clear(w)
        GamePlates.Restore(plate)
        w.kind = nil
        pooled(w, friendPool)
        return
    end
    friends[token], byPlate[plate] = w, w
    attached = attached + 1
    listen(token, Looks.FRIEND_EVENTS, onFriendEvent)
    w.barEvents = Core.Option("friendlyPlates") == "bar"
    if w.barEvents then listen(token, Looks.FRIEND_BAR_EVENTS, onFriendEvent) end
    if Game.Same(token, "target") == true then targetWidget = w end
    w.frame:Show()
    lookLater(w)
    tendClock:Start()
    recheck[token] = serial
    Core.Next("Plates.recheck", runRechecks)
end

take = function(token, second)
    if type(token) ~= "string" then return end
    release(token)
    if not retryingBlank then clearBlank(token) end
    if blocked or not started then return end
    local plate = GamePlates.PlateOf(token)
    if not plate then
        if not second and attached > 0 then sweepStale() end
        return
    end
    if second then

        local now = cameFor[plate]
        if now and now ~= token then return end
    else
        cameFor[plate] = token
    end

    local before = byPlate[plate]
    if before and before.unit and before.unit ~= token then release(before.unit) end
    local attackable = Game.CanAttack(token)
    if attackable == true then
        if Core.Option("nameplates") then takeEnemy(token, plate) end
    elseif attackable == false then
        local kind = friendKind(token)
        if kind then takeFriend(token, plate, kind) end
    elseif not second then
        recheck[token] = 0
        Core.Next("Plates.recheck", runRechecks)
    end
    if not enemies[token] and not friends[token] then GamePlates.Restore(plate) end
    if Quests then Quests.Place(token) end
end

retake = function(token, second)
    take(token, second)
    if Quests then Quests.Update(token) end
end

local asking = {}
runRechecks = function()
    local n = 0
    for token in pairs(recheck) do
        n = n + 1
        asking[n] = token
    end
    for i = 1, n do
        local token = asking[i]
        asking[i] = nil
        local wanted = recheck[token]
        recheck[token] = nil
        if wanted == 0 then
            if not enemies[token] and not friends[token] then retake(token, true) end
        else
            local w = friends[token]
            if w and w.serial == wanted then
                if Game.CanAttack(token) == true then
                    retake(token)
                else
                    local kind = GamePlates.Kind(token)
                    if kind and kind ~= w.kind then retake(token) end
                end
            end
        end
    end
end

runBlanks = function()
    local n = 0
    for token in pairs(blanks) do
        n = n + 1
        blankList[n] = token
    end
    for i = 1, n do
        local token = blankList[i]
        blankList[i] = nil
        local left = blanks[token]
        blanks[token] = nil
        if left and not blocked and started and not enemies[token] and not friends[token]
            and GamePlates.PlateOf(token) and Game.Exists(token) ~= false then
            retryingBlank = left - 1
            take(token)
            retryingBlank = nil
        end
    end
    if next(blanks) and not Core.Waiting("Plates.blank") then
        Core.After(BLANK_PERIOD, "Plates.blank", runBlanks)
    end
end

local function takeFree(token)
    if not enemies[token] and not friends[token] then take(token) end
end

local function judge(token)
    if enemies[token] then return end
    local w = friends[token]
    if not w then return take(token) end
    local attackable = Game.CanAttack(token)
    if attackable == nil then return end
    local kind = attackable == false and friendKind(token) or nil
    if kind ~= w.kind or w.barEvents ~= (Core.Option("friendlyPlates") == "bar") then retake(token) end
end

local function retakeFriends()
    if blocked or not started then return end
    GamePlates.Each(judge)
end

function Plates.Retake()
    if not started then return end
    releaseAll(enemies)
    releaseAll(friends)
    clearAllBlanks()
    GamePlates.Each(takeFree)
end

local function warmWanted()
    return min(Game.InInstance() == true and PREWARM_INSTANCE or PREWARM, CAP)
end

local function mend()
    for i = 1, #made do
        local w = made[i]
        if not w.cast or not w.row then
            local cast, row = w.cast, w.row
            Looks.Mend(w)
            if w.unit and enemies[w.unit] == w then
                if w.cast and not cast then Looks.EnemyCast(w) end
                if w.row and not row then
                    Looks.EnemyRow(w)
                    if Quests then Quests.Place(w.unit) end
                end
            end
        end
    end
end

local function warm()
    if Core.InCombat() or blocked or not Core.Option("nameplates") then
        warmClock:Stop()
        return
    end
    local wanted = warmWanted()
    for _ = 1, PREWARM_STEP do
        if #made >= wanted then break end
        enemyPool[#enemyPool + 1] = newEnemy()
    end
    if #made >= wanted then warmClock:Stop() end
end

local function prewarm()
    if not started or blocked or Core.InCombat() then return end
    mend()
    if Core.Option("nameplates") and #made < warmWanted() then warmClock:Start() end
end

local PET_PLATES = {
    { "nameplateShowFriendlyPlayerMinions", "nameplateShowFriendlyMinions" },
    { "nameplateShowFriendlyPlayerPets", "nameplateShowFriendlyPets" },
    { "nameplateShowFriendlyPlayerGuardians", "nameplateShowFriendlyGuardians" },
    { "nameplateShowFriendlyPlayerTotems", "nameplateShowFriendlyTotems" },
}
local PLAYER_NAMES = { "UnitNameFriendlyPlayerName" }
local PET_NAMES = { "UnitNameFriendlyPetName", "UnitNameFriendlyGuardianName", "UnitNameFriendlyMinionName",
    "UnitNameFriendlyTotemName" }
local NPC_NAMES = { "UnitNameFriendlySpecialNPCName", "UnitNameInteractiveNPC" }
local PLAYER_DISTANCE = "nameplatePlayerMaxDistance"

local KIND_SETTINGS = { nameplateshowfriendlyplayers = true, nameplateshowfriends = true,
    nameplateshowfriendlynpcs = true }
for i = 1, #PET_PLATES do
    KIND_SETTINGS[lower(PET_PLATES[i][1])], KIND_SETTINGS[lower(PET_PLATES[i][2])] = true, true
end

local function overlapSetting()
    return GamePlates.Known("nameplateMotion", "nameplateStackingTypes")
end

local function pick(first, second)
    local name = GamePlates.Known(first, second)
    if first ~= name and GamePlates.Owned(first) then GamePlates.GiveBack(first) end
    if second and second ~= name and GamePlates.Owned(second) then GamePlates.GiveBack(second) end
    return name
end

local function manage(name, want, value)
    if not name then return end
    if want then
        GamePlates.Take(name, value)
    elseif GamePlates.Owned(name) then
        GamePlates.GiveBack(name)
    end
end

local function manageAll(names, want, value)
    for i = 1, #names do manage(GamePlates.Known(names[i]), want, value) end
end

local function manageKind(name, show, hide)
    if not name then return end
    if show then
        GamePlates.Take(name, "1")
    elseif hide then
        GamePlates.Take(name, "0")
    elseif GamePlates.Owned(name) then
        GamePlates.GiveBack(name)
    end
end

-- Inside dungeons and raids the game keeps friendly plates to itself, so recording mode
-- cannot rename them there; hiding them is the only way to keep the names off the screen.
local function hiddenForRecording()
    local Privacy = ns.Privacy
    return Privacy ~= nil and Privacy.Active ~= nil and Privacy.Active("plates") == true
        and Privacy.PrimaryMode() ~= "keep"
end

local function settings()
    local mode = Core.Option("friendlyPlates")
    local on = not blocked and (mode == "name" or mode == "bar")
    local inside = Game.InInstance() == true
    local dungeon = inside and inDungeon()
    local ours = on and not inside
    local masked = dungeon and hiddenForRecording()
    local hide = on and inside and Core.Option("friendlyHideInstance")
    local pets = on and Core.Option("plateFriendlyPets") and not hide
    local petNamesOnly = pets and dungeon
    local npcs = ours and Core.Option("plateFriendlyNPCs")
    manage(pick("nameplateShowOnlyNames", "nameplateShowOnlyNameForFriendlyPlayerUnits"),
        on and inside and mode == "name", "1")
    manageKind(pick("nameplateShowFriendlyPlayers", "nameplateShowFriends"), ours, hide or masked)
    manageKind(GamePlates.Known("nameplateShowFriendlyNpcs"), npcs, hide)
    for i = 1, #PET_PLATES do
        local name = pick(PET_PLATES[i][1], PET_PLATES[i][2])
        manageKind(name, pets and not petNamesOnly and not masked, hide or petNamesOnly or masked)
    end
    manageAll(PLAYER_NAMES, ours or masked, "0")
    manageAll(PET_NAMES, (ours and pets) or petNamesOnly or masked, petNamesOnly and not masked and "1" or "0")
    manageAll(NPC_NAMES, npcs, "0")
    if GamePlates.Owned(PLAYER_DISTANCE) then GamePlates.GiveBack(PLAYER_DISTANCE) end
    manage(pick("nameplateMotion", "nameplateStackingTypes"), not blocked and Core.Option("plateOverlap"), "0")
end

applySettings = function()
    if not started then return end
    Core.AfterCombat("Plates.settings", settings)
end

function Plates.ApplySettings() applySettings() end

onEnemyEvent = function(event, token)
    local w = enemies[token]
    if not w then return end

    if event == "UNIT_FACTION" and Game.CanAttack(token) == false and Game.IsDead(token) ~= true then
        retake(token)
        return
    end
    Looks.EnemyEvent(w, event)
end

onFriendEvent = function(event, token)
    local w = friends[token]
    if not w then return end
    if event == "UNIT_FACTION" then
        if Game.CanAttack(token) == true then retake(token) else Looks.FriendName(w) end
        return
    end
    Looks.FriendEvent(w, event)
end

local function onAdded(_, token)
    token = plainText(token)
    if token then take(token) end
end

local function onRemoved(_, token)
    token = plainText(token)
    if not token then return end
    clearBlank(token)
    release(token)
    local plate = GamePlates.PlateOf(token)
    if plate and cameFor[plate] == token then cameFor[plate] = nil end

    recheck[token] = 0
    Core.Next("Plates.recheck", runRechecks)
end

local function onForbidden(_, token)
    token = plainText(token)
    if token then
        clearBlank(token)
        release(token)
    end
    if attached > 0 then sweepStale() end
end

local function onTarget()
    local have = haveTarget()
    local plate = have and GamePlates.PlateOf("target") or nil
    local now = plate and byPlate[plate] or nil
    local was = targetWidget
    targetWidget = now
    if have ~= hadTarget then
        hadTarget = have
        for _, w in pairs(enemies) do Looks.Target(w, w == now, have) end
    else
        if was and was ~= now and was.unit and enemies[was.unit] == was then Looks.Target(was, false, have) end
        if now and enemies[now.unit] == now then Looks.Target(now, true, have) end
    end

    if was and was ~= now then refade(was) end
    if now then refade(now) end
end

local function onRaidMarks()
    for _, w in pairs(enemies) do Looks.RaidMark(w) end
    for _, w in pairs(friends) do Looks.RaidMark(w) end
end

local function threatPass()
    for _, w in pairs(enemies) do Looks.EnemyColor(w) end
end

local function onThreat()
    if next(enemies) then Core.Next("Plates.threat", threatPass) end
end

local function rosterPass()
    for _, w in pairs(friends) do Looks.FriendGroup(w) end
    threatPass()
end

local function onRoster()
    if attached > 0 then Core.Next("Plates.roster", rosterPass) end
end

local function rolePass()
    for _, w in pairs(friends) do Looks.FriendRole(w) end
end

local function onRole()
    if next(friends) then Core.Next("Plates.roles", rolePass) end
end

local function onWorld()
    if inDungeon() then releaseAll(friends, "pet") end
    sweepStale()
    applySettings()
    Core.After(1, "Plates.prewarm", prewarm)
end

local function onCombatEnd()
    onThreat()
    prewarm()
end

local function onSetting(_, name)
    name = plainText(name)
    if name and KIND_SETTINGS[lower(name)] and not blocked then Core.Next("Plates.retake", retakeFriends) end
end

function Plates.ServiceIcons()
    if not started then return end
    for _, w in pairs(friends) do
        if w.kind == "npc" then
            Looks.FriendIcon(w)
            if w.subOpen then Looks.FriendSub(w) end
        end
    end
end

local function eachEnemy(paint, how)
    for _, w in pairs(enemies) do paint(w, how) end
end

local function eachFriend(paint)
    for _, w in pairs(friends) do paint(w) end
end

local function kinds()
    applySettings()
    if not blocked then Core.Next("Plates.retake", retakeFriends) end
end

local OPTION = {
    nameplates = function(on)
        if on then
            prewarm()
            GamePlates.Each(takeFree)
        else
            releaseAll(enemies)
            warmClock:Stop()
        end
    end,
    plateCastbar = function() eachEnemy(Looks.EnemyCast) end,
    plateDebuffs = function()
        for token, w in pairs(enemies) do
            Looks.EnemyRow(w)
            if Quests then Quests.Place(token) end
        end
    end,
    plateThreat = function() eachEnemy(Looks.EnemyColor, true) end,
    plateTankMode = function() eachEnemy(Looks.EnemyColor, true) end,
    classColor = function() eachEnemy(Looks.EnemyColor, true) end,
    plateFadeOthers = function()
        for _, w in pairs(enemies) do Looks.Target(w, w == targetWidget, hadTarget) end
    end,
    plateClassification = function() eachEnemy(Looks.EnemyName) end,
    plateScale = function(scale)
        for _, w in pairs(enemies) do w.frame:SetScale(scale) end
        for _, w in pairs(friends) do w.frame:SetScale(scale) end
    end,
    plateFriendlyGuild = function() eachFriend(Looks.FriendSub) end,
    plateFriendlyIcons = function() eachFriend(Looks.FriendIcon) end,
    roleIcons = function() eachFriend(Looks.FriendRole) end,
    friendlyPlates = kinds, plateFriendlyNPCs = kinds, plateFriendlyPets = kinds,
    friendlyHideInstance = function() applySettings() end,
    plateOverlap = function() applySettings() end,
}

local function onOption(key, value)
    if started and OPTION[key] then OPTION[key](value) end
end

function Plates.Start()
    Looks, Quests = ns.PlateLooks, ns.PlateQuests
    if started or not Looks or not Game.has.plates then return end
    tendClock = Core.Clock("Plates.tend", TEND_PERIOD, tend)
    warmClock = Core.Clock("Plates.warm", 0, warm)
    started = true
    hadTarget = haveTarget()
    Core.On("NAME_PLATE_UNIT_ADDED", onAdded)
    Core.On("NAME_PLATE_UNIT_REMOVED", onRemoved)
    Core.On("FORBIDDEN_NAME_PLATE_UNIT_ADDED", onForbidden)
    Core.On("FORBIDDEN_NAME_PLATE_UNIT_REMOVED", onForbidden)
    Core.On("PLAYER_TARGET_CHANGED", onTarget)
    Core.On("RAID_TARGET_UPDATE", onRaidMarks)
    Core.OnUnit("player", "UNIT_THREAT_SITUATION_UPDATE", onThreat)
    Core.On("PLAYER_REGEN_DISABLED", onThreat)
    Core.On("PLAYER_REGEN_ENABLED", onCombatEnd)
    Core.On("PLAYER_ENTERING_WORLD", onWorld)
    Core.On("ZONE_CHANGED_NEW_AREA", onWorld)
    Core.On("GROUP_ROSTER_UPDATE", onRoster)
    Core.On("PLAYER_ROLES_ASSIGNED", onRoster)
    Core.On("PARTY_LEADER_CHANGED", onRoster)
    Core.On("CVAR_UPDATE", onSetting)
    local keys = {}
    for key in pairs(OPTION) do keys[#keys + 1] = key end
    Core.OnOption(keys, onOption)
    local Roles = ns.Roles
    if Roles and Roles.OnChange then Roles.OnChange(onRole) end
    Core.After(1, "Plates.prewarm", prewarm)
    applySettings()

    GamePlates.Each(takeFree)
end

function Plates.Enemy(token) return enemies[token] end

function Plates.Friend(token) return friends[token] end

function Plates.Blocked() return blocked end

function Plates.OverlapCVar()
    if not started then return nil end
    return overlapSetting()
end

local function describePlate(unit)
    local out = { found = false, blocked = blocked, look = "game" }
    local plate = GamePlates.PlateOf(unit)
    if not plate then return out end
    local w = byPlate[plate]
    if w and not w.unit then w = nil end
    local facts = GamePlates.Parts(plate, w and w.frame, alphaOf)
    out.found = true
    facts.plate.label = "plate"
    out[1] = facts.plate
    for i = 1, #facts.parts do
        local row = facts.parts[i]
        row.label = "part" .. i
        out[#out + 1] = row
    end
    if w then
        out.token = w.unit
        out.look = enemies[w.unit] == w and "enemy" or "friend"
        out[#out + 1] = { label = "bayzui", name = out.look, forbidden = false, faded = false,
            visible = w.frame:IsVisible() and true or false, alpha = alphaOf(w.frame, true) }
    end
    return out
end

function Plates.Describe(unit)
    if unit ~= nil then return describePlate(unit) end
    local ranks = { elite = 0, rare = 0, rareelite = 0, boss = 0 }
    local kindCount = { player = 0, pet = 0, npc = 0 }
    local enemyCount, friendCount, rows = 0, 0, 0
    for _, w in pairs(enemies) do
        enemyCount = enemyCount + 1
        if w.rank and ranks[w.rank] then ranks[w.rank] = ranks[w.rank] + 1 end
    end
    for _, w in pairs(friends) do
        friendCount = friendCount + 1
        if w.kind and kindCount[w.kind] then kindCount[w.kind] = kindCount[w.kind] + 1 end
    end
    for i = 1, #made do
        if made[i].row then rows = rows + 1 end
    end
    return {
        enemies = enemyCount, enemyRanks = ranks, friends = friendCount, friendKinds = kindCount,
        friendsPooled = #friendPool, friendsMade = friendsMade, made = #made, pooled = #enemyPool,
        withDebuffRow = rows, waitingForRow = #made - rows, blocked = blocked, cap = CAP,
        friendCap = FRIEND_CAP,
        overlapSetting = started and overlapSetting() or nil,
    }
end
