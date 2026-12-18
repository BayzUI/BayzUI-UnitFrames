local ADDON, ns = ...

local Core, Text, Widgets = ns.Core, ns.Text, ns.Widgets
local Game, GameGroup, Readiness = ns.Game, ns.GameGroup, ns.Readiness
local CreateFrame, UIParent, GameTooltip = CreateFrame, UIParent, GameTooltip
local max, min, floor, ceil = math.max, math.min, math.floor, math.ceil
local concat = table.concat
local GetTime = GetTime

local ReadinessWindow = Core.Module("ReadinessWindow", {})

Text.Add({
    koKR = { readyLoading = "불러오는 중…" },
    enUS = { readyLoading = "Loading…" },
    deDE = { readyLoading = "Lädt…" },
    frFR = { readyLoading = "Chargement…" },
    esES = { readyLoading = "Cargando…" },
    ruRU = { readyLoading = "Загрузка…" },
    zhCN = { readyLoading = "加载中…" },
    zhTW = { readyLoading = "載入中…" },
})

local NAME = "BayzUIUF_RaidReadiness"
local BLOCK_WIDTH, PER_BLOCK = 432, 20
local ROW_HEIGHT, ROW_STEP = 18, 19
local LEFT, CHIPS_Y, HEADS_Y, ROWS_Y = 10, -63, -93, -114
local COLUMN_X = { 4, 150, 220, 290 }
local COLUMN_W = { 142, 66, 66, 134 }
local HEADS = { "readyMember", "readyFood", "readyFlask", "readyEnchant" }
local CHIPS = {
    { "all", "readyFilterAll", 76 }, { "food", "readyFilterFood", 110 }, { "flask", "readyFilterFlask", 110 },
    { "enchant", "readyFilterEnchant", 136 }, { "unknown", "readyFilterUnknown", 108 },
}
local CHIP_HEIGHT, CHIP_GAP = 23, 4
local SMALLEST = 8
local BUTTON_WIDTH, BUTTON_HEIGHT, BUTTON_GAP = 128, 21, 4
local LABEL_ROOM = 14
local PALETTE = Core.PALETTE
local COLORS = {
    yes = { 0.51, 0.88, 0.59 }, no = { 0.99, 0.59, 0.49 }, partial = { 0.98, 0.80, 0.44 },
    elixir = { 0.46, 0.84, 0.96 },
    unknown = { 0.65, 0.71, 0.77 }, expiring = { 1, 0.88, 0.18 }, loading = PALETTE.textMuted,
}
local TIP_MISSING, TIP_UNKNOWN = { 0.99, 0.59, 0.49 }, { 0.75, 0.78, 0.82 }
local SLOTS = Readiness.SLOTS

local window, header, emptyLabel
local chips, chipText = {}, {}
local heads, lines = {}, {}
local lineOf = {}
local hovered
local filter = "all"
local filterWidth = 0
local missing, unknown = {}, {}
local button, floating

local function paint(line, i, color)
    if line.color[i] ~= color then
        line.color[i] = color
        line.cells[i]:SetTextColor(color[1], color[2], color[3])
    end
end

local function write(line, i, value, color)
    if line.text[i] ~= value then
        line.text[i] = value
        Core.Fit(line.cells[i], value, COLUMN_W[i], nil, SMALLEST)
        line.fitted[i] = true
    end
    paint(line, i, color)
end

local function writeTime(line, i, seconds, color)
    local cell = line.cells[i]
    if line.fitted[i] then
        cell:SetTextScale(1)
        line.fitted[i] = false
    end
    if line.text[i] ~= seconds then
        line.text[i] = seconds
        cell:SetFormattedText("%.0f:%02d", floor(seconds / 60), seconds % 60)
    end
    paint(line, i, color)
end

local function buffCell(line, i, state, endsAt, now)
    if state == "yes" then
        local seconds, expiring = Readiness.TimeLeft(endsAt, now)
        if seconds then
            writeTime(line, i, seconds, expiring and COLORS.expiring or COLORS.yes)
        else
            write(line, i, Text.Get("readyYes"), COLORS.yes)
        end
    elseif state == "no" then
        write(line, i, Text.Get("readyNo"), COLORS.no)
    elseif state == "loading" then
        write(line, i, Text.Get("readyLoading"), COLORS.loading)
    else
        write(line, i, Text.Get("readyUnknown"), COLORS.unknown)
    end
end

