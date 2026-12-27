extends StaticBody3D
## Деревянная тачка во дворе сарая — материальное воплощение собранного станка.
##
## До этого «handcart» жил только как невидимый бафф скорости в player.gd:
## крафт проходил, а в долине ничего не появлялось. Узел строит аккуратную
## деревянную тачку из простых коробок и цилиндров (кузов из досок с бортами,
## две ручки, два колеса со спицами на оси, упорная ножка), поэтому внешних
## ассетов и текстур не тянет.
##
## Видимость и коллизия включаются только когда тачка собрана
## (`"handcart" in WorldState.machines_built`). Состояние перечитывается на
## machine_crafted, state_changed и game_loaded, поэтому после крафта или
## загрузки сейва проп появляется/исчезает без перезапуска сцены.
##
## Узел необязателен в сцене: Valley создаёт его сам (`_ensure_handcart_prop()`),
## если тачки в долине ещё нет.

## Отдельная группа: по ней Valley понимает, что проп уже подключён.
const HANDCART_GROUP := "handcart_prop"
## id станка в WorldState.machines_built (data/machines/handcart.tres).
const HANDCART_MACHINE_ID := "handcart"

## Слой земли/пропов: по нему игрок и физика видят тачку.
const PHYS_LAYER := 1

const WOOD_LIGHT := Color(0.62, 0.47, 0.30)
const WOOD_DARK := Color(0.44, 0.31, 0.19)
const WOOD_EDGE := Color(0.52, 0.38, 0.23)
const METAL_COLOR := Color(0.34, 0.35, 0.38)

## Кузов: 0.82 × 1.04 м, дно на y = 0.445, борта поднимаются до 0.705.
const TRAY_WIDTH := 0.82
const TRAY_LENGTH := 1.04
const TRAY_Z := -0.10
const TRAY_FLOOR_Y := 0.42
const FLOOR_THICKNESS := 0.05
const SIDE_HEIGHT := 0.26
const SIDE_THICKNESS := 0.03

## Колёса: радиус 0.265, стоят по бокам кузова, ось — на высоте ступицы.
const WHEEL_RADIUS := 0.265
const WHEEL_X := 0.46
const WHEEL_Y := WHEEL_RADIUS
const WHEEL_Z := -0.08
## Спицы: 4 на колесо, по 45°, в плоскости YZ (ось колеса — X).
const SPOKES_PER_WHEEL := 4

## Упорная ножка под задней частью кузова: тачка стоит на двух колёсах и ножке.
const LEG_Z := 0.52
const LEG_HEIGHT := TRAY_FLOOR_Y - FLOOR_THICKNESS * 0.5
const FOOT_SIZE := Vector3(0.20, 0.035, 0.16)

## Ручки: тонкие бруски от заднего борта вверх-назад, с тёмными наконечниками.
const HANDLE_X := 0.30
const HANDLE_Y := 0.52
const HANDLE_Z := 0.72
const HANDLE_LENGTH := 0.70
const HANDLE_TILT_DEG := -8.0
const GRIP_SIZE := Vector3(0.075, 0.09, 0.18)

var _wood_light: StandardMaterial3D
var _wood_dark: StandardMaterial3D
var _wood_edge: StandardMaterial3D
var _metal: StandardMaterial3D


func _ready() -> void:
	add_to_group(HANDCART_GROUP)
	collision_layer = PHYS_LAYER
	# Тачка статична: ей не нужно толкать другие тела, только быть опорой.
	collision_mask = 0
	_build_materials()
	_build_cart()
	_build_collision()
	# Крафт, любая мутация мира и загрузка сейва — повод перечитать состояние.
	EventBus.machine_crafted.connect(_on_machine_crafted)
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(_refresh_visibility)
	_refresh_visibility()


