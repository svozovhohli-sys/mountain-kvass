class_name BarrelStation
extends StationInteractable
## Дубовая бочка — брожение (этап 4). 1 wort_bucket + 1 yeast -> 6 кваса
## (полный ящик: на розливе из партии выходит 6 бутылок).
##
## Недоброд — квас есть, но «молодой»; оптимум — как надо; перекисший —
## уксус (vinegar_kvass, продаётся «на переработку» за 40 ₽).
## Мини-игра «Брожение» (ui/minigames/fermenting_minigame.gd): 3D-процесс у
## бочки — сбивай пену и стравливай газ в зелёной зоне, пока брожение не дойдёт
## до 100%. Перелив — уксус (value "over"), недоброд — молодой квас ("under").
## Взрыв 3D-процесса (таймер вдали / качество <20% вдали) ломает бочку: ремонт
## 1 доска + 1 верёвка (BREAKDOWN_COST), сырьё сгорает; таймаут у бочки —
## продукт качества 0, бочка цела.
##
## Сорта (Фаза 2): [R] переключает сорт партии (FlavorData.id из core/ids.gd).
## Окрошечный зреет без сахара и дольше — 19 игровых часов по рецепту
## `brew_okroshka`, поэтому даёт отдельный полуфабрикат
## `fermented_kvass_okroshka`, а не базовый `fermented_kvass`.
##
## Добавка сусла (boiler_station пишет её в batch_quality["additive"]: "berry" /
## "herbal") на брожении не теряется: бочка складывает её в
## batch_quality["bottle_additive"] — по этому ключу розлив выбирает сорт бутылки
## (bottle_kvass_berry / bottle_kvass_herbal). После закладки партии "additive"
## стирается, чтобы не «окрасить» следующую классическую варку.
##
## Горячее сусло в бочку не льётся: закваска сварится (см. BoilerStation).

const FermentingScript := preload("res://ui/minigames/fermenting_minigame.gd")
const SmokyHoneyScript := preload("res://ui/minigames/smoky_honey_minigame.gd")
const HutorScript := preload("res://core/hutor.gd")

const WORT := "wort_bucket"
const YEAST := "yeast"
const FERMENTED := "fermented_kvass"
const FERMENTED_OKROSHKA := "fermented_kvass_okroshka"
const VINEGAR := "vinegar_kvass"
## Одна партия — полный ящик: 6 порций кваса на розлив (6 бутылок).
const OUTPUT_QTY := 6

## Выше этой температуры дрожжи «варятся» — та же граница, что у котла.
const PITCH_MAX_TEMP := 28.0
const AMBIENT_TEMP := 18.0

## Сорта партии: id берём из Ids (core/ids.gd), чтобы строки не расползались.
const SORT_CLASSIC := Ids.FLAVOR_CLASSIC_RYE
const SORT_OKROSHKA := Ids.FLAVOR_OKROSHKA
const SORT_LEGEND := "legend"
const SORT_SMOKED := "smoked"
const SORT_HONEY := "honey"
const SORT_GINGER := "ginger"
const SORT_NAMES := {
	SORT_CLASSIC: "классический ржаной",
	SORT_OKROSHKA: "окрошечный (без сахара, 19 ч)",
	SORT_LEGEND: "«Легенда долины» (идеальное качество)",
	SORT_SMOKED: "копчёный (с копчёным солодом)",
	SORT_HONEY: "медовый (с мёдом)",
	SORT_GINGER: "имбирный (с имбирём)",
}
## Морс/основа настоя: сорт добавки → предмет, дающий +1 бутылку партии.
const JUICE_ITEM := {"berry": "berry_juice", "herbal": "herb_juice"}

const FERMENT_NAMES := {
	"under": "недоброд",
	"optimal": "оптимум",
	"over": "перекисший",
}

## Сорта добавок сусла (ключ "additive" от котла) и их человеческие имена для тоста.
const ADDITIVE_BERRY := "berry"
const ADDITIVE_HERBAL := "herbal"
const ADDITIVE_NAMES := {
	ADDITIVE_BERRY: "ягодная",
	ADDITIVE_HERBAL: "травяная",
}

## Дымок для сот (пасека): [Shift+E] вместо брожения. Мягкий бонус — только
## WorldState.batch_quality["smoke"]; партию и цену он не меняет.
const SMOKE_KEY := "smoke"

