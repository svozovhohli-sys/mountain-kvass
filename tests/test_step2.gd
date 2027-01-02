extends SceneTree
## Headless-тесты Шага 2: сцена долины целиком, игрок, ноша, радио, кровать, UI.
## Запуск:
##   godot --headless --path <project> --script res://tests/test_step2.gd
## Код возврата 0 — все проверки прошли, 1 — есть падения.
##
## Как и test_core.gd, глобальные имена автолоадов здесь не используются:
## в режиме `--script` они компилируются позже этого файла. Ищем через /root.

const VALLEY_PATH := "res://world/valley/valley.tscn"

var _world: Node
var _bus: Node
var _failures := 0
var _checks := 0


func _init() -> void:
	await process_frame

	print("=== Empire of Kvass :: step 2 tests ===")
	_world = root.get_node_or_null("WorldState")
	_bus = root.get_node_or_null("EventBus")
	if _world == null or _bus == null:
		printerr("RESULT: FAIL (автолоады WorldState/EventBus не найдены)")
		quit(1)
		return

	var packed: PackedScene = load(VALLEY_PATH)
	if packed == null:
		printerr("RESULT: FAIL (не загрузилась %s)" % VALLEY_PATH)
		quit(1)
		return

	var valley: Node = packed.instantiate()
	if valley == null:
		printerr("RESULT: FAIL (valley.tscn не инстанцируется)")
		quit(1)
		return
	root.add_child(valley)
	await process_frame
	await process_frame

	_test_scene(valley)
	_test_player(valley)
	_test_carry(valley)
	_test_take_from_inventory(valley)
	_test_radio(valley)
	await _test_bed(valley)
	await _test_ui(valley)
	await _test_pause_menu(valley)

	print("\n--- итог: %d проверок, %d падений ---" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: PASS")
		quit(0)
	else:
		printerr("RESULT: FAIL")
		quit(1)


# ---------------------------------------------------------------------------
# Сцена и окружение
# ---------------------------------------------------------------------------

func _test_scene(valley: Node) -> void:
	print("\n[Сцена долины]")
	_check(valley.get_node_or_null("WorldEnvironment") is WorldEnvironment, "есть WorldEnvironment")
	_check(valley.get_node_or_null("Sun") is DirectionalLight3D, "есть Sun (DirectionalLight3D)")
	_check(valley.get_node_or_null("Player") != null, "есть Player")
	_check(valley.get_node_or_null("HUD") != null, "есть HUD")
	_check(valley.get_node_or_null("PauseMenu") != null, "есть PauseMenu")
	_check(valley.get_node_or_null("PorchRadio") != null, "есть PorchRadio")
	_check(valley.get_node_or_null("Bed") != null, "есть Bed")

	var sun := valley.get_node_or_null("Sun") as DirectionalLight3D
	_check(sun != null and sun.light_energy > 0.2, "солнце светит днём (energy > 0.2)")

	# Геометрия собрана батчами: несколько MergedGeometry-мешей + 5 MultiMesh.
	var merged := valley.get_node_or_null("ValleyBuilder/MergedGeometry")
	_check(merged != null, "ValleyBuilder собрал MergedGeometry")
	if merged != null:
		var batch_count := 0
		var triangles := 0
		for child in merged.get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).mesh != null:
				batch_count += 1
				var mesh: Mesh = (child as MeshInstance3D).mesh
				for surface in range(mesh.get_surface_count()):
					triangles += int(mesh.surface_get_array_len(surface) / 3)
		_check(batch_count > 0 and batch_count <= 24, "батчей статики %d (<= 24)" % batch_count)
		_check(triangles < 30000, "треугольников статики %d (< 30000)" % triangles)
		print("  // статика: %d батчей, %d треугольников" % [batch_count, triangles])

	# Лес — MultiMesh-чанки Pines_ix_iz / Oaks_… / Birches_… (квадранты по XZ):
	# у каждого одна поверхность (1 draw call на чанк), а невидимые четверти
	# отсекаются камерой по AABB чанка.
	var forest_chunks := 0
	var forest_counts := {}
	var forest_bad: Array[String] = []
	for child in valley.get_node("ValleyBuilder").get_children():
		if child is MultiMeshInstance3D and (child as MultiMeshInstance3D).multimesh != null:
			var mm := child as MultiMeshInstance3D
			var nm := String(child.name)
			var kind := nm.get_slice("_", 0)
			var mesh: Mesh = mm.multimesh.mesh
			if not ["Pines", "Oaks", "Birches"].has(kind) or mesh == null \
					or mesh.get_surface_count() != 1:
				forest_bad.append(nm)
				continue
			forest_chunks += 1
			forest_counts[kind] = int(forest_counts.get(kind, 0)) + mm.multimesh.instance_count
	_check(forest_chunks >= 3, "лес — MultiMesh-чанки (ель, дуб, берёза): %d шт." % forest_chunks)
	_check(forest_bad.is_empty(), "все лесные MultiMesh — чанки Pines/Oaks/Birches с одной поверхностью %s" % str(forest_bad))
	# Берёзы обязаны быть: без них лес остаётся из елей и дубов, а тёплой
	# жёлто-зелёной листвы в нём нет (см. BIRCH_COUNT).
	for kind in ["Pines", "Oaks", "Birches"]:
		_check(int(forest_counts.get(kind, 0)) > 0, "лес: %s не пуст" % kind)
	print("  // лес: ели %d, дубы %d, берёзы %d (чанков %d)" % [
		int(forest_counts.get("Pines", 0)), int(forest_counts.get("Oaks", 0)),
		int(forest_counts.get("Birches", 0)), forest_chunks])
	_check(valley.get_node_or_null("ValleyBuilder/MountainRing") is MeshInstance3D,
		"горный хребет — цельный меш MountainRing")

	var colliders := valley.get_node_or_null("ValleyBuilder/TerrainCollision")
	_check(colliders != null, "есть TerrainCollision (статичные коллайдеры)")
	if colliders != null:
		_check(colliders.get_child_count() >= 50,
			"коллайдеров мира: %d (>= 50)" % colliders.get_child_count())

	# Маркеры зон и станций Степана на месте.
	_check(valley.get_node_or_null("ValleyBuilder/plot_01") != null, "маркер plot_01")
	_check(valley.get_node_or_null("ValleyBuilder/plot_06") != null, "маркер plot_06")
	_check(valley.get_node_or_null("ValleyBuilder/npc_stepan") != null, "маркер npc_stepan")
	for branch in ["oven", "boiler", "barrel", "bottling", "labels"]:
		var station_id := "stepan_%s_01" % branch
		_check(valley.get_node_or_null("ValleyBuilder/%s" % station_id) != null,
			"маркер станции %s" % station_id)

	var interactables := get_nodes_in_group("interactable")
	_check(interactables.size() >= 2, "в группе interactable >= 2 объектов (%d)" % interactables.size())

	# Фаза 2.2: Игнат — источник чертежа мешалки, Нина чертежей не даёт.
	var ignat := valley.get_node_or_null("ValleyBuilder/MasterIgnat")
	_check(ignat != null and String(ignat.get("grants_machine_id")) == "auto_stirrer",
		"Мастер Игнат отдаёт чертёж мешалки (grants_machine_id = auto_stirrer)")
	var nina := valley.get_node_or_null("ValleyBuilder/BabaNina")
	_check(nina != null and String(nina.get("grants_machine_id")).is_empty(),
		"Баба Нина чертежей не раздаёт")