local function gearCell(line, m)
    if m.gear == "loading" then return write(line, 4, Text.Get("readyLoading"), COLORS.loading) end
    if m.count == nil then return write(line, 4, Text.Get("readyUnknown"), COLORS.unknown) end
    if m.worn == 0 then return write(line, 4, Text.Get("readyNo"), COLORS.no) end
    local value, color = m.count .. "/" .. m.worn, COLORS.partial
    if m.incomplete then
        value = value .. " · " .. Text.Get("readyUnknown")
    elseif m.count == 0 then
        color = COLORS.no
    elseif m.count == m.worn then
        color = COLORS.yes
    end
    write(line, 4, value, color)
end

local function nameCell(line, m)
    local cell = line.cells[1]
    if m.name then
        local label = m.ilvl and (m.name .. " |cff9fb0c2(" .. m.ilvl .. ")|r") or m.name
        if line.text[1] ~= label then
            line.text[1] = label
            cell:SetText(label)
        end
    else

        line.text[1] = nil
        if not Game.WriteName(cell, m.unit) then cell:SetText(m.fallback or "") end
    end
end

local function tip(line)
    local m = line.member
    if not m then return end
    GameTooltip:SetOwner(line.hit, "ANCHOR_RIGHT")
    GameTooltip:SetText(Text.Get("readyEnchant"))
    if m.name then GameTooltip:AddLine(m.name, 1, 1, 1) end
    if m.gear == "loading" then
        GameTooltip:AddLine(Text.Get("readyLoading"), TIP_UNKNOWN[1], TIP_UNKNOWN[2], TIP_UNKNOWN[3], true)
    else
        local lost, unread = 0, 0
        for i = 1, #SLOTS do
            local state = m.slots and m.slots[SLOTS[i][1]]
            if not m.slots or state == "unknown" then
                unread = unread + 1
                unknown[unread] = Text.Get(SLOTS[i][2])
            elseif state == "missing" then
                lost = lost + 1
                missing[lost] = Text.Get(SLOTS[i][2])
            end
        end
        if lost > 0 then
            GameTooltip:AddLine(Text.Get("readyMissingSlots", concat(missing, ", ", 1, lost)),
                TIP_MISSING[1], TIP_MISSING[2], TIP_MISSING[3], true)
        end
        if unread > 0 then
            GameTooltip:AddLine(Text.Get("readyUnknownSlots", concat(unknown, ", ", 1, unread)),
                TIP_UNKNOWN[1], TIP_UNKNOWN[2], TIP_UNKNOWN[3], true)
        end
        if lost == 0 and unread == 0 then
            GameTooltip:AddLine(Text.Get(m.worn == 0 and "readyNoGear" or "readyAllEnchanted"), 1, 1, 1, true)
        end
    end
    Widgets.TipName(GameTooltip)
end

local function untip(hit)
    local line = lineOf[hit]
    if hovered == line then hovered = nil end
    if line then line.frame:SetLit(false) end
    if GameTooltip:IsOwned(hit) then GameTooltip:Hide() end
end

local function onEnter(hit)
    local line = lineOf[hit]
    if not line or not line.member then return end
    hovered = line
    line.frame:SetLit(true)
    tip(line)
end

local function newLine(x, y)
    local frame = Widgets.Row(window, BLOCK_WIDTH, ROW_HEIGHT)
    frame:SetPoint("TOPLEFT", window, "TOPLEFT", x, y)
    local line = { frame = frame, cells = {}, text = {}, color = {}, fitted = {} }
    for i = 1, 4 do
        local cell = Widgets.Label(frame, nil, "body")
        cell:SetPoint("LEFT", frame, "LEFT", COLUMN_X[i], 0)
        cell:SetWordWrap(false)
        line.cells[i] = cell
    end

    line.cells[1]:SetWidth(COLUMN_W[1])
    return line
end

