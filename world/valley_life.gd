class_name ValleyLife
extends Node3D
## «Живость» долины: облака в небе, птицы, вечерние светлячки и фонари.
##
## Узел самостоятельный: valley.gd (или другой дирижёр) добавляет его в сцену и
## раз в кадр зовёт set_day_time(WorldState.time_of_day). Всё остальное — внутри.
## Позиции фонарей и зоны светлячков либо крутятся в инспекторе, либо приходят
## через setup() — например, из координат ValleyBuilder.
##
## День/ночь: t — 0..1 игровых суток. День = DAY_START..DAY_END (0.25..0.72),
## остальное — вечер/ночь. На границах DUSK_FADE-переход, поэтому фонари и
## светлячки включаются мягко, а не щелчком; сами значения света ещё и
## догоняют цель через exp-сглаживание в _process.
##
## Бюджет draw calls (HD 8670M): облака — 1 MultiMeshInstance3D, птицы —
## 1 MultiMeshInstance3D, светлячки — 2 CPUParticles3D (ручей + грядки).
## Меши и материалы общие, все эффекты с cast_shadow = OFF: небо не отбрасывает
## тени и не тянет за собой лишние шейдерные проходы.
##
## Почему MultiMesh для облаков и птиц: 7 облаков и 10 крыльев отдельными
## MeshInstance3D — это 17 draw calls на декорации, которые почти не меняются.
## Здесь — 2 draw calls, а матрицы 7 и 10 инстансов обновляются в _process
## (десяток set_instance_transform за кадр — дешевле одного лишнего материала).

# --- Суточный цикл ---
const DAY_START := 0.25
const DAY_END := 0.72
## Ширина мягкого перехода на рассвете и закате (в долях суток). При 0.05
## утренние 0.30 (стартовое время долины) — уже полный день.
const DUSK_FADE := 0.05
const DEFAULT_DAY_TIME := 0.30

# --- Координаты по умолчанию (локальные для долины) ---
const DEFAULT_PORCH_LIGHT := Vector3(0.0, 2.7, 5.5)
const DEFAULT_SHOP_LIGHT := Vector3(7.0, 3.2, 57.5)
const DEFAULT_FIREFLY_ZONE := Vector3(0.0, 0.9, -18.5)
## Грядки: тот же вечерний «планктон» светится и над огородом.
const DEFAULT_GARDEN_FIREFLIES := Vector3(-9.6, 0.9, 0.0)

# --- Облака ---
const CLOUD_COUNT := 7
const CLOUD_HALF_WIDTH := 140.0
## Позиция центра облака, м. Тело облака ±3 м — остаётся в полосе 42..54.
const CLOUD_MIN_HEIGHT := 45.0
const CLOUD_MAX_HEIGHT := 51.0
const CLOUD_MIN_Z := -85.0
const CLOUD_MAX_Z := 85.0
const CLOUD_MIN_SPEED := 0.35
const CLOUD_MAX_SPEED := 1.05
const CLOUD_SEED := 90210

# --- Птицы ---
const BIRD_COUNT := 5
const BIRD_ORBIT_CENTER := Vector3(0.0, 0.0, 5.0)
const BIRD_MIN_ALTITUDE := 22.0
const BIRD_MAX_ALTITUDE := 32.0
const BIRD_MIN_RADIUS := 15.0
const BIRD_MAX_RADIUS := 38.0
const BIRD_MIN_ORBIT_SPEED := 0.055
const BIRD_MAX_ORBIT_SPEED := 0.105
const BIRD_FLAP_AMPLITUDE := 0.32
const BIRD_FLAP_BASE := 0.12
const BIRD_SEED := 20261226

# --- Светлячки и фонари ---
## 14 у ручья + 10 у грядок = 24 частицы: живой вечер за цену одного костра.
const FIREFLY_STREAM_AMOUNT := 14
const FIREFLY_GARDEN_AMOUNT := 10
const FIREFLY_RESPONSE := 2.0
## Ниже этой яркости эмиттеры выключаются совсем — днём частицы не считаются.
const FIREFLY_OFF_THRESHOLD := 0.02
const LAMP_COLOR := Color(1.0, 0.78, 0.45)
const LAMP_MAX_ENERGY := 1.4
const LAMP_RANGE := 9.0
const LAMP_RESPONSE := 4.0
const LAMP_VISIBLE_ENERGY := 0.01
## Фонарь в сарае-мастерской (под лампой из ValleyBuilder._build_shed). Горит и
## днём вполсилы: под навесом тень, а верстак и полки должны читаться.
const SHED_LIGHT_POSITION := Vector3(11.0, 2.1, -12.0)
const SHED_DAY_ENERGY := 0.35
const SHED_NIGHT_ENERGY := 1.2
const SHED_LIGHT_RANGE := 6.0

