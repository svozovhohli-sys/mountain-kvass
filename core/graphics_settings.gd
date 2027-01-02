extends Node
## Пресеты графики (autoload `GraphicsSettings`).
## Таблица ARCHITECTURE.md §5.1. Пресет = Environment .tres + тени + MSAA + масштаб + дальность.
## Выбор хранится в `user://settings.cfg`.

const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_SECTION := "graphics"
const SETTINGS_KEY := "preset"
const VSYNC_KEY := "vsync"
const FPS_LIMIT_KEY := "fps_limit"
## Ограничитель FPS, по кругу кнопкой в паузе. 0 — без лимита.
const FPS_LIMIT_OPTIONS: Array[int] = [0, 30, 60, 90, 120, 144, 240]
const DEFAULT_PRESET := "medium"
## Дальность отсечения камеры не бывает меньше этого значения: горный хребет
## (KvassModels.make_mountain_ring_mesh, гребень на 115 м, внешний склон на 130 м)
## должен попадать в кадр на любом пресете, иначе долина «обрывается» в туман.
const SKYLINE_FAR := 280.0
## Поле травы уменьшает visible_instance_count только на «Низких» (0.75 —
## дальняя четверть пучков уходит, двор остаётся плотным).
## Имя повторено в world/valley/valley_builder.gd.
const GRASS_FIELD_GROUP := "grass_field"
## Идентификаторы рендер-метода. Ultra — только для Forward+: SDFGI/SSIL/
## volumetric на GL Compatibility молча игнорируются, а 4× MSAA и теневой атлас
## 4096 топят HD-серию (GRAPHICS_PLAN §1.6, §8.4).
const RENDERER_GL_COMPAT := "gl_compatibility"
const RENDERER_FORWARD_PLUS := "forward_plus"
## Глобальные настройки проекта (§3.6): применяются после перезапуска, рантайм
## размер атласа и фильтр теней дублируем через RenderingServer.
const SHADOW_SIZE_SETTING := "rendering/lights_and_shadows/directional_shadow/size"
## У направленных теней в 4.4 нет отдельной ProjectSettings-настройки атласа:
## его размер задаётся только на старте через RenderingServer, поэтому ключ
## shadow_atlas применяется рантайм-вызовом (см. _apply_renderer_limits).
const SHADOW_16_BITS_SETTING := "rendering/lights_and_shadows/directional_shadow/16_bits"
const SOFT_SHADOW_SETTING := "rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality"
## Enum проектной настройки: 0 — выкл, 1 — 2×, 2 — 4×, 3 — 8×, 4 — 16×.
## 4× — компромисс для всех пресетов: на «Низких» меньше «мыла» на дороге,
## на 2K-текстурах почти бесплатно (§3.6).
const ANISOTROPIC_SETTING := "rendering/textures/default_filters/anisotropic_filtering_level"
## Анизотропия по умолчанию — 4×; по пресетам ключ "anisotropic": low/medium 4×,
## high 8×, ultra 16× (0 выкл, 1 — 2×, 2 — 4×, 3 — 8×, 4 — 16×).
const ANISOTROPIC_LEVEL := 2
## TAA выключен на всех пресетах: на GL его нет, а на Forward+ он «мылит»
## стилизованную траву и провода (§3.6).
const TAA_SETTING := "rendering/anti_aliasing/quality/use_taa"
## Порядок пунктов пресета: от самого дешёвого к самому дорогому.
const PRESET_ORDER: Array[String] = ["low", "medium", "high", "ultra"]
## Запасной Environment, если файла пресета ещё нет (env_ultra.tres — Фаза 1.8):
## без неба долина выглядит хуже, чем с чуть более дешёвым небом High.
const ENV_FALLBACK := "res://world/lighting/env_high.tres"
const LOW_END_HINTS: Array[String] = [
	"HD 8",
	"HD 7",
	"RADEON HD",
	"INTEL HD",
	"UHD",
]
## Топовые GPU, которым не стыдно предложить Ultra (только на Forward+).
const ULTRA_HINTS: Array[String] = [
	"RTX 40",
	"RTX 30",
	"RX 6",
	"RX 7",
	"ARC A7",
]

