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
	_lock_player(true)
	if not is_inside_tree():
		# Мини-игра ещё не в дереве: _open() вызовется в _ready().
		return
	_open()


func close() -> void:
	if not _is_open:
		return
	_is_open = false
	_close()
	visible = false
	_lock_player(false)


func is_open() -> bool:
	return _is_open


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
	if event.is_action_pressed("pause_menu"):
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
