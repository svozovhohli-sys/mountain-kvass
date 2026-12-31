class_name StoryQuests
extends RefCounted
## Сюжетные механики актов III–V (холод и утепление, купец Лыков, личные квесты
## троицы, ярмарка, шторм, своя лавка, визит кредитора) и рецепты кваса.
##
## Состояние целиком живёт в `WorldState.quest_flags` и `WorldState.stations`
## (payload), поэтому уезжает в JSON-сейв без отдельной секции. Все проверки
## предметов идут через ItemAccess (руки → тачка → пикап → фургон → пропы рядом);
## без игрока в дереве (юнит-тесты) — запасной путь через WorldState.inventory.

const ItemAccessScript := preload("res://core/item_access.gd")

# ---------------------------------------------------------------------------
# Акт III: «Холодные ветра»
# ---------------------------------------------------------------------------

## Утепление мастерской: 4 доски + 2 ткани + 2 верёвки.
const COLD_COST := {"boards": 4, "cloth": 2, "rope": 2}

## Купец Аркадий Лыков: 4 заказа подряд — игрок приносит партии кваса, Лыков
## платит по уговору. После четвёртого заказа `merchant_rival_done` — Лыков
## уезжает. Никаких суда и дегустации не обещаем: заказ есть заказ.
const MERCHANT_ORDERS: Array = [
	{
		"title": "Чайная на тракте",
		"request": "Чайная на тракте просит 6 бутылок классики к выходным.",
		"items": {"bottle_kvass_classic": 6},
		"reward": 1500,
	},
	{
		"title": "Свадьба в долине",
		"request": "Свадьба в долине: 4 бутылки окрошечного и 4 ягодного — два сорта к сроку.",
		"items": {"bottle_kvass_okroshka": 4, "bottle_kvass_berry": 4},
		"reward": 3000,
	},
	{
		"title": "Лесхоз",
		"request": "Лесхоз берёт 6 травяного и 6 классики — задаток вперёд.",
		"items": {"bottle_kvass_herbal": 6, "bottle_kvass_classic": 6},
		"reward": 5000,
	},
	{
		"title": "Зимний стол санатория",
		"request": "Санаторий к зимнему столу берёт партию: 6 классики и 6 травяного. Принеси — приму по уговору.",
		"items": {"bottle_kvass_classic": 6, "bottle_kvass_herbal": 6},
		"reward": 9000,
	},
]

## Личный квест Степана: колодец и колесо Матвея.
const STEPAN_WELL_COST := {"rope": 2, "cloth": 2}
const STEPAN_WHEEL_COST := {"boards": 2, "fine_boards": 1}

## Личный квест Нины: три редких сбора (флаги и подписи; точки — в valley.gd).
const NINA_HERBS: Array = [
	{"flag": "nina_herb_thyme", "title": "Чабрец", "prompt": "[E] Собрать чабрец"},
	{"flag": "nina_herb_verbena", "title": "Золотой корень", "prompt": "[E] Выкопать золотой корень"},
	{"flag": "nina_herb_oregano", "title": "Душица", "prompt": "[E] Собрать душицу"},
]

## Личный квест Игната: кеговая установка (материалы).
const IGNAT_COST := {"fine_boards": 4, "scrap_metal": 6, "rope": 2}

# ---------------------------------------------------------------------------
# Акт IV: «Ярмарка на перевале»
# ---------------------------------------------------------------------------

## Три ярмарки: игрок приносит конкурсный набор из трёх сортов к стенду ярмарки.
## Итог фиксированный (место/знак) — без имитации судейской дегустации.
const FAIR_STAGES: Array = [
	{
		"title": "Весенняя ярмарка",
		"request": "Конкурсный набор «к жаре»: 4 окрошечного, 4 ягодного и 2 классики.",
		"items": {"bottle_kvass_okroshka": 4, "bottle_kvass_berry": 4, "bottle_kvass_classic": 2},
		"reward": 8000,
		"result": "Весенняя ярмарка: набор принят, занял второе место.",
	},
	{
		"title": "Летняя ярмарка",
		"request": "Конкурсный набор «к мясу»: 4 классики, 4 травяного и 4 ягодного.",
		"items": {"bottle_kvass_classic": 4, "bottle_kvass_herbal": 4, "bottle_kvass_berry": 4},
		"reward": 15000,
		"result": "Летняя ярмарка: набор принят, занял первое место. Открыт рецепт «Легенды долины» — он продаётся в магазине города.",
	},
	{
		"title": "Осенняя ярмарка",
		"request": "Конкурсный набор «детям»: 6 ягодного, 4 окрошечного и 4 травяного.",
		"items": {"bottle_kvass_berry": 6, "bottle_kvass_okroshka": 4, "bottle_kvass_herbal": 4},
		"reward": 25000,
		"result": "Осенняя ярмарка: набор принят, золотой знак качества! Квас теперь продаётся на 20% дороже.",
	},
]

