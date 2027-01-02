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
	"fence": [Color(0.17, 0.29, 0.20), 0.7],
	# Литой чугун для боллардов, столбов и оград: тёмный, с холодным бликом.
	"cast_iron": [Color(0.21, 0.225, 0.275), 0.37],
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
	# Тёплый песочный; прежний (0.56,0.42,0.33) на солнце выбивался в белёсый крем.
	"sand": [Color(0.46, 0.36, 0.255), 1.0],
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
	elif key == "cast_iron":
		m.metallic = 0.62
		m.metallic_specular = 0.5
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


## Стержень между двумя точками: цилиндр, ось Y которого направлена по отрезку.
static func _rod(geo: Dictionary, mat: String, a: Vector3, b: Vector3, r: float,
		prim: String = "cyl8") -> void:
	var d := b - a
	if d.length_squared() < 1e-8:
		return
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD)
	if x.length_squared() < 1e-4:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y)
	Kit.put(geo, mat, (a + b) * 0.5, Vector3(r, d.length(), r), Basis(x, y, z).get_euler(), prim)


## Спиральная прядь вокруг вертикальной оси (cx, cz): segs стержней от y0 до y1.
static func _helix(geo: Dictionary, mat: String, cx: float, cz: float, y0: float, y1: float,
		orbit: float, r: float, turns: float, segs: int, phase: float) -> void:
	for i in segs:
		var a0 := phase + turns * TAU * float(i) / float(segs)
		var a1 := phase + turns * TAU * float(i + 1) / float(segs)
		var p0 := Vector3(cx + sin(a0) * orbit, lerpf(y0, y1, float(i) / float(segs)),
			cz + cos(a0) * orbit)
		var p1 := Vector3(cx + sin(a1) * orbit, lerpf(y0, y1, float(i + 1) / float(segs)),
			cz + cos(a1) * orbit)
		_rod(geo, mat, p0, p1, r)


static func _fence(geo: Dictionary, x0: float, x1: float, z: float, gate: bool) -> void:
	var w := x1 - x0
	var cx := (x0 + x1) * 0.5
	# Каменные столбы: плинт, ствол с поясами, карниз с шейкой и каменный шар.
	for px: float in [x0 + 0.09, x1 - 0.09]:
		Kit.box(geo, "stone_dark", Vector3(px, 0.09, z), Vector3(0.32, 0.18, 0.32))
		Kit.box(geo, "stone_dark", Vector3(px, 0.95, z), Vector3(0.24, 1.54, 0.24))
		Kit.box(geo, "stone_warm", Vector3(px, 0.50, z), Vector3(0.275, 0.07, 0.275))
		Kit.box(geo, "stone_warm", Vector3(px, 1.36, z), Vector3(0.275, 0.07, 0.275))
		Kit.box(geo, "stone_dark", Vector3(px, 1.755, z), Vector3(0.31, 0.07, 0.31))
		Kit.box(geo, "stone_dark", Vector3(px, 1.825, z), Vector3(0.35, 0.07, 0.35))
		Kit.cyl(geo, "stone_dark", Vector3(px, 1.89, z), 0.085, 0.06, Vector3.ZERO, "cyl8")
		Kit.ball(geo, "stone_warm", Vector3(px, 1.985, z), Vector3(0.085, 0.095, 0.085))
	if gate:
		# Две створки: рама из тёмных брусьев, филёнки из светлых досок с зазорами,
		# арочный верх с пиками, кованые жиковины, латунные кольца-ручки и засов.
		var inner_l := x0 + 0.225
		var inner_r := x1 - 0.225
		var leaf := (inner_r - inner_l - 0.05) * 0.5
		var arch: Array = [0.05, 0.17, 0.27, 0.17, 0.05]
		for side: float in [-1.0, 1.0]:
			var lcx := cx + side * (0.025 + leaf * 0.5)
			var hinge_x := cx + side * (0.025 + leaf)
			var latch_x := cx + side * 0.025
			# Стойки с коваными наконечниками и три пояса рамы.
			for sx2: float in [hinge_x - side * 0.05, latch_x + side * 0.05]:
				Kit.box(geo, "wood_dark", Vector3(sx2, 0.93, z), Vector3(0.10, 1.56, 0.075))
				Kit.box(geo, "iron", Vector3(sx2, 1.735, z), Vector3(0.105, 0.04, 0.085))
				Kit.ball(geo, "iron", Vector3(sx2, 1.80, z), Vector3(0.052, 0.062, 0.052))
			var span := leaf - 0.20
			for ry: float in [0.215, 0.98, 1.565]:
				Kit.box(geo, "wood_dark", Vector3(lcx, ry, z), Vector3(span, 0.085, 0.07))
			# Доски-филёнки: 5 досок, верхние кромки образуют арку; сверху — пики.
			var gapb := 0.022
			var pw := (span - 4.0 * gapb) / 5.0
			for k in 5:
				var bx := lcx - span * 0.5 + pw * 0.5 + float(k) * (pw + gapb)
				var top := 1.60 + float(arch[k])
				Kit.box(geo, "crate", Vector3(bx, (0.17 + top) * 0.5, z),
					Vector3(pw, top - 0.17, 0.045))
				Kit.put(geo, "crate", Vector3(bx, top + 0.055, z), Vector3(pw, 0.11, 0.045),
					Vector3.ZERO, "prism")
			# Накладные филёнки-рамки на обеих сторонах (нижняя половина створки).
			for bz2: float in [-0.041, 0.041]:
				Kit.box(geo, "wood", Vector3(lcx, 0.875, z + bz2), Vector3(span - 0.12, 0.032, 0.018))
				Kit.box(geo, "wood", Vector3(lcx, 0.315, z + bz2), Vector3(span - 0.12, 0.032, 0.018))
				for s2: float in [-1.0, 1.0]:
					Kit.box(geo, "wood", Vector3(lcx + s2 * (span * 0.5 - 0.076), 0.595, z + bz2),
						Vector3(0.032, 0.592, 0.018))
			# Укосина с обеих сторон.
			for bz: float in [0.052, -0.052]:
				var dx := -(side * (leaf - 0.26))
				Kit.box(geo, "wood", Vector3(lcx, 0.885, z + bz),
					Vector3(sqrt(dx * dx + 1.18 * 1.18), 0.075, 0.032),
					Vector3(0.0, 0.0, atan2(1.18, dx)))
			# Кованые жиковины: ушко на стойке, полоса с пикой, заклёпки — с двух сторон.
			for hy: float in [0.40, 1.42]:
				Kit.box(geo, "iron", Vector3(hinge_x - side * 0.012, hy, z), Vector3(0.07, 0.17, 0.10))
				for bz: float in [-0.052, 0.052]:
					Kit.box(geo, "iron", Vector3(hinge_x - side * 0.225, hy, z + bz),
						Vector3(0.42, 0.06, 0.028))
					Kit.put(geo, "iron", Vector3(hinge_x - side * 0.485, hy, z + bz),
						Vector3(0.11, 0.085, 0.028), Vector3(0.0, 0.0, side * PI * 0.5), "prism")
					for rx: float in [0.10, 0.24, 0.38]:
						Kit.box(geo, "brass", Vector3(hinge_x - side * rx, hy, z + bz),
							Vector3(0.028, 0.028, 0.036))
			# Латунные кольца-ручки на обеих сторонах у замка.
			for bz: float in [-0.046, 0.046]:
				Kit.box(geo, "brass", Vector3(latch_x + side * 0.045, 1.12, z + bz),
					Vector3(0.07, 0.16, 0.024))
				Kit.torus(geo, "brass", Vector3(latch_x + side * 0.045, 1.06, z + bz * 1.42),
					0.05, 0.012, Vector3(PI * 0.5, 0.0, 0.0))
		# Засов на фронтальной стороне: полоса через зазор, ручка-шишечка и скоба.
		Kit.box(geo, "iron", Vector3(cx - 0.10, 1.25, z + 0.066), Vector3(0.38, 0.055, 0.03))
		Kit.box(geo, "brass", Vector3(cx - 0.21, 1.25, z + 0.086), Vector3(0.05, 0.10, 0.045))
		Kit.box(geo, "iron", Vector3(cx + 0.075, 1.25, z + 0.05), Vector3(0.055, 0.12, 0.02))
		Kit.box(geo, "iron", Vector3(cx + 0.075, 1.25, z + 0.066), Vector3(0.08, 0.03, 0.02))
		return
	# Цоколь-бордюр, две прожилины сзади и штакетник: высокие с двускатным остриём
	# чередуются с пониженными — с плечиками и узким зубцом.
	Kit.box(geo, "stone_dark", Vector3(cx, 0.07, z), Vector3(w - 0.42, 0.14, 0.17))
	Kit.box(geo, "fence", Vector3(cx, 0.44, z - 0.035), Vector3(w - 0.42, 0.075, 0.05))
	Kit.box(geo, "fence", Vector3(cx, 1.34, z - 0.035), Vector3(w - 0.42, 0.075, 0.05))
	var span := w - 0.56
	var n := maxi(1, int(span / 0.255))
	var tops: Array = [1.86, 1.74, 1.82, 1.74]
	for i in n + 1:
		var px2 := x0 + 0.28 + span * float(i) / float(n)
		var top: float = float(tops[i % 4])
		if i % 2 == 0:
			Kit.box(geo, "fence", Vector3(px2, (0.14 + top - 0.11) * 0.5, z + 0.012),
				Vector3(0.105, top - 0.25, 0.042))
			Kit.put(geo, "fence", Vector3(px2, top - 0.055, z + 0.012),
				Vector3(0.105, 0.11, 0.042), Vector3.ZERO, "prism")
		else:
			Kit.box(geo, "fence", Vector3(px2, (0.14 + top - 0.17) * 0.5, z + 0.012),
				Vector3(0.105, top - 0.31, 0.042))
			Kit.box(geo, "fence", Vector3(px2, top - 0.12, z + 0.012), Vector3(0.054, 0.10, 0.042))
			Kit.put(geo, "fence", Vector3(px2, top - 0.035, z + 0.012),
				Vector3(0.054, 0.07, 0.042), Vector3.ZERO, "prism")


static func _bollard(geo: Dictionary, x: float, z: float) -> void:
	# Чугунный литой боллард: ступенчатое основание с пузатой базой и латунным
	# поясом, каннелированный ствол, витая шея, шар-навершие с латунной шишкой
	# и латунное кольцо с короткой цепью на боку.
	Kit.cyl(geo, "iron", Vector3(x, 0.024, z), 0.16, 0.048, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "cast_iron", Vector3(x, 0.062, z), 0.142, 0.03, Vector3.ZERO, "cyl8")
	Kit.ball(geo, "cast_iron", Vector3(x, 0.148, z), Vector3(0.132, 0.078, 0.132))
	Kit.cyl(geo, "cast_iron", Vector3(x, 0.236, z), 0.094, 0.032, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "brass", Vector3(x, 0.266, z), 0.104, 0.03, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "cast_iron", Vector3(x, 0.365, z), 0.07, 0.17, Vector3.ZERO, "cyl8")
	for i in 8:
		var a := TAU * float(i) / 8.0
		Kit.cyl(geo, "cast_iron", Vector3(x + sin(a) * 0.08, 0.365, z + cos(a) * 0.08),
			0.021, 0.156, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "cast_iron", Vector3(x, 0.462, z), 0.098, 0.036, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "cast_iron", Vector3(x, 0.555, z), 0.04, 0.15, Vector3.ZERO, "cyl8")
	_helix(geo, "cast_iron", x, z, 0.492, 0.622, 0.054, 0.019, 1.3, 7, 0.0)
	_helix(geo, "cast_iron", x, z, 0.492, 0.622, 0.054, 0.019, 1.3, 7, PI)
	Kit.cyl(geo, "brass", Vector3(x, 0.646, z), 0.074, 0.03, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "cast_iron", Vector3(x, 0.676, z), 0.09, 0.03, Vector3.ZERO, "cyl8")
	Kit.ball(geo, "cast_iron", Vector3(x, 0.776, z), Vector3(0.102, 0.10, 0.102))
	Kit.cyl(geo, "brass", Vector3(x, 0.868, z), 0.05, 0.024, Vector3.ZERO, "cyl8")
	Kit.ball(geo, "brass", Vector3(x, 0.898, z), Vector3(0.04, 0.046, 0.04))
	Kit.cone(geo, "brass", Vector3(x, 0.948, z), 0.026, 0.05)
	# Кольцо надето на латунный пояс, цепь из трёх звеньев свисает сбоку.
	Kit.torus(geo, "brass", Vector3(x + 0.098, 0.648, z), 0.03, 0.011,
		Vector3(PI * 0.5, 0.0, 0.0))
	Kit.torus(geo, "brass", Vector3(x + 0.104, 0.598, z), 0.024, 0.009,
		Vector3(PI * 0.5, 0.0, 0.0))
	Kit.torus(geo, "brass", Vector3(x + 0.102, 0.56, z), 0.024, 0.009,
		Vector3(0.0, 0.0, PI * 0.5))