## Ключи пресета:
##   shadows                — включены ли тени солнца вообще;
##   shadow_max_distance    — до какой дистанции рисуются тени (м). Только
##                            ближний план: дальние каскады стоили целого
##                            теневого прохода по всей карте и давали «полосы»
##                            на рельефе;
##   shadow_mode            — число каскадов: 1 (orthogonal), 2, 4 (GRAPHICS_PLAN §3.5);
##   shadow_splits          — устаревший алиас shadow_mode: остаётся в таблице для
##                            контракта tests/test_presets.gd, всегда равен ему;
##   shadow_split_1/2/3     — границы каскадов в долях shadow_max_distance;
##   shadow_blend           — смешивать границы каскадов (без швов теней);
##   shadow_atlas           — размер атласа направленных теней: применяется
##                            рантайм через RenderingServer (в ProjectSettings
##                            отдельного ключа для него в 4.4 нет);
##   shadow_16_bits         — 16-битная карта глубины: дешевле и точности хватает
##                            на низких/средних; на High/Ultra — 32 бита;
##   shadow_bias            — смещение теневой карты по глубине: слишком мало —
##                            рябь (acne), слишком много — тень «отрывается»;
##   shadow_normal_bias     — дополнительное смещение по нормали поверхности;
##   soft_shadow_filter     — качество фильтра мягких теней солнца (RenderingServer.SHADOW_QUALITY_*);
##   light_angular_distance — угловой диаметр солнца в градусах: чем больше, тем шире
##                            полутень и «киношнее» тень у предметов (0 — резкая тень);
##   screen_space_aa        — FXAA поверх геометрии: лечит «лесенки» на кромках,
##                            которые не закрывает MSAA (травы, листья, провода);
##   scaling_3d_mode        — 0 = bilinear, 1 = FSR1 (enum Viewport.Scaling3DMode).
##                            FSR — только Forward+; на GL откатывается к bilinear;
##   grass_density          — доля пучков травы, которые рисуются (1.0 — все).
##                            Трава — самый массовый MultiMesh: на «Низких»
##                            четверть дальних пучков уходит, поле остаётся
##                            плотным вблизи и редеет к горизонту, где его
##                            съедает туман.
##   renderer               — "any" | "forward_plus": на каком рендере пресет
##                            вообще предлагается (get_available_presets);
##   mesh_detail            — множитель числа сегментов процедурных моделей
##                            (1.0 — базовое, 2.0 — хай-поли, +100%);
##   debanding              — дизеринг градиентов неба/тумана (Viewport.use_debanding,
##                            только Forward+ high/ultra): убирает ступеньки на небе;
##   anisotropic            — анизотропная фильтрация текстур (0..4 = выкл..16×);
##   mesh_lod               — порог переключения LOD (Viewport.mesh_lod_threshold:
##                            меньше — дольше держится полная детализация);
##   fsr_sharpness          — резкость FSR1 (используется на high, где scaling 0.85 + FSR).
const PRESETS := {
	"low": {
		"renderer": "any",
		"environment": "res://world/lighting/env_low.tres",
		# Тени/glow/полный масштаб на low стоили ~4× FPS на HD 8670M (город 10 fps):
		# объём в городе дают blob-тени и AO, тени солнца — на medium+.
		"shadows": false,
		"shadow_mode": 1,
		"shadow_splits": 1,
		"shadow_max_distance": 28.0,
		"shadow_bias": 0.08,
		"shadow_normal_bias": 2.0,
		"shadow_size": 512,
		"shadow_atlas": 4096,
		"shadow_16_bits": true,
		"soft_shadow_filter": RenderingServer.SHADOW_QUALITY_HARD,
		"light_angular_distance": 0.0,
		"msaa_3d": Viewport.MSAA_DISABLED,
		"msaa_2d": Viewport.MSAA_DISABLED,
		"screen_space_aa": Viewport.SCREEN_SPACE_AA_FXAA,
		"scaling_3d": 0.75,
		"scaling_3d_mode": Viewport.SCALING_3D_MODE_BILINEAR,
		"draw_distance": 55.0,
		"grass_density": 0.35,
		"mesh_detail": 1.0,
		"debanding": false,
		"anisotropic": 2,
		"mesh_lod": 1.0,
		"fsr_sharpness": 0.2,
		"glow": false,
		"vsync": false,
	},
	"medium": {
		"renderer": "any",
		"environment": "res://world/lighting/env_medium.tres",
		"shadows": true,
		"shadow_mode": 2,
		"shadow_splits": 2,
		"shadow_split_1": 0.35,
		"shadow_blend": false,
		"shadow_max_distance": 70.0,
		"shadow_bias": 0.04,
		"shadow_normal_bias": 1.5,
		"shadow_size": 1024,
		"shadow_atlas": 4096,
		"shadow_16_bits": true,
		"soft_shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		"light_angular_distance": 0.5,
		"msaa_3d": Viewport.MSAA_2X,
		"msaa_2d": Viewport.MSAA_DISABLED,
		"screen_space_aa": Viewport.SCREEN_SPACE_AA_FXAA,
		"scaling_3d": 1.0,
		"scaling_3d_mode": Viewport.SCALING_3D_MODE_BILINEAR,
		"draw_distance": 120.0,
		"grass_density": 1.0,
		"mesh_detail": 1.0,
		"debanding": false,
		"anisotropic": 2,
		"mesh_lod": 1.0,
		"fsr_sharpness": 0.2,
		"glow": true,
		"vsync": true,
	},
	"high": {
		"renderer": "forward_plus",
		"environment": "res://world/lighting/env_high.tres",
		"shadows": true,
		"shadow_mode": 2,
		"shadow_splits": 2,
		"shadow_split_1": 0.35,
		"shadow_blend": true,
		"shadow_max_distance": 80.0,
		"shadow_bias": 0.03,
		"shadow_normal_bias": 1.2,
		"shadow_size": 2048,
		"shadow_atlas": 4096,
		"shadow_16_bits": false,
		"soft_shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
		"light_angular_distance": 0.8,
		"msaa_3d": Viewport.MSAA_2X,
		"msaa_2d": Viewport.MSAA_2X,
		"screen_space_aa": Viewport.SCREEN_SPACE_AA_FXAA,
		"scaling_3d": 0.85,
		"scaling_3d_mode": Viewport.SCALING_3D_MODE_FSR,
		"draw_distance": 200.0,
		"grass_density": 1.0,
		"mesh_detail": 2.0,
		"debanding": true,
		"anisotropic": 3,
		"mesh_lod": 0.5,
		"fsr_sharpness": 0.35,
		"glow": true,
		"vsync": true,
	},
	## Ultra — Forward+ only (GRAPHICS_PLAN §3.5–3.7): 4 каскада теней,
	## атлас 8192 и 32-битная карта глубины. env_ultra.tres появится в п. 1.8 —
	## до тех пор _resolve_environment_path откатывается на env_high.tres.
	"ultra": {
		"renderer": "forward_plus",
		"environment": "res://world/lighting/env_ultra.tres",
		"shadows": true,
		"shadow_mode": 4,
		"shadow_splits": 4,
		"shadow_split_1": 0.12,
		"shadow_split_2": 0.35,
		"shadow_split_3": 0.62,
		"shadow_blend": true,
		"shadow_max_distance": 120.0,
		"shadow_bias": 0.02,
		"shadow_normal_bias": 1.0,
		"shadow_size": 4096,
		"shadow_atlas": 8192,
		"shadow_16_bits": false,
		"soft_shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
		"light_angular_distance": 1.0,
		"msaa_3d": Viewport.MSAA_4X,
		"msaa_2d": Viewport.MSAA_2X,
		"screen_space_aa": Viewport.SCREEN_SPACE_AA_FXAA,
		"scaling_3d": 1.0,
		"scaling_3d_mode": Viewport.SCALING_3D_MODE_BILINEAR,
		"draw_distance": 280.0,
		"grass_density": 1.0,
		"mesh_detail": 2.0,
		"debanding": true,
		"anisotropic": 4,
		"mesh_lod": 0.25,
		"fsr_sharpness": 0.2,
		"glow": true,
		"vsync": true,
	},
}

