extends Control
## Финал: когда долг закрыт (EventBus.ending_ready), к дому приезжает друг из
## прошлой жизни и просит в долг — ответ другу и есть выбор концовки:
##   «Дать в долг» (creditor) — кат-сцена: камера выходит из тела и поднимается
##       над героем, над его головой загорается 😈 (3D-знак), потом эпилог;
##   «Отказать» (celebrity) — кат-сцена отъезда: камера летит по дороге в город,
##       потом эпилог;
##   «Открыть школу» (school, если открыта условиями) — камера над долиной.
## Перед выбором (в живой игре) — короткая кат-сцена приезда друга; в headless
## (тесты, сервер) сцены не играются: экран выбора и эпилог доступны сразу.
##
## Экран модальный: Esc не закрывает его, выбор делает игрок. После эпилога
## можно остаться в долине (свободная игра, хозяйство сохраняется) или начать
## новую историю.
##
## Скрипт не тянет class_name: HUD грузит его через preload, поэтому экран
## работает и в чистом клоне, где кэш глобальных классов ещё не собран.

signal closed

## Кат-сцены и фигуру героя/друга грузим по пути: экран не тянет class_name,
## чтобы работать и в чистом клоне, где кэш глобальных классов ещё не собран.
const CutscenePlayerScript := preload("res://ui/cutscene_player.gd")
const FriendScript := preload("res://world/landmarks/friend_visitor.gd")
const P := preload("res://assets/models/custom/phase2_props.gd")

const PANEL_WIDTH := 720.0
## Друг ждёт у крыльца (двор героя; земля там ровная).
const FRIEND_POSITION := Vector3(-2.6, 0.0, 7.4)

var _content: VBoxContainer
var _buttons: Array[Button] = []
var _actions: Array[Callable] = []
var _ending_id := ""
var _is_open := false
var _cutscene_playing := false
var _friend: Node3D = null
var _hero_figure: Node3D = null
var _devil_mark: Node3D = null


func _ready() -> void:
	add_to_group("ending_ui")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_shell()
	visible = false


func _input(event: InputEvent) -> void:
	# Финал нельзя случайно закрыть паузой (Esc здесь ничего не делает,
	# но выбор всегда доступен с клавиатуры: стрелки/Enter/Space и цифры 1–3).
	if not _is_open:
		return
	if event.is_action_pressed("pause_menu"):
		get_viewport().set_input_as_handled()


## Цифры 1–3 — быстрый выбор варианта (верхний ряд и цифровой блок).
func _unhandled_input(event: InputEvent) -> void:
	if not _is_open or not visible or _cutscene_playing:
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
	var index := -1
	match code:
		KEY_1, KEY_KP_1:
			index = 0
		KEY_2, KEY_KP_2:
			index = 1
		KEY_3, KEY_KP_3:
			index = 2
	if index < 0 or index >= _actions.size():
		return
	get_viewport().set_input_as_handled()
	var action := _actions[index]
	if action.is_valid():
		action.call()


## Открыть финал. В живой игре сначала идёт сцена приезда друга, затем — его
## просьба и три ответа; в headless сразу показывается экран выбора.
func open() -> void:
	if _is_open:
		return
	_is_open = true
	_ending_id = ""
	_set_player_locked(true)
	if DisplayServer.get_name() == "headless":
		visible = true
		_show_choice()
		return
	visible = false
	_cutscene_playing = true
	_friend = FriendScript.spawn_at(_scene(), FRIEND_POSITION)
	_play_shots(_arrival_shots(), _on_arrival_finished)


func is_open() -> bool:
	return _is_open


## Экран финала модальный: пока он открыт, игрок не должен ни крутить камеру,
## ни терять курсор — даже если чужая кат-сцена/окно вернули ему управление.
func _process(_delta: float) -> void:
	if not _is_open:
		return
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_input_locked") \
			and not bool(player.get("input_locked")):
		player.set_input_locked(true)
	if DisplayServer.get_name() != "headless" \
			and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ---------------------------------------------------------------------------
# Кат-сцены финала
# ---------------------------------------------------------------------------

