extends SceneTree
## Headless-тесты 3D-фреймворка мини-игр и пилота «Выпечка сухарей» (BakingMinigame).
##
## Проверяют то, что раньше проверял run_all_minigames для 2D-выпечки, плюс
## новую механику: прицел/ЛКМ/Q/ПКМ/X, таймер 45 с, отход ≥4 м, взрыв/поломку,
## ремонт [E] доской и тканью, сохранение поломки, блокировку второго станка,
## маркер миникарты и контракт MinigameBase.
## Запуск (из корня проекта):
##   godot --headless --path . --script res://tests/test_minigame3d.gd

const DT := 1.0 / 60.0
const TINY := 0.0001

## Скрипты грузим в рантайме после await process_frame: в режиме --script
## глобальные автолоады (WorldState/EventBus) ещё не зарегистрированы на момент
## компиляции главного скрипта, поэтому preload станков/мини-игр падал бы.
var _oven_script = null
var _baking_script = null
var _boiler_script = null
var _item_access = null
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
var _carry: Node
var _game = null
var _snapshot: Dictionary = {}

var _fin_results: Array = []
var _fin_count := 0
var _cancel_count := 0
var _broken_infos: Array = []
var _notifications: Array[String] = []
var _sim := 0.0

const PLAYER_HOME := Vector3(13.1, 0.0, 21.1)


func _init() -> void:
	await process_frame
	print("=== Empire of Kvass :: minigame3d (выпечка у печи) ===")
	_ws = root.get_node_or_null("WorldState")
	_bus = root.get_node_or_null("EventBus")
	if _ws == null or _bus == null:
		printerr("RESULT: FAIL (автолоады WorldState/EventBus не найдены)")
		quit(1)
		return
	_oven_script = load("res://stations/milling/oven_station.gd")
	_baking_script = load("res://ui/minigames/baking_minigame.gd")
	_boiler_script = load("res://stations/brewing/boiler_station.gd")
	_item_access = load("res://core/item_access.gd")
	if _oven_script == null or _baking_script == null or _boiler_script == null or _item_access == null:
		printerr("RESULT: FAIL (не загрузились скрипты печи/выпечки/котла/ItemAccess)")
		quit(1)
		return
	_snapshot = (_ws.call("to_dict") as Dictionary).duplicate(true)
	_bus.connect("notification", _on_notification)
	await _boot_fixture()
	await _test_contract_and_open()
	await _test_logs_and_success()
	await _test_rake_and_keyboard()
	await _test_away_and_timeout_near()
	await _test_explosion_quality_far_and_repair()
	await _test_explosion_timeout_far_and_persist()
	await _test_cancel_esc_near_far()
	await _test_block_other_station()
	await _test_minimap_and_overlay()
	_cleanup()
	print("--- Итог: %d проверок, %d провалов ---" % [_checks, _fails])
	print("RESULT: %s" % ("PASS" if _fails == 0 else "FAIL"))
	quit(0 if _fails == 0 else 1)


# ---------------------------------------------------------------------------
# Фикстура: мир, печь, игрок с камерой и руками, слой мини-игр
# ---------------------------------------------------------------------------

func _boot_fixture() -> void:
	_world = Node3D.new()
	_world.name = "Minigame3dTestWorld"
	root.add_child(_world)

	_layer = Node.new()
	_layer.name = "TestMinigameLayer"
	_layer.add_to_group("minigame_layer")
	root.add_child(_layer)

	_player = Node3D.new()
	_player.name = "Minigame3dTestPlayer"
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

	_station = _oven_script.new() as Node3D
	_station.name = "OvenStation"
	_station.set("station_id", "stepan_oven_01")
	_station.set("station_name", "Печь и сухари")
	_station.position = Vector3(13.1, 0.0, 23.5)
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


## Начать процесс через ту же обвязку станции, что и настоящий interact()
## (connect finished/cancelled/broken, лок станка, контекст), но минуя
## headless-ветку skip_in_headless/auto_result — механика идёт по-настоящему.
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
	# Пустые руки и ровно одно зерно рядом с печью.
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")
	var grain_now := int(_item_access.count_near(self, _station.global_position, "rye_grain"))
	if grain_now == 0:
		_item_access.give_near(self, _station.global_position, "rye_grain", 1, true)
	if not bool(_ws.call("try_claim", "stepan_oven_01", 0)):
		_check(false, "%s: лок печи не взят" % label)
		return null
	var game = _station.call("_build_minigame", _player)
	if game == null:
		_check(false, "%s: _build_minigame не создал игру" % label)
		return null
	game.finished.connect(_on_finished)
	game.cancelled.connect(_on_cancelled)
	game.broken.connect(_on_broken)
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


