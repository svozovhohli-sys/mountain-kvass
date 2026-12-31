extends SceneTree
## Headless-тесты 3D-«Разбора завала» (ClearingRubbleMinigame, Minigame3DBase)
## у станка хутора `hutor_rubble_01`: контракт MinigameBase/3D, 7 брёвен в 3
## рядах, доступность только верхнего ряда, ошибка (оседание/тряска) + штраф
## −0.05 (пол 0.75), ЛКМ/Q и ПКМ/X/Backspace, успех/таймаут у станка/вдали/
## отмена, отсутствие взрыва и поломки, auto_result/headless и интеграция с
## HutorStation (флаг hutor_rubble_cleared, выдача 2 лома + 1 доска).
## Запуск (из корня проекта):
##   godot --headless --path . --script res://tests/minigame_rubble_3d.gd

const DT := 1.0 / 60.0
const TINY := 0.0001
const STATION_ID := "hutor_rubble_01"
const STATION_POS := Vector3(4.0, 0.0, 4.0)
const PLAYER_OFFSET := Vector3(0.0, 0.0, 1.45)
const FAR_OFFSET := Vector3(0.0, 0.0, 6.0)
const HutorStationPath := "res://stations/hutor/hutor_station.gd"
const RUBBLE_FLAG := "hutor_rubble_cleared"

var _rubble_script = null
var _hutor_script = null
var _ws: Node = null
var _bus: Node = null

var _checks := 0
var _fails := 0

var _world: Node3D
var _layer: Node
var _player: Node3D
var _head: Node3D
var _camera: Camera3D
var _station: Node3D
var _game = null
var _snapshot: Dictionary = {}

var _fin_results: Array = []
var _fin_count := 0
var _cancel_count := 0
var _broken_infos: Array = []
var _completed: Array = []
var _notifications: Array[String] = []
var _sim := 0.0


func _init() -> void:
	await process_frame
	print("=== Empire of Kvass :: minigame_rubble_3d (разбор завала у станка) ===")
	_ws = root.get_node_or_null("WorldState")
	_bus = root.get_node_or_null("EventBus")
	if _ws == null or _bus == null:
		printerr("RESULT: FAIL (автолоады WorldState/EventBus не найдены)")
		quit(1)
		return
	_rubble_script = load("res://ui/minigames/clearing_rubble_minigame.gd")
	_hutor_script = load(HutorStationPath)
	if _rubble_script == null or _hutor_script == null:
		printerr("RESULT: FAIL (не загрузились скрипты завала/станции)")
		quit(1)
		return
	_snapshot = (_ws.call("to_dict") as Dictionary).duplicate(true)
	_bus.connect("notification", _on_notification)
	await _boot_fixture()
	await _test_contract_and_open()
	await _test_pick_and_undo()
	await _test_mistake_penalty_and_quality()
	await _test_timeout_near_and_far()
	await _test_cancel_and_pause()
	await _test_headless_and_station()
	_cleanup()
	print("--- Итог: %d проверок, %d провалов ---" % [_checks, _fails])
	print("RESULT: %s" % ("PASS" if _fails == 0 else "FAIL"))
	quit(0 if _fails == 0 else 1)


# ---------------------------------------------------------------------------
# Фикстура: мир, станок-завал, игрок с камерой, слой мини-игр
# ---------------------------------------------------------------------------

func _boot_fixture() -> void:
	_world = Node3D.new()
	_world.name = "Rubble3DTestWorld"
	root.add_child(_world)

	_layer = Node.new()
	_layer.name = "TestRubbleMinigameLayer"
	_layer.add_to_group("minigame_layer")
	root.add_child(_layer)

	_player = Node3D.new()
	_player.name = "Rubble3DTestPlayer"
	_player.add_to_group("player")
	_player.position = STATION_POS + PLAYER_OFFSET
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0.0, 1.65, 0.0)
	_player.add_child(_head)
	_camera = Camera3D.new()
	_camera.name = "Camera3D"
	_camera.current = true
	_camera.fov = 72.0
	_head.add_child(_camera)
	_world.add_child(_player)

	_station = _hutor_script.new() as Node3D
	_station.name = "TestStation_rubble"
	_station.set("kind", "rubble")
	_station.set("station_id", STATION_ID)
	_station.set("station_name", "Завал")
	_station.position = STATION_POS
	_world.add_child(_station)
	await process_frame
	await process_frame


func _on_notification(text: String) -> void:
	_notifications.append(text)


func _has_note(part: String) -> bool:
	for text in _notifications:
		if text.contains(part):
			return true
	return false


