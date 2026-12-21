local ADDON, ns = ...

local type, pairs, next, rawget = type, pairs, next, rawget
local floor, max, format, lower = math.floor, math.max, string.format, string.lower
local CreateFrame = CreateFrame

local Core = ns.Core
local Game, GameCombat, GameGroup, GamePlates = ns.Game, ns.GameCombat, ns.GameGroup, ns.GamePlates
local PALETTE = Core.PALETTE

local PlateLooks = Core.Module("PlateLooks", {})

local BAR = Core.BAR
local WIDTH, HEIGHT, NAME_PAD = 120, 10, 24
local CAST_INSET, CAST_HEIGHT = 11, 9
local FRIEND_WIDTH, FRIEND_HEIGHT, FRIEND_BAR = 90, 14, 5
local RAID_MARKS = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
local Look = ns.BarArt
local BOX = { bgFile = BAR, edgeFile = BAR, tile = false, tileSize = 0, edgeSize = 1,
    insets = { left = 0, right = 0, top = 0, bottom = 0 } }
local EDGE = { edgeFile = BAR, edgeSize = 1 }
local CAST_DEF = { height = CAST_HEIGHT, plate = true }
local ROW_DEF = { shape = "plate" }

local function fontOf(fontString)
    local path, size = fontString:GetFont()
    if type(size) ~= "number" or size <= 0 then size = 10 end
    if type(path) ~= "string" then path = nil end
    return path, size
end

local PLATE_FONT, PLATE_STEP = "SystemFont_NamePlate", 1
local function plateFont(fontString, step)
    if type(Look) ~= "table" or type(Look.Font) ~= "function" then return false end
    local base, add = PLATE_FONT, PLATE_STEP
    if type(rawget(_G, base)) ~= "table" then base, add = "GameFontHighlightSmall", 0 end
    local font = Look.Font(base, "outline", step + add)
    if not font then return false end
    local r, g, b, a = fontString:GetTextColor()
    fontString:SetFontObject(font)
    if type(r) == "number" then fontString:SetTextColor(r, g, b, a) end
    fontString:SetShadowOffset(0, 0)
    return true
end

local function quiet(frame)
    frame:EnableMouse(false)
    return frame
end

local befores, afters = {}, {}

local function around(rank, size)
    local key = rank .. size
    local before = befores[key]
    if before == nil then
        local Paint = ns.Paint
        local markup = Paint and Paint.RankMarkup
        local mark = markup and markup(rank, size, false)
        local blank = mark and markup(rank, size, true)
        if not blank then return nil end
        before = blank .. " "
        befores[key], afters[key] = before, " " .. mark
    end
    return before, afters[key]
end

local function bandOf(rank)
    local Paint = ns.Paint
    local look = Paint and Paint.RANK_LOOK and Paint.RANK_LOOK[rank]
    return look and PALETTE[look.band] or nil
end

