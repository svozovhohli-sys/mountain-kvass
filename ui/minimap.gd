extends Control
## Миникарта: маленькая в углу (156×156) и увеличенная по клавише [M].
##
## Три карты-плана: долина (с хутором и лесом), лесопилка и город Псков.
## В мини-режиме — радар вокруг игрока, в увеличенном — вся локация целиком с
## подписями. Рисуется через _draw() по статичным областям мира и живым узлам
## (игрок, пикап, лесные дары). Мир: X → вправо, Z → вниз (север сверху).
## Вид только читает состояние и не занимает ввод, кроме [M]/Esc в увеличенном
## режиме; пауза и открытые окна (ui_overlay) имеют приоритет.

const MINI_SIZE := Vector2(156, 156)
const BIG_SIZE := Vector2(620, 620)
const MARGIN := 18.0
## Радиус радара в мини-режиме (м) от игрока до края карты.
const MINI_RANGE := 42.0
const REFRESH_INTERVAL := 0.1
## Отступ от рамки: маркеры режутся/прижимаются внутрь, чтобы не «уезжали» на экран.
const MARKER_INSET := 5.0
## Вылет стрелки игрока за её центр (см. _draw_player) — тоже держим внутри рамки.
const PLAYER_INSET := 10.0
## Высота шапки развёрнутой карты под легенду ([M]).
const PLAN_TOP := 108.0

enum Area { VALLEY, CITY, SAWMILL }

## Игрок правее тоннеля — город; левее западного тоннеля — лесопилка.
const CITY_MIN_X := 104.0
const SAWMILL_MAX_X := -84.0

const PLAYER_COLOR := Color(1.0, 0.95, 0.7)
const PICKUP_COLOR := Color(0.55, 0.78, 1.0)
const FORAGE_COLOR := Color(0.4, 0.9, 0.6)
## Маркеры станков: оранжевая точка — идёт 3D-процесс, красный ромб — сломан.
const ACTIVE_PROCESS_COLOR := Color(1.0, 0.68, 0.24)
const BROKEN_STATION_COLOR := Color(0.95, 0.30, 0.22)
const STATION_GROUP := "station_interactable"
const BG_COLOR := Color(0.075, 0.062, 0.05, 0.86)
const BORDER_COLOR := Color(0.62, 0.44, 0.24, 0.85)
const KvassThemeScript := preload("res://ui/kvass_theme.gd")

# --- Палитра планов (общая для долины, лесопилки и города) -----------------
const PLAN_GROUND := Color(0.27, 0.35, 0.23)
const PLAN_GRASS := Color(0.34, 0.48, 0.28)
const PLAN_FOREST := Color(0.15, 0.25, 0.16)
const PLAN_PAVE := Color(0.60, 0.56, 0.46)
const PLAN_ROAD := Color(0.42, 0.37, 0.30)
const PLAN_STREAM := Color(0.32, 0.55, 0.72)
const PLAN_STREAM_HI := Color(0.55, 0.76, 0.88)
const PLAN_PATH := Color(0.66, 0.57, 0.42)
const PLAN_HOUSE := Color(0.72, 0.45, 0.36)
const PLAN_PORCH := Color(0.60, 0.50, 0.38)
const PLAN_SHED := Color(0.58, 0.45, 0.30)
const PLAN_WORKSHOP := Color(0.52, 0.44, 0.33)
const PLAN_STEPAN_HOUSE := Color(0.64, 0.40, 0.31)
const PLAN_FENCE := Color(0.72, 0.62, 0.44)
const PLAN_SOIL := Color(0.36, 0.28, 0.20)
const PLAN_CROP := Color(0.52, 0.70, 0.34)
const PLAN_TUNNEL := Color(0.10, 0.10, 0.11)
const PLAN_BRIDGE := Color(0.78, 0.68, 0.50)
const PLAN_WELL := Color(0.55, 0.76, 0.88)
const PLAN_WHEEL := Color(0.48, 0.35, 0.22)
const PLAN_CAMPFIRE := Color(0.96, 0.62, 0.25)
const PLAN_HUTOR_HOUSE := Color(0.55, 0.39, 0.27)
const PLAN_HIVE := Color(0.94, 0.74, 0.30)
const PLAN_HUTOR_STATION := Color(0.74, 0.62, 0.46)
const PLAN_WOOD := Color(0.74, 0.58, 0.36)
const PLAN_VAN := Color(0.50, 0.58, 0.52)
const PLAN_GREENHOUSE := Color(0.62, 0.82, 0.74)
const PLAN_ENGINE := Color(0.60, 0.62, 0.66)
const PLAN_EDGE := Color(0.08, 0.07, 0.06, 0.85)
const PLAN_TEXT := Color(1.0, 0.96, 0.86)

