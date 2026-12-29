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

	_test_preset_table()
	_test_env_files()
	_test_preset_availability()
	_test_env_quality_flags()
	_test_apply_preset()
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

	var ultra := _load_env("ultra")
	_check(ultra != null, "env_ultra.tres загружен")
	if ultra != null:
		_check(bool(ultra.get("sdfgi_enabled")), "env_ultra.sdfgi_enabled == true")
		_check(bool(ultra.get("ssil_enabled")), "env_ultra.ssil_enabled == true")

	# Ultra — самый дорогой пресет: не дешевле High по SDFGI-каскадам.
	if high != null and ultra != null:
		_check(
			int(ultra.get("sdfgi_cascades")) >= int(high.get("sdfgi_cascades")),
			"env_ultra.sdfgi_cascades >= env_high.sdfgi_cascades"
		)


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
