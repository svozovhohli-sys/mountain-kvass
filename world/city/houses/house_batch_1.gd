extends RefCounted
## Дома города 01–04 (северный ряд, фасад на юг; прототипы — центр Пскова).
## Слоты: 01 Дом Чернова (128.3, 75.4), 02 Дом Батова (145.1, 75.9),
## 03 Доходный дом Гельдта (163.1, 75.9), 04 Гуманитарный лицей (179.7, 75.4).
## Нижние этажи — жилые/административные: без витрин, вывесок и навесов.

const Kit := preload("res://world/city/house_kit.gd")
const P := preload("res://world/city/houses/house_parts.gd")


static func build(geo: Dictionary) -> Array:
	Kit.ensure_materials(geo)
	var out: Array = []
	out.append(_house_01(geo))
	out.append(_house_02(geo))
	out.append(_house_03(geo))
	out.append(_house_04(geo))
	return out


## Локальный приглушённый материал: штатная палитра на ярком солнце редактора
## выгорает в белый и теряет цвет/фактуру стены.
static func _lw_mat(geo: Dictionary, key: String, col: Color, pattern: String,
		scale: float, rough: float = 0.9) -> String:
	var mats: Dictionary = geo["mats"]
	if not mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic_specular = 0.10
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if not pattern.is_empty():
			Kit.apply_pattern(m, pattern, scale)
		mats[key] = m
	return key


## Печная труба: кирпичный ствол, ступенчатый карниз, плита-оголовок и два тёмных дымника.
static func _lw_chimney(geo: Dictionary, x: float, base_y: float, z: float, height: float,
		brick: String, cap: String, pot: String = "stone_dark") -> void:
	var top := base_y + height
	Kit.box(geo, brick, Vector3(x, base_y + height * 0.5, z), Vector3(0.62, height, 0.62))
	Kit.box(geo, brick, Vector3(x, top - 0.14, z), Vector3(0.80, 0.16, 0.80))
	Kit.box(geo, cap, Vector3(x, top + 0.02, z), Vector3(0.96, 0.12, 0.96))
	for s: float in [-1.0, 1.0]:
		Kit.box(geo, pot, Vector3(x + s * 0.21, top + 0.19, z), Vector3(0.24, 0.26, 0.24))


## Клинчатый архивольт над окном: 3 камня + замок (4 коробки против 6 у P.arches).
static func _lw_arch(geo: Dictionary, x: float, y: float, h: float, z: float, front: float,
		trim: String, ww: float, count: int = 3) -> void:
	Kit.arch_voussoirs(geo, trim, x, y + h * 0.5 + 0.11, z, front,
		ww * 0.5 + 0.04, ww * 0.26, 0.13, 0.14, count, true)


## Замковый камень над прямоугольным окном (поверх сандрика _lw_lintel).
static func _lw_key(geo: Dictionary, x: float, y: float, h: float, z: float, front: float,
		trim: String) -> void:
	Kit.box(geo, trim, Vector3(x, y + h * 0.5 + 0.20, z + front * 0.12), Vector3(0.24, 0.30, 0.16))


## Сандрик на боковой стене (нормаль по X).
static func _lw_lintel_side(geo: Dictionary, x_wall: float, y: float, h: float, z: float,
		side: float, trim: String, width: float) -> void:
	Kit.box(geo, trim, Vector3(x_wall + side * 0.10, y + h * 0.5 + 0.16, z), Vector3(0.26, 0.12, width))
	Kit.box(geo, trim, Vector3(x_wall + side * 0.13, y + h * 0.5 + 0.235, z), Vector3(0.32, 0.045, width + 0.16))


## Ряд сухариков под карнизом вдоль стены.
static func _lw_dentils(geo: Dictionary, mat: String, x0: float, x1: float, y: float, z: float,
		front: float, step: float = 0.62) -> void:
	var n := maxi(1, int(round((x1 - x0) / step)))
	for i in n + 1:
		Kit.box(geo, mat, Vector3(x0 + (x1 - x0) * float(i) / float(n), y, z + front * 0.10),
			Vector3(0.22, 0.16, 0.12))


## Лопатка-пилястра с базой и капителью.
static func _lw_pilaster(geo: Dictionary, x: float, y0: float, y1: float, z: float, front: float,
		mat: String, w: float = 0.36, depth: float = 0.10) -> void:
	Kit.box(geo, mat, Vector3(x, (y0 + y1) * 0.5, z + front * depth * 0.5), Vector3(w, y1 - y0, depth))
	Kit.box(geo, mat, Vector3(x, y1 - 0.09, z + front * (depth * 0.5 + 0.03)), Vector3(w + 0.12, 0.18, depth + 0.07))
	Kit.box(geo, mat, Vector3(x, y0 + 0.08, z + front * (depth * 0.5 + 0.03)), Vector3(w + 0.10, 0.16, depth + 0.06))


## Балконная дверь: деревянное полотно, застеклённая верхняя часть, филёнка, ручка.
static func _lw_balcony_door(geo: Dictionary, x: float, y: float, z: float, front: float,
		w: float, h: float, trim: String, wood: String = "door_brown") -> void:
	Kit.box(geo, trim, Vector3(x, y, z + front * 0.02), Vector3(w + 0.24, h + 0.24, 0.08))
	Kit.box(geo, wood, Vector3(x, y, z + front * 0.055), Vector3(w, h, 0.06))
	Kit.box(geo, "glass", Vector3(x, y + h * 0.21, z + front * 0.09), Vector3(w * 0.62, h * 0.38, 0.02))
	Kit.box(geo, trim, Vector3(x, y + h * 0.21, z + front * 0.105), Vector3(0.05, h * 0.38, 0.02))
	Kit.box(geo, trim, Vector3(x, y + h * 0.21, z + front * 0.105), Vector3(w * 0.62, 0.05, 0.02))
	Kit.box(geo, "wood_dark", Vector3(x, y - h * 0.25, z + front * 0.09), Vector3(w * 0.62, h * 0.34, 0.02))
	Kit.box(geo, "brass", Vector3(x + w * 0.32, y - h * 0.02, z + front * 0.125), Vector3(0.06, 0.14, 0.05))


