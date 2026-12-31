class_name HutorStation
extends StationInteractable
## Универсальный станок хутора (открывается с Акта III). Один скрипт на все 12
## точек: kind задаёт поведение, визуал и коллайдер.
##   * dryer, smokehouse, crusher, cheese_dairy, press, mash_tun — мгновенная
##     переработка предметов; собранный на верстаке станок даёт +1 к выходу
##     (кроме пресса/сыроварни — там свои правила, см. ниже).
##   * honey_extractor — мини-игра «Дымок и соты» (дневной лимит мёда); взрыв
##     3D-процесса ломает медогонку до ремонта 1 доска + 1 ткань.
##   * crate_packer — «Упаковка дюжины»: 12 бутылок сорта → ящик; собранный
##     станок упаковывает сразу, без мини-игры. Взрыв процесса ломает
##     упаковщик до ремонта 1 доска + 1 верёвка, бутылки дюжины бьются.
##   * keg_station — 12 бутылок (+ пустая кега, если установка не собрана) → кега.
##   * cellar — погреб: закладка до 6 бутылок и выдержка 2 дня.
##   * rubble — завал: мини-игра «Разбор завала», после — доски и лом один раз.
##     Не ломается: таймаут/уход — штатный fail/ok без взрыва.
## Станции хутора штормом не ломаются (их нет в STORM_TOOL_STATION).

const HutorScript := preload("res://core/hutor.gd")
const SmokyHoneyScript := preload("res://ui/minigames/smoky_honey_minigame.gd")
const PackingDozenScript := preload("res://ui/minigames/packing_dozen_minigame.gd")
const ClearingRubbleScript := preload("res://ui/minigames/clearing_rubble_minigame.gd")

const RYE_GRAIN := "rye_grain"
const DRIED_MALT := "dried_malt"
const SMOKED_MALT := "smoked_malt"
const MILK := "milk"
const CHEESE := "cheese"
const HONEY := "honey"
const BERRY_JUICE := "berry_juice"
const HERB_JUICE := "herb_juice"
const CRUSHED_GRAIN := "crushed_grain"
const WATER_BUCKET := "water_bucket"
const WORT_BUCKET := "wort_bucket"
const FOREST_BERRIES := "forest_berries"
const WILD_HERBS := "wild_herbs"
const SCRAP_METAL := "scrap_metal"
const BOARDS := "boards"

const RUBBLE_FLAG := "hutor_rubble_cleared"
const HOT_WORT_TEMP := 28.0
const COOL_WORT_TEMP := 18.0
const CELLAR_MAX_PUT := 6
const DOZEN := 12

## Поломка от взрыва 3D-процесса (не шторм): у каждого kind свой ремонт.
## Хранится в payload станка рядом с broken (BREAKDOWN_REASON).
const SMOKY_BREAKDOWN_COST := {"boards": 1, "cloth": 1}
const PACKING_BREAKDOWN_COST := {"boards": 1, "rope": 1}
const BREAKDOWN_REASON := "burnout"
## Лимит 3D-процесса по умолчанию (упаковка/завал — 45 с).
const DEFAULT_PROCESS_TIME := 45.0

## Тип точки хутора: dryer, smokehouse, honey_extractor, cheese_dairy,
## keg_station, crate_packer, press, icehouse, crusher, mash_tun, cellar, rubble.
@export var kind: String = ""

## Выбранный сорт для кеговой, упаковки и погреба ([R] переключает по кругу).
var selected_sort: String = "classic"
var _packing_sort: String = ""
var _rubble_visual: Node3D = null
## Центр короба-коллайдера по X/Z (базовый _build_box_collider знает только offset_y).
var _collider_center := Vector3.ZERO


func _ready() -> void:
	_setup_collider()
	super._ready()
	if _collider_center != Vector3.ZERO:
		var col := get_node_or_null("Collision") as CollisionShape3D
		if col != null:
			col.position = _collider_center
	_build_visual()
	if kind == "rubble":
		refresh_cleared()
	if kind == "honey_extractor" or kind == "crate_packer":
		EventBus.game_loaded.connect(_refresh_broken_visual)
		EventBus.station_changed.connect(_on_station_changed)
		_refresh_broken_visual()


func _set_box(size: Vector3, center: Vector3) -> void:
	collider_size = size
	collider_offset_y = center.y
	_collider_center = center


## Коллайдер под силуэт станка (до super._ready, где он создаётся). Размер и
## центр — по AABB модели (dev_tools/model_shots) + 4–6 см запаса; верх — по
## высоте станка, низ на земле.
func _setup_collider() -> void:
	match kind:
		"dryer":
			_set_box(Vector3(1.42, 2.30, 1.04), Vector3(0.06, 1.15, -0.05))
		"smokehouse":
			_set_box(Vector3(1.52, 2.62, 1.52), Vector3(-0.03, 1.31, 0.02))
		"honey_extractor":
			_set_box(Vector3(1.80, 1.50, 1.08), Vector3(-0.10, 0.75, 0.12))
		"cheese_dairy":
			_set_box(Vector3(1.66, 1.86, 1.32), Vector3(0.0, 0.93, 0.05))
		"keg_station":
			_set_box(Vector3(2.46, 1.42, 0.96), Vector3(-0.27, 0.71, 0.0))
		"crate_packer":
			_set_box(Vector3(1.80, 1.70, 0.90), Vector3(0.0, 0.85, 0.02))
		"press":
			_set_box(Vector3(1.20, 1.90, 1.00), Vector3(0.0, 0.95, 0.10))
		"icehouse":
			_set_box(Vector3(2.00, 1.56, 1.20), Vector3(0.02, 0.78, 0.02))
		"crusher":
			_set_box(Vector3(1.35, 1.58, 1.12), Vector3(0.03, 0.79, 0.07))
		"mash_tun":
			_set_box(Vector3(1.48, 2.28, 1.48), Vector3(0.0, 1.14, 0.0))
		"cellar":
			_set_box(Vector3(1.66, 1.88, 1.52), Vector3(0.0, 0.94, 0.08))
		"rubble":
			_set_box(Vector3(1.52, 1.02, 1.34), Vector3(-0.01, 0.51, 0.04))


# ---------------------------------------------------------------------------
# Подсказки и действия
# ---------------------------------------------------------------------------

func get_prompt(_player: Node) -> String:
	if _minigame is Minigame3DBase and _minigame.is_open():
		return (_minigame as Minigame3DBase).prompt_text()
	if _busy or _minigame != null:
		return "…"
	if is_broken():
		return repair_prompt()
	match kind:
		"dryer":
			if not has_input(RYE_GRAIN, 2):
				return "[E] Сушилка: нужно 2 зерна ржи"
			return "[E] Сушилка: насушить солод (%d)" % (2 + _bonus("dryer"))
		"smokehouse":
			if not has_input(DRIED_MALT, 2):
				return "[E] Коптильня: нужно 2 сушёных солода"
			return "[E] Коптильня: закоптить солод (%d)" % (2 + _bonus("smokehouse"))
		"honey_extractor":
			return "[E] Дымок и соты: собрать мёд (осталось %d сегодня)" % HutorScript.honey_left()
		"cheese_dairy":
			if not has_input(MILK, 2):
				return "[E] Сыроварня: нужно 2 молока"
			return "[E] Сыроварня: сварить сыр (%d)" % (1 + _bonus("cheese_dairy"))
		"keg_station":
			var extra := "" if HutorScript.machine_built("keg_station") else " + пустая кега"
			return "[E] Кеговая: налить кегу «%s» (12 бут.%s)" % [_sort_title(selected_sort), extra]
		"crate_packer":
			return "[E] Упаковка «Дюжина»: ящик «%s» (12 бут.)" % _sort_title(selected_sort)
		"press":
			if has_input(FOREST_BERRIES, 2):
				return "[E] Пресс: выжать ягодный сок (2 ягоды → %d)" % (1 + _bonus("press"))
			if has_input(WILD_HERBS, 2):
				return "[E] Пресс: выжать травяной сок (2 пучка трав → %d)" % (1 + _bonus("press"))
			return "[E] Пресс: нужны 2 ягоды или 2 пучка трав"
		"icehouse":
			if _wort_hot():
				return "[E] Остудить сусло льдом"
			return "Ледник: холод для молока, сыра и мёда"
		"crusher":
			if not has_input(RYE_GRAIN, 2):
				return "[E] Крупорушка: нужно 2 зерна ржи"
			return "[E] Крупорушка: дробить зерно (%d)" % (2 + _bonus("crusher"))
		"mash_tun":
			if not has_input(CRUSHED_GRAIN, 1):
				return "[E] Заторный чан: нужно дроблёное зерно"
			if not has_input(WATER_BUCKET, 1):
				return "[E] Заторный чан: нужно ведро воды"
			return "[E] Заторный чан: затереть сусло (%d)" % (1 + _bonus("mash_tun"))
		"cellar":
			return _cellar_prompt()
		"rubble":
			if _rubble_cleared():
				return ""
			return "[E] Разобрать завал"
	return ""


func get_alt_prompt(_player: Node) -> String:
	if is_broken():
		return ""
	match kind:
		"keg_station":
			return "[R] Сорт кеги: %s" % _sort_title(selected_sort)
		"crate_packer":
			return "[R] Сорт ящика: %s" % _sort_title(selected_sort)
		"cellar":
			return "[R] Сорт погреба: %s" % _sort_title(selected_sort)
	return ""


func alt_interact(_player: Node) -> void:
	if is_broken() or _busy or _minigame != null:
		return
	if kind not in ["keg_station", "crate_packer", "cellar"]:
		return
	var index := HutorScript.SORT_ORDER.find(selected_sort)
	selected_sort = HutorScript.SORT_ORDER[(index + 1) % HutorScript.SORT_ORDER.size()]
	var label := "Сорт кеги"
	if kind == "crate_packer":
		label = "Сорт ящика"
	elif kind == "cellar":
		label = "Сорт погреба"
	EventBus.notification.emit("%s: %s" % [label, _sort_title(selected_sort)])


func interact(player: Node) -> void:
	if _busy or _minigame != null:
		return
	if is_broken():
		repair_broken()
		return
	match kind:
		"dryer":
			_process_malt(RYE_GRAIN, 2, DRIED_MALT, "dryer", "Сушилка: солод готов")
		"smokehouse":
			_process_malt(DRIED_MALT, 2, SMOKED_MALT, "smokehouse", "Коптильня: копчёный солод готов")
		"honey_extractor":
			if HutorScript.honey_left() <= 0:
				EventBus.notification.emit("Пчёлы уже отдали мёд сегодня — приходи завтра")
				return
			super.interact(player)
		"cheese_dairy":
			_process_milk()
		"keg_station":
			_process_keg()
		"crate_packer":
			_process_crate(player)
		"press":
			_process_press()
		"icehouse":
			_process_icehouse()
		"crusher":
			_process_malt(RYE_GRAIN, 2, CRUSHED_GRAIN, "crusher", "Крупорушка: зерно дроблено")
		"mash_tun":
			_process_mash_tun()
		"cellar":
			_process_cellar()
		"rubble":
			if _rubble_cleared():
				return
			super.interact(player)
		_:
			EventBus.notification.emit("Станок хутора ещё не готов")


# ---------------------------------------------------------------------------
# Мгновенная переработка
# ---------------------------------------------------------------------------

func _bonus(machine_id: String) -> int:
	return 1 if HutorScript.machine_built(machine_id) else 0


func _process_malt(input_id: String, need: int, output_id: String, machine_id: String,
		toast: String) -> void:
	if not has_input(input_id, need):
		EventBus.notification.emit("%s: нужно %d × %s" % [
			String(toast).get_slice(":", 0), need, StoryQuestsScript.item_name(input_id)])
		return
	if not take_input(input_id, need):
		return
	var qty := 2 + _bonus(machine_id)
	give_output(output_id, qty)
	EventBus.notification.emit("%s (+%d)" % [toast, qty])


func _process_milk() -> void:
	if not has_input(MILK, 2):
		EventBus.notification.emit("Сыроварня: нужно 2 молока")
		return
	if not take_input(MILK, 2):
		return
	var qty := 1 + _bonus("cheese_dairy")
	give_output(CHEESE, qty)
	EventBus.notification.emit("Сыроварня: сыр готов (+%d)" % qty)


func _process_press() -> void:
	var output_id := ""
	var title := ""
	if has_input(FOREST_BERRIES, 2):
		if not take_input(FOREST_BERRIES, 2):
			return
		output_id = BERRY_JUICE
		title = "ягодный сок"
	elif has_input(WILD_HERBS, 2):
		if not take_input(WILD_HERBS, 2):
			return
		output_id = HERB_JUICE
		title = "травяной сок"
	else:
		EventBus.notification.emit("Нужны 2 ягоды или 2 пучка трав")
		return
	var qty := 1 + _bonus("press")
	give_output(output_id, qty)
	EventBus.notification.emit("Пресс: %s готов (+%d)" % [title, qty])


