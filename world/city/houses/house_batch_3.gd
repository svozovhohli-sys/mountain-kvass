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
		w: float, h: float, trim: String, shutter: String = "", glass: String = "glass") -> void:
	Kit.box(geo, trim, Vector3(x_wall + side * 0.02, y, z), Vector3(0.08, h + 0.20, w + 0.20))
	Kit.box(geo, glass, Vector3(x_wall + side * 0.05, y, z), Vector3(0.06, h, w))
	Kit.box(geo, trim, Vector3(x_wall + side * 0.075, y, z), Vector3(0.03, h, 0.05))
	Kit.box(geo, trim, Vector3(x_wall + side * 0.075, y, z), Vector3(0.03, 0.05, w))
	Kit.box(geo, trim, Vector3(x_wall + side * 0.05, y - h * 0.5 - 0.10, z), Vector3(0.24, 0.09, w + 0.30))
	if not shutter.is_empty():
		for k: float in [-1.0, 1.0]:
			Kit.box(geo, shutter, Vector3(x_wall + side * 0.045, y, z + k * (w * 0.5 + 0.26)),
				Vector3(0.05, h + 0.04, 0.30))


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


## 09. Дом с мезонином: 2 этажа + мезонин, светлая кремовая штукатурка, белые наличники
static func _house_09(geo: Dictionary) -> Dictionary:
	var x := 127.0
	var z := 30.1
	var w := 10.0
	var d := 7.0
	var h := 6.6
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	# Тёплый песочный тон: штатный plaster_cream на ярком свету уходит в белый,
	# и белые наличники/крыльцо перестают читаться на стене.
	var mats: Dictionary = geo["mats"]
	if not mats.has("plaster_sand"):
		var sand := StandardMaterial3D.new()
		sand.albedo_color = Color(0.68, 0.60, 0.44)
		sand.roughness = 0.9
		sand.metallic_specular = 0.12
		sand.cull_mode = BaseMaterial3D.CULL_DISABLED
		Kit.apply_pattern(sand, "plaster", 2.0)
		mats["plaster_sand"] = sand
	P.base(geo, x, z, w, d, "plaster_sand", h, "", 0.0, 0.55, "stone_dark")
	P.band(geo, trim, x, z, w, d, 3.32, 0.18)
	P.band(geo, trim, x, z, w, d, 6.44, 0.24)
	P.gable_x_roof(geo, "roof_green", "plaster_sand", x, z, w, d, h, 1.8, 0.45)
	# Центральный ризалит на всю высоту: вход внизу, 3 окна на 2 этаже, 3 — в мезонине.
	var rz := fz + 0.42
	Kit.box(geo, "plaster_sand", Vector3(x, 4.50, fz + 0.21), Vector3(4.8, 7.90, 0.42))
	Kit.box(geo, trim, Vector3(x, 6.44, rz + 0.03), Vector3(4.86, 0.24, 0.06))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, trim, Vector3(x + side * 2.31, 5.90, rz + 0.02), Vector3(0.18, 4.90, 0.08))
	# Крыльцо: настил со ступенями, 4 белых столба, балкон с балюстрадой.
	Kit.box(geo, "stone_warm", Vector3(x, 0.30, fz + 0.95), Vector3(5.0, 0.24, 1.45))
	Kit.box(geo, "stone", Vector3(x, 0.14, fz + 1.92), Vector3(2.4, 0.28, 0.50))
	Kit.box(geo, "stone", Vector3(x, 0.07, fz + 2.30), Vector3(2.6, 0.14, 0.45))
	for px: float in [-2.15, -0.72, 0.72, 2.15]:
		Kit.box(geo, trim, Vector3(x + px, 1.85, fz + 1.35), Vector3(0.16, 2.86, 0.16))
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
	# Дверь в ризалите и 3 окна 2 этажа с белыми наличниками и сандриками.
	Kit.door_front(geo, x, rz, front, 1.1, 2.15, "door_green", trim, false, false, false)
	Kit.box(geo, trim, Vector3(x, 2.48, rz + 0.03), Vector3(1.90, 0.16, 0.10))
	for rx: float in [-1.45, 0.0, 1.45]:
		_lw_win(geo, x + rx, 5.00, rz, front, 0.92, 1.50, trim)
		_lw_lintel(geo, x + rx, 5.00, 1.50, rz, front, trim, 1.28)
	# Мезонин: 3 окна в щипце с белым фронтоном, кремовым тимпаном и окуляром.
	for rx: float in [-1.45, 0.0, 1.45]:
		_lw_win(geo, x + rx, 7.55, rz, front, 0.82, 1.00, trim)
		_lw_lintel(geo, x + rx, 7.55, 1.00, rz, front, trim, 1.16)
	Kit.box(geo, trim, Vector3(x, 8.52, fz + 0.40), Vector3(5.0, 0.16, 0.22))
	Kit.prism(geo, "roof_green", Vector3(x, 8.975, fz - 0.64), Vector3(5.3, 1.05, 2.2))
	Kit.prism(geo, trim, Vector3(x, 9.10, fz + 0.49), Vector3(5.1, 1.04, 0.12))
	Kit.prism(geo, "plaster_sand", Vector3(x, 9.13, fz + 0.52), Vector3(4.2, 0.86, 0.10))
	Kit.cyl(geo, trim, Vector3(x, 9.10, fz + 0.55), 0.30, 0.06, Vector3(PI * 0.5, 0.0, 0.0), "cyl8")
	Kit.cyl(geo, "glass", Vector3(x, 9.10, fz + 0.59), 0.21, 0.06, Vector3(PI * 0.5, 0.0, 0.0), "cyl8")
	# Крылья фасада: окна со ставнями, сандрики и белые угловые доски.
	for side: float in [-1.0, 1.0]:
		var wx := x + side * 3.72
		_lw_win(geo, wx, 1.85, fz, front, 0.95, 1.45, trim, "shutter_green")
		_lw_win(geo, wx, 4.80, fz, front, 0.95, 1.45, trim, "shutter_green")
		_lw_lintel(geo, wx, 4.80, 1.45, fz, front, trim, 1.30)
		Kit.box(geo, trim, Vector3(x + side * 4.90, 3.60, fz + 0.025), Vector3(0.22, 5.95, 0.07))
	# Две трубы на уличном скате по бокам щипца: ствол, белая шапка, каменный дымник.
	for cx: float in [x - 3.35, x + 3.35]:
		Kit.chimney(geo, cx, h, z + 1.0, 1.9, "brick_red")
		Kit.box(geo, trim, Vector3(cx, h + 2.03, z + 1.0), Vector3(0.78, 0.10, 0.78))
		Kit.box(geo, "stone_warm", Vector3(cx, h + 2.22, z + 1.0), Vector3(0.38, 0.28, 0.38))
	for side: float in [-1.0, 1.0]:
		for wy: float in [1.85, 4.80]:
			for wz: float in [z - 1.6, z + 1.6]:
				_lw_win_side(geo, x + side * w * 0.5, wy, wz, side, 0.9, 1.35, trim, "shutter_green")
		_lw_win_side(geo, x + side * (w * 0.5 + 0.45), 7.35, z, side, 0.62, 0.66, trim)
	for wx: float in [x - 3.2, x, x + 3.2]:
		for wy: float in [1.85, 4.80]:
			_lw_win(geo, wx, wy, z - d * 0.5, -1.0, 0.9, 1.35, trim)
	return P.collider("House09", x, z, w, d, 9.6)


