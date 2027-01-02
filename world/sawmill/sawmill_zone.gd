extends Node3D
## Лесопилка за западным тоннелем (x -120..-236, z 19..99): плоская земля и
## дорога за сеткой долины, двор с навесом-пилорамой, штабель брёвен и завал
## из 16 длинных брёвен-пропов sawmill_log поперёк дороги (расчищается в
## штабель — Story.FLAG_SAWMILL_CLEARED).
##
## Проход к зоне открывает SawmillGate после 50 000 ₽ (act2_done). Визуал двора
## процедурный: SawmillProps (1 меш), земля — PBR-трава долины + пятна грунта
## одним мешем, лес — MultiMesh-рощи (ель, берёза, сухостой), трава/цветы/кусты/
## камни — MultiMesh; брёвна завала — физические пропы PhysProp (их можно взять
## руками, увезти тачкой/пикапом/фургоном).

const SawmillPropsScript := preload("res://assets/models/custom/sawmill_props.gd")
const KvassModelsScript := preload("res://assets/models/custom/kvass_models.gd")
const SawmillStackScript := preload("res://world/sawmill/sawmill_stack.gd")
const SawmillMachineScript := preload("res://world/sawmill/sawmill_machine.gd")
const SawmillVanScript := preload("res://world/sawmill/sawmill_van.gd")
const GreenhousePropScript := preload("res://world/landmarks/greenhouse_prop.gd")
const PhysPropScript := preload("res://entities/physics/phys_prop.gd")
const StoryScript := preload("res://core/story.gd")
const WindFlagsScript := preload("res://world/wind_flags.gd")
const LampPoolScript := preload("res://world/lamp_pool.gd")

## Границы зоны (вплотную к сетке долины, которая кончается на x = -120).
const NEAR_X := -120.0
const FAR_X := -236.0
const GROUND_MIN_Z := 19.0
const GROUND_MAX_Z := 99.0
const ROAD_START_X := -85.0
const ROAD_END_X := -182.0
const ROAD_Z := 59.0
const ROAD_WIDTH := 6.0

## Завал брёвен поперёк дороги у въезда во двор: один плотный штабель-пирамида
## вдоль дороги (брёвна 3.6 м по X) с накатом крест-накрест сверху и двумя
## брёвнами, подпёртыми с земли. Каждое бревно — физический проп sawmill_log;
## пока лежат — заморожены, первое же взятое будит остальные (куча оседает).
## Запись: {"p": Vector3, "yaw": град, "len": масштаб длины} для брёвен вдоль
## дороги или {"p", "dir": направление оси, "len"} для наклонных.
const BLOCK_X := -140.0
const LOG_GROUP := "sawmill_block_log"
const BLOCK_LOG_ITEM := "sawmill_log"
const BLOCK_LOG_COUNT := 16
## Слои завала: 7+5 = 12 в стене поперёк дороги, 2 наката, 1 верхнее, 1 скатилось = 16.
const BLOCKAGE_LAYOUT: Array = [
	# Нижний ряд — 7 брёвен поперёк дороги (z -1.89..+1.89, шаг 0.63): стена
	# на 4.3 м из 6 м полотна, вразнобой по X, рысканию и длине.
	{"p": Vector3(-0.42, 0.25, -1.89), "yaw": 2.4, "len": 1.02},
	{"p": Vector3(0.28, 0.25, -1.26), "yaw": -1.8, "len": 1.10},
	{"p": Vector3(-0.14, 0.25, -0.63), "yaw": 1.2, "len": 0.96},
	{"p": Vector3(0.32, 0.25, 0.00), "yaw": -1.0, "len": 1.05},
	{"p": Vector3(-0.26, 0.25, 0.63), "yaw": 2.0, "len": 0.93},
	{"p": Vector3(0.18, 0.25, 1.26), "yaw": -2.4, "len": 1.07},
	{"p": Vector3(-0.10, 0.25, 1.89), "yaw": 1.6, "len": 0.99},
	# Второй ряд — 5 брёвен в ложбинах нижних (y = r + 2r·sin60° = 0.68).
	{"p": Vector3(0.20, 0.68, -1.58), "yaw": -1.6, "len": 1.05},
	{"p": Vector3(-0.30, 0.68, -0.95), "yaw": 2.0, "len": 0.97},
	{"p": Vector3(0.10, 0.68, -0.32), "yaw": -1.2, "len": 1.04},
	{"p": Vector3(-0.22, 0.68, 0.32), "yaw": 1.8, "len": 0.95},
	{"p": Vector3(0.26, 0.68, 0.95), "yaw": -2.0, "len": 1.02},
	# Накат крест-накрест сверху (вдоль Z, лежит на втором ряду, y = 1.18).
	{"p": Vector3(-0.50, 1.18, 0.05), "yaw": 92.0, "len": 1.20},
	{"p": Vector3(0.50, 1.18, -0.05), "yaw": 87.0, "len": 1.26},
	# Верхнее бревно вдоль дороги в ложбине между накатом (y = 1.43).
	{"p": Vector3(0.10, 1.43, 0.20), "yaw": 2.0, "len": 1.04},
	# Одно скатилось на дорогу перед кучей.
	{"p": Vector3(2.55, 0.25, 0.85), "yaw": 16.0, "len": 1.00},
]
## Штабель брёвен — под навесом лесопилки (южный пролёт здания, на каменном
## полу: верх плиты 0.09) и нерабочий грузовик во дворе. Парник — у дороги на
## въезде в лесопилку (северная обочина).
const STACK_POS := Vector3(-198.3, 0.09, 62.9)
const VAN_POS := Vector3(-168.0, 0.0, 69.0)
const VAN_YAW_DEG := 28.0
const SHED_POS := Vector3(-198.0, 0.0, 59.0)
const GREENHOUSE_POS := Vector3(-171.5, 0.012, 50.5)
## Точка [E]/[R] пилорамы: перед станком, лицом к въезду с востока. Чуть
## восточнее передних стоек навеса (x -194.2), чтобы стойка не перехватывала луч.
const MACHINE_POS := Vector3(-193.8, 0.0, 59.0)
## Двигатель-проп появляется после расчистки завала (один раз, флаг в сейве).
const ENGINE_POS := Vector3(-188.5, 0.26, 55.0)
const ENGINE_ITEM := "engine"
const ENGINE_GROUP := "sawmill_engine"
const ENGINE_FLAG := "sawmill_engine_spawned"
const RNG_SEED := 42071

