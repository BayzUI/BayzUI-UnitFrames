local ADDON, ns = ...

local Core, Text, Widgets = ns.Core, ns.Text, ns.Widgets
local Game, GameGroup, GameInspect, Readiness = ns.Game, ns.GameGroup, ns.GameInspect, ns.Readiness
local type, pairs, ipairs, tonumber, tostring, pcall, rawget = type, pairs, ipairs, tonumber, tostring, pcall, rawget
local CreateFrame, UIParent, GameTooltip = CreateFrame, UIParent, GameTooltip
local max, min, floor, ceil = math.max, math.min, math.floor, math.ceil
local concat, sort, format = table.concat, table.sort, string.format
local GetTime = GetTime

local ReadinessWindow = Core.Module("ReadinessWindow", {})

Text.Add({
    koKR = {
        readyLoading = "불러오는 중…",
        prePullBtn = "출격 체크",
        prePullTitle = "내 출격 체크",
        prePullAllGood = "모든 출격 준비 완료!",
        prePullNeedCheck = "%d개 항목 확인 필요",
        prePullDurability = "내구도",
        prePullBags = "가방 빈칸",
        prePullFood = "음식",
        prePullFlask = "영약·비약",
        prePullOil = "무기 강화",
        prePullEnchants = "마법부여",
        prePullClassBuffs = "직업 버프",
        prePullRepair = "%d%% (수리 필요)",
        prePullBagLow = "%d칸 (< 6)",
        prePullBagOk = "%d칸",
        prePullActive = "적용 중",
        prePullInBag = "가방 %d개",
        prePullAltStock = "창고/부캐에 %d개 보유",
        prePullMissing = "미보유",
        prePullUse = "사용",
        prePullCombat = "전투 중",
        prePullCombatUnknown = "전투 중 확인 불가",
        prePullTipBtn = "개인 출격 준비(내구도·가방·소모품·마법부여·버프)를 점검합니다.",
        prePullAllEnch = "완료 (%d/%d)",
        prePullMissEnch = "누락 %d곳",
        prePullBuffOk = "준비됨 (공대 %d/5)",
        prePullBuffMiss = "누락: %s",
        prePullCartBtn = "부족한 소모품 경매장 장바구니 담기 (%d)",
        prePullCartNone = "부족한 소모품이 없습니다",
        prePullCartAdded = "경매장 장바구니에 %d개 담았습니다.",
        prePullCartNoBags = "BayzUI-Bags 애드온이 필요합니다.",
        prePullRefresh = "새로고침",
        prePullLockoutTitle = "주간 · 공격대 귀속",
        prePullLockoutNone = "귀속 없음 (출발 가능)",
        prePullLockoutNoneTip = "현재 활성화된 던전·공격대 귀속이 없습니다.",
        prePullLockoutOne = "귀속: %s",
        prePullLockoutMany = "귀속: %s 외 %d곳",
        prePullLockoutLocked = "귀속됨",
        prePullLockoutExt = "연장",
        prePullTimeDH = "%d일 %d시간",
        prePullTimeD = "%d일",
        prePullTimeHM = "%d시간 %d분",
        prePullTimeH = "%d시간",
        prePullTimeM = "%d분",
        prePullAttuneTitle = "입장 조율 · 던전 열쇠",
        prePullAttuneRaidsHead = "공격대 입장 조율",
        prePullAttuneKeysHead = "던전 열쇠",
        prePullAttuneRaidsDone = "입장 조율: %d/%d 완료 · 열쇠 %d/%d",
        prePullAttuneSummary = "입장 조율: %d/%d · 열쇠 %d/%d",
        prePullAttuneDone = "완료",
        prePullAttuneIncomplete = "미완료",
        prePullKeyOwned = "보유",
        prePullKeyMissing = "미보유",
        prePullAttuneInBank = "은행 보관",
        prePullQuestBtn = "진행 가이드",
        prePullQuestTip = "BayzUI-Quest 진행·엔드게임 가이드를 엽니다. (/bzq progress)",
        prePullOpenedQuest = "진행 가이드를 열었습니다.",
        prePullNoQuest = "BayzUI-Quest 애드온이 필요합니다.",
        prePullDungeonBtn = "던전 안내",
        prePullDungeonTip = "BayzUI-DungeonGuide 던전·입구 안내 창을 엽니다. (/bzdg)",
        prePullOpenedDungeonGuide = "던전 안내를 열었습니다.",
        prePullNoDungeonGuide = "BayzUI-DungeonGuide 애드온이 필요합니다.",
        attuneOnyxia = "오닉시아의 둥지",
        attuneMC = "화산 심장부",
        attuneBWL = "검은날개 둥지",
        attuneNaxx = "낙스라마스",
        attuneUBRS = "검은바위 첨탑 상층",
        attuneScholo = "스칼로맨스",
        attuneStrat = "스트라솔름",
        attuneDM = "혈투의 전장",
        attuneBRD = "검은바위 나락",
    },
    enUS = {
        readyLoading = "Loading…",
        prePullBtn = "Pre-Pull",
        prePullTitle = "Pre-Pull Autopilot",
        prePullAllGood = "All pre-pull checks passed!",
        prePullNeedCheck = "%d item(s) need attention",
        prePullDurability = "Durability",
        prePullBags = "Bag Space",
        prePullFood = "Food",
        prePullFlask = "Flask / Elixir",
        prePullOil = "Weapon Oil",
        prePullEnchants = "Enchants",
        prePullClassBuffs = "Class Buffs",
        prePullRepair = "%d%% (Repair)",
        prePullBagLow = "%d free (< 6)",
        prePullBagOk = "%d free",
        prePullActive = "Active",
        prePullInBag = "%d in bags",
        prePullAltStock = "%d in bank/alts",
        prePullMissing = "Missing",
        prePullUse = "Use",
        prePullCombat = "Combat",
        prePullCombatUnknown = "Unknown (combat)",
        prePullTipBtn = "Check your own durability, bags, consumables, enchants, and buffs.",
        prePullAllEnch = "OK (%d/%d)",
        prePullMissEnch = "%d missing",
        prePullBuffOk = "Ready (Raid %d/5)",
        prePullBuffMiss = "Missing: %s",
        prePullCartBtn = "Add Missing Consumables to AH Cart (%d)",
        prePullCartNone = "No missing consumables",
        prePullCartAdded = "Added %d item(s) to AH cart.",
        prePullCartNoBags = "Requires BayzUI-Bags addon.",
        prePullRefresh = "Refresh",
        prePullLockoutTitle = "Weekly & Raid Lockouts",
        prePullLockoutNone = "No lockouts (ready)",
        prePullLockoutNoneTip = "No active dungeon or raid lockouts.",
        prePullLockoutOne = "Locked: %s",
        prePullLockoutMany = "Locked: %s +%d",
        prePullLockoutLocked = "Locked",
        prePullLockoutExt = "Extended",
        prePullTimeDH = "%dd %dh",
        prePullTimeD = "%dd",
        prePullTimeHM = "%dh %dm",
        prePullTimeH = "%dh",
        prePullTimeM = "%dm",
        prePullAttuneTitle = "Attunements & Dungeon Keys",
        prePullAttuneRaidsHead = "Raid Attunements",
        prePullAttuneKeysHead = "Dungeon Keys",
        prePullAttuneRaidsDone = "Attunements: %d/%d OK · Keys %d/%d",
        prePullAttuneSummary = "Attunements: %d/%d · Keys %d/%d",
        prePullAttuneDone = "Attuned",
        prePullAttuneIncomplete = "Not attuned",
        prePullKeyOwned = "Owned",
        prePullKeyMissing = "Missing",
        prePullAttuneInBank = "In bank",
        prePullQuestBtn = "Progress Guide",
        prePullQuestTip = "Opens the BayzUI-Quest progress & endgame guide. (/bzq progress)",
        prePullOpenedQuest = "Opened Progress Guide.",
        prePullNoQuest = "Requires BayzUI-Quest addon.",
        prePullDungeonBtn = "Dungeon Guide",
        prePullDungeonTip = "Opens the BayzUI-DungeonGuide map & entrance guide. (/bzdg)",
        prePullOpenedDungeonGuide = "Opened Dungeon Guide.",
        prePullNoDungeonGuide = "Requires BayzUI-DungeonGuide addon.",
        attuneOnyxia = "Onyxia's Lair",
        attuneMC = "Molten Core",
        attuneBWL = "Blackwing Lair",
        attuneNaxx = "Naxxramas",
        attuneUBRS = "Upper Blackrock Spire",
        attuneScholo = "Scholomance",
        attuneStrat = "Stratholme",
        attuneDM = "Dire Maul",
        attuneBRD = "Blackrock Depths",
    },
    deDE = {
        readyLoading = "Lädt…",
        prePullBtn = "Pre-Pull",
        prePullTitle = "Pre-Pull-Check",
        prePullAllGood = "Alles bereit!",
        prePullNeedCheck = "%d Punkt(e) prüfen",
        prePullDurability = "Haltbarkeit",
        prePullBags = "Taschenplatz",
        prePullFood = "Essen",
        prePullFlask = "Fläschchen",
        prePullOil = "Waffenöl",
        prePullEnchants = "Verzauberung",
        prePullClassBuffs = "Klassenbuffs",
        prePullRepair = "%d%% (Rep.)",
        prePullBagLow = "%d frei (< 6)",
        prePullBagOk = "%d frei",
        prePullActive = "Aktiv",
        prePullInBag = "%d i. Tasche",
        prePullAltStock = "%d in Bank/Twinks",
        prePullMissing = "Fehlt",
        prePullUse = "Nutzen",
        prePullCombat = "Kampf",
        prePullCombatUnknown = "Im Kampf unbekannt",
        prePullTipBtn = "Prüft Haltbarkeit, Taschen, Verbrauchsgüter, Verzauberungen und Buffs.",
        prePullAllEnch = "OK (%d/%d)",
        prePullMissEnch = "%d fehlen",
        prePullBuffOk = "Bereit (Raid %d/5)",
        prePullBuffMiss = "Fehlt: %s",
        prePullCartBtn = "Fehlende Verbrauchsgüter in AH-Warenkorb (%d)",
        prePullCartNone = "Keine fehlenden Verbrauchsgüter",
        prePullCartAdded = "%d Gegenstand/Gegenstände im Warenkorb.",
        prePullCartNoBags = "BayzUI-Bags erforderlich.",
        prePullRefresh = "Aktual.",
        prePullLockoutTitle = "Wöchentliche & Raid-IDs",
        prePullLockoutNone = "Keine IDs (bereit)",
        prePullLockoutNoneTip = "Keine aktiven Instanz- oder Schlachtzugs-IDs.",
        prePullLockoutOne = "ID: %s",
        prePullLockoutMany = "ID: %s +%d",
        prePullLockoutLocked = "Gesperrt",
        prePullLockoutExt = "Verlängert",
        prePullTimeDH = "%dT %dStd",
        prePullTimeD = "%dT",
        prePullTimeHM = "%dStd %dMin",
        prePullTimeH = "%dStd",
        prePullTimeM = "%dMin",
        prePullAttuneTitle = "Zugänge & Instanzschlüssel",
        prePullAttuneRaidsHead = "Schlachtzug-Zugänge",
        prePullAttuneKeysHead = "Instanzschlüssel",
        prePullAttuneRaidsDone = "Zugang: %d/%d OK · Schlüssel %d/%d",
        prePullAttuneSummary = "Zugang: %d/%d · Schlüssel %d/%d",
        prePullAttuneDone = "Freigesch.",
        prePullAttuneIncomplete = "Fehlt",
        prePullKeyOwned = "Vorhanden",
        prePullKeyMissing = "Fehlt",
        prePullAttuneInBank = "Auf Bank",
        prePullQuestBtn = "Fortschritt",
        prePullQuestTip = "Öffnet den BayzUI-Quest Fortschritts-Guide. (/bzq progress)",
        prePullOpenedQuest = "Fortschritts-Guide geöffnet.",
        prePullNoQuest = "BayzUI-Quest erforderlich.",
        prePullDungeonBtn = "Dungeon-Guide",
        prePullDungeonTip = "Öffnet die BayzUI-DungeonGuide Karten- und Eingangsübersicht. (/bzdg)",
        prePullOpenedDungeonGuide = "Dungeon-Guide geöffnet.",
        prePullNoDungeonGuide = "BayzUI-DungeonGuide erforderlich.",
        attuneOnyxia = "Onyxias Hort",
        attuneMC = "Geschmolzener Kern",
        attuneBWL = "Pechschwingenhort",
        attuneNaxx = "Naxxramas",
        attuneUBRS = "Obere Schwarzfelsspitze",
        attuneScholo = "Scholomance",
        attuneStrat = "Stratholme",
        attuneDM = "Düsterbruch",
        attuneBRD = "Schwarzfelstiefen",
    },
    frFR = {
        readyLoading = "Chargement…",
        prePullBtn = "Pré-pull",
        prePullTitle = "Contrôle pré-pull",
        prePullAllGood = "Tout est prêt !",
        prePullNeedCheck = "%d point(s) à vérifier",
        prePullDurability = "Durabilité",
        prePullBags = "Sacs libres",
        prePullFood = "Nourriture",
        prePullFlask = "Flacon / Élixir",
        prePullOil = "Huile d'arme",
        prePullEnchants = "Enchantements",
        prePullClassBuffs = "Buffs classe",
        prePullRepair = "%d%% (Répar.)",
        prePullBagLow = "%d libre (< 6)",
        prePullBagOk = "%d libres",
        prePullActive = "Actif",
        prePullInBag = "%d en sac",
        prePullAltStock = "%d en banque/rerolls",
        prePullMissing = "Manquant",
        prePullUse = "Util.",
        prePullCombat = "Combat",
        prePullCombatUnknown = "Inconnu (combat)",
        prePullTipBtn = "Vérifie durabilité, sacs, consommables, enchantements et buffs.",
        prePullAllEnch = "OK (%d/%d)",
        prePullMissEnch = "%d manq.",
        prePullBuffOk = "Prêt (Raid %d/5)",
        prePullBuffMiss = "Manque : %s",
        prePullCartBtn = "Ajouter consommables au panier HV (%d)",
        prePullCartNone = "Aucun consommable manquant",
        prePullCartAdded = "%d objet(s) ajouté(s) au panier HV.",
        prePullCartNoBags = "BayzUI-Bags requis.",
        prePullRefresh = "Actual.",
        prePullLockoutTitle = "Verrous hebdo et raid",
        prePullLockoutNone = "Aucun verrou (prêt)",
        prePullLockoutNoneTip = "Aucun verrou de donjon ou de raid actif.",
        prePullLockoutOne = "Verrou : %s",
        prePullLockoutMany = "Verrou : %s +%d",
        prePullLockoutLocked = "Verrouillé",
        prePullLockoutExt = "Prolongé",
        prePullTimeDH = "%dj %dh",
        prePullTimeD = "%dj",
        prePullTimeHM = "%dh %dm",
        prePullTimeH = "%dh",
        prePullTimeM = "%dm",
        prePullAttuneTitle = "Accès raid et clés de donjon",
        prePullAttuneRaidsHead = "Accès aux raids",
        prePullAttuneKeysHead = "Clés de donjon",
        prePullAttuneRaidsDone = "Accès : %d/%d OK · Clés %d/%d",
        prePullAttuneSummary = "Accès : %d/%d · Clés %d/%d",
        prePullAttuneDone = "Acquis",
        prePullAttuneIncomplete = "Incomplet",
        prePullKeyOwned = "Possédé",
        prePullKeyMissing = "Manquant",
        prePullAttuneInBank = "En banque",
        prePullQuestBtn = "Guide progrès",
        prePullQuestTip = "Ouvre le guide de progression BayzUI-Quest. (/bzq progress)",
        prePullOpenedQuest = "Guide de progression ouvert.",
        prePullNoQuest = "BayzUI-Quest requis.",
        prePullDungeonBtn = "Guide donjon",
        prePullDungeonTip = "Ouvre la carte et le guide d'entrée BayzUI-DungeonGuide. (/bzdg)",
        prePullOpenedDungeonGuide = "Guide de donjon ouvert.",
        prePullNoDungeonGuide = "BayzUI-DungeonGuide requis.",
        attuneOnyxia = "Repaire d'Onyxia",
        attuneMC = "Cœur du Magma",
        attuneBWL = "Repaire de l'Aile noire",
        attuneNaxx = "Naxxramas",
        attuneUBRS = "Sommet du pic Rochenoire",
        attuneScholo = "Scholomance",
        attuneStrat = "Stratholme",
        attuneDM = "Haches-Tripes",
        attuneBRD = "Profondeurs de Rochenoire",
    },
    esES = {
        readyLoading = "Cargando…",
        prePullBtn = "Pre-pull",
        prePullTitle = "Lista pre-pull",
        prePullAllGood = "¡Todo listo!",
        prePullNeedCheck = "%d punto(s) por revisar",
        prePullDurability = "Durabilidad",
        prePullBags = "Espacio bolsas",
        prePullFood = "Comida",
        prePullFlask = "Frasco / Elixir",
        prePullOil = "Aceite arma",
        prePullEnchants = "Encantamientos",
        prePullClassBuffs = "Beneficios",
        prePullRepair = "%d%% (Reparar)",
        prePullBagLow = "%d lib. (< 6)",
        prePullBagOk = "%d libres",
        prePullActive = "Activo",
        prePullInBag = "%d en bolsa",
        prePullAltStock = "%d en banco/alts",
        prePullMissing = "Falta",
        prePullUse = "Usar",
        prePullCombat = "Combate",
        prePullCombatUnknown = "Desconocido (combate)",
        prePullTipBtn = "Comprueba durabilidad, bolsas, consumibles, encantamientos y beneficios.",
        prePullAllEnch = "OK (%d/%d)",
        prePullMissEnch = "Faltan %d",
        prePullBuffOk = "Listo (Banda %d/5)",
        prePullBuffMiss = "Falta: %s",
        prePullCartBtn = "Añadir consumibles faltantes al carrito (%d)",
        prePullCartNone = "Sin consumibles faltantes",
        prePullCartAdded = "Añadidos %d objeto(s) al carrito.",
        prePullCartNoBags = "Requiere BayzUI-Bags.",
        prePullRefresh = "Act.",
        prePullLockoutTitle = "Bloqueos semanales y banda",
        prePullLockoutNone = "Sin bloqueos (listo)",
        prePullLockoutNoneTip = "No hay bloqueos activos de mazmorra ni banda.",
        prePullLockoutOne = "Bloqueo: %s",
        prePullLockoutMany = "Bloqueo: %s +%d",
        prePullLockoutLocked = "Bloqueado",
        prePullLockoutExt = "Extendido",
        prePullTimeDH = "%dd %dh",
        prePullTimeD = "%dd",
        prePullTimeHM = "%dh %dm",
        prePullTimeH = "%dh",
        prePullTimeM = "%dm",
        prePullAttuneTitle = "Accesos y llaves de mazmorra",
        prePullAttuneRaidsHead = "Accesos de banda",
        prePullAttuneKeysHead = "Llaves de mazmorra",
        prePullAttuneRaidsDone = "Accesos: %d/%d OK · Llaves %d/%d",
        prePullAttuneSummary = "Accesos: %d/%d · Llaves %d/%d",
        prePullAttuneDone = "Completado",
        prePullAttuneIncomplete = "Pendiente",
        prePullKeyOwned = "En posesión",
        prePullKeyMissing = "Falta",
        prePullAttuneInBank = "En banco",
        prePullQuestBtn = "Guía progreso",
        prePullQuestTip = "Abre la guía de progreso de BayzUI-Quest. (/bzq progress)",
        prePullOpenedQuest = "Guía de progreso abierta.",
        prePullNoQuest = "Requiere BayzUI-Quest.",
        prePullDungeonBtn = "Guía mazmorra",
        prePullDungeonTip = "Abre el mapa y guía de entrada de BayzUI-DungeonGuide. (/bzdg)",
        prePullOpenedDungeonGuide = "Guía de mazmorra abierta.",
        prePullNoDungeonGuide = "Requiere BayzUI-DungeonGuide.",
        attuneOnyxia = "Guarida de Onyxia",
        attuneMC = "Núcleo de Magma",
        attuneBWL = "Guarida de Alanegra",
        attuneNaxx = "Naxxramas",
        attuneUBRS = "Cumbre de Roca Negra Superior",
        attuneScholo = "Scholomance",
        attuneStrat = "Stratholme",
        attuneDM = "La Masacre",
        attuneBRD = "Profundidades de Roca Negra",
    },
    ruRU = {
        readyLoading = "Загрузка…",
        prePullBtn = "Чек-лист",
        prePullTitle = "Предпулл проверка",
        prePullAllGood = "Всё готово к пуллу!",
        prePullNeedCheck = "Проверить: %d",
        prePullDurability = "Прочность",
        prePullBags = "Свободно в сумках",
        prePullFood = "Еда",
        prePullFlask = "Настой / Эликсир",
        prePullOil = "Масло оружия",
        prePullEnchants = "Чары",
        prePullClassBuffs = "Баффы класса",
        prePullRepair = "%d%% (Ремонт)",
        prePullBagLow = "%d (< 6)",
        prePullBagOk = "%d слот.",
        prePullActive = "Активно",
        prePullInBag = "%d в сумке",
        prePullAltStock = "%d в банке/альтах",
        prePullMissing = "Нет",
        prePullUse = "Исп.",
        prePullCombat = "В бою",
        prePullCombatUnknown = "Неизвестно (в бою)",
        prePullTipBtn = "Проверить прочность, сумки, расходники, чары и баффы.",
        prePullAllEnch = "ОК (%d/%d)",
        prePullMissEnch = "Нет: %d",
        prePullBuffOk = "Готово (Рейд %d/5)",
        prePullBuffMiss = "Нет: %s",
        prePullCartBtn = "В корзину аукциона (%d)",
        prePullCartNone = "Все расходники в наличии",
        prePullCartAdded = "Добавлено в корзину: %d.",
        prePullCartNoBags = "Нужен BayzUI-Bags.",
        prePullRefresh = "Обнов.",
        prePullLockoutTitle = "Сохранения рейдов и подземелий",
        prePullLockoutNone = "КД нет (готов)",
        prePullLockoutNoneTip = "Нет активных сохранений подземелий и рейдов.",
        prePullLockoutOne = "КД: %s",
        prePullLockoutMany = "КД: %s +%d",
        prePullLockoutLocked = "Сохранено",
        prePullLockoutExt = "Продлено",
        prePullTimeDH = "%dд %dч",
        prePullTimeD = "%dд",
        prePullTimeHM = "%dч %dм",
        prePullTimeH = "%dч",
        prePullTimeM = "%dм",
        prePullAttuneTitle = "Доступы в рейды и ключи",
        prePullAttuneRaidsHead = "Доступы в рейды",
        prePullAttuneKeysHead = "Ключи подземелий",
        prePullAttuneRaidsDone = "Доступ: %d/%d ОК · Ключи %d/%d",
        prePullAttuneSummary = "Доступ: %d/%d · Ключи %d/%d",
        prePullAttuneDone = "Готово",
        prePullAttuneIncomplete = "Нет",
        prePullKeyOwned = "Есть",
        prePullKeyMissing = "Нет",
        prePullAttuneInBank = "В банке",
        prePullQuestBtn = "Прогресс",
        prePullQuestTip = "Открывает гайд прогресса BayzUI-Quest. (/bzq progress)",
        prePullOpenedQuest = "Гайд прогресса открыт.",
        prePullNoQuest = "Нужен BayzUI-Quest.",
        prePullDungeonBtn = "Подземелья",
        prePullDungeonTip = "Открывает карту и вход BayzUI-DungeonGuide. (/bzdg)",
        prePullOpenedDungeonGuide = "Гид подземелий открыт.",
        prePullNoDungeonGuide = "Нужен BayzUI-DungeonGuide.",
        attuneOnyxia = "Логово Ониксии",
        attuneMC = "Огненные Недра",
        attuneBWL = "Логово Крыла Тьмы",
        attuneNaxx = "Наксрамас",
        attuneUBRS = "Верхняя часть пика Черной горы",
        attuneScholo = "Некроситет",
        attuneStrat = "Стратхольм",
        attuneDM = "Забытый город",
        attuneBRD = "Глубины Черной горы",
    },
    zhCN = {
        readyLoading = "加载中…",
        prePullBtn = "出击检查",
        prePullTitle = "个人出击检查",
        prePullAllGood = "全部就绪！",
        prePullNeedCheck = "%d 项需确认",
        prePullDurability = "耐久度",
        prePullBags = "背包空位",
        prePullFood = "食物",
        prePullFlask = "合剂·药剂",
        prePullOil = "武器附魔油",
        prePullEnchants = "装备附魔",
        prePullClassBuffs = "职业增益",
        prePullRepair = "%d%%（需修理）",
        prePullBagLow = "%d 格（< 6）",
        prePullBagOk = "%d 格",
        prePullActive = "已生效",
        prePullInBag = "背包 %d 个",
        prePullAltStock = "银行/小号有 %d 个",
        prePullMissing = "缺少",
        prePullUse = "使用",
        prePullCombat = "战斗中",
        prePullCombatUnknown = "战斗中无法确认",
        prePullTipBtn = "检查个人耐久度、背包空位、消耗品、附魔和增益。",
        prePullAllEnch = "齐全（%d/%d）",
        prePullMissEnch = "缺 %d 处",
        prePullBuffOk = "就绪（团队 %d/5）",
        prePullBuffMiss = "缺少：%s",
        prePullCartBtn = "将缺少的消耗品加入拍卖购物车（%d）",
        prePullCartNone = "没有缺少的消耗品",
        prePullCartAdded = "已将 %d 项加入拍卖购物车。",
        prePullCartNoBags = "需要安装 BayzUI-Bags。",
        prePullRefresh = "刷新",
        prePullLockoutTitle = "每周与团队进度",
        prePullLockoutNone = "无进度锁定（可出发）",
        prePullLockoutNoneTip = "当前没有激活的地下城或团队副本进度。",
        prePullLockoutOne = "进度：%s",
        prePullLockoutMany = "进度：%s 等 +%d",
        prePullLockoutLocked = "已锁定",
        prePullLockoutExt = "已延长",
        prePullTimeDH = "%d天%d小时",
        prePullTimeD = "%d天",
        prePullTimeHM = "%d小时%d分",
        prePullTimeH = "%d小时",
        prePullTimeM = "%d分",
        prePullAttuneTitle = "副本门任务与钥匙",
        prePullAttuneRaidsHead = "团队副本门任务",
        prePullAttuneKeysHead = "地下城钥匙",
        prePullAttuneRaidsDone = "门任务：%d/%d 完成 · 钥匙 %d/%d",
        prePullAttuneSummary = "门任务：%d/%d · 钥匙 %d/%d",
        prePullAttuneDone = "已完成",
        prePullAttuneIncomplete = "未完成",
        prePullKeyOwned = "已持有",
        prePullKeyMissing = "缺少",
        prePullAttuneInBank = "在银行",
        prePullQuestBtn = "进度指南",
        prePullQuestTip = "打开 BayzUI-Quest 进度与满级指南。(/bzq progress)",
        prePullOpenedQuest = "已打开进度指南。",
        prePullNoQuest = "需要安装 BayzUI-Quest。",
        prePullDungeonBtn = "副本指南",
        prePullDungeonTip = "打开 BayzUI-DungeonGuide 副本地图与入口指南。(/bzdg)",
        prePullOpenedDungeonGuide = "已打开副本指南。",
        prePullNoDungeonGuide = "需要安装 BayzUI-DungeonGuide。",
        attuneOnyxia = "奥妮克希亚的巢穴",
        attuneMC = "熔火之心",
        attuneBWL = "黑翼之巢",
        attuneNaxx = "纳克萨玛斯",
        attuneUBRS = "黑石塔上层",
        attuneScholo = "通灵学院",
        attuneStrat = "斯坦索姆",
        attuneDM = "厄运之槌",
        attuneBRD = "黑石深渊",
    },
    zhTW = {
        readyLoading = "載入中…",
        prePullBtn = "出擊檢查",
        prePullTitle = "個人出擊檢查",
        prePullAllGood = "全部就緒！",
        prePullNeedCheck = "%d 項需確認",
        prePullDurability = "耐久度",
        prePullBags = "背包空位",
        prePullFood = "食物",
        prePullFlask = "精煉·藥劑",
        prePullOil = "武器強化油",
        prePullEnchants = "裝備附魔",
        prePullClassBuffs = "職業增益",
        prePullRepair = "%d%%（需修理）",
        prePullBagLow = "%d 格（< 6）",
        prePullBagOk = "%d 格",
        prePullActive = "已生效",
        prePullInBag = "背包 %d 個",
        prePullAltStock = "銀行/分身有 %d 個",
        prePullMissing = "缺少",
        prePullUse = "使用",
        prePullCombat = "戰鬥中",
        prePullCombatUnknown = "戰鬥中無法確認",
        prePullTipBtn = "檢查個人耐久度、背包空位、消耗品、附魔和增益。",
        prePullAllEnch = "齊全（%d/%d）",
        prePullMissEnch = "缺 %d 處",
        prePullBuffOk = "就緒（團隊 %d/5）",
        prePullBuffMiss = "缺少：%s",
        prePullCartBtn = "將缺少的消耗品加入拍賣購物車（%d）",
        prePullCartNone = "沒有缺少的消耗品",
        prePullCartAdded = "已將 %d 項加入拍賣購物車。",
        prePullCartNoBags = "需要安裝 BayzUI-Bags。",
        prePullRefresh = "重新整理",
        prePullLockoutTitle = "每週與團隊進度",
        prePullLockoutNone = "無進度鎖定（可出發）",
        prePullLockoutNoneTip = "目前沒有啟用的地下城或團隊副本進度。",
        prePullLockoutOne = "進度：%s",
        prePullLockoutMany = "進度：%s 等 +%d",
        prePullLockoutLocked = "已鎖定",
        prePullLockoutExt = "已延長",
        prePullTimeDH = "%d天%d小時",
        prePullTimeD = "%d天",
        prePullTimeHM = "%d小時%d分",
        prePullTimeH = "%d小時",
        prePullTimeM = "%d分",
        prePullAttuneTitle = "副本門任務與鑰匙",
        prePullAttuneRaidsHead = "團隊副本門任務",
        prePullAttuneKeysHead = "地下城鑰匙",
        prePullAttuneRaidsDone = "門任務：%d/%d 完成 · 鑰匙 %d/%d",
        prePullAttuneSummary = "門任務：%d/%d · 鑰匙 %d/%d",
        prePullAttuneDone = "已完成",
        prePullAttuneIncomplete = "未完成",
        prePullKeyOwned = "已持有",
        prePullKeyMissing = "缺少",
        prePullAttuneInBank = "在銀行",
        prePullQuestBtn = "進度指南",
        prePullQuestTip = "開啟 BayzUI-Quest 進度與滿級指南。(/bzq progress)",
        prePullOpenedQuest = "已開啟進度指南。",
        prePullNoQuest = "需要安裝 BayzUI-Quest。",
        prePullDungeonBtn = "副本指南",
        prePullDungeonTip = "開啟 BayzUI-DungeonGuide 副本地圖與入口指南。(/bzdg)",
        prePullOpenedDungeonGuide = "已開啟副本指南。",
        prePullNoDungeonGuide = "需要安裝 BayzUI-DungeonGuide。",
        attuneOnyxia = "奧妮克希亞的巢穴",
        attuneMC = "熔火之心",
        attuneBWL = "黑翼之巢",
        attuneNaxx = "納克薩瑪斯",
        attuneUBRS = "黑石塔上層",
        attuneScholo = "通靈學院",
        attuneStrat = "斯坦索姆",
        attuneDM = "厄運之槌",
        attuneBRD = "黑石深淵",
    },
})

