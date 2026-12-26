class_name BrewingMinigame
extends "res://ui/minigames/warm_minigame.gd"
## Варка сусла (котёл, вид сверху): зажми ЛКМ внутри котла и води курсором по кругу.
## Ровное помешивание (угловая скорость в спокойном диапазоне) наполняет прогресс
## и плавно темнит сусло — от светлого до янтарного. Слишком быстрое кручение —
## брызги: лёгкое предупреждение и микро-штраф к качеству.
##
## Результат: { "value": "ok" | "weak", "quality": 0..1, "progress": 0..1 }.
## "ok" — прогресс заполнен и качество не ниже OK_QUALITY; "weak" — иначе
## (в том числе время вышло). "spilled" не используется.

const CANVAS_SIZE := Vector2(400, 220)
const POT_CENTER := Vector2(200, 112)
const POT_RADIUS := 80.0
const POT_GRAB_MARGIN := 16.0
const MIN_TURN_RADIUS := 10.0
const CALM_MIN_SPEED := 1.2
const CALM_MAX_SPEED := 4.5
const SPEED_SMOOTH := 8.0
const CALM_NEED := 12.0
const TIME_LIMIT := 35.0
const SPLASH_PENALTY_RATE := 0.02
const MAX_SPLASH_PENALTY := 0.3
const SPLASH_FLASH := 0.6
const OK_QUALITY := 0.5
const BUBBLE_LIFE := 1.2
const BUBBLE_RATE := 2.0
const SPLASH_BUBBLE_RATE := 14.0
const COL_COPPER := Color(0.72, 0.42, 0.22)
const COL_RIM := Color(0.58, 0.36, 0.20)
const COL_LIQUID_LIGHT := Color(0.96, 0.84, 0.46)
const COL_LIQUID_AMBER := Color(0.66, 0.30, 0.06)
const COL_PROGRESS := Color(0.95, 0.78, 0.30)

var _progress_bar: ProgressBar
var _time_bar: ProgressBar
var _canvas: Control
var _progress := 0.0
var _shown_progress := 0.0
var _splash_penalty := 0.0
var _elapsed := 0.0
var _finished := false
var _holding := false
var _has_angle := false
var _last_angle := 0.0
var _speed := 0.0
var _flash := 0.0
var _pointer := POT_CENTER + Vector2(0.0, -40.0)
var _bubbles: Array[Vector3] = []
var _bubble_acc := 0.0
var _rng := RandomNumberGenerator.new()


func _default_title() -> String:
	return "Варка сусла"


func auto_result() -> Dictionary:
	return {"value": "ok", "quality": 1.0}


func _build_content(content: VBoxContainer) -> void:
	_rng.randomize()
	_canvas = _make_canvas(CANVAS_SIZE)
	_canvas.draw.connect(_on_pot_draw)
	_canvas.gui_input.connect(_on_canvas_input)
	content.add_child(_canvas)

	_progress_bar = _make_bar(Color(0.86, 0.66, 0.24), 1.0)
	content.add_child(_progress_bar)
	_time_bar = _make_bar(Color(0.62, 0.44, 0.22), TIME_LIMIT)
	content.add_child(_time_bar)


func _on_open() -> void:
	# Подсказка станции про огонь и температуру к этой игре не относится.
	_hint_label.text = "Зажми ЛКМ внутри котла и крути курсор по кругу — ровно, без брызг."
	_progress = 0.0
	_shown_progress = 0.0
	_splash_penalty = 0.0
	_elapsed = 0.0
	_finished = false
	_holding = false
	_has_angle = false
	_last_angle = 0.0
	_speed = 0.0
	_flash = 0.0
	_pointer = POT_CENTER + Vector2(0.0, -40.0)
	_bubbles.clear()
	_bubble_acc = 0.0
	_progress_bar.value = 0.0
	_time_bar.value = 0.0
	_set_status("Зажми ЛКМ и крути по кругу", COL_TEXT)
	_canvas.queue_redraw()


func _process(delta: float) -> void:
	if not is_open() or _finished:
		return
	_elapsed += delta
	_flash = maxf(0.0, _flash - delta)
	_holding = _holding and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

	var offset := _canvas.get_local_mouse_position() - POT_CENTER
	_pointer = POT_CENTER + offset.limit_length(POT_RADIUS - 6.0)

	# Угловая скорость по кругу: изменение угла за кадр, сглаженное.
	var measuring := false
	var sample := 0.0
	if _holding and offset.length() <= POT_RADIUS + POT_GRAB_MARGIN and offset.length() >= MIN_TURN_RADIUS:
		var angle := offset.angle()
		if _has_angle:
			var step := wrapf(angle - _last_angle, -PI, PI)
			sample = absf(step) / maxf(delta, 0.0001)
			measuring = true
		_last_angle = angle
		_has_angle = true
	else:
		_has_angle = false
	_speed = lerpf(_speed, sample if measuring else 0.0, clampf(delta * SPEED_SMOOTH, 0.0, 1.0))

	var calm := measuring and _speed >= CALM_MIN_SPEED and _speed <= CALM_MAX_SPEED
	var splash := measuring and _speed > CALM_MAX_SPEED
	if calm:
		_progress = minf(_progress + delta / CALM_NEED, 1.0)
	if splash:
		_splash_penalty = minf(_splash_penalty + delta * SPLASH_PENALTY_RATE, MAX_SPLASH_PENALTY)
		_flash = SPLASH_FLASH

	_shown_progress = lerpf(_shown_progress, _progress, clampf(delta * 6.0, 0.0, 1.0))
	_spawn_bubbles(delta, splash)
	_progress_bar.value = _progress
	_time_bar.value = minf(_elapsed, TIME_LIMIT)
	_update_status(calm, splash, measuring)
	_canvas.queue_redraw()

	if _progress >= 1.0:
		_complete(true)
	elif _elapsed >= TIME_LIMIT:
		_complete(false)


