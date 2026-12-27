class_name ValleyContracts
extends RefCounted
## «Заказы долины»: живые контракты соседей на квас и лесные дары.
##
## Каждый игровой день в долине появляется 2–3 заказа. Заказ — это просьба
## принести N штук конкретного товара к определённому дню; за срочность
## заказчик платит на 35–50% больше обычной цены (reward считается от
## base_price × qty). Просроченный заказ просто истекает, без штрафа.
##
## Всё состояние — в `WorldState.contracts` (массив словарей, каждый с `id`),
## поэтому заказы уезжают в JSON-сейв без отдельной сериализации. Счётчик
## выполненных заказов живёт в `WorldState.quest_flags["contracts_completed"]`
## и переживает чистку истории; на него опираются письма кредитора и сюжет.
##
## Генерация детерминирована днём (seed = day), поэтому один и тот же день
## даёт один и тот же набор заказов — удобно и для сейвов, и для тестов.

## Флаги в WorldState.quest_flags.
const FLAG_DAY := "contracts_day"
const FLAG_COMPLETED := "contracts_completed"
const FLAG_FIRST_DONE := "first_contract_done"

const STATUS_ACTIVE := "active"
const STATUS_DONE := "done"
const STATUS_EXPIRED := "expired"

## Надбавка к обычной цене, %.
const BONUS_OPTIONS := [35, 40, 45, 50]
const MIN_PER_DAY := 2
const MAX_PER_DAY := 3
## Сколько дней хранить закрытые заказы в сейве (история для UI, не для счёта).
const HISTORY_KEEP_DAYS := 3
## Срок исполнения: сегодня + 1..2 дня.
const DEADLINE_MIN := 1
const DEADLINE_MAX := 2

## Пул предложений. base_price — обычная цена товара в лавке (см. ShopUi и
## FlavorData), чтобы надбавка считалась от честной базы, а не от потолка.
const OFFERS: Array = [
	{
		"item_id": "bottle_kvass_classic",
		"title": "Классический квас",
		"base_price": 110,
		"qty_min": 2, "qty_max": 3,
		"icon": "bottle",
		"customer": "Пекарь Митрич",
		"note": "К свадьбе дочки: чтобы пенный, да покрепче.",
	},
	{
		"item_id": "bottle_kvass_okroshka",
		"title": "Окрошечный квас",
		"base_price": 175,
		"qty_min": 1, "qty_max": 2,
		"icon": "bottle_okroshka",
		"customer": "Кузнец Фрол",
		"note": "На покос идём — нужен летний, с кислинкой.",
	},
	{
		"item_id": "bottle_kvass_berry",
		"title": "Ягодный квас",
		"base_price": 210,
		"qty_min": 1, "qty_max": 2,
		"icon": "bottle_berry",
		"customer": "Пасечник Гурий",
		"note": "Гости из города нагрянули — хочу удивить.",
	},
	{
		"item_id": "bottle_kvass_herbal",
		"title": "Травяной квас",
		"base_price": 195,
		"qty_min": 1, "qty_max": 2,
		"icon": "bottle_herbal",
		"customer": "Травница Агафья",
		"note": "Для больного соседа: луговой, мягкий, с мятой.",
	},
	{
		"item_id": "forest_berries",
		"title": "Лесные ягоды",
		"base_price": 18,
		"qty_min": 3, "qty_max": 5,
		"icon": "berries",
		"customer": "Ребятня с выгона",
		"note": "На варенье к ярмарке — горсть-другую, а лучше две.",
	},
	{
		"item_id": "forest_mushrooms",
		"title": "Лесные грибы",
		"base_price": 22,
		"qty_min": 2, "qty_max": 4,
		"icon": "mushrooms",
		"customer": "Сторож Панкрат",
		"note": "Сушёные в дорогу — зима длинная, а гриб сытный.",
	},
	{
		"item_id": "wild_herbs",
		"title": "Дикие травы",
		"base_price": 15,
		"qty_min": 3, "qty_max": 5,
		"icon": "herbs",
		"customer": "Знахарка Варвара",
		"note": "На отвары и настои: бери у ручья, там душистее.",
	},
]


