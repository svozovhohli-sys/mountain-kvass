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
	# Розовее и темнее прежнего: на солнце (0.86,0.50,0.62) выбивалось в белый.
	"flower_pink": [Color(0.74, 0.34, 0.46), 0.9],
	"cloth_red": [Color(0.66, 0.22, 0.18), 0.9],
	"cloth_blue": [Color(0.22, 0.36, 0.54), 0.9],
	"cloth_green": [Color(0.20, 0.44, 0.29), 0.9],
	"cloth_cream": [Color(0.90, 0.84, 0.68), 0.9],
	"soil": [Color(0.30, 0.22, 0.15), 1.0],
	"crate": [Color(0.56, 0.42, 0.25), 0.9],
	"banner": [Color(0.48, 0.15, 0.12), 0.85],
	# Тёплый песочно-бежевый; 0.78/0.66/0.46 на солнце выбивался в чистый белый.
	"sand": [Color(0.56, 0.42, 0.33), 1.0],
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
	["b", 276.0, 48.6, 2.7, 1.2, 0.0, 2.1],
	["b", 269.3, 48.9, 2.0, 2.0, 0.0, 0.35],
	["b", 260.2, 45.2, 1.5, 2.85, 0.0, 2.3],
	["b", 188.2, 46.2, 4.1, 2.7, 0.0, 0.9],
	["b", 207.6, 48.3, 2.75, 2.85, 0.0, 2.4],
	["b", 207.4, 51.1, 2.75, 2.85, 0.0, 2.4],
	["c", 207.6, 39.6, 0.5, 0.5, 0.0, 1.0],
	["b", 166.0, 81.0, 1.9, 0.66, 0.0, 1.0],
	["b", 322.5, 52.4, 1.9, 0.66, 0.0, 1.0],
	["b", 288.6, 78.6, 0.16, 0.16, 0.0, 2.3], ["b", 292.4, 78.6, 0.16, 0.16, 0.0, 2.3],
	["b", 288.6, 80.6, 0.16, 0.16, 0.0, 2.3], ["b", 292.4, 80.6, 0.16, 0.16, 0.0, 2.3],
	["b", 302.0, 79.0, 0.9, 0.9, 0.0, 0.8], ["b", 310.0, 79.2, 0.9, 0.9, 0.0, 0.8],
]


## Материал из EXTRA_MATS; общий для города и карточек редактора моделей
## (dev_tools/model_cards/decor_lib.gd), чтобы превью совпадало с игрой.
static func make_extra_material(key: String) -> StandardMaterial3D:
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
		# «wood» на крупном масштабе давал волны-зигзаг; plaster — мелкое зерно дерева.
		Kit.apply_pattern(m, "plaster", 2.2)
	elif key == "soil":
		Kit.apply_pattern(m, "plaster", 1.4)
	elif key == "sand":
		# Мелкое зерно вместо крупного «wood»-зигзага timber_honey.
		Kit.apply_pattern(m, "plaster", 1.8)
	return m


static func build(geo: Dictionary) -> void:
	Kit.ensure_materials(geo)
	var mats: Dictionary = geo["mats"]
	for key in EXTRA_MATS:
		mats[key] = make_extra_material(key)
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
		# Две створки: рама из тёмных брусьев, светлые доски с зазорами, укосины
		# с обеих сторон, кованые петли, латунные ручки/засов, пики-гребень сверху.
		var leaf := (w - 0.42) * 0.5
		for side: float in [-1.0, 1.0]:
			var lcx := cx + side * (0.03 + leaf * 0.5)
			var edge := lcx - side * (leaf * 0.5 - 0.045)
			var inner := lcx + side * (leaf * 0.5 - 0.045)
			for sx2: float in [-1.0, 1.0]:
				Kit.box(geo, "wood_dark", Vector3(lcx + sx2 * (leaf * 0.5 - 0.045), 0.97, z),
					Vector3(0.09, 1.60, 0.085))
			for ry: float in [0.22, 1.68]:
				Kit.box(geo, "wood_dark", Vector3(lcx, ry, z), Vector3(leaf - 0.18, 0.10, 0.085))
			var span := leaf - 0.18
			var pw := (span - 4.0 * 0.022) / 5.0
			for k in 5:
				# crate (plaster), а не wood_light: у того на досках крупный зигзаг.
				Kit.box(geo, "crate",
					Vector3(lcx - span * 0.5 + pw * 0.5 + float(k) * (pw + 0.022), 0.95, z),
					Vector3(pw, 1.36, 0.05))
			for bz: float in [0.052, -0.052]:
				var dx := (span - 0.06) * (side if bz > 0.0 else -side)
				Kit.box(geo, "wood", Vector3(lcx, 0.94, z + bz),
					Vector3(sqrt(dx * dx + 1.26 * 1.26), 0.085, 0.045),
					Vector3(0.0, 0.0, atan2(1.26, dx)))
			for cx2: float in [-0.30, 0.30]:
				var ph: float = 0.20 if cx2 != 0.0 else 0.27
				Kit.put(geo, "crate", Vector3(lcx + cx2 * leaf, 1.73 + ph * 0.5, z),
					Vector3(0.30 if cx2 != 0.0 else 0.40, ph, 0.055), Vector3.ZERO, "prism")
			for hy: float in [0.38, 1.50]:
				Kit.box(geo, "iron", Vector3(edge, hy, z), Vector3(0.055, 0.15, 0.09))
				Kit.box(geo, "iron", Vector3(edge + side * 0.17, hy, z + 0.058),
					Vector3(0.38, 0.065, 0.03))
			Kit.box(geo, "iron", Vector3(inner, 1.06, z + 0.058), Vector3(0.075, 0.30, 0.03))
			Kit.box(geo, "brass", Vector3(inner, 1.03, z + 0.09), Vector3(0.09, 0.16, 0.05))
			if side < 0.0:
				Kit.box(geo, "brass", Vector3(inner + 0.04, 1.17, z + 0.075), Vector3(0.24, 0.055, 0.045))
			else:
				Kit.box(geo, "brass", Vector3(inner - 0.01, 0.86, z + 0.075), Vector3(0.055, 0.09, 0.035))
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
	# Сиденье и спинка — по три доски с зазором; спинка наклонена назад на 8°.
	var tilt := deg_to_rad(-8.0)
	for pz: float in [-0.105, 0.045, 0.195]:
		Kit.box(geo, "bench_wood", place.call(0.0, 0.455, pz), Vector3(1.70, 0.045, 0.145), rot)
	for by: float in [0.655, 0.785, 0.915]:
		var bz := -0.235 - (by - 0.60) * tan(-tilt)
		Kit.box(geo, "bench_wood", place.call(0.0, by, bz), Vector3(1.70, 0.115, 0.04),
			Vector3(tilt, yaw, 0.0))
	# Чугунные боковины: задняя стойка-спинка, передняя стойка-подлокотник,
	# царга под сиденье, подлокотник и латунный наконечник.
	for side: float in [-0.72, 0.72]:
		Kit.box(geo, "iron", place.call(side, 0.48, -0.215), Vector3(0.075, 0.96, 0.075), rot)
		Kit.box(geo, "iron", place.call(side, 0.345, 0.21), Vector3(0.075, 0.69, 0.075), rot)
		Kit.box(geo, "iron", place.call(side, 0.69, 0.02), Vector3(0.085, 0.05, 0.50), rot)
		Kit.box(geo, "iron", place.call(side, 0.43, 0.0), Vector3(0.06, 0.075, 0.45), rot)
		Kit.box(geo, "brass", place.call(side, 0.695, 0.245), Vector3(0.095, 0.055, 0.04), rot)
		Kit.box(geo, "iron", place.call(side, 0.723, -0.17), Vector3(0.035, 0.02, 0.035), rot)


## Цветок клумбы: плоские лепестки-коробочки (чуть подняты краями вверх) вокруг
## серединки-ромбика; у жёлтого цветка серединка красная, у остальных — жёлтая.
static func _bloom(geo: Dictionary, petals: String, x: float, y: float, z: float,
		r: float, yaw: float = 0.0, n: int = 4) -> void:
	var eye := "flower_red" if petals == "flowers_yellow" else "flowers_yellow"
	for i in n:
		var a := yaw + TAU * float(i) / float(n)
		Kit.box(geo, petals, Vector3(x + sin(a) * r * 0.56, y, z + cos(a) * r * 0.56),
			Vector3(r * 0.58, 0.022, r), Vector3(-0.22, a, 0.0))
	Kit.box(geo, eye, Vector3(x, y + 0.02, z), Vector3(r * 0.44, 0.05, r * 0.44),
		Vector3(0.0, yaw + PI * 0.25, 0.0))


## Розетка листьев: n узких плоских перьев, поднятых от земли.
static func _leaves(geo: Dictionary, mat: String, x: float, y: float, z: float,
		r: float, yaw: float = 0.0, n: int = 4) -> void:
	for i in n:
		var a := yaw + TAU * float(i) / float(n)
		Kit.box(geo, mat, Vector3(x + sin(a) * r * 0.5, y, z + cos(a) * r * 0.5),
			Vector3(r * 0.42, 0.02, r), Vector3(-0.55, a, 0.0))


## Круглая клумба: каменный бордюр с бортовыми камнями, земля, 4 подушки зелени,
## ярус цветов — низкие у бордюра, средние на подушках, высокие в центре.
static func _round_bed(geo: Dictionary, x: float, z: float, r: float, mat_a: String, mat_b: String) -> void:
	var accent := "flower_red" if mat_a == "flower_pink" else "flower_pink"
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.10, z), r, 0.20)
	Kit.cyl(geo, "soil", Vector3(x, 0.22, z), r * 0.86, 0.08)
	for i in 10:
		var a := TAU * float(i) / 10.0
		Kit.box(geo, "stone" if i % 2 == 0 else "stone_dark",
			Vector3(x + sin(a) * r * 0.93, 0.23, z + cos(a) * r * 0.93),
			Vector3(0.22, 0.10, 0.15), Vector3(0.0, a, 0.0))
	Kit.ball(geo, "foliage", Vector3(x, 0.34, z), Vector3(r * 0.36, 0.17, r * 0.36))
	for i in 3:
		var a := 0.5 + TAU * float(i) / 3.0
		Kit.ball(geo, "lawn_dark" if i == 1 else "foliage",
			Vector3(x + sin(a) * r * 0.52, 0.32, z + cos(a) * r * 0.52),
			Vector3(r * 0.30, 0.14, r * 0.30))
	# Центр: высокий цветок и три вокруг; на подушках — по два (mat_b + акцент);
	# у бордюра — низкие mat_b в розетках листьев.
	_bloom(geo, mat_a, x, 0.55, z, 0.18, 0.3, 5)
	for i in 3:
		var a := 0.9 + TAU * float(i) / 3.0
		_bloom(geo, mat_a, x + sin(a) * r * 0.16, 0.51, z + cos(a) * r * 0.16, 0.14, a)
	for i in 3:
		var a := 0.5 + TAU * float(i) / 3.0
		for k in 2:
			var b := a + (float(k) - 0.5) * 0.42
			_bloom(geo, mat_b if k == 0 else accent, x + sin(b) * r * 0.56, 0.46,
				z + cos(b) * r * 0.56, 0.15 if k == 0 else 0.125, b * 2.3)
	for i in 5:
		var a := TAU * float(i) / 5.0 + 0.2
		var px := x + sin(a) * r * 0.80
		var pz := z + cos(a) * r * 0.80
		_leaves(geo, "lawn_dark" if i % 2 == 0 else "foliage", px, 0.32, pz, 0.26, a, 4)
		_bloom(geo, accent if i % 2 == 0 else mat_b, x + sin(a + 0.6) * r * 0.75, 0.36,
			z + cos(a + 0.6) * r * 0.75, 0.12, a)


