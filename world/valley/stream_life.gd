class_name StreamLife
extends Node3D
## Жизнь ручья: прозрачная вода с игрой света на ряби и редкие рыбки.
##
## Узел самостоятельный: valley.gd создаёт его рядом с ValleyLife и QuestGuide,
## а всё остальное — внутри. Вода уже собрана ValleyBuilder'ом батчами, поэтому
## здесь мы не строим геометрию ручья, а только находим готовый меш воды в
## сцене долины и вешаем на него свой стилизованный ShaderMaterial.
##
## Шейдер полностью процедурный: полупрозрачная гладь с мягким fade к берегам,
## тёмным «ядром» по центру русла, ползущей рябью, тонкими полосками пены у
## кромок и на гребнях и тёплым Fresnel-бликом неба. Текстур и карт нормалей он
## не требует, поэтому одинаково собирается и в forward_plus, и в
## gl_compatibility (OpenGL 3.3), и ничего не грузит в headless.
##
## CULL_DISABLED в шейдере оставляет воду видимой с любой стороны: сквозь неё
## видно дно русла, а на саму плоскость можно смотреть и снизу.
##
## Рыбки — три процедурных меша (веретенообразное тело + плоский хвостик) с
## одним простым материалом на всех. Они редкие гости: между заплывами пауза
## 6–14 секунд, а во время паузы рыба спрятана (visible = false) за пределами
## обозримого участка ручья. Заплыв — плавный (smoothstep) проход по X от -22
## до 22 на глубине y ≈ -0.28, с лёгким покачиванием корпуса и хвостика.
##
## Бюджет draw calls (HD 8670M): вода — существующий батч, рыбки — 6
## MeshInstance3D (по 2 на рыбу), причём в паузах они невидимы и кадр не
## рисуют. Тени рыбы не отбрасывают: под водой это лишний теневой проход.

## Палитра воды. Альфа 0.62 — сквозь гладь видно дно, но она читается как вода,
## а не как стекло. Центр русла темнее и глубже, у берегов цвет светлеет.
const WATER_ALPHA := 0.62
const WATER_DEEP_COLOR := Color(0.05, 0.22, 0.28)
const WATER_SHALLOW_COLOR := Color(0.34, 0.56, 0.58)
const WATER_FOAM_COLOR := Color(0.90, 0.96, 0.94)
## Тёплый блик неба/солнца на ряби (Fresnel-составляющая).
const WATER_SUN_COLOR := Color(1.0, 0.90, 0.70)

## Анимация шейдера: скорость течения вдоль русла, амплитуда ряби, плотность
## пены и сила блика. Всё живёт на uniform'ах, поэтому шейдер правится отсюда.
const WATER_FLOW_SPEED := 0.9
const WATER_RIPPLE := 0.35
const WATER_FOAM := 0.55
const WATER_GLINT := 0.40

## Рыбки.
const FISH_COUNT := 3
## Центр ручья по Z и глубина, на которой плывут рыбы (под поверхностью -0.12,
## над дном -0.60 — вода прозрачная, поэтому рыб видно сквозь неё).
const STREAM_Z := -20.0
const FISH_DEPTH := -0.28
## Участок заплыва вдоль русла и разброс поперёк.
const FISH_X_MIN := -22.0
const FISH_X_MAX := 22.0
const FISH_Z_SPREAD := 1.1
## Заплыв: скорость м/с (медленно и плавно) и пауза между заплывами.
const FISH_SPEED_MIN := 1.8
const FISH_SPEED_MAX := 3.0
const FISH_PAUSE_MIN := 6.0
const FISH_PAUSE_MAX := 14.0
## Покачивания: корпус по высоте, лёгкий снос по Z, виляние корпуса и хвоста.
const FISH_BOB_HEIGHT := 0.035
const FISH_BOB_SPEED := 1.2
const FISH_DRIFT := 0.12
const FISH_DRIFT_SPEED := 0.8
const FISH_YAW_WIGGLE := 0.18
const FISH_YAW_SPEED := 7.0
const FISH_TAIL_WIGGLE := 0.5
const FISH_TAIL_SPEED := 11.0
## Точка, где спрятана рыба в паузе: за концом воды (STREAM_HALF_LENGTH = 46),
## то есть вне видимого участка ручья.
const FISH_HIDE_X := 48.0