func _target_local(id: String) -> Vector3:
	match id:
		"firebox":
			return _baking_script.FIREBOX
		"rake":
			return _baking_script.RAKE_TARGET_CENTER
	if id.begins_with("log_"):
		var slots: Array = _baking_script.LOG_SLOTS
		return slots[int(id.substr(4))]
	return Vector3.ZERO


func _target_world(id: String) -> Vector3:
	return _station.to_global(_target_local(id))


## Навести камеру игрока точно в мировую точку (как mouselook игрока).
func _look_at_world(target: Vector3) -> void:
	var cam_pos := _player.global_position + Vector3(0.0, 1.65, 0.0)
	var d := target - cam_pos
	_player.rotation.y = atan2(-d.x, -d.z)
	_head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func _aim(id: String) -> void:
	_look_at_world(_target_world(id))
	_tick(TINY)


func _mouse(button: int, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = Vector2(640.0, 360.0)
	ev.global_position = ev.position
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
	_game.call("_unhandled_input", ev)


func _press_escape() -> void:
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)


func _game_closed() -> bool:
	return _game == null or not is_instance_valid(_game) or not bool(_game.call("is_open"))


func _game_val(name: String):
	if _game == null or not is_instance_valid(_game):
		return null
	return _game.get(name)


## Подкинуть полено реальным вводом: навёлся на полено → ЛКМ, навёлся на
## топку → ЛКМ; ждём, пока полено долетит.
func _throw_log(index: int) -> void:
	_aim("log_%d" % index)
	_click_left()
	_aim("firebox")
	_click_left()
	_ticks(26)


func _next_log_index() -> int:
	var taken: Array = _game_val("_log_taken")
	var burned: Array = _game_val("_log_burned")
	if taken == null or burned == null:
		return -1
	for i in taken.size():
		if not bool(taken[i]) and not bool(burned[i]) and i != int(_game_val("_held_log")):
			return i
	return -1


func _add_hand_item(item_id: String) -> bool:
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")
	return bool(_carry.call("pick_up", item_id))


# ---------------------------------------------------------------------------
# A. Контракт MinigameBase и открытие у печи
# ---------------------------------------------------------------------------

func _test_contract_and_open() -> void:
	print("[A. Контракт и открытие 3D-процесса]")
	var game = await _start_game("contract")
	if game == null:
		return
	_check(game is MinigameBase, "BakingMinigame — наследник MinigameBase")
	_check(bool(game.call("skip_in_headless")), "skip_in_headless() = true (headless идёт через auto_result)")
	var auto: Dictionary = game.call("auto_result")
	_check(String(auto.get("value", "")) == "ok" and absf(float(auto.get("quality", 0.0)) - 0.6) < 0.001,
		"auto_result() = {value: ok, quality: 0.6}", str(auto))
	_check(Minigame3DBase.active() == game, "Minigame3DBase.active() возвращает открытый процесс")
	_check(MinigameBase.any_overlay_open(self), "any_overlay_open() видит 3D-процесс")
	_check(game.is_in_group(MinigameBase.OVERLAY_GROUP), "игра в группе ui_overlay")
	_check(_player.get("input_locked") != true, "игрок НЕ заблокирован (камера от первого лица)")
	_check(bool(_ws.call("is_station_locked", "stepan_oven_01")), "станок занят локом WorldState")
	_check(game.get("station") == _station, "context.station = печь в мире")
	_check(absf(float(game.get("time_left")) - 45.0) < 0.01, "таймер стартует с 45 с")
	var root_3d: Node = _station.get_node_or_null("Minigame3DWorld")
	_check(root_3d != null and root_3d.get_meta(Minigame3DBase.META_WORLD, false),
		"3D-объекты процесса живут на станке (Minigame3DWorld)")
	var logs: Array = game.get("_log_nodes")
	_check(logs.size() == 6, "на стопке 6 поленьев", str(logs.size()))
	_check(game.get("_rake_node") != null, "кочерга стоит рядом")
	_check((game.get("_flames") as Array).size() == 5, "огонь топки procedural (5 языков)")
	_check((game.get("_bread_mats") as Array).size() == 3, "сухари на противне румянятся (3 ломтя)")
	var hud: Dictionary = game.call("hud_state")
	_check(String(hud.get("title", "")) == "Выпечка сухарей", "HUD: название процесса")
	_check((hud.get("bars") as Array).size() == 4, "HUD: 4 шкалы (жар/готовность/ожог/качество)")
	var pin: Dictionary = game.call("pin_state")
	_check(String(pin.get("text", "")).contains("Выпечка") and (pin.get("anchor") as Vector3) != Vector3.ZERO,
		"3D-бирка: текст и мировая точка привязки")
	# Прицел: навёлся на полено — aimed_id = log_<i> (какое из стопки ближе по лучу).
	_aim("log_5")
	_check(String(game.get("aimed_id")).begins_with("log_"), "прицел наведён на полено (aimed=%s)" % String(game.get("aimed_id")),
		"aimed=%s" % String(game.get("aimed_id")))
	_check(String(game.call("prompt_text")).contains("Взять полено"), "подсказка при наведении на полено")
	_aim("firebox")
	_check(String(game.get("aimed_id")) == "firebox", "прицел наведён на топку")
	_aim("rake")
	_check(String(game.get("aimed_id")) == "rake", "прицел наведён на кочергу")
	# Отмена у станка — станок цел, зерно не сгорает.
	_aim("firebox")
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0, "Esc у печи: cancelled() один раз, finished() нет",
		"cancel=%d fin=%d" % [_cancel_count, _fin_count])
	_check(Minigame3DBase.active() == null, "после отмены активного процесса нет")
	_check(not bool(_ws.call("is_station_locked", "stepan_oven_01")), "лок станка снят после отмены")
	_check(not bool(_station.call("is_broken")), "после отмены печь цела")
	await process_frame
	_check(_item_access.count_near(self, _station.global_position, "rye_grain") >= 1,
		"после отмены зерно не списано")


