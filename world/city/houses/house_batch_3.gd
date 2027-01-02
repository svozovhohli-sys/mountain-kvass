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


## Облегчённое окно (5 коробок против 7 у Kit.window_front): пластина-наличник,
## стекло, переплёт и подоконник — держит бюджет статики города.
static func _lw_win(geo: Dictionary, x: float, y: float, z: float, front: float,
		w: float, h: float, trim: String, shutter: String = "", glass: String = "glass") -> void:
	var glass_key := Kit.glass_for(glass, x, y, z)
	Kit.box(geo, trim, Vector3(x, y, z + front * 0.02), Vector3(w + 0.22, h + 0.22, 0.08))
	Kit.box(geo, glass_key, Vector3(x, y, z + front * 0.05), Vector3(w, h, 0.06))
	if glass_key == "glass" and w >= 0.6:
		Kit.box(geo, "glass_glint", Vector3(x - w * 0.18, y + h * 0.12, z + front * 0.085),
			Vector3(w * 0.20, h * 0.50, 0.012), Vector3(0.0, 0.0, -0.42))
	Kit.box(geo, trim, Vector3(x, y, z + front * 0.075), Vector3(0.06, h, 0.035))
	Kit.box(geo, trim, Vector3(x, y + h * 0.10, z + front * 0.075), Vector3(w, 0.06, 0.035))
	Kit.box(geo, trim, Vector3(x, y - h * 0.5 - 0.10, z + front * 0.06), Vector3(w + 0.34, 0.10, 0.26))
	if not shutter.is_empty():
		for side: float in [-1.0, 1.0]:
			var sx := x + side * (w * 0.5 + 0.30)
			Kit.box(geo, shutter, Vector3(sx, y, z + front * 0.055), Vector3(0.34, h + 0.04, 0.05))
			Kit.box(geo, trim, Vector3(sx, y + h * 0.28, z + front * 0.085), Vector3(0.26, 0.035, 0.02))
			Kit.box(geo, trim, Vector3(sx, y - h * 0.28, z + front * 0.085), Vector3(0.26, 0.035, 0.02))


## То же окно на боковой стене (side = ±1 — нормаль по X).
static func _lw_win_side(geo: Dictionary, x_wall: float, y: float, z: float, side: float,
		w: float, h: float, trim: String, shutter: String = "", glass: String = "glass") -> void:
	var glass_key := Kit.glass_for(glass, x_wall + side * 13.0, y, z + 7.0)
	Kit.box(geo, trim, Vector3(x_wall + side * 0.02, y, z), Vector3(0.08, h + 0.22, w + 0.22))
	Kit.box(geo, glass_key, Vector3(x_wall + side * 0.05, y, z), Vector3(0.06, h, w))
	if glass_key == "glass" and w >= 0.6:
		Kit.box(geo, "glass_glint", Vector3(x_wall + side * 0.085, y + h * 0.12, z - w * 0.18),
			Vector3(0.012, h * 0.50, w * 0.20), Vector3(0.42, 0.0, 0.0))
	Kit.box(geo, trim, Vector3(x_wall + side * 0.075, y, z), Vector3(0.035, h, 0.06))
	Kit.box(geo, trim, Vector3(x_wall + side * 0.075, y + h * 0.10, z), Vector3(0.035, 0.06, w))
	Kit.box(geo, trim, Vector3(x_wall + side * 0.06, y - h * 0.5 - 0.10, z), Vector3(0.26, 0.10, w + 0.34))
	if not shutter.is_empty():
		for k: float in [-1.0, 1.0]:
			var sz := z + k * (w * 0.5 + 0.30)
			Kit.box(geo, shutter, Vector3(x_wall + side * 0.055, y, sz), Vector3(0.05, h + 0.04, 0.34))
			Kit.box(geo, trim, Vector3(x_wall + side * 0.085, y + h * 0.28, sz), Vector3(0.02, 0.035, 0.26))
			Kit.box(geo, trim, Vector3(x_wall + side * 0.085, y - h * 0.28, sz), Vector3(0.02, 0.035, 0.26))


## Сандрик-полка над окном: двухступенчатый карниз.
static func _lw_lintel(geo: Dictionary, x: float, y: float, h: float, z: float, front: float,
		trim: String, width: float) -> void:
	Kit.box(geo, trim, Vector3(x, y + h * 0.5 + 0.16, z + front * 0.10), Vector3(width, 0.12, 0.26))
	Kit.box(geo, trim, Vector3(x, y + h * 0.5 + 0.235, z + front * 0.13), Vector3(width + 0.16, 0.045, 0.32))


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


