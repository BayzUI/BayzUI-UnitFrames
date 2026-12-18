local ADDON, ns = ...

local type, pairs, next, pcall, rawget, setmetatable = type, pairs, next, pcall, rawget, setmetatable
local max = math.max
local GetTime = GetTime

local Core, Game, GameCast, View, Text = ns.Core, ns.Game, ns.GameCast, ns.View, ns.Text
local PALETTE = Core.PALETTE

local Cast = Core.Module("Cast", {})

local HEIGHT, PLATE_HEIGHT = 16, 9
local LIFT = 4
local THIN = 14
local TEXT_STEP = 0.05
local HOLD, HOLD_END = 0.6, 0.65
local LATE = 0.3
local BLIND_STEP = 0.25
local SOUND_GAP = 1.5
local EDGE = 2
local DIM = 0.35
local SHIELD = "Interface\\CastingBar\\UI-CastingBar-Small-Shield"
local BACKDROP = { bgFile = Core.BAR, edgeFile = Core.BAR, tile = false, tileSize = 0, edgeSize = 1,
    insets = { left = 0, right = 0, top = 0, bottom = 0 } }
local Look = ns.BarArt
local COLORS = { cast = PALETTE.castbar, channel = PALETTE.castChannel, locked = PALETTE.castLocked }
local READY, BUSY = PALETTE.kickReady, PALETTE.kickCooldown
local OPTION = { player = "playerCastbar", target = "targetCastbar", focus = "focusCastbar" }
local CLOCK, RETINT = "BayzUIUF.cast.clock", "BayzUIUF.cast.retint"

local shown = {}
local timed = {}
local warned, warnings = {}, 0
local made = 0
local hide, read

local BEAR = { [5] = true, [8] = true }
local FRONT, BACK = { [1] = true, [2] = true }, { [3] = true }
local KICKS = {
    WARRIOR = {
        { id = 6554, stance = BACK }, { id = 6552, stance = BACK },
        { id = 1672, stance = FRONT, shield = true }, { id = 1671, stance = FRONT, shield = true },
        { id = 72, stance = FRONT, shield = true },
    },
    ROGUE = { { id = 1769 }, { id = 1768 }, { id = 1767 }, { id = 1766 } },
    MAGE = { { id = 2139 } },
    SHAMAN = { { id = 10414 }, { id = 10413 }, { id = 10412 }, { id = 8046 }, { id = 8045 }, { id = 8044 },
        { id = 8042 } },
    PRIEST = { { id = 15487 } },
    WARLOCK = { { id = 19647, pet = true }, { id = 19244, pet = true } },
    DRUID = { { id = 16979, forms = BEAR },
        { id = 8983, forms = BEAR }, { id = 6798, forms = BEAR }, { id = 5211, forms = BEAR } },
    PALADIN = { { id = 10308 }, { id = 5589 }, { id = 5588 }, { id = 853 } },
}

local mine = { stale = true, id = nil, known = false }

local function usable(entry)
    if entry.stance and not entry.stance[Game.FormIndex() or 0] then return false end
    if entry.forms and not entry.forms[Game.FormID() or 0] then return false end
    if entry.shield and Game.HasShield() ~= true then return false end
    return true
end

local function myKick()
    if mine.stale then
        local class = Game.MyClass()
        if not class then return nil, false end
        mine.stale, mine.id, mine.known = false, nil, false
        local list = KICKS[class]
        if list then
            for i = 1, #list do
                local entry = list[i]
                if Game.SpellKnown(entry.id, entry.pet) then
                    mine.known = true
                    if usable(entry) then
                        mine.id = entry.id
                        break
                    end
                end
            end
        end
    end
    return mine.id, mine.known
end

local marks = {}

local function paintMark(mark, color)
    local r, g, b = color[1], color[2], color[3]
    local strong, faint = mark.strong, mark.faint
    for i = 1, #strong do strong[i]:SetVertexColor(r, g, b, 1) end
    for i = 1, #faint do faint[i]:SetVertexColor(r, g, b, DIM) end
    mark.label:SetTextColor(r, g, b)
end

local retint

local function tint(count)
    local id, known = myKick()
    local state, left
    if id then
        state, left = GameCast.KickState(id)
        if state == nil then
            if GameCast.KickTint(id, READY, BUSY, marks, count) then return end
            state = "ready"
        end
    elseif known then
        state = "cooldown"
    end
    local color = state == "cooldown" and BUSY or READY
    for i = 1, count do paintMark(marks[i], color) end

    if state == "cooldown" and left and left > 0 and not Core.Waiting(RETINT) then
        Core.After(left + 0.05, RETINT, retint)
    end
