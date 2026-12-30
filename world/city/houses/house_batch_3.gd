extends RefCounted
## Дома города 09–12 (южный ряд, фасад на север; прототипы — центр Пскова).
## Слоты: 09 Дом с мезонином (127.0, 30.1), 10 Зелёный особняк (141.0, 29.6),
## 11 Дом Курбатова (155.5, 30.0), 12 Дом с эркером (170.2, 29.6).
## Нижние этажи — жилые: без витрин, вывесок и навесов.

const Kit := preload("res://world/city/house_kit.gd")
const P := preload("res://world/city/houses/house_parts.gd")


static func build(geo: Dictionary) -> Array:
	Kit.ensure_materials(geo)
	var out: Array = []
	out.append(_house_09(geo))
	out.append(_house_10(geo))
	out.append(_house_11(geo))
	out.append(_house_12(geo))
	return out


## 09. Дом с мезонином: 2 этажа, охра, белые наличники, ставни, зелёная крыша,
## мезонин с щипцом над центром фасада, крыльцо.
static func _house_09(geo: Dictionary) -> Dictionary:
	var x := 127.0
	var z := 30.1
	var w := 10.0
	var d := 7.0
	var h := 6.6
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	P.base(geo, x, z, w, d, "plaster_ochre", h)
	P.band(geo, trim, x, z, w, d, 3.25, 0.16)
	P.band(geo, trim, x, z, w, d, 6.40, 0.20)
	P.windows_at(geo, [x - 3.4, x + 3.4], 1.7, fz, front, 0.95, 1.35, trim, "shutter_green")
	Kit.door_front(geo, x, fz, front, 1.0, 2.0, "door_green", trim, true, true, false)
	P.rows(geo, [x - 3.4, x, x + 3.4], [4.8], fz, front, 0.95, 1.35, trim, "shutter_green")
	P.gable_x_roof(geo, "roof_green", "plaster_ochre", x, z, w, d, h, 2.1, 0.45)
	# Мезонин: объём с щипцом на фасад, окно по центру.
	var mz := z + front * (d * 0.5 - 1.65)
	Kit.box(geo, "plaster_ochre", Vector3(x, h + 1.15, mz), Vector3(2.6, 2.3, 3.3))
	Kit.prism(geo, "roof_green", Vector3(x, h + 2.3 + 0.44, mz), Vector3(3.1, 0.88, 3.7))
	Kit.window_front(geo, x, h + 1.2, mz + front * 1.65, front, 0.8, 0.85, trim)
	Kit.chimney(geo, x - 3.2, h, z - 1.2, 1.8, "brick_red")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z], 1.7, side, 0.85, 1.3, trim, "shutter_green")
		P.side_windows(geo, x + side * w * 0.5, [z], 4.8, side, 0.85, 1.3, trim, "shutter_green")
	P.rows(geo, [x - 3.2, x, x + 3.2], [1.7, 4.8], z - d * 0.5, -1.0, 0.9, 1.3, trim)
	return P.collider("House09", x, z, w, d, 9.6)


## 10. Зелёный особняк: 2 этажа, зелёная штукатурка, белый портик с четырьмя
## колоннами, белые пояса, серая вальмовая крыша.
static func _house_10(geo: Dictionary) -> Dictionary:
	var x := 141.0
	var z := 29.6
	var w := 12.0
	var d := 8.0
	var h := 7.2
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	P.base(geo, x, z, w, d, "plaster_sage", h)
	P.band(geo, trim, x, z, w, d, 3.70, 0.18)
	P.band(geo, trim, x, z, w, d, 7.00, 0.22)
	# Окна — в простенках между колоннами портика (колонны на x = ±1.35 и ±4.0).
	P.windows_at(geo, [x - 5.05, x - 2.675, x + 2.675, x + 5.05], 2.0, fz, front, 0.95, 1.55, trim)
	# Портик: настил, четыре колонны, антаблемент, ступень.
	Kit.box(geo, trim, Vector3(x, 0.18, fz + front * 0.95), Vector3(9.4, 0.36, 2.6))
	Kit.box(geo, "stone", Vector3(x, 0.09, fz + front * 2.45), Vector3(3.0, 0.18, 0.5))
	for cx: float in [x - 4.0, x - 1.35, x + 1.35, x + 4.0]:
		Kit.cyl(geo, trim, Vector3(cx, 3.21, fz + front * 1.2), 0.17, 5.7)
	Kit.box(geo, trim, Vector3(x, 6.15, fz + front * 0.95), Vector3(9.6, 0.42, 2.2))
	Kit.door_front(geo, x, fz + front * 0.9, front, 1.15, 2.25, "door_brown", trim, false, true, false)
	P.rows(geo, [x - 5.05, x -2.675, x, x + 2.675, x + 5.05], [5.0], fz, front, 0.9, 1.45, trim)
	P.gable_x_roof(geo, "roof_slate", "plaster_sage", x, z, w, d, h, 2.1, 0.5)
	Kit.chimney(geo, x - 4.2, h, z - 1.2, 1.8, "brick_red")
	Kit.chimney(geo, x + 4.2, h, z - 1.2, 1.8, "brick_red")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 2.0, z + 2.0], 2.0, side, 0.9, 1.4, trim)
		P.side_windows(geo, x + side * w * 0.5, [z - 2.0, z + 2.0], 5.0, side, 0.9, 1.4, trim)
	P.rows(geo, [x - 4.0, x, x + 4.0], [2.0, 5.0], z - d * 0.5, -1.0, 0.9, 1.4, trim)
	return P.collider("House10", x, z, w, d, 10.0)


