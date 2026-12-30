extends InteractableBase
## Утепление мастерской (Акт III, «Холодные ветра»): щит у сарая/мастерской.
## Пока холодно и мастерская не утеплена, брожение в бочке вялое (см.
## BarrelStation.ferment). [E] тратит 4 доски, 2 ткани и 2 верёвки и ставит
## `cold_prep_done` — холод больше не мешает.
##
## Виден только в Акте III и после утепления (как напоминание, что сделано).

const StoryQuestsScript := preload("res://core/story_quests.gd")
const NODE_GROUP := "cold_prep"

var _frame: Node3D
var _done: Node3D
var _pending: Node3D
var _sign: Label3D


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
	shape.size = Vector3(1.7, 1.9, 0.5)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 0.95, 0.0)
	add_child(collision)


func _mat(color: Color, roughness: float = 0.9) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	parent.add_child(instance)
	return instance


func _cyl(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material,
		rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.rotation = rot
	parent.add_child(instance)
	return instance


func _build_visual() -> void:
	var wood := _mat(Color(0.48, 0.34, 0.20))
	var wood_dark := _mat(Color(0.30, 0.21, 0.13))
	var cloth := _mat(Color(0.78, 0.72, 0.58), 0.98)
	var rope := _mat(Color(0.56, 0.44, 0.26), 0.98)

	# Каркас-леса у стены: две стойки и перекладина.
	_frame = Node3D.new()
	_frame.name = "Frame"
	add_child(_frame)
	_box(_frame, Vector3(0.12, 2.0, 0.12), Vector3(-0.85, 1.0, 0.0), wood_dark)
	_box(_frame, Vector3(0.12, 2.0, 0.12), Vector3(0.85, 1.0, 0.0), wood_dark)
	_box(_frame, Vector3(1.85, 0.10, 0.10), Vector3(0.0, 1.95, 0.0), wood_dark)

	# Утеплено: ряд досок и пакля в щелях.
	_done = Node3D.new()
	_done.name = "Insulated"
	_frame.add_child(_done)
	for i in 4:
		_box(_done, Vector3(1.55, 0.30, 0.06), Vector3(0.0, 0.25 + float(i) * 0.38, 0.06), wood)
	_box(_done, Vector3(1.58, 0.05, 0.10), Vector3(0.0, 0.44, 0.09), cloth)
	_box(_done, Vector3(1.58, 0.05, 0.10), Vector3(0.0, 1.20, 0.09), cloth)
	_box(_done, Vector3(0.06, 1.45, 0.10), Vector3(-0.52, 0.95, 0.09), rope)

	# Сезон холода: стопка досок и рулоны ткани рядом.
	_pending = Node3D.new()
	_pending.name = "Materials"
	_frame.add_child(_pending)
	for i in 3:
		_box(_pending, Vector3(1.30, 0.08, 0.30), Vector3(-0.1, 0.04 + float(i) * 0.085, 0.42 + float(i) * 0.02), wood)
	_cyl(_pending, 0.11, 0.40, Vector3(0.85, 0.20, 0.36), cloth, Vector3(0.0, 0.0, PI * 0.5))
	_cyl(_pending, 0.11, 0.40, Vector3(0.85, 0.21, 0.58), cloth, Vector3(0.0, 0.0, PI * 0.5))
	_cyl(_pending, 0.05, 0.45, Vector3(0.45, 0.24, 0.48), rope, Vector3(0.0, 0.0, PI * 0.5))

	_sign = Label3D.new()
	_sign.name = "Sign"
	_sign.font_size = 48
	_sign.pixel_size = 0.004
	_sign.outline_size = 8
	_sign.modulate = Color(1.0, 0.94, 0.80)
	_sign.outline_modulate = Color(0.10, 0.07, 0.04)
	_sign.position = Vector3(0.0, 2.22, 0.05)
	_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_frame.add_child(_sign)


func _on_state_changed(_topic: String) -> void:
	_refresh()


func _refresh() -> void:
	var act3 := StoryQuestsScript.cold_season()
	var done := bool(WorldState.quest_flags.get("cold_prep_done", false))
	visible = act3 or done
	_frame.visible = true
	_done.visible = done
	_pending.visible = act3 and not done
	_sign.text = "Утеплено" if done else "Утеплиться"


func get_prompt(_player: Node) -> String:
	if not visible:
		return ""
	if bool(WorldState.quest_flags.get("cold_prep_done", false)):
		return ""
	return "[E] Утеплиться — 4 доски, 2 ткани, 2 верёвки"


func interact(_player: Node) -> void:
	if not visible or bool(WorldState.quest_flags.get("cold_prep_done", false)):
		return
	var tree := get_tree()
	var missing := StoryQuestsScript.missing_text(tree, global_position, StoryQuestsScript.COLD_COST)
	var result: Dictionary = StoryQuestsScript.insulate(tree, global_position)
	if not bool(result.get("ok", false)):
		if String(result.get("error", "")) == "not_enough":
			EventBus.notification.emit("Для утепления не хватает: %s" % missing)
		return
	_refresh()
