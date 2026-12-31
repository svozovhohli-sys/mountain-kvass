extends SceneTree
## Headless-тесты 3D-процесса «Варка сусла» у котла (BrewingMinigame).
##
## Проверяют контракт MinigameBase/Minigame3DBase, 3D-цели (котёл, кучки ягод и
## трав после урока), ввод ЛКМ/Q и ПКМ/X, круговое помешивание прицелом (1.2–4.5
## рад/с копят прогресс 12 с, быстрее — брызги и штраф до 0.3), добавки из лотка
## до/после флага forage_lesson_done (ItemAccess, замена, возврат), таймер 35 с
## у котла (weak, качество 0, котёл цел) и вдали (взрыв), взрыв при качестве <20%
## вдали, сгорание закладки, поломку котла (1 доска + 1 лом), сохранение в
## WorldState, ремонт [E], авто-мешалку (качество 100%), отмену Esc у котла /
## паузу вдали, блокировку второго станка и headless-путь auto_result.
## Запуск (из корня проекта):
##   godot --headless --path . --script res://tests/minigame_brewing_3d.gd

const DT := 1.0 / 60.0
const TINY := 0.0001
const PLAYER_HOME := Vector3(15.8, 0.0, 21.1)
const STATION_POS := Vector3(15.8, 0.0, 23.5)
const STATION_ID := "stepan_boiler_01"
const FORAGE_FLAG := "forage_lesson_done"
const STIR_RADIUS := 0.2
const STIR_OMEGA := 2.6

## Скрипты грузим в рантайме после await process_frame: в режиме --script
## глобальные автолоады (WorldState/EventBus) ещё не зарегистрированы на момент
## компиляции главного скрипта.
var _boiler_script = null
var _brewing_script = null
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
var _stir_angle := 0.0


func _init() -> void:
	await process_frame
	print("=== Empire of Kvass :: minigame_brewing_3d (варка сусла у котла) ===")
	_ws = root.get_node_or_null("WorldState")
	_bus = root.get_node_or_null("EventBus")
	if _ws == null or _bus == null:
		printerr("RESULT: FAIL (автолоады WorldState/EventBus не найдены)")
		quit(1)
		return
	_boiler_script = load("res://stations/brewing/boiler_station.gd")
	_brewing_script = load("res://ui/minigames/brewing_minigame.gd")
	_oven_script = load("res://stations/milling/oven_station.gd")
	_item_access = load("res://core/item_access.gd")
	if _boiler_script == null or _brewing_script == null or _oven_script == null or _item_access == null:
		printerr("RESULT: FAIL (не загрузились скрипты котла/варки/печи/ItemAccess)")
		quit(1)
		return
	_snapshot = (_ws.call("to_dict") as Dictionary).duplicate(true)
	_bus.connect("notification", _on_notification)
	await _boot_fixture()
	await _test_contract_and_open()
	await _test_circle_stir_ok()
	await _test_splash_and_timeout_near()
	await _test_additives_before_after_flag()
	await _test_auto_stir()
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
	_world.name = "Brewing3dTestWorld"
	root.add_child(_world)

	_layer = Node.new()
	_layer.name = "TestMinigameLayer"
	_layer.add_to_group("minigame_layer")
	root.add_child(_layer)

	_player = Node3D.new()
	_player.name = "Brewing3dTestPlayer"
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
	_station.set("station_id", STATION_ID)
	_station.set("station_name", "Котёл для сусла")
	_station.position = STATION_POS
	_station.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	_world.add_child(_station)
	await process_frame
	await process_frame
	# Охлаждение по реальному времени в тесте не крутим: партию ведём руками.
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


func _set_forage(on: bool) -> void:
	(_ws.get("quest_flags") as Dictionary)[FORAGE_FLAG] = on


func _set_stirrer(on: bool) -> void:
	var machines := _ws.get("machines_built") as Array
	if on and not machines.has("auto_stirrer"):
		machines.append("auto_stirrer")
	elif not on:
		machines.erase("auto_stirrer")


func _count_near(item_id: String) -> int:
	return int(_item_access.count_near(self, _station.global_position, item_id))


## Начать процесс варки через ту же обвязку станции, что и interact(), но
## минуя headless-ветку skip_in_headless/auto_result: механика идёт по-настоящему.
func _start_game(label: String, opts: Dictionary = {}):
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
	_stir_angle = 0.0
	_player.global_position = PLAYER_HOME
	_player.rotation = Vector3.ZERO
	_head.rotation = Vector3.ZERO
	_safe_carry_clear()
	# Чистая партия и чистая площадка у котла.
	for key: String in ["wort_temp", "boil", "boil_quality", "additive"]:
		_ws.batch_quality.erase(key)
	for item: String in ["wort_bucket", "rye_rusks", "water_bucket", "forest_berries",
			"wild_herbs", "boards", "scrap_metal"]:
		_item_access.consume_near(self, _station.global_position, item, 99)
	_set_forage(bool(opts.get("forage", false)))
	_set_stirrer(bool(opts.get("auto_stir", false)))
	if bool(_station.call("is_broken")):
		_check(false, "%s: котёл сломан до старта" % label)
		_ws.apply_intent({
			"action": "set_station", "station_id": STATION_ID,
			"data": {"payload": {"broken": false, "broken_reason": ""}},
		})
	if not bool(_ws.call("try_claim", STATION_ID, 0)):
		_check(false, "%s: лок котла не взят" % label)
		return null
	_item_access.give_near(self, _station.global_position, "rye_rusks", 1, true)
	_item_access.give_near(self, _station.global_position, "water_bucket", 1, true)
	if int(opts.get("berries", 0)) > 0:
		_item_access.give_near(self, _station.global_position, "forest_berries",
			int(opts.get("berries", 0)), true)
	if int(opts.get("herbs", 0)) > 0:
		_item_access.give_near(self, _station.global_position, "wild_herbs",
			int(opts.get("herbs", 0)), true)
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


