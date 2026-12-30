extends InteractableBase
## Пилорама в навесе лесопилки: [E] — распилить бревно из штабеля на доски
## (1 бревно → 2 доски), [R] — на улучшенные доски (1 бревно → 1 шт.).
## Работает только после расчистки завала (Story.FLAG_SAWMILL_CLEARED);
## брёвна берутся из штабеля (SawmillStack, группа STACK_GROUP) — это и есть
## «своя площадка» пилорамы. Уровень один, без апгрейдов (Q17).

const StoryScript := preload("res://core/story.gd")
const StackScript := preload("res://world/sawmill/sawmill_stack.gd")
const BOARDS_ITEM := "boards"
const FINE_ITEM := "fine_boards"
const BOARDS_PER_LOG := 2
const FINE_PER_LOG := 1

var _stack: Node = null


func _ready() -> void:
	super._ready()
	_build_collision()


func _build_collision() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.0, 2.4, 2.6)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 1.2, 0.0)
	add_child(collision)


func is_cleared() -> bool:
	return bool(WorldState.quest_flags.get(StoryScript.FLAG_SAWMILL_CLEARED, false))


func _stack_node() -> Node:
	if _stack == null or not is_instance_valid(_stack):
		var tree := get_tree()
		_stack = tree.get_first_node_in_group(StackScript.STACK_GROUP) if tree != null else null
	return _stack


## Сколько брёвен лежит в штабеле (площадке пилорамы).
func logs_in_stack() -> int:
	var stack := _stack_node()
	return int(stack.call("stored")) if stack != null else 0


func get_prompt(_player: Node) -> String:
	if not is_cleared():
		return "Пилорама: сначала разберите завал брёвен на въезде"
	var logs := logs_in_stack()
	if logs <= 0:
		return "Пилорама: в штабеле нет брёвен — принесите сосновые брёвна"
	return "[E] Пилорама: распилить бревно → %d доски (в штабеле: %d)" % [BOARDS_PER_LOG, logs]


func get_alt_prompt(_player: Node) -> String:
	if not is_cleared() or logs_in_stack() <= 0:
		return ""
	return "[R] Пилорама: улучшенные доски (1 бревно → %d шт.)" % FINE_PER_LOG


func interact(_player: Node) -> void:
	_saw(BOARDS_ITEM, BOARDS_PER_LOG, "Доски")


func alt_interact(_player: Node) -> void:
	_saw(FINE_ITEM, FINE_PER_LOG, "Улучшенные доски")


## Распилить одно бревно из штабеля: бревно списывается, изделия выдаются
## физически (руки → тачка → кузов рядом → проп у станка).
func _saw(item_id: String, qty: int, title: String) -> void:
	if not is_cleared():
		EventBus.notification.emit("Пилорама: сначала разберите завал брёвен")
		return
	var tree := get_tree()
	var stack := _stack_node()
	if tree == null or stack == null:
		return
	if not bool(stack.call("take_log", 1)):
		EventBus.notification.emit("Пилорама: в штабеле нет брёвен — принесите сосновые брёвна")
		return
	var given := ItemAccess.give_near(tree, global_position, item_id, qty, true)
	EventBus.notification.emit("Пилорама: %s +%d (в штабеле брёвен: %d)" % [
		title, given, logs_in_stack()])
