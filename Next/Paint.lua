local ADDON, ns = ...

local type, pcall, rawget = type, pcall, rawget
local floor, format, concat = math.floor, string.format, table.concat
local wipe = wipe

local Core, Text, View = ns.Core, ns.Text, ns.View
local Game, GameCombat, GameGroup = ns.Game, ns.GameCombat, ns.GameGroup
local PALETTE, SIZES, BAR = Core.PALETTE, Core.SIZES, Core.BAR
local Look = ns.BarArt

local Paint = Core.Module("Paint", {})

local FONT_BIG, FONT_SMALL = "GameFontHighlight", "GameFontHighlightSmall"
local SMALL_TEXT = { small = true, pet = true, raid = true, groupPet = true }
local MOBS = { target = true, focus = true, targettarget = true }
local EDGE_SIZE, EDGE_OUT = 2, 1
local EDGE = { bgFile = BAR, edgeFile = BAR, tile = false, tileSize = 0, edgeSize = EDGE_SIZE,
    insets = { left = 0, right = 0, top = 0, bottom = 0 } }
local LEVEL = { bars = 1, heals = 2, shield = 3, overlay = 5, ring = 6 }
local BADGE_W, BADGE_H, BADGE_DROP = 34, 14, 3
local PORTRAIT_BAND = 2
local CUTS = { big = 10, focus = 8 }

local FULL = { big = true, small = true, focus = true, pet = true, party = true, raid = true, groupPet = true }
local BARE = { raidPet = true }
Paint.LEVEL = LEVEL
Paint.REACH = { top = 9, portraitTop = 17, corner = 6, ring = 2, raidTop = 5, badge = BADGE_DROP, edge = EDGE_OUT }

local EASED, SNAP
do
    local enum = rawget(_G, "Enum")
    local kinds = type(enum) == "table" and enum.StatusBarInterpolation or nil
    if type(kinds) == "table" then EASED, SNAP = kinds.ExponentialEaseOut, kinds.Immediate end
end

local function gradient(texture, orientation, r, g, b, from, to)
    local color = rawget(_G, "CreateColor")
    if type(color) == "function" and texture.SetGradient then
        if pcall(texture.SetGradient, texture, orientation, color(r, g, b, from), color(r, g, b, to)) then return true end
    end
    if texture.SetGradientAlpha then
        return pcall(texture.SetGradientAlpha, texture, orientation, r, g, b, from, r, g, b, to) and true or false
    end
    return false
end
Paint.Gradient = gradient

local function outline(fontString)
    local bzLook = ns.BzLook or rawget(_G, "BayzUILook")
    if type(bzLook) == "table" and type(bzLook.Text) == "function" then
        bzLook.Text(fontString, "outline")
        return
    end
    if type(Look) == "table" and type(Look.Text) == "function" then
        Look.Text(fontString, "outline")
        return
    end
    local path, height = fontString:GetFont()
    if path then fontString:SetFont(path, height, "OUTLINE") end
    fontString:SetShadowOffset(0, 0)
end
Paint.Outline = outline

local atlases = {}
local function atlasKnown(name, without)
    local known = atlases[name]
    if known == nil then
        known = without
        local textures = rawget(_G, "C_Texture")
        if type(textures) == "table" and type(textures.GetAtlasInfo) == "function" then
            local ok, info = pcall(textures.GetAtlasInfo, name)
            known = ok and type(info) == "table"
        end
        atlases[name] = known
    end
    return known
end

local function newBar(parent)
    local bar = View.Frame(parent, "StatusBar")
    Look.Fill(bar)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(1)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(bar)
    bg:SetTexture(BAR)
    bg:SetVertexColor(PALETTE.barBg[1], PALETTE.barBg[2], PALETTE.barBg[3], PALETTE.barBg[4])
    bar.bg = bg
    return bar
end
Paint.Bar = newBar

local function box(kind, root)
    local size = SIZES[kind]
    local _, height = Core.FrameSize(kind)
    if size.compact then
        local power = Core.Option("raidPower") and size.power or 0
        return 1, -1, 1, height - 2 - (power > 0 and power + 1 or 0), power
    end
    local left, right, top = 1, -1, 1
    if size.portrait and Core.Option("portraits") then
        if Core.PORTRAIT_SIDE[root] == "RIGHT" then right = -height else left = height end
    end
    if (size.info or 0) > 0 then top = 1 + size.info + 2 end
    return left, right, top, size.health, size.power
end

function Paint.Box(view, root)
    local kind = view
    if type(view) == "table" then kind, root = view.kind, view.root end
    if not SIZES[kind] then return nil end
    local left, right, top, health, power = box(kind, root)
    local width = Core.FrameSize(kind)
    return left, top, width - left + right, health, power
end

local TEXT_OPTION = { big = "healthText", focus = "healthText", small = "smallText", pet = "smallText",
    party = "partyText", raid = "raidText" }

local function placeHealth(view)
    local own = view.parts.health
    local left, right, top, height = box(view.kind, view.root)
    if left == own.left and right == own.right and top == own.top and height == own.height then return end
    own.left, own.right, own.top, own.height = left, right, top, height
    local bar, content = own.bar, view.content
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", content, "TOPLEFT", left, -top)
    bar:SetPoint("TOPRIGHT", content, "TOPRIGHT", right, -top)
    bar:SetHeight(height)
end

local function buildHealth(view, content)
    local own, kind = view.parts.health, view.kind
    local level = content:GetFrameLevel()
    local back = View.Frame(content, "Frame", "BackdropTemplate")
    back:SetPoint("TOPLEFT", content, "TOPLEFT", -EDGE_OUT, EDGE_OUT)
    back:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", EDGE_OUT, -EDGE_OUT)
    back:SetFrameLevel(level)
    back:SetBackdrop(EDGE)
    back:SetBackdropColor(PALETTE.frameBg[1], PALETTE.frameBg[2], PALETTE.frameBg[3], PALETTE.frameBg[4])
    back:SetBackdropBorderColor(PALETTE.frameEdge[1], PALETTE.frameEdge[2], PALETTE.frameEdge[3], PALETTE.frameEdge[4])
    local bar = newBar(content)
    bar:SetFrameLevel(level + LEVEL.bars)
    local overlay = View.Frame(content)
    overlay:SetAllPoints(content)
    overlay:SetFrameLevel(level + LEVEL.overlay)
    own.back, own.bar, own.overlay = back, bar, overlay
    own.state = false
    if BARE[kind] then return end
    local inset = SIZES[kind].compact and -2 or -4
    local text = overlay:CreateFontString(nil, "OVERLAY", SMALL_TEXT[kind] and FONT_SMALL or FONT_BIG)
    text:SetJustifyH("RIGHT")
    text:SetPoint("RIGHT", bar, "RIGHT", inset, 0)
    outline(text)
    local status = overlay:CreateFontString(nil, "OVERLAY", FONT_SMALL)
    status:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3], PALETTE.textMuted[4])
    status:SetPoint("RIGHT", bar, "RIGHT", inset, 0)
    outline(status)
    status:Hide()
    own.text, own.status = text, status
end

local function unitColor(view, widget, method, unit, state)
    local known = type(unit) == "table" and PALETTE.accent or PALETTE.health
    local painted, r, g, b, color = false, nil, nil, nil, nil
    if state then
        color = PALETTE.dead
    else
        local player = Game.IsPlayer(unit)
        if player == nil and view.group and not view.pet then player = true end
        if player == true then
            if Core.Option("classColor") then painted, r, g, b = Game.ClassColor(widget, method, unit) end
            if not painted then color = known end
        elseif Game.IsTapped(unit) == true then
            color = PALETTE.tapped
        elseif view.kind == "pet" or view.pet then
            color = known
        else
            painted, r, g, b = Game.ReactionColor(widget, method, unit)
            if not painted then color = known end
        end
    end
    if color then
        r, g, b = color[1], color[2], color[3]
        widget[method](widget, r, g, b)
    end
    return r, g, b
end

local function tint(view, own, unit, state)
    local bar = own.bar
    local r, g, b = unitColor(view, bar, "SetStatusBarColor", unit, state)
    if type(r) == "number" and type(g) == "number" and type(b) == "number" then
        if r ~= own.r or g ~= own.g or b ~= own.b then
            own.r, own.g, own.b = r, g, b
            bar.bg:SetVertexColor(r * 0.26, g * 0.26, b * 0.26, 1)
        end
    else

        own.r, own.g, own.b = nil, nil, nil
        if not Game.ClassColor(bar.bg, "SetVertexColor", unit, 0.26) then
            bar.bg:SetVertexColor(PALETTE.barBg[1], PALETTE.barBg[2], PALETTE.barBg[3], PALETTE.barBg[4])
        end
    end

    local portrait = view.parts.portrait
    if portrait and portrait.band then unitColor(view, portrait.band, "SetVertexColor", unit, state) end
