class_name Hutor
extends RefCounted
## Хутор (открывается с Акта III — флаг act3_done): пасека, сыроварня, погреб
## с выдержкой и ледником, кеговая и упаковочная точки, 10 хуторских станков
## (чертежи открываются вместе с хутором). Здесь — общие правила и состояние:
##   * новые сорта кваса (копчёный, медовый, имбирный) и их ингредиенты;
##   * выдержка кваса в погребе (2 дня → +27% к цене);
##   * упаковка «Дюжина»: ящик/кега = 12 бутылок одного сорта (+10% оптом);
##   * дневные лимиты хутора (молоко/имбирь у Ефима, мёд с пасеки);
##   * счётчики использования станков для шторма («2 самых используемых из 6»).
## Всё состояние — в WorldState.quest_flags (числа, строки, словари), поэтому
## уезжает в JSON-сейв без отдельного поля.

const StoryQuestsScript := preload("res://core/story_quests.gd")
const ItemAccessScript := preload("res://core/item_access.gd")

const OPEN_FLAG := "act3_done"
const BLUEPRINTS_FLAG := "hutor_blueprints_given"
const DAILY_DAY_KEY := "hutor_daily_day"
const DAILY_KEY := "hutor_daily"
const CELLAR_KEY := "hutor_cellar"
const AGED_KEY := "hutor_aged"

## Погреб: сколько игровых дней квас выдерживается и насколько дороже идёт.
const AGING_DAYS := 2
const AGED_MULTIPLIER := 1.27

## Бутылка каждого сорта (8 сортов: 5 базовых + 3 новых хуторских).
const SORT_BOTTLES := {
	"classic": "bottle_kvass_classic",
	"okroshka": "bottle_kvass_okroshka",
	"berry": "bottle_kvass_berry",
	"herbal": "bottle_kvass_herbal",
	"legend": "bottle_kvass_legend",
	"smoked": "bottle_kvass_smoked",
	"honey": "bottle_kvass_honey",
	"ginger": "bottle_kvass_ginger",
}
const SORT_ORDER: Array[String] = [
	"classic", "okroshka", "berry", "herbal", "legend", "smoked", "honey", "ginger",
]
const SORT_TITLES := {
	"classic": "классический", "okroshka": "окрошечный", "berry": "ягодный настой",
	"herbal": "травяной настой", "legend": "Легенда долины", "smoked": "копчёный",
	"honey": "медовый", "ginger": "имбирный",
}
## Сорта, которые заквашиваются в бочке с ингредиентом (сорт → предмет).
const SORT_INGREDIENT := {
	"smoked": "smoked_malt",
	"honey": "honey",
	"ginger": "ginger",
}
const NEW_SORTS: Array[String] = ["smoked", "honey", "ginger"]

## 10 хуторских станков (machine_id == kind станции).
const MACHINE_IDS: Array[String] = [
	"dryer", "smokehouse", "honey_extractor", "cheese_dairy", "keg_station",
	"crate_packer", "press", "icehouse", "crusher", "mash_tun",
]
const MACHINE_NAMES := {
	"dryer": "Сушилка", "smokehouse": "Коптильня", "honey_extractor": "Медогонка",
	"cheese_dairy": "Сыроварня", "keg_station": "Кеговая установка",
	"crate_packer": "Упаковщик «Дюжина»", "press": "Пресс-давильня",
	"icehouse": "Ледник", "crusher": "Крупорушка", "mash_tun": "Заторный чан",
}

## Шторм: 6 логических инструментов, два самых используемых ломаются.
## «Сухарорезка» встроена в печь, поэтому её поломка = поломка печи.
const STORM_TOOLS: Array[String] = ["oven", "boiler", "barrel", "bottling", "labels", "cutter"]
const STORM_TOOL_STATION := {
	"oven": "stepan_oven_01", "boiler": "stepan_boiler_01", "barrel": "stepan_barrel_01",
	"bottling": "stepan_bottling_01", "labels": "stepan_labels_01", "cutter": "stepan_oven_01",
}
const STATION_TOOL := {
	"stepan_oven_01": "oven", "stepan_boiler_01": "boiler", "stepan_barrel_01": "barrel",
	"stepan_bottling_01": "bottling", "stepan_labels_01": "labels",
}

## Цены покупки у деда Ефима и дневные лимиты хутора.
const EFIM_MILK_PRICE := 10
const EFIM_MILK_LIMIT := 2
const EFIM_GINGER_PRICE := 25
const EFIM_GINGER_LIMIT := 1
const APIARY_HONEY_LIMIT := 1
const APIARY_HONEY_LIMIT_MACHINE := 2