func _exit_tree() -> void:
	# Шина — автолоад: без отписки сигналы держали бы освобождённый узел.
	if EventBus.machine_crafted.is_connected(_on_machine_crafted):
		EventBus.machine_crafted.disconnect(_on_machine_crafted)
	if EventBus.state_changed.is_connected(_on_state_changed):
		EventBus.state_changed.disconnect(_on_state_changed)
	if EventBus.game_loaded.is_connected(_refresh_visibility):
		EventBus.game_loaded.disconnect(_refresh_visibility)


## true — тачка собрана на верстаке и должна стоять в долине.
func is_built() -> bool:
	return (WorldState.machines_built as Array).has(HANDCART_MACHINE_ID)


# ---------------------------------------------------------------------------
# Модель
# ---------------------------------------------------------------------------

func _build_materials() -> void:
	_wood_light = _material(WOOD_LIGHT, 0.88)
	_wood_dark = _material(WOOD_DARK, 0.92)
	_wood_edge = _material(WOOD_EDGE, 0.9)
	_metal = _material(METAL_COLOR, 0.55, 0.5)


func _material(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


## Кузов, ручки, ножка и колёса. Всё — дети одного Node3D "Visual", поэтому
## visible корневого тела скрывает модель целиком, а коллизия живёт отдельно.
func _build_cart() -> void:
	var visual := Node3D.new()
	visual.name = "Visual"
	add_child(visual)

	_build_tray(visual)
	_build_handles(visual)
	_build_support_leg(visual)
	_build_wheels(visual)


func _build_tray(root: Node3D) -> void:
	# Дно и три доски настила: кузов читается собранным из досок, а не плитой.
	_add_box(root, Vector3(TRAY_WIDTH, FLOOR_THICKNESS, TRAY_LENGTH),
		Vector3(0.0, TRAY_FLOOR_Y, TRAY_Z), _wood_light)
	var plank_y := TRAY_FLOOR_Y + FLOOR_THICKNESS * 0.5 + 0.008
	for x: float in [-0.27, 0.0, 0.27]:
		_add_box(root, Vector3(0.25, 0.02, TRAY_LENGTH - 0.04),
			Vector3(x, plank_y, TRAY_Z), _wood_edge)

	# Борта: две длинные стенки и передний/задний бортик.
	var side_y := TRAY_FLOOR_Y + FLOOR_THICKNESS * 0.5 + SIDE_HEIGHT * 0.5
	for side: float in [-1.0, 1.0]:
		_add_box(root, Vector3(SIDE_THICKNESS, SIDE_HEIGHT, TRAY_LENGTH),
			Vector3(side * (TRAY_WIDTH * 0.5 + SIDE_THICKNESS * 0.5), side_y, TRAY_Z),
			_wood_light)
	_add_box(root, Vector3(TRAY_WIDTH + SIDE_THICKNESS * 2.0, SIDE_HEIGHT, SIDE_THICKNESS),
		Vector3(0.0, side_y, TRAY_Z - TRAY_LENGTH * 0.5 - SIDE_THICKNESS * 0.5), _wood_light)
	_add_box(root, Vector3(TRAY_WIDTH + SIDE_THICKNESS * 2.0, SIDE_HEIGHT, SIDE_THICKNESS),
		Vector3(0.0, side_y, TRAY_Z + TRAY_LENGTH * 0.5 + SIDE_THICKNESS * 0.5), _wood_light)

	# Верхний обод по бортам: тёмная кромка, чтобы край не выглядел срезом.
	var rim_y := side_y + SIDE_HEIGHT * 0.5 - 0.015
	for side: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.045, 0.03, TRAY_LENGTH + 0.06),
			Vector3(side * (TRAY_WIDTH * 0.5 + SIDE_THICKNESS * 0.5), rim_y, TRAY_Z),
			_wood_edge)


func _build_handles(root: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.055, 0.055, HANDLE_LENGTH),
			Vector3(side * HANDLE_X, HANDLE_Y, HANDLE_Z), _wood_dark,
			Vector3(HANDLE_TILT_DEG, 0.0, 0.0))
		# Тёмный наконечник-хват: ручки заметны издалека и не «спички».
		_add_box(root, GRIP_SIZE,
			Vector3(side * HANDLE_X, HANDLE_Y + 0.09, HANDLE_Z + HANDLE_LENGTH * 0.5),
			_wood_edge)


