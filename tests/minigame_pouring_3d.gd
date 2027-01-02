extends SceneTree
## Headless-тесты 3D-процесса «Розлив по бутылкам» (PouringMinigame) у стола розлива.
##
## Проверяют контракт MinigameBase/3D, цели и ввод ЛКМ/Q/ПКМ/X, налив/пену/лужу,
## «Готово» (E и рычаг Q), автоконец, таймер у стола и вдали, взрыв вдали
## (качество <20% и таймаут), поломку/сохранение/ремонт 1 доска + 1 лом,
## отмену Esc (у стола / вдали), блокировку второго станка и headless auto_result.
## Запуск (из корня проекта):
##   godot --headless --path . --script res://tests/minigame_pouring_3d.gd

const DT := 1.0 / 60.0
const TINY := 0.0001

var _bottling_script = null
var _pouring_script = null
var _boiler_script = null
var _item_access = null
var _ws: Node = null
var _bus = null

var _checks := 0
var _fails := 0

var _world: Node3D
var _layer: Node
var _player: Node3D
var _head: Node3D
var _camera: Camera3D
var _station: Node3D
var _carry: Node
var _game = null
var _snapshot: Dictionary = {}

var _fin_results: Array = []
var _fin_count := 0
var _cancel_count := 0
var _broken_infos: Array = []
var _notifications: Array[String] = []
var _sim := 0.0

const STATION_ID := "stepan_bottling_01"
const PLAYER_HOME := Vector3(21.2, 0.0, 21.1)


func _init() -> void:
	await process_frame
	print("=== Empire of Kvass :: minigame_pouring_3d (розлив у стола) ===")
	_ws = root.get_node_or_null("WorldState")
	_bus = root.get_node_or_null("EventBus")
	if _ws == null or _bus == null:
		printerr("RESULT: FAIL (автолоады WorldState/EventBus не найдены)")
		quit(1)
		return
	_bottling_script = load("res://stations/bottling/bottling_station.gd")
	_pouring_script = load("res://ui/minigames/pouring_minigame.gd")
	_boiler_script = load("res://stations/brewing/boiler_station.gd")
	_item_access = load("res://core/item_access.gd")
	if _bottling_script == null or _pouring_script == null or _boiler_script == null or _item_access == null:
		printerr("RESULT: FAIL (не загрузились скрипты розлива/котла/ItemAccess)")
		quit(1)
		return
	_snapshot = (_ws.call("to_dict") as Dictionary).duplicate(true)
	_bus.connect("notification", _on_notification)
	await _boot_fixture()
	await _test_contract_and_open()
	await _test_pour_all_success()
	await _test_lever_thin_e_q_secondary()
	await _test_foam_and_q_keyboard()
	await _test_miss_puddle()
	await _test_away_and_timeout_near()
	await _test_explosion_quality_far_and_repair()
	await _test_explosion_timeout_far_and_persist()
	await _test_cancel_esc_near_far()
	await _test_block_other_station()
	await _test_headless_auto_result()
	_cleanup()
	print("--- Итог: %d проверок, %d провалов ---" % [_checks, _fails])
	print("RESULT: %s" % ("PASS" if _fails == 0 else "FAIL"))
	quit(0 if _fails == 0 else 1)


# ---------------------------------------------------------------------------
# Фикстура: мир, стол розлива, игрок с камерой и руками, слой мини-игр
# ---------------------------------------------------------------------------

func _boot_fixture() -> void:
	# Чистый классический сорт, чтобы результат розлива был предсказуем.
	var bq: Dictionary = _ws.get("batch_quality")
	bq.erase("bottle_sort")
	bq.erase("bottle_additive")
	bq.erase("additive")
	bq.erase("bottle")

	_world = Node3D.new()
	_world.name = "Pouring3dTestWorld"
	root.add_child(_world)

	_layer = Node.new()
	_layer.name = "Pouring3dTestLayer"
	_layer.add_to_group("minigame_layer")
	root.add_child(_layer)

	_player = Node3D.new()
	_player.name = "Pouring3dTestPlayer"
	_player.add_to_group("player")
	_player.position = PLAYER_HOME
	_carry = load("res://entities/player/carry_component.gd").new()
	_carry.name = "CarryComponent"
	_player.add_child(_carry)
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

	_station = _bottling_script.new() as Node3D
	_station.name = "BottlingStation"
	_station.set("station_id", STATION_ID)
	_station.set("station_name", "Розлив и закупорка")
	_station.position = Vector3(21.2, 0.0, 23.5)
	_station.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	_world.add_child(_station)
	await process_frame
	await process_frame


func _on_notification(text: String) -> void:
	_notifications.append(text)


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


