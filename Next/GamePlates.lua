local ADDON, ns = ...

local type, select, pcall, rawget, error, tostring, setmetatable = type, select, pcall, rawget, error, tostring, setmetatable
local issecretvalue, issecrettable = rawget(_G, "issecretvalue"), rawget(_G, "issecrettable")

local function secret(value)
    if issecretvalue and issecretvalue(value) then return true end
    return issecrettable ~= nil and type(value) == "table" and issecrettable(value) == true
end
local function given(value)
    return secret(value) or value ~= nil
end
local function plain(...)
    local n = select("#", ...)
    if n == 0 then return end
    local value = ...
    if secret(value) then value = nil end
    if n == 1 then return value end
    return value, plain(select(2, ...))
end
local function flag(value)
    if secret(value) then return nil end
    if value == true or value == false then return value end
    if type(value) == "number" then return value ~= 0 end
    return nil
end
local function results(ok, ...)
    if ok then return ... end
end
local function try(fn, ...)
    if type(fn) ~= "function" then return end
    return results(pcall(fn, ...))
end
local function pass(method, widget, ...)
    local fn = method
    if type(method) == "string" then
        local kind = type(widget)
        if kind ~= "table" and kind ~= "userdata" then return false end
        fn = widget[method]
    end
    if type(fn) ~= "function" then return false end
    return (pcall(fn, widget, ...))
end
local function number(value) return not secret(value) and type(value) == "number" and value or nil end
local function text(value) return not secret(value) and type(value) == "string" and value or nil end
local function channels(color) return color.r, color.g, color.b end
local function rgb(color)
    if type(color) ~= "table" or secret(color) then return end
    return results(pcall(channels, color))
end
local function client(name, ...)
    local found = rawget(_G, name)
    for i = 1, select("#", ...) do
        if type(found) ~= "table" then return nil end
        found = rawget(found, (select(i, ...)))
    end
    return found
end
local function there(...)
    for i = 1, select("#", ...) do
        local value = select(i, ...)
        if value == nil or value == false then return false end
    end
    return true
end
local api = setmetatable({}, { __index = function(_, name)
    error("the client function " .. tostring(name) .. " was never asked for", 2)
end })
local function ask(names)
    for name in names:gmatch("%S+") do
        local space, member = name:match("^(.+)%.([^.]+)$")
        local found
        if space then found = client(space, member) else found = client(name) end
        api[member or name] = type(found) == "function" and found or false
    end
end

local Core = ns.Core
local Game = ns.Game
local has = Game.has
local pairs, tonumber, floor, min = pairs, tonumber, math.floor, math.min

local GamePlates = Core.Module("GamePlates", {})

local CLIENT = "C_NamePlate.GetNamePlateForUnit C_NamePlate.GetNamePlates UnitNameplateShowsWidgetsOnly"
    .. " UnitIsGameObject UnitCreatureType GetGuildInfo C_TooltipInfo.GetUnit C_QuestLog.IsOnQuest"
    .. " C_QuestLog.UnitIsRelatedToActiveQuest"
    .. " SetUnitCursorTexture C_Texture.GetAtlasInfo UnitHealth UnitHealthMax UnitHealthPercent"
    .. " C_CVar.GetCVar C_CVar.SetCVar"
local SCALE100
local OWNER_LINE, OBJECTIVE_LINE, TITLE_LINE
local LEVEL_WORD
local hook
local TOTEM = 11

local function probe()
    ask(CLIENT)
    if not api.GetCVar then
        local old = client("GetCVar")
        api.GetCVar = type(old) == "function" and old or false
    end
    if not api.SetCVar then
        local old = client("SetCVar")
        api.SetCVar = type(old) == "function" and old or false
    end
    SCALE100 = client("CurveConstants", "ScaleTo100")
    OWNER_LINE = number(client("Enum", "TooltipDataLineType", "UnitOwner"))
    OBJECTIVE_LINE = number(client("Enum", "TooltipDataLineType", "QuestObjective"))
    TITLE_LINE = number(client("Enum", "TooltipDataLineType", "QuestTitle"))
    LEVEL_WORD = text(client("LEVEL"))
    if LEVEL_WORD == "" then LEVEL_WORD = nil end
    hook = client("hooksecurefunc")
    has.plates = there(api.GetNamePlateForUnit, api.GetNamePlates)
    has.widgetsOnly = there(api.UnitNameplateShowsWidgetsOnly)
    has.gameObject = there(api.UnitIsGameObject)
    has.unitTooltip = there(api.GetUnit)
    has.questRelated = there(api.UnitIsRelatedToActiveQuest)
    has.serviceIcon = there(api.SetUnitCursorTexture)
    has.settings = there(api.GetCVar, api.SetCVar)
