class_name BlueprintPickup
extends InteractableBase
## Находимый чертёж: [E] — подобрать. Экземпляр в мире один разовый.
##
## Чертежи не покупаются (DESIGN.md, Фаза 1): тачку игрок находит у верстака
## в сарае. WorldState хранит только machine_id в blueprints_known — сам
## .tres читается через Registry.

@export var machine_id: String = "handcart"
@export var display_name: String = "Чертёж: тачка"

var _taken := false
var _visual: Node3D


func _ready() -> void:
	super._ready()
	_build_collision()
	_build_visual()


func get_prompt(_player: Node) -> String:
	if _taken:
		return ""
	return "[E] Подобрать чертёж"


func interact(_player: Node) -> void:
	if _taken:
		return
	_taken = true
	WorldState.apply_intent({"action": "unlock_blueprint", "machine_id": machine_id})
	EventBus.notification.emit("Найден чертёж: %s" % display_name)
	if _visual != null:
		_visual.visible = false
	var collision := get_node_or_null("Collision") as CollisionShape3D
	if collision != null:
		collision.set_deferred("disabled", true)


func _build_collision() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.7, 0.4, 0.5)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 0.15, 0.0)
	add_child(collision)


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Paper"
	add_child(_visual)

	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.88, 0.83, 0.68)
	material.roughness = 1.0

	var sheet := BoxMesh.new()
	sheet.size = Vector3(0.42, 0.02, 0.3)
	var top := MeshInstance3D.new()
	top.mesh = sheet
	top.material_override = material
	top.position = Vector3(0.0, 0.06, 0.0)
	top.rotation.y = deg_to_rad(18.0)
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(top)

	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color(0.35, 0.3, 0.24)
	var marks := BoxMesh.new()
	marks.size = Vector3(0.3, 0.006, 0.03)
	for index in range(3):
		var line := MeshInstance3D.new()
		line.mesh = marks
		line.material_override = ink
		line.position = Vector3(0.0, 0.075, -0.08 + float(index) * 0.08)
		line.rotation.y = deg_to_rad(18.0)
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual.add_child(line)
