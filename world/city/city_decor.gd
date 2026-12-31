extends RefCounted
## Малое благоустройство центра Пскова (Empire of Kvass): мощение улицы Ленина,
## площади и дорожек Детского парка, газоны, разметка и зебра Октябрьского
## проспекта, ограды с воротами в разрывах домов, болларды, лавки, клумбы,
## гирлянды с баннером, бочки и ящики у лавки/магазина/ярмарки.
## Всё — в один батч по материалам (узел CityDecor), без новых draw calls на объект.

const Kit := preload("res://world/city/house_kit.gd")

const EXTRA_MATS := {
	"paving": [Color(0.86, 0.82, 0.71), 0.95],
	"paving2": [Color(0.90, 0.86, 0.76), 0.95],
	"path": [Color(0.88, 0.84, 0.73), 0.95],
	"lawn": [Color(0.44, 0.60, 0.33), 1.0],
	"lawn_dark": [Color(0.37, 0.53, 0.29), 1.0],
	"paint": [Color(0.93, 0.90, 0.80), 0.85],
	"fence": [Color(0.14, 0.24, 0.17), 0.7],
	"bench_wood": [Color(0.55, 0.36, 0.20), 0.85],
	"flower_red": [Color(0.80, 0.30, 0.34), 0.9],
	"flower_pink": [Color(0.86, 0.50, 0.62), 0.9],
	"cloth_red": [Color(0.66, 0.22, 0.18), 0.9],
	"cloth_blue": [Color(0.22, 0.36, 0.54), 0.9],
	"cloth_green": [Color(0.20, 0.44, 0.29), 0.9],
	"cloth_cream": [Color(0.90, 0.84, 0.68), 0.9],
	"soil": [Color(0.30, 0.22, 0.15), 1.0],
	"crate": [Color(0.56, 0.42, 0.25), 0.9],
	"banner": [Color(0.48, 0.15, 0.12), 0.85],
}

## Ограды в разрывах домов: [x0, x1, z, ворота?].
const FENCES := [
	[134.6, 137.6, 71.4, false], [152.6, 155.6, 71.4, true], [170.6, 174.0, 71.4, false],
	[185.4, 188.6, 71.4, true], [198.8, 201.8, 71.4, false], [212.8, 216.0, 71.4, false],
	[228.0, 232.0, 71.4, true],
	[132.0, 135.0, 33.6, false], [147.0, 150.0, 33.6, true], [161.0, 164.2, 33.6, false],
	[176.2, 179.2, 33.6, false], [190.2, 194.5, 33.6, true], [232.0, 235.0, 33.6, false],
	[247.0, 250.0, 33.6, true], [260.5, 263.5, 33.6, false], [273.5, 278.0, 33.6, false],
	[315.5, 318.1, 48.4, false],
]

## Болларды вдоль южного тротуара у площади и парка: [x, z].
const BOLLARDS := [
	[166.0, 55.0], [170.5, 55.0], [175.0, 55.0], [179.5, 55.0], [184.0, 55.0],
	[210.5, 55.0], [215.0, 55.0], [219.5, 55.0], [224.0, 55.0], [228.5, 55.0], [233.0, 55.0],
	[243.5, 55.0], [248.0, 55.0], [252.5, 55.0], [257.0, 55.0], [261.5, 55.0],
	[266.0, 55.0], [270.5, 55.0], [275.0, 55.0], [279.5, 55.0],
]

## Лавки: [x, z, yaw_градусы]; yaw 0 — спинка на севере, сиденье смотрит на юг;
## yaw 180 — спинка на юге, сиденье смотрит на север. Сиденье — к дорожке/улице,
## спинка — к газону/дому.
const BENCHES := [
	# Улица Ленина (z 62.6..71.3): спинка к домам (север), лицом на улицу (юг).
	[135.9, 70.55, 0.0], [172.6, 70.55, 0.0], [200.1, 70.55, 0.0], [229.8, 70.55, 0.0],
	# Парк: дорожка z 50.6..52.4; северные лавки (z 50.1) — лицом на юг к дорожке,
	# южные (z 52.9) — лицом на север к дорожке.
	[222.0, 50.1, 0.0], [232.0, 50.1, 0.0], [262.0, 50.1, 0.0], [272.0, 50.1, 0.0],
	[227.0, 52.9, 180.0], [267.0, 52.9, 180.0],
	# Сквер у Дома Советов: аллея (z 71.6..73.0) севернее — лавки лицом на север.
	[278.0, 73.7, 180.0], [311.0, 73.7, 180.0], [291.0, 86.0, 180.0],
	# Двор SE-домов: лавка лицом во двор и на проспект (юг), не в стену дома.
	[312.5, 49.7, 0.0],
]


