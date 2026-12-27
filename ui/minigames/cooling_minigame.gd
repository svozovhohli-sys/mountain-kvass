class_name CoolingMinigame
extends "res://ui/minigames/warm_minigame.gd"
## Охлаждение сусла: термометр стартует с температуры партии (context["temp"],
## по умолчанию 90 °C). Кнопка «Размешать / Остудить» сбивает температуру на
## ~4–5 °C, сусло остывает и само, но медленно.
## Удержи температуру в коридоре 22–28 °C одну секунду — и сусло готово к бочке.
##
## Результат: value "ok" + temp (поймал коридор); value "cold" + temp —
## перестудил ниже 20 °C. Станция ставит температуру партии из результата.

const START_TEMP := 90.0
const CORRIDOR_MIN := 22.0
const CORRIDOR_MAX := 28.0
const COLD_LIMIT := 20.0
const HOLD_NEEDED := 1.0
const PASSIVE_RATE := 0.9
const STIR_DROP := 4.5
const STIR_JITTER := 1.0
const SCALE_MIN := 15.0
const SCALE_MAX := 95.0
## Низ колбы термометра — TUBE_BOTTOM + 10 (центр) + 14 (радиус) = 152,
## поэтому высота холста 168: колба не обрезается снизу.
const CANVAS_SIZE := Vector2(400, 168)
const TUBE_X := 92.0
const TUBE_WIDTH := 22.0
const TUBE_TOP := 12.0
const TUBE_BOTTOM := 128.0

var _canvas: Control
var _stir_button: Button
var _hold_bar: ProgressBar
var _temp := START_TEMP
var _hold := 0.0
var _stirs := 0
var _finished := false
var _rng := RandomNumberGenerator.new()


func _default_title() -> String:
	return "Охлаждение сусла"


func auto_result() -> Dictionary:
	# Headless: станция делает обычное «размешать» (−8 °C), см. BoilerStation.
	return {"kind": "cool"}


func _build_content(content: VBoxContainer) -> void:
	_rng.randomize()
	_canvas = _make_canvas(CANVAS_SIZE)
	_canvas.draw.connect(_on_thermo_draw)
	content.add_child(_canvas)

	_hold_bar = _make_bar(Color(0.36, 0.62, 0.34), HOLD_NEEDED)
	content.add_child(_hold_bar)

	_stir_button = _make_button("Размешать / Остудить", Vector2(260, 46))
	_stir_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_stir_button.pressed.connect(_stir)
	content.add_child(_stir_button)


func _on_open() -> void:
	# Термометр стартует с реальной температуры партии, а не всегда с 90 °C.
	_temp = clampf(float(context.get("temp", START_TEMP)), 0.0, START_TEMP)
	_hold = 0.0
	_stirs = 0
	_finished = false
	_hold_bar.value = 0.0
	_canvas.queue_redraw()


func _process(delta: float) -> void:
	if not is_open() or _finished:
		return
	_temp = maxf(_temp - PASSIVE_RATE * delta, 0.0)

	if _in_corridor(_temp):
		_hold += delta
	else:
		_hold = 0.0
	_hold_bar.value = minf(_hold, HOLD_NEEDED)

	if _hold >= HOLD_NEEDED:
		_set_status("Сусло готово к бочке!", COL_GOOD)
		_finish("ok")
	elif _temp < COLD_LIMIT:
		_set_status("Перестудили...", COL_BAD)
		_finish("cold")
	else:
		_set_status(_status_text(), COL_GOOD if _in_corridor(_temp) else COL_TEXT)
	_canvas.queue_redraw()


func _in_corridor(temp: float) -> bool:
	return temp >= CORRIDOR_MIN and temp <= CORRIDOR_MAX


func _stir() -> void:
	if not is_open() or _finished:
		return
	_stirs += 1
	_temp -= STIR_DROP + _rng.randf_range(-STIR_JITTER, STIR_JITTER)


func _status_text() -> String:
	if _in_corridor(_temp):
		return "В коридоре — держи ещё %.1f с" % maxf(HOLD_NEEDED - _hold, 0.0)
	if _temp > CORRIDOR_MAX:
		return "Ещё остудить: %.1f °C · взмахов: %d" % [_temp, _stirs]
	return "Перестуживаешь — осторожнее"


func _finish(value: String) -> void:
	_finished = true
	finish({"kind": "cool", "value": value, "temp": _temp})


# ---------------------------------------------------------------------------
# Термометр
# ---------------------------------------------------------------------------

func _y_for(temp: float) -> float:
	var t := clampf((temp - SCALE_MIN) / (SCALE_MAX - SCALE_MIN), 0.0, 1.0)
	return TUBE_BOTTOM - t * (TUBE_BOTTOM - TUBE_TOP)


func _on_thermo_draw() -> void:
	var font := ThemeDB.fallback_font
	var glass := Color(0.90, 0.86, 0.76)
	var half := TUBE_WIDTH * 0.5
	var bulb_center := Vector2(TUBE_X, TUBE_BOTTOM + 10.0)

	# Стекло трубки и колба.
	_canvas.draw_rect(Rect2(TUBE_X - half, TUBE_TOP, TUBE_WIDTH, TUBE_BOTTOM - TUBE_TOP + 4.0), glass)
	_canvas.draw_rect(Rect2(TUBE_X - half, TUBE_TOP, TUBE_WIDTH, TUBE_BOTTOM - TUBE_TOP + 4.0),
		Color(0.45, 0.32, 0.20), false, 2.0)

	# Коридор 22–28 °C — зелёная полоса поверх стекла.
	var corridor_top := _y_for(CORRIDOR_MAX)
	var corridor_bottom := _y_for(CORRIDOR_MIN)
	_canvas.draw_rect(Rect2(TUBE_X - half - 8.0, corridor_top, TUBE_WIDTH + 16.0, corridor_bottom - corridor_top),
		Color(0.42, 0.68, 0.36, 0.45))

	# Ртуть: цвет от горячего к холодному.
	var mercury_color := Color(0.80, 0.30, 0.18).lerp(Color(0.30, 0.52, 0.78),
		clampf((90.0 - _temp) / 70.0, 0.0, 1.0))
	var level := _y_for(_temp)
	_canvas.draw_rect(Rect2(TUBE_X - half + 4.0, level, TUBE_WIDTH - 8.0, TUBE_BOTTOM - level + 4.0), mercury_color)
	_canvas.draw_circle(bulb_center, 14.0, mercury_color)
	_canvas.draw_arc(bulb_center, 14.0, 0.0, TAU, 24, Color(0.45, 0.32, 0.20), 2.0)

	# Деления: 90, 60, 30.
	for mark in [90.0, 60.0, 30.0]:
		var y := _y_for(mark)
		_canvas.draw_line(Vector2(TUBE_X + half + 4.0, y), Vector2(TUBE_X + half + 14.0, y), COL_HINT, 2.0)
		_canvas.draw_string(font, Vector2(TUBE_X + half + 18.0, y + 5.0), "%d°" % int(mark),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COL_HINT)

	# Крупное число справа.
	var color := COL_GOOD if _in_corridor(_temp) else COL_TEXT
	_canvas.draw_string(font, Vector2(190, 70), "%.1f °C" % _temp,
		HORIZONTAL_ALIGNMENT_LEFT, 200, 34, color)
	_canvas.draw_string(font, Vector2(190, 100), "цель 22–28 °C",
		HORIZONTAL_ALIGNMENT_LEFT, 200, 14, COL_HINT)
