extends Node3D
## Живность долины: куры во дворе, зайцы на лугу, бабочки над цветами,
## стрекозы над ручьём и кот на скамейке у Деда Степана.
##
## Узел самостоятельный, как ValleyLife: valley.gd создаёт его и отдаёт
## builder (высота рельефа) и player (кого пугаться). Коллизий нет — живность не
## мешает ходить и не перехватывает луч [E].
##
## Бюджет draw calls (HD 8670M): по MultiMesh на кур, зайцев и крылья плюс кот
## из двух мешей — всего 5. Тени не отбрасываются.

const SEED := 70417

# --- Куры ---
const CHICKEN_COUNT := 6
## Свободный пятачок двора: восточнее тропы на дорогу, южнее пикапа.
const CHICKEN_AREA := Rect2(1.8, 12.4, 4.6, 5.6)
const CHICKEN_WALK_SPEED := 0.45
const CHICKEN_RUN_SPEED := 2.2
const CHICKEN_SCARE_RADIUS := 2.0
## Оперение: белое, рыжее, палевое (множитель цвета вершин).
const CHICKEN_TINTS: Array[Color] = [
	Color(1.0, 1.0, 1.0), Color(0.82, 0.52, 0.30), Color(0.95, 0.80, 0.55),
]

# --- Зайцы ---
const RABBIT_HOMES: Array[Vector2] = [
	Vector2(-17.0, 12.0), Vector2(-11.0, 27.0), Vector2(12.0, 31.0), Vector2(-21.0, -9.0),
]
const RABBIT_SCARE_RADIUS := 7.0
const RABBIT_ROAM := 4.0
## Дальше этого от норки заяц не убегает.
const RABBIT_LEASH := 11.0
const RABBIT_HOP_TIME := 0.38

# --- Насекомые ---
const BUTTERFLY_HOMES: Array[Vector2] = [
	Vector2(-4.2, 8.4), Vector2(3.6, 7.8), Vector2(6.6, 6.2), Vector2(-6.6, 7.0),
	Vector2(-8.6, 5.6), Vector2(-8.4, -5.8), Vector2(-10.6, 5.8), Vector2(1.2, 19.6),
	Vector2(4.4, 27.0), Vector2(1.8, -14.6),
]
const BUTTERFLY_COLORS: Array[Color] = [
	Color(1.0, 0.62, 0.12), Color(1.0, 0.92, 0.35), Color(0.96, 0.97, 1.0),
	Color(0.45, 0.62, 1.0), Color(0.95, 0.40, 0.25),
]
const DRAGONFLY_HOMES: Array[Vector2] = [
	Vector2(-6.0, -20.0), Vector2(2.5, -19.4), Vector2(8.0, -20.6),
]
const DRAGONFLY_COLOR := Color(0.25, 0.85, 0.80)

# --- Кот ---
## Скамейка перед домом Степана (см. ValleyBuilder._build_stepan_yard).
const CAT_POSITION := Vector3(23.4, 0.50, 15.45)

## Границы суток, когда куры и насекомые бодрствуют.
const WAKE_TIME := 0.23
const SLEEP_TIME := 0.77

var builder: Node
var player: Node3D

var _rng := RandomNumberGenerator.new()
var _clock := 0.0
var _chickens: Array[Dictionary] = []
var _rabbits: Array[Dictionary] = []
var _chicken_mm: MultiMesh
var _rabbit_mm: MultiMesh
var _wing_mm: MultiMesh
var _cat_head: MeshInstance3D
var _cat_tail: MeshInstance3D


func _ready() -> void:
	_rng.seed = SEED
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	_build_chickens(material)
	_build_rabbits(material)
	_build_insects()
	_build_cat(material)
	_process(0.0)


func _process(delta: float) -> void:
	_clock += delta
	var time := WorldState.time_of_day
	var awake := time > WAKE_TIME and time < SLEEP_TIME
	_update_chickens(delta, awake)
	_update_rabbits(delta)
	_update_insects(awake)
	_update_cat()


# ---------------------------------------------------------------------------
# Куры
# ---------------------------------------------------------------------------

