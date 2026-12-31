extends Node3D
## Горная долина — главная сцена-прототип (Фаза 1, Шаг 2).
##
## Здесь только «дирижёр»: пресет графики, суточный цикл (солнце и небо) и
## скрытый режим замера.
## Геометрию собирает ValleyBuilder, интерфейс — HUD/PauseMenu, игрок — Player.
##
## Суточный цикл: 18 реальных минут = 1 игровые сутки, то есть
## time_of_day += delta / 1080.0. 0.30 = 07:12, 0.5 = полдень, 0.75 = закат.
##
## Скрытый режим проверки:
##   godot --path <project> --rendering-driver opengl3 -- --smoke-test
## рендерит SMOKE_FRAMES кадров реальной долины с камеры игрока и проверяет
## бюджет HD 8670M: FPS >= 30, draw_calls <= 250, primitives < 30 000.
## Код возврата 0 — бюджет соблюдён, 2 — вылезли за бюджет.

const SMOKE_TEST_FLAG := "--smoke-test"
## Пресет для замеров без записи в user://settings.cfg:
##   godot ... -- --smoke-test --preset high   (или --preset=high)
## Так можно снять метрики любого пресета, не испортив настройки игрока.
const PRESET_FLAG := "--preset"
const SMOKE_FRAMES := 60
const WARMUP_FRAMES := 20

const DAY_LENGTH_SECONDS := 1080.0
const MORNING_TIME := 0.30

## Течение ручья: сдвиг UV в секунду. Одна текстура = 2 м мира, поэтому
## 0.34 ≈ 0.7 м/с — спокойная горная речка. Меняется только uv1_offset
## материала, геометрия не пересобирается: для GPU это бесплатно.
const WATER_FLOW_SPEED := 0.34

## Водяное колесо у мостика: узел строит ValleyBuilder, здесь только вращение
## вокруг его локальной оси Z (меш колеса лежит в плоскости XY).
## 0.45 рад/с — оборот за ~14 секунд: читается как настоящий водяной привод,
## но не мельтешит.
const WATER_WHEEL_SPEED := 0.45

const BUDGET_MIN_FPS := 30.0
const BUDGET_MAX_DRAW_CALLS := 250
const BUDGET_MAX_PRIMITIVES := 30000

## Периодичность пересчёта неба, тумана и света в окнах (сек). Цвета
## ProceduralSkyMaterial менялись каждый кадр, а вместе с ними движок заново
## перепекал radiance-карту неба (она же даёт ambient и отражения). На слабых
## картах это была основная причина «лаг даже на низких». Сутки длятся 1080
## секунд, поэтому 0.2 с не видно вообще.
const SKY_UPDATE_INTERVAL := 0.2

## Скрипт интерактивного колодца грузим явным preload, а не по глобальному
## имени: так Valley не зависит от кэша class_name (в чистом клоне .godot/ пуст).
const WellScript := preload("res://world/landmarks/well_interactable.gd")
## Почтовый ящик: модель строит ValleyBuilder, интерактив добавляем здесь.
const MailboxScript := preload("res://world/landmarks/mailbox_interactable.gd")
## Координаты совпадают с моделью ящика в ValleyBuilder (x=8.9, z=ROAD_Z-3.5).
const MAILBOX_POSITION := Vector3(8.9, 0.0, 55.5)
## Страница тетради на камне за задней стеной сарая (ValleyBuilder.SHED_CENTER =
## (11, 0, -12), задняя стена на z = -14.4). Точка на ровной земле в плоской зоне
## долины (terrain_height = 0), в 1.7 м за стеной, вне тропы и посадок травы.
const NotebookPageScript := preload("res://world/landmarks/notebook_page.gd")
const NOTEBOOK_PAGE_POSITION := Vector3(11.4, 0.0, -16.1)
## Парник теперь на лесопилке (SawmillZone, GREENHOUSE_POS): у дороги на въезде.
## Пахарь — станок у огорода (3 тира, покупаются в магазине города): западнее
## грядок, где раньше стоял парник.
const HarvesterPropScript := preload("res://world/landmarks/harvester_prop.gd")
const HARVESTER_POSITION := Vector3(-15.2, 0.0, 0.0)
## Конвейер за мастерской: лента вдоль +X, 8 м (14.6..22.6), z = 27.6 (на 1.5 м
## дальше задней стенки навеса, z = 26.1).
const ConveyorScript := preload("res://world/valley/conveyor.gd")
const CONVEYOR_POSITION := Vector3(14.6, 0.0, 27.6)
## Кат-сцены этапов долга 250k/500k (50k — лесопилка, 1M — финал в EndingUi).
const StoryCutscenesScript := preload("res://world/story_cutscenes.gd")
## Акт III–V (сюжет полностью): утепление мастерской, купец Лыков, редкие
## сборы Нины, колесо Матвея, своя лавка у дороги и визит кредитора.
const ColdPrepPropScript := preload("res://world/landmarks/cold_prep_prop.gd")
const COLD_PREP_POSITION := Vector3(8.0, 0.0, -8.8)
const MerchantNpcScript := preload("res://world/landmarks/merchant_npc.gd")
const MERCHANT_POSITION := Vector3(1.5, 0.0, 52.6)
const RareHerbPickupScript := preload("res://world/landmarks/rare_herb_pickup.gd")
const HERB_POSITIONS: Array[Vector3] = [
	Vector3(-13.5, 0.0, 6.8),
	Vector3(3.2, 0.0, -16.8),
	Vector3(27.5, 0.0, 6.0),
]
const WheelQuestPropScript := preload("res://world/landmarks/wheel_quest_prop.gd")
## Колесо Матвея стоит у юго-восточного угла мостика, прислонённое к перилам
## (вне настила, съездов и прибрежных валунов: они лежат на z ≤ −17.6).
const WHEEL_QUEST_POSITION := Vector3(2.15, 0.0, -16.65)
const RoadsideShopPropScript := preload("res://world/landmarks/roadside_shop_prop.gd")
const ROADSIDE_SHOP_POSITION := Vector3(36.0, 0.0, 53.0)
const CreditorVisitorScript := preload("res://world/landmarks/creditor_visitor.gd")
const CREDITOR_POSITION := Vector3(10.8, 0.0, 52.8)
## Лавка долины у дороги в город (mode "valley"): заказы соседей, лесные дары,
## настои и касса. Точка совпадает с ShopUi.SHOP_POINT — туда же подгоняют
## пикап для [R]-сдачи груза.
const ValleyShopScript := preload("res://world/landmarks/valley_shop.gd")
const VALLEY_SHOP_POSITION := Vector3(55.0, 0.0, 54.5)
## Деревянная тачка: раньше «handcart» был только невидимым баффом скорости в
## player.gd, и после крафта в долине ничего не появлялось. Модель строит сам
## узел, а здесь — только точка спавна у открытого входа в сарай (SHED_CENTER =
## 11, 0, -12; фронт на z = -9.5). Планировка проверена: в (10.2, -8.8) земля
## проседает под тропой к сараю (terrain_height -0.08 у одного колеса и 0.0 у
## другого), поэтому тачка стоит справа от тропы, где terrain_height = 0 по
## всему пятну. До передней стойки сарая (13.85, -9.65) ~0.3 м, бочки и ящик
## декора левее (x <= 9.3), тропа на x ~10.9, NPC далеко — ничего не задето.
const HandcartPropScript := preload("res://world/landmarks/handcart_prop.gd")
const HANDCART_PROP_POSITION := Vector3(12.9, 0.0, -8.8)
## Лесопилка за западным тоннелем (x -120..-236, Акт II): зона сама строит
## землю, двор, завал из 16 брёвен-пропов и штабель.
const SawmillZoneScript := preload("res://world/sawmill/sawmill_zone.gd")
## Хутор (открывается с Акта III, x 36…58, z 20…40): зона сама строит станции,
## пасеку, погреб и завал и скрыта, пока не закрыт Акт III (см. Hutor.is_open).
const HutorZoneScript := preload("res://world/hutor/hutor_zone.gd")
## Ворота лесопилки: проём в стене хребта у западного портала (x -70) —
## открываются после 50 000 ₽ (act2_done).
const SawmillGateScript := preload("res://world/landmarks/sawmill_gate.gd")
## Кат-сцена «Открытие лесопилки»: один раз при act2_done (флаг sawmill_intro_done).
const SawmillIntroScript := preload("res://world/sawmill/sawmill_intro.gd")
## Визуальная навигация обучения: ромб над целью и пунктир по полу. Грузим
## скрипт явным preload, как и остальные узлы, создаваемые здесь.
const QuestGuideScript := preload("res://world/valley/quest_guide.gd")
## Жизнь ручья: прозрачная вода, игра света на ряби и редкие рыбки. Грузим
## скрипт явным preload, как и остальные узлы, создаваемые здесь.
const StreamLifeScript := preload("res://world/valley/stream_life.gd")
## Звуковой ландшафт долины: ручей, ветер и редкие птицы. Скрипт тоже грузим
## явным preload: Valley не зависит от кэша class_name (в чистом клоне .godot/
## пуст), а внешних аудио-ассетов у узла нет.
const ValleyAudioScript := preload("res://world/valley/valley_audio.gd")
const LocationAudioScript := preload("res://world/location_audio.gd")
## Ночное небо: звёзды на куполе и луна напротив солнца. Скрипт грузим явным
## preload по той же причине: Valley не зависит от кэша class_name.
const NightSkyScript := preload("res://world/valley/night_sky.gd")
## Живность: куры, зайцы, насекомые и кот.
const WildlifeScript := preload("res://world/valley/wildlife.gd")
## Лёгкий дождь: струи над игроком и автополив грядок. Скрипт грузим явным
## preload, как и остальные узлы, создаваемые здесь: Valley не зависит от кэша
## class_name.
const LightRainScript := preload("res://world/valley/light_rain.gd")
## Город за восточным порталом и ворота в него (открываются после Акта I).
const CityZoneScript := preload("res://world/city/city_zone.gd")
const CityGateScript := preload("res://world/landmarks/city_gate.gd")
## Кат-сцена «Дорога в город» после Акта I (один раз, флаг city_intro_done).
const CityIntroScript := preload("res://world/city/city_intro.gd")