function PlateLooks.NewEnemy()
    local w = {}
    local frame = quiet(CreateFrame("Frame", nil, UIParent))
    frame:Hide()
    frame:SetSize(WIDTH, HEIGHT)
    w.frame = frame

    local health = quiet(CreateFrame("StatusBar", nil, frame, "BackdropTemplate"))
    health:SetAllPoints(frame)
    Look.Fill(health)
    health:SetBackdrop(BOX)
    local bg = PALETTE.barBg
    health:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
    health:SetBackdropBorderColor(0, 0, 0, 1)
    w.health, w.rank = health, false

    local glow = quiet(CreateFrame("Frame", nil, frame, "BackdropTemplate"))
    glow:SetPoint("TOPLEFT", frame, "TOPLEFT", -2, 2)
    glow:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 2, -2)
    glow:SetBackdrop(EDGE)
    local accent = PALETTE.accent
    glow:SetBackdropBorderColor(accent[1], accent[2], accent[3], accent[4])
    glow:Hide()
    w.glow, w.isTarget, w.alpha = glow, false, 1

    local name = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    name:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", -NAME_PAD, 3)
    name:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", NAME_PAD, 3)
    name:SetJustifyH("CENTER")
    name:SetWordWrap(false)
    local level = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    level:SetPoint("RIGHT", frame, "LEFT", -3, 0)
    local percent = health:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    percent:SetPoint("CENTER", health, "CENTER", 0, 0)
    local path, size = fontOf(name)
    if plateFont(name, 0) and plateFont(level, 0) and plateFont(percent, -2) then
        path, size = fontOf(name)
    elseif path then
        name:SetFont(path, size, "OUTLINE")
        level:SetFont(path, size, "OUTLINE")
        percent:SetFont(path, max(8, size - 2), "OUTLINE")
    end
    name:SetShadowOffset(0, 0)
    level:SetShadowOffset(0, 0)
    percent:SetShadowOffset(0, 0)
    w.name, w.level, w.percent, w.markSize = name, level, percent, floor(size + 1.5)

    local raidMark = frame:CreateTexture(nil, "OVERLAY")
    raidMark:SetTexture(RAID_MARKS)
    raidMark:SetSize(22, 22)
    raidMark:SetPoint("LEFT", frame, "RIGHT", 4, 0)
    raidMark:Hide()
    w.raidMark = raidMark

    local holder = quiet(CreateFrame("Frame", nil, frame))
    holder:SetAllPoints(frame)
    w.holder = holder
    PlateLooks.Mend(w)
    return w
end

function PlateLooks.Mend(w)
    local Cast, Auras = ns.Cast, ns.Auras
    if not w.cast and Cast and Cast.New then
        local cast = Cast.New(w.frame, CAST_DEF)
        if type(cast) == "table" and cast.frame then
            cast.frame:ClearAllPoints()
            cast.frame:SetPoint("TOPLEFT", w.frame, "BOTTOMLEFT", CAST_INSET, -3)
            cast.frame:SetPoint("TOPRIGHT", w.frame, "BOTTOMRIGHT", 0, -3)
            w.cast = cast
        end
    end
    if not w.row and Auras and Auras.NewRow then
        local row = Auras.NewRow(w.holder, ROW_DEF)
        if type(row) == "table" and row.frame then
            row.frame:ClearAllPoints()
            row.frame:SetPoint("BOTTOM", w.name, "TOP", 0, 2)
            w.row = row
        end
    end
    return w.cast ~= nil and w.row ~= nil
end

local UNKNOWN_KR = "\236\149\140 \236\136\152 \236\151\134\236\157\140"
local NAME_LOOKS, NAME_FIRST, NAME_PERIOD = 8, 0.25, 0.5
local nameWaits, nameWaiting = {}, {}
local nameLook

local function isUnknownName(plainName)
    if type(plainName) ~= "string" then return false end
    if plainName == "" or plainName == "Unknown" or plainName == UNKNOWN_KR then return true end
    local obj = rawget(_G, "UNKNOWNOBJECT")
    if type(obj) == "string" and obj ~= "" and plainName == obj then return true end
    local unk = rawget(_G, "UNKNOWN")
    if type(unk) == "string" and unk ~= "" and plainName == unk then return true end
    return false
end

local function markNamePending(w, pending)
    w.namePending = pending == true
    if not pending then
        w.nameRetries = nil
        if nameWaits[w] ~= nil then
            nameWaits[w] = nil
            if not next(nameWaits) then Core.Cancel("PlateLooks.name") end
        end
        return
    end
    if nameWaits[w] ~= nil or (w.serial ~= nil and w.nameAsked == w.serial) then return end
    w.nameAsked = w.serial
    w.nameRetries = 0
    nameWaits[w] = NAME_LOOKS
    if not Core.Waiting("PlateLooks.name") then Core.After(NAME_FIRST, "PlateLooks.name", nameLook) end
