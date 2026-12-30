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

var _world: Node
var _bus: Node
var _story: Node

var _failures := 0
var _checks := 0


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
	await _test_act1_intro()
	await _test_valley_flow()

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

	_world.apply_intent({"action": "add_money", "amount": 10_000})
	_story.pay_debt(10_000)
	_check(not bool(_world.quest_flags.get("notebook_found", false)),
		"платёж 10 000 ₽ сам тетрадь не находит")
	_check(bool(_world.quest_flags.get("stepan_sent_for_page", false)),
		"платёж 10 000 ₽ отправляет игрока за страницей")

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

	# Страница тетради лежит в мире: только её подбор ставит notebook_found.
	var page: Node = load("res://world/landmarks/notebook_page.gd").new()
	root.add_child(page)
	page.call("interact", null)
	_check(bool(_world.quest_flags.get("notebook_found", false)),
		"подбор 3D-страницы ставит notebook_found")
	page.free()

	var stepan: Node = load("res://entities/npc/stepan_npc.gd").new()
	_world.quest_flags["stepan_intro_done"] = true
	_world.quest_flags["stepan_reward_paid"] = true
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

	_story.pay_debt(0)
	_check_eq(int(_world.debt), 0, "последний платёж закрывает долг")
	_check(bool(_world.quest_flags.get("debt_stage_1m", false)), "порог 1 000 000 ₽ отмечен")
	_check(bool(_story.is_ending_ready()), "долг закрыт — финал ждёт выбора")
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

	# Финальный платеж: HUD сам показывает экран двух концовок.
	_world.reset_new_game()
	_world.apply_intent({"action": "add_money", "amount": 1_000_000})
	_world.apply_intent({"action": "add_item", "item_id": "rye_grain", "qty": 7})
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
	_check(ending_ui != null, "при долге 0 HUD показывает финальный экран")
	if ending_ui != null:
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

	# Авто-переход: 50k при закрытом Акте I закрывает Акт II, 250k - Акт III.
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
	_story.pay_debt(50_000)
	_bus.state_changed.disconnect(act_catcher)
	_check(bool(_world.quest_flags.get("act2_done", false)), "50k при Акте I - закрыт Акт II")
	_check(act_changed.has("act2_done"),
		"50k шлёт state_changed(act2_done) — ворота лесопилки открываются без перезагрузки")
	_check(not bool(_world.quest_flags.get("act3_done", false)), "Акт III не закрыт на 50k")
	_check_eq(_count_notes(notes, "Сроки поджимают"), 1, "письмо 50k пришло один раз")

	_story.pay_debt(200_000)
	_story.refresh()
	_check(bool(_world.quest_flags.get("act3_done", false)), "250k - закрыт Акт III")
	_check_eq(_count_notes(notes, "Итого 250 000"), 1, "письмо 250k пришло один раз")

	_story.pay_debt(250_000)
	_story.refresh()
	_story.refresh()
	_check_eq(_count_notes(notes, "Половина."), 1, "письмо 500k пришло один раз (без дублей)")
	_check_eq(_count_notes(notes, "Сроки поджимают"), 1, "письмо 50k не дублируется")
	_check_eq(_count_notes(notes, "Итого 250 000"), 1, "письмо 250k не дублируется")
	notification_signal.disconnect(on_note)

	# Школа: нужны три квеста и все основные станки; флаг school_unlocked открывает сразу.
	_world.reset_new_game()
	_check(not bool(_story.is_school_ending_unlocked()), "школа закрыта в начале игры")
	for flag in ["stepan_quest_done", "nina_quest_done", "ignat_quest_done"]:
		_world.quest_flags[flag] = true
	_check(not bool(_story.is_school_ending_unlocked()), "школа закрыта без станков")
	for machine_id in ["handcart", "label_stamp", "auto_stirrer", "bread_cutter", "auto_bottler"]:
		_world.machines_built.append(machine_id)
	_check(bool(_story.is_school_ending_unlocked()), "школа открыта: квесты + все станки")
	_world.reset_new_game()
	_world.quest_flags["school_unlocked"] = true
	_check(bool(_story.is_school_ending_unlocked()), "школа открыта по флагу school_unlocked")
	_world.reset_new_game()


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
