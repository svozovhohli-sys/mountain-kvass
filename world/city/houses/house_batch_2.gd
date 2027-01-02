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


## Приглушённые локальные материалы на все четыре дома файла: штатные plaster_ochre /
## plaster_cream и roof_green / roof_slate под солнцем редактора выгорают в лимон,
## белый и мятный. Один ключ = один материал, на дом уходит ≤3 новых.
static func _mute_mats(geo: Dictionary) -> void:
	var mats: Dictionary = geo["mats"]
	var spec := {
		"kv_ochre": [Color(0.64, 0.54, 0.35), "plaster", 2.0, 0.9],
		"kv_honey": [Color(0.71, 0.61, 0.41), "plaster", 2.0, 0.9],
		"kv_cream": [Color(0.70, 0.62, 0.49), "plaster", 2.0, 0.9],
		"kv_trim": [Color(0.79, 0.75, 0.66), "plaster", 2.6, 0.9],
		"kv_roof_green": [Color(0.19, 0.29, 0.22), "roof", 1.15, 0.8],
		"kv_roof_slate": [Color(0.24, 0.26, 0.30), "roof", 1.15, 0.75],
	}
	for key in spec:
		if mats.has(key):
			continue
		var s: Array = spec[key]
		var m := StandardMaterial3D.new()
		m.albedo_color = s[0]
		m.roughness = s[3]
		m.metallic_specular = 0.10
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		Kit.apply_pattern(m, s[1], s[2])
		mats[key] = m


## Кирпичная печная труба: ствол, уступ-пояс, колпак с плитой и две тёмные вьюшки.
static func _lw_chimney(geo: Dictionary, x: float, y_base: float, z: float, height: float) -> void:
	var y := y_base + height
	Kit.box(geo, "brick_red", Vector3(x, y_base + height * 0.5, z), Vector3(0.58, height, 0.58))
	Kit.box(geo, "brick_brown", Vector3(x, y - 0.14, z), Vector3(0.74, 0.12, 0.74))
	Kit.box(geo, "brick_ochre", Vector3(x, y + 0.01, z), Vector3(0.84, 0.10, 0.84))
	Kit.box(geo, "brick_red", Vector3(x, y + 0.17, z), Vector3(0.54, 0.22, 0.54))
	Kit.box(geo, "stone_dark", Vector3(x, y + 0.30, z), Vector3(0.66, 0.05, 0.66))
	for k: float in [-1.0, 1.0]:
		Kit.box(geo, "metal", Vector3(x + k * 0.15, y + 0.345, z), Vector3(0.16, 0.05, 0.16))


## Ряд сухариков (зубчиков) под карнизом по всему периметру.
static func _lw_dentils(geo: Dictionary, mat: String, x: float, z: float, w: float, d: float,
		y: float) -> void:
	var n := int(floor((w - 0.5) / 0.64))
	for i in n + 1:
		var px := x - (w - 0.5) * 0.5 + (w - 0.5) * float(i) / float(maxi(n, 1))
		for sz: float in [-1.0, 1.0]:
			Kit.box(geo, mat, Vector3(px, y, z + sz * (d * 0.5 + 0.05)), Vector3(0.24, 0.15, 0.16))
	var m := int(floor((d - 0.5) / 0.64))
	for i in m + 1:
		var pz := z - (d - 0.5) * 0.5 + (d - 0.5) * float(i) / float(maxi(m, 1))
		for sx: float in [-1.0, 1.0]:
			Kit.box(geo, mat, Vector3(x + sx * (w * 0.5 + 0.05), y, pz), Vector3(0.16, 0.15, 0.24))


## Венчающий сандрик окна: полка, вторая ступень и треугольный фронтончик.
## y_bot — низ полки (кладётся на верх штатного сандрика Kit.window_front).
static func _lw_head(geo: Dictionary, x: float, y_bot: float, wall_z: float, front: float,
		trim: String, width: float, pediment: bool = true) -> void:
	Kit.box(geo, trim, Vector3(x, y_bot + 0.05, wall_z + front * 0.07), Vector3(width, 0.10, 0.24))
	Kit.box(geo, trim, Vector3(x, y_bot + 0.12, wall_z + front * 0.09), Vector3(width + 0.14, 0.045, 0.28))
	if pediment:
		Kit.prism(geo, trim, Vector3(x, y_bot + 0.30, wall_z + front * 0.07), Vector3(width * 0.92, 0.28, 0.22))