end

function PlateLooks.EnemyName(w)
    local unit = w.unit
    local rank = Core.Option("plateClassification") and Game.Rank(unit) or false
    if rank ~= w.rank then
        w.rank = rank
        local color = rank and bandOf(rank)
        if color then
            w.health:SetBackdropBorderColor(color[1], color[2], color[3], 1)
        else
            w.health:SetBackdropBorderColor(0, 0, 0, 1)
        end
    end
    local before, after
    if rank then before, after = around(rank, w.markSize) end
    local plainName = Game.Name(unit)
    local Privacy = ns.Privacy
    local maskedName, masked = nil, false
    if Privacy and Privacy.Active and Privacy.Active("plates") then
        maskedName, masked = Privacy.TransformPrimary(unit, plainName, "plates")
    end
    local written
    if masked then
        if maskedName == "" then
            w.name:SetText("")
        elseif before then
            w.name:SetFormattedText("%s%s%s", before, maskedName, after or "")
        else
            w.name:SetText(maskedName)
        end
        written = true
    elseif before then
        written = Game.WriteName(w.name, unit, before, after)
    else
        written = Game.WriteName(w.name, unit)
    end
    Game.WriteLevel(w.level, unit, false, not before)
    local blank = (not written) or (not masked and plainName == "")
    w.nameBlank = blank
    local pending = blank or (not (masked and maskedName == "") and isUnknownName(plainName))
    markNamePending(w, pending)
end

local THREAT = { { 1.0, 0.85, 0.2 }, { 1.0, 0.5, 0.1 }, { 0.95, 0.15, 0.15 } }
local TANK_MINE, TANK_SLIPPING, TANK_LOST = { 0.30, 0.75, 1.00 }, { 1.0, 0.6, 0.1 }, { 0.95, 0.15, 0.15 }
local cold = {}

local function threatOf(unit)
    if not Core.Option("plateThreat") or Game.InCombat(unit) ~= true then return nil, false end
    local status = GameCombat.Threat("player", unit)
    if status == nil then return nil, true end
    if Core.Option("plateTankMode") then
        if status == 3 then return TANK_MINE, false end
        if status == 2 then return TANK_SLIPPING, false end
        if GameGroup.InGroup() == true then return TANK_LOST, false end
        return nil, false
    end
    return THREAT[status], false
end

local function baseKey(unit)
    if Game.IsTapped(unit) == true then return "tapped" end
    if Core.Option("classColor") and Game.IsPlayer(unit) == true then return Game.Class(unit) end
    return Game.Reaction(unit)
end

local function paintBase(w)
    local unit, bar = w.unit, w.health
    if Game.IsTapped(unit) == true then
        local c = PALETTE.tapped
        bar:SetStatusBarColor(c[1], c[2], c[3])
        return c[1], c[2], c[3]
    end
    if Core.Option("classColor") and Game.IsPlayer(unit) == true then
        local painted, r, g, b = Game.ClassColor(bar, "SetStatusBarColor", unit)
        if painted then return r, g, b end
    end
    local painted, r, g, b = Game.ReactionColor(bar, "SetStatusBarColor", unit)
    if painted then return r, g, b end
    bar:SetStatusBarColor(0.9, 0.2, 0.2)
    return 0.9, 0.2, 0.2
end

function PlateLooks.EnemyColor(w, force)
    local unit = w.unit
    local threat, unreadable = threatOf(unit)
    local key = threat
    if not threat and not unreadable then key = baseKey(unit) end
    if key ~= nil and key == w.colorKey and not force then return end
    w.colorKey = key
    if threat then
        w.health:SetStatusBarColor(threat[1], threat[2], threat[3])
        return
    end
    local r, g, b = paintBase(w)
    if unreadable and type(r) == "number" and type(g) == "number" and type(b) == "number" then
        local hot, other = THREAT[3], cold
        cold[1], cold[2], cold[3] = r, g, b
        if Core.Option("plateTankMode") then
            hot = TANK_MINE
            if GameGroup.InGroup() == true then other = TANK_LOST end
        end
        GameCombat.TankingColor(w.health, "SetStatusBarColor", "player", unit, hot, other)
    end