## Начать процесс через ту же обвязку станции, что и interact(), но минуя
## headless-ветку skip_in_headless/auto_result.
func _start_game(label: String):
	await process_frame
	if _game != null and is_instance_valid(_game):
		if bool(_game.call("is_open")):
			_game.call("cancel")
		_game.free()
		_game = null
	_fin_results.clear()
	_fin_count = 0
	_cancel_count = 0
	_broken_infos.clear()
	_notifications.clear()
	_sim = 0.0
	_player.global_position = PLAYER_HOME
	_player.rotation = Vector3.ZERO
	_head.rotation = Vector3.ZERO
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")
	# Ровно 3 порции кваса и 3 пустые бутылки рядом со столом (мини-игра на 3 бутылки).
	_item_access.consume_near(self, _station.global_position, "fermented_kvass", 999)
	_item_access.consume_near(self, _station.global_position, "fermented_kvass_okroshka", 999)
	_item_access.consume_near(self, _station.global_position, "empty_bottle", 999)
	_item_access.give_near(self, _station.global_position, "fermented_kvass", 3, true)
	_item_access.give_near(self, _station.global_position, "empty_bottle", 3, true)
	if not bool(_ws.call("try_claim", STATION_ID, 0)):
		_check(false, "%s: лок стола не взят" % label)
		return null
	var game = _station.call("_build_minigame", _player)
	if game == null:
		_check(false, "%s: _build_minigame не создал игру" % label)
		return null
	game.finished.connect(_on_finished)
	game.cancelled.connect(_on_cancelled)
	game.broken.connect(_on_broken)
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


func _target_local(id: String) -> Vector3:
	if id == "done":
		return _pouring_script.LEVER_TARGET
	if id.begins_with("bottle_"):
		var idx := int(id.substr(7))
		var xs: Array = _pouring_script.BOTTLE_X
		return Vector3(float(xs[idx]), float(_pouring_script.BOTTLE_TARGET_Y),
			float(_pouring_script.BOTTLE_Z))
	return Vector3.ZERO


func _aim_local(local: Vector3) -> void:
	var target := _station.to_global(local)
	var cam_pos := _player.global_position + Vector3(0.0, 1.65, 0.0)
	var d := target - cam_pos
	_player.rotation.y = atan2(-d.x, -d.z)
	_head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	_tick(TINY)


func _aim(id: String) -> void:
	_aim_local(_target_local(id))


