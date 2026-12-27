extends Node
## Тест-драйвер для агента-тестера (autoload `TestDriver`): скриншоты и подача ввода по JSON-сценарию.
## Включается ТОЛЬКО флагом `--test-driver` в пользовательских аргументах (после `--`):
##   godot --path . -- --test-driver --shots-dir=C:/tmp/shots --shot-every=3 --script=C:/tmp/steps.json [--quit-after=60]
## Без флага модуль ничего не делает: не создаёт узлов, не подписывается на сигналы, не обрабатывает кадры.
## В headless (DisplayServer "headless") тоже ничего не делает.
##
## Сценарий: массив шагов {"t": сек, "action": "press|release|hold|mouse_move|click", "key": "E",
## "dx": 0, "dy": 0, "duration": сек, "button": 1}. Клавиши — имена Godot (A, E, Tab, Escape, Up, ...).
## Снимки: по таймеру (--shot-every) и по событиям: inventory_open, dialog_open/dialog_end,
## minigame_start/minigame_end. Лог: <папка>/log.txt.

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
var _inventory_was_open := false
var _finishing := false
## Реальное время: отсчёт от старта модуля (Time, а не delta — пауза дерева его не гасит).
var _start_msec := 0
var _dialog_was_open := false
var _shop_was_open := false
var _driven_was := false
var _truck: Node = null


func _ready() -> void:
	var args := _collect_args()
	if not args.has("test-driver") or DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_active = true
	# Работаем и на паузе (PauseMenu ставит get_tree().paused): иначе не сработают --quit-after, сценарий и снимки.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_start_msec = Time.get_ticks_msec()
	_shot_every = float(args.get("shot-every", "3"))
	_quit_after = float(args.get("quit-after", "-1"))
	_shots_dir = _resolve_shots_dir(String(args.get("shots-dir", "")))
	_has_script = args.has("script")
	if _has_script:
		_load_script(String(args["script"]))
	RenderingServer.frame_post_draw.connect(_flush_shots)
	get_tree().node_added.connect(_on_node_added)
	_log("старт: shots=%s, every=%.2f, steps=%d, quit_after=%.2f" % [_shots_dir, _shot_every, _steps.size(), _quit_after])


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
	if _finishing:
		return
	if _quit_after >= 0.0:
		if _elapsed >= _quit_after:
			_finish()
	elif _has_script and _step_index >= _steps.size():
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


func _check_inventory() -> void:
	if not is_instance_valid(_hud):
		_hud = get_tree().get_first_node_in_group("hud")
	if _hud == null or not _hud.has_method("is_inventory_open"):
		return
	var open := bool(_hud.call("is_inventory_open"))
	if open and not _inventory_was_open:
		_queue_shot("inventory_open")
	_inventory_was_open = open


## Открытие диалога и лавки: смена is_open() у оверлеев (узел создаётся раньше open()).
func _check_overlays() -> void:
	var dialog_open := false
	var shop_open := false
	for node in get_tree().get_nodes_in_group(MinigameBase.OVERLAY_GROUP):
		if not (node is MinigameBase) or not (node as MinigameBase).is_open():
			continue
		dialog_open = dialog_open or (node is DialogUi)
		shop_open = shop_open or (node is ShopUi)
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
