class_name FermentingMinigame
extends "res://ui/minigames/warm_minigame.gd"
## Контроль брожения (бочка): квас бродит, пена поднимается волнами, а в бочке
## копится давление. Игра ~15 с.
##
## Механики:
##   1. «Снять пену» (кнопка / Пробел / клик по пене в бочке) — сбивает пену.
##      Бить, когда пены мало — впустую: теряем качество.
##   2. «Сбросить газ» (кнопка / G / клик по клапану сверху бочки) — давление
##      растёт; сброс в зелёной зоне ускоряет брожение и даёт бонус качества,
##      вне зоны — штраф.
##
## Шкалы: брожение (до 100% = готово), пена (100% = перелив), давление
## (красная зона сверху = опасно, при полном давлении — тоже перелив).
##
## Результат: value "optimal" — брожение дошло до 100% без перелива, quality
## 0..1 (бонус за удачный сброс газа, штраф за промахи по пене);
## "over" — перелив (станция отдаст уксус).

const GAME_TIME := 15.0
const PROGRESS_BASE := 100.0 / GAME_TIME
## Ускорение брожения от удачного сброса газа (доля от базовой скорости, на время).
const PROGRESS_BOOST := 1.8
const BOOST_TIME := 2.5

## Пена: базовый рост, рост с брожением, волны (амплитуда и период).
const FOAM_BASE := 6.5
const FOAM_RAMP := 0.05
const WAVE_AMP := 3.5
const WAVE_PERIOD := 2.8
const SKIM_AMOUNT := 22.0
## Пена меньше этого порога при ударе — промах (пустая трата).
const SKIM_MIN := 18.0
const WARN_AT := 80.0
const FOAM_MAX := 100.0
## Вспенивание: короткий всплеск пены, сигнализируется заранее вспышкой.
const SURGE_EVERY_MIN := 3.5
const SURGE_EVERY_MAX := 6.0
const SURGE_WARN := 1.0
const SURGE_AMOUNT := 14.0

## Давление: растёт само, сбрасывается газом. Зелёная зона — сброс удачный.
const PRESSURE_RATE := 14.0
const PRESSURE_VENT := 34.0
const PRESSURE_GREEN := Vector2(48.0, 68.0)
const PRESSURE_MAX := 100.0
## Сброс вне зоны — пена подскакивает и чуть падает качество.
const VENT_MISS_FOAM := 6.0
## Качество стартует с базы; удачный сброс добавляет бонус, промахи снимают.
const QUALITY_BASE := 0.6
const VENT_HIT_QUALITY := 0.08
const VENT_MISS_QUALITY := 0.06
const SKIM_MISS_QUALITY := 0.04
const CANVAS_SIZE := Vector2(300, 190)
const BARREL_LEFT := 60.0
const BARREL_RIGHT := 240.0
const RIM_Y := 40.0
const WORT_Y := 92.0
const FOAM_HEIGHT := 52.0
const VALVE_CENTER := Vector2(150.0, 22.0)
const VALVE_RADIUS := 16.0

const COL_WORT_LIGHT := Color(0.80, 0.52, 0.22)
const COL_WORT_DARK := Color(0.52, 0.28, 0.12)
const COL_FOAM := Color(0.98, 0.93, 0.80)
const COL_WARN := Color(0.80, 0.22, 0.18)

var _canvas: Control
var _progress_bar: ProgressBar
var _foam_bar: ProgressBar
var _pressure_bar: ProgressBar
var _skim_button: Button
var _vent_button: Button
var _progress := 0.0
var _foam := 0.0
var _pressure := 0.0
var _elapsed := 0.0
var _boost_left := 0.0
var _surge_timer := 0.0
var _surge_pending := false
var _surge_flash := 0.0
var _quality := 1.0
var _finished := false
var _flash := 0.0
var _wave_phase := 0.0
var _bubbles: Array[Dictionary] = []
var _bubble_timer := 0.0
var _rng := RandomNumberGenerator.new()


func _default_title() -> String:
	return "Контроль брожения"


func auto_result() -> Dictionary:
	return {"value": "optimal", "quality": 0.7}


