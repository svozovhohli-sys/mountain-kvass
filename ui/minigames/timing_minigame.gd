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
## UI строится кодом: в сцене нечего поддерживать, а зоны — anchor-based.
## Базовые размеры свёрстаны под 1280×720 и пересчитываются множителем `ui_scale`
## (см. MinigameBase), поэтому холст одинаково выглядит при любом разрешении.

const BAR_WIDTH := 460.0
const BAR_HEIGHT := 30.0
const PANEL_PADDING := 60.0
const PANEL_MARGIN_X := 20
const PANEL_MARGIN_Y := 16
const BOX_SEPARATION := 10
const ROW_SEPARATION := 10
const TITLE_FONT_SIZE := 21
const HINT_FONT_SIZE := 13
const ZONE_FONT_SIZE := 14
const STOP_BUTTON_SIZE := Vector2(150, 36)
const CANCEL_BUTTON_SIZE := Vector2(130, 36)
const MARKER_HALF_WIDTH := 2.0
const STRIP_INSET := 2.0

var _panel: PanelContainer
var _margin: MarginContainer
var _box: VBoxContainer
var _row: HBoxContainer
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

## Масштаб UI по размеру окна: панель, шрифты, отступы, полоса, кнопки.
func _apply_ui_scale(_factor: float) -> void:
	if _panel != null:
		_panel.custom_minimum_size = Vector2(_scaled(BAR_WIDTH + PANEL_PADDING), 0.0)
	if _margin != null:
		_margin.add_theme_constant_override("margin_left", _scaled_int(PANEL_MARGIN_X))
		_margin.add_theme_constant_override("margin_top", _scaled_int(PANEL_MARGIN_Y))
		_margin.add_theme_constant_override("margin_right", _scaled_int(PANEL_MARGIN_X))
		_margin.add_theme_constant_override("margin_bottom", _scaled_int(PANEL_MARGIN_Y))
	if _box != null:
		_box.add_theme_constant_override("separation", _scaled_int(BOX_SEPARATION))
	if _row != null:
		_row.add_theme_constant_override("separation", _scaled_int(ROW_SEPARATION))
	if _title_label != null:
		_title_label.add_theme_font_size_override("font_size", _scaled_int(TITLE_FONT_SIZE))
	if _hint_label != null:
		_hint_label.add_theme_font_size_override("font_size", _scaled_int(HINT_FONT_SIZE))
	if _zone_label != null:
		_zone_label.add_theme_font_size_override("font_size", _scaled_int(ZONE_FONT_SIZE))
	if _bar != null:
		_bar.custom_minimum_size = Vector2(_scaled(BAR_WIDTH), _scaled(BAR_HEIGHT))
	if _marker != null:
		_marker.offset_left = -_scaled(MARKER_HALF_WIDTH)
		_marker.offset_right = _scaled(MARKER_HALF_WIDTH)
	if _stop_button != null:
		_stop_button.custom_minimum_size = STOP_BUTTON_SIZE * ui_scale
	if _cancel_button != null:
		_cancel_button.custom_minimum_size = CANCEL_BUTTON_SIZE * ui_scale
	if _zones_root != null:
		for child in _zones_root.get_children():
			if child is Control:
				(child as Control).offset_top = _scaled(STRIP_INSET)
				(child as Control).offset_bottom = -_scaled(STRIP_INSET)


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

	_panel = PanelContainer.new()
	center.add_child(_panel)

	_margin = MarginContainer.new()
	_panel.add_child(_margin)

	_box = VBoxContainer.new()
	_margin.add_child(_box)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(_title_label)

	_hint_label = Label.new()
	_hint_label.add_theme_color_override("font_color", Color(0.78, 0.8, 0.72))
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_hint_label)

	_bar = Control.new()
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(_bar)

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
	_bar.add_child(_marker)

	_zone_label = Label.new()
	_zone_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(_zone_label)

	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_child(_row)

	_stop_button = Button.new()
	_stop_button.focus_mode = Control.FOCUS_NONE
	_stop_button.pressed.connect(_on_stop_pressed)
	_row.add_child(_stop_button)

	_cancel_button = Button.new()
	_cancel_button.focus_mode = Control.FOCUS_NONE
	_cancel_button.text = "Отмена (Esc)"
	_cancel_button.pressed.connect(cancel)
	_row.add_child(_cancel_button)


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
		strip.offset_top = _scaled(STRIP_INSET)
		strip.offset_bottom = -_scaled(STRIP_INSET)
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
