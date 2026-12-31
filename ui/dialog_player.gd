extends CanvasLayer
## Кинематографичный диалог (docs/REVIVAL_PLAN.md → «Диалоги-катсцены»):
##   * монтаж «план на говорящего»: камера за плечом слушателя смотрит на
##     говорящего (NPC/игрок), плавный переход 0.25 с, raycast от стены;
##   * говорящий NPC плавно поворачивается к игроку, игрок заблокирован, HUD скрыт;
##   * текст внизу по центру печатается ~40 зн/с, имя говорящего над текстом,
##     letterbox; выборы — список под текстом, только кликом мыши;
##   * «инопланетное» бормотание: процедурный синтез (AudioStreamGenerator),
##     короткие слоги синхронно с печатью, свой тембр у персонажа;
##   * E/ЛКМ — допечатать/дальше; пропуска сцены нет. Письма/радио — тот же
##     плеер с camera=false (без камеры, блокировки и letterbox).

signal finished(result: Variant)
signal cancelled()

const DIALOG_PLAYER_GROUP := "dialog_player"
const TYPE_SPEED := 40.0
const CAM_BLEND := 0.26
const NPC_TURN_SPEED := 6.0
const MIX_RATE := 22050.0
const MAX_FRAMES := 1024
const VOICE_PROFILES := {
	"Дед Степан": 96.0, "Баба Нина": 205.0, "Мастер Игнат": 122.0, "Дед Ефим": 108.0,
	"Кредитор": 72.0, "Странник": 140.0, "Купчиха Марья": 190.0, "Горожанин Фёдор": 118.0,
	"Почтальон Прохор": 128.0, "Староста Егор": 102.0, "Судья-старшина": 88.0,
	"Судья-купец": 112.0, "Судья-трактирщик": 100.0, "Водитель Пётр": 124.0,
	"Повариха Аксинья": 198.0,
}

## Совместимость с DialogUi: тесты/журнал читают context.lines и заголовок.
var context: Dictionary = {}
var title := ""
var _script: Dictionary = {}
var _ctx: Dictionary = {}
var _open := false
var _nodes: Dictionary = {}
var _node_id := ""
var _queue: Array = []
var _line_text := ""
var _line_speaker := "npc"
var _typing := false
var _chars := 0.0
var _total_chars := 0
var _next_mumble := 0
var _choices_box: VBoxContainer
var _choice_buttons: Array = []
var _result: Dictionary = {}

# UI
var _top_bar: ColorRect
var _bottom_bar: ColorRect
var _panel: PanelContainer
var _name_label: Label
var _text_label: Label
var _hint_label: Label

# 3D / камера
var _npc: Node3D
var _player: Node3D
var _camera: Camera3D
var _prev_camera: Camera3D
var _hud: CanvasLayer
var _hud_was_visible := true
var _had_hud := false
var _was_locked := false
var _prev_mouse_mode := Input.MOUSE_MODE_VISIBLE
var _npc_orig_yaw := 0.0
var _npc_yaw_target := 0.0
var _cam_from := Vector3.ZERO
var _cam_to := Vector3.ZERO
var _look_from := Vector3.ZERO
var _look_to := Vector3.ZERO
var _blend := 1.0
var _cam_time := 0.0

# Бормотание
var _voice_player: AudioStreamPlayer
var _voice_playback: AudioStreamGeneratorPlayback
var _voice_base := 120.0
var _syll_left := 0
var _syll_total := 1
var _syll_phase := 0.0
var _syll_freq := 120.0
var _syll_noise := 0.0


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false


