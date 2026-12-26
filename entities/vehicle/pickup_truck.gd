class_name PickupTruck
extends InteractableBase
## Старенький пикап во дворе: грузовой «склад на колёсах» между мастерской и лавкой.
##
## Зачем он нужен. Руками за один рейс до лавки уносится 1–4 бутылки, а варка
## даёт ящик (6+) — приходится бегать. Пикап собирает товар в кузов и отвозит
## его в лавку оптом:
##
##   [E]         — погрузить 1 шт. (из рук, иначе первый подходящий из инвентаря)
##   [Shift+E]   — погрузить всё выбранного вида (бутылки/дары) разом
##   [R]         — рейс в лавку: продать весь товар из кузова
##   [Shift+R]   — выгрузить кузов обратно в инвентарь
##
## Грузятся только «товарные» предметы: бутылки кваса/уксуса и лесные дары
## (теги bottle / sale / forage). Плюс ящик кваса, если он лежит в инвентаре.
## Вместимость кузова — MAX_ITEMS; на борту Label3D-счётчик «КУЗОВ n/24».
##
## Оптовая доставка: если в кузове ≥ WHOLESALE_MIN_BOTTLES бутылок кваса, лавка
## платит +WHOLESALE_BONUS ко всей сумме рейса. Рейс занимает TRIP_MINUTES
## игрового времени (мир тикает те же часы, что и суточный цикл).
##
## Пикап пока не «водится» (это статичный узел): рейс — честная абстракция
## поездки, а не телепорт игрока. Визуал собран из ДВУХ MultiMesh (кузов и груз),
## поэтому в долине он стоит 2 draw call, а не 25.

const TRUCK_GROUP := "pickup_truck"
const MAX_ITEMS := 24

## Опт: столько бутылок кваса (не уксуса) включают надбавку за объём.
const WHOLESALE_MIN_BOTTLES := 6
const WHOLESALE_BONUS := 0.10
## Длительность рейса в игровых минутах: 25 мин ≈ 28 реальных секунд дня
## (DAY_LENGTH_SECONDS = 1080 с на 24 ч).
const TRIP_MINUTES := 25.0

## id для ручного ящика (тяжёлый контейнер из CarryCrate). Из рук его не берём:
## объект мира вернулся бы на землю и получил бы «двойника» в кузове.
const CRATE_ID := "kvass_crate"

const BODY := Color(0.34, 0.43, 0.52)
const BODY_DARK := Color(0.22, 0.27, 0.32)
const WOOD := Color(0.47, 0.33, 0.20)
const GLASS := Color(0.17, 0.24, 0.27)
const METAL := Color(0.56, 0.58, 0.61)
const WHEEL := Color(0.10, 0.10, 0.11)
const LIGHT := Color(1.0, 0.90, 0.60)

## Визуал груза: до стольких коробок показываем в кузове, остальное — счётчиком.
const MAX_VISUALS := 8
const CARGO_SLOT_XS: Array[float] = [-0.55, -0.18, 0.19, 0.56]
const CARGO_SLOT_ZS: Array[float] = [0.5, 1.15]
const CARGO_Y := 0.86
const CARGO_SCALE := Vector3(0.30, 0.30, 0.30)

const PhysPropScript := preload("res://entities/physics/phys_prop.gd")
const ShopUiScript := preload("res://ui/shop_ui.gd")
const ShopCatalogScript := preload("res://data/shop_catalog.gd")
const PackingDozenScript := preload("res://ui/minigames/packing_dozen_minigame.gd")
const MINIGAME_LAYER_GROUP := "minigame_layer"
## Качество «Дюжины» в headless (как auto_result мини-игры).
const PACKING_AUTO_QUALITY := 0.8

## Единицы груза в порядке погрузки. Дубликаты — это и есть «стопка».
var items: Array[String] = []

var _cargo_multimesh: MultiMesh
var _cargo_instance: MultiMeshInstance3D
var _counter: Label3D
var _packing: MinigameBase = null


func _ready() -> void:
	super._ready()
	add_to_group(TRUCK_GROUP)
	_build_body()
	_build_cargo_layer()
	_build_collider()
	_refresh_cargo()


# ---------------------------------------------------------------------------
# Состояние кузова
# ---------------------------------------------------------------------------

func cargo_total() -> int:
	return items.size()


func is_full() -> bool:
	return items.size() >= MAX_ITEMS


