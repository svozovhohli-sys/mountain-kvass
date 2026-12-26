extends Node3D
## Горная долина — главная сцена-прототип (Фаза 1, Шаг 2).
##
## Здесь только «дирижёр»: пресет графики, суточный цикл (солнце и небо) и
## скрытый режим замера.
## Геометрию собирает ValleyBuilder, интерфейс — HUD/PauseMenu, игрок — Player.
##
## Суточный цикл: 18 реальных минут = 1 игровые сутки, то есть
## time_of_day += delta / 1080.0. 0.30 = 07:12, 0.5 = полдень, 0.75 = закат.
##
## Скрытый режим проверки:
##   godot --path <project> --rendering-driver opengl3 -- --smoke-test
## рендерит SMOKE_FRAMES кадров реальной долины с камеры игрока и проверяет
## бюджет HD 8670M: FPS >= 30, draw_calls <= 250, primitives < 30 000.
## Код возврата 0 — бюджет соблюдён, 2 — вылезли за бюджет.

const SMOKE_TEST_FLAG := "--smoke-test"
const SMOKE_FRAMES := 60
const WARMUP_FRAMES := 20

const DAY_LENGTH_SECONDS := 1080.0
const MORNING_TIME := 0.30

## Течение ручья: сдвиг UV в секунду. Одна текстура = 2 м мира, поэтому
## 0.34 ≈ 0.7 м/с — спокойная горная речка. Меняется только uv1_offset
## материала, геометрия не пересобирается: для GPU это бесплатно.
const WATER_FLOW_SPEED := 0.34

## Водяное колесо у мостика: узел строит ValleyBuilder, здесь только вращение
## вокруг его локальной оси Z (меш колеса лежит в плоскости XY).
## 0.45 рад/с — оборот за ~14 секунд: читается как настоящий водяной привод,
## но не мельтешит.
const WATER_WHEEL_SPEED := 0.45

const BUDGET_MIN_FPS := 30.0
const BUDGET_MAX_DRAW_CALLS := 250
const BUDGET_MAX_PRIMITIVES := 30000

const SUN_WARM := Color(1.0, 0.68, 0.42)
const SUN_NOON := Color(1.0, 0.96, 0.88)
const SUN_NIGHT := Color(0.42, 0.52, 0.78)
const SUN_NIGHT_ENERGY := 0.05

## Свет в окнах: с 0.76 суток (закат) до 0.84 эмиссия плавно разгорается,
## утром гаснет между 0.22 и 0.14. Днём стекло снова просто прозрачное.
const WINDOW_GLOW_ENERGY := 0.85
const WINDOW_GLOW_EVENING := 0.76
const WINDOW_GLOW_MORNING := 0.22
## Длина «разгорания/затухания» в долях суток (~2.9 реальных минуты).
const WINDOW_GLOW_FADE := 0.08
const WINDOW_GLOW_COLOR := Color(1.0, 0.78, 0.45)

## Динамическое небо: ключевые кадры по WorldState.time_of_day (0..1).
## Все массивы выровнены по индексу и должны оставаться одной длины. Между
## кадрами значения интерполируются через smoothstep, поэтому рассвет и закат
## перетекают плавно, а не «щёлкают».
## 0.25 — утро, 0.50 — полдень, 0.75 — закат, 0.0 / 0.95+ — ночь.
## Ночь намеренно глубоко-синяя, а не чёрная: долина остаётся читаемой.
const SKY_STOPS := [0.00, 0.15, 0.25, 0.50, 0.75, 0.85, 0.95]
## Верх неба.
const SKY_TOP_COLORS := [
	Color(0.055, 0.085, 0.190), # ночь: глубокий тёмно-синий
	Color(0.100, 0.140, 0.280), # предрассветные сумерки
	Color(0.400, 0.600, 0.850), # утро: светло-голубой верх
	Color(0.280, 0.480, 0.720), # полдень: тёплое голубое небо
	Color(0.420, 0.380, 0.640), # закат: сиренево-синий верх
	Color(0.150, 0.150, 0.320), # сумерки после заката
	Color(0.055, 0.085, 0.190), # ночь (цикл замкнут)
]
## Горизонт неба.
const SKY_HORIZON_COLORS := [
	Color(0.140, 0.180, 0.320), # ночь: синий, но не чёрный
	Color(0.330, 0.280, 0.360), # предрассветная полоса
	Color(0.960, 0.730, 0.620), # утро: мягкий розово-золотистый
	Color(0.860, 0.880, 0.880), # полдень: светлый горизонт
	Color(0.980, 0.620, 0.420), # закат: оранжево-персиковый
	Color(0.520, 0.360, 0.400), # сумерки: тлеющий пепел заката
	Color(0.140, 0.180, 0.320), # ночь
]
## Горизонт «земли»: нижняя половина небесной сферы под линией горизонта.
const SKY_GROUND_HORIZON_COLORS := [
	Color(0.085, 0.110, 0.185),
	Color(0.150, 0.140, 0.180),
	Color(0.420, 0.380, 0.330),
	Color(0.520, 0.500, 0.440),
	Color(0.430, 0.330, 0.290),
	Color(0.180, 0.160, 0.190),
	Color(0.085, 0.110, 0.185),
]
## Множитель базового ambient_light_energy пресета: днём ярче, вечером и
## ночью мягче — сумерки ощущаются как вечер, а не как «просто тусклый день».
const SKY_AMBIENT_FACTORS := [0.50, 0.62, 0.85, 1.10, 0.90, 0.65, 0.50]

