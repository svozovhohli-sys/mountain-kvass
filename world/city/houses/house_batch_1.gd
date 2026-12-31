extends RefCounted
## Дома города 01–04 (северный ряд, фасад на юг; прототипы — центр Пскова).
## Слоты: 01 Дом Чернова (128.3, 75.4), 02 Дом Батова (145.1, 75.9),
## 03 Доходный дом Гельдта (163.1, 75.9), 04 Гуманитарный лицей (179.7, 75.4).
## Нижние этажи — жилые/административные: без витрин, вывесок и навесов.

const Kit := preload("res://world/city/house_kit.gd")
const P := preload("res://world/city/houses/house_parts.gd")


static func build(geo: Dictionary) -> Array:
	Kit.ensure_materials(geo)
	var out: Array = []
	out.append(_house_01(geo))
	out.append(_house_02(geo))
	out.append(_house_03(geo))
	out.append(_house_04(geo))
	return out


## 01. Дом Чернова (ул. Ленина, 3): 4 этажа, персиковая штукатурка, белый декор,
## рустованный низ, два эркера на 2–3 этажах, балконы, серый вальм.
static func _house_01(geo: Dictionary) -> Dictionary:
	var x := 128.3
	var z := 75.4
	var w := 12.6
	var d := 8.0
	var h := 12.2
	var front := -1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	P.base(geo, x, z, w, d, "plaster_rose", h, "stone_warm", 2.6)
	P.band(geo, trim, x, z, w, d, 3.12, 0.22)
	P.band(geo, trim, x, z, w, d, 6.10, 0.14)
	P.band(geo, trim, x, z, w, d, 9.00, 0.14)
	P.band(geo, trim, x, z, w, d, 11.90, 0.26)
	# Низ: широкие окна и арочная дверь по центру.
	P.windows_at(geo, [x - 4.6, x - 2.6, x + 2.6, x + 4.6], 1.75, fz, front, 1.05, 1.55, trim)
	Kit.door_front(geo, x, fz, front, 1.25, 2.2, "door_brown", trim, true, true, true)
	# 2–3 этажи: по бокам эркеры, окна и балконы по центру.
	P.rows(geo, [x - 5.25, x + 5.25], [4.75], fz, front, 0.95, 1.65, trim)
	P.rows(geo, [x - 5.25, x + 5.25], [7.75], fz, front, 0.95, 1.65, trim)
	P.rows(geo, [x], [4.94, 7.91], fz, front, 1.0, 1.82, trim, "", "glass_warm")
	for side: float in [-1.0, 1.0]:
		P.bay(geo, x + side * 3.2, 6.35, fz, front, 2.0, 4.3, 0.55,
			"plaster_rose", trim, [5.1, 7.6], [-0.5, 0.5], 0.7, 1.3)
	Kit.balcony(geo, x, 3.95, fz, front, 2.4, 0.75, "iron", "wood")
	Kit.balcony(geo, x, 6.95, fz, front, 2.4, 0.75, "iron", "wood")
	# 4 этаж: пять небольших окон.
	P.rows(geo, [x - 5.0, x - 2.5, x, x + 2.5, x + 5.0], [10.4], fz, front, 0.9, 1.35, trim)
	Kit.hip_roof(geo, "roof_slate", x, z, w, d, h, 1.9, 0.5)
	Kit.chimney(geo, x - 3.6, h, z - 1.2, 1.9, "brick_red")
	Kit.chimney(geo, x + 3.8, h, z + 1.2, 1.9, "brick_red")
	for side: float in [-1.0, 1.0]:
		for y: float in [4.75, 7.75, 10.4]:
			P.side_windows(geo, x + side * w * 0.5, [z - 1.8, z + 1.8], y, side, 0.9, 1.5, trim)
	P.rows(geo, [x - 4.0, x - 1.3, x + 1.3, x + 4.0], [4.75, 7.75, 10.4], z + d * 0.5, 1.0, 0.9, 1.4, trim)
	return P.collider("House01", x, z, w, d, 14.6)


