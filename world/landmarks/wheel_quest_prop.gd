extends InteractableBase
## Старое колесо Матвея у ручья (личный квест Степана, Акт III): после чистки
## колодца [E] ставит колесо на место (2 доски + 1 улучшенная доска) и ставит
## `stepan_wheel_fixed`. Видно в Акте III и пока колесо не поставлено.

const StoryQuestsScript := preload("res://core/story_quests.gd")
const NODE_GROUP := "wheel_quest_prop"

var _visual: Node3D


func _ready() -> void:
	super._ready()
	add_to_group(NODE_GROUP)
	_build_collision()
	_build_visual()
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(_refresh)
	_refresh()


func _build_collision() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.3, 1.1, 0.5)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 0.55, 0.0)
	add_child(collision)


func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.92
	return m


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	var wood := _mat(Color(0.42, 0.28, 0.16))
	var dark := _mat(Color(0.27, 0.18, 0.10))
	var iron := _mat(Color(0.24, 0.24, 0.26))
	# Старое колесо Матвея стоит, прислонённое к перилам мостика: обод в
	# вертикальной плоскости XY, спицы и ступица — в той же плоскости (раньше
	# тор лежал плашмя, спицы торчали из другой плоскости, и колесо читалось
	# полузакопанной в берег «железякой»).
	var wheel := Node3D.new()
	wheel.name = "Wheel"
	wheel.position = Vector3(0.0, 0.69, 0.0)
	wheel.rotation = Vector3(deg_to_rad(6.0), deg_to_rad(-28.0), deg_to_rad(13.0))
	_visual.add_child(wheel)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.56
	ring.outer_radius = 0.72
	ring.rings = 24
	ring.ring_segments = 6
	ring.material = wood
	var rim := MeshInstance3D.new()
	rim.mesh = ring
	# TorusMesh лежит в XZ — поворачиваем на 90° вокруг X, колесо встаёт в XY.
	rim.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	wheel.add_child(rim)
	for i in 4:
		var spoke := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.12, 0.07, 0.06)
		box.material = dark
		spoke.mesh = box
		spoke.rotation = Vector3(0.0, 0.0, float(i) * PI / 4.0)
		wheel.add_child(spoke)
	var hub := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.12
	cyl.bottom_radius = 0.12
	cyl.height = 0.26
	cyl.material = iron
	hub.mesh = cyl
	hub.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	wheel.add_child(hub)


func _on_state_changed(_topic: String) -> void:
	_refresh()


## Колесо остаётся в мире и в свободной игре, пока не поставлено: квест
## Степана и школа квасоваров доступны и после финала, как квест Нины и ярмарка.
func _refresh() -> void:
	visible = bool(WorldState.quest_flags.get("act2_done", false)) \
		and not bool(WorldState.quest_flags.get("stepan_wheel_fixed", false))


func get_prompt(_player: Node) -> String:
	if not visible or not StoryQuestsScript.wheel_fix_available():
		return ""
	return "[E] Поставить колесо Матвея — 2 доски, 1 улучш. доска"


func interact(_player: Node) -> void:
	if not visible:
		return
	if not StoryQuestsScript.wheel_fix_available():
		EventBus.notification.emit("Сначала поговорите со Степаном и почистите колодец.")
		return
	var missing := StoryQuestsScript.missing_text(get_tree(), global_position,
		StoryQuestsScript.STEPAN_WHEEL_COST)
	var result: Dictionary = StoryQuestsScript.fix_wheel(get_tree(), global_position)
	if not bool(result.get("ok", false)) and String(result.get("error", "")) == "not_enough":
		EventBus.notification.emit("Для колеса не хватает: %s" % missing)
	_refresh()
