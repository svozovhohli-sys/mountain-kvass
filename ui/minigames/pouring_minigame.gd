class_name PouringMinigame
extends "res://ui/minigames/warm_minigame.gd"
## «Розлив по бутылкам»: налив из ведра мышкой.
##
## Игрок таскает ведро с квасом над тремя бутылками: ведро идёт за курсором по X,
## зажатая ЛКМ плавно наклоняет его и льёт янтарную струю вниз. Попал в горлышко —
## уровень в бутылке растёт (с лёгкой пеной); пролил мимо — лужа на столе;
## перелил выше горлышка — пена и порча качества.
##
## Рама, панель, масштаб и Esc/«Отмена» — от `WarmMinigame` (тёплый стиль этапов),
## поэтому для станции это обычный `MinigameBase`, как и прочие мини-игры.
##
## Контракт результата тот же, что был у «бегунка» розлива, — цены и тесты не
## ломаются: `finished({"value": "ok"|"thin"|"foam", "label": String, "fill": float})`.
## Игра заканчивается автозавершением (все три бутылки налиты до риски) или
## кнопкой «Готово», доступной, как только в любой бутылке наберётся `READY_FILL`.

const CANVAS_SIZE := Vector2(480.0, 260.0)
const BOTTLE_COUNT := 3
## Центры бутылок по X, дно, плечи (низ горлышка) и верх горлышка.
const BOTTLE_X := [96.0, 240.0, 384.0]
const BOTTLE_BOTTOM := 236.0
const BOTTLE_BODY_TOP := 156.0
const BOTTLE_NECK_TOP := 136.0
const BOTTLE_BODY_HALF := 29.0
const BOTTLE_NECK_HALF := 10.0
const BOTTLE_LIP_HALF := 14.0
## Кромка стола: бутылки стоят на ней, лужи от пролитого — тоже.
const TABLE_Y := 232.0

## Риска «идеал» (доля высоты тулова) и зелёная зона вокруг неё.
const IDEAL_FILL := 0.72
const IDEAL_FROM := 0.66
const IDEAL_TO := 0.82
## Пена показывается уже при подходе к горлышку (доля налива).
const FOAM_FROM := 0.88

## Струя попадает в бутылку, если её X ближе этого к центру горлышка.
const CATCH_HALF := 15.0
## Скорость налива (доля тулова в секунду) и предел перелива в горлышко.
const POUR_RATE := 0.62
const MAX_FILL := 1.22
## Налито «до риски» — бутылка готова; автозавершение, когда готовы все.
const FULL_FILL := 0.72
## Хоть что-то налито — можно жать «Готово».
const READY_FILL := 0.30
## Пороги итоговой оценки по среднему наливу.
const THIN_FILL := 0.58
## Больше единицы — квас ушёл в горлышко, это уже пена.
const OVERFILL_FILL := 1.0

## Точка слива ведра (правый край горловины) и пределы его хода по X.
const BUCKET_Y := 66.0
## Ведро висит левее точки слива на всю ширину, поэтому левый предел — с запасом.
const BUCKET_MIN_X := 62.0
const BUCKET_MAX_X := 440.0
const BUCKET_MAX_TILT := 0.55
## Наклон меньше этого — струи ещё нет (ведро только приподнялось).
const POUR_TILT_FROM := 0.2

const HINT := "Веди ведро мышкой над бутылками и зажми ЛКМ, чтобы налить квас до риски. Мимо — лужа, выше горлышка — пена."

