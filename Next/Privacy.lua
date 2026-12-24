local ADDON, ns = ...

local type, pairs, pcall, rawget, tostring = type, pairs, pcall, rawget, tostring
local byte, find, match, sub = string.byte, string.find, string.match, string.sub

local Core = ns.Core
local Game = ns.Game
local Text = ns.Text

local Privacy = Core.Module("Privacy", {})
_G.BayzUI_Privacy = Privacy

local SURFACE_OPT = {
    self = "privacySelf",
    target = "privacyTarget",
    party = "privacyParty",
    raid = "privacyRaid",
    pet = "privacyPet",
    plates = "privacyPlates",
    meters = "privacyMeters",
    tooltip = "privacyTooltip",
    buffdispel = "privacyBuffDispel",
    chat = "privacyChat",
}

local VALID_MODES = { keep = true, alias = true, hide = true }

local PRIVACY_KEYS = {
    "privacyEnabled", "privacyPrimary", "privacySecondary",
    "privacySelfName", "privacySelfSub",
    "privacySelf", "privacyTarget", "privacyParty", "privacyRaid",
    "privacyPet", "privacyPlates", "privacyMeters",
    "privacyTooltip", "privacyBuffDispel", "privacyChat",
}

local CHAT_EVENTS = {
    "CHAT_MSG_SAY", "CHAT_MSG_YELL",
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
    "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
    "CHAT_MSG_CHANNEL",
}

local KO_PLAYERS = {
    "새벽칼날", "별빛수호", "붉은송곳니", "서리발톱", "푸른불꽃", "달빛여우",
    "강철방패", "은빛화살", "폭풍망치", "안개걸음", "황금갈기", "그림자매",
    "바위주먹", "불꽃바람", "천둥발굽", "구름매", "새벽별", "서리바람",
    "검은깃털", "햇살지기", "빛의방패", "숲의노래", "별바람", "강철이빨",
    "푸른파도", "불멸의불꽃", "은빛여명", "바람칼날", "바다지기", "달빛방패",
    "눈꽃사수", "하늘매", "황혼의검", "초원지기", "붉은여우", "은빛발톱",
    "폭풍의눈", "안개수호", "별빛검", "새벽수호", "푸른여명", "불꽃창",
    "은빛바람", "겨울칼날", "노을지기", "별빛화살", "강철날개", "새벽바람",
}

local EN_PLAYERS = {
    "Dawnblade", "Starweaver", "Frostclaw", "Emberfall", "Silverbow", "Stormhammer",
    "Ashwind", "Ironcrest", "Moonstride", "Mistwalker", "Goldmane", "Shadowhawk",
    "Stonefist", "Wildspark", "Thunderhoof", "Cloudwing", "Sunwarden", "Nightbloom",
    "Steelhorn", "Brightshield", "Swiftleaf", "Oakheart", "Cindervale", "Snowcrest",
    "Skyrunner", "Duskblade", "Ravencrest", "Windcaller", "Tidekeeper", "Mossguard",
    "Amberfang", "Coldbrook", "Highwind", "Runewatch", "Flintarrow", "Deepwood",
    "Thornveil", "Sablewing", "Clearwater", "Hearthstone", "Frostvale", "Dawnstrider",
    "Stormbow", "Silvermane", "Ironbark", "Starcrest", "Emberwind", "Moonblade",
}

local KO_PETS = {
    "검은발톱", "숲지기", "불꽃꼬리", "서리늑대", "별빛부엉이", "바위발",
    "바람매", "달빛표범", "작은곰", "은빛여우", "천둥발", "안개냥",
    "불꽃매", "눈송이", "초록이", "철발톱",
}

local EN_PETS = {
    "Shadowpaw", "Timberclaw", "Emberfang", "Frostwolf", "Starowl", "Stonepaw",
    "Windhawk", "Mooncat", "Briar", "Silverfox", "Thunderpaw", "Misttail",
    "Sparkwing", "Snowball", "Thorn", "Ironclaw",
}

