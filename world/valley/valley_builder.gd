extends Node3D
## Процедурный блок-аут горной долины (Фаза 1, Шаг 2).
##
## Почему всё собирается кодом, а не узлами в .tscn:
##   * бюджет HD 8670M — draw_calls <= 250, primitives < 30 000;
##   * 400 отдельных MeshInstance3D — это 400 draw calls на пустом месте;
##   * поэтому вся статика (дом, заборы, сарай, лавка, горы) сливается
##     в SurfaceTool-батчи: 1 материал = 1 draw call (~15 батчей на всю долину);
##   * крупные готовые модели (мостик, трубы, киоск) ставятся узлами KvassModels:
##     они уже слиты по материалам, то есть 3–4 draw calls на модель;
##   * лес — 2 MultiMeshInstance3D из эталонных мешей KvassModels
##     (make_pine_tree_mesh / make_birch_tree_mesh, по одной поверхности),
##     то есть 2 draw calls на ~236 деревьев;
##   * горный хребет — один готовый меш make_mountain_ring_mesh(115) вместо
##     десятков отдельных пирамид: 1 draw call, 2160 треугольников.
##   * мелочь (трава, цветы, кусты, валуны) — 4 MultiMeshInstance3D из
##     KvassModels.make_*_mesh(): фабрика меша вызывается по одному разу на тип
##     и переиспользуется всеми инстансами, поэтому 1 тип = 1 draw call.
##
## Коллизии отдельным StaticBody3D с набором BoxShape3D: один физический объект
## на всю статику. Всё, что выше 0.7 м и должно мешать (стены, заборы, перила,
## столбы), помечено collide=true; тонкие декоративные настилы не мешают ходьбе.
## Исключение — мостик: у его настила верх на y = 0.22, поэтому настил, бортики
## перил и наклонные съезды у торцов получают коллайдеры (без съездов капсула
## игрока упирается в торец: в CharacterBody3D нет автоматического шага вверх).
## Земля — не плоскость, а сетка по terrain_height: холмы по периферии,
## вырезанная ложбина ручья и протоптанные ложбинки тропинок (ячейки у троп
## дробятся мельче, иначе шаг 2 м срезал бы их); её треугольники идут в тот же
## TerrainCollision одним ConcavePolygonShape3D, поэтому физика повторяет рельеф
## один в один.
##
## Текстуры (assets/textures, 256×256, бесшовные) кладутся на батчи в мировых
## координатах: UV считаются по позиции вершины (см. _world_uv_mesh), поэтому
## рисунок не растягивается на длинных брёвнах и не «плывёт» между коробками.

# --- Габариты дома героя ---
const HOUSE_HALF_W := 4.0
const HOUSE_FRONT_Z := 3.5
const HOUSE_BACK_Z := -3.5
const WALL_H := 3.0
const WALL_T := 0.2
const ROOF_RISE := 1.6
# Кровля: толщина и свес со всех сторон. Тонкий лист без свеса читается
# «парящей бумажкой», поэтому скаты толстые, а конёк и лобовые доски
# закрывают стыки.
const ROOF_THICKNESS := 0.2
const ROOF_OVERHANG := 0.5
## Одна текстура на 2 м мира.
const TEX_PER_METRE := 0.5

# --- Сруб: брёвна наружных стен (дом героя и дом Степана) ---
## Бревно диаметром 23 см, венец через 21.5 см: соседние брёвна слегка
## вминаются друг в друга (перекрытие ~1.5 см), поэтому между венцами нет щелей,
## а паз читается за счёт тени в жёлобе. Число венцов на стену 3 м — 14.
const LOG_RADIUS := 0.115
const LOG_PITCH := 0.215
## Выпуск концов брёвен за угол дома — «в обло»: на углах получаются чаши и
## перерубы, как у настоящего сруба, а не гладкая коробка.
const LOG_CORNER_OVERHANG := 0.32

# --- Зоны ---
const GARDEN_PLOT_X: Array[float] = [-7.0, -9.6, -12.2]
const GARDEN_PLOT_Z: Array[float] = [-2.4, 2.4]
const STREAM_Z := -20.0
## Мостик через ручей: длина вдоль Z, ширина вдоль X, верх настила.
const BRIDGE_LENGTH := 5.0
const BRIDGE_WIDTH := 2.4
const BRIDGE_DECK_TOP := 0.22

# --- Лесная стоянка на поляне за ручьём (Снимок 21) ---
## Лесная стоянка севернее мостика (z ≈ -32, x ≈ 0). Поляна вырезана из леса и
## травы (см. TREE_CLEAR_CIRCLES и VEGETATION_BLOCK_RECTS), а сам лагерь собран в
## те же батчи, что и вся статика: новых draw calls он не стоит, кроме одного
## OmniLight.
const CAMP_CENTER := Vector2(0.0, -32.0)
## Радиус кольца валунов вокруг кострища. Костёр внутри, скамейки снаружи.
const CAMP_RING_RADIUS := 1.75
## Свой поток случайных чисел: поляна не должна «прыгать» при правках леса.
const CAMP_SEED := 61021

# --- Рельеф долины: холмы, низинки и утопленный ручей ---
## Сетка земли 240 × 240 м (как прежняя плоскость) с шагом 2 м. Строки по Z
## дополнительно сгущаются вокруг ручья (TERRAIN_STREAM_ROWS): на 2-метровом
## шаге плоское дно и берега ложбины размылись бы в один треугольник.
const TERRAIN_SIZE := 240.0
const TERRAIN_STEP := 2.0
## Дополнительные строки сетки по Z (смещения от оси ручья).
const TERRAIN_STREAM_ROWS: Array[float] = [
	-3.0, -2.5, -2.0, -1.5, -1.0, -0.5, 0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0,
]
## Плоские зоны долины (x_min, z_min, x_max, z_max): двор с домом, огородом,
## колодцем и сараем; двор Степана с мастерской. Здесь высота строго 0.0.
const TERRAIN_FLAT_CENTER := Vector4(-18.0, -17.5, 30.0, 23.0)
## Полоса дороги: полотно, обочины, лавка, остановка и порталы тоннелей.
const TERRAIN_FLAT_ROAD := Vector4(-86.0, 52.0, 86.0, 69.0)
## Тропинки тоже плоские: полоса вдоль оси тропы — полотно плюс запас.
const TERRAIN_PATH_MARGIN := 1.6
## За сколько метров от плоской зоны рельеф плавно набирает полную высоту.
const TERRAIN_FLAT_FADE := 9.0
## Холмы нарастают по радиусу от TERRAIN_HILL_START до TERRAIN_HILL_FULL.
const TERRAIN_HILL_START := 16.0
const TERRAIN_HILL_FULL := 70.0
## Усиление амплитуды холмов к краям долины: за плоскими зонами двора, дороги
## и огорода рельеф становится выразительнее (плавный рост до 1.35× в лесу и
## у подножия хребта), а у центра остаётся прежним.
const TERRAIN_HILL_BOOST := 1.35

# --- Русло ручья ---
## Дно: -0.60 м, плоская песчано-галечная часть — 2 м шириной, береговой
## склон дотягивается до нуля на ±2.5 м от оси. Вода на -0.12 → глубина 0.48 м,
## игрок спокойно заходит в ручей.
const STREAM_BED_DEPTH := -0.60
const STREAM_BED_HALF := 1.0
const STREAM_BANK_HALF := 2.5
const STREAM_WATER_LEVEL := -0.12
## Полотно ручья по X: ±46 м. К концам ложбина выполаживается, поэтому вода
## уходит под грунт, а не висит стенкой на краю полотна.
const STREAM_HALF_LENGTH := 46.0
const ROAD_Z := 59.0
const STEPAN_HOUSE := Vector3(24.0, 0.0, 12.0)
const STEPAN_WORKSHOP := Vector3(18.5, 0.0, 18.5)
## Дед Степан стоит в открытом дворе у западной стены своего дома (x = 20.5),
## чуть в стороне от тропы. Раньше он был на (22.2, 15.9) — в зазоре 70 см между
## бревенчатой стеной дома (z = 15.1) и коричневой стенкой навеса (z = 15.8): там он
## стоял вплотную к обеим стенам, и к нему было не подойти. Позиция продублирована
## в valley.tscn (узел Stations/Stepan) — править надо оба места.
const STEPAN_NPC_POSITION := Vector3(19.4, 0.0, 14.4)
## Лицом в открытый двор на запад-юго-запад. Поворот −35° (лицом в +Z) упирался
## взглядом в заднюю стенку навеса и в угол сруба в полутора метрах — со двора
## игрок видел спину. Теперь Степан смотрит на двор и на тропу, по которой идут.
const STEPAN_NPC_YAW := -100.0
## Шаг площадок мастерской: печь 2.25 м (поленница справа) + зазоры.
const STATION_PAD_STEP := 2.7
const SHED_CENTER := Vector3(11.0, 0.0, -12.0)
const SHOP_CENTER := Vector3(6.0, 0.0, 55.0)
## Портал тоннеля на концах дороги: подножие хребта (R = 92) пересекает полотно
## (z = 59) на x ≈ ±70.5, поэтому проём ставим на x = ±70, а каменную обделку
## уводим на 2.3 м в глубь склона. Иначе дорога просто «влезала» в гору.
const TUNNEL_PORTAL_X := 70.0

## Колодец во дворе у дома героя: слева от крыльца, между домом и огородом.
## Проверено по планировке: до тропинки на огород (идёт от -1.2,8.2 к -7.5,-0.2)
## 2.3 м, до площадки-перекрёстка (край x = -2.8) 0.95 м, до забора огорода
## (z = ±4.6 при x < -5.4) 3 м, до ближней грядки (край x = -5.9) 1.3 м —
## колодец ничего не перекрывает.
const WELL_POSITION := Vector3(-4.6, 0.0, 7.6)
## Каменное кольцо колодца — r = 0.65, стойки козырька — ±0.82 (с ручкой),
## поэтому коллайдер-цилиндр r = 0.85 вмещает всю модель.
const WELL_COLLIDER_RADIUS := 0.85
const WELL_COLLIDER_HEIGHT := 1.2

# --- Жители и водяное колесо (Фаза 2) ---
## Баба Нина — у забора огорода, между колодцем и грядками. Проверено по
## планировке: до колодца 2.9 м, до забора (z = 4.6) 0.6 м, до тропинки на
## огород 2.2 м, до столба веранды 2.4 м — ничего не перекрывает, а игрок
## подходит со стороны площадки-перекрёстка. Лицом к двору (+X к дому).
const BABA_NINA_POSITION := Vector3(-6.2, 0.0, 5.2)
const BABA_NINA_YAW := 65.0
## Юбка Нины и опущенные руки вписаны в цилиндр r = 0.45.
const BABA_NINA_RADIUS := 0.45
## Платок Нины заканчивается на ~1.62 м — выше цилиндр не нужен.
const BABA_NINA_HEIGHT := 1.62
## Мастер Игнат — перед навесом мастерской: до края каменной площадки 1.6 м,
## до тропы на двор Степана 2.4 м. Под навес не заходит, станции (x 13.1…23.9
## при z = 18.5) не задевает, мастерская остаётся за спиной.
const MASTER_IGNAT_POSITION := Vector3(16.0, 0.0, 14.2)
## Лицом на юго-запад — к тропе, по которой идёт игрок.
const MASTER_IGNAT_YAW := -125.0
## Кожаный фартук шире туловища — цилиндр чуть больше, чем у Нины.
const MASTER_IGNAT_RADIUS := 0.47
## Кепка Игната — на ~1.80 м.
const MASTER_IGNAT_HEIGHT := 1.80

## Водяное колесо у мостика: центр на 3 м западнее края настила (мостик
## занимает x = ±1.2), так что с мостиком и его перилами не пересекается.
## Ось вращения — Z (меш колеса лежит в плоскости XY). Центр опущен на
## WATER_WHEEL_DIP ниже радиуса: низ лопастей уходит в воду (поверхность
## -0.12, низ на -0.30), но до дна ручья (-0.60) остаётся 0.3 м запаса.
const WATER_WHEEL_RADIUS := 1.6
const WATER_WHEEL_DIP := 0.30
const WATER_WHEEL_POSITION := Vector3(-4.2, WATER_WHEEL_RADIUS - WATER_WHEEL_DIP, -21.0)
## Вынос опор-козел вдоль оси колеса (Z): лопасти занимают по Z ±0.44, ступица
## ±0.53, поэтому козлы ставим за ними, чтобы не резать лопасти при вращении.
const WHEEL_SUPPORT_OFFSET := 0.66

## Реплики жителей: короткие, живые, без туториала и без наград. Окрошечный
## сорт в игре действительно «без сахара» и дороже классики — Нина как раз про
## это и рассказывает.
const BABA_NINA_LINES: Array[String] = [
	"Окрошечный квас, внучок, — он без сахара, на ржаном сусле. В жару пьётся, как вода, а в лавке за него дают больше.",
	"Сладкий квас — для гостей, кисленький — для дела. Вот и весь мой рецепт, а ты записывай.",
	"Сваришь такой — не разбавляй. Чем жарче день, тем дороже бутылка.",
]
const MASTER_IGNAT_LINES: Array[String] = [
	"Ремесло, сосед, не в силе — в чертеже. Нарисуй станок на бумаге, и руки уже не так нужны.",
	"Печь, котёл, бочку — всё это вяжут валы да ремни. Один ворот крутит, а цикл идёт сам.",
	"Начни с малого: тележка по рельсам, потом розлив на колесо. Глядишь, и останется тебе только за качеством следить.",
]

## Фаза 2.2: первый разговор с Игнатом отдаёт чертёж мешалки сусла (один раз).
const MASTER_IGNAT_GRANT := "auto_stirrer"
const MASTER_IGNAT_GRANT_LINE := "Держи чертёж мешалки: ворот с лопастями на крышку котла. Сусло остынет втрое быстрее, и стоять над паром с ковшом не придётся."

## Верх площадок-плит (перекрёсток, дорожка в огороде): 1.8 см над землёй —
## трава не прорастает сквозь настил, а игрок не спотыкается о торец.
## Ленты тропинок из PATH_SEGMENTS лежат на PATH_GROUND_LIFT — они повторяют
## протоптанную ложбинку, поэтому фиксированная высота им не подходит.
const PATH_TOP_Y := 0.018
## Толщина плиты: низ утоплен в землю, поэтому торцов не видно и щелей нет.
const PATH_THICKNESS := 0.03
## Ступень между перекрывающимися полотнами: две верхние грани на одной высоте
## мерцают (z-fighting), поэтому каждое следующее полотно выше на 2 мм.
const PATH_TIER_STEP := 0.002

# --- Протоптанная ложбинка тропинок -----------------------------------------
## Вдоль тропинок земля проседает на 8 см: полотно лежит чуть ниже луга, а
## обочины с травой мягко поднимаются, поэтому тропа читается протоптанной,
## а не наклеенной на плоскость. Глубина — плато по ширине полотна, затем
## спад на обочине TERRAIN_PATH_SHOULDER, а к торцам ложбинка плавно
## поднимается на TERRAIN_PATH_END: на стыках с площадками не остаётся ступеньки.
const TERRAIN_PATH_DEPTH := -0.08
const TERRAIN_PATH_SHOULDER := 0.5
const TERRAIN_PATH_END := 1.2
## Верх полотна тропинки над землёй: строго terrain_height + 0.015, поэтому
## полотно повторяет ложбинку и не висит над ней.
const PATH_GROUND_LIFT := 0.015
## Площадка-перекрёсток у веранды: ровный прямоугольник, под который заходят
## торцы тропинок — у крыльца нет клиньев травы и разорванных углов.
const PATH_PAD_CENTER := Vector2(0.0, 7.4)
const PATH_PAD_SIZE := Vector2(5.6, 2.8)

## Перекрытие стыков троп. Где торец одного сегмента упирается в соседнее
## полотно, лента и ложбинка продлеваются на PATH_JOIN_OVERLAP: иначе у обоих
## сегментов просадка у торца поднимается обратно к лугу, над стыком встаёт
## бугор, и трава прорастает поперёк тропы полосой (Снимок 23). 0.4 м — в
## пределах 0.35–0.5 м: перекрытие заведомо больше шага ленты, но не лезет на
## чужие площадки.
const PATH_JOIN_OVERLAP := 0.4
## Кэш продлений торцов по PATH_SEGMENTS: [[ext_a, ext_b], ...] в метрах.
var _path_join_ends: Array = []

## Тропинки: [точка A, точка B, ширина]. По этому же списку трава и камни
## понимают, где земля протоптана. Каждый торец утоплен в соседнее полотно,
## перекрёсток или пол постройки: на земле не торчит обрубок, а между
## тропинками не остаётся клина травы.
const PATH_SEGMENTS: Array = [
	# Перекрёсток у веранды -> север, к тропе на дорогу.
	[Vector3(0.0, 0.0, 8.4), Vector3(0.0, 0.0, 15.4), 1.8],
	# Перекрёсток -> огород: торец утоплен в дорожку между грядками.
	[Vector3(-1.2, 0.0, 8.2), Vector3(-7.5, 0.0, -0.2), 1.4],
	# Перекрёсток -> сарай: торец утоплен в дощатый пол сарая.
	[Vector3(2.0, 0.0, 8.2), Vector3(11.4, 0.0, -9.7), 1.4],
	# Тропа на дорогу -> навес мастерской. Торец упирается в западный край
	# каменной плиты мастерской (x = 12.2): полотно было длиной до 20.4 и лежало
	# поверх плиты (верх дорожки 0.018 против 0.006 у камня), то есть земля
	# наезжала на камень. Обрезаем в 19 см от края — тропа доходит до плиты
	# между столбами навеса, а игрок дальше идёт по камню к печи.
	[Vector3(0.6, 0.0, 18.9), Vector3(11.9, 0.0, 17.2), 1.5],
	# Тропа на дорогу -> лавка (торец утоплен в площадку у киоска).
	[Vector3(0.0, 0.0, 14.6), Vector3(5.0, 0.0, 54.6), 1.8],
	# Двор -> ручей: торец утоплен в грунт ложбины у мостика. Конец тропы
	# держим на бровке берега (2.8 м от оси): дальше начинается склон ложбины,
	# и плоское полотно повисло бы над ним.
	[Vector3(7.2, 0.0, -1.7), Vector3(0.0, 0.0, -17.2), 1.2],
]