func _process_icehouse() -> void:
	if _wort_hot():
		WorldState.batch_quality["wort_temp"] = COOL_WORT_TEMP
		EventBus.notification.emit("Ледник остудил сусло: 18 °C — можно в бочку")
	else:
		EventBus.notification.emit("Ледник: молоко, сыр и мёд хранятся в холоде")


func _wort_hot() -> bool:
	return float(WorldState.batch_quality.get("wort_temp", 0.0)) > HOT_WORT_TEMP


func _process_mash_tun() -> void:
	if not has_input(CRUSHED_GRAIN, 1):
		EventBus.notification.emit("Заторный чан: нужно дроблёное зерно")
		return
	if not has_input(WATER_BUCKET, 1):
		EventBus.notification.emit("Заторный чан: нужно ведро воды")
		return
	if not take_input(CRUSHED_GRAIN, 1):
		return
	if not take_input(WATER_BUCKET, 1):
		give_output(CRUSHED_GRAIN, 1)
		return
	var qty := 1 + _bonus("mash_tun")
	give_output(WORT_BUCKET, qty)
	EventBus.notification.emit("Заторный чан: сусло готово (+%d)" % qty)


# ---------------------------------------------------------------------------
# Кеги, ящики, погреб
# ---------------------------------------------------------------------------

func _process_keg() -> void:
	var need_empty := not HutorScript.machine_built("keg_station")
	var result := HutorScript.fill_keg(selected_sort, _item_tree(), _item_origin(), need_empty)
	if bool(result.get("ok", false)):
		EventBus.notification.emit("Кега «%s» готова" % _sort_title(selected_sort))
	else:
		_emit_pack_error(result)


func _process_crate(player: Node) -> void:
	var bottle := HutorScript.bottle_for_sort(selected_sort)
	if StoryQuestsScript.count_items(_item_tree(), _item_origin(), bottle) < DOZEN:
		_emit_missing_bottles()
		return
	if HutorScript.machine_built("crate_packer"):
		_pack_crate_now()
		return
	super.interact(player)


func _pack_crate_now() -> void:
	var result := HutorScript.pack_crate(selected_sort, _item_tree(), _item_origin())
	if bool(result.get("ok", false)):
		EventBus.notification.emit("Ящик «%s» собран" % _sort_title(selected_sort))
	else:
		_emit_pack_error(result)


func _emit_missing_bottles() -> void:
	var bottle := HutorScript.bottle_for_sort(selected_sort)
	var missing := StoryQuestsScript.missing_text(_item_tree(), _item_origin(), {bottle: DOZEN})
	EventBus.notification.emit("Не хватает: %s" % missing)


func _emit_pack_error(result: Dictionary) -> void:
	var missing := String(result.get("missing", ""))
	if not missing.is_empty():
		EventBus.notification.emit("Не хватает: %s" % missing)
	elif String(result.get("error", "")) == "sort":
		EventBus.notification.emit("Неизвестный сорт кваса")
	else:
		EventBus.notification.emit("Не хватает бутылок")


func _cellar_prompt() -> String:
	var item := HutorScript.bottle_for_sort(selected_sort)
	var qty := HutorScript.cellar_qty(item)
	if qty > 0:
		if HutorScript.cellar_ripe(item):
			return "[E] Забрать из погреба: «%s» (%d бут., выдержан)" % [
				_sort_title(selected_sort), qty]
		return "[E] Погреб: «%s» — осталось дней %d" % [
			_sort_title(selected_sort), HutorScript.cellar_days_left(item)]
	return "[E] Погреб: заложить «%s» (до 6 бут.)" % _sort_title(selected_sort)


func _process_cellar() -> void:
	var item := HutorScript.bottle_for_sort(selected_sort)
	var tree := _item_tree()
	var origin := _item_origin()
	if HutorScript.cellar_qty(item) > 0:
		if HutorScript.cellar_ripe(item):
			var result := HutorScript.cellar_take(item, tree, origin)
			if bool(result.get("ok", false)):
				EventBus.notification.emit("Выдержанный квас «%s»: +%d бут. (к цене +27%%)" % [
					_sort_title(selected_sort), int(result.get("qty", 0))])
		else:
			EventBus.notification.emit("Выдержка: осталось дней %d" % HutorScript.cellar_days_left(item))
		return
	var have := StoryQuestsScript.count_items(tree, origin, item)
	if have <= 0:
		EventBus.notification.emit("Погреб: нет бутылок «%s» для закладки" % _sort_title(selected_sort))
		return
	var count := mini(CELLAR_MAX_PUT, have)
	if not StoryQuestsScript.consume_items(tree, origin, {item: count}):
		return
	var put := HutorScript.cellar_put({item: count})
	if put > 0:
		EventBus.notification.emit("Заложено на выдержку: %d бут. «%s» (2 дня)" % [
			put, _sort_title(selected_sort)])


# ---------------------------------------------------------------------------
# Поломка от взрыва 3D-процесса (медогонка, упаковщик) и её ремонт
# ---------------------------------------------------------------------------

## Станок сломан именно взрывом 3D-процесса (у шторма broken_reason пуст).
func is_burnout_broken() -> bool:
	if not is_broken() or not Ids.is_valid_id(station_id):
		return false
	var payload: Variant = WorldState.get_station(station_id).get("payload", {})
	return payload is Dictionary and String((payload as Dictionary).get("broken_reason", "")) == BREAKDOWN_REASON


## Стоимость ремонта после взрыва процесса; {} — этот kind процессом не ломается.
func breakdown_cost() -> Dictionary:
	if kind == "honey_extractor":
		return SMOKY_BREAKDOWN_COST
	if kind == "crate_packer":
		return PACKING_BREAKDOWN_COST
	return {}


func _breakdown_name() -> String:
	return "упаковщик" if kind == "crate_packer" else "медогонку"


func _breakdown_cost_text() -> String:
	return "1 доска, 1 верёвка" if kind == "crate_packer" else "1 доска, 1 ткань"


func repair_cost_text() -> String:
	if is_burnout_broken():
		return _breakdown_cost_text()
	return super.repair_cost_text()


func repair_prompt() -> String:
	if is_burnout_broken():
		var missing := StoryQuestsScript.missing_text(_item_tree(), _item_origin(), breakdown_cost())
		if missing.is_empty():
			return "[E] Починить %s — %s" % [_breakdown_name(), _breakdown_cost_text()]
		return "[E] Починить %s (нужно: %s)" % [_breakdown_name(), missing]
	return super.repair_prompt()


func repair_broken() -> bool:
	if is_burnout_broken():
		var cost := breakdown_cost()
		if not StoryQuestsScript.consume_items(_item_tree(), _item_origin(), cost):
			EventBus.notification.emit("Для починки не хватает: %s" % StoryQuestsScript.missing_text(
				_item_tree(), _item_origin(), cost))
			return false
		WorldState.apply_intent({
			"action": "set_station",
			"station_id": station_id,
			"data": {"payload": {"broken": false, "broken_reason": ""}},
		})
		EventBus.notification.emit("Упаковщик починен." if kind == "crate_packer" else "Медогонка починена.")
		StoryQuestsScript.check_storm_done()
		return true
	return super.repair_broken()


## Взрыв 3D-процесса. Медогонка сырья не берёт (только дневной лимит — он
## тратится на успехе), поэтому просто ломается; у упаковщика бьётся дюжина
## бутылок выбранного сорта. Завал не ломается (исключение, см. класс игры).
func _on_process_broken(_info: Dictionary) -> void:
	if kind == "honey_extractor":
		_mark_broken("Медогонка сломалась! Починить: 1 доска, 1 ткань")
	elif kind == "crate_packer":
		_burn_pack_bottles()
		_mark_broken("Упаковщик сломался! Починить: 1 доска, 1 верёвка")


func _mark_broken(toast: String) -> void:
	WorldState.apply_intent({
		"action": "set_station",
		"station_id": station_id,
		"data": {"payload": {"broken": true, "broken_reason": BREAKDOWN_REASON}},
	})
	EventBus.notification.emit(toast)


## Упаковщик держал дюжину бутылок сорта, который упаковывал, — они бьются.
func _burn_pack_bottles() -> void:
	var sort := _packing_sort if not _packing_sort.is_empty() else selected_sort
	var bottle := HutorScript.bottle_for_sort(sort)
	var burned := mini(DOZEN, count_input(bottle))
	if burned > 0:
		take_input(bottle, burned)


func _on_station_changed(id: String) -> void:
	if id == station_id:
		_refresh_broken_visual()


func _refresh_broken_visual() -> void:
	Minigame3DBase.apply_broken_visual(self, is_broken())


func world_pin_anchor() -> Vector3:
	match kind:
		"honey_extractor":
			return to_global(Vector3(0.0, 2.0, 0.55))
		"crate_packer":
			return to_global(Vector3(0.0, 2.3, 0.45))
		"rubble":
			return to_global(Vector3(0.0, 1.7, 0.35))
	return super.world_pin_anchor()


# ---------------------------------------------------------------------------
# Мини-игры (штатный путь StationInteractable)
# ---------------------------------------------------------------------------

func _build_minigame(_player: Node) -> MinigameBase:
	match kind:
		"honey_extractor":
			return SmokyHoneyScript.new()
		"crate_packer":
			var bottle := HutorScript.bottle_for_sort(selected_sort)
			if StoryQuestsScript.count_items(_item_tree(), _item_origin(), bottle) < DOZEN:
				_emit_missing_bottles()
				return null
			_packing_sort = selected_sort
			return PackingDozenScript.new()
		"rubble":
			return ClearingRubbleScript.new()
	return null


## Контекст 3D-процесса: заголовок, лимит времени и (упаковке) сорт дюжины.
func _make_context(player: Node) -> Dictionary:
	var ctx := super._make_context(player)
	match kind:
		"honey_extractor":
			ctx["title"] = "Дымок и соты"
			ctx["time_limit"] = _script_time_limit(SmokyHoneyScript)
		"crate_packer":
			ctx["title"] = "Упаковка дюжины"
			ctx["time_limit"] = DEFAULT_PROCESS_TIME
			ctx["sort"] = _packing_sort if not _packing_sort.is_empty() else selected_sort
		"rubble":
			ctx["title"] = "Разбор завала"
			ctx["time_limit"] = DEFAULT_PROCESS_TIME
	return ctx


## TIME_LIMIT из скрипта мини-игры; пока его нет (2D-класс) — общий лимит.
static func _script_time_limit(script: Script) -> float:
	var value: Variant = script.get_script_constant_map().get("TIME_LIMIT", DEFAULT_PROCESS_TIME)
	return float(value)


func _apply_minigame_result(result: Dictionary) -> void:
	match kind:
		"honey_extractor":
			var quality := clampf(float(result.get("quality", 1.0)), 0.0, 1.0)
			HutorScript.use_daily("honey", HutorScript.honey_limit())
			give_output(HONEY, 1)
			EventBus.notification.emit("Мёд собран: соты целы, качество %d%%" % int(round(quality * 100.0)))
		"crate_packer":
			var sort := _packing_sort if not _packing_sort.is_empty() else selected_sort
			var packed := HutorScript.pack_crate(sort, _item_tree(), _item_origin())
			if bool(packed.get("ok", false)):
				var q := clampf(float(result.get("quality", 1.0)), 0.0, 1.0)
				EventBus.notification.emit("Ящик «%s» собран: качество упаковки %d%%" % [
					_sort_title(sort), int(round(q * 100.0))])
			else:
				_emit_pack_error(packed)
		"rubble":
			# Штатный таймаут/провал (value != "ok") завал не разбирает.
			if String(result.get("value", "ok")) == "ok":
				_clear_rubble()


# ---------------------------------------------------------------------------
# Завал
# ---------------------------------------------------------------------------

func _rubble_cleared() -> bool:
	return bool(WorldState.quest_flags.get(RUBBLE_FLAG, false))


## Спрятать кучу брёвен и выключить коллайдер, если завал уже разобран
## (вызывает и сама станция, и зона хутора при _refresh).
func refresh_cleared() -> void:
	if kind != "rubble":
		return
	var cleared := _rubble_cleared()
	if _rubble_visual != null:
		_rubble_visual.visible = not cleared
	set_meta("hutor_hidden", cleared)
	if cleared:
		collision_layer = 0


func _clear_rubble() -> void:
	WorldState.quest_flags[RUBBLE_FLAG] = true
	refresh_cleared()
	give_output(SCRAP_METAL, 2)
	give_output(BOARDS, 1)
	EventBus.notification.emit("Завал разобран: доски и лом в хозяйстве")
	EventBus.state_changed.emit(RUBBLE_FLAG)


func _sort_title(sort: String) -> String:
	return String(HutorScript.SORT_TITLES.get(sort, sort))


# ---------------------------------------------------------------------------
# Визуал: узнаваемый силуэт каждого станка (KvassModels.Builder)
# ---------------------------------------------------------------------------

