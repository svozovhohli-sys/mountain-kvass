extends SceneTree
## Headless-тесты ядра: Registry, WorldState, LabelStore, SaveManager.
## Запуск:
##   godot --headless --path <project> --script res://tests/test_core.gd
## Код возврата 0 — все проверки прошли, 1 — есть падения.
##
## Автолоады в режиме `--script` компилируются позже этого файла, поэтому
## глобальные имена (WorldState, Registry, ...) здесь не используются — только
## поиск узлов по /root через get_node_or_null().

const EXPECTED_COUNTS := {
	# +2 предмета (bottle_kvass_berry/herbal) и +2 рецепта настоев (Фаза 2.3).
	# +1 предмет fertilizer (стартовый запас удобрения, Снимок 27).
	# −1 предмет kvass_crate (переносной ящик вырезан из игры).
	# +2 предмета boards/fine_boards (лесопилка, волна 3), +1 engine (фургон)
	# и +1 sawmill_log (длинные брёвна завала).
	# +1 предмет bottle_kvass_legend («Легенда долины», Акт IV).
	# Хутор (Акт III): +3 бутылки (smoked/honey/ginger), +10 ингредиентов
	# (milk, cheese, honey, ginger, dried_malt, smoked_malt, berry_juice,
	# herb_juice, crushed_grain, empty_keg), +notebook_page_3, +16 упаковок
	# (crate_*/keg_* для 8 сортов), +3 рецепта розлива, +10 станков и чертежей,
	# +3 новых сорта (smoked, honey, ginger).
	"items": 61,
	"recipes": 10,
	"blueprints": 16,
	"machines": 16,
	"flavors": 5,
}
const TEST_SLOT := 99
const TEST_LABEL_ID := "test_lbl"

var _ids: Node
var _bus: Node
var _registry: Node
var _labels: Node
var _world: Node
var _saves: Node
var _graphics: Node

var _failures: int = 0
var _checks: int = 0