# --- Растительность и камни (MultiMesh) ---
const VEGETATION_SEED := 48271
## Трава растёт по всей долине, а не только пятачком у двора: диск радиусом
## 86 м достаёт до подножия хребта (92 м), поэтому луга больше не голые.
## GRASS_TARGET — общее число пучков (густые площадки GRASS_AREAS + диск),
## а GRASS_RADIUS_POWER даёт лёгкий спад плотности к дальним краям:
## r = R * u^0.68, то есть у центра трава гуще, чем у леса.
const GRASS_RADIUS := 86.0
const GRASS_TARGET := 3000
const GRASS_RADIUS_POWER := 0.68
const GRASS_SCALE := Vector2(0.75, 1.35)
const FLOWER_SCALE := Vector2(0.85, 1.25)
const BUSH_SCALE := Vector2(0.70, 1.20)
const ROCK_SCALE := Vector2(0.60, 1.60)
## Обочина тропинки, на которую не заходят кусты и валуны (крона куста шире
## его центра, поэтому одной полуширины полотна мало).
const PATH_CLEARANCE := 0.8

## Где мелочи не место: (x_min, z_min, x_max, z_max) — дом с верандой, дом
## Степана, сарай, каменная площадка мастерской, киоск лавки, дорожка в огороде,
## колодец, жители (Баба Нина, Мастер Игнат).
const VEGETATION_BLOCK_RECTS: Array = [
	Vector4(-4.6, -4.1, 4.6, 6.9),
	Vector4(20.0, 8.5, 28.1, 15.6),
	Vector4(7.5, -15.1, 14.5, -8.9),
	Vector4(11.7, 15.2, 25.3, 21.8),
	Vector4(2.8, 53.6, 9.4, 58.6),
	Vector4(-13.3, -0.6, -5.9, 0.6),
	Vector4(-5.4, 6.8, -3.8, 8.4),
	Vector4(-6.9, 4.5, -5.5, 5.9),     # Баба Нина у забора огорода
	Vector4(15.3, 13.5, 16.7, 14.9),   # Мастер Игнат перед навесом
	Vector4(-6.3, 63.1, -1.7, 65.7),   # Павильон остановки на обочине
	# Поляна лесной стоянки за ручьём (Снимок 21): кострище, скамейки, поленница
	# и ульи. Трава, кусты и случайные валуны не лезут в костёр и под скамейки.
	Vector4(-8.0, -40.0, 11.5, -26.0),
]

## Площадки травы: [центр (x, z), размер (x, z), сколько]. Гуще всего — двор
## у дома, забор с грядками, берега ручья и обочина тропинки к лавке.
## Передний план (двор, бока дома, тропа к лавке) густой: трава там ближе всего
## к камере и именно она «делает» картинку.
const GRASS_AREAS: Array = [
	[Vector2(0.0, 9.5), Vector2(15.0, 8.0), 92],
	[Vector2(-7.6, 0.0), Vector2(5.0, 13.0), 47],
	[Vector2(7.6, 0.0), Vector2(5.0, 13.0), 47],
	[Vector2(0.0, -9.5), Vector2(17.0, 8.0), 56],
	[Vector2(-15.8, 0.0), Vector2(2.6, 10.0), 14],
	[Vector2(-10.0, -6.0), Vector2(10.0, 2.6), 14],
	[Vector2(-10.0, 6.0), Vector2(10.0, 2.6), 14],
	[Vector2(0.0, -26.0), Vector2(58.0, 3.0), 24],
	[Vector2(0.0, -14.0), Vector2(58.0, 3.0), 24],
	[Vector2(2.3, 33.0), Vector2(7.0, 34.0), 48],
	[Vector2(6.0, 51.0), Vector2(12.0, 6.0), 25],
]

## Полевые цветы растут группками по 4–7 у дома, грядок, ручья и тропинки.
const FLOWER_CLUSTERS: Array = [
	Vector2(-4.2, 8.4), Vector2(3.6, 7.8), Vector2(6.6, 6.2), Vector2(-6.6, 7.0),
	Vector2(-8.6, 5.6), Vector2(-8.4, -5.8), Vector2(-13.6, 3.6), Vector2(-13.8, -3.4),
	Vector2(-10.6, 5.8), Vector2(-11.0, -6.0), Vector2(-16.4, 1.4), Vector2(-16.2, -3.2),
	Vector2(1.8, -14.6), Vector2(-7.2, -15.4), Vector2(12.4, -16.2), Vector2(-15.0, -24.8),
	Vector2(1.2, 19.6), Vector2(4.4, 27.0), Vector2(2.6, 41.0),
	Vector2(2.2, 47.0), Vector2(6.2, 46.4),
]

## Кустики: вдоль заборов, у берегов ручья, за мастерской и возле лавки.
const BUSH_AREAS: Array = [
	[Vector2(-15.6, 0.0), Vector2(2.0, 9.0), 4],
	[Vector2(-10.0, -6.4), Vector2(9.0, 2.0), 4],
	[Vector2(-10.0, 6.4), Vector2(9.0, 2.0), 4],
	[Vector2(0.0, -25.0), Vector2(46.0, 3.0), 5],
	[Vector2(0.0, -15.0), Vector2(46.0, 3.0), 5],
	[Vector2(18.5, 23.2), Vector2(12.0, 2.2), 4],
	[Vector2(6.0, 51.4), Vector2(12.0, 4.0), 4],
	[Vector2(6.6, 7.2), Vector2(3.0, 2.0), 2],
]

## Камни: берега ручья (южный/северный) и обочины дороги; склоны гор — кольцом.
const ROCK_AREAS: Array = [
	[Vector2(0.0, -22.6), Vector2(52.0, 3.4), 8],
	[Vector2(0.0, -17.4), Vector2(52.0, 3.4), 8],
	[Vector2(0.0, 62.6), Vector2(60.0, 1.6), 5],
	[Vector2(0.0, 55.4), Vector2(60.0, 1.4), 4],
]

# --- Лес / горы ---
## Лес густой: 236 деревьев вместо прежних 138 (1.71×) — за двором и за ручьём
## больше не остаётся голых зелёных полей. Меши по ~300 треугольников, то есть
## весь лес — ~70k tris в двух draw calls; на бюджете high это незаметно
## (52–66 FPS при 174k).
const PINE_COUNT := 152
const BIRCH_COUNT := 84
## Доля посадок, принудительно уведённых в северную половину кольца (z < 0):
## именно за ручьём (z < -22) лес должен читаться стеной, когда игрок выходит с
## мостика. Остальные деревья сажаются равномерно по всему кольцу.
const NORTH_FOREST_BIAS := 0.35
const FOREST_SEED := 20261226
const TREE_MIN_RADIUS := 22.0
## Внешняя кромка леса ближе к подножию хребта (92 м): между лесом и горами
## остаётся только узкая полоса луга, а не пустая зелёная равнина.
const TREE_MAX_RADIUS := 58.0
## Эталонные меши KvassModels высокие сами по себе (ель 7.6 м, берёза 6.7 м),
## поэтому масштаб держим около единицы: разброс даёт 5.2–8.2 м, то есть тот же
## рост, что был у составных примитивов.
const TREE_SCALE := Vector2(0.78, 1.08)

## Радиус гребня хребта. Подножие меша — radius * (1 - 0.20) = 92 м,
## внешний склон — radius * 1.13 = 130 м, гребень от ~25 м, пики до ~62 м.
const MOUNTAIN_RING_RADIUS := 115.0
## Доля радиуса, где начинается склон (первая строка меша хребта).
const MOUNTAIN_FOOT_FRACTION := 0.80

const TREE_CLEAR_CIRCLES: Array = [
	[Vector2(0.0, 0.0), 13.5],      # дом с верандой и двором
	[Vector2(11.0, -12.0), 8.0],    # сарай
	[Vector2(-9.5, 0.0), 7.0],      # огород
	[Vector2(24.0, 12.0), 9.0],     # двор Степана
	[Vector2(18.5, 18.5), 8.5],     # мастерская
	[Vector2(6.0, 55.0), 9.0],      # лавка
	[Vector2(0.0, 59.0), 7.0],      # дорога у лавки
	[Vector2(-4.0, 64.5), 3.4],     # павильон остановки на обочине
	# Поляна с лесной стоянкой за ручьём: стволы не растут прямо в кострище и
	# вокруг ульев, поэтому с мостика поляна читается просветом в лесу.
	[Vector2(1.5, -33.0), 10.0],
]

# --- Лесной сбор (ингредиенты для новых сортов кваса) ---
## Точки сбора живут в том же кольце, что и лес: двор, дорогу, тропинки и
## ложбину ручья отсекает та же проверка _tree_blocked, что и стволы деревьев.
## Каждая точка сажается строго на terrain_height(x, z), а над водой ручья
## (STREAM_WATER_LEVEL = -0.12) держится запас FORAGE_WATER_MARGIN.
## Смесь видов идёт по кругу, поэтому 14 точек дают 5 / 5 / 4 по ягодам,
## грибам и травам — без случайных перекосов.
const FORAGE_SEED := 51877
const FORAGE_TARGET := 14
## Кольцо чуть уже лесного (TREE_MIN_RADIUS..TREE_MAX_RADIUS): сбор стоит
## рядом со стволами, но не на голой кромке луга у подножия хребта.
const FORAGE_MIN_RADIUS := 24.0
const FORAGE_MAX_RADIUS := 52.0
## Минимальная дистанция между точками: игрок собирает их по одной, и они
## не сливаются в один куст.
const FORAGE_SPACING := 5.5
## Сфера-коллайдер: луч [E] ловит кустик с любой стороны и на склоне.
const FORAGE_COLLIDER_RADIUS := 0.45
const FORAGE_COLLIDER_HEIGHT := 0.35
## Точка не ставится в воду и вплотную к стволу: её должно быть видно.
const FORAGE_WATER_MARGIN := 0.08
const FORAGE_TRUNK_CLEARANCE := 1.4
## Вид сбора: [item_id, display_name, amount, scale_min, scale_max].
## display_name совпадает с data/items/*.tres — подсказка [E] читается как
## «Собрать: Лесные ягоды» без похода в базу предметов.
const FORAGE_KINDS: Array = [
	[&"forest_berries", "Лесные ягоды", 2, 0.90, 1.15],
	[&"forest_mushrooms", "Лесные грибы", 1, 0.85, 1.10],
	[&"wild_herbs", "Дикие травы", 2, 0.90, 1.20],
]

var _batches: Dictionary = {}
var _colliders: Array[Dictionary] = []
## Треугольники земли для ConcavePolygonShape3D (TerrainCollision): строятся
## вместе с мешем рельефа, чтобы физика ходила ровно по тем же холмам.
var _ground_faces := PackedVector3Array()
## Позиции стволов (x, z), уже поставленных лесом: по ним точки сбора не
## прячутся в коре. Заполняется в _build_forest, читается в _build_forage.
var _forest_trunks: Array[Vector2] = []
## Уже уложенные полотна дорожек (2D-прямоугольники + ступень высоты): по ним
## считается, кому какую высоту дать, чтобы не было копланарных граней.
var _path_rects: Array[Dictionary] = []
var _materials: Dictionary = {}
## Материал ручья: valley.gd двигает у него uv1_offset — вода «течёт» без
## пересборки меша и без шейдеров.
var water_material: StandardMaterial3D
## Водяное колесо: valley.gd вращает этот узел вокруг локальной оси Z, поэтому
## ссылку отдаём наружу так же, как материал ручья.
var water_wheel: Node3D
## Материал окон: valley.gd вечером и ночью включает у него тёплую эмиссию,
## чтобы в домах «загорался» свет. Днём энергия плавно уходит в ноль.
var glass_material: StandardMaterial3D

var _unit_box := BoxMesh.new()
var _unit_cyl := CylinderMesh.new()
var _unit_prism := PrismMesh.new()


func _ready() -> void:
	_setup_units()
	_setup_materials()
	_build_ground()
	_build_house()
	_build_garden()
	_build_well()
	_build_shed()
	_build_stream()
	# Поляна за ручьём ставится в батчи статики, поэтому до _commit_batches.
	_build_campfire_clearing()
	_build_stepan_yard()
	_build_road_and_shop()
	_build_road_tunnels()
	_build_paths()
	_build_mountains()
	_commit_batches()
	_commit_collision()
	_build_forest()
	_build_vegetation()
	# Лесной сбор ставится после леса: точки ищут свободные места рядом со
	# стволами (см. _forest_trunks) и не прячутся в коре.
	_build_forage()
	# Жители и водяное колесо — отдельными узлами (готовые модели Phase2Props),
	# в батчи не идут: их немного, а колесо ещё и вращается.
	_build_phase2_props()


# ---------------------------------------------------------------------------
# Батчи и примитивы
# ---------------------------------------------------------------------------

func _setup_units() -> void:
	_unit_box.size = Vector3.ONE
	_unit_cyl.top_radius = 0.5
	_unit_cyl.bottom_radius = 0.5
	_unit_cyl.height = 1.0
	_unit_cyl.radial_segments = 8
	_unit_cyl.rings = 1
	_unit_prism.size = Vector3.ONE
	_unit_prism.left_to_right = 0.5


func _setup_materials() -> void:
	# Бесшовные 256×256 из assets/textures. albedo_color работает как множитель,
	# поэтому цвет берём «tex → старый цвет»: палитра долины не меняется, но
	# появляется лёгкая фактура вместо пластиковых плоскостей.
	var grass_tex := _load_texture("grass_tile.png")
	var dirt_tex := _load_texture("dirt_tile.png")
	var wood_tex := _load_texture("wood_tile.png")
	var stone_tex := _load_texture("stone_tile.png")
	var water_tex := _load_texture("water_tile.png")
	# Карты нормалей 512×512 к тем же тайлам: albedo остаётся прежним, но
	# плоскость получает рельеф от направленного света (швы досок, стыки камней,
	# комья грунта). Нет импорта — null, материал просто останется плоским.
	var dirt_normal := _load_texture("dirt_tile_normal.png")
	var wood_normal := _load_texture("wood_tile_normal.png")
	var stone_normal := _load_texture("stone_tile_normal.png")
	var water_normal := _load_texture("water_tile_normal.png")

	_materials["grass"] = _material(Color(1.0, 1.0, 1.0), 0.95, 0.0, grass_tex)
	_materials["dirt"] = _material(Color(1.0, 1.0, 1.0), 0.90, 0.0, dirt_tex, dirt_normal, 1.3)
	# Тропа светлее дороги: тот же грунт с «выгоревшим» множителем.
	_materials["path"] = _material(
		Color(1.22, 1.16, 1.02), 0.90, 0.0, dirt_tex, dirt_normal, 1.3
	)
	_materials["soil"] = _material(Color(0.62, 0.55, 0.45), 0.95, 0.0, dirt_tex, dirt_normal, 1.3)
	_materials["wood"] = _material(Color(1.0, 1.0, 1.0), 0.90, 0.0, wood_tex, wood_normal, 1.3)
	_materials["wood_light"] = _material(
		Color(1.22, 1.35, 1.42), 0.90, 0.0, wood_tex, wood_normal, 1.3
	)
	_materials["wood_dark"] = _material(
		Color(0.63, 0.65, 0.74), 0.90, 0.0, wood_tex, wood_normal, 1.3
	)
	# Белой штукатурки в долине больше нет: обе избы — бревенчатые срубы, стена-
	# основа под брёвнами красится в wood_dark, поэтому «щели» читаются пазом.
	# Кровля — тот же деревянный тёс, только подкрашенный (шифер/дранка).
	_materials["roof"] = _material(Color(0.96, 0.70, 0.91), 0.90, 0.0, wood_tex, wood_normal)
	_materials["roof_green"] = _material(
		Color(0.54, 1.08, 1.30), 0.90, 0.0, wood_tex, wood_normal
	)
	_materials["stone"] = _material(
		Color(0.95, 0.95, 0.95), 0.92, 0.0, stone_tex, stone_normal, 1.3
	)
	# Тёмный камень: тот же тайл, но с тёмным множителем — обделка тоннеля
	# уходит в тень, а снаружи портал остаётся светлым камнем.
	_materials["stone_dark"] = _material(
		Color(0.46, 0.47, 0.51), 0.95, 0.0, stone_tex, stone_normal, 1.3
	)
	# Природные поверхности не должны блестеть пластиком (ресерч RV There Yet:
	# у травы, земли и дорог там матовый блик, зеркалит только вода). Roughness
	# 0.94 почти гасит зеркальную составляющую, а metallic_specular 0.10 убирает
	# остаточный блик даже на мокром грунте у ручья — плоскость читается
	# «рыхлой», а не лакированной.
	for key in ["grass", "dirt", "path", "soil"]:
		var matte: StandardMaterial3D = _materials[key]
		matte.roughness = 0.94
		matte.metallic_specular = 0.10
	# Трипланар по позиции вершины: у склонов холмов и берегов ручья грань
	# смотрит вверх-вбок, и запечённые мировые UV тянули бы рисунок вдоль
	# обрыва. Трипланар проецирует тайл по трём осям, поэтому плотность
	# текстуры одинакова на любой крутизне. uv1_scale держим равным
	# TEX_PER_METRE: по умолчанию трипланар берёт 1 тайл на 1 м, а запечённые
	# UV — 1 тайл на 2 м, без этого рисунок стал бы вдвое мельче.
	# Батчи лежат в начале координат, поэтому локальные оси = мировые.
	for key in ["grass", "dirt", "path", "stone", "stone_dark"]:
		var triplanar: StandardMaterial3D = _materials[key]
		triplanar.uv1_triplanar = true
		triplanar.uv1_triplanar_sharpness = 2.0
		triplanar.uv1_scale = Vector3.ONE * TEX_PER_METRE
	# Вода ловит блики: roughness 0.48 вместо матовых 0.85 — на глади появляется
	# отражение неба и солнечная дорожка. Рябь по-прежнему в текстуре, а «течение»
	# даёт сдвиг uv1_offset в valley.gd. Нормаль слабее (0.8), иначе рябь на
	# плоской глади читается слишком «объёмно».
	_materials["water"] = _material(
		Color(0.86, 0.98, 1.0), 0.48, 0.0, water_tex, water_normal, 0.8
	)
	# Оконное стекло — полупрозрачное. Раньше это была тёмная непрозрачная
	# пластина, из-за которой из дома не было видно улицы, а снаружи окна
	# читались «заколоченными». Теперь: alpha 0.28, гладкое (roughness 0.1),
	# без металлика и двустороннее — снаружи и изнутри один и тот же вид.
	# Тень такой батч не отбрасывает (см. _commit_batches).
	var glass := _material(Color(0.72, 0.85, 0.92, 0.28), 0.1, 0.0)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Эмиссия настроена заранее, но выключена: valley.gd плавно «зажигает»
	# окна с наступлением сумерек (см. _update_window_glow).
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.78, 0.45)
	glass.emission_energy_multiplier = 0.0
	_materials["glass"] = glass
	glass_material = glass
	# Тёплое светлое дерево для мебели в доме героя: плоский цвет без тайла
	# пола, иначе стол сливался с дощатым настилом и читался «куском пола».
	_materials["wood_warm"] = _material(Color(0.93, 0.75, 0.52), 0.82, 0.0)
	# Декор на полках: глиняная посуда и тёмное стекло бутылок кваса.
	_materials["clay"] = _material(Color(0.80, 0.47, 0.33), 0.80, 0.0)
	var bottle := _material(Color(0.42, 0.24, 0.08, 0.78), 0.10, 0.0)
	bottle.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bottle.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials["bottle"] = bottle
	# Задник тоннеля: матовый чёрный без освещения — проём читается как
	# уходящая в гору тьма, а не как серая заглушка.
	var tunnel_dark := _material(Color(0.02, 0.02, 0.025), 1.0, 0.0)
	tunnel_dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_materials["tunnel_dark"] = tunnel_dark
	_materials["metal"] = _material(Color(0.45, 0.47, 0.50), 0.4, 0.7)
	_materials["lamp"] = _material(Color(0.85, 0.72, 0.42), 0.4, 0.0)
	_materials["lamp"].emission_enabled = true
	_materials["lamp"].emission = Color(1.0, 0.78, 0.42)
	_materials["lamp"].emission_energy_multiplier = 1.8
	water_material = _materials["water"]


