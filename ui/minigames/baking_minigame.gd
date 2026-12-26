class_name BakingMinigame
extends "res://ui/minigames/warm_minigame.gd"
## Выпечка сухарей (печь): подкидывай поленья в топку — чем сильнее огонь, тем
## выше жар и быстрее темнеет шкала обжарки. Шкала: 0% — сырой хлеб, золото
## 45–75% — идеальные сухари, 100% — подгорели. Огонь постепенно прогорает,
## поэтому можно и подождать нужного цвета, и подкинуть ещё полено.
## Кнопка «Достать сухари» фиксирует обжарку.
##
## Результат: value "ok" — достали в золоте; "under" — сырые (шкала ниже 45%);
## "over" — подгорели (шкала выше 75% или доросла до 100%).
##
## Угли тлеют всегда: даже без дров шкала потихоньку ползёт к 100%, так что
## «просто ждать» — рабочая, но не бесконечная тактика.

const GOLD_FROM := 45.0
const GOLD_TO := 75.0
## % обжарки в секунду на тлеющих углях и прибавка на полном огне.
const BASE_RATE := 3.0
const FIRE_RATE := 7.0
const LOGS_TOTAL := 6
const LOG_HEAT := 0.30
const FIRE_DECAY := 0.11
const CANVAS_SIZE := Vector2(400, 176)
const BAR_TOP := 118.0
const BAR_HEIGHT := 26.0
const MOUTH_LEFT := 118.0
const MOUTH_RIGHT := 288.0
const MOUTH_TOP := 16.0
const MOUTH_BOTTOM := 100.0

var _canvas: Control
var _log_button: Button
var _pull_button: Button
var _fire := 0.0
var _roast := 0.0
var _logs := LOGS_TOTAL
var _time := 0.0
var _finished := false


func _default_title() -> String:
	return "Выпечка сухарей"


func auto_result() -> Dictionary:
	return {"value": "ok"}


func _build_content(content: VBoxContainer) -> void:
	_canvas = _make_canvas(CANVAS_SIZE)
	_canvas.draw.connect(_on_scene_draw)
	content.add_child(_canvas)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	content.add_child(row)

	_log_button = _make_button("Подкинуть полено (Пробел)", Vector2(240, 46))
	_log_button.pressed.connect(_add_log)
	row.add_child(_log_button)

	_pull_button = _make_button("Достать сухари", Vector2(180, 46))
	_pull_button.pressed.connect(_pull_out)
	row.add_child(_pull_button)


func _on_open() -> void:
	_fire = 0.0
	_roast = 0.0
	_logs = LOGS_TOTAL
	_time = 0.0
	_finished = false
	_log_button.disabled = false
	_pull_button.disabled = false
	_set_status("Подкидывай поленья — шкала обжарки сама войдёт в золото")
	_canvas.queue_redraw()


## Пробел подкидывает полено. Остальное — базовая обработка (Esc).
func _unhandled_input(event: InputEvent) -> void:
	if is_open() and event is InputEventKey:
		var key := event as InputEventKey
		if key.keycode == KEY_SPACE and not key.is_echo() and key.pressed:
			_add_log()
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)


func _process(delta: float) -> void:
	if not is_open() or _finished:
		return
	_time += delta
	_fire = maxf(_fire - FIRE_DECAY * delta, 0.0)
	_roast = minf(_roast + (BASE_RATE + FIRE_RATE * _fire) * delta, 100.0)

	if _roast >= 100.0:
		_set_status("Сухари подгорели!", COL_BAD)
		_finish("over")
		return

	_set_status(_status_text(), COL_GOOD if _in_gold() else COL_TEXT)
	_canvas.queue_redraw()


func _in_gold() -> bool:
	return _roast >= GOLD_FROM and _roast <= GOLD_TO


