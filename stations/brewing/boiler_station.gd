class_name BoilerStation
extends StationInteractable
## Котёл для сусла (этап 3). 1 rye_rusks + 1 water_bucket -> 1 wort_bucket.
##
## Вода приходит из рук (тяжёлое ведро) или из инвентаря — станок не заставляет
## бегать за ведром повторно. Мини-игра «Варка» (ui/minigames/brewing_minigame.gd):
## огонь и мешалка, пена не должна убежать; итог — ok / weak.
## Числовое качество помешивания (0..1) сохраняется в партию ключом
## WorldState.batch_quality["boil_quality"] — так же, как «smoke» у бочки;
## "boil" остаётся строкой для расчёта цены (см. ShopUi.quality_factor).
##
## Шаг охлаждения (Фаза 2): после варки сусло ~90 °C, и лить его в бочку нельзя —
## закваска «сварится». Температура партии живёт в WorldState.batch_quality
## ["wort_temp"] и снижается САМА по игровому времени: 18 реальных минут = 24
## игровых часа (valley.DAY_LENGTH_SECONDS), то есть 45 реальных секунд на час.
## [E] на котле размешивает сусло (или обдаёт холодной водой) — минус 8 °C за
## взмах, чтобы игрок не ждал впустую. Сон (advance_day) остужает партию сразу.
##
## Фаза 2.2: скрафченная «Мешалка сусла» (machine_id = auto_stirrer) крутит
## лопасти сама, и естественное остывание идёт втрое быстрее — [E] не нужен,
## но и не запрещён: рука по-прежнему даёт свои −8 °C за взмах.

const BrewingScript := preload("res://ui/minigames/brewing_minigame.gd")
const CoolingScript := preload("res://ui/minigames/cooling_minigame.gd")

const RUSKS := "rye_rusks"
const WATER := "water_bucket"
const WORT := "wort_bucket"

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

## Фаза 2.2: автоматизация охлаждения. Мешалка — станок с верстака.
const AUTO_STIRRER := "auto_stirrer"
## Во сколько раз мешалка ускоряет естественное остывание партии.
const STIRRER_COOLING_SPEEDUP := 3.0


func _ready() -> void:
	super._ready()
	# Готовая модель медного котла на очаге (основание на y = 0).
	add_child(KvassModels.build_boiler())
	# Пар над варевом: 10 частиц, unshaded — для HD 8670M это бесплатно.
	var steam := AmbientFx.steam(10)
	steam.position = Vector3(0.0, 0.92, 0.0)
	add_child(steam)
	# Ночь/сон остужают партию мгновенно: ждать 2 игровых часа у котла ночью глупо.
	if not EventBus.day_changed.is_connected(_on_day_changed):
		EventBus.day_changed.connect(_on_day_changed)


func _exit_tree() -> void:
	if EventBus.day_changed.is_connected(_on_day_changed):
		EventBus.day_changed.disconnect(_on_day_changed)


func _process(delta: float) -> void:
	tick_cooling(delta)


func get_prompt(player: Node) -> String:
	var temp := wort_temp()
	if temp > PITCH_MAX_TEMP:
		if has_auto_stirrer():
			return "[E] Мешалка сама остужает сусло: %.0f °C (в бочку — 22–28 °C)" % temp
		return "[E] Размешать сусло: %.0f °C (в бочку — 22–28 °C)" % temp
	if temp > AMBIENT_TEMP + 0.5:
		return "Сусло остыло: %.0f °C — можно переливать в бочку" % temp
	if WorldState.get_item_count(RUSKS) < 1:
		return "[E] Нужны сухари"
	if not has_input(player, WATER):
		return "[E] Нужно ведро воды"
	return super.get_prompt(player)


## Пока сусло горячее, [E] — это охлаждение (мини-игра «Охлаждение»).
func _build_minigame(player: Node) -> MinigameBase:
	if wort_temp() > PITCH_MAX_TEMP:
		return CoolingScript.new()
	if WorldState.get_item_count(RUSKS) < 1:
		EventBus.notification.emit("Сначала нужны сухари")
		return null
	if not has_input(player, WATER):
		EventBus.notification.emit("Нужно ведро воды из колодца или ручья")
		return null
	return BrewingScript.new()


func _make_context(player: Node) -> Dictionary:
	var ctx := super._make_context(player)
	if is_wort_hot():
		ctx["title"] = "Охлаждение сусла"
		ctx["hint"] = "Поймай коридор 22–28 °C и удержи его секунду. Размешивай, пока термометр не упадёт."
	else:
		ctx["title"] = "Кипячение сусла"
		ctx["hint"] = "Держи огонь и температуру 88–96 °C, мешай, чтобы пена не убежала."
	return ctx


func _apply_minigame_result(result: Dictionary) -> void:
	if String(result.get("kind", "")) == "cool":
		_finish_cooling(result)
		return
	boil(String(result.get("value", "ok")), float(result.get("quality", 1.0)))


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


func boil(quality: String = "ok", quality_score: float = 1.0) -> bool:
	if wort_temp() > PITCH_MAX_TEMP:
		EventBus.notification.emit("Прошлая партия ещё горячая — сначала остудите")
		return false
	if WorldState.get_item_count(RUSKS) < 1:
		EventBus.notification.emit("Сначала нужны сухари")
		return false
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not has_input(player, WATER):
		EventBus.notification.emit("Нужно ведро воды из колодца или ручья")
		return false
	if not consume_item(RUSKS, 1):
		return false
	# Вода может быть в руках или в инвентаре — забираем откуда есть.
	if not take_input(player, WATER):
		return false

	WorldState.batch_quality["boil"] = quality
	# Числовое качество помешивания (0..1) — по образцу barrel_station «smoke».
	WorldState.batch_quality["boil_quality"] = clampf(quality_score, 0.0, 1.0)
	# Свежее сусло горячее: в бочку его пустят только после охлаждения.
	_set_wort_temp(HOT_TEMP)
	WorldState.apply_intent({
		"action": "set_station",
		"station_id": station_id,
		"data": {"state": "done", "payload": {"boil": quality, "wort_temp": HOT_TEMP}},
	})
	if player != null:
		give_output(player, WORT)
	else:
		WorldState.apply_intent({"action": "add_item", "item_id": WORT, "qty": 1})
	if quality == "spilled":
		EventBus.notification.emit("Сусло убежало, но часть спасена — остудите до 22–28 °C")
	elif has_auto_stirrer():
		EventBus.notification.emit("Сусло готово: %.0f °C — мешалка остудит его сама" % wort_temp())
	else:
		EventBus.notification.emit("Сусло готово: %.0f °C — остудите до 22–28 °C" % wort_temp())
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
## С мешалкой (auto_stirrer) партия остывает в STIRRER_COOLING_SPEEDUP раз быстрее.
func tick_cooling(real_seconds: float) -> void:
	var temp := wort_temp()
	if temp <= AMBIENT_TEMP or real_seconds <= 0.0:
		return
	var drop := COOL_DEG_PER_GAME_HOUR * real_seconds / REAL_SECONDS_PER_GAME_HOUR
	if has_auto_stirrer():
		drop *= STIRRER_COOLING_SPEEDUP
	_set_wort_temp(temp - drop)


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
