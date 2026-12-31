class_name WarmMinigame
extends MinigameBase
## Общая тёплая рама для мини-игр этапов кваса: затемнение, кремовая панель с
## коричневой рамкой, заголовок, подсказка, область содержимого, строка статуса
## и кнопка отмены (Esc). Наследник строит своё поле в `_build_content()`,
## ведёт время в `_process()` и завершает игру через `finish()`.
##
## Кнопки здесь без фокуса: иначе Пробел (действие мини-игры) нажимал бы их вместо игры.
##
## Размеры рамы свёрстаны под базовые 1280×720 и пересчитываются множителем
## `ui_scale` (см. MinigameBase): шрифты, отступы, кнопки, полоски и холсты.
## Итоговый масштаб ограничен видимой областью viewport, поэтому панель не
## вылезает за экран даже при `ui_scale = 2.0`.

## Желаемая базовая ширина панели. Не жёсткий потолок: `PanelContainer`
## растягивается под фактический минимум содержимого (например, лоток + холст
## варки ≈ 500 px), а `ui_scale` подстраивается под видимую область экрана.
const PANEL_WIDTH := 460.0
## Максимальная доля логического viewport, которую может занять панель.
## Ширина с запасом под тень рамки, высота — под перенос длинной подсказки.
const PANEL_FIT_WIDTH := 0.92
const PANEL_FIT_HEIGHT := 0.90
## Нижний предел масштаба: панель не должна выродиться в нечитаемую точку.
const PANEL_MIN_SCALE := 0.25
const PANEL_MARGIN_X := 22
const PANEL_MARGIN_Y := 18
const BOX_SEPARATION := 10
const CONTENT_SEPARATION := 8
const TITLE_FONT_SIZE := 22
const HINT_FONT_SIZE := 13
const STATUS_FONT_SIZE := 14
const BUTTON_FONT_SIZE := 16
const CANCEL_BUTTON_SIZE := Vector2(160, 36)
const BAR_HEIGHT := 12.0
const BAR_CORNER_RADIUS := 6.0
const PANEL_BORDER_WIDTH := 3.0
const PANEL_CORNER_RADIUS := 14.0
const PANEL_SHADOW_SIZE := 8.0
const BUTTON_BORDER_WIDTH := 2.0
const BUTTON_CORNER_RADIUS := 9.0
const BUTTON_PADDING_X := 12.0
const BUTTON_PADDING_Y := 6.0
const COL_PANEL := Color(0.99, 0.95, 0.86)
const COL_BORDER := Color(0.56, 0.38, 0.21)
const COL_TEXT := Color(0.30, 0.19, 0.10)
const COL_HINT := Color(0.46, 0.34, 0.23)
const COL_GOOD := Color(0.27, 0.52, 0.24)
const COL_BAD := Color(0.70, 0.24, 0.16)

var _panel: PanelContainer
var _margin: MarginContainer
var _box: VBoxContainer
var _title_label: Label
var _hint_label: Label
var _status_label: Label
var _content: VBoxContainer
## Кегли и кнопка отмены: наследник может переопределить их в `_init()` (например,
## крупная сцена выпечки), не меняя вид остальных тёплых мини-игр.
var title_font_size: int = TITLE_FONT_SIZE
var hint_font_size: int = HINT_FONT_SIZE
var status_font_size: int = STATUS_FONT_SIZE
var button_font_size: int = BUTTON_FONT_SIZE
var cancel_button_size: Vector2 = CANCEL_BUTTON_SIZE
## Созданные наследником холсты, кнопки и полоски — их масштабирует `_apply_ui_scale`.
var _canvases: Array[Control] = []
var _scaled_buttons: Array[Button] = []
var _scaled_bars: Array[ProgressBar] = []


func _ready() -> void:
	_build_frame()
	_build_content(_content)
	super._ready()


func _open() -> void:
	_title_label.text = String(context.get("title", _default_title()))
	_hint_label.text = String(context.get("hint", ""))
	_status_label.text = ""
	_on_open()
	# Тексты заголовка/подсказки появились только сейчас — пересчитываем масштаб,
	# чтобы перенос длинной подсказки тоже вошёл в габариты панели.
	_refresh_ui_scale(true)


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


