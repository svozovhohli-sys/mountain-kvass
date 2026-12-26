extends SceneTree
## Headless-тесты пикапа: погрузка в кузов, счётчик, выгрузка и оптовый рейс
## в лавку. Запуск:
##   godot --headless --path <project> --script res://tests/test_pickup.gd
## Код возврата 0 — все проверки прошли, 1 — есть падения.
##
## Как и остальные тесты, автолоады ищем через /root: в режиме `--script`
## глобальные имена компилируются позже этого файла.

const VALLEY_PATH := "res://world/valley/valley.tscn"

var _world: Node
var _bus: Node
var _valley: Node
var _player: Node
var _carry: Node
var _truck: Node

var _failures := 0
var _checks := 0


func _init() -> void:
	await process_frame

	print("=== Empire of Kvass :: pickup truck tests ===")
	_world = root.get_node_or_null("WorldState")
	_bus = root.get_node_or_null("EventBus")
	if _world == null or _bus == null:
		printerr("RESULT: FAIL (автолоады WorldState/EventBus не найдены)")
		quit(1)
		return

	var packed: PackedScene = load(VALLEY_PATH)
	if packed == null:
		printerr("RESULT: FAIL (не загрузилась %s)" % VALLEY_PATH)
		quit(1)
		return
	_valley = packed.instantiate()
	if _valley == null:
		printerr("RESULT: FAIL (valley.tscn не инстанцируется)")
		quit(1)
		return
	root.add_child(_valley)
	await process_frame
	await process_frame

	_player = _valley.get_node_or_null("Player")
	_carry = _player.get_node_or_null("CarryComponent") if _player != null else null
	_truck = _valley.get_node_or_null("Stations/PickupTruck")

	_test_present()
	_test_loading()
	_test_unloading()
	_test_wholesale()
	_test_shop_counter()
	await _test_driving()
	await _test_remote_market()

	print("\n--- итог: %d проверок, %d падений ---" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: PASS")
		quit(0)
	else:
		printerr("RESULT: FAIL")
		quit(1)


func _test_present() -> void:
	print("\n[Пикап на месте]")
	_check(_truck != null, "в долине появился Stations/PickupTruck")
	if _truck == null:
		return
	_check(_truck is StaticBody3D, "пикап — StaticBody3D (ловится лучом игрока)")
	_check(_truck.is_in_group("interactable"), "пикап в группе interactable")
	_check(_truck.get_node_or_null("Collision") is CollisionShape3D, "у пикапа есть коллайдер")
	_check(_truck.get_node_or_null("Body") is MultiMeshInstance3D, "кузов собран одним MultiMesh")
	_check(_truck.get_node_or_null("CargoCounter") is Label3D, "на борту есть Label3D-счётчик")
	_check_eq(int(_truck.call("cargo_total")), 0, "кузов пуст на старте")
	_check(String(_truck.call("get_alt_prompt", _player)).is_empty(),
		"у пустого пикапа нет [R]-подсказки")
	_check(String(_truck.call("get_prompt", _player)).contains("[E]"),
		"пикап даёт [E]-подсказку")


func _test_loading() -> void:
	print("\n[Погрузка в кузов]")
	_world.reset_new_game()
	_world.apply_intent({"action": "add_item", "item_id": "bottle_kvass_classic", "qty": 6})
	_world.apply_intent({"action": "add_item", "item_id": "forest_berries", "qty": 2})

	_check(String(_truck.call("get_prompt", _player)).contains("Погрузить"),
		"подсказка предлагает погрузить товар из инвентаря")

	var loads := 0
	while loads < 6 and bool(_truck.call("load_from_player", _player)):
		loads += 1
	_check_eq(loads, 6, "погружено 6 бутылок (по одной за [E])")
	_check_eq(int(_truck.call("cargo_total")), 6, "в кузове 6 единиц")
	_check_eq(int(_world.get_item_count("bottle_kvass_classic")), 0,
		"бутылки ушли из инвентаря в кузов")
	_check(String(_truck.call("get_prompt", _player)).contains("6/24"),
		"подсказка показывает счётчик кузова 6/24")
	_check(String(_truck.get_node("CargoCounter").text).contains("6/24"),
		"Label3D на борту показывает 6/24")

	# Лесные дары тоже грузятся: [Shift+E] заберёт все ягоды разом.
	var moved := int(_truck.call("load_all_from_player", _player))
	_check_eq(moved, 2, "Shift+E погрузил все ягоды разом")
	_check_eq(int(_truck.call("cargo_total")), 8, "в кузове 8 единиц")
	_check_eq(int(_world.get_item_count("forest_berries")), 0,
		"ягоды ушли из инвентаря в кузов")


func _test_unloading() -> void:
	print("\n[Выгрузка обратно]")
	var before := int(_truck.call("cargo_total"))
	var unloaded := int(_truck.call("unload_all", _player))
	_check_eq(unloaded, before, "выгружено столько же, сколько лежало")
	_check_eq(int(_truck.call("cargo_total")), 0, "после выгрузки кузов пуст")
	_check_eq(int(_world.get_item_count("bottle_kvass_classic")), 6,
		"бутылки вернулись в инвентарь")
	_check_eq(int(_world.get_item_count("forest_berries")), 2,
		"ягоды вернулись в инвентарь")


func _test_wholesale() -> void:
	print("\n[Рейс в лавку: опт]")
	_world.reset_new_game()
	# Пять бутылок — ещё не опт: надбавки быть не должно.
	_world.apply_intent({"action": "add_item", "item_id": "bottle_kvass_classic", "qty": 5})
	_truck.call("load_all_from_player", _player)
	var money_before := int(_world.money)
	var report: Dictionary = _truck.call("deliver_to_shop")
	_check(bool(report.get("ok", false)), "рейс с 5 бутылками состоялся")
	_check_eq(int(report.get("bonus", -1)), 0, "5 бутылок — без оптовой надбавки")
	_check_eq(int(_world.money) - money_before, int(report.get("total", 0)),
		"деньги пришли ровно на сумму рейса")
	_check_eq(int(_truck.call("cargo_total")), 0, "кузов опустел после рейса")

	# Шесть бутылок — порог опта: +10% ко всей сумме.
	_world.apply_intent({"action": "add_item", "item_id": "bottle_kvass_classic", "qty": 6})
	_truck.call("load_all_from_player", _player)
	money_before = int(_world.money)
	report = _truck.call("deliver_to_shop")
	_check(bool(report.get("ok", false)), "рейс с 6 бутылками состоялся")
	_check(int(report.get("bonus", 0)) > 0, "6 бутылок дают оптовую надбавку")
	_check_eq(int(report.get("total", 0)),
		int(report.get("base_total", 0)) + int(report.get("bonus", 0)),
		"итог рейса = база + оптовая надбавка")
	_check_eq(int(_world.money) - money_before, int(report.get("total", 0)),
		"деньги пришли ровно на сумму опта")
	_check(int(report.get("bottles", 0)) >= 6, "рейс помнит, что бутылок было ≥ 6")

	# Рейс тратит игровое время, а не происходит «бесплатно».
	_world.time_of_day = 0.5
	_world.apply_intent({"action": "add_item", "item_id": "bottle_kvass_classic", "qty": 6})
	_truck.call("load_all_from_player", _player)
	_truck.call("deliver_to_shop")
	_check(float(_world.time_of_day) > 0.5, "рейс сдвинул часы вперёд")

	# Пустой кузов везти некуда.
	var empty_report: Dictionary = _truck.call("deliver_to_shop")
	_check(not bool(empty_report.get("ok", true)), "пустой кузов не отправляется в рейс")


func _test_shop_counter() -> void:
	print("\n[[R] у прилавка лавки]")
	var shop := _valley.get_node_or_null("Stations/Shop")
	_check(shop != null, "лавка на месте")
	if shop == null:
		return

	_check(String(shop.call("get_alt_prompt", _player)).is_empty(),
		"у пустого пикапа лавка не предлагает принять груз")

	_world.apply_intent({"action": "add_item", "item_id": "bottle_kvass_classic", "qty": 3})
	_truck.call("load_all_from_player", _player)
	var prompt := String(shop.call("get_alt_prompt", _player))
	_check(prompt.contains("[R]") and prompt.contains("пикап"),
		"[R] у прилавка предлагает принять груз с пикапа: '%s'" % prompt)

	var money_before := int(_world.money)
	shop.call("alt_interact", _player)
	_check(int(_world.money) > money_before, "сдача груза у лавки принесла деньги")
	_check_eq(int(_truck.call("cargo_total")), 0, "после сдачи кузов пуст")
	_check(String(shop.call("get_alt_prompt", _player)).is_empty(),
		"пустой кузов больше не предлагается у прилавка")

	_world.reset_new_game()


func _test_driving() -> void:
	print("\n[Езда и коллизии]")
	var truck := _truck as Node3D
	var player := _player as CharacterBody3D
	await _frames(5)
	var parked := truck.global_transform
	_check(float(_truck.call("_penetration", parked)) <= 0.0, "на стоянке машина ни в чём не застряла")

	# Пешеход упирается в борт, а не проходит насквозь.
	player.global_position = truck.to_global(Vector3(-2.2, 0.2, 1.0))
	await _frames(10)
	var push := truck.global_basis.x * 3.0
	var hit := player.move_and_collide(push, true)
	_check(hit != null and hit.get_collider() == truck, "игрок не проходит сквозь пикап")

	# Свободная площадка далеко от построек + стена перед капотом.
	truck.global_position = Vector3(0.0, 0.02, 12.0)
	truck.rotation = Vector3.ZERO
	player.global_position = truck.global_position + Vector3(-1.8, 0.2, 0.0)
	await _frames(3)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10.0, 3.0, 0.2)
	shape.shape = box
	wall.add_child(shape)
	_valley.add_child(wall)
	wall.global_position = Vector3(0.0, 1.5, 4.0)
	await _frames(3)

	_check(bool(_truck.call("try_enter", player)), "[F] сажает за руль")
	var start_z := truck.global_position.z
	Input.action_press("move_forward")
	await _frames(20)
	var early := float(_truck.get("_speed"))
	_check(early > 0.2 and early < 4.0, "разгон плавный (%.2f м/с)" % early)
	await _frames(220)
	Input.action_release("move_forward")
	_check(truck.global_position.z < start_z - 2.0, "машина едет вперёд")
	_check(truck.global_position.z > 4.0 + 2.1, "стена останавливает (z=%.2f)" % truck.global_position.z)

	Input.action_press("move_back")
	await _frames(90)
	_check(float(_truck.get("_speed")) < -0.5, "задний ход работает")
	Input.action_press("move_left")
	await _frames(40)
	Input.action_release("move_left")
	Input.action_release("move_back")
	_check(absf(truck.rotation.y) > 0.05, "в движении руль поворачивает")
	await _frames(240)
	_check(is_zero_approx(float(_truck.get("_speed"))), "без газа машина докатывается и встаёт")

	_truck.call("exit_vehicle", player)
	var exit_pos := player.global_position
	_check(player.visible and truck.to_local(exit_pos).length() < 4.0, "высадка рядом с машиной")
	await _frames(40)
	_check(player.is_on_floor() and player.global_position.y > -0.2
		and Vector2(player.global_position.x - exit_pos.x, player.global_position.z - exit_pos.z).length() < 0.3,
		"после выхода игрок стоит на земле и не выталкивается")
	wall.queue_free()