## Наполнение локаций (docs/REVIVAL_PLAN.md, Псков): фонари парка и сквера для
## ночного пула CityZone, гирлянды WindFlags и коллайдеры крупных объектов.
const REVIVAL_LANTERNS: Array = [
	Vector3(246.5, 2.15, 50.1), Vector3(257.0, 2.15, 50.1),
	Vector3(246.5, 2.15, 52.7), Vector3(276.5, 2.15, 52.7),
	Vector3(276.5, 2.15, 73.4), Vector3(316.0, 2.15, 73.4),
]
## [a, b, провис, число флажков] — концы верёвок совпадают с верхом столбов/перголы.
const REVIVAL_GARLANDS: Array = [
	[Vector3(250.0, 2.55, 49.95), Vector3(250.0, 2.55, 53.25), 0.35, 9],
	[Vector3(187.2, 2.72, 41.0), Vector3(202.4, 2.72, 41.0), 0.45, 16],
	[Vector3(288.7, 2.25, 80.75), Vector3(292.3, 2.25, 80.75), 0.25, 7],
]
## Коллайдеры крупного: [форма, x, z, sx, sz, yaw°, высота]. "c" — цилиндр
## (sx = радиус), "b" — коробка (sx × sz).
const REVIVAL_COLLIDERS: Array = [
	["c", 150.6, 67.5, 0.40, 0.40, 0.0, 2.0], ["c", 183.0, 67.5, 0.40, 0.40, 0.0, 2.0],
	["c", 222.0, 67.6, 0.40, 0.40, 0.0, 2.0], ["c", 262.5, 67.3, 0.40, 0.40, 0.0, 2.0],
	["c", 298.0, 67.3, 0.40, 0.40, 0.0, 2.0],
	["c", 265.5, 45.8, 2.2, 2.2, 0.0, 2.6],
	["c", 269.0, 41.9, 1.65, 1.65, 0.0, 2.6],
	["b", 276.0, 48.6, 2.7, 1.1, 0.0, 2.1],
	["b", 269.3, 48.9, 2.0, 2.0, 0.0, 0.35],
	["b", 260.2, 45.2, 0.7, 2.7, 0.0, 1.5],
	["b", 188.2, 46.2, 3.3, 2.1, 0.0, 0.6],
	["b", 207.6, 48.3, 2.3, 2.3, 0.0, 2.1],
	["b", 207.4, 51.1, 2.3, 2.3, 0.0, 2.1],
	["c", 207.6, 39.6, 0.5, 0.5, 0.0, 1.0],
	["b", 166.0, 81.0, 1.9, 0.66, 0.0, 1.0],
	["b", 322.5, 52.4, 1.9, 0.66, 0.0, 1.0],
	["b", 288.6, 78.6, 0.16, 0.16, 0.0, 2.3], ["b", 292.4, 78.6, 0.16, 0.16, 0.0, 2.3],
	["b", 288.6, 80.6, 0.16, 0.16, 0.0, 2.3], ["b", 292.4, 80.6, 0.16, 0.16, 0.0, 2.3],
	["b", 302.0, 79.0, 0.9, 0.9, 0.0, 0.8], ["b", 310.0, 79.2, 0.9, 0.9, 0.0, 0.8],
]


static func build(geo: Dictionary) -> void:
	Kit.ensure_materials(geo)
	var mats: Dictionary = geo["mats"]
	for key in EXTRA_MATS:
		var m := StandardMaterial3D.new()
		m.albedo_color = EXTRA_MATS[key][0]
		m.roughness = float(EXTRA_MATS[key][1])
		m.metallic_specular = 0.12
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if key in ["lawn", "lawn_dark"]:
			Kit.apply_pattern(m, "leaves", 0.9)
		elif key in ["paving", "paving2", "path"]:
			Kit.apply_pattern(m, "stone", 0.7)
		elif key in ["bench_wood", "crate"]:
			Kit.apply_pattern(m, "wood", 2.4)
		elif key == "soil":
			Kit.apply_pattern(m, "plaster", 1.4)
		mats[key] = m
	_paving(geo)
	_road_paint(geo)
	for raw in FENCES:
		_fence(geo, float(raw[0]), float(raw[1]), float(raw[2]), bool(raw[3]))
	for raw in BOLLARDS:
		_bollard(geo, float(raw[0]), float(raw[1]))
	for raw in BENCHES:
		_bench(geo, float(raw[0]), float(raw[1]), float(raw[2]))
	_beds(geo)
	for gx: float in [134.0, 196.0, 286.0]:
		_garland(geo, gx)
	_props(geo)
	_revival(geo)


static func _slab(geo: Dictionary, mat: String, cx: float, cz: float, sx: float, sz: float,
		top_y: float) -> void:
	Kit.box(geo, mat, Vector3(cx, top_y * 0.5, cz), Vector3(sx, top_y, sz))