func _build_visual() -> void:
	# Карточка зовёт _build_visual до add_child, а _ready — ещё раз: модель уже есть.
	if get_node_or_null("Model") != null:
		return
	var b := KvassModels.Builder.new()
	match kind:
		"dryer":
			_model_dryer(b)
		"smokehouse":
			_model_smokehouse(b)
		"honey_extractor":
			_model_honey(b)
		"cheese_dairy":
			_model_cheese(b)
		"keg_station":
			_model_keg(b)
		"crate_packer":
			_model_crate(b)
		"press":
			_model_press(b)
		"icehouse":
			_model_icehouse(b)
		"crusher":
			_model_crusher(b)
		"mash_tun":
			_model_mash(b)
		"cellar":
			_model_cellar(b)
		"rubble":
			_model_rubble(b)
	if b.verts.is_empty():
		return
	var model := KvassModels._finish(b, "Model")
	add_child(model)
	if kind == "rubble":
		_rubble_visual = model
	if kind == "smokehouse":
		# Дым компактнее и реже, серый полупрозрачный: облачко у колпака,
		# а не белые «кристаллы» на пол-крыши.
		var smoke := AmbientFx.smoke(8)
		smoke.name = "Smoke"
		smoke.position = Vector3(0.24, 2.62, -0.26)
		smoke.amount = 6
		smoke.scale_amount_min = 0.42
		smoke.scale_amount_max = 0.9
		var puff := smoke.mesh as SphereMesh
		if puff != null:
			puff.radius = 0.08
			puff.height = 0.16
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.22, 0.65, 1.0])
		ramp.colors = PackedColorArray([Color(0.52, 0.52, 0.53, 0.0), Color(0.52, 0.52, 0.53, 0.6),
			Color(0.58, 0.58, 0.59, 0.3), Color(0.6, 0.6, 0.61, 0.0)])
		smoke.color_ramp = ramp
		add_child(smoke)


func _model_dryer(b: KvassModels.Builder) -> void:
	# Деревянный сушильный шкаф: цоколь на ножках, каркас с жалюзи-боками,
	# три лотка с травой внутри, тёплый светильник, открытая дверца на правом
	# боку (петли, ручка), дощатая задняя стенка и труба с колпаком.
	for sx: float in [-0.45, 0.45]:
		for sz: float in [-0.25, 0.25]:
			b.box("dark", Vector3(sx, 0.09, sz), Vector3(0.13, 0.18, 0.13))
	for sz: float in [-0.29, 0.29]:
		b.box("oak", Vector3(0.0, 0.12, sz), Vector3(0.76, 0.08, 0.04))
	for sx: float in [-0.45, 0.45]:
		b.box("oak", Vector3(sx, 0.12, 0.0), Vector3(0.04, 0.08, 0.46))
	b.box("dark", Vector3(0.0, 0.19, 0.0), Vector3(1.06, 0.06, 0.70))
	# Каркас: угловые стойки, тёмное нутро (зад и бока).
	for sx: float in [-0.50, 0.50]:
		for sz: float in [-0.33, 0.33]:
			b.box("dark", Vector3(sx, 0.95, sz), Vector3(0.09, 1.50, 0.09))
	b.box("dark", Vector3(0.0, 0.95, -0.295), Vector3(0.92, 1.44, 0.03))
	for sx: float in [-0.46, 0.46]:
		b.box("dark", Vector3(sx, 0.95, 0.0), Vector3(0.03, 1.44, 0.60))
	# Задняя стенка снаружи: вертикальные доски и две поперечные планки.
	for i in 5:
		b.box("pine" if i % 2 == 0 else "oak", Vector3(-0.32 + 0.16 * float(i), 0.95, -0.365),
			Vector3(0.155, 1.44, 0.035))
	for y: float in [0.40, 1.52]:
		b.box("dark", Vector3(0.0, y, -0.392), Vector3(0.94, 0.09, 0.03))
	# Боковые стенки — жалюзи из наклонных плашек поверх тёмного нутра.
	for side: float in [-1.0, 1.0]:
		for i in 6:
			b.box("oak" if i % 2 == 0 else "pine", Vector3(side * 0.50, 0.40 + 0.24 * float(i), 0.0),
				Vector3(0.03, 0.10, 0.64), Vector3(0.0, 0.0, -side * 22.0))
	# Обрамление проёма.
	for sx: float in [-0.44, 0.44]:
		b.box("dark", Vector3(sx, 0.95, 0.335), Vector3(0.09, 1.44, 0.07))
	for y: float in [0.25, 1.65]:
		b.box("dark", Vector3(0.0, y, 0.335), Vector3(0.97, 0.08, 0.07))
	# Три лотка с травой и снопами.
	for i in 3:
		var ty := 0.46 + 0.40 * float(i)
		b.box("oak", Vector3(0.0, ty + 0.02, -0.01), Vector3(0.76, 0.04, 0.52))
		b.box("pine", Vector3(0.0, ty + 0.055, 0.238), Vector3(0.76, 0.07, 0.03))
		for sx: float in [-0.385, 0.385]:
			b.box("oak", Vector3(sx, ty + 0.04, -0.01), Vector3(0.03, 0.07, 0.52))
		var hay := "felt" if i == 0 else "linen"
		b.ball(hay, Vector3(-0.20, ty + 0.085, 0.02), Vector3(0.16, 0.055, 0.17), 6, 3)
		b.ball("linen" if i == 0 else "felt", Vector3(0.03, ty + 0.08, -0.04),
			Vector3(0.13, 0.05, 0.15), 6, 3)
		b.ball(hay, Vector3(0.24, ty + 0.08, 0.04), Vector3(0.12, 0.05, 0.14), 6, 3)
		for k in 3:
			b.cyl("linen", Vector3(-0.27 + 0.25 * float(k), ty + 0.14, 0.16), 0.008, 0.004, 0.15, 5,
				Vector3(18.0, 0.0, -10.0 + 10.0 * float(k)))
	# Тёплый светильник под потолком камеры.
	b.box("iron", Vector3(0.0, 1.585, 0.10), Vector3(0.30, 0.035, 0.09))
	b.box("glow", Vector3(0.0, 1.552, 0.10), Vector3(0.24, 0.035, 0.06))
	# Крыша-козырёк и труба с колпаком.
	b.box("oak", Vector3(0.0, 1.735, 0.0), Vector3(1.20, 0.07, 0.86))
	b.box("dark", Vector3(0.0, 1.795, 0.0), Vector3(1.02, 0.05, 0.68))
	b.cyl("iron", Vector3(0.30, 1.98, -0.14), 0.065, 0.065, 0.36, 8)
	b.cyl("iron", Vector3(0.30, 1.85, -0.14), 0.10, 0.085, 0.09, 8)
	b.cyl("iron", Vector3(0.30, 2.02, -0.14), 0.075, 0.075, 0.04, 8)
	b.cyl("iron", Vector3(0.30, 2.20, -0.14), 0.13, 0.02, 0.08, 8)
	# Дверца распахнута и прижата к правому боку шкафа, чуть развёрнута от него.
	var hinge := Vector3(0.55, 0.0, 0.42)
	var da := deg_to_rad(6.0)
	var dd := Vector3(sin(da), 0.0, -cos(da))
	var dn := Vector3(cos(da), 0.0, sin(da))
	var drot := Vector3(0.0, -da, 0.0)
	var on_door := func(t: float, y: float, off: float) -> Vector3:
		return hinge + dd * t + dn * off + Vector3(0.0, y, 0.0)
	b.box("oak", on_door.call(0.035, 0.95, 0.01), Vector3(0.06, 1.34, 0.07), drot)
	b.box("oak", on_door.call(0.925, 0.95, 0.01), Vector3(0.06, 1.34, 0.07), drot)
	b.box("oak", on_door.call(0.48, 1.60, 0.01), Vector3(0.06, 0.07, 0.90), drot)
	b.box("oak", on_door.call(0.48, 0.30, 0.01), Vector3(0.06, 0.07, 0.90), drot)
	b.box("dark", on_door.call(0.48, 0.95, -0.006), Vector3(0.02, 1.28, 0.86), drot)
	for i in 5:
		b.box("pine" if i % 2 == 0 else "oak", on_door.call(0.48, 0.46 + 0.245 * float(i), 0.03),
			Vector3(0.045, 0.13, 0.82), drot)
	b.box("brass", on_door.call(0.885, 0.97, 0.045), Vector3(0.02, 0.16, 0.07), drot)
	b.box("iron", on_door.call(0.885, 0.97, 0.07), Vector3(0.035, 0.12, 0.035), drot)
	for hy: float in [0.50, 1.40]:
		b.box("iron", on_door.call(0.02, hy, 0.03), Vector3(0.05, 0.11, 0.05), drot)