## Поломка бочки из-за взрыва 3D-процесса (не шторм): чинится 1 доской и
## 1 верёвкой. Хранится в payload станка рядом с broken.
const BREAKDOWN_COST := {"boards": 1, "rope": 1}
const BREAKDOWN_REASON := "burnout"

var _smoky_session := false


func _ready() -> void:
	super._ready()
	# Дубовая бочка на козлах из KvassModels (основание на y = 0).
	add_child(KvassModels.build_barrel())
	EventBus.game_loaded.connect(_refresh_broken_visual)
	EventBus.station_changed.connect(_on_station_changed)
	_refresh_broken_visual()


func get_prompt(_player: Node) -> String:
	if _minigame is Minigame3DBase and _minigame.is_open():
		return (_minigame as Minigame3DBase).prompt_text()
	if is_broken():
		return repair_prompt()
	if is_wort_hot():
		return "[E] Сусло горячее: %.0f °C — остудите в котле" % wort_temp()
	if not has_input(WORT):
		return "[E] Нужно ведро сусла"
	if not has_input(YEAST):
		return "[E] Нужна закваска (дрожжи)"
	var ingredient := _sort_ingredient()
	if not ingredient.is_empty():
		if not has_input(ingredient):
			return "[E] Нужен ингредиент для сорта: %s" % StoryQuestsScript.item_name(ingredient)
		return "[E] Заложить партию: %d порций кваса (нужен %s)   [Shift+E] дымок для сот" % [
			output_qty(), StoryQuestsScript.item_name(ingredient).to_lower()]
	return "[E] Заложить партию: %d порций кваса   [Shift+E] дымок для сот" % output_qty()


## Бочка сломана именно взрывом 3D-процесса (ремонт: доска + верёвка).
func is_burnout_broken() -> bool:
	if not is_broken() or not Ids.is_valid_id(station_id):
		return false
	var payload: Variant = WorldState.get_station(station_id).get("payload", {})
	return payload is Dictionary and String((payload as Dictionary).get("broken_reason", "")) == BREAKDOWN_REASON


func repair_cost_text() -> String:
	if is_burnout_broken():
		return "1 доска, 1 верёвка"
	return super.repair_cost_text()


func repair_prompt() -> String:
	if is_burnout_broken():
		var missing := StoryQuestsScript.missing_text(_item_tree(), _item_origin(), BREAKDOWN_COST)
		if missing.is_empty():
			return "[E] Починить бочку — 1 доска, 1 верёвка"
		return "[E] Починить бочку (нужно: %s)" % missing
	return super.repair_prompt()


func repair_broken() -> bool:
	if is_burnout_broken():
		if not StoryQuestsScript.consume_items(_item_tree(), _item_origin(), BREAKDOWN_COST):
			EventBus.notification.emit("Для починки бочки не хватает: %s" % StoryQuestsScript.missing_text(
				_item_tree(), _item_origin(), BREAKDOWN_COST))
			return false
		WorldState.apply_intent({
			"action": "set_station",
			"station_id": station_id,
			"data": {"payload": {"broken": false, "broken_reason": ""}},
		})
		EventBus.notification.emit("Бочка починена.")
		StoryQuestsScript.check_storm_done()
		return true
	return super.repair_broken()


## Процесс сорван взрывом: сырьё (сусло и закваска) сгорает, бочка ломается до
## ремонта 1 доской и 1 верёвкой.
func _on_process_broken(_info: Dictionary) -> void:
	var burned_wort := count_input(WORT)
	if burned_wort > 0:
		take_input(WORT, burned_wort)
	var burned_yeast := count_input(YEAST)
	if burned_yeast > 0:
		take_input(YEAST, burned_yeast)
	WorldState.apply_intent({
		"action": "set_station",
		"station_id": station_id,
		"data": {"payload": {"broken": true, "broken_reason": BREAKDOWN_REASON}},
	})
	EventBus.notification.emit("Бочка сломалась! Починить: 1 доска, 1 верёвка")


func _on_station_changed(id: String) -> void:
	if id == station_id:
		_refresh_broken_visual()


func _refresh_broken_visual() -> void:
	Minigame3DBase.apply_broken_visual(self, is_broken())


func world_pin_anchor() -> Vector3:
	return to_global(Vector3(0.0, 1.9, 0.55))


## Сколько порций кваса даёт партия: 6 + бонус тира 2–3 бочки (+1/+2).
func output_qty() -> int:
	return OUTPUT_QTY + tier_bonus()


