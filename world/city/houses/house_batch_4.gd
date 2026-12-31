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


## 13. Белый дом: 3 этажа, светлые стены с тёплым кремовым оттенком (рефы h13/01, 04, 06),
## серый рустованный низ, белые пилястры/пояса, портик с фронтоном над арочным входом,
## окна с замковыми камнями и сандриками-фронтончиками, балкон с застеклённой деревянной
## дверью и железной решёткой, серая вальмовая крыша с карнизом на кронштейнах и 2 трубами.
static func _house_13(geo: Dictionary) -> Dictionary:
	var x := 184.7
	var z := 29.8
	var w := 11.0
	var d := 7.6
	var h := 9.8
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	# Стены — светлый тёплый крем: штатный cream на солнце выбивается в чистый белый,
	# поэтому чуть приглушаем тон (один доп. материал в общем батче), чтобы белый декор читался.
	var mats: Dictionary = geo["mats"]
	if not mats.has("plaster_ivory"):
		var ivory := StandardMaterial3D.new()
		ivory.albedo_color = Color(0.74, 0.66, 0.50)
		ivory.roughness = 0.9
		ivory.metallic_specular = 0.12
		ivory.cull_mode = BaseMaterial3D.CULL_DISABLED
		Kit.apply_pattern(ivory, "plaster", 2.0)
		mats["plaster_ivory"] = ivory
	P.base(geo, x, z, w, d, "plaster_ivory", h, "stone_dark", 2.6)
	P.band(geo, trim, x, z, w, d, 3.05, 0.20)
	P.band(geo, trim, x, z, w, d, 6.40, 0.14)
	P.band(geo, trim, x, z, w, d, 9.58, 0.24)
	# Руст низа: светлые блоки по тёмному раствору, с пропусками под окна и дверь.
	var rust_zf := func(x0: float, x1: float, face_z: float, out: float) -> void:
		for k in 6:
			Kit.box(geo, "stone", Vector3(x + (x0 + x1) * 0.5, 0.60 + 0.42 * float(k),
				face_z + out * 0.025), Vector3(x1 - x0, 0.36, 0.05))
	var rust_xf := func(z0: float, z1: float, face_x: float, out: float) -> void:
		for k in 6:
			Kit.box(geo, "stone", Vector3(face_x + out * 0.025, 0.60 + 0.42 * float(k),
				z + (z0 + z1) * 0.5), Vector3(0.05, 0.36, z1 - z0))
	for seg in [[-5.5, -4.73], [-3.57, -2.73], [-1.57, -0.90], [0.90, 1.57],
			[2.73, 3.57], [4.73, 5.5]]:
		rust_zf.call(float(seg[0]), float(seg[1]), fz, front)
	for seg in [[-5.5, -4.325], [-3.075, -0.625], [0.625, 3.075], [4.325, 5.5]]:
		rust_zf.call(float(seg[0]), float(seg[1]), z - d * 0.5, -front)
	for seg in [[-3.8, -2.2], [-1.0, 1.0], [2.2, 3.8]]:
		for side: float in [-1.0, 1.0]:
			rust_xf.call(float(seg[0]), float(seg[1]), x + side * w * 0.5, side)
	# Белые угловые пилястры верхних этажей.
	P.pilasters(geo, [x - w * 0.5 + 0.17, x + w * 0.5 - 0.17], 3.2, 9.46, fz, front, trim, 0.34, 0.10)
	P.pilasters(geo, [x - w * 0.5 + 0.17, x + w * 0.5 - 0.17], 3.2, 9.46, z - d * 0.5, -1.0, trim, 0.34, 0.10)
	for side: float in [-1.0, 1.0]:
		for zs: float in [-1.0, 1.0]:
			Kit.box(geo, trim, Vector3(x + side * (w * 0.5 + 0.05), 6.33, z + zs * (d * 0.5 - 0.17)),
				Vector3(0.10, 6.26, 0.34))
	# Окна: первый этаж, балконный проём, верхние ряды, боковые и дворовые.
	P.windows_at(geo, [x - 4.15, x - 2.15, x + 2.15, x + 4.15], 1.65, fz, front, 0.95, 1.5, trim)
	Kit.door_front(geo, x, fz, front, 1.2, 2.15, "door_brown", trim, false, true, true)
	# Замковые камни над окнами первого этажа.
	for cx: float in [x - 4.15, x - 2.15, x + 2.15, x + 4.15]:
		Kit.box(geo, trim, Vector3(cx, 2.63, fz + front * 0.10), Vector3(0.22, 0.22, 0.12))
	# Портик над входом (рефы h13/01, 05): две белые колонны, антаблемент и фронтон.
	for side: float in [-1.0, 1.0]:
		var cx := x + side * 1.06
		Kit.cyl(geo, trim, Vector3(cx, 1.72, fz + 0.44), 0.105, 2.56)
		Kit.box(geo, trim, Vector3(cx, 0.50, fz + 0.44), Vector3(0.30, 0.14, 0.30))
		Kit.box(geo, trim, Vector3(cx, 2.94, fz + 0.44), Vector3(0.32, 0.14, 0.32))
	Kit.box(geo, trim, Vector3(x, 3.05, fz + 0.22), Vector3(2.70, 0.18, 0.88))
	Kit.prism(geo, trim, Vector3(x, 3.43, fz + 0.25), Vector3(2.66, 0.58, 0.80))
	P.windows_at(geo, [x - 3.7, x + 3.7], 5.25, fz, front, 1.0, 1.75, trim)
	# Балконная дверь: тёмное стекло в деревянных створках с филёнками (не жёлтая заливка).
	Kit.window_front(geo, x, 5.36, fz, front, 0.98, 1.78, trim, "", "glass")
	var dz := fz + front * 0.09
	Kit.box(geo, "door_brown", Vector3(x, 5.36, dz), Vector3(0.08, 1.80, 0.05))
	for ry: float in [4.475, 5.16, 6.245]:
		Kit.box(geo, "door_brown", Vector3(x, ry, dz), Vector3(0.98, 0.09, 0.05))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, "door_brown", Vector3(x + side * 0.44, 5.36, dz), Vector3(0.09, 1.80, 0.05))
		Kit.box(geo, "wood_dark", Vector3(x + side * 0.225, 4.82, dz + front * 0.01), Vector3(0.36, 0.58, 0.04))
		Kit.ball(geo, "brass", Vector3(x + side * 0.07, 5.26, dz + front * 0.045), Vector3(0.028, 0.034, 0.028))
	P.rows(geo, [x - 3.7, x, x + 3.7], [8.2], fz, front, 0.95, 1.45, trim)
	# Белые сандрики-фронтончики над окнами третьего этажа.
	for cx: float in [x - 3.7, x, x + 3.7]:
		Kit.box(geo, trim, Vector3(cx, 9.10, fz + front * 0.06), Vector3(1.40, 0.10, 0.18))
		Kit.prism(geo, trim, Vector3(cx, 9.31, fz + front * 0.05), Vector3(1.34, 0.36, 0.16))
	# Балкон: белая плита и железная решётка, добавлены промежуточные прутья по фасаду и бокам.
	Kit.balcony(geo, x, 4.45, fz, front, 2.7, 0.85, "iron", trim)
	for i in 4:
		Kit.box(geo, "iron", Vector3(x - 1.35 + 2.7 * (float(i) + 0.5) / 4.0, 4.95, fz + front * 0.81),
			Vector3(0.03, 0.84, 0.03))
	for side: float in [-1.0, 1.0]:
		for k in 2:
			Kit.box(geo, "iron", Vector3(x + side * 1.35, 4.95, fz + front * (0.25 + 0.28 * float(k))),
				Vector3(0.03, 0.84, 0.03))
	# Карниз: широкая белая плита и ряд кронштейнов-модильонов под свесом.
	P.band(geo, trim, x, z, w + 0.30, d + 0.30, 9.86, 0.12)
	for i in 11:
		Kit.box(geo, trim, Vector3(x - 4.8 + 9.6 * float(i) / 10.0, 9.745, fz + 0.11),
			Vector3(0.14, 0.12, 0.16))
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.6, z + 1.6], 1.65, side, 0.9, 1.5, trim)
		P.side_windows(geo, x + side * w * 0.5, [z - 1.6, z + 1.6], 5.25, side, 0.9, 1.45, trim)
		P.side_windows(geo, x + side * w * 0.5, [z - 1.6, z + 1.6], 8.2, side, 0.9, 1.4, trim)
	P.windows_at(geo, [x - 3.7, x, x + 3.7], 1.65, z - d * 0.5, -1.0, 0.9, 1.45, trim)
	P.rows(geo, [x - 3.6, x, x + 3.6], [5.25, 8.2], z - d * 0.5, -1.0, 0.9, 1.4, trim)
	Kit.hip_roof(geo, "roof_dark", x, z, w, d, h, 1.8, 0.5)
	# Две трубы: кирпичный ствол, светлая каменная шапка и дымник.
	for cx: float in [x - 3.6, x + 3.5]:
		Kit.chimney(geo, cx, h, z - 1.0, 2.2, "brick_red")
		Kit.box(geo, trim, Vector3(cx, h + 2.32, z - 1.0), Vector3(0.80, 0.10, 0.80))
		Kit.box(geo, "stone_warm", Vector3(cx, h + 2.51, z - 1.0), Vector3(0.38, 0.28, 0.38))
	return P.collider("House13", x, z, w, d, 12.8)


