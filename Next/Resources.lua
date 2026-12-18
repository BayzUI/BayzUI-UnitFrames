local ADDON, ns = ...

local type, pairs, pcall, rawget, tostring = type, pairs, pcall, rawget, tostring
local floor, format = math.floor, string.format
local GetTime = GetTime

local Core, Game, GameCast, View = ns.Core, ns.Game, ns.GameCast, ns.View
local PALETTE, SIZES, POWER = Core.PALETTE, Core.SIZES, Game.POWER

local Resources = Core.Module("Resources", {})

local NAME = "resources"
local WIDTH = SIZES.big.w - 2
local HOLDER_HEIGHT, HOLDER_DROP = 18, 4
local PIPS, PIP_HEIGHT, PIP_GAP = 5, 6, 3
local MANA_HEIGHT, MANA_DROP = 5, 9
local SHARD, SHARD_ICON, SHARD_SIZE = 6265, 134075, 12
local SPARK = "Interface\\CastingBar\\UI-CastingBar-Spark"
local HAPPY = "Interface\\PetPaperDollFrame\\UI-PetHappiness"
local HAPPY_CUT = {
    { 0.375, 0.5625, 0, 0.359375 },
    { 0.1875, 0.375, 0, 0.359375 },
    { 0, 0.1875, 0, 0.359375 },
}
local TICK, FIVE = 2, 5
local GAIN = 15
local TICK_MIN = 1.8
local CAST_GAP = 0.3
local REST_AT_FULL = false
local WHITE, GOLD = { 1, 1, 1 }, { 1, 0.85, 0.4 }
local BACKDROP = { bgFile = Core.BAR, edgeFile = Core.BAR, tile = false, tileSize = 0, edgeSize = 1,
    insets = { left = 0, right = 0, top = 0, bottom = 0 } }
local Look = ns.BarArt

local player, pet
local spark
local S = {}

local function role(view)
    if view.group then return nil end
    if view.key == "player" then return "player" end
    if view.key == "pet" then return "pet" end
    if view.root == "player" and view.kind == "big" then return "preview" end
    return nil
end

local function wantsPips(class)
    return (class == "ROGUE" or class == "DRUID") and Core.Option("comboPoints") == true
end

local function wantsMana(class)
    return class == "DRUID" and Core.Option("druidMana") == true
end

local function wantsSpark(class)
    return class ~= nil and class ~= "WARRIOR" and Core.Option("powerTicks") == true
end

local function uses(view)
    local who = role(view)
    if not who then return false end
    local class = Game.MyClass()
    if who == "pet" then return class == "HUNTER" end
    if who == "preview" then return wantsPips(class) end
    return wantsPips(class) or wantsMana(class) or class == "WARLOCK" or wantsSpark(class)
end

local function show(region, on)
    if on then region:Show() else region:Hide() end
end

local function sparkOff()
    if not spark or not S.phase then return end
    S.phase = nil
    spark.group:Stop()
    spark.holder:Hide()
end

local function sparkTo(color, duration, loop)
    if not spark then return end
    spark.group:Stop()
    spark.move:SetOffset(WIDTH, 0)
    spark.move:SetDuration(duration)
    spark.group:SetLooping(loop and "REPEAT" or "NONE")
    spark.light:SetVertexColor(color[1], color[2], color[3], 1)
    spark.holder:Show()
    spark.group:Play()
    S.phase = loop and "tick" or "five"
end

local function onSweepDone()
    if S.phase == "five" then
        S.phase = nil
        spark.holder:Hide()
    end
end

local ticking = false

local function powerMode()
    if not spark or not ticking or Core.Option("powerTicks") ~= true then return nil end
    if not spark.bar:IsShown() then return nil end
    local kind = Game.PowerType("player")
    if kind == POWER.ENERGY then return "energy" end
    if kind == POWER.MANA then return "mana" end
    return nil
end

local function powerNow()
    return GameCast.Power(S.mode == "energy" and POWER.ENERGY or POWER.MANA)
end

local function resetSpark()
    S.mode = powerMode()
    S.fiveStart, S.castAt, S.dropAt, S.tickAt, S.unknownCost, S.last = nil, nil, nil, nil, nil, nil
    if S.mode then S.last = (powerNow()) end
    sparkOff()
end