## Текстура из assets/textures. Нет импорта (.godot/imported) — вернём null:
## материал останется плоским, но игра не упадёт.
func _load_texture(file_name: String) -> Texture2D:
	var path := "res://assets/textures/%s" % file_name
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _material(color: Color, roughness: float, metallic: float,
		texture: Texture2D = null, normal: Texture2D = null,
		normal_scale: float = 1.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	if texture != null:
		material.albedo_texture = texture
		material.texture_repeat = true
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if normal != null:
		material.normal_enabled = true
		material.normal_texture = normal
		material.normal_scale = normal_scale
	return material


func _add(key: String, mesh: Mesh, xform: Transform3D) -> void:
	var tool: SurfaceTool = _batches.get(key)
	if tool == null:
		tool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batches[key] = tool
	tool.append_from(mesh, 0, xform)


## Коробка: блок-аут-кирпичик всей долины.
func _block(key: String, center: Vector3, size: Vector3,
		yaw_deg := 0.0, pitch_deg := 0.0, roll_deg := 0.0, collide := false) -> void:
	# Масштаб обязательно ДО поворота (R * S), иначе Basis.scaled() растягивает
	# повёрнутую коробку вдоль мировых осей: наклонные скаты кровли от такого
	# «сплющивания» превращались в горизонтальные крылья, висящие над фронтонами.
	var basis := Basis.from_euler(Vector3(
		deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), deg_to_rad(roll_deg)
	)) * Basis.from_scale(size)
	_add(key, _unit_box, Transform3D(basis, center))
	if collide:
		_collide(center, size, deg_to_rad(yaw_deg))


## Треугольная призма — двускатные фронтоны и крыши.
func _prism_block(key: String, center: Vector3, size: Vector3, yaw_deg := 0.0) -> void:
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_deg)) * Basis.from_scale(size)
	_add(key, _unit_prism, Transform3D(basis, center))


func _cyl_block(key: String, center: Vector3, radius: float, height: float, yaw_deg := 0.0) -> void:
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_deg)).scaled(Vector3(radius * 2.0, height, radius * 2.0))
	_add(key, _unit_cyl, Transform3D(basis, center))


func _collide(center: Vector3, size: Vector3, yaw := 0.0, pitch := 0.0) -> void:
	_colliders.append({"center": center, "size": size, "yaw": yaw, "pitch": pitch})


## Готовая модель из KvassModels: ставим отдельным узлом (модели уже слиты
## по материалам, поэтому это несколько draw calls, а не сотни).
func _place_model(model: Node3D, position: Vector3, yaw_deg := 0.0) -> Node3D:
	model.position = position
	model.rotation_degrees.y = yaw_deg
	add_child(model)
	return model


func _commit_batches() -> void:
	var holder := Node3D.new()
	holder.name = "MergedGeometry"
	add_child(holder)
	for key in _batches:
		var tool: SurfaceTool = _batches[key]
		var material: Material = _materials.get(key)
		if material != null:
			tool.set_material(material)
		var mesh := tool.commit()
		if mesh == null:
			continue
		# Текстурированным батчам пересчитываем UV в мировых метрах: у коробок
		# UV всегда 0..1 на грань, поэтому без этого рисунок растягивался бы на
		# 12-метровой плите и «кипел» на 10-сантиметровом столбе.
		if material != null and _has_texture(material):
			mesh = _world_uv_mesh(mesh, material)
		var instance := MeshInstance3D.new()
		instance.name = "Batch_%s" % key
		instance.mesh = mesh
		# Полупрозрачные батчи (стёкла, бутылки) тень не отбрасывают: иначе
		# окна рисуют на земле и стенах серые прямоугольники, а теневой проход
		# считает геометрию, которую всё равно видно насквозь.
		var standard := material as StandardMaterial3D
		if standard != null and standard.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(instance)
	_batches.clear()


func _has_texture(material: Material) -> bool:
	var standard := material as StandardMaterial3D
	return standard != null and standard.albedo_texture != null


## Плоская проекция UV по доминирующей оси нормали: получается «трипланар»,
## запечённый в UV (Compatibility-рендер трипланар в шейдере не умеет), и одна
## и та же плотность текстуры по всей долине.
func _world_uv_mesh(mesh: Mesh, material: Material) -> Mesh:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	if normals.size() != verts.size():
		return mesh
	var uvs := PackedVector2Array()
	uvs.resize(verts.size())
	for i in verts.size():
		var point := verts[i]
		var normal := normals[i]
		var ax := absf(normal.x)
		var ay := absf(normal.y)
		var az := absf(normal.z)
		if ay >= maxf(ax, az):
			uvs[i] = Vector2(point.x, point.z) * TEX_PER_METRE
		elif ax >= az:
			uvs[i] = Vector2(point.z, point.y) * TEX_PER_METRE
		else:
			uvs[i] = Vector2(point.x, point.y) * TEX_PER_METRE
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var baked := ArrayMesh.new()
	baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# add_surface_from_arrays материал не переносит — возвращаем его вручную,
	# иначе весь батч отрендерился бы дефолтным белым.
	baked.surface_set_material(0, material)
	return baked


func _commit_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "TerrainCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	# Рельеф — один ConcavePolygonShape3D по тем же треугольникам, что у меша:
	# игрок ходит точно по холмам и спускается на дно ручья.
	if not _ground_faces.is_empty():
		var ground_shape := ConcavePolygonShape3D.new()
		ground_shape.set_faces(_ground_faces)
		var ground_node := CollisionShape3D.new()
		ground_node.name = "GroundShape"
		ground_node.shape = ground_shape
		body.add_child(ground_node)
	for entry in _colliders:
		var shape := BoxShape3D.new()
		shape.size = entry["size"]
		var node := CollisionShape3D.new()
		node.shape = shape
		# pitch нужен только наклонным съездам мостика; у стен и заборов он 0.
		node.transform = Transform3D(
			Basis.from_euler(Vector3(float(entry["pitch"]), float(entry["yaw"]), 0.0)),
			entry["center"])
		body.add_child(node)
	_colliders.clear()


## Отдельный StaticBody3D с одним CylinderShape3D — для круглых предметов
## (кадка): коробка-по-осям дала бы выступающие углы и «зацепы» по краям.
## center — центр основания, как у _cyl_block; высота отсчитывается вверх.
func _cylinder_collision(center: Vector3, radius: float, height: float,
		node_name: String) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var node := CollisionShape3D.new()
	node.name = "%sShape" % node_name
	node.shape = shape
	node.position = center + Vector3(0.0, height * 0.5, 0.0)
	body.add_child(node)
	add_child(body)


# ---------------------------------------------------------------------------
# Земля, рельеф и ручей
# ---------------------------------------------------------------------------

## Высота рельефа в мировых координатах. В центре долины (двор, огород, дом
## Степана, мастерская, тропинки, дорога, тоннели) — строго 0.0; к периферии
## нарастают плавные холмы; вокруг оси ручья вырезана ложбина до -0.60, а вдоль
## тропинок земля мягко проседает на TERRAIN_PATH_DEPTH.
func terrain_height(x: float, z: float) -> float:
	var flat := smoothstep(0.0, TERRAIN_FLAT_FADE, _flat_distance(x, z))
	return _hill_height(x, z) * flat + _stream_carve(x, z) + _path_sink(x, z)


## Просадка земли под тропинками: плато глубиной TERRAIN_PATH_DEPTH на ширине
## полотна, мягкая обочина TERRAIN_PATH_SHOULDER и плавный подъём к торцам на
## TERRAIN_PATH_END. Берём самую глубокую из всех троп — на перекрёстках
## ложбинки сливаются без ступеньки. Торцы, которые упираются в соседнее
## полотно, продлены на PATH_JOIN_OVERLAP: иначе над стыком двух сегментов
## земля вспучивается бугром, лента идёт над ним хордой, и поперёк тропы
## проступает полоса травы.
func _path_sink(x: float, z: float) -> float:
	var sink := 0.0
	var joins := _path_join_extensions()
	for i in PATH_SEGMENTS.size():
		var path: Array = PATH_SEGMENTS[i]
		var a := Vector2(path[0].x, path[0].z)
		var b := Vector2(path[1].x, path[1].z)
		var ab := b - a
		var length_squared := ab.length_squared()
		if length_squared < 0.0001:
			continue
		var length := sqrt(length_squared)
		var dir := ab / length
		var rel := Vector2(x, z) - a
		var along := rel.dot(dir)
		# Поперечная дистанция до оси тропы: профиль одинаков для любого наклона
		# отрезка, без разрывов на стыках соседних полотен.
		var lateral := absf(rel.x * dir.y - rel.y * dir.x)
		var half_width := float(path[2]) * 0.5
		var across := 1.0
		if lateral > half_width:
			across = 1.0 - smoothstep(
				0.0, TERRAIN_PATH_SHOULDER, lateral - half_width)
		# К торцам ложбинка поднимается до нуля: полотно встречает площадку или
		# пол постройки без ступеньки, а за торцом земля снова ровная. На стыке
		# с соседним сегментом торец продлён — ложбинка идёт насквозь.
		var ext: Array = joins[i]
		var edge := minf(along + float(ext[0]), length + float(ext[1]) - along)
		var ends := smoothstep(0.0, TERRAIN_PATH_END, maxf(edge, 0.0))
		sink = minf(sink, TERRAIN_PATH_DEPTH * across * ends)
	return sink


## Продления торцов троп: торец — стык, если в пределах PATH_JOIN_OVERLAP
## проходит ось другого сегмента (сегменты сходятся торцом в торец или
## T-образно). Считается один раз, PATH_SEGMENTS — константа.
func _path_join_extensions() -> Array:
	if not _path_join_ends.is_empty():
		return _path_join_ends
	for i in PATH_SEGMENTS.size():
		var path: Array = PATH_SEGMENTS[i]
		var ends := [0.0, 0.0]
		for which in 2:
			var point: Vector3 = path[which]
			var flat := Vector2(point.x, point.z)
			for j in PATH_SEGMENTS.size():
				if j == i:
					continue
				var other: Array = PATH_SEGMENTS[j]
				var a: Vector3 = other[0]
				var b: Vector3 = other[1]
				if _distance_to_segment(flat, Vector2(a.x, a.z), Vector2(b.x, b.z)) \
						<= PATH_JOIN_OVERLAP:
					ends[which] = PATH_JOIN_OVERLAP
					break
		_path_join_ends.append(ends)
	return _path_join_ends


## Насколько точка далека от плоских зон долины (0 внутри зоны).
func _flat_distance(x: float, z: float) -> float:
	var distance := _rect_distance(x, z, TERRAIN_FLAT_CENTER)
	distance = minf(distance, _rect_distance(x, z, TERRAIN_FLAT_ROAD))
	# Тропинки плоские по периферии: холмы не должны проходить по ложбинке
	# тропы. Сама ложбинка вырезается отдельно — см. _path_sink.
	for path in PATH_SEGMENTS:
		var a: Vector3 = path[0]
		var b: Vector3 = path[1]
		var along := _distance_to_segment(Vector2(x, z), Vector2(a.x, a.z), Vector2(b.x, b.z))
		distance = minf(distance,
			maxf(0.0, along - float(path[2]) * 0.5 - TERRAIN_PATH_MARGIN))
	# Ложбина ручья — тоже плоская зона: холмы не должны поднимать воду на берег.
	var stream_band := maxf(
		maxf(absf(z - STREAM_Z) - 4.8, absf(x) - STREAM_HALF_LENGTH), 0.0)
	return minf(distance, stream_band)


## Расстояние от точки до прямоугольника (0 внутри).
func _rect_distance(x: float, z: float, rect: Vector4) -> float:
	var dx := maxf(maxf(rect.x - x, x - rect.z), 0.0)
	var dz := maxf(maxf(rect.y - z, z - rect.w), 0.0)
	return sqrt(dx * dx + dz * dz)


## Плавные синусно-шумовые холмы и низинки: примерно от -0.5 до +3.0 м,
## амплитуда растёт от центра долины к лесу и подножию хребта, а к краям
## долины дополнительно усиливается в TERRAIN_HILL_BOOST раз.
func _hill_height(x: float, z: float) -> float:
	var radius := sqrt(x * x + z * z)
	var ramp := smoothstep(TERRAIN_HILL_START, TERRAIN_HILL_FULL, radius)
	# Три несовпадающие волны: длинная «складка» долины, средние бугры и мелкая
	# рябь. Сумма ограничена ±1.7, поэтому высота лежит в [-0.5, 2.9] * ramp.
	var wave := sin(x * 0.085 + 1.4) * cos(z * 0.068 - 0.7) * 0.95
	wave += sin(x * 0.145 - z * 0.118 + 2.2) * 0.45
	wave += cos(x * 0.047 + z * 0.061 + 0.9) * 0.30
	var boost := lerpf(1.0, TERRAIN_HILL_BOOST,
		smoothstep(TERRAIN_HILL_START, TERRAIN_HILL_FULL, radius))
	return ramp * (1.2 + wave) * boost


## Вырезание ложбины ручья: плоское дно, плавные берега (smoothstep), а к
## концам полотна глубина сходит на нет — вода уходит под грунт.
func _stream_carve(x: float, z: float) -> float:
	var across := absf(z - STREAM_Z)
	if across >= STREAM_BANK_HALF or absf(x) >= STREAM_HALF_LENGTH:
		return 0.0
	var profile := 1.0
	if across > STREAM_BED_HALF:
		var t := clampf((STREAM_BANK_HALF - across)
			/ (STREAM_BANK_HALF - STREAM_BED_HALF), 0.0, 1.0)
		profile = t * t * (3.0 - 2.0 * t)
	var along := clampf((STREAM_HALF_LENGTH - absf(x)) / 4.0, 0.0, 1.0)
	return STREAM_BED_DEPTH * profile * along


func _build_ground() -> void:
	# Вместо плоской PlaneMesh — подразделённая сетка по terrain_height.
	# Строки Z сгущены у ручья, поэтому ложбина читается плоским дном и
	# плавными берегами, а не одним треугольником на всю ширину. Ячейки, через
	# которые проходит протоптанная ложбинка тропинки, дополнительно дробятся
	# 4×4: на шаге 2 м канава шириной ~2 м иначе срезалась бы в широкое блюдо,
	# и полотно тропы уходило бы под землю по краям.
	var xs := _terrain_x_coords()
	var zs := _terrain_z_coords()
	var nx := xs.size()
	var nz := zs.size()

	# Высоты и нормали в узлах базовой сетки: соседние ячейки делят их вершины,
	# поэтому terrain_height в этих точках считается один раз.
	var heights := PackedFloat32Array()
	var base_normals := PackedVector3Array()
	heights.resize(nx * nz)
	base_normals.resize(nx * nz)
	for iz in nz:
		for ix in nx:
			var index := iz * nx + ix
			heights[index] = terrain_height(xs[ix], zs[iz])
			base_normals[index] = _terrain_normal(xs[ix], zs[iz])

	var refine := _path_refine_mask(xs, zs)

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var faces := PackedVector3Array()
	for iz in nz - 1:
		for ix in nx - 1:
			var x0 := xs[ix]
			var x1 := xs[ix + 1]
			var z0 := zs[iz]
			var z1 := zs[iz + 1]
			if refine[iz * (nx - 1) + ix] == 1:
				_emit_ground_cell(vertices, normals, uvs, faces,
					x0, x1, z0, z1, 4)
				continue
			var corner := iz * nx + ix
			_append_ground_quad(vertices, normals, uvs, faces,
				Vector3(x0, heights[corner], z0),
				Vector3(x1, heights[corner + 1], z0),
				Vector3(x0, heights[corner + nx], z1),
				Vector3(x1, heights[corner + nx + 1], z1),
				base_normals[corner], base_normals[corner + 1],
				base_normals[corner + nx], base_normals[corner + nx + 1])
	_ground_faces = faces

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# UV уже мировые, поэтому uv1_scale материала больше не нужен (раньше
	# плоскость тянула одну текстуру на 240 м через масштаб 60).
	mesh.surface_set_material(0, _materials["grass"])

	var instance := MeshInstance3D.new()
	instance.name = "Ground"
	instance.mesh = mesh
	add_child(instance)


## Маска ячеек базовой сетки, которые дробятся 4×4: те, где просадка тропы
## глубже 2 мм. Один круг соседей тоже дробится — на границе мелких и крупных
## ячеек не остаётся T-стыков, сам стык уходит туда, где ложбинка уже ровная.
func _path_refine_mask(xs: PackedFloat32Array, zs: PackedFloat32Array) -> PackedByteArray:
	var nx := xs.size()
	var nz := zs.size()
	var mask := PackedByteArray()
	mask.resize((nx - 1) * (nz - 1))
	for iz in nz - 1:
		for ix in nx - 1:
			var cell := iz * (nx - 1) + ix
			# 3×3 пробы: тропа может пройти через угол ячейки, а не через центр.
			for sz in 3:
				for sx in 3:
					var x := lerpf(xs[ix], xs[ix + 1], float(sx) * 0.5)
					var z := lerpf(zs[iz], zs[iz + 1], float(sz) * 0.5)
					if _path_sink(x, z) < -0.002:
						mask[cell] = 1
						break
				if mask[cell] == 1:
					break
	var grown := mask.duplicate()
	for iz in nz - 1:
		for ix in nx - 1:
			if mask[iz * (nx - 1) + ix] == 0:
				continue
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var jx := ix + dx
					var jz := iz + dz
					if jx >= 0 and jx < nx - 1 and jz >= 0 and jz < nz - 1:
						grown[jz * (nx - 1) + jx] = 1
	return grown