func _build_content(content: VBoxContainer) -> void:
	_canvas = _make_canvas(CANVAS_SIZE)
	_canvas.draw.connect(_on_barrel_draw)
	_canvas.gui_input.connect(_on_canvas_gui_input)
	content.add_child(_canvas)

	_progress_bar = _make_bar(Color(0.50, 0.66, 0.30), 100.0)
	content.add_child(_progress_bar)
	_foam_bar = _make_bar(Color(0.86, 0.46, 0.20), FOAM_MAX)
	content.add_child(_foam_bar)
	_pressure_bar = _make_bar(Color(0.45, 0.55, 0.75), PRESSURE_MAX)
	content.add_child(_pressure_bar)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	content.add_child(row)

	_skim_button = _make_button("Снять пену (Пробел)", Vector2(200, 40))
	_skim_button.pressed.connect(_skim)
	row.add_child(_skim_button)

	_vent_button = _make_button("Сбросить газ (G)", Vector2(200, 40))
	_vent_button.pressed.connect(_vent)
	row.add_child(_vent_button)


func _on_open() -> void:
	_progress = 0.0
	_foam = 0.0
	_pressure = 0.0
	_elapsed = 0.0
	_boost_left = 0.0
	_surge_timer = _rng.randf_range(SURGE_EVERY_MIN, SURGE_EVERY_MAX)
	_surge_pending = false
	_surge_flash = 0.0
	_quality = QUALITY_BASE
	_finished = false
	_flash = 0.0
	_wave_phase = 0.0
	_bubbles.clear()
	_bubble_timer = 0.0
	_rng.randomize()
	_progress_bar.value = 0.0
	_foam_bar.value = 0.0
	_pressure_bar.value = 0.0
	_skim_button.disabled = false
	_vent_button.disabled = false
	_hint_label.text = (
		"Пена поднимается волнами — сбивай её (Пробел), пока не перелилась. "
		+ "Давление растёт: сбрасывай газ (G) в зелёной зоне — брожение ускорится."
	)
	_set_status("Следи за пеной и давлением")
	_canvas.queue_redraw()


func _process(delta: float) -> void:
	if not is_open() or _finished:
		return
	_elapsed += delta
	_flash = maxf(_flash - delta, 0.0)
	_surge_flash = maxf(_surge_flash - delta, 0.0)
	_wave_phase += delta * TAU / WAVE_PERIOD
	_update_bubbles(delta)

	# Брожение: базовая скорость плюс ускорение от удачного сброса газа.
	var speed := PROGRESS_BASE
	if _boost_left > 0.0:
		_boost_left = maxf(_boost_left - delta, 0.0)
		speed *= PROGRESS_BOOST
	_progress = minf(_progress + speed * delta, 100.0)

	# Пена растёт и волнами «дышит» — уровень пульсирует, а не растёт ровно.
	var rise := FOAM_BASE + FOAM_RAMP * _progress
	_foam = clampf(_foam + rise * delta, 0.0, FOAM_MAX)

	# Давление растёт, пока не сброшено.
	_pressure = minf(_pressure + PRESSURE_RATE * delta, PRESSURE_MAX)

	# Вспенивание: предупреждение вспышкой, затем короткий всплеск пены.
	_surge_timer -= delta
	if _surge_timer <= SURGE_WARN and not _surge_pending:
		_surge_pending = true
		_surge_flash = SURGE_WARN
	if _surge_timer <= 0.0:
		_surge_pending = false
		_foam = minf(_foam + SURGE_AMOUNT, FOAM_MAX)
		_surge_timer = _rng.randf_range(SURGE_EVERY_MIN, SURGE_EVERY_MAX)
		_flash = 0.4

	_progress_bar.value = _progress
	_foam_bar.value = _foam
	_pressure_bar.value = _pressure

	if _pressure >= PRESSURE_MAX:
		_pressure = PRESSURE_MAX
		_finish_over("Давление сорвало крышку — квас испорчен")
		return
	if _foam >= FOAM_MAX:
		_finish_over("Пена перелилась — квас испорчен")
		return
	if _progress >= 100.0:
		_finish_done()
		return
	if _elapsed >= GAME_TIME:
		# Время вышло, но брожение не дошло до 100% — квас недоброд, не перелив.
		_finish_done()
		return

	_set_status(_status_text(), COL_BAD if _foam >= WARN_AT else COL_TEXT)
	_canvas.queue_redraw()


func _status_text() -> String:
	var left := maxi(int(ceil(GAME_TIME - _elapsed)), 0)
	var mood := "пена у края!" if _foam >= WARN_AT else ("давление растёт" if _pressure >= PRESSURE_GREEN.x else "брожение идёт")
	return "Брожение %d%% · пена %d%% · давление %d%% · %d с · %s" % [
		int(_progress), int(_foam), int(_pressure), left, mood,
	]


func _finish_over(message: String) -> void:
	_set_status(message, COL_BAD)
	_finish_result("over")


