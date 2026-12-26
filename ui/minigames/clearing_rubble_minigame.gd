class_name ClearingRubbleMinigame
extends "res://ui/minigames/warm_minigame.gd"
## «Завал» (разбор кучи брёвен ломом): брёвна лежат в три ряда, верхний ряд — сверху.
## Убирать можно только брёвна верхнего оставшегося ряда; подсвеченные брёвна — доступные.
## Ошибка ничего не ломает: куча просто осядет, попробуй другое. Штраф за ошибки
## мягкий (только качество), до провала не доходит. Возврат последнего хода — правый клик
## или Backspace (кнопка «Вернуть последнее» делает то же). Без таймера.
##
## Результат: сигнал `completed(quality: float)` и `finished({"value": "ok", "quality": q})`.
## q округлён до сотых: 1.0 без ошибок, каждая ошибка −0.05, но не ниже 0.75.

signal completed(quality: float)

const HINT := "Разбирай завал сверху вниз: подсвеченные брёвна можно брать, остальные держит верхний ряд. Ошибка ничего не ломает — куча просто осядет. Вернуть последнее: правый клик или Backspace."
const CANVAS_SIZE := Vector2(400, 210)
const LOG_HEIGHT := 40.0
const ROW_Y := [28.0, 86.0, 144.0]
const MISS_PENALTY := 0.05
const MIN_QUALITY := 0.75
## Брёвна: ряд (0 — верхний), левый край, ширина и находка под ним.
const LOGS := [
	{"row": 0, "x": 90.0, "width": 150.0, "find": "пуговица"},
	{"row": 0, "x": 250.0, "width": 130.0, "find": "горсть гвоздей"},
	{"row": 1, "x": 40.0, "width": 120.0, "find": "билет на ярмарку"},
	{"row": 1, "x": 170.0, "width": 110.0, "find": "ржавая ложка"},
	{"row": 1, "x": 285.0, "width": 100.0, "find": "засохший мох"},
	{"row": 2, "x": 60.0, "width": 150.0, "find": "синяя бусина"},
	{"row": 2, "x": 220.0, "width": 140.0, "find": "обрывок письма"},
]

var _canvas: Control
var _undo_button: Button
var _removed: Array[int] = []  # порядок снятых брёвен, для «вернуть»
var _mistakes := 0
var _bad_index := -1  # бревно, по которому кликнули не вовремя (подсвечивается красным)
var _done := false


func _default_title() -> String:
	return "Завал"


func auto_result() -> Dictionary:
	return {"value": "ok", "quality": 0.8}


func _build_content(content: VBoxContainer) -> void:
	_canvas = _make_canvas(CANVAS_SIZE)
	_canvas.draw.connect(_on_pile_draw)
	_canvas.gui_input.connect(_on_field_input)
	content.add_child(_canvas)

	_undo_button = _make_button("Вернуть последнее (ПКМ)", Vector2(240, 40))
	_undo_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_undo_button.pressed.connect(_undo)
	content.add_child(_undo_button)


func _on_open() -> void:
	if not context.has("hint"):
		_hint_label.text = HINT
	_removed.clear()
	_mistakes = 0
	_bad_index = -1
	_done = false
	_update_status()
	_canvas.queue_redraw()


## Backspace возвращает последнее бревно. Остальное — базовая обработка (Esc).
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
		_pull_at(click.position)


func _pull_at(point: Vector2) -> void:
	var index := _log_at(point)
	if index < 0:
		return
	if _is_available(index):
		_remove(index)
	else:
		_mistakes += 1
		_bad_index = index
		_set_status("Это бревно держит верхний ряд. Куча осела — попробуй другое.", COL_BAD)
		_canvas.queue_redraw()


func _remove(index: int) -> void:
	_removed.append(index)
	_bad_index = -1
	if _removed.size() >= LOGS.size():
		_complete()
		return
	var found := String(LOGS[index]["find"])
	_update_status()
	_set_status("Найдено под брёвном: %s. %s" % [found, _status_text()])
	_canvas.queue_redraw()


func _undo() -> void:
	if _done:
		return
	if _removed.is_empty():
		_set_status("Завал цел — возвращать нечего")
		return
	_removed.pop_back()
	_bad_index = -1
	_update_status()
	_canvas.queue_redraw()


func _complete() -> void:
	if _done:
		return
	_done = true
	_undo_button.disabled = true
	_bad_index = -1
	var quality := snappedf(clampf(1.0 - MISS_PENALTY * float(_mistakes), MIN_QUALITY, 1.0), 0.01)
	_set_status("Завал разобран! Аккуратность %d%%" % int(round(quality * 100.0)), COL_GOOD)
	_canvas.queue_redraw()
	completed.emit(quality)
	finish({"value": "ok", "quality": quality})


func _update_status() -> void:
	_undo_button.disabled = _removed.is_empty()
	_set_status(_status_text())


func _status_text() -> String:
	return "Убрано %d из %d · сначала верхний ряд" % [_removed.size(), LOGS.size()]


## Брёвна доступны, только если их ряд — самый верхний из оставшихся.
func _top_row() -> int:
	var top := 99
	for i in LOGS.size():
		if not _removed.has(i):
			top = mini(top, int(LOGS[i]["row"]))
	return top


func _is_available(index: int) -> bool:
	return not _removed.has(index) and int(LOGS[index]["row"]) == _top_row()


# ---------------------------------------------------------------------------
# Кучи и брёвна
# ---------------------------------------------------------------------------

func _log_rect(index: int) -> Rect2:
	var log_def: Dictionary = LOGS[index]
	return Rect2(float(log_def["x"]), float(ROW_Y[int(log_def["row"])]),
		float(log_def["width"]), LOG_HEIGHT)


func _log_at(point: Vector2) -> int:
	for i in LOGS.size():
		if not _removed.has(i) and _log_rect(i).has_point(point):
			return i
	return -1


func _on_pile_draw() -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, CANVAS_SIZE), Color(0.33, 0.26, 0.18))
	for i in LOGS.size():
		if not _removed.has(i):
			_draw_log(i)


func _draw_log(index: int) -> void:
	var rect := _log_rect(index)
	var fill := Color(0.52, 0.37, 0.22)
	var edge := Color(0.22, 0.15, 0.08)
	if index == _bad_index:
		fill = Color(0.72, 0.30, 0.20)
	elif _is_available(index):
		fill = Color(0.76, 0.57, 0.34)
		edge = Color(0.98, 0.82, 0.42)
	_canvas.draw_rect(rect, fill)
	_canvas.draw_rect(rect, edge, false, 2.0)
	# Торец бревна слева.
	_canvas.draw_circle(Vector2(rect.position.x + 12.0, rect.get_center().y), 7.0, Color(0.90, 0.76, 0.52))
