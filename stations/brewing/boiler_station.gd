class_name BoilerStation
extends StationInteractable
## Котёл для сусла (этап 3). 1 rye_rusks + 1 water_bucket -> 1 wort_bucket.
##
## Вода приходит из рук (тяжёлое ведро) или из инвентаря — станок не заставляет
## бегать за ведром повторно. Мини-игра «Варка» (ui/minigames/brewing_minigame.gd,
## 3D-процесс у котла): ЛКМ/Q по котлу с круговым движением прицела — помешивание,
## лоток ягод/трав после урока бабки Нины; итог — ok / weak. Взрыв варки вдали
## (таймер / качество <20%) ломает котёл, сгорает и закладка: сухари, вода, добавка.
## Числовое качество помешивания (0..1) сохраняется в партию ключом
## WorldState.batch_quality["boil_quality"] — так же, как «smoke» у бочки;
## "boil" остаётся строкой для расчёта цены (см. ShopUi.quality_factor).
##
## Шаг охлаждения (Фаза 2): после варки сусло ~90 °C, и лить его в бочку нельзя —
## закваска «сварится». Температура партии живёт в WorldState.batch_quality
## ["wort_temp"] и снижается САМА по игровому времени: 18 реальных минут = 24
## игровых часа (valley.DAY_LENGTH_SECONDS), то есть 45 реальных секунд на час.
## [E] на котле — 3D-процесс «Охлаждение сусла» (ui/minigames/cooling_minigame.gd):
## ЛКМ/Q/Пробел по котлу или ложке-мешалке сбивают ~4.5 °C, в коридоре 22–28 °C
## надо удержать сусло секунду. Headless — обычное «размешать» (−8 °C).
## Взрыв 3D-процесса (таймер вдали / качество <20% вдали) ломает котёл: ремонт
## 1 доска + 1 лом (BREAKDOWN_COST), сырьё сгорает. Сон (advance_day) остужает партию сразу.
##
## Фаза 2.2: скрафченная «Мешалка сусла» (machine_id = auto_stirrer) крутит
## лопасти сама и обдувает сусло холодным воздухом: новой партии этап охлаждения
## не нужен — после варки она сразу готова к закваске (wort_temp не растёт),
## мини-игра «Охлаждение» и tick_cooling() не требуются, слив в бочку и
## автоварка не блокируются температурой. Уже горячая партия (старый сейв или
## партия без мешалки) по-прежнему остужается вручную: tick_cooling() и [E] −8 °C.

const BrewingScript := preload("res://ui/minigames/brewing_minigame.gd")
const CoolingScript := preload("res://ui/minigames/cooling_minigame.gd")
const HutorScript := preload("res://core/hutor.gd")

const RUSKS := "rye_rusks"
const WATER := "water_bucket"
const WORT := "wort_bucket"
const CRUSHED_GRAIN := "crushed_grain"

## Температуры партии, °C.
const HOT_TEMP := 90.0
const AMBIENT_TEMP := 18.0
const PITCH_MIN_TEMP := 22.0
const PITCH_MAX_TEMP := 28.0

## 1080 реальных секунд на 24 игровых часа — как DAY_LENGTH_SECONDS в valley.gd.
const REAL_SECONDS_PER_GAME_HOUR := 45.0
## Естественное остывание котла: 36 °C за игровой час (90 -> 22 меньше чем за 2 ч).
const COOL_DEG_PER_GAME_HOUR := 36.0
## Один взмах/ковш холодной воды.
const STIR_DROP_DEG := 8.0

## Фаза 2.2: мешалка — станок с верстака: сама мешает сусло и убирает охлаждение.
const AUTO_STIRRER := "auto_stirrer"

## Добавки сусла: сорт → предмет инвентаря (списывается 1 шт.).
const ADDITIVE_ITEM := {"berry": "forest_berries", "herbal": "wild_herbs"}

## Поломка котла из-за перегрева/взрыва 3D-процесса (не шторм): чинится
## 1 доской и 1 ломом. Хранится в payload станка рядом с broken.
const BREAKDOWN_COST := {"boards": 1, "scrap_metal": 1}
const BREAKDOWN_REASON := "burnout"

var _upgrade_visual: Node3D


func _ready() -> void:
	super._ready()
	# Готовая модель медного котла на очаге (основание на y = 0).
	add_child(KvassModels.build_boiler())
	# Пар над варевом: 10 частиц, unshaded — для HD 8670M это бесплатно.
	var steam := AmbientFx.steam(10)
	steam.position = Vector3(0.0, 0.92, 0.0)
	add_child(steam)
	_setup_upgrade_visual()
	# Ночь/сон остужают партию мгновенно: ждать 2 игровых часа у котла ночью глупо.
	if not EventBus.day_changed.is_connected(_on_day_changed):
		EventBus.day_changed.connect(_on_day_changed)
	EventBus.game_loaded.connect(_refresh_broken_visual)
	EventBus.station_changed.connect(_on_station_changed)
	_refresh_broken_visual()


