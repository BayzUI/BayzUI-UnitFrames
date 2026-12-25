local ADDON, ns = ...

local type, pairs, tostring, pcall, rawget = type, pairs, tostring, pcall, rawget
local floor, format = math.floor, string.format
local CreateFrame, UIParent = CreateFrame, UIParent

local Core = ns.Core
local Skeleton = {}

local LAYOUT, SIZES, KINDS = Core.LAYOUT, Core.SIZES, Core.KINDS
local SINGLE_KEYS, FRAME_KEYS = Core.SINGLE_KEYS, Core.FRAME_KEYS
local PARTY_SLOTS, RAID_GROUPS, RAID_SLOTS = LAYOUT.partySlots, LAYOUT.raidGroups, LAYOUT.raidSlots
local QUEUE = "BayzUIUF.skeleton"
local ROLE_ORDER = "TANK,HEALER,DAMAGER,NONE"
local PARTY_DRIVER, RAID_DRIVER = "[group:raid] hide; show", "[group:raid] show; hide"
local FOLLOWERS = { target = "targettarget", player = "pet" }
local WHEEL_UP, WHEEL_DOWN = "CTRL-MOUSEWHEELUP", "CTRL-MOUSEWHEELDOWN"

local partyW, partyH = Core.FrameSize("party")
local raidW, raidH = Core.FrameSize("raid")
local petW, petH = Core.FrameSize("groupPet")
local raidPetW, raidPetH = Core.FrameSize("raidPet")

local RAID_STEP = raidH + LAYOUT.raidGap + LAYOUT.raidPetRoom
local ROW_STEP = raidH + LAYOUT.raidGroupGap + LAYOUT.raidPetRoom
local PET_TAIL = raidPetH

local GROUP_PET = [[
    local pet = self:GetFrameRef("pet")
    if not pet then return end
    local owner, unit = self:GetAttribute("unit"), nil
    if owner == "player" then
        unit = "pet"
    elseif owner then
        local group, index = owner:match("^(%a+)(%d+)$")
        if index and (group == "party" or group == "raid") then unit = group .. "pet" .. index end
    end
    if pet:GetAttribute("unit") ~= unit then
        pet:Hide(true)
        pet:SetAttribute("unit", unit)
        if unit and UnitExists(unit) then pet:Show(true) end
    end
]]

local roots = {}
local buttons = {}
local defs = {}
local lists = { single = {}, party = {}, partyPet = {}, raid = {}, raidPet = {}, all = {} }
local partyHolder, partyHeader, raidHolder, sizeButton
local raidHeaders, labels = {}, {}
local started, made = false, false
local written, plan = {}, {}
local sortSerial = 0
local moving, wheelOn = nil, false
local wasShown = {}

local N = { enabled = {}, w = {}, h = {}, watch = {}, scale = {}, x = {}, y = {} }
for i = 1, #FRAME_KEYS do
    local key = FRAME_KEYS[i]
    for prefix, names in pairs(N) do names[key] = prefix .. "." .. key end
end

local wishes = {
    editing = false, scale = 1, portraits = true,
    partyHorizontal = false, partyShowPlayer = true, partyRoleOrder = true, partyInRaid = false,
    raidHorizontal = false,
    partyBuffRoom = 41, partyDebuffSide = 88, partyDebuffAbove = 23,
}
for i = 1, #FRAME_KEYS do wishes[N.enabled[FRAME_KEYS[i]]] = true end
local OPTIONS = {
    "scale", "portraits", "partyHorizontal", "partyShowPlayer", "partyRoleOrder", "partyInRaid", "raidHorizontal",
}
local RANGES = {
    scale = Core.LIMITS.scale, partyBuffRoom = { 0, 200 }, partyDebuffSide = { 0, 400 }, partyDebuffAbove = { 0, 200 },
}

local function plain(value)
    if type(issecretvalue) == "function" and issecretvalue(value) then return false end
    return type(value) == "number" and value == value and value - value == 0
end

