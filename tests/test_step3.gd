extends SceneTree
## Headless-тесты Шага 3: станции, мини-игры, этикетка, лавка, NPC, крафт.
## Запуск:
##   godot --headless --path <project> --script res://tests/test_step3.gd
## Код возврата 0 — все проверки прошли, 1 — есть падения.
##
## Как и в test_core/test_step2, автолоады ищутся через /root: в режиме
## `--script` глобальные имена компилируются позже этого файла.
##
## Тест проходит полный цикл Фазы 1..2.2 через публичные методы станций
## (plant/water/harvest/roast/boil/ferment/bottle/craft) и WorldState intents,
## но предметы существуют физически: руки игрока (CarryComponent), кузов
## тачки и кузов пикапа, а не скрытый словарь-инвентарь. Станции спрашивают
## ItemAccess.count_near у своей точки, поэтому тест возит тачку/пикап к
## станкам ровно так же, как это делал бы игрок.

const VALLEY_PATH := "res://world/valley/valley.tscn"
const TEST_LABEL_ID := "step3_lbl"

const ItemAccessScript := preload("res://core/item_access.gd")
const PhysPropScript := preload("res://entities/physics/phys_prop.gd")
const ShopCatalogScript := preload("res://data/shop_catalog.gd")

const PLAYER_START := Vector3(0.0, 0.2, 8.4)

var _world: Node
var _bus: Node
var _labels: Node
var _registry: Node
var _valley: Node
var _player: Node
var _carry: Node

var _failures := 0
var _checks := 0


