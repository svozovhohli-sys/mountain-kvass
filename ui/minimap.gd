extends Control
## Миникарта долины: маленькая в углу (156×156) и увеличенная по клавише [M].
##
## Рисуется через _draw() по статичным точкам и живым узлам (игрок, пикап, лес).
## Мир: X → вправо, Z → вниз (как на плане: север сверху). Вид только читает
## состояние и не занимает ввод, кроме увеличенного режима, который закрывается
## по [M] или Esc. Пауза и открытые окна (ui_overlay) имеют приоритет.

const MINI_SIZE := Vector2(156, 156)
const BIG_SIZE := Vector2(620, 620)
const MARGIN := 18.0
## Радиус видимой области мира (м) от центра карты до края в маленьком режиме.
const MINI_RANGE := 36.0
const BIG_RANGE := 70.0
const MAP_CENTER := Vector2(0.0, 0.0)
const REFRESH_INTERVAL := 0.1
const PICKUP_REACH := 8.0
## Отступ от рамки: маркеры режутся/прижимаются внутрь, чтобы не «уезжали» на экран.
const MARKER_INSET := 5.0
## Вылет стрелки игрока за её центр (см. _draw_player) — тоже держим внутри рамки.
const PLAYER_INSET := 10.0

const PLAYER_COLOR := Color(1.0, 0.95, 0.7)
const PICKUP_COLOR := Color(0.55, 0.78, 1.0)
const HOUSE_COLOR := Color(0.95, 0.55, 0.45)
const SHED_COLOR := Color(0.75, 0.6, 0.4)
const GARDEN_COLOR := Color(0.5, 0.8, 0.45)
const SHOP_COLOR := Color(1.0, 0.82, 0.35)
const BRIDGE_COLOR := Color(0.7, 0.7, 0.75)
const MARKET_COLOR := Color(0.9, 0.5, 0.9)
const FORAGE_COLOR := Color(0.4, 0.9, 0.6)
const BG_COLOR := Color(0.07, 0.09, 0.08, 0.82)
const BORDER_COLOR := Color(0.9, 0.85, 0.7, 0.85)
const DIM_COLOR := Color(0.03, 0.04, 0.04, 0.6)

## Статичные точки: позиции из valley_builder / valley / quest_guide / remote_market.
const POINTS := [
	{"name": "Дом Степана", "pos": Vector3(24.0, 0.0, 12.0), "color": HOUSE_COLOR, "shape": "square"},
	{"name": "Сарай", "pos": Vector3(11.0, 0.0, -12.0), "color": SHED_COLOR, "shape": "square"},
	{"name": "Огород", "pos": Vector3(-7.0, 0.0, -2.4), "color": GARDEN_COLOR, "shape": "square"},
	{"name": "Лавка", "pos": Vector3(55.0, 0.0, 54.5), "color": SHOP_COLOR, "shape": "diamond"},
	{"name": "Мост", "pos": Vector3(0.0, 0.0, -20.0), "color": BRIDGE_COLOR, "shape": "bar"},
	{"name": "Рынок", "pos": Vector3(-50.0, 0.0, -36.0), "color": MARKET_COLOR, "shape": "diamond"},
]

## Групповые узлы, которые проверяем на каждом обновлении.
const PICKUP_GROUP := "pickup_truck"
const FORAGE_GROUP := "forage"
const FORAGE_FLAG := "forage_lesson_done"

var _expanded := false
var _refresh_timer := 0.0
var _player_pos := Vector3.ZERO
var _player_yaw := 0.0
var _has_player := false
var _pickup_pos := Vector3.ZERO
var _has_pickup := false
var _forage_points: Array[Vector3] = []
var _legend_label: Label = null
var _heading_labels: Array[Label] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Дочерние подписи (компас, легенда) не должны выползать за рамку карты.
	clip_contents = true
	_apply_size()
	_build_compass()
	visible = true
	_refresh_data()


func _process(delta: float) -> void:
	_refresh_timer -= delta
	if _refresh_timer <= 0.0:
		_refresh_timer = REFRESH_INTERVAL
		_refresh_data()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or not is_visible_in_tree():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_M:
		toggle_expanded()
		get_viewport().set_input_as_handled()
	elif _expanded and (key.is_action_pressed("ui_cancel") or key.is_action_pressed("pause_menu")):
		# Esc закрывает карту, а не открывает паузу поверх неё.
		toggle_expanded()
		get_viewport().set_input_as_handled()