static func _flag(name: String) -> bool:
	return bool(WorldState.quest_flags.get(name, false))


# ---------------------------------------------------------------------------
# Открытие хутора и чертежей
# ---------------------------------------------------------------------------

static func is_open() -> bool:
	return _flag(OPEN_FLAG)


## Вызывается из valley при старте/смене состояния: как только закрыт Акт III,
## хутор открыт, а все 10 чертежей хуторских станков попадают в known.
static func ensure_unlocked() -> bool:
	if not is_open():
		return false
	if _flag(BLUEPRINTS_FLAG):
		return false
	WorldState.quest_flags[BLUEPRINTS_FLAG] = true
	var added := 0
	for mid in MACHINE_IDS:
		var bp_id := "bp_%s" % mid
		if Registry.get_blueprint(bp_id) == null:
			continue
		if not (WorldState.blueprints_known as Array).has(bp_id):
			WorldState.blueprints_known.append(bp_id)
			added += 1
	if added > 0:
		EventBus.notification.emit("Дед Ефим открыл чертежи хуторских станков: %d" % added)
	return added > 0


static func machine_built(machine_id: String) -> bool:
	return (WorldState.machines_built as Array).has(machine_id)


static func blueprint_ids() -> Array[String]:
	var out: Array[String] = []
	for mid in MACHINE_IDS:
		out.append("bp_%s" % mid)
	return out


# ---------------------------------------------------------------------------
# Дневные лимиты (молоко/имбирь у Ефима, мёд с пасеки)
# ---------------------------------------------------------------------------

static func _sync_daily() -> Dictionary:
	var day := WorldState.day
	if int(WorldState.quest_flags.get(DAILY_DAY_KEY, -1)) != day:
		WorldState.quest_flags[DAILY_DAY_KEY] = day
		WorldState.quest_flags[DAILY_KEY] = {}
	var raw: Variant = WorldState.quest_flags.get(DAILY_KEY, {})
	if not (raw is Dictionary):
		raw = {}
		WorldState.quest_flags[DAILY_KEY] = raw
	return raw


static func daily_used(key: String) -> int:
	var d := _sync_daily()
	return int(d.get(key, 0))


static func daily_left(key: String, limit: int) -> int:
	return maxi(0, limit - daily_used(key))


## Списать 1 из дневного лимита; false — лимит исчерпан.
static func use_daily(key: String, limit: int) -> bool:
	var d := _sync_daily()
	var used := int(d.get(key, 0))
	if used >= limit:
		return false
	d[key] = used + 1
	WorldState.quest_flags[DAILY_KEY] = d
	return true


static func efim_milk_left() -> int:
	return daily_left("milk", EFIM_MILK_LIMIT)


static func efim_ginger_left() -> int:
	return daily_left("ginger", EFIM_GINGER_LIMIT)


static func honey_limit() -> int:
	return APIARY_HONEY_LIMIT_MACHINE if machine_built("honey_extractor") else APIARY_HONEY_LIMIT


static func honey_left() -> int:
	return daily_left("honey", honey_limit())


# ---------------------------------------------------------------------------
# Ящики, кеги и «Дюжина»
# ---------------------------------------------------------------------------

static func is_sort(sort: String) -> bool:
	return SORT_BOTTLES.has(sort)


static func bottle_for_sort(sort: String) -> String:
	return String(SORT_BOTTLES.get(sort, ""))


## Сорт по предмету-бутылке/ящику/кеге; "" — не квас.
static func sort_of(item_id: String) -> String:
	for sort in SORT_BOTTLES:
		if String(SORT_BOTTLES[sort]) == item_id:
			return String(sort)
	for prefix in ["crate_", "keg_"]:
		if item_id.begins_with(prefix):
			var sort2 := item_id.trim_prefix(prefix)
			if SORT_BOTTLES.has(sort2):
				return sort2
	return ""


static func crate_item(sort: String) -> String:
	return "crate_%s" % sort


static func keg_item(sort: String) -> String:
	return "keg_%s" % sort


static func is_crate(item_id: String) -> bool:
	return item_id.begins_with("crate_") and SORT_BOTTLES.has(item_id.trim_prefix("crate_"))


static func is_keg(item_id: String) -> bool:
	return item_id.begins_with("keg_") and SORT_BOTTLES.has(item_id.trim_prefix("keg_"))


static func is_ageable(item_id: String) -> bool:
	if not (is_crate(item_id) or is_keg(item_id) or bottle_for_sort(sort_of(item_id)) == item_id):
		return false
	return is_sort(sort_of(item_id))


