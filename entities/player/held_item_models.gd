class_name HeldItemModels
extends RefCounted
## Библиотека моделей для viewmodel: что игрок видит у себя в руках.
##
## Правила (общие с KvassModels/PhysProp):
##   * основание модели по центру снизу — модель «сама встаёт» на точку крепления;
##   * масштаб нормализуется: самая длинная сторона приводится к TARGET_SIZE,
##     чтобы ведро и сухарь читались, но не заслоняли пол-экрана;
##   * тени выключены, коллайдеров внутри нет — viewmodel не участвует в физике;
##   * «лицо» модели смотрит в +Z, то есть на камеру игрока.
##
## Что откуда берётся:
##   * бутылки — KvassModels.build_kvass_bottle (та же модель, что на полках);
##   * верёвка/ткань/лом/брёвна — PhysProp.build_visual (те же, что лежат в мире);
##   * остальное — компактные процедурные пропы: мешки, сухари, дрова,
##     лесная добыча, а для незнакомого id — брусок по цвету/пропорции из тегов.

const TARGET_SIZE := 0.26

## Цвета стекла и этикетки по сорту: [стекло, бумага этикетки].
const BOTTLE_COLORS := {
	"bottle_kvass_classic": [Color(0.16, 0.30, 0.16), Color(0.92, 0.86, 0.66)],
	"bottle_kvass_okroshka": [Color(0.52, 0.30, 0.12), Color(0.86, 0.90, 0.74)],
	"bottle_kvass_berry": [Color(0.38, 0.10, 0.18), Color(0.95, 0.83, 0.85)],
	"bottle_kvass_herbal": [Color(0.24, 0.36, 0.15), Color(0.88, 0.92, 0.70)],
	"vinegar_kvass": [Color(0.72, 0.76, 0.66), Color(0.90, 0.90, 0.86)],
	"empty_bottle": [Color(0.74, 0.78, 0.72), Color(0.90, 0.90, 0.86)],
}

## id, которые рисует PhysProp (чтобы не дублировать код моделей в мире и в руках).
const PHYS_PROP_IDS: Array[String] = [
	"rope", "cloth", "scrap_metal", "pine_wood", "birch_wood",
]

## Жидкие заготовки из бочки: id -> цвет кваса в ведре.
const KVASS_BUCKET_COLORS := {
	"fermented_kvass": Color(0.46, 0.21, 0.04),
	"fermented_kvass_okroshka": Color(0.62, 0.36, 0.08),
}

const SACK_IDS: Array[String] = ["rye_seeds", "rye_flour", "fertilizer"]

## Группа узла поверхности жидкости: по ней HeldItemAnchor находит, что плескать.
const SLOSH_GROUP := "held_slosh"
## Имя узла жидкости внутри модели ведра (см. _bucket).
const SLOSH_NODE_NAME := "SloshPivot"


## Готовая модель предмета в руках. Пустой id — пустой узел (руки пусты).
## label_id — этикетка для бутылки; пусто — берётся активная (WorldState.active_label_id).
static func build(item_id: String, label_id: String = "") -> Node3D:
	var root := Node3D.new()
	root.name = "HeldModel"
	if item_id.is_empty():
		return root

	if BOTTLE_COLORS.has(item_id):
		_bottle(root, item_id, label_id)
	elif item_id == "water_bucket" or item_id == "wort_bucket":
		_bucket(root, item_id == "wort_bucket")
	elif KVASS_BUCKET_COLORS.has(item_id):
		_bucket_kvass(root, KVASS_BUCKET_COLORS[item_id])
	elif item_id == "rye_grain":
		_rye_sheaf(root)
	elif SACK_IDS.has(item_id):
		_sack(root, item_id)
	elif item_id == "rye_rusks":
		_rusks(root)
	elif item_id == "firewood":
		_logs(root)
	elif PHYS_PROP_IDS.has(item_id):
		_from_phys_prop(root, item_id)
	elif item_id == "forest_berries":
		_berries(root)
	elif item_id == "forest_mushrooms":
		_mushrooms(root)
	elif item_id == "wild_herbs":
		_herbs(root)
	elif item_id == "yeast":
		_jar(root)
	else:
		_fallback(root, item_id)

	_prepare(root)
	return root


# ---------------------------------------------------------------------------
# Модели
# ---------------------------------------------------------------------------

