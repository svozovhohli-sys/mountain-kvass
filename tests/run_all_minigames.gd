extends SceneTree
## «Честный» headless-прогон всех мини-игр проекта.
##
## Зачем: остальные тесты (tests/test_step3.gd) проходят станции через
## auto_result()/skip_in_headless() — то есть вообще не открывают мини-игру.
## Здесь каждая игра инстанцируется, открывается с контекстом реальной станции
## и проходится настоящей механикой:
##   • 10 игр на Minigame3DBase (baking/pour/cooling/weeding/brewing/fermenting/
##     haggle/smoky/packing/rubble) открываются в 3D-мире у станка, камера
##     целится в локальные цели, ввод идёт в _unhandled_input;
##   • оставшаяся 2D-игра timing гоняется через SubViewport 1280×720
##     (в headless у корневого окна get_local_mouse_position() даёт мусор,
##     а SubViewport обновляет позицию мыши из push_input());
##   • события мыши/клавиатуры — настоящие InputEventMouseButton / InputEventKey;
##   • время — ручные вызовы `_process(dt)` той же функции, что крутит движок
##     (у игры выставлен set_process(false), dt = 1/60 c, если не указано иное).
##
## Полные сценарии 3D-игр живут в отдельных tests/minigame_<name>_3d.gd;
## здесь для них компактный смоук/контракт: открытие, HUD/бирка/цели,
## успешный/ошибочный результат, отмена, формат finished/auto_result.
##
## Что проверяется для каждой игры:
##   • успешный проход + граничный/ошибочный кейс + отмена;
##   • finished(result) ровно один раз и с валидным форматом результата;
##   • cancelled() на отмену (Esc; у 2D timing — ещё и кнопка «Отмена»);
##   • 2D: панель вписана в viewport 1280×720 (и в 1920×1080), холсты
##     масштабируются вместе с панелью (ui_scale);
##   • сценарий доработал до конца (иначе печатается [BUG] «сценарий прерван»).
##
## Запуск (из корня проекта):
##   godot --headless --path . --script res://tests/run_all_minigames.gd
## Одна игра:
##   godot --headless --path . --script res://tests/run_all_minigames.gd -- --game=pour
## Флаги: --verbose (печатать и успешные проверки), --strict (код возврата 1,
## если найдены [BUG]). По умолчанию код возврата 0 — падения игр это отчёт,
## а не падение самого harness; 1 — только если сам harness не смог прогнать игру.
##
## Игры/алиасы: pour, cooling, brewing, timing, baking, fermenting, packing,
##              rubble, smoky, weeding, haggle.
##
## Скрипт ничего не сохраняет и не коммитит. WorldState (флаги/инвентарь)
## восстанавливается в конце; фиксируется только снимок значений.

## Пути, а не preload: в режиме `--script` глобальные автолоады (WorldState,
## Story) ещё не зарегистрированы на момент компиляции этого файла, поэтому
## preload миниигр падал бы с «Identifier not found: WorldState». load() в
## рантайме компилирует их уже с автолоадами.
const GAME_PATHS := {
	"pour": "res://ui/minigames/pouring_minigame.gd",
	"cooling": "res://ui/minigames/cooling_minigame.gd",
	"brewing": "res://ui/minigames/brewing_minigame.gd",
	"timing": "res://ui/minigames/timing_minigame.gd",
	"baking": "res://ui/minigames/baking_minigame.gd",
	"fermenting": "res://ui/minigames/fermenting_minigame.gd",
	"packing": "res://ui/minigames/packing_dozen_minigame.gd",
	"rubble": "res://ui/minigames/clearing_rubble_minigame.gd",
	"smoky": "res://ui/minigames/smoky_honey_minigame.gd",
	"weeding": "res://ui/minigames/weeding_minigame.gd",
	"haggle": "res://ui/haggle_minigame.gd",
}
const STORY_FORAGE_FLAG := "forage_lesson_done"  # Story.FLAG_FORAGE_LESSON

const VIEW := Vector2i(1280, 720)
const BIG_VIEW := Vector2i(1920, 1080)
const DT := 1.0 / 60.0

const ORDER := [
	"pour", "cooling", "brewing", "timing", "baking", "fermenting",
	"packing", "rubble", "smoky", "weeding", "haggle",
]
const ALIASES := {
	"pouring": "pour", "cooling_minigame": "cooling", "brew": "brewing",
	"timing_minigame": "timing", "bake": "baking", "ferment": "fermenting",
	"packing_dozen": "packing", "pack": "packing", "rubble_clearing": "rubble",
	"clearing": "rubble", "smoky_honey": "smoky", "weed": "weeding",
	"haggle_minigame": "haggle",
}

var _vp: SubViewport
var _world: Node
var _only := ""
var _verbose := false
var _strict := false

var _cur := ""
var _pass := 0
var _fails := 0
var _bugs: Array[String] = []
var _broken_runs: Array[String] = []
var _done_marks: Dictionary = {}
var _sim := 0.0

var _fin := 0
var _cancels := 0
var _results: Array = []
var _saved_flags: Dictionary = {}
var _saved_inventory: Dictionary = {}
func _init() -> void:
	await process_frame
	for arg in OS.get_cmdline_user_args():
		var text := String(arg)
		if text == "--verbose":
			_verbose = true
		elif text == "--strict":
			_strict = true
		elif text.begins_with("--game="):
			_only = ALIASES.get(text.substr(7).strip_edges(), text.substr(7).strip_edges())

	print("=== Empire of Kvass :: честный прогон мини-игр ===")
	print("Godot: %s | headless=%s | viewport=%s" % [
		Engine.get_version_info().get("string", "?"),
		str(DisplayServer.get_name() == "headless"), str(VIEW),
	])

	_world = root.get_node_or_null("WorldState")
	if _world != null:
		_saved_flags = (_world.get("quest_flags") as Dictionary).duplicate(true)
		_saved_inventory = (_world.get("inventory") as Dictionary).duplicate(true)

	await _setup_viewport()
	if not _only.is_empty() and not ORDER.has(_only):
		# Опечатка в --game= — это ошибка запуска harness, а не находка в игре.
		print("[BUG] неизвестная игра '%s'; доступно: %s" % [_only, ", ".join(ORDER)])
		_report()
		quit(1)
		return
	for id in ORDER:
		if not _only.is_empty() and id != _only:
			continue
		await _run_one(id)
	_restore_world()
	_report()
	quit(1 if _strict and _fails > 0 else 0)


func _setup_viewport() -> void:
	_vp = SubViewport.new()
	_vp.size = VIEW
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	await process_frame
	await process_frame


func _restore_world() -> void:
	if _world == null:
		return
	_world.set("quest_flags", _saved_flags)
	_world.set("inventory", _saved_inventory)


# ---------------------------------------------------------------------------
# Отчёт
# ---------------------------------------------------------------------------

func _check(cond: bool, label: String, detail: String = "") -> bool:
	if cond:
		_pass += 1
		if _verbose:
			print("   [ok]   " + label)
		return true
	var text := label if detail.is_empty() else "%s — %s" % [label, detail]
	_fails += 1
	_bugs.append("%s :: %s" % [_cur, text])
	print("   [BUG]  " + text)
	return false


func _note(text: String) -> void:
	print("   [info] " + text)


func _mark_done() -> void:
	_done_marks[_cur] = true


func _report() -> void:
	print("\n=== ИТОГ ===")
	print("Проверок-ok: %d | провалов: %d" % [_pass, _fails])
	for id in _done_marks.keys():
		if not bool(_done_marks[id]):
			print("   [BUG]  сценарий '%s' прерван (SCRIPT ERROR/исключение)" % id)
	if _bugs.is_empty():
		print("Все проверенные мини-игры прошли без замечаний.")
	else:
		print("Найдено замечаний: %d" % _bugs.size())
		for line in _bugs:
			print("  * " + line)


# ---------------------------------------------------------------------------
# Общая обвязка сцен
# ---------------------------------------------------------------------------

func _run_one(id: String) -> void:
	_cur = id
	_done_marks[id] = false
	print("\n=== [%s] %s ===" % [id, _title_of(id)])
	match id:
		"pour": await _test_pour()
		"cooling": await _test_cooling()
		"brewing": await _test_brewing()
		"timing": await _test_timing()
		"baking": await _test_baking()
		"fermenting": await _test_fermenting()
		"packing": await _test_packing()
		"rubble": await _test_rubble()
		"smoky": await _test_smoky()
		"weeding": await _test_weeding()
		"haggle": await _test_haggle()
		_:
			_check(false, "игра не реализована в harness")