local function onFrequent(_, _, word)
    if powerMode() ~= S.mode then resetSpark() end
    if S.mode == nil then return end
    local now = GetTime()
    local value, most = powerNow()
    local last = S.last
    S.last = value
    local nearCast = S.castAt ~= nil and now - S.castAt <= CAST_GAP

    local what = GameCast.Word(word)
    if S.mode == "energy" then
        if what ~= nil and what ~= "ENERGY" then return end
        local tick = false
        if value == nil then
            tick = not nearCast
        elseif last then
            tick = value - last >= GAIN
        end

        if tick and S.phase == "tick" and S.tickAt and now - S.tickAt < TICK_MIN then tick = false end
        if REST_AT_FULL and value and most and most > 0 and value >= most then
            sparkOff()
            return
        end
        if tick then
            S.tickAt = now
            sparkTo(WHITE, TICK, true)
        end
        return
    end
    if what ~= nil and what ~= "MANA" then return end

    if value and last and value < last then
        S.dropAt = now
        if nearCast and S.unknownCost and not (S.fiveStart and S.castAt and S.fiveStart >= S.castAt) then
            S.fiveStart = now
            sparkTo(GOLD, FIVE, false)
        end
    end
end

local function onCast(_, _, _, spell)
    local now = GetTime()
    S.castAt = now
    if S.mode ~= "mana" then return end
    local cost = GameCast.CostsMana(spell)
    S.unknownCost = cost == nil

    if cost or (cost == nil and S.dropAt and now - S.dropAt <= CAST_GAP) then
        S.fiveStart = now
        sparkTo(GOLD, FIVE, false)
    end
end

local function makeSpark(view, own)
    local power = view.parts.power
    local bar = power and power.bar
    if not bar then return end
    local holder = View.Frame(view.content)
    holder:SetSize(12, 12)
    holder:SetPoint("CENTER", bar, "LEFT", 0, 0)
    holder:SetFrameLevel(bar:GetFrameLevel() + 5)
    holder:Hide()
    local light = holder:CreateTexture(nil, "OVERLAY")
    light:SetTexture(SPARK)
    light:SetBlendMode("ADD")
    light:SetSize(12, SIZES.big.power * 2.2)
    light:SetPoint("CENTER", holder, "CENTER", 0, 0)
    local group = holder:CreateAnimationGroup()
    local move = group:CreateAnimation("Translation")
    group:SetScript("OnFinished", onSweepDone)
    own.spark = { holder = holder, light = light, group = group, move = move, bar = bar }
    spark = own.spark
end

local function mark()
    if player then View.Mark(player, NAME) end
end

local function onPower(_, _, word)
    local what = GameCast.Word(word)
    if what == nil or what == "COMBO_POINTS" or what == "MANA" then mark() end
end

local function onDisplay()
    resetSpark()
    mark()
end

local function onHappy()
    if pet then View.Mark(pet, NAME) end
end

local GROUPS = {
    power = { { "player", "UNIT_POWER_UPDATE", onPower }, { "player", "UNIT_MAXPOWER", onPower } },
    target = { { false, "PLAYER_TARGET_CHANGED", mark }, { false, "COMBO_TARGET_CHANGED", mark } },
    form = { { false, "UPDATE_SHAPESHIFT_FORM", mark } },
    bags = { { false, "BAG_UPDATE_DELAYED", mark } },
    display = { { "player", "UNIT_DISPLAYPOWER", onDisplay } },
    ticks = { { "player", "UNIT_POWER_FREQUENT", onFrequent }, { "player", "UNIT_SPELLCAST_SUCCEEDED", onCast },
        { false, "PLAYER_ENTERING_WORLD", resetSpark } },
    happy = { { "pet", "UNIT_HAPPINESS", onHappy }, { false, "PET_UI_UPDATE", onHappy } },
}
local listening = {}

local function listen(name, on)
    on = on and true or false
    if (listening[name] == true) == on then return false end
    listening[name] = on or nil
    local list = GROUPS[name]
    for i = 1, #list do
        local token, event, fn = list[i][1], list[i][2], list[i][3]
        if token then
            if on then Core.OnUnit(token, event, fn) else Core.OffUnit(token, event, fn) end
        elseif on then
            Core.On(event, fn)
        else
            Core.Off(event, fn)
        end
    end
    return true
end

local function live(view)
    if not view then return false end
    local own = view.parts[NAME]
    return own ~= nil and own.used == true and view.shown == true and not view.sample and view.token ~= nil
end

