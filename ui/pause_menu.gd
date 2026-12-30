extends Control
## Меню паузы (Esc). Единственное место, где включается get_tree().paused.
##
## process_mode = ALWAYS, поэтому Esc, F5 и F9 работают и в паузе, и в игре.
## Управление игроком отдаётся через player.set_input_locked() по группе.

@onready var resume_button: Button = $Panel/Margin/VBox/ResumeButton
@onready var save_button: Button = $Panel/Margin/VBox/SaveButton
@onready var load_button: Button = $Panel/Margin/VBox/LoadButton
@onready var low_button: Button = $Panel/Margin/VBox/PresetRow/LowButton
@onready var medium_button: Button = $Panel/Margin/VBox/PresetRow/MediumButton
@onready var high_button: Button = $Panel/Margin/VBox/PresetRow/HighButton
@onready var ultra_button: Button = $Panel/Margin/VBox/PresetRow/UltraButton
@onready var vsync_button: Button = $Panel/Margin/VBox/VsyncButton
@onready var quit_button: Button = $Panel/Margin/VBox/QuitButton

const ShopCatalogScript := preload("res://data/shop_catalog.gd")

## Подсказка на заблокированных пресетах: на GL Compatibility High/Ultra
## молча игнорируются (SDFGI/SSIL/volumetric), поэтому кнопки выключены
## с явным объяснением (GRAPHICS_PLAN §1.9, §8.4).
const RENDERER_LOCKED_TOOLTIP := "Нужен Forward+ (Vulkan)"