const COL_WALL := Color(0.36, 0.27, 0.18)
const COL_TABLE := Color(0.50, 0.35, 0.21)
const COL_TABLE_EDGE := Color(0.32, 0.21, 0.12)
const COL_GLASS := Color(0.44, 0.52, 0.40)
const COL_GLASS_LIGHT := Color(0.58, 0.66, 0.52)
const COL_OUTLINE := Color(0.13, 0.10, 0.06)
const COL_SHINE := Color(1.0, 1.0, 1.0, 0.22)
const COL_LIQUID := Color(0.78, 0.45, 0.11)
const COL_LIQUID_DARK := Color(0.60, 0.32, 0.07)
const COL_SURFACE := Color(0.95, 0.72, 0.30)
const COL_FOAM := Color(0.97, 0.95, 0.86)
const COL_FOAM_ZONE := Color(0.97, 0.94, 0.84, 0.16)
const COL_IDEAL_BAND := Color(0.42, 0.78, 0.34, 0.26)
const COL_IDEAL_MARK := Color(0.62, 0.92, 0.44)
const COL_STREAM := Color(0.86, 0.55, 0.16, 0.90)
const COL_STREAM_LIGHT := Color(0.99, 0.84, 0.52, 0.85)
const COL_PUDDLE := Color(0.66, 0.38, 0.10, 0.75)
const COL_AIM := Color(1.0, 0.96, 0.86, 0.16)
const COL_METAL := Color(0.62, 0.64, 0.63)
const COL_METAL_DARK := Color(0.38, 0.40, 0.40)

var _canvas: Control
var _done_button: Button
## Уровень в бутылках: 0 — пусто, 1 — по плечи, > 1 — пена в горлышке.
var _fills: Array[float] = []
## Лужи от пролитого мимо: {"x": float, "r": float}.
var _puddles: Array[Dictionary] = []
var _bucket_x := 240.0
var _tilt := 0.0
var _pouring := false
var _done := false
var _status_key := ""


func _default_title() -> String:
	return "Розлив по бутылкам"


## Headless (тесты, сервер): станция берёт этот результат вместо игры.
func auto_result() -> Dictionary:
	return {"value": "ok", "label": "Ровно", "fill": 0.72}


## Тёплая игра с мышью в headless не открывается: станция берёт `auto_result()`.
func skip_in_headless() -> bool:
	return true


# ---------------------------------------------------------------------------
# Построение и открытие
# ---------------------------------------------------------------------------

func _build_content(content: VBoxContainer) -> void:
	_canvas = _make_canvas(CANVAS_SIZE)
	_canvas.draw.connect(_on_canvas_draw)
	_canvas.gui_input.connect(_on_canvas_input)
	content.add_child(_canvas)

	_done_button = _make_button("Готово", Vector2(180, 40))
	_done_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_done_button.pressed.connect(_on_done_pressed)
	content.add_child(_done_button)


func _on_open() -> void:
	if not context.has("hint"):
		_hint_label.text = HINT
	_fills.clear()
	for i in BOTTLE_COUNT:
		_fills.append(0.0)
	_puddles.clear()
	_bucket_x = float(BOTTLE_X[BOTTLE_COUNT / 2])
	_tilt = 0.0
	_pouring = false
	_done = false
	_status_key = ""
	_done_button.text = String(context.get("button", "Готово"))
	_done_button.disabled = true
	_update_status()
	_canvas.queue_redraw()


# ---------------------------------------------------------------------------
# Ввод и ход игры
# ---------------------------------------------------------------------------

## ЛКМ по холсту — наклон ведра. Отпускание ловим и в `_process()`
## (на случай, если кнопку отпустили уже за пределами холста).
func _on_canvas_input(event: InputEvent) -> void:
	if _done or not is_open():
		return
	if not (event is InputEventMouseButton):
		return
	var click := event as InputEventMouseButton
	if click.button_index != MOUSE_BUTTON_LEFT:
		return
	_pouring = click.pressed
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not is_open() or _canvas == null:
		return
	if not _done:
		_follow_mouse()
		_step_pour(delta)
		_update_status()
	_canvas.queue_redraw()


## Ведро следует за курсором только по X: так струя всегда под рукой игрока.
func _follow_mouse() -> void:
	_bucket_x = clampf(_canvas.get_local_mouse_position().x, BUCKET_MIN_X, BUCKET_MAX_X)