## --- Долина ----------------------------------------------------------------
const VALLEY_BOUNDS := Rect2(-72.0, -58.0, 144.0, 130.0)
const VALLEY_ROAD := Rect2(-70.0, 56.0, 140.0, 6.0)
const VALLEY_STREAM_RECT := Rect2(-46.0, -22.4, 92.0, 4.8)
const VALLEY_BRIDGE_RECT := Rect2(-1.3, -22.7, 2.6, 5.4)
const VALLEY_HOUSE_RECT := Rect2(-4.0, -3.5, 8.0, 7.0)
const VALLEY_PORCH_RECT := Rect2(-4.3, 3.5, 8.6, 3.0)
const VALLEY_SHED_RECT := Rect2(8.0, -14.5, 6.0, 5.0)
const VALLEY_GARDEN_FENCE := Rect2(-14.0, -4.6, 8.6, 9.2)
const VALLEY_GARDEN_PATH := Rect2(-13.3, -0.5, 7.4, 1.0)
const VALLEY_PLOTS: Array[Rect2] = [
	Rect2(-13.3, -3.2, 2.2, 1.6), Rect2(-13.3, 1.6, 2.2, 1.6),
	Rect2(-10.7, -3.2, 2.2, 1.6), Rect2(-10.7, 1.6, 2.2, 1.6),
	Rect2(-8.1, -3.2, 2.2, 1.6), Rect2(-8.1, 1.6, 2.2, 1.6),
]
const STEPAN_HOUSE_RECT := Rect2(20.5, 9.0, 7.0, 6.0)
const STEPAN_WORKSHOP_RECT := Rect2(12.2, 20.8, 12.6, 5.4)
const VALLEY_WELL_POS := Vector2(-6.4, 5.65)
const VALLEY_WHEEL_POS := Vector2(-4.2, -21.0)
const VALLEY_HARVESTER_POS := Vector2(-15.2, 0.0)
const CAMP_CENTER := Vector2(0.0, -32.0)
## Тропинки долины (PATH_SEGMENTS в valley_builder) + просёлок к дороге.
const VALLEY_PATHS: Array = [
	[Vector2(0.0, 8.4), Vector2(0.0, 15.4), Vector2(0.6, 18.9)],
	[Vector2(-1.2, 8.2), Vector2(-7.5, -0.2)],
	[Vector2(2.0, 8.2), Vector2(11.4, -9.7)],
	[Vector2(0.6, 18.9), Vector2(11.9, 23.5)],
	[Vector2(7.2, -1.7), Vector2(0.0, -17.2)],
	[Vector2(0.0, 15.4), Vector2(12.0, 29.0), Vector2(36.5, 27.5)],
	[Vector2(36.5, 27.5), Vector2(34.3, 30.0), Vector2(35.9, 51.8)],
	[Vector2(0.0, 15.4), Vector2(8.9, 55.5)],
	[Vector2(33.5, 53.0), Vector2(8.9, 55.5)],
]
## Хутор (открывается с Акта III): забор, изба, пасека, 11 точек.
const HUTOR_RECT := Rect2(36.5, 20.0, 21.5, 20.0)
const HUTOR_HOUSE_RECT := Rect2(49.1, 34.15, 4.8, 3.7)
const HUTOR_HIVES: Array[Vector2] = [
	Vector2(40.8, 34.4), Vector2(42.4, 36.6), Vector2(45.2, 36.2), Vector2(46.8, 34.6),
]
const HUTOR_PATH: Array = [Vector2(0.0, 27.5), Vector2(36.5, 27.5)]
const HUTOR_STATIONS: Array[Vector2] = [
	Vector2(38.8, 24.2), Vector2(42.8, 24.4), Vector2(46.8, 23.6),
	Vector2(50.8, 24.4), Vector2(54.8, 24.4), Vector2(54.8, 21.2),
	Vector2(39.0, 29.6), Vector2(43.0, 29.4), Vector2(47.0, 29.6),
	Vector2(51.0, 29.4), Vector2(55.0, 29.6),
]

## --- Лесопилка (за западным тоннелем) --------------------------------------
const SAWMILL_BOUNDS := Rect2(-236.0, 36.0, 126.0, 56.0)
const SAWMILL_ROAD := Rect2(-192.0, 56.0, 84.0, 6.0)
const SAWMILL_SHED_RECT := Rect2(-205.6, 51.0, 12.0, 14.0)
const SAWMILL_STACK_RECT := Rect2(-199.6, 61.7, 2.6, 2.6)
const SAWMILL_BLOCK_RECT := Rect2(-142.4, 56.4, 4.6, 5.2)
const SAWMILL_GREENHOUSE_RECT := Rect2(-175.5, 49.3, 8.0, 2.6)
const SAWMILL_MACHINE_POS := Vector2(-193.8, 59.0)
const SAWMILL_ENGINE_POS := Vector2(-188.5, 55.0)
const SAWMILL_VAN_POS := Vector2(-168.0, 69.0)
const SAWMILL_VAN_HALF := Vector2(2.4, 1.1)
const SAWMILL_VAN_YAW_DEG := 28.0

## --- Город (компактный центр Пскова) ---------------------------------------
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

## Групповые узлы, которые проверяем на каждом обновлении.
const PICKUP_GROUP := "pickup_truck"
const FORAGE_GROUP := "forage"
const FORAGE_FLAG := "forage_lesson_done"

var _expanded := false
var _area: int = Area.VALLEY
var _refresh_timer := 0.0
var _player_pos := Vector3.ZERO
var _player_yaw := 0.0
var _has_player := false
var _pickup_pos := Vector3.ZERO
var _has_pickup := false
var _forage_points: Array[Vector3] = []
## [{pos: Vector2(x,z), kind: "active"/"broken"}] — станки с процессом/поломкой.
var _station_markers: Array = []
var _drawn_markers := ""
var _legend_label: Label = null
var _heading_labels: Array[Label] = []
## Перерисовка только по изменениям: план в мини-режиме — это десятки 2D-вызовов
## за кадр, в покое они не нужны (10 Гц при движении, 0 — стоя).
var _dirty := true
var _drawn_pos := Vector3(9999.0, 0.0, 0.0)
var _drawn_yaw := 999.0
var _drawn_pickup := Vector3(9999.0, 0.0, 0.0)
var _drawn_forage := -1