func _init() -> void:
	await process_frame

	print("=== Empire of Kvass :: step 3 tests ===")
	_world = root.get_node_or_null("WorldState")
	_bus = root.get_node_or_null("EventBus")
	_labels = root.get_node_or_null("LabelStore")
	_registry = root.get_node_or_null("Registry")
	if _world == null or _bus == null or _labels == null or _registry == null:
		printerr("RESULT: FAIL (автолоады не найдены)")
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

	_test_scene()
	_test_sawmill()
	await _test_harvester()
	await _test_export_orders()
	await _test_station_tiers()
	await _test_conveyor()
	await _test_journal()
	await _test_cheat_all_upgrades()
	await _test_story_cutscenes()
	await _test_cycle()

	print("\n--- итог: %d проверок, %d падений ---" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: PASS")
		quit(0)
	else:
		printerr("RESULT: FAIL")
		quit(1)


# ---------------------------------------------------------------------------
# Сцена: все станции на своих местах
# ---------------------------------------------------------------------------

func _test_scene() -> void:
	print("\n[Сцена: станции]")
	var stations := _valley.get_node_or_null("Stations")
	_check(stations != null, "есть узел Stations")

	var expected_nodes := [
		"Plot01", "Plot02", "Plot03", "Plot04", "Plot05", "Plot06",
		"Stream", "OvenStation", "BoilerStation", "BarrelStation",
		"BottlingStation", "LabelStation", "Stepan", "Workbench",
		"BlueprintPickup", "BlueprintBreadCutter", "BlueprintAutoBottler",
		"ResourceBirch", "ResourcePine", "ResourceScrap",
		"ResourceCloth", "ResourceRope",
	]
	for node_name in expected_nodes:
		_check(_node("Stations/%s" % node_name) != null, "узел Stations/%s" % node_name)
	_check(_node("Stations/Shop") == null, "старого узла Shop в долине нет")
	_check(_node("Stations/ValleyShop") == null,
		"вырезанной Сельской лавки (Stations/ValleyShop) в долине нет")

	for index in range(1, 7):
		var plot := _node("Stations/Plot%02d" % index)
		_check(plot != null, "Plot%02d на месте" % index)
		if plot == null:
			continue
		_check_eq(String(plot.get("plot_id")), "plot_%02d" % index, "Plot%02d.plot_id" % index)
		_check_eq(String(plot.get("station_id")), "plot_%02d" % index, "Plot%02d.station_id" % index)
		_check(plot.is_in_group("interactable"), "Plot%02d в группе interactable" % index)
		_check(plot.get_node_or_null("RyeVisual/Stalks") is MeshInstance3D,
			"Plot%02d имеет меш ржи (растёт от 0.2 до 1.0)" % index)
		_check(plot.get_node_or_null("Collision") is CollisionShape3D,
			"Plot%02d имеет коллайдер" % index)

	for entry in [
		["OvenStation", "stepan_oven_01"],
		["BoilerStation", "stepan_boiler_01"],
		["BarrelStation", "stepan_barrel_01"],
		["BottlingStation", "stepan_bottling_01"],
		["LabelStation", "stepan_labels_01"],
		["Workbench", "shed_workbench_01"],
	]:
		var node := _node("Stations/%s" % entry[0])
		if node == null:
			continue
		_check_eq(String(node.get("station_id")), String(entry[1]), "%s.station_id" % entry[0])
		_check(node.is_in_group("interactable"), "%s в группе interactable" % entry[0])
		_check(String(node.call("get_prompt", _player)).contains("[E]"),
			"%s даёт [E]-подсказку" % entry[0])

	var stepan := _node("Stations/Stepan")
	_check(stepan != null and String(stepan.call("get_prompt", _player)).contains("Степан"),
		"Степан отвечает подсказкой")
	_check(stepan != null and stepan.get_node_or_null("Body") != null, "у Степана есть силуэт")

	var label_station := _node("Stations/LabelStation")
	_check(label_station != null and label_station.get_node_or_null("BottlePreview/Bottle1/Label") != null,
		"на столе этикеток есть 3D-бутылка с полосой этикетки")
	_check(label_station != null and label_station.get_node_or_null("BottlePreview/Bottle3") != null,
		"на столе этикеток три бутылки")

	var pickup := _node("Stations/BlueprintPickup")
	_check(pickup != null and String(pickup.get("machine_id")) == "handcart",
		"чертёж тачки лежит в сарае (machine_id = handcart)")

	# Фаза 2.2: два новых чертежа тоже лежат в мире, а не продаются.
	var bread_pickup := _node("Stations/BlueprintBreadCutter")
	_check(bread_pickup != null and String(bread_pickup.get("machine_id")) == "bread_cutter",
		"чертёж сухарорезки лежит в сарае (machine_id = bread_cutter)")
	var bottler_pickup := _node("Stations/BlueprintAutoBottler")
	_check(bottler_pickup != null and String(bottler_pickup.get("machine_id")) == "auto_bottler",
		"чертёж разливочного станка лежит у розлива (machine_id = auto_bottler)")

	var layer := _valley.get_node_or_null("MinigameLayer")
	_check(layer != null and layer.is_in_group("minigame_layer"), "MinigameLayer в группе minigame_layer")
	if layer != null:
		var canvas := layer.get_node_or_null("LabelCanvas")
		_check(canvas != null, "LabelCanvas встроен в valley.tscn")
		_check(canvas is MinigameBase, "LabelCanvas — MinigameBase")
		if canvas != null:
			var texture_rect := canvas.get_node_or_null("Panel/Margin/VBox/CanvasFrame/Canvas") as TextureRect
			_check(texture_rect != null, "у холста есть TextureRect")
			if texture_rect != null:
				_check_eq(texture_rect.custom_minimum_size, Vector2(320, 320), "холст увеличен до 320×320")
				_check(texture_rect.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
					"холст использует nearest-фильтр")

	var interactables := get_nodes_in_group("interactable")
	_check(interactables.size() >= 20,
		"в группе interactable >= 20 объектов (%d)" % interactables.size())


# ---------------------------------------------------------------------------
# Лесопилка за западным тоннелем
# ---------------------------------------------------------------------------

func _test_sawmill() -> void:
	print("\n[Лесопилка за западным тоннелем]")
	_world.reset_new_game()
	var sawmill := _node("Sawmill")
	_check(sawmill != null, "зона Sawmill создаётся в долине")
	if sawmill == null:
		return
	_check(_node("Sawmill/Yard") != null, "двор лесопилки построен (навес, пилорама)")
	_check(_node("Sawmill/Yard/Mesh") is MeshInstance3D, "двор — один меш с цветом в вершинах")
	_check(_node("Sawmill/VanWreck") != null, "нерабочий грузовик стоит во дворе")
	_check(_node("Sawmill/SawmillStack") != null, "штабель брёвен стоит во дворе")
	_check(_node("Sawmill/SawmillForest") is MultiMeshInstance3D, "лес вокруг — один MultiMesh")

	var logs := get_nodes_in_group("sawmill_block_log")
	_check_eq(logs.size(), 16, "завал на въезде: 16 брёвен-пропов")
	var first_log: Node = logs[0] if not logs.is_empty() else null
	_check(first_log != null and String(first_log.get("item_id")) == "sawmill_log",
		"бревно завала — физический проп sawmill_log")
	_check(first_log != null and bool(first_log.get("freeze")),
		"брёвна завала заморожены, пока лежат в куче")
	_check(_node("Sawmill/YardColliders") != null, "у двора есть коллизии (столбы, станок, грузовик)")

	# Пилорама: до расчистки завала не работает.
	var machine := _node("Sawmill/SawmillMachine")
	_check(machine != null, "пилорама стоит в навесе")
	_check(machine != null and String(machine.call("get_prompt", _player)).contains("разберите завал"),
		"до расчистки пилорама просит разобрать завал")
	if machine != null:
		machine.call("interact", _player)
	_check_eq(int(_world.quest_flags.get("sawmill_stack_logs", 0)), 0,
		"до расчистки пилорама не пилит")

	# Штабель: 15 брёвен уже лежат, шестнадцатое несём в руках.
	_world.quest_flags["sawmill_stack_logs"] = 15
	_carry.call("pick_up", "sawmill_log")
	var stack := _node("Sawmill/SawmillStack")
	_check(String(stack.call("get_prompt", _player)).contains("[E] Сложить брёвна"),
		"штабель предлагает сложить брёвна, когда есть что нести")
	stack.call("interact", _player)
	_check_eq(int(_world.quest_flags.get("sawmill_stack_logs", 0)), 16,
		"штабель принял 16-е бревно")
	_check(bool(_world.quest_flags.get("sawmill_cleared", false)),
		"16 брёвен в штабеле ставят sawmill_cleared")
	_check(bool(stack.call("is_cleared")), "штабель видит флаг расчистки")
	_check((_world.blueprints_known as Array).has("greenhouse"),
		"расчистка лесопилки открывает чертёж парника")
	var stack_mm: MultiMesh = stack.get("_stack_mm")
	_check(stack_mm != null and stack_mm.visible_instance_count == 16,
		"визуал штабеля показывает 16 брёвен")
	# Повторный [E] после расчистки ничего не ломает.
	stack.call("interact", _player)
	_check(bool(_world.quest_flags.get("sawmill_cleared", false)),
		"повторный [E] у полного штабеля безопасен")

	# Пилорама после расчистки: [E] — 1 бревно → 2 доски, [R] — улучшенные доски.
	_check_eq(int(stack.call("stored")), 16, "в штабеле 16 брёвен после расчистки")
	if machine != null:
		_check(String(machine.call("get_prompt", _player)).begins_with("[E] Пилорама"),
			"пилорама предлагает распилить бревно")
		machine.call("interact", _player)
		_check_eq(int(stack.call("stored")), 15, "распил списал 1 бревно из штабеля")
		_check(ItemAccessScript.count_near(self, machine.global_position, "boards") >= 2,
			"пилорама выдала 2 доски (у станка)")
		_check(String(machine.call("get_alt_prompt", _player)).begins_with("[R] Пилорама"),
			"у пилорамы есть [R] на улучшенные доски")
		machine.call("alt_interact", _player)
		_check_eq(int(stack.call("stored")), 14, "улучшенные доски списывают бревно")
		_check(ItemAccessScript.count_near(self, machine.global_position, "fine_boards") >= 1,
			"пилорама выдала улучшенную доску")
		# Штабель принимает и новые брёвна на пилораму (сверх 16).
		_carry.call("pick_up", "sawmill_log")
		stack.call("interact", _player)
		_check_eq(int(stack.call("stored")), 15, "после расчистки штабель принимает брёвна на пилораму")
	# Фургон: после расчистки у пилорамы появился двигатель-проп, в грузовик его,
	# и старый грузовик становится фургоном с кузовом на 48 мест.
	var engines := get_nodes_in_group("sawmill_engine")
	_check_eq(engines.size(), 1, "после расчистки у пилорамы появился двигатель-проп")
	_check(not engines.is_empty() and String(engines[0].get("item_id")) == "engine",
		"двигатель-проп — предмет engine")
	var van := _node("Sawmill/SawmillVan")
	_check(van != null, "старый грузовик на лесопилке — интерактив SawmillVan")
	if van != null:
		_check(not bool(van.call("is_built")), "до двигателя фургон не на ходу")
		_check(String(van.call("get_prompt", _player)).contains("без двигателя"),
			"без двигателя грузовик просит мотор")
		van.call("interact", _player)
		_check(not bool(van.call("is_built")), "без двигателя в руках фургон не собирается")
		_carry.call("pick_up", "engine")
		_check(String(van.call("get_prompt", _player)).contains("Поставить двигатель"),
			"с двигателем в руках грузовик предлагает его поставить")
		van.call("interact", _player)
		_check(bool(van.call("is_built")), "двигатель в руках превращает грузовик в фургон")
		_check(bool(_world.quest_flags.get("van_built", false)), "флаг van_built выставлен")
		_check(not bool(_carry.call("is_carrying")), "двигатель ушёл в грузовик")
		# Кузов фургона: 48 мест, грузит из рук, выгружает [R].
		_check_eq(int(van.get("MAX_ITEMS")), 48, "кузов фургона — 48 мест")
		_carry.call("pick_up", "boards")
		van.call("interact", _player)
		_check_eq(int(van.call("count_of", "boards")), 1, "фургон принял доски из рук")
		_check(ItemAccessScript.count_near(self, van.global_position, "boards") >= 1,
			"ItemAccess видит кузов фургона рядом")
		_check(String(van.call("get_alt_prompt", _player)).contains("Выгрузить"),
			"у фургона есть [R] выгрузить")
		van.call("alt_interact", _player)
		_check_eq(int((van.get("items") as Array).size()), 0, "фургон выгружен")
		_check(ItemAccessScript.count_near(self, van.global_position, "boards") >= 1,
			"выгруженные доски остались физически у фургона")
		_world.quest_flags.erase("van_built")
		_world.quest_flags.erase("sawmill_engine_spawned")
	for engine in engines:
		if is_instance_valid(engine):
			engine.free()

	# Парник: до стройки скрыт, после craft_machine("greenhouse") виден и ускоряет рожь.
	var plot_script: GDScript = load("res://stations/milling/plot_interactable.gd")
	var greenhouse := _node("Sawmill/GreenhouseProp")
	_check(greenhouse != null, "узел GreenhouseProp создаётся на лесопилке")
	if greenhouse != null:
		_check(not bool(greenhouse.get("_prop").visible), "до стройки парник скрыт")
		_check(not bool(greenhouse.get("_glass").visible), "до стройки стёкла парника скрыты")
		_check(not bool(greenhouse.call("is_built")), "до стройки парник не построен")
		_check(is_equal_approx(float(plot_script.call("growth_multiplier")), 1.0),
			"без парника рост ржи ×1.0")
		_world.apply_intent({"action": "craft_machine", "machine_id": "greenhouse"})
		_check(bool(greenhouse.call("is_built")), "craft_machine(greenhouse) строит парник")
		_check(bool(greenhouse.get("_prop").visible), "построенный парник виден")
		_check(bool(greenhouse.get("_glass").visible), "стёкла построенного парника видны")
		_check(is_equal_approx(float(plot_script.call("growth_multiplier")), 2.0),
			"с парником рост ржи ×2.0")
		(_world.machines_built as Array).erase("greenhouse")
		(_world.blueprints_known as Array).erase("greenhouse")
		_world.apply_intent({"action": "set_quest_step", "step_id": String(_world.quest_step), "text": ""})
	# Пикап: после act2_done проезд через тоннель до завала, после расчистки —
	# весь двор лесопилки; земля за западным порталом плоская (y = 0).
	var truck := get_first_node_in_group("pickup_truck")
	_check(truck != null, "пикап есть в сцене (группа pickup_truck)")
	if truck != null:
		_check_eq(float(truck.call("drive_min_x")), -226.0,
			"после расчистки пикап едет до двора лесопилки (-226)")
		_world.quest_flags.erase("sawmill_cleared")
		_world.quest_flags["sawmill_unlocked"] = true
		_check_eq(float(truck.call("drive_min_x")), -134.0,
			"с sawmill_unlocked (50k) пикап едет до завала (-134)")
		_world.quest_flags.erase("sawmill_unlocked")
		_world.quest_flags["act2_done"] = true
		_check_eq(float(truck.call("drive_min_x")), -134.0,
			"старый сейв с act2_done: пикап тоже едет до завала (-134)")
		_world.quest_flags.erase("act2_done")
		_check_eq(float(truck.call("drive_min_x")), -62.0,
			"без открытых ворот пикап не едет западнее -62")
		_check(is_equal_approx(float(truck.call("_ground_height", -160.0, 59.0)), 0.0),
			"земля лесопилки под колёсами пикапа плоская (0)")
	_world.quest_flags.erase("sawmill_cleared")
	_world.quest_flags.erase("sawmill_stack_logs")
	stack.call("_refresh")


# ---------------------------------------------------------------------------
# Пахарь: 3 тира у огорода (покупка в магазине города после лесопилки)
# ---------------------------------------------------------------------------

func _test_harvester() -> void:
	print("\n[Пахарь: 3 тира у огорода]")
	_world.reset_new_game()
	await process_frame
	var props_before := _snapshot_props()
	var harvester := _node("HarvesterProp")
	_check(harvester != null, "HarvesterProp создан в долине")
	if harvester == null:
		return
	var plot1 := _node("Stations/Plot01")
	_check(plot1 != null and plot1.is_in_group("plots"), "грядки в группе plots")
	_check_eq(int(harvester.call("get_tier")), 0, "сначала Пахарь не куплен (тир 0)")
	_check(not bool(harvester.get("_visual").visible), "некупленный Пахарь не виден")
	_check(harvester.global_position.distance_to(plot1.global_position) < 12.0,
		"Пахарь стоит у огорода")

	var shop_point := Vector3(292.0, 0.0, 59.0)
	var supply_ui = load("res://ui/shop_ui.gd").new()
	supply_ui.name = "HarvesterShopUi"
	supply_ui.mode = "city_supply"
	supply_ui.shop_point = shop_point
	_valley.get_node("MinigameLayer").add_child(supply_ui)
	await process_frame
	supply_ui.call("open", {})
	await process_frame
	_check(not bool(supply_ui.call("_upgrades_open")), "улучшения магазина закрыты до лесопилки")
	_check(not bool(supply_ui.call("buy_harvester_tier")), "без лесопилки Пахарь не покупается")
	_world.quest_flags["sawmill_cleared"] = true
	_world.apply_intent({"action": "add_money", "amount": 200000})
	supply_ui.call("_rebuild")
	await process_frame
	_check(bool(supply_ui.call("_upgrades_open")), "после расчистки лесопилки улучшения открыты")
	var harvester_cards: Array = []
	for node in supply_ui.find_children("*", "Label", true, false):
		var label := node as Label
		if label != null and label.text.begins_with("Пахарь"):
			harvester_cards.append(label.text)
	_check(not harvester_cards.is_empty(), "в магазине есть карточка Пахаря")
	var money_before := int(_world.money)
	_check(bool(supply_ui.call("buy_harvester_tier")), "тир 1 Пахаря куплен")
	_check_eq(money_before - int(_world.money), 25000, "тир 1 Пахаря стоит 25 000 ₽")
	_check_eq(int(harvester.call("get_tier")), 1, "тир Пахаря = 1")
	_check(bool(harvester.get("_visual").visible), "Пахарь виден после покупки")
	_check(not bool(harvester.get("_water_parts").visible), "тир 1: бочки-поливалки ещё нет")

	# Тир 1: сеет пустые грядки семенами из рук (plot_01 — первая по кругу).
	_carry.call("pick_up", "rye_seeds")
	for i in 8:
		harvester.call("tick_once")
		if String(_world.get_plot("plot_01").get("crop", "")) == "rye":
			break
	_check_eq(String(_world.get_plot("plot_01").get("crop", "")), "rye",
		"тир 1 засевает пустую грядку семенами из рук")
	_check(not bool(_carry.call("is_carrying")), "семя списано из рук")
	_check(not bool(_world.get_plot("plot_01").get("watered", false)),
		"тир 1 не поливает — грядка сухая")
	# Пока пустых грядок с семенами нет, Пахарь просто пропускает шаги.
	harvester.call("tick_once")

	# Тир 2: 60 000 ₽ + 4 доски у прилавка; поливает без ведра.
	_check(not bool(supply_ui.call("buy_harvester_tier")),
		"тир 2 без досок у прилавка не покупается")
	_check_eq(int(harvester.call("get_tier")), 1, "тир остался 1 без досок")
	ItemAccessScript.give_near(self, shop_point, "boards", 4, true)
	await process_frame
	var money2 := int(_world.money)
	_check(bool(supply_ui.call("buy_harvester_tier")), "тир 2 Пахаря куплен (деньги + 4 доски)")
	_check_eq(money2 - int(_world.money), 60000, "тир 2 Пахаря стоит 60 000 ₽")
	_check_eq(int(harvester.call("get_tier")), 2, "тир Пахаря = 2")
	_check(bool(harvester.get("_water_parts").visible), "тир 2: бочка с водой видна")
	for i in 8:
		harvester.call("tick_once")
		if bool(_world.get_plot("plot_01").get("watered", false)):
			break
	_check(bool(_world.get_plot("plot_01").get("watered", false)),
		"тир 2 поливает растущую рожь без ведра")
	_check(String(_world.get_plot("plot_01").get("crop", "")) == "rye",
		"после полива рожь на месте")

	# Тир 3: 120 000 ₽ + 4 улучшенные доски; собирает урожай и сеет заново.
	_check(not bool(supply_ui.call("buy_harvester_tier")),
		"тир 3 без улучшенных досок не покупается")
	ItemAccessScript.give_near(self, shop_point, "fine_boards", 4, true)
	_world.apply_intent({"action": "add_money", "amount": 100000})
	await process_frame
	var money3 := int(_world.money)
	_check(bool(supply_ui.call("buy_harvester_tier")), "тир 3 Пахаря куплен (деньги + 4 улучш. доски)")
	_check_eq(money3 - int(_world.money), 120000, "тир 3 Пахаря стоит 120 000 ₽")
	_check_eq(int(harvester.call("get_tier")), 3, "тир Пахаря = 3")
	_check(bool(harvester.get("_harvest_parts").visible), "тир 3: ящик урожая и серп видны")
	_world.apply_intent({"action": "set_plot", "plot_id": "plot_01", "data": {"growth": 1.0}})
	var grains_before := ItemAccessScript.count_near(self, plot1.global_position, "rye_grain")
	for i in 8:
		harvester.call("tick_once")
		if String(_world.get_plot("plot_01").get("crop", "")).is_empty():
			break
	_check(String(_world.get_plot("plot_01").get("crop", "")).is_empty(),
		"тир 3 собирает созревшую рожь")
	_check(ItemAccessScript.count_near(self, plot1.global_position, "rye_grain") > grains_before,
		"собранное зерно упало у грядки")
	# Семена снова в руках — через круг Пахарь засеет освободившуюся грядку
	# (первую пустую по кругу: это может быть и соседняя plot_02).
	_check(bool(_carry.call("pick_up", "rye_seeds")), "семена снова в руках для пересева")
	var replanted := false
	for i in 12:
		harvester.call("tick_once")
		if not bool(_carry.call("is_carrying")):
			replanted = true
			break
	_check(replanted, "тир 3 засевает освободившуюся грядку заново")
	var any_rye := false
	for pid in ["plot_01", "plot_02", "plot_03", "plot_04", "plot_05", "plot_06"]:
		if String(_world.get_plot(pid).get("crop", "")) == "rye":
			any_rye = true
	_check(any_rye, "после пересева есть засеянная грядка")

	supply_ui.call("cancel")
	supply_ui.queue_free()
	await process_frame
	_world.quest_flags.erase("sawmill_cleared")
	_world.stations.erase("garden_harvester_01")
	_world.apply_intent({"action": "set_plot", "plot_id": "plot_01",
		"data": {"crop": "", "growth": 0.0, "watered": false, "quality": 1.0}})
	_world.apply_intent({"action": "set_quest_step", "step_id": String(_world.quest_step), "text": ""})
	_free_props_since(props_before)
	await process_frame


# ---------------------------------------------------------------------------
# Экспортные заказы города (×3, после расчистки лесопилки)
# ---------------------------------------------------------------------------

func _test_export_orders() -> void:
	print("\n[Экспортные заказы города (×3)]")
	_world.reset_new_game()
	await process_frame
	var props_before := _snapshot_props()
	var export_script: GDScript = load("res://core/export_orders.gd")
	_check((export_script.call("ensure_daily", 1) as Array).is_empty(),
		"без лесопилки экспортных заказов нет")
	_check(not (export_script.call("active") as Array).size() > 0, "активных заказов без лесопилки нет")
	_world.quest_flags["sawmill_cleared"] = true
	var orders: Array = export_script.call("ensure_daily", 1)
	_check(orders.size() >= 1 and orders.size() <= 2, "после лесопилки на день 1–2 экспортных заказа")
	if orders.is_empty():
		return
	var order: Dictionary = orders[0]
	_check(String(order.get("id", "")).begins_with("e_s1_"), "id экспортного заказа e_s1_..")
	_check_eq(int(order.get("multiplier", 0)), 3, "множитель экспорта ×3")
	_check_eq(int(order.get("reward", 0)),
		int(round(float(order["base_price"]) * float(order["qty"]) * 3.0)),
		"награда = базовая цена × кол-во × 3")
	_check((export_script.call("active") as Array).size() == orders.size(),
		"все заказы дня активны")
	_check((export_script.call("ensure_daily", 1) as Array).size() == orders.size(),
		"повторный ensure_daily в тот же день не плодит заказы")
	# Детерминированность: тот же день — тот же набор.
	var first_ids: Array = []
	for entry in orders:
		first_ids.append(String(entry.get("id", "")))

	# В лавке города (city_sales) секция появилась и заказ сдаётся.
	var city_point := Vector3(150.0, 0.0, 59.0)
	var sales_ui = load("res://ui/shop_ui.gd").new()
	sales_ui.name = "ExportShopUi"
	sales_ui.mode = "city_sales"
	sales_ui.shop_point = city_point
	_valley.get_node("MinigameLayer").add_child(sales_ui)
	await process_frame
	sales_ui.call("open", {})
	await process_frame
	var texts: Array = []
	for node in sales_ui.find_children("*", "Label", true, false):
		texts.append(String((node as Label).text))
	var has_export := false
	for text in texts:
		if text.begins_with("Экспортные заказы"):
			has_export = true
	_check(has_export, "city_sales: секция экспортных заказов видна после лесопилки")
	_check(bool(sales_ui.call("_export_open")), "секция экспорта открыта флагом лесопилки")

	var item_id := String(order["item_id"])
	var qty := int(order["qty"])
	ItemAccessScript.give_near(self, city_point, item_id, qty, true)
	await process_frame
	var money_before := int(_world.money)
	_check(not bool(sales_ui.call("deliver_export_order", "e_s1_99")), "несуществующий заказ не сдаётся")
	var delivered := bool(sales_ui.call("deliver_export_order", String(order["id"])))
	_check(delivered, "экспортный заказ сдан в лавке города")
	_check_eq(int(_world.money) - money_before, int(order["reward"]), "выплачена награда ×3")
	_check_eq(String(order.get("status", "")), "done", "заказ помечен выполненным")
	_check_eq(ItemAccessScript.count_near(self, city_point, item_id), 0, "товар списан у прилавка")
	_check_eq(int(_world.quest_flags.get("export_completed", 0)), 1,
		"счётчик сданных экспортных заказов = 1")
	_check(not bool(sales_ui.call("deliver_export_order", String(order["id"]))),
		"повторно сданный заказ не сдаётся")

	# Просрочка: активный заказ с истёкшим сроком гаснет при ensure_daily.
	for entry in _world.export_orders:
		if entry is Dictionary and String(entry.get("status", "")) == "active":
			entry["deadline_day"] = 2
	var day_two_orders: Array = export_script.call("ensure_daily", 3)
	_check(day_two_orders.size() >= 1 and day_two_orders.size() <= 2, "на день 3 город прислал новые заказы")
	var all_expired := true
	for entry in _world.export_orders:
		if entry is Dictionary and String(entry.get("id", "")) in first_ids \
				and String(entry.get("status", "")) == "active":
			all_expired = false
	_check(all_expired, "старые активные заказы с истёкшим сроком погашены")
	_check_eq(String(order.get("status", "")), "done", "сданный заказ остался done")

	# Сохранение/загрузка: export_orders уезжает в сейв и возвращается.
	var saved: Dictionary = _world.to_dict()
	_check(saved.has("export_orders") and (saved["export_orders"] as Array).size() >= 2,
		"to_dict содержит export_orders")
	var saved_count := (saved["export_orders"] as Array).size()
	_world.export_orders.clear()
	_check(_world.from_dict(saved), "from_dict принял сейв с export_orders")
	_check_eq(_world.export_orders.size(), saved_count, "from_dict восстановил export_orders")
	_check_eq(String((_world.export_orders[0] as Dictionary).get("id", "")), String(first_ids[0]),
		"id первого экспортного заказа сохранился")
	_check(bool(export_script.call("is_open")), "экспорт открыт после загрузки (флаг лесопилки в сейве)")

	sales_ui.call("cancel")
	sales_ui.queue_free()
	await process_frame
	_world.quest_flags.erase("sawmill_cleared")
	_free_props_since(props_before)
	await process_frame


# ---------------------------------------------------------------------------
# Тиры станков 2–3 (магазин города, доски с пилорамы)
# ---------------------------------------------------------------------------

func _test_station_tiers() -> void:
	print("\n[Тиры станков 2–3 (магазин города)]")
	_world.reset_new_game()
	await process_frame
	var props_before := _snapshot_props()
	var shop_point := Vector3(292.0, 0.0, 59.0)
	var ui = load("res://ui/shop_ui.gd").new()
	ui.name = "TierShopUi"
	ui.mode = "city_supply"
	ui.shop_point = shop_point
	_valley.get_node("MinigameLayer").add_child(ui)
	await process_frame
	ui.call("open", {})
	await process_frame
	_world.quest_flags["sawmill_cleared"] = true
	_world.apply_intent({"action": "add_money", "amount": 500000})
	ui.call("_rebuild")
	await process_frame
	var cards: Array = []
	for node in ui.find_children("*", "Label", true, false):
		var label := node as Label
		if label != null and (label.text.contains("Печь · тир") or label.text.contains("Конвейер · ур")):
			cards.append(label.text)
	_check(cards.size() >= 2, "в магазине есть карточки тиров печи и конвейера")
	# Без крафтового станка тира 1 печь не улучшить.
	_check(not bool(ui.call("buy_station_upgrade", "stepan_oven_01")),
		"тир 2 печи без сухарорезки (тир 1) не покупается")
	_world.apply_intent({"action": "craft_machine", "machine_id": "bread_cutter"})
	ItemAccessScript.give_near(self, shop_point, "boards", 4, true)
	await process_frame
	var money := int(_world.money)
	_check(bool(ui.call("buy_station_upgrade", "stepan_oven_01")),
		"тир 2 печи куплен за 20 000 ₽ и 4 доски")
	_check_eq(money - int(_world.money), 20000, "тир 2 печи стоит 20 000 ₽")
	_check_eq(int(_world.get_station("stepan_oven_01").get("tier", 0)), 2, "печь: тир 2")
	# Бонус тира 2: выпечка даёт +1 сухарь (1 база + 1 сухарорезка + 1 тир = 3).
	var oven := _node("Stations/OvenStation")
	ItemAccessScript.give_near(self, oven.global_position, "rye_grain", 1, true)
	await process_frame
	var rusks_before := ItemAccessScript.count_near(self, oven.global_position, "rye_rusks")
	oven.call("roast", "medium")
	_check_eq(ItemAccessScript.count_near(self, oven.global_position, "rye_rusks") - rusks_before, 3,
		"печь тира 2 + сухарорезка: 3 сухаря с зерна")
	# Тир 3: 45 000 ₽ + 4 улучшенные доски → 4 сухаря.
	_check(not bool(ui.call("buy_station_upgrade", "stepan_oven_01")),
		"тир 3 без улучшенных досок не покупается")
	ItemAccessScript.give_near(self, shop_point, "fine_boards", 4, true)
	await process_frame
	money = int(_world.money)
	_check(bool(ui.call("buy_station_upgrade", "stepan_oven_01")), "тир 3 печи куплен")
	_check_eq(money - int(_world.money), 45000, "тир 3 печи стоит 45 000 ₽")
	_check_eq(int(_world.get_station("stepan_oven_01").get("tier", 0)), 3, "печь: тир 3")
	ItemAccessScript.give_near(self, oven.global_position, "rye_grain", 1, true)
	await process_frame
	rusks_before = ItemAccessScript.count_near(self, oven.global_position, "rye_rusks")
	oven.call("roast", "medium")
	_check_eq(ItemAccessScript.count_near(self, oven.global_position, "rye_rusks") - rusks_before, 4,
		"печь тира 3 + сухарорезка: 4 сухаря с зерна")
	_check(not bool(ui.call("buy_station_upgrade", "stepan_oven_01")),
		"выше тира 3 печь не улучшить")

	# Остальные станки: эффект тира 3 проверяем прямой установкой тира.
	# Котёл: 1 сухари + 1 вода → 3 ведра сусла (база 1 + 2).
	_world.apply_intent({"action": "set_station", "station_id": "stepan_boiler_01", "data": {"tier": 3}})
	var boiler := _node("Stations/BoilerStation")
	ItemAccessScript.give_near(self, boiler.global_position, "rye_rusks", 1, true)
	ItemAccessScript.give_near(self, boiler.global_position, "water_bucket", 1, true)
	await process_frame
	var wort_before := ItemAccessScript.count_near(self, boiler.global_position, "wort_bucket")
	boiler.call("boil", "ok", 1.0)
	_check_eq(ItemAccessScript.count_near(self, boiler.global_position, "wort_bucket") - wort_before, 3,
		"котёл тира 3: 3 ведра сусла с варки")
	# Остыло (в тесте без мешалки) — бочка принимает партию.
	_world.batch_quality.erase("wort_temp")
	# Бочка: тир 2 → 7 порций кваса.
	_world.apply_intent({"action": "set_station", "station_id": "stepan_barrel_01", "data": {"tier": 2}})
	var barrel := _node("Stations/BarrelStation")
	ItemAccessScript.give_near(self, barrel.global_position, "wort_bucket", 1, true)
	ItemAccessScript.give_near(self, barrel.global_position, "yeast", 1, true)
	await process_frame
	var batch_before := ItemAccessScript.count_near(self, barrel.global_position, "fermented_kvass")
	barrel.call("ferment", "optimal")
	_check_eq(ItemAccessScript.count_near(self, barrel.global_position, "fermented_kvass") - batch_before, 7,
		"бочка тира 2: 7 порций кваса")
	# Розлив: тир 3 → с каждой порции 3 бутылки; ручной заход — 3 порции → 9 бутылок.
	_world.apply_intent({"action": "set_station", "station_id": "stepan_bottling_01", "data": {"tier": 3}})
	var bottling := _node("Stations/BottlingStation")
	ItemAccessScript.give_near(self, bottling.global_position, "empty_bottle", 3, true)
	await process_frame
	var bottles_before := ItemAccessScript.count_near(self, bottling.global_position, "bottle_kvass_classic")
	bottling.call("bottle", "ok", false)
	_check_eq(ItemAccessScript.count_near(self, bottling.global_position, "bottle_kvass_classic") - bottles_before, 9,
		"розлив тира 3: 3 порции × 3 бутылки = 9 бутылок")
	# Этикетки: тир 3 → штамп на 9 бутылок за ход.
	_world.apply_intent({"action": "set_station", "station_id": "stepan_labels_01", "data": {"tier": 3}})
	_world.apply_intent({"action": "craft_machine", "machine_id": "label_stamp"})
	_world.active_label_id = "tier_test_label"
	var label_station := _node("Stations/LabelStation")
	ItemAccessScript.give_near(self, label_station.global_position, "bottle_kvass_classic", 9, true)
	await process_frame
	label_station.call("alt_interact", _player)
	_check_eq(int(_world.get_station("stepan_labels_01").get("payload", {}).get("count", 0)), 9,
		"штамп тира 3: 9 бутылок за ход")

	# Парник: апгрейд тира 2 «автопосадка ржи» — после постройки парника.
	_check(not bool(ui.call("buy_station_upgrade", "greenhouse")),
		"апгрейд парника без построенного парника не покупается")
	_world.apply_intent({"action": "craft_machine", "machine_id": "greenhouse"})
	ItemAccessScript.give_near(self, shop_point, "boards", 4, true)
	await process_frame
	money = int(_world.money)
	_check(bool(ui.call("buy_station_upgrade", "greenhouse")),
		"Парник · тир 2 — автопосадка ржи куплена за 30 000 ₽ и 4 доски")
	_check_eq(money - int(_world.money), 30000, "апгрейд парника стоит 30 000 ₽")
	_check_eq(int(_world.get_station("greenhouse").get("tier", 0)), 2, "парник: тир 2")
	var greenhouse := _node("Sawmill/GreenhouseProp")
	_check(greenhouse != null and bool(greenhouse.call("has_auto_seed")),
		"парник с тиром 2 включает автопосадку")
	if greenhouse != null:
		_check(bool(greenhouse.get("_label").visible), "подпись автопосадки у парника видна")
		# Пустая грядка + семена в руках → парник засевает её сам (plot_01 первая).
		_carry.call("pick_up", "rye_seeds")
		var planted_count := int(greenhouse.call("tick_once"))
		_check_eq(planted_count, 1, "автопосадка парника засеяла пустую грядку")
		_check_eq(String(_world.get_plot("plot_01").get("crop", "")), "rye",
			"грядка plot_01 засеяна парником")
		_check(not bool(_carry.call("is_carrying")), "семя списано из рук")
		# Без семян повторный такт ничего не делает и не шумит.
		_check_eq(int(greenhouse.call("tick_once")), 0, "без семян автопосадка молчит")
		# Сверху тира 2 у парника апгрейдов нет: карточка «всё готово».
		_check(not bool(ui.call("buy_station_upgrade", "greenhouse")),
			"выше тира 2 парник не улучшить")

	ui.call("cancel")
	ui.queue_free()
	await process_frame
	_world.quest_flags.erase("sawmill_cleared")
	_free_props_since(props_before)
	await process_frame


# ---------------------------------------------------------------------------
# Конвейер: покупка, магнит ленты, заедание раз в 10 предметов, толчок [E]
# ---------------------------------------------------------------------------

func _test_conveyor() -> void:
	print("\n[Конвейер: лента, магнит, заедание]")
	_world.reset_new_game()
	await process_frame
	var props_before := _snapshot_props()
	var conveyor := _node("Conveyor")
	_check(conveyor != null, "узел Conveyor создан в долине")
	if conveyor == null:
		return
	_check_eq(int(conveyor.call("get_level")), 0, "до покупки конвейер не куплен (уровень 0)")
	_check(not bool(conveyor.get("_visual").visible), "некупленный конвейер не виден")
	_check_eq(String(conveyor.call("get_prompt", _player)), "", "некупленный конвейер не даёт подсказку")
	var shop_point := Vector3(292.0, 0.0, 59.0)
	var ui = load("res://ui/shop_ui.gd").new()
	ui.name = "ConveyorShopUi"
	ui.mode = "city_supply"
	ui.shop_point = shop_point
	_valley.get_node("MinigameLayer").add_child(ui)
	await process_frame
	_world.quest_flags["sawmill_cleared"] = true
	_world.apply_intent({"action": "add_money", "amount": 200000})
	await process_frame
	var money := int(_world.money)
	_check(bool(ui.call("buy_conveyor_level")), "конвейер ур. 1 куплен")
	_check_eq(money - int(_world.money), 10000, "первый уровень конвейера — 10 000 ₽")
	_check_eq(int(conveyor.call("get_level")), 1, "уровень конвейера = 1")
	_check(bool(conveyor.get("_visual").visible), "купленный конвейер виден")
	ui.call("cancel")
	ui.queue_free()
	await process_frame
	_check(ShopCatalogScript.conveyor_speed(1) < ShopCatalogScript.conveyor_speed(2)
		and ShopCatalogScript.conveyor_speed(2) < ShopCatalogScript.conveyor_speed(3),
		"каждый следующий уровень конвейера быстрее")
	# Доска на ленте: магнит тянет к середине и везёт вдоль +X.
	var start := (conveyor as Node3D).global_position
	ItemAccessScript.give_near(self, start + Vector3(0.5, 0.0, 0.35), "boards", 1, true)
	await process_frame
	var board_prop: RigidBody3D = null
	for node in get_nodes_in_group("phys_prop"):
		if node is RigidBody3D and String(node.get("item_id")) == "boards":
			if (node as Node3D).global_position.distance_to(start) < 3.0:
				board_prop = node
	_check(board_prop != null, "доска лежит у начала ленты")
	if board_prop == null:
		_world.quest_flags.erase("sawmill_cleared")
		return
	board_prop.global_position = start + Vector3(0.8, 1.0, 0.3)
	board_prop.linear_velocity = Vector3.ZERO
	board_prop.sleeping = false
	for i in 150:
		await physics_frame
	_check(board_prop.global_position.x > start.x + 1.6, "лента везёт доску вдоль +X")
	_check(absf(board_prop.global_position.z - start.z) < 0.25, "магнит тянет доску к середине ленты")
	_check(board_prop.global_position.y > 0.7 and board_prop.global_position.y < 1.4,
		"доска едет по ленте, а не проваливается")
	# Заедание: 10-й доставленный предмет останавливает ленту; [E] — толчок.
	_world.quest_flags["conveyor_moved"] = 9
	board_prop.global_position = start + Vector3(8.0 - 0.25, 0.95, 0.0)
	board_prop.linear_velocity = Vector3.ZERO
	board_prop.sleeping = false
	for i in 30:
		await physics_frame
		if bool(conveyor.call("is_jammed")):
			break
	_check(bool(conveyor.call("is_jammed")), "каждый 10-й предмет заедает конвейер")
	_check_eq(int(conveyor.call("moved_count")), 10, "счётчик конвейера = 10 предметов")
	_check(String(conveyor.call("get_prompt", _player)).contains("Толкнуть"),
		"заевший конвейер просит толкнуть [E]")
	conveyor.call("interact", _player)
	_check(not bool(conveyor.call("is_jammed")), "[E] толкает конвейер — заедание снято")
	_check(String(conveyor.call("get_prompt", _player)).begins_with("Конвейер ур. 1"),
		"после толчка лента снова идёт")
	# 11-й предмет после толчка не заедает (заедание — только на каждом 10-м).
	board_prop.global_position = start + Vector3(0.8, 1.0, 0.0)
	board_prop.linear_velocity = Vector3.ZERO
	board_prop.sleeping = false
	for i in 10:
		await physics_frame
	_check(not bool(conveyor.call("is_jammed")), "после толчка лента идёт без заедания")
	_world.quest_flags.erase("sawmill_cleared")
	_free_props_since(props_before)
	await process_frame


# ---------------------------------------------------------------------------
# Журнал событий игры (Enter): уведомления, письма, цели, диалоги
# ---------------------------------------------------------------------------

func _test_journal() -> void:
	print("\n[Журнал событий игры (Enter)]")
	_world.reset_new_game()
	await process_frame
	_check(_world.journal is Array and (_world.journal as Array).is_empty(), "новый журнал пуст")
	_bus.emit_signal("notification", "Тестовое уведомление журнала")
	await process_frame
	var entries: Array = _world.journal
	_check(entries.size() == 1 and String(entries[0].get("text", "")) == "Тестовое уведомление журнала"
		and String(entries[0].get("kind", "")) == "notice", "уведомление попало в журнал")
	_bus.emit_signal("notification", "Тестовое уведомление журнала")
	await process_frame
	_check_eq((_world.journal as Array).size(), 1, "одинаковое уведомление подряд не дублируется")
	_world.apply_intent({"action": "set_quest_step", "step_id": "grow_rye", "text": "посадить рожь"})
	await process_frame
	var last: Dictionary = (_world.journal as Array)[(_world.journal as Array).size() - 1]
	_check(String(last.get("kind", "")) == "goal" and String(last.get("text", "")).contains("посадить рожь"),
		"цель попала в журнал")
	var dialog := DialogUi.new()
	dialog.name = "JournalTestDialog"
	_valley.get_node("MinigameLayer").add_child(dialog)
	await process_frame
	dialog.open({"title": "Дед Степан", "lines": ["Первая реплика.", "Вторая реплика."]})
	await process_frame
	var has_dialog := false
	for entry in _world.journal:
		if entry is Dictionary and String(entry.get("kind", "")) == "dialog" \
				and String(entry.get("text", "")).contains("Дед Степан: Первая реплика."):
			has_dialog = true
	_check(has_dialog, "реплики диалога попали в журнал")
	dialog.cancel()
	dialog.queue_free()
	await process_frame
	var saved: Dictionary = _world.to_dict()
	_check(saved.has("journal") and (saved["journal"] as Array).size() >= 4, "to_dict содержит journal")
	var saved_size := (saved["journal"] as Array).size()
	_world.journal.clear()
	_check(_world.from_dict(saved), "from_dict принял сейв с журналом")
	_check_eq((_world.journal as Array).size(), saved_size, "from_dict восстановил журнал")
	var hud := _valley.get_node_or_null("HUD")
	_check(hud != null, "HUD в долине")
	if hud != null:
		hud.call("toggle_journal")
		await process_frame
		var journal_ui := hud.get_node_or_null("Root/JournalUi")
		_check(journal_ui != null and bool(journal_ui.call("is_open")), "Enter открывает журнал (JournalUi)")
		if journal_ui != null:
			var texts: Array = []
			for node in journal_ui.find_children("*", "Label", true, false):
				texts.append(String((node as Label).text))
			var found := false
			for t in texts:
				if String(t).contains("Тестовое уведомление журнала"):
					found = true
			_check(found, "окно журнала показывает записи")
			journal_ui.call("cancel")
		await process_frame
		await process_frame
		_check(hud.get_node_or_null("Root/JournalUi") == null, "закрытый журнал убирается")
	_world.reset_new_game()


# ---------------------------------------------------------------------------
# Чит «Все улучшения сразу» (debug-сборка, клавиша F10): только доступное по сюжету
# ---------------------------------------------------------------------------

func _f10_event(pressed: bool = true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = KEY_F10
	ev.physical_keycode = KEY_F10
	ev.pressed = pressed
	return ev


func _test_cheat_all_upgrades() -> void:
	print("\n[Чит «Все улучшения сразу»]")
	_world.reset_new_game()
	await process_frame
	var pause := _valley.get_node_or_null("PauseMenu")
	_check(pause != null, "меню паузы есть в долине")
	if pause == null:
		return
	_check(pause.get_node_or_null("Panel/Margin/VBox/CheatAllButton") == null
		and pause.get_node_or_null("Panel/Margin/VBox/CheatTitle") == null,
		"в меню паузы нет кнопки и раздела читов")
	# Отпускание F10 чит не запускает.
	pause.call("_unhandled_input", _f10_event(false))
	_check(not (_world.machines_built as Array).has("handcart"),
		"отпускание F10 чит не запускает")
	# На старте доступна только тачка (чертёж в сарае с самого начала).
	pause.call("_unhandled_input", _f10_event())
	_check((_world.machines_built as Array).has("handcart"), "F10 на старте собирает тачку")
	_check(not (_world.machines_built as Array).has("auto_bottler"),
		"до Акта I разливочный станок читом не открывается")
	_check_eq(int(_world.get_station("stepan_oven_01").get("tier", 0)), 0,
		"до лесопилки тиры станков читом не ставятся")
	_check_eq(int(_world.quest_flags.get("conveyor_level", 0)), 0,
		"до лесопилки конвейер читом не покупается")
	# Акт I + первая продажа + лесопилка: доступно всё.
	_world.quest_flags["first_sale_done"] = true
	_world.quest_flags["act1_done"] = true
	_world.quest_flags["act2_done"] = true
	_world.quest_flags["sawmill_cleared"] = true
	pause.call("_unhandled_input", _f10_event())
	for machine_id in ["handcart", "label_stamp", "auto_stirrer", "bread_cutter",
			"auto_bottler", "greenhouse"]:
		_check((_world.machines_built as Array).has(machine_id),
			"читом собран станок %s" % machine_id)
	for station_id in ["stepan_oven_01", "stepan_boiler_01", "stepan_barrel_01",
			"stepan_bottling_01", "stepan_labels_01", "garden_harvester_01"]:
		_check_eq(int(_world.get_station(station_id).get("tier", 0)), 3,
			"читом выставлен тир 3: %s" % station_id)
	_check_eq(int(_world.get_station("greenhouse").get("tier", 0)), 2,
		"читом куплен апгрейд парника (тир 2 — автопосадка)")
	_check_eq(int(_world.quest_flags.get("conveyor_level", 0)), 3, "читом куплен конвейер ур. 3")
	_check(bool(_world.quest_flags.get("has_self_checkout", false)), "читом куплена касса лавки")
	var harvester := _node("HarvesterProp")
	if harvester != null:
		_check_eq(int(harvester.call("get_tier")), 3, "Пахарь после чита — тир 3")
	var conveyor := _node("Conveyor")
	if conveyor != null:
		_check_eq(int(conveyor.call("get_level")), 3, "конвейер после чита — ур. 3")
	_world.reset_new_game()
	await process_frame
	_world.apply_intent({"action": "set_quest_step", "step_id": String(_world.quest_step), "text": ""})


# ---------------------------------------------------------------------------
# Кат-сцены этапов долга (250k/500k) и финал — ответ другу
# ---------------------------------------------------------------------------

func _test_story_cutscenes() -> void:
	print("\n[Кат-сцены этапов долга 250k/500k, финал-ответ другу]")
	_world.reset_new_game()
	await process_frame
	_check(_node("StoryCutscenes") != null, "узел StoryCutscenes создан в долине")
	_check(not bool(_world.quest_flags.get("cutscene_250k_done", false)),
		"сцена 250k ещё не сыграна")
	_world.quest_flags["act3_done"] = true
	_bus.emit_signal("state_changed", "act3_done")
	await process_frame
	await process_frame
	_check(bool(_world.quest_flags.get("cutscene_250k_done", false)),
		"act3_done запускает кат-сцену 250k (в headless — флаг сразу)")
	_check(not bool(_world.quest_flags.get("cutscene_500k_done", false)),
		"сцена 500k ещё не сыграна")
	_world.quest_flags["act4_done"] = true
	_bus.emit_signal("state_changed", "act4_done")
	await process_frame
	await process_frame
	_check(bool(_world.quest_flags.get("cutscene_500k_done", false)),
		"act4_done запускает кат-сцену 500k")
	_bus.emit_signal("state_changed", "act4_done")
	await process_frame
	_check(bool(_world.quest_flags.get("cutscene_500k_done", false)),
		"повторный сигнал этапа не ломает флаг сцены")
	_world.quest_flags.erase("cutscene_250k_done")
	_world.quest_flags.erase("cutscene_500k_done")
	_world.quest_flags.erase("act3_done")
	_world.quest_flags.erase("act4_done")
	# Финал: экран выбора — ответ другу на просьбу о долге.
	var ui: Control = load("res://ui/ending_ui.gd").new()
	ui.name = "EndingUiTest"
	_valley.get_node("HUD/Root").add_child(ui)
	await process_frame
	ui.call("open")
	_check(bool(ui.call("is_open")), "финал открывается (ответ другу)")
	var button_texts: Array = []
	for node in ui.find_children("*", "Button", true, false):
		button_texts.append(String((node as Button).text))
	var has_credit := false
	var has_refuse := false
	for text in button_texts:
		if String(text).begins_with("Дать в долг"):
			has_credit = true
		if String(text).begins_with("Отказать"):
			has_refuse = true
	_check(has_credit and has_refuse,
		"финал предлагает ответить другу: «Дать в долг» / «Отказать»")
	_check(not button_texts.has("← Назад к выбору"), "кнопки «Назад к выбору» на экране нет")
	# В headless выбор сразу ведёт к эпилогу; свободная игра записывает концовку.
	ui.call("choose", "creditor")
	ui.call("continue_freeplay")
	await process_frame
	_check_eq(String(_world.ending_flag), "creditor", "ответ «Дать в долг» — концовка creditor")
	_check(bool(_world.is_freeplay()), "после ответа — свободная игра")
	_world.reset_new_game()
	await process_frame


# ---------------------------------------------------------------------------
# Полный цикл
# ---------------------------------------------------------------------------

func _test_cycle() -> void:
	print("\n[Цикл: рожь -> квас -> этикетка -> продажа -> крафт]")
	_world.reset_new_game()
	await process_frame

	# Во дворе стоит декоративная бутылка кваса (STARTER_PROPS в valley.gd).
	# Она физическая и настоящая, поэтому дальше считаем бутылки относительно неё.
	var yard_bottle := _ground_count("bottle_kvass_classic")
	_check_eq(yard_bottle, 1, "во дворе есть декоративная бутылка (STARTER_PROPS)")

	# --- Тачка-склад на время цикла ---------------------------------------
	# Руки вмещают ровно один предмет, а варка/брожение требуют держать сразу
	# сусло и дрожжи, партию и тару. Поэтому на цикл тачку собираем фикстурой —
	# это тот же физический кузов, а не скрытый инвентарь. Настоящий крафт
	# тачки проверим ниже, когда появится пикап и освободится место.
	_world.apply_intent({"action": "craft_machine", "machine_id": "handcart"})
	await process_frame
	var cart := _cart()
	_check(cart != null and bool(cart.call("is_built")),
		"тестовая тачка-склад собрана (фикстура цикла)")
	# Вместимость тачки — 6 мест (Q-решение): 7-й предмет не влезает. Длинный
	# цикл ниже исторически использует тачку как склад на 10 мест, поэтому для
	# него поднимаем лимит экземпляра; боевой лимит 6 проверяем здесь же.
	_check_eq(int(cart.get("MAX_ITEMS")), 6, "вместимость тачки — 6 мест")
	for _index in range(6):
		_check(_give_hands("rye_seeds"), "семя взято в руки (проверка вместимости)")
		_check(_stow_hands_to_cart(), "семя убрано в тачку (проверка вместимости)")
	_check(bool(cart.call("is_full")), "после 6 предметов тачка полна")
	_check(_give_hands("rye_seeds"), "седьмое семя взято в руки")
	_check(not _stow_hands_to_cart(), "7-й предмет в тачку не влезает (6/6)")
	_carry.call("drop_carry")
	_check(_drop_cart_all(), "кузов освобождён после проверки вместимости")
	for node in get_nodes_in_group("phys_prop"):
		if String(node.get("item_id")) == "rye_seeds" and not node.is_in_group("stepan_starter_prop"):
			node.queue_free()
	await process_frame
	cart.set("max_items", 10)

	# --- Степан: стартовый набор -------------------------------------------
	var stepan := _node("Stations/Stepan")
	stepan.call("interact", _player)
	# Плановые позиции раскладки снимаем до await: физика не успевает сдвинуть пропы.
	var starter_spawn_positions: Array = (stepan.get("starter_spawn_positions") as Array).duplicate()
	await process_frame
	_check_eq(_prop_count("stepan_starter_prop", "rye_seeds"), 4,
		"Степан выдал 4 rye_seeds физическими предметами")
	_check_eq(_prop_count("stepan_starter_prop", "yeast"), 3,
		"Степан выдал 3 yeast физическими предметами")
	_check_eq(_prop_count("stepan_starter_prop", "empty_bottle"), 12,
		"Степан выдал 12 empty_bottle физическими предметами")
	_check_eq(_prop_count("stepan_starter_prop", "rye_grain"), 2,
		"Степан выдал 2 rye_grain физическими предметами")
	var starter_props := get_nodes_in_group("stepan_starter_prop")
	var min_starter_dist := INF
	for i in starter_spawn_positions.size():
		for j in range(i + 1, starter_spawn_positions.size()):
			min_starter_dist = minf(min_starter_dist,
				(starter_spawn_positions[i] as Vector3).distance_to(
					starter_spawn_positions[j] as Vector3))
	_check(starter_props.size() == 24 and starter_spawn_positions.size() == 24 \
		and min_starter_dist >= 0.2,
		"стартовые пропы не налезают друг на друга (мин. %.3f м)" % min_starter_dist)
	_check(bool(_world.quest_flags.get("stepan_intro_done", false)), "флаг stepan_intro_done")
	_check_eq(String(_world.quest_step), "grow_rye", "квест перешёл на grow_rye")
	await _close_dialog("StepanDialog")

	# --- Огород: посадить, полить, подождать, собрать ----------------------
	var plot := _node("Stations/Plot01")
	_check(_take_prop("rye_seeds"), "семя ржи взято в руки")
	_check_eq(_hand(), "rye_seeds", "семя ржи в руках игрока")
	_check(bool(plot.call("plant")), "посев ржи на Plot01")
	_check(not bool(_carry.call("is_carrying")), "семя израсходовано из рук")
	var plot_data: Dictionary = _world.get_plot("plot_01")
	_check_eq(String(plot_data.get("crop", "")), "rye", "на грядке выросла рожь (crop)")
	_check(is_equal_approx(float(plot_data.get("growth", 0.0)), 0.2), "рост стартует с 0.2")

	_node("Stations/Stream").call("interact", _player)
	_check_eq(_hand(), "water_bucket", "ручей даёт ведро в руки")
	_check(bool(_carry.call("is_carrying_heavy")), "ведро считается тяжёлым (−25% скорости)")

	_check(bool(plot.call("water", _player)), "полив грядки из ведра")
	plot_data = _world.get_plot("plot_01")
	_check(bool(plot_data.get("watered", false)), "грядка помечена политой")
	_check(not bool(_carry.call("is_carrying")), "ведро израсходовано из рук")

	_world.apply_intent({"action": "advance_day", "days": 1})
	await process_frame
	_check(float(_world.get_plot("plot_01").get("growth", 0.0)) > 0.2, "сон двигает рост ржи")
	_world.apply_intent({"action": "advance_day", "days": 1})
	await process_frame
	_check(bool(plot.call("is_ripe")), "рожь созрела после двух дней")

	_park_cart_at(plot)
	_check(bool(plot.call("harvest", _player)), "сбор ржи")
	_check_eq(_cart_count("rye_grain"), 1, "сбор даёт +1 rye_grain в кузов тачки")
	_check_eq(String(_world.get_plot("plot_01").get("crop", "")), "", "грядка снова пустая")

	# --- Печь: зерно -> сухари --------------------------------------------
	var oven := _node("Stations/OvenStation")
	_park_cart_at(oven)
	_check(bool(oven.call("roast", "medium")), "обжарка 1 rye_grain -> 1 rye_rusk")
	_check_eq(_cart_count("rye_rusks"), 1, "сухарь 1 в кузове у печи")
	_check_eq(_cart_count("rye_grain"), 0, "на обжарку ушло 1 зерно")
	_check_eq(String(_world.batch_quality.get("roast", "")), "medium", "качество обжарки = medium")

	# --- Котёл: сухари + вода -> горячее сусло ----------------------------
	var boiler := _node("Stations/BoilerStation")
	_park_cart_at(boiler)
	_node("Stations/Stream").call("interact", _player)
	_check_eq(_hand(), "water_bucket", "ручей даёт ведро под сусло")
	_check(bool(boiler.call("boil", "ok")), "кипячение -> сусло")
	_check(not bool(_carry.call("is_carrying")), "ведро израсходовано из рук при варке")
	_check_eq(_cart_count("rye_rusks"), 0, "один сухарь израсходован")
	_check_eq(_cart_count("wort_bucket"), 1, "сусло — в кузове тачки у котла")
	_check(is_equal_approx(float(boiler.call("wort_temp")), 90.0), "сусло после варки 90 °C")
	_check(String(boiler.call("get_prompt", _player)).contains("Размешать"),
		"подсказка котла предлагает размешать сусло")
	_check(String(boiler.call("get_prompt", _player)).contains("90"),
		"подсказка котла показывает текущую температуру")

	# --- Шаг охлаждения: в бочку нельзя лить 90 °C ------------------------
	var barrel := _node("Stations/BarrelStation")
	_park_cart_at(barrel)
	_check(String(barrel.call("get_prompt", _player)).contains("горяч"),
		"бочка подсказывает остудить сусло")
	_check(not bool(barrel.call("ferment", "optimal")), "горячее сусло в бочку не льётся")
	_check_eq(_cart_count("wort_bucket"), 1, "ведро сусла осталось в кузове, не в бочке")
	_check_eq(_world_total("fermented_kvass"), 0, "партия не испорчена")

	# Автоматическое остывание по игровому времени: 30 реальных секунд = 40 минут.
	boiler.call("tick_cooling", 30.0)
	var auto_temp := float(boiler.call("wort_temp"))
	_check(auto_temp < 90.0 and auto_temp > 28.0,
		"сусло остывает само по игровому времени (%.0f °C)" % auto_temp)

	# [E] на котле — размешать: каждый взмах минус 8 °C, ждать впустую не нужно.
	var stirs := 0
	while float(boiler.call("wort_temp")) > 28.0 and stirs < 20:
		boiler.call("stir")
		stirs += 1
	var pitch_temp := float(boiler.call("wort_temp"))
	_check(pitch_temp >= 22.0 and pitch_temp <= 28.0,
		"размешивание охлаждает до 22–28 °C (%.0f °C, %d взмаха)" % [pitch_temp, stirs])
	_check(bool(boiler.call("is_ready_for_pitching")), "сусло готово к закваске")

	# --- Бочка: сусло + дрожжи -> квас ------------------------------------
	_check(_take_prop("yeast"), "закваска взята в руки")
	_check(_stow_hands_to_cart(), "закваска убрана в кузов к бочке")
	_check_eq(_cart_count("yeast"), 1, "дрожжи ждут у бочки в кузове")
	_check(bool(barrel.call("ferment", "optimal")), "брожение -> 6 fermented_kvass (партия)")
	_check_eq(_cart_count("fermented_kvass"), 6, "кваса 6 в кузове")
	_check_eq(_cart_count("yeast"), 0, "дрожжи израсходованы из кузова")
	_check_eq(_world_total("yeast"), 2, "оставшиеся 2 закваски лежат в мире")
	_check_eq(String(_world.batch_quality.get("ferment", "")), "optimal", "качество брожения = optimal")
	_check(not _world.batch_quality.has("wort_temp"), "после брожения температура сброшена")
	_check(not bool(_carry.call("is_carrying")), "руки освободились после бочки")

	# --- Розлив: мини-игра на 3 бутылки (3 пустые бутылки + 3 порции кваса) ---
	for _index in range(3):
		_check(_take_prop("empty_bottle"), "пустая бутылка взята в руки")
		_check(_stow_hands_to_cart(), "пустая бутылка убрана в кузов")
	_check_eq(_cart_count("empty_bottle"), 3, "три пустые бутылки ждут у розлива")
	var bottling := _node("Stations/BottlingStation")
	_park_cart_at(bottling)
	_stand_at(bottling.global_position)
	_check(bool(bottling.call("bottle", "ok")), "розлив -> 3 бутылки кваса")
	# Готовая бутылка уходит в руки игрока только когда он рядом со столом розлива.
	_check_eq(_hand(), "bottle_kvass_classic", "бутылка в руках после розлива")
	_check_eq(_cart_count("bottle_kvass_classic"), 2, "ещё две бутылки — в кузове")
	_check_eq(_cart_count("empty_bottle"), 0, "три пустые бутылки израсходованы")
	_check_eq(_cart_count("fermented_kvass"), 3, "кваса осталось 3 порции")

	# --- Этикетка ---------------------------------------------------------
	var price_before := _price()
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.96, 0.92, 0.80, 1.0))
	image.set_pixel(20, 20, Color(0.52, 0.35, 0.19, 1.0))
	image.set_pixel(21, 20, Color(0.52, 0.35, 0.19, 1.0))
	var path: String = _labels.save_label(TEST_LABEL_ID, image)
	_check(path.ends_with("labels/%s.png" % TEST_LABEL_ID), "PNG этикетки сохранён: %s" % path)

	# Спека Шага 3: регистрация этикетки идёт с ключом "type".
	var register: Dictionary = _world.apply_intent({
		"type": "register_label", "label_id": TEST_LABEL_ID, "path": path,
	})
	_check(bool(register.get("ok", false)), "register_label принят (intent type)")
	_check_eq(String(_world.active_label_id), TEST_LABEL_ID, "активная этикетка обновлена")
	_check(_labels.get_texture(TEST_LABEL_ID) != null, "текстура этикетки 128×128 доступна")
	_check_eq(_price(), price_before, "этикетка не меняет цену (строго косметика)")

	var band := _node("Stations/LabelStation/BottlePreview/Bottle1/Label") as MeshInstance3D
	_check(band != null and band.visible, "этикетка видна на 3D-бутылке")
	if band != null:
		var material := band.material_override as StandardMaterial3D
		_check(material != null and material.albedo_texture != null,
			"у 3D-этикетки есть albedo_texture")
		_check(material != null and material.cull_mode == BaseMaterial3D.CULL_DISABLED,
			"у 3D-этикетки cull_mode = CULL_DISABLED")

	# --- Партия классики: остальные 3 бутылки и продажа Степану ------------
	_check(_stow_hands_to_cart(), "первая бутылка убрана в кузов")

	# Меньше 6 бутылок Степан не берёт: напоминание, деньги и флаг не меняются.
	# Партию привозят к Степану (тачка в радиусе приёма), иначе он её не видит.
	_park_cart_at(stepan)
	_stand_at(stepan.global_position)
	var money_before_refusal := int(_world.money)
	stepan.call("interact", _player)
	await process_frame
	_check(not bool(_world.quest_flags.get("first_sale_done", false)),
		"трёх бутылок Степану мало — флаг first_sale_done не ставится")
	_check_eq(int(_world.money), money_before_refusal, "за неполную партию Степан денег не даёт")
	_check_eq(_cart_count("bottle_kvass_classic"), 3, "три бутылки остаются в кузове")
	await _close_dialog("StepanDialog")

	for _index in range(3):
		_check(_take_prop("empty_bottle"), "пустая бутылка взята в руки")
		_check(_stow_hands_to_cart(), "пустая бутылка убрана в кузов")
	_park_cart_at(bottling)
	_stand_at(bottling.global_position)
	_check(bool(bottling.call("bottle", "ok")), "розлив классики (3 бутылки) -> 3 бутылки кваса")
	_check(_stow_hands_to_cart(), "бутылка классики убрана в кузов")
	_check_eq(_cart_count("bottle_kvass_classic"), 6, "в кузове партия из 6 бутылок классики")

	# Степан покупает первую партию по цене лавки: 6 × price_for(batch_quality).
	_park_cart_at(stepan)
	_stand_at(stepan.global_position)
	var money_before_batch := int(_world.money)
	stepan.call("interact", _player)
	await process_frame
	_check(_layer_node("StepanDialog") != null, "Степан открывает диалог о первой партии")
	_check_eq(int(_world.money), money_before_batch + 6 * price_before,
		"Степан заплатил за 6 бутылок по цене лавки (%d ₽)" % (6 * price_before))
	_check_eq(_cart_count("bottle_kvass_classic"), 0, "партия из 6 бутылок ушла Степану")
	_check_eq(_world_total("bottle_kvass_classic"), yard_bottle,
		"на дворе остаётся только декоративная бутылка")
	_check(bool(_world.quest_flags.get("first_sale_done", false)), "флаг first_sale_done")
	_check_eq(String(_world.quest_step), "stepan_reward",
		"после первой партии веха — награда Степана")
	await _close_dialog("StepanDialog")

	# --- Окрошечный сорт: своя партия от варки до продажи ------------------
	_check_eq(String(_world.batch_quality.get("sort", "")), "classic_rye",
		"по умолчанию сорт партии — классический")
	_check(String(barrel.call("get_alt_prompt", _player)).contains("крошечн"),
		"бочка предлагает [R] окрошечный сорт")
	barrel.call("alt_interact", _player)
	_check_eq(String(_world.batch_quality.get("sort", "")), "okroshka", "выбран окрошечный сорт")

	# На вторую партию нужно ещё зерно: 1 зерно -> 1 сухарь, а первый уже в котле.
	_park_cart_at(oven)
	_check(_take_prop("rye_grain"), "стартовое зерно взято в руки")
	_check(_stow_hands_to_cart(), "зерно убрано в кузов")
	_check(bool(oven.call("roast", "medium")), "обжарка второго зерна -> второй сухарь")
	_node("Stations/Stream").call("interact", _player)
	_park_cart_at(boiler)
	_check(bool(boiler.call("boil", "ok")), "вторая варка (сусло под окрошечный)")
	_check(is_equal_approx(float(boiler.call("wort_temp")), 90.0), "новая партия снова горячая")
	var pitch_loops := 0
	while float(boiler.call("wort_temp")) > 28.0 and pitch_loops < 20:
		boiler.call("stir")
		pitch_loops += 1
	_check(bool(boiler.call("is_ready_for_pitching")), "вторая партия остыла до 22–28 °C")

	_check(_take_prop("yeast"), "вторая закваска взята в руки")
	_check(_stow_hands_to_cart(), "вторая закваска убрана в кузов")
	_park_cart_at(barrel)
	_check(bool(barrel.call("ferment", "optimal")), "окрошечное брожение")
	_check_eq(_cart_count("fermented_kvass_okroshka"), 6, "окрошечного кваса 6 в кузове")
	_check_eq(_world_total("fermented_kvass"), 0, "вся классика ушла Степану")
	_check_eq(_world_total("yeast"), 1, "одна закваска осталась в мире")
	_check_eq(String(_world.batch_quality.get("sort", "")), "classic_rye",
		"выбор сорта сброшен на классический после партии")
	_check_eq(String(_world.batch_quality.get("bottle_sort", "")), "okroshka",
		"розлив помнит сорт последней партии")

	for _index in range(3):
		_check(_take_prop("empty_bottle"), "пустая бутылка под окрошечный розлив")
		_check(_stow_hands_to_cart(), "тара убрана в кузов")
	_park_cart_at(bottling)
	_stand_at(bottling.global_position)
	_check(bool(bottling.call("bottle", "ok")), "розлив окрошечного (3 бутылки)")
	_check_eq(_hand(), "bottle_kvass_okroshka", "окрошечная в руках")
	_check_eq(_cart_count("bottle_kvass_okroshka"), 2, "ещё две окрошечные — в кузове")
	_check_eq(_cart_count("fermented_kvass_okroshka"), 3, "осталось 3 порции окрошечного кваса")

	# Лавки в долине больше нет: продажу окрошечного проверяем через ShopUi напрямую.
	var okroshka_ui = load("res://ui/shop_ui.gd").new()
	okroshka_ui.name = "ShopUi"
	okroshka_ui.shop_point = _player.global_position
	_valley.get_node("MinigameLayer").add_child(okroshka_ui)
	await process_frame
	var okroshka_money := int(_world.money)
	_check_eq(int(okroshka_ui.call("okroshka_price")), 190,
		"окрошечный стоит 190 ₽ (150 из FlavorData + medium 15 + optimal 25)")
	okroshka_ui.call("sell_okroshka")
	await process_frame
	_check_eq(int(_world.money), okroshka_money + 190, "лавка приняла окрошечный за 190 ₽")
	_check_eq(_world_total("bottle_kvass_okroshka"), 2, "одна бутылка окрошечного продана, две остались в кузове")
	# Розлив 3→3: в партии ещё две бутылки — продаём и их, чтобы полка была пустой.
	okroshka_ui.call("sell_okroshka")
	await process_frame
	okroshka_ui.call("sell_okroshka")
	await process_frame
	_check_eq(int(_world.money), okroshka_money + 570, "три бутылки окрошечного проданы по 190 ₽")
	_check_eq(_world_total("bottle_kvass_okroshka"), 0, "весь окрошечный из партии продан")
	okroshka_ui.queue_free()
	await process_frame

	# --- Награда Степана: 1 000 ₽ + чертёж штампа -------------------------
	var money_before := int(_world.money)
	stepan.call("interact", _player)
	await process_frame
	_check_eq(int(_world.money), money_before + 1000, "Степан выплатил 1 000 ₽")
	_check((_world.blueprints_known as Array).has("label_stamp"),
		"открыт чертёж штампа (bp_label_stamp -> machine label_stamp)")
	_check(bool(_world.quest_flags.get("bp_label_stamp_known", false)), "флаг bp_label_stamp_known")
	_check(bool(_world.quest_flags.get("stepan_reward_paid", false)), "флаг stepan_reward_paid")
	await _close_dialog("StepanDialog")

	# --- Верстак: без чертежа станок не собирается ------------------------
	var gate_bench := _node("Stations/Workbench")
	gate_bench.call("interact", _player)
	await process_frame
	var gate_ui := _layer_node("CraftUi")
	_check(gate_ui != null, "верстак открывает UI для проверки правила чертежей")
	if gate_ui != null:
		_check(not bool(gate_ui.call("craft", "auto_stirrer")),
			"без открытого чертежа мешалка не крафтится")
		gate_ui.call("cancel")
		await process_frame

	# --- Чертёж мешалки у Мастера Игната (Фаза 2.2) -----------------------
	var ignat := _node("ValleyBuilder/MasterIgnat")
	ignat.call("interact", _player)
	await process_frame
	_check((_world.blueprints_known as Array).has("auto_stirrer"),
		"Игнат выдал чертёж мешалки сусла")
	var ignat_dialog := _layer_node("MasterIgnatDialog")
	_check(ignat_dialog != null, "разговор с Игнатом открылся")
	if ignat_dialog != null:
		var ignat_lines: Array = (ignat_dialog.get("context") as Dictionary).get("lines", [])
		var grant_found := false
		for line in ignat_lines:
			if String(line).contains("мешалк"):
				grant_found = true
		_check(grant_found, "в диалоге Игната есть понятная строка про мешалку")
	await _close_dialog("MasterIgnatDialog")

	# Повторный разговор чертёж не выдаёт второй раз.
	ignat.call("interact", _player)
	await process_frame
	var repeat_dialog := _layer_node("MasterIgnatDialog")
	_check(repeat_dialog != null, "Игнат снова говорит при повторном [E]")
	if repeat_dialog != null:
		var repeat_lines: Array = (repeat_dialog.get("context") as Dictionary).get("lines", [])
		var repeat_grant := false
		for line in repeat_lines:
			if String(line).contains("мешалк"):
				repeat_grant = true
		_check(not repeat_grant, "повторный разговор не повторяет выдачу чертежа")
	await _close_dialog("MasterIgnatDialog")

	# --- Чертёж тачки в сарае ---------------------------------------------
	var pickup := _node("Stations/BlueprintPickup")
	pickup.call("interact", _player)
	_check((_world.blueprints_known as Array).has("handcart"), "подобран чертёж тачки")
	_check_eq(String(pickup.call("get_prompt", _player)), "", "подобранный чертёж больше не предлагается")

	# --- Чертежи сухарорезки и разливочного станка лежат в долине ---------
	var bread_pickup := _node("Stations/BlueprintBreadCutter")
	bread_pickup.call("interact", _player)
	_check((_world.blueprints_known as Array).has("bread_cutter"), "подобран чертёж сухарорезки")
	# Сюжетный гейт (required_flag = "act1_done"): пока Акт I не закрыт, чертёж
	# разливочного станка скрыт в мире и не подбирается.
	var bottler_pickup := _node("Stations/BlueprintAutoBottler")
	_check(not bool(_world.quest_flags.get("act1_done", false)),
		"к этому моменту Акт I ещё не закрыт")
	_check(not bottler_pickup.visible, "без act1_done чертёж разливочного станка скрыт")
	_check_eq(String(bottler_pickup.call("get_prompt", _player)), "",
		"без act1_done чертёж разливочного станка не предлагает [E]")
	bottler_pickup.call("interact", _player)
	_check(not (_world.blueprints_known as Array).has("auto_bottler"),
		"без act1_done чертёж разливочного станка не подбирается")
	# Акт I закрыт — гейт снят, чертёж подбирается как раньше.
	_world.quest_flags["act1_done"] = true
	bottler_pickup.call("interact", _player)
	_check((_world.blueprints_known as Array).has("auto_bottler"), "подобран чертёж разливочного станка")

	# --- Игнат отдаёт ключи от пикапа после Акта I ------------------------
	ignat.call("interact", _player)
	await process_frame
	_check(bool(_world.quest_flags.get("truck_unlocked", false)),
		"Игнат отдал ключи от пикапа после Акта I")
	await _close_dialog("MasterIgnatDialog")
	var truck := _truck()
	_check(truck != null and bool(truck.call("has_keys")), "у пикапа есть ключи")

	# --- Материалы у сарая ------------------------------------------------
	# Товар продаётся, а кузов тачки нужен под доски и лом: партию с рук
	# раскладываем на землю у двора — предметы остаются в мире.
	_check(_drop_cart_all(), "кузов тачки освобождён под материалы")
	_check_eq(int(cart.call("cargo_total")), 0, "тачка пуста перед сбором материалов")

	_park_cart_at(gate_bench)
	for entry in [
		["Stations/ResourceBirch", "birch_wood", 2],
		["Stations/ResourceCloth", "cloth", 1],
		["Stations/ResourceScrap", "scrap_metal", 4],
	]:
		var pile := _node(String(entry[0]))
		pile.call("interact", _player)
		_check_eq(_cart_count(String(entry[1])), int(entry[2]),
			"кучка даёт %s ×%d в кузов" % [String(entry[1]), int(entry[2])])

	# --- Крафт штампа этикеток -------------------------------------------
	_stand_at(gate_bench.global_position)
	gate_bench.call("interact", _player)
	await process_frame
	var stamp_ui := _layer_node("CraftUi")
	_check(stamp_ui != null, "верстак открывает UI для штампа")
	if stamp_ui != null:
		_check(bool(stamp_ui.call("craft", "label_stamp")), "крафт штампа этикеток")
		_check((_world.machines_built as Array).has("label_stamp"), "label_stamp собран")
		_check_eq(_cart_count("birch_wood"), 0, "берёза израсходована")
		_check_eq(_cart_count("cloth"), 0, "ткань израсходована")
		_check_eq(_cart_count("scrap_metal"), 2, "из лома осталось 2 — под тачку")
		stamp_ui.call("cancel")
		await process_frame

	# Остаток материалов: сосна и верёвка.
	_stand_at(PLAYER_START)
	for entry in [
		["Stations/ResourcePine", "pine_wood", 3],
		["Stations/ResourceRope", "rope", 1],
	]:
		var pile := _node(String(entry[0]))
		pile.call("interact", _player)
		_check_eq(_cart_count(String(entry[1])), int(entry[2]),
			"кучка даёт %s ×%d в кузов" % [String(entry[1]), int(entry[2])])

	# --- Настоящий крафт тачки: ресурсы уже в кузове ----------------------
	# Тачку-фикстуру убираем, ресурсы перекладываем в пикап и собираем тачку
	# по-настоящему — списание идёт из физического кузова машины.
	_check(_move_cart_to_truck(), "материалы переложены из тачки в пикап")
	_check_eq(int(cart.call("cargo_total")), 0, "тачка пуста перед настоящим крафтом")
	_check_eq(_truck_count("pine_wood"), 3, "сосна в кузове пикапа")
	_check_eq(_truck_count("rope"), 1, "верёвка в кузове пикапа")
	_check_eq(_truck_count("scrap_metal"), 2, "лом в кузове пикапа")

	_world.machines_built.erase("handcart")
	await process_frame
	_check(not bool(cart.call("is_built")), "тачка-фикстура убрана перед настоящим крафтом")
	_park_truck_at(gate_bench)
	_stand_at(gate_bench.global_position)
	gate_bench.call("interact", _player)
	await process_frame
	var cart_ui := _layer_node("CraftUi")
	_check(cart_ui != null, "верстак открывает UI для настоящей тачки")
	if cart_ui != null:
		_check(bool(cart_ui.call("craft", "handcart")), "крафт тачки из досок, лома и верёвки")
		_check((_world.machines_built as Array).has("handcart"), "handcart собран по-настоящему")
		_check_eq(_truck_count("pine_wood"), 0, "сосна списана из пикапа")
		_check_eq(_truck_count("rope"), 0, "верёвка списана из пикапа")
		_check_eq(_truck_count("scrap_metal"), 0, "лом списан из пикапа")
		cart_ui.call("cancel")
		await process_frame

	# --- Фаза 2.2: станки автоматизации (3 шт.) --------------------------
	_check(_stock_truck("pine_wood", 5), "сосна для автоматизации — в кузове пикапа")
	_check(_stock_truck("birch_wood", 2), "берёза для автоматизации — в кузове пикапа")
	_check(_stock_truck("scrap_metal", 7), "лом для автоматизации — в кузове пикапа")
	_check(_stock_truck("cloth", 1), "ткань для автоматизации — в кузове пикапа")
	_check(_stock_truck("rope", 1), "верёвка для автоматизации — в кузове пикапа")

	gate_bench.call("interact", _player)
	await process_frame
	var auto_ui := _layer_node("CraftUi")
	_check(auto_ui != null, "верстак открывает UI автоматизации")
	if auto_ui != null:
		_check(bool(auto_ui.call("craft", "auto_stirrer")), "крафт мешалки сусла (auto_stirrer)")
		_check(bool(auto_ui.call("craft", "bread_cutter")), "крафт сухарорезки (bread_cutter)")
		_check(bool(auto_ui.call("craft", "auto_bottler")), "крафт разливочного станка (auto_bottler)")
		_check((_world.machines_built as Array).has("auto_stirrer"), "auto_stirrer собран")
		_check((_world.machines_built as Array).has("bread_cutter"), "bread_cutter собран")
		_check((_world.machines_built as Array).has("auto_bottler"), "auto_bottler собран")
		_check_eq(_truck_count("pine_wood"), 0, "сосна автоматизации израсходована")
		_check_eq(_truck_count("birch_wood"), 0, "берёза автоматизации израсходована")
		_check_eq(_truck_count("scrap_metal"), 0, "лом автоматизации израсходован")
		_check_eq(_truck_count("cloth"), 0, "ткань автоматизации израсходована")
		_check_eq(_truck_count("rope"), 0, "верёвка автоматизации израсходована")
		auto_ui.call("cancel")
		await process_frame

	# --- Мешалка не ускоряет остывание: охлаждение одинаковое с ней и без неё ---
	_world.batch_quality["wort_temp"] = 90.0
	boiler.call("tick_cooling", 10.0)
	var fast_temp := float(boiler.call("wort_temp"))
	_check(is_equal_approx(fast_temp, 82.0),
		"с мешалкой 10 с охлаждают 90 -> %.0f °C (без ускорения)" % fast_temp)
	_check(String(boiler.call("get_prompt", _player)).contains("вручную"),
		"подсказка котла: остудить вручную, мешалка не охлаждает")

	_world.machines_built.erase("auto_stirrer")
	_world.batch_quality["wort_temp"] = 90.0
	boiler.call("tick_cooling", 10.0)
	var slow_temp := float(boiler.call("wort_temp"))
	_check(is_equal_approx(slow_temp, 82.0),
		"без мешалки те же 10 с дают 90 -> %.0f °C" % slow_temp)
	_world.machines_built.append("auto_stirrer")
	_check(is_equal_approx(fast_temp, slow_temp),
		"мешалка не меняет скорость остывания")
	_check(bool(boiler.call("has_auto_stirrer")), "котёл видит собранную мешалку")
	_world.batch_quality.erase("wort_temp")

	# --- Штамп на партию --------------------------------------------------
	# Штампуются только реально готовые бутылки: без них стол не клеит этикетки.
	# Готовая тара считается и с земли (PhysProp): во дворе лежит декоративная
	# бутылка STARTER_PROPS — она настоящая и в REACH стола этикеток, так что
	# до новой партии стол честно видит ровно её.
	var label_station := _node("Stations/LabelStation")
	_check_eq(int(label_station.call("ready_bottle_count")), yard_bottle,
		"до новой партии готовых бутылок — только декоративная во дворе")
	_check(_stock_truck("bottle_kvass_classic", 3), "три готовые бутылки погружены в пикап")
	_park_truck_at(label_station)
	_check_eq(int(label_station.call("ready_bottle_count")), yard_bottle + 3,
		"штамп видит 3 бутылки в кузове пикапа (+декоративная на земле)")
	_check(String(label_station.call("get_alt_prompt", _player)).contains("Штамп"),
		"после крафта у стола этикеток есть [R] Штамп")
	label_station.call("alt_interact", _player)
	for index in range(1, 4):
		var bottle_band := _node("Stations/LabelStation/BottlePreview/Bottle%d/Label" % index) as MeshInstance3D
		_check(bottle_band != null and bottle_band.visible,
			"штамп наклеил этикетку на бутылку %d" % index)
	_check(label_station.get_node_or_null("StampedBottles") == null,
		"штамп не подменяет физичные бутылки фейковыми")
	_check_eq(_truck_count("bottle_kvass_classic"), 3,
		"штамп не тратит бутылки из кузова")

	# --- ShopUi напрямую (без узла лавки): уксус, долг и секции -----------
	_check(_stock_truck("vinegar_kvass", 1), "уксусный квас доставлен в пикап")
	var direct_ui = load("res://ui/shop_ui.gd").new()
	direct_ui.name = "ShopUi"
	direct_ui.shop_point = (_truck() as Node3D).global_position
	_valley.get_node("MinigameLayer").add_child(direct_ui)
	await process_frame
	direct_ui.call("open", {})
	await process_frame
	var money := int(_world.money)
	direct_ui.call("sell_vinegar")
	_check_eq(int(_world.money), money + 40, "уксус продан за 40 ₽ из кузова")

	var debt := int(_world.debt)
	direct_ui.call("pay_debt", 100)
	_check_eq(int(_world.debt), debt - 100, "долг уменьшен на 100 ₽")

	var section_texts: Array = []
	for node in direct_ui.find_children("*", "Label", true, false):
		section_texts.append(String((node as Label).text))
	_check(section_texts.has("Продажа кваса") and not section_texts.has("Товары"),
		"ShopUi «Лавки города»: продажа кваса на месте, магазина товаров нет")

	direct_ui.call("cancel")
	direct_ui.queue_free()
	await process_frame

	var city_consts: Dictionary = load("res://world/city/city_zone.gd").get_script_constant_map()
	var city_point: Vector3 = city_consts.get("CITY_SALES_POINT", Vector3(150.0, 0.0, 59.0))

	# Городской магазин товаров: параметризованный ShopUi, покупка у shop_point.
	var supply_ui = load("res://ui/shop_ui.gd").new()
	supply_ui.name = "SupplyShopUi"
	supply_ui.mode = "city_supply"
	supply_ui.shop_point = city_point
	_valley.get_node("MinigameLayer").add_child(supply_ui)
	await process_frame
	var supply_money := int(_world.money)
	var bottles_before := ItemAccessScript.count_near(
		self, city_point, "empty_bottle")
	supply_ui.call("buy_item", "empty_bottle", 15)
	_check_eq(int(_world.money), supply_money - 15,
		"city_supply списывает 15 ₽ за товар")
	_check_eq(
		ItemAccessScript.count_near(self, city_point, "empty_bottle"),
		bottles_before + 1,
		"city_supply выдаёт предмет у shop_point")
	supply_ui.queue_free()
	await process_frame

	# --- Городские точки: лавка (city_sales) и магазин (city_supply) ------
	# (а) city_sales: продажа кваса + секции долины (заказы, дары, настои,
	# касса) и экспортные заказы — всё в «Лавке города».
	var old_flags := {}
	for flag in ["first_sale_done", "nina_met", "act2_done", "sawmill_cleared"]:
		old_flags[flag] = _world.quest_flags.get(flag, null)
		_world.quest_flags[flag] = true
	var sales_ui = load("res://ui/shop_ui.gd").new()
	sales_ui.name = "SalesShopUi"
	sales_ui.mode = "city_sales"
	sales_ui.title = "Лавка города"
	sales_ui.shop_point = city_point
	_valley.get_node("MinigameLayer").add_child(sales_ui)
	await process_frame
	sales_ui.call("open", {})
	await process_frame
	var sales_texts: Array = []
	for node in sales_ui.find_children("*", "Label", true, false):
		sales_texts.append(String((node as Label).text))
	_check(sales_texts.has("Продажа кваса"), "city_sales: продажа кваса на месте")
	var order_texts := 0
	var export_texts := 0
	for text in sales_texts:
		if String(text).begins_with("Заказы"):
			order_texts += 1
		if String(text).begins_with("Экспортные заказы"):
			export_texts += 1
	_check_eq(order_texts, 1, "city_sales: секция заказов долины на месте")
	_check(export_texts == 1, "city_sales: секция экспортных заказов на месте")
	_check(sales_texts.has("Скупка лесных даров"), "city_sales: скупка лесных даров на месте")
	_check(sales_texts.has("Настои из лесных даров"), "city_sales: настои на месте")
	_check(sales_texts.has("Оборудование лавки"), "city_sales: оборудование лавки (касса) на месте")
	_check(sales_ui.get("_orders_box") != null and sales_ui.get("_contracts_flow") != null
		and bool(sales_ui.get("_orders_box").visible),
		"city_sales: заказы долины видны после first_sale_done")
	_check(bool(sales_ui.get("_forest_box").visible)
		and bool(sales_ui.get("_infusion_box").visible)
		and bool(sales_ui.get("_equipment_box").visible),
		"city_sales: дары, настои и касса видны после сюжетных флагов")
	sales_ui.call("cancel")
	sales_ui.queue_free()
	await process_frame
	for flag in old_flags:
		if old_flags[flag] == null:
			_world.quest_flags.erase(flag)
		else:
			_world.quest_flags[flag] = old_flags[flag]

	# (б) city_supply: сетка SUPPLY_GOODS на месте.
	var grid_ui = load("res://ui/shop_ui.gd").new()
	grid_ui.name = "GridShopUi"
	grid_ui.mode = "city_supply"
	_valley.get_node("MinigameLayer").add_child(grid_ui)
	await process_frame
	grid_ui.call("open", {})
	await process_frame
	var supply_grid = grid_ui.get("_supply_grid")
	var catalog: Dictionary = load("res://data/shop_catalog.gd").get_script_constant_map()
	var supply_count := int((catalog["SUPPLY_GOODS"] as Array).size())
	_check(supply_grid != null and supply_grid.get_child_count() == supply_count,
		"city_supply: сетка SUPPLY_GOODS (%d карточек)" % supply_count)
	grid_ui.call("cancel")
	grid_ui.queue_free()
	await process_frame

	# (в) Зона города создаёт две точки с нужными mode, station_id и shop_point.
	var city := _valley.get_node_or_null("City")
	_check(city != null, "зона города создана вместе с долиной")
	if city != null:
		var sales_shop := city.get_node_or_null("CitySalesShop")
		var supply_shop := city.get_node_or_null("CitySupplyShop")
		_check(sales_shop != null and supply_shop != null,
			"в городе две точки: CitySalesShop и CitySupplyShop")
		if sales_shop != null:
			_check_eq(String(sales_shop.get("mode")), "city_sales",
				"лавка города: mode city_sales")
			_check_eq(String(sales_shop.get("station_id")), "shop_city_sales",
				"лавка города: свой station_id")
			_check_eq(sales_shop.get("shop_point"), city_consts.get("CITY_SALES_POINT"),
				"лавка города: shop_point = CITY_SALES_POINT")
		if supply_shop != null:
			_check_eq(String(supply_shop.get("mode")), "city_supply",
				"магазин товаров: mode city_supply")
			_check_eq(String(supply_shop.get("station_id")), "shop_city_supply",
				"магазин товаров: свой station_id")
			_check_eq(supply_shop.get("shop_point"), city_consts.get("CITY_SUPPLY_POINT"),
				"магазин товаров: shop_point = CITY_SUPPLY_POINT")
		# Павильоны у обочины: коробка Stall не пересекает полосу дороги z 56..62.
		var road_z := float(city_consts.get("ROAD_Z", 59.0))
		var road_half := float(city_consts.get("ROAD_WIDTH", 6.0)) * 0.5
		var road_lo := road_z - road_half
		var road_hi := road_z + road_half
		for shop_node in [sales_shop, supply_shop]:
			if shop_node == null:
				continue
			var stall := shop_node.get_node_or_null("Stall") as MeshInstance3D
			var box := stall.mesh as BoxMesh if stall != null else null
			_check(box != null, "%s: у павильона есть коробка Stall" % shop_node.name)
			if box != null:
				var box_min := stall.global_position.z - box.size.z * 0.5
				var box_max := stall.global_position.z + box.size.z * 0.5
				_check(box_max < road_lo or box_min > road_hi,
					"%s: павильон вне полосы дороги z %.1f..%.1f (коробка z %.1f..%.1f)" % [
						shop_node.name, road_lo, road_hi, box_min, box_max])

	# --- Сухарорезка: ровная нарезка даёт лишний сухарь -------------------
	_park_cart_at(oven)
	_check(_stock_cart("rye_grain", 1), "1 мера зерна в кузове у печи")
	var rusks_before := _cart_count("rye_rusks")
	_check(bool(oven.call("roast", "medium")), "обжарка идёт и с сухарорезкой")
	_check_eq(_cart_count("rye_rusks"), rusks_before + 2,
		"сухарорезка даёт 2 сухаря вместо 1")

	# --- Автомат розлива: без мини-игры -----------------------------------
	_park_cart_at(bottling)
	# Партию выбирает сам станок (последний сорт + всё, что он видит рядом,
	# включая физичные пропы на земле), поэтому в кузов кладём именно её.
	var batch_id := String(bottling.call("batch_item"))
	var product_id := String(bottling.call("product_for", batch_id))
	_check(_stock_cart(batch_id, 1), "квас для автомата розлива — в кузове")
	_check(_stock_cart("empty_bottle", 1), "пустая тара для автомата — в кузове")
	var product_before := _cart_count(product_id)
	var empties_before := _cart_count("empty_bottle")
	var batch_before := _cart_count(batch_id)
	bottling.call("interact", _player)
	await process_frame
	_check(_hand() != product_id, "автомат не кладёт бутылку в руки игрока")
	_check_eq(_cart_count(product_id), product_before + 1,
		"автомат разлил бутылку в кузов (%s)" % product_id)
	_check_eq(_cart_count(batch_id), batch_before - 1,
		"автомат израсходовал квас из бочки")
	_check_eq(_cart_count("empty_bottle"), empties_before - 1,
		"автомат израсходовал пустую бутылку")
	_check(not _has_open_minigame(), "автомат розлива работает без мини-игры")
	_check_eq(String(_world.batch_quality.get("bottle", "")), "ok",
		"автомат пишет ровный налив (bottle = ok)")

	# --- Печь: пустые руки + 1 зерно на земле -> сухари (софтлок-фикс) ------
	# Игрок принёс к печи только то, что влезло в руки, остальное лежит
	# PhysProp на земле. Печь должна видеть это зерно и жарить без тачки.
	_park_cart_at(oven)
	if bool(_carry.call("is_carrying")):
		_carry.call("drop_carry")
	# Остатки зерна у печи (стартовый набор Степана) убираем, чтобы счёт был точным.
	ItemAccessScript.consume_near(self, oven.global_position, "rye_grain", 999)
	_spawn_ground_prop("rye_grain", oven.global_position + Vector3(-2.4, 0.3, 3.2))
	_check_eq(ItemAccessScript.count_near(self, oven.global_position, "rye_grain"), 1,
		"печь видит 1 зерно на земле при пустых руках")
	var ground_rusks_before := _cart_count("rye_rusks")
	_check(bool(oven.call("roast", "medium")), "обжарка 1 зерна с земли -> сухари")
	_check(_cart_count("rye_rusks") > ground_rusks_before,
		"сухари из земляного зерна легли в кузов")
	_check_eq(ItemAccessScript.count_near(self, oven.global_position, "rye_grain"), 0,
		"зерно с земли списано")

	# --- Хвосты -----------------------------------------------------------
	var alt_before := int(_world.time_of_day > 0.0)
	_check_eq(alt_before, 1, "время суток живёт")
	_labels.delete_label(TEST_LABEL_ID)
	_world.reset_new_game()


