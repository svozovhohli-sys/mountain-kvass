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
var _rubble_hatch: Node3D = null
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
			_set_box(Vector3(2.12, 1.60, 1.60), Vector3(0.0, 0.80, 0.04))
		"crusher":
			_set_box(Vector3(1.35, 1.58, 1.12), Vector3(0.03, 0.79, 0.07))
		"mash_tun":
			_set_box(Vector3(1.48, 2.28, 1.48), Vector3(0.0, 1.14, 0.0))
		"cellar":
			_set_box(Vector3(1.66, 1.88, 1.52), Vector3(0.0, 0.94, 0.08))
		"rubble":
			# Куча шире и выше старого люка; по краям — запас под брёвна и доски.
			_set_box(Vector3(2.52, 1.66, 2.24), Vector3(0.0, 0.83, 0.0))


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
			return "[E] Разобрать завал (старый погреб)"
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


## Спрятать кучу брёвен, показать расчищенный люк погреба и выключить
## коллайдер, если завал уже разобран (вызывает и сама станция, и зона хутора).
func refresh_cleared() -> void:
	if kind != "rubble":
		return
	var cleared := _rubble_cleared()
	if _rubble_visual != null:
		_rubble_visual.visible = not cleared
	if _rubble_hatch != null:
		_rubble_hatch.visible = cleared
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
	if kind == "rubble":
		_build_rubble_visual()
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
	if b.verts.is_empty():
		return
	var model := KvassModels._finish(b, "Model")
	add_child(model)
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
	# Кеговая: дубовые козлы-станок на полозьях (стойки с раскосами, верхние
	# и средние ригели), две лежачие клёпочные бочки в обручах с пробками,
	# у левой — латунный кран с лейкой-струёй и ведром на табурете, у правой —
	# воронка; подвесная вывеска с латунной плашкой, ящик с бутылками на полке,
	# запасная кега на земле слева.
	for sz: float in [-0.30, 0.30]:
		b.box("dark", Vector3(0.0, 0.07, sz), Vector3(1.90, 0.14, 0.16))
		for sx: float in [-0.93, 0.93]:
			b.box("iron", Vector3(sx, 0.07, sz), Vector3(0.10, 0.16, 0.18))
	for sx: float in [-0.80, 0.80]:
		b.box("oak", Vector3(sx, 0.155, 0.0), Vector3(0.18, 0.09, 0.78))
		for sz: float in [-0.30, 0.30]:
			b.box("dark", Vector3(sx, 0.78, sz), Vector3(0.14, 1.18, 0.14))
			b.box("oak", Vector3(sx, 1.385, sz), Vector3(0.20, 0.05, 0.20))
			b.box("iron", Vector3(sx, 0.30, sz), Vector3(0.155, 0.07, 0.155))
		# Раскосы крест-накрест в торцевой раме.
		b.beam("oak", Vector3(sx, 0.24, -0.27), Vector3(sx, 1.22, 0.27), 0.055)
		b.beam("oak", Vector3(sx, 0.24, 0.27), Vector3(sx, 1.22, -0.27), 0.055)
		b.ball("brass", Vector3(sx, 0.73, 0.0), Vector3(0.045, 0.045, 0.045), 8, 4)
		b.box("oak", Vector3(sx, 0.69, 0.0), Vector3(0.10, 0.085, 0.64))
	# Верхние и нижние обвязки вдоль станка.
	for sz: float in [-0.30, 0.30]:
		b.box("oak", Vector3(0.0, 1.30, sz), Vector3(1.66, 0.095, 0.11))
		b.box("oak", Vector3(0.0, 0.42, sz), Vector3(1.66, 0.07, 0.09))
		b.box("pine", Vector3(0.0, 1.24, sz), Vector3(1.58, 0.035, 0.075))
	# Опорные рельсы под бочками.
	for sz: float in [-0.20, 0.20]:
		b.box("pine", Vector3(0.0, 0.688, sz), Vector3(1.64, 0.068, 0.09))
	# Две лежачие бочки из клёпок (тело вращения) с обручами, донышками и пробками.
	var barrel_prof: Array = [Vector2(0.192, -0.31), Vector2(0.222, -0.21), Vector2(0.243, 0.0),
		Vector2(0.222, 0.21), Vector2(0.192, 0.31)]
	for bi in 2:
		var cx := -0.40 + 0.80 * float(bi)
		b.lathe("oak" if bi == 0 else "oak_light", Vector3(cx, 0.86, 0.0), barrel_prof, 16,
			Vector3(0.0, 0.0, 90.0), true, true)
		for hx: float in [-0.22, -0.09, 0.09, 0.22]:
			var hr := 0.224 if absf(hx) > 0.15 else 0.247
			b.cyl("iron", Vector3(cx + hx, 0.86, 0.0), hr, hr, 0.04, 16, Vector3(0.0, 0.0, 90.0))
			for k in 4:
				var ha := TAU * (float(k) + 0.5) / 4.0 + 0.4 * float(bi)
				b.ball("brass", Vector3(cx + hx, 0.86 + sin(ha) * (hr + 0.004), cos(ha) * (hr + 0.004)),
					Vector3(0.03, 0.018, 0.018), 6, 3)
		for ex: float in [-0.312, 0.312]:
			b.cyl("oak_dark", Vector3(cx + ex, 0.86, 0.0), 0.165, 0.165, 0.022, 14, Vector3(0.0, 0.0, 90.0))
			b.cyl("dark", Vector3(cx + ex * 1.03, 0.86, 0.0), 0.032, 0.032, 0.018, 8, Vector3(0.0, 0.0, 90.0))
		# Пробка-шпунт сверху и клинья-башмаки на рельсах.
		b.cyl("oak_dark", Vector3(cx, 1.108, 0.0), 0.040, 0.036, 0.03, 10)
	# Клинья-упоры под бочками на рельсах.
	for cx: float in [-0.40, 0.40]:
		for sx: float in [-0.30, 0.30]:
			for sz: float in [-0.20, 0.20]:
				b.box("dark", Vector3(cx + sx, 0.762, sz * 1.32), Vector3(0.07, 0.09, 0.06),
					Vector3(0.0, 0.0, -signf(sx) * 18.0))
	# Левая бочка: латунный кран с вентилем, струя и ведро на табурете.
	b.cyl("brass", Vector3(-0.40, 0.755, 0.255), 0.036, 0.036, 0.15, 10, Vector3(90.0, 0.0, 0.0))
	b.cyl("brass", Vector3(-0.40, 0.755, 0.20), 0.062, 0.062, 0.035, 10, Vector3(90.0, 0.0, 0.0))
	var spout: Array[Vector3] = [Vector3(-0.40, 0.755, 0.325), Vector3(-0.40, 0.755, 0.375),
		Vector3(-0.40, 0.71, 0.385), Vector3(-0.40, 0.675, 0.385)]
	b.tube("brass", spout, 0.022, 8)
	b.beam("iron", Vector3(-0.40, 0.775, 0.29), Vector3(-0.40, 0.855, 0.315), 0.028)
	b.ball("oak", Vector3(-0.40, 0.865, 0.318), Vector3(0.034, 0.034, 0.034), 8, 4)
	b.cyl("amber", Vector3(-0.40, 0.60, 0.385), 0.009, 0.012, 0.125, 6)
	b.ball("glass", Vector3(-0.40, 0.62, 0.385), Vector3(0.016, 0.022, 0.016), 6, 3)
	# Табурет и ведро с квасом под краном.
	var st := Vector3(-0.40, 0.0, 0.37)
	b.cyl("oak", st + Vector3(0.0, 0.385, 0.0), 0.14, 0.14, 0.035, 10)
	b.cyl("dark", st + Vector3(0.0, 0.36, 0.0), 0.115, 0.115, 0.03, 8)
	for k in 3:
		var la := TAU * float(k) / 3.0 + 0.4
		b.beam("dark", st + Vector3(sin(la) * 0.10, 0.36, cos(la) * 0.10),
			st + Vector3(sin(la) * 0.125, 0.0, cos(la) * 0.125), 0.035)
	b.lathe("oak_light", st + Vector3(0.0, 0.405, 0.0), [Vector2(0.072, 0.0), Vector2(0.092, 0.155),
		Vector2(0.083, 0.155), Vector2(0.065, 0.02)], 10, Vector3.ZERO, true, false)
	b.cyl("iron", st + Vector3(0.0, 0.455, 0.0), 0.085, 0.087, 0.024, 10)
	b.cyl("iron", st + Vector3(0.0, 0.525, 0.0), 0.094, 0.096, 0.024, 10)
	b.cyl("wort", st + Vector3(0.0, 0.505, 0.0), 0.080, 0.080, 0.016, 10)
	b.cyl("linen", st + Vector3(0.0, 0.514, 0.0), 0.050, 0.050, 0.006, 8)
	b.cyl("amber", st + Vector3(0.0, 0.517, 0.0), 0.022, 0.022, 0.006, 8)
	var bail: Array[Vector3] = []
	for k in 7:
		var ba := PI * float(k) / 6.0
		bail.append(st + Vector3(0.0, 0.565, 0.0) + Vector3(cos(ba) * 0.098, sin(ba) * 0.115, 0.0))
	b.tube("iron", bail, 0.011, 5)
	# Правая бочка: латунная воронка в шпунте.
	b.lathe("brass", Vector3(0.40, 1.112, 0.0), [Vector2(0.028, 0.0), Vector2(0.105, 0.115),
		Vector2(0.112, 0.118), Vector2(0.10, 0.115), Vector2(0.028, 0.028)], 12,
		Vector3.ZERO, false, false)
	b.ball("bread", Vector3(0.40, 1.135, 0.0), Vector3(0.055, 0.02, 0.055), 6, 3)
	# Подвесная вывеска с латунной плашкой и гербом-кегой.
	for sx: float in [-0.23, 0.23]:
		b.beam("iron", Vector3(sx, 1.245, 0.30), Vector3(sx, 1.175, 0.345), 0.022)
	b.box("oak", Vector3(0.0, 1.055, 0.35), Vector3(0.58, 0.25, 0.04))
	for sy: float in [0.94, 1.17]:
		b.box("dark", Vector3(0.0, sy, 0.352), Vector3(0.63, 0.04, 0.05))
	for sx: float in [-0.28, 0.28]:
		b.box("dark", Vector3(sx, 1.055, 0.352), Vector3(0.04, 0.25, 0.05))
	b.box("brass", Vector3(0.0, 1.055, 0.372), Vector3(0.40, 0.115, 0.014))
	b.cyl("brass", Vector3(0.0, 1.055, 0.385), 0.042, 0.042, 0.02, 10, Vector3(90.0, 0.0, 0.0))
	for q: Vector2 in [Vector2(-0.175, 1.10), Vector2(0.175, 1.10), Vector2(-0.175, 1.01), Vector2(0.175, 1.01)]:
		b.ball("dark", Vector3(q.x, q.y, 0.382), Vector3(0.018, 0.018, 0.012), 6, 3)
	# Полка между стойками и ящик с бутылками под бочками.
	for sx: float in [-0.52, 0.52]:
		b.box("oak", Vector3(sx, 0.16, 0.0), Vector3(0.07, 0.06, 0.64))
	b.box("oak", Vector3(0.0, 0.202, 0.0), Vector3(1.08, 0.035, 0.36))
	for row in 2:
		var wy := 0.275 + 0.07 * float(row)
		b.box("oak" if row == 0 else "pine", Vector3(0.0, wy, 0.135), Vector3(0.44, 0.062, 0.026))
		b.box("pine" if row == 0 else "oak", Vector3(0.0, wy, -0.135), Vector3(0.44, 0.062, 0.026))
		b.box("pine" if row == 0 else "oak", Vector3(0.21, wy, 0.0), Vector3(0.026, 0.062, 0.30))
		b.box("oak" if row == 0 else "pine", Vector3(-0.21, wy, 0.0), Vector3(0.026, 0.062, 0.30))
	b.box("dark", Vector3(0.0, 0.228, 0.0), Vector3(0.42, 0.025, 0.28))
	for sx: float in [-0.21, 0.21]:
		for sz: float in [-0.135, 0.135]:
			b.box("dark", Vector3(sx, 0.32, sz), Vector3(0.04, 0.20, 0.04))
	for sx: float in [-0.14, 0.0, 0.14]:
		for sz: float in [-0.07, 0.07]:
			b.cyl("amber", Vector3(sx, 0.315, sz), 0.038, 0.036, 0.15, 8)
			b.cyl("birch", Vector3(sx, 0.42, sz), 0.016, 0.016, 0.06, 6)
			b.cyl("oak_dark", Vector3(sx, 0.455, sz), 0.018, 0.018, 0.016, 6)
	# Запасная кега на земле слева.
	var kp := Vector3(-1.28, 0.0, 0.14)
	b.lathe("oak", kp, [Vector2(0.135, 0.0), Vector2(0.158, 0.09), Vector2(0.17, 0.26),
		Vector2(0.158, 0.43), Vector2(0.135, 0.52)], 14, Vector3.ZERO, true, true)
	b.cyl("iron", kp + Vector3(0.0, 0.10, 0.0), 0.162, 0.164, 0.035, 14)
	b.cyl("iron", kp + Vector3(0.0, 0.42, 0.0), 0.162, 0.164, 0.035, 14)
	b.cyl("iron", kp + Vector3(0.0, 0.20, 0.0), 0.168, 0.174, 0.032, 14)
	b.cyl("iron", kp + Vector3(0.0, 0.32, 0.0), 0.174, 0.168, 0.032, 14)
	b.cyl("oak_dark", kp + Vector3(0.0, 0.522, 0.0), 0.118, 0.118, 0.016, 12)
	b.cyl("dark", kp + Vector3(0.0, 0.538, 0.0), 0.034, 0.030, 0.024, 8)
	b.cyl("brass", kp + Vector3(0.21, 0.14, 0.0), 0.026, 0.026, 0.11, 8, Vector3(0.0, 0.0, 90.0))
	b.cyl("brass", kp + Vector3(0.162, 0.14, 0.0), 0.05, 0.05, 0.03, 8, Vector3(0.0, 0.0, 90.0))
	b.beam("iron", kp + Vector3(0.235, 0.16, 0.0), kp + Vector3(0.255, 0.235, 0.03), 0.024)
	b.ball("oak", kp + Vector3(0.258, 0.245, 0.032), Vector3(0.03, 0.03, 0.03), 6, 3)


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
	# Винтовой пресс для сока: дубовая станина на полозьях с железными башмаками,
	# две мощные стойки с накладками и раскосами, верхняя балка с болтами,
	# деревянный винт с чугунной резьбой, томми-бар с рукоятями, давящая доска,
	# клёпочная корзина с тремя кругами мезги на льняных салфетках, стальной
	# поддон со сливным жёлобом и ведром сока, ящик с ягодами на станине.
	for sx: float in [-0.40, 0.40]:
		b.box("dark", Vector3(sx, 0.065, 0.10), Vector3(0.14, 0.13, 0.90))
		for sz: float in [-0.33, 0.53]:
			b.box("iron", Vector3(sx, 0.065, sz), Vector3(0.16, 0.15, 0.08))
			b.box("iron", Vector3(sx, 0.115, sz), Vector3(0.11, 0.03, 0.04))
	for sz: float in [-0.17, 0.37]:
		b.box("oak", Vector3(0.0, 0.145, sz), Vector3(0.80, 0.09, 0.12))
	# Дощатая станина с тёмным настилом и железными углами.
	b.box("oak", Vector3(0.0, 0.20, 0.10), Vector3(1.08, 0.10, 0.84))
	b.box("dark", Vector3(0.0, 0.27, 0.10), Vector3(1.14, 0.04, 0.90))
	for sx: float in [-0.50, 0.50]:
		for sz: float in [-0.28, 0.48]:
			b.box("iron", Vector3(sx, 0.22, sz), Vector3(0.075, 0.12, 0.075))
			b.ball("brass", Vector3(sx, 0.27, sz), Vector3(0.026, 0.02, 0.026), 6, 3)
	# Стойки с железными хомутами и раскосами к верхней балке.
	for sx: float in [-0.44, 0.44]:
		b.box("dark", Vector3(sx, 1.02, 0.08), Vector3(0.13, 1.48, 0.15))
		b.box("iron", Vector3(sx, 0.38, 0.08), Vector3(0.155, 0.075, 0.175))
		b.box("iron", Vector3(sx, 1.56, 0.08), Vector3(0.155, 0.07, 0.175))
		b.box("oak", Vector3(sx, 0.97, 0.163), Vector3(0.085, 1.10, 0.022))
		b.beam("oak", Vector3(sx * 0.94, 1.34, 0.08), Vector3(signf(sx) * 0.20, 1.64, 0.08), 0.06)
	# Верхняя балка с тёмным настилом и латунными болтами.
	b.box("oak", Vector3(0.0, 1.70, 0.08), Vector3(1.12, 0.13, 0.20))
	b.box("dark", Vector3(0.0, 1.78, 0.08), Vector3(1.16, 0.03, 0.22))
	for sx: float in [-0.44, 0.44]:
		for sz: float in [0.185, -0.02]:
			b.ball("brass", Vector3(sx, 1.70, sz), Vector3(0.036, 0.036, 0.022), 8, 3)
	# Винт: тёмное дерево, девять витков чугунной резьбы, латунный воротник.
	b.cyl("oak_dark", Vector3(0.0, 1.215, 0.10), 0.058, 0.058, 1.10, 12)
	for k in 9:
		b.cyl("iron", Vector3(0.0, 0.78 + 0.09 * float(k), 0.10), 0.085, 0.085, 0.03, 12)
	b.cyl("brass", Vector3(0.0, 1.615, 0.10), 0.105, 0.105, 0.045, 12)
	# Головка винта и томми-бар с деревянными рукоятями.
	b.box("dark", Vector3(0.0, 1.83, 0.10), Vector3(0.17, 0.09, 0.17))
	b.cyl("iron", Vector3(0.0, 1.83, 0.10), 0.026, 0.026, 0.82, 8, Vector3(0.0, 0.0, 90.0))
	for sx: float in [-0.43, 0.43]:
		b.cyl("oak", Vector3(sx, 1.83, 0.10), 0.036, 0.032, 0.16, 8, Vector3(0.0, 0.0, 90.0))
		b.ball("brass", Vector3(sx * 1.21, 1.83, 0.10), Vector3(0.032, 0.032, 0.032), 6, 3)
		b.cyl("brass", Vector3(sx * 0.83, 1.83, 0.10), 0.040, 0.040, 0.022, 8, Vector3(0.0, 0.0, 90.0))
	# Давящая доска с чугунным обручем и бобышкой под винт.
	b.cyl("oak", Vector3(0.0, 0.645, 0.10), 0.285, 0.285, 0.06, 14)
	b.cyl("iron", Vector3(0.0, 0.628, 0.10), 0.293, 0.293, 0.032, 14)
	b.cyl("dark", Vector3(0.0, 0.70, 0.10), 0.085, 0.07, 0.055, 10)
	for k in 4:
		var wa := TAU * float(k) / 4.0 + PI * 0.25
		b.box("iron", Vector3(sin(wa) * 0.20, 0.682, 0.10 + cos(wa) * 0.20), Vector3(0.11, 0.03, 0.05),
			Vector3(0.0, rad_to_deg(wa), 0.0))
	# Стальной поддон-лоток под корзиной.
	b.cyl("steel", Vector3(0.0, 0.305, 0.10), 0.36, 0.37, 0.03, 16)
	b.cyl("iron", Vector3(0.0, 0.318, 0.10), 0.355, 0.355, 0.008, 16)
	# Корзина из 14 клёпок с двумя чугунными обручами.
	for k in 14:
		var ka := TAU * (float(k) + 0.5) / 14.0
		b.box("oak" if k % 2 == 0 else "pine",
			Vector3(sin(ka) * 0.285, 0.44, 0.10 + cos(ka) * 0.285),
			Vector3(0.128, 0.25, 0.030), Vector3(0.0, rad_to_deg(ka), 0.0))
	for hy: float in [0.37, 0.535]:
		b.lathe("iron", Vector3(0.0, hy, 0.10), [Vector2(0.303, 0.0), Vector2(0.313, 0.007),
			Vector2(0.313, 0.030), Vector2(0.303, 0.037)], 14, Vector3.ZERO, false, false)
	# Три круга мезги на льняных салфетках с потёками сока.
	for ci in 3:
		var cy := 0.365 + 0.092 * float(ci)
		b.cyl("linen", Vector3(0.0, cy - 0.036, 0.10), 0.262, 0.262, 0.016, 14)
		b.cyl("red", Vector3(0.0, cy, 0.10), 0.240, 0.246, 0.08, 14)
		b.cyl("red_dark", Vector3(0.0, cy + 0.036, 0.10), 0.235, 0.235, 0.012, 14)
	b.cyl("linen", Vector3(0.0, 0.605, 0.10), 0.268, 0.268, 0.016, 14)
	for k in 5:
		var ja := TAU * float(k) / 5.0 + 0.3
		b.cyl("amber", Vector3(sin(ja) * 0.25, 0.50 + 0.02 * float(k % 2), 0.10 + cos(ja) * 0.25),
			0.014, 0.010, 0.07, 6)
	# Уголок льняной салфетки свисает через край корзины.
	b.box("linen", Vector3(0.255, 0.545, 0.325), Vector3(0.075, 0.11, 0.014), Vector3(0.20, 0.72, 0.12))
	b.box("linen", Vector3(0.282, 0.59, 0.272), Vector3(0.085, 0.014, 0.085), Vector3(0.0, 0.72, 0.0))
	# Сливной жёлоб из поддона в ведро.
	var spout: Array[Vector3] = [Vector3(0.14, 0.318, 0.35), Vector3(0.22, 0.315, 0.385),
		Vector3(0.30, 0.305, 0.39)]
	b.tube("steel", spout, 0.022, 8)
	b.ball("amber", Vector3(0.30, 0.283, 0.39), Vector3(0.015, 0.024, 0.015), 6, 3)
	# Ведро с соком на станине справа-спереди.
	var bk := Vector3(0.34, 0.29, 0.365)
	b.lathe("oak_light", bk, [Vector2(0.085, 0.0), Vector2(0.112, 0.22), Vector2(0.101, 0.22),
		Vector2(0.078, 0.02)], 10, Vector3.ZERO, true, false)
	b.cyl("iron", bk + Vector3(0.0, 0.065, 0.0), 0.097, 0.100, 0.026, 10)
	b.cyl("iron", bk + Vector3(0.0, 0.165, 0.0), 0.109, 0.112, 0.026, 10)
	b.cyl("amber", bk + Vector3(0.0, 0.185, 0.0), 0.095, 0.095, 0.014, 10)
	b.cyl("linen", bk + Vector3(0.0, 0.194, 0.0), 0.055, 0.055, 0.006, 8)
	var bail: Array[Vector3] = []
	for k in 7:
		var ba := PI * float(k) / 6.0
		bail.append(bk + Vector3(0.0, 0.225, 0.0) + Vector3(cos(ba) * 0.108, sin(ba) * 0.12, 0.0))
	b.tube("iron", bail, 0.011, 5)
	# Ящик с ягодами на станине слева-спереди.
	var cc := Vector3(-0.33, 0.29, 0.37)
	b.box("dark", cc + Vector3(0.0, 0.012, 0.0), Vector3(0.30, 0.024, 0.25))
	for row in 2:
		var wy := 0.05 + 0.058 * float(row)
		b.box("oak" if row == 0 else "pine", cc + Vector3(0.0, wy, 0.12), Vector3(0.31, 0.05, 0.022))
		b.box("pine" if row == 0 else "oak", cc + Vector3(0.0, wy, -0.12), Vector3(0.31, 0.05, 0.022))
		b.box("pine" if row == 0 else "oak", cc + Vector3(0.145, wy, 0.0), Vector3(0.022, 0.05, 0.245))
		b.box("oak" if row == 0 else "pine", cc + Vector3(-0.145, wy, 0.0), Vector3(0.022, 0.05, 0.245))
	for sx: float in [-0.15, 0.15]:
		for sz: float in [-0.125, 0.125]:
			b.box("dark", cc + Vector3(sx, 0.09, sz), Vector3(0.032, 0.17, 0.032))
	var berry_pos: Array[Vector3] = [Vector3(-0.09, 0.135, 0.05), Vector3(-0.02, 0.145, -0.04),
		Vector3(0.05, 0.14, 0.06), Vector3(0.10, 0.135, -0.05), Vector3(-0.05, 0.14, -0.08),
		Vector3(0.0, 0.165, 0.0), Vector3(0.07, 0.15, 0.0), Vector3(-0.10, 0.14, -0.02)]
	for bi in berry_pos.size():
		b.ball("red" if bi % 3 != 1 else "shirt", cc + berry_pos[bi],
			Vector3(0.042, 0.040, 0.042), 6, 3)
	b.box("felt", cc + Vector3(0.01, 0.192, 0.0), Vector3(0.07, 0.012, 0.04), Vector3(0.0, 0.5, 0.2))