## Окно на повёрнутой грани (эркер): yaw — поворот грани вокруг Y (нормаль = sin(yaw), cos(yaw)).
static func _lw_win_yaw(geo: Dictionary, x: float, y: float, z: float, yaw: float,
		w: float, h: float, trim: String, glass: String = "glass") -> void:
	var n := Vector3(sin(yaw), 0.0, cos(yaw))
	var rot := Vector3(0.0, yaw, 0.0)
	var p := Vector3(x, y, z)
	Kit.box(geo, trim, p + n * 0.02, Vector3(w + 0.20, h + 0.20, 0.08), rot)
	Kit.box(geo, glass, p + n * 0.05, Vector3(w, h, 0.06), rot)
	Kit.box(geo, trim, p + n * 0.075, Vector3(0.05, h, 0.03), rot)
	Kit.box(geo, trim, p + n * 0.075, Vector3(w, 0.05, 0.03), rot)
	Kit.box(geo, trim, Vector3(x, y - h * 0.5 - 0.10, z) + n * 0.05, Vector3(w + 0.30, 0.09, 0.24), rot)


## Локальный материал дома (house_kit.gd не правим): приглушённый тон без пересвета.
static func _lw_mat(geo: Dictionary, key: String, col: Color, rough: float = 0.92,
		pattern: String = "plaster", pscale: float = 2.0) -> String:
	var mats: Dictionary = geo["mats"]
	if not mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic_specular = 0.10
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if not pattern.is_empty():
			Kit.apply_pattern(m, pattern, pscale)
		mats[key] = m
	return key


## Печная труба: кирпичный ствол, кирпичный оголовок и два тёмных дымника.
static func _lw_chimney(geo: Dictionary, cx: float, y_base: float, cz: float,
		height: float) -> void:
	Kit.chimney(geo, cx, y_base, cz, height, "brick_red")
	var top := y_base + height
	Kit.box(geo, "brick_brown", Vector3(cx, top + 0.06, cz), Vector3(0.74, 0.22, 0.74))
	Kit.box(geo, "brick_red", Vector3(cx, top + 0.20, cz), Vector3(0.80, 0.07, 0.80))
	for fx: float in [-0.15, 0.15]:
		Kit.box(geo, "stone_dark", Vector3(cx + fx, top + 0.28, cz), Vector3(0.24, 0.08, 0.24))
		Kit.cyl(geo, "stone_dark", Vector3(cx + fx, top + 0.44, cz), 0.085, 0.26)


## Цветочный ящик под окном: деревянный лоток с кронштейнами, зелень и цветы.
static func _lw_flower_box(geo: Dictionary, x: float, y: float, z: float, front: float,
		w: float) -> void:
	var bz := z + front * 0.24
	Kit.box(geo, "wood", Vector3(x, y, bz), Vector3(w + 0.30, 0.24, 0.32))
	Kit.box(geo, "wood_dark", Vector3(x, y + 0.12, bz), Vector3(w + 0.38, 0.05, 0.38))
	for s: float in [-1.0, 1.0]:
		Kit.box(geo, "wood_dark", Vector3(x + s * (w * 0.5 - 0.04), y - 0.15, z + front * 0.13),
			Vector3(0.07, 0.24, 0.22))
	for i in 6:
		var fx := x - w * 0.5 + w * (float(i) + 0.5) / 6.0
		Kit.box(geo, "foliage", Vector3(fx, y + 0.22, bz), Vector3(w / 6.0 + 0.08, 0.16, 0.28),
			Vector3(0.0, 0.25 * (1.0 if i % 2 == 0 else -1.0), 0.0))
		Kit.box(geo, "flowers" if i % 2 == 0 else "flowers_yellow",
			Vector3(fx - 0.07, y + 0.36, bz + front * 0.03), Vector3(0.15, 0.13, 0.15),
			Vector3(0.0, 0.5, 0.0))
		Kit.box(geo, "flowers_yellow" if i % 2 == 0 else "flowers",
			Vector3(fx + 0.08, y + 0.33, bz - front * 0.02), Vector3(0.12, 0.11, 0.12),
			Vector3(0.0, -0.4, 0.0))