end
probe()

function GamePlates.Start() probe() end

local function untouchable(frame)
    if type(frame) ~= "table" then return true end
    local ok, forbidden = pcall(frame.IsForbidden, frame)
    return not ok or flag(forbidden) ~= false
end

function GamePlates.PlateOf(unit)
    if not has.plates or type(unit) ~= "string" then return nil end
    local plate = plain(try(api.GetNamePlateForUnit, unit))
    if untouchable(plate) then return nil end
    return plate
end

local function tokenOf(plate)
    local token = text(plate.namePlateUnitToken)
    if not token then
        local unitFrame = plate.UnitFrame
        if type(unitFrame) == "table" and not untouchable(unitFrame) then token = text(unitFrame.unit) end
    end
    return token
end

function GamePlates.Each(fn)
    if not has.plates then return 0 end
    local plates = plain(try(api.GetNamePlates))
    if type(plates) ~= "table" then return 0 end
    local count = 0
    for i = 1, #plates do
        local plate = plates[i]
        if not untouchable(plate) then
            local token = tokenOf(plate)
            if token then
                count = count + 1
                fn(token, plate)
            end
        end
    end
    return count
end

function GamePlates.Hold(widget, plate, scale)
    if untouchable(plate) then return false end
    local ok, level = pcall(plate.GetFrameLevel, plate)
    level = ok and number(level) or 0
    widget:SetParent(plate)
    widget:SetScale(number(scale) or 1)
    widget:ClearAllPoints()
    widget:SetPoint("CENTER", plate, "CENTER", 0, 0)
    widget:SetFrameLevel(level + 5)
    return true
end

local marks = setmetatable({}, { __mode = "k" })

function GamePlates.Mark(plate)
    local mark = marks[plate]
    if mark then return mark end
    if untouchable(plate) then return nil end
    local ok, made = pcall(plate.CreateTexture, plate, nil, "OVERLAY", nil, 7)
    if not ok or type(made) ~= "table" then return nil end
    made:Hide()
    marks[plate] = made
    return made
end

function GamePlates.Anchor(plate)
    if untouchable(plate) then return nil end
    local unitFrame = plate.UnitFrame
    if type(unitFrame) ~= "table" or untouchable(unitFrame) then return nil end
    local name, bar = unitFrame.name, unitFrame.healthBar
    if not untouchable(name) then return name end
    if not untouchable(bar) then return bar end
    return nil
end

local records = setmetatable({}, { __mode = "k" })
local owner = setmetatable({}, { __mode = "k" })
local faded = setmetatable({}, { __mode = "k" })
local watched = setmetatable({}, { __mode = "k" })
local muted = setmetatable({}, { __mode = "k" })
local mutedOf = setmetatable({}, { __mode = "k" })
local owed = setmetatable({}, { __mode = "k" })
local owing = 0
local fading = false

local function pack(frame) return { frame:GetChildren() } end
local function children(frame, list)
    for i = #list, 1, -1 do list[i] = nil end
    local ok, a, b, c, d, e, f, g, h, i, j, k, l = pcall(frame.GetChildren, frame)
    if not ok then return false end
    if l ~= nil then
        local packed, all = pcall(pack, frame)
        if not packed then return false end
        for n = 1, #all do list[n] = all[n] end
        return true
    end
    list[1], list[2], list[3], list[4], list[5], list[6] = a, b, c, d, e, f
    list[7], list[8], list[9], list[10], list[11] = g, h, i, j, k
    return true
end

local function guarded(frame)
    if not Core.InCombat() then return false end
    return flag(try(frame.IsProtected, frame)) ~= false
end