func _model_icehouse(b: KvassModels.Builder) -> void:
	# Ледник-сруб: каменный цоколь на полозьях, стены из четырёх венцов
	# окорённых брёвен со светлыми торцами, двускатная дерновая крыша на
	# берестяной подкладке (пласты дёрна, кустики травы, жерди-прижимы,
	# перекрещенные шесты на коньках), приоткрытая дощатая дверь на кованых
	# петлях, тёмное нутро с соломой и глыбами льда, штабель льда в опилках
	# с воткнутым топориком, кадка с ледяной водой и черпаком, сосульки.
	# Полозья и каменный цоколь.
	for sz: float in [-0.27, 0.27]:
		b.box("dark", Vector3(0.0, 0.0425, sz), Vector3(1.56, 0.085, 0.14))
	for k in 6:
		var px := -0.625 + 0.25 * float(k)
		for sz: float in [-0.43, 0.43]:
			var sh := 0.115 + (0.02 if (k + (1 if sz > 0.0 else 0)) % 2 == 0 else 0.0)
			b.box("wool" if (k * 2 + (1 if sz > 0.0 else 0)) % 5 == 0 else "stone",
				Vector3(px, sh * 0.5, sz), Vector3(0.232, sh, 0.17))
	for side: float in [-1.0, 1.0]:
		for sz: float in [-0.27, 0.0, 0.27]:
			b.box("stone" if sz == 0.0 else "wool", Vector3(side * 0.70, 0.06, sz),
				Vector3(0.16, 0.12, 0.215))
	# Четыре венца брёвен: задняя стена, половинки передней с проёмом, боковые.
	for row in 4:
		var ly := 0.30 + 0.15 * float(row)
		var lmat := "oak" if row % 2 == 0 else "oak_light"
		var fmat := "oak_light" if row % 2 == 0 else "oak"
		b.cyl(lmat, Vector3(0.0, ly, -0.42), 0.075, 0.075, 1.54, 8, Vector3(0.0, 0.0, 90.0))
		for sx: float in [-0.771, 0.771]:
			b.cyl("pine", Vector3(sx, ly, -0.42), 0.057, 0.057, 0.014, 8, Vector3(0.0, 0.0, 90.0))
		for side: float in [-1.0, 1.0]:
			b.cyl(fmat, Vector3(side * 0.49, ly, 0.42), 0.075, 0.075, 0.56, 8, Vector3(0.0, 0.0, 90.0))
			b.cyl("pine", Vector3(side * 0.771, ly, 0.42), 0.057, 0.057, 0.014, 8, Vector3(0.0, 0.0, 90.0))
			b.cyl(lmat if side < 0.0 else fmat, Vector3(side * 0.70, ly, 0.0), 0.075, 0.075, 1.04, 8,
				Vector3(90.0, 0.0, 0.0))
			for sz: float in [-0.521, 0.521]:
				b.cyl("pine", Vector3(side * 0.70, ly, sz), 0.057, 0.057, 0.014, 8,
					Vector3(90.0, 0.0, 0.0))
	# Верхние обвязки, наличники двери, порог и каменная приступка.
	for sz: float in [-0.42, 0.42]:
		b.box("oak", Vector3(0.0, 0.86, sz), Vector3(1.64, 0.07, 0.14))
	for side: float in [-1.0, 1.0]:
		b.box("oak", Vector3(side * 0.70, 0.86, 0.0), Vector3(0.14, 0.07, 1.18))
		b.box("dark", Vector3(side * 0.225, 0.48, 0.42), Vector3(0.07, 0.70, 0.16))
		b.box("iron", Vector3(side * 0.225, 0.26, 0.50), Vector3(0.045, 0.065, 0.045))
		b.box("iron", Vector3(side * 0.225, 0.72, 0.50), Vector3(0.045, 0.065, 0.045))
	b.box("oak", Vector3(0.0, 0.865, 0.42), Vector3(0.60, 0.08, 0.17))
	b.box("oak", Vector3(0.0, 0.165, 0.42), Vector3(0.52, 0.08, 0.17))
	b.box("stone", Vector3(0.0, 0.03, 0.55), Vector3(0.54, 0.06, 0.20))
	# Тёмное нутро: пол, стены, потолок и соломенная подстилка.
	b.box("dark", Vector3(0.0, 0.19, 0.0), Vector3(1.30, 0.06, 0.80))
	b.box("soot", Vector3(0.0, 0.52, -0.35), Vector3(1.26, 0.68, 0.03))
	for side: float in [-1.0, 1.0]:
		b.box("soot", Vector3(side * 0.635, 0.52, 0.0), Vector3(0.03, 0.68, 0.78))
	b.box("soot", Vector3(0.0, 0.865, 0.0), Vector3(1.26, 0.03, 0.80))
	# Глыба льда: полупрозрачная оболочка, светлое ядро и голубой поясок.
	var ice := func(c: Vector3, s: Vector3, r: Vector3) -> void:
		b.box("glass", c, s, r)
		b.box("birch", c, s * 0.82, r)
		b.box("blue", c, Vector3(s.x * 0.94, s.y * 0.28, s.z * 0.94), r)
	# Лёд и солома в проёме (видно через приоткрытую дверь).
	ice.call(Vector3(0.0, 0.36, 0.08), Vector3(0.32, 0.28, 0.27), Vector3(4.0, 12.0, -3.0))
	ice.call(Vector3(0.04, 0.60, 0.05), Vector3(0.24, 0.19, 0.22), Vector3(5.0, -14.0, 4.0))
	ice.call(Vector3(-0.19, 0.32, 0.24), Vector3(0.20, 0.20, 0.20), Vector3(-6.0, 22.0, 3.0))
	for sp: Vector3 in [Vector3(0.18, 0.245, 0.26), Vector3(-0.14, 0.245, 0.05), Vector3(0.10, 0.245, -0.10),
			Vector3(-0.05, 0.255, 0.30)]:
		b.ball("ochre" if int(absf(sp.x) * 100.0) % 2 == 0 else "bread", sp,
			Vector3(0.16, 0.035, 0.13), 6, 3)
	# Фронтоны из сосновых досок с круглым продухом.
	for side: float in [-1.0, 1.0]:
		var gy: Array[float] = [0.925, 1.015, 1.105, 1.195, 1.285]
		var gw: Array[float] = [0.88, 0.68, 0.48, 0.28, 0.12]
		for k in 5:
			b.box("pine" if k % 2 == 0 else "oak_light", Vector3(side * 0.70, gy[k], 0.0),
				Vector3(0.055, 0.085, gw[k]))
		b.cyl("iron", Vector3(side * 0.732, 1.04, 0.0), 0.085, 0.085, 0.018, 12, Vector3(0.0, 0.0, 90.0))
		b.cyl("soot", Vector3(side * 0.736, 1.04, 0.0), 0.062, 0.062, 0.03, 12, Vector3(0.0, 0.0, 90.0))
	# Двускатная дерновая крыша: берёста, пласты дёрна, жерди-прижимы, конёк.
	var ang := rad_to_deg(atan2(0.50, 0.63))
	var sa := sin(deg_to_rad(ang))
	var ca := cos(deg_to_rad(ang))
	for side: float in [1.0, -1.0]:
		var ny := ca
		var nz := side * sa
		var mid := Vector3(0.0, 1.15, side * 0.315)
		b.box("birch", mid + Vector3(0.0, ny, nz) * 0.02, Vector3(1.86, 0.04, 0.88),
			Vector3(side * ang, 0.0, 0.0))
		b.box("felt", mid + Vector3(0.0, ny, nz) * 0.083, Vector3(1.88, 0.085, 0.84),
			Vector3(side * ang, 0.0, 0.0))
		# Пласты дёрна поверх ската и сухая трава по свесу.
		for k in 5:
			var lx := -0.72 + 0.36 * float(k) + (0.06 if side > 0.0 else -0.05)
			var ld := 0.20 if k % 2 == 0 else 0.56
			var lp := Vector3(lx, 1.40, 0.0) + Vector3(0.0, -sa, side * ca) * ld + Vector3(0.0, ny, nz) * 0.128
			b.ball("felt", lp, Vector3(0.27, 0.07, 0.13), 8, 4)
		for k in 5:
			var gx := -0.78 + 0.39 * float(k)
			b.ball("ochre" if k % 2 == 0 else "bread", Vector3(gx, 0.915, side * 0.605),
				Vector3(0.12, 0.04, 0.055), 6, 3)
		# Снежные заплаты на дёрне.
		for k in 2:
			var sx := -0.35 + 0.85 * float(k)
			var sd := 0.34 + 0.22 * float(k)
			var sp := Vector3(sx, 1.40, 0.0) + Vector3(0.0, -sa, side * ca) * sd + Vector3(0.0, ny, nz) * 0.158
			b.ball("paper", sp, Vector3(0.20, 0.028, 0.10), 6, 3)
		# Три жерди-прижима вдоль ската с колышками.
		for px: float in [-0.62, 0.0, 0.62]:
			var pa := Vector3(px, 1.40, 0.0) + Vector3(0.0, ny, nz) * 0.168
			var pb := Vector3(px, 0.90, side * 0.63) + Vector3(0.0, ny, nz) * 0.168
			b.beam("oak", pa, pb, 0.045)
			b.ball("dark", pb, Vector3(0.032, 0.032, 0.032), 6, 3)
	b.box("felt", Vector3(0.0, 1.455, 0.0), Vector3(1.90, 0.10, 0.21))
	for rx: float in [-0.62, 0.0, 0.62]:
		b.ball("felt", Vector3(rx, 1.50, 0.0), Vector3(0.32, 0.075, 0.135), 8, 4)
	# Перекрещенные шесты на торцах конька.
	for side: float in [-1.0, 1.0]:
		b.beam("oak", Vector3(side * 0.88, 0.97, 0.55), Vector3(side * 0.88, 1.54, -0.05), 0.055)
		b.beam("oak", Vector3(side * 0.88, 0.97, -0.55), Vector3(side * 0.88, 1.54, 0.05), 0.055)
		b.ball("brass", Vector3(side * 0.88, 1.55, 0.0), Vector3(0.04, 0.04, 0.04), 6, 3)
	# Дверь на 38° наружу: три доски, набивные поперечины, кованые петли, ручка.
	var hinge := Vector3(0.215, 0.0, 0.455)
	var dang := 55.0
	var db := Basis(Vector3.UP, deg_to_rad(dang))
	var on_door := func(lx: float, ly: float, lz: float) -> Vector3:
		return hinge + db * Vector3(lx, ly, lz)
	var dpl: Array[float] = [-0.075, -0.225, -0.375]
	for k in 3:
		b.box("oak_light" if k != 1 else "oak", on_door.call(dpl[k], 0.5025, 0.0),
			Vector3(0.146, 0.605, 0.04), Vector3(0.0, dang, 0.0))
	for by: float in [0.25, 0.75]:
		b.box("oak", on_door.call(-0.225, by, 0.030), Vector3(0.43, 0.07, 0.026), Vector3(0.0, dang, 0.0))
		b.box("iron", on_door.call(-0.10, by, 0.050), Vector3(0.22, 0.048, 0.016), Vector3(0.0, dang, 0.0))
	b.beam("oak", on_door.call(-0.41, 0.29, 0.036), on_door.call(-0.04, 0.71, 0.036), 0.045)
	b.box("iron", on_door.call(-0.385, 0.49, 0.050), Vector3(0.045, 0.11, 0.022), Vector3(0.0, dang, 0.0))
	b.ball("iron", on_door.call(-0.385, 0.44, 0.066), Vector3(0.032, 0.032, 0.022), 6, 3)
	# Штабель льда слева: соломенная подстилка, опилки, две глыбы, топорик.
	for st: Vector3 in [Vector3(-0.82, 0.03, 0.46), Vector3(-0.66, 0.025, 0.52)]:
		b.ball("ochre", st, Vector3(0.21, 0.03, 0.18), 8, 3)
	ice.call(Vector3(-0.84, 0.17, 0.47), Vector3(0.30, 0.26, 0.26), Vector3(3.0, 22.0, -4.0))
	ice.call(Vector3(-0.82, 0.40, 0.45), Vector3(0.25, 0.21, 0.23), Vector3(-4.0, -18.0, 5.0))
	for sd: Vector3 in [Vector3(-0.66, 0.018, 0.62), Vector3(-0.94, 0.018, 0.60), Vector3(-0.60, 0.018, 0.42)]:
		b.ball("birch", sd, Vector3(0.10, 0.022, 0.075), 6, 3)
	b.beam("oak_light", Vector3(-0.86, 0.50, 0.44), Vector3(-0.70, 0.74, 0.35), 0.036)
	b.box("iron", Vector3(-0.855, 0.535, 0.445), Vector3(0.16, 0.055, 0.05), Vector3(0.0, 30.0, 12.0))
	b.box("steel", Vector3(-0.905, 0.525, 0.415), Vector3(0.05, 0.045, 0.038), Vector3(0.0, 30.0, 12.0))
	# Кадка с ледяной водой, плавающей льдинкой и черпаком справа.
	var tub := Vector3(0.82, 0.0, 0.36)
	b.lathe("oak", tub, [Vector2(0.135, 0.0), Vector2(0.17, 0.07), Vector2(0.175, 0.25),
		Vector2(0.155, 0.28), Vector2(0.14, 0.27), Vector2(0.14, 0.08)], 10, Vector3.ZERO, true, false)
	b.cyl("iron", tub + Vector3(0.0, 0.075, 0.0), 0.172, 0.174, 0.035, 10)
	b.cyl("iron", tub + Vector3(0.0, 0.215, 0.0), 0.179, 0.181, 0.035, 10)
	b.cyl("glass", tub + Vector3(0.0, 0.225, 0.0), 0.141, 0.141, 0.02, 10)
	ice.call(tub + Vector3(-0.03, 0.275, -0.02), Vector3(0.11, 0.055, 0.10), Vector3(0.0, 25.0, 6.0))
	b.ball("oak", Vector3(0.78, 0.29, 0.33), Vector3(0.05, 0.04, 0.05), 6, 3)
	b.beam("oak", Vector3(0.80, 0.30, 0.35), Vector3(0.95, 0.44, 0.45), 0.03)
	# Сосульки под передним свесом крыши.
	for k in 7:
		var ix := -0.72 + 0.24 * float(k) + (0.05 if k % 2 == 0 else -0.03)
		var il := 0.09 + 0.03 * float(k % 3)
		b.cyl("glass", Vector3(ix, 0.885 - il * 0.5, 0.625), 0.004, 0.016, il, 5)