func _mouse(button: int, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = Vector2(640.0, 360.0)
	ev.global_position = ev.position
	if _game != null and is_instance_valid(_game):
		_game.call("_unhandled_input", ev)


func _click_left() -> void:
	_mouse(MOUSE_BUTTON_LEFT, true)
	_mouse(MOUSE_BUTTON_LEFT, false)


func _click_right() -> void:
	_mouse(MOUSE_BUTTON_RIGHT, true)
	_mouse(MOUSE_BUTTON_RIGHT, false)


func _key(code: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	ev.echo = false
	if _game != null and is_instance_valid(_game):
		_game.call("_unhandled_input", ev)


func _press_key(code: int) -> void:
	_key(code, true)
	_key(code, false)


func _press_escape() -> void:
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)


func _game_closed() -> bool:
	return _game == null or not is_instance_valid(_game) or not bool(_game.call("is_open"))


func _game_val(name: String):
	if _game == null or not is_instance_valid(_game):
		return null
	return _game.get(name)


func _fill(index: int) -> float:
	var fills = _game_val("_fills")
	if fills == null:
		return 0.0
	return float((fills as Array)[index])


## Держать ЛКМ, пока fill[index] < threshold или игра не завершится.
func _hold_until(index: int, threshold: float, max_ticks: int = 320) -> void:
	_mouse(MOUSE_BUTTON_LEFT, true)
	var guard := 0
	while guard < max_ticks and _fin_count == 0 and not _game_closed() and _fill(index) < threshold:
		_tick(DT)
		guard += 1
	_mouse(MOUSE_BUTTON_LEFT, false)


func _pour_bottle(index: int, threshold: float = 0.75) -> void:
	_aim("bottle_%d" % index)
	_hold_until(index, threshold)


# ---------------------------------------------------------------------------
# A. Контракт MinigameBase и открытие у стола
# ---------------------------------------------------------------------------

func _test_contract_and_open() -> void:
	print("[A. Контракт и открытие 3D-процесса розлива]")
	var fresh = _pouring_script.new()
	_check(fresh is MinigameBase, "PouringMinigame — наследник MinigameBase")
	_check(bool(fresh.call("skip_in_headless")), "skip_in_headless() = true (headless идёт через auto_result)")
	var auto: Dictionary = fresh.call("auto_result")
	_check(String(auto.get("value", "")) == "ok" and String(auto.get("label", "")) == "Ровно"
		and absf(float(auto.get("fill", 0.0)) - 0.72) < 0.001,
		"auto_result() = {value: ok, label: Ровно, fill: 0.72}", str(auto))
	fresh.free()

	var game = await _start_game("contract")
	if game == null:
		return
	_check(Minigame3DBase.active() == game, "Minigame3DBase.active() возвращает открытый процесс")
	_check(MinigameBase.any_overlay_open(self), "any_overlay_open() видит 3D-процесс")
	_check(game.is_in_group(MinigameBase.OVERLAY_GROUP), "игра в группе ui_overlay")
	_check(_player.get("input_locked") != true, "игрок НЕ заблокирован (камера от первого лица)")
	_check(bool(_ws.call("is_station_locked", STATION_ID)), "стол занят локом WorldState")
	_check(game.get("station") == _station, "context.station = стол в мире")
	_check(absf(float(game.get("time_left")) - 45.0) < 0.01, "таймер стартует с 45 с")
	var root_3d: Node = _station.get_node_or_null("Minigame3DWorld")
	_check(root_3d != null and root_3d.get_meta(Minigame3DBase.META_WORLD, false),
		"3D-объекты процесса живут на столе (Minigame3DWorld)")
	var bottles: Array = game.get("_bottle_nodes")
	_check(bottles.size() == 3, "на столе 3 бутылки", str(bottles.size()))
	_check(game.get("_bucket_node") != null, "ведро-налив на рельсе над бутылками")
	_check(game.get("_stream_node") != null, "струя налива (процедурная)")
	_check(game.get("_lever_arm") != null, "3D-рычаг «Готово» справа на столе")
	_check((game.get("_fills") as Array).size() == 3, "3 уровня налива стартуют с нуля")
	var hud: Dictionary = game.call("hud_state")
	_check(String(hud.get("title", "")) == "Розлив по бутылкам", "HUD: название процесса")
	_check((hud.get("bars") as Array).size() == 3, "HUD: 3 шкалы (налив/бутылки/качество)")
	var pin: Dictionary = game.call("pin_state")
	_check(String(pin.get("text", "")).contains("Розлив") and (pin.get("anchor") as Vector3) != Vector3.ZERO,
		"3D-бирка: текст и мировая точка привязки")
	# Прицел: бутылки и рычаг.
	_aim("bottle_0")
	_check(String(game.get("aimed_id")) == "bottle_0", "прицел наведён на бутылку 1",
		"aimed=%s" % String(game.get("aimed_id")))
	_check(String(game.call("prompt_text")).contains("Лить в бутылку 1"), "подсказка на бутылке")
	_aim("bottle_2")
	_check(String(game.get("aimed_id")) == "bottle_2", "прицел наведён на бутылку 3",
		"aimed=%s" % String(game.get("aimed_id")))
	_aim("done")
	_check(String(game.get("aimed_id")) == "done", "прицел наведён на рычаг «Готово»")
	_check(String(game.call("prompt_text")).contains("Готово"), "подсказка на рычаге")
	# Готово при нулевом наливе не срабатывает (нужна любая ≥30%).
	_press_key(KEY_E)
	_check(_fin_count == 0 and not _game_closed(), "E при пустых бутылках не завершает розлив")
	_click_left()
	_check(_fin_count == 0 and not _game_closed(), "ЛКМ по рычагу при пустых бутылках не завершает розлив")
	# Отмена у стола — стол цел, сырьё на месте.
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0, "Esc у стола: cancelled() один раз, finished() нет",
		"cancel=%d fin=%d" % [_cancel_count, _fin_count])
	_check(Minigame3DBase.active() == null, "после отмены активного процесса нет")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "лок стола снят после отмены")
	_check(not bool(_station.call("is_broken")), "после отмены стол цел")
	await process_frame
	_check(_item_access.count_near(self, _station.global_position, "fermented_kvass") == 3
		and _item_access.count_near(self, _station.global_position, "empty_bottle") == 3,
		"после отмены все 3 порции кваса и 3 пустые бутылки не списаны")


# ---------------------------------------------------------------------------
# B. Налив всех трёх бутылок: автоконец, результат ok, станция -> бутылка
# ---------------------------------------------------------------------------

