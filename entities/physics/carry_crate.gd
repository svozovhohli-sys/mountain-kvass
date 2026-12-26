class_name CarryCrate
extends RigidBody3D
## Переносной деревянный ящик для бутылок и крафт-материалов.
##
## Физика: пока ящик стоит в мире — обычный RigidBody3D (слой 1, как у пропов),
## поэтому он лежит на земле, в него можно бросить бутылку и он её «съест»
## только через [E], а не сам. В руках физика выключается (freeze + слой 0), а
## в кадре ящик изображает CarryComponent — так нет второго меша в руках и
## лишнего тела, которое дёргается на HD 8670M.
##
## Вместимость MAX_ITEMS: items — истина о содержимом (id, не модели). Модели
## бутылок/материалов строятся из того же кода, что и PhysProp, и раскладываются
## по слотам внутри ящика после каждого изменения списка.

const MAX_ITEMS := 6
const GROUP := "interactable"
const CRATE_GROUP := "carry_crate"
## id из data/items/kvass_crate.tres (tags: heavy, container) — его и берём в руки.
const CRATE_ITEM_ID := "kvass_crate"
const PHYS_LAYER := 1
const PHYS_MASK := 1

## Геометрия ящика: 0.62 × 0.34 × 0.62, центр — в центре коллизии.
const HALF_WIDTH := 0.31
const HALF_HEIGHT := 0.17
const FLOOR_Y := -0.15
## Внутренние слоты 3 × 2 для моделей содержимого.
const SLOT_XS: Array[float] = [-0.19, 0.0, 0.19]
const SLOT_ZS: Array[float] = [-0.18, 0.18]
const CONTENT_SCALE := 0.62
const CONTENT_Y := -0.038

const WOOD_LIGHT := Color(0.62, 0.47, 0.30)
const WOOD_DARK := Color(0.44, 0.31, 0.19)
const WOOD_EDGE := Color(0.52, 0.38, 0.23)

var items: Array[String] = []
var carried: bool = false

var _carrier: Node = null
var _contents: Node3D

## Модели содержимого — из PhysProp: одни и те же бутылки/материалы в мире и в ящике.
const PhysPropScript := preload("res://entities/physics/phys_prop.gd")


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(CRATE_GROUP)
	collision_layer = PHYS_LAYER
	collision_mask = PHYS_MASK
	mass = 6.0
	_build()
	_refresh_contents()


func _process(_delta: float) -> void:
	if not carried:
		return
	# Ящик держится в руках через CarryComponent. Если ношу убрали (F) или
	# заменили другим предметом — ящик сам аккуратно встаёт у ног игрока.
	if _carrier == null or not is_instance_valid(_carrier) or not _carry_holds_crate(_carrier):
		put_down(_carrier)


# ---------------------------------------------------------------------------
# Содержимое
# ---------------------------------------------------------------------------

## Положить предмет в ящик. false — ящик полон или id некорректный.
func add_item(item_id: String) -> bool:
	if items.size() >= MAX_ITEMS:
		return false
	if not Ids.is_valid_id(item_id):
		push_warning("CarryCrate.add_item: некорректный item_id '%s'" % item_id)
		return false
	items.append(item_id)
	_refresh_contents()
	return true


## Достать один предмет (сверху). "" — ящик пуст.
func take_item() -> String:
	if items.is_empty():
		return ""
	var item_id: String = items.pop_back()
	_refresh_contents()
	return item_id


func is_full() -> bool:
	return items.size() >= MAX_ITEMS


# ---------------------------------------------------------------------------
# Взаимодействие
# ---------------------------------------------------------------------------

func get_prompt(player: Node = null) -> String:
	if carried:
		return ""
	var carry := _carry_of(player)
	var count := "%d/%d" % [items.size(), MAX_ITEMS]
	if carry != null and bool(carry.call("is_carrying")):
		return "[E] Положить в ящик (%s)" % count
	if not items.is_empty():
		return "[E] Достать: %s (%s)   [Shift+E] из инвентаря" % [
			_item_name(items.back()), count,
		]
	return "[E] Ящик пуст (%s)   [Shift+E] из инвентаря" % count


