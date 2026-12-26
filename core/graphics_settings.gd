extends Node
## Пресеты графики (autoload `GraphicsSettings`).
## Таблица ARCHITECTURE.md §5.1. Пресет = Environment .tres + тени + MSAA + масштаб + дальность.
## Выбор хранится в `user://settings.cfg`.

const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_SECTION := "graphics"
const SETTINGS_KEY := "preset"
const VSYNC_KEY := "vsync"
const DEFAULT_PRESET := "medium"
## Дальность отсечения камеры не бывает меньше этого значения: горный хребет
## (KvassModels.make_mountain_ring_mesh, гребень на 115 м, внешний склон на 130 м)
## должен попадать в кадр на любом пресете, иначе долина «обрывается» в туман.
const SKYLINE_FAR := 280.0
## Группа травяного поля (MultiMesh). Пресет «Низкие» уменьшает у него
## visible_instance_count: трава — самый массовый декор долины, и треть пучков
## можно убрать без потери картинки. Имя повторено в world/valley/valley_builder.gd.
const GRASS_FIELD_GROUP := "grass_field"
const LOW_END_HINTS: Array[String] = [
	"HD 8",
	"HD 7",
	"RADEON HD",
	"INTEL HD",
	"UHD",
]

## Ключи пресета:
##   shadows                — включены ли тени солнца вообще;
##   shadow_max_distance    — до какой дистанции рисуются тени (м). Только
##                            ближний план: дальние каскады стоили целого
##                            теневого прохода по всей карте и давали «полосы»
##                            на рельефе;
##   shadow_splits          — 2 = два каскада (ближний + дальний), 1 = один;
##   shadow_bias            — смещение теневой карты по глубине: слишком мало —
##                            рябь (acne), слишком много — тень «отрывается»;
##   shadow_normal_bias     — дополнительное смещение по нормали поверхности;
##   soft_shadow_filter     — качество фильтра мягких теней солнца (RenderingServer.SHADOW_QUALITY_*);
##   light_angular_distance — угловой диаметр солнца в градусах: чем больше, тем шире
##                            полутень и «киношнее» тень у предметов (0 — резкая тень);
##   screen_space_aa        — FXAA поверх геометрии: лечит «лесенки» на кромках,
##                            которые не закрывает MSAA (травы, листья, провода);
##   grass_density          — доля пучков травы, которые рисуются (1.0 — все).
##                            Трава — самый массовый MultiMesh: на «Низких»
##                            половина пучков уходит, поле остаётся плотным
##                            вблизи и редеет к горизонту, где его съедает туман.
const PRESETS := {
	"low": {
		"environment": "res://world/lighting/env_low.tres",
		"shadows": false,
		"shadow_max_distance": 30.0,
		"shadow_splits": 1,
		"shadow_bias": 0.08,
		"shadow_normal_bias": 2.0,
		"shadow_size": 512,
		"soft_shadow_filter": RenderingServer.SHADOW_QUALITY_HARD,
		"light_angular_distance": 0.0,
		"msaa_3d": Viewport.MSAA_DISABLED,
		"msaa_2d": Viewport.MSAA_DISABLED,
		"screen_space_aa": Viewport.SCREEN_SPACE_AA_DISABLED,
		"scaling_3d": 0.85,
		"draw_distance": 60.0,
		"grass_density": 0.5,
		"glow": false,
		"vsync": false,
	},
	"medium": {
		"environment": "res://world/lighting/env_medium.tres",
		"shadows": true,
		"shadow_max_distance": 70.0,
		"shadow_splits": 2,
		"shadow_bias": 0.04,
		"shadow_normal_bias": 1.5,
		"shadow_size": 1024,
		"soft_shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		"light_angular_distance": 0.5,
		"msaa_3d": Viewport.MSAA_2X,
		"msaa_2d": Viewport.MSAA_DISABLED,
		"screen_space_aa": Viewport.SCREEN_SPACE_AA_FXAA,
		"scaling_3d": 1.0,
		"draw_distance": 120.0,
		"grass_density": 1.0,
		"glow": true,
		"vsync": true,
	},
	"high": {
		"environment": "res://world/lighting/env_high.tres",
		"shadows": true,
		"shadow_max_distance": 80.0,
		"shadow_splits": 2,
		"shadow_bias": 0.03,
		"shadow_normal_bias": 1.2,
		"shadow_size": 4096,
		"soft_shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
		"light_angular_distance": 0.8,
		"msaa_3d": Viewport.MSAA_4X,
		"msaa_2d": Viewport.MSAA_2X,
		"screen_space_aa": Viewport.SCREEN_SPACE_AA_FXAA,
		"scaling_3d": 1.0,
		"draw_distance": 200.0,
		"grass_density": 1.0,
		"glow": true,
		"vsync": true,
	},
}