## Делит ячейку базовой сетки на steps×steps подъячеек и выдаёт их в общий
## список вершин/нормалей/UV/треугольников земли.
func _emit_ground_cell(vertices: PackedVector3Array, normals: PackedVector3Array,
		uvs: PackedVector2Array, faces: PackedVector3Array,
		x0: float, x1: float, z0: float, z1: float, steps: int) -> void:
	var dx := (x1 - x0) / float(steps)
	var dz := (z1 - z0) / float(steps)
	for sz in steps:
		for sx in steps:
			var ax := x0 + dx * float(sx)
			var bx := ax + dx
			var az := z0 + dz * float(sz)
			var bz := az + dz
			_append_ground_quad(vertices, normals, uvs, faces,
				Vector3(ax, terrain_height(ax, az), az),
				Vector3(bx, terrain_height(bx, az), az),
				Vector3(ax, terrain_height(ax, bz), bz),
				Vector3(bx, terrain_height(bx, bz), bz),
				_terrain_normal(ax, az), _terrain_normal(bx, az),
				_terrain_normal(ax, bz), _terrain_normal(bx, bz))


## Два треугольника квада (a-b-c / b-d-c) с нормалями в углах. Обход тот же,
## что и раньше: при взгляде сверху грани смотрят в +Y (раньше зеркальный обход
## отсекался как задние грани, и в центре долины просвечивало небо).
## Для физики — те же вершины в том же порядке: ConcavePolygonShape3D в Godot 4
## считает лицевой ту же сторону, что и рендер.
func _append_ground_quad(vertices: PackedVector3Array, normals: PackedVector3Array,
		uvs: PackedVector2Array, faces: PackedVector3Array,
		a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3) -> void:
	vertices.append(a)
	normals.append(na)
	uvs.append(Vector2(a.x, a.z) * TEX_PER_METRE)
	faces.append(a)
	vertices.append(b)
	normals.append(nb)
	uvs.append(Vector2(b.x, b.z) * TEX_PER_METRE)
	faces.append(b)
	vertices.append(c)
	normals.append(nc)
	uvs.append(Vector2(c.x, c.z) * TEX_PER_METRE)
	faces.append(c)
	vertices.append(b)
	normals.append(nb)
	uvs.append(Vector2(b.x, b.z) * TEX_PER_METRE)
	faces.append(b)
	vertices.append(d)
	normals.append(nd)
	uvs.append(Vector2(d.x, d.z) * TEX_PER_METRE)
	faces.append(d)
	vertices.append(c)
	normals.append(nc)
	uvs.append(Vector2(c.x, c.z) * TEX_PER_METRE)
	faces.append(c)


func _terrain_x_coords() -> PackedFloat32Array:
	var coords := PackedFloat32Array()
	var half := TERRAIN_SIZE * 0.5
	var count := int(round(TERRAIN_SIZE / TERRAIN_STEP))
	for i in count + 1:
		coords.append(-half + float(i) * TERRAIN_STEP)
	return coords


func _terrain_z_coords() -> PackedFloat32Array:
	var values: Array[float] = []
	for value in _terrain_x_coords():
		values.append(value)
	for offset in TERRAIN_STREAM_ROWS:
		values.append(STREAM_Z + offset)
	values.sort()
	var coords := PackedFloat32Array()
	for value in values:
		if coords.is_empty() or absf(coords[coords.size() - 1] - value) > 0.02:
			coords.append(value)
	return coords


## Нормаль из конечных разностей высоты: сетка неоднородна, поэтому считаем
## по функции, а не по соседним вершинам.
func _terrain_normal(x: float, z: float) -> Vector3:
	var step := 0.35
	var dx := terrain_height(x + step, z) - terrain_height(x - step, z)
	var dz := terrain_height(x, z + step) - terrain_height(x, z - step)
	return Vector3(-dx, 2.0 * step, -dz).normalized()


# ---------------------------------------------------------------------------
# Дом героя
# ---------------------------------------------------------------------------

func _build_house() -> void:
	# Пол и настил веранды. Тонкие (4–5 см) — чтобы капсула игрока не спотыкалась.
	_block("wood", Vector3(0.0, 0.02, 0.0), Vector3(8.0, 0.04, 7.0))
	_block("wood_light", Vector3(0.0, 0.025, 5.0), Vector3(8.6, 0.05, 3.0))

	# Задняя стена
	_block("wood_dark", Vector3(0.0, WALL_H * 0.5, HOUSE_BACK_Z), Vector3(8.0, WALL_H, WALL_T),
		0.0, 0.0, 0.0, true)

	# Передняя стена: дверь x∈[0.6, 1.9], окна x∈[-2.8, -1.6] и [2.8, 4.0]
	_block("wood_dark", Vector3(-3.4, WALL_H * 0.5, HOUSE_FRONT_Z), Vector3(1.2, WALL_H, WALL_T),
		0.0, 0.0, 0.0, true)
	_block("wood_dark", Vector3(-0.5, WALL_H * 0.5, HOUSE_FRONT_Z), Vector3(2.2, WALL_H, WALL_T),
		0.0, 0.0, 0.0, true)
	_block("wood_dark", Vector3(2.35, WALL_H * 0.5, HOUSE_FRONT_Z), Vector3(0.9, WALL_H, WALL_T),
		0.0, 0.0, 0.0, true)
	# Перемычка над дверью
	_block("wood_dark", Vector3(1.25, 2.6, HOUSE_FRONT_Z), Vector3(1.3, 0.8, WALL_T),
		0.0, 0.0, 0.0, true)
	# Дверные стойки
	_block("wood_dark", Vector3(0.6, 1.1, HOUSE_FRONT_Z), Vector3(0.07, 2.2, 0.24))
	_block("wood_dark", Vector3(1.9, 1.1, HOUSE_FRONT_Z), Vector3(0.07, 2.2, 0.24))

	# Окна в передней стене
	for window_x in [-2.2, 3.4]:
		_block("wood_dark", Vector3(window_x, 0.45, HOUSE_FRONT_Z), Vector3(1.2, 0.9, WALL_T),
			0.0, 0.0, 0.0, true)
		_block("wood_dark", Vector3(window_x, 2.65, HOUSE_FRONT_Z), Vector3(1.2, 0.7, WALL_T),
			0.0, 0.0, 0.0, true)
		_block("glass", Vector3(window_x, 1.6, HOUSE_FRONT_Z), Vector3(1.16, 1.4, 0.04))

	# Боковые стены с окнами (окна вдоль оси Z)
	_wall_along_z(-HOUSE_HALF_W, HOUSE_BACK_Z, HOUSE_FRONT_Z, [[ -2.4, -1.2 ]])
	_wall_along_z(HOUSE_HALF_W, HOUSE_BACK_Z, HOUSE_FRONT_Z, [[ 0.6, 1.8 ]])

	# --- Сруб: венцы поверх стены-основы ---------------------------------
	# Проёмы заданы в координатах стены: Vector4(от, до, y_от, y_до). Они же
	# вырезают брёвна, поэтому оконные и дверные проёмы остаются на своих местах,
	# а в проёме видны торцы брёвен (как «в обло» у настоящего сруба).
	# Задняя и передняя — вдоль X, боковые — вдоль Z со сдвигом на полвенца.
	var front_openings: Array = [
		Vector4(0.6, 1.9, 0.0, 2.2),      # дверь
		Vector4(-2.8, -1.6, 0.9, 2.3),    # окно слева
		Vector4(2.8, 4.0, 0.9, 2.3),      # окно справа
	]
	_log_wall_x(HOUSE_FRONT_Z, -HOUSE_HALF_W, HOUSE_HALF_W, front_openings)
	_log_wall_x(HOUSE_BACK_Z, -HOUSE_HALF_W, HOUSE_HALF_W, [])
	_log_wall_z(-HOUSE_HALF_W, HOUSE_BACK_Z, HOUSE_FRONT_Z,
		[Vector4(-2.4, -1.2, 0.9, 2.3)])
	_log_wall_z(HOUSE_HALF_W, HOUSE_BACK_Z, HOUSE_FRONT_Z,
		[Vector4(0.6, 1.8, 0.9, 2.3)])

	# Двускатная крыша с толщиной, свесами, коньком и фронтонами.
	_gable_roof(Vector3.ZERO, 8.0, 7.0, WALL_H, ROOF_RISE, "roof")

	# Дымоход на переднем скате: печь топится — из трубы идёт дымок (см. ниже).
	# Труба — готовая модель KvassModels (кирпич, карниз, дымник на стойках).
	# Цоколь на 10 см уходит под кровлю: свес цоколя прячет стык со скатом,
	# а дымник оказывается на той же высоте, где стояла старая труба-коробка.
	var chimney_x := -2.5
	var chimney_z := 1.5
	var roof_at_chimney := WALL_H + ROOF_RISE - chimney_z * (ROOF_RISE / (7.0 * 0.5))
	var chimney := KvassModels.build_chimney(1.4)
	chimney.name = "HouseChimney"
	_place_model(chimney, Vector3(chimney_x, roof_at_chimney - 0.10, chimney_z))
	# build_chimney(1.4) заканчивается на local y = 1.40, цоколь утоплен на 0.10,
	# значит вершина колпака = roof_at_chimney + 1.30. Эмиттер ставим на 5 см
	# выше — дым выходит из устья над дымником, а не внутри кровли.
	var smoke := AmbientFx.smoke(12)
	smoke.position = Vector3(chimney_x, roof_at_chimney + 1.35, chimney_z)
	add_child(smoke)

	# Крыша веранды: односкатный навес с лобовой доской, столбы — точно под ней.
	_block("roof", Vector3(0.0, 2.45, 5.15), Vector3(8.6, 0.18, 3.5), 0.0, 5.4, 0.0)
	# Коллайдер свеса: без него игрок проходил головой сквозь настил кровли и
	# лобовую доску (у самой доски верх на 2.32, то есть ровно на уровне глаз).
	_collide(Vector3(0.0, 2.45, 5.15), Vector3(8.6, 0.20, 3.5), 0.0, deg_to_rad(5.4))
	_block("wood_dark", Vector3(0.0, 2.22, 6.9), Vector3(8.6, 0.20, 0.08),
		0.0, 0.0, 0.0, true)
	_block("wood_light", Vector3(-4.1, 1.15, 6.3), Vector3(0.16, 2.30, 0.16), 0.0, 0.0, 0.0, true)
	_block("wood_light", Vector3(4.1, 1.15, 6.3), Vector3(0.16, 2.30, 0.16), 0.0, 0.0, 0.0, true)

	# Перила: спереди с проходом по центру, по бокам — сплошные.
	_railing(Vector3(-4.1, 0.0, 6.35), Vector3(-1.2, 0.0, 6.35))
	_railing(Vector3(1.2, 0.0, 6.35), Vector3(4.1, 0.0, 6.35))
	_railing(Vector3(-4.1, 0.0, HOUSE_FRONT_Z + 0.1), Vector3(-4.1, 0.0, 6.3))
	_railing(Vector3(4.1, 0.0, HOUSE_FRONT_Z + 0.1), Vector3(4.1, 0.0, 6.3))

	# Кресло на веранде (перед радио)
	_place_model(KvassModels.build_chair(), Vector3(-2.9, 0.05, 5.3))

	# Внутри: стол и полка — чтобы дом не был пустой коробкой.
	_block("wood_warm", Vector3(-3.2, 0.78, 1.4), Vector3(1.4, 0.08, 0.9))
	for offset in [Vector3(-3.7, 0.38, 1.0), Vector3(-2.7, 0.38, 1.0), Vector3(-3.7, 0.38, 1.8), Vector3(-2.7, 0.38, 1.8)]:
		_block("wood_warm", offset, Vector3(0.08, 0.76, 0.08))
	_block("wood_light", Vector3(0.4, 1.7, -3.38), Vector3(2.6, 0.09, 0.35))
	_block("wood_light", Vector3(0.4, 1.1, -3.38), Vector3(2.6, 0.09, 0.35))
	_shelf_decor()
	# Кружка и крынка на столе — стол не выглядит пустой столешницей.
	_cyl_block("clay", Vector3(-3.45, 0.86, 1.25), 0.07, 0.1)
	_cyl_block("clay", Vector3(-3.05, 0.92, 1.6), 0.11, 0.2)


## Декор на двух полках у задней стены дома героя: бутылки кваса, глиняные
## банки, кружки, миска и коробки. Это те же примитивы, что и остальная
## статика, поэтому новых draw calls всего три (wood_warm, clay, bottle) —
## по одному батчу на материал, а не по одному на предмет.
func _shelf_decor() -> void:
	# Верхние грани полок: 1.745 и 1.145. Предметы стоят на передней половине
	# полки (z = -3.30), иначе задняя стенка дома их подрезает.
	var upper := 1.745
	var lower := 1.145
	var z := -3.31

	# --- Верхняя полка: три бутылки кваса, банка, кружка, миска, коробка ---
	for index in 3:
		_bottle(Vector3(-0.62 + float(index) * 0.16, upper, z), 0.055, 0.28)
	_jar(Vector3(0.04, upper, z), 0.10, 0.20)
	_mug(Vector3(0.34, upper, z), 0.065, 0.11)
	_bowl(Vector3(0.72, upper, z), 0.105, 0.08)
	_block("wood_warm", Vector3(1.16, upper + 0.11, z), Vector3(0.34, 0.22, 0.24), 8.0)
	_block("clay", Vector3(1.50, upper + 0.08, z), Vector3(0.16, 0.16, 0.22), -12.0)

	# --- Нижняя полка: ряд бутылок, две банки, пара кружек, корзина, ящик ---
	for index in 4:
		_bottle(Vector3(-0.66 + float(index) * 0.14, lower, z), 0.05, 0.26)
	_jar(Vector3(0.02, lower, z), 0.09, 0.18)
	_jar(Vector3(0.24, lower, z), 0.075, 0.14)
	_mug(Vector3(0.52, lower, z), 0.06, 0.10)
	_mug(Vector3(0.70, lower, z), 0.06, 0.10)
	_bowl(Vector3(1.02, lower, z), 0.10, 0.10)
	_block("wood_warm", Vector3(1.42, lower + 0.10, z), Vector3(0.30, 0.20, 0.22), -6.0)


## Бутылка кваса: тёмное стекло, горлышко и деревянная пробка.
func _bottle(center: Vector3, radius: float, body_height: float) -> void:
	_cyl_block("bottle", center + Vector3(0.0, body_height * 0.5, 0.0), radius, body_height)
	var neck_y := body_height + 0.045
	_cyl_block("bottle", center + Vector3(0.0, neck_y, 0.0), radius * 0.42, 0.09)
	_block("wood_warm", center + Vector3(0.0, neck_y + 0.06, 0.0),
		Vector3(radius * 0.9, 0.03, radius * 0.9))


## Глиняная банка с крышкой.
func _jar(center: Vector3, radius: float, height: float) -> void:
	_cyl_block("clay", center + Vector3(0.0, height * 0.5, 0.0), radius, height)
	_cyl_block("clay", center + Vector3(0.0, height + 0.015, 0.0), radius * 1.05, 0.03)


## Кружка с ручкой.
func _mug(center: Vector3, radius: float, height: float) -> void:
	_cyl_block("clay", center + Vector3(0.0, height * 0.5, 0.0), radius, height)
	_block("clay", center + Vector3(radius + 0.015, height * 0.55, 0.0),
		Vector3(0.03, height * 0.5, 0.05))


## Миска / низкая плошка.
func _bowl(center: Vector3, radius: float, height: float) -> void:
	_cyl_block("clay", center + Vector3(0.0, height * 0.5, 0.0), radius, height)


## Стена вдоль Z на заданной X. windows — массив [z_от, z_до] проёмов.
func _wall_along_z(x: float, z_from: float, z_to: float, windows: Array) -> void:
	var cursor := z_from
	for window in windows:
		var a := float(window[0])
		var b := float(window[1])
		if a > cursor + 0.001:
			_block("wood_dark", Vector3(x, WALL_H * 0.5, (cursor + a) * 0.5),
				Vector3(WALL_T, WALL_H, a - cursor), 0.0, 0.0, 0.0, true)
		var mid := (a + b) * 0.5
		var width := b - a
		_block("wood_dark", Vector3(x, 0.45, mid), Vector3(WALL_T, 0.9, width), 0.0, 0.0, 0.0, true)
		_block("wood_dark", Vector3(x, 2.65, mid), Vector3(WALL_T, 0.7, width), 0.0, 0.0, 0.0, true)
		_block("glass", Vector3(x, 1.6, mid), Vector3(0.04, 1.4, width - 0.04))
		cursor = b
	if z_to > cursor + 0.001:
		_block("wood_dark", Vector3(x, WALL_H * 0.5, (cursor + z_to) * 0.5),
			Vector3(WALL_T, WALL_H, z_to - cursor), 0.0, 0.0, 0.0, true)


## Стена вдоль X на заданной Z.
func _wall_along_x(z: float, x_from: float, x_to: float, windows: Array) -> void:
	var cursor := x_from
	for window in windows:
		var a := float(window[0])
		var b := float(window[1])
		if a > cursor + 0.001:
			_block("wood_dark", Vector3((cursor + a) * 0.5, WALL_H * 0.5, z),
				Vector3(a - cursor, WALL_H, WALL_T), 0.0, 0.0, 0.0, true)
		var mid := (a + b) * 0.5
		var width := b - a
		_block("wood_dark", Vector3(mid, 0.45, z), Vector3(width, 0.9, WALL_T), 0.0, 0.0, 0.0, true)
		_block("wood_dark", Vector3(mid, 2.65, z), Vector3(width, 0.7, WALL_T), 0.0, 0.0, 0.0, true)
		_block("glass", Vector3(mid, 1.6, z), Vector3(width - 0.04, 1.4, 0.04))
		cursor = b
	if x_to > cursor + 0.001:
		_block("wood_dark", Vector3((cursor + x_to) * 0.5, WALL_H * 0.5, z),
			Vector3(x_to - cursor, WALL_H, WALL_T), 0.0, 0.0, 0.0, true)


# --- Сруб: брёвна наружных стен поверх тонкой стены-основы ---------------
#
# Оконные и дверные проёмы вырезаются из венцов, а не «приклеиваются» поверх:
# брёвна обрываются ровно по краю проёма, и в проёме видны их торцы — так же,
# как в настоящем срубе. Тонкая стена-основа (wood_dark, с коллайдером) лежит
# под брёвнами и закрывает щели: если бревно где-то не достаёт до соседнего,
# игрок видит тёмный паз, а не улицу.

## Бревно вдоль X: цилиндр с осью по X, центр на высоте y.
func _log_x(key: String, z: float, x_from: float, x_to: float, y: float) -> void:
	var length := x_to - x_from
	if length < 0.14:
		return
	var basis := Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(
		Vector3(LOG_RADIUS * 2.0, length, LOG_RADIUS * 2.0))
	_add(key, _unit_cyl, Transform3D(basis, Vector3((x_from + x_to) * 0.5, y, z)))