## script_data — см. core/dialog_library.gd; ctx: npc, player, speaker (имя NPC),
## player_name, camera (bool), start (переопределить стартовый узел).
func open(script_data: Dictionary, ctx: Dictionary = {}) -> void:
	_ctx = ctx
	title = String(ctx.get("title", ctx.get("speaker", "Житель")))
	var override_lines: Array = ctx.get("lines", []) as Array
	if not override_lines.is_empty():
		# Динамические реплики NPC (цены, флаги, суммы) приходят из GDScript.
		_script = {"start": "lines", "nodes": {"lines": {"lines": override_lines}}}
	else:
		_script = script_data.duplicate(true)
	if _script.is_empty() or not (_script.get("nodes", {}) is Dictionary):
		push_warning("DialogPlayer: пустой сценарий для %s" % title)
		queue_free()
		return
	_nodes = _script.get("nodes", {}) as Dictionary
	var start := String(ctx.get("start", ctx.get("start_node", _script.get("start", ""))))
	if not _nodes.has(start) and not _nodes.is_empty():
		start = String((_nodes.keys() as Array)[0])
	context = {"title": title, "lines": _collect_lines(start), "script": String(ctx.get("id", "")), "start": start}
	_write_journal()
	_npc = ctx.get("npc") as Node3D
	_player = ctx.get("player") as Node3D
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node3D
	var speaker := String(ctx.get("speaker", title))
	_voice_base = float(VOICE_PROFILES.get(speaker, 126.0))
	_result = {}
	var use_camera: bool = bool(ctx.get("camera", true)) and _npc != null and _player != null
	if use_camera:
		_enter_cinema()
	else:
		_top_bar.visible = false
		_bottom_bar.visible = false
	_open = true
	visible = true
	add_to_group(DIALOG_PLAYER_GROUP)
	_setup_voice()
	_start_node(start)


## Плоский список реплик сценария от стартового узла (совместимость с DialogUi.context).
func _collect_lines(node_id: String, out: Array = [], seen: Dictionary = {}) -> Array:
	if node_id == "" or seen.has(node_id):
		return out
	seen[node_id] = true
	var node: Dictionary = _nodes.get(node_id, {}) as Dictionary
	for raw in (node.get("lines", []) as Array):
		if typeof(raw) == TYPE_STRING:
			out.append(String(raw))
		elif typeof(raw) == TYPE_DICTIONARY:
			out.append(String((raw as Dictionary).get("text", "")))
	var next_id := String(node.get("next", ""))
	if next_id != "":
		_collect_lines(next_id, out, seen)
	for raw_choice in (node.get("choices", []) as Array):
		if typeof(raw_choice) == TYPE_DICTIONARY:
			_collect_lines(String((raw_choice as Dictionary).get("next", "")), out, seen)
	return out


func _write_journal() -> void:
	var journal := get_node_or_null("/root/Journal")
	if journal == null or not journal.has_method("add"):
		return
	for line in (context.get("lines", []) as Array):
		journal.call("add", "dialog", "%s: %s" % [title, String(line)])


func is_dialog_player() -> bool:
	return true


func is_open() -> bool:
	return _open


