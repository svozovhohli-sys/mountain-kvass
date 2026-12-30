extends Node
## Единственный авторитет состояния мира (autoload `WorldState`).
## Визуальные узлы ничего не хранят сами: они читают состояние и слушают EventBus.
## Любая мутация идёт через apply_intent() — в Фазе 4 этот же вызов станет RPC к хосту.

const DEFAULT_DEBT: int = 1_000_000
const DEFAULT_TIME_OF_DAY: float = 0.30
const LOCK_TIMEOUT_MSEC: int = 60_000
const LOCK_NONE: int = -1

## Финальные ветки (см. DESIGN.md §2.5). ending_flag живёт в сейве.
const ENDING_NONE := ""
const ENDING_CREDITOR := "creditor"
const ENDING_CELEBRITY := "celebrity"
const ENDING_SCHOOL := "school"
const ENDING_IDS: Array[String] = [ENDING_CREDITOR, ENDING_CELEBRITY, ENDING_SCHOOL]

const PLOT_IDS: Array[String] = [
	"plot_01", "plot_02", "plot_03", "plot_04", "plot_05", "plot_06",
]
const PLOT_DEFAULTS := {
	"crop": "",
	"growth": 0.0,
	"watered": false,
	"quality": 1.0,
}
## Стартового инвентаря больше нет. Ведро воды игрок набирает сам — из колодца
## во дворе или из ручья за огородом, — а стартовые предметы Дед Степан теперь
## раскладывает физически во дворе (см. StepanNpc._spawn_starter_props()).
## Словарь inventory и его интенты остаются только ради совместимости с ещё не
## переведёнными на физический мир станками и старыми сейвами (уйдут на Шаге Б/В).
const STARTER_INVENTORY := {}
const STATION_DEFAULTS := {
	"tier": 0,
	"state": "idle",
	"progress": 0.0,
	"locked_by": -1,
	"lock_time": 0,
	"payload": {},
}

var money: int = 0
var debt: int = DEFAULT_DEBT
var day: int = 1
var time_of_day: float = DEFAULT_TIME_OF_DAY
var ending_flag: String = ""

## plot_id -> {crop, growth, watered, quality}
var plots: Dictionary = {}
## station_id -> {tier, state, progress, locked_by, lock_time, payload}
var stations: Dictionary = {}
## item_id -> qty
var inventory: Dictionary = {}
## container_id -> {item_id: qty}
var containers: Dictionary = {}
## Заказы долины (ValleyContracts): массив словарей, у каждого есть `id`.
## Массив, а не словарь, — ровно та форма, в которой заказы уезжают в JSON-сейв.
var contracts: Array = []
## Экспортные заказы города (ExportOrders): та же форма массива словарей с `id`.
var export_orders: Array = []
## Журнал событий игры (Journal, Enter): [{kind, text, day, time}], всё подряд.
## Ограничен JOURNAL_LIMIT последними записями; уезжает в сейв.
const JOURNAL_LIMIT := 400
var journal: Array = []
var blueprints_known: Array[String] = []
var machines_built: Array[String] = []
var radio: Dictionary = {"on": false, "track_index": 0}
var quest_step: String = "talk_stepan_intro"
var quest_flags: Dictionary = {}
var active_label_id: String = ""
## label_id -> user:// путь к PNG
var labels: Dictionary = {}
## Качество последней партии (используется расчётом цены и мини-играми).
## "sort" — FlavorData.id выбранного сорта (см. core/ids.gd), "wort_temp" —
## температура сусла в °C, пока партия остывает в котле.
var batch_quality: Dictionary = {
	"grain": 1.0, "roast": "medium", "ferment": "optimal", "sort": "classic_rye",
}


func _ready() -> void:
	reset_new_game()


func reset_new_game() -> void:
	money = 0
	debt = DEFAULT_DEBT
	day = 1
	time_of_day = DEFAULT_TIME_OF_DAY
	ending_flag = ""

	plots.clear()
	for plot_id in PLOT_IDS:
		plots[plot_id] = PLOT_DEFAULTS.duplicate()

	stations.clear()
	inventory.clear()
	for item_id in STARTER_INVENTORY:
		inventory[String(item_id)] = int(STARTER_INVENTORY[item_id])
	containers.clear()
	contracts.clear()
	export_orders.clear()
	journal.clear()
	blueprints_known = []
	machines_built = []
	radio = {"on": false, "track_index": 0}
	quest_step = "talk_stepan_intro"
	quest_flags = {}
	active_label_id = ""
	labels.clear()
	batch_quality = {
		"grain": 1.0, "roast": "medium", "ferment": "optimal", "sort": "classic_rye",
	}