## Козырёк над дверью: скатная плита в тон крыши (не рыжая, как в Kit.door_front),
## лобовая доска и два деревянных подкоса.
static func _lw_canopy(geo: Dictionary, x: float, wall_z: float, front: float, y: float,
		w: float, mat: String) -> void:
	Kit.box(geo, mat, Vector3(x, y, wall_z + front * 0.45), Vector3(w, 0.09, 0.95), Vector3(front * 0.24, 0.0, 0.0))
	Kit.box(geo, "kv_trim", Vector3(x, y - 0.09, wall_z + front * 0.90), Vector3(w + 0.06, 0.10, 0.06))
	for side: float in [-1.0, 1.0]:
		Kit.put(geo, "wood_dark", Vector3(x + side * (w * 0.5 - 0.24), y - 0.30, wall_z + front * 0.22),
			Vector3(0.07, 0.58, 0.07), Vector3(front * 0.75, 0.0, 0.0), "box")


## 05. Жилой дом на Некрасова: 2 этажа, тёплая охра, тёплые наличники, зелёные ставни,
## крыльцо под зелёной крышей, приглушённая зелёная двускатная крыша, сухарики, слуховые
## окна на обоих скатах и окна в щипцах, кирпичные трубы с дымниками.
static func _house_05(geo: Dictionary) -> Dictionary:
	var x := 193.7
	var z := 74.9
	var w := 10.2
	var d := 7.0
	var h := 6.8
	var front := -1.0
	var fz := z + front * d * 0.5
	var bz := z - front * d * 0.5
	_mute_mats(geo)
	var wall := "kv_ochre"
	var trim := "kv_trim"
	var roof := "kv_roof_green"
	P.base(geo, x, z, w, d, wall, h, "", 0.0, 0.55, "stone_dark")
	Kit.box(geo, "stone_warm", Vector3(x, 0.62, z), Vector3(w + 0.10, 0.12, d + 0.10))
	P.band(geo, trim, x, z, w, d, 3.34, 0.15)
	P.band(geo, trim, x, z, w, d, 6.34, 0.12)
	_lw_dentils(geo, trim, x, z, w, d, 6.49)
	Kit.box(geo, trim, Vector3(x, 6.60, z), Vector3(w + 0.36, 0.14, d + 0.36))
	Kit.box(geo, trim, Vector3(x, 6.72, z), Vector3(w + 0.58, 0.09, d + 0.58))
	P.pilasters(geo, [x - w * 0.5 + 0.15, x + w * 0.5 - 0.15], 0.68, 6.28, fz, front, trim, 0.30, 0.07)
	P.pilasters(geo, [x - w * 0.5 + 0.15, x + w * 0.5 - 0.15], 0.68, 6.28, bz, -front, trim, 0.30, 0.07)
	# Фасад: крыльцо слева, два окна первого этажа, три окна второго с фронтончиками.
	var px := x - 3.45
	Kit.porch(geo, px, fz, front, 2.4, 1.20, roof, "wood", "wood_light", 2.42)
	Kit.door_front(geo, px, fz, front, 1.05, 2.05, "door_green", trim, false, false, false)
	Kit.lantern(geo, px - 1.05, 2.10, fz, front)
	P.windows_at(geo, [x - 0.25, x + 2.95], 1.90, fz, front, 0.95, 1.45, trim, "shutter_green")
	var upper := [x - 3.45, x - 0.25, x + 2.95]
	P.windows_at(geo, upper, 4.95, fz, front, 0.95, 1.45, trim, "shutter_green")
	for wx: float in upper:
		_lw_head(geo, wx, 4.95 + 0.725 + 0.195, fz, front, trim, 1.56)
	# Боковые фасады: по два окна со ставнями на этаж + окно в щипце.
	for side: float in [-1.0, 1.0]:
		for wy: float in [1.90, 4.95]:
			P.side_windows(geo, x + side * w * 0.5, [z - 1.65, z + 1.65], wy, side, 0.88, 1.3, trim, "shutter_green")
		P.side_windows(geo, x + side * w * 0.5, [z], h + 0.78, side, 0.62, 0.66, trim)
	# Дворовый (солнечный) фасад: окна со ставнями, дверь с козырьком в тон крыши.
	P.windows_at(geo, [x - 3.45, x + 3.45], 1.90, bz, -front, 0.95, 1.45, trim, "shutter_green")
	P.windows_at(geo, [x - 3.45, x, x + 3.45], 4.95, bz, -front, 0.95, 1.45, trim, "shutter_green")
	Kit.door_front(geo, x, bz, -front, 1.0, 2.0, "door_green", trim, false, true, false)
	_lw_canopy(geo, x, bz, -front, 2.45, 1.7, roof)
	P.gable_x_roof(geo, roof, wall, x, z, w, d, h, 2.2, 0.45)
	Kit.box(geo, "roof_dark", Vector3(x, h + 2.21, z), Vector3(w + 0.94, 0.08, 0.20))
	P.dormer(geo, x - 1.3, fz, front, h, 2.2, 0.95, wall, roof, trim)
	P.dormer(geo, x - 1.3, bz, -front, h, 2.2, 0.95, wall, roof, trim)
	# Две кирпичные трубы по диагонали у конька (выше конька h+2.2).
	for off: Vector2 in [Vector2(-2.8, -0.9), Vector2(2.8, 0.9)]:
		_lw_chimney(geo, x + off.x, h, z + off.y, 2.55)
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
	var bz := z - front * d * 0.5
	_mute_mats(geo)
	var wall := "kv_cream"
	var trim := "kv_trim"
	var roof := "kv_roof_slate"
	P.base(geo, x, z, w, d, wall, h, "", 0.0, 0.55, "stone_dark")
	Kit.box(geo, "stone_warm", Vector3(x, 0.62, z), Vector3(w + 0.10, 0.12, d + 0.10))
	P.band(geo, trim, x, z, w, d, 3.45, 0.16)
	P.band(geo, trim, x, z, w, d, 6.72, 0.12)
	P.band(geo, trim, x, z, w, d, 9.54, 0.12)
	_lw_dentils(geo, trim, x, z, w, d, 9.69)
	Kit.box(geo, trim, Vector3(x, 9.80, z), Vector3(w + 0.40, 0.14, d + 0.40))
	Kit.box(geo, trim, Vector3(x, 9.92, z), Vector3(w + 0.62, 0.09, d + 0.62))
	# Лопатки по углам и у входа.
	P.pilasters(geo, [x - 5.28, x + 5.28], 0.68, 9.48, fz, front, trim, 0.34, 0.09)
	P.pilasters(geo, [x - 5.28, x + 5.28], 0.68, 9.48, bz, -front, trim, 0.34, 0.09)
	var dx := x - 0.3
	P.pilasters(geo, [dx - 1.22, dx + 1.22], 0.68, 3.38, fz, front, trim, 0.26, 0.08)
	# Вход: арочная дверь, скатный козырёк в тон крыши, вторая ступень, фонарь.
	Kit.door_front(geo, dx, fz, front, 1.25, 2.2, "door_brown", trim, false, true, true)
	_lw_canopy(geo, dx, fz, front, 2.86, 1.95, roof)
	Kit.box(geo, "stone", Vector3(dx, 0.07, fz + front * 0.98), Vector3(2.3, 0.14, 0.6))
	Kit.lantern(geo, x + 1.35, 2.25, fz, front)
	# 1 этаж: два окна; 2-й: два окна и тёмная балконная дверь; 3-й: три окна с фронтончиками.
	P.windows_at(geo, [x - 3.8, x + 3.8], 1.90, fz, front, 1.05, 1.65, trim)
	P.windows_at(geo, [x - 3.7, x + 3.7], 4.95, fz, front, 1.0, 1.75, trim)
	_lw_win(geo, x, 4.98, fz, front, 0.98, 1.95, trim)
	Kit.balcony(geo, x, 3.95, fz, front, 2.8, 0.95, "iron", "stone_warm")
	var top := [x - 3.6, x, x + 3.6]
	P.windows_at(geo, top, 8.05, fz, front, 1.0, 1.55, trim)
	for wx: float in top:
		_lw_head(geo, wx, 8.05 + 0.775 + 0.195, fz, front, trim, 1.60)
	Kit.hip_roof(geo, roof, x, z, w, d, h, 1.8, 0.5)
	P.dormer(geo, x, fz, front, h, 1.8, 1.0, wall, roof, trim)
	P.dormer(geo, x, bz, -front, h, 1.8, 1.0, wall, roof, trim)
	# Две кирпичные трубы по диагонали на уличном и дворовом скатах.
	for off: Vector2 in [Vector2(-3.6, -1.0), Vector2(3.6, 1.0)]:
		_lw_chimney(geo, x + off.x, h, z + off.y, 2.15)
	for side: float in [-1.0, 1.0]:
		for wy: float in [1.90, 4.95, 8.05]:
			P.side_windows(geo, x + side * w * 0.5, [z - 1.8, z + 1.8], wy, side, 0.9, 1.45, trim)
	# Двор: теперь окна на всех трёх этажах.
	P.rows(geo, [x - 3.5, x, x + 3.5], [1.90, 4.95, 8.05], bz, -front, 1.0, 1.55, trim)
	return P.collider("House06", x, z, w, d, 13.0)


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
	var bz := z - front * d * 0.5
	_mute_mats(geo)
	var trim := "kv_trim"
	var wall := "kv_honey"
	var roof := "kv_roof_slate"
	P.base(geo, x, z, w, d, wall, h, "stone_warm", 3.0, 0.55, "stone_dark")
	P.band(geo, trim, x, z, w, d, 3.60, 0.22)
	P.band(geo, trim, x, z, w, d, 6.55, 0.12)
	P.band(geo, trim, x, z, w, d, 9.45, 0.12)
	P.band(geo, trim, x, z, w, d, 12.12, 0.12)
	_lw_dentils(geo, trim, x, z, w, d, 12.25)
	Kit.box(geo, trim, Vector3(x, 12.33, z), Vector3(w + 0.30, 0.16, d + 0.30))
	Kit.box(geo, trim, Vector3(x, 12.47, z), Vector3(w + 0.52, 0.08, d + 0.52))
	# Руст первого этажа: горизонтальные швы по тёплой каменной кладке.
	for i in 5:
		var ry := 0.85 + 0.50 * float(i)
		Kit.box(geo, "stone", Vector3(x, ry, fz + front * 0.015), Vector3(w - 0.12, 0.07, 0.07))
	# Центральный ризалит (каменный низ, жёлтый верх) + его руст, пояса и пилястры.
	var rz := fz + front * 0.22
	Kit.box(geo, "stone_warm", Vector3(x, 2.075, fz + front * 0.11), Vector3(4.5, 3.05, 0.22))
	Kit.box(geo, wall, Vector3(x, 7.975, fz + front * 0.11), Vector3(4.5, 8.75, 0.22))
	for i in 5:
		var rry := 0.85 + 0.50 * float(i)
		Kit.box(geo, "stone", Vector3(x, rry, rz + front * 0.015), Vector3(4.40, 0.07, 0.07))
	for by: float in [3.60, 6.55, 9.45]:
		Kit.box(geo, trim, Vector3(x, by, rz + front * 0.03), Vector3(4.56, 0.22 if by < 4.0 else 0.14, 0.10))
	P.pilasters(geo, [x - 5.82, x - 3.10, x + 3.10, x + 5.82], 3.72, 12.14, fz, front, trim, 0.34, 0.10)
	P.pilasters(geo, [x - 2.10, x + 2.10], 3.72, 12.14, rz, front, trim, 0.28, 0.09)
	# 1 этаж: окна с прямыми сандриками и арочная дверь в ризалите.
	Kit.door_front(geo, x, rz, front, 1.1, 2.3, "door_brown", trim, false, true, true)
	_lw_canopy(geo, x, rz, front, 2.92, 1.8, roof)
	Kit.lantern(geo, x + 1.15, 2.35, rz, front)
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
	Kit.balcony(geo, x, 3.86, rz, front, 3.5, 0.85, "iron", "stone_warm")
	Kit.balcony(geo, x, 6.86, rz, front, 3.5, 0.85, "iron", "stone_warm")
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
	Kit.box(geo, trim, Vector3(x, 12.50, rz + front * 0.04), Vector3(4.72, 0.24, 0.14))
	Kit.box(geo, wall, Vector3(x, 12.72, rz - front * 0.15), Vector3(3.7, 0.60, 0.50))
	Kit.box(geo, trim, Vector3(x, 13.06, rz - front * 0.15), Vector3(4.0, 0.12, 0.58))
	Kit.prism(geo, trim, Vector3(x, 13.54, rz - front * 0.35), Vector3(3.9, 0.84, 0.90))
	Kit.ball(geo, "glass", Vector3(x, 13.37, rz + front * 0.14), Vector3(0.20, 0.20, 0.06))
	Kit.hip_roof(geo, roof, x, z, w, d, h, 1.9, 0.5)
	# Две кирпичные трубы на уличном скате: ствол, колпак и дымник.
	for cx: float in [x - 3.85, x + 3.75]:
		_lw_chimney(geo, cx, h, z + front * 1.05, 2.10)
	# Боковые фасады: окна на всех этажах и ниши-филёнки под окнами.
	for side: float in [-1.0, 1.0]:
		for wy: float in [1.90, 4.95, 7.90, 10.80]:
			for wz: float in [z - 2.0, z + 2.0]:
				_lw_win_side(geo, x + side * w * 0.5, wy, wz, side, 0.9, 1.5, trim)
	# Дворовый (солнечный) фасад: окна на всех этажах, вход с козырьком и балкон над ним.
	for wx: float in [x - 4.25, x + 4.25]:
		for wy: float in [1.90, 4.95, 7.90, 10.80]:
			_lw_win(geo, wx, wy, bz, -front, 0.9, 1.45, trim)
			_lw_lintel(geo, wx, wy, 1.45, bz, -front, trim, 1.2)
	Kit.door_front(geo, x, bz, -front, 1.05, 2.15, "door_brown", trim, false, true, true)
	_lw_canopy(geo, x, bz, -front, 2.76, 1.75, roof)
	_lw_win(geo, x, 4.72, bz, -front, 0.9, 1.6, trim)
	_lw_lintel(geo, x, 4.72, 1.6, bz, -front, trim, 1.2)
	Kit.balcony(geo, x, 3.82, bz, -front, 2.6, 0.8, "iron", "stone_warm")
	_lw_win(geo, x, 7.90, bz, -front, 0.9, 1.6, trim)
	_lw_lintel(geo, x, 7.90, 1.6, bz, -front, trim, 1.2)
	_lw_win(geo, x, 10.80, bz, -front, 0.9, 1.4, trim)
	_lw_lintel(geo, x, 10.80, 1.4, bz, -front, trim, 1.2)
	Kit.prism(geo, trim, Vector3(x, 11.84, bz - front * 0.09), Vector3(1.20, 0.30, 0.20))
	P.pilasters(geo, [x - 5.82, x + 5.82], 3.72, 12.14, bz, -front, trim, 0.36, 0.10)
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
	var bz := z - front * d * 0.5
	_mute_mats(geo)
	var wall := "kv_ochre"
	var trim := "kv_trim"
	var roof := "kv_roof_green"
	P.base(geo, x, z, w, d, wall, h, "", 0.0, 0.55, "stone_dark")
	Kit.box(geo, "stone_warm", Vector3(x, 0.62, z), Vector3(w + 0.10, 0.12, d + 0.10))
	P.band(geo, trim, x, z, w, d, 3.55, 0.18)
	P.band(geo, trim, x, z, w, d, 6.95, 0.12)
	P.band(geo, trim, x, z, w, d, 9.92, 0.12)
	_lw_dentils(geo, trim, x, z, w, d, 10.05)
	Kit.box(geo, trim, Vector3(x, 10.14, z), Vector3(w + 0.36, 0.14, d + 0.36))
	Kit.box(geo, trim, Vector3(x, 10.27, z), Vector3(w + 0.58, 0.08, d + 0.58))
	# Пилястры с базами и капителями — вынесены за наличники окон 2–3 этажей.
	var pxs := [x - 5.15, x - 2.55, x + 2.55, x + 5.15]
	P.pilasters(geo, pxs, 3.66, 10.0, fz, front, trim, 0.32, 0.12)
	for px: float in pxs:
		Kit.box(geo, trim, Vector3(px, 3.76, fz + front * 0.08), Vector3(0.46, 0.16, 0.20))
		Kit.box(geo, trim, Vector3(px, 9.86, fz + front * 0.08), Vector3(0.48, 0.18, 0.20))
	P.pilasters(geo, [x - 5.15, x + 5.15], 0.68, 9.86, bz, -front, trim, 0.32, 0.10)
	# Фасад: окна 1 этажа с полками, арочная дверь с зелёным козырьком.
	var gxs := [x - 4.1, x - 1.9, x + 1.9, x + 4.1]
	P.windows_at(geo, gxs, 1.90, fz, front, 1.0, 1.65, trim)
	for wx: float in gxs:
		_lw_head(geo, wx, 1.90 + 0.825 + 0.195, fz, front, trim, 1.62, false)
	Kit.door_front(geo, x, fz, front, 1.25, 2.2, "door_brown", trim, false, true, true)
	_lw_canopy(geo, x, fz, front, 2.86, 1.95, roof)
	# 2–3 этажи: окна с сандриками (2-й) и фронтончиками (3-й).
	var xs := [x - 4.0, x - 1.35, x + 1.35, x + 4.0]
	P.rows(geo, xs, [4.95], fz, front, 0.98, 1.7, trim)
	P.rows(geo, xs, [8.15], fz, front, 0.98, 1.5, trim)
	for wx: float in xs:
		_lw_head(geo, wx, 4.95 + 0.85 + 0.195, fz, front, trim, 1.60, false)
		_lw_head(geo, wx, 8.15 + 0.75 + 0.195, fz, front, trim, 1.60, true)
	Kit.hip_roof(geo, roof, x, z, w, d, h, 2.0, 0.5)
	# Две кирпичные трубы по диагонали (фасад на +Z): ствол, колпак и дымник.
	for off: Vector2 in [Vector2(-3.5, -1.2), Vector2(3.5, 1.2)]:
		_lw_chimney(geo, x + off.x, h, z + off.y, 2.2)
	# Боковые фасады: окна на всех трёх этажах.
	for side: float in [-1.0, 1.0]:
		for wy: float in [1.90, 4.95, 8.15]:
			P.side_windows(geo, x + side * w * 0.5, [z - 2.0, z + 2.0], wy, side, 0.9, 1.45, trim)
	# Двор: первый этаж больше не глухой — окна и дверь с козырьком в тон крыши.
	Kit.door_front(geo, x, bz, -front, 1.05, 2.15, "door_brown", trim, false, true, true)
	_lw_canopy(geo, x, bz, -front, 2.76, 1.75, roof)
	P.rows(geo, [x - 3.8, x + 3.8], [1.90], bz, -front, 0.9, 1.45, trim)
	P.rows(geo, [x - 3.8, x, x + 3.8], [4.95, 8.15], bz, -front, 0.9, 1.45, trim)
	for wx: float in [x - 3.8, x, x + 3.8]:
		_lw_head(geo, wx, 8.15 + 0.725 + 0.195, bz, -front, trim, 1.50, false)
	return P.collider("House08", x, z, w, d, 13.2)
