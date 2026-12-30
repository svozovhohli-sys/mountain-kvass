extends RefCounted
## Дома города 16–20 (южный ряд, фасад на север; эскизы dev_tools/house_sketches/house_16..20.png).
## 16 Розовый дом с эркером (352, 35), 17 Дом со ступенчатым фронтоном (386, 34),
## 18 Дом с наружной лестницей (420, 35), 19 Лавка с синим навесом (454, 34),
## 20 Угловой дом с башенкой (490, 35).

const Kit := preload("res://world/city/house_kit.gd")
const P := preload("res://world/city/houses/house_parts.gd")


static func build(geo: Dictionary) -> Array:
	Kit.ensure_materials(geo)
	var out: Array = []
	out.append(_house_16(geo))
	out.append(_house_17(geo))
	out.append(_house_18(geo))
	out.append(_house_19(geo))
	out.append(_house_20(geo))
	return out


## 16. Розовый дом с эркером: эркер на втором этаже, белый карниз, голубая дверь.
static func _house_16(geo: Dictionary) -> Dictionary:
	var x := 352.0
	var z := 35.0
	var w := 7.6
	var d := 5.8
	var h := 5.8
	var rh := 2.2
	var front := 1.0
	var fz := z + front * d * 0.5
	P.base(geo, x, z, w, d, "plaster_rose", h)
	P.band(geo, "white_trim", x, z, w, d, h - 0.20, 0.24)
	Kit.gable_roof(geo, "roof_slate", x, z, w, d, h, rh)
	Kit.chimney(geo, x - 2.3, h + 0.5, z + 0.9, 2.0, "brick_red")
	# Эркер: выступающий объём с окном, поясами, своей крышей и консолями.
	var bx := x - 0.55
	var by := 2.9
	var bw := 2.5
	var bh := 2.35
	var bz := fz + front * 0.40
	Kit.box(geo, "plaster_rose", Vector3(bx, by + bh * 0.5, bz), Vector3(bw, bh, 0.86))
	Kit.box(geo, "white_trim", Vector3(bx, by + 0.06, bz), Vector3(bw + 0.10, 0.16, 0.96))
	Kit.box(geo, "white_trim", Vector3(bx, by + bh - 0.06, bz), Vector3(bw + 0.10, 0.16, 0.96))
	Kit.window_front(geo, bx, by + bh * 0.5, bz + front * 0.43, front, 1.5, 1.25, "white_trim")
	Kit.prism(geo, "roof_slate", Vector3(bx, by + bh + 0.30, bz), Vector3(bw + 0.7, 0.56, 1.0))
	Kit.box(geo, "white_trim", Vector3(bx, by + bh + 0.04, bz + front * 0.48), Vector3(bw + 0.75, 0.07, 0.10))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, "plaster_rose", Vector3(bx + side * (bw * 0.5 - 0.12), by - 0.22, bz + front * 0.12),
			Vector3(0.20, 0.50, 0.30), Vector3(0.0, 0.0, -side * 0.45))
	P.windows_at(geo, [x - 2.75, x + 2.0], 4.5, fz, front, 0.76, 1.2, "white_trim")
	P.windows_at(geo, [x - 2.35, x - 0.35], 1.76, fz, front, 0.82, 1.0, "white_trim", "", "glass", "flowers")
	Kit.door_front(geo, x + 2.2, fz, front, 1.0, 2.05, "door_blue", "white_trim", true, true)
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.35, z + 1.35], 4.5, side, 0.82, 1.05, "white_trim")
		P.side_windows(geo, x + side * w * 0.5, [z - 1.35, z + 1.35], 1.76, side, 0.82, 1.0, "white_trim")
	P.back_windows(geo, z, d, front, [x - 1.86, x + 1.86], 4.5, 0.82, 1.05, "white_trim")
	P.back_windows(geo, z, d, front, [x - 1.86, x + 1.86], 1.76, 0.82, 1.0, "white_trim")
	return P.collider("House16", x, z, w, d, h + rh + 0.9)