## Мощение и газоны: пешеходная ул. Ленина (z 62.6..71.3), площадь, дорожки
## парка, южный тротуар, сквер у Дома Советов, газоны у палат и ПсковГУ.
static func _paving(geo: Dictionary) -> void:
	_slab(geo, "paving", 227.0, 66.95, 214.0, 8.7, 0.016)       # ул. Ленина
	_slab(geo, "paving2", 197.75, 47.6, 24.5, 15.2, 0.020)      # Октябрьская площадь
	_slab(geo, "path", 246.0, 51.5, 72.0, 1.8, 0.024)           # дорожка парка
	_slab(geo, "path", 237.4, 47.1, 1.8, 16.2, 0.024)           # поперечная дорожка
	_slab(geo, "paving", 162.0, 36.8, 80.0, 2.0, 0.016)         # южный тротуар
	_slab(geo, "paving", 317.75, 51.3, 32.5, 5.8, 0.016)        # двор у SE-домов
	_slab(geo, "paving", 300.0, 72.3, 68.0, 1.4, 0.016)         # аллея сквера
	_slab(geo, "lawn", 131.65, 47.5, 22.3, 15.0, 0.014)         # газон палат
	_slab(geo, "lawn_dark", 176.75, 46.25, 17.5, 11.5, 0.016)   # холм церкви
	_slab(geo, "lawn", 246.0, 44.8, 72.0, 11.6, 0.014)          # газон парка (север)
	_slab(geo, "lawn", 246.0, 53.8, 72.0, 2.8, 0.014)           # газон парка (юг)
	_slab(geo, "lawn", 300.0, 81.8, 68.0, 20.4, 0.014)          # сквер у Дома Советов
	_slab(geo, "lawn", 217.0, 36.4, 30.0, 5.2, 0.012)           # газон ПсковГУ


## Разметка Октябрьского проспекта: осевые штрихи и зебра у площади (x 187..195).
static func _road_paint(geo: Dictionary) -> void:
	var x := 88.0
	while x + 4.2 <= 330.0:
		Kit.box(geo, "paint", Vector3(x + 2.1, 0.014, 59.0), Vector3(4.2, 0.012, 0.14))
		x += 9.0
	# Зебра: полосы вдоль движения (ось X), повторяются поперёк проезжей части (Z 56..62).
	for i in 7:
		Kit.box(geo, "paint", Vector3(191.0, 0.015, 56.6 + 0.8 * float(i)), Vector3(4.8, 0.012, 0.55))


static func _fence(geo: Dictionary, x0: float, x1: float, z: float, gate: bool) -> void:
	var w := x1 - x0
	var cx := (x0 + x1) * 0.5
	var h := 1.75
	for px: float in [x0 + 0.08, x1 - 0.08]:
		Kit.box(geo, "stone_dark", Vector3(px, h * 0.5 + 0.08, z), Vector3(0.2, h + 0.16, 0.2))
		Kit.box(geo, "stone", Vector3(px, h + 0.22, z), Vector3(0.28, 0.12, 0.28))
	if gate:
		Kit.box(geo, "wood_dark", Vector3(cx, 1.05, z), Vector3(w - 0.44, 1.75, 0.08))
		Kit.box(geo, "wood_light", Vector3(cx, 1.35, z + 0.055), Vector3(w - 0.5, 0.1, 0.05))
		Kit.box(geo, "wood_light", Vector3(cx, 0.55, z + 0.055), Vector3(w - 0.5, 0.1, 0.05))
		Kit.box(geo, "wood", Vector3(cx, 1.05, z + 0.06), Vector3(0.08, 1.75, 0.04))
		return
	Kit.box(geo, "fence", Vector3(cx, 1.42, z), Vector3(w - 0.3, 0.08, 0.06))
	Kit.box(geo, "fence", Vector3(cx, 0.42, z), Vector3(w - 0.3, 0.08, 0.06))
	var n := maxi(1, int((w - 0.36) / 0.26))
	for i in n + 1:
		var px2 := x0 + 0.18 + (w - 0.36) * float(i) / float(n)
		Kit.box(geo, "fence", Vector3(px2, 0.98, z), Vector3(0.075, 1.5, 0.045))


static func _bollard(geo: Dictionary, x: float, z: float) -> void:
	Kit.cyl(geo, "iron", Vector3(x, 0.31, z), 0.09, 0.62)
	Kit.ball(geo, "iron", Vector3(x, 0.67, z), Vector3(0.11, 0.11, 0.11))


static func _bench(geo: Dictionary, x: float, z: float, yaw_deg: float) -> void:
	var yaw := deg_to_rad(yaw_deg)
	var c := cos(yaw)
	var s := sin(yaw)
	var rot := Vector3(0.0, yaw, 0.0)
	var place := func(lx: float, ly: float, lz: float) -> Vector3:
		return Vector3(x + lx * c + lz * s, ly, z - lx * s + lz * c)
	Kit.box(geo, "bench_wood", place.call(0.0, 0.46, 0.02), Vector3(1.7, 0.08, 0.46), rot)
	Kit.box(geo, "bench_wood", place.call(0.0, 0.84, -0.23), Vector3(1.7, 0.42, 0.07), rot)
	for side: float in [-0.72, 0.72]:
		Kit.box(geo, "iron", place.call(side, 0.24, 0.0), Vector3(0.08, 0.48, 0.44), rot)
		Kit.box(geo, "iron", place.call(side, 0.66, -0.22), Vector3(0.06, 0.44, 0.06), rot)