end

retint = function()
    local count = 0
    for cast in pairs(warned) do
        count = count + 1
        marks[count] = cast.kick
    end
    if count > 0 then tint(count) end
    for i = count, 1, -1 do marks[i] = nil end
end

local function kickChanged()
    mine.stale = true
    retint()
end

local lastSound = -100
local function sound()
    local now = GetTime()
    if now - lastSound < SOUND_GAP then return end
    lastSound = now
    local play, kit = rawget(_G, "PlaySound"), rawget(_G, "SOUNDKIT")
    if type(play) ~= "function" then return end
    pcall(play, type(kit) == "table" and kit.ALARM_CLOCK_WARNING_3 or 12889, "Master")
end

local function calm(cast)
    if not cast.warned then return end
    cast.warned = false
    warned[cast] = nil
    warnings = warnings - 1
    if warnings == 0 then
        Core.Off("SPELL_UPDATE_COOLDOWN", retint)
        Core.Cancel(RETINT)
    end
    local kick = cast.kick
    kick.host:SetAlpha(0)
    kick.pulse:Stop()
end

local function wanted(cast, unit)
    if Core.Option("kickWarn") ~= true then return false end
    if Game.CanAttack(unit) ~= true then return false end

    if Game.InCombat(unit) == false then return false end
    if cast.plate and Core.Option("kickTargetOnly") == true then
        return Game.Same(unit, "target") == true or Game.Same(unit, "focus") == true
    end
    return true
end

local function warn(cast, unit, kind, locked, began)
    local kick = cast.kick
    if not kick then return end
    if locked == true or not wanted(cast, unit) then return calm(cast) end
    if locked == nil then

        if not GameCast.ShowIfOpen(kick.host, unit, kind) then return calm(cast) end
    else
        kick.host:SetAlpha(1)
    end
    if not cast.warned then
        cast.warned = true
        warned[cast] = true
        warnings = warnings + 1
        if warnings == 1 then Core.On("SPELL_UPDATE_COOLDOWN", retint) end
    end
    kick.label:SetText(Text.Get("kickLabel"))
    marks[1] = kick
    tint(1)
    marks[1] = nil
    if not kick.pulse:IsPlaying() then kick.pulse:Play() end

    if began and locked == false and Core.Option("kickSound") == true then sound() end
end

local function outlined(text, size)
    if type(Look) == "table" and type(Look.Font) == "function" and type(Look.Text) == "function" then
        Look.Text(text, "outline", size)
        return
    end
    local path = text:GetFont()
    if path then text:SetFont(path, size.height, "OUTLINE") end
    text:SetShadowOffset(0, 0)
end

local function ring(owner, bar, gap, list)
    local out = gap + EDGE
    local top = owner:CreateTexture(nil, "OVERLAY")
    top:SetTexture(Core.BAR)
    top:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", -out, gap)
    top:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", out, gap)
    top:SetHeight(EDGE)
    local bottom = owner:CreateTexture(nil, "OVERLAY")
    bottom:SetTexture(Core.BAR)
    bottom:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", -out, -gap)
    bottom:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", out, -gap)
    bottom:SetHeight(EDGE)
    local left = owner:CreateTexture(nil, "OVERLAY")
    left:SetTexture(Core.BAR)
    left:SetPoint("TOPRIGHT", bar, "TOPLEFT", -gap, gap)
    left:SetPoint("BOTTOMRIGHT", bar, "BOTTOMLEFT", -gap, -gap)
    left:SetWidth(EDGE)
    local right = owner:CreateTexture(nil, "OVERLAY")
    right:SetTexture(Core.BAR)
    right:SetPoint("TOPLEFT", bar, "TOPRIGHT", gap, gap)
    right:SetPoint("BOTTOMLEFT", bar, "BOTTOMRIGHT", gap, -gap)
    right:SetWidth(EDGE)
    list[1], list[2], list[3], list[4] = top, bottom, left, right
    return list
end

local function makeWarning(bar, height)
    local host = View.Frame(bar)
    host:SetAllPoints(bar)
    host:SetAlpha(0)
    local rings = View.Frame(host)
    rings:SetAllPoints(bar)
    local label = host:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    outlined(label, { height = height < THIN and 9 or 11 })
    label:SetPoint("LEFT", bar, "RIGHT", EDGE * 2 + 3, 0)
    label:SetText(Text.Get("kickLabel"))
    local pulse = rings:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.25)
    fade:SetDuration(0.35)
    return { host = host, pulse = pulse, label = label, dim = DIM,
        strong = ring(rings, bar, 0, {}), faint = ring(rings, bar, EDGE, {}) }
