local ADDON, ns = ...

local type, pairs, rawget, pcall, tostring = type, pairs, rawget, pcall, tostring
local floor, format = math.floor, string.format
local CreateFrame, UIParent = CreateFrame, UIParent

local Core, Text = ns.Core, ns.Text
local Options = Core.Module("Options", {})

Options.TABS = { "frames", "display", "cast", "auras", "group", "plates", "privacy", "about" }

local WINDOW, POPUP, ENTRY = "BayzUIUnitFramesConfig", "BayzUIUnitFramesDonate", "BayzUIUnitFramesOptionsPanel"
local ACCENT = { 94 / 255, 198 / 255, 105 / 255 }
local ART = "Interface\\AddOns\\" .. ADDON .. "\\Libs\\BayzUISkin\\Media\\"
local STEP, BIG_STEP = 0.05, 0.1
local LANGUAGE_LINE = "/bzuf lang auto | ko | en | de | fr | es | ru | cn | tw"

Text.Add({
    koKR = {
        opt_partyScale = "파티 크기",
        opt_raidScale = "공격대 크기",
        opt_readyAutoPopReadyCheck = "전투 준비 시 출격 체크 자동 열기",
        opt_readyAutoPopInstance = "던전·공격대 입장 시 출격 체크 자동 열기",
        tip_partyScale = "전체 크기를 기준으로 파티 프레임만 따로 조절합니다.",
        tip_raidScale = "전체 크기를 기준으로 공격대 프레임만 따로 조절합니다.",
        tip_readyAutoPopReadyCheck = "전투 준비 확인이 시작되면 전투 중이 아닐 때 내 출격 체크 창을 자동으로 엽니다.",
        tip_readyAutoPopInstance = "던전이나 공격대에 새로 입장할 때 내구도·가방·소모품·마법부여를 점검합니다.",
        secStatus = "현재 상태", secPresets = "빠른 프리셋 (원클릭)",
        kpiFrames = "활성 %d/%d", kpiLocked = "잠금", kpiUnlocked = "이동 가능",
        kpiTestOff = "테스트: 꺼짐", kpiTestAlone = "테스트: 혼자", kpiTestParty = "테스트: 파티", kpiTestRaid = "테스트: 공격대",
        kpiCombatSafe = "안전", kpiCombatWait = "전투 중 대기",
        kpiPending = "적용 대기", kpiSynced = "동기화",
        presetSolo = "솔로", presetParty = "5인 파티", presetRaidHealer = "공격대 힐러", presetTank = "탱커",
        tipPresetSolo = "1인 플레이용: 공격대 내 파티 숨김, 위협 미터·거리 흐림 해제, 기본 크기.",
        tipPresetParty = "5인 던전용: 역할 정렬, 위협 미터, 거리 흐림, 파티 크기 110%.",
        tipPresetRaidHealer = "공격대 힐러용: 공격대 자원 바, 역할 정렬, 거리 흐림, 공격대 크기 115%.",
        tipPresetTank = "탱커용: 탱커 위협 색, 위협 미터, 역할 정렬, 전체 크기 105%.",
        presetApplied = "프리셋 적용됨: %s",
        resetDone = "모든 프레임 위치·크기를 초기화했습니다.",
        resetDeferred = "전투가 끝나면 모든 프레임 위치·크기가 초기화됩니다.",
        tipPrePull = "개인 출격 체크 창(내구도·가방·소모품·마법부여·버프)을 열거나 닫습니다.",
        wordOn = "켬", wordOff = "끔", wordClose = "닫기", languageAuto = "자동",
        tabCast = "시전·자원", tabAuras = "버프·디버프", tabGroup = "파티·공격대", tabPlates = "이름표",
        tabPrivacy = "촬영 모드", tabAbout = "정보",
        secGeneral = "일반", secMarks = "표식", secCast = "시전바", secResources = "자원", secKick = "차단 경고",
        secCommands = "명령어",
        optionsHelp = "설정에 마우스를 올리면 설명이 나옵니다. 바꾼 값은 바로 적용되고, 전투 중에 바꿀 수 없는 것은 전투가 끝나면 적용됩니다.",
        aurasUnavailable = "이 클라이언트는 애드온에 버프·디버프 아이콘을 제공하지 않아, 이 탭의 설정은 효과가 없습니다.",
        readyOpen = "준비표 열기",
        cmdOpen = "/bzuf · 이 창 열기·닫기",
        cmdReady = "/bzuf 준비표 · 준비표 열기",
        tipEnabled = "%s: 이 BayzUI 프레임을 켜거나 끕니다.",
        tipLock = "잠금을 풀면 모든 프레임이 미리보기로 나타나 끌어서 옮길 수 있으며, 다 옮긴 뒤 다시 잠급니다.",
        testOn = "테스트 모드 (가상 대원)", testOff = "테스트 모드 끝내기",
        tipTest = "가상의 파티원·공격대원으로 프레임을 실제처럼 보여 주며, 화면 위쪽 막대에서 혼자·파티·공격대 40명을 고릅니다.",
        tipResetPos = "모든 프레임을 기본 위치와 크기로 되돌립니다.",
        tipReadiness = "파티·공격대원의 음식, 영약, 마법부여 상태를 보여 줍니다.",
        tipDonate = "후원 링크를 복사할 수 있게 보여 줍니다.",
        tipFriendly_default = "아군 이름표를 게임 기본 모양 그대로 둡니다.",
        tipFriendly_name = "아군은 체력바 없이 이름만 표시합니다.",
        tipFriendly_bar = "아군은 이름 아래에 얇은 체력바를 표시합니다.",
        tip_hideBlizzard = "BayzUI가 대신하는 게임 기본 프레임을 숨기며, 끈 뒤에는 /reload 해야 기본 프레임이 돌아옵니다.",
        tip_scale = "모든 프레임의 크기를 함께 바꾸며, 프레임 위에서 Ctrl + 휠을 돌리면 그 프레임만 바뀝니다.",
        tip_language = "이 애드온 글자의 언어이며, 자동은 게임 언어를 따릅니다.",
        tip_classColor = "플레이어의 체력바를 초록색 대신 직업 색으로 칠합니다.",
        tip_portraits = "내 캐릭터와 대상 프레임 옆에 초상화를 표시합니다.",
        tip_threatBorder = "위협 수준이 오르면 프레임 테두리가 노랑, 주황, 빨강으로 바뀝니다.",
        tip_threatMeter = "그룹 전투 중 현재 대상의 상위 위협 수준(110%/130% 어그로 기준)을 컴팩트한 미터로 표시합니다.",
        tip_rangeFade = "주문이 닿지 않는 거리의 파티·공격대원을 흐리게 표시합니다.",
        tip_targetRange = "대상 프레임에 대략적인 사거리(10/28/40야드)를 표시합니다.",
        tip_brightGhost = "사망 시 유령 화면의 흐릿한 필터(ffxDeath)를 꺼서 시야를 밝게 합니다.",
        tip_cursorRing = "전투 중 마우스 커서 위치를 찾기 쉽게 얇은 링을 표시합니다.",
        tip_healPrediction = "들어올 치유와 보호막을 체력바에 이어서 표시합니다.",
        tip_healthFX = "체력바의 광택, 전투 중 깜빡임, 체력이 낮을 때의 경고 효과입니다.",
        tip_hitFX = "맞거나 치유받을 때 체력바에 잔상과 번쩍임을 표시합니다.",
        tip_healthText = "내 캐릭터·대상·주시 대상 프레임의 체력 글자 형식입니다.",
        tip_smallText = "대상의 대상·소환수 프레임의 체력 글자 형식입니다.",
        tip_partyText = "파티 프레임의 체력 글자 형식입니다.",
        tip_raidText = "공격대 프레임의 체력 글자 형식입니다.",
        tip_classification = "정예·희귀·우두머리 대상에 색 테두리와 이름 옆 표식을 붙입니다.",
        tip_roleIcons = "파티·공격대 프레임과 아군 이름표에 탱커·힐러·딜러 표시를 붙입니다.",
        tip_playerCastbar = "내 캐릭터 프레임 위에 내 시전바를 표시하며, 켜져 있는 동안 게임 기본 시전바는 숨깁니다.",
        tip_targetCastbar = "대상 프레임 위에 시전바를 표시합니다.",
        tip_focusCastbar = "주시 대상 프레임 위에 시전바를 표시합니다.",
        tip_comboPoints = "도적과 드루이드의 연계 점수를 표시합니다.",
        tip_druidMana = "곰·표범 변신 중에도 드루이드의 마나 바를 표시합니다.",
        tip_powerTicks = "자원 바에 다음 기력 틱과 마나 5초 규칙을 표시합니다.",
        tip_kickWarn = "차단할 수 있는 시전에 깜빡이는 테두리를 표시하며, 내 차단기가 준비되면 빨강, 재사용 대기 중이면 보라입니다.",
        tip_kickTargetOnly = "이름표의 차단 경고를 내 대상과 주시 대상에만 표시합니다.",
        tip_kickSound = "차단할 수 있는 시전이 시작되면 소리를 냅니다.",
        tip_playerAuras = "내 캐릭터 프레임에 버프·디버프 아이콘을 표시합니다.",
        tip_targetAuras = "대상과 주시 대상 프레임에 버프·디버프 아이콘을 표시합니다.",
        tip_onlyMyDebuffs = "대상과 주시 대상에는 내가 건 디버프만 표시합니다.",
        tip_bigMyAuras = "내가 건 효과를 대상·주시 대상·파티 프레임에서 더 크게, 먼저 표시합니다.",
        tip_partyBuffs = "파티 프레임에 버프 아이콘을 표시합니다.",
        tip_partyDebuffs = "파티 프레임에 디버프 아이콘을 표시하고, 내가 해제할 수 있으면 테두리 색으로 알립니다.",
        tip_raidBuffs = "공격대 프레임에 내가 건 지속 치유와 보호막을 아이콘으로 표시합니다.",
        tip_raidDebuffs = "공격대 프레임에 디버프 아이콘을 표시하고, 내가 해제할 수 있으면 테두리 색으로 알립니다.",
        tip_partyShowPlayer = "파티 프레임에 내 캐릭터도 함께 표시합니다.",
        tip_partyRoleOrder = "파티 프레임을 탱커, 힐러, 나머지 순서로 놓습니다.",
        tip_partyHorizontal = "파티원을 위아래 대신 옆으로 나란히 놓습니다.",
        tip_partyInRaid = "공격대에 들어가도 파티 프레임을 계속 표시합니다.",
        tip_raidHorizontal = "공격대의 각 파티를 세로줄 대신 가로줄로 놓습니다.",
        tip_raidPower = "공격대원 체력 아래에 얇은 마나·기력 바를 표시합니다.",
        tip_readyWarnMinutes = "준비표에서 음식과 영약의 남은 시간이 이 값 이하이면 강조합니다.",
        tip_nameplates = "적 이름표를 BayzUI 모양으로 바꾸며, 끄면 게임 기본 이름표를 씁니다.",
        tip_plateCastbar = "적 이름표 아래에 시전바를 표시합니다.",
        tip_plateDebuffs = "내가 건 디버프를 적 이름표 위에 아이콘으로 표시합니다.",
        tip_plateThreat = "전투 중인 적의 이름표를 내 위협 수준에 따라 노랑, 주황, 빨강으로 칠합니다.",
        tip_plateTankMode = "탱커 기준 색으로, 내가 붙잡고 있으면 파랑, 놓치는 중이면 주황, 다른 사람에게 가 있으면 빨강입니다.",
        tip_plateFadeOthers = "대상이 있는 동안 다른 적의 이름표를 흐리게 표시합니다.",
        tip_plateClassification = "정예·희귀·우두머리 적에 색 테두리와 이름 옆 표식을 붙입니다.",
        tip_plateQuest = "퀘스트에 필요한 적을 표시합니다.",
        tip_plateOverlap = "이름표가 위로 쌓이지 않고 각자 대상 위에 머뭅니다 (게임 설정).",
        tip_plateScale = "BayzUI 이름표의 크기입니다.",
        tip_plateFriendlyGuild = "아군 플레이어 이름 아래에 길드 이름을 표시합니다.",
        tip_plateFriendlyIcons = "아군 이름 옆에 직업, 소환수의 발바닥, NPC의 기능을 나타내는 작은 아이콘을 붙입니다.",
        tip_plateFriendlyNPCs = "아군 NPC의 이름과 칭호를 표시합니다.",
        tip_plateFriendlyPets = "아군 소환수의 이름과 주인을 표시합니다.",
        tip_friendlyHideInstance = "던전과 공격대 안에서는 아군 이름표를 표시하지 않습니다 (게임 설정).",
        cmdPrivacy = "/bzuf 촬영 · 촬영 모드 켜기·끄기",
        privacyCmdNote = "보스·몬스터·NPC 이름은 유지됩니다 · 빠른 전환: /bzuf 촬영",
        tip_privacyEnabled = "촬영·방송 중 플레이어와 소환수 이름을 지어낸 이름으로 바꾸거나 숨깁니다.",
        tip_privacyPrimary = "캐릭터와 소환수의 주 이름을 원래대로 둘지, 지어낸 이름으로 바꿀지, 숨길지 고릅니다.",
        tip_privacySecondary = "길드 이름과 소환수 주인 표시를 원래대로 둘지, 바꿀지, 숨길지 고릅니다.",
        tip_privacySelfName = "내 캐릭터에 쓸 별명을 직접 입력하며, 비우면 일관된 가상 이름이 붙습니다.",
        tip_privacySelfSub = "내 길드·보조명에 쓸 이름을 직접 입력하며, 비우면 가상 길드 이름이 붙습니다.",
        tip_privacySelf = "내 캐릭터 프레임과 내 머리 위 이름에 촬영 모드를 적용합니다.",
        tip_privacyTarget = "대상, 대상의 대상, 주시 대상 프레임의 플레이어 이름에 적용합니다.",
        tip_privacyParty = "파티 프레임의 파티원 이름에 촬영 모드를 적용합니다.",
        tip_privacyRaid = "공격대 프레임의 공격대원 이름에 촬영 모드를 적용합니다.",
        tip_privacyPet = "소환수, 파티 소환수, 공격대 소환수 프레임 이름에 적용합니다.",
        tip_privacyPlates = "머리 위 이름표와 기본 길드·칭호 표시를 가립니다. 던전·공격대 안에서는 게임이 이름 바꾸기를 막으므로 아군 이름표를 통째로 숨깁니다.",
        tip_privacyMeters = "실시간 위협 미터기와 준비 확인 창 이름에 적용합니다.",
        tip_privacyTooltip = "BayzUI 툴팁에 표시되는 플레이어와 길드 이름에 연동합니다.",
        tip_privacyBuffDispel = "BayzUI 버프·해제 보드의 캐릭터 이름에 연동합니다.",
        tip_privacyChat = "대화창 발신자 이름을 바꿉니다 (기본 꺼짐).",
    },
    enUS = {
        opt_partyScale = "Party size",
        opt_raidScale = "Raid size",
        opt_readyAutoPopReadyCheck = "Auto-open Pre-Pull on ready check",
        opt_readyAutoPopInstance = "Auto-open Pre-Pull on instance entry",
        tip_partyScale = "Scale only party frames relative to the global size.",
        tip_raidScale = "Scale only raid frames relative to the global size.",
        tip_readyAutoPopReadyCheck = "Automatically opens the Pre-Pull Autopilot checklist when a ready check starts out of combat.",
        tip_readyAutoPopInstance = "Automatically checks durability, bags, consumables, enchants and buffs upon entering a dungeon or raid.",
        secStatus = "Live Status", secPresets = "Quick Presets (1-Click)",
        kpiFrames = "Active %d/%d", kpiLocked = "Locked", kpiUnlocked = "Unlocked",
        kpiTestOff = "Test: Off", kpiTestAlone = "Test: Solo", kpiTestParty = "Test: Party", kpiTestRaid = "Test: Raid",
        kpiCombatSafe = "Safe", kpiCombatWait = "Combat lock",
        kpiPending = "Pending apply", kpiSynced = "Synced",
        presetSolo = "Solo", presetParty = "5-Man Party", presetRaidHealer = "Raid Healer", presetTank = "Tank",
        tipPresetSolo = "Solo defaults: party hidden in raid, threat meter & range fade off, 100% scale.",
        tipPresetParty = "5-man dungeon: role order, threat meter, range fade, 110% party scale.",
        tipPresetRaidHealer = "Raid healer: raid power bars, role order, range fade, 115% raid scale.",
        tipPresetTank = "Tank: tank threat plates, threat meter, role order, 105% global scale.",
        presetApplied = "Preset applied: %s",
        resetDone = "All frame positions and scales reset.",
        resetDeferred = "Frame positions and scales will reset after combat.",
        tipPrePull = "Open or close your Pre-Pull checklist (durability, bags, consumables, enchants, buffs).",
        wordOn = "On", wordOff = "Off", wordClose = "Close", languageAuto = "Auto",
        tabCast = "Cast & power", tabAuras = "Buffs & debuffs", tabGroup = "Party & raid", tabPlates = "Nameplates",
        tabPrivacy = "Recording", tabAbout = "About",
        secGeneral = "General", secMarks = "Marks", secCast = "Cast bars", secResources = "Resources",
        secKick = "Interrupt warning", secCommands = "Commands",
        optionsHelp = "Point at a setting to read what it does. A change applies at once; what cannot change in combat follows when the fight ends.",
        aurasUnavailable = "This client does not give buff and debuff icons to addons, so the settings on this tab have no effect.",
        readyOpen = "Open the readiness table",
        cmdOpen = "/bzuf · opens or closes this window",
        cmdReady = "/bzuf ready · the readiness table",
        tipEnabled = "%s: turns this BayzUI frame on or off.",
        tipLock = "Unlocked, every frame shows as a preview you can drag; lock them again when you are done.",
        testOn = "Test mode (sample members)", testOff = "End test mode",
        tipTest = "Shows the frames with sample party and raid members as they look in play; pick alone, party or raid 40 on the bar at the top.",
        tipResetPos = "Puts every frame back to its default place and size.",
        tipReadiness = "Shows who in your group has food, a flask and enchants.",
        tipDonate = "Shows the support link so that you can copy it.",
        tipFriendly_default = "Friendly nameplates keep the game's own look.",
        tipFriendly_name = "Friendly units show only their name, without a health bar.",
        tipFriendly_bar = "Friendly units show their name over a thin health bar.",
        tip_hideBlizzard = "Hides the game's own unit frames that BayzUI replaces; after turning this off, type /reload to get them back.",
        tip_scale = "Size of all unit frames together; Ctrl + mouse wheel over a frame changes that frame alone.",
        tip_language = "Language of this addon's texts; Auto follows the game.",
        tip_classColor = "Health bars of players take their class colour instead of green.",
        tip_portraits = "Shows a portrait beside the player frame and the target frame.",
        tip_threatBorder = "The edge of a frame turns yellow, orange or red as the threat rises.",
        tip_threatMeter = "Shows a compact live threat meter for your current target during group combat.",
        tip_rangeFade = "Party and raid members out of reach of your spells are drawn faded.",
        tip_targetRange = "Shows approximate distance brackets (10/28/40 yd) on the target frame.",
        tip_brightGhost = "Disables the hazy death screen filter (ffxDeath) for brighter ghost visibility.",
        tip_cursorRing = "Draws a subtle click-through ring around your mouse cursor.",
        tip_healPrediction = "Incoming heals and shields continue the health bar.",
        tip_healthFX = "Gloss on the health bars, a pulse in combat and a warning look at low health.",
        tip_hitFX = "A trail and a flash on the health bar when a unit is hit or healed.",
        tip_healthText = "What the health text of the player, target and focus frames shows.",
        tip_smallText = "What the health text of the target-of-target and pet frames shows.",
        tip_partyText = "What the health text of the party frames shows.",
        tip_raidText = "What the health text of the raid frames shows.",
        tip_classification = "Elite, rare and boss targets get a coloured edge and a mark by the name.",
        tip_roleIcons = "Tank, healer and damage marks on party frames, raid frames and friendly nameplates.",
        tip_playerCastbar = "Your cast bar over the player frame; the game's own cast bar is hidden while this is on.",
        tip_targetCastbar = "A cast bar over the target frame.",
        tip_focusCastbar = "A cast bar over the focus frame.",
        tip_comboPoints = "Shows the combo points of rogues and druids.",
        tip_druidMana = "A druid in bear or cat form still sees the mana bar.",
        tip_powerTicks = "Marks the next energy tick and the five-second rule of mana on the power bar.",
        tip_kickWarn = "A cast you can interrupt gets a pulsing edge: red while your interrupt is ready, violet while it is on cooldown.",
        tip_kickTargetOnly = "On nameplates the interrupt warning shows only for your target and your focus.",
        tip_kickSound = "Plays a sound when a cast you can interrupt begins.",
        tip_playerAuras = "Buff and debuff icons at the player frame.",
        tip_targetAuras = "Buff and debuff icons at the target frame and the focus frame.",
        tip_onlyMyDebuffs = "Target and focus show only the debuffs you applied.",
        tip_bigMyAuras = "Effects you applied are drawn larger and first on the target, focus and party frames.",
        tip_partyBuffs = "Buff icons on the party frames.",
        tip_partyDebuffs = "Debuff icons on the party frames, with a coloured edge for what you can dispel.",
        tip_raidBuffs = "Your own heals over time and shields as icons on the raid frames.",
        tip_raidDebuffs = "Debuff icons on the raid frames, with a coloured edge for what you can dispel.",
        tip_partyShowPlayer = "Your own character is shown with the party frames.",
        tip_partyRoleOrder = "Orders the party frames: tank, healer, then the others.",
        tip_partyHorizontal = "Party members stand side by side instead of one under the other.",
        tip_partyInRaid = "Keeps the party frames on screen while you are in a raid.",
        tip_raidHorizontal = "Each raid group is a row instead of a column.",
        tip_raidPower = "A thin mana or energy bar under the health of each raid member.",
        tip_readyWarnMinutes = "In the readiness table, food and flask timers at or below this time are marked.",
        tip_nameplates = "Enemy nameplates take the BayzUI look; off leaves the game's own nameplates.",
        tip_plateCastbar = "A cast bar under the nameplate of an enemy.",
        tip_plateDebuffs = "Your own debuffs as icons over the nameplate of an enemy.",
        tip_plateThreat = "The nameplate of an enemy in combat is coloured by your threat: yellow, orange, red.",
        tip_plateTankMode = "Colours for a tank: blue while you hold the enemy, orange while you are losing it, red when it is on someone else.",
        tip_plateFadeOthers = "While you have a target, the other enemy nameplates are drawn faded.",
        tip_plateClassification = "Elite, rare and boss enemies get a coloured edge and a mark by the name.",
        tip_plateQuest = "Marks the enemies you need for a quest.",
        tip_plateOverlap = "Nameplates stay over their units instead of stacking upward (a game setting).",
        tip_plateScale = "Size of the BayzUI nameplates.",
        tip_plateFriendlyGuild = "The guild name under the name of a friendly player.",
        tip_plateFriendlyIcons = "A small icon by a friendly name: the class, a paw for a pet, the service of an NPC.",
        tip_plateFriendlyNPCs = "Friendly NPCs show their name and title.",
        tip_plateFriendlyPets = "Pets of friendly players show their name and owner.",
        tip_friendlyHideInstance = "No friendly nameplates inside dungeons and raids (a game setting).",
        cmdPrivacy = "/bzuf privacy · toggle recording mode",
        privacyCmdNote = "Bosses, mobs and NPCs keep their names · Toggle: /bzuf privacy",
        tip_privacyEnabled = "Replaces or hides player and pet names for recording and streaming.",
        tip_privacyPrimary = "Choose whether primary player and pet names stay, use aliases or hide.",
        tip_privacySecondary = "Choose whether guild and pet owner lines stay, use aliases or hide.",
        tip_privacySelfName = "Optional alias for your own character; leave empty for an automatic alias.",
        tip_privacySelfSub = "Optional alias for your own guild; leave empty for an automatic guild.",
        tip_privacySelf = "Apply recording mode to your player frame and own floating name.",
        tip_privacyTarget = "Apply to players on target, target-of-target and focus frames.",
        tip_privacyParty = "Apply recording mode to party member frames.",
        tip_privacyRaid = "Apply recording mode to raid member frames.",
        tip_privacyPet = "Apply recording mode to pet, party pet and raid pet frames.",
        tip_privacyPlates = "Apply to overhead nameplates and Blizzard floating guild/title CVars. In dungeons and raids the game does not allow renaming, so friendly nameplates are hidden there.",
        tip_privacyMeters = "Apply to the live threat meter and raid readiness window.",
        tip_privacyTooltip = "Share recording mode masking with BayzUI-Tooltip.",
        tip_privacyBuffDispel = "Share recording mode masking with BayzUI-BuffDispel.",
        tip_privacyChat = "Mask player sender names in chat channels (off by default).",
    },
    deDE = {
        opt_partyScale = "Gruppengröße",
        opt_raidScale = "Schlachtzuggröße",
        opt_readyAutoPopReadyCheck = "Ausflug-Check bei Bereitschaftscheck",
        opt_readyAutoPopInstance = "Ausflug-Check beim Instanzbeitritt",
        tip_partyScale = "Nur Gruppenfenster relativ zur allgemeinen Größe skalieren.",
        tip_raidScale = "Nur Schlachtzugfenster relativ zur allgemeinen Größe skalieren.",
        tip_readyAutoPopReadyCheck = "Öffnet die Pre-Pull-Checkliste automatisch beim Bereitschaftscheck außerhalb des Kampfes.",
        tip_readyAutoPopInstance = "Prüft Haltbarkeit, Taschen, Verbrauchsgüter und Verzauberungen beim Betreten einer Instanz.",
        secStatus = "Status", secPresets = "Schnell-Presets (1-Klick)",
        kpiFrames = "Aktiv %d/%d", kpiLocked = "Gesperrt", kpiUnlocked = "Entsperrt",
        kpiTestOff = "Test: Aus", kpiTestAlone = "Test: Solo", kpiTestParty = "Test: Gruppe", kpiTestRaid = "Test: Raid",
        kpiCombatSafe = "Sicher", kpiCombatWait = "Kampfsperre",
        kpiPending = "Ausstehend", kpiSynced = "Synchron",
        presetSolo = "Solo", presetParty = "5er-Gruppe", presetRaidHealer = "Raid-Heiler", presetTank = "Tank",
        tipPresetSolo = "Solo-Standardwerte: 100% Größe, Bedrohungsliste aus.",
        tipPresetParty = "5er-Dungeon: Rollenreihenfolge, Bedrohungsliste, Reichweite, Gruppe 110%.",
        tipPresetRaidHealer = "Raid-Heiler: Raid-Kraftleisten, Reichweite, Raid 115%.",
        tipPresetTank = "Tank: Tank-Bedrohungsfarben, Bedrohungsliste, Größe 105%.",
        presetApplied = "Preset angewandt: %s",
        resetDone = "Alle Fensterpositionen und -größen zurückgesetzt.",
        resetDeferred = "Wird nach dem Kampf zurückgesetzt.",
        tipPrePull = "Öffnet oder schließt die Pre-Pull-Checkliste.",
        wordOn = "An", wordOff = "Aus", wordClose = "Schließen", languageAuto = "Automatisch",
        tabCast = "Zauber & Kraft", tabAuras = "Buffs & Debuffs", tabGroup = "Gruppe & Raid",
        tabPlates = "Plaketten", tabPrivacy = "Aufnahme", tabAbout = "Info",
        secGeneral = "Allgemein", secMarks = "Markierungen", secCast = "Zauberleisten", secResources = "Ressourcen",
        secKick = "Unterbrechungswarnung", secCommands = "Befehle",
        optionsHelp = "Zeige auf eine Einstellung, um zu lesen, was sie bewirkt. Eine Änderung gilt sofort; was im Kampf nicht geändert werden kann, folgt nach dem Kampf.",
        aurasUnavailable = "Dieser Client gibt Addons keine Buff- und Debuff-Symbole, daher haben die Einstellungen dieses Reiters keine Wirkung.",
        readyOpen = "Bereitschaftstabelle öffnen",
        cmdOpen = "/bzuf · öffnet oder schließt dieses Fenster",
        cmdReady = "/bzuf ready · die Bereitschaftstabelle",
        tipEnabled = "%s: schaltet dieses BayzUI-Fenster ein oder aus.",
        tipLock = "Entsperrt erscheint jedes Fenster als Vorschau zum Ziehen; danach wieder sperren.",
        testOn = "Testmodus (Beispielmitglieder)", testOff = "Testmodus beenden",
        tipTest = "Zeigt die Fenster mit Beispielmitgliedern für Gruppe und Schlachtzug wie im Spiel; oben in der Leiste Allein, Gruppe oder Schlachtzug 40 wählen.",
        tipResetPos = "Setzt jedes Fenster auf seinen Standardplatz und seine Standardgröße zurück.",
        tipReadiness = "Zeigt, wer in der Gruppe Essen, ein Fläschchen und Verzauberungen hat.",
        tipDonate = "Zeigt den Spendenlink zum Kopieren.",
        tipFriendly_default = "Freundliche Plaketten behalten das Aussehen des Spiels.",
        tipFriendly_name = "Freundliche Einheiten zeigen nur ihren Namen, ohne Lebensbalken.",
        tipFriendly_bar = "Freundliche Einheiten zeigen ihren Namen über einem dünnen Lebensbalken.",
        tip_hideBlizzard = "Blendet die Standardfenster des Spiels aus, die BayzUI ersetzt; nach dem Ausschalten bringt /reload sie zurück.",
        tip_scale = "Größe aller Fenster zusammen; Strg + Mausrad über einem Fenster ändert nur dieses.",
        tip_language = "Sprache der Texte dieses Addons; Automatisch folgt dem Spiel.",
        tip_classColor = "Lebensbalken von Spielern erhalten die Klassenfarbe statt Grün.",
        tip_portraits = "Zeigt ein Porträt neben dem Spielerfenster und dem Zielfenster.",
        tip_threatBorder = "Der Rand eines Fensters wird mit steigender Bedrohung gelb, orange oder rot.",
        tip_threatMeter = "Zeigt im Gruppenkampf eine kompakte Bedrohungsliste für dein Ziel.",
        tip_rangeFade = "Gruppen- und Schlachtzugmitglieder außer Reichweite deiner Zauber werden blass dargestellt.",
        tip_targetRange = "Zeigt die ungefähre Entfernung am Zielfenster an.",
        tip_brightGhost = "Schaltet den Todes-Bildschirmfilter (ffxDeath) aus.",
        tip_cursorRing = "Zeichnet einen dezenten Ring um den Mauszeiger.",
        tip_healPrediction = "Eingehende Heilung und Schilde setzen den Lebensbalken fort.",
        tip_healthFX = "Glanz auf den Lebensbalken, ein Pulsieren im Kampf und ein Warnbild bei wenig Leben.",
        tip_hitFX = "Eine Spur und ein Aufblitzen auf dem Lebensbalken, wenn eine Einheit getroffen oder geheilt wird.",
        tip_healthText = "Was der Lebenstext der Fenster von Spieler, Ziel und Fokus zeigt.",
        tip_smallText = "Was der Lebenstext der Fenster von Ziel des Ziels und Begleiter zeigt.",
        tip_partyText = "Was der Lebenstext der Gruppenfenster zeigt.",
        tip_raidText = "Was der Lebenstext der Schlachtzugfenster zeigt.",
        tip_classification = "Elite-, rare und Boss-Ziele erhalten einen farbigen Rand und eine Markierung am Namen.",
        tip_roleIcons = "Markierungen für Tank, Heiler und Schaden an Gruppenfenstern, Schlachtzugfenstern und freundlichen Plaketten.",
        tip_playerCastbar = "Deine Zauberleiste über dem Spielerfenster; die Zauberleiste des Spiels ist dabei ausgeblendet.",
        tip_targetCastbar = "Eine Zauberleiste über dem Zielfenster.",
        tip_focusCastbar = "Eine Zauberleiste über dem Fokusfenster.",
        tip_comboPoints = "Zeigt die Combopunkte von Schurken und Druiden.",
        tip_druidMana = "Ein Druide sieht auch in Bären- oder Katzengestalt die Manaleiste.",
        tip_powerTicks = "Markiert auf der Ressourcenleiste den nächsten Energietick und die Fünf-Sekunden-Regel des Manas.",
        tip_kickWarn = "Ein Zauber, den du unterbrechen kannst, erhält einen pulsierenden Rand: rot, wenn deine Unterbrechung bereit ist, violett während ihrer Abklingzeit.",
        tip_kickTargetOnly = "Auf Plaketten erscheint die Unterbrechungswarnung nur für dein Ziel und deinen Fokus.",
        tip_kickSound = "Spielt einen Ton, wenn ein Zauber beginnt, den du unterbrechen kannst.",
        tip_playerAuras = "Buff- und Debuff-Symbole am Spielerfenster.",
        tip_targetAuras = "Buff- und Debuff-Symbole am Zielfenster und am Fokusfenster.",
        tip_onlyMyDebuffs = "Ziel und Fokus zeigen nur die Debuffs, die du gewirkt hast.",
        tip_bigMyAuras = "Von dir gewirkte Effekte erscheinen größer und zuerst an Ziel-, Fokus- und Gruppenfenstern.",
        tip_partyBuffs = "Buff-Symbole an den Gruppenfenstern.",
        tip_partyDebuffs = "Debuff-Symbole an den Gruppenfenstern, mit farbigem Rand für das, was du bannen kannst.",
        tip_raidBuffs = "Deine eigenen Heilungen über Zeit und Schilde als Symbole an den Schlachtzugfenstern.",
        tip_raidDebuffs = "Debuff-Symbole an den Schlachtzugfenstern, mit farbigem Rand für das, was du bannen kannst.",
        tip_partyShowPlayer = "Dein eigener Charakter wird bei den Gruppenfenstern mit angezeigt.",
        tip_partyRoleOrder = "Ordnet die Gruppenfenster: Tank, Heiler, dann die anderen.",
        tip_partyHorizontal = "Gruppenmitglieder stehen nebeneinander statt untereinander.",
        tip_partyInRaid = "Behält die Gruppenfenster auch im Schlachtzug auf dem Bildschirm.",
        tip_raidHorizontal = "Jede Schlachtzuggruppe ist eine Zeile statt einer Spalte.",
        tip_raidPower = "Eine dünne Mana- oder Energieleiste unter dem Leben jedes Schlachtzugmitglieds.",
        tip_readyWarnMinutes = "In der Bereitschaftstabelle werden Essens- und Fläschchenzeiten bis zu dieser Dauer hervorgehoben.",
        tip_nameplates = "Gegnerische Plaketten erhalten das BayzUI-Aussehen; ausgeschaltet bleiben die Plaketten des Spiels.",
        tip_plateCastbar = "Eine Zauberleiste unter der Plakette eines Gegners.",
        tip_plateDebuffs = "Deine eigenen Debuffs als Symbole über der Plakette eines Gegners.",
        tip_plateThreat = "Die Plakette eines Gegners im Kampf wird nach deiner Bedrohung gefärbt: gelb, orange, rot.",
        tip_plateTankMode = "Farben für Tanks: blau, solange du den Gegner hältst, orange, wenn du ihn verlierst, rot, wenn er bei jemand anderem ist.",
        tip_plateFadeOthers = "Solange du ein Ziel hast, werden die anderen gegnerischen Plaketten blass dargestellt.",
        tip_plateClassification = "Elite-, rare und Boss-Gegner erhalten einen farbigen Rand und eine Markierung am Namen.",
        tip_plateQuest = "Markiert die Gegner, die du für eine Quest brauchst.",
        tip_plateOverlap = "Plaketten bleiben über ihren Einheiten, statt sich nach oben zu stapeln (eine Spieleinstellung).",
        tip_plateScale = "Größe der BayzUI-Plaketten.",
        tip_plateFriendlyGuild = "Der Gildenname unter dem Namen eines freundlichen Spielers.",
        tip_plateFriendlyIcons = "Ein kleines Symbol neben einem freundlichen Namen: die Klasse, eine Pfote für Begleiter, der Dienst eines NSC.",
        tip_plateFriendlyNPCs = "Freundliche NSCs zeigen ihren Namen und Titel.",
        tip_plateFriendlyPets = "Begleiter freundlicher Spieler zeigen ihren Namen und Besitzer.",
        tip_friendlyHideInstance = "In Dungeons und Schlachtzügen werden keine freundlichen Plaketten angezeigt (eine Spieleinstellung).",
        cmdPrivacy = "/bzuf privacy · Aufnahmemodus umschalten",
        privacyCmdNote = "Bosse, Gegner und NSCs behalten ihre Namen · /bzuf privacy",
        tip_privacyEnabled = "Ersetzt oder verbirgt Spieler- und Begleiternamen bei Aufnahmen.",
        tip_privacyPrimary = "Wählt, ob Hauptnamen bleiben, Decknamen nutzen oder ausgeblendet werden.",
        tip_privacySecondary = "Wählt, ob Gilde und Besitzer bleiben, Decknamen nutzen oder ausgeblendet werden.",
        tip_privacySelfName = "Eigener Deckname für deinen Charakter; leer erzeugt automatisch einen.",
        tip_privacySelfSub = "Eigener Deckname für deine Gilde; leer erzeugt automatisch eine.",
        tip_privacySelf = "Wendet den Aufnahmemodus auf dein Spielerfenster und deinen Namen an.",
        tip_privacyTarget = "Wendet den Modus auf Ziel-, Ziel-des-Ziels- und Fokusfenster an.",
        tip_privacyParty = "Wendet den Aufnahmemodus auf Gruppenfenster an.",
        tip_privacyRaid = "Wendet den Aufnahmemodus auf Schlachtzugfenster an.",
        tip_privacyPet = "Wendet den Aufnahmemodus auf Begleiterfenster an.",
        tip_privacyPlates = "Wendet den Modus auf Plaketten und schwebende Gilden-/Titel-CVars an. In Dungeons und Schlachtzügen erlaubt das Spiel kein Umbenennen, daher werden freundliche Plaketten dort ausgeblendet.",
        tip_privacyMeters = "Wendet den Modus auf die Bedrohungsliste und die Bereitschaftstabelle an.",
        tip_privacyTooltip = "Teilt die Namensmaskierung mit BayzUI-Tooltip.",
        tip_privacyBuffDispel = "Teilt die Namensmaskierung mit BayzUI-BuffDispel.",
        tip_privacyChat = "Maskiert Absendernamen in Chatkanälen (standardmäßig aus).",
    },
    frFR = {
        opt_partyScale = "Taille du groupe",
        opt_raidScale = "Taille du raid",
        tip_partyScale = "Ajuste les cadres de groupe par rapport à la taille globale.",
        tip_raidScale = "Ajuste les cadres de raid par rapport à la taille globale.",
        wordOn = "Oui", wordOff = "Non", wordClose = "Fermer", languageAuto = "Automatique",
        tabCast = "Sorts & énergie", tabAuras = "Effets", tabGroup = "Groupe & raid", tabPlates = "Barres d'info",
        tabPrivacy = "Capture", tabAbout = "À propos",
        secGeneral = "Général", secMarks = "Marques", secCast = "Barres d'incantation", secResources = "Ressources",
        secKick = "Alerte d'interruption", secCommands = "Commandes",
        optionsHelp = "Pointez un réglage pour lire ce qu'il fait. Un changement s'applique aussitôt ; ce qui ne peut pas changer en combat suit à la fin du combat.",
        aurasUnavailable = "Ce client ne donne pas aux addons les icônes d'améliorations et d'affaiblissements : les réglages de cet onglet sont sans effet.",
        readyOpen = "Ouvrir le tableau de préparation",
        cmdOpen = "/bzuf · ouvre ou ferme cette fenêtre",
        cmdReady = "/bzuf ready · le tableau de préparation",
        tipEnabled = "%s : active ou désactive ce cadre BayzUI.",
        tipLock = "Déverrouillés, tous les cadres s'affichent en aperçu à faire glisser ; verrouillez-les ensuite.",
        testOn = "Mode test (membres fictifs)", testOff = "Quitter le mode test",
        tipTest = "Affiche les cadres avec des membres fictifs de groupe et de raid, comme en jeu ; choisissez seul, groupe ou raid 40 dans la barre du haut.",
        tipResetPos = "Remet chaque cadre à sa place et à sa taille par défaut.",
        tipReadiness = "Montre qui, dans le groupe, a un repas, un flacon et des enchantements.",
        tipDonate = "Affiche le lien de soutien pour le copier.",
        tipFriendly_default = "Les barres alliées gardent l'apparence du jeu.",
        tipFriendly_name = "Les unités alliées n'affichent que leur nom, sans barre de vie.",
        tipFriendly_bar = "Les unités alliées affichent leur nom au-dessus d'une fine barre de vie.",
        tip_hideBlizzard = "Masque les cadres du jeu qu'BayzUI remplace ; après l'avoir désactivé, tapez /reload pour les retrouver.",
        tip_scale = "Taille de tous les cadres à la fois ; Ctrl + molette sur un cadre ne change que celui-ci.",
        tip_language = "Langue des textes de cet addon ; Automatique suit le jeu.",
        tip_classColor = "Les barres de vie des joueurs prennent la couleur de leur classe au lieu du vert.",
        tip_portraits = "Affiche un portrait à côté du cadre du joueur et du cadre de la cible.",
        tip_threatBorder = "La bordure d'un cadre devient jaune, orange ou rouge quand la menace monte.",
        tip_threatMeter = "Affiche un compteur de menace compact sur la cible en combat de groupe.",
        tip_rangeFade = "Les membres du groupe et du raid hors de portée de vos sorts sont estompés.",
        tip_targetRange = "Affiche la distance approximative sur le cadre de cible.",
        tip_brightGhost = "Désactive le filtre brumeux en fantôme (ffxDeath).",
        tip_cursorRing = "Affiche un anneau discret autour du curseur.",
        tip_healPrediction = "Les soins entrants et les boucliers prolongent la barre de vie.",
        tip_healthFX = "Reflet sur les barres de vie, pulsation en combat et alerte quand la vie est basse.",
        tip_hitFX = "Une traînée et un éclair sur la barre de vie quand une unité est touchée ou soignée.",
        tip_healthText = "Ce qu'affiche le texte de vie des cadres du joueur, de la cible et du focus.",
        tip_smallText = "Ce qu'affiche le texte de vie des cadres de la cible de la cible et du familier.",
        tip_partyText = "Ce qu'affiche le texte de vie des cadres de groupe.",
        tip_raidText = "Ce qu'affiche le texte de vie des cadres de raid.",
        tip_classification = "Les cibles élites, rares et boss reçoivent une bordure colorée et une marque près du nom.",
        tip_roleIcons = "Marques de tank, de soigneur et de dégâts sur les cadres de groupe, les cadres de raid et les barres alliées.",
        tip_playerCastbar = "Votre barre d'incantation au-dessus du cadre du joueur ; celle du jeu est alors masquée.",
        tip_targetCastbar = "Une barre d'incantation au-dessus du cadre de la cible.",
        tip_focusCastbar = "Une barre d'incantation au-dessus du cadre du focus.",
        tip_comboPoints = "Affiche les points de combo des voleurs et des druides.",
        tip_druidMana = "Un druide en forme d'ours ou de félin voit toujours sa barre de mana.",
        tip_powerTicks = "Marque sur la barre de ressource le prochain tick d'énergie et la règle des cinq secondes du mana.",
        tip_kickWarn = "Une incantation que vous pouvez interrompre reçoit une bordure qui pulse : rouge si votre interruption est prête, violette pendant son temps de recharge.",
        tip_kickTargetOnly = "Sur les barres d'info, l'alerte d'interruption ne s'affiche que pour votre cible et votre focus.",
        tip_kickSound = "Joue un son quand une incantation que vous pouvez interrompre commence.",
        tip_playerAuras = "Icônes d'améliorations et d'affaiblissements sur le cadre du joueur.",
        tip_targetAuras = "Icônes d'améliorations et d'affaiblissements sur le cadre de la cible et le cadre du focus.",
        tip_onlyMyDebuffs = "La cible et le focus n'affichent que les affaiblissements que vous avez lancés.",
        tip_bigMyAuras = "Les effets que vous avez lancés sont plus grands et placés en premier sur les cadres de cible, de focus et de groupe.",
        tip_partyBuffs = "Icônes d'améliorations sur les cadres de groupe.",
        tip_partyDebuffs = "Icônes d'affaiblissements sur les cadres de groupe, avec une bordure colorée pour ce que vous pouvez dissiper.",
        tip_raidBuffs = "Vos propres soins périodiques et boucliers en icônes sur les cadres de raid.",
        tip_raidDebuffs = "Icônes d'affaiblissements sur les cadres de raid, avec une bordure colorée pour ce que vous pouvez dissiper.",
        tip_partyShowPlayer = "Votre personnage est affiché avec les cadres de groupe.",
        tip_partyRoleOrder = "Range les cadres de groupe : tank, soigneur, puis les autres.",
        tip_partyHorizontal = "Les membres du groupe sont côte à côte au lieu d'être l'un sous l'autre.",
        tip_partyInRaid = "Garde les cadres de groupe à l'écran quand vous êtes en raid.",
        tip_raidHorizontal = "Chaque groupe de raid forme une ligne au lieu d'une colonne.",
        tip_raidPower = "Une fine barre de mana ou d'énergie sous la vie de chaque membre du raid.",
        tip_readyWarnMinutes = "Dans le tableau de préparation, les durées de repas et de flacon égales ou inférieures à ce temps sont signalées.",
        opt_readyAutoPopReadyCheck = "Ouvrir l'auto-contrôle lors de l'appel",
        opt_readyAutoPopInstance = "Ouvrir l'auto-contrôle en instance",
        tip_readyAutoPopReadyCheck = "Ouvre automatiquement la liste pré-pull hors combat lors d'un appel de préparation.",
        tip_readyAutoPopInstance = "Vérifie durabilité, sacs, consommables et enchantements à l'entrée d'un donjon ou raid.",
        secStatus = "État", secPresets = "Préréglages (1 clic)",
        kpiFrames = "Actifs %d/%d", kpiLocked = "Verrouillé", kpiUnlocked = "Déverrouillé",
        kpiTestOff = "Test : Non", kpiTestAlone = "Test : Solo", kpiTestParty = "Test : Groupe", kpiTestRaid = "Test : Raid",
        kpiCombatSafe = "Libre", kpiCombatWait = "En combat",
        kpiPending = "En attente", kpiSynced = "Synchro",
        presetSolo = "Solo", presetParty = "Groupe 5", presetRaidHealer = "Soigneur raid", presetTank = "Tank",
        tipPresetSolo = "Solo : échelle 100%, compteur de menace désactivé.",
        tipPresetParty = "Donjon 5 : tri par rôle, menace, portée, groupe 110%.",
        tipPresetRaidHealer = "Soigneur raid : barres de ressource, portée, raid 115%.",
        tipPresetTank = "Tank : couleurs menace tank, compteur menace, échelle 105%.",
        presetApplied = "Préréglage appliqué : %s",
        resetDone = "Positions et tailles réinitialisées.",
        resetDeferred = "Réinitialisation prévue après le combat.",
        tipPrePull = "Ouvre ou ferme la liste de contrôle pré-pull.",
        tip_nameplates = "Les barres d'info ennemies prennent l'apparence BayzUI ; désactivé, celles du jeu restent.",
        tip_plateCastbar = "Une barre d'incantation sous la barre d'info d'un ennemi.",
        tip_plateDebuffs = "Vos propres affaiblissements en icônes au-dessus de la barre d'info d'un ennemi.",
        tip_plateThreat = "La barre d'info d'un ennemi en combat est colorée selon votre menace : jaune, orange, rouge.",
        tip_plateTankMode = "Couleurs pour un tank : bleu tant que vous tenez l'ennemi, orange quand vous le perdez, rouge quand il est sur quelqu'un d'autre.",
        tip_plateFadeOthers = "Tant que vous avez une cible, les autres barres d'info ennemies sont estompées.",
        tip_plateClassification = "Les ennemis élites, rares et boss reçoivent une bordure colorée et une marque près du nom.",
        tip_plateQuest = "Marque les ennemis dont vous avez besoin pour une quête.",
        tip_plateOverlap = "Les barres d'info restent au-dessus de leurs unités au lieu de s'empiler vers le haut (un réglage du jeu).",
        tip_plateScale = "Taille des barres d'info BayzUI.",
        tip_plateFriendlyGuild = "Le nom de guilde sous le nom d'un joueur allié.",
        tip_plateFriendlyIcons = "Une petite icône près d'un nom allié : la classe, une patte pour un familier, le service d'un PNJ.",
        tip_plateFriendlyNPCs = "Les PNJ alliés affichent leur nom et leur titre.",
        tip_plateFriendlyPets = "Les familiers des joueurs alliés affichent leur nom et leur maître.",
        tip_friendlyHideInstance = "Aucune barre d'info alliée dans les donjons et les raids (un réglage du jeu).",
        cmdPrivacy = "/bzuf privacy · activer/désactiver le mode capture",
        privacyCmdNote = "Boss, monstres et PNJ gardent leur nom · /bzuf privacy",
        tip_privacyEnabled = "Remplace ou masque les noms des joueurs et familiers lors des captures.",
        tip_privacyPrimary = "Choisit de garder, renommer ou masquer les noms principaux.",
        tip_privacySecondary = "Choisit de garder, renommer ou masquer guildes et maîtres.",
        tip_privacySelfName = "Pseudonyme personnalisé pour votre personnage ; vide pour un nom automatique.",
        tip_privacySelfSub = "Nom de guilde personnalisé ; vide pour une guilde automatique.",
        tip_privacySelf = "Applique le mode capture à votre cadre et à votre nom flottant.",
        tip_privacyTarget = "Applique le mode aux cadres cible, cible de la cible et focus.",
        tip_privacyParty = "Applique le mode capture aux cadres de groupe.",
        tip_privacyRaid = "Applique le mode capture aux cadres de raid.",
        tip_privacyPet = "Applique le mode capture aux cadres de familiers.",
        tip_privacyPlates = "Applique le mode aux barres d'info et aux CVars de guilde/titre. En donjon et en raid, le jeu interdit de renommer : les barres d'info alliées y sont masquées.",
        tip_privacyMeters = "Applique le mode au compteur de menace et au tableau de préparation.",
        tip_privacyTooltip = "Partage le masquage des noms avec BayzUI-Tooltip.",
        tip_privacyBuffDispel = "Partage le masquage des noms avec BayzUI-BuffDispel.",
        tip_privacyChat = "Masque les noms des auteurs dans les canaux de discussion (désactivé par défaut).",
    },
    esES = {
        opt_partyScale = "Tamaño del grupo",
        opt_raidScale = "Tamaño de banda",
        opt_readyAutoPopReadyCheck = "Abrir lista pre-pull al comprobar listo",
        opt_readyAutoPopInstance = "Abrir lista pre-pull al entrar a estancia",
        tip_partyScale = "Ajusta los marcos de grupo respecto al tamaño global.",
        tip_raidScale = "Ajusta los marcos de banda respecto al tamaño global.",
        tip_readyAutoPopReadyCheck = "Abre la lista de comprobación pre-pull automáticamente fuera de combate al iniciar comprobación de banda.",
        tip_readyAutoPopInstance = "Comprueba durabilidad, bolsas, consumibles y encantamientos al entrar en mazmorra o banda.",
        secStatus = "Estado", secPresets = "Perfiles rápidos (1 clic)",
        kpiFrames = "Activos %d/%d", kpiLocked = "Bloqueado", kpiUnlocked = "Desbloqueado",
        kpiTestOff = "Prueba: No", kpiTestAlone = "Prueba: Solo", kpiTestParty = "Prueba: Grupo", kpiTestRaid = "Prueba: Banda",
        kpiCombatSafe = "Seguro", kpiCombatWait = "En combate",
        kpiPending = "Pendiente", kpiSynced = "Aplicado",
        presetSolo = "Solo", presetParty = "Grupo 5", presetRaidHealer = "Sanador banda", presetTank = "Tanque",
        tipPresetSolo = "Solo: escala 100%, medidor de amenaza desactivado.",
        tipPresetParty = "Mazmorra 5: orden por rol, amenaza, alcance, grupo 110%.",
        tipPresetRaidHealer = "Sanador de banda: barras de poder, alcance, banda 115%.",
        tipPresetTank = "Tanque: colores amenaza tanque, medidor amenaza, escala 105%.",
        presetApplied = "Perfil aplicado: %s",
        resetDone = "Posiciones y escalas restablecidas.",
        resetDeferred = "Se restablecerá tras el combate.",
        tipPrePull = "Abre o cierra la lista de comprobación pre-pull.",
        wordOn = "Sí", wordOff = "No", wordClose = "Cerrar", languageAuto = "Automático",
        tabCast = "Hechizos, poder", tabAuras = "Efectos", tabGroup = "Grupo y banda", tabPlates = "Placas",
        tabPrivacy = "Grabación", tabAbout = "Acerca de",
        secGeneral = "General", secMarks = "Marcas", secCast = "Barras de lanzamiento", secResources = "Recursos",
        secKick = "Aviso de interrupción", secCommands = "Comandos",
        optionsHelp = "Señala un ajuste para leer lo que hace. Un cambio se aplica al momento; lo que no puede cambiar en combate se aplica al terminar el combate.",
        aurasUnavailable = "Este cliente no da a los addons los iconos de beneficios y perjuicios, así que los ajustes de esta pestaña no tienen efecto.",
        readyOpen = "Abrir la tabla de preparación",
        cmdOpen = "/bzuf · abre o cierra esta ventana",
        cmdReady = "/bzuf ready · la tabla de preparación",
        tipEnabled = "%s: activa o desactiva este marco de BayzUI.",
        tipLock = "Desbloqueados, todos los marcos se muestran como vista previa para arrastrarlos; bloquéalos al terminar.",
        testOn = "Modo de prueba (miembros de ejemplo)", testOff = "Salir del modo de prueba",
        tipTest = "Muestra los marcos con miembros de ejemplo de grupo y banda, como en el juego; elige solo, grupo o banda 40 en la barra superior.",
        tipResetPos = "Devuelve cada marco a su lugar y tamaño predeterminados.",
        tipReadiness = "Muestra quién del grupo tiene comida, frasco y encantamientos.",
        tipDonate = "Muestra el enlace de apoyo para copiarlo.",
        tipFriendly_default = "Las placas aliadas conservan el aspecto del juego.",
        tipFriendly_name = "Las unidades aliadas muestran solo su nombre, sin barra de vida.",
        tipFriendly_bar = "Las unidades aliadas muestran su nombre sobre una barra de vida fina.",
        tip_hideBlizzard = "Oculta los marcos del juego que BayzUI sustituye; tras desactivarlo, escribe /reload para recuperarlos.",
        tip_scale = "Tamaño de todos los marcos a la vez; Ctrl + rueda del ratón sobre un marco cambia solo ese.",
        tip_language = "Idioma de los textos de este addon; Automático sigue al juego.",
        tip_classColor = "Las barras de vida de los jugadores toman el color de su clase en lugar del verde.",
        tip_portraits = "Muestra un retrato junto al marco del jugador y al marco del objetivo.",
        tip_threatBorder = "El borde de un marco se vuelve amarillo, naranja o rojo al subir la amenaza.",
        tip_threatMeter = "Muestra un medidor compacto de amenaza sobre el objetivo en combate de grupo.",
        tip_rangeFade = "Los miembros del grupo y de la banda fuera del alcance de tus hechizos se atenúan.",
        tip_targetRange = "Muestra la distancia aproximada en el marco del objetivo.",
        tip_brightGhost = "Desactiva el filtro de pantalla fantasma (ffxDeath).",
        tip_cursorRing = "Muestra un anillo sutil alrededor del cursor.",
        tip_healPrediction = "La sanación entrante y los escudos prolongan la barra de vida.",
        tip_healthFX = "Brillo en las barras de vida, un pulso en combate y un aviso con poca vida.",
        tip_hitFX = "Una estela y un destello en la barra de vida cuando una unidad recibe un golpe o una cura.",
        tip_healthText = "Lo que muestra el texto de salud de los marcos del jugador, del objetivo y del foco.",
        tip_smallText = "Lo que muestra el texto de salud de los marcos del objetivo del objetivo y de la mascota.",
        tip_partyText = "Lo que muestra el texto de salud de los marcos de grupo.",
        tip_raidText = "Lo que muestra el texto de salud de los marcos de banda.",
        tip_classification = "Los objetivos de élite, raros y jefes reciben un borde de color y una marca junto al nombre.",
        tip_roleIcons = "Marcas de tanque, sanador y daño en los marcos de grupo, los marcos de banda y las placas aliadas.",
        tip_playerCastbar = "Tu barra de lanzamiento sobre el marco del jugador; la del juego se oculta mientras está activa.",
        tip_targetCastbar = "Una barra de lanzamiento sobre el marco del objetivo.",
        tip_focusCastbar = "Una barra de lanzamiento sobre el marco del foco.",
        tip_comboPoints = "Muestra los puntos de combo de pícaros y druidas.",
        tip_druidMana = "Un druida en forma de oso o de felino sigue viendo la barra de maná.",
        tip_powerTicks = "Marca en la barra de recurso el próximo tick de energía y la regla de los cinco segundos del maná.",
        tip_kickWarn = "Un lanzamiento que puedes interrumpir recibe un borde que parpadea: rojo si tu interrupción está lista, violeta mientras se recarga.",
        tip_kickTargetOnly = "En las placas, el aviso de interrupción solo aparece para tu objetivo y tu foco.",
        tip_kickSound = "Reproduce un sonido cuando empieza un lanzamiento que puedes interrumpir.",
        tip_playerAuras = "Iconos de beneficios y perjuicios en el marco del jugador.",
        tip_targetAuras = "Iconos de beneficios y perjuicios en el marco del objetivo y en el marco del foco.",
        tip_onlyMyDebuffs = "El objetivo y el foco muestran solo los perjuicios que tú aplicaste.",
        tip_bigMyAuras = "Los efectos que tú aplicaste se muestran más grandes y primero en los marcos de objetivo, foco y grupo.",
        tip_partyBuffs = "Iconos de beneficios en los marcos de grupo.",
        tip_partyDebuffs = "Iconos de perjuicios en los marcos de grupo, con un borde de color para lo que puedes disipar.",
        tip_raidBuffs = "Tus propias sanaciones periódicas y escudos como iconos en los marcos de banda.",
        tip_raidDebuffs = "Iconos de perjuicios en los marcos de banda, con un borde de color para lo que puedes disipar.",
        tip_partyShowPlayer = "Tu propio personaje se muestra con los marcos de grupo.",
        tip_partyRoleOrder = "Ordena los marcos de grupo: tanque, sanador y luego los demás.",
        tip_partyHorizontal = "Los miembros del grupo se colocan uno al lado del otro en lugar de uno bajo otro.",
        tip_partyInRaid = "Mantiene los marcos de grupo en pantalla mientras estás en una banda.",
        tip_raidHorizontal = "Cada grupo de banda es una fila en lugar de una columna.",
        tip_raidPower = "Una barra fina de maná o energía bajo la vida de cada miembro de la banda.",
        tip_readyWarnMinutes = "En la tabla de preparación se resaltan los tiempos de comida y frasco iguales o inferiores a este.",
        tip_nameplates = "Las placas enemigas toman el aspecto de BayzUI; desactivado, quedan las del juego.",
        tip_plateCastbar = "Una barra de lanzamiento bajo la placa de un enemigo.",
        tip_plateDebuffs = "Tus propios perjuicios como iconos sobre la placa de un enemigo.",
        tip_plateThreat = "La placa de un enemigo en combate se colorea según tu amenaza: amarillo, naranja, rojo.",
        tip_plateTankMode = "Colores para un tanque: azul mientras retienes al enemigo, naranja cuando lo pierdes, rojo cuando va a por otro.",
        tip_plateFadeOthers = "Mientras tienes un objetivo, las demás placas enemigas se atenúan.",
        tip_plateClassification = "Los enemigos de élite, raros y jefes reciben un borde de color y una marca junto al nombre.",
        tip_plateQuest = "Marca a los enemigos que necesitas para una misión.",
        tip_plateOverlap = "Las placas se quedan sobre sus unidades en lugar de apilarse hacia arriba (un ajuste del juego).",
        tip_plateScale = "Tamaño de las placas de BayzUI.",
        tip_plateFriendlyGuild = "El nombre de la hermandad bajo el nombre de un jugador aliado.",
        tip_plateFriendlyIcons = "Un icono pequeño junto a un nombre aliado: la clase, una huella para una mascota, el servicio de un PNJ.",
        tip_plateFriendlyNPCs = "Los PNJ aliados muestran su nombre y su título.",
        tip_plateFriendlyPets = "Las mascotas de los jugadores aliados muestran su nombre y su dueño.",
        tip_friendlyHideInstance = "Sin placas aliadas dentro de mazmorras y bandas (un ajuste del juego).",
        cmdPrivacy = "/bzuf privacy · activar o desactivar modo grabación",
        privacyCmdNote = "Jefes, enemigos y PNJ conservan su nombre · /bzuf privacy",
        tip_privacyEnabled = "Sustituye u oculta los nombres de jugadores y mascotas al grabar.",
        tip_privacyPrimary = "Elige si los nombres principales se mantienen, usan alias o se ocultan.",
        tip_privacySecondary = "Elige si la hermandad y el dueño de mascota se mantienen, usan alias o se ocultan.",
        tip_privacySelfName = "Alias personalizado para tu personaje; vacío usa uno automático.",
        tip_privacySelfSub = "Alias personalizado para tu hermandad; vacío usa uno automático.",
        tip_privacySelf = "Aplica el modo grabación a tu marco y nombre flotante propio.",
        tip_privacyTarget = "Aplica el modo a objetivo, objetivo del objetivo y foco.",
        tip_privacyParty = "Aplica el modo grabación a los marcos de grupo.",
        tip_privacyRaid = "Aplica el modo grabación a los marcos de banda.",
        tip_privacyPet = "Aplica el modo grabación a los marcos de mascotas.",
        tip_privacyPlates = "Aplica el modo a las placas de nombre y CVars de hermandad/título. En mazmorras y bandas el juego no permite cambiar nombres, así que las placas aliadas se ocultan.",
        tip_privacyMeters = "Aplica el modo al medidor de amenaza y a la tabla de preparación.",
        tip_privacyTooltip = "Comparte el ocultamiento de nombres con BayzUI-Tooltip.",
        tip_privacyBuffDispel = "Comparte el ocultamiento de nombres con BayzUI-BuffDispel.",
        tip_privacyChat = "Oculta los nombres de remitentes en el chat (desactivado por defecto).",
    },
    ruRU = {
        opt_partyScale = "Размер группы",
        opt_raidScale = "Размер рейда",
        opt_readyAutoPopReadyCheck = "Автопроверка при проверке готовности",
        opt_readyAutoPopInstance = "Автопроверка при входе в подземелье",
        tip_partyScale = "Размер рамок группы относительно общего масштаба.",
        tip_raidScale = "Размер рамок рейда относительно общего масштаба.",
        tip_readyAutoPopReadyCheck = "Автоматически открывает список предпулловой проверки вне боя при начале проверки готовности.",
        tip_readyAutoPopInstance = "Проверяет прочность, сумки, расходники и чары при входе в подземелье или рейд.",
        secStatus = "Состояние", secPresets = "Быстрые профили (1 клик)",
        kpiFrames = "Вкл %d/%d", kpiLocked = "Заблокир.", kpiUnlocked = "Свободно",
        kpiTestOff = "Тест: Выкл", kpiTestAlone = "Тест: Один", kpiTestParty = "Тест: Группа", kpiTestRaid = "Тест: Рейд",
        kpiCombatSafe = "Готово", kpiCombatWait = "В бою",
        kpiPending = "Ожидание", kpiSynced = "Синхр.",
        presetSolo = "Соло", presetParty = "Группа 5", presetRaidHealer = "Лекарь рейда", presetTank = "Танк",
        tipPresetSolo = "Соло: масштаб 100%, угроза выкл.",
        tipPresetParty = "Подземелье 5: порядок ролей, угроза, дальность, группа 110%.",
        tipPresetRaidHealer = "Лекарь рейда: полосы ресурсов, дальность, рейд 115%.",
        tipPresetTank = "Танк: цвета угрозы танка, индикатор угрозы, масштаб 105%.",
        presetApplied = "Профиль применён: %s",
        resetDone = "Позиции и размеры сброшены.",
        resetDeferred = "Сброс выполнится после боя.",
        tipPrePull = "Открыть или закрыть список предпулловой проверки.",
        wordOn = "Вкл", wordOff = "Выкл", wordClose = "Закрыть", languageAuto = "Авто",
        tabCast = "Заклинания", tabAuras = "Эффекты", tabGroup = "Группа и рейд", tabPlates = "Индикаторы",
        tabPrivacy = "Запись", tabAbout = "Об аддоне",
        secGeneral = "Общее", secMarks = "Метки", secCast = "Полосы заклинаний", secResources = "Ресурсы",
        secKick = "Предупреждение о прерывании", secCommands = "Команды",
        optionsHelp = "Наведите курсор на настройку, чтобы прочитать, что она делает. Изменение действует сразу; то, что нельзя менять в бою, применится после боя.",
        aurasUnavailable = "Этот клиент не даёт аддонам значки баффов и дебаффов, поэтому настройки этой вкладки не действуют.",
        readyOpen = "Открыть таблицу готовности",
        cmdOpen = "/bzuf · открывает или закрывает это окно",
        cmdReady = "/bzuf ready · таблица готовности",
        tipEnabled = "%s: включает или выключает эту рамку BayzUI.",
        tipLock = "После разблокировки все рамки показаны как образцы, их можно перетаскивать; затем заблокируйте их снова.",
        testOn = "Тестовый режим (образцы)", testOff = "Выйти из тестового режима",
        tipTest = "Показывает рамки с образцами участников группы и рейда, как в игре; вверху выберите: один, группа или рейд 40.",
        tipResetPos = "Возвращает все рамки на стандартные места и к стандартному размеру.",
        tipReadiness = "Показывает, у кого в группе есть еда, настой и чары.",
        tipDonate = "Показывает ссылку для поддержки, чтобы её скопировать.",
        tipFriendly_default = "Союзные индикаторы сохраняют вид игры.",
        tipFriendly_name = "У союзников показано только имя, без полосы здоровья.",
        tipFriendly_bar = "У союзников показано имя над тонкой полосой здоровья.",
        tip_hideBlizzard = "Скрывает стандартные рамки игры, которые заменяет BayzUI; после выключения введите /reload, чтобы вернуть их.",
        tip_scale = "Размер всех рамок сразу; Ctrl + колесо мыши над рамкой меняет только её.",
        tip_language = "Язык текстов этого аддона; «Авто» следует за игрой.",
        tip_classColor = "Полосы здоровья игроков окрашены в цвет класса вместо зелёного.",
        tip_portraits = "Показывает портрет рядом с рамкой игрока и рамкой цели.",
        tip_threatBorder = "Край рамки становится жёлтым, оранжевым или красным по мере роста угрозы.",
        tip_threatMeter = "Показывает компактный индикатор угрозы по текущей цели в бою.",
        tip_rangeFade = "Участники группы и рейда вне досягаемости ваших заклинаний показаны тусклее.",
        tip_targetRange = "Показывает примерную дистанцию на рамке цели.",
        tip_brightGhost = "Отключает туман экрана призрака (ffxDeath).",
        tip_cursorRing = "Рисует тонкое кольцо вокруг курсора мыши.",
        tip_healPrediction = "Входящее исцеление и щиты продолжают полосу здоровья.",
        tip_healthFX = "Блик на полосах здоровья, пульсация в бою и предупреждение при низком здоровье.",
        tip_hitFX = "След и вспышка на полосе здоровья, когда цель получает урон или исцеление.",
        tip_healthText = "Что показывает текст здоровья на рамках игрока, цели и фокуса.",
        tip_smallText = "Что показывает текст здоровья на рамках цели цели и питомца.",
        tip_partyText = "Что показывает текст здоровья на рамках группы.",
        tip_raidText = "Что показывает текст здоровья на рамках рейда.",
        tip_classification = "Элитные, редкие цели и боссы получают цветной край и метку у имени.",
        tip_roleIcons = "Метки танка, лекаря и урона на рамках группы, рамках рейда и союзных индикаторах.",
        tip_playerCastbar = "Ваша полоса заклинаний над рамкой игрока; полоса заклинаний игры при этом скрыта.",
        tip_targetCastbar = "Полоса заклинаний над рамкой цели.",
        tip_focusCastbar = "Полоса заклинаний над рамкой фокуса.",
        tip_comboPoints = "Показывает приёмы серии разбойников и друидов.",
        tip_druidMana = "Друид в облике медведя или кошки по-прежнему видит полосу маны.",
        tip_powerTicks = "Отмечает на полосе ресурса следующий тик энергии и правило пяти секунд для маны.",
        tip_kickWarn = "Заклинание, которое можно прервать, получает мигающий край: красный, когда ваше прерывание готово, фиолетовый, пока оно восстанавливается.",
        tip_kickTargetOnly = "На индикаторах предупреждение о прерывании показано только для вашей цели и вашего фокуса.",
        tip_kickSound = "Проигрывает звук, когда начинается заклинание, которое можно прервать.",
        tip_playerAuras = "Значки баффов и дебаффов у рамки игрока.",
        tip_targetAuras = "Значки баффов и дебаффов у рамки цели и рамки фокуса.",
        tip_onlyMyDebuffs = "На цели и фокусе показаны только ваши дебаффы.",
        tip_bigMyAuras = "Ваши эффекты показаны крупнее и первыми на рамках цели, фокуса и группы.",
        tip_partyBuffs = "Значки баффов на рамках группы.",
        tip_partyDebuffs = "Значки дебаффов на рамках группы, с цветным краем для того, что вы можете рассеять.",
        tip_raidBuffs = "Ваши периодические исцеления и щиты значками на рамках рейда.",
        tip_raidDebuffs = "Значки дебаффов на рамках рейда, с цветным краем для того, что вы можете рассеять.",
        tip_partyShowPlayer = "Ваш персонаж показан вместе с рамками группы.",
        tip_partyRoleOrder = "Упорядочивает рамки группы: танк, лекарь, затем остальные.",
        tip_partyHorizontal = "Участники группы стоят в ряд, а не друг под другом.",
        tip_partyInRaid = "Оставляет рамки группы на экране, пока вы в рейде.",
        tip_raidHorizontal = "Каждая группа рейда занимает строку, а не столбец.",
        tip_raidPower = "Тонкая полоса маны или энергии под здоровьем каждого участника рейда.",
        tip_readyWarnMinutes = "В таблице готовности отмечается время еды и настоев, равное этому или меньше.",
        tip_nameplates = "Индикаторы врагов получают вид BayzUI; если выключить, остаются индикаторы игры.",
        tip_plateCastbar = "Полоса заклинаний под индикатором врага.",
        tip_plateDebuffs = "Ваши дебаффы значками над индикатором врага.",
        tip_plateThreat = "Индикатор врага в бою окрашен по вашей угрозе: жёлтый, оранжевый, красный.",
        tip_plateTankMode = "Цвета для танка: синий, пока вы держите врага, оранжевый, когда теряете его, красный, когда он на ком-то другом.",
        tip_plateFadeOthers = "Пока у вас есть цель, остальные индикаторы врагов показаны тусклее.",
        tip_plateClassification = "Элитные, редкие враги и боссы получают цветной край и метку у имени.",
        tip_plateQuest = "Отмечает врагов, нужных вам для задания.",
        tip_plateOverlap = "Индикаторы остаются над своими целями, а не выстраиваются вверх (настройка игры).",
        tip_plateScale = "Размер индикаторов BayzUI.",
        tip_plateFriendlyGuild = "Название гильдии под именем союзного игрока.",
        tip_plateFriendlyIcons = "Маленький значок у имени союзника: класс, лапа для питомца, услуга NPC.",
        tip_plateFriendlyNPCs = "Союзные NPC показывают имя и звание.",
        tip_plateFriendlyPets = "Питомцы союзных игроков показывают имя и хозяина.",
        tip_friendlyHideInstance = "В подземельях и рейдах союзные индикаторы не показываются (настройка игры).",
        cmdPrivacy = "/bzuf privacy · включить/выключить режим записи",
        privacyCmdNote = "Имена боссов, мобов и NPC сохраняются · /bzuf privacy",
        tip_privacyEnabled = "Заменяет или скрывает имена игроков и питомцев при записи видео.",
        tip_privacyPrimary = "Выбирает, оставлять, заменять или скрывать основные имена.",
        tip_privacySecondary = "Выбирает, оставлять, заменять или скрывать гильдии и хозяев питомцев.",
        tip_privacySelfName = "Своё имя для вашего персонажа; если пусто, выбирается автоматически.",
        tip_privacySelfSub = "Своё название для вашей гильдии; если пусто, выбирается автоматически.",
        tip_privacySelf = "Применяет режим записи к рамке игрока и вашему имени над головой.",
        tip_privacyTarget = "Применяет режим к цели, цели цели и фокусу.",
        tip_privacyParty = "Применяет режим записи к рамкам группы.",
        tip_privacyRaid = "Применяет режим записи к рамкам рейда.",
        tip_privacyPet = "Применяет режим записи к рамкам питомцев.",
        tip_privacyPlates = "Применяет режим к индикаторам над головой и CVar гильдии/звания. В подземельях и рейдах игра не даёт менять имена, поэтому индикаторы союзников там скрываются.",
        tip_privacyMeters = "Применяет режим к индикатору угрозы и таблице готовности.",
        tip_privacyTooltip = "Синхронизирует скрытие имён с BayzUI-Tooltip.",
        tip_privacyBuffDispel = "Синхронизирует скрытие имён с BayzUI-BuffDispel.",
        tip_privacyChat = "Маскирует имена отправителей в каналах чата (по умолчанию выкл.).",
    },
    zhCN = {
        opt_partyScale = "小队框体大小",
        opt_raidScale = "团队框体大小",
        opt_readyAutoPopReadyCheck = "就位确认时自动打开出击检查",
        opt_readyAutoPopInstance = "进入副本时自动打开出击检查",
        tip_partyScale = "单独调整小队框体，以全局大小为基准。",
        tip_raidScale = "单独调整团队框体，以全局大小为基准。",
        tip_readyAutoPopReadyCheck = "在非战斗状态发起就位确认时自动打开个人出击检查清单。",
        tip_readyAutoPopInstance = "进入地下城或团队副本时自动检查耐久度、背包空位、消耗品和附魔。",
        secStatus = "实时状态", secPresets = "快捷预设（一键）",
        kpiFrames = "启用 %d/%d", kpiLocked = "已锁定", kpiUnlocked = "可移动",
        kpiTestOff = "测试：关", kpiTestAlone = "测试：单人", kpiTestParty = "测试：小队", kpiTestRaid = "测试：团队",
        kpiCombatSafe = "安全", kpiCombatWait = "战斗锁定",
        kpiPending = "待应用", kpiSynced = "已同步",
        presetSolo = "单人", presetParty = "5人小队", presetRaidHealer = "团队治疗", presetTank = "坦克",
        tipPresetSolo = "单人默认：团队中隐藏小队，关闭仇恨列表与距离淡出，100% 缩放。",
        tipPresetParty = "5人地下城：按职责排序、仇恨列表、距离淡出、小队 110%。",
        tipPresetRaidHealer = "团队治疗：显示团队能量条、职责排序、距离淡出、团队 115%。",
        tipPresetTank = "坦克：坦克仇恨配色、仇恨列表、职责排序、全局 105%。",
        presetApplied = "已应用预设：%s",
        resetDone = "已重置所有框体位置和大小。",
        resetDeferred = "战斗结束后将重置框体位置和大小。",
        tipPrePull = "打开或关闭个人出击检查清单。",
        wordOn = "开", wordOff = "关", wordClose = "关闭", languageAuto = "自动",
        tabCast = "施法与资源", tabAuras = "增益与减益", tabGroup = "队伍与团队", tabPlates = "姓名板",
        tabPrivacy = "录制模式", tabAbout = "关于",
        secGeneral = "常规", secMarks = "标记", secCast = "施法条", secResources = "资源", secKick = "打断提示",
        secCommands = "命令",
        optionsHelp = "将鼠标移到设置上可查看说明。更改立即生效；战斗中无法更改的部分会在战斗结束后生效。",
        aurasUnavailable = "此客户端不向插件提供增益和减益图标，因此本页的设置不起作用。",
        readyOpen = "打开准备表",
        cmdOpen = "/bzuf · 打开或关闭此窗口",
        cmdReady = "/bzuf ready · 准备表",
        tipEnabled = "%s：开启或关闭这个 BayzUI 框体。",
        tipLock = "解锁后所有框体以预览显示，可以拖动；完成后请重新锁定。",
        testOn = "测试模式（示例成员）", testOff = "结束测试模式",
        tipTest = "用示例小队和团队成员显示框体，与实际游戏中一样；在顶部的条上选择单人、小队或团队 40 人。",
        tipResetPos = "将所有框体恢复到默认位置和大小。",
        tipReadiness = "显示队伍中谁有食物、合剂和附魔。",
        tipDonate = "显示赞助链接以便复制。",
        tipFriendly_default = "友方姓名板保持游戏默认样式。",
        tipFriendly_name = "友方单位只显示名字，不显示血条。",
        tipFriendly_bar = "友方单位在细血条上方显示名字。",
        tip_hideBlizzard = "隐藏被 BayzUI 取代的游戏默认框体；关闭后输入 /reload 才能恢复。",
        tip_scale = "同时调整所有框体的大小；在框体上按住 Ctrl 滚动鼠标滚轮只调整该框体。",
        tip_language = "本插件文字的语言；自动表示跟随游戏。",
        tip_classColor = "玩家的生命条使用职业颜色而不是绿色。",
        tip_portraits = "在玩家框体和目标框体旁显示头像。",
        tip_threatBorder = "仇恨升高时，框体边框变为黄色、橙色或红色。",
        tip_threatMeter = "在队伍战斗中显示当前目标的紧凑实时仇恨列表。",
        tip_rangeFade = "超出你法术距离的队伍和团队成员会变淡。",
        tip_targetRange = "在目标框体上显示大致距离区间。",
        tip_brightGhost = "关闭死亡时的灵魂模糊滤镜（ffxDeath）。",
        tip_cursorRing = "在鼠标指针周围显示细环。",
        tip_healPrediction = "即将到来的治疗和护盾接在生命条之后显示。",
        tip_healthFX = "生命条的光泽、战斗中的脉动和低生命值警示。",
        tip_hitFX = "单位受击或受到治疗时，生命条上显示拖尾和闪光。",
        tip_healthText = "玩家、目标和焦点框体的生命值文字显示方式。",
        tip_smallText = "目标的目标和宠物框体的生命值文字显示方式。",
        tip_partyText = "队伍框体的生命值文字显示方式。",
        tip_raidText = "团队框体的生命值文字显示方式。",
        tip_classification = "精英、稀有和首领目标带有彩色边框和名字旁的标记。",
        tip_roleIcons = "在队伍框体、团队框体和友方姓名板上显示坦克、治疗和输出标记。",
        tip_playerCastbar = "在玩家框体上方显示你的施法条；开启时隐藏游戏自带的施法条。",
        tip_targetCastbar = "在目标框体上方显示施法条。",
        tip_focusCastbar = "在焦点框体上方显示施法条。",
        tip_comboPoints = "显示盗贼和德鲁伊的连击点。",
        tip_druidMana = "德鲁伊在熊形态或猎豹形态下仍能看到法力条。",
        tip_powerTicks = "在能量条上标出下一次能量跳动和法力的5秒规则。",
        tip_kickWarn = "可以打断的施法会有闪烁的边框：你的打断技能可用时为红色，冷却中为紫色。",
        tip_kickTargetOnly = "姓名板上的打断提示只对你的目标和焦点显示。",
        tip_kickSound = "可以打断的施法开始时播放提示音。",
        tip_playerAuras = "在玩家框体旁显示增益和减益图标。",
        tip_targetAuras = "在目标框体和焦点框体旁显示增益和减益图标。",
        tip_onlyMyDebuffs = "目标和焦点只显示你施加的减益。",
        tip_bigMyAuras = "你施加的效果在目标、焦点和队伍框体上更大并排在最前。",
        tip_partyBuffs = "在队伍框体上显示增益图标。",
        tip_partyDebuffs = "在队伍框体上显示减益图标，你能驱散的会有彩色边框。",
        tip_raidBuffs = "在团队框体上以图标显示你自己的持续治疗和护盾。",
        tip_raidDebuffs = "在团队框体上显示减益图标，你能驱散的会有彩色边框。",
        tip_partyShowPlayer = "队伍框体中也显示你自己的角色。",
        tip_partyRoleOrder = "队伍框体按坦克、治疗、其他的顺序排列。",
        tip_partyHorizontal = "队伍成员横向并排，而不是上下排列。",
        tip_partyInRaid = "在团队中仍然显示队伍框体。",
        tip_raidHorizontal = "每个团队小队排成一行，而不是一列。",
        tip_raidPower = "在每个团队成员的生命条下显示细的法力或能量条。",
        tip_readyWarnMinutes = "在准备表中，食物和合剂的剩余时间不超过此值时会被标出。",
        tip_nameplates = "敌方姓名板使用 BayzUI 样式；关闭则保留游戏自带的姓名板。",
        tip_plateCastbar = "在敌人的姓名板下方显示施法条。",
        tip_plateDebuffs = "在敌人的姓名板上方以图标显示你施加的减益。",
        tip_plateThreat = "战斗中敌人的姓名板按你的仇恨着色：黄色、橙色、红色。",
        tip_plateTankMode = "坦克的配色：你拉住敌人时为蓝色，即将丢失时为橙色，敌人去打别人时为红色。",
        tip_plateFadeOthers = "有目标时，其他敌方姓名板会变淡。",
        tip_plateClassification = "精英、稀有和首领敌人带有彩色边框和名字旁的标记。",
        tip_plateQuest = "标记任务需要的敌人。",
        tip_plateOverlap = "姓名板停留在各自单位上方，而不是向上堆叠（游戏设置）。",
        tip_plateScale = "BayzUI 姓名板的大小。",
        tip_plateFriendlyGuild = "在友方玩家的名字下显示公会名称。",
        tip_plateFriendlyIcons = "在友方名字旁显示小图标：职业、宠物的爪印、NPC 的功能。",
        tip_plateFriendlyNPCs = "友方 NPC 显示名字和头衔。",
        tip_plateFriendlyPets = "友方玩家的宠物显示名字和主人。",
        tip_friendlyHideInstance = "在地下城和团队副本内不显示友方姓名板（游戏设置）。",
        cmdPrivacy = "/bzuf privacy · 开关录制模式",
        privacyCmdNote = "首领、怪物与 NPC 名称保持不变 · 快捷开关：/bzuf privacy",
        tip_privacyEnabled = "录制或直播时将玩家与宠物名称替换为虚构名称或隐藏。",
        tip_privacyPrimary = "选择角色与宠物主名称是保持原样、替换还是隐藏。",
        tip_privacySecondary = "选择公会名与宠物主人行是保持原样、替换还是隐藏。",
        tip_privacySelfName = "为自己角色指定别名，留空时自动分配一致的虚构名称。",
        tip_privacySelfSub = "为自己公会指定别名，留空时自动分配一致的虚构公会名。",
        tip_privacySelf = "对自己的角色框体和头顶名字应用录制模式。",
        tip_privacyTarget = "对目标、目标的目标和焦点框体中的玩家名称应用。",
        tip_privacyParty = "对队伍框体中的队友名称应用录制模式。",
        tip_privacyRaid = "对团队框体中的成员名称应用录制模式。",
        tip_privacyPet = "对宠物、小队宠物与团队宠物框体应用录制模式。",
        tip_privacyPlates = "对头顶姓名板及游戏默认公会·头衔显示应用录制模式。 在地下城与团队副本中游戏不允许改名，因此会隐藏友方姓名板。",
        tip_privacyMeters = "对实时仇恨计量表与团队准备表中的名称应用录制模式。",
        tip_privacyTooltip = "将录制模式名称保护联动至 BayzUI-Tooltip。",
        tip_privacyBuffDispel = "将录制模式名称保护联动至 BayzUI-BuffDispel。",
        tip_privacyChat = "替换聊天频道中的发言者名称（默认关闭）。",
    },
    zhTW = {
        opt_partyScale = "隊伍框架大小",
        opt_raidScale = "團隊框架大小",
        opt_readyAutoPopReadyCheck = "就位確認時自動開啟出擊檢查",
        opt_readyAutoPopInstance = "進入副本時自動開啟出擊檢查",
        tip_partyScale = "單獨調整隊伍框架，以整體大小為基準。",
        tip_raidScale = "單獨調整團隊框架，以整體大小為基準。",
        tip_readyAutoPopReadyCheck = "在非戰鬥狀態發起就位確認時自動開啟個人出擊檢查清單。",
        tip_readyAutoPopInstance = "進入地城或團隊副本時自動檢查耐久度、背包空位、消耗品和附魔。",
        secStatus = "即時狀態", secPresets = "快速預設（一鍵）",
        kpiFrames = "啟用 %d/%d", kpiLocked = "已鎖定", kpiUnlocked = "可移動",
        kpiTestOff = "測試：關", kpiTestAlone = "測試：單人", kpiTestParty = "測試：隊伍", kpiTestRaid = "測試：團隊",
        kpiCombatSafe = "安全", kpiCombatWait = "戰鬥鎖定",
        kpiPending = "待套用", kpiSynced = "已同步",
        presetSolo = "單人", presetParty = "5人隊伍", presetRaidHealer = "團隊治療", presetTank = "坦克",
        tipPresetSolo = "單人預設：團隊中隱藏隊伍，關閉仇恨列表與距離淡出，100% 縮放。",
        tipPresetParty = "5人地城：依職責排序、仇恨列表、距離淡出、隊伍 110%。",
        tipPresetRaidHealer = "團隊治療：顯示團隊能量條、職責排序、距離淡出、團隊 115%。",
        tipPresetTank = "坦克：坦克仇恨配色、仇恨列表、職責排序、整體 105%。",
        presetApplied = "已套用預設：%s",
        resetDone = "已重置所有框架位置和大小。",
        resetDeferred = "戰鬥結束後將重置框架位置和大小。",
        tipPrePull = "開啟或關閉個人出擊檢查清單。",
        wordOn = "開", wordOff = "關", wordClose = "關閉", languageAuto = "自動",
        tabCast = "施法與資源", tabAuras = "增益與減益", tabGroup = "隊伍與團隊", tabPlates = "名條",
        tabPrivacy = "錄製模式", tabAbout = "關於",
        secGeneral = "一般", secMarks = "標記", secCast = "施法條", secResources = "資源", secKick = "打斷提示",
        secCommands = "指令",
        optionsHelp = "將滑鼠移到設定上可查看說明。變更立即生效；戰鬥中無法變更的部分會在戰鬥結束後生效。",
        aurasUnavailable = "此客戶端不向插件提供增益和減益圖示，因此本頁的設定不起作用。",
        readyOpen = "開啟準備表",
        cmdOpen = "/bzuf · 開啟或關閉此視窗",
        cmdReady = "/bzuf ready · 準備表",
        tipEnabled = "%s：開啟或關閉這個 BayzUI 框架。",
        tipLock = "解鎖後所有框架以預覽顯示，可以拖曳；完成後請重新鎖定。",
        testOn = "測試模式（範例成員）", testOff = "結束測試模式",
        tipTest = "以範例隊伍和團隊成員顯示框架，與實際遊戲中相同；在上方的列選擇單人、隊伍或團隊 40 人。",
        tipResetPos = "將所有框架恢復到預設位置和大小。",
        tipReadiness = "顯示隊伍中誰有食物、精煉藥劑和附魔。",
        tipDonate = "顯示贊助連結以便複製。",
        tipFriendly_default = "友方名條保持遊戲預設樣式。",
        tipFriendly_name = "友方單位只顯示名字，不顯示血條。",
        tipFriendly_bar = "友方單位在細血條上方顯示名字。",
        tip_hideBlizzard = "隱藏被 BayzUI 取代的遊戲預設框架；關閉後輸入 /reload 才能恢復。",
        tip_scale = "同時調整所有框架的大小；在框架上按住 Ctrl 捲動滑鼠滾輪只調整該框架。",
        tip_language = "本插件文字的語言；自動表示跟隨遊戲。",
        tip_classColor = "玩家的生命條使用職業顏色而不是綠色。",
        tip_portraits = "在玩家框架和目標框架旁顯示頭像。",
        tip_threatBorder = "仇恨升高時，框架邊框變為黃色、橙色或紅色。",
        tip_threatMeter = "在隊伍戰鬥中顯示目前目標的精簡即時仇恨列表。",
        tip_rangeFade = "超出你法術距離的隊伍和團隊成員會變淡。",
        tip_targetRange = "在目標框架上顯示大致距離區間。",
        tip_brightGhost = "關閉死亡時的靈魂模糊濾鏡（ffxDeath）。",
        tip_cursorRing = "在滑鼠游標周圍顯示細環。",
        tip_healPrediction = "即將到來的治療和護盾接在生命條之後顯示。",
        tip_healthFX = "生命條的光澤、戰鬥中的脈動和低生命值警示。",
        tip_hitFX = "單位受擊或受到治療時，生命條上顯示拖尾和閃光。",
        tip_healthText = "玩家、目標和專注目標框架的生命值文字顯示方式。",
        tip_smallText = "目標的目標和寵物框架的生命值文字顯示方式。",
        tip_partyText = "隊伍框架的生命值文字顯示方式。",
        tip_raidText = "團隊框架的生命值文字顯示方式。",
        tip_classification = "精英、稀有和首領目標帶有彩色邊框和名字旁的標記。",
        tip_roleIcons = "在隊伍框架、團隊框架和友方名條上顯示坦克、治療和輸出標記。",
        tip_playerCastbar = "在玩家框架上方顯示你的施法條；開啟時隱藏遊戲內建的施法條。",
        tip_targetCastbar = "在目標框架上方顯示施法條。",
        tip_focusCastbar = "在專注目標框架上方顯示施法條。",
        tip_comboPoints = "顯示盜賊和德魯伊的連擊點。",
        tip_druidMana = "德魯伊在熊形態或獵豹形態下仍能看到法力條。",
        tip_powerTicks = "在能量條上標出下一次能量跳動和法力的5秒規則。",
        tip_kickWarn = "可以打斷的施法會有閃爍的邊框：你的打斷技能可用時為紅色，冷卻中為紫色。",
        tip_kickTargetOnly = "名條上的打斷提示只對你的目標和專注目標顯示。",
        tip_kickSound = "可以打斷的施法開始時播放提示音。",
        tip_playerAuras = "在玩家框架旁顯示增益和減益圖示。",
        tip_targetAuras = "在目標框架和專注目標框架旁顯示增益和減益圖示。",
        tip_onlyMyDebuffs = "目標和專注目標只顯示你施加的減益。",
        tip_bigMyAuras = "你施加的效果在目標、專注目標和隊伍框架上更大並排在最前。",
        tip_partyBuffs = "在隊伍框架上顯示增益圖示。",
        tip_partyDebuffs = "在隊伍框架上顯示減益圖示，你能驅散的會有彩色邊框。",
        tip_raidBuffs = "在團隊框架上以圖示顯示你自己的持續治療和護盾。",
        tip_raidDebuffs = "在團隊框架上顯示減益圖示，你能驅散的會有彩色邊框。",
        tip_partyShowPlayer = "隊伍框架中也顯示你自己的角色。",
        tip_partyRoleOrder = "隊伍框架依坦克、治療、其他的順序排列。",
        tip_partyHorizontal = "隊伍成員橫向並排，而不是上下排列。",
        tip_partyInRaid = "在團隊中仍然顯示隊伍框架。",
        tip_raidHorizontal = "每個團隊小隊排成橫列，而不是直行。",
        tip_raidPower = "在每個團隊成員的生命條下顯示細的法力或能量條。",
        tip_readyWarnMinutes = "在準備表中，食物和精煉藥劑的剩餘時間不超過此值時會被標出。",
        tip_nameplates = "敵方名條使用 BayzUI 樣式；關閉則保留遊戲內建的名條。",
        tip_plateCastbar = "在敵人的名條下方顯示施法條。",
        tip_plateDebuffs = "在敵人的名條上方以圖示顯示你施加的減益。",
        tip_plateThreat = "戰鬥中敵人的名條依你的仇恨著色：黃色、橙色、紅色。",
        tip_plateTankMode = "坦克的配色：你拉住敵人時為藍色，即將丟失時為橙色，敵人去打別人時為紅色。",
        tip_plateFadeOthers = "有目標時，其他敵方名條會變淡。",
        tip_plateClassification = "精英、稀有和首領敵人帶有彩色邊框和名字旁的標記。",
        tip_plateQuest = "標記任務需要的敵人。",
        tip_plateOverlap = "名條停留在各自單位上方，而不是向上堆疊（遊戲設定）。",
        tip_plateScale = "BayzUI 名條的大小。",
        tip_plateFriendlyGuild = "在友方玩家的名字下顯示公會名稱。",
        tip_plateFriendlyIcons = "在友方名字旁顯示小圖示：職業、寵物的爪印、NPC 的功能。",
        tip_plateFriendlyNPCs = "友方 NPC 顯示名字和頭銜。",
        tip_plateFriendlyPets = "友方玩家的寵物顯示名字和主人。",
        tip_friendlyHideInstance = "在地城和團隊副本內不顯示友方名條（遊戲設定）。",
        cmdPrivacy = "/bzuf privacy · 開關錄製模式",
        privacyCmdNote = "首領、怪物與 NPC 名稱保持不變 · 快速開關：/bzuf privacy",
        tip_privacyEnabled = "錄製或直播時將玩家與寵物名稱替換為虛構名稱或隱藏。",
        tip_privacyPrimary = "選擇角色與寵物主名稱是保持原樣、替換還是隱藏。",
        tip_privacySecondary = "選擇公會名與寵物主人行是保持原樣、替換還是隱藏。",
        tip_privacySelfName = "為自己角色指定別名，留空時自動分配一致的虛構名稱。",
        tip_privacySelfSub = "為自己公會指定別名，留空時自動分配一致的虛構公會名。",
        tip_privacySelf = "對自己的角色框架和頭頂名字套用錄製模式。",
        tip_privacyTarget = "對目標、目標的目標和專注目標框架中的玩家名稱套用。",
        tip_privacyParty = "對隊伍框架中的隊友名稱套用錄製模式。",
        tip_privacyRaid = "對團隊框架中的成員名稱套用錄製模式。",
        tip_privacyPet = "對寵物、小隊寵物與團隊寵物框架套用錄製模式。",
        tip_privacyPlates = "對頭頂名條及遊戲預設公會·頭銜顯示套用錄製模式。 在地城與團隊副本中遊戲不允許改名，因此會隱藏友方名條。",
        tip_privacyMeters = "對即時仇恨計量表與團隊準備表中的名稱套用錄製模式。",
        tip_privacyTooltip = "將錄製模式名稱保護聯動至 BayzUI-Tooltip。",
        tip_privacyBuffDispel = "將錄製模式名稱保護聯動至 BayzUI-BuffDispel。",
        tip_privacyChat = "替換聊天頻道中的發言者名稱（預設關閉）。",
    },
})