var current_preset: String = DEFAULT_PRESET
## VSync выключен на «Низких»: на dual-GPU HD 8670M он режет кадр до 30 FPS.
var vsync_enabled: bool = false
## true, если игрок выбирал VSync руками — тогда пресеты его больше не трогают.
var _vsync_explicit: bool = false
## Ограничитель кадров (Engine.max_fps): 0 — выключен, иначе одно из FPS_LIMIT_OPTIONS.
var fps_limit: int = 0


func _ready() -> void:
	_load_settings()
	_apply_vsync(vsync_enabled)
	_apply_fps_limit(fps_limit)


## Идентификатор рендер-метода текущего запуска: "forward_plus" или
## "gl_compatibility". В headless RenderingServer отдаёт метод из project.godot,
## поэтому проверка работает и в тестах, и в живой игре.
func get_renderer_kind() -> String:
	var method := RenderingServer.get_current_rendering_method()
	if method.is_empty():
		method = String(ProjectSettings.get_setting(
			"rendering/renderer/rendering_method", RENDERER_GL_COMPAT))
	return RENDERER_FORWARD_PLUS if method == RENDERER_FORWARD_PLUS else RENDERER_GL_COMPAT


func is_forward_plus() -> bool:
	return get_renderer_kind() == RENDERER_FORWARD_PLUS