## 10. Зелёный особняк: 2 этажа, благородная тёмно-зелёная штукатурка (рефы h10/01, 05),
## белый четырёхколонный портик с базами и капителями, антаблемент, фронтон с окуляром,
## балкон-балюстрада на уровне 2 этажа, белые наличники с сандриками, угловые пилястры,
## серая двускатная крыша, две трубы с дымниками.
static func _house_10(geo: Dictionary) -> Dictionary:
	var x := 141.0
	var z := 29.6
	var w := 12.0
	var d := 8.0
	var h := 7.2
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	var stone := "stone_warm"
	# Благородный тёмный зелёный: штатный shutter_green на солнце светлеет до травяного.
	var mats: Dictionary = geo["mats"]
	if not mats.has("plaster_green"):
		var pine := StandardMaterial3D.new()
		pine.albedo_color = Color(0.22, 0.36, 0.27)
		pine.roughness = 0.9
		pine.metallic_specular = 0.12
		pine.cull_mode = BaseMaterial3D.CULL_DISABLED
		Kit.apply_pattern(pine, "plaster", 2.0)
		mats["plaster_green"] = pine
	P.base(geo, x, z, w, d, "plaster_green", h, "", 0.0, 0.55, "stone_dark")
	P.band(geo, trim, x, z, w, d, 3.66, 0.20)
	P.band(geo, trim, x, z, w, d, 6.98, 0.22)
	Kit.box(geo, trim, Vector3(x, 7.12, z), Vector3(w + 0.34, 0.12, d + 0.34))
	# Белые угловые пилястры и окна с наличниками и сандриками.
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
		Kit.prism(geo, trim, Vector3(wx, 6.285, fz + front * 0.08), Vector3(1.36, 0.28, 0.20))
	# Портик: двухступенчатый стилобат, ступени, 4 колонны с базами и капителями.
	Kit.box(geo, stone, Vector3(x, 0.15, fz + 1.10), Vector3(9.4, 0.30, 2.4))
	Kit.box(geo, "stone", Vector3(x, 0.38, fz + 0.95), Vector3(9.0, 0.16, 2.0))
	Kit.box(geo, stone, Vector3(x, 0.12, fz + 2.52), Vector3(4.2, 0.24, 0.50))
	Kit.box(geo, stone, Vector3(x, 0.06, fz + 2.90), Vector3(4.6, 0.12, 0.45))
	var zc := fz + 1.52
	for cx: float in [x - 4.05, x - 1.38, x + 1.38, x + 4.05]:
		Kit.box(geo, trim, Vector3(cx, 0.52, zc), Vector3(0.62, 0.14, 0.62))
		Kit.cyl(geo, trim, Vector3(cx, 3.21, zc), 0.21, 5.24)
		Kit.cyl(geo, trim, Vector3(cx, 5.88, zc), 0.27, 0.13)
		Kit.box(geo, trim, Vector3(cx, 6.02, zc), Vector3(0.62, 0.15, 0.62))
	# Антаблемент: архитрав, тёплый фриз, выносной карниз; фронтон с окуляром.
	Kit.box(geo, trim, Vector3(x, 6.20, fz + 0.98), Vector3(9.5, 0.26, 2.00))
	Kit.box(geo, "cream", Vector3(x, 6.46, fz + 0.98), Vector3(9.3, 0.26, 1.86))
	Kit.box(geo, trim, Vector3(x, 6.69, fz + 1.00), Vector3(9.9, 0.16, 2.15))
	Kit.prism(geo, trim, Vector3(x, 7.43, fz + 0.98), Vector3(9.9, 1.32, 1.95))
	Kit.prism(geo, "plaster_green", Vector3(x, 7.425, fz + 1.00), Vector3(7.5, 0.99, 1.97))
	Kit.cyl(geo, trim, Vector3(x, 7.36, fz + 1.99), 0.36, 0.08, Vector3(PI * 0.5, 0.0, 0.0))
	Kit.cyl(geo, "glass", Vector3(x, 7.36, fz + 2.04), 0.27, 0.06, Vector3(PI * 0.5, 0.0, 0.0))
	# Балкон-балюстрада на уровне 2 этажа между колоннами (как на рефе h10/01).
	Kit.box(geo, trim, Vector3(x, 3.88, fz + 0.86), Vector3(8.5, 0.14, 1.38))
	Kit.box(geo, trim, Vector3(x, 4.02, fz + 1.46), Vector3(8.4, 0.08, 0.10))
	Kit.box(geo, trim, Vector3(x, 4.76, fz + 1.46), Vector3(8.5, 0.10, 0.12))
	for bx: float in [-3.16, -2.27, -0.46, 0.46, 2.27, 3.16]:
		Kit.box(geo, trim, Vector3(x + bx, 4.36, fz + 1.46), Vector3(0.30, 0.62, 0.10))
	Kit.door_front(geo, x, fz, front, 1.25, 2.35, "door_brown", trim, false, false, false)
	P.gable_x_roof(geo, "roof_slate", "plaster_green", x, z, w, d, h, 1.85, 0.5)
	# Две трубы на уличном скате по сторонам фронтона: ствол, белая шапка, дымник.
	for cx: float in [x - 5.05, x + 5.05]:
		Kit.chimney(geo, cx, h, z + 1.05, 1.9, "brick_red")
		Kit.box(geo, trim, Vector3(cx, h + 2.03, z + 1.05), Vector3(0.80, 0.10, 0.80))
		Kit.box(geo, stone, Vector3(cx, h + 2.22, z + 1.05), Vector3(0.38, 0.28, 0.38))
	for side: float in [-1.0, 1.0]:
		for wy: float in [1.95, 5.05]:
			for wz: float in [z - 2.0, z + 2.0]:
				_lw_win_side(geo, x + side * w * 0.5, wy, wz, side, 0.9, 1.4, trim)
	for wy: float in [1.95, 5.05]:
		for wx: float in [x - 4.0, x, x + 4.0]:
			_lw_win(geo, wx, wy, z - d * 0.5, -1.0, 0.9, 1.4, trim)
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
	# Две трубы по диагонали у конька: кирпичный ствол, белая шапка и каменный дымник.
	for off: Vector2 in [Vector2(-2.6, -0.9), Vector2(2.6, 0.9)]:
		Kit.chimney(geo, x + off.x, h, z + off.y, 2.0, "brick_red")
		Kit.box(geo, trim, Vector3(x + off.x, h + 2.13, z + off.y), Vector3(0.80, 0.10, 0.80))
		Kit.box(geo, "stone_warm", Vector3(x + off.x, h + 2.32, z + off.y), Vector3(0.38, 0.28, 0.38))
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z], 1.7, side, 0.85, 1.3, trim)
		P.side_windows(geo, x + side * w * 0.5, [z], 4.85, side, 0.85, 1.3, trim)
	P.rows(geo, [x - 3.6, x, x + 3.6], [1.7, 4.85], z - d * 0.5, -1.0, 0.9, 1.3, trim)
	var col := P.collider("House11", x, z, w, d, 9.4)
	col["stack"] = Vector3(x - 2.6, h + 2.0 + 0.14, z - 0.9)
	return col


