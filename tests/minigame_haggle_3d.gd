extends SceneTree
## Headless-тесты 3D-торга с покупателем (HaggleMinigame, `Minigame3DBase`).
##
## Проверяют контракт и 3D-сцену у прилавка (покупатель/бутылка/мешок/монеты/
## шкала), зоны и цены walked/ok/good (85/100/125), остановку Пробелом/ЛКМ/
## jump/ui_accept, второй нажим «Забрать выручку», рост скорости за отскок,
## таймер 25 с (у прилавка и вдали — уход без сделки без поломок), Esc,
## а также интеграцию с ShopUi: скрытие 2D-окна лавки, списание бутылки,
## деньги, следующий клиент, повторный торг и мгновенная продажа с кассой.
## Запуск (из корня проекта):
##   godot --headless --path . --script res://tests/minigame_haggle_3d.gd

const DT := 1.0 / 60.0

var _haggle_script = null
var _shop_script = null
var _carry_script = null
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

## Прилавок «Лавки города» (CitySalesShop) и игрок перед ним со стороны дороги.
const STATION_POS := Vector3(146.0, 0.0, 66.5)
const PLAYER_HOME := Vector3(145.28, 0.0, 63.0)


class FakePlayer extends Node3D:
	var input_locked := false

	func set_input_locked(value: bool) -> void:
		input_locked = value


func _init() -> void:
	await process_frame
	print("=== Empire of Kvass :: minigame_haggle_3d (торг у прилавка) ===")
	_ws = root.get_node_or_null("WorldState")
	_bus = root.get_node_or_null("EventBus")
	if _ws == null or _bus == null:
		printerr("RESULT: FAIL (автолоады WorldState/EventBus не найдены)")
		quit(1)
		return
	_haggle_script = load("res://ui/haggle_minigame.gd")
	_shop_script = load("res://ui/shop_ui.gd")
	_carry_script = load("res://entities/player/carry_component.gd")
	if _haggle_script == null or _shop_script == null or _carry_script == null:
		printerr("RESULT: FAIL (не загрузились скрипты торга/лавки/рук)")
		quit(1)
		return
	_snapshot = (_ws.call("to_dict") as Dictionary).duplicate(true)
	await _boot_fixture()
	await _test_contract_and_open()
	await _test_stop_zones_and_results()
	await _test_speed_and_bounce()
	await _test_timer_and_away()
	await _test_esc_near_far()
	await _test_shopui_integration()
	_cleanup()
	print("--- Итог: %d проверок, %d провалов ---" % [_checks, _fails])
	print("RESULT: %s" % ("PASS" if _fails == 0 else "FAIL"))
	quit(0 if _fails == 0 else 1)


# ---------------------------------------------------------------------------
# Фикстура: мир, прилавок, игрок с камерой и руками, слой мини-игр
# ---------------------------------------------------------------------------

func _boot_fixture() -> void:
	_world = Node3D.new()
	_world.name = "Haggle3dTestWorld"
	root.add_child(_world)

	_layer = Node.new()
	_layer.name = "Haggle3dTestLayer"
	_layer.add_to_group("minigame_layer")
	root.add_child(_layer)

	_player = FakePlayer.new()
	_player.name = "Haggle3dTestPlayer"
	_player.add_to_group("player")
	_player.position = PLAYER_HOME
	_carry = _carry_script.new()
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

	_station = Node3D.new()
	_station.name = "CityShopTest"
	_station.position = STATION_POS
	_world.add_child(_station)
	await process_frame
	await process_frame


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


func _reset_counters() -> void:
	_fin_results.clear()
	_fin_count = 0
	_cancel_count = 0
	_broken_infos.clear()


func _attach_counters(game) -> void:
	game.finished.connect(_on_finished)
	game.cancelled.connect(_on_cancelled)
	game.broken.connect(_on_broken)


func _stop_game() -> void:
	if _game != null and is_instance_valid(_game):
		if bool(_game.call("is_open")):
			_game.call("cancel")
		_game.free()
	_game = null


## Прямой запуск 3D-торга у прилавка (без ShopUi), как станция запускает игру.
func _start_direct(_label: String, base_price: int = 100, speed: float = 1.05, seed: int = -1):
	_stop_game()
	await process_frame
	_reset_counters()
	_player.global_position = PLAYER_HOME
	_player.rotation = Vector3.ZERO
	_player.set("input_locked", false)
	_head.rotation = Vector3.ZERO
	var game = _haggle_script.new()
	game.finished.connect(_on_finished)
	game.cancelled.connect(_on_cancelled)
	game.broken.connect(_on_broken)
	_layer.add_child(game)
	var ctx := {
		"base_price": base_price,
		"speed": speed,
		"title": "Торг: Тест",
		"station": _station,
		"station_id": "shop_city_sales",
		"station_name": "Лавка города",
	}
	if seed >= 0:
		ctx["zone_seed"] = seed
	game.open(ctx)
	game.set_process(false)
	_game = game
	return game


