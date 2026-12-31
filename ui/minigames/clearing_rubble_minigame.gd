class_name ClearingRubbleMinigame
extends Minigame3DBase
## «Разбор завала» (куча брёвен у станка) — 3D-версия (`Minigame3DBase`).
##
## Игрок у завала от первого лица, прицел в центре, руки не рисуем: на станке
## процедурная 3D-куча из 7 брёвен в 3 ряда (верхний ряд — наверху). Брать
## можно только брёвна верхнего оставшегося ряда; при наведении на доступное
## бревно — золотистая подсветка, ЛКМ / Q — бревно улетает. Ошибка (бревно не
## из верхнего ряда) ничего не ломает: куча оседает и трясётся, качество −0.05
## (пол 0.75). Вернуть последнее: ПКМ / X / Backspace.
##
## Правила 1:1 со старой 2D-версией. Результат: сигнал `completed(quality)` и
## `finished({"value": "ok", "quality": q})`; q округлён до сотых: 1.0 без
## ошибок, каждая ошибка −0.05, но не ниже 0.75.
## Таймер 45 с (`context.time_limit`): истёк у станка или вдали (≥4 м) —
## штатный `fail` с quality, завал цел (без взрыва/поломки — исключение из
## правила поломок, как у прополки). Esc у станка — отмена, вдали — пауза.

signal completed(quality: float)

const TIME_LIMIT := 45.0
const MISS_PENALTY := 0.05
const MIN_QUALITY := 0.75

## Брёвна: ряд (0 — верхний), центр по X, длина и находка под бревном.
const LOGS := [
	{"row": 0, "x": -0.10, "len": 0.48, "find": "пуговица"},
	{"row": 0, "x": 0.345, "len": 0.42, "find": "горсть гвоздей"},
	{"row": 1, "x": -0.32, "len": 0.38, "find": "билет на ярмарку"},
	{"row": 1, "x": 0.08, "len": 0.35, "find": "ржавая ложка"},
	{"row": 1, "x": 0.432, "len": 0.32, "find": "засохший мох"},
	{"row": 2, "x": -0.208, "len": 0.48, "find": "синяя бусина"},
	{"row": 2, "x": 0.288, "len": 0.45, "find": "обрывок письма"},
]
## Ряды кучи (локальные координаты станка): Y сверху вниз, Z с отступом назад.
const ROW_Y: Array[float] = [0.60, 0.36, 0.13]
const ROW_Z: Array[float] = [0.54, 0.64, 0.74]
const LOG_R := 0.105
## Допуск прицела вокруг оси бревна (м): ось ловит всё бревно от торца до торца.
const AIM_RADIUS := 0.14
const FLY_TIME := 0.38
const FLY_UP := 0.62
const FLY_FORWARD := 0.12
const SAG_TIME := 0.42
const SAG_DIP := 0.06
const SAG_WOBBLE := 0.012
const BAD_FLASH_TIME := 0.45
const PIN_LOCAL := Vector3(0.0, 1.55, 0.35)

const COL_GOOD := Color(0.42, 0.72, 0.32)
const COL_BAD := Color(0.96, 0.52, 0.26)
const COL_GOLD := Color(0.92, 0.74, 0.30)

var _removed: Array[int] = []  # порядок снятых брёвен, для «вернуть»
var _mistakes := 0
var _bad_index := -1  # бревно, по которому пришлось ошибиться (красная вспышка)
var _bad_flash := 0.0
var _finished := false
var _status := ""
var _time := 0.0
var _sag_elapsed := -1.0  # < 0 — куча не оседает

## Визуал кучи: узлы брёвен, состояние ("idle"/"flying"/"gone"), прогресс полёта.
var _log_nodes: Array[Node3D] = []
var _log_state: Array[String] = []
var _fly_t: Array[float] = []
var _highlight_mat: StandardMaterial3D = null
var _bad_mat: StandardMaterial3D = null


func auto_result() -> Dictionary:
	return {"value": "ok", "quality": 0.8}


func _open() -> void:
	# Таймер завала — `context.time_limit` (45 с), а база ждёт `time_limit`.
	if not context.has("time_limit"):
		context["time_limit"] = TIME_LIMIT
	super._open()


# ---------------------------------------------------------------------------
# Сборка 3D-сцены: процедурная куча брёвен на станке
# ---------------------------------------------------------------------------

