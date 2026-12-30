extends RefCounted
## Дома города 05–08 (05–07 — северный ряд, фасад на юг; 08 — юго-восточный
## угол у парковки, фасад на север; прототипы — центр Пскова).
## Слоты: 05 Жилой дом на Некрасова (193.7, 74.9), 06 Дом на проспекте (207.3, 75.4),
## 07 Доходный дом (222.0, 75.6), 08 Угловой дом (310.0, 44.2).

const Kit := preload("res://world/city/house_kit.gd")
const P := preload("res://world/city/houses/house_parts.gd")


static func build(geo: Dictionary) -> Array:
	Kit.ensure_materials(geo)
	var out: Array = []
	out.append(_house_05(geo))
	out.append(_house_06(geo))
	out.append(_house_07(geo))
	out.append(_house_08(geo))
	return out


## 05. Жилой дом на Некрасова: 2 этажа, жёлтая штукатурка, белые наличники,
## зелёные ставни, крыльцо под зелёной крышей, зелёная двускатная крыша.
static func _house_05(geo: Dictionary) -> Dictionary:
	var x := 193.7
	var z := 74.9
	var w := 10.2
	var d := 7.0
	var h := 6.8
	var front := -1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	P.base(geo, x, z, w, d, "plaster_ochre", h)
	P.band(geo, trim, x, z, w, d, 3.30, 0.16)
	P.band(geo, trim, x, z, w, d, 6.55, 0.20)
	P.windows_at(geo, [x - 3.4, x + 1.4, x + 3.6], 1.75, fz, front, 0.95, 1.35, trim, "shutter_green")
	Kit.porch(geo, x - 1.5, fz, front, 2.7, 1.15, "roof_green", "wood_light", "wood_light", 2.35)
	Kit.door_front(geo, x - 1.5, fz, front, 1.0, 2.0, "door_green", trim, false, false, false)
	P.rows(geo, [x - 3.4, x, x + 3.4], [4.95], fz, front, 1.0, 1.4, trim, "shutter_green")
	P.gable_x_roof(geo, "roof_green", "plaster_ochre", x, z, w, d, h, 2.2, 0.45)
	Kit.chimney(geo, x + 2.6, h, z + 1.0, 1.8, "brick_red")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z], 1.75, side, 0.85, 1.25, trim)
		P.side_windows(geo, x + side * w * 0.5, [z], 4.95, side, 0.85, 1.25, trim)
	P.rows(geo, [x - 3.2, x, x + 3.2], [1.75, 4.95], z + d * 0.5, 1.0, 0.9, 1.3, trim)
	var col := P.collider("House05", x, z, w, d, 9.8)
	col["stack"] = Vector3(x + 2.6, h + 1.8 + 0.14, z + 1.0)
	return col


## 06. Дом на проспекте (Октябрьский пр., 4): 3 этажа, кремовая штукатурка,
## белые тяги, балкон на 2 этаже с тёплым окном-дверью, серая вальмовая крыша.
static func _house_06(geo: Dictionary) -> Dictionary:
	var x := 207.3
	var z := 75.4
	var w := 11.0
	var d := 8.0
	var h := 10.0
	var front := -1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	P.base(geo, x, z, w, d, "plaster_cream", h)
	P.band(geo, trim, x, z, w, d, 3.45, 0.18)
	P.band(geo, trim, x, z, w, d, 6.75, 0.14)
	P.band(geo, trim, x, z, w, d, 9.78, 0.24)
	P.windows_at(geo, [x - 3.8, x + 3.8], 1.75, fz, front, 1.1, 1.6, trim)
	Kit.door_front(geo, x - 0.3, fz, front, 1.25, 2.2, "door_brown", trim, true, true, true)
	P.windows_at(geo, [x - 3.6, x + 3.6], 4.75, fz, front, 1.0, 1.75, trim)
	P.windows_at(geo, [x], 5.0, fz, front, 1.0, 1.9, trim, "", "glass_warm")
	Kit.balcony(geo, x, 3.95, fz, front, 2.6, 0.85, "iron", "wood")
	P.rows(geo, [x - 3.6, x, x + 3.6], [7.95], fz, front, 1.0, 1.5, trim)
	Kit.hip_roof(geo, "roof_slate", x, z, w, d, h, 1.8, 0.5)
	Kit.chimney(geo, x - 3.6, h, z + 1.0, 1.8, "brick_red")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.8, z + 1.8], 4.75, side, 0.9, 1.45, trim)
		P.side_windows(geo, x + side * w * 0.5, [z - 1.8, z + 1.8], 7.95, side, 0.9, 1.4, trim)
	P.rows(geo, [x - 3.5, x, x + 3.5], [4.75, 7.95], z + d * 0.5, 1.0, 0.9, 1.4, trim)
	return P.collider("House06", x, z, w, d, 13.0)


