extends SceneTree
## Headless-тесты 3D-процесса «Упаковка дюжины» (PackingDozenMinigame) у
## упаковщика хутора (crate_packer) и у пикапа.
##
## Проверяют контракт MinigameBase/3D, 3D-ящик 4×3 (12 слотов), прицел и ввод
## ЛКМ/Q, высокую/низкую бутылку (средний ряд / края), возврат ПКМ/X/Backspace
## и 3D-кнопкой, качество 1.0/0.6, автоконец, таймер 45 с у станка и вдали,
## взрыв/поломку/ремонт 1 доска + 1 верёвка у crate_packer, сохранение поломки,
## отмену Esc (у станка / вдали), блокировку второго станка, headless
## auto_result, а также интеграцию с hutor_station и pickup_truck.
## Запуск (из корня проекта):
##   godot --headless --path . --script res://tests/minigame_packing_3d.gd

const DT := 1.0 / 60.0
const TINY := 0.0001

const STATION_ID := "hutor_pack_01"
const STATION_POS := Vector3(54.8, 0.0, 24.4)
const PLAYER_HOME := Vector3(54.8, 0.0, 26.0)
const TRUCK_POS := Vector3(90.0, 0.0, 60.0)
const TRUCK_PLAYER_HOME := Vector3(90.0, 0.0, 61.6)

var _hutor_script = null
var _packing_script = null
var _truck_script = null
var _item_access = null
var _ws: Node = null
var _bus = null

var _checks := 0
var _fails := 0

var _world: Node3D
var _layer: Node
var _player: Node3D
var _head: Node3D
var _camera: Camera3D
var _station: Node3D
var _truck: Node3D = null
var _carry: Node
var _game = null
var _snapshot: Dictionary = {}

var _fin_results: Array = []
var _fin_count := 0
var _cancel_count := 0
var _broken_infos: Array = []
var _notifications: Array[String] = []
var _sim := 0.0


func _init() -> void:
	await process_frame
	print("=== Empire of Kvass :: minigame_packing_3d (упаковка дюжины) ===")
	_ws = root.get_node_or_null("WorldState")
	_bus = root.get_node_or_null("EventBus")
	if _ws == null or _bus == null:
		printerr("RESULT: FAIL (автолоады WorldState/EventBus не найдены)")
		quit(1)
		return
	_hutor_script = load("res://stations/hutor/hutor_station.gd")
	_packing_script = load("res://ui/minigames/packing_dozen_minigame.gd")
	_truck_script = load("res://entities/vehicle/pickup_truck.gd")
	_item_access = load("res://core/item_access.gd")
	if _hutor_script == null or _packing_script == null or _truck_script == null or _item_access == null:
		printerr("RESULT: FAIL (не загрузились скрипты упаковщика/упаковки/пикапа/ItemAccess)")
		quit(1)
		return
	_snapshot = (_ws.call("to_dict") as Dictionary).duplicate(true)
	_bus.connect("notification", _on_notification)
	await _boot_fixture()
	await _test_contract_and_open()
	await _test_all_correct_quality_1()
	await _test_all_wrong_quality_06()
	await _test_undo_controls()
	await _test_away_and_timeout_near()
	await _test_explosion_quality_far_and_repair()
	await _test_explosion_timeout_far_and_persist()
	await _test_cancel_esc_near_far()
	await _test_block_second_station()
	await _test_headless_auto_result()
	await _test_pickup_truck_integration()
	_cleanup()
	print("--- Итог: %d проверок, %d провалов ---" % [_checks, _fails])
	print("RESULT: %s" % ("PASS" if _fails == 0 else "FAIL"))
	quit(0 if _fails == 0 else 1)


# ---------------------------------------------------------------------------
# Фикстура: мир, упаковщик хутора, игрок с камерой и руками, слой мини-игр
# ---------------------------------------------------------------------------

func _boot_fixture() -> void:
	# Собранный упаковщик упаковывал бы сразу, без мини-игры — снимаем.
	var built: Array = _ws.get("machines_built")
	built.erase("crate_packer")

	_world = Node3D.new()
	_world.name = "Packing3dTestWorld"
	root.add_child(_world)

	_layer = Node.new()
	_layer.name = "Packing3dTestLayer"
	_layer.add_to_group("minigame_layer")
	root.add_child(_layer)

	_player = Node3D.new()
	_player.name = "Packing3dTestPlayer"
	_player.add_to_group("player")
	_player.position = PLAYER_HOME
	_carry = load("res://entities/player/carry_component.gd").new()
	_carry.name = "CarryComponent"
	_player.add_child(_carry)
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0.0, 1.65, 0.0)
	_player.add_child(_head)
	_camera = Camera3D.new()
	_camera.name = "Camera3D"
	_camera.current = true
	_camera.fov = 72.0
	_head.add_child(_camera)
	_world.add_child(_player)

	_station = _hutor_script.new() as Node3D
	_station.name = "HutorPacker"
	_station.set("kind", "crate_packer")
	_station.set("station_id", STATION_ID)
	_station.set("station_name", "Упаковщик «Дюжина»")
	_station.position = STATION_POS
	_world.add_child(_station)
	await process_frame
	await process_frame


func _on_notification(text: String) -> void:
	_notifications.append(text)


