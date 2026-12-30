class_name HutorStation
extends StationInteractable
## Универсальный станок хутора (открывается с Акта III). Один скрипт на все 12
## точек: kind задаёт поведение, визуал и коллайдер.
##   * dryer, smokehouse, crusher, cheese_dairy, press, mash_tun — мгновенная
##     переработка предметов; собранный на верстаке станок даёт +1 к выходу
##     (кроме пресса/сыроварни — там свои правила, см. ниже).
##   * honey_extractor — мини-игра «Дымок и соты» (дневной лимит мёда).
##   * crate_packer — «Дюжина»: 12 бутылок сорта → ящик; собранный станок
##     упаковывает сразу, без мини-игры.
##   * keg_station — 12 бутылок (+ пустая кега, если установка не собрана) → кега.
##   * cellar — погреб: закладка до 6 бутылок и выдержка 2 дня.
##   * rubble — завал: мини-игра «Завал», после — доски и лом один раз.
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

## Тип точки хутора: dryer, smokehouse, honey_extractor, cheese_dairy,
## keg_station, crate_packer, press, icehouse, crusher, mash_tun, cellar, rubble.
@export var kind: String = ""

## Выбранный сорт для кеговой, упаковки и погреба ([R] переключает по кругу).
var selected_sort: String = "classic"
var _packing_sort: String = ""
var _rubble_visual: Node3D = null


func _ready() -> void:
	_setup_collider()
	super._ready()
	_build_visual()
	if kind == "rubble":
		refresh_cleared()


## Коллайдер под силуэт станка (до super._ready, где он создаётся).
func _setup_collider() -> void:
	match kind:
		"dryer":
			collider_size = Vector3(1.5, 2.2, 1.0)
			collider_offset_y = 1.1
		"smokehouse":
			collider_size = Vector3(1.4, 2.2, 1.3)
			collider_offset_y = 1.1
		"honey_extractor":
			collider_size = Vector3(1.5, 1.7, 1.0)
			collider_offset_y = 0.85
		"cheese_dairy":
			collider_size = Vector3(1.6, 1.4, 1.2)
			collider_offset_y = 0.7
		"keg_station":
			collider_size = Vector3(1.8, 1.4, 0.9)
			collider_offset_y = 0.7
		"crate_packer":
			collider_size = Vector3(1.8, 1.2, 0.9)
			collider_offset_y = 0.6
		"press":
			collider_size = Vector3(1.2, 1.9, 1.0)
			collider_offset_y = 0.95
		"icehouse":
			collider_size = Vector3(1.6, 1.1, 1.1)
			collider_offset_y = 0.55
		"crusher":
			collider_size = Vector3(1.3, 1.6, 1.0)
			collider_offset_y = 0.8
		"mash_tun":
			collider_size = Vector3(1.4, 1.6, 1.4)
			collider_offset_y = 0.8
		"cellar":
			collider_size = Vector3(1.6, 0.7, 1.2)
			collider_offset_y = 0.35
		"rubble":
			collider_size = Vector3(1.8, 1.2, 1.4)
			collider_offset_y = 0.6


# ---------------------------------------------------------------------------
# Подсказки и действия
# ---------------------------------------------------------------------------

func get_prompt(_player: Node) -> String:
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
		var smoke := AmbientFx.smoke(10)
		smoke.name = "Smoke"
		smoke.position = Vector3(0.28, 2.62, -0.22)
		add_child(smoke)


func _model_dryer(b: KvassModels.Builder) -> void:
	for sx in [-0.55, 0.55]:
		for sz in [-0.30, 0.30]:
			b.box("dark", Vector3(sx, 0.15, sz), Vector3(0.10, 0.30, 0.10))
	b.box("oak", Vector3(0.0, 1.15, 0.0), Vector3(1.30, 1.70, 0.80))
	# Тёмная рама-обрамление сзади, охристая дверца перед ней, рейки — поверх дверцы.
	b.box("dark", Vector3(0.0, 1.15, 0.405), Vector3(1.06, 1.46, 0.05))
	b.box("ochre", Vector3(0.0, 1.15, 0.435), Vector3(0.92, 1.30, 0.03))
	for i in 4:
		b.box("pine", Vector3(0.0, 0.60 + float(i) * 0.34, 0.47), Vector3(0.98, 0.07, 0.04))
	b.box("iron", Vector3(0.42, 1.15, 0.50), Vector3(0.05, 0.22, 0.05))
	b.box("dark", Vector3(0.0, 2.05, 0.0), Vector3(1.48, 0.12, 0.98))
	b.cyl("iron", Vector3(0.45, 2.30, -0.25), 0.08, 0.08, 0.40, 8)


