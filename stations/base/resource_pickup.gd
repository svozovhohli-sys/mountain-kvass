class_name ResourcePickup
extends InteractableBase
## Кучка стартовых материалов у сарая: [E] — забрать и она исчезает.
##
## Зачем в мире лежит «готовая» берёза и лом: оба чертежа Фазы 1 должны
## реально крафтиться без консоли, а лес пилить пока нечем. Это не чит,
## а тот же принцип, что «чертёж лежит на верстаке»: материалы — часть мира.

const PILE_COLOR := Color(0.46, 0.36, 0.25)

@export var item_id: String = "birch_wood"
@export var qty: int = 2
@export var display_name: String = "материалы"

var _taken := false
var _visual: Node3D


func _ready() -> void:
	super._ready()
	_build_collision()
	_build_visual()


func get_prompt(_player: Node) -> String:
	if _taken:
		return ""
	return "[E] Забрать: %s ×%d" % [display_name, qty]


func interact(_player: Node) -> void:
	if _taken:
		return
	_taken = true
	WorldState.apply_intent({"action": "add_item", "item_id": item_id, "qty": qty})
	EventBus.notification.emit("Взято: %s ×%d" % [display_name, qty])
	_set_empty()


func _set_empty() -> void:
	if _visual != null:
		_visual.visible = false
	# Коллайдер убираем отложенно: физика не любит правки из колбэка рейкаста.
	var collision := get_node_or_null("Collision") as CollisionShape3D
	if collision != null:
		collision.set_deferred("disabled", true)


func _build_collision() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.9, 0.6, 0.9)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 0.25, 0.0)
	add_child(collision)


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Pile"
	add_child(_visual)

	var mesh := MeshInstance3D.new()
	mesh.name = "PileMesh"
	mesh.mesh = _pile_mesh()
	mesh.material_override = _pile_material()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(mesh)


## Четыре бруска/комка в одной SurfaceTool-геометрии: 1 draw call на кучку.
func _pile_mesh() -> Mesh:
	var box := BoxMesh.new()
	box.size = Vector3(0.55, 0.16, 0.2)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var offsets := [
		[Vector3(0.0, 0.08, 0.0), 8.0],
		[Vector3(0.10, 0.16, -0.12), -24.0],
		[Vector3(-0.12, 0.10, 0.14), 40.0],
		[Vector3(0.02, 0.24, 0.06), 70.0],
	]
	for entry in offsets:
		var basis := Basis(Vector3.UP, deg_to_rad(float(entry[1])))
		tool.append_from(box, 0, Transform3D(basis, entry[0]))
	return tool.commit()


func _pile_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = PILE_COLOR
	material.roughness = 0.95
	return material
