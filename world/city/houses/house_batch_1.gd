extends RefCounted
## Дома города 01–05 (северный ряд, фасад на юг; эскизы dev_tools/house_sketches/house_01..05.png).
## Слоты: 01 Дом торговца (186, 80), 02 Зелёные ставни (220, 79), 03 Фахверк (254, 80),
## 04 Пекарня (290, 80), 05 Узкий трёхэтажный (326, 80).

const Kit := preload("res://world/city/house_kit.gd")
const P := preload("res://world/city/houses/house_parts.gd")


static func build(geo: Dictionary) -> Array:
	Kit.ensure_materials(geo)
	var out: Array = []
	out.append(_house_01(geo))
	out.append(_house_02(geo))
	out.append(_house_03(geo))
	out.append(_house_04(geo))
	out.append(_house_05(geo))
	return out


## 01. Дом торговца: красный кирпич, белые наличники, витрина с зелёным навесом, арочная дверь.
static func _house_01(geo: Dictionary) -> Dictionary:
	var x := 186.0
	var z := 80.0
	var w := 8.0
	var d := 6.0
	var h := 5.8
	var rh := 2.2
	var front := -1.0
	var fz := z + front * d * 0.5
	P.base(geo, x, z, w, d, "brick_red", h)
	Kit.gable_roof(geo, "roof_red", x, z, w, d, h, rh)
	Kit.chimney(geo, x + 2.6, h + 0.5, z - 0.9, 2.1, "brick_red")
	P.band(geo, "white_trim", x, z, w, d, 3.05, 0.14)
	# Верхний этаж: два окна в белых наличниках.
	P.windows_at(geo, [x - 2.1, x + 2.1], 4.45, fz, front, 0.95, 1.25, "white_trim")
	# Низ: витрина с зелёным навесом слева, арочная дверь справа, фонарь.
	Kit.window_front(geo, x - 1.0, 1.95, fz, front, 2.55, 1.45, "white_trim", "", "glass_warm")
	Kit.door_front(geo, x + 2.2, fz, front, 1.05, 2.05, "wood_dark", "white_trim", true, true)
	Kit.awning(geo, x - 1.0, 2.95, fz, front, 3.6, "awning_green", 6, 0.95)
	Kit.lantern(geo, x + 3.15, 2.5, fz, front)
	# Боковые и задние окна.
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.2, z + 1.2], 4.45, side, 0.85, 1.05, "white_trim")
		P.side_windows(geo, x + side * w * 0.5, [z], 1.9, side, 0.85, 1.0, "white_trim", "", "glass_warm")
	P.back_windows(geo, z, d, front, [x - 2.1, x + 2.1], 4.45, 0.85, 1.05, "white_trim")
	P.back_windows(geo, z, d, front, [x - 2.1, x + 2.1], 1.9, 0.85, 1.0, "white_trim")
	return P.collider("House01", x, z, w, d, h + rh + 0.8)


## 02. Домик с зелёными ставнями: кремовая штукатурка, слуховое окно, крыльцо, цветы.
static func _house_02(geo: Dictionary) -> Dictionary:
	var x := 220.0
	var z := 79.0
	var w := 7.0
	var d := 5.4
	var h := 2.9
	var rh := 2.0
	var front := -1.0
	var fz := z + front * d * 0.5
	P.base(geo, x, z, w, d, "plaster_cream", h)
	Kit.gable_roof(geo, "roof_green", x, z, w, d, h, rh)
	Kit.chimney(geo, x - 2.2, h + 0.45, z + 0.9, 1.6, "brick_red")
	Kit.door_front(geo, x + 0.7, fz, front, 0.98, 1.98, "door_green", "wood_light", false, true)
	Kit.porch(geo, x, fz, front, 3.6, 1.35, "roof_green", "wood_light", "wood_light", 2.4)
	P.windows_at(geo, [x - 2.4, x + 2.55], 1.72, fz, front, 0.82, 0.95, "wood_light",
		"shutter_green", "glass", "flowers")
	# Слуховое окно на скате.
	Kit.box(geo, "plaster_cream", Vector3(x, 3.62, z - 1.25), Vector3(1.3, 0.9, 0.95))
	Kit.prism(geo, "roof_green", Vector3(x, 4.30, z - 1.25), Vector3(1.6, 0.56, 1.05))
	Kit.window_front(geo, x, 3.66, z - 1.72, front, 0.62, 0.6, "wood_light")
	# Боковые и задние окна со ставнями.
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z], 1.72, side, 0.8, 0.95, "wood_light", "shutter_green")
	P.back_windows(geo, z, d, front, [x - 1.8, x + 1.8], 1.72, 0.8, 0.95, "wood_light", "shutter_green")
	return P.collider("House02", x, z, w, d, h + rh + 0.7)