local function singleSize(key)
    local kind = KINDS[key]
    local size = SIZES[kind]
    local _, height = Core.FrameSize(kind)
    local width = size.w
    if size.portrait and wishes.portraits then width = width + height end
    return width, height
end

local function partySize()
    local slots = wishes.partyShowPlayer and PARTY_SLOTS or PARTY_SLOTS - 1
    local room = wishes.partyBuffRoom
    if wishes.partyHorizontal then
        return slots * partyW + (slots - 1) * LAYOUT.partyGap, partyH + room
    end
    return partyW, slots * partyH + (slots - 1) * (LAYOUT.partyGap + room)
end

local function raidSize()
    if wishes.raidHorizontal then
        return LAYOUT.raidNumber + RAID_SLOTS * raidW + (RAID_SLOTS - 1) * LAYOUT.raidGap,
            (RAID_GROUPS - 1) * ROW_STEP + raidH + PET_TAIL
    end
    return RAID_GROUPS * raidW + (RAID_GROUPS - 1) * LAYOUT.raidGroupGap,
        LAYOUT.raidLabel + (RAID_SLOTS - 1) * RAID_STEP + raidH + PET_TAIL
end

local function raidGroupSpot(sub)
    if wishes.raidHorizontal then return LAYOUT.raidNumber, -(sub - 1) * ROW_STEP end
    return (sub - 1) * (raidW + LAYOUT.raidGroupGap), -LAYOUT.raidLabel
end

function Skeleton.Size(rootKey)
    if rootKey == "party" then return partySize() end
    if rootKey == "raid" then return raidSize() end
    if KINDS[rootKey] then return singleSize(rootKey) end
    return nil
end

function Skeleton.SlotSpot(group, slot, sub)
    if type(slot) ~= "number" then return nil end
    if group == "party" then
        if wishes.partyHorizontal then return (slot - 1) * (partyW + LAYOUT.partyGap), 0 end
        return 0, -(slot - 1) * (partyH + LAYOUT.partyGap + wishes.partyBuffRoom)
    elseif group == "raid" and type(sub) == "number" then
        local x, y = raidGroupSpot(sub)
        if wishes.raidHorizontal then return x + (slot - 1) * (raidW + LAYOUT.raidGap), y end
        return x, y - (slot - 1) * RAID_STEP
    end
    return nil
end

function Skeleton.PetSpot()
    if wishes.partyHorizontal then
        return "BOTTOMLEFT", "TOPLEFT", 0, LAYOUT.groupPetGap + wishes.partyDebuffAbove
    end
    return "LEFT", "RIGHT", LAYOUT.groupPetGap + wishes.partyDebuffSide, 0
end

function Skeleton.RaidPetSpot()
    return "TOPLEFT", "BOTTOMLEFT", 0, 0
end

function Skeleton.LabelSpot(sub)
    if type(sub) ~= "number" then return nil end
    local x, y = raidGroupSpot(sub)
    local Text = ns.Text
    if wishes.raidHorizontal then return "RIGHT", x - 3, y - raidH / 2, tostring(sub) end
    return "BOTTOMLEFT", x + 2, y + 2, Text and Text.Get("raidGroup", sub) or tostring(sub)
end

function Skeleton.Spot(rootKey)
    local db = Core.db
    local spot = db and db.positions and db.positions[rootKey]
    if type(spot) == "table" and plain(spot[1]) and plain(spot[2]) then return spot[1], spot[2] end
    spot = Core.SPOTS[rootKey]
    if spot then return spot[1], spot[2] end
    return nil
end

function Skeleton.OwnScale(rootKey)
    local db = Core.db
    local value = db and db.frameScales and db.frameScales[rootKey]
    if not plain(value) then return 1 end
    local range = Core.LIMITS.frameScale
    if value < range[1] then return range[1] end
    if value > range[2] then return range[2] end
    return value
end

