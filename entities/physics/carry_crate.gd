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

## Зазор над найденной поверхностью: визуальная дорога/земля в мире нарисована
## на несколько сантиметров выше своего коллайдера (плоскость terrain). Без
## запаса ящик «утопает» в текстуру (скрин 77), поэтому ставим с запасом.
const DROP_CLEARANCE := 0.04
## Страховка от провала: ниже этого порога тело считается улетевшим под мир.
const FALL_LIMIT_Y := -0.5
## Куда мягко возвращаем провалившийся ящик (x/z сохраняем).
const RECOVER_Y := 0.5

## Геометрия ящика: 0.5 × 0.3 × 0.5, центр — в центре коллизии.
const HALF_WIDTH := 0.25
const HALF_HEIGHT := 0.15
const FLOOR_Y := -0.13
## Внутренние слоты 3 × 2 для моделей содержимого.
const SLOT_XS: Array[float] = [-0.095, 0.0, 0.095]
const SLOT_ZS: Array[float] = [-0.095, 0.095]
const CONTENT_SCALE := 0.92
const CONTENT_Y := 0.043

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


func _physics_process(_delta: float) -> void:
	# Свободное тело не должно улетать под пол (дыра в коллайдере, тонкий
	# тримеш, телепорт): мягко поднимаем его обратно и гасим скорость.
	if carried or freeze:
		return
	if global_position.y >= FALL_LIMIT_Y:
		return
	# Ложбина ручья вырезана до -0.6, т.е. лежит ниже порога. Если под ящиком
	# есть твёрдая поверхность — он стоит в низине, а не провалился: не трогаем,
	# иначе он будет бесконечно прыгать между 0.5 и дном.
	if _has_ground_below():
		return
	var recovered := global_position
	recovered.y = RECOVER_Y
	global_position = recovered
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = false


## Есть ли под ящиком поверхность слоя земли (1) в пределах его габарита.
func _has_ground_below() -> bool:
	var space := get_world_3d().direct_space_state
	var exclude: Array[RID] = [get_rid()]
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0.0, HALF_HEIGHT, 0.0),
		global_position + Vector3(0.0, -1.0, 0.0), PHYS_MASK, exclude)
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return false
	# Поверхность не должна быть далеко внизу (иначе это уже падение в пустоту).
	return float(hit.position.y) >= global_position.y - 0.2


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
		# Без наклона: только поворот по yaw игрока.
		global_basis = Basis(Vector3.UP, carrier.global_rotation.y)
		var carry := _carry_of(carrier)
		if carry != null and _carry_holds_crate(carrier):
			carry.call("consume_carried")
	collision_layer = PHYS_LAYER
	collision_mask = PHYS_MASK
	visible = true
	freeze = false
	# Нулевая скорость — только после возврата физике: у замороженного тела
	# скорости не применяются и ящик иначе «выстреливает» с накопленным импульсом.
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = false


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


## Точка постановки: перед игроком по его yaw (наклон не берём). Если впереди
## стена/прилавок — отступаем назад. Высоту берём raycast'ом вниз от головы,
## чтобы ящик не провалился под землю и не встал внутри коллайдера.
func _drop_point(player: Node) -> Vector3:
	var yaw_basis := Basis(Vector3.UP, player.global_rotation.y)
	var forward: Vector3 = -yaw_basis.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length_squared() > 0.0001 else Vector3.FORWARD
	var origin: Vector3 = player.global_position
	var space := get_world_3d().direct_space_state
	var distance := 0.7
	# Горизонтальная проверка: не ставим ящик внутрь стены.
	var wall_query := PhysicsRayQueryParameters3D.create(
		origin + Vector3(0.0, 0.5, 0.0),
		origin + Vector3(0.0, 0.5, 0.0) + forward * (distance + HALF_WIDTH))
	wall_query.exclude = _drop_exclusions(player)
	var wall_hit := space.intersect_ray(wall_query)
	if not wall_hit.is_empty():
		distance = maxf(0.0, wall_hit.position.distance_to(origin + Vector3(0.0, 0.5, 0.0)) - HALF_WIDTH - 0.05)
		distance = minf(distance, 0.7)
	var target_xz := origin + forward * distance
	# Вертикальная проверка: пол под точкой постановки. Маска — только слой
	# земли/дороги (1), сам ящик и игрок исключены, чтобы луч не поймал себя.
	var down_query := PhysicsRayQueryParameters3D.create(
		Vector3(target_xz.x, origin.y + 1.5, target_xz.z),
		Vector3(target_xz.x, origin.y - 3.0, target_xz.z))
	down_query.collision_mask = PHYS_MASK
	down_query.exclude = _drop_exclusions(player)
	var down_hit := space.intersect_ray(down_query)
	var ground_y: float = down_hit.position.y if not down_hit.is_empty() else origin.y
	# Безопасный фолбэк: не ставим ниже нулевой плоскости мира.
	ground_y = maxf(ground_y, 0.0)
	return Vector3(target_xz.x, ground_y + HALF_HEIGHT + DROP_CLEARANCE, target_xz.z)


func _drop_exclusions(player: Node) -> Array[RID]:
	var exclude: Array[RID] = [get_rid()]
	if player is CollisionObject3D:
		exclude.append((player as CollisionObject3D).get_rid())
	return exclude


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
		_add_box(visual, Vector3(0.03, 0.2, HALF_WIDTH * 2.0),
			Vector3(side * (HALF_WIDTH - 0.015), -0.03, 0.0), WOOD_LIGHT)
		_add_box(visual, Vector3(HALF_WIDTH * 2.0, 0.2, 0.03),
			Vector3(0.0, -0.03, side * (HALF_WIDTH - 0.015)), WOOD_LIGHT)
		# Верхний обод: бортик чуть темнее, чтобы ящик читался, а не «коробкой».
		_add_box(visual, Vector3(0.045, 0.03, HALF_WIDTH * 2.0),
			Vector3(side * (HALF_WIDTH - 0.022), 0.135, 0.0), WOOD_EDGE)
		_add_box(visual, Vector3(HALF_WIDTH * 2.0, 0.03, 0.045),
			Vector3(0.0, 0.135, side * (HALF_WIDTH - 0.022)), WOOD_EDGE)
		for other: float in [-1.0, 1.0]:
			_add_box(visual, Vector3(0.05, 0.28, 0.05),
				Vector3(side * (HALF_WIDTH - 0.025), 0.0,
					other * (HALF_WIDTH - 0.025)), WOOD_DARK)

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
