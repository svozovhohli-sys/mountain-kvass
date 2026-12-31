extends SceneTree
## Headless-тесты 3D-процесса «Дымок и соты» (SmokyHoneyMinigame) у медогонки.
##
## Проверяют контракт MinigameBase/3D, 3D-цели дымаря и сот, ввод Пробел/ЛКМ/Q,
## правила 2D-версии (гул синусом, зелёная зона ±0.10 — ступень, ±0.25 — ступень
## со штрафом 0.03, дальше — промах 0.05 без ступени; 4 ступени, скорость растёт),
## результат {value:"ok", quality} с полом 0.5, auto_result, таймер 45 с у станка
## (качество 0, станок цел) и вдали (взрыв), взрыв при точности <20% вдали,
## поломку/сохранение/ремонт медогонки 1 доска + 1 ткань, отмену Esc у станка и
## паузу вдали, а также интеграцию с hutor_station (honey_extractor) и
## barrel_station (дымок по Shift+E) и headless auto_result.
## Запуск (из корня проекта):
##   godot --headless --path . --script res://tests/minigame_smoky_3d.gd

const DT := 1.0 / 60.0
const TINY := 0.0001
const STATION_ID := "hutor_honey_01"
const BARREL_ID := "stepan_barrel_01"
const STATION_POS := Vector3(44.2, 6.25, 35.6)
const PLAYER_HOME := Vector3(44.2, 6.25, 34.1)
const BARREL_POS := Vector3(47.5, 6.25, 35.6)
const BARREL_HOME := Vector3(47.5, 6.25, 34.1)

## Скрипты грузим в рантайме после await process_frame: в режиме --script
## глобальные автолоады (WorldState/EventBus) ещё не зарегистрированы на момент
## компиляции главного скрипта.
var _hutor_station_script = null
var _barrel_script = null
var _smoky_script = null
var _hutor_script = null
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
var _barrel: Node3D
var _aim_station: Node3D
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
	print("=== Empire of Kvass :: minigame_smoky_3d (дымок и соты у медогонки) ===")
	_ws = root.get_node_or_null("WorldState")
	_bus = root.get_node_or_null("EventBus")
	if _ws == null or _bus == null:
		printerr("RESULT: FAIL (автолоады WorldState/EventBus не найдены)")
		quit(1)
		return
	_hutor_station_script = load("res://stations/hutor/hutor_station.gd")
	_barrel_script = load("res://stations/brewing/barrel_station.gd")
	_smoky_script = load("res://ui/minigames/smoky_honey_minigame.gd")
	_hutor_script = load("res://core/hutor.gd")
	_item_access = load("res://core/item_access.gd")
	if _hutor_station_script == null or _barrel_script == null or _smoky_script == null \
			or _hutor_script == null or _item_access == null:
		printerr("RESULT: FAIL (не загрузились скрипты медогонки/дымка/хутора/бочки/ItemAccess)")
		quit(1)
		return
	_snapshot = (_ws.call("to_dict") as Dictionary).duplicate(true)
	_bus.connect("notification", _on_notification)
	await _boot_fixture()
	await _test_contract_and_open()
	await _test_rules_and_quality()
	await _test_timeout_near_zero_quality()
	await _test_explode_quality_far_and_repair()
	await _test_timeout_far_and_persist()
	await _test_esc_near_far()
	await _test_barrel_smoky_integration()
	await _test_headless_auto_result()
	_cleanup()
	print("--- Итог: %d проверок, %d провалов ---" % [_checks, _fails])
	print("RESULT: %s" % ("PASS" if _fails == 0 else "FAIL"))
	quit(0 if _fails == 0 else 1)


# ---------------------------------------------------------------------------
# Фикстура: мир, медогонка хутора, бочка, игрок с камерой и руками, слой игр
# ---------------------------------------------------------------------------

func _boot_fixture() -> void:
	_world = Node3D.new()
	_world.name = "Smoky3dTestWorld"
	root.add_child(_world)

	_layer = Node.new()
	_layer.name = "Smoky3dTestLayer"
	_layer.add_to_group("minigame_layer")
	root.add_child(_layer)

	_player = Node3D.new()
	_player.name = "Smoky3dTestPlayer"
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

	_station = _hutor_station_script.new() as Node3D
	_station.name = "HoneyStation"
	_station.set("kind", "honey_extractor")
	_station.set("station_id", STATION_ID)
	_station.set("station_name", "Медогонка")
	_station.position = STATION_POS
	_station.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	_world.add_child(_station)

	_barrel = _barrel_script.new() as Node3D
	_barrel.name = "BarrelStation"
	_barrel.set("station_id", BARREL_ID)
	_barrel.set("station_name", "Дубовая бочка")
	_barrel.position = BARREL_POS
	_barrel.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	_world.add_child(_barrel)

	_aim_station = _station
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