local function compute()
    local editing = wishes.editing
    for i = 1, #SINGLE_KEYS do
        local key = SINGLE_KEYS[i]
        plan[N.w[key]], plan[N.h[key]] = singleSize(key)
        plan[N.watch[key]] = wishes[N.enabled[key]] and not editing
    end
    for i = 1, #FRAME_KEYS do
        local key = FRAME_KEYS[i]
        plan[N.scale[key]] = wishes.scale * Skeleton.OwnScale(key)
        plan[N.x[key]], plan[N.y[key]] = Skeleton.Spot(key)
    end

    plan.partyShowPlayer = wishes.partyShowPlayer
    plan.partyOrder = wishes.partyRoleOrder and ROLE_ORDER or false
    plan.partyGroupBy = wishes.partyRoleOrder and "ASSIGNEDROLE" or false
    if wishes.partyHorizontal then
        plan.partyPoint, plan.partyX, plan.partyY = "LEFT", LAYOUT.partyGap, 0
    else
        plan.partyPoint, plan.partyX, plan.partyY = "TOP", 0, -(LAYOUT.partyGap + wishes.partyBuffRoom)
    end
    plan.partyW, plan.partyH = partySize()
    plan.partySort = sortSerial
    plan.petPoint, plan.petTo, plan.petX, plan.petY = Skeleton.PetSpot()
    if editing or not wishes[N.enabled.party] then
        plan.partyMode = "off"
    elseif wishes.partyInRaid then
        plan.partyMode = "shown"
    else
        plan.partyMode = "driver"
    end

    plan.raidHorizontal = wishes.raidHorizontal
    plan.raidW, plan.raidH = raidSize()
    plan.raidMode = (wishes[N.enabled.raid] and not editing) and "driver" or "off"
end

local function differs()
    for key, value in pairs(plan) do
        if written[key] ~= value then return true end
    end
    return false
end

local function showLabel(sub)
    local label, first = labels[sub], lists.raid[(sub - 1) * RAID_SLOTS + 1]
    if label and first then label:SetShown(first:IsShown()) end
end

local function placeLabel(sub)
    local label = labels[sub]
    if not label then return end
    local point, x, y, text = Skeleton.LabelSpot(sub)
    label:ClearAllPoints()
    label:SetPoint(point, raidHolder, "TOPLEFT", x, y)
    label:SetText(text)
end

local function placeLabels()
    for sub = 1, RAID_GROUPS do placeLabel(sub) end
end

local PARTY_WRITES = {
    { "partyShowPlayer", "showPlayer" }, { "partyOrder", "groupingOrder" }, { "partyGroupBy", "groupBy" },
    { "partyPoint", "point" }, { "partyX", "xOffset" }, { "partyY", "yOffset" },
}

local function writeParty()
    local attributes = false
    for i = 1, #PARTY_WRITES do
        local key = PARTY_WRITES[i][1]
        if written[key] ~= plan[key] then attributes = true end
    end
    local resize = written.partyW ~= plan.partyW or written.partyH ~= plan.partyH
    if not attributes and not resize and written.partySort == plan.partySort then return end

    local shown = partyHeader:IsShown()
    if shown then partyHeader:Hide() end
    if resize then
        partyHolder:SetSize(plan.partyW, plan.partyH)
        written.partyW, written.partyH = plan.partyW, plan.partyH
    end
    if attributes then
        local turned = written.partyPoint ~= plan.partyPoint or written.partyX ~= plan.partyX
            or written.partyY ~= plan.partyY
        for i = 1, #PARTY_WRITES do
            local key, name = PARTY_WRITES[i][1], PARTY_WRITES[i][2]
            local value = plan[key]
            if written[key] ~= value then
                partyHeader:SetAttribute(name, value or nil)
                written[key] = value
            end
        end
        if turned then
            for slot = 1, #lists.party do lists.party[slot]:ClearAllPoints() end
        end
    end
    written.partySort = plan.partySort
    if shown then partyHeader:Show() end
end

