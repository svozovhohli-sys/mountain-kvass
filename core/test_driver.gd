extends Node
## Тест-драйвер для агента-тестера (autoload `TestDriver`): скриншоты и подача ввода по JSON-сценарию.
## Включается ТОЛЬКО флагом `--test-driver` в пользовательских аргументах (после `--`):
##   godot --path . -- --test-driver --shots-dir=C:/tmp/shots --shot-every=3 --script=C:/tmp/steps.json [--quit-after=60]
## Без флага модуль ничего не делает: не создаёт узлов, не подписывается на сигналы, не обрабатывает кадры.
## В headless (DisplayServer "headless") тоже ничего не делает.
##
## Сценарий: массив шагов {"t": сек, "action": "press|release|hold|mouse_move|click", "key": "E",
## "dx": 0, "dy": 0, "duration": сек, "button": 1}. Клавиши — имена Godot (A, E, Tab, Escape, Up, ...).
## Снимки: по таймеру (--shot-every) и по событиям: dialog_open/dialog_end,
## minigame_start/minigame_end. Лог: <папка>/log.txt.
##
## Интерактивный режим для внешнего агента — `--live-dir=DIR` (тоже включает модуль):
##   godot --path . -- --test-driver --live-dir=C:/tmp/live
## Агент кидает в DIR файл cmd.json, драйвер выполняет команду настоящим вводом и пишет ответ:
##   cmd.json:  {"id": 1, "actions": [...], "shot": true, "wait": 0.2}
##   state.json: {"id", "time_s", "scene", "mouse_mode", "player", "prompt", "money", "debt",
##                "quest", "overlays", "truck", "shot"}, frame.png — кадр после команды.
## Действия: press / release / hold (key, duration), mouse_move (dx, dy), click (button),
##            click_at (x, y, button), drag (x1, y1, x2, y2, duration, button), wait (duration),
##            text (value), quit. Авто-выход по концу `--script` в live-режиме отключён:
##            работает до `quit` или `--quit-after`. Все действия — только Input.parse_input_event.

var _active := false
var _elapsed := 0.0
var _shot_acc := 0.0
var _shot_every := 3.0
var _shots_dir := ""
var _quit_after := -1.0
var _has_script := false
var _steps: Array[Dictionary] = []
var _step_index := 0
var _shot_counter := 0
var _pending_shots: Array[Dictionary] = []
var _log_lines: PackedStringArray = []
var _hud: Node = null
## Проверка новой модели предметов выполнена для текущего HUD (см. _check_inventory).
var _inventory_checked := false
var _finishing := false
## Реальное время: отсчёт от старта модуля (Time, а не delta — пауза дерева его не гасит).
var _start_msec := 0
var _dialog_was_open := false
var _shop_was_open := false
var _driven_was := false
var _truck: Node = null

## --- Интерактивный режим (файловый IPC) ---
## Как часто опрашивать DIR/cmd.json (сек).
const LIVE_POLL_INTERVAL := 0.1
## Через сколько секунд после старта отдать агенту стартовый state.json + frame.png.
const LIVE_BOOT_DELAY := 1.0
var _live := false
var _live_dir := ""
var _live_poll_acc := 0.0
## Команда выполняется (этот кадр опрос пропускаем: один cmd.json за раз).
var _live_busy := false
## id последней выполненной команды: повторную не исполняем.
var _live_last_id := 0
var _live_booted := false


func _ready() -> void:
	var args := _collect_args()
	var live_raw := String(args.get("live-dir", ""))
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	if not args.has("test-driver") and live_raw.is_empty():
		set_process(false)
		return
	_active = true
	# Работаем и на паузе (PauseMenu ставит get_tree().paused): иначе не сработают --quit-after, сценарий и снимки.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_start_msec = Time.get_ticks_msec()
	_live = not live_raw.is_empty()
	_live_dir = _resolve_live_dir(live_raw)
	if args.has("shot-every"):
		_shot_every = float(args["shot-every"])
	elif _live:
		# В live-режиме кадр отдаём по команде (shot=true), а не по таймеру.
		_shot_every = 0.0
	_quit_after = float(args.get("quit-after", "-1"))
	if args.has("shots-dir"):
		_shots_dir = _resolve_shots_dir(String(args["shots-dir"]))
	elif _live:
		_shots_dir = _live_dir
	else:
		_shots_dir = _resolve_shots_dir("")
	_has_script = args.has("script")
	if _has_script:
		_load_script(String(args["script"]))
	RenderingServer.frame_post_draw.connect(_flush_shots)
	get_tree().node_added.connect(_on_node_added)
	_log("старт: shots=%s, every=%.2f, steps=%d, quit_after=%.2f, live=%s" % [_shots_dir, _shot_every, _steps.size(), _quit_after, _live_dir if _live else "нет"])


func _process(_delta: float) -> void:
	var real_elapsed := (Time.get_ticks_msec() - _start_msec) / 1000.0
	var real_delta := real_elapsed - _elapsed
	_elapsed = real_elapsed
	if _shot_every > 0.0:
		_shot_acc += real_delta
		if _shot_acc >= _shot_every:
			_shot_acc -= _shot_every
			_queue_shot("tick")
	_check_inventory()
	_check_overlays()
	_check_vehicle()
	_run_steps()
	if _live:
		_run_live(real_delta)
	if _finishing:
		return
	if _quit_after >= 0.0:
		if _elapsed >= _quit_after:
			_finish()
	elif _has_script and not _live and _step_index >= _steps.size():
		_finish()


func _collect_args() -> Dictionary:
	var result := {}
	var all_args: Array = OS.get_cmdline_args()
	all_args.append_array(OS.get_cmdline_user_args())
	for arg in all_args:
		var s := String(arg)
		if not s.begins_with("--"):
			continue
		var body := s.substr(2)
		var eq := body.find("=")
		if eq < 0:
			result[body] = ""
		else:
			result[body.substr(0, eq)] = body.substr(eq + 1)
	return result


