local ADDON, ns = ...

local type, pcall, rawget = type, pcall, rawget
local max = math.max

local Core, View, Game, GameAuras = ns.Core, ns.View, ns.Game, ns.GameAuras
local SIZES, BAR = Core.SIZES, Core.BAR

local Effects = Core.Module("Effects", {})

local KINDS = { big = true, small = true, focus = true, pet = true, party = true }
local LEVEL = { loss = 2, gain = 3, lights = 4 }
local SPARK = "Interface\\CastingBar\\UI-CastingBar-Spark"
local LOW = "Interface\\FullScreenTextures\\LowHealth"
local CALM, FIGHT = { 1, 0.97, 0.85, 0.7 }, { 1, 0.45, 0.30, 0.95 }
local GLOW, GLOW_SIZE = { 1.0, 0.16, 0.10 }, 5
local BAND, BAND_START, BAND_REACH, BAND_TILT = 18, 36, 12, -0.4
local SWEEP_WAIT, SWEEP_TIME = 4.9, 1.1
local LOSS, GAIN = { 0.85, 0.15, 0.15, 0.9 }, { 0.25, 0.9, 0.35, 0.9 }
local LOSS_DELAY = 0.4
local HIT, HEAL = { 1, 0.12, 0.08, 1 }, { 0.3, 1, 0.4, 0.7 }

local EASED, SNAP
do
    local enum = rawget(_G, "Enum")
    local kinds = type(enum) == "table" and enum.StatusBarInterpolation or nil
    if type(kinds) == "table" then EASED, SNAP = kinds.ExponentialEaseOut, kinds.Immediate end
end

local function gradient(texture, orientation, r, g, b, from, to)
    local color = rawget(_G, "CreateColor")
    if type(color) ~= "function" then return false end
    return (pcall(texture.SetGradient, texture, orientation, color(r, g, b, from), color(r, g, b, to)))
end

local function trailsOn() return Core.Option("hitFX") == true end

local function barSize(view)
    local Paint = ns.Paint
    if Paint and Paint.Box then
        local _, _, width, height = Paint.Box(view)
        if type(width) == "number" and type(height) == "number" then return width, height end
    end
    local width = Core.FrameSize(view.kind)
    return (width or 0) - 2, SIZES[view.kind].health or 0
end

local function buildLights(view, my, bar, fill, base)
    local _, height = barSize(view)
    local lights = View.Frame(view.content)
    lights:SetAllPoints(bar)
    lights:SetFrameLevel(base + LEVEL.lights)
    lights:Hide()

    local gloss = lights:CreateTexture(nil, "ARTWORK")
    gloss:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, 0)
    gloss:SetPoint("BOTTOMRIGHT", fill, "RIGHT", 0, 0)
    gloss:SetColorTexture(1, 1, 1, 1)
    if not gradient(gloss, "VERTICAL", 1, 1, 1, 0, 0.25) then
        gloss:Hide()
        gloss = nil
    end

    local low = lights:CreateTexture(nil, "ARTWORK", nil, 1)
    low:SetAllPoints(bar)
    low:SetTexture(LOW)
    low:SetBlendMode("ADD")
    low:SetVertexColor(0, 0, 0, 1)
    low:Hide()

    local spark = lights:CreateTexture(nil, "OVERLAY")
    spark:SetTexture(SPARK)
    spark:SetBlendMode("ADD")
    spark:SetPoint("CENTER", fill, "RIGHT", 0, 0)
    spark:SetSize(10, 2 * height)

    my.lights, my.gloss, my.low, my.spark = lights, gloss, low, spark
    my.lowOn = false
end