## Бутылка: та же процедурная модель, что на полках, с перекраской под сорт.
## Этикетка — активная PNG из LabelStore; без неё — бумажный цвет сорта.
static func _bottle(root: Node3D, item_id: String, label_id: String) -> void:
	var spec: Array = BOTTLE_COLORS[item_id]
	var bottle := KvassModels.build_kvass_bottle(item_id != "empty_bottle")
	bottle.name = "Bottle"
	var label := label_id if not label_id.is_empty() else String(WorldState.active_label_id)
	for child in bottle.get_children():
		var instance := child as MeshInstance3D
		if instance == null:
			continue
		match String(instance.name):
			"AmberGlass":
				instance.material_override = _material(spec[0], 0.2, 0.08)
			"LabelMesh":
				instance.material_override = PhysProp.label_material(label, spec[1])
	root.add_child(bottle)


## Ведро: точёный корпус (плавная пятка, лёгкое сужение, округлые плечики),
## тор-обод, дно, поверхность «воды»/сусла на SloshPivot и дужка-дуга из 17
## точек в ушках-петлях на стенке.
##
## Почему не одним сплошным цилиндром: у CylinderMesh есть торцевые крышки, и
## прежняя верхняя «крышка» корпуса (y = +0.13, r = 0.13) лежала ровно в
## плоскости верхнего диска воды почти того же радиуса — две копланарные грани
## мигали (z-fighting). Теперь корпус — открытая сверху оболочка, а вода —
## плоский диск на 5.5 см ниже кромки и на 12 мм уже стенки.
static func _bucket(root: Node3D, is_wort: bool) -> void:
	var body := Color(0.70, 0.69, 0.65)
	var fill := Color(0.78, 0.55, 0.22) if is_wort else Color(0.36, 0.55, 0.66)
	var r_bottom := 0.118
	var r_top := 0.130
	var wall_height := 0.26
	var base_y := -wall_height * 0.5
	var segments := GraphicsSettings.seg(16)
	# Фаза поворота: грань стенки смотрит точно в ±X, чтобы ушки-петли легли на неё.
	var phase := PI * 0.5 - PI / float(segments)

	# Корпус: 8 точек профиля — пятка, сужение, округлые плечики к борту.
	var wall_profile := [Vector2(0.1040, -0.1300), Vector2(0.1146, -0.1288),
		Vector2(0.1200, -0.1230), Vector2(0.1220, -0.1135),
		Vector2(0.1248, -0.0300), Vector2(0.1272, 0.0600),
		Vector2(0.1294, 0.1050), Vector2(0.1312, 0.1290)]
	var wall_at := func(y: float) -> float:
		for i in wall_profile.size() - 1:
			var a: Vector2 = wall_profile[i]
			var b: Vector2 = wall_profile[i + 1]
			if y <= b.y:
				return lerpf(a.x, b.x, clampf((y - a.y) / (b.y - a.y), 0.0, 1.0))
		return (wall_profile[wall_profile.size() - 1] as Vector2).x
	var wall := _lathe(root, wall_profile, segments, _material(body, 0.55), phase, true)
	wall.name = "BucketWall"

	# Дно: закрывает пятку снизу и даёт внутренний пол; край совпадает с низом стенки.
	var floor_profile := [Vector2(0.0, -0.1300), Vector2(0.1045, -0.1300),
		Vector2(0.1150, -0.1286), Vector2(0.1200, -0.1228),
		Vector2(0.1216, -0.1130), Vector2(0.0, -0.1120)]
	var bottom := _lathe(root, floor_profile, segments, _material(body, 0.6), phase)
	bottom.name = "BucketFloor"

	# Жидкость живёт на своём пивоте: HeldItemAnchor наклоняет его пружиной,
	# поэтому вода плещется, а не висит приклеенным к ведру диском.
	var water_level := 0.075
	var inner_radius := lerpf(r_bottom, r_top, (water_level - base_y) / wall_height) - 0.012
	var pivot := Node3D.new()
	pivot.name = SLOSH_NODE_NAME
	pivot.position = Vector3(0.0, water_level, 0.0)
	pivot.add_to_group(SLOSH_GROUP)
	root.add_child(pivot)
	var surface := _lathe(pivot, [Vector2(inner_radius, 0.0), Vector2(0.0, 0.0)],
		segments, _liquid_material(fill))
	surface.name = "WaterSurface"

	# Металл — одна деталь (1 draw call): обод-тор на кромке, две петли-ушки на
	# бобышках у стенки и дужка-проволока, продетая сквозь петли.
	var metal := SurfaceTool.new()
	metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lathe(metal, _ring_profile(0.1315, 0.0070, 0.1335, 8), segments, phase,
		Basis.IDENTITY, Vector3.ZERO, true)
	# Ушки-петли — на высоте обода: бобышка на стенке, кольцо-петля обнимает
	# тор-обод снаружи, дужка продета сквозь петлю.
	var ear_y := 0.1265
	var slope: float = (float(wall_at.call(ear_y)) - float(wall_at.call(ear_y - 0.020))) / 0.020
	var tilt := atan(slope)
	var facet: float = float(wall_at.call(ear_y)) * cos(PI / float(segments))
	for side: float in [-1.0, 1.0]:
		var ear_basis := Basis(Vector3(0.0, 0.0, 1.0), -side * (PI * 0.5 + tilt))
		var axis := ear_basis * Vector3.UP
		var base := Vector3(side * facet, ear_y, 0.0) + axis * 0.0002
		_add_lathe(metal, [Vector2(0.0, 0.0), Vector2(0.0132, 0.0),
			Vector2(0.0136, 0.0062), Vector2(0.0, 0.0074)], 10, 0.0, ear_basis, base)
		_add_lathe(metal, _ring_profile(0.0135, 0.0030, 0.0, 6), 10, 0.0, ear_basis,
			base + axis * 0.0074, true)
	var pivot_at := Vector2(facet + 0.0076 * cos(tilt), ear_y - 0.0076 * sin(tilt))
	var apex_y := 0.150
	var rise := apex_y - pivot_at.y
	var radius := (pivot_at.x * pivot_at.x + rise * rise) / (2.0 * rise)
	var half_angle := asin(pivot_at.x / radius)
	var arc: Array = []
	for k in 17:
		var angle := -half_angle + 2.0 * half_angle * float(k) / 16.0
		arc.append(Vector3(radius * sin(angle), apex_y - radius + radius * cos(angle), 0.0))
	_add_tube(metal, arc, 0.0065, 8)
	var handle := _mesh_node(metal, _material(Color(0.5, 0.52, 0.52), 0.35, 0.7))
	handle.name = "BucketHandle"
	root.add_child(handle)