## Физические пропы у мастерской: скрипт грузим явным
## preload, чтобы Valley не зависел от кэша class_name (как WellScript).
const PhysPropScript := preload("res://entities/physics/phys_prop.gd")
## Пикап во дворе: грузовой «склад на колёсах» между мастерской и лавкой. Скрипт
## грузим явным preload, как и остальные узлы, создаваемые здесь: Valley не
## зависит от кэша class_name (в чистом клоне .godot/ пуст).
const PickupTruckScript := preload("res://entities/vehicle/pickup_truck.gd")
## Стоянка пикапа: свободный двор между домом, мастерской и тропой на дорогу.
## Задний борт смотрит на запад, к крыльцу, — счётчик груза виден от игрока.
const PICKUP_TRUCK_POSITION := Vector3(7.6, 0.0, 10.4)
const PICKUP_TRUCK_YAW_DEG := -92.0
## Стартовые пропы для наглядности: бутылка кваса и кучка сосновых брёвен.
## Стоят на траве у восточного торца мастерской рядом со столом этикеток
## (23.9, 23.5) — в радиусе REACH (8 м) для штампа, в стороне от двора Степана.
const STARTER_PROPS := [
	["bottle_kvass_classic", Vector3(25.5, 0.0, 24.6)],
	["pine_wood", Vector3(25.6, 0.0, 25.4)],
]
## Флаг «стартовые пропы уже разложены» в WorldState.quest_flags. Без него после
## перезапуска сцены пропы спавнились бы заново, даже если игрок их давно подобрал
## и сохранился (и получил бы дубли поверх сейва).
const STARTER_PROPS_FLAG := "valley_starter_props_spawned"
## Высота спавна над землёй: тело чуть падает и укладывается само.
const CARRY_PROP_LIFT := 0.3

## Вступительная кат-сцена новой игры (День 1): флаг в WorldState.quest_flags.
const INTRO_FLAG := "intro_cutscene_done"
const CutscenePlayerScript := preload("res://ui/cutscene_player.gd")

## Солнце: утро и закат — тёплое золото (мягче и менее «оранжевое», чем раньше),
## полдень — тёплый белый. Голубоватое заполнение в тенях даёт не солнце, а небо
## (ambient берётся из Sky), поэтому днём «холодные тени + тёплый свет» — как в кино.
const SUN_WARM := Color(1.0, 0.71, 0.47)
const SUN_NOON := Color(1.0, 0.94, 0.85)
const SUN_NIGHT := Color(0.42, 0.52, 0.78)
## Ночная энергия «луны». DirectionalLight ночью не гасим совсем: даже такой
## слабый холодный свет даёт вертикальным граням сруба, стен и крыши объём.
## Полное выключение (как было раньше) оставляло ночью только чуть-чуть неба,
## и дом с землёй читались как чёрная дыра.
const SUN_NIGHT_ENERGY := 0.14
## Потолок энергии солнца. Держим ниже 1.0, а тени заполняет ambient пресета:
## иначе контраст света и тени получается слишком резким.
const SUN_MAX_ENERGY := 0.88

## Свет в окнах: с 0.76 суток (закат) до 0.84 эмиссия плавно разгорается,
## утром гаснет между 0.22 и 0.14. Днём стекло снова просто прозрачное.
const WINDOW_GLOW_ENERGY := 0.85
const WINDOW_GLOW_EVENING := 0.76
const WINDOW_GLOW_MORNING := 0.22
## Длина «разгорания/затухания» в долях суток (~2.9 реальных минуты).
const WINDOW_GLOW_FADE := 0.08
const WINDOW_GLOW_COLOR := Color(1.0, 0.78, 0.45)

## Динамическое небо: ключевые кадры по WorldState.time_of_day (0..1).
## Все массивы выровнены по индексу и должны оставаться одной длины. Между
## кадрами значения интерполируются через smoothstep, поэтому рассвет и закат
## перетекают плавно, а не «щёлкают».
## 0.25 — утро, 0.50 — полдень, 0.75 — закат, 0.0 / 0.95+ — ночь.
## Ночь намеренно глубоко-синяя, а не чёрная: долина остаётся читаемой.
const SKY_STOPS := [0.00, 0.15, 0.25, 0.50, 0.75, 0.85, 0.95]
## Верх неба: днём — мягкий голубой (чуть теплее и менее «химично-синий»),
## он же красит ambient, поэтому тени получают приятный прохладный оттенок.
const SKY_TOP_COLORS := [
	Color(0.055, 0.085, 0.190), # ночь: глубокий тёмно-синий
	Color(0.100, 0.140, 0.280), # предрассветные сумерки
	Color(0.430, 0.615, 0.830), # утро: тёплый светло-голубой верх
	Color(0.330, 0.505, 0.730), # полдень: мягкое голубое небо
	Color(0.420, 0.380, 0.640), # закат: сиренево-синий верх
	Color(0.150, 0.150, 0.320), # сумерки после заката
	Color(0.055, 0.085, 0.190), # ночь (цикл замкнут)
]
## Горизонт неба: утро/закат — тёплое золото и персик, полдень — тёплая
## кремовая дымка вместо серого (белый горизонт в полдень выглядел мёртвым).
const SKY_HORIZON_COLORS := [
	Color(0.140, 0.180, 0.320), # ночь: синий, но не чёрный
	Color(0.330, 0.280, 0.360), # предрассветная полоса
	Color(0.970, 0.760, 0.640), # утро: мягкий розово-золотистый
	Color(0.905, 0.885, 0.835), # полдень: тёплый кремовый горизонт
	Color(0.980, 0.640, 0.450), # закат: оранжево-персиковый
	Color(0.520, 0.370, 0.410), # сумерки: тлеющий пепел заката
	Color(0.140, 0.180, 0.320), # ночь
]
## Горизонт «земли»: нижняя половина небесной сферы под линией горизонта.
## Днём держим её прохладной (голубовато-серой): свет снизу подмешивает в тени
## холодный оттенок, и долина не «желтеет» целиком.
const SKY_GROUND_HORIZON_COLORS := [
	Color(0.085, 0.110, 0.185),
	Color(0.150, 0.140, 0.180),
	Color(0.395, 0.405, 0.435), # утро: холодная дымка под ногами
	Color(0.470, 0.505, 0.550), # полдень: голубовато-серый отражённый свет
	Color(0.415, 0.345, 0.315), # закат: тёплый, но уже подсиненный
	Color(0.180, 0.160, 0.190),
	Color(0.085, 0.110, 0.185),
]
## Множитель базового ambient_light_energy пресета: днём так, как задумано в
## пресете, а ночью заметно выше — небо ночью почти не светит (его вклад мы
## гасим через ambient_light_sky_contribution), поэтому без запаса ambient дом,
## сруб и земля превращаются в чёрную дыру. Ночные кадры (0.00 и 0.95) — 1.35.
const SKY_AMBIENT_FACTORS := [1.35, 0.95, 0.85, 1.10, 0.90, 0.95, 1.35]

## Ночной ambient: мягкий лунный сине-серый. Цвет пресета (нейтральный 0.66)
## ночью ничего не освещает, а тёмно-синее небо даёт почти ноль, поэтому
## земля и сруб пропадают. К нему же сдвигаем ambient_light_color — плавно,
## вместе с ночным «градусником» (см. _night_amount).
const AMBIENT_NIGHT_COLOR := Color(0.50, 0.56, 0.72)
## Вклад неба в ambient: днём небо — основной источник заполняющего света,
## ночью его почти нет (иначе остаётся только 0.5–3% света и всё чёрное).
const AMBIENT_NIGHT_SKY_CONTRIBUTION := 0.35