@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var sun: DirectionalLight3D = $Sun
@onready var player: Player = $Player
@onready var builder: Node3D = $ValleyBuilder

## «Живость» долины: облака, птицы, светлячки и фонари. Узел создаётся здесь,
## если его нет в сцене, — так valley.tscn остаётся без лишних зависимостей.
var _valley_life: ValleyLife

var _smoke_test := false
var _frames := 0
var _measured_frames := 0
var _frame_time_sum := 0.0
var _last_day := 1
var _water_material: StandardMaterial3D
## Водяное колесо: ссылку отдаёт ValleyBuilder (как и материал ручья).
var _water_wheel: Node3D
## Материал окон: ссылку отдаёт ValleyBuilder. Вечером и ночью у него плавно
## растёт тёплая эмиссия — в домах «зажигается» свет.
var _glass_material: StandardMaterial3D

## Динамическое небо правит ambient_light_energy каждый кадр, поэтому базовое
## значение пресета запоминаем один раз на объект Environment: при смене
## пресета в меню паузы приходит другой Environment, и его база берётся заново.
## Кэш по instance_id обязателен: ресурс пресета в ResourceLoader общий, и при
## возврате к тому же пресету в нём уже лежит наше «ночное» значение.
var _ambient_base := 0.85
var _ambient_bases := {}


func _ready() -> void:
	GraphicsSettings.apply_preset(GraphicsSettings.get_preset(), world_environment, sun)
	_last_day = WorldState.day
	_ensure_valley_life()
	# Материал ручья живёт в ValleyBuilder: сдвигаем ему UV, а не геометрию.
	_water_material = builder.get("water_material") as StandardMaterial3D
	# Колесо тоже строит ValleyBuilder: здесь мы его только крутим.
	_water_wheel = builder.get("water_wheel") as Node3D
	# Окна: материал стекла живёт в ValleyBuilder, здесь только правим эмиссию.
	_glass_material = builder.get("glass_material") as StandardMaterial3D

	_smoke_test = OS.get_cmdline_user_args().has(SMOKE_TEST_FLAG)
	if _smoke_test:
		# Замер всегда днём и без захвата мыши, чтобы цифры были сравнимы.
		WorldState.time_of_day = 0.34
		if player != null:
			player.set_input_locked(true)
		print("[smoke] start renderer=%s adapter=%s preset=%s vsync=%s" % [
			ProjectSettings.get_setting("rendering/renderer/rendering_method", "?"),
			GraphicsSettings.get_adapter_name(),
			GraphicsSettings.get_preset(),
			str(GraphicsSettings.get_vsync()),
		])

	_update_sun(WorldState.time_of_day)


func _process(delta: float) -> void:
	_tick_day(delta)
	_flow_water(delta)
	_spin_water_wheel(delta)

	if not _smoke_test:
		return

	_frames += 1
	if _frames > WARMUP_FRAMES:
		_frame_time_sum += delta
		_measured_frames += 1

	if _frames >= SMOKE_FRAMES + WARMUP_FRAMES:
		_finish_smoke_test()


# ---------------------------------------------------------------------------
# Живость долины (облака, птицы, светлячки, фонари)
# ---------------------------------------------------------------------------

## ValleyLife — самостоятельный узел: если его нет в сцене, создаём и добавляем
## сами, поэтому valley.tscn остаётся без лишней зависимости. Позиции фонарей
## (крыльцо, лавка) и зоны светлячков у него по умолчанию совпадают с долиной.
func _ensure_valley_life() -> void:
	_valley_life = get_node_or_null("ValleyLife") as ValleyLife
	if _valley_life != null:
		return
	_valley_life = ValleyLife.new()
	_valley_life.name = "ValleyLife"
	add_child(_valley_life)
	# Стартовое время берём из состояния мира: после загрузки сохранения или
	# сна долина может начаться не с утра.
	_valley_life.set_day_time(WorldState.time_of_day)


