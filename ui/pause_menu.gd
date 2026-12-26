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
@onready var vsync_button: Button = $Panel/Margin/VBox/VsyncButton
@onready var quit_button: Button = $Panel/Margin/VBox/QuitButton


func _ready() -> void:
	add_to_group("pause_menu")
	resume_button.pressed.connect(close)
	save_button.pressed.connect(_on_save_pressed)
	load_button.pressed.connect(_on_load_pressed)
	low_button.pressed.connect(_on_preset_pressed.bind("low"))
	medium_button.pressed.connect(_on_preset_pressed.bind("medium"))
	high_button.pressed.connect(_on_preset_pressed.bind("high"))
	vsync_button.pressed.connect(_on_vsync_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu"):
		if visible:
			close()
		elif _close_inventory_if_open():
			# Открыт инвентарь: Esc закрывает только его, паузу не открываем.
			pass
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


## Закрыть инвентарь, если он открыт. Возвращает true, если закрыли.
func _close_inventory_if_open() -> bool:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud == null or not hud.has_method("is_inventory_open") or not bool(hud.call("is_inventory_open")):
		return false
	hud.call("close_inventory")
	return true


func open() -> void:
	_close_inventory_if_open()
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
	low_button.disabled = preset == "low"
	medium_button.disabled = preset == "medium"
	high_button.disabled = preset == "high"


func _set_player_locked(locked: bool) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_input_locked"):
		player.set_input_locked(locked)