local function writeRaid()
    local horizontal = plan.raidHorizontal
    local turned = written.raidHorizontal ~= horizontal
    local resize = written.raidW ~= plan.raidW or written.raidH ~= plan.raidH
    if not turned and not resize then return end

    for sub = 1, RAID_GROUPS do
        local header = raidHeaders[sub]
        wasShown[sub] = header:IsShown()
        if wasShown[sub] then header:Hide() end
    end
    if turned then
        for sub = 1, RAID_GROUPS do
            local header = raidHeaders[sub]
            header:SetAttribute("point", horizontal and "LEFT" or "TOP")

            header:SetAttribute("xOffset", horizontal and LAYOUT.raidGap or 0)
            header:SetAttribute("yOffset", horizontal and 0 or -(LAYOUT.raidGap + LAYOUT.raidPetRoom))
            for slot = 1, RAID_SLOTS do
                local button = lists.raid[(sub - 1) * RAID_SLOTS + slot]
                if button then button:ClearAllPoints() end
            end
            local x, y = raidGroupSpot(sub)
            header:ClearAllPoints()
            header:SetPoint("TOPLEFT", raidHolder, "TOPLEFT", x, y)
        end
        written.raidHorizontal = horizontal
        placeLabels()
    end
    if resize then
        raidHolder:SetSize(plan.raidW, plan.raidH)
        written.raidW, written.raidH = plan.raidW, plan.raidH
    end
    for sub = 1, RAID_GROUPS do
        if wasShown[sub] then raidHeaders[sub]:Show() end
    end
end

local function writePets()
    if written.petPoint == plan.petPoint and written.petTo == plan.petTo and written.petX == plan.petX
        and written.petY == plan.petY then
        return
    end
    for slot = 1, #lists.partyPet do
        local pet, member = lists.partyPet[slot], lists.party[slot]
        pet:ClearAllPoints()
        pet:SetPoint(plan.petPoint, member, plan.petTo, plan.petX, plan.petY)
    end
    written.petPoint, written.petTo, written.petX, written.petY = plan.petPoint, plan.petTo, plan.petX, plan.petY
end

local function writeSingles()
    for i = 1, #SINGLE_KEYS do
        local key = SINGLE_KEYS[i]
        local button = roots[key]
        local w, h = plan[N.w[key]], plan[N.h[key]]
        if written[N.w[key]] ~= w or written[N.h[key]] ~= h then
            button:SetSize(w, h)
            written[N.w[key]], written[N.h[key]] = w, h
        end
        local watch = plan[N.watch[key]]
        if written[N.watch[key]] ~= watch then
            if watch then
                RegisterUnitWatch(button)
            else
                UnregisterUnitWatch(button)
                button:Hide()
            end
            written[N.watch[key]] = watch
        end
    end
end

local function writeSpots()
    for i = 1, #FRAME_KEYS do
        local key = FRAME_KEYS[i]
        local scale, x, y = plan[N.scale[key]], plan[N.x[key]], plan[N.y[key]]
        if written[N.scale[key]] ~= scale or written[N.x[key]] ~= x or written[N.y[key]] ~= y then
            local root = roots[key]
            root:SetScale(scale)
            root:ClearAllPoints()
            root:SetPoint("CENTER", UIParent, "CENTER", x / scale, y / scale)
            written[N.scale[key]], written[N.x[key]], written[N.y[key]] = scale, x, y
        end
    end
end

local function writeHolder(holder, key, driver)
    local mode = plan[key]
    if written[key] == mode then return end
    if written[key] == "driver" then UnregisterStateDriver(holder, "visibility") end
    if mode == "driver" then
        RegisterStateDriver(holder, "visibility", driver)
    elseif mode == "shown" then
        holder:Show()
    else
        holder:Hide()
    end
    written[key] = mode
end

local function write()
    compute()
    writeParty()
    writeRaid()
    writePets()
    writeSingles()
    writeSpots()
    writeHolder(partyHolder, "partyMode", PARTY_DRIVER)
    writeHolder(raidHolder, "raidMode", RAID_DRIVER)
    for sub = 1, RAID_GROUPS do showLabel(sub) end
end

local View
local listeners = {}

local function tell(what, key, detail)
    for i = 1, #listeners do Core.Call(listeners[i], what, key, detail) end
end