func _model_crusher(b: KvassModels.Builder) -> void:
	# Крупорушка: дубовая станина на полозьях с железными башмаками, дощатый
	# корпус с открытой дробильной камерой (два ребристых стальных вальца),
	# воронка с зерном и совком, чугунный спицевый маховик с кривошипом справа,
	# две латунные шестерни слева, наклонный лоток и мешок с крупой спереди.
	for sx: float in [-0.40, 0.40]:
		b.box("dark", Vector3(sx, 0.065, 0.0), Vector3(0.15, 0.13, 0.94))
		for sz: float in [-0.42, 0.42]:
			b.box("iron", Vector3(sx, 0.065, sz), Vector3(0.17, 0.10, 0.09))
			b.box("iron", Vector3(sx, 0.115, sz), Vector3(0.11, 0.03, 0.05))
	# Поперечины полозьев и дощатая станина с тёмным настилом.
	for sz: float in [-0.30, 0.30]:
		b.box("oak", Vector3(0.0, 0.155, sz), Vector3(0.74, 0.10, 0.13))
	b.box("oak", Vector3(0.0, 0.245, 0.0), Vector3(1.00, 0.12, 0.72))
	b.box("dark", Vector3(0.0, 0.325, 0.0), Vector3(1.06, 0.045, 0.78))
	for sx: float in [-0.48, 0.48]:
		for sz: float in [-0.345, 0.345]:
			b.box("iron", Vector3(sx, 0.255, sz), Vector3(0.075, 0.155, 0.075))
			b.ball("brass", Vector3(sx, 0.325, sz * 1.03), Vector3(0.028, 0.02, 0.028), 6, 3)
			b.ball("brass", Vector3(sx, 0.19, sz * 1.03), Vector3(0.028, 0.02, 0.028), 6, 3)
	# Дощатый корпус: задняя и боковые стенки в четыре пояса, угловые стойки.
	for i in 4:
		var py := 0.43 + 0.172 * float(i)
		var pm := "oak" if i % 2 == 0 else "pine"
		b.box(pm, Vector3(0.0, py, -0.335), Vector3(0.70, 0.158, 0.035))
		b.box("pine" if i % 2 == 0 else "oak", Vector3(-0.36, py, -0.05), Vector3(0.035, 0.158, 0.55))
		b.box("oak" if i % 2 == 0 else "pine", Vector3(0.36, py, -0.05), Vector3(0.035, 0.158, 0.55))
	for sx: float in [-0.345, 0.345]:
		for sz: float in [-0.325, 0.225]:
			b.box("dark", Vector3(sx, 0.69, sz), Vector3(0.085, 0.70, 0.085))
	# Тёмное нутро камеры.
	b.box("soot", Vector3(0.0, 0.69, 0.02), Vector3(0.66, 0.62, 0.03))
	# Рама проёма спереди: нижняя и верхняя доски, стойки, наличники.
	b.box("oak", Vector3(0.0, 0.405, 0.25), Vector3(0.74, 0.12, 0.05))
	b.box("oak", Vector3(0.0, 0.985, 0.25), Vector3(0.74, 0.10, 0.05))
	for sx: float in [-0.315, 0.315]:
		b.box("dark", Vector3(sx, 0.695, 0.25), Vector3(0.11, 0.58, 0.055))
		b.box("iron", Vector3(sx, 0.695, 0.275), Vector3(0.055, 0.10, 0.03))
	# Два ребристых вальца друг над другом, валы в подшипниках.
	for ry: float in [0.825, 0.585]:
		b.cyl("steel" if ry > 0.70 else "iron", Vector3(0.0, ry, 0.15), 0.112, 0.112, 0.52, 14, Vector3(0.0, 0.0, 90.0))
		b.cyl("iron", Vector3(0.0, ry, 0.15), 0.034, 0.034, 0.66, 8, Vector3(0.0, 0.0, 90.0))
		for rx: float in [-0.165, 0.0, 0.165]:
			b.cyl("iron", Vector3(rx, ry, 0.15), 0.120, 0.120, 0.028, 14, Vector3(0.0, 0.0, 90.0))
	# Столешница корпуса с настилом.
	b.box("oak", Vector3(0.0, 1.06, -0.03), Vector3(0.80, 0.05, 0.68))
	b.box("dark", Vector3(0.0, 1.09, -0.03), Vector3(0.74, 0.022, 0.62))
	# Воронка (усечённая четырёхгранная пирамида) с железными уголками и обручем.
	b.lathe("oak", Vector3(0.0, 1.10, -0.03),
		[Vector2(0.34, 0.0), Vector2(0.482, 0.34), Vector2(0.455, 0.34), Vector2(0.315, 0.055)],
		4, Vector3(0.0, 45.0, 0.0), false, false)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.beam("iron", Vector3(sx * 0.245, 1.105, -0.03 + sz * 0.245),
				Vector3(sx * 0.342, 1.435, -0.03 + sz * 0.342), 0.032)
	for sz: float in [-0.33, 0.27]:
		b.box("iron", Vector3(0.0, 1.385, sz), Vector3(0.70, 0.04, 0.022))
	for sx: float in [-0.33, 0.33]:
		b.box("iron", Vector3(sx, 1.385, -0.03), Vector3(0.022, 0.04, 0.70))
	for sz: float in [-0.375, 0.315]:
		b.box("dark", Vector3(0.0, 1.445, sz), Vector3(0.76, 0.06, 0.06))
	for sx: float in [-0.375, 0.315]:
		b.box("dark", Vector3(sx, 1.445, -0.03), Vector3(0.06, 0.06, 0.70))
	# Зерно в воронке и совок с ручкой.
	b.ball("bread", Vector3(0.0, 1.415, -0.03), Vector3(0.27, 0.085, 0.27), 8, 3)
	b.ball("bread", Vector3(-0.12, 1.435, 0.06), Vector3(0.11, 0.05, 0.10), 6, 3)
	b.ball("bread", Vector3(0.13, 1.432, -0.12), Vector3(0.10, 0.05, 0.09), 6, 3)
	b.ball("ochre", Vector3(0.10, 1.455, 0.05), Vector3(0.06, 0.03, 0.05), 6, 3)
	b.beam("oak", Vector3(0.14, 1.445, 0.07), Vector3(0.30, 1.41, -0.13), 0.032)
	b.box("brass", Vector3(0.10, 1.452, 0.075), Vector3(0.09, 0.022, 0.075), Vector3(0.0, 48.0, -14.0))
	# Маховик справа: обод из 16 сегментов, внутренний пояс, ступица, шесть спиц.
	var wc := Vector3(0.50, 0.84, -0.02)
	for i in 16:
		var a0 := TAU * float(i) / 16.0
		var a1 := TAU * float(i + 1) / 16.0
		b.beam("iron", wc + Vector3(0.0, sin(a0), cos(a0)) * 0.43,
			wc + Vector3(0.0, sin(a1), cos(a1)) * 0.43, 0.115)
		b.beam("steel", wc + Vector3(0.0, sin(a0), cos(a0)) * 0.345,
			wc + Vector3(0.0, sin(a1), cos(a1)) * 0.345, 0.05)
		var am := TAU * (float(i) + 0.5) / 16.0
		b.ball("brass", wc + Vector3(0.058, sin(am) * 0.43, cos(am) * 0.43), Vector3(0.022, 0.022, 0.022), 6, 3)
	for i in 6:
		var sa := TAU * float(i) / 6.0 + 0.26
		b.beam("iron", wc + Vector3(0.0, sin(sa) * 0.09, cos(sa) * 0.09),
			wc + Vector3(0.0, sin(sa) * 0.35, cos(sa) * 0.35), 0.055)
	b.cyl("iron", wc + Vector3(0.01, 0.0, 0.0), 0.115, 0.115, 0.20, 12, Vector3(0.0, 0.0, 90.0))
	b.cyl("brass", wc + Vector3(0.125, 0.0, 0.0), 0.06, 0.05, 0.045, 10, Vector3(0.0, 0.0, 90.0))
	b.ball("brass", wc + Vector3(0.155, 0.0, 0.0), Vector3(0.035, 0.035, 0.035), 8, 4)
	b.cyl("iron", Vector3(0.40, 0.84, -0.02), 0.045, 0.045, 0.20, 8, Vector3(0.0, 0.0, 90.0))
	# Кривошип на ступице: рычаг, палец и деревянная рукоять с латунной втулкой.
	b.beam("iron", Vector3(0.60, 0.84, -0.02), Vector3(0.60, 0.61, 0.22), 0.055)
	b.cyl("brass", Vector3(0.60, 0.61, 0.22), 0.045, 0.045, 0.055, 10, Vector3(0.0, 0.0, 90.0))
	b.cyl("oak", Vector3(0.655, 0.61, 0.22), 0.034, 0.030, 0.13, 8, Vector3(0.0, 0.0, 90.0))
	b.cyl("brass", Vector3(0.596, 0.61, 0.22), 0.040, 0.040, 0.022, 8, Vector3(0.0, 0.0, 90.0))
	# Шестерни слева: большая на нижнем валу и малая поверх неё.
	var gc := Vector3(-0.435, 0.62, 0.10)
	b.cyl("brass", gc, 0.135, 0.135, 0.045, 12, Vector3(0.0, 0.0, 90.0))
	for k in 12:
		var ta := TAU * float(k) / 12.0
		b.box("brass", gc + Vector3(0.0, sin(ta) * 0.147, cos(ta) * 0.147), Vector3(0.042, 0.05, 0.048),
			Vector3(rad_to_deg(ta), 0.0, 0.0))
	b.cyl("iron", gc + Vector3(0.0, 0.0, 0.0), 0.045, 0.045, 0.085, 8, Vector3(0.0, 0.0, 90.0))
	b.cyl("steel", gc, 0.030, 0.030, 0.20, 8, Vector3(0.0, 0.0, 90.0))
	var pc := Vector3(-0.435, 0.845, 0.10)
	b.cyl("brass", pc, 0.080, 0.080, 0.04, 10, Vector3(0.0, 0.0, 90.0))
	for k in 8:
		var pa := TAU * (float(k) + 0.5) / 8.0
		b.box("brass", pc + Vector3(0.0, sin(pa) * 0.09, cos(pa) * 0.09), Vector3(0.038, 0.04, 0.042),
			Vector3(rad_to_deg(pa), 0.0, 0.0))
	b.cyl("iron", pc, 0.032, 0.032, 0.07, 8, Vector3(0.0, 0.0, 90.0))
	# Наклонный лоток из камеры в короб (высокий конец у камеры).
	b.box("oak", Vector3(0.0, 0.37, 0.48), Vector3(0.28, 0.03, 0.25), Vector3(29.0, 0.0, 0.0))
	for sx: float in [-0.14, 0.14]:
		b.box("dark", Vector3(sx, 0.408, 0.50), Vector3(0.03, 0.10, 0.25), Vector3(29.0, 0.0, 0.0))
	b.box("iron", Vector3(0.0, 0.305, 0.60), Vector3(0.30, 0.035, 0.03), Vector3(29.0, 0.0, 0.0))
	# Дощатый короб с крупой перед станиной (под низким концом лотка).
	var sc := Vector3(0.02, 0.0, 0.50)
	b.box("dark", sc + Vector3(0.0, 0.045, 0.0), Vector3(0.36, 0.03, 0.22))
	for row in 2:
		var wy := 0.105 + 0.095 * float(row)
		b.box("oak" if row == 0 else "pine", sc + Vector3(0.0, wy, 0.118), Vector3(0.38, 0.09, 0.026))
		b.box("pine" if row == 0 else "oak", sc + Vector3(0.0, wy, -0.118), Vector3(0.38, 0.09, 0.026))
		b.box("pine" if row == 0 else "oak", sc + Vector3(0.185, wy, 0.0), Vector3(0.026, 0.09, 0.236))
		b.box("oak" if row == 0 else "pine", sc + Vector3(-0.185, wy, 0.0), Vector3(0.026, 0.09, 0.236))
	for sx: float in [-0.185, 0.185]:
		for sz: float in [-0.118, 0.118]:
			b.box("dark", sc + Vector3(sx, 0.145, sz), Vector3(0.045, 0.25, 0.045))
			b.box("iron", sc + Vector3(sx * 1.02, 0.235, sz * 1.04), Vector3(0.052, 0.028, 0.052))
	for sx: float in [-0.11, 0.11]:
		b.box("iron", sc + Vector3(sx, 0.125, 0.134), Vector3(0.035, 0.17, 0.014))
	# Купа крупы в коробе и просыпь на земле.
	b.ball("bread", sc + Vector3(0.0, 0.235, 0.0), Vector3(0.155, 0.075, 0.095), 8, 3)
	b.ball("bread", sc + Vector3(-0.06, 0.275, 0.02), Vector3(0.08, 0.04, 0.06), 6, 3)
	b.ball("ochre", sc + Vector3(0.07, 0.268, -0.02), Vector3(0.07, 0.035, 0.055), 6, 3)
	for g: Vector3 in [Vector3(0.24, 0.015, 0.57), Vector3(0.28, 0.012, 0.54), Vector3(-0.20, 0.014, 0.58)]:
		b.ball("bread", g, Vector3(0.028, 0.016, 0.026), 6, 3)
	# Ведёрко с зерном у левого переднего угла станины.
	var bk := Vector3(-0.49, 0.0, 0.40)
	b.lathe("oak", bk, [Vector2(0.085, 0.0), Vector2(0.105, 0.19), Vector2(0.095, 0.19),
		Vector2(0.075, 0.02)], 10, Vector3.ZERO, true, false)
	b.cyl("iron", bk + Vector3(0.0, 0.055, 0.0), 0.098, 0.100, 0.030, 10)
	b.cyl("iron", bk + Vector3(0.0, 0.145, 0.0), 0.108, 0.110, 0.030, 10)
	b.ball("bread", bk + Vector3(0.0, 0.175, 0.0), Vector3(0.088, 0.045, 0.088), 8, 3)
	b.ball("bread", bk + Vector3(0.03, 0.195, -0.02), Vector3(0.045, 0.03, 0.045), 6, 3)
	var bail: Array[Vector3] = []
	for k in 7:
		var hb := PI * float(k) / 6.0
		bail.append(bk + Vector3(cos(hb) * 0.105, 0.185 + sin(hb) * 0.12, 0.02))
	b.tube("iron", bail, 0.012, 5)
	# Рассыпанное зерно на настиле у воронки и на станине.
	for g: Vector3 in [Vector3(0.24, 1.108, 0.18), Vector3(0.28, 1.108, 0.10), Vector3(-0.22, 0.355, 0.30),
			Vector3(0.30, 0.355, 0.26), Vector3(0.18, 0.355, 0.32)]:
		b.ball("bread", g, Vector3(0.035, 0.02, 0.032), 6, 3)


