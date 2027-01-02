extends RefCounted
## Единая тема интерфейса Empire of Kvass (HUD, пауза, 3D-оверлей, лавка, миникарта).
##
## Шрифт — системный (SystemFont), без бинарных TTF в репозитории: Segoe UI на
## Windows, с запасными Arial / DejaVu Sans. Текст кремовый с мягкой тенью
## вместо толстой обводки, панели — тёмные полупрозрачные со скруглением и
## тонкой тёплой рамкой, акцент — золотой, деньги — зелёные, долг — красный.
##
## Использование: `node.theme = KvassThemeScript.get_theme()` (тема кэшируется).

const FONT_NAMES: PackedStringArray = ["Segoe UI", "Arial", "DejaVu Sans"]
## Единая шкала размеров: мелкий / основной / заголовок.
const SIZE_SMALL := 14
const SIZE_BODY := 18
const SIZE_TITLE := 28

const COL_TEXT := Color(0.96, 0.91, 0.80)
const COL_TEXT_DIM := Color(0.76, 0.70, 0.58)
const COL_ACCENT := Color(0.94, 0.73, 0.33)
const COL_MONEY := Color(0.72, 0.90, 0.62)
const COL_DEBT := Color(0.94, 0.56, 0.46)
const COL_PANEL_BG := Color(0.075, 0.062, 0.05, 0.84)
const COL_PANEL_BORDER := Color(0.62, 0.44, 0.24, 0.80)
const COL_BAR_BACK := Color(0.16, 0.135, 0.11, 0.92)

static var _theme: Theme = null
static var _regular: SystemFont = null
static var _bold: SystemFont = null


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font_regular()
	t.default_font_size = SIZE_SMALL

	# Label: кремовый текст, мягкая тень (не жирная чёрная обводка).
	t.set_color("font_color", "Label", COL_TEXT)
	t.set_color("font_shadow_color", "Label", Color(0.0, 0.0, 0.0, 0.55))
	t.set_color("font_outline_color", "Label", Color(0.0, 0.0, 0.0, 0.0))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_constant("shadow_outline_size", "Label", 3)
	t.set_constant("outline_size", "Label", 0)
	t.set_font_size("font_size", "Label", SIZE_SMALL)

	# Панели и карточки.
	var panel := panel_box()
	panel.set_content_margin_all(0.0)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)

	# Кнопки.
	t.set_font_size("font_size", "Button", SIZE_BODY)
	t.set_color("font_color", "Button", COL_TEXT)
	t.set_color("font_hover_color", "Button", Color(1.0, 0.96, 0.86))
	t.set_color("font_pressed_color", "Button", COL_ACCENT)
	t.set_color("font_hover_pressed_color", "Button", COL_ACCENT)
	t.set_color("font_focus_color", "Button", Color(1.0, 0.96, 0.86))
	t.set_color("font_disabled_color", "Button", Color(0.55, 0.50, 0.42))
	t.set_color("font_outline_color", "Button", Color(0.0, 0.0, 0.0, 0.0))
	t.set_constant("outline_size", "Button", 0)
	t.set_constant("h_separation", "Button", 8)
	t.set_stylebox("normal", "Button", button_box(Color(0.13, 0.105, 0.08, 0.92), COL_PANEL_BORDER))
	t.set_stylebox("hover", "Button", button_box(Color(0.21, 0.16, 0.10, 0.96), COL_ACCENT))
	t.set_stylebox("pressed", "Button", button_box(Color(0.28, 0.20, 0.11, 0.98), COL_ACCENT))
	t.set_stylebox("hover_pressed", "Button", button_box(Color(0.33, 0.24, 0.13, 0.98), COL_ACCENT))
	t.set_stylebox("disabled", "Button", button_box(Color(0.09, 0.08, 0.07, 0.72), Color(0.34, 0.30, 0.24, 0.6)))
	t.set_stylebox("focus", "Button", focus_box())

	# Прогресс-бары (долг, дело, замах броска).
	t.set_font_size("font_size", "ProgressBar", SIZE_SMALL)
	t.set_color("font_color", "ProgressBar", COL_TEXT)
	var bar_back := StyleBoxFlat.new()
	bar_back.bg_color = COL_BAR_BACK
	bar_back.set_corner_radius_all(4)
	t.set_stylebox("background", "ProgressBar", bar_back)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = COL_ACCENT
	bar_fill.set_corner_radius_all(4)
	t.set_stylebox("fill", "ProgressBar", bar_fill)

	# Ползунки в паузе.
	t.set_stylebox("slider", "HSlider", slider_box(COL_BAR_BACK))
	t.set_stylebox("grabber_area", "HSlider", slider_box(COL_ACCENT))
	t.set_stylebox("grabber_area_highlight", "HSlider", slider_box(Color(1.0, 0.84, 0.48)))
	t.set_constant("center_grabber", "HSlider", 0)

	# Скроллбар лавки.
	for type_name in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type_name, scroll_box(COL_BAR_BACK, 4))
		t.set_stylebox("grabber", type_name, scroll_box(Color(0.55, 0.42, 0.26, 0.9), 4))
		t.set_stylebox("grabber_highlight", type_name, scroll_box(COL_ACCENT, 4))
		t.set_stylebox("grabber_pressed", type_name, scroll_box(Color(1.0, 0.84, 0.48), 4))

	_theme = t
	return _theme


## Обычный системный шрифт (текст, подписи).
static func font_regular() -> SystemFont:
	if _regular == null:
		_regular = _make_font(400)
	return _regular


## Полужирный системный шрифт (заголовки, названия).
static func font_bold() -> SystemFont:
	if _bold == null:
		_bold = _make_font(600)
	return _bold


static func _make_font(weight: int) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = FONT_NAMES
	f.font_weight = weight
	f.allow_system_fallback = true
	return f


## Тёмная полупрозрачная панель со скруглением, тонкой рамкой и мягкой тенью.
static func panel_box(bg: Color = COL_PANEL_BG, border: Color = COL_PANEL_BORDER,
		radius: int = 12, border_width: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 2.0)
	return sb


static func button_box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


static func focus_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	sb.border_color = Color(1.0, 0.84, 0.48, 0.9)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.set_expand_margin_all(2.0)
	return sb


static func slider_box(fill: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(3)
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	return sb


static func scroll_box(fill: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 4.0
	sb.content_margin_right = 4.0
	return sb
