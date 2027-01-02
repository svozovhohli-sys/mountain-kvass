extends Node3D
## Город за восточным порталом дороги (x +70) — компактный центр Пскова:
## Октябрьский проспект (дорога z 56..62), пешеходная улица Ленина (z 62.6..71.3),
## Детский парк с Поганкиными палатами, церковью Василия на Горке и Двором
## Постникова, Октябрьская площадь с ярмаркой и памятником княгине Ольге,
## ПсковГУ, Дом Советов, 17 домов-прототипов, жители, ходячие горожане и декор.
## Геометрия процедурная, собрана в батчи по материалам (1 материал = 1 draw call).

const ShopInteractableScript := preload("res://world/landmarks/shop_interactable.gd")
const FairInteractableScript := preload("res://world/landmarks/fair_interactable.gd")
const Phase2PropsScript := preload("res://assets/models/custom/phase2_props.gd")
const AmbientNpcScript := preload("res://entities/npc/ambient_npc.gd")
const HouseKitScript := preload("res://world/city/house_kit.gd")
const PskovLandmarksScript := preload("res://world/city/pskov_landmarks.gd")
const CityDecorScript := preload("res://world/city/city_decor.gd")
const CityVolumeScript := preload("res://world/city/city_volume.gd")
const CityWalkerScript := preload("res://world/city/city_walker.gd")
const RoleNpcScript := preload("res://world/landmarks/role_npc.gd")
const LampPoolScript := preload("res://world/lamp_pool.gd")
const WindFlagsScript := preload("res://world/wind_flags.gd")
## 17 домов-прототипов Пскова четырьмя пакетами (см. docs/CITY_MAP.md):
## house_batch_1 — дома 01–04, batch_2 — 05–08, batch_3 — 09–12, batch_4 — 13–17.
const HOUSE_BATCHES: Array = [
	preload("res://world/city/houses/house_batch_1.gd"),
	preload("res://world/city/houses/house_batch_2.gd"),
	preload("res://world/city/houses/house_batch_3.gd"),
	preload("res://world/city/houses/house_batch_4.gd"),
]

## Ярмарка на Октябрьской площади (южная сторона проспекта, у Детского парка).
const FAIR_POINT := Vector3(195.5, 0.0, 45.6)
## Парковки у магазинов: (153, 50.5) и (292, 50.5), 19×10 м, по 6 боксов.
const PARKING_LOTS: Array[Vector3] = [Vector3(153.0, 0.0, 50.5), Vector3(292.0, 0.0, 50.5)]
const PARKING_HALF_W := 9.5
const PARKING_DEPTH := 10.0
const PARKING_BAYS := 6
## Горожане со стоячими репликами: [имя узла, подпись, позиция, поворот, реплики].
## Имена CitizenFyodor / CitizenMarya / CitizenProkhor / CitizenEgor — ключи
## поручений помощи горожанам (core/city_help.gd).
const RESIDENTS: Array = [
	["CitizenFyodor", "Горожанин Фёдор", Vector3(140.5, 0.0, 63.9), 180.0,
		["Слышал, ты квас с гор привёз? Лавка города берёт охотно — народ у нас придирчивый.", "Главное — не вези порошок. У нас тут всё настоящее любят."]],
	["CitizenMarya", "Купчиха Марья", Vector3(287.2, 0.0, 63.8), 180.0,
		["В магазине товаров и рецепты кваса продают. Купишь рецепт — сваришь сорт, не дожидаясь ярмарки.", "Доски с лесопилки у нас в цене: город строится."]],
	["CitizenProkhor", "Почтальон Прохор", Vector3(267.0, 0.0, 70.0), 180.0,
		["Письма из города доходят быстро. А вот в горы — как повезёт.", "Кредитор твой, говорят, сам в город захаживает. Хмурый, а квас хвалит."]],
	["CitizenEgor", "Староста Егор", Vector3(200.9, 0.0, 45.9), -90.0,
		["Ярмарка на Октябрьской площади — три раза в год: весной, летом и осенью. Судьи строгие, но справедливые.", "Сдашь партию к столу — глядишь, и золотой знак получишь."]],
]
## Ходячие горожане: [имя узла, подпись, скорость, [точки маршрута], реплики].
## Walker02 (Студент, ул. Ленина) и Walker05 (Мастеровой, перед домами) дают
## поручения помощи (core/city_help.gd); остальные — просто гуляют и беседуют.
const WALKERS: Array = [
	["Walker01", "Горожанка с корзиной", 0.95,
		[Vector3(165.0, 0.0, 54.3), Vector3(280.0, 0.0, 54.3)],
		["Октябрьский проспект — главный в городе: от моста до самого центра.", "Летом липы на улице Ленина цветут — весь квартал пахнет."]],
	["Walker02", "Студент", 1.10,
		[Vector3(136.0, 0.0, 64.3), Vector3(286.0, 0.0, 64.3)],
		["ПсковГУ на Ленина, 2 — белый, с колоннами. Мимо не пройдёшь.", "Дом Чернова с эркерами — самый нарядный на улице."]],
	["Walker03", "Горожанка", 1.0,
		[Vector3(211.0, 0.0, 51.5), Vector3(279.5, 0.0, 51.5)],
		["Детский парк раньше был губернаторским садом, а теперь тут гуляют все.", "Двор Постникова с оранжевыми крышами — как с картинки."]],
	["Walker04", "Почтенный горожанин", 0.9,
		[Vector3(237.4, 0.0, 40.4), Vector3(237.4, 0.0, 54.2)],
		["В Поганкиных палатах — картинная галерея, сокровищница русской иконы.", "У памятника княгине Ольге всегда кто-нибудь да фотографируется."]],
	["Walker05", "Мастеровой", 1.05,
		[Vector3(153.5, 0.0, 69.3), Vector3(230.5, 0.0, 69.3)],
		["Дом Батова на Ленина, 8 — купеческий особняк, а рядом — дом Гельдта, красного кирпича.", "На Некрасова раньше была Губернаторская улица."]],
	["Walker06", "Приказчик", 1.0,
		[Vector3(124.5, 0.0, 36.8), Vector3(198.5, 0.0, 36.8)],
		["Дом купца Курбатова на Советской, 42 — с вальмовой крышей, крепкий.", "У церкви Василия на Горке и венчают, и просто заходят свечку поставить."]],
]

## Фонари Октябрьского проспекта (по обе стороны) и липы: [x, z, масштаб].
const LAMP_X: Array = [128.0, 168.0, 207.0, 246.0, 280.0, 324.0]
const TREES: Array = [
	# Липы пешеходной улицы Ленина (z=63.3).
	[137.0, 63.3, 0.95], [158.0, 63.3, 1.0], [187.0, 63.3, 0.95], [218.0, 63.3, 1.0],
	[234.5, 63.3, 0.9], [266.0, 63.3, 0.95], [276.0, 63.3, 0.95], [308.0, 63.3, 1.0],
	[321.0, 63.3, 0.95],
	# Газон Поганкиных палат.
	[140.2, 41.6, 0.95], [140.2, 54.0, 0.9],
	# Холм церкви Василия на Горке.
	[169.3, 41.4, 0.9], [184.4, 41.4, 0.85], [184.4, 51.0, 0.85],
	# Октябрьская площадь.
	[187.2, 42.4, 0.85], [207.6, 41.2, 0.85], [207.8, 54.0, 0.8],
	# Детский парк.
	[214.0, 49.2, 0.9], [224.0, 41.0, 1.0], [232.5, 41.0, 0.9],
	[259.5, 48.8, 0.85], [261.0, 41.8, 0.95], [271.0, 45.6, 0.9], [277.5, 41.6, 0.95],
	[263.5, 54.2, 0.8], [279.0, 53.4, 0.8],
	# Газон перед ПсковГУ.
	[204.0, 36.9, 0.95], [230.0, 36.9, 0.95],
	# Южные дворы.
	[133.2, 24.0, 0.9], [148.2, 23.8, 0.85], [162.3, 24.1, 0.9], [177.5, 23.6, 0.85],
	[196.0, 24.0, 0.9], [243.0, 24.0, 0.85], [255.3, 24.1, 0.9], [268.5, 24.0, 0.85],
	[278.5, 29.0, 0.95], [279.5, 37.0, 0.85],
	# Юго-восточный угол.
	[284.5, 30.0, 0.95], [296.0, 27.5, 0.9], [306.0, 34.0, 1.0], [320.0, 32.0, 0.9],
	[330.5, 29.5, 0.95], [288.0, 38.0, 0.85], [300.0, 39.2, 0.9], [331.5, 37.5, 0.9],
	[331.0, 43.0, 0.85],
	# Северные дворы за домами 1–8.
	[128.5, 85.0, 0.95], [142.0, 82.5, 0.85], [146.0, 90.0, 0.95], [160.0, 86.5, 0.9],
	[172.0, 90.5, 0.9], [184.0, 84.0, 0.85], [196.0, 89.0, 0.9], [208.0, 85.0, 0.85],
	[222.0, 90.0, 0.95], [236.0, 84.5, 0.85], [250.0, 88.5, 0.9], [259.0, 84.0, 0.85],
	# Сквер у Дома Советов.
	[270.0, 75.6, 1.0], [281.0, 75.6, 1.0], [305.0, 75.6, 1.0], [317.0, 75.6, 0.95],
	[329.5, 75.8, 1.0], [270.5, 84.5, 0.95], [284.0, 88.0, 1.0], [299.0, 84.5, 0.95],
	[313.0, 88.5, 1.0], [329.0, 84.0, 0.95], [305.0, 81.0, 0.9], [322.0, 81.0, 0.9],
]

const START_X := 120.0
const END_X := 334.0
## Дорога долины уже лежит на x −85..85, поэтому городская продолжает её с 85.
const ROAD_START_X := 85.0
const ROAD_Z := 59.0
const ROAD_WIDTH := 6.0
const GROUND_MIN_Z := 22.0
const GROUND_MAX_Z := 94.0

## Точки лавки города (x=146) и магазина товаров (x=292) на Октябрьском проспекте.
const CITY_SALES_POINT := Vector3(146.0, 0.0, ROAD_Z)
const CITY_SUPPLY_POINT := Vector3(292.0, 0.0, ROAD_Z)
## Павильон стоит у обочины: центр за краем полосы (z 56..62) на её ширину.
const STALL_SIZE := Vector3(4.0, 3.0, 3.0)
const PAVILION_Z := ROAD_Z + ROAD_WIDTH + STALL_SIZE.z * 0.5
## Верх кирпичной кладки, карниз и конёк крыши (локальные Y павильона;
## фасад смотрит на -Z, к дороге).
const EAVE_Y := 3.16
const RIDGE_Y := 4.62
const SIGN_Y := 2.725
## Проём окна продавца «Лавки города» в передней стене (координаты фасада x/y):
## вырезается из кладки, чтобы изнутри были видны прилавок, покупатель и улица.
const SELLER_WINDOW_OPENING := Rect2(-1.40, 0.94, 1.36, 1.251)
## Чистый проём окна продавца (между каменными откосами/подоконником) — в него
## смотрит камера продавца во время 3D-торга (ui/haggle_minigame.gd).
const SELLER_WINDOW_CLEAR := Rect2(-1.28, 0.98, 1.12, 1.12)