# ---------------------------------------------------------------------------
# Единый слой мутаций
# ---------------------------------------------------------------------------

func apply_intent(intent: Dictionary) -> Dictionary:
	var action := String(intent.get("action", intent.get("type", "")))
	var result: Dictionary
	match action:
		"add_money":
			result = _intent_add_money(intent)
		"pay_debt":
			result = _intent_pay_debt(intent)
		"add_item":
			result = _intent_add_item(intent)
		"consume_item":
			result = _intent_consume_item(intent)
		"set_plot":
			result = _intent_set_plot(intent)
		"set_station":
			result = _intent_set_station(intent)
		"toggle_radio":
			result = _intent_toggle_radio(intent)
		"next_radio_track":
			result = _intent_next_radio_track(intent)
		"unlock_blueprint":
			result = _intent_unlock_blueprint(intent)
		"craft_machine":
			result = _intent_craft_machine(intent)
		"advance_day":
			result = _intent_advance_day(intent)
		"spend_time":
			result = _intent_spend_time(intent)
		"set_quest_step":
			result = _intent_set_quest_step(intent)
		"set_ending":
			result = _intent_set_ending(intent)
		"register_label":
			result = _intent_register_label(intent)
		"put_in_container":
			result = _intent_put_in_container(intent)
		"take_from_container":
			result = _intent_take_from_container(intent)
		_:
			result = _fail("unknown_action", action)

	result["action"] = action
	if bool(result.get("ok", false)):
		EventBus.state_changed.emit(action)
	elif action.is_empty() or result.get("error", "") == "unknown_action":
		# Ожидаемые отказы (не хватает предметов, станок занят) не шумят в консоль.
		push_warning("WorldState: неизвестный intent '%s'" % action)
	return result


func _intent_add_money(intent: Dictionary) -> Dictionary:
	var amount := int(intent.get("amount", 0))
	if amount == 0:
		return _fail("invalid_amount")
	# Баланс не уходит в минус: трата больше наличных обнуляет кошелёк, а не
	# уводит его в долг по недосмотру. Реальный долг живёт только в `debt`.
	var before := money
	money = maxi(0, money + amount)
	var delta := money - before
	EventBus.money_changed.emit(money, debt)
	return {"ok": true, "money": money, "debt": debt, "delta": delta}


func _intent_pay_debt(intent: Dictionary) -> Dictionary:
	var requested := int(intent.get("amount", 0))
	if requested <= 0:
		return _fail("invalid_amount")
	var payable := mini(requested, mini(money, debt))
	if payable <= 0:
		return _fail("nothing_to_pay")
	money -= payable
	debt -= payable
	EventBus.money_changed.emit(money, debt)
	return {"ok": true, "paid": payable, "money": money, "debt": debt}


func _intent_add_item(intent: Dictionary) -> Dictionary:
	var item_id := String(intent.get("item_id", ""))
	var qty := int(intent.get("qty", 1))
	if not Ids.is_valid_id(item_id) or qty <= 0:
		return _fail("invalid_item")
	var container_id := String(intent.get("container_id", ""))
	var bag: Variant = _bag(container_id, true)
	if bag == null:
		return _fail("unknown_container")
	bag[item_id] = int(bag.get(item_id, 0)) + qty
	EventBus.inventory_changed.emit()
	return {"ok": true, "item_id": item_id, "qty": int(bag[item_id]), "container_id": container_id}


func _intent_consume_item(intent: Dictionary) -> Dictionary:
	var item_id := String(intent.get("item_id", ""))
	var qty := int(intent.get("qty", 1))
	if not Ids.is_valid_id(item_id) or qty <= 0:
		return _fail("invalid_item")
	var container_id := String(intent.get("container_id", ""))
	var bag: Variant = _bag(container_id, false)
	if bag == null:
		return _fail("unknown_container")
	var have := int(bag.get(item_id, 0))
	if have < qty:
		return _fail("not_enough")
	var left := have - qty
	if left > 0:
		bag[item_id] = left
	else:
		bag.erase(item_id)
	EventBus.inventory_changed.emit()
	return {"ok": true, "item_id": item_id, "qty": left, "container_id": container_id}