end

function PlateLooks.EnemyHealth(w)
    Game.FillHealth(w.health, w.unit)
    GamePlates.WritePercent(w.percent, w.unit)
end

function PlateLooks.EnemyCast(w)
    if w.cast then w.cast:SetUnit(Core.Option("plateCastbar") and w.unit or nil) end
end

function PlateLooks.EnemyRow(w)
    local row = w.row
    if not row then return end
    local on = Core.Option("plateDebuffs") and w.unit ~= nil
    row:SetUnit(on and w.unit or nil)
    if w.rowShown ~= on then
        w.rowShown = on
        row.frame:SetShown(on)
    end
end

function PlateLooks.RaidMark(w)
    w.raidMark:SetShown(Game.RaidMark(w.raidMark, w.unit) == true)
end

function PlateLooks.Target(w, isTarget, haveTarget)
    isTarget = isTarget == true
    if w.isTarget ~= isTarget then
        w.isTarget = isTarget
        w.glow:SetShown(isTarget)
    end
    local alpha = (haveTarget and not isTarget and Core.Option("plateFadeOthers")) and 0.6 or 1
    if w.alpha ~= alpha then
        w.alpha = alpha
        w.frame:SetAlpha(alpha)
    end
end

function PlateLooks.Enemy(w)
    PlateLooks.EnemyName(w)
    PlateLooks.EnemyColor(w, true)
    PlateLooks.EnemyHealth(w)
    PlateLooks.EnemyCast(w)
    PlateLooks.EnemyRow(w)
    PlateLooks.RaidMark(w)
end

local ENEMY = {
    UNIT_HEALTH = PlateLooks.EnemyHealth, UNIT_MAXHEALTH = PlateLooks.EnemyHealth,
    UNIT_NAME_UPDATE = PlateLooks.EnemyName, UNIT_LEVEL = PlateLooks.EnemyName,
    UNIT_CLASSIFICATION_CHANGED = PlateLooks.EnemyName,
    UNIT_FACTION = PlateLooks.EnemyColor, UNIT_THREAT_LIST_UPDATE = PlateLooks.EnemyColor,
}
PlateLooks.ENEMY_EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_NAME_UPDATE", "UNIT_LEVEL",
    "UNIT_CLASSIFICATION_CHANGED", "UNIT_FACTION", "UNIT_THREAT_LIST_UPDATE" }

function PlateLooks.EnemyEvent(w, event)
    local paint = ENEMY[event]
    if paint and w.unit then paint(w) end
end

local PET_ATLAS, NPC_ATLAS, GROUP_ATLAS = "paw-icon", "nameplates-icon-orb-green", "socialqueuing-icon-group"
local CLASS_PICTURES = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"
local GROUP_PICTURE = "Interface\\FriendsFrame\\UI-Toast-ChatInviteIcon"
local LEADER_PICTURE = "Interface\\GroupFrame\\UI-Group-LeaderIcon"
local MEMBER_LARGER, GUILD_LOOKS = 5, 3