func count_of(item_id: String) -> int:
	var total := 0
	for id in items:
		if id == item_id:
			total += 1
	return total


## Сводка для подсказки: «бутылка кваса ×6, земляника ×2 …» (не больше трёх видов).
func cargo_summary() -> String:
	var counts := _counts()
	if counts.is_empty():
		return "пусто"
	var parts: Array[String] = []
	for item_id in counts:
		parts.append("%s ×%d" % [_item_name(item_id), int(counts[item_id])])
		if parts.size() >= 3:
			break
	var text := ", ".join(parts)
	if counts.size() > 3:
		text += " …"
	return text


# ---------------------------------------------------------------------------
# Погрузка
# ---------------------------------------------------------------------------

## [E]: одна единица — из рук, иначе из инвентаря. false — грузить нечего/полно.
func load_from_player(player: Node) -> bool:
	if is_full():
		EventBus.notification.emit("Кузов полон (%d/%d)" % [items.size(), MAX_ITEMS])
		return false

	var carry := _carry_of(player)
	if carry != null and bool(carry.call("is_carrying")):
		var held := String(carry.get("carried_item_id"))
		var meta: Variant = carry.get("carried_meta")
		var is_world_object := meta is Dictionary and bool((meta as Dictionary).get("world_object", false))
		if not is_loadable(held) or is_world_object or held == CRATE_ID:
			EventBus.notification.emit("В кузов грузят квас, заготовки и лесные дары")
			return false
		carry.call("consume_carried")
		items.append(held)
		_refresh_cargo()
		EventBus.notification.emit("В кузов: %s (%d/%d)" % [
			_item_name(held), items.size(), MAX_ITEMS,
		])
		return true

	var item_id := _pick_inventory_item()
	if item_id.is_empty():
		EventBus.notification.emit("Нечего грузить: квас разлит в бутылки, а дары — в инвентаре")
		return false
	if not _take_from_inventory(item_id, 1):
		return false
	items.append(item_id)
	_refresh_cargo()
	EventBus.notification.emit("В кузов: %s (%d/%d)" % [
		_item_name(item_id), items.size(), MAX_ITEMS,
	])
	return true


## [Shift+E]: погрузить всё выбранного вида — из рук и из инвентаря.
## Возвращает, сколько единиц переехало в кузов.
func load_all_from_player(player: Node) -> int:
	var moved := 0

	var carry := _carry_of(player)
	var target_id := ""
	if carry != null and bool(carry.call("is_carrying")):
		var held := String(carry.get("carried_item_id"))
		var meta: Variant = carry.get("carried_meta")
		var is_world_object := meta is Dictionary and bool((meta as Dictionary).get("world_object", false))
		if is_loadable(held) and not is_world_object and held != CRATE_ID:
			carry.call("consume_carried")
			items.append(held)
			moved += 1
			target_id = held
		else:
			EventBus.notification.emit("В кузов грузят квас, заготовки и лесные дары")
			return 0

	if target_id.is_empty():
		target_id = _pick_inventory_item()
	if target_id.is_empty():
		if moved == 0:
			EventBus.notification.emit("Нечего грузить: в инвентаре нет товара")
		return moved

	while not is_full() and _take_from_inventory(target_id, 1):
		items.append(target_id)
		moved += 1

	_refresh_cargo()
	if moved > 0:
		EventBus.notification.emit("В кузов: %s ×%d (всего %d/%d)" % [
			_item_name(target_id), moved, items.size(), MAX_ITEMS,
		])
	return moved


## [Shift+R]: вернуть весь кузов в инвентарь. Возвращает число выгруженных.
func unload_all(_player: Node = null) -> int:
	if items.is_empty():
		EventBus.notification.emit("Кузов пуст")
		return 0
	var moved := 0
	while not items.is_empty():
		var item_id: String = items.pop_back()
		var result: Dictionary = WorldState.apply_intent({
			"action": "add_item", "item_id": item_id, "qty": 1,
		})
		if not bool(result.get("ok", false)):
			# Инвентарь не принял — возвращаем единицу обратно, ничего не теряем.
			items.append(item_id)
			break
		moved += 1
	_refresh_cargo()
	if moved > 0:
		EventBus.notification.emit("Выгружено из кузова: %d шт." % moved)
	return moved


# ---------------------------------------------------------------------------
# Рейс в лавку (оптовая продажа)
# ---------------------------------------------------------------------------