func _finish_done() -> void:
	if _progress >= 100.0:
		_set_status("Брожение дошло до 100%", COL_GOOD)
		_finish_result("optimal")
	else:
		_set_status("Время вышло — квас недоброд", COL_BAD)
		_finish_result("under")


func _finish_result(value: String) -> void:
	if _finished:
		return
	_finished = true
	_skim_button.disabled = true
	_vent_button.disabled = true
	var quality := clampf(_quality, 0.0, 1.0)
	if value == "under":
		quality *= 0.6
	finish({
		"value": value,
		"quality": quality,
		"progress": _progress,
	})


# ---------------------------------------------------------------------------
# Ввод
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or _finished:
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var key := (event as InputEventKey).keycode
		if key == KEY_SPACE:
			_skim()
			get_viewport().set_input_as_handled()
			return
		if key == KEY_G:
			_vent()
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)


func _on_canvas_gui_input(event: InputEvent) -> void:
	if not is_open() or _finished:
		return
	if not (event is InputEventMouseButton):
		return
	var button := event as InputEventMouseButton
	if button.button_index != MOUSE_BUTTON_LEFT or not button.pressed:
		return
	if _valve_hit().has_point(button.position):
		_vent()
	elif _foam_hit().has_point(button.position):
		_skim()


func _skim() -> void:
	if not is_open() or _finished:
		return
	if _foam < SKIM_MIN:
		# Бить по пустой пене — теряем качество.
		_quality = maxf(_quality - SKIM_MISS_QUALITY, 0.0)
		_set_status("Пены мало — впустую", COL_BAD)
	else:
		_set_status("Пена снята", COL_GOOD)
	_foam = maxf(_foam - SKIM_AMOUNT, 0.0)
	_flash = 0.15
	_foam_bar.value = _foam
	_canvas.queue_redraw()


func _vent() -> void:
	if not is_open() or _finished:
		return
	var in_green := _pressure >= PRESSURE_GREEN.x and _pressure <= PRESSURE_GREEN.y
	if in_green:
		_pressure = maxf(_pressure - PRESSURE_VENT, 0.0)
		_boost_left = BOOST_TIME
		_quality = minf(_quality + VENT_HIT_QUALITY, 1.0)
		_set_status("Газ сброшен в зелёной зоне — брожение ускорено!", COL_GOOD)
	else:
		_pressure = maxf(_pressure - PRESSURE_VENT * 0.5, 0.0)
		_foam = minf(_foam + VENT_MISS_FOAM, FOAM_MAX)
		_quality = maxf(_quality - VENT_MISS_QUALITY, 0.0)
		_set_status("Газ сброшен мимо зоны — пена поднялась", COL_BAD)
	_flash = 0.2
	_pressure_bar.value = _pressure
	_foam_bar.value = _foam
	_canvas.queue_redraw()


# ---------------------------------------------------------------------------
# Геометрия
# ---------------------------------------------------------------------------

func _valve_hit() -> Rect2:
	return Rect2(VALVE_CENTER - Vector2(VALVE_RADIUS + 6.0, VALVE_RADIUS + 6.0),
		Vector2(VALVE_RADIUS * 2.0 + 12.0, VALVE_RADIUS * 2.0 + 12.0))


func _foam_hit() -> Rect2:
	return Rect2(BARREL_LEFT, RIM_Y, BARREL_RIGHT - BARREL_LEFT, WORT_Y - RIM_Y + FOAM_HEIGHT * 0.5)


func _update_bubbles(delta: float) -> void:
	_bubble_timer -= delta
	if _bubble_timer <= 0.0:
		_bubble_timer = _rng.randf_range(0.12, 0.3)
		var x := _rng.randf_range(BARREL_LEFT + 10.0, BARREL_RIGHT - 10.0)
		_bubbles.append({"pos": Vector2(x, WORT_Y + 4.0), "r": _rng.randf_range(1.5, 3.5)})
	for bubble in _bubbles:
		var pos: Vector2 = bubble["pos"]
		pos.y -= 26.0 * delta
		bubble["pos"] = pos
	for i in range(_bubbles.size() - 1, -1, -1):
		if (_bubbles[i]["pos"] as Vector2).y <= WORT_Y - FOAM_HEIGHT * 0.9:
			_bubbles.remove_at(i)


# ---------------------------------------------------------------------------
# Рисование
# ---------------------------------------------------------------------------

