class_name BottlingStation
extends StationInteractable
## Розлив и закупорка (этап 5). Ручной розлив — мини-игра на 3 бутылки:
## 3 порции fermented_kvass + 3 empty_bottle -> 3 бутылки (бонус тира ×2/×3).
## Автомат (auto_bottler) льёт по одной: 1 порция + 1 бутылка -> 1 бутылка.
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

const HutorScript := preload("res://core/hutor.gd")
const PouringScript := preload("res://ui/minigames/pouring_minigame.gd")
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
## «Легенда долины» (Акт IV): сорт bottle_sort = "legend" даёт свою бутылку.
const PRODUCT_LEGEND := "bottle_kvass_legend"
const SORT_LEGEND := "legend"
## Новые хуторские сорта: bottle_sort → бутылка (как в Hutor.SORT_BOTTLES).
const PRODUCT_BY_SORT := {
	"smoked": "bottle_kvass_smoked",
	"honey": "bottle_kvass_honey",
	"ginger": "bottle_kvass_ginger",
}

## Сорта берём из Ids (core/ids.gd): строки не расползаются по коду.
const SORT_CLASSIC := Ids.FLAVOR_CLASSIC_RYE
const SORT_OKROSHKA := Ids.FLAVOR_OKROSHKA

## Фаза 2.2: автоматизация розлива. Станок собирается на верстаке.
const AUTO_BOTTLER := "auto_bottler"
## Автомат льёт ровно: недолива и пены нет, но и бонуса к качеству тоже.
const AUTO_QUALITY := "ok"
## Ручной розлив идёт мини-игрой сразу на столько бутылок (столько же на столе):
## на вход 3 пустые бутылки и 3 порции кваса, на выход 3 бутылки.
const RUN_BOTTLES := PouringScript.BOTTLE_COUNT

## Поломка стола розлива из-за взрыва 3D-процесса (не шторм): чинится
## 1 доской и 1 ломом. Хранится в payload станка рядом с broken.
const BREAKDOWN_COST := {"boards": 1, "scrap_metal": 1}
const BREAKDOWN_REASON := "burnout"

var _upgrade_visual: Node3D


func _ready() -> void:
	super._ready()
	# Стол розлива с тазом, воронкой и стойкой бутылок (основание на y = 0).
	add_child(KvassModels.build_bottling_bench())
	_setup_upgrade_visual()
	EventBus.game_loaded.connect(_refresh_broken_visual)
	EventBus.station_changed.connect(_on_station_changed)
	_refresh_broken_visual()


func get_prompt(_player: Node) -> String:
	if _minigame is Minigame3DBase and _minigame.is_open():
		return (_minigame as Minigame3DBase).prompt_text()
	if is_broken():
		return repair_prompt()
	if not has_batch():
		return "[E] Нужен готовый квас в бочке"
	if has_auto_bottler():
		if not has_input(BOTTLE):
			return "[E] Нужны пустые бутылки (лавка)"
		return "[E] Автомат розлива: налить и закупорить"
	if not has_input(BOTTLE, RUN_BOTTLES):
		return "[E] Нужны пустые бутылки (%d шт., лавка)" % RUN_BOTTLES
	if not has_input(batch_item(), RUN_BOTTLES):
		return "[E] Мало готового кваса (нужно %d порции)" % RUN_BOTTLES
	return "[E] Разлить в бутылки"


## Стол розлива сломан именно взрывом процесса (ремонт: доска + лом).
func is_burnout_broken() -> bool:
	if not is_broken() or not Ids.is_valid_id(station_id):
		return false
	var payload: Variant = WorldState.get_station(station_id).get("payload", {})
	return payload is Dictionary and String((payload as Dictionary).get("broken_reason", "")) == BREAKDOWN_REASON


func repair_cost_text() -> String:
	if is_burnout_broken():
		return "1 доска, 1 лом"
	return super.repair_cost_text()


func repair_prompt() -> String:
	if is_burnout_broken():
		var missing := StoryQuestsScript.missing_text(_item_tree(), _item_origin(), BREAKDOWN_COST)
		if missing.is_empty():
			return "[E] Починить стол розлива — 1 доска, 1 лом"
		return "[E] Починить стол розлива (нужно: %s)" % missing
	return super.repair_prompt()


