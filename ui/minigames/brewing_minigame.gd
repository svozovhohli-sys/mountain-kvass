class_name BrewingMinigame
extends "res://ui/minigames/warm_minigame.gd"
## Варка сусла (котёл): держи огонь и температуру в рабочем диапазоне 88–96 °C
## и мешай, чтобы пена не добежала до края. Огонь — три ступени кнопками
## «+Огонь» / «−Огонь»; «Помешать» сбивает пену.
##
## Ступень 2 держит ~100 °C, ступень 1 — ~60 °C: приходится переключать.
## Пена растёт, когда сусло выше 92 °C, и спадает сама. Пена дошла до края —
## сусло убежало.
##
## Результат: value "ok" — в диапазоне не меньше 60% времени; "weak" — меньше;
## "spilled" — убежало (игра закрывается сразу).

const TEMP_MIN := 88.0
const TEMP_MAX := 96.0
const FOAM_TEMP := 92.0
const ROOM_TEMP := 20.0
const START_TEMP := 40.0
const HEAT_PER_LEVEL := 4.0
const LOSS_RATE := 0.1
const MAX_FIRE := 3
const FOAM_GAIN := 1.0
const FOAM_DECAY := 2.0
const FOAM_SPILL := 100.0
const STIR_DROP := 18.0
const STIR_COOLDOWN := 0.4
const DURATION := 20.0
const OK_RATIO := 0.6
const CANVAS_SIZE := Vector2(400, 160)
const TEMP_SCALE_MAX := 120.0

var _canvas: Control
var _foam_bar: ProgressBar
var _time_bar: ProgressBar
var _fire_minus: Button
var _fire_plus: Button
var _stir_button: Button
var _temp := START_TEMP
var _fire := 1
var _foam := 0.0
var _elapsed := 0.0
var _in_range_time := 0.0
var _stir_cooldown := 0.0
var _bubbles: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()
var _finished := false


func _default_title() -> String:
	return "Варка сусла"


func auto_result() -> Dictionary:
	return {"value": "ok"}


func _build_content(content: VBoxContainer) -> void:
	_rng.randomize()
	_canvas = _make_canvas(CANVAS_SIZE)
	_canvas.draw.connect(_on_pot_draw)
	content.add_child(_canvas)

	_foam_bar = _make_bar(Color(0.86, 0.46, 0.20), FOAM_SPILL)
	content.add_child(_foam_bar)
	_time_bar = _make_bar(Color(0.62, 0.44, 0.22), DURATION)
	content.add_child(_time_bar)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	content.add_child(row)

	_fire_minus = _make_button("−Огонь", Vector2(120, 40))
	_fire_minus.pressed.connect(_change_fire.bind(-1))
	row.add_child(_fire_minus)

	_stir_button = _make_button("Помешать", Vector2(130, 40))
	_stir_button.pressed.connect(_stir)
	row.add_child(_stir_button)

	_fire_plus = _make_button("+Огонь", Vector2(120, 40))
	_fire_plus.pressed.connect(_change_fire.bind(1))
	row.add_child(_fire_plus)


func _on_open() -> void:
	_temp = START_TEMP
	_fire = 1
	_foam = 0.0
	_elapsed = 0.0
	_in_range_time = 0.0
	_stir_cooldown = 0.0
	_bubbles.clear()
	_finished = false
	_foam_bar.value = 0.0
	_time_bar.value = 0.0
	_canvas.queue_redraw()


func _process(delta: float) -> void:
	if not is_open() or _finished:
		return
	_elapsed += delta
	_stir_cooldown = maxf(0.0, _stir_cooldown - delta)

	_temp += (_fire * HEAT_PER_LEVEL - (_temp - ROOM_TEMP) * LOSS_RATE) * delta
	_temp = clampf(_temp, ROOM_TEMP, TEMP_SCALE_MAX)

	var overheat := maxf(_temp - FOAM_TEMP, 0.0)
	_foam = clampf(_foam + (overheat * FOAM_GAIN - FOAM_DECAY) * delta, 0.0, FOAM_SPILL)

	if _in_range(_temp):
		_in_range_time += delta

	_spawn_bubbles(delta)
	_foam_bar.value = _foam
	_time_bar.value = minf(_elapsed, DURATION)
	_update_buttons()
	_update_status()
	_canvas.queue_redraw()

	if _foam >= FOAM_SPILL:
		_finished = true
		_set_status("Сусло убежало!", COL_BAD)
		finish({"value": "spilled", "temp": _temp})
	elif _elapsed >= DURATION:
		_finished = true
		var ratio := _in_range_time / DURATION
		finish({"value": "ok" if ratio >= OK_RATIO else "weak", "temp": _temp})


func _in_range(temp: float) -> bool:
	return temp >= TEMP_MIN and temp <= TEMP_MAX