var _prims := {}
## Габариты зданий для запечённых AO-подтёков у цоколей: [{x, z, w, d}].
var _house_footprints: Array = []
var _night_cache := -1.0


func _ready() -> void:
	_build_ground()
	_build_road()
	_build_parking()
	_build_shops()
	_build_houses()
	_build_fence_colliders()
	_build_decor()
	_build_street_props()
	_build_lamp_lights()
	_build_decor_colliders()
	_build_wind_flags()
	_build_fair()
	_build_residents()
	_build_walkers()
	_build_role_npcs()
	_build_volume()
	_apply_night_windows(true)


## Тёплые окна светятся вечером/ночью по тем же границам дня, что и фонари.
func _process(_delta: float) -> void:
	_apply_night_windows(false)


func _apply_night_windows(force: bool) -> void:
	var night := LampPoolScript.night_factor(clampf(float(WorldState.time_of_day), 0.0, 1.0))
	if force or absf(night - _night_cache) > 0.004:
		_night_cache = night
		HouseKitScript.set_night(night)


## Две точки города: лавка города (продажа кваса) и магазин товаров
## (расходники/рецепты). Между ними 146 м по Октябрьскому проспекту.
func _build_shops() -> void:
	_add_shop(
		make_shop("CitySalesShop", "shop_city_sales", "city_sales",
			"Лавка города", CITY_SALES_POINT),
		"Лавка города",
		Color(0.15, 0.34, 0.25)
	)
	_add_shop(
		make_shop("CitySupplyShop", "shop_city_supply", "city_supply",
			"Магазин товаров", CITY_SUPPLY_POINT),
		"Магазин товаров",
		Color(0.17, 0.30, 0.47)
	)


## Интерактив точки города: свой station_id, режим окна ShopUi, заголовок и
## точка прилавка. Статическая — тест зовёт без сцены.
static func make_shop(node_name: String, station_id: String, mode: String,
		title: String, point: Vector3) -> Node3D:
	var shop := ShopInteractableScript.new()
	shop.name = node_name
	shop.station_id = station_id
	shop.station_name = title
	shop.title = title
	shop.mode = mode
	shop.shop_point = point
	# Точка сдачи остаётся на дороге, а сам павильон — у обочины.
	shop.position = Vector3(point.x, point.y, PAVILION_Z)
	return shop


## Павильон у обочины. color — акцент навеса и вывески. Коробка Stall остаётся
## телу-основе с тёмным швом кладки (тест меряет её габарит), все детали — в
## дочернем узле Building.
func _add_shop(shop: Node3D, title: String, color: Color) -> void:
	var supply := String(shop.get("mode")) == "city_supply"
	var pal := _shop_palette(supply, color)
	var geo := {"tools": {}, "mats": {}, "extra": []}
	for key in pal:
		geo["mats"][key] = _shop_material(String(key), pal[key])

	var mesh := BoxMesh.new()
	mesh.size = STALL_SIZE
	mesh.material = geo["mats"]["mortar"]
	var stall := MeshInstance3D.new()
	stall.name = "Stall"
	stall.mesh = mesh
	stall.position = Vector3(0.0, STALL_SIZE.y * 0.5, 0.0)
	shop.add_child(stall)

	_shop_shell(geo, not supply)
	if supply:
		_shop_facade_supply(geo)
	else:
		_shop_facade_sales(geo)
	_finish_geo(geo, shop, "Building")

	var sign_label := Label3D.new()
	sign_label.name = "Sign"
	sign_label.text = title
	sign_label.font_size = 64
	sign_label.pixel_size = clampf(2.85 / (float(title.length()) * 0.60 * 64.0),
		0.0038, 0.0056)
	sign_label.modulate = Color(1.0, 0.93, 0.76)
	sign_label.outline_size = 12
	sign_label.outline_modulate = Color(0.10, 0.07, 0.04)
	sign_label.position = Vector3(0.0, SIGN_Y, -1.69)
	sign_label.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	shop.add_child(sign_label)
	add_child(shop)


# ---------------------------------------------------------------------------
# Палитра и материалы павильонов
# ---------------------------------------------------------------------------

## Тёплая городская гамма. Лавка — красный кирпич и тёплый камень, магазин —
## бурый кирпич и серый камень; color — акцент навеса и вывески.
func _shop_palette(supply: bool, color: Color) -> Dictionary:
	if supply:
		return {
			"mortar": Color(0.20, 0.19, 0.17),
			"brick": Color(0.45, 0.25, 0.18),
			"brick_alt": Color(0.51, 0.29, 0.20),
			"stone": Color(0.65, 0.64, 0.59),
			"stone_dark": Color(0.50, 0.50, 0.47),
			"wood": Color(0.30, 0.19, 0.11),
			"wood_light": Color(0.56, 0.39, 0.22),
			"metal": Color(0.16, 0.17, 0.19),
			"brass": Color(0.76, 0.59, 0.28),
			"roof": Color(0.33, 0.36, 0.42),
			"roof_alt": Color(0.27, 0.30, 0.36),
			"roof_dark": Color(0.19, 0.21, 0.26),
			"glass": Color(0.09, 0.15, 0.21),
			"accent": color,
			"cream": Color(0.90, 0.88, 0.80),
			"lamp": Color(1.0, 0.84, 0.50),
			"amber": Color(0.43, 0.24, 0.07),
			"sack": Color(0.58, 0.49, 0.33),
		}
	return {
		"mortar": Color(0.23, 0.19, 0.16),
		"brick": Color(0.56, 0.24, 0.16),
		"brick_alt": Color(0.62, 0.29, 0.19),
		"stone": Color(0.80, 0.73, 0.58),
		"stone_dark": Color(0.64, 0.56, 0.43),
		"wood": Color(0.33, 0.20, 0.11),
		"wood_light": Color(0.60, 0.41, 0.22),
		"metal": Color(0.17, 0.17, 0.18),
		"brass": Color(0.80, 0.61, 0.27),
		"roof": Color(0.62, 0.30, 0.17),
		"roof_alt": Color(0.55, 0.26, 0.15),
		"roof_dark": Color(0.40, 0.18, 0.11),
		"glass": Color(0.10, 0.16, 0.20),
		"accent": color,
		"cream": Color(0.94, 0.89, 0.76),
		"lamp": Color(1.0, 0.84, 0.50),
		"amber": Color(0.45, 0.25, 0.07),
		"sack": Color(0.60, 0.50, 0.34),
	}


func _shop_material(key: String, color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	material.metallic_specular = 0.14
	match key:
		"metal":
			material.metallic = 0.55
			material.roughness = 0.45
		"brass":
			material.metallic = 0.7
			material.roughness = 0.35
		"glass":
			material.metallic = 0.4
			material.roughness = 0.12
		"amber":
			material.metallic = 0.15
			material.roughness = 0.2
		"lamp":
			material.roughness = 0.35
			material.emission_enabled = true
			material.emission = Color(1.0, 0.70, 0.34)
			material.emission_energy_multiplier = 1.6
		"brick", "brick_alt":
			HouseKitScript.apply_pattern(material, "brick", 1.0)
		"stone", "stone_dark":
			HouseKitScript.apply_pattern(material, "stone", 0.9)
		"cream":
			HouseKitScript.apply_pattern(material, "plaster", 0.9)
		"wood", "wood_light":
			HouseKitScript.apply_pattern(material, "wood", 1.8)
		"roof", "roof_alt", "roof_dark":
			HouseKitScript.apply_pattern(material, "roof", 1.15)
	return material


# ---------------------------------------------------------------------------
# Батч-геометрия: примитивы копятся в SurfaceTool по ключу материала
# ---------------------------------------------------------------------------

func _prim(key: String) -> PrimitiveMesh:
	if _prims.has(key):
		return _prims[key]
	var mesh: PrimitiveMesh
	match key:
		"cyl":
			var cyl := CylinderMesh.new()
			cyl.top_radius = 1.0
			cyl.bottom_radius = 1.0
			cyl.height = 1.0
			cyl.radial_segments = 20
			cyl.rings = 1
			mesh = cyl
		"tile":
			# Мелкие валики (каркас навеса, черепица, жёлоб) — 10 сегментов.
			var thin := CylinderMesh.new()
			thin.top_radius = 1.0
			thin.bottom_radius = 1.0
			thin.height = 1.0
			thin.radial_segments = 10
			thin.rings = 1
			mesh = thin
		"cone":
			var cone := CylinderMesh.new()
			cone.top_radius = 0.02
			cone.bottom_radius = 1.0
			cone.height = 1.0
			cone.radial_segments = 20
			cone.rings = 1
			mesh = cone
		"lantern":
			# Гранёный (шестигранный) стакан фонаря, сужается книзу.
			var hex := CylinderMesh.new()
			hex.top_radius = 1.0
			hex.bottom_radius = 0.62
			hex.height = 1.0
			hex.radial_segments = 6
			hex.rings = 1
			mesh = hex
		"ball":
			var ball := SphereMesh.new()
			ball.radius = 1.0
			ball.height = 2.0
			ball.radial_segments = 14
			ball.rings = 7
			mesh = ball
		"torus":
			var torus := TorusMesh.new()
			torus.inner_radius = 0.9
			torus.outer_radius = 1.0
			torus.rings = 22
			torus.ring_segments = 8
			mesh = torus
		"torus_sm":
			# Мелкие обручи и венчики: 14 × 6 сегментов.
			var ring := TorusMesh.new()
			ring.inner_radius = 0.9
			ring.outer_radius = 1.0
			ring.rings = 14
			ring.ring_segments = 6
			mesh = ring
		"prism":
			var prism := PrismMesh.new()
			prism.size = Vector3.ONE
			mesh = prism
		"quad":
			# Односторонняя плоскость (лицом в +Z): стекло окна продавца видно
			# снаружи и отсекается back-face culling изнутри — обзор не перекрывает.
			var quad := QuadMesh.new()
			quad.size = Vector2(1.0, 1.0)
			mesh = quad
		_:
			var box := BoxMesh.new()
			box.size = Vector3.ONE
			mesh = box
	_prims[key] = mesh
	return mesh


func _geo_add(geo: Dictionary, mat: String, mesh: Mesh, xf: Transform3D) -> void:
	var tools: Dictionary = geo["tools"]
	var tool: SurfaceTool = tools.get(mat)
	if tool == null:
		tool = SurfaceTool.new()
		tools[mat] = tool
	tool.append_from(mesh, 0, xf)


func _geo_put(geo: Dictionary, mat: String, base: Transform3D, pos: Vector3,
		size: Vector3, rot: Vector3, prim: String) -> void:
	var xf := base * Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos)
	_geo_add(geo, mat, _prim(prim), xf)


## Коробка: center/размер в локальных осях фасада (base).
func _gb(geo: Dictionary, mat: String, base: Transform3D, pos: Vector3,
		size: Vector3, rot := Vector3.ZERO) -> void:
	_geo_put(geo, mat, base, pos, size, rot, "box")


