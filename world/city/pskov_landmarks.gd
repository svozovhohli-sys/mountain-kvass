extends RefCounted
## Псковские ориентиры компактного центра города (Empire of Kvass):
## Поганкины палаты (Некрасова, 5), Двор Постникова (Олега Кошевого, 2),
## церковь Василия на Горке (Октябрьский пр., 5, 1337), ПсковГУ (Ленина, 2),
## Дом Советов (Некрасова, 23) и памятник княгине Ольге (Детский парк).
## Геометрия — в общий батч по материалам (узел CityPskov), как дома города.
## build(geo) возвращает список коллайдеров {name, pos, size}.

const Kit := preload("res://world/city/house_kit.gd")
const P := preload("res://world/city/houses/house_parts.gd")


## Дополнительные материалы сверх палитры домов (купол, оранжевая черепица, бронза).
static func _extra(geo: Dictionary, key: String, color: Color, roughness: float = 0.7,
		metallic: float = 0.0) -> void:
	var mats: Dictionary = geo["mats"]
	if mats.has(key):
		return
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	m.metallic_specular = 0.45 if metallic > 0.0 else 0.14
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if key == "tile_orange":
		Kit.apply_pattern(m, "roof", 1.35)
	elif key == "dome":
		m.metallic = 0.35
		m.roughness = 0.55
		m.metallic_specular = 0.45
	mats[key] = m


static func build(geo: Dictionary) -> Array:
	Kit.ensure_materials(geo)
	_extra(geo, "dome", Color(0.56, 0.58, 0.61), 0.38, 0.5)
	_extra(geo, "tile_orange", Color(0.76, 0.40, 0.20), 0.85)
	_extra(geo, "bronze", Color(0.27, 0.20, 0.12), 0.42, 0.55)
	_extra(geo, "gold", Color(0.85, 0.68, 0.30), 0.3, 0.8)
	var out: Array = []
	out.append(_pogankiny(geo))
	out.append(_postnikov(geo))
	out.append(_vasily_church(geo))
	out.append(_pskovgu(geo))
	out.append(_sovetov(geo))
	out.append(_olga(geo))
	return out