func _complete(filled: bool) -> void:
	_finished = true
	var quality := clampf(1.0 - _splash_penalty, 0.0, 1.0)
	var ok := filled and quality >= OK_QUALITY
	_set_status("Готово! Качество %d%%" % int(round(quality * 100.0)) if filled
		else "Время вышло: качество %d%%" % int(round(quality * 100.0)),
		COL_GOOD if ok else COL_BAD)
	finish({"value": "ok" if ok else "weak", "quality": quality, "progress": _progress})


func _on_canvas_input(event: InputEvent) -> void:
	if _finished or not is_open():
		return
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		if button.pressed:
			_holding = (button.position - POT_CENTER).length() <= POT_RADIUS + POT_GRAB_MARGIN
		else:
			_holding = false
		_has_angle = false


func _update_status(calm: bool, splash: bool, measuring: bool) -> void:
	var quality := int(round(clampf(1.0 - _splash_penalty, 0.0, 1.0) * 100.0))
	var left := ceili(maxf(TIME_LIMIT - _elapsed, 0.0))
	if not _holding:
		_set_status("Зажми ЛКМ и крути по кругу · осталось %d с" % left, COL_TEXT)
	elif splash:
		_set_status("Брызги! Помедленнее · качество %d%%" % quality, COL_BAD)
	elif calm:
		_set_status("Ровно: %d%% · качество %d%% · осталось %d с" % [
			int(round(_progress * 100.0)), quality, left,
		], COL_GOOD)
	elif measuring and _speed < CALM_MIN_SPEED:
		_set_status("Крути бодрее, ровным кругом · осталось %d с" % left, COL_TEXT)
	else:
		_set_status("Крути по кругу внутри котла · осталось %d с" % left, COL_TEXT)


# ---------------------------------------------------------------------------
# Пузырьки и котёл
# ---------------------------------------------------------------------------

func _spawn_bubbles(delta: float, burst: bool) -> void:
	_bubble_acc += (BUBBLE_RATE + (SPLASH_BUBBLE_RATE if burst else 0.0)) * delta
	while _bubble_acc >= 1.0:
		_bubble_acc -= 1.0
		var angle := _rng.randf_range(0.0, TAU)
		var radius := sqrt(_rng.randf()) * POT_RADIUS * 0.85
		var pos := POT_CENTER + Vector2(cos(angle), sin(angle)) * radius
		_bubbles.append(Vector3(pos.x, pos.y, 0.0))
	var alive: Array[Vector3] = []
	for bubble in _bubbles:
		var age := bubble.z + delta
		if age < BUBBLE_LIFE:
			alive.append(Vector3(bubble.x, bubble.y, age))
	_bubbles = alive


func _on_pot_draw() -> void:
	var font := ThemeDB.fallback_font
	# Тень, корпус котла и обод (вид сверху).
	_canvas.draw_circle(POT_CENTER + Vector2(0.0, 6.0), POT_RADIUS + 14.0, Color(0.0, 0.0, 0.0, 0.18))
	_canvas.draw_circle(POT_CENTER, POT_RADIUS + 14.0, COL_COPPER)
	_canvas.draw_arc(POT_CENTER, POT_RADIUS + 14.0, 0.0, TAU, 64, COL_RIM, 3.0)
	# Сусло: светлое → янтарное по прогрессу.
	var liquid := COL_LIQUID_LIGHT.lerp(COL_LIQUID_AMBER, _shown_progress)
	_canvas.draw_circle(POT_CENTER, POT_RADIUS, liquid)
	_canvas.draw_arc(POT_CENTER, POT_RADIUS - 6.0, PI * 1.1, PI * 1.6, 24, Color(1.0, 1.0, 1.0, 0.18), 4.0)
	# Пузырьки.
	for bubble in _bubbles:
		var fade := 1.0 - bubble.z / BUBBLE_LIFE
		_canvas.draw_arc(Vector2(bubble.x, bubble.y), 3.0, 0.0, TAU, 10,
			Color(1.0, 0.97, 0.88, 0.85 * fade), 1.5)
	# Кольцо прогресса вокруг котла.
	if _shown_progress > 0.0:
		_canvas.draw_arc(POT_CENTER, POT_RADIUS + 22.0, -PI * 0.5, -PI * 0.5 + TAU * _shown_progress,
			64, COL_PROGRESS, 5.0)
	# Ложка: голова под курсором, ручка — наружу от центра.
	var dir := (_pointer - POT_CENTER).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.UP
	var alpha := 1.0 if _holding else 0.55
	_canvas.draw_line(_pointer, _pointer + dir * 30.0, Color(0.45, 0.30, 0.16, alpha), 5.0)
	_canvas.draw_circle(_pointer, 9.0, Color(0.70, 0.52, 0.30, alpha))
	# Предупреждение о брызгах (короткая вспышка).
	if _flash > 0.0:
		_canvas.draw_string(font, POT_CENTER + Vector2(-44.0, 6.0), "Брызги!",
			HORIZONTAL_ALIGNMENT_LEFT, 110, 18, COL_BAD)