## Перебродивший квас: деревянное ведро с обручами и дужкой, янтарь и пена.
## Жидкость с пеной висят на SloshPivot — плещутся так же, как вода.
static func _bucket_kvass(root: Node3D, fill: Color) -> void:
	var wood := Color(0.55, 0.35, 0.17)
	var iron := Color(0.56, 0.58, 0.60)
	var foam := Color(0.96, 0.89, 0.70)
	var r_bottom := 0.108
	var r_top := 0.132
	var wall_height := 0.23
	var half := wall_height * 0.5

	var wall := _cylinder_custom(root, Vector3.ZERO, r_top, r_bottom, wall_height,
		_material(wood, 0.85), Vector3.ZERO, false, false, true)
	wall.name = "BucketWall"
	_cylinder_custom(root, Vector3(0.0, -half + 0.007, 0.0), r_bottom, r_bottom, 0.014,
		_material(wood.darkened(0.25), 0.9))

	# Стыки клёпок.
	for i in 8:
		var angle := TAU * (float(i) + 0.5) / 8.0
		var dir := Vector3(sin(angle), 0.0, cos(angle))
		_segment(root, dir * r_bottom + Vector3(0.0, -half, 0.0),
			dir * r_top + Vector3(0.0, half, 0.0), 0.0035, wood.darkened(0.35), 0.9)

	# Два обруча, чуть шире стенки на своей высоте.
	for y: float in [-0.07, 0.065]:
		var low := lerpf(r_bottom, r_top, (y - 0.011 + half) / wall_height) + 0.005
		var high := lerpf(r_bottom, r_top, (y + 0.011 + half) / wall_height) + 0.005
		_cylinder_custom(root, Vector3(0.0, y, 0.0), high, low, 0.022,
			_material(iron, 0.4, 0.6), Vector3.ZERO, false, false, true)

	var pivot := Node3D.new()
	pivot.name = SLOSH_NODE_NAME
	pivot.position = Vector3(0.0, half - 0.028, 0.0)
	pivot.add_to_group(SLOSH_GROUP)
	root.add_child(pivot)
	var surface := _cylinder_custom(pivot, Vector3(0.0, -0.012, 0.0), 0.118, 0.118, 0.024,
		_liquid_material(fill))
	surface.name = "WaterSurface"
	# Шапка пены: плоская подушка и пузыри, по краю виден янтарь.
	_cylinder_custom(pivot, Vector3(0.0, 0.009, 0.0), 0.082, 0.098, 0.018,
		_material(foam, 0.95))
	# x, z, радиус пузыря.
	for spec: Vector3 in [Vector3(0.0, 0.0, 0.038), Vector3(0.048, 0.012, 0.030),
			Vector3(-0.046, 0.026, 0.028), Vector3(-0.030, -0.048, 0.032),
			Vector3(0.028, -0.050, 0.024), Vector3(0.012, 0.055, 0.026)]:
		_sphere(pivot, Vector3(spec.x, 0.018, spec.y),
			Vector3(spec.z, spec.z * 0.6, spec.z), foam.lightened(0.15), 0.95)

	# Металлическая дужка дугой от ушка до ушка и деревянная ручка на ней.
	var previous := Vector3(-r_top - 0.006, half - 0.02, 0.0)
	for i in range(1, 9):
		var a := PI * float(i) / 8.0
		var point := Vector3(-cos(a) * (r_top + 0.006), half - 0.02 + sin(a) * 0.125, 0.0)
		_segment(root, previous, point, 0.0065, iron, 0.4)
		previous = point
	_cylinder(root, Vector3(0.0, half + 0.105, 0.0), 0.016, 0.016, 0.075,
		wood.lightened(0.2), 0.85, 0.0, Vector3(0.0, 0.0, 90.0))
	for side: float in [-1.0, 1.0]:
		_box(root, Vector3(0.018, 0.038, 0.034),
			Vector3(side * (r_top + 0.002), half - 0.02, 0.0), iron, 0.4, 0.6)
	_merge_by_material(pivot)
	_merge_by_material(root)