func _check(cond: bool, label: String, detail: String = "") -> bool:
	_checks += 1
	if cond:
		print("  [PASS] %s" % label)
		return true
	_fails += 1
	print("  [FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	return false


func _on_finished(result: Dictionary) -> void:
	_fin_count += 1
	_fin_results.append(result.duplicate(true))


func _on_cancelled() -> void:
	_cancel_count += 1


func _on_broken(info: Dictionary) -> void:
	_broken_infos.append(info.duplicate(true))


func _free_game() -> void:
	if _game != null and is_instance_valid(_game):
		if bool(_game.call("is_open")):
			_game.call("cancel")
		_game.free()
	_game = null


func _reset_signals() -> void:
	_fin_results.clear()
	_fin_count = 0
	_cancel_count = 0
	_broken_infos.clear()
	_notifications.clear()
	_sim = 0.0


func _reset_player(home: Vector3) -> void:
	_player.global_position = home
	_player.rotation = Vector3.ZERO
	_head.rotation = Vector3.ZERO
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")


## Начать процесс через ту же обвязку станции, что и interact(), но минуя
## headless-ветку skip_in_headless/auto_result — механика идёт по-настоящему.
func _start_game(label: String):
	await process_frame
	_free_game()
	_reset_signals()
	_reset_player(PLAYER_HOME)
	# Ровно 12 бутылок классики у упаковщика, без готовых ящиков.
	_item_access.consume_near(self, _station.global_position, "bottle_kvass_classic", 999)
	_item_access.consume_near(self, _station.global_position, "crate_classic", 999)
	_item_access.give_near(self, _station.global_position, "bottle_kvass_classic", 12, true)
	if not bool(_ws.call("try_claim", STATION_ID, 0)):
		_check(false, "%s: лок упаковщика не взят" % label)
		return null
	var game = _station.call("_build_minigame", _player)
	if game == null:
		_check(false, "%s: _build_minigame не создал игру" % label)
		return null
	game.finished.connect(_on_finished)
	game.cancelled.connect(_on_cancelled)
	game.broken.connect(_on_broken)
	game.finished.connect(Callable(_station, "_on_minigame_finished"))
	game.cancelled.connect(Callable(_station, "_on_minigame_cancelled"))
	game.broken.connect(Callable(_station, "_on_minigame_broken"))
	game.tree_exited.connect(Callable(_station, "_on_minigame_tree_exited"))
	_station.set("_busy", true)
	_station.set("_minigame", game)
	_layer.add_child(game)
	game.open(_station.call("_make_context", _player))
	game.set_process(false)
	_game = game
	return game


func _tick(dt: float = DT) -> void:
	if _game == null or not is_instance_valid(_game):
		return
	if not bool(_game.call("is_open")):
		return
	_sim += dt
	_game.call("_process", dt)


func _ticks(count: int, dt: float = DT) -> void:
	for _i in count:
		if _game == null or not is_instance_valid(_game) or not bool(_game.call("is_open")):
			return
		_tick(dt)


func _look_at_world(target: Vector3) -> void:
	var cam_pos := _player.global_position + Vector3(0.0, 1.65, 0.0)
	var d := target - cam_pos
	_player.rotation.y = atan2(-d.x, -d.z)
	_head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func _aim_at(world_target: Vector3) -> void:
	_look_at_world(world_target)
	_tick(TINY)


func _aim_local(local: Vector3) -> void:
	_aim_at(_station.to_global(local))


func _aim_slot(slot: int) -> void:
	_aim_local(_game.call("slot_target_local", slot))


func _aim_undo() -> void:
	_aim_local(_game.call("undo_target_local"))


func _aim_sky() -> void:
	# В небо: ни один слот/кнопка не под прицелом.
	_player.rotation.y = PI
	_head.rotation.x = PI * 0.5 - 0.01
	_tick(TINY)


func _mouse(button: int, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = Vector2(640.0, 360.0)
	ev.global_position = ev.position
	if _game != null and is_instance_valid(_game):
		_game.call("_unhandled_input", ev)


func _click_left() -> void:
	_mouse(MOUSE_BUTTON_LEFT, true)
	_mouse(MOUSE_BUTTON_LEFT, false)


func _click_right() -> void:
	_mouse(MOUSE_BUTTON_RIGHT, true)
	_mouse(MOUSE_BUTTON_RIGHT, false)


func _key(code: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	ev.echo = false
	if _game != null and is_instance_valid(_game):
		_game.call("_unhandled_input", ev)


func _press_key(code: int) -> void:
	_key(code, true)
	_key(code, false)


func _press_escape() -> void:
	_press_key(KEY_ESCAPE)


func _game_closed() -> bool:
	return _game == null or not is_instance_valid(_game) or not bool(_game.call("is_open"))


func _game_val(name: String):
	if _game == null or not is_instance_valid(_game):
		return null
	return _game.get(name)


func _placed() -> Array:
	var arr = _game_val("_placed")
	return arr if arr is Array else []


func _queue() -> Array:
	var arr = _game_val("_queue")
	return arr if arr is Array else []


func _set_queue(tall_flags: Array) -> void:
	var q := _queue()
	for i in mini(tall_flags.size(), q.size()):
		q[i] = bool(tall_flags[i])
	_game.call("_refresh_hand")
	_game.call("_refresh_pads")


## Ожидаемое качество по фактическим _placed и _queue (независимо от игры).
func _expected_quality() -> float:
	var placed := _placed()
	var queue := _queue()
	if placed.is_empty():
		return 0.0
	var total := 0.0
	for i in placed.size():
		var row := floori(float(int(placed[i])) / 4.0)
		var tall := bool(queue[i])
		total += 1.0 if ((row == 1) == tall) else 0.6
	return total / float(placed.size())


## Слот, подходящий бутылке в руках (высокая — средний ряд, низкая — края).
func _correct_slot(index: int) -> int:
	var tall := bool(_queue()[index])
	var taken := _placed()
	if tall:
		for col in 4:
			var s := 4 + col
			if not taken.has(s):
				return s
	else:
		for s in [0, 1, 2, 3, 8, 9, 10, 11]:
			if not taken.has(s):
				return s
	return -1


## Слот, НЕ подходящий бутылке в руках (для проверки качества 0.6).
func _wrong_slot(index: int) -> int:
	var tall := bool(_queue()[index])
	var taken := _placed()
	if tall:
		for s in [0, 1, 2, 3, 8, 9, 10, 11]:
			if not taken.has(s):
				return s
	else:
		for s in [4, 5, 6, 7]:
			if not taken.has(s):
				return s
	return -1


## Поставить бутылку из рук прицелом в слот и ЛКМ (как игрок).
func _click_slot(slot: int) -> void:
	_aim_slot(slot)
	if _game != null and is_instance_valid(_game) and bool(_game.call("is_open")):
		_click_left()


func _start_truck_game() -> Node:
	# То же, что PickupTruck._open_packing(), но без headless-ветки.
	var truck: Node3D = _truck
	_free_game()
	_reset_signals()
	_reset_player(TRUCK_PLAYER_HOME)
	var game = _packing_script.new()
	game.name = "PickupPackingDozen"
	game.finished.connect(Callable(truck, "_on_packing_finished"))
	game.cancelled.connect(Callable(truck, "_on_packing_cancelled"))
	game.broken.connect(Callable(truck, "_on_packing_cancelled"))
	game.finished.connect(_on_finished)
	game.cancelled.connect(_on_cancelled)
	game.broken.connect(_on_broken)
	truck.set("_packing", game)
	_layer.add_child(game)
	game.open({
		"title": "Упаковка дюжины",
		"station_name": "Упаковка дюжины",
		"station": truck,
		"time_limit": 45.0,
	})
	game.set_process(false)
	_game = game
	return game


func _aim_truck_local(local: Vector3) -> void:
	_aim_at(_truck.to_global(local))


# ---------------------------------------------------------------------------
# A. Контракт MinigameBase и открытие у упаковщика
# ---------------------------------------------------------------------------

func _test_contract_and_open() -> void:
	print("[A. Контракт и открытие 3D-процесса упаковки]")
	var fresh = _packing_script.new()
	_check(fresh is MinigameBase, "PackingDozenMinigame — наследник MinigameBase")
	_check(fresh is Minigame3DBase, "PackingDozenMinigame — 3D-процесс (Minigame3DBase)")
	_check(bool(fresh.call("skip_in_headless")), "skip_in_headless() = true (headless идёт через auto_result)")
	var auto: Dictionary = fresh.call("auto_result")
	_check(String(auto.get("value", "")) == "ok" and absf(float(auto.get("quality", 0.0)) - 0.8) < 0.001,
		"auto_result() = {value: ok, quality: 0.8}", str(auto))
	_check(absf(float(_packing_script.TIME_LIMIT) - 45.0) < 0.001,
		"TIME_LIMIT = 45 с (станция берёт лимит из скрипта)")
	fresh.free()

	var game = await _start_game("contract")
	if game == null:
		return
	_check(Minigame3DBase.active() == game, "Minigame3DBase.active() возвращает открытый процесс")
	_check(MinigameBase.any_overlay_open(self), "any_overlay_open() видит 3D-процесс")
	_check(game.is_in_group(MinigameBase.OVERLAY_GROUP), "игра в группе ui_overlay")
	_check(_player.get("input_locked") != true, "игрок НЕ заблокирован (камера от первого лица)")
	_check(bool(_ws.call("is_station_locked", STATION_ID)), "упаковщик занят локом WorldState")
	_check(game.get("station") == _station, "context.station = станок в мире")
	_check(String(game.get("title")) == "Упаковка дюжины", "заголовок из контекста станции: «Упаковка дюжины»",
		String(game.get("title")))
	_check(String(game.context.get("sort", "")) == "classic", "контекст станции несёт сорт дюжины",
		str(game.context.get("sort", "")))
	_check(absf(float(game.get("time_limit")) - 45.0) < 0.01 and absf(float(game.get("time_left")) - 45.0) < 0.01,
		"таймер стартует с 45 с")
	var root_3d: Node = _station.get_node_or_null("Minigame3DWorld")
	_check(root_3d != null and root_3d.get_meta(Minigame3DBase.META_WORLD, false),
		"3D-объекты процесса живут на станке (Minigame3DWorld)")
	var crate_root := game.get("_crate_root") as Node3D
	_check(crate_root != null and crate_root.get_parent() == root_3d, "процедурный ящик — на мире станка")
	_check((game.get("_crate_pos") as Vector3).is_equal_approx(_packing_script.STATION_CRATE_POS),
		"ящик стоит на столе перед станком", str(game.get("_crate_pos")))
	_check(root_3d.get_node_or_null("PackTable") != null, "стол под ящиком (процедурный)")
	_check(crate_root.get_node_or_null("CrateMesh") != null, "ящик 4×3 собран (дно/планки/стойки)")
	var pads: Array = game.get("_slot_pads")
	_check(pads.size() == 12, "у ящика 12 площадок-слотов", str(pads.size()))
	var all_visible := true
	for pad in pads:
		if pad == null or not (pad as MeshInstance3D).visible:
			all_visible = false
	_check(all_visible, "все 12 слотов пустые и видны")
	_check(_queue().size() == 12 and _placed().is_empty(), "очередь из 12 бутылок, ящик пуст")
	_check(is_zero_approx(float(game.call("_quality"))), "качество пустого ящика 0")
	var hand := game.get("_hand_node") as Node3D
	var hand_tall := bool(game.call("_hand_tall"))
	_check(hand != null and hand.get_parent() == crate_root, "бутылка «в руках» левитирует у ящика")
	_check(hand != null and String(hand.name).contains("PackBottleTall" if hand_tall else "PackBottleShort"),
		"модель бутылки в руках соответствует типу (высокая/низкая)", str(hand.name if hand != null else "null"))
	_check(game.get("_undo_node") != null, "3D-кнопка «Вернуть» справа от ящика")
	var hud: Dictionary = game.call("hud_state")
	_check(String(hud.get("title", "")) == "Упаковка дюжины", "HUD: название процесса")
	_check((hud.get("bars") as Array).size() == 2, "HUD: 2 шкалы (уложено/качество)")
	_check(String(hud.get("status", "")).contains("0 из 12"), "HUD: статус «Уложено 0 из 12»")
	var pin: Dictionary = game.call("pin_state")
	_check(String(pin.get("text", "")).contains("Упаковка дюжины") and String(pin.get("text", "")).contains("45"),
		"3D-бирка: название и таймер")
	_check((pin.get("anchor") as Vector3).distance_to(_station.to_global(Vector3(0.0, 1.0, 0.8))) < 1.2,
		"3D-бирка привязана к ящику")

	# Прицел: слоты и кнопка возврата.
	_aim_slot(0)
	_check(String(game.get("aimed_id")) == "slot_0", "прицел наведён на слот 0",
		"aimed=%s" % String(game.get("aimed_id")))
	var prompt0 := String(game.call("prompt_text"))
	_check(prompt0.contains("Поставить") and prompt0.contains("слот 1") and prompt0.contains("ЛКМ/Q"),
		"подсказка на слоте: [ЛКМ/Q] Поставить … в слот 1", prompt0)
	_aim_slot(4)
	_check(String(game.get("aimed_id")) == "slot_4", "прицел наведён на слот среднего ряда")
	var prompt4 := String(game.call("prompt_text"))
	_check(prompt4.contains("средний ряд") if hand_tall else prompt4.contains("край"),
		"подсказка слота называет ряд под тип бутылки", prompt4)
	_check((pads[4] as MeshInstance3D).material_override == game.get("_mat_pad_aim"),
		"слот под прицелом подсвечен")
	_aim_undo()
	_check(String(game.get("aimed_id")) == "undo", "прицел наведён на кнопку «Вернуть»")
	_check(String(game.call("prompt_text")) == "Возвращать нечего",
		"подсказка пустой кнопки возврата: «Возвращать нечего»", String(game.call("prompt_text")))
	# Подсветка подходящих слотов (бутылка в руках известна).
	_aim_sky()
	_check(String(game.get("aimed_id")) == "", "прицел в небе — мимо целей")
	var fit_ok := true
	var fit_count := 0
	for i in 12:
		var pad := pads[i] as MeshInstance3D
		if not pad.visible:
			fit_ok = false
			continue
		var row := floori(float(i) / 4.0)
		var fits := (row == 1) == hand_tall
		var want: Material = game.get("_mat_pad_fit") if fits else game.get("_mat_pad_dim")
		if fits:
			fit_count += 1
		if pad.material_override != want:
			fit_ok = false
	_check(fit_ok, "подходящие слоты подсвечены, неподходящие — тёмные")
	_check(fit_count == (4 if hand_tall else 8), "подходящих слотов под тип бутылки: %d" % fit_count)
	# Esc у станка — отмена, дюжина бутылок на месте.
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0 and _broken_infos.is_empty(),
		"Esc у станка: cancelled() один раз, finished()/broken() нет",
		"cancel=%d fin=%d broken=%d" % [_cancel_count, _fin_count, _broken_infos.size()])
	_check(Minigame3DBase.active() == null, "после отмены активного процесса нет")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "лок упаковщика снят после отмены")
	_check(not bool(_station.call("is_broken")), "после отмены упаковщик цел")
	await process_frame
	_check(_item_access.count_near(self, _station.global_position, "bottle_kvass_classic") == 12,
		"после отмены все 12 бутылок на месте",
		"бутылок: %d" % _item_access.count_near(self, _station.global_position, "bottle_kvass_classic"))


# ---------------------------------------------------------------------------
# B. Все 12 бутылок верно (ЛКМ/Q по слотам) → автоконец, качество 1.0
# ---------------------------------------------------------------------------

func _test_all_correct_quality_1() -> void:
	print("[B. Дюжина уложена верно → автоконец, качество 1.0]")
	var game = await _start_game("correct")
	if game == null:
		return
	# 4 высоких (средний ряд) + 8 низких (края) — идеальная раскладка достижима.
	_set_queue([true, false, false, true, false, false, true, false, false, true, false, false])
	for i in 12:
		var tall := bool(_queue()[i])
		var slot := _correct_slot(i)
		_check(slot >= 0, "для бутылки %d (%s) есть подходящий слот" % [i + 1, "высокая" if tall else "низкая"])
		# Заранее осматриваем слот (двигаем камеру), затем ставим ЛКМ.
		_aim_slot(slot)
		_check(String(game.get("aimed_id")) == "slot_%d" % slot,
			"прицел на слоте %d" % slot)
		_click_left()
		_check(_placed().size() == i + 1 and int(_placed()[i]) == slot,
			"бутылка %d легла в слот %d" % [i + 1, slot])
		_check(absf(float(game.call("_quality")) - _expected_quality()) < 0.0001,
			"качество после %d уложенных = %.2f" % [i + 1, _expected_quality()])
		if i < 11:
			var node := (game.get("_slot_nodes") as Array)[slot] as Node3D
			var want_name := "PackBottleTall" if tall else "PackBottleShort"
			_check(node != null and String(node.name).contains(want_name),
				"в слоте %d модель «%s»" % [slot, want_name], str(node.name if node != null else "null"))
			if i == 0:
				# Анимация укладки: бутылка летит из «рук» в слот.
				var target_local: Vector3 = game.call("_slot_local", slot)
				_check(node.position.distance_to(target_local) > 0.05, "в момент клика бутылка ещё не в слоте")
				_ticks(4)
				_check((game.get("_anims") as Array).size() == 1, "идёт анимация укладки")
				_ticks(30)
				_check((game.get("_anims") as Array).is_empty()
					and node.position.distance_to(target_local) < 0.001,
					"бутылка прилетела точно в слот (анимация завершена)")
			var pad := (game.get("_slot_pads") as Array)[slot] as MeshInstance3D
			_check(not pad.visible, "слот %d занят — площадка скрыта" % slot)
			_aim_sky()
			_aim_slot(slot)
			_check(String(game.get("aimed_id")) != "slot_%d" % slot, "занятый слот не цель прицела")
			_check((_game_val("_hand_node") as Node3D) != null, "следующая бутылка уже в руках")
	# 12-я: автоконец.
	_check(_fin_count == 1 and _cancel_count == 0 and _broken_infos.is_empty(),
		"12 бутылок — автоконец без отдельной кнопки",
		"fin=%d cancel=%d broken=%d" % [_fin_count, _cancel_count, _broken_infos.size()])
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "ok" and absf(float(res.get("quality", 0.0)) - 1.0) < 0.0001,
		"результат {value: ok, quality: 1.0}", str(res))
	_check(res.size() == 2, "результат ровно из 2 полей {value, quality}", str(res.keys()))
	_check(_game_closed() and Minigame3DBase.active() == null, "успех: процесс закрыт")
	_check(not bool(_station.call("is_broken")), "успех: упаковщик цел")
	await process_frame
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "успех: лок упаковщика снят")
	_check(_item_access.count_near(self, _station.global_position, "bottle_kvass_classic") == 0
		and _item_access.count_near(self, _station.global_position, "crate_classic") == 1,
		"станция применила результат: 12 бутылок → ящик «Дюжина»")
	var toast_ok := false
	for text in _notifications:
		if text.contains("Ящик «классический» собран") and text.contains("качество упаковки 100%"):
			toast_ok = true
	_check(toast_ok, "тост станции: ящик собран, качество упаковки 100%", str(_notifications))