@export var porch_light_position: Vector3 = DEFAULT_PORCH_LIGHT
@export var shop_light_position: Vector3 = DEFAULT_SHOP_LIGHT
@export var firefly_zone_position: Vector3 = DEFAULT_FIREFLY_ZONE
@export var garden_firefly_position: Vector3 = DEFAULT_GARDEN_FIREFLIES
@export_range(0.0, 1.0) var initial_day_time := DEFAULT_DAY_TIME

var _clouds: MultiMeshInstance3D
var _birds: MultiMeshInstance3D
var _stream_fireflies: CPUParticles3D
var _garden_fireflies: CPUParticles3D
var _firefly_material: StandardMaterial3D
var _porch_light: OmniLight3D
var _shop_light: OmniLight3D
var _shed_light: OmniLight3D

var _cloud_x: PackedFloat32Array = PackedFloat32Array()
var _cloud_y: PackedFloat32Array = PackedFloat32Array()
var _cloud_z: PackedFloat32Array = PackedFloat32Array()
var _cloud_speed: PackedFloat32Array = PackedFloat32Array()
var _cloud_yaw: PackedFloat32Array = PackedFloat32Array()
var _cloud_scale: PackedVector3Array = PackedVector3Array()

var _bird_angle: PackedFloat32Array = PackedFloat32Array()
var _bird_radius: PackedFloat32Array = PackedFloat32Array()
var _bird_altitude: PackedFloat32Array = PackedFloat32Array()
var _bird_speed: PackedFloat32Array = PackedFloat32Array()
var _bird_flap_speed: PackedFloat32Array = PackedFloat32Array()
var _bird_flap_phase: PackedFloat32Array = PackedFloat32Array()

var _clock := 0.0
var _day_time := DEFAULT_DAY_TIME
var _lamp_energy := 0.0
var _lamp_target := 0.0
var _firefly_strength := 0.0
var _firefly_target := 0.0


func _ready() -> void:
	_build_clouds()
	_build_birds()
	_build_fireflies()
	_build_lights()

	# Стартовое состояние ставим сразу, без плавного разгона из нуля: если сцена
	# загрузилась вечером, фонари уже горят в первом кадре.
	set_day_time(initial_day_time)
	_lamp_energy = _lamp_target
	_firefly_strength = _firefly_target
	_apply_visual_state()


func _process(delta: float) -> void:
	_clock += delta
	_update_clouds(delta)
	_update_birds(delta)

	_lamp_energy = _ease_toward(_lamp_energy, _lamp_target, LAMP_RESPONSE, delta)
	_firefly_strength = _ease_toward(_firefly_strength, _firefly_target, FIREFLY_RESPONSE, delta)
	_apply_visual_state()


# ---------------------------------------------------------------------------
# Публичный API
# ---------------------------------------------------------------------------

## t — время суток 0..1 (0.0 = полночь, 0.5 = полдень). Фонари и светлячки
## включаются только вне дня (0.25..0.72), с мягкими краями на рассвете/закате.
func set_day_time(t: float) -> void:
	_day_time = clampf(t, 0.0, 1.0)
	var night := _night_factor(_day_time)
	_lamp_target = night * LAMP_MAX_ENERGY
	_firefly_target = night


## Позиции в координатах долины (локальные для этого узла). Можно звать до и
## после _ready: готовые узлы переезжают на новые места без пересборки.
func setup(porch_position: Vector3, shop_position: Vector3, firefly_position: Vector3) -> void:
	porch_light_position = porch_position
	shop_light_position = shop_position
	firefly_zone_position = firefly_position

	if _porch_light != null:
		_porch_light.position = porch_light_position
	if _shop_light != null:
		_shop_light.position = shop_light_position
	if _stream_fireflies != null:
		_stream_fireflies.position = firefly_zone_position


## 1.0 — глубокая ночь, 0.0 — полный день. Днём светлячки и фонари выключены.
func get_night_factor() -> float:
	return _night_factor(_day_time)


# ---------------------------------------------------------------------------
# Облака
# ---------------------------------------------------------------------------