func _model_smokehouse(b: KvassModels.Builder) -> void:
	# Коптильня-домик: дощатые стены на угловых стойках, двускатная крыша из
	# досок с коньком, дощатая дверь на петлях с кольцом-ручкой (отворена к стене);
	# за ней тёмная камера с решёткой, углями и копчёностями; труба с колпаком,
	# полка с утварью на правом боку, связки трав под правым свесом.
	b.box("dark", Vector3(0.0, 0.07, 0.0), Vector3(1.28, 0.14, 1.12))
	for sx: float in [-0.50, 0.50]:
		for sz: float in [-0.40, 0.40]:
			b.box("dark", Vector3(sx, 0.20, sz), Vector3(0.11, 0.14, 0.11))
	b.box("oak", Vector3(0.0, 0.30, 0.0), Vector3(1.16, 0.06, 1.02))
	# Угловые стойки.
	for sx: float in [-0.53, 0.53]:
		for sz: float in [-0.47, 0.47]:
			b.box("dark", Vector3(sx, 0.79, sz), Vector3(0.09, 0.92, 0.09))
	# Задняя и боковые стены — вертикальные доски (копчёный дуб вперемешку с тёмными).
	for i in 5:
		b.box("oak" if i % 2 == 0 else "dark", Vector3(-0.38 + 0.19 * float(i), 0.78, -0.47),
			Vector3(0.185, 0.88, 0.035))
	for side: float in [-1.0, 1.0]:
		for i in 4:
			b.box("dark" if i % 2 == 0 else "oak", Vector3(side * 0.53, 0.78, -0.315 + 0.21 * float(i)),
				Vector3(0.035, 0.88, 0.205))
	# Передняя стена: доски по бокам проёма и над ним.
	for side: float in [-1.0, 1.0]:
		b.box("dark", Vector3(side * 0.4625, 0.78, 0.47), Vector3(0.13, 0.88, 0.035))
		b.box("oak", Vector3(side * 0.3275, 0.78, 0.47), Vector3(0.13, 0.88, 0.035))
	for i in 3:
		b.box("oak" if i % 2 == 0 else "dark", Vector3(-0.172 + 0.172 * float(i), 1.155, 0.47),
			Vector3(0.166, 0.13, 0.035))
	# Тёмная камера за дверью: пол, решётка, угли, перекладина с копчёностями.
	b.box("soot", Vector3(0.0, 0.76, 0.435), Vector3(0.56, 0.78, 0.03))
	b.box("dark", Vector3(0.0, 0.40, 0.47), Vector3(0.50, 0.05, 0.04))
	b.cyl("dark", Vector3(0.0, 0.44, 0.47), 0.03, 0.03, 0.34, 6, Vector3(0.0, 0.0, 90.0))
	b.box("iron", Vector3(0.0, 0.50, 0.465), Vector3(0.46, 0.025, 0.03))
	for i in 4:
		b.box("iron", Vector3(-0.165 + 0.11 * float(i), 0.49, 0.48), Vector3(0.022, 0.03, 0.035))
	b.ball("ember", Vector3(-0.10, 0.45, 0.49), Vector3(0.06, 0.035, 0.02), 6, 3)
	b.ball("ember", Vector3(0.04, 0.44, 0.49), Vector3(0.05, 0.03, 0.02), 6, 3)
	b.ball("ember", Vector3(0.13, 0.45, 0.49), Vector3(0.04, 0.03, 0.02), 6, 3)
	b.ball("flame", Vector3(0.02, 0.48, 0.485), Vector3(0.05, 0.07, 0.015), 6, 3)
	b.cyl("iron", Vector3(0.0, 1.03, 0.465), 0.014, 0.014, 0.50, 5, Vector3(0.0, 0.0, 90.0))
	b.box("dark", Vector3(-0.11, 1.00, 0.465), Vector3(0.012, 0.05, 0.012))
	b.cyl("brick_light", Vector3(-0.11, 0.89, 0.465), 0.032, 0.032, 0.20, 6)
	b.box("dark", Vector3(0.03, 1.00, 0.465), Vector3(0.012, 0.05, 0.012))
	b.cyl("brick", Vector3(0.03, 0.90, 0.465), 0.028, 0.028, 0.18, 6)
	b.box("dark", Vector3(0.15, 1.00, 0.465), Vector3(0.012, 0.05, 0.012))
	b.ball("oak", Vector3(0.15, 0.89, 0.465), Vector3(0.042, 0.11, 0.028), 6, 3)
	b.box("oak", Vector3(0.15, 0.79, 0.465), Vector3(0.055, 0.045, 0.018))
	# Дверь: петли слева, отворена почти к стене; полотно из досок с нащельниками.
	var da := deg_to_rad(160.0)
	var hinge := Vector3(-0.26, 0.0, 0.50)
	var dd := Vector3(cos(da), 0.0, sin(da))
	var dn := Vector3(-sin(da), 0.0, cos(da))
	var drot := Vector3(0.0, -160.0, 0.0)
	var on_door := func(t: float, y: float, off: float) -> Vector3:
		return hinge + dd * t - dn * off + Vector3(0.0, y, 0.0)
	for i in 5:
		b.box("pine" if i % 2 == 0 else "oak", on_door.call(0.062 + 0.099 * float(i), 0.73, 0.0),
			Vector3(0.097, 0.72, 0.035), drot)
	for hy: float in [0.46, 1.00]:
		b.box("oak", on_door.call(0.26, hy, 0.03), Vector3(0.50, 0.07, 0.028), drot)
		b.box("iron", on_door.call(0.06, hy, 0.03), Vector3(0.14, 0.055, 0.02), drot)
		b.cyl("iron", Vector3(-0.26, hy, 0.505), 0.02, 0.02, 0.10, 6)
	b.beam("oak", on_door.call(0.07, 0.50, 0.03), on_door.call(0.45, 0.96, 0.03), 0.045)
	b.box("brass", on_door.call(0.40, 0.68, 0.03), Vector3(0.05, 0.18, 0.02), drot)
	b.tube("iron", [on_door.call(0.40, 0.77, 0.035), on_door.call(0.40, 0.73, 0.075),
		on_door.call(0.40, 0.63, 0.075), on_door.call(0.40, 0.59, 0.035)], 0.016, 5)
	# Фронтоны: треугольные щиты из дуба с накладными рейками-досками.
	for gs: float in [-1.0, 1.0]:
		var z0 := 0.4525 if gs > 0.0 else -0.4875
		b.extrude("oak", [Vector2(-0.56, 1.22), Vector2(0.56, 1.22), Vector2(0.0, 1.83)], z0, z0 + 0.035)
		for rx: float in [-0.32, -0.11, 0.11, 0.32]:
			var rtop := 1.83 - 0.61 * absf(rx) / 0.56
			b.box("dark", Vector3(rx, (1.22 + rtop) * 0.5, gs * 0.496),
				Vector3(0.022, rtop - 1.22, 0.018))
	# Двускатная крыша: по 3 доски на скат, конёк.
	var ang := rad_to_deg(atan2(0.60, 0.66))
	for side: float in [-1.0, 1.0]:
		for i in 3:
			b.box("oak" if (i + (0 if side < 0.0 else 1)) % 2 == 0 else "dark",
				Vector3(side * 0.33, 1.58, -0.46 + 0.46 * float(i)),
				Vector3(0.90, 0.06, 0.45), Vector3(0.0, 0.0, -side * ang))
	b.box("dark", Vector3(0.0, 1.905, 0.0), Vector3(0.13, 0.07, 1.38))
	# Труба с дымником и колпаком.
	b.cyl("iron", Vector3(0.24, 2.02, -0.26), 0.085, 0.075, 0.74, 8)
	b.cyl("iron", Vector3(0.24, 1.69, -0.26), 0.13, 0.085, 0.10, 8)
	b.cyl("soot", Vector3(0.24, 2.38, -0.26), 0.088, 0.088, 0.06, 8)
	b.cyl("iron", Vector3(0.24, 2.42, -0.26), 0.105, 0.125, 0.05, 8)
	b.lathe("iron", Vector3(0.24, 2.455, -0.26),
		[Vector2(0.19, 0.0), Vector2(0.17, 0.025), Vector2(0.045, 0.11)], 8, Vector3.ZERO, false, true)
	b.ball("iron", Vector3(0.24, 2.575, -0.26), Vector3(0.035, 0.035, 0.035), 6, 3)
	# Полка на правом боку: жбан и банка мёда.
	b.box("oak", Vector3(0.60, 0.86, 0.06), Vector3(0.14, 0.04, 0.58))
	for bz: float in [-0.16, 0.28]:
		b.box("dark", Vector3(0.575, 0.79, bz), Vector3(0.10, 0.10, 0.04))
	b.lathe("brick_light", Vector3(0.60, 0.88, -0.12),
		[Vector2(0.045, 0.0), Vector2(0.07, 0.05), Vector2(0.065, 0.11), Vector2(0.045, 0.14)], 8)
	b.cyl("dark", Vector3(0.60, 1.025, -0.12), 0.05, 0.045, 0.025, 8)
	b.lathe("amber", Vector3(0.60, 0.88, 0.12),
		[Vector2(0.045, 0.0), Vector2(0.055, 0.03), Vector2(0.055, 0.12), Vector2(0.035, 0.15)], 8)
	b.cyl("oak", Vector3(0.60, 1.035, 0.12), 0.04, 0.04, 0.025, 8)
	# Связки трав под правым свесом.
	for hx: float in [0.46, 0.57]:
		var hy := 1.86 - 0.60 * absf(hx) / 0.66
		b.box("dark", Vector3(hx, hy - 0.07, 0.55), Vector3(0.014, 0.10, 0.014))
		b.ball("felt", Vector3(hx, hy - 0.20, 0.55), Vector3(0.055, 0.10, 0.05), 6, 3)
		b.ball("oak", Vector3(hx, hy - 0.13, 0.55), Vector3(0.035, 0.035, 0.035), 6, 2)


func _model_honey(b: KvassModels.Builder) -> void:
	# Медогонка: дощатый верстак на четырёх ножках с нижней полкой, на нём
	# открытый бак с обручами и заклёпками, видимая клетка-ротор, вал с
	# кривошипом и деревянной рукоятью, кран-желоб для слива; слева кадка мёда
	# с черпаком, на столе соты в лотке и банки.
	# Верстак: ножки, царги, полка, столешница в 4 доски.
	for sx: float in [-0.44, 0.44]:
		for sz: float in [-0.30, 0.30]:
			b.box("dark", Vector3(sx, 0.16, sz), Vector3(0.10, 0.32, 0.10))
	for sz: float in [-0.30, 0.30]:
		b.box("oak", Vector3(0.0, 0.30, sz), Vector3(0.88, 0.06, 0.05))
	for sx: float in [-0.44, 0.44]:
		b.box("oak", Vector3(sx, 0.30, 0.0), Vector3(0.05, 0.06, 0.56))
	for i in 3:
		b.box("oak" if i % 2 == 0 else "dark", Vector3(0.0, 0.155, -0.19 + 0.19 * float(i)),
			Vector3(0.86, 0.035, 0.18))
	for i in 4:
		b.box("oak" if i % 2 == 0 else "dark", Vector3(0.0, 0.355, -0.2775 + 0.185 * float(i)),
			Vector3(1.04, 0.05, 0.178))
	# Ведёрко на нижней полке.
	b.lathe("steel", Vector3(0.22, 0.1725, 0.0),
		[Vector2(0.075, 0.0), Vector2(0.09, 0.11), Vector2(0.075, 0.11)], 8, Vector3.ZERO, true, false)
	b.lathe("iron", Vector3(0.22, 0.2675, 0.0),
		[Vector2(0.088, 0.0), Vector2(0.098, 0.013), Vector2(0.088, 0.026)], 8, Vector3.ZERO, false, false)
	# Бак: наружная стенка (без крышки), внутренняя стенка, дно и мёд на дне.
	var tx := 0.0
	var tz := -0.02
	b.lathe("steel", Vector3(tx, 0.38, tz),
		[Vector2(0.29, 0.0), Vector2(0.33, 0.06), Vector2(0.33, 0.66), Vector2(0.315, 0.74)],
		12, Vector3.ZERO, true, false)
	b.lathe("iron", Vector3(tx, 0.38, tz),
		[Vector2(0.315, 0.73), Vector2(0.30, 0.64), Vector2(0.30, 0.12)], 12, Vector3.ZERO, false, false)
	b.lathe("steel", Vector3(tx, 1.11, tz),
		[Vector2(0.325, 0.0), Vector2(0.345, 0.02), Vector2(0.345, 0.045), Vector2(0.325, 0.058)],
		12, Vector3.ZERO, false, false)
	for by: float in [0.60, 0.96]:
		b.lathe("iron", Vector3(tx, by, tz),
			[Vector2(0.334, 0.0), Vector2(0.352, 0.02), Vector2(0.334, 0.044)], 12, Vector3.ZERO, false, false)
	for i in 6:
		var ra := TAU * (float(i) + 0.5) / 6.0
		b.ball("brass", Vector3(tx + sin(ra) * 0.35, 0.982, tz + cos(ra) * 0.35),
			Vector3(0.017, 0.017, 0.017), 6, 3)
	b.cyl("dark", Vector3(tx, 0.50, tz), 0.298, 0.298, 0.02, 12)
	b.cyl("amber", Vector3(tx, 0.56, tz), 0.295, 0.295, 0.04, 12)
	# Ротор-клетка: два обруча, 6 реек, ступица со спицами и вал.
	for ry: float in [0.74, 1.05]:
		b.lathe("oak", Vector3(tx, ry, tz),
			[Vector2(0.215, 0.0), Vector2(0.24, 0.022), Vector2(0.215, 0.045)], 10, Vector3.ZERO, false, false)
	for i in 6:
		var ra := TAU * float(i) / 6.0
		b.box("oak" if i % 2 == 0 else "pine",
			Vector3(tx + sin(ra) * 0.228, 0.895, tz + cos(ra) * 0.228),
			Vector3(0.085, 0.33, 0.028), Vector3(0.0, rad_to_deg(ra), 0.0))
	b.cyl("iron", Vector3(tx, 0.90, tz), 0.05, 0.05, 0.07, 8)
	b.box("iron", Vector3(tx, 0.90, tz), Vector3(0.45, 0.025, 0.03))
	b.box("iron", Vector3(tx, 0.90, tz), Vector3(0.03, 0.025, 0.45))
	b.cyl("iron", Vector3(tx, 1.25, tz), 0.024, 0.024, 0.44, 8)
	# Кривошип: ось вправо, стойка-подшипник, рычаг и деревянная рукоять.
	b.cyl("iron", Vector3(0.28, 1.40, tz), 0.026, 0.026, 0.58, 8, Vector3(0.0, 0.0, 90.0))
	b.box("iron", Vector3(0.34, 1.30, tz), Vector3(0.035, 0.22, 0.035))
	b.ball("iron", Vector3(0.34, 1.40, tz), Vector3(0.042, 0.042, 0.042), 6, 3)
	b.box("iron", Vector3(0.57, 1.28, tz), Vector3(0.04, 0.26, 0.06))
	b.ball("iron", Vector3(0.57, 1.40, tz), Vector3(0.045, 0.045, 0.045), 6, 3)
	b.cyl("brass", Vector3(0.595, 1.17, tz), 0.036, 0.036, 0.05, 8, Vector3(0.0, 0.0, 90.0))
	b.cyl("oak", Vector3(0.67, 1.17, tz), 0.03, 0.028, 0.17, 8, Vector3(0.0, 0.0, 90.0))
	# Сливной кран и желоб на переднем краю стола.
	b.cyl("brass", Vector3(0.10, 0.50, 0.36), 0.032, 0.032, 0.12, 8, Vector3(90.0, 0.0, 0.0))
	b.box("brass", Vector3(0.10, 0.55, 0.40), Vector3(0.10, 0.03, 0.03))
	b.cyl("brass", Vector3(0.10, 0.45, 0.41), 0.022, 0.022, 0.10, 6)
	b.box("oak", Vector3(0.10, 0.345, 0.41), Vector3(0.07, 0.10, 0.10))
	b.box("dark", Vector3(0.10, 0.38, 0.45), Vector3(0.22, 0.035, 0.26))
	b.box("oak", Vector3(0.005, 0.405, 0.45), Vector3(0.025, 0.055, 0.26))
	b.box("oak", Vector3(0.195, 0.405, 0.45), Vector3(0.025, 0.055, 0.26))
	b.box("oak", Vector3(0.10, 0.405, 0.585), Vector3(0.22, 0.055, 0.025))
	b.box("amber", Vector3(0.10, 0.402, 0.46), Vector3(0.17, 0.012, 0.22))
	# Лоток с сотами на столе слева спереди.
	b.box("oak", Vector3(-0.40, 0.392, 0.24), Vector3(0.20, 0.025, 0.23))
	b.box("brass", Vector3(-0.40, 0.42, 0.24), Vector3(0.16, 0.035, 0.185))
	for i in 2:
		b.box("bread", Vector3(-0.44 + 0.08 * float(i), 0.44, 0.24), Vector3(0.008, 0.008, 0.185))
		b.box("bread", Vector3(-0.40, 0.44, 0.20 + 0.08 * float(i)), Vector3(0.16, 0.008, 0.008))
	# Банки мёда на столе.
	b.lathe("amber", Vector3(0.42, 0.38, -0.24),
		[Vector2(0.045, 0.0), Vector2(0.058, 0.04), Vector2(0.055, 0.13), Vector2(0.036, 0.15)], 6)
	b.cyl("oak", Vector3(0.42, 0.54, -0.24), 0.042, 0.04, 0.028, 6)
	b.lathe("amber", Vector3(0.30, 0.38, 0.26),
		[Vector2(0.035, 0.0), Vector2(0.045, 0.035), Vector2(0.042, 0.10), Vector2(0.028, 0.115)], 6)
	b.cyl("brick_light", Vector3(0.30, 0.505, 0.26), 0.034, 0.032, 0.024, 6)
	# Кадка мёда слева: клёпки-обручи, мёд, черпак.
	var cx := -0.73
	var cz := 0.06
	b.lathe("oak", Vector3(cx, 0.0, cz),
		[Vector2(0.185, 0.0), Vector2(0.225, 0.21), Vector2(0.205, 0.40), Vector2(0.19, 0.42)],
		10, Vector3.ZERO, true, false)
	b.lathe("dark", Vector3(cx, 0.0, cz),
		[Vector2(0.188, 0.41), Vector2(0.185, 0.30)], 10, Vector3.ZERO, false, false)
	b.cyl("amber", Vector3(cx, 0.34, cz), 0.188, 0.188, 0.025, 10)
	b.lathe("iron", Vector3(cx, 0.08, cz),
		[Vector2(0.201, 0.0), Vector2(0.213, 0.02), Vector2(0.201, 0.043)], 10, Vector3.ZERO, false, false)
	b.lathe("iron", Vector3(cx, 0.325, cz),
		[Vector2(0.211, 0.0), Vector2(0.223, 0.02), Vector2(0.211, 0.043)], 10, Vector3.ZERO, false, false)
	b.beam("oak", Vector3(cx + 0.09, 0.70, cz - 0.07), Vector3(cx - 0.02, 0.40, cz + 0.02), 0.035)
	b.ball("oak", Vector3(cx + 0.095, 0.71, cz - 0.075), Vector3(0.035, 0.03, 0.035), 6, 3)
	b.ball("oak", Vector3(cx - 0.025, 0.38, cz + 0.025), Vector3(0.055, 0.04, 0.055), 7, 3)


