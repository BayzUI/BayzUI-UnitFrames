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
local max, min, floor, sort, tonumber = math.max, math.min, math.floor, table.sort, tonumber

local GameInspect = Core.Module("GameInspect", {})

local CLIENT = "C_Traits.GetConfigInfo C_Traits.GetTreeNodes C_Traits.GetNodeInfo C_Traits.GetNodeCost"
    .. " C_ClassTalents.GetActiveConfigID C_ClassTalents.GetInspectConfigID GetNumTalentTabs GetTalentTabInfo"
    .. " GetNumTalents GetTalentInfo NotifyInspect ClearInspectPlayer CanInspect CheckInteractDistance"
    .. " hooksecurefunc UnitIsConnected UnitIsVisible UnitInRange UnitTokenFromGUID UnitName UnitIsUnit"
    .. " IsInGroup GetRaidRosterInfo GetInventoryItemLink GetInventoryItemID C_UnitAuras.GetAuraDataByIndex"
    .. " C_Item.GetDetailedItemLevelInfo C_Secrets.ShouldAurasBeSecret C_ChatInfo.SendAddonMessage GetServerTime time"
local INSPECT_CONFIG
local SUBTREE_NODE
local INSTANCE_CATEGORY

local function probe()
    ask(CLIENT)
    INSPECT_CONFIG = client("Constants", "TraitConsts", "INSPECT_TRAIT_CONFIG_ID") or -1
    SUBTREE_NODE = client("Enum", "TraitNodeType", "SubTreeSelection")
    INSTANCE_CATEGORY = client("LE_PARTY_CATEGORY_INSTANCE")
    has.traits = there(api.GetConfigInfo, api.GetTreeNodes, api.GetNodeInfo)
    has.talentTabs = there(api.GetNumTalentTabs, api.GetTalentTabInfo)
    has.inspect = there(api.NotifyInspect, api.CanInspect)
    has.addonMessages = there(api.SendAddonMessage)
end
probe()

function GameInspect.Start() probe() end

local function tabPoints(inspected)
    if not has.talentTabs then return nil end
    local tabs = number(try(api.GetNumTalentTabs, inspected))
    if not tabs or tabs < 1 then return nil end
    local reading = { 0, 0, 0, names = {} }
    for tab = 1, min(tabs, 3) do
        local s_1, s_2, s_3, s_4, s_5 = try(api.GetTalentTabInfo, tab, inspected)
        if given(s_1) and not (secret(s_1) or secret(s_2) or secret(s_3) or secret(s_5)) then
            local a1, a2, a3, a5 = plain(s_1, s_2, s_3, s_5)
            local name, spent
            if type(a1) == "number" then
                name, spent = a2, number(a5) or 0
            else
                name, spent = a1, number(a3) or 0
            end
            if spent == 0 and there(api.GetNumTalents, api.GetTalentInfo) then
                for index = 1, number(try(api.GetNumTalents, tab, inspected)) or 0 do
                    local r1, _, _, _, r5 = plain(try(api.GetTalentInfo, tab, index, inspected))
                    if type(r1) == "table" then
                        spent = spent + (number(r1.rank) or 0)
                    else
                        spent = spent + (number(r5) or 0)
                    end
                end
            end
            reading[tab] = spent
            reading.names[tab] = text(name)
        end
    end
    return reading
end

local function rankSpent(configID, nodeID, info, inspected)
    if SUBTREE_NODE ~= nil and plain(info.type) == SUBTREE_NODE then return 0 end
    if flag(info.isFree) then return 0 end
    local bought = number(info.ranksPurchased)
    if bought then return max(0, bought) end
    local rank = 0
    local committed = plain(info.entryIDsWithCommittedRanks)
    if type(committed) == "table" and plain(committed[1]) ~= nil then
        rank = number(info.activeRank) or number(info.currentRank) or 0
    elseif inspected then
        local entry = plain(info.activeEntry)
        rank = number(info.currentRank) or number(info.activeRank)
            or (type(entry) == "table" and number(entry.rank)) or 0
    end
    if rank > 0 and api.GetNodeCost then
        local costs = plain(try(api.GetNodeCost, configID, nodeID))
        if type(costs) == "table" and plain(costs[1]) == nil then return 0 end
    end
    return rank
end