## 02. Дом Батова (ул. Ленина, 8): 3 этажа, красный кирпич низа, кремовая
## штукатурка верха, белые пилястры, арочные окна, серая вальмовая крыша.
static func _house_02(geo: Dictionary) -> Dictionary:
	var x := 145.1
	var z := 75.9
	var w := 15.0
	var d := 9.0
	var h := 11.4
	var front := -1.0
	var fz := z + front * d * 0.5
	P.base(geo, x, z, w, d, "plaster_cream", h, "brick_red", 3.2)
	P.band(geo, "white_trim", x, z, w, d, 3.76, 0.26)
	P.band(geo, "white_trim", x, z, w, d, 7.45, 0.16)
	P.band(geo, "white_trim", x, z, w, d, 11.20, 0.28)
	# Кирпичный низ: арочные окна и большая арочная дверь.
	P.arched_rows(geo, [x - 5.2, x - 2.9, x + 2.9, x + 5.2], [1.9], fz, front, 1.1, 1.55, "cream")
	Kit.door_front(geo, x, fz, front, 1.4, 2.35, "door_brown", "cream", true, true, true)
	# Верх: два ряда арочных окон и белые пилястры.
	var xs := [x - 5.8, x - 3.45, x - 1.15, x + 1.15, x + 3.45, x + 5.8]
	P.arched_rows(geo, xs, [5.5], fz, front, 1.0, 1.9, "white_trim")
	P.arched_rows(geo, xs, [8.75], fz, front, 1.0, 1.55, "white_trim")
	P.pilasters(geo, [x - 7.25, x - 4.62, x - 2.3, x, x + 2.3, x + 4.62, x + 7.25],
		3.9, 11.05, fz, front, "white_trim", 0.36, 0.12)
	Kit.hip_roof(geo, "roof_slate", x, z, w, d, h, 2.2, 0.6)
	Kit.chimney(geo, x - 4.8, h, z + 1.3, 2.0, "brick_red")
	Kit.chimney(geo, x + 4.8, h, z + 1.1, 2.0, "brick_red")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 2.4, z, z + 2.4], 5.5, side, 0.95, 1.7, "white_trim")
		P.side_windows(geo, x + side * w * 0.5, [z - 2.4, z, z + 2.4], 8.75, side, 0.95, 1.45, "white_trim")
	P.rows(geo, [x - 5.2, x - 2.6, x, x + 2.6, x + 5.2], [5.5, 8.75], z + d * 0.5, 1.0,
		0.95, 1.5, "white_trim")
	var col := P.collider("House02", x, z, w, d, 14.6)
	col["stack"] = Vector3(x + 4.8, h + 2.0 + 0.14, z + 1.1)
	return col