func _on_arrival_finished() -> void:
	_cutscene_playing = false
	if not _is_open:
		return
	visible = true
	_show_choice()


func _arrival_shots() -> Array[Dictionary]:
	var fp := FRIEND_POSITION
	return [
		{
			"from": fp + Vector3(9.0, 3.4, 8.6), "to": fp + Vector3(4.6, 2.1, 4.4),
			"look_from": fp + Vector3(-2.0, 1.2, 0.0), "look_to": fp + Vector3(0.0, 1.3, 0.1),
			"duration": 3.4,
			"caption": "Долг закрыт\nВечером у крыльца останавливается машина",
		},
		{
			"from": fp + Vector3(3.0, 1.85, 2.9), "to": fp + Vector3(2.2, 1.62, 2.15),
			"look_from": fp + Vector3(0.0, 1.3, 0.0), "look_to": fp + Vector3(0.0, 1.58, 0.0),
			"duration": 3.2,
			"caption": "Друг из прошлой жизни\n«Слышал, ты расплатился. Одолжи немного?»",
		},
	]


## «Дать в долг»: камера выходит из тела героя и поднимается над ним; над
## головой загорается 😈 (3D-знак), затем камера облетает героя.
func _creditor_shots() -> Array[Dictionary]:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var at := Vector3(0.0, 0.0, 8.0)
	var fwd := Vector3(0.0, 0.0, -1.0)
	if player != null:
		at = player.global_position
		fwd = -player.global_transform.basis.z
		fwd.y = 0.0
		if fwd.length() < 0.01:
			fwd = Vector3(0.0, 0.0, -1.0)
		fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var up := Vector3(0.0, 1.0, 0.0)
	return [
		{
			"from": at + up * 1.6,
			"to": at - fwd * 4.4 + up * 4.6,
			"look_from": at + fwd * 9.0 + up * 1.2,
			"look_to": at + up * 1.6,
			"duration": 4.6,
			"caption": "Ты даёшь в долг\nНе под проценты и не с распиской",
		},
		{
			"from": at - fwd * 4.4 + up * 4.6,
			"to": at - fwd * 3.3 + right * 2.3 + up * 2.4,
			"look_from": at + up * 1.6,
			"look_to": at + up * 1.85,
			"duration": 3.8,
			"caption": "Круг замкнулся\nБеглец от кредиторов стал кредитором",
		},
	]


## «Отказать»: камера уходит от двора и летит по дороге в город (на восток).
func _celebrity_shots() -> Array[Dictionary]:
	return [
		{
			"from": Vector3(-7.0, 3.2, 13.0), "to": Vector3(18.0, 3.6, 54.0),
			"look_from": Vector3(2.0, 1.4, 6.0), "look_to": Vector3(50.0, 1.8, 59.0),
			"duration": 3.6,
			"caption": "Отказ\nТы собираешь вещи",
		},
		{
			"from": Vector3(26.0, 2.9, 57.4), "to": Vector3(62.0, 2.4, 59.0),
			"look_from": Vector3(60.0, 2.0, 59.0), "look_to": Vector3(140.0, 1.9, 59.0),
			"duration": 4.0,
			"caption": "Дорога в город\nНе беглецом — мастером, чьего кваса ждут",
		},
	]


## Показать эпилог выбранной ветки. Публичный — чтобы тесты проверяли текст.
## В обычной игре сначала идёт кат-сцена выбора, и эпилог появляется уже после
## неё. В headless (тесты, выделенный сервер) сцену не запускаем: выбор
## завершается сразу, никого не блокируя.
func choose(ending_id: String) -> void:
	if _cutscene_playing:
		return
	var data: Dictionary = Story.get_ending(ending_id)
	if data.is_empty():
		return
	if DisplayServer.get_name() == "headless":
		_ending_id = ending_id
		_show_epilogue(data)
		return
	_ending_id = ending_id
	_cutscene_playing = true
	# Сцена идёт поверх всего: прячем экран, чтобы кнопки не мигали под полосами.
	visible = false
	match ending_id:
		"creditor":
			_spawn_hero_and_mark()
			_play_shots(_creditor_shots(), _on_choice_cutscene_finished.bind(data))
		"celebrity":
			_play_shots(_celebrity_shots(), _on_choice_cutscene_finished.bind(data))
		_:
			CutscenePlayerScript.play_ending_cutscene(self,
				_on_choice_cutscene_finished.bind(data))