local function metadata(field)
    local api = rawget(_G, "C_AddOns")
    local read = type(api) == "table" and api.GetAddOnMetadata or nil
    if type(read) ~= "function" then read = rawget(_G, "GetAddOnMetadata") end
    if type(read) ~= "function" then return nil end
    local ok, value = pcall(read, ADDON, field)
    if ok and type(value) == "string" and value ~= "" then return value end
    return nil
end

local function donateURL()
    local url = metadata("X-Donate")
    if url and url:find("^https://[%w%-%._~/%?#%[%]@!%$&'%(%)%*%+,;=%%]+$") then return url end
    return nil
end

local function versionLine()
    local version = metadata("Version")
    if not version or version:sub(1, 1) == "@" then return Core.TITLE end
    return Core.TITLE .. " v" .. version
end

local function other(module, name)
    local owner = ns[module]
    local fn = type(owner) == "table" and owner[name] or nil
    return type(fn) == "function" and fn or nil
end

local function on(key) return Core.Option(key) == true end

local function needsPlayer() return Core.Enabled("player") end
local function needsTarget() return Core.Enabled("target") end
local function needsFocus() return Core.Enabled("focus") end
local function needsParty() return Core.Enabled("party") end
local function needsRaid() return Core.Enabled("raid") end
local function needsTargetOrFocus() return Core.Enabled("target") or Core.Enabled("focus") end
local function needsTargetAuras() return needsTargetOrFocus() and on("targetAuras") end
local function needsMyAuras() return needsTargetAuras() or (needsParty() and on("partyBuffs")) end
local function needsHealthFX() return on("healthFX") end
local function needsKick() return on("kickWarn") end
local function needsPlates() return on("nameplates") end
local function needsPlateThreat() return on("nameplates") and on("plateThreat") end
local function needsPlateKick() return on("kickWarn") and on("nameplates") and on("plateCastbar") end
local function needsFriendly() return Core.Option("friendlyPlates") ~= "default" end
local function needsAnyPlate() return on("nameplates") or needsFriendly() end
local function needsPrivacy() return on("privacyEnabled") end
local function needsPrivacyPrimaryEdit() return on("privacyEnabled") and Core.Option("privacyPrimary") == "alias" end
local function needsPrivacySecondaryEdit()
    return on("privacyEnabled") and Core.Option("privacySecondary") == "alias"