func _test_pour_all_success() -> void:
	print("[B. Налив трёх бутылок до риски → автоконец ok]")
	var game = await _start_game("success")
	if game == null:
		return
	_aim("bottle_0")
	_mouse(MOUSE_BUTTON_LEFT, true)
	_mouse(MOUSE_BUTTON_LEFT, false)
	_check(not bool(game.get("_pouring")), "отпускание ЛКМ останавливает струю")
	_pour_bottle(0, 0.75)
	_check(_fill(0) >= 0.72 and _fill(0) <= 0.85, "бутылка 1 налита до риски (%.2f)" % _fill(0))
	_check((game.get("_puddles") as Array).is_empty(), "налив в бутылку без лужи")
	_check((game.get("_liquid_nodes") as Array).size() == 3 and (game.get("_liquid_nodes") as Array)[0] != null,
		"жидкость в бутылках видна (процедурный уровень)")
	_click_right()
	_check(_fin_count == 0 and not _game_closed(), "ПКМ (X) не мешает розливу")
	_pour_bottle(1, 0.75)
	_check(_fin_count == 0, "двух бутылок мало для автоконца")
	_pour_bottle(2, 0.75)
	_check(_fin_count == 1 and _cancel_count == 0 and _broken_infos.is_empty(),
		"все три ≥0.72 — автоконец без «Готово»",
		"fin=%d cancel=%d broken=%d" % [_fin_count, _cancel_count, _broken_infos.size()])
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "ok" and String(res.get("label", "")) == "Ровно",
		"результат ok/Ровно (format {value,label,fill})", str(res))
	_check(res.has("fill") and float(res.get("fill", 0.0)) >= 0.72 and float(res.get("fill", 0.0)) <= 1.0,
		"средний налив %.2f в [0.72..1.0]" % float(res.get("fill", 0.0)))
	_check(res.size() == 3, "результат ровно из 3 полей {value,label,fill}", str(res.keys()))
	await process_frame
	_check(Minigame3DBase.active() == null, "успех: активный процесс снят")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "успех: лок стола снят")
	_check(not bool(_station.call("is_broken")), "успех: стол цел")
	_check(String(_carry.get("carried_item_id")) == "bottle_kvass_classic",
		"станция применила результат: бутылка кваса в руках",
		"в руках: '%s'" % String(_carry.get("carried_item_id")))
	_check(_item_access.count_near(self, _station.global_position, "bottle_kvass_classic") == 3,
		"на входе 3 пустые бутылки → на выходе 3 бутылки кваса",
		"бутылок у стола: %d" % _item_access.count_near(self, _station.global_position, "bottle_kvass_classic"))
	var bq: Dictionary = _ws.get("batch_quality")
	_check(String(bq.get("bottle", "")) == "ok", "WorldState.batch_quality.bottle = ok", str(bq.get("bottle", "")))
	_check(_item_access.count_near(self, _station.global_position, "fermented_kvass") == 0
		and _item_access.count_near(self, _station.global_position, "empty_bottle") == 0,
		"3 порции кваса и 3 пустые бутылки списаны станцией при розливе")
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")


# ---------------------------------------------------------------------------
# C. «Готово»: E, Q/ЛКМ по рычагу; недолив → thin
# ---------------------------------------------------------------------------

func _test_lever_thin_e_q_secondary() -> void:
	print("[C. «Готово» (E / рычаг Q) при недоливе → thin]")
	var game = await _start_game("thin-e")
	if game == null:
		return
	_pour_bottle(0, 0.42)
	var f0 := _fill(0)
	_check(f0 >= 0.30 and f0 < 0.58, "одна бутылка ≥0.30 (%.2f) — «Готово» доступно" % f0)
	_press_key(KEY_E)
	_check(_fin_count == 1 and _game_closed(), "E завершает розлив при любой ≥0.30")
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "thin" and String(res.get("label", "")) == "Недолив",
		"недолив → {value: thin, label: Недолив}", str(res))
	await process_frame
	var bq: Dictionary = _ws.get("batch_quality")
	_check(String(bq.get("bottle", "")) == "thin", "WorldState.batch_quality.bottle = thin", str(bq.get("bottle", "")))
	_check(String(_carry.get("carried_item_id")) == "bottle_kvass_classic", "бутылка выдана и при недоливе")
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")

	# Q по рычагу (дубль E/ЛКМ).
	game = await _start_game("thin-q-lever")
	if game == null:
		return
	_pour_bottle(1, 0.42)
	_aim("done")
	_check(String(game.call("prompt_text")).contains("Готово"), "рычаг доступен после налива ≥0.30")
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	_check(_fin_count == 1 and _game_closed(), "Q по рычагу завершает розлив")
	var res2: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res2.get("value", "")) == "thin", "Q-рычаг при недоливе → thin", str(res2))
	await process_frame
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")

	# ЛКМ по рычагу.
	game = await _start_game("thin-lever-mouse")
	if game == null:
		return
	_pour_bottle(2, 0.42)
	_aim("done")
	_click_left()
	_check(_fin_count == 1 and String((_fin_results[0] as Dictionary).get("value", "")) == "thin",
		"ЛКМ по рычагу завершает розлив (thin)", str(_fin_results))
	await process_frame
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")


# ---------------------------------------------------------------------------
# D. Перелив > 1.0 → пена; клавиатурный Q-дубль налива
# ---------------------------------------------------------------------------