## Дать предметы игроку (руки/тачка/пикап/физпропы рядом); без дерева — в запас.
static func give(tree: SceneTree, origin: Vector3, item_id: String, qty: int = 1) -> void:
	if qty <= 0 or item_id.is_empty():
		return
	if tree != null and ItemAccessScript.get_player(tree) != null:
		ItemAccessScript.give_near(tree, origin, item_id, qty, true)
	else:
		WorldState.apply_intent({"action": "add_item", "item_id": item_id, "qty": qty})


## Упаковка ящика «Дюжина»: 12 бутылок одного сорта → crate_<sort>.
static func pack_crate(sort: String, tree: SceneTree, origin: Vector3) -> Dictionary:
	var bottle := bottle_for_sort(sort)
	if bottle.is_empty():
		return {"ok": false, "error": "sort"}
	if not StoryQuestsScript.has_items(tree, origin, {bottle: 12}):
		return {"ok": false, "error": "not_enough",
			"missing": StoryQuestsScript.missing_text(tree, origin, {bottle: 12})}
	if not StoryQuestsScript.consume_items(tree, origin, {bottle: 12}):
		return {"ok": false, "error": "not_enough"}
	var out_id := crate_item(sort)
	give(tree, origin, out_id, 1)
	return {"ok": true, "item_id": out_id, "sort": sort}


## Кеговая установка: 12 бутылок сорта (+ пустая кега, если установка не собрана)
## → keg_<sort>.
static func fill_keg(sort: String, tree: SceneTree, origin: Vector3,
		need_empty := true) -> Dictionary:
	var bottle := bottle_for_sort(sort)
	if bottle.is_empty():
		return {"ok": false, "error": "sort"}
	var req := {bottle: 12}
	if need_empty:
		req["empty_keg"] = 1
	if not StoryQuestsScript.has_items(tree, origin, req):
		return {"ok": false, "error": "not_enough",
			"missing": StoryQuestsScript.missing_text(tree, origin, req)}
	if not StoryQuestsScript.consume_items(tree, origin, req):
		return {"ok": false, "error": "not_enough"}
	var out_id := keg_item(sort)
	give(tree, origin, out_id, 1)
	return {"ok": true, "item_id": out_id, "sort": sort}


## Сорта, для которых рядом есть хотя бы 12 бутылок (для выбора в станциях).
static func available_bulk_sorts(tree: SceneTree, origin: Vector3) -> Array[String]:
	var out: Array[String] = []
	for sort in SORT_ORDER:
		var bottle := bottle_for_sort(sort)
		if bottle.is_empty() or tree == null:
			continue
		if StoryQuestsScript.count_items(tree, origin, bottle) >= 12:
			out.append(sort)
	return out


# ---------------------------------------------------------------------------
# Погреб: выдержка кваса
# ---------------------------------------------------------------------------

static func _cellar() -> Dictionary:
	var raw: Variant = WorldState.quest_flags.get(CELLAR_KEY, {})
	if not (raw is Dictionary):
		raw = {}
		WorldState.quest_flags[CELLAR_KEY] = raw
	return raw


static func _aged() -> Dictionary:
	var raw: Variant = WorldState.quest_flags.get(AGED_KEY, {})
	if not (raw is Dictionary):
		raw = {}
		WorldState.quest_flags[AGED_KEY] = raw
	return raw


## Заложить items словарём {item_id: qty} в погреб (выдержка с текущего дня).
static func cellar_put(items: Dictionary) -> int:
	var cellar := _cellar()
	var put := 0
	for raw_id in items:
		var item_id := String(raw_id)
		var qty := int(items[raw_id])
		if qty <= 0 or not is_ageable(item_id):
			continue
		var entry: Dictionary = cellar.get(item_id, {})
		var have := int(entry.get("qty", 0))
		if have > 0:
			# Если прежняя партия уже готова — она остаётся готовой; новая добавляется
			# с сегодняшним днём (срок считается по самой молодой бутылке).
			var placed := int(entry.get("day", WorldState.day))
			if _is_ripe_day(placed):
				# Старую готовую партию не смешиваем: игрок сначала забирает её.
				continue
			cellar[item_id] = {"qty": have + qty, "day": placed}
		else:
			cellar[item_id] = {"qty": qty, "day": WorldState.day}
		put += qty
	WorldState.quest_flags[CELLAR_KEY] = cellar
	return put


static func _is_ripe_day(placed_day: int) -> bool:
	return WorldState.day - placed_day >= AGING_DAYS