function PlateLooks.NewFriend()
    local w = {}
    local frame = quiet(CreateFrame("Frame", nil, UIParent))
    frame:Hide()
    frame:SetSize(FRIEND_WIDTH, FRIEND_HEIGHT)
    w.frame = frame

    local name = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    name:SetJustifyH("CENTER")
    name:SetWordWrap(false)
    name:SetShadowOffset(0, 0)
    w.name = name
    w.plateFont = plateFont(name, 0)
    w.fontPath, w.fontSize = fontOf(name)

    local sub = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetJustifyH("CENTER")
    sub:SetWordWrap(false)
    sub:SetShadowOffset(0, 0)
    if not (w.plateFont and plateFont(sub, -1)) and w.fontPath then
        sub:SetFont(w.fontPath, max(8, w.fontSize - 1), "OUTLINE")
    end
    local muted = PALETTE.textMuted
    sub:SetTextColor(muted[1], muted[2], muted[3], muted[4])
    sub:Hide()
    w.sub, w.subShown = sub, false

    local icon = frame:CreateTexture(nil, "OVERLAY")
    icon:SetSize(13, 13)
    icon:SetPoint("RIGHT", name, "LEFT", -2, 0)
    icon:Hide()
    w.icon, w.iconShown = icon, false

    local group = frame:CreateTexture(nil, "OVERLAY")
    group:SetSize(16, 16)
    group:Hide()
    w.groupMark, w.groupState = group, false

    local roleMark = frame:CreateTexture(nil, "OVERLAY")
    roleMark:SetSize(16, 16)
    roleMark:SetPoint("RIGHT", group, "LEFT", -1, 0)
    roleMark:Hide()
    w.roleMark, w.roleState = roleMark, false

    local health = quiet(CreateFrame("StatusBar", nil, frame, "BackdropTemplate"))
    Look.Fill(health)
    health:SetSize(FRIEND_WIDTH, FRIEND_BAR)
    health:SetPoint("CENTER", frame, "CENTER", 0, -4)
    health:SetBackdrop(BOX)
    local bg = PALETTE.barBg
    health:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
    health:SetBackdropBorderColor(0, 0, 0, 1)
    health:Hide()
    w.health = health

    local raidMark = frame:CreateTexture(nil, "OVERLAY")
    raidMark:SetTexture(RAID_MARKS)
    raidMark:SetSize(24, 24)
    raidMark:SetPoint("BOTTOM", name, "TOP", 0, 2)
    raidMark:Hide()
    w.raidMark = raidMark
    return w
end

local classAtlas = {}

local function atlas(texture, name)
    if not GamePlates.HasAtlas(name) then return false end
    texture:SetAtlas(name)
    return true
end

local function classIcon(texture, unit)
    local class = Game.Class(unit)
    if not class or class == "" then return false end
    local name = classAtlas[class]
    if not name then
        name = "classicon-" .. lower(class)
        classAtlas[class] = name
    end
    if atlas(texture, name) then return true end
    local all = rawget(_G, "CLASS_ICON_TCOORDS")
    local cut = type(all) == "table" and all[class] or nil
    if type(cut) ~= "table" then return false end
    texture:SetTexture(CLASS_PICTURES)
    texture:SetTexCoord(cut[1], cut[2], cut[3], cut[4])
    return true
end

local function layout(w)
    local size = w.fontSize + (GameGroup.IsMember(w.unit) == true and MEMBER_LARGER or 0)
    local bar = Core.Option("friendlyPlates") == "bar"

    local shift = w.iconShown and (size + 3 + 2) / 2 or 0
    local name, sub, health = w.name, w.sub, w.health
    local moved = w.laidBar ~= bar or w.laidSize ~= size
    if w.laidSize ~= size then
        if not (w.plateFont and plateFont(name, size - w.fontSize)) and w.fontPath then
            name:SetFont(w.fontPath, size, "OUTLINE")
        end
        w.icon:SetSize(size + 3, size + 3)
    end
    if moved then
        sub:ClearAllPoints()
        if bar then
            sub:SetPoint("TOP", health, "BOTTOM", 0, -2)
        else
            sub:SetPoint("TOP", w.frame, "CENTER", 0, -(size / 2) - 1)
        end
        if w.laidBar ~= bar then health:SetShown(bar) end
    end
    if moved or w.laidShift ~= shift then
        name:ClearAllPoints()
        if bar then
            name:SetPoint("BOTTOM", health, "TOP", shift, 2)
        else
            name:SetPoint("CENTER", w.frame, "CENTER", shift, 0)
        end
    end
    w.laidBar, w.laidShift, w.laidSize = bar, shift, size
