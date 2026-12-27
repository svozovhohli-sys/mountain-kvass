class_name BrewingMinigame
extends "res://ui/minigames/warm_minigame.gd"
## Варка сусла (котёл, вид сверху): зажми ЛКМ внутри котла и води курсором по кругу.
## Ровное помешивание (угловая скорость в спокойном диапазоне) наполняет прогресс
## и плавно темнит сусло — от светлого до янтарного. Слишком быстрое кручение —
## брызги: лёгкое предупреждение и микро-штраф к качеству.
##
## Добавки: слева лоток с ягодами и травами, которые реально при себе — в руках,
## в ближайшей тачке или в кузове пикапа (ItemAccess: невидимого инвентаря нет).
## Лоток открывается только после урока бабки Нины (Story.FLAG_FORAGE_LESSON):
## до него добавок в игре нет вовсе — ни слотов, ни замков, ни намёков. Когда
## лоток открыт, добавку можно перетащить в котёл — сусло окрашивается (рубин
## для ягод, зелень для трав). Одна добавка на партию: новая заменяет прошлую до
## завершения. Списание — в станции (тоже через ItemAccess).
##
## Авто-помешивание (context["auto_stir"] = true, есть «Мешалка сусла»): ложка
## крутится сама, качество всегда 100%, без таймера. Игрок успевает закинуть
## добавки, пока идёт авто-помешивание; когда прогресс заполняется, партия
## завершается сама — кнопки «Готово» нет.
##
## Результат: { "value": "ok" | "weak", "quality": 0..1, "progress": 0..1,
##              "additive": "" | "berry" | "herbal" }.
## "ok" — прогресс заполнен и качество не ниже OK_QUALITY; "weak" — иначе
## (в ручном режиме в том числе время вышло).
## "spilled" не используется.

const CANVAS_SIZE := Vector2(400, 220)
const TRAY_SIZE := Vector2(100, 230)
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
const ADDITIVE_SPLASH_TIME := 0.8
const ADDITIVE_SPLASH_BUBBLES := 14
const NOTE_TIME := 2.0
const AUTO_SPIN_SPEED := 2.6
const COL_COPPER := Color(0.72, 0.42, 0.22)
const COL_RIM := Color(0.58, 0.36, 0.20)
const COL_LIQUID_LIGHT := Color(0.96, 0.84, 0.46)
const COL_LIQUID_AMBER := Color(0.66, 0.30, 0.06)
const COL_BERRY := Color(0.62, 0.08, 0.20)
const COL_HERB := Color(0.36, 0.60, 0.20)
const COL_PROGRESS := Color(0.95, 0.78, 0.30)
const COL_TRAY := Color(0.86, 0.74, 0.52)
const COL_TRAY_EMPTY := Color(0.78, 0.75, 0.70)

## Предметы в лотке (порядок — сверху вниз) и их сорт в результате.
const TRAY_ITEMS := ["forest_berries", "wild_herbs"]
const ITEM_TITLES := {"forest_berries": "Ягоды", "wild_herbs": "Травы"}
const ADDITIVE_BY_ITEM := {"forest_berries": "berry", "wild_herbs": "herbal"}
## Обратная связь для станции: сорт → предмет, который списывается.
const ITEM_BY_ADDITIVE := {"berry": "forest_berries", "herbal": "wild_herbs"}

var _progress_bar: ProgressBar
var _time_bar: ProgressBar
var _canvas: Control
var _tray: Control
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
var _auto_stir := false
## "" / "berry" / "herbal" — что сейчас плавает в котле.
var _additive := ""
var _additive_mix := 0.0
var _splash_left := 0.0
## Предмет, который тащим из лотка ("" — ничего).
var _drag_item := ""
var _ghost := POT_CENTER
var _note := ""
var _note_color := COL_TEXT
var _note_time := 0.0


func _default_title() -> String:
	return "Варка сусла"


func auto_result() -> Dictionary:
	return {"value": "ok", "quality": 1.0, "additive": ""}


func _build_content(content: VBoxContainer) -> void:
	_rng.randomize()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(row)

	_tray = _make_canvas(TRAY_SIZE)
	_tray.visible = _additives_unlocked()
	_tray.draw.connect(_on_tray_draw)
	_tray.gui_input.connect(_on_tray_input)
	row.add_child(_tray)

	_canvas = _make_canvas(CANVAS_SIZE)
	_canvas.draw.connect(_on_pot_draw)
	_canvas.gui_input.connect(_on_canvas_input)
	row.add_child(_canvas)

	_progress_bar = _make_bar(Color(0.86, 0.66, 0.24), 1.0)
	content.add_child(_progress_bar)
	_time_bar = _make_bar(Color(0.62, 0.44, 0.22), TIME_LIMIT)
	content.add_child(_time_bar)