## Заказы на сегодня. Просроченные помечает истёкшими, недостающие — генерирует.
## Возвращает активные заказы (ссылки на словари внутри WorldState.contracts).
static func ensure_daily(day: int) -> Array:
	var today := maxi(day, 1)
	_expire_stale(today)
	var generated_for := int(WorldState.quest_flags.get(FLAG_DAY, 0))
	if generated_for < today:
		_prune_history(today)
		_generate(today)
		WorldState.quest_flags[FLAG_DAY] = today
		EventBus.contracts_changed.emit()
	return active()


## Активные заказы в порядке появления.
static func active() -> Array:
	var out: Array = []
	for entry in WorldState.contracts:
		if entry is Dictionary and String(entry.get("status", "")) == STATUS_ACTIVE:
			out.append(entry)
	return out


## Заказ по id (ссылка на словарь в WorldState.contracts) или пустой словарь.
static func get_contract(contract_id: String) -> Dictionary:
	for entry in WorldState.contracts:
		if entry is Dictionary and String(entry.get("id", "")) == contract_id:
			var found: Dictionary = entry
			return found
	return {}


## Хватает ли товара, чтобы закрыть заказ прямо сейчас.
## tree задан (обычная игра) — товар считается физически вокруг origin через
## ItemAccess: руки игрока → тачка → кузов пикапа, ровно как у прилавка.
## Без дерева сцены (юнит-тесты) — мягкий откат на легаси-WorldState.inventory.
static func can_deliver(contract: Dictionary, tree: SceneTree = null, origin := Vector3.ZERO) -> bool:
	if contract.is_empty():
		return false
	var item_id := String(contract.get("item_id", ""))
	var qty := int(contract.get("qty", 0))
	if item_id.is_empty() or qty <= 0:
		return false
	return _count_for_delivery(tree, origin, item_id) >= qty


## Сколько товара реально доступно для сдачи. Единственный источник правды:
## ItemAccess рядом с origin, иначе (нет дерева) — легаси-инвентарь WorldState.
static func _count_for_delivery(tree: SceneTree, origin: Vector3, item_id: String) -> int:
	if tree != null:
		return ItemAccess.count_near(tree, origin, item_id)
	return WorldState.get_item_count(item_id)


## Списать qty товара для заказа. true — списано ровно qty, иначе ничего не
## трогаем (ItemAccess.consume_near берёт по одному, поэтому сверяем остаток).
static func _consume_for_delivery(tree: SceneTree, origin: Vector3, item_id: String, qty: int) -> bool:
	if tree != null:
		return ItemAccess.consume_near(tree, origin, item_id, qty) >= qty
	var consumed: Dictionary = WorldState.apply_intent({
		"action": "consume_item", "item_id": item_id, "qty": qty,
	})
	return bool(consumed.get("ok", false))


## Сколько дней осталось до срока (0 — сдавать сегодня в последний раз).
static func days_left(contract: Dictionary) -> int:
	var deadline := int(contract.get("deadline_day", WorldState.day))
	return maxi(0, deadline - WorldState.day)


## Сколько заказов уже сдано за всю партию.
static func completed_count() -> int:
	return int(WorldState.quest_flags.get(FLAG_COMPLETED, 0))