## Дневной лимит мёда — с чистого листа (свой день или пустой счётчик).
func _reset_honey_daily() -> void:
	var qf: Dictionary = _ws.get("quest_flags")
	qf["hutor_daily_day"] = int(_ws.get("day"))
	qf["hutor_daily"] = {}


func _drop_game() -> void:
	if _game != null and is_instance_valid(_game):
		if bool(_game.call("is_open")):
			_game.call("cancel")
		_game.free()
		_game = null


func _reset_counters() -> void:
	_fin_results.clear()
	_fin_count = 0
	_cancel_count = 0
	_broken_infos.clear()
	_notifications.clear()
	_sim = 0.0
	_player.rotation = Vector3.ZERO
	_head.rotation = Vector3.ZERO


## Начать процесс через ту же обвязку станции, что и interact(), но минуя
## headless-ветку skip_in_headless/auto_result: механика идёт по-настоящему.
func _start_game(label: String):
	await process_frame
	_drop_game()
	_reset_counters()
	_player.global_position = PLAYER_HOME
	_safe_carry_clear()
	_reset_honey_daily()
	_barrel.set("_smoky_session", false)
	if not bool(_ws.call("try_claim", STATION_ID, 0)):
		_check(false, "%s: лок медогонки не взят" % label)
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
	_aim_station = _station
	return game


## Тот же запуск, но у бочки: Shift+E (smoky-хук BarrelStation).
func _start_barrel_smoky():
	await process_frame
	_drop_game()
	_reset_counters()
	_player.global_position = BARREL_HOME
	_safe_carry_clear()
	_barrel.set("_smoky_session", true)
	if not bool(_ws.call("try_claim", BARREL_ID, 0)):
		_check(false, "barrel: лок бочки не взят")
		return null
	var game = _barrel.call("_build_minigame", _player)
	if game == null:
		_check(false, "barrel: _build_minigame не создал smoky-игру")
		return null
	game.finished.connect(_on_finished)
	game.cancelled.connect(_on_cancelled)
	game.broken.connect(_on_broken)
	game.finished.connect(Callable(_barrel, "_on_minigame_finished"))
	game.cancelled.connect(Callable(_barrel, "_on_minigame_cancelled"))
	game.broken.connect(Callable(_barrel, "_on_minigame_broken"))
	game.tree_exited.connect(Callable(_barrel, "_on_minigame_tree_exited"))
	_barrel.set("_busy", true)
	_barrel.set("_minigame", game)
	_layer.add_child(game)
	game.open(_barrel.call("_make_context", _player))
	game.set_process(false)
	_game = game
	_aim_station = _barrel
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
		"smoker":
			return _smoky_script.SMOKER_TARGET
		"honeycomb":
			return _smoky_script.HONEYCOMB_TARGET
	return Vector3.ZERO


## Навести камеру игрока точно в мировую точку (как mouselook от первого лица).
func _look_at_world(target: Vector3) -> void:
	var cam_pos := _player.global_position + Vector3(0.0, 1.65, 0.0)
	var d := target - cam_pos
	_player.rotation.y = atan2(-d.x, -d.z)
	_head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func _aim(id: String) -> void:
	_look_at_world(_aim_station.to_global(_target_local(id)))
	_tick(TINY)


func _aim_away() -> void:
	_look_at_world(_aim_station.to_global(Vector3(4.0, 1.0, 0.0)))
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
	_press_key(KEY_ESCAPE)


func _game_closed() -> bool:
	return _game == null or not is_instance_valid(_game) or not bool(_game.call("is_open"))


func _go_far() -> void:
	_player.global_position = _aim_station.global_position + Vector3(0.0, 0.0, 6.0)


func _hud_bar(hud: Dictionary, label: String) -> Dictionary:
	for bar in (hud.get("bars", []) as Array):
		if bar is Dictionary and String((bar as Dictionary).get("label", "")) == label:
			return bar
	return {}


# ---------------------------------------------------------------------------
# A. Контракт MinigameBase и открытие 3D-процесса у медогонки
# ---------------------------------------------------------------------------