end

local window
local writing = false
local languageDrew = false
local complained = false

local function write(fn, a, b)
    writing = true
    Core.Call(fn, a, b)
    writing = false
    languageDrew = false
end

local function set(key, value) write(Core.SetOption, key, value) end
local function setEnabled(frameKey, value) write(Core.SetEnabled, frameKey, value) end
local function setLanguage(value) write(Text.SetLanguage, value) end

local function T(key, ...) return { key, key, ... } end

local function percent(value) return format("%d%%", floor(value * 100 + 0.5)) end

local function toggle(key, needs)
    return { kind = "toggle", key = key, text = T("opt_" .. key), tip = T("tip_" .. key), enabled = needs,
        get = function() return Core.Option(key) end,
        set = function(value) set(key, value) end }
end

local function choice(key, label, options, needs)
    return { kind = "choice", key = key, text = T(label), tip = T("tip_" .. key), options = options, enabled = needs,
        get = function() return Core.Option(key) end,
        set = function(value) set(key, value) end }
end

local function size(key, label, needs)
    local limits = Core.LIMITS[key]
    return { kind = "number", key = key, text = T(label), tip = T("tip_" .. key), enabled = needs,
        min = limits[1], max = limits[2], step = STEP, bigStep = BIG_STEP, format = percent,
        get = function() return Core.Option(key) end,
        set = function(value) set(key, value) end }