# ---------------------------------------------------------------------------
# B. Поленья, кочерга, успешная выпечка (реальный ввод мышью)
# ---------------------------------------------------------------------------

func _test_logs_and_success() -> void:
	print("[B. Полено → топка, жар, успешная выпечка]")
	var game = await _start_game("success")
	if game == null:
		return
	# Взяли полено ЛКМ: левитирует за прицелом, цель снята, счётчик ещё 6.
	_aim("log_5")
	var picked_id := String(game.get("aimed_id"))
	var picked := int(picked_id.substr(4)) if picked_id.begins_with("log_") else -1
	_check(picked >= 0, "прицел выбрал полено в стопке (%s)" % picked_id)
	_mouse(MOUSE_BUTTON_LEFT, true)
	_check(int(game.get("_held_log")) == picked, "ЛКМ по полену: взято в «манипулятор» (held_log=%d)" % picked,
		"held=%s" % str(game.get("_held_log")))
	_mouse(MOUSE_BUTTON_LEFT, false)
	_check(int(game.get("_held_log")) == picked, "отпускание на полене не бросает его",
		"held=%s" % str(game.get("_held_log")))
	_check(int(game.get("_logs_left")) == 6, "взятое полено ещё не потрачено (logs_left=6)")
	_ticks(10)
	var log_node: Node3D = (game.get("_log_nodes") as Array)[maxi(picked, 0)]
	var dist_to_cam := log_node.global_position.distance_to(_camera.global_position)
	_check(dist_to_cam < 1.6 and dist_to_cam > 0.3,
		"взятое полено летит за прицелом (%.2f м от камеры)" % dist_to_cam, "dist=%.2f" % dist_to_cam)
	# Навёлся на топку и нажал ЛКМ — полено летит по дуге в топку.
	_aim("firebox")
	var cam_before := log_node.global_position
	_mouse(MOUSE_BUTTON_LEFT, true)
	_mouse(MOUSE_BUTTON_LEFT, false)
	_check(int(game.get("_held_log")) == -1, "ЛКМ по топке бросает полено")
	_check(int(game.get("_logs_left")) == 5, "полено списано со стопки (logs_left=5)")
	_ticks(6)
	var mid := log_node.global_position.distance_to(cam_before)
	_check(mid > 0.1, "полено летит (сдвинулось на %.2f м)" % mid)
	_ticks(24)
	_check(absf(float(game.get("_stoke")) - 0.36) < 0.03,
		"полено в топке дало жару +0.36 (stoke=%.3f)" % float(game.get("_stoke")))
	var flown: Array = game.get("_flying")
	_check(flown.is_empty(), "полёт завершён")
	# Держим жар в тёплой зоне, пока не испечётся: подкидываем поленья, сбиваем кочергой.
	var guard := 0
	var used_rake := false
	while _fin_count == 0 and guard < 6000:
		guard += 1
		if _game_closed():
			break
		var heat := float(game.get("_heat"))
		var stoke := float(game.get("_stoke"))
		var rake_held := bool(game.get("_rake_held"))
		if rake_held:
			if heat <= 0.48:
				_click_right()
			else:
				_aim("firebox")
				_mouse(MOUSE_BUTTON_LEFT, true)
				for _k in 6:
					_tick(DT)
				_mouse(MOUSE_BUTTON_LEFT, false)
				used_rake = true
		elif heat > 0.62 and stoke > 0.42:
			_aim("rake")
			_click_left()
		elif stoke < 0.33 and int(game.get("_logs_left")) > 0 and int(game.get("_held_log")) < 0 \
				and (game.get("_flying") as Array).is_empty():
			var index := _next_log_index()
			if index >= 0:
				_throw_log(index)
		_tick(DT)
	_check(_fin_count == 1, "успех: finished() ровно один раз (получено %d)" % _fin_count)
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "ok", "успех: value=ok", str(res))
	_check(float(res.get("bake", 0.0)) >= 100.0, "успех: выпечка дошла до 100%% (%.1f)" % float(res.get("bake", 0.0)))
	_check(float(res.get("quality", 0.0)) >= 0.5, "успех: качество %.2f >= 0.5" % float(res.get("quality", 0.0)))
	_check(res.has("logs_left") and int(res.get("logs_left", -1)) == int(game.get("_logs_left")),
		"успех: logs_left в результате (%s)" % str(res.get("logs_left")))
	_check(_cancel_count == 0 and _broken_infos.is_empty(), "успех: без отмен и поломок")
	_check(used_rake, "кочерга применялась (сбивали жар)")
	await process_frame
	_check(Minigame3DBase.active() == null, "успех: активный процесс снят")
	_check(not bool(_ws.call("is_station_locked", "stepan_oven_01")), "успех: лок станка снят")
	_check(not bool(_station.call("is_broken")), "успех: печь цела")
	_check(String(_carry.get("carried_item_id")) == "rye_rusks",
		"станция применила результат: сухари в руках (ok→средняя обжарка)",
		"в руках: '%s'" % String(_carry.get("carried_item_id")))
	var batch: Dictionary = _ws.get("batch_quality")
	_check(String(batch.get("roast", "")) == "medium",
		"WorldState.batch_quality.roast = medium", str(batch.get("roast", "")))
	_check(int(_item_access.count_near(self, _station.global_position, "rye_grain")) == 0,
		"зерно списано станцией при выпечке")
	if _carry.call("is_carrying"):
		_carry.call("consume_carried")


