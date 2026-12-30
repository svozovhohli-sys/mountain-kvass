class_name DialogUi
extends MinigameBase
## Короткий диалог NPC: страницы текста + «Далее».
##
## Никакого туториал-оверлея: это обычный разговор с Дедом Степаном, в котором
## он объясняет, где грядки и станки. Диалог не хранит состояние — награды
## выдаёт сам NPC после finished().

var _title_label: Label
var _text_label: Label
var _page_label: Label
var _back_button: Button
var _next_button: Button
var _lines: Array = []
var _page := 0


func _ready() -> void:
	_build_ui()
	super._ready()


func _open() -> void:
	# Заголовок обновляем здесь, а не в _build_ui(): узел попадает в дерево
	# раньше, чем open() приносит контекст, поэтому имя говорящего в _ready()
	# ещё неизвестно.
	_title_label.text = String(context.get("title", "Дед Степан"))
	_lines = context.get("lines", [])
	if _lines.is_empty():
		_lines = ["…"]
	# Журнал событий (Enter): каждая реплика разговора сохраняется подряд.
	# Ищем автолоад узлом от /root: прямое имя Journal недоступно при
	# компиляции тестового скрипта раньше регистрации автолоадов.
	var journal := get_node_or_null("/root/Journal")
	if journal != null:
		var speaker := String(context.get("title", "Разговор"))
		for line_text in _lines:
			journal.call("add", "dialog", "%s: %s" % [speaker, String(line_text)])
	_page = 0
	_show_page()


func _show_page() -> void:
	var last := _page >= _lines.size() - 1
	_text_label.text = String(_lines[_page])
	_page_label.text = "%d / %d" % [_page + 1, _lines.size()]
	_back_button.disabled = _page <= 0
	_next_button.text = "Понятно" if last else "Далее"


func _on_back_pressed() -> void:
	if _page <= 0:
		return
	_page -= 1
	_show_page()


func _on_next_pressed() -> void:
	if _page >= _lines.size() - 1:
		finish({"pages_read": _lines.size()})
		return
	_page += 1
	_show_page()


func _unhandled_input(event: InputEvent) -> void:
	# Enter/Space листают реплики. Фокус на кнопке не нужен: GUI сам съедал бы
	# ui_accept, если кнопка в фокусе (тогда событие сюда не доходит — двойного
	# пролистывания нет), но рамка фокуса портит вид диалога.
	# `is_action_pressed()` по умолчанию не пропускает echo, так что автоповтор
	# клавиши реплики не проскакивает.
	if not _is_open:
		return
	if event.is_action_pressed("ui_accept"):
		_on_next_pressed()
		get_viewport().set_input_as_handled()
		return
	# Esc / pause_menu остаются за базой.
	super._unhandled_input(event)


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.06, 0.07, 0.5)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	var title := Label.new()
	title.text = String(context.get("title", "Дед Степан"))
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.74))
	box.add_child(title)
	_title_label = title

	_text_label = Label.new()
	_text_label.add_theme_font_size_override("font_size", 15)
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.custom_minimum_size = Vector2(516, 96)
	box.add_child(_text_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)

	_page_label = Label.new()
	_page_label.add_theme_font_size_override("font_size", 12)
	_page_label.add_theme_color_override("font_color", Color(0.7, 0.72, 0.66))
	_page_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_page_label)

	_back_button = Button.new()
	_back_button.text = "← Назад"
	_back_button.custom_minimum_size = Vector2(96, 34)
	_back_button.pressed.connect(_on_back_pressed)
	row.add_child(_back_button)

	_next_button = Button.new()
	_next_button.custom_minimum_size = Vector2(130, 34)
	_next_button.pressed.connect(_on_next_pressed)
	row.add_child(_next_button)