func _target_world(id: String) -> Vector3:
	match id:
		"pot":
			return _station.to_global(_brewing_script.POT_TARGET)
		"berries":
			return _station.to_global(_brewing_script.BERRY_TARGET)
		"herbs":
			return _station.to_global(_brewing_script.HERB_TARGET)
	return Vector3.ZERO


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


func _hud_bar(hud: Dictionary, label: String) -> Dictionary:
	for bar in (hud.get("bars", []) as Array):
		if bar is Dictionary and String((bar as Dictionary).get("label", "")) == label:
			return bar
	return {}


func _go_far() -> void:
	_player.global_position = _station.global_position + Vector3(0.0, 0.0, 6.0)


## Круговое движение прицела по суслу с угловой скоростью omega (рад/с).
func _stir(omega: float, seconds: float, radius: float = STIR_RADIUS) -> void:
	var n := int(round(seconds / DT))
	for _i in n:
		if _game == null or not is_instance_valid(_game) or not bool(_game.call("is_open")):
			break
		_stir_angle = fposmod(_stir_angle + omega * DT, TAU)
		var local: Vector3 = _brewing_script.POT_CENTER \
			+ Vector3(cos(_stir_angle) * radius, 0.0, sin(_stir_angle) * radius)
		_look_at_world(_station.to_global(local))
		_tick(DT)


func _take_pile(target_id: String) -> void:
	_aim(target_id)
	_click_left()


func _throw_at_pot() -> void:
	_aim("pot")
	_click_left()


# ---------------------------------------------------------------------------
# A. Контракт MinigameBase и открытие 3D-процесса варки у котла
# ---------------------------------------------------------------------------

