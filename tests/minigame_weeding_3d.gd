extends SceneTree
## Headless-тесты 3D-прополки (WeedingMinigame, Minigame3DBase) у грядки
## PlotInteractable: контракт MinigameBase/3D, 5 сорняков + 6 колосьев,
## выдёргивание сорняков ЛКМ (удержание + прицел вверх), Q и Пробел,
## штраф за колос −0.12 (пол 0.2), успех/таймаут/отмена, качество/полив
## в PlotInteractable, auto_result/headless. Грядка не ломается.
## Запуск (из корня проекта):
##   godot --headless --path . --script res://tests/minigame_weeding_3d.gd

const DT := 1.0 / 60.0
const TINY := 0.0001
const PLOT_POS := Vector3(-7.0, 0.0, -2.4)
const PLAYER_HOME := Vector3(-7.0, 0.0, -1.15)

var _plot_script = null
var _weeding_script = null
var _item_access = null
var _ws: Node = null
var _bus: Node = null

var _checks := 0
var _fails := 0

var _world: Node3D
var _layer: Node
var _player: Node3D
var _head: Node3D
var _camera: Camera3D
var _plot: Node3D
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
	print("=== Empire of Kvass :: minigame_weeding_3d (прополка у грядки) ===")
	_ws = root.get_node_or_null("WorldState")
	_bus = root.get_node_or_null("EventBus")
	if _ws == null or _bus == null:
		printerr("RESULT: FAIL (автолоады WorldState/EventBus не найдены)")
		quit(1)
		return
	_plot_script = load("res://stations/milling/plot_interactable.gd")
	_weeding_script = load("res://ui/minigames/weeding_minigame.gd")
	_item_access = load("res://core/item_access.gd")
	if _plot_script == null or _weeding_script == null or _item_access == null:
		printerr("RESULT: FAIL (не загрузились скрипты грядки/прополки/ItemAccess)")
		quit(1)
		return
	_snapshot = (_ws.call("to_dict") as Dictionary).duplicate(true)
	_bus.connect("notification", _on_notification)
	await _boot_fixture()
	await _test_contract_and_open()
	await _test_pull_weeds()
	await _test_rye_penalty_and_quality()
	await _test_timeout_near_and_far()
	await _test_headless_integration()
	_cleanup()
	print("--- Итог: %d проверок, %d провалов ---" % [_checks, _fails])
	print("RESULT: %s" % ("PASS" if _fails == 0 else "FAIL"))
	quit(0 if _fails == 0 else 1)


# ---------------------------------------------------------------------------
# Фикстура: мир, грядка plot_01, игрок с камерой и руками, слой мини-игр
# ---------------------------------------------------------------------------

func _boot_fixture() -> void:
	_world = Node3D.new()
	_world.name = "Weeding3DTestWorld"
	root.add_child(_world)

	_layer = Node.new()
	_layer.name = "TestWeedingMinigameLayer"
	_layer.add_to_group("minigame_layer")
	root.add_child(_layer)

	_player = Node3D.new()
	_player.name = "Weeding3DTestPlayer"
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

	_plot = _plot_script.new() as Node3D
	_plot.name = "Plot01Test"
	_plot.set("plot_id", "plot_01")
	_plot.set("station_id", "plot_01")
	_plot.set("station_name", "Грядка ржи")
	_plot.position = PLOT_POS
	_world.add_child(_plot)
	await process_frame
	await process_frame


func _on_notification(text: String) -> void:
	_notifications.append(text)


func _has_note(part: String) -> bool:
	for text in _notifications:
		if text.contains(part):
			return true
	return false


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


