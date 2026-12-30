class_name ItemAccess
extends RefCounted
## Единый физический слой доступа к предметам: руки игрока → тачка → кузов
## пикапа → предметы на земле (PhysProp).
##
## Инвентаря-словаря в этой цепочке нет: предмет существует либо в руках
## (CarryComponent), либо в кузове тачки/пикапа, либо физическим телом
## (PhysProp) в мире. Колодец, ручей, кучи материалов и лесной сбор спрашивают
## «сколько рядом» / «списать» / «выдать» через один класс, поэтому правила
## одинаковы везде и предмет не может «пропасть» в невидимом инвентаре.
##
## Все методы статические: это чистая функция над деревом сцены, а не узел.
## Кузов тачки/пикапа трогаем через их публичные методы, а если их нет —
## напрямую через поле `items` + `_refresh_cargo()` (duck typing: ItemAccess
## не тянет preload тяжёлых классов транспорта и не создаёт циклов).

## Радиус поиска ближайшей тачки и кузова пикапа вокруг точки действия.
const REACH := 8.0

const PLAYER_GROUP := "player"
const HANDCART_GROUP := "handcart"
const TRUCK_GROUP := "pickup_truck"
## Фургон с лесопилки (после починки двигателем): кузов на 48 мест рядом.
const VAN_GROUP := "van_storage"
## Группа физических предметов на земле (см. PhysProp._ready).
const PROP_GROUP := "phys_prop"

## Физическое тело «выпавшего» предмета. Скрипт грузим лениво, а не через
## preload: PhysProp ссылается на автолоады, а при `--script`-прогонах
## (tests/*.gd) автолоады ещё не зарегистрированы в момент компиляции зависимостей
## — ленивый load убирает «Identifier not found: Registry» из лога тестов.
## Кэш держим в статической переменной: load() один раз на весь прогон.
const PHYS_PROP_PATH := "res://entities/physics/phys_prop.gd"
static var _phys_prop_script: Script = null

## Пропы падают не в ноги игроку, а разбросом по кругу: так кучка читается.
const DROP_MIN_RADIUS := 0.5
const DROP_MAX_RADIUS := 0.9
const DROP_HEIGHT := 0.35


# ---------------------------------------------------------------------------
# Поиск игрока и «рук»
# ---------------------------------------------------------------------------

## Игрок долины (группа "player"). null — сцены нет или игрок ещё не готов.
static func get_player(tree: SceneTree) -> Node:
	if tree == null:
		return null
	return tree.get_first_node_in_group(PLAYER_GROUP)


## Компонент рук игрока (CarryComponent). Сначала по имени узла из player.tscn,
## затем — по контракту (единственный ребёнок с is_carrying).
static func get_carry(tree: SceneTree) -> Node:
	var player := get_player(tree)
	if player == null:
		return null
	var direct := player.get_node_or_null("CarryComponent")
	if direct != null:
		return direct
	for child in player.get_children():
		if String(child.name) == "CarryComponent" or child.has_method("is_carrying"):
			return child
	return null


# ---------------------------------------------------------------------------
# Ближайший транспорт
# ---------------------------------------------------------------------------

## Ближайшая собранная тачка в радиусе max_dist. Несобранная тачка невидима
## и не хранит груз, поэтому в расчёт не идёт.
static func nearest_handcart(tree: SceneTree, origin: Vector3, max_dist: float = REACH) -> Node:
	var best: Node = null
	var best_dist := max_dist
	for node in _group_nodes(tree, HANDCART_GROUP):
		if node.has_method("is_built") and not bool(node.call("is_built")):
			continue
		var distance := _distance(node, origin)
		if distance < 0.0 or distance > best_dist:
			continue
		best = node
		best_dist = distance
	return best


## Ближайший кузов пикапа в радиусе max_dist. Пока машину не отдали (нет
## ключей), её во дворе нет — такой кузов хранилищем не считается.
static func nearest_truck(tree: SceneTree, origin: Vector3, max_dist: float = REACH) -> Node:
	var best: Node = null
	var best_dist := max_dist
	for node in _group_nodes(tree, TRUCK_GROUP):
		if node.has_method("has_keys") and not bool(node.call("has_keys")):
			continue
		var distance := _distance(node, origin)
		if distance < 0.0 or distance > best_dist:
			continue
		best = node
		best_dist = distance
	return best


# ---------------------------------------------------------------------------
# Учёт и списание
# ---------------------------------------------------------------------------

## Ближайший фургон в радиусе max_dist: только построенный (is_built()).
static func nearest_van(tree: SceneTree, origin: Vector3, max_dist: float = REACH) -> Node:
	var best: Node = null
	var best_dist := max_dist
	for node in _group_nodes(tree, VAN_GROUP):
		if node.has_method("is_built") and not bool(node.call("is_built")):
			continue
		var distance := _distance(node, origin)
		if distance < 0.0 or distance > best_dist:
			continue
		best = node
		best_dist = distance
	return best


