extends Control
## Меню паузы (Esc). Единственное место, где включается get_tree().paused.
##
## process_mode = ALWAYS, поэтому Esc, F5 и F9 работают и в паузе, и в игре.
## Управление игроком отдаётся через player.set_input_locked() по группе.
##
## HUD (вместе с миникартой и тостами) живёт на CanvasLayer -1 (ui/hud.tscn),
## а PauseMenu — на слое 0, поэтому пауза всегда рисуется поверх HUD и ловит клики.

@onready var resume_button: Button = $Panel/Margin/VBox/ResumeButton
@onready var save_button: Button = $Panel/Margin/VBox/SaveButton
@onready var load_button: Button = $Panel/Margin/VBox/LoadButton
@onready var new_game_button: Button = $Panel/Margin/VBox/NewGameButton
@onready var low_button: Button = $Panel/Margin/VBox/PresetRow/LowButton
@onready var medium_button: Button = $Panel/Margin/VBox/PresetRow/MediumButton
@onready var high_button: Button = $Panel/Margin/VBox/PresetRow/HighButton
@onready var ultra_button: Button = $Panel/Margin/VBox/PresetRow/UltraButton
@onready var vsync_button: Button = $Panel/Margin/VBox/VsyncButton
@onready var fps_limit_button: Button = $Panel/Margin/VBox/FpsLimitButton
@onready var fullscreen_button: Button = $Panel/Margin/VBox/FullscreenButton
@onready var master_slider: HSlider = $Panel/Margin/VBox/MasterRow/MasterSlider
@onready var master_value: Label = $Panel/Margin/VBox/MasterRow/MasterValue
@onready var music_slider: HSlider = $Panel/Margin/VBox/MusicRow/MusicSlider
@onready var music_value: Label = $Panel/Margin/VBox/MusicRow/MusicValue
@onready var sfx_slider: HSlider = $Panel/Margin/VBox/SfxRow/SfxSlider
@onready var sfx_value: Label = $Panel/Margin/VBox/SfxRow/SfxValue
@onready var sensitivity_slider: HSlider = $Panel/Margin/VBox/SensitivityRow/SensitivitySlider
@onready var sensitivity_value: Label = $Panel/Margin/VBox/SensitivityRow/SensitivityValue
@onready var controls_button: Button = $Panel/Margin/VBox/ControlsButton
@onready var quit_button: Button = $Panel/Margin/VBox/QuitButton

const ShopCatalogScript := preload("res://data/shop_catalog.gd")
const KvassThemeScript := preload("res://ui/kvass_theme.gd")

## Подсказка на заблокированных пресетах: на GL Compatibility High/Ultra
## молча игнорируются (SDFGI/SSIL/volumetric), поэтому кнопки выключены
## с явным объяснением (GRAPHICS_PLAN §1.9, §8.4).
const RENDERER_LOCKED_TOOLTIP := "Нужен Forward+ (Vulkan)"

const CONTROLS_TEXT := """WASD — движение
Shift — бег (с тачкой или без тяжёлой ноши)
Пробел — прыжок
E — взаимодействие / взять
Shift+E — особое действие станка (например, дымный квас)
R — альтернативное действие (платёж по долгу и др.)
F — оставить предмет / сесть в машину или выйти из неё
ПКМ — зажать и отпустить: бросок предмета
Колесо мыши — прокрутка списков в окнах (лавка, журнал)
M — карта (развернуть / свернуть)
Esc — закрыть окно, затем пауза
F5 — быстрое сохранение (слот 1)
F9 — быстрая загрузка (слот 1)"""

var _confirm_layer: Control = null
var _confirm_label: Label = null
var _confirm_yes: Button = null
var _confirm_alt: Button = null
var _confirm_cancel: Button = null
var _confirm_yes_action: Callable = Callable()
var _confirm_alt_action: Callable = Callable()
var _confirm_open := false
var _controls_layer: Control = null


func _ready() -> void:
	add_to_group("pause_menu")
	if theme == null:
		theme = KvassThemeScript.get_theme()
	resume_button.pressed.connect(close)
	save_button.pressed.connect(_on_save_pressed)
	load_button.pressed.connect(_on_load_pressed)
	new_game_button.pressed.connect(_on_new_game_pressed)
	low_button.pressed.connect(_on_preset_pressed.bind("low"))
	medium_button.pressed.connect(_on_preset_pressed.bind("medium"))
	high_button.pressed.connect(_on_preset_pressed.bind("high"))
	ultra_button.pressed.connect(_on_preset_pressed.bind("ultra"))
	vsync_button.pressed.connect(_on_vsync_pressed)
	fps_limit_button.pressed.connect(_on_fps_limit_pressed)
	fullscreen_button.pressed.connect(_on_fullscreen_pressed)
	controls_button.pressed.connect(_show_controls)
	quit_button.pressed.connect(_on_quit_pressed)
	_build_confirm_layer()
	_build_controls_layer()
	# Значения слайдеров ставим до подключения сигналов, чтобы не дёргать аудио.
	_sync_settings_values()
	master_slider.value_changed.connect(_on_volume_changed.bind("master"))
	music_slider.value_changed.connect(_on_volume_changed.bind("music"))
	sfx_slider.value_changed.connect(_on_volume_changed.bind("sfx"))
	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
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


