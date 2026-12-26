class_name PackingDozenMinigame
extends "res://ui/minigames/warm_minigame.gd"
## «Дюжина» (сборка ящика на 12 бутылок): бутылки по одной приходят в руки,
## каждую ставь в свободный слот ящика 4×3. Высокие лучше в среднем ряду,
## низкие — у краёв. Качество — среднее совпадение по всем 12 бутылкам (0..1).
##
## Без таймера и штрафов: ошибку можно вернуть — правый клик или Backspace
## (кнопка «Вернуть последнюю» делает то же). Свободные слоты, подходящие
## бутылке в руках, подсвечены.
##
## Результат: сигнал `completed(quality: float)` и `finished({"value": "ok", "quality": q})`.
## Ящик засчитывается всегда; q округлён до сотых и нужен станции для цены.

signal completed(quality: float)

const DOZEN := 12
const COLS := 4
const ROWS := 3
const MATCH_SCORE := 1.0
const MISS_SCORE := 0.6
const HINT := "Ставь бутылку в свободный слот. Высокие — в средний ряд, низкие — к краям. Ошибиться можно: правый клик или Backspace вернут последнюю."
const CANVAS_SIZE := Vector2(400, 210)
const CRATE_LEFT := 40.0
const CRATE_TOP := 56.0
const CRATE_WIDTH := 320.0
const CRATE_HEIGHT := 150.0
const SLOT_WIDTH := 68.0
const SLOT_HEIGHT := 38.0
const SLOT_GAP := 8.0

var _canvas: Control
var _undo_button: Button
var _queue: Array[bool] = []  # true — высокая бутылка, по порядку
var _placed: Array[int] = []  # слот для каждой уложенной бутылки, по порядку
var _done := false
var _rng := RandomNumberGenerator.new()


func _default_title() -> String:
	return "Сборка ящика «Дюжина»"


func auto_result() -> Dictionary:
	return {"value": "ok", "quality": 0.8}


func _build_content(content: VBoxContainer) -> void:
	_rng.randomize()
	_canvas = _make_canvas(CANVAS_SIZE)
	_canvas.draw.connect(_on_crate_draw)
	_canvas.gui_input.connect(_on_field_input)
	content.add_child(_canvas)

	_undo_button = _make_button("Вернуть последнюю (ПКМ)", Vector2(240, 40))
	_undo_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_undo_button.pressed.connect(_undo)
	content.add_child(_undo_button)


func _on_open() -> void:
	if not context.has("hint"):
		_hint_label.text = HINT
	_queue.clear()
	for i in DOZEN:
		_queue.append(_rng.randf() < 0.5)
	_placed.clear()
	_done = false
	_update_status()
	_canvas.queue_redraw()


## Backspace возвращает последнюю бутылку. Остальное — базовая обработка (Esc).
func _unhandled_input(event: InputEvent) -> void:
	if is_open() and not _done and event is InputEventKey:
		var key := event as InputEventKey
		if key.keycode == KEY_BACKSPACE and key.pressed and not key.is_echo():
			_undo()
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
	if not click.pressed:
		return
	get_viewport().set_input_as_handled()
	if click.button_index == MOUSE_BUTTON_RIGHT:
		_undo()
	elif click.button_index == MOUSE_BUTTON_LEFT:
		var slot := _slot_at(click.position)
		if slot >= 0 and not _placed.has(slot):
			_place(slot)


func _place(slot: int) -> void:
	_placed.append(slot)
	if _placed.size() >= DOZEN:
		_complete()
	else:
		_update_status()
	_canvas.queue_redraw()


func _undo() -> void:
	if _done:
		return
	if _placed.is_empty():
		_set_status("Ящик пуст — возвращать нечего")
		return
	_placed.pop_back()
	_update_status()
	_canvas.queue_redraw()


func _complete() -> void:
	if _done:
		return
	_done = true
	_undo_button.disabled = true
	var quality := snappedf(_quality(), 0.01)
	_set_status("Ящик собран! Качество %d%%" % int(round(quality * 100.0)), COL_GOOD)
	completed.emit(quality)
	finish({"value": "ok", "quality": quality})


