class_name SmokyHoneyMinigame
extends "res://ui/minigames/warm_minigame.gd"
## «Дымок и соты» (пасека): дымарём успокаиваем пчёл. Стрелка «гула» плавно ходит
## туда-обратно; когда она в зелёной зоне по центру — дыми (кнопка или Пробел).
## Нужно 4 ступени. Поспешил — пчёлы зашумели, ступень не засчитывается, пробуй снова.
## Ошибки мягко снижают качество, партия не срывается. Без таймера и укусов.
##
## Результат: сигнал `completed(quality: float)` и `finished({"value": "ok", "quality": q})`.
## q округлён до сотых: 1.0 без промахов; «почти» −0.03, промах −0.05; не ниже 0.5.

signal completed(quality: float)

const LEVELS := 4
const GOOD_RANGE := 0.10  # |гул − центр| ≤ 0.10 — ровный гул
const OK_RANGE := 0.25  # ≤ 0.25 — терпимо, засчитывается с небольшим штрафом
const OK_PENALTY := 0.03
const MISS_PENALTY := 0.05
const MIN_QUALITY := 0.5
const BASE_SPEED := 1.6
const SPEED_STEP := 0.3
const HINT := "Дымок успокаивает пчёл. Следи за стрелкой гула: когда она в зелёной зоне по центру — дыми (кнопка или Пробел). Поспешил — пчёлы зашумят, попробуй ещё раз: партия не сорвётся, качество просто чуть ниже."
const CANVAS_SIZE := Vector2(400, 150)
const GAUGE_LEFT := 30.0
const GAUGE_TOP := 52.0
const GAUGE_WIDTH := 340.0
const GAUGE_HEIGHT := 26.0

var _canvas: Control
var _puff_button: Button
var _level := 0
var _penalty := 0.0
var _phase := 0.0
var _done := false


func _default_title() -> String:
	return "Дымок и соты"


func auto_result() -> Dictionary:
	return {"value": "ok", "quality": 0.8}


## Тайминговая игра: в headless не открывается, сразу берётся auto_result().
func skip_in_headless() -> bool:
	return true


func _build_content(content: VBoxContainer) -> void:
	_canvas = _make_canvas(CANVAS_SIZE)
	_canvas.draw.connect(_on_hive_draw)
	_canvas.gui_input.connect(_on_field_input)
	content.add_child(_canvas)

	_puff_button = _make_button("Дымить (Пробел)", Vector2(240, 40))
	_puff_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_puff_button.pressed.connect(_puff)
	content.add_child(_puff_button)


func _on_open() -> void:
	if not context.has("hint"):
		_hint_label.text = HINT
	_level = 0
	_penalty = 0.0
	_phase = 0.0
	_done = false
	_puff_button.disabled = false
	_set_status("Ступень 1 из %d · жди ровного гула и дыми" % LEVELS)
	_canvas.queue_redraw()


func _process(delta: float) -> void:
	if not is_open() or _done:
		return
	_phase += delta * (BASE_SPEED + SPEED_STEP * float(_level))
	_canvas.queue_redraw()


## Пробел — дымить. Остальное — базовая обработка (Esc).
func _unhandled_input(event: InputEvent) -> void:
	if is_open() and not _done and event is InputEventKey:
		var key := event as InputEventKey
		if key.keycode == KEY_SPACE and key.pressed and not key.is_echo():
			_puff()
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)


# ---------------------------------------------------------------------------
# Ход игры
# ---------------------------------------------------------------------------

func _on_field_input(event: InputEvent) -> void:
	if _done or not is_open():
		return
	if not (event is InputEventMouseButton):
		return
	var click := event as InputEventMouseButton
	if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		_puff()


func _puff() -> void:
	if _done or not is_open():
		return
	var offset := absf(_hum() - 0.5)
	if offset <= GOOD_RANGE:
		_advance("Ровный гул: рамка пошла легко.")
	elif offset <= OK_RANGE:
		_penalty += OK_PENALTY
		_advance("Почти ровно: рамку тянем, чуть шумно.")
	else:
		_penalty += MISS_PENALTY
		_set_status("Поспешил: пчёлы зашумели, рамка подалась назад. Подожди ровного гула.", COL_BAD)
		_canvas.queue_redraw()


func _advance(note: String) -> void:
	_level += 1
	if _level >= LEVELS:
		_complete()
		return
	_set_status("%s · ступень %d из %d" % [note, _level + 1, LEVELS])
	_canvas.queue_redraw()


func _complete() -> void:
	if _done:
		return
	_done = true
	_puff_button.disabled = true
	var quality := snappedf(clampf(1.0 - _penalty, MIN_QUALITY, 1.0), 0.01)
	_set_status("Соты закрыты, мёд в рамках! Качество %d%%" % int(round(quality * 100.0)), COL_GOOD)
	_canvas.queue_redraw()
	completed.emit(quality)
	finish({"value": "ok", "quality": quality})


## Уровень гула 0..1: 0.5 — центр, ровный гул.
func _hum() -> float:
	return 0.5 + 0.5 * sin(_phase)


# ---------------------------------------------------------------------------
# Рисование
# ---------------------------------------------------------------------------

func _zone_rect(half_range: float) -> Rect2:
	return Rect2(GAUGE_LEFT + (0.5 - half_range) * GAUGE_WIDTH, GAUGE_TOP,
		half_range * 2.0 * GAUGE_WIDTH, GAUGE_HEIGHT)


func _on_hive_draw() -> void:
	var font := ThemeDB.fallback_font
	_canvas.draw_rect(Rect2(Vector2.ZERO, CANVAS_SIZE), Color(0.97, 0.87, 0.52))
	_canvas.draw_string(font, Vector2(GAUGE_LEFT, 24.0),
		"Гул пчёл: зелёный — ровно, жёлтый — терпимо",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, COL_TEXT)

	var track := Rect2(GAUGE_LEFT, GAUGE_TOP, GAUGE_WIDTH, GAUGE_HEIGHT)
	_canvas.draw_rect(track, Color(0.42, 0.30, 0.14))
	_canvas.draw_rect(_zone_rect(OK_RANGE), Color(0.86, 0.78, 0.35))
	_canvas.draw_rect(_zone_rect(GOOD_RANGE), Color(0.55, 0.75, 0.38))
	_canvas.draw_rect(track, Color(0.25, 0.16, 0.08), false, 2.0)

	# Стрелка гула и дымок над ней.
	var hum := _hum()
	var x := GAUGE_LEFT + hum * GAUGE_WIDTH
	for k in 3:
		_canvas.draw_circle(Vector2(x, GAUGE_TOP - 14.0 - float(k) * 12.0), 5.0 + float(k) * 2.0,
			Color(0.50, 0.50, 0.50, 0.25))
	_canvas.draw_rect(Rect2(x - 2.0, GAUGE_TOP - 6.0, 4.0, GAUGE_HEIGHT + 12.0), COL_TEXT)

	# Ступени: закрашенные — пройденные.
	for k in LEVELS:
		var center := Vector2(CANVAS_SIZE.x * 0.5 - float(LEVELS - 1) * 22.0 + float(k) * 44.0, 118.0)
		var filled := Color(0.86, 0.60, 0.18) if k < _level else Color(0.80, 0.70, 0.45)
		_canvas.draw_circle(center, 9.0, filled)
		_canvas.draw_circle(center, 9.0, COL_TEXT, false, 1.5)