## Зерно ржи: снопик золотистых колосьев, перевязанный бечёвкой.
static func _rye_sheaf(root: Node3D) -> void:
	var straw := Color(0.80, 0.64, 0.28)
	var grain := Color(0.93, 0.71, 0.24)
	var awn := Color(0.98, 0.85, 0.48)
	var twine := Color(0.45, 0.30, 0.16)
	var waist := Vector3(0.0, 0.09, 0.0)
	for i in 7:
		var angle := TAU * float(i - 1) / 6.0
		var spread := 0.0 if i == 0 else 1.0
		var side := Vector3(sin(angle), 0.0, cos(angle)) * spread
		var foot := side * 0.036
		var neck := waist + side * 0.052 + Vector3(0.0, 0.10 + 0.022 * float(i % 3), 0.0)
		var tie_point := waist + side * 0.011
		_segment(root, foot, tie_point, 0.0048, straw.darkened(0.08 * float(i % 2)), 0.9)
		_segment(root, tie_point, neck, 0.0045, straw, 0.9)
		var axis := (neck - tie_point).normalized()
		var across := axis.cross(Vector3(cos(angle), 0.0, -sin(angle))).normalized()
		var turn := Basis(Quaternion(Vector3.UP, axis))
		for k in 6:
			var shift := 1.0 if k % 2 == 0 else -1.0
			var at := neck + axis * (0.013 * float(k)) + across * shift * 0.0075
			_sphere(root, at, Vector3.ONE, grain.lightened(0.05 * float(k % 3)), 0.75)
			var kernel := root.get_child(root.get_child_count() - 1) as Node3D
			kernel.basis = turn * Basis.from_scale(Vector3(0.0095, 0.017, 0.0095))
			if k % 2 == 1 or k == 4:
				_segment(root, at, at + axis * 0.06 + across * shift * 0.022, 0.0016, awn, 0.8)
		_segment(root, neck + axis * 0.07, neck + axis * 0.13, 0.0016, awn, 0.8)
	# Бечёвка: два витка и свисающие хвостики.
	_cylinder(root, waist, 0.024, 0.024, 0.014, twine, 0.95)
	_cylinder(root, waist + Vector3(0.0, 0.018, 0.0), 0.025, 0.025, 0.012,
		twine.lightened(0.12), 0.95)
	_sphere(root, waist + Vector3(0.0, 0.008, 0.027), Vector3(0.009, 0.009, 0.007), twine, 0.95)
	for x: float in [-1.0, 1.0]:
		_segment(root, waist + Vector3(0.0, 0.008, 0.028),
			waist + Vector3(x * 0.024, -0.038, 0.042), 0.0032, twine, 0.95)
	_merge_by_material(root)


## Склеивает прямые меш-детали с одинаковым материалом: один draw call на цвет,
## а не на каждое зёрнышко или клёпку. Одиночные детали остаются как есть.
static func _merge_by_material(parent: Node3D) -> void:
	var groups := {}
	for child in parent.get_children():
		var instance := child as MeshInstance3D
		if instance == null:
			continue
		var material := instance.material_override as StandardMaterial3D
		var key := [material.albedo_color, material.roughness, material.metallic,
			material.cull_mode]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(instance)
	for parts: Array in groups.values():
		if parts.size() < 2:
			continue
		var tool := SurfaceTool.new()
		for part: MeshInstance3D in parts:
			tool.append_from(part.mesh, 0, part.transform)
		var merged := MeshInstance3D.new()
		merged.mesh = tool.commit()
		merged.material_override = parts[0].material_override
		parent.add_child(merged)
		for part: MeshInstance3D in parts:
			parent.remove_child(part)
			part.free()


