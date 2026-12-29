extends Node3D
## Город за восточным порталом дороги (x +70): плоская земля и дорога за
## пределами сетки ландшафта долины (она кончается на x = ±120).
## Минимум вида: без домов и декора — это волна визуала.

const ShopInteractableScript := preload("res://world/landmarks/shop_interactable.gd")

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
## Павильон стоит у обочины: центр за краем полосы (z 56..62) на её ширину.
const STALL_SIZE := Vector3(4.0, 3.0, 3.0)
const PAVILION_Z := ROAD_Z + ROAD_WIDTH + STALL_SIZE.z * 0.5


func _ready() -> void:
	_build_ground()
	_build_road()
	_build_shops()


## Две точки города: лавка города (продажа кваса) и магазин товаров
## (расходники). Между ними ~30 с на пикапе (см. CITY_SALES_POINT).
## shortcut: город — два павильона у обочины, без домов и жителей; upgrade: полноценный город, когда появятся дома и NPC
func _build_shops() -> void:
	_add_shop(
		make_shop("CitySalesShop", "shop_city_sales", "city_sales",
			"Лавка города", CITY_SALES_POINT),
		"Лавка города",
		Color(0.5, 0.36, 0.22)
	)
	_add_shop(
		make_shop("CitySupplyShop", "shop_city_supply", "city_supply",
			"Магазин товаров", CITY_SUPPLY_POINT),
		"Магазин товаров",
		Color(0.36, 0.42, 0.5)
	)


## Интерактив точки города: свой station_id (не как у лавки долины), режим
## окна ShopUi, заголовок и точка прилавка. Статическая — тест зовёт без сцены.
static func make_shop(node_name: String, station_id: String, mode: String,
		title: String, point: Vector3) -> Node3D:
	var shop := ShopInteractableScript.new()
	shop.name = node_name
	shop.station_id = station_id
	shop.station_name = title
	shop.title = title
	shop.mode = mode
	shop.shop_point = point
	# Точка сдачи остаётся на дороге, а сам павильон — у обочины.
	shop.position = Vector3(point.x, point.y, PAVILION_Z)
	return shop


## Минимальный вид точки: коробка-павильон и вывеска над ней.
func _add_shop(shop: Node3D, title: String, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = STALL_SIZE
	mesh.material = _mat(color)
	var stall := MeshInstance3D.new()
	stall.name = "Stall"
	stall.mesh = mesh
	stall.position = Vector3(0.0, 1.5, 0.0)
	shop.add_child(stall)

	var sign_label := Label3D.new()
	sign_label.name = "Sign"
	sign_label.text = title
	sign_label.position = Vector3(0.0, 3.6, 0.0)
	sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_label.pixel_size = 0.01
	shop.add_child(sign_label)
	add_child(shop)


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