## Цилиндр/призма вдоль Y (до поворота rot): radius, height.
func _gc(geo: Dictionary, mat: String, base: Transform3D, pos: Vector3,
		radius: float, height: float, rot := Vector3.ZERO, prim := "cyl") -> void:
	_geo_put(geo, mat, base, pos, Vector3(radius, height, radius), rot, prim)


## Эллипсоид: radii — полуоси.
func _gs(geo: Dictionary, mat: String, base: Transform3D, pos: Vector3,
		radii: Vector3, rot := Vector3.ZERO) -> void:
	_geo_put(geo, mat, base, pos, radii, rot, "ball")


## Кольцо (тор) вокруг Y: радиус кольца и радиус трубки.
func _gr(geo: Dictionary, mat: String, base: Transform3D, pos: Vector3,
		ring: float, tube: float, rot := Vector3.ZERO, prim := "torus_sm") -> void:
	_geo_put(geo, mat, base, pos, Vector3(ring / 0.95, tube / 0.05, ring / 0.95), rot, prim)


## Конус вершиной вверх: радиус основания и высота.
func _gk(geo: Dictionary, mat: String, base: Transform3D, pos: Vector3,
		radius: float, height: float, rot := Vector3.ZERO) -> void:
	_geo_put(geo, mat, base, pos, Vector3(radius, height, radius), rot, "cone")


## Треугольная призма-фронтон: ширина, высота, толщина.
func _gp(geo: Dictionary, mat: String, base: Transform3D, pos: Vector3,
		size: Vector3) -> void:
	_geo_put(geo, mat, base, pos, size, Vector3.ZERO, "prism")


func _finish_geo(geo: Dictionary, parent: Node3D, node_name: String) -> void:
	var holder := Node3D.new()
	holder.name = node_name
	parent.add_child(holder)
	var mats: Dictionary = geo["mats"]
	var tools: Dictionary = geo["tools"]
	for key in tools:
		var tool: SurfaceTool = tools[key]
		tool.set_material(mats[key])
		var instance := MeshInstance3D.new()
		instance.name = String(key).to_pascal_case()
		instance.mesh = tool.commit()
		holder.add_child(instance)
	var index := 0
	for extra in geo["extra"]:
		index += 1
		var instance := MeshInstance3D.new()
		instance.name = "Lathe%02d" % index
		instance.mesh = extra["mesh"]
		instance.material_override = mats[extra["mat"]]
		holder.add_child(instance)


## Тело вращения вокруг Y с гладкими нормалями: profile — пары (радиус, высота)
## снизу вверх. Две точки на одной высоте дают жёсткую кромку (крышка, борт).
func _lathe(tool: SurfaceTool, profile: Array, segments: int, base: Transform3D) -> void:
	var count := profile.size()
	var seg_n: Array[Vector2] = []
	for i in count - 1:
		var d: Vector2 = profile[i + 1] - profile[i]
		seg_n.append(Vector2(d.y, -d.x).normalized() if d.length_squared() > 1e-10
			else Vector2.ZERO)
	for i in count:
		var n := Vector2.ZERO
		if i > 0:
			n += seg_n[i - 1]
		if i < count - 1:
			n += seg_n[i]
		if n.length_squared() < 1e-10:
			n = Vector2(0.0, 1.0)
		n = n.normalized()
		var point: Vector2 = profile[i]
		for j in segments:
			var angle := TAU * float(j) / float(segments)
			var ca := cos(angle)
			var sa := sin(angle)
			tool.set_normal((base.basis * Vector3(n.x * ca, n.y, n.x * sa)).normalized())
			tool.add_vertex(base * Vector3(point.x * ca, point.y, point.x * sa))
	for i in count - 1:
		for j in segments:
			var a := i * segments + j
			var b := i * segments + (j + 1) % segments
			var c := (i + 1) * segments + (j + 1) % segments
			var d2 := (i + 1) * segments + j
			tool.add_index(a)
			tool.add_index(b)
			tool.add_index(c)
			tool.add_index(a)
			tool.add_index(c)
			tool.add_index(d2)


# ---------------------------------------------------------------------------
# Корпус павильона: цоколь, рустованная кладка, угловые камни, крыша
# ---------------------------------------------------------------------------

func _shop_shell(geo: Dictionary, seller_window: bool = false) -> void:
	var id := Transform3D.IDENTITY
	var hw := STALL_SIZE.x * 0.5
	var hd := STALL_SIZE.z * 0.5
	# У «Лавки города» в передней стене — настоящий проём окна продавца.
	var opening: Rect2 = SELLER_WINDOW_OPENING if seller_window else Rect2()
	# Каменный цоколь в два уступа.
	_gb(geo, "stone_dark", id, Vector3(0.0, 0.18, 0.0),
		Vector3(hw * 2.0 + 0.36, 0.36, hd * 2.0 + 0.36))
	_gb(geo, "stone", id, Vector3(0.0, 0.40, 0.0),
		Vector3(hw * 2.0 + 0.46, 0.08, hd * 2.0 + 0.46))
	# Нижний ярус — рустованные каменные блоки (2 ряда), верхний — кирпич (12 рядов).
	var y0 := 0.44
	var rust_pitch := 0.50
	for row in 2:
		var y := y0 + rust_pitch * (row + 0.5)
		var mat := "stone" if row % 2 == 0 else "stone_dark"
		_masonry_row(geo, mat, y, 0.44, 0.50, 0.035, Vector2(hw, hd), 0.5, (row % 2) * 0.25, opening)
	var brick_y0 := y0 + rust_pitch * 2.0
	var brick_rows := 12
	var brick_pitch := (STALL_SIZE.y - 0.03 - brick_y0) / float(brick_rows)
	for row in brick_rows:
		var y := brick_y0 + brick_pitch * (row + 0.5)
		var mat := "brick" if row % 2 == 0 else "brick_alt"
		_masonry_row(geo, mat, y, brick_pitch - 0.028, 0.25, 0.02, Vector2(hw, hd), 0.5, (row % 2) * 0.125, opening)
	_shop_quoins(geo, hw, hd, y0, STALL_SIZE.y - 0.02)
	# Карниз в две ступени.
	_gb(geo, "stone", id, Vector3(0.0, 3.01, 0.0),
		Vector3(hw * 2.0 + 0.42, 0.10, hd * 2.0 + 0.42))
	_gb(geo, "stone", id, Vector3(0.0, 3.11, 0.0),
		Vector3(hw * 2.0 + 0.60, 0.10, hd * 2.0 + 0.60))
	_shop_roof(geo, hw, hd)
	_shop_side_windows(geo, hw, hd)


## Ряд кладки по четырём стенам: блоки с зазорами-швами, не заходят на угловые
## камни (margin). Нечётные ряды сдвинуты на полблока и подрезаны по краям.
func _masonry_row(geo: Dictionary, mat: String, y: float, block_h: float,
		pitch: float, protrude: float, half: Vector2, margin: float, shift: float,
		opening: Rect2 = Rect2()) -> void:
	var id := Transform3D.IDENTITY
	var gap := 0.022
	var depth := 0.06 + protrude
	var span_x := half.x - margin
	var span_z := half.y - margin
	var cut_front := opening.size.x > 0.0 \
		and y + block_h * 0.5 > opening.position.y and y - block_h * 0.5 < opening.end.y
	for k in range(int(floor((-span_x - shift) / pitch)), int(ceil((span_x - shift) / pitch))):
		var a := maxf(-span_x, k * pitch + shift + gap * 0.5)
		var b := minf(span_x, (k + 1) * pitch + shift - gap * 0.5)
		if b - a < 0.03:
			continue
		var mid := (a + b) * 0.5
		for side in [-1.0, 1.0]:
			if side < 0.0 and cut_front:
				# Передняя стена: блоки режутся по краям проёма окна продавца.
				for seg in [[a, minf(b, opening.position.x)], [maxf(a, opening.end.x), b]]:
					var s0 := float(seg[0])
					var s1 := float(seg[1])
					if s1 - s0 < 0.03:
						continue
					_gb(geo, mat, id, Vector3((s0 + s1) * 0.5, y, side * (half.y + (protrude - 0.06) * 0.5)),
						Vector3(s1 - s0, block_h, depth))
				continue
			_gb(geo, mat, id, Vector3(mid, y, side * (half.y + (protrude - 0.06) * 0.5)),
				Vector3(b - a, block_h, depth))
	for k in range(int(floor((-span_z - shift) / pitch)), int(ceil((span_z - shift) / pitch))):
		var a := maxf(-span_z, k * pitch + shift + gap * 0.5)
		var b := minf(span_z, (k + 1) * pitch + shift - gap * 0.5)
		if b - a < 0.03:
			continue
		var mid := (a + b) * 0.5
		for side in [-1.0, 1.0]:
			_gb(geo, mat, id, Vector3(side * (half.x + (protrude - 0.06) * 0.5), y, mid),
				Vector3(depth, block_h, b - a))


## Угловые камни (квадры): длинные и короткие через ряд, выступают над кладкой.
func _shop_quoins(geo: Dictionary, hw: float, hd: float, y0: float, y1: float) -> void:
	var id := Transform3D.IDENTITY
	var rows := 12
	var pitch := (y1 - y0) / float(rows)
	for row in rows:
		var y := y0 + pitch * (row + 0.5)
		var h := pitch - 0.035
		var long := row % 2 == 0
		var p_front := 0.075 if long else 0.050
		var p_side := 0.055 if long else 0.040
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_gb(geo, "stone", id,
					Vector3(sx * (hw - 0.26), y, sz * (hd + (p_front - 0.07) * 0.5)),
					Vector3(0.52, h, 0.07 + p_front))
				_gb(geo, "stone_dark", id,
					Vector3(sx * (hw + (p_side - 0.07) * 0.5), y, sz * (hd - 0.26)),
					Vector3(0.07 + p_side, h, 0.52))


