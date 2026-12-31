extends Control
## Вступительные карточки «Новой игры»: наследство, угроза, путь, цель.
##
## Показываются один раз: флаг WorldState.quest_flags["intro_seen"] ставится по
## завершению. Загрузка сейва с прогрессом карточки не открывает. Оверлей не
## знает о сюжете — его поднимает HUD, если это Новая игра и флаг не выставлен.

signal finished

const FLAG_INTRO_SEEN := "intro_seen"

const CARDS: Array[Dictionary] = [
	{
		"title": "Наследство",
		"text": "Хутор в долине достался тебе от прежнего хозяина: дом, сарай с верстаком и запущенный двор.\n\nСосед Дед Степан присматривал за двором всё это время и помнит рецепт кваса, который здесь варили до тебя.\n\nВсё остальное — долг.",
	},
	{
		"title": "Угроза",
		"text": "Миллион рублей, взятый на хозяйство и ремонт, никто не спишет. Кредитор не торопит, но и не забывает.\n\nДолг придётся гасить самому — бутылку за бутылкой.",
	},
	{
		"title": "Путь",
		"text": "Запусти двор, свари первый квас и наладь дело своими руками.",
	},
	{
		"title": "Цель",
		"text": "Верни миллион кредитору и сохрани хутор.\n\nКарта — клавиша [M]. Удачи, квасовар.",
	},
]

var _index := 0
var _title_label: Label
var _text_label: Label
var _counter_label: Label
var _next_button: Button
var _start_button: Button
var _skip_button: Button
var _done := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	_show_card(0)


## Показать оверлей поверх игры и заморозить управление игрока.
func open() -> void:
	_done = false
	visible = true
	_index = 0
	_show_card(0)
	_set_player_input_locked(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func is_finished() -> bool:
	return _done


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _done:
		return
	# Esc вступление НЕ пропускает случайно: он открывает паузу (PauseMenu),
	# а карточки листаются Enter/Пробелом или кнопками.
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_right"):
		_advance()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.06, 0.88)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)

	_counter_label = Label.new()
	_counter_label.add_theme_font_size_override("font_size", 12)
	_counter_label.add_theme_color_override("font_color", Color(0.7, 0.73, 0.67))
	box.add_child(_counter_label)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 26)
	_title_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.74))
	box.add_child(_title_label)

	_text_label = Label.new()
	_text_label.add_theme_font_size_override("font_size", 16)
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.custom_minimum_size = Vector2(500, 130)
	box.add_child(_text_label)

	var hint := Label.new()
	hint.name = "HintLabel"
	hint.text = "Enter / Пробел — далее · Esc — пауза"
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.62, 0.66, 0.6))
	box.add_child(hint)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 10)
	box.add_child(buttons)

	_skip_button = Button.new()
	_skip_button.text = "Пропустить"
	_skip_button.custom_minimum_size = Vector2(130, 34)
	_skip_button.pressed.connect(_skip)
	buttons.add_child(_skip_button)

	_next_button = Button.new()
	_next_button.text = "Далее"
	_next_button.custom_minimum_size = Vector2(130, 34)
	_next_button.pressed.connect(_advance)
	buttons.add_child(_next_button)

	_start_button = Button.new()
	_start_button.text = "Начать игру"
	_start_button.custom_minimum_size = Vector2(150, 34)
	_start_button.pressed.connect(_finish)
	buttons.add_child(_start_button)


func _show_card(index: int) -> void:
	var card: Dictionary = CARDS[index]
	_title_label.text = String(card["title"])
	_text_label.text = String(card["text"])
	_counter_label.text = "%d / %d" % [index + 1, CARDS.size()]
	var last := index >= CARDS.size() - 1
	_next_button.visible = not last
	_start_button.visible = last


func _advance() -> void:
	if _done:
		return
	if _index >= CARDS.size() - 1:
		_finish()
		return
	_index += 1
	_show_card(_index)


func _skip() -> void:
	_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	WorldState.quest_flags[FLAG_INTRO_SEEN] = true
	visible = false
	_set_player_input_locked(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	finished.emit()
	queue_free()


func _set_player_input_locked(locked: bool) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_input_locked"):
		player.set_input_locked(locked)
