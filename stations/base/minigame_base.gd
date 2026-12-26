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

## Группа открытых оверлеев. PauseMenu по ней понимает, что Esc уже занят
## (верстак, лавка, диалог, платёж) и не должен открывать паузу поверх.
const OVERLAY_GROUP := "ui_overlay"

var context: Dictionary = {}
## true — владелец (станция) не удаляет мини-игру после закрытия, а переиспользует.
var reusable := false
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


func _ready() -> void:
	visible = _is_open
	if _is_open:
		_open()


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