func _resolve_shots_dir(raw: String) -> String:
	var dir := raw
	if dir.is_empty():
		var t := Time.get_datetime_dict_from_system()
		dir = "res://screenshots/%04d-%02d-%02d_%02d-%02d-%02d" % [t.year, t.month, t.day, t.hour, t.minute, t.second]
	if dir.begins_with("res://") or dir.begins_with("user://"):
		dir = ProjectSettings.globalize_path(dir)
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


func _resolve_live_dir(raw: String) -> String:
	if raw.is_empty():
		return ""
	var dir := raw
	if dir.begins_with("res://") or dir.begins_with("user://"):
		dir = ProjectSettings.globalize_path(dir)
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


func _load_script(path: String) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_ARRAY:
		_log("ошибка: сценарий не читается или не массив: %s" % path)
		return
	for raw in parsed:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var step: Dictionary = raw
		var t := float(step.get("t", 0.0))
		var action := String(step.get("action", ""))
		match action:
			"press":
				_add_key(t, String(step.get("key", "")), true)
			"release":
				_add_key(t, String(step.get("key", "")), false)
			"hold":
				_add_key(t, String(step.get("key", "")), true)
				_add_key(t + float(step.get("duration", 0.0)), String(step.get("key", "")), false)
			"mouse_move":
				_steps.append({"t": t, "type": "mouse", "dx": float(step.get("dx", 0.0)), "dy": float(step.get("dy", 0.0))})
			"click":
				_steps.append({"t": t, "type": "click", "button": int(step.get("button", 1))})
			_:
				_log("ошибка сценария: неизвестное действие '%s'" % action)
	_steps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))


func _add_key(t: float, key_name: String, pressed: bool) -> void:
	var godot_name := "Escape" if key_name == "Esc" else key_name
	var code := OS.find_keycode_from_string(godot_name)
	if code == KEY_NONE:
		_log("ошибка сценария: неизвестная клавиша '%s'" % key_name)
		return
	_steps.append({"t": t, "type": "key", "keycode": code, "pressed": pressed, "key": key_name})


func _run_steps() -> void:
	while _step_index < _steps.size() and float(_steps[_step_index]["t"]) <= _elapsed:
		_exec(_steps[_step_index])
		_step_index += 1


func _exec(step: Dictionary) -> void:
	match String(step["type"]):
		"key":
			var ev := InputEventKey.new()
			ev.keycode = step["keycode"]
			ev.physical_keycode = step["keycode"]
			ev.pressed = step["pressed"]
			ev.echo = false
			Input.parse_input_event(ev)
			_log("ввод: %s %s" % [step["key"], "нажата" if step["pressed"] else "отпущена"])
		"mouse":
			var dv := Vector2(step["dx"], step["dy"])
			var mv := InputEventMouseMotion.new()
			mv.relative = dv
			mv.position = get_viewport().get_mouse_position() + dv
			Input.parse_input_event(mv)
			_log("ввод: мышь сдвиг (%d, %d)" % [int(dv.x), int(dv.y)])
		"click":
			var button: int = step["button"]
			var pos := get_viewport().get_mouse_position()
			var down := InputEventMouseButton.new()
			down.button_index = button
			down.pressed = true
			down.button_mask = 1 << (button - 1)
			down.position = pos
			Input.parse_input_event(down)
			var up := InputEventMouseButton.new()
			up.button_index = button
			up.pressed = false
			up.position = pos
			Input.parse_input_event(up)
			_log("ввод: клик кнопкой %d" % button)


## Старого инвентаря в игре нет: предмет лежит в руках, в тачке, в кузове пикапа
## или физическим телом в мире (core/item_access.gd). Один раз на живой HUD
## проверяем, что новая модель не откатилась, и пишем результат в лог:
##   * HUD.is_inventory_open() всегда false (заглушка для внешних вызовов);
##   * в HUD нет узла Root/InventoryPanel — старой панели со слотами;
##   * компактный бейдж ноши Root/CarriedLabel на месте.
func _check_inventory() -> void:
	if not is_instance_valid(_hud):
		_hud = get_tree().get_first_node_in_group("hud")
		_inventory_checked = false
	if _hud == null or not _hud.has_method("is_inventory_open"):
		return
	if _inventory_checked:
		return
	_inventory_checked = true
	var problems := PackedStringArray()
	if bool(_hud.call("is_inventory_open")):
		problems.append("HUD.is_inventory_open() == true")
	if _hud.get_node_or_null("Root/InventoryPanel") != null:
		problems.append("в HUD есть устаревший Root/InventoryPanel")
	if _hud.get_node_or_null("Root/CarriedLabel") == null:
		problems.append("в HUD нет бейджа ноши Root/CarriedLabel")
	if problems.is_empty():
		_log("проверка: инвентаря нет, бейдж ноши на месте")
	else:
		_log("ошибка: инвентарь/HUD — %s" % ", ".join(problems))


## Открытие диалога и лавки: смена is_open() у оверлеев (узел создаётся раньше open()).
func _check_overlays() -> void:
	var dialog_open := false
	var shop_open := false
	for node in get_tree().get_nodes_in_group(MinigameBase.OVERLAY_GROUP):
		if not (node is MinigameBase) or not (node as MinigameBase).is_open():
			continue
		dialog_open = dialog_open or (node is DialogUi)
		shop_open = shop_open or (node is ShopUi)
	# Катсцены-диалоги (DialogPlayer) — CanvasLayer, не входят в группу оверлеев.
	for node in get_tree().get_nodes_in_group("dialog_player"):
		if node.has_method("is_open") and bool(node.call("is_open")):
			dialog_open = true
	if dialog_open and not _dialog_was_open:
		_log("событие: диалог открыт")
	if shop_open and not _shop_was_open:
		_log("событие: лавка открыта")
	_dialog_was_open = dialog_open
	_shop_was_open = shop_open


## Посадка и выход из машины: PickupTruck.is_driven() (группа "pickup_truck", см. TRUCK_GROUP в pickup_truck.gd).
func _check_vehicle() -> void:
	if not is_instance_valid(_truck):
		_truck = get_tree().get_first_node_in_group("pickup_truck")
	if _truck == null or not _truck.has_method("is_driven"):
		return
	var driven := bool(_truck.call("is_driven"))
	if driven and not _driven_was:
		_log("событие: посадка в машину")
	elif not driven and _driven_was:
		_log("событие: выход из машины")
	_driven_was = driven