func _build_scene() -> void:
	_removed.clear()
	_mistakes = 0
	_bad_index = -1
	_bad_flash = 0.0
	_finished = false
	_status = ""
	_time = 0.0
	_sag_elapsed = -1.0
	_log_nodes.clear()
	_log_state.clear()
	_fly_t.clear()
	if _world_root == null:
		return
	_highlight_mat = StandardMaterial3D.new()
	_highlight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_highlight_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_highlight_mat.albedo_color = Color(1.0, 0.84, 0.42, 0.34)
	_bad_mat = StandardMaterial3D.new()
	_bad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bad_mat.albedo_color = Color(0.95, 0.24, 0.12, 0.5)
	for i in LOGS.size():
		_add_log(i)
	_update_targets()


func _teardown_scene() -> void:
	_log_nodes.clear()
	_log_state.clear()
	_fly_t.clear()
	_highlight_mat = null
	_bad_mat = null


func _slot(index: int) -> Vector3:
	var log_def: Dictionary = LOGS[index]
	var row := int(log_def["row"])
	return Vector3(float(log_def["x"]), ROW_Y[row], ROW_Z[row])


func _half_len(index: int) -> float:
	return float(LOGS[index]["len"]) * 0.5


func _make_log_node(index: int) -> Node3D:
	var log_len := float(LOGS[index]["len"])
	var b := KvassModels.Builder.new()
	# Кора вдоль X и светлые торцы-спилы.
	b.cyl("dark", Vector3.ZERO, LOG_R, LOG_R, log_len, 9, Vector3(0.0, 0.0, 90.0))
	for side: float in [-1.0, 1.0]:
		b.cyl("pine", Vector3(side * (log_len * 0.5 - 0.004), 0.0, 0.0),
			LOG_R * 0.78, LOG_R * 0.78, 0.012, 9, Vector3(0.0, 0.0, 90.0))
	return KvassModels._finish(b, "RubbleLog")


func _add_log(index: int) -> void:
	var node := _make_log_node(index)
	node.name = "RubbleLog_%d" % index
	_world_root.add_child(node)
	node.position = _slot(index)
	_log_nodes.append(node)
	_log_state.append("idle")
	_fly_t.append(0.0)


func _set_overlay(node: Node3D, mat: Material) -> void:
	if node == null or not is_instance_valid(node):
		return
	for child in node.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).material_overlay = mat


## Все нетронутые брёвна — цели прицела (даже недоступные: по ним можно
## ошибиться, как кликнуть не по тому ряду в 2D).
func _update_targets() -> void:
	for i in LOGS.size():
		var id := "log_%d" % i
		if String(_log_state[i]) == "idle" and not _removed.has(i):
			_set_target(id, _slot(i), AIM_RADIUS, true)
		else:
			_remove_target(id)


func _log_index_of(id: String) -> int:
	if not id.begins_with("log_"):
		return -1
	var idx := int(id.substr(4))
	if idx < 0 or idx >= LOGS.size() or not id == "log_%d" % idx:
		return -1
	return idx


# ---------------------------------------------------------------------------
# Прицел: луч из центра камеры по оси бревна (капсула от торца до торца)
# ---------------------------------------------------------------------------

func _update_aim() -> void:
	aimed_id = ""
	aimed_distance = 0.0
	if not is_inside_tree():
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var origin := camera.global_position
	var dir := -camera.global_transform.basis.z.normalized()
	var best := AIM_RANGE
	for id in _targets:
		var entry: Dictionary = _targets[id]
		if not bool(entry.get("enabled", true)):
			continue
		var index := _log_index_of(String(id))
		if index < 0 or String(_log_state[index]) != "idle":
			continue
		var slot := _slot(index)
		var a := _local_to_world(slot - Vector3(_half_len(index), 0.0, 0.0))
		var c := _local_to_world(slot + Vector3(_half_len(index), 0.0, 0.0))
		var u := c - a
		var g := a - origin
		var uu := u.dot(u)
		var ud := u.dot(dir)
		var denom := uu - ud * ud
		var s := 0.0
		if denom > 1e-8:
			s = clampf((ud * g.dot(dir) - g.dot(u)) / denom, 0.0, 1.0)
		var q := a + u * s
		var rel := q - origin
		var along := rel.dot(dir)
		if along < 0.15 or along > AIM_RANGE:
			continue
		var perp := (rel - dir * along).length()
		if perp <= AIM_RADIUS and along < best:
			best = along
			aimed_id = String(id)
			aimed_distance = along


