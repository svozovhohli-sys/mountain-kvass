class_name TimingMinigame
extends MinigameBase
## Универсальная мини-игра «останови бегунок» для всех ручных этапов Тир 0.
##
## Один и тот же бегунок с разными зонами и скоростью:
##   обжарка (светлая / средняя / тёмная), кипячение (не перелей),
##   брожение (недоброд / оптимум / перекисший), розлив (недолив / норма / пена).
##
## Почему одна мини-игра на четыре станции: разница между ними — не в коде,
## а в зонах и текстах (контекст станции). Это 1 скрипт вместо 4 почти
## одинаковых, и все станции ведут себя предсказуемо.
##
## UI строится кодом: в сцене нечего поддерживать, а размеры и зоны —
## anchor-based, поэтому холст одинаково выглядит при любом разрешении.

const BAR_WIDTH := 460.0
const BAR_HEIGHT := 30.0

var _title_label: Label
var _hint_label: Label
var _bar: Control
var _zones_root: Control
var _marker: ColorRect
var _zone_label: Label
var _stop_button: Button
var _cancel_button: Button

var _zones: Array = []
var _speed := 0.6
var _position := 0.0
var _direction := 1.0
var _moving := false


func _ready() -> void:
	_build_ui()
	super._ready()


func _open() -> void:
	_zones = context.get("zones", [])
	_speed = float(context.get("speed", 0.6))
	_position = 0.0
	_direction = 1.0
	_moving = true
	_title_label.text = String(context.get("title", "Мини-игра"))
	_hint_label.text = String(context.get("hint", "Останови бегунок в нужной зоне"))
	_zone_label.text = ""
	_stop_button.text = String(context.get("button", "Стоп"))
	_stop_button.disabled = false
	_build_zones()
	_update_marker()


func _close() -> void:
	_moving = false


func _process(delta: float) -> void:
	if not is_open() or not _moving:
		return
	_position += delta * _speed * _direction
	if _position >= 1.0:
		_position = 2.0 - _position
		_direction = -1.0
	elif _position <= 0.0:
		_position = -_position
		_direction = 1.0
	_position = clampf(_position, 0.0, 1.0)
	_update_marker()


# ---------------------------------------------------------------------------
# UI
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.06, 0.07, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(BAR_WIDTH + 60.0, 0.0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 21)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title_label)

	_hint_label = Label.new()
	_hint_label.add_theme_font_size_override("font_size", 13)
	_hint_label.add_theme_color_override("font_color", Color(0.78, 0.8, 0.72))
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_hint_label)

	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(BAR_WIDTH, BAR_HEIGHT)
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_bar)

	var background := ColorRect.new()
	background.color = Color(0.10, 0.11, 0.12, 1.0)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bar.add_child(background)

	_zones_root = Control.new()
	_zones_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zones_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bar.add_child(_zones_root)

	_marker = ColorRect.new()
	_marker.color = Color(1.0, 0.94, 0.72)
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.anchor_bottom = 1.0
	_marker.offset_left = -2.0
	_marker.offset_right = 2.0
	_bar.add_child(_marker)

	_zone_label = Label.new()
	_zone_label.add_theme_font_size_override("font_size", 14)
	_zone_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_zone_label)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)

	_stop_button = Button.new()
	_stop_button.focus_mode = Control.FOCUS_NONE
	_stop_button.custom_minimum_size = Vector2(150, 36)
	_stop_button.pressed.connect(_on_stop_pressed)
	row.add_child(_stop_button)

	_cancel_button = Button.new()
	_cancel_button.focus_mode = Control.FOCUS_NONE
	_cancel_button.text = "Отмена (Esc)"
	_cancel_button.custom_minimum_size = Vector2(130, 36)
	_cancel_button.pressed.connect(cancel)
	row.add_child(_cancel_button)


func _build_zones() -> void:
	for child in _zones_root.get_children():
		_zones_root.remove_child(child)
		child.queue_free()
	for zone in _zones:
		var strip := ColorRect.new()
		strip.color = zone.get("color", Color(0.4, 0.4, 0.4, 0.5))
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.anchor_left = float(zone.get("from", 0.0))
		strip.anchor_right = float(zone.get("to", 1.0))
		strip.anchor_bottom = 1.0
		strip.offset_top = 2.0
		strip.offset_bottom = -2.0
		_zones_root.add_child(strip)
	_bar.move_child(_marker, _bar.get_child_count() - 1)


func _update_marker() -> void:
	_marker.anchor_left = _position
	_marker.anchor_right = _position
	var zone := _zone_at(_position)
	if zone.is_empty():
		_zone_label.text = ""
		return
	_zone_label.text = String(zone.get("label", ""))
	var color: Color = zone.get("marker_color", Color(1.0, 0.94, 0.72))
	_marker.color = color
	_zone_label.add_theme_color_override("font_color", color)


# ---------------------------------------------------------------------------
# Логика
# ---------------------------------------------------------------------------

func _zone_at(position: float) -> Dictionary:
	for zone in _zones:
		if position >= float(zone.get("from", 0.0)) and position <= float(zone.get("to", 1.0)):
			return zone
	return {}


func _on_stop_pressed() -> void:
	if not _moving:
		return
	var zone := _zone_at(_position)
	_moving = false
	_stop_button.disabled = true
	finish({
		"value": String(zone.get("value", "ok")),
		"label": String(zone.get("label", "")),
		"position": _position,
	})