## 03. Доходный дом Гельдта (Октябрьский пр., 22): 3 этажа, тёмно-красный
## кирпич, рустованный низ, угловая круглая башня с шатром, арки 3-го этажа.
static func _house_03(geo: Dictionary) -> Dictionary:
	var x := 163.1
	var z := 75.9
	var w := 15.0
	var d := 9.0
	var h := 10.6
	var front := -1.0
	var fz := z + front * d * 0.5
	P.base(geo, x, z, w, d, "brick_red", h, "brick_brown", 2.8)
	P.band(geo, "stone_warm", x, z, w, d, 3.35, 0.24)
	P.band(geo, "stone_warm", x, z, w, d, 6.85, 0.16)
	P.band(geo, "stone_warm", x, z, w, d, 10.42, 0.26)
	P.windows_at(geo, [x - 4.6, x - 2.4, x + 2.4, x + 4.6], 1.85, fz, front, 1.15, 1.95, "stone_warm")
	Kit.door_front(geo, x, fz, front, 1.7, 2.35, "wood_dark", "stone_warm", true, true, true)
	# Верхние этажи: левая колонка сдвинута от круглой угловой башни (x - 5.05).
	var xs := [x - 4.3, x - 2.15, x, x + 2.15, x + 4.3]
	P.rows(geo, xs, [5.25], fz, front, 1.05, 1.8, "cream")
	P.arched_rows(geo, xs, [8.35], fz, front, 1.05, 1.6, "cream")
	# Угловая башня у левого переднего угла (внутри пятна дома).
	var tx := x - w * 0.5 + 1.15
	var tz := fz + 1.15
	Kit.cyl(geo, "brick_red", Vector3(tx, h * 0.5, tz), 1.3, h, Vector3.ZERO, "cyl")
	Kit.cyl(geo, "stone_warm", Vector3(tx, 3.35, tz), 1.42, 0.24, Vector3.ZERO, "cyl")
	Kit.cyl(geo, "stone_warm", Vector3(tx, 6.85, tz), 1.38, 0.16, Vector3.ZERO, "cyl")
	Kit.cyl(geo, "stone_warm", Vector3(tx, h + 0.02, tz), 1.46, 0.24, Vector3.ZERO, "cyl")
	Kit.cyl(geo, "roof_slate", Vector3(tx, h + 1.35, tz), 1.78, 2.6, Vector3.ZERO, "cone")
	Kit.ball(geo, "brass", Vector3(tx, h + 2.74, tz), Vector3(0.10, 0.10, 0.10))
	# Плоские наличники-прясла на круглой башне: окна не тонут в изгибе цилиндра.
	for wy: float in [4.9, 8.2]:
		var wh := 1.3 if wy < 6.0 else 1.2
		Kit.box(geo, "cream", Vector3(tx, wy, tz - 1.36), Vector3(0.86, wh + 0.28, 0.28))
		Kit.window_front(geo, tx, wy, tz - 1.50, -1.0, 0.55, wh, "cream")
	Kit.hip_roof(geo, "roof_slate", x, z, w, d, h, 1.9, 0.5)
	Kit.chimney(geo, x - 3.6, h, z + 1.2, 1.9, "brick_red")
	Kit.chimney(geo, x + 4.2, h, z + 1.2, 1.9, "brick_red")
	P.side_windows(geo, x - w * 0.5, [z - 2.0, z - 0.2], 5.25, -1.0, 0.9, 1.5, "cream")
	P.side_windows(geo, x - w * 0.5, [z - 2.0, z - 0.2], 8.35, -1.0, 0.9, 1.4, "cream")
	P.side_windows(geo, x + w * 0.5, [z - 2.4, z, z + 2.4], 5.25, 1.0, 0.9, 1.5, "cream")
	P.side_windows(geo, x + w * 0.5, [z - 2.4, z, z + 2.4], 8.35, 1.0, 0.9, 1.4, "cream")
	P.rows(geo, [x - 5.2, x - 2.6, x, x + 2.6, x + 5.2], [5.25, 8.35], z + d * 0.5, 1.0,
		0.95, 1.5, "cream")
	return P.collider("House03", x, z, w, d, 14.2)


## Облегчённое окно (5 коробок против 7 у Kit.window_front): пластина-наличник,
## стекло, переплёт и подоконник — держит бюджет статики города.
static func _lw_win(geo: Dictionary, x: float, y: float, z: float, front: float,
		w: float, h: float, trim: String, shutter: String = "", glass: String = "glass") -> void:
	Kit.box(geo, trim, Vector3(x, y, z + front * 0.02), Vector3(w + 0.20, h + 0.20, 0.08))
	Kit.box(geo, glass, Vector3(x, y, z + front * 0.05), Vector3(w, h, 0.06))
	Kit.box(geo, trim, Vector3(x, y, z + front * 0.075), Vector3(0.05, h, 0.03))
	Kit.box(geo, trim, Vector3(x, y, z + front * 0.075), Vector3(w, 0.05, 0.03))
	Kit.box(geo, trim, Vector3(x, y - h * 0.5 - 0.10, z + front * 0.05), Vector3(w + 0.30, 0.09, 0.24))
	if not shutter.is_empty():
		for side: float in [-1.0, 1.0]:
			Kit.box(geo, shutter, Vector3(x + side * (w * 0.5 + 0.26), y, z + front * 0.045),
				Vector3(0.30, h + 0.04, 0.05))


