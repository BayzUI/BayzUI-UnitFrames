local ADDON, ns = ...

local type, pairs, select, pcall, rawget, setmetatable = type, pairs, select, pcall, rawget, setmetatable
local sort = table.sort
local CreateFrame, UIParent = CreateFrame, UIParent
local hooksecurefunc = rawget(_G, "hooksecurefunc")
local issecretvalue = rawget(_G, "issecretvalue")

local Core = ns.Core
local Native = Core.Module("Native", {})

local KEY = "Native.pass"
local NEXT, RETRY = "Native.next", "Native.retry"
local RAID_ADDON = "Blizzard_CompactRaidFrames"
local MENU_DEPTH = 4
local TOTEM_GAP, CAST_GAP = 3, 4

local GROUPS = {
    { wish = "cast", names = { "PlayerCastingBarFrame", "CastingBarFrame" }, keep = true, cast = true },
    { wish = "player", names = { "PlayerFrame" }, first = true },
    { wish = "target", names = { "TargetFrame" }, menu = true },
    { wish = "target", names = { "TargetFrameToT" } },
    { wish = "focus", names = { "FocusFrame" } },
    { wish = "pet", names = { "PetFrame" } },
    { wish = "party", names = { "PartyFrame" } },
    { wish = "party", names = { "PartyMemberFrame1" } },
    { wish = "party", names = { "PartyMemberFrame2" } },
    { wish = "party", names = { "PartyMemberFrame3" } },
    { wish = "party", names = { "PartyMemberFrame4" } },
    { wish = "party", names = { "CompactPartyFrame" }, keep = true },
    { wish = "raid", names = { "CompactRaidFrameContainer" }, keep = true },
}

local QUIET = { "PlayerFrameAlternateManaBar", "AlternatePowerBar" }

local SWITCHES = { player = true, target = true, focus = true, pet = true, party = true, raid = true }

local recs = setmetatable({}, { __mode = "k" })
local away
local totem = { loose = true }
local castRoom = 16
local wish = {}
local listening, watching, generateHooked = false, false, false
local apply

local function call(frame, method, ...)
    local fn = frame[method]
    if type(fn) ~= "function" then return false end
    return (pcall(fn, frame, ...))
end

local function value(frame, method)
    local fn = frame[method]
    if type(fn) ~= "function" then return nil end
    local ok, got = pcall(fn, frame)
    if not ok or (issecretvalue and issecretvalue(got)) then return nil end
    return got
end

local function answer(frame, method)
    local got = value(frame, method)
    if got == true or got == false then return got end
    return nil
end

local function usable(frame)
    return type(frame) == "table" and answer(frame, "IsForbidden") == false
end

local function named(name)
    local frame = rawget(_G, name)
    if usable(frame) then return frame end
    return nil
end

local function find(group)
    local names = group.names
    for i = 1, #names do
        local frame = named(names[i])
        if frame then return frame, names[i] end
    end
    return nil
end

local function parentOf(frame)
    local fn = frame.GetParent
    if type(fn) ~= "function" then return nil end
    local ok, parent = pcall(fn, frame)
    if ok and type(parent) == "table" then return parent end
    return nil
end

local function home(rec)
    local parent = rec.parent
    if not usable(parent) or parent == away then return UIParent end
    local of = recs[parent]
    if of and of.state == "parked" then return UIParent end
    return parent
end

local function back(frame, rec)
    call(frame, "SetParent", home(rec))
    local strata, level = rec.strata, rec.level
    if type(strata) == "string" and value(frame, "GetFrameStrata") ~= strata then
        call(frame, "SetFrameStrata", strata)
    end
    if type(level) == "number" and value(frame, "GetFrameLevel") ~= level then
        call(frame, "SetFrameLevel", level)
    end
end

local function hide(frame)
    local fn = frame.HideBase
    if type(fn) ~= "function" then fn = frame.Hide end
    if type(fn) == "function" then pcall(fn, frame) end
end

local function editing()
    local manager = rawget(_G, "EditModeManagerFrame")
    return type(manager) == "table" and answer(manager, "IsShown") == true
end

local function padOn()
    local pad = ns.GamePad
    if type(pad) ~= "table" or type(pad.IsActive) ~= "function" then return false end
    local ok, on = pcall(pad.IsActive)
    return ok and on == true
end

local function request()
    Core.AfterCombat(KEY, apply)
end

local function later()
    Core.Next(NEXT, request)
end

local function wishes()
    local all = Core.Option("hideBlizzard") == true
    wish.player = all and Core.Enabled("player")
    wish.target = all and Core.Enabled("target")
    wish.focus = all and Core.Enabled("focus")
    wish.pet = all and Core.Enabled("pet")
    wish.party = all and Core.Enabled("party")
    wish.raid = all and Core.Enabled("raid")
    wish.cast = Core.Option("playerCastbar") == true and Core.Enabled("player")
    return wish