# ---------------------------------------------------------------------------
# Ввод и потеря фокуса
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu"):
		if _confirm_open:
			_cancel_confirm()
		elif _controls_layer != null and _controls_layer.visible:
			_hide_controls()
		elif visible:
			close()
		elif _collapse_expanded_minimap():
			# Сначала сворачиваем развёрнутую карту, паузу не открываем.
			pass
		elif Minigame3DBase.active() != null:
			# 3D-процесс у станка: Esc отменяет его сам (событие не поглощаем).
			# Вдали от станка — обычная пауза, процесс и таймер встают вместе с миром.
			if Minigame3DBase.active().is_player_near():
				return
			open()
		elif _overlay_blocks_game():
			# Открыт верстак/лавка/диалог: Esc закрывает их самих, а не паузу.
			# Событие не поглощаем — оверлей получит его следующим и закроется.
			return
		else:
			open()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("quick_save"):
		if not visible and _overlay_blocks_game():
			return
		_quick_save()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("quick_load"):
		if not visible and _overlay_blocks_game():
			return
		_quick_load()
		get_viewport().set_input_as_handled()
	elif OS.is_debug_build() and event is InputEventKey and event.pressed \
			and not event.echo \
			and (event.keycode == KEY_F10 or event.physical_keycode == KEY_F10):
		apply_all_upgrades_now()
		get_viewport().set_input_as_handled()


## Потеря фокуса окна (Alt+Tab): ставим игру на паузу, если не открыт оверлей
## и игрок управляет собой (не диалог/кат-сцена/финал). При возврате фокуса
## захват мыши возвращается, если никакое меню не открыто.
func _notification(what: int) -> void:
	if what != MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT \
			and what != MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN:
		return
	if not is_inside_tree() or not is_node_ready():
		return
	var tree := get_tree()
	if tree == null:
		return
	if what == MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT:
		if visible or tree.paused or _overlay_blocks_game() or _intro_visible():
			return
		var player := tree.get_first_node_in_group("player")
		if player != null and bool(player.get("input_locked")):
			return
		open()
		return
	# FOCUS_IN
	if visible or tree.paused or _overlay_blocks_game() or _intro_visible():
		return
	if DisplayServer.get_name() == "headless":
		return
	var player := tree.get_first_node_in_group("player")
	if player != null and not bool(player.get("input_locked")):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Открыт чужой оверлей (верстак/лавка/диалог) или финальный экран.
## 3D-процесс у станка сюда не входит: он не запирает игрока и ставится на
## паузу вместе с миром (см. ветку Esc выше), поэтому не должен держать
## блокировку игрока после закрытия паузы.
func _overlay_blocks_game() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	if Minigame3DBase.active() != null:
		for node in tree.get_nodes_in_group(MinigameBase.OVERLAY_GROUP):
			if node is Minigame3DBase:
				continue
			if node is MinigameBase and (node as MinigameBase).is_open():
				return true
		for node in tree.get_nodes_in_group("dialog_player"):
			if node is Node and bool(node.call("is_open")):
				return true
	elif MinigameBase.any_overlay_open(tree):
		return true
	return tree.get_first_node_in_group("ending_ui") != null


func _intro_visible() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	var hud := tree.get_first_node_in_group("hud")
	if hud == null:
		return false
	var intro: Variant = hud.get("_intro_ui")
	return intro != null and is_instance_valid(intro) and (intro as CanvasItem).visible


## Свернуть развёрнутую миникарту; true — карта была развёрнута и свёрнута.
func _collapse_expanded_minimap() -> bool:
	if get_tree() == null:
		return false
	for node in get_tree().get_nodes_in_group("minimap"):
		if node.has_method("is_expanded") and bool(node.call("is_expanded")):
			if node.has_method("collapse"):
				node.call("collapse")
			return true
	return false


func open() -> void:
	if not _is_ui_ready():
		return
	_hide_confirm()
	_hide_controls()
	_collapse_expanded_minimap()
	visible = true
	get_tree().paused = true
	_set_player_locked(true)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Подхватить звуковые плееры, появившиеся после старта, в шины Music/SFX.
	if has_node("/root/Settings"):
		get_node("/root/Settings").call("apply_audio")
	_sync_buttons()