## Масштаб UI по размеру окна: рама, шрифты, отступы, кнопки, полоски и холсты.
##
## Ширина панели не фиксирована: `PANEL_WIDTH` — только желаемый минимум, а
## `PanelContainer` растягивается под фактический минимум содержимого. Итоговый
## масштаб дополнительно ограничен, чтобы панель целиком влезала в видимую
## область логического viewport с запасом по краям (без обрезания и наслаивания),
## даже если физическое окно даёт `ui_scale = 2.0`.
func _apply_ui_scale(_factor: float) -> void:
	# Первый проход — базовым масштабом: измеряем настоящий минимум панели.
	ui_scale = 1.0
	_apply_scaled_layout()
	var base_size := _measure_base_panel()
	ui_scale = maxf(_fit_ui_scale(_factor, base_size), PANEL_MIN_SCALE)
	_apply_scaled_layout()
	# Сразу даём автопереносу правильную ширину, иначе первый кадр посчитает
	# высоту строк по их старой (крошечной) ширине и панель прыгнет.
	_reserve_label_width(base_size.x)


## Разложить уже построенный UI текущим `ui_scale` (без измерения).
func _apply_scaled_layout() -> void:
	if _panel != null:
		_panel.custom_minimum_size = Vector2(_scaled(PANEL_WIDTH), 0.0)
		_panel.add_theme_stylebox_override("panel", _panel_style())
	if _margin != null:
		for side in ["margin_left", "margin_right"]:
			_margin.add_theme_constant_override(side, _scaled_int(PANEL_MARGIN_X))
		for side in ["margin_top", "margin_bottom"]:
			_margin.add_theme_constant_override(side, _scaled_int(PANEL_MARGIN_Y))
	if _box != null:
		_box.add_theme_constant_override("separation", _scaled_int(BOX_SEPARATION))
	if _content != null:
		_content.add_theme_constant_override("separation", _scaled_int(CONTENT_SEPARATION))
	if _title_label != null:
		_title_label.add_theme_font_size_override("font_size", _scaled_int(title_font_size))
	if _hint_label != null:
		_hint_label.add_theme_font_size_override("font_size", _scaled_int(hint_font_size))
	if _status_label != null:
		_status_label.add_theme_font_size_override("font_size", _scaled_int(status_font_size))
	for button in _scaled_buttons:
		_scale_button(button)
	for bar in _scaled_bars:
		_scale_bar(bar)
	for canvas in _canvases:
		_scale_canvas(canvas)


## Базовый (при `ui_scale = 1.0`) габарит панели по её содержимому.
func _measure_base_panel() -> Vector2:
	if _panel == null:
		return Vector2.ZERO
	# Минимум автопереносящегося Label считается по его текущей (ещё не разложенной)
	# ширине и может вернуть гигантскую высоту. На время замера убираем текст,
	# узнаём ширину панели, а затем задаём строкам реальную ширину и возвращаем
	# текст — так минимум учитывает настоящий перенос, а не «символ на строку».
	var hint_text := ""
	var status_text := ""
	if _hint_label != null:
		hint_text = _hint_label.text
		_hint_label.text = ""
	if _status_label != null:
		status_text = _status_label.text
		_status_label.text = ""
	var blank_size := _panel.get_combined_minimum_size()
	var inner_width := maxf(blank_size.x - _scaled(PANEL_MARGIN_X) * 2.0, 0.0)
	if inner_width > 0.0:
		if _hint_label != null:
			_hint_label.size.x = inner_width
		if _status_label != null:
			_status_label.size.x = inner_width
	if _hint_label != null:
		_hint_label.text = hint_text
	if _status_label != null:
		_status_label.text = status_text
	return _panel.get_combined_minimum_size()


## Задать автопереносящимся строкам ширину панели при текущем масштабе.
func _reserve_label_width(base_width: float) -> void:
	var inner_width := (base_width - PANEL_MARGIN_X * 2.0) * ui_scale
	if inner_width <= 0.0:
		return
	if _hint_label != null:
		_hint_label.size.x = inner_width
	if _status_label != null:
		_status_label.size.x = inner_width


## Ограничить масштаб так, чтобы панель с отступами влезала в видимую область.
func _fit_ui_scale(desired: float, base_size: Vector2) -> float:
	var viewport := get_viewport()
	if viewport == null:
		return desired
	var view_size := viewport.get_visible_rect().size
	var fitted := desired
	if base_size.x > 0.0 and view_size.x > 0.0:
		fitted = minf(fitted, view_size.x * PANEL_FIT_WIDTH / base_size.x)
	if base_size.y > 0.0 and view_size.y > 0.0:
		fitted = minf(fitted, view_size.y * PANEL_FIT_HEIGHT / base_size.y)
	return fitted


# ---------------------------------------------------------------------------
# Хелперы для наследников
# ---------------------------------------------------------------------------

## Холст для рисования через сигнал `draw`. Размер фиксирован, по центру.
## Рисующий код работает в базовых координатах, поэтому холст масштабируется
## целиком (`scale`), а разметка резервирует уже масштабный размер.
func _make_canvas(size: Vector2) -> Control:
	var canvas := Control.new()
	canvas.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	canvas.set_meta("base_size", size)
	_canvases.append(canvas)
	_scale_canvas(canvas)
	return canvas