## Прямоугольная клумба: бордюр из каменных блоков, 3 вытянутые подушки зелени,
## три цветника в ряд (mat_a / жёлтый / mat_b) и жёлтая кайма вдоль длинных сторон.
static func _rect_bed(geo: Dictionary, cx: float, cz: float, w: float, d: float,
		mat_a: String, mat_b: String) -> void:
	Kit.box(geo, "stone_dark", Vector3(cx, 0.09, cz), Vector3(w, 0.18, d))
	Kit.box(geo, "soil", Vector3(cx, 0.22, cz), Vector3(w - 0.2, 0.08, d - 0.2))
	var nx := maxi(2, int(round(w / 0.5)))
	for i in nx:
		var px := cx - w * 0.5 + w * (float(i) + 0.5) / float(nx)
		for sz: float in [-1.0, 1.0]:
			Kit.box(geo, "stone" if i % 2 == 0 else "stone_dark",
				Vector3(px, 0.24, cz + sz * (d * 0.5 - 0.065)),
				Vector3(w / float(nx) - 0.04, 0.11, 0.13))
	var nz := maxi(1, int(round(d / 0.5)))
	for j in nz:
		var pz := cz - d * 0.5 + d * (float(j) + 0.5) / float(nz)
		for sx: float in [-1.0, 1.0]:
			Kit.box(geo, "stone_dark" if j % 2 == 0 else "stone",
				Vector3(cx + sx * (w * 0.5 - 0.065), 0.24, pz),
				Vector3(0.13, 0.11, d / float(nz) - 0.04))
	Kit.ball(geo, "foliage", Vector3(cx - w * 0.29, 0.32, cz),
		Vector3(w * 0.18, 0.14, d * 0.30))
	Kit.ball(geo, "lawn_dark", Vector3(cx + w * 0.29, 0.32, cz),
		Vector3(w * 0.18, 0.14, d * 0.30))
	Kit.ball(geo, "foliage", Vector3(cx, 0.34, cz),
		Vector3(w * 0.15, 0.15, d * 0.27))
	# Три цветника в ряд: слева mat_a, в центре жёлтый, справа mat_b.
	_bloom(geo, mat_a, cx - w * 0.29, 0.46, cz, 0.17, 0.2, 5)
	for s: float in [-1.0, 1.0]:
		_bloom(geo, mat_a, cx - w * 0.29 + s * 0.28, 0.45, cz + s * d * 0.08, 0.13, s)
	_bloom(geo, "flowers_yellow", cx, 0.51, cz, 0.17, 0.5, 5)
	for s: float in [-1.0, 1.0]:
		_bloom(geo, mat_b, cx + s * 0.22, 0.48, cz - s * d * 0.09, 0.12, s * 1.4)
	_bloom(geo, mat_b, cx + w * 0.29, 0.46, cz, 0.17, 0.7, 5)
	for s: float in [-1.0, 1.0]:
		_bloom(geo, "flowers_yellow", cx + w * 0.29 + s * 0.28, 0.45, cz - s * d * 0.08,
			0.12, s)
	# Жёлтая кайма вдоль бордюра + розетки листьев у концов.
	for sz: float in [-1.0, 1.0]:
		for i in 3:
			var fx := cx + (float(i) - 1.0) * w * 0.27
			_bloom(geo, "flowers_yellow", fx, 0.34, cz + sz * d * 0.32, 0.10, float(i) * 0.8)
		_leaves(geo, "lawn_dark" if sz < 0.0 else "foliage",
			cx + sz * (w * 0.5 - 0.34), 0.32, cz - sz * d * 0.28, 0.24, sz, 4)
		_leaves(geo, "foliage" if sz < 0.0 else "lawn_dark",
			cx - sz * (w * 0.5 - 0.34), 0.32, cz + sz * d * 0.28, 0.24, sz, 4)


static func _beds(geo: Dictionary) -> void:
	_round_bed(geo, 188.6, 51.5, 1.15, "flower_pink", "flowers_yellow")
	_round_bed(geo, 204.4, 51.5, 1.15, "flower_red", "flowers_yellow")
	_rect_bed(geo, 224.0, 53.85, 3.2, 1.1, "flower_red", "flower_pink")
	_rect_bed(geo, 240.2, 48.9, 1.1, 2.4, "flowers_yellow", "flower_red")
	_rect_bed(geo, 274.0, 72.3, 2.8, 1.0, "flower_pink", "flowers_yellow")
	_rect_bed(geo, 298.0, 72.3, 2.8, 1.0, "flowers_yellow", "flower_red")


## Гирлянда флажков через проспект; на x=196 ещё и полотнище-баннер.
static func _garland(geo: Dictionary, x: float) -> void:
	var z0 := 55.75
	var z1 := 63.35
	# Столбы: каменная база, чугунный стакан, латунные пояса и навершие-шишка.
	for gz: float in [z0, z1]:
		Kit.cyl(geo, "stone_dark", Vector3(x, 0.14, gz), 0.18, 0.28)
		Kit.cyl(geo, "iron", Vector3(x, 0.34, gz), 0.11, 0.12)
		Kit.cyl(geo, "metal", Vector3(x, 2.45, gz), 0.065, 4.30)
		Kit.cyl(geo, "brass", Vector3(x, 0.62, gz), 0.085, 0.07)
		Kit.ball(geo, "brass", Vector3(x, 4.64, gz), Vector3(0.10, 0.12, 0.10))
		Kit.cone(geo, "brass", Vector3(x, 4.80, gz), 0.05, 0.16)
	# Провисающий трос: 4 сегмента по параболе (провис 0.34 в середине).
	var pts: Array = []
	for i in 5:
		var t := float(i) / 4.0
		pts.append(Vector3(x, 4.56 - 1.36 * t * (1.0 - t), lerpf(z0, z1, t)))
	for i in 4:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d := b - a
		Kit.cyl(geo, "iron", (a + b) * 0.5, 0.02, d.length(),
			Vector3(atan2(d.z, d.y), 0.0, 0.0))
	# 11 треугольных вымпелов с каймой; верхний край — на тросе.
	var colors := ["cloth_red", "cloth_cream", "cloth_blue", "cloth_green", "cloth_cream"]
	for i in 11:
		var t := (float(i) + 0.5) / 11.0
		var fy := 4.56 - 1.36 * t * (1.0 - t) - 0.02
		var fz := lerpf(z0, z1, t)
		var col: String = colors[i % colors.size()]
		Kit.put(geo, col, Vector3(x, fy - 0.22, fz), Vector3(0.34, 0.44, 0.025),
			Vector3(0.0, PI * 0.5, PI), "prism")
		Kit.box(geo, "cloth_red" if col == "cloth_cream" else "cloth_cream",
			Vector3(x, fy - 0.06, fz), Vector3(0.034, 0.085, 0.34))
	if is_equal_approx(x, 196.0):
		var bz := 59.0
		# Баннер висит ниже троса, чтобы вымпелы над ним читались.
		var by := 3.46
		# Баннер: три полотнища, герб-ромб и пояс ромбов на обеих сторонах,
		# бахрома-кисти по низу, два подвеса к тросу.
		Kit.box(geo, "banner", Vector3(x, by, bz), Vector3(0.05, 0.78, 5.2))
		Kit.box(geo, "cloth_cream", Vector3(x, by + 0.40, bz), Vector3(0.075, 0.07, 5.28))
		Kit.box(geo, "cloth_cream", Vector3(x, by - 0.40, bz), Vector3(0.075, 0.07, 5.28))
		for dz: float in [-1.72, 1.72]:
			Kit.box(geo, "cloth_cream", Vector3(x, by, bz + dz), Vector3(0.07, 0.78, 0.12))
		for side: float in [-1.0, 1.0]:
			Kit.box(geo, "cloth_cream", Vector3(x + side * 0.038, by, bz),
				Vector3(0.03, 0.42, 0.42), Vector3(PI * 0.25, 0.0, 0.0))
			Kit.box(geo, "banner", Vector3(x + side * 0.048, by, bz),
				Vector3(0.03, 0.22, 0.22), Vector3(PI * 0.25, 0.0, 0.0))
			Kit.box(geo, "brass", Vector3(x + side * 0.056, by, bz),
				Vector3(0.03, 0.10, 0.10), Vector3(PI * 0.25, 0.0, 0.0))
			for dz: float in [-1.25, -0.62, 0.62, 1.25]:
				Kit.box(geo, "cloth_cream", Vector3(x + side * 0.036, by, bz + dz),
					Vector3(0.03, 0.15, 0.15), Vector3(PI * 0.25, 0.0, 0.0))
		for i in 9:
			var tz := bz - 2.2 + float(i) * 0.55
			Kit.box(geo, "brass", Vector3(x, by - 0.445, tz), Vector3(0.045, 0.045, 0.045))
			Kit.box(geo, "cloth_cream" if i % 2 == 0 else "brass",
				Vector3(x, by - 0.54, tz), Vector3(0.035, 0.14, 0.035))
		for dz: float in [-1.5, 1.5]:
			var t := (bz + dz - z0) / (z1 - z0)
			var ry := 4.56 - 1.36 * t * (1.0 - t)
			var h := ry - (by + 0.43)
			Kit.cyl(geo, "iron", Vector3(x, (by + 0.43) + h * 0.5, bz + dz), 0.02, h,
				Vector3.ZERO, "cyl8")