local function overview(frame)
    local line = lineOf[frame]
    if not line or not line.member then return end
    hovered = line
    line.frame:SetLit(true)
    GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
    GameTooltip:SetText(line.member.name or Text.Get("readyTitle"))
    for i = 2, 4 do
        local color = line.color[i]
        local value = line.text[i]
        if type(value) == "number" then value = string.format("%.0f:%02d", floor(value / 60), value % 60) end
        GameTooltip:AddDoubleLine(Text.Get(HEADS[i]), value or Text.Get("readyUnknown"),
            .5, .85, 1, color[1], color[2], color[3])
    end
    local m = line.member
    local isKo = (Text and Text.Language and Text.Language() == "koKR") or (GetLocale and GetLocale() == "koKR")
    if m.ilvl then
        GameTooltip:AddDoubleLine(isKo and "평균 아이템 레벨" or "Average ilvl", tostring(m.ilvl), 0.72, 0.85, 0.96, 1, 0.9, 0.5)
    end
    if m.elixir == "yes" then
        GameTooltip:AddDoubleLine(isKo and "비약" or "Elixir", isKo and "적용 중" or "Active", 0.72, 0.85, 0.96, 0.46, 0.84, 0.96)
    end
    if m.raidBuffs ~= nil then
        GameTooltip:AddDoubleLine(isKo and "공격대 버프 (공대 전체)" or "Raid buffs (raid-wide)",
            string.format("%d / 5", m.raidBuffs), 0.72, 0.85, 0.96,
            m.raidBuffs >= 4 and 0.51 or 0.98, m.raidBuffs >= 4 and 0.88 or 0.80, m.raidBuffs >= 4 and 0.59 or 0.44)
    end
    if m.partyAura ~= nil then
        GameTooltip:AddDoubleLine(isKo and "파티 오라 (파티 전용)" or "Party aura (party-only)",
            m.partyAura and (isKo and "있음" or "Active") or (isKo and "없음" or "None"),
            0.72, 0.85, 0.96, m.partyAura and 0.51 or 0.75, m.partyAura and 0.88 or 0.75, m.partyAura and 0.59 or 0.75)
    end
    Widgets.TipName(GameTooltip)
end

local function newRow(index)
    local line = newLine(LEFT + floor((index - 1) / PER_BLOCK) * BLOCK_WIDTH, ROWS_Y - ((index - 1) % PER_BLOCK) * ROW_STEP)

    local hit = CreateFrame("Frame", nil, line.frame)
    hit:SetSize(COLUMN_W[4], ROW_HEIGHT)
    hit:SetPoint("LEFT", line.frame, "LEFT", COLUMN_X[4], 0)
    hit:SetMouseMotionEnabled(true)
    hit:SetMouseClickEnabled(false)
    hit:SetScript("OnEnter", onEnter)
    hit:SetScript("OnLeave", untip)
    hit:SetScript("OnHide", untip)
    line.hit = hit
    lineOf[hit] = line
    lineOf[line.frame] = line
    line.frame:SetMouseMotionEnabled(true)
    line.frame:SetMouseClickEnabled(false)
    line.frame:SetScript("OnEnter", overview)
    line.frame:SetScript("OnLeave", untip)
    line.frame:SetScript("OnHide", untip)
    lines[index] = line
    line.shown = true
    return line
end

local function draw(line, m, now)
    line.member = m
    nameCell(line, m)
    buffCell(line, 2, m.food, m.foodEnd, now)
    if m.flask == "yes" then
        buffCell(line, 3, m.flask, m.flaskEnd, now)
    elseif m.elixir == "yes" then
        local seconds = Readiness.TimeLeft(m.elixirEnd, now)
        if seconds then
            writeTime(line, 3, seconds, COLORS.elixir)
        else
            local isKo = (Text and Text.Language and Text.Language() == "koKR") or (GetLocale and GetLocale() == "koKR")
            write(line, 3, isKo and "비약" or "Elixir", COLORS.elixir)
        end
    else
        buffCell(line, 3, m.flask, m.flaskEnd, now)
    end
    gearCell(line, m)
    if hovered == line then
        if GameTooltip:IsOwned(line.hit) then tip(line)
        elseif GameTooltip:IsOwned(line.frame) then overview(line.frame) end
    end
end

local function refresh()
    if not window or not window:IsShown() then return end
    local list = Readiness.Rows()
    for i = 1, #CHIPS do
        local key = CHIPS[i][1]
        local value = Text.Get(CHIPS[i][2], Readiness.Count(key))
        if chipText[i] ~= value then
            chipText[i] = value
            chips[i]:SetLabel(value)
        end
        chips[i]:SetActive(key == filter)
    end
    local now = GetTime()
    local shown = 0
    for i = 1, #list do
        local m = list[i]
        if Readiness.Matches(m, filter) then
            shown = shown + 1
            local line = lines[shown] or newRow(shown)
            draw(line, m, now)
            if not line.shown then
                line.shown = true
                line.frame:Show()
            end
        end
    end
    for i = shown + 1, #lines do
        local line = lines[i]
        line.member = nil
        if line.shown then
            line.shown = false
            line.frame:Hide()
        end
    end
    heads[2].frame:SetShown(shown > PER_BLOCK)
    emptyLabel:SetShown(shown == 0)
end

