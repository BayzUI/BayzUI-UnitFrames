local ADDON, ns = ...

local type, pairs, rawget, pcall = type, pairs, rawget, pcall
local floor, ceil, find = math.floor, math.ceil, string.find

local Core = ns.Core
local FRAME_KEYS, KINDS, LAYOUT, PALETTE = Core.FRAME_KEYS, Core.KINDS, Core.LAYOUT, Core.PALETTE

local Arrange = {}

local Skeleton, View, Widgets, Text

local START_KEY, TEST_KEY, PLACE_KEY, CLOCK_KEY = "Arrange.start", "Arrange.test", "Arrange.place", "Arrange.life"
local CHOICES = { alone = true, party = true, raid = true }
local STRATA, LEVEL, MOVER_LEVEL = "MEDIUM", 60, 80
local PLAYER_VIEW = "preview.player"

local BAR = {
    { "choice", "alone", "previewAlone", 76 }, { "choice", "party", "party", 76 }, { "choice", "raid", "previewRaid", 88 },
    { "mode", "placement", "modePlacement", 86 }, { "mode", "test", "modeTest", 82 },
    { "util", "settings", "barSettings", 76 }, { "util", "ready", "barReady", 78 }, { "util", "reset", "barReset", 76 },
    { "close", false, "lock", 82 },
}
local BAR_TOP, BAR_PAD, BAR_GAP, BAR_SPLIT, BAR_EDGE, BUTTON_W, BUTTON_H = 30, 8, 6, 12, 8, 84, 22
local STEP = 0.05
local WHEEL = { "CTRL-MOUSEWHEELUP", "CTRL-MOUSEWHEELDOWN" }
local QUICK_BUTTON = "BayzUIUnitFramesQuickSize"

local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local PARTY_CLASS = { "WARRIOR", "PRIEST", "MAGE", "ROGUE", "HUNTER" }
local PARTY_ROLE = { "TANK", "HEALER", "DAMAGER", "DAMAGER", "DAMAGER" }
local RAID_TANK = { [1] = true, [10] = true }
local RAID_HEALER = { PRIEST = true, DRUID = true }
local RAID_MARK = { [10] = 1, [5] = 2 }
local PET_CLASSES = { HUNTER = true, WARLOCK = true }
local SINGLE = {
    player = { player = true, own = true },
    target = { attackable = true, classification = "elite", reaction = 2 },
    focus = { attackable = true, classification = "rare", reaction = 4 },
    targettarget = { player = true, class = "WARRIOR" },
}
local HEALTH = { 100, 86, 72, 94, 58, 77, 67, 81, 45, 90, 63, 52, 88 }
local POWER = { 100, 80, 35, 60, 90, 20, 70 }
local WAVE = { 100, 88, 74, 61, 47, 33, 26, 41, 56, 70, 83, 95 }
local LIFE = {
    party = { size = 5, health = 3, power = 4 },
    raid = { size = 40, health = 8, power = 10 },
}
local GROUPS = { "party", "raid" }
local READY_EVERY, READY_STAYS, READY_PARTS = 20, 8, 4

if ns.Text then
    ns.Text.Add({
        koKR = { previewAlone = "혼자", previewRaid = "공격대 40명", modePlacement = "배치", modeTest = "테스트",
                 barSettings = "설정", barReady = "출격 체크", barReset = "초기화" },
        enUS = { previewAlone = "Alone", previewRaid = "Raid 40", modePlacement = "Placement", modeTest = "Test",
                 barSettings = "Settings", barReady = "Pre-Pull", barReset = "Reset" },
        deDE = { previewAlone = "Allein", previewRaid = "Schlachtzug 40", modePlacement = "Anordnen", modeTest = "Test",
                 barSettings = "Optionen", barReady = "Pre-Pull", barReset = "Reset" },
        frFR = { previewAlone = "Seul", previewRaid = "Raid 40", modePlacement = "Placement", modeTest = "Test",
                 barSettings = "Options", barReady = "Pré-pull", barReset = "Réinit." },
        esES = { previewAlone = "Solo", previewRaid = "Banda 40", modePlacement = "Colocar", modeTest = "Prueba",
                 barSettings = "Opciones", barReady = "Pre-pull", barReset = "Reiniciar" },
        ruRU = { previewAlone = "Один", previewRaid = "Рейд 40", modePlacement = "Размещение", modeTest = "Тест",
                 barSettings = "Опции", barReady = "Чек-лист", barReset = "Сброс" },
        zhCN = { previewAlone = "单人", previewRaid = "团队 40 人", modePlacement = "布局", modeTest = "测试",
                 barSettings = "设置", barReady = "出击检查", barReset = "重置" },
        zhTW = { previewAlone = "單人", previewRaid = "團隊 40 人", modePlacement = "配置", modeTest = "測試",
                 barSettings = "設定", barReady = "出擊檢查", barReset = "重置" },
    })