static func _barrel(geo: Dictionary, x: float, z: float, y0: float = 0.0) -> void:
	# Клёпки: 12 вертикальных дощечек вкруговую (чередование тёплого и светлого тона),
	# три обруча, утопленная крышка с затычкой, латунный кран внизу.
	for i in 12:
		var a := TAU * float(i) / 12.0
		Kit.box(geo, "crate" if i % 2 == 0 else "bench_wood",
			Vector3(x + sin(a) * 0.305, y0 + 0.43, z + cos(a) * 0.305),
			Vector3(0.185, 0.86, 0.055), Vector3(0.0, a, 0.0))
	for hy: float in [0.16, 0.43, 0.72]:
		Kit.cyl(geo, "iron", Vector3(x, y0 + hy, z), 0.36, 0.065)
	Kit.cyl(geo, "bench_wood", Vector3(x, y0 + 0.845, z), 0.30, 0.05)
	Kit.cyl(geo, "brass", Vector3(x + 0.11, y0 + 0.885, z - 0.08), 0.045, 0.05,
		Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "brass", Vector3(x + 0.35, y0 + 0.22, z), 0.032, 0.14,
		Vector3(0.0, 0.0, PI * 0.5), "cyl8")
	Kit.box(geo, "brass", Vector3(x + 0.43, y0 + 0.26, z), Vector3(0.03, 0.10, 0.03))


static func _crate(geo: Dictionary, x: float, z: float, s: float = 0.6, y0: float = 0.0,
		yaw: float = 0.0) -> void:
	var cs := cos(yaw)
	var sn := sin(yaw)
	var rot := Vector3(0.0, yaw, 0.0)
	# Полозья-поддон 0.02: верх ящика = y0 + s + 0.02, стопка встаёт без зазора.
	for lz: float in [-s * 0.3, s * 0.3]:
		Kit.box(geo, "wood_dark", Vector3(x + lz * sn, y0 + 0.01, z + lz * cs),
			Vector3(s, 0.02, 0.06), rot)
	var by := y0 + 0.02
	# Тёмная «внутренность» видна в зазорах между планками.
	Kit.box(geo, "wood_dark", Vector3(x, by + s * 0.5, z), Vector3(s - 0.04, s - 0.02, s - 0.04), rot)
	var pw := (s - 0.06) / 3.0
	for k in 4:
		var ay := yaw + PI * 0.5 * float(k)
		for j in 3:
			Kit.box(geo, "crate" if j != 1 else "bench_wood",
				Vector3(x + s * 0.5 * sin(ay), by + 0.03 + pw * (float(j) + 0.5),
					z + s * 0.5 * cos(ay)),
				Vector3(s, pw - 0.025, 0.03), Vector3(0.0, ay, 0.0))
	for j in 3:
		var pz: float = (float(j) - 1.0) * pw
		Kit.box(geo, "crate" if j != 1 else "bench_wood",
			Vector3(x + pz * sn, by + s - 0.015, z + pz * cs),
			Vector3(s, 0.03, pw - 0.025), rot)
	# Уголки-стойки и железные накладки сверху; тёмный штамп на двух сторонах.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var lx := sx * (s * 0.5 - 0.028)
			var lz := sz * (s * 0.5 - 0.028)
			var cxp := x + lx * cs + lz * sn
			var czp := z - lx * sn + lz * cs
			Kit.box(geo, "wood_dark", Vector3(cxp, by + s * 0.5, czp),
				Vector3(0.055, s, 0.055), rot)
			Kit.box(geo, "iron", Vector3(cxp, by + s - 0.04, czp),
				Vector3(0.07, 0.06, 0.07), rot)
	for sz2: float in [-1.0, 1.0]:
		var lz2 := sz2 * (s * 0.5 + 0.016)
		var lx2 := -s * 0.16
		Kit.box(geo, "wood_dark",
			Vector3(x + lx2 * cs + lz2 * sn, by + s * 0.62, z - lx2 * sn + lz2 * cs),
			Vector3(0.16, 0.09, 0.015), rot)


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
	# Тёплая каменная чаша на тумбе: плита, светлая ступень, ствол с поясами, чаша
	# с рёбрами (руст), светлый венчик и земля. Основной камень — тёмный stone_dark.
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.05, z), 0.40, 0.10)
	Kit.cyl(geo, "stone", Vector3(x, 0.13, z), 0.34, 0.06)
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.31, z), 0.26, 0.34)
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.22, z), 0.285, 0.05)
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.42, z), 0.285, 0.05)
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.55, z), 0.44, 0.18)
	for i in 8:
		var a := TAU * float(i) / 8.0
		Kit.box(geo, "stone_dark", Vector3(x + sin(a) * 0.445, 0.55, z + cos(a) * 0.445),
			Vector3(0.06, 0.15, 0.035), Vector3(0.0, a, 0.0))
	Kit.cyl(geo, "stone", Vector3(x, 0.655, z), 0.475, 0.06)
	Kit.cyl(geo, "soil", Vector3(x, 0.675, z), 0.40, 0.05)
	# Пышная зелень: центральная подушка и три боковых разных тонов.
	Kit.ball(geo, "foliage", Vector3(x, 0.82, z), Vector3(0.38, 0.22, 0.38))
	for i in 3:
		var a := 0.5 + TAU * float(i) / 3.0
		Kit.ball(geo, "lawn_dark" if i == 1 else "foliage",
			Vector3(x + sin(a) * 0.24, 0.79, z + cos(a) * 0.24), Vector3(0.26, 0.16, 0.26))
	# Цветы: красный наверху, розовые вокруг, жёлтые/розовые по кольцу и на боках.
	_bloom(geo, "flower_red", x, 1.03, z, 0.17, 0.3, 5)
	for i in 2:
		var a := 1.0 + PI * float(i)
		_bloom(geo, "flower_pink", x + sin(a) * 0.16, 1.00, z + cos(a) * 0.16, 0.13, a)
	var ring_cols := ["flowers_yellow", "flower_pink", "flower_red"]
	for i in 3:
		var a := 0.2 + TAU * float(i) / 3.0
		_bloom(geo, ring_cols[i], x + sin(a) * 0.30, 0.96, z + cos(a) * 0.30,
			0.13 if i == 0 else 0.12, a, 5 if i == 0 else 4)
	for i in 2:
		var a := 0.1 + TAU * float(i) / 2.0
		_bloom(geo, "flowers_yellow" if i == 0 else "flower_pink",
			x + sin(a) * 0.42, 0.91, z + cos(a) * 0.42, 0.10, a)
	for i in 2:
		var a := 0.2 + TAU * float(i) / 2.0
		_leaves(geo, "lawn_dark" if i == 0 else "foliage",
			x + sin(a) * 0.38, 0.78, z + cos(a) * 0.38, 0.24, a)
	# Свисающие по краю чаши лианы с цветками.
	var vine_cols := ["flower_pink", "flowers_yellow", "flower_red"]
	for i in 3:
		var a: float = [-0.75, 0.60, 2.85][i]
		for k in 4:
			var rr: float = [0.475, 0.47, 0.465, 0.46][k]
			var yy: float = [0.66, 0.57, 0.48, 0.39][k]
			Kit.box(geo, "foliage" if k % 2 == 0 else "lawn_dark",
				Vector3(x + sin(a) * rr, yy, z + cos(a) * rr),
				Vector3(0.12 if k % 2 == 0 else 0.09, 0.022, 0.17 if k % 2 == 0 else 0.14),
				Vector3(1.28, a, 0.0))
		_bloom(geo, vine_cols[i], x + sin(a) * 0.45, 0.31, z + cos(a) * 0.45, 0.10, a)


