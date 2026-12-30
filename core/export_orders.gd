class_name ExportOrders
extends RefCounted
## «Экспортные заказы»: крупные партии кваса и досок для города. Открываются
## расчисткой лесопилки (Story.FLAG_SAWMILL_CLEARED), сдаются в лавке города
## (ShopUi, mode = "city_sales"). Платят ×3 обычной цены (Q23), срок — 2–3 дня.
##
## Каждый игровой день появляется 1–2 заказа (сид = день, генерация
## детерминирована). Состояние — в `WorldState.export_orders` (массив словарей с
## `id`), поэтому уезжает в JSON-сейв без отдельного поля. Счётчик сданных —
## `WorldState.quest_flags["export_completed"]`.

const FLAG_DAY := "export_day"
const FLAG_COMPLETED := "export_completed"
const STATUS_ACTIVE := "active"
const STATUS_DONE := "done"
const STATUS_EXPIRED := "expired"

## Множитель награды против обычной цены (Q23: экспорт платит ×3).
const MULTIPLIER := 3.0
## Бонус водителя (флаг driver_met): итоговая награда экспортного заказа +10%.
const DRIVER_BONUS := 1.1
const MIN_PER_DAY := 1
const MAX_PER_DAY := 2
const HISTORY_KEEP_DAYS := 3
const DEADLINE_MIN := 2
const DEADLINE_MAX := 3

## Пул предложений: base_price — обычная цена товара (как в лавке/магазине).
const OFFERS: Array = [
	{
		"item_id": "bottle_kvass_classic",
		"title": "Классический квас",
		"base_price": 110,
		"qty_min": 10, "qty_max": 16,
		"icon": "bottle",
		"customer": "Трактир «У моста»",
		"note": "Обоз уходит в столицу: бочки и ящики классики — к пятнице.",
	},
	{
		"item_id": "bottle_kvass_okroshka",
		"title": "Окрошечный квас",
		"base_price": 175,
		"qty_min": 6, "qty_max": 10,
		"icon": "bottle_okroshka",
		"customer": "Летняя веранда на бульваре",
		"note": "Городская публика просит окрошечный: пенный, с кислинкой.",
	},
	{
		"item_id": "bottle_kvass_berry",
		"title": "Ягодный квас",
		"base_price": 210,
		"qty_min": 5, "qty_max": 8,
		"icon": "bottle_berry",
		"customer": "Кондитерская «Рубиновая»",
		"note": "Витрина под ягодный квас: цвет и вкус — лицо заведения.",
	},
	{
		"item_id": "bottle_kvass_herbal",
		"title": "Травяной квас",
		"base_price": 195,
		"qty_min": 5, "qty_max": 8,
		"icon": "bottle_herbal",
		"customer": "Городская лечебница",
		"note": "Травяной — для больных и выздоравливающих: мягкий, луговой.",
	},
	{
		"item_id": "bottle_kvass_smoked",
		"title": "Копчёный квас",
		"base_price": 260,
		"qty_min": 4, "qty_max": 8,
		"icon": "bottle_smoked",
		"customer": "Трактир «У заставы»",
		"note": "Копчёный к дичи и копчёностям: гости спрашивают дымок и ржаную корку.",
	},
	{
		"item_id": "bottle_kvass_honey",
		"title": "Медовый квас",
		"base_price": 280,
		"qty_min": 4, "qty_max": 8,
		"icon": "bottle_honey",
		"customer": "Кондитерская «Медовый ряд»",
		"note": "Медовый — на витрину и к пряникам: мягкий, золотистый, с пасеки.",
	},
	{
		"item_id": "bottle_kvass_ginger",
		"title": "Имбирный квас",
		"base_price": 250,
		"qty_min": 4, "qty_max": 8,
		"icon": "bottle_ginger",
		"customer": "Городская чайная",
		"note": "Имбирный согревает в стужу: чайная берёт его к открытию сезона.",
	},
	{
		"item_id": "boards",
		"title": "Доски с пилорамы",
		"base_price": 28,
		"qty_min": 12, "qty_max": 20,
		"icon": "boards",
		"customer": "Строительная артель",
		"note": "Строим торговые ряды: ровная сосновая доска нужна к сроку.",
	},
	{
		"item_id": "fine_boards",
		"title": "Улучшенные доски",
		"base_price": 85,
		"qty_min": 8, "qty_max": 12,
		"icon": "boards_fine",
		"customer": "Корабельная верфь",
		"note": "На обшивку лодок и павильонов: только гладко строганые доски.",
	},
]


## Открыты ли экспортные заказы (расчищена лесопилка).
static func is_open() -> bool:
	return bool(WorldState.quest_flags.get("sawmill_cleared", false))


## Заказы на сегодня: просроченные помечает истёкшими, недостающие — генерирует.
## Пока лесопилка не расчищена — пусто (флаг дня не ставится, заказы появятся
## при первом заходе в лавку города после расчистки).
static func ensure_daily(day: int) -> Array:
	if not is_open():
		return []
	var today := maxi(day, 1)
	_expire_stale(today)
	if int(WorldState.quest_flags.get(FLAG_DAY, 0)) < today:
		_prune_history(today)
		_generate(today)
		WorldState.quest_flags[FLAG_DAY] = today
		EventBus.export_changed.emit()
	return active()


## Активные заказы в порядке появления (ссылки на словари WorldState.export_orders).
static func active() -> Array:
	var out: Array = []
	for entry in WorldState.export_orders:
		if entry is Dictionary and String(entry.get("status", "")) == STATUS_ACTIVE:
			out.append(entry)
	return out