local function onShow(button)
    local def = defs[button]
    if View then
        if def.group then View.Bind(button, button:GetAttribute("unit")) end
        View.Visible(button, true)
    end
    if def.first then showLabel(def.sub) end
end

local function onHide(button)
    local def = defs[button]
    if View then
        View.Visible(button, false)
        if def.group then View.Bind(button, nil) end
    end
    if def.first then showLabel(def.sub) end
end

local function onAttribute(button, name, value)
    if name == "unit" and View and button:IsVisible() then View.Bind(button, value) end
end

local function onEnter(button)
    if View then View.Hover(button, true) end
    if listeners[1] then tell("enter", defs[button].key) end
end

local function onLeave(button)
    if View then View.Hover(button, false) end
    if listeners[1] then tell("leave", defs[button].key) end
end

local function onDown(button, mouseButton)
    if listeners[1] then tell("down", defs[button].key, mouseButton) end
end

local function onUp(button, mouseButton)
    if listeners[1] then tell("up", defs[button].key, mouseButton) end
end

local handOver

local function handOverLate() handOver(true) end

handOver = function(late)
    View = ns.View
    if not View then

        if not late then Core.Next("BayzUIUF.skeleton.view", handOverLate) end
        return
    end
    local all = lists.all
    for i = 1, #all do
        local button = all[i]
        local def = defs[button]
        View.Adopt(button, def)
        if not def.group then
            View.Bind(button, def.unit)
        elseif button:IsVisible() then
            View.Bind(button, button:GetAttribute("unit"))
        end
        View.Visible(button, button:IsVisible())
    end
end

local passThrough, clickCast