## Воздушная дымка. Цвет тумана — цвет горизонта, подмешанный к холодному
## оттенку: дальний лес и горные склоны тонут в голубоватой дымке, а не в серой
## пелене. Доля подмешивания масштабируется «голубизной» верха неба, поэтому
## ночью и на закате туман остаётся тёплым/тёмным и не светится молоком.
const FOG_HAZE_COLOR := Color(0.580, 0.700, 0.880)
const FOG_HAZE_BLEND := 0.8
## Ночью долю холодной дымки приглушаем: иначе горы и дальний лес получают
## ярко-синюю подсветку из тумана, хотя небо уже почти чёрное.
const FOG_HAZE_BLEND_NIGHT := 0.2
## Влияние тумана на небо: днём небо сквозь дымку светлеет, ночью — нет.
const FOG_SKY_AFFECT_NIGHT := 0.2
## Насколько затемняем albedo объёмного тумана в глубокую ночь. Albedo пресета
## светло-бежевый; без затемнения туман остаётся светлым и «горит» на горах.
const FOG_NIGHT_ALBEDO_DARKEN := 0.6
## Плотность тумана по времени суток (выровнено по SKY_STOPS): на рассвете
## дымка чуть гуще и «держит» глубину, в полдень прозрачнее, вечером снова
## поднимается. Значения — множители к fog_density пресета.
const FOG_DENSITY_FACTORS := [1.00, 1.10, 1.15, 0.90, 1.05, 1.00, 1.00]

## Пасмурная погода при дожде: множитель 0..1 плавно догоняет LightRain.is_raining()
## со скоростью RAIN_OVERCAST_SPEED в секунду. Небо и солнце уходят в серое, свет
## тускнеет — капли больше не падают с чистого синего неба.
const RAIN_OVERCAST_SPEED := 0.25
const RAIN_SKY_TOP := Color(0.36, 0.40, 0.45)
const RAIN_SKY_HORIZON := Color(0.62, 0.65, 0.69)
const RAIN_SKY_GROUND_HORIZON := Color(0.50, 0.53, 0.56)
## Ночью пасмурное небо гаснет вместе с обычным: иначе тучи светились бы серым.
const RAIN_NIGHT_DARKEN := 0.18
const RAIN_AMBIENT_ENERGY := 0.82
const RAIN_AMBIENT_COLOR := Color(0.56, 0.60, 0.64)
const RAIN_AMBIENT_WEIGHT := 0.7
const RAIN_SUN_ENERGY := 0.3
const RAIN_SUN_COLOR := Color(0.72, 0.76, 0.82)
const RAIN_SUN_COLOR_WEIGHT := 0.8

@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var sun: DirectionalLight3D = $Sun
@onready var player: Player = $Player
@onready var builder: Node3D = $ValleyBuilder

## «Живость» долины: облака, птицы, светлячки и фонари. Узел создаётся здесь,
## если его нет в сцене, — так valley.tscn остаётся без лишних зависимостей.
var _valley_life: ValleyLife

## Навигация обучения: маркер над текущей целью и пунктирная дорожка к ней.
## Узел создаётся здесь, если его нет в сцене, — valley.tscn остаётся без
## лишних зависимостей.
var _quest_guide: Node3D

## Ручей: прозрачная вода и редкие рыбки. Тоже необязательный узел — если воды
## в сцене нет, StreamLife просто ничего не настроит.
var _stream_life: Node3D

## Звук долины: процедурный фон без внешних ассетов. Необязательный узел —
## в headless он молчит, поэтому тесты и smoke-тест его не слышат.
var _valley_audio: Node

## Ночное небо: звёзды и луна. Узел сам знает кривую сумерек, здесь мы только
## отдаём ему время суток и положение солнца.
var _night_sky: Node3D

## Лёгкий дождь: самодостаточный узел (погода, эмиттер, автополив), здесь только
## ссылка для идемпотентного создания.
var _light_rain: Node3D

var _smoke_test := false
var _frames := 0
var _measured_frames := 0
var _frame_time_sum := 0.0
var _last_day := 1
## Таймер пересчёта неба/тумана/света окон (см. SKY_UPDATE_INTERVAL).
var _sky_timer := 0.0
## Пасмурность от дождя, 0..1 (см. RAIN_OVERCAST_SPEED и _update_sun).
var _rain_overcast := 0.0
var _water_material: StandardMaterial3D
## Водяное колесо: ссылку отдаёт ValleyBuilder (как и материал ручья).
var _water_wheel: Node3D
## Материал окон: ссылку отдаёт ValleyBuilder. Вечером и ночью у него плавно
## растёт тёплая эмиссия — в домах «зажигается» свет.
var _glass_material: StandardMaterial3D

## Динамическое небо правит ambient_light_energy каждый кадр, поэтому базовое
## значение пресета запоминаем один раз на объект Environment: при смене
## пресета в меню паузы приходит другой Environment, и его база берётся заново.
## Кэш по instance_id обязателен: ресурс пресета в ResourceLoader общий, и при
## возврате к тому же пресету в нём уже лежит наше «ночное» значение.
var _ambient_base := 0.85
var _ambient_bases := {}
## База плотности тумана пресета (x — depth fog, y — volumetric fog) по env_id.
## Кэш нужен по той же причине, что и _ambient_bases: без него множитель каждый
## кадр применялся бы к уже изменённому значению, и туман «съел» бы долину.
var _fog_bases := {}
## Базы свойств, которые ночная динамика переводит к своим значениям: цвет
## ambient, вклад неба в ambient и влияние тумана на небо. Кэш по env_id — по
## той же причине, что у _ambient_bases и _fog_bases: иначе правка применялась
## бы к уже изменённому значению и «ночь» уезжала бы от кадра к кадру.
var _ambient_color_bases := {}
var _sky_contribution_bases := {}
var _fog_sky_bases := {}

# --- Зоны видимости рендера --------------------------------------------------
## В городе не рисуем долину и лесопилку, на лесопилке — город и долину,
## в долине — город и лесопилку. Скрытие только визуальное (visible узлов):
## коллизии, InteractableBase и скрипты продолжают работать как раньше.
## Гора (MountainRing) и задники тоннелей остаются видны всегда — это фон.
const ZONE_VALLEY := 0
const ZONE_CITY := 1
const ZONE_SAWMILL := 2
## Город показываем сразу за восточным порталом (x = 70), лесопилку — за западным.
const ZONE_CITY_MIN_X := 80.0
const ZONE_SAWMILL_MAX_X := -80.0
const ZONE_CULL_INTERVAL := 0.2
const ZONE_KEEP_NAMES := ["MountainRing", "TerrainCollision", "SawmillGateBackdrop", "CityGateBackdrop"]
## Дети ValleyBuilder, которые не относятся к долине/фону и прячутся вне её.
const ZONE_VALLEY_NODES := ["ValleyLife", "HarvesterProp", "Wildlife", "Hutor", "StreamLife", "Conveyor"]
var _zone_current := -1
var _zone_timer := 0.0


func _ready() -> void:
	# Сначала пресет из `--preset` (замер), иначе — сохранённый выбор игрока.
	if _apply_cli_preset().is_empty():
		GraphicsSettings.apply_preset(GraphicsSettings.get_preset(), world_environment, sun)
	_last_day = WorldState.day
	_ensure_valley_life()
	_ensure_well()
	_ensure_mailbox()
	_ensure_notebook_page()
	_ensure_handcart_prop()
	_ensure_harvester_prop()
	_ensure_conveyor()
	_ensure_story_cutscenes()
	_ensure_late_story_props()
	_ensure_valley_shop()
	_ensure_sawmill()
	_ensure_hutor()
	_ensure_sawmill_gate()
	_ensure_quest_guide()
	_ensure_stream_life()
	_ensure_valley_audio()
	_ensure_location_audio()
	_ensure_night_sky()
	_ensure_light_rain()
	_ensure_wildlife()
	_ensure_carry_props()
	_ensure_pickup_truck()
	_ensure_city()
	_ensure_city_gate()
	if OS.is_debug_build() and ResourceLoader.exists("res://dev_tools/timeline_editor.gd"):
		var dev_script := load("res://dev_tools/timeline_editor.gd") as Script
		if dev_script != null:
			add_child(dev_script.new())
	# Материал ручья живёт в ValleyBuilder: сдвигаем ему UV, а не геометрию.
	_water_material = builder.get("water_material") as StandardMaterial3D
	# Колесо тоже строит ValleyBuilder: здесь мы его только крутим.
	_water_wheel = builder.get("water_wheel") as Node3D
	# Окна: материал стекла живёт в ValleyBuilder, здесь только правим эмиссию.
	_glass_material = builder.get("glass_material") as StandardMaterial3D

	_smoke_test = OS.get_cmdline_user_args().has(SMOKE_TEST_FLAG)
	if _smoke_test:
		# Замер всегда днём и без захвата мыши, чтобы цифры были сравнимы.
		WorldState.time_of_day = 0.34
		if player != null:
			player.set_input_locked(true)
		print("[smoke] start renderer=%s adapter=%s preset=%s vsync=%s" % [
			ProjectSettings.get_setting("rendering/renderer/rendering_method", "?"),
			GraphicsSettings.get_adapter_name(),
			GraphicsSettings.get_preset(),
			str(GraphicsSettings.get_vsync()),
		])

	# Кат-сцена лесопилки запускается и в середине игры: когда выплата 50 000 ₽
	# выставляет act2_done, Story шлёт state_changed(act2_done).
	if not EventBus.state_changed.is_connected(_on_state_changed_sawmill):
		EventBus.state_changed.connect(_on_state_changed_sawmill)

	_update_sun(WorldState.time_of_day)
	_zone_current = _zone_for_x(player.global_position.x if player != null else 0.0)
	_apply_zone_culling()
	_maybe_play_intro()
	_maybe_play_city_intro()
	_maybe_play_sawmill_intro()


