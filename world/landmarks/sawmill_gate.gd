extends Node3D
## Ворота лесопилки: проём в стене хребта у западного портала дороги (x -70,
## z 59). Открываются после выплаты 50 000 ₽ (Story.FLAG_ACT2_DONE): коллизии
## стены у проёма выключаются, тёмный задник и каменный завал скрываются.
## Коллизии и задник передаёт ValleyBuilder; тест вызывает apply() без сцены.

const StoryScript := preload("res://core/story.gd")
const KvassModelsScript := preload("res://assets/models/custom/kvass_models.gd")
## Группа, по которой ворота можно перечитать снаружи (как city_gate).
const GROUP := "sawmill_gate"
## Точка завала в мировых координатах: в глубине проёма, перед задником.
const ROCKFALL_POSITION := Vector3(-72.2, 0.0, 59.0)
## Камни завала: [смещение от центра, масштаб, поворот Y, град.].
const ROCKFALL_ROCKS: Array = [
	[Vector3(-0.3, 0.0, -1.9), Vector3(3.4, 2.4, 3.4), 15.0],
	[Vector3(-0.1, 0.0, 0.1), Vector3(4.0, 3.0, 3.8), -30.0],
	[Vector3(-0.4, 0.0, 2.0), Vector3(3.2, 2.2, 3.0), 60.0],
	[Vector3(0.1, 1.3, -1.2), Vector3(2.8, 1.9, 2.6), -50.0],
	[Vector3(0.0, 1.6, 0.7), Vector3(2.8, 1.8, 2.8), 25.0],
]

## Коллизии стены хребта, перекрывающие проём лесопилки.
var wall_shapes: Array[CollisionShape3D] = []
## Задник портала (тёмная заглушка), скрывается при открытии.
var backdrop: Node3D
## Каменный завал в проёме, скрывается вместе с задником.
var rockfall: Node3D


## Открыт ли проход к лесопилке по флагам сюжета (выплачено 50 000 ₽).
static func is_open(flags: Dictionary) -> bool:
	return bool(flags.get(StoryScript.FLAG_ACT2_DONE, false))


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
	if rockfall != null:
		rockfall.visible = not open
	return open


## Перечитать флаги WorldState (вызывается при загрузке и по state_changed).
func refresh() -> void:
	apply(WorldState.quest_flags)


func _ready() -> void:
	add_to_group(GROUP)
	_build_rockfall()
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(refresh)
	refresh()


func _on_state_changed(_topic: String) -> void:
	refresh()


## Каменный завал в проёме: несколько камней KvassModels, пока проход закрыт.
func _build_rockfall() -> void:
	rockfall = Node3D.new()
	rockfall.name = "Rockfall"
	rockfall.position = ROCKFALL_POSITION
	add_child(rockfall)
	var mesh: Mesh = KvassModelsScript.make_rock_mesh()
	for spec in ROCKFALL_ROCKS:
		var rock := MeshInstance3D.new()
		rock.mesh = mesh
		rock.position = spec[0]
		rock.scale = spec[1]
		rock.rotation_degrees.y = float(spec[2])
		rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rockfall.add_child(rock)
