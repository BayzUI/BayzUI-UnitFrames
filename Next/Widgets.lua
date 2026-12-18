local ADDON, ns = ...

local type, tonumber, tostring, pcall, rawget, setmetatable = type, tonumber, tostring, pcall, rawget, setmetatable
local CreateFrame = CreateFrame

local Core = ns.Core
local W = Core.Module("Widgets", {})

local PALETTE = Core.PALETTE
local ICON = Core.MEDIA .. "Icon"
W.ICON = ICON

local HEADER_HEIGHT, CLOSE_SIZE, TOP_LEVEL = 58, 22, 260
local SMALLEST = 8

local kept = setmetatable({}, { __mode = "k" })

local Look = ns.BzLook or rawget(_G, "BayzUILook")
local function looks()
    return type(Look) == "table" and type(Look.Plate) == "function" and type(Look.Panel) == "function"
end

local function skin(part, ...)
    local s = ns.Skin
    if type(s) ~= "table" or (tonumber(s.version) or 0) < 3 then return false end
    local fn = s[part]
    if type(fn) ~= "function" then return false end
    return (pcall(fn, ...))
end

local function paint(host, layer, color, alpha)
    local tex = host:CreateTexture(nil, layer)
    tex:SetColorTexture(color[1], color[2], color[3], alpha or color[4] or 1)
    return tex
end

local function tint(list, color, alpha)
    for i = 1, #list do list[i]:SetColorTexture(color[1], color[2], color[3], alpha or color[4] or 1) end
end

local function edges(host, layer, color, size)
    local top, bottom = paint(host, layer, color), paint(host, layer, color)
    local left, right = paint(host, layer, color), paint(host, layer, color)
    top:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", host, "TOPRIGHT", 0, 0)
    top:SetHeight(size)
    bottom:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", 0, 0)
    bottom:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", 0, 0)
    bottom:SetHeight(size)
    left:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", 0, 0)
    left:SetWidth(size)
    right:SetPoint("TOPRIGHT", host, "TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", 0, 0)
    right:SetWidth(size)
    return { top, bottom, left, right }
end

local SURFACES = {
    window = { fill = "bgPrimary", edge = "border", part = "Window", panel = "window" },
    card = { fill = "bgSecondary", edge = "border", part = "Card", panel = "card" },
    input = { fill = "bgInput", edge = "border", part = "Input", panel = "input" },
    mover = { fill = "accent", alpha = 0.18, edge = "accent", size = 2 },
}

function W.Surface(frame, kind)
    if type(frame) ~= "table" then return frame end
    local state = kept[frame]
    if not state then
        state = {}
        kept[frame] = state
    end
    if state.surface then return frame end
    local look = SURFACES[kind] or SURFACES.window
    state.surface = true
    if look.panel and looks() then
        state.panel = Look.Panel(frame, look.panel)
        return frame
    end
    if look.part and skin(look.part, frame) then return frame end
    state.fill = paint(frame, "BACKGROUND", PALETTE[look.fill], look.alpha)
    state.fill:SetAllPoints(frame)
    state.edges = edges(frame, "BORDER", PALETTE[look.edge], look.size or 1)
    return frame
end

local LABELS = {
    body = { "GameFontHighlightSmall", "textBody" },
    muted = { "GameFontHighlightSmall", "textMuted" },
    accent = { "GameFontNormal", "accent" },
    warning = { "GameFontHighlightSmall", "warning" },
    title = { "GameFontNormalLarge", "accent" },
}

function W.Label(parent, text, kind)
    local look = LABELS[kind] or LABELS.body
    local label = parent:CreateFontString(nil, "OVERLAY", look[1])
    local color = PALETTE[look[2]]
    label:SetTextColor(color[1], color[2], color[3])
    label:SetJustifyH("LEFT")
    if text ~= nil then label:SetText(tostring(text)) end
    return label
end