func _test_contract_and_open() -> void:
	print("[A. Контракт и открытие 3D-процесса «Дымок и соты»]")
	var fresh = _smoky_script.new()
	_check(fresh is MinigameBase, "SmokyHoneyMinigame — наследник MinigameBase")
	_check(fresh is Minigame3DBase, "SmokyHoneyMinigame — 3D-процесс (Minigame3DBase)")
	_check(bool(fresh.call("skip_in_headless")), "skip_in_headless() = true (headless идёт через auto_result)")
	var auto: Dictionary = fresh.call("auto_result")
	_check(String(auto.get("value", "")) == "ok" and absf(float(auto.get("quality", 0.0)) - 0.8) < 0.001,
		"auto_result() = {value: ok, quality: 0.8}", str(auto))
	_check(absf(float(_smoky_script.TIME_LIMIT) - 45.0) < 0.001,
		"TIME_LIMIT = 45.0 с (%.1f)" % float(_smoky_script.TIME_LIMIT))
	fresh.free()

	var game = await _start_game("contract")
	if game == null:
		return
	_check(Minigame3DBase.active() == game, "Minigame3DBase.active() возвращает открытый процесс")
	_check(MinigameBase.any_overlay_open(self), "any_overlay_open() видит 3D-процесс")
	_check(game.is_in_group(MinigameBase.OVERLAY_GROUP), "игра в группе ui_overlay")
	_check(_player.get("input_locked") != true, "игрок НЕ заблокирован (камера от первого лица)")
	_check(bool(_ws.call("is_station_locked", STATION_ID)), "медогонка занята локом WorldState")
	_check(game.get("station") == _station, "context.station = медогонка в мире")
	_check(absf(float(game.get("time_left")) - 45.0) < 0.01,
		"таймер стартует с 45 с (%.2f)" % float(game.get("time_left")))
	var root_3d: Node = _station.get_node_or_null("Minigame3DWorld")
	_check(root_3d != null and root_3d.get_meta(Minigame3DBase.META_WORLD, false),
		"3D-объекты процесса живут на медогонке (Minigame3DWorld)")
	_check(game.get("_gauge_arrow") != null and game.get("_arrow_mat") != null, "шкала-цель гула со стрелкой")
	_check((game.get("_steps") as Array).size() == 4, "на шкале 4 ступени")
	_check((game.get("_bees") as Array).size() == 5, "пчёлы у сот (5)")
	_check(game.get("_comb_frame") != null and game.get("_smoke_mat") != null, "рамка с сотами и материал дыма")
	_check(is_zero_approx(float(game.get("_level"))) and is_zero_approx(float(game.get("_penalty")))
		and is_zero_approx(float(game.get("_phase"))), "ступени/штраф/фаза стартуют с нуля")
	var hud: Dictionary = game.call("hud_state")
	_check(String(hud.get("title", "")) == "Дымок и соты", "HUD: название процесса")
	var bars: Array = hud.get("bars", [])
	_check(bars.size() == 3, "HUD: 3 шкалы (гул/ступени/качество)", str(bars.size()))
	var gbar := _hud_bar(hud, "ГУЛ")
	_check(gbar.has("lo") and gbar.has("hi") and absf(float(gbar.get("lo", 0.0)) - 0.40) < 0.001
		and absf(float(gbar.get("hi", 0.0)) - 0.60) < 0.001, "шкала ГУЛ: зелёная зона 40–60%", str(gbar))
	_check(not _hud_bar(hud, "СТУПЕНИ").is_empty() and not _hud_bar(hud, "КАЧЕСТВО").is_empty(),
		"HUD: шкалы СТУПЕНИ и КАЧЕСТВО на месте")
	var pin: Dictionary = game.call("pin_state")
	_check(String(pin.get("text", "")).contains("Дымок") and (pin.get("anchor") as Vector3) != Vector3.ZERO,
		"3D-бирка: текст и мировая точка привязки")
	# Прицел: дымарь и соты — две отдельные цели.
	_aim("smoker")
	_check(String(game.get("aimed_id")) == "smoker", "прицел наведён на дымарь (aimed=%s)" % String(game.get("aimed_id")),
		"aimed=%s" % String(game.get("aimed_id")))
	_check(String(game.call("prompt_text")).contains("Дымить"), "подсказка на дымаре зовёт дымить")
	_aim("honeycomb")
	_check(String(game.get("aimed_id")) == "honeycomb", "прицел наведён на соты (aimed=%s)" % String(game.get("aimed_id")),
		"aimed=%s" % String(game.get("aimed_id")))
	_check(String(game.call("prompt_text")).contains("Дымить"), "подсказка на сотах зовёт дымить")
	_aim_away()
	_check(String(game.get("aimed_id")) == "", "мимо целей прицел пуст (aimed='%s')" % String(game.get("aimed_id")))
	_check(String(game.call("prompt_text")).contains("Esc"), "подсказка по умолчанию зовёт следить за гулём и Esc")
	# Отмена у станка — медогонка цела, лимит мёда не тронут.
	_aim("smoker")
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0, "Esc у станка: cancelled() один раз, finished() нет",
		"cancel=%d fin=%d" % [_cancel_count, _fin_count])
	_check(Minigame3DBase.active() == null, "после отмены активного процесса нет")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "лок медогонки снят после отмены")
	_check(not bool(_station.call("is_broken")), "после отмены медогонка цела")
	await process_frame
	_check(_hutor_script.honey_left() == 1, "после отмены дневной лимит мёда не потрачен")


