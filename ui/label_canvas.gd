extends MinigameBase
## 2D-холст этикетки: 128×128 RGBA, увеличен до 320×320 nearest-фильтром.
##
## Рисование идёт прямо в Image (кисть 2/3 px), а на экране — ImageTexture,
## которую после каждого мазка обновляем через update(). Никаких шейдеров и
## RenderTarget-текстур: на HD 8670M это лишний draw call, а 128×128 RGBA —
## это 64 КБ, дешевле некуда.
##
## Сохранение: LabelStore.save_label() -> user://labels/<id>.png, затем
## WorldState «register_label» (id + путь) и активная метка для станка.
## Этикетка строго косметика: на цену и качество она не влияет.

const SIZE := 128
const CANVAS_PIXELS := 320.0
const DISPLAY_NAME := "Классический ржаной"

## Тёплая ограниченная палитра: крем, ржаной коричневый, янтарный, красный,
## зелёный, синий, чёрный, белый. Ровно 8 — как в DESIGN.md §4.7.
const PALETTE: Array[Color] = [
	Color(0.96, 0.92, 0.80),
	Color(0.52, 0.35, 0.19),
	Color(0.85, 0.60, 0.18),
	Color(0.74, 0.22, 0.18),
	Color(0.28, 0.46, 0.26),
	Color(0.20, 0.32, 0.55),
	Color(0.11, 0.10, 0.09),
	Color(0.98, 0.98, 0.96),
]
const PALETTE_NAMES: Array[String] = [
	"Крем", "Ржаной", "Янтарь", "Красный", "Зелёный", "Синий", "Чёрный", "Белый",
]

const BACKGROUND := Color(0.96, 0.92, 0.80, 1.0)

@onready var canvas: TextureRect = $Panel/Margin/VBox/CanvasFrame/Canvas
@onready var palette_grid: GridContainer = $Panel/Margin/VBox/Palette
@onready var brush_thin_button: Button = $Panel/Margin/VBox/ToolsRow/BrushThinButton
@onready var brush_thick_button: Button = $Panel/Margin/VBox/ToolsRow/BrushThickButton
@onready var eraser_button: Button = $Panel/Margin/VBox/ToolsRow/EraserButton
@onready var clear_button: Button = $Panel/Margin/VBox/ToolsRow/ClearButton
@onready var save_button: Button = $Panel/Margin/VBox/ActionsRow/SaveButton
@onready var cancel_button: Button = $Panel/Margin/VBox/ActionsRow/CancelButton
@onready var status_label: Label = $Panel/Margin/VBox/StatusLabel
@onready var title_label: Label = $Panel/Margin/VBox/Title

var _image: Image
var _texture: ImageTexture
var _color: Color = PALETTE[1]
var _color_index := 1
var _brush := 2
var _erasing := false
var _drawing := false
var _last_pixel := Vector2i(-1, -1)
var _palette_buttons: Array[Button] = []


func _ready() -> void:
	add_to_group("label_canvas")
	_build_palette()
	brush_thin_button.pressed.connect(_set_brush.bind(2))
	brush_thick_button.pressed.connect(_set_brush.bind(3))
	eraser_button.pressed.connect(_toggle_eraser)
	clear_button.pressed.connect(_clear_canvas)
	save_button.pressed.connect(_save_label)
	cancel_button.pressed.connect(cancel)
	canvas.gui_input.connect(_on_canvas_input)
	title_label.text = "Этикетка «%s»" % DISPLAY_NAME
	super._ready()


func _open() -> void:
	_image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	_image.fill(BACKGROUND)
	_restore_active_label()
	_texture = ImageTexture.create_from_image(_image)
	canvas.texture = _texture
	_drawing = false
	_last_pixel = Vector2i(-1, -1)
	_set_brush(2)
	_refresh_status("Кисть 2 px · %s" % PALETTE_NAMES[1])


# ---------------------------------------------------------------------------
# Рисование
# ---------------------------------------------------------------------------

func _on_canvas_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		if button.pressed:
			_drawing = true
			_last_pixel = _pixel_at(button.position)
			_paint_dot(_last_pixel)
			_commit_stroke()
		else:
			_drawing = false
			_last_pixel = Vector2i(-1, -1)
	elif event is InputEventMouseMotion and _drawing:
		var motion := event as InputEventMouseMotion
		var pixel := _pixel_at(motion.position)
		if _last_pixel.x >= 0:
			_paint_line(_last_pixel, pixel)
		else:
			_paint_dot(pixel)
		_last_pixel = pixel
		_commit_stroke()


func _pixel_at(local_position: Vector2) -> Vector2i:
	var size_x := maxf(canvas.size.x, 1.0)
	var size_y := maxf(canvas.size.y, 1.0)
	var x := int(local_position.x / size_x * float(SIZE))
	var y := int(local_position.y / size_y * float(SIZE))
	return Vector2i(clampi(x, 0, SIZE - 1), clampi(y, 0, SIZE - 1))