## Бревно вдоль Z.
func _log_z(key: String, x: float, z_from: float, z_to: float, y: float) -> void:
	var length := z_to - z_from
	if length < 0.14:
		return
	var basis := Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(
		Vector3(LOG_RADIUS * 2.0, length, LOG_RADIUS * 2.0))
	_add(key, _unit_cyl, Transform3D(basis, Vector3(x, y, (z_from + z_to) * 0.5)))


## Вычитает из списка отрезков [from, to] кусок cut_from..cut_to: так из венца
## вырезается оконный или дверной проём.
func _spans_cut(spans: Array[Vector2], cut_from: float, cut_to: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for span in spans:
		if cut_to <= span.x or cut_from >= span.y:
			out.append(span)
			continue
		if cut_from > span.x:
			out.append(Vector2(span.x, cut_from))
		if cut_to < span.y:
			out.append(Vector2(cut_to, span.y))
	return out


## Сруб вдоль X: венцы от x_from до x_to на стене z = const.
## openings — проёмы Vector4(x_от, x_до, y_от, y_до).
func _log_wall_x(z: float, x_from: float, x_to: float, openings: Array,
		y_start := LOG_RADIUS) -> void:
	var y := y_start
	var row := 0
	while y <= WALL_H - LOG_RADIUS * 0.2:
		var spans: Array[Vector2] = [
			Vector2(x_from - LOG_CORNER_OVERHANG, x_to + LOG_CORNER_OVERHANG)]
		for opening: Vector4 in openings:
			if y + LOG_RADIUS > opening.z and y - LOG_RADIUS < opening.w:
				spans = _spans_cut(spans, opening.x, opening.y)
		# Чётные и нечётные венцы из разных оттенков дерева: сруб читается
		# объёмным, а не одной коричневой плитой.
		var key := "wood" if row % 2 == 0 else "wood_light"
		for span in spans:
			_log_x(key, z, span.x, span.y, y)
		row += 1
		y += LOG_PITCH


## Сруб вдоль Z: венцы от z_from до z_to на стене x = const.
## Венцы сдвинуты на полшага относительно стен вдоль X: на углах брёвна идут
## вразбежку, как в настоящем перерубе, а не двумя брёвнами в одну линию.
func _log_wall_z(x: float, z_from: float, z_to: float, openings: Array,
		y_start := LOG_RADIUS + LOG_PITCH * 0.5) -> void:
	var y := y_start
	var row := 0
	while y <= WALL_H - LOG_RADIUS * 0.2:
		var spans: Array[Vector2] = [
			Vector2(z_from - LOG_CORNER_OVERHANG, z_to + LOG_CORNER_OVERHANG)]
		for opening: Vector4 in openings:
			if y + LOG_RADIUS > opening.z and y - LOG_RADIUS < opening.w:
				spans = _spans_cut(spans, opening.x, opening.y)
		var key := "wood" if row % 2 == 0 else "wood_light"
		for span in spans:
			_log_z(key, x, span.x, span.y, y)
		row += 1
		y += LOG_PITCH


func _railing(a: Vector3, b: Vector3) -> void:
	var flat := Vector2(b.x - a.x, b.z - a.z)
	var length := flat.length()
	if length < 0.05:
		return
	var yaw := rad_to_deg(atan2(flat.x, flat.y))
	var center := (a + b) * 0.5
	_block("wood_light", Vector3(center.x, 1.02, center.z), Vector3(0.09, 0.09, length), yaw, 0.0, 0.0, true)
	# Нижняя часть перил — сплошной коллайдер: поручень выше 1 м капсула и так
	# задевала, а между балясинами проскакивала. Теперь перила не пройти.
	_collide(Vector3(center.x, 0.53, center.z), Vector3(0.09, 0.9, length), deg_to_rad(yaw))
	var count := maxi(2, int(round(length / 0.65)))
	for i in range(count + 1):
		var point := a.lerp(b, float(i) / float(count))
		_block("wood_light", Vector3(point.x, 0.52, point.z), Vector3(0.06, 0.92, 0.06))


# ---------------------------------------------------------------------------
# Двор и огород
# ---------------------------------------------------------------------------

func _build_garden() -> void:
	var index := 0
	for plot_x in GARDEN_PLOT_X:
		for plot_z in GARDEN_PLOT_Z:
			index += 1
			var plot_id: String = WorldState.PLOT_IDS[index - 1]
			_plot(Vector3(plot_x, 0.0, plot_z), plot_id)

	# Заборчик с трёх сторон, вход — со стороны дома.
	_fence_line(Vector3(-14.0, 0.0, -4.6), Vector3(-5.4, 0.0, -4.6))
	_fence_line(Vector3(-14.0, 0.0, 4.6), Vector3(-5.4, 0.0, 4.6))
	_fence_line(Vector3(-14.0, 0.0, -4.6), Vector3(-14.0, 0.0, 4.6))

	# Дорожка между грядками: то же полотно, что и все тропинки, поэтому
	# тропа с перекрёстка заходит под неё без щели (см. PATH_SEGMENTS).
	# length — вдоль yaw (+Z), width — поперёк: дорожка идёт по X, поэтому
	# вдоль Z у неё 1 м, а по X — 7.4 м.
	_path_slab(Vector3(-9.6, 0.0, 0.0), 1.0, 7.4, 0.0)


func _plot(center: Vector3, plot_id: String) -> void:
	_block("wood_light", center + Vector3(0.0, 0.05, 0.0), Vector3(2.2, 0.1, 1.6))
	_block("soil", center + Vector3(0.0, 0.11, 0.0), Vector3(2.0, 0.06, 1.4))
	# Три борозды — «грядка», читается сверху.
	for row in [-0.4, 0.0, 0.4]:
		_block("soil", center + Vector3(0.0, 0.15, row), Vector3(1.9, 0.05, 0.2))
	var marker := Marker3D.new()
	marker.name = plot_id
	marker.position = center + Vector3(0.0, 0.2, 0.0)
	add_child(marker)


## Колодец из KvassModels: каменный сруб, двускатный козырёк, ворот и ведро.
## Геометрия модели слита по цветам в один меш, то есть 1 draw call.
func _build_well() -> void:
	var well := KvassModels.build_well()
	well.name = "VillageWell"
	# Лицом (проём между стойками) — в сторону двора, на север (+Z): к колодцу
	# подходят с площадки-перекрёстка, ручка ворота остаётся справа.
	_place_model(well, WELL_POSITION)
	# Коллайдер — простой цилиндр: каменное кольцо и стойки вписаны в r = 0.85,
	# а по высоте он закрывает сруб целиком, так что игрок колодец обходит.
	var body := StaticBody3D.new()
	body.name = "WellCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CylinderShape3D.new()
	shape.radius = WELL_COLLIDER_RADIUS
	shape.height = WELL_COLLIDER_HEIGHT
	var node := CollisionShape3D.new()
	node.name = "WellShape"
	node.shape = shape
	node.position = WELL_POSITION + Vector3(0.0, WELL_COLLIDER_HEIGHT * 0.5, 0.0)
	body.add_child(node)
	add_child(body)


func _fence_line(a: Vector3, b: Vector3) -> void:
	var flat := Vector2(b.x - a.x, b.z - a.z)
	var length := flat.length()
	if length < 0.05:
		return
	var yaw := rad_to_deg(atan2(flat.x, flat.y))
	var center := (a + b) * 0.5
	_block("wood_light", Vector3(center.x, 0.92, center.z), Vector3(0.07, 0.09, length), yaw, 0.0, 0.0, true)
	_block("wood_light", Vector3(center.x, 0.5, center.z), Vector3(0.07, 0.09, length), yaw, 0.0, 0.0, true)
	var posts := maxi(2, int(round(length / 1.6)))
	for i in range(posts + 1):
		var point := a.lerp(b, float(i) / float(posts))
		_block("wood_dark", Vector3(point.x, 0.55, point.z), Vector3(0.11, 1.1, 0.11), 0.0, 0.0, 0.0, true)


# ---------------------------------------------------------------------------
# Сарай
# ---------------------------------------------------------------------------

func _build_shed() -> void:
	var center := SHED_CENTER
	# Пол
	_block("wood", center + Vector3(0.0, 0.03, 0.0), Vector3(6.0, 0.06, 5.0))
	# Три стены, фронт открыт в сторону дома (+Z)
	_block("wood", center + Vector3(0.0, 1.4, -2.4), Vector3(6.0, 2.8, 0.2), 0.0, 0.0, 0.0, true)
	_block("wood", center + Vector3(-2.9, 1.4, 0.0), Vector3(0.2, 2.8, 5.0), 0.0, 0.0, 0.0, true)
	_block("wood", center + Vector3(2.9, 1.4, 0.0), Vector3(0.2, 2.8, 5.0), 0.0, 0.0, 0.0, true)
	# Односкатная крыша: скат поднят к фронту (+Z).
	var roof_y := 2.98
	var roof_pitch := -5.0
	var roof_thick := 0.16
	var roof_tilt := deg_to_rad(roof_pitch)
	_block("roof_green", center + Vector3(0.0, roof_y, 0.0),
		Vector3(6.8, roof_thick, 5.8), 0.0, roof_pitch, 0.0)
	# Столбы по фронту. Из-за подъёма ската нижняя плоскость кровли над передним
	# углом выше верха стены на ~0.31 м: прежние столбы высотой 2.8 м не
	# доставали до неё, и крыша «левитировала» над открытым углом (Снимок 22).
	# Столбы доводим ровно до низа кровли, считая ту же плоскость, что и
	# повёрнутая коробка: y = roof_y - (t/2)·cosθ - tanθ·(dz + (t/2)·sinθ),
	# где dz — смещение угла по Z от центра крыши (2.4 — линия столбов).
	var roof_under_front := roof_y - roof_thick * 0.5 * cos(roof_tilt) \
		- tan(roof_tilt) * (2.4 + roof_thick * 0.5 * sin(roof_tilt))
	# +2 см — столб уходит в толщу кровли, чтобы на стыке не осталось щели.
	var post_top := roof_under_front + 0.02
	for side in [-1.0, 1.0]:
		_block("wood_dark", center + Vector3(side * 2.9, post_top * 0.5, 2.4),
			Vector3(0.18, post_top, 0.18), 0.0, 0.0, 0.0, true)
	# Верстак у задней стены — модель из KvassModels ставит сама WorkbenchStation
	# (узел Stations/Workbench в valley.tscn), здесь остаётся только стол с чертежами.
	_block("wood_light", center + Vector3(1.7, 0.9, -1.7), Vector3(1.4, 0.09, 0.9))
	_block("wood_dark", center + Vector3(1.7, 1.05, -1.75), Vector3(0.9, 0.7, 0.06), 0.0, 24.0, 0.0)
	# Пара ящиков
	_block("wood_light", center + Vector3(-1.7, 0.3, 1.3), Vector3(0.7, 0.6, 0.7), 18.0)
	_block("wood_light", center + Vector3(-0.9, 0.25, 1.6), Vector3(0.6, 0.5, 0.6), -12.0)


# ---------------------------------------------------------------------------
# Ручей и мостик
# ---------------------------------------------------------------------------

func _build_stream() -> void:
	# Дно ручья уже вырезано рельефом (terrain_height): плоская песчано-
	# галечная полоса на -0.60. Здесь кладём только настил дна и воду.
	# Дно — тонкая плита по плоской части ложбины; за её краями грунт выше,
	# поэтому торцы плиты прячутся в берегах.
	_block("dirt", Vector3(0.0, STREAM_BED_DEPTH + 0.006, STREAM_Z),
		Vector3(STREAM_HALF_LENGTH * 2.0, 0.02, STREAM_BED_HALF * 2.0))
	# Вода — плоская плита на -0.12: кромки (4.4 м) уходят под грунт берегов,
	# где тот поднимается выше уровня воды. Глубина в ложбине ~0.48 м.
	_block("water", Vector3(0.0, STREAM_WATER_LEVEL - 0.01, STREAM_Z),
		Vector3(STREAM_HALF_LENGTH * 2.0, 0.02, 4.4))

	var rng := RandomNumberGenerator.new()
	rng.seed = 4451
	for i in range(26):
		var x := -40.0 + float(i) * 3.2 + rng.randf_range(-0.6, 0.6)
		for side in [-1.0, 1.0]:
			var size := rng.randf_range(0.35, 0.85)
			var rock_z: float = STREAM_Z + side * (1.9 + rng.randf_range(0.0, 0.5))
			# Камни лежат на береговом склоне: пятка утоплена в грунт.
			_block("stone", Vector3(x, terrain_height(x, rock_z) + size * 0.2, rock_z),
				Vector3(size, size * 0.6, size * 0.8), rng.randf_range(0.0, 90.0))

	# Дощатый мостик из KvassModels: продольные брусья, поперечный настил на
	# y ≈ 0.22 и низкие перила. Модель строит проход вдоль Z — поворот не нужен.
	_place_model(KvassModels.build_wooden_bridge(BRIDGE_LENGTH, BRIDGE_WIDTH),
		Vector3(0.0, 0.0, STREAM_Z))
	_bridge_collision()
	# Опоры колеса строятся здесь, до _commit_batches: их коробки уходят в общий
	# батч «wood_dark», то есть новых draw calls не добавляют.
	_water_wheel_supports()


## Опоры водяного колеса: две П-образные «козлы» по обе стороны от колеса вдоль
## его оси Z, а между ними перекладина-ось на высоте ступицы. Колесо опущено
## (центр на 1.3 м, низ лопастей на -0.30), поэтому пятки опор стоят на
## настоящем грунте: одна рама — на плоском дне (-0.60), вторая — на береговом
## склоне. Высота ног считается от terrain_height, иначе опоры висели бы в
## воздухе над вырезанной ложбиной. Конструкция стоит вне плоскости лопастей,
## поэтому вращение колеса (valley.gd крутит его вокруг Z) её не задевает.
func _water_wheel_supports() -> void:
	var center := WATER_WHEEL_POSITION
	var axle_y := center.y
	for side in [-1.0, 1.0]:
		var frame_z: float = center.z + side * WHEEL_SUPPORT_OFFSET
		var ground := terrain_height(center.x, frame_z)
		var base_y := ground - 0.12
		var top_y := axle_y + 0.06
		# Ноги с наклоном 12°: верх сходится к ступице, пятки — на обвязке.
		for leg in [-1.0, 1.0]:
			_block("wood_dark", Vector3(center.x + leg * 0.62, (base_y + top_y) * 0.5, frame_z),
				Vector3(0.14, top_y - base_y, 0.14), 0.0, 0.0, leg * 12.0)
		# Нижняя обвязка: пятки стоят на ней, а не торчат в воде по одной.
		_block("wood_dark", Vector3(center.x, ground - 0.03, frame_z),
			Vector3(1.56, 0.12, 0.18))
	# Перекладина между козлами — визуальная ось, на которой держится ступица.
	_block("wood", Vector3(center.x, axle_y, center.z),
		Vector3(0.16, 0.16, WHEEL_SUPPORT_OFFSET * 2.0 + 0.36))


## Коллайдеры мостика: настил (верх на y = 0.22), бортики перил и два наклонных
## съезда у торцов. Съезды обязательны: в CharacterBody3D нет шага вверх, поэтому
## без них капсула игрока упирается в 22-сантиметровый торец настила.
func _bridge_collision() -> void:
	var deck_top := BRIDGE_DECK_TOP
	var half_len := BRIDGE_LENGTH * 0.5
	var inner_w := BRIDGE_WIDTH - 0.3
	# Настил: коридор между перилами, чтобы игрок шёл по доскам, а не по воде.
	_collide(Vector3(0.0, deck_top * 0.5, STREAM_Z),
		Vector3(inner_w, deck_top, BRIDGE_LENGTH))
	# Бортики перил: сплошные борта по краям настила (модель ставит их на
	# ±(ширина/2 − 0.12), стойки 0.21…0.79, верхний поручень до 0.85).
	for side in [-1.0, 1.0]:
		_collide(Vector3(side * (BRIDGE_WIDTH * 0.5 - 0.12), 0.53, STREAM_Z),
			Vector3(0.13, 0.64, BRIDGE_LENGTH - 0.12))
	# Съезды: невидимые пандусы 22 см на 1 м (≈12°) сразу за торцами настила.
	var run := 1.0
	var angle := atan2(deck_top, run)
	var ramp_len := sqrt(run * run + deck_top * deck_top) * 1.02
	var half_t := 0.04
	for side in [-1.0, 1.0]:
		# Нормаль пандуса наклонена, поэтому центр коробки смещён вниз и внутрь —
		# так верхняя грань проходит ровно через кромку настила.
		var center := Vector3(0.0,
			deck_top * 0.5 - half_t * cos(angle),
			STREAM_Z + side * (half_len + run * 0.5) - side * half_t * sin(angle))
		_collide(center, Vector3(inner_w, half_t * 2.0, ramp_len), 0.0, side * angle)


# ---------------------------------------------------------------------------
# Лесная стоянка на поляне за ручьём (Снимок 21)
# ---------------------------------------------------------------------------

## Уютная поляна севернее мостика: кольцо валунов, кострище из трёх
## перекрещённых поленьев, бревенчатые скамейки, поленница под рукой и три улья
## на дальней кромке. Всё сажается строго на terrain_height(x, z) и уходит в
## общие батчи (stone, stone_dark, wood, wood_light, wood_dark), поэтому поляна
## не стоит ни одного лишнего draw call; новых узлов ровно два — держатель и
## тёплый OmniLight костра.
##
## Мостик (z = -20, x = ±1.2) не задет: ближайшая деталь лагеря — скамейка на
## z = -29.55, то есть почти в 10 м от настила, и тропинка к ручью тоже
## остаётся свободной.
func _build_campfire_clearing() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = CAMP_SEED
	var center := CAMP_CENTER
	var ground := terrain_height(center.x, center.y)

	# Кострище: девять валунов кольцом. Пятка утоплена в грунт, поворот и
	# наклон случайные — кольцо не читается «штампованным».
	for i in 9:
		var angle := TAU * (float(i) + 0.32) / 9.0
		var radius := CAMP_RING_RADIUS + rng.randf_range(-0.10, 0.22)
		var px := center.x + cos(angle) * radius
		var pz := center.y + sin(angle) * radius
		var size := rng.randf_range(0.34, 0.50)
		_block("stone" if i % 3 != 0 else "stone_dark",
			Vector3(px, terrain_height(px, pz) + size * 0.28, pz),
			Vector3(
				size * rng.randf_range(0.90, 1.30),
				size * rng.randf_range(0.55, 0.70),
				size * rng.randf_range(0.85, 1.15)),
			rng.randf_range(0.0, 180.0), 0.0, rng.randf_range(-16.0, 16.0))

	# Три полена внахлёст: костёр «сложен», а не воткнут одним бревном.
	for i in 3:
		_camp_log("wood_dark",
			Vector3(center.x, ground + 0.10 + float(i) * 0.035, center.y),
			0.115, rng.randf_range(1.25, 1.45),
			float(i) * 60.0 + rng.randf_range(-9.0, 9.0))

	# Скамейки: бревно лежит по своей низкой опоре, поэтому на склоне не парит,
	# а верхним концом слегка вминается в грунт.
	for bench in [
		[Vector2(-2.85, -33.25), 22.0],
		[Vector2(2.85, -33.35), -18.0],
		[Vector2(0.5, -29.55), 96.0],
	]:
		var at: Vector2 = bench[0]
		var yaw := float(bench[1])
		_camp_log("wood_light", _camp_log_point(at, yaw, 2.05, 0.215),
			0.215, 2.05, yaw)

	# Поленница: три ряда чурок в шахматку, торцы смотрят на костёр. Стоит
	# справа от входа на поляну, под рукой у скамейки.
	var pile := Vector2(3.55, -30.15)
	# Поленница ~60 см шириной: 2 см запаса вниз, иначе на неровности нижний
	# ряд чурок повисал бы над травой.
	var pile_ground := terrain_height(pile.x, pile.y) - 0.02
	for row in 3:
		for col in 4:
			var offset_z := (float(col) - 1.5) * 0.20 \
				+ (0.10 if row % 2 == 1 else 0.0)
			_camp_log("wood_dark",
				Vector3(pile.x, pile_ground + 0.10 + float(row) * 0.17,
					pile.y + offset_z),
				0.085, rng.randf_range(0.85, 1.00),
				90.0 + rng.randf_range(-4.0, 4.0))

	# Ульи: три короба в ряд на северо-восточной кромке поляны. Днище на низкой
	# подставке (не гниёт о землю, склон не перекашивает короб), крышка
	# двускатная со свесом, леток — тёмная щель, лицом к кострищу (+Z). Корпус
	# выше 70 см, поэтому получает коллайдер: сквозь улей игрок не проходит.
	for i in 3:
		var hive_x := 7.4 + float(i) * 1.25
		var hive_z := -34.2 + float(i) * 0.25
		var hive_y := terrain_height(hive_x, hive_z)
		var body_w := 0.62
		var body_h := 0.66
		var body_d := 0.56
		# Подставка утоплена в грунт на 3 см: на склоне угол короба не висит.
		var base_top := hive_y + 0.13
		_block("wood_dark", Vector3(hive_x, hive_y + 0.05, hive_z),
			Vector3(body_w + 0.08, 0.16, body_d + 0.06))
		_block("wood", Vector3(hive_x, base_top + body_h * 0.5, hive_z),
			Vector3(body_w, body_h, body_d), 0.0, 0.0, 0.0, true)
		_prism_block("wood_light",
			Vector3(hive_x, base_top + body_h + 0.09, hive_z),
			Vector3(body_w + 0.18, 0.22, body_d + 0.14))
		_block("tunnel_dark",
			Vector3(hive_x, base_top + 0.38, hive_z + body_d * 0.5 + 0.005),
			Vector3(0.26, 0.05, 0.02))

	# Тёплый огонёк костра: тень выключена (кольцо камней её всё равно съедает,
	# а теневой проход лишний), радиус 6 м достаёт до скамеек, но не заливает
	# всю поляну.
	var holder := Node3D.new()
	holder.name = "CampfireClearing"
	add_child(holder)
	var light := OmniLight3D.new()
	light.name = "CampfireLight"
	light.position = Vector3(center.x, ground + 0.78, center.y)
	light.shadow_enabled = false
	light.light_color = Color(1.0, 0.62, 0.25)
	light.light_energy = 1.4
	light.omni_range = 6.0
	holder.add_child(light)


## Точка посадки лежащего бревна: ось идёт по (sin yaw, cos yaw), а высота
## берётся по низкой из двух опор — на склоне бревно садится в грунт верхним
## концом, а не висит над травой.
func _camp_log_point(at: Vector2, yaw_deg: float, length: float,
		radius: float) -> Vector3:
	var dir := Vector2(sin(deg_to_rad(yaw_deg)), cos(deg_to_rad(yaw_deg)))
	var half := length * 0.5
	var a := at - dir * half
	var b := at + dir * half
	var low := minf(terrain_height(a.x, a.y), terrain_height(b.x, b.y))
	return Vector3(at.x, low + radius * 0.80, at.y)


## Лежащее бревно: эталонный цилиндр стоит вдоль Y, поэтому сначала кладём его
## на бок (поворот вокруг X на 90°), потом доворачиваем вокруг Y. Восьмигранник
## из _unit_cyl читается «огранённым» поленом и дешевле гладкого.
func _camp_log(key: String, center: Vector3, radius: float, length: float,
		yaw_deg := 0.0) -> void:
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_deg)) \
		* Basis(Vector3.RIGHT, PI * 0.5) \
		* Basis.from_scale(Vector3(radius * 2.0, length, radius * 2.0))
	_add(key, _unit_cyl, Transform3D(basis, center))