# ---------------------------------------------------------------------------
# Суточный цикл
# ---------------------------------------------------------------------------

func _tick_day(delta: float) -> void:
	var time_of_day := WorldState.time_of_day + delta / DAY_LENGTH_SECONDS
	if time_of_day >= 1.0:
		time_of_day -= 1.0
		WorldState.day += 1
		_last_day = WorldState.day
		EventBus.day_changed.emit(WorldState.day, WorldState.time_of_day)
	WorldState.time_of_day = time_of_day
	_update_sun(time_of_day)
	# Фонари, светлячки, облака и птицы живут в ValleyLife: он сам решает, что
	# включать по текущему времени суток.
	if _valley_life != null:
		_valley_life.set_day_time(WorldState.time_of_day)


## Ручей «течёт»: сдвигаем uv1_offset материала вдоль русла (ось X). fposmod
## не даёт значению расти бесконечно — через час игры float начал бы «дёргаться».
func _flow_water(delta: float) -> void:
	if _water_material == null:
		return
	var offset := _water_material.uv1_offset
	offset.x = fposmod(offset.x - WATER_FLOW_SPEED * delta, 64.0)
	_water_material.uv1_offset = offset


## Водяное колесо: медленное равномерное вращение вокруг собственной оси Z.
## rotate_z крутит вокруг локального Z узла, а origin колеса совпадает с осью,
## поэтому меш просто крутится на месте — без накопления ошибки и без анимации.
func _spin_water_wheel(delta: float) -> void:
	if _water_wheel == null:
		return
	_water_wheel.rotate_z(delta * WATER_WHEEL_SPEED)


func _update_sun(time_of_day: float) -> void:
	# Небо обновляем до выхода по sun: оно не должно зависеть от наличия света.
	_apply_sky(time_of_day)
	_update_window_glow(time_of_day)

	if sun == null:
		return

	# 0.25 — восход на востоке, 0.5 — зенит, 0.75 — закат.
	var solar := (time_of_day - 0.25) * TAU
	var elevation := sin(solar)
	var azimuth := cos(solar)

	var direction := Vector3(azimuth * 60.0, elevation * 60.0, 26.0)
	if direction.length_squared() < 1.0:
		direction = Vector3(0.0, 60.0, 26.0)
	sun.look_at_from_position(direction, Vector3.ZERO, Vector3.UP)

	var daylight := clampf(elevation * 2.2 + 0.15, 0.0, 1.0)
	sun.light_energy = lerpf(SUN_NIGHT_ENERGY, 1.15, daylight)

	if elevation > 0.25:
		sun.light_color = SUN_WARM.lerp(SUN_NOON, clampf((elevation - 0.25) / 0.5, 0.0, 1.0))
	elif elevation > 0.0:
		sun.light_color = SUN_WARM
	else:
		sun.light_color = SUN_WARM.lerp(SUN_NIGHT, clampf(-elevation * 3.0, 0.0, 1.0))

	sun.visible = elevation > -0.25


## Окна домов: днём эмиссия нулевая (стекло просто прозрачное), вечером и
## ночью плавно разгорается тёплый свет. Порог вечера — 0.76 (закат), утро —
## 0.22; переходам даём WINDOW_GLOW_FADE суток, поэтому свет не «щёлкает».
func _update_window_glow(time_of_day: float) -> void:
	if _glass_material == null:
		return
	var glow := 0.0
	if time_of_day >= WINDOW_GLOW_EVENING:
		glow = (time_of_day - WINDOW_GLOW_EVENING) / WINDOW_GLOW_FADE
	elif time_of_day <= WINDOW_GLOW_MORNING:
		glow = (WINDOW_GLOW_MORNING - time_of_day) / WINDOW_GLOW_FADE
	glow = smoothstep(0.0, 1.0, clampf(glow, 0.0, 1.0))
	_glass_material.emission_enabled = true
	_glass_material.emission = WINDOW_GLOW_COLOR
	_glass_material.emission_energy_multiplier = WINDOW_GLOW_ENERGY * glow