local function buildSweep(my, bar, base)
    local clip = View.Frame(my.lights)
    clip:SetAllPoints(bar)
    clip:SetFrameLevel(base + LEVEL.lights)
    clip:SetClipsChildren(true)
    local band = View.Frame(clip)
    band:SetFrameLevel(base + LEVEL.lights)
    band:SetWidth(BAND)
    band:SetPoint("TOPLEFT", clip, "TOPLEFT", -BAND_START, 0)
    band:SetPoint("BOTTOMLEFT", clip, "BOTTOMLEFT", -BAND_START, 0)
    local left = band:CreateTexture(nil, "OVERLAY")
    left:SetPoint("TOPLEFT", band, "TOPLEFT", 0, BAND_REACH)
    left:SetPoint("BOTTOMRIGHT", band, "BOTTOM", 0, -BAND_REACH)
    left:SetColorTexture(1, 1, 1, 1)
    left:SetBlendMode("ADD")
    local right = band:CreateTexture(nil, "OVERLAY")
    right:SetPoint("TOPLEFT", band, "TOP", 0, BAND_REACH)
    right:SetPoint("BOTTOMRIGHT", band, "BOTTOMRIGHT", 0, -BAND_REACH)
    right:SetColorTexture(1, 1, 1, 1)
    right:SetBlendMode("ADD")
    if not (gradient(left, "HORIZONTAL", 1, 1, 1, 0, 0.28) and gradient(right, "HORIZONTAL", 1, 1, 1, 0.28, 0)) then
        clip:Hide()
        return
    end
    local vector = rawget(_G, "CreateVector2D")
    if type(vector) == "function" then
        pcall(left.SetRotation, left, BAND_TILT, vector(1, 0.5))
        pcall(right.SetRotation, right, BAND_TILT, vector(0, 0.5))
    end
    local group = band:CreateAnimationGroup()
    group:SetLooping("REPEAT")
    local move = group:CreateAnimation("Translation")
    move:SetStartDelay(SWEEP_WAIT)
    move:SetDuration(SWEEP_TIME)
    move:SetSmoothing("IN_OUT")
    my.sweep = { group = group, move = move, on = false, width = 0 }
end

local function buildGlow(view, my, base)
    local content = view.content
    local glow = View.Frame(content)

    local Paint = ns.Paint
    local reach = GLOW_SIZE + ((Paint and Paint.REACH and Paint.REACH.edge) or 0)
    glow:SetPoint("TOPLEFT", content, "TOPLEFT", -reach, reach)
    glow:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", reach, -reach)
    glow:SetFrameLevel(max(0, base - 1))
    glow:Hide()
    local r, g, b = GLOW[1], GLOW[2], GLOW[3]
    local function strip(orientation, from, to)
        local texture = glow:CreateTexture(nil, "BACKGROUND")
        texture:SetColorTexture(1, 1, 1, 1)
        return texture, gradient(texture, orientation, r, g, b, from, to)
    end
    local top, a = strip("VERTICAL", 0.8, 0)
    top:SetPoint("TOPLEFT", glow, "TOPLEFT", 0, 0)
    top:SetPoint("BOTTOMRIGHT", glow, "TOPRIGHT", 0, -GLOW_SIZE)
    local bottom, c = strip("VERTICAL", 0, 0.8)
    bottom:SetPoint("BOTTOMLEFT", glow, "BOTTOMLEFT", 0, 0)
    bottom:SetPoint("TOPRIGHT", glow, "BOTTOMRIGHT", 0, GLOW_SIZE)
    local left, d = strip("HORIZONTAL", 0, 0.8)
    left:SetPoint("TOPLEFT", glow, "TOPLEFT", 0, -GLOW_SIZE)
    left:SetPoint("BOTTOMRIGHT", glow, "BOTTOMLEFT", GLOW_SIZE, GLOW_SIZE)
    local right, e = strip("HORIZONTAL", 0.8, 0)
    right:SetPoint("TOPRIGHT", glow, "TOPRIGHT", 0, -GLOW_SIZE)
    right:SetPoint("BOTTOMLEFT", glow, "BOTTOMRIGHT", -GLOW_SIZE, GLOW_SIZE)
    if not (a and c and d and e) then return end
    local group = glow:CreateAnimationGroup()
    group:SetLooping("BOUNCE")
    local pulse = group:CreateAnimation("Alpha")
    pulse:SetFromAlpha(0.35)
    pulse:SetToAlpha(0.9)
    pulse:SetDuration(0.6)
    pulse:SetSmoothing("IN_OUT")
    my.glow = { frame = glow, group = group, on = false }
end

local function trailBar(parent, bar, color, level)
    local trail = View.Frame(parent, "StatusBar")
    trail:SetStatusBarTexture(BAR)
    trail:SetStatusBarColor(color[1], color[2], color[3], color[4])
    trail:SetAllPoints(bar)
    trail:SetMinMaxValues(0, 1)
    trail:SetValue(0)
    trail:SetFrameLevel(level)
    return trail