local NAME = "BayzUIUF_RaidReadiness"
local BLOCK_WIDTH, PER_BLOCK = 432, 20
local ROW_HEIGHT, ROW_STEP = 18, 19
local LEFT, CHIPS_Y, HEADS_Y, ROWS_Y = 10, -72, -102, -123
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

local window, header, emptyLabel, prePullHeaderBtn
local chips, chipText = {}, {}
local heads, lines = {}, {}
local lineOf = {}
local hovered
local filter = "all"
local filterWidth = 0
local missing, unknown = {}, {}
local button, floating
local prePullPanel, lastAudit, refreshPrePull, syncSecureButtons, relabelPrePull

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

local function displayMemberName(m)
    if not m then return nil, false end
    local Privacy = ns.Privacy
    if Privacy and Privacy.TransformPrimary then
        local shown, changed = Privacy.TransformPrimary(m.unit, m.name, "meters", false)
        if changed then return shown, true end
    end
    return m.name, false
end

local function nameCell(line, m)
    local cell = line.cells[1]
    local name, masked = displayMemberName(m)
    if masked then
        local base = (name and name ~= "") and name or "-"
        local label = m.ilvl and (base .. " |cff9fb0c2(" .. m.ilvl .. ")|r") or base
        if line.text[1] ~= label then
            line.text[1] = label
            cell:SetText(label)
        end
    elseif name then
        local label = m.ilvl and (name .. " |cff9fb0c2(" .. m.ilvl .. ")|r") or name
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
    local shownName, masked = displayMemberName(m)
    if masked then
        if shownName and shownName ~= "" then GameTooltip:AddLine(shownName, 1, 1, 1) end
    elseif m.name then
        GameTooltip:AddLine(m.name, 1, 1, 1)
    end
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
    local shownName, masked = displayMemberName(line.member)
    local tipTitle = (shownName and shownName ~= "") and shownName or (masked and "-" or Text.Get("readyTitle"))
    GameTooltip:SetText(tipTitle)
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