func _model_smokehouse(b: KvassModels.Builder) -> void:
	b.box("dark", Vector3(0.0, 0.10, 0.0), Vector3(1.30, 0.20, 1.16))
	for sx in [-0.52, 0.52]:
		for sz in [-0.44, 0.44]:
			b.box("dark", Vector3(sx, 0.28, sz), Vector3(0.12, 0.24, 0.12))
	b.box("oak", Vector3(0.0, 0.95, 0.0), Vector3(1.16, 1.12, 1.06))
	b.box("soot", Vector3(0.0, 0.92, 0.54), Vector3(0.62, 0.70, 0.05))
	b.box("iron", Vector3(0.36, 0.94, 0.57), Vector3(0.05, 0.16, 0.05))
	for i in 3:
		b.box("iron", Vector3(-0.28 + float(i) * 0.28, 1.40, 0.57), Vector3(0.04, 0.20, 0.04))
	b.cyl("dark", Vector3(0.0, 1.68, 0.0), 0.94, 0.16, 0.46, 8)
	# Труба уходит внутрь шатра (раньше висела на 13 см выше ската).
	b.cyl("iron", Vector3(0.28, 2.05, -0.22), 0.10, 0.10, 0.96, 8)
	b.cyl("soot", Vector3(0.28, 2.55, -0.22), 0.12, 0.12, 0.06, 8)


func _model_honey(b: KvassModels.Builder) -> void:
	for sx in [-0.42, 0.42]:
		for sz in [-0.30, 0.30]:
			b.box("dark", Vector3(sx, 0.16, sz), Vector3(0.10, 0.32, 0.10))
	b.box("dark", Vector3(0.0, 0.34, 0.0), Vector3(1.0, 0.08, 0.72))
	# Бак стоит на столе (низ на y = 0.38, без зазора).
	b.lathe("steel", Vector3(0.0, 0.38, 0.0),
		[Vector2(0.30, 0.0), Vector2(0.34, 0.06), Vector2(0.34, 0.80), Vector2(0.30, 0.86)],
		12, Vector3.ZERO, true, false)
	b.cyl("oak", Vector3(0.0, 1.26, 0.0), 0.36, 0.34, 0.08, 12)
	b.cyl("brass", Vector3(0.0, 1.32, 0.0), 0.08, 0.08, 0.06, 8)
	b.cyl("iron", Vector3(0.48, 0.90, 0.0), 0.035, 0.035, 0.30, 6, Vector3(0.0, 0.0, 90.0))
	b.box("oak", Vector3(0.64, 0.90, 0.0), Vector3(0.06, 0.36, 0.06))
	b.box("brass", Vector3(0.0, 0.36, 0.44), Vector3(0.34, 0.05, 0.22))
	# Улей-колода стоит на земле (низ на y = 0), крышка и леток — по месту.
	b.box("pine", Vector3(-0.72, 0.31, 0.10), Vector3(0.46, 0.62, 0.44))
	b.box("ochre", Vector3(-0.72, 0.66, 0.10), Vector3(0.54, 0.08, 0.52))
	b.box("soot", Vector3(-0.72, 0.22, 0.33), Vector3(0.18, 0.05, 0.04))