func _status_text() -> String:
	var zone := "сырой"
	if _in_gold():
		zone = "золото — доставай!"
	elif _roast > GOLD_TO:
		zone = "подгорает"
	var tail := "поленьев: %d" % _logs if _logs > 0 else "поленья кончились"
	return "Обжарка %d%% (%s) · жар %d%% · %s" % [
		int(round(_roast)), zone, int(round(_fire * 100.0)), tail,
	]


func _add_log() -> void:
	if not is_open() or _finished or _logs <= 0:
		return
	_logs -= 1
	_fire = minf(_fire + LOG_HEAT, 1.0)
	if _logs <= 0:
		_log_button.disabled = true
	_canvas.queue_redraw()


func _pull_out() -> void:
	if not is_open() or _finished:
		return
	if _roast < GOLD_FROM:
		_set_status("Сухари сырые — рано достал", COL_BAD)
		_finish("under")
	elif _roast > GOLD_TO:
		_set_status("Сухари подгорели", COL_BAD)
		_finish("over")
	else:
		_set_status("Золотистые сухари!", COL_GOOD)
		_finish("ok")


func _finish(value: String) -> void:
	if _finished:
		return
	_finished = true
	_log_button.disabled = true
	_pull_button.disabled = true
	finish({"value": value, "roast": _roast, "logs_left": _logs})


# ---------------------------------------------------------------------------
# Печь и шкала
# ---------------------------------------------------------------------------

func _on_scene_draw() -> void:
	var font := ThemeDB.fallback_font
	var mouth := Rect2(MOUTH_LEFT, MOUTH_TOP, MOUTH_RIGHT - MOUTH_LEFT, MOUTH_BOTTOM - MOUTH_TOP)

	# Топка: кирпич и тёмное устье.
	_canvas.draw_rect(mouth, Color(0.47, 0.31, 0.19))
	_canvas.draw_rect(mouth.grow(-7.0), Color(0.14, 0.10, 0.08))

	# Угли на дне и языки огня.
	var ember := Color(0.40, 0.16, 0.08).lerp(Color(0.96, 0.52, 0.14), clampf(_fire * 1.4, 0.0, 1.0))
	_canvas.draw_rect(Rect2(mouth.position.x + 16.0, MOUTH_BOTTOM - 26.0, mouth.size.x - 32.0, 15.0), ember)
	_draw_flames(mouth)

	# Стопка оставшихся поленьев и подписи жара.
	_draw_log_pile(font)
	_canvas.draw_string(font, Vector2(MOUTH_RIGHT + 12.0, 42.0), "жар %d%%" % int(round(_fire * 100.0)),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 15, COL_TEXT)
	_canvas.draw_string(font, Vector2(MOUTH_RIGHT + 12.0, 64.0), "поленьев %d" % _logs,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COL_HINT)

	_draw_roast_bar(font)


func _draw_flames(mouth: Rect2) -> void:
	if _fire <= 0.02:
		return
	var base_y := MOUTH_BOTTOM - 24.0
	var count := 5
	for i in count:
		var cx := mouth.position.x + 22.0 + (mouth.size.x - 44.0) * (float(i) + 0.5) / float(count)
		var phase := _time * 3.4 + float(i) * 1.9
		var height := (12.0 + 46.0 * _fire) * (0.78 + 0.22 * sin(phase))
		var sway := sin(phase * 1.4) * 5.0
		var half := 7.0 + 5.0 * _fire
		var outer := PackedVector2Array([
			Vector2(cx - half, base_y),
			Vector2(cx + sway, base_y - height),
			Vector2(cx + half, base_y),
		])
		_canvas.draw_colored_polygon(outer, Color(0.94, 0.38, 0.09))
		var inner_half := half * 0.5
		var inner := PackedVector2Array([
			Vector2(cx - inner_half, base_y),
			Vector2(cx + sway * 0.6, base_y - height * 0.6),
			Vector2(cx + inner_half, base_y),
		])
		_canvas.draw_colored_polygon(inner, Color(1.0, 0.82, 0.26))