func _check(cond: bool, label: String, detail: String = "") -> bool:
	_checks += 1
	if cond:
		print("  [PASS] %s" % label)
		return true
	_fails += 1
	print("  [FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	return false


func _on_finished(result: Dictionary) -> void:
	_fin_count += 1
	_fin_results.append(result.duplicate(true))


func _on_cancelled() -> void:
	_cancel_count += 1


func _on_broken(info: Dictionary) -> void:
	_broken_infos.append(info.duplicate(true))


func _on_completed(quality: float) -> void:
	_completed.append(quality)


## Начать завал через ту же обвязку станции, что и настоящий interact(),
## минуя headless-ветку skip_in_headless/auto_result.
## with_player=true — игрок в группе "player" (для проверок near/far).
func _start_game(label: String, with_player: bool = false):
	await process_frame
	if _game != null and is_instance_valid(_game):
		if bool(_game.call("is_open")):
			_game.call("cancel")
		if not _game.is_queued_for_deletion():
			_game.free()
		_game = null
	_fin_results.clear()
	_fin_count = 0
	_cancel_count = 0
	_broken_infos.clear()
	_completed.clear()
	_notifications.clear()
	_sim = 0.0
	_ws.call("reset_new_game")
	if with_player:
		_player.add_to_group("player")
	else:
		_player.remove_from_group("player")
	_player.global_position = STATION_POS + PLAYER_OFFSET
	_player.rotation = Vector3.ZERO
	_head.rotation = Vector3.ZERO
	_station.call("refresh_cleared")
	# refresh_cleared() только выключает коллайдер; для чистого теста возвращаем
	# исходный слой, если завал ещё не разобран.
	_station.collision_layer = 0 if _flag() else 1
	await process_frame
	if not bool(_ws.call("try_claim", STATION_ID, 0)):
		_check(false, "%s: лок станка не взят" % label)
		return null
	var game = _station.call("_build_minigame", _player)
	if game == null:
		_check(false, "%s: _build_minigame не создал игру" % label)
		return null
	game.finished.connect(_on_finished)
	game.cancelled.connect(_on_cancelled)
	game.broken.connect(_on_broken)
	game.completed.connect(_on_completed)
	# Повторяем то, что делает StationInteractable.interact() после _build_minigame.
	game.finished.connect(Callable(_station, "_on_minigame_finished"))
	game.cancelled.connect(Callable(_station, "_on_minigame_cancelled"))
	game.broken.connect(Callable(_station, "_on_minigame_broken"))
	game.tree_exited.connect(Callable(_station, "_on_minigame_tree_exited"))
	_station.set("_busy", true)
	_station.set("_minigame", game)
	_layer.add_child(game)
	game.open(_station.call("_make_context", _player))
	game.set_process(false)
	_game = game
	return game


func _tick(dt: float = DT) -> void:
	if _game == null or not is_instance_valid(_game):
		return
	if not bool(_game.call("is_open")):
		return
	_sim += dt
	_game.call("_process", dt)


func _ticks(count: int, dt: float = DT) -> void:
	for _i in count:
		if _game == null or not is_instance_valid(_game) or not bool(_game.call("is_open")):
			return
		_tick(dt)


func _logs() -> Array:
	return _game.get("_log_nodes") as Array


func _slot(index: int) -> Vector3:
	return _game.call("_slot", index) as Vector3


func _pile_has_meta() -> bool:
	return _station.has_meta(Minigame3DBase.META_BROKEN)


func _has_fx_node(node_name: String) -> bool:
	for child in _station.get_children():
		if String(child.name).contains(node_name):
			return true
	return false


func _rubble_state_intact(station_node: Node3D) -> bool:
	var visual: Variant = station_node.get("_rubble_visual")
	return visual is Node3D and (visual as Node3D).visible \
		and station_node.collision_layer != 0 \
		and not bool(station_node.call("is_broken")) \
		and not station_node.has_meta(Minigame3DBase.META_BROKEN)


func _count(item_id: String) -> int:
	return int(_ws.call("get_item_count", item_id))


func _flag() -> bool:
	return bool((_ws.get("quest_flags") as Dictionary).get(RUBBLE_FLAG, false))


## Навести камеру игрока точно в мировую точку (как mouselook игрока).
func _look_at_world(target: Vector3) -> void:
	var cam_pos := _player.global_position + Vector3(0.0, 1.65, 0.0)
	var d := target - cam_pos
	_player.rotation.y = atan2(-d.x, -d.z)
	_head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func _aim_log(index: int) -> void:
	var targets: Dictionary = _game.get("_targets")
	var id := "log_%d" % index
	if not targets.has(id):
		return
	var local: Vector3 = targets[id]["pos"]
	_look_at_world(_station.to_global(local))
	_tick(TINY)


func _mouse(button: int, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = Vector2(640.0, 360.0)
	ev.global_position = ev.position
	_game.call("_unhandled_input", ev)


func _click_log(index: int) -> void:
	_aim_log(index)
	_mouse(MOUSE_BUTTON_LEFT, true)
	_mouse(MOUSE_BUTTON_LEFT, false)


func _key(code: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	ev.echo = false
	_game.call("_unhandled_input", ev)


func _tap_key(code: int) -> void:
	_key(code, true)
	_key(code, false)


func _overlay_of(index: int) -> Material:
	var node := _logs()[index] as Node3D
	for child in node.get_children():
		if child is MeshInstance3D:
			return (child as MeshInstance3D).material_overlay
	return null


func _available_indices() -> Array:
	var out: Array = []
	for i in 7:
		if bool(_game.call("_is_available", i)):
			out.append(i)
	return out


# ---------------------------------------------------------------------------
# A. Контракт MinigameBase и открытие 3D-завала у станка
# ---------------------------------------------------------------------------

func _test_contract_and_open() -> void:
	print("[A. Контракт MinigameBase и открытие 3D-завала]")
	var game = await _start_game("contract")
	if game == null:
		return
	_check(game is MinigameBase, "ClearingRubbleMinigame — наследник MinigameBase")
	_check(game is Minigame3DBase, "ClearingRubbleMinigame — наследник Minigame3DBase")
	_check(bool(game.call("skip_in_headless")), "skip_in_headless() = true (headless идёт через auto_result)")
	var auto: Dictionary = game.call("auto_result")
	_check(String(auto.get("value", "")) == "ok" and is_equal_approx(float(auto.get("quality", 0.0)), 0.8),
		"auto_result() = {value: ok, quality: 0.8}", str(auto))
	_check(Minigame3DBase.active() == game, "Minigame3DBase.active() возвращает открытый процесс")
	_check(MinigameBase.any_overlay_open(self), "any_overlay_open() видит 3D-процесс")
	_check(game.is_in_group(MinigameBase.OVERLAY_GROUP), "игра в группе ui_overlay")
	_check(_player.get("input_locked") != true, "игрок НЕ заблокирован (камера от первого лица)")
	_check(bool(_ws.call("is_station_locked", STATION_ID)), "станок занят локом WorldState")
	_check(game.get("station") == _station, "context.station = станок-завал в мире")
	_check(absf(float(game.get("time_limit")) - 45.0) < 0.01 and absf(float(game.get("time_left")) - 45.0) < 0.01,
		"таймер 45 с из context.time_limit (time_left=%.2f)" % float(game.get("time_left")))
	var root_3d: Node = _station.get_node_or_null("Minigame3DWorld")
	_check(root_3d != null and root_3d.get_meta(Minigame3DBase.META_WORLD, false),
		"3D-объекты завала живут на станке (Minigame3DWorld)")
	# 7 брёвен в 3 рядах (2 / 3 / 2), все видны и нетронуты.
	var logs: Array = _logs()
	_check(logs.size() == 7, "в куче 7 брёвен", str(logs.size()))
	var rows := [0, 0, 0]
	var debug_extra: Dictionary = game.call("_debug_extra")
	for entry in debug_extra.get("log_list", []):
		rows[int(entry["row"])] += 1
	_check(rows[0] == 2 and rows[1] == 3 and rows[2] == 2, "ряды кучи: 2 / 3 / 2", str(rows))
	var nodes_ok := true
	for i in logs.size():
		var node := logs[i] as Node3D
		if node == null or not node.visible or node.get_child_count() < 2 \
				or node.position.distance_to(_slot(i)) > 0.001:
			nodes_ok = false
	_check(nodes_ok, "узлы брёвен на местах, видимы, с корой и торцами")
	_check((game.get("_removed") as Array).is_empty() and int(game.get("_mistakes")) == 0,
		"старт: ничего не убрано, ошибок нет")
	_check(is_equal_approx(float(game.call("_quality")), 1.0), "стартовое качество 1.0")
	_check((game.get("_targets") as Dictionary).size() == 7, "цели прицела: 7 брёвен")
	var avail := _available_indices()
	_check(avail == [0, 1], "доступны только брёвна верхнего ряда (0, 1)", str(avail))
	_check(not _pile_has_meta() and not bool(_station.call("is_broken")), "станок цел на старте")
	# HUD и бирка.
	var hud: Dictionary = game.call("hud_state")
	_check(String(hud.get("title", "")) == "Разбор завала", "HUD: название «Разбор завала»", str(hud.get("title", "")))
	_check((hud.get("bars") as Array).size() == 3, "HUD: 3 шкалы (брёвна/ошибки/качество)")
	_check(String(hud.get("status", "")).contains("Убрано 0 из 7"), "HUD: статус «Убрано 0 из 7»", str(hud.get("status", "")))
	var pin: Dictionary = game.call("pin_state")
	_check(String(pin.get("text", "")).contains("Разбор завала") and String(pin.get("text", "")).contains("45") \
			and (pin.get("anchor", Vector3.ZERO) as Vector3).distance_to(_station.to_global(Vector3(0.0, 1.55, 0.35))) < 0.01,
		"3D-бирка: текст «Разбор завала · 45 с» и точка привязки над станком")
	# Прицел на каждое бревно с нескольких точек перед кучей (без перекрытий рядов).
	var spots: Array[Vector3] = [PLAYER_OFFSET, Vector3(-0.25, 0.0, 1.3), Vector3(0.25, 0.0, 1.7)]
	var aim_ok := true
	var aim_detail := ""
	for off in spots:
		_player.global_position = STATION_POS + off
		for i in 7:
			_aim_log(i)
			if String(game.get("aimed_id")) != "log_%d" % i:
				aim_ok = false
				aim_detail = "%s: aim %d -> %s" % [str(off), i, str(game.get("aimed_id"))]
				break
		if not aim_ok:
			break
	_check(aim_ok, "прицел наводится точно на каждое из 7 брёвен (3 точки обзора)", aim_detail)
	_player.global_position = STATION_POS + PLAYER_OFFSET
	# Подсказка и подсветка: доступное бревно — золотая, недоступное — без подсветки.
	_aim_log(0)
	_check(String(game.call("prompt_text")).contains("Убрать бревно верхнего ряда"),
		"подсказка на верхнем бревне: «Убрать бревно верхнего ряда»", String(game.call("prompt_text")))
	_check(_overlay_of(0) == game.get("_highlight_mat") and _overlay_of(0) != null,
		"наведённое доступное бревно подсвечено")
	_aim_log(6)
	_check(String(game.call("prompt_text")).contains("держит верхний ряд"),
		"подсказка на нижнем бревне: «держит верхний ряд»", String(game.call("prompt_text")))
	_check(_overlay_of(6) == null, "недоступное бревно без подсветки")
	_aim_log(2)
	_check(_overlay_of(2) == null and _overlay_of(0) == null,
		"подсветка снимается с прошлого бревна при наведении на недоступное")


# ---------------------------------------------------------------------------
# B. ЛКМ/Q, полёт бревна, ПКМ/X/Backspace и успех (quality 1.0)
# ---------------------------------------------------------------------------

func _test_pick_and_undo() -> void:
	print("[B. ЛКМ/Q — бревно улетает, ПКМ/X/Backspace — вернуть; успех 1.0]")
	var game = await _start_game("pick")
	if game == null:
		return
	# Backspace на пустой куче: вернуть нечего.
	_tap_key(KEY_BACKSPACE)
	_check((game.get("_removed") as Array).is_empty() and String(game.get("_status")).contains("возвращать нечего"),
		"Backspace на целой куче: «возвращать нечего», ничего не сломано")
	# 1) ЛКМ по верхнему бревну 0: убирается и улетает.
	_click_log(0)
	_check((game.get("_removed") as Array) == [0], "ЛКМ: верхнее бревно 0 убрано", str(game.get("_removed")))
	_check(not (game.get("_targets") as Dictionary).has("log_0"), "цель убранного бревна снята с прицела")
	_check(String((game.get("_log_state") as Array)[0]) == "flying", "бревно 0 в полёте")
	var node0 := _logs()[0] as Node3D
	_check(node0.position.distance_to(_slot(0)) < 0.01, "бревно стартует с места кучи (до тика)")
	_ticks(5)
	_check(node0.position.y > float(_slot(0).y) + 0.05,
		"бревно улетает вверх (+%.2f м)" % (node0.position.y - float(_slot(0).y)))
	_check(String(game.get("_status")).contains("Найдено под брёвном: пуговица"),
		"статус: находка под бревном («пуговица»)", String(game.get("_status")))
	_ticks(30)
	_check(not node0.visible and String((game.get("_log_state") as Array)[0]) == "gone",
		"бревно улетело и скрыто")
	_check(_available_indices() == [1], "после бревна 0 доступно только бревно 1", str(_available_indices()))
	# 2) Q по бревну 1.
	_aim_log(1)
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	_check((game.get("_removed") as Array) == [0, 1], "Q: бревно 1 убрано", str(game.get("_removed")))
	_check(_available_indices() == [2, 3, 4], "открылся средний ряд (2, 3, 4)", str(_available_indices()))
	# 3) ПКМ возвращает последнее (бревно 1): оно снова на месте и доступно.
	_aim_log(3)
	_mouse(MOUSE_BUTTON_RIGHT, true)
	_check((game.get("_removed") as Array) == [0], "ПКМ: бревно 1 возвращено", str(game.get("_removed")))
	var node1 := _logs()[1] as Node3D
	_check(node1.visible and String((game.get("_log_state") as Array)[1]) == "idle" \
			and node1.position.distance_to(_slot(1)) < 0.001 \
			and (game.get("_targets") as Dictionary).has("log_1"),
		"бревно 1 снова на куче, цель восстановлена")
	_check(_available_indices() == [1], "снова доступен только верхний ряд (бревно 1)", str(_available_indices()))
	_check(int(game.get("_mistakes")) == 0 and is_equal_approx(float(game.call("_quality")), 1.0),
		"возврат бревна не штрафует")
	# 4) Снова убираем 1 (ЛКМ), затем 3 (Q) и возвращаем X.
	_click_log(1)
	_click_log(3)
	_check((game.get("_removed") as Array) == [0, 1, 3], "убраны 0, 1, 3", str(game.get("_removed")))
	_tap_key(KEY_X)
	_check((game.get("_removed") as Array) == [0, 1] and String((game.get("_log_state") as Array)[3]) == "idle",
		"X: бревно 3 возвращено", str(game.get("_removed")))
	_click_log(3)
	_check((game.get("_removed") as Array) == [0, 1, 3], "бревно 3 снова убрано")
	_tap_key(KEY_BACKSPACE)
	_check((game.get("_removed") as Array) == [0, 1] and String((game.get("_log_state") as Array)[3]) == "idle",
		"Backspace: бревно 3 возвращено", str(game.get("_removed")))
	_click_log(3)
	_check(_fin_count == 0 and int(game.get("_mistakes")) == 0, "ошибок нет, процесс идёт")
	# 5) Добираем остальные: 4 (Q), 2 (ЛКМ) — ряд 1 кончился, открывается ряд 2 (5, 6).
	_aim_log(4)
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	_click_log(2)
	_check(_available_indices() == [5, 6], "после среднего ряда открылся нижний (5, 6)", str(_available_indices()))
	_click_log(5)
	_check(_fin_count == 0, "после 6 брёвен процесс ещё идёт")
	_click_log(6)
	_check((game.get("_removed") as Array).size() == 7, "все 7 брёвен убраны")
	_check(_fin_count == 1 and _cancel_count == 0 and _broken_infos.is_empty(),
		"успех: finished() один раз, без отмен и поломок",
		"fin=%d cancel=%d broken=%d" % [_fin_count, _cancel_count, _broken_infos.size()])
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "ok" and is_equal_approx(float(res.get("quality", 0.0)), 1.0),
		"успех: {value: ok, quality: 1.0}", str(res))
	_check(_completed.size() == 1 and is_equal_approx(float(_completed[0]), 1.0),
		"сигнал completed(1.0) один раз", str(_completed))
	_check(String(game.get("_status")).contains("Завал разобран") and String(game.get("_status")).contains("100%"),
		"статус: «Завал разобран! Аккуратность 100%»", String(game.get("_status")))
	await process_frame
	_check(Minigame3DBase.active() == null, "успех: активный процесс снят")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "успех: лок станка снят")
	_check(_station.get("_minigame") == null and not bool(_station.get("_busy")), "успех: станок закрыл мини-игру")
	# Интеграция с HutorStation: флаг, выдача 2 лома + 1 доска, тост, куча скрыта.
	_check(_flag(), "успех: флаг hutor_rubble_cleared стоит")
	_check(_count("scrap_metal") == 2, "успех: выдано 2 лома", str(_count("scrap_metal")))
	_check(_count("boards") == 1, "успех: выдана 1 доска", str(_count("boards")))
	_check(_has_note("Завал разобран: доски и лом в хозяйстве"), "успех: тост «Завал разобран…»", str(_notifications))
	var visual: Variant = _station.get("_rubble_visual")
	_check(visual is Node3D and not (visual as Node3D).visible and _station.collision_layer == 0,
		"успех: куча станка скрыта, коллайдер выключен")
	_check(not bool(_station.call("is_broken")) and not _pile_has_meta(), "успех: станок не сломан")


# ---------------------------------------------------------------------------
# C. Ошибка: оседание/тряска, штраф −0.05, пол 0.75; успех с качеством
# ---------------------------------------------------------------------------

func _test_mistake_penalty_and_quality() -> void:
	print("[C. Ошибка: оседание + штраф −0.05, пол 0.75]")
	var game = await _start_game("mistake")
	if game == null:
		return
	# Ошибка по нижнему бревну 6, пока верхний ряд цел.
	_click_log(6)
	_check((game.get("_removed") as Array).is_empty(), "ошибка: нижнее бревно не убрано")
	_check(int(game.get("_mistakes")) == 1, "ошибка засчитана (mistakes=1)")
	_check(is_equal_approx(float(game.call("_quality")), 0.95), "качество 0.95 (−0.05)",
		str(game.call("_quality")))
	_check(int(game.get("_bad_index")) == 6, "виновник подсвечен (bad_index=6)")
	_check(String(game.get("_status")).contains("осела"), "статус: «Куча осела — попробуй другое»",
		String(game.get("_status")))
	_tick(TINY)
	_check(_overlay_of(6) == game.get("_bad_mat") and _overlay_of(6) != null, "бревно 6 мигает красным")
	_check(_fin_count == 0, "ошибка не завершает процесс")
	# Оседание: куча приседает и трясётся, потом встаёт на место.
	_tick(DT)
	var node5 := _logs()[5] as Node3D
	var rest_y := float(_slot(5).y)
	_check(node5.position.y < rest_y - 0.002,
		"куча осела: бревно 5 ниже места на %.3f м" % (rest_y - node5.position.y))
	_check(node5.position.y != rest_y and absf(node5.position.x - float(_slot(5).x)) < 0.05,
		"куча трясётся вбок (смещение %.3f м)" % absf(node5.position.x - float(_slot(5).x)))
	_ticks(40)
	_check(node5.position.distance_to(_slot(5)) < 0.002, "куча встала обратно после оседания")
	_check(_overlay_of(6) == null, "красная вспышка погасла")
	_check(int(game.get("_mistakes")) == 1 and is_equal_approx(float(game.call("_quality")), 0.95),
		"вторая ошибка тем же бревном не случилась (одно нажатие = одна ошибка)")
	# Ещё две ошибки: 2 (средний ряд) и 5 (нижний).
	_click_log(2)
	_check(int(game.get("_mistakes")) == 2 and is_equal_approx(float(game.call("_quality")), 0.9),
		"ошибка по среднему ряду: качество 0.90")
	_click_log(5)
	_check(int(game.get("_mistakes")) == 3 and is_equal_approx(float(game.call("_quality")), 0.85),
		"ошибка по нижнему ряду: качество 0.85")
	# Добираем все 7 корректно → ok с quality 0.85.
	var guard := 0
	while _fin_count == 0 and guard < 12:
		var avail := _available_indices()
		if avail.is_empty():
			break
		_click_log(int(avail[0]))
		guard += 1
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "ok" and is_equal_approx(float(res.get("quality", 0.0)), 0.85),
		"успех с 3 ошибками: {value: ok, quality: 0.85}", str(res))
	_check(_completed.size() == 1 and is_equal_approx(float(_completed[0]), 0.85),
		"completed(0.85) с мягким штрафом", str(_completed))
	await process_frame

	# Пол 0.75: при качестве 0.8 ещё две ошибки (0.75, затем 0.75 — не ниже).
	game = await _start_game("mistake-floor")
	if game == null:
		return
	game.set("_mistakes", 4)
	_click_log(6)
	_check(is_equal_approx(float(game.call("_quality")), 0.75), "качество дошло до пола 0.75",
		str(game.call("_quality")))
	_click_log(5)
	_check(is_equal_approx(float(game.call("_quality")), 0.75), "пол 0.75 не пробивается ниже",
		str(game.call("_quality")))
	guard = 0
	while _fin_count == 0 and guard < 12:
		var avail2 := _available_indices()
		if avail2.is_empty():
			break
		_click_log(int(avail2[0]))
		guard += 1
	res = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(_fin_count == 1 and String(res.get("value", "")) == "ok" \
			and is_equal_approx(float(res.get("quality", 0.0)), 0.75),
		"успех с полом: {value: ok, quality: 0.75}", str(res))
	_check(_flag() and _count("scrap_metal") == 2 and _count("boards") == 1,
		"пол 0.75 всё равно разбирает завал (флаг + награда)")
	await process_frame