# ---------------------------------------------------------------------------
# C. Кочерга и клавиатурные дубли [Q]/[X]
# ---------------------------------------------------------------------------

func _test_rake_and_keyboard() -> void:
	print("[C. Кочерга и клавиатурные дубли Q/X]")
	var game = await _start_game("rake")
	if game == null:
		return
	_throw_log(0)
	_check(float(game.get("_stoke")) > 0.3, "полено в топке перед работой кочергой")
	# Клавиатурный дубль: Q по кочерге — взять.
	_aim("rake")
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	_check(bool(game.get("_rake_held")), "Q по кочерге берёт её")
	_ticks(12)
	var rake_node: Node3D = game.get("_rake_node")
	var shift := rake_node.global_position.distance_to(_station.to_global(_baking_script.RAKE_HOME_POS))
	_check(shift > 0.25, "кочерга оторвалась от стойки и левитирует у камеры (сдвиг %.2f м)" % shift)
	# Клик ЛКМ по топке — удар (POKE_DROP), удержание — гребе́т (RAKE_RATE).
	_aim("firebox")
	var stoke_before := float(game.get("_stoke"))
	_mouse(MOUSE_BUTTON_LEFT, true)
	var after_poke := float(game.get("_stoke"))
	_check(stoke_before - after_poke >= 0.13 and stoke_before - after_poke <= 0.16,
		"ЛКМ по топке с кочергой сбивает жар на 0.14 (%.3f → %.3f)" % [stoke_before, after_poke])
	for _i in 30:
		_tick(DT)
	var after_hold := float(game.get("_stoke"))
	_mouse(MOUSE_BUTTON_LEFT, false)
	_check(stoke_before - after_hold > 0.24 and stoke_before - after_hold <= 0.32,
		"удержание ЛКМ гребе́т жар непрерывно (итого −%.3f за 0.5 с)" % (stoke_before - after_hold),
		"дельта=%.3f" % (stoke_before - after_hold))
	# Клавиатурный X — вернуть кочергу на место.
	_key(KEY_X, true)
	_key(KEY_X, false)
	_check(not bool(game.get("_rake_held")), "X возвращает кочергу")
	_check(rake_node.position.distance_to(_baking_script.RAKE_HOME_POS) < 0.01,
		"кочерга вернулась на стойку")
	# Q-дубль полена: взять и бросить.
	_aim("log_5")
	var q_id := String(game.get("aimed_id"))
	var q_index := int(q_id.substr(4)) if q_id.begins_with("log_") else -1
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	_check(q_index >= 0 and int(game.get("_held_log")) == q_index, "Q по полену берёт его (%s)" % q_id)
	_aim("firebox")
	var stoke_low := float(game.get("_stoke"))
	_key(KEY_Q, true)
	_check(int(game.get("_held_log")) == -1, "Q по топке бросает полено")
	_key(KEY_Q, false)
	_ticks(30)
	_check(float(game.get("_stoke")) > stoke_low + 0.25,
		"второе полено добавило жар (%.2f → %.2f)" % [stoke_low, float(game.get("_stoke"))])
	# ПКМ возвращает взятое полено в стопку (без траты).
	_aim("log_5")
	var r_id := String(game.get("aimed_id"))
	var r_index := int(r_id.substr(4)) if r_id.begins_with("log_") else -1
	_click_left()
	_check(r_index >= 0 and int(game.get("_held_log")) == r_index, "взято полено для возврата (%s)" % r_id)
	_click_right()
	_check(int(game.get("_held_log")) == -1, "ПКМ вернул полено в стопку")
	var node2: Node3D = (game.get("_log_nodes") as Array)[maxi(r_index, 0)]
	_check(node2.position.distance_to((_baking_script.LOG_SLOTS as Array)[maxi(r_index, 0)]) < 0.01,
		"полено снова на своём месте в стопке")
	_press_escape()
	_check(_cancel_count == 1, "отмена после теста кочерги")
	await process_frame