## Переключить режим; в увеличенном режиме открыт оверлей — не открываем.
func toggle_expanded() -> void:
	if not _expanded and MinigameBase.any_overlay_open(get_tree()):
		return
	_expanded = not _expanded
	_apply_size()
	if _legend_label != null:
		_legend_label.visible = _expanded
	for label in _heading_labels:
		label.visible = _expanded
	queue_redraw()


func is_expanded() -> bool:
	return _expanded


func _apply_size() -> void:
	if _expanded:
		set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		custom_minimum_size = BIG_SIZE
		offset_left = -BIG_SIZE.x * 0.5
		offset_right = BIG_SIZE.x * 0.5
		offset_top = -BIG_SIZE.y * 0.5
		offset_bottom = BIG_SIZE.y * 0.5
		mouse_filter = Control.MOUSE_FILTER_STOP
	else:
		set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		custom_minimum_size = MINI_SIZE
		offset_left = -MINI_SIZE.x - MARGIN
		offset_right = -MARGIN
		offset_top = -MINI_SIZE.y - MARGIN
		offset_bottom = -MARGIN
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = custom_minimum_size


func _build_compass() -> void:
	var labels := {
		"N": Vector2(0.5, 0.0),
		"S": Vector2(0.5, 1.0),
		"W": Vector2(0.0, 0.5),
		"E": Vector2(1.0, 0.5),
	}
	for letter in labels:
		var label := Label.new()
		label.text = String(letter)
		label.add_theme_font_size_override("font_size", 14)
		label.add_theme_color_override("font_color", Color(1, 0.95, 0.8))
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		label.add_theme_constant_override("outline_size", 4)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.visible = false
		add_child(label)
		_heading_labels.append(label)
	# Вертикальная раскладка: подписи ставятся в _draw по текущему размеру.

	_legend_label = Label.new()
	_legend_label.add_theme_font_size_override("font_size", 13)
	_legend_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.85))
	_legend_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_legend_label.add_theme_constant_override("outline_size", 3)
	_legend_label.text = _legend_text()
	_legend_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_legend_label.visible = false
	add_child(_legend_label)


func _legend_text() -> String:
	var lines := [
		"[M] / Esc — закрыть карту",
		"Стрелка жёлтая — вы (по взгляду)",
		"Квадрат: дом, сарай, огород, пикап (синий)",
		"Ромб: лавка, рынок   Полоска: мост",
		"Точки зелёные: лесные дары",
	]
	return "\n".join(lines)


func _refresh_data() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	_has_player = player != null
	if player != null:
		_player_pos = player.global_position
		_player_yaw = player.global_rotation.y

	var truck := get_tree().get_first_node_in_group(PICKUP_GROUP) as Node3D
	_has_pickup = false
	if truck != null and _truck_on_map(truck):
		_pickup_pos = truck.global_position
		_has_pickup = true

	_forage_points.clear()
	if WorldState.quest_flags.get(FORAGE_FLAG, false):
		for node in get_tree().get_nodes_in_group(FORAGE_GROUP):
			if node is Node3D and is_instance_valid(node) and (node as Node3D).is_inside_tree():
				_forage_points.append((node as Node3D).global_position)


