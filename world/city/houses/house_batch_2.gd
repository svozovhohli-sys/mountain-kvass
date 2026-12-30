extends RefCounted
## Дома города 06–10 (северный ряд, фасад на юг; эскизы dev_tools/house_sketches/house_06..10.png).
## 06 Дом с угловой башней (360, 80), 07 Рубленый дом (394, 79), 08 Дом с балконом (428, 80),
## 09 Каменный низ, деревянный верх (460, 80), 10 Привратная мастерская (494, 80).

const Kit := preload("res://world/city/house_kit.gd")
const P := preload("res://world/city/houses/house_parts.gd")


static func build(geo: Dictionary) -> Array:
	Kit.ensure_materials(geo)
	var out: Array = []
	out.append(_house_06(geo))
	out.append(_house_07(geo))
	out.append(_house_08(geo))
	out.append(_house_09(geo))
	out.append(_house_10(geo))
	return out


## 06. Дом с угловой башней: бурый кирпич, круглая башня с конической крышей, двойная дверь.
static func _house_06(geo: Dictionary) -> Dictionary:
	var x := 360.0
	var z := 80.0
	var w := 8.6
	var d := 6.4
	var h := 5.8
	var rh := 2.2
	var front := -1.0
	var fz := z + front * d * 0.5
	P.base(geo, x, z, w, d, "brick_brown", h)
	Kit.gable_roof(geo, "roof_red", x, z, w, d, h, rh)
	Kit.chimney(geo, x + 2.9, h + 0.5, z - 0.9, 2.2, "brick_red")
	# Угловая башня у левого переднего угла: каменный низ, кирпичный ствол, пояс, конус.
	var tx := x - w * 0.5 + 0.72
	var tz := z + front * (d * 0.5 - 0.25)
	var th := h + 1.0
	Kit.cyl(geo, "stone_dark", Vector3(tx, 0.21, tz), 1.06, 0.42, Vector3.ZERO, "cyl")
	Kit.cyl(geo, "brick_brown", Vector3(tx, 0.42 + (th - 0.42) * 0.5, tz), 1.0, th - 0.42, Vector3.ZERO, "cyl")
	Kit.cyl(geo, "cream", Vector3(tx, th - 0.08, tz), 1.10, 0.22, Vector3.ZERO, "cyl")
	Kit.cyl(geo, "roof_slate", Vector3(tx, th + 1.35, tz), 1.30, 2.7, Vector3.ZERO, "cone")
	Kit.ball(geo, "brass", Vector3(tx, th + 2.74, tz), Vector3(0.10, 0.10, 0.10))
	# Окна башни на фасад (чуть впереди ствола).
	Kit.window_front(geo, tx, h * 0.68, tz + front * 1.0, front, 0.58, 0.9, "cream")
	Kit.window_front(geo, tx, h * 0.32, tz + front * 1.0, front, 0.58, 0.9, "cream")
	# Фасад: два окна наверху, одно с цветами внизу, двойная дверь справа.
	P.windows_at(geo, [x - 1.3, x + 1.3], 4.3, fz, front, 0.88, 1.2, "cream")
	P.windows_at(geo, [x - 1.3], 1.75, fz, front, 0.88, 1.15, "cream", "", "glass", "flowers")
	Kit.door_front(geo, x + 2.3, fz, front, 1.75, 2.1, "wood_dark", "cream", true, true)
	Kit.box(geo, "wood_dark", Vector3(x + 2.3, 1.15, fz + front * 0.10), Vector3(0.05, 1.9, 0.04))
	for side: float in [-1.0, 1.0]:
		Kit.ball(geo, "brass", Vector3(x + 2.3 + side * 0.14, 1.1, fz + front * 0.11), Vector3(0.045, 0.045, 0.045))
	# Боковые и задние окна.
	P.side_windows(geo, x + w * 0.5, [z - 1.3, z + 1.3], 4.3, 1.0, 0.85, 1.1, "cream")
	P.side_windows(geo, x + w * 0.5, [z - 1.3, z + 1.3], 1.75, 1.0, 0.85, 1.0, "cream")
	P.side_windows(geo, x - w * 0.5, [z + 1.3], 4.3, -1.0, 0.85, 1.1, "cream")
	P.side_windows(geo, x - w * 0.5, [z + 1.3], 1.75, -1.0, 0.85, 1.0, "cream")
	P.back_windows(geo, z, d, front, [x - 1.75, x + 1.75], 4.3, 0.85, 1.1, "cream")
	P.back_windows(geo, z, d, front, [x - 1.75, x + 1.75], 1.75, 0.85, 1.0, "cream")
	return P.collider("House06", x, z, w, d, h + rh + 2.4)