end

local function totemSpot()
    local x, y = 0, TOTEM_GAP
    if Core.Option("portraits") == true then
        local _, height = Core.FrameSize("big")
        x = height + 2
    end
    if Core.Option("playerCastbar") == true then y = y + castRoom + CAST_GAP end
    return x, y
end

local function placeTotems(dry)
    if not totem.rescued then return false end
    local bar, mine = named("TotemFrame"), rawget(_G, "BayzUIUF_player")
    if not bar or type(mine) ~= "table" then return false end
    local x, y = totemSpot()
    local host = totem.host
    local moved = totem.x ~= x or totem.y ~= y or totem.on ~= mine
    local strayed = parentOf(bar) ~= host
    if not moved and not strayed and not totem.loose then return false end
    if dry then return true end
    if strayed then call(bar, "SetParent", host) end
    if moved then
        host:ClearAllPoints()
        host:SetPoint("BOTTOMLEFT", mine, "TOPLEFT", x, y)
        totem.x, totem.y, totem.on = x, y, mine
    end
    if totem.loose then
        totem.loose = false
        call(bar, "ClearAllPoints")
        call(bar, "SetPoint", "BOTTOMLEFT", host, "BOTTOMLEFT", 0, 0)
    end
    return true
end

local function totemsMoved()
    totem.loose = true
    local bar = named("TotemFrame")
    if not bar or not totem.host then return end
    local fixed = answer(bar, "IsProtected") ~= false or answer(totem.host, "IsProtected") ~= false
    if fixed and Core.InCombat() then
        request()
    else
        placeTotems(false)
    end
end

local function rescueTotems()
    local bar = named("TotemFrame")
    if not bar then return end
    if not totem.host then
        local host = CreateFrame("Frame", nil, UIParent)
        host:SetSize(1, 1)
        totem.host = host
    end
    call(bar, "SetParent", totem.host)
    totem.rescued, totem.loose = true, true
    if not totem.hooked and hooksecurefunc and type(bar.Update) == "function" then
        totem.hooked = true
        pcall(hooksecurefunc, bar, "Update", totemsMoved)
    end
end

local function quietBars()
    for i = 1, #QUIET do
        local bar = named(QUIET[i])
        if bar then call(bar, "UnregisterAllEvents") end
    end
end

local function onSetParent(frame, parent)
    local rec = recs[frame]
    if rec and rec.state == "parked" and parent ~= away then
        rec.astray = true
        later()
    end
end

local mute
local function children(frame) return frame:GetChildren() end
local function muteEach(depth, ok, ...)
    if not ok then return end
    for i = 1, select("#", ...) do mute((select(i, ...)), depth) end
end
mute = function(frame, depth)
    if not usable(frame) then return end
    if answer(frame, "IsMouseEnabled") ~= false then call(frame, "EnableMouse", false) end
    if depth > 0 then muteEach(depth - 1, pcall(children, frame)) end
end

local function change(group, frame, name, want)
    local rec = recs[frame]
    if not rec then
        rec = { name = name, cast = group.cast }
        recs[frame] = rec
    end
    local state = rec.state
    if not away then
        away = CreateFrame("Frame")
        away:Hide()
    end
    if state == nil then
        if group.first then
            rescueTotems()
            quietBars()
        end
        rec.parent = parentOf(frame)
        rec.strata, rec.level = value(frame, "GetFrameStrata"), value(frame, "GetFrameLevel")
        rec.motion, rec.click = answer(frame, "IsMouseMotionEnabled"), answer(frame, "IsMouseClickEnabled")
        if rec.motion == nil and rec.click == nil then
            rec.motion = answer(frame, "IsMouseEnabled")
            rec.click = rec.motion
        end

        if not group.keep then call(frame, "UnregisterAllEvents") end
    end
    rec.astray = nil
    if want == "parked" then
        rec.state = want
        if state ~= "parked" and not group.keep then hide(frame) end
        call(frame, "SetParent", away)
        if state == nil and (rec.motion == true or rec.click == true) then call(frame, "EnableMouse", false) end
        if not rec.hooked and hooksecurefunc then
            rec.hooked = true
            pcall(hooksecurefunc, frame, "SetParent", onSetParent)
        end
    elseif want == "kept" then
        rec.state = want
        if state == "parked" then back(frame, rec) end
        call(frame, "SetAlpha", 0)
        mute(frame, MENU_DEPTH)
    else
        rec.state = nil
        back(frame, rec)
        if rec.motion == true and rec.click == true then
            call(frame, "EnableMouse", true)
        elseif rec.motion == true then
            call(frame, "SetMouseMotionEnabled", true)
        elseif rec.click == true then
            call(frame, "SetMouseClickEnabled", true)
        end
    end
end

