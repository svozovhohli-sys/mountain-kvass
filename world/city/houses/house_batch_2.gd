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
	# Две трубы по диагонали у конька (выше конька h+2.2): ствол, светлая шапка и дымник.
	for off: Vector2 in [Vector2(-2.8, -0.9), Vector2(2.8, 0.9)]:
		Kit.chimney(geo, x + off.x, h, z + off.y, 2.6, "brick_red")
		Kit.box(geo, trim, Vector3(x + off.x, h + 2.72, z + off.y), Vector3(0.80, 0.10, 0.80))
		Kit.box(geo, "stone_warm", Vector3(x + off.x, h + 2.91, z + off.y), Vector3(0.38, 0.28, 0.38))
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z], 1.75, side, 0.85, 1.25, trim)
		P.side_windows(geo, x + side * w * 0.5, [z], 4.95, side, 0.85, 1.25, trim)
	P.rows(geo, [x - 3.2, x, x + 3.2], [1.75, 4.95], z + d * 0.5, 1.0, 0.9, 1.3, trim)
	var col := P.collider("House05", x, z, w, d, 9.8)
	col["stack"] = Vector3(x - 2.8, h + 2.6 + 0.14, z - 0.9)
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
	# Две трубы по диагонали на уличном и дворовом скатах: ствол, белая шапка и дымник.
	for off: Vector2 in [Vector2(-3.6, -1.0), Vector2(3.6, 1.0)]:
		Kit.chimney(geo, x + off.x, h, z + off.y, 2.2, "brick_red")
		Kit.box(geo, trim, Vector3(x + off.x, h + 2.32, z + off.y), Vector3(0.80, 0.10, 0.80))
		Kit.box(geo, "stone_warm", Vector3(x + off.x, h + 2.51, z + off.y), Vector3(0.38, 0.28, 0.38))
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.8, z + 1.8], 4.75, side, 0.9, 1.45, trim)
		P.side_windows(geo, x + side * w * 0.5, [z - 1.8, z + 1.8], 7.95, side, 0.9, 1.4, trim)
	P.rows(geo, [x - 3.5, x, x + 3.5], [4.75, 7.95], z + d * 0.5, 1.0, 0.9, 1.4, trim)
	return P.collider("House06", x, z, w, d, 13.0)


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