local function borders(columns)
    local count = #columns
    if count < 3 then
        local low, high = columns[1], columns[count]
        local span = max(1, high - low)
        return low + span / 3, low + 2 * span / 3
    end
    local gaps, sorted = {}, {}
    for i = 1, count - 1 do
        gaps[i] = columns[i + 1] - columns[i]
        sorted[i] = gaps[i]
    end
    sort(sorted)
    local typical = sorted[max(1, floor((#sorted + 1) / 2))]
    local first, second
    if typical and typical > 0 then
        for i = 1, #gaps do
            if gaps[i] >= typical * 2.5 then
                if not first then
                    first = columns[i]
                else
                    second = columns[i]
                    break
                end
            end
        end
    end
    if second then return first, second end
    return columns[max(1, floor(count / 3))], columns[max(2, floor(2 * count / 3))]
end

local function treePoints(configID, treeID, inspected)
    local nodes = plain(try(api.GetTreeNodes, treeID))
    if type(nodes) ~= "table" or plain(nodes[1]) == nil then return nil end
    local places, spent, columns, seen, count = {}, {}, {}, {}, 0
    for i = 1, #nodes do
        local nodeID = plain(nodes[i])
        local info = nodeID ~= nil and plain(try(api.GetNodeInfo, configID, nodeID)) or nil
        if type(info) == "table" and flag(info.isVisible) == true and not plain(info.subTreeID) then
            local x = number(info.posX) or 0
            if x > 0 then
                count = count + 1
                places[count], spent[count] = x, rankSpent(configID, nodeID, info, inspected)
                if not seen[x] then
                    seen[x] = true
                    columns[#columns + 1] = x
                end
            end
        end
    end
    if count == 0 then return nil end
    sort(columns)
    local first, second = borders(columns)
    local reading = { 0, 0, 0 }
    for i = 1, count do
        local tree = (places[i] <= first and 1) or (places[i] <= second and 2) or 3
        reading[tree] = reading[tree] + spent[i]
    end
    return reading, count
end

local function configPoints(configID, inspected)
    if configID == nil or not has.traits then return nil end
    local info = plain(try(api.GetConfigInfo, configID))
    local trees = type(info) == "table" and plain(info.treeIDs) or nil
    if type(trees) ~= "table" or plain(trees[1]) == nil then return nil end
    local best, most, key = nil, 0, ""
    for i = 1, #trees do
        local treeID = plain(trees[i])
        if treeID ~= nil then
            local reading, count = treePoints(configID, treeID, inspected)
            if reading and count > most then best, most = reading, count end
            key = key .. (key ~= "" and "," or "") .. tostring(treeID)
        end
    end
    if not best then return nil end
    best.trees = key
    return best
end

function GameInspect.Talents(inspected)
    inspected = inspected and true or false
    local list = {}
    if has.traits then
        local own = number(try(api.GetActiveConfigID))
        if not inspected then
            list[1] = configPoints(own, false)
        else

            local other = number(try(api.GetInspectConfigID))
            if INSPECT_CONFIG ~= own then list[1] = configPoints(INSPECT_CONFIG, true) end
            if other and other ~= INSPECT_CONFIG and other ~= own then list[#list + 1] = configPoints(other, true) end
        end
    end
    list[#list + 1] = tabPoints(inspected)
    return list
end

local function shows(name, method)
    local frame = client(name)
    if type(frame) ~= "table" then return false end
    local fn = frame[method]
    if type(fn) ~= "function" then return false end
    return flag(try(fn, frame)) == true
end

function GameInspect.CanInspect(unit)
    return flag(try(api.CanInspect, unit))
end

local rosterGraceUntil = 0
Core.On("GROUP_ROSTER_UPDATE", function()

    rosterGraceUntil = (GetTime and GetTime() or 0) + 0.6
end)

function GameInspect.CanAsk(unit)
    if not has.inspect or type(unit) ~= "string" then return false end
    if (GetTime and GetTime() or 0) < rosterGraceUntil then return false end
    if shows("InspectFrame", "IsShown") or shows("PlayerSpellsFrame", "IsInspecting") then return false end
    if flag(try(api.CanInspect, unit)) ~= true then return false end
    if flag(try(api.UnitIsConnected, unit)) == false then return false end
    return true
end

function GameInspect.Ask(unit)
    if not has.inspect or type(unit) ~= "string" then return false end
    return pass(client("NotifyInspect"), unit)
end

local watchers, watching = {}, false

local function tell(what, guid)
    for i = 1, #watchers do Core.Call(watchers[i], what, guid) end
end

local function onAsked(unit)
    local token = text(unit)
    tell("asked", token and Game.GUID(token) or nil)
end

local function onCleared()
    tell("cleared")
end

local function onAnswer(_, s_guid)
    local guid = text(s_guid)
    if guid then tell("answer", guid) end
end

function GameInspect.OnInspect(fn)
    if type(fn) ~= "function" then return end
    for i = 1, #watchers do
        if watchers[i] == fn then return end
    end
    watchers[#watchers + 1] = fn
    if watching then return end
    watching = true
    if api.hooksecurefunc then
        if api.NotifyInspect then pass(api.hooksecurefunc, "NotifyInspect", onAsked) end
        if api.ClearInspectPlayer then pass(api.hooksecurefunc, "ClearInspectPlayer", onCleared) end
    end
    Core.On("INSPECT_READY", onAnswer)
end

function GameInspect.Slot(unit, slot, own)
    if not api.GetInventoryItemLink then return nil end
    local s_link = try(api.GetInventoryItemLink, unit, slot)
    local link = text(s_link)
    local item, enchant
    if link then item, enchant = link:match("item:(%d+):(%d*):") end
    item = tonumber(item)
    local readable, id, unknown = true, nil, nil
    if api.GetInventoryItemID then
        local s_id, s_unknown = try(api.GetInventoryItemID, unit, slot)
        id, unknown = plain(s_id, s_unknown)
        readable = not secret(s_id) and not secret(s_unknown) and unknown ~= true
        if readable and not given(s_id) and not given(s_unknown) then

            readable = pass(api.GetInventoryItemID, unit, slot)
        end
    end
    if item and item > 0 and (not api.GetInventoryItemID or (readable and (id == nil or id == item))) then
        if (tonumber(enchant) or 0) > 0 then return "enchanted" end
        return "bare"
    end

    if given(s_link) or not api.GetInventoryItemID or not readable or id ~= nil then return nil end
    if not (unknown == false or (own and unknown == nil)) then return nil end
    if not pass(api.GetInventoryItemLink, unit, slot) then return nil end
    return "empty"
end

local function lastEnd(current, aura, now)
    local expiry = number(aura.expirationTime)
    if not expiry or expiry <= 0 then return 0 end
    if expiry <= now or current == 0 then return current end
    return max(current or 0, expiry)
end

function GameInspect.Lasting(unit, first, second, now)
    if not api.GetAuraDataByIndex or Core.InCombat() then return nil, nil end
    if api.ShouldAurasBeSecret and flag(try(api.ShouldAurasBeSecret)) ~= false then return nil, nil end
    local firstEnd, secondEnd
    local complete = true
    for index = 1, 255 do
        local s_aura = try(api.GetAuraDataByIndex, unit, index, "HELPFUL")
        if not given(s_aura) then

            if complete and pass(api.GetAuraDataByIndex, unit, index, "HELPFUL") then
                return firstEnd ~= nil, secondEnd ~= nil, firstEnd, secondEnd
            end
            break
        end
        local aura = plain(s_aura)
        if type(aura) ~= "table" then break end
        local id = number(aura.spellId)
        if not id or id <= 0 then
            complete = false
        elseif first[id] then
            firstEnd = lastEnd(firstEnd, aura, now)
        elseif second[id] then
            secondEnd = lastEnd(secondEnd, aura, now)
        end
        if firstEnd == 0 and secondEnd == 0 then break end
    end

    return firstEnd ~= nil or nil, secondEnd ~= nil or nil, firstEnd, secondEnd
end

local ILVL_SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }

function GameInspect.AverageItemLevel(unit, own)
    if not api.GetInventoryItemLink then return nil end
    local sum, count = 0, 0
    local cat = rawget(_G, "BayzUICatalogV1")
    for i = 1, #ILVL_SLOTS do
        local slot = ILVL_SLOTS[i]
        local link = text(try(api.GetInventoryItemLink, unit, slot))
        local lvl
        if link then
            if api.GetDetailedItemLevelInfo then
                lvl = number(try(api.GetDetailedItemLevelInfo, link))
            end
            if (not lvl or lvl <= 0) and cat and type(cat.info) == "function" then
                local s_n, s_l, s_q, s_lvl = try(cat.info, link)
                lvl = number(s_lvl)
            end
        elseif own then
            local id = number(try(api.GetInventoryItemID, unit, slot))
            if id and cat and type(cat.info) == "function" then
                local s_n, s_l, s_q, s_lvl = try(cat.info, id)
                lvl = number(s_lvl)
            end
        end
        if lvl and lvl > 0 then
            sum = sum + lvl
            count = count + 1
        end
    end
    if count < 3 then return nil end
    return floor(sum / count + 0.5), count
end

function GameInspect.InspectBuffGroups(unit, groups, now)
    if not api.GetAuraDataByIndex or type(groups) ~= "table" then return nil end
    if Core.InCombat() then return nil end
    if api.ShouldAurasBeSecret and flag(try(api.ShouldAurasBeSecret)) == true then return nil end
    local found, complete = {}, true
    for index = 1, 40 do
        local s_aura = try(api.GetAuraDataByIndex, unit, index, "HELPFUL")
        if not given(s_aura) then
            if complete and pass(api.GetAuraDataByIndex, unit, index, "HELPFUL") then
                return found, true
            end
            break
        end
        local aura = plain(s_aura)
        if type(aura) ~= "table" then break end
        local id = number(aura.spellId)
        if not id or id <= 0 then
            complete = false
        else
            for key, set in pairs(groups) do
                if set[id] then
                    local exp = number(aura.expirationTime)
                    local prev = found[key]
                    if prev == nil or exp == 0 or (exp and prev ~= 0 and exp > prev) then
                        found[key] = exp or 0
                    end
                end
            end
        end
    end
    return found, false
end

function GameInspect.Connected(unit)
    return flag(try(api.UnitIsConnected, unit))
end

function GameInspect.Visible(unit)
    return flag(try(api.UnitIsVisible, unit))
end

function GameInspect.Near(unit)
    local near, checked = plain(try(api.UnitInRange, unit))
    near, checked = flag(near), flag(checked)
    if checked == nil or near == nil then return nil end
    return checked and near
end

function GameInspect.InReach(unit)
    if not api.CheckInteractDistance then return true end
    if Core.InCombat() then return nil end
    return flag(try(api.CheckInteractDistance, unit, 1))
end

function GameInspect.TokenOf(guid)
    if type(guid) ~= "string" then return nil end
    return text(try(api.UnitTokenFromGUID, guid))
end

function GameInspect.InstanceGroup()
    if INSTANCE_CATEGORY == nil then return false end
    return flag(try(api.IsInGroup, INSTANCE_CATEGORY))
end

function GameInspect.RaidSlot(index)
    local s_name = try(api.GetRaidRosterInfo, index)
    return given(s_name), text(s_name)
end

function GameInspect.Epoch()
    return number(try(api.GetServerTime)) or number(try(api.time)) or 0
end

local listeners, listening = {}, false

local function onMessage(_, s_prefix, s_message, s_channel, s_sender)
    local prefix = text(s_prefix)
    local fn = prefix and listeners[prefix]
    if fn then fn(text(s_message), text(s_channel), text(s_sender)) end
end

function GameInspect.Prefix(prefix)
    return pass(client("C_ChatInfo", "RegisterAddonMessagePrefix"), prefix)
end

function GameInspect.Send(prefix, message, channel)
    return pass(client("C_ChatInfo", "SendAddonMessage"), prefix, message, channel)
end

function GameInspect.Listen(prefix, fn)
    if type(prefix) ~= "string" or type(fn) ~= "function" then return end
    listeners[prefix] = fn
    if not listening then listening = Core.On("CHAT_MSG_ADDON", onMessage) end
end

function GameInspect.SenderIs(sender, unit)
    if type(sender) ~= "string" or sender == "" or type(unit) ~= "string" then return false end
    local s_first, s_second = try(api.UnitName, unit)
    local first, second = plain(s_first, s_second)
    if type(first) == "string" and first ~= "" then
        local base = sender:match("^([^%-]+)") or sender
        if base == first then return true end
        if type(second) == "string" and second ~= "" and base == first .. " " .. second then return true end
    end

    if sender:find("-", 2, true) then
        local same = flag(try(api.UnitIsUnit, sender, unit))
        if same ~= nil then return same end
    end
    if type(first) ~= "string" then return nil end
    return false
end