const GROUND_COLOR := Color(0.24, 0.32, 0.19)
## Тайл земли — 5 м, как у травы долины (GROUND_TEX_PER_METRE = 0.2).
const GROUND_UV := 0.2
const FOREST_TREES := 86
const TREE_SPACING := 2.4

## Пятна земли двора: [центр (x, z), полуоси, y, оттенок поверх текстуры грунта,
## фаза неровного края, поворот]. Перекрывающиеся блины вместо прямоугольных
## плит: край двора рваный, трава заходит на утоптанную землю.
const YARD_BLOBS: Array = [
	# Утоптанный двор: навес, пилорама, проезд к штабелю.
	[Vector2(-197.5, 59.5), Vector2(10.5, 13.0), 0.012, Color(0.86, 0.80, 0.68), 0.4, 0.0],
	[Vector2(-183.0, 61.0), Vector2(9.5, 11.0), 0.014, Color(0.84, 0.78, 0.66), 1.7, 0.0],
	[Vector2(-172.0, 67.0), Vector2(10.0, 10.0), 0.013, Color(0.86, 0.80, 0.68), 3.1, 0.0],
	[Vector2(-168.5, 52.5), Vector2(8.5, 5.2), 0.011, Color(0.82, 0.76, 0.64), 4.4, 0.0],
	[Vector2(-157.0, 69.5), Vector2(8.0, 6.5), 0.012, Color(0.84, 0.78, 0.66), 5.6, 0.0],
	[Vector2(-153.5, 62.2), Vector2(6.5, 5.0), 0.011, Color(0.86, 0.80, 0.68), 0.9, 0.0],
	[Vector2(-199.5, 68.5), Vector2(5.5, 5.5), 0.011, Color(0.80, 0.74, 0.62), 2.2, 0.0],
	[Vector2(-191.5, 50.5), Vector2(6.5, 3.6), 0.010, Color(0.82, 0.76, 0.64), 3.8, 0.0],
	# Обочины: тёмнее, язык грунта на кромку полотна и широкая площадка у указателя.
	[Vector2(-163.0, 54.4), Vector2(6.0, 1.8), 0.010, Color(0.66, 0.59, 0.48), 1.2, 0.0],
	[Vector2(-174.0, 63.4), Vector2(7.0, 1.7), 0.010, Color(0.66, 0.59, 0.48), 2.9, 0.0],
	[Vector2(-141.0, 63.9), Vector2(4.5, 1.7), 0.010, Color(0.68, 0.61, 0.50), 5.0, 0.0],
	# Следы шин: от дороги к фургону и по проезду к навесу.
	[Vector2(-163.40, 63.48), Vector2(4.6, 0.40), 0.017, Color(0.48, 0.42, 0.34), 0.5, 2.386],
	[Vector2(-162.60, 64.32), Vector2(4.6, 0.40), 0.017, Color(0.48, 0.42, 0.34), 0.5, 2.386],
	[Vector2(-179.0, 59.4), Vector2(8.2, 0.42), 0.017, Color(0.50, 0.44, 0.35), 1.1, 0.02],
	[Vector2(-179.0, 60.6), Vector2(8.2, 0.42), 0.017, Color(0.50, 0.44, 0.35), 1.1, 0.02],
	[Vector2(-169.6, 68.2), Vector2(2.6, 0.40), 0.017, Color(0.46, 0.40, 0.32), 2.3, 0.49],
	# Опилки: у пилорамы, под штабелем и светлая стружка по дороге от лесовозов.
	[Vector2(-190.5, 65.0), Vector2(2.4, 2.0), 0.018, Color(1.0, 0.93, 0.74), 1.1, 0.0],
	[Vector2(-188.8, 62.2), Vector2(1.5, 1.2), 0.018, Color(0.98, 0.90, 0.70), 2.6, 0.0],
	[Vector2(-192.9, 60.6), Vector2(1.7, 1.0), 0.018, Color(0.98, 0.90, 0.70), 0.3, 0.0],
	[Vector2(-161.5, 59.6), Vector2(2.8, 0.9), 0.011, Color(0.95, 0.88, 0.72), 4.0, 0.03],
]
## Лужи: [центр, полуоси, фаза, поворот]. Отдельный глянцевый меш (1 draw call).
const PUDDLES: Array = [
	[Vector2(-165.4, 70.6), Vector2(1.25, 0.75), 0.4, 0.42],
	[Vector2(-178.6, 66.6), Vector2(1.10, 0.65), 1.8, -0.50],
	[Vector2(-157.6, 62.9), Vector2(1.50, 0.70), 3.0, 0.10],
	[Vector2(-186.2, 72.4), Vector2(1.00, 0.55), 4.2, 0.30],
	[Vector2(-199.0, 72.0), Vector2(1.40, 0.80), 5.1, -0.20],
]
## Рощи леса: [центр, полуоси, сколько, доля молодых]. Ельник стеной с севера и
## запада, рощи по углам и молодняк на южной опушке. Двор, дорога, парник и
## проезд свободны (см. _tree_blocked).
const PINE_GROVES: Array = [
	[Vector2(-180.0, 91.2), Vector2(54.0, 6.0), 26, 0.22],
	[Vector2(-226.5, 60.0), Vector2(6.8, 38.0), 16, 0.18],
	[Vector2(-211.0, 30.0), Vector2(20.0, 8.0), 6, 0.35],
	[Vector2(-132.0, 30.0), Vector2(7.5, 9.0), 5, 0.35],
	[Vector2(-133.0, 88.5), Vector2(8.5, 6.5), 5, 0.35],
	[Vector2(-183.0, 86.4), Vector2(17.0, 2.6), 6, 0.85],
]
## Берёзы: вдоль дороги на подъезде и по опушке за северным/южным забором.
const BIRCH_GROVES: Array = [
	[Vector2(-134.5, 51.7), Vector2(8.0, 1.1), 5, 0.30],
	[Vector2(-134.5, 66.2), Vector2(8.0, 1.3), 5, 0.30],
	[Vector2(-158.0, 84.6), Vector2(10.0, 1.6), 4, 0.55],
	[Vector2(-158.0, 39.4), Vector2(8.0, 1.4), 4, 0.55],
]
## Сухостой: [x, z, масштаб].
const DEAD_TREES: Array = [
	[-141.8, 67.6, 0.95], [-208.6, 85.6, 1.05], [-122.6, 76.0, 0.85], [-213.5, 40.2, 0.78],
]
## Поляны цветов у забора, обочин и опушки.
const FLOWER_SPOTS: Array = [
	Vector2(-144.2, 51.8), Vector2(-147.8, 79.6), Vector2(-171.4, 41.6), Vector2(-163.0, 41.2),
	Vector2(-153.6, 83.4), Vector2(-182.8, 83.1), Vector2(-207.2, 64.0), Vector2(-207.6, 52.4),
	Vector2(-128.4, 52.0), Vector2(-130.6, 66.0), Vector2(-149.4, 53.2), Vector2(-186.4, 41.7),
]
## Кусты по опушке и за забором: [x, z, масштаб].
const BUSHES: Array = [
	[-144.4, 66.4, 1.0], [-144.7, 51.2, 0.85], [-178.6, 83.4, 1.1], [-167.0, 83.3, 0.9],
	[-156.2, 83.5, 1.0], [-204.8, 84.4, 1.15], [-207.4, 58.0, 0.95], [-207.2, 70.5, 1.05],
	[-169.5, 40.4, 0.9], [-159.0, 40.5, 1.0], [-133.0, 65.4, 0.9], [-135.0, 51.6, 0.95],
	[-197.0, 41.0, 1.0], [-150.6, 40.6, 0.85],
]
## Камни-валуны у опушки и обочин: [x, z, масштаб].
const ROCKS: Array = [
	[-145.2, 46.0, 0.55], [-146.0, 78.4, 0.7], [-176.0, 83.0, 0.6], [-163.0, 83.0, 0.45],
	[-198.5, 83.3, 0.7], [-207.3, 47.0, 0.6], [-207.0, 74.6, 0.5], [-136.5, 52.2, 0.4],
	[-129.0, 65.6, 0.45], [-152.0, 53.4, 0.4], [-196.0, 41.6, 0.65], [-170.5, 41.2, 0.45],
	[-122.8, 42.0, 0.5], [-221.0, 40.6, 0.75],
]
const GRASS_COUNT := 900