## Пресеты, которые есть смысл показывать игроку на текущем рендере.
## На GL Compatibility High/Ultra не предлагаются (GRAPHICS_PLAN §1.5, §8.4).
func get_available_presets() -> Array[String]:
	var kind := get_renderer_kind()
	var out: Array[String] = []
	for preset_name in PRESET_ORDER:
		if is_preset_supported_by(preset_name, kind):
			out.append(preset_name)
	return out


## Пресет есть в таблице и разрешён на текущем рендере.
func is_preset_available(preset_name: String) -> bool:
	return is_preset_supported_by(preset_name, get_renderer_kind())


func is_preset_supported_by(preset_name: String, renderer_kind: String) -> bool:
	if not PRESETS.has(preset_name):
		return false
	var required := String((PRESETS[preset_name] as Dictionary).get("renderer", "any"))
	if required == RENDERER_FORWARD_PLUS:
		return renderer_kind == RENDERER_FORWARD_PLUS
	return true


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
	# Ultra — только Forward+: на GL Compatibility его эффекты не работают,
	# а 4× MSAA и атлас 4096 не для HD-серии. Топовый GPU на GL получает Medium.
	if is_forward_plus() and is_ultra_adapter(adapter_name):
		return "ultra"
	return DEFAULT_PRESET


## Топовый GPU (RTX 30/40, RX 6000+, Arc A7xx): только они тянут Ultra.
## Средний класс (GTX 1050–1660, Iris Xe) остаётся на Medium: High сознательно
## не включается автоопределением, чтобы поведение осталось совместимым
## (tests/test_core.gd фиксирует GTX 1650 -> medium).
func is_ultra_adapter(adapter_name: String) -> bool:
	var upper := _normalize_adapter(adapter_name)
	for hint in ULTRA_HINTS:
		if upper.contains(hint):
			return true
	return false


func is_low_end_adapter(adapter_name: String) -> bool:
	var upper := _normalize_adapter(adapter_name)
	for hint in LOW_END_HINTS:
		if upper.contains(hint):
			return true
	return false