func _tick(dt: float = DT) -> void:
	if _game == null or not is_instance_valid(_game):
		return
	if not bool(_game.call("is_open")):
		return
	_game.call("_process", dt)


func _ticks(count: int, dt: float = DT) -> void:
	for _i in count:
		if _game == null or not is_instance_valid(_game) or not bool(_game.call("is_open")):
			return
		_tick(dt)


func _game_closed() -> bool:
	return _game == null or not is_instance_valid(_game) or not bool(_game.call("is_open"))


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


func _press_space() -> void:
	_press_key(KEY_SPACE)


func _press_escape() -> void:
	_press_key(KEY_ESCAPE)


func _action(action_name: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action_name
	ev.pressed = true
	if _game != null and is_instance_valid(_game):
		_game.call("_unhandled_input", ev)


## Крутить ползунок, пока он не окажется в зоне value.
func _run_until_zone(game, value: String, max_ticks: int = 4000) -> bool:
	var guard := 0
	while guard < max_ticks:
		if not is_instance_valid(game) or not bool(game.call("is_open")):
			return false
		if not bool(game.get("_moving")):
			return false
		var zone: Dictionary = game.call("zone_at", float(game.get("_position")))
		if String(zone.get("value", "")) == value:
			return true
		_tick(DT)
		guard += 1
	return false


func _find_zone(game, value: String) -> Dictionary:
	var zones: Array = game.get("ZONES")
	for zone in zones:
		if zone is Dictionary and String((zone as Dictionary).get("value", "")) == value:
			return zone
	return {}


# ---------------------------------------------------------------------------
# A. Контракт Minigame3DBase и 3D-сцена у прилавка
# ---------------------------------------------------------------------------

func _test_contract_and_open() -> void:
	print("[A. Контракт и открытие 3D-торга у прилавка]")
	var fresh = _haggle_script.new()
	_check(fresh is Minigame3DBase, "HaggleMinigame — наследник Minigame3DBase")
	_check(bool(fresh.call("skip_in_headless")), "skip_in_headless() = true")
	var auto: Dictionary = fresh.call("auto_result")
	_check(String(auto.get("zone", "")) == "ok" and String(auto.get("label", "")) == "Обычная цена",
		"auto_result() = зона ok", str(auto))
	_check(absf(float(_haggle_script.TIME_LIMIT) - 25.0) < 0.001, "TIME_LIMIT = 25 с")
	_check(absf(float(_haggle_script.multiplier_for("good")) - 1.25) < 0.001
		and absf(float(_haggle_script.multiplier_for("ok")) - 1.0) < 0.001
		and absf(float(_haggle_script.multiplier_for("walked")) - 0.85) < 0.001,
		"multiplier_for: good 1.25 / ok 1.0 / walked 0.85")
	_check(int(_haggle_script.offer_price(100, "walked")) == 85
		and int(_haggle_script.offer_price(100, "ok")) == 100
		and int(_haggle_script.offer_price(100, "good")) == 125,
		"offer_price(100): walked 85 / ok 100 / good 125")
	fresh.free()

	var game = await _start_direct("contract", 100, 1.05, 12345)
	if game == null:
		return
	_check(Minigame3DBase.active() == game, "Minigame3DBase.active() возвращает открытый торг")
	_check(MinigameBase.any_overlay_open(self), "any_overlay_open() видит 3D-торг")
	_check(game.is_in_group(MinigameBase.OVERLAY_GROUP), "игра в группе ui_overlay")
	_check(_player.get("input_locked") != true, "игрок НЕ заблокирован (камера от первого лица)")
	_check(_player.get("input_locked") == false, "input_locked остался false")
	_check(game.get("station") == _station, "context.station = прилавок в мире")
	_check(absf(float(game.get("time_left")) - 25.0) < 0.01, "таймер стартует с 25 с")
	_check(absf(float(game.get("time_limit")) - 25.0) < 0.001, "time_limit = 25 с")
	var root_3d: Node = _station.get_node_or_null("Minigame3DWorld")
	_check(root_3d != null and root_3d.get_meta(Minigame3DBase.META_WORLD, false),
		"3D-объекты торга живут на прилавке (Minigame3DWorld)")
	_check(game.get("_customer_node") != null, "процедурный 3D-покупатель у прилавка")
	_check(game.get("_bottle_node") != null, "процедурная 3D-бутылка на прилавке")
	_check(game.get("_bag_node") != null, "процедурный мешок с деньгами на прилавке")
	_check(game.get("_coins_node") != null, "процедурные монеты на прилавке")
	_check(game.get("_scale_root") != null, "3D-шкала над прилавком")
	var strips: Array = game.get("_zone_meshes")
	_check(strips.size() == 5, "на 3D-шкале 5 зон (красная/жёлтая/зелёная/жёлтая/красная)", str(strips.size()))
	_check(game.get("_marker_node") != null, "бегунок-стрелка на 3D-шкале")

	var zones: Array = game.get("ZONES")
	_check(zones.size() == 5, "ZONES: 5 зон")
	var good := _find_zone(game, "good")
	var good_left := float(good.get("from", -1.0))
	var good_width := float(good.get("to", 0.0)) - good_left
	_check(good_left >= 0.20 - 0.0001 and good_left <= 0.69 + 0.0001,
		"зелёная зона в случайном месте 0.20–0.69 (left=%.3f)" % good_left)
	_check(absf(good_width - 0.11) < 0.0001, "зелёная зона узкая 0.11 (%.3f)" % good_width)
	_check(String((zones[0] as Dictionary).get("value", "")) == "walked"
		and String((zones[4] as Dictionary).get("value", "")) == "walked",
		"края шкалы — красная зона (walked)")
	_check(String((zones[2] as Dictionary).get("value", "")) == "good", "середина — зелёная (good)")
	_check(String((zones[1] as Dictionary).get("value", "")) == "ok"
		and String((zones[3] as Dictionary).get("value", "")) == "ok",
		"вокруг зелёной — жёлтые зоны (ok)")
	_check(String(game.call("zone_at", 0.0).get("value", "")) == "walked"
		and String(game.call("zone_at", 1.0).get("value", "")) == "walked",
		"zone_at(0.0/1.0) = walked")
	_check(bool(game.get("_moving")), "бегунок стартует движущимся")
	_check(absf(float(game.get("_speed")) - 1.05) < 0.001, "стартовая скорость 1.05")

	var hud: Dictionary = game.call("hud_state")
	_check(String(hud.get("title", "")) == "Торг: Тест", "HUD: название торга из context.title")
	_check((hud.get("bars") as Array).size() == 1, "HUD: шкала торга (1 полоса)")
	var bar: Dictionary = (hud.get("bars") as Array)[0]
	_check(bar.has("lo") and bar.has("hi")
		and absf(float(bar.get("lo", -1.0)) - good_left) < 0.001
		and absf(float(bar.get("hi", -1.0)) - float(good.get("to", -1.0))) < 0.001,
		"HUD-полоса показывает границы зелёной зоны")
	var pin: Dictionary = game.call("pin_state")
	_check(String(pin.get("text", "")).contains("Торг") and (pin.get("anchor") as Vector3) != Vector3.ZERO,
		"3D-бирка: текст и мировая точка привязки")
	_check(String(game.call("prompt_text")).contains("Пробел/ЛКМ"), "подсказка у прицела про Пробел/ЛКМ")

	# Esc у прилавка — отмена без сделки, прилавок цел.
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0, "Esc у прилавка: cancelled() один раз, finished() нет",
		"cancel=%d fin=%d" % [_cancel_count, _fin_count])
	_check(Minigame3DBase.active() == null, "после отмены активного процесса нет")
	await process_frame
	await process_frame
	_check(_station.get_node_or_null("Minigame3DWorld") == null,
		"после отмены 3D-объекты торга убраны с прилавка")