## Мешок (семена/мука/удобрение): сужающееся тело, перевязь и горка сверху.
static func _sack(root: Node3D, item_id: String) -> void:
	var bag := Color(0.72, 0.64, 0.47)
	var band := Color(0.55, 0.45, 0.30)
	var fill := Color(0.80, 0.66, 0.34)
	match item_id:
		"rye_flour":
			bag = Color(0.93, 0.90, 0.82)
			band = Color(0.72, 0.68, 0.58)
			fill = Color(0.97, 0.95, 0.90)
		"rye_seeds":
			bag = Color(0.87, 0.79, 0.57)
			band = Color(0.62, 0.54, 0.36)
			fill = Color(0.86, 0.74, 0.44)
		"fertilizer":
			bag = Color(0.40, 0.32, 0.21)
			band = Color(0.30, 0.45, 0.24)
			fill = Color(0.32, 0.24, 0.15)
	_cylinder(root, Vector3(0.0, -0.04, 0.0), 0.075, 0.115, 0.20, bag, 0.95)
	_cylinder(root, Vector3(0.0, 0.08, 0.0), 0.055, 0.085, 0.09, bag, 0.95)
	_cylinder(root, Vector3(0.0, 0.125, 0.0), 0.052, 0.058, 0.028, band, 0.9)
	_sphere(root, Vector3(0.0, 0.152, 0.0), Vector3(0.055, 0.026, 0.055), fill, 0.95)


## Сухари: горка ломтиков с тёмной коркой и светлым срезом.
static func _rusks(root: Node3D) -> void:
	var crust := Color(0.55, 0.30, 0.12)
	var crumb := Color(0.88, 0.72, 0.48)
	var pieces := [
		[Vector3(-0.055, 0.04, 0.01), 14.0],
		[Vector3(0.055, 0.04, -0.02), -22.0],
		[Vector3(0.0, 0.04, 0.065), 38.0],
		[Vector3(0.004, 0.115, 0.018), 8.0],
	]
	for entry: Array in pieces:
		var at: Vector3 = entry[0]
		var yaw: float = entry[1]
		var rotation_deg := Vector3(0.0, yaw, 0.0)
		_box(root, Vector3(0.12, 0.075, 0.08), at, crust, 0.95, 0.0, rotation_deg)
		# Срез на торце: светлая тонкая пластинка, повёрнутая вместе с ломтиком.
		var yaw_rad := deg_to_rad(yaw)
		var outward := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
		_box(root, Vector3(0.012, 0.06, 0.066), at + outward * 0.06, crumb, 0.92, 0.0,
			rotation_deg)


## Дрова: три полена пирамидкой, торцы светлее коры.
static func _logs(root: Node3D) -> void:
	var bark := Color(0.44, 0.28, 0.15)
	var cut := Color(0.82, 0.66, 0.42)
	var lying := Vector3(0.0, 0.0, 90.0)
	for entry: Array in [
		[Vector3(0.0, -0.02, -0.055), 0.17],
		[Vector3(0.0, -0.02, 0.055), 0.17],
		[Vector3(0.0, 0.055, 0.0), 0.15],
	]:
		var at: Vector3 = entry[0]
		var half: float = entry[1]
		_cylinder(root, at, 0.045, 0.045, half * 2.0, bark, 0.9, 0.0, lying)
		for side: float in [-1.0, 1.0]:
			_cylinder(root, at + Vector3(side * (half + 0.002), 0.0, 0.0),
				0.043, 0.043, 0.008, cut, 0.9, 0.0, lying)


## Модели, которые уже есть в мире (PhysProp): руки не должны выглядеть иначе.
static func _from_phys_prop(root: Node3D, item_id: String) -> void:
	var visual := PhysProp.build_visual(item_id)
	visual.name = "Prop"
	root.add_child(visual)


## Лесные ягоды: плетёное лукошко с горкой ягод.
static func _berries(root: Node3D) -> void:
	var basket := Color(0.66, 0.50, 0.28)
	var berry := Color(0.55, 0.10, 0.18)
	_cylinder(root, Vector3(0.0, 0.0, 0.0), 0.11, 0.085, 0.10, basket, 0.95)
	_cylinder(root, Vector3(0.0, 0.055, 0.0), 0.113, 0.108, 0.016,
		basket.darkened(0.15), 0.95)
	for i in 5:
		var angle := TAU * float(i) / 5.0
		_sphere(root, Vector3(sin(angle) * 0.045, 0.075, cos(angle) * 0.045),
			Vector3(0.028, 0.026, 0.028), berry, 0.55)
	_sphere(root, Vector3(0.0, 0.098, 0.0), Vector3(0.03, 0.028, 0.03),
		berry.lightened(0.08), 0.55)