# ---------------------------------------------------------------------------
# Двор Деда Степана
# ---------------------------------------------------------------------------

func _build_stepan_yard() -> void:
	_house(STEPAN_HOUSE, Vector3(7.0, 0.0, 6.0), "roof_green")

	# Труба над печью Степана — там же, где у дома героя: на переднем скате
	# (7×6, конёк 3.0 + 1.5), цоколь на 10 см под кровлей, дымник сверху.
	var chimney_z := 1.2
	var roof_at_chimney := WALL_H + 1.5 - chimney_z * (1.5 / (6.0 * 0.5))
	var chimney := KvassModels.build_chimney(1.4)
	chimney.name = "StepanChimney"
	_place_model(chimney,
		STEPAN_HOUSE + Vector3(-1.9, roof_at_chimney - 0.10, chimney_z))
	# Как у дома героя: вершина колпака build_chimney(1.4) — roof_at_chimney + 1.30,
	# эмиттер на 5 см выше.
	var chimney_smoke := AmbientFx.smoke(12)
	chimney_smoke.position = STEPAN_HOUSE + Vector3(-1.9, roof_at_chimney + 1.35, chimney_z)
	add_child(chimney_smoke)

	# Навес-мастерская: 12.6 м в ширину — пять станций с шагом 2.7 м
	# (печь 2.25 м со смещением вправо из-за поленницы, розлив с ящиком тары).
	# Пол — каменная плита почти вровень с землёй (верх на y = 0.006): модели
	# станций строятся с основанием на y = 0 и стоят на ней без зазора.
	var workshop := STEPAN_WORKSHOP
	_block("stone", workshop + Vector3(0.0, -0.034, 0.0), Vector3(12.6, 0.08, 5.4))
	_block("roof_green", workshop + Vector3(0.0, 2.62, 0.0), Vector3(13.0, 0.16, 5.8), 0.0, -4.0, 0.0)
	for corner in [Vector3(-6.1, 1.3, -2.3), Vector3(6.1, 1.3, -2.3), Vector3(-6.1, 1.3, 2.3), Vector3(6.1, 1.3, 2.3)]:
		_block("wood_dark", workshop + corner, Vector3(0.2, 2.6, 0.2), 0.0, 0.0, 0.0, true)
	# Задняя стенка навеса
	_block("wood", workshop + Vector3(0.0, 1.2, -2.6), Vector3(12.6, 2.4, 0.16), 0.0, 0.0, 0.0, true)

	# Пять станций под навесом: Печь, Котёл, Бочка, Розлив, Стол этикеток.
	# Шаг 2.7 м — модели станций не пересекаются (было 2.1 м).
	var branches: Array[String] = ["oven", "boiler", "barrel", "bottling", "labels"]
	for index in branches.size():
		var offset := (float(index) - float(branches.size() - 1) * 0.5) * STATION_PAD_STEP
		_station_marker(workshop + Vector3(offset, 0.0, 0.0),
			Ids.make_station_id("stepan", branches[index], 1))

	# Маркер NPC — по той же точке и повороту, где стоит узел Stations/Stepan
	# в valley.tscn.
	var npc := Marker3D.new()
	npc.name = "npc_stepan"
	npc.position = STEPAN_NPC_POSITION
	npc.rotation_degrees.y = STEPAN_NPC_YAW
	add_child(npc)

	# Скамейка (перед домом, вне навеса) и колодец-бочка для уюта
	_block("wood_light", STEPAN_HOUSE + Vector3(0.0, 0.45, 3.45), Vector3(2.0, 0.1, 0.5))
	_cyl_block("wood", STEPAN_HOUSE + Vector3(4.6, 0.55, 3.6), 0.55, 1.1)
	_block("metal", STEPAN_HOUSE + Vector3(4.6, 1.14, 3.6), Vector3(1.05, 0.08, 1.05))
	# У кадки с крышкой у юго-восточного угла дома раньше не было тела: игрок
	# проходил сквозь неё. Коллайдер — цилиндр по самой кадке (r = 0.55); коробка
	# дала бы выступающие углы, а крышка 1.05 × 1.05 в него уже не влезает.
	_cylinder_collision(STEPAN_HOUSE + Vector3(4.6, 0.0, 3.6), 0.55, 1.22,
		"BarrelCollision")


## Маркер станции на общей каменной площадке навеса (по нему удобно искать
## точку в редакторе). Геометрию самой станции собирает её скрипт из KvassModels.
func _station_marker(center: Vector3, station_id: String) -> void:
	var marker := Marker3D.new()
	marker.name = station_id
	marker.position = center
	add_child(marker)


## Бревенчатый домик Степана: 4 стены-основы с проёмами, поверх них — венцы
## сруба, крыша, фронтоны, входная дверь с западной стороны и минимальный
## интерьер — через прозрачные окна дом не читается пустой коробкой. Дверной
## проём от пола до перемычки: подоконника у него нет.
func _house(origin: Vector3, size: Vector3, roof_key: String) -> void:
	var half_x := size.x * 0.5
	var half_z := size.z * 0.5
	_block("wood", origin + Vector3(0.0, 0.02, 0.0), Vector3(size.x, 0.04, size.z))
	# Северная и южная стены (окна — в абсолютных координатах)
	_wall_along_x(origin.z - half_z, origin.x - half_x, origin.x + half_x,
		[[origin.x - 1.2, origin.x + 0.6]])
	_wall_along_x(origin.z + half_z, origin.x - half_x, origin.x + half_x,
		[[origin.x + 0.4, origin.x + 1.6]])
	# Западная стена — с входной дверью по центру (окно смещено к югу).
	_wall_along_z_door(origin.x - half_x, origin.z - half_z, origin.z + half_z,
		[[origin.z - 2.2, origin.z - 1.2]],
		[origin.z - 0.5, origin.z + 0.5])
	# Восточная
	_wall_along_z(origin.x + half_x, origin.z - half_z, origin.z + half_z,
		[[origin.z - 2.2, origin.z - 1.0]])

	# --- Сруб: венцы поверх стены-основы (проёмы вырезаются из брёвен) -----
	_log_wall_x(origin.z - half_z, origin.x - half_x, origin.x + half_x,
		[Vector4(origin.x - 1.2, origin.x + 0.6, 0.9, 2.3)])
	_log_wall_x(origin.z + half_z, origin.x - half_x, origin.x + half_x,
		[Vector4(origin.x + 0.4, origin.x + 1.6, 0.9, 2.3)])
	_log_wall_z(origin.x - half_x, origin.z - half_z, origin.z + half_z, [
		Vector4(origin.z - 2.2, origin.z - 1.2, 0.9, 2.3),
		Vector4(origin.z - 0.5, origin.z + 0.5, 0.0, 2.05),
	])
	_log_wall_z(origin.x + half_x, origin.z - half_z, origin.z + half_z,
		[Vector4(origin.z - 2.2, origin.z - 1.0, 0.9, 2.3)])

	# --- Входная дверь: наличники, порог и полотно, отведённое внутрь дома ---
	# Проём — от пола до перемычки, поэтому дверь настоящая, а не «окно донизу».
	var door_x := origin.x - half_x
	var door_top := 2.05
	for side in [-1.0, 1.0]:
		_block("wood_dark", Vector3(door_x - 0.13, door_top * 0.52,
			origin.z + side * 0.53), Vector3(0.12, door_top + 0.07, 0.09))
	_block("wood_dark", Vector3(door_x - 0.13, door_top + 0.02, origin.z),
		Vector3(0.12, 0.09, 1.15))
	# Порог: снаружи читается вход, а капсула игрока не спотыкается (6 см).
	_block("wood_dark", Vector3(door_x, 0.05, origin.z), Vector3(0.26, 0.06, 1.04))
	# Полотно откинуто внутрь и стоит вдоль стены — проход остаётся свободным.
	_block("wood", Vector3(door_x + 0.16, 1.0, origin.z + 1.0), Vector3(0.05, 1.96, 0.9))
	_block("metal", Vector3(door_x + 0.19, 1.05, origin.z + 0.68), Vector3(0.05, 0.06, 0.1))
	_block("metal", Vector3(door_x + 0.16, 1.62, origin.z + 0.62), Vector3(0.06, 0.1, 0.06))

	# --- Интерьер: сквозь прозрачные окна видно жилой дом, а не пустой пол ---
	# Стол под восточным окном: столешница на 0.84, чтобы её было видно с улицы.
	_block("wood_warm", origin + Vector3(2.1, 0.80, -0.8), Vector3(1.25, 0.08, 0.85))
	for leg in [Vector3(1.55, 0.40, -1.15), Vector3(2.65, 0.40, -1.15),
			Vector3(1.55, 0.40, -0.45), Vector3(2.65, 0.40, -0.45)]:
		_block("wood_warm", origin + leg, Vector3(0.08, 0.76, 0.08))
	_cyl_block("clay", origin + Vector3(1.9, 0.89, -0.7), 0.07, 0.1)
	_jar(origin + Vector3(2.5, 0.84, -0.95), 0.1, 0.2)
	# Табурет у стола.
	_block("wood_light", origin + Vector3(1.15, 0.47, 0.25), Vector3(0.42, 0.06, 0.42))
	for leg in [Vector3(0.97, 0.22, 0.07), Vector3(1.33, 0.22, 0.07),
			Vector3(0.97, 0.22, 0.43), Vector3(1.33, 0.22, 0.43)]:
		_block("wood_light", origin + leg, Vector3(0.06, 0.44, 0.06))
	# Лавка у южной стены (западнее окна) и полка над ней с утварью.
	_block("wood_light", origin + Vector3(-2.15, 0.46, -2.55), Vector3(1.8, 0.08, 0.42))
	for leg in [Vector3(-2.9, 0.22, -2.42), Vector3(-1.4, 0.22, -2.42),
			Vector3(-2.9, 0.22, -2.68), Vector3(-1.4, 0.22, -2.68)]:
		_block("wood_light", origin + leg, Vector3(0.06, 0.44, 0.06))
	_block("wood_light", origin + Vector3(-2.15, 1.55, -2.62), Vector3(1.8, 0.07, 0.32))
	_jar(origin + Vector3(-2.8, 1.585, -2.6), 0.09, 0.18)
	_mug(origin + Vector3(-2.4, 1.585, -2.6), 0.06, 0.1)
	_block("wood_warm", origin + Vector3(-1.95, 1.68, -2.6), Vector3(0.32, 0.2, 0.22), 10.0)
	# Пара коробок в северо-западном углу и кадка у западной стены.
	_block("wood_light", origin + Vector3(-2.9, 0.3, 2.35), Vector3(0.6, 0.6, 0.6), 14.0)
	_block("wood_light", origin + Vector3(-2.85, 0.72, 2.3), Vector3(0.44, 0.44, 0.44), -10.0)
	_cyl_block("wood", origin + Vector3(-2.85, 0.35, -1.6), 0.32, 0.7)

	_gable_roof(origin, size.x, size.z, WALL_H, 1.5, roof_key)


## Стена вдоль Z с проёмом входной двери: под дверью нет подоконника (проём от
## пола до перемычки), над ней — перемычка из того же материала. windows — окна
## как у _wall_along_z; они должны лежать южнее проёма (z меньше door[0]).
func _wall_along_z_door(x: float, z_from: float, z_to: float, windows: Array,
		door: Array, door_height := 2.05) -> void:
	var door_a := float(door[0])
	var door_b := float(door[1])
	_wall_along_z(x, z_from, door_a, windows)
	# Перемычка над проёмом.
	_block("wood_dark", Vector3(x, door_height + (WALL_H - door_height) * 0.5,
		(door_a + door_b) * 0.5),
		Vector3(WALL_T, WALL_H - door_height, door_b - door_a), 0.0, 0.0, 0.0, true)
	# Стена от проёма до северного угла.
	_block("wood_dark", Vector3(x, WALL_H * 0.5, (door_b + z_to) * 0.5),
		Vector3(WALL_T, WALL_H, z_to - door_b), 0.0, 0.0, 0.0, true)


## Двускатная крыша «как настоящая»: два ската с толщиной, свес со всех сторон,
## коньковый брус и лобовые доски. origin — центр дома, wall_top — верх стен.
## Раньше скаты были тонкими листами без конька: с земли они читались парящими
## бумажками и не касались стен.
func _gable_roof(origin: Vector3, width: float, depth: float, wall_top: float,
		rise: float, key: String, overhang := ROOF_OVERHANG,
		thickness := ROOF_THICKNESS) -> void:
	var half := depth * 0.5
	var run := half + overhang              # свес по скату (по Z)
	var slope := rise / half                # тангенс угла ската
	var pitch_deg := rad_to_deg(atan(slope))
	var slope_len := run * sqrt(1.0 + slope * slope)
	var ridge_y := wall_top + rise
	var eave_y := ridge_y - run * slope     # свес опускается ниже верха стены
	var width_full := width + overhang * 2.0
	var center_y := (ridge_y + eave_y) * 0.5

	# Скаты: локальная +Z наклонена вниз, поэтому знак наклона задаёт сторону.
	_block(key, Vector3(origin.x, center_y, origin.z + run * 0.5),
		Vector3(width_full, thickness, slope_len), 0.0, pitch_deg, 0.0)
	_block(key, Vector3(origin.x, center_y, origin.z - run * 0.5),
		Vector3(width_full, thickness, slope_len), 0.0, -pitch_deg, 0.0)
	# Коньковый брус закрывает стык скатов и даёт «толщину» наверху.
	_block(key, Vector3(origin.x, ridge_y + thickness * 0.15, origin.z),
		Vector3(width_full + 0.06, thickness * 0.9, thickness * 1.9))
	# Лобовые доски на свесах — это то, что видно с земли как толщина кровли.
	for side in [-1.0, 1.0]:
		_block("wood_dark", Vector3(origin.x, eave_y - thickness * 0.3,
			origin.z + side * run), Vector3(width_full, thickness * 1.1, 0.07))
	# Фронтоны: треугольник от верха стен до конька, чуть выступает из стены.
	# Конёк идёт вдоль X, значит торцы — боковые стены при x = ±width/2. Призму
	# поворачиваем на 90° вокруг Y: её основание (локальная X) ложится вдоль Z и
	# закрывает треугольный торец. Иначе треугольники стояли бы поперёк конька,
	# поверх скатов (у свесов кровля уже ниже верха стен).
	for side in [-1.0, 1.0]:
		_prism_block("wood_dark", Vector3(origin.x + side * width * 0.5,
			wall_top + rise * 0.5, origin.z),
			Vector3(depth, rise, WALL_T + 0.04), 90.0)