func _test_contract_and_open() -> void:
	print("[A. Контракт и открытие 3D-процесса варки]")
	var game = await _start_game("contract", {"forage": false})
	if game == null:
		return
	_check(game is MinigameBase, "BrewingMinigame — наследник MinigameBase")
	_check(game is Minigame3DBase, "BrewingMinigame — 3D-процесс (Minigame3DBase)")
	_check(bool(game.call("skip_in_headless")), "skip_in_headless() = true (headless идёт через auto_result)")
	var auto: Dictionary = game.call("auto_result")
	_check(String(auto.get("value", "")) == "ok" and is_equal_approx(float(auto.get("quality", 0.0)), 1.0)
		and is_equal_approx(float(auto.get("progress", 0.0)), 1.0) and String(auto.get("additive", "x")) == "",
		"auto_result() = {value: ok, quality: 1.0, progress: 1.0, additive: \"\"}", str(auto))
	_check(Minigame3DBase.active() == game, "Minigame3DBase.active() возвращает открытый процесс")
	_check(MinigameBase.any_overlay_open(self), "any_overlay_open() видит 3D-процесс")
	_check(game.is_in_group(MinigameBase.OVERLAY_GROUP), "игра в группе ui_overlay")
	_check(_player.get("input_locked") != true, "игрок НЕ заблокирован (камера от первого лица)")
	_check(bool(_ws.call("is_station_locked", STATION_ID)), "котёл занят локом WorldState")
	_check(game.get("station") == _station, "context.station = котёл в мире")
	_check(absf(float(game.get("time_left")) - 35.0) < 0.01 and absf(float(game.get("time_limit")) - 35.0) < 0.01,
		"таймер стартует с 35 с", "left=%.2f limit=%.2f" % [float(game.get("time_left")), float(game.get("time_limit"))])
	var root_3d: Node = _station.get_node_or_null("Minigame3DWorld")
	_check(root_3d != null and root_3d.get_meta(Minigame3DBase.META_WORLD, false),
		"3D-объекты процесса живут на котле (Minigame3DWorld)")
	_check(game.get("_pot_ring") != null, "процедурный обод котла")
	_check(game.get("_wort_mesh") != null and game.get("_wort_mat") != null, "процедурная поверхность сусла")
	_check(game.get("_spoon_node") != null, "процедурная деревянная ложка")
	_check((game.get("_bubbles") as Array).size() == 6, "пузыри на поверхности сусла (6)")
	_check(game.get("_steam") != null, "пар над котлом (AmbientFx.steam)")
	# До урока бабки Нины лотка нет вовсе: ни столика, ни кучек, ни целей.
	_check(game.get("_tray_node") == null and game.get("_berry_pile") == null and game.get("_herb_pile") == null,
		"до урока бабки Нины лоток добавок не построен")
	var targets: Dictionary = game.get("_targets")
	_check(targets.has("pot") and not targets.has("berries") and not targets.has("herbs"),
		"цели прицела: только котёл (ягод/трав нет)")
	var hud: Dictionary = game.call("hud_state")
	_check(String(hud.get("title", "")) == "Варка сусла", "HUD: название «Варка сусла»", String(hud.get("title", "")))
	var bars: Array = hud.get("bars", [])
	_check(bars.size() == 3, "HUD: 3 шкалы до урока (прогресс/темп/качество)", str(bars.size()))
	var speed_bar := _hud_bar(hud, "ТЕМП")
	_check(speed_bar.has("lo") and speed_bar.has("hi") and is_equal_approx(float(speed_bar.get("lo", 0.0)), 1.2 / 6.0)
		and is_equal_approx(float(speed_bar.get("hi", 0.0)), 4.5 / 6.0),
		"шкала ТЕМП: границы спокойного коридора 1.2–4.5 рад/с", str(speed_bar))
	_check(not _hud_bar(hud, "ДОБАВКА").has("label") and not _hud_bar(hud, "ПРОГРЕСС").is_empty(),
		"HUD: нет шкалы ДОБАВКА до урока, ПРОГРЕСС есть")
	var pin: Dictionary = game.call("pin_state")
	_check(String(pin.get("text", "")).contains("Варка сусла") and (pin.get("anchor") as Vector3) != Vector3.ZERO,
		"3D-бирка: текст и мировая точка привязки")
	# Прицел: котёл.
	_aim("pot")
	_check(String(game.get("aimed_id")) == "pot", "прицел наведён на котёл (aimed=%s)" % String(game.get("aimed_id")))
	var prompt := String(game.call("prompt_text"))
	_check(prompt.contains("кругу") and prompt.contains("ЛКМ/Q"), "подсказка при наведении на котёл", prompt)
	_look_at_world(_target_world("berries"))
	_tick(TINY)
	_check(String(game.get("aimed_id")) == "", "до урока кучка ягод не ловится прицелом (aimed='%s')" % String(game.get("aimed_id")))
	var idle_prompt := String(game.call("prompt_text"))
	_check(idle_prompt.contains("Esc") and not idle_prompt.contains("ягод") and not idle_prompt.contains("лоток"),
		"подсказка по умолчанию зовёт к котлу и Esc, без намёков на добавки", idle_prompt)
	# Отмена у котла — станция цела, партия не тронута.
	_aim("pot")
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0, "Esc у котла: cancelled() один раз, finished() нет",
		"cancel=%d fin=%d" % [_cancel_count, _fin_count])
	_check(Minigame3DBase.active() == null, "после отмены активного процесса нет")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "лок котла снят после отмены")
	_check(not bool(_station.call("is_broken")), "после отмены котёл цел")
	_check(not _ws.batch_quality.has("boil") and _count_near("rye_rusks") == 1 and _count_near("water_bucket") == 1,
		"после отмены закладка на месте, партия не сварена")


# ---------------------------------------------------------------------------
# B. Круговое помешивание прицелом: прогресс 12 с, успех ok
# ---------------------------------------------------------------------------

