extends Node3D
## Город за восточным порталом дороги (x +70): плоская земля и дорога за
## пределами сетки ландшафта долины (она кончается на x = ±120).
## Минимум вида: без домов и декора — это волна визуала.

const START_X := 120.0
const END_X := 520.0
## Дорога долины уже лежит на x −85..85, поэтому городская продолжает её с 85.
const ROAD_START_X := 85.0
const ROAD_Z := 59.0
const ROAD_WIDTH := 6.0
const GROUND_MIN_Z := 19.0
const GROUND_MAX_Z := 99.0

## Точки будущих лавки и магазина (1D/1E). Между ними 330 м: пикап на
## 11 м/с проходит это за 30 с (плюс ~2 с на разгон и торможение).
const CITY_SALES_POINT := Vector3(150.0, 0.0, ROAD_Z)
const CITY_SUPPLY_POINT := Vector3(480.0, 0.0, ROAD_Z)


func _ready() -> void:
	_build_ground()
	_build_road()


func _build_ground() -> void:
	var center := Vector3((START_X + END_X) * 0.5, 0.0,
		(GROUND_MIN_Z + GROUND_MAX_Z) * 0.5)
	var size := Vector3(END_X - START_X, 0.2, GROUND_MAX_Z - GROUND_MIN_Z)
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(Color(0.24, 0.32, 0.19))
	var instance := MeshInstance3D.new()
	instance.name = "CityGround"
	instance.mesh = mesh
	instance.position = center + Vector3(0.0, -size.y * 0.5, 0.0)
	add_child(instance)

	var body := StaticBody3D.new()
	body.name = "CityGroundBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.name = "CityGroundShape"
	collider.shape = shape
	collider.position = center + Vector3(0.0, -size.y * 0.5, 0.0)
	body.add_child(collider)
	add_child(body)


func _build_road() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(END_X - ROAD_START_X, 0.04, ROAD_WIDTH)
	mesh.material = _mat(Color(0.36, 0.32, 0.26))
	var instance := MeshInstance3D.new()
	instance.name = "CityRoad"
	instance.mesh = mesh
	# Верх полотна на 0.008 — как у дороги долины.
	instance.position = Vector3((ROAD_START_X + END_X) * 0.5, -0.012, ROAD_Z)
	add_child(instance)


func _mat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	return material