## Сколько единиц в кузове лавка вообще готова взять.
func sellable_count() -> int:
	var total := 0
	for item_id in items:
		if _unit_price(item_id) > 0:
			total += 1
	return total


## Бутылки кваса (без уксуса и пустой тары) — для порога оптовой надбавки.
func bottle_units() -> int:
	var total := 0
	for item_id in items:
		if item_id.begins_with("bottle_kvass_"):
			total += 1
	return total


## Подсказка для [R] у прилавка лавки. Пустая строка — груза нет.
func shop_delivery_prompt() -> String:
	var sellable := sellable_count()
	if sellable <= 0:
		return ""
	var text := "[R] Принять груз с пикапа: %d шт." % sellable
	if bottle_units() >= WHOLESALE_MIN_BOTTLES:
		text += " (+10% за опт)"
	return text


## Рейс в лавку: продаём всё, что лавка берёт, остальное остаётся в кузове.
## Тратит TRIP_MINUTES игрового времени. Возвращает отчёт для тестов/UI.
func deliver_to_shop() -> Dictionary:
	if items.is_empty():
		EventBus.notification.emit("Кузов пуст — везти нечего")
		return {"ok": false, "error": "empty"}

	var plan := _sell_plan()
	if plan.is_empty():
		EventBus.notification.emit("Лавка не берёт груз из кузова: нужен квас или лесные дары")
		return {"ok": false, "error": "not_sellable"}

	var base_total := 0
	var units := 0
	for item_id in plan:
		var entry: Dictionary = plan[item_id]
		base_total += int(entry["qty"]) * int(entry["price"])
		units += int(entry["qty"])

	var bottles := bottle_units()
	var bonus := 0
	if bottles >= WHOLESALE_MIN_BOTTLES:
		bonus = int(round(float(base_total) * WHOLESALE_BONUS))
	var total := base_total + bonus

	for item_id in plan:
		_remove_units(item_id, int(plan[item_id]["qty"]))
	_refresh_cargo()

	WorldState.apply_intent({"action": "add_money", "amount": total})
	WorldState.apply_intent({"action": "spend_time", "minutes": TRIP_MINUTES})
	if bottles > 0:
		_mark_first_sale()

	var message := "Рейс в лавку: продано %d шт. за %d ₽" % [units, total]
	if bonus > 0:
		message += " (в т.ч. +%d ₽ за опт)" % bonus
	if items.is_empty():
		message += ". Кузов пуст."
	else:
		message += ". В кузове осталось %d шт." % items.size()
	EventBus.notification.emit(message)

	return {
		"ok": true,
		"units": units,
		"base_total": base_total,
		"bonus": bonus,
		"total": total,
		"bottles": bottles,
		"left": items.size(),
	}


# ---------------------------------------------------------------------------
# Взаимодействие
# ---------------------------------------------------------------------------

func get_prompt(player: Node) -> String:
	var count := "%d/%d" % [items.size(), MAX_ITEMS]
	var carry := _carry_of(player)
	if carry != null and bool(carry.call("is_carrying")):
		var held := String(carry.get("carried_item_id"))
		if is_loadable(held) and held != CRATE_ID:
			return "[E] Погрузить в кузов: %s (%s)   [Shift+E] всё" % [
				_item_name(held), count,
			]
	var inventory_item := _pick_inventory_item()
	if not inventory_item.is_empty():
		return "[E] Погрузить из инвентаря: %s (%s)   [Shift+E] всё" % [
			_item_name(inventory_item), count,
		]
	if not items.is_empty():
		return "[E] В кузове: %s (%s)   [Ctrl+E] сборка «Дюжина»" % [cargo_summary(), count]
	return "[E] Кузов пуст — принесите квас или лесные дары"


func get_alt_prompt(_player: Node) -> String:
	if items.is_empty():
		return ""
	if sellable_count() <= 0:
		return "[R] Выгрузить кузов (%d шт.)" % items.size()
	var text := "[R] Рейс в лавку: продать %d шт." % sellable_count()
	if bottle_units() >= WHOLESALE_MIN_BOTTLES:
		text += " (+10% за опт)"
	text += "   [Shift+R] выгрузить"
	return text


func interact(player: Node) -> void:
	# Ctrl+E — сборка ящика «Дюжина» (мини-игра, без расхода товара из кузова).
	if Input.is_key_pressed(KEY_CTRL):
		_open_packing()
		return
	if Input.is_key_pressed(KEY_SHIFT):
		load_all_from_player(player)
		return
	load_from_player(player)