## Тот же шейдер травы, что GRASS_SHADER долины (ветер + per-instance оттенок):
## копия, чтобы не тянуть valley_builder в лесопилку.
const GRASS_SHADER := """
shader_type spatial;
render_mode cull_disabled;

uniform vec4 albedo_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float roughness_value = 0.96;
uniform float sway_speed = 1.7;
uniform float sway_freq = 0.9;
uniform float sway_amount = 0.045;
uniform float tuft_height = 0.32;

varying vec3 tuft_albedo;

vec3 kv_srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + vec3(0.055)) / 1.055, vec3(2.4)),
		step(vec3(0.04045), c));
}

vec3 kv_linear_to_srgb(vec3 c) {
	vec3 lo = c * 12.92;
	vec3 hi = 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - vec3(0.055);
	return mix(lo, hi, step(vec3(0.0031308), c));
}

void vertex() {
	tuft_albedo = kv_srgb_to_linear(COLOR.rgb) * albedo_tint.rgb;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float height = clamp(VERTEX.y / tuft_height, 0.0, 1.0);
	float bend = height * height;
	float phase = TIME * sway_speed + world.x * sway_freq + world.z * sway_freq;
	VERTEX.x += sin(phase) * sway_amount * bend;
	VERTEX.z += sin(phase * 0.73 + 1.7) * sway_amount * 0.6 * bend;
}

void fragment() {
	ALBEDO = OUTPUT_IS_SRGB ? kv_linear_to_srgb(tuft_albedo) : tuft_albedo;
	ROUGHNESS = roughness_value;
	SPECULAR = 0.15;
	METALLIC = 0.0;
}
"""


func _ready() -> void:
	_build_ground()
	_build_road()
	_build_ground_dressing()
	_build_yard()
	_build_forest()
	_build_undergrowth()
	_build_smoke()
	_build_yard_colliders()
	_build_blockage()
	_build_stack()
	_build_machine()
	_build_van()
	_build_greenhouse()
	_build_revival()
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(_spawn_engine)
	_spawn_engine()


func _on_state_changed(topic: String) -> void:
	if topic == StoryScript.FLAG_SAWMILL_CLEARED:
		_spawn_engine()


# ---------------------------------------------------------------------------
# Земля и дорога
# ---------------------------------------------------------------------------

func _build_ground() -> void:
	var center := Vector3((FAR_X + NEAR_X) * 0.5, 0.0, (GROUND_MIN_Z + GROUND_MAX_Z) * 0.5)
	var size := Vector3(NEAR_X - FAR_X, 0.2, GROUND_MAX_Z - GROUND_MIN_Z)
	# Трава — та же PBR-текстура долины (Grass005) и тот же тайл 5 м: на стыке
	# x = -120 лесопилка продолжает луг, а не начинается плоским зелёным столом.
	var plane := PlaneMesh.new()
	plane.size = Vector2(size.x + 2.0, size.z + 2.0)
	var grass := _pbr_material("grass", "Grass005_1K-JPG", "grass_tile.png",
		Color(0.76, 0.80, 0.58))
	grass.uv1_scale = Vector3(plane.size.x * GROUND_UV, plane.size.y * GROUND_UV, 1.0)
	plane.material = grass
	var instance := MeshInstance3D.new()
	instance.name = "SawmillGround"
	instance.mesh = plane
	instance.position = center
	add_child(instance)

	var body := StaticBody3D.new()
	body.name = "SawmillGroundBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.name = "SawmillGroundShape"
	collider.shape = shape
	collider.position = center + Vector3(0.0, -size.y * 0.5, 0.0)
	body.add_child(collider)
	add_child(body)