func _build_support_leg(root: Node3D) -> void:
	_add_box(root, Vector3(0.08, LEG_HEIGHT, 0.08),
		Vector3(0.0, LEG_HEIGHT * 0.5, LEG_Z), _wood_dark)
	_add_box(root, FOOT_SIZE, Vector3(0.0, FOOT_SIZE.y * 0.5, LEG_Z), _wood_edge)


func _build_wheels(root: Node3D) -> void:
	# Обод — низкополигональный тор, повёрнутый осью вдоль X (плоскость YZ).
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = WHEEL_RADIUS - 0.06
	rim_mesh.outer_radius = WHEEL_RADIUS
	rim_mesh.rings = 8
	rim_mesh.ring_segments = 8
	for side: float in [-1.0, 1.0]:
		var rim := MeshInstance3D.new()
		rim.name = "WheelL" if side < 0.0 else "WheelR"
		rim.mesh = rim_mesh
		rim.material_override = _wood_dark
		rim.position = Vector3(side * WHEEL_X, WHEEL_Y, WHEEL_Z)
		rim.rotation.z = PI * 0.5
		root.add_child(rim)

	# Спицы — один MultiMesh на оба колеса: 8 инстансов = 1 draw call.
	var spoke_mesh := BoxMesh.new()
	spoke_mesh.size = Vector3(0.04, (WHEEL_RADIUS - 0.06) * 2.0, 0.03)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = spoke_mesh
	multimesh.instance_count = 2 * SPOKES_PER_WHEEL
	var index := 0
	for side: float in [-1.0, 1.0]:
		var center := Vector3(side * WHEEL_X, WHEEL_Y, WHEEL_Z)
		for step in SPOKES_PER_WHEEL:
			var angle := PI * 0.25 + PI * 0.5 * float(step)
			multimesh.set_instance_transform(
				index, Transform3D(Basis(Vector3.RIGHT, angle), center))
			index += 1
	var spokes := MultiMeshInstance3D.new()
	spokes.name = "Spokes"
	spokes.multimesh = multimesh
	spokes.material_override = _wood_dark
	root.add_child(spokes)

	# Ось между колёсами.
	var axle_mesh := CylinderMesh.new()
	axle_mesh.top_radius = 0.035
	axle_mesh.bottom_radius = 0.035
	axle_mesh.height = WHEEL_X * 2.0 + 0.1
	axle_mesh.radial_segments = 8
	axle_mesh.rings = 1
	var axle := MeshInstance3D.new()
	axle.name = "Axle"
	axle.mesh = axle_mesh
	axle.material_override = _metal
	axle.position = Vector3(0.0, WHEEL_Y, WHEEL_Z)
	axle.rotation.z = PI * 0.5
	root.add_child(axle)


func _add_box(root: Node3D, size: Vector3, position: Vector3,
		material: StandardMaterial3D, rotation_degrees_value := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation_degrees = rotation_degrees_value
	root.add_child(instance)
	return instance


func _build_collision() -> void:
	# Коробка по кузову и колёсам: ручки торчат наружу, но игроку достаточно
	# упираться в саму тачку, а не в тонкие бруски.
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.02, 0.76, 1.22)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 0.38, -0.02)
	add_child(collision)


# ---------------------------------------------------------------------------
# Видимость по состоянию мира
# ---------------------------------------------------------------------------

func _on_machine_crafted(machine_id: String) -> void:
	if machine_id == HANDCART_MACHINE_ID:
		_refresh_visibility()


func _on_state_changed(_topic: String) -> void:
	_refresh_visibility()


## Пока тачка не собрана, её не видно и она не мешает физике: гасим и меши, и
## формы коллайдера, и слой. После крафта/загрузки сейва всё возвращается.
func _refresh_visibility() -> void:
	var built := is_built()
	visible = built
	collision_layer = PHYS_LAYER if built else 0
	for child in get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = not built
