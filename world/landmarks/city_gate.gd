extends Node3D
## Ворота города: проём в невидимой стене хребта у восточного портала дороги
## (x +70, z 59). Открываются после Акта I (Story.FLAG_ACT1_DONE): коллизии
## стены у проёма выключаются, тёмный задник портала скрывается.
## Коллизии и задник передаёт ValleyBuilder; тест вызывает apply() без сцены.

const StoryScript := preload("res://core/story.gd")
## Группа, по которой Степан просит перечитать флаг после разговора.
const GROUP := "city_gate"

## Коллизии стены хребта, перекрывающие проём города.
var wall_shapes: Array[CollisionShape3D] = []
## Задник портала (тёмная заглушка), скрывается при открытии.
var backdrop: Node3D


## Открыт ли город по флагам сюжета.
static func is_open(flags: Dictionary) -> bool:
	return bool(flags.get(StoryScript.FLAG_ACT1_DONE, false))


## Привести проём к состоянию флага. Возвращает true, если проём открыт.
func apply(flags: Dictionary) -> bool:
	var open := is_open(flags)
	for shape in wall_shapes:
		if not is_instance_valid(shape):
			continue
		# В дереве физику меняем отложенно, вне сцены (тест) — сразу.
		if shape.is_inside_tree():
			shape.set_deferred("disabled", open)
		else:
			shape.disabled = open
	if is_instance_valid(backdrop):
		backdrop.visible = not open
	return open


## Перечитать флаги WorldState (вызывается при загрузке и Степаном).
func refresh() -> void:
	apply(WorldState.quest_flags)


func _ready() -> void:
	add_to_group(GROUP)
	refresh()
