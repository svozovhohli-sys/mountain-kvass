class_name BottlingStation
extends StationInteractable
## Розлив и закупорка (этап 5). 1 fermented_kvass + 1 empty_bottle -> 1 бутылка.
##
## Уровень налива — мини-игра «налив из ведра»: струя в горлышко, риска на
## бутылке. Каждый исход даёт бутылку: брак на розливе не уничтожает партию,
## он только пишется в качество ("thin" / "ok" / "foam").
##
## Сорт берётся из того, что реально стоит в бочке (Фаза 2): полуфабрикат
## `fermented_kvass_okroshka` идёт в свою бутылку, базовый — в классическую.
## Если в бочке лежат оба, решает сорт последней партии (bottle_sort).
##
## Добавка сусла (Фаза 2.3): если партию варили с ягодами или травами, бочка
## помнит её в batch_quality["bottle_additive"] ("berry" / "herbal"), и розлив
## даёт `bottle_kvass_berry` / `bottle_kvass_herbal`, а не классику. Старый ключ
## "additive" (прямо от котла) — запасной путь для сейвов до этой правки.
##
## Фаза 2.2: скрафченный «Разливочный станок» (machine_id = auto_bottler) льёт
## сам — [E] запускает автомат без мини-игры. Уровень ровный («ok»), то есть
## автоматизация экономит время и нервы, но не даёт качества выше идеальной руки.

const KVASS := "fermented_kvass"
const OKROSHKA_KVASS := "fermented_kvass_okroshka"
const BOTTLE := "empty_bottle"
const PRODUCT := "bottle_kvass_classic"
const PRODUCT_OKROSHKA := "bottle_kvass_okroshka"
## Сорта с добавкой сусла (те же id, что Ids.ITEM_BOTTLE_KVASS_BERRY / HERBAL).
const PRODUCT_BERRY := "bottle_kvass_berry"
const PRODUCT_HERBAL := "bottle_kvass_herbal"
## additive (ключ партии от котла) → сорт бутылки.
const PRODUCT_BY_ADDITIVE := {"berry": PRODUCT_BERRY, "herbal": PRODUCT_HERBAL}

## Сорта берём из Ids (core/ids.gd): строки не расползаются по коду.
const SORT_CLASSIC := Ids.FLAVOR_CLASSIC_RYE
const SORT_OKROSHKA := Ids.FLAVOR_OKROSHKA

## Фаза 2.2: автоматизация розлива. Станок собирается на верстаке.
const AUTO_BOTTLER := "auto_bottler"
## Автомат льёт ровно: недолива и пены нет, но и бонуса к качеству тоже.
const AUTO_QUALITY := "ok"

var _upgrade_visual: Node3D


func _ready() -> void:
	super._ready()
	# Стол розлива с тазом, воронкой и стойкой бутылок (основание на y = 0).
	add_child(KvassModels.build_bottling_bench())
	_setup_upgrade_visual()


func get_prompt(_player: Node) -> String:
	if not has_batch():
		return "[E] Нужен готовый квас в бочке"
	if WorldState.get_item_count(BOTTLE) < 1:
		return "[E] Нужны пустые бутылки (лавка)"
	if has_auto_bottler():
		return "[E] Автомат розлива: налить и закупорить"
	return "[E] Разлить в бутылки"


## Автомат работает без мини-игры: [E] сразу наливает и закупоривает бутылку.
## Без станка — ручной розлив ведром (PouringMinigame).
func interact(player: Node) -> void:
	if not has_auto_bottler():
		super.interact(player)
		return
	if _busy or _minigame != null:
		return
	if not Ids.is_valid_id(station_id):
		push_warning("%s: некорректный station_id '%s'" % [name, station_id])
		return
	if not WorldState.try_claim(station_id, 0):
		EventBus.notification.emit("Станок занят")
		return
	bottle(AUTO_QUALITY, true)
	WorldState.release(station_id, 0)


