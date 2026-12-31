extends SceneTree
## Headless-тесты 3D-процесса «Охлаждение сусла» у котла (CoolingMinigame).
##
## Проверяют контракт MinigameBase/Minigame3DBase, 3D-цели (котёл/ложка) и ввод
## ЛКМ/Q/Пробел, нагрев/пассивное охлаждение, сброс 4.5±1 °C за взмах, коридор
## 22–28 °C и удержание 1 с, «cold» ниже 20 °C, таймер 45 с у котла (timeout,
## качество 0, котёл цел) и вдали (взрыв), взрыв при качестве <20% вдали,
## поломку котла (1 доска + 1 лом), сохранение в WorldState, ремонт [E],
## отмену Esc у котла / паузу вдали, блокировку второго станка и headless авто-путь.
## Запуск (из корня проекта):
##   godot --headless --path . --script res://tests/minigame_cooling_3d.gd

const DT := 1.0 / 60.0
const TINY := 0.0001
const PLAYER_HOME := Vector3(15.8, 0.0, 21.1)
const STATION_POS := Vector3(15.8, 0.0, 23.5)

## Скрипты грузим в рантайме после await process_frame: в режиме --script
## глобальные автолоады (WorldState/EventBus) ещё не зарегистрированы на момент
## компиляции главного скрипта.
var _boiler_script = null
var _cooling_script = null
var _oven_script = null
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


func _init() -> void:
	await process_frame
	print("=== Empire of Kvass :: minigame_cooling_3d (охлаждение сусла у котла) ===")
	_ws = root.get_node_or_null("WorldState")
	_bus = root.get_node_or_null("EventBus")
	if _ws == null or _bus == null:
		printerr("RESULT: FAIL (автолоады WorldState/EventBus не найдены)")
		quit(1)
		return
	_boiler_script = load("res://stations/brewing/boiler_station.gd")
	_cooling_script = load("res://ui/minigames/cooling_minigame.gd")
	_oven_script = load("res://stations/milling/oven_station.gd")
	_item_access = load("res://core/item_access.gd")
	if _boiler_script == null or _cooling_script == null or _oven_script == null or _item_access == null:
		printerr("RESULT: FAIL (не загрузились скрипты котла/охлаждения/печи/ItemAccess)")
		quit(1)
		return
	_snapshot = (_ws.call("to_dict") as Dictionary).duplicate(true)
	_bus.connect("notification", _on_notification)
	await _boot_fixture()
	await _test_contract_and_open()
	await _test_stir_and_corridor()
	await _test_real_play_ok()
	await _test_cold()
	await _test_away_and_cancel()
	await _test_timeout_near()
	await _test_explosion_quality_far_and_repair()
	await _test_explosion_timeout_far_and_persist()
	await _test_esc_near_far()
	await _test_block_other_station()
	await _test_headless_auto_result()
	_cleanup()
	print("--- Итог: %d проверок, %d провалов ---" % [_checks, _fails])
	print("RESULT: %s" % ("PASS" if _fails == 0 else "FAIL"))
	quit(0 if _fails == 0 else 1)


# ---------------------------------------------------------------------------
# Фикстура: мир, котёл, игрок с камерой и руками, слой мини-игр
# ---------------------------------------------------------------------------

func _boot_fixture() -> void:
	_world = Node3D.new()
	_world.name = "Cooling3dTestWorld"
	root.add_child(_world)

	_layer = Node.new()
	_layer.name = "TestMinigameLayer"
	_layer.add_to_group("minigame_layer")
	root.add_child(_layer)

	_player = Node3D.new()
	_player.name = "Cooling3dTestPlayer"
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

	_station = _boiler_script.new() as Node3D
	_station.name = "BoilerStation"
	_station.set("station_id", "stepan_boiler_01")
	_station.set("station_name", "Котёл для сусла")
	_station.position = STATION_POS
	_station.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	_world.add_child(_station)
	await process_frame
	await process_frame
	# Станция сама по себе остывает партию в _process: в тесте охлаждение ведём
	# только руками, чтобы не ловить случайный дрейф температуры между кадрами.
	_station.set_process(false)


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


func _safe_carry_clear() -> void:
	if _carry != null and bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")


## Начать процесс охлаждения через ту же обвязку станции, что и interact(), но
## минуя headless-ветку skip_in_headless/auto_result: механика идёт по-настоящему.
func _start_game(label: String):
	await process_frame
	if _game != null and is_instance_valid(_game):
		if bool(_game.call("is_open")):
			_game.call("cancel")
		_game.free()
		_game = null
	await process_frame
	_fin_results.clear()
	_fin_count = 0
	_cancel_count = 0
	_broken_infos.clear()
	_notifications.clear()
	_sim = 0.0
	_player.global_position = PLAYER_HOME
	_player.rotation = Vector3.ZERO
	_head.rotation = Vector3.ZERO
	_safe_carry_clear()
	# Свежая горячая партия без «Мешалки сусла» (иначе охлаждение мгновенное).
	(_ws.get("machines_built") as Array).erase("auto_stirrer")
	_ws.batch_quality["wort_temp"] = 90.0
	if not bool(_ws.call("try_claim", "stepan_boiler_01", 0)):
		_check(false, "%s: лок котла не взят" % label)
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
		"boiler":
			return _cooling_script.BOILER_TARGET
		"spoon":
			return _cooling_script.SPOON_TARGET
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


func _hud_bar(hud: Dictionary, label: String) -> Dictionary:
	for bar in (hud.get("bars", []) as Array):
		if bar is Dictionary and String((bar as Dictionary).get("label", "")) == label:
			return bar
	return {}


func _go_far() -> void:
	_player.global_position = _station.global_position + Vector3(0.0, 0.0, 6.0)


# ---------------------------------------------------------------------------
# A. Контракт MinigameBase и открытие 3D-процесса у котла
# ---------------------------------------------------------------------------

func _test_contract_and_open() -> void:
	print("[A. Контракт и открытие 3D-процесса охлаждения]")
	var game = await _start_game("contract")
	if game == null:
		return
	_check(game is MinigameBase, "CoolingMinigame — наследник MinigameBase")
	_check(game is Minigame3DBase, "CoolingMinigame — 3D-процесс (Minigame3DBase)")
	_check(bool(game.call("skip_in_headless")), "skip_in_headless() = true (headless идёт через auto_result)")
	var auto: Dictionary = game.call("auto_result")
	_check(String(auto.get("kind", "")) == "cool" and not auto.has("temp"),
		"auto_result() = {kind: cool} (станция делает обычное «размешать»)", str(auto))
	_check(Minigame3DBase.active() == game, "Minigame3DBase.active() возвращает открытый процесс")
	_check(MinigameBase.any_overlay_open(self), "any_overlay_open() видит 3D-процесс")
	_check(game.is_in_group(MinigameBase.OVERLAY_GROUP), "игра в группе ui_overlay")
	_check(_player.get("input_locked") != true, "игрок НЕ заблокирован (камера от первого лица)")
	_check(bool(_ws.call("is_station_locked", "stepan_boiler_01")), "котёл занят локом WorldState")
	_check(game.get("station") == _station, "context.station = котёл в мире")
	_check(absf(float(game.get("time_left")) - 45.0) < 0.01, "таймер стартует с 45 с")
	_check(absf(float(game.get("_temp")) - 90.0) < 0.001, "термометр стартует с context.temp = 90 °C",
		"temp=%.2f" % float(game.get("_temp")))
	var root_3d: Node = _station.get_node_or_null("Minigame3DWorld")
	_check(root_3d != null and root_3d.get_meta(Minigame3DBase.META_WORLD, false),
		"3D-объекты процесса живут на котле (Minigame3DWorld)")
	_check(game.get("_spoon_node") != null, "процедурная ложка-мешалка над чаном")
	_check(game.get("_mercury_col") != null and game.get("_mercury_mat") != null, "ртутный столбик термометра")
	_check(game.get("_wort_mat") != null, "поверхность сусла в чане (процедурная)")
	_check((game.get("_bubbles") as Array).size() == 6, "пузыри на поверхности сусла (6)")
	_check(game.get("_steam") != null, "пар над котлом (AmbientFx.steam)")
	var hud: Dictionary = game.call("hud_state")
	_check(String(hud.get("title", "")) == "Охлаждение сусла", "HUD: название процесса")
	var bars: Array = hud.get("bars", [])
	_check(bars.size() == 4, "HUD: 4 шкалы (температура/удержание/взмахи/качество)", str(bars.size()))
	var tbar := _hud_bar(hud, "ТЕМПЕРАТУРА")
	_check(tbar.has("lo") and tbar.has("hi") and String(tbar.get("text", "")).contains("90.0"),
		"шкала ТЕМПЕРАТУРА: коридор lo/hi и 90.0 °C", str(tbar))
	var pin: Dictionary = game.call("pin_state")
	_check(String(pin.get("text", "")).contains("Охлаждение") and (pin.get("anchor") as Vector3) != Vector3.ZERO,
		"3D-бирка: текст и мировая точка привязки")
	# Прицел: котёл и ложка-мешалка — две отдельные цели.
	_aim("boiler")
	_check(String(game.get("aimed_id")) == "boiler", "прицел наведён на котёл (aimed=%s)" % String(game.get("aimed_id")),
		"aimed=%s" % String(game.get("aimed_id")))
	_check(String(game.call("prompt_text")).contains("Размешать"), "подсказка при наведении на котёл")
	_aim("spoon")
	_check(String(game.get("aimed_id")) == "spoon", "прицел наведён на ложку-мешалку (aimed=%s)" % String(game.get("aimed_id")),
		"aimed=%s" % String(game.get("aimed_id")))
	_check(String(game.call("prompt_text")).contains("ложк"), "подсказка при наведении на ложку-мешалку")
	_look_at_world(_station.to_global(Vector3(4.0, 1.0, 0.0)))
	_tick(TINY)
	_check(String(game.get("aimed_id")) == "", "мимо целей прицел пуст (aimed='%s')" % String(game.get("aimed_id")))
	_check(String(game.call("prompt_text")).contains("Esc"), "подсказка по умолчанию зовёт к котлу и Esc")
	# Отмена у котла — станция цела, партия горячая.
	_aim("boiler")
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0, "Esc у котла: cancelled() один раз, finished() нет",
		"cancel=%d fin=%d" % [_cancel_count, _fin_count])
	_check(Minigame3DBase.active() == null, "после отмены активного процесса нет")
	_check(not bool(_ws.call("is_station_locked", "stepan_boiler_01")), "лок котла снят после отмены")
	_check(not bool(_station.call("is_broken")), "после отмены котёл цел")
	await process_frame
	_check(absf(float(_station.call("wort_temp")) - 90.0) < 0.01, "после отмены сусло всё ещё 90 °C",
		"%.2f" % float(_station.call("wort_temp")))


# ---------------------------------------------------------------------------
# B. Взбаламутить: пассивное остывание, взмах 4.5±1 °C, коридор и удержание
# ---------------------------------------------------------------------------

func _test_stir_and_corridor() -> void:
	print("[B. Взгляд/ЛКМ/Q/Пробел, пассивное остывание, взмах, коридор 22–28 °C]")
	var game = await _start_game("rules")
	if game == null:
		return
	_check(bool(game.call("_in_corridor", 22.0)) and bool(game.call("_in_corridor", 28.0)),
		"коридор включает границы 22.0 и 28.0 °C")
	_check(not bool(game.call("_in_corridor", 21.9)) and not bool(game.call("_in_corridor", 28.1)),
		"вне коридора 21.9 и 28.1 °C — не коридор")
	# Пассивное остывание 0.9 °C/с.
	var t0 := float(game.get("_temp"))
	_ticks(60)
	var t1 := float(game.get("_temp"))
	_check(absf((t0 - t1) - 0.9) < 0.02, "пассивно остывает на 0.9 °C/с (%.2f → %.2f)" % [t0, t1])
	# ЛКМ по котлу: −4.5±1 °C, счётчик взмахов.
	_aim("boiler")
	var before := float(game.get("_temp"))
	_mouse(MOUSE_BUTTON_LEFT, true)
	_mouse(MOUSE_BUTTON_LEFT, false)
	var after_lmb := float(game.get("_temp"))
	var drop_lmb := before - after_lmb
	_check(drop_lmb >= 3.5 and drop_lmb <= 5.5, "ЛКМ по котлу сбивает 4.5±1 °C (−%.2f)" % drop_lmb)
	_check(int(game.get("_stirs")) == 1, "счётчик взмахов = 1")
	_check(float(game.get("_stir_anim")) > 0.0, "взмах запускает анимацию ложки-мешалки")
	# Q по ложке-мешалке.
	_aim("spoon")
	before = float(game.get("_temp"))
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	var drop_q := before - float(game.get("_temp"))
	_check(drop_q >= 3.5 and drop_q <= 5.5, "Q по ложке-мешалке сбивает 4.5±1 °C (−%.2f)" % drop_q)
	_check(int(game.get("_stirs")) == 2, "счётчик взмахов = 2")
	# Пробел по котлу — тот же «Размешать / Остудить».
	_aim("boiler")
	before = float(game.get("_temp"))
	_key(KEY_SPACE, true)
	_key(KEY_SPACE, false)
	var drop_space := before - float(game.get("_temp"))
	_check(drop_space >= 3.5 and drop_space <= 5.5, "Пробел у котла сбивает 4.5±1 °C (−%.2f)" % drop_space)
	_check(int(game.get("_stirs")) == 3, "счётчик взмахов = 3")
	# Мимо целей взмах не срабатывает (ни ЛКМ, ни Пробел).
	_look_at_world(_station.to_global(Vector3(4.0, 1.0, 0.0)))
	_tick(TINY)
	before = float(game.get("_temp"))
	_click_left()
	_key(KEY_SPACE, true)
	_key(KEY_SPACE, false)
	_check(int(game.get("_stirs")) == 3 and is_equal_approx(before, float(game.get("_temp"))),
		"ЛКМ/Пробел мимо котла и ложки не мешают")
	# Удержание в коридоре: 0.5 с — ещё идёт, уход из коридора сбрасывает _hold.
	game.set("_temp", 24.0)
	_ticks(30)
	_check(absf(float(game.get("_hold")) - 0.5) < 0.03, "в коридоре копится удержание (%.2f с за 0.5 с)" % float(game.get("_hold")))
	_check(_fin_count == 0, "на 0.5 с в коридоре процесс ещё идёт")
	_check(String(_hud_bar(game.call("hud_state"), "УДЕРЖАНИЕ").get("text", "")) == "50%",
		"HUD УДЕРЖАНИЕ = 50%%", str(_hud_bar(game.call("hud_state"), "УДЕРЖАНИЕ")))
	game.set("_temp", 31.0)
	_ticks(2)
	_check(float(game.get("_hold")) == 0.0, "выход из коридора сбрасывает удержание")
	# Взрыв вдали при низком качестве не должен мешать: игрок у котла.
	_check(bool(game.call("is_player_near")), "игрок у котла — процесс под присмотром")
	# Возвращаемся в коридор и держим секунду до успеха (без взмахов).
	game.set("_temp", 25.0)
	_ticks(30)
	_check(_fin_count == 0, "0.5 с в коридоре — ещё не готово")
	_ticks(30)
	_check(_fin_count == 1 and _cancel_count == 0 and _broken_infos.is_empty(),
		"секунда в коридоре: finished() один раз, без отмен и поломок",
		"fin=%d cancel=%d broken=%d" % [_fin_count, _cancel_count, _broken_infos.size()])
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("kind", "")) == "cool" and String(res.get("value", "")) == "ok",
		"успех: результат {kind: cool, value: ok}", str(res))
	var temp := float(res.get("temp", 0.0))
	_check(temp >= 22.0 and temp <= 28.0, "успех: температура в коридоре 22–28 °C (%.2f)" % temp)
	_check(res.has("temp"), "успех: temp в результате")
	_check(_game_closed() and Minigame3DBase.active() == null, "успех: процесс закрыт")
	await process_frame
	_check(not bool(_ws.call("is_station_locked", "stepan_boiler_01")), "успех: лок котла снят")
	_check(not bool(_station.call("is_broken")), "успех: котёл цел")
	_check(absf(float(_station.call("wort_temp")) - clampf(temp, 18.0, 90.0)) < 0.01,
		"станция применила результат: wort_temp = %.2f" % float(_station.call("wort_temp")))
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("Сусло остыло"),
		"уведомление «Сусло остыло…»", str(_notifications))


# ---------------------------------------------------------------------------
# C. Реальная игра взмахами: довести до коридора и удержать (ok)
# ---------------------------------------------------------------------------

func _test_real_play_ok() -> void:
	print("[C. Реальное охлаждение взмахами до коридора и успех]")
	var game = await _start_game("play-ok")
	if game == null:
		return
	var guard := 0
	var used_q := false
	var used_space := false
	while _fin_count == 0 and guard < 4000:
		guard += 1
		if _game_closed():
			break
		var temp := float(game.get("_temp"))
		if temp > 28.6:
			# Чередуем каналы ввода: ЛКМ по котлу, Q по ложке, Пробел по котлу.
			var mode := guard % 3
			if mode == 0:
				_aim("boiler")
				_click_left()
			elif mode == 1:
				_aim("spoon")
				_key(KEY_Q, true)
				_key(KEY_Q, false)
				used_q = true
			else:
				_aim("boiler")
				_key(KEY_SPACE, true)
				_key(KEY_SPACE, false)
				used_space = true
		_tick(DT)
	_check(_fin_count == 1, "успех: finished() ровно один раз (получено %d)" % _fin_count)
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "ok", "успех: value=ok", str(res))
	var temp := float(res.get("temp", 0.0))
	_check(temp >= 22.0 and temp <= 28.0, "успех: температура в коридоре (%.2f °C)" % temp)
	_check(int(game.get("_stirs")) >= 12, "успех: взмахов достаточно (%d)" % int(game.get("_stirs")))
	_check(used_q and used_space, "в игре работали Q и Пробел")
	_check(_cancel_count == 0 and _broken_infos.is_empty(), "успех: без отмен и поломок")
	_check(float(game.get("_hold")) >= 1.0, "успех: коридор удержан ≥ 1 с (%.2f)" % float(game.get("_hold")))
	await process_frame
	_check(absf(float(_station.call("wort_temp")) - clampf(temp, 18.0, 90.0)) < 0.01,
		"сусло в котле = %.1f °C (в коридоре)" % float(_station.call("wort_temp")))
	_check(bool(_station.call("is_ready_for_pitching")), "котёл готов к закваске (22–28 °C)")
	_safe_carry_clear()


# ---------------------------------------------------------------------------
# D. Перестудили: ниже 20 °C → value=cold
# ---------------------------------------------------------------------------

func _test_cold() -> void:
	print("[D. Перестудили: ниже 20 °C → cold]")
	var game = await _start_game("cold")
	if game == null:
		return
	game.set("_temp", 21.5)
	var guard := 0
	while _fin_count == 0 and guard < 600:
		guard += 1
		if _game_closed():
			break
		if float(game.get("_temp")) >= 20.0:
			_aim("boiler")
			_click_left()
		_tick(DT)
	_check(_fin_count == 1, "перестудили: finished() один раз")
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("kind", "")) == "cool" and String(res.get("value", "")) == "cold",
		"перестудили: value=cold", str(res))
	_check(float(res.get("temp", 99.0)) < 20.0, "перестудили: temp < 20 °C (%.2f)" % float(res.get("temp", 99.0)))
	_check(_cancel_count == 0 and _broken_infos.is_empty(), "перестудили: без поломки, котёл цел")
	await process_frame
	_check(not bool(_station.call("is_broken")), "перестудили: станок цел")
	_check(absf(float(_station.call("wort_temp")) - clampf(float(res.get("temp", 0.0)), 18.0, 90.0)) < 0.01,
		"перестудили: станция записала %.2f °C" % float(_station.call("wort_temp")))
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("Перестудили"),
		"уведомление «Перестудили…»", str(_notifications))
	_check(not bool(_station.call("is_wort_hot")), "после перестуда партия не горячая")
	_safe_carry_clear()


# ---------------------------------------------------------------------------
# E. Отход ≥4 м: процесс идёт сам; Esc у котла отменяет без результата
# ---------------------------------------------------------------------------

func _test_away_and_cancel() -> void:
	print("[E. Отход от котла и отмена Esc после возврата]")
	var game = await _start_game("away")
	if game == null:
		return
	# Немного охладить взмахами, чтобы качество перевалило 20%.
	var guard := 0
	while guard < 300 and float(game.call("_quality")) < 0.25 and _fin_count == 0:
		guard += 1
		_aim("boiler")
		_click_left()
		_tick(DT)
	_check(_fin_count == 0 and float(game.call("_quality")) >= 0.24,
		"качество набрано (%.2f), процесс ещё идёт" % float(game.call("_quality")))
	var temp_before := float(game.get("_temp"))
	var t_before := float(game.get("time_left"))
	_go_far()
	_ticks(10)
	_check(not bool(game.call("is_player_near")), "на 6 м от котла игрок считается отошедшим (≥4 м)")
	_check(not _game_closed(), "вдали процесс не отменяется и не завершается сам")
	var hud: Dictionary = game.call("hud_state")
	_check(hud.get("near", true) == false, "HUD вдали помечает «вы отошли»")
	_check(Minigame3DBase.active() == game, "процесс виден HUD/миникарте и вдали")
	_ticks(60)
	_check(float(game.get("time_left")) < t_before - 1.0,
		"вдали таймер тикает (%.1f → %.1f)" % [t_before, float(game.get("time_left"))])
	_check(float(game.get("_temp")) < temp_before - 0.6,
		"вдали сусло остывает само (%.2f → %.2f)" % [temp_before, float(game.get("_temp"))])
	# Возврат к котлу.
	_player.global_position = PLAYER_HOME
	_tick(DT)
	_check(bool(game.call("is_player_near")), "возврат к котлу снова «у станка»")
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0, "Esc у котла отменяет процесс")
	_check(_game_closed(), "после отмены процесс закрыт")
	await process_frame
	_check(not bool(_ws.call("is_station_locked", "stepan_boiler_01")), "лок котла снят после отмены")
	_check(not bool(_station.call("is_broken")), "котёл цел")
	_check(absf(float(_station.call("wort_temp")) - 90.0) < 0.01,
		"отмена не тронула партию: wort_temp = 90 °C (%.2f)" % float(_station.call("wort_temp")))


# ---------------------------------------------------------------------------
# F. Таймер истёк у котла: продукт качества 0, котёл цел
# ---------------------------------------------------------------------------

func _test_timeout_near() -> void:
	print("[F. Таймер истёк у котла → value=timeout, качество 0, котёл цел]")
	var game = await _start_game("timeout-near")
	if game == null:
		return
	_ticks(int(ceil(45.5 / DT)))
	_check(_fin_count == 1 and _cancel_count == 0 and _broken_infos.is_empty(),
		"таймаут у котла: finished() один раз, без поломки",
		"fin=%d cancel=%d broken=%d" % [_fin_count, _cancel_count, _broken_infos.size()])
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("kind", "")) == "cool" and String(res.get("value", "")) == "timeout",
		"таймаут у котла: value=timeout", str(res))
	_check(float(res.get("quality", 1.0)) == 0.0, "таймаут у котла: качество 0", str(res))
	_check(res.has("temp"), "таймаут у котла: формат {kind, value, temp, quality}", str(res))
	var temp := float(res.get("temp", 0.0))
	_check(absf(temp - (90.0 - 0.9 * 45.0)) < 1.0, "таймаут у котла: сусло остыло пассивно до %.1f °C" % temp)
	_check(not bool(_station.call("is_broken")), "таймаут у котла: станок цел")
	_check(not bool(_station.call("is_burnout_broken")), "таймаут у котла: поломки нет")
	await process_frame
	_check(not bool(_ws.call("is_station_locked", "stepan_boiler_01")), "таймаут у котла: лок снят")
	_check(absf(float(_station.call("wort_temp")) - clampf(temp, 18.0, 90.0)) < 0.01,
		"таймаут у котла: станция записала %.1f °C (партия ещё горячая)" % float(_station.call("wort_temp")))
	_check(bool(_station.call("is_wort_hot")), "после таймаута у котла партия всё ещё горячая")
	_safe_carry_clear()


# ---------------------------------------------------------------------------
# G. Взрыв вдали при качестве <20%: поломка, сырьё сгорает, ремонт 1 доска + 1 лом
# ---------------------------------------------------------------------------

func _test_explosion_quality_far_and_repair() -> void:
	print("[G. Взрыв вдали (качество <20%), поломка котла и ремонт]")
	var game = await _start_game("explode-quality")
	if game == null:
		return
	# Сырьё охлаждения: ведро сусла у котла (горячая партия в batch_quality уже есть).
	_item_access.give_near(self, _station.global_position, "wort_bucket", 1, true)
	_check(int(_item_access.count_near(self, _station.global_position, "wort_bucket")) == 1,
		"ведро сусла у котла до взрыва")
	_check(float(game.call("_quality")) < 0.2, "качество в начале < 20%% (%.2f)" % float(game.call("_quality")))
	_go_far()
	_ticks(3)
	_check(_broken_infos.size() == 1, "вдали при качестве <20%% — взрыв (broken один раз)",
		"broken=%d" % _broken_infos.size())
	_check(_fin_count == 0 and _cancel_count == 0, "взрыв: finished/cancelled молчат",
		"fin=%d cancel=%d" % [_fin_count, _cancel_count])
	_check(not _broken_infos.is_empty() and String((_broken_infos[0] as Dictionary).get("reason", "")) == "quality",
		"причина взрыва — quality")
	_check(_game_closed() and Minigame3DBase.active() == null, "процесс закрыт, активного нет")
	_check(bool(_station.call("is_broken")), "котёл помечен сломанным в WorldState")
	_check(bool(_station.call("is_burnout_broken")), "поломка помечена как burnout")
	_check(_station.has_meta(Minigame3DBase.META_BROKEN), "визуал поломки на котле (перекос/гарь/дым)")
	_check(not bool(_ws.call("is_station_locked", "stepan_boiler_01")), "лок котла снят после взрыва")
	_check(int(_item_access.count_near(self, _station.global_position, "wort_bucket")) == 0,
		"сырьё сгорело (вёдер сусла у котла 0)")
	_check(not _ws.batch_quality.has("wort_temp"), "горячая партия сгорела (wort_temp сброшен)")
	_check(not bool(_carry.call("is_carrying")), "результата нет (руки пусты)")
	_check(String(_station.call("world_pin_text")) == "Сломано: 1 доска, 1 лом",
		"3D-бирка сломанного котла: «Сломано: 1 доска, 1 лом»",
		"текст: %s" % String(_station.call("world_pin_text")))
	var prompt := String(_station.call("get_prompt", _player))
	_check(prompt.contains("Починить котёл") and prompt.contains("нужно") and prompt.contains("1"),
		"подсказка [E] без материалов перечисляет нехватку", prompt)
	_player.global_position = PLAYER_HOME
	_press_escape()
	_check(_cancel_count == 0, "Esc на сломанном котле без процесса ничего не отменяет")
	# Ремонт без материалов невозможен.
	_notifications.clear()
	_station.call("interact", _player)
	_check(bool(_station.call("is_broken")), "без доски и лома ремонт не проходит")
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("не хватает"),
		"подсказка о нехватке материалов при [E]", str(_notifications))
	# Выдаём 1 доску (в руки) и 1 лом (физическим пропом рядом).
	_item_access.give_near(self, _station.global_position, "boards", 1, true)
	_item_access.give_near(self, _station.global_position, "scrap_metal", 1, true)
	_check(int(_item_access.count_near(self, _station.global_position, "boards")) == 1
		and int(_item_access.count_near(self, _station.global_position, "scrap_metal")) == 1,
		"материалы рядом: 1 доска + 1 лом")
	_check(String(_station.call("get_prompt", _player)).contains("[E] Починить котёл — 1 доска, 1 лом"),
		"подсказка ремонта с материалами", String(_station.call("get_prompt", _player)))
	_station.call("interact", _player)
	_check(not bool(_station.call("is_broken")), "[E] с доской и ломом мгновенно чинит котёл")
	_check(not _station.has_meta(Minigame3DBase.META_BROKEN), "визуал поломки снят (модель выправлена, дым угас)")
	_check(int(_item_access.count_near(self, _station.global_position, "boards")) == 0
		and int(_item_access.count_near(self, _station.global_position, "scrap_metal")) == 0,
		"1 доска и 1 лом списаны")
	_check(String(_station.call("world_pin_text")).is_empty(), "бирка «Сломано» исчезла после ремонта")
	_check(not String(_station.call("get_prompt", _player)).contains("Починить"),
		"подсказка снова не про ремонт", String(_station.call("get_prompt", _player)))
	_check(not bool(_station.call("is_wort_hot")), "после взрыва горячей партии нет")
	_safe_carry_clear()
	await process_frame


# ---------------------------------------------------------------------------
# H. Таймер истёк вдали → взрыв; поломка в сейве; ремонт после загрузки
# ---------------------------------------------------------------------------

func _test_explosion_timeout_far_and_persist() -> void:
	print("[H. Таймер истёк вдали → взрыв; поломка в сейве]")
	var game = await _start_game("explode-timeout")
	if game == null:
		return
	# Качество намеренно >= 20% (иначе взрыв случился бы по quality, а не по таймеру).
	game.set("_temp", 70.0)
	game.set("time_left", 0.25)
	_check(float(game.call("_quality")) >= 0.2, "качество перед уходом >= 20%% (%.2f)" % float(game.call("_quality")))
	_go_far()
	_ticks(20)
	_check(_broken_infos.size() == 1 and String((_broken_infos[0] as Dictionary).get("reason", "")) == "timeout",
		"таймер истёк вдали → взрыв (reason=timeout)",
		"broken=%d %s" % [_broken_infos.size(), str(_broken_infos)])
	_check(_fin_count == 0 and _game_closed(), "взрыв по таймеру: finished нет, процесс закрыт")
	_check(bool(_station.call("is_broken")), "котёл снова сломан")
	_check(bool(_station.call("is_burnout_broken")), "поломка снова burnout")
	_check(not _ws.batch_quality.has("wort_temp"), "горячая партия сгорела")
	# Поломка уезжает в сейв через _ws.stations[].payload.
	var data: Dictionary = _ws.call("to_dict")
	var saved_boiler: Dictionary = {}
	for entry in data.get("stations", []):
		if entry is Dictionary and String(entry.get("id", "")) == "stepan_boiler_01":
			saved_boiler = entry
			break
	var payload: Dictionary = saved_boiler.get("payload", {}) if saved_boiler.get("payload") is Dictionary else {}
	_check(bool(payload.get("broken", false)) and String(payload.get("broken_reason", "")) == "burnout",
		"сейв (to_dict): payload.broken=true, broken_reason=burnout", str(payload))
	var roundtrip: bool = bool(_ws.call("from_dict", data.duplicate(true)))
	_check(roundtrip, "_ws.from_dict принимает сейв с поломкой котла")
	_check(bool(_station.call("is_broken")), "после загрузки котёл остаётся сломанным")
	_bus.emit_signal("game_loaded")
	_check(_station.has_meta(Minigame3DBase.META_BROKEN), "после загрузки визуал поломки восстановлен")
	# Ремонт после загрузки.
	_player.global_position = PLAYER_HOME
	_item_access.give_near(self, _station.global_position, "boards", 1, true)
	_item_access.give_near(self, _station.global_position, "scrap_metal", 1, true)
	_station.call("interact", _player)
	_check(not bool(_station.call("is_broken")) and not _station.has_meta(Minigame3DBase.META_BROKEN),
		"котёл чинится и после загрузки сейва")
	_safe_carry_clear()
	await process_frame


# ---------------------------------------------------------------------------
# I. Esc: у котла отмена, вдали — не трогаем (пауза откроется PauseMenu)
# ---------------------------------------------------------------------------

func _test_esc_near_far() -> void:
	print("[I. Esc у котла и вдали]")
	var game = await _start_game("esc")
	if game == null:
		return
	_ticks(5)
	_go_far()
	_press_escape()
	_check(_cancel_count == 0 and not _game_closed(),
		"Esc вдали не отменяет процесс (его обработает PauseMenu)", "cancel=%d" % _cancel_count)
	_check(Minigame3DBase.active() == game, "вдали процесс остаётся активным")
	_check(int(game.process_mode) == Node.PROCESS_MODE_PAUSABLE,
		"process_mode процесса = PAUSABLE (пауза мира останавливает таймер)")
	_player.global_position = PLAYER_HOME
	_tick(DT)
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0 and _game_closed(), "Esc у котла отменяет процесс")
	await process_frame
	_safe_carry_clear()


# ---------------------------------------------------------------------------
# J. Один активный процесс: второй станок блокируется
# ---------------------------------------------------------------------------

func _test_block_other_station() -> void:
	print("[J. Блокировка второго станка]")
	var game = await _start_game("block")
	if game == null:
		return
	var oven = _oven_script.new()
	oven.name = "OvenTest"
	oven.set("station_id", "stepan_oven_01")
	oven.set("station_name", "Печь и сухари")
	_world.add_child(oven)
	await process_frame
	oven.set_process(false)
	_notifications.clear()
	oven.call("interact", _player)
	var found := false
	for text in _notifications:
		if text.contains("Сначала заверши/дождись") and text.contains("Котёл для сусла"):
			found = true
	_check(found, "второй станок заблокирован подсказкой «Сначала заверши/дождись: Котёл для сусла»",
		str(_notifications))
	_check(not bool(_ws.call("is_station_locked", "stepan_oven_01")), "второй станок не захвачен локом")
	_check(oven.get("_minigame") == null and not bool(oven.get("_busy")), "мини-игра второго станка не создана")
	_check(Minigame3DBase.active() == game, "процесс охлаждения продолжается")
	oven.queue_free()
	_player.global_position = PLAYER_HOME
	_tick(DT)
	_press_escape()
	_check(_cancel_count == 1, "отмена процесса охлаждения")
	await process_frame


# ---------------------------------------------------------------------------
# K. Headless/auto_result: [E] на котле без окна делает обычное «размешать» (−8 °C)
# ---------------------------------------------------------------------------

func _test_headless_auto_result() -> void:
	print("[K. Headless-путь: interact() → auto_result → «размешать» (−8 °C)]")
	if _game != null and is_instance_valid(_game):
		if bool(_game.call("is_open")):
			_game.call("cancel")
		_game.free()
		_game = null
	await process_frame
	await process_frame
	_player.global_position = PLAYER_HOME
	_safe_carry_clear()
	(_ws.get("machines_built") as Array).erase("auto_stirrer")
	_ws.batch_quality["wort_temp"] = 90.0
	_notifications.clear()
	_check(MinigameBase.is_headless(), "прогон headless (DisplayServer = headless)")
	_station.call("interact", _player)
	_check(absf(float(_station.call("wort_temp")) - 82.0) < 0.01,
		"headless: обычное «размешать» −8 °C (90 → %.1f)" % float(_station.call("wort_temp")))
	_check(_station.get("_minigame") == null and not bool(_station.get("_busy")),
		"headless: 3D-процесс не открывался")
	_check(not bool(_ws.call("is_station_locked", "stepan_boiler_01")), "headless: лок котла снят")
	_check(Minigame3DBase.active() == null, "headless: активного 3D-процесса нет")
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("Размешали"),
		"headless: уведомление «Размешали: 82 °C»", str(_notifications))
	_ws.batch_quality.erase("wort_temp")
	await process_frame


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
