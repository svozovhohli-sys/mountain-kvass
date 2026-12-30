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
	{"name": "Мост", "pos": Vector3(0.0, 0.0, -20.0), "color": BRIDGE_COLOR, "shape": "bar"},
	{"name": "Рынок", "pos": Vector3(-50.0, 0.0, -36.0), "color": MARKET_COLOR, "shape": "diamond"},
]

## Групповые узлы, которые проверяем на каждом обновлении.
const PICKUP_GROUP := "pickup_truck"
const FORAGE_GROUP := "forage"
const FORAGE_FLAG := "forage_lesson_done"

## --- Город (компактный центр Пскова) ---------------------------------------
## Игрок правее тоннеля (x >= 104) — миникарта переключается на план города:
## маленькая — радар вокруг игрока, [M] — весь город целиком.
const CITY_MIN_X := 104.0
const CITY_MINI_RANGE := 42.0
const CITY_BOUNDS := Rect2(120.0, 22.0, 214.0, 72.0)
const CITY_ROAD := Rect2(85.0, 56.0, 249.0, 6.0)
const CITY_PAVING: Array[Rect2] = [
	Rect2(120.0, 62.6, 214.0, 8.7), Rect2(185.5, 40.0, 24.5, 15.2),
	Rect2(185.5, 50.6, 96.5, 1.8), Rect2(236.5, 39.0, 1.8, 16.2),
	Rect2(122.0, 35.8, 80.0, 2.0), Rect2(301.5, 48.4, 32.5, 5.8),
	Rect2(266.0, 71.6, 68.0, 1.4),
]
const CITY_LAWNS: Array[Rect2] = [
	Rect2(120.5, 40.0, 22.3, 15.0), Rect2(168.0, 40.5, 17.5, 11.5),
	Rect2(202.0, 33.8, 30.0, 5.2), Rect2(266.0, 73.0, 68.0, 19.0),
	Rect2(210.0, 39.0, 72.0, 11.6), Rect2(210.0, 52.4, 72.0, 2.8),
]
const CITY_PARKING: Array[Rect2] = [
	Rect2(143.5, 45.5, 19.0, 10.0), Rect2(282.5, 45.5, 19.0, 10.0),
]
## 17 домов-прототипов: северный ряд (z 71.4..), южный ряд (z ..33.6), SE (z ..48.4).
const CITY_HOUSES: Array[Rect2] = [
	Rect2(122.0, 71.4, 12.6, 8.0), Rect2(137.6, 71.4, 15.0, 9.0),
	Rect2(155.6, 71.4, 15.0, 9.0), Rect2(174.0, 71.4, 11.4, 8.0),
	Rect2(188.6, 71.4, 10.2, 7.0), Rect2(201.8, 71.4, 11.0, 8.0),
	Rect2(216.0, 71.4, 12.0, 8.4),
	Rect2(122.0, 26.6, 10.0, 7.0), Rect2(135.0, 25.6, 12.0, 8.0),
	Rect2(150.0, 26.4, 11.0, 7.2), Rect2(164.2, 25.6, 12.0, 8.0),
	Rect2(179.2, 26.0, 11.0, 7.6), Rect2(235.0, 25.6, 12.0, 8.0),
	Rect2(250.0, 26.2, 10.5, 7.4), Rect2(263.5, 25.8, 10.0, 7.8),
	Rect2(304.5, 40.0, 11.0, 8.4), Rect2(318.1, 40.4, 10.5, 8.0),
]
const CITY_LANDMARKS := [
	{"r": Rect2(121.5, 42.0, 15.0, 10.4), "name": "Поганкины палаты",
		"color": Color(0.93, 0.91, 0.86), "lx": 121.5, "ly": 53.6},
	{"r": Rect2(171.2, 43.1, 10.0, 7.3), "name": "ц. Василия на Горке",
		"color": Color(0.95, 0.94, 0.90), "lx": 167.2, "ly": 53.2},
	{"r": Rect2(243.0, 40.0, 14.0, 7.4), "name": "Двор Постникова",
		"color": Color(0.90, 0.62, 0.42), "lx": 243.5, "ly": 49.2},
	{"r": Rect2(202.0, 24.4, 30.0, 10.0), "name": "ПСКОВГУ",
		"color": Color(0.96, 0.95, 0.92), "lx": 204.2, "ly": 30.0},
	{"r": Rect2(232.0, 71.3, 30.0, 6.9), "name": "ДОМ СОВЕТОВ",
		"color": Color(0.90, 0.78, 0.42), "lx": 236.0, "ly": 75.6},
	{"r": Rect2(195.4, 50.4, 2.2, 2.2), "name": "пам. Ольге",
		"color": Color(0.62, 0.50, 0.34), "lx": 199.2, "ly": 49.2},
]
const CITY_SHOPS := [
	{"p": Vector2(146.0, 66.5), "name": "Лавка города", "lx": 149.8, "ly": 64.3},
	{"p": Vector2(292.0, 66.5), "name": "Магазин товаров", "lx": 296.5, "ly": 64.3},
]
const CITY_FAIR := Vector2(195.5, 45.6)