## Мини-игра «Дюжина»: тост по качеству. Открывается по [Ctrl+E], пока кузов не
## занят другой сборкой. В headless — сразу результат по умолчанию.
func _open_packing() -> void:
	if _packing != null:
		return
	if MinigameBase.is_headless():
		_on_packing_finished({"quality": PACKING_AUTO_QUALITY})
		return
	var game := PackingDozenScript.new() as MinigameBase
	if game == null:
		return
	game.name = "PickupPackingDozen"
	game.finished.connect(_on_packing_finished)
	game.cancelled.connect(_on_packing_cancelled)
	_packing = game

	var layer := get_tree().get_first_node_in_group(MINIGAME_LAYER_GROUP)
	if layer != null:
		layer.add_child(game)
	else:
		get_tree().root.add_child(game)
	game.open({"title": "Сборка ящика «Дюжина»"})


func _on_packing_finished(result: Dictionary = {}) -> void:
	var quality := float(result.get("quality", PACKING_AUTO_QUALITY))
	EventBus.notification.emit(
		"Ящик «Дюжина» собран: аккуратность %d%%" % int(round(quality * 100.0))
	)
	_release_packing()


func _on_packing_cancelled(_result: Variant = {}) -> void:
	_release_packing()


func _release_packing() -> void:
	if _packing != null:
		if is_instance_valid(_packing):
			_packing.queue_free()
		_packing = null


func alt_interact(player: Node) -> void:
	if items.is_empty():
		EventBus.notification.emit("Кузов пуст — везти нечего")
		return
	# Shift — выгрузить обратно; без Shift — рейс. Если лавке нечего предложить,
	# [R] честно выгружает кузов, а не молчит.
	if Input.is_key_pressed(KEY_SHIFT) or _sell_plan().is_empty():
		unload_all(player)
		return
	deliver_to_shop()


# ---------------------------------------------------------------------------
# Предметы
# ---------------------------------------------------------------------------

## Что вообще можно положить в кузов: бутылки (тег bottle), товар на продажу
## (sale), лесные дары (forage) и ящик кваса — если он в инвентаре.
func is_loadable(item_id: String) -> bool:
	if item_id.is_empty() or not Ids.is_valid_id(item_id):
		return false
	if item_id == CRATE_ID:
		return true
	var item: ItemData = Registry.get_item(item_id)
	if item == null:
		return false
	return item.has_tag("bottle") or item.has_tag("sale") or item.has_tag("forage")


## Приоритет при автовыборе из инвентаря: готовый квас, потом дары, потом тара.
func _load_priority(item_id: String) -> int:
	if item_id.begins_with("bottle_kvass_"):
		return 40
	if item_id == "vinegar_kvass":
		return 30
	if item_id == "forest_berries" or item_id == "forest_mushrooms" or item_id == "wild_herbs":
		return 35
	if item_id == "empty_bottle":
		return 20
	if item_id == CRATE_ID:
		return 10
	return 1


func _pick_inventory_item() -> String:
	var best := ""
	var best_priority := -1
	for key in WorldState.inventory:
		var item_id := String(key)
		if int(WorldState.inventory[key]) <= 0:
			continue
		if not is_loadable(item_id):
			continue
		var priority := _load_priority(item_id)
		if priority > best_priority:
			best_priority = priority
			best = item_id
	return best


func _take_from_inventory(item_id: String, qty: int) -> bool:
	var result: Dictionary = WorldState.apply_intent({
		"action": "consume_item", "item_id": item_id, "qty": qty,
	})
	return bool(result.get("ok", false))


## Есть ли у лавки цена на предмет и какая. 0 — не берёт.
## Цены берём из ShopUi — одна экономика на лавку и на пикап, без дублей.
func _unit_price(item_id: String) -> int:
	match item_id:
		"bottle_kvass_classic":
			return ShopUiScript.price_for(WorldState.batch_quality)
		"bottle_kvass_okroshka":
			return ShopUiScript.price_for_flavor("okroshka", WorldState.batch_quality)
		"bottle_kvass_berry":
			return ShopUiScript.price_with_quality_multiplier(
				int(ShopUiScript.BERRY_PRICE), WorldState.batch_quality)
		"bottle_kvass_herbal":
			return ShopUiScript.price_with_quality_multiplier(
				int(ShopUiScript.HERBAL_PRICE), WorldState.batch_quality)
		"vinegar_kvass":
			return int(ShopUiScript.VINEGAR_PRICE)
		_:
			return int(ShopCatalogScript.sell_price_of(item_id))