## Кат-сцена выбора закончилась (или её не удалось запустить) — эпилог.
func _on_choice_cutscene_finished(data: Dictionary) -> void:
	_cutscene_playing = false
	_clear_finale_props()
	if not _is_open:
		return
	_show_epilogue(data)


func _scene() -> Node3D:
	return get_tree().current_scene as Node3D


## Проиграть набор кадров на временной камере; по концу — убрать камеру и on_done.
func _play_shots(shots: Array[Dictionary], on_done: Callable) -> void:
	var scene := _scene()
	if scene == null:
		if on_done.is_valid():
			on_done.call()
		return
	var camera := Camera3D.new()
	camera.name = "FinaleCamera"
	camera.fov = 58.0
	scene.add_child(camera)
	var player: Node = CutscenePlayerScript.new()
	get_tree().root.add_child(player)
	var finish := func() -> void:
		if is_instance_valid(camera):
			camera.queue_free()
		if on_done.is_valid():
			on_done.call()
	player.play_sequence(camera, shots, finish)


## Фигура героя (для кадра «камера вышла из тела») — процедурная, в стиле
## жителей долины: рубаха, жилет, брюки, сапоги, голова; смотрит вперёд героя.
func _spawn_hero_and_mark() -> void:
	var scene := _scene()
	if scene == null:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var at := Vector3(0.0, 0.0, 8.0)
	var yaw := 0.0
	if player != null:
		at = player.global_position
		yaw = player.global_rotation.y
	# Герой (виден только в этой сцене: в игре он от первого лица).
	var st: SurfaceTool = P._begin()
	var shirt := Color(0.42, 0.50, 0.36)
	var vest := Color(0.34, 0.25, 0.16)
	var trousers := Color(0.23, 0.25, 0.31)
	var boots := Color(0.19, 0.13, 0.09)
	var skin := P.SKIN
	var hair := Color(0.30, 0.20, 0.12)
	for side: float in [-1.0, 1.0]:
		P._ellipsoid_smooth(st, Vector3(side * 0.11, 0.055, 0.05),
			Vector3(0.065, 0.06, 0.13), 14, 8, boots)
		P._ellipsoid_smooth(st, Vector3(side * 0.11, 0.45, 0.0),
			Vector3(0.08, 0.40, 0.09), 14, 8, trousers)
	P._lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.22, 0.52), Vector2(0.235, 0.74), Vector2(0.225, 1.02),
		Vector2(0.222, 1.26), Vector2(0.225, 1.40), Vector2(0.15, 1.50),
		Vector2(0.085, 1.53),
	], 22, shirt, 0.84, false, true)
	# Жилет поверх рубахи (чуть уже и короче) и ремень.
	P._lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.228, 0.70), Vector2(0.240, 0.92), Vector2(0.232, 1.14),
		Vector2(0.222, 1.30), Vector2(0.205, 1.40),
	], 22, vest, 0.82, false, false)
	P._torus_smooth(st, Vector3(0.0, 0.92, 0.0), 0.238, 0.208, 0.02, 22, 6, boots.lightened(0.08))
	# Голова, волосы, глаза.
	P._ellipsoid_smooth(st, Vector3(0.0, 1.63, 0.01), Vector3(0.115, 0.132, 0.115), 20, 12, skin)
	P._ellipsoid_smooth(st, Vector3(0.0, 1.70, -0.02), Vector3(0.122, 0.085, 0.120), 20, 8, hair)
	P._ellipsoid_smooth(st, Vector3(0.0, 1.62, 0.115), Vector3(0.022, 0.03, 0.026), 10, 6, skin.darkened(0.06))
	for side: float in [-1.0, 1.0]:
		P._ellipsoid_smooth(st, Vector3(side * 0.045, 1.655, 0.105),
			Vector3(0.013, 0.010, 0.008), 10, 6, Color(0.16, 0.12, 0.10))
		# Руки вдоль тела.
		P._ellipsoid_smooth(st, Vector3(side * 0.24, 1.36, 0.0),
			Vector3(0.078, 0.075, 0.072), 14, 8, shirt)
		P._tube_smooth(st, [
			Vector3(side * 0.245, 1.34, 0.0), Vector3(side * 0.29, 1.12, 0.03),
			Vector3(side * 0.30, 0.90, 0.07)], [0.07, 0.062, 0.05], 12, shirt)
		P._ellipsoid_smooth(st, Vector3(side * 0.30, 0.83, 0.08),
			Vector3(0.045, 0.06, 0.045), 12, 7, skin)
	var figure: Node3D = P._finish(st, "HeroFigure")
	scene.add_child(figure)
	figure.global_position = at
	# Фигура построена лицом в +Z, а герой смотрит в -Z своей системы.
	figure.global_rotation = Vector3(0.0, yaw + PI, 0.0)
	_hero_figure = figure
	_devil_mark = _make_devil_mark(scene, at + Vector3(0.0, 2.28, 0.0), yaw)