## 03. Фахверковый дом: каменный низ, кремовый верх с тёмными балками, крутая крыша.
static func _house_03(geo: Dictionary) -> Dictionary:
	var x := 254.0
	var z := 80.0
	var w := 8.4
	var d := 6.2
	var h := 5.6
	var rh := 2.8
	var front := -1.0
	var fz := z + front * d * 0.5
	var floor_y := 2.6
	P.base(geo, x, z, w, d, "plaster_cream", h, "stone", floor_y - 0.42)
	Kit.gable_roof(geo, "roof_slate", x, z, w, d, h, rh)
	Kit.chimney(geo, x + 2.3, h + 0.6, z - 0.9, 1.9, "brick_red")
	# Фахверк: пояса по периметру, стойки и диагонали на верхнем этаже и фронтоне.
	for yy: float in [floor_y, (floor_y + h) * 0.5 + 0.1, h - 0.1]:
		Kit.box(geo, "timber_dark", Vector3(x, yy, z), Vector3(w + 0.10, 0.20, d + 0.10))
	var posts_x := [-4.2, -1.4, 1.4, 4.2]
	for dx in posts_x:
		Kit.box(geo, "timber_dark", Vector3(x + dx, (floor_y + h) * 0.5, z + front * (d * 0.5 + 0.025)),
			Vector3(0.18, h - floor_y, 0.09))
		Kit.box(geo, "timber_dark", Vector3(x + dx, (floor_y + h) * 0.5, z - front * (d * 0.5 + 0.025)),
			Vector3(0.18, h - floor_y, 0.09))
	for dz: float in [-3.1, 0.0, 3.1]:
		for side: float in [-1.0, 1.0]:
			Kit.box(geo, "timber_dark", Vector3(x + side * (w * 0.5 + 0.025), (floor_y + h) * 0.5, z + dz),
				Vector3(0.09, h - floor_y, 0.18))
	# Диагонали фахверка на фасаде (косые балки).
	for sx: float in [-1.0, 1.0]:
		Kit.box(geo, "timber_dark", Vector3(x + sx * 2.8, floor_y + 0.72, z + front * (d * 0.5 + 0.05)),
			Vector3(0.15, 1.5, 0.08), Vector3(0.0, 0.0, sx * 0.5))
	# Фронтонные балки: вертикаль и две диагонали по скатам.
	Kit.box(geo, "timber_dark", Vector3(x, h + rh * 0.42, z + front * (d * 0.5 - 0.1)),
		Vector3(0.18, 1.15, 0.09))
	for sx: float in [-1.0, 1.0]:
		Kit.box(geo, "timber_dark", Vector3(x + sx * 1.55, h + 0.72, z + front * (d * 0.5 - 0.1)),
			Vector3(0.16, 2.05, 0.09), Vector3(0.0, 0.0, -sx * 0.58))
	# Окна с цветами на верхнем этаже, каменный низ: 2 окна и зелёная дверь.
	P.windows_at(geo, [x - 2.0, x + 2.0], 4.1, fz, front, 0.9, 1.15, "white_trim", "", "glass", "flowers")
	Kit.door_front(geo, x, fz, front, 1.05, 2.05, "door_green", "white_trim", true, true)
	P.windows_at(geo, [x - 2.75, x + 2.75], 1.72, fz, front, 0.82, 0.95, "white_trim")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.3, z + 1.3], 4.1, side, 0.85, 1.05, "white_trim")
		P.side_windows(geo, x + side * w * 0.5, [z], 1.72, side, 0.85, 1.0, "white_trim")
	P.back_windows(geo, z, d, front, [x - 2.0, x + 2.0], 4.1, 0.85, 1.05, "white_trim")
	P.back_windows(geo, z, d, front, [x - 2.0, x + 2.0], 1.72, 0.85, 1.0, "white_trim")
	return P.collider("House03", x, z, w, d, h + rh + 0.8)