func _ready() -> void:
	add_to_group("pause_menu")
	resume_button.pressed.connect(close)
	save_button.pressed.connect(_on_save_pressed)
	load_button.pressed.connect(_on_load_pressed)
	low_button.pressed.connect(_on_preset_pressed.bind("low"))
	medium_button.pressed.connect(_on_preset_pressed.bind("medium"))
	high_button.pressed.connect(_on_preset_pressed.bind("high"))
	ultra_button.pressed.connect(_on_preset_pressed.bind("ultra"))
	vsync_button.pressed.connect(_on_vsync_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	hide()


## Чит «Все улучшения сразу» (только debug-сборка, клавиша F10 — в меню паузы
## его нет): открывает и собирает всё, что уже доступно по сюжету на текущий
## момент (чертежи и станки по флагам, тиры станков 2–3, Пахарь и конвейер
## после расчистки лесопилки, касса лавки после Акта II).
## Возвращает число применённых улучшений (для теста/лога).
func apply_all_upgrades_now() -> int:
	if not OS.is_debug_build():
		return 0
	var flags: Dictionary = WorldState.quest_flags
	var applied := 0
	# 1. Крафтовые станки тира 1: что уже можно было открыть и собрать.
	var machines: Array = ["handcart"]
	if bool(flags.get("first_sale_done", false)) or bool(flags.get("stepan_reward_paid", false)):
		machines.append_array(["bread_cutter", "label_stamp"])
	if bool(flags.get("act1_done", false)):
		machines.append_array(["auto_stirrer", "auto_bottler"])
	if bool(flags.get("sawmill_cleared", false)):
		machines.append("greenhouse")
	for machine_id in machines:
		if not (WorldState.blueprints_known as Array).has(machine_id):
			WorldState.apply_intent({"action": "unlock_blueprint", "machine_id": machine_id})
			applied += 1
		if not (WorldState.machines_built as Array).has(machine_id):
			WorldState.apply_intent({"action": "craft_machine", "machine_id": machine_id})
			applied += 1
	# 2. Улучшения после лесопилки: тиры станков 2–3, Пахарь 3, конвейер 3.
	if bool(flags.get("sawmill_cleared", false)):
		for entry in ShopCatalogScript.STATION_UPGRADES:
			var station_id := String(entry["station_id"])
			var tiers: Array = entry.get("tiers", [])
			if tiers.is_empty():
				continue
			var max_tier := int((tiers[tiers.size() - 1] as Dictionary).get("tier", 0))
			if int(WorldState.get_station(station_id).get("tier", 0)) < max_tier:
				WorldState.apply_intent({"action": "set_station", "station_id": station_id,
					"data": {"tier": max_tier}})
				applied += 1
		var harvester_id := String(ShopCatalogScript.HARVESTER["station_id"])
		if int(WorldState.get_station(harvester_id).get("tier", 0)) < 3:
			WorldState.apply_intent({"action": "set_station", "station_id": harvester_id,
				"data": {"tier": 3}})
			applied += 1
		var level_key := String(ShopCatalogScript.CONVEYOR["flag_level"])
		if int(flags.get(level_key, 0)) < 3:
			flags[level_key] = 3
			EventBus.state_changed.emit("conveyor_level")
			applied += 1
	# 3. Касса самообслуживания лавки — после Акта II.
	if bool(flags.get("act2_done", false)) and not bool(flags.get("has_self_checkout", false)):
		flags["has_self_checkout"] = true
		applied += 1
	# 4. Рецепты кваса из магазина города (после лесопилки).
	if bool(flags.get("sawmill_cleared", false)):
		for recipe_id in ["recipe_okroshka", "recipe_berry", "recipe_herbal"]:
			if not bool(flags.get(recipe_id, false)):
				flags[recipe_id] = true
				applied += 1
		if bool(flags.get("legend_recipe_unlocked", false)) and not bool(flags.get("recipe_legend", false)):
			flags["recipe_legend"] = true
			applied += 1
	EventBus.notification.emit("Чит: все доступные улучшения открыты (%d)" % applied)
	if visible:
		_sync_buttons()
	return applied


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu"):
		if visible:
			close()
		elif MinigameBase.any_overlay_open(get_tree()):
			# Открыт верстак/лавка/диалог: Esc закрывает их самих, а не паузу.
			# Событие не поглощаем — оверлей получит его следующим и закроется.
			return
		else:
			open()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("quick_save"):
		_quick_save()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("quick_load"):
		_quick_load()
		get_viewport().set_input_as_handled()
	elif OS.is_debug_build() and event is InputEventKey and event.pressed \
			and not event.echo \
			and (event.keycode == KEY_F10 or event.physical_keycode == KEY_F10):
		apply_all_upgrades_now()
		get_viewport().set_input_as_handled()


func open() -> void:
	visible = true
	get_tree().paused = true
	_set_player_locked(true)
	_sync_buttons()


func close() -> void:
	visible = false
	get_tree().paused = false
	_set_player_locked(false)


# ---------------------------------------------------------------------------
# Кнопки
# ---------------------------------------------------------------------------

func _on_save_pressed() -> void:
	if not SaveManager.save_slot(1):
		EventBus.notification.emit("Не удалось сохранить слот 1")
	_sync_buttons()


func _on_load_pressed() -> void:
	if not SaveManager.load_slot(1):
		EventBus.notification.emit("Слот 1 пуст")
	_sync_buttons()


func _on_preset_pressed(preset_name: String) -> void:
	var world_environment := get_tree().get_first_node_in_group("world_environment") as WorldEnvironment
	var sun := get_tree().get_first_node_in_group("sun") as DirectionalLight3D
	GraphicsSettings.apply_preset(preset_name, world_environment, sun)
	EventBus.notification.emit("Пресет графики: %s" % preset_name)
	_sync_buttons()


func _on_vsync_pressed() -> void:
	var enabled := GraphicsSettings.toggle_vsync()
	EventBus.notification.emit("VSync: %s" % ("включён" if enabled else "выключен"))
	_sync_buttons()


func _on_quit_pressed() -> void:
	get_tree().paused = false
	get_tree().quit(0)


# ---------------------------------------------------------------------------
# Быстрые клавиши
# ---------------------------------------------------------------------------

func _quick_save() -> void:
	# SaveManager сам шлёт тост об успехе — дублируем только ошибку.
	if not SaveManager.save_slot(1):
		EventBus.notification.emit("Не удалось сохранить слот 1")
	_sync_buttons()


func _quick_load() -> void:
	if not SaveManager.load_slot(1):
		EventBus.notification.emit("Слот 1 пуст")
	_sync_buttons()


# ---------------------------------------------------------------------------
# Состояние кнопок
# ---------------------------------------------------------------------------

func _sync_buttons() -> void:
	vsync_button.text = "VSync: %s" % ("Вкл" if GraphicsSettings.get_vsync() else "Выкл")
	load_button.disabled = not SaveManager.slot_exists(1)

	var preset := GraphicsSettings.get_preset()
	# High/Ultra существуют только на Forward+ (Vulkan): на GL кнопки выключены
	# с подсказкой, а активная кнопка тоже disabled — она показывает текущий выбор.
	var available := GraphicsSettings.get_available_presets()
	_sync_preset_button(low_button, "low", preset, available)
	_sync_preset_button(medium_button, "medium", preset, available)
	_sync_preset_button(high_button, "high", preset, available)
	_sync_preset_button(ultra_button, "ultra", preset, available)


func _sync_preset_button(button: Button, preset_name: String, current: String, available: Array[String]) -> void:
	var is_available := available.has(preset_name)
	button.disabled = not is_available or current == preset_name
	button.tooltip_text = "" if is_available else RENDERER_LOCKED_TOOLTIP


func _set_player_locked(locked: bool) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_input_locked"):
		player.set_input_locked(locked)