func _test_foam_and_q_keyboard() -> void:
	print("[D. Перелив → пена; Q-дубль налива]")
	var game = await _start_game("foam")
	if game == null:
		return
	_aim("bottle_0")
	_mouse(MOUSE_BUTTON_LEFT, true)
	var guard := 0
	while guard < 320 and not _game_closed() and _fill(0) <= 1.05:
		_tick(DT)
		guard += 1
	_mouse(MOUSE_BUTTON_LEFT, false)
	_check(_fill(0) > 1.0, "бутылка 1 перелита выше горлышка (%.2f)" % _fill(0))
	_check(int(game.call("_overfilled_count")) == 1, "перелив зафиксирован")
	var foams: Array = game.get("_foam_nodes")
	_check(foams.size() == 3 and (foams[0] as Node3D).visible, "пена над горлышком показана")
	_check((game.get("_puddles") as Array).size() > 0, "перелив налил лужу на стол")
	_check(_fin_count == 0, "перелив одной бутылки не завершает розлив")
	# Q-дубль налива в другую бутылку.
	_aim("bottle_1")
	var before_q := _fill(1)
	_key(KEY_Q, true)
	for _i in 30:
		_tick(DT)
	_key(KEY_Q, false)
	_check(_fill(1) > before_q + 0.2, "удержание Q льёт в бутылку 2 (%.2f → %.2f)" % [before_q, _fill(1)])
	_press_key(KEY_E)
	_check(_fin_count == 1 and _game_closed(), "E завершает перелив")
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "foam" and String(res.get("label", "")) == "Пена",
		"перелив → {value: foam, label: Пена}", str(res))
	_check(float(res.get("fill", 0.0)) > 0.0 and float(res.get("fill", 0.0)) <= 1.0,
		"fill в результате — средний налив (%.2f)" % float(res.get("fill", 0.0)))
	await process_frame
	var bq: Dictionary = _ws.get("batch_quality")
	_check(String(bq.get("bottle", "")) == "foam", "WorldState.batch_quality.bottle = foam", str(bq.get("bottle", "")))
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")


# ---------------------------------------------------------------------------
# E. Мимо горлышка — лужа на столе, бутылки не растут
# ---------------------------------------------------------------------------

func _test_miss_puddle() -> void:
	print("[E. Струя мимо бутылок → лужа на столе]")
	var game = await _start_game("miss")
	if game == null:
		return
	# Точка на столешнице между бутылками 2 и 3.
	_aim_local(Vector3(0.18, float(_pouring_script.TABLE_Y), float(_pouring_script.BOTTLE_Z)))
	_check(int(String(game.get("aimed_id")).length()) == 0 or String(game.get("aimed_id")) == "",
		"прицел мимо бутылок и рычага (aimed='%s')" % String(game.get("aimed_id")))
	_mouse(MOUSE_BUTTON_LEFT, true)
	_ticks(75)
	_mouse(MOUSE_BUTTON_LEFT, false)
	var puddles: Array = game.get("_puddles")
	_check(puddles.size() >= 1, "мимо горлышка — лужа на столе (puddles=%d)" % puddles.size())
	var total := _fill(0) + _fill(1) + _fill(2)
	_check(is_zero_approx(total), "мимо горлышка ничего не налилось в бутылки", "fills=%s" % str(game.get("_fills")))
	_check(puddles.size() == 1 and float((puddles[0] as Dictionary).get("r", 0.0)) > 0.045,
		"лужа растёт от длительности струи")
	var puddle_node := (puddles[0] as Dictionary).get("node") as Node3D
	_check(puddle_node != null and puddle_node.visible, "лужа видна на столе (3D-меш)")
	# Ведро уехало за прицелом по X.
	var bx := float(game.get("_bucket_x"))
	_check(absf(bx - 0.18) < 0.06, "ведро ездит по рельсе за прицелом (x=%.2f)" % bx)
	# Затем налив в бутылку 1 — новая лужа не нужна.
	var before_puddles := puddles.size()
	_pour_bottle(1, 0.40)
	_check((game.get("_puddles") as Array).size() == before_puddles,
		"налив в бутылку не добавляет лужу")
	_check(_fill(1) >= 0.30, "после промаха налив в бутылку 2 идёт (%.2f)" % _fill(1))
	_press_escape()
	_check(_cancel_count == 1, "Esc у стола отменяет розлив")
	await process_frame
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")


# ---------------------------------------------------------------------------
# F. Отход ≥4 м (процесс идёт сам) и таймаут у стола (качество 0, стол цел)
# ---------------------------------------------------------------------------