static func _urn(geo: Dictionary, x: float, z: float) -> void:
	# Фигурная городская урна: каменный плинтус, чугунная ножка, латунный воротник,
	# серая чаша с тёмными прорезями, латунный ободок и тёмное жерло.
	Kit.box(geo, "stone_dark", Vector3(x, 0.035, z), Vector3(0.40, 0.07, 0.40))
	Kit.cyl(geo, "iron", Vector3(x, 0.21, z), 0.11, 0.30, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "brass", Vector3(x, 0.375, z), 0.15, 0.05, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.56, z), 0.19, 0.335, Vector3.ZERO, "cyl8")
	for i in 4:
		var a := TAU * float(i) / 4.0
		Kit.box(geo, "iron", Vector3(x + sin(a) * 0.182, 0.56, z + cos(a) * 0.182),
			Vector3(0.11, 0.17, 0.03), Vector3(0.0, a, 0.0))
	Kit.cyl(geo, "brass", Vector3(x, 0.75, z), 0.215, 0.05, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "iron", Vector3(x, 0.78, z), 0.15, 0.035, Vector3.ZERO, "cyl8")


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
	# Детская карусель: платформа со ступенью и красным бортиком, ярусный шатёр
	# (крем/красный/синий) с фестонами и кистями, золотой шар, колонна с филёнками
	# и латунными поясами, 6 лошадок на латунных стойках.
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.065, z), 2.20, 0.13)
	Kit.cyl(geo, "stone", Vector3(x, 0.17, z), 2.09, 0.08)
	Kit.cyl(geo, "cloth_red", Vector3(x, 0.23, z), 1.99, 0.04)
	Kit.cyl(geo, "bench_wood", Vector3(x, 0.2675, z), 1.92, 0.035)
	# Колонна: латунные пояса и красные филёнки с четырёх сторон.
	Kit.cyl(geo, "wood_light", Vector3(x, 1.44, z), 0.17, 2.34, Vector3.ZERO, "cyl8")
	for by: float in [0.50, 2.06]:
		Kit.cyl(geo, "brass", Vector3(x, by, z), 0.20, 0.06, Vector3.ZERO, "cyl8")
	for i in 4:
		var a := TAU * float(i) / 4.0
		Kit.box(geo, "cloth_red", Vector3(x + sin(a) * 0.175, 1.30, z + cos(a) * 0.175),
			Vector3(0.15, 1.36, 0.035), Vector3(0.0, a, 0.0))
	# Шатёр: три яруса конусов (кремовый, красный, синий) и золотой шар наверху.
	Kit.cone(geo, "cloth_cream", Vector3(x, 2.74, z), 2.35, 0.38)
	Kit.cone(geo, "cloth_red", Vector3(x, 2.96, z), 1.80, 0.40)
	Kit.cone(geo, "cloth_blue", Vector3(x, 3.14, z), 1.16, 0.32)
	Kit.ball(geo, "brass", Vector3(x, 3.36, z), Vector3(0.15, 0.16, 0.15))
	# Фестоны по краю (треугольники книзу) и латунные кисти через один.
	for i in 16:
		var a := TAU * (float(i) + 0.5) / 16.0
		var px := x + sin(a) * 2.27
		var pz := z + cos(a) * 2.27
		Kit.put(geo, "cloth_blue" if i % 2 == 0 else "cloth_red",
			Vector3(px, 2.41, pz), Vector3(0.82, 0.32, 0.035), Vector3(0.0, a, PI), "prism")
		if i % 2 == 0:
			Kit.box(geo, "brass", Vector3(px, 2.22, pz), Vector3(0.045, 0.11, 0.045),
				Vector3(0.0, a, 0.0))
	# Лошадки: 6 фигурок по кругу, мордой по касательной (галопом).
	for i in 6:
		var ha := TAU * (float(i) + 0.25) / 6.0
		var hyaw := -(ha + PI * 0.5)
		var hx := x + cos(ha) * 1.38
		var hz := z + sin(ha) * 1.38
		var cy := cos(hyaw)
		var sy := sin(hyaw)
		var hp := func(lx: float, ly: float, lz: float) -> Vector3:
			return Vector3(hx + lx * cy + lz * sy, ly, hz - lx * sy + lz * cy)
		var hrot := func(rz: float) -> Vector3:
			return Vector3(0.0, hyaw, rz)
		# Стойка-ось с пяткой и туловище-эллипсоид.
		Kit.cyl(geo, "brass", Vector3(hx, 1.51, hz), 0.032, 2.48, Vector3.ZERO, "cyl8")
		Kit.box(geo, "brass", Vector3(hx, 0.305, hz), Vector3(0.16, 0.05, 0.16), hrot.call(0.0))
		Kit.ball(geo, "cloth_cream", hp.call(0.0, 0.74, 0.0), Vector3(0.34, 0.18, 0.155))
		# Ноги: передние вынесены вперёд, задние назад (галоп).
		for lg: Array in [[0.19, 0.112, 0.2], [0.19, -0.112, 0.2],
				[-0.20, 0.112, -0.2], [-0.20, -0.112, -0.2]]:
			Kit.box(geo, "cloth_cream", hp.call(float(lg[0]), 0.465, float(lg[1])),
				Vector3(0.08, 0.39, 0.08), hrot.call(float(lg[2])))
		# Шея, голова, уши-стоймя, грива и хвост.
		Kit.box(geo, "cloth_cream", hp.call(0.27, 0.98, 0.0), Vector3(0.16, 0.36, 0.14), hrot.call(-0.55))
		Kit.box(geo, "cloth_cream", hp.call(0.45, 1.13, 0.0), Vector3(0.28, 0.135, 0.125), hrot.call(-0.15))
		for ez: float in [-0.05, 0.05]:
			Kit.box(geo, "cloth_cream", hp.call(0.34, 1.235, ez), Vector3(0.045, 0.10, 0.04), hrot.call(-0.1))
		Kit.box(geo, "wood_dark", hp.call(0.185, 1.0, 0.0), Vector3(0.07, 0.34, 0.06), hrot.call(-0.55))
		Kit.box(geo, "wood_dark", hp.call(-0.375, 0.64, 0.0), Vector3(0.10, 0.34, 0.09), hrot.call(0.45))
		Kit.box(geo, "wood_dark", hp.call(0.585, 1.108, 0.0), Vector3(0.07, 0.105, 0.115), hrot.call(-0.15))
		# Попона с боковыми свесами, седло с ленчиком, стремена.
		Kit.box(geo, "cloth_blue", hp.call(0.0, 0.86, 0.0), Vector3(0.34, 0.03, 0.40), hrot.call(0.0))
		Kit.box(geo, "cloth_red", hp.call(0.0, 0.925, 0.0), Vector3(0.27, 0.06, 0.25), hrot.call(0.0))
		Kit.box(geo, "cloth_red", hp.call(0.105, 0.965, 0.0), Vector3(0.055, 0.085, 0.075), hrot.call(0.0))
		Kit.box(geo, "cloth_red", hp.call(-0.115, 0.96, 0.0), Vector3(0.055, 0.075, 0.20), hrot.call(0.0))
		for sz: float in [-0.175, 0.175]:
			Kit.box(geo, "brass", hp.call(0.01, 0.77, sz), Vector3(0.07, 0.07, 0.035), hrot.call(0.0))


static func _park_swing(geo: Dictionary, x: float, z: float) -> void:
	# Парковые качели-скамья: две A-образные деревянные рамы на железных пятках
	# с латунными болтами, верхний брус в железных кронштейнах, красная скамейка
	# со спинкой и подлокотниками на четырёх подвесах (звенья цепи + трос + карабин).
	for sx: float in [-1.15, 1.15]:
		for s: float in [-1.0, 1.0]:
			# Нога идёт от пятки (z + s*0.43) вверх к оси качелей (z).
			var foot := Vector3(x + sx, 0.05, z + s * 0.43)
			var apex := Vector3(x + sx, 2.14, z)
			var d := apex - foot
			Kit.box(geo, "bench_wood", (foot + apex) * 0.5, Vector3(0.10, d.length() + 0.02, 0.10),
				Vector3(atan2(d.z, d.y), 0.0, 0.0))
			Kit.box(geo, "iron", Vector3(x + sx, 0.03, z + s * 0.445), Vector3(0.20, 0.07, 0.23))
			Kit.box(geo, "brass", Vector3(x + sx, 0.08, z + s * 0.50), Vector3(0.055, 0.055, 0.055))
		Kit.box(geo, "wood", Vector3(x + sx, 0.50, z), Vector3(0.07, 0.08, 0.80))
		Kit.box(geo, "iron", Vector3(x + sx, 2.06, z), Vector3(0.14, 0.16, 0.19))
		Kit.box(geo, "brass", Vector3(x + sx, 2.06, z), Vector3(0.05, 0.05, 0.22))
	Kit.box(geo, "bench_wood", Vector3(x, 2.06, z), Vector3(2.60, 0.13, 0.14))
	# Скамейка: три красные доски сиденья, железные царги и подлокотники,
	# спинка из двух досок с наклоном назад и деревянным поручнем сверху.
	for dz: float in [-0.15, 0.0, 0.15]:
		Kit.box(geo, "cloth_red", Vector3(x, 0.64, z + dz), Vector3(1.34, 0.045, 0.125))
	for s: float in [-1.0, 1.0]:
		Kit.box(geo, "iron", Vector3(x + s * 0.60, 0.585, z), Vector3(0.07, 0.07, 0.47))
		Kit.box(geo, "iron", Vector3(x + s * 0.665, 0.785, z + 0.20), Vector3(0.055, 0.33, 0.055))
		Kit.box(geo, "bench_wood", Vector3(x + s * 0.665, 0.945, z - 0.03), Vector3(0.075, 0.05, 0.52))
		Kit.box(geo, "iron", Vector3(x + s * 0.60, 0.84, z - 0.28), Vector3(0.055, 0.44, 0.055))
	Kit.box(geo, "bench_wood", Vector3(x, 1.075, z - 0.307), Vector3(1.40, 0.06, 0.06),
		Vector3(-0.12, 0.0, 0.0))
	for by: float in [0.88, 1.005]:
		Kit.box(geo, "cloth_red", Vector3(x, by, z - 0.282 - (by - 0.88) * tan(0.12)),
			Vector3(1.34, 0.115, 0.04), Vector3(-0.12, 0.0, 0.0))
	# Подвесы: карабин у скамьи, трос и три звена цепи до нижней грани бруса.
	for s: float in [-1.0, 1.0]:
		for c: Array in [[0.17, 0.62], [-0.305, 1.08]]:
			var chx := x + s * 0.60
			var chz := z + float(c[0])
			Kit.box(geo, "brass", Vector3(chx, float(c[1]) + 0.03, chz), Vector3(0.045, 0.09, 0.045))
			var rod_bot: float = float(c[1]) + 0.075
			Kit.box(geo, "metal", Vector3(chx, (rod_bot + 1.61) * 0.5, chz),
				Vector3(0.032, 1.61 - rod_bot, 0.032))
			for k in 3:
				Kit.box(geo, "metal", Vector3(chx, 1.93 - 0.13 * float(k), chz),
					Vector3(0.085, 0.125, 0.034) if k % 2 == 0 else Vector3(0.034, 0.125, 0.085))


static func _sandbox(geo: Dictionary, x: float, z: float) -> void:
	# Уютная песочница: каменный бордюр, дощатые борта с угловыми столбиками и двумя
	# скамейками-уголками, тёплый песок (sand с мелким зерном, не белый), ведёрко с обручем
	# и дужкой, лопатка и песочный кулич с красным флажком.
	Kit.box(geo, "stone_dark", Vector3(x, 0.035, z), Vector3(2.06, 0.07, 2.06))
	for s: float in [-1.0, 1.0]:
		Kit.box(geo, "bench_wood", Vector3(x, 0.215, z + s * 0.975), Vector3(2.04, 0.30, 0.09))
		Kit.box(geo, "bench_wood", Vector3(x + s * 0.975, 0.215, z), Vector3(0.09, 0.30, 1.86))
		for t: float in [-1.0, 1.0]:
			Kit.box(geo, "wood", Vector3(x + s * 0.955, 0.24, z + t * 0.955), Vector3(0.16, 0.42, 0.16))
	# Уголки-скамейки на двух противоположных углах: полка вдоль X и вдоль Z.
	for c: Vector2 in [Vector2(-1.0, 1.0), Vector2(1.0, -1.0)]:
		Kit.box(geo, "bench_wood", Vector3(x + c.x * 0.76, 0.42, z + c.y * 0.955), Vector3(0.52, 0.06, 0.22))
		Kit.box(geo, "bench_wood", Vector3(x + c.x * 0.955, 0.42, z + c.y * 0.70), Vector3(0.22, 0.06, 0.28))
	# Песок: тёплый sand (plaster-зерно, без зигзага timber_honey), верх чуть ниже бортов.
	Kit.box(geo, "sand", Vector3(x, 0.29, z), Vector3(1.86, 0.12, 1.86))
	# Ведёрко: красный корпус, латунный обруч и дужка-арка из трёх брусков.
	var bx := x + 0.46
	var bz := z - 0.42
	Kit.cyl(geo, "cloth_red", Vector3(bx, 0.46, bz), 0.115, 0.22, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "brass", Vector3(bx, 0.515, bz), 0.124, 0.035, Vector3.ZERO, "cyl8")
	for s: float in [-1.0, 1.0]:
		Kit.box(geo, "iron", Vector3(bx + s * 0.075, 0.65, bz), Vector3(0.028, 0.20, 0.028),
			Vector3(0.0, 0.0, s * 0.52))
	Kit.box(geo, "iron", Vector3(bx, 0.735, bz), Vector3(0.13, 0.028, 0.028))
	# Лопатка лежит на песке: черенок и совок.
	Kit.box(geo, "bench_wood", Vector3(x - 0.42, 0.385, z + 0.30), Vector3(0.035, 0.035, 0.42),
		Vector3(0.0, 0.75, 0.0))
	Kit.box(geo, "brass", Vector3(x - 0.225, 0.378, z + 0.505), Vector3(0.15, 0.03, 0.17),
		Vector3(0.0, 0.75, 0.0))
	# Песочная пасочка (два яруса) с красным флажком.
	Kit.box(geo, "crate", Vector3(x - 0.30, 0.42, z - 0.42), Vector3(0.20, 0.14, 0.20))
	Kit.box(geo, "sand", Vector3(x - 0.30, 0.507, z - 0.42), Vector3(0.13, 0.035, 0.13))
	Kit.box(geo, "wood", Vector3(x - 0.30, 0.615, z - 0.42), Vector3(0.022, 0.22, 0.022))
	Kit.put(geo, "cloth_red", Vector3(x - 0.23, 0.675, z - 0.42), Vector3(0.14, 0.10, 0.022),
		Vector3(0.0, 0.0, -PI * 0.5), "prism")