## Геометрия рыбы: кольца вдоль X — [смещение, радиус]. Тело сужается к носу
## (0.20) и почти сходит на нет у хвоста (-0.20), поэтому силуэт читается как
## веретено. Высота чуть больше ширины — рыба не «круглая в сечении».
const FISH_RINGS := [
	[-0.20, 0.012],
	[-0.08, 0.052],
	[0.04, 0.058],
	[0.14, 0.036],
	[0.20, 0.008],
]
const FISH_SEGMENTS := 8
const FISH_BODY_HEIGHT := 0.95
const FISH_BODY_WIDTH := 0.55
## Хвостик — плоское «перо» в плоскости XY, поворачивается вокруг Y.
const TAIL_PIVOT_X := -0.19
const TAIL_LENGTH := 0.16
const TAIL_HALF_BASE := 0.02
const TAIL_HALF_TIP := 0.085
const TAIL_THICKNESS := 0.003
const FISH_SCALE := 0.85


## Состояние одной рыбки. Класс вложенный: снаружи он не нужен, а так
## параметры заплыва лежат рядом и не путаются с узлами.
class Fish:
	var node: Node3D
	var tail: Node3D
	var from_x := 0.0
	var to_x := 0.0
	var z := 0.0
	var speed := 2.0
	var direction := 1.0
	var progress := 0.0
	var paused := true
	var timer := 0.0
	var phase := 0.0
	var clock := 0.0


## Стилизованный материал воды. Он подменяет материал батча через
## material_override: сам меш ValleyBuilder'а и его стандартный материал мы не
## трогаем (valley.gd продолжает крутить UV своей копии — это безвредно).
## Ссылка необязательна: нет воды в сцене — узел работает без неё.
var _water_material: ShaderMaterial
var _water_instance: MeshInstance3D

var _fishes: Array[Fish] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_setup_water()
	_build_fishes()


func _process(delta: float) -> void:
	# Рябь и течение живут в шейдере на встроенном TIME — лишних обновлений
	# uniform'ов каждый кадр не нужно. Здесь остаётся только жизнь рыбок.
	for fish in _fishes:
		_update_fish(fish, delta)


# ---------------------------------------------------------------------------
# Вода
# ---------------------------------------------------------------------------

## Ищем меш воды в сцене долины (get_parent()): сначала по имени узла, потом по
## материалу с «water» в пути текстуры. Меш воды собирает ValleyBuilder батчами
## как Batch_water, но поиск намеренно не привязан к этому имени: если ручей
## переедет или получит другое название, настройка всё равно найдёт его.
func _setup_water() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var instance := _find_water_instance(parent)
	if instance == null:
		return
	_water_instance = instance
	# Вода стала прозрачной уже после сборки батчей, когда ValleyBuilder решил,
	# что тень ей не нужна. Гасим тень здесь: прозрачная плоскость иначе рисует
	# на дне серую полосу.
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_apply_water_shader(instance)


## Рекурсивный обход дерева долины. Себя пропускаем: рыбьи меши тоже
## MeshInstance3D, но вода нам нужна чужая.
func _find_water_instance(node: Node) -> MeshInstance3D:
	if node != self:
		if node is MeshInstance3D and _is_water_instance(node as MeshInstance3D):
			return node as MeshInstance3D
		for child in node.get_children():
			var found := _find_water_instance(child)
			if found != null:
				return found
	return null


func _is_water_instance(instance: MeshInstance3D) -> bool:
	var lower := instance.name.to_lower()
	if lower.contains("water") or lower.contains("stream"):
		return true
	var material := _instance_material(instance)
	return material != null and _material_has_water(material)


## Материал меша: батчи кладут его на поверхность меша (SurfaceTool.set_material),
## а модели — в material_override. Поддерживаем оба варианта.
func _instance_material(instance: MeshInstance3D) -> StandardMaterial3D:
	var override := instance.material_override as StandardMaterial3D
	if override != null:
		return override
	var mesh := instance.mesh
	if mesh == null:
		return null
	for surface in range(mesh.get_surface_count()):
		var material := mesh.surface_get_material(surface) as StandardMaterial3D
		if material != null:
			return material
	return null


func _material_has_water(material: StandardMaterial3D) -> bool:
	if material.albedo_texture != null \
			and material.albedo_texture.resource_path.to_lower().contains("water"):
		return true
	return material.normal_texture != null \
		and material.normal_texture.resource_path.to_lower().contains("water")