func _test_circle_stir_ok() -> void:
	print("[B. Круговое помешивание прицелом и успешная варка]")
	var game = await _start_game("rules")
	if game == null:
		return
	_check(absf(float(_brewing_script.CALM_MIN_SPEED) - 1.2) < 0.001
		and absf(float(_brewing_script.CALM_MAX_SPEED) - 4.5) < 0.001,
		"коридор спокойной угловой скорости 1.2–4.5 рад/с")
	_check(absf(float(_brewing_script.CALM_NEED) - 12.0) < 0.001, "прогресс копится 12 с ровного помешивания")
	# Без удержания прогресс не растёт.
	_aim("pot")
	_ticks(30)
	_check(float(game.get("_progress")) == 0.0, "без зажатой ЛКМ/Q прогресс не растёт")
	# Зажали ЛКМ на котле и водим прицел по кругу 2.6 рад/с.
	_aim("pot")
	_mouse(MOUSE_BUTTON_LEFT, true)
	_check(bool(game.get("_stir_hold")), "ЛКМ на котле включает помешивание")
	_stir(STIR_OMEGA, 1.0)
	var p1 := float(game.get("_progress"))
	_check(p1 > 0.04 and p1 < 0.11, "за 1 с ровного круга прогресс ≈ 1/12 (%.3f)" % p1)
	var speed := float(game.get("_speed"))
	_check(speed > 1.8 and speed < 3.4, "угловая скорость прицела измерена ≈ 2.6 рад/с (%.2f)" % speed)
	_check(float(game.get("_splash_penalty")) == 0.0, "на ровном круге брызг нет")
	var hud: Dictionary = game.call("hud_state")
	_check(String(_hud_bar(hud, "ПРОГРЕСС").get("text", "")) == "%d%%" % int(round(p1 * 100.0)),
		"HUD ПРОГРЕСС показывает набранный процент", str(_hud_bar(hud, "ПРОГРЕСС")))
	_check(String(hud.get("status", "")).contains("Ровно"), "статус: «Ровно…»", String(hud.get("status", "")))
	# Довести до готовности.
	var guard := 0
	while _fin_count == 0 and guard < 60 * 14:
		guard += 1
		_stir(STIR_OMEGA, 1.0 / 60.0)
	_mouse(MOUSE_BUTTON_LEFT, false)
	_check(_fin_count == 1 and _cancel_count == 0 and _broken_infos.is_empty(),
		"прогресс заполнен: finished() один раз, без отмен и поломок",
		"fin=%d cancel=%d broken=%d" % [_fin_count, _cancel_count, _broken_infos.size()])
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "ok" and is_equal_approx(float(res.get("quality", 0.0)), 1.0)
		and is_equal_approx(float(res.get("progress", 0.0)), 1.0) and String(res.get("additive", "x")) == "",
		"успех: {value: ok, quality: 1.0, progress: 1.0, additive: \"\"}", str(res))
	_check(_sim >= 12.0 and _sim < 14.0, "на готовность ушло ≈ 12 с (%.2f с)" % _sim)
	_check(_game_closed() and Minigame3DBase.active() == null, "успех: процесс закрыт")
	await process_frame
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "успех: лок котла снят")
	_check(not bool(_station.call("is_broken")), "успех: котёл цел")
	_check(String(_ws.batch_quality.get("boil", "")) == "ok"
		and is_equal_approx(float(_ws.batch_quality.get("boil_quality", 0.0)), 1.0),
		"станция сохранила boil=ok, boil_quality=1.0", str(_ws.batch_quality))
	_check(is_equal_approx(float(_station.call("wort_temp")), 90.0), "свежее сусло 90 °C", "%.1f" % float(_station.call("wort_temp")))
	_check(_count_near("rye_rusks") == 0 and _count_near("water_bucket") == 0, "сухари и вода списаны")
	_check(_count_near("wort_bucket") >= 1, "сусло выдано в мир (ведро сусла)", str(_count_near("wort_bucket")))
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("Сусло готово"),
		"уведомление «Сусло готово…»", str(_notifications))
	_cleanup_wort()


func _cleanup_wort() -> void:
	_item_access.consume_near(self, _station.global_position, "wort_bucket", 99)


# ---------------------------------------------------------------------------
# C. Брызги: быстрое кручение, штраф до 0.3; таймер у котла → weak, качество 0
# ---------------------------------------------------------------------------

func _test_splash_and_timeout_near() -> void:
	print("[C. Брызги и штраф до 0.3; таймер истёк у котла → weak, качество 0]")
	var game = await _start_game("splash")
	if game == null:
		return
	_aim("pot")
	_mouse(MOUSE_BUTTON_LEFT, true)
	_stir(12.0, 1.2)
	var pen1 := float(game.get("_splash_penalty"))
	_check(pen1 > 0.015 and pen1 <= 0.3, "быстрое кручение 12 рад/с даёт штраф за брызги (%.3f)" % pen1)
	_check(float(game.get("_flash")) > 0.0, "вспышка «Брызги!» активна")
	_check((game.get("_fx") as Array).size() > 0, "капли брызг летят в 3D-мире")
	_check(String(game.call("hud_state").get("status", "")).contains("Брызги"), "статус: «Брызги!…»",
		String(game.call("hud_state").get("status", "")))
	# Крутим быстро до упора штрафа.
	_stir(12.0, 16.0)
	_check(absf(float(game.get("_splash_penalty")) - 0.3) < 0.0001,
		"штраф за брызги упирается в 0.3 (%.3f)" % float(game.get("_splash_penalty")))
	_check(_fin_count == 0 and _broken_infos.is_empty(), "быстрое кручение у котла не рвёт процесс")
	_mouse(MOUSE_BUTTON_LEFT, false)
	_aim("pot")
	# Досидеть до конца таймера у котла.
	var guard := 0
	while _fin_count == 0 and guard < 60 * 20:
		guard += 1
		_tick(DT)
	_check(_fin_count == 1 and _cancel_count == 0 and _broken_infos.is_empty(),
		"таймер у котла: finished() один раз, без поломки",
		"fin=%d cancel=%d broken=%d" % [_fin_count, _cancel_count, _broken_infos.size()])
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "weak", "таймер у котла: value=weak", str(res))
	_check(float(res.get("quality", 1.0)) == 0.0, "таймер у котла: качество 0", str(res))
	_check(res.has("progress") and res.has("additive") and float(res.get("progress", 1.0)) < 0.05,
		"таймер у котла: формат {value, quality, progress, additive}, прогресс мал", str(res))
	_check(_game_closed() and Minigame3DBase.active() == null, "таймер у котла: процесс закрыт")
	await process_frame
	_check(not bool(_station.call("is_broken")) and not bool(_station.call("is_burnout_broken")),
		"таймер у котла: котёл цел, поломки нет")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "таймер у котла: лок снят")
	_check(String(_ws.batch_quality.get("boil", "")) == "weak"
		and float(_ws.batch_quality.get("boil_quality", 1.0)) == 0.0,
		"станция применила weak с качеством 0", str(_ws.batch_quality))
	_check(_count_near("rye_rusks") == 0 and _count_near("water_bucket") == 0 and _count_near("wort_bucket") >= 1,
		"таймер у котла: закладка ушла в слабое сусло")
	_cleanup_wort()