static func _slide(geo: Dictionary, x: float, z: float) -> void:
	# Детская горка: башенка на 4 столбах с раскосами и перилами, шатровая крыша
	# (кремовый карниз + красный конус), красный жёлоб с синими бортиками и
	# наклонная лестница справа с перекладинами и поручнями.
	var tx := x - 0.14
	var tz := z - 0.88
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			Kit.box(geo, "bench_wood", Vector3(tx + sx * 0.36, 0.56, tz + sz * 0.36),
				Vector3(0.09, 1.12, 0.09))
	Kit.box(geo, "wood_light", Vector3(tx, 1.13, tz), Vector3(0.86, 0.08, 0.86))
	# Стяжка и раскосы (задняя и левая стороны башни).
	Kit.box(geo, "wood", Vector3(tx, 0.42, tz - 0.36), Vector3(0.72, 0.06, 0.055))
	Kit.box(geo, "wood", Vector3(tx, 0.56, tz - 0.36), Vector3(0.055, 1.14, 0.06),
		Vector3(0.0, 0.0, -0.685))
	Kit.box(geo, "wood", Vector3(tx - 0.36, 0.56, tz), Vector3(0.06, 1.14, 0.055),
		Vector3(-0.685, 0.0, 0.0))
	# Перила площадки: 4 столбика, глухие перила сзади и слева, короткий отвод справа.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			Kit.box(geo, "wood", Vector3(tx + sx * 0.36, 1.45, tz + sz * 0.36),
				Vector3(0.07, 0.56, 0.07))
	Kit.box(geo, "bench_wood", Vector3(tx, 1.70, tz - 0.36), Vector3(0.84, 0.07, 0.08))
	Kit.box(geo, "bench_wood", Vector3(tx - 0.36, 1.70, tz), Vector3(0.08, 0.07, 0.84))
	Kit.box(geo, "bench_wood", Vector3(tx + 0.36, 1.70, tz - 0.29), Vector3(0.08, 0.07, 0.18))
	# Крыша: кремовый карниз-октагон и красный шатровый конус.
	Kit.cyl(geo, "cloth_cream", Vector3(tx, 1.79, tz), 0.53, 0.06, Vector3.ZERO, "cyl8")
	Kit.cone(geo, "cloth_red", Vector3(tx, 2.02, tz), 0.58, 0.46)
	# Жёлоб: красное ложе, синие бортики, опорный брус под нижним краем.
	var ch_ang := 0.526
	Kit.box(geo, "cloth_red", Vector3(tx, 0.685, z + 0.385), Vector3(0.58, 0.05, 1.94),
		Vector3(ch_ang, 0.0, 0.0))
	for sx: float in [-0.305, 0.305]:
		Kit.box(geo, "cloth_blue", Vector3(tx + sx, 0.760, z + 0.426), Vector3(0.07, 0.17, 1.94),
			Vector3(ch_ang, 0.0, 0.0))
	Kit.box(geo, "wood", Vector3(tx, 0.09, z + 1.10), Vector3(0.56, 0.18, 0.09))
	# Лестница справа: тетивы, 4 перекладины, стойки поручней и поручни к площадке.
	for sz: float in [-0.215, 0.215]:
		Kit.box(geo, "bench_wood", Vector3(x + 0.485, 0.60, tz + sz), Vector3(0.07, 1.21, 0.075),
			Vector3(0.0, 0.0, 0.335))
		Kit.box(geo, "wood", Vector3(x + 0.60, 0.98, tz + sz), Vector3(0.055, 1.44, 0.055))
		Kit.box(geo, "wood", Vector3(x + 0.42, 1.70, tz + sz), Vector3(0.46, 0.055, 0.06))
	for t: float in [0.13, 0.35, 0.57, 0.79]:
		Kit.box(geo, "wood_light", Vector3(x + 0.68 - 0.39 * t, 0.04 + 1.12 * t, tz),
			Vector3(0.06, 0.06, 0.44))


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
	# Ярмарочная сцена: каменный цоколь, дощатый помост с красным бортиком и двумя
	# ступенями справа, 4 столба с латунными поясами, полосатый красно-кремовый
	# тент с фестонами, синий складчатый задник с солнцем-эмблемой, фонари на
	# передних столбах, сундук и микрофонная стойка.
	var zt := z - 0.80
	Kit.box(geo, "stone_dark", Vector3(x, 0.04, z), Vector3(3.60, 0.08, 2.10))
	# Помост: тумба-юбка, 5 досок настила (тёплое/светлое дерево через одну), бортик.
	Kit.box(geo, "wood_dark", Vector3(x, 0.35, z + 0.96), Vector3(3.54, 0.46, 0.07))
	Kit.box(geo, "wood_dark", Vector3(x, 0.35, z - 0.96), Vector3(3.54, 0.46, 0.07))
	for sx: float in [-1.0, 1.0]:
		Kit.box(geo, "wood_dark", Vector3(x + sx * 1.735, 0.35, z), Vector3(0.07, 0.46, 1.92))
	for i in 5:
		Kit.box(geo, "bench_wood" if i % 2 == 0 else "wood_light",
			Vector3(x, 0.61, z - 0.76 + 0.38 * float(i)), Vector3(3.52, 0.06, 0.385))
	Kit.box(geo, "banner", Vector3(x, 0.585, z + 0.998), Vector3(3.56, 0.09, 0.05))
	# Ступени справа.
	Kit.box(geo, "bench_wood", Vector3(x + 1.90, 0.21, z + 0.02), Vector3(0.30, 0.42, 0.88))
	Kit.box(geo, "bench_wood", Vector3(x + 2.03, 0.105, z + 0.02), Vector3(0.24, 0.21, 0.88))
	# 4 столба: каменная база, светлое дерево, латунный поясок.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var px := x + sx * 1.58
			var pz := z + sz * 0.84
			Kit.box(geo, "stone_dark", Vector3(px, 0.71, pz), Vector3(0.24, 0.14, 0.24))
			Kit.box(geo, "wood_light", Vector3(px, 1.79, pz), Vector3(0.13, 2.02, 0.13))
			Kit.box(geo, "brass", Vector3(px, 1.52, pz), Vector3(0.19, 0.06, 0.19))
	# Тент: 8 клиньев через один (крем/красный; крайние — красные, чтобы сбоку
	# не читалась белая плита), конёк и латунные навершия.
	for i in 8:
		Kit.put(geo, "cloth_red" if i % 2 == 0 or i == 7 else "cloth_cream",
			Vector3(x - 1.54 + 0.44 * float(i), 3.02, z), Vector3(2.28, 0.44, 0.44),
			Vector3(0.0, PI * 0.5, 0.0), "prism")
	Kit.box(geo, "wood_dark", Vector3(x, 3.25, z), Vector3(3.56, 0.06, 0.06))
	for sx: float in [-1.0, 1.0]:
		Kit.put(geo, "brass", Vector3(x + sx * 1.80, 3.285, z), Vector3(0.10, 0.17, 0.10),
			Vector3(0.0, PI * 0.25, PI * 0.25), "box")
	# Фестоны по переднему скату (цвет наоборот клину над ними).
	for i in 8:
		Kit.put(geo, "cloth_cream" if i % 2 == 1 else "cloth_red",
			Vector3(x - 1.54 + 0.44 * float(i), 2.70, z + 1.14), Vector3(0.42, 0.20, 0.035),
			Vector3(0.0, 0.0, PI), "prism")
	# Задник: 8 складок (синий/тёмно-синий через одну), кремовый ламбрекен с
	# красной лентой и солнце-эмблема по центру.
	Kit.box(geo, "wood_dark", Vector3(x, 2.76, zt), Vector3(3.10, 0.07, 0.07))
	for i in 8:
		Kit.box(geo, "cloth_blue" if i % 2 == 0 else "door_blue",
			Vector3(x - 1.3125 + 0.375 * float(i), 1.66, zt + (0.03 if i % 2 == 0 else -0.03)),
			Vector3(0.36, 2.10, 0.04))
	Kit.box(geo, "cloth_cream", Vector3(x, 2.675, zt + 0.06), Vector3(3.08, 0.13, 0.06))
	Kit.box(geo, "banner", Vector3(x, 2.59, zt + 0.10), Vector3(3.08, 0.05, 0.04))
	for i in 8:
		var a := TAU * float(i) / 8.0
		Kit.put(geo, "brass", Vector3(x + cos(a) * 0.33, 1.88 + sin(a) * 0.33, zt + 0.085),
			Vector3(0.20, 0.11, 0.04), Vector3(0.0, 0.0, a - PI * 0.5), "prism")
	Kit.cyl(geo, "brass", Vector3(x, 1.88, zt + 0.07), 0.19, 0.05, Vector3(PI * 0.5, 0.0, 0.0), "cyl8")
	Kit.box(geo, "banner", Vector3(x, 1.88, zt + 0.108), Vector3(0.17, 0.17, 0.035),
		Vector3(0.0, 0.0, PI * 0.25))
	# Фонари на передних столбах (кронштейн, плафон, латунная крышка).
	for sx: float in [-1.0, 1.0]:
		Kit.box(geo, "iron", Vector3(x + sx * 1.58, 2.56, z + 0.67), Vector3(0.04, 0.04, 0.34))
		Kit.box(geo, "lamp", Vector3(x + sx * 1.58, 2.39, z + 0.54), Vector3(0.14, 0.20, 0.14))
		Kit.box(geo, "brass", Vector3(x + sx * 1.58, 2.51, z + 0.54), Vector3(0.18, 0.045, 0.18))
	# Сундук с музыкальным инструментом (латунные ленты, замок).
	var cx2 := x + 0.88
	var cz2 := z - 0.28
	Kit.box(geo, "bench_wood", Vector3(cx2, 0.81, cz2), Vector3(0.74, 0.34, 0.42))
	Kit.box(geo, "wood_dark", Vector3(cx2, 1.00, cz2), Vector3(0.78, 0.06, 0.46))
	for s: float in [-0.22, 0.22]:
		Kit.box(geo, "brass", Vector3(cx2 + s, 0.87, cz2), Vector3(0.06, 0.42, 0.44))
	Kit.box(geo, "brass", Vector3(cx2, 0.95, cz2 + 0.225), Vector3(0.11, 0.11, 0.04))
	# Микрофонная стойка.
	var mx := x - 0.55
	var mz := z + 0.22
	Kit.box(geo, "iron", Vector3(mx, 0.66, mz), Vector3(0.26, 0.04, 0.26))
	Kit.box(geo, "metal", Vector3(mx, 1.15, mz), Vector3(0.035, 0.95, 0.035))
	Kit.box(geo, "iron", Vector3(mx, 1.665, mz - 0.02), Vector3(0.07, 0.13, 0.07),
		Vector3(0.25, 0.0, 0.0))