end

local SHOWN_ROLES = { TANK = true, HEALER = true, DAMAGER = true }

local function roleOf(unit)
    local Paint, Roles = ns.Paint, ns.Roles
    if Paint and Paint.RoleOf then return Paint.RoleOf(unit) end
    if Roles and Roles.For then return Roles.For(unit) end
    local role = GameGroup.Role(unit)
    return role and SHOWN_ROLES[role] and role or nil
end

local function roleIcon(texture, role)
    local Paint = ns.Paint
    if Paint and Paint.RoleIcon then return Paint.RoleIcon(texture, role) ~= false end
    local name = GameGroup.ROLE_ATLAS and GameGroup.ROLE_ATLAS[role]
    if not name then return false end
    texture:SetTexCoord(0, 1, 0, 1)
    return atlas(texture, name)
end

local function groupMark(w)
    local unit, mark = w.unit, w.groupMark
    local state = false
    if GameGroup.IsMember(unit) == true and Game.Same(unit, "player") ~= true then
        state = GameGroup.IsLeader(unit) == true and "leader" or "member"
    end
    if state then
        local anchor = w.iconShown and w.icon or w.name
        if w.groupAnchor ~= anchor then
            w.groupAnchor = anchor
            mark:ClearAllPoints()
            mark:SetPoint("RIGHT", anchor, "LEFT", -2, 0)
        end
    end
    if w.groupState == state then return end
    w.groupState = state
    if not state then
        mark:Hide()
        return
    end
    mark:SetTexCoord(0, 1, 0, 1)
    if state == "leader" then
        mark:SetTexture(LEADER_PICTURE)
    elseif not atlas(mark, GROUP_ATLAS) then
        mark:SetTexture(GROUP_PICTURE)
    end
    mark:Show()
end

function PlateLooks.FriendRole(w)
    local mark = w.roleMark
    local role = false
    if w.groupState and Core.Option("roleIcons") then
        role = roleOf(w.unit)
        if role ~= "TANK" and role ~= "HEALER" and role ~= "DAMAGER" then role = false end
    end
    if w.roleState == role then return end
    w.roleState = role
    if role and roleIcon(mark, role) then mark:Show() else mark:Hide() end
end

function PlateLooks.FriendGroup(w)
    layout(w)
    groupMark(w)
    PlateLooks.FriendRole(w)
end

function PlateLooks.FriendIcon(w)
    local icon, shown = w.icon, false
    if Core.Option("plateFriendlyIcons") then
        icon:SetTexCoord(0, 1, 0, 1)
        if w.kind == "player" then
            shown = classIcon(icon, w.unit)
        elseif w.kind == "pet" then
            shown = atlas(icon, PET_ATLAS)
        else
            shown = GamePlates.ServiceIcon(icon, w.unit) or atlas(icon, NPC_ATLAS)
        end
    end
    w.iconShown = shown
    icon:SetShown(shown)
    layout(w)
    groupMark(w)
end

local waits, waiting = {}, {}
local isSecretVal = rawget(_G, "issecretvalue")
local guildProbe = {
    SetText = function(self) self.raw = nil end,
    SetFormattedText = function(self, _, value)
        if type(isSecretVal) == "function" and isSecretVal(value) == true then
            self.raw = nil
        elseif type(value) == "string" and value ~= "" then
            self.raw = value
        else
            self.raw = nil
        end
    end,
}