## 17. Дом со ступенчатым фронтоном: красный кирпич, ступени-щипцы, кремовые пояса, узкие окна.
static func _house_17(geo: Dictionary) -> Dictionary:
	var x := 386.0
	var z := 34.0
	var w := 7.4
	var d := 5.6
	var h := 5.6
	var rh := 2.8
	var front := 1.0
	var fz := z + front * d * 0.5
	P.base(geo, x, z, w, d, "brick_red", h)
	P.band(geo, "cream", x, z, w, d, 0.42 + (h - 0.42) * 0.5 - 0.09, 0.18)
	P.band(geo, "cream", x, z, w, d, h - 0.20, 0.20)
	Kit.gable_roof(geo, "roof_dark", x, z, w, d, h, rh)
	Kit.chimney(geo, x + 2.2, h + 1.05, z + 0.9, 2.0, "brick_red")
	# Ступенчатые щипцы по бокам фронтона (спереди и сзади) + навершие.
	var steps := 5
	var step_h := rh / float(steps)
	var outer := w * 0.5 + 0.45
	for k in steps:
		var half_k := outer * (1.0 - 0.70 * float(k) / float(steps))
		var half_next := outer * (1.0 - 0.70 * float(k + 1) / float(steps))
		var strip := half_k - half_next
		if strip <= 0.04:
			continue
		var y_center := h + step_h * (float(k) + 0.5)
		for s: float in [-1.0, 1.0]:
			for fz_side: float in [fz - front * 0.16, z - front * (d * 0.5) + front * 0.16]:
				Kit.box(geo, "brick_red", Vector3(x + s * (half_next + strip * 0.5), y_center, fz_side),
					Vector3(strip, step_h, 0.42))
				Kit.box(geo, "roof_dark", Vector3(x + s * (half_next + strip * 0.5), y_center + step_h * 0.5 - 0.05, fz_side),
					Vector3(strip + 0.08, 0.11, 0.48))
	var top_half := outer * 0.30
	for fz_side: float in [fz - front * 0.16, z - front * (d * 0.5) + front * 0.16]:
		Kit.box(geo, "brick_red", Vector3(x, h + rh * 0.93, fz_side), Vector3(top_half * 2.0 + 0.25, rh * 0.14, 0.46))
		Kit.box(geo, "stone", Vector3(x, h + rh * 0.86 + 0.05, fz_side), Vector3(top_half * 2.0 + 0.25, 0.30, 0.52))
	# Дверь и узкие высокие окна.
	Kit.door_front(geo, x + 2.45, fz, front, 1.0, 2.05, "wood", "cream", true, true)
	P.windows_at(geo, [x - 1.5, x + 1.5], 4.35, fz, front, 0.62, 1.4, "cream")
	P.windows_at(geo, [x - 1.9, x + 0.3], 1.78, fz, front, 0.62, 1.4, "cream")
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.3, z + 1.3], 4.35, side, 0.72, 1.15, "cream")
		P.side_windows(geo, x + side * w * 0.5, [z - 1.3, z + 1.3], 1.78, side, 0.72, 1.10, "cream")
	P.back_windows(geo, z, d, front, [x - 1.6, x + 1.6], 4.35, 0.72, 1.3, "cream")
	P.back_windows(geo, z, d, front, [x - 1.6, x + 1.6], 1.78, 0.72, 1.2, "cream")
	return P.collider("House17", x, z, w, d, h + rh + 1.0)


