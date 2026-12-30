extends RefCounted
## Дома города 11–15 (южный ряд, фасад на север; эскизы dev_tools/house_sketches/house_11..15.png).
## 11 Сторожка (132, 35), 12 Красный кирпичный дом (164, 34), 13 Зелёный дом с мансардой (198, 35),
## 14 Дом с верандой (232, 34), 15 Дом с аркой (270, 35).

const Kit := preload("res://world/city/house_kit.gd")
const P := preload("res://world/city/houses/house_parts.gd")


static func build(geo: Dictionary) -> Array:
	Kit.ensure_materials(geo)
	var out: Array = []
	out.append(_house_11(geo))
	out.append(_house_12(geo))
	out.append(_house_13(geo))
	out.append(_house_14(geo))
	out.append(_house_15(geo))
	return out


## 11. Сторожка: камень со светлыми углами, крутая крыша, одно окно со красной ставней.
static func _house_11(geo: Dictionary) -> Dictionary:
	var x := 132.0
	var z := 35.0
	var w := 5.6
	var d := 4.8
	var h := 2.7
	var rh := 2.4
	var front := 1.0
	var fz := z + front * d * 0.5
	P.base(geo, x, z, w, d, "stone", h)
	P.quoins(geo, x, z, w, d, h, "plaster_cream", 0.60, 0.46)
	Kit.gable_roof(geo, "roof_slate", x, z, w, d, h, rh)
	Kit.chimney(geo, x - 1.5, h + 0.42, z + 0.85, 1.9, "brick_red")
	Kit.door_front(geo, x + 1.25, fz, front, 0.95, 2.0, "wood", "wood_light", true, true)
	P.windows_at(geo, [x - 1.35], 1.7, fz, front, 0.82, 1.0, "wood_light", "shutter_red")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z], 1.7, side, 0.82, 1.0, "wood_light", "shutter_red")
	P.back_windows(geo, z, d, front, [x], 1.7, 0.82, 1.0, "wood_light")
	return P.collider("House11", x, z, w, d, h + rh + 0.7)


## 12. Красный кирпичный дом: белые наличники, центральная дверь с козырьком, две трубы.
static func _house_12(geo: Dictionary) -> Dictionary:
	var x := 164.0
	var z := 34.0
	var w := 7.8
	var d := 5.8
	var h := 5.6
	var rh := 2.2
	var front := 1.0
	var fz := z + front * d * 0.5
	P.base(geo, x, z, w, d, "brick_red", h)
	P.quoins(geo, x, z, w, d, h, "white_trim")
	Kit.gable_roof(geo, "roof_red", x, z, w, d, h, rh)
	Kit.chimney(geo, x - 2.5, h + 0.5, z + 0.9, 2.0, "brick_red")
	Kit.chimney(geo, x + 2.5, h + 0.5, z + 0.9, 2.0, "brick_red")
	Kit.door_front(geo, x, fz, front, 1.0, 2.05, "door_red", "white_trim", true, true)
	P.windows_at(geo, [x - 2.2, x + 2.2], 4.3, fz, front, 0.85, 1.25, "white_trim")
	P.windows_at(geo, [x - 2.2, x + 2.2], 1.78, fz, front, 0.85, 1.2, "white_trim", "", "glass", "flowers")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.3, z + 1.3], 4.3, side, 0.82, 1.05, "white_trim")
		P.side_windows(geo, x + side * w * 0.5, [z - 1.3, z + 1.3], 1.78, side, 0.82, 1.0, "white_trim")
	P.back_windows(geo, z, d, front, [x - 2.2, x + 2.2], 4.3, 0.85, 1.1, "white_trim")
	P.back_windows(geo, z, d, front, [x - 2.2, x + 2.2], 1.78, 0.85, 1.0, "white_trim")
	return P.collider("House12", x, z, w, d, h + rh + 0.8)


## 13. Зелёный дом с мансардой: шалфейная штукатурка, большой слуховой проём, крыльцо, цветы.
static func _house_13(geo: Dictionary) -> Dictionary:
	var x := 198.0
	var z := 35.0
	var w := 8.2
	var d := 5.6
	var h := 3.0
	var rh := 2.6
	var front := 1.0
	var fz := z + front * d * 0.5
	P.base(geo, x, z, w, d, "plaster_sage", h)
	Kit.gable_roof(geo, "roof_brown", x, z, w, d, h, rh)
	Kit.chimney(geo, x + 2.55, h + 0.45, z + 0.9, 1.85, "brick_red")
	P.dormer(geo, x, fz, front, h, rh, 0.95, "plaster_sage", "roof_brown", "cream")
	Kit.door_front(geo, x + 2.1, fz, front, 0.98, 2.02, "wood", "cream", false, true)
	Kit.porch(geo, x + 2.1, fz, front, 2.6, 1.35, "roof_brown", "wood_light", "wood_light", 2.45)
	P.windows_at(geo, [x - 2.55, x - 0.55], 1.75, fz, front, 0.85, 1.05, "cream", "", "glass", "flowers")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.1, z + 1.1], 1.75, side, 0.82, 1.0, "cream")
	P.back_windows(geo, z, d, front, [x - 1.86, x + 1.86], 1.75, 0.82, 1.0, "cream")
	return P.collider("House13", x, z, w, d, h + rh + 0.9)