# ---------------------------------------------------------------------------
# Хелперы: физические предметы, руки, кузов тачки и пикапа
# ---------------------------------------------------------------------------

func _node(path: String) -> Node:
	return _valley.get_node_or_null(path)


func _layer_node(node_name: String) -> Node:
	var layer := _valley.get_node_or_null("MinigameLayer")
	if layer == null:
		return null
	return layer.get_node_or_null(node_name)


func _close_dialog(node_name: String) -> void:
	var dialog := _layer_node(node_name)
	if dialog != null:
		dialog.call("cancel")
	await process_frame


## Открыта ли хоть одна мини-игра на слое (автомат розлива не должен её открывать).
func _has_open_minigame() -> bool:
	var layer := _valley.get_node_or_null("MinigameLayer")
	if layer == null:
		return false
	for child in layer.get_children():
		if child is MinigameBase and bool(child.call("is_open")):
			return true
	return false


## Снимок физических пропов до теста: в конце новые пропы убираются, чтобы
## не засорять подсчёты следующего теста (цикл считает пропы по всей долине).
func _snapshot_props() -> Dictionary:
	var ids := {}
	for node in get_nodes_in_group("phys_prop"):
		ids[node.get_instance_id()] = true
	return ids


func _free_props_since(before: Dictionary) -> void:
	for node in get_nodes_in_group("phys_prop"):
		if before.has(node.get_instance_id()):
			continue
		if is_instance_valid(node):
			node.queue_free()