## 18. Дом с наружной лестницей: каменный низ, деревянный верх, галерея и лестница на +X.
static func _house_18(geo: Dictionary) -> Dictionary:
	var x := 420.0
	var z := 35.0
	var w := 8.2
	var d := 6.0
	var h := 5.4
	var rh := 2.2
	var front := 1.0
	var fz := z + front * d * 0.5
	var low_h := 2.4
	P.base(geo, x, z, w, d, "timber_honey", h, "stone", low_h)
	P.logs(geo, "wood_dark", x, z, w, d, 0.42 + low_h + 0.34, h - 0.05, 0.34)
	Kit.gable_roof(geo, "roof_brown", x, z, w, d, h, rh)
	Kit.chimney(geo, x - 2.3, h + 0.5, z + 0.9, 2.0, "brick_red")
	Kit.door_front(geo, x + 2.0, fz, front, 0.95, 2.0, "wood", "wood_light", true, true)
	P.windows_at(geo, [x - 2.1, x + 1.8], 4.15, fz, front, 0.82, 1.1, "wood_light")
	P.windows_at(geo, [x - 2.3, x], 1.74, fz, front, 0.82, 1.0, "wood_light")
	# --- Наружная галерея и лестница на правой стене (+X) ---
	var wall_x := x + w * 0.5
	var floor_h := (h - 0.42) / 2.0
	var gy := 0.42 + floor_h            # уровень пола 2-го этажа (2.91)
	var gal_c := z + 0.4                # центр галереи по Z
	var gal_half := 1.56                # полуглубина галереи (3.12 м)
	var deck_out := 0.90                # вынос настила от стены
	var px := wall_x + deck_out * 0.5
	Kit.box(geo, "wood_light", Vector3(px, gy + 0.08, gal_c), Vector3(deck_out, 0.16, gal_half * 2.0))
	# Перила галереи по внешнему краю и с торцов.
	Kit.box(geo, "wood", Vector3(wall_x + deck_out - 0.04, gy + 0.98, gal_c), Vector3(0.06, 0.07, gal_half * 2.0))
	Kit.box(geo, "wood", Vector3(wall_x + deck_out - 0.04, gy + 0.56, gal_c), Vector3(0.04, 0.05, gal_half * 2.0))
	var rail_posts := 7
	for i in rail_posts:
		var rz := gal_c - gal_half + 0.04 + (gal_half * 2.0 - 0.08) * float(i) / float(rail_posts - 1)
		Kit.box(geo, "wood", Vector3(wall_x + deck_out - 0.04, gy + 0.55, rz), Vector3(0.055, 0.90, 0.055))
	for sz: float in [-1.0, 1.0]:
		Kit.box(geo, "wood", Vector3(px, gy + 0.98, gal_c + sz * (gal_half - 0.04)), Vector3(deck_out, 0.06, 0.06))
	Kit.box(geo, "wood_light", Vector3(wall_x + deck_out - 0.10, 1.45, gal_c - gal_half + 0.10),
		Vector3(0.15, gy - 0.10, 0.15))
	# Дверь с галереи на втором этаже.
	var door_z := gal_c - gal_half + 1.15
	Kit.box(geo, "wood", Vector3(wall_x + 0.05, gy + 0.16 + 0.97, door_z), Vector3(0.10, 1.95, 0.85))
	Kit.box(geo, "wood_light", Vector3(wall_x + 0.07, gy + 0.16 + 0.97, door_z - 0.50), Vector3(0.16, 2.12, 0.13))
	Kit.box(geo, "wood_light", Vector3(wall_x + 0.07, gy + 0.16 + 0.97, door_z + 0.50), Vector3(0.16, 2.12, 0.13))
	Kit.box(geo, "wood_light", Vector3(wall_x + 0.07, gy + 0.16 + 2.04, door_z), Vector3(0.16, 0.13, 1.13))
	Kit.box(geo, "wood_dark", Vector3(wall_x + 0.11, gy + 1.25, door_z), Vector3(0.04, 0.48, 0.55))
	Kit.ball(geo, "brass", Vector3(wall_x + 0.13, gy + 1.14, door_z + 0.28), Vector3(0.04, 0.045, 0.045))
	# Лестничный марш от галереи вниз (в сторону z = 32.36).
	var z_top := gal_c - gal_half              # 34.4
	var z_bot := z_top - 2.04                   # 32.36
	var y_top := gy + 0.10
	var y_bot := 0.24
	var run := z_top - z_bot
	var rise := y_top - y_bot
	var flight_len := sqrt(run * run + rise * rise)
	var tilt := atan2(rise, run)
	var mid := Vector3(wall_x + 0.50, (y_top + y_bot) * 0.5 - 0.06, (z_top + z_bot) * 0.5)
	Kit.box(geo, "wood_light", mid, Vector3(0.95, 0.10, flight_len + 0.25), Vector3(tilt, 0.0, 0.0))
	Kit.box(geo, "wood", mid + Vector3(0.44, 0.0, 0.0), Vector3(0.06, 0.08, flight_len + 0.20), Vector3(tilt, 0.0, 0.0))
	# Ступени.
	for i in 8:
		var t := (float(i) + 0.5) / 8.0
		var sy := y_top - rise * t
		var sz := z_top - run * t
		Kit.box(geo, "wood_light", Vector3(wall_x + 0.50, sy + 0.03, sz), Vector3(0.90, 0.07, 0.30))
	# Перила лестницы (стойки + поручень).
	for i in 5:
		var t := float(i) / 4.0
		var sy := y_top - rise * t
		var sz := z_top - run * t
		Kit.box(geo, "wood", Vector3(wall_x + 0.92, sy + 0.48, sz), Vector3(0.05, 0.92, 0.05))
	Kit.box(geo, "wood", Vector3(wall_x + 0.92, (y_top + y_bot) * 0.5 + 0.92, (z_top + z_bot) * 0.5),
		Vector3(0.06, 0.07, flight_len + 0.10), Vector3(tilt, 0.0, 0.0))
	# Окно второго этажа на правой стене (левее галереи) + окна на левой и задней стенах.
	P.side_windows(geo, wall_x, [z - 1.75], 4.15, 1.0, 0.78, 1.05, "wood_light")
	for rows_y: float in [4.15, 1.74]:
		P.side_windows(geo, x - w * 0.5, [z - 1.3, z + 1.3], rows_y, -1.0, 0.82, 1.0, "wood_light")
	P.back_windows(geo, z, d, front, [x - 1.9, x + 1.9], 4.15, 0.82, 1.05, "wood_light")
	P.back_windows(geo, z, d, front, [x - 1.9, x + 1.9], 1.74, 0.82, 1.0, "wood_light")
	return P.collider("House18", x, z, w, d, h + rh + 1.2)