func _build_chickens(material: Material) -> void:
	var white := Color(0.94, 0.91, 0.84)
	var orange := Color(0.93, 0.62, 0.15)
	var red := Color(0.82, 0.14, 0.12)
	var dark := Color(0.10, 0.08, 0.07)
	var tool := _begin()
	_blob(tool, Vector3(0.0, 0.22, 0.0), Vector3(0.11, 0.11, 0.15), white)
	_blob(tool, Vector3(0.0, 0.31, -0.14), Vector3(0.05, 0.09, 0.06), white.darkened(0.15))
	_blob(tool, Vector3(0.0, 0.36, 0.12), Vector3(0.062, 0.07, 0.065), white)
	_blob(tool, Vector3(0.0, 0.44, 0.12), Vector3(0.015, 0.035, 0.045), red)
	_blob(tool, Vector3(0.0, 0.355, 0.195), Vector3(0.022, 0.018, 0.038), orange)
	for side in [-1.0, 1.0]:
		_blob(tool, Vector3(0.048 * side, 0.375, 0.15), Vector3(0.014, 0.014, 0.014), dark)
		_blob(tool, Vector3(0.10 * side, 0.23, -0.01), Vector3(0.03, 0.07, 0.11), white.darkened(0.08))
		_blob(tool, Vector3(0.045 * side, 0.07, 0.0), Vector3(0.013, 0.08, 0.013), orange)
		_blob(tool, Vector3(0.045 * side, 0.008, 0.03), Vector3(0.028, 0.009, 0.05), orange)
	_chicken_mm = _multimesh("Chickens", _commit(tool, material), CHICKEN_COUNT)

	for i in CHICKEN_COUNT:
		var spot := _chicken_spot()
		_chickens.append({
			"pos": spot, "target": spot, "yaw": _rng.randf() * TAU,
			"wait": _rng.randf_range(0.0, 3.0), "peck": true, "fleeing": false,
			# Первая птица — петух: крупнее и ярче.
			"scale": 1.25 if i == 0 else _rng.randf_range(0.9, 1.05),
		})
		_chicken_mm.set_instance_color(i,
			Color(0.75, 0.32, 0.16) if i == 0 else CHICKEN_TINTS[i % CHICKEN_TINTS.size()])


func _chicken_spot() -> Vector2:
	return Vector2(
		_rng.randf_range(CHICKEN_AREA.position.x, CHICKEN_AREA.end.x),
		_rng.randf_range(CHICKEN_AREA.position.y, CHICKEN_AREA.end.y))


func _update_chickens(delta: float, awake: bool) -> void:
	for i in _chickens.size():
		var hen: Dictionary = _chickens[i]
		var pos: Vector2 = hen.pos
		var target: Vector2 = hen.target
		var threat := _player_offset(pos)
		if threat.length() < CHICKEN_SCARE_RADIUS:
			var away := pos - threat.normalized() * 1.8
			target = away.clamp(CHICKEN_AREA.position, CHICKEN_AREA.end)
			# Зажали в углу — прорываемся в другое место загона.
			if target.distance_to(pos) < 0.4:
				target = hen.target if hen.fleeing else _chicken_spot()
			hen.fleeing = true
		var speed: float = CHICKEN_RUN_SPEED if hen.fleeing else CHICKEN_WALK_SPEED
		var moving: bool = pos.distance_to(target) > 0.05 and (awake or hen.fleeing)
		if moving:
			var step := target - pos
			hen.yaw = lerp_angle(hen.yaw, atan2(step.x, step.y), minf(delta * 12.0, 1.0))
			pos = pos.move_toward(target, speed * delta)
		else:
			hen.fleeing = false
			hen.wait -= delta
			if awake and hen.wait <= 0.0:
				target = _chicken_spot()
				hen.wait = _rng.randf_range(1.5, 5.0)
				hen.peck = _rng.randf() < 0.7
		hen.pos = pos
		hen.target = target

		var lift := 0.0
		var pitch := 0.0
		if moving:
			lift = absf(sin(_clock * speed * 14.0 + i)) * 0.025
		elif not awake:
			lift = -0.09    # спит, поджав лапы
		elif hen.peck:
			pitch = maxf(sin(_clock * 7.0 + i * 1.7), 0.0) * 0.75
		_chicken_mm.set_instance_transform(i,
			_pose(pos, hen.yaw, pitch, lift, hen.scale))


# ---------------------------------------------------------------------------
# Зайцы
# ---------------------------------------------------------------------------

func _build_rabbits(material: Material) -> void:
	var fur := Color(0.60, 0.50, 0.40)
	var tool := _begin()
	_blob(tool, Vector3(0.0, 0.17, -0.03), Vector3(0.11, 0.12, 0.18), fur)
	_blob(tool, Vector3(0.0, 0.29, 0.15), Vector3(0.08, 0.08, 0.09), fur)
	_blob(tool, Vector3(0.0, 0.21, -0.21), Vector3(0.055, 0.055, 0.055), Color(0.97, 0.95, 0.90))
	for side in [-1.0, 1.0]:
		_blob(tool, Vector3(0.038 * side, 0.43, 0.11), Vector3(0.022, 0.11, 0.035), fur.lightened(0.1))
		_blob(tool, Vector3(0.062 * side, 0.31, 0.20), Vector3(0.016, 0.016, 0.016), Color(0.08, 0.06, 0.05))
		_blob(tool, Vector3(0.075 * side, 0.04, -0.06), Vector3(0.035, 0.04, 0.11), fur.darkened(0.1))
		_blob(tool, Vector3(0.05 * side, 0.05, 0.12), Vector3(0.025, 0.06, 0.035), fur.darkened(0.1))
	_rabbit_mm = _multimesh("Rabbits", _commit(tool, material), RABBIT_HOMES.size())

	for i in RABBIT_HOMES.size():
		var home := RABBIT_HOMES[i]
		_rabbits.append({
			"from": home, "to": home, "t": 1.0, "yaw": _rng.randf() * TAU,
			"wait": _rng.randf_range(0.5, 4.0),
		})
		_rabbit_mm.set_instance_color(i, Color.WHITE)