## 04. Пекарня: каменный низ, кирпич, широкая тёплая витрина, большой дымоход, скамья.
static func _house_04(geo: Dictionary) -> Dictionary:
	var x := 290.0
	var z := 80.0
	var w := 11.0
	var d := 6.0
	var h := 3.3
	var rh := 2.6
	var front := -1.0
	var fz := z + front * d * 0.5
	var stone_top := 2.2
	P.base(geo, x, z, w, d, "brick_brown", h, "stone", stone_top - 0.42)
	Kit.gable_roof(geo, "roof_brown", x, z, w, d, h, rh)
	# Большой печной дымоход у правой задней части.
	Kit.box(geo, "brick_red", Vector3(x + 3.8, h + 1.75, z + 1.1), Vector3(1.15, 3.5, 1.15))
	Kit.box(geo, "stone_dark", Vector3(x + 3.8, h + 3.55, z + 1.1), Vector3(1.34, 0.16, 1.34))
	Kit.box(geo, "brick_red", Vector3(x + 3.8, h + 3.25, z + 1.1), Vector3(0.92, 0.2, 0.92))
	# Тёплая витрина-горка с хлебом, дверь с козырьком, окна в cream-наличниках.
	Kit.window_front(geo, x - 1.6, 1.72, fz, front, 2.9, 1.5, "cream", "", "glass_warm")
	Kit.box(geo, "wood_light", Vector3(x - 1.6, 1.32, fz + front * 0.16), Vector3(3.1, 0.10, 0.34))
	for i in 4:
		Kit.ball(geo, "wood_light", Vector3(x - 2.75 + float(i) * 0.76, 1.46, fz + front * 0.20),
			Vector3(0.22, 0.13, 0.14))
	Kit.door_front(geo, x + 2.6, fz, front, 1.0, 2.05, "wood_dark", "cream", true, true)
	P.windows_at(geo, [x - 4.55, x + 4.45], 1.78, fz, front, 0.82, 1.0, "cream")
	# Скамья у фасада.
	Kit.box(geo, "wood_light", Vector3(x + 0.55, 0.55, fz + front * 0.45), Vector3(1.8, 0.09, 0.42))
	for sx: float in [-0.75, 0.75]:
		Kit.box(geo, "wood", Vector3(x + 0.55 + sx, 0.26, fz + front * 0.45), Vector3(0.10, 0.52, 0.38))
	# Задняя дверь и окна, боковые окна.
	Kit.door_front(geo, x + 2.2, z - front * d * 0.5, -front, 0.98, 2.0, "wood_dark", "cream", false, true)
	P.back_windows(geo, z, d, front, [x - 3.2, x - 0.9, x + 4.2], 1.78, 0.82, 1.0, "cream")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.3, z + 1.3], 1.78, side, 0.82, 1.0, "cream")
	return P.collider("House04", x, z, w, d, h + rh + 0.8)


## 05. Узкий трёхэтажный дом: охра, высокие ставни, синяя дверь, карниз, цветы.
static func _house_05(geo: Dictionary) -> Dictionary:
	var x := 326.0
	var z := 80.0
	var w := 6.6
	var d := 6.0
	var h := 8.4
	var rh := 2.6
	var front := -1.0
	var fz := z + front * d * 0.5
	P.base(geo, x, z, w, d, "plaster_ochre", h)
	Kit.gable_roof(geo, "roof_brown", x, z, w, d, h, rh)
	P.band(geo, "cream", x, z, w, d, h - 0.22, 0.26)
	P.band(geo, "cream", x, z, w, d, 3.0, 0.14)
	Kit.chimney(geo, x - 2.0, h + 0.55, z + 0.9, 1.7, "brick_red")
	# Три этажа: на каждом по два высоких окна со ставнями (на 1-м — дверь по центру).
	var rows := [1.9, 4.75, 7.25]
	for i in rows.size():
		var wy: float = rows[i]
		if i == 0:
			P.windows_at(geo, [x - 1.95, x + 1.95], wy, fz, front, 0.68, 1.2, "cream", "shutter_green")
		else:
			P.windows_at(geo, [x - 1.35, x + 1.35], wy, fz, front, 0.82, 1.35, "cream",
				"shutter_green", "glass", "flowers" if i == 1 else "")
		P.back_windows(geo, z, d, front, [x - 1.3, x + 1.3], wy, 0.8, 1.2, "cream", "shutter_green")
		for side: float in [-1.0, 1.0]:
			P.side_windows(geo, x + side * w * 0.5, [z], wy, side, 0.78, 1.2, "cream", "shutter_green")
	Kit.door_front(geo, x, fz, front, 0.98, 2.08, "door_blue", "cream", true, true)
	return P.collider("House05", x, z, w, d, h + rh + 0.8)