## Полотно дороги: лента по X с рваной кромкой и колеями-полосами (цвет вершин
## умножает текстуру грунта). Верх на 0.008 — как у дороги долины и города.
func _build_road() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 4
	var rows: Array = []
	var rx := ROAD_END_X
	while rx < ROAD_START_X:
		rows.append(_road_row(rx, cols))
		rx += 4.0
	rows.append(_road_row(ROAD_START_X, cols))
	for si in rows.size() - 1:
		for c in cols - 1:
			var a: Array = rows[si][c]
			var b: Array = rows[si][c + 1]
			var cc: Array = rows[si + 1][c]
			var d: Array = rows[si + 1][c + 1]
			for v in [a, cc, b, b, cc, d]:
				st.set_color(v[1])
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2((v[0] as Vector3).x, (v[0] as Vector3).z) * 0.5)
				st.add_vertex(v[0])
	var mesh := st.commit()
	mesh.surface_set_material(0, _pbr_material("ground", "Ground111_1K-JPG",
		"dirt_tile.png", Color.WHITE, 0.96, true))
	var instance := MeshInstance3D.new()
	instance.name = "SawmillRoad"
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _road_row(at_x: float, cols: int) -> Array:
	var half := ROAD_WIDTH * 0.5 + 0.20 * sin(at_x * 0.31) + 0.10 * sin(at_x * 0.77 + 1.3)
	var row: Array = []
	for c in cols:
		var t := float(c) / float(cols - 1)
		var z := ROAD_Z + lerpf(-half, half, t)
		var edge := absf(t - 0.5) * 2.0
		var shade := 0.88 - 0.26 * edge * edge + 0.04 * sin(at_x * 0.9 + float(c) * 2.1)
		row.append([Vector3(at_x, 0.008, z), Color(shade, shade * 0.93, shade * 0.80)])
	return row


## Двор: пятна грунта, опилки и следы шин одним мешем (цвет вершин поверх PBR
## грунта) плюс глянцевые лужи отдельным мешем.
func _build_ground_dressing() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blob: Array in YARD_BLOBS:
		_add_blob(st, blob[0], blob[1], float(blob[2]), blob[3], 24, float(blob[4]), float(blob[5]))
	var dirt_mesh := st.commit()
	dirt_mesh.surface_set_material(0, _pbr_material("ground", "Ground111_1K-JPG",
		"dirt_tile.png", Color.WHITE, 0.96, true))
	var dirt := MeshInstance3D.new()
	dirt.name = "SawmillDirt"
	dirt.mesh = dirt_mesh
	dirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dirt)

	var pst := SurfaceTool.new()
	pst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Array in PUDDLES:
		_add_blob(pst, p[0], p[1], 0.019, Color.WHITE, 20, float(p[2]), float(p[3]))
	var puddle_mesh := pst.commit()
	var puddle_mat := StandardMaterial3D.new()
	puddle_mat.albedo_color = Color(0.15, 0.18, 0.20)
	puddle_mat.roughness = 0.07
	puddle_mat.metallic = 0.15
	puddle_mat.metallic_specular = 0.85
	puddle_mesh.surface_set_material(0, puddle_mat)
	var puddles := MeshInstance3D.new()
	puddles.name = "SawmillPuddles"
	puddles.mesh = puddle_mesh
	puddles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(puddles)


## Неровный овальный «блин» (веер с рваным контуром из синусов). Фронт вверх:
## порядок вершин (центр, p, q) даёт обход по часовой стрелке при взгляде сверху.
func _add_blob(st: SurfaceTool, center: Vector2, radii: Vector2, y: float, color: Color,
		segs: int, phase: float, yaw := 0.0) -> void:
	var ca := cos(yaw)
	var sa := sin(yaw)
	var c := Vector3(center.x, y, center.y)
	var ring: Array[Vector3] = []
	for i in segs:
		var a := TAU * float(i) / float(segs)
		var wob := 1.0 + 0.15 * sin(a * 3.0 + phase) + 0.08 * sin(a * 5.0 + phase * 1.7)
		var lx := cos(a) * radii.x * wob
		var lz := sin(a) * radii.y * wob
		ring.append(Vector3(center.x + lx * ca - lz * sa, y, center.y + lx * sa + lz * ca))
	for i in segs:
		var p := ring[i]
		var q := ring[(i + 1) % segs]
		for v in [c, p, q]:
			st.set_color(color)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v.x, v.z) * 0.5)
			st.add_vertex(v)


## Материал из PBR-набора assets/pbr (как у долины): albedo + normal + roughness,
## запасной вариант — старый тайл из assets/textures, иначе ровный цвет.
func _pbr_material(folder: String, base: String, fallback_tile: String, tint: Color,
		roughness := 0.97, vertex_color := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = roughness
	material.metallic_specular = 0.045
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.texture_repeat = true
	var albedo := _load_tex("res://assets/pbr/%s/%s_Color.jpg" % [folder, base])
	var from_pbr := albedo != null
	if albedo == null:
		albedo = _load_tex("res://assets/textures/%s" % fallback_tile)
	if albedo != null:
		material.albedo_texture = albedo
	else:
		material.albedo_color = tint if not vertex_color else GROUND_COLOR
	var normal := _load_tex("res://assets/pbr/%s/%s_NormalGL.jpg" % [folder, base])
	if normal != null:
		material.normal_enabled = true
		material.normal_texture = normal
		material.normal_scale = 0.9
	var rough := _load_tex("res://assets/pbr/%s/%s_Roughness.jpg" % [folder, base])
	if rough != null and from_pbr:
		material.roughness_texture = rough
	if vertex_color:
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
	return material


func _load_tex(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


# ---------------------------------------------------------------------------
# Двор: навес с пилорамой, грузовик, вывеска
# ---------------------------------------------------------------------------

func _build_yard() -> void:
	var yard: Node3D = SawmillPropsScript.build_yard()
	yard.name = "Yard"
	add_child(yard)
	var van: Node3D = SawmillPropsScript.build_van_wreck()
	van.name = "VanWreck"
	van.position = VAN_POS
	van.rotation_degrees.y = VAN_YAW_DEG
	add_child(van)

	var sign_label := Label3D.new()
	sign_label.name = "Sign"
	sign_label.text = "ЛЕСОПИЛКА"
	sign_label.font_size = 64
	sign_label.pixel_size = 0.0075
	sign_label.modulate = Color(1.0, 0.93, 0.76)
	sign_label.outline_size = 12
	sign_label.outline_modulate = Color(0.10, 0.07, 0.04)
	# Вывеска на лобовой стороне навеса, лицом на восток (к въезду).
	sign_label.position = SHED_POS + Vector3(4.36, 4.15, 0.0)
	sign_label.rotation_degrees.y = 90.0
	add_child(sign_label)


# ---------------------------------------------------------------------------
# Лес: рощи (ель стеной, берёзы у дороги, сухостой) — 3 MultiMesh
# ---------------------------------------------------------------------------

func _build_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED
	var placed: Array[Vector2] = []
	var dead_transforms: Array[Transform3D] = []
	var dead_colors := PackedColorArray()
	# Сухостой ставим первым, чтобы рощи его не перекрыли стволами.
	for spec: Array in DEAD_TREES:
		var dp := Vector2(float(spec[0]), float(spec[1]))
		placed.append(dp)
		var ds: float = spec[2]
		dead_transforms.append(Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(ds, ds, ds)),
			Vector3(dp.x, 0.0, dp.y)))
		dead_colors.append(_tree_color(rng, true))
	var pine_transforms: Array[Transform3D] = []
	var pine_colors := PackedColorArray()
	for grove: Array in PINE_GROVES:
		_grove_trees(rng, grove[0], grove[1], int(grove[2]), float(grove[3]),
			pine_transforms, pine_colors, placed)
	var birch_transforms: Array[Transform3D] = []
	var birch_colors := PackedColorArray()
	for grove: Array in BIRCH_GROVES:
		_grove_trees(rng, grove[0], grove[1], int(grove[2]), float(grove[3]),
			birch_transforms, birch_colors, placed, 0.92)
	# SawmillForest — имя стерегут тесты Шага 3 (узел леса — MultiMesh).
	_add_forest_multimesh("SawmillForest", KvassModelsScript.make_pine_tree_mesh(),
		pine_transforms, pine_colors)
	_add_forest_multimesh("SawmillBirches", KvassModelsScript.make_birch_tree_mesh(),
		birch_transforms, birch_colors)
	_add_forest_multimesh("SawmillDeadwood", _dead_tree_mesh(), dead_transforms, dead_colors)