## Начать прополку через ту же обвязку станции, что и настоящий interact(),
## минуя headless-ветку skip_in_headless/auto_result.
func _start_game(label: String):
	await process_frame
	if _game != null and is_instance_valid(_game):
		if bool(_game.call("is_open")):
			_game.call("cancel")
		if not _game.is_queued_for_deletion():
			_game.free()
		_game = null
	_fin_results.clear()
	_fin_count = 0
	_cancel_count = 0
	_broken_infos.clear()
	_notifications.clear()
	_sim = 0.0
	_player.global_position = PLAYER_HOME
	_player.rotation = Vector3.ZERO
	_head.rotation = Vector3.ZERO
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")
	_ws.apply_intent({"action": "set_plot", "plot_id": "plot_01",
		"data": {"crop": "rye", "growth": 0.5, "watered": false, "quality": 1.0}})
	if not bool(_carry.call("pick_up", "water_bucket")):
		_item_access.give_near(self, PLOT_POS, "water_bucket", 1, true)
	if not bool(_ws.call("try_claim", "plot_01", 0)):
		_check(false, "%s: лок грядки не взят" % label)
		return null
	var game = _plot.call("_build_minigame", _player)
	if game == null:
		_check(false, "%s: _build_minigame не создал игру" % label)
		return null
	game.finished.connect(_on_finished)
	game.cancelled.connect(_on_cancelled)
	game.broken.connect(_on_broken)
	# Повторяем то, что делает StationInteractable.interact() после _build_minigame.
	game.finished.connect(Callable(_plot, "_on_minigame_finished"))
	game.cancelled.connect(Callable(_plot, "_on_minigame_cancelled"))
	game.broken.connect(Callable(_plot, "_on_minigame_broken"))
	game.tree_exited.connect(Callable(_plot, "_on_minigame_tree_exited"))
	_plot.set("_busy", true)
	_plot.set("_minigame", game)
	_layer.add_child(game)
	game.open(_plot.call("_make_context", _player))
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


func _game_closed() -> bool:
	return _game == null or not is_instance_valid(_game) or not bool(_game.call("is_open"))


func _plants() -> Array:
	return _game.get("_plants") as Array


func _plot_data() -> Dictionary:
	return _ws.call("get_plot", "plot_01") as Dictionary


## Навести камеру игрока точно в мировую точку (как mouselook игрока).
func _look_at_world(target: Vector3) -> void:
	var cam_pos := _player.global_position + Vector3(0.0, 1.65, 0.0)
	var d := target - cam_pos
	_player.rotation.y = atan2(-d.x, -d.z)
	_head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func _aim_id(id: String) -> void:
	if id.is_empty() or _plants().is_empty():
		return
	var idx := int(id.get_slice("_", 1))
	if idx < 0 or idx >= _plants().size():
		return
	var local: Vector3 = _plants()[idx]["target_local"]
	_look_at_world(_plot.to_global(local))
	_tick(TINY)


## Точки, с которых игрок может обойти грядку и выбрать угол (цели-сферы
## могут перекрываться лучом с одной стороны).
const AIM_SPOTS: Array[Vector3] = [
	Vector3(0.0, 0.0, 0.0), Vector3(-0.8, 0.0, 0.0), Vector3(0.8, 0.0, 0.0),
	Vector3(-0.8, 0.0, 0.4), Vector3(0.8, 0.0, 0.4), Vector3(0.0, 0.0, -1.9),
	Vector3(-0.8, 0.0, 0.5), Vector3(0.8, 0.0, 0.5),
]


## Навестись на непотронутое растение вида так, чтобы под прицелом было именно
## оно (при перекрытии лучом тест обходит грядку). Возвращает id растения.
func _aim_kind(kind: String) -> String:
	for offset in AIM_SPOTS:
		_player.global_position = PLOT_POS + offset
		for p in _plants():
			if String(p["kind"]) != kind or String(p["state"]) != "idle":
				continue
			var id := String(p["id"])
			_aim_id(id)
			if String(_game.get("aimed_id")) == id:
				return id
	return ""


