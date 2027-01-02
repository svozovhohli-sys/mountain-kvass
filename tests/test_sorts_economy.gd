extends SceneTree
## Headless-тесты новых сортов кваса, оптовых ящиков/кег, выдержки в цене,
## шторма «2 самых используемых из 6» и обновлённого магазина.
## Запуск:
##   godot --headless --path <project> --script res://tests/test_sorts_economy.gd
## Долина (valley.tscn) не инстанцируется: проверяются классы, станции без
## дерева (запасной путь WorldState) и ShopUi с кузовом-заглушкой.

const HutorPath := "res://core/hutor.gd"
const StoryQuestsPath := "res://core/story_quests.gd"
const ExportOrdersPath := "res://core/export_orders.gd"
const ShopUiPath := "res://ui/shop_ui.gd"
const ShopCatalogPath := "res://data/shop_catalog.gd"
const BarrelPath := "res://stations/brewing/barrel_station.gd"
const BoilerPath := "res://stations/brewing/boiler_station.gd"
const BottlingPath := "res://stations/bottling/bottling_station.gd"
const OvenPath := "res://stations/milling/oven_station.gd"
const LabelPath := "res://stations/labels/label_station.gd"

var _world: Node
var _bus: Node
var _registry: Node
var _hutor: Script
var _sq: Script
var _export: Script
var _hutor_consts: Dictionary

var _failures := 0
var _checks := 0


## Кузов-заглушка: ItemAccess читает/списывает items[] через duck typing.
class FakeTruck extends Node3D:
	var items: Array = []

	func has_keys() -> bool:
		return true