## Крыша: двускатная, конёк вдоль Z (фронтон смотрит на дорогу), 6 нахлёстных
## рядов черепицы на каждом скате, жёлоб, коньковый валик и резные фронтоны.
func _shop_roof(geo: Dictionary, hw: float, hd: float) -> void:
	var id := Transform3D.IDENTITY
	var eave_x := hw + 0.42
	var rise := RIDGE_Y - EAVE_Y
	var slope := Vector2(eave_x, rise).length()
	var beta := atan2(rise, eave_x)
	var roof_z := hd + 0.38
	var depth := roof_z * 2.0
	for side: float in [-1.0, 1.0]:
		var u := Vector2(side * eave_x, -rise) / slope
		var n := Vector2(side * rise, eave_x) / slope
		var ridge := Vector2(0.0, RIDGE_Y)
		var rot_z := -beta * side
		# Тёмная плита ската под черепицей.
		var slab := ridge + u * (slope * 0.5) - n * 0.05
		_gb(geo, "roof_dark", id, Vector3(slab.x, slab.y, 0.0),
			Vector3(slope + 0.08, 0.10, depth - 0.06), Vector3(0.0, 0.0, rot_z))
		# Черепица: 6 нахлёстных рядов, каждый ряд — 8 плиток со сдвигом через ряд.
		var courses := 6
		var step := slope / float(courses)
		var tile_pitch := depth / 8.0
		for k in courses:
			var length := step + 0.09
			var c := ridge + u * (k * step + length * 0.5) + n * (0.018 + 0.013 * k)
			var shift := (tile_pitch * 0.5) if k % 2 == 1 else 0.0
			for ti in range(int(floor(-depth * 0.5 / tile_pitch)) - 1,
					int(ceil(depth * 0.5 / tile_pitch)) + 1):
				var a := maxf(-depth * 0.5, ti * tile_pitch + shift + 0.009)
				var b := minf(depth * 0.5, (ti + 1) * tile_pitch + shift - 0.009)
				if b - a < 0.06:
					continue
				var tile_mat := "roof" if posmod(ti + k, 2) == 0 else "roof_alt"
				_gb(geo, tile_mat, id, Vector3(c.x, c.y, (a + b) * 0.5),
					Vector3(length, 0.05, b - a), Vector3(0.0, 0.0, rot_z))
		# Жёлоб под свесом.
		_gc(geo, "metal", id, Vector3(side * (eave_x + 0.03), EAVE_Y - 0.06, 0.0),
			0.06, depth + 0.02, Vector3(PI * 0.5, 0.0, 0.0), "tile")
		# Резной карниз фронтона (по скату, в плоскости свеса).
		var trim := ridge + u * (slope * 0.5) - n * 0.09
		for sz in [-1.0, 1.0]:
			_gb(geo, "stone", id, Vector3(trim.x, trim.y, sz * roof_z * 0.97),
				Vector3(slope + 0.06, 0.17, 0.12), Vector3(0.0, 0.0, rot_z))
	# Коньковый валик.
	_gc(geo, "roof_dark", id, Vector3(0.0, RIDGE_Y + 0.07, 0.0), 0.11, depth + 0.04,
		Vector3(PI * 0.5, 0.0, 0.0))
	# Фронтоны: кирпичные треугольники под скатами, слуховое окно на переднем.
	var gable_h := rise
	for sz in [-1.0, 1.0]:
		_gp(geo, "brick", id, Vector3(0.0, EAVE_Y + gable_h * 0.5, sz * (hd + 0.02)),
			Vector3(hw * 2.0, gable_h, 0.18))
		# Акротерий на вершине фронтона.
		_gs(geo, "stone", id, Vector3(0.0, RIDGE_Y + 0.03, sz * roof_z * 0.94),
			Vector3(0.09, 0.10, 0.09))
	_gr(geo, "stone_dark", id, Vector3(0.0, 3.74, -1.66), 0.33, 0.05,
		Vector3(PI * 0.5, 0.0, 0.0), "torus")
	_gc(geo, "glass", id, Vector3(0.0, 3.74, -1.63), 0.27, 0.05,
		Vector3(PI * 0.5, 0.0, 0.0))
	_gb(geo, "brass", id, Vector3(0.0, 3.74, -1.67), Vector3(0.56, 0.035, 0.04))
	_gb(geo, "brass", id, Vector3(0.0, 3.74, -1.67), Vector3(0.035, 0.56, 0.04))


# ---------------------------------------------------------------------------
# Фасад: вывеска, витрина, дверь, навес, фонарь, прилавок, товар у входа
# ---------------------------------------------------------------------------

## Вывеска на фризе под карнизом: цветное поле в латунной раме.
func _shop_sign(geo: Dictionary) -> void:
	var id := Transform3D.IDENTITY
	_gb(geo, "accent", id, Vector3(0.0, SIGN_Y, -1.58), Vector3(3.50, 0.37, 0.09))
	_gb(geo, "brass", id, Vector3(0.0, SIGN_Y + 0.225, -1.60), Vector3(3.64, 0.06, 0.13))
	_gb(geo, "brass", id, Vector3(0.0, SIGN_Y - 0.215, -1.60), Vector3(3.64, 0.06, 0.13))
	for sx in [-1.0, 1.0]:
		_gb(geo, "brass", id, Vector3(sx * 1.79, SIGN_Y, -1.60), Vector3(0.06, 0.50, 0.13))


## Витрина: каменная обвязка с замковым камнем, стекло, деревянные переплёты.
## base — плоскость стены (перед/бок/зад), координаты локальные для фасада.
func _shop_window(geo: Dictionary, cx: float, cy: float, w: float, h: float,
		base := Transform3D.IDENTITY) -> void:
	var jamb := 0.12
	_gb(geo, "glass", base, Vector3(cx, cy, -1.57), Vector3(w, h, 0.05))
	for k in [-1.0, 1.0]:
		_gb(geo, "wood", base, Vector3(cx + k * w / 6.0, cy, -1.61), Vector3(0.045, h, 0.07))
	_gb(geo, "wood", base, Vector3(cx, cy, -1.61), Vector3(w, 0.045, 0.07))
	for k in [-1.0, 1.0]:
		_gb(geo, "stone", base, Vector3(cx + k * (w * 0.5 + jamb * 0.5), cy, -1.60),
			Vector3(jamb, h + 0.02, 0.16))
	_gb(geo, "stone", base, Vector3(cx, cy + h * 0.5 + 0.075, -1.61),
		Vector3(w + jamb * 2.0 + 0.06, 0.15, 0.18))
	_gb(geo, "stone_dark", base, Vector3(cx, cy + h * 0.5 + 0.095, -1.63),
		Vector3(0.16, 0.20, 0.20))
	_gb(geo, "stone_dark", base, Vector3(cx, cy - h * 0.5 - 0.05, -1.68),
		Vector3(w + jamb * 2.0 + 0.12, 0.10, 0.30))


## Окно продавца «Лавки города»: проём в стене (SELLER_WINDOW_OPENING), каменная
## обвязка снаружи и деревянная обшивка изнутри. Нижняя часть открыта — продавец
## за прилавком видит покупателя на улице (3D-торг, ui/haggle_minigame.gd).
func _shop_seller_window(geo: Dictionary) -> void:
	var id := Transform3D.IDENTITY
	var r := SELLER_WINDOW_CLEAR
	var cx := r.position.x + r.size.x * 0.5
	var cy := r.position.y + r.size.y * 0.5
	var w := r.size.x
	var h := r.size.y
	var jamb := 0.12
	for k in [-1.0, 1.0]:
		_gb(geo, "stone", id, Vector3(cx + k * (w * 0.5 + jamb * 0.5), cy, -1.60),
			Vector3(jamb, h + 0.02, 0.16))
	_gb(geo, "stone", id, Vector3(cx, cy + h * 0.5 + 0.075, -1.61),
		Vector3(w + jamb * 2.0 + 0.06, 0.15, 0.18))
	_gb(geo, "stone_dark", id, Vector3(cx, cy + h * 0.5 + 0.095, -1.63),
		Vector3(0.16, 0.20, 0.20))
	_gb(geo, "stone_dark", id, Vector3(cx, cy - h * 0.5 - 0.05, -1.68),
		Vector3(w + jamb * 2.0 + 0.12, 0.10, 0.30))
	# Изнутри: светлая обшивка передней стены с тем же проёмом, деревянная
	# обвязка окна и прозрачное стекло (снаружи окно выглядит витриной).
	var z_in := -1.44
	var x0 := r.position.x
	var x1 := r.end.x
	var y0 := r.position.y
	var y1 := r.end.y
	var half_w := STALL_SIZE.x * 0.5 - 0.02
	_gb(geo, "cream", id, Vector3((-half_w + x0) * 0.5, 1.5, z_in),
		Vector3(x0 + half_w, 3.0, 0.05))
	_gb(geo, "cream", id, Vector3((x1 + half_w) * 0.5, 1.5, z_in),
		Vector3(half_w - x1, 3.0, 0.05))
	_gb(geo, "cream", id, Vector3(cx, y0 * 0.5, z_in), Vector3(w, y0, 0.05))
	_gb(geo, "cream", id, Vector3(cx, (y1 + 3.0) * 0.5, z_in), Vector3(w, 3.0 - y1, 0.05))
	_gb(geo, "wood", id, Vector3(x0 - 0.025, cy, -1.415), Vector3(0.05, h + 0.10, 0.07))
	_gb(geo, "wood", id, Vector3(x1 + 0.025, cy, -1.415), Vector3(0.05, h + 0.10, 0.07))
	_gb(geo, "wood", id, Vector3(cx, y1 + 0.025, -1.415), Vector3(w + 0.10, 0.05, 0.07))
	_gb(geo, "wood", id, Vector3(cx, y0 - 0.025, -1.415), Vector3(w + 0.10, 0.05, 0.07))
	# Стекло снаружи: односторонняя плоскость лицом на улицу (-Z). Изнутри её
	# back-face не рисуется, поэтому продавцу окно не мешает.
	_geo_put(geo, "glass", id, Vector3(cx, cy, -1.585), Vector3(w, h, 1.0),
		Vector3(0.0, PI, 0.0), "quad")


## Дверь: каменная обвязка с замковым камнем, порог-ступень, филёнчатое
## полотно с застеклённым верхом, латунная ручка. dw — ширина полотна.
func _shop_door(geo: Dictionary, cx: float, dw := 0.86) -> void:
	var id := Transform3D.IDENTITY
	var y0 := 0.44
	var top := 2.30
	var cy := (y0 + top) * 0.5
	var h := top - y0
	var hw := dw * 0.5
	for k in [-1.0, 1.0]:
		_gb(geo, "stone", id, Vector3(cx + k * (hw + 0.055), 1.41, -1.60),
			Vector3(0.11, 1.94, 0.16))
	_gb(geo, "stone", id, Vector3(cx, 2.385, -1.62), Vector3(dw + 0.28, 0.15, 0.19))
	_gb(geo, "stone_dark", id, Vector3(cx, 2.40, -1.65), Vector3(0.17, 0.15, 0.20))
	_gb(geo, "stone_dark", id, Vector3(cx, 0.08, -1.82), Vector3(dw + 0.36, 0.16, 0.54))
	_gb(geo, "wood", id, Vector3(cx, cy, -1.585), Vector3(dw, h, 0.08))
	# Нижняя филёнка: рамка из молдингов.
	var py := 1.03
	_gb(geo, "wood_light", id, Vector3(cx, py + 0.30, -1.64), Vector3(dw - 0.20, 0.06, 0.045))
	_gb(geo, "wood_light", id, Vector3(cx, py - 0.30, -1.64), Vector3(dw - 0.20, 0.06, 0.045))
	for k in [-1.0, 1.0]:
		_gb(geo, "wood_light", id, Vector3(cx + k * (hw - 0.13), py, -1.64),
			Vector3(0.06, 0.54, 0.045))
	# Верхнее застекление с переплётом.
	_gb(geo, "glass", id, Vector3(cx, 1.80, -1.62), Vector3(dw - 0.28, 0.60, 0.05))
	_gb(geo, "wood_light", id, Vector3(cx, 2.13, -1.65), Vector3(dw - 0.14, 0.06, 0.045))
	_gb(geo, "wood_light", id, Vector3(cx, 1.47, -1.65), Vector3(dw - 0.14, 0.06, 0.045))
	for k in [-1.0, 1.0]:
		_gb(geo, "wood_light", id, Vector3(cx + k * (hw - 0.10), 1.80, -1.65),
			Vector3(0.06, 0.72, 0.045))
	_gb(geo, "wood_light", id, Vector3(cx, 1.80, -1.65), Vector3(0.035, 0.60, 0.045))
	_gb(geo, "wood_light", id, Vector3(cx, 1.80, -1.656), Vector3(dw - 0.28, 0.035, 0.045))
	# Латунная ручка на планке.
	_gb(geo, "metal", id, Vector3(cx, 0.57, -1.635), Vector3(dw - 0.08, 0.16, 0.03))
	var hx := cx + hw - 0.11
	_gb(geo, "brass", id, Vector3(hx, 1.27, -1.632), Vector3(0.07, 0.24, 0.025))
	_gc(geo, "brass", id, Vector3(hx, 1.30, -1.655), 0.018, 0.06, Vector3(PI * 0.5, 0.0, 0.0), "tile")
	_gc(geo, "brass", id, Vector3(hx, 1.25, -1.675), 0.022, 0.16, Vector3.ZERO, "tile")