func _on_open() -> void:
	_auto_stir = bool(context.get("auto_stir", false))
	# Лоток добавок существует только после урока бабки Нины: до флага — ни слотов,
	# ни замков, место под лоток не резервируется вовсе.
	var tray_unlocked := _additives_unlocked()
	_tray.visible = tray_unlocked
	# Подсказка станции про огонь и температуру к этой игре не относится.
	var hint := "Мешалка крутится сама — сусло будет готово само." if _auto_stir \
		else "Зажми ЛКМ внутри котла и крути курсор по кругу — ровно, без брызг."
	if tray_unlocked:
		hint += " Закиньте ягоды или травы из лотка." if _auto_stir \
			else " Ягоды и травы перетаскивай из лотка в котёл."
	_hint_label.text = hint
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
	_additive = ""
	_additive_mix = 0.0
	_splash_left = 0.0
	_drag_item = ""
	_ghost = POT_CENTER
	_note_time = 0.0
	_progress_bar.value = 0.0
	_time_bar.value = 0.0
	_time_bar.visible = not _auto_stir
	_set_status("Мешалка работает сама" if _auto_stir else "Зажми ЛКМ и крути по кругу", COL_TEXT)
	_canvas.queue_redraw()


func _process(delta: float) -> void:
	if not is_open() or _finished:
		return
	_elapsed += delta
	_flash = maxf(0.0, _flash - delta)
	_splash_left = maxf(0.0, _splash_left - delta)
	_note_time = maxf(0.0, _note_time - delta)
	_additive_mix = move_toward(_additive_mix, 1.0 if _additive != "" else 0.0, delta * 1.5)
	_update_drag(delta)

	var splash := false
	if _auto_stir:
		_auto_tick(delta)
		_update_auto_status()
	else:
		splash = _manual_tick(delta)

	_shown_progress = lerpf(_shown_progress, _progress, clampf(delta * 6.0, 0.0, 1.0))
	_spawn_bubbles(delta, splash or _splash_left > 0.0)
	_progress_bar.value = _progress
	_time_bar.value = minf(_elapsed, TIME_LIMIT)
	if _note_time > 0.0:
		_set_status(_note, _note_color)
	_canvas.queue_redraw()
	_tray.queue_redraw()

	if not _auto_stir:
		if _progress >= 1.0:
			_complete(true)
		elif _elapsed >= TIME_LIMIT:
			_complete(false)
	elif _progress >= 1.0:
		# Авто-помешивание не должно требовать кнопки: сусло готово — партия закрыта.
		_complete(true)


## Ручное помешивание: угловая скорость мыши. Возвращает true при брызгах.
func _manual_tick(delta: float) -> bool:
	var offset := _canvas.get_local_mouse_position() - POT_CENTER
	_pointer = POT_CENTER + offset.limit_length(POT_RADIUS - 6.0)

	# Угловая скорость по кругу: изменение угла за кадр, сглаженное.
	var measuring := false
	var sample := 0.0
	_holding = _holding and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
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
	_update_status(calm, splash, measuring)
	return splash


## Авто-помешивание: ложка крутится сама и ровно, брызг нет.
func _auto_tick(delta: float) -> void:
	_progress = minf(_progress + delta / CALM_NEED, 1.0)
	_speed = (CALM_MIN_SPEED + CALM_MAX_SPEED) * 0.5
	var angle := _elapsed * AUTO_SPIN_SPEED
	_pointer = POT_CENTER + Vector2(cos(angle), sin(angle)) * POT_RADIUS * 0.55


func _update_auto_status() -> void:
	if _progress >= 1.0:
		_set_status("Однородно · качество 100%", COL_GOOD)
	elif _additives_unlocked():
		_set_status("Мешалка сама: %d%% · закиньте добавку" % int(round(_progress * 100.0)), COL_TEXT)
	else:
		_set_status("Мешалка сама: %d%%" % int(round(_progress * 100.0)), COL_TEXT)


func _complete(filled: bool) -> void:
	_finished = true
	var quality := clampf(1.0 - _splash_penalty, 0.0, 1.0)
	var ok := filled and quality >= OK_QUALITY
	_set_status("Готово! Качество %d%%" % int(round(quality * 100.0)) if filled
		else "Время вышло: качество %d%%" % int(round(quality * 100.0)),
		COL_GOOD if ok else COL_BAD)
	finish({
		"value": "ok" if ok else "weak",
		"quality": quality,
		"progress": _progress,
		"additive": _additive,
	})