end

local function drawHealth(view, own, unit, light)
    local Effects, interpolation = ns.Effects, nil
    if Effects and Effects.Eased and EASED then interpolation = Effects.Eased(view) and EASED or SNAP end
    Game.FillHealth(own.bar, unit, interpolation)
    local state = false
    if Game.IsOffline(unit) == true then
        state = "offline"
    elseif Game.IsGhost(unit) == true then
        state = "ghost"
    elseif Game.IsDead(unit) == true then
        state = "dead"
    end
    local changed = state ~= own.state
    local text = own.text
    if changed then
        own.state = state
        if not text then

        elseif state then
            text:Hide()
            own.status:SetText(Text.Get(state))
            own.status:Show()
        else
            own.status:Hide()
            text:Show()
        end
    end
    if changed or not light then tint(view, own, unit, state) end
    if text and not state then
        local option = TEXT_OPTION[view.kind]
        Game.WriteHealth(own.text, unit, option and Core.Option(option) or "percent")
    end
end

local function paintHealth(view, unit)
    local own = view.parts.health
    local light = own.light
    own.wait, own.light, own.fresh = false, false, true
    drawHealth(view, own, unit, light)
end

local function onHealth(view)
    local own = view.parts.health
    if not own then return end
    if not own.wait then own.wait, own.light = true, true end
    View.Mark(view, "health")
end

local function onState(view)
    local own = view.parts.health
    if not own then return end
    own.wait, own.light = true, false
    View.Mark(view, "health")
end

local function forgetHealth(view)
    local own = view.parts.health
    own.wait, own.light = false, false
end

View.Part("health", {
    order = 10,
    events = { UNIT_HEALTH = onHealth, UNIT_MAXHEALTH = onHealth, UNIT_CONNECTION = onState, UNIT_FLAGS = onState,
        UNIT_FACTION = onState, UNIT_NAME_UPDATE = onState },
    build = buildHealth,
    layout = placeHealth,
    paint = paintHealth,
    drop = forgetHealth,
    hide = forgetHealth,
})

local HEAL_MINE = { 0.35, 1.0, 0.45, 0.55 }
local HEAL_OTHERS = { 0.35, 0.85, 1.0, 0.40 }
local SHIELD = { 0.85, 0.95, 1.0, 0.45 }
local SHIELD_LINE = { 0.80, 0.95, 1.0, 0.95 }

local function healBar(parent, color, level)
    local bar = View.Frame(parent, "StatusBar")
    bar:SetStatusBarTexture(BAR)
    bar:SetStatusBarColor(color[1], color[2], color[3], color[4])
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    bar:SetFrameLevel(level)
    return bar
end

local function after(bar, fill)
    bar:SetPoint("TOPLEFT", fill, "TOPRIGHT", 0, 0)
    bar:SetPoint("BOTTOMLEFT", fill, "BOTTOMRIGHT", 0, 0)
end

local function fitHeal(own, width)
    if type(width) ~= "number" or width <= 0 or width == own.width then return end
    own.width = width
    own.mine:SetWidth(width)
    own.others:SetWidth(width)
    own.shield:SetWidth(width)
end

local function buildHeal(view, content)
    local own, bar = view.parts.heal, view.parts.health.bar
    local level = content:GetFrameLevel()
    local clip = View.Frame(content)
    clip:SetAllPoints(bar)
    clip:SetFrameLevel(level + LEVEL.bars)
    clip:SetClipsChildren(true)
    local mine = healBar(clip, HEAL_MINE, level + LEVEL.heals)
    after(mine, bar:GetStatusBarTexture())
    local others = healBar(clip, HEAL_OTHERS, level + LEVEL.heals)
    after(others, mine:GetStatusBarTexture())
    local shield = healBar(clip, SHIELD, level + LEVEL.heals)
    after(shield, others:GetStatusBarTexture())
    local line = healBar(clip, SHIELD_LINE, level + LEVEL.shield)
    line:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    line:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, 0)
    line:SetHeight(2)
    own.clip, own.mine, own.others, own.shield, own.line = clip, mine, others, shield, line
    own.on = true

    bar:HookScript("OnSizeChanged", function(_, width) fitHeal(own, width) end)
end

local function placeHeal(view, used)
    local own = view.parts.heal
    if used ~= nil then own.used = used and true or false end
    local _, _, width = Paint.Box(view)
    fitHeal(own, width)
    if own.on ~= own.used then
        own.on = own.used
        own.clip:SetShown(own.used)
    end
end

local function paintHeal(view, unit)
    local own = view.parts.heal
    GameCombat.FillHeals(own.mine, own.others, unit)
    GameCombat.FillShield(own.shield, unit)
    GameCombat.FillShield(own.line, unit)
end

local function usesHeal() return Core.Option("healPrediction") == true end

View.Part("heal", {
    order = 12,
    kinds = FULL,
    events = { UNIT_HEAL_PREDICTION = true, UNIT_ABSORB_AMOUNT_CHANGED = true, UNIT_MAXHEALTH = true },
    uses = usesHeal,
    build = buildHeal,
    layout = placeHeal,
    paint = paintHeal,
})

local function usesPower(view)
    local size = SIZES[view.kind]
    return size.power > 0 and not size.compact
end

local function buildPower(view, content)
    local own, base = view.parts.power, view.parts.health
    local size = SIZES[view.kind]
    if size.power <= 0 then return end
    local bar = newBar(content)
    bar:SetFrameLevel(content:GetFrameLevel() + LEVEL.bars)
    bar:SetPoint("TOPLEFT", base.bar, "BOTTOMLEFT", 0, -1)
    bar:SetPoint("TOPRIGHT", base.bar, "BOTTOMRIGHT", 0, -1)
    bar:SetHeight(size.power)
    own.bar, own.on = bar, true
    if CUTS[view.kind] then own.cuts = Look.Segments(bar, CUTS[view.kind]) end
    if size.powerText then
        local text = base.overlay:CreateFontString(nil, "OVERLAY", FONT_SMALL)
        text:SetJustifyH("RIGHT")
        text:SetPoint("RIGHT", bar, "RIGHT", -3, 0)
        outline(text)
        own.text = text
    end
end

local function placePower(view)
    local own = view.parts.power
    if not (own and own.cuts) then return end
    local _, _, width, _, power = Paint.Box(view)
    own.cuts:Place(width, power)
end

local function paintPower(view, unit)
    local own = view.parts.power
    local bar = own.bar
    local r, g, b = Game.PowerColor(unit)
    if r ~= own.r or g ~= own.g or b ~= own.b then
        own.r, own.g, own.b = r, g, b
        bar:SetStatusBarColor(r, g, b)
        bar.bg:SetVertexColor(r * 0.26, g * 0.26, b * 0.26, 1)
    end
    Game.FillPower(bar, unit)
    if own.text then Game.WritePower(own.text, unit) end
end

View.Part("power", {
    order = 20,
    kinds = FULL,
    events = { UNIT_POWER_UPDATE = true, UNIT_POWER_FREQUENT = true, UNIT_MAXPOWER = true, UNIT_DISPLAYPOWER = true },
    uses = usesPower,
    build = buildPower,
    layout = placePower,
    paint = paintPower,
})

local function usesRaidPower() return Core.Option("raidPower") == true end

local function placeRaidPower(view, used)
    local own = view.parts.power
    if not (own and own.bar) then return end
    placeHealth(view)
    if own.on ~= used then
        own.on = used
        own.bar:SetShown(used)
    end
end

View.Part("raidPower", {
    order = 21,
    kinds = { raid = true },
    events = { UNIT_POWER_UPDATE = true, UNIT_POWER_FREQUENT = true, UNIT_MAXPOWER = true, UNIT_DISPLAYPOWER = true },
    uses = usesRaidPower,
    layout = placeRaidPower,
    paint = paintPower,
})

local RANK_FILE = Core.MEDIA .. "Classification"