static func _round_bed(geo: Dictionary, x: float, z: float, r: float, mat_a: String, mat_b: String) -> void:
	Kit.cyl(geo, "soil", Vector3(x, 0.07, z), r, 0.14)
	Kit.cyl(geo, "foliage", Vector3(x, 0.17, z), r * 0.86, 0.12)
	for i in 10:
		var a := TAU * float(i) / 10.0
		var rr := r * (0.45 if i % 2 == 0 else 0.68)
		Kit.ball(geo, mat_a if i % 2 == 0 else mat_b,
			Vector3(x + cos(a) * rr, 0.28, z + sin(a) * rr), Vector3(0.13, 0.11, 0.13))
	Kit.ball(geo, mat_b, Vector3(x, 0.30, z), Vector3(0.16, 0.12, 0.16))


static func _rect_bed(geo: Dictionary, cx: float, cz: float, w: float, d: float,
		mat_a: String, mat_b: String) -> void:
	Kit.box(geo, "soil", Vector3(cx, 0.05, cz), Vector3(w, 0.10, d))
	Kit.box(geo, "foliage", Vector3(cx, 0.12, cz), Vector3(w - 0.16, 0.10, d - 0.16))
	var cols := maxi(2, int((w - 0.2) / 0.5))
	var rows_n := maxi(1, int((d - 0.2) / 0.45))
	for i in cols:
		for j in rows_n:
			var px := cx - (w - 0.4) * 0.5 + (w - 0.4) * float(i) / float(maxi(cols - 1, 1))
			var pz := cz - (d - 0.4) * 0.5 + (d - 0.4) * float(j) / float(maxi(rows_n - 1, 1))
			Kit.ball(geo, mat_a if (i + j) % 2 == 0 else mat_b, Vector3(px, 0.23, pz),
				Vector3(0.12, 0.10, 0.12))


static func _beds(geo: Dictionary) -> void:
	_round_bed(geo, 188.6, 51.5, 1.15, "flower_pink", "flowers_yellow")
	_round_bed(geo, 204.4, 51.5, 1.15, "flower_red", "flowers_yellow")
	_rect_bed(geo, 224.0, 53.85, 3.2, 1.1, "flower_red", "flower_pink")
	_rect_bed(geo, 240.2, 48.9, 1.1, 2.4, "flowers_yellow", "flower_red")
	_rect_bed(geo, 274.0, 72.3, 2.8, 1.0, "flower_pink", "flowers_yellow")
	_rect_bed(geo, 298.0, 72.3, 2.8, 1.0, "flowers_yellow", "flower_red")


## Гирлянда флажков через проспект; на x=196 ещё и полотнище-баннер.
static func _garland(geo: Dictionary, x: float) -> void:
	for gz: float in [55.75, 63.35]:
		Kit.cyl(geo, "metal", Vector3(x, 2.35, gz), 0.07, 4.7)
		Kit.ball(geo, "brass", Vector3(x, 4.75, gz), Vector3(0.11, 0.11, 0.11))
	Kit.cyl(geo, "metal", Vector3(x, 4.45, 59.55), 0.018, 7.6, Vector3(PI * 0.5, 0.0, 0.0))
	var colors := ["cloth_red", "cloth_cream", "cloth_blue", "cloth_green", "cloth_cream"]
	for i in 9:
		var fz := 56.3 + float(i) * 0.72
		Kit.box(geo, colors[i % colors.size()], Vector3(x, 4.25, fz), Vector3(0.04, 0.34, 0.34),
			Vector3(PI * 0.25, 0.0, 0.0))
	if is_equal_approx(x, 196.0):
		Kit.box(geo, "banner", Vector3(x, 3.68, 59.0), Vector3(0.05, 0.74, 5.2))
		Kit.box(geo, "cloth_cream", Vector3(x, 4.03, 59.0), Vector3(0.07, 0.05, 5.24))
		Kit.box(geo, "cloth_cream", Vector3(x, 3.33, 59.0), Vector3(0.07, 0.05, 5.24))


static func _barrel(geo: Dictionary, x: float, z: float, y0: float = 0.0) -> void:
	Kit.cyl(geo, "wood", Vector3(x, y0 + 0.43, z), 0.34, 0.86)
	Kit.cyl(geo, "iron", Vector3(x, y0 + 0.24, z), 0.36, 0.07)
	Kit.cyl(geo, "iron", Vector3(x, y0 + 0.62, z), 0.36, 0.07)


static func _crate(geo: Dictionary, x: float, z: float, s: float = 0.6, y0: float = 0.0,
		yaw: float = 0.0) -> void:
	Kit.box(geo, "crate", Vector3(x, y0 + s * 0.5, z), Vector3(s, s, s), Vector3(0.0, yaw, 0.0))
	Kit.box(geo, "wood_dark", Vector3(x, y0 + s * 0.5, z), Vector3(s + 0.02, 0.07, s + 0.02),
		Vector3(0.0, yaw, 0.0))


static func _props(geo: Dictionary) -> void:
	# У лавки города (x=146) и магазина (x=292).
	_barrel(geo, 149.0, 66.2)
	_crate(geo, 149.1, 67.1, 0.6, 0.0, 0.15)
	_crate(geo, 149.1, 67.1, 0.48, 0.62, -0.2)
	_barrel(geo, 288.9, 66.9)
	_crate(geo, 288.8, 67.7, 0.58, 0.0, -0.1)
	_crate(geo, 288.0, 67.6, 0.46, 0.0, 0.3)
	# У ярмарки (x=195.5, z=45.6).
	_barrel(geo, 191.6, 45.6)
	_crate(geo, 191.6, 44.5, 0.55, 0.0, 0.2)
	_barrel(geo, 199.4, 45.6)
	_crate(geo, 199.4, 44.6, 0.55, 0.0, -0.15)