## Роща: точки в эллипсе, не ближе TREE_SPACING к уже посаженным. Два класса
## размера: молодняк 0.52–0.78 и взрослые 0.96–1.3, плюс свой оттенок на дерево.
func _grove_trees(rng: RandomNumberGenerator, center: Vector2, radii: Vector2, want: int,
		young_ratio: float, transforms: Array[Transform3D], colors: PackedColorArray,
		placed: Array[Vector2], height_scale := 1.0) -> void:
	var made := 0
	var attempts := 0
	while made < want and attempts < want * 60:
		attempts += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		var p := Vector2(center.x + cos(a) * radii.x * r, center.y + sin(a) * radii.y * r)
		if _tree_blocked(p.x, p.y):
			continue
		var too_close := false
		for q in placed:
			if p.distance_squared_to(q) < TREE_SPACING * TREE_SPACING:
				too_close = true
				break
		if too_close:
			continue
		placed.append(p)
		var young := rng.randf() < young_ratio
		var scale_f := rng.randf_range(0.52, 0.78) if young else rng.randf_range(0.96, 1.3)
		scale_f *= height_scale
		var yaw := rng.randf() * TAU
		var hs := scale_f * rng.randf_range(0.94, 1.1)
		transforms.append(Transform3D(
			Basis(Vector3.UP, yaw).scaled(Vector3(scale_f, hs, scale_f)),
			Vector3(p.x, 0.0, p.y)))
		colors.append(_tree_color(rng))
		made += 1


## Деревья не растут на дворе с забором, на дороге и на площадке парника.
func _tree_blocked(x: float, z: float) -> bool:
	if x > -209.5 and x < -142.5 and z > 40.0 and z < 85.5:
		return true
	if absf(z - ROAD_Z) < 5.6 and x > -213.0:
		return true
	if Vector2(x, z).distance_to(Vector2(GREENHOUSE_POS.x, GREENHOUSE_POS.z)) < 5.5:
		return true
	if x < FAR_X + 2.5 or x > NEAR_X - 2.0 or z < GROUND_MIN_Z + 2.5 or z > GROUND_MAX_Z - 2.5:
		return true
	return false


## Per-instance оттенок дерева (умножает цвет вершин меша): яркость 0.84–1.06,
## лёгкий перекос в тепло/холод; dry — сухостой, уходит в серо-бурый.
func _tree_color(rng: RandomNumberGenerator, dry := false) -> Color:
	var value := rng.randf_range(0.84, 1.06)
	var warm := rng.randf_range(-0.06, 0.05)
	if dry:
		return Color(clampf(value + 0.03, 0.78, 1.08), clampf(value - 0.05, 0.74, 1.02),
			clampf(value - 0.16, 0.70, 0.96))
	return Color(clampf(value + warm, 0.80, 1.12), clampf(value, 0.80, 1.12),
		clampf(value - warm, 0.80, 1.12))


## Один MultiMesh на тип: 1 поверхность меша = 1 draw call; tени у леса
## выключены (как и раньше у SawmillForest) — экономия теневого прохода.
func _add_forest_multimesh(node_name: String, mesh: Mesh, transforms: Array[Transform3D],
		colors: PackedColorArray) -> MultiMeshInstance3D:
	if transforms.is_empty() or mesh == null:
		return null
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = not colors.is_empty()
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
		if multimesh.use_colors:
			multimesh.set_instance_color(i, colors[i % colors.size()])
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance


## Сухостой: голый ствол-конус и три обломанных сучья, цвет в вершинах ARRAY_COLOR
## (умножается на per-instance оттенок), одна поверхность.
func _dead_tree_mesh() -> ArrayMesh:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.09
	trunk.bottom_radius = 0.30
	trunk.height = 1.0
	trunk.radial_segments = 6
	trunk.rings = 1
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.append_from(trunk, 0, Transform3D(
		Basis.IDENTITY.scaled(Vector3(1.0, 5.0, 1.0)), Vector3(0.0, 2.5, 0.0)))
	for branch: Array in [
		[Vector3(0.0, 2.9, 0.0), Vector3(0.75, 0.35, 0.55), 1.6],
		[Vector3(0.0, 3.7, 0.0), Vector3(-0.6, 0.5, -0.65), 1.3],
		[Vector3(0.0, 4.3, 0.0), Vector3(0.3, 0.7, -0.45), 1.0],
	]:
		var from: Vector3 = branch[0]
		var dir := (branch[1] as Vector3).normalized()
		var length: float = float(branch[2])
		var side := Vector3.UP.cross(dir).normalized()
		var up := dir.cross(side).normalized()
		tool.append_from(trunk, 0, Transform3D(
			Basis(side, dir, up).scaled(Vector3(0.28, length, 0.28)),
			from + dir * (length * 0.5)))
	var raw := tool.commit()
	var arrays := raw.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	colors.resize(verts.size())
	colors.fill(Color(0.50, 0.40, 0.29))
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.97
	material.metallic_specular = 0.045
	mesh.surface_set_material(0, material)
	return mesh