## 07. Рубленый дом: медовые брёвна, резные подзоры, крыльцо, зелёная крыша.
static func _house_07(geo: Dictionary) -> Dictionary:
	var x := 394.0
	var z := 79.0
	var w := 8.0
	var d := 5.8
	var h := 3.2
	var rh := 2.3
	var front := -1.0
	var fz := z + front * d * 0.5
	P.base(geo, x, z, w, d, "timber_honey", h)
	P.logs(geo, "timber_dark", x, z, w, d, 0.78, h - 0.04, 0.34)
	Kit.gable_roof(geo, "roof_green", x, z, w, d, h, rh)
	Kit.chimney(geo, x - 2.4, h + 0.55, z + 0.9, 1.95, "brick_red")
	# Резные подзоры по скатам и розетка на фронтоне.
	var slope_len := sqrt(4.3 * 4.3 + rh * rh)
	var slope_ang := atan2(4.3, rh)
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, "wood_light",
			Vector3(x + side * 2.15, h + rh * 0.5, fz + front * 0.04),
			Vector3(0.17, slope_len, 0.12), Vector3(0.0, 0.0, side * slope_ang))
	Kit.ball(geo, "wood_light", Vector3(x, h + rh - 0.50, fz + front * 0.05), Vector3(0.20, 0.20, 0.09))
	Kit.box(geo, "wood_light", Vector3(x, h + rh * 0.92, fz + front * 0.03), Vector3(0.14, 0.55, 0.08))
	# Крыльцо справа, два окна с цветами слева.
	Kit.porch(geo, x + 2.55, fz, front, 2.7, 1.4, "roof_green", "wood_light", "wood_light", 2.45)
	Kit.door_front(geo, x + 2.55, fz, front, 0.95, 2.0, "wood", "wood_light", false, false)
	P.windows_at(geo, [x - 2.35, x - 0.45], 1.75, fz, front, 0.82, 1.0, "wood_light", "", "glass", "flowers")
	# Боковые и задние окна.
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 0.9, z + 0.9], 1.75, side, 0.82, 1.0, "wood_light")
	P.back_windows(geo, z, d, front, [x - 1.9, x + 1.9], 1.75, 0.82, 1.0, "wood_light")
	return P.collider("House07", x, z, w, d, h + rh + 0.8)