## Шторм ломает два самых используемых станка из шести (Hutor.pick_storm_stations);
## список жертв хранится в quest_flags["storm_victims"], старые сейвы без ключа
## и шторм при равных счётчиках ломают печь и котёл. Чинятся досками и ломом или
## бесплатно — разговором с одним из trio (Степан / Нина / Игнат).
const STORM_STATIONS: Array[String] = ["stepan_oven_01", "stepan_boiler_01"]
const STORM_VICTIMS_KEY := "storm_victims"
const STORM_STATION_TITLES := {
	"stepan_oven_01": "печь", "stepan_boiler_01": "котёл", "stepan_barrel_01": "бочка",
	"stepan_bottling_01": "розлив", "stepan_labels_01": "стол этикеток",
}
const STORM_REPAIR_COST := {"boards": 2, "scrap_metal": 1}

# ---------------------------------------------------------------------------
# Акт V: «Миллион и тишина»
# ---------------------------------------------------------------------------

## Своя лавка у дороги: постройка за деньги и доски, цена — на выбор игрока.
const ROADSIDE_COST := {"boards": 6, "fine_boards": 2}
const ROADSIDE_PRICE := 50000
const ROADSIDE_MODES: Array = [
	{"title": "По совести (+15%)", "multiplier": 1.15},
	{"title": "Вровень (база)", "multiplier": 1.0},
	{"title": "С наценкой (+30%)", "multiplier": 1.30},
]
## Золотой знак качества (осенняя ярмарка): +20% к цене кваса.
const GOLDEN_MARK_MULTIPLIER := 1.2

# ---------------------------------------------------------------------------
# Общие помощники
# ---------------------------------------------------------------------------

static func _flag(name: String) -> bool:
	return bool(WorldState.quest_flags.get(name, false))


static func _flag_int(name: String) -> int:
	return int(WorldState.quest_flags.get(name, 0))


static func item_name(item_id: String) -> String:
	var data: ItemData = Registry.get_item(item_id) if Registry != null else null
	return String(data.display_name) if data != null else item_id


static func items_text(req: Dictionary) -> String:
	var parts: Array[String] = []
	for item_id in req:
		parts.append("%s ×%d" % [item_name(String(item_id)), int(req[item_id])])
	return ", ".join(parts)


static func _has_direct_items(tree: SceneTree) -> bool:
	return tree != null and is_instance_valid(tree) and ItemAccessScript.get_player(tree) != null


static func count_items(tree: SceneTree, origin: Vector3, item_id: String) -> int:
	if _has_direct_items(tree):
		return ItemAccessScript.count_near(tree, origin, item_id)
	return WorldState.get_item_count(item_id)


static func has_items(tree: SceneTree, origin: Vector3, req: Dictionary) -> bool:
	for item_id in req:
		if count_items(tree, origin, String(item_id)) < int(req[item_id]):
			return false
	return true


## Чего не хватает: «Доски 1/4, Ткань 0/2» (пусто — всё есть).
static func missing_text(tree: SceneTree, origin: Vector3, req: Dictionary) -> String:
	var parts: Array[String] = []
	for item_id in req:
		var need := int(req[item_id])
		var have := count_items(tree, origin, String(item_id))
		if have < need:
			parts.append("%s %d/%d" % [item_name(String(item_id)), have, need])
	return ", ".join(parts)


static func consume_items(tree: SceneTree, origin: Vector3, req: Dictionary) -> bool:
	if not has_items(tree, origin, req):
		return false
	for item_id in req:
		var id := String(item_id)
		var qty := int(req[item_id])
		if _has_direct_items(tree):
			if ItemAccessScript.consume_near(tree, origin, id, qty) < qty:
				return false
		else:
			var res: Dictionary = WorldState.apply_intent({
				"action": "consume_item", "item_id": id, "qty": qty,
			})
			if not bool(res.get("ok", false)):
				return false
	return true


# ---------------------------------------------------------------------------
# Акт III: холод
# ---------------------------------------------------------------------------