func _build_clouds() -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _cloud_mesh()
	multimesh.instance_count = CLOUD_COUNT
	# Облака плывут через всю долину: AABB с запасом, чтобы движок не пересчитывал
	# границы при каждом set_instance_transform.
	multimesh.custom_aabb = AABB(
		Vector3(-CLOUD_HALF_WIDTH - 20.0, CLOUD_MIN_HEIGHT - 12.0, CLOUD_MIN_Z - 16.0),
		Vector3(
			(CLOUD_HALF_WIDTH + 20.0) * 2.0,
			(CLOUD_MAX_HEIGHT - CLOUD_MIN_HEIGHT) + 24.0,
			(CLOUD_MAX_Z - CLOUD_MIN_Z) + 32.0,
		)
	)

	_clouds = MultiMeshInstance3D.new()
	_clouds.name = "Clouds"
	_clouds.multimesh = multimesh
	_clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_clouds)

	var rng := RandomNumberGenerator.new()
	rng.seed = CLOUD_SEED
	for index in CLOUD_COUNT:
		_cloud_x.append(rng.randf_range(-CLOUD_HALF_WIDTH, CLOUD_HALF_WIDTH))
		_cloud_y.append(rng.randf_range(CLOUD_MIN_HEIGHT, CLOUD_MAX_HEIGHT))
		_cloud_z.append(rng.randf_range(CLOUD_MIN_Z, CLOUD_MAX_Z))
		_cloud_speed.append(rng.randf_range(CLOUD_MIN_SPEED, CLOUD_MAX_SPEED))
		_cloud_yaw.append(rng.randf() * TAU)
		_cloud_scale.append(Vector3(
			rng.randf_range(0.80, 1.35),
			rng.randf_range(0.75, 1.10),
			rng.randf_range(0.85, 1.30),
		))
		_write_cloud_transform(index)


## Одно облако = 4 сплющенных низкополигональных сферы, слитых в один меш.
## Все 7 облаков инстансят его через MultiMesh, поэтому материал и геометрия
## существуют в единственном экземпляре.
func _cloud_mesh() -> ArrayMesh:
	var lobe := SphereMesh.new()
	lobe.radius = 1.0
	lobe.height = 2.0
	lobe.radial_segments = 8
	lobe.rings = 4

	# [смещение сферы, её радиус по осям]: широкая база и пара «шапок».
	var lobes := [
		[Vector3(0.0, 0.0, 0.0), Vector3(5.4, 2.5, 4.2)],
		[Vector3(4.1, -0.25, 0.4), Vector3(3.6, 1.8, 3.0)],
		[Vector3(-4.3, -0.15, -0.5), Vector3(3.3, 1.7, 2.8)],
		[Vector3(0.6, 1.0, -2.1), Vector3(2.8, 1.5, 2.3)],
	]

	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for entry in lobes:
		var transform := Transform3D(Basis.from_scale(entry[1]), entry[0])
		tool.append_from(lobe, 0, transform)

	var mesh := tool.commit()
	mesh.surface_set_material(0, _cloud_material())
	return mesh


func _cloud_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.99, 0.97, 0.93)
	material.roughness = 1.0
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_BACK
	# Мягкий тёплый подсвет: на закате облака не проваливаются в серое, а ночью
	# остаются едва заметными силуэтами, а не чёрными дырами.
	material.emission_enabled = true
	material.emission = Color(0.98, 0.96, 0.92)
	material.emission_energy_multiplier = 0.08
	material.disable_receive_shadows = true
	return material


func _write_cloud_transform(index: int) -> void:
	var basis := Basis(Vector3.UP, _cloud_yaw[index]) * Basis.from_scale(_cloud_scale[index])
	var origin := Vector3(_cloud_x[index], _cloud_y[index], _cloud_z[index])
	_clouds.multimesh.set_instance_transform(index, Transform3D(basis, origin))


func _update_clouds(delta: float) -> void:
	if _clouds == null:
		return
	for index in CLOUD_COUNT:
		_cloud_x[index] = wrapf(
			_cloud_x[index] + _cloud_speed[index] * delta,
			-CLOUD_HALF_WIDTH,
			CLOUD_HALF_WIDTH,
		)
		_write_cloud_transform(index)


# ---------------------------------------------------------------------------
# Птицы
# ---------------------------------------------------------------------------