func repair_broken() -> bool:
	if is_burnout_broken():
		if not StoryQuestsScript.consume_items(_item_tree(), _item_origin(), BREAKDOWN_COST):
			EventBus.notification.emit("Для починки стола розлива не хватает: %s" % StoryQuestsScript.missing_text(
				_item_tree(), _item_origin(), BREAKDOWN_COST))
			return false
		WorldState.apply_intent({
			"action": "set_station",
			"station_id": station_id,
			"data": {"payload": {"broken": false, "broken_reason": ""}},
		})
		EventBus.notification.emit("Стол розлива починен.")
		StoryQuestsScript.check_storm_done()
		return true
	return super.repair_broken()


## Процесс сорван взрывом: сырьё сгорает, стол ломается до ремонта доской и ломом.
func _on_process_broken(_info: Dictionary) -> void:
	var batch := batch_item()
	take_input(batch, RUN_BOTTLES)
	take_input(BOTTLE, RUN_BOTTLES)
	WorldState.apply_intent({
		"action": "set_station",
		"station_id": station_id,
		"data": {"payload": {"broken": true, "broken_reason": BREAKDOWN_REASON}},
	})
	EventBus.notification.emit("Стол розлива сломался! Починить: 1 доска, 1 лом")


func _on_station_changed(id: String) -> void:
	if id == station_id:
		_refresh_broken_visual()


func _refresh_broken_visual() -> void:
	Minigame3DBase.apply_broken_visual(self, is_broken())


func world_pin_anchor() -> Vector3:
	return to_global(Vector3(0.0, 1.85, 0.15))


## Автомат работает без мини-игры: [E] сразу наливает и закупоривает бутылку.
## Без станка — ручной розлив ведром (PouringMinigame).
func interact(player: Node) -> void:
	if is_broken():
		repair_broken()
		return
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
	if not has_input(batch_item(), RUN_BOTTLES):
		EventBus.notification.emit("Нужно %d порции готового кваса" % RUN_BOTTLES)
		return null
	if not has_input(BOTTLE, RUN_BOTTLES):
		EventBus.notification.emit("Нужны %d пустые бутылки" % RUN_BOTTLES)
		return null
	return PouringScript.new()


func _make_context(player: Node) -> Dictionary:
	var ctx := super._make_context(player)
	ctx["title"] = "Розлив по бутылкам"
	ctx["station_name"] = station_name
	ctx["hint"] = "Целься в бутылку и держи ЛКМ/Q: мимо — лужа, выше горлышка — пена. [E] или рычаг — «Готово»."
	ctx["time_limit"] = PouringScript.TIME_LIMIT
	return ctx


func _apply_minigame_result(result: Dictionary) -> void:
	bottle(String(result.get("value", "ok")))


## `auto` — розлив автоматом (auto_bottler): 1 порция + 1 бутылка, без мини-игры.
## Ручной розлив (после мини-игры) — RUN_BOTTLES порций и RUN_BOTTLES пустых
## бутылок → RUN_BOTTLES бутылок кваса.
func bottle(quality: String = "ok", auto: bool = false) -> bool:
	var qty := 1 if auto else RUN_BOTTLES
	var batch := batch_item()
	if not has_input(batch, qty):
		EventBus.notification.emit("Сначала дождитесь брожения" if auto \
			else "Нужно %d порции готового кваса" % qty)
		return false
	if not has_input(BOTTLE, qty):
		EventBus.notification.emit("Нужны пустые бутылки" if auto \
			else "Нужны %d пустые бутылки" % qty)
		return false
	if not consume_item(batch, qty):
		return false
	if not consume_item(BOTTLE, qty):
		return false

	WorldState.batch_quality["bottle"] = quality
	WorldState.apply_intent({
		"action": "set_station",
		"station_id": station_id,
		"data": {"state": "done", "payload": {"bottle": quality, "batch": batch}},
	})
	HutorScript.note_use("bottling")
	# Тир 2–3 (дозатор-наполнитель): с каждой порции выходит +1/+2 бутылки.
	var out_qty := qty * (1 + tier_bonus())
	if auto:
		# Автомат льёт сам: бутылки уходят в мир так же, как с рук, но без мини-игры.
		give_output(product_for(batch), out_qty)
		EventBus.notification.emit("Бутылки закупорены: +%d" % out_qty if out_qty > 1 else "Бутылка закупорена")
		return true
	# Ручной розлив: готовая бутылка — в руки (как сусло у котла), остальные —
	# в тачку или кучкой у стола розлива.
	var carry := ItemAccess.get_carry(_item_tree())
	var to_hands := carry != null and not bool(carry.call("is_carrying"))
	give_output(product_for(batch), out_qty)
	if to_hands:
		EventBus.notification.emit("Бутылки закупорены (%d) — в руках. Отнесите к этикеткам; [F] — на землю" % out_qty)
	else:
		EventBus.notification.emit("Бутылки закупорены (%d) — рядом со столом" % out_qty)
	return true