## То же окно на боковой стене (side = ±1 — нормаль по X).
static func _lw_win_side(geo: Dictionary, x_wall: float, y: float, z: float, side: float,
		w: float, h: float, trim: String, glass: String = "glass") -> void:
	Kit.box(geo, trim, Vector3(x_wall + side * 0.02, y, z), Vector3(0.08, h + 0.20, w + 0.20))
	Kit.box(geo, glass, Vector3(x_wall + side * 0.05, y, z), Vector3(0.06, h, w))
	Kit.box(geo, trim, Vector3(x_wall + side * 0.075, y, z), Vector3(0.03, h, 0.05))
	Kit.box(geo, trim, Vector3(x_wall + side * 0.075, y, z), Vector3(0.03, 0.05, w))
	Kit.box(geo, trim, Vector3(x_wall + side * 0.05, y - h * 0.5 - 0.10, z), Vector3(0.24, 0.09, w + 0.30))


## Сандрик-полка над окном.
static func _lw_lintel(geo: Dictionary, x: float, y: float, h: float, z: float, front: float,
		trim: String, width: float) -> void:
	Kit.box(geo, trim, Vector3(x, y + h * 0.5 + 0.16, z + front * 0.10), Vector3(width, 0.12, 0.26))


## Компактный балкон: настил, поручни, 3 балясины (7 коробок против 13 у Kit.balcony).
static func _lw_balcony(geo: Dictionary, x: float, y: float, z: float, front: float,
		w: float, depth: float, rail_mat: String = "iron", deck_mat: String = "wood") -> void:
	Kit.box(geo, deck_mat, Vector3(x, y, z + front * depth * 0.5), Vector3(w, 0.10, depth))
	Kit.box(geo, rail_mat, Vector3(x, y + 0.90, z + front * (depth - 0.04)), Vector3(w, 0.06, 0.06))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, rail_mat, Vector3(x + side * w * 0.5, y + 0.48, z + front * depth * 0.5),
			Vector3(0.06, 0.90, depth))
	for i in 3:
		Kit.box(geo, rail_mat, Vector3(x - w * 0.5 + w * float(i) * 0.5, y + 0.48,
			z + front * (depth - 0.04)), Vector3(0.035, 0.84, 0.035))