## 12. Дом с эркером: 3 этажа, красный кирпич с кремовым декором (рефы h12/02, 05),
## серый рустованный низ с угловыми камнями, гранёный эркер на 2 этажа (окна на трёх
## гранях, пояс, карниз, своя вальмовая кровля), замковые камни, пилястры, балконы
## с решётками, венчающий карниз, серая вальмовая крыша, две трубы с дымниками.
static func _house_12(geo: Dictionary) -> Dictionary:
	var x := 170.2
	var z := 29.6
	var w := 12.0
	var d := 8.0
	var h := 9.6
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := "cream"
	P.base(geo, x, z, w, d, "brick_red", h, "stone_dark", 3.0, 0.55)
	P.band(geo, trim, x, z, w, d, 3.60, 0.20)
	P.band(geo, trim, x, z, w, d, 6.48, 0.12)
	P.band(geo, trim, x, z, w, d, 9.34, 0.22)
	Kit.box(geo, trim, Vector3(x, 9.49, z), Vector3(w + 0.44, 0.12, d + 0.44))
	# Руст первого этажа: угловые камни и горизонтальные швы по серой кладке.
	P.quoins(geo, x, z, w, d, 3.57, trim, 0.60, 0.45)
	for i in 4:
		var ry := 0.85 + 0.62 * float(i)
		Kit.box(geo, "stone_warm", Vector3(x, ry, fz + front * 0.015), Vector3(w - 0.40, 0.07, 0.07))
	# Кремовые пилястры на кирпичных этажах: углы и простенки.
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
	# Две трубы на уличном скате: кирпичный ствол, белая шапка и каменный дымник.
	for cx: float in [x - 3.8, x + 3.8]:
		Kit.chimney(geo, cx, h, z + 1.05, 2.0, "brick_red")
		Kit.box(geo, trim, Vector3(cx, h + 2.13, z + 1.05), Vector3(0.80, 0.10, 0.80))
		Kit.box(geo, "stone_warm", Vector3(cx, h + 2.32, z + 1.05), Vector3(0.38, 0.28, 0.38))
	for side: float in [-1.0, 1.0]:
		for wy: float in [5.08, 8.05]:
			for wz: float in [z - 1.9, z + 1.9]:
				_lw_win_side(geo, x + side * w * 0.5, wy, wz, side, 0.9, 1.45, trim)
	for wx: float in [x - 4.4, x - 1.5, x + 1.5, x + 4.4]:
		for wy: float in [1.78, 5.08, 8.05]:
			_lw_win(geo, wx, wy, z - d * 0.5, -1.0, 0.95, 1.45, trim)
		_lw_lintel(geo, wx, 8.05, 1.45, z - d * 0.5, -1.0, trim, 1.32)
	return P.collider("House12", x, z, w, d, 12.4)