func _enter_cinema() -> void:
	# Снимаем режим мыши ДО set_input_locked(true): тот сам ставит VISIBLE,
	# и раньше в _prev_mouse_mode попадал видимый курсор — после катсцены
	# мышь оставалась на экране.
	_prev_mouse_mode = Input.mouse_mode
	if _player.has_method("set_input_locked"):
		_was_locked = bool(_player.get("input_locked"))
		_player.set_input_locked(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var hud := get_tree().get_first_node_in_group("hud") as CanvasLayer
	if hud != null:
		_hud = hud
		_hud_was_visible = hud.visible
		_had_hud = true
		hud.visible = false
	_npc_orig_yaw = _npc.rotation.y
	var to_player := _player.global_position - _npc.global_position
	_npc_yaw_target = atan2(to_player.x, to_player.z)
	_prev_camera = get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	_camera.name = "DialogCamera"
	_camera.fov = 58.0
	_camera.near = 0.05
	var host: Node = get_tree().current_scene
	if host == null:
		host = get_tree().root
	host.add_child(_camera)
	_cam_to = _player.global_position + Vector3(0.0, 1.65, 0.0)
	_look_to = _npc.global_position + Vector3(0.0, 1.45, 0.0)
	_cam_from = _cam_to
	_look_from = _look_to
	_apply_camera(0.0)
	_camera.make_current()


func _apply_camera(offset_side: float) -> void:
	if _camera == null:
		return
	_cam_time += get_process_delta_time()
	var sway := Vector3(0.018 * sin(_cam_time * 1.3), 0.012 * sin(_cam_time * 1.7 + 0.8), 0.0)
	_camera.global_position = _cam_from.lerp(_cam_to, offset_side) + sway
	var look := _look_from.lerp(_look_to, offset_side)
	_camera.look_at(look, Vector3.UP)


func _shot_for(speaker: String) -> void:
	if _camera == null or _npc == null or _player == null:
		return
	var axis := _player.global_position - _npc.global_position
	axis.y = 0.0
	if axis.length() < 0.15:
		axis = Vector3(0.0, 0.0, 1.0)
	axis = axis.normalized()
	var side := axis.cross(Vector3.UP).normalized()
	var npc_head := _npc.global_position + Vector3(0.0, 1.45, 0.0)
	var pl_head := _player.global_position + Vector3(0.0, 1.5, 0.0)
	var target: Vector3
	var cam_pos: Vector3
	if speaker == "player":
		target = pl_head
		cam_pos = _npc.global_position + Vector3(0.0, 1.62, 0.0) - axis * 0.85 + side * 0.72
	else:
		target = npc_head
		cam_pos = _player.global_position + Vector3(0.0, 1.62, 0.0) + axis * 0.85 + side * 0.72
	# Raycast от цели к камере: не проваливаемся в стену/дерево.
	var space := get_viewport().find_world_3d().direct_space_state
	if space != null:
		var dir := cam_pos - target
		var dist := dir.length()
		var query := PhysicsRayQueryParameters3D.create(target, cam_pos)
		var exclude: Array[RID] = []
		if _npc is CollisionObject3D:
			exclude.append((_npc as CollisionObject3D).get_rid())
		if _player is CollisionObject3D:
			exclude.append((_player as CollisionObject3D).get_rid())
		query.exclude = exclude
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit["position"]
			var safe := maxf(target.distance_to(hit_pos) - 0.25, 1.0)
			cam_pos = target + dir / maxf(dist, 0.01) * safe
	_cam_from = _camera.global_position
	_look_from = _look_to
	_cam_to = cam_pos
	_look_to = target
	_blend = 0.0


func _process(delta: float) -> void:
	if not _open:
		return
	# Камера.
	if _camera != null:
		if _blend < 1.0:
			_blend = minf(_blend + delta / CAM_BLEND, 1.0)
			_apply_camera(1.0 - (1.0 - _blend) * (1.0 - _blend))
		else:
			_apply_camera(1.0)
		if _npc != null:
			_npc.rotation.y = lerp_angle(_npc.rotation.y, _npc_yaw_target, clampf(delta * NPC_TURN_SPEED, 0.0, 1.0))
	# Печать текста и слоги.
	if _typing:
		_chars += TYPE_SPEED * delta
		var shown := mini(int(_chars), _total_chars)
		_text_label.visible_characters = shown
		while shown >= _next_mumble and _next_mumble < _total_chars:
			_trigger_syllable()
			_next_mumble += 2 + randi() % 2
		if shown >= _total_chars:
			_finish_typing()
	_fill_voice(delta)


func _start_node(node_id: String) -> void:
	_node_id = node_id
	_result["node"] = node_id
	var node: Dictionary = _nodes.get(node_id, {}) as Dictionary
	if node.is_empty():
		_close()
		return
	_queue.clear()
	for raw in (node.get("lines", []) as Array):
		_queue.append(raw)
	_choices_box.visible = false
	_advance()


func _advance() -> void:
	_choices_box.visible = false
	if _queue.is_empty():
		var node: Dictionary = _nodes.get(_node_id, {}) as Dictionary
		var choices: Array = node.get("choices", []) as Array
		if not choices.is_empty():
			_show_choices(choices)
			return
		var next_id := String(node.get("next", ""))
		if next_id != "" and _nodes.has(next_id):
			_start_node(next_id)
		else:
			_close()
		return
	var raw: Variant = _queue.pop_front()
	var text := ""
	_line_speaker = "npc"
	if typeof(raw) == TYPE_STRING:
		text = String(raw)
	elif typeof(raw) == TYPE_DICTIONARY:
		var rd: Dictionary = raw
		text = String(rd.get("text", ""))
		_line_speaker = String(rd.get("speaker", "npc"))
	_show_line(_line_speaker, text)


func _speaker_display(speaker: String) -> String:
	if speaker == "player":
		return String(_ctx.get("player_name", "Странник"))
	if speaker == "narrator":
		return ""
	return String(_ctx.get("speaker", "Житель"))


func _show_line(speaker: String, text: String) -> void:
	_line_text = text
	_line_speaker = speaker
	var who := _speaker_display(speaker)
	_name_label.text = who
	_name_label.visible = who != ""
	_text_label.text = text
	_text_label.visible_characters = 0
	_total_chars = text.length()
	_chars = 0.0
	_next_mumble = 0
	_typing = _total_chars > 0
	_hint_label.text = ""
	_choices_box.visible = false
	if _line_speaker == "player":
		_voice_base = float(VOICE_PROFILES.get("Странник", 140.0))
	else:
		_voice_base = float(VOICE_PROFILES.get(String(_ctx.get("speaker", "")), _voice_base))
	_shot_for(speaker)
	if not _typing:
		_finish_typing()


func _finish_typing() -> void:
	_typing = false
	_text_label.visible_characters = -1
	_hint_label.text = "E / ЛКМ — далее"


func _show_choices(choices: Array) -> void:
	_typing = false
	for b in _choice_buttons:
		(b as Node).queue_free()
	_choice_buttons.clear()
	for i in choices.size():
		var raw: Variant = choices[i]
		var ch: Dictionary = raw as Dictionary if typeof(raw) == TYPE_DICTIONARY else {"text": String(raw)}
		var button := Button.new()
		button.text = String(ch.get("text", "…"))
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 20)
		button.add_theme_color_override("font_color", Color(0.96, 0.93, 0.84))
		button.add_theme_color_override("font_hover_color", Color(1.0, 0.85, 0.45))
		button.add_theme_color_override("font_pressed_color", Color(1.0, 0.85, 0.45))
		button.add_theme_stylebox_override("normal", _choice_style(Color(0.10, 0.09, 0.08, 0.72)))
		button.add_theme_stylebox_override("hover", _choice_style(Color(0.24, 0.18, 0.08, 0.9)))
		button.add_theme_stylebox_override("pressed", _choice_style(Color(0.30, 0.22, 0.10, 0.95)))
		button.pressed.connect(_on_choice_pressed.bind(i, ch))
		_choices_box.add_child(button)
		_choice_buttons.append(button)
	_choices_box.visible = true
	_hint_label.text = "Выберите ответ мышью"


