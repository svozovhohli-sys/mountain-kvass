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
	await _test_shop_counter()
	await _test_driving()
	await _test_remote_market()
	_test_refuel()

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
	# Игнат отдаёт игроку саму машину: до Акта I и разговора пикапа во дворе нет.
	_world.quest_flags.erase("act1_done")
	_world.quest_flags.erase("truck_unlocked")
	_truck.call("_sync_availability")
	_check(not (_truck as Node3D).visible, "без ключей Игната машины во дворе не видно")
	_check(String(_truck.call("get_prompt", _player)).is_empty(),
		"без ключей пикап не предлагает взаимодействия")
	# Дальше — как будто разговор с Игнатом уже был.
	_grant_keys()
	_check((_truck as Node3D).visible, "после разговора с Игнатом машина появляется сразу")
	_check(_truck is StaticBody3D, "пикап — StaticBody3D (ловится лучом игрока)")
	_check(_truck.is_in_group("interactable"), "пикап в группе interactable")
	_check(_truck.get_node_or_null("Collision") is CollisionShape3D, "у пикапа есть коллайдер")
	_check(_truck.get_node_or_null("Body") is MultiMeshInstance3D, "кузов собран одним MultiMesh")
	_check(_truck.get_node_or_null("CargoCounter") is Label3D, "на борту есть Label3D-счётчик")
	_check_eq(int(_truck.call("cargo_total")), 0, "кузов пуст на старте")
	_check(String(_truck.call("get_alt_prompt", _player)).is_empty(),
		"у пустого пикапа нет [R]-подсказки (продажи у машины больше нет)")
	_check(String(_truck.call("get_prompt", _player)).contains("[E]"),
		"пикап даёт [E]-подсказку")


func _test_loading() -> void:
	print("\n[Погрузка в кузов]")
	_world.reset_new_game()
	_grant_keys()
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

	# Физический контракт [E]: предмет из рук уходит в кузов, руки пустеют.
	_check(_carry != null, "у игрока есть CarryComponent")
	if _carry != null:
		_check(bool(_carry.call("pick_up", "bottle_kvass_classic")), "бутылка взята в руки")
		_check(bool(_truck.call("load_from_player", _player)), "[E] грузит предмет из рук")
		_check_eq(int(_truck.call("cargo_total")), 9, "в кузове 9 единиц (8 + 1 из рук)")
		_check(not bool(_carry.call("is_carrying")), "после погрузки руки пусты")


func _test_unloading() -> void:
	print("\n[Физическая выгрузка рядом с пикапом]")
	var before := int(_truck.call("cargo_total"))
	var bottles_before := _props_of("bottle_kvass_classic")
	var berries_before := _props_of("forest_berries")
	var unloaded := int(_truck.call("unload_all", _player))
	_check_eq(unloaded, before, "выгружено столько же, сколько лежало")
	_check_eq(int(_truck.call("cargo_total")), 0, "после выгрузки кузов пуст")

	# Невидимого инвентаря у пикапа больше нет: груз уходит в руки и физические
	# тела у борта. Считаем «руки + новые PhysProp» — мир принял всё.
	var in_hands := 1 if (_carry != null and bool(_carry.call("is_carrying"))) else 0
	var new_props := 0
	for node in _props_of("bottle_kvass_classic"):
		if not bottles_before.has(node):
			new_props += 1
	for node in _props_of("forest_berries"):
		if not berries_before.has(node):
			new_props += 1
	_check_eq(new_props + in_hands, before,
		"весь груз выгружен физически: руки + тела у кузова")
	_check(new_props > 0, "рядом с пикапом появились физические предметы")
	_check_eq(int(_world.get_item_count("bottle_kvass_classic")), 0,
		"выгрузка не прячет бутылки в невидимом инвентаре")
	_check_eq(int(_world.get_item_count("forest_berries")), 0,
		"выгрузка не прячет ягоды в невидимом инвентаре")

	# Фикстура: убираем выгруженный груз из мира и освобождаем руки.
	_free_new_props("bottle_kvass_classic", bottles_before)
	_free_new_props("forest_berries", berries_before)
	if _carry != null and bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")