local function writePlayerGuild(sub, unit)
    local Privacy = ns.Privacy
    if Privacy and Privacy.Active and Privacy.Active("plates") then
        local mode = Privacy.SecondaryMode and Privacy.SecondaryMode() or "keep"
        if mode == "hide" then
            sub:SetText("")
            return false
        elseif mode == "alias" then
            guildProbe.raw = nil
            local hasGuild = GamePlates.WriteGuild(guildProbe, unit)
            local raw = guildProbe.raw
            guildProbe.raw = nil
            if not hasGuild then
                sub:SetText("")
                return false
            end
            local shown, changed = Privacy.TransformSecondary(unit, raw, "plates", false)
            if changed then
                if shown and shown ~= "" then
                    sub:SetFormattedText("<%s>", shown)
                    return true
                end
                sub:SetText("")
                return false
            end
        end
    end
    return GamePlates.WriteGuild(sub, unit)
end

local function guildLook()
    local n = 0
    for w in pairs(waits) do
        n = n + 1
        waiting[n] = w
    end
    local more = false
    for i = 1, n do
        local w = waiting[i]
        waiting[i] = nil
        local left = waits[w]
        if not w.unit or w.serial ~= w.guildAsked or w.kind ~= "player" or w.subShown
            or not Core.Option("plateFriendlyGuild") then
            waits[w] = nil
        else
            w.subShown = writePlayerGuild(w.sub, w.unit)
            w.sub:SetShown(w.subShown)
            if w.subShown or left <= 1 then
                waits[w] = nil
            else
                waits[w] = left - 1
                more = true
            end
        end
    end
    if more then Core.After(1, "PlateLooks.guild", guildLook) end
end

function PlateLooks.FriendSub(w)
    local sub, shown = w.sub, false
    w.subOpen = false
    if w.kind == "player" then
        if Core.Option("plateFriendlyGuild") then
            local Privacy = ns.Privacy
            local hideGuild = Privacy and Privacy.Active and Privacy.Active("plates")
                and Privacy.SecondaryMode and Privacy.SecondaryMode() == "hide"
            if hideGuild then
                if waits[w] ~= nil then
                    waits[w] = nil
                    if not next(waits) then Core.Cancel("PlateLooks.guild") end
                end
            else
                shown = writePlayerGuild(sub, w.unit)
                if shown then
                    if waits[w] ~= nil then
                        waits[w] = nil
                        if not next(waits) then Core.Cancel("PlateLooks.guild") end
                    end
                elseif w.guildAsked ~= w.serial then
                    waits[w], w.guildAsked = GUILD_LOOKS, w.serial
                    if not Core.Waiting("PlateLooks.guild") then Core.After(1, "PlateLooks.guild", guildLook) end
                end
            end
        end
    else
        local title, read = GamePlates.Title(w.unit)
        if title then
            if w.kind == "pet" then
                local Privacy = ns.Privacy
                if Privacy and Privacy.Active and Privacy.Active("plates") then
                    local subText, changed = Privacy.TransformSecondary(w.unit, title, "plates", true)
                    if changed then title = subText ~= "" and subText or nil end
                end
            end
            if title then
                sub:SetFormattedText("<%s>", title)
                shown = true
            end
        elseif not read then
            w.subOpen = true
        end
    end
    if not shown then sub:SetText("") end
    w.subShown = shown
    sub:SetShown(shown)
end

