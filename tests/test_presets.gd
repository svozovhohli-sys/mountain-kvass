extends SceneTree
## Headless-тесты пресетов графики: таблица PRESETS, файлы env_*.tres,
## доступность High/Ultra по рендер-методу, содержимое Environment,
## идемпотентность apply_preset и автоопределение по видеоадаптеру.
## Запуск:
##   godot --headless --path <project> --script res://tests/test_presets.gd
## Код выхода 0 — все проверки прошли, 1 — есть падения.
##
## user://settings.cfg не портится: в начале файл запоминается байт-в-байт,
## в конце возвращается (или удаляется, если его не было). apply_preset
## сам вызывает save_preset/save_vsync, поэтому без этого тест менял бы
## реальные настройки игрока.

const SETTINGS_PATH := "user://settings.cfg"
const ENV_DIR := "res://world/lighting"
const PRESET_NAMES: Array[String] = ["low", "medium", "high", "ultra"]
## Флаги дорогих эффектов, которых не должно быть на Low/Medium.
const QUALITY_FLAGS: Array[String] = [
	"sdfgi_enabled",
	"ssao_enabled",
	"ssil_enabled",
	"volumetric_fog_enabled",
]
## Ключи, на которые опирается apply_preset и этот тест. Остальные поля
## таблицы (каскады теней, масштаб, сглаживание) меняются чаще — их состав
## здесь не фиксируем, чтобы тест не ломался от правок в graphics_settings.gd.
const CORE_KEYS: Array[String] = [
	"renderer",
	"environment",
	"shadows",
	"scaling_3d",
	"draw_distance",
	"grass_density",
]

var _graphics: Node

var _failures: int = 0
var _checks: int = 0

var _settings_existed: bool = false
var _settings_bytes := PackedByteArray()
var _saved_preset: String = ""
var _saved_vsync_explicit: bool = false
var _saved_fps_limit: int = 0
var _saved_engine_max_fps: int = 0