func _exit_tree() -> void:
	if EventBus.day_changed.is_connected(_on_day_changed):
		EventBus.day_changed.disconnect(_on_day_changed)


func _process(delta: float) -> void:
	tick_cooling(delta)


## Автоварка классики с мешалкой (альт-клавиша): мгновенно, качество ok, без мини-игры.
## Мешалка убирает охлаждение, поэтому автоварка не ждёт остывания партии.
func get_alt_prompt(_player: Node) -> String:
	if is_broken() or not has_auto_stirrer():
		return ""
	return "[R] Автоварка классики (мешалка)"


func alt_interact(_player: Node) -> void:
	if is_broken():
		repair_broken()
		return
	if not has_auto_stirrer() or _busy or _minigame != null:
		return
	boil("ok", 1.0)


func get_prompt(player: Node) -> String:
	if _minigame is Minigame3DBase and _minigame.is_open():
		return (_minigame as Minigame3DBase).prompt_text()
	if is_broken():
		return repair_prompt()
	var temp := wort_temp()
	if temp > PITCH_MAX_TEMP:
		if has_auto_stirrer():
			return "[E] Мешалка сусла: размешать вручную, %.0f °C — обдует и сразу в бочку" % temp
		return "[E] Размешать сусло: %.0f °C (в бочку — 22–28 °C)" % temp
	if temp > AMBIENT_TEMP + 0.5:
		return "Сусло остыло: %.0f °C — можно переливать в бочку" % temp
	if not has_input(RUSKS):
		return "[E] Нужны сухари"
	if not has_input(WATER):
		return "[E] Нужно ведро воды"
	return super.get_prompt(player)


## Котёл сломан именно перегревом/взрывом 3D-процесса (ремонт: доска + лом).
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
			return "[E] Починить котёл — 1 доска, 1 лом"
		return "[E] Починить котёл (нужно: %s)" % missing
	return super.repair_prompt()


func repair_broken() -> bool:
	if is_burnout_broken():
		if not StoryQuestsScript.consume_items(_item_tree(), _item_origin(), BREAKDOWN_COST):
			EventBus.notification.emit("Для починки котла не хватает: %s" % StoryQuestsScript.missing_text(
				_item_tree(), _item_origin(), BREAKDOWN_COST))
			return false
		WorldState.apply_intent({
			"action": "set_station",
			"station_id": station_id,
			"data": {"payload": {"broken": false, "broken_reason": ""}},
		})
		EventBus.notification.emit("Котёл починен.")
		StoryQuestsScript.check_storm_done()
		return true
	return super.repair_broken()


## Процесс сорван взрывом: горячая партия сгорает (сусло выкипело, вёдра сусла
## у станка — в утиль), котёл ломается до ремонта 1 доской и 1 ломом.
## У варки партии-сусла ещё нет: boil() не вызывался, поэтому сгорает закладка
## (1 сухарь + 1 ведро воды + выбранная в игре добавка, если она была).
func _on_process_broken(_info: Dictionary) -> void:
	if _minigame != null and _minigame.get_script() == BrewingScript:
		_burn_brew_inputs()
	else:
		var burned := count_input(WORT)
		if burned > 0:
			take_input(WORT, burned)
	for key: String in ["wort_temp", "boil", "boil_quality", "additive"]:
		WorldState.batch_quality.erase(key)
	WorldState.apply_intent({
		"action": "set_station",
		"station_id": station_id,
		"data": {"payload": {"broken": true, "broken_reason": BREAKDOWN_REASON}},
	})
	EventBus.notification.emit("Котёл сломался! Починить: 1 доска, 1 лом")


## Сгоревшая закладка варки: то, что boil() списал бы по итогу процесса.
func _burn_brew_inputs() -> void:
	take_input(RUSKS, 1)
	take_input(WATER, 1)
	var raw: Variant = _minigame.get("_additive") if _minigame != null else ""
	if raw is String and String(raw) != "":
		take_input(String(ADDITIVE_ITEM.get(String(raw), "")), 1)


func _on_station_changed(id: String) -> void:
	if id == station_id:
		_refresh_broken_visual()


func _refresh_broken_visual() -> void:
	Minigame3DBase.apply_broken_visual(self, is_broken())


func world_pin_anchor() -> Vector3:
	return to_global(Vector3(0.0, 1.95, 0.35))


## Пока сусло горячее, [E] — это охлаждение (мини-игра «Охлаждение»).
func _build_minigame(_player: Node) -> MinigameBase:
	# С мешалкой этапа охлаждения нет: старая горячая партия (сейв / партия без
	# мешалки) обдувается сразу, и мини-игра «Охлаждение» не открывается.
	if is_wort_hot() and has_auto_stirrer():
		_cool_instantly()
	if is_wort_hot():
		return CoolingScript.new()
	if not has_input(RUSKS):
		EventBus.notification.emit("Сначала нужны сухари")
		return null
	if not has_input(WATER):
		EventBus.notification.emit("Нужно ведро воды из колодца или ручья")
		return null
	return BrewingScript.new()