function W.TipName(tip)
    if type(tip) ~= "table" then return end
    tip:AddDoubleLine(" ", Core.TITLE, 0, 0, 0, 0.5, 0.5, 0.5)
    tip:Show()
    local sizer = rawget(_G, "BayzUITooltipTagSizer")
    if type(sizer) == "table" and type(sizer.Refit) == "function" then pcall(sizer.Refit, tip) end
end

local function buttonLook(button)
    local state = kept[button]
    if state.plate then

        state.plate:SetTone((not state.usable and "gray") or (state.active and "orange") or state.tone)
        if state.usable then
            button.label:SetTextColor(1, 1, 1)
        else
            button.label:SetTextColor(PALETTE.textMuted[1], PALETTE.textMuted[2], PALETTE.textMuted[3])
        end
        return
    end
    local color = (not state.usable and PALETTE.disabled) or (state.active and PALETTE.accent) or PALETTE.textBody
    button.label:SetTextColor(color[1], color[2], color[3])
    if not state.face then return end
    local chosen = state.active and state.usable
    local face = chosen and PALETTE.bgAccent or PALETTE.bgSecondary
    state.face:SetColorTexture(face[1], face[2], face[3], face[4])
    tint(state.rim, chosen and PALETTE.accent or PALETTE.border)
end

local function setLabel(button, text)
    local state = kept[button]
    if type(text) ~= "string" then text = text ~= nil and tostring(text) or "" end
    state.text = text
    Core.Fit(button.label, text, state.width - 10, nil, SMALLEST)
end

local function setActive(button, on)
    local state = kept[button]
    on = on and true or false
    if state.active == on then return end
    state.active = on
    if not state.face and not state.plate then skin("Select", button, on) end
    buttonLook(button)
end

local function setUsable(button, on)
    local state = kept[button]
    on = on and true or false
    if state.usable == on then return end
    state.usable = on
    if on then button:Enable() else button:Disable() end
    buttonLook(button)
end

local function pressed(button)
    if kept[button].usable then button.label:SetPoint("CENTER", button, "CENTER", 1, -1) end
end

local function released(button)
    button.label:SetPoint("CENTER", button, "CENTER", 0, 0)
end

local function flat(parent, width, height, text, tone)
    local made = CreateFrame("Button", nil, parent)
    made:SetSize(width, height)
    local state = { width = width, usable = true, active = false }
    kept[made] = state
    made.label = made:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    made.label:SetPoint("CENTER", made, "CENTER", 0, 0)
    if looks() then
        state.tone = tone == "red" and "red" or "blue"
        state.plate = Look.Plate(made, state.tone)
        made.plate = state.plate
        Look.Text(made.label)
        local glow = made:CreateTexture(nil, "HIGHLIGHT")
        glow:SetColorTexture(1, 1, 1, 0.14)
        glow:SetAllPoints(state.plate.face)
    elseif not skin("Button", made, tone) then
        state.rim = { paint(made, "BACKGROUND", PALETTE.border) }
        state.rim[1]:SetAllPoints(made)
        state.face = paint(made, "BORDER", PALETTE.bgSecondary)
        state.face:SetPoint("TOPLEFT", made, "TOPLEFT", 1, -1)
        state.face:SetPoint("BOTTOMRIGHT", made, "BOTTOMRIGHT", -1, 1)
        local glow = made:CreateTexture(nil, "HIGHLIGHT")
        glow:SetColorTexture(1, 1, 1, 0.08)
        glow:SetAllPoints(state.face)
    end
    made:SetScript("OnMouseDown", pressed)
    made:SetScript("OnMouseUp", released)
    made:SetScript("OnHide", released)
    made.SetLabel, made.SetActive, made.SetUsable = setLabel, setActive, setUsable
    buttonLook(made)
    setLabel(made, text)
    return made
end

function W.Button(parent, width, height, text)
    return flat(parent, width, height, text, nil)