# ---------------------------------------------------------------------------
# Трава, цветы, кусты, камни — MultiMesh-чандами по XZ с дальностью отрисовки
# ---------------------------------------------------------------------------

func _build_undergrowth() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED + 101
	# Трава: вокруг двора, по обочинам дороги и на опушке; в чанках 2×2 и с
	# дальностью 60 м, чтобы не жечь вершины за спиной и в глубине леса. Чуть
	# больше половины пучков — полосой вдоль забора и обочин, где их видно лучше.
	var grass_mesh: Mesh = KvassModelsScript.make_grass_tuft_mesh()
	var grass_transforms: Array[Transform3D] = []
	var grass_colors := PackedColorArray()
	var band_count := int(float(GRASS_COUNT) * 0.55)
	var attempts := 0
	while grass_transforms.size() < GRASS_COUNT and attempts < GRASS_COUNT * 30:
		attempts += 1
		var x := 0.0
		var z := 0.0
		if grass_transforms.size() < band_count:
			var t := rng.randf()
			match rng.randi_range(0, 3):
				0:
					x = lerpf(-206.0, -146.0, t)
					z = 82.0 + rng.randf_range(-2.6, 3.0)
				1:
					x = lerpf(-206.0, -146.0, t)
					z = 43.5 + rng.randf_range(-3.0, 2.6)
				2:
					x = -206.0 + rng.randf_range(-3.0, 2.6)
					z = lerpf(43.5, 82.0, t)
				_:
					x = rng.randf_range(-206.0, -123.0)
					z = ROAD_Z + (3.4 if rng.randf() < 0.5 else -3.4) + rng.randf_range(-1.4, 1.4)
		else:
			x = rng.randf_range(-214.0, -123.0)
			z = rng.randf_range(38.0, 88.0)
		if not _grass_allowed(x, z):
			continue
		var s := rng.randf_range(1.0, 1.55)
		grass_transforms.append(Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.95, 1.3), s)),
			Vector3(x, 0.0, z)))
		grass_colors.append(_grass_color(rng))
	_scatter_chunks("SawmillGrass", grass_mesh, grass_transforms, grass_colors, 2,
		_grass_shader_material(), 60.0, true)
	GraphicsSettings.apply_vegetation_density(
		float(GraphicsSettings.get_preset_config().get("grass_density", 1.0)))

	# Цветы — полянами у забора, обочин и опушки.
	var flower_mesh: Mesh = KvassModelsScript.make_flower_tuft_mesh()
	var frng := RandomNumberGenerator.new()
	frng.seed = RNG_SEED + 202
	var flower_xforms: Array[Transform3D] = []
	for spot: Vector2 in FLOWER_SPOTS:
		for k in 3:
			for tries in 8:
				var p := spot + Vector2(frng.randf_range(-1.4, 1.4), frng.randf_range(-1.1, 1.1))
				if _on_dirt(p.x, p.y) or absf(p.y - ROAD_Z) < 3.7:
					continue
				var fs := frng.randf_range(0.85, 1.25)
				flower_xforms.append(Transform3D(
					Basis(Vector3.UP, frng.randf() * TAU).scaled(Vector3.ONE * fs),
					Vector3(p.x, 0.0, p.y)))
				break
	_scatter_chunks("SawmillFlowers", flower_mesh, flower_xforms, PackedColorArray(), 2,
		null, 46.0, false)

	var bush_xforms: Array[Transform3D] = []
	for spec: Array in BUSHES:
		var bs: float = spec[2]
		bush_xforms.append(Transform3D(
			Basis(Vector3.UP, float(spec[0]) * 1.7).scaled(Vector3(bs, bs * 1.05, bs)),
			Vector3(float(spec[0]), 0.0, float(spec[1]))))
	_scatter_chunks("SawmillBushes", KvassModelsScript.make_bush_mesh(), bush_xforms,
		PackedColorArray(), 2, null, 85.0, false)

	var rock_xforms: Array[Transform3D] = []
	for spec: Array in ROCKS:
		var rs: float = spec[2]
		rock_xforms.append(Transform3D(
			Basis(Vector3.UP, float(spec[1]) * 2.3).scaled(Vector3(rs, rs * 0.8, rs * 0.9)),
			Vector3(float(spec[0]), 0.0, float(spec[1]))))
	_scatter_chunks("SawmillRocks", KvassModelsScript.make_rock_mesh(), rock_xforms,
		PackedColorArray(), 2, null, 0.0, false)


## Трава не лезет на утоптанный двор, дорогу, платформу навеса и парник; внутри
## двора остаётся только у самой кромки забора.
func _grass_allowed(x: float, z: float) -> bool:
	if _on_dirt(x, z):
		return false
	if absf(z - ROAD_Z) < 3.5:
		return false
	if x > -203.0 and x < -193.0 and z > 52.4 and z < 65.6:
		return false
	if Vector2(x, z).distance_to(Vector2(GREENHOUSE_POS.x, GREENHOUSE_POS.z)) < 4.4:
		return false
	if x > -205.5 and x < -146.5 and z > 44.0 and z < 81.5:
		var edge := minf(minf(x + 205.5, -146.5 - x), minf(z - 44.0, 81.5 - z))
		if edge > 2.0:
			return false
	return true


## Точка внутри пятна земли/следа/опилок (эллипс с поворотом из YARD_BLOBS).
func _on_dirt(x: float, z: float) -> bool:
	for blob: Array in YARD_BLOBS:
		var c: Vector2 = blob[0]
		var r: Vector2 = blob[1]
		var yaw: float = blob[5]
		var dx := x - c.x
		var dz := z - c.y
		if yaw != 0.0:
			var ca := cos(yaw)
			var sa := sin(yaw)
			var rx := dx * ca + dz * sa
			dz = -dx * sa + dz * ca
			dx = rx
		if (dx * dx) / (r.x * r.x) + (dz * dz) / (r.y * r.y) <= 1.0:
			return true
	return false


func _grass_color(rng: RandomNumberGenerator) -> Color:
	var value := rng.randf_range(0.86, 1.14)
	var warm := rng.randf_range(-0.06, 0.06)
	return Color(clampf(value + warm, 0.80, 1.20), clampf(value, 0.80, 1.20),
		clampf(value - warm, 0.80, 1.20))


func _grass_shader_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = GRASS_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


