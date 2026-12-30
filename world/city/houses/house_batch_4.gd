extends RefCounted
## Дома города 13–17 (13–16 — южный ряд за ПсковГУ, 17 — юго-восточный угол
## у парковки; прототипы — центр Пскова).
## Слоты: 13 Белый дом (184.7, 29.8), 14 Доходный дом (241.0, 29.6),
## 15 Дом с зелёной крышей (255.3, 30.1), 16 Кирпичный дом (268.5, 29.7),
## 17 Красный кирпичный (323.35, 44.4).
## Нижние этажи — жилые: без витрин, вывесок и навесов.

const Kit := preload("res://world/city/house_kit.gd")
const P := preload("res://world/city/houses/house_parts.gd")


static func build(geo: Dictionary) -> Array:
	Kit.ensure_materials(geo)
	var out: Array = []
	out.append(_house_13(geo))
	out.append(_house_14(geo))
	out.append(_house_15(geo))
	out.append(_house_16(geo))
	out.append(_house_17(geo))
	return out


## 13. Белый дом: 3 этажа, светлая штукатурка, рустованный низ, белые пояса,
## балкон на 2 этаже с тёплым окном-дверью, серая вальмовая крыша.
static func _house_13(geo: Dictionary) -> Dictionary:
	var x := 184.7
	var z := 29.8
	var w := 11.0
	var d := 7.6
	var h := 9.8
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	P.base(geo, x, z, w, d, "cream", h, "stone", 2.6)
	P.band(geo, trim, x, z, w, d, 3.05, 0.20)
	P.band(geo, trim, x, z, w, d, 6.40, 0.14)
	P.band(geo, trim, x, z, w, d, 9.58, 0.24)
	P.windows_at(geo, [x - 3.9, x - 1.6, x + 1.6, x + 3.9], 1.65, fz, front, 0.95, 1.5, trim)
	Kit.door_front(geo, x, fz, front, 1.2, 2.15, "door_brown", trim, true, true, false)
	P.windows_at(geo, [x - 3.7, x + 3.7], 5.25, fz, front, 1.0, 1.75, trim)
	P.windows_at(geo, [x], 5.25, fz, front, 1.0, 2.05, trim, "", "glass_warm")
	Kit.balcony(geo, x, 4.45, fz, front, 2.7, 0.85, "iron", "wood")
	P.rows(geo, [x - 3.7, x, x + 3.7], [8.2], fz, front, 0.95, 1.45, trim)
	Kit.hip_roof(geo, "roof_slate", x, z, w, d, h, 1.8, 0.5)
	Kit.chimney(geo, x - 3.6, h, z - 1.0, 1.8, "brick_red")
	Kit.chimney(geo, x + 3.5, h, z - 1.0, 1.8, "brick_red")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.6, z + 1.6], 5.25, side, 0.9, 1.45, trim)
		P.side_windows(geo, x + side * w * 0.5, [z - 1.6, z + 1.6], 8.2, side, 0.9, 1.4, trim)
	P.rows(geo, [x - 3.6, x, x + 3.6], [5.25, 8.2], z - d * 0.5, -1.0, 0.9, 1.4, trim)
	return P.collider("House13", x, z, w, d, 12.8)


## 14. Доходный дом за ПсковГУ: 3 этажа, охра, рустованный низ, смещённый
## эркер на 2–3 этажах, белый декор, серая вальмовая крыша.
static func _house_14(geo: Dictionary) -> Dictionary:
	var x := 241.0
	var z := 29.6
	var w := 12.0
	var d := 8.0
	var h := 9.8
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	P.base(geo, x, z, w, d, "plaster_ochre", h, "stone_warm", 2.7)
	P.band(geo, trim, x, z, w, d, 3.05, 0.20)
	P.band(geo, trim, x, z, w, d, 6.40, 0.14)
	P.band(geo, trim, x, z, w, d, 9.58, 0.24)
	P.windows_at(geo, [x - 4.4, x - 2.1, x + 2.1, x + 4.4], 1.65, fz, front, 1.0, 1.5, trim)
	Kit.door_front(geo, x, fz, front, 1.2, 2.15, "door_brown", trim, true, true, true)
	P.bay(geo, x - 2.9, 7.15, fz, front, 2.2, 4.0, 0.6, "plaster_cream", trim,
		[5.95, 8.3], [0.0], 1.35, 1.35)
	P.rows(geo, [x - 0.8, x + 1.6, x + 4.2], [5.55], fz, front, 1.0, 1.65, trim)
	P.rows(geo, [x - 0.8, x + 1.6, x + 4.2], [8.0], fz, front, 1.0, 1.5, trim)
	Kit.hip_roof(geo, "roof_slate", x, z, w, d, h, 1.9, 0.5)
	Kit.chimney(geo, x + 4.0, h, z - 1.0, 1.8, "brick_red")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 2.0, z + 2.0], 5.55, side, 0.9, 1.45, trim)
		P.side_windows(geo, x + side * w * 0.5, [z - 2.0, z + 2.0], 8.0, side, 0.9, 1.4, trim)
	P.rows(geo, [x - 4.2, x - 1.4, x + 1.4, x + 4.2], [5.55, 8.0], z - d * 0.5, -1.0, 0.9, 1.4, trim)
	return P.collider("House14", x, z, w, d, 12.8)