## Наклон ведра и сам налив.
func _step_pour(delta: float) -> void:
	if _pouring and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_pouring = false
	var target := 1.0 if _pouring else 0.0
	_tilt = move_toward(_tilt, target, delta * (6.0 if _pouring else 9.0))
	if _pour_amount() <= 0.0:
		return

	var index := _bottle_at(_bucket_x)
	if index < 0:
		# Мимо горлышка: квас уходит в лужу, бутылки не касается.
		_spill(delta)
		return

	_fills[index] = minf(_fills[index] + POUR_RATE * delta, MAX_FILL)
	# Перелив выше горлышка — пена через край и штраф по качеству.
	if _fills[index] > OVERFILL_FILL:
		_spill(delta)
	if _all_full():
		_complete("Все бутылки налиты до риски")


## Доля струи по наклону ведра (0 — не льём, 1 — льём в полную силу).
func _pour_amount() -> float:
	return clampf((_tilt - POUR_TILT_FROM) / (1.0 - POUR_TILT_FROM), 0.0, 1.0)


func _spill(delta: float) -> void:
	for i in _puddles.size():
		var puddle: Dictionary = _puddles[i]
		if absf(float(puddle["x"]) - _bucket_x) < 26.0:
			puddle["r"] = minf(float(puddle["r"]) + delta * 10.0, 15.0)
			return
	if _puddles.size() >= 8:
		return
	_puddles.append({"x": _bucket_x, "r": 3.0})


## Бутылка под струёй: -1 — струя мимо.
func _bottle_at(x: float) -> int:
	for i in BOTTLE_COUNT:
		if absf(x - float(BOTTLE_X[i])) <= CATCH_HALF:
			return i
	return -1


func _all_full() -> bool:
	for fill in _fills:
		if fill < FULL_FILL:
			return false
	return true


func _full_count() -> int:
	var count := 0
	for fill in _fills:
		if fill >= FULL_FILL:
			count += 1
	return count


func _overfilled_count() -> int:
	var count := 0
	for fill in _fills:
		if fill > OVERFILL_FILL:
			count += 1
	return count


func _started() -> bool:
	for fill in _fills:
		if fill >= READY_FILL:
			return true
	return false


## Есть ли хоть капля в бутылках: до первой капли подсказываем, что делать.
func _poured_count() -> int:
	var count := 0
	for fill in _fills:
		if fill > 0.0:
			count += 1
	return count


## Средний налив в процентах (перелив в горлышке считается как 100%).
func _average_percent() -> int:
	if _fills.is_empty():
		return 0
	var total := 0.0
	for fill in _fills:
		total += clampf(fill, 0.0, 1.0)
	return int(round(total / float(_fills.size()) * 100.0))


# ---------------------------------------------------------------------------
# Итог
# ---------------------------------------------------------------------------

## Совместимый со старым розливом результат: value/label + средний налив.
## Ровно до риски — «ok»; сильно недолил — «thin»; перелил в пену — «foam».
func _verdict() -> Dictionary:
	var total := 0.0
	for fill in _fills:
		total += clampf(fill, 0.0, 1.0)
	var average := total / float(maxi(_fills.size(), 1))
	var value := "ok"
	var label := "Ровно"
	if _overfilled_count() > 0:
		value = "foam"
		label = "Пена"
	elif average < THIN_FILL:
		value = "thin"
		label = "Недолив"
	return {"value": value, "label": label, "fill": snappedf(average, 0.01)}


func _on_done_pressed() -> void:
	if _done or not _started():
		return
	_complete("Розлив закончен")


func _complete(reason: String) -> void:
	if _done:
		return
	_done = true
	_pouring = false
	_done_button.disabled = true
	var result := _verdict()
	var color := COL_GOOD if String(result["value"]) == "ok" else COL_BAD
	_set_status("%s: %s (%d%%)" % [reason, String(result["label"]),
		int(round(float(result["fill"]) * 100.0))], color)
	_canvas.queue_redraw()
	finish(result)