## Наполнение локаций (docs/REVIVAL_PLAN.md, Псков): только визуальный декор
## в общий батч CityDecor; коллизии крупного — в CityZone._build_decor_colliders,
## анимированные гирлянды — WindFlags (CityZone._build_wind_flags).
static func _revival(geo: Dictionary) -> void:
	# Улица Ленина: афишные тумбы, вазоны, урны.
	for p in [Vector2(150.6, 67.5), Vector2(183.0, 67.5), Vector2(222.0, 67.6),
			Vector2(262.5, 67.3), Vector2(298.0, 67.3)]:
		_tumba(geo, p.x, p.y)
	for p in [Vector2(140.5, 67.9), Vector2(206.5, 67.6), Vector2(280.5, 67.7)]:
		_vazon(geo, p.x, p.y)
	for p in [Vector2(134.4, 69.8), Vector2(228.2, 69.9)]:
		_urn(geo, p.x, p.y)
	# Фонарики парка и сквера (днём — эмиссивный плафон, ночью — пул CityZone).
	for p: Vector3 in REVIVAL_LANTERNS:
		_lantern_post(geo, p.x, p.z)
	# Детский парк: карусель, качели, песочница, горка, беседка.
	_carousel(geo, 265.5, 45.8)
	_park_swing(geo, 276.0, 48.6)
	_sandbox(geo, 269.3, 48.9)
	_slide(geo, 260.2, 45.2)
	_gazebo(geo, 269.0, 41.9)
	_garland_pole(geo, 250.0, 49.9)
	_garland_pole(geo, 250.0, 53.3)
	# Октябрьская площадь / ярмарка: сцена, палатки, бочки, корзины.
	_stage(geo, 188.2, 46.2)
	_tent(geo, 207.6, 48.3, "cloth_red")
	_tent(geo, 207.4, 51.1, "cloth_blue")
	_garland_pole(geo, 187.2, 41.0)
	_garland_pole(geo, 202.4, 41.0)
	_barrel(geo, 191.2, 48.4)
	_crate(geo, 190.6, 49.2, 0.5, 0.0, 0.2)
	_barrel(geo, 199.8, 48.3)
	# ПсковГУ: флагшток с клумбой.
	_flagpole(geo, 207.6, 39.6)
	# Дворы: бельё на верёвках, поленницы, корыта.
	_clothesline(geo, 150.2, 154.2, 81.6)
	_clothesline(geo, 205.8, 209.8, 81.4)
	_woodpile(geo, 166.0, 81.0, true)
	_woodpile(geo, 322.5, 52.4, true)
	_tub(geo, 318.6, 52.6)
	_tub(geo, 152.2, 80.6)
	# Сквер у Дома Советов: пергола с гирляндой, шахматные столики.
	_pergola(geo, 290.5, 79.6)
	_chess_table(geo, 302.0, 79.0)
	_chess_table(geo, 310.0, 79.2)


static func _tumba(geo: Dictionary, x: float, z: float) -> void:
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.09, z), 0.42, 0.18)
	Kit.cyl(geo, "wood", Vector3(x, 1.07, z), 0.34, 1.78)
	Kit.cyl(geo, "metal", Vector3(x, 2.0, z), 0.38, 0.10)
	Kit.ball(geo, "brass", Vector3(x, 2.12, z), Vector3(0.12, 0.14, 0.12))
	var cols := ["cloth_cream", "cloth_red", "cloth_blue"]
	for i in 3:
		var a := float(i) * TAU / 3.0 + 0.4
		Kit.box(geo, cols[i], Vector3(x + cos(a) * 0.35, 1.28, z + sin(a) * 0.35),
			Vector3(0.25, 0.34, 0.02), Vector3(0.0, PI * 0.5 - a, 0.0))


static func _vazon(geo: Dictionary, x: float, z: float) -> void:
	Kit.cyl(geo, "stone", Vector3(x, 0.24, z), 0.40, 0.48)
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.50, z), 0.44, 0.06)
	Kit.cyl(geo, "soil", Vector3(x, 0.52, z), 0.34, 0.04)
	Kit.ball(geo, "foliage", Vector3(x, 0.62, z), Vector3(0.34, 0.22, 0.34))
	var cols := ["flower_red", "flowers_yellow", "flower_pink"]
	for i in 6:
		var a := TAU * float(i) / 6.0
		Kit.ball(geo, cols[i % 3], Vector3(x + cos(a) * 0.22, 0.72, z + sin(a) * 0.22),
			Vector3(0.11, 0.10, 0.11))


static func _urn(geo: Dictionary, x: float, z: float) -> void:
	Kit.cyl(geo, "iron", Vector3(x, 0.22, z), 0.17, 0.44)
	Kit.cyl(geo, "metal", Vector3(x, 0.45, z), 0.20, 0.05)