end

local function hideParent(self) self:GetParent():Hide() end

function W.Close(parent, onClick)
    local close = flat(parent, CLOSE_SIZE, CLOSE_SIZE, "X", "red")
    if BayzUILook and BayzUILook.ControlIcon then
        BayzUILook.ControlIcon(close, "close", 14, close.label, true)
    end
    close:SetFrameLevel(parent:GetFrameLevel() + 3)
    close:SetScript("OnClick", type(onClick) == "function" and onClick or hideParent)
    return close
end

function W.Header(frame, title, subtitle, onMoved)
    local header = CreateFrame("Frame", nil, frame)
    local look = looks()
    local inset = look and 2 or 1
    header:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
    header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -inset, -inset)
    header:SetHeight(HEADER_HEIGHT)
    local band = paint(header, "BACKGROUND", PALETTE.bgSecondary, 0.98)
    band:SetAllPoints(header)
    local line = paint(header, "BORDER", PALETTE.accent)
    line:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, 0)
    line:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 0)
    line:SetHeight(2)
    local icon = header:CreateTexture(nil, "ARTWORK")
    icon:SetSize(28, 28)
    icon:SetPoint("TOPLEFT", header, "TOPLEFT", 14, -14)
    icon:SetTexture(ICON)
    header.title = W.Label(header, title, "title")
    header.title:SetPoint("TOPLEFT", header, "TOPLEFT", 48, -11)
    header.subtitle = W.Label(header, subtitle, "muted")
    header.subtitle:SetPoint("TOPLEFT", header.title, "BOTTOMLEFT", 0, -3)
    if look then
        local ground, mark = Look.COLORS.ink, Look.COLORS.orange
        band:SetColorTexture(ground[1], ground[2], ground[3], 1)
        line:SetColorTexture(mark[1], mark[2], mark[3], 1)
        line:SetHeight(3)
        Look.Text(header.title)
    else
        skin("Header", header, line, band)
    end

    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() frame:StartMoving() end)
    header:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        frame:SetUserPlaced(false)
        if type(onMoved) == "function" then Core.Call(onMoved, frame) end
    end)
    return header
end

local function setLit(row, on)
    local state = kept[row]
    if on and not state.glow then
        state.glow = paint(row, "BACKGROUND", PALETTE.accent, 0.18)
        state.glow:SetAllPoints(row)
    end
    if state.glow then
        if on then state.glow:Show() else state.glow:Hide() end
    end
end

function W.Row(parent, width, height)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(width, height)
    kept[row] = {}
    row.SetLit = setLit
    return row
end

local function focusOn(edit)
    local state = kept[edit]
    if state.panel then
        state.panel:SetEdge("orange")
    elseif state.edges then
        tint(state.edges, PALETTE.accent)
    end
end

local function focusOff(edit)
    local state = kept[edit]
    if state.panel then
        state.panel:SetEdge(nil)
    elseif state.edges then
        tint(state.edges, PALETTE.border)
    end
end

local function dropFocus(edit) edit:ClearFocus() end

function W.Edit(parent, width, height)
    local edit = CreateFrame("EditBox", nil, parent)
    edit:SetSize(width, height)
    edit:SetAutoFocus(false)
    edit:SetFontObject("ChatFontNormal")
    edit:SetTextColor(PALETTE.textBody[1], PALETTE.textBody[2], PALETTE.textBody[3])
    edit:SetTextInsets(8, 8, 0, 0)
    W.Surface(edit, "input")
    edit:SetScript("OnEditFocusGained", focusOn)
    edit:SetScript("OnEditFocusLost", focusOff)
    edit:SetScript("OnEscapePressed", dropFocus)
    return edit
end

function W.Raise(frame)
    if type(frame) ~= "table" then return end
    frame:SetFrameStrata("TOOLTIP")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetFrameLevel(TOP_LEVEL)
    frame:Raise()
end