## 09. Дом с мезонином: 2 этажа + вписанный в крышу мезонин с двускатным фронтоном.
static func _house_09(geo: Dictionary) -> Dictionary:
	var x := 127.0
	var z := 30.1
	var w := 10.0
	var d := 7.0
	var h := 6.6
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := _lw_mat(geo, "lw_trim", Color(0.75, 0.72, 0.64))
	var wall := _lw_mat(geo, "plaster_sand", Color(0.60, 0.52, 0.39))
	P.base(geo, x, z, w, d, wall, h, "", 0.0, 0.55, "stone_dark")
	P.band(geo, trim, x, z, w, d, 3.32, 0.18)
	P.band(geo, trim, x, z, w, d, 6.44, 0.24)
	P.gable_x_roof(geo, "roof_green", wall, x, z, w, d, h, 1.8, 0.45)
	# Центральный ризалит до карниза: вход внизу, 3 окна на 2 этаже.
	var rf := fz + 0.34
	Kit.box(geo, wall, Vector3(x, 3.50, fz + 0.17), Vector3(4.8, 5.90, 0.34))
	Kit.box(geo, trim, Vector3(x, 6.46, rf - 0.02), Vector3(5.00, 0.22, 0.48))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, trim, Vector3(x + side * 2.31, 4.90, rf + 0.02), Vector3(0.18, 2.90, 0.08))
	# Крыльцо: настил со ступенями, 4 столба, балкон с балюстрадой.
	Kit.box(geo, "stone_warm", Vector3(x, 0.30, fz + 0.95), Vector3(5.0, 0.24, 1.45))
	Kit.box(geo, "stone", Vector3(x, 0.14, fz + 1.92), Vector3(2.4, 0.28, 0.50))
	Kit.box(geo, "stone", Vector3(x, 0.07, fz + 2.30), Vector3(2.6, 0.14, 0.45))
	for px: float in [-2.15, -0.72, 0.72, 2.15]:
		Kit.box(geo, trim, Vector3(x + px, 0.48, fz + 1.35), Vector3(0.28, 0.12, 0.28))
		Kit.box(geo, trim, Vector3(x + px, 1.90, fz + 1.35), Vector3(0.16, 2.76, 0.16))
		Kit.box(geo, trim, Vector3(x + px, 3.28, fz + 1.35), Vector3(0.26, 0.10, 0.26))
	Kit.box(geo, trim, Vector3(x, 3.38, fz + 1.02), Vector3(4.9, 0.18, 1.55))
	Kit.box(geo, trim, Vector3(x, 3.60, fz + 1.72), Vector3(4.50, 0.08, 0.10))
	Kit.box(geo, trim, Vector3(x, 4.30, fz + 1.72), Vector3(4.56, 0.10, 0.14))
	for bx: float in [-1.8, -0.9, 0.0, 0.9, 1.8]:
		Kit.box(geo, trim, Vector3(x + bx, 3.95, fz + 1.72), Vector3(0.34, 0.60, 0.10))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, trim, Vector3(x + side * 2.25, 3.60, fz + 1.05), Vector3(0.10, 0.08, 1.30))
		Kit.box(geo, trim, Vector3(x + side * 2.25, 4.30, fz + 1.05), Vector3(0.10, 0.10, 1.30))
		Kit.box(geo, trim, Vector3(x + side * 2.25, 3.95, fz + 1.05), Vector3(0.10, 0.60, 0.34))
		var gx := x + side * 1.435
		Kit.box(geo, trim, Vector3(gx, 1.56, fz + 1.35), Vector3(1.12, 0.08, 0.10))
		Kit.box(geo, trim, Vector3(gx, 0.86, fz + 1.35), Vector3(1.12, 0.08, 0.10))
		for k: float in [-0.28, 0.28]:
			Kit.box(geo, trim, Vector3(gx + k, 1.21, fz + 1.35), Vector3(0.30, 0.62, 0.09))
	# Дверь в ризалите и 3 окна 2 этажа с наличниками и сандриками.
	Kit.door_front(geo, x, rf + 0.08, front, 1.1, 2.15, "door_green", trim, false, false, false)
	Kit.box(geo, trim, Vector3(x, 2.48, rf + 0.11), Vector3(1.90, 0.16, 0.10))
	for rx: float in [-1.45, 0.0, 1.45]:
		_lw_win(geo, x + rx, 5.00, rf + 0.02, front, 0.92, 1.50, trim)
		_lw_lintel(geo, x + rx, 5.00, 1.50, rf + 0.02, front, trim, 1.28)
	# Мезонин: надстройка над ризалитом, утопленная в скат, с двускатным фронтоном.
	var mw := 4.6
	var md := 2.7
	var mz := rf - md * 0.5
	var my0 := 6.30
	var my1 := 8.66
	var rise := 0.98
	Kit.box(geo, wall, Vector3(x, (my0 + my1) * 0.5, mz), Vector3(mw, my1 - my0, md))
	Kit.box(geo, trim, Vector3(x, my1 - 0.05, mz), Vector3(mw + 0.16, 0.14, md + 0.16))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, trim, Vector3(x + side * (mw * 0.5 - 0.07), 7.55, rf + 0.02),
			Vector3(0.14, 2.00, 0.06))
	Kit.prism(geo, "roof_green", Vector3(x, my1 + rise * 0.5 + 0.03, mz),
		Vector3(mw + 0.76, rise + 0.06, md + 0.64))
	Kit.prism(geo, trim, Vector3(x, my1 + rise * 0.5, rf + 0.06),
		Vector3(mw + 0.34, rise, 0.14))
	Kit.prism(geo, wall, Vector3(x, my1 + 0.02 + (rise - 0.26) * 0.5, rf + 0.10),
		Vector3(mw - 0.46, rise - 0.26, 0.12))
	Kit.cyl(geo, trim, Vector3(x, my1 + 0.02 + (rise - 0.26) * 0.48, rf + 0.17), 0.27, 0.06,
		Vector3(PI * 0.5, 0.0, 0.0), "cyl8")
	Kit.cyl(geo, "glass", Vector3(x, my1 + 0.02 + (rise - 0.26) * 0.48, rf + 0.21), 0.18, 0.06,
		Vector3(PI * 0.5, 0.0, 0.0), "cyl8")
	for rx: float in [-1.42, 0.0, 1.42]:
		_lw_win(geo, x + rx, 7.58, rf, front, 0.80, 0.98, trim)
		_lw_lintel(geo, x + rx, 7.58, 0.98, rf, front, trim, 1.12)
	for side: float in [-1.0, 1.0]:
		_lw_win_side(geo, x + side * mw * 0.5, 7.74, rf - 0.82, side, 0.72, 0.86, trim)
	# Крылья фасада: окна со ставнями, сандрики и угловые доски.
	for side: float in [-1.0, 1.0]:
		var wx := x + side * 3.72
		_lw_win(geo, wx, 1.85, fz, front, 0.95, 1.45, trim, "shutter_green")
		_lw_win(geo, wx, 4.80, fz, front, 0.95, 1.45, trim, "shutter_green")
		_lw_lintel(geo, wx, 4.80, 1.45, fz, front, trim, 1.30)
		Kit.box(geo, trim, Vector3(x + side * 4.90, 3.60, fz + 0.025), Vector3(0.22, 5.95, 0.07))
	# Две кирпичные трубы на уличном скате по бокам мезонина.
	for cx: float in [x - 3.45, x + 3.45]:
		_lw_chimney(geo, cx, h, z + 1.05, 2.55)
	for side: float in [-1.0, 1.0]:
		for wy: float in [1.85, 4.80]:
			for wz: float in [z - 1.6, z + 1.6]:
				_lw_win_side(geo, x + side * w * 0.5, wy, wz, side, 0.9, 1.35, trim, "shutter_green")
		_lw_win_side(geo, x + side * (w * 0.5 + 0.45), 7.45, z, side, 0.62, 0.66, trim)
	for wx: float in [x - 3.2, x, x + 3.2]:
		for wy: float in [1.85, 4.80]:
			_lw_win(geo, wx, wy, z - d * 0.5, -1.0, 0.9, 1.35, trim)
	return P.collider("House09", x, z, w, d, 9.6)


