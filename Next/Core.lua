local ADDON, ns = ...

local type, pairs, next, tostring, tonumber, rawget = type, pairs, next, tostring, tonumber, rawget
local pcall, xpcall, setmetatable = pcall, xpcall, setmetatable
local floor, huge, format, tremove = math.floor, math.huge, string.format, table.remove
local GetTime, CreateFrame = GetTime, CreateFrame

local Core = {}
ns.Core = Core
_G.BayzUI_UnitFrames = ns

Core.NAME = ADDON
Core.TITLE = "BayzUI - Unit Frames"
Core.MEDIA = "Interface\\AddOns\\BayzUI-UnitFrames\\Media\\"
Core.BAR = "Interface\\Buttons\\WHITE8X8"

local FRAME_KEYS = { "player", "target", "targettarget", "focus", "pet", "party", "raid" }
Core.FRAME_KEYS = FRAME_KEYS
Core.SINGLE_KEYS = { "player", "target", "targettarget", "focus", "pet" }
Core.KINDS = {
    player = "big", target = "big", targettarget = "small", focus = "focus", pet = "pet", party = "party",
    raid = "raid",
}
Core.PORTRAIT_SIDE = { player = "LEFT", target = "RIGHT" }

local SIZES = {
    big      = { w = 232, info = 15, health = 24, power = 10, portrait = true, level = true, powerText = true },
    focus    = { w = 180, info = 13, health = 20, power = 6, level = true },
    party    = { w = 84, info = 13, health = 22, power = 6, level = true },
    small    = { w = 128, health = 20, power = 0 },
    pet      = { w = 128, health = 18, power = 5 },
    groupPet = { w = 80, health = 15, power = 0 },
    raid     = { w = 80, health = 36, power = 4, compact = true },
    raidPet  = { w = 80, health = 6, power = 0 },
}
Core.SIZES = SIZES

Core.SPOTS = {
    player       = { -270, -190 },
    target       = { 270, -190 },
    targettarget = { 480, -168 },
    focus        = { -270, -60 },
    pet          = { -486, -190 },
    party        = { -720, 120 },
    raid         = { -330, 170 },
}

Core.LAYOUT = {
    partySlots = 5,
    partyGap = 0,
    raidGroups = 8, raidSlots = 5,
    raidGap = 0,
    raidGroupGap = 0,
    raidLabel = 13,
    raidNumber = 14,
    groupPetGap = 4,
    raidPetRoom = 8,
}

local PALETTE = {
    bgPrimary    = { 0.071, 0.094, 0.122, 0.97 },
    bgSecondary  = { 0.114, 0.157, 0.192, 0.96 },
    bgInput      = { 0.047, 0.067, 0.086, 0.96 },
    bgHover      = { 0.160, 0.210, 0.260, 1.00 },
    bgAccent     = { 0.220, 0.170, 0.090, 0.96 },
    bgAccentHot  = { 0.290, 0.220, 0.110, 1.00 },
    border       = { 0.204, 0.298, 0.357, 1.00 },
    textBody     = { 0.929, 0.957, 0.969, 1.00 },
    textMuted    = { 0.655, 0.725, 0.773, 1.00 },
    accent       = { 0.949, 0.706, 0.353, 1.00 },
    accentHex    = "F2B45A",
    warning      = { 0.906, 0.486, 0.439, 1.00 },
    disabled     = { 0.388, 0.447, 0.482, 1.00 },

    frameBg      = { 0.055, 0.063, 0.086, 1.00 },
    frameEdge    = { 0.055, 0.063, 0.086, 1.00 },
    barBg        = { 0.067, 0.106, 0.169, 1.00 },
    strip        = { 0.125, 0.184, 0.271, 1.00 },
    stripLine    = { 0.973, 0.647, 0.110, 1.00 },
    stripHostile = { 0.949, 0.306, 0.306, 1.00 },
    chosen       = { 1.000, 0.847, 0.227, 1.00 },
    health       = { 0.380, 0.780, 0.420, 1.00 },
    tapped       = { 0.550, 0.550, 0.550, 1.00 },
    dead         = { 0.450, 0.450, 0.450, 1.00 },
    mana         = { 0.310, 0.450, 0.850, 1.00 },
    castbar      = { 0.949, 0.706, 0.353, 1.00 },
    castLocked   = { 0.600, 0.620, 0.660, 1.00 },
    castChannel  = { 0.420, 0.700, 0.950, 1.00 },
    kickReady    = { 1.000, 0.270, 0.200, 1.00 },
    kickCooldown = { 0.620, 0.560, 0.950, 1.00 },
    threat       = { { 1.0, 1.0, 0.47 }, { 1.0, 0.6, 0.0 }, { 1.0, 0.0, 0.0 } },

    rankGold     = { 1.000, 0.820, 0.250, 1.00 },
    rankSilver   = { 0.780, 0.820, 0.880, 1.00 },
    rankRed      = { 0.920, 0.200, 0.160, 1.00 },
}
Core.PALETTE = PALETTE