func _model_mash(b: KvassModels.Builder) -> void:
	# Заторный чан: кирпичная печь-основание с топкой и поддувалом, каменная плита,
	# клёпочный дубовый чан в трёх тонах с железными обручами и латунными
	# заклёпками, сусло с пеной и зерном, железная мешалка с деревянным
	# томми-баром, латунный кран и термометр на кронштейне.
	# Кирпичная кладка: три ряда по 12 кирпичей со смещением.
	for row in 3:
		var by := 0.06 + 0.12 * float(row)
		for k in 12:
			var a := TAU * (float(k) + 0.5 * float(row % 2)) / 12.0
			b.box("brick" if (k + row) % 3 != 0 else "brick_dark",
				Vector3(sin(a) * 0.61, by, cos(a) * 0.61), Vector3(0.305, 0.11, 0.11),
				Vector3(0.0, rad_to_deg(a), 0.0))
	# Каменная плита-под с железными накладками и болтами.
	b.cyl("stone", Vector3(0.0, 0.395, 0.0), 0.70, 0.72, 0.07, 12)
	for k in 6:
		var sa := TAU * (float(k) + 0.5) / 6.0
		b.box("iron", Vector3(sin(sa) * 0.71, 0.395, cos(sa) * 0.71), Vector3(0.10, 0.075, 0.04),
			Vector3(0.0, rad_to_deg(sa), 0.0))
	# Топка спереди: чугунный вкладыш в кладку — тёмный зев, рама, решётка, угли и пламя.
	b.box("soot", Vector3(0.0, 0.20, 0.668), Vector3(0.40, 0.30, 0.03))
	b.box("iron", Vector3(0.0, 0.365, 0.678), Vector3(0.50, 0.055, 0.085))
	for sx: float in [-0.225, 0.225]:
		b.box("iron", Vector3(sx, 0.20, 0.678), Vector3(0.06, 0.34, 0.085))
	b.box("iron", Vector3(0.0, 0.045, 0.678), Vector3(0.50, 0.035, 0.085))
	for sx: float in [-0.10, 0.10]:
		b.box("iron", Vector3(sx, 0.20, 0.688), Vector3(0.014, 0.26, 0.03))
	for k in 2:
		b.cyl("iron", Vector3(0.0, 0.10 + 0.045 * float(k), 0.692), 0.013, 0.013, 0.42, 6, Vector3(0.0, 0.0, 90.0))
	b.ball("ember", Vector3(-0.10, 0.105, 0.678), Vector3(0.10, 0.05, 0.05), 6, 3)
	b.ball("ember", Vector3(0.09, 0.105, 0.678), Vector3(0.085, 0.045, 0.05), 6, 3)
	b.ball("flame", Vector3(-0.03, 0.17, 0.678), Vector3(0.06, 0.085, 0.04), 6, 3)
	b.ball("flame", Vector3(0.08, 0.155, 0.676), Vector3(0.04, 0.06, 0.035), 6, 3)
	b.ball("flame", Vector3(-0.13, 0.15, 0.676), Vector3(0.035, 0.05, 0.03), 6, 3)
	# Поддувало под топкой: маленькая заслонка с прорезями.
	b.box("soot", Vector3(0.0, 0.048, 0.676), Vector3(0.20, 0.075, 0.03))
	for sx: float in [-0.115, 0.115]:
		b.box("iron", Vector3(sx, 0.048, 0.682), Vector3(0.03, 0.09, 0.05))
	b.box("iron", Vector3(0.0, 0.09, 0.682), Vector3(0.26, 0.025, 0.05))
	for k in 3:
		b.box("iron", Vector3(-0.05 + 0.05 * float(k), 0.048, 0.688), Vector3(0.016, 0.06, 0.02))
	# Чугунная плита-под топки на кладке.
	b.box("iron", Vector3(0.0, 0.398, 0.615), Vector3(0.56, 0.03, 0.14))
	# Угольная пыль и зола под топкой.
	b.ball("soot", Vector3(0.0, 0.008, 0.70), Vector3(0.26, 0.014, 0.08), 8, 3)
	# Чан: 16 клёпок в трёх тонах, тёмная внутренняя обшивка.
	var stave_mats: Array[String] = ["oak", "oak_light", "oak", "oak", "pine", "oak", "oak_light", "oak"]
	for k in 16:
		var a := TAU * (float(k) + 0.5) / 16.0
		b.box(stave_mats[k % 8], Vector3(sin(a) * 0.625, 0.98, cos(a) * 0.625),
			Vector3(0.254, 1.10, 0.056), Vector3(0.0, rad_to_deg(a), 0.0))
	b.lathe("oak_dark", Vector3(0.0, 0.46, 0.0), [Vector2(0.60, 0.0), Vector2(0.60, 0.96),
		Vector2(0.565, 0.96), Vector2(0.565, 0.03)], 16, Vector3.ZERO, false, false)
	# Днище-обруч снизу, верхний венец-торус и два железных обруча с заклёпками.
	b.lathe("oak", Vector3(0.0, 0.44, 0.0), [Vector2(0.66, 0.0), Vector2(0.67, 0.035),
		Vector2(0.655, 0.07), Vector2(0.60, 0.07)], 16, Vector3.ZERO, true, true)
	b.lathe("oak_light", Vector3(0.0, 1.49, 0.0), [Vector2(0.655, 0.0), Vector2(0.685, 0.03),
		Vector2(0.685, 0.065), Vector2(0.655, 0.095), Vector2(0.60, 0.095), Vector2(0.60, 0.0),
		Vector2(0.655, 0.0)], 16, Vector3.ZERO, false, false)
	for hy: float in [0.64, 1.08]:
		b.lathe("iron", Vector3(0.0, hy, 0.0), [Vector2(0.648, 0.0), Vector2(0.662, 0.008),
			Vector2(0.662, 0.052), Vector2(0.648, 0.060)], 16, Vector3.ZERO, false, false)
		for k in 8:
			var ra := TAU * float(k) / 8.0 + 0.2
			b.ball("brass", Vector3(sin(ra) * 0.663, hy + 0.03, cos(ra) * 0.663),
				Vector3(0.026, 0.026, 0.026), 6, 3)
	# Сусло, лёгкая тень у стенки, зерно и пенная шапка.
	b.cyl("wort", Vector3(0.0, 1.405, 0.0), 0.556, 0.556, 0.025, 16)
	b.cyl("amber", Vector3(0.0, 1.413, 0.0), 0.556, 0.556, 0.008, 16)
	b.cyl("wort", Vector3(0.0, 1.419, 0.0), 0.50, 0.50, 0.006, 16)
	# Пена: пышная шапка у стенки и отдельные пузыри по кругу, зерно и пузырьки.
	var foam: Array[Vector3] = [Vector3(-0.34, 1.425, 0.20), Vector3(-0.20, 1.43, 0.33),
		Vector3(-0.02, 1.428, 0.38), Vector3(0.16, 1.43, 0.34), Vector3(0.33, 1.425, 0.20),
		Vector3(0.37, 1.426, 0.0), Vector3(0.33, 1.425, -0.20), Vector3(0.16, 1.43, -0.33),
		Vector3(-0.02, 1.428, -0.37), Vector3(-0.22, 1.43, -0.31), Vector3(-0.36, 1.425, -0.15),
		Vector3(-0.38, 1.424, 0.10), Vector3(-0.12, 1.432, 0.14), Vector3(0.20, 1.432, 0.10),
		Vector3(0.10, 1.43, -0.16), Vector3(-0.18, 1.43, -0.10), Vector3(0.30, 1.426, 0.28),
		Vector3(-0.30, 1.427, -0.26)]
	for fi in foam.size():
		var fr := 0.075 + 0.022 * float(fi % 3)
		b.ball("linen" if fi % 3 != 2 else "paper", foam[fi],
			Vector3(fr, 0.028 + 0.006 * float(fi % 2), fr * 0.88), 8, 4)
	# Мелкие пузыри пены поверх шапки.
	for bi in 8:
		var fa := TAU * float(bi) / 8.0 + 0.35
		var frr := 0.16 + 0.05 * float(bi % 3)
		b.ball("paper", Vector3(sin(fa) * frr, 1.455, cos(fa) * frr), Vector3(0.036, 0.022, 0.034), 6, 3)
	for gi in 9:
		var ga := TAU * float(gi) / 9.0 + 0.2
		var gr := 0.13 + 0.03 * float(gi % 4)
		b.ball("bread" if gi % 3 != 0 else "ochre", Vector3(sin(ga) * gr, 1.424, cos(ga) * gr),
			Vector3(0.052, 0.014, 0.040), 6, 3)
	# Мешалка: железный вал, лопасти в сусле, латунная втулка, томми-бар с рукоятями.
	b.cyl("iron", Vector3(0.0, 1.73, 0.0), 0.036, 0.036, 0.66, 10)
	b.box("oak", Vector3(0.0, 1.335, 0.0), Vector3(0.66, 0.085, 0.05))
	for sx: float in [-0.31, 0.31]:
		b.box("oak_light", Vector3(sx, 1.42, 0.0), Vector3(0.055, 0.22, 0.10))
	b.cyl("brass", Vector3(0.0, 1.56, 0.0), 0.065, 0.055, 0.075, 10)
	b.box("oak", Vector3(0.0, 2.02, 0.0), Vector3(0.90, 0.08, 0.08))
	for sx: float in [-0.47, 0.47]:
		b.cyl("oak_light", Vector3(sx, 2.02, 0.0), 0.045, 0.04, 0.16, 8, Vector3(0.0, 0.0, 90.0))
		b.cyl("brass", Vector3(sx * 0.83, 2.02, 0.0), 0.055, 0.055, 0.03, 8, Vector3(0.0, 0.0, 90.0))
		b.ball("brass", Vector3(sx * 1.22, 2.02, 0.0), Vector3(0.042, 0.042, 0.042), 8, 4)
	b.cyl("brass", Vector3(0.0, 2.085, 0.0), 0.045, 0.04, 0.05, 8)
	b.ball("brass", Vector3(0.0, 2.165, 0.0), Vector3(0.062, 0.064, 0.062), 8, 4)
	# Сливной кран внизу чана: латунный патрубок, вентиль и капля.
	b.cyl("brass", Vector3(0.0, 0.56, 0.675), 0.036, 0.036, 0.15, 10, Vector3(90.0, 0.0, 0.0))
	b.cyl("brass", Vector3(0.0, 0.56, 0.635), 0.062, 0.062, 0.035, 10, Vector3(90.0, 0.0, 0.0))
	var spout: Array[Vector3] = [Vector3(0.0, 0.56, 0.74), Vector3(0.0, 0.56, 0.775),
		Vector3(0.0, 0.52, 0.785), Vector3(0.0, 0.49, 0.785)]
	b.tube("brass", spout, 0.020, 8)
	b.beam("iron", Vector3(0.0, 0.575, 0.71), Vector3(0.0, 0.645, 0.735), 0.026)
	b.ball("oak", Vector3(0.0, 0.652, 0.737), Vector3(0.032, 0.032, 0.032), 6, 3)
	b.ball("amber", Vector3(0.0, 0.465, 0.785), Vector3(0.016, 0.024, 0.016), 6, 3)
	# Термометр на кронштейне у переднего края венца.
	b.beam("iron", Vector3(0.43, 1.50, 0.46), Vector3(0.43, 1.80, 0.49), 0.032)
	b.cyl("brass", Vector3(0.43, 1.86, 0.50), 0.082, 0.082, 0.036, 12, Vector3(90.0, 0.0, 0.0))
	b.cyl("paper", Vector3(0.43, 1.86, 0.520), 0.066, 0.066, 0.008, 12, Vector3(90.0, 0.0, 0.0))
	b.box("red", Vector3(0.445, 1.878, 0.528), Vector3(0.013, 0.075, 0.010), Vector3(0.0, 0.0, -28.0))
	b.ball("iron", Vector3(0.43, 1.86, 0.530), Vector3(0.016, 0.016, 0.012), 6, 3)
	for k in 4:
		b.box("iron", Vector3(0.43 + (0.036 if k % 2 == 0 else -0.036), 1.86 + 0.032 * float(k / 2),
			0.526), Vector3(0.022, 0.008, 0.006))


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