func close() -> void:
	if not _is_ui_ready():
		return
	_hide_confirm()
	_hide_controls()
	visible = false
	get_tree().paused = false
	# Если под паузой осталось вступление/оверлей/финал — игрока не разблокируем.
	var keep_locked := _overlay_blocks_game() or _intro_visible()
	_set_player_locked(keep_locked)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if keep_locked else Input.MOUSE_MODE_CAPTURED


func _is_ui_ready() -> bool:
	return is_inside_tree() and _confirm_label != null


# ---------------------------------------------------------------------------
# Кнопки
# ---------------------------------------------------------------------------

func _on_save_pressed() -> void:
	if not SaveManager.save_slot(1):
		EventBus.notification.emit("Не удалось сохранить слот 1")
	_sync_buttons()


func _on_load_pressed() -> void:
	_request_load()


func _on_new_game_pressed() -> void:
	_ask_confirm(
		"Начать новую игру? Несохранённый прогресс и слот 1 будут потеряны.",
		_start_new_game,
		"Начать заново"
	)


func _start_new_game() -> void:
	SaveManager.delete_slot(1)
	visible = false
	_controls_layer.visible = false
	get_tree().paused = false
	Story.start_new_game()
	get_tree().reload_current_scene()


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


func _on_fps_limit_pressed() -> void:
	var limit := GraphicsSettings.cycle_fps_limit()
	EventBus.notification.emit("Лимит FPS: %s" % _fps_limit_text(limit))
	_sync_buttons()


func _fps_limit_text(limit: int) -> String:
	return "%d" % limit if limit > 0 else "Выкл"


func _on_fullscreen_pressed() -> void:
	var on := Settings.toggle_fullscreen()
	EventBus.notification.emit("Полный экран: %s" % ("включён" if on else "выключен"))
	_sync_buttons()


func _on_quit_pressed() -> void:
	if SaveManager.is_dirty():
		_ask_confirm(
			"Есть несохранённый прогресс. Сохранить перед выходом?",
			_save_and_quit,
			"Сохранить и выйти",
			"Выйти без сохранения",
			_quit_now
		)
	else:
		_ask_confirm("Выйти из игры?", _quit_now, "Выйти")


func _save_and_quit() -> void:
	if not SaveManager.save_slot(1):
		EventBus.notification.emit("Не удалось сохранить слот 1")
		_sync_buttons()
		return
	_quit_now()


func _quit_now() -> void:
	get_tree().paused = false
	get_tree().quit(0)


# ---------------------------------------------------------------------------
# Звук, чувствительность, управление
# ---------------------------------------------------------------------------

func _on_volume_changed(value: float, kind: String) -> void:
	Settings.set_volume(kind, value / 100.0, true)
	_sync_volume_labels()


func _on_sensitivity_changed(value: float) -> void:
	Settings.set_mouse_sensitivity(value, true)
	_apply_sensitivity_to_player(value)
	_sync_settings_values()


func _apply_sensitivity_to_player(mult: float) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_mouse_sensitivity_multiplier"):
		player.call("set_mouse_sensitivity_multiplier", mult)


## Заполнить слайдеры и подписи текущими значениями без вызова apply.
func _sync_settings_values() -> void:
	if master_slider == null:
		return
	master_slider.set_value_no_signal(roundf(Settings.get_volume("master") * 100.0))
	music_slider.set_value_no_signal(roundf(Settings.get_volume("music") * 100.0))
	sfx_slider.set_value_no_signal(roundf(Settings.get_volume("sfx") * 100.0))
	sensitivity_slider.set_value_no_signal(Settings.mouse_sensitivity)
	_sync_volume_labels()


func _sync_volume_labels() -> void:
	master_value.text = "%d%%" % int(roundf(master_slider.value))
	music_value.text = "%d%%" % int(roundf(music_slider.value))
	sfx_value.text = "%d%%" % int(roundf(sfx_slider.value))
	sensitivity_value.text = "%.2f×" % sensitivity_slider.value


func _show_controls() -> void:
	if _controls_layer != null:
		_controls_layer.visible = true


func _hide_controls() -> void:
	if _controls_layer != null:
		_controls_layer.visible = false


# ---------------------------------------------------------------------------
# Быстрые клавиши
# ---------------------------------------------------------------------------

func _quick_save() -> void:
	# SaveManager сам шлёт тост об успехе — дублируем только ошибку.
	if not SaveManager.save_slot(1):
		EventBus.notification.emit("Не удалось сохранить слот 1")
	_sync_buttons()