## Собираем ShaderMaterial и подменяем им материал меша. Никаких текстур и
## карт нормалей: только uniform'ы и встроенный TIME, поэтому шейдер безопасно
## компилируется в обоих рендерерах и ничего не делает в headless.
##
## Границы русла берём из AABB готового меша: центр по Z — середина полотна
## воды, половина размера по Z — ширина. Так шейдер не зависит от констант
## ValleyBuilder и находит «поперёк ручья» даже если полотно переедет.
func _apply_water_shader(instance: MeshInstance3D) -> void:
	var aabb := instance.get_aabb()
	var center_z := aabb.get_center().z
	var half_width := aabb.size.z * 0.5
	if half_width <= 0.001:
		center_z = STREAM_Z
		half_width = 2.2

	var shader := Shader.new()
	shader.code = WATER_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("deep_color", WATER_DEEP_COLOR)
	material.set_shader_parameter("shallow_color", WATER_SHALLOW_COLOR)
	material.set_shader_parameter("foam_color", WATER_FOAM_COLOR)
	material.set_shader_parameter("sun_color", WATER_SUN_COLOR)
	material.set_shader_parameter("stream_center_z", center_z)
	material.set_shader_parameter("stream_half_width", half_width)
	material.set_shader_parameter("base_alpha", WATER_ALPHA)
	material.set_shader_parameter("flow_speed", WATER_FLOW_SPEED)
	material.set_shader_parameter("ripple_strength", WATER_RIPPLE)
	material.set_shader_parameter("foam_strength", WATER_FOAM)
	material.set_shader_parameter("sun_glint", WATER_GLINT)

	_water_material = material
	# material_override, а не правка общего StandardMaterial3D: материал батча
	# остаётся у ValleyBuilder/valley.gd нетронутым, и мы ничего у них не ломаем.
	instance.material_override = material


## Стилизованная вода. Всё считается аналитически от мировой позиции и TIME:
## локальные оси батча совпадают с мировыми, но MODEL_MATRIX взят честно.
## Render mode минимальный (mix + cull_disabled), поэтому шейдер одинаково
## проходит и forward_plus, и gl_compatibility; тёплый блик добавлен в EMISSION,
## чтобы не зависеть от покрытия спекуляра в Compatibility.
const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_disabled;