# ---------------------------------------------------------------------------
# Игрок
# ---------------------------------------------------------------------------

func _test_player(valley: Node) -> void:
	print("\n[Игрок]")
	var player := valley.get_node_or_null("Player")
	_check(player is CharacterBody3D, "Player — CharacterBody3D")
	if player == null:
		return

	var head := player.get_node_or_null("Head")
	_check(head != null and is_equal_approx(head.position.y, 1.65), "камера на высоте ~1.65 м")
	_check(player.get_node_or_null("Head/Camera3D") is Camera3D, "Camera3D первого лица")
	_check(player.get_node_or_null("Head/Camera3D") in get_nodes_in_group("game_camera"),
		"камера в группе game_camera (пресеты графики её видят)")

	var ray := player.get_node_or_null("Head/Camera3D/InteractRay") as RayCast3D
	_check(ray != null, "есть RayCast3D взаимодействия")
	if ray != null:
		_check(is_equal_approx(absf(ray.target_position.z), 3.6), "луч длиной 3.6 м")
		_check(ray.collide_with_bodies and ray.collide_with_areas, "луч ловит тела и области")

	var carry := player.get_node_or_null("CarryComponent")
	_check(carry != null, "есть CarryComponent")
	if carry != null:
		_check(carry.get_node_or_null("CarriedVisual") != null, "у ноши есть визуальный узел")

	# Блокировка управления не должна ронять игрока (в headless курсор не трогаем).
	player.set_input_locked(true)
	_check(bool(player.get("input_locked")), "set_input_locked(true) выставляет флаг")
	player.set_input_locked(false)
	_check(not bool(player.get("input_locked")), "set_input_locked(false) снимает флаг")

	var focus: Variant = player.call("get_focus_target")
	_check(focus == null, "без цели в перекрестье focus_target == null")