func _make_context(player: Node) -> Dictionary:
	var ctx := super._make_context(player)
	ctx["auto_stir"] = has_auto_stirrer()
	# Позиция котла: по ней мини-игра ищет тачку и кузов (ItemAccess), чтобы
	# лоток добавок показывал только реально доступные ягоды и травы.
	ctx["origin"] = global_position
	if is_wort_hot():
		ctx["title"] = "Охлаждение сусла"
		ctx["hint"] = "Поймай коридор 22–28 °C и удержи его секунду. Размешивай ложкой или у котла, пока термометр не упадёт."
		# Термометр мини-игры стартует с реальной температуры партии, а не всегда с 90 °C.
		ctx["temp"] = wort_temp()
		ctx["time_limit"] = CoolingScript.TIME_LIMIT
	else:
		ctx["title"] = "Варка сусла"
		ctx["hint"] = "Зажми ЛКМ/Q на котле и веди прицел по кругу — ровно, без брызг."
		ctx["time_limit"] = BrewingScript.TIME_LIMIT
	return ctx


func _apply_minigame_result(result: Dictionary) -> void:
	if String(result.get("kind", "")) == "cool":
		_finish_cooling(result)
		return
	boil(String(result.get("value", "ok")), float(result.get("quality", 1.0)),
		String(result.get("additive", "")))


## Итог охлаждения. Без температуры (headless) — обычное «размешать» на −8 °C.
func _finish_cooling(result: Dictionary) -> void:
	if not result.has("temp"):
		stir()
		return
	_set_wort_temp(float(result["temp"]))
	var after := wort_temp()
	if String(result.get("value", "ok")) == "cold":
		EventBus.notification.emit("Перестудили: %.0f °C (норма 22–28 °C)" % after)
	elif after <= PITCH_MAX_TEMP:
		EventBus.notification.emit("Сусло остыло: %.0f °C — можно в бочку" % after)
	else:
		EventBus.notification.emit("Размешали: %.0f °C" % after)


## additive: "" (классика) / "berry" / "herbal". Добавка списывается 1 шт. при варке.
func boil(quality: String = "ok", quality_score: float = 1.0, additive: String = "") -> bool:
	# С мешалкой охлаждение не блокирует варку: старая горячая партия обдувается сразу.
	if is_wort_hot() and has_auto_stirrer():
		_cool_instantly()
	if is_wort_hot():
		EventBus.notification.emit("Прошлая партия ещё горячая — сначала остудите")
		return false
	if not has_input(RUSKS):
		EventBus.notification.emit("Сначала нужны сухари")
		return false
	if not has_input(WATER):
		EventBus.notification.emit("Нужно ведро воды из колодца или ручья")
		return false
	if additive != "" and not has_input(String(ADDITIVE_ITEM.get(additive, ""))):
		EventBus.notification.emit("Добавки не осталось при себе")
		return false
	if not consume_item(RUSKS, 1):
		return false
	# Вода может быть в руках или в тачке — забираем откуда есть.
	if not take_input(WATER):
		return false
	if additive != "":
		consume_item(String(ADDITIVE_ITEM[additive]), 1)
		WorldState.batch_quality["additive"] = additive
	else:
		WorldState.batch_quality.erase("additive")
	# Дроблёное зерно рядом с котлом: +1 ведро сусла с закладки.
	var grain_bonus := 0
	if has_input(CRUSHED_GRAIN) and consume_item(CRUSHED_GRAIN, 1):
		grain_bonus = 1

	WorldState.batch_quality["boil"] = quality
	# Числовое качество помешивания (0..1) — по образцу barrel_station «smoke».
	WorldState.batch_quality["boil_quality"] = clampf(quality_score, 0.0, 1.0)
	# Свежее сусло горячее: в бочку его пустят только после охлаждения.
	# С мешалкой охлаждения нет: она обдувает сусло, и партия сразу готова к закваске.
	var with_stirrer := has_auto_stirrer()
	if with_stirrer:
		WorldState.batch_quality.erase("wort_temp")
	else:
		_set_wort_temp(HOT_TEMP)
	WorldState.apply_intent({
		"action": "set_station",
		"station_id": station_id,
		"data": {"state": "done", "payload": {
			"boil": quality, "wort_temp": AMBIENT_TEMP if with_stirrer else HOT_TEMP,
		}},
	})
	# Сусло — физически: в руки, в тачку или кучкой у котла. Тир 2–3 (медный
	# кожух / паровая рубашка) даёт +1/+2 сусла с той же закладки.
	give_output(WORT, 1 + tier_bonus() + grain_bonus)
	var grain_note := " · дроблёное зерно: +1 сусло" if grain_bonus > 0 else ""
	if additive == "berry":
		EventBus.notification.emit("Сварено ягодное сусло! %.0f °C%s" % [wort_temp(), grain_note])
	elif additive == "herbal":
		EventBus.notification.emit("Сварено травяное сусло! %.0f °C%s" % [wort_temp(), grain_note])
	elif quality == "spilled":
		if with_stirrer:
			EventBus.notification.emit("Сусло убежало, но часть спасена — мешалка обдула его: можно в бочку%s" % grain_note)
		else:
			EventBus.notification.emit("Сусло убежало, но часть спасена — остудите до 22–28 °C%s" % grain_note)
	elif with_stirrer:
		EventBus.notification.emit("Мешалка размешала и обдула сусло: %.0f °C — можно сразу в бочку%s" % [wort_temp(), grain_note])
	else:
		EventBus.notification.emit("Сусло готово: %.0f °C — остудите до 22–28 °C%s" % [wort_temp(), grain_note])
	HutorScript.note_use("boiler")
	return true