func _build_minigame(_player: Node) -> MinigameBase:
	if not has_batch():
		EventBus.notification.emit("Сначала дождитесь брожения")
		return null
	if WorldState.get_item_count(BOTTLE) < 1:
		EventBus.notification.emit("Нужны пустые бутылки")
		return null
	return PouringMinigame.new()


func _make_context(player: Node) -> Dictionary:
	var ctx := super._make_context(player)
	ctx["title"] = "Розлив и закупорка"
	ctx["hint"] = "Веди ведро мышкой над бутылками и зажми ЛКМ, чтобы налить квас до риски. Мимо горлышка — лужа, выше риски — пена."
	return ctx


func _apply_minigame_result(result: Dictionary) -> void:
	bottle(String(result.get("value", "ok")))


## `auto` — розлив автоматом (auto_bottler): бутылка всегда в инвентарь, руки не трогаем.
func bottle(quality: String = "ok", auto: bool = false) -> bool:
	var batch := batch_item()
	if WorldState.get_item_count(batch) < 1:
		EventBus.notification.emit("Сначала дождитесь брожения")
		return false
	if WorldState.get_item_count(BOTTLE) < 1:
		EventBus.notification.emit("Нужны пустые бутылки")
		return false
	if not consume_item(batch, 1):
		return false
	if not consume_item(BOTTLE, 1):
		return false

	WorldState.batch_quality["bottle"] = quality
	WorldState.apply_intent({
		"action": "set_station",
		"station_id": station_id,
		"data": {"state": "done", "payload": {"bottle": quality, "batch": batch}},
	})
	if auto:
		WorldState.apply_intent({"action": "add_item", "item_id": product_for(batch), "qty": 1})
		EventBus.notification.emit("Бутылка закупорена")
		return true
	# Ручной розлив: готовая бутылка — в руки (как сусло у котла), иначе в инвентарь.
	var player := get_tree().get_first_node_in_group("player")
	var carry := _carry(player)
	var to_hands := carry != null and not bool(carry.call("is_carrying"))
	give_output(player, product_for(batch))
	if to_hands:
		EventBus.notification.emit("Бутылка закупорена — в руках. Отнесите к этикеткам; [F] — в инвентарь")
	else:
		EventBus.notification.emit("Бутылка закупорена — в инвентаре")
	return true


# ---------------------------------------------------------------------------
# Что разливаем
# ---------------------------------------------------------------------------

## Квас в бочке: сорт последней партии (Фаза 2), иначе что есть, иначе классика.
## Таблица приоритетов детерминирована, чтобы тесты и лавка видели одно и то же.
func batch_item() -> String:
	var sort := String(WorldState.batch_quality.get("bottle_sort", SORT_CLASSIC))
	if sort == SORT_OKROSHKA and WorldState.get_item_count(OKROSHKA_KVASS) > 0:
		return OKROSHKA_KVASS
	if WorldState.get_item_count(KVASS) > 0:
		return KVASS
	if WorldState.get_item_count(OKROSHKA_KVASS) > 0:
		return OKROSHKA_KVASS
	return KVASS


func product_for(item_id: String) -> String:
	if item_id == OKROSHKA_KVASS:
		return PRODUCT_OKROSHKA
	# Партия с добавкой сусла даёт свой сорт бутылки, а не классику.
	var additive := batch_additive()
	if PRODUCT_BY_ADDITIVE.has(additive):
		return String(PRODUCT_BY_ADDITIVE[additive])
	return PRODUCT


## Добавка, с которой бродила партия: "berry" / "herbal" / "" (классика).
## Бочка пишет её при закладке (bottle_additive); "additive" — запасной путь
## для сейвов, где бочка ещё не переносила ключ.
func batch_additive() -> String:
	var additive := String(WorldState.batch_quality.get("bottle_additive", ""))
	if not PRODUCT_BY_ADDITIVE.has(additive):
		additive = String(WorldState.batch_quality.get("additive", ""))
	return additive if PRODUCT_BY_ADDITIVE.has(additive) else ""