func _build_birds() -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _bird_mesh()
	# По два инстанса (крыла) на птицу.
	multimesh.instance_count = BIRD_COUNT * 2
	multimesh.custom_aabb = AABB(
		Vector3(-BIRD_MAX_RADIUS - 4.0, BIRD_MIN_ALTITUDE - 2.0, BIRD_ORBIT_CENTER.z - BIRD_MAX_RADIUS - 4.0),
		Vector3(
			(BIRD_MAX_RADIUS + 4.0) * 2.0,
			(BIRD_MAX_ALTITUDE - BIRD_MIN_ALTITUDE) + 4.0,
			(BIRD_MAX_RADIUS + 4.0) * 2.0,
		)
	)

	_birds = MultiMeshInstance3D.new()
	_birds.name = "Birds"
	_birds.multimesh = multimesh
	_birds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_birds)

	var rng := RandomNumberGenerator.new()
	rng.seed = BIRD_SEED
	for index in BIRD_COUNT:
		_bird_angle.append(rng.randf() * TAU)
		_bird_radius.append(rng.randf_range(BIRD_MIN_RADIUS, BIRD_MAX_RADIUS))
		_bird_altitude.append(rng.randf_range(BIRD_MIN_ALTITUDE, BIRD_MAX_ALTITUDE))
		var speed := rng.randf_range(BIRD_MIN_ORBIT_SPEED, BIRD_MAX_ORBIT_SPEED)
		if rng.randf() < 0.35:
			speed = -speed
		_bird_speed.append(speed)
		_bird_flap_speed.append(rng.randf_range(3.2, 4.8))
		_bird_flap_phase.append(rng.randf() * TAU)

	_update_birds(0.0)


## Крыло — один плоский треугольник, симметричный по Z. Второе крыло — тот же
## меш, повёрнутый на 180°: зеркалить геометрию не нужно.
func _bird_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.add_vertex(Vector3(0.0, 0.0, 0.30))
	tool.add_vertex(Vector3(0.0, 0.0, -0.30))
	tool.add_vertex(Vector3(0.95, 0.10, 0.0))
	tool.generate_normals()

	var mesh := tool.commit()
	mesh.surface_set_material(0, _bird_material())
	return mesh


func _bird_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.11, 0.12, 0.14)
	# Вид снизу важнее нормалей: силуэт должен читаться с обеих сторон.
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_receive_shadows = true
	return material


func _update_birds(delta: float) -> void:
	if _birds == null:
		return

	for index in BIRD_COUNT:
		var angle := _bird_angle[index] + _bird_speed[index] * delta
		_bird_angle[index] = angle

		var radius := _bird_radius[index]
		var origin := BIRD_ORBIT_CENTER + Vector3(
			cos(angle) * radius,
			_bird_altitude[index],
			sin(angle) * radius,
		)
		# Курс — касательная к окружности; при отрицательной скорости летим вспять.
		var heading := Vector3(-sin(angle), 0.0, cos(angle)) * signf(_bird_speed[index])
		var yaw := atan2(heading.x, heading.z)
		var bird := Transform3D(Basis(Vector3.UP, yaw), origin)

		var flap := BIRD_FLAP_BASE + sin(_clock * _bird_flap_speed[index] + _bird_flap_phase[index]) * BIRD_FLAP_AMPLITUDE
		# Вращение вокруг локальной оси полёта (Z) поднимает кончик крыла.
		var right := bird * Transform3D(Basis(Vector3.BACK, flap), Vector3.ZERO)
		var left := bird * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.BACK, flap), Vector3.ZERO)
		_birds.multimesh.set_instance_transform(index * 2, right)
		_birds.multimesh.set_instance_transform(index * 2 + 1, left)


# ---------------------------------------------------------------------------
# Светлячки
# ---------------------------------------------------------------------------

func _build_fireflies() -> void:
	_firefly_material = _make_firefly_material()
	var mesh := _firefly_mesh()
	var ramp := _firefly_ramp()

	_stream_fireflies = _make_fireflies(
		"StreamFireflies",
		mesh,
		ramp,
		FIREFLY_STREAM_AMOUNT,
		firefly_zone_position,
		Vector3(5.0, 0.5, 1.6),
	)
	_garden_fireflies = _make_fireflies(
		"GardenFireflies",
		mesh,
		ramp,
		FIREFLY_GARDEN_AMOUNT,
		garden_firefly_position,
		Vector3(3.4, 0.5, 2.4),
	)


func _make_fireflies(node_name: String, mesh: Mesh, ramp: Gradient, amount: int,
		zone: Vector3, extents: Vector3) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.name = node_name
	particles.position = zone
	particles.amount = amount
	particles.lifetime = 6.5
	particles.preprocess = 2.5        # при включении вечером рой уже «висит»
	particles.randomness = 0.6
	particles.local_coords = false
	particles.emitting = false
	particles.direction = Vector3.UP
	particles.spread = 180.0          # полный шар: светлячки не летят строем
	particles.initial_velocity_min = 0.05
	particles.initial_velocity_max = 0.30
	particles.gravity = Vector3(0.0, 0.012, 0.0)
	particles.damping_min = 0.20
	particles.damping_max = 0.45
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.3
	particles.mesh = mesh
	particles.color = Color.WHITE
	particles.color_ramp = ramp
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = extents
	# Запас на дрейф: иначе рой может «мигнуть», когда его AABB уходит за кадр.
	var cull_extents := extents + Vector3(2.0, 1.0, 2.0)
	particles.visibility_aabb = AABB(-cull_extents, cull_extents * 2.0)
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particles)
	return particles