## Статус пересобирается только при смене состояния, чтобы Label не дёргался.
##
## Кнопку «Готово» синхронизируем ДО раннего выхода по ключу: её доступность
## определяется `READY_FILL` (0.30), а не `FULL_FILL` (0.72). Иначе ровный недолив
## (по 0.40 в каждой бутылке, итог «thin») навсегда оставлял бы кнопку запертой,
## пока хоть одна бутылка не дойдёт до риски.
func _update_status() -> void:
	_done_button.disabled = not _started()
	var key := _status_key_now()
	if key == _status_key:
		return
	_status_key = key
	if _overfilled_count() > 0:
		_set_status("Перелив: пена выше горлышка — итог будет «Пена»", COL_BAD)
	elif _pouring and _pour_amount() > 0.0 and _bottle_at(_bucket_x) < 0:
		_set_status("Мимо! Держи струю в горлышке бутылки", COL_BAD)
	elif _poured_count() == 0:
		_set_status("Налей до риски: веди ведро над бутылкой и держи ЛКМ")
	else:
		# Живой прогресс: ключ меняется вместе с процентом, поэтому строка
		# обновляется и при частичном наливе, не дожидаясь ни одной полной бутылки.
		_set_status("До риски %d из %d · налив %d%% · жми «Готово», когда решишь" % [
			_full_count(), BOTTLE_COUNT, _average_percent(),
		])


## Ключ состояния строки статуса. Процент налива входит в ключ, чтобы при
## частичном розливе игрок видел растущий прогресс.
func _status_key_now() -> String:
	if _overfilled_count() > 0:
		return "over%d" % _full_count()
	if _pouring and _pour_amount() > 0.0 and _bottle_at(_bucket_x) < 0:
		return "miss%d" % _full_count()
	return "fill%d_%d" % [_full_count(), _average_percent()]


# ---------------------------------------------------------------------------
# Рисование
# ---------------------------------------------------------------------------

func _on_canvas_draw() -> void:
	# Стена и кромка стола.
	_canvas.draw_rect(Rect2(Vector2.ZERO, CANVAS_SIZE), COL_WALL)
	_canvas.draw_rect(Rect2(0.0, TABLE_Y, CANVAS_SIZE.x, CANVAS_SIZE.y - TABLE_Y), COL_TABLE)
	_canvas.draw_line(Vector2(0.0, TABLE_Y), Vector2(CANVAS_SIZE.x, TABLE_Y), COL_TABLE_EDGE, 2.0)
	# Лужи под бутылками, чтобы те всегда были видны.
	for puddle in _puddles:
		_draw_puddle(puddle)
	for i in BOTTLE_COUNT:
		_draw_bottle(i)
	if _pour_amount() > 0.0:
		_draw_stream()
	else:
		_draw_aim()
	_draw_bucket()


## Линия-прицел от горловины ведра вниз, пока не льём: проще попасть в горлышко.
func _draw_aim() -> void:
	var y := BUCKET_Y + 6.0
	while y < BOTTLE_NECK_TOP:
		_canvas.draw_line(Vector2(_bucket_x, y), Vector2(_bucket_x, y + 4.0), COL_AIM, 2.0)
		y += 10.0


func _draw_stream() -> void:
	var amount := _pour_amount()
	var top := Vector2(_bucket_x, BUCKET_Y + 2.0)
	var bottom := Vector2(_bucket_x, _stream_target_y())
	var width := 2.5 + 3.5 * amount
	_canvas.draw_line(top, bottom, COL_STREAM, width)
	_canvas.draw_line(top, bottom, COL_STREAM_LIGHT, maxf(width - 2.5, 1.0))
	# Капли у поверхности, куда попадает струя.
	_canvas.draw_circle(bottom, width * 0.9, COL_STREAM_LIGHT)