## Сколько item_id лежит в руках + на земле рядом (PhysProp) + в ближайшей
## тачке + ближайшем кузове + фургоне.
static func count_near(tree: SceneTree, origin: Vector3, item_id: String, max_dist: float = REACH) -> int:
	if item_id.is_empty():
		return 0
	var total := 0
	if _hands_hold(get_carry(tree), item_id):
		total += 1
	total += _nearby_props(tree, origin, max_dist, item_id).size()
	var cart := nearest_handcart(tree, origin, max_dist)
	if cart != null:
		total += _store_count(cart, item_id)
	var truck := nearest_truck(tree, origin, max_dist)
	if truck != null:
		total += _store_count(truck, item_id)
	var van := nearest_van(tree, origin, max_dist)
	if van != null:
		total += _store_count(van, item_id)
	return total


## Списать до qty штук в порядке руки → тачка → кузов пикапа → проп на земле
## (ближайший). Сначала тратится то, что игрок несёт/привёз, и только потом —
## что валяется под ногами: так печь не съедает зерно с земли, пока в тачке
## лежит своё. Возвращает, сколько реально списано: не хватает предмета —
## остаток остаётся в мире как был.
static func consume_near(tree: SceneTree, origin: Vector3, item_id: String, qty: int = 1, max_dist: float = REACH) -> int:
	if qty <= 0 or item_id.is_empty():
		return 0
	var left := qty

	var carry := get_carry(tree)
	if left > 0 and _hands_hold(carry, item_id):
		if carry.has_method("consume_carried"):
			carry.call("consume_carried")
		else:
			carry.set("carried_item_id", "")
			carry.set("carried_meta", {})
		left -= 1

	var cart := nearest_handcart(tree, origin, max_dist)
	while left > 0 and cart != null and _store_take(cart, item_id):
		left -= 1

	var truck := nearest_truck(tree, origin, max_dist)
	while left > 0 and truck != null and _store_take(truck, item_id):
		left -= 1

	var van := nearest_van(tree, origin, max_dist)
	while left > 0 and van != null and _store_take(van, item_id):
		left -= 1

	# Земля — последней: не хватило в руках/тачке/кузове, добираем с земли.
	# Проп уходит целиком и без выдачи в руки: _collect() помечает его подобранным,
	# гасит коллайдеры и отложенно удаляет узел.
	for prop in _nearby_props(tree, origin, max_dist, item_id):
		if left <= 0:
			break
		_remove_prop(prop)
		left -= 1

	return qty - left


## Выдать до qty штук: пустые руки и игрок рядом — в руки, иначе в незаполненную
## ближайшую тачку, иначе (fallback_to_prop) — физическим PhysProp у origin.
## Возвращает, сколько удалось выдать: не поместилось — вызывающий решает,
## оставить предмет в мире или сообщить игроку.
static func give_near(tree: SceneTree, origin: Vector3, item_id: String, qty: int = 1, fallback_to_prop: bool = true) -> int:
	if qty <= 0 or item_id.is_empty():
		return 0

	var player := get_player(tree)
	var carry := get_carry(tree)
	var player_near := player is Node3D \
			and (player as Node3D).global_position.distance_to(origin) <= REACH
	var cart := nearest_handcart(tree, origin)
	var van := nearest_van(tree, origin)
	var given := 0

	for unit in qty:
		if carry != null and player_near and not _hands_busy(carry):
			if bool(carry.call("pick_up", item_id)):
				given += 1
				continue
		if cart != null and _store_add(cart, item_id):
			given += 1
			continue
		if van != null and _store_add(van, item_id):
			given += 1
			continue
		if not fallback_to_prop:
			break
		if _spawn_prop(tree, origin, item_id, unit, qty) == null:
			break
		given += 1

	return given


# ---------------------------------------------------------------------------
# Подсказка об источниках
# ---------------------------------------------------------------------------

## Короткий список источников в радиусе REACH вокруг игрока — для подсказок UI
## и логов: "Только руки", "Руки + Рядом", "Руки + Тачка + Пикап".
## Правила те же, что у count_near: руки — если есть CarryComponent, «Рядом» —
## если в радиусе лежит хоть один PhysProp, транспорт — если собран/с ключами
## и ближе REACH.
static func describe_sources_near(player: Node3D) -> String:
	if player == null or not player.is_inside_tree():
		return "Нет доступа"
	var tree := player.get_tree()
	var origin := player.global_position
	var parts := PackedStringArray()
	if get_carry(tree) != null:
		parts.append("Руки")
	if not _nearby_props(tree, origin, REACH).is_empty():
		parts.append("Рядом")
	if nearest_handcart(tree, origin) != null:
		parts.append("Тачка")
	if nearest_truck(tree, origin) != null:
		parts.append("Пикап")
	if nearest_van(tree, origin) != null:
		parts.append("Фургон")
	if parts.is_empty():
		return "Нет источников"
	if parts.size() == 1 and parts[0] == "Руки":
		return "Только руки"
	return " + ".join(parts)