## Режет инстансы на чанки cols×cols по XZ: у каждого свой AABB (отсечение камерой),
## своя дальность видимости и общий шейдер/меш (1 draw call на видимый чанк).
func _scatter_chunks(base_name: String, mesh: Mesh, transforms: Array[Transform3D],
		colors: PackedColorArray, cols: int, material: Material, vis_end: float,
		grass_group: bool) -> void:
	if transforms.is_empty() or mesh == null:
		return
	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	for t in transforms:
		min_x = minf(min_x, t.origin.x)
		max_x = maxf(max_x, t.origin.x)
		min_z = minf(min_z, t.origin.z)
		max_z = maxf(max_z, t.origin.z)
	var span_x := maxf(max_x - min_x, 0.01)
	var span_z := maxf(max_z - min_z, 0.01)
	var use_colors := not colors.is_empty()
	var bins := {}
	for i in transforms.size():
		var t := transforms[i]
		var ix := clampi(int((t.origin.x - min_x) / span_x * float(cols)), 0, cols - 1)
		var iz := clampi(int((t.origin.z - min_z) / span_z * float(cols)), 0, cols - 1)
		var key := iz * cols + ix
		if not bins.has(key):
			bins[key] = {"t": [] as Array[Transform3D], "c": PackedColorArray()}
		var bin: Dictionary = bins[key]
		(bin["t"] as Array[Transform3D]).append(t)
		if use_colors:
			var bc: PackedColorArray = bin["c"]
			bc.append(colors[i % colors.size()])
			bin["c"] = bc
	for key in bins:
		var bin: Dictionary = bins[key]
		var ts: Array = bin["t"]
		var cs: PackedColorArray = bin["c"]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = use_colors
		mm.mesh = mesh
		mm.instance_count = ts.size()
		for i in ts.size():
			mm.set_instance_transform(i, ts[i])
			if use_colors:
				mm.set_instance_color(i, cs[i])
		var node := MultiMeshInstance3D.new()
		node.name = "%s_%d" % [base_name, int(key)]
		node.multimesh = mm
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if material != null:
			node.material_override = material
		if vis_end > 0.0:
			node.visibility_range_end = vis_end
			node.visibility_range_end_margin = 4.0
		if grass_group:
			node.add_to_group("grass_field")
		add_child(node)


## Дымок: печная труба навеса и бочка-костёр во дворе (AmbientFx.smoke, группа
## ambient_smoke — ValleyLife сам гасит дым ночью).
func _build_smoke() -> void:
	for at: Vector3 in [Vector3(-200.4, 6.38, 53.6), Vector3(-174.3, 0.9, 71.2)]:
		var smoke := AmbientFx.smoke(10)
		smoke.name = "SawmillSmoke"
		smoke.position = at
		add_child(smoke)


## Простые коробки-коллизии: столбы навеса, станок и грузовик.
func _build_yard_colliders() -> void:
	var body := StaticBody3D.new()
	body.name = "YardColliders"
	body.collision_layer = 1
	body.collision_mask = 0
	for px in [-3.8, 3.8]:
		for pz in [-5.2, 0.0, 5.2]:
			_add_box_shape(body, SHED_POS + Vector3(px, 1.75, pz), Vector3(0.36, 3.5, 0.36))
	_add_box_shape(body, SHED_POS + Vector3(0.6, 0.9, 0.0), Vector3(3.8, 1.8, 2.4))
	_add_box_shape(body, VAN_POS + Vector3(0.0, 1.15, 0.0), Vector3(5.0, 2.3, 2.0), VAN_YAW_DEG)
	add_child(body)


