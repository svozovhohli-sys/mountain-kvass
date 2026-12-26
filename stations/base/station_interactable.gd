class_name StationInteractable
extends InteractableBase
## База ручной станции Тир 0: занимает станок в WorldState, открывает мини-игру
## и честно отпускает станок по закрытию.
##
## Почему лок берётся здесь, а не в мини-игре: станок — это место в мире
## (печь, бочка), а мини-игра — только UI. Если игрок свернул окно или нажал
## Esc, лок всё равно снимается в `_close_minigame()`, а не остаётся висеть.
##
## Станция не хранит прогресс: состояние партии — в WorldState.batch_quality,
## состояние станка — в WorldState.stations[station_id].

const MINIGAME_LAYER_GROUP := "minigame_layer"

## Идентификатор станка (должен проходить Ids.is_valid_id).
@export var station_id: String = ""
## Человеческое имя для подсказки: «[E] Печь и сухари».
@export var station_name: String = ""
## Коллайдер станции. Ноль — не создавать (наследник строит свой).
@export var collider_size: Vector3 = Vector3(1.4, 1.5, 1.4)
@export var collider_offset_y: float = 0.75

var _minigame: MinigameBase = null
var _busy := false


func _ready() -> void:
	super._ready()
	if collider_size != Vector3.ZERO:
		_build_box_collider(collider_size, collider_offset_y)


func _build_box_collider(size: Vector3, offset_y: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, offset_y, 0.0)
	add_child(collision)


func get_prompt(_player: Node) -> String:
	if _busy:
		return "…"
	if station_name.is_empty():
		return super.get_prompt(_player)
	return "[E] %s" % station_name


func interact(player: Node) -> void:
	if _busy or _minigame != null:
		return
	if not Ids.is_valid_id(station_id):
		push_warning("%s: некорректный station_id '%s'" % [name, station_id])
		return
	if not WorldState.try_claim(station_id, 0):
		EventBus.notification.emit("Станок занят")
		return

	var game := _build_minigame(player)
	if game == null:
		WorldState.release(station_id, 0)
		return

	if MinigameBase.is_headless() and game.skip_in_headless():
		# Headless (тесты, сервер без окна): тайминговая мини-игра не открывается и не
		# ждёт ввода — сразу применяется обычная логика с результатом по умолчанию.
		var auto := game.auto_result()
		game.free()
		_apply_minigame_result(auto)
		WorldState.release(station_id, 0)
		return

	_busy = true
	_minigame = game
	game.finished.connect(_on_minigame_finished)
	game.cancelled.connect(_on_minigame_cancelled)
	game.tree_exited.connect(_on_minigame_tree_exited)

	var layer := _minigame_layer()
	if game.get_parent() == null:
		if layer != null:
			layer.add_child(game)
		else:
			get_tree().root.add_child(game)
	game.open(_make_context(player))


# ---------------------------------------------------------------------------
# Точки расширения
# ---------------------------------------------------------------------------

## Создать мини-игру. null — станция не готова (нет предметов) и уже объяснила почему.
func _build_minigame(_player: Node) -> MinigameBase:
	return null


## Применить результат мини-игры. Вызывается ДО снятия лока.
func _apply_minigame_result(_result: Dictionary) -> void:
	pass


## Контекст для мини-игры: станция + партия + игрок.
func _make_context(player: Node) -> Dictionary:
	return {
		"station_id": station_id,
		"station_name": station_name,
		"player": player,
		"batch_quality": WorldState.batch_quality.duplicate(true),
	}


# ---------------------------------------------------------------------------
# Закрытие
# ---------------------------------------------------------------------------

func _on_minigame_finished(result: Dictionary) -> void:
	_apply_minigame_result(result)
	_close_minigame()


func _on_minigame_cancelled() -> void:
	_close_minigame()


func _on_minigame_tree_exited() -> void:
	# Мини-игру убрали из дерева без finished/cancelled (смена сцены) — не теряем лок.
	if _minigame != null:
		_close_minigame()


func _close_minigame() -> void:
	if _minigame != null:
		if is_instance_valid(_minigame) and not _minigame.reusable:
			_minigame.queue_free()
		_minigame = null
	_busy = false
	WorldState.release(station_id, 0)


func _minigame_layer() -> Node:
	return get_tree().get_first_node_in_group(MINIGAME_LAYER_GROUP)


# ---------------------------------------------------------------------------
# Предметы: «в руках или в инвентаре»
# ---------------------------------------------------------------------------

func _carry(player: Node) -> Node:
	if player == null:
		return null
	return player.get("carry")


func carried_item(player: Node) -> String:
	var carry := _carry(player)
	if carry == null:
		return ""
	return String(carry.get("carried_item_id"))


## Есть ли предмет: сначала смотрим в руки, потом в инвентарь.
func has_input(player: Node, item_id: String) -> bool:
	if carried_item(player) == item_id:
		return true
	return WorldState.get_item_count(item_id) > 0


## Забрать 1 предмет: из рук приоритетнее (тяжёлые вёдра живут там).
func take_input(player: Node, item_id: String) -> bool:
	var carry := _carry(player)
	if carry != null and String(carry.get("carried_item_id")) == item_id:
		if carry.has_method("consume_carried"):
			carry.call("consume_carried")
			return true
		return false
	var result: Dictionary = WorldState.apply_intent({
		"action": "consume_item", "item_id": item_id, "qty": 1,
	})
	return bool(result.get("ok", false))


## Выдать предмет: в руки, если свободны, иначе в инвентарь.
func give_output(player: Node, item_id: String) -> void:
	var carry := _carry(player)
	if carry != null and not bool(carry.call("is_carrying")):
		if bool(carry.call("pick_up", item_id)):
			return
	WorldState.apply_intent({"action": "add_item", "item_id": item_id, "qty": 1})


func consume_item(item_id: String, qty: int = 1) -> bool:
	var result: Dictionary = WorldState.apply_intent({
		"action": "consume_item", "item_id": item_id, "qty": qty,
	})
	return bool(result.get("ok", false))