end

local function buildTrails(view, my, bar, fill, base)
    local cut = View.Frame(view.content)
    cut:SetPoint("TOPLEFT", fill, "TOPRIGHT", 0, 0)
    cut:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
    cut:SetFrameLevel(base + LEVEL.loss)
    cut:SetClipsChildren(true)
    cut:Hide()
    my.trail = {
        cut = cut, on = false, pending = false,
        loss = trailBar(cut, bar, LOSS, base + LEVEL.loss),
        gain = trailBar(cut, bar, GAIN, base + LEVEL.gain),
    }
end

local function buildFlash(my, bar, base)
    local frame = View.Frame(my.lights)
    frame:SetAllPoints(bar)
    frame:SetFrameLevel(base + LEVEL.lights)
    frame:SetAlpha(0)
    local texture = frame:CreateTexture(nil, "OVERLAY")
    texture:SetAllPoints(frame)
    texture:SetColorTexture(1, 1, 1, 1)
    local blink = frame:CreateAnimationGroup()
    local up = blink:CreateAnimation("Alpha")
    up:SetFromAlpha(0)
    up:SetToAlpha(0.55)
    up:SetDuration(0.06)
    up:SetOrder(1)
    local down = blink:CreateAnimation("Alpha")
    down:SetFromAlpha(0.55)
    down:SetToAlpha(0)
    down:SetDuration(0.19)
    down:SetOrder(2)
    down:SetSmoothing("OUT")
    local shake = frame:CreateAnimationGroup()
    local steps = { { 2, 0.03 }, { -3, 0.05 }, { 1, 0.03 } }
    for i = 1, #steps do
        local move = shake:CreateAnimation("Translation")
        move:SetOffset(steps[i][1], 0)
        move:SetDuration(steps[i][2])
        move:SetOrder(i)
    end
    my.flash = { frame = frame, texture = texture, blink = blink, shake = shake }
end

local function construct(view, my)
    local health = view.parts.health
    local bar = health and health.bar
    if not bar or not view.content then return false end
    local fill = bar:GetStatusBarTexture()
    if not fill then return false end
    local base = view.content:GetFrameLevel()
    my.bar = bar
    buildLights(view, my, bar, fill, base)
    buildSweep(my, bar, base)
    buildGlow(view, my, base)
    buildTrails(view, my, bar, fill, base)
    buildFlash(my, bar, base)
    my.built = true
    return true
end

local function sweep(view, my, on)
    local s = my.sweep
    if not s then return end
    if on then
        local width = barSize(view)
        if width <= 0 then
            on = false
        elseif not s.on or s.width ~= width then
            s.group:Stop()
            s.move:SetOffset(width + BAND_START + BAND, 0)
            s.width, s.on = width, true
            s.group:Play()
        end
    end
    if not on and s.on then
        s.on = false
        s.group:Stop()
    end
end

local function glow(my, on)
    local g = my.glow
    if not g or g.on == on then return end
    g.on = on
    if on then
        g.frame:Show()
        g.group:Play()
    else
        g.group:Stop()
        g.frame:Hide()
    end
end

local function stop(view, my)
    if not my.built then return end
    sweep(view, my, false)
    glow(my, false)
    my.flash.blink:Stop()
    my.flash.shake:Stop()
    my.trail.pending = false
    my.alive, my.fight = nil, nil
end

local function paintState(view, my, unit, sample)
    local alive, fight = true, false
    if not sample then
        alive = Game.IsDead(unit) ~= true and Game.IsOffline(unit) ~= true
        local fighting = Game.InCombat(unit)
        if fighting == nil then fighting = Game.InCombat("player") end
        fight = fighting == true
    end
    if alive ~= my.alive or fight ~= my.fight then
        my.alive, my.fight = alive, fight
        local color = fight and FIGHT or CALM
        my.spark:SetVertexColor(color[1], color[2], color[3], color[4])
        my.spark:SetShown(alive)
        if my.gloss then my.gloss:SetAlpha(fight and 0.5 or 1) end
    end
    sweep(view, my, alive and not fight)
    glow(my, alive and fight and not sample)
    return alive
end