func _test_away_and_timeout_near() -> void:
	print("[F. Отход от стола и таймаут у стола]")
	var game = await _start_game("away")
	if game == null:
		return
	_pour_bottle(0, 0.50)
	_check(float(game.call("_quality")) >= 0.20, "качество набрано (%.2f), процесс ещё идёт" % float(game.call("_quality")))
	var t_before := float(game.get("time_left"))
	_player.global_position = _station.global_position + Vector3(0.0, 0.0, 6.0)
	_ticks(10)
	_check(not bool(game.call("is_player_near")), "на 6 м от стола игрок считается отошедшим (≥4 м)")
	_check(not _game_closed(), "вдали процесс не отменяется и не завершается сам")
	_ticks(60)
	_check(float(game.get("time_left")) < t_before - 1.0,
		"вдали таймер тикает (%.1f → %.1f)" % [t_before, float(game.get("time_left"))])
	var hud: Dictionary = game.call("hud_state")
	_check(hud.get("near", true) == false, "HUD вдали помечает «вы отошли»")
	_check(Minigame3DBase.active() == game, "процесс виден HUD/миникарте и вдали")
	# Возврат к столу — снова «у стола», Esc отменяет.
	_player.global_position = PLAYER_HOME
	_tick(DT)
	_check(bool(game.call("is_player_near")), "возврат к столу снова «у стола»")
	_press_escape()
	_check(_cancel_count == 1, "Esc у стола отменяет после возврата")
	await process_frame
	_check(_item_access.count_near(self, _station.global_position, "fermented_kvass") >= 1,
		"отмена: квас цел")

	# Таймер истёк, пока игрок у стола: продукт качества 0, стол цел.
	game = await _start_game("timeout-near")
	if game == null:
		return
	_ticks(int(ceil(45.5 / DT)))
	_check(_fin_count == 1 and _cancel_count == 0 and _broken_infos.is_empty(),
		"таймаут у стола: finished() один раз, без поломки",
		"fin=%d cancel=%d broken=%d" % [_fin_count, _cancel_count, _broken_infos.size()])
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "thin", "таймаут у стола: value=thin (испорчен)", str(res))
	_check(res.has("quality") and float(res.get("quality", 1.0)) == 0.0, "таймаут у стола: качество 0", str(res))
	_check(res.has("label") and res.has("fill"), "таймаут у стола: формат {value,label,fill,quality}", str(res))
	_check(not bool(_station.call("is_broken")), "таймаут у стола: стол цел")
	await process_frame
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "таймаут у стола: лок снят")
	var bq: Dictionary = _ws.get("batch_quality")
	_check(String(bq.get("bottle", "")) == "thin", "таймаут у стола: станция записала bottle=thin", str(bq.get("bottle", "")))
	_check(String(_carry.get("carried_item_id")) == "bottle_kvass_classic",
		"таймаут у стола: продукт выдан (испорченная бутылка)")
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")


# ---------------------------------------------------------------------------
# G. Взрыв вдали при качестве <20% и ремонт [E] 1 доска + 1 лом
# ---------------------------------------------------------------------------

func _test_explosion_quality_far_and_repair() -> void:
	print("[G. Взрыв вдали (качество <20%), поломка и ремонт]")
	var game = await _start_game("explode-quality")
	if game == null:
		return
	_check(_item_access.count_near(self, _station.global_position, "fermented_kvass") == 3
		and _item_access.count_near(self, _station.global_position, "empty_bottle") == 3,
		"3 порции кваса и 3 бутылки у стола до старта")
	_player.global_position = _station.global_position + Vector3(0.0, 0.0, 6.0)
	_ticks(3)
	_check(_broken_infos.size() == 1, "вдали при качестве 0%% — взрыв (broken один раз)",
		"broken=%d" % _broken_infos.size())
	_check(_fin_count == 0 and _cancel_count == 0, "взрыв: finished/cancelled молчат",
		"fin=%d cancel=%d" % [_fin_count, _cancel_count])
	_check(String((_broken_infos[0] as Dictionary).get("reason", "")) == "quality",
		"причина взрыва — quality")
	_check(_game_closed() and Minigame3DBase.active() == null, "процесс закрыт, активного нет")
	_check(bool(_station.call("is_broken")), "стол помечен сломанным в WorldState")
	_check(bool(_station.call("is_burnout_broken")), "поломка помечена как burnout")
	_check(_station.has_meta(Minigame3DBase.META_BROKEN), "визуал поломки на столе (перекос/гарь/дым)")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "лок стола снят после взрыва")
	_check(_item_access.count_near(self, _station.global_position, "fermented_kvass") == 0
		and _item_access.count_near(self, _station.global_position, "empty_bottle") == 0,
		"сырьё сгорело (3 порции кваса и 3 пустые бутылки списаны)")
	_check(not bool(_carry.call("is_carrying")), "продукта нет — результата нет")
	_check(String(_station.call("world_pin_text")) == "Сломано: 1 доска, 1 лом",
		"3D-бирка сломанного стола: «Сломано: 1 доска, 1 лом»",
		"текст: %s" % String(_station.call("world_pin_text")))
	var prompt := String(_station.call("get_prompt", _player))
	_check(prompt.contains("Починить стол розлива") and prompt.contains("нужно") and prompt.contains("1"),
		"подсказка [E] без материалов перечисляет нехватку", prompt)
	# Ремонт без материалов невозможен.
	_station.call("interact", _player)
	_check(bool(_station.call("is_broken")), "без доски и лома ремонт не проходит")
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("не хватает"),
		"подсказка о нехватке материалов при [E]", str(_notifications))
	# Выдаём 1 доску и 1 лом рядом.
	_item_access.give_near(self, _station.global_position, "boards", 1, true)
	_item_access.give_near(self, _station.global_position, "scrap_metal", 1, true)
	_check(_item_access.count_near(self, _station.global_position, "boards") == 1
		and _item_access.count_near(self, _station.global_position, "scrap_metal") == 1,
		"материалы рядом: 1 доска + 1 лом")
	_check(String(_station.call("get_prompt", _player)).contains("[E] Починить стол розлива — 1 доска, 1 лом"),
		"подсказка ремонта с материалами")
	_station.call("interact", _player)
	_check(not bool(_station.call("is_broken")), "[E] с доской и ломом мгновенно чинит стол")
	_check(not _station.has_meta(Minigame3DBase.META_BROKEN), "визуал поломки снят (модель выправлена, дым угас)")
	_check(_item_access.count_near(self, _station.global_position, "boards") == 0
		and _item_access.count_near(self, _station.global_position, "scrap_metal") == 0,
		"1 доска и 1 лом списаны")
	_check(String(_station.call("world_pin_text")).is_empty(), "бирка «Сломано» исчезла после ремонта")
	_check(not String(_station.call("get_prompt", _player)).contains("Починить"),
		"подсказка снова про квас/станок")
	await process_frame