## Плавное динамическое небо и мягкое окружение по времени суток.
##
## Материал неба приходит из пресета графики (GraphicsSettings.apply_preset),
## поэтому здесь мы его только читаем-правим: если в Environment не
## ProceduralSkyMaterial (кастомный скайбокс), молча ничего не делаем.
## Цвета интерполируются между ключевыми кадрами SKY_* через smoothstep —
## на рассвете и закате переходы тянутся, а не переключаются.
func _apply_sky(time_of_day: float) -> void:
	if world_environment == null:
		return
	var env := world_environment.environment
	if env == null:
		return

	# Ищем сегмент ключевых кадров, в который попало текущее время суток.
	var count := SKY_STOPS.size()
	var index := 0
	while index < count - 2 and time_of_day >= float(SKY_STOPS[index + 1]):
		index += 1
	var next := mini(index + 1, count - 1)
	var t0 := float(SKY_STOPS[index])
	var t1 := float(SKY_STOPS[next])
	var blend := 0.0
	if t1 > t0:
		blend = clampf((time_of_day - t0) / (t1 - t0), 0.0, 1.0)
	blend = smoothstep(0.0, 1.0, blend)

	var sky := env.sky
	if sky != null:
		var material := sky.sky_material
		if material is ProceduralSkyMaterial:
			var procedural := material as ProceduralSkyMaterial
			procedural.sky_top_color = _blend_stop(SKY_TOP_COLORS, index, next, blend)
			procedural.sky_horizon_color = _blend_stop(SKY_HORIZON_COLORS, index, next, blend)
			procedural.ground_horizon_color = _blend_stop(SKY_GROUND_HORIZON_COLORS, index, next, blend)

	# Базу берём из пресета по одному разу на каждый Environment: динамика только
	# масштабирует её, чтобы «Низкие» оставались темнее «Высоких».
	var env_id := env.get_instance_id()
	if not _ambient_bases.has(env_id):
		_ambient_bases[env_id] = env.ambient_light_energy
	_ambient_base = float(_ambient_bases[env_id])
	var ambient_factor := lerpf(
		float(SKY_AMBIENT_FACTORS[index]), float(SKY_AMBIENT_FACTORS[next]), blend
	)
	env.ambient_light_energy = _ambient_base * ambient_factor


func _blend_stop(stops: Array, from: int, to: int, blend: float) -> Color:
	var a: Color = stops[from]
	var b: Color = stops[to]
	return a.lerp(b, blend)


# ---------------------------------------------------------------------------
# Smoke test: реальные кадры долины + бюджет
# ---------------------------------------------------------------------------

func _finish_smoke_test() -> void:
	_smoke_test = false

	var avg_frame_ms := 1000.0 * _frame_time_sum / float(maxi(_measured_frames, 1))
	var avg_fps := 1000.0 / maxf(avg_frame_ms, 0.001)
	var viewport_size := get_viewport().get_visible_rect().size
	var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var primitives := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var objects := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	var rs_draw_calls := int(
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	)
	var rs_primitives := int(
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	)

	print("[smoke] adapter=%s" % RenderingServer.get_video_adapter_name())
	print("[smoke] adapter_os=%s" % str(OS.get_video_adapter_driver_info()))
	print("[smoke] api=%s" % RenderingServer.get_video_adapter_api_version())
	print("[smoke] renderer=%s preset=%s vsync=%s window_mode=%d" % [
		ProjectSettings.get_setting("rendering/renderer/rendering_method", "?"),
		GraphicsSettings.get_preset(),
		"on" if GraphicsSettings.get_vsync() else "off",
		DisplayServer.window_get_vsync_mode(),
	])
	print("[smoke] window=%dx%d" % [int(viewport_size.x), int(viewport_size.y)])
	print("[smoke] frames=%d fps=%.1f frame_ms=%.2f engine_fps=%d" % [
		_measured_frames, avg_fps, avg_frame_ms, Engine.get_frames_per_second(),
	])
	print("[smoke] draw_calls=%d primitives=%d objects=%d" % [draw_calls, primitives, objects])
	print("[smoke] rs_draw_calls=%d rs_primitives=%d" % [rs_draw_calls, rs_primitives])

	var fps_ok := avg_fps >= BUDGET_MIN_FPS
	var draw_ok := draw_calls <= BUDGET_MAX_DRAW_CALLS
	var prim_ok := primitives < BUDGET_MAX_PRIMITIVES
	print("[smoke] budget: fps>=%.0f: %s (%.1f) | draw_calls<=%d: %s (%d) | primitives<%d: %s (%d)" % [
		BUDGET_MIN_FPS, "OK" if fps_ok else "FAIL", avg_fps,
		BUDGET_MAX_DRAW_CALLS, "OK" if draw_ok else "FAIL", draw_calls,
		BUDGET_MAX_PRIMITIVES, "OK" if prim_ok else "FAIL", primitives,
	])

	if fps_ok and draw_ok and prim_ok:
		print("[smoke] OK")
		get_tree().quit(0)
	else:
		print("[smoke] OVER BUDGET")
		get_tree().quit(2)