var current_preset: String = DEFAULT_PRESET
## VSync выключен на «Низких»: на dual-GPU HD 8670M он режет кадр до 30 FPS.
var vsync_enabled: bool = false
## true, если игрок выбирал VSync руками — тогда пресеты его больше не трогают.
var _vsync_explicit: bool = false


func _ready() -> void:
	_load_settings()
	_apply_vsync(vsync_enabled)


func get_available_presets() -> Array[String]:
	return ["low", "medium", "high"]


func get_preset() -> String:
	return current_preset


func has_preset(preset_name: String) -> bool:
	return PRESETS.has(preset_name)


## Имя видеоадаптера. В Godot 4.4 нет OS.get_video_adapter_name(): берём GL-строку
## у RenderingServer, а если рендер ещё/уже не поднят (headless) — из OS driver info.
func get_adapter_name() -> String:
	var adapter := RenderingServer.get_video_adapter_name()
	if not adapter.is_empty():
		return adapter
	var driver_info := OS.get_video_adapter_driver_info()
	if driver_info.is_empty():
		return ""
	return " ".join(driver_info)


## Определяет пресет по строке видеоадаптера. Старые Radeon/Intel HD — «Низкие».
func detect_preset() -> String:
	return detect_preset_for_adapter(get_adapter_name())


func detect_preset_for_adapter(adapter_name: String) -> String:
	if is_low_end_adapter(adapter_name):
		return "low"
	return DEFAULT_PRESET


func is_low_end_adapter(adapter_name: String) -> bool:
	var upper := adapter_name.to_upper()
	# "Radeon(tm) HD Graphics" -> "RADEON HD GRAPHICS", чтобы подсказка "RADEON HD" сработала.
	for token in ["(TM)", "(R)", "(C)"]:
		upper = upper.replace(token, "")
	while upper.contains("  "):
		upper = upper.replace("  ", " ")
	for hint in LOW_END_HINTS:
		if upper.contains(hint):
			return true
	return false


## Применяет пресет к сцене: Environment, мягкие тени солнца, сглаживание
## (MSAA + FXAA), масштаб 3D, дальность камер.
func apply_preset(preset_name: String, world_env: WorldEnvironment = null, sun: DirectionalLight3D = null) -> void:
	var resolved := preset_name if PRESETS.has(preset_name) else "low"
	current_preset = resolved
	var cfg: Dictionary = PRESETS[resolved]

	if world_env != null:
		var env: Environment = load(String(cfg["environment"])) as Environment
		if env != null:
			world_env.environment = env

	if sun != null:
		sun.shadow_enabled = bool(cfg["shadows"])
		# Тени — только вблизи: дальние каскады (120–200 м) стоили целого
		# теневого прохода по всей карте, а на рельефе давали полосы.
		sun.directional_shadow_max_distance = float(cfg["shadow_max_distance"])
		if int(cfg["shadow_splits"]) >= 2:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			# Первый каскад — 35% дистанции: у ног честная тень, дальше мягкая.
			# Смешиваем границы каскадов: без этого между ними видны швы теней.
			sun.directional_shadow_split_1 = 0.35
			sun.directional_shadow_blend_splits = true
		else:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		# Смещения теневой карты: без них на подразделённом рельефе и на
		# траве-плоскостях появляется рябь (shadow acne), а слишком большие
		# отрывают тень от объекта «парящей» подошвой.
		sun.shadow_bias = float(cfg["shadow_bias"])
		sun.shadow_normal_bias = float(cfg["shadow_normal_bias"])
		# Кромка теней гаснет до конца дистанции: каскад не обрывается жёсткой
		# линией поперёк двора.
		sun.directional_shadow_fade_start = 0.85
		# Угловой диаметр солнца задаёт ширину полутени: мягкая, «киношная» тень
		# вместо ножевой кромки. 0 — резкая тень (как на «Низких»).
		sun.light_angular_distance = float(cfg["light_angular_distance"])

	# Размер shadow-атласа — настройка проекта, честно применяется после перезапуска.
	ProjectSettings.set_setting(
		"rendering/lights_and_shadows/directional_shadow/size",
		int(cfg["shadow_size"])
	)

	# Мягкость теней: ProjectSettings — для следующего запуска, а RenderingServer
	# применяет качество фильтра сразу, без перезагрузки сцены из меню паузы.
	var soft_shadow := int(cfg["soft_shadow_filter"])
	ProjectSettings.set_setting(
		"rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality",
		soft_shadow
	)
	RenderingServer.directional_soft_shadow_filter_set_quality(soft_shadow)

	var viewport := get_viewport()
	if viewport != null:
		viewport.msaa_3d = int(cfg["msaa_3d"])
		viewport.msaa_2d = int(cfg["msaa_2d"])
		# FXAA поверх MSAA: геометрия уже сглажена, а прозрачные кромки травы,
		# листвы и дальних елей — нет. Стоит почти ничего и убирает «лесенки».
		viewport.screen_space_aa = int(cfg["screen_space_aa"])
		viewport.scaling_3d_scale = float(cfg["scaling_3d"])

	_apply_camera_distance(float(cfg["draw_distance"]))
	apply_vegetation_density(float(cfg["grass_density"]))

	# VSync по умолчанию привязан к пресету, пока игрок не выбрал его вручную.
	if not _vsync_explicit and cfg.has("vsync"):
		vsync_enabled = bool(cfg["vsync"])
		_apply_vsync(vsync_enabled)
		save_vsync(vsync_enabled)

	save_preset(resolved)