func _ready() -> void:
	add_to_group("minimap")
	if theme == null:
		theme = KvassThemeScript.get_theme()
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
		if _has_player and (_drawn_pos.distance_squared_to(_player_pos) > 0.0004 \
				or absf(wrapf(_player_yaw - _drawn_yaw, -PI, PI)) > 0.002):
			_dirty = true
		if _has_pickup != (_drawn_pickup.x < 9000.0) \
				or (_has_pickup and _drawn_pickup.distance_squared_to(_pickup_pos) > 0.01):
			_dirty = true
		if _forage_points.size() != _drawn_forage:
			_dirty = true
		var marker_sig := _marker_signature()
		if marker_sig != _drawn_markers:
			_drawn_markers = marker_sig
			_dirty = true
	if _dirty:
		_dirty = false
		_drawn_pos = _player_pos
		_drawn_yaw = _player_yaw
		_drawn_pickup = _pickup_pos if _has_pickup else Vector3(9999.0, 0.0, 0.0)
		_drawn_forage = _forage_points.size()
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or not is_visible_in_tree():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	# physical_keycode — чтобы [M] работала и на русской раскладке (ь).
	if key.physical_keycode == KEY_M or key.keycode == KEY_M:
		toggle_expanded()
		get_viewport().set_input_as_handled()
	elif _expanded and (key.is_action_pressed("ui_cancel") or key.is_action_pressed("pause_menu")):
		# Esc закрывает карту, а не открывает паузу поверх неё.
		toggle_expanded()
		get_viewport().set_input_as_handled()


## Переключить режим; в увеличенном режиме открыт оверлей — не открываем.
func toggle_expanded() -> void:
	# 3D-процесс у станка — не 2D-окно: карту можно открыть, маркер процесса виден.
	if not _expanded and MinigameBase.any_overlay_open(get_tree()) and Minigame3DBase.active() == null:
		return
	_expanded = not _expanded
	_apply_size()
	if _legend_label != null:
		_legend_label.visible = _expanded
		_legend_label.text = _legend_text()
	for label in _heading_labels:
		label.visible = _expanded
	queue_redraw()


## Свернуть карту (PauseMenu зовёт перед открытием паузы, чтобы карта не висела
## под меню и не ела клики).
func collapse() -> void:
	if _expanded:
		toggle_expanded()


func is_expanded() -> bool:
	return _expanded


func get_area() -> int:
	return _area


## Локация по мировой позиции игрока: город, лесопилка или долина.
static func area_for_position(pos: Vector3) -> int:
	if pos.x >= CITY_MIN_X:
		return Area.CITY
	if pos.x <= SAWMILL_MAX_X:
		return Area.SAWMILL
	return Area.VALLEY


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
		label.add_theme_color_override("font_color", Color(0.96, 0.91, 0.80))
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.visible = false
		add_child(label)
		_heading_labels.append(label)

	_legend_label = Label.new()
	_legend_label.add_theme_font_size_override("font_size", 14)
	_legend_label.add_theme_color_override("font_color", Color(0.9, 0.87, 0.78))
	_legend_label.text = _legend_text()
	_legend_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_legend_label.visible = false
	add_child(_legend_label)


func _legend_text() -> String:
	match _area:
		Area.CITY:
			return "\n".join([
				"[M] / Esc — закрыть карту",
				"Стрелка жёлтая — вы; синий квадрат — пикап",
				"Светлые блоки: Поганкины палаты, церковь, Двор Постникова, ПсковГУ",
				"Жёлтый блок — Дом Советов; оранжевые — лавка и магазин",
				"Серое — парковки, тёмная лента — Октябрьский проспект",
			])
		Area.SAWMILL:
			return "\n".join([
				"[M] / Esc — закрыть карту",
				"Стрелка жёлтая — вы; синий квадрат — пикап",
				"Пилорама, штабель брёвен, завал на дороге",
				"Фургон у двора, парник у дороги; зелёные точки — лесные дары",
			])
	var valley_lines: Array[String] = [
		"[M] / Esc — закрыть карту",
		"Стрелка жёлтая — вы; синий квадрат — пикап",
		"Дом с крыльцом, огород, сарай, ручей с мостиком и колесом",
		"Навес и дом Степана; хутор на востоке (с Акта III)",
		"Зелёные точки — лесные дары",
	]
	return "\n".join(valley_lines)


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
	# Станки: активный 3D-процесс (оранжевая точка) и сломанные (красный ромб).
	_station_markers.clear()
	var active_3d := Minigame3DBase.active()
	var active_station: Node3D = null
	if active_3d != null and active_3d.station != null and is_instance_valid(active_3d.station):
		active_station = active_3d.station
		var ap := active_station.global_position
		_station_markers.append({"pos": Vector2(ap.x, ap.z), "kind": "active"})
	for node in get_tree().get_nodes_in_group(STATION_GROUP):
		if not (node is Node3D) or node == active_station:
			continue
		if not node.has_method("is_broken") or not bool(node.call("is_broken")):
			continue
		if not (node as Node3D).is_visible_in_tree():
			continue
		var bp := (node as Node3D).global_position
		_station_markers.append({"pos": Vector2(bp.x, bp.z), "kind": "broken"})
	var area_now: int = area_for_position(_player_pos) if _has_player else Area.VALLEY
	if area_now != _area:
		_area = area_now
		_dirty = true
		if _legend_label != null:
			_legend_label.text = _legend_text()