## 14. Доходный дом за ПсковГУ: 3 этажа, пыльно-розовая штукатурка с белым декором
## (рефы h14/01, 04), светлый рустованный низ, центральный ризалит-эркер с широкими
## окнами, пилястрами, атиком с фронтоном и слуховым окуляром, балкон с железной
## решёткой, белые сандрики с кронштейнами, серая вальмовая крыша, 2 трубы.
static func _house_14(geo: Dictionary) -> Dictionary:
	var x := 241.0
	var z := 29.6
	var w := 12.0
	var d := 8.0
	var h := 9.8
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	# Пыльная роза: штатная plaster_rose на солнце уходит в кислотный розовый.
	var mats: Dictionary = geo["mats"]
	if not mats.has("plaster_rose_dusty"):
		var rose := StandardMaterial3D.new()
		rose.albedo_color = Color(0.67, 0.47, 0.41)
		rose.roughness = 0.9
		rose.metallic_specular = 0.12
		rose.cull_mode = BaseMaterial3D.CULL_DISABLED
		Kit.apply_pattern(rose, "plaster", 2.0)
		mats["plaster_rose_dusty"] = rose
	P.base(geo, x, z, w, d, "plaster_rose_dusty", h)
	P.band(geo, trim, x, z, w, d, 3.05, 0.20)
	P.band(geo, trim, x, z, w, d, 6.40, 0.14)
	P.band(geo, trim, x, z, w, d, 9.58, 0.24)
	P.band(geo, trim, x, z, w + 0.30, d + 0.30, 9.86, 0.12)
	# Руст низа: светлые каменные блоки по розовой стене, с пропусками под окна и дверь.
	var rust_zf := func(x0: float, x1: float, face_z: float, out: float) -> void:
		for k in 6:
			Kit.box(geo, "stone_warm", Vector3(x + (x0 + x1) * 0.5, 0.60 + 0.42 * float(k),
				face_z + out * 0.025), Vector3(x1 - x0, 0.36, 0.05))
	var rust_xf := func(z0: float, z1: float, face_x: float, out: float) -> void:
		for k in 6:
			Kit.box(geo, "stone_warm", Vector3(face_x + out * 0.025, 0.60 + 0.42 * float(k),
				z + (z0 + z1) * 0.5), Vector3(0.05, 0.36, z1 - z0))
	for seg in [[-6.0, -5.30], [-4.20, -3.10], [-2.00, -0.85], [0.85, 2.00], [3.10, 4.20], [5.30, 6.0]]:
		rust_zf.call(float(seg[0]), float(seg[1]), fz, front)
	for seg in [[-6.0, -4.75], [-3.65, -1.95], [-0.85, 0.85], [1.95, 3.65], [4.75, 6.0]]:
		rust_zf.call(float(seg[0]), float(seg[1]), z - d * 0.5, -front)
	for seg in [[-4.0, -2.6], [-1.4, 1.4], [2.6, 4.0]]:
		for side: float in [-1.0, 1.0]:
			rust_xf.call(float(seg[0]), float(seg[1]), x + side * w * 0.5, side)
	# Белые пилястры на крыльях задают ритм фасаду.
	P.pilasters(geo, [x - 5.84, x - 3.65, x + 3.65, x + 5.84], 3.2, 9.46, fz, front, trim, 0.30, 0.09)
	P.pilasters(geo, [x - 5.8, x - 2.8, x, x + 2.8, x + 5.8], 3.2, 9.46, z - d * 0.5, -1.0, trim, 0.32, 0.10)
	# 1 этаж: окна с архивольтами, арочная дверь с белой плитой-козырьком.
	var wing_xs := [x - 4.75, x - 2.55, x + 2.55, x + 4.75]
	P.windows_at(geo, wing_xs, 1.65, fz, front, 1.0, 1.5, trim)
	P.arches(geo, wing_xs, 1.65, 1.5, fz, front, 1.0, trim)
	Kit.door_front(geo, x, fz, front, 1.2, 2.15, "door_brown", trim, false, true, true)
	Kit.box(geo, trim, Vector3(x, 2.98, fz + front * 0.30), Vector3(2.30, 0.14, 0.60))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, trim, Vector3(x + side * 1.0, 2.84, fz + front * 0.20), Vector3(0.12, 0.16, 0.44))
	# 2 и 3 этаж на крыльях: окна, белые сандрики с замковыми камнями и кронштейнами.
	P.rows(geo, wing_xs, [4.75], fz, front, 1.0, 1.55, trim)
	P.rows(geo, wing_xs, [8.0], fz, front, 1.0, 1.45, trim)
	for row in [[4.75, 1.55], [8.0, 1.45]]:
		var sy: float = float(row[0]) + float(row[1]) * 0.5 + 0.16
		for cx: float in wing_xs:
			Kit.box(geo, trim, Vector3(cx, sy, fz + front * 0.11), Vector3(1.44, 0.10, 0.22))
			Kit.box(geo, trim, Vector3(cx, sy - 0.02, fz + front * 0.12), Vector3(0.16, 0.20, 0.20))
			for side: float in [-1.0, 1.0]:
				Kit.box(geo, trim, Vector3(cx + side * 0.56, sy - 0.11, fz + front * 0.09),
					Vector3(0.10, 0.16, 0.16))
	# Центральный ризалит-эркер: 2–3 этаж, широкие окна, пилястры, филёнки, атик с фронтоном.
	P.bay(geo, x, 6.30, fz, front, 3.0, 6.30, 0.45, "plaster_rose_dusty", trim,
		[4.75, 8.0], [0.0], 1.55, 1.5)
	var bz := fz + 0.45
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, trim, Vector3(x + side * 1.39, 6.30, bz + front * 0.03), Vector3(0.20, 6.30, 0.08))
	for py: float in [3.62, 6.86]:
		Kit.box(geo, trim, Vector3(x, py, bz + front * 0.03), Vector3(1.72, 0.34, 0.06))
	Kit.box(geo, trim, Vector3(x, 9.60, fz + 0.24), Vector3(3.50, 0.16, 0.94))
	Kit.box(geo, trim, Vector3(x, 9.80, fz + 0.24), Vector3(3.06, 0.24, 0.74))
	Kit.prism(geo, trim, Vector3(x, 10.24, fz + 0.24), Vector3(2.98, 0.64, 0.70))
	Kit.ball(geo, "glass", Vector3(x, 10.13, bz + 0.15), Vector3(0.19, 0.19, 0.05))
	# Балкон 3 этажа перед ризалитом: белая плита, железная решётка.
	Kit.balcony(geo, x, 7.10, bz, front, 1.9, 0.70, "iron", "stone_warm")
	Kit.hip_roof(geo, "roof_dark", x, z, w, d, h, 1.9, 0.5)
	# Две трубы: кирпичный ствол, светлая каменная шапка и дымник.
	for cx: float in [x - 4.3, x + 4.3]:
		Kit.chimney(geo, cx, h, z - 1.0, 2.2, "brick_red")
		Kit.box(geo, trim, Vector3(cx, h + 2.32, z - 1.0), Vector3(0.80, 0.10, 0.80))
		Kit.box(geo, "stone_warm", Vector3(cx, h + 2.51, z - 1.0), Vector3(0.38, 0.28, 0.38))
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 2.0, z + 2.0], 1.65, side, 0.9, 1.5, trim)
		P.side_windows(geo, x + side * w * 0.5, [z - 2.0, z + 2.0], 4.75, side, 0.9, 1.45, trim)
		P.side_windows(geo, x + side * w * 0.5, [z - 2.0, z + 2.0], 8.0, side, 0.9, 1.4, trim)
	P.windows_at(geo, [x - 4.2, x - 1.4, x + 1.4, x + 4.2], 1.65, z - d * 0.5, -1.0, 0.9, 1.45, trim)
	P.rows(geo, [x - 4.2, x - 1.4, x + 1.4, x + 4.2], [4.75, 8.0], z - d * 0.5, -1.0, 0.9, 1.4, trim)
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
	# Две трубы по диагонали у конька: кирпичный ствол, светлая шапка и дымник.
	for off: Vector2 in [Vector2(-2.8, -0.9), Vector2(2.8, 0.9)]:
		Kit.chimney(geo, x + off.x, h, z + off.y, 2.6, "brick_red")
		Kit.box(geo, trim, Vector3(x + off.x, h + 2.72, z + off.y), Vector3(0.80, 0.10, 0.80))
		Kit.box(geo, "stone_warm", Vector3(x + off.x, h + 2.91, z + off.y), Vector3(0.38, 0.28, 0.38))
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z], 1.7, side, 0.85, 1.25, trim)
		P.side_windows(geo, x + side * w * 0.5, [z], 4.8, side, 0.85, 1.25, trim)
	P.rows(geo, [x - 3.4, x, x + 3.4], [1.7, 4.8], z - d * 0.5, -1.0, 0.9, 1.3, trim)
	var col := P.collider("House15", x, z, w, d, 9.2)
	col["stack"] = Vector3(x - 2.8, h + 2.6 + 0.14, z - 0.9)
	return col