func _quick_load() -> void:
	if not SaveManager.slot_exists(1):
		EventBus.notification.emit("Слот 1 пуст")
		_sync_buttons()
		return
	# F9 в игре: сначала открываем паузу, в ней — подтверждение загрузки.
	if not visible:
		open()
	_request_load()


func _request_load() -> void:
	if not SaveManager.slot_exists(1):
		EventBus.notification.emit("Слот 1 пуст")
		_sync_buttons()
		return
	_ask_confirm(
		"Загрузить слот 1? Несохранённый прогресс будет потерян.",
		_do_load,
		"Загрузить"
	)


func _do_load() -> void:
	var was_open := visible
	if not SaveManager.load_slot(1):
		EventBus.notification.emit("Слот 1 пуст")
		_sync_buttons()
		return
	_sync_buttons()
	# Загрузка из паузы снимает паузу и закрывает меню.
	if was_open:
		close()


# ---------------------------------------------------------------------------
# Подтверждения и окно «Управление»
# ---------------------------------------------------------------------------

## Модальное подтверждение внутри паузы: on_yes / необязательное on_alt + «Отмена».
func _ask_confirm(text: String, on_yes: Callable, yes_text: String = "Да",
		alt_text: String = "", on_alt: Callable = Callable()) -> void:
	if _confirm_layer == null:
		on_yes.call()
		return
	_confirm_label.text = text
	_confirm_yes.text = yes_text
	_confirm_yes_action = on_yes
	_confirm_alt.visible = not alt_text.is_empty()
	_confirm_alt.text = alt_text
	_confirm_alt_action = on_alt
	_confirm_open = true
	_confirm_layer.visible = true
	call_deferred("_focus_confirm_yes")


func _focus_confirm_yes() -> void:
	if _confirm_open and _confirm_yes != null and _confirm_yes.is_inside_tree():
		_confirm_yes.grab_focus()


func _on_confirm_yes() -> void:
	var action := _confirm_yes_action
	_hide_confirm()
	if action.is_valid():
		action.call()


func _on_confirm_alt() -> void:
	var action := _confirm_alt_action
	_hide_confirm()
	if action.is_valid():
		action.call()


func _cancel_confirm() -> void:
	_hide_confirm()


func _hide_confirm() -> void:
	if _confirm_layer != null:
		_confirm_layer.visible = false
	_confirm_open = false
	_confirm_yes_action = Callable()
	_confirm_alt_action = Callable()


func _build_confirm_layer() -> void:
	var layer := Control.new()
	layer.name = "ConfirmLayer"
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.visible = false
	add_child(layer)
	_confirm_layer = layer

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.04, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)

	_confirm_label = Label.new()
	_confirm_label.custom_minimum_size = Vector2(420, 0)
	_confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_label.add_theme_font_size_override("font_size", 15)
	box.add_child(_confirm_label)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)

	_confirm_alt = Button.new()
	_confirm_alt.custom_minimum_size = Vector2(0, 32)
	_confirm_alt.pressed.connect(_on_confirm_alt)
	row.add_child(_confirm_alt)

	_confirm_cancel = Button.new()
	_confirm_cancel.text = "Отмена"
	_confirm_cancel.custom_minimum_size = Vector2(100, 32)
	_confirm_cancel.pressed.connect(_cancel_confirm)
	row.add_child(_confirm_cancel)

	_confirm_yes = Button.new()
	_confirm_yes.text = "Да"
	_confirm_yes.custom_minimum_size = Vector2(120, 32)
	_confirm_yes.pressed.connect(_on_confirm_yes)
	row.add_child(_confirm_yes)


func _build_controls_layer() -> void:
	var layer := Control.new()
	layer.name = "ControlsLayer"
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.visible = false
	add_child(layer)
	_controls_layer = layer

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.04, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	var title := Label.new()
	title.text = "Управление"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.93, 0.78))
	box.add_child(title)

	var text := Label.new()
	text.name = "ControlsText"
	text.text = CONTROLS_TEXT
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", 14)
	box.add_child(text)

	var back := Button.new()
	back.text = "Назад (Esc)"
	back.custom_minimum_size = Vector2(0, 32)
	back.pressed.connect(_hide_controls)
	box.add_child(back)


# ---------------------------------------------------------------------------
# Состояние кнопок
# ---------------------------------------------------------------------------

func _sync_buttons() -> void:
	vsync_button.text = "VSync: %s" % ("Вкл" if GraphicsSettings.get_vsync() else "Выкл")
	fps_limit_button.text = "Лимит FPS: %s" % _fps_limit_text(GraphicsSettings.get_fps_limit())
	fullscreen_button.text = "Полный экран: %s" % ("Вкл" if Settings.is_fullscreen() else "Выкл")
	load_button.disabled = not SaveManager.slot_exists(1)
	_sync_settings_values()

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