static func _bench(geo: Dictionary, x: float, z: float, yaw_deg: float) -> void:
	var yaw := deg_to_rad(yaw_deg)
	var c := cos(yaw)
	var s := sin(yaw)
	var rot := Vector3(0.0, yaw, 0.0)
	var place := func(lx: float, ly: float, lz: float) -> Vector3:
		return Vector3(x + lx * c + lz * s, ly, z - lx * s + lz * c)
	# Сиденье и спинка — по три доски с зазором; спинка наклонена назад на 8°.
	# У каждой доски светлая фаска по передней кромке: ловит свет, рейка не плоская.
	var tilt := deg_to_rad(-8.0)
	for pz: float in [-0.105, 0.045, 0.195]:
		Kit.box(geo, "bench_wood", place.call(0.0, 0.455, pz), Vector3(1.70, 0.045, 0.145), rot)
		Kit.box(geo, "crate", place.call(0.0, 0.474, pz + 0.066), Vector3(1.70, 0.016, 0.022),
			Vector3(PI * 0.25, yaw, 0.0))
	for by: float in [0.655, 0.785, 0.915]:
		var bz := -0.235 - (by - 0.60) * tan(-tilt)
		Kit.box(geo, "bench_wood", place.call(0.0, by, bz), Vector3(1.70, 0.115, 0.04),
			Vector3(tilt, yaw, 0.0))
		Kit.box(geo, "crate", place.call(0.0, by + 0.047, bz + 0.013), Vector3(1.70, 0.020, 0.018),
			Vector3(tilt - PI * 0.25, yaw, 0.0))
	# Крепёж реек к чугунным щекам — латунные болты впотай у каждого конца.
	for side: float in [-0.78, 0.78]:
		for pz2: float in [-0.105, 0.045, 0.195]:
			Kit.box(geo, "brass", place.call(side, 0.480, pz2), Vector3(0.030, 0.012, 0.030), rot)
		for by2: float in [0.655, 0.785, 0.915]:
			var bz2 := -0.235 - (by2 - 0.60) * tan(-tilt) + 0.024
			Kit.box(geo, "brass", place.call(side, by2, bz2), Vector3(0.030, 0.030, 0.012),
				Vector3(tilt, yaw, 0.0))
	# Стержень литой щеки в её плоскости (Y-Z): от (ay, az) до (by, bz).
	var bar := func(sd: float, ay: float, az: float, by3: float, bz3: float, wx: float,
			wd: float) -> void:
		var dy := by3 - ay
		var dz := bz3 - az
		Kit.box(geo, "iron", place.call(sd, (ay + by3) * 0.5, (az + bz3) * 0.5),
			Vector3(wx, sqrt(dy * dy + dz * dz), wd), Vector3(atan2(dz, dy), yaw, 0.0))
	# Завиток-волюта: диск в плоскости щеки, у большого — латунная пуговка-ось.
	var volute := func(sd: float, vy: float, vz: float, r: float, hub: bool) -> void:
		Kit.cyl(geo, "iron", place.call(sd, vy, vz), r, 0.058,
			Vector3(0.0, yaw, PI * 0.5), "cyl8")
		if hub:
			Kit.cyl(geo, "brass", place.call(sd, vy, vz), r * 0.34, 0.072,
				Vector3(0.0, yaw, PI * 0.5), "cyl8")
	for side: float in [-0.78, 0.78]:
		# Чугунные лапы, передняя нога и наклонная задняя, царга под сиденьем.
		Kit.box(geo, "iron", place.call(side, 0.03, 0.205), Vector3(0.105, 0.06, 0.17), rot)
		Kit.box(geo, "iron", place.call(side, 0.03, -0.185), Vector3(0.105, 0.06, 0.17), rot)
		bar.call(side, 0.06, 0.195, 0.43, 0.235, 0.062, 0.058)
		bar.call(side, 0.43, 0.235, 0.685, 0.265, 0.058, 0.055)
		bar.call(side, 0.05, -0.185, 0.43, -0.265, 0.062, 0.06)
		bar.call(side, 0.43, 0.235, 0.43, -0.265, 0.055, 0.055)
		# Спинка-стойка с наклоном за досками и латунный наконечник.
		bar.call(side, 0.43, -0.265, 0.965, -0.335, 0.062, 0.055)
		Kit.cone(geo, "brass", place.call(side, 1.005, -0.341), 0.048, 0.085)
		# Подлокотник с деревянной накладкой и завитком-волютой на носке.
		bar.call(side, 0.685, 0.265, 0.685, -0.265, 0.05, 0.045)
		Kit.box(geo, "bench_wood", place.call(side, 0.722, 0.02), Vector3(0.088, 0.032, 0.50), rot)
		volute.call(side, 0.685, 0.275, 0.072, true)
		volute.call(side, 0.565, 0.175, 0.062, true)
		volute.call(side, 0.40, -0.24, 0.052, false)
		# Арочка под сиденьем и латунная шишка-подвеска в замке арки.
		bar.call(side, 0.41, 0.20, 0.345, 0.02, 0.05, 0.045)
		bar.call(side, 0.41, -0.20, 0.345, 0.02, 0.05, 0.045)
		Kit.cone(geo, "brass", place.call(side, 0.305, 0.02), 0.042, 0.085,
			Vector3(PI, yaw, 0.0))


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
	# Праздничная гирлянда через улицу: два чугунных столба с каменной базой,
	# каннелированным пьедесталом, латунными поясами, капителью и шпилем-шишкой;
	# витой трос (тёмная основа + светлая спиральная прядь), 11 вымпелов разной
	# величины с каймой и вкладкой, 4 бумажных фонарика с кистями, банты на столбах;
	# у x=196 — гербовый баннер с бахромой и подвесами.
	var z0 := 55.75
	var z1 := 63.35
	var rope_y := func(t: float) -> float:
		return 4.56 - 1.36 * t * (1.0 - t)
	for gz: float in [z0, z1]:
		var inward := 1.0 if gz < 59.0 else -1.0
		# Каменная база и чугунный пьедестал с рёбрами.
		Kit.cyl(geo, "stone_dark", Vector3(x, 0.09, gz), 0.25, 0.18, Vector3.ZERO, "cyl8")
		Kit.cyl(geo, "stone_warm", Vector3(x, 0.22, gz), 0.20, 0.08, Vector3.ZERO, "cyl8")
		Kit.cyl(geo, "cast_iron", Vector3(x, 0.31, gz), 0.155, 0.10, Vector3.ZERO, "cyl8")
		Kit.cyl(geo, "cast_iron", Vector3(x, 0.46, gz), 0.115, 0.22, Vector3.ZERO, "cyl8")
		for i in 4:
			var fa := TAU * (float(i) + 0.5) / 4.0
			Kit.box(geo, "cast_iron", Vector3(x + sin(fa) * 0.112, 0.46, gz + cos(fa) * 0.112),
				Vector3(0.058, 0.17, 0.032), Vector3(0.0, fa, 0.0))
		Kit.cyl(geo, "brass", Vector3(x, 0.595, gz), 0.125, 0.05, Vector3.ZERO, "cyl8")
		Kit.cyl(geo, "cast_iron", Vector3(x, 0.725, gz), 0.09, 0.20, Vector3.ZERO, "cyl8")
		Kit.cyl(geo, "brass", Vector3(x, 0.845, gz), 0.105, 0.05, Vector3.ZERO, "cyl8")
		# Ствол с латунными поясами.
		Kit.cyl(geo, "metal", Vector3(x, 2.60, gz), 0.052, 3.50)
		for cy: float in [1.55, 2.35, 3.15, 3.95]:
			Kit.cyl(geo, "brass", Vector3(x, cy, gz), 0.072, 0.055, Vector3.ZERO, "cyl8")
		# Капитель под тросом (y≈4.56) и навершие-шпиль.
		Kit.cyl(geo, "brass", Vector3(x, 4.385, gz), 0.085, 0.05, Vector3.ZERO, "cyl8")
		Kit.cyl(geo, "cast_iron", Vector3(x, 4.465, gz), 0.092, 0.11, Vector3.ZERO, "cyl8")
		Kit.cyl(geo, "brass", Vector3(x, 4.545, gz), 0.12, 0.05, Vector3.ZERO, "cyl8")
		Kit.cyl(geo, "brass", Vector3(x, 4.60, gz), 0.062, 0.06, Vector3.ZERO, "cyl8")
		Kit.ball(geo, "brass", Vector3(x, 4.70, gz), Vector3(0.10, 0.105, 0.10))
		Kit.cyl(geo, "brass", Vector3(x, 4.82, gz), 0.045, 0.04, Vector3.ZERO, "cyl8")
		Kit.cone(geo, "brass", Vector3(x, 4.895, gz), 0.045, 0.15)
		# Бант: две петли, две ленты-хвоста и латунный узел.
		var bz0 := gz + inward * 0.15
		for s: float in [-1.0, 1.0]:
			Kit.box(geo, "cloth_red", Vector3(x, 4.44, bz0 + s * 0.085),
				Vector3(0.14, 0.085, 0.038), Vector3(0.0, PI * 0.5, s * 0.5))
			Kit.box(geo, "cloth_red", Vector3(x, 4.30, bz0 + s * 0.045),
				Vector3(0.058, 0.20, 0.028), Vector3(0.0, PI * 0.5, s * 0.17))
		Kit.box(geo, "cloth_red", Vector3(x, 4.43, bz0), Vector3(0.05, 0.08, 0.09))
		Kit.ball(geo, "brass", Vector3(x, 4.43, bz0), Vector3(0.046, 0.046, 0.046))
	# Витой трос: тёмная основа из 10 сегментов и светлая спиральная прядь.
	var rsegs := 10
	for i in rsegs:
		var t0 := float(i) / float(rsegs)
		var t1 := float(i + 1) / float(rsegs)
		_rod(geo, "iron", Vector3(x, rope_y.call(t0), lerpf(z0, z1, t0)),
			Vector3(x, rope_y.call(t1), lerpf(z0, z1, t1)), 0.022)
	for i in 20:
		var t0 := float(i) / 20.0
		var t1 := float(i + 1) / 20.0
		var ph0 := t0 * 5.0 * TAU
		var ph1 := t1 * 5.0 * TAU
		var c0 := Vector3(x + sin(ph0) * 0.027, rope_y.call(t0) + cos(ph0) * 0.027, lerpf(z0, z1, t0))
		var c1 := Vector3(x + sin(ph1) * 0.027, rope_y.call(t1) + cos(ph1) * 0.027, lerpf(z0, z1, t1))
		_rod(geo, "wood_light", c0, c1, 0.012)
	# 11 треугольных вымпелов разной величины: полотно, вкладка-треугольник
	# контрастного тона, верхняя кайма и латунная петелька на тросе.
	var pal := ["cloth_red", "cloth_cream", "cloth_blue", "cloth_cream", "cloth_green", "cloth_cream",
		"flowers_yellow", "cloth_cream", "cloth_red", "cloth_cream", "cloth_blue"]
	var acc := ["cloth_cream", "cloth_red", "cloth_cream", "cloth_blue", "cloth_cream", "cloth_green",
		"cloth_red", "flowers_yellow", "cloth_cream", "cloth_blue", "cloth_cream"]
	var widths: Array[float] = [0.36, 0.31, 0.39, 0.33, 0.37, 0.32, 0.38, 0.33, 0.36, 0.31, 0.36]
	var heights: Array[float] = [0.46, 0.40, 0.50, 0.42, 0.46, 0.40, 0.48, 0.42, 0.46, 0.40, 0.46]
	for i in 11:
		var t := (float(i) + 0.5) / 11.0
		var fy: float = rope_y.call(t) - 0.012
		var fz := lerpf(z0, z1, t)
		var w := widths[i]
		var h := heights[i]
		Kit.put(geo, pal[i], Vector3(x, fy - h * 0.5, fz), Vector3(w, h, 0.024),
			Vector3(0.0, PI * 0.5, PI), "prism")
		Kit.put(geo, acc[i], Vector3(x, fy - h * 0.5, fz), Vector3(w * 0.46, h * 0.44, 0.032),
			Vector3(0.0, PI * 0.5, PI), "prism")
		Kit.box(geo, acc[i], Vector3(x, fy - 0.035, fz), Vector3(0.036, 0.07, w + 0.022))
		Kit.box(geo, "brass", Vector3(x, fy - 0.004, fz), Vector3(0.026, 0.05, 0.034))
	# 4 бумажных фонарика с латунными колпачками, кистями и нитью (в промежутках
	# между вымпелами у концов — не перекрывают баннер).
	var lantern_t: Array[float] = [1.0 / 11.0, 2.0 / 11.0, 9.0 / 11.0, 10.0 / 11.0]
	var lantern_mat := ["flowers_yellow", "cloth_red", "cloth_red", "flowers_yellow"]
	for li in 4:
		var lt := lantern_t[li]
		var lz := lerpf(z0, z1, lt)
		var ly0: float = rope_y.call(lt) - 0.02
		var yc := ly0 - 0.22
		if li == 0 or li == 3:
			yc = ly0 - 0.19
		_rod(geo, "iron", Vector3(x, ly0, lz), Vector3(x, yc + 0.13, lz), 0.008)
		Kit.ball(geo, lantern_mat[li], Vector3(x, yc, lz), Vector3(0.095, 0.11, 0.095))
		Kit.cyl(geo, "brass", Vector3(x, yc + 0.115, lz), 0.055, 0.04, Vector3.ZERO, "cyl8")
		Kit.cyl(geo, "brass", Vector3(x, yc - 0.112, lz), 0.05, 0.03, Vector3.ZERO, "cyl8")
		Kit.box(geo, "brass" if li % 2 == 0 else "cloth_red",
			Vector3(x, yc - 0.165, lz), Vector3(0.032, 0.085, 0.032))
		Kit.ball(geo, "brass", Vector3(x, yc - 0.215, lz), Vector3(0.022, 0.024, 0.022))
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
			var ry: float = rope_y.call(t)
			var h := ry - (by + 0.43)
			Kit.cyl(geo, "iron", Vector3(x, (by + 0.43) + h * 0.5, bz + dz), 0.02, h,
				Vector3.ZERO, "cyl8")