# ---------------------------------------------------------------------------
# Ноша
# ---------------------------------------------------------------------------

func _test_carry(valley: Node) -> void:
	print("\n[CarryComponent]")
	var player := valley.get_node_or_null("Player")
	if player == null:
		return
	var carry: Variant = player.get_node_or_null("CarryComponent")
	if carry == null:
		_check(false, "CarryComponent не найден")
		return

	_check(not bool(carry.call("is_carrying")), "руки пусты на старте")
	_check(is_equal_approx(float(carry.call("get_speed_multiplier")), 1.0), "скорость без ноши 1.0")

	_check(bool(carry.call("pick_up", "rye_grain")), "pick_up(rye_grain)")
	_check(is_equal_approx(float(carry.call("get_speed_multiplier")), 0.75), "с ношей скорость 0.75")
	_check(not bool(carry.call("is_carrying_heavy")), "rye_grain не считается тяжёлым")
	var taken: String = carry.call("consume_carried")
	_check(taken == "rye_grain", "consume_carried() вернул rye_grain")
	_check(not bool(carry.call("is_carrying")), "после consume_carried руки пусты")

	_check(bool(carry.call("pick_up", "water_bucket")), "pick_up(water_bucket)")
	_check(bool(carry.call("is_carrying_heavy")), "water_bucket — тяжёлый")
	_check(is_equal_approx(float(carry.call("get_speed_multiplier")), 0.75),
		"с ведром скорость 0.75")
	_check(not bool(carry.call("pick_up", "wort_bucket")), "второй предмет взять нельзя")

	# [F] освобождает руки, а предмет остаётся в мире физическим PhysProp —
	# «невидимого рюкзака» больше нет.
	var bucket_before := int(_world.get_item_count("water_bucket"))
	var props_before: Array = _props()
	carry.call("drop_carry")
	_check(not bool(carry.call("is_carrying")), "drop_carry очищает руки")
	_check(int(_world.get_item_count("water_bucket")) == bucket_before,
		"вылитое ведро воды не появляется в инвентаре")
	var dropped_water: Array = _new_props(props_before)
	_check(dropped_water.size() == 1
		and String(dropped_water[0].get("item_id")) == "water_bucket",
		"drop_carry спавнит в мире PhysProp с item_id water_bucket (%d новых тел)" % dropped_water.size())
	for prop in dropped_water:
		prop.queue_free()

	_check(bool(carry.call("pick_up", "empty_bottle")), "pick_up(empty_bottle)")
	var bottle_before := int(_world.get_item_count("empty_bottle"))
	props_before = _props()
	carry.call("drop_carry")
	_check(not bool(carry.call("is_carrying")), "drop_carry лёгкого предмета очищает руки")
	_check(int(_world.get_item_count("empty_bottle")) == bottle_before,
		"лёгкий предмет при drop_carry не уходит в инвентарь")
	var dropped_bottle: Array = _new_props(props_before)
	_check(dropped_bottle.size() == 1
		and String(dropped_bottle[0].get("item_id")) == "empty_bottle",
		"drop_carry спавнит в мире PhysProp с item_id empty_bottle (%d новых тел)" % dropped_bottle.size())
	for prop in dropped_bottle:
		prop.queue_free()


