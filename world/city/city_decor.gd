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