## 😈 над головой героя: красное лицо, рожки, хитрые глаза и ухмылка (3D-знак;
## шрифты эмодзи в Godot не гарантированы). Смотрит на камеру финального кадра.
func _make_devil_mark(scene: Node3D, at: Vector3, yaw: float) -> Node3D:
	var mark := Node3D.new()
	mark.name = "DevilMark"
	var face_mat := StandardMaterial3D.new()
	face_mat.albedo_color = Color(0.74, 0.18, 0.44)
	face_mat.roughness = 0.55
	face_mat.emission_enabled = true
	face_mat.emission = Color(0.38, 0.06, 0.20)
	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.10, 0.05, 0.08)
	dark_mat.roughness = 0.6
	var horn_mat := StandardMaterial3D.new()
	horn_mat.albedo_color = Color(0.86, 0.24, 0.50)
	horn_mat.roughness = 0.5
	var face := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.16
	sphere.height = 0.32
	sphere.radial_segments = 16
	sphere.rings = 8
	face.mesh = sphere
	face.material_override = face_mat
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.add_child(face)
	for side: float in [-1.0, 1.0]:
		var horn := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.048
		cone.height = 0.17
		cone.radial_segments = 8
		cone.rings = 1
		horn.mesh = cone
		horn.material_override = horn_mat
		horn.position = Vector3(side * 0.10, 0.16, 0.0)
		horn.rotation_degrees = Vector3(0.0, 0.0, -side * 30.0)
		horn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mark.add_child(horn)
		var eye := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.030
		es.height = 0.06
		es.radial_segments = 8
		es.rings = 4
		eye.mesh = es
		eye.material_override = dark_mat
		eye.position = Vector3(side * 0.062, 0.032, 0.14)
		eye.rotation_degrees = Vector3(0.0, 0.0, side * 26.0)
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mark.add_child(eye)
	var grin := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.17, 0.032, 0.02)
	grin.mesh = gm
	grin.material_override = dark_mat
	grin.position = Vector3(0.0, -0.075, 0.145)
	grin.rotation_degrees = Vector3(0.0, 0.0, 0.0)
	grin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.add_child(grin)
	scene.add_child(mark)
	mark.global_position = at
	# Знак смотрит назад, на камеру, которая вышла из тела героя.
	mark.global_rotation = Vector3(0.0, yaw, 0.0)
	return mark


func _clear_finale_props() -> void:
	FriendScript.despawn(get_tree())
	_friend = null
	if _hero_figure != null and is_instance_valid(_hero_figure):
		_hero_figure.queue_free()
	_hero_figure = null
	if _devil_mark != null and is_instance_valid(_devil_mark):
		_devil_mark.queue_free()
	_devil_mark = null


# ---------------------------------------------------------------------------
# Экраны
# ---------------------------------------------------------------------------