func _init() -> void:
	# Даём дереву инициализироваться: автолоады добавляются после инстанцирования main loop.
	await process_frame

	print("=== Empire of Kvass :: core tests ===")
	if not _resolve_services():
		printerr("RESULT: FAIL (autoloads не найдены)")
		quit(1)
		return

	_test_registry()
	_test_input_map()
	_test_graphics_settings()
	_test_world_state()
	_test_label_store()
	_test_save_manager()

	print("\n--- итог: %d проверок, %d падений ---" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: PASS")
		quit(0)
	else:
		printerr("RESULT: FAIL")
		quit(1)


func _resolve_services() -> bool:
	_ids = root.get_node_or_null("Ids")
	_bus = root.get_node_or_null("EventBus")
	_registry = root.get_node_or_null("Registry")
	_labels = root.get_node_or_null("LabelStore")
	_world = root.get_node_or_null("WorldState")
	_saves = root.get_node_or_null("SaveManager")
	_graphics = root.get_node_or_null("GraphicsSettings")

	var missing: Array[String] = []
	for entry in [
		["Ids", _ids], ["EventBus", _bus], ["Registry", _registry],
		["LabelStore", _labels], ["WorldState", _world], ["SaveManager", _saves],
		["GraphicsSettings", _graphics],
	]:
		if entry[1] == null:
			missing.append(String(entry[0]))
	if not missing.is_empty():
		printerr("Не найдены автолоады: %s" % str(missing))
		return false
	return true


# ---------------------------------------------------------------------------
# Registry
# ---------------------------------------------------------------------------

func _test_registry() -> void:
	print("\n[Registry]")
	var counts: Dictionary = _registry.counts()
	for key in EXPECTED_COUNTS:
		_check_eq(int(counts.get(key, -1)), int(EXPECTED_COUNTS[key]), "Registry.%s" % key)

	for item_id in [
		"rye_seeds", "rye_grain", "rye_flour", "rye_rusks", "water_bucket",
		"wort_bucket", "fermented_kvass", "vinegar_kvass", "empty_bottle",
		"bottle_kvass_classic", "firewood", "birch_wood",
		"pine_wood", "scrap_metal", "cloth", "rope", "yeast",
		"fermented_kvass_okroshka", "bottle_kvass_okroshka",
		"boards", "fine_boards", "engine", "sawmill_log", "bottle_kvass_legend",
	]:
		_check(_registry.get_item(item_id) != null, "get_item(%s)" % item_id)

	var water: Variant = _registry.get_item("water_bucket")
	_check(water != null and water.tags.has("heavy"), "water_bucket имеет tag heavy")
	var wort: Variant = _registry.get_item("wort_bucket")
	_check(wort != null and wort.tags.has("heavy"), "wort_bucket имеет tag heavy")
	_check(_registry.get_item("kvass_crate") == null,
		"kvass_crate больше нет (переносной ящик вырезан)")
	var bottle: Variant = _registry.get_item("bottle_kvass_classic")
	_check(bottle != null and bool(bottle.label_slot), "bottle_kvass_classic.label_slot == true")

	var stamp_bp: Variant = _registry.get_blueprint("bp_label_stamp")
	_check(stamp_bp != null and String(stamp_bp.machine_id) == "label_stamp", "bp_label_stamp.machine_id")
	_check(
		stamp_bp != null and String(stamp_bp.source_landmark) == "stepan_or_barn",
		"bp_label_stamp.source_landmark == stepan_or_barn"
	)
	_check(
		stamp_bp != null
		and int(stamp_bp.required_resources.get("birch_wood", 0)) == 2
		and int(stamp_bp.required_resources.get("scrap_metal", 0)) == 2
		and int(stamp_bp.required_resources.get("cloth", 0)) == 1,
		"bp_label_stamp.required_resources"
	)

	var cart_bp: Variant = _registry.get_blueprint_by_machine("handcart")
	_check(cart_bp != null and String(cart_bp.id) == "bp_handcart", "get_blueprint_by_machine(handcart)")
	_check(cart_bp != null and String(cart_bp.source_landmark) == "barn", "bp_handcart.source_landmark == barn")
	_check(
		cart_bp != null and int(cart_bp.required_resources.get("pine_wood", 0)) == 3,
		"bp_handcart.required_resources.pine_wood == 3"
	)

	var stamp_machine: Variant = _registry.get_machine("label_stamp")
	_check(stamp_machine != null and String(stamp_machine.branch) == "labels", "machine label_stamp.branch == labels")
	_check(stamp_machine != null and int(stamp_machine.tier) == 1, "machine label_stamp.tier == 1")
	var cart_machine: Variant = _registry.get_machine("handcart")
	_check(cart_machine != null and String(cart_machine.branch) == "logistics", "machine handcart.branch == logistics")

	# Фаза 2.2: три станка автоматизации. Формат тот же: bp_<machine> + <machine>.tres.
	for entry in [
		["bp_auto_stirrer", "auto_stirrer", "master_ignat", "brewing"],
		["bp_bread_cutter", "bread_cutter", "barn", "bakery"],
		["bp_auto_bottler", "auto_bottler", "barn", "bottling"],
	]:
		var bp_id := String(entry[0])
		var machine_id := String(entry[1])
		var bp: Variant = _registry.get_blueprint(bp_id)
		_check(bp != null and String(bp.machine_id) == machine_id,
			"%s.machine_id == %s" % [bp_id, machine_id])
		_check(bp != null and String(bp.source_landmark) == String(entry[2]),
			"%s.source_landmark == %s" % [bp_id, String(entry[2])])
		_check(bp != null and not (bp.required_resources as Dictionary).is_empty(),
			"%s требует ресурсы для крафта" % bp_id)
		_check(_registry.get_blueprint_by_machine(machine_id) == bp,
			"get_blueprint_by_machine(%s) находит %s" % [machine_id, bp_id])
		var machine: Variant = _registry.get_machine(machine_id)
		_check(machine != null and int(machine.tier) == 1, "machine %s.tier == 1" % machine_id)
		_check(machine != null and String(machine.branch) == String(entry[3]),
			"machine %s.branch == %s" % [machine_id, String(entry[3])])

	# Парник (лесопилка, волна 3): чертёж открывает расчистка, growth ×2.
	var greenhouse_bp: Variant = _registry.get_blueprint_by_machine("greenhouse")
	_check(greenhouse_bp != null and String(greenhouse_bp.id) == "bp_greenhouse",
		"get_blueprint_by_machine(greenhouse) находит bp_greenhouse")
	_check(greenhouse_bp != null
		and int((greenhouse_bp.required_resources as Dictionary).get("fine_boards", 0)) == 4,
		"bp_greenhouse требует 4 улучшенные доски")
	var greenhouse_machine: Variant = _registry.get_machine("greenhouse")
	_check(greenhouse_machine != null and is_equal_approx(float(greenhouse_machine.throughput), 2.0),
		"machine greenhouse.throughput == 2.0 (рост ржи ×2)")

	# Мешалка заявлена как ускорение охлаждения ×3 — id и throughput на месте.
	_check(_registry.get_machine(String(_ids.MACHINE_AUTO_STIRRER)) != null,
		"Ids.MACHINE_AUTO_STIRRER совпадает с data/machines/auto_stirrer.tres")
	_check(_registry.get_machine(String(_ids.MACHINE_BREAD_CUTTER)) != null,
		"Ids.MACHINE_BREAD_CUTTER совпадает с data/machines/bread_cutter.tres")
	_check(_registry.get_machine(String(_ids.MACHINE_AUTO_BOTTLER)) != null,
		"Ids.MACHINE_AUTO_BOTTLER совпадает с data/machines/auto_bottler.tres")
	var stirrer_machine: Variant = _registry.get_machine("auto_stirrer")
	_check(stirrer_machine != null and is_equal_approx(float(stirrer_machine.throughput), 3.0),
		"auto_stirrer.throughput == 3.0 (охлаждение ×3)")

	var classic: Variant = _registry.get_flavor("classic_rye")
	_check(classic != null, "get_flavor(classic_rye)")
	_check(
		classic != null and int(classic.base_price_min) == 100 and int(classic.base_price_max) == 140,
		"classic_rye цена 100–140 ₽"
	)

	# Второй сорт: окрошечный. Данные целиком из .tres, код знает только id.
	_check(_ids.is_valid_id(String(_ids.FLAVOR_CLASSIC_RYE)), "Ids.FLAVOR_CLASSIC_RYE — валидный id")
	_check(_ids.is_valid_id(String(_ids.FLAVOR_OKROSHKA)), "Ids.FLAVOR_OKROSHKA — валидный id")
	_check(
		_registry.get_flavor(String(_ids.FLAVOR_OKROSHKA)) != null,
		"Ids.FLAVOR_OKROSHKA совпадает с data/flavors/okroshka.tres"
	)
	var okroshka: Variant = _registry.get_flavor("okroshka")
	_check(okroshka != null, "get_flavor(okroshka)")
	_check(
		okroshka != null and int(okroshka.base_price_min) == 150 and int(okroshka.base_price_max) == 200,
		"okroshka цена 150–200 ₽ (дороже базового)"
	)
	_check(
		okroshka != null and String(okroshka.recipe_ref) == "recipe_bottle_okroshka",
		"okroshka.recipe_ref == recipe_bottle_okroshka"
	)
	var okroshka_bottle: Variant = _registry.get_item("bottle_kvass_okroshka")
	_check(
		okroshka_bottle != null and bool(okroshka_bottle.label_slot),
		"bottle_kvass_okroshka.label_slot == true"
	)
	var brew: Variant = _registry.get_recipe("brew_okroshka")
	_check(
		brew != null
		and int(brew.inputs.get("wort_bucket", 0)) == 1
		and int(brew.inputs.get("yeast", 0)) == 1
		and String(brew.output_id) == "fermented_kvass_okroshka"
		and String(brew.station_type) == "barrel",
		"brew_okroshka: сусло + дрожжи -> окрошечный квас (бочка)"
	)
	# 45 реальных секунд = игровой час (valley.DAY_LENGTH_SECONDS / 24).
	_check(
		brew != null and float(brew.craft_time) >= 18.0 * 45.0,
		"brew_okroshka: брожение 18+ игровых часов"
	)
	var okroshka_recipe: Variant = _registry.get_recipe("recipe_bottle_okroshka")
	_check(
		okroshka_recipe != null
		and int(okroshka_recipe.inputs.get("fermented_kvass_okroshka", 0)) == 1
		and int(okroshka_recipe.inputs.get("empty_bottle", 0)) == 1
		and String(okroshka_recipe.output_id) == "bottle_kvass_okroshka",
		"recipe_bottle_okroshka: окрошечный квас + бутылка -> бутылка окрошечного"
	)
	_check(_registry.get_all_items().size() == EXPECTED_COUNTS["items"], "get_all_items().size()")
	_check(_registry.get_all_blueprints().size() == EXPECTED_COUNTS["blueprints"], "get_all_blueprints().size()")


# ---------------------------------------------------------------------------
# InputMap
# ---------------------------------------------------------------------------

func _test_input_map() -> void:
	print("\n[InputMap]")
	var expected := {
		"move_forward": [KEY_W],
		"move_back": [KEY_S],
		"move_left": [KEY_A],
		"move_right": [KEY_D],
		"sprint": [KEY_SHIFT],
		"jump": [KEY_SPACE],
		"interact": [KEY_E],
		"alt_interact": [KEY_R],
		"drop_carry": [KEY_F],
		"pause_menu": [KEY_ESCAPE],
		"toggle_perf_hud": [KEY_F3],
		"quick_save": [KEY_F5],
		"quick_load": [KEY_F9],
		"journal": [KEY_ENTER],
	}
	for action in expected:
		_check(InputMap.has_action(action), "InputMap.has_action(%s)" % action)
		var bound := _physical_keycodes(action)
		for keycode in expected[action]:
			_check(
				bound.has(int(keycode)),
				"%s привязан к физической клавише %s" % [action, OS.get_keycode_string(int(keycode))]
			)
	# Бросок предмета — правая кнопка мыши, а не клавиша.
	_check(InputMap.has_action("throw_item"), "InputMap.has_action(throw_item)")
	_check(
		_mouse_buttons("throw_item").has(MOUSE_BUTTON_RIGHT),
		"throw_item привязан к правой кнопке мыши"
	)


func _mouse_buttons(action: String) -> Array:
	var out: Array = []
	for event in InputMap.action_get_events(action):
		if event is InputEventMouseButton:
			out.append(int((event as InputEventMouseButton).button_index))
	return out


func _physical_keycodes(action: String) -> Array:
	var out: Array = []
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			out.append(int((event as InputEventKey).physical_keycode))
	return out


# ---------------------------------------------------------------------------
# GraphicsSettings (автоопределение пресета)
# ---------------------------------------------------------------------------

func _test_graphics_settings() -> void:
	print("\n[GraphicsSettings]")
	_check(bool(_graphics.is_low_end_adapter("AMD Radeon(TM) HD 8670M")), "HD 8670M -> low-end")
	_check(bool(_graphics.is_low_end_adapter("Intel(R) HD Graphics 4000")), "Intel HD -> low-end")
	_check(bool(_graphics.is_low_end_adapter("Intel(R) UHD Graphics 630")), "Intel UHD -> low-end")
	_check(not bool(_graphics.is_low_end_adapter("NVIDIA GeForce RTX 4090")), "RTX 4090 не low-end")
	_check_eq(
		String(_graphics.detect_preset_for_adapter("AMD Radeon HD 8670M")), "low",
		"detect_preset_for_adapter(HD 8670M)"
	)
	_check_eq(
		String(_graphics.detect_preset_for_adapter("NVIDIA GeForce GTX 1650")), "medium",
		"detect_preset_for_adapter(GTX 1650)"
	)
	_check(bool(_graphics.has_preset("low")) and bool(_graphics.has_preset("high")), "пресеты low/high есть")


# ---------------------------------------------------------------------------
# WorldState
# ---------------------------------------------------------------------------

func _test_world_state() -> void:
	print("\n[WorldState]")
	_world.reset_new_game()
	_check_eq(int(_world.money), 0, "new game money == 0")
	_check_eq(int(_world.debt), 1_000_000, "new game debt == 1000000")
	_check_eq(int(_world.day), 1, "new game day == 1")
	_check_eq((_world.plots as Dictionary).size(), 6, "грядок == 6")
	_check(not bool((_world.radio as Dictionary)["on"]), "радио выключено на старте")

	var result: Dictionary = _world.apply_intent({"action": "add_money", "amount": 1500})
	_check(bool(result.get("ok", false)) and int(_world.money) == 1500, "apply_intent add_money +1500")

	result = _world.apply_intent({"action": "pay_debt", "amount": 500})
	_check(
		bool(result.get("ok", false)) and int(_world.money) == 1000 and int(_world.debt) == 999_500,
		"apply_intent pay_debt 500 -> money 1000 / debt 999500"
	)

	result = _world.apply_intent({"action": "add_item", "item_id": "rye_grain", "qty": 5})
	_check(
		bool(result.get("ok", false)) and int(_world.get_item_count("rye_grain")) == 5,
		"apply_intent add_item rye_grain x5"
	)

	result = _world.apply_intent({"action": "consume_item", "item_id": "rye_grain", "qty": 2})
	_check(
		bool(result.get("ok", false)) and int(_world.get_item_count("rye_grain")) == 3,
		"apply_intent consume_item x2 -> 3"
	)

	result = _world.apply_intent({"action": "consume_item", "item_id": "rye_grain", "qty": 99})
	_check(
		not bool(result.get("ok", true)) and int(_world.get_item_count("rye_grain")) == 3,
		"consume_item 99 отклонён, остаток 3"
	)

	result = _world.apply_intent({
		"action": "set_plot",
		"plot_id": "plot_01",
		"data": {"crop": "rye", "growth": 0.5, "watered": true, "quality": 0.9},
	})
	var plot: Dictionary = _world.get_plot("plot_01")
	_check(
		bool(result.get("ok", false))
		and String(plot.get("crop", "")) == "rye"
		and is_equal_approx(float(plot.get("growth", 0.0)), 0.5)
		and bool(plot.get("watered", false)),
		"apply_intent set_plot plot_01"
	)

	result = _world.apply_intent({"action": "toggle_radio"})
	_check(
		bool(result.get("ok", false)) and bool((_world.radio as Dictionary)["on"]),
		"apply_intent toggle_radio -> on"
	)

	result = _world.apply_intent({"action": "next_radio_track", "track_count": 3})
	_check(
		bool(result.get("ok", false)) and int((_world.radio as Dictionary)["track_index"]) == 1,
		"apply_intent next_radio_track -> 1"
	)

	result = _world.apply_intent({"action": "unlock_blueprint", "machine_id": "label_stamp"})
	_check(
		bool(result.get("ok", false)) and (_world.blueprints_known as Array).has("label_stamp"),
		"apply_intent unlock_blueprint label_stamp"
	)

	result = _world.apply_intent({"action": "craft_machine", "machine_id": "handcart"})
	_check(
		bool(result.get("ok", false)) and (_world.machines_built as Array).has("handcart"),
		"apply_intent craft_machine handcart"
	)

	# Lock / claim
	_check(bool(_world.try_claim("mill_mill_02", 0)), "try_claim свободного станка requester 0")
	_check(not bool(_world.try_claim("mill_mill_02", 7)), "try_claim вторым requester отклонён")
	_world.release("mill_mill_02", 0)
	_check(bool(_world.try_claim("mill_mill_02", 7)), "после release второй requester захватил")
	_world.release("mill_mill_02", 7)
	_check(not bool(_world.is_station_locked("mill_mill_02")), "станок разлочен после release")

	# Просроченный лок снимается по таймауту 60 с
	_world.apply_intent({
		"action": "set_station",
		"station_id": "mill_mill_03",
		"data": {"locked_by": 3, "lock_time": Time.get_ticks_msec() - 61_000},
	})
	_check(bool(_world.try_claim("mill_mill_03", 0)), "просроченный лок (>60 с) перехвачен")
	_world.release("mill_mill_03", 0)


# ---------------------------------------------------------------------------
# LabelStore
# ---------------------------------------------------------------------------

func _test_label_store() -> void:
	print("\n[LabelStore]")
	_labels.delete_label(TEST_LABEL_ID)

	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.2, 0.4, 0.6, 1.0))
	image.set_pixel(10, 10, Color(1.0, 0.0, 0.0, 1.0))

	var path: String = _labels.save_label(TEST_LABEL_ID, image)
	_check_eq(path, "user://labels/test_lbl.png", "save_label возвращает путь")
	_check(bool(_labels.exists(TEST_LABEL_ID)), "exists() после сохранения")

	var loaded: Image = _labels.load_image(TEST_LABEL_ID)
	_check(loaded != null, "load_image вернул Image")
	if loaded != null:
		_check_eq(loaded.get_width(), 128, "ширина прочитанного PNG")
		_check_eq(loaded.get_height(), 128, "высота прочитанного PNG")
		_check(loaded.get_pixel(10, 10).is_equal_approx(Color(1.0, 0.0, 0.0, 1.0)), "пиксель (10,10) красный")
		_check(loaded.get_pixel(64, 64).is_equal_approx(Color(0.2, 0.4, 0.6, 1.0)), "фон (64,64) сохранён")

	var texture: ImageTexture = _labels.get_texture(TEST_LABEL_ID)
	_check(
		texture != null and texture.get_size() == Vector2(128, 128),
		"get_texture вернул ImageTexture 128×128"
	)
	_check_eq(String(_labels.get_default_label_id()), "default_label", "get_default_label_id()")

	_check(bool(_labels.delete_label(TEST_LABEL_ID)), "тестовый PNG удалён")
	_check(not bool(_labels.exists(TEST_LABEL_ID)), "exists() == false после удаления")