static func _lantern_post(geo: Dictionary, x: float, z: float) -> void:
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.08, z), 0.16, 0.16)
	Kit.cyl(geo, "metal", Vector3(x, 1.0, z), 0.055, 2.0)
	Kit.cyl(geo, "metal", Vector3(x, 1.98, z), 0.17, 0.08)
	Kit.cyl(geo, "lamp", Vector3(x, 2.15, z), 0.13, 0.26)
	Kit.cone(geo, "metal", Vector3(x, 2.36, z), 0.20, 0.12)


static func _garland_pole(geo: Dictionary, x: float, z: float) -> void:
	Kit.cyl(geo, "metal", Vector3(x, 1.3, z), 0.055, 2.6)
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.08, z), 0.16, 0.16)
	Kit.ball(geo, "brass", Vector3(x, 2.64, z), Vector3(0.08, 0.08, 0.08))


static func _carousel(geo: Dictionary, x: float, z: float) -> void:
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.09, z), 2.2, 0.18)
	Kit.cyl(geo, "wood_light", Vector3(x, 0.2, z), 2.0, 0.06)
	Kit.cyl(geo, "metal", Vector3(x, 1.45, z), 0.09, 2.5)
	Kit.cone(geo, "cloth_red", Vector3(x, 2.85, z), 2.35, 0.75)
	Kit.ball(geo, "brass", Vector3(x, 3.28, z), Vector3(0.16, 0.22, 0.16))
	for i in 8:
		var a := TAU * float(i) / 8.0
		Kit.ball(geo, "cloth_cream", Vector3(x + cos(a) * 2.12, 2.44, z + sin(a) * 2.12),
			Vector3(0.16, 0.14, 0.16))
		var a2 := TAU * (float(i) + 0.5) / 8.0
		var sx := x + cos(a2) * 1.55
		var sz := z + sin(a2) * 1.55
		Kit.cyl(geo, "brass", Vector3(sx, 1.35, sz), 0.035, 1.9)
		Kit.box(geo, "cloth_blue" if i % 2 == 0 else "cloth_green",
			Vector3(sx, 0.72, sz), Vector3(0.42, 0.08, 0.26), Vector3(0.0, -a2, 0.0))
		Kit.cyl(geo, "cloth_cream", Vector3(sx, 1.55, sz), 0.09, 0.3)


static func _park_swing(geo: Dictionary, x: float, z: float) -> void:
	for sx in [x - 1.2, x + 1.2]:
		for sz in [z - 0.45, z + 0.45]:
			# Верх ноги сходится к оси качелей (z), а не расходится: иначе
			# A-образные стойки не достают до перекладины.
			var lean := atan(0.45 / 2.04) * (-1.0 if sz > z else 1.0)
			Kit.box(geo, "metal", Vector3(sx, 1.02, (z * 2.0 + sz) * 0.5), Vector3(0.08, 2.04, 0.08),
				Vector3(lean, 0.0, 0.0))
	Kit.cyl(geo, "metal", Vector3(x, 2.06, z), 0.055, 2.6, Vector3(0.0, 0.0, PI * 0.5))
	for rx in [x - 0.45, x + 0.45]:
		Kit.box(geo, "iron", Vector3(rx, 1.3, z), Vector3(0.03, 1.4, 0.03))
	Kit.box(geo, "bench_wood", Vector3(x, 0.56, z), Vector3(1.05, 0.06, 0.34))


static func _sandbox(geo: Dictionary, x: float, z: float) -> void:
	Kit.box(geo, "paving2", Vector3(x, 0.12, z), Vector3(1.86, 0.2, 1.86))
	for s in [-0.95, 0.95]:
		Kit.box(geo, "wood_light", Vector3(x + s, 0.16, z), Vector3(0.1, 0.3, 2.0))
		Kit.box(geo, "wood_light", Vector3(x, 0.16, z + s), Vector3(2.0, 0.3, 0.1))
	Kit.cyl(geo, "cloth_red", Vector3(x + 0.45, 0.34, z - 0.3), 0.14, 0.2)
	Kit.box(geo, "wood_light", Vector3(x - 0.35, 0.24, z + 0.38), Vector3(0.06, 0.04, 0.36),
		Vector3(0.0, 0.5, 0.0))


static func _slide(geo: Dictionary, x: float, z: float) -> void:
	Kit.box(geo, "wood_light", Vector3(x, 1.24, z - 0.9), Vector3(0.72, 0.1, 0.72))
	for sx in [-0.3, 0.3]:
		for sz in [-0.3, 0.3]:
			Kit.box(geo, "wood", Vector3(x + sx, 0.64, z - 0.9 + sz), Vector3(0.08, 1.24, 0.08))
		Kit.box(geo, "metal", Vector3(x + sx, 1.9, z - 0.9), Vector3(0.05, 1.2, 0.05))
	Kit.box(geo, "metal", Vector3(x, 2.5, z - 0.9), Vector3(0.7, 0.05, 0.05))
	Kit.box(geo, "cloth_red", Vector3(x, 0.75, z + 0.2), Vector3(0.52, 0.06, 2.53),
		Vector3(0.39, 0.0, 0.0))
	for sx in [-0.27, 0.27]:
		Kit.box(geo, "wood_light", Vector3(x + sx, 0.81, z + 0.2), Vector3(0.06, 0.16, 2.53),
			Vector3(0.39, 0.0, 0.0))