local function settle(dry)
    local wanted, pad = wishes(), nil
    for i = 1, #GROUPS do
        local group = GROUPS[i]
        local frame, name = find(group)
        if frame then
            local rec = recs[frame]
            local state = rec and rec.state or nil
            local want = wanted[group.wish] and "parked" or nil
            if want and group.menu then
                if pad == nil then pad = padOn() end
                if pad then want = "kept" end
            end

            if not want and state and not group.keep then want = state end
            if want ~= state or (rec and rec.astray) then
                if dry then return true end
                change(group, frame, name, want)
            end
        end
    end
    return placeTotems(dry)
end

local function sound(kit)
    local kits, play = rawget(_G, "SOUNDKIT"), rawget(_G, "PlaySound")
    local id = type(kits) == "table" and kits[kit] or nil
    if id and type(play) == "function" then pcall(play, id) end
end

local function targetRec()
    local frame = rawget(_G, "TargetFrame")
    return frame ~= nil and recs[frame] or nil
end

local function onTarget()
    local rec = targetRec()
    if not rec or not rec.state then return end
    local Game, Facts = ns.Game, ns.GameNative
    if not Game or not Facts or Facts.Replacing() == true then return end
    local there = Game.Exists("target")
    if there == true then
        if Facts.IsEnemy("target") == true then
            sound("IG_CREATURE_AGGRO_SELECT")
        elseif Facts.IsFriend("target") == true then
            sound("IG_CHARACTER_NPC_SELECT")
        else
            sound("IG_CREATURE_NEUTRAL_SELECT")
        end
    elseif there == false and rec.state ~= "kept" and Facts.TargetLoose() ~= true then

        sound("INTERFACE_SOUND_LOST_TARGET_UNIT")
    end
end

local function onGenerate()
    if wishes().party then later() end
end

local follow
local function onAddon(_, name)
    if name ~= RAID_ADDON then return end
    request()
    follow()
end

follow = function()
    local wanted = wishes()
    local rec = targetRec()
    local silent = rec ~= nil and rec.state ~= nil
    if silent ~= listening then
        listening = silent
        if silent then
            Core.On("PLAYER_TARGET_CHANGED", onTarget)
        else
            Core.Off("PLAYER_TARGET_CHANGED", onTarget)
        end
    end
    local missing = wanted.raid and rawget(_G, "CompactRaidFrameContainer") == nil
    if missing ~= watching then
        watching = missing
        if missing then Core.On("ADDON_LOADED", onAddon) else Core.Off("ADDON_LOADED", onAddon) end
    end
    if wanted.party and not generateHooked and hooksecurefunc
        and type(rawget(_G, "CompactPartyFrame_Generate")) == "function" then
        generateHooked = true
        pcall(hooksecurefunc, "CompactPartyFrame_Generate", onGenerate)
    end
end

apply = function()
    if editing() then

        if settle(true) then Core.After(1, RETRY, request) end
    else
        settle(false)
    end
    follow()
end

local function tellReload()
    local wanted, fresh = wishes(), false
    for i = 1, #GROUPS do
        local group = GROUPS[i]
        if not group.keep then
            local frame = rawget(_G, group.names[1])
            local rec = frame ~= nil and recs[frame] or nil
            if rec and rec.state then
                if wanted[group.wish] then
                    rec.told = nil
                elseif not rec.told then
                    rec.told, fresh = true, true
                end
            end
        end
    end
    if fresh and ns.Text then Core.Print(ns.Text.Get("reloadNeeded")) end
end

local function onOption(key, _, _, frameKey)
    if key == "enabled" and not SWITCHES[frameKey] then return end
    if not Core.InCombat() then
        request()
    elseif settle(true) then
        Core.NoteAfterCombat()
        request()
    end
    follow()
    tellReload()
end

function Native.Start()
    Core.OnOption({ "hideBlizzard", "playerCastbar", "portraits", "enabled" }, onOption)
    request()
    follow()
end

function Native.Parked(name)
    local frame = type(name) == "string" and rawget(_G, name) or nil
    local rec = frame ~= nil and recs[frame] or nil
    return rec ~= nil and rec.state == "parked"
end

function Native.Describe()
    local names, kept, cast = {}, false, false
    for _, rec in pairs(recs) do
        if rec.state == "parked" then
            names[#names + 1] = rec.name
            if rec.cast then cast = true end
        elseif rec.state == "kept" then
            kept = true
        end
    end
    sort(names)
    return { parked = names, totemsRescued = totem.rescued == true, targetKept = kept, castbarAway = cast }
end

function Native.CastRoom(height)
    if type(height) ~= "number" or height ~= height or height < 0 or height > 200 then return false end
    if height == castRoom then return true end
    castRoom = height
    if totem.rescued then
        if Core.InCombat() then
            if placeTotems(true) then request() end
        else
            request()
        end
    end
    return true
end