# ---------------------------------------------------------------------------
# C. Все 12 бутылок неверно → качество 0.6 (низкие в средний ряд, высокие на края)
# ---------------------------------------------------------------------------

func _test_all_wrong_quality_06() -> void:
	print("[C. Дюжина уложена неверно → качество 0.6]")
	var game = await _start_game("wrong")
	if game == null:
		return
	# 8 высоких (на края) + 4 низких (в средний ряд) — все 12 мимо.
	_set_queue([true, true, true, true, true, true, true, true, false, false, false, false])
	for i in 12:
		var slot := _wrong_slot(i)
		if slot < 0:
			_check(false, "нет неподходящего свободного слота для бутылки %d" % (i + 1))
			return
		_click_slot(slot)
	_check(_placed().size() == 12 and _fin_count == 1,
		"12 неверных укладок завершают ящик", "placed=%d fin=%d" % [_placed().size(), _fin_count])
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "ok" and absf(float(res.get("quality", 0.0)) - 0.6) < 0.0001,
		"результат {value: ok, quality: 0.6}", str(res))
	_check(_cancel_count == 0 and _broken_infos.is_empty(), "без отмен и поломок")
	await process_frame
	var toast_ok := false
	for text in _notifications:
		if text.contains("качество упаковки 60%"):
			toast_ok = true
	_check(toast_ok, "тост станции: качество упаковки 60%", str(_notifications))
	_check(_item_access.count_near(self, _station.global_position, "crate_classic") == 1,
		"ящик засчитан станции и при неверной укладке")


