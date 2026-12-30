class_name CutscenePlayer
extends CanvasLayer
## Кат-сцены: кинематографичные полосы (letterbox), плавная подпись внизу,
## пропуск по Space / Esc / клику и полёт временной Camera3D по ключевым кадрам.
##
## Использование (узел уже в дереве):
##   var cutscene := CutscenePlayer.new()
##   add_child(cutscene)
##   cutscene.play_sequence(camera, shots, on_done)
##
## shots — Array[Dictionary], каждый кадр:
##   from, to           — позиция камеры в начале и в конце кадра (Vector3);
##   look_from, look_to — точка взгляда в начале и в конце кадра (Vector3);
##   duration           — длительность кадра, сек;
##   caption            — подпись (необязательно); "\n" отделяет заголовок от титра.
##
## Камера должна быть в дереве. Плеер запоминает прежнюю текущую камеру и вернёт
## её в конце. Временную камеру плеер НЕ удаляет — это дело вызывающего кода.
## Плеер одноразовый: после on_done он освобождает себя.
##
## В headless (и если сцена не в дереве) проигрывания нет: on_done вызывается сразу.

const BAR_HEIGHT := 96.0
const BAR_TIME := 0.4
const CAPTION_FADE := 0.6
## Первые секунды пропуск не срабатывает: нажатие «Пробел» из игры не должно
## сразу сбрасывать сцену. Сами нажатия в эти секунды всё равно поглощаются.
const SKIP_GRACE := 0.5
const DEFAULT_DURATION := 4.0
const SKIP_HINT := "[Пробел] Пропустить"
const CAPTION_COLOR := Color(1.0, 0.94, 0.80)
const SUBTITLE_COLOR := Color(0.82, 0.84, 0.80)

var _playing := false
var _elapsed := 0.0
var _shots: Array[Dictionary] = []
var _shot_index := -1
var _shot_time := 0.0
var _camera: Camera3D
var _previous_camera: Camera3D
var _player: Node
var _player_was_locked := false
## HUD (часы, деньги, цель, прицел, миникарта, perf-блок) прячется на время
## кат-сцены, чтобы интерфейс не висел поверх полос и кадра.
var _hud: CanvasLayer = null
var _hud_was_visible := true
var _on_done := Callable()
var _bar_ratio := 0.0
var _bar_tween: Tween

var _top_bar: ColorRect
var _bottom_bar: ColorRect
var _caption_box: VBoxContainer
var _title: Label
var _subtitle: Label
var _hint: Label


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	set_process(false)


# ---------------------------------------------------------------------------
# Публичный API
# ---------------------------------------------------------------------------

## Проигрывает кадры временной камерой. По окончании (или пропуску) возвращает
## прежнюю камеру и управление игроку, убирает полосы и вызывает on_done.
func play_sequence(camera: Camera3D, shots: Array[Dictionary], on_done: Callable) -> void:
	_on_done = on_done
	if _playing:
		push_warning("CutscenePlayer: сцена уже идёт")
		return

	var plan: Array[Dictionary] = []
	for raw in shots:
		var shot := _normalize_shot(raw)
		if not shot.is_empty():
			plan.append(shot)

	var headless := DisplayServer.get_name() == "headless"
	if headless or plan.is_empty() or camera == null or not camera.is_inside_tree() or not is_inside_tree():
		_complete()
		return

	_shots = plan
	_camera = camera
	_previous_camera = camera.get_viewport().get_camera_3d()
	_lock_player(true)
	_set_hud_hidden(true)
	_playing = true
	_elapsed = 0.0
	_shot_time = 0.0
	set_process(true)
	_camera.current = true
	_show_shot(0)
	_tween_bars(1.0)


## Хелпер финальной кат-сцены: медленный подъём над двором и отлёт над
## всей долиной. Вызывается из ending_ui при выборе концовки:
##   CutscenePlayer.play_ending_cutscene(self, on_done)
## Временную камеру создаёт сам хелпер в текущей сцене и удаляет по окончании;
## on_done вызывается уже после того, как полосы уехали.
## Пока идёт сцена, вызывающий UI лучше спрятать (плеер стоит поверх всего).
static func play_ending_cutscene(host: Node, on_done: Callable = Callable()) -> void:
	var tree := host.get_tree()
	var scene := tree.current_scene as Node3D
	if scene == null:
		if on_done.is_valid():
			on_done.call()
		return

	var camera := Camera3D.new()
	camera.name = "EndingCamera"
	camera.fov = 58.0
	scene.add_child(camera)

	# load(), а не имя класса: глобальный кэш class_name может не успеть обновиться
	# (headless-запуск), а скрипт сам себе и так доступен по пути.
	var player: Node = load("res://ui/cutscene_player.gd").new()
	tree.root.add_child(player)
	var finish := func() -> void:
		if is_instance_valid(camera):
			camera.queue_free()
		if on_done.is_valid():
			on_done.call()
	player.play_sequence(camera, _ending_shots(), finish)