func get_alt_prompt(_player: Node = null) -> String:
	if carried:
		return ""
	return "[R] Взять ящик"


## [E]: из рук в ящик или наоборот; Shift+E — положить первый предмет из
## инвентаря (когда руки пусты, чтобы не путать два разных «положить»).
func interact(player: Node) -> void:
	if carried:
		return

	var carry := _carry_of(player)
	if carry != null and bool(carry.call("is_carrying")):
		_deposit_from_hands(carry)
		return

	if Input.is_key_pressed(KEY_SHIFT):
		_deposit_from_inventory()
		return

	if items.is_empty():
		EventBus.notification.emit("Ящик пуст. Положите предмет из рук [E] или из инвентаря [Shift+E].")
		return
	if carry == null:
		return

	var taken := take_item()
	if not bool(carry.call("pick_up", taken, {"from_world": true})):
		# Руки не приняли предмет — возвращаем его в ящик, ничего не теряем.
		add_item(taken)
		return


## [R]: взять ящик в руки или поставить обратно на землю.
func alt_interact(player: Node) -> void:
	toggle_carry(player)


func toggle_carry(player: Node) -> void:
	if carried:
		put_down(player)
	else:
		take(player)


func take(player: Node) -> bool:
	if carried:
		return false
	if player == null or not is_instance_valid(player):
		return false
	var carry := _carry_of(player)
	if carry == null:
		return false
	if bool(carry.call("is_carrying")):
		EventBus.notification.emit("Руки заняты — сначала освободите их.")
		return false
	if not bool(carry.call("pick_up", CRATE_ITEM_ID, {"world_object": true})):
		return false

	carried = true
	_carrier = player
	freeze = true
	collision_layer = 0
	collision_mask = 0
	visible = false
	EventBus.notification.emit("Ящик в руках: [R] или [F] — поставить")
	return true


## Поставить ящик на землю перед игроком (или там, где он стоял, если игрока нет).
func put_down(player: Node = null) -> void:
	if not carried:
		return
	var carrier: Node = _carrier if is_instance_valid(_carrier) else player
	_carrier = null
	carried = false

	if carrier != null and is_instance_valid(carrier):
		global_position = _drop_point(carrier)
		var carry := _carry_of(carrier)
		if carry != null and _carry_holds_crate(carrier):
			carry.call("consume_carried")
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	collision_layer = PHYS_LAYER
	collision_mask = PHYS_MASK
	visible = true
	freeze = false


# ---------------------------------------------------------------------------
# Обмен с руками и инвентарём
# ---------------------------------------------------------------------------

func _deposit_from_hands(carry: Node) -> void:
	var item_id := String(carry.get("carried_item_id"))
	if item_id.is_empty() or item_id == CRATE_ITEM_ID:
		return
	if not add_item(item_id):
		EventBus.notification.emit("Ящик полон (%d/%d)" % [items.size(), MAX_ITEMS])
		return
	# Предмет из рук не идёт в инвентарь: он теперь лежит в ящике.
	carry.call("consume_carried")
	EventBus.notification.emit("В ящик: %s (%d/%d)" % [
		_item_name(item_id), items.size(), MAX_ITEMS,
	])


## Первый подходящий предмет из инвентаря — в ящик. Никакого UI: ящик не склад,
## а переноска, поэтому и порядок простой — «что первое лежит».
func _deposit_from_inventory() -> bool:
	if is_full():
		EventBus.notification.emit("Ящик полон (%d/%d)" % [items.size(), MAX_ITEMS])
		return false
	var item_id := _first_inventory_item()
	if item_id.is_empty():
		EventBus.notification.emit("В инвентаре нет предметов")
		return false
	var taken: Dictionary = WorldState.apply_intent({
		"action": "consume_item", "item_id": item_id, "qty": 1,
	})
	if not bool(taken.get("ok", false)):
		return false
	if not add_item(item_id):
		WorldState.apply_intent({"action": "add_item", "item_id": item_id, "qty": 1})
		return false
	EventBus.notification.emit("Из инвентаря в ящик: %s (%d/%d)" % [
		_item_name(item_id), items.size(), MAX_ITEMS,
	])
	return true


