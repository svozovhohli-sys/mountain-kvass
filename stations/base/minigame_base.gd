class_name MinigameBase
extends Control
## Базовый контракт UI-мини-игры станции.
##
## Станция не знает, как выглядит мини-игра: она отдаёт контекст через open(),
## слушает finished(result) / cancelled() и закрывается через close().
## Наследники переопределяют `_open()` / `_close()` и зовут
## `finish(result)` / `cancel()`; база сама гасит себя и возвращает управление.
##
## Контекст (Dictionary) — произвольный: station_id, batch_quality, player и т.п.
## Результат (Dictionary) — тоже произвольный; станция сама его валидирует.

signal finished(result: Dictionary)
signal cancelled()
## Процесс сорван не игроком и не результатом (например, 3D-станок сгорел/взорвался):
## finished/cancelled не приходят, станция сама списывает сырьё и помечает поломку.
signal broken(info: Dictionary)

## Группа открытых оверлеев. PauseMenu по ней понимает, что Esc уже занят
## (верстак, лавка, диалог, платёж) и не должен открывать паузу поверх.
const OVERLAY_GROUP := "ui_overlay"
## Базовое разрешение, под которое свёрстаны мини-игры (как в project.godot).
const UI_BASE_SIZE := Vector2(1280.0, 720.0)
## Пределы коэффициента масштаба UI: мельче — нечитаемо, крупнее — панель не влезает.
const UI_SCALE_MIN := 0.8
const UI_SCALE_MAX := 2.0

var context: Dictionary = {}
## true — владелец (станция) не удаляет мини-игру после закрытия, а переиспользует.
var reusable := false
## Коэффициент масштаба UI относительно базовых 1280×720 (см. `_apply_ui_scale`).
var ui_scale := 1.0
var _is_open := false
var _resolved := false


func open(new_context: Dictionary = {}) -> void:
	if _is_open:
		return
	context = new_context.duplicate(true)
	_is_open = true
	_resolved = false
	visible = true
	add_to_group(OVERLAY_GROUP)
	_lock_player(true)
	if not is_inside_tree():
		# Мини-игра ещё не в дереве: _open() вызовется в _ready().
		return
	_open()


func close() -> void:
	if not _is_open:
		return
	_is_open = false
	remove_from_group(OVERLAY_GROUP)
	_close()
	visible = false
	_lock_player(false)


func is_open() -> bool:
	return _is_open


## true — движок без окна (тесты, сервер): мини-игры не открываются и не ждут ввода.
## Станция тогда сразу применяет `auto_result()` (обычную логику без игры).
static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


## Результат для headless-запуска — то, что станция получила бы от «среднего» исхода.
## Наследники переопределяют; пустой словарь — станция возьмёт своё значение по умолчанию.
func auto_result() -> Dictionary:
	return {}


## true — в headless эту игру не открывать, а сразу взять `auto_result()`.
## По умолчанию false: лавка, этикетка и диалоги остаются UI-окнами и в headless.
func skip_in_headless() -> bool:
	return false


## Открыт ли хоть один оверлей (верстак, лавка, диалог…). Спрашивает PauseMenu.
static func any_overlay_open(tree: SceneTree) -> bool:
	if tree == null:
		return false
	for node in tree.get_nodes_in_group(OVERLAY_GROUP):
		if node is MinigameBase and (node as MinigameBase).is_open():
			return true
	for node in tree.get_nodes_in_group("dialog_player"):
		if node is Node and bool(node.call("is_open")):
			return true
	return false


## Наследник сообщает результат и закрывается.
func finish(result: Dictionary) -> void:
	if _resolved:
		return
	_resolved = true
	var payload := result.duplicate(true)
	close()
	finished.emit(payload)


## Наследник отменяет мини-игру (Esc, «Назад»).
func cancel() -> void:
	if _resolved:
		return
	_resolved = true
	close()
	cancelled.emit()


