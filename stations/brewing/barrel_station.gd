class_name BarrelStation
extends StationInteractable
## Дубовая бочка — брожение (этап 4). 1 wort_bucket + 1 yeast -> 2 кваса.
##
## Недоброд — квас есть, но «молодой»; оптимум — как надо; перекисший —
## уксус (vinegar_kvass, продаётся «на переработку» за 40 ₽).
## Мини-игра — тот же бегунок, но медленный: пузырьки успевают «подумать».
##
## Сорта (Фаза 2): [R] переключает сорт партии (FlavorData.id из core/ids.gd).
## Окрошечный зреет без сахара и дольше — 19 игровых часов по рецепту
## `brew_okroshka`, поэтому даёт отдельный полуфабрикат
## `fermented_kvass_okroshka`, а не базовый `fermented_kvass`.
##
## Горячее сусло в бочку не льётся: закваска сварится (см. BoilerStation).

const WORT := "wort_bucket"
const YEAST := "yeast"
const FERMENTED := "fermented_kvass"
const FERMENTED_OKROSHKA := "fermented_kvass_okroshka"
const VINEGAR := "vinegar_kvass"
const OUTPUT_QTY := 2

## Выше этой температуры дрожжи «варятся» — та же граница, что у котла.
const PITCH_MAX_TEMP := 28.0
const AMBIENT_TEMP := 18.0

## Сорта партии. Совпадают с Ids.FLAVOR_CLASSIC_RYE / Ids.FLAVOR_OKROSHKA.
const SORT_CLASSIC := "classic_rye"
const SORT_OKROSHKA := "okroshka"
const SORT_NAMES := {
	SORT_CLASSIC: "классический ржаной",
	SORT_OKROSHKA: "окрошечный (без сахара, 19 ч)",
}

const FERMENT_NAMES := {
	"under": "недоброд",
	"optimal": "оптимум",
	"over": "перекисший",
}


func _ready() -> void:
	super._ready()
	# Дубовая бочка на козлах из KvassModels (основание на y = 0).
	add_child(KvassModels.build_barrel())


func get_prompt(player: Node) -> String:
	if is_wort_hot():
		return "[E] Сусло горячее: %.0f °C — остудите в котле" % wort_temp()
	if not has_input(player, WORT):
		return "[E] Нужно ведро сусла"
	if WorldState.get_item_count(YEAST) < 1:
		return "[E] Нужна закваска (дрожжи)"
	return super.get_prompt(player)


## [R] — выбрать сорт следующей партии (показываем тот, на который переключимся).
func get_alt_prompt(_player: Node) -> String:
	return "[R] Сорт: %s" % SORT_NAMES[_next_sort()]


func alt_interact(_player: Node) -> void:
	var sort := _next_sort()
	WorldState.batch_quality["sort"] = sort
	WorldState.apply_intent({
		"action": "set_station",
		"station_id": station_id,
		"data": {"payload": {"sort": sort}},
	})
	EventBus.notification.emit("Сорт партии: %s" % SORT_NAMES[sort])


func _build_minigame(player: Node) -> MinigameBase:
	if is_wort_hot():
		EventBus.notification.emit(
			"Сусло %.0f °C: дрожжи сварятся — остудите до 22–28 °C в котле" % wort_temp()
		)
		return null
	if not has_input(player, WORT):
		EventBus.notification.emit("Сначала сварите сусло")
		return null
	if WorldState.get_item_count(YEAST) < 1:
		EventBus.notification.emit("Нужна закваска")
		return null
	return TimingMinigame.new()


func _make_context(player: Node) -> Dictionary:
	var ctx := super._make_context(player)
	ctx["title"] = "Брожение в бочке"
	ctx["hint"] = "Слушай пузырьки: останови, когда бродяга на пике — перекисшее станет уксусом."
	ctx["button"] = "Закрыть бочку"
	ctx["speed"] = 0.42
	ctx["zones"] = [
		{
			"from": 0.0, "to": 0.34, "label": "Недоброд", "value": "under",
			"color": Color(0.55, 0.52, 0.30, 0.55),
			"marker_color": Color(0.88, 0.86, 0.52),
		},
		{
			"from": 0.34, "to": 0.72, "label": "Оптимум", "value": "optimal",
			"color": Color(0.32, 0.55, 0.30, 0.6),
			"marker_color": Color(0.72, 1.0, 0.62),
		},
		{
			"from": 0.72, "to": 1.0, "label": "Перекисает", "value": "over",
			"color": Color(0.65, 0.28, 0.34, 0.6),
			"marker_color": Color(1.0, 0.56, 0.60),
		},
	]
	return ctx


func _apply_minigame_result(result: Dictionary) -> void:
	ferment(String(result.get("value", "optimal")))


func ferment(quality: String) -> bool:
	if is_wort_hot():
		EventBus.notification.emit(
			"Сусло %.0f °C: дрожжи сварятся — остудите до 22–28 °C в котле" % wort_temp()
		)
		return false
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not has_input(player, WORT):
		EventBus.notification.emit("Сначала сварите сусло")
		return false
	if WorldState.get_item_count(YEAST) < 1:
		EventBus.notification.emit("Нужна закваска")
		return false
	if not take_input(player, WORT):
		return false
	if not consume_item(YEAST, 1):
		return false

	var mode := quality if FERMENT_NAMES.has(quality) else "optimal"
	var sort := current_sort()
	var item := VINEGAR if mode == "over" else _batch_item_for(sort)
	WorldState.batch_quality["ferment"] = mode
	# Партия ушла в бочку: котёл снова холодный, сорт — на следующую партию.
	# Какой сорт разливать, помнит розлив (bottle_sort), а не выбор у бочки.
	WorldState.batch_quality.erase("wort_temp")
	WorldState.batch_quality["bottle_sort"] = sort
	WorldState.batch_quality["sort"] = SORT_CLASSIC
	WorldState.apply_intent({
		"action": "set_station",
		"station_id": station_id,
		"data": {"state": "done", "payload": {"ferment": mode, "sort": sort}},
	})
	WorldState.apply_intent({"action": "add_item", "item_id": item, "qty": OUTPUT_QTY})
	EventBus.notification.emit(
		"Брожение (%s): %s (+%d)" % [SORT_NAMES[sort], FERMENT_NAMES[mode], OUTPUT_QTY]
	)
	return true


# ---------------------------------------------------------------------------
# Сорта и температура
# ---------------------------------------------------------------------------

## Выбранный сорт партии; неизвестное значение — классика.
func current_sort() -> String:
	var sort := String(WorldState.batch_quality.get("sort", SORT_CLASSIC))
	return sort if SORT_NAMES.has(sort) else SORT_CLASSIC


func wort_temp() -> float:
	return float(WorldState.batch_quality.get("wort_temp", AMBIENT_TEMP))


func is_wort_hot() -> bool:
	return wort_temp() > PITCH_MAX_TEMP


func _next_sort() -> String:
	return SORT_OKROSHKA if current_sort() == SORT_CLASSIC else SORT_CLASSIC


func _batch_item_for(sort: String) -> String:
	return FERMENTED_OKROSHKA if sort == SORT_OKROSHKA else FERMENTED