end

local function groupSize(key, root, label, tip, needs)
    local limits = Core.LIMITS.frameScale
    return { kind = "number", key = key, text = T(label), tip = T(tip),
        enabled = function() return needs() and other("Skeleton", "SetOwnScale") ~= nil end,
        min = limits[1], max = limits[2], step = STEP, bigStep = BIG_STEP, format = percent,
        get = function()
            local get = other("Skeleton", "OwnScale")
            return get and get(root) or 1
        end,
        set = function(value)
            local apply = other("Skeleton", "SetOwnScale")
            if apply then write(apply, root, value) end
            local follow = other("Arrange", "ScaleChanged")
            if follow then follow(root) end
        end }
end

local function note(key, text, lines)
    return { kind = "note", key = key, text = text, lines = lines }
end

local function edit(key, label, placeholder, needs)
    return { kind = "edit", key = key, text = T(label), tip = T("tip_" .. key),
        placeholder = T(placeholder), maxLetters = 24, width = 148, enabled = needs,
        get = function() return Core.Option(key) end,
        set = function(value) set(key, value) end }
end

local function liveStatusText()
    local active, total = 0, #Core.FRAME_KEYS
    for i = 1, total do
        if Core.Enabled(Core.FRAME_KEYS[i]) then active = active + 1 end
    end
    local locked = Core.Option("locked") ~= false
    local lockBadge = locked and ("|cff56C896" .. Text.Get("kpiLocked") .. "|r")
        or ("|cffF8A51C" .. Text.Get("kpiUnlocked") .. "|r")
    local testingFn = other("Arrange", "Testing")
    local choiceFn = other("Arrange", "Choice")
    local testKey = "kpiTestOff"
    if testingFn and testingFn() == true then
        local ch = choiceFn and choiceFn() or "party"
        testKey = ch == "raid" and "kpiTestRaid" or (ch == "alone" and "kpiTestAlone" or "kpiTestParty")
    end
    local testColor = testKey == "kpiTestOff" and "|cff8A9BA8" or "|cff75D6F5"
    local combat = Core.InCombat()
    local combatBadge = combat and ("|cffE0635C" .. Text.Get("kpiCombatWait") .. "|r")
        or ("|cff56C896" .. Text.Get("kpiCombatSafe") .. "|r")
    local pendingFn = other("Skeleton", "Pending")
    local pending = pendingFn and pendingFn() == true
    local syncBadge = pending and ("|cffF8A51C" .. Text.Get("kpiPending") .. "|r")
        or ("|cff56C896" .. Text.Get("kpiSynced") .. "|r")
    return "|cffF2B45A" .. Text.Get("kpiFrames", active, total) .. "|r  ·  " .. lockBadge
        .. "  ·  " .. testColor .. Text.Get(testKey) .. "|r\n"
        .. combatBadge .. "  ·  " .. syncBadge