func _model_cheese(b: KvassModels.Builder) -> void:
	# Сыроварня: кирпичная печь с перевязкой углов и арочной топкой (чугунная
	# дверца откинута влево, внутри дрова, угли и пламя), на ней медный котёл
	# с молоком и крестовой деревянной мешалкой; на приступке — сырные головки
	# на доске, творог в марле в чаше, ведро молока и пресс-форма.
	# Под и кирпичный короб.
	b.box("dark", Vector3(0.0, 0.06, 0.0), Vector3(1.56, 0.12, 1.12))
	b.box("brick", Vector3(0.0, 0.39, -0.02), Vector3(1.36, 0.54, 0.98))
	b.box("brick_light", Vector3(0.0, 0.70, -0.02), Vector3(1.46, 0.08, 1.06))
	# Угловые камни (перевязка) на передних углах.
	for sx: float in [-1.0, 1.0]:
		for row in 4:
			var qy := 0.195 + 0.12 * float(row)
			if row % 2 == 0:
				b.box("brick_light", Vector3(sx * 0.60, qy, 0.49), Vector3(0.16, 0.105, 0.05))
				b.box("brick_light", Vector3(sx * 0.695, qy, 0.44), Vector3(0.05, 0.105, 0.10))
			else:
				b.box("brick_light", Vector3(sx * 0.645, qy, 0.49), Vector3(0.07, 0.105, 0.05))
				b.box("brick_light", Vector3(sx * 0.695, qy, 0.39), Vector3(0.05, 0.105, 0.14))
	# Отдельные светлые кирпичи на боках и сзади, чтобы кладка читалась.
	for sz: float in [-0.30, 0.20]:
		b.box("brick_light", Vector3(0.695, 0.32 + 0.20 * absf(sz), sz), Vector3(0.03, 0.09, 0.19))
		b.box("brick_light", Vector3(-0.695, 0.36 - 0.16 * absf(sz), -sz), Vector3(0.03, 0.09, 0.19))
	for bx: float in [-0.36, 0.36]:
		b.box("brick_light", Vector3(bx, 0.34, -0.525), Vector3(0.19, 0.09, 0.03))
	# Арочная топка: закопчённый зев с полукругом, клинья арки и кирпичи по бокам.
	b.box("soot", Vector3(0.0, 0.29, 0.482), Vector3(0.38, 0.22, 0.035))
	b.cyl("soot", Vector3(0.0, 0.40, 0.482), 0.19, 0.19, 0.035, 12, Vector3(90.0, 0.0, 0.0))
	for i in 9:
		var va := PI * float(i) / 8.0
		b.box("brick_light", Vector3(cos(va) * 0.228, 0.40 + sin(va) * 0.228, 0.487),
			Vector3(0.085, 0.085, 0.06), Vector3(0.0, 0.0, rad_to_deg(va)))
	for sx: float in [-1.0, 1.0]:
		for jy: float in [0.23, 0.33]:
			b.box("brick_light", Vector3(sx * 0.228, jy, 0.487), Vector3(0.10, 0.09, 0.06))
	# Дрова, угли и пламя в зеве.
	b.cyl("dark", Vector3(0.0, 0.215, 0.492), 0.03, 0.03, 0.30, 6, Vector3(0.0, 0.0, 82.0))
	b.cyl("dark", Vector3(0.0, 0.25, 0.495), 0.028, 0.028, 0.28, 6, Vector3(0.0, 0.0, 98.0))
	b.ball("ember", Vector3(-0.09, 0.225, 0.502), Vector3(0.06, 0.035, 0.02), 6, 3)
	b.ball("ember", Vector3(0.05, 0.22, 0.503), Vector3(0.055, 0.032, 0.02), 6, 3)
	b.ball("ember", Vector3(0.13, 0.235, 0.501), Vector3(0.04, 0.03, 0.018), 6, 3)
	b.ball("flame", Vector3(0.0, 0.31, 0.50), Vector3(0.085, 0.12, 0.018), 6, 3)
	b.ball("flame", Vector3(0.09, 0.285, 0.50), Vector3(0.05, 0.08, 0.016), 6, 3)
	b.ball("flame", Vector3(-0.09, 0.275, 0.50), Vector3(0.045, 0.07, 0.016), 6, 3)
	# Чугунная дверца откинута влево к стене печи.
	var da := deg_to_rad(165.0)
	var hinge := Vector3(-0.245, 0.0, 0.50)
	var dd := Vector3(cos(da), 0.0, sin(da))
	var dn := Vector3(-sin(da), 0.0, cos(da))
	var drot := Vector3(0.0, -165.0, 0.0)
	var on_door := func(t: float, y: float, off: float) -> Vector3:
		return hinge + dd * t - dn * off + Vector3(0.0, y, 0.0)
	b.box("iron", on_door.call(0.21, 0.39, 0.0), Vector3(0.42, 0.42, 0.03), drot)
	b.box("iron", on_door.call(0.07, 0.23, 0.025), Vector3(0.15, 0.05, 0.025), drot)
	b.box("iron", on_door.call(0.07, 0.55, 0.025), Vector3(0.15, 0.05, 0.025), drot)
	b.cyl("iron", Vector3(-0.245, 0.23, 0.50), 0.02, 0.02, 0.09, 6)
	b.cyl("iron", Vector3(-0.245, 0.55, 0.50), 0.02, 0.02, 0.09, 6)
	b.ball("brass", on_door.call(0.36, 0.40, 0.055), Vector3(0.028, 0.05, 0.028), 6, 3)
	# Каменный воротник и медный котёл с молоком (внутренняя стенка и дно видны).
	b.lathe("dark", Vector3(0.0, 0.74, -0.02),
		[Vector2(0.39, 0.0), Vector2(0.44, 0.035), Vector2(0.44, 0.075), Vector2(0.34, 0.09)],
		12, Vector3.ZERO, false, false)
	b.lathe("copper", Vector3(0.0, 0.78, -0.02),
		[Vector2(0.30, 0.0), Vector2(0.44, 0.14), Vector2(0.475, 0.32), Vector2(0.485, 0.46),
			Vector2(0.51, 0.50), Vector2(0.455, 0.50)], 12, Vector3.ZERO, true, false)
	b.lathe("copper", Vector3(0.0, 0.78, -0.02),
		[Vector2(0.455, 0.50), Vector2(0.42, 0.46), Vector2(0.41, 0.34)], 12, Vector3.ZERO, false, false)
	b.cyl("linen", Vector3(0.0, 1.13, -0.02), 0.414, 0.414, 0.02, 12)
	b.ball("linen", Vector3(0.05, 1.145, -0.10), Vector3(0.09, 0.022, 0.08), 7, 3)
	b.ball("linen", Vector3(-0.14, 1.145, 0.10), Vector3(0.07, 0.02, 0.06), 7, 3)
	# Мешалка: наклонная рукоять с набалдашником и крестовина в молоке.
	b.beam("oak", Vector3(0.30, 1.77, 0.26), Vector3(0.125, 1.13, 0.105), 0.055)
	b.ball("oak", Vector3(0.305, 1.79, 0.265), Vector3(0.055, 0.045, 0.055), 7, 3)
	b.box("oak", Vector3(0.12, 1.15, 0.10), Vector3(0.28, 0.10, 0.04), Vector3(0.0, 42.0, 0.0))
	b.box("oak", Vector3(0.12, 1.15, 0.10), Vector3(0.04, 0.10, 0.26), Vector3(0.0, 42.0, 0.0))
	# Доска с сырными головками слева спереди: коричневая корка, срез — жёлтый.
	b.box("oak", Vector3(-0.57, 0.765, 0.33), Vector3(0.30, 0.05, 0.34))
	b.cyl("bread", Vector3(-0.57, 0.845, 0.38), 0.145, 0.145, 0.11, 10)
	b.cyl("ochre", Vector3(-0.57, 0.902, 0.38), 0.118, 0.118, 0.02, 10)
	b.cyl("bread", Vector3(-0.57, 0.945, 0.38), 0.115, 0.115, 0.08, 10)
	b.cyl("ochre", Vector3(-0.57, 0.987, 0.38), 0.09, 0.09, 0.018, 10)
	b.cyl("bread", Vector3(-0.60, 0.84, 0.23), 0.10, 0.10, 0.09, 10)
	b.cyl("ochre", Vector3(-0.60, 0.887, 0.23), 0.078, 0.078, 0.016, 10)
	# Чаша с творогом в марле слева сзади.
	b.lathe("oak", Vector3(-0.57, 0.74, -0.28),
		[Vector2(0.07, 0.0), Vector2(0.135, 0.045), Vector2(0.15, 0.10), Vector2(0.135, 0.10)],
		10, Vector3.ZERO, true, false)
	b.ball("linen", Vector3(-0.57, 0.855, -0.28), Vector3(0.13, 0.075, 0.13), 8, 3)
	b.ball("linen", Vector3(-0.57, 0.935, -0.28), Vector3(0.045, 0.035, 0.045), 6, 2)
	b.ball("birch", Vector3(-0.52, 0.875, -0.24), Vector3(0.045, 0.035, 0.045), 6, 2)
	# Пресс-форма с гнётом справа сзади.
	b.lathe("oak", Vector3(0.56, 0.74, -0.28),
		[Vector2(0.125, 0.0), Vector2(0.135, 0.14)], 10, Vector3.ZERO, false, false)
	b.lathe("oak", Vector3(0.56, 0.74, -0.28),
		[Vector2(0.12, 0.135), Vector2(0.115, 0.02)], 10, Vector3.ZERO, false, false)
	b.cyl("dark", Vector3(0.56, 0.745, -0.28), 0.12, 0.12, 0.02, 10)
	b.cyl("pine", Vector3(0.56, 0.872, -0.28), 0.115, 0.115, 0.035, 10)
	b.cyl("iron", Vector3(0.56, 0.90, -0.28), 0.028, 0.028, 0.05, 6)
	b.ball("iron", Vector3(0.56, 0.935, -0.28), Vector3(0.035, 0.03, 0.035), 6, 3)
	# Ведро молока с дужкой справа спереди.
	b.lathe("oak", Vector3(0.56, 0.74, 0.32),
		[Vector2(0.11, 0.0), Vector2(0.15, 0.22), Vector2(0.148, 0.218), Vector2(0.146, 0.19)],
		10, Vector3.ZERO, true, false)
	b.cyl("birch", Vector3(0.56, 0.945, 0.32), 0.147, 0.147, 0.02, 10)
	for hy: float in [0.05, 0.16]:
		var rr := 0.114 + 0.1818 * hy
		b.lathe("iron", Vector3(0.56, 0.74 + hy, 0.32),
			[Vector2(rr, 0.0), Vector2(rr + 0.009, 0.015), Vector2(rr, 0.03)], 10, Vector3.ZERO, false, false)
	b.tube("iron", [Vector3(0.415, 0.96, 0.32), Vector3(0.44, 1.02, 0.32), Vector3(0.50, 1.055, 0.32),
		Vector3(0.62, 1.055, 0.32), Vector3(0.68, 1.02, 0.32), Vector3(0.705, 0.96, 0.32)], 0.014, 5)