## Куда бьёт струя: до поверхности в целевой бутылке, иначе до стола.
func _stream_target_y() -> float:
	var index := _bottle_at(_bucket_x)
	if index < 0:
		return TABLE_Y + 4.0
	return clampf(_level_y(_fills[index]), BOTTLE_NECK_TOP + 1.0, BOTTLE_BOTTOM - 4.0)


func _draw_puddle(puddle: Dictionary) -> void:
	var radius := float(puddle.get("r", 3.0))
	var x := float(puddle.get("x", 0.0))
	_canvas.draw_circle(Vector2(x, TABLE_Y + 7.0), radius, COL_PUDDLE)
	_canvas.draw_circle(Vector2(x - radius * 0.3, TABLE_Y + 5.0),
		maxf(radius * 0.3, 1.0), Color(1.0, 0.86, 0.56, 0.35))


func _draw_bottle(index: int) -> void:
	var font := ThemeDB.fallback_font
	var cx := float(BOTTLE_X[index])
	var fill := _fills[index]
	var body := Rect2(cx - BOTTLE_BODY_HALF, BOTTLE_BODY_TOP,
		BOTTLE_BODY_HALF * 2.0, BOTTLE_BOTTOM - BOTTLE_BODY_TOP)
	var neck := Rect2(cx - BOTTLE_NECK_HALF, BOTTLE_NECK_TOP,
		BOTTLE_NECK_HALF * 2.0, BOTTLE_BODY_TOP - BOTTLE_NECK_TOP)
	var lip := Rect2(cx - BOTTLE_LIP_HALF, BOTTLE_NECK_TOP - 5.0, BOTTLE_LIP_HALF * 2.0, 5.0)

	# Стекло и светлая «зона пены» в горлышке.
	_canvas.draw_rect(body, COL_GLASS)
	_canvas.draw_rect(neck, COL_GLASS)
	_canvas.draw_rect(Rect2(neck.position + Vector2(2.0, 0.0),
		Vector2(neck.size.x - 3.0, neck.size.y - 1.0)), COL_FOAM_ZONE)
	_canvas.draw_rect(lip, COL_GLASS_LIGHT)

	_draw_liquid(cx, fill)

	# Зелёная зона «идеал» и чёткая риска поверх жидкости — по ней и целятся.
	var band_top := _level_y(IDEAL_TO)
	var band_bottom := _level_y(IDEAL_FROM)
	_canvas.draw_rect(Rect2(cx - BOTTLE_BODY_HALF + 2.0, band_top,
		(BOTTLE_BODY_HALF - 2.0) * 2.0, maxf(band_bottom - band_top, 1.0)), COL_IDEAL_BAND)
	var mark_y := _level_y(IDEAL_FILL)
	_canvas.draw_line(Vector2(cx - BOTTLE_BODY_HALF - 5.0, mark_y),
		Vector2(cx + BOTTLE_BODY_HALF + 5.0, mark_y), COL_IDEAL_MARK, 2.0)

	# Контур и блик стекла.
	_canvas.draw_rect(body, COL_OUTLINE, false, 2.0)
	_canvas.draw_rect(neck, COL_OUTLINE, false, 2.0)
	_canvas.draw_rect(lip, COL_OUTLINE, false, 2.0)
	_canvas.draw_rect(Rect2(cx - BOTTLE_BODY_HALF + 5.0, BOTTLE_BODY_TOP + 7.0, 4.0, 44.0),
		COL_SHINE)

	# Процент налива прямо на бутылке — цифры не наезжают на подписи других.
	if fill > 0.02:
		var text := "%d%%" % int(round(minf(fill, 1.0) * 100.0))
		_canvas.draw_string(font, Vector2(cx - 16.0, BOTTLE_BOTTOM - 9.0), text,
			HORIZONTAL_ALIGNMENT_CENTER, 32.0, 12, Color(0.18, 0.09, 0.02))