func _price() -> int:
	return int(load("res://ui/shop_ui.gd").price_for(_world.batch_quality))


# --- Физическое состояние мира --------------------------------------------

func _cart() -> Node:
	return get_first_node_in_group("handcart")


func _truck() -> Node:
	return get_first_node_in_group("pickup_truck")


func _hand() -> String:
	return String(_carry.get("carried_item_id"))


func _cart_count(item_id: String) -> int:
	var cart := _cart()
	if cart == null or not cart.has_method("count_of"):
		return 0
	return int(cart.call("count_of", item_id))


func _truck_count(item_id: String) -> int:
	var truck := _truck()
	if truck == null or not truck.has_method("count_of"):
		return 0
	return int(truck.call("count_of", item_id))


## Сколько item_id лежит физическими телами (PhysProp) на земле.
func _ground_count(item_id: String) -> int:
	var total := 0
	for node in get_nodes_in_group("phys_prop"):
		if node.is_queued_for_deletion() or bool(node.get("_collected")):
			continue
		if String(node.get("item_id")) == item_id:
			total += 1
	return total


## Сколько item_id в руках, тачке, пикапе и на земле. Нужно для проверок
## «предмет не пропал, а лежит в мире».
func _world_total(item_id: String) -> int:
	return int(_hand() == item_id) + _cart_count(item_id) \
		+ _truck_count(item_id) + _ground_count(item_id)