## Лесные грибы: два боровика с ножками.
static func _mushrooms(root: Node3D) -> void:
	var stem := Color(0.90, 0.85, 0.72)
	var cap := Color(0.55, 0.36, 0.20)
	_mushroom(root, Vector3(-0.045, 0.0, 0.015), 0.075, 0.07, stem, cap)
	_mushroom(root, Vector3(0.06, 0.0, -0.03), 0.05, 0.055, stem, cap.darkened(0.1))


static func _mushroom(root: Node3D, at: Vector3, height: float, cap_radius: float,
		stem: Color, cap: Color) -> void:
	_cylinder(root, at + Vector3(0.0, height * 0.5, 0.0),
		cap_radius * 0.28, cap_radius * 0.4, height, stem, 0.95)
	_sphere(root, at + Vector3(0.0, height, 0.0),
		Vector3(cap_radius, cap_radius * 0.5, cap_radius), cap, 0.85)


## Пучок трав: тонкие стебли с листвой и перевязью.
static func _herbs(root: Node3D) -> void:
	var stem := Color(0.32, 0.46, 0.20)
	var leaf := Color(0.42, 0.58, 0.24)
	var tie := Color(0.72, 0.60, 0.38)
	for i in 5:
		var angle := TAU * float(i) / 5.0
		var top := Vector3(sin(angle) * 0.06, 0.23 + 0.03 * float(i % 2),
			cos(angle) * 0.06)
		_segment(root, Vector3(0.0, 0.01, 0.0), top, 0.007, stem, 0.9)
		_sphere(root, top, Vector3(0.028, 0.042, 0.028), leaf, 0.85)
	_cylinder(root, Vector3(0.0, 0.085, 0.0), 0.026, 0.03, 0.035, tie, 0.9)


## Дрожжи: баночка с сыпучим содержимым и корковой крышкой.
static func _jar(root: Node3D) -> void:
	_cylinder(root, Vector3(0.0, 0.0, 0.0), 0.062, 0.058, 0.15,
		Color(0.78, 0.80, 0.76), 0.25)
	_cylinder(root, Vector3(0.0, -0.015, 0.0), 0.05, 0.05, 0.10,
		Color(0.84, 0.78, 0.60), 0.95)
	_cylinder(root, Vector3(0.0, 0.085, 0.0), 0.038, 0.038, 0.03,
		Color(0.55, 0.30, 0.18), 0.6, 0.3)


## Незнакомый предмет: компактный брусок, цвет и пропорции — по тегам ItemData.
static func _fallback(root: Node3D, item_id: String) -> void:
	var tags := _tags_of(item_id)
	var size := Vector3(0.16, 0.18, 0.14)
	var color := Color(0.62, 0.55, 0.42)
	var roughness := 0.9
	var metallic := 0.0
	if tags.has("metal"):
		size = Vector3(0.20, 0.12, 0.16)
		color = Color(0.42, 0.44, 0.47)
		roughness = 0.5
		metallic = 0.6
	elif tags.has("wood"):
		size = Vector3(0.26, 0.09, 0.13)
		color = Color(0.55, 0.36, 0.19)
	elif tags.has("grain") or tags.has("seed") or tags.has("flour"):
		size = Vector3(0.17, 0.19, 0.15)
		color = Color(0.82, 0.70, 0.44)
	elif tags.has("liquid"):
		size = Vector3(0.13, 0.19, 0.13)
		color = Color(0.36, 0.55, 0.66)
		roughness = 0.3
	elif tags.has("food") or tags.has("ingredient"):
		size = Vector3(0.17, 0.14, 0.15)
		color = Color(0.62, 0.42, 0.24)
	elif tags.has("forage"):
		size = Vector3(0.16, 0.13, 0.16)
		color = Color(0.42, 0.55, 0.26)
	elif tags.has("cloth") or tags.has("rope"):
		size = Vector3(0.22, 0.12, 0.18)
		color = Color(0.88, 0.83, 0.70)
	_box(root, size, Vector3(0.0, size.y * 0.5, 0.0), color, roughness, metallic)


static func _tags_of(item_id: String) -> Array:
	var loop := Engine.get_main_loop()
	if loop == null or not (loop is SceneTree):
		return []
	var registry: Node = (loop as SceneTree).root.get_node_or_null("Registry")
	if registry == null:
		return []
	var item: ItemData = registry.call("get_item", item_id)
	if item == null:
		return []
	return item.tags


# ---------------------------------------------------------------------------
# Подгонка под viewmodel: центр снизу, общий масштаб, без теней
# ---------------------------------------------------------------------------

## Ставит модель на начало координат (центр дна) и приводит к TARGET_SIZE.
static func _prepare(root: Node3D) -> void:
	var bounds := _bounds(root)
	var biggest := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	if biggest > 0.0001:
		var factor := TARGET_SIZE / biggest
		var center := bounds.get_center()
		var bottom_center := Vector3(center.x, bounds.position.y, center.z)
		for child in root.get_children():
			if child is Node3D:
				var node := child as Node3D
				node.position = (node.position - bottom_center) * factor
				node.scale = node.scale * factor
	for instance in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := instance as MeshInstance3D
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh_instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