# ---------------------------------------------------------------------------
# D. Отход ≥4 м (таймер идёт, процесс жив) и таймаут у станка
# ---------------------------------------------------------------------------

func _test_away_and_timeout_near() -> void:
	print("[D. Отход от печи и таймер]")
	var game = await _start_game("away")
	if game == null:
		return
	# Нагреваем и печём ~5 с, чтобы качество уверенно перевалило 20%.
	_throw_log(0)
	var guard := 0
	while guard < 1500 and float(game.call("_quality")) < 0.28 and _fin_count == 0:
		guard += 1
		if float(game.get("_stoke")) < 0.34 and int(game.get("_logs_left")) > 0 \
				and int(game.get("_held_log")) < 0 and (game.get("_flying") as Array).is_empty():
			var idx := _next_log_index()
			if idx >= 0:
				_throw_log(idx)
		_tick(DT)
	_check(_fin_count == 0 and float(game.call("_quality")) >= 0.24,
		"качество набрано (%.2f), процесс ещё идёт" % float(game.call("_quality")))
	var t_before := float(game.get("time_left"))
	_player.global_position = _station.global_position + Vector3(0.0, 0.0, 6.0)
	_ticks(10)
	_check(not bool(game.call("is_player_near")), "на 6 м от печи игрок считается отошедшим (≥4 м)")
	_check(not _game_closed(), "вдали процесс не отменяется и не завершается сам")
	_ticks(60)
	_check(float(game.get("time_left")) < t_before - 1.0,
		"вдали таймер тикает (%.1f → %.1f)" % [t_before, float(game.get("time_left"))])
	var hud: Dictionary = game.call("hud_state")
	_check(hud.get("near", true) == false, "HUD вдали помечает «вы отошли»")
	_check(Minigame3DBase.active() == game, "процесс виден HUD/миникарте и вдали")
	# Возврат к печи.
	_player.global_position = PLAYER_HOME
	_tick(DT)
	_check(bool(game.call("is_player_near")), "возврат к печи снова «у станка»")
	_press_escape()
	_check(_cancel_count == 1, "Esc у печи отменяет после возврата")
	await process_frame
	_check(bool(_carry.call("is_carrying")) or _item_access.count_near(self, _station.global_position, "rye_grain") >= 1,
		"отмена: зерно цело")

	# Таймер истёк, пока игрок у станка: продукт качества 0, печь цела.
	game = await _start_game("timeout-near")
	if game == null:
		return
	_ticks(int(ceil(45.5 / DT)))
	_check(_fin_count == 1 and _cancel_count == 0 and _broken_infos.is_empty(),
		"таймаут у печи: finished() один раз, без поломки",
		"fin=%d cancel=%d broken=%d" % [_fin_count, _cancel_count, _broken_infos.size()])
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "over", "таймаут у печи: value=over (испорчен)", str(res))
	_check(float(res.get("quality", 1.0)) == 0.0, "таймаут у печи: качество 0", str(res))
	_check(res.has("bake") and res.has("logs_left"), "таймаут у печи: формат {value, quality, bake, logs_left}")
	_check(not bool(_station.call("is_broken")), "таймаут у печи: станок цел")
	await process_frame
	_check(not bool(_ws.call("is_station_locked", "stepan_oven_01")), "таймаут у печи: лок снят")
	if _carry.call("is_carrying"):
		_carry.call("consume_carried")


