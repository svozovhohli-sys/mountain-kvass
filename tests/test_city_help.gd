extends SceneTree
## Headless-тесты поручений горожан (core/city_help.gd): реестр, сдача по
## предметам (WorldState-инвентарь и кузов пикапа через ItemAccess), деньги,
## порядок поручений, идемпотентность, бонус цены «Лавки города», школа,
## отсутствие уведомлений и диалоги AmbientNpc (включая set_talking).
## Запуск:
##   godot --headless --path <project> --script res://tests/test_city_help.gd
## Город и долина не инстанцируются: проверяются классы и отдельные узлы.

const CityHelpPath := "res://core/city_help.gd"
const ShopUiPath := "res://ui/shop_ui.gd"
const ShopCatalogPath := "res://data/shop_catalog.gd"
const AmbientNpcPath := "res://entities/npc/ambient_npc.gd"

var _world: Node
var _bus: Node
var _story: Node
var _help: Script

var _failures := 0
var _checks := 0


## Кузов-заглушка: ItemAccess читает/списывает items[] через duck typing.
class FakeTruck extends Node3D:
	var items: Array = []

	func has_keys() -> bool:
		return true


## Родитель-ходок с set_talking: проверяем паузу ходячего во время диалога.
class TalkingProbe extends Node:
	var calls: Array = []

	func set_talking(value: bool) -> void:
		calls.append(value)