## Полосатый навес-маркиза со скруглёнными фестонами и металлическим каркасом.
func _shop_awning(geo: Dictionary, x0: float, x1: float) -> void:
	var id := Transform3D.IDENTITY
	var width := x1 - x0
	var cx := (x0 + x1) * 0.5
	var y_wall := 2.42
	var z_wall := -1.57
	var run := 0.98
	var drop := 0.32
	var slope_len := sqrt(run * run + drop * drop)
	var tilt := -atan2(drop, run)
	var z_out := z_wall - run
	var y_out := y_wall - drop
	var cy := (y_wall + y_out) * 0.5
	var cz := (z_wall + z_out) * 0.5
	var stripes := 6
	var sw := width / float(stripes)
	_gb(geo, "wood", id, Vector3(cx, cy - 0.012, cz), Vector3(width, 0.03, slope_len),
		Vector3(tilt, 0.0, 0.0))
	for i in stripes:
		var mat := "accent" if i % 2 == 0 else "cream"
		var sx := x0 + sw * (i + 0.5)
		_gb(geo, mat, id, Vector3(sx, cy, cz), Vector3(sw + 0.004, 0.05, slope_len),
			Vector3(tilt, 0.0, 0.0))
		# Фестон: полоса-подвес и скруглённый низ.
		_gb(geo, mat, id, Vector3(sx, y_out - 0.085, z_out - 0.012), Vector3(sw + 0.004, 0.17, 0.035))
		_gc(geo, mat, id, Vector3(sx, y_out - 0.17, z_out - 0.012), sw * 0.5, 0.035,
			Vector3(PI * 0.5, 0.0, 0.0), "tile")
	# Каркас: передняя штанга и два кронштейна к стене.
	_gc(geo, "metal", id, Vector3(cx, y_out - 0.02, z_out - 0.035), 0.022, width - 0.08,
		Vector3(0.0, 0.0, PI * 0.5), "tile")
	for ax in [x0 + 0.14, x1 - 0.14]:
		var a := Vector3(ax, 1.96, -1.60)
		var b := Vector3(ax, y_out - 0.03, z_out - 0.03)
		var d := b - a
		_gc(geo, "metal", id, (a + b) * 0.5, 0.02, d.length(),
			Vector3(atan2(d.z, d.y), 0.0, 0.0), "tile")


## Фонарь на кованом кронштейне: тёплое гранёное стекло, колпак, чаша.
func _shop_lantern(geo: Dictionary, x: float, y: float) -> void:
	var id := Transform3D.IDENTITY
	var lz := -1.97
	_gb(geo, "metal", id, Vector3(x, y + 0.24, -1.60), Vector3(0.11, 0.24, 0.06))
	_gc(geo, "metal", id, Vector3(x, y + 0.26, (lz - 1.57) * 0.5), 0.022,
		absf(lz + 1.57) + 0.02, Vector3(PI * 0.5, 0.0, 0.0), "tile")
	var a := Vector3(x, y + 0.10, -1.61)
	var b := Vector3(x, y + 0.25, lz + 0.05)
	var d := b - a
	_gc(geo, "metal", id, (a + b) * 0.5, 0.018, d.length(),
		Vector3(atan2(d.z, d.y), 0.0, 0.0), "tile")
	_gc(geo, "metal", id, Vector3(x, y + 0.24, lz), 0.016, 0.06, Vector3.ZERO, "tile")
	_gc(geo, "lamp", id, Vector3(x, y - 0.005, lz), 0.125, 0.26, Vector3.ZERO, "lantern")
	_gk(geo, "metal", id, Vector3(x, y + 0.19, lz), 0.185, 0.13)
	_gc(geo, "metal", id, Vector3(x, y - 0.165, lz), 0.055, 0.06, Vector3.ZERO, "lantern")
	_gs(geo, "brass", id, Vector3(x, y - 0.225, lz), Vector3(0.035, 0.04, 0.035))


## Деревянный прилавок перед витриной: столешница, филёнки, угловые стойки.
func _shop_counter(geo: Dictionary, cx: float, w: float) -> void:
	var id := Transform3D.IDENTITY
	_gb(geo, "wood", id, Vector3(cx, 0.425, -1.80), Vector3(w, 0.85, 0.52))
	_gb(geo, "wood_light", id, Vector3(cx, 0.88, -1.815), Vector3(w + 0.14, 0.06, 0.64))
	for s: float in [-1.0, 1.0]:
		var px := cx + s * (w * 0.25 - 0.02)
		_gb(geo, "wood_light", id, Vector3(px, 0.42, -2.085), Vector3(w * 0.5 - 0.20, 0.58, 0.05))
		_gb(geo, "wood", id, Vector3(px, 0.42, -2.072), Vector3(w * 0.5 - 0.34, 0.42, 0.02))
		_gb(geo, "wood_light", id, Vector3(cx + s * (w * 0.5 - 0.045), 0.43, -2.10),
			Vector3(0.09, 0.86, 0.09))


## Бутылка кваса: корпус, покатые плечи, горлышко, венчик (высота ~h).
func _bottle(geo: Dictionary, base: Vector3, h: float) -> void:
	var id := Transform3D.IDENTITY
	_gc(geo, "amber", id, base + Vector3(0.0, h * 0.33, 0.0), h * 0.175, h * 0.62, Vector3.ZERO, "tile")
	_gs(geo, "amber", id, base + Vector3(0.0, h * 0.64, 0.0), Vector3(h * 0.135, h * 0.14, h * 0.135))
	_gc(geo, "amber", id, base + Vector3(0.0, h * 0.80, 0.0), h * 0.062, h * 0.24, Vector3.ZERO, "tile")
	_gc(geo, "amber", id, base + Vector3(0.0, h * 0.925, 0.0), h * 0.078, h * 0.035, Vector3.ZERO, "tile")


## Деревянный ящик с тёмной обвязкой; pos — центр, yaw — поворот вокруг Y.
func _crate(geo: Dictionary, pos: Vector3, size: Vector3, yaw: float) -> void:
	var id := Transform3D.IDENTITY
	var rot := Vector3(0.0, yaw, 0.0)
	var basis := Basis.from_euler(rot)
	_gb(geo, "wood_light", id, pos, size, rot)
	_gb(geo, "wood", id, pos + Vector3(0.0, size.y * 0.5 - 0.03, 0.0),
		Vector3(size.x + 0.03, 0.05, size.z + 0.03), rot)
	_gb(geo, "wood", id, pos + Vector3(0.0, -size.y * 0.5 + 0.03, 0.0),
		Vector3(size.x + 0.03, 0.05, size.z + 0.03), rot)
	for k in [-1.0, 1.0]:
		for face in [-1.0, 1.0]:
			var off := basis * Vector3(k * (size.x * 0.5 - 0.035), 0.0, face * (size.z * 0.5 + 0.008))
			_gb(geo, "wood", id, pos + off, Vector3(0.055, size.y - 0.02, 0.025), rot)


## Дубовая бочка у входа: пузатое тело вращения и три железных обруча.
func _barrel(geo: Dictionary, pos: Vector3, radius: float, height: float) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := radius
	var h := height
	var profile := [
		Vector2(0.0, 0.0), Vector2(r * 0.78, 0.0), Vector2(r * 0.78, 0.0),
		Vector2(r * 0.93, h * 0.16), Vector2(r, h * 0.5),
		Vector2(r * 0.93, h * 0.84), Vector2(r * 0.78, h),
		Vector2(r * 0.78, h), Vector2(r * 0.66, h + 0.012), Vector2(0.0, h + 0.012),
	]
	_lathe(tool, profile, 20, Transform3D(Basis(), pos))
	geo["extra"].append({"mesh": tool.commit(), "mat": "wood"})
	for hoop in [[0.16, 0.93], [0.5, 1.0], [0.84, 0.93]]:
		_gr(geo, "metal", Transform3D.IDENTITY,
			pos + Vector3(0.0, h * float(hoop[0]), 0.0), r * float(hoop[1]) + 0.006, 0.016)


## Мешок с завязанным горлом; body — центр низа, radii — полуоси.
func _sack(geo: Dictionary, pos: Vector3, radii: Vector3, yaw: float, tilt := 0.0) -> void:
	var id := Transform3D.IDENTITY
	var rot := Vector3(tilt, yaw, 0.0)
	var center := pos + Vector3(0.0, radii.y, 0.0)
	_gs(geo, "sack", id, center, radii, rot)
	var top := center + Basis.from_euler(rot) * Vector3(0.0, radii.y * 0.92, 0.0)
	_gc(geo, "sack", id, top + Vector3(0.0, 0.035, 0.0), 0.075, 0.12, rot, "cone")
	_gc(geo, "wood", id, top + Vector3(0.0, 0.005, 0.0), 0.064, 0.04, rot, "tile")


func _shop_side_windows(geo: Dictionary, hw: float, hd: float) -> void:
	var right := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(hw - hd, 0.0, 0.0))
	var left := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(hd - hw, 0.0, 0.0))
	var back := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	_shop_window(geo, 0.0, 1.56, 0.95, 1.05, right)
	_shop_window(geo, 0.0, 1.56, 0.95, 1.05, left)
	_shop_window(geo, 0.0, 1.56, 1.10, 1.05, back)