## 08. Дом с балконом: розовая штукатурка, кованый балкон, арочная дверь, слуховое окно.
static func _house_08(geo: Dictionary) -> Dictionary:
	var x := 428.0
	var z := 80.0
	var w := 8.2
	var d := 6.0
	var h := 5.8
	var rh := 2.2
	var front := -1.0
	var fz := z + front * d * 0.5
	P.base(geo, x, z, w, d, "plaster_rose", h)
	P.band(geo, "white_trim", x, z, w, d, 3.05, 0.14)
	Kit.gable_roof(geo, "roof_slate", x, z, w, d, h, rh)
	Kit.chimney(geo, x + 2.5, h + 0.5, z - 0.9, 2.0, "brick_red")
	Kit.balcony(geo, x, 3.02, fz, front, 5.0, 0.9, "iron", "wood")
	P.dormer(geo, x, fz, front, h, rh, 0.62, "plaster_rose", "roof_slate", "white_trim")
	# Верх: два окна со ставнями выше перил балкона; низ: два окна с цветами и арочная дверь.
	P.windows_at(geo, [x - 1.75, x + 1.75], 4.6, fz, front, 0.9, 1.2, "white_trim", "shutter_green")
	P.windows_at(geo, [x - 2.2, x - 0.25], 1.74, fz, front, 0.82, 1.0, "white_trim", "shutter_green", "glass", "flowers")
	Kit.door_front(geo, x + 2.1, fz, front, 1.0, 2.05, "door_blue", "white_trim", false, true, true)
	# Боковые и задние окна.
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.3, z + 1.3], 4.6, side, 0.85, 1.1, "white_trim", "shutter_green")
		P.side_windows(geo, x + side * w * 0.5, [z - 1.3, z + 1.3], 1.74, side, 0.85, 1.0, "white_trim", "shutter_green")
	P.back_windows(geo, z, d, front, [x - 1.85, x + 1.85], 4.6, 0.85, 1.1, "white_trim", "shutter_green")
	P.back_windows(geo, z, d, front, [x - 1.85, x + 1.85], 1.74, 0.85, 1.0, "white_trim", "shutter_green")
	return P.collider("House08", x, z, w, d, h + rh + 0.8)


## 09. Каменный низ, деревянный верх: арочные ворота в камне, тёмное дерево, малые окна.
static func _house_09(geo: Dictionary) -> Dictionary:
	var x := 460.0
	var z := 80.0
	var w := 7.6
	var d := 5.8
	var h := 5.4
	var rh := 2.2
	var front := -1.0
	var fz := z + front * d * 0.5
	var low_h := 2.55
	P.base(geo, x, z, w, d, "timber_dark", h, "stone", low_h)
	P.logs(geo, "wood_dark", x, z, w, d, 0.42 + low_h + 0.34, h - 0.06, 0.34)
	Kit.gable_roof(geo, "roof_brown", x, z, w, d, h, rh)
	Kit.chimney(geo, x - 2.2, h + 0.5, z + 0.9, 2.1, "brick_red")
	# Арочные ворота: каменное кольцо, тёмное полотно, доски и ручка.
	var gw := 3.0
	var gh := 2.5
	var arad := gw * 0.5
	var ac := gh - arad   # центр полукруга
	Kit.cyl(geo, "stone", Vector3(x, ac + 0.42, fz + front * 0.02), arad + 0.24, 0.10, Vector3(PI * 0.5, 0.0, 0.0), "cyl")
	Kit.cyl(geo, "wood_dark", Vector3(x, ac + 0.42, fz + front * 0.06), arad, 0.10, Vector3(PI * 0.5, 0.0, 0.0), "cyl")
	Kit.box(geo, "wood_dark", Vector3(x, 0.42 + ac * 0.5, fz + front * 0.06), Vector3(gw, ac, 0.10))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, "stone", Vector3(x + side * (gw * 0.5 + 0.17), 0.42 + ac * 0.5, fz + front * 0.04),
			Vector3(0.34, ac, 0.16))
	Kit.box(geo, "wood_light", Vector3(x, 0.42 + ac * 0.35, fz + front * 0.12), Vector3(gw - 0.2, 0.09, 0.04))
	Kit.box(geo, "wood_light", Vector3(x, 0.42 + ac * 0.85, fz + front * 0.12), Vector3(gw - 0.2, 0.09, 0.04))
	Kit.box(geo, "wood_dark", Vector3(x, 0.42 + ac * 0.6, fz + front * 0.12), Vector3(0.07, ac, 0.05))
	Kit.ball(geo, "brass", Vector3(x - 0.16, 0.42 + ac * 0.55, fz + front * 0.15), Vector3(0.06, 0.06, 0.05))
	Kit.box(geo, "stone", Vector3(x, 0.10, fz + front * 0.45), Vector3(gw + 0.7, 0.20, 0.7))
	# Маленькие окна верхнего этажа в деревянных наличниках.
	P.windows_at(geo, [x - 1.95, x + 1.95], 4.15, fz, front, 0.70, 0.80, "wood_light")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.2, z + 1.2], 4.15, side, 0.70, 0.80, "wood_light")
		P.side_windows(geo, x + side * w * 0.5, [z - 1.2, z + 1.2], 1.75, side, 0.80, 0.95, "wood_light")
	P.back_windows(geo, z, d, front, [x - 1.9, x + 1.9], 4.15, 0.70, 0.80, "wood_light")
	P.back_windows(geo, z, d, front, [x - 1.9, x + 1.9], 1.75, 0.80, 0.95, "wood_light")
	return P.collider("House09", x, z, w, d, h + rh + 0.8)