## Балкон с фигурным ограждением: плита, кронштейны, поручень, пояса, угловые
## стойки с навершиями и балясины с прорезными «яблоками».
static func _lw_balcony_rich(geo: Dictionary, x: float, y: float, z: float, front: float,
		w: float, depth: float, rail_mat: String, deck_mat: String, post_mat: String = "") -> void:
	var pm := post_mat if not post_mat.is_empty() else rail_mat
	var fz := z + front * (depth - 0.02)
	Kit.box(geo, deck_mat, Vector3(x, y, z + front * depth * 0.5), Vector3(w + 0.12, 0.12, depth + 0.06))
	Kit.box(geo, pm, Vector3(x, y - 0.11, z + front * (depth + 0.02)), Vector3(w + 0.20, 0.10, 0.10))
	for side: float in [-1.0, 1.0]:
		var bx := x + side * (w * 0.5 - 0.22)
		Kit.box(geo, pm, Vector3(bx, y - 0.34, z + front * depth * 0.30), Vector3(0.09, 0.56, 0.09))
		Kit.box(geo, pm, Vector3(bx, y - 0.26, z + front * depth * 0.18), Vector3(0.07, 0.07, depth * 0.55),
			Vector3(front * 0.62, 0.0, 0.0))
		var sx := x + side * (w * 0.5 + 0.03)
		Kit.box(geo, rail_mat, Vector3(sx, y + 0.96, z + front * (depth - 0.02)), Vector3(0.07, 0.08, depth))
		Kit.box(geo, rail_mat, Vector3(sx, y + 0.20, z + front * (depth - 0.02)), Vector3(0.06, 0.06, depth))
		Kit.box(geo, rail_mat, Vector3(sx, y + 0.58, z + front * (depth * 0.55)), Vector3(0.05, 0.72, 0.05))
		Kit.box(geo, pm, Vector3(sx, y + 0.54, z + front * (depth - 0.02)), Vector3(0.11, 0.94, 0.11))
		Kit.box(geo, pm, Vector3(sx, y + 1.07, z + front * (depth - 0.02)), Vector3(0.17, 0.10, 0.17))
	Kit.box(geo, rail_mat, Vector3(x, y + 0.96, fz), Vector3(w + 0.16, 0.08, 0.09))
	Kit.box(geo, rail_mat, Vector3(x, y + 0.20, fz), Vector3(w + 0.08, 0.06, 0.07))
	var n := 4 if w <= 2.6 else 6
	for i in n:
		var bx2 := x - w * 0.5 + w * (float(i) + 0.5) / float(n)
		Kit.box(geo, rail_mat, Vector3(bx2, y + 0.58, fz), Vector3(0.055, 0.72, 0.055))
		Kit.box(geo, pm, Vector3(bx2, y + 0.58, fz + front * 0.01), Vector3(0.115, 0.13, 0.085))


## Водосточная труба: ствол от карниза, воронка сверху и отвод у земли.
static func _lw_downpipe(geo: Dictionary, x: float, z: float, y_top: float, mat: String = "metal") -> void:
	Kit.box(geo, mat, Vector3(x, y_top * 0.5, z), Vector3(0.11, y_top, 0.11))
	Kit.box(geo, mat, Vector3(x, y_top + 0.02, z), Vector3(0.24, 0.18, 0.24))
	Kit.box(geo, mat, Vector3(x, 0.20, z), Vector3(0.12, 0.14, 0.32))


## Компактное слуховое окно на скате: коробка, двускатная крышка, окно с наличником.
static func _lw_dormer(geo: Dictionary, x: float, y: float, z: float, front: float,
		w: float, wall_mat: String, roof_mat: String, trim: String) -> void:
	Kit.box(geo, wall_mat, Vector3(x, y, z), Vector3(w, 0.92, 1.25))
	Kit.box(geo, trim, Vector3(x, y + 0.48, z + front * 0.59), Vector3(w + 0.14, 0.08, 0.26))
	Kit.prism(geo, roof_mat, Vector3(x, y + 0.72, z), Vector3(w + 0.36, 0.46, 1.52))
	_lw_win(geo, x, y + 0.02, z + front * 0.625, front, w - 0.32, 0.56, trim)