# ---------------------------------------------------------------------------
# D. Возврат хода: ПКМ / X / Backspace / 3D-кнопка; Q-дубль ЛКМ; пустой ящик
# ---------------------------------------------------------------------------

func _test_undo_controls() -> void:
	print("[D. Возврат последней бутылки: ПКМ, X, Backspace, кнопка; Q]")
	var game = await _start_game("undo")
	if game == null:
		return
	_set_queue([true, false, true, false, false, true, false, false, true, false, false, false])
	# Возврат в пустом ящике — без падения и без изменений.
	_click_right()
	_check(_placed().is_empty() and _fin_count == 0 and _cancel_count == 0,
		"ПКМ в пустом ящике ничего не ломает")
	var hud: Dictionary = game.call("hud_state")
	_check(String(hud.get("status", "")).contains("возвращать нечего"),
		"статус: «Ящик пуст — возвращать нечего»", String(hud.get("status", "")))
	# Три бутылки верно (ЛКМ).
	var s0 := _correct_slot(0)
	_click_slot(s0)
	var s1 := _correct_slot(1)
	_click_slot(s1)
	var s2 := _correct_slot(2)
	_click_slot(s2)
	_check(_placed().size() == 3, "уложено 3 бутылки")
	_check(absf(float(game.call("_quality")) - 1.0) < 0.0001, "качество 1.0 при верной укладке")

	# ПКМ возвращает последнюю (s2).
	_click_right()
	_check(_placed().size() == 2 and int(_placed()[1]) == s1, "ПКМ вернул последнюю бутылку (слот %d)" % s2)
	_check((game.get("_slot_nodes") as Array)[s2] == null, "узел бутылки убран из слота %d" % s2)
	_aim_slot(s2)
	_check(String(game.get("aimed_id")) == "slot_%d" % s2, "освобождённый слот снова цель прицела")
	_check(String(game.get("aimed_id")) == "slot_%d" % s2
		and (game.get("_slot_pads") as Array)[s2] != null
		and ((game.get("_slot_pads") as Array)[s2] as MeshInstance3D).visible,
		"площадка освобождённого слота снова видна")
	var hand_after_undo := _game_val("_hand_node") as Node3D
	_check(hand_after_undo != null
		and String(hand_after_undo.name).contains("PackBottleTall" if bool(_queue()[2]) else "PackBottleShort"),
		"в руках снова бутылка, которую вернули", str(hand_after_undo.name if hand_after_undo != null else "null"))
	_check(String(game.call("hud_state").get("status", "")).contains("Уложено 2 из 12"),
		"статус обновился: «Уложено 2 из 12»")

	# X возвращает s1.
	_press_key(KEY_X)
	_check(_placed().size() == 1 and int(_placed()[0]) == s0, "X вернул ещё одну бутылку (слот %d)" % s1)
	# Backspace возвращает s0.
	_press_key(KEY_BACKSPACE)
	_check(_placed().is_empty() and is_zero_approx(float(game.call("_quality"))),
		"Backspace вернул последнюю — ящик пуст, качество 0")
	var hand_first := _game_val("_hand_node") as Node3D
	_check(hand_first != null
		and String(hand_first.name).contains("PackBottleTall" if bool(_queue()[0]) else "PackBottleShort"),
		"в руках первая бутылка очереди", str(hand_first.name if hand_first != null else "null"))
	_check(_fin_count == 0 and not _game_closed(), "возвраты не завершают и не отменяют процесс")

	# 3D-кнопка «Вернуть»: ЛКМ по ней.
	_click_slot(_correct_slot(0))
	_check(_placed().size() == 1, "бутылка снова уложена")
	_aim_undo()
	_check(String(game.call("prompt_text")).contains("Вернуть"), "подсказка кнопки: «Вернуть последнюю бутылку»")
	_click_left()
	_check(_placed().is_empty(), "ЛКМ по кнопке «Вернуть» вернул бутылку")
	_check(float(game.get("_undo_pulse")) > 0.0, "кнопка нажалась (анимация нажатия)")
	_aim_undo()
	_check(String(game.call("prompt_text")) == "Возвращать нечего", "пустая кнопка: «Возвращать нечего»")

	# Q — дубль ЛКМ: ставит бутылку в слот.
	var qslot := _correct_slot(0)
	_aim_slot(qslot)
	_check(String(game.get("aimed_id")) == "slot_%d" % qslot, "прицел на слоте %d для Q" % qslot)
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	_check(_placed().size() == 1 and int(_placed()[0]) == qslot, "Q ставит бутылку (дубль ЛКМ)")
	# X (дубль ПКМ) возвращает.
	_press_key(KEY_X)
	_check(_placed().is_empty(), "X возвращает бутылку, поставленную по Q")
	# Q по кнопке «Вернуть»: сначала ставим, потом возвращаем кнопкой.
	_click_slot(_correct_slot(0))
	_aim_undo()
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	_check(_placed().is_empty(), "Q по кнопке «Вернуть» возвращает бутылку")
	# Клик мимо целей ничего не ставит.
	_aim_sky()
	_click_left()
	_check(_placed().is_empty() and not _game_closed(), "клик мимо слотов ничего не ставит")
	# Esc у станка — отмена, дюжина цела.
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0, "Esc у станка отменяет упаковку")
	await process_frame
	_check(_item_access.count_near(self, _station.global_position, "bottle_kvass_classic") == 12,
		"после отмены бутылки не списаны",
		"бутылок: %d" % _item_access.count_near(self, _station.global_position, "bottle_kvass_classic"))