# ---------------------------------------------------------------------------
# B. Зоны и цены: walked 85 / ok 100 / good 125 + способы нажатия
# ---------------------------------------------------------------------------

func _test_stop_zones_and_results() -> void:
	print("[B. Зоны и результаты: walked/ok/good, Пробел/ЛКМ/jump/ui_accept]")

	# walked (красная) — остановка Пробелом, второй Пробел — «Забрать выручку».
	var game = await _start_direct("walked")
	if game == null:
		return
	_check(_run_until_zone(game, "walked"), "бегунок в красной зоне")
	_press_space()
	var result: Dictionary = game.get("_result")
	_check(bool(game.get("_price_named")) and not bool(game.get("_moving")),
		"Пробел: цена названа, бегунок остановлен")
	_check(String(result.get("zone", "")) == "walked", "walked: zone=walked", str(result))
	_check(int(result.get("price", 0)) == 85, "walked: цена 85 ₽", str(result))
	_check(absf(float(result.get("multiplier", 0.0)) - 0.85) < 0.001
		and int(result.get("base_price", 0)) == 100
		and String(result.get("label", "")) == "Покупатель ушёл — цена −15%",
		"walked: multiplier 0.85, base_price 100, label", str(result))
	_check(result.size() == 5 and result.has("zone") and result.has("multiplier")
		and result.has("base_price") and result.has("price") and result.has("label"),
		"результат ровно из 5 полей {zone,multiplier,base_price,price,label}", str(result.keys()))
	_check(String(game.call("prompt_text")).contains("Забрать выручку")
		or String(game.call("prompt_text")).contains("забрать выручку"),
		"подсказка после остановки — забрать выручку")
	var stopped_pos := float(game.get("_position"))
	_ticks(10)
	_check(is_equal_approx(float(game.get("_position")), stopped_pos), "после остановки бегунок стоит")
	_press_space()
	_check(_fin_count == 1 and _cancel_count == 0, "второй Пробел — finished() один раз")
	var fin: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(fin.get("zone", "")) == "walked" and int(fin.get("price", 0)) == 85,
		"finished получил результат walked/85", str(fin))
	_check(_game_closed(), "после «Забрать выручку» торг закрыт")
	await process_frame

	# ok (жёлтая) — остановка ЛКМ, второй клик ЛКМ — забрать.
	game = await _start_direct("ok")
	if game == null:
		return
	_check(_run_until_zone(game, "ok"), "бегунок в жёлтой зоне")
	_click_left()
	result = game.get("_result")
	_check(String(result.get("zone", "")) == "ok" and int(result.get("price", 0)) == 100,
		"ЛКМ: ok → цена 100 ₽", str(result))
	_check(absf(float(result.get("multiplier", 0.0)) - 1.0) < 0.001, "ok: multiplier 1.0")
	_check(not bool(game.get("_moving")), "ЛКМ останавливает бегунок")
	_click_left()
	_check(_fin_count == 1 and String((_fin_results[0] as Dictionary).get("zone", "")) == "ok",
		"второй ЛКМ — finished с зоной ok", str(_fin_results))
	await process_frame

	# good (зелёная) — остановка действием jump, второй нажим ui_accept.
	game = await _start_direct("good")
	if game == null:
		return
	_check(_run_until_zone(game, "good"), "бегунок в зелёной зоне")
	_action("jump")
	result = game.get("_result")
	_check(String(result.get("zone", "")) == "good" and int(result.get("price", 0)) == 125,
		"jump: good → цена 125 ₽", str(result))
	_check(absf(float(result.get("multiplier", 0.0)) - 1.25) < 0.001, "good: multiplier 1.25")
	_check(String(result.get("label", "")) == "Выгодная сделка! +25%", "good: label выгодной сделки")
	_action("ui_accept")
	_check(_fin_count == 1 and String((_fin_results[0] as Dictionary).get("zone", "")) == "good",
		"ui_accept — «Забрать выручку» (finished good)", str(_fin_results))
	await process_frame

	# Клавиатурный дубль Q (как ЛКМ в 3D-базе) тоже останавливает бегунок.
	game = await _start_direct("q-key")
	if game == null:
		return
	_check(_run_until_zone(game, "ok"), "Q-тест: бегунок в жёлтой зоне")
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	result = game.get("_result")
	_check(String(result.get("zone", "")) == "ok" and int(result.get("price", 0)) == 100,
		"Q останавливает бегунок (ok/100)", str(result))
	_press_space()
	_check(_fin_count == 1 and _game_closed(), "Q: второй нажим закрывает торг")
	await process_frame