func _init() -> void:
	await process_frame

	print("=== Empire of Kvass :: sorts & economy tests ===")
	_world = root.get_node_or_null("WorldState")
	_bus = root.get_node_or_null("EventBus")
	_registry = root.get_node_or_null("Registry")
	if _world == null or _bus == null or _registry == null:
		printerr("RESULT: FAIL (автолоады WorldState/EventBus/Registry не найдены)")
		quit(1)
		return
	_hutor = load(HutorPath)
	_sq = load(StoryQuestsPath)
	_export = load(ExportOrdersPath)
	if _hutor == null or _sq == null or _export == null:
		printerr("RESULT: FAIL (не загрузились скрипты)")
		quit(1)
		return
	_hutor_consts = _hutor.get_script_constant_map()

	_test_registry()
	_test_barrel()
	_test_bottling()
	_test_boiler_and_counters()
	_test_storm()
	await _test_shop()
	_test_catalog_and_export()

	print("\n--- итог: %d проверок, %d падений ---" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: PASS")
		quit(0)
	else:
		printerr("RESULT: FAIL")
		quit(1)


# ---------------------------------------------------------------------------
# Реестр: сорт → бутылка, цены бутылок/ящиков/кег (12 × бутылка × 1.1)
# ---------------------------------------------------------------------------

func _test_registry() -> void:
	print("\n[Реестр: новые сорта, цены ящиков и кег]")
	_world.reset_new_game()
	var sort_bottles: Dictionary = _hutor_consts.get("SORT_BOTTLES", {})
	var sort_order: Array = _hutor_consts.get("SORT_ORDER", [])
	_check_eq(sort_bottles.size(), 8, "SORT_BOTTLES: 8 сортов")
	_check_eq(sort_order.size(), 8, "SORT_ORDER: 8 сортов")
	_check_eq(String(sort_bottles.get("smoked", "")), "bottle_kvass_smoked", "smoked → bottle_kvass_smoked")
	_check_eq(String(sort_bottles.get("honey", "")), "bottle_kvass_honey", "honey → bottle_kvass_honey")
	_check_eq(String(sort_bottles.get("ginger", "")), "bottle_kvass_ginger", "ginger → bottle_kvass_ginger")

	_check_eq(_item_price("bottle_kvass_smoked"), 260, "копчёная бутылка 260 ₽")
	_check_eq(_item_price("bottle_kvass_honey"), 280, "медовая бутылка 280 ₽")
	_check_eq(_item_price("bottle_kvass_ginger"), 250, "имбирная бутылка 250 ₽")

	var all_ok := true
	for sort in sort_order:
		var bottle_id := String(sort_bottles.get(sort, ""))
		var bottle_price := _item_price(bottle_id)
		var expected := int(round(float(bottle_price) * 12.0 * 1.1))
		var crate_id := String(_hutor.call("crate_item", String(sort)))
		var keg_id := String(_hutor.call("keg_item", String(sort)))
		if bottle_price <= 0 or _item_price(crate_id) != expected or _item_price(keg_id) != expected:
			all_ok = false
			printerr("    цена ящика/кеги %s: ждали %d, ящик %d, кега %d" % [
				String(sort), expected, _item_price(crate_id), _item_price(keg_id)])
	_check(all_ok, "все 8 ящиков и кег = 12 × бутылка × 1.1")
	_world.reset_new_game()


# ---------------------------------------------------------------------------
# Бочка: новые сорта, ингредиенты, сок-бонус, круг сортов
# ---------------------------------------------------------------------------

func _test_barrel() -> void:
	print("\n[Бочка: сорта и ингредиенты]")
	var barrel = load(BarrelPath).new()
	barrel.set("station_id", "stepan_barrel_01")
	var ingredients: Dictionary = _hutor_consts.get("SORT_INGREDIENT", {})
	var new_sorts := ["smoked", "honey", "ginger"]

	for sort in new_sorts:
		_world.reset_new_game()
		_world.quest_flags["act3_done"] = true
		_world.batch_quality["sort"] = sort
		_world.batch_quality["additive"] = "berry"
		_add_item("wort_bucket", 1)
		_add_item("yeast", 1)
		_check(not bool(barrel.call("ferment", "optimal")),
			"%s без ингредиента не бродит" % sort)
		_check_eq(int(_world.get_item_count("wort_bucket")), 1,
			"%s: без ингредиента сусло не списано" % sort)
		var ingredient := String(ingredients.get(sort, ""))
		_add_item(ingredient, 1)
		_check(bool(barrel.call("ferment", "optimal")), "%s с ингредиентом бродит" % sort)
		_check_eq(int(_world.get_item_count(ingredient)), 0,
			"%s: ингредиент списан" % sort)
		_check_eq(String(_world.batch_quality.get("bottle_sort", "")), sort,
			"%s: bottle_sort = %s" % [sort, sort])
		_check_eq(String(_world.batch_quality.get("bottle_additive", "x")), "",
			"%s: добавка не тащится в новый сорт" % sort)
		_check_eq(int(_world.get_item_count("fermented_kvass")), 6,
			"%s: 6 порций базового фермента" % sort)
		_check_eq(int(_hutor.call("tool_uses", "barrel")), 1,
			"%s: счётчик бочки +1" % sort)

	# Ягодный настой + ягодный морс = +1 бутылка.
	_world.reset_new_game()
	_world.batch_quality["sort"] = "classic_rye"
	_world.batch_quality["additive"] = "berry"
	_add_item("wort_bucket", 1)
	_add_item("yeast", 1)
	_add_item("berry_juice", 1)
	_check(bool(barrel.call("ferment", "optimal")), "ягодный настой с морсом бродит")
	_check_eq(int(_world.get_item_count("fermented_kvass")), 7,
		"ягодный морс дал +1 бутылку (7)")
	_check_eq(int(_world.get_item_count("berry_juice")), 0, "ягодный морс списан")
	_check_eq(String(_world.batch_quality.get("bottle_additive", "")), "berry",
		"bottle_additive = berry")

	# Травяной настой + основа = +1 бутылка.
	_world.reset_new_game()
	_world.batch_quality["sort"] = "classic_rye"
	_world.batch_quality["additive"] = "herbal"
	_add_item("wort_bucket", 1)
	_add_item("yeast", 1)
	_add_item("herb_juice", 1)
	_check(bool(barrel.call("ferment", "optimal")), "травяной настой с основой бродит")
	_check_eq(int(_world.get_item_count("fermented_kvass")), 7,
		"травяная основа дала +1 бутылку (7)")
	_check_eq(int(_world.get_item_count("herb_juice")), 0, "травяная основа списана")

	# Круг сортов без хутора: классика → окрошечный → классика.
	_world.reset_new_game()
	_world.batch_quality["sort"] = "classic_rye"
	barrel.call("alt_interact", null)
	_check_eq(String(_world.batch_quality.get("sort", "")), "okroshka",
		"без хутора: классика → окрошечный")
	barrel.call("alt_interact", null)
	_check_eq(String(_world.batch_quality.get("sort", "")), "classic_rye",
		"без хутора: окрошечный → классика")
	_world.batch_quality["sort"] = "smoked"
	_check_eq(String(barrel.call("current_sort")), "classic_rye",
		"без хутора новый сорт откатывается к классике")

	# Круг с хутором: окрошечный → копчёный → медовый → имбирный → классика.
	_world.reset_new_game()
	_world.quest_flags["act3_done"] = true
	_world.batch_quality["sort"] = "okroshka"
	var expected_cycle := ["smoked", "honey", "ginger", "classic_rye"]
	for sort in expected_cycle:
		barrel.call("alt_interact", null)
		_check_eq(String(_world.batch_quality.get("sort", "")), sort,
			"с хутором круг: → %s" % sort)

	# «Легенда долины» в круге: окрошечный → легенда → копчёный.
	_world.reset_new_game()
	_world.quest_flags["act3_done"] = true
	_world.quest_flags["legend_recipe_unlocked"] = true
	_world.quest_flags["recipe_legend"] = true
	_world.batch_quality["sort"] = "okroshka"
	barrel.call("alt_interact", null)
	_check_eq(String(_world.batch_quality.get("sort", "")), "legend",
		"круг с легендой: окрошечный → legend")
	barrel.call("alt_interact", null)
	_check_eq(String(_world.batch_quality.get("sort", "")), "smoked",
		"круг с легендой: legend → smoked")

	barrel.free()
	_world.reset_new_game()


# ---------------------------------------------------------------------------
# Розлив: bottle_sort новых сортов → своя бутылка
# ---------------------------------------------------------------------------

func _test_bottling() -> void:
	print("\n[Розлив: новые бутылки]")
	var bottling = load(BottlingPath).new()
	bottling.set("station_id", "stepan_bottling_01")
	var expected := {
		"smoked": "bottle_kvass_smoked",
		"honey": "bottle_kvass_honey",
		"ginger": "bottle_kvass_ginger",
	}
	for sort in expected:
		_world.reset_new_game()
		_world.batch_quality["bottle_sort"] = sort
		_world.batch_quality.erase("bottle_additive")
		_world.batch_quality.erase("additive")
		_check_eq(String(bottling.call("product_for", "fermented_kvass")),
			String(expected[sort]), "product_for(KVASS) для %s" % sort)

	_world.reset_new_game()
	_world.batch_quality["bottle_sort"] = "classic_rye"
	_check_eq(String(bottling.call("product_for", "fermented_kvass")),
		"bottle_kvass_classic", "product_for(KVASS) для классики не изменился")

	_world.reset_new_game()
	_world.batch_quality["bottle_sort"] = "smoked"
	# Ручной розлив — мини-игра на 3 бутылки: 3 порции кваса + 3 пустые бутылки.
	_add_item("fermented_kvass", 3)
	_add_item("empty_bottle", 3)
	_check(bool(bottling.call("bottle", "ok", false)), "розлив копчёного проходит")
	_check_eq(int(_world.get_item_count("bottle_kvass_smoked")), 3,
		"получились 3 бутылки bottle_kvass_smoked")
	_check_eq(int(_world.get_item_count("fermented_kvass")), 0,
		"3 порции кваса израсходованы")
	_check_eq(int(_world.get_item_count("empty_bottle")), 0,
		"3 пустые бутылки израсходованы")
	_check_eq(int(_hutor.call("tool_uses", "bottling")), 1,
		"счётчик розлива +1")
	# Меньше 3 бутылок — ручной розлив не идёт и сырьё не списывает.
	_add_item("fermented_kvass", 3)
	_add_item("empty_bottle", 2)
	_check(not bool(bottling.call("bottle", "ok", false)), "с 2 пустыми бутылками розлив не идёт")
	_check_eq(int(_world.get_item_count("fermented_kvass")), 3, "неудачный розлив не съел квас")
	_check_eq(int(_world.get_item_count("empty_bottle")), 2, "неудачный розлив не съел бутылки")

	bottling.free()
	_world.reset_new_game()


# ---------------------------------------------------------------------------
# Котёл: дроблёное зерно +1 сусло; счётчики печи/сухарорезки/этикеток
# ---------------------------------------------------------------------------

func _test_boiler_and_counters() -> void:
	print("\n[Котёл, печь, этикетки: счётчики и бонусы]")
	var boiler = load(BoilerPath).new()
	boiler.set("station_id", "stepan_boiler_01")

	_world.reset_new_game()
	_add_item("rye_rusks", 1)
	_add_item("water_bucket", 1)
	_check(bool(boiler.call("boil", "ok", 1.0)), "варка без дроблёного зерна")
	_check_eq(int(_world.get_item_count("wort_bucket")), 1, "без зерна 1 ведро сусла")
	_check_eq(int(_hutor.call("tool_uses", "boiler")), 1, "счётчик котла +1")

	_world.reset_new_game()
	_add_item("rye_rusks", 1)
	_add_item("water_bucket", 1)
	_add_item("crushed_grain", 1)
	_check(bool(boiler.call("boil", "ok", 1.0)), "варка с дроблёным зерном")
	_check_eq(int(_world.get_item_count("wort_bucket")), 2, "дроблёное зерно: +1 сусло")
	_check_eq(int(_world.get_item_count("crushed_grain")), 0, "дроблёное зерно списано")
	_check_eq(int(_hutor.call("tool_uses", "boiler")), 1, "счётчик котла +1 (с зерном)")
	boiler.free()

	# Печь + сухарорезка: счётчики oven и cutter.
	var oven = load(OvenPath).new()
	oven.set("station_id", "stepan_oven_01")
	_world.reset_new_game()
	_world.apply_intent({"action": "craft_machine", "machine_id": "bread_cutter"})
	_add_item("rye_grain", 1)
	_check(bool(oven.call("roast", "medium")), "выпечка с сухарорезкой")
	_check_eq(int(_hutor.call("tool_uses", "oven")), 1, "счётчик печи +1")
	_check_eq(int(_hutor.call("tool_uses", "cutter")), 1, "счётчик сухарорезки +1")
	oven.free()

	# Стол этикеток: штамп считает использование.
	var label = load(LabelPath).new()
	label.set("station_id", "stepan_labels_01")
	_world.reset_new_game()
	_world.apply_intent({"action": "craft_machine", "machine_id": "label_stamp"})
	_world.active_label_id = "test_label"
	_add_item("bottle_kvass_classic", 1)
	label.call("alt_interact", null)
	_check_eq(int(_hutor.call("tool_uses", "labels")), 1, "счётчик этикеток +1")
	label.free()

	_world.reset_new_game()


# ---------------------------------------------------------------------------
# Шторм: 2 самых используемых из 6; список жертв в quest_flags["storm_victims"]
# ---------------------------------------------------------------------------

func _test_storm() -> void:
	print("\n[Шторм: 2 самых используемых из 6]")
	_world.reset_new_game()
	_check(_same_strings(_hutor.call("pick_storm_stations"),
		["stepan_oven_01", "stepan_boiler_01"]),
		"без счётчиков шторм ломает печь и котёл")

	for i in 5:
		_hutor.call("note_use", "barrel")
	for i in 3:
		_hutor.call("note_use", "bottling")
	_check(_same_strings(_hutor.call("pick_storm_stations"),
		["stepan_barrel_01", "stepan_bottling_01"]),
		"чаще всего бочка и розлив → шторм ломает их")

	# Запуск шторма: жертвы сохраняются в quest_flags["storm_victims"].
	_world.reset_new_game()
	_world.quest_flags["fair_stage"] = 2
	for i in 5:
		_hutor.call("note_use", "barrel")
	for i in 3:
		_hutor.call("note_use", "bottling")
	_check(bool(_sq.call("maybe_start_storm")), "шторм запускается после летней ярмарки")
	_check(bool(_sq.call("storm_active")), "storm_active = true")
	_check(_same_strings(_world.quest_flags.get("storm_victims", []),
		["stepan_barrel_01", "stepan_bottling_01"]),
		"storm_victims = [бочка, розлив]")
	_check(bool(_sq.call("station_broken", "stepan_barrel_01"))
		and bool(_sq.call("station_broken", "stepan_bottling_01")),
		"сломаны бочка и розлив")
	_check(not bool(_sq.call("station_broken", "stepan_oven_01")),
		"печь при этом цела")

	# Починка досками и ломом, затем помощь соседей.
	_add_item("boards", 2)
	_add_item("scrap_metal", 1)
	var fixed: Dictionary = _sq.call("repair_station", null, Vector3.ZERO, "stepan_barrel_01")
	_check(bool(fixed.get("ok", false)), "бочка починена досками и ломом")
	_check(not bool(_sq.call("station_broken", "stepan_barrel_01")), "бочка снова работает")
	_check(not bool(_world.quest_flags.get("storm_survived", false)),
		"пока розлив сломан, шторм не пережит")
	_check_eq(String(_sq.call("help_repair_station")), "stepan_bottling_01",
		"сосед чинит розлив из списка жертв")
	_check(bool(_world.quest_flags.get("storm_survived", false)),
		"шторм пережит после починки обеих жертв")
	_check(not bool(_sq.call("storm_active")), "storm_active снят")

	# Старый сейв: шторм активен, ключа storm_victims нет → печь и котёл.
	_world.reset_new_game()
	_world.quest_flags["storm_active"] = true
	_world.apply_intent({"action": "set_station", "station_id": "stepan_oven_01",
		"data": {"payload": {"broken": true}}})
	_world.apply_intent({"action": "set_station", "station_id": "stepan_boiler_01",
		"data": {"payload": {"broken": true}}})
	_check(_same_strings(_sq.call("storm_victims"),
		["stepan_oven_01", "stepan_boiler_01"]),
		"старый сейв без ключа: жертвы — печь и котёл")
	_check_eq(String(_sq.call("help_repair_station")), "stepan_oven_01",
		"старый сейв: сосед чинит печь")
	_check_eq(String(_sq.call("help_repair_station")), "stepan_boiler_01",
		"старый сейв: сосед чинит котёл")
	_check(bool(_world.quest_flags.get("storm_survived", false)),
		"старый сейв: шторм пережит")

	_world.reset_new_game()


# ---------------------------------------------------------------------------
# ShopUi: новые бутылки, опт, выдержка ×1.27
# ---------------------------------------------------------------------------

func _test_shop() -> void:
	print("\n[ShopUi: новые сорта, опт, выдержка]")
	_world.reset_new_game()
	var shop_point := Vector3(150.0, 0.0, 59.0)
	var truck := FakeTruck.new()
	truck.name = "SortsEconomyTruck"
	root.add_child(truck)
	truck.position = shop_point
	truck.add_to_group("pickup_truck")

	var city_ui: Control = load(ShopUiPath).new()
	city_ui.name = "SortsEconomyCityUi"
	city_ui.set("mode", "city_sales")
	city_ui.set("title", "Лавка города")
	city_ui.set("shop_point", shop_point)
	root.add_child(city_ui)
	await process_frame
	city_ui.call("open", {})
	await process_frame

	_check_eq(int(city_ui.call("smoked_price")), 260, "предпросмотр: копчёный 260 ₽")
	_check_eq(int(city_ui.call("honey_price")), 280, "предпросмотр: медовый 280 ₽")
	_check_eq(int(city_ui.call("ginger_price")), 250, "предпросмотр: имбирный 250 ₽")

	# Продажа новых бутылок в лавке города.
	_check_eq(_sell_one(city_ui, truck, "bottle_kvass_smoked", "sell_smoked"), 260,
		"city_sales: копчёный продан за 260 ₽")
	_check_eq(_sell_one(city_ui, truck, "bottle_kvass_honey", "sell_honey"), 280,
		"city_sales: медовый продан за 280 ₽")
	_check_eq(_sell_one(city_ui, truck, "bottle_kvass_ginger", "sell_ginger"), 250,
		"city_sales: имбирный продан за 250 ₽")

	# Золотой знак + помощь горожан на новый сорт.
	_world.quest_flags["fair_golden_mark"] = true
	_world.quest_flags["city_help_fyodor_classic"] = true
	_check_eq(_sell_one(city_ui, truck, "bottle_kvass_smoked", "sell_smoked"),
		int(round(260.0 * 1.2 * 1.015)),
		"city_sales: копчёный ×1.2 (знак) ×1.015 (1 поручение)")
	_world.quest_flags.erase("fair_golden_mark")
	_world.quest_flags.erase("city_help_fyodor_classic")

	# Опт: ящик и кега в лавке города.
	var crate_smoked_price := _item_price("crate_smoked")
	_check_eq(int(city_ui.call("wholesale_price", "crate_smoked")), crate_smoked_price,
		"wholesale_price(crate_smoked) = база ItemData")
	_check_eq(_sell_item(city_ui, truck, "crate_smoked", "sell_wholesale", "crate_smoked"),
		crate_smoked_price, "city_sales: ящик копчёного продан по базе")
	var keg_honey_price := _item_price("keg_honey")
	_check_eq(_sell_item(city_ui, truck, "keg_honey", "sell_wholesale", "keg_honey"),
		keg_honey_price, "city_sales: кега медового продана по базе")

	# Выдержанная бутылка: ×1.27 и списание бонуса; вторая продажа — без бонуса.
	_world.reset_new_game()
	truck.items.clear()
	_world.day = 1
	_hutor.call("cellar_put", {"bottle_kvass_smoked": 1})
	_world.day = 3
	var taken: Dictionary = _hutor.call("cellar_take", "bottle_kvass_smoked", null, Vector3.ZERO)
	_check(bool(taken.get("aged", false)), "бутылка выдержана в погребе")
	_check_eq(int(_hutor.call("aged_count", "bottle_kvass_smoked")), 1,
		"выдержанная бутылка ждёт продажи")
	_check_eq(_sell_one(city_ui, truck, "bottle_kvass_smoked", "sell_smoked"),
		int(round(260.0 * 1.27)), "выдержанная бутылка: ×1.27 (330 ₽)")
	_check_eq(int(_hutor.call("aged_count", "bottle_kvass_smoked")), 0,
		"бонус выдержки списан после продажи")
	_check_eq(_sell_one(city_ui, truck, "bottle_kvass_smoked", "sell_smoked"), 260,
		"вторая бутылка без выдержки — обычная цена")

	# Выдержанный ящик: ×1.27 от базы.
	_world.day = 1
	_hutor.call("cellar_put", {"crate_smoked": 1})
	_world.day = 3
	var taken_crate: Dictionary = _hutor.call("cellar_take", "crate_smoked", null, Vector3.ZERO)
	_check(bool(taken_crate.get("aged", false)), "ящик выдержан в погребе")
	_check_eq(_sell_item(city_ui, truck, "crate_smoked", "sell_wholesale", "crate_smoked"),
		int(round(float(crate_smoked_price) * 1.27)), "выдержанный ящик: ×1.27")

	# Своя лавка: опт с наценкой +30%.
	_world.reset_new_game()
	truck.items.clear()
	var own_ui: Control = load(ShopUiPath).new()
	own_ui.name = "SortsEconomyOwnUi"
	own_ui.set("mode", "own_shop")
	own_ui.set("shop_point", shop_point)
	root.add_child(own_ui)
	await process_frame
	_sq.call("set_own_price_mode", 2)
	var crate_classic_price := _item_price("crate_classic")
	_check_eq(_sell_item(own_ui, truck, "crate_classic", "sell_wholesale", "crate_classic"),
		int(round(float(crate_classic_price) * 1.3)),
		"own_shop (+30%): ящик продан с наценкой")
	own_ui.call("cancel")
	own_ui.queue_free()
	await process_frame

	# Карточки новых бутылок и опта в UI: город + хутор открыт.
	_world.reset_new_game()
	_world.quest_flags["act3_done"] = true
	truck.items.clear()
	truck.items.append("bottle_kvass_smoked")
	truck.items.append("crate_smoked")
	city_ui.call("_rebuild")
	await process_frame
	var texts: Array = []
	for node in city_ui.find_children("*", "Label", true, false):
		if node is Label:
			texts.append((node as Label).text)
	var has_new := false
	var has_wholesale := false
	for text in texts:
		if String(text).contains("копчёный"):
			has_new = true
		if String(text).contains("Ящик кваса"):
			has_wholesale = true
	_check(has_new, "в лавке города есть карточка копчёного")
	_check(has_wholesale, "в лавке города есть карточка оптового ящика")

	city_ui.call("cancel")
	city_ui.queue_free()
	await process_frame
	truck.remove_from_group("pickup_truck")
	truck.queue_free()
	await process_frame
	_sq.call("set_own_price_mode", 0)
	_world.reset_new_game()


# ---------------------------------------------------------------------------
# Каталог магазина и экспортные заказы
# ---------------------------------------------------------------------------

func _test_catalog_and_export() -> void:
	print("\n[Магазин и экспортные заказы]")
	_world.reset_new_game()
	var catalog_consts: Dictionary = load(ShopCatalogPath).get_script_constant_map()
	var supply: Array = catalog_consts.get("SUPPLY_GOODS", [])
	var by_id := {}
	for good in supply:
		if good is Dictionary:
			by_id[String(good.get("item_id", ""))] = good
	_check(by_id.has("milk") and int(by_id["milk"].get("price", 0)) == 25,
		"SUPPLY_GOODS: молоко 25 ₽")
	_check(by_id.has("ginger") and int(by_id["ginger"].get("price", 0)) == 40,
		"SUPPLY_GOODS: имбирь 40 ₽")
	_check(by_id.has("empty_keg") and int(by_id["empty_keg"].get("price", 0)) == 120,
		"SUPPLY_GOODS: пустая кега 120 ₽")
	_check(bool(by_id.has("milk")) and not String(by_id["milk"].get("icon", "")).is_empty()
		and bool(by_id.has("ginger")) and not String(by_id["ginger"].get("icon", "")).is_empty()
		and bool(by_id.has("empty_keg")) and not String(by_id["empty_keg"].get("icon", "")).is_empty(),
		"SUPPLY_GOODS: у новых товаров есть иконки")

	var export_consts: Dictionary = _export.get_script_constant_map()
	var offers: Array = export_consts.get("OFFERS", [])
	var offer_by_id := {}
	for offer in offers:
		if offer is Dictionary:
			offer_by_id[String(offer.get("item_id", ""))] = offer
	var new_offer_prices := {
		"bottle_kvass_smoked": 260, "bottle_kvass_honey": 280, "bottle_kvass_ginger": 250,
	}
	for item_id in new_offer_prices:
		var offer: Dictionary = offer_by_id.get(String(item_id), {})
		_check(not offer.is_empty(), "ExportOrders.OFFERS содержит %s" % item_id)
		if not offer.is_empty():
			_check_eq(int(offer.get("base_price", 0)), int(new_offer_prices[item_id]),
				"%s: base_price %d" % [item_id, int(new_offer_prices[item_id])])
			_check_eq(int(offer.get("qty_min", 0)), 4, "%s: qty_min 4" % item_id)
			_check_eq(int(offer.get("qty_max", 0)), 8, "%s: qty_max 8" % item_id)

	# Бонус водителя: награда ×3 × 1.1, multiplier при этом остаётся 3.
	_world.reset_new_game()
	_world.quest_flags["sawmill_cleared"] = true
	_world.quest_flags["driver_met"] = true
	var orders: Array = _export.call("ensure_daily", 1)
	_check(orders.size() >= 1, "экспортные заказы на день 1 есть")
	var driver_ok := true
	for order in orders:
		var expected := int(round(float(order.get("base_price", 0)) * float(order.get("qty", 1)) * 3.0 * 1.1))
		if int(order.get("reward", 0)) != expected or int(order.get("multiplier", 0)) != 3:
			driver_ok = false
	_check(driver_ok, "driver_met: награда = база × кол-во × 3 × 1.1")

	# Без флага водителя награда прежняя (×3).
	_world.reset_new_game()
	_world.quest_flags["sawmill_cleared"] = true
	var plain_orders: Array = _export.call("ensure_daily", 1)
	_check(plain_orders.size() >= 1, "заказы без водителя есть")
	var plain_ok := true
	for order in plain_orders:
		var expected := int(round(float(order.get("base_price", 0)) * float(order.get("qty", 1)) * 3.0))
		if int(order.get("reward", 0)) != expected:
			plain_ok = false
	_check(plain_ok, "без driver_met: награда = база × кол-во × 3")

	# Заказ создан без водителя, флаг поставлен перед сдачей → +10% при выплате.
	_world.reset_new_game()
	_world.quest_flags["sawmill_cleared"] = true
	var created: Array = _export.call("ensure_daily", 2)
	if not created.is_empty():
		var order: Dictionary = created[0]
		_add_item(String(order["item_id"]), int(order["qty"]))
		_world.quest_flags["driver_met"] = true
		var before := int(_world.money)
		var result: Dictionary = _export.call("deliver", String(order["id"]), null, Vector3.ZERO)
		_check(bool(result.get("ok", false)), "экспортный заказ сдан без дерева")
		_check_eq(int(_world.money) - before,
			int(round(float(order["reward"]) * 1.1)),
			"выплата с бонусом водителя ×1.1")
	else:
		_check(false, "на день 2 есть экспортный заказ")

	_world.reset_new_game()


# ---------------------------------------------------------------------------
# Хелперы
# ---------------------------------------------------------------------------

func _item_price(item_id: String) -> int:
	var item: Variant = _registry.get_item(item_id)
	if item == null:
		return 0
	return int(item.get("base_price"))


func _add_item(item_id: String, qty: int) -> void:
	_world.apply_intent({"action": "add_item", "item_id": item_id, "qty": qty})


func _same_strings(actual: Variant, expected: Array) -> bool:
	if not (actual is Array) or (actual as Array).size() != expected.size():
		return false
	for i in expected.size():
		if String((actual as Array)[i]) != String(expected[i]):
			return false
	return true


## Положить предмет в кузов, вызвать метод продажи без аргументов, вернуть выручку.
func _sell_one(ui: Node, truck: FakeTruck, item_id: String, method: String) -> int:
	truck.items.append(item_id)
	var before := int(_world.money)
	ui.call(method)
	return int(_world.money) - before


## То же для методов с аргументом-предметом (sell_wholesale).
func _sell_item(ui: Node, truck: FakeTruck, truck_item: String,
		method: String, arg: String) -> int:
	truck.items.append(truck_item)
	var before := int(_world.money)
	ui.call(method, arg)
	return int(_world.money) - before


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