func _intent_set_plot(intent: Dictionary) -> Dictionary:
	var plot_id := String(intent.get("plot_id", ""))
	var data: Variant = intent.get("data", {})
	if not Ids.is_valid_id(plot_id) or not (data is Dictionary):
		return _fail("invalid_plot")
	var plot: Dictionary = plots.get(plot_id, PLOT_DEFAULTS.duplicate())
	for key in ["crop", "growth", "watered", "quality"]:
		if data.has(key):
			plot[key] = data[key]
	plot["crop"] = String(plot.get("crop", ""))
	plot["growth"] = clampf(float(plot.get("growth", 0.0)), 0.0, 1.0)
	plot["watered"] = bool(plot.get("watered", false))
	plot["quality"] = clampf(float(plot.get("quality", 1.0)), 0.0, 1.0)
	plots[plot_id] = plot
	EventBus.plot_changed.emit(plot_id)
	return {"ok": true, "plot_id": plot_id, "plot": plot.duplicate()}


func _intent_set_station(intent: Dictionary) -> Dictionary:
	var station_id := String(intent.get("station_id", ""))
	var data: Variant = intent.get("data", intent.get("payload", {}))
	if not Ids.is_valid_id(station_id) or not (data is Dictionary):
		return _fail("invalid_station")
	var station := _ensure_station(station_id)
	for key in ["tier", "state", "progress", "locked_by", "lock_time"]:
		if data.has(key):
			station[key] = data[key]
	if data.has("payload") and data["payload"] is Dictionary:
		var payload: Dictionary = station["payload"]
		for key in data["payload"]:
			payload[key] = data["payload"][key]
	station["progress"] = clampf(float(station.get("progress", 0.0)), 0.0, 1.0)
	EventBus.station_changed.emit(station_id)
	return {"ok": true, "station_id": station_id, "station": station.duplicate(true)}


func _intent_toggle_radio(_intent: Dictionary) -> Dictionary:
	radio["on"] = not bool(radio.get("on", false))
	EventBus.radio_changed.emit(bool(radio["on"]), int(radio.get("track_index", 0)))
	return {"ok": true, "radio": radio.duplicate()}


func _intent_next_radio_track(intent: Dictionary) -> Dictionary:
	var track_count := maxi(1, int(intent.get("track_count", 3)))
	var current := int(radio.get("track_index", 0))
	radio["track_index"] = (current + 1) % track_count
	EventBus.radio_changed.emit(bool(radio.get("on", false)), int(radio["track_index"]))
	return {"ok": true, "radio": radio.duplicate()}


func _intent_unlock_blueprint(intent: Dictionary) -> Dictionary:
	var machine_id := String(intent.get("machine_id", ""))
	if not Ids.is_valid_id(machine_id):
		return _fail("invalid_machine")
	var already := blueprints_known.has(machine_id)
	if not already:
		blueprints_known.append(machine_id)
		EventBus.blueprint_unlocked.emit(machine_id)
	return {"ok": true, "machine_id": machine_id, "already_known": already}


func _intent_craft_machine(intent: Dictionary) -> Dictionary:
	var machine_id := String(intent.get("machine_id", ""))
	if not Ids.is_valid_id(machine_id):
		return _fail("invalid_machine")
	var already := machines_built.has(machine_id)
	if not already:
		machines_built.append(machine_id)
		EventBus.machine_crafted.emit(machine_id)
	return {"ok": true, "machine_id": machine_id, "already_built": already}


func _intent_advance_day(intent: Dictionary) -> Dictionary:
	var days := maxi(1, int(intent.get("days", 1)))
	day += days
	time_of_day = clampf(float(intent.get("time_of_day", DEFAULT_TIME_OF_DAY)), 0.0, 1.0)
	# Сначала сигнал, потом сброс полива: грядка в обработчике day_changed должна
	# ещё видеть watered=true и получить «политый» прирост за день, а не «сухой».
	EventBus.day_changed.emit(day, time_of_day)
	dry_plots()
	return {"ok": true, "day": day, "time_of_day": time_of_day}


## Новый день — полив нужно обновлять заново. Вызывать ТОЛЬКО после
## EventBus.day_changed: все три пути перелистывания суток (сон, естественная
## полночь в Valley, трата времени) сбрасывают полив одинаково.
func dry_plots() -> void:
	for plot_id in plots:
		if bool(plots[plot_id].get("watered", false)):
			plots[plot_id]["watered"] = false
			EventBus.plot_changed.emit(plot_id)