## A. Поганкины палаты: три белёных объёма XVII в., серо-зелёные крыши,
## маленькие окна в наличниках, крыльцо-рундук с щипцом на северном фасаде.
static func _pogankiny(geo: Dictionary) -> Dictionary:
	# Западный объём (главный).
	P.base(geo, 126.5, 47.5, 10.0, 9.0, "plaster_white", 7.2)
	P.band(geo, "cream", 126.5, 47.5, 10.0, 9.0, 3.65, 0.18)
	P.band(geo, "cream", 126.5, 47.5, 10.0, 9.0, 7.05, 0.22)
	P.gable_x_roof(geo, "roof_green", "plaster_white", 126.5, 47.5, 10.0, 9.0, 7.2, 2.2, 0.4)
	# Северо-восточный объём (ниже, отступает от красной линии).
	P.base(geo, 133.75, 45.75, 5.5, 7.5, "plaster_white", 5.6)
	P.band(geo, "cream", 133.75, 45.75, 5.5, 7.5, 2.9, 0.16)
	P.band(geo, "cream", 133.75, 45.75, 5.5, 7.5, 5.45, 0.2)
	P.gable_x_roof(geo, "roof_green", "plaster_white", 133.75, 45.75, 5.5, 7.5, 5.6, 1.8, 0.4)
	# Окна: северный фасад главного объёма.
	P.windows_at(geo, [123.0, 129.2], 2.0, 52.0, 1.0, 0.8, 1.0, "cream")
	P.rows(geo, [122.9, 124.7, 128.5, 130.2], [5.1], 52.0, 1.0, 0.75, 0.95, "cream")
	# Северный фасад восточного объёма (в глубине двора).
	P.rows(geo, [132.6, 134.3, 135.7], [1.9, 4.0], 49.5, 1.0, 0.7, 0.85, "cream")
	# Западная и восточная стены.
	P.rows_side(geo, 121.5, [45.0, 47.5, 50.0], [2.0, 5.1], -1.0, 0.75, 0.95, "cream")
	P.rows_side(geo, 136.5, [44.0, 46.5], [1.9, 4.0], 1.0, 0.7, 0.85, "cream")
	# Крыльцо-рундук: каменный низ с аркой, щипец с зелёной кровлей.
	Kit.box(geo, "stone_dark", Vector3(125.4, 0.15, 52.7), Vector3(3.7, 0.3, 1.5))
	Kit.box(geo, "plaster_white", Vector3(125.4, 1.25, 52.65), Vector3(3.4, 1.9, 1.3))
	Kit.put(geo, "wood_dark", Vector3(125.4, 1.05, 53.32), Vector3(1.2, 1.9, 0.08), Vector3.ZERO, "box")
	# Арочное завершение двери: веер полотна + клинчатый архивольт (был шар-«ядро»).
	Kit.arch_fan(geo, "wood_dark", 125.4, 2.0, 53.38, 1.0, 0.6, 0.45, 7)
	Kit.arch_voussoirs(geo, "white_trim", 125.4, 2.0, 53.33, 1.0, 0.62, 0.45, 0.15, 0.15, 5, true)
	Kit.prism(geo, "roof_green", Vector3(125.4, 2.9, 52.75), Vector3(3.9, 1.4, 2.2))
	# Белый щипец с окошком — на передней грани кровли (раньше был утоплен внутрь ската).
	Kit.prism(geo, "plaster_white", Vector3(125.4, 2.80, 53.86), Vector3(3.3, 1.2, 0.08))
	# Окошко в щипце: белая рамка + тёмное стекло (был коричневый шар-«дыра»).
	Kit.box(geo, "white_trim", Vector3(125.4, 2.98, 53.91), Vector3(0.46, 0.54, 0.06))
	Kit.box(geo, "glass", Vector3(125.4, 2.98, 53.95), Vector3(0.28, 0.36, 0.03))
	Kit.box(geo, "stone", Vector3(125.4, 0.07, 53.5), Vector3(2.4, 0.14, 0.5))
	return {"name": "Pogankiny", "pos": Vector3(129.0, 5.3, 47.6), "size": Vector3(15.4, 10.6, 11.6)}