func _model_keg(b: KvassModels.Builder) -> void:
	for sx in [-0.78, 0.78]:
		b.box("dark", Vector3(sx, 0.70, 0.0), Vector3(0.12, 1.40, 0.50))
		b.box("dark", Vector3(sx, 0.06, 0.0), Vector3(0.26, 0.12, 0.86))
	b.box("oak", Vector3(0.0, 0.36, 0.0), Vector3(1.60, 0.10, 0.60))
	b.box("oak", Vector3(0.0, 0.62, 0.0), Vector3(1.52, 0.08, 0.56))
	b.box("oak", Vector3(0.0, 1.26, 0.0), Vector3(1.52, 0.08, 0.56))
	for i in 2:
		var x := -0.40 + float(i) * 0.80
		b.cyl("oak", Vector3(x, 0.92, 0.0), 0.26, 0.26, 0.62, 12, Vector3(0.0, 0.0, 90.0))
		for hx in [-0.20, 0.20]:
			b.cyl("iron", Vector3(x + hx, 0.92, 0.0), 0.275, 0.275, 0.05, 12, Vector3(0.0, 0.0, 90.0))
	# Запасная кега стоит на земле рядом со станком (раньше была втиснута между бочками).
	b.cyl("oak", Vector3(-1.28, 0.26, 0.24), 0.17, 0.17, 0.52, 10)
	b.cyl("iron", Vector3(-1.28, 0.16, 0.24), 0.18, 0.18, 0.04, 10)
	b.cyl("iron", Vector3(-1.28, 0.38, 0.24), 0.18, 0.18, 0.04, 10)


func _model_crate(b: KvassModels.Builder) -> void:
	# Верстак упаковки: 4 ножки, столешница в 4 доски, нижняя полка;
	# слева рычажный пресс-укупорщик с бутылками в лотке, в центре открытый
	# ящик с бутылками и соломой, справа стопка готовых ящиков с биркой,
	# моток верёвки на ножке, молоток и банка с гвоздями.
	for sx: float in [-0.74, 0.74]:
		for sz: float in [-0.29, 0.29]:
			b.box("dark", Vector3(sx, 0.405, sz), Vector3(0.10, 0.81, 0.10))
	for pz: float in [-0.27, -0.09, 0.09, 0.27]:
		b.box("pine" if absf(pz) > 0.15 else "oak", Vector3(0.0, 0.84, pz),
			Vector3(1.72, 0.06, 0.172))
	for sz: float in [-0.29, 0.29]:
		b.box("dark", Vector3(0.0, 0.775, sz), Vector3(1.48, 0.09, 0.045))
	for sx: float in [-0.74, 0.74]:
		b.box("iron", Vector3(sx, 0.79, 0.30), Vector3(0.13, 0.11, 0.02))
	# Нижняя полка.
	for sx: float in [-0.74, 0.74]:
		b.box("dark", Vector3(sx, 0.26, 0.0), Vector3(0.05, 0.06, 0.58))
	for pz: float in [-0.20, 0.0, 0.20]:
		b.box("oak", Vector3(0.0, 0.30, pz), Vector3(1.46, 0.045, 0.19))
	var closed_crate := func(cx: float, y0: float, cz: float, label: bool) -> void:
		b.box("dark", Vector3(cx, y0 + 0.015, cz), Vector3(0.38, 0.03, 0.34))
		for k in 2:
			var sy := y0 + 0.065 + 0.07 * float(k)
			for sz: float in [-0.16, 0.16]:
				b.box("oak" if k == 0 else "pine", Vector3(cx, sy, cz + sz),
					Vector3(0.38, 0.06, 0.025))
			for sx: float in [-0.18, 0.18]:
				b.box("pine" if k == 0 else "oak", Vector3(cx + sx, sy, cz),
					Vector3(0.025, 0.06, 0.34))
		for k in 3:
			b.box("oak" if k != 1 else "pine", Vector3(cx - 0.125 + 0.125 * float(k), y0 + 0.175, cz),
				Vector3(0.12, 0.025, 0.35))
		if label:
			b.box("linen", Vector3(cx, y0 + 0.098, cz + 0.178), Vector3(0.13, 0.07, 0.012))
	closed_crate.call(0.26, 0.3225, 0.0, false)
	for k in 3:
		b.box("oak" if k != 1 else "pine", Vector3(-0.36 + 0.02 * float(k), 0.34 + 0.028 * float(k), 0.0),
			Vector3(0.44, 0.025, 0.28), Vector3(0.0, 4.0 * float(k) - 4.0, 0.0))
	# Рычажный пресс-укупорщик слева: рама, рычаг на оси, тяга, пуансон.
	b.box("dark", Vector3(-0.50, 0.885, 0.0), Vector3(0.36, 0.03, 0.32))
	for sz: float in [-0.19, 0.19]:
		b.box("dark", Vector3(-0.50, 1.15, sz), Vector3(0.07, 0.56, 0.07))
	b.box("oak", Vector3(-0.50, 1.44, 0.0), Vector3(0.46, 0.08, 0.46))
	for sz: float in [-0.055, 0.055]:
		b.box("iron", Vector3(-0.66, 1.495, sz), Vector3(0.05, 0.06, 0.03))
	b.box("oak", Vector3(-0.38, 1.565, 0.0), Vector3(0.60, 0.055, 0.07), Vector3(0.0, 0.0, 15.0))
	b.cyl("dark", Vector3(-0.09, 1.64, 0.0), 0.03, 0.03, 0.16, 6, Vector3(90.0, 0.0, 0.0))
	b.box("iron", Vector3(-0.50, 1.52, 0.0), Vector3(0.07, 0.05, 0.09))
	b.cyl("iron", Vector3(-0.50, 1.36, 0.0), 0.022, 0.022, 0.34, 6)
	b.cyl("iron", Vector3(-0.50, 1.16, 0.0), 0.032, 0.032, 0.10, 8)
	b.box("oak", Vector3(-0.50, 1.12, 0.0), Vector3(0.14, 0.055, 0.14))
	# Лоток под прессом и три бутылки в нём.
	b.box("oak", Vector3(-0.50, 0.885, 0.0), Vector3(0.36, 0.03, 0.30))
	for sz: float in [-0.135, 0.135]:
		b.box("oak", Vector3(-0.50, 0.94, sz), Vector3(0.36, 0.09, 0.03))
	for sx: float in [-0.165, 0.165]:
		b.box("oak", Vector3(-0.50 + sx, 0.94, 0.0), Vector3(0.03, 0.09, 0.30))
	for bz: float in [-0.095, 0.0, 0.095]:
		b.cyl("amber", Vector3(-0.50, 0.97, bz), 0.036, 0.036, 0.14, 7)
		b.cyl("birch", Vector3(-0.50, 1.065, bz), 0.018, 0.018, 0.05, 5)
	# Открытый ящик с бутылками и соломой в работе.
	var cx0 := 0.14
	var cz0 := 0.03
	b.box("dark", Vector3(cx0, 0.885, cz0), Vector3(0.46, 0.03, 0.36))
	for k in 2:
		var wy := 0.93 + 0.065 * float(k)
		for sz: float in [-0.175, 0.175]:
			b.box("oak" if k == 0 else "pine", Vector3(cx0, wy, cz0 + sz), Vector3(0.48, 0.055, 0.03))
		for sx: float in [-0.225, 0.225]:
			b.box("pine" if k == 0 else "oak", Vector3(cx0 + sx, wy, cz0), Vector3(0.03, 0.055, 0.38))
	for sx: float in [-0.225, 0.225]:
		for sz: float in [-0.175, 0.175]:
			b.box("oak", Vector3(cx0 + sx, 0.965, cz0 + sz), Vector3(0.045, 0.17, 0.045))
	for i in 4:
		for j in 2:
			var bx := cx0 - 0.15 + 0.10 * float(i)
			var bz2 := cz0 - 0.075 + 0.15 * float(j)
			b.cyl("amber", Vector3(bx, 0.97, bz2), 0.036, 0.036, 0.14, 7)
			b.cyl("birch", Vector3(bx, 1.062, bz2), 0.018, 0.018, 0.045, 5)
	b.ball("linen", Vector3(cx0, 1.055, cz0 + 0.195), Vector3(0.17, 0.035, 0.035), 6, 3)
	b.ball("linen", Vector3(cx0 - 0.245, 1.055, cz0), Vector3(0.035, 0.035, 0.12), 6, 3)
	# Стопка готовых ящиков справа (нижний — с биркой).
	closed_crate.call(0.62, 0.87, 0.02, true)
	closed_crate.call(0.60, 1.0575, -0.01, false)
	# Молоток и банка с гвоздями на переднем крае столешницы.
	b.cyl("oak", Vector3(0.36, 0.895, 0.295), 0.018, 0.018, 0.26, 6, Vector3(0.0, 0.0, 90.0))
	b.box("iron", Vector3(0.50, 0.905, 0.295), Vector3(0.06, 0.06, 0.14))
	b.cyl("iron", Vector3(0.02, 0.895, 0.30), 0.055, 0.06, 0.06, 8)
	for k in 3:
		b.cyl("steel", Vector3(0.0 + 0.02 * float(k), 0.945, 0.30 - 0.015 * float(k % 2)),
			0.007, 0.007, 0.075, 4, Vector3(8.0 * float(k) - 8.0, 0.0, 6.0 * float(k) - 6.0))
	# Моток верёвки висит на колышке передней правой ножки.
	var coil: Array[Vector3] = []
	for k in 9:
		var a := TAU * float(k) / 8.0
		coil.append(Vector3(0.74 + cos(a) * 0.10, 0.60 + sin(a) * 0.105, 0.365))
	b.tube("bread", coil, 0.02, 5)
	b.cyl("oak", Vector3(0.74, 0.70, 0.365), 0.024, 0.024, 0.09, 6, Vector3(90.0, 0.0, 0.0))


func _model_press(b: KvassModels.Builder) -> void:
	# Механизм, чан и слив — на одной оси z = 0: винт давит точно в центр чана.
	b.box("dark", Vector3(0.0, 0.10, 0.10), Vector3(1.10, 0.20, 0.90))
	for sx in [-0.42, 0.42]:
		b.box("dark", Vector3(sx, 0.95, 0.0), Vector3(0.14, 1.70, 0.14))
	b.box("oak", Vector3(0.0, 1.74, 0.0), Vector3(1.10, 0.14, 0.18))
	b.box("oak", Vector3(0.0, 1.06, 0.0), Vector3(1.0, 0.12, 0.16))
	b.cyl("iron", Vector3(0.0, 1.10, 0.0), 0.05, 0.05, 1.40, 8)
	for i in 4:
		b.cyl("steel", Vector3(0.0, 0.70 + float(i) * 0.26, 0.0), 0.07, 0.07, 0.05, 8)
	b.cyl("iron", Vector3(0.0, 1.85, 0.0), 0.04, 0.04, 0.72, 6, Vector3(0.0, 0.0, 90.0))
	b.lathe("oak", Vector3(0.0, 0.20, 0.0),
		[Vector2(0.30, 0.0), Vector2(0.34, 0.10), Vector2(0.34, 0.50), Vector2(0.30, 0.54)],
		10, Vector3.ZERO, true, false)
	b.cyl("red", Vector3(0.0, 0.72, 0.0), 0.30, 0.30, 0.05, 10)
	b.box("steel", Vector3(0.0, 0.30, 0.42), Vector3(0.10, 0.06, 0.22))
	# Ведро стоит на основании рядом со сливом (раньше висело в воздухе).
	b.cyl("oak", Vector3(0.44, 0.33, 0.42), 0.10, 0.11, 0.26, 8)