static func _tent(geo: Dictionary, x: float, z: float, cloth: String) -> void:
	# Ярмарочная палатка: 4 столба на каменных базах с растяжками и колышками,
	# полосатый тент (cloth/cream, 8 клиньев) с коньком и фестонами, прилавок со
	# скатертью, подвесная вывеска-эмблема, товар (бутылки, сыр, корзина с яблоками,
	# горшок) и ящик с яблоками у входа.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			Kit.box(geo, "stone_dark", Vector3(x + sx * 1.02, 0.05, z + sz * 1.02),
				Vector3(0.22, 0.10, 0.22))
			Kit.box(geo, "wood", Vector3(x + sx * 1.02, 1.06, z + sz * 1.02),
				Vector3(0.09, 2.0, 0.09))
			# Растяжка от верха столба к наклонному колышку.
			var d := Vector3(0.19 * sx, -1.86, 0.19 * sz)
			var dl := d.length()
			Kit.box(geo, "cloth_cream", Vector3(x + sx * 1.115, 0.97, z + sz * 1.115),
				Vector3(0.022, dl, 0.022),
				Vector3(atan2(d.z, d.y), 0.0, asin(-d.x / dl)))
			Kit.box(geo, "wood_dark", Vector3(x + sx * 1.21, 0.07, z + sz * 1.21),
				Vector3(0.05, 0.15, 0.05), Vector3(0.0, 0.0, -0.35 * sx))
	# Обвязка под тентом.
	for sz: float in [-1.0, 1.0]:
		Kit.box(geo, "wood_dark", Vector3(x, 2.02, z + sz * 1.02), Vector3(2.14, 0.08, 0.08))
	for sx: float in [-1.0, 1.0]:
		Kit.box(geo, "wood_dark", Vector3(x + sx * 1.02, 2.02, z), Vector3(0.08, 0.08, 2.14))
	# Тент: 8 клиньев cloth/cream через один (крайние — цветные, чтобы сбоку не
	# было белой плиты), конёк с латунными навершиями.
	for i in 8:
		Kit.prism(geo, cloth if i % 2 == 0 or i == 7 else "cloth_cream",
			Vector3(x - 1.155 + 0.33 * float(i), 2.36, z), Vector3(0.33, 0.60, 2.56))
	Kit.box(geo, "wood_dark", Vector3(x, 2.67, z), Vector3(0.06, 0.06, 2.60))
	for sz: float in [-1.0, 1.0]:
		Kit.put(geo, "brass", Vector3(x, 2.70, z + sz * 1.30), Vector3(0.10, 0.13, 0.10),
			Vector3(0.0, PI * 0.25, PI * 0.25), "box")
	# Фестоны по обоим скатам (6 на скат, 0.42 шаг).
	for side: float in [-1.0, 1.0]:
		for j in 6:
			Kit.put(geo, cloth if j % 2 == 0 else "cloth_cream",
				Vector3(x + side * 1.32, 1.96, z - 1.05 + 0.42 * float(j)),
				Vector3(0.40, 0.20, 0.035), Vector3(0.0, side * PI * 0.5, PI), "prism")
	# Подвесная вывеска-эмблема под фронтонным свесом (без текста).
	Kit.box(geo, "wood_dark", Vector3(x, 2.04, z + 1.20), Vector3(1.06, 0.05, 0.05))
	Kit.box(geo, "wood_dark", Vector3(x, 1.82, z + 1.20), Vector3(0.98, 0.38, 0.05))
	Kit.box(geo, "cloth_cream", Vector3(x, 1.82, z + 1.21), Vector3(0.88, 0.28, 0.055))
	Kit.cyl(geo, "brass", Vector3(x, 1.82, z + 1.255), 0.105, 0.05, Vector3(PI * 0.5, 0.0, 0.0), "cyl8")
	Kit.box(geo, "banner", Vector3(x, 1.82, z + 1.285), Vector3(0.11, 0.11, 0.035),
		Vector3(0.0, 0.0, PI * 0.25))
	for sx: float in [-1.0, 1.0]:
		Kit.put(geo, cloth, Vector3(x + sx * 0.31, 1.82, z + 1.258), Vector3(0.11, 0.11, 0.035),
			Vector3(0.0, 0.0, PI * 0.25), "box")
	# Прилавок: 3 доски столешницы, кремовая скатерть с цветной юбкой и каймой, стенка.
	for i in 3:
		Kit.box(geo, "wood_light" if i == 1 else "bench_wood",
			Vector3(x, 0.91, z + 0.54 + 0.21 * float(i)), Vector3(1.92, 0.05, 0.205))
	Kit.box(geo, "cloth_cream", Vector3(x, 0.947, z + 0.75), Vector3(1.96, 0.025, 0.70))
	Kit.box(geo, cloth, Vector3(x, 0.66, z + 1.07), Vector3(1.96, 0.58, 0.035))
	Kit.box(geo, "cloth_cream", Vector3(x, 0.40, z + 1.075), Vector3(1.96, 0.08, 0.04))
	for sx: float in [-1.0, 1.0]:
		Kit.box(geo, cloth, Vector3(x + sx * 0.96, 0.66, z + 0.75), Vector3(0.035, 0.58, 0.66))
	Kit.box(geo, "bench_wood", Vector3(x, 0.54, z + 0.43), Vector3(1.88, 0.80, 0.05))
	# Товар на прилавке (столешница y = 0.96): бутылки с этикетками и пробками.
	for b: Vector2 in [Vector2(-0.74, 0.68), Vector2(-0.52, 0.84)]:
		var bp := Vector3(x + b.x, 1.07, z + b.y)
		Kit.cyl(geo, "cloth_green", bp, 0.055, 0.22, Vector3.ZERO, "cyl8")
		Kit.box(geo, "cloth_cream", Vector3(x + b.x, 1.06, z + b.y), Vector3(0.115, 0.085, 0.115))
		Kit.box(geo, "glass", Vector3(x + b.x, 1.225, z + b.y), Vector3(0.036, 0.09, 0.036))
		Kit.box(geo, "brass", Vector3(x + b.x, 1.285, z + b.y), Vector3(0.05, 0.03, 0.05))
	# Сырные головки (круг + клин), корзина с яблоками, горшок с крышкой.
	Kit.cyl(geo, "flowers_yellow", Vector3(x + 0.62, 0.995, z + 0.76), 0.115, 0.07, Vector3.ZERO, "cyl8")
	Kit.put(geo, "flowers_yellow", Vector3(x + 0.42, 1.005, z + 0.88), Vector3(0.16, 0.09, 0.14),
		Vector3(0.0, 0.5, 0.0), "prism")
	Kit.cyl(geo, "crate", Vector3(x + 0.10, 1.025, z + 0.78), 0.15, 0.13, Vector3.ZERO, "cyl8")
	for k in 4:
		Kit.box(geo, "cloth_red", Vector3(x + 0.10 + (0.05 if k % 2 == 0 else -0.05), 1.10,
			z + 0.78 + (0.05 if k < 2 else -0.05)), Vector3(0.085, 0.08, 0.085),
			Vector3(0.0, 0.5 * float(k), 0.0))
	Kit.cyl(geo, "bench_wood", Vector3(x - 0.24, 1.045, z + 0.62), 0.085, 0.17, Vector3.ZERO, "cyl8")
	Kit.box(geo, "cloth_cream", Vector3(x - 0.24, 1.145, z + 0.62), Vector3(0.14, 0.03, 0.14))
	# Ящик с яблоками у входа (справа от прилавка).
	Kit.box(geo, "crate", Vector3(x + 1.14, 0.17, z + 0.24), Vector3(0.34, 0.30, 0.34))
	Kit.box(geo, "wood_dark", Vector3(x + 1.14, 0.33, z + 0.24), Vector3(0.38, 0.04, 0.38))
	Kit.box(geo, "cloth_red", Vector3(x + 1.08, 0.39, z + 0.19), Vector3(0.09, 0.085, 0.09),
		Vector3(0.0, 0.4, 0.0))
	Kit.box(geo, "cloth_red", Vector3(x + 1.20, 0.39, z + 0.30), Vector3(0.09, 0.085, 0.09),
		Vector3(0.0, 0.9, 0.0))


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


## Деталь белья на верёвке: origin — точка на верёвке над центром вещи, yaw — поворот
## вокруг верёвки, lx/ly — смещение в плоскости вещи (ly вниз), tilt — наклон в плоскости.
static func _hang(geo: Dictionary, mat: String, origin: Vector3, yaw: float, lx: float, ly: float,
		size: Vector3, tilt: float = 0.0, prim: String = "box") -> void:
	Kit.put(geo, mat, Vector3(origin.x + lx * cos(yaw), origin.y + ly, origin.z - lx * sin(yaw)),
		size, Vector3(0.0, yaw, tilt), prim)