func _change_fire(step: int) -> void:
	if not is_open() or _finished:
		return
	_fire = clampi(_fire + step, 0, MAX_FIRE)
	_update_buttons()


func _stir() -> void:
	if not is_open() or _finished:
		return
	if _stir_cooldown > 0.0:
		return
	_stir_cooldown = STIR_COOLDOWN
	_foam = maxf(_foam - STIR_DROP, 0.0)
	_update_status()


func _update_buttons() -> void:
	_fire_minus.disabled = _fire <= 0 or _finished
	_fire_plus.disabled = _fire >= MAX_FIRE or _finished


func _update_status() -> void:
	var in_range := _in_range(_temp)
	_set_status("Сусло %d °C · пена %d%% · осталось %d с" % [
		int(round(_temp)), int(round(_foam)), ceili(maxf(DURATION - _elapsed, 0.0)),
	], COL_GOOD if in_range else COL_BAD)


# ---------------------------------------------------------------------------
# Пузырьки и котёл
# ---------------------------------------------------------------------------

func _spawn_bubbles(delta: float) -> void:
	var rate := clampf((_temp - 60.0) / 35.0, 0.0, 1.0) * 7.0 + clampf(_foam / 40.0, 0.0, 1.0) * 5.0
	var count := int(rate * delta) + (1 if _rng.randf() < fmod(rate * delta, 1.0) else 0)
	for i in count:
		var x := _rng.randf_range(72.0, 168.0)
		var y := _rng.randf_range(112.0, 128.0)
		var speed := _rng.randf_range(18.0, 36.0) + clampf(_temp - 80.0, 0.0, 20.0)
		_bubbles.append(Vector3(x, y, speed))
	var alive: Array[Vector3] = []
	for bubble in _bubbles:
		var y := bubble.y - bubble.z * delta
		if y > 64.0:
			alive.append(Vector3(bubble.x, y, bubble.z))
	_bubbles = alive


func _on_pot_draw() -> void:
	var rim := Color(0.58, 0.36, 0.20)
	var copper := Color(0.72, 0.42, 0.22)
	# Котёл: корпус, обод, внутри — сусло, цвет по температуре.
	_canvas.draw_rect(Rect2(40, 46, 160, 92), copper)
	_canvas.draw_rect(Rect2(34, 40, 172, 12), rim)
	_canvas.draw_rect(Rect2(40, 46, 160, 92), rim, false, 3.0)
	var liquid_color := Color(0.93, 0.74, 0.34).lerp(Color(0.62, 0.24, 0.12), clampf((_temp - 40.0) / 60.0, 0.0, 1.0))
	_canvas.draw_rect(Rect2(48, 64, 144, 68), liquid_color)
	for bubble in _bubbles:
		_canvas.draw_arc(Vector2(bubble.x, bubble.y), 3.0, 0.0, TAU, 10, Color(1.0, 0.96, 0.84, 0.85), 1.5)
	# Огонь под котлом: три ступени.
	for i in MAX_FIRE:
		var center := Vector2(78.0 + float(i) * 42.0, 148.0)
		var lit := i < _fire
		_canvas.draw_circle(center, 7.0, Color(1.0, 0.56, 0.14) if lit else Color(0.40, 0.34, 0.30))
		_canvas.draw_circle(center, 3.0, Color(1.0, 0.92, 0.55) if lit else Color(0.40, 0.34, 0.30))

	# Шкала температуры справа.
	var font := ThemeDB.fallback_font
	var scale_left := 226.0
	var scale_width := 160.0
	_canvas.draw_string(font, Vector2(scale_left, 44), "%d °C" % int(round(_temp)),
		HORIZONTAL_ALIGNMENT_LEFT, scale_width, 30, COL_TEXT)
	_canvas.draw_rect(Rect2(scale_left, 80, scale_width, 14), Color(0.86, 0.80, 0.68))
	var band_from := scale_left + scale_width * TEMP_MIN / TEMP_SCALE_MAX
	var band_to := scale_left + scale_width * TEMP_MAX / TEMP_SCALE_MAX
	_canvas.draw_rect(Rect2(band_from, 80, band_to - band_from, 14), Color(0.42, 0.68, 0.36))
	var marker_x := scale_left + scale_width * clampf(_temp, 0.0, TEMP_SCALE_MAX) / TEMP_SCALE_MAX
	_canvas.draw_line(Vector2(marker_x, 74), Vector2(marker_x, 100), COL_TEXT, 3.0)
	_canvas.draw_string(font, Vector2(band_from - 20, 116), "рабочие %d–%d °C" % [int(TEMP_MIN), int(TEMP_MAX)],
		HORIZONTAL_ALIGNMENT_LEFT, 180, 13, COL_HINT)
	_canvas.draw_string(font, Vector2(scale_left, 140), "кипит → пена",
		HORIZONTAL_ALIGNMENT_LEFT, scale_width, 13, COL_HINT)