## Заказ по id (ссылка на словарь внутри WorldState.export_orders) или {}.
static func get_order(order_id: String) -> Dictionary:
	for entry in WorldState.export_orders:
		if entry is Dictionary and String(entry.get("id", "")) == order_id:
			var found: Dictionary = entry
			return found
	return {}


## Сколько дней осталось до срока (0 — сдавать сегодня в последний раз).
static func days_left(order: Dictionary) -> int:
	return maxi(0, int(order.get("deadline_day", WorldState.day)) - WorldState.day)


## Сколько экспортных заказов сдано за всю партию.
static func completed_count() -> int:
	return int(WorldState.quest_flags.get(FLAG_COMPLETED, 0))


## Сдать заказ: списать товар (ItemAccess у origin, как у лавки), выплатить
## награду ×3, отметить выполненным. Без дерева — легаси-инвентарь WorldState.
static func deliver(order_id: String, tree: SceneTree = null, origin := Vector3.ZERO) -> Dictionary:
	var order := get_order(order_id)
	if order.is_empty():
		return {"ok": false, "error": "unknown_order"}
	if String(order.get("status", "")) != STATUS_ACTIVE:
		return {"ok": false, "error": "not_active"}
	if int(order.get("deadline_day", WorldState.day)) < WorldState.day:
		order["status"] = STATUS_EXPIRED
		EventBus.export_changed.emit()
		return {"ok": false, "error": "not_active"}
	var item_id := String(order.get("item_id", ""))
	var qty := int(order.get("qty", 1))
	var have := ItemAccess.count_near(tree, origin, item_id) if tree != null \
		else WorldState.get_item_count(item_id)
	if have < qty:
		return {"ok": false, "error": "not_enough"}
	var consumed := 0
	if tree != null:
		consumed = ItemAccess.consume_near(tree, origin, item_id, qty)
	else:
		var res: Dictionary = WorldState.apply_intent({
			"action": "consume_item", "item_id": item_id, "qty": qty,
		})
		consumed = qty if bool(res.get("ok", false)) else 0
	if consumed < qty:
		return {"ok": false, "error": "not_enough"}

	var reward := int(order.get("reward", 0))
	# Бонус водителя: заказ, созданный до знакомства с водителем, тоже получает +10%.
	if bool(WorldState.quest_flags.get("driver_met", false)) and not bool(order.get("driver_bonus", false)):
		reward = int(round(float(reward) * DRIVER_BONUS))
	if reward > 0:
		WorldState.apply_intent({"action": "add_money", "amount": reward})
	order["status"] = STATUS_DONE
	order["done_day"] = WorldState.day
	var done := completed_count() + 1
	WorldState.quest_flags[FLAG_COMPLETED] = done

	var title := String(order.get("title", "Заказ"))
	EventBus.notification.emit("Экспорт сдан: %s ×%d · +%d ₽ (×3)" % [title, qty, reward])
	EventBus.export_changed.emit()
	return {
		"ok": true,
		"order_id": order_id,
		"item_id": item_id,
		"qty": qty,
		"reward": reward,
		"completed": done,
	}


# ---------------------------------------------------------------------------
# Генерация
# ---------------------------------------------------------------------------

static func _generate(day: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = day * 6151 + 77
	var count := rng.randi_range(MIN_PER_DAY, MAX_PER_DAY)
	var pool: Array = OFFERS.duplicate()
	var created: Array = []
	for index in count:
		if pool.is_empty():
			break
		var pick := rng.randi_range(0, pool.size() - 1)
		var offer: Dictionary = pool[pick]
		pool.remove_at(pick)
		var qty := rng.randi_range(int(offer.get("qty_min", 1)), int(offer.get("qty_max", 1)))
		var base_price := int(offer.get("base_price", 0))
		var driver_bonus := bool(WorldState.quest_flags.get("driver_met", false))
		var reward_mult := MULTIPLIER * (DRIVER_BONUS if driver_bonus else 1.0)
		created.append({
			"id": Ids.make_export_id(day, index + 1),
			"item_id": String(offer.get("item_id", "")),
			"title": String(offer.get("title", "Экспорт")),
			"customer": String(offer.get("customer", "Город")),
			"note": String(offer.get("note", "")),
			"icon": String(offer.get("icon", "jar")),
			"qty": qty,
			"base_price": base_price,
			"multiplier": MULTIPLIER,
			"driver_bonus": driver_bonus,
			"reward": int(round(float(base_price) * float(qty) * reward_mult)),
			"created_day": day,
			"deadline_day": day + rng.randi_range(DEADLINE_MIN, DEADLINE_MAX),
			"status": STATUS_ACTIVE,
		})
	WorldState.export_orders.append_array(created)


static func _expire_stale(day: int) -> void:
	for entry in WorldState.export_orders:
		if not (entry is Dictionary):
			continue
		if String(entry.get("status", "")) != STATUS_ACTIVE:
			continue
		if int(entry.get("deadline_day", day)) < day:
			entry["status"] = STATUS_EXPIRED


static func _prune_history(day: int) -> void:
	var keep: Array = []
	for entry in WorldState.export_orders:
		if not (entry is Dictionary):
			continue
		if String(entry.get("status", STATUS_ACTIVE)) == STATUS_ACTIVE:
			keep.append(entry)
		elif int(entry.get("deadline_day", day)) >= day - HISTORY_KEEP_DAYS:
			keep.append(entry)
	WorldState.export_orders = keep