local TEXT_MODES = { "curpct", "both", "current", "percent", "deficit", "none" }
local FRIENDLY_MODES = { "default", "name", "bar" }
local PRIVACY_MODES = { "keep", "alias", "hide" }
local LANGUAGES = { "auto", "koKR", "enUS", "deDE", "frFR", "esES", "ruRU", "zhCN", "zhTW" }
Core.TEXT_MODES, Core.FRIENDLY_MODES, Core.LANGUAGES = TEXT_MODES, FRIENDLY_MODES, LANGUAGES
Core.PRIVACY_MODES = PRIVACY_MODES

local SWITCHES = {
    locked = true,
    classColor = true,
    portraits = true,
    playerCastbar = true,
    targetCastbar = true, focusCastbar = true,
    targetAuras = true,
    playerAuras = true,
    onlyMyDebuffs = false,
    comboPoints = true, druidMana = true,
    powerTicks = true,
    partyInRaid = false,
    partyDebuffs = true,
    partyBuffs = true,
    partyHorizontal = false,
    partyShowPlayer = true,
    partyRoleOrder = true,
    raidDebuffs = true, raidPower = true,
    raidHorizontal = false,
    raidBuffs = true,
    roleIcons = true,
    healPrediction = true,
    bigMyAuras = true,
    rangeFade = true, threatBorder = true,
    threatMeter = false,
    targetRange = true,
    brightGhost = false,
    cursorRing = false,
    classification = true,
    healthFX = true,
    hitFX = true,
    hideBlizzard = true,
    nameplates = true, plateCastbar = true, plateDebuffs = true, plateThreat = true,
    plateTankMode = false, plateFadeOthers = true, plateQuest = true, plateClassification = true,
    kickWarn = true,
    kickTargetOnly = false,
    kickSound = false,
    plateFriendlyGuild = true, plateFriendlyNPCs = true, plateFriendlyPets = true, plateFriendlyIcons = true,
    friendlyHideInstance = false,
    plateOverlap = true,
    readyAutoPopReadyCheck = true,
    readyAutoPopInstance = false,
    privacyEnabled = false,
    privacySelf = true,
    privacyTarget = true,
    privacyParty = true,
    privacyRaid = true,
    privacyPet = true,
    privacyPlates = true,
    privacyMeters = true,
    privacyTooltip = true,
    privacyBuffDispel = true,
    privacyChat = false,
}

local CHOICES = {
    language = { "auto", LANGUAGES },
    healthText = { "curpct", TEXT_MODES },
    smallText = { "percent", TEXT_MODES },
    partyText = { "percent", TEXT_MODES },
    raidText = { "deficit", TEXT_MODES },
    friendlyPlates = { "name", FRIENDLY_MODES },
    privacyPrimary = { "alias", PRIVACY_MODES },
    privacySecondary = { "hide", PRIVACY_MODES },
}

local TEXTS = {
    privacySelfName = "",
    privacySelfSub = "",
}

local RANGES = {
    scale = { 1, 0.6, 1.6 },
    plateScale = { 1, 0.7, 1.6 },
    readyWarnMinutes = { 3, 0, 10, true },
}
local FRAME_SCALE = { 0.5, 2 }