static func _barrel(geo: Dictionary, x: float, z: float, y0: float = 0.0) -> void:
	# Пузатая бочка: 16 клёпок в два яруса (низ расширяется к пузу, верх сужается),
	# тёмная сердцевина в щелях, четыре обруча по профилю с латунными заклёпками,
	# утопленное донце из досок с пробкой и латунный кран на деревянной колодке.
	var stave_mats: Array[String] = ["crate", "bench_wood", "crate", "timber_honey", "bench_wood", "crate"]
	# Радиус осевой линии клёпок по высоте: 0.31 у торцов, 0.355 на пузе (y 0.43).
	var r_mid := func(hy: float) -> float:
		return 0.31 + (0.045 * (hy - 0.02) / 0.41 if hy <= 0.43 else 0.045 * (0.86 - hy) / 0.43)
	var len0 := sqrt(0.41 * 0.41 + 0.045 * 0.045)
	var len1 := sqrt(0.43 * 0.43 + 0.045 * 0.045)
	for i in 16:
		var a := TAU * float(i) / 16.0
		var sm := stave_mats[i % stave_mats.size()]
		for half in 2:
			var cy: float = 0.225 if half == 0 else 0.645
			var slen: float = len0 if half == 0 else len1
			var ang: float = atan(0.045 / 0.41) if half == 0 else -atan(0.045 / 0.43)
			Kit.box(geo, sm, Vector3(x + sin(a) * 0.3325, y0 + cy, z + cos(a) * 0.3325),
				Vector3(0.124, slen, 0.05), Vector3(ang, a, 0.0))
	# Тёмная сердцевина: видна в щелях, которые расходятся к пузу.
	Kit.cyl(geo, "wood_dark", Vector3(x, y0 + 0.40, z), 0.308, 0.80, Vector3(0.0, PI / 16.0, 0.0))
	# Обручи по профилю бочки: грань обруча параллельна грани клёпки.
	for hy: float in [0.105, 0.30, 0.56, 0.755]:
		var ro: float = float(r_mid.call(hy)) + 0.0255
		Kit.cyl(geo, "iron", Vector3(x, y0 + hy, z), (ro + 0.004) / cos(PI / 16.0), 0.062,
			Vector3(0.0, PI / 16.0, 0.0))
		for ra: float in [0.0, PI * 0.5, PI, PI * 1.5]:
			Kit.box(geo, "brass", Vector3(x + sin(ra) * (ro + 0.010), y0 + hy, z + cos(ra) * (ro + 0.010)),
				Vector3(0.042, 0.05, 0.022), Vector3(0.0, ra, 0.0))
	# Утопленное донце из четырёх досок (ниже кромки клёпок) и пробка с ключом.
	for lid: Array in [[-0.195, 0.40], [-0.065, 0.54], [0.065, 0.54], [0.195, 0.40]]:
		Kit.box(geo, "crate" if int(round(float(lid[0]) * 100.0)) % 3 != 0 else "bench_wood",
			Vector3(x, y0 + 0.80, z + float(lid[0])), Vector3(float(lid[1]), 0.042, 0.118))
	Kit.cyl(geo, "brass", Vector3(x + 0.10, y0 + 0.842, z - 0.06), 0.046, 0.055,
		Vector3.ZERO, "cyl8")
	Kit.box(geo, "wood_light", Vector3(x + 0.10, y0 + 0.878, z - 0.06), Vector3(0.095, 0.022, 0.03),
		Vector3(0.0, 0.5, 0.0))
	# Кран: тёмная колодка-втулка в клёпке, латунный корпус, носик и Т-образный ключ.
	Kit.box(geo, "wood_dark", Vector3(x + 0.345, y0 + 0.20, z), Vector3(0.07, 0.125, 0.105))
	Kit.cyl(geo, "brass", Vector3(x + 0.405, y0 + 0.20, z), 0.034, 0.13,
		Vector3(0.0, 0.0, PI * 0.5), "cyl8")
	Kit.cyl(geo, "brass", Vector3(x + 0.462, y0 + 0.163, z), 0.024, 0.095, Vector3.ZERO, "cyl8")
	Kit.box(geo, "brass", Vector3(x + 0.425, y0 + 0.272, z), Vector3(0.03, 0.10, 0.03))
	Kit.box(geo, "brass", Vector3(x + 0.425, y0 + 0.318, z), Vector3(0.10, 0.028, 0.032))


static func _crate(geo: Dictionary, x: float, z: float, s: float = 0.6, y0: float = 0.0,
		yaw: float = 0.0) -> void:
	var cs := cos(yaw)
	var sn := sin(yaw)
	var rot := Vector3(0.0, yaw, 0.0)
	# Точка на грани ящика: fa — азимут грани, fo — вынос от оси, ft — вдоль грани.
	var face := func(fa: float, fo: float, ft: float, fy: float) -> Vector3:
		return Vector3(x + sin(fa) * fo + cos(fa) * ft, fy, z + cos(fa) * fo - sin(fa) * ft)
	# Полозья-поддон 0.02: верх ящика = y0 + s + 0.02, стопка встаёт без зазора.
	for lz: float in [-s * 0.3, s * 0.3]:
		Kit.box(geo, "wood_dark", Vector3(x + lz * sn, y0 + 0.01, z + lz * cs),
			Vector3(s, 0.02, 0.06), rot)
	var by := y0 + 0.02
	# Тёмная «внутренность» видна в зазорах между досками.
	Kit.box(geo, "wood_dark", Vector3(x, by + s * 0.5, z), Vector3(s - 0.04, s - 0.02, s - 0.04), rot)
	var pw := (s - 0.06) / 3.0
	for k in 4:
		var ay := yaw + PI * 0.5 * float(k)
		for j in 3:
			Kit.box(geo, "crate" if j != 1 else "bench_wood",
				face.call(ay, s * 0.5, 0.0, by + 0.03 + pw * (float(j) + 0.5)),
				Vector3(s, pw - 0.025, 0.03), Vector3(0.0, ay, 0.0))
	for j in 3:
		var pz: float = (float(j) - 1.0) * pw
		Kit.box(geo, "crate" if j != 1 else "bench_wood",
			Vector3(x + pz * sn, by + s - 0.015, z + pz * cs),
			Vector3(s, 0.03, pw - 0.025), rot)
	# Уголки-стойки, железные накладки и латунные гвозди сверху.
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
			Kit.box(geo, "brass", Vector3(cxp, by + s - 0.004, czp),
				Vector3(0.026, 0.014, 0.026), rot)
	# Нащельники наискось на боках (+X/-X) с двумя гвоздями по концам.
	for k1 in [1, 3]:
		var ay1: float = yaw + PI * 0.5 * float(k1)
		var sg: float = 1.0 if k1 == 1 else -1.0
		Kit.box(geo, "bench_wood", face.call(ay1, s * 0.5 + 0.020, 0.0, by + s * 0.5),
			Vector3(0.058, s * 1.30, 0.022), Vector3(0.0, ay1, sg * PI * 0.25))
		for e in [-1.0, 1.0]:
			Kit.box(geo, "iron",
				face.call(ay1, s * 0.5 + 0.034, e * 0.325 * s, by + s * 0.5 - e * sg * 0.325 * s),
				Vector3(0.03, 0.03, 0.018), Vector3(0.0, ay1, 0.0))
	# Клеймо на передней и задней гранях: тёмная плашка с ромбом и две строки-полосы.
	for k2 in [0, 2]:
		var ay2: float = yaw + PI * 0.5 * float(k2)
		Kit.box(geo, "wood_dark", face.call(ay2, s * 0.5 + 0.022, -s * 0.15, by + s * 0.80),
			Vector3(s * 0.34, s * 0.19, 0.014), Vector3(0.0, ay2, 0.0))
		Kit.box(geo, "timber_honey", face.call(ay2, s * 0.5 + 0.032, -s * 0.15, by + s * 0.80),
			Vector3(s * 0.095, s * 0.095, 0.008), Vector3(0.0, ay2, PI * 0.25))
		Kit.box(geo, "wood_dark", face.call(ay2, s * 0.5 + 0.021, -s * 0.15, by + s * 0.52),
			Vector3(s * 0.30, s * 0.045, 0.012), Vector3(0.0, ay2, 0.0))
		Kit.box(geo, "wood_dark", face.call(ay2, s * 0.5 + 0.021, -s * 0.19, by + s * 0.43),
			Vector3(s * 0.22, s * 0.045, 0.012), Vector3(0.0, ay2, 0.0))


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
	# Афишная тумба Пскова: ступенчатое каменное основание, клёпаное деревянное
	# тело с 12 досками и латунными обручами, три афиши с каймой, заголовком,
	# строками и печатью, карниз с зубчиками, шатровая кровля и шишка-навершие.
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.06, z), 0.46, 0.12, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "stone_warm", Vector3(x, 0.155, z), 0.41, 0.07, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.235, z), 0.37, 0.09, Vector3.ZERO, "cyl8")
	# Тёмное нутро между досками и ось.
	Kit.cyl(geo, "wood_dark", Vector3(x, 1.10, z), 0.31, 1.72)
	# 12 клёпок-досок: чередование тонов, чуть разная толщина и вынос.
	var stave_mat: Array[String] = ["wood", "wood_light", "wood", "bench_wood", "wood", "wood_light"]
	for i in 12:
		var a := TAU * float(i) / 12.0
		var j := sin(float(i) * 7.31 + 0.6) * 0.5 + 0.5
		var rr := 0.328 + (j - 0.5) * 0.008
		Kit.box(geo, stave_mat[i % stave_mat.size()],
			Vector3(x + sin(a) * rr, 1.095, z + cos(a) * rr),
			Vector3(0.168, 1.70, 0.04), Vector3(0.0, a, 0.0))
	# Латунные обручи с заклёпками (по 4 на обруч).
	for by: float in [0.315, 1.075, 1.855]:
		Kit.cyl(geo, "brass" if by > 1.0 and by < 1.2 else "iron",
			Vector3(x, by, z), 0.356, 0.055)
		for i in 4:
			var a := PI * 0.25 + TAU * float(i) / 4.0
			Kit.box(geo, "brass", Vector3(x + sin(a) * 0.358, by, z + cos(a) * 0.358),
				Vector3(0.03, 0.03, 0.022), Vector3(0.0, a, 0.0))
	# Три афиши: полотнище из трёх изогнутых по цилиндру полос, цветная кайма,
	# шапка-плашка, строки-слова, круглая печать и загнутый уголок.
	var posters: Array = [
		[0.35, "cloth_red", "cloth_cream", "flowers_yellow"],
		[0.35 + TAU / 3.0, "cloth_blue", "cloth_cream", "cloth_red"],
		[0.35 + 2.0 * TAU / 3.0, "cloth_green", "cloth_cream", "flowers_yellow"],
	]
	for poster: Array in posters:
		var pa: float = poster[0]
		var head: String = poster[1]
		var paper: String = poster[2]
		var accent: String = poster[3]
		var pr := 0.353
		var face := func(da: float, lx: float, ly: float, out: float) -> Vector3:
			var a := pa + da
			var u := Vector3(sin(a), 0.0, cos(a))
			var t := Vector3(cos(a), 0.0, -sin(a))
			return Vector3(x, 1.26 + ly, z) + u * (pr + out) + t * lx
		# Полосы полотнища: центр и две боковины, обнимающие цилиндр.
		for seg: Array in [[-0.30, 0.115], [0.0, 0.205], [0.30, 0.115]]:
			Kit.box(geo, paper, face.call(float(seg[0]), 0.0, 0.0, 0.0),
				Vector3(float(seg[1]), 0.50, 0.014), Vector3(0.0, pa + float(seg[0]), 0.0))
			Kit.box(geo, head, face.call(float(seg[0]), 0.0, 0.238, 0.009),
				Vector3(float(seg[1]) + 0.004, 0.030, 0.010), Vector3(0.0, pa + float(seg[0]), 0.0))
			Kit.box(geo, head, face.call(float(seg[0]), 0.0, -0.238, 0.009),
				Vector3(float(seg[1]) + 0.004, 0.024, 0.010), Vector3(0.0, pa + float(seg[0]), 0.0))
		for da: float in [-0.445, 0.445]:
			Kit.box(geo, head, face.call(da, 0.0, 0.0, 0.009),
				Vector3(0.016, 0.495, 0.010), Vector3(0.0, pa + da, 0.0))
		# Шапка-плашка с «заголовком» и медальоном.
		Kit.box(geo, head, face.call(0.0, 0.0, 0.125, 0.011), Vector3(0.19, 0.105, 0.010),
			Vector3(0.0, pa, 0.0))
		Kit.box(geo, accent, face.call(0.0, -0.02, 0.125, 0.019), Vector3(0.115, 0.032, 0.008),
			Vector3(0.0, pa, 0.0))
		Kit.box(geo, paper, face.call(0.0, 0.072, 0.125, 0.019), Vector3(0.030, 0.046, 0.008),
			Vector3(0.0, pa, 0.0))
		# Строки-слова: 5 строк разной длины.
		var widths: Array[float] = [0.14, 0.17, 0.155, 0.175, 0.10]
		for k in 5:
			var ly := 0.03 - float(k) * 0.056
			Kit.box(geo, "wood_dark", face.call(0.0, -0.085 + float(widths[k]) * 0.5, ly, 0.010),
				Vector3(float(widths[k]), 0.020, 0.008), Vector3(0.0, pa, 0.0))
		# Печать-медальон и подпись внизу.
		Kit.cyl(geo, accent, face.call(0.0, 0.068, -0.155, 0.008), 0.038, 0.008,
			Vector3(PI * 0.5, pa, 0.0), "cyl8")
		Kit.cyl(geo, head, face.call(0.0, 0.068, -0.155, 0.016), 0.016, 0.008,
			Vector3(PI * 0.5, pa, 0.0), "cyl8")
		Kit.box(geo, "wood_dark", face.call(0.0, -0.05, -0.155, 0.010), Vector3(0.105, 0.016, 0.008),
			Vector3(0.0, pa, 0.0))
		# Загнутый уголок афиши.
		Kit.put(geo, paper, face.call(0.0, 0.092, -0.20, 0.014), Vector3(0.068, 0.068, 0.010),
			Vector3(0.0, pa, PI * 0.25), "prism")
	# Венчающий карниз: зубчики, латунный пояс, две ступени и шатровая кровля.
	for i in 16:
		var a := TAU * float(i) / 16.0
		Kit.box(geo, "cream", Vector3(x + sin(a) * 0.385, 1.915, z + cos(a) * 0.385),
			Vector3(0.075, 0.05, 0.045), Vector3(0.0, a, 0.0))
	Kit.cyl(geo, "brass", Vector3(x, 1.965, z), 0.415, 0.045)
	Kit.cyl(geo, "wood_dark", Vector3(x, 2.02, z), 0.455, 0.065)
	Kit.cyl(geo, "wood", Vector3(x, 2.075, z), 0.49, 0.05)
	# Шатровая кровля (конус) с 8 латунными рёбрами по скатам и шишкой.
	Kit.cone(geo, "roof_slate", Vector3(x, 2.27, z), 0.47, 0.39)
	for i in 8:
		var a := TAU * float(i) / 8.0
		var u := Vector3(sin(a), 0.0, cos(a))
		Kit.box(geo, "brass", Vector3(x, 2.27, z) + u * 0.243 + Vector3(0.0, 0.006, 0.0),
			Vector3(0.022, 0.60, 0.022), Vector3(-0.878, a, 0.0))
	Kit.cyl(geo, "brass", Vector3(x, 2.475, z), 0.075, 0.06)
	Kit.ball(geo, "brass", Vector3(x, 2.55, z), Vector3(0.085, 0.10, 0.085))
	Kit.cone(geo, "brass", Vector3(x, 2.70, z), 0.038, 0.15)


