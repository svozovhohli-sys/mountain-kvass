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
## Бревно с лесопилки (sawmill_log): длинная модель в руках, чтобы читалась
## тем же 3.6-метровым бревном, что и в завале.
const SAWMILL_LOG_HOLD_SIZE := 1.15

## Цвета стекла и этикетки по сорту: [стекло, бумага этикетки].
const BOTTLE_COLORS := {
	"bottle_kvass_classic": [Color(0.16, 0.30, 0.16), Color(0.92, 0.86, 0.66)],
	"bottle_kvass_okroshka": [Color(0.52, 0.30, 0.12), Color(0.86, 0.90, 0.74)],
	"bottle_kvass_berry": [Color(0.38, 0.10, 0.18), Color(0.95, 0.83, 0.85)],
	"bottle_kvass_herbal": [Color(0.24, 0.36, 0.15), Color(0.88, 0.92, 0.70)],
	"bottle_kvass_legend": [Color(0.56, 0.36, 0.10), Color(0.96, 0.88, 0.60)],
	"bottle_kvass_smoked": [Color(0.26, 0.14, 0.08), Color(0.72, 0.56, 0.40)],
	"bottle_kvass_honey": [Color(0.62, 0.40, 0.10), Color(0.96, 0.83, 0.42)],
	"bottle_kvass_ginger": [Color(0.42, 0.30, 0.13), Color(0.93, 0.82, 0.58)],
	"vinegar_kvass": [Color(0.72, 0.76, 0.66), Color(0.90, 0.90, 0.86)],
	"empty_bottle": [Color(0.74, 0.78, 0.72), Color(0.90, 0.90, 0.86)],
	"berry_juice": [Color(0.46, 0.12, 0.20), Color(0.94, 0.86, 0.82)],
	"herb_juice": [Color(0.28, 0.44, 0.22), Color(0.90, 0.92, 0.76)],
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

const SACK_IDS: Array[String] = ["rye_seeds", "rye_flour", "fertilizer",
	"crushed_grain", "dried_malt", "smoked_malt"]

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
	elif item_id == "sawmill_log":
		_from_phys_prop(root, item_id)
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
	elif item_id == "canister" or item_id == "engine" \
			or item_id == "boards" or item_id == "fine_boards" or item_id == "wood" \
			or item_id == "milk" or item_id == "honey" or item_id == "cheese" \
			or item_id == "ginger" or item_id == "empty_keg" or item_id == "notebook_page_3" \
			or item_id.begins_with("keg_") or item_id.begins_with("crate_"):
		# Канистра, двигатель, доски, молоко/мёд/сыр/имбирь, кеги, ящики и страница —
		# те же модели, что лежат в мире (PhysProp.build_visual).
		_from_phys_prop(root, item_id)
	else:
		_fallback(root, item_id)

	# Бревно с лесопилки — длинное: в руках показываем его крупнее (1.1 м),
	# чтобы читалось тем же бревном, что лежит в завале, а не щепкой.
	_prepare(root, SAWMILL_LOG_HOLD_SIZE if item_id == "sawmill_log" else TARGET_SIZE)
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
	# Золотая печать ярмарки: медальон-наклейка на этикетке (флаг fair_golden_mark).
	if item_id.begins_with("bottle_kvass_") and PhysProp.has_golden_mark():
		var seal := MeshInstance3D.new()
		seal.name = "GoldSeal"
		var disc := CylinderMesh.new()
		disc.top_radius = 0.017
		disc.bottom_radius = 0.017
		disc.height = 0.006
		disc.radial_segments = 12
		disc.material = _material(Color(0.90, 0.72, 0.28), 0.32, 0.55)
		seal.mesh = disc
		seal.position = Vector3(0.0, 0.105, 0.0525)
		seal.rotation = Vector3(PI * 0.5, 0.0, 0.0)
		seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bottle.add_child(seal)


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


## Перебродивший квас: клёпаная деревянная кадка. Бок — точёный профиль с
## плавной волной клёпок (под обручами и у венца волна сходит на нет), венец
## округлён, изнанка гладкая. Два железных обруча с заклёпками, ушки-петли и
## дужка-проволока с точёной деревянной рукоятью — как у ведра (_bucket).
## На SloshPivot — янтарная жидкость и шапка пены с пузырями: плещутся вместе.
static func _bucket_kvass(root: Node3D, fill: Color) -> void:
	var wood := Color(0.55, 0.35, 0.17)
	var iron := Color(0.56, 0.58, 0.60)
	var foam := Color(0.96, 0.89, 0.70)
	var segments := 40
	var staves := 8
	# Профиль стенки: дно -> клёпаный бок -> округлый венец -> гладкая изнанка -> дно внутри.
	var profile: Array = [
		Vector2(0.0000, -0.1150), Vector2(0.0600, -0.1150), Vector2(0.0930, -0.1150),
		Vector2(0.1012, -0.1136), Vector2(0.1052, -0.1090), Vector2(0.1072, -0.1020),
		Vector2(0.1086, -0.0900), Vector2(0.1097, -0.0830), Vector2(0.1106, -0.0700),
		Vector2(0.1116, -0.0570), Vector2(0.1132, -0.0480), Vector2(0.1148, -0.0200),
		Vector2(0.1198, 0.0300), Vector2(0.1218, 0.0480), Vector2(0.1226, 0.0600),
		Vector2(0.1232, 0.0730), Vector2(0.1242, 0.0820), Vector2(0.1268, 0.0960),
		Vector2(0.1290, 0.1090), Vector2(0.1302, 0.1152), Vector2(0.1296, 0.1196),
		Vector2(0.1260, 0.1222), Vector2(0.1224, 0.1196), Vector2(0.1216, 0.1152),
		Vector2(0.1204, 0.1060), Vector2(0.1180, 0.0800), Vector2(0.1146, 0.0400),
		Vector2(0.1086, -0.0200), Vector2(0.1020, -0.0800), Vector2(0.0970, -0.0990),
		Vector2(0.0880, -0.0960), Vector2(0.0600, -0.0945), Vector2(0.0000, -0.0945),
	]
	# Волна клёпок гаснет под обручами (y = -0.070 и +0.060) и у венца.
	var weights: Array = [
		0.0, 0.0, 0.0, 0.0, 0.0, 0.25, 0.12, 0.0, 0.0, 0.0, 0.55, 1.0,
		1.0, 0.0, 0.0, 0.0, 0.55, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0,
		0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
	]
	var wood_tool := SurfaceTool.new()
	wood_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_fluted_lathe(wood_tool, profile, segments, 0.0, staves, 0.035, weights)
	var wall := _mesh_node(wood_tool, _material(wood, 0.8))
	wall.name = "BucketWall"
	root.add_child(wall)

	var outer: Array = profile.slice(0, 20)
	var wall_at := func(y: float) -> float:
		for i in outer.size() - 1:
			var a: Vector2 = outer[i]
			var b: Vector2 = outer[i + 1]
			if b.y > a.y and y >= a.y and y <= b.y:
				return lerpf(a.x, b.x, (y - a.y) / (b.y - a.y))
		return float((outer[outer.size() - 1] as Vector2).x)

	# Железо одной деталью: обручи с округлыми рёбрами, заклёпки, ушки и дужка.
	var iron_tool := SurfaceTool.new()
	iron_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hoop_ys: Array[float] = [-0.070, 0.060]
	for hoop_y in hoop_ys:
		var half_h := 0.0145
		var r_lo: float = wall_at.call(hoop_y - half_h)
		var r_hi: float = wall_at.call(hoop_y + half_h)
		# [смещение по высоте, толщина наружу] — лента обруча с округлыми рёбрами.
		var band: Array = [
			Vector2(-half_h, -0.0015), Vector2(-half_h, 0.0052),
			Vector2(-0.0105, 0.0076), Vector2(-0.0040, 0.0083),
			Vector2(0.0040, 0.0083), Vector2(0.0105, 0.0076),
			Vector2(half_h, 0.0052), Vector2(half_h, -0.0015),
		]
		var hoop: Array = []
		for pt: Vector2 in band:
			var base_r := lerpf(r_lo, r_hi, (pt.x + half_h) / (2.0 * half_h))
			hoop.append(Vector2(base_r + pt.y, hoop_y + pt.x))
		_add_lathe(iron_tool, hoop, segments, 0.0)
		# Заклёпки: маленькие куполки, вжатые в ленту обруча.
		var r_face: float = float(wall_at.call(hoop_y)) + 0.0072
		for deg: float in [26.0, 58.0, -26.0, -58.0, 180.0, 122.0, -122.0]:
			var a := deg_to_rad(deg)
			var dir := Vector3(sin(a), 0.0, cos(a))
			var basis := Basis(Quaternion(Vector3.UP, dir))
			_add_lathe(iron_tool, [Vector2(0.0050, -0.0014), Vector2(0.0045, 0.0012),
				Vector2(0.0028, 0.0030), Vector2(0.0, 0.0038)], 8, 0.0, basis,
				dir * r_face + Vector3(0.0, hoop_y, 0.0))

	# Ушки-петли на стенке у венца: бобышка, кольцо-петля и продетая сквозь неё дужка.
	var ear_y := 0.1060
	var slope: float = (float(wall_at.call(ear_y)) - float(wall_at.call(ear_y - 0.020))) / 0.020
	var tilt := atan(slope)
	var crest: float = float(wall_at.call(ear_y)) - 0.0015
	for side: float in [-1.0, 1.0]:
		var ear_basis := Basis(Vector3(0.0, 0.0, 1.0), -side * (PI * 0.5 + tilt))
		var axis := ear_basis * Vector3.UP
		var base := Vector3(side * crest, ear_y, 0.0) + axis * 0.0002
		_add_lathe(iron_tool, [Vector2(0.0, 0.0), Vector2(0.0126, 0.0),
			Vector2(0.0130, 0.0060), Vector2(0.0, 0.0072)], 12, 0.0, ear_basis, base)
		_add_lathe(iron_tool, _ring_profile(0.0132, 0.0029, 0.0, 8), 12, 0.0, ear_basis,
			base + axis * 0.0072, true)
	var pivot_at := Vector2(crest + 0.0074 * cos(tilt), ear_y - 0.0074 * sin(tilt))
	var apex_y := 0.172
	var rise := apex_y - pivot_at.y
	var radius := (pivot_at.x * pivot_at.x + rise * rise) / (2.0 * rise)
	var half_angle := asin(pivot_at.x / radius)
	var arc: Array = []
	for k in 25:
		var angle := -half_angle + 2.0 * half_angle * float(k) / 24.0
		arc.append(Vector3(radius * sin(angle), apex_y - radius + radius * cos(angle), 0.0))
	_add_tube(iron_tool, arc, 0.0055, 10)
	var metal := _mesh_node(iron_tool, _material(iron, 0.38, 0.65))
	metal.name = "BucketMetal"
	root.add_child(metal)

	# Точёная деревянная рукоять на дужке (сквозь неё проходит проволока).
	var grip_tool := SurfaceTool.new()
	grip_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lathe(grip_tool, [Vector2(0.0052, -0.0420), Vector2(0.0106, -0.0415),
		Vector2(0.0134, -0.0390), Vector2(0.0148, -0.0330), Vector2(0.0158, -0.0180),
		Vector2(0.0165, 0.0), Vector2(0.0158, 0.0180), Vector2(0.0148, 0.0330),
		Vector2(0.0134, 0.0390), Vector2(0.0106, 0.0415), Vector2(0.0052, 0.0420)],
		20, 0.0, Basis(Vector3(0.0, 0.0, 1.0), PI * 0.5), Vector3(0.0, apex_y, 0.0))
	var grip := _mesh_node(grip_tool, _material(wood.lightened(0.14), 0.7))
	grip.name = "BucketGrip"
	root.add_child(grip)

	# Жидкость и пена на общем пивоте: HeldItemAnchor наклоняет его пружиной.
	var pivot := Node3D.new()
	pivot.name = SLOSH_NODE_NAME
	pivot.position = Vector3(0.0, 0.086, 0.0)
	pivot.add_to_group(SLOSH_GROUP)
	root.add_child(pivot)
	var liquid_tool := SurfaceTool.new()
	liquid_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lathe(liquid_tool, [Vector2(0.1140, -0.0100), Vector2(0.1140, -0.0015),
		Vector2(0.1120, 0.0002), Vector2(0.0, 0.0008)], 32, 0.0)
	var surface := _mesh_node(liquid_tool, _liquid_material(fill))
	surface.name = "WaterSurface"
	pivot.add_child(surface)

	# Шапка пены: пологая подушка на жидкости и пузыри, вжатые в неё.
	var foam_profile: Array = [
		Vector2(0.0930, 0.0005), Vector2(0.0980, 0.0024), Vector2(0.0995, 0.0056),
		Vector2(0.0970, 0.0090), Vector2(0.0880, 0.0118), Vector2(0.0700, 0.0138),
		Vector2(0.0450, 0.0152), Vector2(0.0200, 0.0160), Vector2(0.0, 0.0163),
	]
	var foam_y := func(r: float) -> float:
		for i in range(2, foam_profile.size() - 1):
			var a: Vector2 = foam_profile[i]
			var b: Vector2 = foam_profile[i + 1]
			if r >= b.x and r <= a.x:
				return lerpf(a.y, b.y, (a.x - r) / maxf(a.x - b.x, 0.00001))
		return float((foam_profile[foam_profile.size() - 1] as Vector2).y)
	var foam_tool := SurfaceTool.new()
	foam_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lathe(foam_tool, foam_profile, 36, 0.0)
	var bubble_tool := SurfaceTool.new()
	bubble_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for spec: Vector3 in [
		Vector3(0.000, 0.008, 0.026), Vector3(0.048, -0.022, 0.022),
		Vector3(-0.044, 0.028, 0.021), Vector3(-0.020, -0.050, 0.022),
		Vector3(0.040, 0.048, 0.019), Vector3(-0.060, -0.014, 0.016),
		Vector3(0.012, 0.062, 0.015), Vector3(0.070, 0.018, 0.012),
	]:
		var dist := Vector2(spec.x, spec.y).length()
		var y: float = float(foam_y.call(minf(dist, 0.0965))) + spec.z * 0.35
		_add_ellipsoid(bubble_tool, Vector3(spec.x, y, spec.y),
			Vector3(spec.z, spec.z * 0.82, spec.z), 12, 5)
	var foam_node := _mesh_node(foam_tool, _material(foam, 0.95))
	foam_node.name = "KvassFoam"
	pivot.add_child(foam_node)
	var bubble_node := _mesh_node(bubble_tool, _material(foam.lightened(0.07), 0.85))
	bubble_node.name = "KvassFoamBubbles"
	pivot.add_child(bubble_node)


## Зерно ржи: сноп из девяти изогнутых стеблей, стянутых бечёвкой. На каждом
## стебле — колос из плюснутых зёрен в два ряда и длинные ости; колосья
## расходятся веером, центральный выше остальных.
static func _rye_sheaf(root: Node3D) -> void:
	var straw := Color(0.80, 0.64, 0.28)
	var grain := Color(0.93, 0.71, 0.24)
	var grain_light := Color(0.96, 0.78, 0.31)
	var awn := Color(0.98, 0.85, 0.48)
	var twine := Color(0.45, 0.30, 0.16)
	var stems := SurfaceTool.new()
	stems.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grains := SurfaceTool.new()
	grains.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grains_light := SurfaceTool.new()
	grains_light.begin(Mesh.PRIMITIVE_TRIANGLES)
	var awns := SurfaceTool.new()
	awns.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ties := SurfaceTool.new()
	ties.begin(Mesh.PRIMITIVE_TRIANGLES)

	var waist_y := 0.092
	for i in 9:
		var is_center := i == 0
		var angle := 0.0
		if not is_center:
			angle = TAU * float(i - 1) / 8.0
		var side := Vector3(sin(angle), 0.0, cos(angle))
		var foot_r := 0.022 if is_center else 0.026 + 0.004 * float(i % 2)
		var neck_r := 0.009 if is_center else 0.013
		var head_r := 0.0 if is_center else 0.046 + 0.014 * float((i * 3) % 4) / 3.0
		var head_y := 0.232 if is_center else 0.196 + 0.022 * float(i % 3)
		var foot := side * foot_r
		var neck := Vector3(side.x * neck_r, waist_y, side.z * neck_r)
		var head := Vector3(side.x * head_r, head_y, side.z * head_r)
		# Стебель: плавная дуга ступня -> перевязь -> основание колоса.
		var stalk: Array = [
			foot,
			foot.lerp(neck, 0.5) + side * 0.004 + Vector3(0.0, 0.004, 0.0),
			neck,
			neck.lerp(head, 0.38) + side * 0.008,
			neck.lerp(head, 0.72) + side * 0.003,
			head,
		]
		_add_tube(stems, stalk, 0.0034, 7)

		# Колос: два ряда зёрен вдоль оси, к концу мельче.
		var axis := (head - neck).normalized()
		var across := axis.cross(side).normalized()
		var ear_len := 0.064 if is_center else 0.058
		var pairs := 6
		for k in pairs:
			var t := 0.18 + 0.135 * float(k)
			var center := head + axis * (ear_len * t)
			var taper := 1.0 - 0.30 * float(k) / float(pairs - 1)
			for dir: float in [-1.0, 1.0]:
				var grain_dir := (axis * 0.86 + across * dir * 0.50).normalized()
				var at := center + across * dir * 0.0062 * taper + axis * 0.004 * taper
				var basis := Basis(Quaternion(Vector3.UP, grain_dir))
				var radii := Vector3(0.0062, 0.0128, 0.0056) * taper
				var light := (i + k + (1 if dir > 0.0 else 0)) % 2 == 0
				_add_ellipsoid(grains_light if light else grains, at, radii, 8, 4, basis)
				if k % 2 == 0:
					var base_tip := at + grain_dir * 0.0105
					var awn_dir := (axis * 0.80 + across * dir * 0.34 + grain_dir * 0.28).normalized()
					var awn_len := 0.046 + 0.010 * float((k + i) % 2)
					var mid := base_tip + awn_dir * (awn_len * 0.55)
					var tip := mid + (awn_dir + across * dir * 0.12 + Vector3(0.0, 0.06, 0.0)).normalized() \
						* (awn_len * 0.45)
					_add_tube(awns, [base_tip, mid, tip], 0.0011, 4)
		# Верхняя ость колоса.
		var tip_base := head + axis * (ear_len * 0.94)
		_add_tube(awns, [tip_base, tip_base + (axis + across * 0.10).normalized() * 0.024,
			tip_base + (axis + across * 0.22).normalized() * 0.046], 0.0011, 4)

	# Бечёвка: два витка вокруг перевязи, узел и два свисающих хвостика.
	_add_lathe(ties, _ring_profile(0.0186, 0.0036, waist_y - 0.0060, 8), 20, 0.0,
		Basis.IDENTITY, Vector3.ZERO, true)
	_add_lathe(ties, _ring_profile(0.0192, 0.0034, waist_y + 0.0036, 8), 20, 0.0,
		Basis.IDENTITY, Vector3.ZERO, true)
	_add_ellipsoid(ties, Vector3(0.002, waist_y - 0.002, 0.0225),
		Vector3(0.0078, 0.0088, 0.0068), 10, 5)
	for dir: float in [-1.0, 1.0]:
		_add_tube(ties, [
			Vector3(0.002 + dir * 0.002, waist_y - 0.006, 0.0235),
			Vector3(dir * 0.010, waist_y - 0.022, 0.0290),
			Vector3(dir * 0.017, waist_y - 0.044, 0.0300),
			Vector3(dir * 0.019, waist_y - 0.062, 0.0270),
		], 0.0028, 6)

	var stem_node := _mesh_node(stems, _material(straw, 0.9))
	stem_node.name = "SheafStems"
	root.add_child(stem_node)
	var grain_node := _mesh_node(grains, _material(grain, 0.75))
	grain_node.name = "SheafGrains"
	root.add_child(grain_node)
	var light_node := _mesh_node(grains_light, _material(grain_light, 0.75))
	light_node.name = "SheafGrainsLight"
	root.add_child(light_node)
	var awn_node := _mesh_node(awns, _material(awn, 0.8))
	awn_node.name = "SheafAwns"
	root.add_child(awn_node)
	var tie_node := _mesh_node(ties, _material(twine, 0.95))
	tie_node.name = "SheafTwine"
	root.add_child(tie_node)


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


## Мешок (семена/мука/удобрение): пузатое льняное тело с мягкими заломами,
## перехваченная бечёвкой горловина с отворотом и горка содержимого сверху.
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
		"crushed_grain":
			bag = Color(0.84, 0.76, 0.58)
			band = Color(0.60, 0.50, 0.34)
			fill = Color(0.80, 0.68, 0.42)
		"dried_malt":
			bag = Color(0.74, 0.62, 0.44)
			band = Color(0.50, 0.38, 0.24)
			fill = Color(0.64, 0.46, 0.24)
		"smoked_malt":
			bag = Color(0.52, 0.42, 0.32)
			band = Color(0.34, 0.26, 0.20)
			fill = Color(0.42, 0.30, 0.20)
	# Тело: дно -> пузо -> перехват -> отворот -> горловина внутрь (замкнутый профиль).
	var body: Array = [
		Vector2(0.0000, 0.0000), Vector2(0.0400, 0.0020), Vector2(0.0740, 0.0110),
		Vector2(0.0950, 0.0290), Vector2(0.1030, 0.0560), Vector2(0.1030, 0.0820),
		Vector2(0.0950, 0.1080), Vector2(0.0790, 0.1300), Vector2(0.0620, 0.1470),
		Vector2(0.0510, 0.1580), Vector2(0.0470, 0.1660), Vector2(0.0520, 0.1760),
		Vector2(0.0640, 0.1870), Vector2(0.0700, 0.1960), Vector2(0.0680, 0.2030),
		Vector2(0.0620, 0.2060), Vector2(0.0550, 0.2030), Vector2(0.0500, 0.1960),
		Vector2(0.0450, 0.1880), Vector2(0.0000, 0.1860),
	]
	var bag_tool := SurfaceTool.new()
	bag_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lathe(bag_tool, body, 28, 0.0)
	var bag_node := _mesh_node(bag_tool, _material(bag, 0.95))
	bag_node.name = "SackBody"
	root.add_child(bag_node)

	# Горка содержимого.
	var mound_profile: Array = [
		Vector2(0.0480, 0.1880), Vector2(0.0460, 0.1960), Vector2(0.0400, 0.2040),
		Vector2(0.0280, 0.2100), Vector2(0.0140, 0.2130), Vector2(0.0000, 0.2140),
	]
	var fill_tool := SurfaceTool.new()
	fill_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lathe(fill_tool, mound_profile, 24, 0.0)
	var mound_y := func(r: float) -> float:
		for i in mound_profile.size() - 1:
			var a: Vector2 = mound_profile[i]
			var b: Vector2 = mound_profile[i + 1]
			if r <= a.x and r >= b.x:
				return lerpf(a.y, b.y, (a.x - r) / maxf(a.x - b.x, 0.00001))
		return float((mound_profile[mound_profile.size() - 1] as Vector2).y)
	if item_id != "rye_flour":
		# Крупинки/гранулы на горке: у семян и удобрения содержимое зернистое.
		for k in 9:
			var ang := TAU * float(k) * 0.618 + 0.4
			var rad := 0.006 + 0.030 * float((k * 7) % 9) / 9.0
			var size := 0.0058 - 0.0014 * float(k % 3) / 2.0
			var y: float = float(mound_y.call(rad)) + size * 0.35
			_add_ellipsoid(fill_tool, Vector3(sin(ang) * rad, y, cos(ang) * rad),
				Vector3(size, size * 0.75, size), 8, 4)
	var fill_node := _mesh_node(fill_tool, _material(fill, 0.95))
	fill_node.name = "SackFill"
	root.add_child(fill_node)

	# Бечёвка: два витка на перехвате, узел и два хвостика по пузу.
	var tie_tool := SurfaceTool.new()
	tie_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lathe(tie_tool, _ring_profile(0.0500, 0.0042, 0.1630, 8), 18, 0.0,
		Basis.IDENTITY, Vector3.ZERO, true)
	_add_lathe(tie_tool, _ring_profile(0.0500, 0.0038, 0.1705, 8), 18, 0.0,
		Basis.IDENTITY, Vector3.ZERO, true)
	_add_ellipsoid(tie_tool, Vector3(0.004, 0.1640, 0.0530), Vector3(0.0080, 0.0090, 0.0070), 10, 5)
	for dir: float in [-1.0, 1.0]:
		_add_tube(tie_tool, [
			Vector3(0.004 + dir * 0.002, 0.1620, 0.0550),
			Vector3(dir * 0.012, 0.1400, 0.0720),
			Vector3(dir * 0.019, 0.1120, 0.0920),
			Vector3(dir * 0.021, 0.0860, 0.1015),
			Vector3(dir * 0.019, 0.0660, 0.1045),
		], 0.0028, 6)
	var tie_node := _mesh_node(tie_tool, _material(band, 0.95))
	tie_node.name = "SackTwine"
	root.add_child(tie_node)

	if item_id == "rye_flour":
		# Заплатка на пузе мучного мешка — сразу отличает его от семян.
		var patch_tool := SurfaceTool.new()
		patch_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var dir := Vector3(sin(-0.62), 0.0, cos(-0.62))
		var patch_basis := Basis(Vector3.UP, atan2(dir.x, dir.z))
		_add_superellipsoid(patch_tool, dir * 0.1000 + Vector3(0.0, 0.0720, 0.0),
			Vector3(0.0240, 0.0280, 0.0048), patch_basis, 0.42, 0.42, 16, 5)
		var patch_node := _mesh_node(patch_tool, _material(band.lightened(0.10), 0.95))
		patch_node.name = "SackPatch"
		root.add_child(patch_node)


## Сухари: горка ломтиков с румяной коркой и светлым срезом на обоих торцах.
## Ломтики — скруглённые «подушечки», а не бруски; срезы чуть выступают из корки.
static func _rusks(root: Node3D) -> void:
	var crust := Color(0.55, 0.30, 0.12)
	var crust_light := Color(0.67, 0.41, 0.18)
	var crumb := Color(0.88, 0.72, 0.48)
	var crust_tool := SurfaceTool.new()
	crust_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var light_tool := SurfaceTool.new()
	light_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crumb_tool := SurfaceTool.new()
	crumb_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [центр, поворот (градусы), полуразмеры ломтика].
	var pieces := [
		[Vector3(-0.050, 0.034, 0.008), Vector3(4.0, 18.0, -8.0), Vector3(0.052, 0.032, 0.038)],
		[Vector3(0.048, 0.033, -0.012), Vector3(-3.0, -28.0, 6.0), Vector3(0.050, 0.031, 0.039)],
		[Vector3(0.004, 0.046, 0.074), Vector3(62.0, 14.0, 6.0), Vector3(0.048, 0.030, 0.036)],
		[Vector3(0.002, 0.102, 0.004), Vector3(12.0, 64.0, 10.0), Vector3(0.050, 0.030, 0.037)],
	]
	for idx in pieces.size():
		var entry: Array = pieces[idx]
		var at: Vector3 = entry[0]
		var deg: Vector3 = entry[1]
		var half: Vector3 = entry[2]
		var basis := Basis.from_euler(Vector3(deg_to_rad(deg.x), deg_to_rad(deg.y), deg_to_rad(deg.z)))
		_add_superellipsoid(crust_tool if idx % 2 == 0 else light_tool, at, half,
			basis, 0.34, 0.34, 16, 8)
		for side: float in [-1.0, 1.0]:
			var face_at := at + basis * Vector3(side * (half.x - 0.0045), 0.0, 0.0)
			_add_superellipsoid(crumb_tool, face_at,
				Vector3(0.0060, half.y * 0.80, half.z * 0.80), basis, 0.45, 0.45, 16, 5)
	var crust_node := _mesh_node(crust_tool, _material(crust, 0.9))
	crust_node.name = "RusksCrust"
	root.add_child(crust_node)
	var light_node := _mesh_node(light_tool, _material(crust_light, 0.9))
	light_node.name = "RusksCrustLight"
	root.add_child(light_node)
	var crumb_node := _mesh_node(crumb_tool, _material(crumb, 0.88))
	crumb_node.name = "RusksCrumb"
	root.add_child(crumb_node)


## Дрова: три полена пирамидкой (два внизу, одно сверху) с шероховатой корой,
## светлыми торцами с годовыми кольцами и сучками на внешней стороне.
static func _logs(root: Node3D) -> void:
	var bark := Color(0.44, 0.28, 0.15)
	var bark_light := Color(0.52, 0.34, 0.19)
	var cut := Color(0.82, 0.66, 0.42)
	var bark_tool := SurfaceTool.new()
	bark_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var light_tool := SurfaceTool.new()
	light_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cut_tool := SurfaceTool.new()
	cut_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [центр, полу-длина, рыскание, крен вокруг оси, x сучка, угол сучка (от верха к +Z)].
	var specs := [
		[Vector3(0.0, 0.0450, -0.046), 0.125, 2.5, -6.0, -0.058, 310.0],
		[Vector3(0.0, 0.0450, 0.046), 0.118, -3.0, 7.0, 0.052, 50.0],
		[Vector3(0.0, 0.1200, 0.0), 0.113, 1.5, 4.0, -0.030, 35.0],
	]
	# Оси полена: локальный Y — вдоль бревна (мировой X), локальный X — вверх,
	# локальный Z — вперёд (+Z); угол сучка/чёрточки меряется от верха к +Z.
	var axis_basis := Basis(Vector3.BACK, PI * 0.5)
	for spec in specs:
		var at: Vector3 = spec[0]
		var half: float = spec[1]
		var roll := deg_to_rad(float(spec[3]))
		var basis := Basis(Vector3.UP, deg_to_rad(float(spec[2]))) * Basis(Vector3.RIGHT, roll) * axis_basis
		# Кора: цилиндр с мягкой продольной волной, к торцам волна сходит на нет.
		var log_profile: Array = [
			Vector2(0.0430, -half), Vector2(0.0448, -half + 0.010), Vector2(0.0452, 0.0),
			Vector2(0.0448, half - 0.010), Vector2(0.0430, half),
		]
		_add_fluted_lathe(bark_tool, log_profile, 26, 0.0, 7, 0.05,
			[0.0, 0.7, 1.0, 0.7, 0.0], basis, at)
		# Торцы: слегка выступающий светлый срез с кольцом-канавкой.
		var face_profile: Array = [
			Vector2(0.0438, -0.0025), Vector2(0.0438, 0.0004), Vector2(0.0420, 0.0016),
			Vector2(0.0260, 0.0016), Vector2(0.0246, 0.0004), Vector2(0.0232, 0.0016),
			Vector2(0.0000, 0.0016),
		]
		_add_lathe(cut_tool, face_profile, 18, 0.0, basis, at + basis * Vector3(0.0, half, 0.0))
		_add_lathe(cut_tool, face_profile, 18, 0.0, basis * Basis(Vector3.RIGHT, PI),
			at - basis * Vector3(0.0, half, 0.0))
		# Сук: короткий отросток с корой и срезом, вжатый в бок полена.
		var stub_angle := deg_to_rad(float(spec[5])) - roll
		var stub_dir := Vector3(cos(stub_angle), 0.0, sin(stub_angle))
		var stub_basis := basis * Basis(Quaternion(Vector3.UP, stub_dir))
		var stub_at := at + basis * (Vector3(0.0, float(spec[4]), 0.0) + stub_dir * 0.0400)
		_add_lathe(light_tool, [Vector2(0.0120, -0.0140), Vector2(0.0132, -0.0040),
			Vector2(0.0124, 0.0036), Vector2(0.0106, 0.0068)], 12, 0.0, stub_basis, stub_at)
		_add_lathe(cut_tool, [Vector2(0.0108, 0.0048), Vector2(0.0108, 0.0076),
			Vector2(0.0092, 0.0092), Vector2(0.0000, 0.0096)], 12, 0.0, stub_basis, stub_at)
	var bark_node := _mesh_node(bark_tool, _material(bark, 0.9))
	bark_node.name = "LogsBark"
	root.add_child(bark_node)
	var light_node := _mesh_node(light_tool, _material(bark_light, 0.9))
	light_node.name = "LogsBarkLight"
	root.add_child(light_node)
	var cut_node := _mesh_node(cut_tool, _material(cut, 0.9))
	cut_node.name = "LogsCut"
	root.add_child(cut_node)


## Модели, которые уже есть в мире (PhysProp): руки не должны выглядеть иначе.
static func _from_phys_prop(root: Node3D, item_id: String) -> void:
	var visual := PhysProp.build_visual(item_id)
	visual.name = "Prop"
	root.add_child(visual)


## Лесные ягоды: плетёное лукошко с волнистыми прутьями и тёмным ободом,
## горка спелых ягод (кольца + верхушка) и два листа, воткнутых в горку.
static func _berries(root: Node3D) -> void:
	var basket := Color(0.66, 0.50, 0.28)
	var basket_dark := Color(0.50, 0.36, 0.19)
	var berry := Color(0.55, 0.10, 0.18)
	var berry_light := Color(0.66, 0.14, 0.22)
	var leaf := Color(0.34, 0.50, 0.22)
	# Лукошко: стенка с горизонтальными валиками прутьев, округлый венец, изнанка.
	var basket_profile: Array = [
		Vector2(0.0000, 0.0000), Vector2(0.0360, 0.0000), Vector2(0.0500, 0.0030),
		Vector2(0.0580, 0.0075), Vector2(0.0650, 0.0105), Vector2(0.0630, 0.0155),
		Vector2(0.0710, 0.0185), Vector2(0.0690, 0.0235), Vector2(0.0770, 0.0265),
		Vector2(0.0750, 0.0315), Vector2(0.0830, 0.0345), Vector2(0.0810, 0.0395),
		Vector2(0.0890, 0.0425), Vector2(0.0870, 0.0475), Vector2(0.0940, 0.0510),
		Vector2(0.0970, 0.0570), Vector2(0.0990, 0.0640), Vector2(0.1000, 0.0710),
		Vector2(0.0990, 0.0760), Vector2(0.0950, 0.0785), Vector2(0.0910, 0.0765),
		Vector2(0.0900, 0.0720), Vector2(0.0870, 0.0560), Vector2(0.0780, 0.0360),
		Vector2(0.0640, 0.0180), Vector2(0.0000, 0.0140),
	]
	var basket_tool := SurfaceTool.new()
	basket_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lathe(basket_tool, basket_profile, 28, 0.0)
	var basket_node := _mesh_node(basket_tool, _material(basket, 0.95))
	basket_node.name = "BasketBody"
	root.add_child(basket_node)
	var rim_tool := SurfaceTool.new()
	rim_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lathe(rim_tool, _ring_profile(0.0955, 0.0052, 0.0748, 8), 24, 0.0,
		Basis.IDENTITY, Vector3.ZERO, true)
	var rim_node := _mesh_node(rim_tool, _material(basket_dark, 0.95))
	rim_node.name = "BasketRim"
	root.add_child(rim_node)

	# Ягоды: внешнее кольцо по краю, кольцо поменьше и верхушка.
	var berries_tool := SurfaceTool.new()
	berries_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var light_tool := SurfaceTool.new()
	light_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx := 0
	for ring in [[0.056, 0.086, 8, 0.0235], [0.029, 0.100, 5, 0.0225], [0.0, 0.112, 1, 0.0230]]:
		var ring_r: float = ring[0]
		var ring_y: float = ring[1]
		var count: int = ring[2]
		var size: float = ring[3]
		for k in count:
			var ang := TAU * float(k) / float(count) + 0.35 * float(idx % 3)
			var rad := ring_r + 0.003 * float((idx * 5) % 3 - 1)
			var r := size * (0.90 + 0.16 * float((idx * 7) % 4) / 3.0)
			var at := Vector3(sin(ang) * rad, ring_y + 0.004 * float(idx % 2), cos(ang) * rad)
			_add_ellipsoid(light_tool if idx % 3 == 0 else berries_tool, at,
				Vector3(r, r * 0.94, r), 12, 6)
			idx += 1
	# Пара ягод у края поверх кольца.
	_add_ellipsoid(berries_tool, Vector3(0.060, 0.098, 0.030), Vector3(0.0225, 0.0210, 0.0225), 12, 6)
	_add_ellipsoid(light_tool, Vector3(-0.052, 0.094, 0.044), Vector3(0.0210, 0.0200, 0.0210), 12, 6)
	# Листья: сидят прямо на верхних ягодах, один конец утоплен в горку.
	var leaf_tool := SurfaceTool.new()
	leaf_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_ellipsoid(leaf_tool, Vector3(0.006, 0.128, 0.002), Vector3(0.032, 0.0045, 0.016), 14, 5,
		Basis.from_euler(Vector3(deg_to_rad(16.0), deg_to_rad(-30.0), deg_to_rad(20.0))))
	_add_ellipsoid(leaf_tool, Vector3(0.064, 0.114, 0.034), Vector3(0.030, 0.0042, 0.015), 14, 5,
		Basis.from_euler(Vector3(deg_to_rad(-14.0), deg_to_rad(55.0), deg_to_rad(-24.0))))
	var berries_node := _mesh_node(berries_tool, _material(berry, 0.35))
	berries_node.name = "BerriesDark"
	root.add_child(berries_node)
	var light_node := _mesh_node(light_tool, _material(berry_light, 0.35))
	light_node.name = "BerriesLight"
	root.add_child(light_node)
	var leaf_node := _mesh_node(leaf_tool, _material(leaf, 0.8))
	leaf_node.name = "BerryLeaves"
	root.add_child(leaf_node)
	_merge_by_material(root)


## Лесные грибы: три боровика с толстыми ножками и губчатым низом шляпок.
static func _mushrooms(root: Node3D) -> void:
	var stem := Color(0.90, 0.85, 0.72)
	var cap := Color(0.55, 0.36, 0.20)
	_mushroom(root, Vector3(-0.035, 0.0, 0.012), 0.085, 0.066, stem, cap)
	_mushroom(root, Vector3(0.072, 0.0, -0.030), 0.050, 0.046, stem, cap.darkened(0.10))
	_mushroom(root, Vector3(0.012, 0.0, 0.066), 0.036, 0.032, stem, cap)
	_merge_by_material(root)


## Один боровик: точёная ножка (утолщение у земли, тонкая шейка) и шляпка с
## выпуклым верхом, подвернутым краем и светлой губкой снизу.
static func _mushroom(root: Node3D, at: Vector3, height: float, cap_radius: float,
		stem: Color, cap: Color) -> void:
	var stem_tool := SurfaceTool.new()
	stem_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := cap_radius * 0.36
	var foot := minf(0.010, height * 0.12)
	_add_lathe(stem_tool, [Vector2(0.0, 0.0), Vector2(r * 0.92, 0.0),
		Vector2(r * 1.16, foot), Vector2(r * 1.10, height * 0.22),
		Vector2(r * 0.88, height * 0.55), Vector2(r * 0.82, height * 0.82),
		Vector2(r * 0.92, height * 0.96), Vector2(r * 1.04, height * 1.04),
		Vector2(0.0, height * 1.05)], 16, 0.0, Basis.IDENTITY, at)
	var stem_node := _mesh_node(stem_tool, _material(stem, 0.92))
	stem_node.name = "MushroomStem"
	root.add_child(stem_node)

	var c := cap_radius
	var cap_y := height
	var cap_tool := SurfaceTool.new()
	cap_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lathe(cap_tool, [Vector2(c * 1.00, cap_y - c * 0.16), Vector2(c * 1.02, cap_y + c * 0.02),
		Vector2(c * 0.96, cap_y + c * 0.20), Vector2(c * 0.80, cap_y + c * 0.40),
		Vector2(c * 0.56, cap_y + c * 0.56), Vector2(c * 0.30, cap_y + c * 0.64),
		Vector2(0.0, cap_y + c * 0.67)], 24, 0.0, Basis.IDENTITY, at)
	var cap_node := _mesh_node(cap_tool, _material(cap, 0.75))
	cap_node.name = "MushroomCap"
	root.add_child(cap_node)

	var sponge_tool := SurfaceTool.new()
	sponge_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lathe(sponge_tool, [Vector2(0.0, cap_y + c * 0.02), Vector2(c * 0.30, cap_y - c * 0.02),
		Vector2(c * 0.55, cap_y - c * 0.07), Vector2(c * 0.80, cap_y - c * 0.11),
		Vector2(c * 0.96, cap_y - c * 0.14), Vector2(c * 1.005, cap_y - c * 0.155)],
		24, 0.0, Basis.IDENTITY, at)
	var sponge_node := _mesh_node(sponge_tool, _material(stem.darkened(0.12), 0.95))
	sponge_node.name = "MushroomSponge"
	root.add_child(sponge_node)


## Пучок трав: семь стеблей, перехваченных бечёвкой у основания; вдоль стеблей
## продолговатые листья, на верхушках части стеблей — светлые соцветия.
static func _herbs(root: Node3D) -> void:
	var stem := Color(0.32, 0.46, 0.20)
	var leaf := Color(0.42, 0.58, 0.24)
	var leaf_dark := Color(0.36, 0.51, 0.21)
	var blossom := Color(0.86, 0.82, 0.64)
	var tie := Color(0.72, 0.60, 0.38)
	var stems := SurfaceTool.new()
	stems.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaves_dark := SurfaceTool.new()
	leaves_dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blossoms := SurfaceTool.new()
	blossoms.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ties := SurfaceTool.new()
	ties.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tie_y := 0.080
	for i in 7:
		var angle := TAU * float(i) / 7.0 + 0.3
		var side := Vector3(sin(angle), 0.0, cos(angle))
		var tangent := Vector3(side.z, 0.0, -side.x)
		var spread := 0.013 + 0.005 * float(i % 3) / 2.0
		var top_y := 0.205 + 0.030 * float((i * 3) % 4) / 3.0
		var top_r := 0.040 + 0.022 * float((i * 2) % 3) / 2.0
		var base := Vector3(side.x * 0.008, 0.0, side.z * 0.008)
		var knot := Vector3(side.x * spread, tie_y, side.z * spread)
		var top := Vector3(side.x * top_r, top_y, side.z * top_r)
		var p1 := knot.lerp(top, 0.33) + side * 0.016
		var p2 := knot.lerp(top, 0.67) + side * 0.016
		_add_tube(stems, [base, knot, p1, p2, top], 0.0034, 6)
		var curve := [knot, p1, p2, top]
		# Листья вдоль стебля: вытянутые, отогнутые наружу-вверх, в шахматном порядке.
		for k in 4:
			var on := _curve_at(curve, 0.28 + 0.22 * float(k))
			var flip := 1.0 if k % 2 == 0 else -1.0
			var dir := (side * 0.82 + Vector3.UP * (0.58 + 0.05 * float(k)) + tangent * 0.36 * flip).normalized()
			var length := 0.026 + 0.006 * float((k + i) % 3) / 2.0
			var width := 0.0072 + 0.0016 * float((k + i) % 2)
			var basis := Basis(Quaternion(Vector3.UP, dir))
			_add_ellipsoid(leaves_dark if (k + i) % 2 == 0 else leaves,
				on + dir * (length * 0.62), Vector3(width, length, 0.0038), 8, 4, basis)
		if i % 2 == 0 or i == 5:
			for blob in [[0.0, 0.008, 0.0090], [0.011, 0.014, 0.0078], [-0.008, 0.013, 0.0074]]:
				var at := top + tangent * float(blob[0]) + Vector3.UP * float(blob[1])
				_add_ellipsoid(blossoms, at, Vector3(float(blob[2]), float(blob[2]) * 0.85,
					float(blob[2])), 10, 5)
	# Перевязь: два витка бечёвки, узел и два хвостика вдоль стеблей.
	_add_lathe(ties, _ring_profile(0.0180, 0.0042, tie_y - 0.0040, 8), 18, 0.0,
		Basis.IDENTITY, Vector3.ZERO, true)
	_add_lathe(ties, _ring_profile(0.0180, 0.0038, tie_y + 0.0040, 8), 18, 0.0,
		Basis.IDENTITY, Vector3.ZERO, true)
	_add_ellipsoid(ties, Vector3(0.002, tie_y, 0.0215), Vector3(0.0075, 0.0085, 0.0065), 10, 5)
	for dir: float in [-1.0, 1.0]:
		_add_tube(ties, [
			Vector3(dir * 0.002, tie_y - 0.005, 0.0230),
			Vector3(dir * 0.008, tie_y - 0.022, 0.0200),
			Vector3(dir * 0.011, tie_y - 0.044, 0.0140),
		], 0.0026, 6)
	var stem_node := _mesh_node(stems, _material(stem, 0.9))
	stem_node.name = "HerbStems"
	root.add_child(stem_node)
	var leaf_node := _mesh_node(leaves, _material(leaf, 0.82))
	leaf_node.name = "HerbLeaves"
	root.add_child(leaf_node)
	var dark_node := _mesh_node(leaves_dark, _material(leaf_dark, 0.82))
	dark_node.name = "HerbLeavesDark"
	root.add_child(dark_node)
	var blossom_node := _mesh_node(blossoms, _material(blossom, 0.85))
	blossom_node.name = "HerbBlossoms"
	root.add_child(blossom_node)
	var tie_node := _mesh_node(ties, _material(tie, 0.9))
	tie_node.name = "HerbTwine"
	root.add_child(tie_node)


## Точка на ломаной из 3D-точек по параметру t (0..1) — для листьев на стебле.
static func _curve_at(points: Array, t: float) -> Vector3:
	var scaled := clampf(t, 0.0, 1.0) * float(points.size() - 1)
	var i := mini(int(scaled), points.size() - 2)
	return (points[i] as Vector3).lerp(points[i + 1], scaled - float(i))


## Дрожжи: баночка с округлыми плечиками и открытым горлышком, бурый бумажный
## пояс с ниткой и горка сыпучих дрожжей с крупинками.
static func _jar(root: Node3D) -> void:
	var glass := Color(0.78, 0.80, 0.76)
	var content := Color(0.84, 0.78, 0.60)
	var content_light := Color(0.90, 0.85, 0.68)
	var paper := Color(0.58, 0.42, 0.24)
	var thread := Color(0.88, 0.84, 0.72)
	var jar_profile: Array = [
		Vector2(0.0000, 0.0000), Vector2(0.0380, 0.0000), Vector2(0.0520, 0.0040),
		Vector2(0.0590, 0.0130), Vector2(0.0615, 0.0300), Vector2(0.0615, 0.0500),
		Vector2(0.0600, 0.0720), Vector2(0.0550, 0.0910), Vector2(0.0480, 0.1050),
		Vector2(0.0445, 0.1140), Vector2(0.0445, 0.1230), Vector2(0.0470, 0.1265),
		Vector2(0.0470, 0.1310), Vector2(0.0440, 0.1345), Vector2(0.0400, 0.1330),
		Vector2(0.0390, 0.1260), Vector2(0.0380, 0.1120), Vector2(0.0360, 0.1000),
		Vector2(0.0000, 0.0980),
	]
	var jar_tool := SurfaceTool.new()
	jar_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lathe(jar_tool, jar_profile, 28, 0.0)
	var jar_node := _mesh_node(jar_tool, _material(glass, 0.22))
	jar_node.name = "JarGlass"
	root.add_child(jar_node)

	# Содержимое: горка в горлышке с крупинками.
	var mound_profile: Array = [
		Vector2(0.0370, 0.1000), Vector2(0.0385, 0.1120), Vector2(0.0395, 0.1230),
		Vector2(0.0385, 0.1310), Vector2(0.0340, 0.1380), Vector2(0.0240, 0.1430),
		Vector2(0.0120, 0.1458), Vector2(0.0000, 0.1465),
	]
	var mound_y := func(r: float) -> float:
		for i in range(3, mound_profile.size() - 1):
			var a: Vector2 = mound_profile[i]
			var b: Vector2 = mound_profile[i + 1]
			if r <= a.x and r >= b.x:
				return lerpf(a.y, b.y, (a.x - r) / maxf(a.x - b.x, 0.00001))
		return float((mound_profile[mound_profile.size() - 1] as Vector2).y)
	var content_tool := SurfaceTool.new()
	content_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lathe(content_tool, mound_profile, 24, 0.0)
	var grain_tool := SurfaceTool.new()
	grain_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 8:
		var ang := TAU * float(k) * 0.618 + 0.5
		var rad := 0.004 + 0.026 * float((k * 5) % 8) / 8.0
		var size := 0.0062 - 0.0016 * float(k % 3) / 2.0
		var y: float = float(mound_y.call(rad)) + size * 0.30
		_add_ellipsoid(grain_tool, Vector3(sin(ang) * rad, y, cos(ang) * rad),
			Vector3(size, size * 0.78, size), 8, 4)
	var content_node := _mesh_node(content_tool, _material(content, 0.95))
	content_node.name = "JarContents"
	root.add_child(content_node)
	var grain_node := _mesh_node(grain_tool, _material(content_light, 0.95))
	grain_node.name = "JarGranules"
	root.add_child(grain_node)

	# Бумажный пояс с ниткой и узелком.
	var band_tool := SurfaceTool.new()
	band_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lathe(band_tool, [Vector2(0.0600, 0.0330), Vector2(0.0642, 0.0340),
		Vector2(0.0648, 0.0380), Vector2(0.0648, 0.0660), Vector2(0.0642, 0.0700),
		Vector2(0.0600, 0.0710)], 28, 0.0)
	var band_node := _mesh_node(band_tool, _material(paper, 0.9))
	band_node.name = "JarBand"
	root.add_child(band_node)
	var thread_tool := SurfaceTool.new()
	thread_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lathe(thread_tool, _ring_profile(0.0652, 0.0024, 0.0520, 6), 24, 0.0,
		Basis.IDENTITY, Vector3.ZERO, true)
	_add_ellipsoid(thread_tool, Vector3(0.004, 0.0515, 0.0680), Vector3(0.0062, 0.0068, 0.0050), 10, 5)
	var thread_node := _mesh_node(thread_tool, _material(thread, 0.92))
	thread_node.name = "JarThread"
	root.add_child(thread_node)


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

## Ставит модель на начало координат (центр дна) и приводит к target_size.
static func _prepare(root: Node3D, target_size: float = TARGET_SIZE) -> void:
	var bounds := _bounds(root)
	var biggest := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	if biggest > 0.0001:
		var factor := target_size / biggest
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


## Вращение профиля с плавной «волнистостью» клёпок: радиус точки профиля i
## умножается на m = 1 - depth*weight[i]*(1 - cos(staves*(a - phase)))/2.
## Нормали — по частным производным, поэтому клёпки читаются округлыми;
## weight гасит волну у обода, дна и под обручами, чтобы стыковаться без зазоров.
static func _add_fluted_lathe(tool: SurfaceTool, profile: Array, segments: int, phase: float,
		staves: int, depth: float, weights: Array, basis: Basis = Basis.IDENTITY,
		origin: Vector3 = Vector3.ZERO, closed: bool = false) -> void:
	var count := profile.size()
	var normal_basis := basis.inverse().transposed()
	var tangents: Array[Vector2] = []
	var slopes: Array[Vector2] = []
	for i in count:
		var prev: Vector2 = profile[(i - 1 + count) % count] if closed else profile[maxi(i - 1, 0)]
		var next: Vector2 = profile[(i + 1) % count] if closed else profile[mini(i + 1, count - 1)]
		var tangent := (next - prev).normalized()
		tangents.append(next - prev)
		slopes.append(Vector2(tangent.y, -tangent.x))
	var edges := count if closed else count - 1
	for i in edges:
		var j := (i + 1) % count
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[j]
		var wp: float = float(weights[i]) if i < weights.size() else 1.0
		var wq: float = float(weights[j]) if j < weights.size() else 1.0
		for s in segments:
			var a0 := phase + TAU * float(s) / float(segments)
			var a1 := phase + TAU * float(s + 1) / float(segments)
			var c0 := _fluted_corner(p, tangents[i], slopes[i], wp, a0, phase, staves, depth, basis, origin, normal_basis)
			var c1 := _fluted_corner(p, tangents[i], slopes[i], wp, a1, phase, staves, depth, basis, origin, normal_basis)
			var c2 := _fluted_corner(q, tangents[j], slopes[j], wq, a1, phase, staves, depth, basis, origin, normal_basis)
			var c3 := _fluted_corner(q, tangents[j], slopes[j], wq, a0, phase, staves, depth, basis, origin, normal_basis)
			if p.x > 0.00001:
				_tri(tool, c0[0], c1[0], c2[0], c0[1], c1[1], c2[1])
			if q.x > 0.00001:
				_tri(tool, c0[0], c2[0], c3[0], c0[1], c2[1], c3[1])


## Уголок волнистой детали вращения: [позиция, нормаль] в мировых координатах.
static func _fluted_corner(p: Vector2, tangent: Vector2, slope: Vector2, w: float,
		a: float, phase: float, staves: int, depth: float, basis: Basis, origin: Vector3,
		normal_basis: Basis) -> Array:
	var d := Vector3(sin(a), 0.0, cos(a))
	var e := Vector3(cos(a), 0.0, -sin(a))
	if p.x <= 0.00001 or w <= 0.00001:
		return [origin + basis * (d * p.x + Vector3.UP * p.y),
			(normal_basis * (d * slope.x + Vector3.UP * slope.y)).normalized()]
	var wave := float(staves) * (a - phase)
	var m := 1.0 - depth * w * 0.5 * (1.0 - cos(wave))
	var dm := -depth * w * 0.5 * float(staves) * sin(wave)
	var local := d * (p.x * m * tangent.y) - e * (p.x * dm * tangent.y) \
		- Vector3.UP * (p.x * p.x * m * m * tangent.x)
	return [origin + basis * (d * (p.x * m) + Vector3.UP * p.y),
		(normal_basis * local).normalized()]


## Гладкий эллипсоид в SurfaceTool (без отдельного узла): полюса сходятся в
## точку, вырожденные треугольники отбрасывает _tri. basis — только поворот.
static func _add_ellipsoid(tool: SurfaceTool, center: Vector3, radii: Vector3,
		segments: int = 12, rings: int = 6, basis: Basis = Basis.IDENTITY) -> void:
	var rows: Array = []
	for r in rings + 1:
		var phi := -PI * 0.5 + PI * float(r) / float(rings)
		var row: Array = []
		for s in segments:
			var theta := TAU * float(s) / float(segments)
			var unit := Vector3(cos(phi) * sin(theta), sin(phi), cos(phi) * cos(theta))
			var pos := center + basis * Vector3(unit.x * radii.x, unit.y * radii.y, unit.z * radii.z)
			var nrm := (basis * Vector3(unit.x / radii.x, unit.y / radii.y,
				unit.z / radii.z)).normalized()
			row.append([pos, nrm])
		rows.append(row)
	for r in rings:
		for s in segments:
			var t := (s + 1) % segments
			var a: Array = rows[r][s]
			var b: Array = rows[r][t]
			var c: Array = rows[r + 1][t]
			var d: Array = rows[r + 1][s]
			_tri(tool, a[0], b[0], c[0], a[1], b[1], c[1])
			_tri(tool, a[0], c[0], d[0], a[1], c[1], d[1])


## Скруглённый параллелепипед (суперэллипсоид): e1/e2 ~ 0.2-0.35 — плоские грани,
## мягкие фаски и скруглённые углы; нормали аналитические, гладкие по всей форме.
static func _add_superellipsoid(tool: SurfaceTool, center: Vector3, radii: Vector3,
		basis: Basis = Basis.IDENTITY, e1: float = 0.24, e2: float = 0.24,
		segments: int = 24, rings: int = 10) -> void:
	var rows: Array = []
	for r in rings + 1:
		var v := -PI * 0.5 + PI * float(r) / float(rings)
		var row: Array = []
		for s in segments:
			var u := -PI + TAU * float(s) / float(segments)
			row.append([center + basis * _super_point(u, v, radii, e1, e2),
				(basis * _super_normal(u, v, radii, e1, e2)).normalized()])
		rows.append(row)
	for r in rings:
		for s in segments:
			var t := (s + 1) % segments
			var a: Array = rows[r][s]
			var b: Array = rows[r][t]
			var c: Array = rows[r + 1][t]
			var d: Array = rows[r + 1][s]
			_tri(tool, a[0], b[0], c[0], a[1], b[1], c[1])
			_tri(tool, a[0], c[0], d[0], a[1], c[1], d[1])


static func _super_point(u: float, v: float, radii: Vector3, e1: float, e2: float) -> Vector3:
	var cv := signf(cos(v)) * pow(absf(cos(v)), e1)
	var sv := signf(sin(v)) * pow(absf(sin(v)), e1)
	var cu := signf(cos(u)) * pow(absf(cos(u)), e2)
	var su := signf(sin(u)) * pow(absf(sin(u)), e2)
	return Vector3(radii.x * cv * cu, radii.y * sv, radii.z * cv * su)


static func _super_normal(u: float, v: float, radii: Vector3, e1: float, e2: float) -> Vector3:
	var cv := signf(cos(v)) * pow(absf(cos(v)), 2.0 - e1)
	var sv := signf(sin(v)) * pow(absf(sin(v)), 2.0 - e1)
	var cu := signf(cos(u)) * pow(absf(cos(u)), 2.0 - e2)
	var su := signf(sin(u)) * pow(absf(sin(u)), 2.0 - e2)
	return Vector3(cv * cu / radii.x, sv / radii.y, cv * su / radii.z)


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