local RANK_CELLS = { star = { 0, 32, 0, 32 }, diamond = { 32, 64, 0, 32 }, blank = { 0, 32, 32, 64 }, skull = { 32, 64, 32, 64 } }
local SKULL_ATLAS = "DungeonSkull"
local MARK_COLOR = { star = "rankGold", diamond = "rankSilver", skull = "rankRed" }
local RANK_LOOK = {
    elite     = { band = "rankGold", marks = { "star" } },
    rare      = { band = "rankSilver", marks = { "diamond" } },
    rareelite = { band = "rankSilver", inner = "rankGold", marks = { "diamond", "star" } },
    boss      = { band = "rankRed", marks = { "skull" } },
}
Paint.RANK_LOOK = RANK_LOOK
local RING_BAND, RING_INNER = 2, 1

local function cell(name, size, color)
    local cut = RANK_CELLS[name]
    local r, g, b = 255, 255, 255
    if color then r, g, b = floor(color[1] * 255 + 0.5), floor(color[2] * 255 + 0.5), floor(color[3] * 255 + 0.5) end
    return format("|T%s:%d:%d:0:0:64:64:%d:%d:%d:%d:%d:%d:%d|t", RANK_FILE, size, size, cut[1], cut[2], cut[3], cut[4], r, g, b)
end

local markups = { {}, {} }
function Paint.RankMarkup(rank, size, spacer)
    local look = rank and RANK_LOOK[rank]
    if not look then return nil end
    size = floor(type(size) == "number" and size or 11)
    if size < 1 then size = 1 elseif size > 64 then size = 64 end
    local bySize = markups[spacer and 2 or 1]
    local made = bySize[rank]
    if not made then
        made = {}
        bySize[rank] = made
    end
    local text = made[size]
    if text then return text end
    local parts = {}
    for i = 1, #look.marks do
        local mark = look.marks[i]
        if spacer then
            parts[i] = cell("blank", size, nil)
        elseif mark == "skull" and atlasKnown(SKULL_ATLAS, false) then
            parts[i] = format("|A:%s:%d:%d|a", SKULL_ATLAS, size, size)
        else
            parts[i] = cell(mark, size, PALETTE[MARK_COLOR[mark]])
        end
    end
    text = concat(parts)
    made[size] = text
    return text
end

local behind = {}
local function behindName(rank, size)
    local made = behind[rank]
    if not made then
        made = {}
        behind[rank] = made
    end
    local text = made[size]
    if not text then
        text = " " .. Paint.RankMarkup(rank, size)
        made[size] = text
    end
    return text
end

local function strips(host, anchor, size, sub)
    local top, bottom = host:CreateTexture(nil, "BORDER", nil, sub), host:CreateTexture(nil, "BORDER", nil, sub)
    local left, right = host:CreateTexture(nil, "BORDER", nil, sub), host:CreateTexture(nil, "BORDER", nil, sub)
    top:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", -size, 0)
    top:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", size, 0)
    top:SetHeight(size)
    bottom:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", -size, 0)
    bottom:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", size, 0)
    bottom:SetHeight(size)
    left:SetPoint("TOPRIGHT", anchor, "TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMLEFT", 0, 0)
    left:SetWidth(size)
    right:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMLEFT", anchor, "BOTTOMRIGHT", 0, 0)
    right:SetWidth(size)
    return { top, bottom, left, right }
end

local function placeRaidName(view)
    local own, marks = view.parts.info, view.parts.marks
    local toMark = marks ~= nil and marks.targetOn == true
    if own.toMark == toMark then return end
    own.toMark = toMark
    local name, bar = own.name, view.parts.health.bar
    name:ClearAllPoints()
    name:SetPoint("TOPLEFT", bar, "TOPLEFT", 14, -3)
    if toMark then
        name:SetPoint("RIGHT", marks.target, "LEFT", -1, 0)
    else
        name:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -3, -3)
    end
end

local function showBadge(own)
    local on = own.onBadge == true and own.written == true
    if on ~= own.badgeOn then
        own.badgeOn = on
        own.badge:SetShown(on)
    end
end

local function seatLevel(view, own, onBadge)
    if own.onBadge == onBadge then return end
    own.onBadge = onBadge
    local level, name, strip, badge = own.level, own.name, own.strip, own.badge
    level:ClearAllPoints()
    name:ClearAllPoints()
    if onBadge then
        local _, side = Core.FrameSize(view.kind)
        if Core.PORTRAIT_SIDE[view.root] == "RIGHT" then
            badge:SetPoint("BOTTOMLEFT", view.content, "BOTTOMRIGHT", -side + 3, -BADGE_DROP)
        else
            badge:SetPoint("BOTTOMRIGHT", view.content, "BOTTOMLEFT", side - 3, -BADGE_DROP)
        end
        level:SetJustifyH("CENTER")
        level:SetPoint("CENTER", badge.face, "CENTER", 0, 0)
        name:SetPoint("LEFT", strip, "LEFT", 4, 0)
    else
        level:SetJustifyH("LEFT")
        level:SetPoint("LEFT", strip, "LEFT", 4, 0)
        name:SetPoint("LEFT", level, "RIGHT", 3, 0)
    end
    name:SetPoint("RIGHT", strip, "RIGHT", -4, 0)
    showBadge(own)
end

local function placeInfo(view)
    local own = view.parts.info
    if SIZES[view.kind].compact then
        placeRaidName(view)
        return
    end
    local strip = own.strip
    if not strip then return end
    local left, right = box(view.kind, view.root)
    if left == own.left and right == own.right then return end
    own.left, own.right = left, right
    local content = view.content
    strip:ClearAllPoints()
    strip:SetPoint("TOPLEFT", content, "TOPLEFT", left, -1)
    strip:SetPoint("TOPRIGHT", content, "TOPRIGHT", right, -1)
    if own.badge then seatLevel(view, own, Core.Option("portraits") == true) end
end

local function buildInfo(view, content)
    local own, base = view.parts.info, view.parts.health
    local size, bar, overlay = SIZES[view.kind], base.bar, base.overlay
    local strip
    if (size.info or 0) > 0 then

        strip = base.back:CreateTexture(nil, "BORDER")
        strip:SetColorTexture(PALETTE.strip[1], PALETTE.strip[2], PALETTE.strip[3], PALETTE.strip[4])
        strip:SetHeight(size.info)
        local line = base.back:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(PALETTE.stripLine[1], PALETTE.stripLine[2], PALETTE.stripLine[3], PALETTE.stripLine[4])
        line:SetPoint("TOPLEFT", strip, "BOTTOMLEFT", 0, 0)
        line:SetPoint("TOPRIGHT", strip, "BOTTOMRIGHT", 0, 0)
        line:SetHeight(2)
        own.strip, own.line, own.hostile = strip, line, false
    end
    local level = overlay:CreateFontString(nil, "OVERLAY", FONT_SMALL)
    level:SetJustifyH("LEFT")
    outline(level)
    level:SetText("")
    local name = overlay:CreateFontString(nil, "OVERLAY", FONT_SMALL)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    outline(name)
    if size.compact then
        level:SetPoint("LEFT", bar, "LEFT", 0, 0)
    else
        level:SetPoint("LEFT", strip or bar, "LEFT", 4, 0)
        if size.level then
            name:SetPoint("LEFT", level, "RIGHT", 3, 0)
        else
            name:SetPoint("LEFT", bar, "LEFT", 4, 0)
        end
        if strip then
            name:SetPoint("RIGHT", strip, "RIGHT", -4, 0)
        else
            name:SetPoint("RIGHT", base.text, "LEFT", -4, 0)
        end
    end
    own.name, own.level, own.leveled = name, level, size.level and true or false
    if size.portrait and size.level and strip then

        local badge = Look.Badge(overlay, "purple")
        badge:SetSize(BADGE_W, BADGE_H)
        badge:SetShown(false)
        own.badge, own.onBadge, own.badgeOn = badge, false, false
    end

    local _, height = name:GetFont()
    own.markSize = floor((type(height) == "number" and height or 10) + 1.5)
    if MOBS[view.root] and not view.group then

        local ring = View.Frame(content)
        ring:SetAllPoints(content)
        ring:SetFrameLevel(content:GetFrameLevel() + LEVEL.ring)
        ring.band = strips(ring, content, RING_BAND, 1)
        ring.inner = strips(ring, content, RING_INNER, 2)
        ring:Hide()
        own.ring = ring
    end
end

