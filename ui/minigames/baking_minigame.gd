class_name BakingMinigame
extends "res://ui/minigames/warm_minigame.gd"
## Выпечка сухарей (печь): стрелка на шкале жара. Держи кнопку или Пробел — жар
## растёт, отпусти — спадает. Удержи стрелку в золотой зоне 3 секунды.
##
## Результат: value "medium" — удержала золото; по таймауту — "light" (жар был
## низко), "dark" (жар был высоко) или "medium", если стрелка стояла в золоте.

const GOLD_FROM := 0.44
const GOLD_TO := 0.62
const HOLD_NEEDED := 3.0
const TIME_LIMIT := 14.0
const RISE_RATE := 0.85
const FALL_RATE := 0.55
const DRIFT_AMP := 0.22
const GAUGE_SIZE := Vector2(400, 92)
const BAR_TOP := 30.0
const BAR_HEIGHT := 30.0

var _canvas: Control
var _hold_button: Button
var _zone_bar: ProgressBar
var _heat := 0.0
var _zone_time := 0.0
var _elapsed := 0.0
var _button_held := false
var _key_held := false
var _finished := false


func _default_title() -> String:
	return "Выпечка сухарей"


func auto_result() -> Dictionary:
	return {"value": "medium"}


func _build_content(content: VBoxContainer) -> void:
	_canvas = _make_canvas(GAUGE_SIZE)
	_canvas.draw.connect(_on_gauge_draw)
	content.add_child(_canvas)

	_zone_bar = _make_bar(Color(0.95, 0.72, 0.18), HOLD_NEEDED)
	content.add_child(_zone_bar)

	_hold_button = _make_button("Держать жар (зажми или Пробел)", Vector2(330, 46))
	_hold_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_hold_button.button_down.connect(func() -> void: _button_held = true)
	_hold_button.button_up.connect(func() -> void: _button_held = false)
	content.add_child(_hold_button)


func _on_open() -> void:
	_heat = 0.0
	_zone_time = 0.0
	_elapsed = 0.0
	_button_held = false
	_key_held = false
	_finished = false
	_zone_bar.value = 0.0
	_canvas.queue_redraw()


## Пробел работает как вторая кнопка «держать». Остальное — базовая обработка (Esc).
func _unhandled_input(event: InputEvent) -> void:
	if is_open() and event is InputEventKey:
		var key := event as InputEventKey
		if key.keycode == KEY_SPACE and not key.is_echo():
			_key_held = key.pressed
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)


func _process(delta: float) -> void:
	if not is_open() or _finished:
		return
	_elapsed += delta
	var time_left := maxf(TIME_LIMIT - _elapsed, 0.0)

	var push := RISE_RATE if (_button_held or _key_held) else -FALL_RATE
	var drift := sin(_elapsed * 1.7) * DRIFT_AMP + sin(_elapsed * 0.63 + 1.0) * DRIFT_AMP * 0.5
	_heat = clampf(_heat + (push + drift) * delta, 0.0, 1.0)

	if _in_gold(_heat):
		_zone_time += delta
	else:
		_zone_time = maxf(0.0, _zone_time - delta * 1.5)
	_zone_bar.value = minf(_zone_time, HOLD_NEEDED)

	if _zone_time >= HOLD_NEEDED:
		_finish_with("medium")
	elif time_left <= 0.0:
		if _in_gold(_heat):
			_finish_with("medium")
		else:
			_finish_with("light" if _heat < GOLD_FROM else "dark")
		return

	var zone_text := "в золоте %.1f / %.0f с" % [_zone_time, HOLD_NEEDED]
	_set_status("Жар %d%% · %s · осталось %d с" % [int(round(_heat * 100.0)), zone_text, ceili(time_left)],
		COL_GOOD if _in_gold(_heat) else COL_TEXT)
	_canvas.queue_redraw()


func _in_gold(heat: float) -> bool:
	return heat >= GOLD_FROM and heat <= GOLD_TO


func _finish_with(value: String) -> void:
	if _finished:
		return
	_finished = true
	finish({"value": value, "heat": _heat})


# ---------------------------------------------------------------------------
# Шкала
# ---------------------------------------------------------------------------

func _on_gauge_draw() -> void:
	var width := GAUGE_SIZE.x
	var font := ThemeDB.fallback_font
	# Три участка: светлая / золото / тёмная.
	_canvas.draw_rect(Rect2(0, BAR_TOP, width * GOLD_FROM, BAR_HEIGHT), Color(0.88, 0.82, 0.64))
	_canvas.draw_rect(Rect2(width * GOLD_FROM, BAR_TOP, width * (GOLD_TO - GOLD_FROM), BAR_HEIGHT),
		Color(0.98, 0.76, 0.22))
	_canvas.draw_rect(Rect2(width * GOLD_TO, BAR_TOP, width * (1.0 - GOLD_TO), BAR_HEIGHT),
		Color(0.56, 0.30, 0.16))
	_canvas.draw_rect(Rect2(0, BAR_TOP, width, BAR_HEIGHT), Color(0.40, 0.25, 0.14), false, 2.0)

	_canvas.draw_string(font, Vector2(0, BAR_TOP + BAR_HEIGHT + 18), "светлая",
		HORIZONTAL_ALIGNMENT_LEFT, width * GOLD_FROM, 13, COL_HINT)
	_canvas.draw_string(font, Vector2(width * GOLD_FROM, BAR_TOP + BAR_HEIGHT + 18), "золото",
		HORIZONTAL_ALIGNMENT_CENTER, width * (GOLD_TO - GOLD_FROM), 13, COL_HINT)
	_canvas.draw_string(font, Vector2(width * GOLD_TO, BAR_TOP + BAR_HEIGHT + 18), "тёмная",
		HORIZONTAL_ALIGNMENT_RIGHT, width * (1.0 - GOLD_TO), 13, COL_HINT)

	# Стрелка жара.
	var x := clampf(_heat, 0.0, 1.0) * width
	var arrow := PackedVector2Array([
		Vector2(x, BAR_TOP + 4.0),
		Vector2(x - 10.0, BAR_TOP - 12.0),
		Vector2(x + 10.0, BAR_TOP - 12.0),
	])
	_canvas.draw_colored_polygon(arrow, COL_TEXT)
	_canvas.draw_line(Vector2(x, BAR_TOP - 2.0), Vector2(x, BAR_TOP + BAR_HEIGHT), COL_TEXT, 3.0)
	_canvas.draw_circle(Vector2(x, BAR_TOP + BAR_HEIGHT * 0.5), 4.0, Color(1.0, 0.97, 0.88))