local function prepare(button, def)
    button:SetAttribute("*type1", "target")
    button:SetAttribute("*type2", "togglemenu")
    button:RegisterForClicks("AnyUp")

    if passThrough and type(button.SetPassThroughButtons) == "function" then
        pcall(button.SetPassThroughButtons, button, "MiddleButton", "Button4", "Button5")
    end
    button:SetMovable(true)
    button:SetClampedToScreen(true)
    clickCast[button] = true
    button:HookScript("OnShow", onShow)
    button:HookScript("OnHide", onHide)
    button:HookScript("OnEnter", onEnter)
    button:HookScript("OnLeave", onLeave)
    button:HookScript("OnMouseDown", onDown)
    button:HookScript("OnMouseUp", onUp)
    if def.follows then button:HookScript("OnAttributeChanged", onAttribute) end
    defs[button] = def
    buttons[def.key] = button
    local list = lists[def.list]
    list[#list + 1] = button
    lists.all[#lists.all + 1] = button
end

local function newHeader(name, holder, width, height, slots)
    local header = CreateFrame("Frame", name, holder, "SecureGroupHeaderTemplate")
    header:Hide()
    header:SetAttribute("template", "SecureUnitButtonTemplate")
    header:SetAttribute("templateType", "Button")
    header:SetAttribute("initialConfigFunction", format("self:SetWidth(%d) self:SetHeight(%d)", width, height))
    header:SetAttribute("showSolo", false)
    header:SetAttribute("sortMethod", "INDEX")
    header:SetAttribute("unitsPerColumn", slots)
    header:SetAttribute("maxColumns", 1)
    return header
end

local function makeButtons(header, count)
    header:SetAttribute("startingIndex", 1 - count)
    header:Show()
    header:Hide()
end

local function child(header, index)
    local button = header:GetAttribute("child" .. index)
    if type(button) ~= "table" then button = rawget(header, index) end
    if type(button) == "table" then return button end
    return nil
end

local function onWheel(_, mouseButton, down)
    if down == false then return end
    tell("wheel", nil, mouseButton == "WheelUp" and 1 or -1)
end

local function build()
    if made then return end
    made = true
    passThrough = rawget(_G, "ClickCastHeader") == nil
    clickCast = rawget(_G, "ClickCastFrames")
    if type(clickCast) ~= "table" then
        clickCast = {}
        _G.ClickCastFrames = clickCast
    end

    for i = 1, #SINGLE_KEYS do
        local key = SINGLE_KEYS[i]
        local button = CreateFrame("Button", "BayzUIUF_" .. key, UIParent, "SecureUnitButtonTemplate")
        button:Hide()
        button:SetAttribute("unit", key)
        prepare(button, { key = key, kind = KINDS[key], root = key, unit = key, list = "single" })
        roots[key] = button
    end

    partyHolder = CreateFrame("Frame", "BayzUIUF_PartyHolder", UIParent, "SecureHandlerStateTemplate")
    partyHolder:SetMovable(true)
    partyHolder:SetClampedToScreen(true)
    roots.party = partyHolder
    partyHeader = newHeader("BayzUIUF_PartyHeader", partyHolder, partyW, partyH, PARTY_SLOTS)
    partyHeader:SetPoint("TOPLEFT", partyHolder, "TOPLEFT", 0, 0)
    partyHeader:SetAttribute("showParty", true)
    partyHeader:SetAttribute("showRaid", false)

    raidHolder = CreateFrame("Frame", "BayzUIUF_RaidHolder", UIParent, "SecureHandlerStateTemplate")
    raidHolder:SetMovable(true)
    raidHolder:SetClampedToScreen(true)
    roots.raid = raidHolder
    local muted = Core.PALETTE.textMuted
    for sub = 1, RAID_GROUPS do
        local header = newHeader("BayzUIUF_RaidGroup" .. sub, raidHolder, raidW, raidH, RAID_SLOTS)
        header:SetAttribute("showRaid", true)
        header:SetAttribute("showParty", false)
        header:SetAttribute("showPlayer", true)
        header:SetAttribute("groupFilter", tostring(sub))
        raidHeaders[sub] = header
        local label = raidHolder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetTextColor(muted[1], muted[2], muted[3])
        label:Hide()
        labels[sub] = label
    end

    compute()
    writeParty()
    writeRaid()

    partyHolder:Show()
    raidHolder:Show()
    makeButtons(partyHeader, PARTY_SLOTS)
    for slot = 1, PARTY_SLOTS do
        local member = child(partyHeader, slot)
        if member then
            prepare(member, {
                key = "party" .. slot, kind = "party", root = "party", group = "party", slot = slot,
                list = "party", follows = true,
            })
            local pet = CreateFrame("Button", "BayzUIUF_PartyPetsUnitButton" .. slot, member, "SecureUnitButtonTemplate")
            pet:Hide()
            pet:SetSize(petW, petH)
            prepare(pet, {
                key = "partyPet" .. slot, kind = "groupPet", root = "party", group = "party", slot = slot,
                pet = true, list = "partyPet", follows = true,
            })
            SecureHandlerSetFrameRef(member, "pet", pet)
            member:SetAttribute("refreshUnitChange", GROUP_PET)
            RegisterUnitWatch(pet)
        end
    end
    partyHeader:SetAttribute("startingIndex", 1)
    partyHeader:Show()

    local petPoint, petTo, petX, petY = Skeleton.RaidPetSpot()
    for sub = 1, RAID_GROUPS do
        local header = raidHeaders[sub]
        makeButtons(header, RAID_SLOTS)
        for slot = 1, RAID_SLOTS do
            local member = child(header, slot)
            if member then
                prepare(member, {
                    key = "raid" .. sub .. "_" .. slot, kind = "raid", root = "raid", group = "raid", slot = slot,
                    sub = sub, first = slot == 1, list = "raid", follows = true,
                })
                local n = (sub - 1) * RAID_SLOTS + slot
                local pet = CreateFrame("Button", "BayzUIUF_RaidPetsUnitButton" .. n, member, "SecureUnitButtonTemplate")
                pet:Hide()
                pet:SetSize(raidPetW, raidPetH)
                pet:SetPoint(petPoint, member, petTo, petX, petY)
                prepare(pet, {
                    key = "raidPet" .. n, kind = "raidPet", root = "raid", group = "raid", slot = slot, sub = sub,
                    pet = true, list = "raidPet", follows = true,
                })
                SecureHandlerSetFrameRef(member, "pet", pet)
                member:SetAttribute("refreshUnitChange", GROUP_PET)
                RegisterUnitWatch(pet)
            end
        end
        header:SetAttribute("startingIndex", 1)
        header:Show()
    end

    sizeButton = CreateFrame("Button", "BayzUIUnitFramesQuickSize")
    sizeButton:Hide()
    sizeButton:RegisterForClicks("AnyDown", "AnyUp")
    sizeButton:SetScript("OnClick", onWheel)

    write()
    handOver()
end

local function settle()
    if made then write() else build() end
end

function Skeleton.Want(key, value)
    local now = wishes[key]
    if now == nil then
        Core.Error("BayzUI - Unit Frames: Skeleton.Want, no wish " .. tostring(key))
        return false
    end
    if type(value) ~= type(now) then return false end
    local range = RANGES[key]
    if range then
        if not plain(value) then return false end
        if value < range[1] then value = range[1] elseif value > range[2] then value = range[2] end
    end
    if now == value then return false end
    wishes[key] = value
    return true
end

function Skeleton.Apply()
    if not made then
        if started then Core.NoteAfterCombat() end
        return started
    end
    compute()
    if not differs() then return false end
    if Core.InCombat() then
        Core.NoteAfterCombat()
        Core.AfterCombat(QUEUE, settle)
        return true
    end
    write()
    return false
end

function Skeleton.Pending()
    if not made then return started end
    compute()
    return differs()
end

function Skeleton.Editing(on)
    if Skeleton.Want("editing", on and true or false) then Skeleton.Apply() end
end

function Skeleton.Button(viewKey) return buttons[viewKey] end

function Skeleton.Root(rootKey) return roots[rootKey] end

function Skeleton.Buttons(group) return lists[group or "all"] end

function Skeleton.SetSpot(rootKey, x, y)
    local db = Core.db
    if not db or not Core.SPOTS[rootKey] or not plain(x) or not plain(y) then return false end
    x, y = floor(x + 0.5), floor(y + 0.5)
    local oldX, oldY = Skeleton.Spot(rootKey)
    db.positions[rootKey] = { x, y }
    local follower = FOLLOWERS[rootKey]
    if follower and (x ~= oldX or y ~= oldY) then
        local followerX, followerY = Skeleton.Spot(follower)
        db.positions[follower] = { followerX + x - oldX, followerY + y - oldY }
    end
    Skeleton.Apply()
    return true
end

function Skeleton.SetOwnScale(rootKey, value)
    local db = Core.db
    if not db or not Core.SPOTS[rootKey] or not plain(value) then return false end
    local range = Core.LIMITS.frameScale
    if value < range[1] then value = range[1] elseif value > range[2] then value = range[2] end
    db.frameScales[rootKey] = value ~= 1 and value or nil
    Skeleton.Apply()
    return true
end

function Skeleton.ResetSpots()
    local db = Core.db
    if not db then return end
    for key in pairs(db.positions) do db.positions[key] = nil end
    for key in pairs(db.frameScales) do db.frameScales[key] = nil end
    if db.firstLayout then Core.FirstLayout(db) end
    Skeleton.Apply()
end

local onCombat

local function watchCombat()
    if moving or wheelOn then
        Core.On("PLAYER_REGEN_DISABLED", onCombat)
    else
        Core.Off("PLAYER_REGEN_DISABLED", onCombat)
    end
end

function Skeleton.OnMouse(fn)
    if type(fn) ~= "function" then return end
    for i = 1, #listeners do
        if listeners[i] == fn then return end
    end
    listeners[#listeners + 1] = fn
end

local DROP_QUEUE = "Skeleton.drop"
local WHEEL_QUEUE = "Skeleton.wheel"
local pendingDrop
local pendingWheelOff = false

local function finishDrop(rootKey)
    local root = roots[rootKey]
    if not root then return end
    root:StopMovingOrSizing()

    local x, y = root:GetCenter()
    local centreX, centreY = UIParent:GetCenter()
    local scale = root:GetScale()
    written[N.x[rootKey]] = nil
    if plain(x) and plain(y) and plain(centreX) and plain(centreY) and plain(scale) then
        Skeleton.SetSpot(rootKey, x * scale - centreX, y * scale - centreY)
    else
        Skeleton.Apply()
    end
end

local function flushDrop()
    local rootKey = pendingDrop
    if not rootKey or Core.InCombat() then return end
    pendingDrop = nil
    finishDrop(rootKey)
end

local function flushWheelOff()
    if not pendingWheelOff or Core.InCombat() then return end
    pendingWheelOff = false
    if wheelOn then
        Skeleton.WheelKeys(false)
    end
end

function Skeleton.Move(rootKey)
    local root = roots[rootKey]
    if not root or moving or Core.InCombat() then return false end
    if pendingDrop then flushDrop() end
    if not pcall(root.StartMoving, root) then return false end
    moving = rootKey
    watchCombat()
    return true
end

function Skeleton.Drop()
    local rootKey = moving
    if not rootKey then return nil end
    moving = nil
    watchCombat()
    if Core.InCombat() then
        pendingDrop = rootKey
        Core.AfterCombat(DROP_QUEUE, flushDrop)
        return rootKey
    end
    finishDrop(rootKey)
    return rootKey
end

function Skeleton.WheelKeys(on)
    on = on and true or false
    if not sizeButton then return false end
    if on then pendingWheelOff = false end
    if on == wheelOn then return true end
    if Core.InCombat() then
        if not on and wheelOn then
            pendingWheelOff = true
            Core.AfterCombat(WHEEL_QUEUE, flushWheelOff)
        end
        return false
    end
    pendingWheelOff = false
    if on then
        SetOverrideBindingClick(sizeButton, true, WHEEL_UP, "BayzUIUnitFramesQuickSize", "WheelUp")
        SetOverrideBindingClick(sizeButton, true, WHEEL_DOWN, "BayzUIUnitFramesQuickSize", "WheelDown")
    else
        ClearOverrideBindings(sizeButton)
    end
    wheelOn = on
    watchCombat()
    return true
end

onCombat = function()
    if moving then Skeleton.Drop() end
    if wheelOn then Skeleton.WheelKeys(false) end
end

function Skeleton.Carry(frame, unit)
    if type(frame) ~= "table" or type(frame.SetAttribute) ~= "function" or defs[frame] then return false end
    if unit ~= nil and type(unit) ~= "string" then return false end
    -- a frame over an aura icon can become forbidden: every method but IsForbidden raises then
    local known, forbidden = pcall(frame.IsForbidden, frame)
    if not known or forbidden then return false end
    if Core.InCombat() then
        local ok, protected = pcall(frame.IsProtected, frame)
        if not ok or protected then return false end
    end
    return (pcall(frame.SetAttribute, frame, "unit", unit))
end

local function onOption(key, value, _, frameKey)
    if key == "enabled" then key = N.enabled[frameKey] end
    if key and Skeleton.Want(key, value) then Skeleton.Apply() end
end

local function onRoles()
    if not made or not wishes.partyRoleOrder or not wishes[N.enabled.party] then return end
    sortSerial = sortSerial + 1
    Core.AfterCombat(QUEUE, settle)
end

local function onLanguage()
    if made then placeLabels() end
end

function Skeleton.Start()
    if started then return end
    started = true
    for i = 1, #OPTIONS do wishes[OPTIONS[i]] = Core.Option(OPTIONS[i]) end
    for i = 1, #FRAME_KEYS do wishes[N.enabled[FRAME_KEYS[i]]] = Core.Enabled(FRAME_KEYS[i]) end
    Core.OnOption(OPTIONS, onOption)
    Core.OnOption("enabled", onOption)
    Core.On("PLAYER_ROLES_ASSIGNED", onRoles)
    if ns.Text then ns.Text.OnLanguage(onLanguage) end
    Core.AfterCombat(QUEUE, settle)
end

Core.Module("Skeleton", Skeleton)
