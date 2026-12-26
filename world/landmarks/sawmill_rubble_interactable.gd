extends InteractableBase
## Завал на лесопилке: [E] — разобрать кучу брёвен (ClearingRubbleMinigame).
##
## Точка в долине без модели: узел сам ставит коллайдер. Успешная расчистка
## ставит флаг Story.FLAG_SAWMILL_CLEARED; повторно мини-игра не открывается.
## В headless мини-игра не открывается — сразу берётся auto_result().

const RUBBLE_GROUP := "sawmill_rubble"
const MINIGAME_LAYER_GROUP := "minigame_layer"
const RubbleScript := preload("res://ui/minigames/clearing_rubble_minigame.gd")

var _game: MinigameBase = null


func _ready() -> void:
	super._ready()
	add_to_group(RUBBLE_GROUP)
	_build_collision()


func _build_collision() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4, 1.2, 1.6)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 0.6, 0.0)
	add_child(collision)


func is_cleared() -> bool:
	return bool(WorldState.quest_flags.get(Story.FLAG_SAWMILL_CLEARED, false))


func get_prompt(_player: Node) -> String:
	if _game != null:
		return "…"
	if is_cleared():
		return "Лесопилка расчищена"
	return "[E] Завал на лесопилке"


func interact(_player: Node) -> void:
	if _game != null or is_cleared():
		return
	if MinigameBase.is_headless():
		var probe := RubbleScript.new()
		var auto := probe.auto_result()
		probe.free()
		_on_finished(auto)
		return
	var game := RubbleScript.new() as MinigameBase
	if game == null:
		return
	game.name = "SawmillRubbleGame"
	game.finished.connect(_on_finished)
	game.cancelled.connect(_on_cancelled)
	_game = game

	var layer := get_tree().get_first_node_in_group(MINIGAME_LAYER_GROUP)
	if layer != null:
		layer.add_child(game)
	else:
		get_tree().root.add_child(game)
	game.open({"title": "Завал на лесопилке"})


func _on_finished(result: Dictionary = {}) -> void:
	var quality := float(result.get("quality", 0.8))
	WorldState.quest_flags[Story.FLAG_SAWMILL_CLEARED] = true
	EventBus.notification.emit(
		"Лесопилка расчищена! Аккуратность %d%%" % int(round(quality * 100.0))
	)
	_release_game()


func _on_cancelled(_result: Variant = {}) -> void:
	_release_game()


func _release_game() -> void:
	if _game != null:
		if is_instance_valid(_game):
			_game.queue_free()
		_game = null