# ---------------------------------------------------------------------------
# Температура партии
# ---------------------------------------------------------------------------

## Текущая температура сусла. Нет ключа — значит горячей партии нет (улица).
func wort_temp() -> float:
	return float(WorldState.batch_quality.get("wort_temp", AMBIENT_TEMP))


## true — в бочку лить рано, дрожжи сварятся.
func is_wort_hot() -> bool:
	return wort_temp() > PITCH_MAX_TEMP


## true — температура рабочая для закваски (22–28 °C).
func is_ready_for_pitching() -> bool:
	var temp := wort_temp()
	return temp >= PITCH_MIN_TEMP and temp <= PITCH_MAX_TEMP


## Охлаждение по реальному времени (вызывается из _process и тестами).
## Для горячей партии без мешалки (и для старых сейвов) скорость прежняя;
## новая партия с мешалкой горячей не становится вовсе (см. boil()).
func tick_cooling(real_seconds: float) -> void:
	var temp := wort_temp()
	if temp <= AMBIENT_TEMP or real_seconds <= 0.0:
		return
	var drop := COOL_DEG_PER_GAME_HOUR * real_seconds / REAL_SECONDS_PER_GAME_HOUR
	_set_wort_temp(temp - drop)


## Мешалка обдувает сусло: горячая партия сразу становится готовой к закваске.
## Этап охлаждения (CoolingMinigame, tick_cooling, [E]-взмахи) пропадает.
func _cool_instantly() -> void:
	if wort_temp() <= AMBIENT_TEMP:
		return
	_set_wort_temp(AMBIENT_TEMP)
	EventBus.notification.emit("Мешалка обдула сусло: %.0f °C — можно в бочку" % wort_temp())


## true — «Мешалка сусла» скрафчена на верстаке (Фаза 2.2).
func has_auto_stirrer() -> bool:
	return (WorldState.machines_built as Array).has(AUTO_STIRRER)


## Размешать сусло / обдать холодной водой: минус 8 °C за взмах.
func stir() -> bool:
	var before := wort_temp()
	if before <= PITCH_MAX_TEMP:
		EventBus.notification.emit("Сусло уже остыло: %.0f °C" % before)
		return false
	_set_wort_temp(before - STIR_DROP_DEG)
	var after := wort_temp()
	if after <= PITCH_MAX_TEMP:
		EventBus.notification.emit("Сусло остыло: %.0f °C — можно в бочку" % after)
	else:
		EventBus.notification.emit("Размешали: %.0f °C" % after)
	return true


func _set_wort_temp(value: float) -> void:
	WorldState.batch_quality["wort_temp"] = clampf(value, AMBIENT_TEMP, HOT_TEMP)


func _on_day_changed(_day: int, _time_of_day: float) -> void:
	# Ночь или сон: партия остыла до уличной температуры.
	if wort_temp() > AMBIENT_TEMP:
		_set_wort_temp(AMBIENT_TEMP)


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
	_upgrade_visual.visible = has_auto_stirrer()


func _on_machine_crafted(machine_id: String) -> void:
	if machine_id == AUTO_STIRRER:
		_refresh_upgrade_visual()