func _on_canvas_input(event: InputEvent) -> void:
	if _finished or not is_open() or _auto_stir:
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
# Лоток и перетаскивание добавок
# ---------------------------------------------------------------------------

## Лоток добавок открыт только после урока бабки Нины (Story.FLAG_FORAGE_LESSON).
func _additives_unlocked() -> bool:
	return bool(WorldState.quest_flags.get(Story.FLAG_FORAGE_LESSON, false))


func _tile_rect(index: int) -> Rect2:
	return Rect2(8, 36 + index * 88, 80, 72)


func _tile_at(pos: Vector2) -> String:
	for i in TRAY_ITEMS.size():
		if _tile_rect(i).has_point(pos):
			return TRAY_ITEMS[i]
	return ""


## Сколько добавки есть при себе: руки игрока + ближайшая тачка + кузов пикапа.
## Считаем через ItemAccess, потому что лоток обязан показывать только то, что
## игрок реально может закинуть в котёл. Игрока в дереве нет (юнит-тест без
## сцены) — мягкий запасной путь на WorldState, чтобы окно не падало.
func _additive_count(item_id: String) -> int:
	var tree := get_tree()
	if tree != null and _uses_item_access(tree):
		return ItemAccess.count_near(tree, _item_origin(), item_id)
	return WorldState.get_item_count(item_id)


## Физический слой доступен, когда в сцене есть игрок: только тогда ItemAccess
## найдёт руки, тачку и кузов. Контекст станции несёт игрока даже в headless.
func _uses_item_access(tree: SceneTree) -> bool:
	var player: Variant = context.get("player", null)
	if player is Node3D and (player as Node3D).is_inside_tree():
		return true
	return ItemAccess.get_player(tree) != null


## Откуда ищем тачку и кузов: позиция котла из контекста станции, иначе — сам
## игрок (или ноль, если в сцене никого нет).
func _item_origin() -> Vector3:
	var station: Variant = context.get("origin", null)
	if station is Vector3:
		return station
	var player: Variant = context.get("player", null)
	if player is Node3D:
		return (player as Node3D).global_position
	var found := ItemAccess.get_player(get_tree())
	if found is Node3D:
		return (found as Node3D).global_position
	return Vector3.ZERO


func _on_tray_input(event: InputEvent) -> void:
	if _finished or not is_open() or not _additives_unlocked():
		return
	if not (event is InputEventMouseButton):
		return
	var button := event as InputEventMouseButton
	if button.button_index != MOUSE_BUTTON_LEFT or not button.pressed:
		return
	var item := _tile_at(button.position)
	if item == "":
		return
	if _additive_count(item) < 1:
		_show_note("Нет: %s (в руках, тачке или кузове)" % String(ITEM_TITLES[item]).to_lower(), COL_BAD)
		return
	_drag_item = item
	_ghost = _canvas.get_local_mouse_position()


func _update_drag(delta: float) -> void:
	if _drag_item == "":
		return
	# Лоток закрыли (флаг снят) — перетаскивание обрываем.
	if not _additives_unlocked():
		_drag_item = ""
		return
	var mouse := _canvas.get_local_mouse_position()
	_ghost = _ghost.lerp(mouse, clampf(delta * 14.0, 0.0, 1.0))
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_drop_drag(mouse)


## Отпустили добавку: в котле — принимаем (новая заменяет прошлую), иначе — мимо.
func _drop_drag(at: Vector2) -> void:
	var item := _drag_item
	_drag_item = ""
	if (at - POT_CENTER).length() > POT_RADIUS + POT_GRAB_MARGIN:
		_show_note("Мимо котла: тащи ближе к суслу", COL_BAD)
		return
	var replaced := _additive != ""
	_additive = ADDITIVE_BY_ITEM[item]
	_splash_left = ADDITIVE_SPLASH_TIME
	for i in ADDITIVE_SPLASH_BUBBLES:
		_add_bubble()
	var what := "ягоды — сусло краснеет" if _additive == "berry" else "травы — сусло зеленеет"
	_show_note(("Добавка заменена: " if replaced else "В котле: ") + what, COL_GOOD)


func _show_note(text: String, color: Color) -> void:
	_note = text
	_note_color = color
	_note_time = NOTE_TIME