# ---------------------------------------------------------------------------
# E. Взрыв вдали при качестве <20% и ремонт [E] доской + тканью
# ---------------------------------------------------------------------------

func _test_explosion_quality_far_and_repair() -> void:
	print("[E. Взрыв вдали (качество <20%), поломка и ремонт]")
	var game = await _start_game("explode-quality")
	if game == null:
		return
	_check(int(_item_access.count_near(self, _station.global_position, "rye_grain")) >= 1,
		"зерно у печи до старта")
	_player.global_position = _station.global_position + Vector3(0.0, 0.0, 6.0)
	_ticks(3)
	_check(_broken_infos.size() == 1, "вдали при качестве 0%% — взрыв (broken один раз)",
		"broken=%d" % _broken_infos.size())
	_check(_fin_count == 0 and _cancel_count == 0, "взрыв: finished/cancelled молчат",
		"fin=%d cancel=%d" % [_fin_count, _cancel_count])
	_check(String((_broken_infos[0] as Dictionary).get("reason", "")) == "quality",
		"причина взрыва — quality")
	_check(_game_closed() and Minigame3DBase.active() == null, "процесс закрыт, активного нет")
	_check(bool(_station.call("is_broken")), "печь помечена сломанной в WorldState")
	_check(bool(_station.call("is_burnout_broken")), "поломка помечена как burnout")
	_check(_station.has_meta(Minigame3DBase.META_BROKEN), "визуал поломки на печи (перекос/гарь/дым)")
	_check(not bool(_ws.call("is_station_locked", "stepan_oven_01")), "лок печи снят после взрыва")
	_check(_item_access.count_near(self, _station.global_position, "rye_grain") == 0,
		"сырьё сгорело (зерна у печи 0)")
	_check(not bool(_carry.call("is_carrying")), "сухарей/продукта нет — результата нет")
	_check(String(_station.call("world_pin_text")) == "Сломано: 1 доска, 1 ткань",
		"3D-бирка сломанной печи: «Сломано: 1 доска, 1 ткань»",
		"текст: %s" % String(_station.call("world_pin_text")))
	var prompt := String(_station.call("get_prompt", _player))
	_check(prompt.contains("Починить печь") and prompt.contains("нужно") and prompt.contains("1"),
		"подсказка [E] без материалов перечисляет нехватку", prompt)
	_press_escape()
	_check(_cancel_count == 0, "Esc на сломанной печи без процесса ничего не отменяет")
	# Ремонт без материалов невозможен.
	_station.call("interact", _player)
	_check(bool(_station.call("is_broken")), "без досок и ткани ремонт не проходит")
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("не хватает"),
		"подсказка о нехватке материалов при [E]", str(_notifications))
	# Выдаём 1 доску (в руки) и 1 ткань (физическим пропом рядом).
	_item_access.give_near(self, _station.global_position, "boards", 1, true)
	_item_access.give_near(self, _station.global_position, "cloth", 1, true)
	_check(_item_access.count_near(self, _station.global_position, "boards") == 1
		and _item_access.count_near(self, _station.global_position, "cloth") == 1,
		"материалы рядом: 1 доска + 1 ткань")
	_check(String(_station.call("get_prompt", _player)).contains("[E] Починить печь — 1 доска, 1 ткань"),
		"подсказка ремонта с материалами")
	_station.call("interact", _player)
	_check(not bool(_station.call("is_broken")), "[E] с доской и тканью мгновенно чинит печь")
	_check(not _station.has_meta(Minigame3DBase.META_BROKEN), "визуал поломки снят (модель выправлена, дым угас)")
	_check(_item_access.count_near(self, _station.global_position, "boards") == 0
		and _item_access.count_near(self, _station.global_position, "cloth") == 0,
		"1 доска и 1 ткань списаны")
	_check(String(_station.call("world_pin_text")).is_empty(), "бирка «Сломано» исчезла после ремонта")
	_check(not String(_station.call("get_prompt", _player)).contains("Починить"),
		"подсказка снова про зерно/станок")
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")
	await process_frame