# ---------------------------------------------------------------------------
# D. Таймер 45 с: fail у станка и вдали, без взрыва и поломки
# ---------------------------------------------------------------------------

func _test_timeout_near_and_far() -> void:
	print("[D. Таймер 45 с: fail у станка и вдали, без взрыва/поломки]")
	# 1) Таймер истёк у станка (с одной ошибкой — quality 0.95 в fail).
	var game = await _start_game("timeout-near", true)
	if game == null:
		return
	_click_log(6)
	_check(int(game.get("_mistakes")) == 1, "у станка: одна ошибка до таймаута")
	_ticks(int(ceil(45.5 / DT)))
	_check(_fin_count == 1 and _cancel_count == 0 and _broken_infos.is_empty(),
		"таймаут у станка: finished() один раз, без отмен и broken",
		"fin=%d cancel=%d broken=%d" % [_fin_count, _cancel_count, _broken_infos.size()])
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "fail", "таймаут у станка: value=fail", str(res))
	_check(is_equal_approx(float(res.get("quality", -1.0)), 0.95),
		"таймаут у станка: quality=0.95 (штраф ошибки сохранён)", str(res))
	_check(not _pile_has_meta() and not bool(_station.call("is_broken")) \
			and not _has_fx_node("ExplosionFx") and not _has_fx_node("BrokenSmoke"),
		"таймаут у станка: без взрыва и визуала поломки")
	await process_frame
	_check(Minigame3DBase.active() == null and not bool(_ws.call("is_station_locked", STATION_ID)),
		"таймаут у станка: процесс закрыт, лок снят")
	_check(_rubble_state_intact(_station), "таймаут у станка: завал цел (куча видна, коллайдер включён)")
	_check(not _flag() and _count("scrap_metal") == 0 and _count("boards") == 0,
		"таймаут у станка: флага и награды нет")

	# 2) Игрок отошёл ≥4 м: таймер идёт сам, таймаут — штатный fail без взрыва.
	game = await _start_game("timeout-far", true)
	if game == null:
		return
	var t0 := float(game.get("time_left"))
	_player.global_position = STATION_POS + FAR_OFFSET
	_tick(TINY)
	_check(not bool(game.call("is_player_near")), "на 6 м от станка игрок отошёл (≥4 м)")
	_check(bool(game.call("is_open")), "вдали процесс не отменяется и не завершается сам")
	_ticks(60)
	_check(float(game.get("time_left")) < t0 - 0.9,
		"вдали таймер тикает сам (%.1f → %.1f)" % [t0, float(game.get("time_left"))])
	var hud: Dictionary = game.call("hud_state")
	_check(hud.get("near", true) == false, "HUD вдали помечает «вы отошли»")
	_check(Minigame3DBase.active() == game, "вдали процесс виден HUD/миникарте")
	_ticks(int(ceil(45.0 / DT)))
	_check(_fin_count == 1 and _broken_infos.is_empty() and _cancel_count == 0,
		"таймаут вдали: штатный fail, сигнала broken нет",
		"fin=%d broken=%d cancel=%d" % [_fin_count, _broken_infos.size(), _cancel_count])
	res = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "fail" and is_equal_approx(float(res.get("quality", -1.0)), 1.0),
		"таймаут вдали: {value: fail, quality: 1.0}", str(res))
	_check(not _pile_has_meta() and not bool(_station.call("is_broken")) \
			and not _has_fx_node("ExplosionFx") and not _has_fx_node("BrokenSmoke"),
		"таймаут вдали: завал не сломан, взрыва нет")
	await process_frame
	_check(Minigame3DBase.active() == null and not bool(_ws.call("is_station_locked", STATION_ID)),
		"после таймаута вдали: процесс закрыт, лок снят")
	_check(_rubble_state_intact(_station), "таймаут вдали: завал цел (куча видна, коллайдер включён)")
	_check(not _flag() and _count("scrap_metal") == 0 and _count("boards") == 0,
		"таймаут вдали: флага и награды нет")
	_player.global_position = STATION_POS + PLAYER_OFFSET