## 01. Дом Чернова (ул. Ленина, 3): 4 этажа, приглушённая розовая штукатурка, светлый декор,
## рустованный низ, два эркера на 2–3 этажах, балконы с балконными дверями и балясинами,
## тёмно-серая вальмовая крыша, две кирпичные трубы с оголовками.
static func _house_01(geo: Dictionary) -> Dictionary:
	var x := 128.3
	var z := 75.4
	var w := 12.6
	var d := 8.0
	var h := 12.2
	var front := -1.0
	var fz := z + front * d * 0.5
	var bz := z - front * d * 0.5
	var wall := _lw_mat(geo, "h01_rose", Color(0.62, 0.45, 0.40), "plaster", 2.0, 0.92)
	var trim := _lw_mat(geo, "h01_ivory", Color(0.82, 0.78, 0.70), "plaster", 2.6, 0.9)
	var roof := _lw_mat(geo, "h01_roof", Color(0.22, 0.25, 0.30), "roof", 1.15, 0.82)
	var stone := "stone_warm"
	P.base(geo, x, z, w, d, wall, h, stone, 2.6)
	# Рустованный низ: угловые камни и горизонтальные швы.
	P.quoins(geo, x, z, w, d, 3.0, stone, 0.56, 0.50)
	for ry: float in [1.05, 1.75, 2.45]:
		P.band(geo, stone, x, z, w, d, ry, 0.06)
	# Пояса, венчающий карниз с сухариками.
	P.band(geo, trim, x, z, w, d, 3.12, 0.22)
	P.band(geo, trim, x, z, w, d, 6.10, 0.16)
	P.band(geo, trim, x, z, w, d, 9.00, 0.16)
	P.band(geo, trim, x, z, w, d, 11.86, 0.24)
	Kit.box(geo, trim, Vector3(x, 12.05, z), Vector3(w + 0.50, 0.14, d + 0.50))
	_lw_dentils(geo, trim, x - w * 0.5 + 0.45, x + w * 0.5 - 0.45, 11.82, fz, front)
	_lw_dentils(geo, trim, x - w * 0.5 + 0.45, x + w * 0.5 - 0.45, 11.82, bz, -front)
	# Фасад (-Z), 1 этаж: окна с сандриками и замками, арочный вход в портале.
	for wx: float in [x - 4.6, x - 2.6, x + 2.6, x + 4.6]:
		_lw_win(geo, wx, 1.78, fz, front, 1.0, 1.6, trim)
		_lw_lintel(geo, wx, 1.78, 1.6, fz, front, trim, 1.32)
		_lw_key(geo, wx, 1.78, 1.6, fz, front, trim)
	Kit.door_front(geo, x, fz, front, 1.25, 2.2, "door_brown", trim, false, true, true)
	for side: float in [-1.0, 1.0]:
		_lw_pilaster(geo, x + side * 0.98, 0.45, 3.0, fz, front, trim, 0.28, 0.12)
	Kit.box(geo, trim, Vector3(x, 3.02, fz + front * 0.12), Vector3(2.42, 0.16, 0.28))
	Kit.box(geo, trim, Vector3(x, 3.18, fz + front * 0.16), Vector3(2.66, 0.08, 0.38))
	Kit.lantern(geo, x - 1.14, 2.0, fz, front)
	Kit.lantern(geo, x + 1.14, 2.0, fz, front)
	# Фасад, 2–3 этажи: эркеры по бокам, посередине балконные двери и балконы.
	for side: float in [-1.0, 1.0]:
		var bx := x + side * 3.2
		Kit.box(geo, wall, Vector3(bx, 6.35, fz + front * 0.275), Vector3(2.0, 4.3, 0.55))
		Kit.box(geo, trim, Vector3(bx, 8.50, fz + front * 0.30), Vector3(2.34, 0.18, 0.74))
		Kit.box(geo, trim, Vector3(bx, 4.25, fz + front * 0.30), Vector3(2.26, 0.16, 0.70))
		Kit.box(geo, trim, Vector3(bx, 6.34, fz + front * 0.31), Vector3(2.14, 0.10, 0.68))
		for s2: float in [-1.0, 1.0]:
			Kit.box(geo, trim, Vector3(bx + s2 * 0.94, 6.35, fz + front * 0.30), Vector3(0.12, 4.30, 0.68))
			Kit.box(geo, trim, Vector3(bx + s2 * 0.65, 4.02, fz + front * 0.24), Vector3(0.16, 0.30, 0.34),
				Vector3(front * 0.55, 0.0, 0.0))
		for wy: float in [5.06, 7.58]:
			for b2: float in [-0.46, 0.46]:
				_lw_win(geo, bx + b2, wy, fz + front * 0.55, front, 0.66, 1.50, trim)
	for wx: float in [x - 5.25, x + 5.25]:
		for wy: float in [5.10, 7.70]:
			_lw_win(geo, wx, wy, fz, front, 0.84, 1.62, trim)
			_lw_lintel(geo, wx, wy, 1.62, fz, front, trim, 1.12)
	for wy: float in [5.10, 7.75]:
		var dh := 1.90 if wy < 6.0 else 1.84
		_lw_balcony_door(geo, x, wy, fz, front, 1.04, dh, trim)
		_lw_lintel(geo, x, wy, dh, fz, front, trim, 1.38)
		_lw_key(geo, x, wy, dh, fz, front, trim)
	_lw_balcony_rich(geo, x, 4.10, fz, front, 2.7, 0.82, "iron", stone, trim)
	_lw_balcony_rich(geo, x, 6.82, fz, front, 2.7, 0.82, "iron", stone, trim)
	# Фасад, 4 этаж: пять окон с сандриками и замками.
	for wx: float in [x - 5.0, x - 2.5, x, x + 2.5, x + 5.0]:
		_lw_win(geo, wx, 10.42, fz, front, 0.84, 1.32, trim)
		_lw_lintel(geo, wx, 10.42, 1.32, fz, front, trim, 1.12)
		_lw_key(geo, wx, 10.42, 1.32, fz, front, trim)
	# Дворовый фасад (+Z): вход с козырьком, балкон на 2 этаже, окна.
	for wx: float in [x - 4.4, x - 2.4, x + 2.4, x + 4.4]:
		_lw_win(geo, wx, 1.78, bz, -front, 0.92, 1.58, trim)
		_lw_lintel(geo, wx, 1.78, 1.58, bz, -front, trim, 1.24)
		_lw_key(geo, wx, 1.78, 1.58, bz, -front, trim)
	Kit.door_front(geo, x, bz, -front, 1.15, 2.15, "door_brown", trim, false, true, false)
	Kit.box(geo, "roof_brown", Vector3(x, 2.72, bz + 0.42), Vector3(1.95, 0.08, 0.86), Vector3(-0.22, 0.0, 0.0))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, "wood_dark", Vector3(x + side * 0.92, 2.50, bz + 0.22), Vector3(0.07, 0.60, 0.07), Vector3(-0.70, 0.0, 0.0))
	Kit.lantern(geo, x - 1.02, 2.0, bz, 1.0)
	Kit.lantern(geo, x + 1.02, 2.0, bz, 1.0)
	_lw_balcony_door(geo, x, 5.10, bz, 1.0, 1.0, 1.88, trim)
	_lw_balcony_rich(geo, x, 4.10, bz, 1.0, 2.3, 0.66, "iron", stone, trim)
	for wx: float in [x - 4.4, x - 1.95, x + 1.95, x + 4.4]:
		_lw_win(geo, wx, 5.10, bz, 1.0, 0.84, 1.60, trim)
		_lw_lintel(geo, wx, 5.10, 1.60, bz, 1.0, trim, 1.12)
	for wy: float in [7.72, 10.42]:
		for wx: float in [x - 4.4, x - 2.2, x, x + 2.2, x + 4.4]:
			_lw_win(geo, wx, wy, bz, 1.0, 0.84, 1.46, trim)
			_lw_lintel(geo, wx, wy, 1.46, bz, 1.0, trim, 1.12)
	# Боковые фасады: окна на всех этажах с сандриками.
	for side: float in [-1.0, 1.0]:
		var sx := x + side * w * 0.5
		for wz: float in [z - 1.6, z + 1.6]:
			_lw_win_side(geo, sx, 1.78, wz, side, 0.9, 1.5, trim)
			_lw_lintel_side(geo, sx, 1.78, 1.5, wz, side, trim, 1.16)
		for wy: float in [5.10, 7.72, 10.42]:
			for wz: float in [z - 2.2, z, z + 2.2]:
				_lw_win_side(geo, sx, wy, wz, side, 0.86, 1.5, trim)
				_lw_lintel_side(geo, sx, wy, 1.5, wz, side, trim, 1.12)
	# Водостоки по углам, крыша, две трубы.
	_lw_downpipe(geo, x - w * 0.5 + 0.28, fz + front * 0.09, 11.75)
	_lw_downpipe(geo, x + w * 0.5 - 0.28, fz + front * 0.09, 11.75)
	_lw_downpipe(geo, x - w * 0.5 + 0.28, bz + 0.09, 11.75)
	_lw_downpipe(geo, x + w * 0.5 - 0.28, bz + 0.09, 11.75)
	Kit.hip_roof(geo, roof, x, z, w, d, h, 2.0, 0.55)
	_lw_chimney(geo, x - 3.6, h, z - 1.2, 2.0, "brick_brown", "brick_brown")
	_lw_chimney(geo, x + 3.8, h, z + 1.2, 2.0, "brick_brown", "brick_brown")
	return P.collider("House01", x, z, w, d, 14.6)