func has_batch() -> bool:
	return WorldState.get_item_count(KVASS) > 0 or WorldState.get_item_count(OKROSHKA_KVASS) > 0


## true — «Разливочный станок» скрафчен на верстаке (Фаза 2.2).
func has_auto_bottler() -> bool:
	return (WorldState.machines_built as Array).has(AUTO_BOTTLER)


# ---------------------------------------------------------------------------
# Визуал апгрейда
# ---------------------------------------------------------------------------

func _setup_upgrade_visual() -> void:
	_upgrade_visual = _build_upgrade_visual()
	add_child(_upgrade_visual)
	_refresh_upgrade_visual()
	EventBus.machine_crafted.connect(_on_machine_crafted)
	EventBus.game_loaded.connect(_refresh_upgrade_visual)


func _refresh_upgrade_visual() -> void:
	_upgrade_visual.visible = has_auto_bottler()


func _on_machine_crafted(machine_id: String) -> void:
	if machine_id == AUTO_BOTTLER:
		_refresh_upgrade_visual()


## Автомат розлива: насос-дозатор, гребёнка с кранами над бутылками,
## манометр и рычаг. Стоит на свободном правом переднем углу стола.
func _build_upgrade_visual() -> Node3D:
	var b := KvassModels.Builder.new()
	var at := Vector3(0.58, 0.86, 0.16)
	b.box("iron", at + Vector3(0.0, 0.02, 0.0), Vector3(0.22, 0.04, 0.18))
	b.cyl("brass", at + Vector3(0.0, 0.17, 0.0), 0.072, 0.072, 0.26, 12)
	for y: float in [0.06, 0.29]:
		b.cyl("steel", at + Vector3(0.0, y, 0.0), 0.082, 0.082, 0.025, 12)
	b.ball("brass", at + Vector3(0.0, 0.31, 0.0), Vector3(0.06, 0.045, 0.06))
	# Напорная трубка и гребёнка над стойкой бутылок.
	b.tube("steel", [Vector3(0.58, 1.19, 0.16), Vector3(0.66, 1.34, 0.10),
		Vector3(0.68, 1.37, -0.14), Vector3(0.60, 1.37, -0.14)], 0.016, 6)
	b.tube("brass", [Vector3(0.62, 1.37, -0.14), Vector3(0.18, 1.37, -0.14)], 0.02, 8)
	for i in 4:
		var x := 0.20 + 0.135 * float(i)
		b.cyl("brass", Vector3(x, 1.325, -0.14), 0.008, 0.014, 0.07, 6)
		b.box("red", Vector3(x, 1.40, -0.14), Vector3(0.018, 0.022, 0.05))
	# Манометр на передней стенке.
	var face := Vector3(0.58, 1.05, 0.245)
	b.cyl("steel", face, 0.048, 0.048, 0.03, 12, Vector3(90.0, 0.0, 0.0))
	b.cyl("paper", face + Vector3(0.0, 0.0, 0.017), 0.038, 0.038, 0.006, 12,
		Vector3(90.0, 0.0, 0.0))
	b.beam("red", face + Vector3(0.0, 0.0, 0.023), face + Vector3(0.022, 0.02, 0.023), 0.006)
	# Рычаг насоса.
	var knob := at + Vector3(0.20, 0.30, 0.10)
	b.beam("iron", at + Vector3(0.06, 0.12, 0.02), knob, 0.022)
	b.ball("red", knob, Vector3(0.032, 0.032, 0.032))
	# Шланг подачи по столу от таза.
	b.tube("copper", [Vector3(-0.28, 0.99, 0.18), Vector3(-0.18, 0.88, 0.31),
		Vector3(0.20, 0.875, 0.33), Vector3(0.50, 0.91, 0.20)], 0.012, 6)
	return KvassModels._finish(b, "UpgradeVisual")