# ---------------------------------------------------------------------------
# E. Отход ≥4 м (процесс идёт сам) и таймаут у станка (качество 0, станок цел)
# ---------------------------------------------------------------------------

func _test_away_and_timeout_near() -> void:
	print("[E. Отход от упаковщика и таймаут у станка]")
	var game = await _start_game("away")
	if game == null:
		return
	_click_slot(_correct_slot(0))
	_check(float(game.call("_quality")) >= 0.2, "качество набрано (%.2f) — процесс не взорвётся от ухода" % float(game.call("_quality")))
	var t_before := float(game.get("time_left"))
	_player.global_position = _station.global_position + Vector3(0.0, 0.0, 6.0)
	_ticks(10)
	_check(not bool(game.call("is_player_near")), "на 6 м от станка игрок считается отошедшим (≥4 м)")
	_check(not _game_closed() and _broken_infos.is_empty(), "вдали процесс не отменяется и не рвётся при хорошем качестве")
	_ticks(60)
	_check(float(game.get("time_left")) < t_before - 1.0,
		"вдали таймер тикает (%.1f → %.1f)" % [t_before, float(game.get("time_left"))])
	var hud: Dictionary = game.call("hud_state")
	_check(hud.get("near", true) == false, "HUD вдали помечает «вы отошли»")
	_check(Minigame3DBase.active() == game, "процесс виден HUD/миникарте и вдали")
	# Вдали ставить нельзя (прицел работает только у ящика).
	_aim_slot(_correct_slot(1))
	_click_left()
	_check(_placed().size() == 1, "вдали клик по слоту не ставит бутылку")
	# Возврат к станку — снова «у станка», Esc отменяет.
	_player.global_position = PLAYER_HOME
	_tick(DT)
	_check(bool(game.call("is_player_near")), "возврат к станку снова «у станка»")
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0, "Esc у станка отменяет после возврата")
	await process_frame
	_check(_item_access.count_near(self, _station.global_position, "bottle_kvass_classic") == 12,
		"отмена: бутылки целы")

	# Таймер истёк, пока игрок у станка: ящик собран с качеством 0, станок цел.
	game = await _start_game("timeout-near")
	if game == null:
		return
	_ticks(int(ceil(45.5 / DT)))
	_check(_fin_count == 1 and _cancel_count == 0 and _broken_infos.is_empty(),
		"таймаут у станка: finished() один раз, без поломки",
		"fin=%d cancel=%d broken=%d" % [_fin_count, _cancel_count, _broken_infos.size()])
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "ok" and res.has("quality")
		and is_zero_approx(float(res.get("quality", 1.0))),
		"таймаут у станка: {value: ok, quality: 0}", str(res))
	_check(not bool(_station.call("is_broken")) and not _station.has_meta(Minigame3DBase.META_BROKEN),
		"таймаут у станка: упаковщик цел")
	await process_frame
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "таймаут у станка: лок снят")
	_check(_item_access.count_near(self, _station.global_position, "bottle_kvass_classic") == 0
		and _item_access.count_near(self, _station.global_position, "crate_classic") == 1,
		"таймаут у станка: станция упаковала ящик из дюжины (качество 0)")
	var toast_ok := false
	for text in _notifications:
		if text.contains("качество упаковки 0%"):
			toast_ok = true
	_check(toast_ok, "тост станции: качество упаковки 0%", str(_notifications))