## Сколько item_id лежит в физических пропах конкретной группы (стартовый набор).
func _prop_count(group: String, item_id: String) -> int:
	var total := 0
	for node in get_nodes_in_group(group):
		if node.is_queued_for_deletion() or bool(node.get("_collected")):
			continue
		if String(node.get("item_id")) == item_id:
			total += 1
	return total


## Взять первый физический предмет этого вида в руки ([E] по пропу).
func _take_prop(item_id: String) -> bool:
	for node in get_nodes_in_group("phys_prop"):
		if node.is_queued_for_deletion() or bool(node.get("_collected")):
			continue
		if String(node.get("item_id")) != item_id:
			continue
		node.call("interact", _player)
		return _hand() == item_id
	return false


## Переложить то, что в руках, в кузов тачки. true — руки снова пусты.
func _stow_hands_to_cart() -> bool:
	if not bool(_carry.call("is_carrying")):
		return true
	var cart := _cart()
	if cart == null or not bool(cart.call("is_built")):
		return false
	cart.call("interact", _player)
	return not bool(_carry.call("is_carrying"))


## Выгрузить из кузова на землю qty штук item_id (место под следующую партию).
func _unload_from_cart(item_id: String, qty: int) -> bool:
	var cart := _cart()
	if cart == null:
		return false
	for _index in qty:
		var taken := String(cart.call("take_item", item_id))
		if taken.is_empty():
			return false
		if not bool(_carry.call("pick_up", taken)):
			cart.call("add_item", taken)
			return false
		_carry.call("drop_carry")
	return true