local function accent(own, unit)
    if not own.line then return end
    local hostile = Game.CanAttack(unit) == true and (Game.Reaction(unit) or 4) <= 3
    if hostile == own.hostile then return end
    own.hostile = hostile
    local color = hostile and PALETTE.stripHostile or PALETTE.stripLine
    own.line:SetColorTexture(color[1], color[2], color[3], color[4])
end

local function onAccent(view)
    local own = view.parts.info
    if own and view.token then accent(own, view.token) end
end

local function privacySurface(view, unit)
    if view.pet or view.root == "pet" then return "pet" end
    if view.root == "player" then return "self" end
    if view.root == "party" then return "party" end
    if view.root == "raid" then return "raid" end
    local Privacy = ns.Privacy
    if Privacy and Privacy.SurfaceForUnit then return Privacy.SurfaceForUnit(unit) end
    return "target"
end

local function paintInfo(view, unit)
    local own = view.parts.info
    local rank = nil
    local ring = own.ring
    if ring then
        if Core.Option("classification") then rank = Game.Rank(unit) end
        if rank ~= own.rank then
            own.rank = rank
            local look = rank and RANK_LOOK[rank]
            if look then
                local band, inner = PALETTE[look.band], look.inner and PALETTE[look.inner]
                for i = 1, 4 do
                    ring.band[i]:SetColorTexture(band[1], band[2], band[3], 1)
                    if inner then ring.inner[i]:SetColorTexture(inner[1], inner[2], inner[3], 1) end
                    ring.inner[i]:SetShown(inner and true or false)
                end
                ring:Show()
            else
                ring:Hide()
            end
        end
    end
    local Privacy = ns.Privacy
    local maskedName, masked = nil, false
    if Privacy and Privacy.TransformPrimary then
        local surf = privacySurface(view, unit)
        if Privacy.Active(surf) then
            local isPet = (view.pet or view.root == "pet") and true or nil
            maskedName, masked = Privacy.TransformPrimary(unit, Game.Name(unit), surf, isPet)
        end
    end
    if masked then
        rank = nil
        own.name:SetText(maskedName or "")
    elseif rank and RANK_LOOK[rank] then
        Game.WriteName(own.name, unit, nil, behindName(rank, own.markSize))
    else
        rank = nil
        Game.WriteName(own.name, unit)
    end

    if own.leveled then
        own.written = Game.WriteLevel(own.level, unit, true, rank == nil)
        if own.badge then showBadge(own) end
    end
    accent(own, unit)
end

View.Part("info", {
    order = 30,
    kinds = FULL,
    events = { UNIT_NAME_UPDATE = true, UNIT_LEVEL = true, UNIT_CLASSIFICATION_CHANGED = true, UNIT_FACTION = onAccent,
        UNIT_FLAGS = onAccent },
    build = buildInfo,
    layout = placeInfo,
    paint = paintInfo,
})

local function usesPortrait() return Core.Option("portraits") == true end

local function buildPortrait(view)
    local own, back = view.parts.portrait, view.parts.health.back

    local band = back:CreateTexture(nil, "BORDER")
    band:SetTexture(BAR)
    band:SetVertexColor(PALETTE.health[1], PALETTE.health[2], PALETTE.health[3], 1)
    local ground = back:CreateTexture(nil, "BORDER", nil, 1)
    ground:SetColorTexture(PALETTE.frameEdge[1], PALETTE.frameEdge[2], PALETTE.frameEdge[3], 1)
    ground:SetPoint("TOPLEFT", band, "TOPLEFT", PORTRAIT_BAND, -PORTRAIT_BAND)
    ground:SetPoint("BOTTOMRIGHT", band, "BOTTOMRIGHT", -PORTRAIT_BAND, PORTRAIT_BAND)
    local picture = back:CreateTexture(nil, "ARTWORK")
    picture:SetTexCoord(0.1, 0.9, 0.1, 0.9)
    picture:SetPoint("TOPLEFT", ground, "TOPLEFT", 1, -1)
    picture:SetPoint("BOTTOMRIGHT", ground, "BOTTOMRIGHT", -1, 1)
    own.band, own.ground, own.picture, own.on = band, ground, picture, true
end

local function placePortrait(view, used)
    local own = view.parts.portrait
    local band, content = own.band, view.content
    if used then
        local _, side = Core.FrameSize(view.kind)
        local right = Core.PORTRAIT_SIDE[view.root] == "RIGHT"
        if own.side ~= side or own.right ~= right then
            own.side, own.right = side, right
            band:ClearAllPoints()
            if right then
                band:SetPoint("TOPRIGHT", content, "TOPRIGHT", -1, -1)
                band:SetPoint("BOTTOMLEFT", content, "BOTTOMRIGHT", -side + 1, 1)
            else
                band:SetPoint("TOPLEFT", content, "TOPLEFT", 1, -1)
                band:SetPoint("BOTTOMRIGHT", content, "BOTTOMLEFT", side - 1, 1)
            end
        end
    end
    if own.on ~= used then
        own.on = used
        own.picture:SetShown(used)
        own.ground:SetShown(used)
        band:SetShown(used)
    end
end

local function paintPortrait(view, unit) Game.Portrait(view.parts.portrait.picture, unit) end

View.Part("portrait", {
    order = 40,
    kinds = { big = true },
    events = { UNIT_PORTRAIT_UPDATE = true, UNIT_MODEL_CHANGED = true },
    uses = usesPortrait,
    build = buildPortrait,
    layout = placePortrait,
    paint = paintPortrait,
})

local RAID_MARKS = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
local LEADER = "Interface\\GroupFrame\\UI-Group-LeaderIcon"
local STATE = "Interface\\CharacterFrame\\UI-StateIcon"
local READY_FILE = {
    ready = "Interface\\RaidFrame\\ReadyCheck-Ready",
    notready = "Interface\\RaidFrame\\ReadyCheck-NotReady",
    waiting = "Interface\\RaidFrame\\ReadyCheck-Waiting",
}
local SUMMON_ATLAS = { pending = "Raid-Icon-SummonPending", accepted = "Raid-Icon-SummonAccepted",
    declined = "Raid-Icon-SummonDeclined" }
local RISING_FILE = "Interface\\RaidFrame\\Raid-Icon-Rez"
local READY_STAYS = 11

local ready = { active = false, decay = false, round = 0 }
local readyOf = {}

local function placeMarks(view)
    local own = view.parts.marks
    if own.compact then return end
    local portrait = view.parts.portrait
    local over = portrait ~= nil and Core.Option("portraits") == true
    if own.over == over then return end
    own.over = over
    local target = own.target
    target:ClearAllPoints()
    if over then
        target:SetPoint("BOTTOM", portrait.band, "TOP", 0, 2)
    else
        target:SetPoint("CENTER", view.content, "TOP", 0, 1)
    end
end

local function buildMarks(view, content)
    local own, base = view.parts.marks, view.parts.health
    local overlay, kind = base.overlay, view.kind
    local compact = SIZES[kind].compact and true or false
    local target = overlay:CreateTexture(nil, "OVERLAY")
    target:SetTexture(RAID_MARKS)
    target:SetSize(compact and 12 or 16, compact and 12 or 16)
    if compact then target:SetPoint("TOPRIGHT", base.bar, "TOPRIGHT", -2, -2) end
    target:Hide()
    local leader = overlay:CreateTexture(nil, "OVERLAY")
    leader:SetTexture(LEADER)
    leader:SetSize(compact and 9 or 12, compact and 9 or 12)
    leader:SetPoint("CENTER", content, "TOPLEFT", compact and 5 or 8, 0)
    leader:Hide()
    own.target, own.leader, own.compact = target, leader, compact
    own.targetOn, own.leaderOn = false, false

    if view.root == "player" and kind == "big" then
        local state = overlay:CreateTexture(nil, "OVERLAY")
        state:SetTexture(STATE)
        state:SetSize(16, 16)
        state:SetPoint("CENTER", content, "BOTTOMLEFT", 2, 2)
        state:Hide()
        own.state = state
    end
    if kind == "party" or kind == "raid" then
        local centre = overlay:CreateTexture(nil, "OVERLAY", nil, 7)
        centre:SetSize(compact and 15 or 18, compact and 15 or 18)
        centre:SetPoint("CENTER", base.bar, "CENTER", 0, 0)
        centre:Hide()
        own.centre = centre
    end
end

local function markTarget(view, own, unit)
    if not own or not own.target then return end
    local on = Game.RaidMark(own.target, unit) and true or false
    if on == own.targetOn then return end
    own.targetOn = on
    own.target:SetShown(on)
    if own.compact then placeRaidName(view) end
