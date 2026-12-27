extends SceneTree
## Headless-тесты Шага 3: станции, мини-игры, этикетка, лавка, NPC, крафт.
## Запуск:
##   godot --headless --path <project> --script res://tests/test_step3.gd
## Код возврата 0 — все проверки прошли, 1 — есть падения.
##
## Как и в test_core/test_step2, автолоады ищутся через /root: в режиме
## `--script` глобальные имена компилируются позже этого файла.
##
## Тест проходит полный цикл Фазы 1 через публичные методы станций
## (plant/water/harvest/roast/boil/ferment/bottle/craft) и WorldState intents —
## ровно то же, что делает игрок руками, только без мыши.

const VALLEY_PATH := "res://world/valley/valley.tscn"
const TEST_LABEL_ID := "step3_lbl"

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
		"BottlingStation", "LabelStation", "Stepan", "Shop", "Workbench",
		"BlueprintPickup", "BlueprintBreadCutter", "BlueprintAutoBottler",
		"ResourceBirch", "ResourcePine", "ResourceScrap",
		"ResourceCloth", "ResourceRope",
	]
	for node_name in expected_nodes:
		_check(_node("Stations/%s" % node_name) != null, "узел Stations/%s" % node_name)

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
		["Shop", "shop_shop_01"],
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
# Полный цикл
# ---------------------------------------------------------------------------