# ---------------------------------------------------------------------------
# Руки
# ---------------------------------------------------------------------------

static func _hands_busy(carry: Node) -> bool:
	if carry == null:
		return true
	if carry.has_method("is_carrying"):
		return bool(carry.call("is_carrying"))
	return not String(carry.get("carried_item_id")).is_empty()


static func _hands_hold(carry: Node, item_id: String) -> bool:
	if carry == null or item_id.is_empty():
		return false
	return String(carry.get("carried_item_id")) == item_id


# ---------------------------------------------------------------------------
# Кузов тачки/пикапа (duck typing)
# ---------------------------------------------------------------------------

static func _store_count(store: Node, item_id: String) -> int:
	if store.has_method("count_of"):
		return int(store.call("count_of", item_id))
	var raw: Variant = store.get("items")
	if not (raw is Array):
		return 0
	var total := 0
	for stored in raw as Array:
		if String(stored) == item_id:
			total += 1
	return total


static func _store_add(store: Node, item_id: String) -> bool:
	if store.has_method("add_item"):
		return bool(store.call("add_item", item_id))
	var raw: Variant = store.get("items")
	if not (raw is Array):
		return false
	if store.has_method("is_full") and bool(store.call("is_full")):
		return false
	# Кузов транспорта — обычный Array[String]. Array в GDScript ссылочный,
	# поэтому append/remove_at правят состояние узла напрямую.
	(raw as Array).append(item_id)
	_refresh_store(store)
	return true


static func _store_take(store: Node, item_id: String) -> bool:
	if store.has_method("take_item"):
		return not String(store.call("take_item", item_id)).is_empty()
	var raw: Variant = store.get("items")
	if not (raw is Array):
		return false
	var items := raw as Array
	var index := items.rfind(item_id)
	if index < 0:
		return false
	items.remove_at(index)
	_refresh_store(store)
	return true


static func _refresh_store(store: Node) -> void:
	if store.has_method("_refresh_cargo"):
		store.call("_refresh_cargo")


# ---------------------------------------------------------------------------
# Физический проп в мире
# ---------------------------------------------------------------------------

## Пропы item_id (пусто — любые) в радиусе radius от origin, от ближайшего к
## дальнему. Только реально лежащие: подобранные (_collected) и удаляемые тела
## не считаем — иначе счёт разошёлся бы с тем, что видит игрок.
static func _nearby_props(tree: SceneTree, origin: Vector3, radius: float, item_id: String = "") -> Array:
	var props: Array = []
	for node in _group_nodes(tree, PROP_GROUP):
		if node.is_queued_for_deletion() or bool(node.get("_collected")):
			continue
		if not item_id.is_empty() and String(node.get("item_id")) != item_id:
			continue
		var distance := _distance(node, origin)
		if distance < 0.0 or distance > radius:
			continue
		props.append(node)
	props.sort_custom(func(a: Node, b: Node) -> bool:
		return _distance(a, origin) < _distance(b, origin))
	return props


## Убрать проп с земли, не выдавая его в руки: штатный _collect() PhysProp.
static func _remove_prop(prop: Node) -> void:
	if prop.has_method("_collect"):
		prop.call("_collect")
	else:
		prop.queue_free()


## Скрипт PhysProp: ленивый load с кэшем (см. PHYS_PROP_PATH).
static func _get_phys_prop_script() -> Script:
	if _phys_prop_script == null:
		_phys_prop_script = load(PHYS_PROP_PATH) as Script
	return _phys_prop_script


## Выронить предмет у origin: круг радиусом 0.5–0.9 м, высота +0.35 м.
## Тело добавляется в текущую сцену и сразу начинает жить физикой.
static func _spawn_prop(tree: SceneTree, origin: Vector3, item_id: String,
		index: int, total: int) -> Node:
	if tree == null:
		return null
	var parent: Node = tree.current_scene
	if parent == null:
		parent = tree.root
	if parent == null:
		return null

	var script := _get_phys_prop_script()
	if script == null:
		return null
	var prop := script.new() as RigidBody3D
	if prop == null:
		return null
	prop.set("item_id", item_id)
	parent.add_child(prop)

	var angle := TAU * float(index) / float(maxi(total, 1))
	var spread := float((index * 7) % 10) / 9.0
	var radius := lerpf(DROP_MIN_RADIUS, DROP_MAX_RADIUS, spread)
	prop.global_position = origin + Vector3(cos(angle) * radius, DROP_HEIGHT, sin(angle) * radius)
	return prop


# ---------------------------------------------------------------------------
# Общее
# ---------------------------------------------------------------------------

static func _group_nodes(tree: SceneTree, group: String) -> Array:
	if tree == null:
		return []
	return tree.get_nodes_in_group(group)


## Плоское расстояние до узла; -1 — узел не в 3D и расстояния у него нет.
static func _distance(node: Node, origin: Vector3) -> float:
	var body := node as Node3D
	if body == null or not body.is_inside_tree():
		return -1.0
	return body.global_position.distance_to(origin)