## «Лавка города»: витрина с прилавком слева, дверь справа, навес над витриной,
## фонарь и бочки у входа.
func _shop_facade_sales(geo: Dictionary) -> void:
	var id := Transform3D.IDENTITY
	_shop_sign(geo)
	_shop_seller_window(geo)
	_shop_door(geo, 0.86)
	_shop_awning(geo, -1.44, 0.00)
	_shop_lantern(geo, 1.72, 2.06)
	_shop_counter(geo, -0.72, 1.30)
	# Ящик с бутылками и пара бутылок на прилавке.
	_crate(geo, Vector3(-1.12, 1.02, -1.86), Vector3(0.36, 0.22, 0.28), 0.12)
	for off in [Vector3(-0.09, 0.0, -0.05), Vector3(0.02, 0.0, 0.06), Vector3(0.10, 0.0, -0.04)]:
		_bottle(geo, Vector3(-1.12, 1.06, -1.86) + off, 0.30)
	_bottle(geo, Vector3(-0.74, 0.91, -1.90), 0.31)
	_bottle(geo, Vector3(-0.58, 0.91, -1.86), 0.29)
	# Бутылки на каменном подоконнике.
	for bx in [-1.15, -1.02, -0.89]:
		_bottle(geo, Vector3(bx, 0.98, -1.69), 0.27)
	# Небольшая стойка-ценник на прилавке.
	_gb(geo, "wood", id, Vector3(-0.30, 0.985, -1.92), Vector3(0.20, 0.15, 0.03), Vector3(-0.25, 0.15, 0.0))
	_gb(geo, "cream", id, Vector3(-0.298, 0.99, -1.935), Vector3(0.16, 0.11, 0.012), Vector3(-0.25, 0.15, 0.0))
	# Бочки у правого угла и ящик у левого.
	_barrel(geo, Vector3(1.72, 0.0, -2.04), 0.21, 0.54)
	_barrel(geo, Vector3(2.18, 0.0, -1.80), 0.185, 0.46)
	_crate(geo, Vector3(-2.08, 0.21, -1.96), Vector3(0.40, 0.42, 0.40), -0.22)


## «Магазин товаров»: дверь слева, витрина с навесом справа, фонарь, мешки и
## ящики с бочкой у входа.
func _shop_facade_supply(geo: Dictionary) -> void:
	var id := Transform3D.IDENTITY
	_shop_sign(geo)
	_shop_window(geo, 0.72, 1.54, 1.12, 1.12)
	_shop_door(geo, -0.86)
	_shop_awning(geo, 0.00, 1.44)
	_shop_lantern(geo, -1.72, 2.06)
	# Мешки у левого угла: два на земле, один лежит сверху.
	_sack(geo, Vector3(-1.84, 0.0, -1.94), Vector3(0.27, 0.18, 0.22), 0.15)
	_sack(geo, Vector3(-1.72, 0.30, -1.87), Vector3(0.20, 0.13, 0.17), 0.65, 0.10)
	_sack(geo, Vector3(-2.28, 0.0, -1.94), Vector3(0.23, 0.17, 0.21), -0.35, -0.10)
	# Бочка между дверью и витриной.
	_barrel(geo, Vector3(-0.15, 0.0, -1.98), 0.20, 0.52)
	# Пирамида ящиков справа под витриной, на верхнем — бутылки.
	_crate(geo, Vector3(1.55, 0.27, -2.00), Vector3(0.62, 0.54, 0.52), 0.10)
	_crate(geo, Vector3(1.52, 0.71, -1.98), Vector3(0.52, 0.34, 0.46), -0.18)
	_crate(geo, Vector3(2.22, 0.24, -1.86), Vector3(0.58, 0.48, 0.50), 0.35)
	_bottle(geo, Vector3(1.44, 0.84, -2.02), 0.30)
	_bottle(geo, Vector3(1.60, 0.84, -1.95), 0.30)
	# Пара бутылок на подоконнике.
	_bottle(geo, Vector3(0.44, 0.98, -1.69), 0.27)
	_bottle(geo, Vector3(0.58, 0.98, -1.69), 0.27)


# ---------------------------------------------------------------------------
# Дома, фонари, деревья, ярмарка и жители города
# ---------------------------------------------------------------------------