# ---------------------------------------------------------------------------
# C. Отскок, рост скорости и бегунок на 3D-шкале
# ---------------------------------------------------------------------------

func _test_speed_and_bounce() -> void:
	print("[C. Отскоки, рост скорости +0.06 до 1.5, бегунок на шкале]")
	var game = await _start_direct("bounce", 100, 1.05)
	if game == null:
		return
	var pos0 := float(game.get("_position"))
	_ticks(12)
	var pos1 := float(game.get("_position"))
	_check(pos1 > pos0, "бегунок движется по шкале (%.3f → %.3f)" % [pos0, pos1])
	var marker: Node3D = game.get("_marker_node")
	var scale_w := float(_haggle_script.SCALE_WIDTH)
	var expect_x := (pos1 - 0.5) * scale_w
	_check(absf(marker.position.x - expect_x) < 0.002,
		"3D-бегунок едет по шкале (x=%.3f, ждём %.3f)" % [marker.position.x, expect_x])

	# Правый отскок: скорость 1.05 → 1.11.
	game.set("_position", 0.999)
	game.set("_direction", 1.0)
	game.set("_speed", 1.05)
	var bounces0 := int(game.get("_bounces"))
	_tick(0.01)
	_check(int(game.get("_bounces")) == bounces0 + 1, "правый край: отскок засчитан")
	_check(absf(float(game.get("_speed")) - 1.11) < 0.001,
		"скорость выросла на 0.06 (1.05 → %.3f)" % float(game.get("_speed")))
	_check(absf(float(game.get("_direction")) + 1.0) < 0.001, "после правого отскока направление -1")
	_check(float(game.get("_position")) < 1.0 and float(game.get("_position")) > 0.98,
		"бегунок отразился внутрь (%.4f)" % float(game.get("_position")))

	# Левый отскок: 1.11 → 1.17.
	game.set("_position", 0.001)
	game.set("_direction", -1.0)
	game.set("_speed", 1.11)
	_tick(0.01)
	_check(absf(float(game.get("_speed")) - 1.17) < 0.001,
		"левый край: скорость 1.11 → %.3f" % float(game.get("_speed")))
	_check(absf(float(game.get("_direction")) - 1.0) < 0.001, "после левого отскока направление +1")

	# Потолок скорости 1.5.
	game.set("_position", 0.999)
	game.set("_direction", 1.0)
	game.set("_speed", 1.49)
	_tick(0.01)
	_check(absf(float(game.get("_speed")) - 1.5) < 0.001,
		"скорость упирается в потолок 1.5 (%.3f)" % float(game.get("_speed")))
	game.set("_position", 0.999)
	game.set("_direction", 1.0)
	_tick(0.01)
	_check(absf(float(game.get("_speed")) - 1.5) < 0.001,
		"выше 1.5 скорость не растёт (%.3f)" % float(game.get("_speed")))

	# Цвет бегунка меняется по зоне.
	var good := _find_zone(game, "good")
	var mid := (float(good.get("from", 0.0)) + float(good.get("to", 0.0))) * 0.5
	game.set("_position", mid)
	game.set("_moving", false)
	game.call("_update_marker")
	var marker_mat: StandardMaterial3D = game.get("_marker_mat")
	_check(marker_mat.albedo_color.is_equal_approx(good.get("marker_color", Color.BLACK)),
		"цвет бегунка = цвет зоны под ним (зелёный в good)")
	_press_escape()
	_check(_cancel_count == 1, "отмена после теста отскоков")
	await process_frame