## 15. Дом с зелёной крышей: 2 этажа, кремовая штукатурка, белые пояса,
## крыльцо под зелёной крышей, окна с цветами.
static func _house_15(geo: Dictionary) -> Dictionary:
	var x := 255.3
	var z := 30.1
	var w := 10.5
	var d := 7.4
	var h := 6.6
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	P.base(geo, x, z, w, d, "plaster_cream", h)
	P.band(geo, trim, x, z, w, d, 3.25, 0.16)
	P.band(geo, trim, x, z, w, d, 6.42, 0.20)
	P.windows_at(geo, [x - 3.7, x + 1.0, x + 3.7], 1.7, fz, front, 0.9, 1.35, trim, "", "glass", "flowers")
	Kit.porch(geo, x - 1.2, fz, front, 2.5, 1.1, "roof_green", "wood_light", "wood_light", 2.3)
	Kit.door_front(geo, x - 1.2, fz, front, 1.0, 2.0, "door_green", trim, false, false, false)
	P.rows(geo, [x - 3.6, x, x + 3.6], [4.8], fz, front, 0.95, 1.35, trim)
	P.gable_x_roof(geo, "roof_green", "plaster_cream", x, z, w, d, h, 2.1, 0.45)
	Kit.chimney(geo, x - 2.8, h, z - 0.9, 1.8, "brick_red")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z], 1.7, side, 0.85, 1.25, trim)
		P.side_windows(geo, x + side * w * 0.5, [z], 4.8, side, 0.85, 1.25, trim)
	P.rows(geo, [x - 3.4, x, x + 3.4], [1.7, 4.8], z - d * 0.5, -1.0, 0.9, 1.3, trim)
	var col := P.collider("House15", x, z, w, d, 9.2)
	col["stack"] = Vector3(x - 2.8, h + 1.8 + 0.14, z - 0.9)
	return col


## 16. Кирпичный дом: 3 этажа, охристо-красный кирпич, тёмный каменный низ,
## светлые наличники, арочная дверь, бурая вальмовая крыша.
static func _house_16(geo: Dictionary) -> Dictionary:
	var x := 268.5
	var z := 29.7
	var w := 10.0
	var d := 7.8
	var h := 9.8
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := "cream"
	P.base(geo, x, z, w, d, "brick_ochre", h, "stone_dark", 2.6)
	P.band(geo, trim, x, z, w, d, 3.12, 0.20)
	P.band(geo, trim, x, z, w, d, 6.45, 0.14)
	P.band(geo, trim, x, z, w, d, 9.58, 0.24)
	P.windows_at(geo, [x - 3.5, x - 1.5, x + 3.5], 1.65, fz, front, 0.95, 1.5, trim)
	Kit.door_front(geo, x + 1.0, fz, front, 1.0, 2.05, "door_brown", trim, true, true, true)
	P.rows(geo, [x - 3.5, x, x + 3.5], [5.15], fz, front, 0.95, 1.65, trim)
	P.rows(geo, [x - 3.5, x, x + 3.5], [8.1], fz, front, 0.95, 1.5, trim)
	Kit.hip_roof(geo, "roof_brown", x, z, w, d, h, 2.0, 0.5)
	Kit.chimney(geo, x + 2.8, h, z - 1.0, 1.8, "brick_red")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.8, z + 1.8], 5.15, side, 0.9, 1.45, trim)
		P.side_windows(geo, x + side * w * 0.5, [z - 1.8, z + 1.8], 8.1, side, 0.9, 1.4, trim)
	P.rows(geo, [x - 3.4, x, x + 3.4], [5.15, 8.1], z - d * 0.5, -1.0, 0.9, 1.4, trim)
	return P.collider("House16", x, z, w, d, 12.6)


## 17. Красный кирпичный (юго-восток, у парковки): 3 этажа, красный кирпич,
## тёмный каменный низ, белые наличники и пояса, арочная дверь, серая крыша.
static func _house_17(geo: Dictionary) -> Dictionary:
	var x := 323.35
	var z := 44.4
	var w := 10.5
	var d := 8.0
	var h := 10.2
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	P.base(geo, x, z, w, d, "brick_red", h, "stone_dark", 2.7)
	P.band(geo, trim, x, z, w, d, 3.22, 0.20)
	P.band(geo, trim, x, z, w, d, 6.45, 0.14)
	P.band(geo, trim, x, z, w, d, 9.96, 0.26)
	P.windows_at(geo, [x - 3.9, x - 1.5, x + 1.5, x + 3.9], 1.65, fz, front, 1.0, 1.55, trim)
	Kit.door_front(geo, x, fz, front, 1.2, 2.15, "door_brown", trim, true, true, true)
	var xs := [x - 3.9, x - 1.3, x + 1.3, x + 3.9]
	P.rows(geo, xs, [5.2], fz, front, 0.95, 1.65, trim)
	P.rows(geo, xs, [8.2], fz, front, 0.95, 1.5, trim)
	Kit.hip_roof(geo, "roof_slate", x, z, w, d, h, 2.0, 0.5)
	Kit.chimney(geo, x - 3.2, h, z - 1.1, 1.9, "brick_red")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.9, z + 1.9], 5.2, side, 0.9, 1.45, trim)
		P.side_windows(geo, x + side * w * 0.5, [z - 1.9, z + 1.9], 8.2, side, 0.9, 1.4, trim)
	P.rows(geo, [x - 3.6, x, x + 3.6], [5.2, 8.2], z - d * 0.5, -1.0, 0.9, 1.4, trim)
	return P.collider("House17", x, z, w, d, 13.0)