## 19. Лавка с синим навесом: кремовые стены с кирпичными пилонами, витрина, вывеска.
static func _house_19(geo: Dictionary) -> Dictionary:
	var x := 454.0
	var z := 34.0
	var w := 7.4
	var d := 5.6
	var h := 3.0
	var rh := 2.1
	var front := 1.0
	var fz := z + front * d * 0.5
	P.base(geo, x, z, w, d, "plaster_cream", h)
	# Кирпичные пилоны по краям фасада.
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, "brick_red", Vector3(x + side * (w * 0.5 - 0.34), 0.42 + (h - 0.42) * 0.5, fz + front * 0.03),
			Vector3(0.68, h - 0.42, 0.14))
	Kit.gable_roof(geo, "roof_slate", x, z, w, d, h, rh)
	Kit.chimney(geo, x + 2.2, h + 0.45, z + 0.9, 1.85, "brick_red")
	# Витрина с тёплым светом, прилавок-подоконник и синий полосатый навес.
	Kit.window_front(geo, x - 0.85, 1.78, fz, front, 2.9, 1.5, "cream", "", "glass_warm")
	Kit.box(geo, "wood_light", Vector3(x - 0.85, 0.98, fz + front * 0.15), Vector3(3.25, 0.10, 0.38))
	Kit.box(geo, "wood", Vector3(x - 0.85, 0.90, fz + front * 0.15), Vector3(0.14, 0.55, 0.26))
	Kit.awning(geo, x - 0.85, 2.78, fz, front, 3.7, "awning_blue", 6, 0.95)
	Kit.door_front(geo, x + 2.3, fz, front, 0.98, 2.05, "door_brown", "cream", true, true)
	# Кронштейн-вывеска у правого угла.
	Kit.box(geo, "metal", Vector3(x + w * 0.5 + 0.30, 2.62, fz + front * 0.22), Vector3(0.95, 0.06, 0.06))
	Kit.box(geo, "metal", Vector3(x + w * 0.5 + 0.48, 2.42, fz + front * 0.22), Vector3(0.05, 0.36, 0.05))
	Kit.box(geo, "brass", Vector3(x + w * 0.5 + 0.50, 2.06, fz + front * 0.22), Vector3(0.52, 0.62, 0.07))
	Kit.ball(geo, "cream", Vector3(x + w * 0.5 + 0.50, 2.06, fz + front * 0.26), Vector3(0.15, 0.15, 0.04))
	# Боковые и задние окна со ставнями.
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.1, z + 1.1], 1.78, side, 0.82, 1.0, "cream", "shutter_blue")
	P.back_windows(geo, z, d, front, [x - 1.6, x + 1.6], 1.78, 0.82, 1.0, "cream", "shutter_blue")
	return P.collider("House19", x, z, w, d, h + rh + 0.8)