## id -> {qty, price}: что именно лавка заберёт из кузова.
func _sell_plan() -> Dictionary:
	var plan := {}
	for item_id in items:
		if plan.has(item_id):
			plan[item_id]["qty"] = int(plan[item_id]["qty"]) + 1
			continue
		var price := _unit_price(item_id)
		if price > 0:
			plan[item_id] = {"qty": 1, "price": price}
	return plan


func _remove_units(item_id: String, qty: int) -> void:
	var left := qty
	for index in range(items.size() - 1, -1, -1):
		if left <= 0:
			break
		if items[index] == item_id:
			items.remove_at(index)
			left -= 1


func _mark_first_sale() -> void:
	if bool(WorldState.quest_flags.get("first_sale_done", false)):
		return
	WorldState.quest_flags["first_sale_done"] = true
	Story.set_step(Story.STEP_STEPAN_REWARD)
	EventBus.notification.emit("Первая бутылка продана! Степан ждёт.")


func _counts() -> Dictionary:
	var counts := {}
	for item_id in items:
		counts[item_id] = int(counts.get(item_id, 0)) + 1
	return counts


func _item_name(item_id: String) -> String:
	var item: ItemData = Registry.get_item(item_id)
	if item != null and not item.display_name.is_empty():
		return item.display_name
	return item_id.replace("_", " ")


func _carry_of(player: Node) -> Node:
	if player == null or not is_instance_valid(player):
		return null
	var carry: Variant = player.get("carry")
	return carry as Node


# ---------------------------------------------------------------------------
# Визуал: кузов одним MultiMesh, груз вторым (+ Label3D-счётчик)
# ---------------------------------------------------------------------------

func _build_body() -> void:
	var parts: Array = [
		# [позиция, размер, цвет]
		[Vector3(0.0, 0.55, 0.0), Vector3(1.70, 0.30, 3.60), BODY_DARK],
		[Vector3(0.0, 0.72, 1.0), Vector3(1.72, 0.08, 1.95), WOOD],
		[Vector3(-0.86, 0.95, 1.0), Vector3(0.06, 0.46, 1.95), BODY],
		[Vector3(0.86, 0.95, 1.0), Vector3(0.06, 0.46, 1.95), BODY],
		[Vector3(0.0, 0.95, 1.97), Vector3(1.72, 0.46, 0.06), BODY],
		[Vector3(0.0, 0.95, 0.03), Vector3(1.72, 0.46, 0.06), BODY],
		[Vector3(0.0, 1.05, -0.55), Vector3(1.66, 0.85, 1.15), BODY],
		[Vector3(0.0, 1.50, -0.55), Vector3(1.60, 0.08, 1.10), BODY_DARK],
		[Vector3(0.0, 1.22, -1.13), Vector3(1.42, 0.42, 0.05), GLASS],
		[Vector3(-0.84, 1.22, -0.60), Vector3(0.05, 0.36, 0.70), GLASS],
		[Vector3(0.84, 1.22, -0.60), Vector3(0.05, 0.36, 0.70), GLASS],
		[Vector3(0.0, 1.22, -0.02), Vector3(1.30, 0.30, 0.05), GLASS],
		[Vector3(0.0, 0.90, -1.45), Vector3(1.60, 0.30, 0.85), BODY],
		[Vector3(0.0, 0.62, -1.98), Vector3(1.75, 0.18, 0.12), METAL],
		[Vector3(0.0, 0.60, 2.02), Vector3(1.75, 0.16, 0.10), METAL],
		[Vector3(-0.55, 0.92, -1.90), Vector3(0.24, 0.16, 0.05), LIGHT],
		[Vector3(0.55, 0.92, -1.90), Vector3(0.24, 0.16, 0.05), LIGHT],
		[Vector3(0.0, 0.80, -1.89), Vector3(0.80, 0.16, 0.04), BODY_DARK],
		[Vector3(-0.90, 0.38, -1.30), Vector3(0.24, 0.72, 0.72), WHEEL],
		[Vector3(0.90, 0.38, -1.30), Vector3(0.24, 0.72, 0.72), WHEEL],
		[Vector3(-0.90, 0.38, 1.25), Vector3(0.24, 0.72, 0.72), WHEEL],
		[Vector3(0.90, 0.38, 1.25), Vector3(0.24, 0.72, 0.72), WHEEL],
		[Vector3(-0.95, 1.30, -1.00), Vector3(0.07, 0.14, 0.14), BODY_DARK],
		[Vector3(0.95, 1.30, -1.00), Vector3(0.07, 0.14, 0.14), BODY_DARK],
	]
	var instance := _make_colored_multimesh(parts, "Body")
	add_child(instance)

	_counter = Label3D.new()
	_counter.name = "CargoCounter"
	_counter.font_size = 40
	_counter.pixel_size = 0.006
	_counter.outline_size = 6
	_counter.modulate = Color(0.98, 0.94, 0.80)
	_counter.position = Vector3(0.0, 0.98, 2.04)
	_counter.text = "КУЗОВ 0/%d" % MAX_ITEMS
	add_child(_counter)