## Парогенератор («Мешалка сусла»): чугунная топка с дверцей, углями и огнём,
## клёпаный медный бак с латунными обручами, манометр, паровой свисток, две
## паровые трубы и боковой маховик-вентиль. Ставится поверх штатного котла,
## поэтому топка и бак шире него и полностью укрывают чашу, кирпичное кольцо
## и ножки; центр, посадка и габарит (x ±0.64, y до 1.60) сохранены.
func _build_upgrade_visual() -> Node3D:
	var b := KvassModels.Builder.new()
	# Чугунная топка-барабан у пола + поясок и заклёпки.
	b.lathe("iron", Vector3.ZERO, [Vector2(0.50, 0.0), Vector2(0.585, 0.035), Vector2(0.60, 0.15),
		Vector2(0.585, 0.26), Vector2(0.50, 0.335), Vector2(0.44, 0.36)], 16, Vector3.ZERO, true, false)
	b.lathe("iron", Vector3(0.0, 0.20, 0.0), [Vector2(0.588, 0.0), Vector2(0.612, 0.014),
		Vector2(0.612, 0.044), Vector2(0.588, 0.058)], 16, Vector3.ZERO, false, false)
	for i in 10:
		var fa := TAU * (float(i) + 0.5) / 10.0
		b.ball("brass", Vector3(sin(fa) * 0.604, 0.278, cos(fa) * 0.604), Vector3(0.014, 0.014, 0.014), 5, 2)
	# Дверца топки: тёмный зев, угли и пламя, чугунная рама, латунные петли и засов.
	b.box("soot", Vector3(0.0, 0.16, 0.555), Vector3(0.36, 0.21, 0.05))
	b.box("iron", Vector3(0.0, 0.29, 0.60), Vector3(0.46, 0.05, 0.07))
	b.box("iron", Vector3(0.0, 0.035, 0.595), Vector3(0.46, 0.05, 0.08))
	for side: float in [-1.0, 1.0]:
		b.box("iron", Vector3(side * 0.205, 0.16, 0.59), Vector3(0.05, 0.30, 0.07))
	b.ball("ember", Vector3(-0.10, 0.078, 0.588), Vector3(0.055, 0.035, 0.022), 6, 2)
	b.ball("ember", Vector3(0.0, 0.072, 0.592), Vector3(0.06, 0.038, 0.022), 6, 2)
	b.ball("ember", Vector3(0.10, 0.078, 0.588), Vector3(0.05, 0.034, 0.022), 6, 2)
	b.lathe("flame", Vector3(-0.045, 0.10, 0.565), [Vector2(0.036, 0.0), Vector2(0.045, 0.06),
		Vector2(0.0, 0.17)], 5, Vector3.ZERO, false, false)
	b.lathe("flame", Vector3(0.065, 0.10, 0.56), [Vector2(0.028, 0.0), Vector2(0.036, 0.05),
		Vector2(0.0, 0.12)], 5, Vector3.ZERO, false, false)
	for hy: float in [0.095, 0.225]:
		b.box("brass", Vector3(-0.238, hy, 0.59), Vector3(0.036, 0.07, 0.055))
	b.box("brass", Vector3(0.236, 0.16, 0.60), Vector3(0.03, 0.10, 0.035))
	b.ball("brass", Vector3(0.236, 0.11, 0.615), Vector3(0.025, 0.025, 0.02), 6, 3)
	# Медный бак с латунными обручами и двумя рядами заклёпок.
	b.lathe("copper", Vector3(0.0, 0.34, 0.0), [Vector2(0.46, 0.0), Vector2(0.49, 0.045),
		Vector2(0.49, 0.42), Vector2(0.47, 0.50), Vector2(0.40, 0.60), Vector2(0.28, 0.67),
		Vector2(0.17, 0.70), Vector2(0.15, 0.72)], 16, Vector3.ZERO, true, true)
	b.lathe("brass", Vector3(0.0, 0.395, 0.0), [Vector2(0.485, 0.0), Vector2(0.505, 0.012),
		Vector2(0.505, 0.038), Vector2(0.485, 0.05)], 16, Vector3.ZERO, false, false)
	b.lathe("brass", Vector3(0.0, 0.755, 0.0), [Vector2(0.485, 0.0), Vector2(0.505, 0.012),
		Vector2(0.505, 0.038), Vector2(0.485, 0.05)], 16, Vector3.ZERO, false, false)
	b.lathe("brass", Vector3(0.0, 0.845, 0.0), [Vector2(0.45, 0.0), Vector2(0.474, 0.012),
		Vector2(0.474, 0.036), Vector2(0.45, 0.048)], 16, Vector3.ZERO, false, false)
	for row_y: float in [0.47, 0.71]:
		for i in 10:
			var a := TAU * (float(i) + 0.5) / 10.0
			b.ball("brass", Vector3(sin(a) * 0.493, row_y, cos(a) * 0.493), Vector3(0.013, 0.013, 0.013), 5, 2)
	# Паровой колпак на горловине бака.
	b.lathe("brass", Vector3(0.0, 1.05, 0.0), [Vector2(0.175, 0.0), Vector2(0.175, 0.03),
		Vector2(0.13, 0.045)], 14, Vector3.ZERO, true, true)
	b.lathe("copper", Vector3(0.0, 1.09, 0.0), [Vector2(0.12, 0.0), Vector2(0.12, 0.06),
		Vector2(0.095, 0.11), Vector2(0.05, 0.14), Vector2(0.025, 0.15)], 12, Vector3.ZERO, true, true)
	# Свисток с рычагом на колпаке.
	b.cyl("brass", Vector3(0.0, 1.26, 0.0), 0.038, 0.030, 0.09, 8)
	b.lathe("brass", Vector3(0.0, 1.30, 0.0), [Vector2(0.03, 0.0), Vector2(0.052, 0.02),
		Vector2(0.052, 0.04), Vector2(0.02, 0.075)], 10, Vector3.ZERO, true, true)
	b.box("iron", Vector3(0.055, 1.352, 0.0), Vector3(0.12, 0.018, 0.022), Vector3(0.0, 0.0, -14.0))
	b.ball("brass", Vector3(0.115, 1.367, 0.0), Vector3(0.022, 0.018, 0.022), 6, 3)
	# Манометр на передней стенке бака (слева): латунный корпус, циферблат, стрелка.
	b.lathe("brass", Vector3(-0.20, 0.90, 0.386), [Vector2(0.105, 0.0), Vector2(0.105, 0.045),
		Vector2(0.095, 0.052)], 14, Vector3(90.0, 0.0, 0.0), true, true)
	b.cyl("paper", Vector3(-0.20, 0.90, 0.447), 0.083, 0.083, 0.014, 14, Vector3(90.0, 0.0, 0.0))
	b.box("red", Vector3(-0.185, 0.916, 0.459), Vector3(0.014, 0.075, 0.008), Vector3(0.0, 0.0, -35.0))
	b.ball("brass", Vector3(-0.20, 0.90, 0.459), Vector3(0.016, 0.016, 0.010), 6, 3)
	# Две паровые трубы от колпака к баку (штуцеры — латунные).
	b.tube("copper", [Vector3(0.10, 1.12, 0.04), Vector3(0.28, 1.14, 0.12), Vector3(0.37, 1.03, 0.24),
		Vector3(0.35, 0.89, 0.30)], 0.032, 7)
	b.ball("brass", Vector3(0.35, 0.88, 0.305), Vector3(0.052, 0.052, 0.052), 8, 4)
	b.tube("copper", [Vector3(-0.10, 1.12, 0.04), Vector3(-0.30, 1.13, 0.10), Vector3(-0.40, 1.01, 0.16),
		Vector3(-0.41, 0.86, 0.15)], 0.028, 7)
	b.ball("brass", Vector3(-0.41, 0.85, 0.15), Vector3(0.048, 0.048, 0.048), 8, 4)
	# Маховик вентиля на правом боку бака (шпиндель, обод, спицы, ступица).
	b.cyl("brass", Vector3(0.525, 0.66, 0.05), 0.034, 0.042, 0.10, 10, Vector3(0.0, 0.0, 90.0))
	b.lathe("brass", Vector3(0.575, 0.66, 0.05), [Vector2(0.115, -0.02), Vector2(0.142, -0.02),
		Vector2(0.142, 0.02), Vector2(0.115, 0.02), Vector2(0.115, -0.02)], 14, Vector3(0.0, 0.0, 90.0), false, false)
	b.box("brass", Vector3(0.575, 0.66, 0.05), Vector3(0.032, 0.238, 0.036))
	b.box("brass", Vector3(0.575, 0.66, 0.05), Vector3(0.032, 0.036, 0.238))
	b.cyl("iron", Vector3(0.58, 0.66, 0.05), 0.048, 0.048, 0.06, 10, Vector3(0.0, 0.0, 90.0))
	b.ball("brass", Vector3(0.615, 0.66, 0.05), Vector3(0.022, 0.022, 0.022), 8, 4)
	# --- Привод мешалки (левый борт, -X): стойка-кронштейн с подкосами и
	# заклёпками, редуктор с двумя шестернями, шкивы с ремнём, вал мешалки с
	# лопастями, рычаг и латунная табличка. x в ±0.64, y до 1.60 сохранены. ---
	for lz: float in [-0.31, 0.05]:
		b.beam("iron", Vector3(-0.50, 0.30, lz), Vector3(-0.55, 1.00, lz), 0.05)
		b.box("iron", Vector3(-0.465, 0.295, lz), Vector3(0.17, 0.05, 0.10))
		for bx: float in [-0.505, -0.425]:
			b.ball("brass", Vector3(bx, 0.325, lz), Vector3(0.016, 0.016, 0.016), 6, 3)
		for ry: float in [0.52, 0.78]:
			var lx := lerpf(-0.50, -0.55, (ry - 0.30) / 0.70) - 0.034
			b.ball("brass", Vector3(lx, ry, lz), Vector3(0.015, 0.015, 0.015), 6, 3)
	b.beam("iron", Vector3(-0.512, 0.48, -0.31), Vector3(-0.535, 0.92, 0.05), 0.028)
	b.beam("iron", Vector3(-0.512, 0.48, 0.05), Vector3(-0.535, 0.92, -0.31), 0.028)
	b.beam("iron", Vector3(-0.53, 0.70, -0.31), Vector3(-0.53, 0.70, 0.05), 0.03)
	for hz: float in [-0.26, 0.0]:
		b.ball("brass", Vector3(-0.548, 0.70, hz), Vector3(0.014, 0.014, 0.014), 6, 3)
	# Подкосы от редуктора к верхнему обручу бака с латунными накладками.
	for side: float in [-1.0, 1.0]:
		var band := Vector3(-0.36, 0.87, side * 0.355)
		b.beam("iron", Vector3(-0.50, 1.00, side * 0.17 - 0.13), band, 0.028)
		b.box("brass", Vector3(-0.345, 0.87, side * 0.35), Vector3(0.075, 0.06, 0.075))
		b.ball("steel", Vector3(-0.345, 0.87, side * 0.40), Vector3(0.016, 0.016, 0.016), 6, 3)
	# Редуктор: чугунный корпус, крышка с фланцами, шестерни на внешней грани.
	b.box("iron", Vector3(-0.545, 1.16, -0.13), Vector3(0.11, 0.34, 0.46))
	b.box("iron", Vector3(-0.545, 1.345, -0.13), Vector3(0.145, 0.026, 0.495))
	b.box("iron", Vector3(-0.545, 0.992, -0.13), Vector3(0.145, 0.026, 0.495))
	for rz: float in [-0.35, 0.09]:
		for rx: float in [-0.605, -0.485]:
			b.ball("brass", Vector3(rx, 1.345, rz), Vector3(0.014, 0.014, 0.014), 6, 3)
	var gear_basis := Basis(Vector3.UP, -PI * 0.5)
	_upgrade_gear(b, "brass", Vector3(-0.616, 1.105, -0.020), 0.098, 0.020, 0.030, 14, gear_basis)
	_upgrade_gear(b, "steel", Vector3(-0.616, 1.230, -0.100), 0.048, 0.016, 0.030, 9, gear_basis)
	b.cyl("iron", Vector3(-0.607, 1.105, -0.020), 0.030, 0.030, 0.022, 10, Vector3(0.0, 0.0, 90.0))
	b.cyl("brass", Vector3(-0.631, 1.105, -0.020), 0.020, 0.020, 0.014, 8, Vector3(0.0, 0.0, 90.0))
	b.cyl("iron", Vector3(-0.607, 1.230, -0.100), 0.022, 0.022, 0.022, 10, Vector3(0.0, 0.0, 90.0))
	b.cyl("brass", Vector3(-0.631, 1.230, -0.100), 0.014, 0.014, 0.014, 8, Vector3(0.0, 0.0, 90.0))
	# Латунная табличка с заклёпками и строками на передней грани редуктора.
	b.box("brass", Vector3(-0.545, 1.235, 0.104), Vector3(0.085, 0.058, 0.010))
	for rx: float in [-0.582, -0.508]:
		for ry: float in [1.212, 1.258]:
			b.ball("steel", Vector3(rx, ry, 0.110), Vector3(0.008, 0.008, 0.008), 5, 2)
	b.box("soot", Vector3(-0.545, 1.243, 0.110), Vector3(0.058, 0.007, 0.004))
	b.box("soot", Vector3(-0.545, 1.229, 0.110), Vector3(0.044, 0.007, 0.004))
	# Рычаг с латунной рукоятью на крышке редуктора.
	b.cyl("brass", Vector3(-0.545, 1.352, 0.058), 0.030, 0.030, 0.058, 10, Vector3(0.0, 0.0, 90.0))
	b.tube("steel", [Vector3(-0.545, 1.355, 0.058), Vector3(-0.545, 1.455, 0.112)], 0.012, 6)
	b.ball("brass", Vector3(-0.545, 1.468, 0.120), Vector3(0.027, 0.027, 0.027), 8, 4)
	# Выходной вал и шкив-маховик с ремнём.
	b.cyl("steel", Vector3(-0.495, 1.395, -0.12), 0.020, 0.020, 0.14, 10)
	b.cyl("brass", Vector3(-0.495, 1.365, -0.12), 0.040, 0.034, 0.036, 12)
	b.lathe("iron", Vector3(-0.495, 1.40, -0.12), [Vector2(0.104, -0.020), Vector2(0.124, -0.016),
		Vector2(0.124, 0.016), Vector2(0.104, 0.020), Vector2(0.104, -0.020)], 18, Vector3.ZERO, false, false)
	for i in 4:
		var sa := TAU * float(i) / 4.0 + 0.4
		b.box("iron", Vector3(-0.495 + cos(sa) * 0.067, 1.40, -0.12 + sin(sa) * 0.067),
			Vector3(0.076, 0.020, 0.026), Vector3(0.0, -rad_to_deg(sa), 0.0))
	b.cyl("brass", Vector3(-0.495, 1.40, -0.12), 0.042, 0.042, 0.062, 12)
	b.ball("brass", Vector3(-0.495, 1.436, -0.12), Vector3(0.022, 0.022, 0.022), 6, 3)
	# Вал мешалки: сальник с болтами на плече бака, подшипник, шкив и лопасти.
	var sx := -0.24
	var sz := 0.02
	b.lathe("brass", Vector3(sx, 0.985, sz), [Vector2(0.080, 0.0), Vector2(0.080, 0.020),
		Vector2(0.056, 0.034), Vector2(0.040, 0.036), Vector2(0.040, 0.085),
		Vector2(0.054, 0.096), Vector2(0.054, 0.108), Vector2(0.032, 0.118)], 12, Vector3.ZERO, true, true)
	for i in 6:
		var ba := TAU * float(i) / 6.0
		b.ball("steel", Vector3(sx + sin(ba) * 0.064, 1.014, sz + cos(ba) * 0.064),
			Vector3(0.012, 0.012, 0.012), 5, 2)
	b.cyl("steel", Vector3(sx, 1.285, sz), 0.019, 0.019, 0.53, 10)
	b.cyl("brass", Vector3(sx, 1.245, sz), 0.034, 0.030, 0.05, 10)
	b.lathe("brass", Vector3(sx, 1.40, sz), [Vector2(0.068, -0.018), Vector2(0.086, -0.014),
		Vector2(0.086, 0.014), Vector2(0.068, 0.018), Vector2(0.068, -0.018)], 16, Vector3.ZERO, false, false)
	b.cyl("brass", Vector3(sx, 1.40, sz), 0.068, 0.068, 0.018, 14)
	b.cyl("brass", Vector3(sx, 1.40, sz), 0.036, 0.036, 0.05, 10)
	for i in 4:
		var fa := TAU * float(i) / 4.0
		b.box("brass", Vector3(sx + cos(fa) * 0.095, 1.50, sz + sin(fa) * 0.095),
			Vector3(0.19, 0.010, 0.058), Vector3(18.0, -rad_to_deg(fa), 0.0))
	b.cyl("brass", Vector3(sx, 1.495, sz), 0.042, 0.038, 0.055, 10)
	b.ball("brass", Vector3(sx, 1.545, sz), Vector3(0.026, 0.022, 0.026), 8, 4)
	_up_belt(b, "leather", Vector2(-0.495, -0.12), 0.126, Vector2(sx, sz), 0.082, 1.40, 0.012)
	# Латунная инструкция с заклёпками на баке под манометром.
	var plate_rot := Vector3(0.0, -28.0, 0.0)
	b.box("brass", Vector3(-0.233, 0.60, 0.438), Vector3(0.16, 0.085, 0.012), plate_rot)
	for px: float in [-0.066, 0.066]:
		for py: float in [-0.030, 0.030]:
			b.ball("steel", Vector3(-0.233, 0.60, 0.438) + Basis.from_euler(plate_rot * (PI / 180.0))
				* Vector3(px, py, 0.010), Vector3(0.008, 0.008, 0.008), 5, 2)
	var plate_n := Basis.from_euler(plate_rot * (PI / 180.0)) * Vector3.BACK
	for line_i in 3:
		b.box("soot", Vector3(-0.233, 0.628 - 0.026 * float(line_i), 0.438)
			+ plate_n * 0.008, Vector3(0.115 - 0.022 * float(line_i), 0.006, 0.004), plate_rot)
	return KvassModels._finish(b, "UpgradeVisual")