end

local clock, period
local textWait, blindWait = 0, 0

local function tick(elapsed)
    local now = GetTime()
    textWait = textWait - elapsed
    local write = textWait <= 0.001
    if write then textWait = TEXT_STEP end
    blindWait = blindWait - elapsed
    local look = blindWait <= 0.001
    if look then blindWait = BLIND_STEP end
    for cast in pairs(timed) do
        local finish = cast.finish
        if finish then
            if now >= finish then
                hide(cast)
            else
                cast.bar:SetValue(cast.kind == "channel" and finish - now or now - cast.start)
                if write and cast.time then cast.time:SetFormattedText("%.1f", finish - now) end
            end
        elseif look and cast.blind and not GameCast.Casting(cast.unit) then
            hide(cast)
        elseif write and cast.time then
            GameCast.WriteLeft(cast.time, cast.bar)
        end
    end
end

local function pace()
    local step
    for cast in pairs(timed) do
        local need = cast.finish and 0 or (cast.time and TEXT_STEP or BLIND_STEP)
        if not step or need < step then step = need end
    end
    if not step then
        if clock and clock:Running() then clock:Stop() end
        return
    end
    if not clock or period ~= step then
        period = step
        clock = Core.Clock(CLOCK, period, tick)
    end
    if not clock:Running() then
        textWait, blindWait = 0, BLIND_STEP
        clock:Start()
    end
end

hide = function(cast)
    if cast.on then
        cast.on = false
        shown[cast] = nil
        cast.frame:Hide()
    end
    if cast.filled then
        cast.filled = false
        GameCast.Stop(cast.bar)
    end
    cast.kind, cast.start, cast.finish, cast.blind = nil, nil, nil, false
    if cast.hold then
        cast.hold = nil
        Core.Cancel(cast.holdKey)
    end
    if cast.late then
        cast.late = false
        Core.Cancel(cast.lateKey)
    end
    calm(cast)
    if timed[cast] then
        timed[cast] = nil
        pace()
    end
end

read = function(cast, began)
    local unit = cast.unit
    if not unit or Game.Exists(unit) == false then return hide(cast) end
    local kind, locked, start, finish = GameCast.Draw(unit, cast, COLORS)
    if not kind then

        if not (cast.hold and GetTime() <= cast.hold) then hide(cast) end
        return
    end
    if cast.hold then
        cast.hold = nil
        Core.Cancel(cast.holdKey)
    end
    local bar, now = cast.bar, GetTime()
    GameCast.Stop(bar)
    cast.filled = true
    cast.kind, cast.start, cast.finish, cast.blind = kind, nil, nil, false
    local late = false
    if GameCast.Run(bar, unit, kind) then
        if cast.time then GameCast.WriteLeft(cast.time, bar) end
        late = finish ~= nil
        cast.blind = finish == nil
    elseif start and finish then
        if now >= finish then return hide(cast) end
        cast.start, cast.finish = start, finish
        bar:SetMinMaxValues(0, max(0.01, finish - start))
        bar:SetValue(kind == "channel" and finish - now or now - start)
        if cast.time then cast.time:SetFormattedText("%.1f", finish - now) end
    else
        return hide(cast)
    end
    if late then
        cast.late = true
        Core.After(max(0, finish - now) + LATE, cast.lateKey, cast.lateDone)
    elseif cast.late then
        cast.late = false
        Core.Cancel(cast.lateKey)
    end
    if not cast.on then
        cast.on = true
        shown[cast] = true
        cast.frame:Show()
    end
    warn(cast, unit, kind, locked, began)
    if cast.finish ~= nil or cast.time ~= nil or cast.blind then timed[cast] = true else timed[cast] = nil end
    pace()
end

local function stopped(cast, interrupted)
    if not cast.on then return end
    if not interrupted or GameCast.Casting(cast.unit) then return read(cast, false) end
    local bar = cast.bar
    GameCast.Stop(bar)
    cast.filled = true
    cast.kind, cast.start, cast.finish, cast.blind = nil, nil, nil, false
    bar:SetValue(1)
    local color = PALETTE.warning
    bar:SetStatusBarColor(color[1], color[2], color[3])
    cast.shield:SetAlpha(0)
    calm(cast)
    cast.text:SetText(Text.Get("interrupted"))
    if cast.time then cast.time:SetText("") end
    if cast.late then
        cast.late = false
        Core.Cancel(cast.lateKey)
    end
    if timed[cast] then
        timed[cast] = nil
        pace()
    end
    cast.hold = GetTime() + HOLD
    Core.After(HOLD_END, cast.holdKey, cast.holdDone)