# ---------------------------------------------------------------------------
# B. Правила 2D: гул, зоны/штрафы/промахи, Пробел/ЛКМ/Q, скорость, качество
# ---------------------------------------------------------------------------

func _test_rules_and_quality() -> void:
	print("[B. Правила 2D: гул, зоны/штрафы, Пробел/ЛКМ/Q, скорость, качество]")
	var game = await _start_game("rules")
	if game == null:
		return
	# Скорость стрелки: 1.6 рад/с на 1-й ступени, 2.5 рад/с на 4-й.
	game.set("_phase", 0.0)
	_ticks(60)
	_check(absf(float(game.get("_phase")) - 1.6) < 0.05,
		"скорость гула на 1-й ступени 1.6 рад/с (за 1 с: %.3f)" % float(game.get("_phase")))
	game.set("_level", 3)
	game.set("_phase", 0.0)
	_ticks(60)
	_check(absf(float(game.get("_phase")) - 2.5) < 0.08,
		"скорость гула растёт: на 4-й ступени 2.5 рад/с (%.3f)" % float(game.get("_phase")))
	game.set("_level", 0)
	game.set("_phase", 0.0)
	game.set("_penalty", 0.0)

	# Промах: стрелка на краю шкалы (hum = 1.0, offset 0.5) — Пробел.
	game.set("_phase", PI * 0.5)
	_press_key(KEY_SPACE)
	_check(int(game.get("_level")) == 0, "промах не засчитывает ступень (level=%d)" % int(game.get("_level")))
	_check(absf(float(game.get("_penalty")) - 0.05) < 0.001,
		"промах снижает качество на 0.05 (penalty=%.3f)" % float(game.get("_penalty")))
	_check((game.get("_puffs") as Array).size() > 0, "дымок из дымаря появился (облачка)")
	_check(String(game.get("_flash_text")).contains("Поспешил"), "подсказка промаха: «Поспешил…»",
		String(game.get("_flash_text")))

	# «Почти»: hum = 0.70 (offset 0.20) — ЛКМ по дымарю.
	game.set("_phase", asin(0.4))
	_aim("smoker")
	_check(String(game.get("aimed_id")) == "smoker", "прицел на дымаре для ЛКМ (aimed=%s)" % String(game.get("aimed_id")))
	_click_left()
	_check(int(game.get("_level")) == 1, "ЛКМ по дымарю в «почти» засчитывает ступень (level=%d)" % int(game.get("_level")))
	_check(absf(float(game.get("_penalty")) - 0.08) < 0.001,
		"«почти» добавляет штраф 0.03 (penalty=%.3f)" % float(game.get("_penalty")))

	# Ровный гул: hum = 0.5 (offset 0) — Q по сотам.
	game.set("_phase", 0.0)
	_aim("honeycomb")
	_check(String(game.get("aimed_id")) == "honeycomb", "прицел на сотах для Q (aimed=%s)" % String(game.get("aimed_id")))
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	_check(int(game.get("_level")) == 2 and absf(float(game.get("_penalty")) - 0.08) < 0.001,
		"Q по сотам в зелёной зоне: ступень без штрафа (level=%d, penalty=%.3f)" % [
			int(game.get("_level")), float(game.get("_penalty"))])

	# ЛКМ/Q мимо целей ничего не делают.
	_aim_away()
	game.set("_phase", PI * 0.5)
	_click_left()
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	_check(int(game.get("_level")) == 2 and absf(float(game.get("_penalty")) - 0.08) < 0.001,
		"ЛКМ/Q мимо дымаря и сот ничего не дымят")

	# Пробел — глобальный (как в 2D): ровный гул мимо целей двигает рамку.
	game.set("_phase", 0.0)
	_press_key(KEY_SPACE)
	_check(int(game.get("_level")) == 3 and absf(float(game.get("_penalty")) - 0.08) < 0.001,
		"Пробел в зелёной зоне засчитывает ступень и мимо целей (level=%d)" % int(game.get("_level")))
	var hud: Dictionary = game.call("hud_state")
	_check(String(_hud_bar(hud, "СТУПЕНИ").get("text", "")) == "3 из 4", "HUD: ступени 3 из 4",
		str(_hud_bar(hud, "СТУПЕНИ").get("text", "")))

	# Четвёртая ступень — автозавершение, {value:"ok", quality: 0.92}.
	game.set("_phase", 0.0)
	_press_key(KEY_SPACE)
	_check(_fin_count == 1, "успех: finished() ровно один раз (получено %d)" % _fin_count)
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "ok", "успех: value=ok", str(res))
	_check(absf(float(res.get("quality", 0.0)) - 0.92) < 0.001,
		"успех: качество 0.92 (промах −0.05, «почти» −0.03): %.2f" % float(res.get("quality", 0.0)), str(res))
	_check(res.size() == 2 and res.has("value") and res.has("quality"),
		"формат результата {value, quality}", str(res.keys()))
	_check(_cancel_count == 0 and _broken_infos.is_empty(), "успех: без отмен и поломок")
	await process_frame
	_check(Minigame3DBase.active() == null, "успех: активный процесс снят")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "успех: лок медогонки снят")
	_check(not bool(_station.call("is_broken")), "успех: медогонка цела")
	_check(String(_carry.get("carried_item_id")) == "honey",
		"станция применила результат: мёд в руках", "в руках: '%s'" % String(_carry.get("carried_item_id")))
	_check(_hutor_script.honey_left() == 0, "дневной лимит мёда израсходован")
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("качество 92%"),
		"тост: «Мёд собран … качество 92%»", str(_notifications))
	_safe_carry_clear()

	# Пол качества 0.5: штраф 0.7 → живая точность 0.3, итог 0.5.
	game = await _start_game("floor")
	if game == null:
		return
	game.set("_penalty", 0.7)
	_check(absf(float(game.call("_raw_quality")) - 0.3) < 0.001,
		"живая точность без пола: 1 − 0.7 = 0.3 (%.2f)" % float(game.call("_raw_quality")))
	_check(absf(float(game.call("_final_quality")) - 0.5) < 0.001,
		"итоговое качество с полом 0.5: 0.5 (%.2f)" % float(game.call("_final_quality")))
	for _i in 4:
		game.set("_phase", 0.0)
		_press_key(KEY_SPACE)
	_check(_fin_count == 1, "пол: finished() один раз (получено %d)" % _fin_count)
	var res2: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res2.get("value", "")) == "ok" and absf(float(res2.get("quality", 0.0)) - 0.5) < 0.001,
		"итог с полом: {value: ok, quality: 0.5}", str(res2))
	await process_frame
	_safe_carry_clear()