func _mouse(button: int, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = Vector2(640.0, 360.0)
	ev.global_position = ev.position
	_game.call("_unhandled_input", ev)


func _key(code: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	ev.echo = false
	_game.call("_unhandled_input", ev)


func _press_escape() -> void:
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)


## Выдернуть растение удержанием ЛКМ (aim → press → hold → release).
func _pull_with_mouse(id: String, hold_ticks: int = 40) -> void:
	_aim_id(id)
	_mouse(MOUSE_BUTTON_LEFT, true)
	_ticks(hold_ticks)
	_mouse(MOUSE_BUTTON_LEFT, false)


func _pull_with_key(id: String, code: int, hold_ticks: int = 40) -> void:
	_aim_id(id)
	_key(code, true)
	_ticks(hold_ticks)
	_key(code, false)


# ---------------------------------------------------------------------------
# A. Контракт MinigameBase и открытие 3D-прополки у грядки
# ---------------------------------------------------------------------------

func _test_contract_and_open() -> void:
	print("[A. Контракт MinigameBase и открытие 3D-прополки]")
	var game = await _start_game("contract")
	if game == null:
		return
	_check(game is MinigameBase, "WeedingMinigame — наследник MinigameBase")
	_check(game is Minigame3DBase, "WeedingMinigame — наследник Minigame3DBase")
	_check(bool(game.call("skip_in_headless")), "skip_in_headless() = true (headless идёт через auto_result)")
	var auto: Dictionary = game.call("auto_result")
	_check(String(auto.get("value", "")) == "ok" and is_equal_approx(float(auto.get("quality", 0.0)), 1.0),
		"auto_result() = {value: ok, quality: 1.0}", str(auto))
	_check(Minigame3DBase.active() == game, "Minigame3DBase.active() возвращает открытый процесс")
	_check(MinigameBase.any_overlay_open(self), "any_overlay_open() видит 3D-процесс")
	_check(game.is_in_group(MinigameBase.OVERLAY_GROUP), "игра в группе ui_overlay")
	_check(_player.get("input_locked") != true, "игрок НЕ заблокирован (камера от первого лица)")
	_check(bool(_ws.call("is_station_locked", "plot_01")), "грядка занята локом WorldState")
	_check(game.get("station") == _plot, "context.station = грядка в мире")
	_check(absf(float(game.get("time_limit")) - 12.0) < 0.01 and absf(float(game.get("time_left")) - 12.0) < 0.01,
		"таймер 12 с из context.time (time_left=%.2f)" % float(game.get("time_left")))
	var root_3d: Node = _plot.get_node_or_null("Minigame3DWorld")
	_check(root_3d != null and root_3d.get_meta(Minigame3DBase.META_WORLD, false),
		"3D-объекты прополки живут на грядке (Minigame3DWorld)")
	var plants: Array = game.get("_plants")
	var weeds := 0
	var rye := 0
	for p in plants:
		if String(p["kind"]) == "weed":
			weeds += 1
		elif String(p["kind"]) == "rye":
			rye += 1
	_check(weeds == 5, "на грядке 5 сорняков", str(weeds))
	_check(rye == 6, "на грядке 6 колосьев ржи", str(rye))
	_check(int(game.get("_weeds_left")) == 5 and int(game.get("_weeds_total")) == 5,
		"счётчик сорняков 5/5", "%s/%s" % [str(game.get("_weeds_left")), str(game.get("_weeds_total"))])
	_check(is_equal_approx(float(game.get("_quality")), 1.0), "стартовое качество 1.0")
	_check((game.get("_drops") as Array).size() == plants.size(),
		"капли росы на каждом растении (%d)" % (game.get("_drops") as Array).size())
	var mounds := game.get("_mounds") as MultiMeshInstance3D
	_check(mounds != null and mounds.multimesh != null and mounds.multimesh.instance_count == plants.size(),
		"земля: разрыхлённые лунки под растениями (MultiMesh)")
	_check((game.get("_targets") as Dictionary).size() == 11, "цели прицела: 11 (5 сорняков + 6 колосьев)")
	var hud: Dictionary = game.call("hud_state")
	_check(String(hud.get("title", "")) == "Прополка", "HUD: название «Прополка»")
	_check((hud.get("bars") as Array).size() == 3, "HUD: 3 шкалы (сорняки/тяга/качество)")
	var pin: Dictionary = game.call("pin_state")
	_check(String(pin.get("text", "")).contains("Прополка") \
			and (pin.get("anchor", Vector3.ZERO) as Vector3).distance_to(_plot.to_global(Vector3(0.0, 1.2, 0.0))) < 0.01,
		"3D-бирка: текст и точка привязки над грядкой")
	var weed_id := _aim_kind("weed")
	_check(not weed_id.is_empty(), "прицел наводится на сорняк (%s)" % weed_id)
	_check(String(game.call("prompt_text")).contains("сорняк"), "подсказка при наведении на сорняк")
	var rye_id := _aim_kind("rye")
	_check(not rye_id.is_empty(), "прицел наводится на колос (%s)" % rye_id)
	_check(String(game.call("prompt_text")).contains("ржи"), "подсказка предупреждает про колос ржи")
	# Esc у грядки — отмена: полив не идёт, ведро и качество целы.
	_aim_kind("weed")
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0, "Esc у грядки: cancelled() один раз, finished() нет",
		"cancel=%d fin=%d" % [_cancel_count, _fin_count])
	_check(Minigame3DBase.active() == null, "после отмены активного процесса нет")
	_check(not bool(_ws.call("is_station_locked", "plot_01")), "лок грядки снят после отмены")
	_check(not bool(_plot.call("is_broken")) and not _plot.has_meta(Minigame3DBase.META_BROKEN),
		"грядка не ломается (исключение из правила поломок)")
	await process_frame
	var plot_now := _plot_data()
	_check(not bool(plot_now.get("watered", true)) and String(plot_now.get("crop", "")) == "rye",
		"после отмены полив не пошёл (watered=false, рожь на месте)")
	_check(is_equal_approx(float(plot_now.get("quality", 0.0)), 1.0), "качество грядки не изменилось (1.0)")
	_check(String(_carry.get("carried_item_id")) == "water_bucket", "ведро осталось в руках")