end

local Bar = {}
Bar.__index = Bar

local function make(parent, height, warns)
    made = made + 1
    local bar = View.Frame(parent, "StatusBar", "BackdropTemplate")
    Look.Fill(bar)
    bar:SetHeight(height)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    bar:SetBackdrop(BACKDROP)
    local ground, edge = PALETTE.frameBg, PALETTE.frameEdge
    bar:SetBackdropColor(ground[1], ground[2], ground[3], ground[4])
    bar:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4])

    local square = View.Frame(bar, "Frame", "BackdropTemplate")
    square:SetSize(height, height)
    square:SetPoint("RIGHT", bar, "LEFT", -2, 0)
    square:SetBackdrop(BACKDROP)
    square:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4])
    local icon = square:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", square, "TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", square, "BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    local time
    if height < THIN then
        local _, size = text:GetFont()
        outlined(text, { height = max(8, (type(size) == "number" and size or 10) - 2) })
    else
        time = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        time:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
    end
    text:SetPoint("LEFT", bar, "LEFT", 4, 0)
    text:SetPoint("RIGHT", bar, "RIGHT", -36, 0)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)

    local shield = View.Frame(bar)
    shield:SetAllPoints(square)
    shield:SetFrameLevel(square:GetFrameLevel() + 1)
    shield:SetAlpha(0)
    local picture = shield:CreateTexture(nil, "OVERLAY")
    picture:SetTexture(SHIELD)
    picture:SetSize(height * 2, height * 2)
    picture:SetPoint("CENTER", square, "CENTER", 0, -1)
    bar:Hide()

    local cast = setmetatable({
        frame = bar, bar = bar, text = text, time = time, icon = icon, shield = shield, height = height,
        kick = warns and makeWarning(bar, height) or nil,
        plate = false, unit = nil, on = false, filled = false, warned = false, late = false, blind = false,
        holdKey = "BayzUIUF.cast.hold." .. made, lateKey = "BayzUIUF.cast.late." .. made,
    }, Bar)

    cast.holdDone = function()
        if cast.hold then
            cast.hold = nil
            read(cast, false)
        end
    end
    cast.lateDone = function()
        if cast.late then
            cast.late = false
            if cast.on then read(cast, false) end
        end
    end
    return cast
end

local byToken = {}
local plates = 0
local retargeting = false

local EVENTS = {
    UNIT_SPELLCAST_START = "start", UNIT_SPELLCAST_CHANNEL_START = "start",
    UNIT_SPELLCAST_STOP = "stop", UNIT_SPELLCAST_CHANNEL_STOP = "stop", UNIT_SPELLCAST_FAILED = "stop",
    UNIT_SPELLCAST_INTERRUPTED = "interrupted",
    UNIT_SPELLCAST_DELAYED = "change", UNIT_SPELLCAST_CHANNEL_UPDATE = "change",
    UNIT_SPELLCAST_INTERRUPTIBLE = "change", UNIT_SPELLCAST_NOT_INTERRUPTIBLE = "change",
}

local function onPlateEvent(event, token)
    local cast = byToken[token]
    if not cast then return end
    local what = EVENTS[event]
    if what == "start" then
        read(cast, true)
    elseif what == "change" then
        read(cast, false)
    else
        stopped(cast, what == "interrupted")
    end
end

local function onRetarget()
    for _, cast in pairs(byToken) do
        if cast.on and cast.plate then read(cast, false) end
    end
end

local function watchTargets()
    local want = plates > 0 and Core.Option("kickWarn") == true and Core.Option("kickTargetOnly") == true
    if want == retargeting then return end
    retargeting = want
    if want then
        Core.On("PLAYER_TARGET_CHANGED", onRetarget)
        Core.On("PLAYER_FOCUS_CHANGED", onRetarget)
    else
        Core.Off("PLAYER_TARGET_CHANGED", onRetarget)
        Core.Off("PLAYER_FOCUS_CHANGED", onRetarget)
    end
end

function Bar:SetUnit(token)
    if type(token) ~= "string" or token == "" then token = nil end
    local old = self.unit
    if old == token then
        if token then read(self, false) end
        return
    end
    if old then
        for event in pairs(EVENTS) do Core.OffUnit(old, event, onPlateEvent) end
        byToken[old] = nil
        plates = plates - 1
    end
    hide(self)
    self.unit = token
    if token then
        local other = byToken[token]
        if other then other:SetUnit(nil) end
        byToken[token] = self
        plates = plates + 1
        for event in pairs(EVENTS) do Core.OnUnit(token, event, onPlateEvent) end
    end
    watchTargets()
    if token then read(self, false) end