func _model_cheese(b: KvassModels.Builder) -> void:
	b.box("brick", Vector3(0.0, 0.32, 0.0), Vector3(1.50, 0.64, 1.10))
	b.box("brick_light", Vector3(0.0, 0.66, 0.0), Vector3(1.60, 0.08, 1.20))
	b.box("soot", Vector3(0.0, 0.22, 0.56), Vector3(0.44, 0.28, 0.05))
	b.lathe("steel", Vector3(0.0, 0.70, -0.02),
		[Vector2(0.30, 0.0), Vector2(0.44, 0.14), Vector2(0.46, 0.50), Vector2(0.42, 0.56),
			Vector2(0.39, 0.56), Vector2(0.40, 0.48)], 12, Vector3.ZERO, true, false)
	b.cyl("linen", Vector3(0.0, 1.26, -0.02), 0.40, 0.40, 0.03, 12)
	b.cyl("oak", Vector3(0.24, 1.55, -0.02), 0.03, 0.03, 0.62, 6, Vector3(0.0, 0.0, 24.0))
	# Головки сыра стоят на полке-подставке друг на друге без зазора.
	b.cyl("ochre", Vector3(-0.58, 0.75, 0.34), 0.13, 0.13, 0.10, 10)
	b.cyl("ochre", Vector3(-0.58, 0.845, 0.34), 0.11, 0.11, 0.09, 10)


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
	for sx in [-0.72, 0.72]:
		for sz in [-0.28, 0.28]:
			b.box("dark", Vector3(sx, 0.40, sz), Vector3(0.09, 0.80, 0.09))
	for i in 3:
		b.box("pine", Vector3(0.0, 0.83, -0.22 + float(i) * 0.22), Vector3(1.60, 0.06, 0.20))
	# Ящик с бутылками
	b.box("oak", Vector3(-0.36, 0.91, -0.04), Vector3(0.62, 0.10, 0.46))
	b.box("dark", Vector3(-0.36, 0.98, -0.04), Vector3(0.56, 0.06, 0.40))
	for i in 4:
		for j in 2:
			var bx := -0.57 + float(i) * 0.14
			var bz := -0.18 + float(j) * 0.28
			b.cyl("amber", Vector3(bx, 1.08, bz), 0.035, 0.035, 0.18, 6)
			b.cyl("birch", Vector3(bx, 1.18, bz), 0.02, 0.02, 0.05, 5)
	# Пустая тара и коробка
	b.box("pine", Vector3(0.46, 0.94, 0.04), Vector3(0.42, 0.16, 0.32))
	for i in 3:
		b.cyl("glass", Vector3(0.32 + float(i) * 0.12, 1.04, 0.02), 0.035, 0.025, 0.16, 6)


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
	for sx in [-0.60, 0.60]:
		b.box("dark", Vector3(sx, 0.10, 0.0), Vector3(0.14, 0.20, 1.20))
	b.box("oak", Vector3(0.0, 0.55, 0.0), Vector3(1.40, 0.72, 1.00))
	for y in [0.24, 0.86]:
		b.box("iron", Vector3(0.0, y, 0.0), Vector3(1.44, 0.06, 1.04))
	# Две створки крышки лежат на срубе (низ на y = 0.91), ручка — на стыке.
	b.box("dark", Vector3(-0.36, 0.96, 0.0), Vector3(0.66, 0.10, 1.04))
	b.box("dark", Vector3(0.36, 0.96, 0.0), Vector3(0.66, 0.10, 1.04))
	b.box("iron", Vector3(0.0, 0.98, 0.50), Vector3(0.18, 0.06, 0.05))
	# Ледяной блок вплотную к срубу и ведро на земле.
	b.box("glass", Vector3(-0.93, 0.25, 0.22), Vector3(0.42, 0.50, 0.50))
	b.cyl("steel", Vector3(0.96, 0.18, -0.20), 0.14, 0.12, 0.36, 8)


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
	b.box("dark", Vector3(0.0, 0.10, 0.0), Vector3(1.50, 0.20, 1.10))
	b.box("oak", Vector3(0.0, 0.26, 0.0), Vector3(1.30, 0.24, 0.92))
	for side in [-1.0, 1.0]:
		b.box("pine", Vector3(side * 0.32, 0.47, 0.0), Vector3(0.62, 0.08, 0.88),
			Vector3(0.0, 0.0, side * 9.0))
		b.box("iron", Vector3(side * 0.08, 0.49, 0.0), Vector3(0.08, 0.05, 0.14))
	# Навес на четырёх стойках: задние выше, передние ниже — обе пары подпирают скат.
	b.box("dark", Vector3(-0.60, 0.9365, -0.48), Vector3(0.10, 1.473, 0.10))
	b.box("dark", Vector3(0.60, 0.9365, -0.48), Vector3(0.10, 1.473, 0.10))
	b.box("dark", Vector3(-0.60, 0.9035, 0.28), Vector3(0.10, 1.047, 0.10))
	b.box("dark", Vector3(0.60, 0.9035, 0.28), Vector3(0.10, 1.047, 0.10))
	b.box("dark", Vector3(0.0, 1.62, -0.20), Vector3(1.50, 0.08, 1.20), Vector3(18.0, 0.0, 0.0))
	# Крюк подвешен к настилу, фонарь — к крюку.
	b.box("iron", Vector3(0.0, 1.55, -0.44), Vector3(0.04, 0.22, 0.04))
	b.cyl("glow", Vector3(0.0, 1.37, -0.44), 0.06, 0.08, 0.16, 6)


func _model_rubble(b: KvassModels.Builder) -> void:
	# Штабель-завал: брёвна лежат друг на друге по круговой укладке (радиус r,
	# шаг между центрами 2r, верхний ряд в ложбинах нижнего), без висящих в воздухе.
	var along_x := Vector3(0.0, 0.0, 90.0)
	var along_z := Vector3(90.0, 0.0, 0.0)
	# Нижний ряд (r = 0.18, y = 0.18): три бревна вдоль X.
	for z: float in [-0.36, 0.0, 0.36]:
		b.cyl("dark" if z != 0.0 else "oak", Vector3(0.04 * signf(z), 0.18, z), 0.18, 0.18, 1.40, 8, along_x)
	# Второй ряд (r = 0.17): два бревна в ложбинах, y = 0.18 + sqrt(0.35² - 0.18²) = 0.48.
	for z: float in [-0.18, 0.18]:
		b.cyl("oak" if z < 0.0 else "dark", Vector3(-0.05 * signf(z), 0.48, z), 0.17, 0.17, 1.30, 8, along_x)
	# Третье бревно поперёк (вдоль Z) поверх второго ряда: y = 0.48 + (0.17 + 0.17) = 0.82.
	b.cyl("oak", Vector3(0.0, 0.82, 0.0), 0.17, 0.17, 1.30, 8, along_z)
	# Малое бревно сверху сбоку: опирается на поперечное, y = 0.82 + sqrt(0.30² - 0.22²) = 1.024.
	b.cyl("dark", Vector3(0.22, 1.024, 0.0), 0.13, 0.13, 1.00, 8, along_x)