## B. Двор Постникова: два белых объёма с оранжевой черепицей, белыми
## трубами, аркой-воротами и щипцом над ней.
static func _postnikov(geo: Dictionary) -> Dictionary:
	# Западный объём.
	P.base(geo, 247.0, 44.0, 8.0, 6.0, "plaster_white", 6.8)
	P.band(geo, "cream", 247.0, 44.0, 8.0, 6.0, 3.55, 0.16)
	P.band(geo, "cream", 247.0, 44.0, 8.0, 6.0, 6.55, 0.2)
	P.gable_x_roof(geo, "tile_orange", "plaster_white", 247.0, 44.0, 8.0, 6.0, 6.8, 2.4, 0.45)
	# Восточный объём (выше и с более крутой кровлей).
	P.base(geo, 254.7, 43.7, 4.6, 6.6, "plaster_white", 7.4)
	P.band(geo, "cream", 254.7, 43.7, 4.6, 6.6, 3.8, 0.16)
	P.band(geo, "cream", 254.7, 43.7, 4.6, 6.6, 7.1, 0.2)
	P.gable_x_roof(geo, "tile_orange", "plaster_white", 254.7, 43.7, 4.6, 6.6, 7.4, 2.8, 0.45)
	# Стена-ворота с аркой между объёмами (по красной линии).
	Kit.box(geo, "plaster_white", Vector3(251.8, 2.1, 46.9), Vector3(2.8, 4.2, 0.9))
	Kit.box(geo, "tile_orange", Vector3(251.8, 4.28, 46.9), Vector3(3.0, 0.16, 1.1))
	Kit.prism(geo, "tile_orange", Vector3(251.8, 4.80, 46.9), Vector3(3.1, 0.9, 1.3))
	# Арочный проём ворот: дубовое полотно-веер и белый клинчатый архивольт.
	Kit.box(geo, "wood_dark", Vector3(251.8, 1.20, 47.37), Vector3(1.7, 2.2, 0.10))
	Kit.arch_fan(geo, "wood_dark", 251.8, 2.30, 47.42, 1.0, 0.85, 0.52, 8)
	Kit.arch_voussoirs(geo, "white_trim", 251.8, 2.30, 47.38, 1.0, 0.87, 0.52, 0.20, 0.16, 7, true)
	# Окна северных фасадов.
	P.rows(geo, [244.4, 246.6, 248.8], [1.85, 4.85], 47.0, 1.0, 0.75, 1.0, "cream")
	P.rows(geo, [254.0, 256.0], [2.0, 5.2], 47.0, 1.0, 0.7, 0.9, "cream")
	# Боковые стены.
	P.rows_side(geo, 243.0, [42.5, 44.0, 45.5], [1.85, 4.85], -1.0, 0.75, 0.95, "cream")
	P.rows_side(geo, 257.0, [42.5, 44.5], [2.0, 5.2], 1.0, 0.7, 0.9, "cream")
	# Белые трубы на кровлях.
	for raw in [[245.6, 8.4, 44.0], [248.8, 8.9, 45.2], [255.0, 9.8, 44.0]]:
		Kit.box(geo, "plaster_white", Vector3(float(raw[0]), float(raw[1]), float(raw[2])),
			Vector3(0.7, 2.2, 0.7))
		Kit.box(geo, "stone_dark", Vector3(float(raw[0]), float(raw[1]) + 1.16, float(raw[2])),
			Vector3(0.85, 0.12, 0.85))
	return {"name": "Postnikov", "pos": Vector3(250.0, 5.6, 43.85), "size": Vector3(14.4, 11.2, 8.1)}