local function settle()
    owing = 0
    for frame in pairs(owed) do
        if not muted[frame] then
            owed[frame] = nil
        elseif untouchable(frame) then
            owed[frame], muted[frame] = nil, nil
        elseif guarded(frame) or not pass("EnableMouse", frame, true) then
            owing = owing + 1
        else
            owed[frame], muted[frame] = nil, nil
        end
    end
    return owing
end

function GamePlates.Settle() return settle() end

local function wait(frame)
    owed[frame] = true
    owing = owing + 1
    Core.AfterCombat("GamePlates.mouse", settle)
end

local kidLists = {}
local function mute(part, frame, depth, own)
    if untouchable(frame) then return end
    if own then
        if muted[frame] then
            if owed[frame] then
                owed[frame] = nil
                local list = mutedOf[part]
                list[#list + 1] = frame
            end
        elseif flag(try(frame.IsMouseEnabled, frame)) == true and not guarded(frame)
            and pass("EnableMouse", frame, false) then
            muted[frame] = true
            local list = mutedOf[part]
            list[#list + 1] = frame
        end
    end
    if depth <= 0 then return end
    local list = kidLists[depth]
    if not list then
        list = {}
        kidLists[depth] = list
    end
    if not children(frame, list) then return end
    for i = 1, #list do mute(part, list[i], depth - 1, true) end
end

local function unmute(part)
    local list = mutedOf[part]
    if not list then return end
    for i = #list, 1, -1 do
        local frame = list[i]
        list[i] = nil
        if muted[frame] then
            if untouchable(frame) then
                muted[frame] = nil
            elseif guarded(frame) or not pass("EnableMouse", frame, true) then
                wait(frame)
            else
                muted[frame] = nil
            end
        end
    end
end

local ALPHA_MIN = 0.05

local function restoreAlpha(value)
    return (type(value) == "number" and value > ALPHA_MIN) and value or 1
end

local function onPartAlpha(frame, s_alpha)
    if fading or faded[frame] == nil then return end
    if untouchable(frame) then
        faded[frame], owner[frame] = nil, nil
        return
    end
    local plate = owner[frame]
    local rec = plate and records[plate] or nil
    if not rec or not rec.faded or untouchable(plate) then
        faded[frame], owner[frame] = nil, nil
        unmute(frame)
        return
    end
    local parent = plain(try(frame.GetParent, frame))
    if parent ~= nil and parent ~= plate and plate.UnitFrame ~= frame then
        faded[frame], owner[frame] = nil, nil
        unmute(frame)
        return
    end
    local alpha = number(s_alpha)
    if alpha and alpha > ALPHA_MIN then faded[frame] = alpha end
    if alpha == 0 then return end
    fading = true
    pass("SetAlpha", frame, 0)
    fading = false
end

local function fadePart(plate, part, keepMouse, alphaOf)
    if untouchable(part) then return false end
    owner[part] = plate
    if faded[part] == nil then
        local before = alphaOf and number(alphaOf(part, false)) or nil
        faded[part] = restoreAlpha(before)
        if not mutedOf[part] then mutedOf[part] = {} end
    end
    if not watched[part] and type(hook) == "function" and pcall(hook, part, "SetAlpha", onPartAlpha) then
        watched[part] = true
    end
    fading = true
    local ok = pass("SetAlpha", part, 0)
    fading = false
    mute(part, part, 3, not keepMouse)
    return ok
end

local function restorePart(part)
    local before = faded[part]
    owner[part] = nil
    if before == nil then return true end
    faded[part] = nil
    if untouchable(part) then return false end
    local ok = pass("SetAlpha", part, restoreAlpha(before))
    unmute(part)
    return ok
end

local function childCount(plate)
    local ok, count = pcall(plate.GetNumChildren, plate)
    return ok and number(count) or -1
end

local scratch, present = {}, {}
local function collect(rec, plate, ours)
    local unitFrame = plate.UnitFrame
    if type(unitFrame) ~= "table" then unitFrame = nil end
    if not children(plate, scratch) then
        for i = #scratch, 1, -1 do scratch[i] = nil end
    end
    local parts, old = rec.parts, #rec.parts
    for i = 1, #scratch do
        local child = scratch[i]
        if child ~= ours and child ~= unitFrame and type(child) == "table" then present[child] = true end
    end
    if unitFrame then present[unitFrame] = true end
    for i = 1, old do
        local part = parts[i]
        if not present[part] and owner[part] == plate then restorePart(part) end
    end
    local n = 0
    for i = 1, #scratch do
        local child = scratch[i]
        if present[child] and child ~= unitFrame then
            n = n + 1
            parts[n] = child
        end
        scratch[i] = nil
    end
    if unitFrame then
        n = n + 1
        parts[n] = unitFrame
    end
    for i = old, n + 1, -1 do parts[i] = nil end
    for i = 1, n do present[parts[i]] = nil end
    rec.unitFrame = unitFrame
    rec.count = childCount(plate)
end

local function fadeAll(rec, plate, ours, alphaOf)
    collect(rec, plate, ours)
    rec.faded = true
    local all = true
    local parts = rec.parts
    for i = 1, #parts do
        if not fadePart(plate, parts[i], parts[i] == rec.unitFrame, alphaOf) then all = false end
    end
    return all
end

function GamePlates.Fade(plate, ours, alphaOf)
    if untouchable(plate) then return false end
    local rec = records[plate]
    if not rec then
        rec = { parts = {}, count = -1, faded = false }
        records[plate] = rec
    end
    return fadeAll(rec, plate, ours, alphaOf)
end

function GamePlates.Restore(plate)
    local all = true
    local rec = records[plate]
    if rec then
        rec.faded = false
        local parts = rec.parts
        for i = #parts, 1, -1 do
            local part = parts[i]
            parts[i] = nil
            if owner[part] == plate and not restorePart(part) then all = false end
        end
        rec.unitFrame, rec.count = nil, -1
    end
    if not untouchable(plate) then
        local unitFrame = plate.UnitFrame
        if type(unitFrame) == "table" and faded[unitFrame] ~= nil and not restorePart(unitFrame) then all = false end
    end
    return all
end

function GamePlates.Faded(plate)
    local rec = records[plate]
    return rec ~= nil and rec.faded == true
end

function GamePlates.Tend(plate, ours, alphaOf)
    local rec = records[plate]
    if not rec or not rec.faded or untouchable(plate) then return false end
    if childCount(plate) ~= rec.count or plate.UnitFrame ~= rec.unitFrame then
        fadeAll(rec, plate, ours, alphaOf)
        return true
    end
    local parts = rec.parts
    for i = 1, #parts do
        local part = parts[i]
        if faded[part] ~= nil then mute(part, part, 3, part ~= rec.unitFrame) end
    end
    return false
end

function GamePlates.Look(plate, ours, alphaOf)
    local rec = records[plate]
    if not rec or not rec.faded then return "gone" end
    if untouchable(plate) then return "stuck" end
    if childCount(plate) ~= rec.count or plate.UnitFrame ~= rec.unitFrame then collect(rec, plate, ours) end
    local answer = "gone"
    local parts = rec.parts
    for i = 1, #parts do
        local part = parts[i]
        if untouchable(part) then return "stuck" end
        if flag(try(part.IsVisible, part)) == true then
            local alpha = alphaOf and number(alphaOf(part, true)) or nil
            if alpha and alpha > 0.05 then answer = "shown" end
        end
    end
    return answer
end

local function row(frame, alphaOf)
    if type(frame) ~= "table" then return { forbidden = true } end
    if untouchable(frame) then return { forbidden = true, faded = faded[frame] ~= nil } end
    return {
        name = text(plain(try(frame.GetName, frame))),
        forbidden = false,
        visible = flag(try(frame.IsVisible, frame)),
        alpha = alphaOf and number(alphaOf(frame, true)) or nil,
        faded = faded[frame] ~= nil,
    }
end

function GamePlates.Parts(plate, ours, alphaOf)
    local out = { plate = row(plate, alphaOf), parts = {} }
    if untouchable(plate) then return out end
    local unitFrame = plate.UnitFrame
    local list = {}
    if children(plate, list) then
        for i = 1, #list do
            local child = list[i]
            if child ~= ours and child ~= unitFrame and type(child) == "table" then
                out.parts[#out.parts + 1] = row(child, alphaOf)
            end
        end
    end
    if type(unitFrame) == "table" then out.parts[#out.parts + 1] = row(unitFrame, alphaOf) end
    return out
end

function GamePlates.WidgetsOnly(unit)
    if type(unit) ~= "string" then return false end
    local only, object = false, false
    if has.widgetsOnly then only = flag(try(api.UnitNameplateShowsWidgetsOnly, unit)) end
    if has.gameObject then object = flag(try(api.UnitIsGameObject, unit)) end
    if only == true or object == true then return true end
    if only == nil or object == nil then return nil end
    return false
end

function GamePlates.Kind(unit)
    if type(unit) ~= "string" then return nil end
    local player = Game.IsPlayer(unit)
    if player == true then return "player" end
    local controlled = Game.IsPlayerControlled(unit)
    if controlled == true then return "pet" end
    local s_name, s_kind = try(api.UnitCreatureType, unit)
    if number(s_kind) == TOTEM then return "pet" end
    if player == nil or controlled == nil or (given(s_kind) and number(s_kind) == nil) then return nil end
    return "npc"
end

function GamePlates.WriteGuild(fontString, unit)
    if type(unit) == "string" then
        local s_guild = try(api.GetGuildInfo, unit)
        if given(s_guild) and plain(s_guild) ~= "" and pass("SetFormattedText", fontString, "<%s>", s_guild) then
            return true
        end
    end
    fontString:SetText("")
    return false
end

local function lines(unit)
    if not has.unitTooltip then return nil end
    local data = plain(try(api.GetUnit, unit))
    if type(data) ~= "table" then return nil end
    local list = plain(data.lines)
    if type(list) ~= "table" then return nil end
    return list
end

local function line(list, i)
    local found = plain(list[i])
    if type(found) == "table" then return found end
    return nil
end

local function unbracket(words)
    if not words then return nil end
    words = words:match("^<(.*)>$") or words
    if words == "" then return nil end
    return words
end

local titles, titleCount = {}, 0
local TITLES = 300

local function readTitle(unit)
    if not has.unitTooltip then return nil, true end
    local list = lines(unit)
    if not list then return nil, false end
    local first = line(list, 1)
    local name = first and text(first.leftText) or nil
    if not name then return nil, false end
    if OWNER_LINE then
        for i = 2, min(#list, 4) do
            local entry = line(list, i)
            if entry and number(entry.type) == OWNER_LINE then return unbracket(text(entry.leftText)), true end
        end
    end
    local second = line(list, 2)
    local words = second and text(second.leftText) or nil

    if not words or words == name or words:find("%d") then return nil, true end
    if LEVEL_WORD and words:find(LEVEL_WORD, 1, true) then return nil, true end
    return unbracket(words), true
end

function GamePlates.Title(unit)
    if type(unit) ~= "string" then return nil, false end
    local guid = Game.GUID(unit)
    local known = guid and titles[guid]
    if known then return known, true end
    local found, read = readTitle(unit)
    if found and guid then
        if titleCount >= TITLES then titles, titleCount = {}, 0 end
        titles[guid] = found
        titleCount = titleCount + 1
    end
    return found, read
end

function GamePlates.ServiceIcon(texture, unit)
    if not has.serviceIcon or type(unit) ~= "string" then return false end
    return flag(try(api.SetUnitCursorTexture, texture, unit, nil, true, true)) == true
end

function GamePlates.WritePercent(fontString, unit)
    if type(unit) == "string" then
        local health, most = plain(try(api.UnitHealth, unit)), plain(try(api.UnitHealthMax, unit))
        if type(health) == "number" and type(most) == "number" and most > 0 then
            local percent = floor(health / most * 100 + 0.5)
            if percent < 100 then
                fontString:SetFormattedText("%.0f%%", percent)
            else
                fontString:SetText("")
            end
            return true
        end
        if has.healthPercent then
            local s_percent = try(api.UnitHealthPercent, unit, true, SCALE100)
            if given(s_percent) and pass("SetFormattedText", fontString, "%.0f%%", s_percent) then return true end
        end
    end
    fontString:SetText("")
    return false
end

local function open(words)
    local have, need = words:match("(%d+)%s*/%s*(%d+)")
    if have then return (tonumber(have) or 0) < (tonumber(need) or 0) end
    local percent = words:match("(%d+)%%")
    if percent then return (tonumber(percent) or 0) < 100 end
    return nil
end

local function related(unit)
    if not has.questRelated then return nil end
    return flag(try(api.UnitIsRelatedToActiveQuest, unit))
end

function GamePlates.QuestObjective(unit, ask)
    if type(unit) ~= "string" then return nil end
    local list = lines(unit)
    if not list then return related(unit) end
    local typed, mine = false, true
    if OBJECTIVE_LINE then
        for i = 1, #list do
            local entry = line(list, i)
            local kind = entry and number(entry.type) or nil
            if kind and kind == TITLE_LINE then

                local id = number(entry.id)
                typed, mine = true, true
                if id then mine = flag(try(api.IsOnQuest, id)) ~= false end
            elseif kind and kind == OBJECTIVE_LINE then
                typed = true
                if mine then
                    local done = flag(entry.completed)
                    if done == false then return true end
                    if done == nil then
                        local words = text(entry.leftText)
                        if words and open(words) ~= false then return true end
                    end
                end
            end
        end
    end
    if typed then return false end

    for i = 2, #list do
        local entry = line(list, i)
        local words = entry and text(entry.leftText) or nil
        if words and open(words) == true then return true end
    end

    if ask then return related(unit) == true end
    return false
end

local atlases = {}

function GamePlates.HasAtlas(name)
    if type(name) ~= "string" then return false end
    local known = atlases[name]
    if known == nil then
        local info = plain(try(api.GetAtlasInfo, name))
        known = type(info) == "table"
        atlases[name] = known
    end
    return known
end

local function word(value)
    if type(value) == "number" and value == value then return tostring(value) end
    return text(value)
end

local function setting(name)
    if not has.settings or type(name) ~= "string" or name == "" then return nil end
    return word(plain(try(api.GetCVar, name)))
end

local function alike(a, b)
    if a == b then return true end
    local x, y = tonumber(a), tonumber(b)
    return x ~= nil and x == y
end

local function write(name, value)
    local ok, answer = pcall(api.SetCVar, name, value)
    return ok and flag(answer) ~= false
end

local function store()
    local db = Core.db
    local kept = db and db.cvars
    if type(kept) == "table" then return kept end
    return nil
end

function GamePlates.Setting(name) return setting(name) end

function GamePlates.Known(first, second)
    if setting(first) ~= nil then return first end
    if second and setting(second) ~= nil then return second end
    return nil
end

function GamePlates.Take(name, value)
    local kept = store()
    local want = value
    if want == true then want = "1" elseif want == false then want = "0" end
    want = word(want)
    if not kept or not want or type(name) ~= "string" then return "unknown" end
    if Core.InCombat() then return "combat" end
    local now = setting(name)
    if now == nil then return "unknown" end
    local rec = kept[name]
    local orig, ours
    if type(rec) == "table" then orig, ours = word(rec.orig), word(rec.ours) end

    if ours == nil or not alike(ours, now) or orig == nil then orig = now end
    local had = alike(now, want)
    if not had and not write(name, want) then return "refused" end
    if type(rec) ~= "table" then
        rec = {}
        kept[name] = rec
    end

    rec.orig, rec.ours = orig, setting(name) or want
    return had and "kept" or "taken"
end

function GamePlates.GiveBack(name)
    local kept = store()
    if not kept or type(name) ~= "string" then return "none" end
    local rec = kept[name]
    if type(rec) ~= "table" then
        kept[name] = nil
        return "none"
    end
    if Core.InCombat() then return "combat" end
    local now = setting(name)
    local orig, ours = word(rec.orig), word(rec.ours)
    if now == nil then
        kept[name] = nil
        return "unknown"
    end
    if ours == nil or not alike(now, ours) then
        kept[name] = nil
        return "changed"
    end
    if orig ~= nil and not alike(orig, now) and not write(name, orig) then return "refused" end
    kept[name] = nil
    return "given"
end

function GamePlates.Owned(name)
    local kept = store()
    return kept ~= nil and type(kept[name]) == "table"
end