func _build_cargo_layer() -> void:
	_cargo_multimesh = MultiMesh.new()
	_cargo_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_cargo_multimesh.use_colors = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_cargo_multimesh.mesh = box
	_cargo_multimesh.instance_count = 0

	_cargo_instance = MultiMeshInstance3D.new()
	_cargo_instance.name = "CargoVisual"
	_cargo_instance.multimesh = _cargo_multimesh
	_cargo_instance.material_override = _vertex_color_material()
	_cargo_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cargo_instance.custom_aabb = AABB(Vector3(-1.0, 0.6, 0.0), Vector3(2.0, 1.0, 2.2))
	add_child(_cargo_instance)


func _build_collider() -> void:
	var shape := BoxShape3D.new()
	# Коллайдер чуть выше борта: игроку не нужно целиться вниз, чтобы поймать
	# пикап лучом с высоты глаз, а машина всё равно остаётся препятствием.
	shape.size = Vector3(1.9, 2.0, 3.9)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 1.0, 0.0)
	add_child(collision)


## Пересобрать стопку груза и счётчик. Вызывается только при изменениях.
func _refresh_cargo() -> void:
	if _cargo_multimesh != null:
		var visible_count := mini(items.size(), MAX_VISUALS)
		_cargo_multimesh.instance_count = visible_count
		for index in visible_count:
			var slot := index % (CARGO_SLOT_XS.size() * CARGO_SLOT_ZS.size())
			var column := slot % CARGO_SLOT_XS.size()
			var row := floori(float(slot) / float(CARGO_SLOT_XS.size()))
			var offset := Vector3(CARGO_SLOT_XS[column], CARGO_Y, CARGO_SLOT_ZS[row])
			var scale := CARGO_SCALE
			if index >= MAX_VISUALS - 1 and items.size() > MAX_VISUALS:
				scale *= 1.15
			_cargo_multimesh.set_instance_transform(
				index, Transform3D(Basis.from_scale(scale), offset))
			_cargo_multimesh.set_instance_color(index, _cargo_color(items[index]))
	if _counter != null:
		_counter.text = "КУЗОВ %d/%d" % [items.size(), MAX_ITEMS]


func _cargo_color(item_id: String) -> Color:
	match item_id:
		"bottle_kvass_classic":
			return Color(0.32, 0.58, 0.32)
		"bottle_kvass_okroshka":
			return Color(0.80, 0.62, 0.24)
		"bottle_kvass_berry":
			return Color(0.56, 0.18, 0.30)
		"bottle_kvass_herbal":
			return Color(0.36, 0.52, 0.28)
		"vinegar_kvass":
			return Color(0.50, 0.30, 0.18)
		"empty_bottle":
			return Color(0.70, 0.76, 0.80)
		"forest_berries":
			return Color(0.68, 0.15, 0.22)
		"forest_mushrooms":
			return Color(0.56, 0.37, 0.20)
		"wild_herbs":
			return Color(0.42, 0.62, 0.32)
		_:
			return Color(0.74, 0.66, 0.46)


func _make_colored_multimesh(parts: Array, node_name: String) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	multimesh.mesh = box
	multimesh.instance_count = parts.size()
	for index in parts.size():
		var part: Array = parts[index]
		var position: Vector3 = part[0]
		var size: Vector3 = part[1]
		var color: Color = part[2]
		multimesh.set_instance_transform(
			index, Transform3D(Basis.from_scale(size), position))
		multimesh.set_instance_color(index, color)
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.material_override = _vertex_color_material()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


## Один материал на все блоки: цвет берётся из instance color MultiMesh.
func _vertex_color_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.85
	return material