func _build_rubble_visual() -> void:
	# Два узла в Model: куча (скрывается после разбора) и открытый люк погреба.
	var pile_b := KvassModels.Builder.new()
	_model_rubble(pile_b)
	var hatch_b := KvassModels.Builder.new()
	_model_rubble_hatch(hatch_b, true)
	var model := Node3D.new()
	model.name = "Model"
	add_child(model)
	var hatch := KvassModels._finish(hatch_b, "CellarHatch")
	model.add_child(hatch)
	_rubble_hatch = hatch
	hatch.visible = false
	var pile := KvassModels._finish(pile_b, "RubblePile")
	model.add_child(pile)
	_rubble_visual = pile


## Завал: старый погреб, заваленный нагромождением брёвен, досок, битой бочки,
## сломанного ящика, камней и земли. Куча шире и выше люка и свисает по краям;
## передний правый угол люка (кирпичный воротник и край створки) остаётся виден.
## Нижний накат — толстые брёвна вразнобой, второй и третий накаты поперёк,
## сверху — наклонные брёвна-подпорки, доски, валуны, кирпич, щепа и хворост.
func _model_rubble(b: KvassModels.Builder) -> void:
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
	var board_between := func(key: String, a: Vector3, c: Vector3, width: float, thick: float) -> void:
		box_between.call(key, a, c, Vector3(width, 0.0, thick))
	# Закрытый люк погреба под кучей: справа-спереди его угол остаётся виден.
	_model_rubble_hatch(b, false)
	# Земля и просыпавшаяся с кучи грязь: пятно шире люка, к краям — тоньше.
	b.ball("dark", Vector3(-0.10, 0.055, -0.14), Vector3(0.98, 0.075, 0.72), 14, 4)
	b.ball("dark", Vector3(0.44, 0.06, -0.26), Vector3(0.50, 0.07, 0.46), 11, 3)
	b.ball("dark", Vector3(-0.78, 0.055, 0.30), Vector3(0.42, 0.055, 0.40), 10, 3)
	b.ball("oak", Vector3(-0.66, 0.045, 0.56), Vector3(0.34, 0.045, 0.22), 9, 3)
	b.ball("oak", Vector3(-1.12, 0.032, 0.70), Vector3(0.20, 0.032, 0.16), 8, 3)
	b.ball("oak", Vector3(-1.14, 0.035, -0.34), Vector3(0.18, 0.035, 0.24), 8, 3)
	b.ball("dark", Vector3(0.24, 0.032, -1.02), Vector3(0.36, 0.032, 0.15), 8, 3)
	b.ball("oak", Vector3(0.96, 0.033, 0.90), Vector3(0.26, 0.033, 0.18), 8, 3)
	# Нижний накат: толстые брёвна вразнобой, углы разные.
	log_between.call("oak", Vector3(-1.16, 0.23, -0.50), Vector3(1.04, 0.24, -0.66), 0.215, 0.195, 11)
	log_between.call("dark", Vector3(-0.94, 0.22, 0.40), Vector3(1.14, 0.22, 0.16), 0.195, 0.175, 11)
	log_between.call("oak", Vector3(-0.28, 0.62, -0.92), Vector3(-0.12, 0.64, -0.10), 0.185, 0.165, 10)
	log_between.call("dark", Vector3(0.92, 0.22, 0.30), Vector3(0.80, 0.56, -0.86), 0.185, 0.165, 10)
	log_between.call("oak", Vector3(-1.12, 0.20, 0.16), Vector3(-0.62, 0.24, 0.62), 0.16, 0.15, 9)
	log_between.call("oak", Vector3(-0.14, 0.20, 0.84), Vector3(-0.92, 0.23, 0.68), 0.155, 0.145, 9)
	# Второй накат — поперёк нижних.
	log_between.call("oak", Vector3(-1.06, 0.55, 0.30), Vector3(0.98, 0.58, -0.18), 0.20, 0.18, 11)
	log_between.call("dark", Vector3(0.98, 0.57, 0.26), Vector3(-0.24, 0.62, 0.58), 0.18, 0.16, 10)
	log_between.call("oak", Vector3(-0.86, 0.56, -0.62), Vector3(0.56, 0.60, -0.50), 0.17, 0.15, 10)
	# Третий накат и верхние брёвна.
	log_between.call("oak", Vector3(-0.84, 0.94, 0.00), Vector3(0.88, 0.97, 0.14), 0.185, 0.165, 10)
	log_between.call("dark", Vector3(0.56, 1.10, -0.52), Vector3(-0.56, 1.14, 0.34), 0.16, 0.145, 10)
	log_between.call("oak", Vector3(-0.44, 1.34, -0.36), Vector3(0.40, 1.36, -0.10), 0.14, 0.12, 9)
	# Наклонные брёвна-подпорки и хворост сверху.
	log_between.call("dark", Vector3(-1.10, 0.28, 0.70), Vector3(-0.72, 1.08, 0.08), 0.12, 0.10, 8)
	log_between.call("oak", Vector3(1.08, 0.16, -0.88), Vector3(0.82, 0.72, -0.62), 0.12, 0.10, 8)
	log_between.call("oak", Vector3(0.42, 0.88, 0.50), Vector3(0.26, 1.36, 0.14), 0.10, 0.085, 8)
	log_between.call("dark", Vector3(-0.90, 0.92, -0.20), Vector3(-1.12, 1.04, -0.50), 0.095, 0.08, 8)
	# Битая бочка на боку (задний левый угол): нижние клёпки и обручи на них.
	var bc := Vector3(-0.72, 0.34, -0.74)
	for k in 10:
		var a := deg_to_rad(58.0 + 27.0 * float(k))
		var stave_len := 0.70 + 0.035 * float(k % 3)
		var srot := Vector3(rad_to_deg(a), 0.0, 0.0)
		b.box("oak" if k % 2 == 0 else "pine",
			bc + Vector3(0.0, cos(a) * 0.27, sin(a) * 0.27),
			Vector3(stave_len, 0.038, 0.15), srot)
		for dx: float in [-0.22, 0.22]:
			b.box("iron", bc + Vector3(dx, cos(a) * 0.288, sin(a) * 0.288),
				Vector3(0.06, 0.024, 0.15), srot)
	# Сломанный ящик спереди слева.
	var cx := -0.86
	var cz := 0.50
	b.box("oak", Vector3(cx, 0.055, cz), Vector3(0.52, 0.045, 0.38), Vector3(0.0, 18.0, 0.0))
	b.box("dark", Vector3(cx - 0.02, 0.11, cz - 0.17), Vector3(0.50, 0.075, 0.038), Vector3(0.0, 18.0, 0.0))
	b.box("dark", Vector3(cx - 0.12, 0.11, cz + 0.18), Vector3(0.27, 0.075, 0.038), Vector3(0.0, 18.0, 0.0))
	b.box("pine", Vector3(cx - 0.16, 0.24, cz - 0.15), Vector3(0.17, 0.27, 0.032), Vector3(0.0, 18.0, 10.0))
	b.box("oak", Vector3(cx + 0.03, 0.22, cz - 0.13), Vector3(0.17, 0.22, 0.032), Vector3(0.0, 18.0, -8.0))
	b.box("pine", Vector3(cx + 0.14, 0.22, cz + 0.07), Vector3(0.17, 0.25, 0.032), Vector3(6.0, 38.0, 14.0))
	b.box("oak", Vector3(cx + 0.04, 0.09, cz + 0.23), Vector3(0.38, 0.038, 0.13), Vector3(4.0, 64.0, 0.0))
	b.box("dark", Vector3(cx - 0.30, 0.20, cz + 0.02), Vector3(0.14, 0.26, 0.03), Vector3(-8.0, 30.0, -14.0))
	# Доски: прислонены к куче, лежат на земле и на верхних брёвнах.
	board_between.call("oak", Vector3(-0.22, 0.03, 0.70), Vector3(0.22, 1.14, 0.06), 0.18, 0.042)
	board_between.call("pine", Vector3(0.52, 0.03, 0.68), Vector3(0.68, 0.80, 0.24), 0.16, 0.042)
	board_between.call("oak", Vector3(-0.40, 0.04, 0.96), Vector3(0.10, 0.05, 1.00), 0.16, 0.045)
	board_between.call("oak", Vector3(-0.34, 1.30, 0.06), Vector3(0.40, 1.24, -0.14), 0.19, 0.04)
	board_between.call("dark", Vector3(-1.08, 0.46, 0.20), Vector3(-0.80, 0.76, 0.06), 0.15, 0.042)
	board_between.call("pine", Vector3(0.76, 0.70, -0.72), Vector3(0.90, 1.06, -0.44), 0.14, 0.038)
	board_between.call("oak", Vector3(0.92, 0.04, -0.98), Vector3(1.16, 0.05, -0.70), 0.15, 0.04)
	# Валуны: на земле, на брёвнах и на самой верхушке.
	b.ball("wool", Vector3(-1.08, 0.10, 0.02), Vector3(0.16, 0.11, 0.13), 7, 3)
	b.ball("wool", Vector3(1.02, 0.10, -0.34), Vector3(0.16, 0.10, 0.13), 7, 3)
	b.ball("wool", Vector3(0.36, 0.075, 0.80), Vector3(0.11, 0.07, 0.09), 6, 3)
	b.ball("felt", Vector3(0.84, 0.065, 0.96), Vector3(0.12, 0.065, 0.09), 6, 3)
	b.ball("wool", Vector3(1.12, 0.10, -0.62), Vector3(0.13, 0.09, 0.11), 7, 3)
	b.ball("wool", Vector3(-0.22, 0.78, 0.52), Vector3(0.12, 0.085, 0.10), 7, 3)
	b.ball("wool", Vector3(0.56, 0.80, 0.34), Vector3(0.115, 0.085, 0.10), 7, 3)
	b.ball("felt", Vector3(-0.52, 0.47, -0.44), Vector3(0.12, 0.075, 0.11), 6, 3)
	b.ball("wool", Vector3(0.10, 0.075, 0.98), Vector3(0.13, 0.075, 0.10), 7, 3)
	b.ball("wool", Vector3(-0.98, 0.075, 0.86), Vector3(0.13, 0.08, 0.10), 7, 3)
	b.ball("felt", Vector3(0.70, 0.07, -1.00), Vector3(0.12, 0.07, 0.10), 6, 3)
	b.ball("wool", Vector3(-0.06, 0.98, 0.22), Vector3(0.10, 0.075, 0.09), 6, 3)
	b.ball("wool", Vector3(-0.30, 1.30, 0.14), Vector3(0.105, 0.08, 0.09), 6, 3)
	b.ball("wool", Vector3(0.32, 1.47, -0.15), Vector3(0.10, 0.08, 0.09), 6, 3)
	# Кирпичный бой.
	b.box("brick", Vector3(0.46, 0.035, 0.96), Vector3(0.19, 0.07, 0.10), Vector3(0.0, 25.0, 0.0))
	b.box("brick_light", Vector3(0.00, 0.035, 0.98), Vector3(0.18, 0.07, 0.095), Vector3(0.0, -40.0, 0.0))
	b.box("brick", Vector3(-1.02, 0.035, 0.90), Vector3(0.19, 0.07, 0.10), Vector3(0.0, 12.0, 0.0))
	b.box("brick", Vector3(1.12, 0.035, -0.08), Vector3(0.19, 0.07, 0.10), Vector3(0.0, 75.0, 0.0))
	b.box("brick_light", Vector3(-0.20, 0.035, -1.04), Vector3(0.19, 0.07, 0.10), Vector3(0.0, 15.0, 0.0))
	b.box("brick", Vector3(1.06, 0.035, 0.48), Vector3(0.18, 0.07, 0.095), Vector3(0.0, -30.0, 0.0))
	b.box("brick", Vector3(-0.06, 1.48, -0.25), Vector3(0.19, 0.07, 0.10), Vector3(0.0, 30.0, 10.0))
	b.box("brick_light", Vector3(0.90, 0.71, 0.44), Vector3(0.18, 0.065, 0.095), Vector3(8.0, 52.0, 0.0))
	# Щепа по земле, на брёвнах и на верхушке.
	var chips := [
		[-0.98, 0.80, 20.0], [-0.46, 0.96, 65.0], [0.06, 0.98, -30.0], [0.64, 0.96, 10.0],
		[1.08, 0.64, 80.0], [1.10, 0.32, -55.0], [0.90, -0.86, 35.0], [0.24, -0.96, 70.0],
		[-0.52, -0.96, 12.0], [-1.12, -0.66, 50.0], [-1.18, 0.60, 15.0], [1.16, 0.88, -40.0],
		[-0.64, 1.04, 25.0], [0.56, 1.02, -15.0], [1.10, -0.96, 60.0], [-1.10, -0.94, -30.0],
		[0.74, -1.04, 5.0], [-0.94, 1.02, 40.0]]
	for i in chips.size():
		var ch: Array = chips[i]
		b.box("linen" if i % 2 == 0 else "oak", Vector3(ch[0], 0.03, ch[1]),
			Vector3(0.13, 0.02, 0.05), Vector3(0.0, ch[2], 0.0))
	b.box("linen", Vector3(0.38, 1.00, 0.11), Vector3(0.13, 0.02, 0.05), Vector3(0.0, 35.0, 10.0))
	b.box("oak", Vector3(-0.50, 0.72, 0.18), Vector3(0.12, 0.02, 0.045), Vector3(0.0, 20.0, 8.0))
	b.box("linen", Vector3(0.06, 1.49, -0.38), Vector3(0.11, 0.02, 0.045), Vector3(0.0, -25.0, 0.0))
	b.box("oak", Vector3(-0.02, 1.30, 0.42), Vector3(0.11, 0.02, 0.045), Vector3(0.0, 48.0, 8.0))
	# Хворост.
	log_between.call("dark", Vector3(0.30, 0.025, 1.04), Vector3(0.80, 0.035, 1.00), 0.026, 0.016, 5)
	log_between.call("dark", Vector3(-1.18, 0.03, -0.04), Vector3(-0.88, 0.05, 0.08), 0.024, 0.016, 5)
	log_between.call("dark", Vector3(1.02, 0.03, -0.82), Vector3(0.72, 0.04, -1.02), 0.026, 0.016, 5)
	log_between.call("dark", Vector3(-0.72, 0.03, 1.00), Vector3(-0.30, 0.04, 1.02), 0.022, 0.014, 5)


