class_name NightSky
extends Node3D
## Ночное небо долины: звёзды на куполе и луна напротив солнца.
##
## Узел самостоятельный: valley.gd создаёт его рядом с ValleyLife и QuestGuide
## и каждый кадр отдаёт ему время суток и положение солнца. Всё остальное —
## внутри: геометрия, материалы и плавное проявление на закате и рассвете.
##
## Бюджет draw calls (HD 8670M): звёзды — 1 MultiMeshInstance3D на ~200 шариков,
## луна — 1 MeshInstance3D. Тени оба не отбрасывают, материалы unshaded и с
## disable_fog: иначе depth-туман пресетов (20..170 м) съел бы купол на 160+ м,
## а ночью небо — единственный источник «света» в кадре.
##
## День/ночь: t — 0..1 игровых суток (0.0 — полночь, 0.5 — полдень). Звёзды и
## луна живут только в ночной части суток: на закате и рассвете прозрачность
## идёт по smoothstep, а сама яркость догоняет цель через exp-сглаживание, так
## что нет ни щелчков, ни «залипших» звёзд после сна. Днём узлы выключены
## (visible = false) и кадр не рисуют.

# --- Звёзды ---
## 200 шариков — 1 draw call. Мельче не нужно: на 160+ м звезда и так 1–2 px.
const STAR_COUNT := 200
## Купол: звёзды висят на сфере радиусом 160–190 м над долиной. Камера на любом
## пресете видит минимум 280 м (GraphicsSettings.SKYLINE_FAR), поэтому купол
## целиком попадает в кадр, даже когда игрок уходит к лавке.
const STAR_RADIUS_MIN := 162.0
const STAR_RADIUS_MAX := 188.0
## Ниже горизонта звёзд нет: там горы и земля. Край купола — 4° над горизонтом,
## зенит — 88°, чтобы точки не сбивались в «шапку» полюса.
const STAR_MIN_ELEVATION_DEG := 4.0
const STAR_MAX_ELEVATION_DEG := 88.0
## Базовый радиус шарика и разброс размера вокруг него. Диаметр звезды в кадре —
## от ~1.5 до ~5 px: явное, но не «фонарное» варьирование.
const STAR_BASE_RADIUS := 0.5
const STAR_SCALE_MIN := 0.55
const STAR_SCALE_MAX := 1.45
## Цвет и яркость: кремово-белый, а не чистый белый — ночное небо тёплое.
## Множитель яркости приходит цветом инстанса MultiMesh (STAR_DIM..1.0).
const STAR_COLOR := Color(1.0, 0.97, 0.92)
const STAR_DIM := 0.45
const STAR_EMISSION := 0.6
## Фиксированный сид: рисунок созвездий одинаков при каждом запуске, поэтому
## долина узнаваема и в сохранении, и в новой игре.
const STAR_SEED := 271828

# --- Луна ---
## Луна висит ровно напротив солнца: ночью солнце под землёй — луна над ней.
## 150 м — внутри звёздного купола, чтобы диск не спорил с точками по глубине.
const MOON_DISTANCE := 150.0
const MOON_RADIUS := 2.4
## Тёплый кремово-серебристый. Emission даёт мягкий «glow» на пресетах с bloom,
## а на «Низких» диск просто светится сам: unshaded не зависит от солнца.
const MOON_COLOR := Color(1.0, 0.95, 0.86)
const MOON_EMISSION := 1.3

# --- Суточный цикл ---
## Закат: звёзды проглядывают сразу после захода солнца (0.75) и полностью
## проступают к 0.87. Рассвет зеркален: гаснут с 0.14 до 0.26. Ширина перехода
## ~0.12 суток ≈ 2 реальные минуты — «смеркается», а не «выключили свет».
const DUSK_START := 0.755
const DUSK_END := 0.87
const DAWN_START := 0.14
const DAWN_END := 0.26
## Ниже этой прозрачности узлы выключаются совсем: днём небо не рисуется.
const VISIBLE_THRESHOLD := 0.01
## Скорость догона цели (1/с): если время прыгнуло (сон, загрузка), небо плавно
## занимает своё место за ~1 секунду, а не переключается кадром.
const OPACITY_RESPONSE := 3.0