## Выгрузить весь кузов тачки на землю.
func _drop_cart_all() -> bool:
	var cart := _cart()
	if cart == null:
		return false
	while int(cart.call("cargo_total")) > 0:
		var taken := String(cart.call("take_item"))
		if taken.is_empty():
			break
		if not bool(_carry.call("pick_up", taken)):
			cart.call("add_item", taken)
			return false
		_carry.call("drop_carry")
	return true


## Переложить весь груз тачки в кузов пикапа: предметы идут через руки.
func _move_cart_to_truck() -> int:
	var cart := _cart()
	var truck := _truck()
	if cart == null or truck == null:
		return 0
	var moved := 0
	while int(cart.call("cargo_total")) > 0:
		var taken := String(cart.call("take_item"))
		if taken.is_empty():
			break
		if not bool(_carry.call("pick_up", taken)):
			cart.call("add_item", taken)
			break
		if bool(truck.call("load_from_player", _player)):
			moved += 1
		else:
			_carry.call("drop_carry")
	return moved


## Физически «найти» предмет и взять его в руки: спавним PhysProp у игрока и
## сразу жмём [E]. Так тестовые материалы проходят через руки, а не минуют их.
func _give_hands(item_id: String) -> bool:
	var prop: Node = PhysPropScript.new()
	prop.set("item_id", item_id)
	root.add_child(prop)
	var body := prop as Node3D
	if body != null:
		body.global_position = _player.global_position + Vector3(0.0, 0.6, 0.0)
	prop.call("interact", _player)
	return _hand() == item_id


