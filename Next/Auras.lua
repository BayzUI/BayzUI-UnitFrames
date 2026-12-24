local ADDON, ns = ...

local type, pairs, next, tostring, setmetatable = type, pairs, next, tostring, setmetatable
local floor = math.floor

local Core, View, Skeleton, Game, GameAuras = ns.Core, ns.View, ns.Skeleton, ns.Game, ns.GameAuras
local has = Game.has

local Auras = Core.Module("Auras", {})

local COLUMNS, GAP, GROUP_MAX, BIG = 8, 3, 16, 1.4
local ROW_STRATA = "LOW"
local ROW_OFFSET = { player = 26, target = 4, focus = 4 }

local PARTY_DEBUFF, PARTY_DEBUFF_GAP, PARTY_DEBUFFS = 20, 1, 4
local PARTY_DEBUFF_SIDE, PARTY_DEBUFF_ABOVE = 4, 3
local PARTY_BUFF, PARTY_MY_BUFF, PARTY_BUFF_GAP, PARTY_BUFFS, PARTY_BUFF_UNDER = 16, 18, 2, 4, 3
local PARTY_BUFF_LINE = Core.SIZES.party.w + 0.4

local RAID_DEBUFF, RAID_BUFF, RAID_GAP, RAID_ICONS, RAID_INSET = 12, 11, 1, 3, 2
local RAID_LEVEL = 7

local PLATE_DEBUFF, PLATE_GAP, PLATE_DEBUFFS = 18, 2, 5

local BORDER = { 0.20, 0.25, 0.30 }
local NUMBERS_FROM = 24
local EDGE = 2
local HIT_LEVEL = 6

local NOT_DEBUFFS = { [13819] = true, [13820] = true, [1279399] = true, [1279400] = true, [23214] = true, [23215] = true }

local DISPEL_FILTERS = { "HARMFUL|RAID_PLAYER_DISPELLABLE", "HARMFUL|RAID" }
local PLATE_FILTERS = { "HARMFUL|INCLUDE_NAME_PLATE_ONLY|PLAYER", "HARMFUL|PLAYER" }

local MY_HEALS = {

    [139] = true, [890] = true, [6074] = true, [6075] = true, [6076] = true, [6077] = true, [6078] = true,
    [8362] = true, [10927] = true, [10928] = true, [10929] = true, [11640] = true, [22168] = true, [23895] = true,
    [25058] = true, [25315] = true, [27606] = true, [28807] = true, [425268] = true, [425269] = true,
    [425270] = true, [425271] = true, [425272] = true, [425273] = true, [425274] = true, [425275] = true,
    [425276] = true, [425277] = true, [438341] = true, [450658] = true, [1232734] = true, [1236151] = true,
    [1289450] = true,

    [17] = true, [592] = true, [600] = true, [3747] = true, [6065] = true, [6066] = true, [10898] = true,
    [10899] = true, [10900] = true, [10901] = true, [11647] = true, [11835] = true, [11974] = true, [17139] = true,
    [20697] = true, [22187] = true, [27607] = true, [437930] = true, [1226566] = true, [1236154] = true,

    [552] = true,

    [10060] = true,

    [6346] = true, [459699] = true,

    [14892] = true, [14893] = true,

    [41637] = true, [401859] = true, [401863] = true, [401877] = true, [401880] = true, [401882] = true,
    [402832] = true, [1240826] = true, [1240827] = true, [1240848] = true, [1240849] = true, [1240918] = true,
    [1240919] = true, [1313379] = true, [1313381] = true,

    [774] = true, [1058] = true, [1430] = true, [2090] = true, [2091] = true, [3627] = true, [8070] = true,
    [8910] = true, [9839] = true, [9840] = true, [9841] = true, [9842] = true, [9843] = true, [12160] = true,
    [15981] = true, [20664] = true, [20701] = true, [25299] = true, [25972] = true, [27532] = true, [28716] = true,
    [28722] = true, [28723] = true, [28724] = true, [417057] = true, [417058] = true, [417059] = true,
    [417060] = true, [417061] = true, [417062] = true, [417063] = true, [417064] = true, [417065] = true,
    [417066] = true, [417068] = true, [1219706] = true, [1219707] = true, [1219708] = true, [1236307] = true,
    [1242979] = true, [1280564] = true, [1308568] = true, [1310499] = true, [1310502] = true, [1317516] = true,

    [8936] = true, [8938] = true, [8939] = true, [8940] = true, [8941] = true, [9750] = true, [9856] = true,
    [9857] = true, [9858] = true, [16561] = true, [20665] = true, [22373] = true, [22695] = true, [27637] = true,
    [28744] = true, [436937] = true, [436938] = true, [436939] = true, [436940] = true, [436942] = true,
    [436943] = true, [436944] = true, [436945] = true, [436946] = true, [1306482] = true,

    [2893] = true, [14253] = true,

    [740] = true, [8918] = true, [8920] = true, [9862] = true, [9863] = true, [21791] = true, [25817] = true,
    [367070] = true, [461718] = true, [1253568] = true, [1280634] = true, [1324542] = true,

    [29166] = true, [456195] = true,

    [408124] = true, [408245] = true, [408246] = true, [409824] = true,

    [408120] = true, [409810] = true, [1238214] = true, [1238215] = true,

    [29206] = true,

    [16177] = true,

    [379] = true, [974] = true, [408514] = true, [408519] = true, [409947] = true,

    [22419] = true, [405168] = true, [405194] = true, [405321] = true, [405324] = true, [408521] = true,
    [409954] = true, [1239242] = true, [1239243] = true,

    [1022] = true, [5599] = true, [10278] = true, [442948] = true,

    [1044] = true,

    [6940] = true, [20729] = true,

    [409906] = true,
}