func _update_rabbits(delta: float) -> void:
	for i in _rabbits.size():
		var rabbit: Dictionary = _rabbits[i]
		var home := RABBIT_HOMES[i]
		rabbit.t = minf(rabbit.t + delta / RABBIT_HOP_TIME, 1.0)
		rabbit.wait -= delta
		if rabbit.t >= 1.0:
			var pos: Vector2 = rabbit.to
			var threat := _player_offset(pos)
			var scared := threat.length() < RABBIT_SCARE_RADIUS
			if scared or rabbit.wait <= 0.0:
				var next: Vector2
				if scared:
					next = pos - threat.normalized() * 1.5
					next = home + (next - home).limit_length(RABBIT_LEASH)
				else:
					next = home + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf() * RABBIT_ROAM
					next = pos + (next - pos).limit_length(0.8)
					rabbit.wait = _rng.randf_range(1.0, 5.0)
				if next.distance_to(pos) > 0.05:
					rabbit.from = pos
					rabbit.to = next
					rabbit.t = 0.0
					rabbit.yaw = atan2(next.x - pos.x, next.y - pos.y)
		var at: Vector2 = (rabbit.from as Vector2).lerp(rabbit.to, rabbit.t)
		var arc := sin(rabbit.t * PI)
		_rabbit_mm.set_instance_transform(i,
			_pose(at, rabbit.yaw, -arc * 0.25, arc * 0.22, 1.0))


# ---------------------------------------------------------------------------
# Бабочки и стрекозы: по два крыла-инстанса на насекомое
# ---------------------------------------------------------------------------

func _build_insects() -> void:
	var tool := _begin()
	tool.set_color(Color.WHITE)
	tool.set_normal(Vector3.UP)
	for point: Vector3 in [
		Vector3(0.0, 0.0, 0.02), Vector3(0.11, 0.0, 0.09), Vector3(0.09, 0.0, -0.01),
		Vector3(0.0, 0.0, 0.01), Vector3(0.09, 0.0, -0.01), Vector3(0.06, 0.0, -0.08),
	]:
		tool.add_vertex(point)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	var count := BUTTERFLY_HOMES.size() + DRAGONFLY_HOMES.size()
	_wing_mm = _multimesh("Insects", _commit(tool, material), count * 2)
	for i in count:
		var color := DRAGONFLY_COLOR
		if i < BUTTERFLY_HOMES.size():
			color = BUTTERFLY_COLORS[i % BUTTERFLY_COLORS.size()]
		_wing_mm.set_instance_color(i * 2, color)
		_wing_mm.set_instance_color(i * 2 + 1, color)


func _update_insects(awake: bool) -> void:
	var holder := get_node("Insects") as MultiMeshInstance3D
	holder.visible = awake
	if not awake:
		return
	var butterflies := BUTTERFLY_HOMES.size()
	for i in butterflies + DRAGONFLY_HOMES.size():
		var dragonfly := i >= butterflies
		var phase := i * 2.39
		var t := _clock * (1.6 if dragonfly else 0.55) + phase
		var home := DRAGONFLY_HOMES[i - butterflies] if dragonfly else BUTTERFLY_HOMES[i]
		var reach := Vector2(2.6, 0.7) if dragonfly else Vector2(1.3, 1.3)
		var offset := Vector2(sin(t * 0.7) * reach.x, sin(t * 1.13 + phase) * reach.y)
		var velocity := Vector2(cos(t * 0.7) * 0.7 * reach.x, cos(t * 1.13 + phase) * 1.13 * reach.y)
		var at := home + offset
		var height := 0.45 if dragonfly else 0.65 + sin(t * 2.3) * 0.25
		var origin := Vector3(at.x, maxf(_ground(at), 0.0) + height + sin(t * 9.0) * 0.03, at.y)
		var body := Transform3D(Basis(Vector3.UP, atan2(velocity.x, velocity.y)), origin)
		var flap := sin(_clock * (38.0 if dragonfly else 13.0) + phase) * (0.35 if dragonfly else 0.95)
		var shape := Basis.from_scale(Vector3(1.7, 1.0, 0.45) if dragonfly else Vector3.ONE)
		for side in 2:
			var mirror := 1.0 if side == 0 else -1.0
			var wing := Basis.from_scale(Vector3(mirror, 1.0, 1.0)) * Basis(Vector3.BACK, flap) * shape
			_wing_mm.set_instance_transform(i * 2 + side, body * Transform3D(wing, Vector3.ZERO))