end

local PRESETS = {
    solo = {
        label = "presetSolo",
        opts = { partyInRaid = false, partyRoleOrder = false, raidPower = false, plateTankMode = false, threatMeter = false, rangeFade = false, scale = 1 },
        partyScale = 1, raidScale = 1,
    },
    party = {
        label = "presetParty",
        opts = { partyInRaid = false, partyRoleOrder = true, raidPower = false, plateTankMode = false, threatMeter = true, rangeFade = true, scale = 1 },
        partyScale = 1.1, raidScale = 1,
    },
    raidHealer = {
        label = "presetRaidHealer",
        opts = { partyInRaid = false, partyRoleOrder = true, raidPower = true, plateTankMode = false, threatMeter = false, rangeFade = true, scale = 1 },
        partyScale = 1, raidScale = 1.15,
    },
    tank = {
        label = "presetTank",
        opts = { partyInRaid = false, partyRoleOrder = true, raidPower = false, plateTankMode = true, threatMeter = true, rangeFade = false, scale = 1.05 },
        partyScale = 1, raidScale = 0.95,
    },
}

local function applyPreset(presetKey, w)
    local p = PRESETS[presetKey]
    if not p then return end
    writing = true
    for k, v in pairs(p.opts) do
        Core.Call(Core.SetOption, k, v)
    end
    local setOwn = other("Skeleton", "SetOwnScale")
    if setOwn then
        Core.Call(setOwn, "party", p.partyScale)
        Core.Call(setOwn, "raid", p.raidScale)
    end
    local apply = other("Skeleton", "Apply")
    if apply then Core.Call(apply) end
    local follow = other("Arrange", "ScaleChanged")
    if follow then
        follow("party")
        follow("raid")
    end
    writing = false
    if w and w.Notice then
        local msg = Text.Get("presetApplied", Text.Get(p.label))
        if Core.InCombat() then msg = msg .. " · " .. Text.Get("combatLater") end
        w:Notice(msg)
    end