local DEFAULTS, ONE_OF = { enabled = {} }, {}
for key, default in pairs(SWITCHES) do DEFAULTS[key] = default end
for key, choice in pairs(CHOICES) do
    DEFAULTS[key] = choice[1]
    local set = {}
    for i = 1, #choice[2] do set[choice[2][i]] = true end
    ONE_OF[key] = set
end
for key, range in pairs(RANGES) do DEFAULTS[key] = range[1] end
for key, default in pairs(TEXTS) do DEFAULTS[key] = default end
for i = 1, #FRAME_KEYS do DEFAULTS.enabled[FRAME_KEYS[i]] = true end
Core.DEFAULTS = DEFAULTS
Core.LIMITS = {
    scale = { RANGES.scale[2], RANGES.scale[3] },
    plateScale = { RANGES.plateScale[2], RANGES.plateScale[3] },
    readyWarnMinutes = { RANGES.readyWarnMinutes[2], RANGES.readyWarnMinutes[3] },
    frameScale = FRAME_SCALE,
}

local function report(err)
    local handler = geterrorhandler()
    if type(handler) == "function" then pcall(handler, err) end
    return err
end

local function call(fn, ...)
    return xpcall(fn, report, ...)
end

function Core.Call(fn, ...) return call(fn, ...) end

function Core.Error(err) report(err) end

local function isSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value) == true
end