static func _vazon(geo: Dictionary, x: float, z: float) -> void:
	# Каменный вазон-кратер на точеном постаменте: ступенчатый плинт, каннелированный
	# ствол с астрагалами, чаша с рельефными листьями-гадронами и валиком-венчиком;
	# пышная композиция в 4 яруса — подушка зелени, боковые кусты, высокие цветы,
	# розетки листьев и 5 плетей, спадающих по стенке чаши с бутонами.
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.05, z), 0.45, 0.10, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "stone_warm", Vector3(x, 0.13, z), 0.385, 0.06, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.18, z), 0.34, 0.05)
	# Ствол: раструб, астрагал, каннелированный фист, астрагал, эхин.
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.245, z), 0.245, 0.075)
	Kit.torus(geo, "stone_warm", Vector3(x, 0.295, z), 0.215, 0.030)
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.40, z), 0.175, 0.19)
	for i in 8:
		var a := TAU * (float(i) + 0.5) / 8.0
		Kit.box(geo, "stone_warm", Vector3(x + sin(a) * 0.172, 0.40, z + cos(a) * 0.172),
			Vector3(0.045, 0.17, 0.028), Vector3(0.0, a, 0.0))
	Kit.torus(geo, "stone_warm", Vector3(x, 0.505, z), 0.205, 0.030)
	Kit.cyl(geo, "stone_warm", Vector3(x, 0.545, z), 0.235, 0.045)
	# Чаша: профиль из четырёх ступеней + рельефные листья-гадроны по низу.
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.61, z), 0.265, 0.09)
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.71, z), 0.335, 0.11)
	for i in 12:
		var a := TAU * (float(i) + 0.25) / 12.0
		Kit.put(geo, "stone_warm" if i % 2 == 0 else "stone",
			Vector3(x + sin(a) * 0.305, 0.715, z + cos(a) * 0.305),
			Vector3(0.115, 0.20, 0.04), Vector3(0.42, a, 0.0), "prism")
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.815, z), 0.395, 0.10)
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.905, z), 0.435, 0.08)
	# Венчик: светлый пояс-эхин, валик-торус и земля.
	Kit.cyl(geo, "stone_warm", Vector3(x, 0.945, z), 0.455, 0.045)
	Kit.torus(geo, "stone_warm", Vector3(x, 0.975, z), 0.435, 0.042)
	Kit.cyl(geo, "soil", Vector3(x, 0.975, z), 0.395, 0.045)
	# Зелень: широкая подушка, 5 боковых кустов разных тонов и невысокий бугор.
	Kit.ball(geo, "foliage", Vector3(x, 1.08, z), Vector3(0.43, 0.23, 0.43))
	for i in 5:
		var a := 0.35 + TAU * float(i) / 5.0
		Kit.ball(geo, "lawn_dark" if i % 2 == 0 else "foliage",
			Vector3(x + sin(a) * 0.29, 1.075, z + cos(a) * 0.29), Vector3(0.24, 0.155, 0.24))
	Kit.ball(geo, "foliage", Vector3(x, 1.22, z), Vector3(0.27, 0.20, 0.27))
	Kit.ball(geo, "lawn_dark", Vector3(x, 1.36, z), Vector3(0.17, 0.14, 0.17))
	# Цветы лежат на поверхности зелёной подушки: макушка, кольцо у вершины,
	# среднее кольцо и нижнее кольцо у края — всего 17 соцветий 4 оттенков.
	_bloom(geo, "flower_red", x, 1.50, z, 0.15, 0.3, 5)
	_bloom(geo, "flower_pink", x + sin(0.8) * 0.105, 1.475, z + cos(0.8) * 0.105, 0.105, 0.8)
	_bloom(geo, "flowers_yellow", x + sin(3.9) * 0.105, 1.47, z + cos(3.9) * 0.105, 0.095, 3.9)
	var ring_a := ["flower_pink", "flowers_yellow", "cloth_cream", "flower_red"]
	for i in 4:
		var a := 0.55 + TAU * float(i) / 4.0
		_bloom(geo, ring_a[i], x + sin(a) * 0.20, 1.365, z + cos(a) * 0.20, 0.115, a,
			5 if i == 1 else 4)
	var ring_b := ["flowers_yellow", "flower_red", "flower_pink", "cloth_cream", "flower_pink"]
	for i in 5:
		var a := 0.12 + TAU * float(i) / 5.0
		_bloom(geo, ring_b[i], x + sin(a) * 0.32, 1.255, z + cos(a) * 0.32, 0.11, a)
	var ring_c := ["flower_pink", "cloth_cream", "flower_red", "flowers_yellow", "flower_pink"]
	for i in 5:
		var a := 0.72 + TAU * float(i) / 5.0
		_bloom(geo, ring_c[i], x + sin(a) * 0.40, 1.195, z + cos(a) * 0.40, 0.095, a)
	# Розетки узких листьев по краю подушек.
	for i in 4:
		var a := 1.05 + TAU * float(i) / 4.0
		_leaves(geo, "lawn_dark" if i % 2 == 0 else "foliage",
			x + sin(a) * 0.37, 1.075, z + cos(a) * 0.37, 0.17, a)
	# Плети по стенке чаши: 5 нитей разной длины, парные листья в два тона, бутон.
	var bowl_r := func(yy: float) -> float:
		return 0.262 + clampf((yy - 0.60) / 0.39, 0.0, 1.0) * 0.20
	var vines: Array = [[-0.95, 0.30], [-0.30, 0.42], [0.55, 0.25], [2.05, 0.37], [3.20, 0.31]]
	var bud_cols := ["flower_pink", "flowers_yellow", "flower_red", "cloth_cream", "flower_pink"]
	for vi in vines.size():
		var a: float = vines[vi][0]
		var drop: float = vines[vi][1]
		for k in 3:
			var f := (float(k) + 0.5) / 3.0
			var yy := 0.955 - f * drop
			var rr0: float = bowl_r.call(yy) + 0.034
			for s: float in [-1.0, 1.0]:
				var la := a + s * 0.24
				Kit.box(geo, "foliage" if (k + (0 if s > 0 else 1)) % 2 == 0 else "lawn_dark",
					Vector3(x + sin(la) * rr0, yy, z + cos(la) * rr0),
					Vector3(0.085 if s > 0 else 0.07, 0.022, 0.135 if k < 2 else 0.10),
					Vector3(-0.44, la + s * 0.35, 0.0))
		_bloom(geo, bud_cols[vi], x + sin(a) * (float(bowl_r.call(0.955 - drop)) + 0.055),
			0.955 - drop - 0.015, z + cos(a) * (float(bowl_r.call(0.955 - drop)) + 0.055), 0.08, a)


static func _urn(geo: Dictionary, x: float, z: float) -> void:
	# Чугунно-каменная уличная урна: квадратный каменный плинт с фаской, чугунные
	# лапы по углам, точеный пьедестал с рёбрами и латунным воротником, чаша
	# с каннелюрами, латунными поясами и волютами-ручками, тёмное жерло с золой.
	Kit.box(geo, "stone_dark", Vector3(x, 0.03, z), Vector3(0.46, 0.06, 0.46))
	Kit.box(geo, "stone_warm", Vector3(x, 0.0825, z), Vector3(0.385, 0.045, 0.385))
	Kit.box(geo, "stone_dark", Vector3(x, 0.1225, z), Vector3(0.30, 0.035, 0.30))
	# Чугунные лапы-волюты по четырём углам плинта.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			Kit.box(geo, "iron", Vector3(x + sx * 0.105, 0.165, z + sz * 0.105),
				Vector3(0.13, 0.055, 0.07), Vector3(0.0, sx * sz * PI * 0.25, 0.0))
			Kit.ball(geo, "brass", Vector3(x + sx * 0.145, 0.168, z + sz * 0.145),
				Vector3(0.032, 0.030, 0.032))
	# Пьедестал: восьмигранная база, каннелированный фист, воротник и эхин.
	Kit.cyl(geo, "iron", Vector3(x, 0.165, z), 0.145, 0.07, Vector3(0.0, PI * 0.125, 0.0), "cyl8")
	Kit.cyl(geo, "iron", Vector3(x, 0.218, z), 0.105, 0.045, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "iron", Vector3(x, 0.305, z), 0.068, 0.15, Vector3.ZERO, "cyl8")
	for i in 4:
		var a := TAU * (float(i) + 0.5) / 4.0
		Kit.box(geo, "cast_iron", Vector3(x + sin(a) * 0.068, 0.305, z + cos(a) * 0.068),
			Vector3(0.026, 0.125, 0.016), Vector3(0.0, a, 0.0))
	Kit.torus(geo, "brass", Vector3(x, 0.392, z), 0.064, 0.022)
	Kit.cyl(geo, "iron", Vector3(x, 0.42, z), 0.10, 0.04, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "iron", Vector3(x, 0.45, z), 0.135, 0.035, Vector3.ZERO, "cyl8")
	# Чаша: три ступени профиля, 12 каннелюр-рёбер, латунный пояс и обод-валик.
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.50, z), 0.155, 0.075)
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.595, z), 0.185, 0.135)
	for i in 12:
		var a := TAU * float(i) / 12.0
		Kit.box(geo, "cast_iron", Vector3(x + sin(a) * 0.182, 0.595, z + cos(a) * 0.182),
			Vector3(0.040, 0.125, 0.026), Vector3(0.0, a, 0.0))
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.69, z), 0.20, 0.075)
	Kit.cyl(geo, "brass", Vector3(x, 0.665, z), 0.207, 0.032)
	for i in 8:
		var a := PI * 0.125 + TAU * float(i) / 8.0
		Kit.box(geo, "brass", Vector3(x + sin(a) * 0.208, 0.665, z + cos(a) * 0.208),
			Vector3(0.034, 0.034, 0.016), Vector3(0.0, a, PI * 0.25))
	Kit.torus(geo, "brass", Vector3(x, 0.75, z), 0.205, 0.027)
	Kit.cyl(geo, "iron", Vector3(x, 0.752, z), 0.178, 0.032)
	# Жерло: тёмная вставка и клочки бумаги/зола на дне.
	for k in 3:
		var a := float(k) * 2.1 + 0.4
		Kit.box(geo, "cloth_cream" if k != 1 else "soil",
			Vector3(x + sin(a) * 0.06, 0.772, z + cos(a) * 0.06),
			Vector3(0.085, 0.016, 0.065), Vector3(0.12 * k, a, 0.18 * k))
	# Волюты-ручки по бокам (кольца в вертикальной плоскости) с латунными розетками.
	for side: float in [-1.0, 1.0]:
		Kit.torus(geo, "cast_iron", Vector3(x + side * 0.196, 0.63, z), 0.074, 0.026,
			Vector3(PI * 0.5, 0.0, 0.0))
		Kit.ball(geo, "brass", Vector3(x + side * 0.186, 0.69, z), Vector3(0.030, 0.030, 0.040))
		Kit.cyl(geo, "brass", Vector3(x + side * 0.190, 0.575, z), 0.022, 0.014,
			Vector3(0.0, 0.0, PI * 0.5), "cyl8")
	# Розетки-медальоны на переде и затылке чаши.
	for side: float in [-1.0, 1.0]:
		Kit.cyl(geo, "brass", Vector3(x, 0.61, z + side * 0.19), 0.036, 0.014,
			Vector3(side * PI * 0.5, 0.0, 0.0), "cyl8")
		Kit.ball(geo, "cast_iron", Vector3(x, 0.61, z + side * 0.198), Vector3(0.022, 0.028, 0.014))


static func _lantern_post(geo: Dictionary, x: float, z: float) -> void:
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.08, z), 0.16, 0.16)
	Kit.cyl(geo, "metal", Vector3(x, 1.0, z), 0.055, 2.0)
	Kit.cyl(geo, "metal", Vector3(x, 1.98, z), 0.17, 0.08)
	Kit.cyl(geo, "lamp", Vector3(x, 2.15, z), 0.13, 0.26)
	Kit.cone(geo, "metal", Vector3(x, 2.36, z), 0.20, 0.12)


static func _garland_pole(geo: Dictionary, x: float, z: float) -> void:
	# Парадный столб гирлянды: ступенчатая каменная база, чугунная балясина с
	# каннелюрами, витой перехват, корона-кольцо на кованых кронштейнах (на неё
	# ложится гирлянда) и фонарик в чугунной клетке с колпаком и латунной шишкой.
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.05, z), 0.20, 0.10, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.14, z), 0.16, 0.08, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "cast_iron", Vector3(x, 0.21, z), 0.125, 0.06, Vector3.ZERO, "cyl8")
	Kit.ball(geo, "cast_iron", Vector3(x, 0.30, z), Vector3(0.115, 0.078, 0.115))
	Kit.cyl(geo, "brass", Vector3(x, 0.39, z), 0.088, 0.036, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "cast_iron", Vector3(x, 0.80, z), 0.062, 0.78, Vector3.ZERO, "cyl8")
	for i in 8:
		var a := TAU * float(i) / 8.0
		Kit.cyl(geo, "cast_iron", Vector3(x + sin(a) * 0.066, 0.79, z + cos(a) * 0.066),
			0.02, 0.66, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "brass", Vector3(x, 1.22, z), 0.086, 0.04, Vector3.ZERO, "cyl8")
	Kit.torus(geo, "cast_iron", Vector3(x, 1.275, z), 0.07, 0.02)
	Kit.cyl(geo, "cast_iron", Vector3(x, 1.50, z), 0.038, 0.42, Vector3.ZERO, "cyl8")
	_helix(geo, "cast_iron", x, z, 1.30, 1.70, 0.05, 0.02, 1.2, 7, 0.0)
	_helix(geo, "cast_iron", x, z, 1.30, 1.70, 0.05, 0.02, 1.2, 7, PI)
	Kit.torus(geo, "cast_iron", Vector3(x, 1.725, z), 0.066, 0.02)
	Kit.cyl(geo, "brass", Vector3(x, 1.775, z), 0.07, 0.038, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "cast_iron", Vector3(x, 2.065, z), 0.044, 0.55)
	# Корона: кольцо на четырёх кованых кронштейнах-вутах с шариками.
	Kit.torus(geo, "cast_iron", Vector3(x, 2.62, z), 0.15, 0.016)
	for i in 4:
		var a := PI * 0.25 + TAU * float(i) / 4.0
		var dir := Vector3(sin(a), 0.0, cos(a))
		_rod(geo, "cast_iron", Vector3(x, 2.26, z) + dir * 0.03,
			Vector3(x, 2.615, z) + dir * 0.15, 0.015)
		Kit.cyl(geo, "cast_iron", Vector3(x, 2.65, z) + dir * 0.15, 0.027, 0.032,
			Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "brass", Vector3(x, 2.335, z), 0.058, 0.03, Vector3.ZERO, "cyl8")
	# Штырь до фонаря; латунные обоймы — точки крепления гирлянд (y 2.55 и 2.72).
	Kit.cyl(geo, "cast_iron", Vector3(x, 2.52, z), 0.04, 0.36, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "brass", Vector3(x, 2.52, z), 0.062, 0.035, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "brass", Vector3(x, 2.70, z), 0.068, 0.03, Vector3.ZERO, "cyl8")
	# Фонарик: тёплый плафон в чугунной клетке, латунный карниз, колпак и шишка.
	Kit.cyl(geo, "brass", Vector3(x, 2.735, z), 0.09, 0.036, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "lamp", Vector3(x, 2.822, z), 0.066, 0.138, Vector3.ZERO, "cyl8")
	for i in 4:
		var a := PI * 0.25 + TAU * float(i) / 4.0
		Kit.box(geo, "cast_iron", Vector3(x + sin(a) * 0.07, 2.822, z + cos(a) * 0.07),
			Vector3(0.018, 0.146, 0.018), Vector3(0.0, a, 0.0))
	Kit.cyl(geo, "brass", Vector3(x, 2.898, z), 0.082, 0.026, Vector3.ZERO, "cyl8")
	Kit.cone(geo, "cast_iron", Vector3(x, 2.945, z), 0.108, 0.072)
	Kit.ball(geo, "brass", Vector3(x, 2.995, z), Vector3(0.03, 0.032, 0.03))