# ---------------------------------------------------------------------------
# B. Выдёргивание сорняков: ЛКМ + прицел вверх, Q, Пробел
# ---------------------------------------------------------------------------

func _test_pull_weeds() -> void:
	print("[B. Выдёргивание сорняков: ЛКМ + прицел вверх, Q, Пробел]")
	var game = await _start_game("pull")
	if game == null:
		return
	# 1) ЛКМ: короткое удержание копит тягу, но не выдёргивает.
	var wid := _aim_kind("weed")
	_check(not wid.is_empty(), "наведён сорняк (%s)" % wid)
	if wid.is_empty():
		return
	_mouse(MOUSE_BUTTON_LEFT, true)
	_check(bool(game.get("_primary_down")) and String(game.get("_pull_id")) == wid,
		"ЛКМ на сорняке начал тягу (pull_id=%s)" % str(game.get("_pull_id")))
	var idx := int(wid.get_slice("_", 1))
	var p: Dictionary = _plants()[idx]
	var node := p["node"] as Node3D
	var base: Vector3 = p["base"]
	_ticks(6)
	var prog := float(game.get("_pull_progress"))
	_check(prog > 0.1 and prog < 1.0, "удержание 0.1 с копит тягу, но не выдёргивает (%.2f)" % prog)
	_check(node.position.y > base.y + 0.005,
		"растение приподнимается при натяжении (+%.3f м)" % (node.position.y - base.y))
	_mouse(MOUSE_BUTTON_LEFT, false)
	_check(String(game.get("_pull_id")) == "" and float(game.get("_pull_progress")) == 0.0,
		"отпустил раньше порога — тяга сброшена")
	_tick(TINY)
	_check(node.position.distance_to(base) < 0.001, "растение плюхнулось обратно в грядку")
	_check(int(game.get("_weeds_left")) == 5 and (game.get("_targets") as Dictionary).has(wid),
		"сорняк на месте, цель не снята")
	# 2) ЛКМ + рывок прицела вверх — выдёргивается сразу.
	_aim_id(wid)
	_check(String(game.get("aimed_id")) == wid, "прицел снова на том же сорняке")
	_mouse(MOUSE_BUTTON_LEFT, true)
	_ticks(6)
	_head.rotation.x += 0.85
	_tick(TINY)
	_check(int(game.get("_weeds_left")) == 4, "рывок прицела вверх выдернул сорняк (weeds_left=4)",
		"left=%s" % str(game.get("_weeds_left")))
	_check(String(p["state"]) == "pulled", "сорняк помечен выдернутым")
	_mouse(MOUSE_BUTTON_LEFT, false)
	_check(not (game.get("_targets") as Dictionary).has(wid), "цель выдернутого сорняка снята с прицела")
	_check((game.get("_fx") as Array).size() > 0, "частицы выдёргивания (комья и капли) запущены")
	_ticks(4)
	_check(node.position.y > base.y + 0.05, "анимация: сорняк взлетает вверх (+%.2f м)" % (node.position.y - base.y))
	_ticks(20)
	_check(not node.visible, "анимация: сорняк улетел и скрыт")
	_ticks(30)
	_check((game.get("_fx") as Array).is_empty(), "частицы догорели и убраны")
	_check(_fin_count == 0, "после первого сорняка процесс ещё идёт")
	# 3) Q (удержание) выдёргивает следующий сорняк.
	wid = _aim_kind("weed")
	_check(not wid.is_empty(), "наведён следующий сорняк (%s)" % wid)
	_key(KEY_Q, true)
	_check(String(game.get("_pull_id")) == wid, "Q на сорняке начал тягу")
	_ticks(40)
	_key(KEY_Q, false)
	_check(int(game.get("_weeds_left")) == 3, "Q (удержание 0.67 с) выдернул сорняк (weeds_left=3)",
		"left=%s" % str(game.get("_weeds_left")))
	# 4) Пробел (удержание) выдёргивает следующий сорняк.
	wid = _aim_kind("weed")
	_check(not wid.is_empty(), "наведён третий сорняк (%s)" % wid)
	_key(KEY_SPACE, true)
	_check(String(game.get("_pull_id")) == wid, "Пробел на сорняке начал тягу")
	_ticks(40)
	_key(KEY_SPACE, false)
	_check(int(game.get("_weeds_left")) == 2, "Пробел (удержание 0.67 с) выдернул сорняк (weeds_left=2)",
		"left=%s" % str(game.get("_weeds_left")))
	_check(_fin_count == 0, "два сорняка ещё остались — процесс идёт")
	var hud: Dictionary = game.call("hud_state")
	var bar0: Dictionary = (hud.get("bars") as Array)[0]
	_check(String(bar0.get("text", "")) == "3 / 5", "HUD: шкала СОРНЯКИ 3 / 5", str(bar0))
	# 5) Оставшиеся два — удержанием ЛКМ; на последнем — успех.
	for _i in 2:
		wid = _aim_kind("weed")
		if wid.is_empty():
			break
		_pull_with_mouse(wid, 40)
	_check(_fin_count == 1, "все сорняки выполоты: finished() один раз (получено %d)" % _fin_count)
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "ok", "успех: value=ok", str(res))
	_check(is_equal_approx(float(res.get("quality", 0.0)), 1.0), "успех: quality=1.0", str(res))
	_check(not res.has("left"), "успех: без поля left (как в 2D)", str(res))
	_check(_cancel_count == 0 and _broken_infos.is_empty(), "успех: без отмен и поломок")
	await process_frame
	_check(Minigame3DBase.active() == null, "успех: активный процесс снят")
	_check(not bool(_ws.call("is_station_locked", "plot_01")), "успех: лок грядки снят")
	_check(not bool(_plot.call("is_broken")) and not _plot.has_meta(Minigame3DBase.META_BROKEN), "успех: грядка цела")
	var plot_now := _plot_data()
	_check(bool(plot_now.get("watered", false)), "успех: грядка полита (watered=true)")
	_check(is_equal_approx(float(plot_now.get("quality", -1.0)), 1.0), "успех: качество грядки 1.0")
	_check(String(_carry.get("carried_item_id")) == "", "успех: ведро израсходовано на полив")
	_check(_has_note("Грядка прополота") and _has_note("Грядка полита"),
		"уведомления: «Грядка прополота» и «Грядка полита»", str(_notifications))