func _model_icehouse(b: KvassModels.Builder) -> void:
	# Ледник: дощатый ларь на полозьях с железными обручами и уголками,
	# приоткрытая крышка на петлях с подпоркой, тёмное нутро с соломой и
	# полупрозрачными глыбами льда, глыба на соломе сбоку, кадка с черпаком.
	for sz: float in [-0.33, 0.33]:
		b.box("dark", Vector3(0.0, 0.05, sz), Vector3(1.20, 0.10, 0.14))
	for sx: float in [-0.48, 0.48]:
		for sz: float in [-0.33, 0.33]:
			b.box("dark", Vector3(sx, 0.135, sz), Vector3(0.14, 0.09, 0.14))
	b.box("dark", Vector3(0.0, 0.195, 0.0), Vector3(1.16, 0.04, 0.84))
	# Стенки из четырёх поясов досок (дуб/сосна) и угловые стойки.
	for i in 4:
		var py := 0.29 + 0.166 * float(i)
		var pm := "oak" if i % 2 == 0 else "pine"
		for sz: float in [-0.412, 0.412]:
			b.box(pm, Vector3(0.0, py, sz), Vector3(1.06, 0.15, 0.035))
		for sx: float in [-0.552, 0.552]:
			b.box("pine" if i % 2 == 0 else "oak", Vector3(sx, py, 0.0), Vector3(0.035, 0.15, 0.80))
	for sx: float in [-0.545, 0.545]:
		for sz: float in [-0.395, 0.395]:
			b.box("dark", Vector3(sx, 0.52, sz), Vector3(0.085, 0.70, 0.085))
	# Железные обручи и уголки-накладки по верху.
	for hy: float in [0.34, 0.74]:
		for sz: float in [-0.438, 0.438]:
			b.box("iron", Vector3(0.0, hy, sz), Vector3(1.14, 0.045, 0.018))
		for sx: float in [-0.578, 0.578]:
			b.box("iron", Vector3(sx, hy, 0.0), Vector3(0.018, 0.045, 0.84))
	# Обвязка по верху и железные накладки на углах.
	for sz: float in [-0.42, 0.42]:
		b.box("dark", Vector3(0.0, 0.8825, sz), Vector3(1.20, 0.05, 0.08))
	for sx: float in [-0.56, 0.56]:
		b.box("dark", Vector3(sx, 0.8825, 0.0), Vector3(0.08, 0.05, 0.78))
	for sx: float in [-0.555, 0.555]:
		for sz: float in [-0.415, 0.415]:
			b.box("iron", Vector3(sx, 0.91, sz), Vector3(0.13, 0.03, 0.13))
	# Тёмное нутро: дно и обшивка, чтобы проём читался как погреб.
	b.box("soot", Vector3(0.0, 0.63, 0.0), Vector3(0.99, 0.04, 0.74))
	for sz: float in [-0.372, 0.372]:
		b.box("soot", Vector3(0.0, 0.755, sz), Vector3(0.97, 0.24, 0.02))
	for sx: float in [-0.524, 0.524]:
		b.box("soot", Vector3(sx, 0.755, 0.0), Vector3(0.02, 0.24, 0.70))
	b.ball("linen", Vector3(-0.22, 0.67, 0.10), Vector3(0.26, 0.05, 0.24), 6, 3)
	b.ball("linen", Vector3(0.14, 0.66, -0.16), Vector3(0.22, 0.045, 0.16), 6, 3)
	# Глыбы льда: полупрозрачная оболочка вокруг светлого ядра и холодный поясок.
	var ice := func(c: Vector3, s: Vector3, r: Vector3) -> void:
		b.box("glass", c, s, r)
		b.box("birch", c, s * 0.84, r)
		b.box("blue", c, Vector3(s.x * 0.95, s.y * 0.42, s.z * 0.95), r)
	ice.call(Vector3(0.20, 0.84, -0.02), Vector3(0.36, 0.40, 0.34), Vector3(6.0, 18.0, -7.0))
	ice.call(Vector3(-0.22, 0.77, 0.05), Vector3(0.28, 0.26, 0.28), Vector3(-8.0, -16.0, 5.0))
	ice.call(Vector3(0.0, 0.72, -0.20), Vector3(0.22, 0.16, 0.20), Vector3(10.0, 34.0, 9.0))
	ice.call(Vector3(-0.74, 0.145, 0.37), Vector3(0.24, 0.21, 0.23), Vector3(5.0, 24.0, -4.0))
	b.ball("linen", Vector3(-0.72, 0.03, 0.38), Vector3(0.19, 0.035, 0.19), 6, 3)
	b.ball("linen", Vector3(0.30, 0.915, 0.41), Vector3(0.12, 0.035, 0.045), 6, 3)
	b.ball("linen", Vector3(-0.10, 0.915, 0.41), Vector3(0.10, 0.03, 0.04), 6, 3)
	# Крышка на петлях сзади, поднята на 40°; изнутри видны поперечины.
	var hinge := Vector3(0.0, 0.92, -0.45)
	var lb := Basis(Vector3.RIGHT, deg_to_rad(-40.0))
	var lrot := Vector3(-40.0, 0.0, 0.0)
	var on_lid := func(lx: float, ly: float, lz: float) -> Vector3:
		return hinge + lb * Vector3(lx, ly, lz)
	b.box("oak", on_lid.call(0.0, 0.02, 0.46), Vector3(1.22, 0.05, 0.92), lrot)
	for i in 3:
		b.box("oak" if i != 1 else "pine", on_lid.call(0.0, 0.065, 0.17 + 0.29 * float(i)),
			Vector3(1.16, 0.04, 0.27), lrot)
	for sx: float in [-0.40, 0.40]:
		b.box("dark", on_lid.call(sx, -0.03, 0.46), Vector3(0.08, 0.04, 0.88), lrot)
	b.box("iron", on_lid.call(0.0, 0.10, 0.80), Vector3(0.28, 0.04, 0.06), lrot)
	for sx: float in [-0.10, 0.10]:
		b.box("iron", on_lid.call(sx, 0.082, 0.80), Vector3(0.045, 0.035, 0.055), lrot)
	for sx: float in [-0.42, 0.42]:
		b.box("iron", Vector3(sx, 0.925, -0.455), Vector3(0.13, 0.05, 0.08))
	b.beam("oak", Vector3(-0.46, 0.90, 0.36), Vector3(-0.46, 1.28, 0.06), 0.045)
	# Кадка с ледяной водой и деревянный черпак сбоку.
	var tub := Vector3(0.77, 0.0, 0.10)
	b.lathe("oak", tub, [Vector2(0.135, 0.0), Vector2(0.17, 0.07), Vector2(0.175, 0.25),
		Vector2(0.155, 0.28), Vector2(0.14, 0.27), Vector2(0.14, 0.08)], 10, Vector3.ZERO, true, false)
	b.cyl("iron", tub + Vector3(0.0, 0.075, 0.0), 0.172, 0.174, 0.035, 10)
	b.cyl("iron", tub + Vector3(0.0, 0.215, 0.0), 0.179, 0.181, 0.035, 10)
	b.cyl("glass", tub + Vector3(0.0, 0.22, 0.0), 0.141, 0.141, 0.02, 10)
	b.ball("oak", Vector3(0.68, 0.285, 0.06), Vector3(0.05, 0.04, 0.05), 6, 3)
	b.beam("oak", Vector3(0.70, 0.30, 0.07), Vector3(0.90, 0.38, 0.11), 0.03)


func _model_crusher(b: KvassModels.Builder) -> void:
	b.box("dark", Vector3(0.0, 0.14, 0.0), Vector3(1.20, 0.28, 0.90))
	for sx in [-0.44, 0.44]:
		b.box("dark", Vector3(sx, 0.76, -0.16), Vector3(0.12, 1.08, 0.12))
	b.cyl("steel", Vector3(0.0, 0.72, 0.18), 0.42, 0.42, 0.18, 14, Vector3(90.0, 0.0, 0.0))
	b.cyl("iron", Vector3(0.0, 0.72, -0.06), 0.36, 0.36, 0.16, 14, Vector3(90.0, 0.0, 0.0))
	b.cyl("iron", Vector3(0.0, 0.72, 0.30), 0.06, 0.06, 0.16, 8, Vector3(90.0, 0.0, 0.0))
	b.box("pine", Vector3(0.0, 1.32, -0.08), Vector3(0.78, 0.42, 0.62))
	b.box("soot", Vector3(0.0, 1.54, -0.08), Vector3(0.60, 0.05, 0.46))
	# Кривошип идёт от втулки валика к рукояти (раньше висел в 20 см от валика).
	b.cyl("iron", Vector3(0.34, 0.72, 0.34), 0.035, 0.035, 0.60, 6, Vector3(0.0, 0.0, 90.0))
	b.box("oak", Vector3(0.64, 0.72, 0.34), Vector3(0.06, 0.34, 0.06))
	b.box("linen", Vector3(0.0, 0.33, 0.46), Vector3(0.40, 0.10, 0.26))


func _model_mash(b: KvassModels.Builder) -> void:
	b.cyl("brick", Vector3(0.0, 0.12, 0.0), 0.72, 0.68, 0.24, 12)
	b.lathe("oak", Vector3(0.0, 0.24, 0.0),
		[Vector2(0.46, 0.0), Vector2(0.56, 0.20), Vector2(0.58, 0.80), Vector2(0.52, 0.92),
			Vector2(0.48, 0.92), Vector2(0.50, 0.80)], 12, Vector3.ZERO, true, false)
	b.lathe("iron", Vector3(0.0, 0.24, 0.0),
		[Vector2(0.585, 0.10), Vector2(0.60, 0.16), Vector2(0.60, 0.24), Vector2(0.585, 0.30)],
		12, Vector3.ZERO, false, false)
	b.cyl("wort", Vector3(0.0, 1.02, 0.0), 0.50, 0.50, 0.04, 12)
	b.cyl("iron", Vector3(0.0, 1.55, 0.0), 0.045, 0.045, 1.20, 8)
	b.box("pine", Vector3(0.0, 2.10, 0.0), Vector3(1.0, 0.08, 0.10))
	for sx in [-0.46, 0.46]:
		b.box("dark", Vector3(sx, 1.88, 0.0), Vector3(0.06, 0.42, 0.12))
	b.ball("brass", Vector3(0.0, 2.18, 0.0), Vector3(0.07, 0.07, 0.07), 8, 4)


