class_name WeedingMinigame
extends "res://ui/minigames/warm_minigame.gd"
## Прополка (рожь): тактильная drag-and-drop. Хватай сорняк мышью и тяни вверх —
## он выскакивает из земли. Колосья ржи тоже выдёргиваются, но это ошибка:
## мягкое предупреждение и минус к качеству (не ниже MIN_QUALITY).
##
## Результат: value "ok" — все сорняки выдернуты; "fail" — время вышло.
## В обоих случаях есть quality (0.2..1.0).
## Контекст: time (сек, по умолчанию 12), count (сорняков, по умолчанию 5).

const FIELD_SIZE := Vector2(400, 190)
const WEED_RADIUS := 26.0
const RYE_RADIUS := 18.0
const MIN_SPACING := 56.0
const WEED_COUNT_DEFAULT := 5
const RYE_COUNT := 6
const TIME_DEFAULT := 12.0
## На сколько поднять растение мышью, чтобы оно выскочило из земли.
const PULL_DISTANCE := 34.0
## Сколько пикселей растение улетает вверх после выдёргивания (анимация).
const ESCAPE_PX := 90.0
const PULL_ANIM_SPEED := 3.0
const RYE_PENALTY := 0.12
const MIN_QUALITY := 0.2
const HINT := "Хватай сорняк мышью и тяни вверх. Колосья ржи не трогай: за каждый выдернутый колос качество падает."

const WEED_DARK := Color(0.18, 0.27, 0.12)
const WEED_BROWN := Color(0.38, 0.25, 0.13)
const RYE_STALK := Color(0.72, 0.62, 0.30)
const RYE_GOLD := Color(0.94, 0.80, 0.38)
const RYE_LEAF := Color(0.60, 0.66, 0.30)
const HOLE := Color(0.26, 0.16, 0.08)

var _canvas: Control
var _time_bar: ProgressBar
## Растения: pos, kind ("weed"/"rye"), bend, lift (поднятость мышью), pulled, anim (0..1).
var _plants: Array[Dictionary] = []
var _drag_index := -1
var _drag_start_y := 0.0
var _weeds_left := 0
var _quality := 1.0
var _time_total := TIME_DEFAULT
var _time_left := TIME_DEFAULT
var _finished := false
var _rng := RandomNumberGenerator.new()


func _default_title() -> String:
	return "Прополка"


func auto_result() -> Dictionary:
	return {"value": "ok"}


func _build_content(content: VBoxContainer) -> void:
	_rng.randomize()
	_canvas = _make_canvas(FIELD_SIZE)
	_canvas.draw.connect(_on_field_draw)
	_canvas.gui_input.connect(_on_field_input)
	content.add_child(_canvas)

	_time_bar = _make_bar(Color(0.78, 0.56, 0.22), TIME_DEFAULT)
	content.add_child(_time_bar)


func _on_open() -> void:
	if not context.has("hint"):
		_hint_label.text = HINT
	_time_total = float(context.get("time", TIME_DEFAULT))
	_time_left = _time_total
	_finished = false
	_drag_index = -1
	_quality = 1.0
	_time_bar.max_value = _time_total
	_time_bar.value = _time_total
	_spawn_plants(int(context.get("count", WEED_COUNT_DEFAULT)))
	_update_status()
	_canvas.queue_redraw()


func _process(delta: float) -> void:
	if not is_open() or _finished:
		return
	_animate_pulled(delta)
	_time_left = maxf(_time_left - delta, 0.0)
	_time_bar.value = _time_left
	if _time_left <= 0.0:
		_finished = true
		_drag_index = -1
		finish({"value": "fail", "left": _weeds_left, "quality": snappedf(_quality, 0.01)})


# ---------------------------------------------------------------------------
# Поле
# ---------------------------------------------------------------------------

func _spawn_plants(weed_count: int) -> void:
	_plants.clear()
	_place_plants(weed_count, "weed")
	_place_plants(RYE_COUNT, "rye")
	_weeds_left = 0
	for plant in _plants:
		if String(plant["kind"]) == "weed":
			_weeds_left += 1