# ---------------------------------------------------------------------------
# Проигрывание
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _playing:
		return
	# Смена сцены посреди сцены (F9/новая игра) убивает временную камеру —
	# не падаем на мёртвой ссылке, просто тихо заканчиваем.
	if not is_instance_valid(_camera):
		_playing = false
		set_process(false)
		_set_caption("")
		queue_free()
		return
	_elapsed += delta
	_shot_time += delta

	var duration := float(_shots[_shot_index]["duration"])
	if _shot_time >= duration:
		if _shot_index + 1 >= _shots.size():
			_finish()
			return
		# Остаток времени переносим в следующий кадр, чтобы темп не «дрожал».
		_shot_time -= duration
		_show_shot(_shot_index + 1)
		duration = float(_shots[_shot_index]["duration"])

	var shot := _shots[_shot_index]
	var from: Vector3 = shot["from"]
	var to: Vector3 = shot["to"]
	var look_from: Vector3 = shot["look_from"]
	var look_to: Vector3 = shot["look_to"]
	var eased := smoothstep(0.0, 1.0, clampf(_shot_time / duration, 0.0, 1.0))
	var position := from.lerp(to, eased)
	var target := look_from.lerp(look_to, eased)
	_camera.global_position = position
	if target.distance_squared_to(position) > 0.0001:
		_camera.look_at(target, Vector3.UP)

	# Подпись плавно проявляется в начале кадра и уходит в конце.
	var fade_in := clampf(_shot_time / CAPTION_FADE, 0.0, 1.0)
	var fade_out := clampf((duration - _shot_time) / CAPTION_FADE, 0.0, 1.0)
	_caption_box.modulate.a = smoothstep(0.0, 1.0, minf(fade_in, fade_out))


func _show_shot(index: int) -> void:
	_shot_index = index
	var caption := String(_shots[index]["caption"])
	_set_caption(caption)
	if not caption.is_empty():
		var journal := get_node_or_null("/root/Journal")
		if journal != null:
			journal.call("add", "scene", caption.replace("\n", " — "))


func _input(event: InputEvent) -> void:
	if not _playing:
		return
	if not _is_skip_event(event):
		return
	# Поглощаем нажатие всегда: иначе Esc откроет меню паузы поверх сцены.
	get_viewport().set_input_as_handled()
	if _elapsed >= SKIP_GRACE:
		_finish()


func _is_skip_event(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key := event as InputEventKey
		return key.pressed and not key.echo \
			and (key.keycode == KEY_SPACE or key.keycode == KEY_ESCAPE)
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).pressed
	return false


## Конец сцены: камера возвращается игроку, управление отдаётся обратно,
## полосы уезжают, потом вызывается on_done и плеер удаляется.
func _finish() -> void:
	if not _playing:
		return
	_playing = false
	set_process(false)
	if _previous_camera != null and is_instance_valid(_previous_camera) \
			and _previous_camera.is_inside_tree():
		_previous_camera.make_current()
	_lock_player(false)
	_set_caption("")
	_tween_bars(0.0, _complete)


func _complete() -> void:
	# Сначала возвращаем HUD (внутри него живут экраны финала/эпилога, которые
	# on_done может показать), потом зовём on_done и удаляем плеер.
	_set_hud_hidden(false)
	if _on_done.is_valid():
		_on_done.call()
	queue_free()


## Спрятать/вернуть HUD на время кат-сцены (группа "hud" — CanvasLayer HUD).
func _set_hud_hidden(hidden: bool) -> void:
	if hidden:
		var hud := get_tree().get_first_node_in_group("hud") as CanvasLayer
		if hud != null:
			_hud = hud
			_hud_was_visible = hud.visible
			hud.visible = false
	elif _hud != null and is_instance_valid(_hud):
		_hud.visible = _hud_was_visible
		_hud = null


func _exit_tree() -> void:
	if _hud != null and is_instance_valid(_hud):
		_hud.visible = _hud_was_visible
		_hud = null