## C. Церковь Василия на Горке (1337): белый четверик, три апсиды, серый
## купол на барабане, кокошники, придел с главкой, крыльцо и крест.
static func _vasily_church(geo: Dictionary) -> Dictionary:
	# Четверик.
	P.base(geo, 176.5, 46.3, 6.2, 5.4, "plaster_white", 6.2)
	# Три апсиды с востока.
	for az: float in [44.75, 46.3, 47.85]:
		Kit.cyl(geo, "plaster_white", Vector3(179.5, 2.5, az), 1.25, 5.0)
		Kit.cone(geo, "roof_slate", Vector3(179.5, 5.4, az), 1.38, 0.8)
	# Кокошники на северном фасаде.
	Kit.prism(geo, "plaster_white", Vector3(176.5, 6.85, 49.0), Vector3(2.0, 1.3, 0.35))
	for sx: float in [-1.5, 1.5]:
		Kit.prism(geo, "plaster_white", Vector3(176.5 + sx, 6.55, 49.0), Vector3(1.4, 0.9, 0.3))
	# Кровля, барабан, купол.
	Kit.hip_roof(geo, "roof_slate", 176.5, 46.3, 6.2, 5.4, 6.2, 1.6, 0.4)
	Kit.cyl(geo, "plaster_white", Vector3(176.5, 8.6, 46.3), 1.45, 2.8)
	Kit.cyl(geo, "white_trim", Vector3(176.5, 9.95, 46.3), 1.62, 0.2)
	Kit.box(geo, "glass", Vector3(176.5, 8.7, 47.76), Vector3(0.28, 1.1, 0.08))
	Kit.box(geo, "glass", Vector3(177.96, 8.7, 46.3), Vector3(0.08, 1.1, 0.28))
	Kit.box(geo, "glass", Vector3(176.5, 8.7, 44.84), Vector3(0.28, 1.1, 0.08))
	Kit.box(geo, "glass", Vector3(175.04, 8.7, 46.3), Vector3(0.08, 1.1, 0.28))
	Kit.ball(geo, "dome", Vector3(176.5, 10.85, 46.3), Vector3(1.5, 1.75, 1.5))
	Kit.cone(geo, "dome", Vector3(176.5, 12.55, 46.3), 0.55, 1.2)
	Kit.box(geo, "gold", Vector3(176.5, 13.55, 46.3), Vector3(0.06, 0.95, 0.06))
	Kit.box(geo, "gold", Vector3(176.5, 13.65, 46.3), Vector3(0.42, 0.06, 0.06))
	# Придел с главкой (северо-запад).
	P.base(geo, 172.35, 44.5, 2.3, 2.8, "plaster_white", 3.6)
	Kit.prism(geo, "roof_slate", Vector3(172.35, 4.1, 44.5), Vector3(2.9, 1.0, 3.3))
	Kit.cyl(geo, "plaster_white", Vector3(172.35, 4.75, 44.5), 0.62, 0.8)
	Kit.ball(geo, "dome", Vector3(172.35, 5.55, 44.5), Vector3(0.68, 0.8, 0.68))
	Kit.cone(geo, "dome", Vector3(172.35, 6.35, 44.5), 0.25, 0.5)
	Kit.box(geo, "gold", Vector3(172.35, 6.85, 44.5), Vector3(0.04, 0.45, 0.04))
	Kit.box(geo, "gold", Vector3(172.35, 6.9, 44.5), Vector3(0.22, 0.04, 0.04))
	Kit.window_front(geo, 172.35, 2.2, 45.9, 1.0, 0.55, 1.1, "cream")
	# Окна и арочная дверь четверика: полотно-веер и белый архивольт.
	P.rows(geo, [174.6, 178.4], [4.1], 49.0, 1.0, 0.5, 1.4, "cream")
	Kit.box(geo, "wood_dark", Vector3(176.5, 1.10, 49.04), Vector3(1.0, 2.0, 0.10))
	Kit.arch_fan(geo, "wood_dark", 176.5, 2.10, 49.09, 1.0, 0.5, 0.34, 6)
	Kit.arch_voussoirs(geo, "white_trim", 176.5, 2.10, 49.03, 1.0, 0.52, 0.34, 0.15, 0.15, 5, true)
	# Крыльцо на северном фасаде: столбы подведены под скаты навеса.
	Kit.box(geo, "stone", Vector3(176.5, 0.2, 49.6), Vector3(2.8, 0.4, 1.5))
	for px: float in [175.1, 177.9]:
		Kit.box(geo, "stone_dark", Vector3(px, 0.51, 50.2), Vector3(0.28, 0.22, 0.28))
		Kit.box(geo, "wood", Vector3(px, 1.70, 50.2), Vector3(0.17, 2.40, 0.17))
	Kit.prism(geo, "roof_slate", Vector3(176.5, 3.25, 49.55), Vector3(3.1, 0.9, 1.8))
	return {"name": "VasilyChurch", "pos": Vector3(175.95, 6.8, 46.75), "size": Vector3(9.9, 13.6, 7.7)}