local function watch()
    local class = Game.MyClass()
    local on = live(player)
    local own = on and player.parts[NAME] or nil
    local points = on and own.pips ~= nil and wantsPips(class)
    local mana = on and own.mana ~= nil and wantsMana(class)
    local ticks = on and own.spark ~= nil and wantsSpark(class)
    listen("power", points or mana)
    listen("target", points)
    listen("form", (points or mana) and class == "DRUID")
    listen("bags", on and own.shard ~= nil)
    listen("display", points or mana or ticks)
    if listen("ticks", ticks) then
        ticking = ticks and true or false
        resetSpark()
    end
    listen("happy", live(pet))
end

local function leftEdge(view)
    local Paint = ns.Paint
    if Paint and Paint.Box then
        local left = Paint.Box(view)
        if type(left) == "number" then return left end
    end
    local _, height = Core.FrameSize("big")
    if SIZES.big.portrait and Core.Option("portraits") == true and Core.PORTRAIT_SIDE[view.root] == "LEFT" then
        return height
    end
    return 1
end

local function makePips(own, holder)
    local each = (WIDTH - (PIPS - 1) * PIP_GAP) / PIPS
    local pips = {}
    for i = 1, PIPS do
        local pip = View.Frame(holder, "StatusBar")
        Look.Fill(pip)
        pip:SetStatusBarColor(1, 0.82 - i * 0.08, 0.2, 1)
        pip:SetSize(each, PIP_HEIGHT)
        pip:SetPoint("TOPLEFT", holder, "TOPLEFT", (i - 1) * (each + PIP_GAP), 0)
        pip:SetMinMaxValues(i - 1, i)
        pip:SetValue(0)
        local ground = pip:CreateTexture(nil, "BACKGROUND")
        ground:SetAllPoints(pip)
        ground:SetColorTexture(PALETTE.barBg[1], PALETTE.barBg[2], PALETTE.barBg[3], PALETTE.barBg[4])
        pip:Hide()
        pips[i] = pip
    end
    own.pips, own.pipsOn = pips, false
end

local function makeMana(own, holder)
    local bar = View.Frame(holder, "StatusBar", "BackdropTemplate")
    Look.Fill(bar)
    local mana, ground, edge = PALETTE.mana, PALETTE.frameBg, PALETTE.frameEdge
    bar:SetStatusBarColor(mana[1], mana[2], mana[3], mana[4])
    bar:SetSize(WIDTH, MANA_HEIGHT)
    bar:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -MANA_DROP)
    bar:SetBackdrop(BACKDROP)
    bar:SetBackdropColor(ground[1], ground[2], ground[3], ground[4])
    bar:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4])
    bar:Hide()
    own.mana, own.manaOn = bar, false
end

local function makeShards(own, holder)
    local icon = holder:CreateTexture(nil, "ARTWORK")
    icon:SetSize(SHARD_SIZE, SHARD_SIZE)
    icon:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 2)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:Hide()
    local text = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("LEFT", icon, "RIGHT", 3, 0)
    text:Hide()
    own.shard, own.shardText, own.shardOn = icon, text, false
end

local function makeHappy(view, own)
    local icon = view.content:CreateTexture(nil, "OVERLAY")
    icon:SetSize(16, 16)
    icon:SetPoint("RIGHT", view.content, "LEFT", -2, 0)
    icon:SetTexture(HAPPY)
    icon:Hide()
    own.happy, own.happyLevel = icon, nil
end

local function hideAll(own)
    if own.pips and own.pipsOn then
        own.pipsOn = false
        for i = 1, PIPS do own.pips[i]:Hide() end
    end
    if own.mana and own.manaOn then
        own.manaOn = false
        own.mana:Hide()
    end
    if own.shard and own.shardOn then
        own.shardOn, own.shardCount = false, nil
        own.shard:Hide()
        own.shardText:Hide()
    end
    if own.happy and own.happyLevel then
        own.happyLevel = nil
        own.happy:Hide()
    end
end

local function layout(view, used)
    local own = view.parts[NAME]
    local who = role(view)
    own.used = used and who ~= nil
    if who == "player" then player = view elseif who == "pet" then pet = view end
    if not own.used then
        hideAll(own)
        return watch()
    end
    local class = Game.MyClass()
    if who == "pet" then
        if not own.happy then makeHappy(view, own) end
        return watch()
    end
    local pips = wantsPips(class)
    local mana = who == "player" and wantsMana(class)
    local shards = who == "player" and class == "WARLOCK"
    local holder = own.holder
    if not holder and (pips or mana or shards) then
        holder = View.Frame(view.content)
        holder:SetHeight(HOLDER_HEIGHT)
        own.holder = holder
    end
    if holder then
        local left = leftEdge(view)
        if own.left ~= left then
            own.left = left
            holder:ClearAllPoints()
            holder:SetPoint("TOPLEFT", view.content, "BOTTOMLEFT", left, -HOLDER_DROP)
            holder:SetPoint("TOPRIGHT", view.content, "BOTTOMRIGHT", 0, -HOLDER_DROP)
        end
    end
    if pips and not own.pips then makePips(own, holder) end
    if mana and not own.mana then makeMana(own, holder) end
    if shards and not own.shard then makeShards(own, holder) end
    if who == "player" and not own.spark and wantsSpark(class) then makeSpark(view, own) end
    watch()