## 02. Дом Батова (ул. Ленина, 8): 3 этажа, приглушённый красный кирпич низа, кремовая
## штукатурка верха, светлые пилястры с капителями, арочные окна с архивольтами и замками,
## рустованный кирпичный низ, балконы, тёмно-серая вальмовая крыша со слуховыми окнами,
## две кирпичные трубы с оголовками.
static func _house_02(geo: Dictionary) -> Dictionary:
	var x := 145.1
	var z := 75.9
	var w := 15.0
	var d := 9.0
	var h := 11.4
	var front := -1.0
	var fz := z + front * d * 0.5
	var bz := z - front * d * 0.5
	var wall := _lw_mat(geo, "h02_cream", Color(0.70, 0.63, 0.48), "plaster", 2.0, 0.92)
	var trim := _lw_mat(geo, "h02_ivory", Color(0.84, 0.80, 0.71), "plaster", 2.4, 0.9)
	var brick := _lw_mat(geo, "h02_brick", Color(0.45, 0.21, 0.155), "brick", 1.0, 0.93)
	var roof := _lw_mat(geo, "h02_roof", Color(0.22, 0.25, 0.30), "roof", 1.15, 0.82)
	P.base(geo, x, z, w, d, wall, h, brick, 3.2)
	P.band(geo, trim, x, z, w, d, 3.72, 0.28)
	P.band(geo, trim, x, z, w, d, 7.40, 0.16)
	P.band(geo, trim, x, z, w, d, 11.14, 0.26)
	Kit.box(geo, trim, Vector3(x, 11.32, z), Vector3(w + 0.52, 0.14, d + 0.52))
	_lw_dentils(geo, trim, x - w * 0.5 + 0.5, x + w * 0.5 - 0.5, 11.10, fz, front)
	_lw_dentils(geo, trim, x - w * 0.5 + 0.5, x + w * 0.5 - 0.5, 11.10, bz, -front)
	# Кирпичный низ: светлокаменные угловые камни и шов руста.
	P.quoins(geo, x, z, w, d, 3.55, trim, 0.60, 0.46)
	P.band(geo, trim, x, z, w, d, 0.95, 0.10)
	# Фасад (-Z): арочные окна и арочная дверь в портале.
	for wx: float in [x - 5.2, x - 2.9, x + 2.9, x + 5.2]:
		_lw_win(geo, wx, 1.95, fz, front, 1.05, 1.5, trim)
		_lw_arch(geo, wx, 1.95, 1.5, fz, front, trim, 1.05)
	Kit.door_front(geo, x, fz, front, 1.4, 2.35, "door_brown", trim, false, true, true)
	for side: float in [-1.0, 1.0]:
		_lw_pilaster(geo, x + side * 1.08, 0.50, 3.40, fz, front, trim, 0.26, 0.12)
	Kit.box(geo, trim, Vector3(x, 3.44, fz + front * 0.14), Vector3(2.68, 0.16, 0.30))
	Kit.box(geo, trim, Vector3(x, 3.60, fz + front * 0.18), Vector3(2.88, 0.08, 0.40))
	Kit.lantern(geo, x - 1.22, 2.05, fz, front)
	Kit.lantern(geo, x + 1.22, 2.05, fz, front)
	# Верх: два ряда арочных окон, пилястры с базами и капителями.
	var xs := [x - 5.8, x - 3.45, x - 1.15, x + 1.15, x + 3.45, x + 5.8]
	for wx in xs:
		_lw_win(geo, float(wx), 5.52, fz, front, 0.94, 1.78, trim)
		_lw_arch(geo, float(wx), 5.52, 1.78, fz, front, trim, 0.94)
		_lw_win(geo, float(wx), 8.78, fz, front, 0.94, 1.46, trim)
		_lw_arch(geo, float(wx), 8.78, 1.46, fz, front, trim, 0.94)
	for px: float in [x - 7.15, x - 4.62, x - 2.3, x + 2.3, x + 4.62, x + 7.15]:
		_lw_pilaster(geo, px, 3.92, 10.98, fz, front, trim, 0.34, 0.12)
	_lw_balcony_rich(geo, x, 4.46, fz, front, 3.3, 0.80, "iron", trim, trim)
	# Двор (+Z): арочные окна, дверь с козырьком, балконная дверь.
	var rfront := -front
	for wx: float in [x - 5.2, x - 2.9, x + 2.9, x + 5.2]:
		_lw_win(geo, wx, 1.95, bz, rfront, 1.05, 1.5, trim)
		_lw_arch(geo, wx, 1.95, 1.5, bz, rfront, trim, 1.05)
	Kit.door_front(geo, x, bz, rfront, 1.35, 2.3, "door_brown", trim, false, true, true)
	Kit.box(geo, "roof_brown", Vector3(x, 3.10, bz + 0.44), Vector3(2.3, 0.10, 0.92), Vector3(-0.20, 0.0, 0.0))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, "wood_dark", Vector3(x + side * 1.06, 2.82, bz + 0.24), Vector3(0.08, 0.58, 0.08), Vector3(-0.72, 0.0, 0.0))
	Kit.lantern(geo, x - 1.20, 2.05, bz, rfront)
	Kit.lantern(geo, x + 1.20, 2.05, bz, rfront)
	_lw_balcony_door(geo, x, 5.52, bz, rfront, 1.05, 1.90, trim)
	_lw_balcony_rich(geo, x, 4.52, bz, rfront, 2.5, 0.66, "iron", trim, trim)
	for wx in [x - 4.55, x - 2.25, x + 2.25, x + 4.55]:
		_lw_win(geo, float(wx), 5.52, bz, rfront, 0.94, 1.75, trim)
		_lw_arch(geo, float(wx), 5.52, 1.75, bz, rfront, trim, 0.94)
	for wx: float in [x - 5.6, x - 2.8, x, x + 2.8, x + 5.6]:
		_lw_win(geo, wx, 8.78, bz, rfront, 0.94, 1.46, trim)
		_lw_arch(geo, wx, 8.78, 1.46, bz, rfront, trim, 0.94)
	for px: float in [x - 7.15, x + 7.15]:
		_lw_pilaster(geo, px, 3.92, 10.98, bz, rfront, trim, 0.34, 0.12)
	# Боковые фасады: 3 окна на этаж с сандриками, угловые пилястры.
	for side: float in [-1.0, 1.0]:
		var sx := x + side * w * 0.5
		for wz: float in [z - 2.6, z, z + 2.6]:
			_lw_win_side(geo, sx, 1.95, wz, side, 1.0, 1.5, trim)
			_lw_lintel_side(geo, sx, 1.95, 1.5, wz, side, trim, 1.26)
			_lw_win_side(geo, sx, 5.52, wz, side, 0.95, 1.7, trim)
			_lw_lintel_side(geo, sx, 5.52, 1.7, wz, side, trim, 1.21)
			_lw_win_side(geo, sx, 8.78, wz, side, 0.95, 1.44, trim)
			_lw_lintel_side(geo, sx, 8.78, 1.44, wz, side, trim, 1.21)
		for zs: float in [z - d * 0.5 + 0.22, z + d * 0.5 - 0.22]:
			Kit.box(geo, trim, Vector3(sx + side * 0.04, 7.35, zs), Vector3(0.10, 7.1, 0.34))
	# Водостоки, крыша, слуховые окна, две трубы.
	_lw_downpipe(geo, x - w * 0.5 + 0.30, fz + front * 0.09, 11.0)
	_lw_downpipe(geo, x + w * 0.5 - 0.30, fz + front * 0.09, 11.0)
	_lw_downpipe(geo, x - w * 0.5 + 0.30, bz + 0.09, 11.0)
	_lw_downpipe(geo, x + w * 0.5 - 0.30, bz + 0.09, 11.0)
	Kit.hip_roof(geo, roof, x, z, w, d, h, 2.2, 0.6)
	for dx: float in [-3.9, 3.9]:
		_lw_dormer(geo, x + dx, h + 0.90, z - 3.0, front, 1.28, wall, roof, trim)
	_lw_chimney(geo, x - 4.8, h, z + 1.3, 2.1, brick, brick)
	_lw_chimney(geo, x + 4.8, h, z + 1.1, 2.1, brick, brick)
	var col := P.collider("House02", x, z, w, d, 14.6)
	col["stack"] = Vector3(x + 4.8, h + 2.25, z + 1.1)
	return col