func _house_mat(color: Color, roughness: float = 0.9, emission: Color = Color(0, 0, 0),
		pattern: String = "", pattern_scale: float = 1.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic_specular = 0.14
	if emission != Color(0, 0, 0):
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = 0.8
	if not pattern.is_empty():
		HouseKitScript.apply_pattern(material, pattern, pattern_scale)
	return material


func _gbox(geo: Dictionary, mat: String, pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	_geo_put(geo, mat, Transform3D.IDENTITY, pos, size, rot, "box")


func _gcyl(geo: Dictionary, mat: String, pos: Vector3, radius: float, height: float,
		rot := Vector3.ZERO, prim := "cyl") -> void:
	_geo_put(geo, mat, Transform3D.IDENTITY, pos, Vector3(radius, height, radius), rot, prim)


## Городская застройка: 17 домов-прототипов Пскова (4 пакета, общий батч
## `CityHouses`) + псковские ориентиры (`CityPskov`: Поганкины палаты, Двор
## Постникова, церковь Василия на Горке, ПсковГУ, Дом Советов, памятник Ольге).
## На каждый объём — StaticBody3D-коллайдер (`HouseBody_HouseNN` / `PskovBody_*`),
## дым из труб домов с записью "stack" в коллайдере, вывески ориентиров.
func _build_houses() -> void:
	var geo: Dictionary = HouseKitScript.new_geo()
	var colliders: Array = []
	var stacks: Array = []
	for batch in HOUSE_BATCHES:
		colliders.append_array(batch.build(geo))
	HouseKitScript.finish(geo, self, "CityHouses")
	var lm_geo: Dictionary = HouseKitScript.new_geo()
	colliders.append_array(PskovLandmarksScript.build(lm_geo))
	HouseKitScript.finish(lm_geo, self, "CityPskov")
	for raw in colliders:
		var entry: Dictionary = raw
		var id := String(entry.get("name", "House"))
		var body := StaticBody3D.new()
		body.name = ("HouseBody_%s" % id) if id.begins_with("House") else ("PskovBody_%s" % id)
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := BoxShape3D.new()
		shape.size = entry.get("size", Vector3(4.0, 4.0, 4.0))
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = entry.get("pos", Vector3.ZERO)
		body.add_child(collider)
		add_child(body)
		var fpos: Vector3 = entry.get("pos", Vector3.ZERO)
		var fsize: Vector3 = entry.get("size", Vector3(4.0, 4.0, 4.0))
		_house_footprints.append({"x": fpos.x, "z": fpos.z, "w": fsize.x, "d": fsize.z})
		if entry.has("stack"):
			stacks.append(entry["stack"])
	_build_signs()
	if not stacks.is_empty():
		var smoke_holder := Node3D.new()
		smoke_holder.name = "CitySmoke"
		add_child(smoke_holder)
		for stack in stacks:
			var smoke := AmbientFx.smoke(12)
			smoke.position = stack
			smoke_holder.add_child(smoke)


## Коллизии оград в разрывах домов (CityDecor.FENCES): визуал рисует CityDecor,
## а невидимые коробки по створу — здесь, чтобы сквозь заборы и ворота нельзя
## было пройти. Высота 1.7 м — по полотну с воротами, толщина 0.24 м.
func _build_fence_colliders() -> void:
	if get_node_or_null("FenceColliders") != null:
		return
	var holder := Node3D.new()
	holder.name = "FenceColliders"
	add_child(holder)
	for raw in CityDecorScript.FENCES:
		var x0 := float(raw[0])
		var x1 := float(raw[1])
		var z := float(raw[2])
		var body := StaticBody3D.new()
		body.name = "Fence_%d_%d" % [int(round(x0 * 10.0)), int(round(z * 10.0))]
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := BoxShape3D.new()
		shape.size = Vector3(x1 - x0, 1.7, 0.24)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = Vector3((x0 + x1) * 0.5, 0.85, z)
		body.add_child(collider)
		holder.add_child(body)


## Фонари Октябрьского проспекта и липы улицы Ленина, парка и скверов:
## один батч по материалам (`CityGreenery`).
func _build_street_props() -> void:
	var geo := {"tools": {}, "mats": {}, "extra": []}
	var mats := {
		"lamp": _house_mat(Color(1.0, 0.86, 0.52), 0.3, Color(1.0, 0.70, 0.34)),
		"metal": _house_mat(Color(0.16, 0.17, 0.19), 0.5),
		"foliage": _house_mat(Color(0.24, 0.38, 0.19), 0.95, Color(0, 0, 0), "leaves", 1.6),
		"foliage_light": _house_mat(Color(0.34, 0.50, 0.25), 0.95, Color(0, 0, 0), "leaves", 1.8),
		"foliage_olive": _house_mat(Color(0.33, 0.42, 0.17), 0.95, Color(0, 0, 0), "leaves", 1.7),
		"trunk": _house_mat(Color(0.36, 0.26, 0.17), 0.95, Color(0, 0, 0), "wood", 2.0),
	}
	for key in mats:
		geo["mats"][key] = mats[key]

	# Фонари вдоль проспекта с обеих сторон (юг — кроме полос парковок).
	for raw in LAMP_X:
		var lx := float(raw)
		for lz: float in [62.8, 54.6]:
			if lz < 59.0 and _in_parking(lx):
				continue
			_gcyl(geo, "metal", Vector3(lx, 1.75, lz), 0.065, 3.5, Vector3.ZERO, "tile")
			_gbox(geo, "metal", Vector3(lx, 3.50, lz), Vector3(0.46, 0.06, 0.06))
			_gcyl(geo, "lamp", Vector3(lx, 3.30, lz), 0.16, 0.30, Vector3.ZERO, "lantern")
			_gcyl(geo, "metal", Vector3(lx, 3.52, lz), 0.22, 0.13, Vector3.ZERO, "cone")

	# Липы: пешеходная улица Ленина, парк, скверы и дворы — 3 формы кроны
	# (облако / яйцевидная / разреженная), 2 породы зелени, разброс поворота.
	var tree_index := 0
	for raw in TREES:
		var tx := float(raw[0])
		var tz := float(raw[1])
		var ts := float(raw[2])
		var h1 := HouseKitScript._hash2(tree_index, int(round(tx * 10.0)), 17)
		var h2 := HouseKitScript._hash2(tree_index, int(round(tz * 10.0)), 43)
		var variant := absi(int(floor(h1 * 3.0))) % 3
		_gcyl(geo, "trunk", Vector3(tx, 1.35 * ts, tz), 0.14 * ts, 2.7 * ts, Vector3.ZERO, "tile")
		_geo_put(geo, "trunk", Transform3D.IDENTITY, Vector3(tx, 0.35 * ts, tz),
			Vector3(0.30 * ts, 0.7 * ts, 0.30 * ts), Vector3.ZERO, "cone")
		_crown(geo, tx, tz, ts, variant, 1 if h2 > 0.62 else 0, h2 * TAU)
		tree_index += 1

	_finish_geo(geo, self, "CityGreenery")


## Крона дерева: 3 формы (облако / яйцевидная / разреженная) и 2 породы зелени.
func _crown(geo: Dictionary, tx: float, tz: float, ts: float, variant: int, species: int,
		rot: float) -> void:
	var c := cos(rot)
	var s := sin(rot)
	var dark := "foliage_olive" if species == 1 else "foliage"
	var light := "foliage" if species == 1 else "foliage_light"
	match variant:
		0:
			_crown_ball(geo, dark, tx, tz, ts, 0.0, 0.0, 3.35, 1.55, 1.45, 1.55, c, s)
			_crown_ball(geo, light, tx, tz, ts, 0.78, 0.25, 3.0, 1.05, 1.10, 1.05, c, s)
			_crown_ball(geo, dark, tx, tz, ts, -0.62, -0.36, 2.75, 1.0, 1.05, 1.0, c, s)
			_crown_ball(geo, light, tx, tz, ts, 0.15, -0.2, 4.5, 1.0, 0.95, 1.0, c, s)
		1:
			_crown_ball(geo, dark, tx, tz, ts, 0.0, 0.0, 3.25, 1.28, 1.45, 1.28, c, s)
			_crown_ball(geo, light, tx, tz, ts, 0.32, 0.22, 4.35, 1.05, 1.25, 1.05, c, s)
			_crown_ball(geo, dark, tx, tz, ts, -0.15, -0.1, 5.35, 0.72, 1.0, 0.72, c, s)
		_:
			_crown_ball(geo, dark, tx, tz, ts, -0.68, 0.30, 2.85, 0.88, 0.82, 0.88, c, s)
			_crown_ball(geo, light, tx, tz, ts, 0.66, -0.32, 2.95, 0.92, 0.86, 0.92, c, s)
			_crown_ball(geo, light, tx, tz, ts, -0.28, -0.38, 3.92, 0.86, 0.9, 0.86, c, s)
			_crown_ball(geo, dark, tx, tz, ts, 0.38, 0.34, 4.18, 0.82, 0.86, 0.82, c, s)
			_crown_ball(geo, dark, tx, tz, ts, 0.0, 0.0, 5.05, 0.58, 0.68, 0.58, c, s)


func _crown_ball(geo: Dictionary, mat: String, tx: float, tz: float, ts: float,
		ox: float, oz: float, y: float, rx: float, ry: float, rz: float, c: float, s: float) -> void:
	var dx := (ox * c - oz * s) * ts
	var dz := (ox * s + oz * c) * ts
	_geo_put(geo, mat, Transform3D.IDENTITY, Vector3(tx + dx, y * ts, tz + dz),
		Vector3(rx * ts, ry * ts, rz * ts), Vector3.ZERO, "ball")


## Плафоны фонарей — только эмиссивный материал (`lamp`), поэтому реальный свет
## даёт ночной пул OmniLight3D на ближайшие к игроку фонари (см. LampPool).
func _build_lamp_lights() -> void:
	if get_node_or_null("LampLights") != null:
		return
	var spots: Array[Vector3] = []
	for raw in LAMP_X:
		var lx := float(raw)
		for lz: float in [62.8, 54.6]:
			if lz < 59.0 and _in_parking(lx):
				continue
			spots.append(Vector3(lx, 3.18, lz))
	# Фонари на кронштейнах у витрин лавки и магазина (см. _shop_lantern).
	spots.append(Vector3(CITY_SALES_POINT.x + 1.72, 2.05, PAVILION_Z - 1.97))
	spots.append(Vector3(CITY_SUPPLY_POINT.x - 1.72, 2.05, PAVILION_Z - 1.97))
	# Фонарики парка и сквера из наполнения локаций (CityDecor.REVIVAL_LANTERNS).
	for p: Vector3 in CityDecorScript.REVIVAL_LANTERNS:
		spots.append(p)
	var pool := LampPoolScript.new()
	pool.name = "LampLights"
	pool.positions = spots
	pool.pool_size = 6
	pool.light_energy = 2.0
	pool.light_range = 12.0
	pool.max_distance = 40.0
	add_child(pool)


## Коллайдеры крупных объектов наполнения (CityDecor.REVIVAL_COLLIDERS):
## один StaticBody3D, формы-цилиндры у тумб/карусели/беседки/флагштока, коробки
## у качелей, сцены, палаток, песочницы, горки, поленниц, столбов перголы, столов.
func _build_decor_colliders() -> void:
	if get_node_or_null("DecorColliders") != null:
		return
	var body := StaticBody3D.new()
	body.name = "DecorColliders"
	body.collision_layer = 1
	body.collision_mask = 0
	for raw in CityDecorScript.REVIVAL_COLLIDERS:
		var kind := String(raw[0])
		var x := float(raw[1])
		var z := float(raw[2])
		var sx := float(raw[3])
		var sz := float(raw[4])
		var yaw := float(raw[5])
		var h := float(raw[6])
		var collider := CollisionShape3D.new()
		if kind == "c":
			var cyl := CylinderShape3D.new()
			cyl.radius = sx
			cyl.height = h
			collider.shape = cyl
		else:
			var box := BoxShape3D.new()
			box.size = Vector3(sx, h, sz)
			collider.shape = box
		collider.position = Vector3(x, h * 0.5, z)
		collider.rotation_degrees.y = yaw
		body.add_child(collider)
	add_child(body)


## Анимированные гирлянды флажков (WindFlags) в парке, на площади и в сквере.
func _build_wind_flags() -> void:
	if get_node_or_null("WindFlags") != null:
		return
	var holder := Node3D.new()
	holder.name = "WindFlags"
	add_child(holder)
	for i in CityDecorScript.REVIVAL_GARLANDS.size():
		var raw: Array = CityDecorScript.REVIVAL_GARLANDS[i]
		var flags := WindFlagsScript.new()
		flags.name = "Garland%d" % i
		holder.add_child(flags)
		flags.call("setup", raw[0], raw[1], float(raw[2]), int(raw[3]))


func _in_parking(x: float) -> bool:
	for center in PARKING_LOTS:
		if absf(x - center.x) < PARKING_HALF_W + 0.5:
			return true
	return false


## Декорации центра: мощение, газоны, разметка, ограды, болларды, лавки,
## клумбы, гирлянды и баннер (бавч `CityDecor`).
func _build_decor() -> void:
	if get_node_or_null("CityDecor") != null:
		return
	var geo := {"tools": {}, "mats": {}, "extra": []}
	CityDecorScript.build(geo)
	_finish_geo(geo, self, "CityDecor")


## Таблички-вывески ориентиров и баннер над проспектом (Label3D).
func _build_signs() -> void:
	if get_node_or_null("PskovSigns") != null:
		return
	var holder := Node3D.new()
	holder.name = "PskovSigns"
	add_child(holder)
	_sign(holder, "PogankinySign", "ПОГАНКИНЫ ПАЛАТЫ", Vector3(128.8, 6.55, 52.14), 0.0, 0.0058)
	_sign(holder, "PostnikovSign", "ДВОР ПОСТНИКОВА", Vector3(247.3, 6.05, 47.14), 0.0, 0.0054)
	_sign(holder, "PskovGUSign", "ПСКОВГУ", Vector3(217.0, 15.95, 35.14), 0.0, 0.0085)
	_sign(holder, "SovetovSign", "ДОМ СОВЕТОВ", Vector3(247.0, 11.45, 70.31), 180.0, 0.0066)
	_sign(holder, "BannerSign", "ОКТЯБРЬСКИЙ ПРОСПЕКТ", Vector3(195.93, 3.68, 59.0), -90.0, 0.0042)


func _sign(holder: Node3D, node_name: String, text: String, pos: Vector3, rot_y: float,
		pixel: float) -> void:
	var label := Label3D.new()
	label.name = node_name
	label.text = text
	label.font_size = 64
	label.pixel_size = pixel
	label.modulate = Color(1.0, 0.94, 0.80)
	label.outline_size = 10
	label.outline_modulate = Color(0.12, 0.09, 0.06)
	label.position = pos
	label.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	holder.add_child(label)


## Парковки у магазинов: асфальт, бордюр, разметка на 6 боксов, колёсные
## упоры, вывеска «ПАРКОВКА» и синий знак «P». Батч по материалам (CityParking).
func _build_parking() -> void:
	if get_node_or_null("CityParking") != null:
		return
	var geo := {"tools": {}, "mats": {}, "extra": []}
	var mats := {
		"asphalt": _house_mat(Color(0.25, 0.26, 0.27), 0.96),
		"line": _house_mat(Color(0.90, 0.88, 0.78), 0.9),
		"kerb": _house_mat(Color(0.62, 0.60, 0.56), 0.9, Color(0, 0, 0), "stone", 0.9),
		"post": _house_mat(Color(0.24, 0.18, 0.12), 0.9, Color(0, 0, 0), "wood", 2.0),
		"sign": _house_mat(Color(0.16, 0.34, 0.62), 0.7),
		"stop": _house_mat(Color(0.45, 0.44, 0.42), 0.9, Color(0, 0, 0), "stone", 1.2),
	}
	for key in mats:
		geo["mats"][key] = mats[key]
	var signs := Node3D.new()
	signs.name = "ParkingSigns"
	add_child(signs)
	for center in PARKING_LOTS:
		var cx := center.x
		var cz := center.z
		var half_w := PARKING_HALF_W
		var depth := PARKING_DEPTH
		# асфальт (верх на y = 0.03) и бордюр по периметру.
		_gbox(geo, "asphalt", Vector3(cx, 0.0, cz), Vector3(half_w * 2.0, 0.06, depth))
		for sz: float in [-1.0, 1.0]:
			_gbox(geo, "kerb", Vector3(cx, 0.09, cz + sz * (depth * 0.5 - 0.10)),
				Vector3(half_w * 2.0 + 0.3, 0.18, 0.22))
		for sx: float in [-1.0, 1.0]:
			_gbox(geo, "kerb", Vector3(cx + sx * (half_w - 0.05), 0.09, cz),
				Vector3(0.22, 0.18, depth))
		# разметка: 6 боксов у южного края (z 45.65..50.45), проезд к дороге.
		var bays := PARKING_BAYS
		var bay_w := (half_w * 2.0 - 2.0) / float(bays)
		var row_z := cz - 2.45
		for i in bays + 1:
			var lx := cx - half_w + 1.0 + bay_w * float(i)
			_gbox(geo, "line", Vector3(lx, 0.036, row_z), Vector3(0.12, 0.012, 4.8))
		_gbox(geo, "line", Vector3(cx, 0.036, row_z + 2.44), Vector3(half_w * 2.0 - 2.0, 0.012, 0.12))
		# колёсные упоры у дальнего края боксов.
		for i in bays:
			var bx := cx - half_w + 1.0 + bay_w * (float(i) + 0.5)
			_gbox(geo, "stop", Vector3(bx, 0.085, row_z - 2.05), Vector3(1.4, 0.12, 0.20))
		# знак «ПАРКОВКА» у въезда с дороги (стойки + синий щит).
		var sx_sign := cx + half_w - 2.0
		var sz_sign := cz + depth * 0.5 - 0.7
		for side: float in [-1.0, 1.0]:
			_gbox(geo, "post", Vector3(sx_sign + side * 0.95, 1.15, sz_sign), Vector3(0.10, 2.3, 0.10))
		_gbox(geo, "sign", Vector3(sx_sign, 2.05, sz_sign), Vector3(2.3, 0.64, 0.08))
		var label := Label3D.new()
		label.name = "ParkingSign_%d" % int(cx)
		label.text = "ПАРКОВКА"
		label.font_size = 64
		label.pixel_size = 0.0030
		label.modulate = Color(1.0, 0.96, 0.86)
		label.outline_size = 8
		label.outline_modulate = Color(0.08, 0.10, 0.16)
		label.double_sided = true
		label.position = Vector3(sx_sign, 2.05, sz_sign + 0.06)
		signs.add_child(label)
		# Синий знак «P» на столбе у левого края въезда.
		var px_sign := cx - half_w + 1.4
		var pz_sign := cz + depth * 0.5 - 0.6
		_gbox(geo, "post", Vector3(px_sign, 1.25, pz_sign), Vector3(0.10, 2.5, 0.10))
		_gbox(geo, "sign", Vector3(px_sign, 2.35, pz_sign), Vector3(0.74, 0.74, 0.07))
		var p_label := Label3D.new()
		p_label.name = "ParkingP_%d" % int(cx)
		p_label.text = "P"
		p_label.font_size = 96
		p_label.pixel_size = 0.0042
		p_label.modulate = Color(1.0, 0.97, 0.88)
		p_label.outline_size = 12
		p_label.outline_modulate = Color(0.10, 0.12, 0.20)
		p_label.double_sided = true
		p_label.position = Vector3(px_sign, 2.35, pz_sign + 0.05)
		signs.add_child(p_label)
	_finish_geo(geo, self, "CityParking")


## Ярмарка на Октябрьской площади (Акт IV): интерактивная точка в Детском парке.
func _build_fair() -> void:
	if get_node_or_null("Fair") != null:
		return
	var fair: Node3D = FairInteractableScript.new()
	fair.name = "Fair"
	add_child(fair)
	fair.position = FAIR_POINT


## Жители города: короткие реплики, без сюжетных флагов и наград.
func _build_residents() -> void:
	if get_node_or_null("Residents") != null:
		return
	var holder := Node3D.new()
	holder.name = "Residents"
	add_child(holder)
	var coats := [Color(0.40, 0.30, 0.20), Color(0.38, 0.22, 0.32),
		Color(0.26, 0.32, 0.42), Color(0.26, 0.36, 0.24)]
	var hats := [Color(0.22, 0.18, 0.14), Color(0.34, 0.18, 0.22),
		Color(0.18, 0.20, 0.26), Color(0.20, 0.24, 0.16)]
	for index in RESIDENTS.size():
		var raw: Array = RESIDENTS[index]
		var npc := AmbientNpcScript.new()
		npc.name = String(raw[0])
		npc.speaker = String(raw[1])
		npc.prompt = "[E] Поговорить: %s" % String(raw[1])
		var lines: Array[String] = []
		for line in (raw[4] as Array):
			lines.append(String(line))
		npc.lines = lines
		npc.collider_radius = 0.45
		npc.collider_height = 1.82
		npc.position = raw[2] as Vector3
		npc.rotation_degrees.y = float(raw[3])
		npc.set_body(Phase2PropsScript.build_citizen(coats[index % coats.size()],
			hats[index % hats.size()]))
		CityVolumeScript.add_person_shadow(npc, 0.56)
		holder.add_child(npc)


## Ходячие горожане: 6 маршрутов (тротуары, улица Ленина, дорожки парка,
## променад у домов). Реплики — как у статичных жителей; Walker02 и Walker05
## дополнительно дают поручения помощи (core/city_help.gd).
func _build_walkers() -> void:
	if get_node_or_null("Walkers") != null:
		return
	var holder := Node3D.new()
	holder.name = "Walkers"
	add_child(holder)
	var coats := [
		Color(0.36, 0.26, 0.36), Color(0.24, 0.32, 0.46), Color(0.52, 0.32, 0.24),
		Color(0.30, 0.30, 0.26), Color(0.42, 0.30, 0.18), Color(0.26, 0.38, 0.28)]
	var hats := [
		Color(0.30, 0.16, 0.22), Color(0.16, 0.18, 0.26), Color(0.42, 0.26, 0.14),
		Color(0.16, 0.16, 0.18), Color(0.22, 0.16, 0.10), Color(0.18, 0.24, 0.16)]
	for index in WALKERS.size():
		var raw: Array = WALKERS[index]
		var walker: AmbientNpc = CityWalkerScript.new()
		walker.name = String(raw[0])
		walker.speaker = String(raw[1])
		walker.prompt = "[E] Поговорить: %s" % String(raw[1])
		var lines: Array[String] = []
		for line in (raw[4] as Array):
			lines.append(String(line))
		walker.lines = lines
		walker.collider_radius = 0.40
		walker.collider_height = 1.82
		var pts: Array[Vector3] = []
		for p in (raw[3] as Array):
			pts.append(p as Vector3)
		walker.set("waypoints", pts)
		walker.set("speed", float(raw[2]))
		walker.set("pause_seconds", 2.0)
		# Ходячие — с отдельными ногами-осями (LegL/LegR): CityWalker качает их
		# при ходьбе (build_citizen лепит ноги в общий меш и не умеет шагать).
		walker.set_body(Phase2PropsScript.build_citizen_walker(coats[index % coats.size()],
			hats[index % hats.size()]))
		CityVolumeScript.add_person_shadow(walker, 0.56)
		holder.add_child(walker)


## Сюжетные горожане с ролями: водитель Пётр (экспорт +10%), повариха Аксинья
## (скупает сыр), трое судей ярмарки у прилавка на Октябрьской площади.
func _build_role_npcs() -> void:
	if get_node_or_null("RoleNpcs") != null:
		return
	var holder := Node3D.new()
	holder.name = "RoleNpcs"
	add_child(holder)
	var roles := [
		["DriverNpc", "Водитель Пётр", "driver", Vector3(150.8, 0.0, 64.1), 180.0,
			Color(0.24, 0.30, 0.42), Color(0.16, 0.16, 0.20)],
		["CookNpc", "Повариха Аксинья", "cook", Vector3(204.2, 0.0, 44.9), -85.0,
			Color(0.56, 0.34, 0.26), Color(0.92, 0.88, 0.78)],
		["Judge1", "Судья-старшина", "judge", Vector3(192.4, 0.0, 42.9), 0.0,
			Color(0.28, 0.24, 0.20), Color(0.14, 0.12, 0.10)],
		["Judge2", "Судья-купец", "judge", Vector3(195.6, 0.0, 42.5), 0.0,
			Color(0.34, 0.28, 0.40), Color(0.20, 0.16, 0.22)],
		["Judge3", "Судья-трактирщик", "judge", Vector3(198.8, 0.0, 42.9), 0.0,
			Color(0.30, 0.36, 0.28), Color(0.18, 0.20, 0.14)],
	]
	for raw in roles:
		var npc: AmbientNpc = RoleNpcScript.new()
		npc.name = String(raw[0])
		npc.speaker = String(raw[1])
		npc.prompt = "[E] Поговорить: %s" % String(raw[1])
		npc.set("role", String(raw[2]))
		var no_lines: Array[String] = []
		npc.lines = no_lines
		npc.collider_radius = 0.45
		npc.collider_height = 1.82
		npc.position = raw[3] as Vector3
		npc.rotation_degrees.y = float(raw[4])
		npc.set_body(Phase2PropsScript.build_citizen(raw[5] as Color, raw[6] as Color))
		CityVolumeScript.add_person_shadow(npc, 0.56)
		holder.add_child(npc)


## Объём города на low: blob-тени под деревьями, фонарями, лавками и крупным
## декором + запечённые AO-подтёки у цоколей домов и павильонов (city_volume.gd).
func _build_volume() -> void:
	var blobs: Array = []
	for raw in TREES:
		var ts := float(raw[2])
		blobs.append(CityVolumeScript.blob_xf(float(raw[0]) + 0.35 * ts,
			float(raw[1]) + 0.2 * ts, 3.6 * ts, 3.2 * ts))
	for raw in LAMP_X:
		var lx := float(raw)
		for lz: float in [62.8, 54.6]:
			if lz < 59.0 and _in_parking(lx):
				continue
			blobs.append(CityVolumeScript.blob_xf(lx, lz, 0.95, 0.95))
	for raw in CityDecorScript.BENCHES:
		blobs.append(CityVolumeScript.blob_xf(float(raw[0]), float(raw[1]) + 0.05, 2.5, 1.15,
			deg_to_rad(float(raw[2]))))
	for raw in CityDecorScript.REVIVAL_COLLIDERS:
		var kind := String(raw[0])
		var x := float(raw[1])
		var z := float(raw[2])
		var sx := float(raw[3])
		var sz := float(raw[4])
		if kind == "c":
			blobs.append(CityVolumeScript.blob_xf(x, z, sx * 2.5, sx * 2.5))
		else:
			blobs.append(CityVolumeScript.blob_xf(x, z, sx * 1.35 + 0.3, sz * 1.35 + 0.3,
				deg_to_rad(float(raw[5]))))
	for sx in [CITY_SALES_POINT.x, CITY_SUPPLY_POINT.x]:
		blobs.append(CityVolumeScript.blob_xf(float(sx), PAVILION_Z, 4.9, 4.1))
	blobs.append(CityVolumeScript.blob_xf(FAIR_POINT.x - 3.0, FAIR_POINT.z - 1.2, 4.2, 2.8))
	blobs.append(CityVolumeScript.blob_xf(FAIR_POINT.x + 3.0, FAIR_POINT.z - 1.2, 4.2, 2.8))
	CityVolumeScript.build_shadows(self, blobs)

	var footprints: Array = _house_footprints.duplicate()
	for sx in [CITY_SALES_POINT.x, CITY_SUPPLY_POINT.x]:
		footprints.append({"x": float(sx), "z": PAVILION_Z, "w": STALL_SIZE.x,
			"d": STALL_SIZE.z, "ao": 0.8})
	CityVolumeScript.build_ao(self, footprints)


# ---------------------------------------------------------------------------
# Земля и дорога
# ---------------------------------------------------------------------------

func _build_ground() -> void:
	var center := Vector3((START_X + END_X) * 0.5, 0.0,
		(GROUND_MIN_Z + GROUND_MAX_Z) * 0.5)
	var size := Vector3(END_X - START_X, 0.2, GROUND_MAX_Z - GROUND_MIN_Z)
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(Color(0.24, 0.32, 0.19))
	var instance := MeshInstance3D.new()
	instance.name = "CityGround"
	instance.mesh = mesh
	instance.position = center + Vector3(0.0, -size.y * 0.5, 0.0)
	add_child(instance)

	var body := StaticBody3D.new()
	body.name = "CityGroundBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.name = "CityGroundShape"
	collider.shape = shape
	collider.position = center + Vector3(0.0, -size.y * 0.5, 0.0)
	body.add_child(collider)
	add_child(body)


func _build_road() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(END_X - ROAD_START_X, 0.04, ROAD_WIDTH)
	mesh.material = _mat(Color(0.36, 0.32, 0.26))
	var instance := MeshInstance3D.new()
	instance.name = "CityRoad"
	instance.mesh = mesh
	# Верх полотна на 0.008 — как у дороги долины.
	instance.position = Vector3((ROAD_START_X + END_X) * 0.5, -0.012, ROAD_Z)
	add_child(instance)


func _mat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	return material