## Иконка добавки: ягоды — гроздь бусин, травы — три листочка.
func _draw_icon(canvas: Control, item: String, at: Vector2, size_f: float, alpha: float) -> void:
	if item == "forest_berries":
		for off in [Vector2(-5, -3), Vector2(4, -4), Vector2(-2, 4), Vector2(6, 3), Vector2(0, -9)]:
			canvas.draw_circle(at + off * size_f, 3.5 * size_f, Color(COL_BERRY, alpha))
	else:
		for off in [Vector2(-7, 2), Vector2(0, -4), Vector2(7, 2)]:
			canvas.draw_line(at, at + off * size_f, Color(COL_HERB, alpha), 2.5 * size_f)


func _on_tray_draw() -> void:
	if not _additives_unlocked():
		return
	var font := ThemeDB.fallback_font
	_tray.draw_string(font, Vector2(8, 22), "Добавки", HORIZONTAL_ALIGNMENT_LEFT, 84, 14, COL_TEXT)
	for i in TRAY_ITEMS.size():
		var item: String = TRAY_ITEMS[i]
		var rect := _tile_rect(i)
		var count := _additive_count(item)
		_tray.draw_rect(rect, COL_TRAY if count > 0 else COL_TRAY_EMPTY)
		_tray.draw_rect(rect, COL_RIM, false, 2.0)
		if _additive == ADDITIVE_BY_ITEM[item]:
			_tray.draw_rect(rect.grow(-3.0), COL_GOOD, false, 2.0)
		_draw_icon(_tray, item, rect.position + Vector2(40, 24), 1.0, 1.0 if count > 0 else 0.35)
		_tray.draw_string(font, rect.position + Vector2(0, 52), String(ITEM_TITLES[item]),
			HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, COL_TEXT)
		_tray.draw_string(font, rect.position + Vector2(0, 66), "×%d" % count,
			HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, COL_TEXT)
	_tray.draw_string(font, Vector2(8, 214), "тащи в котёл", HORIZONTAL_ALIGNMENT_LEFT, 84, 11, COL_HINT)


# ---------------------------------------------------------------------------
# Пузырьки и котёл
# ---------------------------------------------------------------------------

func _spawn_bubbles(delta: float, burst: bool) -> void:
	_bubble_acc += (BUBBLE_RATE + (SPLASH_BUBBLE_RATE if burst else 0.0)) * delta
	while _bubble_acc >= 1.0:
		_bubble_acc -= 1.0
		_add_bubble()
	var alive: Array[Vector3] = []
	for bubble in _bubbles:
		var age := bubble.z + delta
		if age < BUBBLE_LIFE:
			alive.append(Vector3(bubble.x, bubble.y, age))
	_bubbles = alive


func _add_bubble() -> void:
	var angle := _rng.randf_range(0.0, TAU)
	var radius := sqrt(_rng.randf()) * POT_RADIUS * 0.85
	var pos := POT_CENTER + Vector2(cos(angle), sin(angle)) * radius
	_bubbles.append(Vector3(pos.x, pos.y, 0.0))


func _on_pot_draw() -> void:
	var font := ThemeDB.fallback_font
	# Тень, корпус котла и обод (вид сверху).
	_canvas.draw_circle(POT_CENTER + Vector2(0.0, 6.0), POT_RADIUS + 14.0, Color(0.0, 0.0, 0.0, 0.18))
	_canvas.draw_circle(POT_CENTER, POT_RADIUS + 14.0, COL_COPPER)
	_canvas.draw_arc(POT_CENTER, POT_RADIUS + 14.0, 0.0, TAU, 64, COL_RIM, 3.0)
	# Сусло: светлое → янтарное по прогрессу, затем — рубин/зелень от добавки.
	var liquid := COL_LIQUID_LIGHT.lerp(COL_LIQUID_AMBER, _shown_progress)
	if _additive_mix > 0.0:
		var tint := COL_BERRY if _additive == "berry" else COL_HERB
		liquid = liquid.lerp(tint, 0.8 * _additive_mix)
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
	var alpha := 1.0 if (_holding or _auto_stir) else 0.55
	_canvas.draw_line(_pointer, _pointer + dir * 30.0, Color(0.45, 0.30, 0.16, alpha), 5.0)
	_canvas.draw_circle(_pointer, 9.0, Color(0.70, 0.52, 0.30, alpha))
	# Добавка, которую тащим, — следует за курсором.
	if _drag_item != "":
		_draw_icon(_canvas, _drag_item, _ghost, 1.6, 0.9)
	# Предупреждение о брызгах (короткая вспышка).
	if _flash > 0.0:
		_canvas.draw_string(font, POT_CENTER + Vector2(-44.0, 6.0), "Брызги!",
			HORIZONTAL_ALIGNMENT_LEFT, 110, 18, COL_BAD)