## Сдвинуть часы вперёд на минуты, не перескакивая через день целиком. Так
## время тратят дела в мире (рейс пикапа): сутки идут дальше, а полночь сама
## перелистывает календарь. Отрицательное/нулевое время — отказ.
func _intent_spend_time(intent: Dictionary) -> Dictionary:
	var minutes := float(intent.get("minutes", 0.0))
	if minutes <= 0.0:
		return _fail("invalid_time")
	var total := time_of_day + minutes / 1440.0
	var days := floori(total)
	time_of_day = total - float(days)
	if days > 0:
		day += days
		EventBus.day_changed.emit(day, time_of_day)
		dry_plots()
	return {"ok": true, "minutes": minutes, "day": day, "time_of_day": time_of_day}


func _intent_set_quest_step(intent: Dictionary) -> Dictionary:
	var step_id := String(intent.get("step_id", ""))
	if not Ids.is_valid_id(step_id):
		return _fail("invalid_step")
	var text := String(intent.get("text", ""))
	quest_step = step_id
	EventBus.quest_updated.emit(step_id, text)
	return {"ok": true, "step_id": step_id}


func _intent_set_ending(intent: Dictionary) -> Dictionary:
	var ending_id := String(intent.get("ending_id", ""))
	if ending_id != ENDING_NONE and not ENDING_IDS.has(ending_id):
		return _fail("invalid_ending")
	ending_flag = ending_id
	return {"ok": true, "ending_id": ending_id}


func _intent_register_label(intent: Dictionary) -> Dictionary:
	var label_id := String(intent.get("label_id", ""))
	if not Ids.is_valid_id(label_id):
		return _fail("invalid_label")
	var path := String(intent.get("path", ""))
	if path.is_empty():
		path = "user://labels/%s.png" % label_id
	labels[label_id] = path
	active_label_id = label_id
	return {"ok": true, "label_id": label_id, "path": path}


func _intent_put_in_container(intent: Dictionary) -> Dictionary:
	var container_id := String(intent.get("container_id", ""))
	if not Ids.is_valid_id(container_id):
		return _fail("invalid_container")
	var merged := intent.duplicate()
	merged["container_id"] = container_id
	return _intent_add_item(merged)


func _intent_take_from_container(intent: Dictionary) -> Dictionary:
	var container_id := String(intent.get("container_id", ""))
	if not Ids.is_valid_id(container_id):
		return _fail("invalid_container")
	var merged := intent.duplicate()
	merged["container_id"] = container_id
	return _intent_consume_item(merged)


func _fail(error: String, action: String = "") -> Dictionary:
	var result := {"ok": false, "error": error}
	if not action.is_empty():
		result["action"] = action
	return result


# ---------------------------------------------------------------------------
# Lock / claim
# ---------------------------------------------------------------------------

## true — станок свободен, наш, или старый лок протух (60 с) и мы его забираем.
func try_claim(station_id: String, requester_id: int = 0) -> bool:
	if not Ids.is_valid_id(station_id):
		push_warning("WorldState.try_claim: некорректный station_id '%s'" % station_id)
		return false
	var station := _ensure_station(station_id)
	var holder := int(station.get("locked_by", LOCK_NONE))
	var now := Time.get_ticks_msec()
	if holder != LOCK_NONE and holder != requester_id:
		var locked_at := int(station.get("lock_time", 0))
		if now - locked_at < LOCK_TIMEOUT_MSEC:
			return false
	station["locked_by"] = requester_id
	station["lock_time"] = now
	EventBus.station_changed.emit(station_id)
	return true


func release(station_id: String, requester_id: int = 0) -> void:
	if not stations.has(station_id):
		return
	var station: Dictionary = stations[station_id]
	var holder := int(station.get("locked_by", LOCK_NONE))
	if holder == LOCK_NONE or holder != requester_id:
		return
	station["locked_by"] = LOCK_NONE
	station["lock_time"] = 0
	EventBus.station_changed.emit(station_id)


func is_station_locked(station_id: String) -> bool:
	if not stations.has(station_id):
		return false
	var station: Dictionary = stations[station_id]
	var holder := int(station.get("locked_by", LOCK_NONE))
	if holder == LOCK_NONE:
		return false
	return Time.get_ticks_msec() - int(station.get("lock_time", 0)) < LOCK_TIMEOUT_MSEC


# ---------------------------------------------------------------------------
# Чтение (без мутаций)
# ---------------------------------------------------------------------------