## Сдать заказ: списать товар, выплатить награду, отметить заказ выполненным.
## Деньги идут через apply_intent — как и вся остальная экономика. Товар при
## заданном tree списывается физически через ItemAccess там же, где считался.
static func deliver(contract_id: String, tree: SceneTree = null, origin := Vector3.ZERO) -> Dictionary:
	var contract := get_contract(contract_id)
	if contract.is_empty():
		return {"ok": false, "error": "unknown_contract"}
	if String(contract.get("status", "")) != STATUS_ACTIVE:
		return {"ok": false, "error": "not_active"}
	if int(contract.get("deadline_day", WorldState.day)) < WorldState.day:
		# Срок вышел, а заказ ещё не отмечен истёкшим (например, лавку не открывали).
		contract["status"] = STATUS_EXPIRED
		EventBus.contracts_changed.emit()
		return {"ok": false, "error": "not_active"}
	if not can_deliver(contract, tree, origin):
		return {"ok": false, "error": "not_enough"}

	var item_id := String(contract.get("item_id", ""))
	var qty := int(contract.get("qty", 1))
	if not _consume_for_delivery(tree, origin, item_id, qty):
		return {"ok": false, "error": "not_enough"}

	var reward := int(contract.get("reward", 0))
	if reward > 0:
		WorldState.apply_intent({"action": "add_money", "amount": reward})

	contract["status"] = STATUS_DONE
	contract["done_day"] = WorldState.day

	var done := completed_count() + 1
	WorldState.quest_flags[FLAG_COMPLETED] = done
	if done == 1:
		WorldState.quest_flags[FLAG_FIRST_DONE] = true

	var title := String(contract.get("title", "Заказ"))
	EventBus.notification.emit("Заказ сдан: %s ×%d · +%d ₽" % [title, qty, reward])
	EventBus.contract_completed.emit(contract_id, reward)
	EventBus.contracts_changed.emit()
	return {
		"ok": true,
		"contract_id": contract_id,
		"item_id": item_id,
		"qty": qty,
		"reward": reward,
		"completed": done,
	}


# ---------------------------------------------------------------------------
# Генерация
# ---------------------------------------------------------------------------

static func _generate(day: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = day * 7919 + 101
	var count := rng.randi_range(MIN_PER_DAY, MAX_PER_DAY)
	var pool: Array = OFFERS.duplicate()
	var created: Array = []
	for index in count:
		if pool.is_empty():
			break
		var pick := rng.randi_range(0, pool.size() - 1)
		var offer: Dictionary = pool[pick]
		pool.remove_at(pick)
		created.append(_make_contract(offer, day, index + 1, rng))
	WorldState.contracts.append_array(created)
	return created


static func _make_contract(offer: Dictionary, day: int, index: int, rng: RandomNumberGenerator) -> Dictionary:
	var qty := rng.randi_range(int(offer.get("qty_min", 1)), int(offer.get("qty_max", 1)))
	var bonus := int(BONUS_OPTIONS[rng.randi_range(0, BONUS_OPTIONS.size() - 1)])
	var base_price := int(offer.get("base_price", 0))
	var reward := int(round(float(base_price) * float(qty) * (1.0 + float(bonus) / 100.0)))
	return {
		"id": Ids.make_contract_id(day, index),
		"item_id": String(offer.get("item_id", "")),
		"title": String(offer.get("title", "Заказ")),
		"customer": String(offer.get("customer", "Сосед")),
		"note": String(offer.get("note", "")),
		"icon": String(offer.get("icon", "jar")),
		"qty": qty,
		"base_price": base_price,
		"bonus_pct": bonus,
		"reward": reward,
		"created_day": day,
		"deadline_day": day + rng.randi_range(DEADLINE_MIN, DEADLINE_MAX),
		"status": STATUS_ACTIVE,
	}


## Срок вышел — заказ истекает. Штрафа нет: долина не банк.
static func _expire_stale(day: int) -> void:
	for entry in WorldState.contracts:
		if not (entry is Dictionary):
			continue
		if String(entry.get("status", "")) != STATUS_ACTIVE:
			continue
		if int(entry.get("deadline_day", day)) < day:
			entry["status"] = STATUS_EXPIRED


## Чистка старых закрытых заказов, чтобы сейв не пух. Счётчик сданных не трогаем.
static func _prune_history(day: int) -> void:
	var keep: Array = []
	for entry in WorldState.contracts:
		if not (entry is Dictionary):
			continue
		if String(entry.get("status", STATUS_ACTIVE)) == STATUS_ACTIVE:
			keep.append(entry)
		elif int(entry.get("deadline_day", day)) >= day - HISTORY_KEEP_DAYS:
			keep.append(entry)
	WorldState.contracts = keep