func _choice_style(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb


func _on_choice_pressed(index: int, ch: Dictionary) -> void:
	if not _open:
		return
	_result["choice"] = String(ch.get("id", str(index)))
	_result["choice_index"] = index
	_result["choice_text"] = String(ch.get("text", ""))
	_choices_box.visible = false
	var say := String(ch.get("say", ch.get("text", "")))
	var next_id := String(ch.get("next", ""))
	# Выбор → реплика игрока → ответ NPC (узел next).
	if say != "":
		_queue.clear()
		_queue.append({"speaker": "player", "text": say})
		if next_id != "" and _nodes.has(next_id):
			_queue.append({"__goto": next_id})
		_advance()
	else:
		if next_id != "" and _nodes.has(next_id):
			_start_node(next_id)
		else:
			_close()


func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	var advance := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			advance = true
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and (key.keycode == KEY_E or key.physical_keycode == KEY_E):
			advance = true
	if event.is_action_pressed("pause_menu") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel()
		return
	if not advance:
		return
	get_viewport().set_input_as_handled()
	if _choices_box.visible:
		return
	if _typing:
		_chars = float(_total_chars)
		_text_label.visible_characters = -1
		_finish_typing()
		return
	# Отложенная команда перехода (после реплики игрока).
	if not _queue.is_empty() and typeof(_queue[0]) == TYPE_DICTIONARY and (_queue[0] as Dictionary).has("__goto"):
		var goto := String((_queue.pop_front() as Dictionary)["__goto"])
		_start_node(goto)
		return
	_advance()


func _build_ui() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_top_bar = ColorRect.new()
	_top_bar.color = Color(0.0, 0.0, 0.0, 0.86)
	_top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_bottom = 64.0
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_top_bar)

	_bottom_bar = ColorRect.new()
	_bottom_bar.color = Color(0.0, 0.0, 0.0, 0.86)
	_bottom_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom_bar.offset_top = -112.0
	_bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_bottom_bar)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	margin.offset_left = 120.0
	margin.offset_right = -120.0
	margin.offset_top = -310.0
	margin.offset_bottom = -116.0
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(margin)

	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_END
	center.add_theme_constant_override("separation", 8)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(center)

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.04, 0.045, 0.72)
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	style.content_margin_left = 26.0
	style.content_margin_right = 26.0
	style.content_margin_top = 14.0
	style.content_margin_bottom = 14.0
	_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(vbox)

	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 15)
	_name_label.add_theme_color_override("font_color", Color(0.98, 0.80, 0.45))
	vbox.add_child(_name_label)

	_text_label = Label.new()
	_text_label.add_theme_font_size_override("font_size", 22)
	_text_label.add_theme_color_override("font_color", Color(0.97, 0.95, 0.90))
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.custom_minimum_size = Vector2(760.0, 0.0)
	_text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_text_label)

	_hint_label = Label.new()
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.add_theme_color_override("font_color", Color(0.72, 0.70, 0.64))
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vbox.add_child(_hint_label)

	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 6)
	_choices_box.alignment = BoxContainer.ALIGNMENT_END
	_choices_box.visible = false
	center.add_child(_choices_box)


