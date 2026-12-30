extends InteractableBase
## Редкий горный сбор (личный квест Нины, Акт III): три растения в долине.
## Видно только когда квест начат и растение ещё не собрано; [E] ставит флаг.

const StoryQuestsScript := preload("res://core/story_quests.gd")
const NODE_GROUP := "rare_herb"

@export var herb_index: int = 0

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
	var shape := CylinderShape3D.new()
	shape.radius = 0.45
	shape.height = 0.9
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 0.45, 0.0)
	add_child(collision)


func _mat(color: Color, emission: Color = Color(0, 0, 0)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if emission != Color(0, 0, 0):
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = 0.5
	return m


func _sphere(parent: Node3D, pos: Vector3, radius: float, material: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	parent.add_child(instance)


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	var leaf := _mat(Color(0.24, 0.42, 0.18))
	var stem := _mat(Color(0.34, 0.42, 0.16))
	var blossom_colors := [Color(0.72, 0.46, 0.74), Color(0.86, 0.68, 0.24), Color(0.62, 0.42, 0.78)]
	var blossom := _mat(blossom_colors[clampi(herb_index, 0, 2)],
		blossom_colors[clampi(herb_index, 0, 2)].darkened(0.4))
	# Кустик: три стебля-шарика и цветки.
	_sphere(_visual, Vector3(0.0, 0.26, 0.0), 0.26, leaf)
	_sphere(_visual, Vector3(0.20, 0.20, 0.08), 0.18, leaf)
	_sphere(_visual, Vector3(-0.18, 0.22, -0.06), 0.17, stem)
	for i in 4:
		var angle := TAU * float(i) / 4.0 + 0.4
		_sphere(_visual, Vector3(cos(angle) * 0.18, 0.44 + 0.04 * float(i % 2), sin(angle) * 0.18),
			0.055, blossom)
	var title := String(StoryQuestsScript.NINA_HERBS[clampi(herb_index, 0, 2)]["title"])
	var sign := Label3D.new()
	sign.name = "Sign"
	sign.text = title
	sign.font_size = 40
	sign.pixel_size = 0.004
	sign.outline_size = 8
	sign.modulate = Color(1.0, 0.94, 0.80)
	sign.outline_modulate = Color(0.10, 0.07, 0.04)
	sign.position = Vector3(0.0, 1.05, 0.0)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_visual.add_child(sign)


func _on_state_changed(_topic: String) -> void:
	_refresh()


func _refresh() -> void:
	visible = StoryQuestsScript.nina_quest_ready() \
		and StoryQuestsScript.nina_quest_stage() >= 1 \
		and not StoryQuestsScript.herb_collected(herb_index)


func get_prompt(_player: Node) -> String:
	if not visible or herb_index < 0 or herb_index >= StoryQuestsScript.NINA_HERBS.size():
		return ""
	return String(StoryQuestsScript.NINA_HERBS[herb_index]["prompt"])


func interact(_player: Node) -> void:
	if not visible:
		return
	if StoryQuestsScript.collect_herb(herb_index):
		_refresh()