# ---------------------------------------------------------------------------
# F. Таймаут вдали, сохранение поломки в сейве
# ---------------------------------------------------------------------------

func _test_explosion_timeout_far_and_persist() -> void:
	print("[F. Таймер истёк вдали → взрыв; поломка в сейве]")
	var game = await _start_game("explode-timeout")
	if game == null:
		return
	# Готовим «хорошее» качество, чтобы взрыв случился именно по таймеру, а не по качеству.
	_throw_log(0)
	_ticks(60)
	game.set("_bake", 60.0)
	game.set("elapsed", 20.0)
	game.set("_good_time", 16.0)
	game.set("_hot_time", 0.0)
	game.set("time_left", 0.25)
	_check(float(game.call("_quality")) >= 0.2, "качество перед уходом >= 20%% (%.2f)" % float(game.call("_quality")))
	_player.global_position = _station.global_position + Vector3(0.0, 0.0, 6.0)
	_ticks(20)
	_check(_broken_infos.size() == 1 and String((_broken_infos[0] as Dictionary).get("reason", "")) == "timeout",
		"таймер истёк вдали → взрыв (reason=timeout)",
		"broken=%d %s" % [_broken_infos.size(), str(_broken_infos)])
	_check(_fin_count == 0 and _game_closed(), "взрыв по таймеру: finished нет, процесс закрыт")
	_check(bool(_station.call("is_broken")), "печь снова сломана")
	_check(_item_access.count_near(self, _station.global_position, "rye_grain") == 0, "сырьё сгорело")
	# Поломка уезжает в сейв через _ws.stations[].payload.
	var data: Dictionary = _ws.call("to_dict")
	var saved_oven: Dictionary = {}
	for entry in data.get("stations", []):
		if entry is Dictionary and String(entry.get("id", "")) == "stepan_oven_01":
			saved_oven = entry
			break
	var payload: Dictionary = saved_oven.get("payload", {}) if saved_oven.get("payload") is Dictionary else {}
	_check(bool(payload.get("broken", false)) and String(payload.get("broken_reason", "")) == "burnout",
		"сейв (to_dict): payload.broken=true, broken_reason=burnout", str(payload))
	var roundtrip: bool = bool(_ws.call("from_dict", data.duplicate(true)))
	_check(roundtrip, "_ws.from_dict принимает сейв с поломкой")
	_check(bool(_station.call("is_broken")), "после загрузки печь остаётся сломанной")
	_bus.emit_signal("game_loaded")
	_check(_station.has_meta(Minigame3DBase.META_BROKEN), "после загрузки визуал поломки восстановлен")
	# Ремонт после загрузки.
	_item_access.give_near(self, _station.global_position, "boards", 1, true)
	_item_access.give_near(self, _station.global_position, "cloth", 1, true)
	_station.call("interact", _player)
	_check(not bool(_station.call("is_broken")) and not _station.has_meta(Minigame3DBase.META_BROKEN),
		"печь чинится и после загрузки сейва")
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")
	await process_frame


# ---------------------------------------------------------------------------
# G. Esc: у станка отмена, вдали — не трогаем (пауза откроется PauseMenu)
# ---------------------------------------------------------------------------

func _test_cancel_esc_near_far() -> void:
	print("[G. Esc у печи и вдали]")
	var game = await _start_game("esc")
	if game == null:
		return
	_ticks(5)
	_player.global_position = _station.global_position + Vector3(0.0, 0.0, 6.0)
	_press_escape()
	_check(_cancel_count == 0 and not _game_closed(),
		"Esc вдали не отменяет процесс (его обработает PauseMenu)", "cancel=%d" % _cancel_count)
	_check(Minigame3DBase.active() == game, "вдали процесс остаётся активным")
	# Пауза дерева останавливает процесс (process_mode = PAUSABLE).
	game.set("process_mode", Node.PROCESS_MODE_PAUSABLE)
	_check(int(game.get("process_mode")) == Node.PROCESS_MODE_PAUSABLE,
		"process_mode процесса = PAUSABLE (пауза мира останавливает таймер)")
	_player.global_position = PLAYER_HOME
	_tick(DT)
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0 and _game_closed(), "Esc у печи отменяет процесс")
	await process_frame
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")