static func _clothesline(geo: Dictionary, x0: float, x1: float, z: float) -> void:
	# Столбы с перекладинами и кольями на каменных базах; провисающая верёвка
	# из 4 отрезков; 5 разных вещей (рубаха, полотенце, простыня, косынка, пара
	# носков) со складками, прищепками и приглушёнными цветами.
	var rope_y := func(t: float) -> float:
		return 2.095 - 0.94 * t * (1.0 - t)
	for px: float in [x0, x1]:
		Kit.box(geo, "stone_dark", Vector3(px, 0.04, z), Vector3(0.24, 0.08, 0.24))
		Kit.box(geo, "bench_wood", Vector3(px, 1.10, z), Vector3(0.09, 2.20, 0.09))
		Kit.box(geo, "wood_dark", Vector3(px, 2.14, z), Vector3(0.075, 0.075, 0.80))
		Kit.box(geo, "wood_dark", Vector3(px, 2.225, z), Vector3(0.13, 0.05, 0.13))
		for pz: float in [-0.32, 0.32]:
			Kit.box(geo, "wood_light", Vector3(px, 2.205, z + pz), Vector3(0.04, 0.09, 0.04))
	var pts: Array = []
	for i in 5:
		var t := float(i) / 4.0
		pts.append(Vector3(lerpf(x0, x1, t), rope_y.call(t), z))
	for i in 4:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var dd := b - a
		Kit.box(geo, "wood_light", (a + b) * 0.5, Vector3(dd.length() + 0.01, 0.022, 0.022),
			Vector3(0.0, 0.0, atan2(dd.y, dd.x)))
	var ro := func(ix: float) -> Vector3:
		return Vector3(ix, rope_y.call((ix - x0) / (x1 - x0)), z)
	var pin := func(o: Vector3, yaw: float, lx: float) -> void:
		Kit.box(geo, "wood_light", Vector3(o.x + lx * cos(yaw), o.y - 0.005, o.z - lx * sin(yaw)),
			Vector3(0.03, 0.09, 0.055), Vector3(0.0, yaw, 0.0))
	# 1. Синяя рубаха: стан, передняя складка, кремовая планка с латунными пуговицами,
	# короткие рукава-выступы, приспущенные вниз.
	var o: Vector3 = ro.call(-1.42)
	var yw := 0.10
	_hang(geo, "cloth_blue", o, yw, 0.0, -0.29, Vector3(0.40, 0.54, 0.03))
	_hang(geo, "cloth_blue", o, yw, 0.075, -0.28, Vector3(0.19, 0.42, 0.026), -0.04)
	_hang(geo, "cloth_cream", o, yw, 0.0, -0.15, Vector3(0.05, 0.26, 0.036))
	for s: float in [-1.0, 1.0]:
		_hang(geo, "cloth_blue", o, yw, s * 0.275, -0.12, Vector3(0.19, 0.17, 0.028), -0.55 * s)
	for k in 2:
		_hang(geo, "brass", o, yw, 0.0, -0.09 - 0.10 * float(k), Vector3(0.028, 0.028, 0.042))
	pin.call(o, yw, -0.14)
	pin.call(o, yw, 0.14)
	# 2. Полотенце: лён с двумя красными полосами, отворот сверху и бахрома снизу.
	o = ro.call(-0.80)
	yw = -0.08
	_hang(geo, "cloth_cream", o, yw, 0.0, -0.24, Vector3(0.32, 0.46, 0.032))
	_hang(geo, "cloth_cream", o, yw, 0.0, -0.045, Vector3(0.32, 0.075, 0.042))
	_hang(geo, "cloth_red", o, yw, 0.0, -0.14, Vector3(0.325, 0.045, 0.036))
	_hang(geo, "cloth_red", o, yw, 0.0, -0.35, Vector3(0.325, 0.045, 0.036))
	_hang(geo, "cloth_cream", o, yw, 0.0, -0.495, Vector3(0.30, 0.05, 0.028))
	pin.call(o, yw, -0.11)
	pin.call(o, yw, 0.11)
	# 3. Простыня: четыре волнистые полосы-панели с разной длиной и синей каймой.
	o = ro.call(-0.16)
	yw = 0.06
	var wave: Array = [-0.19, 0.17, -0.16, 0.19]
	var lows: Array = [-0.335, -0.36, -0.34, -0.355]
	for k in 4:
		_hang(geo, "cloth_cream", o, yw + float(wave[k]), -0.245 + 0.163 * float(k),
			float(lows[k]), Vector3(0.175, 0.67, 0.028))
	for s: float in [-1.0, 1.0]:
		_hang(geo, "cloth_blue", o, yw + s * 0.17, s * 0.165, -0.705, Vector3(0.33, 0.05, 0.032))
	pin.call(o, yw, -0.26)
	pin.call(o, yw, 0.26)
	# 4. Красная косынка треугольником книзу с кремовой каймой по верхнему краю.
	o = ro.call(0.53)
	yw = -0.20
	_hang(geo, "cloth_red", o, yw, 0.0, -0.205, Vector3(0.46, 0.40, 0.028), PI, "prism")
	_hang(geo, "cloth_cream", o, yw, 0.0, -0.035, Vector3(0.44, 0.032, 0.034))
	pin.call(o, yw, -0.15)
	pin.call(o, yw, 0.15)
	# 5. Пара зелёных носков с кремовыми манжетами, носки в разные стороны.
	o = ro.call(1.13)
	yw = 0.28
	_hang(geo, "cloth_green", o, yw, -0.03, -0.155, Vector3(0.115, 0.28, 0.03))
	_hang(geo, "cloth_green", o, yw, 0.085, -0.255, Vector3(0.21, 0.095, 0.03))
	_hang(geo, "cloth_cream", o, yw, -0.03, -0.04, Vector3(0.125, 0.06, 0.034))
	pin.call(o, yw, -0.03)
	o = ro.call(1.35)
	yw = -0.22
	_hang(geo, "cloth_green", o, yw, 0.03, -0.14, Vector3(0.115, 0.25, 0.03))
	_hang(geo, "cloth_green", o, yw, -0.085, -0.235, Vector3(0.21, 0.095, 0.03))
	_hang(geo, "cloth_cream", o, yw, 0.03, -0.04, Vector3(0.125, 0.06, 0.034))
	pin.call(o, yw, 0.03)


static func _woodpile(geo: Dictionary, cx: float, cz: float, along_x: bool) -> void:
	# Поленница: настил из досок, круглые поленья (тёмная кора + светлый торец-срез)
	# вперемешку с колотыми (тёмная кора по бокам, светлые торцы), неровная верхушка,
	# полено торчком, две стойки-упоры и щепа внизу. along_x — длинная сторона вдоль X.
	var pw := func(u: float, y: float, v: float) -> Vector3:
		return Vector3(cx + u, y, cz + v) if along_x else Vector3(cx + v, y, cz + u)
	var ps := func(du: float, dy: float, dv: float) -> Vector3:
		return Vector3(du, dy, dv) if along_x else Vector3(dv, dy, du)
	var lrot := Vector3(PI * 0.5, 0.0, 0.0) if along_x else Vector3(0.0, 0.0, PI * 0.5)
	# Круглое полено: кора cyl8 + светлая сердцевина, торчащая торцами с двух сторон.
	var rlog := func(u: float, y: float, v: float, r: float, ln: float, bark: String) -> void:
		var p: Vector3 = pw.call(u, y, v)
		Kit.cyl(geo, bark, p, r, ln, lrot, "cyl8")
		Kit.cyl(geo, "wood_light", p, r * 0.86, ln + 0.04, lrot, "cyl8")
	# Колотое полено — клин-призма (скошенный срез): тёмная кора по граням, светлый
	# торец-срез вкладкой-призмой, выступающей с обоих концов. roll крутит клин вокруг
	# продольной оси: 0 — остриём вверх, PI — вниз, ±PI/2 — набок.
	var srot := func(roll: float) -> Vector3:
		return Vector3(0.0, 0.0, roll) if along_x else Vector3(0.0, PI * 0.5, roll)
	var slog := func(u: float, y: float, v: float, hw: float, hh: float, ln: float, inner: String, roll: float = 0.0) -> void:
		var p: Vector3 = pw.call(u, y, v)
		var rot: Vector3 = srot.call(roll)
		Kit.put(geo, "wood_dark", p, Vector3(hw * 2.0, hh * 2.0, ln - 0.06), rot, "prism")
		Kit.put(geo, inner, p, Vector3(hw * 2.0 - 0.05, hh * 2.0 - 0.05, ln), rot, "prism")
	# Настил-поддон из двух тёмных досок.
	for sv: float in [-0.16, 0.16]:
		Kit.box(geo, "wood_dark", pw.call(0.0, 0.125, sv), ps.call(1.34, 0.05, 0.14))
	# Ряд 0 (низ): 2 круглых + 2 колотых (клин остриём вверх и вниз).
	rlog.call(-0.45, 0.30, 0.0, 0.15, 0.56, "wood_dark")
	slog.call(-0.15, 0.30, 0.0, 0.15, 0.145, 0.58, "crate", 0.0)
	rlog.call(0.15, 0.30, 0.0, 0.15, 0.56, "wood")
	slog.call(0.45, 0.30, 0.0, 0.15, 0.145, 0.56, "wood_light", PI)
	# Ряд 1: колотое — круглое — колотое, со сдвигом и разной глубиной посадки.
	slog.call(-0.30, 0.555, 0.02, 0.15, 0.145, 0.56, "wood_light", -PI * 0.5)
	rlog.call(0.0, 0.555, -0.01, 0.15, 0.58, "wood_dark")
	slog.call(0.30, 0.555, 0.01, 0.145, 0.14, 0.54, "crate", PI)
	# Ряд 2 (верхушка неровная, со сдвигом): одно колотое полено поверх центра.
	slog.call(0.02, 0.82, 0.01, 0.16, 0.13, 0.52, "wood_light", PI * 0.5)
	# Полено торчком у левого края (круглое, светлый торец с тёмной корой) и щепа на земле.
	Kit.cyl(geo, "wood_dark", pw.call(-0.60, 0.21, 0.37), 0.12, 0.42, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "wood_light", pw.call(-0.60, 0.22, 0.37), 0.10, 0.45, Vector3.ZERO, "cyl8")
	Kit.box(geo, "timber_honey", pw.call(-0.10, 0.022, 0.42), ps.call(0.17, 0.03, 0.07),
		Vector3(0.0, 0.5, 0.0))
	# Стойки-упоры по концам с небольшим наклоном наружу.
	for su: float in [-1.0, 1.0]:
		var tilt := 0.07 * su
		var trot := Vector3(0.0, 0.0, tilt) if along_x else Vector3(tilt, 0.0, 0.0)
		Kit.box(geo, "wood_dark", pw.call(su * 0.67, 0.46, 0.02), ps.call(0.09, 0.92, 0.09), trot)