## Ответ другу: три ответа = три концовки (школа — если открыта условиями).
func _show_choice() -> void:
	_clear()
	_add_title("Долг закрыт")
	_add_body("Вечером у крыльца останавливается машина. Друг из прошлой жизни — тот, кого ты не видел с самого отъезда.")
	_add_body("— Слышал, ты расплатился. Одолжи немного? Не под проценты, не с распиской. Просто прошу.")
	if Story.is_school_ending_unlocked():
		_add_body("Все три ответа — не «правильный» и «неправильный». Выбор только за тобой.")
	else:
		_add_body("Оба ответа — не «правильный» и «неправильный». Выбор только за тобой.")
	_add_button("Дать в долг", choose.bind("creditor"), "1")
	_add_button("Отказать", choose.bind("celebrity"), "2")
	if Story.is_school_ending_unlocked():
		_add_button("Открыть школу квасоваров", choose.bind("school"), "3")
	_add_hint("Клавиатура: ↑/↓ — выбор, Enter или Пробел — подтвердить, 1–3 — быстрый ответ.")
	_add_hint("После эпилога можно остаться в долине: хозяйство и все станки сохранятся.")
	_focus_first_button()


func _show_epilogue(data: Dictionary) -> void:
	_clear()
	visible = true
	_add_title(String(data.get("title", "Финал")))
	var lines: Array = data.get("lines", [])
	for line in lines:
		_add_body(String(line))
	_add_button(String(data.get("continue_label", "Жить дальше (свободная игра)")), continue_freeplay, "1")
	_add_button("Начать новую историю", restart_story, "2")
	_add_hint("Клавиатура: ↑/↓ — выбор, Enter или Пробел — подтвердить, 1–2 — быстрый выбор.")
	_add_hint("«Начать новую историю» сбросит хозяйство и вернёт День 1.")
	_focus_first_button()


## Записать концовку и вернуться в долину, ничего не сбрасывая.
func continue_freeplay() -> void:
	if _ending_id.is_empty():
		return
	if not Story.enter_freeplay(_ending_id):
		return
	_close()


## Полный рестарт: новая партия с миллионным долгом и Днём 1.
func restart_story() -> void:
	Story.start_new_game()
	_clear_finale_props()
	_is_open = false
	_set_player_locked(false)
	get_tree().reload_current_scene()


func _close() -> void:
	_clear_finale_props()
	_is_open = false
	visible = false
	_set_player_locked(false)
	closed.emit()
	queue_free()


# ---------------------------------------------------------------------------
# UI
# ---------------------------------------------------------------------------

func _build_shell() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.04, 0.86)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.085, 0.095, 0.115, 0.97)
	style.border_color = Color(0.52, 0.42, 0.26)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(margin)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 14)
	margin.add_child(_content)


func _clear() -> void:
	_buttons.clear()
	_actions.clear()
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()


func _add_title(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.74))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(label)


func _add_body(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 16)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(PANEL_WIDTH - 64.0, 0)
	_content.add_child(label)


func _add_hint(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color(0.72, 0.74, 0.68))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(label)


## Кнопка выбора; key_hint (например, "1") дописывается в конец подписи как
## визуальная подсказка клавиши. Фокус по умолчанию — на первой кнопке.
func _add_button(text: String, action: Callable, key_hint: String = "") -> void:
	var button := Button.new()
	button.text = text if key_hint.is_empty() else "%s   [%s]" % [text, key_hint]
	button.custom_minimum_size = Vector2(0, 42)
	button.focus_mode = Control.FOCUS_ALL
	button.pressed.connect(action)
	_content.add_child(button)
	_buttons.append(button)
	_actions.append(action)


func _focus_first_button() -> void:
	if _buttons.is_empty():
		return
	call_deferred("_focus_first_action")


## Отложенный захват фокуса: экран могли пересобрать до конца кадра, поэтому
## ищем первую живую кнопку заново.
func _focus_first_action() -> void:
	if not _is_open or not visible:
		return
	for button in _buttons:
		if button != null and is_instance_valid(button) \
				and not button.is_queued_for_deletion() and button.is_inside_tree():
			button.grab_focus()
			return


func _set_player_locked(locked: bool) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_input_locked"):
		player.set_input_locked(locked)