# ---------------------------------------------------------------------------
# E. Esc у станка — отмена; вдали — пауза (не отмена)
# ---------------------------------------------------------------------------

func _test_cancel_and_pause() -> void:
	print("[E. Esc у станка — отмена, вдали — пауза]")
	var game = await _start_game("cancel", true)
	if game == null:
		return
	# Немного прогресса: одно бревно убрано → отмена теряет прогресс.
	_click_log(0)
	_tap_key(KEY_ESCAPE)
	_check(_cancel_count == 1 and _fin_count == 0, "Esc у станка: cancelled() один раз, finished() нет",
		"cancel=%d fin=%d" % [_cancel_count, _fin_count])
	_check(Minigame3DBase.active() == null, "после отмены активного процесса нет")
	await process_frame
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "лок станка снят после отмены")
	_check(_station.get("_minigame") == null and not bool(_station.get("_busy")), "станок закрыл мини-игру после отмены")
	_check(_rubble_state_intact(_station), "отмена: завал цел (куча видна, коллайдер включён, не сломан)")
	_check(not _flag() and _count("scrap_metal") == 0 and _count("boards") == 0,
		"отмена: флага и награды нет, прогресс потерян")
	_check(_station.get_node_or_null("Minigame3DWorld") == null, "отмена: временные 3D-брёвна убраны со станка")

	# Esc вдали (≥4 м) — не отмена: PauseMenu ставит паузу вместе с процессом.
	game = await _start_game("pause-far", true)
	if game == null:
		return
	_player.global_position = STATION_POS + FAR_OFFSET
	_tick(TINY)
	_check(not bool(game.call("is_player_near")), "игрок вдали (≥4 м)")
	_tap_key(KEY_ESCAPE)
	_check(_cancel_count == 0 and _fin_count == 0 and bool(game.call("is_open")),
		"Esc вдали: не отмена и не завершение — процесс живёт (пауза)",
		"cancel=%d fin=%d open=%s" % [_cancel_count, _fin_count, str(game.call("is_open"))])
	_check(Minigame3DBase.active() == game, "Esc вдали: процесс остаётся активным")
	_tick(DT)
	_check(float(game.get("time_left")) < 45.0, "Esc вдали: таймер продолжает идти")
	# Возврат к станку: Esc теперь отменяет.
	_player.global_position = STATION_POS + PLAYER_OFFSET
	_tick(TINY)
	_tap_key(KEY_ESCAPE)
	_check(_cancel_count == 1 and _fin_count == 0, "Esc у станка после возврата: отмена")
	_check(_rubble_state_intact(_station) and not _flag(), "после отмены у станка завал цел")
	await process_frame