local KO_GUILDS = {
    "새벽여명", "은빛서약", "별빛원정대", "폭풍전선", "붉은방패", "황혼수호단",
    "강철결사", "달빛여단", "안개항구", "푸른불꽃단", "초원연합", "황금나침반",
    "서리봉우리", "구름쉼터", "빛의길잡이", "불멸의노래", "바다의별", "하늘요새",
    "숲의수호자", "검은독수리",
}

local EN_GUILDS = {
    "Dawnwatch", "Silver Pact", "Starbound", "Stormfront", "Iron Vanguard",
    "Twilight Keep", "Moonlight Order", "Mist Harbor", "Blue Flame", "Golden Compass",
    "Frostpeak", "Cloudrest", "Lightbearers", "Sea Stars", "Sky Citadel",
    "Wild Wardens", "Black Eagle", "Stone Circle", "Ember Guard", "Oak Circle",
}

local isSecretFn = rawget(_G, "issecretvalue")
local knownKeyByName, knownKeyCount = {}, 0
local myRealGuild = nil
local listeners = {}
local chatHooked = false
local started = false

local function isSecret(value)
    return type(isSecretFn) == "function" and isSecretFn(value) == true
end

local function plainStr(value)
    if isSecret(value) or type(value) ~= "string" then return nil end
    return value
end

local function useKorean()
    if Text and type(Text.Language) == "function" then
        return Text.Language() == "koKR"
    end
    local getLocale = rawget(_G, "GetLocale")
    return type(getLocale) == "function" and getLocale() == "koKR"
end

local function djb2(str)
    local h = 5381
    for i = 1, #str do
        h = (h * 33 + byte(str, i)) % 2147483647
    end
    return h
end

local function pick(pool, key)
    local n = #pool
    if n <= 0 then return "" end
    return pool[(djb2(key) % n) + 1]
end

local function stripRealm(name)
    if type(name) ~= "string" then return "" end
    local head = match(name, "^(.-)%s*%-")
    if head and head ~= "" then return head end
    return name
end

local function rememberPlayer(baseName, key)
    if type(baseName) ~= "string" or baseName == "" or type(key) ~= "string" or key == "" then return end
    if knownKeyByName[baseName] == nil then
        if knownKeyCount >= 300 then
            knownKeyByName, knownKeyCount = {}, 0
        end
        knownKeyCount = knownKeyCount + 1
    end
    knownKeyByName[baseName] = key
end

local function selfName()
    if Game and type(Game.Name) == "function" then
        return plainStr(Game.Name("player"))
    end
    return nil
end

local function isSelfUnit(unit, cleanName)
    if type(unit) == "table" then
        return unit.own == true
    end
    if type(unit) == "string" then
        if unit == "player" or unit == "vehicle" then return true end
        if Game and type(Game.Same) == "function" then
            return Game.Same(unit, "player") == true
        end
        return false
    end
    if unit == nil and type(cleanName) == "string" and cleanName ~= "" then
        local me = selfName()
        if me and me ~= "" then
            return stripRealm(cleanName) == stripRealm(me)
        end
    end
    return false
end

local function classifyUnit(unit, isPet)
    if isPet == true then
        return true, true
    end
    if type(unit) == "table" then
        if unit.pet == true then return true, true end
        if unit.player == true or unit.own == true or unit.member == true then return true, false end
        return false, false
    end
    if type(unit) == "string" and unit ~= "" then
        if unit == "player" or unit == "vehicle" or find(unit, "^party%d+$") or find(unit, "^raid%d+$") then
            return true, false
        end
        if unit == "pet" or find(unit, "^partypet%d+$") or find(unit, "^raidpet%d+$") then
            return true, true
        end
        if Game then
            if Game.IsPlayer(unit) == true then return true, false end
            if Game.IsPlayerControlled(unit) == true then return true, true end
        end
        return false, false
    end
    if unit == nil then
        return true, false
    end
    return false, false
end

local function selfAlias()
    local custom = plainStr(Core.Option("privacySelfName"))
    if custom and custom ~= "" then return custom end
    local guid = Game and plainStr(Game.GUID("player")) or nil
    local me = selfName()
    local key = (guid and guid ~= "" and guid)
        or (me and me ~= "" and stripRealm(me))
        or "player"
    return pick(useKorean() and KO_PLAYERS or EN_PLAYERS, key)