func _test_wholesale() -> void:
	print("\n[Рейс в лавку: опт]")
	_world.reset_new_game()
	_grant_keys()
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
	# Асинхронная: ждёт кадры физики (пикап двигаем к прилавку).
	# Лавки в долине больше нет: [R] у прилавка проверяем на городской лавке.
	print("\n[[R] у прилавка городской лавки]")
	var shop := _valley.get_node_or_null("City/CitySalesShop") as Node3D
	_check(shop != null, "городская лавка на месте")
	if shop == null:
		return
	var shop_point: Vector3 = shop.get("shop_point")
	# Пикап двигаем к прилавку для проверок; в конце возвращаем на стоянку.
	var parked_transform := (_truck as Node3D).global_transform

	_check(String(shop.call("get_alt_prompt", _player)).is_empty(),
		"у пустого пикапа лавка не предлагает принять груз")

	_world.apply_intent({"action": "add_item", "item_id": "bottle_kvass_classic", "qty": 3})
	_truck.call("load_all_from_player", _player)

	# Пикап далеко от прилавка (больше 8.0 м): продажи нет, деньги не меняются.
	_truck.global_position = shop_point + Vector3(0.0, 0.02, 20.0)
	_truck.rotation = Vector3.ZERO
	await _frames(3)
	var far_prompt := String(shop.call("get_alt_prompt", _player))
	_check(far_prompt.is_empty(),
		"далёкий пикап: городская лавка не зовёт [R]: '%s'" % far_prompt)
	var money_before := int(_world.money)
	shop.call("alt_interact", _player)
	_check_eq(int(_world.money), money_before, "продажа у далёкой машины не приносит денег")
	_check_eq(int(_truck.call("cargo_total")), 3, "при далёком пикапе груз остаётся в кузове")

	# Пикап у прилавка: груз принимается.
	_truck.global_position = shop_point + Vector3(0.0, 0.02, 3.0)
	await _frames(3)
	var prompt := String(shop.call("get_alt_prompt", _player))
	_check(prompt.contains("[R]") and prompt.contains("пикап"),
		"[R] у прилавка предлагает принять груз с пикапа: '%s'" % prompt)
	money_before = int(_world.money)
	shop.call("alt_interact", _player)
	_check(int(_world.money) > money_before, "сдача груза у лавки принесла деньги")
	_check_eq(int(_truck.call("cargo_total")), 0, "после сдачи кузов пуст")
	_check(String(shop.call("get_alt_prompt", _player)).is_empty(),
		"пустой кузов больше не предлагается у прилавка")

	# [R] у самого пикапа больше не продаёт: только физическая выгрузка у борта.
	_world.apply_intent({"action": "add_item", "item_id": "bottle_kvass_classic", "qty": 2})
	_truck.call("load_all_from_player", _player)
	var truck_prompt := String(_truck.call("get_alt_prompt", _player))
	_check(truck_prompt.contains("Выгрузить"),
		"[R] у пикапа предлагает только выгрузку: '%s'" % truck_prompt)
	money_before = int(_world.money)
	var props_before_truck := _props_of("bottle_kvass_classic")
	var hands_before := _carry != null and bool(_carry.call("is_carrying"))
	_truck.call("alt_interact", _player)
	_check_eq(int(_world.money), money_before, "[R] у пикапа не продаёт товар")
	_check_eq(int(_truck.call("cargo_total")), 0, "[R] у пикапа выгружает кузов")
	var landed := 0
	for node in _props_of("bottle_kvass_classic"):
		if not props_before_truck.has(node):
			landed += 1
	if _carry != null and not hands_before and bool(_carry.call("is_carrying")):
		landed += 1
	_check_eq(landed, 2, "выгруженные бутылки лежат у пикапа физически (руки/тела)")
	_check_eq(int(_world.get_item_count("bottle_kvass_classic")), 0,
		"выгруженные бутылки не уходят в невидимый инвентарь")
	_free_new_props("bottle_kvass_classic", props_before_truck)
	if _carry != null and bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")

	(_truck as Node3D).global_transform = parked_transform
	await _frames(3)
	_world.reset_new_game()