## [Shift+E] — дымок для сот, [E] — обычная закладка партии.
func interact(player: Node) -> void:
	_smoky_session = Input.is_key_pressed(KEY_SHIFT)
	super.interact(player)


## [R] — выбрать сорт следующей партии (показываем тот, на который переключимся).
func get_alt_prompt(_player: Node) -> String:
	if is_broken():
		return ""
	return "[R] Сорт: %s" % SORT_NAMES[_next_sort()]


func alt_interact(_player: Node) -> void:
	if is_broken():
		return
	var sort := _next_sort()
	WorldState.batch_quality["sort"] = sort
	WorldState.apply_intent({
		"action": "set_station",
		"station_id": station_id,
		"data": {"payload": {"sort": sort}},
	})
	EventBus.notification.emit("Сорт партии: %s" % SORT_NAMES[sort])


func _build_minigame(_player: Node) -> MinigameBase:
	if _smoky_session:
		return SmokyHoneyScript.new()
	if is_wort_hot():
		EventBus.notification.emit(
			"Сусло %.0f °C: дрожжи сварятся — остудите до 22–28 °C в котле" % wort_temp()
		)
		return null
	if not has_input(WORT):
		EventBus.notification.emit("Сначала сварите сусло")
		return null
	if not has_input(YEAST):
		EventBus.notification.emit("Нужна закваска")
		return null
	var ingredient := _sort_ingredient()
	if not ingredient.is_empty() and not has_input(ingredient):
		EventBus.notification.emit("Нужен ингредиент для сорта: %s" % StoryQuestsScript.item_name(ingredient))
		return null
	return FermentingScript.new()


func _make_context(player: Node) -> Dictionary:
	var ctx := super._make_context(player)
	if _smoky_session:
		return ctx
	ctx["title"] = "Брожение в бочке"
	ctx["hint"] = "Снимай пену, пока шкала брожения не дойдёт до 100%%. Перелив — квас перекиснет. Партия — %d порций (полный ящик)." % output_qty()
	ctx["time_limit"] = FermentingScript.TIME_LIMIT
	return ctx


func _apply_minigame_result(result: Dictionary) -> void:
	if _smoky_session:
		_apply_smoke(float(result.get("quality", 1.0)))
		return
	ferment(String(result.get("value", "optimal")))


## Дымок: качество 0.5..1.0 сохраняем в партии и показываем тост. Штраф за
## промахи уже учтён в самой мини-игре; на цену партии пока не влияет.
func _apply_smoke(quality: float) -> void:
	WorldState.batch_quality[SMOKE_KEY] = quality
	EventBus.notification.emit(
		"Дымок: соты спокойны, аккуратность %d%%" % int(round(quality * 100.0))
	)