## Растения — в пикселях поля, с разнесением, чтобы не слипались.
func _place_plants(count: int, kind: String) -> void:
	var radius := WEED_RADIUS if kind == "weed" else RYE_RADIUS
	var placed := 0
	var tries := 0
	while placed < count and tries < 500:
		tries += 1
		var point := Vector2(
			_rng.randf_range(radius + 10.0, FIELD_SIZE.x - radius - 10.0),
			_rng.randf_range(radius + 14.0, FIELD_SIZE.y - radius - 14.0),
		)
		var free := true
		for plant in _plants:
			var other: Vector2 = plant["pos"]
			if point.distance_to(other) < MIN_SPACING:
				free = false
				break
		if free:
			_plants.append({
				"pos": point,
				"kind": kind,
				"bend": _rng.randf_range(-1.0, 1.0),
				"lift": 0.0,
				"pulled": false,
				"anim": 0.0,
			})
			placed += 1


func _plant_at(point: Vector2) -> int:
	# Сверху вниз: последние нарисованы поверх.
	for i in range(_plants.size() - 1, -1, -1):
		var plant := _plants[i]
		if bool(plant["pulled"]):
			continue
		var pos: Vector2 = plant["pos"]
		if point.distance_to(pos) <= _radius(plant):
			return i
	return -1


func _radius(plant: Dictionary) -> float:
	return WEED_RADIUS if String(plant["kind"]) == "weed" else RYE_RADIUS


# ---------------------------------------------------------------------------
# Перетаскивание
# ---------------------------------------------------------------------------

func _on_field_input(event: InputEvent) -> void:
	if _finished or not is_open():
		return
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.button_index != MOUSE_BUTTON_LEFT:
			return
		get_viewport().set_input_as_handled()
		if click.pressed:
			_grab_at(click.position)
		else:
			_release()
	elif event is InputEventMouseMotion and _drag_index >= 0:
		get_viewport().set_input_as_handled()
		_drag_to((event as InputEventMouseMotion).position)


func _grab_at(point: Vector2) -> void:
	var index := _plant_at(point)
	if index < 0:
		return
	_drag_index = index
	_drag_start_y = point.y
	_plants[index]["lift"] = 0.0
	_canvas.queue_redraw()


func _drag_to(point: Vector2) -> void:
	var plant := _plants[_drag_index]
	var lift := clampf(_drag_start_y - point.y, 0.0, PULL_DISTANCE)
	plant["lift"] = lift
	if lift >= PULL_DISTANCE:
		_pull(_drag_index)
	else:
		_canvas.queue_redraw()


## Отпустил раньше порога — растение плюхается обратно в грядку.
func _release() -> void:
	if _drag_index < 0:
		return
	_plants[_drag_index]["lift"] = 0.0
	_drag_index = -1
	_canvas.queue_redraw()


func _pull(index: int) -> void:
	var plant := _plants[index]
	_drag_index = -1
	plant["pulled"] = true
	if String(plant["kind"]) == "rye":
		_quality = maxf(_quality - RYE_PENALTY, MIN_QUALITY)
		_set_status("Ой, это рожь! Качество −%d%%" % int(round(RYE_PENALTY * 100.0)), COL_BAD)
		_canvas.queue_redraw()
		return
	_weeds_left -= 1
	if _weeds_left <= 0:
		_complete()
		return
	_set_status("Есть! Сорняков осталось: %d · качество %d%%" % [_weeds_left, _quality_percent()], COL_GOOD)
	_canvas.queue_redraw()


func _complete() -> void:
	_finished = true
	_drag_index = -1
	var quality := snappedf(_quality, 0.01)
	_set_status("Грядка чистая! Качество %d%%" % int(round(quality * 100.0)), COL_GOOD)
	_canvas.queue_redraw()
	finish({"value": "ok", "quality": quality})