var _stars: MultiMeshInstance3D
var _star_material: StandardMaterial3D
var _moon: MeshInstance3D
var _moon_material: StandardMaterial3D

var _day_time := 0.0
var _opacity := 0.0
var _target := 0.0
## Первое значение из set_day_time применяем сразу: сцена, загруженная ночью,
## не должна секунду показывать пустое небо.
var _primed := false


func _ready() -> void:
	_build_stars()
	_build_moon()
	_apply_opacity()


func _process(delta: float) -> void:
	if is_equal_approx(_opacity, _target):
		return
	_opacity = _ease_toward(_opacity, _target, OPACITY_RESPONSE, delta)
	_apply_opacity()


# ---------------------------------------------------------------------------
# Публичный API
# ---------------------------------------------------------------------------

## t — время суток 0..1 (0.0 — полночь, 0.5 — полдень), sun_position — мировая
## (для долины — локальная) точка солнца, как её ставит valley.gd. Луна всегда
## встаёт напротив: днём она под землёй вместе с ночной видимостью узла.
func set_day_time(t: float, sun_position: Vector3) -> void:
	_day_time = clampf(t, 0.0, 1.0)
	_target = _night_factor(_day_time)
	_place_moon(sun_position)
	if not _primed:
		_primed = true
		_opacity = _target
		_apply_opacity()


## 1.0 — глубокая ночь, 0.0 — день. Полезно тестам и другим узлам, которым
## нужна та же кривая сумерек, что у звёзд и луны.
func get_night_factor() -> float:
	return _night_factor(_day_time)


# ---------------------------------------------------------------------------
# Звёзды
# ---------------------------------------------------------------------------

func _build_stars() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = STAR_BASE_RADIUS
	sphere.height = STAR_BASE_RADIUS * 2.0
	# Низкая тесселяция: с 160+ м сфера — это 2–5 px, детали не видны, а 200
	# инстансов по ~36 треугольников — это ~7k примитивов в одном draw call.
	sphere.radial_segments = 6
	sphere.rings = 4
	sphere.material = _make_star_material()

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = sphere
	multimesh.instance_count = STAR_COUNT
	multimesh.visible_instance_count = STAR_COUNT
	# Купол статичен; AABB фиксируем вручную, чтобы движок не пересчитывал его
	# по инстансам и не отсекал звёзды за спиной камеры.
	var extent := STAR_RADIUS_MAX + STAR_BASE_RADIUS * STAR_SCALE_MAX
	multimesh.custom_aabb = AABB(
		Vector3(-extent, 0.0, -extent),
		Vector3(extent * 2.0, extent, extent * 2.0)
	)

	_stars = MultiMeshInstance3D.new()
	_stars.name = "Stars"
	_stars.multimesh = multimesh
	_stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stars.visible = false
	add_child(_stars)

	var rng := RandomNumberGenerator.new()
	rng.seed = STAR_SEED
	var min_y := sin(deg_to_rad(STAR_MIN_ELEVATION_DEG))
	var max_y := sin(deg_to_rad(STAR_MAX_ELEVATION_DEG))
	for index in STAR_COUNT:
		# Равномерно по площади шапки сферы: sin(elevation) распределяем линейно,
		# иначе у горизонта звёзд было бы заметно больше, чем в зените.
		var y := rng.randf_range(min_y, max_y)
		var ring := sqrt(maxf(1.0 - y * y, 0.0))
		var angle := rng.randf() * TAU
		var radius := rng.randf_range(STAR_RADIUS_MIN, STAR_RADIUS_MAX)
		var position := Vector3(cos(angle) * ring, y, sin(angle) * ring) * radius
		var star_scale := rng.randf_range(STAR_SCALE_MIN, STAR_SCALE_MAX)
		multimesh.set_instance_transform(
			index,
			Transform3D(Basis.from_scale(Vector3.ONE * star_scale), position)
		)
		var brightness := rng.randf_range(STAR_DIM, 1.0)
		multimesh.set_instance_color(
			index, Color(brightness, brightness, brightness, 1.0)
		)