static func _carousel(geo: Dictionary, x: float, z: float) -> void:
	# Парковая карусель: каменный подиум со ступенью, деревянный настил с радиальными
	# швами, красный борт с латунными гвоздиками, колонна в витых жгутах, полосатый
	# шатёр с венцом, фестонами, кистями, фонариками и шпилем-флюгером, 4 резные лошадки.
	# --- Подиум, борт, настил ---
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.065, z), 2.20, 0.13)
	Kit.cyl(geo, "stone", Vector3(x, 0.17, z), 2.09, 0.08)
	Kit.cyl(geo, "cloth_red", Vector3(x, 0.26, z), 2.03, 0.10)
	Kit.cyl(geo, "bench_wood", Vector3(x, 0.3175, z), 1.98, 0.035)
	Kit.box(geo, "stone", Vector3(x, 0.042, z + 2.30), Vector3(1.24, 0.084, 0.42))       # ступень к дорожке
	Kit.box(geo, "stone_dark", Vector3(x, 0.02, z + 2.505), Vector3(1.24, 0.04, 0.03))
	for i in 18:
		var a := TAU * float(i) / 18.0
		Kit.box(geo, "wood_dark", Vector3(x + sin(a) * 1.10, 0.336, z + cos(a) * 1.10),
			Vector3(1.68, 0.006, 0.026), Vector3(0.0, a - PI * 0.5, 0.0))
	for i in 20:
		var a := TAU * (float(i) + 0.5) / 20.0
		Kit.box(geo, "brass", Vector3(x + sin(a) * 2.035, 0.26, z + cos(a) * 2.035),
			Vector3(0.055, 0.055, 0.026), Vector3(0.0, a, 0.0))
	# --- Колонна: плинт, капитель, красные филёнки и два витых латунных жгута ---
	Kit.cyl(geo, "wood_light", Vector3(x, 1.3775, z), 0.17, 2.085)
	Kit.cyl(geo, "wood_dark", Vector3(x, 0.40, z), 0.30, 0.13)
	Kit.cyl(geo, "brass", Vector3(x, 0.485, z), 0.245, 0.055, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "brass", Vector3(x, 2.33, z), 0.225, 0.07, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "wood_dark", Vector3(x, 2.40, z), 0.33, 0.09)
	for i in 4:
		var a := TAU * float(i) / 4.0
		Kit.box(geo, "cloth_red", Vector3(x + sin(a) * 0.172, 1.40, z + cos(a) * 0.172),
			Vector3(0.13, 1.30, 0.03), Vector3(0.0, a, 0.0))
		Kit.box(geo, "brass", Vector3(x + sin(a) * 0.181, 1.40, z + cos(a) * 0.181),
			Vector3(0.17, 0.05, 0.022), Vector3(0.0, a, 0.0))
	var segs := 14
	for strand in 2:
		for i in segs:
			var a0 := PI * float(strand) + 2.4 * TAU * float(i) / float(segs)
			var a1 := PI * float(strand) + 2.4 * TAU * float(i + 1) / float(segs)
			_rod(geo, "brass",
				Vector3(x + sin(a0) * 0.215, 0.56 + 1.66 * float(i) / float(segs), z + cos(a0) * 0.215),
				Vector3(x + sin(a1) * 0.215, 0.56 + 1.66 * float(i + 1) / float(segs), z + cos(a1) * 0.215),
				0.05, "box")
	# --- Шатёр: кремовый конус в красных полосах, красный венец, латунные обручи ---
	var eave_y := 2.42
	var roof_r := 2.46
	var roof_h := 0.86
	var slope_len := sqrt(roof_r * roof_r + roof_h * roof_h)
	var slope := atan(roof_h / roof_r)
	Kit.cone(geo, "cloth_cream", Vector3(x, eave_y + roof_h * 0.5, z), roof_r, roof_h)
	Kit.cone(geo, "cloth_red", Vector3(x, 3.055, z), 1.38, 0.50)
	for i in 8:
		var a := TAU * float(i) / 8.0
		Kit.box(geo, "cloth_red",
			Vector3(x + sin(a) * (roof_r * 0.755 + 0.004), eave_y + roof_h * 0.245 + 0.011,
				z + cos(a) * (roof_r * 0.755 + 0.004)),
			Vector3(slope_len * 0.43, 0.022, 0.52), Vector3(0.0, a - PI * 0.5, -slope))
	Kit.torus(geo, "brass", Vector3(x, 2.80, z), 1.39, 0.032)
	Kit.torus(geo, "brass", Vector3(x, 2.425, z), 2.44, 0.038)
	# Фестоны-треугольники по краю и латунные кисти с подвеской на каждом.
	for i in 20:
		var a := TAU * (float(i) + 0.5) / 20.0
		var px := x + sin(a) * 2.40
		var pz := z + cos(a) * 2.40
		Kit.put(geo, "cloth_blue" if i % 2 == 0 else "cloth_red",
			Vector3(px, 2.30, pz), Vector3(0.70, 0.28, 0.035), Vector3(0.0, a, PI), "prism")
		Kit.box(geo, "brass", Vector3(px, 2.125, pz), Vector3(0.05, 0.11, 0.05), Vector3(0.0, a, 0.0))
		Kit.box(geo, "brass", Vector3(px, 2.05, pz), Vector3(0.032, 0.055, 0.032), Vector3(0.0, a, 0.0))
	# Фонарики под шатром: стержень, латунный колпак, светящийся цилиндр, донышко.
	for i in 8:
		var a := TAU * (float(i) + 0.5) / 8.0
		var px := x + sin(a) * 2.05
		var pz := z + cos(a) * 2.05
		Kit.box(geo, "brass", Vector3(px, 2.31, pz), Vector3(0.022, 0.22, 0.022), Vector3(0.0, a, 0.0))
		Kit.cone(geo, "brass", Vector3(px, 2.185, pz), 0.085, 0.075)
		Kit.cyl(geo, "lamp", Vector3(px, 2.10, pz), 0.055, 0.12, Vector3.ZERO, "cyl8")
		Kit.box(geo, "brass", Vector3(px, 2.03, pz), Vector3(0.05, 0.025, 0.05), Vector3(0.0, a, 0.0))
	# --- Шпиль: втулка, шар, остриё, шарик-навершие и красный флажок ---
	Kit.cyl(geo, "brass", Vector3(x, 3.33, z), 0.12, 0.12, Vector3.ZERO, "cyl8")
	Kit.ball(geo, "brass", Vector3(x, 3.49, z), Vector3(0.16, 0.16, 0.16))
	Kit.cone(geo, "brass", Vector3(x, 3.75, z), 0.055, 0.36)
	Kit.ball(geo, "brass", Vector3(x, 3.95, z), Vector3(0.05, 0.05, 0.05))
	Kit.put(geo, "cloth_red", Vector3(x + 0.16, 3.86, z), Vector3(0.12, 0.26, 0.03),
		Vector3(0.0, 0.0, -PI * 0.5), "prism")
	# --- Лошадки: 4 фигурки по диагоналям круга, мордой по касательной (галопом) ---
	for i in 4:
		var ha := PI * 0.25 + PI * 0.5 * float(i)
		var hx := x + sin(ha) * 1.45
		var hz := z + cos(ha) * 1.45
		var hc := cos(ha)
		var hs := sin(ha)
		var hp := func(lx: float, ly: float, lz: float) -> Vector3:
			return Vector3(hx + lx * hc + lz * hs, ly, hz - lx * hs + lz * hc)
		var hrot := func(rz: float) -> Vector3:
			return Vector3(0.0, ha, rz)
		# Стойка-ось с пяткой на настиле и втулкой под седлом.
		Kit.cyl(geo, "brass", Vector3(hx, 1.3775, hz), 0.032, 2.085, Vector3.ZERO, "cyl8")
		Kit.cyl(geo, "brass", Vector3(hx, 0.355, hz), 0.11, 0.04, Vector3.ZERO, "cyl8")
		Kit.cyl(geo, "brass", Vector3(hx, 1.20, hz), 0.07, 0.10, Vector3.ZERO, "cyl8")
		# Туловище и круп, шея, голова, храп, уши-призмы, глаза.
		Kit.ball(geo, "white_trim", hp.call(0.0, 0.86, 0.0), Vector3(0.36, 0.19, 0.16))
		Kit.ball(geo, "white_trim", hp.call(-0.245, 0.87, 0.0), Vector3(0.17, 0.175, 0.15))
		Kit.box(geo, "white_trim", hp.call(0.30, 1.07, 0.0), Vector3(0.15, 0.40, 0.135), hrot.call(-0.62))
		Kit.box(geo, "white_trim", hp.call(0.50, 1.23, 0.0), Vector3(0.27, 0.14, 0.12), hrot.call(-0.24))
		Kit.box(geo, "white_trim", hp.call(0.635, 1.195, 0.0), Vector3(0.09, 0.10, 0.105), hrot.call(-0.24))
		for ez: float in [-0.042, 0.042]:
			Kit.put(geo, "white_trim", hp.call(0.405, 1.315, ez), Vector3(0.055, 0.11, 0.035),
				Vector3(0.0, ha, -0.2), "prism")
		for ez: float in [-0.062, 0.062]:
			Kit.box(geo, "iron", hp.call(0.51, 1.255, ez), Vector3(0.035, 0.03, 0.02), hrot.call(-0.24))
		# Грива: три латунные пряди по гребню шеи, чёлка и красный недоуздок.
		for mn: Array in [[0.175, 1.024], [0.251, 1.130], [0.326, 1.236]]:
			Kit.box(geo, "brass", hp.call(float(mn[0]), float(mn[1]), 0.0), Vector3(0.055, 0.155, 0.08),
				hrot.call(-0.52))
		Kit.box(geo, "brass", hp.call(0.565, 1.298, 0.0), Vector3(0.065, 0.03, 0.10), hrot.call(-0.5))
		Kit.box(geo, "cloth_red", hp.call(0.632, 1.196, 0.0), Vector3(0.03, 0.115, 0.115), hrot.call(-0.24))
		# Хвост: две латунные пряди, отведённые назад-вниз.
		Kit.box(geo, "brass", hp.call(-0.442, 0.915, 0.0), Vector3(0.09, 0.265, 0.075), hrot.call(2.37))
		Kit.box(geo, "brass", hp.call(-0.560, 0.735, 0.0), Vector3(0.07, 0.185, 0.06), hrot.call(2.75))
		# Ноги: по два звена и латунное копыто; передние вынесены вперёд, задние назад.
		for sgn: float in [-1.0, 1.0]:
			for lg: Array in [
					[0.307, 0.682, -2.56, 0.26, 0.095, 0.085],
					[0.408, 0.478, -2.84, 0.20, 0.07, 0.065],
					[-0.333, 0.686, 2.50, 0.26, 0.095, 0.085],
					[-0.433, 0.485, 2.92, 0.20, 0.07, 0.065]]:
				Kit.box(geo, "white_trim", hp.call(float(lg[0]), float(lg[1]), sgn * 0.095),
					Vector3(float(lg[4]), float(lg[3]), float(lg[5])), hrot.call(float(lg[2])))
			Kit.box(geo, "brass", hp.call(0.452, 0.362, sgn * 0.095),
				Vector3(0.085, 0.055, 0.095), hrot.call(-0.25))
			Kit.box(geo, "brass", hp.call(-0.462, 0.364, sgn * 0.095),
				Vector3(0.085, 0.055, 0.095), hrot.call(0.25))
		# Попона: красные полотнища на боках, синие ромбы и кайма, латунная бахрома.
		for sgn: float in [-1.0, 1.0]:
			Kit.box(geo, "cloth_red", hp.call(0.0, 0.825, sgn * 0.155),
				Vector3(0.46, 0.34, 0.026), hrot.call(0.0))
			Kit.box(geo, "cloth_blue", hp.call(0.0, 0.845, sgn * 0.170),
				Vector3(0.125, 0.125, 0.012), Vector3(0.0, ha, PI * 0.25))
			Kit.box(geo, "cloth_blue", hp.call(0.0, 0.675, sgn * 0.156),
				Vector3(0.47, 0.045, 0.032), hrot.call(0.0))
			Kit.box(geo, "brass", hp.call(0.0, 0.638, sgn * 0.157),
				Vector3(0.48, 0.05, 0.036), hrot.call(0.0))
		# Вальтрап на спине, седло с ленчиками и латунной оковкой, стремена на путлищах.
		Kit.box(geo, "cloth_blue", hp.call(0.0, 1.055, 0.0), Vector3(0.44, 0.032, 0.36), hrot.call(0.0))
		Kit.box(geo, "cloth_red", hp.call(0.02, 1.10, 0.0), Vector3(0.26, 0.05, 0.24), hrot.call(0.0))
		Kit.box(geo, "cloth_red", hp.call(-0.115, 1.155, 0.0), Vector3(0.06, 0.11, 0.22), hrot.call(0.28))
		Kit.box(geo, "cloth_red", hp.call(0.14, 1.155, 0.0), Vector3(0.06, 0.12, 0.17), hrot.call(-0.28))
		Kit.box(geo, "brass", hp.call(-0.142, 1.207, 0.0), Vector3(0.045, 0.03, 0.23), hrot.call(0.28))
		Kit.box(geo, "brass", hp.call(0.166, 1.212, 0.0), Vector3(0.05, 0.03, 0.18), hrot.call(-0.28))
		for sgn: float in [-1.0, 1.0]:
			Kit.box(geo, "wood_dark", hp.call(0.02, 0.965, sgn * 0.186),
				Vector3(0.03, 0.24, 0.022), hrot.call(0.0))
			Kit.box(geo, "brass", hp.call(0.02, 0.835, sgn * 0.190),
				Vector3(0.07, 0.08, 0.036), hrot.call(0.0))
		# Нагрудник-ожерелье и латунный бубенчик на груди.
		Kit.box(geo, "cloth_blue", hp.call(0.219, 0.955, 0.0), Vector3(0.29, 0.07, 0.285), hrot.call(-0.62))
		Kit.box(geo, "brass", hp.call(0.345, 0.87, 0.0), Vector3(0.06, 0.075, 0.06), hrot.call(-0.62))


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
	# Уютная песочница: каменный поддон, борта из двух ярусов досок с накладками
	# (bench_wood/crate — мелкое зерно, без зигзага), угловые столбики с латунными
	# наконечниками и скамейки-уголки на всех четырёх углах, флажок на столбике;
	# тёплый песок с холмиками и следами, кулич, ведёрко, лопатка, грабли, формочки,
	# машинка и мячик.
	Kit.box(geo, "stone_dark", Vector3(x, 0.03, z), Vector3(2.12, 0.06, 2.12))
	for s: float in [-1.0, 1.0]:
		Kit.box(geo, "bench_wood", Vector3(x, 0.18, z + s * 0.965), Vector3(1.80, 0.24, 0.07))
		Kit.box(geo, "crate", Vector3(x, 0.395, z + s * 0.965), Vector3(1.80, 0.17, 0.07))
		Kit.box(geo, "bench_wood", Vector3(x + s * 0.965, 0.18, z), Vector3(0.07, 0.24, 1.80))
		Kit.box(geo, "crate", Vector3(x + s * 0.965, 0.395, z), Vector3(0.07, 0.17, 1.80))
		for t: float in [-1.0, 1.0]:
			# Накладки-планки снаружи, сквозь оба яруса.
			Kit.box(geo, "wood_dark", Vector3(x + t * 0.33, 0.27, z + s * 1.018),
				Vector3(0.065, 0.40, 0.036))
			Kit.box(geo, "wood_dark", Vector3(x + s * 1.018, 0.27, z + t * 0.33),
				Vector3(0.036, 0.40, 0.065))
	# Угловые столбики (один — с флажком) и скамейки-уголки поверх бортов.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var px := x + sx * 0.94
			var pz := z + sz * 0.94
			Kit.box(geo, "wood_dark", Vector3(px, 0.29, pz), Vector3(0.13, 0.58, 0.13))
			if sx < 0.0 and sz < 0.0:
				# Флажок-вымпел на заднем углу.
				Kit.cyl(geo, "bench_wood", Vector3(px, 0.80, pz), 0.017, 0.46, Vector3.ZERO, "cyl8")
				Kit.ball(geo, "brass", Vector3(px, 1.042, pz), Vector3(0.026, 0.028, 0.026))
				Kit.put(geo, "cloth_red", Vector3(px + 0.115, 0.945, pz), Vector3(0.15, 0.22, 0.018),
					Vector3(0.0, 0.0, -PI * 0.5), "prism")
				Kit.box(geo, "cloth_cream", Vector3(px + 0.022, 0.945, pz), Vector3(0.02, 0.12, 0.022))
			else:
				Kit.cyl(geo, "brass", Vector3(px, 0.595, pz), 0.062, 0.03, Vector3.ZERO, "cyl8")
				Kit.ball(geo, "brass", Vector3(px, 0.635, pz), Vector3(0.046, 0.048, 0.046))
			Kit.box(geo, "bench_wood", Vector3(x + sx * 0.79, 0.502, z + sz * 0.97),
				Vector3(0.40, 0.05, 0.20))
			Kit.box(geo, "bench_wood", Vector3(x + sx * 0.97, 0.502, z + sz * 0.72),
				Vector3(0.20, 0.05, 0.30))
	# Песок: тёплый объём до верха бортов, поверх — четыре холмика.
	Kit.box(geo, "sand", Vector3(x, 0.23, z), Vector3(1.88, 0.32, 1.88))
	for m: Array in [[0.12, -0.02, 0.50, 0.115, 0.44], [-0.45, 0.40, 0.30, 0.085, 0.26],
			[0.50, 0.50, 0.24, 0.07, 0.26], [-0.45, -0.42, 0.28, 0.075, 0.24]]:
		Kit.ball(geo, "sand", Vector3(x + float(m[0]), 0.375, z + float(m[1])),
			Vector3(float(m[2]), float(m[3]), float(m[4])))
	# Следы — цепочка вмятин-овалов на плоском песке у левого борта.
	for f: Array in [[-0.79, 0.27], [-0.68, 0.17], [-0.77, 0.05], [-0.65, -0.05]]:
		Kit.ball(geo, "soil", Vector3(x + float(f[0]), 0.39, z + float(f[1])),
			Vector3(0.052, 0.011, 0.078))
	# Ведёрко на переднем правом холмике: корпус, латунные обручи, дужка с черенком.
	var bx := x + 0.50
	var bz := z + 0.50
	Kit.cyl(geo, "cloth_red", Vector3(bx, 0.545, bz), 0.115, 0.22, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "brass", Vector3(bx, 0.46, bz), 0.123, 0.024, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "brass", Vector3(bx, 0.65, bz), 0.13, 0.034, Vector3.ZERO, "cyl8")
	for i in 5:
		var a0 := PI * float(i) / 5.0
		var a1 := PI * float(i + 1) / 5.0
		_rod(geo, "iron", Vector3(bx + cos(a0) * 0.128, 0.66 + sin(a0) * 0.14, bz),
			Vector3(bx + cos(a1) * 0.128, 0.66 + sin(a1) * 0.14, bz), 0.012)
	Kit.cyl(geo, "bench_wood", Vector3(bx, 0.80, bz), 0.022, 0.11,
		Vector3(0.0, 0.0, PI * 0.5), "cyl8")
	# Лопаточка лежит на песке впереди: латунный совок с бортиками, черенок, рукоятка.
	var sh_y := 0.405
	var syaw := 0.45
	var sdir := Vector3(cos(syaw), 0.0, -sin(syaw))
	var sperp := Vector3(sin(syaw), 0.0, cos(syaw))
	var sp := Vector3(x - 0.02, sh_y, z + 0.48)
	Kit.box(geo, "brass", sp, Vector3(0.19, 0.028, 0.16), Vector3(0.0, syaw, 0.0))
	for s: float in [-1.0, 1.0]:
		Kit.box(geo, "brass", sp + sperp * s * 0.072 + Vector3(0.0, 0.012, 0.0),
			Vector3(0.17, 0.034, 0.022), Vector3(0.0, syaw, 0.0))
	var she := sp - sdir * 0.44 + Vector3(0.0, 0.05, 0.0)
	_rod(geo, "bench_wood", sp - sdir * 0.085, she, 0.02)
	_rod(geo, "bench_wood", she + sperp * 0.06, she - sperp * 0.06, 0.018)
	# Грабли-малышка лежат на левом холмике: колодка с зубьями и черенок.
	var rh := Vector3(x - 0.44, 0.455, z + 0.48)
	var rd := Vector3(-0.547, 0.0, -0.837)
	var rp := Vector3(0.837, 0.0, -0.547)
	Kit.box(geo, "wood_dark", rh, Vector3(0.22, 0.034, 0.042), Vector3(0.0, 0.58, 0.0))
	for i in 4:
		Kit.box(geo, "iron", rh - rd * 0.055 + rp * (-0.078 + float(i) * 0.052),
			Vector3(0.022, 0.03, 0.085), Vector3(0.0, 0.58, 0.0))
	_rod(geo, "bench_wood", rh + rd * 0.02 + Vector3(0.0, 0.01, 0.0),
		rh + rd * 0.44 + Vector3(0.0, -0.06, 0.0), 0.018)
	# Игрушечная машинка в правом дальнем углу: кузов, кабина, колёса.
	var ccx := x + 0.52
	var ccz := z - 0.50
	var cyaw := 0.55
	var cc := Vector3(cos(cyaw), 0.0, -sin(cyaw))
	var cp := Vector3(sin(cyaw), 0.0, cos(cyaw))
	Kit.box(geo, "cloth_green", Vector3(ccx, 0.447, ccz), Vector3(0.21, 0.075, 0.11),
		Vector3(0.0, cyaw, 0.0))
	Kit.box(geo, "cloth_cream", Vector3(ccx - cc.x * 0.015, 0.512, ccz - cc.z * 0.015),
		Vector3(0.105, 0.065, 0.10), Vector3(0.0, cyaw, 0.0))
	for wl: Array in [[0.065, 0.058], [0.065, -0.058], [-0.065, 0.058], [-0.065, -0.058]]:
		var wp := Vector3(ccx, 0.42, ccz) + cc * float(wl[0]) + cp * float(wl[1])
		Kit.cyl(geo, "iron", wp, 0.036, 0.028, Vector3(PI * 0.5, cyaw, 0.0), "cyl8")
	# Полосатый мячик у правого борта.
	var blx := x + 0.70
	var blz := z - 0.30
	Kit.ball(geo, "cloth_red", Vector3(blx, 0.448, blz), Vector3(0.062, 0.062, 0.062))
	Kit.box(geo, "cloth_cream", Vector3(blx, 0.448, blz), Vector3(0.128, 0.026, 0.128),
		Vector3(0.0, 0.4, 0.0))
	Kit.box(geo, "cloth_cream", Vector3(blx, 0.448, blz), Vector3(0.128, 0.026, 0.128),
		Vector3(0.0, 0.4 + PI * 0.5, 0.0))
	# Формочки: стаканчик, звёздочка-призма и квадратная.
	Kit.cyl(geo, "cloth_blue", Vector3(x + 0.78, 0.428, z + 0.02), 0.05, 0.075, Vector3.ZERO, "cyl8")
	Kit.put(geo, "cloth_green", Vector3(x + 0.76, 0.422, z + 0.16), Vector3(0.11, 0.065, 0.10),
		Vector3(0.0, 0.5, 0.0), "prism")
	Kit.box(geo, "flowers_yellow", Vector3(x + 0.65, 0.418, z + 0.10), Vector3(0.085, 0.056, 0.085),
		Vector3(0.0, 0.3, 0.0))
	# Кулич из песка на заднем холмике: два яруса и красный флажок на палочке.
	var kx := x - 0.45
	var kz := z - 0.42
	Kit.cyl(geo, "sand", Vector3(kx, 0.465, kz), 0.15, 0.12, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "sand", Vector3(kx, 0.555, kz), 0.10, 0.075, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "bench_wood", Vector3(kx, 0.66, kz), 0.011, 0.17, Vector3.ZERO, "cyl8")
	Kit.ball(geo, "brass", Vector3(kx, 0.75, kz), Vector3(0.017, 0.017, 0.017))
	Kit.put(geo, "cloth_red", Vector3(kx + 0.06, 0.705, kz), Vector3(0.075, 0.12, 0.02),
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
	# Парадный флагшток: ступенчатая каменная база с филёнчатым барабаном и
	# латунным стаканом, каннелированный низ ствола, витая середина, стройный верх
	# с латунными кольцами, навершие-шишка; полотнище из 6 складок с двусторонним
	# крестом; вокруг — клумба-партер с бордюром, ярусами зелени и цветов.
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.07, z), 0.54, 0.14)
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.19, z), 0.46, 0.10)
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.275, z), 0.39, 0.07)
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.47, z), 0.28, 0.32, Vector3.ZERO, "cyl8")
	for i in 4:
		var a := TAU * (float(i) + 0.5) / 4.0
		Kit.box(geo, "stone_warm", Vector3(x + sin(a) * 0.275, 0.46, z + cos(a) * 0.275),
			Vector3(0.10, 0.20, 0.03), Vector3(0.0, a, 0.0))
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.66, z), 0.315, 0.05, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "brass", Vector3(x, 0.715, z), 0.21, 0.06, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "cast_iron", Vector3(x, 0.83, z), 0.16, 0.17, Vector3.ZERO, "cyl8")
	Kit.torus(geo, "brass", Vector3(x, 0.915, z), 0.135, 0.026)
	# Каннелированный низ ствола с латунными кольцами.
	Kit.cyl(geo, "cast_iron", Vector3(x, 1.53, z), 0.075, 1.28, Vector3.ZERO, "cyl8")
	for i in 8:
		var a := TAU * float(i) / 8.0
		Kit.cyl(geo, "cast_iron", Vector3(x + sin(a) * 0.082, 1.53, z + cos(a) * 0.082),
			0.022, 1.16, Vector3.ZERO, "cyl8")
	Kit.torus(geo, "brass", Vector3(x, 1.05, z), 0.10, 0.026)
	Kit.torus(geo, "brass", Vector3(x, 2.10, z), 0.10, 0.028)
	# Витой перехват.
	Kit.cyl(geo, "cast_iron", Vector3(x, 2.735, z), 0.055, 1.13, Vector3.ZERO, "cyl8")
	_helix(geo, "cast_iron", x, z, 2.19, 3.29, 0.064, 0.024, 1.5, 12, 0.0)
	_helix(geo, "cast_iron", x, z, 2.19, 3.29, 0.064, 0.024, 1.5, 12, PI)
	Kit.torus(geo, "brass", Vector3(x, 3.335, z), 0.085, 0.026)
	# Стройный верх с латунными кольцами.
	Kit.cyl(geo, "cast_iron", Vector3(x, 3.955, z), 0.052, 1.21)
	Kit.cyl(geo, "cast_iron", Vector3(x, 5.015, z), 0.046, 0.94)
	Kit.cyl(geo, "cast_iron", Vector3(x, 5.895, z), 0.04, 0.82)
	Kit.cyl(geo, "brass", Vector3(x, 4.555, z), 0.06, 0.05)
	Kit.cyl(geo, "brass", Vector3(x, 5.49, z), 0.054, 0.045)
	# Навершие: латунная чашечка, шар и шишка-остриё.
	Kit.cyl(geo, "brass", Vector3(x, 6.325, z), 0.078, 0.055)
	Kit.ball(geo, "brass", Vector3(x, 6.46, z), Vector3(0.108, 0.118, 0.108))
	Kit.cone(geo, "brass", Vector3(x, 6.645, z), 0.06, 0.17)
	# Флаг: 6 полотнищ-складок по синусоиде в плане; крест продублирован на обеих
	# сторонах каждого полотнища, вертикальная часть креста — внутри одной складки.
	var fl := 1.28
	var fh := 0.74
	var fy := 5.99
	var fx := x + 0.062
	var nfs := 6
	var du := fl / float(nfs)
	var zf := func(u: float) -> float:
		return 0.095 * sin(TAU * 1.25 * u / fl)
	for k in nfs:
		var u0 := du * float(k)
		var z0: float = zf.call(u0)
		var z1: float = zf.call(u0 + du)
		var slen := sqrt(du * du + (z1 - z0) * (z1 - z0)) + 0.012
		var th := atan2(-(z1 - z0), du)
		var cpos := Vector3(fx + u0 + du * 0.5, fy, z + (z0 + z1) * 0.5)
		var tan := Vector3(cos(th), 0.0, -sin(th))
		Kit.box(geo, "cloth_blue", cpos, Vector3(slen, fh, 0.032), Vector3(0.0, th, 0.0))
		for side: float in [-1.0, 1.0]:
			var nrm := Vector3(sin(th), 0.0, cos(th)) * side
			Kit.box(geo, "cloth_cream", cpos + nrm * 0.026, Vector3(slen, 0.15, 0.022),
				Vector3(0.0, th, 0.0))
			Kit.box(geo, "cloth_red", cpos + nrm * 0.034, Vector3(slen, 0.06, 0.02),
				Vector3(0.0, th, 0.0))
			if k == 1:
				var pc := cpos + tan * (0.33 - (u0 + du * 0.5))
				Kit.box(geo, "cloth_cream", pc + nrm * 0.026, Vector3(0.16, fh - 0.03, 0.022),
					Vector3(0.0, th, 0.0))
				Kit.box(geo, "cloth_red", pc + nrm * 0.034, Vector3(0.05, fh - 0.03, 0.02),
					Vector3(0.0, th, 0.0))
	# Крепление полотнища к столбу: два латунных кольца-обоймы.
	for hy: float in [5.66, 6.31]:
		Kit.torus(geo, "brass", Vector3(x, hy, z), 0.046, 0.014)
	# Клумба-партер: каменный бордюр, земля, два яруса зелени, три кольца цветов
	# и розетки листьев у бордюра.
	Kit.cyl(geo, "stone_dark", Vector3(x, 0.09, z), 1.24, 0.18)
	Kit.cyl(geo, "soil", Vector3(x, 0.21, z), 1.13, 0.10)
	for i in 14:
		var a := TAU * float(i) / 14.0
		Kit.box(geo, "stone" if i % 2 == 0 else "stone_dark",
			Vector3(x + sin(a) * 1.19, 0.225, z + cos(a) * 1.19),
			Vector3(0.26, 0.09, 0.17), Vector3(0.0, a, 0.0))
	for i in 8:
		var a := 0.2 + TAU * float(i) / 8.0
		Kit.ball(geo, "foliage" if i % 2 == 0 else "lawn_dark",
			Vector3(x + sin(a) * 0.86, 0.34, z + cos(a) * 0.86), Vector3(0.27, 0.15, 0.27))
		var b := 0.55 + TAU * float(i) / 8.0
		Kit.ball(geo, "lawn_dark" if i % 2 == 0 else "foliage",
			Vector3(x + sin(b) * 0.63, 0.33, z + cos(b) * 0.63), Vector3(0.18, 0.12, 0.18))
	var cols: Array = ["flower_red", "flowers_yellow", "flower_pink"]
	for i in 10:
		var a := 0.15 + TAU * float(i) / 10.0
		_bloom(geo, String(cols[i % 3]), x + sin(a) * 1.0, 0.31, z + cos(a) * 1.0, 0.12, a)
		if i % 2 == 0:
			_leaves(geo, "foliage" if i % 4 == 0 else "lawn_dark",
				x + sin(a + 0.3) * 1.07, 0.28, z + cos(a + 0.3) * 1.07, 0.21, a, 4)
	for i in 8:
		var a := 0.2 + TAU * float(i) / 8.0
		_bloom(geo, String(cols[(i + 1) % 3]), x + sin(a) * 0.86, 0.482, z + cos(a) * 0.86,
			0.145, a * 1.7, 5)
	for i in 6:
		var a := 0.55 + TAU * float(i) / 6.0
		_bloom(geo, String(cols[(i + 2) % 3]), x + sin(a) * 0.63, 0.452, z + cos(a) * 0.63,
			0.125, a * 2.1)