## Общий AABB всех мешей модели в системе координат root.
static func _bounds(root: Node3D) -> AABB:
	var result := AABB()
	var has_any := false
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		var box: AABB = _relative_transform(instance, root) * instance.get_aabb()
		if has_any:
			result = result.merge(box)
		else:
			result = box
			has_any = true
	return result


static func _relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != ancestor:
		if current is Node3D:
			result = (current as Node3D).transform * result
		current = current.get_parent()
	return result


# ---------------------------------------------------------------------------
# Примитивы
# ---------------------------------------------------------------------------

static func _box(root: Node3D, size: Vector3, center: Vector3, color: Color,
		roughness: float, metallic: float = 0.0,
		rotation_deg: Vector3 = Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = center
	instance.rotation_degrees = rotation_deg
	instance.material_override = _material(color, roughness, metallic)
	root.add_child(instance)


static func _cylinder(root: Node3D, center: Vector3, top_radius: float, bottom_radius: float,
		height: float, color: Color, roughness: float, metallic: float = 0.0,
		rotation_deg: Vector3 = Vector3.ZERO) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 1
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = center
	instance.rotation_degrees = rotation_deg
	instance.material_override = _material(color, roughness, metallic)
	root.add_child(instance)


## Цилиндр с готовым материалом и управляемыми торцами: стенке ведра крышки
## не нужны (они и были вторым копланарным диском), жидкости — нужны.
static func _cylinder_custom(parent: Node3D, center: Vector3, top_radius: float,
		bottom_radius: float, height: float, material: Material,
		rotation_deg: Vector3 = Vector3.ZERO, cap_top: bool = true,
		cap_bottom: bool = true, double_sided: bool = false) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 1
	mesh.cap_top = cap_top
	mesh.cap_bottom = cap_bottom
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = center
	instance.rotation_degrees = rotation_deg
	var standard := material as StandardMaterial3D
	if standard != null and double_sided:
		standard.cull_mode = BaseMaterial3D.CULL_DISABLED
	instance.material_override = material
	parent.add_child(instance)
	return instance


## Материал жидкости: полупрозрачный, глянцевый, с лёгким свечением —
## читается как мокрое сусло/вода, а не как крашеный диск.
static func _liquid_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color.r, color.g, color.b, 0.82)
	material.roughness = 0.08
	material.metallic = 0.0
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.18
	return material


static func _sphere(root: Node3D, center: Vector3, radii: Vector3, color: Color,
		roughness: float) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = center
	instance.scale = radii
	instance.material_override = _material(color, roughness)
	root.add_child(instance)


## Тонкий цилиндр между двумя точками (стебли, веточки).
static func _segment(root: Node3D, from: Vector3, to: Vector3, radius: float,
		color: Color, roughness: float) -> void:
	var direction := to - from
	if direction.length_squared() < 0.000001:
		return
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = direction.length()
	mesh.radial_segments = 6
	mesh.rings = 1
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.transform = Transform3D(
		Basis(Quaternion(Vector3.UP, direction.normalized())), (from + to) * 0.5)
	instance.material_override = _material(color, roughness)
	root.add_child(instance)


## Деталь вращения по профилю (радиус, высота): нормали плавные и по кругу, и
## вдоль профиля — фаски, валики и торы читаются округлыми. Радиус 0 замыкает
## полюс без вырожденных треугольников; closed замыкает профиль в кольцо (тор);
## basis/origin ставят деталь (ось Y -> произвольная, например ось петли).
static func _add_lathe(tool: SurfaceTool, profile: Array, segments: int, phase: float,
		basis: Basis = Basis.IDENTITY, origin: Vector3 = Vector3.ZERO,
		closed: bool = false) -> void:
	var count := profile.size()
	var normal_basis := basis.inverse().transposed()
	var slopes: Array[Vector2] = []
	for i in count:
		var prev: Vector2 = profile[(i - 1 + count) % count] if closed else profile[maxi(i - 1, 0)]
		var next: Vector2 = profile[(i + 1) % count] if closed else profile[mini(i + 1, count - 1)]
		var tangent := (next - prev).normalized()
		slopes.append(Vector2(tangent.y, -tangent.x))
	var edges := count if closed else count - 1
	for i in edges:
		var j := (i + 1) % count
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[j]
		for s in segments:
			var a0 := phase + TAU * float(s) / float(segments)
			var a1 := phase + TAU * float(s + 1) / float(segments)
			var d0 := Vector3(sin(a0), 0.0, cos(a0))
			var d1 := Vector3(sin(a1), 0.0, cos(a1))
			var v0 := origin + basis * (d0 * p.x + Vector3.UP * p.y)
			var v1 := origin + basis * (d1 * p.x + Vector3.UP * p.y)
			var v2 := origin + basis * (d1 * q.x + Vector3.UP * q.y)
			var v3 := origin + basis * (d0 * q.x + Vector3.UP * q.y)
			var n0 := (normal_basis * (d0 * slopes[i].x + Vector3.UP * slopes[i].y)).normalized()
			var n1 := (normal_basis * (d1 * slopes[i].x + Vector3.UP * slopes[i].y)).normalized()
			var n2 := (normal_basis * (d1 * slopes[j].x + Vector3.UP * slopes[j].y)).normalized()
			var n3 := (normal_basis * (d0 * slopes[j].x + Vector3.UP * slopes[j].y)).normalized()
			if p.x > 0.00001:
				_tri(tool, v0, v1, v2, n0, n1, n2)
			if q.x > 0.00001:
				_tri(tool, v0, v2, v3, n0, n2, n3)