local function countdowns()
    if not window or not window:IsShown() then return end
    local now = GetTime()
    for i = 1, #lines do
        local m = lines[i].member
        if m then
            if m.food == "yes" then buffCell(lines[i], 2, m.food, m.foodEnd, now) end
            if m.flask == "yes" then buffCell(lines[i], 3, m.flask, m.flaskEnd, now) end
        end
    end
end

local function saveSize(scale)
    Core.db.readyWindowScale = scale ~= 1 and scale or nil
end

local function fitWindow()
    if window and window:IsShown() and Core.db and BayzUILook and BayzUILook.WindowSize then
        BayzUILook.WindowSize(window, ns.GamePad, Core.db.readyWindowScale, saveSize)
    end
end

local function resize()
    local count = #Readiness.Rows()
    local blocks = ceil(count / PER_BLOCK)
    local width = max(filterWidth, blocks * BLOCK_WIDTH + 2 * LEFT)
    local height = 124 + max(1, min(count, PER_BLOCK)) * ROW_STEP
    window:SetSize(width, height)
    header.subtitle:SetWidth(width - 100)
    if ns.GamePad and ns.GamePad.AttachResize and BayzUILook and BayzUILook.WindowSize then
        fitWindow()
        if Core.InCombat() and not window.bzWindowGrip then
            Core.AfterCombat("BayzUIUF.readiness.grip", fitWindow)
        end
    else
        window:SetScale(min(1, UIParent:GetWidth() / (width + 8), UIParent:GetHeight() / (height + 8)))
    end
end

local function relabel()
    if button then Core.Fit(button.label, Text.Get("readyTitle"), BUTTON_WIDTH - 42, nil, SMALLEST) end
    if not window then return end
    header.title:SetText(Core.TITLE .. "  ·  " .. Text.Get("readyTitle"))
    header.subtitle:SetText(Text.Get("readyLegend"))
    emptyLabel:SetText(Text.Get("readyFilterEmpty"))
    for h = 1, 2 do
        for i = 1, 4 do write(heads[h], i, Text.Get(HEADS[i]), PALETTE.accent) end
    end

    for i = 1, #lines do
        for c = 2, 4 do lines[i].text[c] = nil end
    end
    refresh()
end

local function onChange(what)
    if not window or not window:IsShown() then return end
    if what == "time" then
        countdowns()
    else
        if what == "rows" then resize() end
        refresh()
    end
end

local function hint(owner)
    if not BayzUILook or not BayzUILook.WidgetTip then return end
    local title, rows = Text.Get("readyTitle"), {}
    if owner == button then
        rows[1] = { "left", Text.Language() == "koKR" and "준비표 열기/닫기" or "Toggle readiness", "  (/bzuf ready)" }
    elseif owner == header then
        rows[1] = { "drag", "window" }
    else
        for i, chip in ipairs(chips) do
            if owner == chip then
                title = chipText[i]
                rows[1] = { "left", CHIPS[i][1] == filter and chipText[1] or title }
                break
            end
        end
    end
    BayzUILook.WidgetTip(owner, "unit", { title, Text.Get("readyLegend") }, rows, Text.Language())
end

local function help(owner)
    if not BayzUILook or not BayzUILook.HideWidgetTip then return end
    owner:HookScript("OnEnter", hint)
    owner:HookScript("OnLeave", BayzUILook.HideWidgetTip)
    owner:HookScript("OnHide", BayzUILook.HideWidgetTip)
end

local function pick(chip)
    for i = 1, #CHIPS do
        if chips[i] == chip then
            filter = (CHIPS[i][1] == filter) and "all" or CHIPS[i][1]
            break
        end
    end
    refresh()
    if GameTooltip:IsOwned(chip) then hint(chip) end
end

local function onShow()
    filter = "all"
    Readiness.Watch(true)
    resize()
    refresh()
end

local function onHide()
    Readiness.Watch(false)
    for i = 1, #lines do lines[i].member = nil end
end