## Холод приходит, когда завал на лесопилке разобран (снег с перевала тянет в
## долину), а мастерская ещё не утеплена. Утепление — часть условий закрытия
## Акта II (act2_done), поэтому не зависит от самого act2_done.
static func cold_prep_available() -> bool:
	return _flag("sawmill_cleared") and not _flag("freeplay")


static func cold_season() -> bool:
	return cold_prep_available() and not _flag("cold_prep_done")


static func insulate(tree: SceneTree, origin: Vector3) -> Dictionary:
	if _flag("cold_prep_done"):
		return {"ok": false, "error": "already"}
	if not cold_prep_available():
		return {"ok": false, "error": "not_cold"}
	if not consume_items(tree, origin, COLD_COST):
		return {"ok": false, "error": "not_enough"}
	WorldState.quest_flags["cold_prep_done"] = true
	EventBus.notification.emit("Мастерская утеплена: теперь брожение не боится холода.")
	EventBus.state_changed.emit("cold_prep_done")
	return {"ok": true}


# ---------------------------------------------------------------------------
# Акт III: купец Лыков
# ---------------------------------------------------------------------------

static func merchant_available() -> bool:
	return _flag("act2_done") and not _flag("merchant_rival_done") and not _flag("freeplay")


static func merchant_stage() -> int:
	return clampi(_flag_int("merchant_stage"), 0, MERCHANT_ORDERS.size())


static func merchant_order() -> Dictionary:
	var stage := merchant_stage()
	return MERCHANT_ORDERS[stage] if stage < MERCHANT_ORDERS.size() else {}


static func merchant_deliver(tree: SceneTree, origin: Vector3) -> Dictionary:
	if not merchant_available():
		return {"ok": false, "error": "not_available"}
	var stage := merchant_stage()
	if stage >= MERCHANT_ORDERS.size():
		return {"ok": false, "error": "done"}
	var order: Dictionary = MERCHANT_ORDERS[stage]
	if not consume_items(tree, origin, order["items"]):
		return {"ok": false, "error": "not_enough"}
	var reward := int(order["reward"])
	WorldState.apply_intent({"action": "add_money", "amount": reward})
	var next := stage + 1
	WorldState.quest_flags["merchant_stage"] = next
	EventBus.notification.emit("Заказ Лыкова сдан: %s · +%d ₽" % [String(order["title"]), reward])
	if next >= MERCHANT_ORDERS.size():
		WorldState.quest_flags["merchant_rival_done"] = true
		EventBus.notification.emit("Лыков уехал, оставив визитку: «Передумаете — найдите».")
		EventBus.state_changed.emit("merchant_rival_done")
	return {"ok": true, "stage": next, "reward": reward}


# ---------------------------------------------------------------------------
# Акт III: личные квесты троицы
# ---------------------------------------------------------------------------

static func stepan_quest_ready() -> bool:
	return _flag("act2_done") and not _flag("stepan_quest_done")


static func stepan_quest_stage() -> int:
	return _flag_int("stepan_quest_stage")


static func stepan_quest_start() -> void:
	if stepan_quest_stage() < 1:
		WorldState.quest_flags["stepan_quest_stage"] = 1


static func stepan_quest_turn_in() -> bool:
	if not stepan_quest_ready():
		return false
	if not (_flag("stepan_well_cleaned") and _flag("stepan_wheel_fixed")):
		return false
	WorldState.quest_flags["stepan_quest_done"] = true
	EventBus.notification.emit("Квест Степана закрыт: колодец и колесо Матвея снова в строю.")
	EventBus.state_changed.emit("stepan_quest_done")
	Story.refresh_school_unlock()
	return true


static func well_clean_available() -> bool:
	return _flag("act2_done") and not _flag("stepan_well_cleaned")


static func clean_well(tree: SceneTree, origin: Vector3) -> Dictionary:
	if _flag("stepan_well_cleaned"):
		return {"ok": false, "error": "already"}
	if not _flag("act2_done"):
		return {"ok": false, "error": "locked"}
	if not consume_items(tree, origin, STEPAN_WELL_COST):
		return {"ok": false, "error": "not_enough"}
	WorldState.quest_flags["stepan_well_cleaned"] = true
	EventBus.notification.emit("Колодец очищен: вода снова чистая.")
	EventBus.state_changed.emit("stepan_well_cleaned")
	return {"ok": true}


static func wheel_fix_available() -> bool:
	return _flag("act2_done") and _flag("stepan_well_cleaned") \
		and not _flag("stepan_wheel_fixed") and stepan_quest_stage() >= 1


