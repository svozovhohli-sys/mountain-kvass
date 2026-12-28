extends Control
## Финальный экран: выбор концовки и эпилог.
##
## Показывается HUD-ом, когда Story сообщает, что долг закрыт
## (EventBus.ending_ready). Экран модальный: Esc не закрывает его,
## выбор делает игрок. После эпилога можно остаться в долине (свободная игра,
## хозяйство сохраняется) или начать новую историю.
##
## Скрипт не тянет class_name: HUD грузит его через preload, поэтому экран
## работает и в чистом клоне, где кэш глобальных классов ещё не собран.

signal closed

## Кат-сцены грузим по пути: экран не тянет class_name, чтобы работать и в
## чистом клоне, где кэш глобальных классов ещё не собран.
const CutscenePlayerScript := preload("res://ui/cutscene_player.gd")

const PANEL_WIDTH := 720.0

var _content: VBoxContainer
var _ending_id := ""
var _is_open := false
var _cutscene_playing := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_shell()
	visible = false


func _input(event: InputEvent) -> void:
	# Финал нельзя случайно закрыть паузой.
	if not _is_open:
		return
	if event.is_action_pressed("pause_menu"):
		get_viewport().set_input_as_handled()


func open() -> void:
	if _is_open:
		return
	_is_open = true
	_ending_id = ""
	visible = true
	_set_player_locked(true)
	_show_choice()


func is_open() -> bool:
	return _is_open


# ---------------------------------------------------------------------------
# Экраны
# ---------------------------------------------------------------------------

func _show_choice() -> void:
	_clear()
	_add_title("Долг закрыт")
	_add_body("Миллион позади. Теперь вопрос не в деньгах: кем ты стал, пока варил квас?")
	if Story.is_school_ending_unlocked():
		_add_body("Все три финала — не «правильный» и «неправильный». Выбор только за тобой.")
	else:
		_add_body("Оба финала — не «правильный» и «неправильный». Выбор только за тобой.")
	_add_button("Остаться в долине — круг замкнётся", choose.bind("creditor"))
	_add_button("Уехать в город — квас станет легендой", choose.bind("celebrity"))
	if Story.is_school_ending_unlocked():
		_add_button("Открыть школу квасоваров — вари с людьми", choose.bind("school"))
	_add_hint("После эпилога можно остаться в долине: хозяйство и все станки сохранятся.")


## Показать эпилог выбранной ветки. Публичный — чтобы тесты проверяли текст.
## В обычной игре сначала идёт финальная кат-сцена, и эпилог появляется уже
## после неё. В headless (тесты, выделенный сервер) сцену не запускаем:
## выбор завершается сразу, никого не блокируя.
func choose(ending_id: String) -> void:
	if _cutscene_playing:
		return
	var data: Dictionary = Story.get_ending(ending_id)
	if data.is_empty():
		return
	if DisplayServer.get_name() == "headless":
		_ending_id = ending_id
		_show_epilogue(data)
		return
	_ending_id = ending_id
	_cutscene_playing = true
	# Сцена идёт поверх всего: прячем экран, чтобы кнопки не мигали под полосами.
	visible = false
	CutscenePlayerScript.play_ending_cutscene(self, _on_cutscene_finished.bind(data))


## Кат-сцена закончилась (или её не удалось запустить) — показываем эпилог.
func _on_cutscene_finished(data: Dictionary) -> void:
	_cutscene_playing = false
	if not _is_open:
		return
	_show_epilogue(data)


func _show_epilogue(data: Dictionary) -> void:
	_clear()
	visible = true
	_add_title(String(data.get("title", "Финал")))
	var lines: Array = data.get("lines", [])
	for line in lines:
		_add_body(String(line))
	_add_button(String(data.get("continue_label", "Жить дальше (свободная игра)")), continue_freeplay)
	_add_button("Начать новую историю", restart_story)
	_add_hint("«Начать новую историю» сбросит хозяйство и вернёт День 1.")
	_add_secondary("← Назад к выбору", _show_choice)


## Записать концовку и вернуться в долину, ничего не сбрасывая.
func continue_freeplay() -> void:
	if _ending_id.is_empty():
		return
	if not Story.enter_freeplay(_ending_id):
		return
	_close()


## Полный рестарт: новая партия с миллионным долгом и Днём 1.
func restart_story() -> void:
	Story.start_new_game()
	_is_open = false
	_set_player_locked(false)
	get_tree().reload_current_scene()


func _close() -> void:
	_is_open = false
	visible = false
	_set_player_locked(false)
	closed.emit()
	queue_free()


# ---------------------------------------------------------------------------
# UI
# ---------------------------------------------------------------------------

func _build_shell() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.04, 0.86)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(margin)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 14)
	margin.add_child(_content)


func _clear() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()


func _add_title(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.74))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(label)


func _add_body(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 16)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(PANEL_WIDTH - 64.0, 0)
	_content.add_child(label)


func _add_hint(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(0.72, 0.74, 0.68))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(label)


func _add_button(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 42)
	button.pressed.connect(action)
	_content.add_child(button)


func _add_secondary(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.flat = true
	button.custom_minimum_size = Vector2(0, 32)
	button.add_theme_color_override("font_color", Color(0.78, 0.82, 0.9))
	button.pressed.connect(action)
	_content.add_child(button)


func _set_player_locked(locked: bool) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_input_locked"):
		player.set_input_locked(locked)