# ---------------------------------------------------------------------------
# F. Взрыв вдали при качестве <20%, поломка упаковщика и ремонт [E]
# ---------------------------------------------------------------------------

func _test_explosion_quality_far_and_repair() -> void:
	print("[F. Взрыв вдали (качество <20%), поломка упаковщика и ремонт]")
	var game = await _start_game("explode-quality")
	if game == null:
		return
	_check(_item_access.count_near(self, _station.global_position, "bottle_kvass_classic") == 12,
		"дюжина бутылок у упаковщика до взрыва")
	_player.global_position = _station.global_position + Vector3(0.0, 0.0, 6.0)
	_ticks(3)
	_check(_broken_infos.size() == 1, "вдали при качестве 0%% — взрыв (broken один раз)",
		"broken=%d" % _broken_infos.size())
	_check(_fin_count == 0 and _cancel_count == 0, "взрыв: finished/cancelled молчат",
		"fin=%d cancel=%d" % [_fin_count, _cancel_count])
	_check(String((_broken_infos[0] as Dictionary).get("reason", "")) == "quality",
		"причина взрыва — quality")
	_check(_game_closed() and Minigame3DBase.active() == null, "процесс закрыт, активного нет")
	_check(bool(_station.call("is_broken")), "упаковщик помечен сломанным в WorldState")
	_check(bool(_station.call("is_burnout_broken")), "поломка помечена как burnout")
	_check(_station.has_meta(Minigame3DBase.META_BROKEN), "визуал поломки на станке (перекос/гарь/дым)")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "лок снят после взрыва")
	_check(_item_access.count_near(self, _station.global_position, "bottle_kvass_classic") == 0
		and _item_access.count_near(self, _station.global_position, "crate_classic") == 0,
		"дюжина бутылок разбита станцией, ящик не выдан")
	_check(String(_station.call("world_pin_text")) == "Сломано: 1 доска, 1 верёвка",
		"3D-бирка сломанного упаковщика: «Сломано: 1 доска, 1 верёвка»",
		String(_station.call("world_pin_text")))
	var prompt := String(_station.call("get_prompt", _player))
	_check(prompt.contains("Починить упаковщик") and prompt.contains("нужно"), "подсказка [E] без материалов перечисляет нехватку", prompt)
	# Ремонт без материалов невозможен.
	_station.call("interact", _player)
	_check(bool(_station.call("is_broken")), "без доски и верёвки ремонт не проходит")
	_check(not _notifications.is_empty() and _notifications[_notifications.size() - 1].contains("не хватает"),
		"подсказка о нехватке материалов при [E]", str(_notifications))
	# Выдаём 1 доску и 1 верёвку рядом.
	_item_access.give_near(self, _station.global_position, "boards", 1, true)
	_item_access.give_near(self, _station.global_position, "rope", 1, true)
	_check(_item_access.count_near(self, _station.global_position, "boards") == 1
		and _item_access.count_near(self, _station.global_position, "rope") == 1,
		"материалы рядом: 1 доска + 1 верёвка")
	_check(String(_station.call("get_prompt", _player)).contains("[E] Починить упаковщик — 1 доска, 1 верёвка"),
		"подсказка ремонта с материалами")
	_station.call("interact", _player)
	_check(not bool(_station.call("is_broken")), "[E] с доской и верёвкой мгновенно чинит упаковщик")
	_check(not _station.has_meta(Minigame3DBase.META_BROKEN), "визуал поломки снят (модель выправлена, дым угас)")
	_check(_item_access.count_near(self, _station.global_position, "boards") == 0
		and _item_access.count_near(self, _station.global_position, "rope") == 0,
		"1 доска и 1 верёвка списаны")
	_check(String(_station.call("world_pin_text")).is_empty(), "бирка «Сломано» исчезла после ремонта")
	_check(String(_station.call("get_prompt", _player)).contains("Упаковка «Дюжина»"),
		"подсказка снова про упаковку дюжины")
	await process_frame


# ---------------------------------------------------------------------------
# G. Таймаут вдали → взрыв; поломка уезжает в сейв и восстанавливается
# ---------------------------------------------------------------------------