## Деталь белья на верёвке: origin — точка на верёвке над центром вещи, yaw — поворот
## вокруг верёвки, lx/ly — смещение в плоскости вещи (ly вниз), tilt — наклон в плоскости.
static func _hang(geo: Dictionary, mat: String, origin: Vector3, yaw: float, lx: float, ly: float,
		size: Vector3, tilt: float = 0.0, prim: String = "box") -> void:
	Kit.put(geo, mat, Vector3(origin.x + lx * cos(yaw), origin.y + ly, origin.z - lx * sin(yaw)),
		size, Vector3(0.0, yaw, tilt), prim)


static func _clothesline(geo: Dictionary, x0: float, x1: float, zr: float) -> void:
	# Столбы: каменный двухступенчатый постамент, точеный столб с перехватами,
	# шатровая шапка с латунной шишкой, перекладина с шариками и раскосами,
	# железные крючья. Верёвка провисает дугой (6 точек); 6 вещей на прищепках:
	# рубаха с воротником/рукавами/планкой, полотенце с бахромой и ромбом,
	# волнистая простыня из 5 панелей с синей каймой, косынка с кистями и
	# узором, 2 носка с пяткой и носком; под верёвкой — плетёная корзина с бельём.
	var rope_y := func(t: float) -> float:
		return 2.095 - 0.94 * t * (1.0 - t)
	for px: float in [x0, x1]:
		Kit.box(geo, "stone_dark", Vector3(px, 0.03, zr), Vector3(0.32, 0.06, 0.32))
		Kit.cyl(geo, "stone", Vector3(px, 0.11, zr), 0.115, 0.10, Vector3.ZERO, "cyl8")
		Kit.cyl(geo, "stone_warm", Vector3(px, 0.18, zr), 0.095, 0.04, Vector3.ZERO, "cyl8")
		Kit.cyl(geo, "bench_wood", Vector3(px, 0.55, zr), 0.062, 0.74, Vector3.ZERO, "cyl8")
		Kit.cyl(geo, "wood_light", Vector3(px, 0.945, zr), 0.082, 0.05, Vector3.ZERO, "cyl8")
		Kit.cyl(geo, "bench_wood", Vector3(px, 1.52, zr), 0.048, 1.10, Vector3.ZERO, "cyl8")
		Kit.cyl(geo, "wood_light", Vector3(px, 1.10, zr), 0.07, 0.035, Vector3.ZERO, "cyl8")
		Kit.cyl(geo, "wood_light", Vector3(px, 2.10, zr), 0.075, 0.035, Vector3.ZERO, "cyl8")
		Kit.cone(geo, "wood_dark", Vector3(px, 2.18, zr), 0.075, 0.12)
		Kit.ball(geo, "brass", Vector3(px, 2.26, zr), Vector3(0.028, 0.032, 0.028))
		Kit.box(geo, "wood_dark", Vector3(px, 2.14, zr), Vector3(0.07, 0.07, 0.86))
		for pz: float in [-0.43, 0.43]:
			Kit.ball(geo, "wood_light", Vector3(px, 2.14, zr + pz), Vector3(0.05, 0.05, 0.038))
		for s: float in [-1.0, 1.0]:
			Kit.box(geo, "wood_dark", Vector3(px, 2.035, zr + s * 0.105), Vector3(0.04, 0.30, 0.04),
				Vector3(s * 0.72, 0.0, 0.0))
		Kit.torus(geo, "iron", Vector3(px, 2.085, zr), 0.03, 0.009, Vector3(0.0, 0.0, PI * 0.5))
	var pts: Array = []
	for i in 6:
		var t := float(i) / 5.0
		pts.append(Vector3(lerpf(x0, x1, t), rope_y.call(t), zr))
	for i in 5:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var dd := b - a
		Kit.box(geo, "wood_light", (a + b) * 0.5, Vector3(dd.length() + 0.01, 0.02, 0.02),
			Vector3(0.0, 0.0, atan2(dd.y, dd.x)))
	var ro := func(ix: float) -> Vector3:
		return Vector3(ix, rope_y.call((ix - x0) / (x1 - x0)), zr)
	var pin := func(o: Vector3, yaw: float, lx: float) -> void:
		Kit.box(geo, "wood_light", Vector3(o.x + lx * cos(yaw), o.y - 0.005, o.z - lx * sin(yaw)),
			Vector3(0.03, 0.09, 0.055), Vector3(0.0, yaw, 0.0))
	# 1. Синяя рубаха: спина, передняя складка, кокетка, кремовый воротник-уголки,
	# планка с тремя латунными пуговицами, карман, рукава из двух частей с манжетами.
	var o: Vector3 = ro.call(-1.42)
	var yw := 0.10
	_hang(geo, "cloth_blue", o, yw, 0.0, -0.28, Vector3(0.40, 0.52, 0.032))
	_hang(geo, "cloth_blue", o, yw + 0.12, 0.04, -0.26, Vector3(0.20, 0.42, 0.03), -0.05)
	_hang(geo, "cloth_blue", o, yw, 0.0, -0.035, Vector3(0.44, 0.06, 0.046))
	_hang(geo, "cloth_cream", o, yw, 0.0, -0.20, Vector3(0.05, 0.31, 0.042))
	for s: float in [-1.0, 1.0]:
		_hang(geo, "cloth_cream", o, yw, s * 0.052, -0.085, Vector3(0.085, 0.11, 0.036), s * 0.55)
		_hang(geo, "cloth_blue", o, yw, s * 0.235, -0.10, Vector3(0.20, 0.16, 0.034), -0.68 * s)
		_hang(geo, "cloth_blue", o, yw, s * 0.315, -0.225, Vector3(0.13, 0.22, 0.03), -0.22 * s)
		_hang(geo, "cloth_cream", o, yw, s * 0.338, -0.34, Vector3(0.135, 0.05, 0.034), -0.22 * s)
	for k in 3:
		_hang(geo, "brass", o, yw, 0.0, -0.09 - 0.10 * float(k), Vector3(0.028, 0.028, 0.046))
	_hang(geo, "cloth_cream", o, yw + 0.12, 0.105, -0.21, Vector3(0.085, 0.08, 0.036))
	pin.call(o, yw, -0.14)
	pin.call(o, yw, 0.14)
	# 2. Полотенце: лён в два слоя, отворот, две красные полосы, вышитый ромб, бахрома.
	o = ro.call(-0.80)
	yw = -0.08
	_hang(geo, "cloth_cream", o, yw, 0.0, -0.235, Vector3(0.32, 0.45, 0.03))
	_hang(geo, "cloth_cream", o, yw - 0.16, 0.105, -0.23, Vector3(0.12, 0.42, 0.034))
	_hang(geo, "cloth_cream", o, yw, 0.0, -0.045, Vector3(0.33, 0.075, 0.046))
	_hang(geo, "cloth_red", o, yw, 0.0, -0.125, Vector3(0.33, 0.042, 0.04))
	_hang(geo, "cloth_red", o, yw, 0.0, -0.345, Vector3(0.33, 0.042, 0.04))
	_hang(geo, "cloth_red", o, yw, -0.01, -0.24, Vector3(0.075, 0.075, 0.042), PI * 0.25)
	_hang(geo, "cloth_cream", o, yw, -0.01, -0.24, Vector3(0.032, 0.032, 0.048), PI * 0.25)
	for k in 7:
		_hang(geo, "cloth_cream", o, yw, -0.132 + 0.044 * float(k), -0.485 - 0.014 * float(k % 2),
			Vector3(0.022, 0.06, 0.026))
	pin.call(o, yw, -0.11)
	pin.call(o, yw, 0.11)
	# 3. Простыня: 5 волнистых панелей с разным наклоном и длиной, синяя кайма на
	# каждой панели и верхний подгиб.
	o = ro.call(-0.16)
	yw = 0.06
	var wave: Array = [-0.36, 0.32, -0.27, 0.36, -0.31]
	var lows: Array = [-0.325, -0.36, -0.335, -0.355, -0.33]
	for k in 5:
		var wy: float = yw + float(wave[k])
		var wl := -0.26 + 0.13 * float(k)
		var wh := float(lows[k])
		_hang(geo, "cloth_cream", o, wy, wl, wh, Vector3(0.15, 0.64, 0.026))
		_hang(geo, "cloth_blue", o, wy, wl, wh - 0.325, Vector3(0.152, 0.05, 0.032))
	_hang(geo, "cloth_cream", o, yw, 0.0, -0.02, Vector3(0.68, 0.045, 0.036))
	pin.call(o, yw, -0.28)
	pin.call(o, yw, 0.28)
	# 4. Красная косынка: треугольник с наложенной складкой, кремовая кайма,
	# ромбики узора и кисти на нижнем углу.
	o = ro.call(0.53)
	yw = -0.20
	_hang(geo, "cloth_red", o, yw, 0.0, -0.205, Vector3(0.44, 0.40, 0.028), PI, "prism")
	_hang(geo, "cloth_red", o, yw - 0.25, 0.045, -0.15, Vector3(0.21, 0.22, 0.034), PI, "prism")
	_hang(geo, "cloth_cream", o, yw, 0.0, -0.028, Vector3(0.44, 0.034, 0.038))
	for p: Array in [[-0.10, -0.105], [0.0, -0.105], [0.10, -0.105], [-0.05, -0.185], [0.055, -0.185]]:
		_hang(geo, "cloth_cream", o, yw, float(p[0]), float(p[1]), Vector3(0.042, 0.042, 0.04), PI * 0.25)
	for k in 3:
		_hang(geo, "cloth_cream", o, yw, -0.03 + 0.03 * float(k), -0.425, Vector3(0.018, 0.055, 0.024),
			(float(k) - 1.0) * 0.3)
	pin.call(o, yw, -0.145)
	pin.call(o, yw, 0.145)
	# 5. Два зелёных носка: кремовая манжета, пятка и носок, ступня в свою сторону.
	o = ro.call(1.13)
	yw = 0.28
	_hang(geo, "cloth_cream", o, yw, -0.03, -0.04, Vector3(0.13, 0.07, 0.036))
	_hang(geo, "cloth_green", o, yw, -0.03, -0.155, Vector3(0.112, 0.25, 0.032))
	_hang(geo, "cloth_green", o, yw, 0.07, -0.255, Vector3(0.21, 0.09, 0.032))
	_hang(geo, "cloth_cream", o, yw, 0.165, -0.255, Vector3(0.055, 0.092, 0.034))
	_hang(geo, "cloth_cream", o, yw, -0.055, -0.20, Vector3(0.065, 0.065, 0.034), 0.6)
	pin.call(o, yw, -0.03)
	o = ro.call(1.35)
	yw = -0.22
	_hang(geo, "cloth_cream", o, yw, 0.03, -0.04, Vector3(0.13, 0.07, 0.036))
	_hang(geo, "cloth_green", o, yw, 0.03, -0.145, Vector3(0.112, 0.23, 0.032))
	_hang(geo, "cloth_green", o, yw, -0.07, -0.24, Vector3(0.21, 0.09, 0.032))
	_hang(geo, "cloth_cream", o, yw, -0.165, -0.24, Vector3(0.055, 0.092, 0.034))
	_hang(geo, "cloth_cream", o, yw, 0.055, -0.185, Vector3(0.065, 0.065, 0.034), -0.6)
	pin.call(o, yw, 0.03)
	# 6. Плетёная корзина с бельём под верёвкой: 8 стоек, 3 обруча, дно, горка
	# белья и пара вещей, свисающих через край.
	var bx := lerpf(x0, x1, 0.665)
	var bz := zr + 0.38
	for i in 8:
		var a := TAU * float(i) / 8.0
		Kit.cyl(geo, "crate", Vector3(bx + sin(a) * 0.235, 0.17, bz + cos(a) * 0.235), 0.024, 0.34,
			Vector3.ZERO, "cyl8")
	for hy: float in [0.06, 0.17, 0.285]:
		Kit.torus(geo, "wood_light", Vector3(bx, hy, bz), 0.235, 0.017)
	Kit.cyl(geo, "wood_dark", Vector3(bx, 0.015, bz), 0.225, 0.03, Vector3.ZERO, "cyl8")
	Kit.ball(geo, "cloth_cream", Vector3(bx, 0.31, bz), Vector3(0.19, 0.09, 0.19))
	Kit.ball(geo, "cloth_blue", Vector3(bx + 0.075, 0.345, bz - 0.04), Vector3(0.12, 0.07, 0.12))
	Kit.box(geo, "cloth_red", Vector3(bx - 0.185, 0.325, bz + 0.05), Vector3(0.16, 0.014, 0.24), Vector3(0.0, 0.45, -0.38))
	Kit.box(geo, "cloth_cream", Vector3(bx - 0.265, 0.22, bz + 0.02), Vector3(0.05, 0.24, 0.014), Vector3(0.0, 0.2, 0.16))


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
	# Кадка-лохань: 12 клёпок в три тона с разной высотой, тёмное нутро, три кованых
	# обруча с латунными заклёпками и чугунными ручками-скобами, толстый венец,
	# утопленная вода с рябью и ковшом; рядом — стиральная доска на ребре,
	# табурет со стопкой белья и полотенце, перекинутое через венец.
	var stave_mat: Array[String] = ["wood", "bench_wood", "timber", "wood", "timber_honey", "wood",
		"bench_wood", "wood", "timber", "wood_light", "wood", "bench_wood"]
	var rim_mat: Array[String] = ["wood_light", "wood", "timber_honey", "wood", "wood_light", "bench_wood",
		"wood", "wood_light", "wood", "timber_honey", "wood_light", "wood"]
	# Тёмная выстилка нутра.
	Kit.cyl(geo, "wood_dark", Vector3(x, 0.197, z), 0.318, 0.375)
	# 12 клёпок: чередование тонов, чуть разная высота и вынос.
	for k in 12:
		var a := TAU * (float(k) + 0.5) / 12.0
		var j := sin(float(k) * 9.17 + 1.3) * 0.5 + 0.5
		var hh := 0.382 + (j - 0.5) * 0.018
		var rr := 0.334 + (j - 0.5) * 0.006
		Kit.box(geo, stave_mat[k], Vector3(x + sin(a) * rr, 0.015 + hh * 0.5, z + cos(a) * rr),
			Vector3(0.180, hh, 0.045), Vector3(0.0, a, 0.0))
	# Три обруча и латунные заклёпки на них.
	for hi in 3:
		var hy: float = [0.105, 0.205, 0.315][hi]
		Kit.cyl(geo, "iron" if hi != 1 else "cast_iron", Vector3(x, hy, z), 0.382, 0.042)
		for k in 6:
			var a := TAU * (float(k) + hi * 0.33) / 6.0
			Kit.box(geo, "brass", Vector3(x + sin(a) * 0.383, hy, z + cos(a) * 0.383),
				Vector3(0.030, 0.026, 0.020), Vector3(0.0, a, 0.0))
	# Венец из 12 толстых досок поверх клёпок.
	for k in 12:
		var a := TAU * (float(k) + 0.5) / 12.0
		var j := sin(float(k) * 5.41 + 0.4) * 0.5 + 0.5
		Kit.box(geo, rim_mat[k], Vector3(x + sin(a) * 0.338, 0.414 + (j - 0.5) * 0.008, z + cos(a) * 0.338),
			Vector3(0.190, 0.046, 0.094), Vector3(0.0, a, 0.0))
	# Чугунные ручки-скобы на боках ±X.
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, "iron", Vector3(x + side * 0.384, 0.285, z), Vector3(0.036, 0.065, 0.12))
		Kit.torus(geo, "cast_iron", Vector3(x + side * 0.404, 0.243, z), 0.064, 0.024,
			Vector3(PI * 0.5, 0.0, 0.0))
	# Вода и рябь: три концентрических кольца и два блика.
	Kit.cyl(geo, "glass", Vector3(x, 0.366, z), 0.300, 0.016)
	for ring: Array in [[0.245, 0.218, 0.3765, "cloth_cream"], [0.170, 0.146, 0.3825, "shutter_blue"],
			[0.095, 0.072, 0.3885, "cloth_cream"]]:
		Kit.cyl(geo, String(ring[3]), Vector3(x, float(ring[2]), z), float(ring[0]), 0.005)
		Kit.cyl(geo, "glass", Vector3(x, float(ring[2]) + 0.0015, z), float(ring[1]), 0.005)
	for ga: float in [3.72, 4.02, 5.75]:
		Kit.box(geo, "cloth_cream", Vector3(x + sin(ga) * 0.198, 0.384, z + cos(ga) * 0.198),
			Vector3(0.095, 0.004, 0.016), Vector3(0.0, ga, 0.0))
	# Ковш-черпак: тёмная чаша с латунным ободом в воде, ручка лежит на венце.
	var la := 0.95
	var lu := Vector3(sin(la), 0.0, cos(la))
	var bc := Vector3(x, 0.392, z) + lu * 0.185
	var brot := Vector3(0.32, la, 0.0)
	Kit.cyl(geo, "wood_dark", bc, 0.072, 0.055, brot, "cyl8")
	var byv := Vector3(sin(la) * sin(0.32), cos(0.32), cos(la) * sin(0.32))
	Kit.torus(geo, "brass", bc + byv * 0.028, 0.064, 0.016, brot)
	var hb := bc + lu * 0.060 + Vector3(0.0, 0.025, 0.0)
	var hp := hb + (lu * 0.84 + Vector3(0.0, 0.54, 0.0)).normalized() * 0.36
	_rod(geo, "wood_light", hb, hp, 0.016)
	_rod(geo, "wood_dark", hp - (hp - hb).normalized() * 0.11, hp, 0.021)
	_rod(geo, "brass", hb + (hp - hb).normalized() * 0.06, hb + (hp - hb).normalized() * 0.085, 0.020)
	# Стиральная доска на ребре (упирается в венец): рама, рифлёный лист и ручка.
	var wa := 2.55
	var wu := Vector3(sin(wa), 0.0, cos(wa))
	var wb_base := Vector3(x, 0.022, z) + wu * 0.582
	var wb_rot := Vector3(-0.44, wa, 0.0)
	var wb_basis := Basis.from_euler(wb_rot)
	var wb := func(lx: float, ly: float, lz: float) -> Vector3:
		return wb_base + wb_basis * Vector3(lx, ly, lz)
	Kit.box(geo, "wood_dark", wb.call(0.0, 0.26, 0.0), Vector3(0.34, 0.52, 0.022), wb_rot)
	Kit.box(geo, "metal", wb.call(0.0, 0.235, 0.015), Vector3(0.275, 0.335, 0.010), wb_rot)
	for k in 8:
		Kit.box(geo, "brass", wb.call(0.0, 0.235 - 0.155 + float(k) * 0.0443, 0.021),
			Vector3(0.262, 0.017, 0.011), wb_rot)
	for s: float in [-1.0, 1.0]:
		Kit.box(geo, "wood", wb.call(s * 0.152, 0.27, 0.012), Vector3(0.044, 0.535, 0.034), wb_rot)
		Kit.box(geo, "wood", wb.call(s * 0.105, 0.545, 0.012), Vector3(0.042, 0.06, 0.032), wb_rot)
	Kit.box(geo, "wood", wb.call(0.0, 0.575, 0.012), Vector3(0.255, 0.046, 0.036), wb_rot)
	Kit.box(geo, "wood", wb.call(0.0, 0.03, 0.010), Vector3(0.30, 0.055, 0.032), wb_rot)
	# Табурет со стопкой белья у кадки (спереди-слева).
	var su := Vector3(-0.70, 0.0, 0.71)
	var sc := Vector3(x, 0.0, z) + su * 0.64
	Kit.cyl(geo, "wood", sc + Vector3(0.0, 0.155, 0.0), 0.155, 0.036, Vector3.ZERO, "cyl8")
	Kit.cyl(geo, "wood_dark", sc + Vector3(0.0, 0.132, 0.0), 0.125, 0.022, Vector3.ZERO, "cyl8")
	for k in 3:
		var a := TAU * float(k) / 3.0 + 0.5
		_rod(geo, "wood_dark", sc + Vector3(sin(a) * 0.11, 0.13, cos(a) * 0.11) + Vector3(0.0, 0.0, 0.0),
			sc + Vector3(sin(a) * 0.135, 0.0, cos(a) * 0.135), 0.018)
	var lin: Array = [["cloth_cream", 0.30, 0.21, 0.215, 0.0], ["cloth_blue", 0.265, 0.19, 0.262, 0.14],
		["cloth_cream", 0.235, 0.17, 0.305, -0.10]]
	for l: Array in lin:
		Kit.box(geo, String(l[0]), sc + Vector3(float(l[4]) * 0.08, float(l[3]), 0.0),
			Vector3(float(l[1]), 0.046, float(l[2])), Vector3(0.0, float(l[4]), 0.03))
	# Свисающий край простыни через стопку и кусок мыла сверху.
	Kit.box(geo, "cloth_cream", sc + Vector3(0.115, 0.235, 0.12), Vector3(0.15, 0.22, 0.022),
		Vector3(0.28, 0.35, 0.0))
	Kit.box(geo, "cloth_cream", sc + Vector3(0.10, 0.336, 0.10), Vector3(0.15, 0.026, 0.11),
		Vector3(0.0, 0.35, 0.0))
	Kit.box(geo, "wood_light", sc + Vector3(-0.045, 0.352, -0.03), Vector3(0.085, 0.032, 0.052),
		Vector3(0.0, 0.5, 0.0))
	# Полотенце через венец (слева-спереди): внешняя полоса с каймой и ромбом.
	var ta := 5.35
	var tu := Vector3(sin(ta), 0.0, cos(ta))
	var tt := Vector3(cos(ta), 0.0, -sin(ta))
	var tc := func(lx: float, yy: float, rr: float) -> Vector3:
		return Vector3(x, yy, z) + tu * rr + tt * lx
	Kit.box(geo, "cloth_cream", tc.call(0.0, 0.315, 0.405), Vector3(0.235, 0.245, 0.020),
		Vector3(0.10, ta, 0.0))
	Kit.box(geo, "cloth_cream", tc.call(0.0, 0.446, 0.338), Vector3(0.235, 0.026, 0.105),
		Vector3(0.0, ta, 0.0))
	Kit.box(geo, "cloth_cream", tc.call(0.0, 0.385, 0.292), Vector3(0.235, 0.115, 0.020),
		Vector3(-0.08, ta, 0.0))
	for sy: float in [0.245, 0.275]:
		Kit.box(geo, "cloth_red", tc.call(0.0, sy, 0.418), Vector3(0.238, 0.022, 0.012),
			Vector3(0.10, ta, 0.0))
	Kit.box(geo, "cloth_blue", tc.call(0.0, 0.355, 0.420), Vector3(0.075, 0.075, 0.012),
		Vector3(0.10, ta, PI * 0.25))
	# Мох у основания.
	Kit.box(geo, "foliage", Vector3(x + 0.27, 0.010, z + 0.22), Vector3(0.17, 0.020, 0.12),
		Vector3(0.0, -0.5, 0.0))
	Kit.box(geo, "lawn_dark", Vector3(x + 0.16, 0.008, z + 0.31), Vector3(0.12, 0.016, 0.09),
		Vector3(0.0, 0.3, 0.0))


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