func _test_cycle() -> void:
	print("\n[Цикл: рожь -> квас -> этикетка -> продажа -> крафт]")
	_world.reset_new_game()
	_layers_wait()

	# --- Степан: стартовый набор -------------------------------------------
	var stepan := _node("Stations/Stepan")
	stepan.call("interact", _player)
	await process_frame
	_check_eq(int(_world.get_item_count("rye_seeds")), 4, "Степан выдал 4 rye_seeds")
	_check_eq(int(_world.get_item_count("yeast")), 2, "Степан выдал 2 yeast")
	_check_eq(int(_world.get_item_count("empty_bottle")), 4, "Степан выдал 4 empty_bottle")
	_check_eq(int(_world.get_item_count("rye_grain")), 2, "Степан выдал 2 rye_grain")
	_check(bool(_world.quest_flags.get("stepan_intro_done", false)), "флаг stepan_intro_done")
	_check_eq(String(_world.quest_step), "grow_rye", "квест перешёл на grow_rye")
	_close_dialog("StepanDialog")

	# --- Огород: посадить, полить, подождать, собрать ----------------------
	var plot := _node("Stations/Plot01")
	_check(bool(plot.call("plant")), "посев ржи на Plot01")
	var plot_data: Dictionary = _world.get_plot("plot_01")
	_check_eq(String(plot_data.get("crop", "")), "rye", "на грядке выросла рожь (crop)")
	_check(is_equal_approx(float(plot_data.get("growth", 0.0)), 0.2), "рост стартует с 0.2")

	_node("Stations/Stream").call("interact", _player)
	_check_eq(String(_carry.get("carried_item_id")), "water_bucket", "ручей даёт ведро в руки")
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

	var grain_before := int(_world.get_item_count("rye_grain"))
	_check(bool(plot.call("harvest", _player)), "сбор ржи")
	_check_eq(int(_world.get_item_count("rye_grain")), grain_before + 3, "сбор даёт +3 rye_grain")
	_check_eq(String(_world.get_plot("plot_01").get("crop", "")), "", "грядка снова пустая")

	# --- Печь: зерно -> сухари --------------------------------------------
	var oven := _node("Stations/OvenStation")
	_check(bool(oven.call("roast", "medium")), "обжарка 2 rye_grain -> 2 rye_rusks")
	_check_eq(int(_world.get_item_count("rye_rusks")), 2, "сухарей 2")
	_check_eq(String(_world.batch_quality.get("roast", "")), "medium", "качество обжарки = medium")

	# --- Котёл: сухари + вода -> горячее сусло ----------------------------
	var boiler := _node("Stations/BoilerStation")
	_node("Stations/Stream").call("interact", _player)
	_check(bool(boiler.call("boil", "ok")), "кипячение -> сусло")
	_check_eq(String(_carry.get("carried_item_id")), "wort_bucket", "сусло в руках")
	_check_eq(int(_world.get_item_count("rye_rusks")), 1, "один сухарь израсходован")
	_check(is_equal_approx(float(boiler.call("wort_temp")), 90.0), "сусло после варки 90 °C")
	_check(String(boiler.call("get_prompt", _player)).contains("Размешать"),
		"подсказка котла предлагает размешать сусло")
	_check(String(boiler.call("get_prompt", _player)).contains("90"),
		"подсказка котла показывает текущую температуру")

	# --- Шаг охлаждения: в бочку нельзя лить 90 °C ------------------------
	var barrel := _node("Stations/BarrelStation")
	_check(String(barrel.call("get_prompt", _player)).contains("горяч"),
		"бочка подсказывает остудить сусло")
	_check(not bool(barrel.call("ferment", "optimal")), "горячее сусло в бочку не льётся")
	_check_eq(int(_world.get_item_count("wort_bucket")), 0, "ведро сусла осталось у игрока")
	_check_eq(int(_world.get_item_count("fermented_kvass")), 0, "партия не испорчена")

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
	_check(bool(barrel.call("ferment", "optimal")), "брожение -> 6 fermented_kvass (ящик)")
	_check_eq(int(_world.get_item_count("fermented_kvass")), 6, "кваса 6")
	_check_eq(int(_world.get_item_count("yeast")), 1, "дрожжи израсходованы (осталось 1)")
	_check_eq(String(_world.batch_quality.get("ferment", "")), "optimal", "качество брожения = optimal")
	_check(not _world.batch_quality.has("wort_temp"), "после брожения температура сброшена")
	_check(not bool(_carry.call("is_carrying")), "руки освободились после бочки")

	# --- Розлив ------------------------------------------------------------
	var bottling := _node("Stations/BottlingStation")
	_check(bool(bottling.call("bottle", "ok")), "розлив -> бутылка кваса")
	# Готовая бутылка уходит в руки игрока; [F] (drop_carry) кладёт её в инвентарь.
	_check_eq(String(_carry.get("carried_item_id")), "bottle_kvass_classic", "бутылка в руках после розлива")
	_carry.call("drop_carry")
	_check_eq(int(_world.get_item_count("bottle_kvass_classic")), 1, "бутылок кваса 1")
	_check_eq(int(_world.get_item_count("empty_bottle")), 3, "пустых бутылок осталось 3")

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

	# --- Лавка: продажа первой бутылки ------------------------------------
	var shop := _node("Stations/Shop")
	shop.call("interact", _player)
	await process_frame
	var shop_ui := _layer_node("ShopUi")
	_check(shop_ui != null, "лавка открывает UI")
	if shop_ui != null:
		shop_ui.call("sell_bottle")
		await process_frame
		_check_eq(int(_world.money), price_before, "первая продажа дала %d ₽" % price_before)
		_check_eq(int(_world.get_item_count("bottle_kvass_classic")), 0, "бутылка продана")
		_check(bool(_world.quest_flags.get("first_sale_done", false)), "флаг first_sale_done")
		shop_ui.call("cancel")
		await process_frame

	# --- Окрошечный сорт: своя партия от варки до продажи ------------------
	_check_eq(String(_world.batch_quality.get("sort", "")), "classic_rye",
		"по умолчанию сорт партии — классический")
	_check(String(barrel.call("get_alt_prompt", _player)).contains("крошечн"),
		"бочка предлагает [R] окрошечный сорт")
	barrel.call("alt_interact", _player)
	_check_eq(String(_world.batch_quality.get("sort", "")), "okroshka", "выбран окрошечный сорт")

	_node("Stations/Stream").call("interact", _player)
	_check(bool(boiler.call("boil", "ok")), "вторая варка (сусло под окрошечный)")
	_check(is_equal_approx(float(boiler.call("wort_temp")), 90.0), "новая партия снова горячая")
	var pitch_loops := 0
	while float(boiler.call("wort_temp")) > 28.0 and pitch_loops < 20:
		boiler.call("stir")
		pitch_loops += 1
	_check(bool(boiler.call("is_ready_for_pitching")), "вторая партия остыла до 22–28 °C")

	_check(bool(barrel.call("ferment", "optimal")), "окрошечное брожение")
	_check_eq(int(_world.get_item_count("fermented_kvass_okroshka")), 6, "окрошечного кваса 6")
	_check_eq(int(_world.get_item_count("fermented_kvass")), 5, "остаток классики не тронут")
	_check_eq(int(_world.get_item_count("yeast")), 0, "дрожжи кончились")
	_check_eq(String(_world.batch_quality.get("sort", "")), "classic_rye",
		"выбор сорта сброшен на классический после партии")
	_check_eq(String(_world.batch_quality.get("bottle_sort", "")), "okroshka",
		"розлив помнит сорт последней партии")

	_check(bool(bottling.call("bottle", "ok")), "розлив окрошечного")
	_check_eq(String(_carry.get("carried_item_id")), "bottle_kvass_okroshka", "окрошечная в руках")
	_carry.call("drop_carry")
	_check_eq(int(_world.get_item_count("bottle_kvass_okroshka")), 1, "бутылка окрошечного")
	_check_eq(int(_world.get_item_count("fermented_kvass_okroshka")), 5, "осталось 5 окрошечного кваса")

	shop.call("interact", _player)
	await process_frame
	shop_ui = _layer_node("ShopUi")
	if shop_ui != null:
		var okroshka_money := int(_world.money)
		_check_eq(int(shop_ui.call("okroshka_price")), 190,
			"окрошечный стоит 190 ₽ (150 из FlavorData + medium 15 + optimal 25)")
		shop_ui.call("sell_okroshka")
		await process_frame
		_check_eq(int(_world.money), okroshka_money + 190, "лавка приняла окрошечный за 190 ₽")
		_check_eq(int(_world.get_item_count("bottle_kvass_okroshka")), 0,
			"бутылка окрошечного продана")
		shop_ui.call("cancel")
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
	_close_dialog("StepanDialog")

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

	# --- Материалы у сарая ------------------------------------------------
	for entry in [
		["Stations/ResourceBirch", "birch_wood", 2],
		["Stations/ResourcePine", "pine_wood", 3],
		["Stations/ResourceScrap", "scrap_metal", 4],
		["Stations/ResourceCloth", "cloth", 1],
		["Stations/ResourceRope", "rope", 1],
	]:
		var pile := _node(String(entry[0]))
		pile.call("interact", _player)
		_check_eq(int(_world.get_item_count(String(entry[1]))), int(entry[2]),
			"кучка даёт %s ×%d" % [entry[1], int(entry[2])])

	# --- Верстак: крафт обоих станков -------------------------------------
	var workbench := _node("Stations/Workbench")
	workbench.call("interact", _player)
	await process_frame
	var craft_ui := _layer_node("CraftUi")
	_check(craft_ui != null, "верстак открывает UI крафта")
	if craft_ui != null:
		_check(bool(craft_ui.call("craft", "label_stamp")), "крафт штампа этикеток")
		_check(bool(craft_ui.call("craft", "handcart")), "крафт тачки")
		_check((_world.machines_built as Array).has("label_stamp"), "label_stamp собран")
		_check((_world.machines_built as Array).has("handcart"), "handcart собран")
		_check_eq(int(_world.get_item_count("birch_wood")), 0, "берёза израсходована")
		_check_eq(int(_world.get_item_count("pine_wood")), 0, "сосна израсходована")
		_check_eq(int(_world.get_item_count("scrap_metal")), 0, "лом израсходован")
		_check_eq(int(_world.get_item_count("cloth")), 0, "ткань израсходована")
		_check_eq(int(_world.get_item_count("rope")), 0, "верёвка израсходована")

		# --- Фаза 2.2: станки автоматизации (3 шт.) ------------------------
		for entry in [["pine_wood", 8], ["birch_wood", 3], ["scrap_metal", 9], ["cloth", 2], ["rope", 2]]:
			_world.apply_intent({"action": "add_item", "item_id": String(entry[0]), "qty": int(entry[1])})
		_check(bool(craft_ui.call("craft", "auto_stirrer")), "крафт мешалки сусла (auto_stirrer)")
		_check(bool(craft_ui.call("craft", "bread_cutter")), "крафт сухарорезки (bread_cutter)")
		_check(bool(craft_ui.call("craft", "auto_bottler")), "крафт разливочного станка (auto_bottler)")
		_check((_world.machines_built as Array).has("auto_stirrer"), "auto_stirrer собран")
		_check((_world.machines_built as Array).has("bread_cutter"), "bread_cutter собран")
		_check((_world.machines_built as Array).has("auto_bottler"), "auto_bottler собран")
		craft_ui.call("cancel")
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
	var label_station := _node("Stations/LabelStation")
	_check_eq(int(label_station.call("ready_bottle_count")), 0, "до розлива готовых бутылок нет")
	_world.apply_intent({"action": "add_item", "item_id": "bottle_kvass_classic", "qty": 3})
	_check_eq(int(label_station.call("ready_bottle_count")), 3, "штамп видит 3 готовые бутылки")
	_check(String(label_station.call("get_alt_prompt", _player)).contains("Штамп"),
		"после крафта у стола этикеток есть [R] Штамп")
	label_station.call("alt_interact", _player)
	for index in range(1, 4):
		var bottle_band := _node("Stations/LabelStation/BottlePreview/Bottle%d/Label" % index) as MeshInstance3D
		_check(bottle_band != null and bottle_band.visible,
			"штамп наклеил этикетку на бутылку %d" % index)
	# В headless физичные бутылки не спавнятся: инвентарь остаётся источником правды.
	_check(label_station.get_node_or_null("StampedBottles") == null,
		"в headless штамп не спавнит физичные бутылки")
	_check_eq(int(label_station.call("ready_bottle_count")), 3,
		"штамп не тратит бутылки из инвентаря")

	# --- Лавка: уксус, покупка, долг --------------------------------------
	_world.apply_intent({"action": "add_item", "item_id": "vinegar_kvass", "qty": 1})
	shop.call("interact", _player)
	await process_frame
	shop_ui = _layer_node("ShopUi")
	if shop_ui != null:
		var money := int(_world.money)
		shop_ui.call("sell_vinegar")
		_check_eq(int(_world.money), money + 40, "уксус продан за 40 ₽")

		var bottles := int(_world.get_item_count("empty_bottle"))
		money = int(_world.money)
		shop_ui.call("buy_item", "empty_bottle", 15)
		_check_eq(int(_world.money), money - 15, "пустая бутылка стоит 15 ₽")
		_check_eq(int(_world.get_item_count("empty_bottle")), bottles + 1, "бутылка в инвентаре")

		var debt := int(_world.debt)
		shop_ui.call("pay_debt", 100)
		_check_eq(int(_world.debt), debt - 100, "долг уменьшен на 100 ₽")
		shop_ui.call("cancel")
		await process_frame

	# --- Сухарорезка: ровная нарезка даёт лишний сухарь -------------------
	_world.apply_intent({"action": "add_item", "item_id": "rye_grain", "qty": 2})
	var rusks_before := int(_world.get_item_count("rye_rusks"))
	_check(bool(oven.call("roast", "medium")), "обжарка идёт и с сухарорезкой")
	_check_eq(int(_world.get_item_count("rye_rusks")), rusks_before + 3,
		"сухарорезка даёт 3 сухаря вместо 2")

	# --- Автомат розлива: без мини-игры -----------------------------------
	var batch_id := String(bottling.call("batch_item"))
	var product_id := String(bottling.call("product_for", batch_id))
	var product_before := int(_world.get_item_count(product_id))
	var empties_before := int(_world.get_item_count("empty_bottle"))
	var batch_before := int(_world.get_item_count(batch_id))
	bottling.call("interact", _player)
	await process_frame
	_check(String(_carry.get("carried_item_id")) != product_id, "автомат не кладёт бутылку в руки игрока")
	_check_eq(int(_world.get_item_count(product_id)), product_before + 1,
		"автомат разлил бутылку (%s)" % product_id)
	_check_eq(int(_world.get_item_count(batch_id)), batch_before - 1,
		"автомат израсходовал квас из бочки")
	_check_eq(int(_world.get_item_count("empty_bottle")), empties_before - 1,
		"автомат израсходовал пустую бутылку")
	_check(not _has_open_minigame(), "автомат розлива работает без мини-игры")
	_check_eq(String(_world.batch_quality.get("bottle", "")), "ok",
		"автомат пишет ровный налив (bottle = ok)")

	# --- Хвосты -----------------------------------------------------------
	var alt_before := int(_world.time_of_day > 0.0)
	_check_eq(alt_before, 1, "время суток живёт")
	_labels.delete_label(TEST_LABEL_ID)
	_world.reset_new_game()


# ---------------------------------------------------------------------------
# Хелперы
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


func _price() -> int:
	var shop := _node("Stations/Shop")
	return int(shop.call("price_for_current_batch")) if shop != null else 0


func _layers_wait() -> void:
	pass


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