# ---------------------------------------------------------------------------
# Что разливаем
# ---------------------------------------------------------------------------

## Квас в бочке: сорт последней партии (Фаза 2), иначе что есть, иначе классика.
## Таблица приоритетов детерминирована, чтобы тесты и лавка видели одно и то же.
func batch_item() -> String:
	var sort := String(WorldState.batch_quality.get("bottle_sort", SORT_CLASSIC))
	if sort == SORT_OKROSHKA and has_input(OKROSHKA_KVASS):
		return OKROSHKA_KVASS
	if has_input(KVASS):
		return KVASS
	if has_input(OKROSHKA_KVASS):
		return OKROSHKA_KVASS
	return KVASS


func product_for(item_id: String) -> String:
	if item_id == OKROSHKA_KVASS:
		return PRODUCT_OKROSHKA
	if item_id == KVASS:
		var sort := String(WorldState.batch_quality.get("bottle_sort", SORT_CLASSIC))
		# «Легенда долины»: базовый fermented_kvass, сорт последней партии — legend.
		if sort == SORT_LEGEND:
			return PRODUCT_LEGEND
		# Новые хуторские сорта: своя бутылка на сорт.
		if PRODUCT_BY_SORT.has(sort):
			return String(PRODUCT_BY_SORT[sort])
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
	return has_input(KVASS) or has_input(OKROSHKA_KVASS)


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