## "Radeon(tm) HD Graphics" -> "RADEON HD GRAPHICS", чтобы подсказка
## "RADEON HD" сработала, и двойные пробелы не ломали сравнение токенов.
func _normalize_adapter(adapter_name: String) -> String:
	var upper := adapter_name.to_upper()
	for token in ["(TM)", "(R)", "(C)"]:
		upper = upper.replace(token, "")
	while upper.contains("  "):
		upper = upper.replace("  ", " ")
	return upper


## Применяет пресет к сцене: Environment (копия ресурса), каскады теней,
## сглаживание/масштаб, лимиты рендера, дальность камер.
func apply_preset(preset_name: String, world_env: WorldEnvironment = null, sun: DirectionalLight3D = null) -> void:
	# Пресет, недоступный на текущем рендере (High/Ultra на GL) или неизвестный,
	# молча понижается до Low: игра обязана запуститься на любой сборке.
	var resolved := preset_name if is_preset_available(preset_name) else "low"
	current_preset = resolved
	var cfg: Dictionary = PRESETS[resolved]

	if world_env != null:
		var env_path := _resolve_environment_path(cfg)
		if not env_path.is_empty():
			var env: Environment = load(env_path) as Environment
			if env != null:
				# Копия ресурса: рантайм-правки Environment (SDFGI/SSAO/tonemap,
				# погода) не должны «залипать» в общем .tres между переключениями
				# пресетов и между запусками (§3.9, env_duplicate).
				world_env.environment = env.duplicate(true) as Environment

	_apply_shadow_mode(cfg, sun)
	_apply_renderer_limits(cfg, get_viewport())

	_apply_camera_distance(float(cfg["draw_distance"]))
	apply_vegetation_density(float(cfg["grass_density"]))

	# VSync по умолчанию привязан к пресету, пока игрок не выбрал его вручную.
	if not _vsync_explicit and cfg.has("vsync"):
		vsync_enabled = bool(cfg["vsync"])
		_apply_vsync(vsync_enabled)
		save_vsync(vsync_enabled)

	save_preset(resolved)


## Тени солнца: 1 / 2 / 4 каскада (§3.5). Для 4 каскадов нужны три границы,
## для 2 — только split_1; orthogonal их не использует. Смешивание границ
## включается по таблице: на Medium швов не видно и без него, а на High/Ultra
## без blend между каскадами заметна ступенька плотности теней.
func _apply_shadow_mode(preset: Dictionary, sun: DirectionalLight3D) -> void:
	if sun == null:
		return

	sun.shadow_enabled = bool(preset.get("shadows", false))
	# Тени — только вблизи: дальние каскады (120–200 м) стоили целого теневого
	# прохода по всей карте, а на рельефе давали полосы.
	sun.directional_shadow_max_distance = float(preset.get("shadow_max_distance", 30.0))

	var splits := int(preset.get("shadow_mode", preset.get("shadow_splits", 1)))
	if splits >= 4:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		# Границы строго по возрастанию: ближний каскад 12% дистанции даёт
		# честную тень у ног и у дома, средний/дальний — мягкую на долине.
		sun.directional_shadow_split_1 = float(preset.get("shadow_split_1", 0.12))
		sun.directional_shadow_split_2 = float(preset.get("shadow_split_2", 0.35))
		sun.directional_shadow_split_3 = float(preset.get("shadow_split_3", 0.62))
	elif splits >= 2:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		# Первый каскад — 35% дистанции: у ног честная тень, дальше мягкая.
		sun.directional_shadow_split_1 = float(preset.get("shadow_split_1", 0.35))
	else:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL

	sun.directional_shadow_blend_splits = bool(preset.get("shadow_blend", false))

	# Смещения теневой карты: без них на подразделённом рельефе и на
	# траве-плоскостях появляется рябь (shadow acne), а слишком большие
	# отрывают тень от объекта «парящей» подошвой.
	sun.shadow_bias = float(preset.get("shadow_bias", 0.04))
	sun.shadow_normal_bias = float(preset.get("shadow_normal_bias", 1.5))
	# Кромка теней гаснет до конца дистанции: каскад не обрывается жёсткой
	# линией поперёк двора.
	sun.directional_shadow_fade_start = 0.85
	# Угловой диаметр солнца задаёт ширину полутени: мягкая, «киношная» тень
	# вместо ножевой кромки. 0 — резкая тень (как на «Низких»).
	sun.light_angular_distance = float(preset.get("light_angular_distance", 0.0))