func _apply_camera_distance(draw_distance: float) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var far_plane := maxf(draw_distance + 20.0, SKYLINE_FAR)
	for node in tree.get_nodes_in_group("game_camera"):
		if node is Camera3D:
			(node as Camera3D).far = far_plane


## Пресет текущего качества: GraphicsSettings.get_preset() + его таблица.
func get_preset_config() -> Dictionary:
	return PRESETS.get(current_preset, PRESETS["low"])


## Доля нарисованных пучков травы (группа "grass_field"). visibility_range_end
## для этого не годится: он считается по дистанции до origin узла, а у поля
## травы origin в центре долины — при уходе игрока к лавке пропало бы всё поле
## целиком. visible_instance_count режет хвост буфера, а он заполнен так, что
## сначала идут густые площадки у двора и берегов, потом редкий диск по долине:
## на «Низких» редеет именно дальняя трава, двор остаётся плотным.
## Вызывается из apply_preset и из ValleyBuilder после сборки растительности.
func apply_vegetation_density(ratio: float) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var clamped := clampf(ratio, 0.05, 1.0)
	for node in tree.get_nodes_in_group(GRASS_FIELD_GROUP):
		if node is not MultiMeshInstance3D:
			continue
		var multimesh: MultiMesh = (node as MultiMeshInstance3D).multimesh
		if multimesh == null or multimesh.instance_count <= 0:
			continue
		if clamped >= 1.0:
			multimesh.visible_instance_count = -1
		else:
			multimesh.visible_instance_count = maxi(
				1, int(round(float(multimesh.instance_count) * clamped)))


func save_preset(preset_name: String) -> void:
	if not PRESETS.has(preset_name):
		return
	current_preset = preset_name
	var cfg := ConfigFile.new()
	# Не теряем чужие настройки, если файл уже существует.
	cfg.load(SETTINGS_PATH)
	cfg.set_value(SETTINGS_SECTION, SETTINGS_KEY, preset_name)
	var err := cfg.save(SETTINGS_PATH)
	if err != OK:
		push_error("GraphicsSettings: не удалось сохранить %s (ошибка %d)" % [SETTINGS_PATH, err])


# ---------------------------------------------------------------------------
# VSync
# ---------------------------------------------------------------------------

func get_vsync() -> bool:
	return vsync_enabled


## Ручной выбор игрока. Переживает смену пресета и сохраняется в settings.cfg.
func set_vsync(enabled: bool) -> void:
	_vsync_explicit = true
	vsync_enabled = enabled
	_apply_vsync(enabled)
	save_vsync(enabled)


func toggle_vsync() -> bool:
	set_vsync(not vsync_enabled)
	return vsync_enabled


func save_vsync(enabled: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value(SETTINGS_SECTION, VSYNC_KEY, enabled)
	var err := cfg.save(SETTINGS_PATH)
	if err != OK:
		push_error("GraphicsSettings: не удалось сохранить VSync в %s (ошибка %d)" % [SETTINGS_PATH, err])


func _apply_vsync(enabled: bool) -> void:
	# В headless нет окна — DisplayServer не умеет менять режим синхронизации.
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if enabled else DisplayServer.VSYNC_DISABLED
	)


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	var loaded := cfg.load(SETTINGS_PATH) == OK

	var stored := ""
	if loaded:
		stored = String(cfg.get_value(SETTINGS_SECTION, SETTINGS_KEY, ""))
	current_preset = stored if PRESETS.has(stored) else detect_preset()

	if loaded and cfg.has_section_key(SETTINGS_SECTION, VSYNC_KEY):
		vsync_enabled = bool(cfg.get_value(SETTINGS_SECTION, VSYNC_KEY))
		_vsync_explicit = true
	else:
		vsync_enabled = _preset_default_vsync(current_preset)
		_vsync_explicit = false


func _preset_default_vsync(preset_name: String) -> bool:
	if not PRESETS.has(preset_name):
		return false
	return bool(PRESETS[preset_name].get("vsync", false))