# ---------------------------------------------------------------------------
# C. Колос ржи: штраф −0.12, пол 0.2, колос гнётся и остаётся
# ---------------------------------------------------------------------------

func _test_rye_penalty_and_quality() -> void:
	print("[C. Колос ржи: штраф −0.12, пол 0.2, колос гнётся и остаётся]")
	var game = await _start_game("rye")
	if game == null:
		return
	var rid := _aim_kind("rye")
	_check(not rid.is_empty(), "наведён колос (%s)" % rid)
	if rid.is_empty():
		return
	_check(String(game.call("prompt_text")).contains("ржи"), "подсказка: это колос ржи, не тяни")
	var ridx := int(rid.get_slice("_", 1))
	var p: Dictionary = _plants()[ridx]
	var node := p["node"] as Node3D
	_pull_with_mouse(rid, 40)
	_check(is_equal_approx(float(game.get("_quality")), 0.88), "потянул колос: качество 0.88 (−0.12)",
		"quality=%s" % str(game.get("_quality")))
	_check(int(game.get("_weeds_left")) == 5, "сорняки не тронуты (5)")
	_check(String(p["state"]) == "bent", "колос помечен погнутым")
	_check(node.visible and String(p["kind"]) == "rye", "колос остался на грядке")
	_check(not (game.get("_targets") as Dictionary).has(rid),
		"погнутый колос снят с прицела (повторно не штрафует)")
	_ticks(10)
	_check(absf(node.rotation.z) > 0.5, "колос наклонился (%.2f рад)" % absf(node.rotation.z))
	var hud: Dictionary = game.call("hud_state")
	_check(String(hud.get("status", "")).contains("рожь") and String(hud.get("status", "")).contains("12"),
		"HUD: статус про рожь и −12%", String(hud.get("status", "")))
	_check(_fin_count == 0, "штраф не завершает процесс")
	# Остальные 5 колосьев: 0.88 − 5×0.12 = 0.28 (пол 0.2 не достигнут).
	for _i in 5:
		var next_id := _aim_kind("rye")
		if next_id.is_empty():
			break
		_pull_with_mouse(next_id, 40)
	_check(is_equal_approx(float(game.get("_quality")), 0.28),
		"все 6 колосьев: качество 0.28 (1.0 − 6×0.12)", "quality=%s" % str(game.get("_quality")))
	_check(int(game.get("_weeds_left")) == 5 and _fin_count == 0, "сорняки целы, процесс идёт")
	_press_escape()
	_check(_cancel_count == 1 and _fin_count == 0, "Esc — отмена без результата")
	await process_frame
	_check(not bool(_plot_data().get("watered", true)), "после отмены полив не пошёл")
	_check(String(_carry.get("carried_item_id")) == "water_bucket", "ведро цело после отмены")

	# Пол 0.2: при качестве 0.25 колос опускает до 0.2 и не ниже.
	game = await _start_game("rye-floor")
	if game == null:
		return
	game.set("_quality", 0.25)
	for _i in 2:
		rid = _aim_kind("rye")
		if rid.is_empty():
			break
		_pull_with_key(rid, KEY_Q, 40)
	_check(is_equal_approx(float(game.get("_quality")), 0.2),
		"пол качества 0.2 (0.25 − 0.12 → 0.2, второй колос не ниже)", "quality=%s" % str(game.get("_quality")))
	# Добить сорняки → ok с quality 0.2; качество уходит в грядку и в партию.
	for _i in 5:
		var wid := _aim_kind("weed")
		if wid.is_empty():
			break
		_pull_with_mouse(wid, 40)
	_check(_fin_count == 1 and String(_fin_results[0].get("value", "")) == "ok",
		"с quality 0.2: успех value=ok", str(_fin_results))
	_check(is_equal_approx(float(_fin_results[0].get("quality", 0.0)), 0.2),
		"успех: quality 0.2 в результате", str(_fin_results))
	await process_frame
	var plot_now := _plot_data()
	_check(is_equal_approx(float(plot_now.get("quality", 0.0)), 0.2), "качество грядки = 0.2", str(plot_now))
	_check(bool(plot_now.get("watered", false)), "грядка полита (ведро израсходовано)")
	_ws.apply_intent({"action": "set_plot", "plot_id": "plot_01", "data": {"growth": 1.0}})
	_check(bool(_plot.call("harvest", _player)), "сбор созревшей ржи с качеством 0.2")
	var batch: Dictionary = _ws.get("batch_quality")
	_check(is_equal_approx(float(batch.get("grain", -1.0)), 0.2),
		"batch_quality.grain = 0.2 (качество грядки → партия зерна)", str(batch))
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")

	# Промежуточное качество 0.88 (один колос): результат → грядка → полив.
	game = await _start_game("rye-088")
	if game == null:
		return
	rid = _aim_kind("rye")
	if not rid.is_empty():
		_pull_with_mouse(rid, 40)
	for _i in 5:
		var wid2 := _aim_kind("weed")
		if wid2.is_empty():
			break
		_pull_with_key(wid2, KEY_SPACE, 40)
	var res088: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(_fin_count == 1 and String(res088.get("value", "")) == "ok",
		"один погнутый колос + все сорняки: успех", str(res088))
	_check(is_equal_approx(float(res088.get("quality", 0.0)), 0.88),
		"успех: quality 0.88 в результате", str(res088))
	await process_frame
	plot_now = _plot_data()
	_check(is_equal_approx(float(plot_now.get("quality", 0.0)), 0.88),
		"качество грядки = 0.88", str(plot_now))
	_check(bool(plot_now.get("watered", false)) and String(_carry.get("carried_item_id")) == "",
		"грядка полита, ведро израсходовано")
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")