func _init() -> void:
	await process_frame

	print("=== Empire of Kvass :: city help tests ===")
	_world = root.get_node_or_null("WorldState")
	_bus = root.get_node_or_null("EventBus")
	_story = root.get_node_or_null("Story")
	if _world == null or _bus == null or _story == null:
		printerr("RESULT: FAIL (автолоады WorldState/EventBus/Story не найдены)")
		quit(1)
		return
	_help = load(CityHelpPath)
	if _help == null:
		printerr("RESULT: FAIL (не загрузился %s)" % CityHelpPath)
		quit(1)
		return

	_test_registry()
	_test_turn_in()
	await _test_item_access_path()
	_test_all_errands()
	_test_multipliers()
	await _test_shop_prices()
	_test_school()
	await _test_notifications()
	await _test_ambient_npc()

	print("\n--- итог: %d проверок, %d падений ---" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: PASS")
		quit(0)
	else:
		printerr("RESULT: FAIL")
		quit(1)


# ---------------------------------------------------------------------------
# Реестр: 8 поручений у 6 жителей
# ---------------------------------------------------------------------------

func _test_registry() -> void:
	print("\n[Реестр поручений]")
	_world.reset_new_game()
	var expected := {
		"CitizenFyodor": [
			["bottle_kvass_classic", 3, 200],
			["bottle_kvass_okroshka", 2, 300],
		],
		"CitizenMarya": [
			["boards", 3, 250],
			["bottle_kvass_legend", 2, 400],
		],
		"CitizenProkhor": [["forest_berries", 3, 200]],
		"CitizenEgor": [["bottle_kvass_berry", 2, 350]],
		"Walker02": [["bottle_kvass_classic", 2, 150]],
		"Walker05": [["rope", 2, 150]],
	}
	_check_eq(_help.RESIDENTS.size(), 6, "жителей с поручениями 6")
	_check_eq(_help.total_errands(), 8, "всего поручений 8")

	var ids := {}
	for resident in expected:
		_check(_help.has_resident(String(resident)), "житель %s в реестре" % resident)
		var errands: Array = _help.errands_of(String(resident))
		var want: Array = expected[resident]
		_check_eq(errands.size(), want.size(), "число поручений у %s" % resident)
		for i in mini(errands.size(), want.size()):
			var errand: Dictionary = errands[i]
			var spec: Array = want[i]
			var items: Dictionary = errand.get("items", {})
			_check_eq(items.size(), 1, "%s[%d]: один предмет" % [resident, i])
			_check_eq(int(items.get(String(spec[0]), -1)), int(spec[1]),
				"%s[%d]: %s ×%d" % [resident, i, spec[0], spec[1]])
			_check_eq(int(errand.get("reward", 0)), int(spec[2]),
				"%s[%d]: награда %d ₽" % [resident, i, spec[2]])
			_check((errand.get("ask", []) as Array).size() > 0,
				"%s[%d]: есть реплика-просьба" % [resident, i])
			_check((errand.get("thanks", []) as Array).size() > 0,
				"%s[%d]: есть реплика-благодарность" % [resident, i])
			ids[String(errand.get("id", ""))] = true
		_check(_help.warm_lines(String(resident)).size() > 0,
			"у %s есть тёплые реплики" % resident)
		_check(not _help.resident_done(String(resident)),
			"в начале житель %s не закрыт" % resident)
	_check_eq(ids.size(), 8, "все id поручений уникальны (8)")
	_check(not _help.has_resident("BabaNina"), "Нина из долины не в списке горожан")
	_check(not _help.has_resident("MasterIgnat"), "Игнат из долины не в списке горожан")
	_check_eq(_help.errands_done(), 0, "в начале сдано 0 поручений")
	_check(not _help.all_done(), "в начале не все поручения сданы")


# ---------------------------------------------------------------------------
# Сдача по предметам (запасной путь WorldState.inventory), порядок, деньги
# ---------------------------------------------------------------------------

func _test_turn_in() -> void:
	print("\n[Сдача поручений]")
	_world.reset_new_game()
	var zero := int(_world.money)

	# --- Фёдор: без предметов ---
	var res: Dictionary = _help.turn_in("CitizenFyodor", self, Vector3.ZERO)
	_check(not bool(res.get("ok", false)), "без предметов поручение не сдаётся")
	_check_eq(String(res.get("error", "")), "not_enough", "ошибка not_enough")
	_check(String(res.get("missing", "")).contains("3"), "missing_text показывает 0/3")
	_check_eq(int(_world.money), zero, "без предметов деньги не начисляются")
	_check_eq(_help.next_errand_id("CitizenFyodor"), "fyodor_classic",
		"первое поручение Фёдора — классика")
	_check(not _help.can_turn_in("CitizenFyodor", self, Vector3.ZERO),
		"can_turn_in без предметов — false")

	# --- Фёдора: 2 из 3 не хватает, предметы не списываются ---
	_add_item("bottle_kvass_classic", 2)
	res = _help.turn_in("CitizenFyodor", self, Vector3.ZERO)
	_check(not bool(res.get("ok", false)), "2 из 3 бутылок — не хватает")
	_check_eq(int(_world.get_item_count("bottle_kvass_classic")), 2,
		"нехватка не списывает предметы")
	_add_item("bottle_kvass_classic", 1)
	_check(_help.can_turn_in("CitizenFyodor", self, Vector3.ZERO),
		"can_turn_in с 3 бутылками — true")
	res = _help.turn_in("CitizenFyodor", self, Vector3.ZERO)
	_check(bool(res.get("ok", false)), "3 классики сданы Фёдору")
	_check_eq(String(res.get("id", "")), "fyodor_classic", "сдано первое поручение Фёдора")
	_check_eq(int(_world.money), zero + 200, "Фёдор заплатил 200 ₽")
	_check_eq(int(_world.get_item_count("bottle_kvass_classic")), 0, "классика списана")
	_check(_help.errand_done("fyodor_classic"), "флаг первого поручения Фёдора стоит")
	_check_eq(_help.errands_done(), 1, "сдано 1 поручение")
	_check_eq(_help.next_errand_id("CitizenFyodor"), "fyodor_okroshka",
		"второе поручение Фёдора открылось после первого")
	_check(not _help.resident_done("CitizenFyodor"), "Фёдор ещё не закрыт целиком")

	# --- Второе поручение не закрывается классикой ---
	var money_after_first := int(_world.money)
	_add_item("bottle_kvass_classic", 3)
	res = _help.turn_in("CitizenFyodor", self, Vector3.ZERO)
	_check(not bool(res.get("ok", false)), "классика не подходит для второго поручения")
	_check_eq(_help.errands_done(), 1, "счётчик не изменился")
	_check_eq(int(_world.money), money_after_first, "деньги не начислены повторно")

	# --- Второе поручение Фёдора: окрошечный ---
	_add_item("bottle_kvass_okroshka", 2)
	res = _help.turn_in("CitizenFyodor", self, Vector3.ZERO)
	_check(bool(res.get("ok", false)), "2 окрошечных сданы Фёдору")
	_check(bool(res.get("resident_done", false)), "resident_done у Фёдора — true")
	_check_eq(int(_world.money), money_after_first + 300, "Фёдор заплатил 300 ₽ за второе")
	_check(_help.resident_done("CitizenFyodor"), "все поручения Фёдора сданы")
	_check_eq(_help.next_errand_id("CitizenFyodor"), "", "у Фёдора поручений не осталось")

	# --- Идемпотентность: повторно не сдаётся и не платит ---
	_add_item("bottle_kvass_okroshka", 2)
	var before_repeat := int(_world.money)
	res = _help.turn_in("CitizenFyodor", self, Vector3.ZERO)
	_check(not bool(res.get("ok", false)), "повторная сдача не проходит")
	_check_eq(String(res.get("error", "")), "none", "ошибка none — поручений нет")
	_check_eq(int(_world.money), before_repeat, "повторная сдача не платит")
	_check_eq(int(_world.get_item_count("bottle_kvass_okroshka")), 2,
		"повторная сдача не списывает предметы")
	_check_eq(_help.errands_done(), 2, "счётчик остался 2")

	# --- Марья: порядок «доски -> легенда» ---
	_check_eq(_help.next_errand_id("CitizenMarya"), "marya_boards",
		"первое поручение Марьи — доски")
	_add_item("boards", 3)
	res = _help.turn_in("CitizenMarya", self, Vector3.ZERO)
	_check(bool(res.get("ok", false)), "3 доски сданы Марье")
	_check_eq(int(_world.money), before_repeat + 250, "Марья заплатила 250 ₽")
	_check_eq(_help.next_errand_id("CitizenMarya"), "marya_legend",
		"второе поручение Марьи — легенда — открылось после досок")
	_add_item("bottle_kvass_legend", 2)
	res = _help.turn_in("CitizenMarya", self, Vector3.ZERO)
	_check(bool(res.get("ok", false)), "2 «Легенды долины» сданы Марье")
	_check_eq(int(_world.money), before_repeat + 250 + 400,
		"Марья заплатила 400 ₽ за второе")
	_check(_help.resident_done("CitizenMarya"), "все поручения Марьи сданы")
	_world.reset_new_game()


# ---------------------------------------------------------------------------
# Реальный путь ItemAccess: предметы лежат в кузове пикапа
# ---------------------------------------------------------------------------

func _test_item_access_path() -> void:
	print("\n[Сдача из кузова пикапа]")
	_world.reset_new_game()
	var player := Node3D.new()
	player.name = "FakeCityHelpPlayer"
	root.add_child(player)
	player.add_to_group("player")
	var truck := FakeTruck.new()
	truck.name = "FakeCityHelpTruck"
	root.add_child(truck)
	truck.position = Vector3.ZERO
	truck.add_to_group("pickup_truck")
	truck.items = [
		"bottle_kvass_classic", "bottle_kvass_classic", "bottle_kvass_classic",
	]
	await process_frame

	var res: Dictionary = _help.turn_in("CitizenFyodor", self, Vector3.ZERO)
	_check(bool(res.get("ok", false)), "сдача из кузова пикапа через ItemAccess")
	_check_eq(truck.items.size(), 0, "3 бутылки списаны из кузова")
	_check_eq(int(_world.money), 200, "награда 200 ₽ за сдачу из кузова")
	_check(_help.errand_done("fyodor_classic"), "флаг поручения стоит")

	player.remove_from_group("player")
	player.queue_free()
	truck.remove_from_group("pickup_truck")
	truck.queue_free()
	await process_frame
	_world.reset_new_game()


# ---------------------------------------------------------------------------
# Все 8 поручений сдаются, сумма наград — 2000 ₽
# ---------------------------------------------------------------------------

func _test_all_errands() -> void:
	print("\n[Все 8 поручений]")
	_world.reset_new_game()
	var total_reward := 0
	for resident in _help.RESIDENTS:
		while not _help.resident_done(String(resident)):
			var errand: Dictionary = _help.next_errand(String(resident))
			var items: Dictionary = errand.get("items", {})
			for item_id in items:
				_add_item(String(item_id), int(items[item_id]))
			var res: Dictionary = _help.turn_in(String(resident), self, Vector3.ZERO)
			_check(bool(res.get("ok", false)), "сдано %s" % String(errand.get("id", "?")))
			total_reward += int(errand.get("reward", 0))
	_check_eq(_help.errands_done(), 8, "все 8 поручений сданы")
	_check(_help.all_done(), "all_done() — true")
	_check_eq(int(_world.money), total_reward, "деньги = сумма наград")
	_check_eq(total_reward, 2000, "сумма наград всех поручений — 2000 ₽")
	_world.reset_new_game()


# ---------------------------------------------------------------------------
# Множители цены: 0 / 1 / 4 / 8 поручений
# ---------------------------------------------------------------------------

func _test_multipliers() -> void:
	print("\n[Множители цены]")
	_world.reset_new_game()
	_check(_approx(_help.sale_multiplier("bottle_kvass_classic"), 1.0),
		"0 поручений: классика ×1.0")
	_check(_approx(_help.sale_multiplier("bottle_kvass_legend"), 1.0),
		"0 поручений: легенда ×1.0")

	var ids: Array = []
	for resident in _help.RESIDENTS:
		for errand in _help.errands_of(String(resident)):
			ids.append(String(errand["id"]))
	_check_eq(ids.size(), 8, "для теста собраны все 8 id")

	for i in range(0, 1):
		_world.quest_flags[_help.errand_flag(String(ids[i]))] = true
	_check_eq(_help.errands_done(), 1, "флагов: 1 поручение")
	_check(_approx(_help.sale_multiplier("bottle_kvass_classic"), 1.015),
		"1 поручение: классика ×1.015")
	_check(_approx(_help.sale_multiplier("bottle_kvass_okroshka"), 1.015),
		"1 поручение: окрошечный ×1.015")
	_check(_approx(_help.sale_multiplier("bottle_kvass_legend"), 1.0225),
		"1 поручение: легенда ×1.0225")
	_check(_approx(_help.sale_multiplier("bottle_kvass_berry"), 1.0225),
		"1 поручение: ягодный ×1.0225")
	_check(_approx(_help.sale_multiplier("bottle_kvass_herbal"), 1.0225),
		"1 поручение: травяной ×1.0225")

	for i in range(1, 4):
		_world.quest_flags[_help.errand_flag(String(ids[i]))] = true
	_check_eq(_help.errands_done(), 4, "флагов: 4 поручения")
	_check(_approx(_help.sale_multiplier("bottle_kvass_classic"), 1.06),
		"4 поручения: классика ×1.06")
	_check(_approx(_help.sale_multiplier("bottle_kvass_okroshka"), 1.06),
		"4 поручения: окрошечный ×1.06 (не редкий)")
	_check(_approx(_help.sale_multiplier("bottle_kvass_berry"), 1.09),
		"4 поручения: ягодный ×1.09")

	for i in range(4, 8):
		_world.quest_flags[_help.errand_flag(String(ids[i]))] = true
	_check_eq(_help.errands_done(), 8, "флагов: 8 поручений")
	_check(_approx(_help.sale_multiplier("bottle_kvass_classic"), 1.12),
		"8 поручений: классика ×1.12 (+12%)")
	_check(_approx(_help.sale_multiplier("bottle_kvass_okroshka"), 1.12),
		"8 поручений: окрошечный ×1.12 (+12%)")
	_check(_approx(_help.sale_multiplier("bottle_kvass_legend"), 1.18),
		"8 поручений: легенда ×1.18 (+18%)")
	_check(_approx(_help.sale_multiplier("bottle_kvass_berry"), 1.18),
		"8 поручений: ягодный ×1.18 (+18%)")
	_check(_approx(_help.sale_multiplier("bottle_kvass_herbal"), 1.18),
		"8 поручений: травяной ×1.18 (+18%)")
	_world.reset_new_game()


# ---------------------------------------------------------------------------
# Цена продажи в ShopUi: бонус только в city_sales
# ---------------------------------------------------------------------------

func _test_shop_prices() -> void:
	print("\n[Цена продажи ShopUi]")
	_world.reset_new_game()
	var shop_point := Vector3(150.0, 0.0, 59.0)
	var truck := FakeTruck.new()
	truck.name = "FakeCityHelpShopTruck"
	root.add_child(truck)
	truck.position = shop_point
	truck.add_to_group("pickup_truck")

	var city_ui: Control = load(ShopUiPath).new()
	city_ui.name = "CityHelpSalesUi"
	city_ui.set("mode", "city_sales")
	city_ui.set("title", "Лавка города")
	city_ui.set("shop_point", shop_point)
	root.add_child(city_ui)
	await process_frame
	city_ui.call("open", {})
	await process_frame

	var catalog: Dictionary = load(ShopCatalogPath).get_script_constant_map()
	var legend_base := int(catalog.get("LEGEND_PRICE", 420))
	var classic_base := int(city_ui.call("bottle_price"))
	var okroshka_base := int(city_ui.call("okroshka_price"))
	var berry_base := int(city_ui.call("berry_price"))
	var herbal_base := int(city_ui.call("herbal_price"))

	# 0 поручений — базовые цены.
	_check_eq(_sell_one(city_ui, truck, "bottle_kvass_classic"), classic_base,
		"city_sales, 0 поручений: классика по базе")
	_check_eq(_sell_one(city_ui, truck, "bottle_kvass_legend"), legend_base,
		"city_sales, 0 поручений: легенда по базе")

	var ids: Array = []
	for resident in _help.RESIDENTS:
		for errand in _help.errands_of(String(resident)):
			ids.append(String(errand["id"]))
	for i in range(0, 1):
		_world.quest_flags[_help.errand_flag(String(ids[i]))] = true
	_check_eq(_sell_one(city_ui, truck, "bottle_kvass_classic"),
		int(round(float(classic_base) * 1.015)),
		"city_sales, 1 поручение: классика ×1.015")
	_check_eq(_sell_one(city_ui, truck, "bottle_kvass_legend"),
		int(round(float(legend_base) * 1.0225)),
		"city_sales, 1 поручение: легенда ×1.0225")

	for i in range(1, 4):
		_world.quest_flags[_help.errand_flag(String(ids[i]))] = true
	_check_eq(_sell_one(city_ui, truck, "bottle_kvass_berry"),
		int(round(float(berry_base) * 1.09)),
		"city_sales, 4 поручения: ягодный ×1.09")
	_check_eq(_sell_one(city_ui, truck, "bottle_kvass_okroshka"),
		int(round(float(okroshka_base) * 1.06)),
		"city_sales, 4 поручения: окрошечный ×1.06")

	for i in range(4, 8):
		_world.quest_flags[_help.errand_flag(String(ids[i]))] = true
	_check_eq(_sell_one(city_ui, truck, "bottle_kvass_classic"),
		int(round(float(classic_base) * 1.12)),
		"city_sales, 8 поручений: классика ×1.12")
	_check_eq(_sell_one(city_ui, truck, "bottle_kvass_legend"),
		int(round(float(legend_base) * 1.18)),
		"city_sales, 8 поручений: легенда ×1.18")
	_check_eq(_sell_one(city_ui, truck, "bottle_kvass_berry"),
		int(round(float(berry_base) * 1.18)),
		"city_sales, 8 поручений: ягодный ×1.18")
	_check_eq(_sell_one(city_ui, truck, "bottle_kvass_herbal"),
		int(round(float(herbal_base) * 1.18)),
		"city_sales, 8 поручений: травяной ×1.18")

	# Золотой знак (+20%) складывается с бонусом города.
	_world.quest_flags["fair_golden_mark"] = true
	_check_eq(_sell_one(city_ui, truck, "bottle_kvass_legend"),
		int(round(float(legend_base) * 1.2 * 1.18)),
		"city_sales, 8 поручений + золотой знак: легенда ×1.2×1.18")
	_check_eq(_sell_one(city_ui, truck, "bottle_kvass_classic"),
		int(round(float(classic_base) * 1.2 * 1.12)),
		"city_sales, 8 поручений + золотой знак: классика ×1.2×1.12")
	_world.quest_flags["fair_golden_mark"] = false

	city_ui.call("cancel")
	city_ui.queue_free()
	await process_frame

	# Долина (valley) — без бонуса города даже при 8 поручениях.
	var valley_ui: Control = load(ShopUiPath).new()
	valley_ui.name = "CityHelpValleyUi"
	valley_ui.set("mode", "valley")
	valley_ui.set("shop_point", shop_point)
	root.add_child(valley_ui)
	await process_frame
	_check_eq(_sell_one(valley_ui, truck, "bottle_kvass_classic"), classic_base,
		"valley, 8 поручений: бонус города не действует")
	valley_ui.queue_free()
	await process_frame

	# Своя лавка (own_shop, «вровень») — без бонуса города.
	var own_ui: Control = load(ShopUiPath).new()
	own_ui.name = "CityHelpOwnUi"
	own_ui.set("mode", "own_shop")
	own_ui.set("shop_point", shop_point)
	root.add_child(own_ui)
	await process_frame
	var sq: Script = load("res://core/story_quests.gd")
	sq.set_own_price_mode(1)
	_check_eq(_sell_one(own_ui, truck, "bottle_kvass_classic"), classic_base,
		"own_shop, 8 поручений: бонус города не действует")
	own_ui.queue_free()
	truck.remove_from_group("pickup_truck")
	truck.queue_free()
	await process_frame
	sq.set_own_price_mode(0)
	_world.reset_new_game()


func _sell_one(ui: Node, truck: FakeTruck, item_id: String) -> int:
	truck.items.append(item_id)
	var before := int(_world.money)
	match item_id:
		"bottle_kvass_classic":
			ui.call("sell_bottle")
		"bottle_kvass_okroshka":
			ui.call("sell_okroshka")
		"bottle_kvass_berry":
			ui.call("sell_berry")
		"bottle_kvass_herbal":
			ui.call("sell_herbal")
		"bottle_kvass_legend":
			ui.call("sell_legend")
	return int(_world.money) - before


# ---------------------------------------------------------------------------
# Школа: старые условия + все 8 поручений; старый флаг school_unlocked
# ---------------------------------------------------------------------------

func _test_school() -> void:
	print("\n[Школа]")
	_world.reset_new_game()
	_check(not bool(_story.call("is_school_ending_unlocked")), "школа закрыта в начале")
	_check(not bool(_story.call("_school_conditions_met")), "условия школы в начале не выполнены")

	for flag in ["stepan_quest_done", "nina_quest_done", "ignat_quest_done"]:
		_world.quest_flags[flag] = true
	for machine_id in ["handcart", "label_stamp", "auto_stirrer", "bread_cutter", "auto_bottler"]:
		_world.machines_built.append(machine_id)
	_check(not bool(_story.call("_school_conditions_met")),
		"старые условия без поручений горожан недостаточны")
	_check(not bool(_story.call("is_school_ending_unlocked")),
		"школа закрыта без поручений горожан")
	_story.call("refresh")
	_check(not bool(_world.quest_flags.get("school_unlocked", false)),
		"refresh не выставляет school_unlocked без поручений")

	var ids: Array = []
	for resident in _help.RESIDENTS:
		for errand in _help.errands_of(String(resident)):
			ids.append(String(errand["id"]))
	for i in range(0, 7):
		_world.quest_flags[_help.errand_flag(String(ids[i]))] = true
	_check(not bool(_story.call("_school_conditions_met")), "7 поручений — ещё не школа")
	_story.call("refresh")
	_check(not bool(_world.quest_flags.get("school_unlocked", false)),
		"refresh: 7 поручений мало для школы")

	# 8-е поручение сдаём по-настоящему: сдача должна выставить флаг школы.
	var last_id := String(ids[7])
	var errand: Dictionary = _help.errand_by_id(last_id)
	var items: Dictionary = errand.get("items", {})
	for item_id in items:
		_add_item(String(item_id), int(items[item_id]))
	var owner := _resident_of(last_id)
	_check(not owner.is_empty(), "нашли жителя последнего поручения")
	var res: Dictionary = _help.turn_in(owner, self, Vector3.ZERO)
	_check(bool(res.get("ok", false)), "последнее (8-е) поручение сдано")
	_check(_help.all_done(), "все 8 поручений сданы")
	_check(bool(_story.call("_school_conditions_met")),
		"школа: старые условия + 8 поручений выполнены")
	_check(bool(_story.call("is_school_ending_unlocked")),
		"школа открыта после 8-го поручения")
	_check(bool(_world.quest_flags.get("school_unlocked", false)),
		"сдача поручения выставила флаг school_unlocked")

	# Загрузка сейва: Story.refresh() восстанавливает флаг школы.
	_world.quest_flags.erase("school_unlocked")
	_story.call("refresh")
	_check(bool(_world.quest_flags.get("school_unlocked", false)),
		"Story.refresh() выставляет school_unlocked по сейву")

	# Старый сейв: флаг school_unlocked стоит без поручений — открыт.
	_world.reset_new_game()
	_world.quest_flags["school_unlocked"] = true
	_check(bool(_story.call("is_school_ending_unlocked")),
		"старый флаг school_unlocked открывает школу")
	_check(not bool(_story.call("_school_conditions_met")),
		"старый сейв без поручений не проходит новые условия")
	_story.call("refresh")
	_check(bool(_world.quest_flags.get("school_unlocked", false)),
		"refresh не снимает старый флаг school_unlocked")
	_world.reset_new_game()


func _resident_of(errand_id: String) -> String:
	for resident in _help.RESIDENTS:
		for errand in _help.errands_of(String(resident)):
			if String(errand.get("id", "")) == errand_id:
				return String(resident)
	return ""


# ---------------------------------------------------------------------------
# Скрытность: при сдаче и смене цены нет EventBus.notification
# ---------------------------------------------------------------------------

func _test_notifications() -> void:
	print("\n[Без уведомлений]")
	_world.reset_new_game()
	var notes: Array[String] = []
	var catcher := func(text: String) -> void:
		notes.append(text)
	# `notification` совпадает с Object.notification(): берём сигнал явным Signal.
	var notification_signal := Signal(_bus, "notification")
	notification_signal.connect(catcher)
	_help.sale_multiplier("bottle_kvass_classic")
	_help.sale_multiplier("bottle_kvass_legend")
	_add_item("bottle_kvass_classic", 3)
	var res: Dictionary = _help.turn_in("CitizenFyodor", self, Vector3.ZERO)
	var changed_mult: float = float(_help.sale_multiplier("bottle_kvass_classic"))
	_help.sale_multiplier("bottle_kvass_legend")
	notification_signal.disconnect(catcher)
	_check(bool(res.get("ok", false)), "поручение сдано для проверки уведомлений")
	_check(_approx(changed_mult, 1.015), "после сдачи цена изменилась")
	_check_eq(notes.size(), 0, "EventBus.notification молчит при сдаче и смене цены")
	_world.reset_new_game()


# ---------------------------------------------------------------------------
# AmbientNpc: диалоги, благодарность, тёплые реплики, set_talking
# ---------------------------------------------------------------------------

func _test_ambient_npc() -> void:
	print("\n[Диалоги горожан]")
	_world.reset_new_game()
	var npc_script: Script = load(AmbientNpcPath)

	# --- Фёдор: просьба -> сдача -> благодарность -> второе -> тёплые реплики ---
	var fyodor: Node = npc_script.new()
	fyodor.name = "CitizenFyodor"
	fyodor.set("speaker", "Горожанин Фёдор")
	fyodor.set("prompt", "[E] Поговорить: Горожанин Фёдор")
	root.add_child(fyodor)
	await process_frame

	fyodor.call("interact", null)
	await process_frame
	var dialog: Node = fyodor.get("_dialog")
	_check(dialog != null, "Фёдор открывает диалог-просьбу")
	var ask_lines: Array = _dialog_lines(dialog)
	var ask_text := "\n".join(ask_lines)
	_check(ask_text.contains("Нужно") and ask_text.contains("Не хватает"),
		"просьба объясняет, что нужно и чего не хватает")
	_check_eq(_help.errands_done(), 0, "без предметов поручение не сдано")
	if dialog != null:
		dialog.call("cancel")
	await process_frame
	_check(fyodor.get("_dialog") == null, "диалог закрывается")

	# Предметы при нём: подсказка «Отдать» и сдача с благодарностью.
	_add_item("bottle_kvass_classic", 3)
	var prompt_text := String(fyodor.call("get_prompt", null))
	_check(prompt_text.contains("Отдать"), "подсказка предлагает отдать предметы (%s)" % prompt_text)
	fyodor.call("interact", null)
	await process_frame
	_check_eq(int(_world.money), 200, "interact Фёдора начислил 200 ₽")
	_check(_help.errand_done("fyodor_classic"), "поручение Фёдора сдано через interact")
	dialog = fyodor.get("_dialog")
	_check(dialog != null, "Фёдор благодарит диалогом")
	var thanks: Array = _help.thanks_lines("fyodor_classic")
	var got: Array = _dialog_lines(dialog)
	_check(got.size() >= thanks.size() and String(got[0]) == String(thanks[0]),
		"в диалоге реплика благодарности")
	if dialog != null:
		dialog.call("cancel")
	await process_frame

	_add_item("bottle_kvass_okroshka", 2)
	fyodor.call("interact", null)
	await process_frame
	_check(_help.resident_done("CitizenFyodor"), "второе поручение Фёдора сдано через interact")
	_check_eq(int(_world.money), 500, "всего Фёдор заплатил 500 ₽")
	dialog = fyodor.get("_dialog")
	if dialog != null:
		dialog.call("cancel")
	await process_frame

	# После всех поручений — только тёплые реплики.
	fyodor.call("interact", null)
	await process_frame
	dialog = fyodor.get("_dialog")
	var warm: Array = _help.warm_lines("CitizenFyodor")
	var warm_got: Array = _dialog_lines(dialog)
	_check(warm_got.size() == warm.size() and String(warm_got[0]) == String(warm[0]),
		"после всех поручений Фёдора — тёплые реплики")
	if dialog != null:
		dialog.call("cancel")
	await process_frame
	fyodor.queue_free()
	await process_frame

	# --- Ходячий горожанин: set_talking(true/false) на самом узле ---
	_world.reset_new_game()
	var walker_script := GDScript.new()
	walker_script.source_code = (
		"extends \"res://entities/npc/ambient_npc.gd\"\n"
		+ "var talking_calls: Array = []\n"
		+ "func set_talking(value: bool) -> void:\n"
		+ "\ttalking_calls.append(value)\n"
	)
	var load_err := walker_script.reload()
	_check_eq(load_err, OK, "динамический наследник AmbientNpc компилируется")
	if load_err == OK:
		var walker: Node = walker_script.new()
		walker.name = "Walker02"
		walker.set("speaker", "Студент")
		root.add_child(walker)
		await process_frame
		_add_item("bottle_kvass_classic", 2)
		walker.call("interact", null)
		await process_frame
		_check(_help.errand_done("student_classic"), "Walker02 (Студент) принял 2 классики")
		_check_eq(int(_world.money), 150, "Студент заплатил 150 ₽")
		var calls: Array = walker.get("talking_calls")
		_check(calls.size() == 1 and bool(calls[0]), "set_talking(true) при открытии диалога")
		var wd: Node = walker.get("_dialog")
		if wd != null:
			wd.call("cancel")
		await process_frame
		calls = walker.get("talking_calls")
		_check(calls.size() == 2 and not bool(calls[1]), "set_talking(false) при закрытии диалога")
		walker.queue_free()
		await process_frame

	# --- Ходячий горожанин: set_talking есть у родителя-ходока ---
	_world.reset_new_game()
	var probe := TalkingProbe.new()
	probe.name = "Walker05Holder"
	root.add_child(probe)
	var walker5: Node = npc_script.new()
	walker5.name = "Walker05"
	walker5.set("speaker", "Мастеровой")
	probe.add_child(walker5)
	await process_frame
	_add_item("rope", 2)
	walker5.call("interact", null)
	await process_frame
	_check(_help.errand_done("master_rope"), "Walker05 (Мастеровой) принял 2 верёвки")
	_check_eq(int(_world.money), 150, "Мастеровой заплатил 150 ₽")
	_check(probe.calls.size() == 1 and bool(probe.calls[0]),
		"set_talking(true) на родителе-ходоке")
	var wd5: Node = walker5.get("_dialog")
	if wd5 != null:
		wd5.call("cancel")
	await process_frame
	_check(probe.calls.size() == 2 and not bool(probe.calls[1]),
		"set_talking(false) на родителе-ходоке")
	probe.queue_free()
	await process_frame

	# --- Обычный AmbientNpc (не из реестра) работает по-старому ---
	_world.reset_new_game()
	var other: Node = npc_script.new()
	other.name = "BabaNina"
	other.set("speaker", "Баба Нина")
	other.set("prompt", "[E] Поговорить")
	var ordinary_lines: Array[String] = ["Здравствуй, внучок."]
	other.set("lines", ordinary_lines)
	root.add_child(other)
	await process_frame
	_check_eq(String(other.call("get_prompt", null)), "[E] Поговорить",
		"обычный NPC: подсказка не меняется")
	other.call("interact", null)
	await process_frame
	var other_dialog: Node = other.get("_dialog")
	var other_got: Array = _dialog_lines(other_dialog)
	_check(other_got.size() >= 1 and String(other_got[0]) == "Здравствуй, внучок.",
		"обычный NPC говорит свои lines")
	if other_dialog != null:
		other_dialog.call("cancel")
	await process_frame
	other.queue_free()
	await process_frame
	_world.reset_new_game()


# ---------------------------------------------------------------------------
# Хелперы
# ---------------------------------------------------------------------------

func _add_item(item_id: String, qty: int) -> void:
	_world.apply_intent({"action": "add_item", "item_id": item_id, "qty": qty})


func _dialog_lines(dialog: Node) -> Array:
	if dialog == null:
		return []
	var ctx: Dictionary = dialog.get("context")
	return (ctx.get("lines", []) as Array).duplicate()


func _approx(actual: float, expected: float) -> bool:
	return absf(actual - expected) < 0.00001


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  [PASS] %s" % message)
	else:
		_failures += 1
		printerr("  [FAIL] %s" % message)


func _check_eq(actual: Variant, expected: Variant, message: String) -> void:
	_check(actual == expected, "%s (ожидалось: %s, получено: %s)" % [message, str(expected), str(actual)])