## 14. Дом с верандой: медовое дерево, вальмовая крыша, крытая веранда на столбах.
static func _house_14(geo: Dictionary) -> Dictionary:
	var x := 232.0
	var z := 34.0
	var w := 8.6
	var d := 6.4
	var h := 3.2
	var rh := 2.6
	var front := 1.0
	var fz := z + front * d * 0.5
	P.base(geo, x, z, w, d, "timber_honey", h)
	P.logs(geo, "wood_dark", x, z, w, d, 0.78, h - 0.05, 0.34)
	Kit.hip_roof(geo, "roof_brown", x, z, w, d, h, rh, 0.5)
	Kit.chimney(geo, x - 2.6, h + 0.55, z + 0.9, 2.0, "brick_red")
	P.veranda(geo, x, fz, front, w - 0.3, x + 2.6, "roof_brown", "wood_light", "wood_light")
	Kit.door_front(geo, x + 2.6, fz, front, 0.95, 2.0, "wood", "wood_light", false, true)
	P.windows_at(geo, [x - 2.95, x - 0.85], 1.75, fz, front, 0.86, 1.1, "wood_light")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.3, z + 1.3], 1.75, side, 0.82, 1.0, "wood_light")
	P.back_windows(geo, z, d, front, [x - 1.86, x + 1.86], 1.75, 0.82, 1.0, "wood_light")
	return P.collider("House14", x, z, w, d, h + rh + 0.9)


## 15. Дом с аркой: длинный кремовый дом, арочный проезд в центре, двери по бокам.
static func _house_15(geo: Dictionary) -> Dictionary:
	var x := 270.0
	var z := 35.0
	var w := 11.0
	var d := 5.6
	var h := 4.6
	var rh := 2.2
	var front := 1.0
	var fz := z + front * d * 0.5
	P.base(geo, x, z, w, d, "plaster_cream", h)
	P.band(geo, "cream", x, z, w, d, 2.98, 0.14)
	Kit.gable_roof(geo, "roof_brown", x, z, w, d, h, rh)
	Kit.chimney(geo, x + 4.0, h + 0.5, z + 0.9, 1.9, "brick_red")
	# Арочный проезд в центре: тёмный проём с полукруглым верхом и каменным кольцом.
	var aw := 2.6
	var ah := 2.5
	var ar := aw * 0.5
	var ac_top := ah - ar
	Kit.cyl(geo, "stone", Vector3(x, ac_top, fz + front * 0.02), ar + 0.24, 0.12, Vector3(PI * 0.5, 0.0, 0.0), "cyl")
	Kit.cyl(geo, "roof_dark", Vector3(x, ac_top, fz + front * 0.07), ar, 0.12, Vector3(PI * 0.5, 0.0, 0.0), "cyl")
	Kit.box(geo, "roof_dark", Vector3(x, ac_top * 0.5, fz + front * 0.07), Vector3(aw, ac_top, 0.12))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, "stone", Vector3(x + side * (aw * 0.5 + 0.22), ac_top * 0.5, fz + front * 0.05),
			Vector3(0.46, ac_top, 0.20))
	Kit.box(geo, "stone", Vector3(x, ah + 0.16, fz + front * 0.09), Vector3(0.46, 0.46, 0.26))
	Kit.box(geo, "stone_dark", Vector3(x, 0.07, fz + front * 0.10), Vector3(aw, 0.12, 0.30))
	# Две двери по бокам арки.
	for dx: float in [-3.75, 3.75]:
		Kit.door_front(geo, x + dx, fz, front, 0.95, 2.0, "door_green", "cream", true, true)
	# Верхний этаж: 4 окна со ставнями.
	P.windows_at(geo, [x - 4.0, x - 1.35, x + 1.35, x + 4.0], 3.72, fz, front, 0.78, 1.05, "cream", "shutter_green")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.35, z + 1.35], 3.72, side, 0.82, 1.05, "cream", "shutter_green")
		P.side_windows(geo, x + side * w * 0.5, [z - 1.35, z + 1.35], 1.8, side, 0.82, 1.0, "cream", "shutter_green")
	P.back_windows(geo, z, d, front, [x - 4.4, x, x + 4.4], 3.72, 0.82, 1.05, "cream", "shutter_green")
	P.back_windows(geo, z, d, front, [x - 4.4, x, x + 4.4], 1.8, 0.82, 1.0, "cream", "shutter_green")
	return P.collider("House15", x, z, w, d, h + rh + 0.8)