static func _gazebo(geo: Dictionary, x: float, z: float) -> void:
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.02, z), 1.78, 0.08)
	Kit.cyl(geo, "stone", Vector3(x, 0.08, z), 1.7, 0.16)
	for i in 6:
		var a := TAU * float(i) / 6.0 + 0.26
		Kit.cyl(geo, "wood_light", Vector3(x + cos(a) * 1.5, 1.22, z + sin(a) * 1.5), 0.07, 2.44)
		var am := a + TAU / 12.0
		Kit.box(geo, "wood", Vector3(x + cos(am) * 1.42, 2.28, z + sin(am) * 1.42),
			Vector3(0.08, 0.16, 1.62), Vector3(0.0, -am + PI * 0.5, 0.0))
	Kit.cone(geo, "roof_brown", Vector3(x, 3.05, z), 2.05, 1.15)
	Kit.ball(geo, "brass", Vector3(x, 3.72, z), Vector3(0.12, 0.2, 0.12))
	_bench(geo, x, z + 0.55, 180.0)


static func _stage(geo: Dictionary, x: float, z: float) -> void:
	Kit.box(geo, "wood_dark", Vector3(x, 0.03, z), Vector3(3.3, 0.06, 2.1))
	Kit.box(geo, "wood", Vector3(x, 0.28, z), Vector3(3.2, 0.56, 2.0))
	for px in [-1.5, 1.5]:
		for pz in [-0.85, 0.85]:
			Kit.cyl(geo, "wood_dark", Vector3(x + px, 1.78, z + pz), 0.06, 2.5)
	Kit.box(geo, "wood_dark", Vector3(x, 3.0, z - 0.85), Vector3(3.2, 0.12, 0.12))
	Kit.box(geo, "wood_dark", Vector3(x, 3.0, z + 0.85), Vector3(3.2, 0.12, 0.12))
	Kit.box(geo, "cloth_blue", Vector3(x, 3.12, z), Vector3(3.3, 0.08, 2.0))
	Kit.box(geo, "cloth_cream", Vector3(x, 3.2, z), Vector3(3.34, 0.06, 2.04))
	Kit.box(geo, "cloth_blue", Vector3(x, 2.2, z - 0.9), Vector3(3.1, 1.4, 0.05))
	Kit.box(geo, "brass", Vector3(x, 2.95, z - 0.84), Vector3(1.6, 0.34, 0.06))
	Kit.box(geo, "awning_red", Vector3(x, 2.95, z - 0.87), Vector3(1.4, 0.2, 0.03))
	Kit.box(geo, "wood_light", Vector3(x + 1.85, 0.19, z), Vector3(0.5, 0.38, 1.2))


static func _tent(geo: Dictionary, x: float, z: float, cloth: String) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Kit.cyl(geo, "wood_dark", Vector3(x + sx, 1.05, z + sz), 0.055, 2.1)
	Kit.box(geo, "wood_light", Vector3(x, 0.86, z), Vector3(2.0, 0.08, 0.72))
	Kit.box(geo, "wood", Vector3(x, 0.46, z + 0.3), Vector3(1.9, 0.72, 0.06))
	Kit.box(geo, "cloth_cream", Vector3(x, 0.9, z - 0.38), Vector3(2.05, 0.5, 0.04))
	Kit.prism(geo, cloth, Vector3(x, 2.32, z), Vector3(2.4, 0.62, 2.4))
	for k in 3:
		Kit.box(geo, "cloth_cream", Vector3(x - 0.6 + 0.6 * float(k), 2.03, z - 1.21),
			Vector3(0.3, 0.22, 0.04))
	Kit.cyl(geo, "crate", Vector3(x - 0.5, 1.02, z), 0.2, 0.2)
	Kit.box(geo, "crate", Vector3(x + 0.4, 1.02, z), Vector3(0.42, 0.3, 0.42))


static func _flagpole(geo: Dictionary, x: float, z: float) -> void:
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.16, z), 0.46, 0.32)
	Kit.cyl(geo, "metal", Vector3(x, 3.4, z), 0.055, 6.2)
	Kit.ball(geo, "brass", Vector3(x, 6.56, z), Vector3(0.13, 0.13, 0.13))
	Kit.box(geo, "cloth_blue", Vector3(x + 0.65, 6.0, z), Vector3(1.2, 0.72, 0.03))
	# Рисунок на обеих сторонах полотнища: иначе с +Z флаг был просто синим.
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, "cloth_cream", Vector3(x + 0.65, 6.0, z + side * 0.02), Vector3(0.55, 0.14, 0.03))
		Kit.box(geo, "cloth_red", Vector3(x + 0.65, 6.0, z + side * 0.024), Vector3(0.12, 0.5, 0.03))
	for i in 6:
		var a := TAU * float(i) / 6.0
		Kit.cyl(geo, "soil", Vector3(x + cos(a) * 0.85, 0.15, z + sin(a) * 0.85), 0.42, 0.3)
		Kit.ball(geo, "foliage", Vector3(x + cos(a) * 0.85, 0.34, z + sin(a) * 0.85),
			Vector3(0.36, 0.16, 0.36))
		Kit.ball(geo, "flower_red" if i % 2 == 0 else "flowers_yellow",
			Vector3(x + cos(a) * 0.85, 0.44, z + sin(a) * 0.85), Vector3(0.13, 0.11, 0.13))