## Круглый профиль кольца (тор, петля-ушко) радиуса major с трубой tube вокруг
## центра center_y — замкнутый контур для _add_lathe(closed = true).
static func _ring_profile(major: float, tube: float, center_y: float, points: int) -> Array:
	var profile: Array = []
	for i in points:
		var angle := TAU * float(i) / float(points)
		profile.append(Vector2(major + tube * cos(angle), center_y + tube * sin(angle)))
	return profile


## Труба постоянной толщины по точкам дуги в плоскости XY (дужка ведра):
## кольца смотрят вдоль касательной, нормали — радиальные (гладкая проволока).
static func _add_tube(tool: SurfaceTool, points: Array, radius: float, segments: int) -> void:
	var rings: Array = []
	var tangents: Array[Vector3] = []
	for i in points.size():
		var prev: Vector3 = points[maxi(i - 1, 0)]
		var next: Vector3 = points[mini(i + 1, points.size() - 1)]
		var tangent := (next - prev).normalized()
		tangents.append(tangent)
		var basis := Basis(Quaternion(Vector3.UP, tangent))
		var ring: Array[Vector3] = []
		for s in segments:
			var angle := TAU * float(s) / float(segments)
			ring.append(basis * Vector3(sin(angle), 0.0, cos(angle)))
		rings.append(ring)
	for i in points.size() - 1:
		var p: Vector3 = points[i]
		var q: Vector3 = points[i + 1]
		for s in segments:
			var t := (s + 1) % segments
			var n0: Vector3 = rings[i][s]
			var n1: Vector3 = rings[i][t]
			var n2: Vector3 = rings[i + 1][t]
			var n3: Vector3 = rings[i + 1][s]
			_tri(tool, p + n0 * radius, p + n1 * radius, q + n2 * radius, n0, n1, n2)
			_tri(tool, p + n0 * radius, q + n2 * radius, q + n3 * radius, n0, n2, n3)
	# Торцы закрыты: конец трубы не светит открытым срезом, если чуть выглянет.
	for end: int in [0, points.size() - 1]:
		var center: Vector3 = points[end]
		var cap_normal: Vector3 = tangents[end] * (-1.0 if end == 0 else 1.0)
		var cap: Array = rings[end]
		for s in segments:
			var a: Vector3 = cap[s]
			var b: Vector3 = cap[(s + 1) % segments]
			_tri(tool, center, center + a * radius, center + b * radius,
				cap_normal, cap_normal, cap_normal)


## Треугольник с лицевой гранью по нормали (Godot: лицевая грань — CW),
## как KvassModels.Builder.tri; вырожденные отбрасываются.
static func _tri(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var face := (b - a).cross(c - a)
	if face.length_squared() < 1e-12:
		return
	var flip := face.dot(na + nb + nc) > 0.0
	var order: Array = [a, c, b, na, nc, nb] if flip else [a, b, c, na, nb, nc]
	for corner in 3:
		tool.set_normal((order[corner + 3] as Vector3).normalized())
		tool.add_vertex(order[corner])


## Меш-узел из накопленного SurfaceTool с одним материалом.
static func _mesh_node(tool: SurfaceTool, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = tool.commit()
	instance.material_override = material
	return instance


## Готовая деталь вращения под узлом (профиль и phase — как в _add_lathe).
static func _lathe(parent: Node3D, profile: Array, segments: int, material: Material,
		phase: float = 0.0, double_sided: bool = false) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lathe(tool, profile, segments, phase)
	if double_sided:
		(material as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	var instance := _mesh_node(tool, material)
	parent.add_child(instance)
	return instance


static func _material(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material