## Сглаживание, масштаб 3D и глобальные лимиты рендера (§3.6).
## Forward+-only возможностей здесь нет: FXAA, MSAA 3D и bilinear-масштаб
## работают и на GL Compatibility; FSR — только на Forward+, на GL он
## молча откатывается к bilinear, чтобы не получить пустой кадр.
func _apply_renderer_limits(preset: Dictionary, viewport: Viewport) -> void:
	var shadow_size := int(preset.get("shadow_size", 4096))
	var shadow_atlas := int(preset.get("shadow_atlas", shadow_size))
	var shadow_16_bits := bool(preset.get("shadow_16_bits", false))
	var soft_shadow := int(preset.get("soft_shadow_filter", RenderingServer.SHADOW_QUALITY_SOFT_LOW))
	var anisotropic := int(preset.get("anisotropic", ANISOTROPIC_LEVEL))

	if viewport != null:
		viewport.msaa_3d = int(preset.get("msaa_3d", Viewport.MSAA_DISABLED))
		viewport.msaa_2d = int(preset.get("msaa_2d", Viewport.MSAA_DISABLED))
		# FXAA поверх MSAA: геометрия уже сглажена, а прозрачные кромки травы,
		# листвы и дальних елей — нет. Стоит почти ничего и убирает «лесенки».
		viewport.screen_space_aa = int(
			preset.get("screen_space_aa", Viewport.SCREEN_SPACE_AA_FXAA))
		viewport.scaling_3d_scale = float(preset.get("scaling_3d", 1.0))
		var scaling_mode := int(
			preset.get("scaling_3d_mode", Viewport.SCALING_3D_MODE_BILINEAR))
		if scaling_mode != Viewport.SCALING_3D_MODE_BILINEAR and not is_forward_plus():
			scaling_mode = Viewport.SCALING_3D_MODE_BILINEAR
		viewport.scaling_3d_mode = scaling_mode
		# Forward+ high/ultra: дизеринг неба/тумана (нет ступенек градиента),
		# полная детализация LOD дольше и резче FSR на high (scaling 0.85).
		viewport.use_debanding = bool(preset.get("debanding", false))
		viewport.mesh_lod_threshold = float(preset.get("mesh_lod", 1.0))
		viewport.fsr_sharpness = float(preset.get("fsr_sharpness", 0.2))
		viewport.anisotropic_filtering_level = anisotropic

	# ProjectSettings — для следующего запуска (16-битная глубина и размер карты
	# каскада выделяются при инициализации рендера), RenderingServer — сразу,
	# чтобы смена пресета из меню паузы не ждала перезагрузки сцены.
	ProjectSettings.set_setting(SHADOW_SIZE_SETTING, shadow_size)
	ProjectSettings.set_setting(SHADOW_16_BITS_SETTING, shadow_16_bits)
	ProjectSettings.set_setting(SOFT_SHADOW_SETTING, soft_shadow)
	ProjectSettings.set_setting(ANISOTROPIC_SETTING, anisotropic)
	ProjectSettings.set_setting(TAA_SETTING, false)
	RenderingServer.directional_soft_shadow_filter_set_quality(soft_shadow)
	# Атлас направленных теней: 4096 на Low/Medium/High, 8192 на Ultra.
	RenderingServer.directional_shadow_atlas_set_size(shadow_atlas, shadow_16_bits)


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