## 16. Кирпичный дом: 3 этажа, тёплый красно-коричневый кирпич, серый рустованный низ
## (рефы h16/01, 02, 10), белые наличники/сандрики/угловые камни, архивольты с замковыми
## камнями на 2–3 этажах, белые филёнки под окнами, арочная дверь, тёмная вальмовая
## крыша с карнизом-зубцами и двумя кирпичными трубами с дымниками.
static func _house_16(geo: Dictionary) -> Dictionary:
	var x := 268.5
	var z := 29.7
	var w := 10.0
	var d := 7.8
	var h := 9.8
	var front := 1.0
	var fz := z + front * d * 0.5
	var trim := "white_trim"
	# brick_brown вместо кислотно-охристого brick_ochre: кирпич на солнце не выгорает в оранжевый.
	P.base(geo, x, z, w, d, "brick_brown", h, "stone_dark", 2.6)
	P.band(geo, trim, x, z, w, d, 3.12, 0.20)
	P.band(geo, trim, x, z, w, d, 6.45, 0.14)
	P.band(geo, trim, x, z, w, d, 9.58, 0.24)
	P.band(geo, trim, x, z, w + 0.34, d + 0.34, 9.86, 0.12)
	# Руст низа: светло-серые блоки по тёмному раствору, с пропусками под окна и дверь.
	var rust_zf := func(x0: float, x1: float, face_z: float, out: float) -> void:
		for k in 6:
			Kit.box(geo, "stone", Vector3(x + (x0 + x1) * 0.5, 0.60 + 0.42 * float(k),
				face_z + out * 0.025), Vector3(x1 - x0, 0.36, 0.05))
	var rust_xf := func(z0: float, z1: float, face_x: float, out: float) -> void:
		for k in 6:
			Kit.box(geo, "stone", Vector3(face_x + out * 0.025, 0.60 + 0.42 * float(k),
				z + (z0 + z1) * 0.5), Vector3(0.05, 0.36, z1 - z0))
	for seg in [[-5.0, -4.125], [-2.875, -2.125], [-0.875, 0.37], [1.63, 2.875], [4.125, 5.0]]:
		rust_zf.call(float(seg[0]), float(seg[1]), fz, front)
	for seg in [[-5.0, -4.0], [-2.8, -0.6], [0.6, 2.8], [4.0, 5.0]]:
		rust_zf.call(float(seg[0]), float(seg[1]), z - d * 0.5, -front)
	for seg in [[-3.9, -2.4], [-1.2, 1.2], [2.4, 3.9]]:
		for side: float in [-1.0, 1.0]:
			rust_xf.call(float(seg[0]), float(seg[1]), x + side * w * 0.5, side)
	# Кремовые угловые камни верхних этажей.
	P.quoins(geo, x, z, w, d, 9.4, trim, 0.78, 3.32)
	# Окна: первый этаж, два верхних ряда, боковые и дворовые.
	P.windows_at(geo, [x - 3.5, x - 1.5, x + 3.5], 1.65, fz, front, 0.95, 1.5, trim)
	Kit.door_front(geo, x + 1.0, fz, front, 1.0, 2.05, "door_brown", trim, true, true, true)
	P.rows(geo, [x - 3.5, x, x + 3.5], [5.0], fz, front, 0.95, 1.65, trim)
	P.rows(geo, [x - 3.5, x, x + 3.5], [8.05], fz, front, 0.95, 1.5, trim)
	# Белые архивольты с замковыми камнями над окнами 2 и 3 этажей (рефы h16/01, 03).
	P.arches(geo, [x - 3.5, x, x + 3.5], 5.0, 1.65, fz, front, 0.95, trim)
	P.arches(geo, [x - 3.5, x, x + 3.5], 8.05, 1.5, fz, front, 0.95, trim)
	# Сандрик над окнами первого этажа и белые филёнки под окнами верхних этажей.
	for cx: float in [x - 3.5, x - 1.5, x + 3.5]:
		Kit.box(geo, trim, Vector3(cx, 2.54, fz + front * 0.11), Vector3(1.31, 0.10, 0.20))
		Kit.box(geo, trim, Vector3(cx, 2.55, fz + front * 0.12), Vector3(0.16, 0.20, 0.20))
	for row in [[5.0, 3.66], [8.05, 6.88]]:
		for cx: float in [x - 3.5, x, x + 3.5]:
			Kit.box(geo, trim, Vector3(cx, float(row[1]), fz + front * 0.035), Vector3(0.82, 0.34, 0.07))
	for row in [[x - 3.4, 2.51], [x, 2.51], [x + 3.4, 2.51],
			[x - 3.4, 5.87], [x, 5.87], [x + 3.4, 5.87],
			[x - 3.4, 8.89], [x, 8.89], [x + 3.4, 8.89]]:
		Kit.box(geo, trim, Vector3(float(row[0]), float(row[1]), z - d * 0.5 - 0.11),
			Vector3(1.26, 0.10, 0.20))
	for side: float in [-1.0, 1.0]:
		for zc: float in [z - 1.8, z + 1.8]:
			for row in [[1.65, 1.45, 2.51], [5.0, 1.45, 5.87], [8.05, 1.4, 8.89]]:
				P.side_windows(geo, x + side * w * 0.5, [zc], float(row[0]), side, 0.9, float(row[1]), trim)
				Kit.box(geo, trim, Vector3(x + side * (w * 0.5 + 0.11), float(row[2]), zc),
					Vector3(0.20, 0.10, 1.26))
	P.windows_at(geo, [x - 3.4, x, x + 3.4], 1.65, z - d * 0.5, -1.0, 0.9, 1.45, trim)
	P.rows(geo, [x - 3.4, x, x + 3.4], [5.0, 8.05], z - d * 0.5, -1.0, 0.9, 1.4, trim)
	# Карниз-зубцы под кровлей.
	for i in 15:
		Kit.box(geo, trim, Vector3(x - 4.2 + 8.4 * float(i) / 14.0, 9.75, fz + 0.12),
			Vector3(0.16, 0.12, 0.18))
	Kit.hip_roof(geo, "roof_dark", x, z, w, d, h, 2.0, 0.55)
	# Две трубы: кирпичный ствол, каменный воротник, тёмный колпак и светлый дымник.
	for cx: float in [x - 2.9, x + 2.8]:
		Kit.chimney(geo, cx, h, z - 1.0, 2.0, "brick_red")
		Kit.box(geo, "roof_dark", Vector3(cx, h + 2.22, z - 1.0), Vector3(0.84, 0.10, 0.84))
		Kit.box(geo, trim, Vector3(cx, h + 2.40, z - 1.0), Vector3(0.44, 0.26, 0.44))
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
	# Две трубы по диагонали от центра: кирпичный ствол, светлая шапка и дымник.
	for off: Vector2 in [Vector2(-3.2, -1.1), Vector2(3.2, 1.1)]:
		Kit.chimney(geo, x + off.x, h, z + off.y, 1.9, "brick_red")
		Kit.box(geo, trim, Vector3(x + off.x, h + 2.02, z + off.y), Vector3(0.80, 0.10, 0.80))
		Kit.box(geo, "stone_warm", Vector3(x + off.x, h + 2.21, z + off.y), Vector3(0.38, 0.28, 0.38))
	for side: float in [-1.0, 1.0]:
		P.side_windows(geo, x + side * w * 0.5, [z - 1.9, z + 1.9], 5.2, side, 0.9, 1.45, trim)
		P.side_windows(geo, x + side * w * 0.5, [z - 1.9, z + 1.9], 8.2, side, 0.9, 1.4, trim)
	P.rows(geo, [x - 3.6, x, x + 3.6], [5.2, 8.2], z - d * 0.5, -1.0, 0.9, 1.4, trim)
	return P.collider("House17", x, z, w, d, 13.0)