## 07. Доходный дом (Октябрьский пр., 10): 4 этажа, жёлтая классическая штукатурка
## (рефы h07/01, 05, 07), светлый рустованный низ, белые пилястры и пояса, центральный
## ризалит с балконами и аттиком-фронтоном с окуляром, арочные окна 2–3 этажей,
## сандрики 4-го этажа, серая вальмовая крыша, две трубы с дымниками.
static func _house_07(geo: Dictionary) -> Dictionary:
	var x := 222.0
	var z := 75.6
	var w := 12.0
	var d := 8.4
	var h := 12.6
	var front := -1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	# Мягкий жёлтый: штатная plaster_ochre на солнце выгорает в кислотно-жёлтый.
	var mats: Dictionary = geo["mats"]
	if not mats.has("plaster_honey"):
		var honey := StandardMaterial3D.new()
		honey.albedo_color = Color(0.81, 0.71, 0.49)
		honey.roughness = 0.9
		honey.metallic_specular = 0.12
		honey.cull_mode = BaseMaterial3D.CULL_DISABLED
		Kit.apply_pattern(honey, "plaster", 2.0)
		mats["plaster_honey"] = honey
	P.base(geo, x, z, w, d, "plaster_honey", h, "stone_warm", 3.0, 0.55, "stone_dark")
	P.band(geo, trim, x, z, w, d, 3.60, 0.22)
	P.band(geo, trim, x, z, w, d, 6.55, 0.12)
	P.band(geo, trim, x, z, w, d, 9.45, 0.12)
	P.band(geo, trim, x, z, w, d, 12.28, 0.26)
	Kit.box(geo, trim, Vector3(x, 12.45, z), Vector3(w + 0.42, 0.10, d + 0.42))
	# Руст первого этажа: горизонтальные швы по тёплой каменной кладке.
	for i in 5:
		var ry := 0.85 + 0.50 * float(i)
		Kit.box(geo, "stone", Vector3(x, ry, fz + front * 0.015), Vector3(w - 0.12, 0.07, 0.07))
	# Центральный ризалит (каменный низ, жёлтый верх) + его руст, пояса и пилястры.
	var rz := fz + front * 0.22
	Kit.box(geo, "stone_warm", Vector3(x, 2.075, fz + front * 0.11), Vector3(4.5, 3.05, 0.22))
	Kit.box(geo, "plaster_honey", Vector3(x, 7.975, fz + front * 0.11), Vector3(4.5, 8.75, 0.22))
	for i in 5:
		var rry := 0.85 + 0.50 * float(i)
		Kit.box(geo, "stone", Vector3(x, rry, rz + front * 0.015), Vector3(4.40, 0.07, 0.07))
	for by: float in [3.60, 6.55, 9.45]:
		Kit.box(geo, trim, Vector3(x, by, rz + front * 0.03), Vector3(4.56, 0.22 if by < 4.0 else 0.14, 0.10))
	P.pilasters(geo, [x - 5.82, x - 3.10, x + 3.10, x + 5.82], 3.72, 12.14, fz, front, trim, 0.34, 0.10)
	P.pilasters(geo, [x - 2.10, x + 2.10], 3.72, 12.14, rz, front, trim, 0.28, 0.09)
	# 1 этаж: окна с прямыми сандриками и арочная дверь в ризалите.
	Kit.door_front(geo, x, rz, front, 1.1, 2.3, "door_brown", trim, true, true, true)
	for wx: float in [x - 4.55, x + 4.55]:
		_lw_win(geo, wx, 1.90, fz, front, 1.0, 1.70, trim)
		_lw_lintel(geo, wx, 1.90, 1.70, fz, front, trim, 1.42)
	for wx: float in [x - 1.50, x + 1.50]:
		_lw_win(geo, wx, 1.90, rz, front, 1.0, 1.70, trim)
		_lw_lintel(geo, wx, 1.90, 1.70, rz, front, trim, 1.42)
	# 2–3 этажи: полуциркульные арочные окна с замковыми камнями.
	for wy: float in [4.95, 7.90]:
		var wh := 1.85 if wy < 6.0 else 1.75
		for wx: float in [x - 1.38, x, x + 1.38]:
			_lw_win(geo, wx, wy, rz, front, 1.0, wh, trim)
			Kit.arch_voussoirs(geo, trim, wx, wy + wh * 0.5 + 0.11, rz, front, 0.54, 0.24, 0.13, 0.14, 3, true)
		for wx: float in [x - 4.55, x + 4.55]:
			_lw_win(geo, wx, wy, fz, front, 1.0, wh, trim)
			Kit.arch_voussoirs(geo, trim, wx, wy + wh * 0.5 + 0.11, fz, front, 0.54, 0.24, 0.13, 0.14, 3, true)
	# Балконы с железными решётками на ризалите (2 и 3 этажи).
	_lw_balcony(geo, x, 3.86, rz, front, 3.5, 0.85, "iron", "stone_warm")
	_lw_balcony(geo, x, 6.86, rz, front, 3.5, 0.85, "iron", "stone_warm")
	# 4 этаж: прямоугольные окна с сандриками и треугольными фронтончиками.
	for wx: float in [x - 1.38, x, x + 1.38]:
		_lw_win(geo, wx, 10.80, rz, front, 0.92, 1.45, trim)
		_lw_lintel(geo, wx, 10.80, 1.45, rz, front, trim, 1.22)
		Kit.prism(geo, trim, Vector3(wx, 11.84, rz + front * 0.09), Vector3(1.20, 0.30, 0.20))
	for wx: float in [x - 4.55, x + 4.55]:
		_lw_win(geo, wx, 10.80, fz, front, 0.92, 1.45, trim)
		_lw_lintel(geo, wx, 10.80, 1.45, fz, front, trim, 1.22)
		Kit.prism(geo, trim, Vector3(wx, 11.84, fz + front * 0.09), Vector3(1.20, 0.30, 0.20))
	# Аттик ризалита: венец, фронтон и слуховой окуляр над карнизом.
	Kit.box(geo, trim, Vector3(x, 12.28, rz + front * 0.04), Vector3(4.72, 0.26, 0.12))
	Kit.box(geo, "plaster_honey", Vector3(x, 12.64, rz - front * 0.15), Vector3(3.7, 0.60, 0.50))
	Kit.box(geo, trim, Vector3(x, 12.99, rz - front * 0.15), Vector3(4.0, 0.12, 0.58))
	Kit.prism(geo, trim, Vector3(x, 13.47, rz - front * 0.35), Vector3(3.9, 0.84, 0.90))
	Kit.ball(geo, "glass", Vector3(x, 13.30, rz + front * 0.14), Vector3(0.20, 0.20, 0.06))
	Kit.hip_roof(geo, "roof_slate", x, z, w, d, h, 1.9, 0.5)
	# Две трубы на уличном скате: кирпичный ствол, белая шапка и каменный дымник.
	for cx: float in [x - 3.85, x + 3.75]:
		Kit.chimney(geo, cx, h, z + front * 1.05, 2.0, "brick_red")
		Kit.box(geo, trim, Vector3(cx, h + 2.13, z + front * 1.05), Vector3(0.80, 0.10, 0.80))
		Kit.box(geo, "stone_warm", Vector3(cx, h + 2.32, z + front * 1.05), Vector3(0.38, 0.28, 0.38))
	# Боковые фасады и двор: окна на всех этажах, угловые пилястры и сандрики верха.
	for side: float in [-1.0, 1.0]:
		for wy: float in [1.90, 4.95, 7.90, 10.80]:
			for wz: float in [z - 2.0, z + 2.0]:
				_lw_win_side(geo, x + side * w * 0.5, wy, wz, side, 0.9, 1.5, trim)
	for wx: float in [x - 4.25, x, x + 4.25]:
		for wy: float in [1.90, 4.95, 7.90, 10.80]:
			_lw_win(geo, wx, wy, z + d * 0.5, 1.0, 0.9, 1.45, trim)
	P.pilasters(geo, [x - 5.82, x + 5.82], 3.72, 12.14, z + d * 0.5, 1.0, trim, 0.36, 0.10)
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
	# Две трубы по диагонали (фасад на +Z): кирпичный ствол, шапка и дымник.
	for off: Vector2 in [Vector2(-3.5, -1.2), Vector2(3.5, 1.2)]:
		Kit.chimney(geo, x + off.x, h, z + off.y, 2.2, "brick_red")
		Kit.box(geo, trim, Vector3(x + off.x, h + 2.32, z + off.y), Vector3(0.80, 0.10, 0.80))
		Kit.box(geo, "stone_warm", Vector3(x + off.x, h + 2.51, z + off.y), Vector3(0.38, 0.28, 0.38))
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 2.0, z + 2.0], 4.95, side, 0.9, 1.45, trim)
		P.side_windows(geo, x + side * w * 0.5, [z - 2.0, z + 2.0], 8.15, side, 0.9, 1.4, trim)
	P.rows(geo, [x - 3.8, x, x + 3.8], [4.95, 8.15], z - d * 0.5, -1.0, 0.9, 1.4, trim)
	return P.collider("House08", x, z, w, d, 13.2)