function PlateLooks.FriendName(w)
    local unit, name, bar = w.unit, w.name, w.health
    local plainName = Game.Name(unit)
    local prefix
    if w.kind == "player" then
        local gf = rawget(_G, "BayzUI_GroupFinder")
        if type(gf) == "table" and type(gf.GetPlayerNote) == "function" then
            local note = plainName and gf.GetPlayerNote(plainName) or nil
            if type(note) == "table" then
                prefix = note.kind == "ignore" and "|cffff4444[!]|r " or "|cffffc244[!]|r "
            end
        end
    end
    local Privacy = ns.Privacy
    local maskedName, masked = nil, false
    if w.kind ~= "npc" and Privacy and Privacy.Active and Privacy.Active("plates") then
        maskedName, masked = Privacy.TransformPrimary(unit, plainName, "plates", w.kind == "pet")
    end
    local written
    if masked then
        if maskedName == "" then
            name:SetText("")
        elseif prefix then
            name:SetFormattedText("%s%s", prefix, maskedName)
        else
            name:SetText(maskedName)
        end
        written = true
    else
        written = Game.WriteName(name, unit, prefix)
    end
    local barToo = Core.Option("friendlyPlates") == "bar"
    local classPending = false
    if w.kind == "player" then
        if Game.ClassColor(name, "SetTextColor", unit) then
            if barToo then Game.ClassColor(bar, "SetStatusBarColor", unit) end
        else
            classPending = true
            name:SetTextColor(1, 1, 1)
            if barToo then bar:SetStatusBarColor(1, 1, 1) end
        end
    elseif Game.ReactionColor(name, "SetTextColor", unit) then
        if barToo then Game.ReactionColor(bar, "SetStatusBarColor", unit) end
    else
        name:SetTextColor(0.3, 0.9, 0.3)
        if barToo then bar:SetStatusBarColor(0.3, 0.9, 0.3) end
    end
    local blank = (not written) or (not masked and plainName == "")
    w.nameBlank = blank
    local pending = blank or classPending or (not (masked and maskedName == "") and isUnknownName(plainName))
    markNamePending(w, pending)
end

function PlateLooks.FriendHealth(w)
    if Core.Option("friendlyPlates") == "bar" then Game.FillHealth(w.health, w.unit) end
end

local function friendLook(w)
    PlateLooks.FriendIcon(w)
    PlateLooks.FriendName(w)
    PlateLooks.FriendSub(w)
end

nameLook = function()
    local n = 0
    for w in pairs(nameWaits) do
        n = n + 1
        nameWaiting[n] = w
    end
    local more = false
    for i = 1, n do
        local w = nameWaiting[i]
        nameWaiting[i] = nil
        local left = nameWaits[w]
        if not left or not w.unit or Game.Exists(w.unit) == false
            or (w.serial ~= nil and w.serial ~= w.nameAsked) then
            nameWaits[w] = nil
        else
            w.nameRetries = (w.nameRetries or 0) + 1
            if w.kind then
                friendLook(w)
            else
                PlateLooks.EnemyName(w)
                PlateLooks.EnemyColor(w)
            end
            if not w.namePending or left <= 1 then
                nameWaits[w] = nil
            else
                nameWaits[w] = left - 1
                more = true
            end
        end
    end
    if more and not Core.Waiting("PlateLooks.name") then
        Core.After(NAME_PERIOD, "PlateLooks.name", nameLook)
    end
end

function PlateLooks.Friend(w)
    friendLook(w)
    PlateLooks.FriendRole(w)
    PlateLooks.FriendHealth(w)
    PlateLooks.RaidMark(w)
end

local FRIEND = {
    UNIT_NAME_UPDATE = friendLook, UNIT_HEALTH = PlateLooks.FriendHealth, UNIT_MAXHEALTH = PlateLooks.FriendHealth,
}
PlateLooks.FRIEND_EVENTS = { "UNIT_NAME_UPDATE", "UNIT_FACTION" }
PlateLooks.FRIEND_BAR_EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH" }

function PlateLooks.FriendEvent(w, event)
    local paint = FRIEND[event]
    if paint and w.unit then paint(w) end
end

function PlateLooks.Clear(w)
    if w.cast then w.cast:SetUnit(nil) end
    if w.row then w.row:SetUnit(nil) end
    w.colorKey = nil
    w.namePending, w.nameBlank, w.nameRetries, w.nameAsked = nil, nil, nil, nil
    if waits[w] ~= nil then
        waits[w] = nil
        if not next(waits) then Core.Cancel("PlateLooks.guild") end
    end
    if nameWaits[w] ~= nil then
        nameWaits[w] = nil
        if not next(nameWaits) then Core.Cancel("PlateLooks.name") end
    end
end