end

local function markLeader(own, unit)
    if not own or not own.leader then return end
    local leads = GameGroup.IsLeader(unit)
    if leads == nil or leads == own.leaderOn then return end
    own.leaderOn = leads
    own.leader:SetShown(leads)
end

local function markState(own, unit)
    local icon = own.state
    if not icon then return end
    local state = Game.StateIcon(icon, unit)
    if state == own.stateOn then return end
    own.stateOn = state
    icon:SetShown(state ~= nil)
end

local function readyAnswer(own, unit)
    local guid = Game.GUID(unit)
    if ready.active then
        local answer = GameGroup.ReadyStatus(unit)
        if answer ~= nil then
            if guid then
                readyOf[guid] = answer
            else
                own.ready, own.round = answer, ready.round
            end
            return answer
        end
    end
    if guid and readyOf[guid] ~= nil then return readyOf[guid] end
    if own.round == ready.round then return own.ready end
    return nil
end

local function markCentre(own, unit)
    local icon = own.centre
    if not icon then return end
    local what, keep = nil, false
    if type(unit) == "table" then
        what = GameGroup.ReadyStatus(unit) or nil
    elseif ready.active or ready.decay then
        what = readyAnswer(own, unit)
        if what == nil then
            keep = ready.active
        elseif what == "waiting" and not ready.active then
            what = "notready"
        end
    end
    if not (what and READY_FILE[what]) then
        what = nil
        local summon = GameGroup.Summon(unit)
        if summon and SUMMON_ATLAS[summon] and atlasKnown(SUMMON_ATLAS[summon], true) then
            what = summon
        else
            local rising = GameGroup.Resurrecting(unit)
            if rising == true then
                what = "rising"
            elseif not keep and ((summon == nil and Game.has.summon) or (rising == nil and Game.has.resurrection)) then

                local shown = own.centreOn
                keep = shown ~= nil and READY_FILE[shown] == nil
            end
        end
    end
    if what == nil and keep then return end
    if what == own.centreOn then return end
    own.centreOn = what
    if not what then
        icon:Hide()
        return
    end
    if SUMMON_ATLAS[what] then
        if not pcall(icon.SetAtlas, icon, SUMMON_ATLAS[what]) then
            own.centreOn = nil
            icon:Hide()
            return
        end
    else
        icon:SetTexture(READY_FILE[what] or RISING_FILE)
        icon:SetTexCoord(0, 1, 0, 1)
    end
    icon:Show()
end

local function paintMarks(view, unit)
    local own = view.parts.marks
    markTarget(view, own, unit)
    markLeader(own, unit)
    markState(own, unit)
    markCentre(own, unit)
end

local function dropMarks(view)
    local own = view.parts.marks
    if not own then return end
    if own.leaderOn then
        own.leaderOn = false
        if own.leader then own.leader:Hide() end
    end
    own.ready, own.round = nil, nil
    if own.centreOn then
        own.centreOn = nil
        if own.centre then own.centre:Hide() end
    end
end

View.Part("marks", { order = 50, kinds = FULL, build = buildMarks, layout = placeMarks, paint = paintMarks,
    drop = dropMarks })

local function lives(view) return view.shown and view.token ~= nil and not view.sample and view.parts.marks ~= nil end

local function oneTarget(view)
    if lives(view) then markTarget(view, view.parts.marks, view.token) end
end
local function oneLeader(view)
    if lives(view) then markLeader(view.parts.marks, view.token) end
end
local function oneState(view)
    if lives(view) then markState(view.parts.marks, view.token) end
end
local function oneCentre(view)
    if lives(view) then markCentre(view.parts.marks, view.token) end
end
local function allTargets() View.Each(oneTarget) end
local function allLeaders() View.Each(oneLeader) end
local function allStates() View.Each(oneState, "single") end
local function allCentres()
    View.Each(oneCentre, "party")
    View.Each(oneCentre, "raid")
end
local KEY = "BayzUIUF.paint."
local function onRaidTarget() Core.Next(KEY .. "target", allTargets) end
local function onLeader() Core.Next(KEY .. "leader", allLeaders) end
local function onMyState() Core.Next(KEY .. "state", allStates) end
local function onCentre() Core.Next(KEY .. "centre", allCentres) end

local function readyOver()
    ready.decay = false
    wipe(readyOf)
    onCentre()
end

local function onReadyCheck()
    Core.Cancel(KEY .. "ready")
    ready.active, ready.decay, ready.round = true, false, ready.round + 1
    wipe(readyOf)
    onCentre()
end

local function onReadyAnswer()
    if not ready.active then
        Core.Cancel(KEY .. "ready")
        ready.active, ready.decay = true, false
    end
    onCentre()
end

local function onReadyEnd()
    if not ready.active then return end
    ready.active, ready.decay = false, true
    Core.After(READY_STAYS, KEY .. "ready", readyOver)
    onCentre()
end

local ROLE_ATLAS = GameGroup.ROLE_ATLAS

local ROLE_FILE = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES"
local ROLE_CUT = {
    TANK = { 0, 19 / 64, 22 / 64, 41 / 64 },
    HEALER = { 20 / 64, 39 / 64, 1 / 64, 20 / 64 },
    DAMAGER = { 20 / 64, 39 / 64, 22 / 64, 41 / 64 },
}

function Paint.RoleIcon(texture, role)
    local atlas = type(role) == "string" and ROLE_ATLAS[role] or nil
    if not atlas then
        texture:Hide()
        return false
    end
    if not (atlasKnown(atlas, true) and pcall(texture.SetAtlas, texture, atlas)) then
        local cut = ROLE_CUT[role]
        texture:SetTexture(ROLE_FILE)
        texture:SetTexCoord(cut[1], cut[2], cut[3], cut[4])
    end
    texture:Show()
    return true
end

local function foundRole(unit)
    local Roles = ns.Roles
    if Roles and Roles.Of then return Roles.Of(unit) end
    return nil
end
local function lastGameRole(unit)
    local Roles = ns.Roles
    if Roles and Roles.Game then return Roles.Game(unit) end
    return nil
end
local function noteGameRole(unit, role)
    local Roles = ns.Roles
    if Roles and Roles.NoteGame then Roles.NoteGame(unit, role) end
end

function Paint.RoleOf(unit)
    if type(unit) ~= "string" or not Core.Option("roleIcons") then return nil end
    local role = GameGroup.Role(unit)
    if role == nil then role = lastGameRole(unit) else noteGameRole(unit, role) end
    if role and ROLE_ATLAS[role] then return role end
    return foundRole(unit)
end

local function usesRole() return Core.Option("roleIcons") == true end

local function buildRole(view, content)
    local own = view.parts.role
    local icon = view.parts.health.overlay:CreateTexture(nil, "OVERLAY")
    if SIZES[view.kind].compact then
        icon:SetSize(11, 11)
        icon:SetPoint("TOPLEFT", content, "TOPLEFT", 3, -3)
    else
        icon:SetSize(14, 14)
        icon:SetPoint("CENTER", content, "TOPLEFT", 22, 0)
    end
    icon:Hide()
    own.icon = icon
end

local function clearRole(own)
    if own.role then
        own.role = nil
        own.icon:Hide()
    end
    if own.theirs then
        own.theirs = false
        own.second:Hide()
    end
end

local function placeRole(view, used)
    if not used then clearRole(view.parts.role) end
end

local function paintRole(view, unit)
    local own = view.parts.role
    local role, theirs = nil, false
    if type(unit) == "table" then
        role = GameGroup.Role(unit)
    elseif GameGroup.InGroup() ~= false and Game.Exists(unit) ~= false then
        role = GameGroup.Role(unit)
        if role == nil then

            if not Game.has.roles or lastGameRole(unit) == "NONE" then role = "NONE" else theirs = true end
        else
            noteGameRole(unit, role)
        end
        if not theirs and not ROLE_ATLAS[role] then role = foundRole(unit) end
    end
    if theirs then
        if own.role then
            own.role = nil
            own.icon:Hide()
        end
        local second = own.second
        if not second then
            second = view.parts.health.overlay:CreateTexture(nil, "OVERLAY")
            second:SetAllPoints(own.icon)
            own.second = second
        end
        own.theirs = true
        if not GameGroup.PaintRole(second, unit) then second:Hide() end
        return
    end
    if own.theirs then
        own.theirs = false
        own.second:Hide()
    end
    if not (role and ROLE_ATLAS[role]) then role = nil end
    if role == own.role then return end
    own.role = role
    Paint.RoleIcon(own.icon, role)