end

local function describe()
    local frames = {}
    for i = 1, #Core.FRAME_KEYS do
        local key = Core.FRAME_KEYS[i]
        frames[i] = { value = key, text = T(key), tip = function() return Text.Get("tipEnabled", Text.Get(key)) end }
    end
    local textModes = {}
    for i = 1, #Core.TEXT_MODES do
        textModes[i] = { value = Core.TEXT_MODES[i], text = T("text_" .. Core.TEXT_MODES[i]) }
    end
    local friendlyModes = {}
    for i = 1, #Core.FRIENDLY_MODES do
        local mode = Core.FRIENDLY_MODES[i]
        friendlyModes[i] = { value = mode, text = T("friendly_" .. mode), tip = T("tipFriendly_" .. mode) }
    end
    local privacyModes = {}
    for i = 1, #Core.PRIVACY_MODES do
        local mode = Core.PRIVACY_MODES[i]
        privacyModes[i] = { value = mode, text = T("privacyMode_" .. mode) }
    end
    local languages = {}
    for i = 1, #Text.LANGUAGES do
        local value, name = Text.LANGUAGES[i][1], Text.LANGUAGES[i][2]
        languages[i] = { value = value, text = value == "auto" and T("languageAuto") or name }
    end
    local minutes = {}
    for value = Core.LIMITS.readyWarnMinutes[1], Core.LIMITS.readyWarnMinutes[2] do
        minutes[#minutes + 1] = { value = value, text = value == 0 and T("readyWarnOff") or T("readyMinutes", value) }
    end

    return {
        name = WINDOW, title = Core.TITLE, subtitle = T("settingsSub"), icon = Core.MEDIA .. "Icon",
        accent = ACCENT, media = nil,
        text = function(key) return Text.Get(key) end,
        words = { on = T("wordOn"), off = T("wordOff"), close = T("wordClose") },
        help = T("optionsHelp"),
        place = function() return Core.db and Core.db.cfgPoint or nil end,
        onMove = function(point, relPoint, x, y)
            if Core.db then Core.db.cfgPoint = { point, relPoint, x, y } end
        end,
        tabs = {
            { key = "frames", text = T("secFrames"), help = T("hint"), sections = {
                { text = T("secStatus"), column = 1, rows = {
                    note("liveStatus", liveStatusText, 2),
                } },
                { text = T("secFrames"), column = 1, rows = {
                    { kind = "multi", key = "enabled", columns = 2, options = frames,
                        get = function(frameKey) return Core.Enabled(frameKey) end,
                        set = setEnabled },
                    toggle("hideBlizzard"),
                } },
                { text = T("secGeneral"), column = 1, rows = {
                    { kind = "choice", key = "language", text = T("language"), tip = T("tip_language"),
                        options = languages,
                        get = function() return Core.Option("language") end,
                        set = setLanguage },
                } },
                { text = T("secLayout"), column = 2, rows = {
                    { kind = "action", key = "test", tone = "green", tip = T("tipTest"),
                        text = function()
                            local testing = other("Arrange", "Testing")
                            return Text.Get(testing and testing() == true and "testOff" or "testOn")
                        end,
                        enabled = function() return other("Arrange", "Test") ~= nil end,
                        run = function()
                            local test, testing = other("Arrange", "Test"), other("Arrange", "Testing")
                            if test then write(test, not (testing and testing() == true)) end
                        end },
                    { kind = "action", key = "unlock", tone = "steel", tip = T("tipLock"),
                        hidden = function() return Core.Option("locked") == false end,
                        text = T("unlock"),
                        run = function() set("locked", false) end },
                    { kind = "action", key = "lock", tone = "gold", tip = T("tipLock"),
                        hidden = function() return Core.Option("locked") ~= false end,
                        text = T("lock"),
                        run = function() set("locked", true) end },
                    { kind = "action", key = "prePull", text = T("prePullBtn"), tip = T("tipPrePull"),
                        enabled = function() return other("ReadinessWindow", "TogglePrePull") ~= nil end,
                        run = function()
                            local fn = other("ReadinessWindow", "TogglePrePull")
                            if fn then Core.Call(fn) end
                        end },
                    size("scale", "scale"),
                    { kind = "action", key = "resetPos", tone = "steel", text = T("resetPos"), tip = T("tipResetPos"),
                        enabled = function() return other("Skeleton", "ResetSpots") ~= nil end,
                        run = function(w)
                            local reset = other("Skeleton", "ResetSpots")
                            if reset then
                                Core.Call(reset)
                                if w and w.Notice then
                                    w:Notice(Text.Get(Core.InCombat() and "resetDeferred" or "resetDone"))
                                end
                            end
                        end },
                } },
                { text = T("secPresets"), column = 2, rows = {
                    { kind = "action", key = "presetSolo", text = T("presetSolo"), tip = T("tipPresetSolo"),
                        run = function(w) applyPreset("solo", w) end },
                    { kind = "action", key = "presetParty", text = T("presetParty"), tip = T("tipPresetParty"),
                        run = function(w) applyPreset("party", w) end },
                    { kind = "action", key = "presetRaidHealer", text = T("presetRaidHealer"), tip = T("tipPresetRaidHealer"),
                        run = function(w) applyPreset("raidHealer", w) end },
                    { kind = "action", key = "presetTank", text = T("presetTank"), tip = T("tipPresetTank"),
                        run = function(w) applyPreset("tank", w) end },
                } },
            } },
            { key = "display", text = T("secDisplay"), sections = {
                { text = T("secDisplay"), column = 1, rows = {
                    toggle("classColor"), toggle("portraits"), toggle("threatBorder"), toggle("threatMeter"), toggle("rangeFade"),
                    toggle("targetRange"), toggle("healPrediction"), toggle("healthFX"), toggle("hitFX", needsHealthFX),
                    toggle("brightGhost"), toggle("cursorRing"),
                } },
                { text = T("secText"), column = 2, rows = {
                    choice("healthText", "textBig", textModes), choice("smallText", "textSmall", textModes),
                    choice("partyText", "textParty", textModes, needsParty),
                    choice("raidText", "textRaid", textModes, needsRaid),
                } },
                { text = T("secMarks"), column = 2, rows = {
                    toggle("classification"), toggle("roleIcons"),
                } },
            } },
            { key = "cast", text = T("tabCast"), sections = {
                { text = T("secCast"), column = 1, rows = {
                    toggle("playerCastbar", needsPlayer), toggle("targetCastbar", needsTarget),
                    toggle("focusCastbar", needsFocus),
                } },
                { text = T("secResources"), column = 1, rows = {
                    toggle("comboPoints"), toggle("druidMana"), toggle("powerTicks"),
                } },
                { text = T("secKick"), column = 2, rows = {
                    toggle("kickWarn"), toggle("kickTargetOnly", needsPlateKick), toggle("kickSound", needsKick),
                } },
            } },
            { key = "auras", text = T("tabAuras"),
                help = function()
                    local available = other("Auras", "Available")
                    if available then
                        local ok, answer = Core.Call(available)
                        if ok and answer == false then return Text.Get("aurasUnavailable") end
                    end
                    return Text.Get("optionsHelp")
                end,
                sections = {
                    { text = T("textBig"), column = 1, rows = {
                        toggle("playerAuras", needsPlayer), toggle("targetAuras", needsTargetOrFocus),
                        toggle("onlyMyDebuffs", needsTargetAuras), toggle("bigMyAuras", needsMyAuras),
                    } },
                    { text = T("tabGroup"), column = 2, rows = {
                        toggle("partyBuffs", needsParty), toggle("partyDebuffs", needsParty),
                        toggle("raidBuffs", needsRaid), toggle("raidDebuffs", needsRaid),
                    } },
                } },
            { key = "group", text = T("tabGroup"), sections = {
                { text = T("party"), column = 1, rows = {
                    groupSize("partyScale", "party", "opt_partyScale", "tip_partyScale", needsParty),
                    toggle("partyShowPlayer", needsParty), toggle("partyRoleOrder", needsParty),
                    toggle("partyHorizontal", needsParty), toggle("partyInRaid", needsParty),
                } },
                { text = T("raid"), column = 2, rows = {
                    groupSize("raidScale", "raid", "opt_raidScale", "tip_raidScale", needsRaid),
                    toggle("raidHorizontal", needsRaid), toggle("raidPower", needsRaid),
                } },
                { text = T("readyTitle"), column = 2, rows = {
                    choice("readyWarnMinutes", "readyWarnSetting", minutes),
                    toggle("readyAutoPopReadyCheck"),
                    toggle("readyAutoPopInstance"),
                    { kind = "action", key = "readiness", text = T("readyOpen"), tip = T("tipReadiness"),
                        enabled = function() return other("ReadinessWindow", "Toggle") ~= nil end,
                        run = function()
                            local show = other("ReadinessWindow", "Toggle")
                            if show then Core.Call(show) end
                        end },
                } },
            } },
            { key = "plates", text = T("tabPlates"), sections = {
                { text = T("secPlates"), column = 1, rows = {
                    toggle("nameplates"), toggle("plateCastbar", needsPlates), toggle("plateDebuffs", needsPlates),
                    toggle("plateThreat", needsPlates), toggle("plateTankMode", needsPlateThreat),
                    toggle("plateFadeOthers", needsPlates), toggle("plateClassification", needsPlates),
                    toggle("plateQuest"), toggle("plateOverlap"), size("plateScale", "plateScale", needsAnyPlate),
                } },
                { text = T("friendlyPlates"), column = 2, rows = {
                    { kind = "multi", key = "friendlyPlates", columns = 1, options = friendlyModes,
                        get = function(mode) return Core.Option("friendlyPlates") == mode end,
                        set = function(mode, chosen)
                            if chosen then set("friendlyPlates", mode) end
                        end },
                    toggle("plateFriendlyGuild", needsFriendly), toggle("plateFriendlyIcons", needsFriendly),
                    toggle("plateFriendlyNPCs", needsFriendly), toggle("plateFriendlyPets", needsFriendly),
                    toggle("friendlyHideInstance", needsFriendly),
                } },
            } },
            { key = "privacy", text = T("tabPrivacy"), sections = {
                { text = T("secPrivacy"), column = 1, rows = {
                    toggle("privacyEnabled"),
                    choice("privacyPrimary", "opt_privacyPrimary", privacyModes, needsPrivacy),
                    edit("privacySelfName", "opt_privacySelfName", "ph_privacySelfName", needsPrivacyPrimaryEdit),
                    choice("privacySecondary", "opt_privacySecondary", privacyModes, needsPrivacy),
                    edit("privacySelfSub", "opt_privacySelfSub", "ph_privacySelfSub", needsPrivacySecondaryEdit),
                    note("privacyCmd", T("privacyCmdNote"), 2),
                } },
                { text = T("secPrivacyTargets"), column = 2, rows = {
                    toggle("privacySelf", needsPrivacy),
                    toggle("privacyTarget", needsPrivacy),
                    toggle("privacyParty", needsPrivacy),
                    toggle("privacyRaid", needsPrivacy),
                    toggle("privacyPet", needsPrivacy),
                    toggle("privacyPlates", needsPrivacy),
                    toggle("privacyMeters", needsPrivacy),
                    toggle("privacyTooltip", needsPrivacy),
                    toggle("privacyBuffDispel", needsPrivacy),
                    toggle("privacyChat", needsPrivacy),
                } },
            } },
            { key = "about", text = T("tabAbout"), sections = {
                { text = T("tabAbout"), column = 1, rows = {
                    note("version", versionLine, 1),
                    note("about", T("panelDesc"), 3),
                    { kind = "action", key = "donate", tone = "gold", text = T("donate"), tip = T("tipDonate"),
                        hidden = function() return donateURL() == nil end,
                        run = function() Options.Donate() end },
                } },
                { text = T("secCommands"), column = 2, rows = {
                    note("cmdOpen", T("cmdOpen"), 1),
                    note("cmdMove", T("panelHint"), 1),
                    note("cmdReady", T("cmdReady"), 1),
                    note("cmdPrivacy", T("cmdPrivacy"), 1),
                    note("cmdLang", LANGUAGE_LINE, 1),
                } },
            } },
        },
    }
end

local function changedElsewhere(key)
    local drawn = languageDrew
    languageDrew = false
    if key == "language" and drawn then return end
    if window and not writing then window:Refresh() end
end

local function settingsWindow()
    if window then return window end
    if not Core.db then return nil end
    local lib = ns.BzSettings or rawget(_G, "BayzUISettings")
    if type(lib) ~= "table" or type(lib.New) ~= "function" then
        if not complained then
            complained = true
            Core.Error("BayzUI - Unit Frames: the settings library (Libs/BayzUISettings) is not loaded")
        end
        return nil
    end
    window = lib.New(describe())
    if not window then return nil end
    local keys = {}
    for key in pairs(Core.DEFAULTS) do keys[#keys + 1] = key end
    Core.OnOption(keys, changedElsewhere)
    return window
end

local modeHeard = false
local function hearMode()
    if modeHeard then return end
    local onMode = other("Arrange", "OnMode")
    if not onMode then return end
    modeHeard = true
    Core.Call(onMode, function() changedElsewhere("locked") end)
end

function Options.Open(tab)
    local win = settingsWindow()
    if not win then return nil end
    hearMode()
    return win:Open(tab)
end

function Options.Close()
    if window then window:Close() end
end

function Options.IsOpen()
    return window ~= nil and window:IsOpen()
end

function Options.Toggle()
    if Options.IsOpen() then
        window:Close()
        return false
    end
    return Options.Open() ~= nil
end

function Options.Refresh()
    return window ~= nil and window:Refresh()
end

local popup
local address

local function popupHide() popup:Hide() end

local function popupKeep(edit, typed)
    if not typed then return end
    edit:SetText(address or "")
    edit:HighlightText()
end

local function popupBuild()
    local W = ns.Widgets
    popup = CreateFrame("Frame", POPUP, UIParent)
    popup:Hide()
    popup:SetSize(390, 116)
    popup:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    popup:SetClampedToScreen(true)
    popup:EnableMouse(true)
    W.Surface(popup)
    local bzLook = ns.BzLook or rawget(_G, "BayzUILook")
    if type(bzLook) == "table" and type(bzLook.WindowRim) == "function" then
        bzLook.WindowRim(popup, ACCENT)
    end
    local accentStrip = popup:CreateTexture(nil, "ARTWORK")
    accentStrip:SetPoint("TOPLEFT", popup, "TOPLEFT", 1, -1)
    accentStrip:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -1, -1)
    accentStrip:SetHeight(2)
    accentStrip:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
    popup.label = W.Label(popup, nil, "accent")
    popup.label:SetPoint("TOP", popup, "TOP", 0, -14)
    local edit = W.Edit(popup, 346, 27)
    edit:SetPoint("TOP", popup, "TOP", 0, -43)
    edit:HookScript("OnEditFocusGained", edit.HighlightText)
    edit:SetScript("OnEscapePressed", popupHide)
    edit:SetScript("OnEnterPressed", popupHide)
    edit:SetScript("OnTextChanged", popupKeep)
    popup.edit = edit
    popup.close = W.Close(popup, popupHide)
    popup.close:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -6, -6)
    popup:SetScript("OnHide", function() edit:ClearFocus() end)
    local special = rawget(_G, "UISpecialFrames")
    if type(special) == "table" then special[#special + 1] = POPUP end
    return popup
end

function Options.Donate()
    local url = donateURL()
    if not url then return false end
    local lib = ns.BzSettings or rawget(_G, "BayzUISettings")
    if type(lib) == "table" and type(lib.OpenDonate) == "function" then
        return lib.OpenDonate({
            url = url,
            icon = ns.Widgets and ns.Widgets.ICON or ("Interface\\AddOns\\" .. ADDON .. "\\Media\\Icon"),
            toggle = true,
        })
    end
    if popup and popup:IsShown() then
        popup:Hide()
        return false
    end
    local frame = popup or popupBuild()
    address = url
    frame.label:SetText(Text.Get("copy"))
    frame.edit:SetText(url)
    ns.Widgets.Raise(frame)
    frame:Show()
    frame.edit:SetFocus()
    frame.edit:HighlightText()
    return true
end

local canvasHandle

local function canvasTexts()
    if canvasHandle and canvasHandle.Refresh then canvasHandle.Refresh() end
end

local function entry()
    if canvasHandle then return end
    local lib = ns.BzSettings or rawget(_G, "BayzUISettings")
    if type(lib) == "table" and type(lib.RegisterCanvas) == "function" then
        canvasHandle = lib.RegisterCanvas({
            name = Core.TITLE,
            frameName = ENTRY,
            icon = ns.Widgets and ns.Widgets.ICON or ("Interface\\AddOns\\" .. ADDON .. "\\Media\\Icon"),
            accent = ACCENT,
            command = "/bzuf",
            desc = function() return Text.Get("panelDesc") end,
            openText = function() return Text.Get("panelOpen") end,
            mainText = function() return Text.Get("readyOpen") end,
            onOpen = function() Options.Toggle() end,
            onMain = function()
                local fn = other("ReadinessWindow", "Toggle")
                if fn then Core.Call(fn) end
            end,
            hint = function() return Text.Get("panelHint") end,
        })
    end
end

local function languageChanged()
    if window and not writing and window:Refresh() then languageDrew = true end
    canvasTexts()
    if popup and popup:IsShown() then popup.label:SetText(Text.Get("copy")) end
end

function Options.Start()
    Text.OnLanguage(languageChanged)
    Core.AfterCombat("Options.entry", entry)
end