uniform vec4 deep_color : source_color = vec4(0.05, 0.22, 0.28, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.34, 0.56, 0.58, 1.0);
uniform vec4 foam_color : source_color = vec4(0.90, 0.96, 0.94, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.90, 0.70, 1.0);
uniform float stream_center_z = -20.0;
uniform float stream_half_width = 2.2;
uniform float base_alpha : hint_range(0.0, 1.0) = 0.62;
uniform float flow_speed = 0.9;
uniform float ripple_strength = 0.35;
uniform float foam_strength = 0.55;
uniform float sun_glint = 0.40;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * flow_speed;

	// 0 — середина русла, 1 — кромка у берега.
	float across = clamp(abs(v_world.z - stream_center_z)
		/ max(stream_half_width, 0.001), 0.0, 1.0);

	// Глубина: центр темнее, к берегам цвет светлеет и прозрачность падает.
	float depth = 1.0 - smoothstep(0.0, 0.85, across);
	vec3 color = mix(shallow_color.rgb, deep_color.rgb, depth);

	// Течение вдоль ручья: две волны с разной частотой, вторая чуть поперёк,
	// чтобы гребни не выглядели идеальными линиями.
	float w1 = sin(v_world.x * 1.6 - t * 2.3 + sin(v_world.z * 1.4) * 0.6);
	float w2 = sin(v_world.x * 3.3 - t * 3.3 + v_world.z * 1.9);
	float ripple = w1 * 0.65 + w2 * 0.35;
	color += ripple * 0.045;

	// Стилизованная пена: тонкие полоски у кромок и короткие штрихи на гребнях.
	float edge_band = smoothstep(0.58, 1.0, across);
	float stripe = sin(v_world.x * 5.0 - t * 5.0 + v_world.z * 3.0);
	float stripe2 = sin(v_world.x * 9.0 - t * 7.0 - v_world.z * 4.0);
	float foam_lines = pow(max(stripe, 0.0), 6.0) * 0.7
		+ pow(max(stripe2, 0.0), 8.0) * 0.3;
	float crest = smoothstep(0.62, 0.96, ripple * 0.5 + 0.5);
	float foam = clamp(edge_band * foam_lines + crest * 0.16, 0.0, 1.0)
		* foam_strength;
	color = mix(color, foam_color.rgb, foam);

	// Мягкий fade к берегам: у кромки вода почти растворяется в грунте.
	float soft_edge = 1.0 - smoothstep(0.5, 1.0, across);
	float alpha = base_alpha * mix(0.18, 1.0, soft_edge);

	// Легкий наклон нормали по ряби — блик «играет» и бежит вдоль русла.
	NORMAL = normalize(NORMAL
		+ vec3(ripple * 0.12, ripple * 0.05, 0.0) * ripple_strength);

	// Fresnel-подобный тёплый блик неба/солнца: сильнее на скользящих углах.
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float glint = fres * (0.75 + 0.25 * ripple) * sun_glint;

	ALBEDO = color;
	ALPHA = alpha;
	ROUGHNESS = 0.16;
	METALLIC = 0.0;
	EMISSION = sun_color.rgb * glint;
}
"""


# ---------------------------------------------------------------------------
# Рыбки
# ---------------------------------------------------------------------------

func _build_fishes() -> void:
	var material := _fish_material()
	var body_mesh := _fish_body_mesh()
	var tail_mesh := _fish_tail_mesh()
	for index in range(FISH_COUNT):
		var fish := Fish.new()
		var node := Node3D.new()
		node.name = "Fish%d" % (index + 1)
		node.position = Vector3(FISH_HIDE_X, FISH_DEPTH, STREAM_Z)
		node.scale = Vector3.ONE * FISH_SCALE
		node.visible = false
		add_child(node)

		var body := MeshInstance3D.new()
		body.name = "Body"
		body.mesh = body_mesh
		body.material_override = material
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(body)

		var tail := MeshInstance3D.new()
		tail.name = "Tail"
		tail.mesh = tail_mesh
		tail.material_override = material
		tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tail.position = Vector3(TAIL_PIVOT_X, 0.0, 0.0)
		node.add_child(tail)

		fish.node = node
		fish.tail = tail
		fish.phase = _rng.randf_range(0.0, TAU)
		fish.z = STREAM_Z + _rng.randf_range(-FISH_Z_SPREAD, FISH_Z_SPREAD)
		# Первая пауза короче обычной: рыбки выходят не все разом, но и ждать
		# полминуты на старте не хочется.
		_begin_pause(fish, _rng.randf_range(0.5, 8.0))
		_fishes.append(fish)


## Один простой материал на всех: серебристо-золотистая речная форель.
## Металлический отблеск ловит солнце сквозь прозрачную воду; CULL_DISABLED
## нужен плоскому хвостику, чтобы он был виден с обеих сторон.
func _fish_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.78, 0.80, 0.68)
	material.metallic = 0.55
	material.roughness = 0.32
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## Тело-веретено: кольца по X, соединённые квадами. Нормали считаем радиальными
## и гладкими — на маленькой рыбке этого достаточно, а гранёность не читается.
func _fish_body_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var ring_count := FISH_RINGS.size()

	for ring_index in range(ring_count):
		var ring: Array = FISH_RINGS[ring_index]
		var x: float = ring[0]
		var radius: float = ring[1]
		for segment in range(FISH_SEGMENTS):
			var angle := TAU * float(segment) / float(FISH_SEGMENTS)
			var y := cos(angle) * radius * FISH_BODY_HEIGHT
			var z := sin(angle) * radius * FISH_BODY_WIDTH
			vertices.append(Vector3(x, y, z))
			normals.append(Vector3(0.0, y, z).normalized())

	for ring_index in range(ring_count - 1):
		for segment in range(FISH_SEGMENTS):
			var next := (segment + 1) % FISH_SEGMENTS
			var a := ring_index * FISH_SEGMENTS + segment
			var b := ring_index * FISH_SEGMENTS + next
			var c := (ring_index + 1) * FISH_SEGMENTS + next
			var d := (ring_index + 1) * FISH_SEGMENTS + segment
			indices.append(a)
			indices.append(b)
			indices.append(c)
			indices.append(a)
			indices.append(c)
			indices.append(d)

	return _mesh_from_arrays(vertices, normals, indices)


## Плоский хвостик: «перо» из двух треугольников, продублированное с двух
## сторон тонкой пластины. Так нормали смотрят наружу на обеих сторонах и
## хвост не темнеет при взгляде сзади.
func _fish_tail_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()

	var shape := [
		Vector2(0.0, TAIL_HALF_BASE),
		Vector2(-TAIL_LENGTH, TAIL_HALF_TIP),
		Vector2(-TAIL_LENGTH, -TAIL_HALF_TIP),
		Vector2(0.0, -TAIL_HALF_BASE),
	]

	# Лицевая сторона (нормаль +Z) и задняя (нормаль -Z) — одинаковый контур.
	for side in [1.0, -1.0]:
		var base := vertices.size()
		var normal := Vector3(0.0, 0.0, side)
		for point: Vector2 in shape:
			vertices.append(Vector3(point.x, point.y, side * TAIL_THICKNESS))
			normals.append(normal)
		if side > 0.0:
			indices.append(base + 0)
			indices.append(base + 1)
			indices.append(base + 2)
			indices.append(base + 0)
			indices.append(base + 2)
			indices.append(base + 3)
		else:
			indices.append(base + 0)
			indices.append(base + 2)
			indices.append(base + 1)
			indices.append(base + 0)
			indices.append(base + 3)
			indices.append(base + 2)

	return _mesh_from_arrays(vertices, normals, indices)


func _mesh_from_arrays(vertices: PackedVector3Array, normals: PackedVector3Array,
		indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Пауза: рыба «уходит» за конец ручья и становится невидимой (тени и
## draw calls она в паузе не тратит). timer — сколько ещё ждать заплыва.
func _begin_pause(fish: Fish, duration: float) -> void:
	fish.paused = true
	fish.timer = duration
	fish.node.visible = false
	fish.node.position = Vector3(FISH_HIDE_X * fish.direction, FISH_DEPTH, fish.z)


## Заплыв: случайное направление, скорость и полоса поперёк ручья. Рыба
## появляется у одного конца участка и плавно идёт к другому.
func _begin_swim(fish: Fish) -> void:
	fish.paused = false
	fish.progress = 0.0
	fish.speed = _rng.randf_range(FISH_SPEED_MIN, FISH_SPEED_MAX)
	fish.direction = 1.0 if _rng.randf() < 0.5 else -1.0
	fish.from_x = FISH_X_MIN if fish.direction > 0.0 else FISH_X_MAX
	fish.to_x = FISH_X_MAX if fish.direction > 0.0 else FISH_X_MIN
	fish.z = STREAM_Z + _rng.randf_range(-FISH_Z_SPREAD, FISH_Z_SPREAD)
	fish.node.position = Vector3(fish.from_x, FISH_DEPTH, fish.z)
	fish.node.rotation = Vector3(0.0, 0.0 if fish.direction > 0.0 else PI, 0.0)
	fish.node.visible = true


func _update_fish(fish: Fish, delta: float) -> void:
	fish.clock += delta
	if fish.paused:
		fish.timer -= delta
		if fish.timer <= 0.0:
			_begin_swim(fish)
		return

	# smoothstep по прогрессу: рыба трогается мягко, идёт ровно и так же мягко
	# уходит — без рывка на концах участка.
	var length := absf(fish.to_x - fish.from_x)
	fish.progress = minf(fish.progress + fish.speed * delta / length, 1.0)
	var eased := smoothstep(0.0, 1.0, fish.progress)
	var x := lerpf(fish.from_x, fish.to_x, eased)
	var y := FISH_DEPTH + sin(fish.clock * FISH_BOB_SPEED + fish.phase) * FISH_BOB_HEIGHT
	var z := fish.z + sin(fish.clock * FISH_DRIFT_SPEED + fish.phase) * FISH_DRIFT
	fish.node.position = Vector3(x, y, z)

	var base_yaw := 0.0 if fish.direction > 0.0 else PI
	fish.node.rotation = Vector3(
		0.0,
		base_yaw + sin(fish.clock * FISH_YAW_SPEED + fish.phase) * FISH_YAW_WIGGLE,
		0.0)
	fish.tail.rotation = Vector3(
		0.0, sin(fish.clock * FISH_TAIL_SPEED + fish.phase) * FISH_TAIL_WIGGLE, 0.0)

	if fish.progress >= 1.0:
		_begin_pause(fish, _rng.randf_range(FISH_PAUSE_MIN, FISH_PAUSE_MAX))
