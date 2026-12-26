class_name CarryComponent
extends Node
## «Руки» игрока: один предмет в руках, без физики.
##
## Почему не RigidBody3D: на HD 8670M десяток rigid body — уже слайд-шоу
## (см. DEVLOG #001). Предмет — обычный MeshInstance3D, который плавно догоняет
## Marker3D перед камерой. Ронять его «в мир» не нужно: drop_carry() убирает
## предмет в инвентарь или «выливает» его.
##
## Скорость и наклон камеры живут здесь же: это свойства экипировки, а не игрока,
## и станкам/мини-играм нужен один вызов get_speed_multiplier().

## Насколько быстро меш догоняет маркер (м/с) — «инерция» предмета в руках.
const FOLLOW_SPEED := 9.0
const ROTATION_FOLLOW := 10.0
## Тяжёлый предмет в руках замедляет ходьбу до 75%.
const CARRY_SPEED_MULTIPLIER := 0.75
## Тяжёлый предмет чуть «заваливает» камеру — читается как вес.
const HEAVY_CAMERA_ROLL_DEG := 2.5
const CAMERA_ROLL_LERP := 5.0

## Куда предмет «встаёт» перед камерой. Задаётся в player.tscn.
@export var carry_marker: Node3D
## Камера первого лица — ей добавляем наклон при тяжёлой ноше.
@export var camera: Camera3D

var carried_item_id: String = ""
var carried_meta: Dictionary = {}

var _visual: Node3D


func _ready() -> void:
	_visual = Node3D.new()
	_visual.name = "CarriedVisual"
	_visual.top_level = true
	_visual.visible = false
	add_child(_visual)


func _process(delta: float) -> void:
	_follow_marker(delta)
	_update_camera_roll(delta)


# ---------------------------------------------------------------------------
# Состояние
# ---------------------------------------------------------------------------

func is_carrying() -> bool:
	return not carried_item_id.is_empty()


func is_carrying_heavy() -> bool:
	return is_carrying() and _item_is_heavy(carried_item_id)


## Множитель скорости ходьбы: 0.75 с ношей, 1.0 пустыми руками.
func get_speed_multiplier() -> float:
	return CARRY_SPEED_MULTIPLIER if is_carrying() else 1.0


func get_carried_display_name() -> String:
	if not is_carrying():
		return ""
	var item: ItemData = Registry.get_item(carried_item_id)
	if item != null and not item.display_name.is_empty():
		return item.display_name
	return carried_item_id


## Взять предмет в руки. false — уже заняты или id некорректный.
##
## meta["from_inventory"] = true — предмет вычитается из инвентаря при взятии
## (так будут работать станки; drop_carry() вернёт его обратно).
func pick_up(item_id: String, meta: Dictionary = {}) -> bool:
	if not Ids.is_valid_id(item_id):
		push_warning("CarryComponent.pick_up: некорректный item_id '%s'" % item_id)
		return false
	if is_carrying():
		return false

	var from_inventory := bool(meta.get("from_inventory", false))
	if from_inventory:
		var taken: Dictionary = WorldState.apply_intent({
			"action": "consume_item", "item_id": item_id, "qty": 1,
		})
		if not bool(taken.get("ok", false)):
			return false

	carried_item_id = item_id
	carried_meta = meta.duplicate(true)
	_build_visual(item_id)
	_snap_visual()
	EventBus.notification.emit("В руках: %s" % get_carried_display_name())
	return true


## Забрать предмет из рук без побочных эффектов. Возвращает item_id ("" — пусто).
func consume_carried() -> String:
	if not is_carrying():
		return ""
	var item_id := carried_item_id
	_clear()
	return item_id


## Убрать предмет из рук: в инвентарь («вылитые» вёдра просто исчезают).
## Никаких физических куч в мире — только состояние и уведомление.
func drop_carry() -> void:
	if not is_carrying():
		return

	var item_id := carried_item_id
	var display_name := get_carried_display_name()
	# Объект мира (например, переносной ящик CarryCrate) возвращается на землю
	# сам: в инвентарь его не кладём, иначе получилась бы «вторая» копия.
	var is_world_object := bool(carried_meta.get("world_object", false))
	_clear()

	if is_world_object:
		EventBus.notification.emit("Опущено: %s" % display_name)
		return

	if item_id == "water_bucket":
		EventBus.notification.emit("Вода вылита на землю.")
		return

	var stored: Dictionary = WorldState.apply_intent({
		"action": "add_item", "item_id": item_id, "qty": 1,
	})
	if bool(stored.get("ok", false)):
		EventBus.notification.emit("Убрано в инвентарь: %s" % display_name)
	else:
		EventBus.notification.emit("Не удалось убрать %s" % display_name)