## Множитель детализации процедурных моделей текущего пресета.
## shortcut: детализация применяется при сборке мира, upgrade: пересборка при смене пресета
static func mesh_detail() -> float:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return 1.0
	var node := tree.root.get_node_or_null("GraphicsSettings")
	if node == null:
		return 1.0
	var preset := String(node.get("current_preset"))
	return float((PRESETS.get(preset, PRESETS["low"]) as Dictionary).get("mesh_detail", 1.0))


## Число сегментов для билдеров моделей: базовое значение, умноженное на
## детализацию пресета, но не меньше 3 (замкнутая окружность).
static func seg(base: int) -> int:
	return maxi(3, int(round(float(base) * mesh_detail())))


## Путь до Environment пресета. Если файла ещё нет (env_ultra.tres появится в
## п. 1.8) или он не импортирован, откатываемся на env_high: сцена без неба
## хуже любого запасного варианта.
func _resolve_environment_path(cfg: Dictionary) -> String:
	var path := String(cfg.get("environment", ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		return path
	if ResourceLoader.exists(ENV_FALLBACK):
		return ENV_FALLBACK
	return ""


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


# ---------------------------------------------------------------------------
# Ограничитель FPS
# ---------------------------------------------------------------------------

func get_fps_limit() -> int:
	return fps_limit


## Ручной выбор игрока: только значения из FPS_LIMIT_OPTIONS, иначе без лимита.
## Сохраняется в settings.cfg и переживает смену пресета.
func set_fps_limit(limit: int) -> void:
	if not FPS_LIMIT_OPTIONS.has(limit):
		limit = 0
	fps_limit = limit
	_apply_fps_limit(limit)
	save_fps_limit(limit)


## Следующий вариант по кругу: Выкл -> 30 -> 60 -> ... -> 240 -> Выкл.
func cycle_fps_limit() -> int:
	var index := FPS_LIMIT_OPTIONS.find(fps_limit)
	set_fps_limit(FPS_LIMIT_OPTIONS[(index + 1) % FPS_LIMIT_OPTIONS.size()])
	return fps_limit


func save_fps_limit(limit: int) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value(SETTINGS_SECTION, FPS_LIMIT_KEY, limit)
	var err := cfg.save(SETTINGS_PATH)
	if err != OK:
		push_error("GraphicsSettings: не удалось сохранить лимит FPS в %s (ошибка %d)" % [SETTINGS_PATH, err])


func _apply_fps_limit(limit: int) -> void:
	# Engine.max_fps работает и в headless: окно для него не нужно.
	Engine.max_fps = maxi(0, limit)


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	var loaded := cfg.load(SETTINGS_PATH) == OK

	var stored := ""
	if loaded:
		stored = String(cfg.get_value(SETTINGS_SECTION, SETTINGS_KEY, ""))
	# Сохранённый High/Ultra на GL-сборке недоступен — тогда решает автоопределение,
	# иначе игрок после смены рендера застрял бы с неработающими эффектами.
	current_preset = stored if is_preset_available(stored) else detect_preset()

	if loaded and cfg.has_section_key(SETTINGS_SECTION, VSYNC_KEY):
		vsync_enabled = bool(cfg.get_value(SETTINGS_SECTION, VSYNC_KEY))
		_vsync_explicit = true
	else:
		vsync_enabled = _preset_default_vsync(current_preset)
		_vsync_explicit = false

	fps_limit = 0
	if loaded and cfg.has_section_key(SETTINGS_SECTION, FPS_LIMIT_KEY):
		var stored_limit := int(cfg.get_value(SETTINGS_SECTION, FPS_LIMIT_KEY, 0))
		if FPS_LIMIT_OPTIONS.has(stored_limit):
			fps_limit = stored_limit


func _preset_default_vsync(preset_name: String) -> bool:
	if not PRESETS.has(preset_name):
		return false
	return bool(PRESETS[preset_name].get("vsync", false))