## D. ПсковГУ, главный корпус (ул. Ленина, 2): белый классицизм, 4 этажа,
## центральный ризалит с шестиколонным портиком, фронтон, флаг, газон и липы.
static func _pskovgu(geo: Dictionary) -> Dictionary:
	var x := 217.0
	var z := 29.1
	var w := 30.0
	var d := 9.4
	var h := 14.6
	P.base(geo, x, z, w, d, "plaster_white", h)
	P.band(geo, "white_trim", x, z, w, d, 3.7, 0.2)
	P.band(geo, "white_trim", x, z, w, d, 7.0, 0.16)
	P.band(geo, "white_trim", x, z, w, d, 10.3, 0.16)
	P.band(geo, "white_trim", x, z, w, d, 14.3, 0.34)
	# Центральный ризалит.
	Kit.box(geo, "plaster_white", Vector3(x, h * 0.5, 34.2), Vector3(15.0, h, 0.9))
	Kit.box(geo, "white_trim", Vector3(x, 3.7, 34.2), Vector3(15.2, 0.2, 1.0))
	Kit.box(geo, "white_trim", Vector3(x, 7.0, 34.2), Vector3(15.2, 0.16, 1.0))
	Kit.box(geo, "white_trim", Vector3(x, 10.3, 34.2), Vector3(15.2, 0.16, 1.0))
	Kit.box(geo, "white_trim", Vector3(x, 14.3, 34.2), Vector3(15.3, 0.34, 1.05))
	# Портик: настил, шесть колонн с базами и капителями, антаблемент, фронтон.
	Kit.box(geo, "stone", Vector3(x, 0.25, 35.2), Vector3(15.6, 0.5, 3.0))
	for i in 6:
		var cx := 210.6 + 2.56 * float(i)
		Kit.cyl(geo, "white_trim", Vector3(cx, 6.9, 35.4), 0.34, 12.8)
		Kit.box(geo, "white_trim", Vector3(cx, 0.62, 35.4), Vector3(0.92, 0.24, 0.92))
		Kit.box(geo, "white_trim", Vector3(cx, 13.15, 35.4), Vector3(0.86, 0.3, 0.86))
	Kit.box(geo, "white_trim", Vector3(x, 13.62, 34.9), Vector3(15.8, 0.65, 2.4))
	Kit.prism(geo, "plaster_white", Vector3(x, 15.45, 34.3), Vector3(15.8, 3.0, 1.6))
	# Круглое окно-окулюс в фронтоне: белая розетка и тёмное стекло.
	Kit.put(geo, "white_trim", Vector3(x, 15.0, 35.12), Vector3(0.52, 0.52, 0.07), Vector3.ZERO, "ball")
	Kit.put(geo, "glass", Vector3(x, 15.0, 35.17), Vector3(0.32, 0.32, 0.05), Vector3.ZERO, "ball")
	# Флагшток с флагом на фронтоне.
	Kit.cyl(geo, "metal", Vector3(x, 18.2, 34.2), 0.05, 3.2)
	Kit.box(geo, "awning_red", Vector3(x + 0.8, 19.3, 34.2), Vector3(1.5, 0.85, 0.05))
	# Кровля.
	P.gable_x_roof(geo, "roof_slate", "plaster_white", x, z, w, d, h, 2.2, 0.5)
	# Окна крыльев (северный фасад, z = 33.8, нормаль +Z — рамы выступают наружу).
	var xs_wing := [203.7, 205.7, 207.7, 226.3, 228.3, 230.3]
	for floor in [[2.25, 1.9], [5.55, 1.85], [8.9, 1.8], [12.15, 1.45]]:
		P.windows_at(geo, xs_wing, float(floor[0]), 33.8, 1.0, 1.15, float(floor[1]), "white_trim")
	# Окна ризалита (плоскость z = 34.65, нормаль +Z).
	var xs_ris := [211.9, 214.45, 217.0, 219.55, 222.1]
	for floor in [[5.55, 1.85], [8.9, 1.8], [12.15, 1.45]]:
		P.windows_at(geo, xs_ris, float(floor[0]), 34.65, 1.0, 1.05, float(floor[1]), "white_trim")
	P.windows_at(geo, [212.0, 222.0], 2.25, 34.65, 1.0, 1.15, 2.1, "white_trim")
	# Парадный вход: высокая арочная дверь с клинчатым архивольтом и замком.
	Kit.box(geo, "wood_dark", Vector3(x, 1.95, 34.69), Vector3(2.4, 2.9, 0.10))
	Kit.arch_fan(geo, "wood_dark", x, 3.4, 34.74, 1.0, 1.2, 0.70, 8)
	Kit.arch_voussoirs(geo, "white_trim", x, 3.4, 34.65, 1.0, 1.2, 0.70, 0.26, 0.18, 9, true)
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, "wood_dark", Vector3(x + side * 0.58, 1.75, 34.75), Vector3(0.90, 1.60, 0.03))
		Kit.ball(geo, "brass", Vector3(x + side * 0.16, 1.75, 34.77), Vector3(0.06, 0.06, 0.06))
	# Боковые и дворовый (южный, z = 24.4, нормаль -Z) фасады.
	for side: float in [-1.0, 1.0]:
		var xw := 202.0 if side < 0.0 else 232.0
		for y: float in [2.25, 5.55, 8.9, 12.15]:
			P.side_windows(geo, xw, [27.0, 29.1, 31.2], y, side, 1.05, 1.55, "white_trim")
	P.rows(geo, [205.5, 209.5, 213.5, 217.5, 221.5, 225.5, 229.0], [5.55, 8.9], 24.4, -1.0,
		1.0, 1.5, "white_trim")
	return {"name": "PskovGU", "pos": Vector3(217.0, 9.8, 30.15), "size": Vector3(30.4, 19.6, 13.5)}