## 10. Привратная мастерская: красный кирпич, угловые камни, широкие ворота-амбар, фонарь.
static func _house_10(geo: Dictionary) -> Dictionary:
	var x := 494.0
	var z := 80.0
	var w := 7.0
	var d := 5.6
	var h := 4.6
	var rh := 2.2
	var front := -1.0
	var fz := z + front * d * 0.5
	P.base(geo, x, z, w, d, "brick_red", h)
	P.quoins(geo, x, z, w, d, h, "cream")
	Kit.gable_roof(geo, "roof_slate", x, z, w, d, h, rh)
	Kit.chimney(geo, x + 2.3, h + 0.5, z - 0.9, 2.0, "brick_red")
	# Ворота-амбар 3.6×3.0: тёмное полотно, светлые поперечины и диагонали, косяки, ручки.
	var bw := 3.6
	var bh := 3.0
	var by := 0.15
	var dmat := "wood_dark"
	var strap := "wood_light"
	Kit.box(geo, dmat, Vector3(x, by + bh * 0.5, fz + front * 0.05), Vector3(bw, bh, 0.12))
	for k: float in [0.22, 0.50, 0.78]:
		Kit.box(geo, strap, Vector3(x, by + bh * k, fz + front * 0.12), Vector3(bw - 0.08, 0.09, 0.04))
	Kit.box(geo, dmat, Vector3(x, by + bh * 0.5, fz + front * 0.13), Vector3(0.07, bh - 0.05, 0.05))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, strap, Vector3(x + side * bw * 0.25, by + bh * 0.62, fz + front * 0.125),
			Vector3(bw * 0.42, 0.09, 0.05), Vector3(0.0, 0.0, side * 0.50))
		Kit.box(geo, strap, Vector3(x + side * bw * 0.25, by + bh * 0.28, fz + front * 0.125),
			Vector3(bw * 0.42, 0.09, 0.05), Vector3(0.0, 0.0, -side * 0.50))
		Kit.box(geo, "cream", Vector3(x + side * (bw * 0.5 + 0.09), 0.15 + (bh + 0.24) * 0.5, fz + front * 0.06),
			Vector3(0.18, bh + 0.24, 0.22))
	Kit.box(geo, "cream", Vector3(x, 0.15 + bh + 0.11, fz + front * 0.06), Vector3(bw + 0.42, 0.18, 0.24))
	Kit.box(geo, "cream", Vector3(x, 0.15 + bh + 0.22, fz + front * 0.08), Vector3(bw + 0.56, 0.12, 0.30))
	Kit.ball(geo, "brass", Vector3(x - 0.10, by + bh * 0.48, fz + front * 0.17), Vector3(0.06, 0.06, 0.04))
	Kit.box(geo, "stone", Vector3(x, 0.09, fz + front * 0.42), Vector3(bw + 0.5, 0.18, 0.7))
	Kit.lantern(geo, x, 3.72, fz, front)
	# Боковые и задние окна.
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.3, z + 1.3], 2.7, side, 0.82, 1.0, "cream")
	P.back_windows(geo, z, d, front, [x - 1.9, x + 1.9], 2.3, 0.82, 1.0, "cream")
	return P.collider("House10", x, z, w, d, h + rh + 0.8)
