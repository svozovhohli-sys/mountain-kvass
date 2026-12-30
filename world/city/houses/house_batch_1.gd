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


## 04. Гуманитарный лицей (ул. Ленина, 10): 3 этажа, охристая штукатурка,
## белые тяги и наличники, серая вальмовая крыша.
static func _house_04(geo: Dictionary) -> Dictionary:
	var x := 179.7
	var z := 75.4
	var w := 11.4
	var d := 8.0
	var h := 10.2
	var front := -1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	P.base(geo, x, z, w, d, "plaster_ochre", h)
	P.band(geo, trim, x, z, w, d, 3.55, 0.18)
	P.band(geo, trim, x, z, w, d, 6.95, 0.16)
	P.band(geo, trim, x, z, w, d, 10.02, 0.24)
	P.windows_at(geo, [x - 4.0, x - 1.6, x + 3.9], 1.75, fz, front, 1.0, 1.6, trim)
	Kit.door_front(geo, x + 1.2, fz, front, 1.2, 2.2, "door_brown", trim, true, true, false)
	P.rows(geo, [x - 4.2, x - 1.4, x + 1.4, x + 4.2], [4.9], fz, front, 1.0, 1.7, trim)
	P.rows(geo, [x - 4.2, x - 1.4, x + 1.4, x + 4.2], [8.0], fz, front, 1.0, 1.5, trim)
	Kit.hip_roof(geo, "roof_slate", x, z, w, d, h, 1.9, 0.5)
	Kit.chimney(geo, x + 3.3, h, z + 1.0, 1.8, "brick_red")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.8, z + 1.8], 4.9, side, 0.9, 1.5, trim)
		P.side_windows(geo, x + side * w * 0.5, [z - 1.8, z + 1.8], 8.0, side, 0.9, 1.35, trim)
	P.rows(geo, [x - 3.6, x, x + 3.6], [4.9, 8.0], z + d * 0.5, 1.0, 0.9, 1.45, trim)
	return P.collider("House04", x, z, w, d, 13.6)
