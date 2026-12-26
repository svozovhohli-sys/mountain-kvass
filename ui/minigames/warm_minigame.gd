class_name WarmMinigame
extends MinigameBase
## Общая тёплая рама для мини-игр этапов кваса: затемнение, кремовая панель с
## коричневой рамкой, заголовок, подсказка, область содержимого, строка статуса
## и кнопка отмены (Esc). Наследник строит своё поле в `_build_content()`,
## ведёт время в `_process()` и завершает игру через `finish()`.
##
## Кнопки здесь без фокуса: иначе Пробел (действие мини-игры) нажимал бы их вместо игры.

const PANEL_WIDTH := 440.0
const COL_PANEL := Color(0.99, 0.95, 0.86)
const COL_BORDER := Color(0.56, 0.38, 0.21)
const COL_TEXT := Color(0.30, 0.19, 0.10)
const COL_HINT := Color(0.46, 0.34, 0.23)
const COL_GOOD := Color(0.27, 0.52, 0.24)
const COL_BAD := Color(0.70, 0.24, 0.16)

var _title_label: Label
var _hint_label: Label
var _status_label: Label
var _content: VBoxContainer


func _ready() -> void:
	_build_frame()
	_build_content(_content)
	super._ready()


func _open() -> void:
	_title_label.text = String(context.get("title", _default_title()))
	_hint_label.text = String(context.get("hint", ""))
	_status_label.text = ""
	_on_open()


## Тёплые игры в headless не открываются: станция берёт `auto_result()`.
func skip_in_headless() -> bool:
	return true


## Заголовок по умолчанию (если станция не передала свой).
func _default_title() -> String:
	return "Мини-игра"


## Построить поле и кнопки внутрь `content` (VBox между подсказкой и статусом).
func _build_content(_content_box: VBoxContainer) -> void:
	pass


## Сброс состояния при открытии. Контекст уже в `context`.
func _on_open() -> void:
	pass


func _set_status(text: String, color: Color = COL_TEXT) -> void:
	_status_label.text = text
	_status_label.add_theme_color_override("font_color", color)


# ---------------------------------------------------------------------------
# Хелперы для наследников
# ---------------------------------------------------------------------------

## Холст для рисования через сигнал `draw`. Размер фиксирован, по центру.
func _make_canvas(size: Vector2) -> Control:
	var canvas := Control.new()
	canvas.custom_minimum_size = size
	canvas.size = size
	canvas.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	return canvas


## Тёплая кнопка без фокуса.
func _make_button(text: String, min_size: Vector2 = Vector2(150, 40)) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = min_size
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", COL_TEXT)
	button.add_theme_color_override("font_hover_color", COL_TEXT)
	button.add_theme_color_override("font_pressed_color", COL_TEXT)
	button.add_theme_color_override("font_disabled_color", Color(0.45, 0.40, 0.34))
	button.add_theme_stylebox_override("normal", _button_style(Color(0.93, 0.82, 0.58)))
	button.add_theme_stylebox_override("hover", _button_style(Color(0.98, 0.88, 0.64)))
	button.add_theme_stylebox_override("pressed", _button_style(Color(0.82, 0.60, 0.32)))
	button.add_theme_stylebox_override("disabled", _button_style(Color(0.80, 0.77, 0.71)))
	button.add_theme_stylebox_override("focus", _button_style(Color(0.93, 0.82, 0.58)))
	return button


## Полоска прогресса в тёплых тонах.
func _make_bar(fill: Color, max_value: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = max_value
	bar.custom_minimum_size = Vector2(0, 12)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.86, 0.80, 0.68)
	back.set_corner_radius_all(6)
	var front := StyleBoxFlat.new()
	front.bg_color = fill
	front.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", front)
	return bar


# ---------------------------------------------------------------------------
# Рама
# ---------------------------------------------------------------------------

func _build_frame() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.10, 0.07, 0.04, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 22)
	for side in ["margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 18)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 22)
	_title_label.add_theme_color_override("font_color", COL_TEXT)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title_label)

	_hint_label = Label.new()
	_hint_label.add_theme_font_size_override("font_size", 13)
	_hint_label.add_theme_color_override("font_color", COL_HINT)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_hint_label)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 8)
	box.add_child(_content)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", COL_TEXT)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_status_label)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)

	var cancel_button := _make_button("Отмена (Esc)", Vector2(160, 36))
	cancel_button.pressed.connect(cancel)
	row.add_child(cancel_button)


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COL_PANEL
	style.border_color = COL_BORDER
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	style.shadow_size = 8
	return style


func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = COL_BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(9)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style