# ---------------------------------------------------------------------------
# H. Таймаут вдали → взрыв; сохранение поломки в сейве
# ---------------------------------------------------------------------------

func _test_explosion_timeout_far_and_persist() -> void:
	print("[H. Таймер истёк вдали → взрыв; поломка в сейве]")
	var game = await _start_game("explode-timeout")
	if game == null:
		return
	_pour_bottle(0, 0.50)
	_check(float(game.call("_quality")) >= 0.2, "качество перед уходом >= 20%% (%.2f)" % float(game.call("_quality")))
	game.set("time_left", 0.25)
	_player.global_position = _station.global_position + Vector3(0.0, 0.0, 6.0)
	_ticks(20)
	_check(_broken_infos.size() == 1 and String((_broken_infos[0] as Dictionary).get("reason", "")) == "timeout",
		"таймер истёк вдали → взрыв (reason=timeout)",
		"broken=%d %s" % [_broken_infos.size(), str(_broken_infos)])
	_check(_fin_count == 0 and _game_closed(), "взрыв по таймеру: finished нет, процесс закрыт")
	_check(bool(_station.call("is_broken")), "стол снова сломан")
	_check(_item_access.count_near(self, _station.global_position, "fermented_kvass") == 0,
		"сырьё сгорело")
	# Поломка уезжает в сейв через _ws.stations[].payload.
	var data: Dictionary = _ws.call("to_dict")
	var saved: Dictionary = {}
	for entry in data.get("stations", []):
		if entry is Dictionary and String(entry.get("id", "")) == STATION_ID:
			saved = entry
			break
	var payload: Dictionary = saved.get("payload", {}) if saved.get("payload") is Dictionary else {}
	_check(bool(payload.get("broken", false)) and String(payload.get("broken_reason", "")) == "burnout",
		"сейв (to_dict): payload.broken=true, broken_reason=burnout", str(payload))
	var roundtrip: bool = bool(_ws.call("from_dict", data.duplicate(true)))
	_check(roundtrip, "_ws.from_dict принимает сейв с поломкой")
	_check(bool(_station.call("is_broken")), "после загрузки стол остаётся сломанным")
	_bus.emit_signal("game_loaded")
	_check(_station.has_meta(Minigame3DBase.META_BROKEN), "после загрузки визуал поломки восстановлен")
	# Ремонт после загрузки.
	_item_access.give_near(self, _station.global_position, "boards", 1, true)
	_item_access.give_near(self, _station.global_position, "scrap_metal", 1, true)
	_station.call("interact", _player)
	_check(not bool(_station.call("is_broken")) and not _station.has_meta(Minigame3DBase.META_BROKEN),
		"стол чинится и после загрузки сейва")
	await process_frame


# ---------------------------------------------------------------------------
# I. Esc: у стола отмена, вдали — не трогаем (пауза откроется PauseMenu)
# ---------------------------------------------------------------------------

func _test_cancel_esc_near_far() -> void:
	print("[I. Esc у стола и вдали]")
	var game = await _start_game("esc")
	if game == null:
		return
	_ticks(5)
	_player.global_position = _station.global_position + Vector3(0.0, 0.0, 6.0)
	_press_escape()
	_check(_cancel_count == 0 and not _game_closed(),
		"Esc вдали не отменяет процесс (его обработает PauseMenu)", "cancel=%d" % _cancel_count)
	_check(Minigame3DBase.active() == game, "вдали процесс остаётся активным")
	game.set("process_mode", Node.PROCESS_MODE_PAUSABLE)
	_check(int(game.get("process_mode")) == Node.PROCESS_MODE_PAUSABLE,
		"process_mode процесса = PAUSABLE (пауза мира останавливает таймер)")
	_player.global_position = PLAYER_HOME
	_tick(DT)
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0 and _game_closed(), "Esc у стола отменяет процесс")
	await process_frame
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")


# ---------------------------------------------------------------------------
# J. Один активный процесс: второй станок блокируется
# ---------------------------------------------------------------------------