func _process(delta: float) -> void:
	_tick_day(delta)
	_flow_water(delta)
	_spin_water_wheel(delta)
	_zone_timer -= delta
	if _zone_timer <= 0.0:
		_zone_timer = ZONE_CULL_INTERVAL
		_update_zone_culling()

	if not _smoke_test:
		return

	_frames += 1
	if _frames > WARMUP_FRAMES:
		_frame_time_sum += delta
		_measured_frames += 1

	if _frames >= SMOKE_FRAMES + WARMUP_FRAMES:
		_finish_smoke_test()


# ---------------------------------------------------------------------------
# Зоны видимости рендера (долина / город / лесопилка)
# ---------------------------------------------------------------------------

func _zone_for_x(x: float) -> int:
	if x >= ZONE_CITY_MIN_X:
		return ZONE_CITY
	if x <= ZONE_SAWMILL_MAX_X:
		return ZONE_SAWMILL
	return ZONE_VALLEY


func _update_zone_culling() -> void:
	var x := player.global_position.x if player != null else 0.0
	var zone := _zone_for_x(x)
	if zone == _zone_current:
		return
	_zone_current = zone
	_apply_zone_culling()


## Показать/скрыть визуал узла, запомнив его собственное visible в meta
## "zone_vis": скрипты сами прячут чертежи, травы, хутор по флагам — при
## возврате в зону вернётся ровно то состояние, что было до скрытия.
func _zone_show(node: Node3D, show_it: bool) -> void:
	if node == null:
		return
	if show_it:
		if node.has_meta("zone_vis"):
			node.visible = bool(node.get_meta("zone_vis"))
			node.remove_meta("zone_vis")
	else:
		if not node.has_meta("zone_vis"):
			node.set_meta("zone_vis", node.visible)
		node.visible = false


func _apply_zone_culling() -> void:
	var in_valley := _zone_current == ZONE_VALLEY
	var in_city := _zone_current == ZONE_CITY
	var in_sawmill := _zone_current == ZONE_SAWMILL
	# Город и лесопилка видны только «у себя».
	_zone_show(get_node_or_null("City") as Node3D, in_city)
	_zone_show(get_node_or_null("Sawmill") as Node3D, in_sawmill)
	# Долина: строитель (лес, трава, постройки, NPC), станции и грядки, звери, хутор.
	if builder != null:
		for ch in builder.get_children():
			if not (ch is Node3D):
				continue
			var nm := String(ch.name)
			if ZONE_KEEP_NAMES.has(nm) or ch is Marker3D:
				continue
			_zone_show(ch as Node3D, in_valley)
	var stations := get_node_or_null("Stations") as Node3D
	if stations != null:
		for ch in stations.get_children():
			# Пикап ездит с игроком в город и на лесопилку — его не прячем.
			if not (ch is Node3D) or String(ch.name) == "PickupTruck":
				continue
			_zone_show(ch as Node3D, in_valley)
	for nm2 in ZONE_VALLEY_NODES:
		_zone_show(get_node_or_null(String(nm2)) as Node3D, in_valley)
	# Хутор сам решает видимость по флагу — после возврата в долину просим
	# перечитать состояние, чтобы восстановленное visible было актуальным.
	if in_valley:
		var hutor := get_node_or_null("Hutor")
		if hutor != null and hutor.has_method("_refresh"):
			hutor.call("_refresh")


# ---------------------------------------------------------------------------
# Живость долины (облака, птицы, светлячки, фонари)
# ---------------------------------------------------------------------------

## ValleyLife — самостоятельный узел: если его нет в сцене, создаём и добавляем
## сами, поэтому valley.tscn остаётся без лишней зависимости. Позиции фонарей
## (крыльцо, сарай, дом) и зоны светлячков у него по умолчанию совпадают с долиной.
func _ensure_valley_life() -> void:
	_valley_life = get_node_or_null("ValleyLife") as ValleyLife
	if _valley_life != null:
		return
	_valley_life = ValleyLife.new()
	_valley_life.name = "ValleyLife"
	add_child(_valley_life)
	# Стартовое время берём из состояния мира: после загрузки сохранения или
	# сна долина может начаться не с утра.
	_valley_life.set_day_time(WorldState.time_of_day)


# ---------------------------------------------------------------------------
# Колодец
# ---------------------------------------------------------------------------

## Колодец во дворе: модель строит ValleyBuilder, а интерактивный узел для
## [E] «Набрать воды из колодца» добавляется здесь, если его ещё нет.
##
## Вызов идемпотентен: сначала смотрим группу WellInteractable.WELL_GROUP,
## потом — нет ли рядом (2 м) любого другого интерактивного объекта. Значит,
## если колодец позже подключат прямо в valley.tscn (Stations/Well), второй
## узел поверх того же места не появится.
func _ensure_well() -> void:
	var well := builder.get_node_or_null("VillageWell") as Node3D
	if well == null:
		return
	if get_tree().get_first_node_in_group(WellScript.WELL_GROUP) != null:
		return
	for node in get_tree().get_nodes_in_group(InteractableBase.GROUP):
		if node is Node3D \
				and (node as Node3D).global_position.distance_to(well.global_position) < 2.0:
			return

	var well_body := WellScript.new()
	well_body.name = "Well"
	var holder := get_node_or_null("Stations")
	if holder == null:
		holder = self
	holder.add_child(well_body)
	# Позицию берём у самой модели: если колодец переедет в ValleyBuilder,
	# интерактивная зона переедет вместе с ним.
	well_body.global_position = well.global_position


# ---------------------------------------------------------------------------
# Почтовый ящик
# ---------------------------------------------------------------------------

## Интерактивная зона почтового ящика. Модель уже стоит в долине (ValleyBuilder),
## а этот узел даёт [E] «прочитать письмо» и [R] «внести платёж». Как и колодец,
## вызов идемпотентен: если ящик когда-нибудь добавят в valley.tscn, дубля не будет.
func _ensure_mailbox() -> void:
	if get_tree().get_first_node_in_group(MailboxScript.MAILBOX_GROUP) != null:
		return
	for node in get_tree().get_nodes_in_group(InteractableBase.GROUP):
		if node is Node3D \
				and (node as Node3D).global_position.distance_to(MAILBOX_POSITION) < 1.5:
			return

	var mailbox := MailboxScript.new()
	mailbox.name = "Mailbox"
	var holder := get_node_or_null("Stations")
	if holder == null:
		holder = self
	holder.add_child(mailbox)
	mailbox.global_position = MAILBOX_POSITION


# ---------------------------------------------------------------------------
# Страница тетради
# ---------------------------------------------------------------------------

## Интерактивная страница тетради на камне за сараем. Модель у узла своя, поэтому
## здесь только точка спавна. Идемпотентно, как и ящик: если страницу добавят в
## valley.tscn, второй не будет. Высота — по terrain_height, как у остальных
## наземных интерактивов (в плоской зоне это просто y = 0).
func _ensure_notebook_page() -> void:
	if get_tree().get_first_node_in_group(NotebookPageScript.NOTEBOOK_GROUP) != null:
		return
	for node in get_tree().get_nodes_in_group(InteractableBase.GROUP):
		if node is Node3D \
				and (node as Node3D).global_position.distance_to(NOTEBOOK_PAGE_POSITION) < 1.5:
			return

	var page := NotebookPageScript.new()
	page.name = "NotebookPage"
	var holder := get_node_or_null("Stations")
	if holder == null:
		holder = self
	holder.add_child(page)
	page.global_position = _carry_ground_point(NOTEBOOK_PAGE_POSITION, 0.0)


## Деревянная тачка у входа в сарай. Как и страница тетради, узел создаётся
## здесь, а не в valley.tscn: сцена остаётся без лишних зависимостей, а
## headless-тесты видят ту же долину. Видимость и коллизию узел решает сам по
## WorldState.machines_built, поэтому до крафта он невидим и не мешает.
## Идемпотентно по группе HandcartPropScript.HANDCART_GROUP.
func _ensure_handcart_prop() -> void:
	if get_tree().get_first_node_in_group(HandcartPropScript.HANDCART_GROUP) != null:
		return
	var cart: Node3D = HandcartPropScript.new()
	if cart == null:
		return
	cart.name = "HandcartProp"
	var holder := get_node_or_null("Stations")
	if holder == null:
		holder = self
	holder.add_child(cart)
	# Колёса и ножка стоят на земле, поэтому подъём нулевой: лишний сантиметр
	# оставил бы тачку висеть над травой.
	cart.global_position = _carry_ground_point(HANDCART_PROP_POSITION, 0.0)


## Пахарь у огорода (станок с 3 тирами): узел сам прячется по тиру 0 и
## показывает детали тиров 2–3 по WorldState.stations (см. harvester_prop.gd).
func _ensure_harvester_prop() -> void:
	if get_node_or_null("HarvesterProp") != null:
		return
	var harvester: Node3D = HarvesterPropScript.new()
	harvester.name = "HarvesterProp"
	add_child(harvester)
	harvester.global_position = _carry_ground_point(HARVESTER_POSITION, 0.0)


## Конвейер у мастерской (3 уровня в магазине города): сам прячется, пока
## уровень 0 (WorldState.quest_flags["conveyor_level"]).
func _ensure_conveyor() -> void:
	if get_node_or_null("Conveyor") != null:
		return
	var conveyor: StaticBody3D = ConveyorScript.new()
	conveyor.name = "Conveyor"
	add_child(conveyor)
	conveyor.global_position = CONVEYOR_POSITION