func _local_to_world(local: Vector3) -> Vector3:
	if station != null and is_instance_valid(station) and station.is_inside_tree():
		return station.to_global(local)
	return local


# ---------------------------------------------------------------------------
# Ввод: ЛКМ/Q — убрать бревно, ПКМ/X/Backspace — вернуть последнее
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if is_open() and not _finished and event is InputEventKey:
		var key := event as InputEventKey
		var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
		if code == KEY_BACKSPACE and key.pressed and not key.echo:
			_undo()
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)


func _on_primary_pressed() -> void:
	if _finished:
		return
	var index := _log_index_of(aimed_id)
	if index < 0 or _removed.has(index):
		return
	if _is_available(index):
		_remove(index)
	else:
		_mistake(index)


func _on_secondary_pressed() -> void:
	if not _finished:
		_undo()


# ---------------------------------------------------------------------------
# Логика процесса (правила 1:1 со старой 2D-версией)
# ---------------------------------------------------------------------------

## Брёвна доступны, только если их ряд — самый верхний из оставшихся.
func _top_row() -> int:
	var top := 99
	for i in LOGS.size():
		if not _removed.has(i):
			top = mini(top, int(LOGS[i]["row"]))
	return top


func _is_available(index: int) -> bool:
	if index < 0 or index >= LOGS.size() or _removed.has(index):
		return false
	return int(LOGS[index]["row"]) == _top_row()


func _remove(index: int) -> void:
	_removed.append(index)
	_bad_index = -1
	_bad_flash = 0.0
	_log_state[index] = "flying"
	_fly_t[index] = 0.0
	_remove_target("log_%d" % index)
	if _removed.size() >= LOGS.size():
		_complete()
		return
	var found := String(LOGS[index]["find"])
	_status = "Найдено под брёвном: %s. Убрано %d из %d · сначала верхний ряд" % [
		found, _removed.size(), LOGS.size()]


func _mistake(index: int) -> void:
	_mistakes += 1
	_bad_index = index
	_bad_flash = BAD_FLASH_TIME
	_sag_elapsed = 0.0
	_status = "Это бревно держит верхний ряд. Куча осела — попробуй другое."


func _undo() -> void:
	if _finished:
		return
	if _removed.is_empty():
		_status = "Завал цел — возвращать нечего"
		return
	var index: int = int(_removed.pop_back())
	_bad_index = -1
	_bad_flash = 0.0
	_log_state[index] = "idle"
	_fly_t[index] = 0.0
	var node := _log_nodes[index]
	node.visible = true
	node.position = _slot(index)
	node.rotation = Vector3.ZERO
	node.scale = Vector3.ONE
	_set_overlay(node, null)
	_update_targets()
	_status = ""


func _quality() -> float:
	return snappedf(clampf(1.0 - MISS_PENALTY * float(_mistakes), MIN_QUALITY, 1.0), 0.01)


func _complete() -> void:
	if _finished:
		return
	_finished = true
	_bad_index = -1
	_bad_flash = 0.0
	var quality := _quality()
	_status = "Завал разобран! Аккуратность %d%%" % _quality_percent()
	completed.emit(quality)
	finish_game({"value": "ok", "quality": quality})


func _timeout_result() -> Dictionary:
	return {"value": "fail", "quality": _quality()}


func _quality_percent() -> int:
	return int(round(_quality() * 100.0))


func _status_text() -> String:
	if not _status.is_empty():
		return _status
	return "Убрано %d из %d · сначала верхний ряд" % [_removed.size(), LOGS.size()]


# ---------------------------------------------------------------------------
# Логика кадра: таймер и анимация кучи
# ---------------------------------------------------------------------------

func _tick(delta: float) -> void:
	_time += delta
	_animate(delta)
	if _finished:
		return
	# Таймер истёк — штатный fail с quality (завал не ломается даже вдали:
	# здесь, до проверки базы на explode("timeout")).
	if time_left <= 0.0:
		_finished = true
		_status = "Время вышло — завал остался"
		finish_game(_timeout_result())