func _on_barrel_draw() -> void:
	var wood := Color(0.62, 0.45, 0.27)
	var stave := Color(0.48, 0.33, 0.19)
	var width := BARREL_RIGHT - BARREL_LEFT
	var bottom := CANVAS_SIZE.y - 6.0

	# Сусло (от уровня WORT_Y вниз): цвет темнеет с брожением.
	var wort_color := COL_WORT_LIGHT.lerp(COL_WORT_DARK, clampf(_progress / 100.0, 0.0, 1.0))
	_canvas.draw_rect(Rect2(BARREL_LEFT + 6.0, WORT_Y, width - 12.0, bottom - WORT_Y), wort_color)
	# Блик на поверхности сусла, немного «дышит» вместе с волной.
	_canvas.draw_line(Vector2(BARREL_LEFT + 10.0, WORT_Y + 2.0),
		Vector2(BARREL_RIGHT - 10.0, WORT_Y + 2.0), wort_color.lightened(0.25), 1.0)

	# Пузырьки внутри кваса.
	for bubble in _bubbles:
		var pos: Vector2 = bubble["pos"]
		_canvas.draw_circle(pos, float(bubble["r"]), Color(1.0, 0.92, 0.7, 0.55))

	# Пена: уровень пульсирует волнами; при вспенивании — ярче.
	var pulse := sin(_wave_phase) * WAVE_AMP * (0.5 + 0.5 * clampf(_foam / FOAM_MAX, 0.0, 1.0))
	var foam_level := clampf(_foam / FOAM_MAX, 0.0, 1.0)
	var foam_top := WORT_Y - FOAM_HEIGHT * foam_level + pulse * (1.0 if foam_level > 0.02 else 0.0)
	foam_top = minf(foam_top, WORT_Y)
	if foam_top < WORT_Y:
		var foam_color := COL_FOAM.lightened(0.15) if _flash > 0.0 else COL_FOAM
		_canvas.draw_rect(Rect2(BARREL_LEFT + 6.0, foam_top, width - 12.0, WORT_Y - foam_top), foam_color)
		# Гребешки пены по верхнему краю.
		var x := BARREL_LEFT + 14.0
		var index := 0
		while x < BARREL_RIGHT - 10.0:
			var bump := 6.0 + float(index % 3) * 2.0 + sin(_wave_phase + float(index)) * 1.2
			_canvas.draw_circle(Vector2(x, foam_top + 2.0), bump, foam_color)
			x += 18.0
			index += 1

	# Линия предупреждения у 80% пены.
	var warn_y := WORT_Y - FOAM_HEIGHT * WARN_AT / FOAM_MAX
	var dash_x := BARREL_LEFT + 6.0
	while dash_x < BARREL_RIGHT - 12.0:
		_canvas.draw_line(Vector2(dash_x, warn_y), Vector2(dash_x + 8.0, warn_y), COL_WARN, 2.0)
		dash_x += 14.0

	# Вспенивание: мигающая подсказка сверху бочки.
	if _surge_flash > 0.0 and int(_wave_phase * 4.0) % 2 == 0:
		_canvas.draw_string(ThemeDB.fallback_font, Vector2(BARREL_LEFT + 10.0, RIM_Y - 10.0),
			"ВСПЕНИВАНИЕ!", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_WARN)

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

	_draw_valve()


## Клапан (газовый затвор) сверху: зелёная зона давления показана на шкале,
## здесь — круглый вентиль, подсвечиваемый при сбросе в зелёной зоне.
func _draw_valve() -> void:
	var in_green := _pressure >= PRESSURE_GREEN.x and _pressure <= PRESSURE_GREEN.y
	var ring := Color(0.30, 0.30, 0.34)
	var hub := Color(0.55, 0.56, 0.60)
	if in_green:
		hub = Color(0.62, 0.88, 0.52)
	elif _pressure > PRESSURE_GREEN.y:
		hub = Color(0.92, 0.48, 0.40)
	_canvas.draw_circle(VALVE_CENTER, VALVE_RADIUS + 2.0, ring)
	_canvas.draw_circle(VALVE_CENTER, VALVE_RADIUS, hub)
	_canvas.draw_circle(VALVE_CENTER, 4.0, ring)
	var spoke := ring
	for i in 4:
		var a := _wave_phase * 0.5 + float(i) * TAU / 4.0
		_canvas.draw_line(VALVE_CENTER, VALVE_CENTER + Vector2(cos(a), sin(a)) * (VALVE_RADIUS - 2.0), spoke, 2.0)
	_canvas.draw_string(ThemeDB.fallback_font, VALVE_CENTER + Vector2(VALVE_RADIUS + 6.0, 4.0),
		"клапан", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_HINT)