end

local function resolvePlayerAlias(unit, cleanName)
    if isSelfUnit(unit, cleanName) then return selfAlias() end
    local guid
    if type(unit) == "string" and Game then
        guid = plainStr(Game.GUID(unit))
    elseif type(unit) == "table" then
        guid = plainStr(unit.guid)
    end
    local base = (cleanName and cleanName ~= "") and stripRealm(cleanName) or nil
    if guid and guid ~= "" and base and base ~= "" then
        rememberPlayer(base, guid)
    end
    local key = (guid and guid ~= "" and guid)
        or (base and base ~= "" and (knownKeyByName[base] or base))
        or (type(unit) == "string" and unit ~= "" and unit)
        or "player"
    return pick(useKorean() and KO_PLAYERS or EN_PLAYERS, key)
end

local function resolvePetAlias(unit, cleanName)
    local guid
    if type(unit) == "string" and Game then
        guid = plainStr(Game.GUID(unit))
    elseif type(unit) == "table" then
        guid = plainStr(unit.guid)
    end
    local base = (cleanName and cleanName ~= "") and stripRealm(cleanName) or nil
    local key = (guid and guid ~= "" and guid)
        or (base and base ~= "" and base)
        or (type(unit) == "string" and unit ~= "" and unit)
        or "pet"
    return pick(useKorean() and KO_PETS or EN_PETS, key)
end

local function resolveGuildAlias(unit, inner)
    local isOwn = isSelfUnit(unit, nil)
    if isOwn and inner and inner ~= "" then
        myRealGuild = inner
    end
    local customSub = plainStr(Core.Option("privacySelfSub"))
    if customSub and customSub ~= "" then
        if isOwn or (inner and inner ~= "" and myRealGuild and inner == myRealGuild) then
            return customSub
        end
    end
    local guid
    if type(unit) == "string" and Game then
        guid = plainStr(Game.GUID(unit))
    elseif type(unit) == "table" then
        guid = plainStr(unit.guid)
    end
    local key = (inner and inner ~= "" and ("g:" .. inner))
        or (guid and guid ~= "" and guid)
        or (type(unit) == "string" and unit ~= "" and unit)
        or "guild"
    return pick(useKorean() and KO_GUILDS or EN_GUILDS, key)
end

local function resolvePetSubAlias(unit, inner)
    if inner and inner ~= "" then
        local owner, kind = match(inner, "^(.+)의%s+(.+)$")
        if owner and kind then
            return resolvePlayerAlias(nil, owner) .. "의 " .. kind
        end
        owner, kind = match(inner, "^(.+)'s%s+(.+)$")
        if owner and kind then
            return resolvePlayerAlias(nil, owner) .. "'s " .. kind
        end
        owner, kind = match(inner, "^(.+)'%s+(.+)$")
        if owner and kind then
            return resolvePlayerAlias(nil, owner) .. "' " .. kind
        end
        kind, owner = match(inner, "^([A-Za-z]+)%s+of%s+(.+)$")
        if kind and owner then
            return kind .. " of " .. resolvePlayerAlias(nil, owner)
        end
    end
    local guid = type(unit) == "string" and Game and plainStr(Game.GUID(unit)) or nil
    local key = (guid and guid ~= "" and ("p:" .. guid))
        or (inner and inner ~= "" and ("p:" .. inner))
        or (type(unit) == "string" and unit ~= "" and ("p:" .. unit))
        or "petowner"
    local ownerAlias = pick(useKorean() and KO_PLAYERS or EN_PLAYERS, key)
    if useKorean() then
        return ownerAlias .. "의 소환수"
    end
    return ownerAlias .. "'s Pet"
end

function Privacy.Active(surface)
    if Core.Option("privacyEnabled") ~= true then return false end
    if surface == nil or surface == "" then return true end
    local opt = SURFACE_OPT[surface]
    if not opt then return false end
    return Core.Option(opt) == true
end