## Уровень жидкости: тулово от дна до плеч, выше — узкое горлышко (пена).
func _draw_liquid(cx: float, fill: float) -> void:
	if fill <= 0.0:
		return
	var level := _level_y(fill)
	var body_level := maxf(level, BOTTLE_BODY_TOP)
	if body_level < BOTTLE_BOTTOM:
		_canvas.draw_rect(Rect2(cx - BOTTLE_BODY_HALF + 2.0, body_level,
			(BOTTLE_BODY_HALF - 2.0) * 2.0, BOTTLE_BOTTOM - body_level), COL_LIQUID)
	if level < BOTTLE_BODY_TOP:
		var neck_level := maxf(level, BOTTLE_NECK_TOP)
		if neck_level < BOTTLE_BODY_TOP:
			_canvas.draw_rect(Rect2(cx - BOTTLE_NECK_HALF + 1.0, neck_level,
				(BOTTLE_NECK_HALF - 1.0) * 2.0, BOTTLE_BODY_TOP - neck_level), COL_LIQUID)

	# Поверхность жидкости: в тулове — по всей ширине, в горлышке — по узкой.
	var surface_y := maxf(level, BOTTLE_NECK_TOP)
	var half := (BOTTLE_NECK_HALF - 1.0) if level < BOTTLE_BODY_TOP else (BOTTLE_BODY_HALF - 2.0)
	_canvas.draw_line(Vector2(cx - half, surface_y), Vector2(cx + half, surface_y),
		COL_SURFACE, 2.0)

	# Пена: появляется у горлышка и пузырится над поверхностью при переливе.
	var foam := clampf((fill - FOAM_FROM) / (MAX_FILL - FOAM_FROM), 0.0, 1.0)
	if foam <= 0.0:
		return
	for i in 3:
		var offset := lerpf(-half + 3.0, half - 3.0, float(i) / 2.0)
		_canvas.draw_circle(Vector2(cx + offset, surface_y - 2.0 * foam),
			2.0 + 2.0 * foam, COL_FOAM)


## Y уровня налива в базовых координатах холста.
func _level_y(fill: float) -> float:
	var body_height := BOTTLE_BOTTOM - BOTTLE_BODY_TOP
	if fill <= 0.0:
		return BOTTLE_BOTTOM
	if fill <= 1.0:
		return BOTTLE_BOTTOM - fill * body_height
	var neck_share := clampf((fill - 1.0) / (MAX_FILL - 1.0), 0.0, 1.0)
	return BOTTLE_BODY_TOP - neck_share * (BOTTLE_BODY_TOP - BOTTLE_NECK_TOP)


func _draw_bucket() -> void:
	var pivot := Vector2(_bucket_x, BUCKET_Y)
	_canvas.draw_set_transform(pivot, _tilt * BUCKET_MAX_TILT, Vector2.ONE)
	# Ручка над горловиной.
	_canvas.draw_arc(Vector2(-29.0, -2.0), 27.0, PI, TAU, 24, COL_METAL_DARK, 3.0)
	# Корпус: горловина сверху (локальный y = 0), дно снизу.
	var body := PackedVector2Array([
		Vector2(-58.0, 0.0), Vector2(0.0, 0.0), Vector2(-8.0, 48.0), Vector2(-50.0, 48.0),
	])
	_canvas.draw_colored_polygon(body, COL_METAL)
	# Квас внутри ведра виден у горловины.
	_canvas.draw_rect(Rect2(-55.0, 3.0, 52.0, 11.0), COL_LIQUID_DARK)
	var outline := PackedVector2Array(body)
	outline.append(body[0])
	_canvas.draw_polyline(outline, COL_METAL_DARK, 2.0)
	_canvas.draw_line(Vector2(-61.0, 0.0), Vector2(2.0, 0.0), COL_METAL_DARK, 3.0)
	_canvas.draw_line(Vector2(-54.0, 5.0), Vector2(-50.0, 44.0), COL_SHINE, 2.0)
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