## 07. Доходный дом (Октябрьский пр., 10): 4 этажа, жёлтая штукатурка,
## рустованный низ, белые пояса, арочная дверь, серая вальмовая крыша.
static func _house_07(geo: Dictionary) -> Dictionary:
	var x := 222.0
	var z := 75.6
	var w := 12.0
	var d := 8.4
	var h := 12.6
	var front := -1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	P.base(geo, x, z, w, d, "plaster_ochre", h, "stone_warm", 2.9)
	P.band(geo, trim, x, z, w, d, 3.20, 0.22)
	P.band(geo, trim, x, z, w, d, 6.15, 0.14)
	P.band(geo, trim, x, z, w, d, 9.15, 0.14)
	P.band(geo, trim, x, z, w, d, 12.30, 0.26)
	P.windows_at(geo, [x - 4.6, x - 2.4, x + 2.4, x + 4.6], 1.7, fz, front, 1.05, 1.55, trim)
	Kit.door_front(geo, x, fz, front, 1.3, 2.2, "door_brown", trim, true, true, true)
	var xs2 := [x - 4.6, x - 1.55, x + 1.55, x + 4.6]
	P.rows(geo, xs2, [4.65], fz, front, 1.0, 1.7, trim)
	P.rows(geo, xs2, [7.65], fz, front, 1.0, 1.6, trim)
	P.rows(geo, [x - 4.6, x - 2.3, x, x + 2.3, x + 4.6], [10.55], fz, front, 0.85, 1.35, trim)
	Kit.hip_roof(geo, "roof_slate", x, z, w, d, h, 1.9, 0.5)
	Kit.chimney(geo, x - 3.8, h, z + 1.2, 1.8, "brick_red")
	Kit.chimney(geo, x + 3.8, h, z + 1.2, 1.8, "brick_red")
	for side: float in [-1.0, 1.0]:
		for y: float in [4.65, 7.65, 10.55]:
			P.side_windows(geo, x + side * w * 0.5, [z - 2.2, z, z + 2.2], y, side, 0.9, 1.45, trim)
	P.rows(geo, [x - 4.2, x - 1.4, x + 1.4, x + 4.2], [4.65, 7.65, 10.55], z + d * 0.5, 1.0,
		0.9, 1.4, trim)
	return P.collider("House07", x, z, w, d, 15.2)


## 08. Угловой дом (юго-восток, у парковки): 3 этажа, жёлтая штукатурка,
## белые пилястры, арочная дверь, зелёная вальмовая крыша.
static func _house_08(geo: Dictionary) -> Dictionary:
	var x := 310.0
	var z := 44.2
	var w := 11.0
	var d := 8.4
	var h := 10.4
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	P.base(geo, x, z, w, d, "plaster_ochre", h)
	P.band(geo, trim, x, z, w, d, 3.55, 0.20)
	P.band(geo, trim, x, z, w, d, 6.95, 0.14)
	P.band(geo, trim, x, z, w, d, 10.18, 0.26)
	# Пилястры вынесены за наличники окон 2–3 этажей (раньше срезали край стекла).
	P.pilasters(geo, [x - 5.15, x - 2.55, x + 2.55, x + 5.15], 3.65, 10.05, fz, front, trim, 0.32, 0.10)
	P.windows_at(geo, [x - 4.1, x - 1.9, x + 1.9, x + 4.1], 1.75, fz, front, 1.0, 1.65, trim)
	Kit.door_front(geo, x, fz, front, 1.25, 2.2, "door_brown", trim, true, true, true)
	var xs := [x - 4.0, x - 1.35, x + 1.35, x + 4.0]
	P.rows(geo, xs, [4.95], fz, front, 0.98, 1.7, trim)
	P.rows(geo, xs, [8.15], fz, front, 0.98, 1.5, trim)
	Kit.hip_roof(geo, "roof_green", x, z, w, d, h, 2.0, 0.5)
	Kit.chimney(geo, x - 3.5, h, z - 1.2, 1.8, "brick_red")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 2.0, z + 2.0], 4.95, side, 0.9, 1.45, trim)
		P.side_windows(geo, x + side * w * 0.5, [z - 2.0, z + 2.0], 8.15, side, 0.9, 1.4, trim)
	P.rows(geo, [x - 3.8, x, x + 3.8], [4.95, 8.15], z - d * 0.5, -1.0, 0.9, 1.4, trim)
	return P.collider("House08", x, z, w, d, 13.2)
