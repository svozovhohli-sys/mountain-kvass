extends Node3D
## Лесопилка за западным тоннелем (x -120..-236, z 19..99): плоская земля и
## дорога за сеткой долины, двор с навесом-пилорамой, штабель брёвен и завал
## из 16 брёвен-пропов поперёк дороги (расчищается в штабель — Story.FLAG_SAWMILL_CLEARED).
##
## Проход к зоне открывает SawmillGate после 50 000 ₽ (act2_done). Визуал двора
## процедурный: SawmillProps (1 меш), лес — один MultiMesh, брёвна завала —
## физические пропы PhysProp (их можно взять руками, увезти тачкой/пикапом).

const SawmillPropsScript := preload("res://assets/models/custom/sawmill_props.gd")
const KvassModelsScript := preload("res://assets/models/custom/kvass_models.gd")
const SawmillStackScript := preload("res://world/sawmill/sawmill_stack.gd")
const SawmillMachineScript := preload("res://world/sawmill/sawmill_machine.gd")
const SawmillVanScript := preload("res://world/sawmill/sawmill_van.gd")
const PhysPropScript := preload("res://entities/physics/phys_prop.gd")
const StoryScript := preload("res://core/story.gd")

## Границы зоны (вплотную к сетке долины, которая кончается на x = -120).
const NEAR_X := -120.0
const FAR_X := -236.0
const GROUND_MIN_Z := 19.0
const GROUND_MAX_Z := 99.0
const ROAD_START_X := -85.0
const ROAD_END_X := -182.0
const ROAD_Z := 59.0
const ROAD_WIDTH := 6.0

## Завал брёвен поперёк дороги у въезда во двор.
const BLOCK_X := -140.0
const LOG_GROUP := "sawmill_block_log"
const BLOCK_LOG_ITEM := "pine_wood"
const BLOCK_LOG_COUNT := 16
## Слои завала: [x-смещение к центру, z-смещение, сдвиг по y]; 7+5+3+1 = 16.
const BLOCKAGE_LAYOUT: Array = [
	[-0.24, -3.2, 0.26], [0.22, -2.14, 0.26], [-0.18, -1.06, 0.26], [0.25, 0.0, 0.26],
	[-0.2, 1.06, 0.26], [0.22, 2.14, 0.26], [-0.24, 3.22, 0.26],
	[0.2, -2.4, 0.74], [-0.22, -1.2, 0.74], [0.16, 0.0, 0.74],
	[-0.2, 1.2, 0.74], [0.18, 2.4, 0.74],
	[0.14, -1.2, 1.2], [-0.14, 0.0, 1.2], [0.12, 1.2, 1.2],
	[-0.05, 0.0, 1.64],
]
## Штабель брёвен и нерабочий грузовик во дворе.
const STACK_POS := Vector3(-183.0, 0.0, 67.0)
const VAN_POS := Vector3(-168.0, 0.0, 69.0)
const VAN_YAW_DEG := 28.0
const SHED_POS := Vector3(-198.0, 0.0, 59.0)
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
const ROAD_COLOR := Color(0.36, 0.32, 0.26)
const FOREST_TREES := 26


func _ready() -> void:
	_build_ground()
	_build_road()
	_build_yard()
	_build_forest()
	_build_yard_colliders()
	_build_blockage()
	_build_stack()
	_build_machine()
	_build_van()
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
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(GROUND_COLOR)
	var instance := MeshInstance3D.new()
	instance.name = "SawmillGround"
	instance.mesh = mesh
	instance.position = center + Vector3(0.0, -size.y * 0.5, 0.0)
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


func _build_road() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(ROAD_START_X - ROAD_END_X, 0.04, ROAD_WIDTH)
	mesh.material = _mat(ROAD_COLOR)
	var instance := MeshInstance3D.new()
	instance.name = "SawmillRoad"
	instance.mesh = mesh
	# Верх полотна на 0.008 — как у дороги долины и города.
	instance.position = Vector3((ROAD_START_X + ROAD_END_X) * 0.5, -0.012, ROAD_Z)
	add_child(instance)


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


## Лес вокруг двора: один MultiMesh елей (1 draw call), двор и дорога свободны.
func _build_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED
	var transforms: Array[Transform3D] = []
	var attempts := 0
	while transforms.size() < FOREST_TREES and attempts < 600:
		attempts += 1
		var x := rng.randf_range(FAR_X + 4.0, NEAR_X - 4.0)
		var z := rng.randf_range(GROUND_MIN_Z + 4.0, GROUND_MAX_Z - 4.0)
		# Двор, дорога, завал и подъезд к нему свободны.
		if x > -212.0 and x < -128.0 and z > 40.0 and z < 82.0:
			continue
		if absf(z - ROAD_Z) < 8.0 and x > -214.0:
			continue
		var scale_f := rng.randf_range(0.85, 1.2)
		transforms.append(Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scale_f),
			Vector3(x, 0.0, z)))
	if transforms.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = KvassModelsScript.make_pine_tree_mesh()
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = "SawmillForest"
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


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
	_add_box_shape(body, VAN_POS, Vector3(4.4, 2.2, 1.9), VAN_YAW_DEG)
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

## 16 брёвен-пропов поперёк дороги: заморожены, чтобы куча не раскатилась до
## игрока; берутся [E] как обычный проп pine_wood (руки/тачка/кузов — в штабель).
func _build_blockage() -> void:
	var holder := Node3D.new()
	holder.name = "Blockage"
	add_child(holder)
	for index in BLOCKAGE_LAYOUT.size():
		var spec: Array = BLOCKAGE_LAYOUT[index]
		var prop: RigidBody3D = PhysPropScript.new()
		prop.set("item_id", BLOCK_LOG_ITEM)
		prop.name = "BlockLog_%02d" % (index + 1)
		holder.add_child(prop)
		prop.global_position = Vector3(
			BLOCK_X + float(spec[0]), float(spec[2]), ROAD_Z + float(spec[1]))
		prop.scale = Vector3.ONE * 1.75
		prop.freeze = true
		prop.add_to_group(LOG_GROUP)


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


func _mat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	return material