func _wall_along_z_at(x: float, z_from: float, z_to: float, windows: Array) -> void:
	_wall_along_z(x, z_from, z_to, windows)

# ---------------------------------------------------------------------------
# Дорога и лавка у дороги
# ---------------------------------------------------------------------------

func _build_road_and_shop() -> void:
	_block("dirt", Vector3(0.0, 0.02, ROAD_Z), Vector3(170.0, 0.04, 6.0))
	# Колеи
	_block("soil", Vector3(0.0, 0.035, ROAD_Z - 1.1), Vector3(170.0, 0.02, 0.35))
	_block("soil", Vector3(0.0, 0.035, ROAD_Z + 1.1), Vector3(170.0, 0.02, 0.35))

	var shop := SHOP_CENTER
	# Лавка-киоск из KvassModels: основание на земле, прилавок смотрит на дорогу (+Z).
	_place_model(KvassModels.build_shop_kiosk(), shop)
	# Коллайдеры киоска (как у старого блок-аута): задняя стенка, боковины, стойки.
	_collide(shop + Vector3(0.0, 1.1, -0.82), Vector3(2.7, 2.2, 0.16))
	_collide(shop + Vector3(-1.30, 1.1, 0.0), Vector3(0.16, 2.2, 1.9))
	_collide(shop + Vector3(1.30, 1.1, 0.0), Vector3(0.16, 2.2, 1.9))

	# Фонарь у лавки
	_cyl_block("metal", Vector3(2.9, 1.6, ROAD_Z - 3.2), 0.07, 3.2)
	_block("lamp", Vector3(2.9, 3.3, ROAD_Z - 3.2), Vector3(0.34, 0.34, 0.34))
	# Почтовый ящик: целиком на обочине. Полотно кончается на z = ROAD_Z - 3,
	# поэтому стойку и корпус ставим ещё на 0.5 м дальше от дороги — иначе
	# ящик «заступал» на проезжую часть (корпус 0.6 м в глубину).
	var mailbox_z := ROAD_Z - 3.5
	_block("wood_dark", Vector3(8.9, 0.55, mailbox_z), Vector3(0.1, 1.1, 0.1))
	_block("metal", Vector3(8.9, 1.2, mailbox_z), Vector3(0.42, 0.34, 0.6))
	# Остановка-павильон: полностью за краем проезжей части (дорога кончается
	# на z = ROAD_Z + 3), на обочине — сзади крытая стенка, по бокам щиты,
	# стойки стоят от земли до кровли (раньше «огрызки» висели в воздухе),
	# внутри — лавка и бочонок. Спереди павильон открыт к дороге.
	var stop_z := ROAD_Z + 6.3
	_block("wood", Vector3(-4.0, 1.4, stop_z), Vector3(3.6, 2.8, 0.16), 0.0, 0.0, 0.0, true)
	_block("wood_light", Vector3(-5.72, 1.42, stop_z - 1.0), Vector3(0.16, 2.85, 1.9), 0.0, 0.0, 0.0, true)
	_block("wood_light", Vector3(-2.28, 1.42, stop_z - 1.0), Vector3(0.16, 2.85, 1.9), 0.0, 0.0, 0.0, true)
	# Кровля с уклоном к стене; передний край выше, задний садится на стенку.
	_block("roof_green", Vector3(-4.0, 2.9, stop_z - 0.85), Vector3(4.2, 0.16, 2.6), 0.0, 4.0, 0.0)
	_block("wood_dark", Vector3(-4.0, 2.84, stop_z - 2.12), Vector3(4.2, 0.14, 0.07))
	# Стойки: от земли до кровли, верх утоплен в плиту крыши — щелей нет.
	_block("wood_dark", Vector3(-5.7, 1.5, stop_z - 2.0), Vector3(0.16, 3.0, 0.16), 0.0, 0.0, 0.0, true)
	_block("wood_dark", Vector3(-2.3, 1.5, stop_z - 2.0), Vector3(0.16, 3.0, 0.16), 0.0, 0.0, 0.0, true)
	# Лавка вдоль задней стенки: сиденье, ножки, спинка.
	_block("wood_light", Vector3(-4.0, 0.47, stop_z - 0.45), Vector3(2.4, 0.1, 0.46))
	_block("wood_dark", Vector3(-4.9, 0.22, stop_z - 0.45), Vector3(0.1, 0.44, 0.4))
	_block("wood_dark", Vector3(-3.1, 0.22, stop_z - 0.45), Vector3(0.1, 0.44, 0.4))
	_block("wood_light", Vector3(-4.0, 0.82, stop_z - 0.22), Vector3(2.4, 0.34, 0.08))
	# Бочонок кваса в углу павильона.
	_cyl_block("wood", Vector3(-2.75, 0.4, stop_z - 1.6), 0.30, 0.80)
	_block("metal", Vector3(-2.75, 0.62, stop_z - 1.6), Vector3(0.62, 0.05, 0.62))


## Портал тоннеля на обоих концах дороги: дорога не врезается в склон, а
## уходит в каменный проём. Собрано из тех же коробок, что и вся статика,
## поэтому это не новые узлы, а +2 батча (тёмный камень и чёрный задник).
func _build_road_tunnels() -> void:
	for side in [-1.0, 1.0]:
		_tunnel_portal(side * TUNNEL_PORTAL_X)


func _tunnel_portal(x: float) -> void:
	var z := ROAD_Z
	# inward — в какую сторону от дороги уходит склон (к горному кольцу).
	var inward := signf(x)

	# Боковые пилоны: проём 6.4 м (полотно с обочинами) на 3.4 м высоты.
	for side in [-1.0, 1.0]:
		_block("stone", Vector3(x, 1.7, z + side * 4.0), Vector3(1.8, 3.4, 1.6),
			0.0, 0.0, 0.0, true)
	# Перемычка над проёмом, карниз и скальная шапка: каждая следующая плита
	# уже предыдущей, поэтому над аркой читается выступ горы, а не коробка.
	_block("stone", Vector3(x, 3.9, z), Vector3(1.8, 1.0, 9.6), 0.0, 0.0, 0.0, true)
	_block("stone", Vector3(x, 4.62, z), Vector3(2.2, 0.45, 10.8))
	_block("stone_dark", Vector3(x + inward * 0.3, 5.6, z), Vector3(2.6, 1.5, 9.4))
	_block("stone_dark", Vector3(x + inward * 0.6, 6.75, z), Vector3(2.4, 0.9, 7.6))

	# Обделка проёма: тёмные стены и потолок уводят проём на 2.3 м в склон,
	# поэтому изнутри видна не заглушка вплотную к арке, а короткий тоннель.
	var lining_x := x + inward * 1.55
	for side in [-1.0, 1.0]:
		_block("stone_dark", Vector3(lining_x, 1.7, z + side * 3.0),
			Vector3(2.3, 3.4, 0.5))
	_block("stone_dark", Vector3(lining_x, 3.62, z), Vector3(2.3, 0.45, 6.0))

	# Матовый чёрный задник в глубине: дальше проёма не видно ничего.
	_block("tunnel_dark", Vector3(x + inward * 2.6, 1.7, z), Vector3(0.14, 3.4, 6.4))


# ---------------------------------------------------------------------------
# Тропинки, камни, горы
# ---------------------------------------------------------------------------

func _build_paths() -> void:
	for i in PATH_SEGMENTS.size():
		var path: Array = PATH_SEGMENTS[i]
		_path(path[0], path[1], float(path[2]), i)
	# Площадка перед лавкой: сшивает тропу с дорогой, поэтому тропинка больше
	# не обрывается клином в трёх метрах от киоска. Верх на 8 мм выше дорожного
	# полотна — иначе две плоскости спорят за один пиксель.
	_block("path", Vector3(SHOP_CENTER.x, 0.036, ROAD_Z - 2.6), Vector3(6.4, 0.024, 4.2))
	# Перекрёсток у веранды кладём последним: он подбирает высоту выше всех
	# полотен, которые под него заходят, и закрывает их угловатые торцы. Так у
	# крыльца нет ни клиньев травы, ни разорванных углов, ни «обрубков».
	_path_slab(Vector3(PATH_PAD_CENTER.x, 0.0, PATH_PAD_CENTER.y),
		PATH_PAD_SIZE.y, PATH_PAD_SIZE.x, 0.0)


## Тропинка из PATH_SEGMENTS: полотно-лента по terrain_height, а не плоская
## плита. Земля под тропой проседает (см. _path_sink), поэтому плита на
## постоянной высоте либо висела бы над ложбинкой, либо прорезала обочину;
## лента же лежит ровно на terrain_height + PATH_GROUND_LIFT по всей длине.
## Торцы, упирающиеся в соседнее полотно, продлеваются на PATH_JOIN_OVERLAP —
## так ленты перекрываются, а не сходятся «торец в торец».
func _path(a: Vector3, b: Vector3, width: float, index: int) -> void:
	var flat := Vector2(b.x - a.x, b.z - a.z)
	var length := flat.length()
	if length < 0.05:
		return
	var dir := flat / length
	var ext: Array = _path_join_extensions()[index]
	var a_ext := a - Vector3(dir.x, 0.0, dir.y) * float(ext[0])
	var b_ext := b + Vector3(dir.x, 0.0, dir.y) * float(ext[1])
	var flat_ext := Vector2(b_ext.x - a_ext.x, b_ext.z - a_ext.z)
	var yaw := rad_to_deg(atan2(flat_ext.x, flat_ext.y))
	var center := (a_ext + b_ext) * 0.5
	var tier := _register_path(center, flat_ext.length(), width, yaw)
	_add("path", _path_ribbon_mesh(a_ext, b_ext, width, tier), Transform3D.IDENTITY)


## Лента полотна: поперечные пары вершин с шагом ~0.4 м, верх каждой пары —
## terrain_height(x, z) + PATH_GROUND_LIFT (+ ступень tier). Шаг мельче
## ложбинки: у стыков земля перегибается, и на шаге 0.75 м хорда ленты уходила
## под грунт — трава проступала поперёк тропы. Нормали берутся из рельефа, UV
## мировые (их всё равно пересчитает _world_uv_mesh), а тангенты заданы по X —
## как у прочих батчей, чтобы карта нормалей грунта работала.
func _path_ribbon_mesh(a: Vector3, b: Vector3, width: float, tier: int) -> ArrayMesh:
	var flat := Vector2(b.x - a.x, b.z - a.z)
	var length := flat.length()
	var dir := flat / length
	var perp := Vector2(-dir.y, dir.x)
	var half_width := width * 0.5
	var steps := maxi(1, int(ceil(length / 0.4)))
	var lift := PATH_GROUND_LIFT + float(tier) * PATH_TIER_STEP
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var tangents := PackedFloat32Array()
	var indices := PackedInt32Array()
	for i in steps + 1:
		var center := Vector2(a.x, a.z).lerp(
			Vector2(b.x, b.z), float(i) / float(steps))
		for side in [1.0, -1.0]:
			var point: Vector2 = center + perp * half_width * float(side)
			vertices.append(Vector3(
				point.x, terrain_height(point.x, point.y) + lift, point.y))
			normals.append(_terrain_normal(point.x, point.y))
			uvs.append(Vector2(point.x, point.y) * TEX_PER_METRE)
			tangents.append(1.0)
			tangents.append(0.0)
			tangents.append(0.0)
			tangents.append(1.0)
	for i in steps:
		var left := i * 2
		var right := left + 1
		var next_left := left + 2
		var next_right := left + 3
		# Обход как у меша земли (a-b-c / b-d-c): при взгляде сверху грани
		# смотрят в +Y, иначе полотно отсекалось бы как задняя сторона.
		indices.append(left)
		indices.append(right)
		indices.append(next_left)
		indices.append(right)
		indices.append(next_right)
		indices.append(next_left)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Учитывает полотно в _path_rects и возвращает ступень высоты: новое полотно
## всегда на 2 мм выше тех, с которыми пересекается (иначе z-fighting).
func _register_path(center: Vector3, length: float, width: float, yaw_deg: float) -> int:
	var axis := Vector2(sin(deg_to_rad(yaw_deg)), cos(deg_to_rad(yaw_deg)))
	var rect := {
		"center": Vector2(center.x, center.z),
		"axis": axis,
		"half_length": length * 0.5,
		"half_width": width * 0.5,
	}
	var level := 0
	for other in _path_rects:
		if _rects_overlap(rect, other):
			level = maxi(level, int(other["tier"]) + 1)
	rect["tier"] = level
	_path_rects.append(rect)
	return level


## Площадка-плита (перекрёсток у веранды, дорожка в огороде): верх на
## PATH_TOP_Y + tier * PATH_TIER_STEP. Площадки лежат в непросевших зонах,
## поэтому плоская плита здесь по-прежнему уместна.
func _path_slab(center: Vector3, length: float, width: float, yaw_deg: float) -> void:
	var level := _register_path(center, length, width, yaw_deg)
	var top := PATH_TOP_Y + float(level) * PATH_TIER_STEP
	_block("path", Vector3(center.x, top - PATH_THICKNESS * 0.5, center.z),
		Vector3(width, PATH_THICKNESS, length), yaw_deg)


## Пересекаются ли два полотна: 2D-OBB по разделяющим осям. По этому признаку
## выбирается ступень высоты, поэтому точность важнее скорости (полотен шесть).
func _rects_overlap(a: Dictionary, b: Dictionary) -> bool:
	var delta: Vector2 = (b["center"] as Vector2) - (a["center"] as Vector2)
	var axes: Array = [
		a["axis"], (a["axis"] as Vector2).orthogonal(),
		b["axis"], (b["axis"] as Vector2).orthogonal(),
	]
	for axis: Vector2 in axes:
		if absf(delta.dot(axis)) > _rect_radius(a, axis) + _rect_radius(b, axis):
			return false
	return true


## Половина проекции прямоугольника на ось.
func _rect_radius(rect: Dictionary, axis: Vector2) -> float:
	var dir: Vector2 = rect["axis"]
	var along := absf(dir.dot(axis)) * float(rect["half_length"])
	var across := absf(dir.orthogonal().dot(axis)) * float(rect["half_width"])
	return along + across


func _build_mountains() -> void:
	# Один готовый меш-хребет из KvassModels вместо 30 одинаковых пирамид:
	# гранёные склоны с цветом в вершинах (хвойное предгорье -> камень -> снег),
	# 2160 треугольников и ровно один draw call. Тень выключена: хребет стоит
	# на 92–130 м от центра, его тень не видна, а теневой проход геометрии на
	# HD 8670M стоил бы кадра.
	var instance := MeshInstance3D.new()
	instance.name = "MountainRing"
	instance.mesh = KvassModels.make_mountain_ring_mesh(MOUNTAIN_RING_RADIUS)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	_mountain_foot_collision()


## Невидимая стена по подножию хребта: склон — только меш без коллайдера,
## поэтому без стены капсула игрока заходила бы внутрь горы и уходила за край
## карты. Отрезки-коробки вписаны в окружность подножия (radius * 0.80).
func _mountain_foot_collision() -> void:
	var radius := MOUNTAIN_RING_RADIUS * MOUNTAIN_FOOT_FRACTION
	var segments := 24
	# Хорда с запасом 15%: соседние коробки перекрываются, щелей нет.
	var chord := TAU * radius / float(segments) * 1.15
	for i in segments:
		var angle := TAU * (float(i) + 0.5) / float(segments)
		_collide(
			Vector3(sin(angle) * radius, 5.0, cos(angle) * radius),
			Vector3(chord, 14.0, 1.0),
			angle)


# ---------------------------------------------------------------------------
# Лес (MultiMesh: 2 draw calls на все деревья)
# ---------------------------------------------------------------------------

func _build_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = FOREST_SEED

	var pines: Array[Transform3D] = []
	var birches: Array[Transform3D] = []
	_forest_trunks.clear()

	var total := PINE_COUNT + BIRCH_COUNT
	var attempts := 0
	while pines.size() + birches.size() < total and attempts < 12000:
		attempts += 1
		var angle := rng.randf() * TAU
		var radius := lerpf(TREE_MIN_RADIUS, TREE_MAX_RADIUS, sqrt(rng.randf()))
		# За ручьём лес гуще: часть посадок намеренно уводим в северную половину
		# кольца (sin < 0 → z < 0, там и z < -22). Когда игрок сходит с мостика,
		# перед ним стена леса, а не редкие стволы на склоне.
		if rng.randf() < NORTH_FOREST_BIAS:
			angle = PI + rng.randf() * PI
		var position := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		if _tree_blocked(position):
			continue

		# Меши эталонные и уже «в масштабе»: высота ели 7.6 м, берёзы 6.7 м,
		# основание на y = 0. Поэтому нужны yaw, общий масштаб и посадка ствола
		# на рельеф: на склоне пятка чуть утоплена (5 см), чтобы не парить.
		var factor := rng.randf_range(TREE_SCALE.x, TREE_SCALE.y)
		var ground := terrain_height(position.x, position.z) - 0.05
		var transform := Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * factor),
			Vector3(position.x, ground, position.z))
		_forest_trunks.append(Vector2(position.x, position.z))
		if rng.randf() < 0.65:
			pines.append(transform)
		else:
			birches.append(transform)

	# Тень включена: у каждой модели одна поверхность, то есть теневой проход
	# стоит ровно +1 draw call на тип (раньше на это уходило четыре).
	_add_multimesh(KvassModels.make_pine_tree_mesh(), pines, "Pines")
	_add_multimesh(KvassModels.make_birch_tree_mesh(), birches, "Birches")


func _tree_blocked(position: Vector3) -> bool:
	var flat := Vector2(position.x, position.z)
	for entry in TREE_CLEAR_CIRCLES:
		if flat.distance_to(entry[0]) < float(entry[1]):
			return true
	if absf(position.z - STREAM_Z) < 4.5 and absf(position.x) < 47.0:
		return true
	if absf(position.z - ROAD_Z) < 5.5:
		return true
	# Лес густой, поэтому стволы не должны вставать на тропинки: иначе с
	# утроенной плотностью дерево оказывается посреди дорожки к лавке.
	if _on_path(flat, 1.6):
		return true
	return false