## Процесс сорван внештатно (поломка станка): результата нет, finished/cancelled молчат.
func break_off(info: Dictionary = {}) -> void:
	if _resolved:
		return
	_resolved = true
	close()
	broken.emit(info.duplicate(true))


func _enter_tree() -> void:
	var viewport := get_viewport()
	if viewport != null and not viewport.size_changed.is_connected(_on_viewport_size_changed):
		viewport.size_changed.connect(_on_viewport_size_changed)


func _exit_tree() -> void:
	var viewport := get_viewport()
	if viewport != null and viewport.size_changed.is_connected(_on_viewport_size_changed):
		viewport.size_changed.disconnect(_on_viewport_size_changed)


func _ready() -> void:
	visible = _is_open
	# UI уже построен наследником (он зовёт super._ready() последним) — применяем масштаб.
	_refresh_ui_scale(true)
	if _is_open:
		_open()


## Коэффициент масштаба UI: ФИЗИЧЕСКИЙ размер окна к базовым 1280×720,
## ограничен `UI_SCALE_MIN`..`UI_SCALE_MAX`. На 1280×720 даёт 1.0.
##
## Почему не `get_visible_rect()`: при stretch="canvas_items" логический viewport
## всегда остаётся базовым (1280×720), поэтому коэффициент по нему всегда 1.0
## и мини-игры на большом экране выходят мелкими.
func compute_ui_scale() -> float:
	var window_size := _physical_window_size()
	if window_size.x <= 0.0 or window_size.y <= 0.0:
		return 1.0
	var ratio := minf(window_size.x / UI_BASE_SIZE.x, window_size.y / UI_BASE_SIZE.y)
	return clampf(ratio, UI_SCALE_MIN, UI_SCALE_MAX)


## Размер окна в физических пикселях (не зависит от stretch-масштаба).
## Vector2.ZERO — окна нет (headless) или размер недоступен.
func _physical_window_size() -> Vector2:
	if is_headless():
		return Vector2.ZERO
	var window := get_window()
	if window == null:
		return Vector2.ZERO
	var physical := DisplayServer.window_get_size(window.get_window_id())
	if physical.x > 0 and physical.y > 0:
		return Vector2(physical)
	# Запасной путь: у корневого окна при canvas_items `size` тоже в пикселях.
	if window.size.x > 0 and window.size.y > 0:
		return Vector2(window.size)
	return Vector2.ZERO


func _on_viewport_size_changed() -> void:
	_refresh_ui_scale()


func _refresh_ui_scale(force: bool = false) -> void:
	var next := compute_ui_scale()
	var changed := not is_equal_approx(next, ui_scale)
	ui_scale = next
	if force or changed:
		_apply_ui_scale(ui_scale)


## Точка расширения: применить `ui_scale` к уже построенному UI.
## Вызывается в `_ready()` (после постройки UI наследником) и при смене размера окна.
func _apply_ui_scale(_factor: float) -> void:
	pass


## Размер/отступ с учётом масштаба UI.
func _scaled(value: float) -> float:
	return value * ui_scale


## Целочисленный размер (шрифт, отступ) с учётом масштаба UI.
func _scaled_int(value: float) -> int:
	return maxi(1, int(round(value * ui_scale)))


## Точка расширения: наследник строит/обновляет вид под `context`.
func _open() -> void:
	pass


## Точка расширения: наследник прибирает временные узлы.
func _close() -> void:
	pass


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	# Esc / ui_cancel закрывают только мини-игру и дальше события не пускают:
	# иначе пауза открывается поверх верстака или лавки.
	if event.is_action_pressed("pause_menu") or event.is_action_pressed("ui_cancel"):
		cancel()
		get_viewport().set_input_as_handled()


func _lock_player(locked: bool) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_input_locked"):
		player.set_input_locked(locked)


## Утилита для наследников: убрать всех детей контейнера.
func _clear_children(container: Node) -> void:
	if container == null:
		return
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