## Положить физический предмет на землю в точку (не подбирая в руки).
func _spawn_ground_prop(item_id: String, at: Vector3) -> Node:
	var prop: Node = PhysPropScript.new()
	prop.set("item_id", item_id)
	_valley.add_child(prop)
	(prop as Node3D).global_position = at
	return prop


## Пополнить кузов тачки физическими предметами (руки -> тачка).
func _stock_cart(item_id: String, qty: int) -> bool:
	for _index in qty:
		if not _give_hands(item_id):
			return false
		if not _stow_hands_to_cart():
			return false
	return true


## Пополнить кузов пикапа физическими предметами (руки -> кузов).
func _stock_truck(item_id: String, qty: int) -> bool:
	var truck := _truck()
	if truck == null:
		return false
	for _index in qty:
		if not _give_hands(item_id):
			return false
		if not bool(truck.call("load_from_player", _player)):
			_carry.call("drop_carry")
			return false
	return true


## Ставим тачку к станку и «отходим» игроком: тогда выход станции падает
## в кузов, а не в руки (руки берут выход, только когда игрок рядом).
func _park_cart_at(station: Node) -> void:
	var cart := _cart() as Node3D
	var anchor := station as Node3D
	if cart != null and anchor != null:
		cart.global_position = anchor.global_position + Vector3(0.0, 0.05, 0.0)
	_stand_at(PLAYER_START)


func _park_truck_at(station: Node) -> void:
	var truck := _truck() as Node3D
	var anchor := station as Node3D
	if truck != null and anchor != null:
		truck.global_position = anchor.global_position + Vector3(0.0, 0.05, 0.0)


func _stand_at(point: Vector3) -> void:
	if _player is Node3D:
		(_player as Node3D).global_position = point + Vector3(0.0, 0.2, 0.0)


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
		printerr("  [FAIL] %s (ожидалось: %s, получено: %s)" % [message, str(expected), str(actual)])