func _model_cellar(b: KvassModels.Builder) -> void:
	# Погреб: низкий сруб-обвязка вокруг лаза, тёмный зев со ступенью, кадкой и
	# банками в глубине; две дощатые створки на петлях с ручками-кольцами;
	# односкатный дощатый навес на 4 столбах с обвязкой, подкосами и стропилами;
	# фонарь с рамой и тёплым стеклом на передней балке, замок на срубе,
	# у входа — корзина с картошкой и ящик с банками.
	b.box("dark", Vector3(0.0, 0.07, 0.0), Vector3(1.50, 0.14, 1.04))
	# Сруб-обвязка вокруг лаза (проём 1.02 x 0.66).
	b.box("oak", Vector3(0.0, 0.26, 0.40), Vector3(1.36, 0.12, 0.14))
	b.box("oak", Vector3(0.0, 0.26, -0.40), Vector3(1.36, 0.12, 0.14))
	b.box("dark", Vector3(-0.58, 0.26, 0.0), Vector3(0.14, 0.12, 0.90))
	b.box("dark", Vector3(0.58, 0.26, 0.0), Vector3(0.14, 0.12, 0.90))
	# Тёмный зев: пол, ступень, кадка и банка в глубине, тёплый отсвет.
	b.box("soot", Vector3(0.0, 0.145, 0.0), Vector3(1.00, 0.02, 0.64))
	b.box("dark", Vector3(0.0, 0.245, 0.27), Vector3(0.98, 0.05, 0.14))
	b.cyl("oak", Vector3(-0.27, 0.23, -0.18), 0.11, 0.11, 0.18, 8)
	b.cyl("iron", Vector3(-0.27, 0.26, -0.18), 0.115, 0.115, 0.025, 8)
	b.lathe("amber", Vector3(0.26, 0.155, -0.18),
		[Vector2(0.04, 0.0), Vector2(0.05, 0.03), Vector2(0.05, 0.11), Vector2(0.03, 0.13)], 6)
	b.box("glow", Vector3(0.0, 0.19, -0.315), Vector3(0.24, 0.025, 0.02))
	# Створки лаза: петли по краям, откинуты наружу-вверх; доски, нащельники,
	# кованые петли и кольца-ручки.
	var oa := deg_to_rad(100.0)
	for s: float in [-1.0, 1.0]:
		var hinge := Vector3(s * 0.51, 0.32, 0.0)
		var dd := Vector3(-s * cos(oa), sin(oa), 0.0)
		var nt := Vector3(s * sin(oa), cos(oa), 0.0)
		var rot := Vector3(0.0, 0.0, -s * 100.0)
		var on_lid := func(t: float, z: float, off: float) -> Vector3:
			return hinge + dd * t + nt * off + Vector3(0.0, 0.0, z)
		for i in 4:
			b.box("oak" if i % 2 == 0 else "pine", on_lid.call(0.25, -0.26 + 0.173 * float(i), 0.0),
				Vector3(0.50, 0.045, 0.166), rot)
		for bt: float in [0.07, 0.43]:
			b.box("dark", on_lid.call(bt, 0.0, 0.04), Vector3(0.06, 0.03, 0.69), rot)
		for hz: float in [-0.24, 0.24]:
			b.box("iron", on_lid.call(0.10, hz, 0.062), Vector3(0.20, 0.022, 0.05), rot)
			b.cyl("iron", Vector3(s * 0.525, 0.34, hz), 0.022, 0.022, 0.11, 6)
		b.box("iron", on_lid.call(0.44, 0.0, 0.06), Vector3(0.055, 0.022, 0.13), rot)
		b.tube("iron", [on_lid.call(0.44, -0.05, 0.062), on_lid.call(0.44, -0.05, 0.112),
			on_lid.call(0.44, 0.05, 0.112), on_lid.call(0.44, 0.05, 0.062)], 0.014, 5)
	# Замок с дужкой на лобовой балке сруба.
	b.box("iron", Vector3(0.0, 0.29, 0.478), Vector3(0.07, 0.12, 0.025))
	b.box("brass", Vector3(0.0, 0.225, 0.49), Vector3(0.09, 0.095, 0.035))
	b.tube("iron", [Vector3(-0.03, 0.265, 0.49), Vector3(-0.03, 0.30, 0.49),
		Vector3(0.03, 0.30, 0.49), Vector3(0.03, 0.265, 0.49)], 0.013, 5)
	# Столбы навеса (задние выше), верхние балки, подкосы.
	for sx: float in [-0.66, 0.66]:
		b.box("dark", Vector3(sx, 0.82, 0.40), Vector3(0.11, 1.36, 0.11))
		b.box("dark", Vector3(sx, 0.95, -0.46), Vector3(0.11, 1.62, 0.11))
	b.box("dark", Vector3(0.0, 1.47, 0.40), Vector3(1.48, 0.09, 0.11))
	b.box("dark", Vector3(0.0, 1.71, -0.46), Vector3(1.48, 0.09, 0.11))
	for sx: float in [-0.66, 0.66]:
		b.beam("oak", Vector3(sx, 1.47, 0.40), Vector3(sx, 1.72, -0.46), 0.09)
		b.beam("oak", Vector3(sx, 1.16, 0.40), Vector3(sx - signf(sx) * 0.20, 1.43, 0.40), 0.06)
		b.beam("oak", Vector3(sx, 1.42, -0.46), Vector3(sx - signf(sx) * 0.20, 1.68, -0.46), 0.06)
	# Односкатная крыша: 5 досок, стропила, торцевые ветровые доски.
	for i in 5:
		b.box("oak" if i % 2 == 0 else "dark", Vector3(-0.612 + 0.306 * float(i), 1.665, -0.02),
			Vector3(0.30, 0.055, 1.207), Vector3(16.0, 0.0, 0.0))
	for rx: float in [-0.50, 0.0, 0.50]:
		b.beam("dark", Vector3(rx, 1.437, 0.50), Vector3(rx, 1.757, -0.55), 0.07)
	b.box("dark", Vector3(0.0, 1.50, 0.565), Vector3(1.56, 0.10, 0.04), Vector3(16.0, 0.0, 0.0))
	b.box("dark", Vector3(0.0, 1.825, -0.60), Vector3(1.56, 0.09, 0.04), Vector3(16.0, 0.0, 0.0))
	# Фонарь на передней балке: цепь, колпак, рама со стеклом, донце.
	b.cyl("iron", Vector3(0.0, 1.388, 0.40), 0.012, 0.012, 0.075, 5)
	b.lathe("iron", Vector3(0.0, 1.265, 0.40),
		[Vector2(0.105, 0.0), Vector2(0.10, 0.025), Vector2(0.035, 0.085)], 8, Vector3.ZERO, false, true)
	b.box("glow", Vector3(0.0, 1.19, 0.40), Vector3(0.105, 0.15, 0.105))
	for fx: float in [-0.062, 0.062]:
		for fz: float in [-0.062, 0.062]:
			b.box("iron", Vector3(fx, 1.19, 0.40 + fz), Vector3(0.022, 0.17, 0.022))
	b.box("iron", Vector3(0.0, 1.10, 0.40), Vector3(0.145, 0.03, 0.145))
	b.ball("iron", Vector3(0.0, 1.075, 0.40), Vector3(0.028, 0.028, 0.028), 6, 3)
	# Связка сушёных трав под передней балкой.
	for hx: float in [0.36, 0.45]:
		b.box("dark", Vector3(hx, 1.385, 0.36), Vector3(0.012, 0.08, 0.012))
		b.ball("felt", Vector3(hx, 1.30, 0.36), Vector3(0.045, 0.08, 0.042), 6, 3)
	# Корзина с картошкой и ящик с банками у входа.
	b.lathe("oak", Vector3(-0.46, 0.0, 0.65),
		[Vector2(0.10, 0.0), Vector2(0.135, 0.09), Vector2(0.145, 0.19), Vector2(0.13, 0.19),
			Vector2(0.125, 0.09)], 10, Vector3.ZERO, true, false)
	b.lathe("dark", Vector3(-0.46, 0.0, 0.65),
		[Vector2(0.131, 0.015), Vector2(0.141, 0.035), Vector2(0.131, 0.055)], 10, Vector3.ZERO, false, false)
	b.lathe("dark", Vector3(-0.46, 0.0, 0.65),
		[Vector2(0.142, 0.115), Vector2(0.15, 0.135), Vector2(0.142, 0.155)], 10, Vector3.ZERO, false, false)
	b.ball("bread", Vector3(-0.50, 0.185, 0.62), Vector3(0.05, 0.04, 0.045), 6, 3)
	b.ball("bread", Vector3(-0.42, 0.19, 0.68), Vector3(0.048, 0.038, 0.044), 6, 3)
	b.ball("bread", Vector3(-0.46, 0.21, 0.60), Vector3(0.045, 0.036, 0.04), 6, 3)
	b.box("oak", Vector3(0.42, 0.10, 0.62), Vector3(0.24, 0.20, 0.20))
	for sy: float in [0.05, 0.15]:
		b.box("dark", Vector3(0.42, sy, 0.723), Vector3(0.24, 0.045, 0.018))
	for bx: float in [0.34, 0.50]:
		b.box("dark", Vector3(bx, 0.10, 0.62), Vector3(0.03, 0.20, 0.22))
	# Прижимные лаги поперёк досок крыши.
	for rz: float in [-0.33, 0.36]:
		b.box("oak", Vector3(0.0, 1.6925 - 0.287 * (rz + 0.02) + 0.008, rz),
			Vector3(1.54, 0.022, 0.055), Vector3(16.0, 0.0, 0.0))
	b.lathe("amber", Vector3(0.36, 0.15, 0.62),
		[Vector2(0.035, 0.0), Vector2(0.044, 0.025), Vector2(0.044, 0.09), Vector2(0.026, 0.11)], 6)
	b.lathe("amber", Vector3(0.48, 0.15, 0.60),
		[Vector2(0.035, 0.0), Vector2(0.042, 0.025), Vector2(0.042, 0.07), Vector2(0.025, 0.09)], 6)


func _model_rubble(b: KvassModels.Builder) -> void:
	# Завал: земля под кучей, поваленные брёвна с корой и светлыми спилами,
	# обломки досок и брусьев крест-накрест, валуны, кирпичный бой, щепки и
	# хворост. Верх опирается на нижние брёвна, ничего не висит в воздухе.
	var log_between := func(key: String, a: Vector3, c: Vector3, r1: float, r2: float, segs: int) -> void:
		var d := c - a
		var dir := d.normalized()
		var rot := Basis(Quaternion(Vector3.UP, dir)).get_euler() * (180.0 / PI)
		b.cyl(key, (a + c) * 0.5, r1, r2, d.length(), segs, rot)
		b.cyl("pine", a - dir * 0.004, r1 * 0.72, r1 * 0.72, 0.016, segs, rot)
		b.cyl("pine", c + dir * 0.004, r2 * 0.72, r2 * 0.72, 0.016, segs, rot)
	var box_between := func(key: String, a: Vector3, c: Vector3, size: Vector3) -> void:
		var d := c - a
		var rot := Basis(Quaternion(Vector3.UP, d.normalized())).get_euler() * (180.0 / PI)
		b.box(key, (a + c) * 0.5, Vector3(size.x, d.length(), size.z), rot)
	# Земля под завалом.
	b.ball("dark", Vector3(0.0, 0.055, 0.02), Vector3(0.66, 0.055, 0.46), 12, 3)
	b.ball("oak", Vector3(0.22, 0.05, 0.30), Vector3(0.26, 0.05, 0.15), 8, 3)
	# Брёвна: два нижних вдоль X, поперечное на них, верхнее, подпорка сбоку.
	log_between.call("oak", Vector3(-0.66, 0.19, -0.24), Vector3(0.60, 0.20, -0.20), 0.19, 0.17, 10)
	log_between.call("dark", Vector3(-0.42, 0.16, 0.26), Vector3(0.46, 0.16, 0.24), 0.155, 0.14, 10)
	log_between.call("oak", Vector3(-0.46, 0.47, 0.40), Vector3(0.36, 0.52, -0.38), 0.16, 0.145, 10)
	log_between.call("dark", Vector3(-0.18, 0.74, -0.04), Vector3(0.32, 0.715, 0.09), 0.13, 0.12, 9)
	log_between.call("oak", Vector3(0.52, 0.095, 0.46), Vector3(0.16, 0.56, 0.18), 0.10, 0.085, 8)
	# Сломанный столп, подпирающий поперечное бревно сзади, и обломок бруса.
	b.beam("dark", Vector3(0.38, 0.02, -0.28), Vector3(0.29, 0.94, -0.26), 0.13)
	b.beam("dark", Vector3(-0.64, 0.06, 0.34), Vector3(0.10, 0.60, -0.22), 0.11)
	# Доски: одна на верхнем бревне, вторая прислонена к куче, третья сломана на земле.
	box_between.call("brick_light", Vector3(-0.28, 0.88, 0.02), Vector3(0.44, 0.84, 0.12), Vector3(0.17, 0.0, 0.05))
	box_between.call("oak", Vector3(0.02, 0.03, 0.52), Vector3(0.18, 0.90, 0.10), Vector3(0.16, 0.0, 0.045))
	box_between.call("oak", Vector3(-0.52, 0.03, 0.46), Vector3(-0.36, 0.04, 0.62), Vector3(0.13, 0.0, 0.045))
	# Валуны (матовые серые и замшелые) и один светлый камень.
	b.ball("wool", Vector3(-0.50, 0.09, 0.42), Vector3(0.16, 0.09, 0.12), 7, 3)
	b.ball("wool", Vector3(0.56, 0.10, 0.24), Vector3(0.15, 0.10, 0.13), 7, 3)
	b.ball("wool", Vector3(0.40, 0.08, -0.44), Vector3(0.12, 0.08, 0.09), 6, 3)
	b.ball("felt", Vector3(-0.56, 0.07, -0.34), Vector3(0.10, 0.07, 0.09), 6, 3)
	b.ball("wool", Vector3(0.50, 0.40, -0.18), Vector3(0.12, 0.09, 0.10), 7, 3)
	b.ball("wool", Vector3(-0.20, 0.05, 0.52), Vector3(0.08, 0.05, 0.06), 6, 3)
	# Кирпичный бой.
	b.box("brick", Vector3(0.34, 0.035, 0.46), Vector3(0.19, 0.07, 0.10), Vector3(0.0, 25.0, 0.0))
	b.box("brick_light", Vector3(-0.12, 0.035, 0.50), Vector3(0.18, 0.07, 0.095), Vector3(0.0, -40.0, 0.0))
	b.box("brick", Vector3(0.63, 0.035, 0.04), Vector3(0.19, 0.07, 0.10), Vector3(0.0, 75.0, 0.0))
	b.box("brick", Vector3(0.02, 0.035, -0.50), Vector3(0.19, 0.07, 0.10), Vector3(0.0, 20.0, 0.0))
	# Щепки и хворост.
	var chips := [
		[-0.32, 0.46, 20.0], [-0.02, 0.53, 65.0], [0.12, 0.44, -30.0], [0.46, 0.49, 10.0],
		[0.62, 0.40, 80.0], [-0.62, 0.14, -55.0], [0.30, 0.36, 45.0]]
	for i in chips.size():
		var ch: Array = chips[i]
		b.box("linen" if i % 2 == 0 else "oak", Vector3(ch[0], 0.03, ch[1]),
			Vector3(0.11, 0.02, 0.045), Vector3(0.0, ch[2], 0.0))
	b.box("linen", Vector3(0.02, 0.885, 0.09), Vector3(0.10, 0.02, 0.045), Vector3(0.0, 30.0, 0.0))
	log_between.call("dark", Vector3(0.22, 0.025, 0.545), Vector3(0.50, 0.035, 0.50), 0.026, 0.016, 5)
	log_between.call("dark", Vector3(-0.70, 0.03, 0.10), Vector3(-0.48, 0.05, 0.24), 0.024, 0.016, 5)