func _test_driving() -> void:
	print("\n[Езда и коллизии]")
	var truck := _truck as Node3D
	var player := _player as CharacterBody3D
	# Машина уже у игрока: коллайдеры должны быть включены для проверок ниже.
	_grant_keys()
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

	# Ключи: нужны акт I (act1_done) И разговор с Игнатом (truck_unlocked).
	# Литералы флагов, т.к. в --script автолоад Story не виден.
	_world.quest_flags.erase("truck_unlocked")
	_world.quest_flags.erase("act1_done")
	await _frames(2)
	_check(not truck.visible, "без ключей машины не видно (флаг сменился — синхронизация сама)")
	_check(String(_truck.call("get_prompt", player)).is_empty(), "без ключей нет подсказки у машины")
	_check((_truck.get_node("Collision") as CollisionShape3D).disabled,
		"без ключей коллайдер пикапа выключен")
	_check(not bool(_truck.call("try_enter", player)), "без ключей от Игната пикап не пускает")
	_world.quest_flags["truck_unlocked"] = true
	await _frames(2)
	_check(not truck.visible, "одного truck_unlocked без act1_done мало — машины нет")
	_check(not bool(_truck.call("try_enter", player)),
		"одного truck_unlocked без act1_done мало — пикап не пускает")
	_world.quest_flags["act1_done"] = true
	await _frames(2)
	_check(truck.visible, "ключи выданы — машина появилась сразу")
	_check(not (_truck.get_node("Collision") as CollisionShape3D).disabled,
		"с ключами коллайдер пикапа включён")

	# Предмет в руках мешает сесть; после того как руки пусты — пускает.
	_check(_carry != null, "у игрока есть CarryComponent")
	if _carry != null:
		_check(bool(_carry.call("pick_up", "bottle_kvass_classic")), "бутылка взята в руки")
		_check(not bool(_truck.call("try_enter", player)),
			"предмет в руках — за руль не сесть")
		_carry.call("consume_carried")
	# Фикстура: ключи выданы, как после разговора с механиком.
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
	_grant_keys()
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


func _test_refuel() -> void:
	print("\n[Канистра и заправка пикапа]")
	_world.reset_new_game()
	_grant_keys()
	_world.quest_flags.erase("canister_given")
	_world.quest_flags.erase("pickup_fueled")
	_check_eq(float(_truck.call("drive_max_x")), 62.0, "до заправки граница X = 62")
	if _carry == null:
		_check(false, "у игрока есть CarryComponent")
		return
	_player.global_position = (_truck as Node3D).global_position + Vector3(-2.5, 0.2, 0.0)
	_truck.call("interact", _player)
	_check(not bool(_world.quest_flags.get("pickup_fueled", false)),
		"без канистры [E] пикап не заправляет")
	_check(not String(_truck.call("get_prompt", _player)).contains("Заправить"),
		"без канистры нет подсказки «заправить»")
	_check(bool(_carry.call("pick_up", "canister")), "канистра взята в руки")
	_check(String(_truck.call("get_prompt", _player)).contains("[E] Заправить"),
		"с канистрой в руках подсказка предлагает заправить")
	_truck.call("interact", _player)
	_check(bool(_world.quest_flags.get("pickup_fueled", false)),
		"[E] с канистрой ставит флаг pickup_fueled")
	_check(not bool(_carry.call("is_carrying")), "канистра израсходована и убрана из рук")
	_check_eq(float(_truck.call("drive_max_x")), 520.0, "после заправки граница X = 520")
	_world.reset_new_game()


func _grant_keys() -> void:
	# Игнат отдал машину: оба флага, как после завершения Акта I и разговора.
	_world.quest_flags["act1_done"] = true
	_world.quest_flags["truck_unlocked"] = true
	if _truck != null:
		_truck.call("_sync_availability")


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


## Физические тела предмета в дереве. После перехода на физическую выгрузку
## у пикапа в этой группе лежит всё, что «вывалилось» из кузова.
func _props_of(item_id: String) -> Array:
	var found: Array = []
	for node in get_nodes_in_group("phys_prop"):
		if String(node.get("item_id")) == item_id:
			found.append(node)
	return found


## Убрать тела, появившиеся после замера: тест не должен оставлять мусор в мире.
func _free_new_props(item_id: String, before: Array) -> void:
	for node in _props_of(item_id):
		if not before.has(node):
			node.queue_free()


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