local function settleLoss(view)
    local my = view.parts.effects
    local trail = my and my.trail
    if not trail or not trail.pending then return end
    trail.pending = false
    if trail.on and view.shown and view.token and not view.sample then
        Game.FillHealth(trail.loss, view.token, EASED)
    end
end

local function paintHealth(view, my, unit, sample, alive)
    local trail = my.trail
    local on = not sample and trailsOn()
    if on ~= trail.on then
        trail.on, trail.pending = on, false
        trail.cut:SetShown(on)
        if on then my.fresh = true end
    end
    if on then
        Game.FillHealth(trail.gain, unit, SNAP)
        if my.fresh or not alive then
            trail.pending = false
            Game.FillHealth(trail.loss, unit, SNAP)
        elseif not trail.pending then
            trail.pending = true
            View.Later(view, LOSS_DELAY, "effects.loss", settleLoss)
        end
    end
    local low = not sample and alive and GameAuras.LowHealth(my.low, unit)
    if low ~= my.lowOn then
        my.lowOn = low
        my.low:SetShown(low)
    end
end

local function paint(view, unit)
    local my = view.parts.effects
    if not my.built or not my.used then return end
    local sample = type(unit) == "table"
    local alive = paintState(view, my, unit, sample)
    paintHealth(view, my, unit, sample, alive)
    if view.shown and not sample then my.fresh = false end
end

local function onBlow(view, _, action)
    local kind = GameAuras.Blow(action)
    local my = view.parts.effects
    if not kind or not my or not my.built or not my.used or not trailsOn() then return end
    if Game.IsDead(view.token) == true then return end
    local flash = my.flash
    local color = kind == "hit" and HIT or HEAL
    flash.texture:SetVertexColor(color[1], color[2], color[3], color[4])
    flash.blink:Stop()
    flash.blink:Play()
    if kind == "hit" then
        flash.shake:Stop()
        flash.shake:Play()
    end
end

local function uses() return Core.Option("healthFX") == true end

local function layout(view, used)
    local my = view.parts.effects
    used = used and true or false
    if used and not my.built then construct(view, my) end
    my.used, my.fresh = used, true
    if not my.built then return end
    if not used then
        stop(view, my)
        my.trail.on = false
        my.trail.cut:Hide()
        my.lowOn = false
        my.low:Hide()
    end
    my.lights:SetShown(used)
    local shine = my.bar.shine
    if shine then shine:SetShown(not used) end
end

local function forget(view)
    local my = view.parts.effects
    my.fresh = true
    if my.built then my.trail.pending = false end
end

local function hide(view)
    local my = view.parts.effects
    my.fresh = true
    stop(view, my)
end

View.Part("effects", {
    order = 15,
    kinds = KINDS,
    events = { UNIT_HEALTH = true, UNIT_MAXHEALTH = true, UNIT_FLAGS = true, UNIT_CONNECTION = true, UNIT_COMBAT = onBlow },
    uses = uses,
    layout = layout,
    paint = paint,
    drop = forget,
    hide = hide,
})

View.Part("effectsFollow", { order = 91, kinds = { small = true }, poll = 0.25, uses = uses, paint = paint })

function Effects.Eased(view)
    local my = type(view) == "table" and type(view.parts) == "table" and view.parts.effects or nil
    if not my or not my.built or not my.used or my.fresh or view.sample or not view.shown then return false end
    if not trailsOn() then return false end
    local unit = view.token
    if not unit or Game.IsDead(unit) == true or Game.IsOffline(unit) == true then return false end
    return true
end

function Effects.Facts(view)
    local my = type(view) == "table" and type(view.parts) == "table" and view.parts.effects or nil
    if not my or not my.built then return nil end
    return {
        used = my.used == true, fresh = my.fresh == true, alive = my.alive, fight = my.fight,
        sweep = my.sweep ~= nil and my.sweep.on, glow = my.glow ~= nil and my.glow.on,
        trails = my.trail.on, pending = my.trail.pending,
    }
end

local function onOption()
    View.Reconsider("effects")
    View.Reconsider("effectsFollow")
end
local function onFight() View.MarkAll("effects") end

function Effects.Start()
    Core.OnOption({ "healthFX", "hitFX" }, onOption)
    Core.On("PLAYER_REGEN_DISABLED", onFight)
    Core.On("PLAYER_REGEN_ENABLED", onFight)
end