func _animate(delta: float) -> void:
	var sag := 0.0
	var wobble := 0.0
	if _sag_elapsed >= 0.0:
		_sag_elapsed += delta
		var t := clampf(_sag_elapsed / SAG_TIME, 0.0, 1.0)
		sag = -SAG_DIP * sin(t * PI)
		wobble = sin(t * PI * 6.0) * SAG_WOBBLE * (1.0 - t)
		if _sag_elapsed >= SAG_TIME:
			_sag_elapsed = -1.0
	if _bad_flash > 0.0:
		_bad_flash = maxf(_bad_flash - delta, 0.0)
	var aimed := _log_index_of(aimed_id)
	for i in LOGS.size():
		var node := _log_nodes[i]
		if node == null or not is_instance_valid(node):
			continue
		var state := String(_log_state[i])
		if state == "idle":
			node.position = _slot(i) + Vector3(wobble, sag, 0.0)
			var lit := i == aimed and _is_available(i)
			node.scale = Vector3.ONE * (1.06 if lit else 1.0)
			if i == _bad_index and _bad_flash > 0.0:
				_set_overlay(node, _bad_mat)
			elif lit:
				_set_overlay(node, _highlight_mat)
			else:
				_set_overlay(node, null)
		elif state == "flying":
			_fly_t[i] = clampf(float(_fly_t[i]) + delta / FLY_TIME, 0.0, 1.0)
			var t := float(_fly_t[i])
			var from := _slot(i)
			var dir := 1.0 if i % 2 == 0 else -1.0
			var to := from + Vector3(dir * 0.35, FLY_UP, FLY_FORWARD)
			node.position = from.lerp(to, t) + Vector3.UP * sin(t * PI) * 0.3
			node.rotation = Vector3(0.0, dir * 0.6 * t, dir * 0.9 * t)
			var s := 1.0 - 0.5 * t
			node.scale = Vector3(s, s, s)
			if t >= 1.0:
				_log_state[i] = "gone"
				node.visible = false


# ---------------------------------------------------------------------------
# Подсказки, HUD, бирка, live-отладка
# ---------------------------------------------------------------------------

func prompt_text() -> String:
	var index := _log_index_of(aimed_id)
	if index >= 0 and not _removed.has(index):
		if _is_available(index):
			return "[ЛКМ/Q] Убрать бревно верхнего ряда"
		return "Это бревно держит верхний ряд — сначала верхние"
	if _removed.size() >= LOGS.size():
		return "Завал разобран!"
	return "Наведись на бревно верхнего ряда · [ПКМ/X/Backspace] вернуть · [Esc] у станка — отмена"


func _fill_hud(state: Dictionary) -> void:
	var done := _removed.size()
	var q := _quality()
	state["title"] = "Разбор завала"
	state["status"] = _status_text()
	state["hint"] = "ЛКМ/Q — убрать бревно верхнего ряда · ПКМ/X/Backspace — вернуть · Esc у станка — отмена"
	state["bars"] = [
		{"label": "БРЁВНА", "text": "%d / %d" % [done, LOGS.size()],
			"value": float(done) / float(LOGS.size()), "color": COL_GOOD},
		{"label": "ОШИБКИ", "text": "%d" % _mistakes,
			"value": clampf(float(_mistakes) * MISS_PENALTY, 0.0, 1.0), "color": COL_BAD},
		{"label": "КАЧЕСТВО", "text": "%d%%" % _quality_percent(), "value": q,
			"color": COL_GOOD if q > MIN_QUALITY + 0.001 else COL_BAD},
	]


func pin_state() -> Dictionary:
	var anchor := Vector3.ZERO
	if station != null and is_instance_valid(station):
		anchor = station.to_global(PIN_LOCAL)
	return {
		"text": "Разбор завала · %d с" % int(ceil(time_left)),
		"text2": "Убрано %d из %d · Качество %d%%" % [_removed.size(), LOGS.size(), _quality_percent()],
		"anchor": anchor,
		"color": COL_GOLD,
		"visible": true,
	}


func _debug_extra() -> Dictionary:
	var log_list: Array = []
	for i in LOGS.size():
		var slot := _slot(i)
		var world := _local_to_world(slot)
		log_list.append({
			"id": "log_%d" % i, "row": int(LOGS[i]["row"]), "state": String(_log_state[i]),
			"available": _is_available(i),
			"local": [snappedf(slot.x, 0.001), snappedf(slot.y, 0.001), snappedf(slot.z, 0.001)],
			"world": [snappedf(world.x, 0.001), snappedf(world.y, 0.001), snappedf(world.z, 0.001)],
		})
	return {
		"removed": _removed.size(),
		"mistakes": _mistakes,
		"quality": _quality(),
		"bad_index": _bad_index,
		"status": _status_text(),
		"log_list": log_list,
	}