# ---------------------------------------------------------------------------
# D. Таймер 12 с: fail с left/quality у грядки и вдали, грядка не ломается
# ---------------------------------------------------------------------------

func _test_timeout_near_and_far() -> void:
	print("[D. Таймер 12 с: fail с left/quality, грядка не ломается, полив не идёт]")
	# 1) Таймер истёк у грядки.
	var game = await _start_game("timeout-near")
	if game == null:
		return
	_ticks(int(ceil(12.5 / DT)))
	_check(_fin_count == 1 and _cancel_count == 0 and _broken_infos.is_empty(),
		"таймаут у грядки: finished() один раз, без отмен и поломок",
		"fin=%d cancel=%d broken=%d" % [_fin_count, _cancel_count, _broken_infos.size()])
	var res: Dictionary = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "fail", "таймаут: value=fail", str(res))
	_check(int(res.get("left", -1)) == 5, "таймаут: left=5 (сорняки остались)", str(res))
	_check(is_equal_approx(float(res.get("quality", 0.0)), 1.0), "таймаут: quality=1.0 (штрафов не было)", str(res))
	_check(not bool(_plot.call("is_broken")) and not _plot.has_meta(Minigame3DBase.META_BROKEN),
		"таймаут: грядка не сломана (исключение из правила поломок)")
	await process_frame
	_check(not bool(_ws.call("is_station_locked", "plot_01")), "таймаут: лок грядки снят")
	var plot_now := _plot_data()
	_check(not bool(plot_now.get("watered", true)), "таймаут: полив не пошёл")
	_check(String(plot_now.get("crop", "")) == "rye", "таймаут: рожь на месте")
	_check(is_equal_approx(float(plot_now.get("quality", -1.0)), 0.8),
		"таймаут: штраф грядке −0.2 (качество 0.8)", str(plot_now))
	_check(_has_note("Сорняки не выполоты") and _has_note("полив отложен"),
		"уведомление о невыполотой грядке", str(_notifications))
	_check(String(_carry.get("carried_item_id")) == "water_bucket", "таймаут: ведро не израсходовано")

	# 2) Игрок отошёл ≥4 м: таймер идёт сам, таймаут — штатный fail без взрыва.
	game = await _start_game("timeout-far")
	if game == null:
		return
	var t0 := float(game.get("time_left"))
	_player.global_position = PLOT_POS + Vector3(0.0, 0.0, 6.0)
	_tick(TINY)
	_check(not bool(game.call("is_player_near")), "на 6 м от грядки игрок отошёл (≥4 м)")
	_check(not _game_closed(), "вдали процесс не отменяется и не завершается сам")
	_ticks(60)
	_check(float(game.get("time_left")) < t0 - 0.9,
		"вдали таймер тикает сам (%.1f → %.1f)" % [t0, float(game.get("time_left"))])
	var hud: Dictionary = game.call("hud_state")
	_check(hud.get("near", true) == false, "HUD вдали помечает «вы отошли»")
	_check(Minigame3DBase.active() == game, "вдали процесс виден HUD/миникарте")
	_ticks(int(ceil(12.0 / DT)))
	_check(_fin_count == 1 and _broken_infos.is_empty() and _cancel_count == 0,
		"таймаут вдали: штатный fail, сигнала broken нет",
		"fin=%d broken=%d cancel=%d" % [_fin_count, _broken_infos.size(), _cancel_count])
	res = _fin_results[0] if not _fin_results.is_empty() else {}
	_check(String(res.get("value", "")) == "fail" and int(res.get("left", -1)) == 5 \
			and is_equal_approx(float(res.get("quality", 0.0)), 1.0),
		"таймаут вдали: {value: fail, left: 5, quality: 1.0}", str(res))
	_check(not bool(_plot.call("is_broken")) and not _plot.has_meta(Minigame3DBase.META_BROKEN),
		"таймаут вдали: грядка не сломана, взрыва нет")
	_check(is_equal_approx(float(_plot_data().get("quality", -1.0)), 0.8),
		"таймаут вдали: грядка оштрафована, полив отложен")
	_check(String(_carry.get("carried_item_id")) == "water_bucket", "таймаут вдали: ведро цело")
	await process_frame
	_check(Minigame3DBase.active() == null and not bool(_ws.call("is_station_locked", "plot_01")),
		"после таймаута вдали процесс закрыт, лок снят")
	_player.global_position = PLAYER_HOME