## Кат-сцены этапов долга (250k/500k): узел слушает state_changed и играет
## сцену этапа один раз, когда Story ставит флаг акта.
func _ensure_story_cutscenes() -> void:
	if get_node_or_null("StoryCutscenes") != null:
		return
	var cutscenes: Node = StoryCutscenesScript.new()
	cutscenes.name = "StoryCutscenes"
	add_child(cutscenes)


## Узлы актов III–V: утепление мастерской, купец Лыков, редкие сборы Нины,
## колесо Матвея, своя лавка и кредитор. Каждый сам решает, когда ему быть
## видимым (по флагам WorldState), поэтому создаются один раз при старте.
func _ensure_late_story_props() -> void:
	var holder := get_node_or_null("Stations")
	if holder == null:
		holder = self
	if get_node_or_null("ColdPrepProp") == null:
		var cold: Node3D = ColdPrepPropScript.new()
		cold.name = "ColdPrepProp"
		holder.add_child(cold)
		cold.global_position = _carry_ground_point(COLD_PREP_POSITION, 0.0)
	if get_node_or_null("MerchantNpc") == null:
		var merchant: Node3D = MerchantNpcScript.new()
		merchant.name = "MerchantNpc"
		holder.add_child(merchant)
		merchant.global_position = _carry_ground_point(MERCHANT_POSITION, 0.0)
		merchant.rotation_degrees.y = 180.0
	for index in HERB_POSITIONS.size():
		var herb_name := "RareHerb%d" % (index + 1)
		if get_node_or_null(herb_name) != null:
			continue
		var herb: Node3D = RareHerbPickupScript.new()
		herb.name = herb_name
		herb.set("herb_index", index)
		holder.add_child(herb)
		herb.global_position = _carry_ground_point(HERB_POSITIONS[index], 0.0)
	if get_node_or_null("WheelQuestProp") == null:
		var wheel: Node3D = WheelQuestPropScript.new()
		wheel.name = "WheelQuestProp"
		holder.add_child(wheel)
		wheel.global_position = _carry_ground_point(WHEEL_QUEST_POSITION, 0.0)
	if get_node_or_null("RoadsideShopProp") == null:
		var shop: Node3D = RoadsideShopPropScript.new()
		shop.name = "RoadsideShopProp"
		holder.add_child(shop)
		shop.global_position = _carry_ground_point(ROADSIDE_SHOP_POSITION, 0.0)
		shop.rotation_degrees.y = 180.0
	if get_node_or_null("CreditorVisitor") == null:
		var creditor: Node3D = CreditorVisitorScript.new()
		creditor.name = "CreditorVisitor"
		holder.add_child(creditor)
		creditor.global_position = _carry_ground_point(CREDITOR_POSITION, 0.0)
		creditor.rotation_degrees.y = 180.0


## Лавка долины у дороги (mode "valley"): без неё секции «Заказы», «Скупка
## лесных даров», «Настои» и «Оборудование лавки» не открывались нигде в мире.
## Идемпотентно по имени узла, как остальные поздние пропы.
func _ensure_valley_shop() -> void:
	if get_node_or_null("Stations/ValleyShop") != null:
		return
	var shop: Node3D = ValleyShopScript.new()
	shop.name = "ValleyShop"
	var holder := get_node_or_null("Stations")
	if holder == null:
		holder = self
	shop.position = VALLEY_SHOP_POSITION
	holder.add_child(shop)


## Лесопилка за западным порталом: земля, двор, пилорама, завал и штабель.
## Идемпотентна по имени узла (как City) — второй зоны не появится.
func _ensure_sawmill() -> void:
	if get_node_or_null("Sawmill") != null:
		return
	var sawmill: Node3D = SawmillZoneScript.new()
	sawmill.name = "Sawmill"
	add_child(sawmill)


## Хутор у восточной околицы (открывается с Акта III): зона создаётся один раз
## и сама решает, когда ей быть видимой (Hutor.is_open). Идемпотентно по имени.
func _ensure_hutor() -> void:
	if get_node_or_null("Hutor") != null:
		return
	var hutor: Node3D = HutorZoneScript.new()
	hutor.name = "Hutor"
	add_child(hutor)


## Ворота лесопилки: коллизии стены хребта и задник западного портала.
## _ready ворот читает act2_done при загрузке; дальше их будит state_changed.
func _ensure_sawmill_gate() -> void:
	if get_tree().get_first_node_in_group(SawmillGateScript.GROUP) != null:
		return
	var gate: Node3D = SawmillGateScript.new()
	gate.name = "SawmillGate"
	gate.set("wall_shapes", builder.get("sawmill_gate_wall_shapes"))
	gate.set("backdrop", builder.get("sawmill_gate_backdrop"))
	add_child(gate)


# ---------------------------------------------------------------------------
# Навигация обучения
# ---------------------------------------------------------------------------

## QuestGuide — самостоятельный узел: сам читает текущую веху из Story и
## рисует маркер над целью и пунктир от игрока. Здесь только создаём его, если
## в сцене его ещё нет (как ValleyLife и колодец), поэтому valley.tscn не
## обрастает зависимостями, а headless-тесты видят ту же сцену.
func _ensure_quest_guide() -> void:
	_quest_guide = get_node_or_null("QuestGuide") as Node3D
	if _quest_guide != null:
		return
	_quest_guide = QuestGuideScript.new()
	_quest_guide.name = "QuestGuide"
	add_child(_quest_guide)


# ---------------------------------------------------------------------------
# Жизнь ручья
# ---------------------------------------------------------------------------

## StreamLife — самостоятельный узел: сам находит меш воды в долине, делает её
## прозрачной, анимирует UV и ведёт редких рыбок. Здесь только создаём его,
## если в сцене его ещё нет (как ValleyLife, колодец и QuestGuide), поэтому
## valley.tscn не обрастает зависимостями, а headless-тесты видят ту же сцену.
## Вызов идемпотентен: повторный _ready не плодит второй узел.
func _ensure_stream_life() -> void:
	_stream_life = get_node_or_null("StreamLife") as Node3D
	if _stream_life != null:
		return
	_stream_life = StreamLifeScript.new()
	_stream_life.name = "StreamLife"
	add_child(_stream_life)


# ---------------------------------------------------------------------------
# Звуковой ландшафт долины
# ---------------------------------------------------------------------------

## ValleyAudio — самостоятельный узел: сам читает время суток из WorldState и
## синтезирует ручей, ветер и редкие птичьи трели (внешних ассетов нет). Здесь
## только создаём его, если в сцене его ещё нет (как StreamLife и QuestGuide),
## поэтому valley.tscn не обрастает зависимостями. В headless узел сам решает
## молчать, так что тесты и smoke-тест работают как раньше.
## Вызов идемпотентен: повторный _ready не плодит второй узел.
func _ensure_valley_audio() -> void:
	_valley_audio = get_node_or_null("ValleyAudio")
	if _valley_audio != null:
		return
	_valley_audio = ValleyAudioScript.new()
	_valley_audio.name = "ValleyAudio"
	add_child(_valley_audio)


## Неодушевлённый процедурный звук наполнения локаций: флажки на ветру в долине
## и на хуторе, колокол в городе, пила и стук на лесопилке (см. LocationAudio).
func _ensure_location_audio() -> void:
	if get_node_or_null("LocationAudio") != null:
		return
	var audio: Node = LocationAudioScript.new()
	audio.name = "LocationAudio"
	add_child(audio)


# ---------------------------------------------------------------------------
# Ночное небо
# ---------------------------------------------------------------------------

## NightSky — самостоятельный узел: звёзды на куполе и луна напротив солнца.
## Как ValleyLife, StreamLife и ValleyAudio, создаётся здесь, если его нет в
## сцене, поэтому valley.tscn остаётся без лишних зависимостей, а headless-тесты
## видят ту же долину. Вызов идемпотентен: повторный _ready не плодит дубль.
func _ensure_night_sky() -> void:
	_night_sky = get_node_or_null("NightSky") as Node3D
	if _night_sky != null:
		return
	_night_sky = NightSkyScript.new()
	_night_sky.name = "NightSky"
	add_child(_night_sky)


# ---------------------------------------------------------------------------
# Дождь
# ---------------------------------------------------------------------------

## LightRain — самодостаточный узел: погода по календарю, частицы над игроком и
## автополив грядок. Как NightSky и ValleyLife, создаётся здесь, если его нет в
## сцене, поэтому valley.tscn остаётся без лишних зависимостей. Вызов
## идемпотентен: повторный _ready не плодит дубль.
func _ensure_light_rain() -> void:
	if _light_rain != null and is_instance_valid(_light_rain):
		return
	var existing := get_node_or_null("LightRain")
	if existing is Node3D:
		_light_rain = existing as Node3D
		return
	var rain := LightRainScript.new() as Node3D
	rain.name = "LightRain"
	add_child(rain)
	_light_rain = rain


# ---------------------------------------------------------------------------
# Живность
# ---------------------------------------------------------------------------