# ---------------------------------------------------------------------------
# F. Headless: auto_result и интеграция с HutorStation (флаг/выдача)
# ---------------------------------------------------------------------------

func _test_headless_and_station() -> void:
	print("[F. Headless: auto_result и интеграция с HutorStation (rubble)]")
	var fresh = _rubble_script.new()
	_check(fresh is Minigame3DBase, "свежий экземпляр — Minigame3DBase")
	_check(bool(fresh.call("skip_in_headless")), "skip_in_headless() = true")
	var auto: Dictionary = fresh.call("auto_result")
	_check(String(auto.get("value", "")) == "ok" and is_equal_approx(float(auto.get("quality", 0.0)), 0.8),
		"auto_result: {value: ok, quality: 0.8}", str(auto))
	fresh.free()
	_check(MinigameBase.is_headless(), "запуск headless (DisplayServer headless)")
	# Путь «игрок далеко»: выдача идёт в WorldState (как в test_hutor), не в руки.
	_player.remove_from_group("player")
	_ws.call("reset_new_game")
	_station.call("refresh_cleared")
	_station.collision_layer = 1
	_notifications.clear()
	await process_frame
	_check(String(_station.call("get_prompt", null)).contains("Разобрать завал"),
		"подсказка [E]: «Разобрать завал»", String(_station.call("get_prompt", null)))
	_station.call("interact", null)
	await process_frame
	_check(_station.get("_minigame") == null and not bool(_station.get("_busy")),
		"headless: окно завала не открывается, сразу auto_result")
	_check(_flag(), "headless: флаг hutor_rubble_cleared стоит")
	_check(_count("scrap_metal") == 2 and _count("boards") == 1,
		"headless: выдано 2 лома + 1 доска", "%d / %d" % [_count("scrap_metal"), _count("boards")])
	_check(_has_note("Завал разобран"), "headless: тост «Завал разобран…»", str(_notifications))
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "headless: лок станка снят")
	var visual: Variant = _station.get("_rubble_visual")
	_check(visual is Node3D and not (visual as Node3D).visible and _station.collision_layer == 0,
		"headless: куча спрятана, коллайдер выключен")
	_check(String(_station.call("get_prompt", null)).is_empty(), "headless: повторная подсказка пустая")
	_notifications.clear()
	_station.call("interact", null)
	_check(_count("scrap_metal") == 2 and _notifications.is_empty(), "повторный [E]: награда не дублируется")
	_check(not bool(_station.call("is_broken")) and not _pile_has_meta(), "headless: завал не сломан, взрыва нет")

	# Подсказка посреди 3D-процесса идёт из prompt_text() игры.
	var game = await _start_game("prompt-through-station")
	if game == null:
		return
	_aim_log(0)
	_check(String(_station.call("get_prompt", _player)).contains("Убрать бревно верхнего ряда"),
		"станок отдаёт подсказку прицела 3D-завала", String(_station.call("get_prompt", _player)))
	_tap_key(KEY_ESCAPE)
	await process_frame


func _cleanup() -> void:
	if _game != null and is_instance_valid(_game):
		if bool(_game.call("is_open")):
			_game.call("cancel")
		if not _game.is_queued_for_deletion():
			_game.free()
		_game = null
	if _bus != null and _bus.is_connected("notification", _on_notification):
		_bus.disconnect("notification", _on_notification)
	if _world != null and is_instance_valid(_world):
		_world.queue_free()
	if _layer != null and is_instance_valid(_layer):
		_layer.queue_free()
	if not _snapshot.is_empty():
		_ws.call("from_dict", _snapshot)
		_bus.emit_signal("game_loaded")