# ---------------------------------------------------------------------------
# E. Headless: auto_result и интеграция с PlotInteractable (прополка → полив)
# ---------------------------------------------------------------------------

func _test_headless_integration() -> void:
	print("[E. Headless: auto_result и интеграция с PlotInteractable]")
	var fresh = _weeding_script.new()
	_check(fresh is Minigame3DBase, "свежий экземпляр — Minigame3DBase")
	_check(bool(fresh.call("skip_in_headless")), "skip_in_headless() = true")
	var auto: Dictionary = fresh.call("auto_result")
	_check(String(auto.get("value", "")) == "ok" and is_equal_approx(float(auto.get("quality", 0.0)), 1.0),
		"auto_result: {value: ok, quality: 1.0}", str(auto))
	fresh.free()
	_check(MinigameBase.is_headless(), "запуск headless (DisplayServer headless)")
	await process_frame
	_fin_results.clear()
	_fin_count = 0
	_cancel_count = 0
	_broken_infos.clear()
	_notifications.clear()
	_player.global_position = PLAYER_HOME
	if bool(_carry.call("is_carrying")):
		_carry.call("consume_carried")
	_ws.apply_intent({"action": "set_plot", "plot_id": "plot_01",
		"data": {"crop": "rye", "growth": 0.5, "watered": false, "quality": 1.0}})
	_check(bool(_carry.call("pick_up", "water_bucket")), "ведро воды в руках перед [E]")
	_check(bool(_plot.call("_needs_weeding", _player)), "растущая непролитая рожь просит прополку")
	_check(String(_plot.call("get_prompt", _player)).contains("Прополоть"),
		"подсказка [E]: «Прополоть и полить рожь»", String(_plot.call("get_prompt", _player)))
	_plot.call("interact", _player)
	await process_frame
	var after := _plot_data()
	_check(_plot.get("_minigame") == null and not bool(_plot.get("_busy")),
		"headless: окно прополки не открывается, сразу auto_result")
	_check(bool(after.get("watered", false)), "headless: грядка полита")
	_check(is_equal_approx(float(after.get("quality", -1.0)), 1.0), "headless: качество грядки 1.0 (auto_result)")
	_check(String(_carry.get("carried_item_id")) == "", "headless: ведро израсходовано")
	_check(_has_note("Грядка прополота") and _has_note("Грядка полита"),
		"headless: уведомления прополки и полива", str(_notifications))
	_check(not bool(_ws.call("is_station_locked", "plot_01")), "headless: лок снят")
	_check(not bool(_plot.call("is_broken")) and not _plot.has_meta(Minigame3DBase.META_BROKEN),
		"headless: грядка цела")


func _cleanup() -> void:
	if _game != null and is_instance_valid(_game):
		if bool(_game.call("is_open")):
			_game.call("cancel")
		if not _game.is_queued_for_deletion():
			_game.free()
		_game = null
	if _bus != null and _bus.is_connected("notification", _on_notification):
		_bus.disconnect("notification", _on_notification)
	if _world != null and is_instance_valid(_world):
		_world.queue_free()
	if _layer != null and is_instance_valid(_layer):
		_layer.queue_free()
	if not _snapshot.is_empty():
		_ws.call("from_dict", _snapshot)
		_bus.emit_signal("game_loaded")