# --- Бормотание ---
func _setup_voice() -> void:
	if DisplayServer.get_name() == "headless" \
			or AudioServer.get_driver_name().to_lower() == "dummy":
		return
	if _voice_player == null:
		_voice_player = AudioStreamPlayer.new()
		_voice_player.name = "Mumble"
		_voice_player.volume_db = -9.0
		add_child(_voice_player)
		var gen := AudioStreamGenerator.new()
		gen.mix_rate = MIX_RATE
		gen.buffer_length = 0.2
		_voice_player.stream = gen
		_voice_player.play()
		_voice_playback = _voice_player.get_stream_playback() as AudioStreamGeneratorPlayback


func _trigger_syllable() -> void:
	if _line_speaker == "narrator":
		return
	_syll_freq = _voice_base * randf_range(0.82, 1.28)
	_syll_total = int(MIX_RATE * randf_range(0.055, 0.095))
	_syll_left = _syll_total
	_syll_phase = 0.0
	_syll_noise = 0.0


func _fill_voice(_delta: float) -> void:
	if _voice_playback == null:
		return
	var frames := mini(_voice_playback.get_frames_available(), MAX_FRAMES)
	if frames <= 0:
		return
	var buffer := PackedVector2Array()
	buffer.resize(frames)
	for i in frames:
		var s := 0.0
		if _syll_left > 0:
			_syll_left -= 1
			_syll_phase += TAU * _syll_freq / MIX_RATE
			if _syll_phase >= TAU:
				_syll_phase -= TAU
			var t := 1.0 - float(_syll_left) / float(maxi(_syll_total, 1))
			var env := minf(t * 18.0, 1.0) * exp(-t * 4.2) * 0.34
			# «Инопланетный» тембр: пила + синус + щелчок-шум в начале слога.
			var saw := 2.0 * (_syll_phase / TAU) - 1.0
			var tone := sin(_syll_phase) * 0.55 + sin(_syll_phase * 2.02) * 0.25 + saw * 0.25
			_syll_noise = randf_range(-1.0, 1.0) * 0.25
			s = (tone + _syll_noise * (1.0 - t)) * env
		buffer[i] = Vector2(s, s)
	_voice_playback.push_buffer(buffer)


func _restore_cinema() -> void:
	if _camera != null:
		if _prev_camera != null and is_instance_valid(_prev_camera):
			_prev_camera.make_current()
		_camera.queue_free()
		_camera = null
	if _had_hud and _hud != null and is_instance_valid(_hud):
		_hud.visible = _hud_was_visible
	_had_hud = false
	if _player != null and is_instance_valid(_player) and _player.has_method("set_input_locked"):
		_player.set_input_locked(_was_locked)
	if _npc != null and is_instance_valid(_npc):
		_npc.rotation.y = _npc_orig_yaw
	Input.mouse_mode = _prev_mouse_mode


func _close() -> void:
	if not _open:
		return
	_open = false
	_shutdown()
	finished.emit(_result)
	queue_free()


## Отмена (Esc/тесты): закрывает сцену без finished, как DialogUi.cancel().
func cancel() -> void:
	if not _open:
		return
	_open = false
	_shutdown()
	cancelled.emit()
	queue_free()


func _shutdown() -> void:
	visible = false
	remove_from_group(DIALOG_PLAYER_GROUP)
	if _voice_player != null and is_instance_valid(_voice_player):
		_voice_player.stop()
	_voice_playback = null
	_restore_cinema()


func _exit_tree() -> void:
	if _open:
		_open = false
		remove_from_group(DIALOG_PLAYER_GROUP)
		if _voice_player != null and is_instance_valid(_voice_player):
			_voice_player.stop()
		_restore_cinema()