## Взятие предмета из инвентаря в руку (остаток совместимости для станков):
## обмен с занятой рукой, отказы без потери предметов, [F] ставит предмет
## на землю физическим PhysProp, а не прячет его в инвентарь.
func _test_take_from_inventory(valley: Node) -> void:
	print("\n[Инвентарь -> руки]")
	var player := valley.get_node_or_null("Player")
	if player == null:
		return
	var carry: Variant = player.get_node_or_null("CarryComponent")
	if carry == null:
		_check(false, "CarryComponent не найден")
		return

	# Состояние инвентаря восстанавливаем в конце, чтобы не сломать _test_ui.
	var saved_inventory: Dictionary = (_world.inventory as Dictionary).duplicate()
	var saved_hands_empty := not bool(carry.call("is_carrying"))
	_world.inventory = {}
	_world.apply_intent({"action": "add_item", "item_id": "rye_grain", "qty": 2})
	_world.apply_intent({"action": "add_item", "item_id": "empty_bottle", "qty": 1})

	_check(saved_hands_empty, "перед тестом руки пусты")
	_check(String(carry.call("take_from_inventory", "rye_grain")) == "",
		"взять rye_grain из инвентаря в пустые руки")
	_check(String(carry.get("carried_item_id")) == "rye_grain", "в руках rye_grain")
	_check(_world.get_item_count("rye_grain") == 1, "из инвентаря списан ровно 1 rye_grain")

	# Предмета нет в инвентаре: отказ, руки и инвентарь не меняются.
	var err := String(carry.call("take_from_inventory", "wort_bucket"))
	_check(err == "no_item", "нет предмета в инвентаре -> no_item (%s)" % err)
	_check(String(carry.get("carried_item_id")) == "rye_grain", "при отказе руки не потеряли rye_grain")
	_check(_world.get_item_count("rye_grain") == 1, "при отказе инвентарь не изменился")

	# Обмен с занятой рукой: rye_grain возвращается в инвентарь, в руках empty_bottle.
	_check(String(carry.call("take_from_inventory", "empty_bottle")) == "",
		"обмен: взять empty_bottle при занятых руках")
	_check(String(carry.get("carried_item_id")) == "empty_bottle", "после обмена в руках empty_bottle")
	_check(_world.get_item_count("rye_grain") == 2, "обмен: rye_grain вернулся в инвентарь (всего 2)")
	_check(_world.get_item_count("empty_bottle") == 0, "обмен: empty_bottle из инвентаря списан")

	# [F] с лёгким предметом из руки — физический проп в мире, не «рюкзак».
	var props_before: Array = _props()
	carry.call("drop_carry")
	_check(not bool(carry.call("is_carrying")), "[F] освобождает руки")
	_check(_world.get_item_count("empty_bottle") == 0,
		"[F]: empty_bottle не появляется в инвентаре")
	var dropped_light: Array = _new_props(props_before)
	_check(dropped_light.size() == 1
		and String(dropped_light[0].get("item_id")) == "empty_bottle",
		"[F]: empty_bottle остался в мире PhysProp'ом (%d новых тел)" % dropped_light.size())
	for prop in dropped_light:
		prop.queue_free()

	# Ведро из инвентаря: [F] ставит его на землю, а не выливает и не «прячет».
	_check(String(carry.call("take_from_inventory", "water_bucket")) == "no_item",
		"ведра нет в инвентаре -> no_item")
	_world.apply_intent({"action": "add_item", "item_id": "water_bucket", "qty": 1})
	_check(String(carry.call("take_from_inventory", "water_bucket")) == "",
		"взять water_bucket из инвентаря в руки")
	_check(_world.get_item_count("water_bucket") == 0, "ведро списано из инвентаря")
	props_before = _props()
	carry.call("drop_carry")
	_check(not bool(carry.call("is_carrying")), "[F] с ведром освобождает руки")
	_check(_world.get_item_count("water_bucket") == 0,
		"[F] с ведром из инвентаря не кладёт его обратно в инвентарь")
	var dropped_bucket: Array = _new_props(props_before)
	_check(dropped_bucket.size() == 1
		and String(dropped_bucket[0].get("item_id")) == "water_bucket",
		"[F] с ведром спавнит в мире PhysProp water_bucket (%d новых тел)" % dropped_bucket.size())
	for prop in dropped_bucket:
		prop.queue_free()

	# Отказ при взятии не должен терять предмет в руках или инвентарь:
	# ведра нет в инвентаре -> no_item, ноша в руках остаётся, зерно не тронуто.
	carry.call("pick_up", "rye_grain")
	_check(String(carry.call("take_from_inventory", "water_bucket")) == "no_item",
		"нет в инвентаре -> отказ (no_item)")
	_check(String(carry.get("carried_item_id")) == "rye_grain",
		"предмет остался в руках после отказа")
	_check(_world.get_item_count("rye_grain") == 2, "инвентарь не потерял rye_grain")

	# Возврат состояния: руки пусты, инвентарь как был.
	carry.call("consume_carried")
	_world.inventory = saved_inventory