static func fix_wheel(tree: SceneTree, origin: Vector3) -> Dictionary:
	if _flag("stepan_wheel_fixed"):
		return {"ok": false, "error": "already"}
	if not _flag("act2_done"):
		return {"ok": false, "error": "locked"}
	if not _flag("stepan_well_cleaned") or stepan_quest_stage() < 1:
		return {"ok": false, "error": "not_started"}
	if not consume_items(tree, origin, STEPAN_WHEEL_COST):
		return {"ok": false, "error": "not_enough"}
	WorldState.quest_flags["stepan_wheel_fixed"] = true
	EventBus.notification.emit("Колесо Матвея снова крутится на ручье.")
	EventBus.state_changed.emit("stepan_wheel_fixed")
	return {"ok": true}


static func nina_quest_ready() -> bool:
	return _flag("act2_done") and not _flag("nina_quest_done")


static func nina_quest_stage() -> int:
	return _flag_int("nina_quest_stage")


static func nina_quest_start() -> void:
	if nina_quest_stage() < 1:
		WorldState.quest_flags["nina_quest_stage"] = 1
		EventBus.state_changed.emit("nina_quest_stage")


static func nina_herbs_count() -> int:
	var found := 0
	for herb in NINA_HERBS:
		if _flag(String(herb["flag"])):
			found += 1
	return found


static func herb_collected(index: int) -> bool:
	if index < 0 or index >= NINA_HERBS.size():
		return false
	return _flag(String(NINA_HERBS[index]["flag"]))


## Собрать редкий сбор № index. true — собран впервые.
static func collect_herb(index: int) -> bool:
	if index < 0 or index >= NINA_HERBS.size():
		return false
	var flag := String(NINA_HERBS[index]["flag"])
	if _flag(flag):
		return false
	WorldState.quest_flags[flag] = true
	EventBus.notification.emit("Собрано: %s (%d/%d)" % [
		String(NINA_HERBS[index]["title"]), nina_herbs_count(), NINA_HERBS.size()])
	EventBus.state_changed.emit("nina_herb")
	return true


static func nina_turn_in() -> Dictionary:
	if not nina_quest_ready():
		return {"ok": false, "error": "not_available"}
	if nina_quest_stage() < 1:
		return {"ok": false, "error": "not_started"}
	if nina_herbs_count() < NINA_HERBS.size():
		return {"ok": false, "error": "not_enough"}
	WorldState.quest_flags["nina_quest_done"] = true
	EventBus.notification.emit("Квест Нины закрыт: она отдала страницу 2/3 тетради.")
	EventBus.state_changed.emit("nina_quest_done")
	Story.refresh_school_unlock()
	return {"ok": true}


static func ignat_quest_ready() -> bool:
	return _flag("act2_done") and not _flag("ignat_quest_done")


static func ignat_quest_stage() -> int:
	return _flag_int("ignat_quest_stage")


static func ignat_quest_start() -> void:
	if ignat_quest_stage() < 1:
		WorldState.quest_flags["ignat_quest_stage"] = 1
		EventBus.state_changed.emit("ignat_quest_stage")


static func ignat_turn_in(tree: SceneTree, origin: Vector3) -> Dictionary:
	if not ignat_quest_ready():
		return {"ok": false, "error": "not_available"}
	if ignat_quest_stage() < 1:
		return {"ok": false, "error": "not_started"}
	if not consume_items(tree, origin, IGNAT_COST):
		return {"ok": false, "error": "not_enough"}
	WorldState.quest_flags["ignat_quest_done"] = true
	EventBus.notification.emit("Квест Игната закрыт: кеговая установка собрана. «Двенадцать. Он на двенадцатом и встал».")
	EventBus.state_changed.emit("ignat_quest_done")
	Story.refresh_school_unlock()
	return {"ok": true}


# ---------------------------------------------------------------------------
# Акт IV: ярмарка, шторм
# ---------------------------------------------------------------------------

static func fair_stage() -> int:
	return clampi(_flag_int("fair_stage"), 0, FAIR_STAGES.size())


static func fair_open() -> bool:
	return _flag("act3_done")


static func fair_next() -> Dictionary:
	var stage := fair_stage()
	return FAIR_STAGES[stage] if stage < FAIR_STAGES.size() else {}