func _update_status() -> void:
	_undo_button.disabled = _placed.is_empty()
	if _placed.is_empty():
		_set_status("Уложено 0 из %d · начни с бутылки в руках" % DOZEN)
		return
	_set_status("Уложено %d из %d · качество %d%%" % [
		_placed.size(), DOZEN, int(round(_quality() * 100.0)),
	])


## Среднее совпадение уложенных бутылок с их рядами (0..1).
func _quality() -> float:
	if _placed.is_empty():
		return 0.0
	var total := 0.0
	for i in _placed.size():
		total += _slot_score(_placed[i], _queue[i])
	return total / float(_placed.size())


func _slot_score(slot: int, tall: bool) -> float:
	var row := floori(float(slot) / float(COLS))
	var middle := row == ROWS / 2
	return MATCH_SCORE if middle == tall else MISS_SCORE


func _hand_tall() -> bool:
	return _queue[_placed.size()] if _placed.size() < DOZEN else false


# ---------------------------------------------------------------------------
# Ящик и слоты
# ---------------------------------------------------------------------------

func _slot_rect(index: int) -> Rect2:
	var col := index % COLS
	var row := floori(float(index) / float(COLS))
	var x := CRATE_LEFT + 12.0 + float(col) * (SLOT_WIDTH + SLOT_GAP)
	var y := CRATE_TOP + 10.0 + float(row) * (SLOT_HEIGHT + SLOT_GAP)
	return Rect2(x, y, SLOT_WIDTH, SLOT_HEIGHT)


func _slot_at(point: Vector2) -> int:
	for i in DOZEN:
		if _slot_rect(i).has_point(point):
			return i
	return -1


func _on_crate_draw() -> void:
	var font := ThemeDB.fallback_font
	var wood := Color(0.62, 0.45, 0.27)
	var inside := Color(0.47, 0.33, 0.20)
	var crate := Rect2(CRATE_LEFT, CRATE_TOP, CRATE_WIDTH, CRATE_HEIGHT)
	_canvas.draw_rect(crate, inside)
	_canvas.draw_rect(crate, wood, false, 4.0)

	# Бутылка в руках и подсказка, куда её ставить.
	if not _done and _placed.size() < DOZEN:
		var tall := _hand_tall()
		_draw_bottle(Vector2(96.0, 30.0), tall)
		_canvas.draw_string(font, Vector2(140.0, 36.0),
			"в руках: высокая — в средний ряд" if tall else "в руках: низкая — к краям",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, COL_TEXT)

	for i in DOZEN:
		var rect := _slot_rect(i)
		var bg := Color(0.36, 0.25, 0.15)
		# Подсветка слотов, куда подходит бутылка в руках.
		if not _done and not _placed.has(i) and _slot_score(i, _hand_tall()) >= MATCH_SCORE:
			bg = Color(0.50, 0.40, 0.24)
		_canvas.draw_rect(rect, bg)
		_canvas.draw_rect(rect, Color(0.24, 0.16, 0.09), false, 2.0)
		if _placed.has(i):
			_draw_bottle(rect.get_center(), _queue[_placed.find(i)])


func _draw_bottle(center: Vector2, tall: bool) -> void:
	var glass := Color(0.27, 0.45, 0.22) if tall else Color(0.62, 0.35, 0.16)
	var outline := Color(0.14, 0.10, 0.06)
	var height := 34.0 if tall else 24.0
	var width := 16.0 if tall else 22.0
	var neck := 8.0
	var top := center.y - height * 0.5
	_canvas.draw_rect(Rect2(center.x - 3.0, top, 6.0, neck), glass)
	_canvas.draw_rect(Rect2(center.x - width * 0.5, top + neck, width, height - neck), glass)
	_canvas.draw_rect(Rect2(center.x - width * 0.5 + 3.0, top + neck + 4.0, 3.0, height - neck - 8.0),
		Color(1.0, 1.0, 1.0, 0.35))
	_canvas.draw_rect(Rect2(center.x - width * 0.5, top + neck, width, height - neck), outline, false, 1.5)