static func _tub(geo: Dictionary, x: float, z: float) -> void:
	# Кадка-лохань: 8 клёпок-досок, тёмная выстилка нутра, два кованых обруча
	# с латунными заклёпками, толстый венец, утопленная вода с рябью и ковш.
	var stave_mat: Array[String] = ["wood", "bench_wood", "wood", "timber", "wood", "bench_wood", "wood", "wood_light"]
	var rim_mat: Array[String] = ["wood_light", "wood", "wood_light", "wood", "wood_light", "wood", "wood_light", "wood"]
	# Тёмная выстилка нутра: донце, щели между клёпками и тёмное дно над водой.
	Kit.cyl(geo, "wood_dark", Vector3(x, 0.185, z), 0.315, 0.36, Vector3(0.0, PI / 8.0, 0.0), "cyl8")
	# Клёпки: 8 досок по кругу, чуть разной высоты и выноса.
	for k in 8:
		var sa := PI * 0.25 * float(k)
		var j := sin(float(k) * 12.9898 + 1.7) * 0.5 + 0.5
		var rr := 0.33 + (j - 0.5) * 0.012
		Kit.box(geo, stave_mat[k],
			Vector3(x + sin(sa) * rr, 0.225 + (j - 0.5) * 0.02, z + cos(sa) * rr),
			Vector3(0.25, 0.37, 0.05), Vector3(0.0, sa, 0.0))
	# Два обруча (восьмигранные, вровень с клёпками) и латунные заклёпки на них.
	for hy: float in [0.125, 0.305]:
		Kit.cyl(geo, "iron", Vector3(x, hy, z), 0.392, 0.05, Vector3(0.0, PI / 8.0, 0.0), "cyl8")
		for ra: float in [0.0, PI * 0.5]:
			Kit.box(geo, "brass", Vector3(x + sin(ra) * 0.372, hy, z + cos(ra) * 0.372),
				Vector3(0.026, 0.026, 0.02), Vector3(0.0, ra, 0.0))
	# Толстый верхний венец: светлые доски вперемешку с тёмными.
	for k in 8:
		var ra := PI * 0.25 * float(k)
		Kit.box(geo, rim_mat[k],
			Vector3(x + sin(ra) * 0.335, 0.405, z + cos(ra) * 0.335),
			Vector3(0.31, 0.05, 0.08), Vector3(0.0, ra, 0.0))
	# Вода: глубокая тёмно-бирюзовая гладь glass утоплена ниже венца, по краю остаётся тень.
	Kit.cyl(geo, "glass", Vector3(x, 0.371, z), 0.272, 0.016, Vector3(0.0, PI / 8.0, 0.0), "cyl8")
	# Рябь: два концентрических кольца (светлый тонкий диск + накрывающий его диск цвета
	# воды, виден только ободок) и светлый блик-дуга на воде между кольцами.
	var wrot := Vector3(0.0, PI / 8.0, 0.0)
	for ring: Array in [[0.212, 0.184, 0.3816, "cloth_cream"], [0.138, 0.114, 0.3878, "shutter_blue"]]:
		Kit.cyl(geo, String(ring[3]), Vector3(x, float(ring[2]), z), float(ring[0]), 0.005, wrot, "cyl8")
		Kit.cyl(geo, "glass", Vector3(x, float(ring[2]) + 0.0015, z), float(ring[1]), 0.005, wrot, "cyl8")
	for i in 2:
		var aa := 3.78 + 0.27 * float(i)
		Kit.box(geo, "cloth_cream", Vector3(x + sin(aa) * 0.159, 0.3876, z + cos(aa) * 0.159),
			Vector3(0.085, 0.004, 0.016), Vector3(0.0, aa, 0.0))
	# Ковш-черпак: тёмная чаша в воде, ручка лежит на венце и уходит наружу-вверх.
	var la := 0.95
	var bp := Vector3(x, 0.37, z) + Vector3(sin(la), 0.0, cos(la)) * 0.19
	var bax := Vector3(sin(la) * sin(0.3), cos(0.3), cos(la) * sin(0.3))
	Kit.cyl(geo, "wood_light", bp, 0.085, 0.055, Vector3(0.3, la, 0.0), "cyl8")
	Kit.box(geo, "wood_dark", bp + bax * 0.026, Vector3(0.085, 0.012, 0.085), Vector3(0.3, la + PI * 0.25, 0.0))
	var hdir := Vector3(sin(la) * 0.867, 0.498, cos(la) * 0.867)
	Kit.box(geo, "wood_light", bp + hdir * 0.17, Vector3(0.034, 0.24, 0.034), Vector3(1.05, la, 0.0))
	# Мох у основания.
	Kit.box(geo, "foliage", Vector3(x + 0.24, 0.009, z + 0.20), Vector3(0.16, 0.018, 0.12), Vector3(0.0, -0.5, 0.0))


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
	# Точёная колонна на каменной плите: база, валики и шейки.
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.04, z), 0.36, 0.08)
	Kit.cyl(geo, "wood_dark", Vector3(x, 0.115, z), 0.30, 0.07)
	Kit.cyl(geo, "wood_dark", Vector3(x, 0.195, z), 0.17, 0.09, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "wood_dark", Vector3(x, 0.29, z), 0.095, 0.10, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "wood_dark", Vector3(x, 0.38, z), 0.14, 0.08, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "wood_dark", Vector3(x, 0.49, z), 0.085, 0.14, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "wood_dark", Vector3(x, 0.595, z), 0.135, 0.07, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "wood_dark", Vector3(x, 0.72, z), 0.10, 0.18, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "wood_dark", Vector3(x, 0.835, z), 0.22, 0.05)
	# Столешница и деревянный бортик.
	Kit.cyl(geo, "wood", Vector3(x, 0.89, z), 0.47, 0.06)
	Kit.torus(geo, "wood_dark", Vector3(x, 0.92, z), 0.47, 0.022)
	# Доска 8×8 в тёмной рамке: светлые клетки — тёплое дерево, не белые.
	Kit.box(geo, "wood_dark", Vector3(x, 0.93, z), Vector3(0.70, 0.02, 0.70))
	for i in 8:
		for j in 8:
			Kit.box(geo, "wood_light" if (i + j) % 2 == 0 else "wood_dark",
				Vector3(x - 0.28 + 0.08 * float(i), 0.937, z - 0.28 + 0.08 * float(j)),
				Vector3(0.079, 0.012, 0.079))
	# Фигуры: светлые — на тёмных клетках, тёмные — на светлых.
	var by := 0.943
	for side in 2:
		var pmat := "cream" if side == 0 else "iron"
		var ppos: Array = [Vector2(-0.12, -0.04), Vector2(-0.04, 0.04)]
		if side == 1:
			ppos = [Vector2(0.04, -0.04), Vector2(0.04, -0.12)]
		for p: Vector2 in ppos:
			Kit.cyl(geo, pmat, Vector3(x + p.x, by + 0.006, z + p.y), 0.024, 0.012, Vector3.ZERO, "cyl8")
			Kit.cone(geo, pmat, Vector3(x + p.x, by + 0.037, z + p.y), 0.021, 0.05)
			Kit.ball(geo, pmat, Vector3(x + p.x, by + 0.079, z + p.y), Vector3(0.021, 0.018, 0.021))
	# Ладьи: основание, ствол, раструб и зубцы.
	for spec: Array in [[-0.20, -0.12, "cream"], [0.20, -0.12, "iron"]]:
		var rx := x + float(spec[0])
		var rz := z + float(spec[1])
		var rmat := String(spec[2])
		Kit.cyl(geo, rmat, Vector3(rx, by + 0.007, rz), 0.028, 0.014, Vector3.ZERO, "cyl8")
		Kit.cyl(geo, rmat, Vector3(rx, by + 0.044, rz), 0.021, 0.06, Vector3.ZERO, "cyl8")
		Kit.cyl(geo, rmat, Vector3(rx, by + 0.082, rz), 0.028, 0.016, Vector3.ZERO, "cyl8")
		for cxx: float in [-0.02, 0.02]:
			for czz: float in [-0.02, 0.02]:
				Kit.box(geo, rmat, Vector3(rx + cxx, by + 0.098, rz + czz), Vector3(0.012, 0.016, 0.012))
	# Светлый король (0.04, 0.12) и тёмный конь (0.12, 0.12).
	var kx := x + 0.04
	var kz := z + 0.12
	Kit.cyl(geo, "cream", Vector3(kx, by + 0.007, kz), 0.03, 0.014, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "cream", Vector3(kx, by + 0.049, kz), 0.022, 0.07, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "cream", Vector3(kx, by + 0.09, kz), 0.028, 0.012, Vector3.ZERO, "cyl8")
	Kit.ball(geo, "cream", Vector3(kx, by + 0.115, kz), Vector3(0.019, 0.019, 0.019))
	Kit.box(geo, "cream", Vector3(kx, by + 0.152, kz), Vector3(0.012, 0.04, 0.012))
	Kit.box(geo, "cream", Vector3(kx, by + 0.157, kz), Vector3(0.03, 0.012, 0.012))
	var nx := x + 0.12
	var nz := z + 0.12
	Kit.cyl(geo, "iron", Vector3(nx, by + 0.007, nz), 0.028, 0.014, Vector3.ZERO, "cyl8")
	Kit.box(geo, "iron", Vector3(nx + 0.008, by + 0.053, nz), Vector3(0.03, 0.075, 0.038),
		Vector3(0.0, 0.0, -0.31))
	Kit.box(geo, "iron", Vector3(nx + 0.026, by + 0.099, nz), Vector3(0.062, 0.03, 0.036),
		Vector3(0.0, 0.0, -0.21))
	Kit.box(geo, "iron", Vector3(nx + 0.004, by + 0.119, nz), Vector3(0.012, 0.022, 0.03),
		Vector3(0.0, 0.0, -0.17))
	# Две табуретки: круглое сиденье, юбка, четыре ножки вразножку и проножки.
	for sz: float in [-0.76, 0.76]:
		var cz := z + sz
		Kit.cyl(geo, "bench_wood", Vector3(x, 0.45, cz), 0.21, 0.045)
		Kit.cyl(geo, "wood_dark", Vector3(x, 0.412, cz), 0.19, 0.035)
		for lx: float in [-0.135, 0.135]:
			for lz: float in [-0.135, 0.135]:
				Kit.put(geo, "wood", Vector3(x + lx, 0.205, cz + lz), Vector3(0.042, 0.42, 0.042),
					Vector3(-0.14 * signf(lz), 0.0, 0.14 * signf(lx)), "box")
		Kit.box(geo, "wood", Vector3(x, 0.165, cz - 0.15), Vector3(0.30, 0.03, 0.03))
		Kit.box(geo, "wood", Vector3(x, 0.165, cz + 0.15), Vector3(0.30, 0.03, 0.03))
		Kit.box(geo, "wood", Vector3(x - 0.15, 0.165, cz), Vector3(0.03, 0.03, 0.30))
		Kit.box(geo, "wood", Vector3(x + 0.15, 0.165, cz), Vector3(0.03, 0.03, 0.30))