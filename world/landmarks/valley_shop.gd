extends ShopInteractable
## Лавка долины у дороги (mode "valley"): [E] — торговля, [R] — принять груз с
## пикапа. Единственная точка мира с долинными секциями ShopUi: заказы соседей
## (+35–50%), скупка лесных даров, настои и оборудование лавки (касса
## самообслуживания). Стоит на обочине у дороги в город, shop_point совпадает
## с ShopUi.SHOP_POINT — туда же игрок подгоняет пикап для [R]-сдачи груза.

const SHOP_GROUP := "valley_shop"
const STATION_ID := "shop_valley"

var _stall: Node3D


func _ready() -> void:
	station_id = STATION_ID
	title = "Сельская лавка"
	station_name = title
	mode = "valley"
	add_to_group(SHOP_GROUP)
	_build_stall()
	super._ready()


func _mat(color: Color, roughness: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


func _box(size: Vector3, pos: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	_stall.add_child(instance)


func _build_stall() -> void:
	if _stall != null:
		return
	_stall = Node3D.new()
	_stall.name = "Stall"
	add_child(_stall)
	var wood := _mat(Color(0.50, 0.36, 0.21))
	var dark := _mat(Color(0.30, 0.21, 0.13))
	var roof := _mat(Color(0.52, 0.27, 0.17))
	var green := _mat(Color(0.16, 0.36, 0.25))
	var amber := _mat(Color(0.42, 0.25, 0.10), 0.3)
	# Прилавок лицом к дороге (+Z), столбы, навес, вывеска и ряд бутылок.
	_box(Vector3(1.5, 0.85, 0.7), Vector3(0.0, 0.425, 0.0), wood)
	_box(Vector3(1.7, 0.08, 0.9), Vector3(0.0, 0.89, 0.0), dark)
	for sx: float in [-0.8, 0.8]:
		_box(Vector3(0.11, 2.1, 0.11), Vector3(sx, 1.05, 0.55), dark)
		_box(Vector3(0.11, 2.1, 0.11), Vector3(sx, 1.05, -0.45), dark)
	_box(Vector3(2.1, 0.1, 1.5), Vector3(0.0, 2.15, 0.05), roof)
	_box(Vector3(1.6, 0.34, 0.07), Vector3(0.0, 2.42, 0.78), green)
	for i in 5:
		_box(Vector3(0.1, 0.3, 0.1), Vector3(-0.6 + float(i) * 0.3, 1.08, 0.1), amber)
	var sign := Label3D.new()
	sign.name = "Sign"
	sign.text = "СЕЛЬСКАЯ ЛАВКА"
	sign.font_size = 52
	sign.pixel_size = 0.0052
	sign.modulate = Color(1.0, 0.94, 0.78)
	sign.outline_size = 10
	sign.outline_modulate = Color(0.12, 0.08, 0.05)
	sign.position = Vector3(0.0, 2.42, 0.825)
	_stall.add_child(sign)