local function join(list, fn)
    for i = 1, #list do
        if list[i] == fn then return end
    end
    local at = list.gone and list.gone[fn]
    if at then
        list.gone[fn] = nil
        list[at] = fn
    else
        list[#list + 1] = fn
    end
    list.live = (list.live or 0) + 1
end

local function leave(list, fn)
    for i = 1, #list do
        if list[i] == fn then
            if list.rounds then
                list[i] = false
                list.gone = list.gone or {}
                list.gone[fn] = i
            else
                tremove(list, i)
            end
            list.live = list.live - 1
            return true
        end
    end
    return false
end

local function tell(list, ...)
    local last = #list
    list.rounds = (list.rounds or 0) + 1
    for i = 1, last do
        local fn = list[i]
        if fn then call(fn, ...) end
    end
    if list.rounds > 1 then
        list.rounds = list.rounds - 1
        return
    end
    list.rounds = nil
    if list.gone then
        list.gone = nil
        local kept = 0
        for i = 1, #list do
            local fn = list[i]
            list[i] = nil
            if fn then
                kept = kept + 1
                list[kept] = fn
            end
        end
    end
end

local sources = {}
local byToken = {}
local has = {}
local writeSaved

local function release(source, event, list)
    if list.live == 0 and not list.rounds and source.lists[event] == list then
        source.lists[event] = nil
        source.frame:UnregisterEvent(event)
    end
end

local function onEvent(frame, event, ...)
    local source = sources[frame]
    if source.token then

        local unit = ...
        if not isSecret(unit) and unit ~= source.token then return end
    end
    local list = source.lists[event]
    if list then
        tell(list, event, ...)
        release(source, event, list)
    end
    if event == "PLAYER_LOGOUT" and not source.token then writeSaved() end
end

local function newSource(token)
    local frame = CreateFrame("Frame")
    frame:Hide()
    frame:SetScript("OnEvent", onEvent)
    local source = { frame = frame, token = token, lists = {} }
    sources[frame] = source
    return source
end

local plain = newSource(nil)
local driver = plain.frame

local function register(source, event)
    if has[event] == false then return false end
    local frame, ok = source.frame, nil
    if source.token then
        ok = pcall(frame.RegisterUnitEvent, frame, event, source.token)
    else
        ok = pcall(frame.RegisterEvent, frame, event)
    end
    has[event] = ok
    return ok
end

local function listen(source, event, fn)
    if type(event) ~= "string" or type(fn) ~= "function" then return false end
    local list = source.lists[event]
    if not list then
        if not register(source, event) then return false end
        list = {}
        source.lists[event] = list
    end
    join(list, fn)
    return true
end

local function unlisten(source, event, fn)
    local list = source and source.lists[event]
    if not list or not leave(list, fn) then return false end
    release(source, event, list)
    return true
end

function Core.On(event, fn) return listen(plain, event, fn) end

function Core.Off(event, fn) return unlisten(plain, event, fn) end

function Core.OnUnit(token, event, fn)
    if type(token) ~= "string" or token == "" or type(fn) ~= "function" or not Core.Has(event) then return false end
    local source = byToken[token]
    if not source then
        source = newSource(token)
        byToken[token] = source
    end
    return listen(source, event, fn)
end

function Core.OffUnit(token, event, fn) return unlisten(byToken[token], event, fn) end

function Core.Has(event)
    if type(event) ~= "string" then return false end

    if has[event] == nil and register(plain, event) then driver:UnregisterEvent(event) end
    return has[event]
end

local calls, callByKey, waiting = {}, {}, 0
local due, spare = {}, {}
local clocks, clockByKey, running, stopped = {}, {}, 0, false
local pulsing = false
local pulse

local function drive()
    local work = waiting > 0 or running > 0
    if work == pulsing then return end
    pulsing = work
    if work then
        driver:SetScript("OnUpdate", pulse)
        driver:Show()
    else
        driver:SetScript("OnUpdate", nil)
        driver:Hide()
    end
end

local function recycle(entry)
    entry.key, entry.fn, entry.at = nil, nil, nil
    spare[#spare + 1] = entry
end

local function later(key, fn, at)
    if key == nil or type(fn) ~= "function" then return false end
    local entry = callByKey[key]
    if entry then
        entry.fn, entry.at = fn, at
        return true
    end
    entry = tremove(spare) or {}
    entry.key, entry.fn, entry.at = key, fn, at
    callByKey[key] = entry
    calls[#calls + 1] = entry
    waiting = waiting + 1
    drive()
    return true
end

function Core.Next(key, fn) return later(key, fn, 0) end

function Core.After(seconds, key, fn)
    if type(seconds) ~= "number" or seconds ~= seconds then seconds = 0 end
    return later(key, fn, GetTime() + seconds)
end

function Core.Cancel(key)
    local entry = key ~= nil and callByKey[key] or nil
    if not entry then return false end
    callByKey[key] = nil
    entry.key, entry.fn = nil, nil
    waiting = waiting - 1
    drive()
    return true
end

function Core.Waiting(key) return key ~= nil and callByKey[key] ~= nil end

local Clock = {}
Clock.__index = Clock

function Clock:Start()
    if self.on then return end
    self.on = true
    self.last = GetTime()
    self.due = self.last + self.period
    running = running + 1
    if not self.listed then
        self.listed = true
        clocks[#clocks + 1] = self
    end
    drive()
end

function Clock:Stop()
    if not self.on then return end
    self.on = false
    running = running - 1
    stopped = true
    drive()
end

function Clock:Running() return self.on end

function Core.Clock(key, period, fn)
    if key == nil or type(fn) ~= "function" then return nil end
    local clock = clockByKey[key]
    if not clock then
        clock = setmetatable({ on = false }, Clock)
        clockByKey[key] = clock
    end
    clock.period = (type(period) == "number" and period > 0) and period or 0
    clock.fn = fn
    return clock
end

pulse = function()
    local now = GetTime()

    local found, kept = 0, 0
    for i = 1, #calls do
        local entry = calls[i]
        calls[i] = nil
        if not entry.fn then
            recycle(entry)
        elseif entry.at <= now then
            found = found + 1
            due[found] = entry
        else
            kept = kept + 1
            calls[kept] = entry
        end
    end
    for i = 1, found do
        local entry = due[i]
        due[i] = nil
        local fn = entry.fn
        if not fn then
            recycle(entry)
        elseif entry.at > now then
            calls[#calls + 1] = entry
        else
            callByKey[entry.key] = nil
            waiting = waiting - 1
            recycle(entry)
            call(fn)
        end
    end
    for i = 1, #clocks do
        local clock = clocks[i]
        if clock.on and clock.due <= now and clock.last < now then
            local elapsed = now - clock.last
            clock.last = now
            clock.due = clock.due + clock.period
            if clock.due <= now then clock.due = now + clock.period end
            call(clock.fn, elapsed, clock)
        end
    end
    if stopped then
        stopped = false
        local left = 0
        for i = 1, #clocks do
            local clock = clocks[i]
            clocks[i] = nil
            if clock.on then
                left = left + 1
                clocks[left] = clock
            else
                clock.listed = nil
            end
        end
    end
    drive()
end

function Core.InCombat() return InCombatLockdown() == true end

local queue, queued = {}, {}
local emptying = false
local empty

empty = function()
    if emptying then return end
    emptying = true
    for _ = 1, #queue do
        if Core.InCombat() then break end
        local entry = tremove(queue, 1)
        queued[entry.key] = nil
        call(entry.fn)
    end
    emptying = false
    if queue[1] then
        Core.On("PLAYER_REGEN_ENABLED", empty)
        if not Core.InCombat() then Core.Next(empty, empty) end
    else
        Core.Off("PLAYER_REGEN_ENABLED", empty)
    end
end

function Core.AfterCombat(key, fn)
    if key == nil or type(fn) ~= "function" then return nil end
    local entry = queued[key]
    if entry then
        entry.fn = fn
    elseif emptying or queue[1] or Core.InCombat() then
        entry = { key = key, fn = fn }
        queue[#queue + 1] = entry
        queued[key] = entry
    else
        call(fn)
        return true
    end
    if emptying then return false end
    if Core.InCombat() then
        Core.On("PLAYER_REGEN_ENABLED", empty)
        return false
    end

    empty()
    return queued[key] ~= entry
end

local noted = false
local function forgetNote() noted = false end

function Core.NoteAfterCombat()
    if noted or not Core.InCombat() then return end
    noted = true
    Core.AfterCombat(forgetNote, forgetNote)
    local Text = ns.Text
    if Text then Core.Print(Text.Get("combatLater")) end
end

local function number(value)
    if type(value) == "string" then value = tonumber(value) end
    if type(value) ~= "number" or value ~= value or value == huge or value == -huge then return nil end
    return value
end

local function inRange(range, value)
    if value < range[2] then value = range[2] elseif value > range[3] then value = range[3] end
    if range[4] then value = floor(value) end
    return value
end

local function trimText(value, limit)
    value = value:gsub("[\r\n\t]+", " "):gsub("^ +", ""):gsub(" +$", "")
    if #value > limit then
        local cut = limit
        while cut > 0 do
            local b = value:byte(cut + 1)
            if not b or b < 0x80 or b >= 0xC0 then break end
            cut = cut - 1
        end
        value = value:sub(1, cut)
    end
    return value
end

local function repair(db)
    for key, default in pairs(SWITCHES) do
        if type(db[key]) ~= "boolean" then db[key] = default end
    end
    db.locked = true
    for key, choice in pairs(CHOICES) do
        local value = db[key]
        if key == "language" then

            if type(value) ~= "string" then db[key] = choice[1] end
        elseif type(value) ~= "string" or not ONE_OF[key][value] then
            db[key] = choice[1]
        end
    end
    for key, range in pairs(RANGES) do
        db[key] = inRange(range, number(db[key]) or range[1])
    end
    for key, default in pairs(TEXTS) do
        if type(db[key]) ~= "string" then
            db[key] = default
        else
            db[key] = trimText(db[key], 64)
        end
    end
    if type(db.enabled) ~= "table" then db.enabled = {} end
    for i = 1, #FRAME_KEYS do
        if type(db.enabled[FRAME_KEYS[i]]) ~= "boolean" then db.enabled[FRAME_KEYS[i]] = true end
    end
    if type(db.positions) ~= "table" then db.positions = {} end
    if type(db.frameScales) ~= "table" then db.frameScales = {} end
    if type(db.cvarBackup) ~= "table" then db.cvarBackup = {} end
    if type(db.cvars) ~= "table" then db.cvars = {} end
    for key, spot in pairs(db.positions) do
        local x = type(spot) == "table" and number(spot[1]) or nil
        local y = x and number(spot[2]) or nil
        if y then
            spot[1], spot[2] = x, y
        else
            db.positions[key] = nil
        end
    end
    for key, own in pairs(db.frameScales) do
        own = number(own)
        if own and (own < FRAME_SCALE[1] or own > FRAME_SCALE[2]) then own = nil end
        db.frameScales[key] = own
    end
end

local FORCED = { nameplateShowOnlyNames = "1", nameplateShowFriends = "0", nameplateMotion = "0" }
local STEPS = {

    function(db)
        for name, value in pairs(db.cvarBackup) do
            local ours = FORCED[name]
            if type(value) == "number" and value == value then value = tostring(value) end
            if ours and type(value) == "string" and db.cvars[name] == nil then
                db.cvars[name] = { orig = value, ours = ours }
            end
        end
        db.cvarBackup = {}
    end,
}

local function runSteps(db)
    local done = db.kitSteps
    if type(done) ~= "table" then
        done = {}
        db.kitSteps = done
    end
    for step = 1, #STEPS do
        if not done[step] then
            local ok, answer = call(STEPS[step], db)
            if not ok or answer == false then return end
            done[step] = true
        end
    end
end

-- First install only: accounts that already have saved settings keep theirs (db.firstLayout marks the new ones).
local FIRST_SPOTS = {
    player = { -440, -262 }, target = { -290, -206 }, targettarget = { -165, -166 }, focus = { -279, -327 },
    pet = { -656, -262 }, party = { 443, -191 }, raid = { 710, -279 },
}
local FIRST_HALF = { other = { 146, 30 }, party = { 45, 200 }, raid = { 322, 136 } }
function Core.FirstLayout(db)
    local halfW = (UIParent and tonumber(UIParent:GetWidth()) or 0) / 2
    if halfW > 0 and halfW < 720 then return end    -- too narrow for this row of frames: the old places stay
    db.positions = type(db.positions) == "table" and db.positions or {}
    local halfH = (UIParent and tonumber(UIParent:GetHeight()) or 0) / 2
    for key, spot in pairs(FIRST_SPOTS) do
        local x, y, half = spot[1], spot[2], FIRST_HALF[key] or FIRST_HALF.other
        if halfW > 0 and halfH > 300 then       -- keep the whole frame visible
            local mx, my = halfW - half[1], halfH - half[2]
            x, y = math.max(-mx, math.min(mx, x)), math.max(-my, math.min(my, y))
        end
        db.positions[key] = { x, y }
    end
end

local function openSaved()
    if Core.db then return end
    local db = _G.BayzUI_UnitFramesDB
    if type(db) ~= "table" then
        db = { firstLayout = 1 }
        Core.FirstLayout(db)
        _G.BayzUI_UnitFramesDB = db
    end
    repair(db)
    runSteps(db)
    Core.db = db
end

local function stripped(db)
    local out = {}
    for key, value in pairs(db) do out[key] = value end
    for key, default in pairs(DEFAULTS) do
        if type(default) ~= "table" and out[key] == default then out[key] = nil end
    end
    out.locked = nil
    if type(db.enabled) == "table" then
        local all = true
        for i = 1, #FRAME_KEYS do
            if db.enabled[FRAME_KEYS[i]] ~= true then all = false end
        end
        if all then out.enabled = nil end
    end
    if type(out.positions) == "table" and next(out.positions) == nil then out.positions = nil end
    if type(out.frameScales) == "table" and next(out.frameScales) == nil then out.frameScales = nil end
    if type(out.cvarBackup) == "table" and next(out.cvarBackup) == nil then out.cvarBackup = nil end
    return out
end

writeSaved = function()
    if Core.db then _G.BayzUI_UnitFramesDB = stripped(Core.db) end
end

local watchers = { enabled = {} }
for key in pairs(DEFAULTS) do watchers[key] = {} end

function Core.Option(key)
    local db = Core.db
    if db then return db[key] end
    return DEFAULTS[key]
end

function Core.SetOption(key, value)
    local db = Core.db
    if not db or isSecret(value) then return false end
    if SWITCHES[key] ~= nil then
        if type(value) ~= "boolean" then return false end
    elseif CHOICES[key] then
        if type(value) ~= "string" or not ONE_OF[key][value] then return false end
    elseif RANGES[key] then
        if type(value) ~= "number" or value ~= value then return false end
        value = inRange(RANGES[key], value)
    elseif TEXTS[key] ~= nil then
        if type(value) ~= "string" then return false end
        value = trimText(value, 64)
    else
        return false
    end
    local old = db[key]
    if old ~= value then
        db[key] = value
        tell(watchers[key], key, value, old)
    end
    return true
end

function Core.OnOption(keys, fn)
    if type(fn) ~= "function" then return end
    local several = type(keys) == "table"
    for i = 1, several and #keys or 1 do
        local key = several and keys[i] or keys
        local list = watchers[key]
        if list then
            join(list, fn)
        else
            report("BayzUI - Unit Frames: Core.OnOption, no option " .. tostring(key))
        end
    end
end

function Core.Enabled(frameKey)
    local db = Core.db
    return (db and db.enabled or DEFAULTS.enabled)[frameKey] == true
end

function Core.SetEnabled(frameKey, on)
    local db = Core.db
    if not db or DEFAULTS.enabled[frameKey] == nil or type(on) ~= "boolean" then return false end
    local old = db.enabled[frameKey]
    if old ~= on then
        db.enabled[frameKey] = on
        tell(watchers.enabled, "enabled", on, old, frameKey)
    end
    return true
end

function Core.Print(text)
    print("|cff" .. PALETTE.accentHex .. Core.TITLE .. ":|r " .. tostring(text or ""))
end

function Core.Short(value)
    if isSecret(value) or type(value) ~= "number" or value ~= value or value == huge or value == -huge then
        return value
    end
    local abbreviate = rawget(_G, "AbbreviateNumbers")
    if type(abbreviate) == "function" then
        local ok, text = pcall(abbreviate, value)
        if ok and type(text) == "string" and not isSecret(text) then return text end
    end
    if value >= 1e6 then return format("%.1fm", value / 1e6) end
    if value >= 1e4 then return format("%.1fk", value / 1e3) end
    return tostring(floor(value + 0.5))
end

function Core.Fit(fontString, text, width, size, smallest)
    if isSecret(text) then
        text = ""
    elseif type(text) ~= "string" then
        text = type(text) == "number" and tostring(text) or ""
    end
    fontString:SetWordWrap(false)
    local _, real = fontString:GetFont()
    if type(real) ~= "number" or real <= 0 then real = nil end
    size = size or real
    smallest = smallest or size
    if real then fontString:SetTextScale(size / real) end
    fontString:SetText(text)
    local wide = fontString:GetStringWidth() or 0
    while real and wide > width and size > smallest do
        size = size - 0.5
        fontString:SetTextScale(size / real)
        wide = fontString:GetStringWidth() or 0
    end
    local bytes = #text
    while wide > width and bytes > 0 do
        bytes = bytes - 1
        while bytes > 0 do
            local byte = text:byte(bytes + 1)
            if byte < 0x80 or byte >= 0xC0 then break end
            bytes = bytes - 1
        end
        fontString:SetText(text:sub(1, bytes) .. "...")
        wide = fontString:GetStringWidth() or 0
    end
end

function Core.FrameSize(kind)
    local size = SIZES[kind]
    local height = 2 + size.health
    if (size.info or 0) > 0 then height = height + size.info + 2 end
    if size.power > 0 then height = height + size.power + 1 end
    local width = size.w
    if size.portrait and Core.Option("portraits") then width = width + height end
    return width, height
end

local modules, started = {}, false

local function start(def)
    if type(def.Start) == "function" then call(def.Start) end
end

function Core.Module(name, def)
    if type(name) ~= "string" or name == "" or type(def) ~= "table" then
        report("BayzUI - Unit Frames: Core.Module needs a name and a table")
    elseif ns[name] ~= nil then
        report("BayzUI - Unit Frames: the module " .. name .. " is there already")
    else
        ns[name] = def
        modules[#modules + 1] = def
        if started then start(def) end
    end
    return def
end

local function onAddonLoaded(_, name)
    if name ~= ADDON then return end
    Core.Off("ADDON_LOADED", onAddonLoaded)
    openSaved()
end

local function onLogin()
    Core.Off("PLAYER_LOGIN", onLogin)
    Core.Off("ADDON_LOADED", onAddonLoaded)
    openSaved()
    local i = 1
    while modules[i] do
        start(modules[i])
        i = i + 1
    end
    started = true
end

Core.On("ADDON_LOADED", onAddonLoaded)
Core.On("PLAYER_LOGIN", onLogin)

Core.On("PLAYER_LOGOUT", function() end)