func _first_inventory_item() -> String:
	for key in WorldState.inventory:
		var item_id := String(key)
		if item_id == CRATE_ITEM_ID:
			continue
		if int(WorldState.inventory[key]) > 0 and Ids.is_valid_id(item_id):
			return item_id
	return ""


func _item_name(item_id: String) -> String:
	var item: ItemData = Registry.get_item(item_id)
	if item != null and not item.display_name.is_empty():
		return item.display_name
	return item_id.replace("_", " ")


func _carry_of(player: Node) -> Node:
	if player == null or not is_instance_valid(player):
		return null
	var carry: Variant = player.get("carry")
	return carry as Node


func _carry_holds_crate(player: Node) -> bool:
	var carry := _carry_of(player)
	if carry == null or not bool(carry.call("is_carrying")):
		return false
	return String(carry.get("carried_item_id")) == CRATE_ITEM_ID


func _drop_point(player: Node) -> Vector3:
	var forward: Vector3 = -player.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length_squared() > 0.0001 else Vector3.FORWARD
	return player.global_position + forward * 0.7 + Vector3(0.0, 0.5, 0.0)


# ---------------------------------------------------------------------------
# Геометрия
# ---------------------------------------------------------------------------

## Ящик: дно, четыре стенки-борта, стойки по углам и верхний обод.
func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var visual := Node3D.new()
	visual.name = "Visual"
	add_child(visual)

	_add_box(visual, Vector3(HALF_WIDTH * 2.0, 0.04, HALF_WIDTH * 2.0),
		Vector3(0.0, FLOOR_Y, 0.0), WOOD_LIGHT)
	for side: float in [-1.0, 1.0]:
		_add_box(visual, Vector3(0.03, 0.22, HALF_WIDTH * 2.0),
			Vector3(side * (HALF_WIDTH - 0.015), -0.06, 0.0), WOOD_LIGHT)
		_add_box(visual, Vector3(HALF_WIDTH * 2.0, 0.22, 0.03),
			Vector3(0.0, -0.06, side * (HALF_WIDTH - 0.015)), WOOD_LIGHT)
		# Верхний обод: бортик чуть темнее, чтобы ящик читался, а не «коробкой».
		_add_box(visual, Vector3(0.05, 0.035, HALF_WIDTH * 2.0),
			Vector3(side * (HALF_WIDTH - 0.025), 0.055, 0.0), WOOD_EDGE)
		_add_box(visual, Vector3(HALF_WIDTH * 2.0, 0.035, 0.05),
			Vector3(0.0, 0.055, side * (HALF_WIDTH - 0.025)), WOOD_EDGE)
		for other: float in [-1.0, 1.0]:
			_add_box(visual, Vector3(0.055, 0.34, 0.055),
				Vector3(side * (HALF_WIDTH - 0.028), 0.0,
					other * (HALF_WIDTH - 0.028)), WOOD_DARK)

	_contents = Node3D.new()
	_contents.name = "Contents"
	visual.add_child(_contents)

	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	var shape := BoxShape3D.new()
	shape.size = Vector3(HALF_WIDTH * 2.0, HALF_HEIGHT * 2.0, HALF_WIDTH * 2.0)
	collision.shape = shape
	add_child(collision)


## Раскладка моделей по слотам. Пересобирается только при add/take — 6 мешей
## максимум, это дешевле, чем держать скрытые узлы стопкой.
func _refresh_contents() -> void:
	if _contents == null:
		return
	for child in _contents.get_children():
		_contents.remove_child(child)
		child.queue_free()

	for index in items.size():
		var slot := index % (SLOT_XS.size() * SLOT_ZS.size())
		var column := slot % SLOT_XS.size()
		var row := floori(float(slot) / float(SLOT_XS.size()))
		var model := PhysPropScript.build_visual(items[index])
		model.name = "Item%d" % index
		model.position = Vector3(SLOT_XS[column], CONTENT_Y, SLOT_ZS[row])
		model.scale = Vector3.ONE * CONTENT_SCALE
		_contents.add_child(model)


func _add_box(root: Node3D, size: Vector3, position: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = position
	instance.material_override = _material(color)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(instance)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material