func _marker_signature() -> String:
	var parts: PackedStringArray = []
	for marker in _station_markers:
		var p: Vector2 = marker["pos"]
		parts.append("%s:%.1f,%.1f" % [String(marker["kind"]), p.x, p.y])
	return "|".join(parts)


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
	draw_style_box(_map_box(false), rect)
	var inner := rect.grow(-4.0)
	match _area:
		Area.CITY:
			_draw_plan(CITY_BOUNDS, PLAN_TOP, inner, _draw_city_plan, CITY_MINI_RANGE)
		Area.SAWMILL:
			_draw_plan(SAWMILL_BOUNDS, PLAN_TOP, inner, _draw_sawmill_plan, MINI_RANGE)
		_:
			_draw_plan(VALLEY_BOUNDS, PLAN_TOP, inner, _draw_valley_plan, MINI_RANGE)
	# Рамка рисуется после плана: радар в мини-режиме может выходить за inner.
	draw_style_box(_map_box(true), rect)
	_layout_compass(rect)


## Фон/рамка миникарты в стиле общей темы: скругление, тёмный тёплый фон,
## тонкая золотистая рамка. border_only — только рамка поверх плана.
func _map_box(border_only: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = KvassThemeScript.panel_box(
		Color(0.0, 0.0, 0.0, 0.0) if border_only else BG_COLOR, BORDER_COLOR, 10, 1)
	sb.shadow_size = 0 if border_only else 6
	return sb


## План локации: в развёрнутом виде вся область с подписями, в мини — радар
## вокруг игрока (равный масштаб по осям).
func _draw_plan(bounds: Rect2, top: float, inner: Rect2, plan: Callable, mini_range: float) -> void:
	if _expanded:
		var map_rect := Rect2(inner.position.x, inner.position.y + top,
			inner.size.x, inner.size.y - top)
		var sc := Vector2((map_rect.size.x - 28.0) / bounds.size.x,
			(map_rect.size.y - 28.0) / bounds.size.y)
		plan.call(map_rect.get_center(), bounds.get_center(), sc, true, map_rect)
	else:
		var s := minf(inner.size.x, inner.size.y) * 0.5 / mini_range
		var org_w := Vector2(_player_pos.x, _player_pos.z) if _has_player else bounds.get_center()
		plan.call(inner.get_center(), org_w, Vector2(s, s), false, inner)


# ---------------------------------------------------------------------------
# Общие примитивы планов (мировые координаты → экран)
# ---------------------------------------------------------------------------

func _w2s(x: float, z: float, org: Vector2, org_w: Vector2, sc: Vector2) -> Vector2:
	return org + Vector2((x - org_w.x) * sc.x, (z - org_w.y) * sc.y)


func _plan_rect_s(world_rect: Rect2, org: Vector2, org_w: Vector2, sc: Vector2) -> Rect2:
	return Rect2(_w2s(world_rect.position.x, world_rect.position.y, org, org_w, sc),
		Vector2(world_rect.size.x * sc.x, world_rect.size.y * sc.y))


## Заливка мирового прямоугольника с обрезкой по рамке карты.
func _plan_fill(world_rect: Rect2, color: Color, org: Vector2, org_w: Vector2, sc: Vector2,
		clip: Rect2) -> void:
	var r := _plan_rect_s(world_rect, org, org_w, sc)
	if not clip.intersects(r):
		return
	var c := r.intersection(clip)
	if c.size.x > 0.2 and c.size.y > 0.2:
		draw_rect(c, color, true)


## Контур мирового прямоугольника (обрезка по рамке).
func _plan_outline(world_rect: Rect2, color: Color, width: float, org: Vector2, org_w: Vector2,
		sc: Vector2, clip: Rect2) -> void:
	var a := world_rect.position
	var b := world_rect.end
	_plan_line(Vector2(a.x, a.y), Vector2(b.x, a.y), color, width, org, org_w, sc, clip)
	_plan_line(Vector2(b.x, a.y), Vector2(b.x, b.y), color, width, org, org_w, sc, clip)
	_plan_line(Vector2(b.x, b.y), Vector2(a.x, b.y), color, width, org, org_w, sc, clip)
	_plan_line(Vector2(a.x, b.y), Vector2(a.x, a.y), color, width, org, org_w, sc, clip)


## Отрезок в мировых координатах: клип по рамке (Liang–Barsky), затем draw_line.
func _plan_line(wa: Vector2, wb: Vector2, color: Color, width: float, org: Vector2, org_w: Vector2,
		sc: Vector2, clip: Rect2) -> void:
	var seg := _clip_segment(_w2s(wa.x, wa.y, org, org_w, sc), _w2s(wb.x, wb.y, org, org_w, sc), clip)
	if seg.size() == 2:
		draw_line(seg[0], seg[1], color, width)


func _plan_polyline(points: Array, color: Color, width: float, org: Vector2, org_w: Vector2,
		sc: Vector2, clip: Rect2) -> void:
	for i in range(points.size() - 1):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		_plan_line(a, b, color, width, org, org_w, sc, clip)


## Эллипс-«пятно» в мировых координатах (поляна, пруд): без обрезки — в мини-режиме
## его подрезает рамка контрола, в развёрнутом оно и так внутри области.
func _plan_blob(center: Vector2, rx: float, rz: float, color: Color, org: Vector2, org_w: Vector2,
		sc: Vector2, segments: int = 28) -> void:
	var pts := PackedVector2Array()
	for i in segments:
		var a := TAU * float(i) / float(segments)
		pts.append(_w2s(center.x + cos(a) * rx, center.y + sin(a) * rz, org, org_w, sc))
	draw_colored_polygon(pts, color)


## Повёрнутый прямоугольник в мировых координатах (фургон на дворе лесопилки).
func _plan_rot_rect(center: Vector2, half: Vector2, yaw_deg: float, color: Color, org: Vector2,
		org_w: Vector2, sc: Vector2) -> void:
	var a := deg_to_rad(yaw_deg)
	var ax := Vector2(cos(a), sin(a)) * half.x
	var az := Vector2(-sin(a), cos(a)) * half.y
	var pts := PackedVector2Array([
		_w2s(center.x - ax.x - az.x, center.y - ax.y - az.y, org, org_w, sc),
		_w2s(center.x + ax.x - az.x, center.y + ax.y - az.y, org, org_w, sc),
		_w2s(center.x + ax.x + az.x, center.y + ax.y + az.y, org, org_w, sc),
		_w2s(center.x - ax.x + az.x, center.y - ax.y + az.y, org, org_w, sc),
	])
	draw_colored_polygon(pts, color)


## Точка-кружок в мировых координатах (колодец, улей, костёр).
func _plan_dot(center: Vector2, radius_m: float, color: Color, org: Vector2, org_w: Vector2,
		sc: Vector2) -> void:
	draw_circle(_w2s(center.x, center.y, org, org_w, sc), maxf(radius_m * minf(sc.x, sc.y), 1.2), color)


## Заголовок/подпись на плане в мировых координатах.
func _plan_label(text: String, wx: float, wz: float, org: Vector2, org_w: Vector2, sc: Vector2,
		font_size: int = 10, color: Color = PLAN_TEXT) -> void:
	draw_string_outline(ThemeDB.fallback_font, _w2s(wx, wz, org, org_w, sc), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0.04, 0.04, 0.03, 0.9))
	draw_string(ThemeDB.fallback_font, _w2s(wx, wz, org, org_w, sc), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## Отрезок p0–p1, обрезанный прямоугольником clip (Liang–Barsky). [] — вне рамки.
func _clip_segment(p0: Vector2, p1: Vector2, clip: Rect2) -> Array:
	var d := p1 - p0
	var t0 := 0.0
	var t1 := 1.0
	var p := [-d.x, d.x, -d.y, d.y]
	var q := [p0.x - clip.position.x, clip.end.x - p0.x, p0.y - clip.position.y, clip.end.y - p0.y]
	for i in 4:
		var pi: float = p[i]
		var qi: float = q[i]
		if absf(pi) < 0.00001:
			if qi < 0.0:
				return []
		else:
			var t := qi / pi
			if pi < 0.0:
				t0 = maxf(t0, t)
			else:
				t1 = minf(t1, t)
			if t0 > t1:
				return []
	return [p0 + d * t0, p0 + d * t1]


## Маркер радиуса r внутрь рамки: далёкие объекты встают к краю в развёрнутой
## карте, а не рисуются поверх остального экрана.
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


## Живые метки (лесные дары, пикап, игрок) поверх плана текущей локации.
func _draw_plan_actors(org: Vector2, org_w: Vector2, sc: Vector2, clip: Rect2, labels: bool) -> void:
	var limit := clip.grow(-MARKER_INSET)
	if _area == Area.VALLEY:
		for fp in _forage_points:
			var p := _w2s(fp.x, fp.z, org, org_w, sc)
			if labels:
				_draw_marker(_clamp_marker(p, limit, 3.5), "circle", FORAGE_COLOR, 3.5)
			elif clip.has_point(p):
				_draw_marker(p, "circle", FORAGE_COLOR, 3.5)
	if _has_pickup and area_for_position(_pickup_pos) == _area:
		var pk := _w2s(_pickup_pos.x, _pickup_pos.z, org, org_w, sc)
		if labels:
			_draw_marker(_clamp_marker(pk, limit, 5.0), "square", PICKUP_COLOR, 5.0)
		elif clip.has_point(pk):
			_draw_marker(pk, "square", PICKUP_COLOR, 5.0)
	for marker in _station_markers:
		var mp: Vector2 = marker["pos"]
		if area_for_position(Vector3(mp.x, 0.0, mp.y)) != _area:
			continue
		var p := _w2s(mp.x, mp.y, org, org_w, sc)
		if not labels:
			if not clip.has_point(p):
				continue
		else:
			p = _clamp_marker(p, limit, 6.0)
		if String(marker["kind"]) == "active":
			var pulse := 6.5 + 1.5 * sin(Time.get_ticks_msec() * 0.006)
			draw_arc(p, pulse, 0.0, TAU, 16, Color(ACTIVE_PROCESS_COLOR, 0.55), 1.6)
			_draw_marker(p, "circle", ACTIVE_PROCESS_COLOR, 4.2)
			draw_circle(p, 1.6, Color(0.15, 0.08, 0.03))
		else:
			_draw_marker(p, "diamond", BROKEN_STATION_COLOR, 6.0)
			draw_line(p + Vector2(0.0, -2.6), p + Vector2(0.0, 0.8), Color(1.0, 0.95, 0.86), 1.8)
			draw_circle(p + Vector2(0.0, 2.5), 1.1, Color(1.0, 0.95, 0.86))
	if _has_player:
		var pp := _w2s(_player_pos.x, _player_pos.z, org, org_w, sc)
		if labels:
			pp = _clamp_marker(pp, limit, PLAYER_INSET)
		elif not clip.has_point(pp):
			pp = clip.get_center()
		_draw_player(pp, _player_yaw)


# ---------------------------------------------------------------------------
# Долина: план с домом, огородом, ручьём, навесом Степана, хутором и лесом
# ---------------------------------------------------------------------------

func _draw_valley_plan(org: Vector2, org_w: Vector2, sc: Vector2, labels: bool, clip: Rect2) -> void:
	# Лес и открытые поляны долины.
	_plan_fill(VALLEY_BOUNDS, PLAN_FOREST, org, org_w, sc, clip)
	_plan_blob(Vector2(0.0, 0.0), 41.0, 43.0, PLAN_GRASS, org, org_w, sc)
	_plan_blob(Vector2(0.0, -35.0), 15.0, 13.0, PLAN_GRASS, org, org_w, sc)
	_plan_blob(Vector2(0.0, 41.0), 32.0, 15.0, PLAN_GRASS, org, org_w, sc)
	_plan_blob(Vector2(40.0, 28.0), 26.0, 25.0, PLAN_GRASS, org, org_w, sc)
	_plan_fill(Rect2(-70.0, 47.0, 140.0, 25.0), PLAN_GRASS, org, org_w, sc, clip)

	# Тропинки и просёлок к дороге.
	for path in VALLEY_PATHS:
		_plan_polyline(path, PLAN_PATH, 2.0 if labels else 1.6, org, org_w, sc, clip)

	# Дорога, тоннели, ручей, мостик.
	_plan_fill(VALLEY_ROAD, PLAN_ROAD, org, org_w, sc, clip)
	_plan_fill(Rect2(-75.0, 55.2, 7.0, 7.6), PLAN_TUNNEL, org, org_w, sc, clip)
	_plan_fill(Rect2(68.0, 55.2, 7.0, 7.6), PLAN_TUNNEL, org, org_w, sc, clip)
	_plan_fill(VALLEY_STREAM_RECT, PLAN_STREAM, org, org_w, sc, clip)
	_plan_blob(Vector2(-4.6, -21.2), 3.6, 3.4, PLAN_STREAM, org, org_w, sc)
	_plan_fill(Rect2(-1.3, -22.7, 2.6, 5.4), PLAN_BRIDGE, org, org_w, sc, clip)
	_plan_outline(VALLEY_BRIDGE_RECT, PLAN_EDGE, 1.0, org, org_w, sc, clip)
	# Светлая искра воды вдоль русла — читается даже в мини-режиме.
	_plan_line(Vector2(-44.0, -20.0), Vector2(44.0, -20.0), Color(PLAN_STREAM_HI, 0.35),
		1.0, org, org_w, sc, clip)

	# Огород: забор с трёх сторон, шесть грядок, дорожка между ними.
	_plan_fill(VALLEY_GARDEN_PATH, PLAN_PATH, org, org_w, sc, clip)
	for plot in VALLEY_PLOTS:
		_plan_fill(plot, PLAN_SOIL, org, org_w, sc, clip)
		_plan_fill(plot.grow(-0.25), PLAN_CROP, org, org_w, sc, clip)
	_plan_outline(VALLEY_GARDEN_FENCE, PLAN_FENCE, 1.4, org, org_w, sc, clip)

	# Дом с крыльцом, сарай, дом и навес Степана.
	_plan_fill(VALLEY_PORCH_RECT, PLAN_PORCH, org, org_w, sc, clip)
	_plan_fill(VALLEY_HOUSE_RECT, PLAN_HOUSE, org, org_w, sc, clip)
	_plan_outline(VALLEY_HOUSE_RECT, PLAN_EDGE, 1.0, org, org_w, sc, clip)
	_plan_fill(VALLEY_SHED_RECT, PLAN_SHED, org, org_w, sc, clip)
	_plan_outline(VALLEY_SHED_RECT, PLAN_EDGE, 1.0, org, org_w, sc, clip)
	_plan_fill(STEPAN_HOUSE_RECT, PLAN_STEPAN_HOUSE, org, org_w, sc, clip)
	_plan_outline(STEPAN_HOUSE_RECT, PLAN_EDGE, 1.0, org, org_w, sc, clip)
	_plan_fill(STEPAN_WORKSHOP_RECT, PLAN_WORKSHOP, org, org_w, sc, clip)
	_plan_outline(STEPAN_WORKSHOP_RECT, PLAN_EDGE, 1.0, org, org_w, sc, clip)

	# Малые ориентиры: колодец, водяное колесо, костёр на поляне, Пахарь.
	_plan_dot(VALLEY_WELL_POS, 0.9, PLAN_WELL, org, org_w, sc)
	_plan_dot(VALLEY_WHEEL_POS, 1.3, PLAN_WHEEL, org, org_w, sc)
	_plan_dot(CAMP_CENTER, 1.2, PLAN_CAMPFIRE, org, org_w, sc)
	_plan_dot(VALLEY_HARVESTER_POS, 0.8, Color(0.75, 0.75, 0.72), org, org_w, sc)

	# Хутор (открывается с Акта III): забор, изба, пасека, станки, тропа.
	if bool(WorldState.quest_flags.get("act3_done", false)):
		_plan_polyline(HUTOR_PATH, PLAN_PATH, 2.0 if labels else 1.6, org, org_w, sc, clip)
		_plan_fill(HUTOR_RECT, Color(PLAN_GRASS, 0.55), org, org_w, sc, clip)
		_plan_outline(HUTOR_RECT, PLAN_FENCE, 1.4, org, org_w, sc, clip)
		_plan_fill(HUTOR_HOUSE_RECT, PLAN_HUTOR_HOUSE, org, org_w, sc, clip)
		_plan_outline(HUTOR_HOUSE_RECT, PLAN_EDGE, 1.0, org, org_w, sc, clip)
		for hive in HUTOR_HIVES:
			_plan_dot(hive, 0.75, PLAN_HIVE, org, org_w, sc)
		for st in HUTOR_STATIONS:
			_plan_fill(Rect2(st.x - 0.8, st.y - 0.65, 1.6, 1.3), PLAN_HUTOR_STATION, org, org_w, sc, clip)

	# Подписи — только в развёрнутом виде [M].
	if labels:
		_plan_label("Дом", -2.6, -5.0, org, org_w, sc, 11)
		_plan_label("Огород", -14.8, -5.8, org, org_w, sc, 11)
		_plan_label("Колодец", -9.4, 8.9, org, org_w, sc, 9)
		_plan_label("Сарай", 8.6, -16.6, org, org_w, sc, 11)
		_plan_label("Ручей", 22.0, -23.8, org, org_w, sc, 11)
		_plan_label("мостик", -4.6, -26.2, org, org_w, sc, 9)
		_plan_label("Навес", 9.4, 26.0, org, org_w, sc, 11)
		_plan_label("Дом Степана", 19.6, 8.0, org, org_w, sc, 11)
		_plan_label("костёр", -3.6, -37.6, org, org_w, sc, 9)
		_plan_label("← лесопилка", -68.0, 66.6, org, org_w, sc, 10)
		_plan_label("город →", 55.0, 66.6, org, org_w, sc, 10)
		_plan_label("лес", -60.0, -46.0, org, org_w, sc, 10, Color(0.72, 0.86, 0.70))
		if bool(WorldState.quest_flags.get("act3_done", false)):
			_plan_label("Хутор", 38.4, 44.4, org, org_w, sc, 11)
			_plan_label("пасека", 38.6, 38.6, org, org_w, sc, 9)

	_draw_plan_actors(org, org_w, sc, clip, labels)


# ---------------------------------------------------------------------------
# Лесопилка: двор, навес с пилорамой, штабель, завал, фургон, парник
# ---------------------------------------------------------------------------

func _draw_sawmill_plan(org: Vector2, org_w: Vector2, sc: Vector2, labels: bool, clip: Rect2) -> void:
	_plan_fill(SAWMILL_BOUNDS, PLAN_FOREST, org, org_w, sc, clip)
	_plan_blob(Vector2(-170.0, 61.0), 43.0, 22.0, PLAN_GRASS, org, org_w, sc)
	# Дорога от долины до двора и тоннель на восточном краю.
	_plan_fill(SAWMILL_ROAD, PLAN_ROAD, org, org_w, sc, clip)
	_plan_fill(Rect2(-116.0, 55.2, 6.0, 7.6), PLAN_TUNNEL, org, org_w, sc, clip)
	# Двор: утоптанная площадка у навеса.
	_plan_fill(Rect2(-206.5, 49.5, 16.0, 21.0), Color(PLAN_GRASS.darkened(0.06), 0.85), org, org_w, sc, clip)

	# Навес с пилорамой, штабель брёвен, станок и двигатель.
	_plan_fill(SAWMILL_SHED_RECT, PLAN_WORKSHOP, org, org_w, sc, clip)
	_plan_outline(SAWMILL_SHED_RECT, PLAN_EDGE, 1.2, org, org_w, sc, clip)
	_plan_fill(SAWMILL_STACK_RECT, PLAN_WOOD, org, org_w, sc, clip)
	_plan_outline(SAWMILL_STACK_RECT, PLAN_EDGE, 1.0, org, org_w, sc, clip)
	_plan_dot(SAWMILL_MACHINE_POS, 0.9, Color(0.92, 0.64, 0.28), org, org_w, sc)
	var cleared := bool(WorldState.quest_flags.get("sawmill_cleared", false))
	if cleared:
		_plan_dot(SAWMILL_ENGINE_POS, 0.8, PLAN_ENGINE, org, org_w, sc)
	else:
		# Завал брёвен поперёк дороги — пока не расчищен.
		_plan_fill(SAWMILL_BLOCK_RECT, PLAN_WOOD, org, org_w, sc, clip)
		_plan_outline(SAWMILL_BLOCK_RECT, Color(0.30, 0.20, 0.10), 1.4, org, org_w, sc, clip)

	# Фургон у двора (повёрнут), парник у дороги.
	_plan_rot_rect(SAWMILL_VAN_POS, SAWMILL_VAN_HALF, SAWMILL_VAN_YAW_DEG, PLAN_VAN, org, org_w, sc)
	if WorldState.machines_built.has("greenhouse"):
		_plan_fill(SAWMILL_GREENHOUSE_RECT, PLAN_GREENHOUSE, org, org_w, sc, clip)
		_plan_outline(SAWMILL_GREENHOUSE_RECT, PLAN_EDGE, 1.0, org, org_w, sc, clip)
	else:
		_plan_fill(SAWMILL_GREENHOUSE_RECT, Color(PLAN_GRASS.darkened(0.12), 0.8), org, org_w, sc, clip)
		_plan_outline(SAWMILL_GREENHOUSE_RECT, PLAN_FENCE, 1.0, org, org_w, sc, clip)

	if labels:
		_plan_label("Пилорама", -207.6, 49.4, org, org_w, sc, 11)
		_plan_label("Штабель", -201.0, 66.2, org, org_w, sc, 9)
		_plan_label("Фургон", -174.0, 72.6, org, org_w, sc, 10)
		_plan_label("Парник", -176.4, 55.6, org, org_w, sc, 9)
		if not cleared:
			_plan_label("Завал", -144.6, 65.0, org, org_w, sc, 10, Color(1.0, 0.85, 0.6))
		else:
			_plan_label("пилорама работает", -196.0, 71.4, org, org_w, sc, 9, Color(0.85, 0.95, 0.8))
		_plan_label("→ долина", -134.0, 66.4, org, org_w, sc, 10)
		_plan_label("лес", -228.0, 42.6, org, org_w, sc, 10, Color(0.72, 0.86, 0.70))

	_draw_plan_actors(org, org_w, sc, clip, labels)


# ---------------------------------------------------------------------------
# Город (компактный центр Пскова): радар в мини-режиме и план целиком по [M]
# ---------------------------------------------------------------------------

func _draw_city_plan(org: Vector2, org_w: Vector2, sc: Vector2, labels: bool, inner: Rect2) -> void:
	# Земля, газоны, мощение, проспект с осевой линией (всё обрезается по рамке).
	_plan_fill(CITY_BOUNDS, CITY_GROUND_COLOR, org, org_w, sc, inner)
	for r in CITY_LAWNS:
		_plan_fill(r, CITY_LAWN_COLOR, org, org_w, sc, inner)
	for r in CITY_PAVING:
		_plan_fill(r, CITY_PAVE_COLOR, org, org_w, sc, inner)
	_plan_fill(CITY_ROAD, CITY_ROAD_COLOR, org, org_w, sc, inner)
	var half_m := (inner.size.x * 0.5 - 4.0) / sc.x
	var lx0 := clampf(org_w.x - half_m, 122.0, 332.0)
	var lx1 := clampf(org_w.x + half_m, 122.0, 332.0)
	if lx1 > lx0:
		draw_line(_w2s(lx0, 59.0, org, org_w, sc), _w2s(lx1, 59.0, org, org_w, sc),
			Color(0.92, 0.88, 0.75, 0.5), 1.5)
	# Парковки.
	for r in CITY_PARKING:
		_plan_fill(r, CITY_PARKING_COLOR, org, org_w, sc, inner)
		var pr := _plan_rect_s(r, org, org_w, sc)
		if labels:
			_plan_label("P", r.position.x + r.size.x * 0.5 - 1.0, r.position.y + r.size.y * 0.5 + 1.6,
				org, org_w, sc, 13)
	# Дома-прототипы.
	var house_edge := Color(0.07, 0.06, 0.05, 0.75)
	for r in CITY_HOUSES:
		var hr := _plan_rect_s(r, org, org_w, sc)
		if not inner.intersects(hr):
			continue
		draw_rect(hr.intersection(inner), CITY_HOUSE_COLOR, true)
		draw_rect(hr, house_edge, false, 1.0)
	# Псковские ориентиры и памятник.
	for raw in CITY_LANDMARKS:
		var lm: Dictionary = raw
		_plan_fill(lm["r"], lm["color"], org, org_w, sc, inner)
		var lr := _plan_rect_s(lm["r"], org, org_w, sc)
		if inner.intersects(lr):
			draw_rect(lr, Color(0.08, 0.07, 0.06, 0.85), false, 1.0)
		if labels:
			_plan_label(String(lm["name"]), float(lm["lx"]), float(lm["ly"]), org, org_w, sc, 10)
	# Ярмарка (ромб) и лавка/магазин (оранжевые квадраты).
	var fair_p := _w2s(CITY_FAIR.x, CITY_FAIR.y, org, org_w, sc)
	if inner.grow(8.0).has_point(fair_p):
		_draw_marker(fair_p, "diamond", CITY_FAIR_COLOR, 7.0 if labels else 5.0)
	if labels:
		_plan_label("Ярмарка", 186.6, 45.4, org, org_w, sc, 10)
	for raw in CITY_SHOPS:
		var shop: Dictionary = raw
		var sp := _w2s((shop["p"] as Vector2).x, (shop["p"] as Vector2).y, org, org_w, sc)
		var sr := 7.0 if labels else 5.0
		if inner.grow(sr + 2.0).has_point(sp):
			draw_rect(Rect2(sp - Vector2(sr, sr), Vector2(sr, sr) * 2.0), CITY_SHOP_COLOR, true)
			draw_rect(Rect2(sp - Vector2(sr, sr), Vector2(sr, sr) * 2.0), Color(0.1, 0.08, 0.05), false, 1.0)
		if labels:
			_plan_label(String(shop["name"]), float(shop["lx"]), float(shop["ly"]), org, org_w, sc, 10)
	# Подписи улиц и парка.
	if labels:
		_plan_label("ОКТЯБРЬСКИЙ ПРОСПЕКТ", 157.0, 59.85, org, org_w, sc, 12, Color(0.95, 0.91, 0.80))
		_plan_label("улица Ленина (пешеходная)", 123.5, 69.75, org, org_w, sc, 10)
		_plan_label("Детский парк", 211.5, 44.0, org, org_w, sc, 11)
		_plan_label("сквер у Дома Советов", 286.0, 87.0, org, org_w, sc, 10)
	# Пикап и игрок (в пределах рамки); пикап — только если он тоже в городе.
	_draw_plan_actors(org, org_w, sc, inner, labels)
