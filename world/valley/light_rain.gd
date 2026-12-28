class_name LightRain
extends Node3D
## Лёгкий дождь долины: короткие струи над игроком и автополив грядок.
##
## Погода детерминирована календарём WorldState, а не случайностью: дождь идёт
## только на днях, кратных четырём, начиная со второго. Первый день и стартовые
## тесты остаются сухими, а после перезагрузки сейва погода та же — состояние
## дождя нигде не хранится и в сейв не попадает.
##
## Почему CPUParticles3D, а не GPUParticles3D: gl_compatibility на Radeon HD
## 8670M не тянет compute-частицы, а 260 тонких боксов — это один MultiMesh и
## один draw call. Mesh unshaded и полупрозрачный: дождь не зависит от солнца,
## ночью не превращается в светящиеся палочки, а disable_fog не даёт туману
## съесть струи над головой игрока.
##
## Узел самодостаточен: Valley может создать его рядом с NightSky и ValleyLife.
## Particle-система и позиция эмиттера живут внутри, снаружи нужны только
## is_raining() и set_force_rain().

## 260 капель на пятно 28×28 м: в кадре всегда есть струи и над игроком, и по
## краям, но облако не превращается в сплошную стену.
const PARTICLE_COUNT := 260
## Эмиттер висит на 9 м над игроком: капли успевают разогнаться до земли.
const EMITTER_HEIGHT := 9.0
## Пятно дождя вокруг игрока: 14 м в каждую сторону от эмиттера.
const EMISSION_EXTENTS := Vector3(14.0, 0.5, 14.0)
## Капля — тонкий вертикальный бокс: при падении читается как штрих.
const DROP_SIZE := Vector3(0.025, 0.45, 0.025)
## Бледно-голубая полупрозрачность: дождь виден на любой погоде, но не «молоко».
const DROP_COLOR := Color(0.78, 0.88, 1.0, 0.38)
const FALL_DIRECTION := Vector3(0.0, -1.0, 0.0)
const FALL_GRAVITY := Vector3(0.0, -18.0, 0.0)
const FALL_LIFETIME := 0.9
## Скорость догона игрока (1/с): при спринте эмиттер отстаёт на ~0.5 м, а не
## телепортируется за спиной.
const FOLLOW_RESPONSE := 8.0
## Автополив раз в 2 с: чаще незачем, реже грядка остаётся сухой заметно долго.
const AUTO_WATER_INTERVAL := 2.0
## День, с которого дождь вообще возможен, и шаг календаря (каждый 4-й день).
const FIRST_RAIN_DAY := 2
const RAIN_DAY_STEP := 4

var _particles: CPUParticles3D
var _player: Node3D
var _rain_active := false
## Принудительная погода (тесты/отладка): пока флаг взведён, календарь не читаем.
var _force_active := false
var _force_rain := false
var _water_timer := 0.0


func _ready() -> void:
	_particles = _build_particles()
	add_child(_particles)
	# EventBus — автолоад; сигнал проверяем, чтобы узел жил и в урезанной сцене.
	if EventBus.has_signal("day_changed"):
		EventBus.day_changed.connect(_on_day_changed)
	# Сбрасываем флаг: если set_force_rain() вызвали до add_child(), первый
	# _refresh_weather() должен пройти путь включения (snap + prewarm).
	_rain_active = false
	_refresh_weather()


func _process(delta: float) -> void:
	if not _rain_active:
		return
	_follow_player(delta)
	# Автополив — только под дождём: сухие дни не должны поливать грядки сами.
	_water_timer += delta
	if _water_timer >= AUTO_WATER_INTERVAL:
		_water_timer = 0.0
		_water_plots()


# ---------------------------------------------------------------------------
# Публичный API
# ---------------------------------------------------------------------------

## Идёт ли дождь прямо сейчас. HUD, звук и тесты спрашивают погоду, не заглядывая
## в CPUParticles3D.
func is_raining() -> bool:
	return _rain_active


## Принудительный дождь для тестов и отладки: true — лить всегда, false — сухо
## даже в календарный дождь. clear_force_rain() возвращает естественную погоду.
func set_force_rain(enabled: bool) -> void:
	_force_active = true
	_force_rain = enabled
	_refresh_weather()


## Снять принудительную погоду: снова решает WorldState.day.
func clear_force_rain() -> void:
	_force_active = false
	_refresh_weather()


# ---------------------------------------------------------------------------
# Погода
# ---------------------------------------------------------------------------

## Календарное правило: первый день сухой, дальше дождь раз в четыре дня.
## Детерминированно от WorldState.day, поэтому сейв и новая игра совпадают.
func _natural_rain() -> bool:
	var day := WorldState.day
	return day >= FIRST_RAIN_DAY and day % RAIN_DAY_STEP == 0