func _animate_pulled(delta: float) -> void:
	var animating := false
	for plant in _plants:
		if bool(plant["pulled"]) and float(plant["anim"]) < 1.0:
			plant["anim"] = minf(float(plant["anim"]) + delta * PULL_ANIM_SPEED, 1.0)
			animating = true
	if animating:
		_canvas.queue_redraw()


func _update_status() -> void:
	_set_status("Сорняков осталось: %d · качество %d%%" % [_weeds_left, _quality_percent()])


func _quality_percent() -> int:
	return int(round(_quality * 100.0))


# ---------------------------------------------------------------------------
# Отрисовка
# ---------------------------------------------------------------------------

func _on_field_draw() -> void:
	var size := FIELD_SIZE
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.43, 0.29, 0.17))
	# Борозды.
	for i in range(1, 6):
		var y := size.y * float(i) / 6.0
		_canvas.draw_line(Vector2(10, y), Vector2(size.x - 10, y), Color(0.33, 0.21, 0.11), 3.0)
	for plant in _plants:
		if bool(plant["pulled"]):
			_draw_hole(plant)
	for plant in _plants:
		if String(plant["kind"]) == "rye":
			_draw_rye(plant)
		else:
			_draw_weed(plant)
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.56, 0.38, 0.21), false, 3.0)


## Подъём мышью + полёт вверх после выдёргивания.
func _lift_px(plant: Dictionary) -> float:
	return float(plant["lift"]) + float(plant["anim"]) * ESCAPE_PX


func _with_alpha(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, alpha)


func _draw_hole(plant: Dictionary) -> void:
	var pos: Vector2 = plant["pos"]
	_canvas.draw_circle(pos + Vector2(0.0, 12.0), 7.0, _with_alpha(HOLE, 0.8))


func _draw_weed(plant: Dictionary) -> void:
	var pos: Vector2 = plant["pos"]
	var bend := float(plant["bend"])
	var alpha := 1.0 - float(plant["anim"])
	var root := pos + Vector2(0.0, 12.0 - _lift_px(plant))
	var color := _with_alpha(WEED_DARK if bend >= 0.0 else WEED_BROWN, alpha)
	# Кривой стебель: изгиб зависит от bend, сорняк «кособокий».
	var stem := PackedVector2Array()
	for step in 5:
		var t := float(step) / 4.0
		var sway := sin(t * PI * 1.5) * bend * 8.0
		stem.append(root + Vector2(sway, -t * 36.0))
	_canvas.draw_polyline(stem, color, 3.0)
	# Колючие листья в стороны.
	for step in [1, 3]:
		var anchor: Vector2 = stem[step]
		var side := 1.0 if step == 1 else -1.0
		_canvas.draw_line(anchor, anchor + Vector2(side * 12.0, -7.0), color, 3.0)
	_canvas.draw_circle(stem[4], 3.5, color)
	_canvas.draw_line(root - Vector2(5.0, 0.0), root + Vector2(5.0, 0.0), _with_alpha(HOLE, alpha), 2.0)


func _draw_rye(plant: Dictionary) -> void:
	var pos: Vector2 = plant["pos"]
	var alpha := 1.0 - float(plant["anim"])
	var root := pos + Vector2(0.0, 12.0 - _lift_px(plant))
	var top := root + Vector2(0.0, -40.0)
	var stalk := _with_alpha(RYE_STALK, alpha)
	var gold := _with_alpha(RYE_GOLD, alpha)
	var leaf := _with_alpha(RYE_LEAF, alpha)
	# Узкие прямые листья у основания.
	_canvas.draw_line(root + Vector2(0.0, -6.0), root + Vector2(-7.0, -18.0), leaf, 1.5)
	_canvas.draw_line(root + Vector2(0.0, -6.0), root + Vector2(7.0, -16.0), leaf, 1.5)
	# Стройный стебель и колос из золотистых зёрен.
	_canvas.draw_line(root, top, stalk, 2.0)
	for i in 5:
		var side := 3.0 if i % 2 == 0 else -3.0
		_canvas.draw_circle(top + Vector2(side, i * 4.0), 2.8, gold)