# ---------------------------------------------------------------------------
# D. Таймер 25 с: истёк у прилавка и вдали — уход без сделки, без поломок
# ---------------------------------------------------------------------------

func _test_timer_and_away() -> void:
	print("[D. Таймер 25 с: уход покупателя без сделки, отход ≥4 м]")
	# Вдали: таймер тикает, процесс не рвётся и не взрывается; истёк — cancelled.
	var game = await _start_direct("timeout-far")
	if game == null:
		return
	var t0 := float(game.get("time_left"))
	_player.global_position = _station.global_position + Vector3(0.0, 0.0, 6.0)
	_ticks(10)
	_check(not bool(game.call("is_player_near")), "на 6 м от прилавка игрок считается отошедшим (≥4 м)")
	_check(not _game_closed(), "вдали торг не отменяется и не завершается сам")
	_ticks(60)
	_check(float(game.get("time_left")) < t0 - 1.0,
		"вдали таймер тикает (%.1f → %.1f)" % [t0, float(game.get("time_left"))])
	var hud: Dictionary = game.call("hud_state")
	_check(hud.get("near", true) == false, "HUD вдали помечает «вы отошли»")
	_check(Minigame3DBase.active() == game, "торг виден HUD/миникарте и вдали")
	_check(_cancel_count == 0 and _fin_count == 0 and _broken_infos.is_empty(),
		"вдали до истечения таймера — ни отмены, ни взрыва, ни поломки")
	game.set("time_left", 0.1)
	_ticks(12)
	_check(_cancel_count == 1 and _fin_count == 0, "вдали таймер истёк: cancelled() один раз, finished() нет",
		"cancel=%d fin=%d" % [_cancel_count, _fin_count])
	_check(_broken_infos.is_empty(), "вдали таймер истёк без взрыва (broken молчит)")
	_check(_game_closed() and Minigame3DBase.active() == null, "процесс закрыт после таймаута вдали")
	_check(not _station.has_meta(Minigame3DBase.META_BROKEN), "прилавок не сломан (визуала поломки нет)")
	await process_frame

	# У прилавка: таймер истёк — тоже уход без сделки, без поломки.
	game = await _start_direct("timeout-near")
	if game == null:
		return
	_player.global_position = PLAYER_HOME
	game.set("time_left", 0.1)
	_ticks(12)
	_check(_cancel_count == 1 and _fin_count == 0 and _broken_infos.is_empty(),
		"у прилавка таймер истёк: cancelled, без finished/поломки",
		"cancel=%d fin=%d broken=%d" % [_cancel_count, _fin_count, _broken_infos.size()])
	_check(_game_closed() and not _station.has_meta(Minigame3DBase.META_BROKEN),
		"у прилавка после таймаута торг закрыт, прилавок цел")
	await process_frame

	# Цена названа, но выручку не забрали — таймер истёк: тоже cancelled, не finished.
	game = await _start_direct("timeout-priced")
	if game == null:
		return
	_check(_run_until_zone(game, "good"), "бегунок в зелёной зоне")
	_press_space()
	_check(bool(game.get("_price_named")), "цена названа до таймаута")
	game.set("time_left", 0.05)
	_ticks(10)
	_check(_cancel_count == 1 and _fin_count == 0 and _game_closed(),
		"таймер после названной цены: cancelled без finished",
		"cancel=%d fin=%d" % [_cancel_count, _fin_count])
	await process_frame