## Пикап попадает на карту, только когда он реально виден в мире и открыт игроку
## (ключи после Игната). Скрытый/запертый пикап на миникарте не показываем.
func _truck_on_map(truck: Node) -> bool:
	if not truck.is_visible_in_tree():
		return false
	if truck.has_method("has_keys") and not bool(truck.call("has_keys")):
		return false
	return true


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var range_m := BIG_RANGE if _expanded else MINI_RANGE
	draw_rect(rect, BG_COLOR, true)

	var inner := rect.grow(-4.0)
	var scale_px := minf(inner.size.x, inner.size.y) * 0.5 / range_m
	var center := inner.get_center()

	# Сетка и рамка.
	draw_rect(rect, BORDER_COLOR, false, 2.0)
	draw_line(Vector2(center.x, inner.position.y), Vector2(center.x, inner.end.y), Color(1, 1, 1, 0.08), 1.0)
	draw_line(Vector2(inner.position.x, center.y), Vector2(inner.end.x, center.y), Color(1, 1, 1, 0.08), 1.0)

	# Точка мира → экран; центр карты — MAP_CENTER, относительно игрока в мини-режиме.
	var anchor := _center_world()
	# Границы, внутри которых обязаны оставаться маркеры (рамка минус отступ).
	var limit := rect.grow(-MARKER_INSET)
	for p in POINTS:
		var raw := _to_screen(p["pos"], anchor, center, scale_px)
		var r := 6.0 if _expanded else 5.0
		var sp := _clamp_marker(raw, limit, r)
		_draw_marker(sp, p["shape"], p["color"], r)
		if _expanded and limit.has_point(raw):
			var label_text := String(p["name"])
			draw_string(ThemeDB.fallback_font, sp + Vector2(8, 4), label_text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.96, 0.85))

	for fp in _forage_points:
		_draw_marker(_clamp_marker(_to_screen(fp, anchor, center, scale_px), limit, 3.5),
			"circle", FORAGE_COLOR, 3.5)

	if _has_pickup:
		_draw_marker(_clamp_marker(_to_screen(_pickup_pos, anchor, center, scale_px), limit, 5.0),
			"square", PICKUP_COLOR, 5.0)

	if _has_player:
		var pp := _clamp_marker(_to_screen(_player_pos, anchor, center, scale_px), limit, PLAYER_INSET)
		_draw_player(pp, _player_yaw)

	_layout_compass(rect)


## Центр карты: в мини-режиме игрок в центре, в большом — MAP_CENTER долины.
func _center_world() -> Vector3:
	if _expanded:
		return Vector3(MAP_CENTER.x, 0.0, MAP_CENTER.y)
	if _has_player:
		return _player_pos
	return Vector3(MAP_CENTER.x, 0.0, MAP_CENTER.y)


func _to_screen(world: Vector3, anchor: Vector3, center: Vector2, scale_px: float) -> Vector2:
	var dx := world.x - anchor.x
	var dz := world.z - anchor.z
	return center + Vector2(dx, dz) * scale_px


## Прижать маркер радиуса r внутрь рамки карты: далёкие объекты встают к краю,
## а не рисуются поверх остального экрана (баг «квадратики за рамкой»).
func _clamp_marker(pos: Vector2, limit: Rect2, r: float) -> Vector2:
	var box := limit.grow(-r)
	return Vector2(
		clampf(pos.x, box.position.x, box.end.x),
		clampf(pos.y, box.position.y, box.end.y)
	)


func _draw_marker(pos: Vector2, shape: String, color: Color, r: float) -> void:
	match shape:
		"square":
			draw_rect(Rect2(pos - Vector2(r, r), Vector2(r, r) * 2.0), color, true)
		"diamond":
			var pts := PackedVector2Array([
				pos + Vector2(0, -r), pos + Vector2(r, 0),
				pos + Vector2(0, r), pos + Vector2(-r, 0),
			])
			draw_colored_polygon(pts, color)
		"bar":
			draw_rect(Rect2(pos - Vector2(r * 1.6, r * 0.4), Vector2(r * 3.2, r * 0.8)), color, true)
		_:
			draw_circle(pos, r, color)


func _draw_player(pos: Vector2, yaw: float) -> void:
	# Игрок смотрит по -Z в локальных координатах: на карте это «вверх».
	var dir := Vector2(-sin(yaw), -cos(yaw))
	var side := Vector2(-dir.y, dir.x)
	var tip := pos + dir * 9.0
	var left := pos - dir * 5.0 + side * 5.0
	var right := pos - dir * 5.0 - side * 5.0
	draw_colored_polygon(PackedVector2Array([tip, left, right]), PLAYER_COLOR)
	draw_circle(pos, 2.0, Color(0.1, 0.1, 0.1))


func _layout_compass(rect: Rect2) -> void:
	var inset := 4.0
	var positions := [
		Vector2(rect.size.x * 0.5 - 6, inset),
		Vector2(rect.size.x * 0.5 - 6, rect.size.y - 20),
		Vector2(inset, rect.size.y * 0.5 - 10),
		Vector2(rect.size.x - 14, rect.size.y * 0.5 - 10),
	]
	for i in range(_heading_labels.size()):
		_heading_labels[i].position = positions[i]
	if _legend_label != null:
		_legend_label.position = Vector2(10, 10)
		_legend_label.size = Vector2(rect.size.x - 20, 0)