## 10. Зелёный особняк: 2 этажа, тёмно-зелёная штукатурка, тёплый каменный
## 4-колонный портик с антаблементом, треугольным фронтоном и своей скатной кровлей.
static func _house_10(geo: Dictionary) -> Dictionary:
	var x := 141.0
	var z := 29.6
	var w := 12.0
	var d := 8.0
	var h := 7.2
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := _lw_mat(geo, "lw_trim", Color(0.75, 0.72, 0.64))
	var stone := "stone_warm"
	var wall := _lw_mat(geo, "plaster_green", Color(0.23, 0.37, 0.28))
	P.base(geo, x, z, w, d, wall, h, "", 0.0, 0.55, "stone_dark")
	P.band(geo, trim, x, z, w, d, 3.66, 0.20)
	P.band(geo, trim, x, z, w, d, 6.98, 0.22)
	Kit.box(geo, trim, Vector3(x, 7.12, z), Vector3(w + 0.34, 0.12, d + 0.34))
	# Угловые пилястры и окна с наличниками и сандриками.
	P.pilasters(geo, [x - 5.82, x + 5.82], 0.60, 7.00, fz, front, trim, 0.34, 0.10)
	P.pilasters(geo, [x - 5.82, x + 5.82], 0.60, 7.00, z - d * 0.5, -1.0, trim, 0.34, 0.10)
	for side: float in [-1.0, 1.0]:
		for zs: float in [-1.0, 1.0]:
			Kit.box(geo, trim, Vector3(x + side * (w * 0.5 + 0.04), 3.80,
				z + zs * (d * 0.5 - 0.17)), Vector3(0.08, 6.50, 0.34))
	for wx: float in [x - 5.02, x - 2.72, x + 2.72, x + 5.02]:
		_lw_win(geo, wx, 1.95, fz, front, 0.95, 1.60, trim)
		_lw_lintel(geo, wx, 1.95, 1.60, fz, front, trim, 1.32)
	for wx: float in [x - 5.02, x - 2.72, x, x + 2.72, x + 5.02]:
		_lw_win(geo, wx, 5.15, fz, front, 0.95, 1.55, trim)
		_lw_lintel(geo, wx, 5.15, 1.55, fz, front, trim, 1.32)
	for wx: float in [x - 5.02, x - 2.72, x + 2.72, x + 5.02]:
		Kit.prism(geo, trim, Vector3(wx, 6.30, fz + 0.08), Vector3(1.36, 0.28, 0.20))
	# Портик: стилобат, ступени, 4 колонны с базами и капителями.
	Kit.box(geo, "stone", Vector3(x, 0.15, fz + 1.10), Vector3(9.4, 0.30, 2.4))
	Kit.box(geo, stone, Vector3(x, 0.38, fz + 1.00), Vector3(9.0, 0.16, 2.1))
	Kit.box(geo, stone, Vector3(x, 0.12, fz + 2.52), Vector3(4.2, 0.24, 0.50))
	Kit.box(geo, "stone", Vector3(x, 0.06, fz + 2.90), Vector3(4.6, 0.12, 0.45))
	var zc := fz + 1.52
	for cx: float in [x - 4.05, x - 1.38, x + 1.38, x + 4.05]:
		Kit.box(geo, trim, Vector3(cx, 0.52, zc), Vector3(0.64, 0.14, 0.64))
		Kit.cyl(geo, trim, Vector3(cx, 0.63, zc), 0.28, 0.10)
		Kit.cyl(geo, trim, Vector3(cx, 3.26, zc), 0.21, 5.24)
		Kit.cyl(geo, trim, Vector3(cx, 5.92, zc), 0.26, 0.12)
		Kit.box(geo, trim, Vector3(cx, 6.02, zc), Vector3(0.62, 0.13, 0.62))
	# Антаблемент: архитрав, тёплый фриз, выносной карниз.
	Kit.box(geo, trim, Vector3(x, 6.20, fz + 0.95), Vector3(9.5, 0.26, 1.92))
	Kit.box(geo, stone, Vector3(x, 6.46, fz + 0.95), Vector3(9.3, 0.26, 1.80))
	Kit.box(geo, trim, Vector3(x, 6.70, fz + 0.95), Vector3(9.9, 0.16, 2.06))
	# Скатная кровля портика за фронтоном и тонкий треугольный фронтон с окуляром.
	Kit.prism(geo, "roof_slate", Vector3(x, 7.42, fz + 0.94), Vector3(10.0, 1.30, 1.84))
	Kit.prism(geo, trim, Vector3(x, 7.40, fz + 1.89), Vector3(10.0, 1.24, 0.22))
	Kit.prism(geo, wall, Vector3(x, 7.29, fz + 1.91), Vector3(7.6, 0.98, 0.22))
	Kit.cyl(geo, trim, Vector3(x, 7.30, fz + 2.04), 0.32, 0.08, Vector3(PI * 0.5, 0.0, 0.0))
	Kit.cyl(geo, "glass", Vector3(x, 7.30, fz + 2.085), 0.23, 0.06, Vector3(PI * 0.5, 0.0, 0.0))
	# Балкон-балюстрада на уровне 2 этажа между колоннами.
	Kit.box(geo, trim, Vector3(x, 3.88, fz + 0.86), Vector3(8.5, 0.14, 1.38))
	Kit.box(geo, trim, Vector3(x, 4.02, fz + 1.46), Vector3(8.4, 0.08, 0.10))
	Kit.box(geo, trim, Vector3(x, 4.76, fz + 1.46), Vector3(8.5, 0.10, 0.12))
	for bx: float in [-3.16, -2.27, -0.46, 0.46, 2.27, 3.16]:
		Kit.box(geo, trim, Vector3(x + bx, 4.36, fz + 1.46), Vector3(0.30, 0.62, 0.10))
	Kit.door_front(geo, x, fz, front, 1.25, 2.35, "door_brown", trim, false, false, false)
	P.gable_x_roof(geo, "roof_slate", wall, x, z, w, d, h, 1.85, 0.5)
	for cx: float in [x - 5.05, x + 5.05]:
		_lw_chimney(geo, cx, h, z + 1.05, 2.55)
	for side: float in [-1.0, 1.0]:
		for wy: float in [1.95, 5.05]:
			for wz: float in [z - 2.0, z + 2.0]:
				_lw_win_side(geo, x + side * w * 0.5, wy, wz, side, 0.9, 1.4, trim)
	for wy: float in [1.95, 5.05]:
		for wx: float in [x - 4.0, x, x + 4.0]:
			_lw_win(geo, wx, wy, z - d * 0.5, -1.0, 0.9, 1.4, trim)
	return P.collider("House10", x, z, w, d, 10.0)