end

View.Part("role", { order = 55, kinds = FULL, uses = usesRole, build = buildRole, layout = placeRole,
    paint = paintRole })

local function buildTargetBox(view, content)
    local own = view.parts.targetBox
    local box = View.Frame(content, "Frame", "BackdropTemplate")
    local inset = BARE[view.kind] and -EDGE_OUT or 1
    box:SetPoint("TOPLEFT", content, "TOPLEFT", inset, -inset)
    box:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -inset, inset)
    box:SetFrameLevel(content:GetFrameLevel() + LEVEL.ring)
    box:SetBackdrop(EDGE)
    box:SetBackdropColor(0, 0, 0, 0)
    box:SetBackdropBorderColor(PALETTE.chosen[1], PALETTE.chosen[2], PALETTE.chosen[3], PALETTE.chosen[4])
    box:Hide()
    own.box, own.on = box, false
end

local function paintTargetBox(view, unit)
    local own = view.parts.targetBox
    local mine = Game.Same(unit, "target")
    if mine == nil or mine == own.on then return end
    own.on = mine
    own.box:SetShown(mine)
end

local function dropTargetBox(view)
    local own = view.parts.targetBox
    if own.on then
        own.on = false
        own.box:Hide()
    end
end

View.Part("targetBox", { order = 57, kinds = { raid = true, raidPet = true }, build = buildTargetBox,
    paint = paintTargetBox, drop = dropTargetBox })

local function onTarget() View.MarkGroup("raid", "targetBox") end

local function usesThreat() return Core.Option("threatBorder") == true end

local function edge(view, own, level)
    if level == own.level then return end
    own.level = level
    local color = level > 0 and PALETTE.threat[level] or PALETTE.frameEdge
    view.parts.health.back:SetBackdropBorderColor(color[1], color[2], color[3], 1)
end

local function placeThreat(view, used)
    local own = view.parts.threat
    if own.level == nil and not own.theirs then own.level = 0 end
    if not used then
        own.theirs = false
        edge(view, own, 0)
    end
end

local function paintThreat(view, unit)
    local own = view.parts.threat
    local level, who, mob = 0, nil, nil
    if type(unit) == "table" then
        level = GameCombat.Threat(unit)
    elseif MOBS[view.root] and not view.group then

        if Game.CanAttack(unit) ~= false then level, who, mob = GameCombat.Threat("player", unit), "player", unit end
    else
        level = GameCombat.Threat(unit)

        if level == nil and Game.CanAttack("target") ~= false then who, mob = unit, "target" end
    end
    if level == nil then
        if who and GameCombat.TankingColor(view.parts.health.back, "SetBackdropBorderColor", who, mob, PALETTE.threat[3],
            PALETTE.frameEdge, 1) then
            own.level, own.theirs = nil, true
            return
        end
        level = 0
    end
    if not PALETTE.threat[level] then level = 0 end
    own.theirs = false
    edge(view, own, level)
end

View.Part("threat", {
    order = 60,
    kinds = FULL,
    events = { UNIT_THREAT_SITUATION_UPDATE = true, UNIT_THREAT_LIST_UPDATE = true },
    uses = usesThreat,
    layout = placeThreat,
    paint = paintThreat,
})

local function onMyThreat()
    View.MarkToken("target", "threat")
    View.MarkToken("focus", "threat")
    View.MarkToken("targettarget", "threat")
end

local function usesRange() return Core.Option("rangeFade") == true end

local function placeRange(view, used)
    local own = view.parts.range
    if not used and own.faded then
        own.faded = false
        view.content:SetAlpha(1)
    end
end

local function paintRange(view, unit)
    view.parts.range.faded = true
    GameCombat.FadeByRange(view.content, unit)
end

View.Part("range", {
    order = 70,
    kinds = { party = true, raid = true, groupPet = true, raidPet = true },
    events = { UNIT_IN_RANGE_UPDATE = true, UNIT_PHASE = true },
    poll = 0.5,
    uses = usesRange,
    layout = placeRange,
    paint = paintRange,
})

local function isPlainBool(v)
    if issecretvalue and issecretvalue(v) then return nil end
    if type(v) == "boolean" then return v end
    if v == 1 then return true end
    if v == 0 then return false end
    return nil
end

local function inCombat()
    if Core and Core.InCombat then
        if Core.InCombat() == true then return true end
    else
        local lock = rawget(_G, "InCombatLockdown")
        if type(lock) == "function" and lock() then return true end
    end
    if Game and Game.InCombat and Game.InCombat("player") == true then return true end
    return false
end

function Paint.MeasureUnitRange(unit)
    if not unit then return nil end
    local fighting = inCombat()
    if not fighting then
        local checkInteract = rawget(_G, "CheckInteractDistance")
        if type(checkInteract) == "function" then
            local ok3, near10 = pcall(checkInteract, unit, 3)
            if ok3 and isPlainBool(near10) == true then return "0-10y", 0.45, 0.95, 0.55 end
            local ok1, near28 = pcall(checkInteract, unit, 1)
            if ok1 and isPlainBool(near28) == true then return "10-28y", 0.95, 0.88, 0.45 end
        end
    end
    local unitInRange = rawget(_G, "UnitInRange")
    if type(unitInRange) == "function" then
        local okR, inRange, checked = pcall(unitInRange, unit)
        if okR and isPlainBool(checked) == true then
            if isPlainBool(inRange) == true then
                if fighting then return "0-40y", 0.95, 0.88, 0.45 end
                return "28-40y", 0.98, 0.72, 0.35
            end
            return "40y+", 0.95, 0.38, 0.38
        end
    end
    if fighting then return nil end
    return "28y+", 0.75, 0.80, 0.88
end

local function usesTargetRange(view)
    return view.key == "target" and Core.Option("targetRange") == true
end

local function buildTargetRange(view)
    local own = view.parts.targetRange
    local fs = view.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetJustifyH("RIGHT")
    fs:SetPoint("TOPRIGHT", view.content, "TOPRIGHT", -6, -3)
    fs:Hide()
    own.text = fs
end

local function placeTargetRange(view, used)
    local own = view.parts.targetRange
    if own and own.text then own.text:SetShown(used) end
end

local function paintTargetRange(view, unit)
    local own = view.parts.targetRange
    if not (own and own.text) then return end
    if view.sample then
        own.text:SetText("10-28y")
        own.text:SetTextColor(0.95, 0.88, 0.45)
        own.text:Show()
        return
    end
    local label, r, g, b = Paint.MeasureUnitRange(unit)
    if label then
        own.text:SetText(label)
        own.text:SetTextColor(r, g, b)
        own.text:Show()
    else
        own.text:Hide()
    end
end

View.Part("targetRange", {
    order = 72,
    kinds = { big = true },
    events = { PLAYER_TARGET_CHANGED = true, UNIT_IN_RANGE_UPDATE = true },
    poll = 0.25,
    uses = usesTargetRange,
    build = buildTargetRange,
    layout = placeTargetRange,
    paint = paintTargetRange,
})

local function applyBrightGhost()
    local on = Core.Option("brightGhost") == true
    local infoFn = C_CVar and C_CVar.GetCVarInfo
    local getFn = (C_CVar and C_CVar.GetCVar) or rawget(_G, "GetCVar")
    local setFn = (C_CVar and C_CVar.SetCVar) or rawget(_G, "SetCVar")
    if type(setFn) ~= "function" then return end
    if type(infoFn) == "function" then
        local ok, val = pcall(infoFn, "ffxDeath")
        if not ok or val == nil then return end
    end
    local db = Core.db
    local cvars = type(db) == "table" and type(db.cvars) == "table" and db.cvars or nil
    if on then
        if cvars and cvars.ffxDeath == nil and type(getFn) == "function" then
            local ok, cur = pcall(getFn, "ffxDeath")
            if ok and cur ~= nil then
                cvars.ffxDeath = { orig = tostring(cur), ours = "0" }
            end
        end
        Core.AfterCombat("uf.brightGhost", function()
            if Core.Option("brightGhost") ~= true then return end
            pcall(setFn, "ffxDeath", "0")
        end)
    elseif cvars and cvars.ffxDeath ~= nil then
        local rec = cvars.ffxDeath
        local prev = type(rec) == "table" and rec.orig or (type(rec) == "string" and rec or nil)
        if prev ~= nil then
            Core.AfterCombat("uf.brightGhost", function()
                if Core.Option("brightGhost") == true then return end
                local ok = pcall(setFn, "ffxDeath", prev)
                if ok and Core.db and type(Core.db.cvars) == "table" then
                    Core.db.cvars.ffxDeath = nil
                end
            end)
        else
            cvars.ffxDeath = nil
        end
    end