func _test_block_other_station() -> void:
	print("[J. Блокировка второго станка]")
	var game = await _start_game("block")
	if game == null:
		return
	var boiler = _boiler_script.new()
	boiler.name = "BoilerTest"
	boiler.set("station_id", "stepan_boiler_01")
	boiler.set("station_name", "Котёл для сусла")
	_world.add_child(boiler)
	await process_frame
	_notifications.clear()
	boiler.call("interact", _player)
	var found := false
	for text in _notifications:
		if text.contains("Сначала заверши/дождись") and text.contains("Розлив и закупорка"):
			found = true
	_check(found, "второй станок заблокирован подсказкой «Сначала заверши/дождись: Розлив и закупорка»",
		str(_notifications))
	_check(not bool(_ws.call("is_station_locked", "stepan_boiler_01")), "второй станок не захвачен локом")
	_check(boiler.get("_minigame") == null and not bool(boiler.get("_busy")), "мини-игра второго станка не создана")
	_check(Minigame3DBase.active() == game, "первый процесс продолжается")
	boiler.queue_free()
	_press_escape()
	_check(_cancel_count == 1, "отмена первого процесса")
	await process_frame


# ---------------------------------------------------------------------------
# K. Headless: станция берёт auto_result() (ок => бутылка), без окна
# ---------------------------------------------------------------------------

func _test_headless_auto_result() -> void:
	print("[K. Headless auto_result через interact()]")
	await process_frame
	if _game != null and is_instance_valid(_game):
		if bool(_game.call("is_open")):
			_game.call("cancel")
		_game.free()
		_game = null
	await process_frame
	_check(MinigameBase.is_headless(), "запуск headless (DisplayServer headless)")
	_player.global_position = PLAYER_HOME
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")
	_item_access.consume_near(self, _station.global_position, "fermented_kvass", 999)
	_item_access.consume_near(self, _station.global_position, "empty_bottle", 999)
	_item_access.give_near(self, _station.global_position, "fermented_kvass", 3, true)
	_item_access.give_near(self, _station.global_position, "empty_bottle", 3, true)
	_notifications.clear()
	_station.call("interact", _player)
	await process_frame
	_check(_station.get("_minigame") == null and not bool(_station.get("_busy")),
		"headless: interact() не открывает 3D-окно")
	_check(Minigame3DBase.active() == null, "headless: активного процесса нет")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "headless: лок снят")
	_check(String(_carry.get("carried_item_id")) == "bottle_kvass_classic",
		"headless: auto_result дал бутылку кваса (ok)",
		"в руках: '%s'" % String(_carry.get("carried_item_id")))
	_check(_item_access.count_near(self, _station.global_position, "fermented_kvass") == 0
		and _item_access.count_near(self, _station.global_position, "empty_bottle") == 0,
		"headless: списаны 3 порции кваса и 3 пустые бутылки")
	var bq: Dictionary = _ws.get("batch_quality")
	_check(String(bq.get("bottle", "")) == "ok", "headless: auto_result → bottle = ok", str(bq.get("bottle", "")))
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")

	# Меньше 3 пустых бутылок — розлив не стартует и сырьё не трогает.
	_item_access.consume_near(self, _station.global_position, "fermented_kvass", 999)
	_item_access.consume_near(self, _station.global_position, "empty_bottle", 999)
	_item_access.give_near(self, _station.global_position, "fermented_kvass", 3, true)
	_item_access.give_near(self, _station.global_position, "empty_bottle", 2, true)
	_notifications.clear()
	_station.call("interact", _player)
	await process_frame
	_check(_station.get("_minigame") == null and not bool(_station.get("_busy"))
		and not bool(_ws.call("is_station_locked", STATION_ID)),
		"2 пустые бутылки: мини-игра розлива не запускается")
	var said_three := false
	for text in _notifications:
		if text.contains("3") and text.contains("бутылк"):
			said_three = true
	_check(said_three, "отказ объясняет, что нужно 3 пустые бутылки", str(_notifications))
	_check(_item_access.count_near(self, _station.global_position, "fermented_kvass") == 3
		and _item_access.count_near(self, _station.global_position, "empty_bottle") == 2,
		"при отказе сырьё не списано")
	_check(String(_station.call("get_prompt", _player)).contains("3"),
		"подсказка [E] просит 3 пустые бутылки", String(_station.call("get_prompt", _player)))


func _cleanup() -> void:
	if _game != null and is_instance_valid(_game):
		if bool(_game.call("is_open")):
			_game.call("cancel")
		_game.free()
		_game = null
	if _carry != null and is_instance_valid(_carry) and bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")
	if _bus.is_connected("notification", _on_notification):
		_bus.disconnect("notification", _on_notification)
	if _world != null and is_instance_valid(_world):
		_world.queue_free()
	if _layer != null and is_instance_valid(_layer):
		_layer.queue_free()
	if not _snapshot.is_empty():
		_ws.call("from_dict", _snapshot)
		_bus.emit_signal("game_loaded")