func _test_explosion_timeout_far_and_persist() -> void:
	print("[G. Таймер истёк вдали → взрыв; поломка в сейве]")
	var game = await _start_game("explode-timeout")
	if game == null:
		return
	_click_slot(_correct_slot(0))
	_check(float(game.call("_quality")) >= 0.2, "качество перед уходом >= 20%% (%.2f)" % float(game.call("_quality")))
	game.set("time_left", 0.25)
	_player.global_position = _station.global_position + Vector3(0.0, 0.0, 6.0)
	_ticks(20)
	_check(_broken_infos.size() == 1 and String((_broken_infos[0] as Dictionary).get("reason", "")) == "timeout",
		"таймер истёк вдали → взрыв (reason=timeout)",
		"broken=%d %s" % [_broken_infos.size(), str(_broken_infos)])
	_check(_fin_count == 0 and _game_closed(), "взрыв по таймеру: finished нет, процесс закрыт")
	_check(bool(_station.call("is_broken")), "упаковщик снова сломан")
	_check(_item_access.count_near(self, _station.global_position, "bottle_kvass_classic") == 0,
		"дюжина бутылок разбита")
	# Поломка уезжает в сейв через _ws.stations[].payload.
	var data: Dictionary = _ws.call("to_dict")
	var saved: Dictionary = {}
	for entry in data.get("stations", []):
		if entry is Dictionary and String(entry.get("id", "")) == STATION_ID:
			saved = entry
			break
	var payload: Dictionary = saved.get("payload", {}) if saved.get("payload") is Dictionary else {}
	_check(bool(payload.get("broken", false)) and String(payload.get("broken_reason", "")) == "burnout",
		"сейв (to_dict): payload.broken=true, broken_reason=burnout", str(payload))
	var roundtrip: bool = bool(_ws.call("from_dict", data.duplicate(true)))
	_check(roundtrip, "_ws.from_dict принимает сейв с поломкой")
	_check(bool(_station.call("is_broken")), "после загрузки упаковщик остаётся сломанным")
	_bus.emit_signal("game_loaded")
	_check(_station.has_meta(Minigame3DBase.META_BROKEN), "после загрузки визуал поломки восстановлен")
	# Ремонт после загрузки.
	_item_access.give_near(self, _station.global_position, "boards", 1, true)
	_item_access.give_near(self, _station.global_position, "rope", 1, true)
	_station.call("interact", _player)
	_check(not bool(_station.call("is_broken")) and not _station.has_meta(Minigame3DBase.META_BROKEN),
		"упаковщик чинится и после загрузки сейва")
	await process_frame


# ---------------------------------------------------------------------------
# H. Esc: у станка отмена, вдали — не трогаем (пауза откроется PauseMenu)
# ---------------------------------------------------------------------------

func _test_cancel_esc_near_far() -> void:
	print("[H. Esc у станка и вдали]")
	var game = await _start_game("esc")
	if game == null:
		return
	_ticks(5)
	_player.global_position = _station.global_position + Vector3(0.0, 0.0, 6.0)
	_press_escape()
	_check(_cancel_count == 0 and not _game_closed(),
		"Esc вдали не отменяет процесс (его обработает PauseMenu)", "cancel=%d" % _cancel_count)
	_check(Minigame3DBase.active() == game, "вдали процесс остаётся активным")
	_check(int(game.get("process_mode")) == Node.PROCESS_MODE_PAUSABLE,
		"process_mode процесса = PAUSABLE (пауза мира останавливает таймер)")
	_player.global_position = PLAYER_HOME
	_tick(DT)
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0 and _game_closed(), "Esc у станка отменяет процесс")
	await process_frame
	_check(_item_access.count_near(self, _station.global_position, "bottle_kvass_classic") == 12,
		"после отмены бутылки целы")


# ---------------------------------------------------------------------------
# I. Один активный процесс: второй станок блокируется
# ---------------------------------------------------------------------------

func _test_block_second_station() -> void:
	print("[I. Блокировка второго станка]")
	var game = await _start_game("block")
	if game == null:
		return
	var rubble = _hutor_script.new() as Node3D
	rubble.name = "HutorRubbleTest"
	rubble.set("kind", "rubble")
	rubble.set("station_id", "hutor_rubble_01")
	rubble.set("station_name", "Завал")
	rubble.position = STATION_POS + Vector3(0.0, 0.0, -8.0)
	_world.add_child(rubble)
	await process_frame
	_notifications.clear()
	rubble.call("interact", _player)
	var found := false
	for text in _notifications:
		if text.contains("Сначала заверши/дождись") and text.contains("Упаковщик «Дюжина»"):
			found = true
	_check(found, "второй станок заблокирован подсказкой «Сначала заверши/дождись: Упаковщик «Дюжина»»",
		str(_notifications))
	_check(not bool(_ws.call("is_station_locked", "hutor_rubble_01")), "второй станок не захвачен локом")
	_check(rubble.get("_minigame") == null and not bool(rubble.get("_busy")), "мини-игра второго станка не создана")
	_check(Minigame3DBase.active() == game, "первый процесс продолжается")
	rubble.queue_free()
	_press_escape()
	_check(_cancel_count == 1, "отмена первого процесса")
	await process_frame


# ---------------------------------------------------------------------------
# J. Headless: станция берёт auto_result() (качество 0.8), без 3D-окна
# ---------------------------------------------------------------------------

func _test_headless_auto_result() -> void:
	print("[J. Headless auto_result через interact()]")
	await process_frame
	_free_game()
	_reset_signals()
	_reset_player(PLAYER_HOME)
	_item_access.consume_near(self, _station.global_position, "bottle_kvass_classic", 999)
	_item_access.consume_near(self, _station.global_position, "crate_classic", 999)
	_item_access.give_near(self, _station.global_position, "bottle_kvass_classic", 12, true)
	await process_frame
	_check(MinigameBase.is_headless(), "запуск headless (DisplayServer headless)")
	_notifications.clear()
	_station.call("interact", _player)
	await process_frame
	_check(_station.get("_minigame") == null and not bool(_station.get("_busy")),
		"headless: interact() не открывает 3D-окно")
	_check(Minigame3DBase.active() == null, "headless: активного процесса нет")
	_check(not bool(_ws.call("is_station_locked", STATION_ID)), "headless: лок снят")
	_check(_item_access.count_near(self, _station.global_position, "bottle_kvass_classic") == 0
		and _item_access.count_near(self, _station.global_position, "crate_classic") == 1,
		"headless: auto_result дал ящик «Дюжина» из 12 бутылок")
	var toast_ok := false
	for text in _notifications:
		if text.contains("качество упаковки 80%"):
			toast_ok = true
	_check(toast_ok, "headless: тост с качеством auto_result 80%", str(_notifications))


# ---------------------------------------------------------------------------
# K. Интеграция с пикапом: сцена на кузове, finished/broken без поломки машины
# ---------------------------------------------------------------------------