end

local function catNow(class)
    if class == "ROGUE" then return true end
    return Game.PowerType("player") == POWER.ENERGY or Game.FormID() == 1
end

local function paintPips(own, unit, sample, class)
    local pips = own.pips
    if not pips then return end
    local on = wantsPips(class) and (sample or catNow(class))
    if on then
        local fed, count = GameCast.FillCombo(pips, unit)
        if count then
            on = count > 0
        elseif fed then

            on = Game.Exists("target") ~= false and Game.CanAttack("target") ~= false
        else
            on = false
        end
    end
    if on ~= own.pipsOn then
        own.pipsOn = on
        for i = 1, PIPS do show(pips[i], on) end
    end
end

local function paintMana(own, sample, class)
    local bar = own.mana
    if not bar then return end
    local on = false
    if not sample and wantsMana(class) then
        local kind = Game.PowerType("player")
        on = kind ~= nil and kind ~= POWER.MANA
    end
    if on then GameCast.FillMana(bar) end
    if on ~= own.manaOn then
        own.manaOn = on
        show(bar, on)
    end
end

local function paintShards(own, sample)
    local icon = own.shard
    if not icon then return end
    local count
    if not sample then count = GameCast.ItemCount(SHARD) end
    local on = count ~= nil
    if on then
        if not own.shardPainted then own.shardPainted = GameCast.ItemIcon(icon, SHARD, SHARD_ICON) end
        if count ~= own.shardCount then
            own.shardCount = count
            own.shardText:SetText(tostring(floor(count)))
        end
    end
    if on ~= own.shardOn then
        own.shardOn = on
        if not on then own.shardCount = nil end
        show(icon, on)
        show(own.shardText, on)
    end
end

local function paintHappy(own, sample)
    local icon = own.happy
    if not icon then return end
    local level
    if not sample then level = (GameCast.Happiness()) end
    if level == own.happyLevel then return end
    own.happyLevel = level
    if level then
        local cut = HAPPY_CUT[level]
        icon:SetTexCoord(cut[1], cut[2], cut[3], cut[4])
        icon:Show()
    else
        icon:Hide()
    end
end

local function paint(view, unit)
    local own = view.parts[NAME]
    local who = role(view)
    local sample = type(unit) == "table"
    if who == "pet" then
        paintHappy(own, sample)
    elseif who then
        local class = Game.MyClass()
        paintPips(own, unit, sample, class)
        paintMana(own, sample, class)
        paintShards(own, sample)

        if who == "player" and not own.spark and wantsSpark(class) then makeSpark(view, own) end
    end
    watch()
end

local function drop(view)
    if view == player then resetSpark() end
    watch()
end

local function hide()
    watch()
end

local function tip(view, tooltip)
    if role(view) ~= "pet" or view.sample then return false end
    local level, damage = GameCast.Happiness()
    if not level then return false end
    local words = rawget(_G, "PET_HAPPINESS" .. level)
    if type(words) ~= "string" then return false end
    tooltip:AddLine(words, 1, 0.82, 0)
    local form = rawget(_G, "PET_DAMAGE_PERCENTAGE")
    if type(form) == "string" and damage then
        local ok, line = pcall(format, form, damage)
        if ok then tooltip:AddLine(line, 1, 1, 1) end
    end
    return true
end

View.Part(NAME, {
    order = 150,
    kinds = { big = true, pet = true },
    uses = uses,
    layout = layout,
    paint = paint,
    drop = drop,
    hide = hide,
    tip = tip,
})

Core.OnOption({ "comboPoints", "druidMana", "powerTicks", "portraits" }, function()
    View.Reconsider(NAME)
end)

function Resources.Summary()
    local groups = {}
    for name in pairs(listening) do groups[name] = true end
    return { mode = S.mode, phase = S.phase, listening = groups }
end