# ---------------------------------------------------------------------------
# Радио
# ---------------------------------------------------------------------------

func _test_radio(valley: Node) -> void:
	print("\n[PorchRadio]")
	var radio := valley.get_node_or_null("PorchRadio")
	if radio == null:
		_check(false, "PorchRadio не найден")
		return

	_check(radio.is_in_group("interactable"), "радио в группе interactable")
	_check(radio is StaticBody3D, "радио — StaticBody3D (ловится рейкастом)")
	_check(radio.get_node_or_null("AudioStreamPlayer3D") is AudioStreamPlayer3D,
		"есть AudioStreamPlayer3D")
	_check(radio.get_node_or_null("Lamp") is MeshInstance3D, "есть лампочка-индикатор")

	var was_on := bool((_world.radio as Dictionary)["on"])
	_check(not was_on, "радио выключено на старте")

	var prompt_off := String(radio.call("get_prompt", null))
	_check(prompt_off.contains("Включить"), "подсказка выключенного радио: '%s'" % prompt_off)

	radio.call("interact", null)
	_check(bool((_world.radio as Dictionary)["on"]), "interact() включает радио")
	var prompt_on := String(radio.call("get_prompt", null))
	_check(prompt_on.contains("Выключить"), "подсказка включённого радио: '%s'" % prompt_on)
	var alt := String(radio.call("get_alt_prompt", null))
	_check(alt.contains("Волна"), "alt-подсказка называет волну: '%s'" % alt)

	var track_before := int((_world.radio as Dictionary)["track_index"])
	radio.call("alt_interact", null)
	_check(int((_world.radio as Dictionary)["track_index"]) == (track_before + 1) % 3,
		"alt_interact() переключает волну")

	radio.call("interact", null)
	_check(not bool((_world.radio as Dictionary)["on"]), "повторный interact() выключает радио")


# ---------------------------------------------------------------------------
# Кровать
# ---------------------------------------------------------------------------

func _test_bed(valley: Node) -> void:
	print("\n[Bed]")
	var bed := valley.get_node_or_null("Bed")
	if bed == null:
		_check(false, "Bed не найден")
		return

	_check(bed.is_in_group("interactable"), "кровать в группе interactable")
	var prompt := String(bed.call("get_prompt", null))
	_check(prompt.contains("спать"), "подсказка кровати: '%s'" % prompt)

	var notifications := []
	# Через имя сигнала: у типизированного Node поле "notification" — это метод Object,
	# а не сигнал EventBus, поэтому прямое обращение здесь не компилируется.
	_bus.connect("notification", func(text: String) -> void: notifications.append(text))

	var day_before := int(_world.day)
	bed.call("interact", null)
	await process_frame
	_check(int(_world.day) == day_before + 1,
		"сон увеличивает день: %d -> %d" % [day_before, int(_world.day)])
	# Долина тикает время каждый кадр, поэтому допускаем пару игровых секунд.
	_check(absf(float(_world.time_of_day) - 0.30) < 0.01, "после сна время 07:12")
	var found := false
	for text in notifications:
		if String(text).contains("Наступило утро"):
			found = true
	_check(found, "сон шлёт уведомление о наступлении утра")


# ---------------------------------------------------------------------------
# HUD
# ---------------------------------------------------------------------------