const CITY_GROUND_COLOR := Color(0.27, 0.35, 0.23)
const CITY_LAWN_COLOR := Color(0.34, 0.48, 0.28)
const CITY_PAVE_COLOR := Color(0.60, 0.56, 0.46)
const CITY_ROAD_COLOR := Color(0.34, 0.33, 0.31)
const CITY_HOUSE_COLOR := Color(0.72, 0.56, 0.44)
const CITY_PARKING_COLOR := Color(0.40, 0.42, 0.44)
const CITY_SHOP_COLOR := Color(0.92, 0.64, 0.28)
const CITY_FAIR_COLOR := Color(0.90, 0.42, 0.38)
const CITY_TEXT_DARK := Color(0.12, 0.10, 0.08)

var _expanded := false
var _last_city := false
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
	if _last_city:
		var city_lines := [
			"[M] / Esc — закрыть карту",
			"Стрелка жёлтая — вы; синий квадрат — пикап",
			"Светлые блоки: Поганкины палаты, церковь, Двор Постникова, ПсковГУ",
			"Жёлтый блок — Дом Советов; оранжевые — лавка и магазин",
			"Серое — парковки, тёмная лента — Октябрьский проспект",
		]
		return "\n".join(city_lines)
	var lines := [
		"[M] / Esc — закрыть карту",
		"Стрелка жёлтая — вы (по взгляду)",
		"Квадрат: дом, сарай, огород, пикап (синий)",
		"Ромб: рынок   Полоска: мост",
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
	var city_now := _in_city()
	if city_now != _last_city:
		_last_city = city_now
		if _legend_label != null:
			_legend_label.text = _legend_text()


## Город (центр Пскова): игрок за тоннелем, правее долины.
func _in_city() -> bool:
	return _has_player and _player_pos.x >= CITY_MIN_X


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
	draw_rect(rect, BG_COLOR, true)
	draw_rect(rect, BORDER_COLOR, false, 2.0)
	var inner := rect.grow(-4.0)
	if _last_city:
		_draw_city(inner)
		_layout_compass(rect)
		return

	var range_m := BIG_RANGE if _expanded else MINI_RANGE
	var scale_px := minf(inner.size.x, inner.size.y) * 0.5 / range_m
	var center := inner.get_center()

	# Сетка.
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

	# Хутор (открывается с Акта III): метка на плане долины.
	if bool(WorldState.quest_flags.get("act3_done", false)):
		var hp := _to_screen(Vector3(47.0, 0.0, 30.0), anchor, center, scale_px)
		var hsp := _clamp_marker(hp, limit, 6.0)
		_draw_marker(hsp, "diamond", Color(0.95, 0.78, 0.36), 6.0)
		if _expanded and limit.has_point(hp):
			draw_string(ThemeDB.fallback_font, hsp + Vector2(8, 4), "Хутор",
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


# ---------------------------------------------------------------------------
# Город (компактный центр Пскова): радар в мини-режиме и план целиком по [M]
# ---------------------------------------------------------------------------

func _draw_city(inner: Rect2) -> void:
	if _expanded:
		# План всего города: по X и Z свой масштаб (как на схеме docs/city_map.png),
		# чтобы узкая полоса 214×72 м читалась и подписи не слипались.
		# Сверху оставляем место легенде [M], чтобы она не накрывала план.
		var top := 108.0
		var map_rect := Rect2(inner.position.x, inner.position.y + top,
			inner.size.x, inner.size.y - top)
		var sc := Vector2((map_rect.size.x - 28.0) / CITY_BOUNDS.size.x,
			(map_rect.size.y - 28.0) / CITY_BOUNDS.size.y)
		_draw_city_plan(map_rect.get_center(), CITY_BOUNDS.get_center(), sc, true, inner)
	else:
		var sc2 := minf(inner.size.x, inner.size.y) * 0.5 / CITY_MINI_RANGE
		_draw_city_plan(inner.get_center(), Vector2(_player_pos.x, _player_pos.z),
			Vector2(sc2, sc2), false, inner)


func _city_w2s(x: float, z: float, org: Vector2, org_w: Vector2, sc: Vector2) -> Vector2:
	return org + Vector2((x - org_w.x) * sc.x, (z - org_w.y) * sc.y)


func _city_rect_s(world_rect: Rect2, org: Vector2, org_w: Vector2, sc: Vector2) -> Rect2:
	return Rect2(_city_w2s(world_rect.position.x, world_rect.position.y, org, org_w, sc),
		Vector2(world_rect.size.x * sc.x, world_rect.size.y * sc.y))


func _draw_city_label(text: String, pos: Vector2, font_size: int = 10,
		color: Color = Color(1.0, 0.96, 0.86)) -> void:
	draw_string_outline(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		font_size, 3, Color(0.04, 0.04, 0.03, 0.9))
	draw_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _city_fill(world_rect: Rect2, color: Color, org: Vector2, org_w: Vector2, sc: Vector2,
		clip: Rect2) -> void:
	var r := _city_rect_s(world_rect, org, org_w, sc)
	if not clip.intersects(r):
		return
	var c := r.intersection(clip)
	if c.size.x > 0.2 and c.size.y > 0.2:
		draw_rect(c, color, true)


func _draw_city_plan(org: Vector2, org_w: Vector2, sc: Vector2, labels: bool, inner: Rect2) -> void:
	# Земля, газоны, мощение, проспект с осевой линией (всё обрезается по рамке).
	_city_fill(CITY_BOUNDS, CITY_GROUND_COLOR, org, org_w, sc, inner)
	for r in CITY_LAWNS:
		_city_fill(r, CITY_LAWN_COLOR, org, org_w, sc, inner)
	for r in CITY_PAVING:
		_city_fill(r, CITY_PAVE_COLOR, org, org_w, sc, inner)
	_city_fill(CITY_ROAD, CITY_ROAD_COLOR, org, org_w, sc, inner)
	var half_m := (inner.size.x * 0.5 - 4.0) / sc.x
	var lx0 := clampf(org_w.x - half_m, 122.0, 332.0)
	var lx1 := clampf(org_w.x + half_m, 122.0, 332.0)
	if lx1 > lx0:
		draw_line(_city_w2s(lx0, 59.0, org, org_w, sc), _city_w2s(lx1, 59.0, org, org_w, sc),
			Color(0.92, 0.88, 0.75, 0.5), 1.5)
	# Парковки.
	for r in CITY_PARKING:
		_city_fill(r, CITY_PARKING_COLOR, org, org_w, sc, inner)
		var pr := _city_rect_s(r, org, org_w, sc)
		if labels:
			_draw_city_label("P", pr.position + Vector2(pr.size.x * 0.5 - 4.0, pr.size.y * 0.5 + 6.0), 13)
	# Дома-прототипы.
	var house_edge := Color(0.07, 0.06, 0.05, 0.75)
	for r in CITY_HOUSES:
		var hr := _city_rect_s(r, org, org_w, sc)
		if not inner.intersects(hr):
			continue
		draw_rect(hr.intersection(inner), CITY_HOUSE_COLOR, true)
		draw_rect(hr, house_edge, false, 1.0)
	# Псковские ориентиры и памятник.
	for raw in CITY_LANDMARKS:
		var lm: Dictionary = raw
		_city_fill(lm["r"], lm["color"], org, org_w, sc, inner)
		var lr := _city_rect_s(lm["r"], org, org_w, sc)
		if inner.intersects(lr):
			draw_rect(lr, Color(0.08, 0.07, 0.06, 0.85), false, 1.0)
		if labels:
			_draw_city_label(String(lm["name"]),
				_city_w2s(float(lm["lx"]), float(lm["ly"]), org, org_w, sc), 10)
	# Ярмарка (ромб) и лавка/магазин (оранжевые квадраты).
	var fair_p := _city_w2s(CITY_FAIR.x, CITY_FAIR.y, org, org_w, sc)
	if inner.grow(8.0).has_point(fair_p):
		_draw_marker(fair_p, "diamond", CITY_FAIR_COLOR, 7.0 if labels else 5.0)
	if labels:
		_draw_city_label("Ярмарка", _city_w2s(186.6, 45.4, org, org_w, sc), 10)
	for raw in CITY_SHOPS:
		var shop: Dictionary = raw
		var sp := _city_w2s((shop["p"] as Vector2).x, (shop["p"] as Vector2).y, org, org_w, sc)
		var sr := 7.0 if labels else 5.0
		if inner.grow(sr + 2.0).has_point(sp):
			draw_rect(Rect2(sp - Vector2(sr, sr), Vector2(sr, sr) * 2.0), CITY_SHOP_COLOR, true)
			draw_rect(Rect2(sp - Vector2(sr, sr), Vector2(sr, sr) * 2.0), Color(0.1, 0.08, 0.05), false, 1.0)
		if labels:
			_draw_city_label(String(shop["name"]),
				_city_w2s(float(shop["lx"]), float(shop["ly"]), org, org_w, sc), 10)
	# Подписи улиц и парка.
	if labels:
		_draw_city_label("ОКТЯБРЬСКИЙ ПРОСПЕКТ",
			_city_w2s(157.0, 59.85, org, org_w, sc), 12, Color(0.95, 0.91, 0.80))
		_draw_city_label("улица Ленина (пешеходная)",
			_city_w2s(123.5, 69.75, org, org_w, sc), 10)
		_draw_city_label("Детский парк",
			_city_w2s(211.5, 44.0, org, org_w, sc), 11)
		_draw_city_label("сквер у Дома Советов",
			_city_w2s(286.0, 87.0, org, org_w, sc), 10)
	# Пикап и игрок (в пределах рамки); пикап — только если он тоже в городе.
	var limit := inner.grow(-MARKER_INSET)
	if _has_pickup and _pickup_pos.x >= CITY_MIN_X:
		var pk := _city_w2s(_pickup_pos.x, _pickup_pos.z, org, org_w, sc)
		_draw_marker(_clamp_marker(pk, limit, 5.0), "square", PICKUP_COLOR, 5.0)
	if _has_player:
		var pp := _city_w2s(_player_pos.x, _player_pos.z, org, org_w, sc)
		_draw_player(_clamp_marker(pp, limit, PLAYER_INSET), _player_yaw)