## Старый погреб: кирпичный воротник, рама люка, две деревянные створки.
## opened=false — люк закрыт (виден углом из-под завала); opened=true — правая
## створка поднята на петле, под ней тёмный лаз, лесенка и бочонок.
func _model_rubble_hatch(b: KvassModels.Builder, opened: bool) -> void:
	b.box("dark", Vector3(0.0, 0.025, 0.07), Vector3(1.96, 0.05, 1.36))
	for i in 6:
		var bx := -0.75 + 0.30 * float(i)
		var bkey := "brick" if i % 2 == 0 else "brick_light"
		for rz: float in [-0.59, 0.73]:
			b.box(bkey, Vector3(bx, 0.075, rz), Vector3(0.28, 0.09, 0.14))
	for i in 3:
		var riz := -0.34 + 0.33 * float(i)
		for rx: float in [-0.91, 0.91]:
			b.box("brick_light" if i % 2 == 0 else "brick", Vector3(rx, 0.075, riz),
				Vector3(0.14, 0.09, 0.30))
	b.box("soot", Vector3(0.0, 0.062, 0.07), Vector3(1.62, 0.02, 1.06))
	for rz: float in [-0.48, 0.62]:
		b.box("dark", Vector3(0.0, 0.10, rz), Vector3(1.68, 0.09, 0.08))
	for rx: float in [-0.80, 0.80]:
		b.box("dark", Vector3(rx, 0.10, 0.07), Vector3(0.08, 0.09, 1.18))
	var lid_y := 0.185
	var ring_at := func(c: Vector3, basis: Basis) -> void:
		var pts: Array = []
		for k in 9:
			var a := TAU * float(k) / 8.0
			pts.append(c + basis * Vector3(cos(a) * 0.05, 0.0, sin(a) * 0.05))
		b.tube("iron", pts, 0.014, 5)
	# Левая створка всегда закрыта.
	for i in 4:
		b.box("oak" if i % 2 == 0 else "pine", Vector3(-0.70 + 0.195 * float(i), lid_y, 0.07),
			Vector3(0.187, 0.055, 1.0))
	for rz: float in [-0.28, 0.42]:
		b.box("dark", Vector3(-0.41, lid_y + 0.042, rz), Vector3(0.74, 0.035, 0.075))
	for rz: float in [-0.36, 0.50]:
		b.box("iron", Vector3(-0.80, lid_y + 0.015, rz), Vector3(0.13, 0.035, 0.065))
	ring_at.call(Vector3(-0.12, lid_y + 0.07, 0.07), Basis.IDENTITY)
	if not opened:
		for i in 4:
			b.box("oak" if i % 2 == 1 else "pine", Vector3(0.115 + 0.195 * float(i), lid_y, 0.07),
				Vector3(0.187, 0.055, 1.0))
		for rz: float in [-0.28, 0.42]:
			b.box("dark", Vector3(0.41, lid_y + 0.042, rz), Vector3(0.74, 0.035, 0.075))
		for rz: float in [-0.36, 0.50]:
			b.box("iron", Vector3(0.80, lid_y + 0.015, rz), Vector3(0.13, 0.035, 0.065))
		ring_at.call(Vector3(0.58, lid_y + 0.07, 0.42), Basis.IDENTITY)
		b.box("iron", Vector3(0.73, lid_y + 0.038, 0.50), Vector3(0.09, 0.025, 0.14))
		return
	# Правая створка поднята на петле наружу-вверх, под ней открытый лаз.
	var rot := Vector3(0.0, 0.0, -100.0)
	var basis := Basis.from_euler(rot * (PI / 180.0))
	var hinge := Vector3(0.80, 0.17, 0.07)
	for i in 4:
		var u := 0.105 + 0.195 * float(i)
		b.box("oak" if i % 2 == 1 else "pine", hinge + basis * Vector3(-u, 0.015, 0.0),
			Vector3(0.187, 0.055, 1.0), rot)
	for rz: float in [-0.28, 0.42]:
		b.box("dark", hinge + basis * Vector3(-0.39, 0.057, rz), Vector3(0.74, 0.035, 0.075), rot)
	for rz: float in [-0.36, 0.50]:
		b.box("iron", hinge + Vector3(0.0, 0.02, rz), Vector3(0.16, 0.04, 0.065))
	ring_at.call(hinge + basis * Vector3(-0.64, 0.075, 0.0), basis)
	# Лаз: лесенка вниз, бочонок и жбан с квасом.
	for sx: float in [0.10, 0.28]:
		b.box("oak", Vector3(sx, 0.068, 0.07), Vector3(0.045, 0.022, 0.98))
	for i in 4:
		b.box("pine" if i % 2 == 0 else "oak", Vector3(0.19, 0.078, 0.44 - 0.24 * float(i)),
			Vector3(0.24, 0.024, 0.065))
	b.cyl("oak", Vector3(0.54, 0.070, -0.24), 0.19, 0.19, 0.025, 12)
	b.lathe("iron", Vector3(0.54, 0.058, -0.24),
		[Vector2(0.188, 0.0), Vector2(0.212, 0.0), Vector2(0.212, 0.024), Vector2(0.188, 0.024)],
		12, Vector3.ZERO, false, false)
	b.lathe("amber", Vector3(0.52, 0.08, 0.32),
		[Vector2(0.05, 0.0), Vector2(0.062, 0.03), Vector2(0.062, 0.11), Vector2(0.04, 0.15)], 7)
	b.cyl("birch", Vector3(0.52, 0.238, 0.32), 0.024, 0.024, 0.02, 6)
	# Что осталось после разбора: пара щепок на воротнике и кирпич в сторонке.
	b.box("linen", Vector3(0.91, 0.135, 0.40), Vector3(0.12, 0.02, 0.045), Vector3(0.0, 28.0, 0.0))
	b.box("oak", Vector3(0.42, 0.135, 0.73), Vector3(0.11, 0.02, 0.045), Vector3(0.0, -18.0, 0.0))
	b.box("brick", Vector3(0.94, 0.035, 0.88), Vector3(0.19, 0.07, 0.10), Vector3(0.0, 22.0, 0.0))
	b.box("dark", Vector3(0.36, 0.03, 0.92), Vector3(0.24, 0.02, 0.04), Vector3(0.0, -32.0, 0.0))