local function elixirCell(line, m, now)
    local seconds, expiring = Readiness.TimeLeft(m.elixirEnd, now)
    if seconds then
        writeTime(line, 3, seconds, expiring and COLORS.expiring or COLORS.elixir)
    else
        local isKo = (Text and Text.Language and Text.Language() == "koKR") or (GetLocale and GetLocale() == "koKR")
        write(line, 3, isKo and "비약" or "Elixir", COLORS.elixir)
    end
end

local function draw(line, m, now)
    line.member = m
    nameCell(line, m)
    buffCell(line, 2, m.food, m.foodEnd, now)
    if m.flask == "yes" then
        buffCell(line, 3, m.flask, m.flaskEnd, now)
    elseif m.elixir == "yes" then
        elixirCell(line, m, now)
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
            if m.flask == "yes" then
                buffCell(lines[i], 3, m.flask, m.flaskEnd, now)
            elseif m.elixir == "yes" then
                elixirCell(lines[i], m, now)
            end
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
    local height = 133 + max(1, min(count, PER_BLOCK)) * ROW_STEP
    window:SetSize(width, height)
    header.subtitle:SetWidth(max(120, width - 186))
    local look = rawget(_G, "BayzUILook")
    if ns.GamePad and ns.GamePad.AttachResize and look and look.WindowSize then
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
    if relabelPrePull then relabelPrePull() end
    if not window then return end
    header.title:SetText(Core.TITLE .. "  ·  " .. Text.Get("readyTitle"))
    header.subtitle:SetText(Text.Get("readyLegend"))
    if prePullHeaderBtn then prePullHeaderBtn:SetLabel(Text.Get("prePullBtn")) end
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
    elseif owner == prePullHeaderBtn then
        title = Text.Get("prePullTitle")
        rows[1] = { "left", Text.Get("prePullTipBtn") }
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
    window:SetClampedToScreen(true)
    local special = rawget(_G, "UISpecialFrames")
    if type(special) == "table" then special[#special + 1] = NAME end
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
    prePullHeaderBtn = Widgets.Button(header, 88, 22, Text.Get("prePullBtn"))
    prePullHeaderBtn:SetPoint("RIGHT", close, "LEFT", -6, 0)
    prePullHeaderBtn:SetScript("OnClick", function() ReadinessWindow.TogglePrePull() end)
    help(prePullHeaderBtn)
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
    window:HookScript("OnShow", onShow)
    window:HookScript("OnHide", onHide)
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

-- Pre-Pull Autopilot
local DURABILITY_SLOTS = { 1, 3, 5, 6, 7, 8, 9, 10, 16, 17, 18 }
local CASTER_CLASSES = { MAGE = true, WARLOCK = true, PRIEST = true }
local HEALER_CLASSES = { PRIEST = true, PALADIN = true, SHAMAN = true, DRUID = true }

local CONSUMABLE_CATALOG = {
    food = {
        caster = { 13931, 21023, 13928, 20452 },
        physical = { 20452, 13928, 21023, 13931, 18254 },
    },
    flask = {
        caster = { 13512, 13454, 13511, 13510 },
        healer = { 13511, 20007, 13512, 13510 },
        physical = { 13452, 13510, 9206, 9187 },
    },
    oil = {
        caster = { 20749, 20748, 20745 },
        healer = { 20748, 20749 },
        physical = { 18262, 12404, 12643 },
    },
}

local SELF_BUFF_SPELLS = {
    WARRIOR = { label = { "전투의 외침", "Battle Shout" }, ids = { [6673]=true, [5242]=true, [6192]=true, [11549]=true, [11550]=true, [11551]=true, [25289]=true } },
    MAGE    = { label = { "신비한 지능", "Arcane Intellect" }, ids = Readiness.CLASS_BUFFS.int },
    PRIEST  = { label = { "내면의 열정", "Inner Fire" }, ids = { [588]=true, [7128]=true, [602]=true, [1006]=true, [10951]=true, [10952]=true } },
    WARLOCK = { label = { "악마의 갑옷", "Demon Armor" }, ids = { [687]=true, [696]=true, [706]=true, [1086]=true, [11733]=true, [11734]=true, [11735]=true } },
    DRUID   = { label = { "야생의 징표", "Mark of the Wild" }, ids = Readiness.CLASS_BUFFS.motw },
    SHAMAN  = { label = { "번개 보호막", "Lightning Shield" }, ids = { [324]=true, [325]=true, [905]=true, [945]=true, [8134]=true, [10431]=true, [10432]=true } },
    HUNTER  = { label = { "매의 상", "Aspect of the Hawk" }, ids = { [13165]=true, [14318]=true, [14319]=true, [14320]=true, [14321]=true, [14322]=true, [25296]=true } },
}

local function ppSecret(v)
    local fn = rawget(_G, "issecretvalue")
    return type(fn) == "function" and fn(v) == true
end

local function ppNum(v)
    if ppSecret(v) or type(v) ~= "number" or v ~= v then return nil end
    return v
end

local function ppStr(v)
    if ppSecret(v) or type(v) ~= "string" or v == "" then return nil end
    return v
end

local function ppBool(v)
    if ppSecret(v) then return nil end
    if type(v) == "boolean" then return v end
    if type(v) == "number" then return v ~= 0 end
    return nil
end

local function ppApi(nsName, fnName)
    local t = rawget(_G, nsName)
    if fnName == nil then return t end
    if type(t) ~= "table" then return nil end
    return rawget(t, fnName)
end

local function ppItemName(itemID)
    local ci = ppApi("C_Item", "GetItemNameByID")
    if type(ci) == "function" then
        local ok, n = pcall(ci, itemID)
        local s = ok and ppStr(n) or nil
        if s then return s end
    end
    local gii = ppApi("GetItemInfo")
    if type(gii) == "function" then
        local ok, n = pcall(gii, itemID)
        local s = ok and ppStr(n) or nil
        if s then return s end
    end
    return "#" .. tostring(itemID)
end

local function ppBagItemCounts()
    local counts = {}
    local numSlotsFn = ppApi("C_Container", "GetContainerNumSlots") or ppApi("GetContainerNumSlots")
    local itemInfoFn = ppApi("C_Container", "GetContainerItemInfo")
    local itemIDFn = ppApi("C_Container", "GetContainerItemID") or ppApi("GetContainerItemID")
    if type(numSlotsFn) == "function" then
        for bag = 0, 4 do
            local okS, slots = pcall(numSlotsFn, bag)
            slots = okS and ppNum(slots) or 0
            for slot = 1, slots do
                local id, qty
                if type(itemInfoFn) == "function" then
                    local okI, info = pcall(itemInfoFn, bag, slot)
                    if okI and type(info) == "table" and not ppSecret(info) then
                        id = ppNum(info.itemID)
                        qty = ppNum(info.stackCount) or 1
                    end
                elseif type(itemIDFn) == "function" then
                    local okI, rawID = pcall(itemIDFn, bag, slot)
                    id = okI and ppNum(rawID) or nil
                    qty = 1
                end
                if id and id > 0 then
                    counts[id] = (counts[id] or 0) + max(1, qty or 1)
                end
            end
        end
    end
    return counts
end

local ATTUNEMENT_DEFS = {
    { key = "onyxia", group = "raid", nameKey = "attuneOnyxia", mapID = 249, items = { 16309 }, quests = { 6502, 6602 } },
    { key = "mc",     group = "raid", nameKey = "attuneMC",     mapID = 409, quests = { 7848 } },
    { key = "bwl",    group = "raid", nameKey = "attuneBWL",    mapID = 469, quests = { 7761 } },
    { key = "naxx",   group = "raid", nameKey = "attuneNaxx",   mapID = 533, quests = { 9121, 9122, 9123 } },
    { key = "ubrs",   group = "key",  nameKey = "attuneUBRS",   items = { 12344 } },
    { key = "scholo", group = "key",  nameKey = "attuneScholo", mapID = 289, items = { 13704 }, quests = { 5511, 5514 } },
    { key = "strat",  group = "key",  nameKey = "attuneStrat",  mapID = 329, items = { 12382 } },
    { key = "dm",     group = "key",  nameKey = "attuneDM",     mapID = 429, items = { 18249 } },
    { key = "brd",    group = "key",  nameKey = "attuneBRD",    mapID = 230, items = { 11000 } },
}

local function ppFormatReset(seconds)
    local sec = ppNum(seconds)
    if not sec or sec <= 0 then return nil end
    sec = min(floor(sec), 365 * 86400)
    if sec >= 86400 then
        local d = floor(sec / 86400)
        local h = floor((sec % 86400) / 3600)
        if h > 0 then return Text.Get("prePullTimeDH", d, h) end
        return Text.Get("prePullTimeD", d)
    elseif sec >= 3600 then
        local h = floor(sec / 3600)
        local m = floor((sec % 3600) / 60)
        if m > 0 then return Text.Get("prePullTimeHM", h, m) end
        return Text.Get("prePullTimeH", h)
    else
        local m = max(1, ceil(sec / 60))
        return Text.Get("prePullTimeM", m)
    end
end

local function ppMatchesClientLocale()
    local getLoc = ppApi("GetLocale")
    if type(getLoc) ~= "function" then return false end
    local ok, loc = pcall(getLoc)
    loc = ok and ppStr(loc) or nil
    if not loc then return false end
    local active = Text and Text.Language and Text.Language() or loc
    if loc == "enGB" then loc = "enUS" elseif loc == "esMX" then loc = "esES" end
    return loc == active
end

local function ppInstanceName(def)
    if def.mapID and ppMatchesClientLocale() then
        local zoneFn = ppApi("GetRealZoneText")
        if type(zoneFn) == "function" then
            local ok, z = pcall(zoneFn, def.mapID)
            local s = ok and ppStr(z) or nil
            if s then return s end
        end
    end
    return Text.Get(def.nameKey)
end

local function ppQuestCompleted(questID)
    if type(questID) ~= "number" then return false end
    local cFn = ppApi("C_QuestLog", "IsQuestFlaggedCompleted")
    if type(cFn) == "function" then
        local ok, done = pcall(cFn, questID)
        if ok and ppBool(done) == true then return true end
    end
    local gFn = ppApi("IsQuestFlaggedCompleted")
    if type(gFn) == "function" then
        local ok, done = pcall(gFn, questID)
        if ok and ppBool(done) == true then return true end
    end
    return false
end

local function ppKeyringItemCounts()
    local counts = {}
    local enumTbl = rawget(_G, "Enum")
    local bagIdx = type(enumTbl) == "table" and rawget(enumTbl, "BagIndex") or nil
    local keyringBag = (type(bagIdx) == "table" and ppNum(rawget(bagIdx, "Keyring"))) or -2
    local numSlotsFn = ppApi("C_Container", "GetContainerNumSlots") or ppApi("GetContainerNumSlots")
    local itemInfoFn = ppApi("C_Container", "GetContainerItemInfo")
    local itemIDFn = ppApi("C_Container", "GetContainerItemID") or ppApi("GetContainerItemID")
    if type(numSlotsFn) ~= "function" then return counts end
    local okS, slots = pcall(numSlotsFn, keyringBag)
    slots = okS and ppNum(slots) or 0
    slots = min(max(0, floor(slots)), 64)
    for slot = 1, slots do
        local id, qty
        if type(itemInfoFn) == "function" then
            local okI, info = pcall(itemInfoFn, keyringBag, slot)
            if okI and type(info) == "table" and not ppSecret(info) then
                id = ppNum(info.itemID)
                qty = ppNum(info.stackCount) or 1
            end
        elseif type(itemIDFn) == "function" then
            local okI, rawID = pcall(itemIDFn, keyringBag, slot)
            id = okI and ppNum(rawID) or nil
            qty = 1
        end
        if id and id > 0 then
            counts[id] = (counts[id] or 0) + max(1, qty or 1)
        end
    end
    return counts
end

local function ppKeyItemCount(bagCounts, keyringCounts, itemID)
    local count = (bagCounts and bagCounts[itemID] or 0) + (keyringCounts and keyringCounts[itemID] or 0)
    local cCount = ppApi("C_Item", "GetItemCount")
    if type(cCount) == "function" then
        local ok, c = pcall(cCount, itemID, false)
        local n = ok and ppNum(c) or 0
        if n > count then count = n end
    end
    local gCount = ppApi("GetItemCount")
    if type(gCount) == "function" then
        local ok, c = pcall(gCount, itemID, false)
        local n = ok and ppNum(c) or 0
        if n > count then count = n end
    end
    if count == 0 then
        local eqFn = ppApi("C_Item", "IsEquippedItem") or ppApi("IsEquippedItem")
        if type(eqFn) == "function" then
            local ok, eq = pcall(eqFn, itemID)
            if ok and ppBool(eq) == true then count = 1 end
        end
    end
    return count
end

local function ppBankKeyItemCount(itemID)
    local count = 0
    local cCount = ppApi("C_Item", "GetItemCount")
    if type(cCount) == "function" then
        local ok, c = pcall(cCount, itemID, true)
        local n = ok and ppNum(c) or 0
        if n > count then count = n end
    end
    local gCount = ppApi("GetItemCount")
    if type(gCount) == "function" then
        local ok, c = pcall(gCount, itemID, true)
        local n = ok and ppNum(c) or 0
        if n > count then count = n end
    end
    return count
end

function ReadinessWindow.CollectLockouts()
    local entries = {}
    local raidCount = 0
    local numFn = ppApi("GetNumSavedInstances")
    local infoFn = ppApi("GetSavedInstanceInfo")
    if type(numFn) == "function" and type(infoFn) == "function" then
        local okN, total = pcall(numFn)
        total = okN and ppNum(total) or 0
        total = min(max(0, floor(total)), 200)
        for i = 1, total do
            local ok, name, id, reset, _, locked, extended, _, isRaid, maxPlayers, difficultyName, numEncounters, encounterProgress = pcall(infoFn, i)
            if ok then
                local cleanName = ppStr(name)
                local isLocked = ppBool(locked) == true
                local isExtended = ppBool(extended) == true
                local resetSec = ppNum(reset)
                if cleanName and (isLocked or isExtended or (resetSec ~= nil and resetSec > 0)) then
                    local sec = resetSec and max(0, floor(resetSec)) or 0
                    local raidFlag = ppBool(isRaid) == true
                    if raidFlag then raidCount = raidCount + 1 end
                    local numEnc = ppNum(numEncounters)
                    local encProg = ppNum(encounterProgress)
                    local progressText = nil
                    if numEnc and numEnc > 0 and encProg and encProg >= 0 then
                        numEnc = min(floor(numEnc), 999)
                        encProg = min(max(0, floor(encProg)), 999)
                        progressText = format("%d/%d", encProg, numEnc)
                    else
                        numEnc, encProg = nil, nil
                    end
                    entries[#entries + 1] = {
                        name = cleanName,
                        id = ppNum(id),
                        reset = sec,
                        resetText = ppFormatReset(sec),
                        locked = isLocked,
                        extended = isExtended,
                        isRaid = raidFlag,
                        maxPlayers = ppNum(maxPlayers),
                        difficultyName = ppStr(difficultyName),
                        numEncounters = numEnc,
                        encounterProgress = encProg,
                        progressText = progressText,
                    }
                end
            end
        end
    end

    if #entries > 1 then
        sort(entries, function(a, b)
            if a.isRaid ~= b.isRaid then return a.isRaid end
            if a.name ~= b.name then return a.name < b.name end
            return (a.reset or 0) < (b.reset or 0)
        end)
    end

    local count = #entries
    local summaryText
    if count == 0 then
        summaryText = Text.Get("prePullLockoutNone")
    elseif count == 1 then
        local e = entries[1]
        local detail = e.name
        if e.progressText and e.resetText then
            detail = e.name .. " (" .. e.progressText .. " · " .. e.resetText .. ")"
        elseif e.progressText then
            detail = e.name .. " (" .. e.progressText .. ")"
        elseif e.resetText then
            detail = e.name .. " (" .. e.resetText .. ")"
        end
        summaryText = Text.Get("prePullLockoutOne", detail)
    else
        local e = entries[1]
        local head = e.progressText and (e.name .. " (" .. e.progressText .. ")") or e.name
        summaryText = Text.Get("prePullLockoutMany", head, count - 1)
    end

    return {
        entries = entries,
        count = count,
        raidCount = raidCount,
        summaryText = summaryText,
    }
end

function ReadinessWindow.CollectAttunements(bagCounts)
    local bags = type(bagCounts) == "table" and bagCounts or ppBagItemCounts()
    local keyring = ppKeyringItemCounts()
    local raids, keys = {}, {}
    local raidsDone, keysDone = 0, 0

    for i = 1, #ATTUNEMENT_DEFS do
        local def = ATTUNEMENT_DEFS[i]
        local questDone = false
        if def.quests then
            for q = 1, #def.quests do
                if ppQuestCompleted(def.quests[q]) then
                    questDone = true
                    break
                end
            end
        end
        local itemCount = 0
        local primaryItem = def.items and def.items[1] or nil
        if def.items then
            for k = 1, #def.items do
                itemCount = itemCount + ppKeyItemCount(bags, keyring, def.items[k])
            end
        end
        local done = questDone or (itemCount > 0)
        local inBank = false
        if not done and def.items then
            for k = 1, #def.items do
                if ppBankKeyItemCount(def.items[k]) > 0 then
                    inBank = true
                    break
                end
            end
        end
        local rec = {
            key = def.key,
            group = def.group,
            name = ppInstanceName(def),
            done = done,
            questDone = questDone,
            itemCount = itemCount,
            inBank = inBank,
            itemID = primaryItem,
        }
        if def.group == "raid" then
            raids[#raids + 1] = rec
            if done then raidsDone = raidsDone + 1 end
        else
            keys[#keys + 1] = rec
            if done then keysDone = keysDone + 1 end
        end
    end

    local raidsTotal, keysTotal = #raids, #keys
    local totalDone = raidsDone + keysDone
    local totalCount = raidsTotal + keysTotal
    local summaryText
    if raidsDone == raidsTotal and raidsTotal > 0 then
        summaryText = Text.Get("prePullAttuneRaidsDone", raidsDone, raidsTotal, keysDone, keysTotal)
    else
        summaryText = Text.Get("prePullAttuneSummary", raidsDone, raidsTotal, keysDone, keysTotal)
    end

    return {
        raids = raids,
        keys = keys,
        raidsDone = raidsDone,
        raidsTotal = raidsTotal,
        keysDone = keysDone,
        keysTotal = keysTotal,
        totalDone = totalDone,
        totalCount = totalCount,
        summaryText = summaryText,
    }
end

function ReadinessWindow.HasQuestProgress()
    local q = rawget(_G, "BayzUI_Quest")
    if type(q) == "table" and type(rawget(q, "OpenProgress")) == "function" then return true end
    return type(ppApi("SlashCmdList", "BAYZUIQUEST")) == "function"
end

function ReadinessWindow.OpenQuestProgress()
    local q = rawget(_G, "BayzUI_Quest")
    local openFn = type(q) == "table" and rawget(q, "OpenProgress") or nil
    if type(openFn) == "function" then
        local ok = pcall(openFn)
        if ok then return true, Text.Get("prePullOpenedQuest") end
    end
    local slash = ppApi("SlashCmdList", "BAYZUIQUEST")
    if type(slash) == "function" then
        local ok = pcall(slash, "progress")
        if ok then return true, Text.Get("prePullOpenedQuest") end
    end
    return false, Text.Get("prePullNoQuest")
end

function ReadinessWindow.HasDungeonGuide()
    local dg = rawget(_G, "BayzUI_DungeonGuide")
    if type(dg) == "table" and (type(rawget(dg, "ShowMap")) == "function" or type(rawget(dg, "ToggleMap")) == "function") then
        return true
    end
    return type(ppApi("SlashCmdList", "BAYZUIDUNGEONGUIDE")) == "function"
end

function ReadinessWindow.OpenDungeonGuide()
    local dg = rawget(_G, "BayzUI_DungeonGuide")
    if type(dg) == "table" then
        local showFn = rawget(dg, "ShowMap")
        if type(showFn) == "function" and pcall(showFn) then
            return true, Text.Get("prePullOpenedDungeonGuide")
        end
        local toggleFn = rawget(dg, "ToggleMap")
        if type(toggleFn) == "function" and pcall(toggleFn) then
            return true, Text.Get("prePullOpenedDungeonGuide")
        end
    end
    local slash = ppApi("SlashCmdList", "BAYZUIDUNGEONGUIDE")
    if type(slash) == "function" then
        local ok = pcall(slash, "")
        if ok then return true, Text.Get("prePullOpenedDungeonGuide") end
    end
    return false, Text.Get("prePullNoDungeonGuide")
end

local function ppBagCountFor(bagCounts, itemID)
    local n = bagCounts[itemID]
    if n and n > 0 then return n end
    local ci = rawget(_G, "C_Item")
    if type(ci) == "table" and type(ci.GetItemCount) == "function" then
        local ok, c = pcall(ci.GetItemCount, itemID, false)
        local num = ok and ppNum(c) or 0
        if num > 0 then return num end
    end
    return 0
end

local function ppAltBankCount(itemID, localBagCount)
    local bagsAPI = rawget(_G, "BayzUI_BagsAPI")
    if type(bagsAPI) ~= "table" or type(bagsAPI.GetTotalItemCount) ~= "function" then
        return 0, nil
    end
    local ok, r1, r2, r3, r4 = pcall(bagsAPI.GetTotalItemCount, itemID)
    if not ok or ppSecret(r1) then return 0, nil end
    if type(r1) == "table" then
        local total = ppNum(r1.total) or 0
        local bank = ppNum(r1.bank) or 0
        local alts = ppNum(r1.alts) or ppNum(r1.other) or 0
        local bags = ppNum(r1.bags)
        local remote = (bank + alts > 0) and (bank + alts) or max(0, total - (bags or localBagCount or 0))
        return remote, r1.holders
    end
    local total = ppNum(r1) or 0
    local bags = ppNum(r2)
    local bank = ppNum(r3) or 0
    local alts = ppNum(r4) or 0
    if bank + alts > 0 then
        return bank + alts, nil
    end
    return max(0, total - (bags or localBagCount or 0)), nil
end

local function ppFreeBagSlots()
    local bagsAPI = rawget(_G, "BayzUI_BagsAPI")
    if type(bagsAPI) == "table" and type(bagsAPI.GetBagFreeSlots) == "function" then
        local ok, free = pcall(bagsAPI.GetBagFreeSlots)
        local n = ok and ppNum(free) or nil
        if n ~= nil then return max(0, floor(n)) end
    end
    local cc = rawget(_G, "C_Container")
    local freeFn = type(cc) == "table" and cc.GetContainerNumFreeSlots or rawget(_G, "GetContainerNumFreeSlots")
    if type(freeFn) ~= "function" then return nil end
    local total = 0
    for bag = 0, 4 do
        local ok, free, bagType = pcall(freeFn, bag)
        local n = ok and ppNum(free) or nil
        local bt = ok and ppNum(bagType) or 0
        if n and (bt == 0 or bt == nil) then
            total = total + max(0, floor(n))
        end
    end
    return total
end

local function ppLowestDurability()
    local fn = rawget(_G, "GetInventoryItemDurability")
    if type(fn) ~= "function" then return 100, 0 end
    local lowest, lowCount = 100, 0
    for i = 1, #DURABILITY_SLOTS do
        local ok, cur, mx = pcall(fn, DURABILITY_SLOTS[i])
        cur = ok and ppNum(cur) or nil
        mx = ok and ppNum(mx) or nil
        if cur and mx and mx > 0 then
            local pct = floor(cur / mx * 100 + 0.5)
            if pct < lowest then lowest = pct end
            if pct < 60 then lowCount = lowCount + 1 end
        end
    end
    return lowest, lowCount
end

local function ppRecommendedEnchant(slotID)
    local bg = rawget(_G, "BayzUI_BestGear")
    if type(bg) ~= "table" or type(bg.GetRecommendedEnchant) ~= "function" then return nil end
    local ok, rec = pcall(bg.GetRecommendedEnchant, slotID)
    if not ok or ppSecret(rec) then return nil end
    if type(rec) == "string" and rec ~= "" then return rec end
    if type(rec) == "table" then
        return ppStr(rec.name) or ppStr(rec.enchant) or ppStr(rec.label)
    end
    return nil
end

local function ppClassProfile()
    local cls = Game and Game.Class and Game.Class("player") or nil
    if cls and CASTER_CLASSES[cls] then return "caster", cls end
    if cls and HEALER_CLASSES[cls] then return "healer", cls end
    return "physical", cls
end

function ReadinessWindow.RunPrePullAudit()
    local now = GetTime()
    local inCombat = Core.InCombat()
    local profile, cls = ppClassProfile()
    local bagCounts = ppBagItemCounts()

    -- 1. Durability
    local lowestDur, lowDurCount = ppLowestDurability()
    local durOk = lowestDur >= 60

    -- 2. Bag Space
    local freeSlots = ppFreeBagSlots()
    local bagOk = (freeSlots == nil) or (freeSlots >= 6)

    -- 3. Consumables (Food, Flask/Elixir, Weapon Oil)
    local hasFood, hasFlask, hasElixir = nil, nil, nil
    if not inCombat and GameInspect and GameInspect.Lasting then
        local f, fl = GameInspect.Lasting("player", Readiness.FOOD, Readiness.FLASK, now)
        hasFood, hasFlask = f == true, fl == true
    end
    local raidBuffCount = 0
    local foundBuffs = nil
    if not inCombat and GameInspect and GameInspect.InspectBuffGroups then
        local groups = {
            elixir = Readiness.ELIXIR,
            fort = Readiness.CLASS_BUFFS.fort,
            int = Readiness.CLASS_BUFFS.int,
            motw = Readiness.CLASS_BUFFS.motw,
            paladin = Readiness.CLASS_BUFFS.paladin,
            spirit = Readiness.CLASS_BUFFS.spirit,
        }
        local selfSpec = cls and SELF_BUFF_SPELLS[cls]
        if selfSpec and selfSpec.ids then groups.selfBuff = selfSpec.ids end
        foundBuffs = GameInspect.InspectBuffGroups("player", groups, now)
        if type(foundBuffs) == "table" then
            hasElixir = foundBuffs.elixir ~= nil
            for _, k in ipairs({ "fort", "int", "motw", "paladin", "spirit" }) do
                if foundBuffs[k] ~= nil then raidBuffCount = raidBuffCount + 1 end
            end
        end
    end
    local hasWeaponOil = false
    local oilSecret = false
    local weFn = rawget(_G, "GetWeaponEnchantInfo")
    if type(weFn) == "function" then
        local ok, mh, _, _, _, oh = pcall(weFn)
        if not ok then
            oilSecret = true
        elseif ppSecret(mh) or ppSecret(oh) then
            oilSecret = true
        elseif mh or oh then
            hasWeaponOil = true
        end
    else
        oilSecret = true
    end

    local missingConsumables = {}
    local function auditConsumable(cat, active, unknown)
        local list = (CONSUMABLE_CATALOG[cat][profile] or CONSUMABLE_CATALOG[cat].physical)
        if active then
            return { category = cat, ok = true, state = "active" }
        end
        if unknown then
            return { category = cat, ok = true, neutral = true, state = "combat_unknown" }
        end
        for i = 1, #list do
            local id = list[i]
            local inBag = ppBagCountFor(bagCounts, id)
            if inBag > 0 then
                return {
                    category = cat, ok = false, state = "in_bags",
                    itemID = id, itemName = ppItemName(id), bagCount = inBag,
                }
            end
        end
        for i = 1, #list do
            local id = list[i]
            local remoteCount, holders = ppAltBankCount(id, 0)
            if remoteCount > 0 then
                return {
                    category = cat, ok = false, state = "elsewhere",
                    itemID = id, itemName = ppItemName(id), altCount = remoteCount, holders = holders,
                }
            end
        end
        local primaryID = list[1]
        local primaryName = ppItemName(primaryID)
        missingConsumables[#missingConsumables + 1] = {
            itemID = primaryID, count = 1, name = primaryName, category = cat,
        }
        return {
            category = cat, ok = false, state = "missing",
            itemID = primaryID, itemName = primaryName, bagCount = 0, altCount = 0,
        }
    end

    local foodUnknown = inCombat or hasFood == nil
    local flaskUnknown = inCombat or (hasFlask == nil and hasElixir == nil)
    local oilUnknown = oilSecret or (inCombat and not hasWeaponOil)
    local foodAudit = auditConsumable("food", hasFood == true, foodUnknown)
    local flaskAudit = auditConsumable("flask", hasFlask == true or hasElixir == true, flaskUnknown)
    local oilAudit = auditConsumable("oil", hasWeaponOil == true, oilUnknown)

    -- 4. Enchants (+ BayzUI_BestGear.GetRecommendedEnchant)
    local enchWorn, enchDone = 0, 0
    local missingEnchants = {}
    if GameInspect and GameInspect.Slot then
        for i = 1, #SLOTS do
            local slotID, slotKey = SLOTS[i][1], SLOTS[i][2]
            local st = GameInspect.Slot("player", slotID, true)
            if st == "enchanted" then
                enchWorn, enchDone = enchWorn + 1, enchDone + 1
            elseif st == "bare" then
                enchWorn = enchWorn + 1
                missingEnchants[#missingEnchants + 1] = {
                    slotID = slotID,
                    slotKey = slotKey,
                    slotName = Text.Get(slotKey),
                    recommended = ppRecommendedEnchant(slotID),
                }
            end
        end
    end
    local enchOk = (#missingEnchants == 0)

    -- 5. Class Buffs (+ BayzUI_BuffDispel cooperation)
    local missingBuffNames = {}
    local isKo = (Text.Language and Text.Language() == "koKR")
    local bd = rawget(_G, "BayzUI_BuffDispel")
    if type(bd) == "table" and type(bd.GetMissingSelfBuffs) == "function" then
        local ok, list = pcall(bd.GetMissingSelfBuffs)
        if ok and type(list) == "table" then
            for i = 1, #list do
                local n = ppStr(list[i])
                if n then missingBuffNames[#missingBuffNames + 1] = n end
            end
        end
    end
    if #missingBuffNames == 0 and not inCombat and type(foundBuffs) == "table" then
        local selfSpec = cls and SELF_BUFF_SPELLS[cls]
        if selfSpec and foundBuffs.selfBuff == nil then
            missingBuffNames[#missingBuffNames + 1] = isKo and selfSpec.label[1] or selfSpec.label[2]
        end
    end
    local buffOk = (#missingBuffNames == 0)

    local issues = 0
    if not durOk then issues = issues + 1 end
    if not bagOk then issues = issues + 1 end
    if not foodAudit.ok then issues = issues + 1 end
    if not flaskAudit.ok then issues = issues + 1 end
    if not oilAudit.ok then issues = issues + 1 end
    if not enchOk then issues = issues + 1 end
    if not buffOk then issues = issues + 1 end

    local lockouts = ReadinessWindow.CollectLockouts()
    local attunements = ReadinessWindow.CollectAttunements(bagCounts)

    return {
        inCombat = inCombat,
        issues = issues,
        durability = { ok = durOk, lowest = lowestDur, lowCount = lowDurCount },
        bags = { ok = bagOk, free = freeSlots },
        food = foodAudit,
        flask = flaskAudit,
        oil = oilAudit,
        enchants = { ok = enchOk, done = enchDone, worn = enchWorn, missing = missingEnchants },
        classBuffs = { ok = buffOk, raidCount = raidBuffCount, missing = missingBuffNames },
        missingConsumables = missingConsumables,
        lockouts = lockouts,
        attunements = attunements,
    }
end

local secureUseButtons = {}
local PREPULL_NAME = "BayzUIUF_PrePullPanel"

local function acquireSecureUseButton(index)
    if secureUseButtons[index] then return secureUseButtons[index] end
    if Core.InCombat() then return nil end
    local btn = CreateFrame("Button", "BayzUIUF_PrePullUse" .. index, UIParent, "SecureActionButtonTemplate")
    btn:Hide()
    btn:SetSize(48, 20)
    btn:SetFrameStrata("DIALOG")
    if btn.RegisterForClicks then btn:RegisterForClicks("LeftButtonUp") end
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(btn)
    bg:SetColorTexture(0.11, 0.25, 0.19, 0.96)
    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(btn)
    hl:SetColorTexture(1, 1, 1, 0.16)
    btn.label = Widgets.Label(btn, Text.Get("prePullUse"), "body")
    btn.label:SetPoint("CENTER", btn, "CENTER", 0, 0)
    btn.label:SetJustifyH("CENTER")
    btn.label:SetTextColor(1, 1, 1)
    secureUseButtons[index] = btn
    return btn
end

-- 보안 버튼이 줄에 붙어 있으면 창도 보호되어 전투 중 닫기가 막힌다. 전투가 시작되면 떼고, 끝나면 다시 붙인다.
local useButtonsReleased, useButtonsWatched = false, false
local function dropSecureUseButton(btn)
    local unregDriver = rawget(_G, "UnregisterStateDriver")
    if type(unregDriver) == "function" then pcall(unregDriver, btn, "visibility") end
    btn:Hide()
    btn:ClearAllPoints()
end

local function watchSecureUseButtons()
    if useButtonsWatched then return end
    useButtonsWatched = true
    Core.On("PLAYER_REGEN_DISABLED", function()
        if InCombatLockdown() then return end
        useButtonsReleased = true
        for _, btn in pairs(secureUseButtons) do dropSecureUseButton(btn) end
    end)
    Core.On("PLAYER_REGEN_ENABLED", function()
        useButtonsReleased = false
        syncSecureButtons()
    end)
end

syncSecureButtons = function()
    if useButtonsReleased then return end
    if Core.InCombat() then
        Core.AfterCombat("BayzUIUF.prepull.secure", syncSecureButtons)
        return
    end
    local regDriver = rawget(_G, "RegisterStateDriver")
    local shown = prePullPanel ~= nil and prePullPanel:IsShown()
    local slots = shown and lastAudit and {
        { row = prePullPanel.rows[3], data = lastAudit.food },
        { row = prePullPanel.rows[4], data = lastAudit.flask },
        { row = prePullPanel.rows[5], data = lastAudit.oil },
    } or nil
    for i = 1, 3 do
        local entry = slots and slots[i]
        local usable = entry and entry.data and entry.data.state == "in_bags" and entry.data.itemID
        local btn = secureUseButtons[i]
        if usable then
            btn = btn or acquireSecureUseButton(i)
            if btn then
                watchSecureUseButtons()
                btn:SetAttribute("type", "item")
                btn:SetAttribute("item", "item:" .. tostring(entry.data.itemID))
                btn:ClearAllPoints()
                btn:SetPoint("RIGHT", entry.row.frame, "RIGHT", -4, 0)
                btn:SetFrameLevel(prePullPanel:GetFrameLevel() + 10)
                if btn.label then btn.label:SetText(Text.Get("prePullUse")) end
                if type(regDriver) == "function" then pcall(regDriver, btn, "visibility", "[combat] hide; show") end
                btn:Show()
            end
        elseif btn then
            dropSecureUseButton(btn)
        end
    end
end

function ReadinessWindow.PushMissingToCart()
    local audit = lastAudit or ReadinessWindow.RunPrePullAudit()
    local list = audit and audit.missingConsumables or {}
    if #list == 0 then
        return false, 0, Text.Get("prePullCartNone")
    end
    local bagsAPI = rawget(_G, "BayzUI_BagsAPI")
    if type(bagsAPI) == "table" and type(bagsAPI.AddToAuctionCart) == "function" then
        local ok = pcall(bagsAPI.AddToAuctionCart, list)
        if ok then
            return true, #list, Text.Get("prePullCartAdded", #list)
        end
    end
    return false, #list, Text.Get("prePullCartNoBags")
end

local function prePullRowTip(rowFrame)
    local kind = rowFrame.ppKind
    local a = lastAudit
    if not a or not GameTooltip then return end
    local setLit = type(rowFrame) == "table" and rawget(rowFrame, "SetLit") or nil
    if type(setLit) == "function" then setLit(rowFrame, true) end
    GameTooltip:SetOwner(rowFrame, "ANCHOR_RIGHT")
    if kind == "lockouts" then
        local lo = a.lockouts or ReadinessWindow.CollectLockouts()
        GameTooltip:SetText(Text.Get("prePullLockoutTitle"))
        if not lo.entries or #lo.entries == 0 then
            GameTooltip:AddLine(Text.Get("prePullLockoutNoneTip"), COLORS.yes[1], COLORS.yes[2], COLORS.yes[3], true)
        else
            for i = 1, #lo.entries do
                local e = lo.entries[i]
                local left = e.name
                if e.extended then
                    left = left .. " (" .. Text.Get("prePullLockoutExt") .. ")"
                end
                local right
                if e.progressText and e.resetText then
                    right = e.progressText .. " · " .. e.resetText
                elseif e.progressText then
                    right = e.progressText
                elseif e.resetText then
                    right = e.resetText
                else
                    right = Text.Get("prePullLockoutLocked")
                end
                local lr, lg, lb = 0.72, 0.85, 0.96
                if e.isRaid then lr, lg, lb = PALETTE.accent[1], PALETTE.accent[2], PALETTE.accent[3] end
                local cleared = e.numEncounters and e.numEncounters > 0 and e.encounterProgress and e.encounterProgress >= e.numEncounters
                local rc = cleared and COLORS.yes or COLORS.partial
                GameTooltip:AddDoubleLine(left, right, lr, lg, lb, rc[1], rc[2], rc[3])
            end
        end
    elseif kind == "attunements" then
        local at = a.attunements or ReadinessWindow.CollectAttunements()
        GameTooltip:SetText(Text.Get("prePullAttuneTitle"))
        GameTooltip:AddLine(Text.Get("prePullAttuneRaidsHead"), PALETTE.accent[1], PALETTE.accent[2], PALETTE.accent[3])
        for i = 1, #at.raids do
            local r = at.raids[i]
            local status, col
            if r.done then
                status, col = Text.Get("prePullAttuneDone"), COLORS.yes
            elseif r.inBank then
                status, col = Text.Get("prePullAttuneInBank"), COLORS.elixir
            else
                status, col = Text.Get("prePullAttuneIncomplete"), COLORS.no
            end
            local lr, lg, lb = r.done and 1 or 0.78, r.done and 1 or 0.82, r.done and 1 or 0.86
            GameTooltip:AddDoubleLine(r.name, status, lr, lg, lb, col[1], col[2], col[3])
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(Text.Get("prePullAttuneKeysHead"), PALETTE.accent[1], PALETTE.accent[2], PALETTE.accent[3])
        for i = 1, #at.keys do
            local k = at.keys[i]
            local status, col
            if k.done then
                status, col = Text.Get("prePullKeyOwned"), COLORS.yes
            elseif k.inBank then
                status, col = Text.Get("prePullAttuneInBank"), COLORS.elixir
            else
                status, col = Text.Get("prePullKeyMissing"), COLORS.no
            end
            local lr, lg, lb = k.done and 1 or 0.78, k.done and 1 or 0.82, k.done and 1 or 0.86
            GameTooltip:AddDoubleLine(k.name, status, lr, lg, lb, col[1], col[2], col[3])
        end
    elseif kind == "enchants" then
        GameTooltip:SetText(Text.Get("prePullEnchants"))
        if #a.enchants.missing == 0 then
            GameTooltip:AddLine(Text.Get("readyAllEnchanted"), 0.51, 0.88, 0.59, true)
        else
            for i = 1, #a.enchants.missing do
                local m = a.enchants.missing[i]
                local right = m.recommended or Text.Get("readyNo")
                GameTooltip:AddDoubleLine(m.slotName, right, 0.99, 0.59, 0.49, 1, 0.88, 0.42)
            end
        end
    elseif kind == "food" or kind == "flask" or kind == "oil" then
        local d = a[kind]
        GameTooltip:SetText(Text.Get(rowFrame.ppTitleKey))
        if d.itemName then GameTooltip:AddLine(d.itemName, 1, 1, 1) end
        if d.state == "elsewhere" and d.altCount then
            GameTooltip:AddLine(Text.Get("prePullAltStock", d.altCount), 0.46, 0.84, 0.96, true)
            if type(d.holders) == "table" then
                local Privacy = ns.Privacy
                for who, cnt in pairs(d.holders) do
                    local holderName = tostring(who)
                    if Privacy and Privacy.TransformPrimary then
                        local maskedWho, ch = Privacy.TransformPrimary(nil, holderName, "meters", false)
                        if ch then holderName = (maskedWho and maskedWho ~= "") and maskedWho or "-" end
                    end
                    GameTooltip:AddDoubleLine(holderName, tostring(cnt), 0.72, 0.85, 0.96, 1, 1, 1)
                end
            end
        elseif d.state == "in_bags" then
            GameTooltip:AddLine(Text.Get("prePullInBag", d.bagCount or 1), 0.98, 0.80, 0.44, true)
        elseif d.state == "active" then
            GameTooltip:AddLine(Text.Get("prePullActive"), COLORS.yes[1], COLORS.yes[2], COLORS.yes[3], true)
        elseif d.state == "combat_unknown" then
            GameTooltip:AddLine(Text.Get("prePullCombatUnknown"), COLORS.unknown[1], COLORS.unknown[2], COLORS.unknown[3], true)
        else
            GameTooltip:AddLine(Text.Get("prePullMissing"), COLORS.no[1], COLORS.no[2], COLORS.no[3], true)
        end
    else
        GameTooltip:SetText(Text.Get(rowFrame.ppTitleKey))
    end
    Widgets.TipName(GameTooltip)
end

local function prePullBridgeTip(btn)
    if not GameTooltip then return end
    GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
    if btn.ppBridge == "quest" then
        GameTooltip:SetText(Text.Get("prePullQuestBtn"))
        GameTooltip:AddLine(Text.Get("prePullQuestTip"), 1, 1, 1, true)
        if not ReadinessWindow.HasQuestProgress() then
            GameTooltip:AddLine(Text.Get("prePullNoQuest"), COLORS.partial[1], COLORS.partial[2], COLORS.partial[3], true)
        end
    elseif btn.ppBridge == "dungeon" then
        GameTooltip:SetText(Text.Get("prePullDungeonBtn"))
        GameTooltip:AddLine(Text.Get("prePullDungeonTip"), 1, 1, 1, true)
        if not ReadinessWindow.HasDungeonGuide() then
            GameTooltip:AddLine(Text.Get("prePullNoDungeonGuide"), COLORS.partial[1], COLORS.partial[2], COLORS.partial[3], true)
        end
    end
    Widgets.TipName(GameTooltip)
end

local function prePullRowUntip(rowFrame)
    local setLit = type(rowFrame) == "table" and rawget(rowFrame, "SetLit") or nil
    if type(setLit) == "function" then setLit(rowFrame, false) end
    if GameTooltip and GameTooltip:IsOwned(rowFrame) then GameTooltip:Hide() end
end

local PREPULL_WIDTH = 404
local PREPULL_INNER_W = PREPULL_WIDTH - 24
local PREPULL_ROW_TOP = 68
local PREPULL_ROW_STEP = 28
local PREPULL_SUMMARY_GAP = 8
local PREPULL_SUMMARY_H = 60
local PREPULL_BRIDGE_W = 96
local PREPULL_BRIDGE_H = 20
local PREPULL_FOOTER_H = 68

local PREPULL_ROW_DEFS = {
    { key = "durability", title = "prePullDurability" },
    { key = "bags",       title = "prePullBags" },
    { key = "food",       title = "prePullFood" },
    { key = "flask",      title = "prePullFlask" },
    { key = "oil",        title = "prePullOil" },
    { key = "enchants",   title = "prePullEnchants" },
    { key = "classBuffs", title = "prePullClassBuffs" },
}

local function prePullPanelHeight()
    return PREPULL_ROW_TOP + (#PREPULL_ROW_DEFS * PREPULL_ROW_STEP)
        + PREPULL_SUMMARY_GAP + PREPULL_SUMMARY_H + PREPULL_FOOTER_H
end

local lastRaidInfoAt = -100
local function requestRaidInfoSafe(force)
    if Core.InCombat() then return end
    local now = GetTime() or 0
    if not force and (now - lastRaidInfoAt) < 15 then return end
    local fn = ppApi("RequestRaidInfo")
    if type(fn) == "function" then
        lastRaidInfoAt = now
        pcall(fn)
    end
end

refreshPrePull = function()
    if not prePullPanel or not prePullPanel:IsShown() then return end
    local a = ReadinessWindow.RunPrePullAudit()
    lastAudit = a

    prePullPanel.header.title:SetText(Text.Get("prePullTitle"))
    if a.issues == 0 then
        prePullPanel.header.subtitle:SetText(Text.Get("prePullAllGood"))
        prePullPanel.header.subtitle:SetTextColor(0.51, 0.88, 0.59)
    else
        prePullPanel.header.subtitle:SetText(Text.Get("prePullNeedCheck", a.issues))
        prePullPanel.header.subtitle:SetTextColor(0.98, 0.80, 0.44)
    end

    local function setRow(idx, ok, statusText, color, reserveBtn, dotColor)
        local r = prePullPanel.rows[idx]
        Core.Fit(r.name, Text.Get(PREPULL_ROW_DEFS[idx].title), 94, nil, SMALLEST)
        local dc = dotColor or (ok and COLORS.yes or color)
        r.dot:SetColorTexture(dc[1], dc[2], dc[3], 1)
        r.val:SetTextColor(color[1], color[2], color[3])
        Core.Fit(r.val, statusText, reserveBtn and 186 or 240, nil, SMALLEST)
    end

    setRow(1, a.durability.ok,
        a.durability.ok and format("%d%%", a.durability.lowest) or Text.Get("prePullRepair", a.durability.lowest),
        a.durability.ok and COLORS.yes or COLORS.no, false)

    local freeTxt = a.bags.free ~= nil and Text.Get(a.bags.ok and "prePullBagOk" or "prePullBagLow", a.bags.free) or Text.Get("readyUnknown")
    setRow(2, a.bags.ok, freeTxt, a.bags.ok and COLORS.yes or COLORS.no, false)

    local function drawConsumableRow(idx, d)
        local txt, col, hasBtn, dotCol = "", COLORS.no, false, nil
        if d.state == "active" then
            txt, col = Text.Get("prePullActive"), COLORS.yes
        elseif d.state == "combat_unknown" then
            txt, col, dotCol = Text.Get("prePullCombatUnknown"), COLORS.unknown, COLORS.unknown
        elseif d.state == "in_bags" then
            txt = Text.Get("prePullInBag", d.bagCount or 1)
            if a.inCombat then txt = txt .. " (" .. Text.Get("prePullCombat") .. ")" end
            col = COLORS.partial
            hasBtn = not a.inCombat
        elseif d.state == "elsewhere" then
            txt, col = Text.Get("prePullAltStock", d.altCount or 1), COLORS.elixir
        else
            txt, col = Text.Get("prePullMissing"), COLORS.no
        end
        setRow(idx, d.ok, txt, col, hasBtn, dotCol)
    end
    drawConsumableRow(3, a.food)
    drawConsumableRow(4, a.flask)
    drawConsumableRow(5, a.oil)

    local enchTxt
    if a.enchants.ok then
        enchTxt = Text.Get("prePullAllEnch", a.enchants.done, a.enchants.worn)
    else
        local first = a.enchants.missing[1]
        enchTxt = Text.Get("prePullMissEnch", #a.enchants.missing)
        if first and first.recommended then
            enchTxt = enchTxt .. " · " .. first.slotName .. ": " .. first.recommended
        elseif first then
            enchTxt = enchTxt .. " (" .. first.slotName .. ")"
        end
    end
    setRow(6, a.enchants.ok, enchTxt, a.enchants.ok and COLORS.yes or COLORS.no, false)

    local buffTxt = a.classBuffs.ok
        and Text.Get("prePullBuffOk", a.classBuffs.raidCount)
        or Text.Get("prePullBuffMiss", concat(a.classBuffs.missing, ", "))
    setRow(7, a.classBuffs.ok, buffTxt, a.classBuffs.ok and COLORS.yes or COLORS.partial, false)

    local lo = a.lockouts
    if prePullPanel.lockoutRow and lo then
        local loCol = lo.count == 0 and COLORS.yes or COLORS.partial
        prePullPanel.lockoutRow.dot:SetColorTexture(loCol[1], loCol[2], loCol[3], 1)
        prePullPanel.lockoutRow.val:SetTextColor(loCol[1], loCol[2], loCol[3])
        Core.Fit(prePullPanel.lockoutRow.val, lo.summaryText, PREPULL_INNER_W - PREPULL_BRIDGE_W - 30, nil, SMALLEST)
    end

    local at = a.attunements
    if prePullPanel.attuneRow and at then
        local atCol
        if at.totalDone == 0 then
            atCol = COLORS.unknown
        elseif at.raidsDone == at.raidsTotal and at.keysDone == at.keysTotal then
            atCol = COLORS.yes
        else
            atCol = COLORS.partial
        end
        prePullPanel.attuneRow.dot:SetColorTexture(atCol[1], atCol[2], atCol[3], 1)
        prePullPanel.attuneRow.val:SetTextColor(atCol[1], atCol[2], atCol[3])
        Core.Fit(prePullPanel.attuneRow.val, at.summaryText, PREPULL_INNER_W - PREPULL_BRIDGE_W - 30, nil, SMALLEST)
    end

    if prePullPanel.dgBtn then
        prePullPanel.dgBtn:SetLabel(Text.Get("prePullDungeonBtn"))
        prePullPanel.dgBtn:SetAlpha(ReadinessWindow.HasDungeonGuide() and 1 or 0.65)
    end
    if prePullPanel.questBtn then
        prePullPanel.questBtn:SetLabel(Text.Get("prePullQuestBtn"))
        prePullPanel.questBtn:SetAlpha(ReadinessWindow.HasQuestProgress() and 1 or 0.65)
    end

    local missCount = #a.missingConsumables
    if missCount > 0 and not a.inCombat then
        prePullPanel.cartBtn:SetLabel(Text.Get("prePullCartBtn", missCount))
        prePullPanel.cartBtn:SetUsable(true)
    else
        prePullPanel.cartBtn:SetLabel(Text.Get(a.inCombat and "prePullCombatUnknown" or "prePullCartNone"))
        prePullPanel.cartBtn:SetUsable(false)
    end
    if prePullPanel.refreshBtn then prePullPanel.refreshBtn:SetLabel(Text.Get("prePullRefresh")) end

    if GameTooltip then
        if prePullPanel.lockoutRow and GameTooltip:IsOwned(prePullPanel.lockoutRow.frame) then
            prePullRowTip(prePullPanel.lockoutRow.frame)
        elseif prePullPanel.attuneRow and GameTooltip:IsOwned(prePullPanel.attuneRow.frame) then
            prePullRowTip(prePullPanel.attuneRow.frame)
        elseif prePullPanel.dgBtn and GameTooltip:IsOwned(prePullPanel.dgBtn) then
            prePullBridgeTip(prePullPanel.dgBtn)
        elseif prePullPanel.questBtn and GameTooltip:IsOwned(prePullPanel.questBtn) then
            prePullBridgeTip(prePullPanel.questBtn)
        end
    end

    syncSecureButtons()
end

relabelPrePull = function()
    if prePullPanel and prePullPanel:IsShown() then
        refreshPrePull()
    end
end

local prePullWatching = false
local function onPrePullEvent()
    if prePullPanel and prePullPanel:IsShown() then refreshPrePull() end
end
local PREPULL_EVENTS = {
    "BAG_UPDATE_DELAYED", "UPDATE_INVENTORY_DURABILITY", "PLAYER_EQUIPMENT_CHANGED",
    "PLAYER_REGEN_ENABLED", "UPDATE_INSTANCE_INFO", "QUEST_TURNED_IN",
}

local function watchPrePull(on)
    on = on and true or false
    if on == prePullWatching then return end
    prePullWatching = on
    for i = 1, #PREPULL_EVENTS do
        if on then Core.On(PREPULL_EVENTS[i], onPrePullEvent) else Core.Off(PREPULL_EVENTS[i], onPrePullEvent) end
    end
end

local function buildPrePullPanel()
    if prePullPanel then return prePullPanel end
    local p = CreateFrame("Frame", PREPULL_NAME, UIParent)
    p:Hide()
    p:SetSize(PREPULL_WIDTH, prePullPanelHeight())
    p:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    p:SetFrameStrata("DIALOG")
    p:SetClampedToScreen(true)
    p:EnableMouse(true)
    Widgets.Surface(p, "window")
    local look = rawget(_G, "BayzUILook")
    if type(look) == "table" and type(look.WindowRim) == "function" then look.WindowRim(p) end
    local special = rawget(_G, "UISpecialFrames")
    if type(special) == "table" then special[#special + 1] = PREPULL_NAME end
    local gp = rawget(_G, "BayzUI_GamePad")
    if type(gp) == "table" and type(rawget(gp, "RegisterWindow")) == "function" then gp.RegisterWindow(p, {}) end

    p.header = Widgets.Header(p, Text.Get("prePullTitle"), "", function()
        syncSecureButtons()
    end)
    p.close = Widgets.Close(p.header, function() ReadinessWindow.ClosePrePull() end)
    p.close:SetPoint("TOPRIGHT", p.header, "TOPRIGHT", -12, -12)
    p.refreshBtn = Widgets.Button(p.header, 64, 22, Text.Get("prePullRefresh"))
    p.refreshBtn:SetPoint("RIGHT", p.close, "LEFT", -6, 0)
    p.refreshBtn:SetScript("OnClick", function()
        requestRaidInfoSafe(true)
        refreshPrePull()
    end)

    p.rows = {}
    for i = 1, #PREPULL_ROW_DEFS do
        local def = PREPULL_ROW_DEFS[i]
        local rowFrame = Widgets.Row(p, PREPULL_INNER_W, 26)
        rowFrame:SetPoint("TOPLEFT", p, "TOPLEFT", 12, -PREPULL_ROW_TOP - (i - 1) * PREPULL_ROW_STEP)
        rowFrame.ppKind = def.key
        rowFrame.ppTitleKey = def.title
        rowFrame:EnableMouse(true)
        rowFrame:SetScript("OnEnter", prePullRowTip)
        rowFrame:SetScript("OnLeave", prePullRowUntip)
        rowFrame:SetScript("OnHide", prePullRowUntip)

        local bg = rowFrame:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(rowFrame)
        bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.04 or 0.02)

        local dot = rowFrame:CreateTexture(nil, "ARTWORK")
        dot:SetSize(6, 16)
        dot:SetPoint("LEFT", rowFrame, "LEFT", 4, 0)

        local name = Widgets.Label(rowFrame, Text.Get(def.title), "accent")
        name:SetPoint("LEFT", dot, "RIGHT", 8, 0)
        name:SetWidth(94)
        name:SetWordWrap(false)

        local val = Widgets.Label(rowFrame, "", "body")
        val:SetPoint("LEFT", name, "RIGHT", 6, 0)
        val:SetWordWrap(false)

        p.rows[i] = { frame = rowFrame, dot = dot, name = name, val = val }
    end

    local stripY = -(PREPULL_ROW_TOP + (#PREPULL_ROW_DEFS * PREPULL_ROW_STEP) + PREPULL_SUMMARY_GAP - 2)
    local strip = CreateFrame("Frame", nil, p)
    strip:SetSize(PREPULL_INNER_W, PREPULL_SUMMARY_H)
    strip:SetPoint("TOPLEFT", p, "TOPLEFT", 12, stripY)
    Widgets.Surface(strip, "card")
    p.summaryStrip = strip

    local function showStatusNote(ok, msg)
        p.statusNote:SetText(msg or "")
        if ok then
            p.statusNote:SetTextColor(COLORS.yes[1], COLORS.yes[2], COLORS.yes[3])
        else
            p.statusNote:SetTextColor(COLORS.partial[1], COLORS.partial[2], COLORS.partial[3])
        end
    end

    local function makeSummaryRow(yOffset, kind, bridgeKey, btnLabelKey, onBridge)
        local rowFrame = Widgets.Row(strip, PREPULL_INNER_W - 8, 24)
        rowFrame:SetPoint("TOPLEFT", strip, "TOPLEFT", 4, yOffset)
        rowFrame.ppKind = kind
        rowFrame:EnableMouse(true)
        rowFrame:SetScript("OnEnter", prePullRowTip)
        rowFrame:SetScript("OnLeave", prePullRowUntip)
        rowFrame:SetScript("OnHide", prePullRowUntip)

        local bg = rowFrame:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(rowFrame)
        bg:SetColorTexture(1, 1, 1, kind == "attunements" and 0.035 or 0.015)

        local dot = rowFrame:CreateTexture(nil, "ARTWORK")
        dot:SetSize(4, 14)
        dot:SetPoint("LEFT", rowFrame, "LEFT", 4, 0)

        local val = Widgets.Label(rowFrame, "", "body")
        val:SetPoint("LEFT", dot, "RIGHT", 7, 0)
        val:SetWordWrap(false)

        local btn = Widgets.Button(rowFrame, PREPULL_BRIDGE_W, PREPULL_BRIDGE_H, Text.Get(btnLabelKey))
        btn:SetPoint("RIGHT", rowFrame, "RIGHT", -2, 0)
        btn.ppBridge = bridgeKey
        btn:SetScript("OnClick", function()
            local ok, msg = onBridge()
            showStatusNote(ok, msg)
        end)
        btn:SetScript("OnEnter", prePullBridgeTip)
        btn:SetScript("OnLeave", prePullRowUntip)
        btn:SetScript("OnHide", prePullRowUntip)

        return { frame = rowFrame, dot = dot, val = val, btn = btn }, btn
    end

    p.lockoutRow, p.dgBtn = makeSummaryRow(-4, "lockouts", "dungeon", "prePullDungeonBtn", ReadinessWindow.OpenDungeonGuide)
    p.attuneRow, p.questBtn = makeSummaryRow(-32, "attunements", "quest", "prePullQuestBtn", ReadinessWindow.OpenQuestProgress)

    p.statusNote = Widgets.Label(p, "", "muted")
    p.statusNote:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 14, 46)
    p.statusNote:SetWidth(PREPULL_INNER_W - 4)
    p.statusNote:SetWordWrap(false)

    p.cartBtn = Widgets.Button(p, PREPULL_INNER_W, 26, Text.Get("prePullCartNone"))
    p.cartBtn:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 12, 12)
    p.cartBtn:SetScript("OnClick", function()
        local ok, _, msg = ReadinessWindow.PushMissingToCart()
        showStatusNote(ok, msg)
    end)

    p:HookScript("OnShow", function()
        watchPrePull(true)
        p.statusNote:SetText("")
        requestRaidInfoSafe(false)
        refreshPrePull()
    end)
    p:HookScript("OnHide", function()
        watchPrePull(false)
        syncSecureButtons()
    end)

    prePullPanel = p
    return p
end

function ReadinessWindow.IsPrePullOpen()
    return prePullPanel ~= nil and prePullPanel:IsShown()
end

function ReadinessWindow.OpenPrePull()
    local p = buildPrePullPanel()
    p:ClearAllPoints()
    if window and window:IsShown() then
        local right = window.GetRight and window:GetRight()
        local uiW = UIParent and UIParent.GetWidth and UIParent:GetWidth()
        local winScale = window.GetEffectiveScale and window:GetEffectiveScale()
        local uiScale = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()
        local pScale = p.GetEffectiveScale and p:GetEffectiveScale()
        local pW = p.GetWidth and p:GetWidth() or PREPULL_WIDTH
        local flipLeft = false
        if type(right) == "number" and not ppSecret(right)
            and type(uiW) == "number" and not ppSecret(uiW) and uiW > 0 then
            local ws = (type(winScale) == "number" and not ppSecret(winScale) and winScale > 0) and winScale or 1
            local us = (type(uiScale) == "number" and not ppSecret(uiScale) and uiScale > 0) and uiScale or 1
            local ps = (type(pScale) == "number" and not ppSecret(pScale) and pScale > 0) and pScale or us
            local pw = (type(pW) == "number" and not ppSecret(pW) and pW > 0) and pW or PREPULL_WIDTH
            if (right * (ws / us) + 6 + pw * (ps / us)) > (uiW - 12) then
                flipLeft = true
            end
        end
        if flipLeft then
            p:SetPoint("TOPRIGHT", window, "TOPLEFT", -6, 0)
        else
            p:SetPoint("TOPLEFT", window, "TOPRIGHT", 6, 0)
        end
    else
        p:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    end
    p:Show()
    refreshPrePull()
    return p
end

function ReadinessWindow.ClosePrePull()
    if prePullPanel then prePullPanel:Hide() end
end

function ReadinessWindow.TogglePrePull()
    if ReadinessWindow.IsPrePullOpen() then
        ReadinessWindow.ClosePrePull()
    else
        ReadinessWindow.OpenPrePull()
    end
end

local lastInstanceKey
local function onReadyCheckAutoPop()
    if Core.InCombat() then return end
    if Core.Option("readyAutoPopReadyCheck") ~= true then return end
    ReadinessWindow.OpenPrePull()
end

local function onInstanceAutoPop()
    if Core.InCombat() then return end
    if Core.Option("readyAutoPopInstance") ~= true then return end
    local fn = rawget(_G, "IsInInstance")
    if type(fn) ~= "function" then return end
    local ok, inInst, instType = pcall(fn)
    if not ok or ppSecret(inInst) or ppSecret(instType) then return end
    if inInst and (instType == "party" or instType == "raid") then
        local getInfo = rawget(_G, "GetInstanceInfo")
        local instName
        if type(getInfo) == "function" then
            local okI, n = pcall(getInfo)
            instName = okI and ppStr(n) or nil
        end
        local key = tostring(instType) .. ":" .. tostring(instName or "instance")
        if lastInstanceKey ~= key then
            lastInstanceKey = key
            ReadinessWindow.OpenPrePull()
        end
    else
        lastInstanceKey = nil
    end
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
    local Privacy = ns.Privacy
    if Privacy and Privacy.OnChange then
        Privacy.OnChange("ReadinessWindow", function()
            for i = 1, #lines do lines[i].text[1] = nil end
            refresh()
        end)
    end
    Core.On("READY_CHECK", onReadyCheckAutoPop)
    Core.On("PLAYER_ENTERING_WORLD", onInstanceAutoPop)
    Core.On("ZONE_CHANGED_NEW_AREA", onInstanceAutoPop)

    if Core.InCombat() then
        Core.AfterCombat("BayzUIUF.readiness.button", attach)
    else
        attach()
    end
end