func _on_node_added(node: Node) -> void:
	if node is DialogUi:
		_queue_shot("dialog_open")
		_connect_overlay(node as MinigameBase, "dialog_end")
	elif node.has_method("is_dialog_player"):
		_queue_shot("dialog_open")
		node.connect("finished", _queue_shot.unbind(1).bind("dialog_end"))
		node.connect("cancelled", _queue_shot.bind("dialog_end"))
	elif node is MinigameBase:
		_queue_shot("minigame_start")
		_connect_overlay(node as MinigameBase, "minigame_end")


func _connect_overlay(overlay: MinigameBase, end_label: String) -> void:
	overlay.finished.connect(_queue_shot.unbind(1).bind(end_label))
	overlay.cancelled.connect(_queue_shot.bind(end_label))


func _queue_shot(event_name: String) -> void:
	_shot_counter += 1
	var file := "%03d_%.3f_%s.png" % [_shot_counter, _elapsed, event_name]
	_pending_shots.append({"path": _shots_dir.path_join(file)})
	_log("снимок %s (%s)" % [file, event_name])


func _flush_shots() -> void:
	if _pending_shots.is_empty():
		return
	var image := get_viewport().get_texture().get_image()
	if image == null:
		return
	for shot in _pending_shots:
		var err := image.save_png(String(shot["path"]))
		if err != OK:
			_log("ошибка сохранения снимка %s: %d" % [shot["path"], err])
	_pending_shots.clear()


func _finish() -> void:
	_finishing = true
	_log("сценарий завершён, выход")
	await RenderingServer.frame_post_draw
	_flush_shots()
	get_tree().quit(0)