function Privacy.SurfaceForUnit(unit)
    if type(unit) == "table" then
        if unit.pet == true then return "pet" end
        if unit.own == true then return "self" end
        if unit.member == true then return "party" end
        return "target"
    end
    if type(unit) ~= "string" then return "target" end
    if unit == "player" or unit == "vehicle" then return "self" end
    if unit == "pet" or find(unit, "^partypet%d+$") or find(unit, "^raidpet%d+$") then return "pet" end
    if find(unit, "^party%d+$") then return "party" end
    if find(unit, "^raid%d+$") then return "raid" end
    if find(unit, "^nameplate%d+$") then return "plates" end
    return "target"
end

function Privacy.PrimaryMode()
    local mode = Core.Option("privacyPrimary")
    return VALID_MODES[mode] and mode or "alias"
end

function Privacy.SecondaryMode()
    local mode = Core.Option("privacySecondary")
    return VALID_MODES[mode] and mode or "hide"
end

function Privacy.TransformPrimary(unit, realName, surface, isPet)
    local surf = surface or Privacy.SurfaceForUnit(unit)
    if not Privacy.Active(surf) then return realName, false end
    local mode = Privacy.PrimaryMode()
    if mode == "keep" then return realName, false end
    local eligible, pet = classifyUnit(unit, isPet)
    if not eligible then return realName, false end
    if mode == "hide" then return "", true end
    local clean = plainStr(realName)
    if pet then
        return resolvePetAlias(unit, clean), true
    end
    return resolvePlayerAlias(unit, clean), true
end

function Privacy.TransformSecondary(unit, realSub, surface, isPet)
    local surf = surface or Privacy.SurfaceForUnit(unit)
    if not Privacy.Active(surf) then return realSub, false end
    local mode = Privacy.SecondaryMode()
    if mode == "keep" then return realSub, false end
    local eligible, pet = classifyUnit(unit, isPet)
    if not eligible then return realSub, false end
    local clean = plainStr(realSub)
    if clean == "" then return "", false end
    if mode == "hide" then return "", true end
    local hasBrackets = false
    local inner = clean
    if clean and sub(clean, 1, 1) == "<" and sub(clean, -1) == ">" then
        hasBrackets = true
        inner = sub(clean, 2, -2)
        if inner == "" then return realSub, false end
    end
    local out
    if pet then
        out = resolvePetSubAlias(unit, inner)
    else
        out = resolveGuildAlias(unit, inner)
    end
    if hasBrackets and out ~= "" then
        out = "<" .. out .. ">"
    end
    return out, true
end

function Privacy.TransformChatSender(senderName)
    if not Privacy.Active("chat") then return senderName, false end
    local mode = Privacy.PrimaryMode()
    if mode == "keep" then return senderName, false end
    local clean = plainStr(senderName)
    if not clean or clean == "" then return senderName, false end
    if mode == "hide" then return "...", true end
    return resolvePlayerAlias(nil, clean), true
end

local function chatFilter(_, _, msg, author, lang, chan, author2, ...)
    if not Privacy.Active("chat") then return false end
    if isSecret(author) then return false end
    local newAuthor, changed = Privacy.TransformChatSender(author)
    if not changed then return false end
    local newAuthor2 = author2
    if not isSecret(author2) and type(author2) == "string" and author2 ~= "" then
        newAuthor2 = newAuthor
    end
    return false, msg, newAuthor, lang, chan, newAuthor2, ...
end

local function syncChatFilter()
    local want = Privacy.Active("chat") and Privacy.PrimaryMode() ~= "keep"
    if want == chatHooked then return end
    local fnName = want and "ChatFrame_AddMessageEventFilter" or "ChatFrame_RemoveMessageEventFilter"
    local fn = rawget(_G, fnName)
    if type(fn) ~= "function" then return end
    for i = 1, #CHAT_EVENTS do
        pcall(fn, CHAT_EVENTS[i], chatFilter)
    end
    chatHooked = want
end

local PRIVACY_CVARS = { "UnitNameOwn", "UnitNamePlayerGuild", "UnitNamePlayerPVPTitle" }