## Собирает один MultiMeshInstance3D: все инстансы делят один меш и один материал,
## то есть это ровно 1 draw call на тип. parent — куда крепить (по умолчанию сюда),
## cast_shadow=false — для травы/цветов, чтобы не платить за их теневой проход.
func _add_multimesh(mesh: Mesh, transforms: Array[Transform3D], node_name: String,
		parent: Node = null, cast_shadow := true) -> MultiMeshInstance3D:
	if transforms.is_empty():
		return null
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in range(transforms.size()):
		multimesh.set_instance_transform(i, transforms[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	if not cast_shadow:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent == null:
		add_child(instance)
	else:
		parent.add_child(instance)
	return instance


# ---------------------------------------------------------------------------
# Лесной сбор (ForagePickup: ягоды, грибы, травы)
# ---------------------------------------------------------------------------

## Ставит 12–15 точек сбора в лесном кольце. Каждый вид — свой низкополигональный
## меш из KvassModels (1 поверхность = 1 draw call на точку), поэтому 14 точек
## стоят 14 draw calls, а не 40: визуал один MeshInstance3D внутри ForagePickup.
## Точка сажается строго на terrain_height, чтобы на склоне кустик не парил, а
## его сфера-коллайдер r = 0.45 ловилась лучом взаимодействия с любой стороны.
func _build_forage() -> void:
	# Повторная сборка не плодит дубли: старый держатель сносим целиком.
	var stale := get_node_or_null("Forage")
	if stale != null:
		remove_child(stale)
		stale.queue_free()

	var holder := Node3D.new()
	holder.name = "Forage"
	add_child(holder)

	# Меши строим один раз на вид: все точки делят один и тот же ресурс.
	var meshes: Array[Mesh] = [
		KvassModels.make_berry_bush_mesh(),
		KvassModels.make_mushroom_clump_mesh(),
		KvassModels.make_herb_clump_mesh(),
	]

	var rng := RandomNumberGenerator.new()
	rng.seed = FORAGE_SEED
	var placed: Array[Vector2] = []
	var made := 0
	var attempts := 0
	# С запасом попыток: отбраковка держит точки вне двора, дороги, тропинок,
	# воды и стволов, но в лесном кольце свободного места много.
	while made < FORAGE_TARGET and attempts < 4000:
		attempts += 1
		var angle := rng.randf() * TAU
		var radius := lerpf(FORAGE_MIN_RADIUS, FORAGE_MAX_RADIUS, sqrt(rng.randf()))
		var point := Vector2(cos(angle) * radius, sin(angle) * radius)
		if _forage_blocked(point):
			continue
		if _too_close(placed, point, FORAGE_SPACING):
			continue
		placed.append(point)
		var kind_index := made % FORAGE_KINDS.size()
		_spawn_forage(holder, made, FORAGE_KINDS[kind_index], meshes[kind_index],
			point, rng)
		made += 1


## Свободна ли точка под сбор: не в постройке/огороде, не на дороге, тропинке
## или в ложбине ручья (те же правила, что у деревьев), выше поверхности воды
## и не вплотную к стволу.
func _forage_blocked(point: Vector2) -> bool:
	if _in_building(point):
		return true
	if _tree_blocked(Vector3(point.x, 0.0, point.y)):
		return true
	if terrain_height(point.x, point.y) < STREAM_WATER_LEVEL + FORAGE_WATER_MARGIN:
		return true
	for trunk in _forest_trunks:
		if point.distance_to(trunk) < FORAGE_TRUNK_CLEARANCE:
			return true
	return false


## Собирает один ForagePickup: свойства выставляются до add_child, чтобы _ready()
## сразу увидел item_id/display_name, а коллизия уже лежала в детях (тогда
## _ensure_collision не добавит второй бокс-пустышку).
func _spawn_forage(holder: Node3D, index: int, kind: Array, mesh: Mesh,
		point: Vector2, rng: RandomNumberGenerator) -> void:
	var pickup := ForagePickup.new()
	pickup.name = "Forage_%02d" % (index + 1)
	pickup.item_id = StringName(kind[0])
	pickup.display_name = String(kind[1])
	pickup.amount = int(kind[2])
	pickup.respawn_on_new_day = true
	# Строго на рельефе: у мешей основание на y = 0.
	pickup.position = Vector3(point.x, terrain_height(point.x, point.y), point.y)
	pickup.rotation_degrees.y = rng.randf() * 360.0

	var visual := MeshInstance3D.new()
	visual.name = "Visual"
	visual.mesh = mesh
	var factor := rng.randf_range(float(kind[3]), float(kind[4]))
	visual.scale = Vector3(factor, factor * rng.randf_range(0.90, 1.10), factor)
	pickup.add_child(visual)

	var shape := SphereShape3D.new()
	shape.radius = FORAGE_COLLIDER_RADIUS
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, FORAGE_COLLIDER_HEIGHT, 0.0)
	pickup.add_child(collision)

	holder.add_child(pickup)


# ---------------------------------------------------------------------------
# Растительность и камни (MultiMesh: трава, цветы, кусты, валуны)
# ---------------------------------------------------------------------------

func _build_vegetation() -> void:
	# Повторная сборка не должна плодить дубли: старый держатель сносим целиком
	# (меши живут только в его MultiMesh, так что утечки не остаётся).
	var stale := get_node_or_null("Vegetation")
	if stale != null:
		remove_child(stale)
		stale.queue_free()

	# Каждая фабрика зовётся ровно один раз: меш общий для всех инстансов своего
	# MultiMesh (1 поверхность = 1 draw call), а не копия на каждый пучок.
	var grass_mesh := KvassModels.make_grass_tuft_mesh()
	var flower_mesh := KvassModels.make_flower_tuft_mesh()
	var bush_mesh := KvassModels.make_bush_mesh()
	var rock_mesh := KvassModels.make_rock_mesh()

	# Отдельная ветка внутри ValleyBuilder: лесные MultiMesh остаются прямыми
	# детьми строителя (на них смотрят тесты Шага 2), а мелочь живёт своей группой.
	var holder := Node3D.new()
	holder.name = "Vegetation"
	add_child(holder)

	# Свой поток случайных чисел на тип: картины расселения не зависят от порядка
	# вызовов и повторяются от запуска к запуску.
	# Трава и цветы тени не отбрасывают: на HD 8670M это лишний проход геометрии
	# ради пары пикселей. Кусты и валуны — крупные, им тень положена.
	_add_multimesh(grass_mesh, _grass_transforms(_vegetation_rng(1)),
		"GrassTufts", holder, false)
	_add_multimesh(flower_mesh, _flower_transforms(_vegetation_rng(2)),
		"WildFlowers", holder, false)
	_add_multimesh(bush_mesh, _bush_transforms(_vegetation_rng(3)),
		"Bushes", holder, true)
	_add_multimesh(rock_mesh, _rock_transforms(_vegetation_rng(4)),
		"RiverRocks", holder, true)


func _vegetation_rng(salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = VEGETATION_SEED + salt
	return rng


func _grass_transforms(rng: RandomNumberGenerator) -> Array[Transform3D]:
	# Густые площадки переднего плана (двор, берега ручья, обочина тропы к
	# лавке) остаются: именно эта трава ближе всего к камере и «делает» картинку.
	var transforms := _scatter(
		rng, GRASS_AREAS, GRASS_SCALE, Callable(self, "_vegetation_blocked"))
	# Остальную долину засеваем диском R = 86 м: луга от двора до подножия
	# хребта больше не голые. Плотность плавно падает к краям (см. _scatter_disk).
	var remaining := GRASS_TARGET - transforms.size()
	if remaining > 0:
		transforms.append_array(_scatter_disk(
			rng, remaining, GRASS_RADIUS, GRASS_RADIUS_POWER,
			GRASS_SCALE, Callable(self, "_vegetation_blocked")))
	return transforms


## Цветы — группками по 4–7 вокруг якоря, чтобы читались как куртинки, а не как
## равномерный «ковёр».
func _flower_transforms(rng: RandomNumberGenerator) -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	for anchor: Vector2 in FLOWER_CLUSTERS:
		var count := rng.randi_range(4, 7)
		for i in count:
			var angle := rng.randf() * TAU
			var point := anchor + Vector2(cos(angle), sin(angle)) * rng.randf_range(0.25, 0.95)
			if _vegetation_blocked(point):
				continue
			transforms.append(_instance_transform(rng, point, FLOWER_SCALE))
	return transforms


func _bush_transforms(rng: RandomNumberGenerator) -> Array[Transform3D]:
	# spacing 1.0 м — кустики стоят «плечом к плечу», но не растут друг из друга.
	return _scatter(rng, BUSH_AREAS, BUSH_SCALE,
		Callable(self, "_bush_blocked"), 1.0)


func _rock_transforms(rng: RandomNumberGenerator) -> Array[Transform3D]:
	var transforms := _scatter(rng, ROCK_AREAS, ROCK_SCALE,
		Callable(self, "_rock_blocked"), 0.0, 0.16)
	# Валуны у подножия гор: кольцом 26–46 м от центра долины (раньше там стояли
	# отдельные блоки-камни — теперь вся мелочь идёт одним MultiMesh).
	var made := 0
	var attempts := 0
	while made < 8 and attempts < 240:
		attempts += 1
		var angle := rng.randf() * TAU
		var radius := rng.randf_range(26.0, 46.0)
		var point := Vector2(cos(angle) * radius, sin(angle) * radius)
		if _rock_blocked(point):
			continue
		transforms.append(_instance_transform(rng, point, ROCK_SCALE, 0.16))
		made += 1
	return transforms


## Раскидывает инстансы по площадкам вида [центр, размер, сколько] (GRASS_AREAS).
## blocked — отбраковка точки; spacing > 0 держит минимальную дистанцию между
## соседями; tilt_max — лёгкий случайный наклон (камни лежат, а не стоят).
func _scatter(rng: RandomNumberGenerator, areas: Array, scale_range: Vector2,
		blocked: Callable, spacing := 0.0, tilt_max := 0.0) -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	var placed: Array[Vector2] = []
	for area in areas:
		var center: Vector2 = area[0]
		var size: Vector2 = area[1]
		var want := int(area[2])
		var made := 0
		var attempts := 0
		# Лимит попыток: в плотной зоне отбраковка не должна крутиться вечно.
		while made < want and attempts < want * 40:
			attempts += 1
			var point := Vector2(
				center.x + rng.randf_range(-0.5, 0.5) * size.x,
				center.y + rng.randf_range(-0.5, 0.5) * size.y)
			if blocked.call(point):
				continue
			if spacing > 0.0 and _too_close(placed, point, spacing):
				continue
			placed.append(point)
			transforms.append(_instance_transform(rng, point, scale_range, tilt_max))
			made += 1
	return transforms


## Трава по всему диску долины: полярная выборка r = radius * u^power.
## power = 0.5 — равномерная плотность; power > 0.5 сгущает центр и слегка
## разрежает дальние края (0.68 — луг у леса заметно реже двора, но не лысый).
## blocked — та же отбраковка, что у площадок: постройки, ручей, дорога, тропы.
func _scatter_disk(rng: RandomNumberGenerator, count: int, radius: float,
		power: float, scale_range: Vector2,
		blocked: Callable) -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	var attempts := 0
	# Лимит попыток: отбраковка не должна крутиться вечно, если зона плотная.
	var max_attempts := count * 20
	while transforms.size() < count and attempts < max_attempts:
		attempts += 1
		var angle := rng.randf() * TAU
		var distance := radius * pow(rng.randf(), power)
		var point := Vector2(cos(angle), sin(angle)) * distance
		if point.length_squared() > radius * radius:
			continue
		if blocked.call(point):
			continue
		transforms.append(_instance_transform(rng, point, scale_range))
	return transforms


## Случайный yaw + масштаб (и лёгкий наклон), основание — на рельефе: трава,
## цветы, кусты и валуны стоят на terrain_height, а не на плоскости y = 0.
func _instance_transform(rng: RandomNumberGenerator, point: Vector2,
		scale_range: Vector2, tilt_max := 0.0) -> Transform3D:
	var factor := rng.randf_range(scale_range.x, scale_range.y)
	var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(
		factor, factor * rng.randf_range(0.85, 1.15), factor))
	if tilt_max > 0.0:
		basis = basis * Basis.from_euler(Vector3(
			rng.randf_range(-tilt_max, tilt_max), 0.0,
			rng.randf_range(-tilt_max, tilt_max)))
	var ground := terrain_height(point.x, point.y)
	return Transform3D(basis, Vector3(point.x, ground, point.y))


func _too_close(placed: Array[Vector2], point: Vector2, spacing: float) -> bool:
	for other in placed:
		if point.distance_to(other) < spacing:
			return true
	return false


## Запретные места для травы, цветов и кустов: постройки, грядки, вода ручья,
## проезжая часть и протоптанные тропинки.
func _vegetation_blocked(point: Vector2) -> bool:
	if _in_building(point):
		return true
	if absf(point.y - STREAM_Z) < 3.6 and absf(point.x) < 47.0:
		return true
	# Ниже поверхности воды траву не сажаем (страховка на случай, если зона
	# отбраковки и профиль ложбины когда-нибудь разойдутся).
	if absf(point.y - STREAM_Z) < 4.8 \
			and terrain_height(point.x, point.y) < STREAM_WATER_LEVEL + 0.08:
		return true
	if absf(point.y - ROAD_Z) < 3.6 and absf(point.x) < 86.0:
		return true
	return _on_path(point, 0.15)


## Кусты широкие: даже в 20 см от кромки крона нависает над тропой и читается
## «куст посреди дороги». Поэтому для кустов держим обочину в 0.8 м.
func _bush_blocked(point: Vector2) -> bool:
	return _vegetation_blocked(point) or _on_path(point, PATH_CLEARANCE)


## Камни: в воду не лезем (но у самой кромки — можно), проезжую часть держим
## свободной (валуны идут по обочине), тропинки с обочиной — тоже чистыми.
func _rock_blocked(point: Vector2) -> bool:
	if _in_building(point):
		return true
	if absf(point.y - STREAM_Z) < 1.2 and absf(point.x) < 47.0:
		return true
	if absf(point.y - ROAD_Z) < 2.9 and absf(point.x) < 86.0:
		return true
	return _on_path(point, PATH_CLEARANCE)


func _in_building(point: Vector2) -> bool:
	for rect in VEGETATION_BLOCK_RECTS:
		var box: Vector4 = rect
		if point.x > box.x and point.x < box.z and point.y > box.y and point.y < box.w:
			return true
	# Грядки огорода — святое: там рожь игрока.
	for plot_x in GARDEN_PLOT_X:
		for plot_z in GARDEN_PLOT_Z:
			if absf(point.x - plot_x) < 1.25 and absf(point.y - plot_z) < 1.0:
				return true
	return false


## Точка попадает в полосу тропинки (полуширина + margin) или на перекрёсток?
func _on_path(point: Vector2, margin: float) -> bool:
	# Перекрёсток у веранды — тоже земля протоптана: трава на нём не растёт.
	var pad_half := PATH_PAD_SIZE * 0.5 + Vector2(margin, margin)
	if absf(point.x - PATH_PAD_CENTER.x) < pad_half.x \
			and absf(point.y - PATH_PAD_CENTER.y) < pad_half.y:
		return true
	var joins := _path_join_extensions()
	for i in PATH_SEGMENTS.size():
		var path: Array = PATH_SEGMENTS[i]
		var a: Vector3 = path[0]
		var b: Vector3 = path[1]
		var flat := Vector2(b.x - a.x, b.z - a.z)
		if flat.length_squared() < 0.0001:
			continue
		var dir := flat.normalized()
		var ext: Array = joins[i]
		# Торцы, продлённые на стыке, тоже держим чистыми: иначе трава встаёт
		# на перекрытии лент и прорастает сквозь полотно.
		var from := Vector2(a.x, a.z) - dir * float(ext[0])
		var to := Vector2(b.x, b.z) + dir * float(ext[1])
		var half_width := float(path[2]) * 0.5 + margin
		if _distance_to_segment(point, from, to) < half_width:
			return true
	return false


func _distance_to_segment(point: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var length_squared := ab.length_squared()
	if length_squared < 0.0001:
		return point.distance_to(a)
	var t := clampf((point - a).dot(ab) / length_squared, 0.0, 1.0)
	return point.distance_to(a + ab * t)


# ---------------------------------------------------------------------------
# Жители и водяное колесо (Фаза 2)
# ---------------------------------------------------------------------------

## Баба Нина у огорода, Мастер Игнат перед навесом, колесо на ручье у мостика.
## Все три — готовые лоу-поли модели Phase2Props (слиты по цветам, 1 draw call
## каждая), поэтому живут отдельными узлами, а не в батчах статики.
func _build_phase2_props() -> void:
	# AmbientNpc сам строит цилиндр-коллайдер и короткий [E]-диалог, поэтому
	# отличие жителей — только модель, подсказка и реплики.
	_place_npc("BabaNina", "Баба Нина", "[E] Поговорить с Бабой Ниной",
		BABA_NINA_POSITION, BABA_NINA_YAW, BABA_NINA_RADIUS, BABA_NINA_HEIGHT,
		BABA_NINA_LINES, Phase2Props.build_baba_nina())
	_place_npc("MasterIgnat", "Мастер Игнат", "[E] Поговорить с Мастером Игнатом",
		MASTER_IGNAT_POSITION, MASTER_IGNAT_YAW, MASTER_IGNAT_RADIUS, MASTER_IGNAT_HEIGHT,
		MASTER_IGNAT_LINES, Phase2Props.build_master_ignat(),
		MASTER_IGNAT_GRANT, MASTER_IGNAT_GRANT_LINE)

	# Колесо вращает valley.gd: узел ставим так, чтобы его origin совпадал с осью.
	var wheel := Phase2Props.build_water_wheel(WATER_WHEEL_RADIUS)
	wheel.name = "WaterWheel"
	wheel.position = WATER_WHEEL_POSITION
	add_child(wheel)
	water_wheel = wheel


func _place_npc(node_name: String, speaker: String, prompt: String,
		position: Vector3, yaw_deg: float, radius: float, height: float,
		lines: Array[String], body: Node3D,
		grants_machine_id: String = "", grant_line: String = "") -> void:
	var npc := AmbientNpc.new()
	npc.name = node_name
	npc.speaker = speaker
	npc.prompt = prompt
	npc.lines = lines
	npc.collider_radius = radius
	npc.collider_height = height
	# Чертёж-подарок (Фаза 2.2): у Игната — мешалка сусла, у Нины пока ничего.
	npc.grants_machine_id = grants_machine_id
	npc.grant_line = grant_line
	# Позиция и поворот — до add_child: в _ready() NPC сразу строит коллайдер,
	# а модель приезжает готовой (ступни на y = 0, лицом в +Z).
	npc.position = position
	npc.rotation_degrees.y = yaw_deg
	npc.set_body(body)
	add_child(npc)