# ---------------------------------------------------------------------------
# Кот
# ---------------------------------------------------------------------------

func _build_cat(material: Material) -> void:
	var fur := Color(0.86, 0.52, 0.22)
	var cat := Node3D.new()
	cat.name = "Cat"
	cat.position = CAT_POSITION
	add_child(cat)

	var tool := _begin()
	_blob(tool, Vector3(0.0, 0.13, -0.02), Vector3(0.11, 0.13, 0.15), fur)
	_blob(tool, Vector3(0.0, 0.17, 0.08), Vector3(0.07, 0.11, 0.07), Color(0.97, 0.90, 0.78))
	for side in [-1.0, 1.0]:
		_blob(tool, Vector3(0.05 * side, 0.03, 0.14), Vector3(0.032, 0.03, 0.05), fur)
	_part(cat, _commit(tool, material))

	tool = _begin()
	_blob(tool, Vector3.ZERO, Vector3(0.09, 0.08, 0.08), fur)
	for side in [-1.0, 1.0]:
		_blob(tool, Vector3(0.05 * side, 0.08, 0.0), Vector3(0.028, 0.045, 0.02), fur.darkened(0.2))
		_blob(tool, Vector3(0.033 * side, 0.015, 0.074), Vector3(0.015, 0.018, 0.01), Color(0.35, 0.60, 0.20))
	_blob(tool, Vector3(0.0, -0.018, 0.08), Vector3(0.012, 0.01, 0.01), Color(0.80, 0.40, 0.40))
	_cat_head = _part(cat, _commit(tool, material))
	_cat_head.position = Vector3(0.0, 0.32, 0.09)

	tool = _begin()
	_blob(tool, Vector3(0.0, 0.0, -0.13), Vector3(0.032, 0.032, 0.15), fur.darkened(0.15))
	_cat_tail = _part(cat, _commit(tool, material))
	_cat_tail.position = Vector3(0.0, 0.05, -0.14)


## Хвост лениво ходит из стороны в сторону, голова следит за подошедшим игроком.
func _update_cat() -> void:
	_cat_tail.rotation = Vector3(0.12, sin(_clock * 1.4) * 0.7, 0.0)
	var yaw := 0.0
	var offset := _player_offset(Vector2(CAT_POSITION.x, CAT_POSITION.z))
	if offset.length() < 5.0:
		yaw = clampf(atan2(offset.x, offset.y), -1.3, 1.3)
	_cat_head.rotation.y = lerp_angle(_cat_head.rotation.y, yaw, 0.08)


# ---------------------------------------------------------------------------
# Общее
# ---------------------------------------------------------------------------

## Вектор от точки до игрока по земле; без игрока — «бесконечно далеко».
func _player_offset(from: Vector2) -> Vector2:
	if not is_instance_valid(player):
		return Vector2(1000.0, 0.0)
	var at := player.global_position
	return Vector2(at.x, at.z) - from


func _ground(point: Vector2) -> float:
	if builder != null and builder.has_method("terrain_height"):
		return float(builder.call("terrain_height", point.x, point.y))
	return 0.0


func _pose(at: Vector2, yaw: float, pitch: float, lift: float, size: float) -> Transform3D:
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	return Transform3D(basis.scaled(Vector3.ONE * size), Vector3(at.x, _ground(at) + lift, at.y))


func _begin() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


## Низкополигональный эллипсоид одного цвета — кирпичик всех зверей.
func _blob(tool: SurfaceTool, center: Vector3, radius: Vector3, color: Color) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 7
	sphere.rings = 3
	var arrays := sphere.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		tool.set_color(color)
		tool.set_normal((normals[index] / radius).normalized())
		tool.add_vertex(center + vertices[index] * radius)


func _commit(tool: SurfaceTool, material: Material) -> ArrayMesh:
	var mesh := tool.commit()
	mesh.surface_set_material(0, material)
	return mesh


func _multimesh(node_name: String, mesh: Mesh, count: int) -> MultiMesh:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = count
	# Звери двигаются каждый кадр: фиксированные границы вместо пересчёта.
	multimesh.custom_aabb = AABB(Vector3(-35.0, -3.0, -35.0), Vector3(70.0, 10.0, 75.0))
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return multimesh


func _part(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance
