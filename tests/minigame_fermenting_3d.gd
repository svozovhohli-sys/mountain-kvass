extends SceneTree
## Headless-тесты 3D-процесса «Брожение в бочке» (FermentingMinigame) у бочки.
##
## Проверяют контракт MinigameBase/3D, 3D-цели пены и клапана, ввод Пробел/G/
## ЛКМ/Q, правила 2D-версии (пена, давление, зелёная зона 48–68, буст ×1.8 на
## 2.5 с и +0.08 качества, промахи), результаты optimal/over/under, таймер 15 с
## у бочки (качество 0, бочка цела) и вдали (взрыв), взрыв при качестве <20%
## вдали, поломку/сохранение/ремонт 1 доска + 1 верёвка, отмену Esc у бочки и
## паузу вдали, блокировку второго станка, smoky-хук и headless auto_result.
## Запуск (из корня проекта):
##   godot --headless --path . --script res://tests/minigame_fermenting_3d.gd

const DT := 1.0 / 60.0
const TINY := 0.0001
const STATION_ID := "stepan_barrel_01"
const PLAYER_HOME := Vector3(18.5, 0.0, 21.1)
const STATION_POS := Vector3(18.5, 0.0, 23.5)

## Скрипты грузим в рантайме после await process_frame: в режиме --script
## глобальные автолоады (WorldState/EventBus) ещё не зарегистрированы на момент
## компиляции главного скрипта.
var _barrel_script = null
var _fermenting_script = null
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


func _init() -> void:
	await process_frame
	print("=== Empire of Kvass :: minigame_fermenting_3d (брожение в бочке) ===")
	_ws = root.get_node_or_null("WorldState")
	_bus = root.get_node_or_null("EventBus")
	if _ws == null or _bus == null:
		printerr("RESULT: FAIL (автолоады WorldState/EventBus не найдены)")
		quit(1)
		return
	_barrel_script = load("res://stations/brewing/barrel_station.gd")
	_fermenting_script = load("res://ui/minigames/fermenting_minigame.gd")
	_boiler_script = load("res://stations/brewing/boiler_station.gd")
	_item_access = load("res://core/item_access.gd")
	if _barrel_script == null or _fermenting_script == null or _boiler_script == null or _item_access == null:
		printerr("RESULT: FAIL (не загрузились скрипты бочки/брожения/котла/ItemAccess)")
		quit(1)
		return
	_snapshot = (_ws.call("to_dict") as Dictionary).duplicate(true)
	_bus.connect("notification", _on_notification)
	await _boot_fixture()
	await _test_contract_and_open()
	await _test_skim_vent_and_boost()
	await _test_optimal_play()
	await _test_over_pressure_and_foam()
	await _test_timeout_near_under()
	await _test_explosion_quality_far_and_repair()
	await _test_away_timer_and_timeout_far_persist()
	await _test_esc_near_far()
	await _test_block_other_station()
	await _test_smoky_hook()
	await _test_headless_auto_result()
	_cleanup()
	print("--- Итог: %d проверок, %d провалов ---" % [_checks, _fails])
	print("RESULT: %s" % ("PASS" if _fails == 0 else "FAIL"))
	quit(0 if _fails == 0 else 1)


# ---------------------------------------------------------------------------
# Фикстура: мир, бочка, игрок с камерой и руками, слой мини-игр
# ---------------------------------------------------------------------------

func _boot_fixture() -> void:
	# Классический сорт, без «сорта следующей партии» и без холодного сезона.
	var bq: Dictionary = _ws.get("batch_quality")
	bq["sort"] = "classic_rye"
	for key: String in ["additive", "bottle_additive", "wort_temp", "bottle"]:
		bq.erase(key)
	var qf: Dictionary = _ws.get("quest_flags")
	qf["cold_prep_done"] = true

	_world = Node3D.new()
	_world.name = "Fermenting3dTestWorld"
	root.add_child(_world)

	_layer = Node.new()
	_layer.name = "Fermenting3dTestLayer"
	_layer.add_to_group("minigame_layer")
	root.add_child(_layer)

	_player = Node3D.new()
	_player.name = "Fermenting3dTestPlayer"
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

	_station = _barrel_script.new() as Node3D
	_station.name = "BarrelStation"
	_station.set("station_id", STATION_ID)
	_station.set("station_name", "Дубовая бочка")
	_station.position = STATION_POS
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


func _safe_carry_clear() -> void:
	if _carry != null and bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")


## Начать процесс через ту же обвязку станции, что и interact(), но минуя
## headless-ветку skip_in_headless/auto_result: механика идёт по-настоящему.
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
	_station.set("_smoky_session", false)
	_safe_carry_clear()
	# Ровно 1 ведро сусла и 1 закваска рядом с бочкой.
	_item_access.consume_near(self, _station.global_position, "wort_bucket", 999)
	_item_access.consume_near(self, _station.global_position, "yeast", 999)
	_item_access.give_near(self, _station.global_position, "wort_bucket", 1, true)
	_item_access.give_near(self, _station.global_position, "yeast", 1, true)
	if not bool(_ws.call("try_claim", STATION_ID, 0)):
		_check(false, "%s: лок бочки не взят" % label)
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
	match id:
		"foam":
			return _fermenting_script.FOAM_LOCAL
		"valve":
			return _fermenting_script.VALVE_LOCAL
	return Vector3.ZERO


func _look_at_world(target: Vector3) -> void:
	var cam_pos := _player.global_position + Vector3(0.0, 1.65, 0.0)
	var d := target - cam_pos
	_player.rotation.y = atan2(-d.x, -d.z)
	_head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func _aim(id: String) -> void:
	_look_at_world(_station.to_global(_target_local(id)))
	_tick(TINY)


func _aim_away() -> void:
	_look_at_world(_station.to_global(Vector3(4.0, 1.0, 0.0)))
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


func _go_far() -> void:
	_player.global_position = _station.global_position + Vector3(0.0, 0.0, 6.0)


func _hud_bar(hud: Dictionary, label: String) -> Dictionary:
	for bar in (hud.get("bars", []) as Array):
		if bar is Dictionary and String((bar as Dictionary).get("label", "")) == label:
			return bar
	return {}


# ---------------------------------------------------------------------------
# A. Контракт MinigameBase и открытие 3D-процесса у бочки
# ---------------------------------------------------------------------------

func _test_contract_and_open() -> void:
	print("[A. Контракт и открытие 3D-процесса брожения]")
	var fresh = _fermenting_script.new()
	_check(fresh is MinigameBase, "FermentingMinigame — наследник MinigameBase")
	_check(fresh is Minigame3DBase, "FermentingMinigame — 3D-процесс (Minigame3DBase)")
	_check(bool(fresh.call("skip_in_headless")), "skip_in_headless() = true (headless идёт через auto_result)")
	var auto: Dictionary = fresh.call("auto_result")
	_check(String(auto.get("value", "")) == "optimal" and absf(float(auto.get("quality", 0.0)) - 0.7) < 0.001,
		"auto_result() = {value: optimal, quality: 0.7}", str(auto))
	fresh.free()

	var game = await _start_game("contract")
	if game == null:
		return
	_check(Minigame3DBase.active() == game, "Minigame3DBase.active() возвращает открытый процесс")
	_check(MinigameBase.any_overlay_open(self), "any_overlay_open() видит 3D-процесс")
	_check(game.is_in_group(MinigameBase.OVERLAY_GROUP), "игра в группе ui_overlay")
	_check(_player.get("input_locked") != true, "игрок НЕ заблокирован (камера от первого лица)")
	_check(bool(_ws.call("is_station_locked", STATION_ID)), "бочка занята локом WorldState")
	_check(game.get("station") == _station, "context.station = бочка в мире")
	_check(absf(float(game.get("time_left")) - 15.0) < 0.01,
		"таймер стартует с 15 с (%.2f)" % float(game.get("time_left")))
	var root_3d: Node = _station.get_node_or_null("Minigame3DWorld")
	_check(root_3d != null and root_3d.get_meta(Minigame3DBase.META_WORLD, false),
		"3D-объекты процесса живут на бочке (Minigame3DWorld)")
	_check(game.get("_wort_node") != null and game.get("_wort_mat") != null, "поверхность сусла в бочке")
	_check(game.get("_foam_node") != null and game.get("_foam_mat") != null, "пена-шапка в бочке")
	_check(game.get("_valve_handle") != null, "кран-клапан с поворотной рукоятью")
	_check(game.get("_pressure_arrow") != null and game.get("_arrow_mat") != null, "стрелка давления на манометре")
	_check((game.get("_bubbles") as Array).size() == 6, "пузыри в сусле (6)")
	_check(is_zero_approx(float(game.get("_progress"))) and is_zero_approx(float(game.get("_foam")))
		and is_zero_approx(float(game.get("_pressure"))), "шкалы стартуют с нуля")
	_check(absf(float(game.get("_quality")) - 0.6) < 0.001, "качество стартует с базы 0.6")
	var hud: Dictionary = game.call("hud_state")
	_check(String(hud.get("title", "")) == "Контроль брожения", "HUD: название процесса")
	var bars: Array = hud.get("bars", [])
	_check(bars.size() == 3, "HUD: 3 шкалы (брожение/пена/давление)", str(bars.size()))
	var pbar := _hud_bar(hud, "ДАВЛЕНИЕ")
	_check(pbar.has("lo") and pbar.has("hi") and absf(float(pbar.get("lo", 0.0)) - 0.48) < 0.001
		and absf(float(pbar.get("hi", 0.0)) - 0.68) < 0.001,
		"шкала ДАВЛЕНИЕ: зелёная зона 48–68%", str(pbar))
	_check(not _hud_bar(hud, "БРОЖЕНИЕ").is_empty() and not _hud_bar(hud, "ПЕНА").is_empty(),
		"HUD: шкалы БРОЖЕНИЕ и ПЕНА на месте")
	var pin: Dictionary = game.call("pin_state")
	_check(String(pin.get("text", "")).contains("брожения") and (pin.get("anchor") as Vector3) != Vector3.ZERO,
		"3D-бирка: текст и мировая точка привязки")
	# Прицел: пена и клапан — две отдельные цели.
	_aim("foam")
	_check(String(game.get("aimed_id")) == "foam", "прицел наведён на пену (aimed=%s)" % String(game.get("aimed_id")),
		"aimed=%s" % String(game.get("aimed_id")))
	_check(String(game.call("prompt_text")).contains("пену"), "подсказка на пене зовёт сбить пену")
	_aim("valve")
	_check(String(game.get("aimed_id")) == "valve", "прицел наведён на клапан (aimed=%s)" % String(game.get("aimed_id")),
		"aimed=%s" % String(game.get("aimed_id")))
	_check(String(game.call("prompt_text")).contains("Стравить газ"), "подсказка на клапане зовёт стравить газ")
	_aim_away()
	_check(String(game.get("aimed_id")) == "", "мимо целей прицел пуст (aimed='%s')" % String(game.get("aimed_id")))
	_check(String(game.call("prompt_text")).contains("Esc"), "подсказка по умолчанию зовёт к бочке и Esc")
	# Отмена у бочки — бочка цела, сырьё на месте.
	_aim("foam")
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0, "Esc у бочки: cancelled() один раз, finished() нет",
		"cancel=%d fin=%d" % [_cancel_count, _fin_count])
	_check(Minigame3DBase.active() == null, "после отмены активного процесса нет")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "лок бочки снят после отмены")
	_check(not bool(_station.call("is_broken")), "после отмены бочка цела")
	await process_frame
	_check(_item_access.count_near(self, _station.global_position, "wort_bucket") >= 1
		and _item_access.count_near(self, _station.global_position, "yeast") >= 1,
		"после отмены сусло и закваска не списаны")


# ---------------------------------------------------------------------------
# B. Пена/давление/буст: Пробел, G, ЛКМ, Q, промахи, зелёная зона
# ---------------------------------------------------------------------------

func _test_skim_vent_and_boost() -> void:
	print("[B. Пена/давление/буст: Пробел, G, ЛКМ, Q, зелёная зона]")
	var game = await _start_game("rules")
	if game == null:
		return
	# Базовые скорости: брожение 6.67%/с, давление 14%/с, пена ~6.5%/с.
	_ticks(60)
	_check(absf(float(game.get("_progress")) - 6.667) < 0.25,
		"брожение растёт 6.67%%/с (за 1 с: %.2f)" % float(game.get("_progress")))
	_check(absf(float(game.get("_pressure")) - 14.0) < 0.3,
		"давление растёт 14%%/с (за 1 с: %.2f)" % float(game.get("_pressure")))
	_check(float(game.get("_foam")) > 6.0 and float(game.get("_foam")) < 8.0,
		"пена растёт ~6.5%%/с (за 1 с: %.2f)" % float(game.get("_foam")))
	# Пробел: промах по малой пене (<18%) снимает 0.04 качества.
	game.set("_foam", 10.0)
	game.set("_quality", 0.6)
	_press_key(KEY_SPACE)
	_check(is_zero_approx(float(game.get("_foam"))) and absf(float(game.get("_quality")) - 0.56) < 0.001,
		"Пробел по пене <18%%: пена 0, качество −0.04 (%.2f)" % float(game.get("_quality")))
	# Пробел: сбить пену (−22), качество не меняется, идёт анимация и облачка.
	game.set("_foam", 40.0)
	game.set("_quality", 0.6)
	_press_key(KEY_SPACE)
	_check(absf(float(game.get("_foam")) - 18.0) < 0.001, "Пробел сбивает пену на 22 (40 → %.1f)" % float(game.get("_foam")))
	_check(absf(float(game.get("_quality")) - 0.6) < 0.001, "удачное снятие пены не меняет качество")
	_check(float(game.get("_skim_anim")) > 0.0, "анимация сброса пены запущена")
	_check((game.get("_puffs") as Array).size() > 0, "облачка сброшенной пены появились")
	# ЛКМ по пене: сбивает пену (цель «foam»).
	game.set("_foam", 40.0)
	game.set("_quality", 0.6)
	_aim("foam")
	_check(String(game.get("aimed_id")) == "foam", "прицел на пене для ЛКМ")
	_click_left()
	_check(absf(float(game.get("_foam")) - 18.0) < 0.001, "ЛКМ по пене сбивает 22 (40 → %.1f)" % float(game.get("_foam")))
	# Q по пене (клавиатурный дубль ЛКМ).
	game.set("_foam", 40.0)
	game.set("_quality", 0.6)
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	_check(absf(float(game.get("_foam")) - 18.0) < 0.001, "Q по пене сбивает 22 (40 → %.1f)" % float(game.get("_foam")))
	# ЛКМ/Q мимо целей ничего не делают.
	_aim_away()
	game.set("_foam", 40.0)
	game.set("_pressure", 55.0)
	game.set("_boost_left", 0.0)
	_click_left()
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	_check(absf(float(game.get("_foam")) - 40.0) < 0.001 and absf(float(game.get("_pressure")) - 55.0) < 0.001,
		"ЛКМ/Q мимо пены и клапана ничего не сбрасывают")
	# G в зелёной зоне: давление −34, буст 2.5 с, качество +0.08.
	game.set("_pressure", 55.0)
	game.set("_quality", 0.6)
	game.set("_foam", 20.0)
	_press_key(KEY_G)
	_check(absf(float(game.get("_pressure")) - 21.0) < 0.001,
		"G в зелёной зоне: давление 55 → %.1f (−34)" % float(game.get("_pressure")))
	_check(absf(float(game.get("_boost_left")) - 2.5) < 0.001,
		"удачный сброс даёт буст 2.5 с (%.2f)" % float(game.get("_boost_left")))
	_check(absf(float(game.get("_quality")) - 0.68) < 0.001,
		"удачный сброс даёт +0.08 качества (0.60 → %.2f)" % float(game.get("_quality")))
	_check(float(game.get("_vent_anim")) > 0.0, "анимация стравливания газа запущена")
	_check((game.get("_puffs") as Array).size() > 0, "облачка газа у клапана появились")
	# Буст ×1.8 ускоряет брожение: за 1 с ~12% вместо 6.67%.
	game.set("_progress", 10.0)
	game.set("_boost_left", 2.5)
	game.set("_pressure", 0.0)
	game.set("_foam", 0.0)
	_ticks(60)
	var boosted := float(game.get("_progress")) - 10.0
	_check(absf(boosted - 12.0) < 0.35, "буст ×1.8: за 1 с брожение +%.2f%% (норма 12)" % boosted)
	_check(absf(float(game.get("_boost_left")) - 1.5) < 0.05,
		"буст тает: осталось %.2f с" % float(game.get("_boost_left")))
	_ticks(100)
	_check(is_zero_approx(float(game.get("_boost_left"))), "через 2.5 с буст кончился")

	# G вне зелёной (давление мало): −17, пена +6, качество −0.06, без буста.
	game.set("_pressure", 20.0)
	game.set("_quality", 0.6)
	game.set("_foam", 30.0)
	game.set("_boost_left", 0.0)
	_press_key(KEY_G)
	_check(absf(float(game.get("_pressure")) - 3.0) < 0.001, "G мимо зоны: давление 20 → %.1f (−17)" % float(game.get("_pressure")))
	_check(absf(float(game.get("_foam")) - 36.0) < 0.001, "G мимо зоны: пена +6 (30 → %.1f)" % float(game.get("_foam")))
	_check(absf(float(game.get("_quality")) - 0.54) < 0.001, "G мимо зоны: качество −0.06 (0.60 → %.2f)" % float(game.get("_quality")))
	_check(is_zero_approx(float(game.get("_boost_left"))), "G мимо зоны не даёт буста")
	# G по давлению выше зелёной (высокое) — тоже мимо.
	game.set("_pressure", 80.0)
	game.set("_quality", 0.6)
	_press_key(KEY_G)
	_check(absf(float(game.get("_pressure")) - 63.0) < 0.001 and absf(float(game.get("_quality")) - 0.54) < 0.001,
		"G при давлении >68%% — мимо зоны (80 → %.1f)" % float(game.get("_pressure")))
	# ЛКМ по клапану в зелёной зоне.
	game.set("_pressure", 55.0)
	game.set("_quality", 0.6)
	game.set("_boost_left", 0.0)
	_aim("valve")
	_check(String(game.get("aimed_id")) == "valve", "прицел на клапане для ЛКМ")
	_click_left()
	_check(absf(float(game.get("_pressure")) - 21.0) < 0.01
		and absf(float(game.get("_boost_left")) - 2.5) < 0.01
		and absf(float(game.get("_quality")) - 0.68) < 0.001,
		"ЛКМ по клапану в зелёной: −34 давления, буст 2.5 с, +0.08 качества",
		"pressure=%.2f boost=%.2f quality=%.2f" % [float(game.get("_pressure")),
			float(game.get("_boost_left")), float(game.get("_quality"))])
	# Q по клапану в зелёной зоне.
	game.set("_pressure", 55.0)
	game.set("_quality", 0.6)
	game.set("_boost_left", 0.0)
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	_check(absf(float(game.get("_pressure")) - 21.0) < 0.001
		and absf(float(game.get("_boost_left")) - 2.5) < 0.001
		and absf(float(game.get("_quality")) - 0.68) < 0.001,
		"Q по клапану в зелёной: −34 давления, буст 2.5 с, +0.08 качества")
	# Пробел и G глобальны (работают и мимо целей), как в 2D-версии.
	_aim_away()
	game.set("_foam", 40.0)
	game.set("_pressure", 55.0)
	game.set("_boost_left", 0.0)
	_press_key(KEY_SPACE)
	_check(absf(float(game.get("_foam")) - 18.0) < 0.001, "Пробел сбивает пену и мимо прицела")
	_press_key(KEY_G)
	_check(absf(float(game.get("_pressure")) - 21.0) < 0.001, "G стравливает газ и мимо прицела")
	# Анимация сброса пены/газа гаснет сама, облачка улетают.
	_ticks(45)
	_check(is_zero_approx(float(game.get("_skim_anim"))) and is_zero_approx(float(game.get("_vent_anim"))),
		"анимации сброса пены и газа завершились")
	_check((game.get("_puffs") as Array).is_empty(), "облачка газа/пены разлетелись и убраны")
	# HUD показывает живые значения.
	var hud: Dictionary = game.call("hud_state")
	var fr := _hud_bar(hud, "БРОЖЕНИЕ")
	var fm := _hud_bar(hud, "ПЕНА")
	var pr := _hud_bar(hud, "ДАВЛЕНИЕ")
	_check(String(fr.get("text", "")).ends_with("%") and String(fm.get("text", "")).ends_with("%")
		and String(pr.get("text", "")).ends_with("%"), "HUD: проценты на всех трёх шкалах")
	_press_escape()
	_check(_cancel_count == 1, "отмена после теста правил")
	await process_frame
	_safe_carry_clear()


# ---------------------------------------------------------------------------
# C. Реальная игра Пробелом/G: optimal, станция -> fermented_kvass
# ---------------------------------------------------------------------------

func _test_optimal_play() -> void:
	print("[C. Реальная игра (Пробел/G) → optimal, бочка -> fermented_kvass]")
	var game = await _start_game("optimal")
	if game == null:
		return
	var guard := 0
	var vents := 0
	var skims := 0
	while _fin_count == 0 and guard < 4000:
		guard += 1
		if _game_closed():
			break
		var pressure := float(game.get("_pressure"))
		if pressure >= 50.0 and pressure <= 66.0:
			_press_key(KEY_G)
			vents += 1
		elif float(game.get("_foam")) >= 25.0:
			_press_key(KEY_SPACE)
			skims += 1
		_tick(DT)
	_check(_fin_count == 1, "успех: finished() ровно один раз (получено %d)" % _fin_count)
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "optimal", "успех: value=optimal", str(res))
	_check(res.has("value") and res.has("quality") and res.has("progress") and res.size() == 3,
		"успех: формат {value, quality, progress}", str(res.keys()))
	_check(float(res.get("progress", 0.0)) >= 100.0, "успех: брожение дошло до 100%% (%.1f)" % float(res.get("progress", 0.0)))
	_check(float(res.get("quality", 0.0)) >= 0.6 and float(res.get("quality", 0.0)) <= 1.0,
		"успех: качество %.2f в [0.6..1.0]" % float(res.get("quality", 0.0)))
	_check(vents >= 2 and skims >= 1, "в игре работали и газ (G ×%d), и снятие пены (Пробел ×%d)" % [vents, skims])
	_check(_cancel_count == 0 and _broken_infos.is_empty(), "успех: без отмен и поломок")
	_check(float(game.get("time_left")) > 0.0, "успех: дошёл до 100%% раньше таймера (осталось %.1f с)" % float(game.get("time_left")))
	await process_frame
	_check(Minigame3DBase.active() == null, "успех: активный процесс снят")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "успех: лок бочки снят")
	_check(not bool(_station.call("is_broken")), "успех: бочка цела")
	_check(String(_carry.get("carried_item_id")) == "fermented_kvass",
		"станция применила результат: квас в руках",
		"в руках: '%s'" % String(_carry.get("carried_item_id")))
	var bq: Dictionary = _ws.get("batch_quality")
	_check(String(bq.get("ferment", "")) == "optimal", "WorldState.batch_quality.ferment = optimal", str(bq.get("ferment", "")))
	_check(_item_access.count_near(self, _station.global_position, "wort_bucket") == 0
		and _item_access.count_near(self, _station.global_position, "yeast") == 0,
		"сусло и закваска списаны станцией при брожении")
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("оптимум"),
		"уведомление о результате брожения", str(_notifications))
	_safe_carry_clear()


# ---------------------------------------------------------------------------
# D. Перелив: давление 100% или пена 100% → over (уксус)
# ---------------------------------------------------------------------------

func _test_over_pressure_and_foam() -> void:
	print("[D. Перелив по давлению и по пене → over (уксус)]")
	# Давление: ничего не делаем.
	var game = await _start_game("over-pressure")
	if game == null:
		return
	_ticks(600)
	_check(_fin_count == 1 and _game_closed(), "давление 100%%: finished() один раз, процесс закрыт")
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "over", "перелив по давлению: value=over", str(res))
	_check(float(game.get("_pressure")) >= 99.0, "причина — давление (%.0f)" % float(game.get("_pressure")))
	_check(float(res.get("progress", 0.0)) < 100.0, "перелив по давлению: брожение не дошло до 100%% (%.1f)" % float(res.get("progress", 0.0)))
	_check(_cancel_count == 0 and _broken_infos.is_empty(), "перелив по давлению: без отмен и поломок")
	await process_frame
	_check(String(_carry.get("carried_item_id")) == "vinegar_kvass",
		"over → станция отдала уксус (vinegar_kvass)", "в руках: '%s'" % String(_carry.get("carried_item_id")))
	var bq: Dictionary = _ws.get("batch_quality")
	_check(String(bq.get("ferment", "")) == "over", "WorldState.batch_quality.ferment = over", str(bq.get("ferment", "")))
	_check(_item_access.count_near(self, _station.global_position, "wort_bucket") == 0
		and _item_access.count_near(self, _station.global_position, "yeast") == 0,
		"сырьё списано при перекисании")
	_safe_carry_clear()

	# Пена: газ стравливаем только далеко за зелёной зоной (без буста), пену не сбиваем.
	game = await _start_game("over-foam")
	if game == null:
		return
	var guard := 0
	while _fin_count == 0 and guard < 3000:
		guard += 1
		if _game_closed():
			break
		if float(game.get("_pressure")) >= 70.0:
			_press_key(KEY_G)
		_tick(DT)
	_check(_fin_count == 1, "перелив по пене: finished() один раз")
	var res2: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res2.get("value", "")) == "over", "перелив по пене: value=over", str(res2))
	_check(float(game.get("_foam")) >= 99.0, "причина — пена (%.0f)" % float(game.get("_foam")))
	_check(float(game.get("_pressure")) < 100.0, "давление не было причиной (%.0f)" % float(game.get("_pressure")))
	_check(float(res2.get("progress", 0.0)) < 100.0, "перелив по пене: брожение не дошло до 100%% (%.1f)" % float(res2.get("progress", 0.0)))
	await process_frame
	_check(String(_carry.get("carried_item_id")) == "vinegar_kvass",
		"перелив по пене → уксус (vinegar_kvass)", "в руках: '%s'" % String(_carry.get("carried_item_id")))
	_check(String(bq.get("ferment", "")) == "over", "WorldState.batch_quality.ferment = over (пена)", str(bq.get("ferment", "")))
	_safe_carry_clear()


# ---------------------------------------------------------------------------
# E. Таймер истёк у бочки: качество 0 (under), бочка цела
# ---------------------------------------------------------------------------

func _test_timeout_near_under() -> void:
	print("[E. Таймер истёк у бочки → value=under, качество 0, бочка цела]")
	var game = await _start_game("timeout-near")
	if game == null:
		return
	_ticks(120)
	_check(absf(float(game.get("_progress")) - 200.0 / 15.0) < 0.5,
		"за 2 с брожение ~13%% (%.1f)" % float(game.get("_progress")))
	game.set("time_left", 0.2)
	_ticks(20)
	_check(_fin_count == 1 and _cancel_count == 0 and _broken_infos.is_empty(),
		"таймаут у бочки: finished() один раз, без поломки",
		"fin=%d cancel=%d broken=%d" % [_fin_count, _cancel_count, _broken_infos.size()])
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "under", "таймаут у бочки: value=under (недоброд)", str(res))
	_check(res.has("quality") and float(res.get("quality", 1.0)) == 0.0, "таймаут у бочки: качество 0", str(res))
	_check(res.has("progress") and float(res.get("progress", 0.0)) > 5.0 and float(res.get("progress", 0.0)) < 100.0,
		"таймаут у бочки: progress < 100%% (%.1f)" % float(res.get("progress", 0.0)))
	_check(not bool(_station.call("is_broken")) and not bool(_station.call("is_burnout_broken")), "таймаут у бочки: бочка цела")
	await process_frame
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "таймаут у бочки: лок снят")
	var bq: Dictionary = _ws.get("batch_quality")
	_check(String(bq.get("ferment", "")) == "under", "таймаут у бочки: станция записала ferment=under", str(bq.get("ferment", "")))
	_check(String(_carry.get("carried_item_id")) == "fermented_kvass",
		"under → молодой квас (fermented_kvass)", "в руках: '%s'" % String(_carry.get("carried_item_id")))
	_check(_item_access.count_near(self, _station.global_position, "wort_bucket") == 0
		and _item_access.count_near(self, _station.global_position, "yeast") == 0,
		"таймаут у бочки: сырьё списано на недоброд")
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("недоброд"),
		"уведомление о недоброде", str(_notifications))
	_safe_carry_clear()


# ---------------------------------------------------------------------------
# F. Взрыв вдали при качестве <20%: поломка, сырьё сгорает, ремонт 1 доска + 1 верёвка
# ---------------------------------------------------------------------------

func _test_explosion_quality_far_and_repair() -> void:
	print("[F. Взрыв вдали (качество <20%), поломка бочки и ремонт]")
	var game = await _start_game("explode-quality")
	if game == null:
		return
	_check(_item_access.count_near(self, _station.global_position, "wort_bucket") >= 1
		and _item_access.count_near(self, _station.global_position, "yeast") >= 1,
		"сусло и закваска у бочки до старта")
	game.set("_quality", 0.1)
	_go_far()
	_ticks(3)
	_check(_broken_infos.size() == 1, "вдали при качестве <20%% — взрыв (broken один раз)",
		"broken=%d" % _broken_infos.size())
	_check(_fin_count == 0 and _cancel_count == 0, "взрыв: finished/cancelled молчат",
		"fin=%d cancel=%d" % [_fin_count, _cancel_count])
	_check(not _broken_infos.is_empty() and String((_broken_infos[0] as Dictionary).get("reason", "")) == "quality",
		"причина взрыва — quality")
	_check(_game_closed() and Minigame3DBase.active() == null, "процесс закрыт, активного нет")
	_check(bool(_station.call("is_broken")), "бочка помечена сломанной в WorldState")
	_check(bool(_station.call("is_burnout_broken")), "поломка помечена как burnout")
	_check(_station.has_meta(Minigame3DBase.META_BROKEN), "визуал поломки на бочке (перекос/гарь/дым)")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "лок бочки снят после взрыва")
	_check(_item_access.count_near(self, _station.global_position, "wort_bucket") == 0
		and _item_access.count_near(self, _station.global_position, "yeast") == 0,
		"сырьё сгорело (сусло и закваска списаны)")
	_check(not bool(_carry.call("is_carrying")), "результата нет — руки пусты")
	_check(String(_station.call("world_pin_text")) == "Сломано: 1 доска, 1 верёвка",
		"3D-бирка сломанной бочки: «Сломано: 1 доска, 1 верёвка»",
		"текст: %s" % String(_station.call("world_pin_text")))
	var prompt := String(_station.call("get_prompt", _player))
	_check(prompt.contains("Починить бочку") and prompt.contains("нужно") and prompt.contains("1"),
		"подсказка [E] без материалов перечисляет нехватку", prompt)
	_player.global_position = PLAYER_HOME
	_press_escape()
	_check(_cancel_count == 0, "Esc на сломанной бочке без процесса ничего не отменяет")
	# Ремонт без материалов невозможен.
	_notifications.clear()
	_station.call("interact", _player)
	_check(bool(_station.call("is_broken")), "без доски и верёвки ремонт не проходит")
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("не хватает"),
		"подсказка о нехватке материалов при [E]", str(_notifications))
	# Выдаём 1 доску и 1 верёвку рядом.
	_item_access.give_near(self, _station.global_position, "boards", 1, true)
	_item_access.give_near(self, _station.global_position, "rope", 1, true)
	_check(_item_access.count_near(self, _station.global_position, "boards") == 1
		and _item_access.count_near(self, _station.global_position, "rope") == 1,
		"материалы рядом: 1 доска + 1 верёвка")
	_check(String(_station.call("get_prompt", _player)).contains("[E] Починить бочку — 1 доска, 1 верёвка"),
		"подсказка ремонта с материалами", String(_station.call("get_prompt", _player)))
	_station.call("interact", _player)
	_check(not bool(_station.call("is_broken")), "[E] с доской и верёвкой мгновенно чинит бочку")
	_check(not _station.has_meta(Minigame3DBase.META_BROKEN), "визуал поломки снят (модель выправлена, дым угас)")
	_check(_item_access.count_near(self, _station.global_position, "boards") == 0
		and _item_access.count_near(self, _station.global_position, "rope") == 0,
		"1 доска и 1 верёвка списаны")
	_check(String(_station.call("world_pin_text")).is_empty(), "бирка «Сломано» исчезла после ремонта")
	_check(not String(_station.call("get_prompt", _player)).contains("Починить"),
		"подсказка снова не про ремонт", String(_station.call("get_prompt", _player)))
	_safe_carry_clear()
	await process_frame


# ---------------------------------------------------------------------------
# G. Отход ≥4 м: таймер идёт; таймаут вдали → взрыв; поломка в сейве; ремонт
# ---------------------------------------------------------------------------

func _test_away_timer_and_timeout_far_persist() -> void:
	print("[G. Отход от бочки, таймер вдали → взрыв; поломка в сейве]")
	var game = await _start_game("away")
	if game == null:
		return
	var t_before := float(game.get("time_left"))
	var p_before := float(game.get("_progress"))
	_go_far()
	_ticks(10)
	_check(not bool(game.call("is_player_near")), "на 6 м от бочки игрок считается отошедшим (≥4 м)")
	_check(not _game_closed(), "вдали процесс не отменяется и не завершается сам")
	var hud: Dictionary = game.call("hud_state")
	_check(hud.get("near", true) == false, "HUD вдали помечает «вы отошли»")
	_check(Minigame3DBase.active() == game, "процесс виден HUD/миникарте и вдали")
	_ticks(60)
	_check(float(game.get("time_left")) < t_before - 1.0,
		"вдали таймер тикает (%.1f → %.1f)" % [t_before, float(game.get("time_left"))])
	_check(float(game.get("_progress")) > p_before + 5.0,
		"вдали брожение идёт само (%.1f → %.1f)" % [p_before, float(game.get("_progress"))])
	# Возврат к бочке: снова «у бочки», Esc отменяет, сырьё цело.
	_player.global_position = PLAYER_HOME
	_tick(DT)
	_check(bool(game.call("is_player_near")), "возврат к бочке снова «у бочки»")
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0 and _game_closed(), "Esc у бочки отменяет процесс")
	await process_frame
	_check(_item_access.count_near(self, _station.global_position, "wort_bucket") >= 1
		and _item_access.count_near(self, _station.global_position, "yeast") >= 1,
		"отмена: сусло и закваска целы")

	# Таймер истёк вдали → взрыв, сырьё сгорает.
	game = await _start_game("explode-timeout")
	if game == null:
		return
	_check(float(game.get("_quality")) >= 0.2, "качество перед уходом >= 20%% (%.2f)" % float(game.get("_quality")))
	game.set("time_left", 0.25)
	_go_far()
	_ticks(20)
	_check(_broken_infos.size() == 1 and String((_broken_infos[0] as Dictionary).get("reason", "")) == "timeout",
		"таймер истёк вдали → взрыв (reason=timeout)",
		"broken=%d %s" % [_broken_infos.size(), str(_broken_infos)])
	_check(_fin_count == 0 and _game_closed(), "взрыв по таймеру: finished нет, процесс закрыт")
	_check(bool(_station.call("is_broken")) and bool(_station.call("is_burnout_broken")), "бочка снова сломана (burnout)")
	_check(_item_access.count_near(self, _station.global_position, "wort_bucket") == 0
		and _item_access.count_near(self, _station.global_position, "yeast") == 0,
		"сырьё сгорело при взрыве по таймеру")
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
	_check(roundtrip, "_ws.from_dict принимает сейв с поломкой бочки")
	_check(bool(_station.call("is_broken")), "после загрузки бочка остаётся сломанной")
	_bus.emit_signal("game_loaded")
	_check(_station.has_meta(Minigame3DBase.META_BROKEN), "после загрузки визуал поломки восстановлен")
	# Ремонт после загрузки.
	_player.global_position = PLAYER_HOME
	_item_access.give_near(self, _station.global_position, "boards", 1, true)
	_item_access.give_near(self, _station.global_position, "rope", 1, true)
	_station.call("interact", _player)
	_check(not bool(_station.call("is_broken")) and not _station.has_meta(Minigame3DBase.META_BROKEN),
		"бочка чинится и после загрузки сейва")
	_safe_carry_clear()
	await process_frame


# ---------------------------------------------------------------------------
# H. Esc: у бочки отмена, вдали — не трогаем (пауза откроется PauseMenu)
# ---------------------------------------------------------------------------

func _test_esc_near_far() -> void:
	print("[H. Esc у бочки и вдали]")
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
	_check(_cancel_count == 1 and _fin_count == 0 and _game_closed(), "Esc у бочки отменяет процесс")
	await process_frame
	_check(_item_access.count_near(self, _station.global_position, "wort_bucket") >= 1,
		"отмена: сусло цело")
	_safe_carry_clear()


# ---------------------------------------------------------------------------
# I. Один активный процесс: второй станок блокируется
# ---------------------------------------------------------------------------

func _test_block_other_station() -> void:
	print("[I. Блокировка второго станка]")
	var game = await _start_game("block")
	if game == null:
		return
	var boiler = _boiler_script.new()
	boiler.name = "BoilerTest"
	boiler.set("station_id", "stepan_boiler_01")
	boiler.set("station_name", "Котёл для сусла")
	_world.add_child(boiler)
	await process_frame
	boiler.set_process(false)
	_notifications.clear()
	boiler.call("interact", _player)
	var found := false
	for text in _notifications:
		if text.contains("Сначала заверши/дождись") and text.contains("Дубовая бочка"):
			found = true
	_check(found, "второй станок заблокирован подсказкой «Сначала заверши/дождись: Дубовая бочка»",
		str(_notifications))
	_check(not bool(_ws.call("is_station_locked", "stepan_boiler_01")), "второй станок не захвачен локом")
	_check(boiler.get("_minigame") == null and not bool(boiler.get("_busy")), "мини-игра второго станка не создана")
	_check(Minigame3DBase.active() == game, "процесс брожения продолжается")
	boiler.queue_free()
	_player.global_position = PLAYER_HOME
	_tick(DT)
	_press_escape()
	_check(_cancel_count == 1, "отмена процесса брожения")
	await process_frame


# ---------------------------------------------------------------------------
# J. Smoky-хук бочки не сломан (Shift+E по-прежнему ведёт в SmokyHoneyMinigame)
# ---------------------------------------------------------------------------

func _test_smoky_hook() -> void:
	print("[J. Smoky-хук бочки (дымок для сот) не сломан]")
	await process_frame
	if _game != null and is_instance_valid(_game):
		if bool(_game.call("is_open")):
			_game.call("cancel")
		_game.free()
		_game = null
	await process_frame
	_safe_carry_clear()
	_station.set("_smoky_session", true)
	var smoky = _station.call("_build_minigame", _player)
	_check(smoky != null, "при _smoky_session бочка по-прежнему создаёт smoky-игру")
	if smoky != null:
		var scr := smoky.get_script() as Script
		_check(scr != null and scr.resource_path.ends_with("/smoky_honey_minigame.gd"),
			"smoky-хук ведёт в smoky_honey_minigame.gd",
			scr.resource_path if scr != null else "нет скрипта")
		smoky.free()
	_station.set("_smoky_session", false)
	await process_frame


# ---------------------------------------------------------------------------
# K. Headless: станция берёт auto_result() (optimal -> fermented_kvass)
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
	_station.set("_smoky_session", false)
	_safe_carry_clear()
	_item_access.consume_near(self, _station.global_position, "wort_bucket", 999)
	_item_access.consume_near(self, _station.global_position, "yeast", 999)
	_item_access.give_near(self, _station.global_position, "wort_bucket", 1, true)
	_item_access.give_near(self, _station.global_position, "yeast", 1, true)
	_notifications.clear()
	_station.call("interact", _player)
	await process_frame
	_check(_station.get("_minigame") == null and not bool(_station.get("_busy")),
		"headless: interact() не открывает 3D-процесс")
	_check(Minigame3DBase.active() == null, "headless: активного процесса нет")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "headless: лок снят")
	_check(String(_carry.get("carried_item_id")) == "fermented_kvass",
		"headless: auto_result дал fermented_kvass (optimal)",
		"в руках: '%s'" % String(_carry.get("carried_item_id")))
	var bq: Dictionary = _ws.get("batch_quality")
	_check(String(bq.get("ferment", "")) == "optimal", "headless: auto_result → ferment = optimal", str(bq.get("ferment", "")))
	_safe_carry_clear()


func _cleanup() -> void:
	if _game != null and is_instance_valid(_game):
		if bool(_game.call("is_open")):
			_game.call("cancel")
		_game.free()
		_game = null
	_safe_carry_clear()
	if _bus.is_connected("notification", _on_notification):
		_bus.disconnect("notification", _on_notification)
	if _world != null and is_instance_valid(_world):
		_world.queue_free()
	if _layer != null and is_instance_valid(_layer):
		_layer.queue_free()
	if not _snapshot.is_empty():
		_ws.call("from_dict", _snapshot)
		_bus.emit_signal("game_loaded")