# ---------------------------------------------------------------------------
# D. Добавки: лоток до/после forage_lesson_done, ItemAccess, замена, возврат
# ---------------------------------------------------------------------------

func _test_additives_before_after_flag() -> void:
	print("[D. Лоток добавок до/после урока, ItemAccess, замена и возврат]")
	# 1) Флаг снят: лотка нет, взять нечего.
	var game = await _start_game("tray-locked", {"forage": false, "berries": 1})
	if game == null:
		return
	_take_pile("berries")
	_check(String(game.get("_held_item")) == "" and String(game.get("_additive")) == "" and game.get("_tray_node") == null,
		"без флага урока лоток не работает и не строится")
	_aim("pot")
	_press_escape()
	_check(_cancel_count == 1, "отмена игры без лотка")

	# 2) Флаг есть, но ягод при себе нет: кучка есть, взять нельзя — подсказка.
	game = await _start_game("tray-empty", {"forage": true})
	if game == null:
		return
	_check(game.get("_tray_node") != null and game.get("_berry_pile") != null and game.get("_herb_pile") != null,
		"после урока лоток построен (столик, кучки ягод и трав)")
	var targets: Dictionary = game.get("_targets")
	_check(targets.has("berries") and targets.has("herbs"), "после урока цели «ягоды» и «травы» доступны")
	var hud: Dictionary = game.call("hud_state")
	_check((hud.get("bars", []) as Array).size() == 4 and _hud_bar(hud, "ДОБАВКА").has("label"),
		"HUD: 4 шкалы, добавлена ДОБАВКА", str((hud.get("bars", []) as Array).size()))
	_aim("berries")
	_check(String(game.get("aimed_id")) == "berries", "прицел на кучке ягод (aimed=%s)" % String(game.get("aimed_id")))
	_check(String(game.call("prompt_text")).contains("нет"), "подсказка: ягод нет при себе", String(game.call("prompt_text")))
	_click_left()
	_check(String(game.get("_held_item")) == "", "без ягод в руках/тачке/кузове взять нельзя")
	_check(String(game.call("hud_state").get("status", "")).contains("Нет:"), "сообщение «Нет: ягоды…»",
		String(game.call("hud_state").get("status", "")))
	_press_escape()

	# 3) Ягоды в руках (физический ItemAccess, не инвентарь): взять → бросить в котёл.
	game = await _start_game("tray-berries", {"forage": true, "berries": 1})
	if game == null:
		return
	_check(int(game.call("_additive_count", "forest_berries")) == 1, "лоток считает ягоду через ItemAccess")
	_check(int(_ws.get_item_count("forest_berries")) == 0, "в невидимом инвентаре ягод нет — только физический предмет")
	_aim("berries")
	_check(String(game.call("prompt_text")).contains("Взять ягоды"), "подсказка: [ЛКМ/Q] Взять ягоды",
		String(game.call("prompt_text")))
	_click_left()
	_check(String(game.get("_held_item")) == "forest_berries", "ЛКМ по кучке берёт ягоды в руку")
	var carry_node = (game.get("_carry_nodes") as Dictionary).get("forest_berries")
	_check(carry_node != null and (carry_node as Node3D).visible, "ягоды левитируют перед камерой")
	_aim("pot")
	_check(String(game.call("prompt_text")).contains("Бросить ягоды"), "подсказка: бросить ягоды в котёл",
		String(game.call("prompt_text")))
	_click_left()
	_check(String(game.get("_held_item")) == "" and (game.get("_flying") as Array).size() == 1,
		"ЛКМ по котлу бросает ягоды (полёт по дуге)")
	_ticks(25)
	_check(String(game.get("_additive")) == "berry" and (game.get("_flying") as Array).is_empty(),
		"ягоды упали в котёл: additive=berry")
	_check(float(game.get("_splash_left")) > 0.0 and (game.get("_fx") as Array).size() > 0,
		"всплеск от добавки: капли и пузыри")
	_check(String(_hud_bar(game.call("hud_state"), "ДОБАВКА").get("text", "")) == "Ягоды",
		"HUD ДОБАВКА = Ягоды")
	# Травы: взять, вернуть ПКМ, затем заменить ягоду травами.
	_item_access.give_near(self, _station.global_position, "wild_herbs", 1, true)
	_take_pile("herbs")
	_check(String(game.get("_held_item")) == "wild_herbs", "ЛКМ по кучке берёт травы")
	_click_right()
	_check(String(game.get("_held_item")) == "" and String(game.get("_additive")) == "berry",
		"ПКМ возвращает травы, добавка в котле не меняется")
	_aim("herbs")
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	_check(String(game.get("_held_item")) == "wild_herbs", "Q по кучке трав берёт их (дубль ЛКМ)")
	_aim("pot")
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	_check(String(game.get("_held_item")) == "" and (game.get("_flying") as Array).size() == 1,
		"Q по котлу бросает травы")
	_ticks(25)
	_check(String(game.get("_additive")) == "herbal", "травы заменили ягоды в котле: additive=herbal")
	_check(String(game.call("hud_state").get("status", "")).contains("заменена"), "сообщение о замене добавки",
		String(game.call("hud_state").get("status", "")))
	# Довариваем с травами до успеха.
	_aim("pot")
	_mouse(MOUSE_BUTTON_LEFT, true)
	var guard := 0
	while _fin_count == 0 and guard < 60 * 14:
		guard += 1
		_stir(STIR_OMEGA, 1.0 / 60.0)
	_mouse(MOUSE_BUTTON_LEFT, false)
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(_fin_count == 1 and String(res.get("value", "")) == "ok"
		and String(res.get("additive", "")) == "herbal" and is_equal_approx(float(res.get("quality", 0.0)), 1.0),
		"успех с добавкой: {value: ok, quality: 1.0, progress: 1.0, additive: herbal}", str(res))
	await process_frame
	_check(String(_ws.batch_quality.get("additive", "")) == "herbal"
		and String(_ws.batch_quality.get("boil", "")) == "ok"
		and is_equal_approx(float(_ws.batch_quality.get("boil_quality", 0.0)), 1.0),
		"станция сохранила boil=ok, boil_quality=1.0, additive=herbal", str(_ws.batch_quality))
	_check(_count_near("wild_herbs") == 0, "списаны травы (последняя добавка)")
	_check(_count_near("forest_berries") == 1, "ягоды остались: заменённая добавка не списывается")
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("травяное сусло"),
		"уведомление «Сварено травяное сусло!»", str(_notifications))
	_cleanup_wort()

	# 4) Бросок отпусканием ЛКМ над котлом (взял на кучке — перевёл прицел — отпустил).
	game = await _start_game("tray-release", {"forage": true, "berries": 1})
	if game == null:
		return
	_aim("berries")
	_mouse(MOUSE_BUTTON_LEFT, true)
	_check(String(game.get("_held_item")) == "forest_berries", "ягоды взяты нажатием на кучке")
	_aim("pot")
	_mouse(MOUSE_BUTTON_LEFT, false)
	_check(String(game.get("_held_item")) == "" and (game.get("_flying") as Array).size() == 1,
		"отпускание ЛКМ над котлом бросает ягоды")
	_ticks(25)
	_check(String(game.get("_additive")) == "berry", "ягоды в котле после броска отпусканием")
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0, "отмена партии с добавкой без результата")