func _test_pickup_truck_integration() -> void:
	print("[K. Пикап: упаковка у борта, broken отменяет без поломки машины]")
	await process_frame
	_free_game()
	_truck = _truck_script.new() as Node3D
	_truck.name = "PickupPackingTest"
	_truck.position = TRUCK_POS
	_world.add_child(_truck)
	await process_frame
	await process_frame
	_check(_truck != null and _truck.is_inside_tree(), "пикап создан в тестовом мире")

	# 1) Успешная упаковка: контекст пикапа без sort, мир — на кузове.
	var game = _start_truck_game()
	_check(Minigame3DBase.active() == game, "пикап: процесс активен")
	_check(game.get("station") == _truck, "пикап передан как station процесса")
	_check(String(game.get("title")) == "Упаковка дюжины", "заголовок пикапа: «Упаковка дюжины»")
	_check(absf(float(game.get("time_limit")) - 45.0) < 0.01, "таймер пикапа 45 с")
	var root_3d: Node = _truck.get_node_or_null("Minigame3DWorld")
	_check(root_3d != null and root_3d.get_meta(Minigame3DBase.META_WORLD, false),
		"3D-мир упаковки привязан к пикапу (Minigame3DWorld на кузове)")
	_check((game.get("_crate_pos") as Vector3).is_equal_approx(_packing_script.TRUCK_CRATE_POS)
		and (game.get("_crate_pos") as Vector3).y > 1.0,
		"ящик стоит на борту пикапа (y=%.2f)" % (game.get("_crate_pos") as Vector3).y)
	_check(root_3d.get_node_or_null("PackBoard") != null and root_3d.get_node_or_null("PackTable") == null,
		"у пикапа доска-борт, а не стол станка")
	_check((game.call("hud_state") as Dictionary).get("title", "") == "Упаковка дюжины", "HUD пикапа")
	var pin: Dictionary = game.call("pin_state")
	_check((pin.get("anchor") as Vector3).distance_to(_truck.to_global((game.get("_crate_pos") as Vector3)
		+ Vector3(0.0, 0.95, 0.0))) < 0.05, "бирка пикапа привязана к ящику на борту")
	# Прицел и слоты на пикапе: ставим все 12 верно.
	_set_queue([true, false, true, false, true, false, true, false, false, false, false, false])
	for i in 12:
		var slot := _correct_slot(i)
		_aim_truck_local(game.call("slot_target_local", slot))
		_check(String(game.get("aimed_id")) == "slot_%d" % slot, "пикап: прицел на слоте %d" % slot)
		_click_left()
	_check(_placed().size() == 12 and _fin_count == 1 and _cancel_count == 0 and _broken_infos.is_empty(),
		"пикап: 12 бутылок — автоконец", "placed=%d fin=%d" % [_placed().size(), _fin_count])
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "ok" and absf(float(res.get("quality", 0.0)) - 1.0) < 0.0001,
		"пикап: результат {value: ok, quality: 1.0}", str(res))
	await process_frame
	_check(_truck.get("_packing") == null, "пикап отпустил упаковку после finished")
	_check(not _truck.has_meta(Minigame3DBase.META_BROKEN), "успех: пикап не помечен сломанным")
	var toast_ok := false
	for text in _notifications:
		if text.contains("Ящик «Дюжина» собран: аккуратность 100%"):
			toast_ok = true
	_check(toast_ok, "пикап: тост «Ящик «Дюжина» собран: аккуратность 100%»", str(_notifications))
	_check(Minigame3DBase.active() == null, "пикап: после успеха активного процесса нет")

	# 2) Таймаут у пикапа (игрок рядом): finished {ok, quality:0}, машина цела.
	game = _start_truck_game()
	_check(game != null and _truck.get("_packing") == game, "пикап: второй заход упаковки")
	game.set("time_left", 0.2)
	_ticks(20)
	_check(_fin_count == 1 and _broken_infos.is_empty() and _cancel_count == 0,
		"пикап: таймер у машины → finished без поломки",
		"fin=%d broken=%d cancel=%d" % [_fin_count, _broken_infos.size(), _cancel_count])
	var res2: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res2.get("value", "")) == "ok" and is_zero_approx(float(res2.get("quality", 1.0))),
		"пикап: таймаут у машины → {value: ok, quality: 0}", str(res2))
	await process_frame
	_check(_truck.get("_packing") == null and not _truck.has_meta(Minigame3DBase.META_BROKEN),
		"пикап: после таймаута упаковка снята, машина цела")
	var zero_toast := false
	for text in _notifications:
		if text.contains("аккуратность 0%"):
			zero_toast = true
	_check(zero_toast, "пикап: тост «аккуратность 0%»", str(_notifications))

	# 3) Взрыв вдали (качество 0): broken отменяет упаковку БЕЗ поломки машины.
	game = _start_truck_game()
	_player.global_position = _truck.global_position + Vector3(0.0, 0.0, 6.0)
	_ticks(3)
	_check(_broken_infos.size() == 1 and String((_broken_infos[0] as Dictionary).get("reason", "")) == "quality",
		"пикап: вдали при качестве 0% — broken (reason=quality)",
		"broken=%d %s" % [_broken_infos.size(), str(_broken_infos)])
	_check(_fin_count == 0 and _cancel_count == 0, "пикап: при broken finished/cancelled молчат")
	_check(not _truck.has_meta(Minigame3DBase.META_BROKEN),
		"пикап НЕ сломан: визуал поломки (перекос/гарь/дым) на машину не наложен")
	_check(_truck.get_node_or_null("ExplosionFx") != null, "на пикапе проигран взрыв (ExplosionFx)")
	await process_frame
	_check(_truck.get("_packing") == null and Minigame3DBase.active() == null,
		"пикап: broken отменил упаковку (_on_packing_cancelled), процесс закрыт")
	_check(is_instance_valid(_truck) and int(_truck.call("cargo_total")) == 0,
		"пикап остался живым и рабочим (кузов пуст, без ошибок)")
	# 4) Отмена Esc у пикапа (игрок рядом) — машина цела.
	_player.global_position = TRUCK_PLAYER_HOME
	game = _start_truck_game()
	_check(game != null, "пикап: третий заход упаковки")
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0 and _broken_infos.is_empty(),
		"пикап: Esc у машины отменяет упаковку", "cancel=%d" % _cancel_count)
	await process_frame
	_check(_truck.get("_packing") == null and not _truck.has_meta(Minigame3DBase.META_BROKEN),
		"пикап: после отмены упаковка снята, машина цела")
	_check(_truck.get_node_or_null("Minigame3DWorld") == null, "мир упаковки убран с пикапа после закрытия")


func _cleanup() -> void:
	_free_game()
	if _carry != null and is_instance_valid(_carry) and bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")
	if _truck != null and is_instance_valid(_truck):
		_truck.queue_free()
		_truck = null
	if _bus.is_connected("notification", _on_notification):
		_bus.disconnect("notification", _on_notification)
	if _world != null and is_instance_valid(_world):
		_world.queue_free()
	if _layer != null and is_instance_valid(_layer):
		_layer.queue_free()
	if not _snapshot.is_empty():
		_ws.call("from_dict", _snapshot)
		_bus.emit_signal("game_loaded")