func _paint_line(from: Vector2i, to: Vector2i) -> void:
	var span := maxi(absi(to.x - from.x), absi(to.y - from.y))
	if span <= 0:
		_paint_dot(to)
		return
	for step in range(span + 1):
		var t := float(step) / float(span)
		var x := int(round(lerpf(float(from.x), float(to.x), t)))
		var y := int(round(lerpf(float(from.y), float(to.y), t)))
		_paint_dot(Vector2i(x, y))


func _paint_dot(pixel: Vector2i) -> void:
	var color := Color(0, 0, 0, 0) if _erasing else _color
	var half := int(_brush / 2)
	for dy in range(-half, _brush - half):
		for dx in range(-half, _brush - half):
			_set_pixel(pixel.x + dx, pixel.y + dy, color)


func _set_pixel(x: int, y: int, color: Color) -> void:
	if x < 0 or y < 0 or x >= SIZE or y >= SIZE:
		return
	_image.set_pixel(x, y, color)


func _commit_stroke() -> void:
	if _texture != null:
		_texture.update(_image)


# ---------------------------------------------------------------------------
# Инструменты
# ---------------------------------------------------------------------------

func _build_palette() -> void:
	for index in range(PALETTE.size()):
		var button := Button.new()
		button.custom_minimum_size = Vector2(28, 28)
		button.tooltip_text = PALETTE_NAMES[index]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_select_color.bind(index))
		palette_grid.add_child(button)
		_palette_buttons.append(button)
	_refresh_palette()


func _select_color(index: int) -> void:
	_color_index = index
	_color = PALETTE[index]
	_erasing = false
	_refresh_palette()
	_refresh_tool_buttons()
	_refresh_status("Кисть %d px · %s" % [_brush, PALETTE_NAMES[index]])


func _refresh_palette() -> void:
	for index in range(_palette_buttons.size()):
		var button := _palette_buttons[index]
		var selected := not _erasing and PALETTE[index] == _color
		button.add_theme_stylebox_override("normal", _palette_style(PALETTE[index], selected))
		button.add_theme_stylebox_override("hover", _palette_style(PALETTE[index], selected))
		button.add_theme_stylebox_override("pressed", _palette_style(PALETTE[index], true))


func _palette_style(color: Color, selected: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	style.border_color = Color(1.0, 0.86, 0.55) if selected else Color(0.18, 0.16, 0.14, 0.6)
	style.set_border_width_all(3 if selected else 1)
	return style


func _set_brush(size_px: int) -> void:
	_brush = clampi(size_px, 2, 3)
	_refresh_tool_buttons()
	_refresh_status("Кисть %d px" % _brush)


func _toggle_eraser() -> void:
	_erasing = not _erasing
	_refresh_palette()
	_refresh_tool_buttons()
	_refresh_status("Ластик" if _erasing else "Кисть %d px · %s" % [_brush, PALETTE_NAMES[_color_index]])


func _refresh_tool_buttons() -> void:
	brush_thin_button.disabled = not _erasing and _brush == 2
	brush_thick_button.disabled = not _erasing and _brush == 3
	eraser_button.text = "Ластик: вкл" if _erasing else "Ластик"


func _clear_canvas() -> void:
	_image.fill(BACKGROUND)
	_commit_stroke()
	_refresh_status("Холст очищен")


func _refresh_status(text: String) -> void:
	status_label.text = text


# ---------------------------------------------------------------------------
# Сохранение
# ---------------------------------------------------------------------------

func _restore_active_label() -> void:
	var active := String(WorldState.active_label_id)
	if active.is_empty() or not LabelStore.exists(active):
		return
	var existing := LabelStore.load_image(active)
	if existing == null:
		return
	existing.convert(Image.FORMAT_RGBA8)
	# Старая этикетка другого размера: аккуратно вписываем в 128×128.
	if existing.get_width() != SIZE or existing.get_height() != SIZE:
		existing.resize(SIZE, SIZE, Image.INTERPOLATE_NEAREST)
	_image.blit_rect(existing, Rect2i(0, 0, SIZE, SIZE), Vector2i.ZERO)


func _new_label_id() -> String:
	var stamp := "%d_%d" % [
		int(Time.get_unix_time_from_system() * 1000.0),
		Time.get_ticks_msec() % 1000,
	]
	return Ids.make_label_id("classic_rye", stamp)


func _save_label() -> void:
	var label_id := _new_label_id()
	var path := LabelStore.save_label(label_id, _image)
	if path.is_empty():
		_refresh_status("Не удалось сохранить PNG")
		return

	var result: Dictionary = WorldState.apply_intent({
		"action": "register_label",
		"label_id": label_id,
		"path": path,
	})
	if not bool(result.get("ok", false)):
		_refresh_status("Мир не принял этикетку")
		return

	WorldState.active_label_id = label_id
	_refresh_status("Сохранено: %s" % path.get_file())
	EventBus.notification.emit("Этикетка наклеена")
	finish({"label_id": label_id, "path": path})