# ---------------------------------------------------------------------------
# E. Авто-мешалка: авто-помешивание, качество 100%, завершение само
# ---------------------------------------------------------------------------

func _test_auto_stir() -> void:
	print("[E. Авто-мешалка: авто-помешивание и качество 100%]")
	var game = await _start_game("auto", {"auto_stir": true, "forage": true, "berries": 1})
	if game == null:
		return
	var hud: Dictionary = game.call("hud_state")
	_check(String(_hud_bar(hud, "ТЕМП").get("text", "")) == "авто", "HUD ТЕМП = авто", str(_hud_bar(hud, "ТЕМП")))
	_check(String(hud.get("hint", "")).contains("Мешалка"), "подсказка: мешалка крутится сама", String(hud.get("hint", "")))
	_aim("pot")
	_check(String(game.call("prompt_text")).contains("мешалка"), "подсказка на котле: мешалка крутится сама",
		String(game.call("prompt_text")))
	_ticks(360)
	var p := float(game.get("_progress"))
	_check(p > 0.48 and p < 0.52, "за 6 с авто-помешивания прогресс ≈ 50%% (%.3f)" % p)
	_check(float(game.get("_splash_penalty")) == 0.0 and float(game.get("_speed")) > 1.2 and float(game.get("_speed")) < 4.5,
		"авто-ложка крутится в спокойном коридоре, брызг нет")
	_check(_fin_count == 0, "на 6 с партия ещё идёт")
	# Добавку можно закинуть, пока мешалка работает.
	_take_pile("berries")
	_throw_at_pot()
	_ticks(25)
	_check(String(game.get("_additive")) == "berry", "добавка закинута во время авто-помешивания")
	var guard := 0
	while _fin_count == 0 and guard < 60 * 8:
		guard += 1
		_tick(DT)
	_check(_fin_count == 1 and _cancel_count == 0 and _broken_infos.is_empty(),
		"авто-варка завершилась сама: finished() один раз, без поломок")
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "ok" and is_equal_approx(float(res.get("quality", 0.0)), 1.0)
		and is_equal_approx(float(res.get("progress", 0.0)), 1.0) and String(res.get("additive", "")) == "berry",
		"авто-итог: {value: ok, quality: 1.0, progress: 1.0, additive: berry}", str(res))
	_check(_sim < 13.0, "авто-варка укладывается в ~12 с (%.2f с)" % _sim)
	await process_frame
	_check(not bool(_station.call("is_broken")), "авто-варка: котёл цел")
	_check(String(_ws.batch_quality.get("boil", "")) == "ok"
		and is_equal_approx(float(_ws.batch_quality.get("boil_quality", 0.0)), 1.0)
		and String(_ws.batch_quality.get("additive", "")) == "berry",
		"станция сохранила boil=ok, boil_quality=1.0, additive=berry", str(_ws.batch_quality))
	_check(not _ws.batch_quality.has("wort_temp") and not bool(_station.call("is_wort_hot")),
		"с мешалкой сусло не горячее (охлаждение не нужно)")
	_check(_count_near("forest_berries") == 0 and _count_near("wort_bucket") >= 1, "ягоды списаны, сусло выдано")
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("ягодное сусло"),
		"уведомление «Сварено ягодное сусло!»", str(_notifications))
	_cleanup_wort()

	# Авто без добавок: чистое качество 100%, additive="", мешалка обдула сусло.
	game = await _start_game("auto-plain", {"auto_stir": true})
	if game == null:
		return
	_ticks(60 * 13)
	var res2: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(_fin_count == 1 and String(res2.get("value", "")) == "ok"
		and is_equal_approx(float(res2.get("quality", 0.0)), 1.0)
		and is_equal_approx(float(res2.get("progress", 0.0)), 1.0) and String(res2.get("additive", "")) == "",
		"авто без добавок: ok, качество 100%, additive=\"\"", str(res2))
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("Мешалка"),
		"уведомление «Мешалка размешала и обдула сусло…»", str(_notifications))
	_cleanup_wort()