## 04. Гуманитарный лицей (ул. Ленина, 10): 3 этажа, серо-бежевый кирпич (рефы h04/01–08),
## крупные прямоугольные окна в белых рамах, кирпичные простенки-лопатки, венчающий карниз
## с тёмным подбоем, центральный вход с двумя круглыми колоннами, плоским козырьком и
## широкой лестницей; низкая серая вальмовая крыша, две трубы с дымниками.
static func _house_04(geo: Dictionary) -> Dictionary:
	var x := 179.7
	var z := 75.4
	var w := 11.4
	var d := 8.0
	var h := 10.2
	var front := -1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	# Серо-бежевый кирпич школы: штатный brick_ochre на солнце уходит в оранжевый.
	var mats: Dictionary = geo["mats"]
	if not mats.has("brick_grey"):
		var grey := StandardMaterial3D.new()
		grey.albedo_color = Color(0.62, 0.58, 0.50)
		grey.roughness = 0.9
		grey.metallic_specular = 0.12
		grey.cull_mode = BaseMaterial3D.CULL_DISABLED
		Kit.apply_pattern(grey, "brick", 1.0)
		mats["brick_grey"] = grey
	P.base(geo, x, z, w, d, "brick_grey", h, "", 0.0, 0.55, "stone_dark")
	P.band(geo, trim, x, z, w, d, 3.58, 0.12)
	P.band(geo, trim, x, z, w, d, 6.88, 0.12)
	P.band(geo, trim, x, z, w, d, 9.98, 0.22)
	Kit.box(geo, "stone_dark", Vector3(x, 10.14, z), Vector3(w + 0.36, 0.10, d + 0.36))
	# Кирпичные простенки-лопатки задают школьный ритм окон.
	P.pilasters(geo, [x - 5.55, x - 3.25, x - 1.1, x + 1.1, x + 3.25, x + 5.55],
		3.72, 9.90, fz, front, "brick_grey", 0.42, 0.09)
	# 1 этаж: крупные окна, в центре — вход под козырьком.
	for wx: float in [x - 4.35, x - 2.45, x + 2.45, x + 4.35]:
		_lw_win(geo, wx, 1.95, fz, front, 1.15, 1.95, trim)
	# Верхние этажи: единый ряд из пяти больших окон.
	for wx: float in [x - 4.45, x - 2.22, x, x + 2.22, x + 4.45]:
		_lw_win(geo, wx, 5.22, fz, front, 1.15, 1.90, trim)
		_lw_win(geo, wx, 8.42, fz, front, 1.15, 1.75, trim)
	# Вход: дверь, две круглые колонны, плоский белый козырёк, три ступени.
	Kit.door_front(geo, x, fz, front, 1.5, 2.3, "door_brown", trim, false, false, false)
	Kit.box(geo, "stone_warm", Vector3(x, 0.15, fz + front * 0.80), Vector3(3.9, 0.30, 1.50))
	Kit.box(geo, "stone_warm", Vector3(x, 0.10, fz + front * 1.75), Vector3(4.1, 0.20, 0.50))
	Kit.box(geo, "stone_warm", Vector3(x, 0.05, fz + front * 2.15), Vector3(4.3, 0.10, 0.45))
	for side: float in [-1.0, 1.0]:
		var cx := x + side * 1.42
		Kit.cyl(geo, "stone", Vector3(cx, 1.92, fz + front * 1.25), 0.20, 2.95)
		Kit.box(geo, "stone_dark", Vector3(cx, 0.38, fz + front * 1.25), Vector3(0.56, 0.16, 0.56))
		Kit.box(geo, trim, Vector3(cx, 3.34, fz + front * 1.25), Vector3(0.52, 0.12, 0.52))
	Kit.box(geo, trim, Vector3(x, 3.48, fz + front * 0.85), Vector3(4.6, 0.20, 1.95))
	Kit.box(geo, "stone_dark", Vector3(x, 3.37, fz + front * 1.80), Vector3(4.6, 0.08, 0.10))
	# Крыша низкая, как у школьного корпуса; две трубы на уличном скате.
	Kit.hip_roof(geo, "roof_slate", x, z, w, d, h, 1.5, 0.45)
	for cx: float in [x - 3.7, x + 3.6]:
		Kit.chimney(geo, cx, h, z + front * 1.05, 2.0, "brick_red")
		Kit.box(geo, trim, Vector3(cx, h + 2.13, z + front * 1.05), Vector3(0.80, 0.10, 0.80))
		Kit.box(geo, "stone_warm", Vector3(cx, h + 2.32, z + front * 1.05), Vector3(0.38, 0.28, 0.38))
	# Боковые фасады и двор — те же крупные окна в белых рамах.
	for side: float in [-1.0, 1.0]:
		for wz: float in [z - 1.8, z + 1.8]:
			_lw_win_side(geo, x + side * w * 0.5, 1.95, wz, side, 1.0, 1.85, trim)
			_lw_win_side(geo, x + side * w * 0.5, 5.22, wz, side, 1.0, 1.80, trim)
			_lw_win_side(geo, x + side * w * 0.5, 8.42, wz, side, 1.0, 1.65, trim)
	for wx: float in [x - 3.8, x, x + 3.8]:
		for wy: float in [1.95, 5.22, 8.42]:
			_lw_win(geo, wx, wy, z + d * 0.5, 1.0, 1.05, 1.80, trim)
	return P.collider("House04", x, z, w, d, 13.6)
