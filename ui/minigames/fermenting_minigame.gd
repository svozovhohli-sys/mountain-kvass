class_name FermentingMinigame
extends "res://ui/minigames/warm_minigame.gd"
## Брожение (бочка): шкала брожения растёт сама, а пена поднимается над суслом.
## Жми «Снять пену», пока шкала не дойдёт до 100%. Пена перелилась через край —
## квас испорчен.
##
## Результат: value "optimal" — брожение дошло до 100% без перелива;
## "over" — перелив (станция отдаст уксус).

const PROGRESS_RATE := 5.5
const FOAM_BASE := 5.0
const FOAM_RAMP := 0.07
const SKIM_AMOUNT := 20.0
const WARN_AT := 80.0
const FOAM_MAX := 100.0
const CANVAS_SIZE := Vector2(300, 162)
const BARREL_LEFT := 60.0
const BARREL_RIGHT := 240.0
const RIM_Y := 22.0
const WORT_Y := 74.0
const FOAM_HEIGHT := 52.0

var _canvas: Control
var _progress_bar: ProgressBar
var _foam_bar: ProgressBar
var _skim_button: Button
var _progress := 0.0
var _foam := 0.0
var _finished := false


func _default_title() -> String:
	return "Брожение в бочке"


func auto_result() -> Dictionary:
	return {"value": "optimal"}


func _build_content(content: VBoxContainer) -> void:
	_canvas = _make_canvas(CANVAS_SIZE)
	_canvas.draw.connect(_on_barrel_draw)
	content.add_child(_canvas)

	_progress_bar = _make_bar(Color(0.50, 0.66, 0.30), 100.0)
	content.add_child(_progress_bar)
	_foam_bar = _make_bar(Color(0.86, 0.46, 0.20), FOAM_MAX)
	content.add_child(_foam_bar)

	_skim_button = _make_button("Снять пену", Vector2(220, 46))
	_skim_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_skim_button.pressed.connect(_skim)
	content.add_child(_skim_button)


func _on_open() -> void:
	_progress = 0.0
	_foam = 0.0
	_finished = false
	_progress_bar.value = 0.0
	_foam_bar.value = 0.0
	_canvas.queue_redraw()


func _process(delta: float) -> void:
	if not is_open() or _finished:
		return
	_progress = minf(_progress + PROGRESS_RATE * delta, 100.0)
	_foam = clampf(_foam + (FOAM_BASE + FOAM_RAMP * _progress) * delta, 0.0, FOAM_MAX)
	_progress_bar.value = _progress
	_foam_bar.value = _foam
	_canvas.queue_redraw()

	if _foam >= FOAM_MAX:
		_finished = true
		_set_status("Пена перелилась — квас испорчен", COL_BAD)
		finish({"value": "over", "progress": _progress})
	elif _progress >= 100.0:
		_finished = true
		_set_status("Брожение дошло до 100%", COL_GOOD)
		finish({"value": "optimal", "progress": _progress})
	elif _foam >= WARN_AT:
		_set_status("Пена у самого края!", COL_BAD)
	else:
		_set_status("Брожение %d%% · пена %d%%" % [int(_progress), int(_foam)], COL_TEXT)


func _skim() -> void:
	if not is_open() or _finished:
		return
	_foam = maxf(_foam - SKIM_AMOUNT, 0.0)
	_foam_bar.value = _foam


# ---------------------------------------------------------------------------
# Бочка
# ---------------------------------------------------------------------------

func _on_barrel_draw() -> void:
	var wood := Color(0.62, 0.45, 0.27)
	var stave := Color(0.48, 0.33, 0.19)
	var width := BARREL_RIGHT - BARREL_LEFT
	var bottom := CANVAS_SIZE.y - 6.0

	# Сусло в бочке (от уровня WORT_Y вниз).
	_canvas.draw_rect(Rect2(BARREL_LEFT + 6.0, WORT_Y, width - 12.0, bottom - WORT_Y),
		Color(0.80, 0.52, 0.22).lerp(Color(0.52, 0.28, 0.12), clampf(_progress / 100.0, 0.0, 1.0)))

	# Пена: от уровня сусла вверх, до края бочки при 100%.
	var foam_top := WORT_Y - FOAM_HEIGHT * clampf(_foam / FOAM_MAX, 0.0, 1.0)
	if foam_top < WORT_Y:
		_canvas.draw_rect(Rect2(BARREL_LEFT + 6.0, foam_top, width - 12.0, WORT_Y - foam_top),
			Color(0.98, 0.93, 0.80))
		var x := BARREL_LEFT + 14.0
		var index := 0
		while x < BARREL_RIGHT - 10.0:
			var bump := 6.0 + float(index % 3) * 2.0
			_canvas.draw_circle(Vector2(x, foam_top + 2.0), bump, Color(0.98, 0.93, 0.80))
			x += 18.0
			index += 1

	# Линия предупреждения у 80% пены.
	var warn_y := WORT_Y - FOAM_HEIGHT * WARN_AT / FOAM_MAX
	var dash_x := BARREL_LEFT + 6.0
	while dash_x < BARREL_RIGHT - 12.0:
		_canvas.draw_line(Vector2(dash_x, warn_y), Vector2(dash_x + 8.0, warn_y), Color(0.80, 0.22, 0.18), 2.0)
		dash_x += 14.0

	# Корпус: доски и обручи.
	var stave_x := BARREL_LEFT
	while stave_x <= BARREL_RIGHT:
		_canvas.draw_line(Vector2(stave_x, RIM_Y + 6.0), Vector2(stave_x, bottom), stave, 2.0)
		stave_x += 30.0
	_canvas.draw_rect(Rect2(BARREL_LEFT, RIM_Y + 6.0, width, bottom - RIM_Y - 6.0), wood, false, 4.0)
	for hoop_y in [RIM_Y + 14.0, bottom - 16.0]:
		_canvas.draw_line(Vector2(BARREL_LEFT - 4.0, hoop_y), Vector2(BARREL_RIGHT + 4.0, hoop_y),
			Color(0.36, 0.30, 0.24), 5.0)
	# Верхний край.
	_canvas.draw_rect(Rect2(BARREL_LEFT - 6.0, RIM_Y - 4.0, width + 12.0, 10.0), Color(0.70, 0.52, 0.32))