end

local mode = "locked"
local choice = "party"
local tick = 0
local wantTest, switching = false, false
local clock
local previews = {}

local keyOf = {}
local samples, named, seatOf = {}, {}, {}
local onSample, onMode = {}, {}
local sizing
local dragging
local bar, barWidth
local barButtons, entryOf = {}, {}

local over
local moving
local wheel, hovering, guarding = false, false, false

local function isSecret(value)
    local fn = rawget(_G, "issecretvalue")
    return type(fn) == "function" and fn(value) == true
end

local function number(value)
    return not isSecret(value) and type(value) == "number" and value == value
end

local function within(value, low, high)
    if value > high then value = high end
    if value < low then value = low end
    return value
end

local function tooltip() return rawget(_G, "GameTooltip") end

local function closeTip(owner)
    local tip = tooltip()
    if not tip or not owner then return end
    local ok, ours = pcall(tip.IsOwned, tip, owner)
    if ok and ours then tip:Hide() end
end

local function moved(n, t, every)
    return floor((t + n) / every) - floor(n / every)
end

local function seat(group, n, t)
    local life = LIFE[group]
    local size = life.size
    local health, power
    local k = moved(n, t, life.health)
    if k == 0 then health = HEALTH[(n - 1) % #HEALTH + 1] else health = WAVE[(n + k) % #WAVE + 1] end
    k = moved(n + 3, t, life.power)
    if k == 0 then power = POWER[(n - 1) % #POWER + 1] else power = WAVE[(n * 5 + k) % #WAVE + 1] end
    local dead, ghost, offline, threat, ready
    local tenth, fifth = floor(t / 10), floor(t / 5)
    if group == "raid" then
        if n == (16 + 3 * tenth) % size + 1 then
            dead = true
        elseif n == (28 + 3 * tenth) % size + 1 then
            ghost = true
        elseif n == (37 + 3 * tenth) % size + 1 then
            offline = true
        end
        if n == (7 * fifth) % size + 1 then threat = 3 end
    else
        local phase = tenth % 4
        if n == 4 and phase == 1 then
            dead = true
        elseif n == 4 and phase == 2 then
            ghost = true
        elseif n == 3 and phase == 3 then
            offline = true
        end
        phase = fifth % 4
        if (n == 1 and (phase == 1 or phase == 3)) or (n == 3 and phase == 2) then threat = 3 end
    end
    if dead or ghost then health = 0 end
    if dead or ghost or offline then threat = nil end
    if t >= READY_EVERY then
        local step = t % READY_EVERY
        if step < READY_STAYS then
            if step < floor((n - 1) * READY_PARTS / size) + 1 then
                ready = "waiting"
            elseif n == (floor(t / READY_EVERY) * 11) % size + 1 then
                ready = "notready"
            else
                ready = "ready"
            end
        end
    end
    return health, power, dead, ghost, offline, threat, ready
end

local function settle(group, view, t)
    local sample = samples[view]
    local health, power, dead, ghost, offline, threat, ready = seat(group, seatOf[view], t)
    local changed = false
    if sample.dead ~= dead or sample.ghost ~= ghost or sample.offline ~= offline then
        sample.dead, sample.ghost, sample.offline = dead, ghost, offline
        View.Mark(view)
        changed = true
    end
    if sample.health ~= health then
        sample.health = health
        View.Mark(view, "health")
        changed = true
    end
    if sample.power ~= power then
        sample.power = power
        View.Mark(view, "power")
        View.Mark(view, "raidPower")
        changed = true
    end
    if sample.threat ~= threat then
        sample.threat = threat
        View.Mark(view, "threat")
        changed = true
    end
    if sample.ready ~= ready then
        sample.ready = ready
        View.Mark(view, "marks")
        changed = true
    end
    return changed
end

local function tell(view)
    for i = 1, #onSample do Core.Call(onSample[i], view, samples[view], mode) end
end

local function member(group, n, sub)
    local class, role
    if group == "party" then
        class, role = PARTY_CLASS[n], PARTY_ROLE[n]
    else
        class = CLASSES[(n - 1) % #CLASSES + 1]
        role = RAID_TANK[n] and "TANK" or (RAID_HEALER[class] and "HEALER" or "DAMAGER")
    end
    local sample = { level = 60, player = true, member = true, class = class, role = role, subgroup = sub }
    if n == 1 then sample.leader = true end
    if group == "raid" then sample.mark = RAID_MARK[n] end
    sample.health, sample.power, sample.dead, sample.ghost, sample.offline, sample.threat, sample.ready =
        seat(group, n, 0)
    return sample
end

local function single(key)
    local sample = { level = 60, health = 72, power = 55 }
    local more = SINGLE[key]
    if more then
        for field, value in pairs(more) do sample[field] = value end
    end
    return sample
end

local function fill(view)
    local sample = samples[view]
    local name = Text.Get(named[view])
    if seatOf[view] then name = name .. " " .. seatOf[view] end
    sample.name = name
    if view.key == PLAYER_VIEW then
        local Game = ns.Game
        sample.class = Game and type(Game.MyClass) == "function" and Game.MyClass() or nil
    end
    View.Preview(view, sample)
end

local function onShow(frame) View.Visible(frame, true) end
local function onHide(frame) View.Visible(frame, false) end

local function adopt(preview, frame, def, sentence, sample, n)
    local view = View.Adopt(frame, def)
    if not view then return end
    samples[view], named[view], seatOf[view] = sample, sentence, n
    preview.views[#preview.views + 1] = view
    frame:SetScript("OnShow", onShow)
    frame:SetScript("OnHide", onHide)
    fill(view)
end

local function hand(key, preview)
    local group = LIFE[key] and key or nil
    local views = preview.views
    for i = 1, #views do
        local view = views[i]
        if group and seatOf[view] then settle(group, view, tick) end
        tell(view)
    end
    preview.handed, preview.tick = mode, tick
end

local function live(key, preview)
    local views = preview.views
    for i = 1, #views do
        local view = views[i]
        if seatOf[view] and settle(key, view, tick) then tell(view) end
    end
    preview.tick = tick
end

local function wanted(key)
    if mode == "locked" or not Core.Enabled(key) then return false end
    if key == "party" then return choice == "party" or (choice == "raid" and Core.Option("partyInRaid") == true) end
    if key == "raid" then return choice == "raid" end
    return true
end

local function placeRoot(key, root, value)
    local scale = Core.Option("scale") * (value or Skeleton.OwnScale(key))
    local x, y = Skeleton.Spot(key)
    local width, height = Skeleton.Size(key)
    root:SetScale(scale)
    root:SetSize(width, height)
    root:ClearAllPoints()
    root:SetPoint("CENTER", UIParent, "CENTER", x / scale, y / scale)
end

local function placeParty(preview)
    local width, height = Core.FrameSize("party")
    local petWidth, petHeight = Core.FrameSize("groupPet")
    local point, to, petX, petY = Skeleton.PetSpot()
    local slots = #preview.slots
    local withMe = Core.Option("partyShowPlayer") == true
    for slot = 1, slots do
        local seatFrame, pet = preview.slots[slot], preview.pets[slot]
        local x, y = Skeleton.SlotSpot("party", slot)
        seatFrame:SetSize(width, height)
        seatFrame:ClearAllPoints()
        seatFrame:SetPoint("TOPLEFT", preview.root, "TOPLEFT", x, y)
        seatFrame:SetShown(withMe or slot < slots)
        pet:SetSize(petWidth, petHeight)
        pet:ClearAllPoints()
        pet:SetPoint(point, seatFrame, to, petX, petY)
    end
end

local function placeRaid(preview)
    local root = preview.root
    local width, height = Core.FrameSize("raid")
    local petWidth, petHeight = Core.FrameSize("raidPet")
    local point, to, petX, petY = Skeleton.RaidPetSpot()
    for sub = 1, LAYOUT.raidGroups do
        for slot = 1, LAYOUT.raidSlots do
            local n = (sub - 1) * LAYOUT.raidSlots + slot
            local seatFrame, pet = preview.slots[n], preview.pets[n]
            local x, y = Skeleton.SlotSpot("raid", slot, sub)
            seatFrame:SetSize(width, height)
            seatFrame:ClearAllPoints()
            seatFrame:SetPoint("TOPLEFT", root, "TOPLEFT", x, y)
            if pet then
                pet:SetSize(petWidth, petHeight)
                pet:ClearAllPoints()
                pet:SetPoint(point, seatFrame, to, petX, petY)
            end
        end
        local label = preview.labels[sub]
        local point, x, y, text = Skeleton.LabelSpot(sub)
        label:ClearAllPoints()
        label:SetPoint(point, root, "TOPLEFT", x, y)
        label:SetText(text)
    end
end

local arrange

local function moverEnter(mover)
    local tip, key = tooltip(), keyOf[mover]
    if not tip or not key or dragging then return end
    if BayzUILook and BayzUILook.WidgetTip then
        BayzUILook.WidgetTip(mover, "unit", Text.Get(key), {{"drag",Text.Get("moverTip")}}, Text.Language())
        return
    end
    local accent = PALETTE.accent
    tip:SetOwner(mover, "ANCHOR_TOP")
    tip:SetText(Text.Get(key), accent[1], accent[2], accent[3])
    tip:AddLine(Text.Get("moverTip"), 0.85, 0.9, 0.94, true)
    Widgets.TipName(tip)
end

local function dragStart(mover)
    local key = keyOf[mover]
    local preview = key and previews[key]
    if not preview or sizing or dragging or mode ~= "placement" or Core.InCombat() then return end
    closeTip(mover)
    dragging = key
    preview.root:StartMoving()
end

local function drop()
    local key = dragging
    if not key then return end
    dragging = nil
    local root = previews[key].root
    root:StopMovingOrSizing()
    local x, y = root:GetCenter()
    local centreX, centreY = UIParent:GetCenter()
    local screenW, screenH = UIParent:GetSize()
    local scale = root:GetScale()
    local width, height = Skeleton.Size(key)
    if number(x) and number(y) and number(centreX) and number(centreY) and number(scale) and number(screenW)
        and number(screenH) and number(width) and number(height) then

        local halfW, halfH = width * scale / 2, height * scale / 2
        x = within(x * scale - centreX, ceil(halfW - screenW / 2), floor(screenW / 2 - halfW))
        y = within(y * scale - centreY, ceil(halfH - screenH / 2), floor(screenH / 2 - halfH))
        Skeleton.SetSpot(key, x, y)
    end
    arrange()
end

local function scaleReadout(preview, key, value)
    local scale = value or Skeleton.OwnScale(key)
    preview.percent:SetText(floor(scale * 100 + 0.5) .. "%")
    preview.grip:SetScale(1 / preview.root:GetScale())
end

local function showScale(key, scale)
    local preview = previews[key]
    if preview and mode ~= "locked" and not dragging then
        placeRoot(key, preview.root, scale)
        if preview.grip then scaleReadout(preview, key, scale) end
    end
end

local function syncWindow()
    local options = ns.Options
    if options and options.IsOpen and options.IsOpen() then options.Refresh() end
end

local function cursor()
    if not GetCursorPosition then return end
    local x, y = GetCursorPosition()
    if number(x) and number(y) then return x, y end
end

local function sampleGrip()
    local state = sizing
    if not state then return false end
    local x, y = cursor()
    if not x or not wanted(state.key) or mode ~= "placement" or Core.InCombat() then return false end

    local delta = ((x - state.x) * state.w + (state.y - y) * state.h) / state.length2
    local range = Core.LIMITS.frameScale
    local value = within(floor(state.start * (1 + delta) * 100 + 0.5) / 100, range[1], range[2])
    if value ~= state.value then
        state.value = value
        showScale(state.key, value)
    end
    return true
end

local function stopGrip(commit)
    local state = sizing
    if not state then return end
    if commit then commit = sampleGrip() end
    sizing = nil
    Core.Cancel("Arrange.grip")
    if commit and state.value ~= state.start then
        Skeleton.SetOwnScale(state.key, state.value)
        syncWindow()
    end
    showScale(state.key)
end

local function trackGrip()
    local held = rawget(_G, "IsMouseButtonDown")
    if not sampleGrip() then
        stopGrip(false)
    elseif held and not held("LeftButton") then
        stopGrip(true)
    else
        Core.Next("Arrange.grip", trackGrip)
    end
end

local function scaleControls(preview, key, mover)
    local grip = Widgets.Button(mover, 26, 26, "/")
    preview.grip = grip
    grip:SetPoint("BOTTOMRIGHT", mover, "BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel(MOVER_LEVEL + 2)
    if BayzUILook and BayzUILook.ControlIcon then
        BayzUILook.ControlIcon(grip, "resize", 18, grip.label, true)
    end
    preview.percent = grip:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    preview.percent:SetPoint("RIGHT", grip, "LEFT", -4, 0)
    preview.percent:SetTextColor(1, 0.87, 0.42)
    grip:RegisterForDrag("LeftButton")
    grip:SetScript("OnEnter", function()
        if not sizing and BayzUILook and BayzUILook.WidgetTip then
            BayzUILook.WidgetTip(grip, "unit", Text.Get(key), {{"drag", Text.Get("scale")}}, Text.Language())
        end
    end)
    grip:SetScript("OnLeave", closeTip)
    grip:SetScript("OnDragStart", function()
        if sizing or dragging or mode ~= "placement" or Core.InCombat() or not wanted(key) then return end
        local x, y = cursor()
        if not x then return end
        local root = preview.root
        local half = root:GetEffectiveScale() * 0.5
        local w, h = root:GetWidth() * half, root:GetHeight() * half
        if w < 1 or h < 1 then return end
        local scale = Skeleton.OwnScale(key)
        closeTip(grip)
        sizing = { key = key, x = x, y = y, w = w, h = h, length2 = w*w + h*h, start = scale, value = scale }
        Core.Next("Arrange.grip", trackGrip)
    end)
    local function release()
        if sizing and sizing.key == key then stopGrip(true) end
    end
    grip:SetScript("OnDragStop", release)
    grip:HookScript("OnMouseUp", release)
    grip:SetScript("OnHide", function()
        closeTip(grip)
        if sizing and sizing.key == key then stopGrip(false) end
    end)
end

function Arrange.ScaleChanged(key)
    if key == "party" or key == "raid" then
        if sizing and sizing.key == key then stopGrip(false) end
        showScale(key)
    end
end

local function build(key)
    local root = View.Frame(UIParent)
    root:Hide()
    root:SetFrameStrata(STRATA)
    root:SetFrameLevel(LEVEL)
    root:SetMovable(true)
    root:SetClampedToScreen(true)
    local preview = { root = root, slots = {}, pets = {}, labels = {}, views = {} }
    if key == "party" then
        for slot = 1, LAYOUT.partySlots do
            local seatFrame = View.Frame(root)
            local pet = View.Frame(seatFrame)
            preview.slots[slot], preview.pets[slot] = seatFrame, pet
            adopt(preview, seatFrame, { key = "preview.party" .. slot, kind = "party", root = key, group = "party",
                slot = slot }, "party", member("party", slot), slot)
            adopt(preview, pet, { key = "preview.partyPet" .. slot, kind = "groupPet", root = key, group = "party",
                slot = slot, pet = true }, "pet", single("pet"))
        end
    elseif key == "raid" then
        for sub = 1, LAYOUT.raidGroups do
            for slot = 1, LAYOUT.raidSlots do
                local seatFrame = View.Frame(root)
                local n = #preview.slots + 1
                local sample = member("raid", n, sub)
                preview.slots[n] = seatFrame
                adopt(preview, seatFrame, { key = "preview.raid" .. sub .. "_" .. slot, kind = "raid", root = key,
                    group = "raid", slot = slot, sub = sub }, "raid", sample, n)
                if PET_CLASSES[sample.class] then
                    local pet = View.Frame(seatFrame)
                    preview.pets[n] = pet
                    adopt(preview, pet, { key = "preview.raidPet" .. n, kind = "raidPet", root = key, group = "raid",
                        slot = slot, sub = sub, pet = true }, "pet", single("pet"))
                end
            end
            preview.labels[sub] = Widgets.Label(root, nil, "muted")
        end
    else
        adopt(preview, root, { key = "preview." .. key, kind = KINDS[key], root = key }, key, single(key))
    end

    local mover = CreateFrame("Frame", nil, root)
    mover:Hide()
    mover:SetAllPoints(root)
    mover:SetFrameLevel(MOVER_LEVEL)
    Widgets.Surface(mover, "mover")
    local label = mover:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("CENTER", mover, "CENTER", 0, 0)
    label:SetTextColor(1, 1, 1)
    mover:EnableMouse(true)
    mover:RegisterForDrag("LeftButton")
    mover:SetScript("OnDragStart", dragStart)
    mover:SetScript("OnDragStop", drop)
    mover:SetScript("OnEnter", moverEnter)
    mover:SetScript("OnLeave", closeTip)
    mover:SetScript("OnHide", closeTip)
    keyOf[mover] = key
    preview.mover, preview.label = mover, label
    if key == "party" or key == "raid" then scaleControls(preview, key, mover) end
    previews[key] = preview
    return preview
end

arrange = function()
    local placing = mode == "placement"
    for i = 1, #FRAME_KEYS do
        local key = FRAME_KEYS[i]
        local preview = previews[key]
        if wanted(key) then
            preview = preview or build(key)
            local scale = sizing and sizing.key == key and sizing.value or nil
            if dragging ~= key then placeRoot(key, preview.root, scale) end
            if key == "party" then
                placeParty(preview)
            elseif key == "raid" then
                placeRaid(preview)
            end
            preview.label:SetText(Text.Get(key))
            if preview.grip then scaleReadout(preview, key, scale) end
            if not placing then closeTip(preview.mover) end
            preview.mover:SetShown(placing)
            if preview.handed ~= mode then
                hand(key, preview)
            elseif preview.tick ~= tick and LIFE[key] then
                live(key, preview)
            end
            preview.root:Show()
        elseif preview then
            closeTip(preview.mover)
            preview.root:Hide()
        end
    end
end

local function labelBar()
    if not bar then return end
    for i = 1, #BAR do
        local entry, button = BAR[i], barButtons[i]
        button:SetLabel(Text.Get(entry[3]))
        if BayzUILook and BayzUILook.ControlIcon then
            local key = entry[2] == "placement" and "move"
                or entry[2] == "settings" and "settings"
                or entry[2] == "reset" and "reset"
                or entry[1] == "close" and "lock"
            if key then BayzUILook.ControlIcon(button, key, 14, button.label) end
        end
        if entry[1] == "choice" then
            button:SetActive(choice == entry[2])
        elseif entry[1] == "mode" then
            button:SetActive(mode == entry[2])
        end
    end
end

local function placeBar()
    local screen = UIParent:GetWidth()
    local scale = 1
    if number(screen) and screen > 0 and screen - 2 * BAR_EDGE < barWidth then
        scale = (screen - 2 * BAR_EDGE) / barWidth
        if scale < 0.3 then scale = 0.3 end
    end
    bar:SetScale(scale)
    bar:ClearAllPoints()
    bar:SetPoint("TOP", UIParent, "TOP", 0, -BAR_TOP / scale)
end

local function press(button)
    local entry = entryOf[button]
    if not entry then return end
    if entry[1] == "choice" then
        Arrange.Choose(entry[2])
    elseif entry[1] == "mode" then
        if entry[2] == "test" then
            Arrange.Test(true)
        else
            Core.SetOption("locked", false)
        end
    elseif entry[1] == "util" then
        if entry[2] == "settings" then
            if ns.Options and ns.Options.Toggle then ns.Options.Toggle() end
        elseif entry[2] == "ready" then
            if ns.ReadinessWindow and ns.ReadinessWindow.TogglePrePull then ns.ReadinessWindow.TogglePrePull() end
        elseif entry[2] == "reset" then
            if Core.InCombat() then
                Core.NoteAfterCombat()
            elseif Skeleton and Skeleton.ResetSpots then
                Skeleton.ResetSpots()
            end
        end
    elseif mode == "test" then
        Arrange.Test(false)
    else
        Core.SetOption("locked", true)
    end
end

local function barHint(button)
    local entry = entryOf[button]
    if not entry or not BayzUILook or not BayzUILook.WidgetTip then return end
    local action = Text.Get(entry[3])
    local rows = { { "left", action } }
    if entry[2] == "placement" then rows[2] = { "drag", Text.Get("moverTip") } end
    local status = Text.Get(mode == "test" and "modeTest" or "modePlacement")
    BayzUILook.WidgetTip(button, "unit", status, rows, Text.Language())
end

local function buildBar()
    bar = CreateFrame("Frame", nil, UIParent)
    bar:Hide()
    bar:SetFrameStrata("HIGH")
    bar:SetClampedToScreen(true)
    bar:EnableMouse(true)
    Widgets.Surface(bar, "window")
    local bzLook = ns.BzLook or rawget(_G, "BayzUILook")
    if type(bzLook) == "table" and type(bzLook.WindowRim) == "function" then bzLook.WindowRim(bar) end
    local x = BAR_PAD
    for i = 1, #BAR do
        if i > 1 then x = x + (BAR[i][1] == BAR[i - 1][1] and BAR_GAP or BAR_SPLIT) end
        local bw = BAR[i][4] or BUTTON_W
        local button = Widgets.Button(bar, bw, BUTTON_H)
        button:SetPoint("LEFT", bar, "LEFT", x, 0)
        button:SetScript("OnClick", press)
        if BayzUILook and BayzUILook.HideWidgetTip then
            button:HookScript("OnEnter", barHint)
            button:HookScript("OnLeave", BayzUILook.HideWidgetTip)
            button:HookScript("OnHide", BayzUILook.HideWidgetTip)
        end
        barButtons[i], entryOf[button] = button, BAR[i]
        x = x + bw
    end
    barWidth = x + BAR_PAD
    bar:SetSize(barWidth, BUTTON_H + 2 * BAR_PAD)
end

local function quickAllowed()
    return mode == "locked" and Core.Option("locked") ~= false and not Core.InCombat()
        and rawget(_G, "ClickCastHeader") == nil
end

local function ctrlDown()
    local fn = rawget(_G, "IsControlKeyDown")
    return type(fn) == "function" and fn() == true
end

local function boundByPlayer()
    local get = rawget(_G, "GetBindingAction")
    if type(get) ~= "function" then return false end
    for i = 1, #WHEEL do
        local ok, action = pcall(get, WHEEL[i], true)
        if ok and not isSecret(action) and type(action) == "string" and action ~= ""
            and not find(action, QUICK_BUTTON, 1, true) then
            return true
        end
    end
    return false
end

local onQuickCombat

local function guard()
    local need = wheel or moving ~= nil
    if need == guarding then return end
    guarding = need
    if need then
        Core.On("PLAYER_REGEN_DISABLED", onQuickCombat)
    else
        Core.Off("PLAYER_REGEN_DISABLED", onQuickCombat)
    end
end

local WHEEL_CLEAR_KEY = "Arrange.wheelClear"

local function clearWheelAfterCombat()
    if not wheel then
        Skeleton.WheelKeys(false)
    end
end

local function setWheel()
    local want = over ~= nil and quickAllowed() and ctrlDown() and not boundByPlayer()
    if want ~= wheel then
        if Skeleton.WheelKeys(want) then
            wheel = want
            guard()
        elseif not want then
            wheel = false
            Core.AfterCombat(WHEEL_CLEAR_KEY, clearWheelAfterCombat)
            guard()
        end
    end
end

local function hover(on)
    if on == hovering then return end
    hovering = on
    if on then
        Core.On("MODIFIER_STATE_CHANGED", setWheel)
    else
        Core.Off("MODIFIER_STATE_CHANGED", setWheel)
    end
end

onQuickCombat = function()
    if moving then
        moving = nil
        Skeleton.Drop()
    end
    if wheel then
        wheel = false
        if not Skeleton.WheelKeys(false) then
            Core.AfterCombat(WHEEL_CLEAR_KEY, clearWheelAfterCombat)
        end
    end
    guard()
end

local function rootOf(viewKey)
    local view = viewKey and View.ByKey(viewKey)
    return view and view.root or nil
end

local function resize(direction)
    local root = rootOf(over)
    if not root or not quickAllowed() then return end
    local range = Core.LIMITS.frameScale
    local value = floor((Skeleton.OwnScale(root) + STEP * direction) * 100 + 0.5) / 100
    value = within(value, range[1], range[2])
    if not Skeleton.SetOwnScale(root, value) then return end
    if root == "party" or root == "raid" then syncWindow() end
    local tip, button = tooltip(), Skeleton.Button(over)
    if not tip or not button then return end
    tip:SetOwner(button, "ANCHOR_TOP")
    tip:SetText(Text.Get("frameSize", floor(value * 100 + 0.5)), 1, 1, 1)
    Widgets.TipName(tip)
end

local function onMouse(what, viewKey, detail)
    if what == "enter" then
        over = viewKey
        if mode == "locked" and rawget(_G, "ClickCastHeader") == nil then
            hover(true)
            setWheel()
        end
    elseif what == "leave" then
        if over == viewKey then over = nil end
        if not over then
            hover(false)
            setWheel()
            closeTip(Skeleton.Button(viewKey))
        end
    elseif what == "down" then
        if detail == "LeftButton" and not moving and ctrlDown() and quickAllowed() then
            local root = rootOf(viewKey)
            if root and Skeleton.Move(root) then
                moving = root
                guard()
            end
        end
    elseif what == "up" then
        if moving and detail == "LeftButton" then
            moving = nil
            Skeleton.Drop()
            guard()
        end
    elseif what == "wheel" then
        resize(detail == 1 and 1 or -1)
    end
end

local function announce()
    for i = 1, #onMode do Core.Call(onMode[i], mode) end
end

local function onTick()
    if mode ~= "test" then return end
    tick = tick + 1
    for i = 1, #GROUPS do
        local key = GROUPS[i]
        local preview = previews[key]
        if preview and wanted(key) then live(key, preview) end
    end
end

local leave

local function onEnd()
    wantTest = false
    if mode == "placement" then
        Core.SetOption("locked", true)
    else
        leave()
    end
end

local function enter(new)
    if mode == new or Core.InCombat() then return end
    stopGrip(false)
    if dragging then drop() end
    local was = mode
    if was == "locked" and moving then
        moving = nil
        Skeleton.Drop()
    end
    mode, tick = new, 0
    if was == "locked" then
        setWheel()
        guard()
        local GameGroup = ns.GameGroup
        local inRaid = GameGroup and type(GameGroup.InRaid) == "function" and GameGroup.InRaid() == true
        choice = inRaid and "raid" or "party"
        Core.On("PLAYER_REGEN_DISABLED", onEnd)
        Core.On("PLAYER_LOGOUT", onEnd)
        Skeleton.Editing(true)
    end
    if new == "test" then
        clock = clock or Core.Clock(CLOCK_KEY, 1, onTick)
        clock:Start()
    elseif clock then
        clock:Stop()
    end
    if not bar then buildBar() end
    labelBar()
    placeBar()
    bar:Show()
    arrange()
    announce()
end

leave = function()
    if mode == "locked" then return end
    stopGrip(false)
    if dragging then drop() end
    mode, tick = "locked", 0
    Core.Off("PLAYER_REGEN_DISABLED", onEnd)
    Core.Off("PLAYER_LOGOUT", onEnd)
    Core.Cancel(PLACE_KEY)
    if clock then clock:Stop() end
    for _, preview in pairs(previews) do preview.handed = nil end
    arrange()
    bar:Hide()
    Skeleton.Editing(false)
    announce()
end

local function startPlacement()
    if Core.Option("locked") ~= false or Core.InCombat() then return end
    enter("placement")
end

local function startTest()
    if not wantTest or Core.InCombat() then return end
    wantTest = false
    if Core.Option("locked") == false then
        switching = true
        Core.SetOption("locked", true)
        switching = false
    end
    enter("test")
end

local function onLocked(_, value)
    if value == false then
        wantTest = false
        if not Core.AfterCombat(START_KEY, startPlacement) then Core.NoteAfterCombat() end
    elseif mode == "placement" and not switching then
        leave()
    end
end

local function follow()
    if mode ~= "locked" then Core.Next(PLACE_KEY, arrange) end
end

local function onLanguage()
    for i = 1, #FRAME_KEYS do
        local key = FRAME_KEYS[i]
        local preview = previews[key]
        if preview then
            local shown = wanted(key)
            local views = preview.views
            for j = 1, #views do
                fill(views[j])
                if shown then tell(views[j]) end
            end
        end
    end
    if mode ~= "locked" then
        labelBar()
        arrange()
    end
end

function Arrange.Mode() return mode end

function Arrange.Editing() return mode == "placement" end

function Arrange.Testing() return mode == "test" end

function Arrange.Test(on)
    if not Skeleton then return false end
    if on then
        if mode == "test" then return true end
        wantTest = true
        if not Core.AfterCombat(TEST_KEY, startTest) then
            Core.NoteAfterCombat()
            return false
        end
        return mode == "test"
    end
    wantTest = false
    if mode == "test" then leave() end
    return true
end

function Arrange.Choice() return choice end

function Arrange.Choose(value)
    if mode == "locked" or not CHOICES[value] then return false end
    if value ~= choice then
        choice = value
        labelBar()
        arrange()
    end
    return true
end

function Arrange.Tick() return tick end

function Arrange.OnMode(fn)
    if type(fn) == "function" then onMode[#onMode + 1] = fn end
end

function Arrange.OnSample(fn)
    if type(fn) == "function" then onSample[#onSample + 1] = fn end
end

function Arrange.Start()
    Skeleton, View, Widgets, Text = ns.Skeleton, ns.View, ns.Widgets, ns.Text
    if not (Skeleton and View and Widgets and Text) then
        Skeleton = nil
        return
    end
    local keys = {}
    for key in pairs(Core.DEFAULTS) do
        if key ~= "locked" and key ~= "enabled" then keys[#keys + 1] = key end
    end
    Core.OnOption("locked", onLocked)
    Core.OnOption(keys, follow)
    Core.OnOption("enabled", follow)
    Text.OnLanguage(onLanguage)
    Skeleton.OnMouse(onMouse)
    local hook = rawget(_G, "hooksecurefunc")
    if type(hook) == "function" and type(Skeleton.ResetSpots) == "function" then
        hook(Skeleton, "ResetSpots", function()
            stopGrip(false)
            follow()
            syncWindow()
        end)
    end
end

Core.Module("Arrange", Arrange)