## Масштабировать холст: координаты рисования остаются базовыми,
## `scale` растягивает картинку, `custom_minimum_size` резервирует место.
func _scale_canvas(canvas: Control) -> void:
	var base_size: Vector2 = canvas.get_meta("base_size", Vector2.ZERO)
	canvas.custom_minimum_size = base_size * ui_scale
	canvas.size = base_size * ui_scale
	canvas.scale = Vector2(ui_scale, ui_scale)


## Тёплая кнопка без фокуса.
func _make_button(text: String, min_size: Vector2 = Vector2(150, 40)) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.set_meta("base_size", min_size)
	button.add_theme_color_override("font_color", COL_TEXT)
	button.add_theme_color_override("font_hover_color", COL_TEXT)
	button.add_theme_color_override("font_pressed_color", COL_TEXT)
	button.add_theme_color_override("font_disabled_color", Color(0.45, 0.40, 0.34))
	_scaled_buttons.append(button)
	_scale_button(button)
	return button


func _scale_button(button: Button) -> void:
	var min_size: Vector2 = button.get_meta("base_size", Vector2(150, 40))
	button.custom_minimum_size = min_size * ui_scale
	button.add_theme_font_size_override("font_size", _scaled_int(button_font_size))
	button.add_theme_stylebox_override("normal", _button_style(Color(0.95, 0.84, 0.60)))
	button.add_theme_stylebox_override("hover", _button_style(Color(0.99, 0.90, 0.68)))
	button.add_theme_stylebox_override("pressed", _button_style(Color(0.84, 0.62, 0.34), false))
	button.add_theme_stylebox_override("disabled", _button_style(Color(0.80, 0.77, 0.71), false))
	button.add_theme_stylebox_override("focus", _button_style(Color(0.95, 0.84, 0.60)))


## Полоска прогресса в тёплых тонах.
func _make_bar(fill: Color, max_value: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = max_value
	bar.set_meta("fill_color", fill)
	_scaled_bars.append(bar)
	_scale_bar(bar)
	return bar


func _scale_bar(bar: ProgressBar) -> void:
	var fill: Color = bar.get_meta("fill_color", Color(0.5, 0.5, 0.5))
	var radius := _scaled_int(BAR_CORNER_RADIUS)
	bar.custom_minimum_size = Vector2(0.0, _scaled(BAR_HEIGHT))
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.86, 0.80, 0.68)
	back.set_corner_radius_all(radius)
	var front := StyleBoxFlat.new()
	front.bg_color = fill
	front.set_corner_radius_all(radius)
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", front)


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

	_panel = PanelContainer.new()
	center.add_child(_panel)

	_margin = MarginContainer.new()
	_panel.add_child(_margin)

	_box = VBoxContainer.new()
	_margin.add_child(_box)

	_title_label = Label.new()
	_title_label.add_theme_color_override("font_color", COL_TEXT)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(_title_label)

	_hint_label = Label.new()
	_hint_label.add_theme_color_override("font_color", COL_HINT)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_hint_label)

	_content = VBoxContainer.new()
	_box.add_child(_content)

	_status_label = Label.new()
	_status_label.add_theme_color_override("font_color", COL_TEXT)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_status_label)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_child(row)

	var cancel_button := _make_button("Отмена (Esc)", cancel_button_size)
	cancel_button.pressed.connect(cancel)
	row.add_child(cancel_button)


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COL_PANEL
	style.border_color = COL_BORDER
	style.set_border_width_all(_scaled_int(PANEL_BORDER_WIDTH))
	style.set_corner_radius_all(_scaled_int(PANEL_CORNER_RADIUS))
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	style.shadow_size = _scaled_int(PANEL_SHADOW_SIZE)
	return style


func _button_style(color: Color, raised: bool = true) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = COL_BORDER
	style.set_border_width_all(_scaled_int(BUTTON_BORDER_WIDTH))
	style.set_corner_radius_all(_scaled_int(BUTTON_CORNER_RADIUS))
	style.content_margin_left = _scaled(BUTTON_PADDING_X)
	style.content_margin_right = _scaled(BUTTON_PADDING_X)
	style.content_margin_top = _scaled(BUTTON_PADDING_Y)
	style.content_margin_bottom = _scaled(BUTTON_PADDING_Y)
	if raised:
		# Мягкая тень-подъём: кнопка читается как объёмная, а не как плоская плашка.
		style.shadow_color = Color(0.25, 0.15, 0.06, 0.30)
		style.shadow_size = _scaled_int(3)
		style.shadow_offset = Vector2(0.0, _scaled(2.0))
	return style