## Куры, зайцы, бабочки, стрекозы и кот. Идемпотентно, как остальные узлы.
func _ensure_wildlife() -> void:
	if has_node("Wildlife"):
		return
	var wildlife := WildlifeScript.new()
	wildlife.name = "Wildlife"
	wildlife.builder = builder
	wildlife.player = player
	add_child(wildlife)


# ---------------------------------------------------------------------------
# Физические пропы
# ---------------------------------------------------------------------------

## Два стартовых пропа у мастерской. Узлы создаются здесь, а не в
## valley.tscn: сцена остаётся без лишних зависимостей, а headless-тесты видят
## ту же долину. Идемпотентно — по наличию узла CarryProps.
## Высоту берём из ValleyBuilder.terrain_height + 0.3 и отдаём физике: тела
## чуть падают и укладываются сами, без ручной подгонки под рельеф.
func _ensure_carry_props() -> void:
	if get_node_or_null("CarryProps") != null:
		return

	var holder := Node3D.new()
	holder.name = "CarryProps"
	add_child(holder)

	# Стартовые пропы — один раз на сохранение мира: после того как игрок их
	# подобрал и сохранился, сцена не должна раскладывать их заново.
	if bool(WorldState.quest_flags.get(STARTER_PROPS_FLAG, false)):
		return
	for entry in STARTER_PROPS:
		var prop := PhysPropScript.new()
		prop.item_id = String(entry[0])
		prop.name = "PhysProp_%s" % String(entry[0])
		holder.add_child(prop)
		prop.global_position = _carry_ground_point(entry[1] as Vector3)
	WorldState.quest_flags[STARTER_PROPS_FLAG] = true


## Точка спавна: высота рельефа в этой точке плюс запас, чтобы тело не
## застряло в террейне. terrain_height живёт в ValleyBuilder, поэтому зовём
## через call — Valley не зависит от его типа.
func _carry_ground_point(point: Vector3, lift: float = CARRY_PROP_LIFT) -> Vector3:
	var height := 0.0
	if builder != null and builder.has_method("terrain_height"):
		height = float(builder.call("terrain_height", point.x, point.z))
	return Vector3(point.x, height + lift, point.z)


# ---------------------------------------------------------------------------
# Пикап во дворе
# ---------------------------------------------------------------------------

## Грузовой пикап: погрузка кваса/даров в кузов и рейс в лавку оптом. Узел
## создаётся здесь, как колодец и почтовый ящик: valley.tscn остаётся без
## лишних зависимостей, а headless-тесты видят ту же машину. Идемпотентно — по
## группе PickupTruck.TRUCK_GROUP, поэтому второй пикап не появится.
func _ensure_pickup_truck() -> void:
	if get_tree().get_first_node_in_group(PickupTruckScript.TRUCK_GROUP) != null:
		return
	var truck: Node3D = PickupTruckScript.new()
	if truck == null:
		return
	truck.name = "PickupTruck"
	var holder := get_node_or_null("Stations")
	if holder == null:
		holder = self
	holder.add_child(truck)
	# Колёса стоят на земле, поэтому подъём почти нулевой (только против
	# z-fighting с травой), а не CARRY_PROP_LIFT пропов.
	truck.global_position = _carry_ground_point(PICKUP_TRUCK_POSITION, 0.02)
	truck.rotation_degrees.y = PICKUP_TRUCK_YAW_DEG


# ---------------------------------------------------------------------------
# Город за тоннелем
# ---------------------------------------------------------------------------

## Город за восточным порталом: плоская земля и дорога за сеткой долины.
func _ensure_city() -> void:
	if get_node_or_null("City") != null:
		return
	var city: Node3D = CityZoneScript.new()
	city.name = "City"
	add_child(city)


## Ворота города: проём в стене хребта у портала x +70. _ready ворот читает
## act1_done при загрузке; Степан зовёт refresh() через группу после разговора.
func _ensure_city_gate() -> void:
	if get_tree().get_first_node_in_group(CityGateScript.GROUP) != null:
		return
	var gate: Node3D = CityGateScript.new()
	gate.name = "CityGate"
	gate.set("wall_shapes", builder.get("city_gate_wall_shapes"))
	gate.set("backdrop", builder.get("city_gate_backdrop"))
	add_child(gate)


# ---------------------------------------------------------------------------
# Вступительная кат-сцена
# ---------------------------------------------------------------------------

## Новая игра (День 1) — три плана один раз. Флаг ставим сразу, до показа:
## пропуск или выход посреди сцены не должны запускать её снова. В headless
## и в smoke-тесте сцена не нужна — просто помечаем флаг.
func _maybe_play_intro() -> void:
	if _smoke_test or WorldState.day != 1 or bool(WorldState.quest_flags.get(INTRO_FLAG, false)):
		return
	WorldState.quest_flags[INTRO_FLAG] = true
	if DisplayServer.get_name() == "headless":
		return
	_play_intro.call_deferred()


func _play_intro() -> void:
	if not is_inside_tree():
		return
	var camera := Camera3D.new()
	camera.name = "IntroCamera"
	add_child(camera)

	var shots: Array[Dictionary] = [
		# 1. Общий пролёт над долиной и горами.
		{
			"from": Vector3(-46.0, 34.0, 58.0), "to": Vector3(44.0, 40.0, 46.0),
			"look_from": Vector3(0.0, 3.0, 0.0), "look_to": Vector3(-4.0, 8.0, -34.0),
			"duration": 3.8,
			"caption": "Empire of Kvass\nДолина, где каждый глоток — история",
		},
		# 2. Ручей, мостик и водяное колесо.
		{
			"from": Vector3(-11.0, 4.2, -6.0), "to": Vector3(9.0, 3.2, -34.0),
			"look_from": Vector3(-3.0, 0.2, -20.0), "look_to": Vector3(-1.0, 0.6, -21.0),
			"duration": 3.5,
			"caption": "Старая мельница и чистый горный ручей",
		},
		# 3. Наезд на двор, бревенчатый дом и Деда Степана.
		{
			"from": Vector3(3.0, 3.2, 20.0), "to": Vector3(14.0, 2.4, 8.0),
			"look_from": Vector3(0.0, 1.6, 2.0), "look_to": Vector3(19.4, 1.3, 14.4),
			"duration": 3.6,
			"caption": "Поговори с Дедом Степаном, чтобы начать",
		},
	]

	var cutscene := CutscenePlayerScript.new()
	add_child(cutscene)
	cutscene.play_sequence(camera, shots, func() -> void: camera.queue_free())


## Кат-сцена «Дорога в город» при загрузке с уже закрытым Актом I: проём
## открывает CityGate._ready выше, затем играет сцена. В headless play()
## сразу завершает её и ставит флаг, поэтому повторно она не запустится.
func _maybe_play_city_intro() -> void:
	if _smoke_test or not CityIntroScript.should_play():
		return
	_play_city_intro.call_deferred()


func _play_city_intro() -> void:
	if not is_inside_tree() or not CityIntroScript.should_play():
		return
	var camera := Camera3D.new()
	camera.name = "CityIntroCamera"
	add_child(camera)
	CityIntroScript.play(camera, Callable())


## Кат-сцена «Открытие лесопилки» при загрузке с уже закрытым Актом II (50k)
## и по state_changed(act2_done): ворота открываются сами, сцена играет один раз.
func _maybe_play_sawmill_intro() -> void:
	if _smoke_test or not SawmillIntroScript.should_play():
		return
	_play_sawmill_intro.call_deferred()


func _play_sawmill_intro() -> void:
	if not is_inside_tree() or not SawmillIntroScript.should_play():
		return
	var camera := Camera3D.new()
	camera.name = "SawmillIntroCamera"
	add_child(camera)
	SawmillIntroScript.play(camera, Callable())


func _on_state_changed_sawmill(topic: String) -> void:
	if topic == Story.FLAG_SAWMILL_UNLOCKED or topic == Story.FLAG_ACT2_DONE:
		_maybe_play_sawmill_intro()


# ---------------------------------------------------------------------------
# Суточный цикл
# ---------------------------------------------------------------------------

func _tick_day(delta: float) -> void:
	var time_of_day := WorldState.time_of_day + delta / DAY_LENGTH_SECONDS
	if time_of_day >= 1.0:
		time_of_day -= 1.0
		WorldState.day += 1
		_last_day = WorldState.day
		# Полив сбрасываем ПОСЛЕ day_changed — ровно как сон (advance_day):
		# грядка должна увидеть watered=true и получить «политый» прирост.
		EventBus.day_changed.emit(WorldState.day, WorldState.time_of_day)
		WorldState.dry_plots()
	WorldState.time_of_day = time_of_day
	_update_sun(time_of_day, delta)
	# Фонари, светлячки, облака и птицы живут в ValleyLife: он сам решает, что
	# включать по текущему времени суток.
	if _valley_life != null:
		_valley_life.set_day_time(WorldState.time_of_day)


## Ручей «течёт»: сдвигаем uv1_offset материала вдоль русла (ось X). fposmod
## не даёт значению расти бесконечно — через час игры float начал бы «дёргаться».
func _flow_water(delta: float) -> void:
	if _water_material == null:
		return
	var offset := _water_material.uv1_offset
	offset.x = fposmod(offset.x - WATER_FLOW_SPEED * delta, 64.0)
	_water_material.uv1_offset = offset