func _log(text: String) -> void:
	var line := "%8.3f  %s" % [_elapsed, text]
	print("[test-driver] " + line)
	_log_lines.append(line)
	var f := FileAccess.open(_shots_dir.path_join("log.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_log_lines) + "\n")
		f.close()


# ---------------------------------------------------------------------------
# Live-режим: файловый IPC (cmd.json → действия → state.json / frame.png)
# ---------------------------------------------------------------------------

func _run_live(real_delta: float) -> void:
	if not _live_busy:
		_live_poll_acc += real_delta
		if _live_poll_acc >= LIVE_POLL_INTERVAL:
			_live_poll_acc = 0.0
			_poll_live()
	if _live_booted or _live_busy or _elapsed < LIVE_BOOT_DELAY:
		return
	_live_booted = true
	_live_busy = true
	_live_boot_snapshot()


## Стартовый экран для агента: сразу state.json (id 0) и frame.png.
func _live_boot_snapshot() -> void:
	await RenderingServer.frame_post_draw
	var shot_path := _save_live_frame()
	_write_live_state(0, shot_path)
	_live_busy = false
	_log("live: стартовый снимок отдан")


func _poll_live() -> void:
	var cmd_path := _live_dir.path_join("cmd.json")
	if not FileAccess.file_exists(cmd_path):
		return
	var raw := FileAccess.get_file_as_string(cmd_path)
	# Забираем файл сразу: даже если команда битая, второй раз её не читаем.
	DirAccess.remove_absolute(cmd_path)
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		_log("live: cmd.json не JSON-объект — пропуск")
		return
	var cmd: Dictionary = parsed
	var id := int(cmd.get("id", 0))
	if id != 0 and id <= _live_last_id:
		_log("live: команда id=%d уже выполнена — пропуск" % id)
		return
	_live_last_id = id
	_live_busy = true
	var actions: Variant = cmd.get("actions", [])
	var count := 0
	if typeof(actions) == TYPE_ARRAY:
		count = (actions as Array).size()
	_log("live: команда id=%d, действий %d" % [id, count])
	_live_run_command(cmd)


func _live_run_command(cmd: Dictionary) -> void:
	var actions: Variant = cmd.get("actions", [])
	if typeof(actions) == TYPE_ARRAY:
		for raw in actions:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var quit_requested: bool = await _live_do_action(raw)
			if quit_requested:
				_live_busy = false
				return
	var extra := maxf(float(cmd.get("wait", 0.0)), 0.0)
	if extra > 0.0:
		await _live_sleep(extra)
	var shot_path := ""
	if bool(cmd.get("shot", false)):
		await RenderingServer.frame_post_draw
		shot_path = _save_live_frame()
	_write_live_state(_live_last_id, shot_path)
	_live_busy = false


## Одно действие команды. Возвращает true, если игра уже закрывается (quit).
func _live_do_action(action: Dictionary) -> bool:
	var type := String(action.get("type", action.get("action", "")))
	match type:
		"press":
			_live_key(String(action.get("key", "")), true)
		"release":
			_live_key(String(action.get("key", "")), false)
		"hold":
			_live_key(String(action.get("key", "")), true)
			await _live_sleep(maxf(float(action.get("duration", 0.1)), 0.0))
			_live_key(String(action.get("key", "")), false)
		"mouse_move":
			_live_mouse_move(Vector2(float(action.get("dx", 0.0)), float(action.get("dy", 0.0))))
		"click":
			_live_click(int(action.get("button", 1)), get_viewport().get_mouse_position())
			await get_tree().process_frame
		"click_at":
			var pos := Vector2(float(action.get("x", 0.0)), float(action.get("y", 0.0)))
			await _live_click_at(pos, int(action.get("button", 1)))
		"drag":
			var from := Vector2(float(action.get("x1", 0.0)), float(action.get("y1", 0.0)))
			var to := Vector2(float(action.get("x2", 0.0)), float(action.get("y2", 0.0)))
			await _live_drag(from, to, float(action.get("duration", 0.4)), int(action.get("button", 1)))
		"wait":
			await _live_sleep(maxf(float(action.get("duration", 0.1)), 0.0))
		"teleport":
			var tp_player := _find_player()
			if tp_player is Node3D:
				var tp_body := tp_player as Node3D
				var at := tp_body.global_position
				var target := Vector3(float(action.get("x", at.x)), float(action.get("y", at.y)), float(action.get("z", at.z)))
				if action.has("y"):
					tp_body.global_position = target
				else:
					tp_body.global_position = Vector3(target.x, at.y + 0.05, target.z)
				if tp_body is CharacterBody3D:
					(tp_body as CharacterBody3D).velocity = Vector3.ZERO
				_log("live: телепорт в (%.1f, %.1f, %.1f)" % [tp_body.global_position.x, tp_body.global_position.y, tp_body.global_position.z])
		"look":
			var look_player := _find_player()
			if look_player is Node3D:
				var look_body := look_player as Node3D
				if action.has("yaw_deg"):
					look_body.rotation.y = deg_to_rad(float(action.get("yaw_deg")))
				var head: Variant = look_player.get("head")
				if head is Node3D and action.has("pitch_deg"):
					(head as Node3D).rotation.x = deg_to_rad(clampf(float(action.get("pitch_deg")), -89.0, 89.0))
		"weeding":
			await _live_weeding()
		"brewing":
			await _live_brewing()
		"cooling":
			await _live_cooling()
		"fermenting":
			await _live_fermenting()
		"pouring":
			await _live_pouring()
		"baking":
			await _live_baking()
		"smoky":
			await _live_smoky()
		"packing":
			await _live_packing()
		"rubble":
			await _live_rubble()
		"haggle":
			await _live_haggle()
		"give":
			_live_give(String(action.get("item", action.get("item_id", ""))), int(action.get("qty", 1)))
		"text":
			_live_text(String(action.get("value", "")))
			await get_tree().process_frame
		"quit":
			_log("live: quit")
			_write_live_state(_live_last_id, "")
			get_tree().quit(0)
			return true
		_:
			_log("live: неизвестное действие '%s'" % type)
	return false


# ---------------------------------------------------------------------------
# Мини-игры 3D (Minigame3DBase): live-хелперы для агента-тестера
# ---------------------------------------------------------------------------
# Все игры станций теперь 3D (Minigame3DBase): у них нет 2D-холста/кнопок.
# Хелперы ведут прицел (то же, что live-действие look), жмут ЛКМ/ПКМ и клавиши
# через Input.parse_input_event — ровно как ручной ввод. Полное состояние
# процесса агент видит в state.json → process3d (Minigame3DBase._debug_state()).

## Открытый 3D-процесс нужного скрипта (иначе null).
func _live_minigame3d(script_name: String) -> Minigame3DBase:
	var game := Minigame3DBase.active()
	if game == null or not _node_script_ends_with(game, script_name):
		return null
	return game


## Константа скрипта мини-игры (локальные координаты целей на станке).
func _live_3d_const(game: Minigame3DBase, key: String) -> Variant:
	var script := game.get_script() as Script
	if script == null:
		return null
	return script.get_script_constant_map().get(key, null)


## Навести камеру игрока на локальную точку станка (как live-действие look).
func _live_3d_aim(game: Minigame3DBase, local: Vector3) -> void:
	if game.station == null or not is_instance_valid(game.station) or not game.station.is_inside_tree():
		return
	var player := _find_player() as Node3D
	if player == null:
		return
	var target: Vector3 = game.station.to_global(local)
	var head: Variant = player.get("head")
	var cam_pos := player.global_position + Vector3(0.0, 1.65, 0.0)
	if head is Node3D:
		cam_pos = (head as Node3D).global_position
	var d := target - cam_pos
	player.rotation.y = atan2(-d.x, -d.z)
	if head is Node3D:
		(head as Node3D).rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	if game.has_method("_update_aim"):
		game.call("_update_aim")


func _live_3d_click(button: int = MOUSE_BUTTON_LEFT) -> void:
	var pos := get_viewport().get_mouse_position()
	_live_button(button, true, pos)
	_live_button(button, false, pos)


func _live_3d_tap(code: int) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		ev.echo = false
		Input.parse_input_event(ev)


func _live_3d_done(game: Minigame3DBase) -> bool:
	return not is_instance_valid(game) or not game.is_open()


func _live_3d_extra(game: Minigame3DBase) -> Dictionary:
	if not is_instance_valid(game):
		return {}
	return game.call("_debug_state") as Dictionary


## Розлив: ведёт прицел по бутылкам и держит ЛКМ до риски FULL_FILL (0.72).
func _live_pouring() -> void:
	var game := _live_minigame3d("pouring_minigame.gd")
	if game == null:
		_log("live: 3D-розлив не открыт")
		return
	var bottle_x: Variant = _live_3d_const(game, "BOTTLE_X")
	var ty := float(_live_3d_const(game, "BOTTLE_TARGET_Y"))
	var tz := float(_live_3d_const(game, "BOTTLE_Z"))
	if not (bottle_x is Array):
		_log("live: розлив — нет констант целей")
		return
	for i in (bottle_x as Array).size():
		if _live_3d_done(game):
			break
		_live_3d_aim(game, Vector3(float((bottle_x as Array)[i]), ty, tz))
		await get_tree().process_frame
		_live_button(1, true, get_viewport().get_mouse_position())
		var frames := 0
		while frames < 60 * 4 and not _live_3d_done(game):
			await get_tree().process_frame
			frames += 1
			if float((game.get("_fills") as Array)[i]) >= 0.72:
				break
		_live_button(1, false, get_viewport().get_mouse_position())
		await get_tree().process_frame
	_log("live: розлив 3D — fills=%s" % str(_live_3d_extra(game).get("fills", [])))


## Охлаждение: жмёт ЛКМ по котлу, пока жар не войдёт в коридор 22–28 °C.
func _live_cooling() -> void:
	var game := _live_minigame3d("cooling_minigame.gd")
	if game == null:
		_log("live: 3D-охлаждение не открыто")
		return
	var boiler: Variant = _live_3d_const(game, "BOILER_TARGET")
	if not (boiler is Vector3):
		_log("live: охлаждение — нет цели котла")
		return
	_live_3d_aim(game, boiler as Vector3)
	var frames := 0
	while frames < 60 * 90 and not _live_3d_done(game):
		await get_tree().process_frame
		frames += 1
		if not _live_3d_done(game) and float(game.get("_temp")) > 28.6:
			_live_3d_aim(game, boiler as Vector3)
			_live_3d_click()
	_log("live: охлаждение 3D — темп=%.1f" % float(_live_3d_extra(game).get("temp", -1.0)))


## Варка: auto_stir просто дожидается конца; ручная — держит ЛКМ и ведёт прицел
## по кругу радиуса 0.19 вокруг POT_CENTER со скоростью 2.6 рад/с.
func _live_brewing() -> void:
	var game := _live_minigame3d("brewing_minigame.gd")
	if game == null:
		_log("live: 3D-варка сусла не открыта")
		return
	var center_v: Variant = _live_3d_const(game, "POT_CENTER")
	if not (center_v is Vector3):
		_log("live: варка — нет центра котла")
		return
	var center := center_v as Vector3
	var auto_stir := bool(game.get("_auto_stir"))
	var holding := false
	var angle := 0.0
	var frames := 0
	if not auto_stir:
		_live_3d_aim(game, center)
		await get_tree().process_frame
		_live_button(1, true, get_viewport().get_mouse_position())
		holding = true
	while frames < 60 * 40 and not _live_3d_done(game):
		if not auto_stir:
			angle += get_process_delta_time() * 2.6
			_live_3d_aim(game, center + Vector3(cos(angle), 0.0, sin(angle)) * 0.19)
		await get_tree().process_frame
		frames += 1
	if holding and is_instance_valid(game):
		_live_button(1, false, get_viewport().get_mouse_position())
	var extra := _live_3d_extra(game)
	_log("live: варка 3D — прогресс=%.2f, качество=%.2f, авто=%s" % [
		float(extra.get("progress", -1.0)), float(extra.get("quality", -1.0)), str(auto_stir)])


## Брожение: сбивает пену Пробелом и стравливает газ G в зелёной зоне (52–66%).
func _live_fermenting() -> void:
	var game := _live_minigame3d("fermenting_minigame.gd")
	if game == null:
		_log("live: 3D-брожение не открыто")
		return
	var frames := 0
	while frames < 60 * 30 and not _live_3d_done(game):
		await get_tree().process_frame
		frames += 1
		if _live_3d_done(game):
			break
		if float(game.get("_foam")) >= 55.0:
			_live_3d_tap(KEY_SPACE)
		var pressure := float(game.get("_pressure"))
		if pressure >= 52.0 and pressure <= 66.0:
			_live_3d_tap(KEY_G)
	var extra := _live_3d_extra(game)
	_log("live: брожение 3D — прогресс=%.0f, качество=%.2f" % [
		float(extra.get("progress", -1.0)), float(extra.get("quality", -1.0))])


## Прополка: наводится на каждый сорняк и держит ЛКМ до выдёргивания. Рожь не трогает.
func _live_weeding() -> void:
	var game := _live_minigame3d("weeding_minigame.gd")
	if game == null:
		_log("live: 3D-прополка не открыта")
		return
	var pulled := 0
	var frames := 0
	while frames < 60 * 60 and not _live_3d_done(game):
		await get_tree().process_frame
		frames += 1
		if _live_3d_done(game):
			break
		var extra := _live_3d_extra(game)
		var target: Variant = null
		for raw in extra.get("plant_list", []):
			var plant: Dictionary = raw
			if String(plant.get("kind", "")) == "weed" and String(plant.get("state", "")) == "idle":
				target = plant.get("local")
				break
		if not (target is Array):
			break
		var loc: Array = target as Array
		var left_before := int(extra.get("weeds_left", 0))
		_live_3d_aim(game, Vector3(float(loc[0]), float(loc[1]), float(loc[2])))
		await get_tree().process_frame
		frames += 1
		_live_button(1, true, get_viewport().get_mouse_position())
		var hold := 0
		while hold < 240 and not _live_3d_done(game):
			await get_tree().process_frame
			hold += 1
			frames += 1
			if int(game.get("_weeds_left")) < left_before:
				break
		_live_button(1, false, get_viewport().get_mouse_position())
		pulled += 1
	var extra2 := _live_3d_extra(game)
	_log("live: прополка 3D — дёрнуто %d сорняков, осталось %s" % [
		pulled, str(extra2.get("weeds_left", "?"))])


## Выпечка: полено → топка, жар в «тепло»; кочерга сбивает перегрев.
func _live_baking() -> void:
	var game := _live_minigame3d("baking_minigame.gd")
	if game == null:
		_log("live: 3D-выпечка не открыта")
		return
	var firebox: Variant = _live_3d_const(game, "FIREBOX")
	var rake_t: Variant = _live_3d_const(game, "RAKE_TARGET_CENTER")
	var slots: Variant = _live_3d_const(game, "LOG_SLOTS")
	if not (firebox is Vector3) or not (rake_t is Vector3):
		_log("live: выпечка — нет целей печи")
		return
	var frames := 0
	var used_rake := false
	while frames < 60 * 60 and not _live_3d_done(game):
		await get_tree().process_frame
		frames += 1
		if _live_3d_done(game):
			break
		var heat := float(game.get("_heat"))
		var stoke := float(game.get("_stoke"))
		if bool(game.get("_rake_held")):
			if heat <= 0.48:
				_live_3d_aim(game, firebox as Vector3)
				_live_3d_click(MOUSE_BUTTON_RIGHT)
			else:
				_live_3d_aim(game, firebox as Vector3)
				_live_button(1, true, get_viewport().get_mouse_position())
				for _k in 6:
					await get_tree().process_frame
					frames += 1
				_live_button(1, false, get_viewport().get_mouse_position())
				used_rake = true
		elif heat > 0.62 and stoke > 0.42:
			_live_3d_aim(game, rake_t as Vector3)
			await get_tree().process_frame
			frames += 1
			_live_3d_click()
		elif stoke < 0.33 and int(game.get("_logs_left")) > 0 and int(game.get("_held_log")) < 0 \
				and (game.get("_flying") as Array).is_empty():
			var taken: Array = game.get("_log_taken")
			var burned: Array = game.get("_log_burned")
			var index := -1
			for i in taken.size():
				if not bool(taken[i]) and not bool(burned[i]) and i != int(game.get("_held_log")):
					index = i
					break
			if index >= 0 and slots is Array and index < (slots as Array).size():
				_live_3d_aim(game, (slots as Array)[index] as Vector3)
				await get_tree().process_frame
				frames += 1
				_live_3d_click()
				_live_3d_aim(game, firebox as Vector3)
				await get_tree().process_frame
				frames += 1
				_live_3d_click()
	var extra := _live_3d_extra(game)
	_log("live: выпечка 3D — выпечка=%.0f, качество=%.2f, кочерга=%s" % [
		float(extra.get("bake", -1.0)), float(extra.get("quality", -1.0)), str(used_rake)])


## Дымок: бьёт Пробелом только на ровном гуле (|hum − 0.5| ≤ 0.05).
func _live_smoky() -> void:
	var game := _live_minigame3d("smoky_honey_minigame.gd")
	if game == null:
		_log("live: 3D-дымок не открыт")
		return
	var frames := 0
	while frames < 60 * 45 and not _live_3d_done(game):
		await get_tree().process_frame
		frames += 1
		if _live_3d_done(game):
			break
		if absf(float(game.call("_hum")) - 0.5) <= 0.05:
			_live_3d_tap(KEY_SPACE)
	var extra := _live_3d_extra(game)
	_log("live: дымок 3D — качество=%.2f, ступеней=%d" % [
		float(extra.get("final_quality", -1.0)), int(extra.get("level", -1))])


## Ящик «Дюжина»: высокие — в средний ряд, низкие — в крайние.
func _live_packing() -> void:
	var game := _live_minigame3d("packing_dozen_minigame.gd")
	if game == null:
		_log("live: 3D-упаковка не открыта")
		return
	var middle := [4, 5, 6, 7]
	var edge := [0, 1, 2, 3, 8, 9, 10, 11]
	var frames := 0
	while frames < 60 * 45 and not _live_3d_done(game):
		var queue: Array = game.get("_queue")
		var placed: Array = game.get("_placed")
		if placed.size() >= queue.size():
			break
		var tall := bool(queue[placed.size()])
		var slot := -1
		if tall and not middle.is_empty():
			slot = int(middle.pop_front())
		elif not tall and not edge.is_empty():
			slot = int(edge.pop_front())
		elif not middle.is_empty():
			slot = int(middle.pop_front())
		else:
			slot = int(edge.pop_front())
		_live_3d_aim(game, game.call("slot_target_local", slot) as Vector3)
		await get_tree().process_frame
		frames += 1
		_live_3d_click()
		await get_tree().process_frame
		frames += 1
	var extra := _live_3d_extra(game)
	_log("live: упаковка 3D — уложено=%d, качество=%.2f" % [
		int(extra.get("placed", -1)), float(extra.get("quality", -1.0))])


## Завал: убирает доступные брёвна с верхнего ряда.
func _live_rubble() -> void:
	var game := _live_minigame3d("clearing_rubble_minigame.gd")
	if game == null:
		_log("live: 3D-завал не открыт")
		return
	var frames := 0
	while frames < 60 * 45 and not _live_3d_done(game):
		var index := -1
		for i in 7:
			if bool(game.call("_is_available", i)):
				index = i
				break
		if index < 0:
			break
		_live_3d_aim(game, game.call("_slot", index) as Vector3)
		await get_tree().process_frame
		frames += 1
		_live_3d_click()
		await get_tree().process_frame
		frames += 1
	var extra := _live_3d_extra(game)
	_log("live: завал 3D — убрано=%d, качество=%.2f" % [
		int(extra.get("removed", -1)), float(extra.get("quality", -1.0))])


## Торг: останавливает бегунок в зелёной зоне и забирает выручку.
func _live_haggle() -> void:
	var game := _live_minigame3d("haggle_minigame.gd")
	if game == null:
		_log("live: 3D-торг не открыт")
		return
	var frames := 0
	while frames < 60 * 25 and not _live_3d_done(game):
		await get_tree().process_frame
		frames += 1
		if _live_3d_done(game):
			break
		if bool(game.get("_price_named")):
			_live_3d_tap(KEY_SPACE)
			break
		var zone: Dictionary = game.call("zone_at", float(game.get("_position")))
		if String(zone.get("value", "")) == "good":
			_live_3d_tap(KEY_SPACE)
	await get_tree().process_frame
	if not _live_3d_done(game) and bool(game.get("_price_named")):
		_live_3d_tap(KEY_SPACE)
	var result: Dictionary = game.get("_result") if is_instance_valid(game) else {}
	_log("live: торг 3D — зона=%s, цена=%d" % [
		String(result.get("zone", "?")), int(result.get("price", 0))])


## Выдать предметы для live-плейтеста (как из мира: руки → тачка → физ. проп у ног).
func _live_give(item_id: String, qty: int) -> void:
	if item_id.is_empty() or qty <= 0:
		_log("live: give — неверный предмет/количество")
		return
	var ia_script := load("res://core/item_access.gd") as Script
	if ia_script == null:
		_log("live: give — ItemAccess не загрузился")
		return
	var player := _find_player() as Node3D
	var at := player.global_position if player != null else Vector3.ZERO
	var given: int = ia_script.give_near(get_tree(), at, item_id, qty, true)
	_log("live: выдано %s ×%d (реально %d)" % [item_id, qty, given])


func _live_key(key_name: String, pressed: bool) -> void:
	var godot_name := "Escape" if key_name == "Esc" else key_name
	var code := OS.find_keycode_from_string(godot_name)
	if code == KEY_NONE:
		_log("live: неизвестная клавиша '%s'" % key_name)
		return
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	ev.echo = false
	Input.parse_input_event(ev)
	_log("ввод: %s %s" % [key_name, "нажата" if pressed else "отпущена"])


func _live_mouse_move(dv: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.relative = dv
	mv.position = get_viewport().get_mouse_position() + dv
	Input.parse_input_event(mv)
	_log("ввод: мышь сдвиг (%d, %d)" % [int(dv.x), int(dv.y)])


## Движение мыши в точку экрана (позиция + relative, плюс warp_mouse).
func _live_motion_to(pos: Vector2, held_button: int = 0) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	motion.relative = pos - get_viewport().get_mouse_position()
	if held_button > 0:
		motion.button_mask = 1 << (held_button - 1)
	Input.parse_input_event(motion)


func _live_button(button: int, pressed: bool, pos: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.button_mask = (1 << (button - 1)) if pressed else 0
	ev.position = pos
	ev.global_position = pos
	Input.parse_input_event(ev)


func _live_click(button: int, pos: Vector2) -> void:
	_live_button(button, true, pos)
	_live_button(button, false, pos)
	_log("ввод: клик кнопкой %d в (%d, %d)" % [button, int(pos.x), int(pos.y)])


## Клик в точку экрана: motion → warp_mouse → кадр → down → кадр → up.
func _live_click_at(pos: Vector2, button: int) -> void:
	get_viewport().warp_mouse(pos)
	_live_motion_to(pos)
	await get_tree().process_frame
	_live_button(button, true, pos)
	await get_tree().process_frame
	_live_button(button, false, pos)
	await get_tree().process_frame
	_log("ввод: клик кнопкой %d в (%d, %d)" % [button, int(pos.x), int(pos.y)])


## Плавное перетаскивание: press в start, шаги motion по времени, release в end.
func _live_drag(from: Vector2, to: Vector2, duration: float, button: int) -> void:
	get_viewport().warp_mouse(from)
	_live_motion_to(from)
	await get_tree().process_frame
	_live_button(button, true, from)
	await get_tree().process_frame
	var total_ms := int(maxf(duration, 0.05) * 1000.0)
	var started := Time.get_ticks_msec()
	var guard := 0
	while true:
		var t := clampf(float(Time.get_ticks_msec() - started) / float(total_ms), 0.0, 1.0)
		var pos := from.lerp(to, t)
		get_viewport().warp_mouse(pos)
		_live_motion_to(pos, button)
		if t >= 1.0 or guard >= 600:
			break
		guard += 1
		await get_tree().process_frame
	_live_button(button, false, to)
	await get_tree().process_frame
	_log("ввод: перетаскивание (%d, %d) → (%d, %d), %.2f с" % [int(from.x), int(from.y), int(to.x), int(to.y), duration])


## Текст в фокусный LineEdit: только key-события с unicode (не трогаем методы UI).
func _live_text(value: String) -> void:
	for i in value.length():
		var down := InputEventKey.new()
		down.unicode = value.unicode_at(i)
		down.pressed = true
		down.echo = false
		Input.parse_input_event(down)
		var up := InputEventKey.new()
		up.pressed = false
		up.echo = false
		Input.parse_input_event(up)
	_log("ввод: текст '%s' (%d симв.)" % [value, value.length()])


## Пауза по реальному времени без блокировки кадра.
func _live_sleep(seconds: float) -> void:
	if seconds <= 0.0:
		await get_tree().process_frame
		return
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame


func _save_live_frame() -> String:
	var image := get_viewport().get_texture().get_image()
	if image == null:
		_log("live: кадр не получен")
		return ""
	var path := _live_dir.path_join("frame.png")
	var tmp := path + ".tmp.png"
	if image.save_png(tmp) == OK:
		DirAccess.remove_absolute(path)
		if DirAccess.rename_absolute(tmp, path) == OK:
			return path
		DirAccess.remove_absolute(tmp)
	var err := image.save_png(path)
	if err != OK:
		_log("live: ошибка сохранения кадра: %d" % err)
		return ""
	return path


func _write_live_state(id: int, shot_path: String) -> void:
	var data := _build_live_state(id, shot_path)
	var text := JSON.stringify(data)
	var path := _live_dir.path_join("state.json")
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		_log("live: state.json не открылся на запись: %d" % FileAccess.get_open_error())
		return
	f.store_string(text)
	f.close()
	DirAccess.remove_absolute(path)
	if DirAccess.rename_absolute(tmp, path) != OK:
		var direct := FileAccess.open(path, FileAccess.WRITE)
		if direct != null:
			direct.store_string(text)
			direct.close()


## Только чтение состояния: ничего в игре не меняем.
func _build_live_state(id: int, shot_path: String) -> Dictionary:
	var data := {
		"id": id,
		"time_s": snappedf(_elapsed, 0.001),
		"scene": _live_scene_name(),
		"mouse_mode": _live_mouse_mode(),
		"player": _live_player_state(),
		"prompt": _live_prompt_text(),
		"money": 0,
		"debt": 0,
		"quest": "",
		"overlays": _live_overlays_state(),
		"truck": _live_truck_state(),
		"perf": _live_perf_state(),
		"process3d": _live_process3d_state(),
		"broken_stations": _live_broken_stations(),
		"shot": shot_path,
	}
	var world := get_node_or_null("/root/WorldState")
	var step := ""
	if world != null:
		var money: Variant = world.get("money")
		if typeof(money) == TYPE_INT or typeof(money) == TYPE_FLOAT:
			data["money"] = int(money)
		var debt: Variant = world.get("debt")
		if typeof(debt) == TYPE_INT or typeof(debt) == TYPE_FLOAT:
			data["debt"] = int(debt)
		var raw_step: Variant = world.get("quest_step")
		if typeof(raw_step) == TYPE_STRING:
			step = String(raw_step)
	data["quest"] = step
	var story := get_node_or_null("/root/Story")
	if story != null and story.has_method("get_quest_text"):
		var text: Variant = story.call("get_quest_text", step)
		if typeof(text) == TYPE_STRING and not String(text).is_empty():
			data["quest"] = String(text)
	return data


func _live_scene_name() -> String:
	var tree := get_tree()
	if tree == null:
		return ""
	var scene := tree.current_scene
	if scene == null:
		return ""
	if not scene.scene_file_path.is_empty():
		return scene.scene_file_path.get_file()
	return String(scene.name)


## Метрики кадра для живых замеров (F3-блок и тайминги процесса/физики).
func _live_perf_state() -> Dictionary:
	return {
		"fps": snappedf(Engine.get_frames_per_second(), 0.1),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"tris": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"process_ms": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.01),
		"physics_ms": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.01),
		"objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"preset": GraphicsSettings.get_preset(),
	}


## Активный 3D-процесс (Minigame3DBase.active()) для live-проверок: таймер,
## жар/готовность/качество/качество и что под прицелом. null — процесса нет.
func _live_process3d_state() -> Variant:
	var game := Minigame3DBase.active()
	if game == null or not game.has_method("_debug_state"):
		return null
	return game.call("_debug_state")


## id станков, помеченных сломанными в WorldState (payload.broken).
func _live_broken_stations() -> Array:
	var out: Array = []
	var world := get_node_or_null("/root/WorldState")
	if world == null:
		return out
	var stations: Variant = world.get("stations")
	if not (stations is Dictionary):
		return out
	for station_id in stations:
		var entry: Variant = stations[station_id]
		if entry is Dictionary and (entry as Dictionary).get("payload") is Dictionary:
			if bool(((entry as Dictionary)["payload"] as Dictionary).get("broken", false)):
				out.append(String(station_id))
	return out


func _live_mouse_mode() -> String:
	match Input.mouse_mode:
		Input.MOUSE_MODE_CAPTURED:
			return "captured"
		Input.MOUSE_MODE_VISIBLE:
			return "visible"
		_:
			return "other"


func _find_player() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	var player := tree.get_first_node_in_group("player")
	if player == null:
		var root := tree.root
		if root != null:
			player = root.find_child("Player", true, false)
	return player


func _live_player_state() -> Dictionary:
	var player := _find_player()
	if player == null or not (player is Node3D):
		return {}
	var body := player as Node3D
	var pitch := 0.0
	var head: Variant = player.get("head")
	if head is Node3D:
		pitch = rad_to_deg((head as Node3D).rotation.x)
	var carry := ""
	var comp: Variant = player.get("carry")
	if comp != null and is_instance_valid(comp):
		var held: Variant = comp.get("carried_item_id")
		if typeof(held) == TYPE_STRING:
			carry = String(held)
		if carry.is_empty() and comp.has_method("is_carrying") and bool(comp.call("is_carrying")):
			if comp.has_method("get_carried_display_name"):
				carry = String(comp.call("get_carried_display_name"))
	var pos := body.global_position
	return {
		"pos": [snappedf(pos.x, 0.001), snappedf(pos.y, 0.001), snappedf(pos.z, 0.001)],
		"yaw_deg": snappedf(wrapf(rad_to_deg(body.rotation.y), -180.0, 180.0), 0.01),
		"pitch_deg": snappedf(wrapf(pitch, -180.0, 180.0), 0.01),
		"carry": carry,
		"input_locked": bool(player.get("input_locked")),
	}


## Подсказка из HUD, а если её нет — из текущего интерактива под прицелом.
func _live_prompt_text() -> String:
	var tree := get_tree()
	if tree == null:
		return ""
	var hud := tree.get_first_node_in_group("hud")
	if hud != null:
		var label: Variant = hud.get("prompt_label")
		if label is Label:
			var text := (label as Label).text.strip_edges()
			if not text.is_empty():
				return text
	var player := _find_player()
	if player == null:
		return ""
	var target: Variant = null
	if player.has_method("get_focus_target"):
		target = player.call("get_focus_target")
	else:
		target = player.get("focus_target")
	if target == null or not is_instance_valid(target) or not target.has_method("get_prompt"):
		return ""
	return String(target.call("get_prompt", player)).strip_edges()


func _live_overlays_state() -> Dictionary:
	var state := {
		"intro": false,
		"dialog": false,
		"shop": false,
		"craft": false,
		"debt": false,
		"inventory": false,
		"pause": false,
		"minigame": false,
	}
	var tree := get_tree()
	if tree == null:
		return state
	for node in tree.get_nodes_in_group(MinigameBase.OVERLAY_GROUP):
		if not (node is MinigameBase) or not (node as MinigameBase).is_open():
			continue
		if node is DialogUi:
			state["dialog"] = true
		elif node is ShopUi:
			state["shop"] = true
		elif node is CraftUi:
			state["craft"] = true
		elif _node_script_ends_with(node, "debt_ui.gd"):
			state["debt"] = true
		else:
			state["minigame"] = true
	for node in tree.get_nodes_in_group("dialog_player"):
		if node.has_method("is_open") and bool(node.call("is_open")):
			state["dialog"] = true
	var hud := tree.get_first_node_in_group("hud")
	if hud != null and hud.has_method("is_inventory_open"):
		state["inventory"] = bool(hud.call("is_inventory_open"))
		var intro: Variant = hud.get("_intro_ui")
		if intro != null and is_instance_valid(intro) and intro is CanvasItem:
			state["intro"] = (intro as CanvasItem).visible
	for node in tree.get_nodes_in_group("pause_menu"):
		if node is CanvasItem and (node as CanvasItem).visible:
			state["pause"] = true
			break
	return state


func _node_script_ends_with(node: Node, file_name: String) -> bool:
	var script: Variant = node.get_script()
	if script is Script:
		var path := (script as Script).resource_path
		return path.ends_with("/" + file_name) or path == file_name
	return false


func _live_truck_state() -> Dictionary:
	var data := {"visible": false, "has_keys": false, "is_driven": false}
	var tree := get_tree()
	if tree == null:
		return data
	if not is_instance_valid(_truck):
		_truck = tree.get_first_node_in_group("pickup_truck")
	if _truck == null:
		return data
	data["visible"] = bool(_truck.get("visible"))
	if _truck.has_method("has_keys"):
		data["has_keys"] = bool(_truck.call("has_keys"))
	if _truck.has_method("is_driven"):
		data["is_driven"] = bool(_truck.call("is_driven"))
	return data