## Автомат розлива: латунный насос-дозатор с манометром, смотровым стеклом и
## рычагом на переднем правом углу стола; от насоса — напорная труба к
## гребёнке с четырьмя кранами-колёсами над бутылками и медный шланг от таза.
func _build_upgrade_visual() -> Node3D:
	var b := KvassModels.Builder.new()
	var at := Vector3(0.58, 0.86, 0.16)
	# Основание насоса на столешнице, верхняя плита и болты крепления.
	b.box("iron", at + Vector3(0.0, 0.015, 0.0), Vector3(0.240, 0.030, 0.200))
	b.box("iron", at + Vector3(0.0, 0.036, 0.0), Vector3(0.200, 0.010, 0.160))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.cyl("brass", at + Vector3(sx * 0.108, 0.031, sz * 0.086), 0.010, 0.010, 0.010, 6)
	# Латунная колонка насоса с поясами и фланцами.
	b.lathe("brass", at + Vector3(0.0, 0.038, 0.0), [
		Vector2(0.070, 0.000), Vector2(0.075, 0.008), Vector2(0.075, 0.026),
		Vector2(0.060, 0.040), Vector2(0.060, 0.130), Vector2(0.070, 0.138),
		Vector2(0.070, 0.158), Vector2(0.060, 0.166), Vector2(0.060, 0.250),
		Vector2(0.075, 0.260), Vector2(0.075, 0.282), Vector2(0.060, 0.292),
		Vector2(0.060, 0.312), Vector2(0.048, 0.326), Vector2(0.040, 0.330)],
		12, Vector3.ZERO, true, true)
	# Чугунный бандаж на верхнем фланце и заклёпки на нижнем.
	b.lathe("iron", at + Vector3(0.0, 0.298, 0.0), [Vector2(0.076, 0.0), Vector2(0.080, 0.003),
		Vector2(0.080, 0.012), Vector2(0.076, 0.015)], 12, Vector3.ZERO, false, false)
	for i in 8:
		var a := TAU * float(i) / 8.0
		b.ball("brass", at + Vector3(sin(a) * 0.0745, 0.053, cos(a) * 0.0745),
			Vector3(0.008, 0.008, 0.008), 4, 2, false)
	# Смотровое стекло уровня с латунными угольниками и столбиком сусла.
	var glass_dir := Vector3(-0.78, 0.0, 0.63).normalized()
	var glass_at := at + glass_dir * 0.079
	b.lathe("glass", glass_at + Vector3(0.0, 0.150, 0.0), [Vector2(0.010, 0.0), Vector2(0.010, 0.165)], 6)
	b.lathe("wort", glass_at + Vector3(0.0, 0.162, 0.0), [Vector2(0.0055, 0.0), Vector2(0.0055, 0.124)], 6)
	for gy: float in [0.142, 0.305]:
		b.lathe("brass", glass_at + Vector3(0.0, gy, 0.0), [Vector2(0.015, 0.0),
			Vector2(0.018, 0.004), Vector2(0.018, 0.018), Vector2(0.013, 0.023)],
			8, Vector3.ZERO, true, true)
	for fy: float in [0.153, 0.316]:
		b.tube("brass", [at + glass_dir * 0.045 + Vector3(0.0, fy, 0.0),
			at + glass_dir * 0.079 + Vector3(0.0, fy, 0.0)], 0.013, 8)
	# Манометр на передней стенке: корпус с бортиком, циферблат, стрелка, стекло.
	var gauge_y := 0.245
	var gauge := at + Vector3(0.0, gauge_y, 0.080)
	b.lathe("brass", gauge, [Vector2(0.052, -0.020), Vector2(0.062, -0.020),
		Vector2(0.062, 0.008), Vector2(0.059, 0.015), Vector2(0.051, 0.017),
		Vector2(0.050, 0.012), Vector2(0.050, 0.004)], 10, Vector3(90.0, 0.0, 0.0), false, false)
	b.cyl("paper", gauge + Vector3(0.0, 0.0, 0.006), 0.048, 0.048, 0.004, 10, Vector3(90.0, 0.0, 0.0))
	for i in 7:
		var ta := deg_to_rad(-90.0 + 30.0 * float(i))
		b.box("iron", gauge + Vector3(sin(ta) * 0.038, cos(ta) * 0.038, 0.0085),
			Vector3(0.0025, 0.008, 0.002), Vector3(0.0, 0.0, -rad_to_deg(ta)))
	var na := deg_to_rad(55.0)
	b.box("red", gauge + Vector3(sin(na) * 0.014, cos(na) * 0.014, 0.0105),
		Vector3(0.005, 0.048, 0.003), Vector3(0.0, 0.0, -rad_to_deg(na)))
	b.cyl("brass", gauge + Vector3(0.0, 0.0, 0.012), 0.007, 0.007, 0.008, 8, Vector3(90.0, 0.0, 0.0))
	b.cyl("glass", gauge + Vector3(0.0, 0.0, 0.0155), 0.0495, 0.0495, 0.003, 8, Vector3(90.0, 0.0, 0.0))
	# Сальник, плунжер, траверса и шатун к рычагу.
	b.lathe("brass", at + Vector3(0.0, 0.366, 0.0), [Vector2(0.048, 0.0), Vector2(0.048, 0.012),
		Vector2(0.034, 0.020), Vector2(0.032, 0.034), Vector2(0.026, 0.040)],
		10, Vector3.ZERO, false, false)
	b.cyl("steel", at + Vector3(0.0, 0.432, 0.0), 0.013, 0.013, 0.070, 6)
	b.box("iron", at + Vector3(0.0, 0.468, 0.0), Vector3(0.100, 0.026, 0.034))
	# Стойка рычага на боку колонки, палец, рычаг с красной рукоятью.
	b.box("iron", at + Vector3(0.068, 0.330, 0.0), Vector3(0.055, 0.060, 0.050))
	b.cyl("brass", at + Vector3(0.086, 0.335, 0.0), 0.019, 0.019, 0.072, 8, Vector3(90.0, 0.0, 0.0))
	b.box("steel", at + Vector3(0.128, 0.445, 0.0), Vector3(0.026, 0.240, 0.018), Vector3(0.0, 0.0, -20.9))
	b.lathe("red", at + Vector3(0.1575, 0.5223, 0.0), [Vector2(0.012, 0.0), Vector2(0.019, 0.010),
		Vector2(0.022, 0.042), Vector2(0.019, 0.072), Vector2(0.011, 0.084)],
		8, Vector3(0.0, 0.0, -20.9), true, true)
	b.beam("steel", at + Vector3(0.046, 0.468, 0.0), at + Vector3(0.1368, 0.468, 0.0), 0.015)
	b.ball("brass", at + Vector3(0.046, 0.468, 0.0), Vector3(0.014, 0.014, 0.014), 8, 3, false)
	b.ball("brass", at + Vector3(0.1368, 0.468, 0.0), Vector3(0.014, 0.014, 0.014), 8, 3, false)
	# Напорная труба от головки насоса вверх и назад к гребёнке над бутылками.
	b.tube("brass", [at + Vector3(0.0, 0.325, -0.040), at + Vector3(0.0, 0.330, -0.078),
		at + Vector3(0.0, 0.352, -0.112), at + Vector3(0.0, 0.395, -0.130),
		at + Vector3(0.0, 0.460, -0.136), at + Vector3(0.0, 0.512, -0.150),
		at + Vector3(0.0, 0.535, -0.192), at + Vector3(0.0, 0.540, -0.245),
		at + Vector3(0.0, 0.540, -0.300)], 0.019, 8)
	b.tube("brass", [at + Vector3(0.075, 0.540, -0.300), at + Vector3(-0.395, 0.540, -0.300)], 0.022, 10)
	b.ball("brass", at + Vector3(0.0, 0.540, -0.300), Vector3(0.031, 0.031, 0.031), 8, 3, false)
	b.lathe("brass", at + Vector3(0.075, 0.540, -0.300), [Vector2(0.024, 0.0), Vector2(0.029, 0.004),
		Vector2(0.029, 0.016), Vector2(0.022, 0.026), Vector2(0.012, 0.030)],
		8, Vector3(0.0, 0.0, -90.0), true, true)
	b.lathe("brass", at + Vector3(-0.395, 0.540, -0.300), [Vector2(0.024, 0.0), Vector2(0.029, 0.004),
		Vector2(0.029, 0.014), Vector2(0.020, 0.024), Vector2(0.010, 0.030)],
		8, Vector3(0.0, 0.0, 90.0), true, true)
	# Четыре крана с красными колёсами над бутылками (x = 0.20, 0.335, 0.47, 0.605).
	for i in 4:
		var tx := -0.380 + 0.135 * float(i)
		b.lathe("brass", at + Vector3(tx, 0.505, -0.300), [Vector2(0.032, 0.0),
			Vector2(0.035, 0.010), Vector2(0.029, 0.022), Vector2(0.029, 0.048),
			Vector2(0.035, 0.060), Vector2(0.032, 0.070)], 8, Vector3.ZERO, true, true)
		b.lathe("steel", at + Vector3(tx, 0.395, -0.300), [Vector2(0.011, 0.0), Vector2(0.016, 0.003),
			Vector2(0.016, 0.010), Vector2(0.011, 0.016), Vector2(0.010, 0.092),
			Vector2(0.014, 0.104), Vector2(0.014, 0.112)], 8, Vector3.ZERO, true, false)
		b.cyl("brass", at + Vector3(tx, 0.540, -0.262), 0.009, 0.009, 0.030, 8, Vector3(90.0, 0.0, 0.0))
		b.lathe("red", at + Vector3(tx, 0.540, -0.245), [Vector2(0.021, -0.006),
			Vector2(0.027, -0.003), Vector2(0.029, 0.0), Vector2(0.027, 0.003),
			Vector2(0.021, 0.006)], 8, Vector3(90.0, 0.0, 0.0), false, false)
		b.box("red", at + Vector3(tx, 0.540, -0.245), Vector3(0.052, 0.007, 0.007))
		b.box("red", at + Vector3(tx, 0.540, -0.245), Vector3(0.052, 0.007, 0.007), Vector3(0.0, 0.0, 90.0))
		b.ball("brass", at + Vector3(tx, 0.540, -0.245), Vector3(0.011, 0.011, 0.011), 4, 2, false)
	# Сливной штуцер таза и медный шланг по столешнице к входу насоса.
	b.tube("brass", [Vector3(-0.275, 0.935, 0.040), Vector3(-0.250, 0.922, 0.044),
		Vector3(-0.234, 0.900, 0.050)], 0.016, 8)
	b.tube("copper", [Vector3(-0.240, 0.900, 0.050), Vector3(-0.226, 0.882, 0.070),
		Vector3(-0.205, 0.874, 0.105), Vector3(-0.170, 0.874, 0.160),
		Vector3(-0.110, 0.874, 0.205), Vector3(-0.020, 0.874, 0.228),
		Vector3(0.090, 0.874, 0.238), Vector3(0.230, 0.874, 0.238),
		Vector3(0.340, 0.874, 0.238), Vector3(0.400, 0.874, 0.205),
		Vector3(0.438, 0.874, 0.175), Vector3(0.462, 0.874, 0.160)], 0.014, 8)
	b.lathe("brass", Vector3(0.436, 0.882, 0.160), [Vector2(0.018, 0.0), Vector2(0.023, 0.004),
		Vector2(0.023, 0.026), Vector2(0.018, 0.030)], 8, Vector3(0.0, 0.0, -90.0), true, true)
	return KvassModels._finish(b, "UpgradeVisual")