## 11. Дом Курбатова (Советская, 42): 2 этажа, охристая штукатурка, белые
## наличники, цветочные ящики с зеленью и цветами, серая вальмовая крыша.
static func _house_11(geo: Dictionary) -> Dictionary:
	var x := 155.5
	var z := 30.0
	var w := 11.0
	var d := 7.2
	var h := 6.7
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := _lw_mat(geo, "lw_trim", Color(0.75, 0.72, 0.64))
	var wall := _lw_mat(geo, "h11_wall", Color(0.55, 0.44, 0.26))
	P.base(geo, x, z, w, d, wall, h, "", 0.0, 0.55, "stone_dark")
	P.band(geo, trim, x, z, w, d, 3.30, 0.16)
	P.band(geo, trim, x, z, w, d, 6.45, 0.20)
	Kit.box(geo, trim, Vector3(x, 6.62, z), Vector3(w + 0.26, 0.10, d + 0.26))
	# 1 этаж: окна с сандриками и цветочными ящиками, дверь с навесом на кронштейнах.
	for wx: float in [x - 3.9, x - 1.7, x + 3.9]:
		_lw_win(geo, wx, 1.72, fz, front, 0.90, 1.35, trim)
		_lw_lintel(geo, wx, 1.72, 1.35, fz, front, trim, 1.26)
		_lw_flower_box(geo, wx, 0.80, fz, front, 1.02)
	var dx := x + 1.3
	Kit.door_front(geo, dx, fz, front, 1.0, 2.0, "door_brown", trim, false, true, false)
	Kit.box(geo, "wood_dark", Vector3(dx, 2.38, fz + 0.46), Vector3(1.58, 0.10, 0.92))
	Kit.box(geo, "roof_slate", Vector3(dx, 2.52, fz + 0.48), Vector3(1.90, 0.10, 1.12),
		Vector3(front * 0.20, 0.0, 0.0))
	for side: float in [-1.0, 1.0]:
		Kit.put(geo, "wood_dark", Vector3(dx + side * 0.70, 2.14, fz + 0.22),
			Vector3(0.07, 0.60, 0.07), Vector3(front * 0.78, 0.0, 0.0), "box")
	# 2 этаж: 4 окна с сандриками.
	for wx: float in [x - 3.9, x - 1.3, x + 1.3, x + 3.9]:
		_lw_win(geo, wx, 4.85, fz, front, 0.90, 1.35, trim)
		_lw_lintel(geo, wx, 4.85, 1.35, fz, front, trim, 1.26)
	Kit.hip_roof(geo, "roof_slate", x, z, w, d, h, 1.9, 0.5)
	# Две кирпичные трубы у конька.
	var tops: Array = [Vector2(-2.6, -0.9), Vector2(2.6, 0.9)]
	for off: Vector2 in tops:
		_lw_chimney(geo, x + off.x, h, z + off.y, 2.35)
	for side: float in [-1.0, 1.0]:
		for wy: float in [1.72, 4.85]:
			for wz: float in [z - 2.25, z, z + 2.25]:
				_lw_win_side(geo, x + side * w * 0.5, wy, wz, side, 0.85, 1.30, trim, "", "glass")
	for wx: float in [x - 3.6, x, x + 3.6]:
		_lw_win(geo, wx, 1.72, z - d * 0.5, -1.0, 0.9, 1.30, trim)
		_lw_win(geo, wx, 4.85, z - d * 0.5, -1.0, 0.9, 1.30, trim)
		_lw_lintel(geo, wx, 4.85, 1.30, z - d * 0.5, -1.0, trim, 1.26)
	var col := P.collider("House11", x, z, w, d, 9.4)
	col["stack"] = Vector3(x - 2.6, h + 2.35 + 0.55, z - 0.9)
	return col