## 11. Дом Курбатова (Советская, 42): 2 этажа, жёлтая штукатурка, белые
## наличники, цветы на окнах, серая вальмовая крыша.
static func _house_11(geo: Dictionary) -> Dictionary:
	var x := 155.5
	var z := 30.0
	var w := 11.0
	var d := 7.2
	var h := 6.7
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	P.base(geo, x, z, w, d, "plaster_ochre", h)
	P.band(geo, trim, x, z, w, d, 3.30, 0.16)
	P.band(geo, trim, x, z, w, d, 6.45, 0.20)
	P.windows_at(geo, [x - 3.9, x - 1.7, x + 3.9], 1.7, fz, front, 0.9, 1.35, trim, "", "glass", "flowers")
	Kit.door_front(geo, x + 1.3, fz, front, 1.0, 2.0, "door_brown", trim, true, true, false)
	P.rows(geo, [x - 3.9, x - 1.3, x + 1.3, x + 3.9], [4.85], fz, front, 0.9, 1.35, trim)
	Kit.hip_roof(geo, "roof_slate", x, z, w, d, h, 1.9, 0.5)
	Kit.chimney(geo, x + 2.4, h, z - 0.9, 1.85, "brick_red")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z], 1.7, side, 0.85, 1.3, trim)
		P.side_windows(geo, x + side * w * 0.5, [z], 4.85, side, 0.85, 1.3, trim)
	P.rows(geo, [x - 3.6, x, x + 3.6], [1.7, 4.85], z - d * 0.5, -1.0, 0.9, 1.3, trim)
	var col := P.collider("House11", x, z, w, d, 9.4)
	col["stack"] = Vector3(x + 2.4, h + 1.85 + 0.14, z - 0.9)
	return col


## 12. Дом с эркером: 3 этажа, розово-бежевая штукатурка, рустованный низ,
## белые пояса, эркер на 2–3 этажах, серая вальмовая крыша.
static func _house_12(geo: Dictionary) -> Dictionary:
	var x := 170.2
	var z := 29.6
	var w := 12.0
	var d := 8.0
	var h := 9.6
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	P.base(geo, x, z, w, d, "plaster_rose", h, "stone_warm", 2.8)
	P.band(geo, trim, x, z, w, d, 3.00, 0.20)
	P.band(geo, trim, x, z, w, d, 6.35, 0.14)
	P.band(geo, trim, x, z, w, d, 9.38, 0.24)
	P.windows_at(geo, [x - 4.3, x - 2.0, x + 2.0, x + 4.3], 1.65, fz, front, 1.0, 1.5, trim)
	Kit.door_front(geo, x, fz, front, 1.2, 2.15, "door_brown", trim, true, true, true)
	P.bay(geo, x, 7.05, fz, front, 3.0, 4.3, 0.65, "plaster_rose", trim,
		[5.95, 8.35], [-0.62, 0.62], 0.9, 1.35)
	P.rows(geo, [x - 4.5, x + 4.5], [4.69], fz, front, 1.0, 1.6, trim)
	P.rows(geo, [x - 4.5, x + 4.5], [8.0], fz, front, 1.0, 1.5, trim)
	Kit.hip_roof(geo, "roof_slate", x, z, w, d, h, 1.9, 0.5)
	Kit.chimney(geo, x - 3.9, h, z - 1.1, 1.9, "brick_red")
	Kit.chimney(geo, x + 3.9, h, z - 1.1, 1.9, "brick_red")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 2.0, z + 2.0], 4.69, side, 0.9, 1.45, trim)
		P.side_windows(geo, x + side * w * 0.5, [z - 2.0, z + 2.0], 8.0, side, 0.9, 1.4, trim)
	P.rows(geo, [x - 4.2, x - 1.4, x + 1.4, x + 4.2], [4.69, 8.0], z - d * 0.5, -1.0, 0.9, 1.4, trim)
	return P.collider("House12", x, z, w, d, 12.4)