static func cellar_ripe(item_id: String) -> bool:
	var cellar := _cellar()
	return cellar.has(item_id) and _is_ripe_day(int((cellar[item_id] as Dictionary).get("day", 0)))


static func cellar_days_left(item_id: String) -> int:
	var cellar := _cellar()
	if not cellar.has(item_id):
		return 0
	return maxi(0, AGING_DAYS - (WorldState.day - int((cellar[item_id] as Dictionary).get("day", 0))))


static func cellar_qty(item_id: String) -> int:
	var cellar := _cellar()
	return int((cellar.get(item_id, {}) as Dictionary).get("qty", 0))


## Забрать всё, что лежит в погребе по item_id; созревшее получает бонус цены.
static func cellar_take(item_id: String, tree: SceneTree, origin: Vector3) -> Dictionary:
	var cellar := _cellar()
	if not cellar.has(item_id):
		return {"ok": false, "error": "empty"}
	var entry: Dictionary = cellar[item_id]
	var qty := int(entry.get("qty", 0))
	if qty <= 0:
		cellar.erase(item_id)
		return {"ok": false, "error": "empty"}
	var aged := _is_ripe_day(int(entry.get("day", 0)))
	cellar.erase(item_id)
	WorldState.quest_flags[CELLAR_KEY] = cellar
	give(tree, origin, item_id, qty)
	if aged:
		var aged_map := _aged()
		aged_map[item_id] = int(aged_map.get(item_id, 0)) + qty
		WorldState.quest_flags[AGED_KEY] = aged_map
	return {"ok": true, "qty": qty, "aged": aged}


## Сколько выдержанных единиц item_id ждёт продажи.
static func aged_count(item_id: String) -> int:
	return int(_aged().get(item_id, 0))


## Списать одну выдержанную единицу при продаже; true — цена ×AGED_MULTIPLIER.
static func consume_aged(item_id: String) -> bool:
	var aged_map := _aged()
	var left := int(aged_map.get(item_id, 0))
	if left <= 0:
		return false
	if left == 1:
		aged_map.erase(item_id)
	else:
		aged_map[item_id] = left - 1
	WorldState.quest_flags[AGED_KEY] = aged_map
	return true


# ---------------------------------------------------------------------------
# Счётчики использования станков и шторм
# ---------------------------------------------------------------------------

static func _use_key(tool: String) -> String:
	return "use_%s" % tool


static func note_use(tool: String) -> void:
	var key := _use_key(tool)
	WorldState.quest_flags[key] = int(WorldState.quest_flags.get(key, 0)) + 1


static func tool_uses(tool: String) -> int:
	return int(WorldState.quest_flags.get(_use_key(tool), 0))


## Два самых используемых инструмента из 6; возвращает id станций для поломки
## (сухарорезка ломается вместе с печью; при равенстве — печь и котёл).
static func pick_storm_stations() -> Array[String]:
	var order: Array = []
	for tool in STORM_TOOLS:
		order.append({"tool": tool, "uses": tool_uses(tool), "idx": STORM_TOOLS.find(tool)})
	order.sort_custom(func(a, b):
		if int(a["uses"]) == int(b["uses"]):
			return int(a["idx"]) < int(b["idx"])
		return int(a["uses"]) > int(b["uses"]))
	var out: Array[String] = []
	for raw in order:
		var station := String(STORM_TOOL_STATION.get(String((raw as Dictionary)["tool"]), ""))
		if station.is_empty() or out.has(station):
			continue
		out.append(station)
		if out.size() >= 2:
			break
	if out.is_empty():
		out = ["stepan_oven_01", "stepan_boiler_01"]
	elif out.size() == 1:
		var fallback := "stepan_boiler_01" if out[0] != "stepan_boiler_01" else "stepan_oven_01"
		out.append(fallback)
	return out


# ---------------------------------------------------------------------------
# Новые сорта: ингредиент и доступность
# ---------------------------------------------------------------------------

static func ingredient_for_sort(sort: String) -> String:
	return String(SORT_INGREDIENT.get(sort, ""))


## Доступен ли новый сорт к закваске (хутор открыт и ингредиент есть рядом).
static func sort_available(sort: String, tree: SceneTree, origin: Vector3) -> bool:
	if not NEW_SORTS.has(sort):
		return sort == "legend" or sort == "classic" or sort == "okroshka"
	if not is_open():
		return false
	var item := ingredient_for_sort(sort)
	return StoryQuestsScript.count_items(tree, origin, item) > 0