static func _clothesline(geo: Dictionary, x0: float, x1: float, z: float) -> void:
	for px in [x0, x1]:
		Kit.cyl(geo, "wood_dark", Vector3(px, 1.1, z), 0.05, 2.2)
		Kit.box(geo, "wood_dark", Vector3(px, 2.12, z), Vector3(0.05, 0.05, 0.7))
	Kit.cyl(geo, "cloth_cream", Vector3((x0 + x1) * 0.5, 2.08, z), 0.012,
		x1 - x0, Vector3(0.0, 0.0, PI * 0.5))
	var cols := ["cloth_cream", "cloth_blue", "cloth_red", "cloth_cream"]
	var w := (x1 - x0 - 0.8) / 4.0
	for i in 4:
		var cx := x0 + 0.4 + w * (float(i) + 0.5)
		Kit.box(geo, cols[i], Vector3(cx, 1.78, z), Vector3(w * 0.72, 0.62, 0.035))


static func _woodpile(geo: Dictionary, cx: float, cz: float, along_x: bool) -> void:
	for row in 4:
		for col in 3:
			var off := (float(col) - 1.0) * 0.36 + (0.08 if row % 2 == 1 else 0.0)
			var y := 0.11 + float(row) * 0.18
			var rot := Vector3(0.0, 0.0, PI * 0.5) if along_x else Vector3(PI * 0.5, 0.0, 0.0)
			var p := Vector3(cx + off, y, cz) if along_x else Vector3(cx, y, cz + off)
			Kit.cyl(geo, "wood_light" if (row + col) % 2 == 0 else "bench_wood",
				p, 0.085, 0.62, rot)
	for s in [-0.58, 0.58]:
		var p := Vector3(cx + s, 0.42, cz) if along_x else Vector3(cx, 0.42, cz + s)
		Kit.box(geo, "wood_dark", p, Vector3(0.08, 0.84, 0.08))


static func _tub(geo: Dictionary, x: float, z: float) -> void:
	Kit.cyl(geo, "wood", Vector3(x, 0.17, z), 0.34, 0.34)
	Kit.cyl(geo, "metal", Vector3(x, 0.27, z), 0.355, 0.05)
	Kit.cyl(geo, "glass", Vector3(x, 0.335, z), 0.29, 0.03)


static func _pergola(geo: Dictionary, x: float, z: float) -> void:
	for px in [-1.9, 1.9]:
		for pz in [-1.0, 1.0]:
			Kit.box(geo, "stone_dark", Vector3(x + px, 0.06, z + pz), Vector3(0.26, 0.12, 0.26))
			Kit.cyl(geo, "wood_light", Vector3(x + px, 1.15, z + pz), 0.08, 2.3)
	for pz in [-1.0, 1.0]:
		Kit.box(geo, "wood_dark", Vector3(x, 2.34, z + pz), Vector3(4.3, 0.14, 0.12))
	for i in 6:
		Kit.box(geo, "wood", Vector3(x - 1.85 + float(i) * 0.74, 2.46, z), Vector3(0.08, 0.1, 2.7))
	Kit.box(geo, "wood_dark", Vector3(x, 2.58, z), Vector3(0.1, 0.07, 2.9))


static func _chess_table(geo: Dictionary, x: float, z: float) -> void:
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.05, z), 0.3, 0.1)
	Kit.cyl(geo, "wood_dark", Vector3(x, 0.38, z), 0.07, 0.76)
	Kit.cyl(geo, "wood_light", Vector3(x, 0.78, z), 0.42, 0.06)
	for i in 4:
		for j in 4:
			# Тёмные клетки — wood_dark: «paint» и «cream» оба светлые, доска слепнет.
			Kit.box(geo, "cream" if (i + j) % 2 == 0 else "wood_dark",
				Vector3(x - 0.21 + 0.14 * float(i), 0.815, z - 0.21 + 0.14 * float(j)),
				Vector3(0.14, 0.02, 0.14))
	Kit.box(geo, "paint", Vector3(x - 0.15, 0.84, z - 0.1), Vector3(0.05, 0.05, 0.05))
	Kit.box(geo, "wood_dark", Vector3(x + 0.12, 0.84, z + 0.08), Vector3(0.05, 0.05, 0.05))
	for cz in [-0.75, 0.75]:
		Kit.cyl(geo, "wood_dark", Vector3(x, 0.2, z + cz), 0.05, 0.4)
		Kit.cyl(geo, "bench_wood", Vector3(x, 0.42, z + cz), 0.2, 0.05)