## 12. Дом с эркером: 3 этажа, красный кирпич с тёплым каменным декором,
## серый рустованный низ, гранёный эркер на 2 этажа со своей кровлей.
static func _house_12(geo: Dictionary) -> Dictionary:
	var x := 170.2
	var z := 29.6
	var w := 12.0
	var d := 8.0
	var h := 9.6
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := _lw_mat(geo, "lw_trim", Color(0.75, 0.72, 0.64))
	var base_mat := _lw_mat(geo, "h12_base", Color(0.42, 0.42, 0.40), 0.92, "stone", 0.9)
	P.base(geo, x, z, w, d, "brick_red", h, base_mat, 3.0, 0.55, "stone_dark")
	P.band(geo, trim, x, z, w, d, 3.60, 0.20)
	P.band(geo, trim, x, z, w, d, 6.48, 0.12)
	P.band(geo, trim, x, z, w, d, 9.34, 0.22)
	Kit.box(geo, trim, Vector3(x, 9.49, z), Vector3(w + 0.44, 0.12, d + 0.44))
	# Руст первого этажа: угловые камни и горизонтальные швы по серой кладке.
	P.quoins(geo, x, z, w, d, 3.57, trim, 0.60, 0.45)
	for i in 4:
		var ry := 0.85 + 0.62 * float(i)
		Kit.box(geo, "stone_warm", Vector3(x, ry, fz + front * 0.015), Vector3(w - 0.40, 0.07, 0.07))
	# Каменные пилястры на кирпичных этажах: углы и простенки.
	P.pilasters(geo, [x - 5.82, x - 3.78, x + 3.78, x + 5.82], 3.72, 9.22, fz, front, trim, 0.32, 0.10)
	P.pilasters(geo, [x - 5.82, x + 5.82], 3.72, 9.22, z - d * 0.5, -1.0, trim, 0.36, 0.10)
	for side: float in [-1.0, 1.0]:
		for zs: float in [-1.0, 1.0]:
			Kit.box(geo, trim, Vector3(x + side * (w * 0.5 + 0.04), 6.47,
				z + zs * (d * 0.5 - 0.17)), Vector3(0.08, 5.50, 0.34))
	# 1 этаж: окна с сандриками, арочная дверь под эркером, фонари и ступень.
	for wx: float in [x - 4.70, x - 2.90, x + 2.90, x + 4.70]:
		_lw_win(geo, wx, 1.78, fz, front, 1.0, 1.65, trim)
		_lw_lintel(geo, wx, 1.78, 1.65, fz, front, trim, 1.42)
	Kit.door_front(geo, x, fz, front, 1.25, 2.30, "door_brown", trim, false, true, true)
	Kit.box(geo, "stone", Vector3(x, 0.06, fz + 0.95), Vector3(2.4, 0.12, 0.50))
	for side: float in [-1.0, 1.0]:
		Kit.lantern(geo, x + side * 1.05, 2.10, fz, front)
	# 2 этаж: крайние оси — балконные двери с решётками, средние — окна с сандриками.
	for wx: float in [x - 4.72, x - 2.85, x + 2.85, x + 4.72]:
		var tall := absf(wx - x) > 4.0
		var wh2 := 1.95 if tall else 1.70
		_lw_win(geo, wx, 5.08, fz, front, 1.0, wh2, trim)
		_lw_lintel(geo, wx, 5.08, wh2, fz, front, trim, 1.42)
		Kit.box(geo, trim, Vector3(wx, 5.08 + wh2 * 0.5 + 0.22, fz + front * 0.12),
			Vector3(0.24, 0.26, 0.14))
	for wx: float in [x - 4.72, x + 4.72]:
		_lw_balcony(geo, wx, 3.84, fz, front, 1.9, 0.62, "iron", "stone_warm")
	# 3 этаж: окна с сандриками, замковыми камнями и треугольными фронтончиками.
	for wx: float in [x - 4.72, x - 2.85, x + 2.85, x + 4.72]:
		_lw_win(geo, wx, 8.05, fz, front, 1.0, 1.50, trim)
		_lw_lintel(geo, wx, 8.05, 1.50, fz, front, trim, 1.42)
		Kit.box(geo, trim, Vector3(wx, 9.02, fz + front * 0.12), Vector3(0.24, 0.26, 0.14))
		Kit.prism(geo, trim, Vector3(wx, 9.06, fz + front * 0.09), Vector3(1.30, 0.28, 0.20))
	# Гранёный эркер: центральная грань + две скошенные, на кронштейнах, с поясами и кровлей.
	Kit.box(geo, "brick_red", Vector3(x, 6.50, fz + 0.475), Vector3(2.2, 6.0, 0.95))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, "brick_red", Vector3(x + side * 1.525, 6.50, fz + 0.475),
			Vector3(1.32, 6.0, 0.26), Vector3(0.0, side * 0.841, 0.0))
	Kit.box(geo, trim, Vector3(x, 3.44, fz + 0.46), Vector3(4.10, 0.16, 1.02))
	Kit.box(geo, trim, Vector3(x, 9.46, fz + 0.46), Vector3(4.16, 0.16, 1.04))
	for bx: float in [-1.5, 0.0, 1.5]:
		Kit.box(geo, trim, Vector3(x + bx, 3.16, fz + 0.34), Vector3(0.26, 0.42, 0.62))
	Kit.box(geo, trim, Vector3(x, 6.48, fz + 0.475), Vector3(2.30, 0.12, 1.03))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, trim, Vector3(x + side * 1.525, 6.48, fz + 0.475), Vector3(1.36, 0.12, 0.30),
			Vector3(0.0, side * 0.841, 0.0))
	for wy: float in [5.15, 8.12]:
		for bx: float in [-0.56, 0.56]:
			_lw_win(geo, x + bx, wy, fz + 0.95, front, 0.78, 1.62, trim)
			_lw_lintel(geo, x + bx, wy, 1.62, fz + 0.95, front, trim, 1.12)
			Kit.box(geo, trim, Vector3(x + bx, wy + 1.03, fz + 1.07), Vector3(0.20, 0.24, 0.13))
		for side: float in [-1.0, 1.0]:
			var yaw := side * 0.841
			var n := Vector3(sin(yaw), 0.0, cos(yaw))
			var fp := Vector3(x + side * 1.525, wy, fz + 0.475) + n * 0.13
			_lw_win_yaw(geo, fp.x, fp.y, fp.z, yaw, 0.58, 1.62, trim)
	Kit.hip_roof(geo, "roof_slate", x, fz + 0.43, 4.16, 1.04, 9.54, 0.62, 0.14)
	Kit.hip_roof(geo, "roof_slate", x, z, w, d, h, 1.9, 0.5)
	# Две кирпичные трубы на уличном скате.
	for cx: float in [x - 3.8, x + 3.8]:
		_lw_chimney(geo, cx, h, z + 1.05, 2.55)
	for side: float in [-1.0, 1.0]:
		for wy: float in [1.78, 5.08, 8.05]:
			for wz: float in [z - 1.9, z + 1.9]:
				_lw_win_side(geo, x + side * w * 0.5, wy, wz, side, 0.9, 1.45, trim)
	for wx: float in [x - 4.4, x - 1.5, x + 1.5, x + 4.4]:
		for wy: float in [1.78, 5.08, 8.05]:
			_lw_win(geo, wx, wy, z - d * 0.5, -1.0, 0.95, 1.45, trim)
		_lw_lintel(geo, wx, 8.05, 1.45, z - d * 0.5, -1.0, trim, 1.32)
	return P.collider("House12", x, z, w, d, 12.4)
