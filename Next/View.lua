local ADDON, ns = ...

local type, pairs, pcall, tostring, setmetatable, rawget = type, pairs, pcall, tostring, setmetatable, rawget
local tinsert, tremove = table.insert, table.remove
local CreateFrame, wipe = CreateFrame, wipe

local Core = ns.Core
local View = {}

local PASS = "BayzUIUF.view.paint"
local records = setmetatable({}, { __mode = "k" })
local byKey, all, groups = {}, {}, {}
local tokens = {}
local petOf, targetOf = {}, {}
local parts, order = {}, {}
local byEvent, eventParts = {}, {}
local clocks = {}
local dirty, spare, dirtyCount = {}, {}, 0
local waiting, live, started = false, false, false
local reported, scratch = {}, {}

local AHEAD = "BayzUIUF.view.ahead"
local PER_FRAME = 8
local PASS_MS = 4
local ahead, working = false, false
local mendQueue, mendNames = {}, {}
local work

local function complain(name, err)
    if reported[name] then return end
    reported[name] = true
    Core.Error("BayzUI - Unit Frames: the part " .. name .. ": " .. tostring(err))
end

local pass
local recheck

function View.Mark(view, name)
    if not view or not view.shown or not (view.sample or view.token) then return end
    if name == nil or not view.content then
        view.full = true
    elseif view.full or not view.uses[name] then
        return
    else
        view.marks[name] = true
    end
    if not view.queued then
        view.queued = true
        dirtyCount = dirtyCount + 1
        dirty[dirtyCount] = view
    end
    if not waiting then
        waiting = true
        Core.Next(PASS, pass)
    end
end

local function paintAll(view)
    local unit, uses = view.sample or view.token, view.uses
    for i = 1, #order do
        local def = order[i]
        if uses[def.name] and def.paint then
            local ok, err = pcall(def.paint, view, unit)
            if not ok then complain(def.name, err) end
        end
    end
end

local function onUnitEvent(event, token, ...)
    local tok, listening = tokens[token], byEvent[event]
    if not tok or not listening then return end
    local views = tok.views
    for i = 1, #views do
        local view = views[i]
        if view.shown and view.content and not view.sample then
            local uses = view.uses
            for p = 1, #listening do
                local def = listening[p]
                if uses[def.name] then
                    local how = def.events[event]
                    if how == true then
                        View.Mark(view, def.name)
                    elseif type(how) == "function" then
                        local ok, err = pcall(how, view, event, ...)
                        if not ok then complain(def.name, err) end
                    end
                end
            end
        end
    end
end

local function onOwner(event, owner)
    local token = (event == "UNIT_PET" and petOf or targetOf)[owner]
    if token then View.Recheck(token) end
end

local function sync(token)
    local tok = tokens[token]
    if not tok then return end
    wipe(scratch)
    local views, shown = tok.views, false
    for i = 1, #views do
        local view = views[i]
        if view.shown and not view.sample then
            shown = true
            if view.content then
                local uses = view.uses
                for p = 1, #eventParts do
                    local def = eventParts[p]
                    if uses[def.name] then
                        for event in pairs(def.events) do scratch[event] = true end
                    end
                end
            end
        end
    end
    local events = tok.events
    for event in pairs(events) do
        if not scratch[event] then
            events[event] = nil
            Core.OffUnit(token, event, onUnitEvent)
        end
    end
    for event in pairs(scratch) do
        if not events[event] and Core.OnUnit(token, event, onUnitEvent) then events[event] = true end
    end
    if tok.owner and tok.watched ~= shown then
        tok.watched = shown
        if shown then
            Core.OnUnit(tok.owner, tok.ownerEvent, onOwner)
        else
            Core.OffUnit(tok.owner, tok.ownerEvent, onOwner)
        end
    end
end

local function tick(set)
    local views, list = set.views, set.parts

    for i = #views, 1, -1 do
        local view = views[i]
        local tok = view and tokens[view.token]
        if tok and tok.ownerEvent == "UNIT_TARGET" then recheck(view) end
    end
    for i = 1, #views do
        local view = views[i]
        local uses = view.uses
        for p = 1, #list do
            local name = list[p].name
            if uses[name] then View.Mark(view, name) end
        end
    end
end

local function clockFor(period)
    local set = clocks[period]
    if not set then
        set = { parts = {}, views = {}, has = {} }
        set.clock = Core.Clock("BayzUIUF.view.poll." .. tostring(period), period, function() tick(set) end)
        clocks[period] = set
    end
    return set
end