# ---------------------------------------------------------------------------
# E. Esc: у прилавка отмена, вдали — не трогаем (пауза откроется PauseMenu)
# ---------------------------------------------------------------------------

func _test_esc_near_far() -> void:
	print("[E. Esc у прилавка и вдали]")
	var game = await _start_direct("esc")
	if game == null:
		return
	_ticks(5)
	_player.global_position = _station.global_position + Vector3(0.0, 0.0, 6.0)
	_press_escape()
	_check(_cancel_count == 0 and not _game_closed(),
		"Esc вдали не отменяет торг (его обработает PauseMenu)", "cancel=%d" % _cancel_count)
	_check(Minigame3DBase.active() == game, "вдали торг остаётся активным")
	_check(int(game.get("process_mode")) == Node.PROCESS_MODE_PAUSABLE,
		"process_mode торга = PAUSABLE (пауза мира останавливает таймер)")
	_player.global_position = PLAYER_HOME
	_tick(DT)
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0 and _game_closed(), "Esc у прилавка отменяет торг")
	await process_frame


# ---------------------------------------------------------------------------
# F. Интеграция с ShopUi: 3D-торг, бутылка, деньги, повторный торг, касса
# ---------------------------------------------------------------------------

func _test_shopui_integration() -> void:
	print("[F. Интеграция с ShopUi: продавец в лавке, бутылка, деньги, следующий клиент, повторный торг]")
	_stop_game()
	await process_frame
	_ws.call("reset_new_game")
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")
	_player.global_position = PLAYER_HOME
	_player.rotation = Vector3.ZERO
	_head.rotation = Vector3.ZERO
	_player.set("input_locked", false)
	_check(bool(_carry.call("pick_up", "bottle_kvass_classic")), "бутылка классики в руках")
	var shop = _shop_script.new()
	shop.name = "TestShopUi"
	shop.mode = "city_sales"
	shop.shop_point = _station.global_position
	_layer.add_child(shop)
	await process_frame
	shop.open({"station": _station, "station_id": "shop_city_sales", "station_name": "Лавка города"})
	await process_frame
	_check(bool(shop.call("is_open")), "ShopUi открыт")
	_check(not bool(shop.call("has_self_checkout")), "кассы самообслуживания нет")
	_check(_player.get("input_locked") == true, "ShopUi запирает игрока в своём окне")
	_check(_player.global_position.distance_to(PLAYER_HOME) < 0.05,
		"до торга игрок стоит перед прилавком снаружи")
	var money0 := int(_ws.get("money"))

	# «Продать» без кассы → 3D-торг: игрок становится продавцом внутри павильона.
	shop.call("sell_bottle_pressed")
	var haggle = shop.get("_haggle")
	_check(haggle != null and is_instance_valid(haggle), "«Продать» без кассы запускает торг")
	if haggle == null:
		shop.call("cancel")
		shop.queue_free()
		return
	_check(haggle is Minigame3DBase, "HaggleMinigame — 3D-процесс (Minigame3DBase)")
	_check(Minigame3DBase.active() == haggle, "3D-торг активен (HUD/миникарта видят)")
	_check(shop.visible == false, "2D-окно лавки скрыто на время 3D-торга")
	_check(_player.get("input_locked") == false, "игроку вернули управление на время 3D-торга")
	_check(haggle.get("station") == _station, "3D-торг привязан к прилавку (context.station)")
	_check(haggle.get_parent() == shop, "торг — ребёнок ShopUi")
	# Вид продавца: камера внутри павильона за прилавком, взгляд наружу (-Z).
	var seller_expected: Vector3 = _station.global_position + _station.global_transform.basis * Vector3(shop.SELLER_LOCAL)
	_check(_player.global_position.distance_to(seller_expected) < 0.05,
		"камера продавца внутри павильона за прилавком", str(_player.global_position))
	var seller_local: Vector3 = _station.to_local(_player.global_position)
	_check(seller_local.x > -2.0 and seller_local.x < 2.0 and seller_local.z > -1.49 and seller_local.z < 1.5,
		"точка продавца внутри объёма павильона (за прилавком, не в стене)", str(seller_local))
	var yaw_err := absf(wrapf(_player.rotation.y - deg_to_rad(float(_haggle_script.SELLER_YAW_DEG)), -PI, PI))
	_check(yaw_err < 0.02, "продавец смотрит наружу на улицу (yaw продавца)")
	_check(absf(_head.rotation.x - deg_to_rad(float(_haggle_script.SELLER_PITCH_DEG))) < 0.02,
		"наклон головы продавца — на прилавок и покупателя")
	# Покупатель снаружи на земле лицом к окну продавца; шкала в проёме.
	var customer: Node3D = haggle.get("_customer_node")
	var scale_root: Node3D = haggle.get("_scale_root")
	var cz_consts: Dictionary = load("res://world/city/city_zone.gd").get_script_constant_map()
	var clear_rect: Rect2 = cz_consts.get("SELLER_WINDOW_CLEAR", Rect2(-1.28, 0.98, 1.12, 1.12))
	_check(customer != null and customer.position.distance_to(_haggle_script.CUSTOMER_POS) < 0.001,
		"3D-покупатель на улице перед прилавком")
	_check(customer != null and absf(customer.global_position.y - _station.global_position.y) < 0.01,
		"покупатель стоит на земле (y = уровень улицы)")
	_check(customer != null and customer.position.z < -1.5 and customer.position.z < seller_local.z
		and absf(customer.rotation.y) < 0.001,
		"покупатель снаружи, лицом к продавцу (+Z)")
	var scale_z := float(_haggle_script.SCALE_Z)
	var scale_y := float(_haggle_script.SCALE_Y)
	var scale_h := float(_haggle_script.SCALE_HEIGHT)
	_check(scale_root != null and absf(scale_root.position.x - float(_haggle_script.SCALE_X)) < 0.001
		and scale_z < -1.5 and scale_z > -1.95 and scale_z < seller_local.z
		and scale_y - scale_h * 0.5 > clear_rect.position.y
		and scale_y + scale_h * 0.5 + 0.06 < clear_rect.end.y,
		"3D-шкала перед продавцом в проёме окна (читаемая, в кадре)",
		str(scale_root.position if scale_root != null else Vector3.ZERO))
	_check(float(_haggle_script.COUNTER_Y) > 0.8 and float(_haggle_script.COUNTER_Y) < 1.0
		and float(_haggle_script.BOTTLE_POS.z) < -1.4 and float(_haggle_script.BOTTLE_POS.z) > -2.2,
		"бутылка, мешок и монеты — на стойке внешнего прилавка")
	var cz_window: Rect2 = cz_consts.get("SELLER_WINDOW_CLEAR", Rect2())
	_check(cz_window.size.x >= 1.0 and cz_window.size.y >= 1.0,
		"у павильона «Лавки города» есть окно продавца (проём в стене)")
	_check(bool(_carry.call("is_carrying")) and String(_carry.get("carried_item_id")) == "bottle_kvass_classic",
		"бутылка ещё не списана до сделки")
	_check(int(_ws.get("money")) == money0, "деньги ещё не начислены до сделки")
	var base_price := int(haggle.get("_base_price"))
	_check(base_price == int(shop.call("bottle_price")),
		"база торга = bottle_price() (%d)" % base_price)
	_check(absf(float(haggle.get("time_left")) - 25.0) < 0.01, "таймер торга 25 с")
	_check(String(haggle.context.get("title", "")).contains("Купец Захар"),
		"титул торга — текущий покупатель (Купец Захар)", String(haggle.context.get("title", "")))
	_game = haggle
	_attach_counters(haggle)
	haggle.set_process(false)
	_reset_counters()
	_check(_run_until_zone(haggle, "good"), "ползунок дошёл до зелёной зоны")
	_press_space()
	_press_space()
	_check(_fin_count == 1, "3D-торг в лавке: finished() один раз", "fin=%d" % _fin_count)
	await process_frame
	var expected := int(round(float(base_price) * 1.25))
	_check(int(_ws.get("money")) == money0 + expected,
		"выгодная сделка: деньги +%d" % expected,
		"money %d → %d" % [money0, int(_ws.get("money"))])
	_check(not bool(_carry.call("is_carrying")), "бутылка списана после сделки")
	_check(shop.visible == true, "окно лавки вернулось после сделки")
	_check(shop.get("_haggle") == null, "ссылка на торг снята")
	_check(Minigame3DBase.active() == null, "активного 3D-торга нет")
	_check(_player.get("input_locked") == true, "игрок снова заперт в окне лавки")
	_check(_player.global_position.distance_to(PLAYER_HOME) < 0.05 and _player.rotation.length() < 0.001
		and absf(_head.rotation.x) < 0.001,
		"после сделки игрок и камера вернулись на место перед лавкой",
		str(_player.global_position))
	_check(int(shop.get("_client_index")) == 1, "следующий клиент: индекс 1", str(shop.get("_client_index")))
	_check(bool((_ws.get("quest_flags") as Dictionary).get("first_shop_sale_done", false)),
		"флаг first_shop_sale_done выставлен")
	_game = null
	await process_frame

	# Повторный торг: следующий покупатель, а таймаут — уход без списания.
	_check(bool(_carry.call("pick_up", "bottle_kvass_classic")), "вторая бутылка в руках")
	var money1 := int(_ws.get("money"))
	shop.call("sell_bottle_pressed")
	var haggle2 = shop.get("_haggle")
	_check(haggle2 != null and haggle2 != haggle, "повторный торг запускает новый 3D-процесс")
	if haggle2 == null:
		shop.call("cancel")
		shop.queue_free()
		return
	_check(shop.visible == false and _player.get("input_locked") == false,
		"повторный торг: окно снова скрыто, игрок свободен")
	_check(String(haggle2.context.get("title", "")).contains("Глафира"),
		"повторный торг: следующий покупатель (Глафира)", String(haggle2.context.get("title", "")))
	_check(int(haggle2.get("_base_price")) == base_price, "повторный торг: та же база прейскуранта")
	_game = haggle2
	_attach_counters(haggle2)
	haggle2.set_process(false)
	_reset_counters()
	haggle2.set("time_left", 0.05)
	_ticks(10)
	await process_frame
	_check(_cancel_count == 1 and _fin_count == 0, "повторный торг: таймаут → cancelled без finished",
		"cancel=%d fin=%d" % [_cancel_count, _fin_count])
	_check(bool(_carry.call("is_carrying")) and String(_carry.get("carried_item_id")) == "bottle_kvass_classic",
		"таймаут: бутылка не списана")
	_check(int(_ws.get("money")) == money1, "таймаут: деньги не начислены")
	_check(int(shop.get("_client_index")) == 1, "таймаут: покупатель не сменился")
	_check(shop.visible == true and bool(shop.call("is_open")), "таймаут: окно лавки вернулось и открыто")
	_check(shop.get("_haggle") == null and Minigame3DBase.active() == null, "таймаут: торг закрыт и снят")
	_check(_player.get("input_locked") == true, "таймаут: игрок снова заперт в окне лавки")
	_check(_player.global_position.distance_to(PLAYER_HOME) < 0.05 and _player.rotation.length() < 0.001
		and absf(_head.rotation.x) < 0.001,
		"таймаут: игрок и камера вернулись на место перед лавкой",
		str(_player.global_position))
	_game = null
	await process_frame

	# Esc во время 3D-торга тоже возвращает окно лавки без списания.
	shop.call("sell_bottle_pressed")
	var haggle3 = shop.get("_haggle")
	_check(haggle3 != null, "третий торг запущен")
	if haggle3 != null:
		_game = haggle3
		_attach_counters(haggle3)
		haggle3.set_process(false)
		_reset_counters()
		_player.global_position = PLAYER_HOME
		_press_escape()
		await process_frame
		_check(_cancel_count == 1 and _fin_count == 0, "Esc в 3D-торге: cancelled",
			"cancel=%d fin=%d" % [_cancel_count, _fin_count])
		_check(bool(_carry.call("is_carrying")) and int(_ws.get("money")) == money1,
			"Esc: бутылка и деньги на месте")
		_check(shop.visible == true and shop.get("_haggle") == null,
			"Esc: окно лавки вернулось, торг снят")
		_check(_player.global_position.distance_to(PLAYER_HOME) < 0.05 and _player.rotation.length() < 0.001
			and absf(_head.rotation.x) < 0.001,
			"Esc: игрок и камера вернулись на место перед лавкой",
			str(_player.global_position))
		_game = null
		await process_frame

	# С кассой самообслуживания «Продать» по-прежнему продаёт мгновенно, без торга.
	_ws.quest_flags["has_self_checkout"] = true
	shop.call("_rebuild")
	await process_frame
	var money2 := int(_ws.get("money"))
	var instant_price := int(shop.call("bottle_price"))
	shop.call("sell_bottle_pressed")
	await process_frame
	_check(shop.get("_haggle") == null, "с кассой «Продать» не открывает торг")
	_check(not bool(_carry.call("is_carrying")), "с кассой бутылка списана мгновенно")
	_check(int(_ws.get("money")) == money2 + instant_price,
		"с кассой мгновенная продажа по прежней цене (+%d)" % instant_price,
		"money %d → %d" % [money2, int(_ws.get("money"))])
	_check(shop.visible == true, "окно лавки осталось видимым")
	shop.call("cancel")
	await process_frame
	shop.queue_free()
	await process_frame


func _cleanup() -> void:
	_stop_game()
	if _carry != null and is_instance_valid(_carry) and bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")
	if _world != null and is_instance_valid(_world):
		_world.queue_free()
	if _layer != null and is_instance_valid(_layer):
		for child in _layer.get_children():
			child.queue_free()
		_layer.queue_free()
	if not _snapshot.is_empty():
		_ws.call("from_dict", _snapshot)
		_bus.emit_signal("game_loaded")