## Водяное колесо: медленное равномерное вращение вокруг собственной оси Z.
## rotate_z крутит вокруг локального Z узла, а origin колеса совпадает с осью,
## поэтому меш просто крутится на месте — без накопления ошибки и без анимации.
func _spin_water_wheel(delta: float) -> void:
	if _water_wheel == null:
		return
	_water_wheel.rotate_z(delta * WATER_WHEEL_SPEED)


func _update_sun(time_of_day: float, delta := 0.0) -> void:
	# Пасмурность догоняем каждый кадр, до пересчёта неба: _apply_sky читает
	# _rain_overcast, поэтому небо и туман переходят в серое вместе с облаками.
	var raining := _light_rain != null and is_instance_valid(_light_rain) \
			and _light_rain.has_method("is_raining") and bool(_light_rain.call("is_raining"))
	_rain_overcast = move_toward(_rain_overcast, 1.0 if raining else 0.0, delta * RAIN_OVERCAST_SPEED)

	# Небо, туман и окна пересчитываем по таймеру, а не каждый кадр: правка
	# ProceduralSkyMaterial вынуждает движок перепекать radiance-карту неба, и на
	# слабой карте это лучший способ уронить FPS. Солнце и ночное небо двигаются
	# каждый кадр — это дёшево, теневые карты всё равно перерисовываются.
	_sky_timer -= delta
	if _sky_timer <= 0.0:
		_sky_timer = SKY_UPDATE_INTERVAL
		_apply_sky(time_of_day)
		_update_window_glow(time_of_day)

	# 0.25 — восход на востоке, 0.5 — зенит, 0.75 — закат.
	var solar := (time_of_day - 0.25) * TAU
	var elevation := sin(solar)
	var azimuth := cos(solar)

	var direction := Vector3(azimuth * 60.0, elevation * 60.0, 26.0)
	if direction.length_squared() < 1.0:
		direction = Vector3(0.0, 60.0, 26.0)

	# Луна висит ровно напротив солнца, поэтому ей нужно то же направление.
	# Считаем его до выхода по sun: ночное небо не зависит от самого света.
	_update_night_sky(time_of_day, direction)

	if sun == null:
		return

	sun.look_at_from_position(direction, Vector3.ZERO, Vector3.UP)

	var daylight := clampf(elevation * 2.2 + 0.15, 0.0, 1.0)
	sun.light_energy = lerpf(SUN_NIGHT_ENERGY, SUN_MAX_ENERGY, daylight)

	if elevation > 0.25:
		sun.light_color = SUN_WARM.lerp(SUN_NOON, clampf((elevation - 0.25) / 0.5, 0.0, 1.0))
	elif elevation > 0.0:
		sun.light_color = SUN_WARM
	else:
		sun.light_color = SUN_WARM.lerp(SUN_NIGHT, clampf(-elevation * 3.0, 0.0, 1.0))

	# Дождь: солнце тускнеет и остывает до холодно-серого, как сквозь тучи.
	if _rain_overcast > 0.0:
		sun.light_energy *= lerpf(1.0, RAIN_SUN_ENERGY, _rain_overcast)
		sun.light_color = sun.light_color.lerp(RAIN_SUN_COLOR, RAIN_SUN_COLOR_WEIGHT * _rain_overcast)

	# Лунный свет: солнечный диск в небе ночью гаснет сам (он за горизонтом),
	# поэтому DirectionalLight не выключаем, а держим слабым холодным светом
	# SUN_NIGHT_ENERGY — на стенах, срубе и крыше появляется объём. Раньше
	# sun.visible = false оставлял ночью только чуть-чуть неба, и дом с землёй
	# превращались в чёрную дыру.
	sun.visible = true


## Ночное небо: узел сам решает, насколько проявиться по времени суток, а
## положение луны берёт от солнца — она всегда на противоположной стороне.
## Направление то же, что у DirectionalLight3D, поэтому луна и солнце не
## разъезжаются, если кто-то поправит траекторию светила.
func _update_night_sky(time_of_day: float, sun_position: Vector3) -> void:
	if _night_sky == null:
		return
	_night_sky.call("set_day_time", time_of_day, sun_position)


## Окна домов: днём эмиссия нулевая (стекло просто прозрачное), вечером и
## ночью плавно разгорается тёплый свет. Порог вечера — 0.76 (закат), утро —
## 0.22; переходам даём WINDOW_GLOW_FADE суток, поэтому свет не «щёлкает».
func _update_window_glow(time_of_day: float) -> void:
	if _glass_material == null:
		return
	var glow := 0.0
	if time_of_day >= WINDOW_GLOW_EVENING:
		glow = (time_of_day - WINDOW_GLOW_EVENING) / WINDOW_GLOW_FADE
	elif time_of_day <= WINDOW_GLOW_MORNING:
		glow = (WINDOW_GLOW_MORNING - time_of_day) / WINDOW_GLOW_FADE
	glow = smoothstep(0.0, 1.0, clampf(glow, 0.0, 1.0))
	_glass_material.emission_enabled = true
	_glass_material.emission = WINDOW_GLOW_COLOR
	_glass_material.emission_energy_multiplier = WINDOW_GLOW_ENERGY * glow


## Плавное динамическое небо и мягкое окружение по времени суток.
##
## Материал неба приходит из пресета графики (GraphicsSettings.apply_preset),
## поэтому здесь мы его только читаем-правим: если в Environment не
## ProceduralSkyMaterial (кастомный скайбокс), молча ничего не делаем.
## Цвета интерполируются между ключевыми кадрами SKY_* через smoothstep —
## на рассвете и закате переходы тянутся, а не переключаются.
## Кроме неба и тумана здесь же живут ночные поправки Environment: вклад неба в
## ambient, цвет ambient, albedo объёмного тумана и влияние тумана на небо. Все
## они плавно переводятся ночным «градусником» (_night_amount), поэтому днём
## долина остаётся ровно такой, как её настроили в пресете.
func _apply_sky(time_of_day: float) -> void:
	if world_environment == null:
		return
	var env := world_environment.environment
	if env == null:
		return

	# Ищем сегмент ключевых кадров, в который попало текущее время суток.
	var count := SKY_STOPS.size()
	var index := 0
	while index < count - 2 and time_of_day >= float(SKY_STOPS[index + 1]):
		index += 1
	var next := mini(index + 1, count - 1)
	var t0 := float(SKY_STOPS[index])
	var t1 := float(SKY_STOPS[next])
	var blend := 0.0
	if t1 > t0:
		blend = clampf((time_of_day - t0) / (t1 - t0), 0.0, 1.0)
	blend = smoothstep(0.0, 1.0, blend)

	var top := _blend_stop(SKY_TOP_COLORS, index, next, blend)
	var horizon := _blend_stop(SKY_HORIZON_COLORS, index, next, blend)
	var ground_horizon := _blend_stop(SKY_GROUND_HORIZON_COLORS, index, next, blend)
	var nightness := _night_amount(time_of_day)
	if _rain_overcast > 0.0:
		# Пасмурная палитра подмешивается поверх суточной: днём серое небо, а
		# ночью она темнеет вместе с обычным, чтобы тучи не светились.
		var darken := lerpf(1.0, RAIN_NIGHT_DARKEN, nightness)
		top = top.lerp(RAIN_SKY_TOP * darken, _rain_overcast)
		horizon = horizon.lerp(RAIN_SKY_HORIZON * darken, _rain_overcast)
		ground_horizon = ground_horizon.lerp(RAIN_SKY_GROUND_HORIZON * darken, _rain_overcast)
	var sky := env.sky
	if sky != null:
		var material := sky.sky_material
		if material is ProceduralSkyMaterial:
			var procedural := material as ProceduralSkyMaterial
			procedural.sky_top_color = top
			procedural.sky_horizon_color = horizon
			procedural.ground_horizon_color = ground_horizon

	# Туман красим в цвет горизонта: сам горизонт уже меняется плавно кадр за
	# кадром, поэтому fog_light_color едет за ним без ступенек — дальний туман на
	# рассвете, днём и на закате сливается с небом. Цвет берём из палитры, даже
	# если в пресете кастомный скайбокс, а не ProceduralSkyMaterial. К горизонту
	# подмешиваем холодный оттенок: «голубизна» верха неба задаёт долю, поэтому
	# днём дымка голубоватая, а ночью и на закате остаётся тёмной и тёплой.
	# Ночью долю подмешивания приглушаем: иначе горы светятся ярко-синим из
	# тумана, хотя небо над ними уже почти чёрное.
	var coolness := clampf(top.b - top.r, 0.0, 1.0)
	var haze_blend := lerpf(FOG_HAZE_BLEND, FOG_HAZE_BLEND_NIGHT, nightness)
	env.fog_light_color = horizon.lerp(FOG_HAZE_COLOR, haze_blend * coolness)
	_apply_fog_density(
		env,
		lerpf(float(FOG_DENSITY_FACTORS[index]), float(FOG_DENSITY_FACTORS[next]), blend)
	)

	# Объёмный туман светит albedo пресета: светло-бежевый (0.95, 0.92, 0.88)
	# днём и ночью одинаковый. Поэтому красим albedo в цвет горизонта и вместе с
	# небом затемняем — иначе туман и горы «горят» молоком и синим.
	env.volumetric_fog_albedo = env.fog_light_color.darkened(FOG_NIGHT_ALBEDO_DARKEN * nightness)
	# Влияние тумана на небо ночью почти убираем: светлое небо над горами давало
	# синий пересвет, хотя звёзды должны читаться.
	env.fog_sky_affect = lerpf(_base_fog_sky_affect(env), FOG_SKY_AFFECT_NIGHT, nightness)

	# Базу берём из пресета по одному разу на каждый Environment: динамика только
	# масштабирует её, чтобы «Низкие» оставались темнее «Высоких».
	var env_id := env.get_instance_id()
	if not _ambient_bases.has(env_id):
		_ambient_bases[env_id] = env.ambient_light_energy
	_ambient_base = float(_ambient_bases[env_id])
	var ambient_factor := lerpf(
		float(SKY_AMBIENT_FACTORS[index]), float(SKY_AMBIENT_FACTORS[next]), blend
	)
	# Дождь тусклее: серое небо света даёт меньше, поэтому подмешиваем множитель.
	env.ambient_light_energy = _ambient_base * ambient_factor \
			* lerpf(1.0, RAIN_AMBIENT_ENERGY, _rain_overcast)

	# Ночью небо почти не светит: доля Sky падает до 0.35, а цвет ambient
	# сдвигается к мягкому лунному сине-серому. Вместе с ночным множителем
	# энергии этого хватает, чтобы сруб, земля и крыша читались силуэтом, а не
	# проваливались в чёрную дыру. Днём под дождём ambient холоднеет и сереет.
	env.ambient_light_sky_contribution = lerpf(
		_base_sky_contribution(env), AMBIENT_NIGHT_SKY_CONTRIBUTION, nightness
	)
	var ambient_color := _base_ambient_color(env).lerp(AMBIENT_NIGHT_COLOR, nightness)
	ambient_color = ambient_color.lerp(
		RAIN_AMBIENT_COLOR, RAIN_AMBIENT_WEIGHT * _rain_overcast * (1.0 - nightness))
	env.ambient_light_color = ambient_color


