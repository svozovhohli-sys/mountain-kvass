class_name WeedingMinigame
extends "res://ui/minigames/warm_minigame.gd"
## Прополка (рожь): на грядке проросли сорняки. Кликни все за отведённое время.
##
## Результат: value "ok" — грядка чистая; "fail" — время вышло.
## Контекст: time (сек, по умолчанию 12), count (сорняков, по умолчанию 5).

const FIELD_SIZE := Vector2(400, 190)
const WEED_RADIUS := 26.0
const MIN_SPACING := 62.0
const WEED_COUNT_DEFAULT := 5
const TIME_DEFAULT := 12.0

var _canvas: Control
var _time_bar: ProgressBar
var _weeds: Array[Vector2] = []
var _time_total := TIME_DEFAULT
var _time_left := TIME_DEFAULT
var _finished := false
var _rng := RandomNumberGenerator.new()


func _default_title() -> String:
	return "Прополка"


func auto_result() -> Dictionary:
	return {"value": "ok"}


func _build_content(content: VBoxContainer) -> void:
	_rng.randomize()
	_canvas = _make_canvas(FIELD_SIZE)
	_canvas.draw.connect(_on_field_draw)
	_canvas.gui_input.connect(_on_field_input)
	content.add_child(_canvas)

	_time_bar = _make_bar(Color(0.78, 0.56, 0.22), TIME_DEFAULT)
	content.add_child(_time_bar)


func _on_open() -> void:
	_time_total = float(context.get("time", TIME_DEFAULT))
	_time_left = _time_total
	_finished = false
	_time_bar.max_value = _time_total
	_time_bar.value = _time_total
	_spawn_weeds(int(context.get("count", WEED_COUNT_DEFAULT)))
	_set_status("Осталось сорняков: %d" % _weeds.size())
	_canvas.queue_redraw()


func _process(delta: float) -> void:
	if not is_open() or _finished:
		return
	_time_left = maxf(_time_left - delta, 0.0)
	_time_bar.value = _time_left
	if _time_left <= 0.0:
		_finished = true
		finish({"value": "fail", "left": _weeds.size()})


# ---------------------------------------------------------------------------
# Поле
# ---------------------------------------------------------------------------

## Сорняки — в пикселях поля, с разнесением, чтобы не слипались.
func _spawn_weeds(count: int) -> void:
	_weeds.clear()
	var tries := 0
	while _weeds.size() < count and tries < 500:
		tries += 1
		var point := Vector2(
			_rng.randf_range(WEED_RADIUS + 10.0, FIELD_SIZE.x - WEED_RADIUS - 10.0),
			_rng.randf_range(WEED_RADIUS + 14.0, FIELD_SIZE.y - WEED_RADIUS - 14.0),
		)
		var free := true
		for weed in _weeds:
			if point.distance_to(weed) < MIN_SPACING:
				free = false
				break
		if free:
			_weeds.append(point)


func _weed_at(point: Vector2) -> int:
	for i in _weeds.size():
		if point.distance_to(_weeds[i]) <= WEED_RADIUS:
			return i
	return -1


func _on_field_input(event: InputEvent) -> void:
	if _finished or not is_open():
		return
	if not (event is InputEventMouseButton):
		return
	var click := event as InputEventMouseButton
	if not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	get_viewport().set_input_as_handled()
	var index := _weed_at(click.position)
	if index < 0:
		return
	_weeds.remove_at(index)
	_canvas.queue_redraw()
	if _weeds.is_empty():
		_finished = true
		_set_status("Грядка чистая!", COL_GOOD)
		finish({"value": "ok", "time_left": _time_left})
	else:
		_set_status("Осталось сорняков: %d" % _weeds.size())


func _on_field_draw() -> void:
	var size := FIELD_SIZE
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.43, 0.29, 0.17))
	# Борозды.
	for i in range(1, 6):
		var y := size.y * float(i) / 6.0
		_canvas.draw_line(Vector2(10, y), Vector2(size.x - 10, y), Color(0.33, 0.21, 0.11), 3.0)
	# Ряд ржи у края — колоски, которые трогать нельзя.
	for x in range(18, int(size.x) - 10, 30):
		_canvas.draw_line(Vector2(x, 8), Vector2(x - 3, 22), Color(0.78, 0.70, 0.36), 2.0)
		_canvas.draw_line(Vector2(x, size.y - 8), Vector2(x - 3, size.y - 22), Color(0.78, 0.70, 0.36), 2.0)
	for weed in _weeds:
		_draw_weed(weed)
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.56, 0.38, 0.21), false, 3.0)


func _draw_weed(center: Vector2) -> void:
	var leaf := Color(0.20, 0.42, 0.16)
	_canvas.draw_arc(center, WEED_RADIUS, 0.0, TAU, 24, Color(1.0, 0.92, 0.55, 0.35), 2.0)
	for i in 6:
		var angle := TAU * float(i) / 6.0 + 0.3
		var tip := center + Vector2(cos(angle), sin(angle)) * WEED_RADIUS * 0.85
		_canvas.draw_line(center, tip, leaf, 4.0)
		_canvas.draw_circle(tip, 3.5, leaf)
	_canvas.draw_circle(center, 6.5, Color(0.31, 0.56, 0.22))