# ---------------------------------------------------------------------------
# C. Таймер истёк у станка: продукт качества 0, медогонка цела
# ---------------------------------------------------------------------------

func _test_timeout_near_zero_quality() -> void:
	print("[C. Таймер истёк у медогонки → value=ok, качество 0, станок цел]")
	var game = await _start_game("timeout-near")
	if game == null:
		return
	_ticks(120)
	_check(absf(float(game.get("_phase")) - 3.2) < 0.1,
		"гул идёт: за 2 с фаза +3.2 рад (%.2f)" % float(game.get("_phase")))
	game.set("time_left", 0.2)
	_ticks(20)
	_check(_fin_count == 1 and _cancel_count == 0 and _broken_infos.is_empty(),
		"таймаут у станка: finished() один раз, без поломки",
		"fin=%d cancel=%d broken=%d" % [_fin_count, _cancel_count, _broken_infos.size()])
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "ok" and float(res.get("quality", 1.0)) == 0.0,
		"таймаут у станка: {value: ok, quality: 0}", str(res))
	_check(not bool(_station.call("is_broken")) and not _station.has_meta(Minigame3DBase.META_BROKEN),
		"таймаут у станка: медогонка цела")
	await process_frame
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "таймаут у станка: лок снят")
	_check(String(_carry.get("carried_item_id")) == "honey",
		"таймаут у станка: продукт качества 0 (мёд) выдан", "в руках: '%s'" % String(_carry.get("carried_item_id")))
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("качество 0%"),
		"таймаут у станка: тост «качество 0%»", str(_notifications))
	_safe_carry_clear()


# ---------------------------------------------------------------------------
# D. Взрыв вдали при точности <20%: поломка и ремонт 1 доска + 1 ткань
# ---------------------------------------------------------------------------