## 20. Угловой дом с башенкой: тёплый камень, вальмовая крыша, башенка с часами.
static func _house_20(geo: Dictionary) -> Dictionary:
	var x := 490.0
	var z := 35.0
	var w := 8.0
	var d := 6.2
	var h := 5.8
	var rh := 2.6
	var front := 1.0
	var fz := z + front * d * 0.5
	P.base(geo, x, z, w, d, "stone_warm", h)
	Kit.hip_roof(geo, "roof_red", x, z, w, d, h, rh, 0.5)
	Kit.chimney(geo, x + 2.65, h + 1.05, z + 0.9, 1.95, "brick_red")
	# Башенка на крыше: квадратный объём, пояс, шатровая крыша, часы на обе стороны.
	var ty := h + rh * 0.42
	var th := 1.7
	Kit.box(geo, "stone_warm", Vector3(x, ty + th * 0.5, z), Vector3(1.5, th, 1.5))
	Kit.box(geo, "cream", Vector3(x, ty + th - 0.06, z), Vector3(1.72, 0.16, 1.72))
	Kit.cone(geo, "roof_red", Vector3(x, ty + th + 0.62, z), 1.10, 1.24)
	Kit.ball(geo, "brass", Vector3(x, ty + th + 1.28, z), Vector3(0.07, 0.07, 0.07))
	var cy := ty + th * 0.52
	for sign_z: float in [1.0, -1.0]:
		var cz := z + sign_z * 0.78
		Kit.cyl(geo, "cream", Vector3(x, cy, cz), 0.46, 0.08, Vector3(PI * 0.5, 0.0, 0.0), "cyl")
		Kit.box(geo, "wood_dark", Vector3(x, cy + 0.12, cz + sign_z * 0.05), Vector3(0.05, 0.34, 0.03))
		Kit.box(geo, "wood_dark", Vector3(x + 0.11, cy + 0.06, cz + sign_z * 0.05), Vector3(0.24, 0.05, 0.03),
			Vector3(0.0, 0.0, 0.45))
	# Окна и арочная дверь.
	P.windows_at(geo, [x - 2.1, x + 2.1], 4.25, fz, front, 0.85, 1.2, "cream", "shutter_green")
	P.windows_at(geo, [x - 2.2, x], 1.78, fz, front, 0.82, 1.05, "cream", "shutter_green", "glass", "flowers")
	Kit.door_front(geo, x + 2.25, fz, front, 1.0, 2.05, "door_red", "cream", true, true, true)
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.45, z + 1.45], 4.25, side, 0.82, 1.1, "cream", "shutter_green")
		P.side_windows(geo, x + side * w * 0.5, [z - 1.45, z + 1.45], 1.78, side, 0.82, 1.0, "cream", "shutter_green")
	P.back_windows(geo, z, d, front, [x - 1.8, x + 1.8], 4.25, 0.82, 1.1, "cream", "shutter_green")
	P.back_windows(geo, z, d, front, [x - 1.8, x + 1.8], 1.78, 0.82, 1.0, "cream", "shutter_green")
	return P.collider("House20", x, z, w, d, h + rh + 2.2)
