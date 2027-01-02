extends SceneTree
## Headless-тесты сюжета: вехи, пороги долга, письма и две концовки.
## Запуск:
##   godot --headless --path <project> --script res://tests/test_story.gd
##
## Проверяет и чистую логику Story, и живой путь через valley.tscn:
## [R] у Степана -> окно платежа -> долг 0 -> финальный экран HUD -> freeplay.
## Автолоады ищутся через /root (как в остальных тестах режима --script).

const VALLEY_PATH := "res://world/valley/valley.tscn"
const CITY_GATE_PATH := "res://world/landmarks/city_gate.gd"
const ItemAccessScript := preload("res://core/item_access.gd")

var _world: Node
var _bus: Node
var _story: Node

var _failures := 0
var _checks := 0
var _valley: Node = null


func _init() -> void:
	await process_frame

	print("=== Empire of Kvass :: story tests ===")
	_world = root.get_node_or_null("WorldState")
	_bus = root.get_node_or_null("EventBus")
	_story = root.get_node_or_null("Story")
	if _world == null or _bus == null or _story == null:
		printerr("RESULT: FAIL (автолоады WorldState/EventBus/Story не найдены)")
		quit(1)
		return

	_test_milestones()
	await _test_debt_and_endings()
	_test_act1()
	_test_city_gate()
	_test_city_intro()
	_test_city_road_corridor()
	_test_sawmill_gate()
	_test_sawmill_intro()
	_test_sawmill_road_corridor()
	_test_acts_2_to_5()
	_test_goals_and_guide()
	await _test_act1_intro()
	await _test_valley_flow()
	await _test_acts_3_to_5_gameplay()
	await _test_city_shop_and_save()

	print("\n--- итог: %d проверок, %d падений ---" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: PASS")
		quit(0)
	else:
		printerr("RESULT: FAIL")
		quit(1)


# ---------------------------------------------------------------------------
# Вехи
# ---------------------------------------------------------------------------

func _test_milestones() -> void:
	print("\n[Вехи]")
	_world.reset_new_game()

	_check(String(_story.get_quest_text("talk_stepan_intro")).contains("Степан"),
		"стартовая цель говорит про Степана")
	_check(String(_story.get_quest_text("grow_rye")).contains("рожь"),
		"цель grow_rye говорит про рожь")

	_story.set_step("grow_rye")
	_check_eq(String(_world.quest_step), "grow_rye", "set_step переводит квест на grow_rye")

	_story.goal_after_reward()
	_check_eq(String(_world.quest_step), "first_machine",
		"после награды без станков цель — первый станок")

	_world.apply_intent({"action": "craft_machine", "machine_id": "label_stamp"})
	_check_eq(String(_world.quest_step), "automate",
		"первый не-автоматизационный станок ведёт к автоматике")

	_world.apply_intent({"action": "craft_machine", "machine_id": "auto_stirrer"})
	_check_eq(String(_world.quest_step), "pay_debt",
		"собранная автоматика ведёт к погашению долга")
	_check(String(_story.get_quest_text("pay_debt")).contains("осталось"),
		"текст цели долга показывает остаток")


# ---------------------------------------------------------------------------
# Акт I
# ---------------------------------------------------------------------------

func _test_act1() -> void:
	print("\n[Акт I]")
	_world.reset_new_game()
	_check_eq(String(_story.get_act_label()), "Акт I — Первый ковш", "новая игра — Акт I")
	_story.check_act1_finale()
	_check(not bool(_world.quest_flags.get("notebook_found", false)), "без условий тетради нет")
	_check(not bool(_world.quest_flags.get("stepan_sent_for_page", false)),
		"без условий Степан не шлёт за страницей")

	# Порядок: страница тетради не появляется и не подбирается до stepan_sent_for_page.
	var page: Node = load("res://world/landmarks/notebook_page.gd").new()
	root.add_child(page)
	_check(not bool(page.get("visible")), "до stepan_sent_for_page страницы на камне нет")
	_check(String(page.call("get_prompt", null)).is_empty(),
		"до stepan_sent_for_page подсказки «Взять страницу» нет")
	page.call("interact", null)
	_check(not bool(_world.quest_flags.get("notebook_found", false)),
		"до stepan_sent_for_page страница не подбирается")
	page.free()

	_world.apply_intent({"action": "add_money", "amount": 10_000})
	_story.pay_debt(10_000)
	_check(not bool(_world.quest_flags.get("notebook_found", false)),
		"платёж 10 000 ₽ сам тетрадь не находит")
	_check(bool(_world.quest_flags.get("stepan_sent_for_page", false)),
		"платёж 10 000 ₽ отправляет игрока за страницей")

	# Страница тетради лежит в мире: только её подбор ставит notebook_found.
	page = load("res://world/landmarks/notebook_page.gd").new()
	root.add_child(page)
	_check(bool(page.get("visible")), "после stepan_sent_for_page страница видна")
	_check(String(page.call("get_prompt", null)).contains("страницу"),
		"после stepan_sent_for_page есть подсказка «Взять страницу»")
	page.call("interact", null)
	_check(bool(_world.quest_flags.get("notebook_found", false)),
		"подбор 3D-страницы ставит notebook_found")
	_check(not bool(page.get("visible")), "подобранная страница исчезает с камня")
	page.free()

	# notebook_found не открывает Акт I раньше первой продажи и награды Степана.
	_world.reset_new_game()
	_world.quest_flags["stepan_intro_done"] = true
	_world.quest_flags["notebook_found"] = true
	var stepan: Node = load("res://entities/npc/stepan_npc.gd").new()
	root.add_child(stepan)
	stepan.call("interact", null)
	_check(not bool(_world.quest_flags.get("act1_done", false)),
		"notebook_found без первой продажи и награды Акт I не открывает")
	stepan.call("_on_dialog_finished")
	stepan.free()
	_world.reset_new_game()

	# Один заказ без первой продажи Акт I больше не открывает.
	_world.quest_flags["contracts_completed"] = 1
	_world.apply_intent({"action": "craft_machine", "machine_id": "label_stamp"})
	_story.refresh()
	_check(not bool(_world.quest_flags.get("stepan_sent_for_page", false)),
		"заказ и станок без первой продажи не шлют за страницей")
	# Первая партия Степану + собранный станок — отправляют за страницей.
	_world.quest_flags["first_sale_done"] = true
	_world.apply_intent({"action": "craft_machine", "machine_id": "handcart"})
	_check(not bool(_world.quest_flags.get("notebook_found", false)),
		"первая партия и станок не подменяют поиск страницы")
	_check(bool(_world.quest_flags.get("stepan_sent_for_page", false)),
		"первая партия и станок отправляют за страницей")

	# Награда Степана за первую партию тоже открывает страницу (без 10 000 ₽).
	_world.reset_new_game()
	_world.quest_flags["first_sale_done"] = true
	_world.quest_flags["stepan_reward_paid"] = true
	_story.refresh()
	page = load("res://world/landmarks/notebook_page.gd").new()
	root.add_child(page)
	_check(bool(page.get("visible")), "после награды Степана страница тетради видна")
	page.free()

	# Разговор со Степаном после награды и найденной страницы закрывает Акт I.
	_world.quest_flags["stepan_intro_done"] = true
	_world.quest_flags["notebook_found"] = true
	stepan = load("res://entities/npc/stepan_npc.gd").new()
	root.add_child(stepan)
	# Гейтованный чертёж (BlueprintPickup) всплывает по state_changed, а не
	# только при загрузке сейва: Акт I обязан прислать этот сигнал.
	var changed: Array = []
	var catcher := func(topic: String) -> void: changed.append(topic)
	_bus.state_changed.connect(catcher)
	stepan.call("interact", null)
	_bus.state_changed.disconnect(catcher)
	_check(bool(_world.quest_flags.get("act1_done", false)), "разговор со Степаном завершает Акт I")
	_check(changed.has("act1_done"),
		"разговор со Степаном шлёт state_changed(act1_done) — чертёж разливочного станка всплывает")
	_check_eq(String(_story.get_act_label()), "Акт II — Ремесло и корни", "после тетради — Акт II")
	stepan.call("_on_dialog_finished")
	stepan.free()
	_world.reset_new_game()


## Ворота города: без act1_done коллизия стены включена, с флагом — выключена
## (в том числе при загрузке с уже стоящим флагом). Без сцены, на классе ворот.
func _test_city_gate() -> void:
	print("\n[Ворота города]")
	_world.reset_new_game()
	var gate_script: Script = load(CITY_GATE_PATH)
	_check(gate_script != null, "скрипт ворот города загружается")
	if gate_script == null:
		return

	var gate: Node = gate_script.new()
	var shape := CollisionShape3D.new()
	var shapes: Array[CollisionShape3D] = [shape]
	gate.set("wall_shapes", shapes)
	var backdrop := MeshInstance3D.new()
	gate.set("backdrop", backdrop)

	var opened := bool(gate.call("apply", {}))
	_check(not opened, "без act1_done проём закрыт")
	_check(not shape.disabled, "без act1_done коллизия стены включена")
	_check(backdrop.visible, "без act1_done задник портала виден")

	opened = bool(gate.call("apply", {"act1_done": true}))
	_check(opened, "с act1_done проём открыт")
	_check(shape.disabled, "с act1_done коллизия стены выключена")
	_check(not backdrop.visible, "с act1_done задник портала скрыт")
	gate.free()
	backdrop.free()

	# Загрузка с уже стоящим флагом: refresh() в _ready сразу открывает проём.
	_world.quest_flags["act1_done"] = true
	var loaded: Node = gate_script.new()
	var loaded_shape := CollisionShape3D.new()
	var loaded_shapes: Array[CollisionShape3D] = [loaded_shape]
	loaded.set("wall_shapes", loaded_shapes)
	loaded.call("refresh")
	_check(loaded_shape.disabled, "загрузка с act1_done: коллизия стены выключена")
	loaded.free()
	loaded_shape.free()
	shape.free()
	_world.reset_new_game()


## Кат-сцена «Дорога в город»: один раз после Акта I; в headless play()
## завершается сразу и ставит city_intro_done. Без сцены, на скрипте.
func _test_city_intro() -> void:
	print("\n[Кат-сцена города]")
	_world.reset_new_game()
	var intro_script: Script = load("res://world/city/city_intro.gd")
	_check(intro_script != null, "скрипт кат-сцены города загружается")
	if intro_script == null:
		return

	_check(not bool(intro_script.call("should_play")), "без act1_done сцена не играет")
	_world.quest_flags["act1_done"] = true
	_check(bool(intro_script.call("should_play")), "act1_done без city_intro_done — сцена играет")

	var total := 0.0
	var shots: Array = intro_script.call("_shots")
	for shot in shots:
		total += float((shot as Dictionary).get("duration", 0.0))
	_check(shots.size() >= 2 and total >= 8.0 and total <= 12.0,
		"длительность сцены 8–12 с (шотов %d, %.1f с)" % [shots.size(), total])

	var done: Array[bool] = [false]
	var camera := Camera3D.new()
	root.add_child(camera)
	intro_script.call("play", camera, func() -> void: done[0] = true)
	_check(done[0], "headless: play() сразу вызывает on_done")
	_check(bool(_world.quest_flags.get("city_intro_done", false)),
		"после play() стоит city_intro_done")
	_check(not bool(intro_script.call("should_play")), "после city_intro_done сцена не повторяется")
	if is_instance_valid(camera) and not camera.is_queued_for_deletion():
		camera.free()
	_world.reset_new_game()


## Дорога к городу: рельеф в коридоре за восточным порталом срезан до нуля,
## полотно остаётся на 0.008 — иначе рельеф и полотно копланарны и мерцают.
func _test_city_road_corridor() -> void:
	print("\n[Дорога к городу]")
	var builder_script: GDScript = load("res://world/valley/valley_builder.gd")
	var deck := float(builder_script.ROAD_SURFACE_Y)
	_check(is_equal_approx(deck, 0.008), "полотно дороги на 0.008")
	var builder: Node = builder_script.new()
	for x in [75.0, 90.0, 105.0, 118.0]:
		var h := float(builder.call("terrain_height", x, 59.0))
		_check(absf(h - 0.0) <= 0.05,
			"коридор дороги x=%.0f: рельеф h=%.3f ≈ 0.0" % [x, h])
		_check(deck - h >= 0.005,
			"коридор дороги x=%.0f: полотно %.3f выше рельефа %.3f не меньше чем на 0.005" % [x, deck, h])
	builder.free()


## Ворота лесопилки: западный портал закрыт до 50 000 ₽ (act2_done), затем
## коллизии стены, задник и каменный завал скрываются.
func _test_sawmill_gate() -> void:
	print("\n[Ворота лесопилки]")
	_world.reset_new_game()
	var gate_script: Script = load("res://world/landmarks/sawmill_gate.gd")
	_check(gate_script != null, "скрипт ворот лесопилки загружается")
	if gate_script == null:
		return
	var gate: Node = gate_script.new()
	var shape := CollisionShape3D.new()
	var shapes: Array[CollisionShape3D] = [shape]
	gate.set("wall_shapes", shapes)
	var backdrop := MeshInstance3D.new()
	gate.set("backdrop", backdrop)
	var rockfall := Node3D.new()
	gate.set("rockfall", rockfall)

	_world.quest_flags["act1_done"] = true
	_check(not bool(gate.call("apply", _world.quest_flags)),
		"после Акта I, но без 50 000 ₽, проём лесопилки закрыт")
	_check(not shape.disabled, "без act2_done коллизия стены включена")
	_check(backdrop.visible and rockfall.visible, "без act2_done задник и завал видны")

	_world.quest_flags["act2_done"] = true
	_check(bool(gate.call("apply", _world.quest_flags)), "с act2_done проём лесопилки открыт")
	_check(shape.disabled, "с act2_done коллизия стены выключена")
	_check(not backdrop.visible and not rockfall.visible, "с act2_done задник и завал скрыты")
	gate.free()
	backdrop.free()
	rockfall.free()
	_world.reset_new_game()


## Кат-сцена «Открытие лесопилки»: один раз после act2_done; в headless play()
## завершается сразу и ставит sawmill_intro_done.
func _test_sawmill_intro() -> void:
	print("\n[Кат-сцена лесопилки]")
	_world.reset_new_game()
	var intro_script: Script = load("res://world/sawmill/sawmill_intro.gd")
	_check(intro_script != null, "скрипт кат-сцены лесопилки загружается")
	if intro_script == null:
		return
	_check(not bool(intro_script.call("should_play")), "без act2_done сцена не играет")
	_world.quest_flags["act2_done"] = true
	_check(bool(intro_script.call("should_play")), "act2_done без sawmill_intro_done — сцена играет")
	var total := 0.0
	var shots: Array = intro_script.call("_shots")
	for shot in shots:
		total += float((shot as Dictionary).get("duration", 0.0))
	_check(shots.size() >= 2 and total >= 8.0 and total <= 12.0,
		"длительность сцены 8–12 с (шотов %d, %.1f с)" % [shots.size(), total])
	var done: Array[bool] = [false]
	var camera := Camera3D.new()
	root.add_child(camera)
	intro_script.call("play", camera, func() -> void: done[0] = true)
	_check(done[0], "headless: play() сразу вызывает on_done")
	_check(bool(_world.quest_flags.get("sawmill_intro_done", false)),
		"после play() стоит sawmill_intro_done")
	_check(not bool(intro_script.call("should_play")), "после sawmill_intro_done сцена не повторяется")
	if is_instance_valid(camera) and not camera.is_queued_for_deletion():
		camera.free()
	_world.reset_new_game()


## Дорога к лесопилке: рельеф в западном коридоре за порталом x -70 срезан до
## нуля, полотно дороги остаётся выше рельефа.
func _test_sawmill_road_corridor() -> void:
	print("\n[Дорога к лесопилке]")
	var builder_script: GDScript = load("res://world/valley/valley_builder.gd")
	var deck := float(builder_script.ROAD_SURFACE_Y)
	var builder: Node = builder_script.new()
	for x in [-75.0, -90.0, -105.0, -118.0]:
		var h := float(builder.call("terrain_height", x, 59.0))
		_check(absf(h - 0.0) <= 0.05,
			"западный коридор x=%.0f: рельеф h=%.3f ≈ 0.0" % [x, h])
		_check(deck - h >= 0.005,
			"западный коридор x=%.0f: полотно %.3f выше рельефа %.3f" % [x, deck, h])
	builder.free()


## Акт I: письмо 10 000 ₽ приходит один раз; первый [E] у Нины даёт вводную.
func _test_act1_intro() -> void:
	print("\n[Акт I: письмо и знакомство]")
	_world.reset_new_game()

	# `notification` совпадает с Object.notification(): берём сигнал явным Signal.
	var notification_signal := Signal(_bus, "notification")
	var notes: Array[String] = []
	var on_note := func(text: String) -> void: notes.append(text)
	notification_signal.connect(on_note)

	_world.apply_intent({"action": "add_money", "amount": 15_000})
	_story.pay_debt(10_000)
	_check(bool(_world.quest_flags.get("act1_letter_10k_shown", false)),
		"платёж 10 000 ₽ отмечает письмо Акта I")
	_story.pay_debt(5_000)
	_story.refresh()
	var letters := 0
	for note in notes:
		if String(note).contains("Первый платёж дошёл"):
			letters += 1
	_check_eq(letters, 1, "письмо 10 000 ₽ не дублируется при дальнейших платежах и refresh()")
	notification_signal.disconnect(on_note)

	# Первый [E] у Нины: вводная реплика и флаг знакомства; повторный — обычные реплики.
	var nina: Node = load("res://entities/npc/ambient_npc.gd").new()
	nina.name = "TestNina"
	nina.speaker = "Баба Нина"
	nina.set("lines", ["обычная реплика"] as Array[String])
	nina.set("intro_lines", ["вводная реплика"] as Array[String])
	nina.met_flag = "nina_met"
	root.add_child(nina)

	nina.call("interact", null)
	var first: Node = root.get_node_or_null("TestNinaDialog")
	var first_lines: Array = (first.get("context") as Dictionary).get("lines", []) if first != null else []
	_check(not first_lines.is_empty() and String(first_lines[0]) == "вводная реплика",
		"первый [E] у Нины открывает вводную реплику")
	_check(bool(_world.quest_flags.get("nina_met", false)), "первый [E] ставит флаг nina_met")

	nina.call("_on_dialog_finished")
	await process_frame
	nina.call("interact", null)
	var again: Node = root.get_node_or_null("TestNinaDialog")
	var again_lines: Array = (again.get("context") as Dictionary).get("lines", []) if again != null else []
	_check(not again_lines.is_empty() and String(again_lines[0]) == "обычная реплика",
		"повторный [E] у Нины — обычные реплики")

	nina.call("_on_dialog_finished")
	await process_frame
	nina.free()
	_world.reset_new_game()


# ---------------------------------------------------------------------------
# Долг, письма, концовки
# ---------------------------------------------------------------------------

func _test_debt_and_endings() -> void:
	print("\n[Долг и финал]")
	_world.reset_new_game()

	var endings_seen: Array[String] = []
	var on_ending := func() -> void: endings_seen.append("ending")
	_bus.ending_ready.connect(on_ending)

	_world.apply_intent({"action": "add_money", "amount": 1_000_000})
	_story.pay_debt(10_000)
	_check(bool(_world.quest_flags.get("debt_stage_10k", false)),
		"платёж 10 000 ₽ отмечает первый порог")
	var first_letter: Array = _story.get_letter_lines()
	_check(not first_letter.is_empty() and String(first_letter[0]).contains("Кредитор"),
		"письмо кредитора доступно")

	_story.pay_debt(40_000)
	_check(bool(_world.quest_flags.get("debt_stage_50k", false)),
		"суммарно 50 000 ₽ отмечает второй порог")
	_story.pay_debt(150_000)
	_check(bool(_world.quest_flags.get("debt_stage_200k", false)),
		"суммарно 200 000 ₽ отмечает третий порог")
	_story.pay_debt(300_000)
	_check(bool(_world.quest_flags.get("debt_stage_500k", false)),
		"суммарно 500 000 ₽ отмечает четвёртый порог")
	_check_eq(int(_world.debt), 500_000, "после платежей осталось 500 000 ₽")

	# Финал открывается только после закрытия Акта V: долг 0 + лавка + кредитор.
	_world.quest_flags["act1_done"] = true
	_world.quest_flags["act2_done"] = true
	_world.quest_flags["act3_done"] = true
	_world.quest_flags["act4_done"] = true
	_story.pay_debt(0)
	_check_eq(int(_world.debt), 0, "последний платёж закрывает долг")
	_check(bool(_world.quest_flags.get("debt_stage_1m", false)), "порог 1 000 000 ₽ отмечен")
	_check(not bool(_world.quest_flags.get("act5_done", false)),
		"долг 0 без своей лавки и кредитора Акт V не закрывает")
	_check(not bool(_story.is_ending_ready()), "долг 0 без Акта V финал не открывает")
	_check(String(_world.quest_step) != "ending_choice", "веха финала ещё не поставлена")
	_world.quest_flags["roadside_shop_open"] = true
	_bus.emit_signal("state_changed", "roadside_shop_open")
	_check(not bool(_story.is_ending_ready()), "лавка без визита кредитора финал не открывает")
	_world.quest_flags["creditor_visit_done"] = true
	_bus.emit_signal("state_changed", "creditor_visit_done")
	_check(bool(_world.quest_flags.get("act5_done", false)),
		"долг 0 + своя лавка + кредитор закрывают Акт V")
	_check(bool(_story.is_ending_ready()), "Акт V закрыт — финал ждёт выбора")
	_check_eq(String(_world.quest_step), "ending_choice", "веха финала ending_choice")
	_check_eq(endings_seen.size(), 1, "сигнал ending_ready пришёл ровно один раз")

	# Повторные изменения денег не должны плодить новые сигналы финала.
	_world.apply_intent({"action": "add_money", "amount": 5})
	_check_eq(endings_seen.size(), 1, "повторный money_changed не дублирует финал")

	# Свободная игра: записываем концовку, хозяйство не трогаем.
	_world.apply_intent({"action": "add_item", "item_id": "rye_grain", "qty": 7})
	var grains := int(_world.get_item_count("rye_grain"))
	_check(bool(_story.enter_freeplay("celebrity")), "enter_freeplay(celebrity) принят")
	_check_eq(String(_world.ending_flag), "celebrity", "ending_flag = celebrity")
	_check_eq(String(_world.quest_step), "freeplay", "веха freeplay")
	_check(bool(_world.is_freeplay()), "WorldState.is_freeplay() == true")
	_check_eq(int(_world.get_item_count("rye_grain")), grains,
		"freeplay сохраняет хозяйство (предметы)")
	_check(not bool(_story.is_ending_ready()), "после выбора финал больше не предлагается")

	# Новая история — полный сброс.
	_story.start_new_game()
	_check_eq(int(_world.debt), 1_000_000, "новая история: долг снова 1 000 000 ₽")
	_check_eq(String(_world.ending_flag), "", "новая история: концовка сброшена")
	_check_eq(String(_world.quest_step), "talk_stepan_intro", "новая история: День 1 и Степан")
	_check(not bool(_world.is_freeplay()), "новая история: freeplay выключен")

	_bus.ending_ready.disconnect(on_ending)

	# Экран финала отдельно: выбор -> эпилог -> свободная игра.
	_world.apply_intent({"action": "add_money", "amount": 1_000_000})
	_story.pay_debt(0)
	var ui: Control = load("res://ui/ending_ui.gd").new()
	root.add_child(ui)
	ui.call("open")
	_check(bool(ui.call("is_open")), "EndingUi открывается")
	ui.call("choose", "creditor")
	var epilogue: Dictionary = _story.get_ending("creditor")
	_check(not (epilogue.get("lines", []) as Array).is_empty(), "у концовки creditor есть эпилог")
	ui.call("continue_freeplay")
	await process_frame
	_check_eq(String(_world.ending_flag), "creditor", "экран финала записал creditor")
	_check(bool(_world.is_freeplay()), "экран финала включил свободную игру")
	_world.reset_new_game()


# ---------------------------------------------------------------------------
# Живой путь через долину: ящик, [R] у Степана, финал в HUD
# ---------------------------------------------------------------------------

func _test_valley_flow() -> void:
	print("\n[Долина: ящик, платёж, финал]")
	var packed: PackedScene = load(VALLEY_PATH)
	if packed == null:
		_check(false, "valley.tscn загружается")
		return
	var valley: Node = packed.instantiate()
	root.add_child(valley)
	await process_frame
	await process_frame

	var player: Node = valley.get_node_or_null("Player")
	var layer: Node = valley.get_node_or_null("MinigameLayer")
	var hud: Node = valley.get_node_or_null("HUD")
	_check(player != null and layer != null and hud != null, "долина: игрок, слой мини-игр и HUD")

	# Зоны видимости рендера: в городе скрыты долина и лесопилка (гора — фон,
	# пикап ездит с игроком), в долине всё возвращается; коллайдеры не трогаем.
	_check(int(valley.call("_zone_for_x", 0.0)) == 0 and int(valley.call("_zone_for_x", 120.0)) == 1 \
			and int(valley.call("_zone_for_x", -150.0)) == 2, "зоны рендера: долина / город / лесопилка")
	if player != null and player is Node3D:
		(player as Node3D).global_position = Vector3(200.0, 0.0, 59.0)
		valley.call("_update_zone_culling")
		var city_node := valley.get_node_or_null("City") as Node3D
		var sawmill_node := valley.get_node_or_null("Sawmill") as Node3D
		var ground_node := valley.get_node_or_null("ValleyBuilder/Ground") as Node3D
		var mountain := valley.get_node_or_null("ValleyBuilder/MountainRing") as Node3D
		var oven := valley.get_node_or_null("Stations/OvenStation") as Node3D
		var truck := valley.get_node_or_null("Stations/PickupTruck") as Node3D
		_check(city_node != null and city_node.visible, "в городе город виден")
		_check(sawmill_node != null and not sawmill_node.visible, "в городе лесопилка скрыта")
		_check(ground_node != null and not ground_node.visible, "в городе земля и постройки долины скрыты")
		_check(mountain != null and mountain.visible, "гора остаётся фоном в городе")
		_check(oven != null and not oven.visible, "в городе печь долины скрыта")
		_check(truck != null and not truck.has_meta("zone_vis"),
			"пикап не прячется зоной (своё visible у него по ключам/топливу)")
		(player as Node3D).global_position = Vector3(0.0, 0.0, 8.4)
		valley.call("_update_zone_culling")
		_check(ground_node != null and ground_node.visible, "в долине земля и постройки снова видны")
		_check(oven != null and oven.visible, "в долине печь снова видна")
		_check(city_node != null and not city_node.visible, "в долине город скрыт")
		_check(mountain != null and mountain.visible, "гора видна и в долине")

	var stepan: Node = valley.get_node_or_null("Stations/Stepan")
	var mailbox: Node = valley.get_node_or_null("Stations/Mailbox")
	_check(stepan != null, "Степан на месте")
	_check(mailbox != null, "почтовый ящик получил интерактивную зону")
	if mailbox != null:
		_check(String(mailbox.call("get_prompt", player)).contains("Почтовый"),
			"ящик даёт [E]-подсказку")
		mailbox.call("interact", player)
		await process_frame
		var letter := layer.get_node_or_null("MailboxDialog")
		_check(letter != null, "ящик открывает письмо кредитора")
		if letter != null:
			letter.call("cancel")
			await process_frame

	# [R] у Степана открывает окно платежа и реально уменьшает долг.
	_world.reset_new_game()
	_world.apply_intent({"action": "add_money", "amount": 5_000})
	_check(String(stepan.call("get_alt_prompt", player)).contains("платёж"),
		"у Степана есть [R] «внести платёж»")
	stepan.call("alt_interact", player)
	await process_frame
	var debt_ui: Node = layer.get_node_or_null("StepanDebtUi")
	_check(debt_ui != null, "Степан открывает окно платежа")
	if debt_ui != null:
		debt_ui.call("pay", 1_000)
		_check_eq(int(_world.debt), 999_000, "платёж у Степана уменьшил долг на 1 000 ₽")
		debt_ui.call("cancel")
		await process_frame

	# Долг 0 без условий Акта V финальный экран HUD не открывает.
	_world.reset_new_game()
	_world.apply_intent({"action": "add_money", "amount": 1_000_000})
	stepan.call("alt_interact", player)
	await process_frame
	debt_ui = layer.get_node_or_null("StepanDebtUi")
	_check(debt_ui != null, "окно платежа открыто (долг без Акта V)")
	if debt_ui != null:
		debt_ui.call("pay", 0)
	await process_frame
	await process_frame
	await process_frame
	_check(hud.get_node_or_null("Root/EndingUi") == null,
		"долг 0 без своей лавки и кредитора финал в HUD не открывает")

	# Финальный платеж при закрытых условиях Акта V: HUD сам показывает экран.
	# Флаги ставим без сигналов (сцена уже была бы в Акте V), деньги — прямо,
	# чтобы state_changed до платежа не запустил этапные кат-сцены.
	_world.reset_new_game()
	_world.quest_flags["act1_done"] = true
	_world.quest_flags["act2_done"] = true
	_world.quest_flags["act3_done"] = true
	_world.quest_flags["act4_done"] = true
	_world.quest_flags["roadside_shop_open"] = true
	_world.quest_flags["creditor_visit_done"] = true
	_world.money = 1_000_000
	stepan.call("alt_interact", player)
	await process_frame
	debt_ui = layer.get_node_or_null("StepanDebtUi")
	_check(debt_ui != null, "перед финалом окно платежа открыто")
	if debt_ui != null:
		debt_ui.call("pay", 0)
	await process_frame
	await process_frame
	await process_frame

	var ending_ui: Node = hud.get_node_or_null("Root/EndingUi")
	_check(ending_ui != null, "при долге 0 и закрытом Акте V HUD показывает финальный экран")
	_check(not bool(_world.quest_flags.get("cutscene_250k_done", false)) \
			and not bool(_world.quest_flags.get("cutscene_500k_done", false)),
		"финал не запускает этапные кат-сцены поверх себя")
	if ending_ui != null:
		# Хозяйство после финала: добавляем зерно, пока экран финала открыт.
		_world.apply_intent({"action": "add_item", "item_id": "rye_grain", "qty": 7})
		await process_frame
		# Чужая сцена/окно вернули управление — экран финала обязан забрать его назад.
		player.set_input_locked(false)
		await process_frame
		await process_frame
		_check(bool(player.get("input_locked")), "экран финала держит игрока заблокированным")
		ending_ui.call("choose", "celebrity")
		ending_ui.call("continue_freeplay")
		await process_frame
		_check_eq(String(_world.ending_flag), "celebrity", "финал из HUD записал концовку")
		_check_eq(int(_world.get_item_count("rye_grain")), 7,
			"после финала хозяйство сохранено")
		_check_eq(String(_world.quest_step), "freeplay", "после финала идёт freeplay")

	valley.queue_free()
	await process_frame
	_world.reset_new_game()


## Акты II–V: подписи по флагам, авто-переход по порогам, однократные письма 50k/250k/500k, школа.
func _test_acts_2_to_5() -> void:
	print("\n[Акты II–V]")
	_world.reset_new_game()

	var labels := [
		"Акт I — Первый ковш",
		"Акт II — Ремесло и корни",
		"Акт III — Холодные ветра",
		"Акт IV — Ярмарка на перевале",
		"Акт V — Миллион и тишина",
	]
	var act_flags := ["act1_done", "act2_done", "act3_done", "act4_done"]
	for i in labels.size():
		if i > 0:
			_world.quest_flags[act_flags[i - 1]] = true
		_check_eq(String(_story.get_act_label()), labels[i], "подпись акта: %s" % labels[i])

	# Авто-переход: одни деньги акт НЕ закрывают — нужны условия акта; ворота
	# лесопилки открываются на 50 000 ₽, акт закрывается на ближайшем пересчёте
	# (state_changed), когда условия выполнены.
	_world.reset_new_game()
	_world.quest_flags["act1_done"] = true
	var notes: Array[String] = []
	var notification_signal := Signal(_bus, "notification")
	var on_note := func(text: String) -> void: notes.append(text)
	notification_signal.connect(on_note)

	_world.apply_intent({"action": "add_money", "amount": 1_000_000})
	var act_changed: Array = []
	var act_catcher := func(topic: String) -> void: act_changed.append(topic)
	_bus.state_changed.connect(act_catcher)

	# 50 000 ₽: ворота лесопилки открываются, но Акт II ещё не закрыт.
	_story.pay_debt(50_000)
	_check(bool(_world.quest_flags.get("sawmill_unlocked", false)),
		"50k при Акте I открывает ворота лесопилки (sawmill_unlocked)")
	_check(act_changed.has("sawmill_unlocked"),
		"50k шлёт state_changed(sawmill_unlocked) — ворота открываются без перезагрузки")
	_check(not bool(_world.quest_flags.get("act2_done", false)),
		"одни 50k без завала и утепления Акт II не закрывают")
	_check_eq(_count_notes(notes, "Сроки поджимают"), 1, "письмо 50k пришло один раз")

	# Завал разобран, но мастерская не утеплена — Акт II всё ещё открыт.
	_world.quest_flags["sawmill_cleared"] = true
	_bus.emit_signal("state_changed", "sawmill_cleared")
	_check(not bool(_world.quest_flags.get("act2_done", false)),
		"завал без утепления Акт II не закрывает")

	# Утепление + завал + 50k — Акт II закрывается на state_changed.
	_world.quest_flags["cold_prep_done"] = true
	_bus.emit_signal("state_changed", "cold_prep_done")
	_check(bool(_world.quest_flags.get("act2_done", false)),
		"50k + завал + утепление закрывают Акт II")
	_check(act_changed.has("act2_done"),
		"закрытие Акта II шлёт state_changed(act2_done) — ворота и кат-сцена видят акт")
	_check(not bool(_world.quest_flags.get("act3_done", false)), "Акт III не закрыт на 50k")

	# 250 000 ₽: нужны Лыков и личные квесты Степана, Нины и Игната.
	_story.pay_debt(200_000)
	_story.refresh()
	_check(not bool(_world.quest_flags.get("act3_done", false)),
		"250k без Лыкова и квестов троицы Акт III не закрывают")
	_check_eq(_count_notes(notes, "Итого 250 000"), 1, "письмо 250k пришло один раз")
	_world.quest_flags["merchant_rival_done"] = true
	_world.quest_flags["stepan_quest_done"] = true
	_world.quest_flags["nina_quest_done"] = true
	_bus.emit_signal("state_changed", "nina_quest_done")
	_check(not bool(_world.quest_flags.get("act3_done", false)),
		"без квеста Игната Акт III не закрыт")
	_world.quest_flags["ignat_quest_done"] = true
	_bus.emit_signal("state_changed", "ignat_quest_done")
	_check(bool(_world.quest_flags.get("act3_done", false)),
		"250k + Лыков + три квеста закрывают Акт III")
	_check(act_changed.has("act3_done"), "закрытие Акта III шлёт state_changed(act3_done)")
	_check(not bool(_world.quest_flags.get("act4_done", false)), "Акт IV не закрыт по инерции")

	# 500 000 ₽: нужны три ярмарки и пережитый шторм.
	_story.pay_debt(250_000)
	_story.refresh()
	_story.refresh()
	_check(not bool(_world.quest_flags.get("act4_done", false)),
		"500k без ярмарки и шторма Акт IV не закрывают")
	_check_eq(_count_notes(notes, "Половина."), 1, "письмо 500k пришло один раз (без дублей)")
	_world.quest_flags["fair_stage"] = 2
	_world.quest_flags["storm_survived"] = true
	_bus.emit_signal("state_changed", "storm_survived")
	_check(not bool(_world.quest_flags.get("act4_done", false)),
		"две ярмарки и пережитый шторм Акт IV не закрывают")
	_world.quest_flags["fair_stage"] = 3
	_bus.emit_signal("state_changed", "fair_stage")
	_check(bool(_world.quest_flags.get("act4_done", false)),
		"500k + три ярмарки + шторм закрывают Акт IV")
	_check(act_changed.has("act4_done"), "закрытие Акта IV шлёт state_changed(act4_done)")

	# Акт V и финал: миллион + своя лавка + визит кредитора.
	_story.pay_debt(0)
	_check_eq(int(_world.debt), 0, "долг закрыт")
	_check(not bool(_world.quest_flags.get("act5_done", false)),
		"долг 0 без своей лавки и кредитора Акт V не закрывает")
	_check(not bool(_story.is_ending_ready()), "финал без Акта V не открывается")
	_world.quest_flags["roadside_shop_open"] = true
	_bus.emit_signal("state_changed", "roadside_shop_open")
	_check(not bool(_world.quest_flags.get("act5_done", false)),
		"лавка без визита кредитора Акт V не закрывает")
	_world.quest_flags["creditor_visit_done"] = true
	_bus.emit_signal("state_changed", "creditor_visit_done")
	_check(bool(_world.quest_flags.get("act5_done", false)),
		"долг 0 + своя лавка + кредитор закрывают Акт V")
	_check(act_changed.has("act5_done"), "закрытие Акта V шлёт state_changed(act5_done)")
	_check(bool(_story.is_ending_ready()), "Акт V закрыт — финал открыт")
	_check_eq(String(_world.quest_step), "ending_choice", "веха финала — ending_choice")
	_check_eq(_count_notes(notes, "Сроки поджимают"), 1, "письмо 50k не дублируется")
	_check_eq(_count_notes(notes, "Итого 250 000"), 1, "письмо 250k не дублируется")
	_bus.state_changed.disconnect(act_catcher)
	notification_signal.disconnect(on_note)
	_world.reset_new_game()
	_bus.emit_signal("state_changed", "test_reset")

	# Школа: нужны три квеста, все основные станки и все 8 поручений горожан;
	# флаг school_unlocked (старые сейвы) открывает школу сразу.
	_world.reset_new_game()
	_check(not bool(_story.is_school_ending_unlocked()), "школа закрыта в начале игры")
	for flag in ["stepan_quest_done", "nina_quest_done", "ignat_quest_done"]:
		_world.quest_flags[flag] = true
	_check(not bool(_story.is_school_ending_unlocked()), "школа закрыта без станков")
	for machine_id in ["handcart", "label_stamp", "auto_stirrer", "bread_cutter", "auto_bottler"]:
		_world.machines_built.append(machine_id)
	_check(not bool(_story.is_school_ending_unlocked()),
		"школа закрыта без поручений горожан (квесты и станки есть)")
	var help_script: Script = load("res://core/city_help.gd")
	for resident in ["CitizenFyodor", "CitizenMarya", "CitizenProkhor", "CitizenEgor", "Walker02", "Walker05"]:
		for errand in help_script.call("errands_of", resident):
			_world.quest_flags[help_script.call("errand_flag", String((errand as Dictionary)["id"]))] = true
	_check(bool(_story.is_school_ending_unlocked()),
		"школа открыта: квесты + все станки + все 8 поручений горожан")
	_world.reset_new_game()
	_world.quest_flags["school_unlocked"] = true
	_check(bool(_story.is_school_ending_unlocked()), "школа открыта по флагу school_unlocked (старый сейв)")
	_world.reset_new_game()


## Цели актов II–V и маркер-гид: текст «Дела» меняется по флагам (в т.ч. сам,
## по state_changed), маркер ведёт по делам актов и не пустеет после завала.
func _test_goals_and_guide() -> void:
	print("\n[Цели и маркер актов II–V]")
	var guide_script: Script = load("res://world/valley/quest_guide.gd")
	_check(guide_script != null, "скрипт QuestGuide загружается")
	if guide_script == null:
		return
	var guide: Node = guide_script.new()
	root.add_child(guide)
	var c: Dictionary = (guide.get_script() as Script).get_script_constant_map()
	var last_text: Array[String] = [""]
	var on_quest := func(_step: String, text: String) -> void: last_text[0] = text
	_bus.quest_updated.connect(on_quest)

	_world.reset_new_game()
	# Акт I закрыт, тетрадь найдена: маркер больше не ведёт к странице.
	_world.quest_flags["act1_done"] = true
	_world.quest_flags["notebook_found"] = true
	_story.set_step("pay_debt")
	var text := String(_story.get_quest_text("pay_debt"))
	_check(text.contains("Акт II") and text.contains("50 000") and text.contains("осталось"),
		"цель Акта II до 50k: сумма, акт и остаток долга (%s)" % text)
	_check(_guide_has(guide, c, "STEPAN_POSITION"), "маркер Акта II до 50k ведёт к Степану (платёж)")

	_world.apply_intent({"action": "add_money", "amount": 50_000})
	_story.pay_debt(50_000)
	_check(bool(_world.quest_flags.get("sawmill_unlocked", false)), "50k открывает ворота лесопилки")
	text = String(_story.get_quest_text("pay_debt"))
	_check(text.contains("завал"), "цель после 50k ведёт к завалу лесопилки (%s)" % text)
	_check(_guide_has(guide, c, "SAWMILL_BLOCK_POSITION"), "маркер ведёт к завалу лесопилки")

	_world.quest_flags["sawmill_cleared"] = true
	_bus.emit_signal("state_changed", "sawmill_cleared")
	_check(not bool(_world.quest_flags.get("act2_done", false)),
		"без утепления Акт II ещё открыт")
	_check(last_text[0].contains("утепл"),
		"HUD-цель сама обновилась после завала (%s)" % last_text[0])
	_check(_guide_has(guide, c, "COLD_PREP_POSITION"),
		"маркер после завала ведёт к утеплению мастерской")

	_world.quest_flags["cold_prep_done"] = true
	_bus.emit_signal("state_changed", "cold_prep_done")
	_check(bool(_world.quest_flags.get("act2_done", false)), "утепление закрывает Акт II")
	text = String(_story.get_quest_text("pay_debt"))
	_check(text.contains("Акт III") and text.contains("Лыков"),
		"цель Акта III: Лыков и квесты (%s)" % text)
	_check(_guide_has(guide, c, "MERCHANT_POSITION"), "маркер Акта III ведёт к Лыкову")

	_world.apply_intent({"action": "add_money", "amount": 200_000})
	_story.pay_debt(200_000)
	_world.quest_flags["merchant_rival_done"] = true
	_world.quest_flags["stepan_quest_done"] = true
	_world.quest_flags["nina_quest_done"] = true
	_world.quest_flags["ignat_quest_done"] = true
	_bus.emit_signal("state_changed", "ignat_quest_done")
	_check(bool(_world.quest_flags.get("act3_done", false)), "дела Акта III закрывают его")
	text = String(_story.get_quest_text("pay_debt"))
	_check(text.contains("Акт IV") and text.contains("ярмарка"),
		"цель Акта IV: ярмарка (%s)" % text)
	_check(_guide_has(guide, c, "FAIR_POSITION"), "маркер Акта IV ведёт на ярмарку в городе")

	_world.quest_flags["fair_stage"] = 2
	_world.quest_flags["storm_active"] = true
	_bus.emit_signal("state_changed", "storm_started")
	text = String(_story.get_quest_text("pay_debt"))
	_check(text.contains("шторм"), "цель Акта IV во время шторма — пережить шторм (%s)" % text)
	_check(_guide_has(guide, c, "STEPAN_POSITION"),
		"во время шторма маркер ведёт к Степану (помощь)")
	_world.quest_flags["storm_active"] = false
	_world.quest_flags["storm_survived"] = true
	_world.quest_flags["fair_stage"] = 3
	_world.apply_intent({"action": "add_money", "amount": 250_000})
	_story.pay_debt(250_000)
	_bus.emit_signal("state_changed", "fair_stage")
	_check(bool(_world.quest_flags.get("act4_done", false)),
		"ярмарка и шторм + 500k закрывают Акт IV")
	text = String(_story.get_quest_text("pay_debt"))
	_check(text.contains("Акт V") and text.contains("лавк"),
		"цель Акта V: своя лавка (%s)" % text)
	_check(_guide_has(guide, c, "ROADSIDE_SHOP_POSITION"), "маркер Акта V ведёт к своей лавке")

	_world.quest_flags["roadside_shop_open"] = true
	_bus.emit_signal("state_changed", "roadside_shop_open")
	_check(_guide_has(guide, c, "CREDITOR_POSITION"), "после лавки маркер ведёт к кредитору")
	_world.quest_flags["creditor_visit_done"] = true
	_world.apply_intent({"action": "add_money", "amount": 500_000})
	_story.pay_debt(0)
	_bus.emit_signal("state_changed", "creditor_visit_done")
	_check(bool(_world.quest_flags.get("act5_done", false)), "Акт V закрыт")
	_check((guide.call("_resolve_target") as Dictionary).is_empty(),
		"после закрытия Акта V маркер не мешает")
	_bus.quest_updated.disconnect(on_quest)
	guide.free()
	_world.reset_new_game()
	_bus.emit_signal("state_changed", "test_reset")


## «Лавка города» (city_sales) + фургон в сейве: долинные секции ShopUi
## (заказы, скупка даров, настои, касса) открываются из [E]-точки городской
## лавки, заказ долины сдаётся e2e, груз фургона переживает save/load.
## Вырезанной лавки в долине нет.
func _test_city_shop_and_save() -> void:
	print("\n[Лавка города: секции, заказ долины, фургон в сейве]")
	var packed: PackedScene = load(VALLEY_PATH)
	if packed == null:
		_check(false, "valley.tscn загружается")
		return
	var valley: Node = packed.instantiate()
	root.add_child(valley)
	await process_frame
	await process_frame
	var player: Node = valley.get_node_or_null("Player")
	_world.reset_new_game()
	_bus.emit_signal("state_changed", "test_reset")

	_check(valley.get_node_or_null("Stations/ValleyShop") == null,
		"вырезанной Сельской лавки (Stations/ValleyShop) в долине нет")
	var shop := valley.get_node_or_null("City/CitySalesShop")
	_check(shop != null, "в городе есть лавка города (City/CitySalesShop)")
	if shop == null:
		valley.queue_free()
		await process_frame
		return
	var city_consts: Dictionary = load("res://world/city/city_zone.gd").get_script_constant_map()
	var sales_point: Vector3 = city_consts.get("CITY_SALES_POINT", Vector3(146.0, 0.0, 59.0))
	_check_eq(String(shop.get("mode")), "city_sales", "лавка города: mode city_sales")
	_check_eq(String(shop.get("title")), "Лавка города", "лавка города: название")
	_check_eq(shop.get("shop_point"), sales_point, "лавка города: shop_point = CITY_SALES_POINT")
	_check(String(shop.call("get_prompt", player)).contains("Лавка города"),
		"лавка города даёт [E]-подсказку")

	var layer := valley.get_node_or_null("MinigameLayer")
	# До первой продажи, знакомства с Ниной и Акта II секции закрыты.
	shop.call("interact", player)
	await process_frame
	var ui: Node = layer.get_node_or_null("ShopUi") if layer != null else null
	_check(ui != null, "лавка города открывает ShopUi")
	if ui != null:
		_check_eq(String(ui.get("mode")), "city_sales", "ShopUi из лавки города — режим city_sales")
		_check(not bool(ui.get("_orders_box").visible), "до первой продажи заказы скрыты")
		_check(not bool(ui.get("_forest_box").visible), "до знакомства с Ниной скупка даров скрыта")
		_check(not bool(ui.get("_infusion_box").visible), "до Акта II настои скрыты")
		_check(not bool(ui.get("_equipment_box").visible), "до Акта II касса скрыта")
		# Одна бутылка, проданная в лавке, не считается первой партией Степану.
		_give_near(sales_point, "bottle_kvass_classic", 1)
		ui.call("sell_bottle")
		_check(not bool(_world.quest_flags.get("first_sale_done", false)),
			"продажа одной бутылки в лавке города не ставит first_sale_done")
		_check(bool(_world.quest_flags.get("first_shop_sale_done", false)),
			"продажа в лавке отмечает только first_shop_sale_done")
		ui.call("cancel")
	await process_frame
	_check(layer.get_node_or_null("ShopUi") == null, "закрытая лавка города освобождает станок")

	# После первой продажи, Нины и Акта II — все секции на месте.
	_world.quest_flags["first_sale_done"] = true
	_world.quest_flags["nina_met"] = true
	_world.quest_flags["act2_done"] = true
	_bus.emit_signal("state_changed", "test_sections")
	shop.call("interact", player)
	await process_frame
	ui = layer.get_node_or_null("ShopUi")
	_check(ui != null, "лавка города открывается повторно")
	if ui != null:
		_check(bool(ui.get("_orders_box").visible), "заказы долины видны в лавке города")
		_check(bool(ui.get("_forest_box").visible), "скупка лесных даров видна в лавке города")
		_check(bool(ui.get("_infusion_box").visible), "настои видны в лавке города")
		_check(bool(ui.get("_equipment_box").visible), "оборудование лавки (касса) видно в лавке города")
		# e2e: заказ долины сдаётся через ту же [E]-точку лавки города.
		var contracts_script: Script = load("res://core/contracts.gd")
		contracts_script.call("ensure_daily", int(_world.day))
		var active: Array = contracts_script.call("active")
		_check(not active.is_empty(), "на день есть активный заказ долины")
		if not active.is_empty():
			var contract: Dictionary = active[0]
			var item_id := String(contract["item_id"])
			var qty := int(contract["qty"])
			_give_near(sales_point, item_id, qty)
			var before_money := int(_world.money)
			var delivered := bool(ui.call("deliver_contract", String(contract["id"])))
			_check(delivered, "заказ долины сдан через лавку города (%s ×%d)" % [item_id, qty])
			_check_eq(int(_world.money), before_money + int(contract["reward"]),
				"за сданный заказ долины пришла награда (+35–50%)")
			_check(int(_world.quest_flags.get("contracts_completed", 0)) >= 1,
				"счётчик сданных заказов долины вырос")
		ui.call("cancel")
	await process_frame

	# Фургон на лесопилке: груз переживает сохранение и загрузку.
	var saves: Node = root.get_node_or_null("SaveManager")
	var van := valley.get_node_or_null("Sawmill/SawmillVan")
	_check(saves != null and van != null, "SaveManager и SawmillVan доступны")
	if saves != null and van != null:
		var slot := 77
		saves.call("delete_slot", slot)
		_world.reset_new_game()
		_world.quest_flags["van_built"] = true
		var van_items: Array = van.get("items") as Array
		van_items.clear()
		van_items.append("boards")
		van_items.append("bottle_kvass_classic")
		van_items.append("bottle_kvass_classic")
		_check(bool(saves.call("save_slot", slot)), "сейв с грузом фургона сохранён")
		var raw := FileAccess.get_file_as_string(String(saves.call("slot_path", slot)))
		var parsed: Variant = JSON.parse_string(raw)
		var van_section: Dictionary = {}
		if parsed is Dictionary and (parsed as Dictionary).get("phys_world") is Dictionary:
			var pw: Dictionary = (parsed as Dictionary)["phys_world"]
			if pw.get("van") is Dictionary:
				van_section = pw["van"]
		_check(van_section.get("items") is Array and (van_section["items"] as Array).size() == 3,
			"в сейве есть секция van с 3 предметами")
		van_items.clear()
		_check(bool(saves.call("load_slot", slot)), "слот с фургоном загружается")
		var loaded_items: Array = van.get("items") as Array
		_check_eq(loaded_items.size(), 3, "после загрузки в фургоне снова 3 предмета")
		_check(loaded_items.has("boards") and loaded_items.has("bottle_kvass_classic"),
			"состав груза фургона восстановлен")
		_check(bool(_world.quest_flags.get("van_built", false)),
			"флаг van_built пережил загрузку")
		saves.call("delete_slot", slot)
		loaded_items.clear()
	valley.queue_free()
	await process_frame
	_world.reset_new_game()
	_bus.emit_signal("state_changed", "test_reset")


## Маркер гида указывает на точку с именем key из констант QuestGuide.
func _guide_has(guide: Node, c: Dictionary, key: String) -> bool:
	var target: Dictionary = guide.call("_resolve_target")
	if not target.has("position") or not c.has(key):
		return false
	return Vector3(target["position"]) == Vector3(c[key])


# ---------------------------------------------------------------------------
# Акты III–V в живой долине: холод, Лыков, личные квесты, ярмарка, шторм,
# своя лавка, кредитор, рецепты, «Легенда долины», город с домами и жителями
# ---------------------------------------------------------------------------

func _give_near(origin: Vector3, item_id: String, qty: int = 1) -> void:
	ItemAccessScript.give_near(self, origin, item_id, qty, true)


func _layer_dialog(node_name: String) -> Node:
	var layer := _valley.get_node_or_null("MinigameLayer")
	return layer.get_node_or_null(node_name) if layer != null else null


func _close_layer_dialog(node_name: String) -> void:
	var dialog := _layer_dialog(node_name)
	if dialog != null:
		dialog.call("cancel")
	await process_frame


func _test_acts_3_to_5_gameplay() -> void:
	print("\n[Акты III–V: механики в долине и городе]")
	var _sq = load("res://core/story_quests.gd")
	var packed: PackedScene = load(VALLEY_PATH)
	if packed == null:
		_check(false, "valley.tscn загружается")
		return
	_valley = packed.instantiate()
	root.add_child(_valley)
	await process_frame
	await process_frame
	var player: Node = _valley.get_node_or_null("Player")
	_check(player != null, "игрок в долине есть")
	if player == null:
		_valley.queue_free()
		return
	# Игрок далеко от всех проверяемых точек: предметы «у объекта» не попадут в руки.
	(player as Node3D).global_position = Vector3(-34.0, 1.0, 12.0)
	_world.reset_new_game()
	_bus.emit_signal("state_changed", "test_reset")
	await process_frame

	# --- Город: дома, жители, ярмарка -------------------------------------
	var city := _valley.get_node_or_null("City")
	_check(city != null, "зона города есть")
	_check(city != null and city.get_node_or_null("CityHouses") != null,
		"в городе есть дома (CityHouses)")
	_check(city != null and city.get_node_or_null("CityPskov") != null,
		"в городе есть псковские ориентиры (CityPskov)")
	_check(city != null and city.get_node_or_null("CityDecor") != null,
		"в городе есть благоустройство (CityDecor)")
	var house_bodies := 0
	var pskov_bodies := 0
	if city != null:
		for child in city.get_children():
			if String(child.name).begins_with("HouseBody_"):
				house_bodies += 1
			elif String(child.name).begins_with("PskovBody_"):
				pskov_bodies += 1
	_check(house_bodies == 17, "в городе 17 домов-прототипов с коллизиями (%d)" % house_bodies)
	_check(pskov_bodies == 6, "в городе 6 псковских ориентиров и памятников с коллизиями (%d)" % pskov_bodies)
	_check(city.get_node_or_null("CityParking") != null, "у магазинов есть парковки (CityParking)")
	_check(city.get_node_or_null("CityGreenery") != null, "фонари, липы и деревья города на месте (CityGreenery)")
	var lamp_pool := city.get_node_or_null("LampLights") if city != null else null
	_check(lamp_pool != null, "у фонарей города есть ночной пул света (LampLights)")
	if lamp_pool != null:
		_check_eq((lamp_pool.get("positions") as Array).size(), 20,
			"в пуле 20 фонарей: 12 уличных + 2 у витрин + 6 в парке и сквере")
		_check(float(lamp_pool.call("night_factor", 0.90)) > 0.99
			and float(lamp_pool.call("night_factor", 0.50)) < 0.01,
			"пул фонарей зажигается ночью и гаснет днём")
	var city_smoke := city.get_node_or_null("CitySmoke") if city != null else null
	_check(city_smoke != null and city_smoke.get_child_count() == 4,
		"из труб 4 домов идёт дым (CitySmoke)")
	var residents := city.get_node_or_null("Residents") if city != null else null
	_check(residents != null and residents.get_child_count() == 4,
		"в городе 4 жителя с репликами")
	var walkers := city.get_node_or_null("Walkers") if city != null else null
	_check(walkers != null and walkers.get_child_count() == 6,
		"в городе 6 ходячих горожан (Walkers)")
	if city != null:
		var city_consts: Dictionary = (city.get_script() as Script).get_script_constant_map()
		_check_eq((city_consts.get("PARKING_LOTS", []) as Array).size(), 2, "в городе две парковки")
		_check_eq(int(city_consts.get("PARKING_BAYS", 0)), 6, "на каждой парковке 6 боксов")
		_check_eq(float(city_consts.get("END_X", 0.0)), 334.0, "компактный город заканчивается на x=334")
	var fair := city.get_node_or_null("Fair") if city != null else null
	_check(fair != null, "ярмарка на перевале стоит в городе")
	if fair != null:
		_check(String(fair.call("get_prompt", player)).contains("откроется"),
			"до Акта IV ярмарка закрыта")
		fair.call("interact", player)
		await process_frame
		_check(_layer_dialog("FairDialog") != null, "закрытая ярмарка объясняет, когда откроется")
		await _close_layer_dialog("FairDialog")
	# Тачка: 6 мест (проверка в цикле test_step3), здесь — размер по умолчанию.
	var cart_node := _valley.get_node_or_null("Stations/HandcartProp")
	_check(cart_node != null and int(cart_node.get("max_items")) == 6,
		"вместимость тачки по умолчанию — 6 мест")

	# --- Рецепты кваса в магазине города ----------------------------------
	var supply = load("res://ui/shop_ui.gd").new()
	supply.name = "SupplyUiStory"
	supply.mode = "city_supply"
	supply.shop_point = Vector3(292.0, 0.0, 59.0)
	supply.title = "Магазин товаров"
	_valley.get_node("MinigameLayer").add_child(supply)
	await process_frame
	_world.apply_intent({"action": "add_money", "amount": 100_000})
	var supply_money_before := int(_world.money)
	_check(bool(supply.call("buy_recipe", "recipe_okroshka")), "рецепт окрошечного куплен")
	_check(bool(_world.quest_flags.get("recipe_okroshka", false)), "флаг recipe_okroshka")
	_check_eq(int(_world.money), supply_money_before - 8000, "рецепт окрошечного списал 8 000 ₽")
	_check(bool(supply.call("buy_recipe", "recipe_berry")), "рецепт ягодного настоя куплен")
	_check(bool(supply.call("buy_recipe", "recipe_herbal")), "рецепт травяного настоя куплен")
	_check(not bool(supply.call("buy_recipe", "recipe_legend")),
		"рецепт «Легенды долины» не продаётся до летней ярмарки")
	_check(not bool(_world.quest_flags.get("recipe_legend", false)),
		"флаг recipe_legend до ярмарки не ставится")
	_check(_sq.infusion_known("berry"), "рецепт открывает ягодный настой")
	_check(_sq.berry_known() and _sq.herbal_known(),
		"рецепты открывают ягодный и травяной сорта в продаже")
	supply.queue_free()
	await process_frame

	# --- Акт II→III: холод в мастерской (завал разобран, утепления ещё нет) --
	_world.reset_new_game()
	_world.quest_flags["sawmill_cleared"] = true
	_world.quest_flags["act2_done"] = true
	# Реплики «завал разобран» у троицы уже сказаны — иначе первый [E] тратится на них.
	_world.quest_flags["stepan_sawmill_greeted"] = true
	_world.quest_flags["nina_sawmill_greeted"] = true
	_world.quest_flags["ignat_sawmill_greeted"] = true
	_bus.emit_signal("state_changed", "act2_done")
	await process_frame
	var cold := _valley.get_node_or_null("Stations/ColdPrepProp")
	_check(cold != null and cold.visible, "после завала виден щит утепления у сарая")
	_check(_sq.cold_season(), "холод активен до утепления")
	var barrel := _valley.get_node_or_null("Stations/BarrelStation")
	_give_near(barrel.global_position, "wort_bucket", 1)
	_give_near(barrel.global_position, "yeast", 1)
	_world.batch_quality["wort_temp"] = 20.0
	_check(bool(barrel.call("ferment", "optimal")), "холодная закладка в бочку проходит")
	_check_eq(String(_world.batch_quality.get("ferment", "")), "under",
		"без утепления оптимум брожения превращается в недоброд")
	_give_near(cold.global_position, "boards", 4)
	_give_near(cold.global_position, "cloth", 2)
	_give_near(cold.global_position, "rope", 2)
	cold.call("interact", player)
	_check(bool(_world.quest_flags.get("cold_prep_done", false)), "утепление ставит cold_prep_done")
	_check(not _sq.cold_season(), "после утепления холод не мешает")
	_give_near(barrel.global_position, "wort_bucket", 1)
	_give_near(barrel.global_position, "yeast", 1)
	_check(bool(barrel.call("ferment", "optimal")), "вторая закладка после утепления")
	_check_eq(String(_world.batch_quality.get("ferment", "")), "optimal",
		"в утеплённой мастерской брожение снова optimal")

	# --- Акт III: купец Лыков (4 заказа) ----------------------------------
	var merchant := _valley.get_node_or_null("Stations/MerchantNpc")
	_check(merchant != null and merchant.visible, "купец Лыков ждёт у дороги в Акте III")
	if merchant != null:
		_give_near(merchant.global_position, "bottle_kvass_classic", 6)
		var money_m := int(_world.money)
		merchant.call("interact", player)
		await process_frame
		_check(_layer_dialog("MerchantDialog") != null, "Лыков открывает диалог заказа")
		_check_eq(_sq.merchant_stage(), 1, "первый заказ Лыкова (чайная) сдан")
		_check_eq(int(_world.money), money_m + 1500, "Лыков заплатил 1500 ₽ за первый заказ")
		await _close_layer_dialog("MerchantDialog")
		# Без бутылок заказ не идёт.
		merchant.call("interact", player)
		await process_frame
		_check_eq(_sq.merchant_stage(), 1, "без кваса второй заказ не сдаётся")
		await _close_layer_dialog("MerchantDialog")
		_give_near(merchant.global_position, "bottle_kvass_okroshka", 4)
		_give_near(merchant.global_position, "bottle_kvass_berry", 4)
		merchant.call("interact", player)
		await process_frame
		_check_eq(_sq.merchant_stage(), 2, "свадьба в долине сдана (2-й заказ)")
		await _close_layer_dialog("MerchantDialog")
		_give_near(merchant.global_position, "bottle_kvass_herbal", 6)
		_give_near(merchant.global_position, "bottle_kvass_classic", 6)
		merchant.call("interact", player)
		await process_frame
		_check_eq(_sq.merchant_stage(), 3, "лесхоз сдан (3-й заказ)")
		await _close_layer_dialog("MerchantDialog")
		_give_near(merchant.global_position, "bottle_kvass_classic", 6)
		_give_near(merchant.global_position, "bottle_kvass_herbal", 6)
		merchant.call("interact", player)
		await process_frame
		_check_eq(_sq.merchant_stage(), 4, "зимний заказ санатория сдан (4-й заказ)")
		_check(bool(_world.quest_flags.get("merchant_rival_done", false)),
			"после 4-го заказа Лыков уехал (merchant_rival_done)")
		_check(not merchant.visible, "уехавший Лыков скрыт")
		await _close_layer_dialog("MerchantDialog")

	# --- Акт III: личный квест Степана (колодец и колесо) ------------------
	var stepan := _valley.get_node_or_null("Stations/Stepan")
	_world.quest_flags["stepan_intro_done"] = true
	_world.quest_flags["first_sale_done"] = true
	_world.quest_flags["stepan_reward_paid"] = true
	_world.quest_flags["act1_done"] = true
	_world.quest_flags["notebook_found"] = true
	_bus.emit_signal("state_changed", "test")
	stepan.call("interact", player)
	await process_frame
	_check_eq(_sq.stepan_quest_stage(), 1, "Степан начал квест «Колодец и колесо»")
	await _close_layer_dialog("StepanDialog")
	var well := _valley.get_node_or_null("Stations/Well")
	_check(well != null and String(well.call("get_alt_prompt", player)).contains("Почистить"),
		"у колодца появилась [R] «Почистить колодец»")
	_give_near(well.global_position, "rope", 2)
	_give_near(well.global_position, "cloth", 2)
	well.call("alt_interact", player)
	_check(bool(_world.quest_flags.get("stepan_well_cleaned", false)), "колодец почищен")
	var wheel := _valley.get_node_or_null("Stations/WheelQuestProp")
	_check(wheel != null and wheel.visible, "колесо Матвея ждёт у ручья")
	_give_near(wheel.global_position, "boards", 2)
	_give_near(wheel.global_position, "fine_boards", 1)
	wheel.call("interact", player)
	_check(bool(_world.quest_flags.get("stepan_wheel_fixed", false)), "колесо Матвея поставлено")
	stepan.call("interact", player)
	await process_frame
	_check(bool(_world.quest_flags.get("stepan_quest_done", false)),
		"квест Степана закрыт разговором (stepan_quest_done)")
	await _close_layer_dialog("StepanDialog")

	# --- Акт III: личный квест Нины (редкий сбор) --------------------------
	var nina := _valley.get_node_or_null("ValleyBuilder/BabaNina")
	_world.quest_flags["nina_met"] = true
	_world.quest_flags["forage_lesson_done"] = true
	_world.quest_flags["contracts_lesson_done"] = true
	_world.quest_flags["act2_done_nina_greeted"] = true
	_bus.emit_signal("state_changed", "test")
	nina.call("interact", player)
	await process_frame
	_check_eq(_sq.nina_quest_stage(), 1, "Нина начал квест «Редкий горный сбор»")
	await _close_layer_dialog("BabaNinaDialog")
	for index in _sq.NINA_HERBS.size():
		var herb := _valley.get_node_or_null("Stations/RareHerb%d" % (index + 1))
		_check(herb != null and herb.visible, "редкий сбор %d виден в долине" % (index + 1))
		if herb != null:
			herb.call("interact", player)
			_check(not herb.visible, "собранный редкий сбор %d исчезает" % (index + 1))
	_check_eq(_sq.nina_herbs_count(), 3, "собраны все 3 редких сбора")
	nina.call("interact", player)
	await process_frame
	_check(bool(_world.quest_flags.get("nina_quest_done", false)),
		"квест Нины закрыт (nina_quest_done)")
	await _close_layer_dialog("BabaNinaDialog")

	# --- Акт III: личный квест Игната (кеговая установка) ------------------
	var ignat := _valley.get_node_or_null("ValleyBuilder/MasterIgnat")
	_world.quest_flags["ignat_met"] = true
	_world.quest_flags["truck_unlocked"] = true
	_world.quest_flags["ignat_truck_note_seen"] = true
	_world.quest_flags["act2_done_ignat_greeted"] = true
	_bus.emit_signal("state_changed", "test")
	ignat.call("interact", player)
	await process_frame
	_check_eq(_sq.ignat_quest_stage(), 1, "Игнат начал квест «Кеговая установка»")
	await _close_layer_dialog("MasterIgnatDialog")
	_give_near(ignat.global_position, "fine_boards", 4)
	_give_near(ignat.global_position, "scrap_metal", 6)
	_give_near(ignat.global_position, "rope", 2)
	ignat.call("interact", player)
	await process_frame
	_check(bool(_world.quest_flags.get("ignat_quest_done", false)),
		"квест Игната закрыт (ignat_quest_done)")
	await _close_layer_dialog("MasterIgnatDialog")
	# Школа: три личных квеста + 5 основных станков + все поручения горожан.
	for machine_id in ["handcart", "label_stamp", "auto_stirrer", "bread_cutter", "auto_bottler"]:
		if not (_world.machines_built as Array).has(machine_id):
			_world.machines_built.append(machine_id)
	_check(not bool(_story.is_school_ending_unlocked()),
		"без поручений горожан школа ещё закрыта")
	var help_script2: Script = load("res://core/city_help.gd")
	for resident in ["CitizenFyodor", "CitizenMarya", "CitizenProkhor", "CitizenEgor", "Walker02", "Walker05"]:
		for errand in help_script2.call("errands_of", resident):
			_world.quest_flags[help_script2.call("errand_flag", String((errand as Dictionary)["id"]))] = true
	_check(bool(_story.is_school_ending_unlocked()),
		"три личных квеста, станки и все 8 поручений горожан открывают школу квасоваров")

	# --- Акт IV: три ярмарки, шторм, «Легенда долины», золотой знак -------
	_world.reset_new_game()
	_world.quest_flags["act3_done"] = true
	_bus.emit_signal("state_changed", "act3_done")
	_bus.emit_signal("state_changed", "test")
	await process_frame
	var fair_pos: Vector3 = fair.global_position
	# Весна: «к жаре».
	_give_near(fair_pos, "bottle_kvass_okroshka", 4)
	_give_near(fair_pos, "bottle_kvass_berry", 4)
	_give_near(fair_pos, "bottle_kvass_classic", 2)
	var money_fair := int(_world.money)
	fair.call("interact", player)
	await process_frame
	_check_eq(_sq.fair_stage(), 1, "весенняя ярмарка пройдена (этап 1)")
	_check_eq(int(_world.money), money_fair + 8000, "весенняя ярмарка заплатила 8000 ₽")
	await _close_layer_dialog("FairDialog")
	# Лето: «к мясу» → рецепт легенды + шторм.
	_give_near(fair_pos, "bottle_kvass_classic", 4)
	_give_near(fair_pos, "bottle_kvass_herbal", 4)
	_give_near(fair_pos, "bottle_kvass_berry", 4)
	fair.call("interact", player)
	await process_frame
	_check_eq(_sq.fair_stage(), 2, "летняя ярмарка пройдена (этап 2)")
	_check(bool(_world.quest_flags.get("legend_recipe_unlocked", false)),
		"летняя ярмарка открыла рецепт «Легенды долины»")
	_check(bool(_world.quest_flags.get("storm_active", false)), "после летней ярмарки начался шторм")
	await _close_layer_dialog("FairDialog")
	_check(_sq.station_broken("stepan_oven_01")
		and _sq.station_broken("stepan_boiler_01"),
		"шторм сломал печь и котёл")
	var oven := _valley.get_node_or_null("Stations/OvenStation")
	_check(String(oven.call("get_prompt", player)).contains("Починить"),
		"сломанная печь предлагает починку")
	oven.call("interact", player)
	_check(_sq.station_broken("stepan_oven_01"),
		"без досок и лома печь не чинится")
	_give_near(oven.global_position, "boards", 2)
	_give_near(oven.global_position, "scrap_metal", 1)
	oven.call("interact", player)
	_check(not _sq.station_broken("stepan_oven_01"), "печь починена досками и ломом")
	_check(not bool(_world.quest_flags.get("storm_survived", false)),
		"пока котёл сломан, шторм не пережит")
	# Котёл чинит Степан бесплатно (помощь соседей).
	stepan.call("interact", player)
	await process_frame
	_check(not _sq.station_broken("stepan_boiler_01"),
		"Степан бесплатно починил котёл")
	_check(bool(_world.quest_flags.get("storm_survived", false)), "шторм пережит (storm_survived)")
	await _close_layer_dialog("StepanDialog")
	_check(not bool(_world.quest_flags.get("storm_active", false)), "флаг storm_active снят")
	# Осень: «детям» → золотой знак.
	_give_near(fair_pos, "bottle_kvass_berry", 6)
	_give_near(fair_pos, "bottle_kvass_okroshka", 4)
	_give_near(fair_pos, "bottle_kvass_herbal", 4)
	fair.call("interact", player)
	await process_frame
	_check_eq(_sq.fair_stage(), 3, "осенняя ярмарка пройдена (этап 3)")
	_check(bool(_world.quest_flags.get("fair_golden_mark", false)),
		"осенняя ярмарка дала золотой знак качества")
	await _close_layer_dialog("FairDialog")
	_check(_sq.sale_price(100, false) == 120, "золотой знак даёт +20% к цене")

	# Рецепт «Легенды долины» в магазине города → сорт legend в бочке → бутылка.
	var supply2 = load("res://ui/shop_ui.gd").new()
	supply2.name = "SupplyUiLegend"
	supply2.mode = "city_supply"
	supply2.shop_point = Vector3(292.0, 0.0, 59.0)
	supply2.title = "Магазин товаров"
	_valley.get_node("MinigameLayer").add_child(supply2)
	await process_frame
	_world.apply_intent({"action": "add_money", "amount": 50_000})
	_check(bool(supply2.call("buy_recipe", "recipe_legend")), "рецепт «Легенды долины» куплен после ярмарки")
	_check(_sq.legend_available(), "сорт «Легенда долины» доступен")
	supply2.queue_free()
	await process_frame
	_world.batch_quality["sort"] = "classic_rye"
	barrel.call("alt_interact", player)
	barrel.call("alt_interact", player)
	_check_eq(String(_world.batch_quality.get("sort", "")), "legend",
		"бочка переключает сорт на «Легенду долины»")
	_give_near(barrel.global_position, "wort_bucket", 1)
	_give_near(barrel.global_position, "yeast", 1)
	_world.batch_quality["wort_temp"] = 20.0
	_check(bool(barrel.call("ferment", "optimal")), "«Легенда долины» бродит")
	var bottling := _valley.get_node_or_null("Stations/BottlingStation")
	_give_near(bottling.global_position, "empty_bottle", 3)
	_check(bool(bottling.call("bottle", "ok")), "«Легенда долины» разливается (3 бутылки)")
	_check(ItemAccessScript.count_near(self, bottling.global_position, "bottle_kvass_legend") >= 3,
		"получились 3 бутылки bottle_kvass_legend")
	var legend_ui = load("res://ui/shop_ui.gd").new()
	legend_ui.name = "LegendShopUi"
	legend_ui.shop_point = Vector3(50.0, 0.0, 50.0)
	_valley.get_node("MinigameLayer").add_child(legend_ui)
	await process_frame
	ItemAccessScript.give_near(self, legend_ui.shop_point, "bottle_kvass_legend", 1, true)
	var before_legend := int(_world.money)
	_check_eq(int(legend_ui.call("legend_price")), 504,
		"«Легенда долины» с золотым знаком стоит 504 ₽ (420 × 1.2)")
	legend_ui.call("sell_legend")
	_check_eq(int(_world.money), before_legend + 504, "лавка купила «Легенду долины» за 504 ₽")
	legend_ui.queue_free()
	await process_frame

	# --- Акт V: своя лавка, цена, визит кредитора --------------------------
	_world.reset_new_game()
	_world.quest_flags["act4_done"] = true
	_bus.emit_signal("state_changed", "act4_done")
	_bus.emit_signal("state_changed", "test")
	await process_frame
	var roadside := _valley.get_node_or_null("Stations/RoadsideShopProp")
	_check(roadside != null and roadside.visible, "в Акте V видно место под свою лавку")
	_world.apply_intent({"action": "add_money", "amount": 60_000})
	_give_near(roadside.global_position, "boards", 6)
	_give_near(roadside.global_position, "fine_boards", 2)
	roadside.call("interact", player)
	_check(bool(_world.quest_flags.get("roadside_shop_open", false)), "своя лавка построена")
	_check_eq(int(_world.money), 10_000, "постройка лавки списала 50 000 ₽")
	_check(String(roadside.call("get_prompt", player)).contains("Своя лавка"),
		"построенная лавка предлагает продать квас")
	var creditor := _valley.get_node_or_null("Stations/CreditorVisitor")
	_check(creditor != null and creditor.visible, "после постройки лавки у ящика ждёт кредитор")
	creditor.call("interact", player)
	await process_frame
	_check(_layer_dialog("CreditorDialog") != null, "кредитор открывает диалог")
	_check(bool(_world.quest_flags.get("creditor_visit_done", false)),
		"визит кредитора отмечен (creditor_visit_done)")
	_check(not creditor.visible, "после визита кредитор уходит")
	await _close_layer_dialog("CreditorDialog")
	# Своя лавка: продажа в один клик с наценкой.
	var own = load("res://ui/shop_ui.gd").new()
	own.name = "OwnShopUiTest"
	own.mode = "own_shop"
	own.title = "Своя лавка"
	own.shop_point = roadside.global_position
	_valley.get_node("MinigameLayer").add_child(own)
	await process_frame
	_check(own.get("_own_price_flow") != null, "у своей лавки есть выбор цены")
	var base_price := int(own.call("bottle_price"))
	_give_near(own.shop_point, "bottle_kvass_classic", 1)
	var before_own := int(_world.money)
	own.call("sell_bottle")
	_check_eq(int(_world.money), before_own + int(round(float(base_price) * 1.15)),
		"своя лавка: «по совести» +15% (в один клик, без торга)")
	own.call("set_own_price_mode", 1)
	_give_near(own.shop_point, "bottle_kvass_classic", 1)
	before_own = int(_world.money)
	own.call("sell_bottle")
	_check_eq(int(_world.money), before_own + base_price, "своя лавка: «вровень» — базовая цена")
	own.call("set_own_price_mode", 2)
	_world.quest_flags["fair_golden_mark"] = true
	_give_near(own.shop_point, "bottle_kvass_classic", 1)
	before_own = int(_world.money)
	own.call("sell_bottle")
	_check_eq(int(_world.money), before_own + int(round(float(base_price) * 1.2 * 1.3)),
		"своя лавка: наценка +30% складывается с золотым знаком (+20%)")
	own.queue_free()
	await process_frame

	_valley.queue_free()
	await process_frame
	_valley = null
	_world.reset_new_game()
	_bus.emit_signal("state_changed", "test_reset")


func _count_notes(notes: Array[String], needle: String) -> int:
	var count := 0
	for note in notes:
		if String(note).contains(needle):
			count += 1
	return count


# ---------------------------------------------------------------------------
# Хелперы
# ---------------------------------------------------------------------------

func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  [PASS] %s" % message)
	else:
		_failures += 1
		printerr("  [FAIL] %s" % message)


func _check_eq(actual: Variant, expected: Variant, message: String) -> void:
	_checks += 1
	if actual == expected:
		print("  [PASS] %s" % message)
	else:
		_failures += 1
		printerr("  [FAIL] %s (ожидалось: %s, получено: %s)" % [message, str(expected), str(actual)])