func _title_of(id: String) -> String:
	match id:
		"pour": return "PouringMinigame — розлив по бутылкам"
		"cooling": return "CoolingMinigame — охлаждение сусла"
		"brewing": return "BrewingMinigame — варка сусла"
		"timing": return "TimingMinigame — обжарка/кипячение/брожение/розлив"
		"baking": return "BakingMinigame — выпечка сухарей (3D у печи)"
		"fermenting": return "FermentingMinigame — брожение в бочке"
		"packing": return "PackingDozenMinigame — ящик «Дюжина»"
		"rubble": return "ClearingRubbleMinigame — завал"
		"smoky": return "SmokyHoneyMinigame — дымок и соты"
		"weeding": return "WeedingMinigame — прополка"
		"haggle": return "HaggleMinigame — торг (вне ui/minigames)"
	return id


func _spawn(id: String):
	var script: GDScript = load(String(GAME_PATHS.get(id, "")))
	if script == null:
		_check(false, "не удалось загрузить скрипт миниигры '%s'" % id)
		return null
	var game = script.new()
	if game == null:
		_check(false, "не удалось создать экземпляр миниигры '%s'" % id)
		return null
	_vp.add_child(game)
	game.set_process(false)
	game.finished.connect(_on_finished)
	game.cancelled.connect(_on_cancelled)
	return game


func _on_finished(result: Dictionary) -> void:
	_fin += 1
	_results.append(result.duplicate(true))


func _on_cancelled() -> void:
	_cancels += 1


func _open_game(game, ctx: Dictionary) -> void:
	_case_reset()
	game.open(ctx)
	await process_frame
	await process_frame


func _free_game(game) -> void:
	_release_mouse()
	game.queue_free()
	await process_frame


func _case_reset() -> void:
	_fin = 0
	_cancels = 0
	_results.clear()
	_sim = 0.0


func _tick(game, delta: float = DT) -> void:
	_sim += delta
	game.call("_process", delta)


func _ticks(game, count: int, delta: float = DT) -> void:
	for _i in count:
		_tick(game, delta)


## Крутит игру, пока условие истинно; возвращает число тиков.
func _run_until(game, predicate: Callable, max_ticks: int, delta: float = DT) -> int:
	var n := 0
	while n < max_ticks and not bool(predicate.call()):
		_tick(game, delta)
		n += 1
	return n


# ---------------------------------------------------------------------------
# Ввод: настоящие события мыши и клавиатуры
# ---------------------------------------------------------------------------

func _to_vp(canvas: Control, local: Vector2) -> Vector2:
	return canvas.get_global_transform() * local