func _normalize_shot(raw: Dictionary) -> Dictionary:
	for key in ["from", "to", "look_from", "look_to"]:
		if not raw.has(key):
			push_warning("CutscenePlayer: кадр без поля '%s' пропущен" % key)
			return {}
	return {
		"from": Vector3(raw["from"]),
		"to": Vector3(raw["to"]),
		"look_from": Vector3(raw["look_from"]),
		"look_to": Vector3(raw["look_to"]),
		"duration": maxf(float(raw.get("duration", DEFAULT_DURATION)), 0.1),
		"caption": String(raw.get("caption", "")),
	}


func _lock_player(lock: bool) -> void:
	if lock:
		_player = get_tree().get_first_node_in_group("player")
		if _player == null or not _player.has_method("set_input_locked"):
			_player = null
			return
		_player_was_locked = bool(_player.get("input_locked"))
		_player.set_input_locked(true)
	elif _player != null and is_instance_valid(_player):
		# Возвращаем ровно то состояние, что было до сцены: финал может держать
		# игрока заблокированным, и сцена не должна его «разморозить».
		_player.set_input_locked(_player_was_locked)
		_player = null


# ---------------------------------------------------------------------------
# Интерфейс: полосы, подпись, подсказка
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	_top_bar = _make_bar()
	_top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	add_child(_top_bar)

	_bottom_bar = _make_bar()
	_bottom_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	add_child(_bottom_bar)

	_caption_box = VBoxContainer.new()
	_caption_box.alignment = BoxContainer.ALIGNMENT_END
	_caption_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption_box.add_theme_constant_override("separation", 6)
	_caption_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_caption_box.offset_top = -BAR_HEIGHT - 190.0
	_caption_box.offset_bottom = -BAR_HEIGHT - 24.0
	_caption_box.modulate.a = 0.0
	_caption_box.visible = false
	add_child(_caption_box)

	_title = _make_label(34, CAPTION_COLOR)
	_subtitle = _make_label(19, SUBTITLE_COLOR)
	_caption_box.add_child(_title)
	_caption_box.add_child(_subtitle)

	_hint = Label.new()
	_hint.text = SKIP_HINT
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.add_theme_font_size_override("font_size", 14)
	_hint.add_theme_color_override("font_color", Color(0.78, 0.80, 0.76))
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.offset_left = -260.0
	_hint.offset_right = -24.0
	_hint.offset_top = -BAR_HEIGHT * 0.5 - 10.0
	_hint.offset_bottom = -BAR_HEIGHT * 0.5 + 10.0
	add_child(_hint)

	_set_bar_ratio(0.0)


func _make_bar() -> ColorRect:
	var bar := ColorRect.new()
	bar.color = Color.BLACK
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bar


func _make_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.75))
	label.add_theme_constant_override("outline_size", 6)
	return label


## Заголовок — первая строка подписи, титр — всё остальное.
func _set_caption(caption: String) -> void:
	var lines := caption.split("\n")
	_caption_box.visible = not caption.is_empty()
	_title.text = lines[0] if not lines.is_empty() else ""
	_subtitle.text = " ".join(lines.slice(1)) if lines.size() > 1 else ""
	_subtitle.visible = not _subtitle.text.is_empty()


func _tween_bars(target: float, on_finished: Callable = Callable()) -> void:
	if _bar_tween != null and _bar_tween.is_valid():
		_bar_tween.kill()
	_bar_tween = create_tween()
	_bar_tween.tween_method(_set_bar_ratio, _bar_ratio, target, BAR_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if on_finished.is_valid():
		_bar_tween.tween_callback(on_finished)


func _set_bar_ratio(ratio: float) -> void:
	_bar_ratio = ratio
	var height := BAR_HEIGHT * ratio
	_top_bar.offset_bottom = height
	_bottom_bar.offset_top = -height
	_hint.modulate.a = ratio * 0.85


# ---------------------------------------------------------------------------
# Кадры финала
# ---------------------------------------------------------------------------

## Подъём: от двора вверх к крышам. Отлёт: камера уходит за хребет, видна вся долина.
static func _ending_shots() -> Array[Dictionary]:
	var shots: Array[Dictionary] = [
		{
			"from": Vector3(0.0, 1.7, 9.0), "to": Vector3(0.0, 22.0, 34.0),
			"look_from": Vector3(0.0, 1.6, 0.0), "look_to": Vector3(0.0, 6.0, 0.0),
			"duration": 5.0,
		},
		{
			"from": Vector3(0.0, 22.0, 34.0), "to": Vector3(-50.0, 52.0, 66.0),
			"look_from": Vector3(0.0, 6.0, 0.0), "look_to": Vector3(0.0, 8.0, -6.0),
			"duration": 6.5,
		},
	]
	return shots