func _refresh_weather() -> void:
	var was_active := _rain_active
	_rain_active = _force_rain if _force_active else _natural_rain()

	if _particles != null:
		_particles.emitting = _rain_active
		_particles.visible = _rain_active

	if _rain_active and not was_active:
		# Включаемся: сразу ставим эмиттер над игроком и прогреваем симуляцию,
		# иначе первые 0.9 с дождь «набирается» из пустоты.
		_water_timer = 0.0
		_snap_to_player()
		if _particles != null:
			_particles.restart()
	elif not _rain_active:
		_water_timer = 0.0


func _on_day_changed(_day: int, _time_of_day: float) -> void:
	_refresh_weather()


# ---------------------------------------------------------------------------
# Эмиттер
# ---------------------------------------------------------------------------

## CPUParticles3D в мировых координатах (local_coords = false): эмиттер едет за
## игроком, а уже выпавшие капли остаются на месте и падают вниз, а не летят
## вместе с ним.
func _build_particles() -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.name = "Rain"
	particles.amount = PARTICLE_COUNT
	particles.lifetime = FALL_LIFETIME
	# preprocess: на включении пятно уже заполнено, restart() считает его сразу.
	particles.preprocess = FALL_LIFETIME
	particles.local_coords = false
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = EMISSION_EXTENTS
	particles.direction = FALL_DIRECTION
	# Пара градусов разброса: струи почти вертикальны, но не «расчёской».
	particles.spread = 1.5
	particles.gravity = FALL_GRAVITY
	# Начальная скорость + гравитация за 0.9 с проходят ~9 м до земли.
	particles.initial_velocity_min = 1.0
	particles.initial_velocity_max = 3.0
	particles.scale_amount_min = 0.85
	particles.scale_amount_max = 1.15
	# Бокс вытянут по Y: выравниваем его по вектору скорости, чтобы штрих не
	# заваливался при боковом разбросе.
	particles.particle_flag_align_y = true
	particles.mesh = _drop_mesh()
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Запас вокруг эмиттера: капли летят вниз на 9 м, и без своего AABB движок
	# может отсечь хвост дождя на бегу.
	particles.visibility_aabb = AABB(
		Vector3(-16.0, -11.0, -16.0),
		Vector3(32.0, 13.0, 32.0)
	)
	particles.visible = false
	particles.emitting = false
	return particles


func _drop_mesh() -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = DROP_SIZE
	mesh.material = _drop_material()
	return mesh


## Unshaded + alpha: дождь не зависит от направления солнца и ночью остаётся
## бледно-голубым, а не светящимся. disable_fog — струи не растворяются в дымке.
func _drop_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = DROP_COLOR
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_receive_shadows = true
	material.disable_fog = true
	return material


# ---------------------------------------------------------------------------
# Следование за игроком
# ---------------------------------------------------------------------------

func _follow_player(delta: float) -> void:
	var player := _get_player()
	if player == null:
		return
	var target := player.global_position + Vector3(0.0, EMITTER_HEIGHT, 0.0)
	# Экспоненциальное сглаживание, не зависящее от FPS (как в ValleyLife).
	var weight := 1.0 - exp(-FOLLOW_RESPONSE * delta)
	global_position = global_position.lerp(target, weight)


## При включении дождя ставим эмиттер сразу над игроком, без разгона из нуля.
func _snap_to_player() -> void:
	var player := _get_player()
	if player != null:
		global_position = player.global_position + Vector3(0.0, EMITTER_HEIGHT, 0.0)


func _get_player() -> Node3D:
	if _player != null and is_instance_valid(_player):
		return _player
	if not is_inside_tree():
		return null
	_player = get_tree().get_first_node_in_group("player") as Node3D
	return _player


# ---------------------------------------------------------------------------
# Автополив
# ---------------------------------------------------------------------------

## Дождь поливает только то, что в этом нуждается: грядка с культурой, ещё не
## созревшая и не политая. Идёт через apply_intent — визуалы и сейв узнают об
## этом как об обычном действии игрока.
func _water_plots() -> void:
	for plot_id in WorldState.PLOT_IDS:
		var plot := WorldState.get_plot(plot_id)
		if plot.is_empty():
			continue
		if String(plot.get("crop", "")).is_empty():
			continue
		if float(plot.get("growth", 0.0)) >= 1.0:
			continue
		if bool(plot.get("watered", false)):
			continue
		WorldState.apply_intent({
			"action": "set_plot",
			"plot_id": plot_id,
			"data": {"watered": true},
		})