## E. Дом Советов (ул. Некрасова, 23): длинное 3-этажное жёлтое здание
## классицизма с белыми колоннами, фронтоном и серой крышей.
static func _sovetov(geo: Dictionary) -> Dictionary:
	var x := 247.0
	var z := 75.0
	var w := 30.0
	var d := 6.4
	var h := 11.4
	P.base(geo, x, z, w, d, "plaster_ochre", h)
	P.band(geo, "white_trim", x, z, w, d, 3.9, 0.22)
	P.band(geo, "white_trim", x, z, w, d, 7.35, 0.16)
	P.band(geo, "white_trim", x, z, w, d, 11.2, 0.32)
	# Портик: стилобат-платформа, четыре колонны с базами и капителями, антаблемент, фронтон.
	Kit.box(geo, "plaster_ochre", Vector3(x, h * 0.5, 71.55), Vector3(9.0, h, 0.7))
	Kit.box(geo, "white_trim", Vector3(x, 3.9, 71.55), Vector3(9.2, 0.22, 0.8))
	Kit.box(geo, "white_trim", Vector3(x, 7.35, 71.55), Vector3(9.2, 0.16, 0.8))
	Kit.box(geo, "white_trim", Vector3(x, 11.2, 71.55), Vector3(9.3, 0.32, 0.85))
	Kit.box(geo, "stone", Vector3(x, 0.20, 71.0), Vector3(7.9, 0.40, 1.6))
	Kit.box(geo, "stone_dark", Vector3(x, 0.10, 69.95), Vector3(3.2, 0.20, 0.55))
	# Колонны стоят в простенках между осями окон (раньше перекрывали стёкла).
	for cx: float in [x - 3.55, x - 1.45, x + 1.45, x + 3.55]:
		Kit.cyl(geo, "white_trim", Vector3(cx, 5.75, 70.95), 0.26, 10.7)
		Kit.box(geo, "white_trim", Vector3(cx, 0.46, 70.95), Vector3(0.68, 0.12, 0.68))
		Kit.box(geo, "white_trim", Vector3(cx, 11.04, 70.95), Vector3(0.68, 0.12, 0.68))
	Kit.box(geo, "white_trim", Vector3(x, 11.35, 71.05), Vector3(9.4, 0.5, 1.4))
	Kit.prism(geo, "plaster_ochre", Vector3(x, 12.45, 70.90), Vector3(9.4, 1.7, 0.8))
	Kit.put(geo, "white_trim", Vector3(x, 12.35, 70.48), Vector3(0.42, 0.42, 0.07), Vector3.ZERO, "ball")
	Kit.put(geo, "glass", Vector3(x, 12.35, 70.435), Vector3(0.26, 0.26, 0.05), Vector3.ZERO, "ball")
	# Кровля.
	P.gable_x_roof(geo, "roof_slate", "plaster_ochre", x, z, w, d, h, 1.9, 0.5)
	# Окна основного объёма.
	var xs_body := [233.6, 235.8, 238.0, 240.2, 252.9, 255.1, 257.3, 259.5]
	P.rows(geo, xs_body, [2.15, 5.65], 71.8, -1.0, 1.0, 1.75, "white_trim")
	P.rows(geo, xs_body, [9.1], 71.8, -1.0, 0.95, 1.45, "white_trim")
	# Окна ризалита: три оси — по центру и в боковых простенках между колоннами.
	var xs_ris := [x - 2.5, x, x + 2.5]
	P.rows(geo, xs_ris, [5.65], 71.2, -1.0, 0.95, 1.8, "white_trim")
	P.rows(geo, xs_ris, [9.1], 71.2, -1.0, 0.95, 1.45, "white_trim")
	P.rows(geo, [x - 2.5, x + 2.5], [2.15], 71.2, -1.0, 0.8, 1.7, "white_trim")
	# Вход: арочное полотно с белым архивольтом и замком (в плоскости ризалита).
	Kit.box(geo, "wood_dark", Vector3(x, 1.65, 71.15), Vector3(1.5, 2.5, 0.10))
	Kit.arch_fan(geo, "wood_dark", x, 2.9, 71.10, -1.0, 0.75, 0.42, 8)
	Kit.arch_voussoirs(geo, "white_trim", x, 2.9, 71.2, -1.0, 0.77, 0.42, 0.18, 0.16, 7, true)
	# Боковые и дворовый фасады.
	for side: float in [-1.0, 1.0]:
		var xw := 232.0 if side < 0.0 else 262.0
		P.side_windows(geo, xw, [73.3, 75.0, 76.7], 5.65, side, 0.9, 1.5, "white_trim")
		P.side_windows(geo, xw, [73.3, 75.0, 76.7], 9.1, side, 0.9, 1.35, "white_trim")
	P.rows(geo, [236.0, 240.0, 244.0, 248.0, 252.0, 256.0, 260.0], [5.65, 9.1], 78.2, 1.0,
		0.9, 1.4, "white_trim")
	return {"name": "DomSovetov", "pos": Vector3(247.0, 6.8, 74.3), "size": Vector3(30.4, 13.6, 8.2)}