func _mouse_move(at: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 0
	_vp.push_input(ev)
	await process_frame


func _mouse_down(at: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = true
	ev.position = at
	ev.global_position = at
	Input.parse_input_event(ev)   # состояние кнопки для Input.is_mouse_button_pressed()
	_vp.push_input(ev)            # доставка в gui_input холста
	await process_frame


func _mouse_up(at: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = false
	ev.position = at
	ev.global_position = at
	Input.parse_input_event(ev)
	_vp.push_input(ev)
	await process_frame


func _click(at: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	await _mouse_move(at)
	await _mouse_down(at, button)
	await _mouse_up(at, button)


func _press_key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	_vp.push_input(ev)
	await process_frame
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	_vp.push_input(up)
	await process_frame


func _release_mouse() -> void:
	var pos := Vector2(2, 2)
	Input.parse_input_event(_button_event(MOUSE_BUTTON_LEFT, false, pos))
	Input.parse_input_event(_button_event(MOUSE_BUTTON_RIGHT, false, pos))


func _button_event(button: int, pressed: bool, at: Vector2) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = at
	ev.global_position = at
	return ev


func _find_panel(node: Node) -> PanelContainer:
	if node is PanelContainer:
		return node as PanelContainer
	for child in node.get_children():
		var found := _find_panel(child)
		if found != null:
			return found
	return null


func _find_button(node: Node, prefix: String) -> Button:
	if node is Button and String((node as Button).text).begins_with(prefix):
		return node as Button
	for child in node.get_children():
		var found := _find_button(child, prefix)
		if found != null:
			return found
	return null


func _click_button(game, prefix: String) -> bool:
	var button := _find_button(game, prefix)
	if button == null:
		_check(false, "кнопка '%s' не найдена" % prefix)
		return false
	if button.disabled:
		_check(false, "кнопка '%s' заблокирована" % prefix)
		return false
	await _click(button.get_global_rect().get_center())
	return true


func _press_button(game, prefix: String) -> bool:
	var button := _find_button(game, prefix)
	if button == null:
		_check(false, "кнопка '%s' не найдена" % prefix)
		return false
	button.pressed.emit()
	return true


# ---------------------------------------------------------------------------
# Вёрстка: панель и холсты
# ---------------------------------------------------------------------------

func _transformed_rect(control: Control) -> Rect2:
	var xf := control.get_global_transform()
	var points := [
		xf * Vector2.ZERO,
		xf * Vector2(control.size.x, 0.0),
		xf * Vector2(0.0, control.size.y),
		xf * control.size,
	]
	var rect := Rect2(points[0], Vector2.ZERO)
	for point in points:
		rect = rect.expand(point)
	return rect


func _layout_check(game, label: String) -> void:
	var panel: Control = game.get("_panel")
	if panel == null:
		panel = _find_panel(game)
	if panel == null:
		_check(false, "%s: панель не найдена" % label)
		return
	var rect := _transformed_rect(panel)
	var view_rect := Rect2(Vector2.ZERO, Vector2(_vp.size))
	_check(view_rect.grow(0.6).encloses(rect),
		"%s: панель вписана в %s (%.0f×%.0f при ui_scale=%.3f)" % [
			label, str(_vp.size), rect.size.x, rect.size.y, float(game.get("ui_scale")),
		],
		"панель %s выходит за viewport %s" % [str(rect), str(view_rect)])
	_check(game.size.x <= float(_vp.size.x) + 0.6 and game.size.y <= float(_vp.size.y) + 0.6,
		"%s: корень игры растянут на viewport (%s)" % [label, str(game.size)],
		"корень %s больше viewport %s" % [str(game.size), str(_vp.size)])
	_check_canvas_scale(game, label)


func _check_canvas_scale(game, label: String) -> void:
	var canvases = game.get("_canvases")
	if not (canvases is Array) or (canvases as Array).is_empty():
		return
	var ui := float(game.get("ui_scale"))
	for canvas in canvases:
		var control := canvas as Control
		if control == null:
			continue
		var base: Vector2 = control.get_meta("base_size", Vector2.ZERO)
		if base == Vector2.ZERO:
			continue
		var expected := base * ui
		if control.size.x + 0.6 < expected.x or control.size.y + 0.6 < expected.y:
			_check(false, "%s: холст %s не обрезан" % [label, str(base)],
				"size=%s меньше базы×ui_scale=%s (рисунок обрезается)" % [
					str(control.size), str(expected)])
		else:
			_pass += 1
			if _verbose:
				print("   [ok]   %s: холст %s не меньше базы (size=%s)" % [
					label, str(base), str(control.size)])
			if control.size.y > expected.y + 2.0 or control.size.x > expected.x + 2.0:
				_note("%s: холст %s растянут контейнером — size=%s при базе×ui_scale=%s" % [
					label, str(base), str(control.size), str(expected)])
		if absf(ui - 1.0) > 0.15:
			_check(absf(control.scale.x - ui) < 0.01,
				"%s: холст %s рисуется в масштабе ui_scale" % [label, str(base)],
				("холст %s: scale=%s при ui_scale=%.3f — рисунок в базовых координатах "
				+ "не масштабируется (содержимое остаётся %.0f×%.0f внутри %s)") % [
					str(base), str(control.scale), ui, base.x, base.y, str(control.size),
				])


func _layout_at_big_view(game, label: String) -> void:
	_vp.size = BIG_VIEW
	await process_frame
	await process_frame
	# В headless compute_ui_scale() всегда 1.0 (нет физического окна), поэтому
	# множитель задаём руками — ровно такой, какой вышел бы на окне 1920×1080.
	if game.has_method("_apply_ui_scale"):
		game.call("_apply_ui_scale", 1.5)
	await process_frame
	await process_frame
	_layout_check(game, label + " @1920×1080")
	_vp.size = VIEW
	await process_frame
	await process_frame
	if game.has_method("_apply_ui_scale"):
		game.call("_apply_ui_scale", 1.0)
	await process_frame


# ---------------------------------------------------------------------------
# Проверки результата
# ---------------------------------------------------------------------------

func _once(label: String) -> bool:
	return _check(_fin == 1, "%s: finished() ровно один раз (получено %d)" % [label, _fin],
		"результаты: %s, отмен: %d" % [str(_results), _cancels])


func _result_value() -> String:
	if _results.is_empty():
		return "<нет результата>"
	return String((_results[0] as Dictionary).get("value", "<нет value>"))


func _expect_value(expected: String, label: String) -> void:
	_once(label)
	if _results.is_empty():
		return
	var result: Dictionary = _results[0]
	_check(result.has("value"), "%s: в результате есть value" % label, "результат: %s" % str(result))
	_check(String(result.get("value", "")) == expected,
		"%s: value=%s" % [label, String(result.get("value", ""))],
		"ожидалось value=\"%s\", результат: %s" % [expected, str(result)])
	_check(bool(game_has_result_shape(result)),
		"%s: формат результата валиден" % label, "подозрительный результат: %s" % str(result))


func game_has_result_shape(result: Dictionary) -> bool:
	if result.is_empty():
		return false
	for key in result.keys():
		if not (key is String):
			return false
	return result.has("value") or result.has("quality") or result.has("zone")


func _expect_cancelled(label: String) -> void:
	_check(_cancels == 1, "%s: cancelled() ровно один раз (получено %d)" % [label, _cancels])
	_check(_fin == 0, "%s: после отмены finished() не пришёл" % label, "результаты: %s" % str(_results))


# ---------------------------------------------------------------------------
# Общая 3D-обвязка мини-игр на Minigame3DBase
# ---------------------------------------------------------------------------
# Полные сценарии каждой игры — в tests/minigame_<name>_3d.gd; здесь компактный
# смоук/контракт: открытие у станка, HUD/бирка/цели, результат, отмена.
const M3_STATION_POS := Vector3(10.0, 0.0, 10.0)
## Игрок перед станком (+Z, ~1.6 м): с этой дистанции цели-слоты не перекрывают
## друг друга лучом прицела (как в реальных сценах станций).
const M3_PLAYER_HOME := Vector3(10.0, 0.0, 11.6)

var _m3_world: Node3D = null
var _m3_layer: Node = null
var _m3_player: Node3D = null
var _m3_head: Node3D = null
var _m3_station: Node3D = null
var _m3_carry: Node = null
var _m3_game = null
var _m3_broken := 0


func _m3_on_broken(_info: Dictionary) -> void:
	_m3_broken += 1


func _m3_const(game, key: String) -> Variant:
	var script := game.get_script() as Script
	if script == null:
		return null
	return script.get_script_constant_map().get(key, null)


func _m3_ensure_fixture() -> void:
	if _m3_world != null and is_instance_valid(_m3_world):
		return
	_m3_world = Node3D.new()
	_m3_world.name = "M3TestWorld"
	root.add_child(_m3_world)
	_m3_layer = Node.new()
	_m3_layer.name = "M3TestLayer"
	_m3_layer.add_to_group("minigame_layer")
	root.add_child(_m3_layer)
	_m3_player = Node3D.new()
	_m3_player.name = "M3TestPlayer"
	_m3_player.add_to_group("player")
	_m3_player.position = M3_PLAYER_HOME
	_m3_carry = load("res://entities/player/carry_component.gd").new()
	_m3_carry.name = "CarryComponent"
	_m3_player.add_child(_m3_carry)
	_m3_head = Node3D.new()
	_m3_head.name = "Head"
	_m3_head.position = Vector3(0.0, 1.65, 0.0)
	_m3_player.add_child(_m3_head)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.current = true
	cam.fov = 72.0
	_m3_head.add_child(cam)
	_m3_world.add_child(_m3_player)


func _m3_start(id: String, ctx: Dictionary = {}):
	_m3_ensure_fixture()
	await process_frame
	if _m3_game != null and is_instance_valid(_m3_game):
		if bool(_m3_game.call("is_open")):
			_m3_game.call("cancel")
		_m3_game.free()
	_m3_game = null
	if _m3_station != null and is_instance_valid(_m3_station):
		_m3_station.free()
	_m3_station = null
	var script := load(String(GAME_PATHS.get(id, ""))) as Script
	if script == null:
		_check(false, "не удалось загрузить скрипт 3D-миниигры '%s'" % id)
		return null
	_case_reset()
	_m3_broken = 0
	_m3_player.global_position = M3_PLAYER_HOME
	_m3_player.rotation = Vector3.ZERO
	_m3_head.rotation = Vector3.ZERO
	if bool(_m3_carry.call("is_carrying")):
		_m3_carry.call("consume_carried")
	_m3_station = Node3D.new()
	_m3_station.name = "M3Station"
	_m3_station.position = M3_STATION_POS
	_m3_world.add_child(_m3_station)
	var full_ctx := ctx.duplicate(true)
	full_ctx["station"] = _m3_station
	full_ctx["station_id"] = "test_%s_01" % id
	if not full_ctx.has("station_name"):
		full_ctx["station_name"] = String(full_ctx.get("title", id))
	if not full_ctx.has("title"):
		full_ctx["title"] = String(full_ctx["station_name"])
	var game = script.new()
	_m3_layer.add_child(game)
	game.finished.connect(_on_finished)
	game.cancelled.connect(_on_cancelled)
	game.broken.connect(_m3_on_broken)
	game.set_process(false)
	_m3_game = game
	game.open(full_ctx)
	return game


func _m3_tick(delta: float = DT) -> void:
	if _m3_game == null or not is_instance_valid(_m3_game) or not bool(_m3_game.call("is_open")):
		return
	_sim += delta
	_m3_game.call("_process", delta)


func _m3_aim_local(local: Vector3) -> void:
	if _m3_game == null or not is_instance_valid(_m3_game) or _m3_station == null:
		return
	var target: Vector3 = _m3_station.to_global(local)
	var cam_pos := _m3_player.global_position + Vector3(0.0, 1.65, 0.0)
	var d := target - cam_pos
	_m3_player.rotation.y = atan2(-d.x, -d.z)
	_m3_head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	_m3_tick(0.0001)


func _m3_mouse(button: int, pressed: bool) -> void:
	if _m3_game == null or not is_instance_valid(_m3_game):
		return
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = Vector2(640.0, 360.0)
	ev.global_position = ev.position
	_m3_game.call("_unhandled_input", ev)


func _m3_click_left() -> void:
	_m3_mouse(MOUSE_BUTTON_LEFT, true)
	_m3_mouse(MOUSE_BUTTON_LEFT, false)


func _m3_click_right() -> void:
	_m3_mouse(MOUSE_BUTTON_RIGHT, true)
	_m3_mouse(MOUSE_BUTTON_RIGHT, false)


func _m3_key_event(code: int, pressed: bool) -> void:
	if _m3_game == null or not is_instance_valid(_m3_game):
		return
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	_m3_game.call("_unhandled_input", ev)


func _m3_key(code: int) -> void:
	_m3_key_event(code, true)
	_m3_key_event(code, false)


func _m3_contract(game, label: String, title_part: String) -> void:
	_check(game is MinigameBase, "%s: MinigameBase" % label)
	_check(game is Minigame3DBase, "%s: Minigame3DBase" % label)
	_check(game.is_in_group(MinigameBase.OVERLAY_GROUP), "%s: в группе ui_overlay" % label)
	_check(bool(game.call("is_open")), "%s: is_open()" % label)
	_check(Minigame3DBase.active() == game, "%s: Minigame3DBase.active() — открытая игра" % label)
	_check(game.get("_panel") == null, "%s: 2D-панели нет (действие в 3D-мире)" % label)
	_check(_m3_station.get_node_or_null("Minigame3DWorld") != null,
		"%s: 3D-объекты на станке (Minigame3DWorld)" % label)
	var hud: Dictionary = game.call("hud_state")
	_check(String(hud.get("title", "")).contains(title_part) and not (hud.get("bars") as Array).is_empty(),
		"%s: HUD — название «%s» и шкалы" % [label, String(hud.get("title", ""))])
	var pin: Dictionary = game.call("pin_state")
	_check(bool(pin.get("visible", false)) and String(pin.get("text", "")).contains(title_part),
		"%s: 3D-бирка процесса «%s»" % [label, String(pin.get("text", ""))])
	var dbg: Dictionary = game.call("_debug_state")
	_check(dbg.has("station_id") and dbg.has("time_left") and dbg.has("aimed"),
		"%s: live-состояние процесса (station_id/time_left/aimed)" % label)
	_check(bool(game.call("skip_in_headless")), "%s: skip_in_headless() = true (headless → auto_result)" % label)
	var auto: Dictionary = game.call("auto_result")
	_check(not auto.is_empty() and (game_has_result_shape(auto) or auto.has("kind")),
		"%s: auto_result() непустой и валидного формата" % label)


func _m3_cleanup() -> void:
	if _m3_game != null and is_instance_valid(_m3_game):
		if bool(_m3_game.call("is_open")):
			_m3_game.call("cancel")
		_m3_game.free()
	_m3_game = null
	if _m3_station != null and is_instance_valid(_m3_station):
		_m3_station.free()
	_m3_station = null
	if _m3_layer != null and is_instance_valid(_m3_layer):
		_m3_layer.queue_free()
	_m3_layer = null
	if _m3_world != null and is_instance_valid(_m3_world):
		_m3_world.queue_free()
	_m3_world = null
	_m3_player = null
	_m3_head = null
	_m3_carry = null
	await process_frame
	await process_frame


func _result_dict() -> Dictionary:
	if _results.is_empty():
		return {}
	return _results[0] as Dictionary


func _set_flag(flag: String, value: bool) -> void:
	if _world == null:
		return
	var flags: Dictionary = _world.get("quest_flags")
	if value:
		flags[flag] = true
	else:
		flags.erase(flag)
	_world.set("quest_flags", flags)


# ---------------------------------------------------------------------------
# Розлив (3D у стола розлива)
# ---------------------------------------------------------------------------

func _test_pour() -> void:
	var ctx := {
		"title": "Розлив по бутылкам",
		"hint": "Наводись на бутылку и держи ЛКМ — лей до риски. Меньше — недолив, больше — пена.",
	}

	# A. Три бутылки до нормы: последняя добивается до 0.72 и игра закрывается сама.
	var game = await _m3_start("pour", ctx)
	_m3_contract(game, "pour/3d", "Розлив")
	var bottle_x: Array = _m3_const(game, "BOTTLE_X")
	var ty := float(_m3_const(game, "BOTTLE_TARGET_Y"))
	var tz := float(_m3_const(game, "BOTTLE_Z"))
	for i in 3:
		if _fin > 0:
			break
		_m3_aim_local(Vector3(float(bottle_x[i]), ty, tz))
		_m3_mouse(MOUSE_BUTTON_LEFT, true)
		var guard := 0
		while float((game.get("_fills") as Array)[i]) < 0.72 and _fin == 0 and guard < 400:
			_m3_tick()
			guard += 1
		_m3_mouse(MOUSE_BUTTON_LEFT, false)
	_expect_value("ok", "pour/ok")
	var fills: Array = game.get("_fills")
	var min_fill := 9.0
	for fill in fills:
		min_fill = minf(min_fill, float(fill))
	_check(min_fill >= 0.72 and min_fill <= 1.0,
		"pour/ok: все три бутылки в норме (min fill=%.2f)" % min_fill,
		"заполнения: %s" % str(fills))
	game.call("_try_done")
	_check(_fin == 1, "pour/ok: повторное «Готово» не даёт второго finished",
		"finished получен %d раз(а)" % _fin)
	_note("розлив 3D: %.1f с игрового времени, результат %s; полный сценарий — tests/minigame_pouring_3d.gd" % [
		_sim, str(_results)])

	# B. Недолив: одна бутылка ~0.4 и «Готово» клавишей E.
	game = await _m3_start("pour", ctx)
	bottle_x = _m3_const(game, "BOTTLE_X")
	_m3_aim_local(Vector3(float(bottle_x[0]), ty, tz))
	_m3_mouse(MOUSE_BUTTON_LEFT, true)
	var guard_b := 0
	while float((game.get("_fills") as Array)[0]) < 0.40 and _fin == 0 and guard_b < 300:
		_m3_tick()
		guard_b += 1
	_m3_mouse(MOUSE_BUTTON_LEFT, false)
	_m3_key(KEY_E)
	_expect_value("thin", "pour/thin")

	# C. Перелив/пена: одна бутылка больше 1.0.
	game = await _m3_start("pour", ctx)
	bottle_x = _m3_const(game, "BOTTLE_X")
	_m3_aim_local(Vector3(float(bottle_x[0]), ty, tz))
	_m3_mouse(MOUSE_BUTTON_LEFT, true)
	var guard_c := 0
	while float((game.get("_fills") as Array)[0]) <= 1.05 and _fin == 0 and guard_c < 600:
		_m3_tick()
		guard_c += 1
	_m3_mouse(MOUSE_BUTTON_LEFT, false)
	_check(int(game.call("_overfilled_count")) > 0,
		"pour/foam: перелив зафиксирован (fill=%.2f)" % float((game.get("_fills") as Array)[0]))
	_m3_key(KEY_E)
	_expect_value("foam", "pour/foam")

	# D. Отмена по Esc.
	game = await _m3_start("pour", ctx)
	_m3_tick()
	_m3_key(KEY_ESCAPE)
	_expect_cancelled("pour/cancel-esc")
	await _m3_cleanup()
	_mark_done()


# ---------------------------------------------------------------------------
# Охлаждение (3D у котла)
# ---------------------------------------------------------------------------

func _test_cooling() -> void:
	var ctx := {
		"title": "Охлаждение сусла",
		"hint": "ЛКМ/Пробел у котла — размешать. Поймай 22–28 °C и удержи секунду.",
		"temp": 90.0,
	}
	var game = await _m3_start("cooling", ctx)
	_m3_contract(game, "cooling/3d", "Охлаждение")
	_m3_aim_local(_m3_const(game, "BOILER_TARGET"))
	var guard := 0
	var last_stir := -100
	while _fin == 0 and guard < 6000:
		if float(game.get("_temp")) > 30.5 and guard - last_stir >= 8:
			last_stir = guard
			_m3_click_left()
		_m3_tick()
		guard += 1
	_expect_value("ok", "cooling/ok")
	var temp := float(game.get("_temp"))
	_check(temp >= 22.0 and temp <= 28.0,
		"cooling/ok: сусло поймано в коридоре (%.2f °C)" % temp,
		"финальная температура %.2f °C вне 22–28" % temp)
	_check(int(game.get("_stirs")) > 0, "cooling/ok: размешивания были (%d)" % int(game.get("_stirs")))
	_note("охлаждение 3D: %.1f с игрового времени, результат %s; полный сценарий — tests/minigame_cooling_3d.gd" % [
		_sim, str(_results)])

	# Перестудил: мешаем без остановки, проскакиваем коридор.
	game = await _m3_start("cooling", ctx)
	_m3_aim_local(_m3_const(game, "BOILER_TARGET"))
	guard = 0
	while _fin == 0 and guard < 400:
		if float(game.get("_temp")) > 20.5:
			_m3_click_left()
		_m3_tick()
		guard += 1
	_expect_value("cold", "cooling/cold")
	_check(float(game.get("_temp")) < 20.0,
		"cooling/cold: температура ниже 20 °C (%.2f)" % float(game.get("_temp")))

	# Отмена по Esc.
	game = await _m3_start("cooling", ctx)
	_ticks(game, 30)
	_m3_key(KEY_ESCAPE)
	_expect_cancelled("cooling/cancel")
	await _m3_cleanup()
	_mark_done()


# ---------------------------------------------------------------------------
# Варка сусла (3D у котла)
# ---------------------------------------------------------------------------

func _test_brewing() -> void:
	_set_flag(STORY_FORAGE_FLAG, false)
	var ctx := {"title": "Варка сусла", "auto_stir": true}
	var game = await _m3_start("brewing", ctx)
	_m3_contract(game, "brewing/3d", "Варка")
	_check(game.get("_tray_node") == null and not bool(game.call("_additives_unlocked")),
		"brewing: до урока бабки Нины лоток добавок скрыт")
	var guard := 0
	while _fin == 0 and guard < 1000:
		_m3_tick()
		guard += 1
	_expect_value("ok", "brewing/auto-stir")
	_check(is_equal_approx(float(_result_dict().get("quality", 0.0)), 1.0),
		"brewing/auto-stir: качество 100%% (%.2f)" % float(_result_dict().get("quality", 0.0)))
	_check(String(_result_dict().get("additive", "")) == "",
		"brewing/auto-stir: без добавки additive=\"\"")
	_note("варка 3D: %.1f с игрового времени, результат %s; полный сценарий — tests/minigame_brewing_3d.gd" % [
		_sim, str(_results)])

	# Отмена по Esc.
	game = await _m3_start("brewing", {"title": "Варка сусла"})
	_ticks(game, 30)
	_m3_key(KEY_ESCAPE)
	_expect_cancelled("brewing/cancel")
	await _m3_cleanup()
	_mark_done()


# ---------------------------------------------------------------------------
# Бегунок (обжарка / кипячение / брожение / розлив)
# ---------------------------------------------------------------------------

func _timing_zones(kind: String) -> Array:
	match kind:
		"roast":
			return [
				{"from": 0.0, "to": 0.33, "label": "Светлая", "value": "light"},
				{"from": 0.33, "to": 0.66, "label": "Средняя", "value": "medium"},
				{"from": 0.66, "to": 1.0, "label": "Тёмная", "value": "dark"},
			]
		"boil":
			return [
				{"from": 0.0, "to": 0.42, "label": "Не догрелось", "value": "weak"},
				{"from": 0.42, "to": 0.78, "label": "Кипит ровно", "value": "ok"},
				{"from": 0.78, "to": 1.0, "label": "Убегает!", "value": "spilled"},
			]
		"ferment":
			return [
				{"from": 0.0, "to": 0.34, "label": "Недоброд", "value": "under"},
				{"from": 0.34, "to": 0.72, "label": "Оптимум", "value": "optimal"},
				{"from": 0.72, "to": 1.0, "label": "Перекисает", "value": "over"},
			]
	return []


func _timing_stop(game, lo: float, hi: float) -> float:
	var guard := 0
	while guard < 3000:
		var pos := float(game.get("_position"))
		if pos >= lo and pos <= hi:
			break
		_tick(game)
		guard += 1
	var pos_now := float(game.get("_position"))
	await _click((game.get("_stop_button") as Button).get_global_rect().get_center())
	return pos_now


func _test_timing() -> void:
	var ctx := {
		"title": "Обжарка сухарей",
		"hint": "Останови бегунок. Светлая — мягкий вкус, тёмная — смелая горчинка.",
		"speed": 0.55, "button": "Остановить", "zones": _timing_zones("roast"),
	}

	var game = _spawn("timing")
	await _open_game(game, ctx)
	await _layout_check(game, "timing/roast")
	var pos := await _timing_stop(game, 0.40, 0.60)
	_expect_value("medium", "timing/roast")
	_check(float(_result_dict().get("position", -1.0)) >= 0.33 and float(_result_dict().get("position", -1.0)) <= 0.66,
		"timing/roast: позиция остановки %.3f в зоне «Средняя»" % float(_result_dict().get("position", -1.0)),
		"позиция %.3f, результат %s" % [pos, str(_result_dict())])
	_check(bool(game.get("_stop_button") is Button) and (game.get("_stop_button") as Button).disabled,
		"timing/roast: кнопка «Стоп» заблокирована после остановки")
	_check(not bool(game.get("_moving")), "timing/roast: бегунок остановлен")
	(game.get("_stop_button") as Button).pressed.emit()
	_check(_fin == 1, "timing/roast: повторное нажатие не даёт второго finished",
		"finished получен %d раз(а)" % _fin)
	_note("обжарка: бегунок остановлен на %.3f, результат %s" % [pos, str(_results)])
	await _layout_at_big_view(game, "timing/roast")
	await _free_game(game)

	# Промах: остановка в «Светлой» зоне.
	game = _spawn("timing")
	await _open_game(game, ctx)
	await _timing_stop(game, 0.05, 0.25)
	_expect_value("light", "timing/roast-light")
	await _free_game(game)

	# Кипячение (котёл).
	game = _spawn("timing")
	await _open_game(game, {
		"title": "Кипячение сусла",
		"hint": "Останови бегунок в зелёной зоне — иначе сусло убежит через край.",
		"speed": 0.9, "button": "Стоп", "zones": _timing_zones("boil"),
	})
	await _timing_stop(game, 0.50, 0.70)
	_expect_value("ok", "timing/boil")
	await _free_game(game)

	# Брожение (бочка).
	game = _spawn("timing")
	await _open_game(game, {
		"title": "Брожение в бочке",
		"hint": "Слушай пузырьки: останови, когда бродяга на пике.",
		"speed": 0.42, "button": "Стоп", "zones": _timing_zones("ferment"),
	})
	await _timing_stop(game, 0.45, 0.65)
	_expect_value("optimal", "timing/ferment")
	await _free_game(game)

	# Пустые зоны (защита от падения).
	game = _spawn("timing")
	await _open_game(game, {"title": "Пустые зоны", "speed": 0.8})
	_ticks(game, 10)
	await _click((game.get("_stop_button") as Button).get_global_rect().get_center())
	_expect_value("ok", "timing/no-zones")
	_check(String(_result_dict().get("label", "")) == "",
		"timing/no-zones: подпись пустая", "label=%s" % String(_result_dict().get("label", "")))
	await _free_game(game)

	# Отмена: кнопка и Esc.
	game = _spawn("timing")
	await _open_game(game, ctx)
	await _click_button(game, "Отмен")
	_expect_cancelled("timing/cancel-button")
	await _free_game(game)

	game = _spawn("timing")
	await _open_game(game, ctx)
	await _press_key(KEY_ESCAPE)
	_expect_cancelled("timing/cancel-esc")
	await _free_game(game)
	_mark_done()


# ---------------------------------------------------------------------------
# Выпечка сухарей — 3D-пилот у печи (Minigame3DBase / BakingMinigame)
# ---------------------------------------------------------------------------
const BAKING_OVEN_PATH := "res://stations/milling/oven_station.gd"
const BAKING_GAME_PATH := "res://ui/minigames/baking_minigame.gd"
const BAKING_DT := 1.0 / 60.0
const BAKING_PLAYER_HOME := Vector3(13.1, 0.0, 21.1)

var _b3_world: Node3D = null
var _b3_layer: Node = null
var _b3_player: Node3D = null
var _b3_head: Node3D = null
var _b3_station: Node3D = null
var _b3_carry: Node = null
var _b3_game = null
var _b3_baking_script: Script = null
var _b3_ia: Script = null
var _b3_fin := 0
var _b3_cancel := 0
var _b3_broken := 0
var _b3_results: Array = []
var _b3_props_before: Array = []


func _b3_on_finished(result: Dictionary) -> void:
	_b3_fin += 1
	_b3_results.append(result.duplicate(true))
	_on_finished(result)


func _b3_on_cancelled() -> void:
	_b3_cancel += 1
	_on_cancelled()


func _b3_on_broken(_info: Dictionary) -> void:
	_b3_broken += 1


func _b3_boot() -> void:
	_b3_baking_script = load(BAKING_GAME_PATH) as Script
	var oven_script := load(BAKING_OVEN_PATH) as Script
	_b3_ia = load("res://core/item_access.gd") as Script
	_b3_world = Node3D.new()
	_b3_world.name = "Baking3DTestWorld"
	root.add_child(_b3_world)
	_b3_layer = Node.new()
	_b3_layer.name = "Baking3DTestLayer"
	_b3_layer.add_to_group("minigame_layer")
	root.add_child(_b3_layer)
	_b3_player = Node3D.new()
	_b3_player.name = "Baking3DTestPlayer"
	_b3_player.add_to_group("player")
	_b3_player.position = BAKING_PLAYER_HOME
	_b3_carry = load("res://entities/player/carry_component.gd").new()
	_b3_carry.name = "CarryComponent"
	_b3_player.add_child(_b3_carry)
	_b3_head = Node3D.new()
	_b3_head.name = "Head"
	_b3_head.position = Vector3(0.0, 1.65, 0.0)
	_b3_player.add_child(_b3_head)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.current = true
	cam.fov = 72.0
	_b3_head.add_child(cam)
	_b3_world.add_child(_b3_player)
	_b3_station = oven_script.new() as Node3D
	_b3_station.name = "OvenStation"
	_b3_station.set("station_id", "stepan_oven_01")
	_b3_station.set("station_name", "Печь и сухари")
	_b3_station.position = Vector3(13.1, 0.0, 23.5)
	_b3_station.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	_b3_world.add_child(_b3_station)
	await process_frame
	await process_frame
	_b3_props_before = root.get_tree().get_nodes_in_group("phys_prop").duplicate()


## Запуск процесса через обвязку станции (как StationInteractable.interact, но
## без headless-ветки skip_in_headless — механика идёт по-настоящему).
func _b3_start() -> bool:
	await process_frame
	if _b3_game != null and is_instance_valid(_b3_game):
		if bool(_b3_game.call("is_open")):
			_b3_game.call("cancel")
		_b3_game.free()
	_b3_game = null
	_case_reset()
	_b3_fin = 0
	_b3_cancel = 0
	_b3_broken = 0
	_b3_results.clear()
	_b3_player.global_position = BAKING_PLAYER_HOME
	_b3_player.rotation = Vector3.ZERO
	_b3_head.rotation = Vector3.ZERO
	if bool(_b3_carry.call("is_carrying")):
		_b3_carry.call("consume_carried")
	if int(_b3_ia.count_near(self, _b3_station.global_position, "rye_grain")) == 0:
		_b3_ia.give_near(self, _b3_station.global_position, "rye_grain", 1, true)
	if not bool(_world.call("try_claim", "stepan_oven_01", 0)):
		return false
	var game = _b3_station.call("_build_minigame", _b3_player)
	if game == null:
		return false
	game.finished.connect(_b3_on_finished)
	game.cancelled.connect(_b3_on_cancelled)
	game.broken.connect(_b3_on_broken)
	game.finished.connect(Callable(_b3_station, "_on_minigame_finished"))
	game.cancelled.connect(Callable(_b3_station, "_on_minigame_cancelled"))
	game.broken.connect(Callable(_b3_station, "_on_minigame_broken"))
	game.tree_exited.connect(Callable(_b3_station, "_on_minigame_tree_exited"))
	_b3_station.set("_busy", true)
	_b3_station.set("_minigame", game)
	_b3_layer.add_child(game)
	game.open(_b3_station.call("_make_context", _b3_player))
	game.set_process(false)
	_b3_game = game
	return true


func _b3_tick(dt: float = BAKING_DT) -> void:
	if _b3_game == null or not is_instance_valid(_b3_game) or not bool(_b3_game.call("is_open")):
		return
	_sim += dt
	_b3_game.call("_process", dt)


func _b3_aim_local(local: Vector3) -> void:
	var target: Vector3 = _b3_station.to_global(local)
	var cam_pos := _b3_player.global_position + Vector3(0.0, 1.65, 0.0)
	var d := target - cam_pos
	_b3_player.rotation.y = atan2(-d.x, -d.z)
	_b3_head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	_b3_tick(0.0001)


func _b3_aim(id: String) -> void:
	var consts: Dictionary = _b3_baking_script.get_script_constant_map()
	match id:
		"firebox":
			_b3_aim_local(consts["FIREBOX"])
		"rake":
			_b3_aim_local(consts["RAKE_TARGET_CENTER"])
		_:
			if id.begins_with("log_"):
				_b3_aim_local((consts["LOG_SLOTS"] as Array)[int(id.substr(4))])


func _b3_mouse(button: int, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = Vector2(640.0, 360.0)
	ev.global_position = ev.position
	_b3_game.call("_unhandled_input", ev)


func _b3_click_left() -> void:
	_b3_mouse(MOUSE_BUTTON_LEFT, true)
	_b3_mouse(MOUSE_BUTTON_LEFT, false)


func _b3_click_right() -> void:
	_b3_mouse(MOUSE_BUTTON_RIGHT, true)
	_b3_mouse(MOUSE_BUTTON_RIGHT, false)


func _b3_escape() -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = KEY_ESCAPE
		ev.physical_keycode = KEY_ESCAPE
		ev.pressed = pressed
		_b3_game.call("_unhandled_input", ev)


func _b3_next_log() -> int:
	var taken: Array = _b3_game.get("_log_taken")
	var burned: Array = _b3_game.get("_log_burned")
	for i in taken.size():
		if not bool(taken[i]) and not bool(burned[i]) and i != int(_b3_game.get("_held_log")):
			return i
	return -1


func _b3_throw_log(index: int) -> void:
	_b3_aim("log_%d" % index)
	_b3_click_left()
	_b3_aim("firebox")
	_b3_click_left()
	for _i in 26:
		_b3_tick()


func _b3_cleanup() -> void:
	if _b3_game != null and is_instance_valid(_b3_game):
		if bool(_b3_game.call("is_open")):
			_b3_game.call("cancel")
		_b3_game.free()
		_b3_game = null
	for node in root.get_tree().get_nodes_in_group("phys_prop"):
		if not _b3_props_before.has(node):
			node.queue_free()
	if _b3_world != null and is_instance_valid(_b3_world):
		_b3_world.queue_free()
	if _b3_layer != null and is_instance_valid(_b3_layer):
		_b3_layer.queue_free()
	_b3_world = null
	_b3_layer = null
	await process_frame


func _test_baking() -> void:
	var snap: Dictionary = _world.call("to_dict")
	await _b3_boot()
	var game = _b3_game
	var started := await _b3_start()
	_check(started, "baking: 3D-процесс открыт у печи через обвязку станции")
	if not started:
		await _b3_cleanup()
		_world.call("from_dict", snap)
		return
	game = _b3_game
	_check(Minigame3DBase.active() == game, "baking: Minigame3DBase.active() — открытая выпечка")
	_check(_b3_player.get("input_locked") != true, "baking: 3D-режим не блокирует игрока")
	await _layout_check_3d(game, "baking/3d")

	# 1) Успех: полено → топка, жар в «тепло», кочерга сбивает перегрев.
	_throw_log_for_test()
	var guard := 0
	var used_rake := false
	while _b3_fin == 0 and guard < 6000:
		guard += 1
		if _b3_game == null or not is_instance_valid(_b3_game) or not bool(_b3_game.call("is_open")):
			break
		var heat := float(game.get("_heat"))
		var stoke := float(game.get("_stoke"))
		var rake_held := bool(game.get("_rake_held"))
		if rake_held:
			if heat <= 0.48:
				_b3_click_right()
			else:
				_b3_aim("firebox")
				_b3_mouse(MOUSE_BUTTON_LEFT, true)
				for _k in 6:
					_b3_tick()
				_b3_mouse(MOUSE_BUTTON_LEFT, false)
				used_rake = true
		elif heat > 0.62 and stoke > 0.42:
			_b3_aim("rake")
			_b3_click_left()
		elif stoke < 0.33 and int(game.get("_logs_left")) > 0 and int(game.get("_held_log")) < 0 \
				and (game.get("_flying") as Array).is_empty():
			var index := _b3_next_log()
			if index >= 0:
				_b3_throw_log(index)
		_b3_tick()
	_expect_value("ok", "baking/ok")
	var result: Dictionary = _b3_results[0] if not _b3_results.is_empty() else {}
	_check(float(result.get("bake", 0.0)) >= 100.0,
		"baking/ok: выпечка дошла до 100%% (%.1f)" % float(result.get("bake", 0.0)))
	_check(float(result.get("quality", 0.0)) >= 0.5,
		"baking/ok: качество %.2f" % float(result.get("quality", 0.0)))
	_check(result.has("logs_left") and used_rake, "baking/ok: logs_left в результате, кочерга применялась")
	_note("выпечка 3D: %.1f с игрового времени, поленьев осталось %s, результат %s" % [
		_sim, str(result.get("logs_left")), str(_b3_results)])
	await process_frame
	_check(String(_b3_carry.get("carried_item_id")) == "rye_rusks", "baking/ok: станция выдала сухари (ok→medium)")
	if bool(_b3_carry.call("is_carrying")):
		_b3_carry.call("consume_carried")

	# 2) Таймер истёк у печи: продукт качества 0, печь цела.
	started = await _b3_start()
	game = _b3_game
	for _i in int(ceil(45.5 / BAKING_DT)):
		_b3_tick()
		if _b3_fin > 0:
			break
	_expect_value("over", "baking/timeout-near")
	result = _b3_results[0] if not _b3_results.is_empty() else {}
	_check(float(result.get("quality", 1.0)) == 0.0, "baking/timeout-near: качество 0")
	_check(_b3_broken == 0 and not bool(_b3_station.call("is_broken")),
		"baking/timeout-near: станок цел (игрок был у печи)")
	await process_frame
	if bool(_b3_carry.call("is_carrying")):
		_b3_carry.call("consume_carried")

	# 3) Игрок отошёл ≥4 м при качестве <20% → взрыв, сырьё сгорает, ремонт [E].
	started = await _b3_start()
	game = _b3_game
	_b3_player.global_position = _b3_station.global_position + Vector3(0.0, 0.0, 6.0)
	_b3_tick()
	_b3_tick()
	_check(_b3_broken == 1 and _b3_fin == 0 and _b3_cancel == 0,
		"baking/explode: вдали при качестве <20%% — взрыв без finished/cancelled",
		"broken=%d fin=%d cancel=%d" % [_b3_broken, _b3_fin, _b3_cancel])
	_check(_b3_station.has_meta(Minigame3DBase.META_BROKEN), "baking/explode: визуал поломки (перекос/гарь/дым)")
	_check(bool(_b3_station.call("is_broken")), "baking/explode: печь сломана в WorldState")
	_check(String(_b3_station.call("world_pin_text")) == "Сломано: 1 доска, 1 ткань",
		"baking/explode: бирка «Сломано: 1 доска, 1 ткань»")
	_check(_b3_ia.count_near(self, _b3_station.global_position, "rye_grain") == 0,
		"baking/explode: сырьё сгорело")
	await process_frame
	_check(String(_b3_station.call("get_prompt", _b3_player)).contains("Починить"),
		"baking/explode: подсказка ремонта [E]")
	_b3_ia.give_near(self, _b3_station.global_position, "boards", 1, true)
	_b3_ia.give_near(self, _b3_station.global_position, "cloth", 1, true)
	_b3_station.call("interact", _b3_player)
	_check(not bool(_b3_station.call("is_broken")) and not _b3_station.has_meta(Minigame3DBase.META_BROKEN),
		"baking/repair: [E] с 1 доской и 1 тканью мгновенно чинит печь")
	await process_frame
	if bool(_b3_carry.call("is_carrying")):
		_b3_carry.call("consume_carried")

	# 4) Отмена: Esc у печи отменяет, вдали — нет.
	started = await _b3_start()
	game = _b3_game
	_b3_player.global_position = _b3_station.global_position + Vector3(0.0, 0.0, 6.0)
	_b3_escape()
	_check(_b3_cancel == 0 and Minigame3DBase.active() == game,
		"baking/cancel-far: Esc вдали не отменяет процесс")
	_b3_player.global_position = BAKING_PLAYER_HOME
	_b3_tick()
	_b3_escape()
	_expect_cancelled("baking/cancel")
	await process_frame

	# 5) Контракт headless: auto_result/skip_in_headless как у прежней выпечки.
	var fresh = _b3_baking_script.new()
	_check(bool(fresh.call("skip_in_headless")), "baking: skip_in_headless() = true")
	var auto: Dictionary = fresh.call("auto_result")
	_check(String(auto.get("value", "")) == "ok", "baking: auto_result value=ok")
	fresh.free()

	await _b3_cleanup()
	_world.call("from_dict", snap)
	_mark_done()


## Успешный старт: берём полено, наведясь на верхнее в стопке.
func _throw_log_for_test() -> void:
	_b3_aim("log_5")
	_throw_log(5)
	_b3_aim("firebox")


func _throw_log(index: int) -> void:
	_b3_aim("log_%d" % index)
	_b3_click_left()
	_b3_aim("firebox")
	_b3_click_left()
	for _i in 26:
		_b3_tick()


## Для 3D-игры нет 2D-панели: проверяем, что она не рисует панель и живёт в мире.
func _layout_check_3d(game, label: String) -> void:
	_check(game is MinigameBase, "%s: BakingMinigame — MinigameBase" % label)
	_check(game.is_in_group(MinigameBase.OVERLAY_GROUP), "%s: в группе ui_overlay" % label)
	_check(game.get("_panel") == null, "%s: 2D-панели нет (действие в 3D-мире)" % label)
	var root_3d: Node = _b3_station.get_node_or_null("Minigame3DWorld")
	_check(root_3d != null, "%s: 3D-объекты выпечки на печи" % label)
	var hud: Dictionary = game.call("hud_state")
	_check(String(hud.get("title", "")) == "Выпечка сухарей" and (hud.get("bars") as Array).size() == 4,
		"%s: HUD-полоса (название + 4 шкалы)" % label)
	var pin: Dictionary = game.call("pin_state")
	_check(String(pin.get("text", "")).contains("Выпечка"), "%s: 3D-бирка процесса" % label)
	_check(String(game.get("station_id")) == "stepan_oven_01", "%s: привязана к печи stepan_oven_01" % label)

# ---------------------------------------------------------------------------
# Брожение (3D в бочке)
# ---------------------------------------------------------------------------

func _test_fermenting() -> void:
	var ctx := {"title": "Брожение в бочке", "hint": "Пробел — снять пену, G — сбросить газ в зелёной зоне."}
	var game = await _m3_start("fermenting", ctx)
	_m3_contract(game, "fermenting/3d", "брожения")
	var guard := 0
	while _fin == 0 and guard < 2000:
		var pressure := float(game.get("_pressure"))
		if pressure >= 50.0 and pressure <= 66.0:
			_m3_key(KEY_G)
		elif float(game.get("_foam")) >= 25.0:
			_m3_key(KEY_SPACE)
		_m3_tick()
		guard += 1
	_expect_value("optimal", "fermenting/ok")
	_check(float(_result_dict().get("quality", 0.0)) >= 0.6,
		"fermenting/ok: качество %.2f (база 0.6 + бонусы за газ)" % float(_result_dict().get("quality", 0.0)))
	_check(float(_result_dict().get("progress", 0.0)) >= 100.0,
		"fermenting/ok: брожение дошло до 100%% (%.0f)" % float(_result_dict().get("progress", 0.0)))
	_note("брожение 3D: %.1f с игрового времени, результат %s; полный сценарий — tests/minigame_fermenting_3d.gd" % [
		_sim, str(_results)])

	# Перелив по давлению: ничего не делаем.
	game = await _m3_start("fermenting", ctx)
	guard = 0
	while _fin == 0 and guard < 1000:
		_m3_tick()
		guard += 1
	_expect_value("over", "fermenting/over")
	_check(float(game.get("_pressure")) >= 99.0,
		"fermenting/over: причина — давление (%.0f)" % float(game.get("_pressure")))

	# Отмена по Esc.
	game = await _m3_start("fermenting", ctx)
	_ticks(game, 20)
	_m3_key(KEY_ESCAPE)
	_expect_cancelled("fermenting/cancel")
	await _m3_cleanup()
	_mark_done()


# ---------------------------------------------------------------------------
# Ящик «Дюжина» (3D у упаковочного станка)
# ---------------------------------------------------------------------------

func _test_packing() -> void:
	var ctx := {"title": "Сборка ящика «Дюжина»"}
	var game = await _m3_start("packing", ctx)
	_m3_contract(game, "packing/3d", "Упаковка")
	var queue: Array = game.get("_queue")
	var middle := [4, 5, 6, 7]
	var edge := [0, 1, 2, 3, 8, 9, 10, 11]
	var expected := 0.0
	for i in 12:
		var tall := bool(queue[i])
		var slot := -1
		if tall and not middle.is_empty():
			expected += 1.0
			slot = int(middle.pop_front())
		elif not tall and not edge.is_empty():
			expected += 1.0
			slot = int(edge.pop_front())
		elif not middle.is_empty():
			expected += 0.6
			slot = int(middle.pop_front())
		else:
			expected += 0.6
			slot = int(edge.pop_front())
		_m3_aim_local(game.call("slot_target_local", slot))
		_m3_click_left()
		if _fin > 0:
			break
	expected /= 12.0
	_expect_value("ok", "packing/ok")
	_check(absf(float(_result_dict().get("quality", 0.0)) - expected) <= 0.02,
		"packing/ok: качество %.2f совпало с раскладкой %.2f" % [
			float(_result_dict().get("quality", 0.0)), expected],
		"качество %.2f, ожидалось %.2f (queue=%s)" % [
			float(_result_dict().get("quality", 0.0)), expected, str(queue)])
	_note("ящик 3D: 12 кликов по слотам, результат %s; полный сценарий — tests/minigame_packing_3d.gd" % [
		str(_results)])

	# Возвраты: Backspace, правый клик и клик мимо слота.
	game = await _m3_start("packing", {"title": "Сборка ящика"})
	_m3_aim_local(game.call("slot_target_local", 0))
	_m3_click_left()
	_check((game.get("_placed") as Array).size() == 1,
		"packing/undo: бутылка поставлена (%d)" % (game.get("_placed") as Array).size())
	_m3_key(KEY_BACKSPACE)
	_check((game.get("_placed") as Array).is_empty(),
		"packing/undo: Backspace вернул последнюю бутылку")
	_m3_aim_local(game.call("slot_target_local", 0))
	_m3_click_left()
	_m3_click_right()
	_check((game.get("_placed") as Array).is_empty(),
		"packing/undo: правый клик вернул последнюю бутылку",
		"осталось %d" % (game.get("_placed") as Array).size())
	_m3_aim_local(Vector3(5.0, 0.0, 5.0))
	_m3_click_left()
	_check((game.get("_placed") as Array).is_empty(),
		"packing/undo: клик мимо слота ничего не ставит")

	# Отмена по Esc.
	game = await _m3_start("packing", {"title": "Сборка ящика"})
	_m3_key(KEY_ESCAPE)
	_expect_cancelled("packing/cancel-esc")
	await _m3_cleanup()
	_mark_done()


# ---------------------------------------------------------------------------
# Завал (3D у станка хутора)
# ---------------------------------------------------------------------------

func _test_rubble() -> void:
	var ctx := {"title": "Завал"}
	var game = await _m3_start("rubble", ctx)
	_m3_contract(game, "rubble/3d", "завала")
	var guard := 0
	while _fin == 0 and guard < 20:
		var index := -1
		for i in 7:
			if bool(game.call("_is_available", i)):
				index = i
				break
		if index < 0:
			break
		_m3_aim_local(game.call("_slot", index))
		_m3_click_left()
		guard += 1
	_expect_value("ok", "rubble/ok")
	_check(is_equal_approx(float(_result_dict().get("quality", 0.0)), 1.0),
		"rubble/ok: качество 1.0 без ошибок (%.2f)" % float(_result_dict().get("quality", 0.0)))
	_note("завал 3D: кликов %d, результат %s; полный сценарий — tests/minigame_rubble_3d.gd" % [
		guard, str(_results)])

	# Ошибка: тянем нижнее бревно; возврат последнего правым кликом.
	game = await _m3_start("rubble", ctx)
	_m3_aim_local(game.call("_slot", 6))
	_m3_click_left()
	_check(int(game.get("_mistakes")) == 1,
		"rubble/error: ошибка засчитана (%d)" % int(game.get("_mistakes")))
	_check((game.get("_removed") as Array).is_empty(),
		"rubble/error: бревно из-под верхнего ряда не убрано")
	_m3_aim_local(game.call("_slot", 0))
	_m3_click_left()
	_check((game.get("_removed") as Array).size() == 1,
		"rubble/undo: верхнее бревно убрано")
	_m3_click_right()
	_check((game.get("_removed") as Array).is_empty(),
		"rubble/undo: правый клик вернул бревно",
		"осталось %d" % (game.get("_removed") as Array).size())
	guard = 0
	while _fin == 0 and guard < 20:
		var index2 := -1
		for i in 7:
			if bool(game.call("_is_available", i)):
				index2 = i
				break
		if index2 < 0:
			break
		_m3_aim_local(game.call("_slot", index2))
		_m3_click_left()
		guard += 1
	_expect_value("ok", "rubble/with-mistake")
	_check(is_equal_approx(float(_result_dict().get("quality", 0.0)), 0.95),
		"rubble/with-mistake: одна ошибка = качество 0.95 (%.2f)" % float(_result_dict().get("quality", 0.0)))

	# Отмена по Esc.
	game = await _m3_start("rubble", ctx)
	_m3_key(KEY_ESCAPE)
	_expect_cancelled("rubble/cancel-esc")
	await _m3_cleanup()
	_mark_done()


# ---------------------------------------------------------------------------
# Дымок и соты (3D у пасеки)
# ---------------------------------------------------------------------------

func _test_smoky() -> void:
	var ctx := {"title": "Дымок и соты"}
	var game = await _m3_start("smoky", ctx)
	_m3_contract(game, "smoky/3d", "Дымок")
	var guard := 0
	while guard < 3000 and absf(float(game.call("_hum")) - 0.5) <= 0.30:
		_m3_tick()
		guard += 1
	_m3_key(KEY_SPACE)
	_check(int(game.get("_level")) == 0, "smoky: промах не засчитывает ступень (level=%d)" % int(game.get("_level")))
	_check(float(game.get("_penalty")) > 0.0,
		"smoky: промах снижает качество (штраф %.2f)" % float(game.get("_penalty")),
		"штраф не вырос: %.2f" % float(game.get("_penalty")))
	guard = 0
	while _fin == 0 and guard < 6000:
		if absf(float(game.call("_hum")) - 0.5) <= 0.05:
			_m3_key(KEY_SPACE)
		_m3_tick()
		guard += 1
	_expect_value("ok", "smoky/ok")
	_check(absf(float(_result_dict().get("quality", 0.0)) - 0.95) <= 0.011,
		"smoky/ok: качество 0.95 (один промах −0.05): %.2f" % float(_result_dict().get("quality", 0.0)),
		"качество %.2f, ожидалось 0.95" % float(_result_dict().get("quality", 0.0)))
	_note("дымок 3D: %.1f с игрового времени, результат %s; полный сценарий — tests/minigame_smoky_3d.gd" % [
		_sim, str(_results)])

	# Отмена по Esc.
	game = await _m3_start("smoky", ctx)
	_ticks(game, 10)
	_m3_key(KEY_ESCAPE)
	_expect_cancelled("smoky/cancel-esc")
	await _m3_cleanup()
	_mark_done()


# ---------------------------------------------------------------------------
# Прополка (3D на грядке)
# ---------------------------------------------------------------------------

func _m3_weeding_plants(game) -> Array:
	var extra: Dictionary = game.call("_debug_extra")
	return extra.get("plant_list", [])


func _m3_pull_plant(game, local: Vector3) -> void:
	_m3_aim_local(local)
	_m3_mouse(MOUSE_BUTTON_LEFT, true)
	var guard := 0
	while _fin == 0 and guard < 45:
		_m3_tick()
		guard += 1
	_m3_mouse(MOUSE_BUTTON_LEFT, false)


func _test_weeding() -> void:
	# Успех: выдёргиваем все сорняки, рожь не трогаем.
	var game = await _m3_start("weeding", {"title": "Прополка", "count": 5, "time": 12.0})
	_m3_contract(game, "weeding/3d", "Прополка")
	var weeds := 0
	for raw in _m3_weeding_plants(game):
		var plant: Dictionary = raw
		if String(plant.get("kind", "")) == "weed":
			weeds += 1
	var guard_w := 0
	while _fin == 0 and guard_w < 12:
		var loc: Variant = null
		for raw in _m3_weeding_plants(game):
			var idle: Dictionary = raw
			if String(idle.get("kind", "")) == "weed" and String(idle.get("state", "")) == "idle":
				loc = idle["local"]
				break
		if not (loc is Array):
			break
		_m3_pull_plant(game, Vector3(float(loc[0]), float(loc[1]), float(loc[2])))
		guard_w += 1
	_check(weeds >= 5, "weeding/ok: на поле %d сорняков" % weeds)
	_expect_value("ok", "weeding/ok")
	_check(is_equal_approx(float(_result_dict().get("quality", 0.0)), 1.0),
		"weeding/ok: качество 1.0 (%.2f)" % float(_result_dict().get("quality", 0.0)))
	_note("прополка 3D: %d сорняков, время %.1f с; полный сценарий — tests/minigame_weeding_3d.gd" % [
		weeds, _sim])

	# Ошибка: сначала выдернули колос ржи.
	game = await _m3_start("weeding", {"title": "Прополка", "count": 5, "time": 12.0})
	for raw in _m3_weeding_plants(game):
		var plant2: Dictionary = raw
		if String(plant2.get("kind", "")) != "rye":
			continue
		var loc2: Array = plant2["local"]
		_m3_pull_plant(game, Vector3(float(loc2[0]), float(loc2[1]), float(loc2[2])))
		break
	_check(float(game.get("_quality")) < 1.0,
		"weeding/rye: колос ржи снизил качество (%.2f)" % float(game.get("_quality")))
	for raw in _m3_weeding_plants(game):
		var plant3: Dictionary = raw
		if String(plant3.get("kind", "")) != "weed" or String(plant3.get("state", "")) != "idle":
			continue
		var loc3: Array = plant3["local"]
		_m3_pull_plant(game, Vector3(float(loc3[0]), float(loc3[1]), float(loc3[2])))
	_expect_value("ok", "weeding/rye")
	_check(is_equal_approx(float(_result_dict().get("quality", 0.0)), 0.88),
		"weeding/rye: одна рожина = 0.88 (%.2f)" % float(_result_dict().get("quality", 0.0)))

	# Провал по времени: маленький таймер, ничего не делаем.
	game = await _m3_start("weeding", {"title": "Прополка", "count": 3, "time": 0.5})
	_ticks(game, 60)
	_expect_value("fail", "weeding/timeout")
	_check(int(_result_dict().get("left", 0)) > 0,
		"weeding/timeout: left=%d (сорняки остались)" % int(_result_dict().get("left", 0)))

	# Отмена по Esc.
	game = await _m3_start("weeding", {"title": "Прополка"})
	_ticks(game, 10)
	_m3_key(KEY_ESCAPE)
	_expect_cancelled("weeding/cancel-esc")
	await _m3_cleanup()
	_mark_done()


# ---------------------------------------------------------------------------
# Торг (3D у прилавка)
# ---------------------------------------------------------------------------

func _test_haggle() -> void:
	var ctx := {"base_price": 100, "title": "Торг", "zone_seed": 424242}
	var game = await _m3_start("haggle", ctx)
	_m3_contract(game, "haggle/3d", "Торг")

	# Успех: останавливаем бегунок в зелёной зоне, объявляем цену, подтверждаем.
	var guard := 0
	while guard < 4000:
		var zone: Dictionary = game.call("zone_at", float(game.get("_position")))
		if String(zone.get("value", "")) == "good":
			break
		_m3_tick()
		guard += 1
	_m3_key(KEY_SPACE)
	var result: Dictionary = game.get("_result")
	_check(String(result.get("zone", "")) == "good",
		"haggle: остановка в зелёной зоне (zone=%s)" % String(result.get("zone", "")))
	_check(int(result.get("price", 0)) == 125,
		"haggle: цена +25%% (price=%d)" % int(result.get("price", 0)),
		"цена %d, ожидалось 125 (base=%d, mult=%s)" % [
			int(result.get("price", 0)), int(result.get("base_price", 0)), str(result.get("multiplier"))])
	_check(not bool(game.get("_moving")), "haggle: после объявления цены бегунок стоит")
	_m3_key(KEY_SPACE)
	_once("haggle/ok")
	var final_result := _result_dict()
	_check(final_result.has("zone") and final_result.has("multiplier") and final_result.has("price")
		and final_result.has("base_price"), "haggle: формат результата валиден",
		"результат: %s" % str(final_result))
	_note("торг 3D: цена %d при базе %d, результат %s; полный сценарий — tests/minigame_haggle_3d.gd" % [
		int(final_result.get("price", 0)), int(final_result.get("base_price", 0)), str(final_result)])

	# Промах: остановка в красной зоне — цена минус 15%.
	game = await _m3_start("haggle", ctx)
	guard = 0
	while guard < 4000:
		var zone2: Dictionary = game.call("zone_at", float(game.get("_position")))
		if String(zone2.get("value", "")) == "walked":
			break
		_m3_tick()
		guard += 1
	_m3_key(KEY_SPACE)
	result = game.get("_result")
	_check(String(result.get("zone", "")) == "walked",
		"haggle/walked: остановка в красной зоне (zone=%s)" % String(result.get("zone", "")))
	_check(int(result.get("price", 0)) == 85,
		"haggle/walked: цена −15%% (price=%d)" % int(result.get("price", 0)))
	_m3_key(KEY_SPACE)
	_once("haggle/walked")

	# Отмена по Esc.
	game = await _m3_start("haggle", ctx)
	_m3_key(KEY_ESCAPE)
	_expect_cancelled("haggle/cancel-esc")
	await _m3_cleanup()
	_mark_done()