# ---------------------------------------------------------------------------
# Внутреннее
# ---------------------------------------------------------------------------

func _clear() -> void:
	carried_item_id = ""
	carried_meta = {}
	for child in _visual.get_children():
		child.queue_free()
	_visual.visible = false


func _item_is_heavy(item_id: String) -> bool:
	var item: ItemData = Registry.get_item(item_id)
	return item != null and item.is_heavy()


func _snap_visual() -> void:
	if carry_marker == null or not is_carrying():
		return
	_visual.global_transform = carry_marker.global_transform
	_visual.visible = true


func _follow_marker(delta: float) -> void:
	if not is_carrying() or carry_marker == null:
		return
	_visual.visible = true
	var target := carry_marker.global_transform
	_visual.global_position = _visual.global_position.move_toward(target.origin, FOLLOW_SPEED * delta)
	var target_euler := target.basis.get_euler()
	var weight := clampf(delta * ROTATION_FOLLOW, 0.0, 1.0)
	var current := _visual.global_rotation
	_visual.global_rotation = Vector3(
		lerp_angle(current.x, target_euler.x, weight),
		lerp_angle(current.y, target_euler.y, weight),
		lerp_angle(current.z, target_euler.z, weight)
	)


func _update_camera_roll(delta: float) -> void:
	if camera == null:
		return
	var target := deg_to_rad(-HEAVY_CAMERA_ROLL_DEG) if is_carrying_heavy() else 0.0
	camera.rotation.z = lerp_angle(camera.rotation.z, target, clampf(delta * CAMERA_ROLL_LERP, 0.0, 1.0))


# ---------------------------------------------------------------------------
# Визуал предмета в руках (не RigidBody3D!)
# ---------------------------------------------------------------------------

func _build_visual(item_id: String) -> void:
	for child in _visual.get_children():
		child.queue_free()

	match item_id:
		"water_bucket", "wort_bucket":
			_visual_bucket(item_id == "wort_bucket")
		"kvass_crate":
			_visual_crate()
		"bottle_kvass_classic", "empty_bottle":
			_visual_bottle(item_id == "bottle_kvass_classic")
		_:
			_visual_generic()


func _visual_bucket(is_wort: bool) -> void:
	var body := Color(0.70, 0.69, 0.65)
	var fill := Color(0.78, 0.55, 0.22) if is_wort else Color(0.36, 0.55, 0.66)
	_add_cylinder(0.13, 0.26, body, 0.0, 0.4, 0.55)
	_add_cylinder(0.112, 0.03, fill, 0.115, 0.25, 0.2)
	_add_box(Vector3(0.27, 0.022, 0.022), Vector3(0.0, 0.145, 0.0), Color(0.5, 0.52, 0.52), 0.35, 0.7)


func _visual_crate() -> void:
	_add_box(Vector3(0.36, 0.28, 0.34), Vector3.ZERO, Color(0.58, 0.42, 0.26), 0.95, 0.0)
	_add_box(Vector3(0.38, 0.05, 0.36), Vector3(0.0, 0.11, 0.0), Color(0.44, 0.31, 0.19), 0.95, 0.0)


func _visual_bottle(is_kvass: bool) -> void:
	var color := Color(0.2, 0.32, 0.18) if is_kvass else Color(0.55, 0.62, 0.5)
	_add_cylinder(0.045, 0.24, color, 0.0, 0.15, 0.3)
	_add_cylinder(0.022, 0.09, color, 0.16, 0.15, 0.3)


func _visual_generic() -> void:
	_add_box(Vector3(0.2, 0.2, 0.2), Vector3.ZERO, Color(0.62, 0.55, 0.42), 0.9, 0.0)


func _add_cylinder(radius: float, height: float, color: Color, y: float, roughness: float, metallic: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius * 0.94
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 1
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = Vector3(0.0, y, 0.0)
	instance.material_override = _simple_material(color, roughness, metallic)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(instance)


func _add_box(size: Vector3, position: Vector3, color: Color, roughness: float, metallic: float) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = position
	instance.material_override = _simple_material(color, roughness, metallic)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(instance)


func _simple_material(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material