local RETRY = "BayzUIUF.auras.retry"
local WATCH = "BayzUIUF.auras.watch"
local GONE = "BayzUIUF.auras.gone"
local PLACE = "BayzUIUF.auras.place"
local pending, listening, list = {}, false, {}
local watched, watching, clock, odd = {}, 0, nil, false
local rows = setmetatable({}, { __mode = "k" })

local retry, gone

local function listen()
    local some = next(pending) ~= nil
    if some and Core.InCombat() then Core.AfterCombat(RETRY, retry) end
    if some == listening then return end
    listening = some
    if some then
        Core.On("PLAYER_REGEN_ENABLED", retry)
        Core.On("PLAYER_ENTERING_WORLD", retry)
        Core.On("ZONE_CHANGED_NEW_AREA", retry)
        Core.On("ENCOUNTER_END", retry)
    else
        Core.Off("PLAYER_REGEN_ENABLED", retry)
        Core.Off("PLAYER_ENTERING_WORLD", retry)
        Core.Off("ZONE_CHANGED_NEW_AREA", retry)
        Core.Off("ENCOUNTER_END", retry)
    end
end

local function wait(slot)
    pending[slot] = true
    listen()
end

local function later(slot, frame, mode)
    local left = slot.mice
    if not left then
        left = {}
        slot.mice = left
    end
    left[#left + 1] = frame
    left[#left + 1] = mode
    wait(slot)
end

local function mouse(slot, frame, mode)
    if GameAuras.Mouse(frame, mode) or not Core.InCombat() then return end
    later(slot, frame, mode)
end

local function mice(slot)
    local left = slot.mice
    slot.mice = nil
    local locked = GameAuras.Restricted() ~= false
    for i = 1, #left, 2 do
        local frame, mode = left[i], left[i + 1]
        if locked and mode ~= "hit" then
            later(slot, frame, mode)
        else
            mouse(slot, frame, mode)
        end
    end
end

local function dress(slot, key, button, debuff)
    local size = slot.sizes[key] or PARTY_DEBUFF
    button:SetSize(size, size)
    local base = button:CreateTexture(nil, "BACKGROUND", nil, -1)
    base:SetAllPoints(button)
    base:SetColorTexture(BORDER[1], BORDER[2], BORDER[3], 1)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local cooldown = View.Frame(button, "Cooldown", "CooldownFrameTemplate")
    cooldown:SetAllPoints(icon)
    cooldown:SetDrawEdge(false)
    cooldown:SetHideCountdownNumbers(size < NUMBERS_FROM)
    local host = View.Frame(button)
    host:SetAllPoints(button)
    host:SetFrameLevel(cooldown:GetFrameLevel() + 2)
    local count = host:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 1, 0)
    local tint
    if debuff then
        tint = button:CreateTexture(nil, "BACKGROUND", nil, 0)
        tint:SetAllPoints(button)
        tint:SetColorTexture(1, 1, 1, 1)
        tint:Hide()
    end
    local icons = slot.icons
    icons[#icons + 1] = { button = button, cooldown = cooldown, key = key, size = size }
    return icon, cooldown, count, tint
end

local function rowStyle(slot, key, debuff)
    return function(button)
        local icon, cooldown, count, tint = dress(slot, key, button, debuff)
        button:SetFrameStrata(ROW_STRATA)
        mouse(slot, button, "tip")
        GameAuras.Wire(button, icon, cooldown, count, tint)
    end
end

local function lend(slot, hit)
    if Skeleton.Carry(hit, slot.carried) then return end
    slot.owes = true
    wait(slot)
end

local function lendAll(slot)
    slot.owes = nil
    local hits = slot.hits
    for i = 1, #hits do lend(slot, hits[i]) end
end

local function memberStyle(slot, key, debuff)
    return function(button)
        local icon, cooldown, count, tint = dress(slot, key, button, debuff)
        mouse(slot, button, "pass")
        local hit = View.Frame(button)
        hit:SetAllPoints(button)
        local level = GameAuras.Level(button)
        if level then hit:SetFrameLevel(level + HIT_LEVEL) end
        mouse(slot, hit, "hit")
        local hits = slot.hits
        hits[#hits + 1] = hit
        if slot.carried then lend(slot, hit) end
        GameAuras.Wire(button, icon, cooldown, count, tint)
    end
end

local function plateStyle(slot, key)
    return function(button)
        local icon, cooldown, count, tint = dress(slot, key, button, true)
        mouse(slot, button, "off")
        GameAuras.Wire(button, icon, cooldown, count, tint)
    end
end

local function healthBar(view)
    local health = view.parts.health
    return (health and health.bar) or view.content
end

local EDGE_LEVEL = 4
local function edgeStyle(slot, index)
    return function(button)
        local bar = healthBar(slot.view)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
        button:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
        local level = GameAuras.Level(bar)
        if level then button:SetFrameLevel(level + EDGE_LEVEL) end
        mouse(slot, button, "off")
        local color = GameAuras.DISPEL_COLOR[GameAuras.DISPEL[index]]
        local sub = 8 - index
        local function line(point, other, wide, high)
            local texture = button:CreateTexture(nil, "OVERLAY", nil, sub)
            texture:SetColorTexture(color[1], color[2], color[3], 1)
            texture:SetPoint(point, button, point, 0, 0)
            texture:SetPoint(other, button, other, 0, 0)
            if wide then texture:SetWidth(wide) else texture:SetHeight(high) end
        end
        line("TOPLEFT", "TOPRIGHT", nil, EDGE)
        line("BOTTOMLEFT", "BOTTOMRIGHT", nil, EDGE)
        line("TOPLEFT", "BOTTOMLEFT", EDGE, nil)
        line("TOPRIGHT", "BOTTOMRIGHT", EDGE, nil)
    end
end

local function newSlot(view, name, holder, def)
    local slot = {
        view = view, name = name, holder = holder, def = def,
        on = false, far = false, stale = true, made = 0,
        plan = {}, applied = {}, sizes = {}, icons = {}, hits = {},
    }
    for i = 1, #def.groups do slot.plan[def.groups[i].key] = {} end
    return slot
end

local function set(group, filter, count, size, newLine)
    group.filter, group.count, group.size, group.newLine = filter, count, size, newLine and true or false
end

local function addPlanned(slot, container, styleOf)
    local def = slot.def
    for i = 1, #def.groups do
        local group = def.groups[i]
        local key = group.key
        local want = slot.plan[key]
        slot.sizes[key] = want.size
        local filter = GameAuras.AddGroup(container, key, want.filter, {
            size = want.size, gap = def.gap, count = want.count, newLine = want.newLine,
            style = styleOf(slot, key, group.debuff), exclude = group.debuff and NOT_DEBUFFS or nil,
        })
        if filter then
            slot.applied[key] = { filter = filter, count = want.count, size = want.size, newLine = want.newLine }
        end
    end
end

local function addFixed(slot, container, key, filters, look)
    slot.sizes[key] = look.size
    local filter = GameAuras.AddGroup(container, key, filters, look)
    if filter then slot.applied[key] = { filter = filter, count = look.count, size = look.size, newLine = false } end
    return filter
end

local function sign(def, line, state)
    local out = tostring(line)
    for i = 1, #def.groups do
        local group = state[def.groups[i].key]
        if group then
            out = out .. ";" .. group.filter .. "," .. group.count .. "," .. group.size .. "," .. (group.newLine and 1 or 0)
        end
    end
    return out
end

local function create(slot)
    if slot.container or slot.never then return end
    local def = slot.def
    if def.needs and not has[def.needs] and GameAuras.Supported() == true then
        slot.never = true
        return
    end
    local container, why = GameAuras.NewContainer(slot.holder)
    if not container then
        if why == "combat" then
            wait(slot)
        else
            slot.never = true

            if GameAuras.Supported() == false then Core.Next(GONE, gone) end
        end
        return
    end
    slot.container, slot.made = container, slot.made + 1
    slot.unit, slot.stale = nil, true
    container:SetSize(1, 1)
    def.plan(slot, slot.plan)
    slot.line, slot.sig = slot.plan.line, sign(def, slot.plan.line, slot.plan)
    def.make(slot, container)
end

local function setUnit(slot, token)
    slot.want = token
    local container = slot.container
    if not container then return end
    if slot.unit ~= token then
        if GameAuras.SetUnit(container, token) then
            slot.unit, slot.stale = token, false
            if token then GameAuras.Read(container) end
        else
            wait(slot)
        end
    elseif slot.stale and token then
        if GameAuras.Read(container) then slot.stale = false end
    end
end

local function carry(slot, token)
    if slot.carried == token then return end
    slot.carried = token
    lendAll(slot)
end

local function resize(slot)
    local icons, sizes, waits = slot.icons, slot.sizes, false
    for i = 1, #icons do
        local icon = icons[i]
        local size = sizes[icon.key]
        if size and icon.size ~= size then
            local done = GameAuras.Resize(icon.button, size)
            if done then
                icon.size = size
                icon.cooldown:SetHideCountdownNumbers(size < NUMBERS_FROM)
            elseif done == nil then
                waits = true
            end
        end
    end
    if waits then wait(slot) end
end

local function rebuild(slot)
    if slot.never then return false end
    local def = slot.def
    local want = sign(def, slot.plan.line, slot.plan)
    if want == slot.sig then return false end
    local kept = slot.kept
    if not kept then
        kept = {}
        slot.kept = kept
    end
    local mine = { container = slot.container, applied = slot.applied, icons = slot.icons, line = slot.line, sig = slot.sig }
    local other = kept[want]
    if other then
        kept[want] = nil
        slot.container, slot.applied, slot.icons, slot.line, slot.sig = other.container, other.applied, other.icons,
            other.line, other.sig
    else
        slot.container, slot.applied, slot.icons, slot.line = nil, {}, {}, nil
        create(slot)
        if not slot.container then
            slot.container, slot.applied, slot.icons, slot.line, slot.sig = mine.container, mine.applied, mine.icons,
                mine.line, mine.sig
            return false
        end
    end
    kept[mine.sig] = mine
    GameAuras.SetUnit(mine.container, nil)
    mine.container:Hide()
    slot.container:Show()
    slot.unit, slot.stale = nil, true
    setUnit(slot, slot.want)
    return true
end

local function apply(slot)
    local def, plan = slot.def, slot.plan
    def.plan(slot, plan)
    local container = slot.container
    if not container then return end
    local applied, changed, failed = slot.applied, false, false
    if plan.line and plan.line ~= slot.line then
        if GameAuras.SetLine(container, plan.line) then slot.line, changed = plan.line, true else failed = true end
    end
    for i = 1, #def.groups do
        local key = def.groups[i].key
        local want, have = plan[key], applied[key]
        if have then
            if want.filter ~= have.filter then
                if GameAuras.SetFilter(container, key, want.filter) then
                    have.filter, changed = want.filter, true
                else
                    failed = true
                end
            end
            if want.size ~= have.size or want.newLine ~= have.newLine then
                if GameAuras.SetLayout(container, key, want.size, def.gap, want.newLine) then
                    have.size, have.newLine, changed = want.size, want.newLine, true
                else
                    failed = true
                end
            end
            if want.count ~= have.count then
                if GameAuras.SetCount(container, key, want.count) then
                    have.count, changed = want.count, true
                else
                    failed = true
                end
            end
            slot.sizes[key] = have.size
        end
    end
    if failed then
        if Core.InCombat() then
            wait(slot)
        elseif rebuild(slot) then
            return
        end
    end
    resize(slot)
    if changed then
        if slot.unit then GameAuras.Read(container) else slot.stale = true end
    end
end

local function settle(slot)
    if not slot.container then
        if slot.on and slot.want then create(slot) end
        if not slot.container then return end
    else
        apply(slot)
    end
    if slot.mice then mice(slot) end
    if slot.owes then lendAll(slot) end
    setUnit(slot, slot.want)
end

retry = function()
    local n = 0
    for slot in pairs(pending) do
        n = n + 1
        list[n] = slot
    end
    for i = 1, n do
        local slot = list[i]
        list[i] = nil
        pending[slot] = nil
        settle(slot)
    end
    listen()
end

local function nothing() end

local ROW = { gap = GAP, groups = {
    { key = "myDebuffs", debuff = true }, { key = "debuffs", debuff = true }, { key = "myBuffs" }, { key = "buffs" },
} }

function ROW.on(view)
    if view.key == "player" then return Core.Option("playerAuras") == true end
    return Core.Option("targetAuras") == true
end

function ROW.plan(slot, plan)
    local view = slot.view
    local width = Core.FrameSize(view.kind)
    local size = floor((width - (COLUMNS - 1) * GAP) / COLUMNS)
    local big = floor(size * BIG + 0.5)
    plan.line = COLUMNS * size + (COLUMNS - 1) * GAP + 0.4
    local shape = "plain"
    if view.key ~= "player" and Core.Option("bigMyAuras") then
        shape = Core.Option("onlyMyDebuffs") and "bigOnlyMine" or "big"
    end
    local near = slot.far ~= true
    if shape == "big" then
        set(plan.myDebuffs, "HARMFUL|PLAYER", near and GROUP_MAX or 0, big, false)
        set(plan.debuffs, "HARMFUL|!PLAYER", GROUP_MAX, size, true)
        set(plan.myBuffs, "HELPFUL|PLAYER", near and GROUP_MAX or 0, big, true)
        set(plan.buffs, "HELPFUL|!PLAYER", GROUP_MAX, size, true)
    elseif shape == "bigOnlyMine" then
        set(plan.myDebuffs, "HARMFUL|PLAYER", GROUP_MAX, big, false)
        set(plan.debuffs, "HARMFUL|!PLAYER", 0, size, false)
        set(plan.myBuffs, "HELPFUL|PLAYER", near and GROUP_MAX or 0, big, true)
        set(plan.buffs, "HELPFUL|!PLAYER", GROUP_MAX, size, true)
    else
        local mine = view.key ~= "player" and Core.Option("onlyMyDebuffs")
        set(plan.myDebuffs, "HARMFUL|PLAYER", 0, big, false)
        set(plan.debuffs, mine and "HARMFUL|PLAYER" or "HARMFUL", GROUP_MAX, size, false)
        set(plan.myBuffs, "HELPFUL|PLAYER", 0, big, false)
        set(plan.buffs, "HELPFUL", GROUP_MAX, size, true)
    end
    slot.pairs = shape ~= "plain"
end

function ROW.make(slot, container)
    local view = slot.view
    container:SetPoint("TOPLEFT", view.content, "BOTTOMLEFT", 0, -ROW_OFFSET[view.key])
    container:SetFrameStrata(ROW_STRATA)
    GameAuras.Flow(container, "TOPLEFT", "Right", "Down", slot.plan.line)
    addPlanned(slot, container, rowStyle)
end

local function debuffsOn(view)
    return Core.Option(view.kind == "raid" and "raidDebuffs" or "partyDebuffs") == true
end

local function makeDebuffs(slot, container, size, gap, count)
    container:SetPoint("TOPLEFT", slot.holder, "TOPLEFT", 0, 0)
    GameAuras.Flow(container, "TOPLEFT", "Right", "Down", count * size + (count - 1) * gap + 0.4)
    local look = { size = size, gap = gap, count = count, exclude = NOT_DEBUFFS, style = memberStyle(slot, "debuffs", true) }
    if addFixed(slot, container, "debuffs", "HARMFUL", look) then GameAuras.Sort(container, "debuffs", "debuffs") end
end

local PARTY_DEBUFFS_DEF = { groups = {}, on = debuffsOn, plan = nothing }

function PARTY_DEBUFFS_DEF.make(slot, container)
    makeDebuffs(slot, container, PARTY_DEBUFF, PARTY_DEBUFF_GAP, PARTY_DEBUFFS)
end

local function placeAgain() View.Reconsider("auras") end
local function placeLater(known)
    if known == nil or not Core.InCombat() then return false end
    Core.AfterCombat(PLACE, placeAgain)
    return true
end

function PARTY_DEBUFFS_DEF.place(slot)
    local horizontal = Core.Option("partyHorizontal") == true
    if slot.horizontal == horizontal or placeLater(slot.horizontal) then return end
    slot.horizontal = horizontal
    local clip, content = slot.holder, slot.view.content
    clip:ClearAllPoints()
    if horizontal then
        clip:SetPoint("BOTTOMLEFT", content, "TOPLEFT", 0, PARTY_DEBUFF_ABOVE)
    else
        clip:SetPoint("LEFT", content, "RIGHT", PARTY_DEBUFF_SIDE, 0)
    end
end

local RAID_DEBUFFS_DEF = { groups = {}, on = debuffsOn, plan = nothing }

function RAID_DEBUFFS_DEF.make(slot, container)
    makeDebuffs(slot, container, RAID_DEBUFF, RAID_GAP, RAID_ICONS)
end

local EDGE_DEF = { groups = {}, on = debuffsOn, plan = nothing, needs = "auraSlots" }

function EDGE_DEF.make(slot, container)
    container:SetPoint("TOPLEFT", slot.view.content, "TOPLEFT", 0, 0)
    local types, filter = GameAuras.DISPEL, nil
    for i = 1, #types do
        local key = types[i]:lower()
        if filter then
            GameAuras.AddSlot(container, key, filter, types[i], edgeStyle(slot, i))
        else
            for f = 1, #DISPEL_FILTERS do
                if GameAuras.AddSlot(container, key, DISPEL_FILTERS[f], types[i], edgeStyle(slot, i)) then
                    filter = DISPEL_FILTERS[f]
                    break
                end
            end
            if not filter then return end
        end
        slot.applied[key] = { filter = filter, count = 1, size = 0, newLine = false }
    end
end

local PARTY_BUFFS_DEF = { gap = PARTY_BUFF_GAP, groups = { { key = "myBuffs" }, { key = "buffs" } } }

function PARTY_BUFFS_DEF.on() return Core.Option("partyBuffs") == true end

function PARTY_BUFFS_DEF.plan(slot, plan)
    local big = Core.Option("bigMyAuras") == true
    set(plan.myBuffs, "HELPFUL|PLAYER", (big and slot.far ~= true) and 2 * PARTY_BUFFS or 0, PARTY_MY_BUFF, false)
    set(plan.buffs, big and "HELPFUL|!PLAYER" or "HELPFUL", big and 2 * PARTY_BUFFS or PARTY_BUFFS, PARTY_BUFF, false)
    plan.line = PARTY_BUFF_LINE
    slot.pairs = big
end

function PARTY_BUFFS_DEF.make(slot, container)
    container:SetPoint("TOPLEFT", slot.holder, "TOPLEFT", 0, 0)
    GameAuras.Flow(container, "TOPLEFT", "Right", "Down", slot.plan.line)
    addPlanned(slot, container, memberStyle)
end

function PARTY_BUFFS_DEF.place(slot)
    local height = Core.Option("bigMyAuras") and (2 * PARTY_MY_BUFF + PARTY_BUFF_GAP) or PARTY_BUFF
    if slot.height == height or placeLater(slot.height) then return end
    slot.height = height
    slot.holder:SetHeight(height)
end

local RAID_MINE_DEF = { groups = {}, plan = nothing }

function RAID_MINE_DEF.on() return Core.Option("raidBuffs") == true end

function RAID_MINE_DEF.make(slot, container)
    local line = RAID_ICONS * RAID_BUFF + (RAID_ICONS - 1) * RAID_GAP + 0.4
    if has.auraFlowLeft then
        container:SetPoint("TOPRIGHT", slot.holder, "TOPRIGHT", 0, 0)
        GameAuras.Flow(container, "TOPRIGHT", "Left", "Down", line)
    else
        container:SetPoint("TOPLEFT", slot.holder, "TOPLEFT", 0, 0)
        GameAuras.Flow(container, "TOPLEFT", "Right", "Down", line)
    end

    local look = { size = RAID_BUFF, gap = RAID_GAP, count = RAID_ICONS, style = memberStyle(slot, "fight", false),
        exclude = MY_HEALS }
    addFixed(slot, container, "fight", "HELPFUL|PLAYER|RAID_IN_COMBAT", look)

    look.style, look.exclude, look.include, look.listed = memberStyle(slot, "listed", false), nil, MY_HEALS, true
    addFixed(slot, container, "listed", "HELPFUL|PLAYER", look)
end

local PLATE = { groups = {}, plan = nothing }

function PLATE.make(slot, container)
    container:SetPoint("BOTTOM", slot.holder, "BOTTOM", 0, 0)
    GameAuras.Flow(container, "BOTTOMLEFT", "Right", has.auraFlowUp and "Up" or "Down")
    addFixed(slot, container, "debuffs", PLATE_FILTERS,
        { size = PLATE_DEBUFF, gap = PLATE_GAP, count = PLATE_DEBUFFS, style = plateStyle(slot, "debuffs") })
end

local function sight(view, my)
    local slots, far = my.slots, nil
    for i = 1, #slots do
        local slot = slots[i]
        if slot.pairs and slot.on then
            if far == nil then far = GameAuras.InSight(view.token) == false end
            if far ~= slot.far then
                slot.far = far
                apply(slot)
            end
        end
    end
end

local function audit(my)
    local slots = my.slots
    for i = 1, #slots do
        local slot = slots[i]
        local container = slot.container
        if container then
            local now = GameAuras.Unit(container)
            if now and now ~= (slot.unit or "none") then
                slot.unit = false
                setUnit(slot, slot.want)
            end
        end
    end
end

local function tick()
    odd = not odd
    for view in pairs(watched) do
        local my = view.parts.auras
        if view.shown and view.token and not view.sample then
            sight(view, my)
            if odd and view.group then audit(my) end
        end
    end
end

local function watch(view, my)
    local want = false
    if my.used and view.shown and view.token and not view.sample then
        if view.group then
            want = true
        else
            local row = my.slots[1]
            want = row ~= nil and row.on and row.pairs == true
        end
    end
    if want == (watched[view] == true) then return end
    if want then
        watched[view] = true
        watching = watching + 1
        if watching == 1 then
            clock = clock or Core.Clock(WATCH, 0.5, tick)
            clock:Start()
        end
    else
        watched[view] = nil
        watching = watching - 1
        if watching == 0 and clock then clock:Stop() end
    end
end

local function follow(view, my, make)
    local token = (my.used and not view.sample and view.token) or nil
    local slots = my.slots
    for i = 1, #slots do
        local slot = slots[i]
        local unit = slot.on and token or nil
        if unit and make and not slot.container then create(slot) end
        carry(slot, unit)
        setUnit(slot, unit)
    end
end

local function clipFrame(parent, width, height)
    local clip = View.Frame(parent)
    clip:SetSize(width, height)
    clip:SetClipsChildren(true)
    return clip
end

local function build(view, content)
    local my = view.parts.auras
    local slots = {}
    my.slots, my.used = slots, false
    if ROW_OFFSET[view.key] then
        local holder = View.Frame(content)
        holder:SetAllPoints(content)
        slots[1] = newSlot(view, "row", holder, ROW)
    elseif view.kind == "party" and not view.pet then
        local debuffs = clipFrame(content, PARTY_DEBUFFS * (PARTY_DEBUFF + PARTY_DEBUFF_GAP), PARTY_DEBUFF)
        local edge = View.Frame(content)
        edge:SetAllPoints(content)
        local buffs = clipFrame(content, Core.SIZES.party.w, PARTY_BUFF)
        buffs:SetPoint("TOPLEFT", content, "BOTTOMLEFT", 0, -PARTY_BUFF_UNDER)
        slots[1] = newSlot(view, "debuffs", debuffs, PARTY_DEBUFFS_DEF)
        slots[2] = newSlot(view, "edge", edge, EDGE_DEF)
        slots[3] = newSlot(view, "buffs", buffs, PARTY_BUFFS_DEF)
    elseif view.kind == "raid" and not view.pet then
        local bar, level = healthBar(view), content:GetFrameLevel() + RAID_LEVEL
        local debuffs = clipFrame(content, RAID_ICONS * (RAID_DEBUFF + RAID_GAP), RAID_DEBUFF)
        debuffs:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", RAID_INSET, RAID_INSET)
        debuffs:SetFrameLevel(level)
        local edge = View.Frame(content)
        edge:SetAllPoints(content)
        local mine = clipFrame(content, RAID_ICONS * (RAID_BUFF + RAID_GAP), RAID_BUFF)
        mine:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -RAID_INSET, RAID_INSET)
        mine:SetFrameLevel(level)
        slots[1] = newSlot(view, "debuffs", debuffs, RAID_DEBUFFS_DEF)
        slots[2] = newSlot(view, "edge", edge, EDGE_DEF)
        slots[3] = newSlot(view, "mine", mine, RAID_MINE_DEF)
    end
    for i = 1, #slots do slots[i].holder:Hide() end
end

local function layout(view, used)
    local my = view.parts.auras
    my.used = used and true or false
    local slots = my.slots
    for i = 1, #slots do
        local slot = slots[i]
        local def = slot.def
        local on = my.used and def.on(view)
        slot.on = on
        if on then
            if def.place then def.place(slot) end
            apply(slot)
        end
        slot.holder:SetShown(on)
    end
    follow(view, my, false)
    watch(view, my)
end

local function paint(view, unit)
    local my = view.parts.auras
    local real = type(unit) == "string"
    if real then sight(view, my) end
    follow(view, my, real)
    watch(view, my)
end

local function drop(view)
    local my = view.parts.auras
    local slots = my.slots
    for i = 1, #slots do slots[i].stale = true end
    follow(view, my, false)
    watch(view, my)
end

local function hide(view)
    local my = view.parts.auras
    local slots = my.slots
    for i = 1, #slots do slots[i].stale = true end
    watch(view, my)
end

local function mend(view)
    local my = view.parts.auras
    follow(view, my, view.shown and view.token ~= nil and not view.sample)
    watch(view, my)
end

function Auras.Available()
    return GameAuras.Supported() ~= false
end

local function uses(view)
    if view.pet or not Auras.Available() then return false end
    if view.key == "player" then return Core.Option("playerAuras") == true end
    if ROW_OFFSET[view.key] then return Core.Option("targetAuras") == true end
    if view.kind == "party" then return Core.Option("partyDebuffs") == true or Core.Option("partyBuffs") == true end
    if view.kind == "raid" then return Core.Option("raidDebuffs") == true or Core.Option("raidBuffs") == true end
    return false
end

View.Part("auras", {
    order = 95,
    kinds = { big = true, focus = true, party = true, raid = true },
    uses = uses,
    build = build,
    layout = layout,
    paint = paint,
    drop = drop,
    hide = hide,
    mend = mend,
})

local function rowSetUnit(row, token)
    local slot = rows[row]
    if not slot then return end
    if type(token) ~= "string" then token = nil end
    if token and not slot.container then create(slot) end
    slot.stale = true
    setUnit(slot, token)
end

function Auras.NewRow(parent, def)
    if type(parent) ~= "table" or type(def) ~= "table" or def.shape ~= "plate" then return nil end
    local frame = View.Frame(parent)
    frame:SetSize(1, 1)
    local slot = newSlot(nil, "plate", frame, PLATE)
    slot.on = true
    local row = { frame = frame, SetUnit = rowSetUnit }
    rows[row] = slot
    if Auras.Available() then create(slot) end
    return row
end

local function facts(slot)
    local groups = {}
    for key, have in pairs(slot.applied) do
        groups[key] = { filter = have.filter, count = have.count, size = have.size }
    end
    local kept = 0
    if slot.kept then
        for _ in pairs(slot.kept) do kept = kept + 1 end
    end
    return {
        slot = slot.name, on = slot.on == true, unit = slot.unit or nil, far = slot.far == true,
        made = slot.container ~= nil, containers = slot.made, kept = kept, icons = #slot.icons, hits = #slot.hits,
        shown = GameAuras.Shown(slot.holder), visible = slot.container and GameAuras.Visible(slot.container) or false,
        groups = groups,
    }
end

function Auras.Facts(what)
    if type(what) ~= "table" then return nil end
    local slot = rows[what]
    if slot then return { facts(slot) } end
    local my = type(what.parts) == "table" and what.parts.auras or nil
    if type(my) ~= "table" or not my.slots then return nil end
    local out = {}
    for i = 1, #my.slots do out[i] = facts(my.slots[i]) end
    return out
end

local function rooms()
    local room = 0
    if Auras.Available() and Core.Option("partyBuffs") then
        room = (Core.Option("bigMyAuras") and (2 * PARTY_MY_BUFF + PARTY_BUFF_GAP) or PARTY_BUFF) + PARTY_BUFF_UNDER
    end
    Skeleton.Want("partyBuffRoom", room)
    Skeleton.Want("partyDebuffSide", PARTY_DEBUFF_SIDE + PARTY_DEBUFFS * (PARTY_DEBUFF + PARTY_DEBUFF_GAP))
    Skeleton.Want("partyDebuffAbove", PARTY_DEBUFF_ABOVE + PARTY_DEBUFF)
    Skeleton.Apply()
end

local function onOption(key)
    if key == "partyBuffs" or key == "bigMyAuras" then rooms() end
    View.Reconsider("auras")
end

gone = function()
    rooms()
    View.Reconsider("auras")
end

function Auras.Start()
    rooms()
    Core.OnOption({ "playerAuras", "targetAuras", "onlyMyDebuffs", "bigMyAuras", "partyBuffs", "partyDebuffs",
        "raidBuffs", "raidDebuffs", "partyHorizontal", "portraits" }, onOption)
end