func ferment(quality: String) -> bool:
	if is_wort_hot():
		EventBus.notification.emit(
			"Сусло %.0f °C: дрожжи сварятся — остудите до 22–28 °C в котле" % wort_temp()
		)
		return false
	if not has_input(WORT):
		EventBus.notification.emit("Сначала сварите сусло")
		return false
	if not has_input(YEAST):
		EventBus.notification.emit("Нужна закваска")
		return false
	var sort := current_sort()
	var ingredient := String(HutorScript.SORT_INGREDIENT.get(sort, ""))
	if not ingredient.is_empty() and not has_input(ingredient):
		EventBus.notification.emit("Нужен ингредиент для сорта: %s" % StoryQuestsScript.item_name(ingredient))
		return false
	if not take_input(WORT):
		return false
	if not consume_item(YEAST, 1):
		return false
	if not ingredient.is_empty() and not consume_item(ingredient, 1):
		return false

	var mode := quality if FERMENT_NAMES.has(quality) else "optimal"
	# Акт III «Холодные ветра»: пока мастерская не утеплена, холод замедляет
	# брожение — оптимум превращается в недоброд.
	if mode == "optimal" and StoryQuestsScript.cold_season():
		mode = "under"
		EventBus.notification.emit("В мастерской холодно: брожение вялое. Утеплите мастерскую у сарая.")
	# Добавку сусла запоминаем для розлива: бочка варит базовый fermented_kvass,
	# а сорт бутылки (ягодная / травяная / классическая) выбирается на розливе.
	# Новые хуторские сорта не смешиваются с ягодной/травяной добавкой.
	var additive := "" if HutorScript.NEW_SORTS.has(sort) else batch_additive()
	var item := VINEGAR if mode == "over" else _batch_item_for(sort)
	WorldState.batch_quality["ferment"] = mode
	# Партия ушла в бочку: котёл снова холодный, сорт — на следующую партию.
	# Какой сорт разливать, помнит розлив (bottle_sort), а не выбор у бочки.
	WorldState.batch_quality.erase("wort_temp")
	WorldState.batch_quality["bottle_sort"] = sort
	WorldState.batch_quality["bottle_additive"] = additive
	WorldState.batch_quality.erase("additive")
	WorldState.batch_quality["sort"] = SORT_CLASSIC
	WorldState.apply_intent({
		"action": "set_station",
		"station_id": station_id,
		"data": {"state": "done", "payload": {"ferment": mode, "sort": sort, "additive": additive}},
	})
	# Готовая партия идёт в мир: в руки, в тачку или кучей у бочки.
	var out_qty := output_qty()
	# Морс/основа настоя рядом с бочкой: +1 бутылка партии, ингредиент списывается.
	var juice_note := ""
	var juice_item := String(JUICE_ITEM.get(additive, ""))
	if not juice_item.is_empty() and has_input(juice_item) and consume_item(juice_item, 1):
		out_qty += 1
		juice_note = " · морс: +1"
	give_output(item, out_qty)
	var additive_note := " · %s добавка" % ADDITIVE_NAMES[additive] if additive != "" else ""
	EventBus.notification.emit(
		"Брожение (%s%s%s): %s (+%d)" % [SORT_NAMES[sort], additive_note, juice_note, FERMENT_NAMES[mode], out_qty]
	)
	HutorScript.note_use("barrel")
	return true


# ---------------------------------------------------------------------------
# Сорта и температура
# ---------------------------------------------------------------------------

## Выбранный сорт партии; неизвестное значение — классика.
func current_sort() -> String:
	var sort := String(WorldState.batch_quality.get("sort", SORT_CLASSIC))
	if sort == SORT_LEGEND and not StoryQuestsScript.legend_available():
		return SORT_CLASSIC
	if HutorScript.NEW_SORTS.has(sort) and not HutorScript.is_open():
		return SORT_CLASSIC
	return sort if SORT_NAMES.has(sort) else SORT_CLASSIC


## Предмет-ингредиент для выбранного нового сорта ("" — сорту не нужен).
func _sort_ingredient() -> String:
	return String(HutorScript.SORT_INGREDIENT.get(current_sort(), ""))


func wort_temp() -> float:
	return float(WorldState.batch_quality.get("wort_temp", AMBIENT_TEMP))


func is_wort_hot() -> bool:
	return wort_temp() > PITCH_MAX_TEMP


## Следующий сорт по кругу: классика → окрошечный → «Легенда долины» (если
## куплен рецепт после летней ярмарки) → копчёный → медовый → имбирный (если
## открыт хутор) → классика.
func _next_sort() -> String:
	var cur := current_sort()
	if cur == SORT_CLASSIC:
		return SORT_OKROSHKA
	if cur == SORT_OKROSHKA:
		if StoryQuestsScript.legend_available():
			return SORT_LEGEND
		return SORT_SMOKED if HutorScript.is_open() else SORT_CLASSIC
	if cur == SORT_LEGEND:
		return SORT_SMOKED if HutorScript.is_open() else SORT_CLASSIC
	if cur == SORT_SMOKED:
		return SORT_HONEY if HutorScript.is_open() else SORT_CLASSIC
	if cur == SORT_HONEY:
		return SORT_GINGER if HutorScript.is_open() else SORT_CLASSIC
	return SORT_CLASSIC


## Добавка, с которой сварили сусло: "berry" / "herbal" / "" (классика).
## Пишет котёл (BoilerStation.boil) в batch_quality["additive"].
func batch_additive() -> String:
	var additive := String(WorldState.batch_quality.get("additive", ""))
	return additive if ADDITIVE_NAMES.has(additive) else ""


func _batch_item_for(sort: String) -> String:
	# «Легенда долины» бродит в базовом fermented_kvass: сорт помнит bottle_sort,
	# а розлив по нему выбирает бутылку bottle_kvass_legend (идеальное качество).
	return FERMENTED_OKROSHKA if sort == SORT_OKROSHKA else FERMENTED