## Ремень по внешним касательным двух шкивов в горизонтальной плоскости XZ (y — высота).
func _up_belt(b: KvassModels.Builder, key: String, ca: Vector2, ra: float,
		cb: Vector2, rb: float, y: float, tube_r: float) -> void:
	var d := cb - ca
	var base := atan2(d.y, d.x)
	var alpha := acos(clampf((ra - rb) / d.length(), -0.95, 0.95))
	var pts: Array = []
	var steps := 8
	for i in steps + 1:
		var a := base + alpha + (TAU - 2.0 * alpha) * float(i) / float(steps)
		pts.append(Vector3(ca.x + cos(a) * ra, y, ca.y + sin(a) * ra))
	for i in steps + 1:
		var a := base - alpha + 2.0 * alpha * float(i) / float(steps)
		pts.append(Vector3(cb.x + cos(a) * rb, y, cb.y + sin(a) * rb))
	pts.append(pts[0])
	b.tube(key, pts, tube_r, 5)


## Зубчатое колесо в плоскости XY (ось Z); basis поворачивает его в другую плоскость
## (для оси X — Basis(Vector3.UP, -PI/2)). teeth зубьев, root_r — радиус впадин,
## tooth_h — высота зуба, thick — толщина. Нормали боковых граней — плоские.
func _upgrade_gear(b: KvassModels.Builder, key: String, center: Vector3, root_r: float,
		tooth_h: float, thick: float, teeth: int, basis := Basis.IDENTITY) -> void:
	var ring: Array[Vector3] = []
	var step := TAU / float(teeth)
	var offsets: Array[float] = [-0.30, -0.17, 0.17, 0.30]
	for i in teeth:
		var a := step * float(i)
		for k in 4:
			var rad := root_r + (tooth_h if k == 1 or k == 2 else 0.0)
			var ang := a + offsets[k] * step
			ring.append(Vector3(cos(ang) * rad, sin(ang) * rad, 0.0))
	var front := Vector3(0.0, 0.0, thick * 0.5)
	var back := Vector3(0.0, 0.0, -thick * 0.5)
	var n := ring.size()
	for i in n:
		var p: Vector3 = ring[i]
		var q: Vector3 = ring[(i + 1) % n]
		var edge := (q - p).normalized()
		var side_n := Vector3(edge.y, -edge.x, 0.0)
		b.quad(key, center + basis * (p + back), center + basis * (q + back),
			center + basis * (q + front), center + basis * (p + front), basis * side_n)
		b.tri(key, center + basis * front, center + basis * (p + front), center + basis * (q + front),
			basis * Vector3.BACK, basis * Vector3.BACK, basis * Vector3.BACK)
		b.tri(key, center + basis * back, center + basis * (p + back), center + basis * (q + back),
			basis * Vector3.FORWARD, basis * Vector3.FORWARD, basis * Vector3.FORWARD)