local function manageCVar(name, wantHide)
    local GamePlates = ns.GamePlates
    if GamePlates and GamePlates.Known then
        if wantHide then
            if GamePlates.Known(name) then GamePlates.Take(name, "0") end
        elseif GamePlates.Owned(name) then
            GamePlates.GiveBack(name)
        end
        return
    end
    local db = Core.db
    local kept = type(db) == "table" and type(db.cvars) == "table" and db.cvars or nil
    if not kept or Core.InCombat() then return end
    local cvarApi = rawget(_G, "C_CVar")
    local getFn = (type(cvarApi) == "table" and cvarApi.GetCVar) or rawget(_G, "GetCVar")
    local setFn = (type(cvarApi) == "table" and cvarApi.SetCVar) or rawget(_G, "SetCVar")
    if type(getFn) ~= "function" or type(setFn) ~= "function" then return end
    local ok, cur = pcall(getFn, name)
    if not ok or cur == nil or isSecret(cur) then return end
    cur = tostring(cur)
    if wantHide then
        if kept[name] == nil then
            kept[name] = { orig = cur, ours = "0" }
        end
        if cur ~= "0" then pcall(setFn, name, "0") end
    elseif type(kept[name]) == "table" then
        local orig = kept[name].orig
        if type(orig) == "string" and cur == kept[name].ours and orig ~= cur then
            pcall(setFn, name, orig)
        end
        kept[name] = nil
    end
end

local function hasOwnedCVar()
    local db = Core.db
    local kept = type(db) == "table" and type(db.cvars) == "table" and db.cvars or nil
    if not kept then return false end
    for i = 1, #PRIVACY_CVARS do
        if kept[PRIVACY_CVARS[i]] ~= nil then return true end
    end
    return false
end

local function syncCVars()
    local platesOn = Privacy.Active("plates")
    local prim = Privacy.PrimaryMode()
    local sec = Privacy.SecondaryMode()
    local hideOwn = platesOn and Core.Option("privacySelf") == true and prim ~= "keep"
    local hideSec = platesOn and sec ~= "keep"
    if not hideOwn and not hideSec and not hasOwnedCVar() then return end
    manageCVar("UnitNameOwn", hideOwn)
    manageCVar("UnitNamePlayerGuild", hideSec)
    manageCVar("UnitNamePlayerPVPTitle", hideSec)
end

local function refreshPlates()
    local Plates, Looks, GamePlates = ns.Plates, ns.PlateLooks, ns.GamePlates
    if not (Plates and Looks and GamePlates and type(GamePlates.Each) == "function") then return end
    GamePlates.Each(function(token)
        local ew = Plates.Enemy and Plates.Enemy(token)
        if ew and Looks.EnemyName then Looks.EnemyName(ew) end
        local fw = Plates.Friend and Plates.Friend(token)
        if fw then
            if Looks.FriendName then Looks.FriendName(fw) end
            if Looks.FriendSub then Looks.FriendSub(fw) end
        end
    end)
end

function Privacy.OnChange(key, fn)
    if type(key) == "function" and fn == nil then
        fn = key
    end
    if key == nil then return end
    if fn == nil then
        listeners[key] = nil
        return
    end
    if type(fn) ~= "function" then return end
    listeners[key] = fn
end

function Privacy.Notify()
    syncChatFilter()
    Core.AfterCombat("Privacy.cvars", syncCVars)
    local View = ns.View
    if View and type(View.MarkAll) == "function" then
        View.MarkAll("info")
    end
    refreshPlates()
    local Plates = ns.Plates
    if Plates and type(Plates.ApplySettings) == "function" then Plates.ApplySettings() end
    for _, fn in pairs(listeners) do
        Core.Call(fn, Privacy)
    end
end

local function onSettingChanged()
    Privacy.Notify()
end

function Privacy.Start()
    if started then return end
    started = true
    Core.OnOption(PRIVACY_KEYS, onSettingChanged)
    if Text and type(Text.OnLanguage) == "function" then
        Text.OnLanguage(onSettingChanged)
    end
    syncChatFilter()
    if Core.Option("privacyEnabled") == true or hasOwnedCVar() then
        Core.AfterCombat("Privacy.cvars", syncCVars)
    end
end