# ---------------------------------------------------------------------------
# G. Взрыв вдали при качестве <20%: поломка, закладка сгорает, ремонт 1 доска + 1 лом
# ---------------------------------------------------------------------------

func _test_explosion_quality_far_and_repair() -> void:
	print("[G. Взрыв вдали (качество <20%), сгорание закладки, поломка и ремонт]")
	var game = await _start_game("explode-quality", {"forage": true, "berries": 1})
	if game == null:
		return
	# Ягоды в котле (ещё не списаны — boil() не вызывался), затем уходим.
	_take_pile("berries")
	_throw_at_pot()
	_ticks(25)
	_check(String(game.get("_additive")) == "berry", "ягоды в котле до взрыва")
	_check(_count_near("rye_rusks") == 1 and _count_near("water_bucket") == 1 and _count_near("forest_berries") == 1,
		"закладка у котла до взрыва: 1 сухарь, 1 вода, 1 ягоды")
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
	_check(bool(_station.call("is_broken")) and bool(_station.call("is_burnout_broken")),
		"котёл помечен сломанным (burnout) в WorldState")
	_check(_station.has_meta(Minigame3DBase.META_BROKEN), "визуал поломки на котле (перекос/гарь/дым)")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "лок котла снят после взрыва")
	_check(_count_near("rye_rusks") == 0 and _count_near("water_bucket") == 0 and _count_near("forest_berries") == 0,
		"закладка сгорела: сухари, вода и добавка списаны",
		"rusks=%d water=%d berries=%d" % [_count_near("rye_rusks"), _count_near("water_bucket"), _count_near("forest_berries")])
	_check(_count_near("wort_bucket") == 0 and not bool(_carry.call("is_carrying")),
		"сусло не выдано, руки пусты")
	_check(not _ws.batch_quality.has("wort_temp") and not _ws.batch_quality.has("boil")
		and not _ws.batch_quality.has("boil_quality") and not _ws.batch_quality.has("additive"),
		"партия в batch_quality очищена", str(_ws.batch_quality))
	_check(String(_station.call("world_pin_text")) == "Сломано: 1 доска, 1 лом",
		"3D-бирка сломанного котла: «Сломано: 1 доска, 1 лом»", String(_station.call("world_pin_text")))
	var prompt := String(_station.call("get_prompt", _player))
	_check(prompt.contains("Починить котёл") and prompt.contains("нужно"),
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
	# Выдаём 1 доску и 1 лом.
	_item_access.give_near(self, _station.global_position, "boards", 1, true)
	_item_access.give_near(self, _station.global_position, "scrap_metal", 1, true)
	_check(_count_near("boards") == 1 and _count_near("scrap_metal") == 1, "материалы рядом: 1 доска + 1 лом")
	_check(String(_station.call("get_prompt", _player)).contains("[E] Починить котёл — 1 доска, 1 лом"),
		"подсказка ремонта с материалами", String(_station.call("get_prompt", _player)))
	_station.call("interact", _player)
	_check(not bool(_station.call("is_broken")) and not _station.has_meta(Minigame3DBase.META_BROKEN),
		"[E] с доской и ломом чинит котёл, визуал поломки снят")
	_check(_count_near("boards") == 0 and _count_near("scrap_metal") == 0, "1 доска и 1 лом списаны")
	_check(String(_station.call("world_pin_text")).is_empty(), "бирка «Сломано» исчезла после ремонта")
	_check(not String(_station.call("get_prompt", _player)).contains("Починить"), "подсказка снова не про ремонт")
	await process_frame


# ---------------------------------------------------------------------------
# H. Таймер истёк вдали → взрыв; поломка в сейве; ремонт после загрузки
# ---------------------------------------------------------------------------

func _test_explosion_timeout_far_and_persist() -> void:
	print("[H. Таймер истёк вдали → взрыв; поломка в сейве]")
	var game = await _start_game("explode-timeout")
	if game == null:
		return
	# Намешиваем >= 20% качества, чтобы взрыв случился именно по таймеру.
	_aim("pot")
	_mouse(MOUSE_BUTTON_LEFT, true)
	_stir(STIR_OMEGA, 3.4)
	_mouse(MOUSE_BUTTON_LEFT, false)
	_check(float(game.get("_progress")) >= 0.22 and float(game.call("_quality")) >= 0.2,
		"качество перед уходом >= 20%% (прогресс %.2f, качество %.2f)" % [
			float(game.get("_progress")), float(game.call("_quality"))])
	game.set("time_left", 0.25)
	_go_far()
	_ticks(20)
	_check(_broken_infos.size() == 1 and String((_broken_infos[0] as Dictionary).get("reason", "")) == "timeout",
		"таймер истёк вдали → взрыв (reason=timeout)", "broken=%d %s" % [_broken_infos.size(), str(_broken_infos)])
	_check(_fin_count == 0 and _cancel_count == 0 and _game_closed(), "взрыв по таймеру: finished нет, процесс закрыт")
	_check(bool(_station.call("is_broken")) and bool(_station.call("is_burnout_broken")), "котёл сломан (burnout)")
	_check(_station.has_meta(Minigame3DBase.META_BROKEN), "визуал поломки на котле")
	_check(_count_near("rye_rusks") == 0 and _count_near("water_bucket") == 0,
		"непотраченная закладка сгорела (сухари и вода)")
	_check(_count_near("wort_bucket") == 0 and not _ws.batch_quality.has("boil")
		and not _ws.batch_quality.has("boil_quality"), "сусло не сварено, партия очищена")
	# Поломка уезжает в сейв через stations[].payload.
	var data: Dictionary = _ws.call("to_dict")
	var saved_boiler: Dictionary = {}
	for entry in data.get("stations", []):
		if entry is Dictionary and String(entry.get("id", "")) == STATION_ID:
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
	_check(not bool(_ws.call("is_station_locked", STATION_ID)) and not bool(_station.call("is_broken")),
		"после отмены лок снят, котёл цел")
	_check(not _ws.batch_quality.has("boil") and _count_near("rye_rusks") == 1 and _count_near("water_bucket") == 1,
		"отмена не тронула закладку и партию")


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
	_check(Minigame3DBase.active() == game, "процесс варки продолжается")
	oven.queue_free()
	_player.global_position = PLAYER_HOME
	_tick(DT)
	_press_escape()
	_check(_cancel_count == 1, "отмена процесса варки")
	await process_frame


# ---------------------------------------------------------------------------
# K. Headless/auto_result: [E] на котле без окна варит сусло по auto_result
# ---------------------------------------------------------------------------

func _test_headless_auto_result() -> void:
	print("[K. Headless-путь: interact() → auto_result → boil(ok, 1.0, \"\")]")
	if _game != null and is_instance_valid(_game):
		if bool(_game.call("is_open")):
			_game.call("cancel")
		_game.free()
		_game = null
	await process_frame
	await process_frame
	_player.global_position = PLAYER_HOME
	_player.rotation = Vector3.ZERO
	_head.rotation = Vector3.ZERO
	_safe_carry_clear()
	_set_stirrer(false)
	_set_forage(false)
	for key: String in ["wort_temp", "boil", "boil_quality", "additive"]:
		_ws.batch_quality.erase(key)
	for item: String in ["wort_bucket", "rye_rusks", "water_bucket"]:
		_item_access.consume_near(self, _station.global_position, item, 99)
	_item_access.give_near(self, _station.global_position, "rye_rusks", 1, true)
	_item_access.give_near(self, _station.global_position, "water_bucket", 1, true)
	_notifications.clear()
	_check(MinigameBase.is_headless(), "прогон headless (DisplayServer = headless)")
	_station.call("interact", _player)
	_check(String(_ws.batch_quality.get("boil", "")) == "ok"
		and is_equal_approx(float(_ws.batch_quality.get("boil_quality", 0.0)), 1.0),
		"headless: boil=ok, boil_quality=1.0", str(_ws.batch_quality))
	_check(is_equal_approx(float(_station.call("wort_temp")), 90.0),
		"headless: сусло 90 °C (%.1f)" % float(_station.call("wort_temp")))
	_check(_count_near("rye_rusks") == 0 and _count_near("water_bucket") == 0 and _count_near("wort_bucket") >= 1,
		"headless: закладка списана, сусло выдано")
	_check(_station.get("_minigame") == null and not bool(_station.get("_busy")), "headless: 3D-процесс не открывался")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "headless: лок котла снят")
	_check(Minigame3DBase.active() == null, "headless: активного 3D-процесса нет")
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("Сусло готово"),
		"headless: уведомление «Сусло готово…»", str(_notifications))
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