# ---------------------------------------------------------------------------
# SaveManager
# ---------------------------------------------------------------------------

func _test_save_manager() -> void:
	print("\n[SaveManager]")
	_saves.delete_slot(TEST_SLOT)

	_world.reset_new_game()
	_world.apply_intent({"action": "add_money", "amount": 777})
	_world.apply_intent({"action": "advance_day", "days": 4})
	_world.apply_intent({"action": "add_item", "item_id": "empty_bottle", "qty": 9})
	_world.apply_intent({
		"action": "set_plot",
		"plot_id": "plot_02",
		"data": {"crop": "rye", "growth": 0.7, "watered": true, "quality": 0.8},
	})
	_world.apply_intent({"action": "unlock_blueprint", "machine_id": "handcart"})
	_world.apply_intent({"action": "unlock_blueprint", "machine_id": "label_stamp"})

	_check(bool(_saves.save_slot(TEST_SLOT)), "save_slot(%d)" % TEST_SLOT)
	_check(bool(_saves.slot_exists(TEST_SLOT)), "slot_exists(%d)" % TEST_SLOT)

	var raw := FileAccess.get_file_as_string(String(_saves.slot_path(TEST_SLOT)))
	var parsed: Variant = JSON.parse_string(raw)
	_check(parsed is Dictionary, "файл слота — валидный JSON")
	if parsed is Dictionary:
		_check_eq(int(parsed.get("version", -1)), 1, "версия сейва == 1")
		_check(
			parsed.has("world") and parsed.has("plots") and parsed.has("inventory"),
			"структура сейва (world/plots/inventory)"
		)

	_world.reset_new_game()
	_check_eq(int(_world.money), 0, "reset_new_game после сохранения")

	_check(bool(_saves.load_slot(TEST_SLOT)), "load_slot(%d)" % TEST_SLOT)
	_check_eq(int(_world.money), 777, "money восстановлен")
	_check_eq(int(_world.day), 5, "day восстановлен")
	_check_eq(int(_world.get_item_count("empty_bottle")), 9, "inventory восстановлен")
	var known: Array = _world.blueprints_known
	_check(
		known.has("handcart") and known.has("label_stamp"),
		"blueprints_known восстановлен"
	)
	var plot: Dictionary = _world.get_plot("plot_02")
	_check_eq(String(plot.get("crop", "")), "rye", "plots восстановлен (crop)")
	_check(is_equal_approx(float(plot.get("growth", 0.0)), 0.7), "plots восстановлен (growth)")
	_check(bool(plot.get("watered", false)), "plots восстановлен (watered)")

	_check(bool(_saves.delete_slot(TEST_SLOT)), "слот %d удалён" % TEST_SLOT)
	_check(not bool(_saves.slot_exists(TEST_SLOT)), "slot_exists == false после удаления")

	# Сброс к чистому состоянию, чтобы тест не влиял на последующие прогоны.
	_world.reset_new_game()


# ---------------------------------------------------------------------------
# Хелперы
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