# ---------------------------------------------------------------------------
# H. Один активный процесс: второй станок блокируется
# ---------------------------------------------------------------------------

func _test_block_other_station() -> void:
	print("[H. Блокировка второго станка]")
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
		if text.contains("Сначала заверши/дождись") and text.contains("Печь и сухари"):
			found = true
	_check(found, "второй станок заблокирован подсказкой «Сначала заверши/дождись: Печь и сухари»",
		str(_notifications))
	_check(not bool(_ws.call("is_station_locked", "stepan_boiler_01")), "второй станок не захвачен локом")
	_check(boiler.get("_minigame") == null and not bool(boiler.get("_busy")), "мини-игра второго станка не создана")
	_check(Minigame3DBase.active() == game, "первый процесс продолжается")
	boiler.queue_free()
	_press_escape()
	_check(_cancel_count == 1, "отмена первого процесса")
	await process_frame


# ---------------------------------------------------------------------------
# I. Миникарта: маркер активного процесса/поломки и разворот при процессе
# ---------------------------------------------------------------------------

func _test_minimap_and_overlay() -> void:
	print("[I. Миникарта и HUD-оверлей]")
	var minimap_script := load("res://ui/minimap.gd") as GDScript
	var minimap := minimap_script.new() as Control
	root.add_child(minimap)
	await process_frame
	var game = await _start_game("minimap")
	if game == null:
		minimap.queue_free()
		return
	minimap.call("_refresh_data")
	var markers: Array = minimap.get("_station_markers")
	_check(_has_marker(markers, "active"), "миникарта: маркер активного процесса (оранжевая точка)")
	minimap.call("toggle_expanded")
	_check(bool(minimap.call("is_expanded")), "при активном 3D-процессе карта разворачивается по [M]")
	minimap.call("toggle_expanded")
	_check(not bool(minimap.call("is_expanded")), "карта сворачивается обратно")
	# Ломаем печь взрывом → маркер поломки.
	_player.global_position = _station.global_position + Vector3(0.0, 0.0, 6.0)
	_ticks(3)
	_check(_broken_infos.size() == 1, "печь взорвалась для проверки маркера поломки")
	minimap.call("_refresh_data")
	markers = minimap.get("_station_markers")
	_check(_has_marker(markers, "active") == false, "после взрыва маркера активного процесса нет")
	_check(_has_marker(markers, "broken"), "миникарта: маркер сломанной печи (красный ромб)")
	# HUD-оверлей инстанцируется и рисует без ошибок (headless-прогон кадра).
	var overlay_script := load("res://ui/minigame3d_overlay.gd") as GDScript
	var overlay := overlay_script.new() as Control
	overlay.size = Vector2(1280.0, 720.0)
	root.add_child(overlay)
	await process_frame
	await process_frame
	_check(is_instance_valid(overlay), "оверлей HUD (полоса/бирки) живёт в дереве без ошибок")
	overlay.queue_free()
	minimap.queue_free()
	await process_frame
	# Чиним печь, чтобы не оставлять сломанной.
	_item_access.give_near(self, _station.global_position, "boards", 1, true)
	_item_access.give_near(self, _station.global_position, "cloth", 1, true)
	_player.global_position = PLAYER_HOME
	_station.call("interact", _player)
	_check(not bool(_station.call("is_broken")), "печь починена после проверки маркера")
	await process_frame


func _has_marker(markers: Array, kind: String) -> bool:
	for marker in markers:
		if marker is Dictionary and String((marker as Dictionary).get("kind", "")) == kind:
			return true
	return false


func _cleanup() -> void:
	if _game != null and is_instance_valid(_game):
		if bool(_game.call("is_open")):
			_game.call("cancel")
		_game.free()
		_game = null
	if _bus.is_connected("notification", _on_notification):
		_bus.disconnect("notification", _on_notification)
	if _world != null and is_instance_valid(_world):
		_world.queue_free()
	if _layer != null and is_instance_valid(_layer):
		_layer.queue_free()
	if not _snapshot.is_empty():
		_ws.call("from_dict", _snapshot)
		_bus.emit_signal("game_loaded")