end

local cursorFrame
local function applyCursorRing()
    local on = Core.Option("cursorRing") == true
    if not on then
        if cursorFrame then cursorFrame:Hide() end
        return
    end
    if not cursorFrame then
        local f = CreateFrame("Frame", "BayzUIUFCursorRing", UIParent)
        f:SetFrameStrata("TOOLTIP")
        f:SetSize(38, 38)
        f:EnableMouse(false)
        local tex = f:CreateTexture(nil, "OVERLAY")
        tex:SetAllPoints()
        tex:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        tex:SetVertexColor(0.95, 0.78, 0.32, 0.75)
        local lastX, lastY, lastScale
        f:SetScript("OnShow", function()
            lastX, lastY, lastScale = nil, nil, nil
        end)
        f:SetScript("OnUpdate", function(self)
            local getPos = rawget(_G, "GetCursorPosition")
            if type(getPos) ~= "function" then return end
            local ok, cx, cy = pcall(getPos)
            if not ok or type(cx) ~= "number" or type(cy) ~= "number" then return end
            local scale = (UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
            if scale <= 0 then scale = 1 end
            if cx == lastX and cy == lastY and scale == lastScale then return end
            lastX, lastY, lastScale = cx, cy, scale
            self:ClearAllPoints()
            self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx / scale, cy / scale)
        end)
        cursorFrame = f
    end
    cursorFrame:Show()
end

local threatFrame, threatClock
local THREAT_ROWS = 6

local function plainNum(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return type(v) == "number" and v or nil
end

function Paint.CollectThreat(targetUnit)
    local fn = rawget(_G, "UnitDetailedThreatSituation")
    if type(fn) ~= "function" then return {} end
    targetUnit = targetUnit or "target"
    if Game.Exists(targetUnit) ~= true then return {} end
    local units = { "player" }
    local inRaid = type(IsInRaid) == "function" and IsInRaid()
    local inGroup = type(IsInGroup) == "function" and IsInGroup()
    if inRaid then
        local n = (type(GetNumGroupMembers) == "function" and GetNumGroupMembers()) or 0
        for i = 1, math.min(40, n) do units[#units + 1] = "raid" .. i end
    elseif inGroup then
        for i = 1, 4 do units[#units + 1] = "party" .. i end
    end
    local seen, rows = {}, {}
    for i = 1, #units do
        local u = units[i]
        if Game.Exists(u) == true then
            local guid = Game.GUID(u) or u
            if not seen[guid] then
                seen[guid] = true
                local ok, isTanking, status, scaledPct, rawPct, threatVal = pcall(fn, u, targetUnit)
                if ok then
                    local pct = plainNum(scaledPct) or plainNum(rawPct)
                    local val = plainNum(threatVal) or 0
                    if pct and pct > 0 then
                        local name = Game.Name(u) or u
                        local Privacy = ns.Privacy
                        if Privacy and Privacy.TransformPrimary then
                            local maskedName, masked = Privacy.TransformPrimary(u, name, "meters", false)
                            if masked then name = maskedName or "" end
                        end
                        local classFile = Game.Class(u)
                        rows[#rows + 1] = {
                            unit = u,
                            name = name,
                            class = classFile,
                            isPlayer = (u == "player" or Game.Same(u, "player") == true),
                            tanking = isPlainBool(isTanking) == true,
                            status = plainNum(status) or 0,
                            pct = pct,
                            val = val,
                        }
                    end
                end
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.pct ~= b.pct then return a.pct > b.pct end
        return a.val > b.val
    end)
    return rows
end

local THREAT_ANCHORS = {
    TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true,
    RIGHT = true, BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

local function restoreThreatPos(f)
    if not f then return end
    local db = Core.db
    local pos = type(db) == "table" and db.threatMeterPos or nil
    f:ClearAllPoints()
    if type(pos) == "table" and THREAT_ANCHORS[pos[1]] and THREAT_ANCHORS[pos[2]]
        and plainNum(pos[3]) and plainNum(pos[4]) then
        f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        f:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -24, 180)
    end
end

local function saveThreatPos(f)
    if not f then return end
    if f.SetUserPlaced then pcall(f.SetUserPlaced, f, false) end
    local db = Core.db
    if type(db) ~= "table" then return end
    local ok, pt, _, relPt, x, y = pcall(f.GetPoint, f, 1)
    if not ok or not THREAT_ANCHORS[pt] then return end
    local nx, ny = plainNum(x), plainNum(y)
    if not (nx and ny) then return end
    local rp = THREAT_ANCHORS[relPt] and relPt or pt
    db.threatMeterPos = { pt, rp, floor(nx + 0.5), floor(ny + 0.5) }
end

local function ensureThreatMeter()
    if threatFrame then return threatFrame end
    local f = CreateFrame("Frame", "BayzUIUF_ThreatMeter", UIParent)
    f:SetSize(216, 26 + THREAT_ROWS * 18 + 6)
    restoreThreatPos(f)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if not Core.InCombat() then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        saveThreatPos(self)
    end)
    f:SetScript("OnShow", function(self) restoreThreatPos(self) end)
    local bzLook = ns.BzLook or rawget(_G, "BayzUILook")
    if type(bzLook) == "table" and type(bzLook.Panel) == "function" then
        f.panel = bzLook.Panel(f, "window")
    else
        local bg = f:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.055, 0.068, 0.098, 0.90)
    end
    if type(bzLook) == "table" and type(bzLook.WindowRim) == "function" then
        f.rim = bzLook.WindowRim(f, { 0.95, 0.62, 0.25 })
    end
    local top = f:CreateTexture(nil, "ARTWORK")
    top:SetPoint("TOPLEFT", 1, -1)
    top:SetPoint("TOPRIGHT", -1, -1)
    top:SetHeight(2)
    top:SetColorTexture(0.95, 0.62, 0.25, 0.95)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.title:SetPoint("TOPLEFT", 8, -6)
    f.title:SetTextColor(0.96, 0.80, 0.42)
    outline(f.title)
    local isKo = (ns.Text and ns.Text.Language and ns.Text.Language() == "koKR") or (GetLocale and GetLocale() == "koKR")
    f.title:SetText(isKo and "위협 수준 (110%/130%)" or "Threat (110%/130%)")
    f.rows = {}
    for i = 1, THREAT_ROWS do
        local bar = CreateFrame("StatusBar", nil, f)
        bar:SetSize(204, 16)
        bar:SetPoint("TOPLEFT", 6, -22 - (i - 1) * 18)
        if type(bzLook) == "table" and type(bzLook.Fill) == "function" then
            bzLook.Fill(bar)
        elseif type(Look) == "table" and type(Look.Fill) == "function" then
            Look.Fill(bar)
        else
            bar:SetStatusBarTexture(Core.BAR)
        end
        bar:SetMinMaxValues(0, 100)
        local bbg = bar:CreateTexture(nil, "BACKGROUND")
        bbg:SetAllPoints()
        bbg:SetColorTexture(0.08, 0.10, 0.14, 0.85)
        bar.left = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bar.left:SetPoint("LEFT", 4, 0)
        bar.left:SetWidth(138)
        bar.left:SetJustifyH("LEFT")
        outline(bar.left)
        bar.right = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bar.right:SetPoint("RIGHT", -4, 0)
        bar.right:SetJustifyH("RIGHT")
        outline(bar.right)
        bar:Hide()
        f.rows[i] = bar
    end
    f:Hide()
    threatFrame = f
    return f
end