## Unshaded + alpha: ночью звёзды светятся сами, а их прозрачность — это ручка
## сумерек. vertex_color_use_as_albedo включает цвет инстанса MultiMesh: им и
## задана разная яркость точек. disable_fog обязателен: depth-туман пресетов
## (20..170 м) иначе растворил бы купол в цвете горизонта.
func _make_star_material() -> StandardMaterial3D:
	_star_material = StandardMaterial3D.new()
	_star_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_star_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_star_material.albedo_color = STAR_COLOR
	_star_material.vertex_color_use_as_albedo = true
	_star_material.emission_enabled = true
	_star_material.emission = STAR_COLOR
	_star_material.emission_energy_multiplier = STAR_EMISSION
	_star_material.disable_receive_shadows = true
	_star_material.disable_fog = true
	return _star_material


# ---------------------------------------------------------------------------
# Луна
# ---------------------------------------------------------------------------

func _build_moon() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = MOON_RADIUS
	sphere.height = MOON_RADIUS * 2.0
	# Диск крупнее звёздного шарика, значит и тесселяции чуть больше: сфера
	# должна читаться кругом, а не гранёным многоугольником.
	sphere.radial_segments = 20
	sphere.rings = 10
	sphere.material = _make_moon_material()

	_moon = MeshInstance3D.new()
	_moon.name = "Moon"
	_moon.mesh = sphere
	_moon.position = Vector3(0.0, MOON_DISTANCE, 0.0)
	_moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_moon.visible = false
	add_child(_moon)


## Тот же unshaded + alpha, что у звёзд: луна не зависит от солнца и ночью
## читается как самостоятельный источник света. emission — «лёгкий glow».
func _make_moon_material() -> StandardMaterial3D:
	_moon_material = StandardMaterial3D.new()
	_moon_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_moon_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_moon_material.albedo_color = MOON_COLOR
	_moon_material.emission_enabled = true
	_moon_material.emission = MOON_COLOR
	_moon_material.emission_energy_multiplier = MOON_EMISSION
	_moon_material.disable_receive_shadows = true
	_moon_material.disable_fog = true
	return _moon_material


## Луна — на противоположной солнцу стороне неба. Далёкое «зеркало» солнца:
## когда оно уходит под землю, луна поднимается над горизонтом сама собой.
func _place_moon(sun_position: Vector3) -> void:
	if _moon == null:
		return
	var direction := -sun_position
	if direction.length_squared() < 1.0:
		# Солнце в нуле не бывает (в направлении всегда есть z-смещение), но
		# нулевой вектор нормализовать нельзя — подстраховываемся зенитом.
		direction = Vector3.UP
	_moon.position = direction.normalized() * MOON_DISTANCE


# ---------------------------------------------------------------------------
# Сумерки
# ---------------------------------------------------------------------------

## Кривая видимости ночного неба: 1.0 — ночь, 0.0 — день. Закатный и рассветный
## склоны — smoothstep, поэтому звёзды проявляются и гаснут мягко.
func _night_factor(t: float) -> float:
	if t >= DUSK_START:
		return smoothstep(DUSK_START, DUSK_END, t)
	if t <= DAWN_END:
		return 1.0 - smoothstep(DAWN_START, DAWN_END, t)
	return 0.0


## Прозрачность ночного неба — текущая яркость звёзд и луны. Днём узел
## выключен целиком (visible = false): невидимый MultiMesh не попадает в кадр и
## в бюджет draw calls.
func _apply_opacity() -> void:
	var shown := _opacity > VISIBLE_THRESHOLD
	var star_color := STAR_COLOR
	star_color.a = _opacity
	var moon_color := MOON_COLOR
	moon_color.a = _opacity

	visible = shown
	if _stars != null:
		_stars.visible = shown
	if _star_material != null:
		_star_material.albedo_color = star_color
		_star_material.emission_energy_multiplier = STAR_EMISSION * _opacity

	if _moon != null:
		_moon.visible = shown
	if _moon_material != null:
		_moon_material.albedo_color = moon_color
		_moon_material.emission_energy_multiplier = MOON_EMISSION * _opacity


## Экспоненциальное сглаживание, не зависящее от FPS (как в ValleyLife): за шаг
## delta значение подходит к цели на долю 1 - exp(-response * delta).
func _ease_toward(current: float, target: float, response: float, delta: float) -> float:
	if is_equal_approx(current, target):
		return target
	if delta <= 0.0:
		return current
	return lerpf(current, target, 1.0 - exp(-response * delta))