static func fair_deliver(tree: SceneTree, origin: Vector3) -> Dictionary:
	if not fair_open():
		return {"ok": false, "error": "not_open"}
	var stage := fair_stage()
	if stage >= FAIR_STAGES.size():
		return {"ok": false, "error": "all_done"}
	var entry: Dictionary = FAIR_STAGES[stage]
	if not consume_items(tree, origin, entry["items"]):
		return {"ok": false, "error": "not_enough"}
	var reward := int(entry["reward"])
	WorldState.apply_intent({"action": "add_money", "amount": reward})
	WorldState.quest_flags["fair_stage"] = stage + 1
	EventBus.notification.emit(String(entry["result"]))
	if stage == 1:
		WorldState.quest_flags["legend_recipe_unlocked"] = true
	elif stage == 2:
		WorldState.quest_flags["fair_golden_mark"] = true
	WorldState.quest_flags["fair_reward_total"] = _flag_int("fair_reward_total") + reward
	EventBus.state_changed.emit("fair_stage")
	if stage + 1 >= 2:
		maybe_start_storm()
	return {"ok": true, "stage": stage + 1, "reward": reward}


static func storm_active() -> bool:
	return _flag("storm_active")


## Станции, сломанные текущим штормом (quest_flags["storm_victims"]); старый
## сейв без ключа — печь и котёл.
static func storm_victims() -> Array[String]:
	var out: Array[String] = []
	var raw: Variant = WorldState.quest_flags.get(STORM_VICTIMS_KEY, null)
	if raw is Array:
		for item in raw:
			var sid := String(item)
			if Ids.is_valid_id(sid) and not out.has(sid):
				out.append(sid)
	if out.is_empty():
		for sid in STORM_STATIONS:
			out.append(sid)
	return out


## Запустить шторм, когда пройдена летняя ярмарка (fair_stage >= 2) и он ещё не
## пережит. Ломает два самых используемых станка (payload.broken = true).
static func maybe_start_storm() -> bool:
	if _flag("storm_active") or _flag("storm_survived"):
		return false
	if _flag_int("fair_stage") < 2:
		return false
	var victims: Array[String] = []
	var hutor_script: Script = load("res://core/hutor.gd")
	if hutor_script != null:
		var picked: Variant = hutor_script.call("pick_storm_stations")
		if picked is Array:
			for item in picked:
				var sid := String(item)
				if Ids.is_valid_id(sid) and not victims.has(sid):
					victims.append(sid)
	if victims.is_empty():
		victims = STORM_STATIONS.duplicate()
	WorldState.quest_flags["storm_active"] = true
	WorldState.quest_flags[STORM_VICTIMS_KEY] = victims.duplicate()
	for station_id in victims:
		_set_broken(station_id, true)
	var titles: Array[String] = []
	for sid in victims:
		titles.append(String(STORM_STATION_TITLES.get(sid, sid)))
	EventBus.notification.emit(
		"Большой шторм! Ветер повалил два станка — %s. Почините их (2 доски + 1 лом) или попросите помощи у соседей." % " и ".join(titles))
	EventBus.state_changed.emit("storm_started")
	return true


static func station_broken(station_id: String) -> bool:
	if not Ids.is_valid_id(station_id):
		return false
	var payload: Variant = WorldState.get_station(station_id).get("payload", {})
	return payload is Dictionary and bool((payload as Dictionary).get("broken", false))


static func _set_broken(station_id: String, broken: bool) -> void:
	WorldState.apply_intent({
		"action": "set_station",
		"station_id": station_id,
		"data": {"payload": {"broken": broken}},
	})


## Починить сломанный станок за доски и лом.
static func repair_station(tree: SceneTree, origin: Vector3, station_id: String) -> Dictionary:
	if not station_broken(station_id):
		return {"ok": false, "error": "not_broken"}
	if not consume_items(tree, origin, STORM_REPAIR_COST):
		return {"ok": false, "error": "not_enough"}
	_set_broken(station_id, false)
	EventBus.notification.emit("Станок починен.")
	check_storm_done()
	return {"ok": true}


## Бесплатная починка «руками соседа»: первый сломанный станок из жертв шторма, иначе "".
static func help_repair_station() -> String:
	if not _flag("storm_active"):
		return ""
	for station_id in storm_victims():
		if station_broken(station_id):
			_set_broken(station_id, false)
			check_storm_done()
			return station_id
	return ""


## Шторм пережит, когда все станки-жертвы снова работают.
static func check_storm_done() -> bool:
	if not _flag("storm_active"):
		return false
	for station_id in storm_victims():
		if station_broken(station_id):
			return false
	WorldState.quest_flags["storm_active"] = false
	WorldState.quest_flags["storm_survived"] = true
	EventBus.notification.emit("Шторм пережит: станки снова работают, соседи помогли, чем смогли.")
	EventBus.state_changed.emit("storm_survived")
	return true