func _test_ui(valley: Node) -> void:
	print("\n[HUD]")
	var hud := valley.get_node_or_null("HUD")
	if hud == null:
		_check(false, "HUD не найден")
		return

	for path in [
		"Root/Crosshair", "Root/PromptLabel", "Root/AltPromptLabel",
		"Root/StatsBox/DayLabel", "Root/StatsBox/TimeLabel",
		"Root/StatsBox/MoneyLabel", "Root/StatsBox/DebtLabel",
		"Root/PerfBox", "Root/Notifications", "Root/QuestLabel",
		"Root/CarriedLabel", "Root/FadeRect",
	]:
		_check(hud.get_node_or_null(path) != null, "HUD.%s" % path)

	# Панели инвентаря в HUD больше нет: предметы живут в мире и в руках.
	_check(hud.get_node_or_null("Root/InventoryPanel") == null,
		"в HUD нет Root/InventoryPanel")
	_check(not bool(hud.call("is_inventory_open")), "is_inventory_open() == false")

	var day_label := hud.get_node_or_null("Root/StatsBox/DayLabel") as Label
	_check(day_label != null and day_label.text.contains("День"), "строка дня заполнена: '%s'" % (day_label.text if day_label else ""))
	var money_label := hud.get_node_or_null("Root/StatsBox/MoneyLabel") as Label
	_check(money_label != null and money_label.text.contains("₽"), "строка денег с ₽")

	# Бейдж ноши: читает CarryComponent игрока, поэтому проверяем на живых руках.
	var player := valley.get_node_or_null("Player")
	var carry: Variant = player.get_node_or_null("CarryComponent") if player != null else null
	var carried_label := hud.get_node_or_null("Root/CarriedLabel") as Label
	_check(carry != null and carried_label != null, "есть CarryComponent и CarriedLabel")
	if carry != null and carried_label != null:
		_check(not bool(carry.call("is_carrying")), "перед проверкой бейджа руки пусты")
		await process_frame
		_check(carried_label.text.is_empty(),
			"пустые руки — бейдж ноши пуст: '%s'" % carried_label.text)

		_check(bool(carry.call("pick_up", "rye_grain")), "взять rye_grain для бейджа")
		await process_frame
		var display_name := String(carry.call("get_carried_display_name"))
		_check(carried_label.text.contains(display_name),
			"бейдж показывает предмет в руках: '%s'" % carried_label.text)
		_check(carried_label.text.contains("[F]"),
			"бейдж напоминает про [F] оставить")

		carry.call("consume_carried")
		await process_frame
		_check(carried_label.text.is_empty(),
			"после освобождения рук бейдж снова пуст: '%s'" % carried_label.text)

	# Затемнение экрана (сон) — узел есть и скрыт в покое.
	var fade := hud.get_node_or_null("Root/FadeRect") as ColorRect
	_check(fade != null and not fade.visible, "FadeRect скрыт вне сна")


# ---------------------------------------------------------------------------
# Меню паузы
# ---------------------------------------------------------------------------

func _test_pause_menu(valley: Node) -> void:
	print("\n[PauseMenu]")
	var menu := valley.get_node_or_null("PauseMenu")
	if menu == null:
		_check(false, "PauseMenu не найден")
		return

	_check(not (menu as Control).visible, "меню паузы скрыто на старте")
	for path in [
		"Panel/Margin/VBox/ResumeButton", "Panel/Margin/VBox/SaveButton",
		"Panel/Margin/VBox/LoadButton", "Panel/Margin/VBox/PresetRow/LowButton",
		"Panel/Margin/VBox/PresetRow/MediumButton", "Panel/Margin/VBox/PresetRow/HighButton",
		"Panel/Margin/VBox/VsyncButton", "Panel/Margin/VBox/FpsLimitButton",
		"Panel/Margin/VBox/QuitButton",
	]:
		_check(menu.get_node_or_null(path) is Button, "PauseMenu.%s" % path)

	menu.call("open")
	_check((menu as Control).visible, "open() показывает меню")
	_check(paused, "open() ставит дерево на паузу")
	await process_frame
	menu.call("close")
	_check(not (menu as Control).visible, "close() скрывает меню")
	_check(not paused, "close() снимает паузу")


# ---------------------------------------------------------------------------
# Хелперы
# ---------------------------------------------------------------------------

## Тела PhysProp, которые сейчас в мире (группу ставит сам PhysProp в _ready()).
## Уже удаляемые узлы не считаем: queue_free() срабатывает отложенно.
func _props() -> Array:
	var out: Array = []
	for node in get_nodes_in_group("phys_prop"):
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			out.append(node)
	return out


## Тела, появившиеся после снимка _props(): так проверяем, что [F]/бросок
## действительно заспавнил физический предмет, а не «спрятал» его в инвентарь.
func _new_props(before: Array) -> Array:
	var out: Array = []
	for node in _props():
		if not before.has(node):
			out.append(node)
	return out


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  [PASS] %s" % message)
	else:
		_failures += 1
		printerr("  [FAIL] %s" % message)