local function build()
    window = CreateFrame("Frame", NAME, UIParent)
    window:Hide()
    window:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    window:SetFrameStrata("DIALOG")
    if BayzUI_GamePad and BayzUI_GamePad.RegisterWindow then BayzUI_GamePad.RegisterWindow(window,{}) end

    window:EnableMouse(true)
    Widgets.Surface(window, "window")
    if BayzUILook and BayzUILook.WindowRim then BayzUILook.WindowRim(window) end
    header = Widgets.Header(window, Core.TITLE, "")
    header.subtitle:SetWordWrap(true)
    header.subtitle:SetMaxLines(2)
    help(header)
    if BayzUILook and BayzUILook.HideWidgetTip then header:HookScript("OnDragStart", BayzUILook.HideWidgetTip) end
    local close = Widgets.Close(header, ReadinessWindow.Close)
    close:SetPoint("TOPRIGHT", header, "TOPRIGHT", -12, -12)
    local x = LEFT
    for i = 1, #CHIPS do
        local chip = Widgets.Button(window, CHIPS[i][3], CHIP_HEIGHT, "")
        chip:SetPoint("TOPLEFT", window, "TOPLEFT", x, CHIPS_Y)
        chip:SetScript("OnClick", pick)
        chips[i] = chip
        help(chip)
        x = x + CHIPS[i][3] + CHIP_GAP
    end
    filterWidth = x + 6
    emptyLabel = Widgets.Label(window, nil, "body")
    emptyLabel:SetPoint("TOPLEFT", window, "TOPLEFT", LEFT + 4, ROWS_Y - 2)
    emptyLabel:Hide()
    for h = 1, 2 do heads[h] = newLine(LEFT + (h - 1) * BLOCK_WIDTH, HEADS_Y) end
    heads[2].frame:Hide()
    relabel()
    window:SetScript("OnShow", onShow)
    window:SetScript("OnHide", onHide)
    Readiness.OnChange(onChange)
end

function ReadinessWindow.IsOpen()
    return window ~= nil and window:IsShown()
end

function ReadinessWindow.Open()
    if not window then build() end
    window:Show()
end

function ReadinessWindow.Close()
    if window then window:Hide() end
end

function ReadinessWindow.Toggle()
    if ReadinessWindow.IsOpen() then
        ReadinessWindow.Close()
    else
        ReadinessWindow.Open()
    end
end

local function lift()
    return (Core.Option("raidHorizontal") and 0 or LABEL_ROOM) + BUTTON_GAP
end

local function float()
    local Skeleton = ns.Skeleton
    if not (button and floating and Skeleton) or Core.InCombat() then return end
    local x, y = Skeleton.Spot("raid")
    local width, height = Skeleton.Size("raid")
    if not (x and width) then return end
    local scale = (Core.Option("scale") or 1) * Skeleton.OwnScale("raid")
    button:SetScale(scale)
    button:ClearAllPoints()
    button:SetPoint("BOTTOMLEFT", UIParent, "CENTER", x / scale - width / 2, y / scale + height / 2 + lift())
    button:SetShown(GameGroup.InRaid() == true and Core.Enabled("raid"))
end

local function attach()
    if button then return true end
    local Skeleton = ns.Skeleton
    local holder = Skeleton and Skeleton.Root("raid")
    if not holder then return false end
    button = Widgets.Button(holder, BUTTON_WIDTH, BUTTON_HEIGHT, Text.Get("readyTitle"))
    button:SetPoint("BOTTOMLEFT", holder, "TOPLEFT", 0, lift())
    button:SetScript("OnClick", ReadinessWindow.Toggle)
    help(button)
    local mark = button:CreateTexture(nil, "ARTWORK")
    mark:SetSize(14, 14)
    mark:SetPoint("LEFT", button, "LEFT", 5, 0)
    mark:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    Core.Fit(button.label, Text.Get("readyTitle"), BUTTON_WIDTH - 42, nil, SMALLEST)
    if not button:IsProtected() then
        Core.OnOption("raidHorizontal", function()
            local function place()
                if floating then return end
                button:ClearAllPoints()
                button:SetPoint("BOTTOMLEFT", holder, "TOPLEFT", 0, lift())
            end
            if Core.InCombat() then Core.AfterCombat("BayzUIUF.readiness.place", place) else place() end
        end)
    end
    if button:IsProtected() then
        floating = true
        button:SetParent(UIParent)
        float()
        Core.On("GROUP_ROSTER_UPDATE", float)
        Core.On("PLAYER_ENTERING_WORLD", float)
        Core.On("PLAYER_REGEN_ENABLED", float)
        Core.OnOption({ "scale", "raidHorizontal", "enabled" }, float)
    end
    return true
end

function ReadinessWindow.Button()
    return button
end

function ReadinessWindow.Start()
    Text.OnLanguage(relabel)
    if ns.Skeleton and ns.Skeleton.ResetSpots and type(hooksecurefunc) == "function" then
        hooksecurefunc(ns.Skeleton, "ResetSpots", function()
            if Core.db then Core.db.readyWindowScale = nil end
            fitWindow()
        end)
    end
    Core.OnOption("readyWarnMinutes", countdowns)

    if Core.InCombat() then
        Core.AfterCombat("BayzUIUF.readiness.button", attach)
    else
        attach()
    end
end