## Ночной «градусник»: 0 — день, 1 — глубокая ночь. Считаем по высоте солнца,
## а не по часам: кривая совпадает с траекторией светила, поэтому ночные правки
## сами включаются на закате и выключаются на рассвете. Сумерки размазаны по
## высоте -0.15..0.10 — переход плавный, без «щелчка» на линии горизонта.
func _night_amount(time_of_day: float) -> float:
	var elevation := sin((time_of_day - 0.25) * TAU)
	return 1.0 - smoothstep(-0.15, 0.10, elevation)


## Базы свойств пресета для ночной динамики. Тот же приём, что у _ambient_bases:
## запоминаем значение один раз на каждый Environment, иначе правка применялась
## бы к уже изменённому значению (при смене пресета в паузе приходит новый
## Environment — для него база берётся заново).
func _base_ambient_color(env: Environment) -> Color:
	var env_id := env.get_instance_id()
	if not _ambient_color_bases.has(env_id):
		_ambient_color_bases[env_id] = env.ambient_light_color
	return _ambient_color_bases[env_id]


func _base_sky_contribution(env: Environment) -> float:
	var env_id := env.get_instance_id()
	if not _sky_contribution_bases.has(env_id):
		_sky_contribution_bases[env_id] = env.ambient_light_sky_contribution
	return float(_sky_contribution_bases[env_id])


func _base_fog_sky_affect(env: Environment) -> float:
	var env_id := env.get_instance_id()
	if not _fog_sky_bases.has(env_id):
		_fog_sky_bases[env_id] = env.fog_sky_affect
	return float(_fog_sky_bases[env_id])


## Плотность тумана: база пресета * суточный множитель. Кэш по instance_id, как
## у ambient: ресурс пресета в ResourceLoader общий, и без кэша значение «поедет»
## от кадра к кадру. Volumetric fog включён только на «Высоких», поэтому его
## плотность трогаем, лишь когда он реально работает.
func _apply_fog_density(env: Environment, factor: float) -> void:
	if not env.fog_enabled:
		return
	var env_id := env.get_instance_id()
	if not _fog_bases.has(env_id):
		_fog_bases[env_id] = Vector2(env.fog_density, env.volumetric_fog_density)
	var bases: Vector2 = _fog_bases[env_id]
	env.fog_density = bases.x * factor
	if env.volumetric_fog_enabled:
		env.volumetric_fog_density = bases.y * factor


func _blend_stop(stops: Array, from: int, to: int, blend: float) -> Color:
	var a: Color = stops[from]
	var b: Color = stops[to]
	return a.lerp(b, blend)


# ---------------------------------------------------------------------------
# Пресет из командной строки (замеры без записи настроек игрока)
# ---------------------------------------------------------------------------

## Имя пресета из user-аргументов: `--preset <name>` или `--preset=<name>`.
## Возвращает "" если флага нет (или после него ничего не стоит).
func _cli_preset_name() -> String:
	var args := OS.get_cmdline_user_args()
	for index in args.size():
		var arg := String(args[index])
		if arg == PRESET_FLAG:
			if index + 1 < args.size():
				return String(args[index + 1])
			return ""
		if arg.begins_with(PRESET_FLAG + "="):
			return arg.substr(PRESET_FLAG.length() + 1)
	return ""


## Применяет пресет из `--preset` и НЕ оставляет его в user://settings.cfg:
## apply_preset() всегда вызывает save_preset (и save_vsync), а замер не должен
## менять графику игрока. Поэтому файл настроек откатываем к исходным байтам
## (или удаляем, если его не было). Возвращает "" — флага нет или пресет
## неизвестен/недоступен на текущем рендере: тогда работает сохранённый выбор.
func _apply_cli_preset() -> String:
	var preset_name := _cli_preset_name()
	if preset_name.is_empty():
		return ""
	if not GraphicsSettings.has_preset(preset_name) \
			or not GraphicsSettings.is_preset_available(preset_name):
		push_warning("--preset %s: пресета нет или он недоступен на %s" % [
			preset_name, GraphicsSettings.get_renderer_kind(),
		])
		return ""

	var settings_path := GraphicsSettings.SETTINGS_PATH
	var had_file := FileAccess.file_exists(settings_path)
	var backup := PackedByteArray()
	if had_file:
		backup = FileAccess.get_file_as_bytes(settings_path)

	GraphicsSettings.apply_preset(preset_name, world_environment, sun)

	if had_file:
		var file := FileAccess.open(settings_path, FileAccess.WRITE)
		if file != null:
			file.store_buffer(backup)
			file.close()
	elif FileAccess.file_exists(settings_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(settings_path))

	print("[preset] override=%s (settings.cfg не изменён)" % preset_name)
	return preset_name


# ---------------------------------------------------------------------------
# Smoke test: реальные кадры долины + бюджет
# ---------------------------------------------------------------------------

func _finish_smoke_test() -> void:
	_smoke_test = false

	var avg_frame_ms := 1000.0 * _frame_time_sum / float(maxi(_measured_frames, 1))
	var avg_fps := 1000.0 / maxf(avg_frame_ms, 0.001)
	var viewport_size := get_viewport().get_visible_rect().size
	var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var primitives := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var objects := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	var vram_mb := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0)
	var rs_draw_calls := int(
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	)
	var rs_primitives := int(
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	)

	print("[smoke] adapter=%s" % RenderingServer.get_video_adapter_name())
	print("[smoke] adapter_os=%s" % str(OS.get_video_adapter_driver_info()))
	print("[smoke] api=%s" % RenderingServer.get_video_adapter_api_version())
	print("[smoke] renderer=%s preset=%s vsync=%s window_mode=%d" % [
		ProjectSettings.get_setting("rendering/renderer/rendering_method", "?"),
		GraphicsSettings.get_preset(),
		"on" if GraphicsSettings.get_vsync() else "off",
		DisplayServer.window_get_vsync_mode(),
	])
	print("[smoke] window=%dx%d" % [int(viewport_size.x), int(viewport_size.y)])
	print("[smoke] vram_mb=%.1f" % vram_mb)
	print("[smoke] frames=%d fps=%.1f frame_ms=%.2f engine_fps=%d" % [
		_measured_frames, avg_fps, avg_frame_ms, Engine.get_frames_per_second(),
	])
	print("[smoke] draw_calls=%d primitives=%d objects=%d" % [draw_calls, primitives, objects])
	print("[smoke] rs_draw_calls=%d rs_primitives=%d" % [rs_draw_calls, rs_primitives])

	var fps_ok := avg_fps >= BUDGET_MIN_FPS
	var draw_ok := draw_calls <= BUDGET_MAX_DRAW_CALLS
	var prim_ok := primitives < BUDGET_MAX_PRIMITIVES
	print("[smoke] budget: fps>=%.0f: %s (%.1f) | draw_calls<=%d: %s (%d) | primitives<%d: %s (%d)" % [
		BUDGET_MIN_FPS, "OK" if fps_ok else "FAIL", avg_fps,
		BUDGET_MAX_DRAW_CALLS, "OK" if draw_ok else "FAIL", draw_calls,
		BUDGET_MAX_PRIMITIVES, "OK" if prim_ok else "FAIL", primitives,
	])

	if fps_ok and draw_ok and prim_ok:
		print("[smoke] OK")
		get_tree().quit(0)
	else:
		print("[smoke] OVER BUDGET")
		get_tree().quit(2)