func _test_explode_quality_far_and_repair() -> void:
	print("[D. Взрыв вдали (точность <20%), поломка медогонки и ремонт]")
	var game = await _start_game("explode-quality")
	if game == null:
		return
	# У станка плохая точность процесс не рвёт.
	game.set("_penalty", 0.85)
	_ticks(5)
	_check(_broken_infos.is_empty() and not _game_closed() and float(game.call("_raw_quality")) < 0.2,
		"у станка точность %.0f%% < 20%% — процесс жив" % (float(game.call("_raw_quality")) * 100.0))
	_go_far()
	_ticks(3)
	_check(_broken_infos.size() == 1, "вдали при точности <20%% — взрыв (broken один раз)",
		"broken=%d" % _broken_infos.size())
	_check(_fin_count == 0 and _cancel_count == 0, "взрыв: finished/cancelled молчат",
		"fin=%d cancel=%d" % [_fin_count, _cancel_count])
	_check(not _broken_infos.is_empty() and String((_broken_infos[0] as Dictionary).get("reason", "")) == "quality",
		"причина взрыва — quality")
	_check(_game_closed() and Minigame3DBase.active() == null, "процесс закрыт, активного нет")
	_check(bool(_station.call("is_broken")), "медогонка помечена сломанной в WorldState")
	_check(bool(_station.call("is_burnout_broken")), "поломка помечена как burnout")
	_check(_station.has_meta(Minigame3DBase.META_BROKEN), "визуал поломки на медогонке (перекос/гарь/дым)")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "лок медогонки снят после взрыва")
	_check(not bool(_carry.call("is_carrying")), "результата нет — руки пусты")
	_check(String(_station.call("world_pin_text")) == "Сломано: 1 доска, 1 ткань",
		"3D-бирка сломанной медогонки: «Сломано: 1 доска, 1 ткань»",
		"текст: %s" % String(_station.call("world_pin_text")))
	var prompt := String(_station.call("get_prompt", _player))
	_check(prompt.contains("Починить медогонку") and prompt.contains("нужно") and prompt.contains("1"),
		"подсказка [E] без материалов перечисляет нехватку", prompt)
	_player.global_position = PLAYER_HOME
	_press_escape()
	_check(_cancel_count == 0, "Esc на сломанной медогонке без процесса ничего не отменяет")
	# Ремонт без материалов невозможен.
	_notifications.clear()
	_station.call("interact", _player)
	_check(bool(_station.call("is_broken")), "без доски и ткани ремонт не проходит")
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("не хватает"),
		"подсказка о нехватке материалов при [E]", str(_notifications))
	# Выдаём 1 доску и 1 ткань рядом.
	_item_access.give_near(self, _station.global_position, "boards", 1, true)
	_item_access.give_near(self, _station.global_position, "cloth", 1, true)
	_check(_item_access.count_near(self, _station.global_position, "boards") == 1
		and _item_access.count_near(self, _station.global_position, "cloth") == 1,
		"материалы рядом: 1 доска + 1 ткань")
	_check(String(_station.call("get_prompt", _player)).contains("[E] Починить медогонку — 1 доска, 1 ткань"),
		"подсказка ремонта с материалами", String(_station.call("get_prompt", _player)))
	_station.call("interact", _player)
	_check(not bool(_station.call("is_broken")), "[E] с доской и тканью мгновенно чинит медогонку")
	_check(not _station.has_meta(Minigame3DBase.META_BROKEN), "визуал поломки снят (модель выправлена, дым угас)")
	_check(_item_access.count_near(self, _station.global_position, "boards") == 0
		and _item_access.count_near(self, _station.global_position, "cloth") == 0,
		"1 доска и 1 ткань списаны")
	_check(String(_station.call("world_pin_text")).is_empty(), "бирка «Сломано» исчезла после ремонта")
	_check(not String(_station.call("get_prompt", _player)).contains("Починить"),
		"подсказка снова не про ремонт", String(_station.call("get_prompt", _player)))
	_safe_carry_clear()
	await process_frame


# ---------------------------------------------------------------------------
# E. Таймер истёк вдали → взрыв; поломка в сейве; ремонт после загрузки
# ---------------------------------------------------------------------------

func _test_timeout_far_and_persist() -> void:
	print("[E. Таймер истёк вдали → взрыв; поломка в сейве; ремонт после загрузки]")
	var game = await _start_game("timeout-far")
	if game == null:
		return
	_check(float(game.call("_raw_quality")) >= 0.2, "точность до ухода 100%% (%.2f)" % float(game.call("_raw_quality")))
	game.set("time_left", 0.25)
	_go_far()
	_ticks(20)
	_check(_broken_infos.size() == 1 and String((_broken_infos[0] as Dictionary).get("reason", "")) == "timeout",
		"таймер истёк вдали → взрыв (reason=timeout)",
		"broken=%d %s" % [_broken_infos.size(), str(_broken_infos)])
	_check(_fin_count == 0 and _game_closed(), "взрыв по таймеру: finished нет, процесс закрыт")
	_check(bool(_station.call("is_broken")) and bool(_station.call("is_burnout_broken")), "медогонка сломана (burnout)")
	_check(not bool(_carry.call("is_carrying")) and bool(_ws.call("is_station_locked", STATION_ID)) == false,
		"результата нет, лок снят")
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
	_check(roundtrip, "_ws.from_dict принимает сейв с поломкой медогонки")
	_check(bool(_station.call("is_broken")), "после загрузки медогонка остаётся сломанной")
	_bus.emit_signal("game_loaded")
	_check(_station.has_meta(Minigame3DBase.META_BROKEN), "после загрузки визуал поломки восстановлен")
	# Ремонт после загрузки.
	_player.global_position = PLAYER_HOME
	_item_access.give_near(self, _station.global_position, "boards", 1, true)
	_item_access.give_near(self, _station.global_position, "cloth", 1, true)
	_station.call("interact", _player)
	_check(not bool(_station.call("is_broken")) and not _station.has_meta(Minigame3DBase.META_BROKEN),
		"медогонка чинится и после загрузки сейва")
	_safe_carry_clear()
	await process_frame