func _draw_log_pile(font: Font) -> void:
	var per_row := 3
	for i in LOGS_TOTAL:
		var col := i % per_row
		var row := floori(float(i) / float(per_row))
		var left := 16.0 + float(col) * 30.0
		var top := MOUTH_BOTTOM - 22.0 - float(row) * 15.0
		var rect := Rect2(left, top, 26.0, 11.0)
		if i < _logs:
			_canvas.draw_rect(rect, Color(0.52, 0.35, 0.20))
			_canvas.draw_circle(Vector2(left + 3.0, top + 5.5), 5.5, Color(0.72, 0.55, 0.33))
		else:
			_canvas.draw_rect(rect, Color(0.34, 0.27, 0.21, 0.30))
	_canvas.draw_string(font, Vector2(16.0, MOUTH_TOP - 2.0), "поленья",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_HINT)


func _draw_roast_bar(font: Font) -> void:
	var width := CANVAS_SIZE.x
	var gold_from := width * GOLD_FROM / 100.0
	var gold_to := width * GOLD_TO / 100.0
	# Три участка: сырой / золото / подгорелый.
	_canvas.draw_rect(Rect2(0.0, BAR_TOP, gold_from, BAR_HEIGHT), Color(0.94, 0.90, 0.74))
	_canvas.draw_rect(Rect2(gold_from, BAR_TOP, gold_to - gold_from, BAR_HEIGHT), Color(0.98, 0.76, 0.22))
	_canvas.draw_rect(Rect2(gold_to, BAR_TOP, width - gold_to, BAR_HEIGHT), Color(0.44, 0.25, 0.13))
	_canvas.draw_rect(Rect2(0.0, BAR_TOP, width, BAR_HEIGHT), Color(0.40, 0.25, 0.14), false, 2.0)

	var label_y := BAR_TOP + BAR_HEIGHT + 18.0
	_canvas.draw_string(font, Vector2(0.0, label_y), "сырой",
		HORIZONTAL_ALIGNMENT_LEFT, gold_from, 13, COL_HINT)
	_canvas.draw_string(font, Vector2(gold_from, label_y), "золото 45–75%",
		HORIZONTAL_ALIGNMENT_CENTER, gold_to - gold_from, 13, COL_HINT)
	_canvas.draw_string(font, Vector2(gold_to, label_y), "подгорело",
		HORIZONTAL_ALIGNMENT_RIGHT, width - gold_to, 13, COL_HINT)

	# Стрелка обжарки и цвет будущих сухарей.
	var x := clampf(_roast / 100.0, 0.0, 1.0) * width
	var arrow := PackedVector2Array([
		Vector2(x, BAR_TOP + 4.0),
		Vector2(x - 9.0, BAR_TOP - 11.0),
		Vector2(x + 9.0, BAR_TOP - 11.0),
	])
	_canvas.draw_colored_polygon(arrow, COL_TEXT)
	_canvas.draw_line(Vector2(x, BAR_TOP - 2.0), Vector2(x, BAR_TOP + BAR_HEIGHT), COL_TEXT, 3.0)
	var center := Vector2(x, BAR_TOP + BAR_HEIGHT * 0.5)
	_canvas.draw_circle(center, 6.0, _bread_color())
	_canvas.draw_arc(center, 6.0, 0.0, TAU, 16, Color(1.0, 0.97, 0.88), 1.5)


func _bread_color() -> Color:
	var raw := Color(0.94, 0.90, 0.74)
	var gold := Color(0.90, 0.64, 0.22)
	var burnt := Color(0.32, 0.19, 0.11)
	if _roast <= GOLD_FROM:
		return raw.lerp(gold, clampf(_roast / GOLD_FROM, 0.0, 1.0))
	return gold.lerp(burnt, clampf((_roast - GOLD_FROM) / (100.0 - GOLD_FROM), 0.0, 1.0))
