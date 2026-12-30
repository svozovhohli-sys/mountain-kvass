class_name JournalUi
extends MinigameBase
## Окно «Журнал событий игры» (Enter): прокручиваемый список всех записей
## Journal подряд — уведомления, письма, цели, диалоги, кат-сцены — с датой и
## временем. Закрывается Enter или Esc (Esc ловит MinigameBase).

const PANEL_WIDTH := 860.0
const LIST_HEIGHT := 430.0
const KIND_COLORS := {
	"notice": Color(0.92, 0.92, 0.86),
	"goal": Color(1.0, 0.88, 0.6),
	"dialog": Color(0.78, 0.88, 0.96),
	"scene": Color(0.88, 0.82, 0.96),
}

var _list: VBoxContainer
var _scroll: ScrollContainer
var _count_label: Label
var _close_button: Button


func _ready() -> void:
	_build_ui()
	super._ready()


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process_unhandled_input(true)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.05, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.085, 0.095, 0.115, 0.97)
	style.border_color = Color(0.52, 0.42, 0.26)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	var title := Label.new()
	title.text = "Журнал событий игры"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.74))
	box.add_child(title)

	var hint := Label.new()
	hint.text = "Все уведомления, письма, цели и диалоги подряд. Enter / Esc — закрыть."
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.72, 0.75, 0.68))
	box.add_child(hint)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(PANEL_WIDTH - 48.0, LIST_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	_scroll = scroll

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	_list = list

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	box.add_child(footer)

	_count_label = Label.new()
	_count_label.add_theme_font_size_override("font_size", 12)
	_count_label.add_theme_color_override("font_color", Color(0.72, 0.75, 0.68))
	_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_count_label)

	_close_button = Button.new()
	_close_button.text = "Закрыть (Enter / Esc)"
	_close_button.custom_minimum_size = Vector2(190, 32)
	_close_button.pressed.connect(func() -> void: cancel())
	footer.add_child(_close_button)


func _open() -> void:
	_fill()


## Перечитать WorldState.journal и показать записи (старые сверху, новые снизу).
func _fill() -> void:
	if _list == null:
		return
	_clear_children(_list)
	var journal := get_node_or_null("/root/Journal")
	var entries: Array = journal.call("entries") if journal != null else []
	_count_label.text = "Записей: %d" % entries.size()
	if entries.is_empty():
		var empty := Label.new()
		empty.text = "Журнал пуст — события игры появятся здесь."
		empty.add_theme_font_size_override("font_size", 13)
		empty.add_theme_color_override("font_color", Color(0.72, 0.75, 0.68))
		_list.add_child(empty)
		return
	for entry: Dictionary in entries:
		if not (entry is Dictionary):
			continue
		var label := Label.new()
		label.text = _format_entry(entry)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(PANEL_WIDTH - 90.0, 0)
		label.add_theme_font_size_override("font_size", 13)
		var kind := String(entry.get("kind", "notice"))
		label.add_theme_color_override("font_color",
			KIND_COLORS.get(kind, KIND_COLORS["notice"]) as Color)
		_list.add_child(label)
	_scroll_to_bottom()


func _format_entry(entry: Dictionary) -> String:
	var day := int(entry.get("day", 1))
	var minutes := int(float(entry.get("time", 0.0)) * 1440.0) % 1440
	return "[День %d · %02d:%02d]  %s" % [day, minutes / 60, minutes % 60, String(entry.get("text", ""))]


func _scroll_to_bottom() -> void:
	if _scroll == null:
		return
	await get_tree().process_frame
	if is_instance_valid(_scroll):
		var bar := _scroll.get_v_scroll_bar()
		if bar != null:
			_scroll.scroll_vertical = int(bar.max_value)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event.is_action_pressed("journal"):
		cancel()
		get_viewport().set_input_as_handled()
		return
	super._unhandled_input(event)