local refreshThreatMeter, applyThreatMeterOption
do
    local threatWatching = false
    local THREAT_EVENTS = {
        "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
        "PLAYER_TARGET_CHANGED", "UNIT_THREAT_LIST_UPDATE",
        "UNIT_THREAT_SITUATION_UPDATE", "GROUP_ROSTER_UPDATE",
    }
    local lastThreatAt = -10

    local function tickThreatMeter()
        refreshThreatMeter(false)
    end

    local function syncThreatClock(needPoll)
        local want = Core.Option("threatMeter") == true
            and (needPoll == true or Core.InCombat() or Game.InCombat("player") == true)
        if want then
            if not threatClock then
                threatClock = Core.Clock("uf.threatMeter", 0.35, tickThreatMeter)
            end
            threatClock:Start()
        elseif threatClock then
            threatClock:Stop()
        end
    end

    local function onThreatWake(event)
        if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_TARGET_CHANGED" then
            Core.Cancel("uf.threatWake")
            refreshThreatMeter(event == "PLAYER_REGEN_DISABLED")
            return
        end
        local now = GetTime()
        if (now - lastThreatAt) < 0.20 then
            Core.After(0.20 - (now - lastThreatAt), "uf.threatWake", tickThreatMeter)
            return
        end
        Core.After(0.05, "uf.threatWake", tickThreatMeter)
    end

    local function setThreatWatch(on)
        if on == threatWatching then return end
        threatWatching = on
        local fn = on and Core.On or Core.Off
        for i = 1, #THREAT_EVENTS do
            fn(THREAT_EVENTS[i], onThreatWake)
        end
        if not on then Core.Cancel("uf.threatWake") end
    end

    refreshThreatMeter = function(enteringCombat)
        lastThreatAt = GetTime()
        if Core.Option("threatMeter") ~= true then
            if threatClock then threatClock:Stop() end
            if threatFrame then threatFrame:Hide() end
            return
        end
        local rows = Paint.CollectThreat("target")
        local hasRows = #rows > 0
        syncThreatClock(hasRows or enteringCombat == true)
        if not hasRows then
            if threatFrame then threatFrame:Hide() end
            return
        end
        local f = ensureThreatMeter()
        local shown = math.min(THREAT_ROWS, #rows)
        f:SetHeight(26 + shown * 18 + 4)
        for i = 1, THREAT_ROWS do
            local bar = f.rows[i]
            local r = rows[i]
            if r then
                bar:SetValue(math.min(100, r.pct))
                if r.tanking or r.status >= 3 then
                    bar:SetStatusBarColor(0.88, 0.25, 0.22, 0.92)
                elseif r.isPlayer then
                    bar:SetStatusBarColor(0.95, 0.68, 0.22, 0.92)
                else
                    local cc = r.class and _G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[r.class]
                    if cc then bar:SetStatusBarColor(cc.r, cc.g, cc.b, 0.82)
                    else bar:SetStatusBarColor(0.32, 0.56, 0.85, 0.82) end
                end
                bar.left:SetText((r.tanking and "* " or "") .. tostring(r.name or r.unit))
                bar.right:SetText(string.format("%.0f%%", r.pct))
                bar:Show()
            else
                bar:Hide()
            end
        end
        f:Show()
    end

    applyThreatMeterOption = function()
        if Core.Option("threatMeter") == true then
            setThreatWatch(true)
            refreshThreatMeter(false)
        else
            setThreatWatch(false)
            if threatClock then threatClock:Stop() end
            if threatFrame then threatFrame:Hide() end
        end
    end
end

local function buildHover(view)
    local own, base = view.parts.hover, view.parts.health
    local light = base.overlay:CreateTexture(nil, "ARTWORK")
    light:SetAllPoints(base.bar)
    light:SetColorTexture(1, 1, 1, 0.08)
    light:Hide()
    own.light, own.on = light, false
end

local function paintHover(view)
    local own = view.parts.hover
    local on = view.hover == true
    if on == own.on then return end
    own.on = on
    own.light:SetShown(on)
end

View.Part("hover", { order = 80, build = buildHover, paint = paintHover })

local function paintFollow(view, unit)
    local own = view.parts.health
    if own.fresh then
        own.fresh = false
        return
    end
    drawHealth(view, own, unit, false)
    if view.parts.heal.used then paintHeal(view, unit) end
end

View.Part("tot", { order = 90, kinds = { small = true }, poll = 0.25, paint = paintFollow })

function Paint.Facts(view)
    local parts = type(view) == "table" and view.parts or nil
    local info = type(parts) == "table" and parts.info or nil
    local health = type(parts) == "table" and parts.health or nil
    local rank = info and info.rank or nil
    if not (rank and RANK_LOOK[rank]) then rank = nil end
    return { rank = rank, rankBorder = rank ~= nil, status = health and health.state or nil }
end

local TEXT_KINDS = {
    healthText = { big = true, focus = true }, smallText = { small = true, pet = true },
    partyText = { party = true }, raidText = { raid = true },
}
local textKinds

local function oneText(view)
    if textKinds[view.kind] then onHealth(view) end
end

local function onTextOption(key)
    textKinds = TEXT_KINDS[key]
    if textKinds then View.Each(oneText) end
end

local function onClassColor() View.Each(onState) end

local function oneRanked(view)
    if view.parts.info and view.parts.info.ring then View.Mark(view, "info") end
end

local function onClassification() View.Each(oneRanked) end

local function oneBig(view)
    if view.kind == "big" and view.parts.marks then
        placeHealth(view)
        placeInfo(view)
        placePower(view)
        placeMarks(view)
        placeHeal(view)
    end
end

local function onPortraits()
    View.Each(oneBig)
    View.Reconsider("portrait")
end

local function onRaidPower() View.Reconsider("raidPower") end

local function onHealOption() View.Reconsider("heal") end
local function onRoleOption() View.Reconsider("role") end
local function onThreatOption() View.Reconsider("threat") end
local function onRangeOption() View.Reconsider("range") end
local function onTargetRangeOption() View.Reconsider("targetRange") end
local function onRoles() View.MarkAll("role") end

local function oneSentence(view)
    local own = view.parts.health
    if own and own.state then
        own.state = nil
        onState(view)
    end
end

local function onLanguage() View.Each(oneSentence) end

function Paint.Start()
    Core.OnOption("classColor", onClassColor)
    Core.OnOption({ "healthText", "smallText", "partyText", "raidText" }, onTextOption)
    Core.OnOption("classification", onClassification)
    Core.OnOption("portraits", onPortraits)
    Core.OnOption("raidPower", onRaidPower)
    Core.OnOption("healPrediction", onHealOption)
    Core.OnOption("roleIcons", onRoleOption)
    Core.OnOption("threatBorder", onThreatOption)
    Core.OnOption("rangeFade", onRangeOption)
    Core.OnOption("targetRange", onTargetRangeOption)
    Core.OnOption("brightGhost", applyBrightGhost)
    Core.OnOption("cursorRing", applyCursorRing)
    Core.OnOption("threatMeter", applyThreatMeterOption)
    applyBrightGhost()
    applyCursorRing()
    applyThreatMeterOption()
    if threatFrame then restoreThreatPos(threatFrame) end
    if ns.Skeleton and ns.Skeleton.ResetSpots and type(hooksecurefunc) == "function" then
        hooksecurefunc(ns.Skeleton, "ResetSpots", function()
            if Core.db then Core.db.threatMeterPos = nil end
            if threatFrame then restoreThreatPos(threatFrame) end
        end)
    end
    Text.OnLanguage(onLanguage)
    local Privacy = ns.Privacy
    if Privacy and Privacy.OnChange then
        Privacy.OnChange("Paint", function()
            View.MarkAll("info")
            if Core.Option("threatMeter") == true then refreshThreatMeter(false) end
        end)
    end

    Core.On("RAID_TARGET_UPDATE", onRaidTarget)
    Core.On("PARTY_LEADER_CHANGED", onLeader)
    Core.On("GROUP_ROSTER_UPDATE", onLeader)
    Core.On("PLAYER_REGEN_DISABLED", onMyState)
    Core.On("PLAYER_REGEN_ENABLED", onMyState)
    Core.On("PLAYER_UPDATE_RESTING", onMyState)
    Core.On("READY_CHECK", onReadyCheck)
    Core.On("READY_CHECK_CONFIRM", onReadyAnswer)
    Core.On("READY_CHECK_FINISHED", onReadyEnd)
    Core.On("INCOMING_SUMMON_CHANGED", onCentre)
    Core.On("INCOMING_RESURRECT_CHANGED", onCentre)
    Core.On("PLAYER_ROLES_ASSIGNED", onRoles)
    Core.On("GROUP_ROSTER_UPDATE", onRoles)
    Core.On("PLAYER_TARGET_CHANGED", onTarget)
    Core.OnUnit("player", "UNIT_THREAT_SITUATION_UPDATE", onMyThreat)

    local left = GameGroup.ReadyTimeLeft()
    if left and left > 0 then ready.active, ready.round = true, ready.round + 1 end
end