func _add_box_shape(body: StaticBody3D, center: Vector3, size: Vector3, yaw_deg := 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position = center
	node.rotation_degrees.y = yaw_deg
	body.add_child(node)


# ---------------------------------------------------------------------------
# Завал и штабель
# ---------------------------------------------------------------------------

## 16 длинных брёвен-пропов (sawmill_log): пирамида поперёк дороги. Пока лежат —
## заморожены, чтобы куча не раскатилась до игрока; берутся [E] как обычный проп
## (руки/тачка/кузов/фургон — в штабель), и первое взятое будит остальные.
func _build_blockage() -> void:
	var holder := Node3D.new()
	holder.name = "Blockage"
	add_child(holder)
	for index in BLOCKAGE_LAYOUT.size():
		var spec: Dictionary = BLOCKAGE_LAYOUT[index]
		var prop: RigidBody3D = PhysPropScript.new()
		prop.set("item_id", BLOCK_LOG_ITEM)
		prop.name = "BlockLog_%02d" % (index + 1)
		holder.add_child(prop)
		var p: Vector3 = spec["p"]
		prop.global_position = Vector3(BLOCK_X + p.x, p.y, ROAD_Z + p.z)
		if spec.has("dir"):
			var dir: Vector3 = (spec["dir"] as Vector3).normalized()
			prop.rotation = Basis(Quaternion(Vector3.RIGHT, dir)).get_euler()
		else:
			prop.rotation_degrees = Vector3(0.0, float(spec.get("yaw", 0.0)), 0.0)
		prop.scale = Vector3(float(spec.get("len", 1.0)), 1.0, 1.0)
		prop.freeze = true
		prop.add_to_group(LOG_GROUP)
		prop.tree_exiting.connect(_on_block_log_exiting)


## Взятое из завала бревно будит остальные: куча оседает, как настоящая.
func _on_block_log_exiting() -> void:
	if not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group(LOG_GROUP):
		if node is RigidBody3D and not node.is_queued_for_deletion():
			(node as RigidBody3D).freeze = false


func _build_stack() -> void:
	var stack: StaticBody3D = SawmillStackScript.new()
	stack.name = "SawmillStack"
	add_child(stack)
	stack.global_position = STACK_POS


func _build_machine() -> void:
	var machine: StaticBody3D = SawmillMachineScript.new()
	machine.name = "SawmillMachine"
	add_child(machine)
	machine.global_position = MACHINE_POS


## Старый грузовик: интерактив поверх визуала VanWreck (тот же разворот).
func _build_van() -> void:
	var van: StaticBody3D = SawmillVanScript.new()
	van.name = "SawmillVan"
	add_child(van)
	van.global_position = VAN_POS
	van.rotation_degrees.y = VAN_YAW_DEG


## Парник — на лесопилке (у дороги, северная обочина): виден и телесный только
## после постройки на верстаке (WorldState.machines_built.has("greenhouse")).
func _build_greenhouse() -> void:
	var greenhouse: Node3D = GreenhousePropScript.new()
	greenhouse.name = "GreenhouseProp"
	add_child(greenhouse)
	greenhouse.global_position = GREENHOUSE_POS


## Двигатель-проп у пилорамы: появляется один раз после расчистки завала.
func _spawn_engine() -> void:
	if not is_inside_tree() or not bool(WorldState.quest_flags.get(StoryScript.FLAG_SAWMILL_CLEARED, false)):
		return
	if bool(WorldState.quest_flags.get(ENGINE_FLAG, false)):
		return
	if get_tree().get_first_node_in_group(ENGINE_GROUP) != null:
		return
	WorldState.quest_flags[ENGINE_FLAG] = true
	var prop: RigidBody3D = PhysPropScript.new()
	prop.set("item_id", ENGINE_ITEM)
	prop.name = "EngineProp"
	add_child(prop)
	prop.global_position = ENGINE_POS
	prop.freeze = true
	prop.add_to_group(ENGINE_GROUP)
	EventBus.notification.emit("У пилорамы лежит двигатель — отнесите его к старому грузовику.")


# ---------------------------------------------------------------------------
# Наполнение локаций (docs/REVIVAL_PLAN.md, Лесопилка)
# ---------------------------------------------------------------------------
## Пропсы — один меш SawmillRevival (1 draw call); гирлянда флажков — WindFlags;
## фонари под навесом, у въезда, на северной обочине и у верстака — ночной пул
## LampPool; крупное получает коробки-коллизии в RevivalColliders.
func _build_revival() -> void:
	if get_node_or_null("SawmillRevival") != null:
		return
	var props: Node3D = SawmillPropsScript.build_revival_props()
	props.name = "SawmillRevival"
	add_child(props)
	var flags := WindFlagsScript.new()
	flags.name = "SawmillFlags"
	add_child(flags)
	flags.call("setup", Vector3(-178.8, 2.55, 63.3), Vector3(-178.8, 2.55, 67.1), 0.28, 9)
	var pool := LampPoolScript.new()
	pool.name = "SawmillLampLights"
	var spots: Array[Vector3] = [
		Vector3(-193.6, 3.05, 59.0), Vector3(-155.8, 2.98, 63.4),
		Vector3(-176.2, 2.94, 55.02), Vector3(-184.38, 2.94, 69.9),
	]
	pool.positions = spots
	pool.pool_size = 4
	pool.light_energy = 2.0
	pool.light_range = 11.0
	pool.max_distance = 32.0
	add_child(pool)
	var label := Label3D.new()
	label.name = "SawmillSign"
	label.text = "ЛЕСОПИЛКА"
	label.font_size = 64
	label.pixel_size = 0.0023
	label.modulate = Color(1.0, 0.93, 0.76)
	label.outline_size = 8
	label.outline_modulate = Color(0.08, 0.06, 0.04)
	label.position = Vector3(-146.09, 1.72, 63.17)
	label.rotation_degrees.y = 90.0
	add_child(label)
	var body := StaticBody3D.new()
	body.name = "RevivalColliders"
	body.collision_layer = 1
	body.collision_mask = 0
	_add_box_shape(body, Vector3(-184.4, 0.45, 64.8), Vector3(1.7, 0.9, 0.8))
	_add_box_shape(body, Vector3(-183.6, 0.55, 67.4), Vector3(1.2, 1.1, 1.2))
	_add_box_shape(body, Vector3(-183.6, 0.55, 68.9), Vector3(2.6, 1.1, 1.2))
	_add_box_shape(body, Vector3(-175.4, 0.43, 64.0), Vector3(0.62, 0.86, 0.62))
	_add_box_shape(body, Vector3(-176.4, 0.43, 65.4), Vector3(0.62, 0.86, 0.62))
	_add_box_shape(body, Vector3(-156.0, 1.5, 63.4), Vector3(0.18, 3.0, 0.18))
	_add_box_shape(body, Vector3(-146.2, 1.0, 63.2), Vector3(0.16, 2.0, 0.16))
	_add_box_shape(body, Vector3(-160.2, 0.9, 74.6), Vector3(0.18, 1.8, 0.18))
	# Новый двор (см. SawmillProps._dressing): поленницы, штабели, бочки, ящики,
	# козлы, костёр, столбы фонарей и гирлянд, чурбак с топором.
	_add_box_shape(body, Vector3(-157.92, 0.56, 53.9), Vector3(4.92, 1.12, 0.8))
	_add_box_shape(body, Vector3(-162.60, 0.82, 64.25), Vector3(5.56, 1.64, 0.8))
	_add_box_shape(body, Vector3(-151.12, 0.56, 64.15), Vector3(4.92, 1.12, 0.8))
	_add_box_shape(body, Vector3(-186.9, 0.56, 72.36), Vector3(0.8, 1.12, 4.28))
	_add_box_shape(body, Vector3(-164.64, 0.56, 76.4), Vector3(4.28, 1.12, 0.8))
	_add_box_shape(body, Vector3(-190.1, 0.43, 66.6), Vector3(0.62, 0.86, 0.62))
	_add_box_shape(body, Vector3(-189.2, 0.43, 67.2), Vector3(0.62, 0.86, 0.62))
	_add_box_shape(body, Vector3(-190.9, 0.5, 57.2), Vector3(0.76, 1.0, 0.74))
	_add_box_shape(body, Vector3(-190.1, 0.25, 56.55), Vector3(0.54, 0.5, 0.52))
	_add_box_shape(body, Vector3(-187.3, 0.5, 67.6), Vector3(2.7, 1.0, 0.9))
	_add_box_shape(body, Vector3(-174.3, 0.4, 71.2), Vector3(0.62, 0.8, 0.62))
	_add_box_shape(body, Vector3(-160.9, 0.27, 66.5), Vector3(0.68, 0.54, 0.68))
	_add_box_shape(body, Vector3(-176.2, 1.5, 54.6), Vector3(0.18, 3.0, 0.18))
	_add_box_shape(body, Vector3(-184.8, 1.5, 69.9), Vector3(0.18, 3.0, 0.18))
	_add_box_shape(body, Vector3(-173.0, 1.4, 67.8), Vector3(0.16, 2.8, 0.16))
	_add_box_shape(body, Vector3(-188.6, 1.5, 65.0), Vector3(0.16, 3.0, 0.16))
	add_child(body)