# ---------------------------------------------------------------------------
# F. Esc: у станка отмена, вдали — не трогаем (пауза откроется PauseMenu)
# ---------------------------------------------------------------------------

func _test_esc_near_far() -> void:
	print("[F. Esc у медогонки и вдали]")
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
	_check(_cancel_count == 1 and _fin_count == 0 and _game_closed(), "Esc у медогонки отменяет процесс")
	await process_frame
	_check(_hutor_script.honey_left() == 1, "отмена: дневной лимит мёда не потрачен")
	_check(not bool(_station.call("is_broken")) and not bool(_ws.call("is_station_locked", STATION_ID)),
		"отмена: медогонка цела, лок снят")
	_barrel.set("_smoky_session", false)
	_aim_station = _station


# ---------------------------------------------------------------------------
# G. Бочка (Shift+E, smoky-хук BarrelStation): тот же класс работает и там
# ---------------------------------------------------------------------------

func _test_barrel_smoky_integration() -> void:
	print("[G. Интеграция с barrel_station (дымок по Shift+E)]")
	var game = await _start_barrel_smoky()
	if game == null:
		return
	_check(game is Minigame3DBase, "у бочки открывается 3D-процесс")
	var scr := game.get_script() as Script
	_check(scr != null and scr.resource_path.ends_with("/smoky_honey_minigame.gd"),
		"smoky-хук бочки ведёт в smoky_honey_minigame.gd", scr.resource_path if scr != null else "нет скрипта")
	_check(game.get("station") == _barrel, "context.station = бочка в мире")
	_check(String(game.get("station_id")) == BARREL_ID, "station_id = stepan_barrel_01")
	_check(absf(float(game.get("time_left")) - 45.0) < 0.01,
		"таймер у бочки тоже 45 с из TIME_LIMIT (%.2f)" % float(game.get("time_left")))
	_check(_barrel.get_node_or_null("Minigame3DWorld") != null, "3D-объекты процесса живут на бочке")
	var hud: Dictionary = game.call("hud_state")
	_check(String(hud.get("title", "")) == "Дымок и соты", "HUD у бочки: название «Дымок и соты»",
		String(hud.get("title", "")))
	_check((hud.get("bars", []) as Array).size() == 3, "HUD у бочки: 3 шкалы")
	_check((game.get("_bees") as Array).size() == 5 and (game.get("_steps") as Array).size() == 4,
		"у бочки тоже построены соты, пчёлы и шкала со ступенями")
	_aim("smoker")
	_check(String(game.get("aimed_id")) == "smoker", "прицел на дымаре относительно бочки (aimed=%s)" % String(game.get("aimed_id")))
	_check(String(game.call("prompt_text")).contains("Дымить"), "подсказка на дымаре у бочки зовёт дымить")
	# Четыре ступени: Пробел, ЛКМ по дымарю, Q по сотам, Пробел → качество 1.0.
	var phases := ["space", "click", "q", "space"]
	for step_name: String in phases:
		game.set("_phase", 0.0)
		match step_name:
			"space":
				_press_key(KEY_SPACE)
			"click":
				_aim("smoker")
				game.set("_phase", 0.0)
				_click_left()
			"q":
				_aim("honeycomb")
				game.set("_phase", 0.0)
				_key(KEY_Q, true)
				_key(KEY_Q, false)
	_check(_fin_count == 1 and _cancel_count == 0 and _broken_infos.is_empty(),
		"у бочки: finished() один раз, без отмен и поломок",
		"fin=%d cancel=%d broken=%d" % [_fin_count, _cancel_count, _broken_infos.size()])
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "ok" and absf(float(res.get("quality", 0.0)) - 1.0) < 0.001,
		"у бочки: {value: ok, quality: 1.0} без штрафов", str(res))
	await process_frame
	_check(not bool(_ws.call("is_station_locked", BARREL_ID)) and not bool(_barrel.call("is_broken")),
		"у бочки: лок снят, бочка цела")
	var bq: Dictionary = _ws.get("batch_quality")
	_check(absf(float(bq.get("smoke", 0.0)) - 1.0) < 0.001,
		"бочка сохранила качество дымка в batch_quality.smoke = 1.0 (%.2f)" % float(bq.get("smoke", 0.0)))
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("Дымок: соты спокойны")
		and _notifications[_notifications.size() - 1].contains("100%"),
		"тост бочки: «Дымок: соты спокойны, аккуратность 100%»", str(_notifications))
	_check(not bool(_carry.call("is_carrying")), "дымок у бочки не выдаёт предметов в руки")

	# Esc у бочки отменяет; лимит/партия не тронуты.
	game = await _start_barrel_smoky()
	if game == null:
		return
	_aim("honeycomb")
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0 and _game_closed(), "Esc у бочки отменяет дымок")
	await process_frame
	_check(absf(float(bq.get("smoke", 0.0)) - 1.0) < 0.001,
		"отмена у бочки не меняет batch_quality.smoke (%.2f)" % float(bq.get("smoke", 0.0)))
	_check(not bool(_barrel.call("is_broken")), "отмена у бочки: бочка цела")

	# Таймер истёк у бочки: продукт качества 0 → smoke 0.0, бочка цела.
	game = await _start_barrel_smoky()
	if game == null:
		return
	game.set("time_left", 0.2)
	_ticks(20)
	var res2: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(_fin_count == 1 and _broken_infos.is_empty()
		and String(res2.get("value", "")) == "ok" and float(res2.get("quality", 1.0)) == 0.0,
		"таймаут у бочки: {value: ok, quality: 0}, без поломки", str(res2))
	await process_frame
	_check(not bool(_barrel.call("is_broken")), "таймаут у бочки: бочка цела")
	_check(absf(float(bq.get("smoke", -1.0)) - 0.0) < 0.001,
		"таймаут у бочки: batch_quality.smoke = 0.0 (%.2f)" % float(bq.get("smoke", -1.0)))

	# Взрыв вдали (точность <20%): бочка ломается до ремонта 1 доска + 1 верёвка (её штатный burnout).
	game = await _start_barrel_smoky()
	if game == null:
		return
	game.set("_penalty", 0.85)
	_go_far()
	_ticks(3)
	_check(_broken_infos.size() == 1 and String((_broken_infos[0] as Dictionary).get("reason", "")) == "quality",
		"вдали при точности <20%% у бочки — взрыв (reason=quality)", str(_broken_infos))
	_check(bool(_barrel.call("is_broken")) and bool(_barrel.call("is_burnout_broken")),
		"бочка помечена сломанной (burnout)")
	_check(_barrel.has_meta(Minigame3DBase.META_BROKEN), "визуал поломки на бочке")
	_player.global_position = BARREL_HOME
	_check(String(_barrel.call("get_prompt", _player)).contains("Починить бочку"),
		"ремонт бочки: подсказка зовёт чинить", String(_barrel.call("get_prompt", _player)))
	_item_access.give_near(self, _barrel.global_position, "boards", 1, true)
	_item_access.give_near(self, _barrel.global_position, "rope", 1, true)
	_check(String(_barrel.call("get_prompt", _player)).contains("[E] Починить бочку — 1 доска, 1 верёвка"),
		"ремонт бочки просит 1 доску и 1 верёвку", String(_barrel.call("get_prompt", _player)))
	_barrel.set("_smoky_session", false)
	_barrel.call("interact", _player)
	_check(not bool(_barrel.call("is_broken")) and not _barrel.has_meta(Minigame3DBase.META_BROKEN),
		"бочка чинится 1 доской и 1 верёвкой")
	_safe_carry_clear()
	_aim_station = _station
	await process_frame