# ---------------------------------------------------------------------------
# Акт V: своя лавка и визит кредитора
# ---------------------------------------------------------------------------

static func roadside_open() -> bool:
	return _flag("roadside_shop_open")


static func roadside_available() -> bool:
	return _flag("act4_done") and not _flag("roadside_shop_open") and not _flag("freeplay")


static func build_roadside(tree: SceneTree, origin: Vector3) -> Dictionary:
	if _flag("roadside_shop_open"):
		return {"ok": false, "error": "already"}
	if not _flag("act4_done"):
		return {"ok": false, "error": "locked"}
	if WorldState.money < ROADSIDE_PRICE:
		return {"ok": false, "error": "no_money"}
	if not has_items(tree, origin, ROADSIDE_COST):
		return {"ok": false, "error": "not_enough"}
	if not consume_items(tree, origin, ROADSIDE_COST):
		return {"ok": false, "error": "not_enough"}
	WorldState.apply_intent({"action": "add_money", "amount": -ROADSIDE_PRICE})
	WorldState.quest_flags["roadside_shop_open"] = true
	WorldState.quest_flags["roadside_price_mode"] = 0
	EventBus.notification.emit("Своя лавка у дороги открыта! Цену назначаете вы.")
	EventBus.state_changed.emit("roadside_shop_open")
	return {"ok": true}


static func own_price_mode() -> int:
	return clampi(_flag_int("roadside_price_mode"), 0, ROADSIDE_MODES.size() - 1)


static func own_price_title() -> String:
	return String(ROADSIDE_MODES[own_price_mode()]["title"])


static func own_price_multiplier() -> float:
	return float(ROADSIDE_MODES[own_price_mode()]["multiplier"])


static func set_own_price_mode(mode: int) -> void:
	WorldState.quest_flags["roadside_price_mode"] = clampi(mode, 0, ROADSIDE_MODES.size() - 1)
	EventBus.notification.emit("Цена в своей лавке: %s" % own_price_title())
	EventBus.state_changed.emit("roadside_price_mode")


static func golden_mark() -> bool:
	return _flag("fair_golden_mark")


## Итоговая цена продажи: золотой знак (+20%), наценка своей лавки и внешний
## множитель (например, бонус «Лавки города» за поручения горожан, CityHelp).
static func sale_price(base: int, own_shop: bool = false, extra_multiplier: float = 1.0) -> int:
	var price := float(base)
	if golden_mark():
		price *= GOLDEN_MARK_MULTIPLIER
	if own_shop:
		price *= own_price_multiplier()
	price *= extra_multiplier
	return maxi(1, int(round(price)))


static func creditor_available() -> bool:
	return _flag("act4_done") and _flag("roadside_shop_open") and not _flag("creditor_visit_done")


static func complete_creditor_visit() -> void:
	if _flag("creditor_visit_done"):
		return
	WorldState.quest_flags["creditor_visit_done"] = true
	EventBus.notification.emit("Кредитор уехал: он приходил за квасом, а не за деньгами.")
	EventBus.state_changed.emit("creditor_visit_done")


# ---------------------------------------------------------------------------
# Рецепты кваса (магазин города) и «Легенда долины»
# ---------------------------------------------------------------------------

static func has_recipe(recipe_id: String) -> bool:
	return _flag(recipe_id)


static func give_recipe(recipe_id: String) -> void:
	if _flag(recipe_id):
		return
	WorldState.quest_flags[recipe_id] = true
	EventBus.state_changed.emit(recipe_id)


## «Легенда долины» доступна, когда открыт рецепт (летняя ярмарка) и он куплен.
static func legend_available() -> bool:
	return _flag("legend_recipe_unlocked") and _flag("recipe_legend")


## Окрошечный сорт: открывается Актом II или рецептом из магазина города.
static func okroshka_known() -> bool:
	return _flag("act2_done") or _flag("recipe_okroshka")


## Ягодный / травяной сорт: Акт III или соответствующий рецепт.
static func berry_known() -> bool:
	return _flag("act3_done") or _flag("recipe_berry")


static func herbal_known() -> bool:
	return _flag("act3_done") or _flag("recipe_herbal")


static func infusion_known(kind: String) -> bool:
	if kind == "berry":
		return _flag("recipe_berry") or _flag("act3_done")
	if kind == "herbal":
		return _flag("recipe_herbal") or _flag("act3_done")
	return false