func _firefly_mesh() -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 0.045
	mesh.height = 0.09
	mesh.radial_segments = 5
	mesh.rings = 2
	mesh.material = _firefly_material
	return mesh


## Одна материя на оба эмиттера: альфа в albedo_color — общий «регулятор
## яркости», по которому set_day_time плавно гасит и зажигает светлячков.
## Альфа частицы из color_ramp перемножается с ней (vertex_color_use_as_albedo).
func _make_firefly_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color(0.95, 1.0, 0.55, 0.0)
	material.emission_enabled = true
	material.emission = Color(0.95, 1.0, 0.45)
	material.emission_energy_multiplier = 2.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_receive_shadows = true
	return material


func _firefly_ramp() -> Gradient:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.15, 0.75, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.95, 1.0, 0.55, 0.0),
		Color(0.95, 1.0, 0.55, 1.0),
		Color(0.85, 1.0, 0.40, 0.9),
		Color(0.85, 1.0, 0.40, 0.0),
	])
	return gradient


# ---------------------------------------------------------------------------
# Фонари
# ---------------------------------------------------------------------------

func _build_lights() -> void:
	_porch_light = _make_lamp("PorchLight", porch_light_position)
	_shop_light = _make_lamp("ShopLight", shop_light_position)
	_shed_light = _make_lamp("ShedLight", SHED_LIGHT_POSITION)
	_shed_light.omni_range = SHED_LIGHT_RANGE


func _make_lamp(node_name: String, at: Vector3) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = node_name
	light.position = at
	light.light_color = LAMP_COLOR
	light.light_energy = 0.0
	light.omni_range = LAMP_RANGE
	light.light_specular = 0.15
	# Тени от двух точечных источников на HD 8670M не окупаются: свет тёплый и
	# мягкий, его задача — подкрасить крыльцо и лавку, а не рисовать тени.
	light.shadow_enabled = false
	light.visible = false
	add_child(light)
	return light


# ---------------------------------------------------------------------------
# День/ночь
# ---------------------------------------------------------------------------

## Мягкий «ночной» коэффициент: 0 внутри дня, 1 в остальное время. За счёт
## smoothstep на краях переход не рвётся на стыке 0.25 и 0.72.
func _night_factor(t: float) -> float:
	if t < DAY_START or t > DAY_END:
		return 1.0
	var dawn := smoothstep(DAY_START, DAY_START + DUSK_FADE, t)
	var dusk := 1.0 - smoothstep(DAY_END - DUSK_FADE, DAY_END, t)
	return 1.0 - minf(dawn, dusk)


## Экспоненциальное приближение: не зависит от FPS и не проскакивает цель.
func _ease_toward(current: float, target: float, response: float, delta: float) -> float:
	if is_equal_approx(current, target):
		return target
	if delta <= 0.0:
		return current
	return lerpf(current, target, 1.0 - exp(-response * delta))


func _apply_visual_state() -> void:
	if _porch_light != null:
		_porch_light.light_energy = _lamp_energy
		_porch_light.visible = _lamp_energy > LAMP_VISIBLE_ENERGY
	if _shop_light != null:
		_shop_light.light_energy = _lamp_energy
		_shop_light.visible = _lamp_energy > LAMP_VISIBLE_ENERGY
	if _shed_light != null:
		_shed_light.light_energy = lerpf(SHED_DAY_ENERGY, SHED_NIGHT_ENERGY,
			_lamp_energy / LAMP_MAX_ENERGY)
		_shed_light.visible = true

	if _firefly_material != null:
		var color := _firefly_material.albedo_color
		if absf(color.a - _firefly_strength) > 0.001:
			color.a = _firefly_strength
			_firefly_material.albedo_color = color

	var emitting := _firefly_strength > FIREFLY_OFF_THRESHOLD
	if _stream_fireflies != null and _stream_fireflies.emitting != emitting:
		_stream_fireflies.emitting = emitting
	if _garden_fireflies != null and _garden_fireflies.emitting != emitting:
		_garden_fireflies.emitting = emitting