# ---------------------------------------------------------------------------
# H. Headless: станция берёт auto_result() (quality 0.8 → мёд)
# ---------------------------------------------------------------------------

func _test_headless_auto_result() -> void:
	print("[H. Headless auto_result через interact()]")
	await process_frame
	_drop_game()
	await process_frame
	_check(MinigameBase.is_headless(), "запуск headless (DisplayServer headless)")
	_player.global_position = PLAYER_HOME
	_barrel.set("_smoky_session", false)
	_safe_carry_clear()
	_reset_honey_daily()
	_check(_hutor_script.honey_left() == 1, "дневной лимит мёда до interact: 1")
	_notifications.clear()
	_station.call("interact", _player)
	await process_frame
	_check(_station.get("_minigame") == null and not bool(_station.get("_busy")),
		"headless: interact() не открывает 3D-процесс")
	_check(Minigame3DBase.active() == null, "headless: активного процесса нет")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "headless: лок снят")
	_check(String(_carry.get("carried_item_id")) == "honey",
		"headless: auto_result дал мёд", "в руках: '%s'" % String(_carry.get("carried_item_id")))
	_check(_hutor_script.honey_left() == 0, "headless: дневной лимит израсходован")
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("качество 80%"),
		"headless: тост с качеством 80% (auto_result = 0.8)", str(_notifications))
	_safe_carry_clear()


func _cleanup() -> void:
	_drop_game()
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