end

function Cast.New(parent, def)
    if type(def) ~= "table" then def = nil end
    local height = def and type(def.height) == "number" and def.height > 0 and def.height or PLATE_HEIGHT
    local cast = make(parent, height, true)
    cast.plate = not def or def.plate ~= false
    if def and type(def.width) == "number" and def.width > 0 then cast.frame:SetWidth(def.width) end
    return cast
end

local function uses(view)
    local option = OPTION[view.key]
    return option ~= nil and Core.Option(option) == true and Core.Enabled(view.key)
end

local function layout(view, used)
    local own = view.parts.cast
    local cast = own.cast
    if not used then
        if cast then hide(cast) end
        return
    end
    if cast then return end
    local content = view.content
    cast = make(content, HEIGHT, view.key ~= "player")
    cast.frame:SetPoint("BOTTOMLEFT", content, "TOPLEFT", HEIGHT + 2, LIFT)
    cast.frame:SetPoint("BOTTOMRIGHT", content, "TOPRIGHT", 0, LIFT)
    own.cast = cast
    if view.key == "player" then
        local Native = ns.Native
        if Native and Native.CastRoom then Native.CastRoom(HEIGHT) end
    end
end

local function paint(view, unit)
    local cast = view.parts.cast.cast
    if not cast then return end
    if type(unit) ~= "string" then
        cast.unit = nil
        return hide(cast)
    end
    cast.unit = unit
    read(cast, false)
end

local function gone(view)
    local cast = view.parts.cast.cast
    if cast then hide(cast) end
end

local function onStart(view)
    local cast = view.parts.cast.cast
    if not cast then return end
    cast.unit = view.token
    read(cast, true)
end

local function onStop(view)
    local cast = view.parts.cast.cast
    if cast then stopped(cast, false) end
end

local function onInterrupted(view)
    local cast = view.parts.cast.cast
    if cast then stopped(cast, true) end
end

View.Part("cast", {
    order = 140,
    kinds = { big = true, focus = true },
    events = {
        UNIT_SPELLCAST_START = onStart, UNIT_SPELLCAST_CHANNEL_START = onStart,
        UNIT_SPELLCAST_STOP = onStop, UNIT_SPELLCAST_CHANNEL_STOP = onStop, UNIT_SPELLCAST_FAILED = onStop,
        UNIT_SPELLCAST_INTERRUPTED = onInterrupted,
        UNIT_SPELLCAST_DELAYED = true, UNIT_SPELLCAST_CHANNEL_UPDATE = true,
        UNIT_SPELLCAST_INTERRUPTIBLE = true, UNIT_SPELLCAST_NOT_INTERRUPTIBLE = true,
    },
    uses = uses,
    layout = layout,
    paint = paint,
    drop = gone,
    hide = gone,
})

local watching = false

local function watchKick()
    local class = Game.MyClass()
    local want = Core.Option("kickWarn") == true and class ~= nil and KICKS[class] ~= nil
    if want == watching then return end
    watching = want
    mine.stale = true
    local on = want and Core.On or Core.Off
    on("SPELLS_CHANGED", kickChanged)
    if class == "WARRIOR" or class == "DRUID" then on("UPDATE_SHAPESHIFT_FORM", kickChanged) end
    if class == "WARRIOR" then on("PLAYER_EQUIPMENT_CHANGED", kickChanged) end
    if class == "WARLOCK" then
        if want then
            Core.OnUnit("player", "UNIT_PET", kickChanged)
        else
            Core.OffUnit("player", "UNIT_PET", kickChanged)
        end
    end
end

local function readAll()
    for cast in pairs(shown) do read(cast, false) end
end

Core.OnOption({ "playerCastbar", "targetCastbar", "focusCastbar", "enabled" }, function()
    View.Reconsider("cast")
end)

Core.OnOption({ "kickWarn", "kickTargetOnly" }, function()
    watchKick()
    watchTargets()
    readAll()
end)

Text.OnLanguage(function()
    local label = Text.Get("kickLabel")
    for cast in pairs(warned) do cast.kick.label:SetText(label) end
end)

function Cast.Start()
    watchKick()
end

function Cast.Summary()
    local id, known = myKick()
    local bars = 0
    for _ in pairs(shown) do bars = bars + 1 end
    return { kickSpell = id, kickKnown = known, liveWarnings = warnings, shown = bars,
        clock = clock ~= nil and clock:Running() == true }
end