## 03. Доходный дом Гельдта (Октябрьский пр., 22): 3 этажа, приглушённый красный кирпич,
## рустованный серый низ с угловыми камнями, угловая круглая башня с шатром и окулюсом,
## арки 3-го этажа, балкон, карниз с сухариками, слуховые окна, две трубы с оголовками.
static func _house_03(geo: Dictionary) -> Dictionary:
	var x := 163.1
	var z := 75.9
	var w := 15.0
	var d := 9.0
	var h := 10.6
	var front := -1.0
	var fz := z + front * d * 0.5
	var bz := z - front * d * 0.5
	var brick := _lw_mat(geo, "h03_brick", Color(0.43, 0.20, 0.15), "brick", 1.0, 0.93)
	var trim := _lw_mat(geo, "h03_stone", Color(0.78, 0.74, 0.64), "stone", 0.9, 0.9)
	var roof := _lw_mat(geo, "h03_roof", Color(0.20, 0.23, 0.28), "roof", 1.15, 0.82)
	P.base(geo, x, z, w, d, brick, h, "stone", 2.9, 0.50, "stone_dark")
	# Рустованный низ: швы-тяги и светлокаменные угловые камни.
	for ry: float in [1.05, 1.65, 2.25, 2.85]:
		P.band(geo, "stone_dark", x, z, w, d, ry, 0.05)
	P.quoins(geo, x, z, w, d, 3.25, trim, 0.60, 0.50)
	P.band(geo, trim, x, z, w, d, 3.35, 0.26)
	P.band(geo, trim, x, z, w, d, 6.85, 0.16)
	P.band(geo, trim, x, z, w, d, 10.42, 0.26)
	Kit.box(geo, trim, Vector3(x, 10.60, z), Vector3(w + 0.52, 0.14, d + 0.52))
	_lw_dentils(geo, trim, x - w * 0.5 + 0.5, x + w * 0.5 - 0.5, 10.55, fz, front)
	_lw_dentils(geo, trim, x - w * 0.5 + 0.5, x + w * 0.5 - 0.5, 10.55, bz, -front)
	# Фасад (-Z), 1 этаж: арочные окна, арочная дверь в портале с колоннами.
	for wx: float in [x - 4.6, x - 2.4, x + 2.4, x + 4.6]:
		_lw_win(geo, wx, 1.92, fz, front, 1.1, 1.72, trim)
		_lw_arch(geo, wx, 1.92, 1.72, fz, front, trim, 1.1)
	Kit.door_front(geo, x, fz, front, 1.7, 2.35, "wood_dark", trim, false, true, true)
	for side: float in [-1.0, 1.0]:
		_lw_pilaster(geo, x + side * 1.14, 0.50, 3.95, fz, front, trim, 0.30, 0.13)
		Kit.lantern(geo, x + side * 1.42, 2.10, fz, front)
	Kit.box(geo, trim, Vector3(x, 4.02, fz + front * 0.14), Vector3(2.92, 0.18, 0.30))
	Kit.box(geo, trim, Vector3(x, 4.20, fz + front * 0.18), Vector3(3.14, 0.09, 0.40))
	# Верхние этажи: 2-й ряд с сандриками и замками, 3-й — арочный.
	var xs := [x - 4.3, x - 2.15, x, x + 2.15, x + 4.3]
	for wx in xs:
		_lw_win(geo, float(wx), 5.30, fz, front, 0.98, 1.82, trim)
		_lw_lintel(geo, float(wx), 5.30, 1.82, fz, front, trim, 1.26)
		_lw_key(geo, float(wx), 5.30, 1.82, fz, front, trim)
		_lw_win(geo, float(wx), 8.40, fz, front, 0.98, 1.60, trim)
		_lw_arch(geo, float(wx), 8.40, 1.60, fz, front, trim, 0.98)
	for side: float in [-1.0, 1.0]:
		_lw_pilaster(geo, x + side * 7.12, 3.80, 10.35, fz, front, trim, 0.40, 0.12)
	# Угловая круглая башня у левого переднего угла (внутри пятна дома).
	var tx := x - w * 0.5 + 1.15
	var tz := fz + 1.15
	Kit.cyl(geo, brick, Vector3(tx, h * 0.5, tz), 1.3, h, Vector3.ZERO, "cyl")
	Kit.cyl(geo, "stone_dark", Vector3(tx, 0.25, tz), 1.44, 0.50, Vector3.ZERO, "cyl")
	Kit.cyl(geo, trim, Vector3(tx, 3.35, tz), 1.44, 0.26, Vector3.ZERO, "cyl")
	Kit.cyl(geo, trim, Vector3(tx, 6.85, tz), 1.38, 0.18, Vector3.ZERO, "cyl")
	Kit.cyl(geo, trim, Vector3(tx, h - 0.06, tz), 1.50, 0.26, Vector3.ZERO, "cyl")
	Kit.cyl(geo, trim, Vector3(tx, h + 0.14, tz), 1.66, 0.14, Vector3.ZERO, "cyl")
	Kit.cyl(geo, roof, Vector3(tx, h + 1.55, tz), 1.82, 2.80, Vector3.ZERO, "cone")
	Kit.cyl(geo, "brass", Vector3(tx, h + 3.00, tz), 0.035, 0.42)
	Kit.ball(geo, "brass", Vector3(tx, h + 3.24, tz), Vector3(0.09, 0.09, 0.09))
	# Окна башни в плоских каменных пряслах + круглый окулюс наверху.
	for wy: float in [2.0, 5.3, 8.4]:
		var wh := 1.50 if wy < 3.0 else 1.34
		Kit.box(geo, trim, Vector3(tx, wy, tz - 1.26), Vector3(0.94, wh + 0.26, 0.30))
		_lw_win(geo, tx, wy, tz - 1.42, -1.0, 0.60, wh, trim)
		if wy > 3.0:
			_lw_arch(geo, tx, wy, wh, tz - 1.42, -1.0, trim, 0.60)
	Kit.cyl(geo, trim, Vector3(tx, 9.62, tz - 1.28), 0.30, 0.14, Vector3(PI * 0.5, 0.0, 0.0), "cyl8")
	Kit.cyl(geo, "glass", Vector3(tx, 9.62, tz - 1.34), 0.20, 0.10, Vector3(PI * 0.5, 0.0, 0.0), "cyl8")
	# Двор (+Z): 2-й этаж с балконом, 3-й — арочный, внизу служба с козырьком.
	for wx: float in [x - 6.3, x - 4.2, x + 4.2, x + 6.3]:
		_lw_win(geo, wx, 5.30, bz, 1.0, 0.98, 1.80, trim)
		_lw_lintel(geo, wx, 5.30, 1.80, bz, 1.0, trim, 1.26)
		_lw_key(geo, wx, 5.30, 1.80, bz, 1.0, trim)
	_lw_balcony_door(geo, x, 5.30, bz, 1.0, 1.0, 1.94, trim, "wood_dark")
	_lw_balcony_rich(geo, x, 4.30, bz, 1.0, 2.4, 0.68, "iron", trim, trim)
	for wx: float in [x - 2.2, x + 2.2]:
		_lw_win(geo, wx, 5.30, bz, 1.0, 0.98, 1.80, trim)
		_lw_lintel(geo, wx, 5.30, 1.80, bz, 1.0, trim, 1.26)
		_lw_key(geo, wx, 5.30, 1.80, bz, 1.0, trim)
	for wx in xs:
		_lw_win(geo, float(wx), 8.40, bz, 1.0, 0.98, 1.60, trim)
		_lw_arch(geo, float(wx), 8.40, 1.60, bz, 1.0, trim, 0.98)
	for wx: float in [x - 5.2, x - 2.6, x + 2.6, x + 5.2]:
		_lw_win(geo, wx, 1.92, bz, 1.0, 1.05, 1.70, trim)
		_lw_arch(geo, wx, 1.92, 1.70, bz, 1.0, trim, 1.05)
	Kit.door_front(geo, x, bz, 1.0, 1.25, 2.2, "door_brown", trim, true, true, false)
	for side: float in [-1.0, 1.0]:
		_lw_pilaster(geo, x + side * 7.12, 3.80, 10.35, bz, 1.0, trim, 0.40, 0.12)
	# Боковые фасады: левый торец частично занят башней.
	for side: float in [-1.0, 1.0]:
		var sx := x + side * w * 0.5
		var zs: Array = [z - 2.6, z, z + 2.6] if side > 0.0 else [z - 0.8, z + 1.2, z + 3.2]
		for wz in zs:
			_lw_win_side(geo, sx, 1.92, float(wz), side, 0.95, 1.66, trim)
			_lw_lintel_side(geo, sx, 1.92, 1.66, float(wz), side, trim, 1.21)
			_lw_win_side(geo, sx, 5.30, float(wz), side, 0.92, 1.66, trim)
			_lw_lintel_side(geo, sx, 5.30, 1.66, float(wz), side, trim, 1.18)
			_lw_win_side(geo, sx, 8.40, float(wz), side, 0.92, 1.50, trim)
			_lw_lintel_side(geo, sx, 8.40, 1.50, float(wz), side, trim, 1.18)
	# Водостоки, крыша, слуховые окна, две трубы.
	_lw_downpipe(geo, x - w * 0.5 + 0.32, fz + front * 0.09, 10.3)
	_lw_downpipe(geo, x + w * 0.5 - 0.30, fz + front * 0.09, 10.3)
	_lw_downpipe(geo, x - w * 0.5 + 0.32, bz + 0.09, 10.3)
	_lw_downpipe(geo, x + w * 0.5 - 0.30, bz + 0.09, 10.3)
	Kit.hip_roof(geo, roof, x, z, w, d, h, 2.0, 0.6)
	for dx: float in [-4.2, 3.6]:
		_lw_dormer(geo, x + dx, h + 0.78, z - 3.0, front, 1.28, brick, roof, trim)
	_lw_chimney(geo, x - 3.6, h, z + 1.2, 2.0, brick, brick)
	_lw_chimney(geo, x + 4.2, h, z + 1.2, 2.0, brick, brick)
	return P.collider("House03", x, z, w, d, 14.2)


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
		w: float, h: float, trim: String, glass: String = "glass") -> void:
	var glass_key := Kit.glass_for(glass, x_wall + side * 13.0, y, z + 7.0)
	Kit.box(geo, trim, Vector3(x_wall + side * 0.02, y, z), Vector3(0.08, h + 0.22, w + 0.22))
	Kit.box(geo, glass_key, Vector3(x_wall + side * 0.05, y, z), Vector3(0.06, h, w))
	if glass_key == "glass" and w >= 0.6:
		Kit.box(geo, "glass_glint", Vector3(x_wall + side * 0.085, y + h * 0.12, z - w * 0.18),
			Vector3(0.012, h * 0.50, w * 0.20), Vector3(0.42, 0.0, 0.0))
	Kit.box(geo, trim, Vector3(x_wall + side * 0.075, y, z), Vector3(0.035, h, 0.06))
	Kit.box(geo, trim, Vector3(x_wall + side * 0.075, y + h * 0.10, z), Vector3(0.035, 0.06, w))
	Kit.box(geo, trim, Vector3(x_wall + side * 0.06, y - h * 0.5 - 0.10, z), Vector3(0.26, 0.10, w + 0.34))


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