## F. Памятник княгине Ольге (Детский парк): гранитный постамент и бронзовая
## фигура с крестом.
static func _olga(geo: Dictionary) -> Dictionary:
	var x := 196.5
	var z := 51.5
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.14, z), 1.15, 0.28)
	Kit.box(geo, "stone_warm", Vector3(x, 1.25, z), Vector3(1.4, 2.0, 1.4))
	Kit.box(geo, "stone_dark", Vector3(x, 2.33, z), Vector3(1.62, 0.16, 1.62))
	Kit.box(geo, "stone_warm", Vector3(x, 2.43, z), Vector3(1.2, 0.08, 1.2))
	Kit.cone(geo, "bronze", Vector3(x, 3.37, z), 0.42, 1.9)
	Kit.box(geo, "bronze", Vector3(x, 4.25, z), Vector3(0.5, 0.62, 0.34))
	Kit.put(geo, "bronze", Vector3(x, 4.42, z), Vector3(0.34, 0.22, 0.28), Vector3.ZERO, "ball")
	Kit.put(geo, "bronze", Vector3(x, 4.82, z), Vector3(0.17, 0.19, 0.17), Vector3.ZERO, "ball")
	Kit.cone(geo, "gold", Vector3(x, 5.12, z), 0.14, 0.22)
	Kit.box(geo, "bronze", Vector3(x + 0.3, 4.4, z + 0.07), Vector3(0.14, 0.56, 0.24))
	Kit.box(geo, "gold", Vector3(x + 0.3, 4.75, z + 0.12), Vector3(0.07, 1.15, 0.07))
	Kit.box(geo, "gold", Vector3(x + 0.3, 4.95, z + 0.12), Vector3(0.44, 0.07, 0.07))
	return {"name": "OlgaMonument", "pos": Vector3(x, 2.7, z), "size": Vector3(2.3, 5.4, 2.3)}