local function polls(view)
    for _, set in pairs(clocks) do
        local want = false
        if view.shown and view.token and view.content and not view.sample then
            local uses, list = view.uses, set.parts
            for i = 1, #list do
                if uses[list[i].name] then
                    want = true
                    break
                end
            end
        end
        local has = set.has
        if want and not has[view] then
            has[view] = true
            set.views[#set.views + 1] = view
            if not set.clock:Running() then set.clock:Start() end
        elseif has[view] and not want then
            has[view] = nil
            local views = set.views
            for i = 1, #views do
                if views[i] == view then
                    tremove(views, i)
                    break
                end
            end
            if not views[1] then set.clock:Stop() end
        end
    end
end

local function inUse(def, view)
    if not def.uses then return true end
    local ok, used = pcall(def.uses, view)
    if not ok then
        complain(def.name, used)
        return false
    end
    return used and true or false
end

local function later()
    if working or not live then return end
    working = true
    if Core.InCombat() then Core.AfterCombat(AHEAD, work) else Core.Next(AHEAD, work) end
end

local function attach(view, def)
    if def.kinds and not def.kinds[view.kind] then return false end
    local name = def.name
    view.parts[name] = {}
    if def.build then
        local ok, err = pcall(def.build, view, view.content)
        if not ok then complain(name, err) end
    end
    local used = inUse(def, view)
    view.uses[name] = used
    if def.layout then
        local ok, err = pcall(def.layout, view, used)
        if not ok then complain(name, err) end
    end
    if def.mend and Core.InCombat() then
        local names = mendNames[view]
        if not names then
            names = {}
            mendNames[view] = names
            mendQueue[#mendQueue + 1] = view
        end
        names[name] = true
        later()
    end
    return true
end

function View.Frame(parent, kind, template)
    local frame = CreateFrame(kind or "Frame", nil, parent, template)
    frame:EnableMouse(false)
    return frame
end

local function content(view)
    local frame = View.Frame(view.button)
    frame:SetAllPoints(view.button)
    view.content = frame
    for i = 1, #order do attach(view, order[i]) end
    if view.token then sync(view.token) end
    polls(view)
end

local function due(view)
    if view.content then return false end
    if view.sample or (view.token and view.shown) then return true end
    return view.token ~= nil and not view.group and not Core.InCombat()
end

local function owed(view)
    if view.content then return false end
    if view.group then return ahead end
    return view.token ~= nil
end

local function mend(view)
    local names = mendNames[view]
    mendNames[view] = nil
    for i = 1, #order do
        local def = order[i]
        if names[def.name] and def.mend then
            local ok, err = pcall(def.mend, view)
            if not ok then complain(def.name, err) end
            View.Mark(view, def.name)
        end
    end
end

work = function()
    working = false
    if Core.InCombat() then
        later()
        return
    end
    local left = PER_FRAME
    while left > 0 and mendQueue[1] do
        mend(tremove(mendQueue, 1))
        left = left - 1
    end
    local more = false
    for i = 1, #all do
        local view = all[i]
        if owed(view) then
            if left == 0 then
                more = true
                break
            end
            content(view)
            left = left - 1
        end
    end
    if more or mendQueue[1] then later() end
end

local function draw(view)
    if not live then
        View.Mark(view)
        return
    end
    if not view.content then content(view) end
    view.full = false
    wipe(view.marks)
    paintAll(view)
end

pass = function()
    waiting = false
    if not live then
        live = true
        local more = false
        for i = 1, #all do
            local view = all[i]
            if due(view) then content(view) elseif owed(view) then more = true end
        end
        if more then later() end
    end
    local list, count = dirty, dirtyCount
    dirty, spare, dirtyCount = spare, list, 0
    local clock = rawget(_G, "debugprofilestop")
    local start = type(clock) == "function" and clock() or nil
    for i = 1, count do
        if start and i > 1 and clock() - start >= PASS_MS then
            -- a raid full of changes: the views left over keep their marks and are drawn in the next frame
            for k = i, count do
                dirtyCount = dirtyCount + 1
                dirty[dirtyCount] = list[k]
                list[k] = nil
            end
            if not waiting then
                waiting = true
                Core.Next(PASS, pass)
            end
            break
        end
        local view = list[i]
        list[i] = nil
        view.queued = false
        if view.shown and (view.sample or view.token) then
            if view.full or not view.content then
                draw(view)
            else
                local marks, uses, unit = view.marks, view.uses, view.sample or view.token
                for p = 1, #order do
                    local def = order[p]
                    local name = def.name
                    if marks[name] then
                        marks[name] = nil
                        if uses[name] and def.paint then
                            local ok, err = pcall(def.paint, view, unit)
                            if not ok then complain(name, err) end
                        end
                    end
                end
            end
        else
            view.full = false
            wipe(view.marks)
        end
    end
end

local function who(token)
    if not token then return false end
    local Game = ns.Game
    if not Game then return nil end
    local guid = Game.GUID(token)
    if guid ~= nil then return guid end
    if Game.Exists(token) == false then return false end
    return nil
end

local function fresh(view)
    view.gen = view.gen + 1
    view.full = false
    wipe(view.marks)
    if not view.content then return end
    local own = view.parts
    for i = 1, #order do
        local def = order[i]
        if def.drop and own[def.name] then
            local ok, err = pcall(def.drop, view)
            if not ok then complain(def.name, err) end
        end
    end
end

local function occupant(view, now)
    view.guid = now
    if view.sample then return end
    fresh(view)
    if due(view) then
        if live then content(view) end
    elseif owed(view) then
        later()
    end
    if now ~= false and view.shown then draw(view) end
end

recheck = function(view)
    local now = who(view.token)
    if view.sample then
        view.guid = now
        return false
    end
    if now ~= nil and now == view.guid then return false end
    occupant(view, now)
    return true
end

local function ownerOf(token)
    if token == "pet" then return "player", "UNIT_PET" end
    local index = token:match("^partypet(%d+)$")
    if index then return "party" .. index, "UNIT_PET" end
    index = token:match("^raidpet(%d+)$")
    if index then return "raid" .. index, "UNIT_PET" end
    local owner = token:match("^(.+)target$")
    if owner then return owner, "UNIT_TARGET" end
    return nil
end

local function entry(token)
    local tok = tokens[token]
    if not tok then
        tok = { views = {}, events = {}, watched = false }
        local owner, event = ownerOf(token)
        if owner then
            tok.owner, tok.ownerEvent = owner, event
            if event == "UNIT_PET" then petOf[owner] = token else targetOf[owner] = token end
        end
        tokens[token] = tok
    end
    return tok
end

function View.Recheck(token)
    local tok = tokens[token]
    if not tok then return end
    local views = tok.views
    for i = 1, #views do recheck(views[i]) end
end

function View.Later(view, seconds, name, fn)
    if type(view) ~= "table" or type(fn) ~= "function" then return false end
    local gen = view.gen
    local key = "BayzUIUF.view." .. tostring(view.key) .. "." .. tostring(name)
    local function run()
        if view.gen == gen then fn(view) end
    end
    if type(seconds) == "number" and seconds > 0 then return Core.After(seconds, key, run) end
    return Core.Next(key, run)
end

function View.Adopt(button, def)
    local view = records[button]
    if view then return view end
    if type(button) ~= "table" or type(def) ~= "table" or type(def.key) ~= "string" or byKey[def.key] then
        Core.Error("BayzUI - Unit Frames: View.Adopt needs a frame and a key of its own")
        return nil
    end
    view = {
        key = def.key, kind = def.kind, root = def.root, group = def.group, slot = def.slot, sub = def.sub,
        pet = def.pet and true or false, button = button,
        gen = 0, shown = false, hover = false, parts = {},
        guid = false, uses = {}, marks = {}, full = false, queued = false,
    }
    records[button] = view
    byKey[view.key] = view
    all[#all + 1] = view
    local name = view.group or "single"
    local list = groups[name]
    if not list then
        list = {}
        groups[name] = list
    end
    list[#list + 1] = view
    if ahead and view.group then later() end
    return view
end

function View.Bind(button, token)
    local view = records[button]
    if not view then return false end
    if type(token) ~= "string" or token == "" then token = nil end
    local old = view.token
    if token == old then return recheck(view) end
    if old then
        local views = tokens[old].views
        for i = 1, #views do
            if views[i] == view then
                tremove(views, i)
                break
            end
        end
    end
    view.token = token
    if token then
        local views = entry(token).views
        views[#views + 1] = view
        if view.group and not ahead then
            ahead = true
            later()
        end
    end
    occupant(view, who(token))
    if old then sync(old) end
    if token then sync(token) end
    polls(view)
    return true
end

function View.Visible(button, shown)
    local view = records[button]
    if not view then return end
    shown = shown and true or false
    if view.shown == shown then return end
    view.shown = shown
    if shown then

        if view.sample or not (view.token and recheck(view)) then
            if view.sample or view.token then draw(view) end
        end
    else
        view.full = false
        wipe(view.marks)
        if view.content then
            local own = view.parts
            for i = 1, #order do
                local def = order[i]
                if def.hide and own[def.name] then
                    local ok, err = pcall(def.hide, view)
                    if not ok then complain(def.name, err) end
                end
            end
        end
    end
    if view.token then sync(view.token) end
    polls(view)
end

function View.Hover(button, on)
    local view = records[button]
    if not view then return end
    on = on and true or false
    view.hover = on
    View.Mark(view, "hover")
    local tooltip = rawget(_G, "GameTooltip")
    if not tooltip then return end
    if not on then

        local ok, ours = pcall(tooltip.IsOwned, tooltip, button)
        if not ok or ours then tooltip:Hide() end
        return
    end
    local token, Game = view.token, ns.Game
    if not token or view.sample or not Game or Game.Exists(token) == false then return end
    local anchor = rawget(_G, "GameTooltip_SetDefaultAnchor")
    if type(anchor) == "function" then
        anchor(tooltip, button)
    else
        tooltip:SetOwner(button, "ANCHOR_BOTTOMRIGHT")
    end

    if Game.Same("mouseover", token) == true then token = "mouseover" end
    tooltip:SetUnit(token)
    local again, uses = false, view.uses
    for i = 1, #order do
        local def = order[i]
        if def.tip and uses[def.name] then
            local ok, changed = pcall(def.tip, view, tooltip)
            if not ok then
                complain(def.name, changed)
            elseif changed then
                again = true
            end
        end
    end
    if again then tooltip:Show() end
end

function View.Of(button) return records[button] end

function View.ByKey(key) return byKey[key] end

function View.Each(fn, group)
    local list = all
    if group ~= nil then list = groups[group] end
    if not list or type(fn) ~= "function" then return end
    for i = 1, #list do fn(list[i]) end
end

function View.MarkToken(token, name)
    local tok = tokens[token]
    if not tok then return end
    local views = tok.views
    for i = 1, #views do View.Mark(views[i], name) end
end

function View.MarkGroup(group, name)
    local list = groups[group]
    if not list then return end
    for i = 1, #list do View.Mark(list[i], name) end
end

function View.MarkAll(name)
    for i = 1, #all do View.Mark(all[i], name) end
end

function View.Part(name, def)
    if type(name) ~= "string" or name == "" or type(def) ~= "table" then
        Core.Error("BayzUI - Unit Frames: View.Part needs a name and a table")
        return nil
    end
    if parts[name] then
        Core.Error("BayzUI - Unit Frames: the part " .. name .. " is there already")
        return nil
    end
    def.name = name
    if type(def.order) ~= "number" then def.order = 100 end
    parts[name] = def
    local at = #order + 1
    for i = 1, #order do
        if order[i].order > def.order then
            at = i
            break
        end
    end
    tinsert(order, at, def)
    if type(def.events) == "table" then
        eventParts[#eventParts + 1] = def
        for event in pairs(def.events) do
            local list = byEvent[event]
            if not list then
                list = {}
                byEvent[event] = list
            end
            list[#list + 1] = def
        end
    else
        def.events = nil
    end
    if type(def.poll) == "number" and def.poll > 0 then
        local list = clockFor(def.poll).parts
        list[#list + 1] = def
    else
        def.poll = nil
    end

    for i = 1, #all do
        local view = all[i]
        if view.content and attach(view, def) then
            if view.token then sync(view.token) end
            polls(view)
            View.Mark(view, name)
        end
    end
    return def
end

local function reconsider(view, def)
    local name = def.name
    if not view.parts[name] then return end
    local used = inUse(def, view)
    view.uses[name] = used
    if def.layout then
        local ok, err = pcall(def.layout, view, used)
        if not ok then complain(name, err) end
    end
    if used then View.Mark(view, name) end
end

function View.Reconsider(name)
    local def = nil
    if name ~= nil then
        def = parts[name]
        if not def then return end
    end
    for i = 1, #all do
        local view = all[i]
        if view.content then
            if def then
                reconsider(view, def)
            else
                for p = 1, #order do reconsider(view, order[p]) end
            end
            if view.token then sync(view.token) end
            polls(view)
        end
    end
end

function View.Preview(view, sample)
    if type(view) ~= "table" or records[view.button] ~= view then return end
    if sample ~= nil and type(sample) ~= "table" then return end
    if view.sample ~= sample then
        view.sample = sample
        if not sample then view.guid = who(view.token) end
        fresh(view)
    end
    if sample or (view.token and view.guid ~= false) then
        if live and not view.content then content(view) end
        if view.shown then draw(view) end
    end
    if view.token then sync(view.token) end
    polls(view)
end

local function onWorld() View.MarkAll() end

local function onTarget()
    View.Recheck("target")
    View.Recheck("targettarget")
end

local function onFocus() View.Recheck("focus") end

local function onRoster()
    for name, list in pairs(groups) do
        if name ~= "single" then
            for i = 1, #list do
                local view = list[i]
                if view.shown and view.token and not view.sample then recheck(view) end
            end
        end
    end
end

function View.Start()
    if started then return end
    started = true
    Core.On("PLAYER_ENTERING_WORLD", onWorld)
    Core.On("PLAYER_TARGET_CHANGED", onTarget)
    Core.On("PLAYER_FOCUS_CHANGED", onFocus)
    Core.On("GROUP_ROSTER_UPDATE", onRoster)
    if not waiting then
        waiting = true
        Core.Next(PASS, pass)
    end
end

Core.Module("View", View)