## 04. Гуманитарный лицей (ул. Ленина, 10): 3 этажа, приглушённый серо-бежевый кирпич,
## рустованный цоколь, светлые лопатки-пилястры с базами и капителями, угловые камни,
## карниз с сухариками, наличники с сандриками и замками, входной портал с колоннами,
## фронтоном и лестницей с тумбами, балкон во дворе, слуховые окна, две трубы с оголовками.
static func _house_04(geo: Dictionary) -> Dictionary:
	var x := 179.7
	var z := 75.4
	var w := 11.4
	var d := 8.0
	var h := 10.2
	var front := -1.0
	var fz := z + front * d * 0.5
	var bz := z - front * d * 0.5
	var trim := _lw_mat(geo, "h04_ivory", Color(0.84, 0.80, 0.72), "plaster", 2.6, 0.9)
	var roof := _lw_mat(geo, "h04_roof", Color(0.21, 0.24, 0.29), "roof", 1.15, 0.82)
	var brick := _lw_mat(geo, "h04_brick", Color(0.44, 0.21, 0.155), "brick", 1.0, 0.93)
	# Серо-бежевый кирпич школы: штатный brick_ochre на солнце уходит в оранжевый,
	# а прежний светлый тон выгорал в белый — приглушаем albedo.
	var mats: Dictionary = geo["mats"]
	if not mats.has("brick_grey"):
		var grey := StandardMaterial3D.new()
		grey.albedo_color = Color(0.53, 0.49, 0.40)
		grey.roughness = 0.92
		grey.metallic_specular = 0.10
		grey.cull_mode = BaseMaterial3D.CULL_DISABLED
		Kit.apply_pattern(grey, "brick", 1.0)
		mats["brick_grey"] = grey
	var wall := "brick_grey"
	P.base(geo, x, z, w, d, wall, h, "stone_warm", 0.52, 0.55, "stone_dark")
	# Цоколь с рустом: горизонтальный шов и вертикальные разбивки.
	P.band(geo, "stone_dark", x, z, w, d, 0.81, 0.035)
	for i in 11:
		var jx := x - 5.15 + 1.03 * float(i)
		Kit.box(geo, "stone_dark", Vector3(jx, 0.81, fz + front * 0.03), Vector3(0.035, 0.48, 0.05))
		Kit.box(geo, "stone_dark", Vector3(jx, 0.81, bz - front * 0.03), Vector3(0.035, 0.48, 0.05))
	# Пояса, тёмный подбой и венчающий карниз с сухариками.
	P.band(geo, trim, x, z, w, d, 3.58, 0.14)
	P.band(geo, trim, x, z, w, d, 6.88, 0.14)
	P.band(geo, trim, x, z, w, d, 9.94, 0.18)
	Kit.box(geo, "stone_dark", Vector3(x, 9.79, z), Vector3(w + 0.26, 0.10, d + 0.26))
	Kit.box(geo, trim, Vector3(x, 10.11, z), Vector3(w + 0.50, 0.16, d + 0.50))
	_lw_dentils(geo, trim, x - w * 0.5 + 0.45, x + w * 0.5 - 0.45, 9.89, fz, front)
	_lw_dentils(geo, trim, x - w * 0.5 + 0.45, x + w * 0.5 - 0.45, 9.89, bz, -front)
	# Угловые камни и светлые лопатки-пилястры на обоих главных фасадах.
	P.quoins(geo, x, z, w, d, 9.9, trim, 1.05, 0.58)
	for px: float in [x - 3.33, x - 1.11, x + 1.11, x + 3.33]:
		_lw_pilaster(geo, px, 3.68, 9.66, fz, front, trim, 0.40, 0.10)
		_lw_pilaster(geo, px, 3.68, 9.66, bz, -front, trim, 0.40, 0.10)
	# Фасад (-Z), 1 этаж: крупные окна с сандриками и замками.
	for wx: float in [x - 4.35, x - 2.45, x + 2.45, x + 4.35]:
		_lw_win(geo, wx, 2.10, fz, front, 1.12, 1.80, trim)
		_lw_lintel(geo, wx, 2.10, 1.80, fz, front, trim, 1.44)
		_lw_key(geo, wx, 2.10, 1.80, fz, front, trim)
	# Верхние этажи: ряд из пяти больших окон с наличниками, сандриками и замками.
	for wy: float in [5.25, 8.44]:
		var wh := 1.84 if wy < 6.0 else 1.62
		for wx: float in [x - 4.45, x - 2.22, x, x + 2.22, x + 4.45]:
			_lw_win(geo, wx, wy, fz, front, 1.12, wh, trim)
			_lw_lintel(geo, wx, wy, wh, fz, front, trim, 1.44)
			_lw_key(geo, wx, wy, wh, fz, front, trim)
	# Вход: дверь, стилобат со ступенями и тумбами, две колонны, антаблемент и фронтон.
	Kit.door_front(geo, x, fz, front, 1.5, 2.3, "door_brown", trim, false, false, false)
	Kit.box(geo, "stone_warm", Vector3(x, 0.34, fz + front * 0.85), Vector3(4.5, 0.32, 1.70))
	Kit.box(geo, "stone_warm", Vector3(x, 0.22, fz + front * 1.95), Vector3(4.7, 0.22, 0.52))
	Kit.box(geo, "stone_warm", Vector3(x, 0.11, fz + front * 2.38), Vector3(4.9, 0.12, 0.48))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, "stone_warm", Vector3(x + side * 2.12, 0.86, fz + front * 1.42), Vector3(0.42, 0.72, 0.42))
		Kit.box(geo, trim, Vector3(x + side * 2.12, 1.28, fz + front * 1.42), Vector3(0.54, 0.14, 0.54))
		var cx := x + side * 1.30
		Kit.box(geo, trim, Vector3(cx, 0.58, fz + front * 1.12), Vector3(0.56, 0.16, 0.56))
		Kit.cyl(geo, trim, Vector3(cx, 1.92, fz + front * 1.12), 0.19, 2.52)
		Kit.cyl(geo, trim, Vector3(cx, 3.21, fz + front * 1.12), 0.25, 0.10)
		Kit.box(geo, trim, Vector3(cx, 3.34, fz + front * 1.12), Vector3(0.56, 0.14, 0.56))
		Kit.lantern(geo, x + side * 1.74, 2.15, fz, front)
	Kit.box(geo, trim, Vector3(x, 3.54, fz + front * 0.88), Vector3(4.40, 0.22, 2.00))
	Kit.box(geo, trim, Vector3(x, 3.71, fz + front * 0.92), Vector3(4.66, 0.12, 2.16))
	Kit.box(geo, "stone_dark", Vector3(x, 3.40, fz + front * 1.80), Vector3(4.30, 0.07, 0.10))
	Kit.prism(geo, trim, Vector3(x, 4.14, fz + front * 0.90), Vector3(4.30, 0.60, 1.80))
	Kit.box(geo, "stone_dark", Vector3(x, 4.16, fz + front * 1.78), Vector3(1.10, 0.24, 0.08))
	# Двор (+Z): окна, служебный вход с козырьком, балконная дверь с балконом.
	for wx: float in [x - 3.6, x + 3.6]:
		_lw_win(geo, wx, 2.10, bz, 1.0, 1.05, 1.78, trim)
		_lw_lintel(geo, wx, 2.10, 1.78, bz, 1.0, trim, 1.36)
		_lw_key(geo, wx, 2.10, 1.78, bz, 1.0, trim)
	Kit.door_front(geo, x, bz, 1.0, 1.15, 2.15, "door_brown", trim, false, true, false)
	Kit.box(geo, "roof_brown", Vector3(x, 2.72, bz + 0.42), Vector3(1.95, 0.08, 0.86), Vector3(-0.22, 0.0, 0.0))
	Kit.lantern(geo, x - 1.02, 2.05, bz, 1.0)
	Kit.lantern(geo, x + 1.02, 2.05, bz, 1.0)
	_lw_balcony_door(geo, x, 5.25, bz, 1.0, 1.0, 1.90, trim)
	_lw_balcony_rich(geo, x, 4.28, bz, 1.0, 2.2, 0.64, "iron", "stone_warm", trim)
	for wy: float in [5.25, 8.44]:
		var wh2 := 1.80 if wy < 6.0 else 1.60
		for wx: float in [x - 3.6, x - 1.95, x + 1.95, x + 3.6]:
			_lw_win(geo, wx, wy, bz, 1.0, 0.95, wh2, trim)
			_lw_lintel(geo, wx, wy, wh2, bz, 1.0, trim, 1.26)
			_lw_key(geo, wx, wy, wh2, bz, 1.0, trim)
	# Боковые фасады: по три окна на этаж с сандриками.
	for side: float in [-1.0, 1.0]:
		var sx := x + side * w * 0.5
		for wz: float in [z - 2.1, z, z + 2.1]:
			_lw_win_side(geo, sx, 2.10, wz, side, 0.95, 1.78, trim)
			_lw_lintel_side(geo, sx, 2.10, 1.78, wz, side, trim, 1.21)
			_lw_win_side(geo, sx, 5.25, wz, side, 0.92, 1.76, trim)
			_lw_lintel_side(geo, sx, 5.25, 1.76, wz, side, trim, 1.18)
			_lw_win_side(geo, sx, 8.44, wz, side, 0.92, 1.56, trim)
			_lw_lintel_side(geo, sx, 8.44, 1.56, wz, side, trim, 1.18)
	# Водостоки, крыша со слуховыми окнами, две трубы с оголовками.
	_lw_downpipe(geo, x - w * 0.5 + 0.30, fz + front * 0.09, 9.9)
	_lw_downpipe(geo, x + w * 0.5 - 0.30, fz + front * 0.09, 9.9)
	_lw_downpipe(geo, x - w * 0.5 + 0.30, bz + 0.09, 9.9)
	_lw_downpipe(geo, x + w * 0.5 - 0.30, bz + 0.09, 9.9)
	Kit.hip_roof(geo, roof, x, z, w, d, h, 1.5, 0.45)
	for dx: float in [-2.9, 2.7]:
		_lw_dormer(geo, x + dx, h + 0.42, z - 3.3, front, 1.05, wall, roof, trim)
	_lw_chimney(geo, x - 3.7, h, z + front * 1.05, 1.9, brick, brick)
	_lw_chimney(geo, x + 3.6, h, z + front * 1.05, 1.9, brick, brick)
	return P.collider("House04", x, z, w, d, 13.6)