func _init() -> void:
	# Ждём кадр, чтобы автолоады успели попасть в /root (как в остальных тестах).
	await process_frame

	print("=== Empire of Kvass :: graphics presets tests ===")
	_graphics = root.get_node_or_null("GraphicsSettings")
	if _graphics == null:
		printerr("RESULT: FAIL (автолоад GraphicsSettings не найден)")
		quit(1)
		return

	_backup_settings()
	_saved_preset = String(_graphics.get_preset())
	_saved_vsync_explicit = bool(_graphics._vsync_explicit)
	_saved_fps_limit = int(_graphics.get_fps_limit())
	_saved_engine_max_fps = int(Engine.max_fps)

	_test_preset_table()
	_test_env_files()
	_test_preset_availability()
	_test_env_quality_flags()
	_test_visual_core()
	_test_apply_preset()
	_test_fps_limit()
	_test_forward_plus_quality()
	_test_detect_preset()
	_test_mesh_detail()

	_restore_settings()

	print("\n--- итого: %d проверок, %d ошибок ---" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: PASS")
		quit(0)
	else:
		printerr("RESULT: FAIL")
		quit(1)


# ---------------------------------------------------------------------------
# user://settings.cfg — сохранить и вернуть
# ---------------------------------------------------------------------------

func _backup_settings() -> void:
	_settings_existed = FileAccess.file_exists(SETTINGS_PATH)
	if _settings_existed:
		_settings_bytes = FileAccess.get_file_as_bytes(SETTINGS_PATH)


func _restore_settings() -> void:
	# Возвращаем состояние автолоада в памяти: файл — ниже.
	_graphics.current_preset = _saved_preset
	_graphics._vsync_explicit = _saved_vsync_explicit
	_graphics.fps_limit = _saved_fps_limit
	Engine.max_fps = _saved_engine_max_fps

	if not _settings_existed:
		if FileAccess.file_exists(SETTINGS_PATH):
			var dir := DirAccess.open("user://")
			if dir != null:
				dir.remove("settings.cfg")
		return

	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		printerr("не удалось восстановить %s" % SETTINGS_PATH)
		return
	file.store_buffer(_settings_bytes)
	file.close()


# ---------------------------------------------------------------------------
# 1. Таблица PRESETS
# ---------------------------------------------------------------------------

func _test_preset_table() -> void:
	print("\n[PRESETS]")
	for preset_name in PRESET_NAMES:
		_check(bool(_graphics.has_preset(preset_name)), "PRESETS.has(\"%s\")" % preset_name)

	var order: Array = _graphics.PRESET_ORDER
	_check_eq(order.size(), PRESET_NAMES.size(), "PRESET_ORDER.size()")
	for i in PRESET_NAMES.size():
		var actual := String(order[i]) if i < order.size() else "<нет>"
		_check_eq(actual, PRESET_NAMES[i], "PRESET_ORDER[%d]" % i)

	var presets: Dictionary = _graphics.PRESETS
	var prev_distance := 0.0
	for preset_name in PRESET_NAMES:
		var cfg: Dictionary = presets[preset_name]

		var missing: Array[String] = []
		for key in CORE_KEYS:
			if not cfg.has(key):
				missing.append(key)
		_check(missing.is_empty(), "пресет %s содержит ключи %s (нет: %s)" % [preset_name, str(CORE_KEYS), str(missing)])

		var renderer := String(cfg.get("renderer", "<нет>"))
		var expected_renderer := "any" if preset_name in ["low", "medium"] else "forward_plus"
		_check_eq(renderer, expected_renderer, "PRESETS[%s].renderer" % preset_name)

		var scaling := float(cfg.get("scaling_3d", 0.0))
		_check(scaling > 0.0 and scaling <= 1.0, "PRESETS[%s].scaling_3d в (0..1]" % preset_name)

		# Дальность отсечения растёт от пресета к пресету: Low ближе всех.
		var distance := float(cfg.get("draw_distance", 0.0))
		_check(distance > prev_distance, "PRESETS[%s].draw_distance > предыдущего" % preset_name)
		prev_distance = distance


# ---------------------------------------------------------------------------
# 2. Файлы env_*.tres
# ---------------------------------------------------------------------------

func _test_env_files() -> void:
	print("\n[env_*.tres]")
	var presets: Dictionary = _graphics.PRESETS
	for preset_name in PRESET_NAMES:
		var path := "%s/env_%s.tres" % [ENV_DIR, preset_name]
		_check(ResourceLoader.exists(path), "ResourceLoader.exists(%s)" % path)
		var res: Resource = load(path) as Resource
		_check(res is Environment, "%s загружается как Environment" % path)
		var configured := String((presets[preset_name] as Dictionary).get("environment", ""))
		_check_eq(configured, path, "PRESETS[%s].environment указывает на %s" % [preset_name, path])


# ---------------------------------------------------------------------------
# 3. Доступность пресетов по рендер-методу
# ---------------------------------------------------------------------------

func _test_preset_availability() -> void:
	print("\n[Доступность по рендеру]")
	var forward_plus := bool(_graphics.is_forward_plus())
	var kind := String(_graphics.get_renderer_kind())
	print("  текущий рендер: %s" % kind)

	for preset_name in ["low", "medium"]:
		_check(
			bool(_graphics.is_preset_supported_by(preset_name, "gl_compatibility")),
			"%s доступен на gl_compatibility" % preset_name
		)
		_check(
			bool(_graphics.is_preset_supported_by(preset_name, "forward_plus")),
			"%s доступен на forward_plus" % preset_name
		)

	for preset_name in ["high", "ultra"]:
		_check(
			bool(_graphics.is_preset_supported_by(preset_name, "forward_plus")),
			"%s доступен на forward_plus" % preset_name
		)
		_check(
			not bool(_graphics.is_preset_supported_by(preset_name, "gl_compatibility")),
			"%s недоступен на gl_compatibility" % preset_name
		)

	_check(
		not bool(_graphics.is_preset_supported_by("cinematic", "forward_plus")),
		"неизвестный пресет не поддерживается"
	)

	var expected: Array[String] = ["low", "medium"]
	if forward_plus:
		expected.append("high")
		expected.append("ultra")
	var available: Array = _graphics.get_available_presets()
	_check_eq(str(available), str(expected), "get_available_presets() на %s" % kind)

	for preset_name in PRESET_NAMES:
		_check_eq(
			bool(_graphics.is_preset_available(preset_name)),
			expected.has(preset_name),
			"is_preset_available(%s) на %s" % [preset_name, kind]
		)


# ---------------------------------------------------------------------------
# 4-5. Содержимое Environment
# ---------------------------------------------------------------------------

func _load_env(preset_name: String) -> Environment:
	return load("%s/env_%s.tres" % [ENV_DIR, preset_name]) as Environment


func _test_env_quality_flags() -> void:
	print("\n[Содержимое Environment]")

	for preset_name in ["low", "medium"]:
		var env := _load_env(preset_name)
		_check(env != null, "env_%s.tres загружен" % preset_name)
		if env == null:
			continue
		for flag in QUALITY_FLAGS:
			_check(not bool(env.get(flag)), "env_%s.%s == false" % [preset_name, flag])

	var high := _load_env("high")
	_check(high != null, "env_high.tres загружен")
	if high != null:
		_check(bool(high.get("sdfgi_enabled")), "env_high.sdfgi_enabled == true")
		_check(not bool(high.get("ssil_enabled")), "env_high.ssil_enabled == false")
		_check(not bool(high.get("ssr_enabled")), "env_high.ssr_enabled == false (SSR — только Ultra)")
		_check(bool(high.get("volumetric_fog_enabled")), "env_high.volumetric_fog_enabled == true")
		_check(float(high.get("volumetric_fog_gi_inject")) > 0.0, "env_high: объёмный туман подсвечен GI")
		_check(float(high.get("volumetric_fog_length")) >= 64.0, "env_high: длина объёмного тумана >= 64 м")
		_check(float(high.get("sdfgi_min_cell_size")) <= 0.81, "env_high: ячейка SDFGI <= 0.8 м")

	var ultra := _load_env("ultra")
	_check(ultra != null, "env_ultra.tres загружен")
	if ultra != null:
		_check(bool(ultra.get("sdfgi_enabled")), "env_ultra.sdfgi_enabled == true")
		_check(bool(ultra.get("ssil_enabled")), "env_ultra.ssil_enabled == true")
		_check(bool(ultra.get("ssr_enabled")), "env_ultra.ssr_enabled == true (отражения Forward+)")
		_check(int(ultra.get("ssr_max_steps")) >= 64, "env_ultra.ssr_max_steps >= 64")
		_check(bool(ultra.get("volumetric_fog_enabled")), "env_ultra.volumetric_fog_enabled == true")
		_check(float(ultra.get("volumetric_fog_gi_inject")) > 0.0, "env_ultra: объёмный туман подсвечен GI")
		_check(float(ultra.get("volumetric_fog_length")) >= 96.0, "env_ultra: длина объёмного тумана >= 96 м")
		_check(float(ultra.get("sdfgi_max_distance")) >= 250.0, "env_ultra: дальность SDFGI >= 250 м")

	# Ultra — самый дорогой пресет: не дешевле High по SDFGI-каскадам и детальнее по ячейке.
	if high != null and ultra != null:
		_check(
			int(ultra.get("sdfgi_cascades")) >= int(high.get("sdfgi_cascades")),
			"env_ultra.sdfgi_cascades >= env_high.sdfgi_cascades"
		)
		_check(int(ultra.get("sdfgi_cascades")) >= 6, "env_ultra: SDFGI-каскадов >= 6")
		_check(
			float(ultra.get("sdfgi_min_cell_size")) < float(high.get("sdfgi_min_cell_size")),
			"env_ultra: ячейка SDFGI мельче, чем на High"
		)


## Visual core: low — производительный (тени/glow выкл, 0.75 масштаб, трава 0.5:
## объём в городе дают blob-тени и AO), пост-обработка и туман согласованы во
## всех env (без пересвета на high/ultra).
func _test_visual_core() -> void:
	print("\n[visual core: low и пост-обработка]")
	var presets: Dictionary = _graphics.PRESETS
	var low_cfg: Dictionary = presets["low"]
	_check(not bool(low_cfg.get("shadows", true)), "low: тени солнца выключены (слабый GPU)")
	_check_eq(int(low_cfg.get("shadow_mode", 0)), 1, "low: один каскад теней")
	_check_eq(int(low_cfg.get("shadow_splits", 0)), 1, "low: shadow_splits == shadow_mode")
	var low_shadow_dist := float(low_cfg.get("shadow_max_distance", 0.0))
	_check(
		low_shadow_dist >= 28.0 and low_shadow_dist <= 40.0,
		"low: дистанция теней 28–40 м (получено %.1f)" % low_shadow_dist
	)
	var low_shadow_size := int(low_cfg.get("shadow_size", 0))
	_check(
		low_shadow_size >= 512 and low_shadow_size <= 1024,
		"low: размер карты теней 512–1024 (получено %d)" % low_shadow_size
	)
	_check(not bool(low_cfg.get("glow", true)), "low: glow выключен")
	_check_eq(float(low_cfg.get("scaling_3d", 0.0)), 0.75, "low: scaling_3d == 0.75")
	_check(
		absf(float(low_cfg.get("grass_density", 0.0)) - 0.35) < 0.001,
		"low: grass_density == 0.35 (получено %.2f)" % float(low_cfg.get("grass_density", 0.0))
	)
	_check_eq(float(low_cfg.get("draw_distance", 0.0)), 55.0, "low: draw_distance == 55")

	var expected_ambient := {"low": 0.62, "medium": 0.72, "high": 0.78, "ultra": 0.82}
	var expected_fog_begin := {"low": 45.0, "medium": 50.0, "high": 50.0, "ultra": 55.0}
	var expected_fog_end := {"low": 240.0, "medium": 280.0, "high": 320.0, "ultra": 340.0}
	for preset_name in PRESET_NAMES:
		var env := _load_env(preset_name)
		_check(env != null, "env_%s.tres загружен (visual core)" % preset_name)
		if env == null:
			continue
		var want_ambient := float(expected_ambient[preset_name])
		_check(
			absf(env.ambient_light_energy - want_ambient) < 0.005,
			"env_%s: ambient_light_energy == %.2f (получено %.2f)" % [
				preset_name, want_ambient, env.ambient_light_energy]
		)
		_check(
			env.ambient_light_sky_contribution <= 0.65,
			"env_%s: вклад неба в ambient <= 0.65 (получено %.2f)" % [
				preset_name, env.ambient_light_sky_contribution]
		)
		_check(env.adjustment_enabled, "env_%s: adjustment включён" % preset_name)
		_check(
			env.adjustment_contrast >= 1.08 and env.adjustment_contrast <= 1.10,
			"env_%s: contrast 1.08–1.10 (получено %.3f)" % [preset_name, env.adjustment_contrast]
		)
		_check(
			env.adjustment_saturation >= 0.92 and env.adjustment_saturation <= 0.94,
			"env_%s: saturation 0.92–0.94 (получено %.3f)" % [preset_name, env.adjustment_saturation]
		)
		_check(
			absf(env.tonemap_exposure - 1.05) < 0.001,
			"env_%s: tonemap_exposure == 1.05 (получено %.3f)" % [preset_name, env.tonemap_exposure]
		)
		_check(
			absf(env.tonemap_white - 8.0) < 0.01,
			"env_%s: tonemap_white == 8.0 (получено %.2f)" % [preset_name, env.tonemap_white]
		)
		_check(env.glow_enabled, "env_%s: glow включён" % preset_name)
		_check(
			absf(env.glow_intensity - 0.3) <= 0.02,
			"env_%s: glow_intensity ~0.3 (получено %.2f)" % [preset_name, env.glow_intensity]
		)
		_check(
			absf(env.glow_bloom - 0.05) <= 0.005,
			"env_%s: glow_bloom ~0.05 (получено %.3f)" % [preset_name, env.glow_bloom]
		)
		_check(
			env.glow_hdr_threshold >= 1.15 and env.glow_hdr_threshold <= 1.65,
			"env_%s: glow_hdr_threshold 1.15–1.65 (получено %.2f)" % [
				preset_name, env.glow_hdr_threshold]
		)
		var want_begin := float(expected_fog_begin[preset_name])
		var want_end := float(expected_fog_end[preset_name])
		_check(
			absf(env.fog_depth_begin - want_begin) < 0.01,
			"env_%s: fog_depth_begin == %.0f (получено %.1f)" % [preset_name, want_begin, env.fog_depth_begin]
		)
		_check(
			absf(env.fog_depth_end - want_end) < 0.01,
			"env_%s: fog_depth_end == %.0f (получено %.1f)" % [preset_name, want_end, env.fog_depth_end]
		)
		_check(
			env.fog_aerial_perspective >= 0.45 and env.fog_aerial_perspective <= 0.65,
			"env_%s: fog_aerial_perspective 0.45–0.65 (получено %.2f)" % [
				preset_name, env.fog_aerial_perspective]
		)
		_check(
			absf(env.fog_sun_scatter - 0.35) < 0.01,
			"env_%s: fog_sun_scatter == 0.35 (получено %.2f)" % [preset_name, env.fog_sun_scatter]
		)
		_check(
			env.fog_sky_affect >= 0.15 and env.fog_sky_affect <= 0.25,
			"env_%s: fog_sky_affect 0.15–0.25 (получено %.2f)" % [preset_name, env.fog_sky_affect]
		)

	# Ambient растёт от пресета к пресету: low темнее medium, high/ultra не ниже medium.
	var low_env := _load_env("low")
	var medium_env := _load_env("medium")
	var high_env := _load_env("high")
	if low_env != null and medium_env != null and high_env != null:
		_check(
			low_env.ambient_light_energy < medium_env.ambient_light_energy
			and medium_env.ambient_light_energy <= high_env.ambient_light_energy,
			"ambient: low < medium <= high"
		)


## Качество Forward+ на уровне Viewport и таблицы: дизеринг, анизотропия, LOD,
## резкость FSR. Проверяем через SubViewport и _apply_renderer_limits напрямую
## (на GL-машине ultra в apply_preset понизился бы до low).
func _test_forward_plus_quality() -> void:
	print("\n[Forward+ high/ultra: Viewport и таблица]")
	var presets: Dictionary = _graphics.PRESETS
	var low_cfg: Dictionary = presets["low"]
	var high_cfg: Dictionary = presets["high"]
	var ultra_cfg: Dictionary = presets["ultra"]

	_check(not bool(low_cfg.get("debanding", true)), "low: debanding выключен")
	_check(bool(high_cfg.get("debanding", false)), "high: debanding включён")
	_check(bool(ultra_cfg.get("debanding", false)), "ultra: debanding включён")
	_check(int(high_cfg.get("anisotropic", 0)) >= 3, "high: анизотропия >= 8x")
	_check(int(ultra_cfg.get("anisotropic", 0)) >= 4, "ultra: анизотропия 16x")
	_check(float(high_cfg.get("mesh_lod", 9.0)) <= 0.5, "high: порог LOD <= 0.5")
	_check(float(ultra_cfg.get("mesh_lod", 9.0)) <= 0.25, "ultra: порог LOD <= 0.25")
	_check(float(high_cfg.get("fsr_sharpness", 0.0)) >= 0.3, "high: резкость FSR >= 0.3")

	var vp := SubViewport.new()
	_graphics.call("_apply_renderer_limits", low_cfg, vp)
	_check(not vp.use_debanding, "low: Viewport.use_debanding == false")
	_check_eq(vp.anisotropic_filtering_level, 2, "low: анизотропия 4x")
	_check_eq(vp.mesh_lod_threshold, 1.0, "low: порог LOD 1.0")

	_graphics.call("_apply_renderer_limits", high_cfg, vp)
	_check(vp.use_debanding, "high: Viewport.use_debanding == true")
	_check_eq(vp.anisotropic_filtering_level, 3, "high: анизотропия 8x")
	_check_eq(vp.mesh_lod_threshold, 0.5, "high: порог LOD 0.5")
	_check(absf(vp.fsr_sharpness - 0.35) < 0.005, "high: FSR sharpness 0.35 (получено %.3f)" % vp.fsr_sharpness)
	_check_eq(vp.msaa_3d, Viewport.MSAA_2X, "high: MSAA 3D 2x")

	_graphics.call("_apply_renderer_limits", ultra_cfg, vp)
	_check(vp.use_debanding, "ultra: Viewport.use_debanding == true")
	_check_eq(vp.anisotropic_filtering_level, 4, "ultra: анизотропия 16x")
	_check_eq(vp.mesh_lod_threshold, 0.25, "ultra: порог LOD 0.25")
	_check_eq(vp.msaa_3d, Viewport.MSAA_4X, "ultra: MSAA 3D 4x")
	_check_eq(vp.msaa_2d, Viewport.MSAA_2X, "ultra: MSAA 2D 2x")

	# Возвращаем глобальные настройки рендера к low (значения по умолчанию).
	_graphics.call("_apply_renderer_limits", low_cfg, vp)
	vp.free()


# ---------------------------------------------------------------------------
# 6. apply_preset без сцены
# ---------------------------------------------------------------------------

func _test_apply_preset() -> void:
	print("\n[apply_preset без сцены]")
	var baseline := String(_graphics.get_preset())

	_graphics.apply_preset("low", null, null)
	_check_eq(String(_graphics.get_preset()), "low", "apply_preset(low) -> current_preset")
	_check_eq(
		String((_graphics.get_preset_config() as Dictionary).get("environment", "")),
		"%s/env_low.tres" % ENV_DIR,
		"get_preset_config() после low"
	)

	_graphics.apply_preset("medium", null, null)
	_check_eq(String(_graphics.get_preset()), "medium", "apply_preset(medium) -> current_preset")

	_graphics.apply_preset("low", null, null)
	_check_eq(String(_graphics.get_preset()), "low", "low -> medium -> low возвращается к low")

	# Идемпотентность: повторный вызов не меняет ни пресет, ни его таблицу.
	var config_before := str(_graphics.get_preset_config())
	_graphics.apply_preset("low", null, null)
	_check_eq(String(_graphics.get_preset()), "low", "повторный apply_preset(low) не меняет пресет")
	_check_eq(str(_graphics.get_preset_config()), config_before, "повторный apply_preset(low) не меняет конфиг")

	# Пресет, недоступный на текущем рендере, молча понижается до low.
	if bool(_graphics.is_forward_plus()):
		_graphics.apply_preset("ultra", null, null)
		_check_eq(String(_graphics.get_preset()), "ultra", "apply_preset(ultra) на Forward+ применяется")
	else:
		_graphics.apply_preset("ultra", null, null)
		_check_eq(String(_graphics.get_preset()), "low", "apply_preset(ultra) на GL понижается до low")

	_graphics.apply_preset("no_such_preset", null, null)
	_check_eq(String(_graphics.get_preset()), "low", "неизвестный пресет понижается до low")

	# Возвращаем пресет игрока в памяти (файл восстановит _restore_settings).
	_graphics.current_preset = baseline


# ---------------------------------------------------------------------------
# 6b. Ограничитель FPS
# ---------------------------------------------------------------------------

func _test_fps_limit() -> void:
	print("\n[ограничитель FPS]")
	var options: Array = _graphics.FPS_LIMIT_OPTIONS
	_check(
		options.has(0) and options.has(30) and options.has(60) and options.has(120) and options.has(240),
		"варианты лимита: выкл, 30, 60, 120, 240"
	)

	_graphics.set_fps_limit(60)
	_check_eq(int(_graphics.get_fps_limit()), 60, "set_fps_limit(60) -> fps_limit")
	_check_eq(int(Engine.max_fps), 60, "set_fps_limit(60) -> Engine.max_fps == 60")
	var cfg := ConfigFile.new()
	_check_eq(cfg.load(SETTINGS_PATH), OK, "settings.cfg читается после сохранения лимита")
	_check_eq(int(cfg.get_value("graphics", "fps_limit", -1)), 60, "лимит сохранён в [graphics] fps_limit")
	_check(cfg.has_section_key("graphics", "preset"), "сохранение лимита не теряет preset")
	_check(cfg.has_section_key("graphics", "vsync"), "сохранение лимита не теряет vsync")

	_check_eq(int(_graphics.cycle_fps_limit()), 90, "cycle_fps_limit: 60 -> 90")
	_check_eq(int(Engine.max_fps), 90, "cycle_fps_limit применил 90 к движку")
	_graphics.set_fps_limit(240)
	_check_eq(int(_graphics.cycle_fps_limit()), 0, "cycle_fps_limit: 240 -> Выкл (0)")
	_check_eq(int(Engine.max_fps), 0, "Выкл снимает лимит (Engine.max_fps == 0)")

	_graphics.set_fps_limit(77)
	_check_eq(int(_graphics.get_fps_limit()), 0, "недопустимый лимит 77 сбрасывается в 0")
	_check_eq(int(Engine.max_fps), 0, "недопустимый лимит не включает ограничение")


# ---------------------------------------------------------------------------
# 7. Автоопределение по видеоадаптеру
# ---------------------------------------------------------------------------

func _test_detect_preset() -> void:
	print("\n[detect_preset_for_adapter]")
	var forward_plus := bool(_graphics.is_forward_plus())

	_check_eq(
		String(_graphics.detect_preset_for_adapter("AMD Radeon(TM) HD 8670M")), "low",
		"HD 8670M -> low"
	)
	_check_eq(
		String(_graphics.detect_preset_for_adapter("Intel(R) HD Graphics 4000")), "low",
		"Intel HD 4000 -> low"
	)
	_check_eq(
		String(_graphics.detect_preset_for_adapter("Intel(R) UHD Graphics 630")), "low",
		"Intel UHD 630 -> low"
	)

	# Средний класс не ломаем: GTX 1650 остаётся на Medium (фиксирует test_core.gd).
	_check_eq(
		String(_graphics.detect_preset_for_adapter("NVIDIA GeForce GTX 1650")), "medium",
		"GTX 1650 -> medium"
	)

	# RTX 3080 — топовый: Ultra только на Forward+, на GL Compatibility — Medium.
	_check(bool(_graphics.is_ultra_adapter("NVIDIA GeForce RTX 3080")), "RTX 3080 -> ultra-класс")
	_check(not bool(_graphics.is_ultra_adapter("NVIDIA GeForce GTX 1650")), "GTX 1650 не ultra-класс")
	var expected_3080 := "ultra" if forward_plus else "medium"
	_check_eq(
		String(_graphics.detect_preset_for_adapter("NVIDIA GeForce RTX 3080")), expected_3080,
		"RTX 3080 -> %s (текущий рендер %s)" % [expected_3080, String(_graphics.get_renderer_kind())]
	)

	# Ultra предлагается ровно там, где он работает, и запасной вариант — Medium.
	_check(bool(_graphics.is_preset_supported_by("ultra", "forward_plus")), "ultra поддержан forward_plus")
	_check(
		not bool(_graphics.is_preset_supported_by("ultra", "gl_compatibility")),
		"ultra не поддержан gl_compatibility"
	)
	_check(bool(_graphics.is_preset_supported_by("medium", "gl_compatibility")), "medium поддержан gl_compatibility")
	_check_eq(String(_graphics.DEFAULT_PRESET), "medium", "DEFAULT_PRESET == medium (запасной после ultra)")


# ---------------------------------------------------------------------------
# 8. Детализация моделей по пресету
# ---------------------------------------------------------------------------

func _test_mesh_detail() -> void:
	print("\n[детализация]")
	var expected := {"low": 1.0, "medium": 1.0, "high": 2.0, "ultra": 2.0}
	for preset_name in PRESET_NAMES:
		_graphics.current_preset = preset_name
		_check_eq(
			float(_graphics.mesh_detail()), float(expected[preset_name]),
			"mesh_detail() для %s" % preset_name
		)

	_graphics.current_preset = "high"
	_check_eq(int(_graphics.seg(8)), 16, "seg(8) при high == 16")
	_graphics.current_preset = "low"
	_check_eq(int(_graphics.seg(8)), 8, "seg(8) при low == 8")
	_graphics.current_preset = "ultra"
	_check(int(_graphics.seg(2)) >= 3, "seg(2) не меньше 3")
	_graphics.current_preset = _saved_preset


# ---------------------------------------------------------------------------
# Утилиты
# ---------------------------------------------------------------------------

func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  [PASS] %s" % message)
	else:
		_failures += 1
		printerr("  [FAIL] %s" % message)


func _check_eq(actual: Variant, expected: Variant, message: String) -> void:
	_check(actual == expected, "%s (ожидалось: %s, получено: %s)" % [message, str(expected), str(actual)])