func get_item_count(item_id: String, container_id: String = "") -> int:
	var bag: Variant = _bag(container_id, false)
	if bag == null:
		return 0
	return int(bag.get(item_id, 0))


func has_items(requirements: Dictionary, container_id: String = "") -> bool:
	for item_id in requirements:
		if get_item_count(String(item_id), container_id) < int(requirements[item_id]):
			return false
	return true


func get_plot(plot_id: String) -> Dictionary:
	if plots.has(plot_id):
		return plots[plot_id].duplicate()
	return {}


func get_station(station_id: String) -> Dictionary:
	if stations.has(station_id):
		return stations[station_id].duplicate(true)
	return {}


## Сколько уже выплачено (0..DEFAULT_DEBT). Сюжет считает по нему пороги писем.
func debt_paid() -> int:
	return clampi(DEFAULT_DEBT - debt, 0, DEFAULT_DEBT)


func is_debt_paid() -> bool:
	return debt <= 0


## Свободная игра после финала: долг закрыт, история закончена, хозяйство живёт.
func is_freeplay() -> bool:
	return bool(quest_flags.get("freeplay", false))


func _ensure_station(station_id: String) -> Dictionary:
	if not stations.has(station_id):
		var fresh: Dictionary = STATION_DEFAULTS.duplicate()
		fresh["payload"] = {}
		stations[station_id] = fresh
	return stations[station_id]


## Ссылка на словарь-кошелёк: инвентарь или контейнер. null, если контейнера нет и create=false.
func _bag(container_id: String, create: bool) -> Variant:
	if container_id.is_empty():
		return inventory
	if containers.has(container_id):
		return containers[container_id]
	if not create:
		return null
	containers[container_id] = {}
	return containers[container_id]


# ---------------------------------------------------------------------------
# Сериализация
# ---------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var plot_list: Array = []
	for plot_id in plots:
		var entry: Dictionary = plots[plot_id].duplicate()
		entry["id"] = plot_id
		plot_list.append(entry)

	var station_list: Array = []
	for station_id in stations:
		var station_entry: Dictionary = stations[station_id].duplicate(true)
		station_entry["id"] = station_id
		station_list.append(station_entry)

	var contract_list: Array = contracts.duplicate(true)

	var label_list: Array = []
	for label_id in labels:
		label_list.append({"id": label_id, "png": labels[label_id]})

	return {
		"world": {
			"money": money,
			"debt": debt,
			"day": day,
			"time_of_day": time_of_day,
			"ending_flag": ending_flag,
			"quest_step": quest_step,
			"active_label_id": active_label_id,
			"radio": radio.duplicate(),
			"batch_quality": batch_quality.duplicate(true),
		},
		"plots": plot_list,
		"stations": station_list,
		"inventory": inventory.duplicate(),
		"containers": containers.duplicate(true),
		"contracts": contract_list,
		"export_orders": export_orders.duplicate(true),
		"journal": journal.duplicate(true),
		"blueprints_known": blueprints_known.duplicate(),
		"machines_built": machines_built.duplicate(),
		"quest_flags": quest_flags.duplicate(true),
		"labels": label_list,
	}