func _test_remote_market() -> void:
	print("\n[Удалённый рынок]")
	var story := root.get_node_or_null("Story")
	var market := get_first_node_in_group("remote_market") as Node3D
	_check(market != null, "на карте есть станция удалённого рынка (группа remote_market)")
	_check(story != null, "Story доступен как автолоад")
	if market == null or story == null:
		return

	_world.reset_new_game()
	_check(not bool(story.call("is_remote_market_open")), "рынок закрыт в новой игре")
	_world.apply_intent({"action": "add_item", "item_id": "bottle_kvass_classic", "qty": 4})
	_truck.call("load_all_from_player", _player)
	_truck.global_position = market.global_position + Vector3(0.0, 0.02, 4.0)
	_truck.rotation = Vector3.ZERO
	await _frames(3)
	var closed: Dictionary = _truck.call("deliver_to_market")
	_check_eq(String(closed.get("error", "")), "market_closed", "закрытый рынок отказывает в сдаче")
	_check_eq(int(_truck.call("cargo_total")), 4, "при закрытом рынке груз остаётся в кузове")

	# Открытие по флагу акта: act3_done -> advance_act_if_ready ставит remote_market_open.
	_world.quest_flags["act3_done"] = true
	story.call("advance_act_if_ready")
	_check(bool(_world.quest_flags.get("remote_market_open", false)),
		"акт III завершён -> флаг remote_market_open выставлен")
	_check(bool(story.call("is_remote_market_open")), "рынок открыт после акта III")
	_check(String(market.call("get_alt_prompt", _player)).contains("[R]"),
		"у открытого рынка с пикапом рядом есть подсказка [R]")

	var money_before := int(_world.money)
	var report: Dictionary = _truck.call("deliver_to_market")
	_check(bool(report.get("ok", false)), "открытый рынок принимает груз у станции")
	var base_total := int(report.get("base_total", 0))
	var bonus := int(report.get("bonus", -1))
	_check_eq(bonus, int(round(float(base_total) * 0.20)), "надбавка рынка 20% от суммы рейса")
	_check_eq(int(report.get("total", 0)), base_total + bonus, "итог рынка = сумма + надбавка")
	_check_eq(int(_world.money) - money_before, int(report.get("total", 0)),
		"выручка рынка попадает в деньги")
	_check_eq(int(_world.quest_flags.get("market_revenue", 0)), int(report.get("total", 0)),
		"выручка рынка копится в market_revenue")
	_check_eq(int(_truck.call("cargo_total")), 0, "после сдачи кузов пуст")

	# Слишком далеко: пикап не у станции -> отказ, груз на месте.
	_world.apply_intent({"action": "add_item", "item_id": "bottle_kvass_classic", "qty": 3})
	_truck.call("load_all_from_player", _player)
	_truck.global_position = Vector3(0.0, 0.02, 12.0)
	await _frames(3)
	var far: Dictionary = _truck.call("deliver_to_market")
	_check_eq(String(far.get("error", "")), "too_far", "далеко от станции рынок не принимает груз")
	_check_eq(int(_truck.call("cargo_total")), 3, "при отказе по дистанции груз остаётся в кузове")

	_world.reset_new_game()


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


# ---------------------------------------------------------------------------
# Хелперы
# ---------------------------------------------------------------------------

func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  [PASS] %s" % message)
	else:
		_failures += 1
		printerr("  [FAIL] %s" % message)


func _check_eq(actual: Variant, expected: Variant, message: String) -> void:
	_checks += 1
	if actual == expected:
		print("  [PASS] %s" % message)
	else:
		_failures += 1
		printerr("  [FAIL] %s (ожидалось: %s, получено: %s)" % [
			message, str(expected), str(actual),
		])