func from_dict(data: Dictionary) -> bool:
	if not (data.has("world") or data.has("inventory")):
		push_error("WorldState.from_dict: в данных нет секции world")
		return false

	reset_new_game()

	var world: Variant = data.get("world", {})
	if world is Dictionary:
		money = int(world.get("money", money))
		debt = int(world.get("debt", debt))
		day = int(world.get("day", day))
		time_of_day = clampf(float(world.get("time_of_day", time_of_day)), 0.0, 1.0)
		ending_flag = String(world.get("ending_flag", ending_flag))
		quest_step = String(world.get("quest_step", quest_step))
		active_label_id = String(world.get("active_label_id", active_label_id))
		if world.get("radio") is Dictionary:
			radio = _merge_dict(radio, world["radio"])
		if world.get("batch_quality") is Dictionary:
			batch_quality = _merge_dict(batch_quality, world["batch_quality"])

	_read_plots(data.get("plots", null))
	_read_stations(data.get("stations", null))

	if data.get("inventory") is Dictionary:
		inventory = _sanitize_qty_dict(data["inventory"])
	if data.get("containers") is Dictionary:
		containers = {}
		for container_id in data["containers"]:
			if data["containers"][container_id] is Dictionary:
				containers[String(container_id)] = _sanitize_qty_dict(data["containers"][container_id])

	contracts = []
	var contracts_data: Variant = data.get("contracts", null)
	if contracts_data is Array:
		for entry in contracts_data:
			if entry is Dictionary and entry.has("id"):
				contracts.append((entry as Dictionary).duplicate(true))
	elif contracts_data is Dictionary:
		# Старые сейвы: словарь contract_id -> payload. Приводим к массиву с id.
		for contract_id in contracts_data:
			if contracts_data[contract_id] is Dictionary:
				var payload: Dictionary = (contracts_data[contract_id] as Dictionary).duplicate(true)
				payload["id"] = String(contract_id)
				contracts.append(payload)

	export_orders = []
	var export_data: Variant = data.get("export_orders", null)
	if export_data is Array:
		for entry in export_data:
			if entry is Dictionary and entry.has("id"):
				export_orders.append((entry as Dictionary).duplicate(true))

	journal = []
	var journal_data: Variant = data.get("journal", null)
	if journal_data is Array:
		for entry in journal_data:
			if entry is Dictionary and entry.has("text"):
				journal.append((entry as Dictionary).duplicate(true))
		while journal.size() > JOURNAL_LIMIT:
			journal.pop_front()

	blueprints_known = _to_string_array(data.get("blueprints_known", []))
	machines_built = _to_string_array(data.get("machines_built", []))
	if data.get("quest_flags") is Dictionary:
		quest_flags = data["quest_flags"].duplicate(true)

	labels = {}
	var labels_data: Variant = data.get("labels", null)
	if labels_data is Array:
		for entry in labels_data:
			if entry is Dictionary and entry.has("id"):
				var label_id := String(entry["id"])
				var png := String(entry.get("png", "user://labels/%s.png" % label_id))
				labels[label_id] = png
	elif labels_data is Dictionary:
		labels = labels_data.duplicate()

	return true


func _read_plots(plots_data: Variant) -> void:
	if plots_data is Array:
		for entry in plots_data:
			if not (entry is Dictionary) or not entry.has("id"):
				continue
			var plot_id := String(entry["id"])
			var payload: Dictionary = entry.duplicate()
			payload.erase("id")
			plots[plot_id] = _plot_from(payload)
	elif plots_data is Dictionary:
		for plot_id in plots_data:
			if plots_data[plot_id] is Dictionary:
				plots[String(plot_id)] = _plot_from(plots_data[plot_id])


func _plot_from(payload: Dictionary) -> Dictionary:
	var plot: Dictionary = PLOT_DEFAULTS.duplicate()
	for key in ["crop", "growth", "watered", "quality"]:
		if payload.has(key):
			plot[key] = payload[key]
	plot["crop"] = String(plot.get("crop", ""))
	plot["growth"] = clampf(float(plot.get("growth", 0.0)), 0.0, 1.0)
	plot["watered"] = bool(plot.get("watered", false))
	plot["quality"] = clampf(float(plot.get("quality", 1.0)), 0.0, 1.0)
	return plot


func _read_stations(stations_data: Variant) -> void:
	if stations_data is Array:
		for entry in stations_data:
			if not (entry is Dictionary) or not entry.has("id"):
				continue
			var station_id := String(entry["id"])
			var payload: Dictionary = entry.duplicate(true)
			payload.erase("id")
			stations[station_id] = _station_from(payload)
	elif stations_data is Dictionary:
		for station_id in stations_data:
			if stations_data[station_id] is Dictionary:
				stations[String(station_id)] = _station_from(stations_data[station_id])


func _station_from(payload: Dictionary) -> Dictionary:
	var fresh: Dictionary = STATION_DEFAULTS.duplicate()
	fresh["payload"] = {}
	for key in ["tier", "state", "progress", "locked_by", "lock_time"]:
		if payload.has(key):
			fresh[key] = payload[key]
	if payload.get("payload") is Dictionary:
		fresh["payload"] = payload["payload"].duplicate(true)
	fresh["progress"] = clampf(float(fresh.get("progress", 0.0)), 0.0, 1.0)
	return fresh


func _sanitize_qty_dict(raw: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key in raw:
		var qty := int(raw[key])
		if qty > 0:
			out[String(key)] = qty
	return out


func _to_string_array(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for value in raw:
			var text := String(value)
			if not text.is_empty() and not out.has(text):
				out.append(text)
	return out


func _merge_dict(base: Dictionary, patch: Dictionary) -> Dictionary:
	var out: Dictionary = base.duplicate(true)
	for key in patch:
		out[key] = patch[key]
	return out
