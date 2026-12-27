class_name CarryComponent
extends Node
## «Руки» игрока: один предмет в руках, без физики.
##
## Почему не RigidBody3D: на HD 8670M десяток rigid body — уже слайд-шоу
## (см. DEVLOG #001). Предмет — обычный MeshInstance3D, который плавно догоняет
## HeldItemAnchor перед камерой. Ронять его «в мир» не нужно: drop_carry()
## убирает предмет в инвентарь или «выливает» его.
##
## Скорость и наклон камеры живут здесь же: это свойства экипировки, а не игрока,
## и станкам/мини-играм нужен один вызов get_speed_multiplier().

## Насколько быстро меш догоняет точку крепления (м/с) — «инерция» предмета в руках.
const FOLLOW_SPEED := 9.0
const ROTATION_FOLLOW := 10.0
## Тяжёлый предмет в руках замедляет ходьбу до 75%.
const CARRY_SPEED_MULTIPLIER := 0.75
## Тяжёлый предмет чуть «заваливает» камеру — читается как вес.
## Не больше половины общего потолка наклона (±2°, см. Player.ROLL_LIMIT_RAD):
## вторая половина остаётся стрейфу/повороту, поэтому камера не «падает набок».
const HEAVY_CAMERA_ROLL_DEG := 1.0
const CAMERA_ROLL_LERP := 5.0
## Меньше этого наклон ноши считается нулём — камера не дрожит у горизонта.
const CAMERA_ROLL_SNAP_RAD := 0.0002

## Модели viewmodel. preload, а не глобальный class_name: так скрипт работает и
## в headless-прогонах, где кэш глобальных классов не пересобран.
const HeldItemModelsScript := preload("res://entities/player/held_item_models.gd")

## Куда предмет «встаёт» перед камерой. Задаётся в player.tscn.
## HeldItemAnchor сам покачивается на ходу и мягко отстаёт при повороте головы.
@export var held_anchor: Node3D
## Камера первого лица. Сейчас наклон от ноши применяет Player
## (складывает с стрейфом/поворотом), но связь оставляем: на неё смотрит player.tscn.
@export var camera: Camera3D

var carried_item_id: String = ""
var carried_meta: Dictionary = {}

var _visual: Node3D
## Текущий наклон камеры от ноши (радианы). Player складывает его со своим
## наклоном и пишет в camera.rotation.z один раз — так источники не затирают друг друга.
var _camera_roll := 0.0


func _ready() -> void:
	_visual = Node3D.new()
	_visual.name = "CarriedVisual"
	_visual.top_level = true
	_visual.visible = false
	add_child(_visual)
	EventBus.label_saved.connect(_on_label_saved)


func _exit_tree() -> void:
	if EventBus.label_saved.is_connected(_on_label_saved):
		EventBus.label_saved.disconnect(_on_label_saved)


func _process(delta: float) -> void:
	_follow_anchor(delta)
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


## Взять 1 шт. предмета из инвентаря в руки (клик по ячейке в открытом инвентаре).
## Если руки заняты — сначала текущий предмет возвращается в инвентарь (без выливания воды).
## Возвращает "" при успехе, иначе код причины; при ошибке состояние не меняется.
func take_from_inventory(item_id: String) -> String:
	if not Ids.is_valid_id(item_id) or WorldState.get_item_count(item_id) <= 0:
		return "no_item"

	if is_carrying():
		# Ящик (world_object) в инвентарь не кладём: его опускают [F] на землю.
		if bool(carried_meta.get("world_object", false)):
			return "hands_locked"
		var held_id := carried_item_id
		var held_meta := carried_meta.duplicate(true)
		consume_carried()
		var stored: Dictionary = WorldState.apply_intent({
			"action": "add_item", "item_id": held_id, "qty": 1,
		})
		if not bool(stored.get("ok", false)):
			# Не должно случиться (id проверен при взятии), но предмет не теряем: возвращаем в руки.
			held_meta.erase("from_inventory")
			pick_up(held_id, held_meta)
			return "store_failed"

	if not pick_up(item_id, {"from_inventory": true}):
		return "take_failed"
	return ""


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
	# Ведро, взятое из инвентаря, возвращаем в инвентарь, а не выливаем.
	var from_inventory := bool(carried_meta.get("from_inventory", false))
	_clear()

	if is_world_object:
		EventBus.notification.emit("Опущено: %s" % display_name)
		return

	if item_id == "water_bucket" and not from_inventory:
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
	if held_anchor == null or not is_carrying():
		return
	_visual.global_transform = held_anchor.global_transform
	_visual.visible = true


func _follow_anchor(delta: float) -> void:
	if not is_carrying() or held_anchor == null:
		return
	_visual.visible = true
	var target := held_anchor.global_transform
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
	var limit := deg_to_rad(HEAVY_CAMERA_ROLL_DEG)
	var target := -limit if is_carrying_heavy() else 0.0
	# Экспоненциальное сглаживание без зависимости от FPS: наклон не копится
	# кадр за кадром, а всегда тянется к текущей цели (0.0 — руки пусты).
	_camera_roll = lerpf(_camera_roll, target, clampf(1.0 - exp(-CAMERA_ROLL_LERP * delta), 0.0, 1.0))
	_camera_roll = clampf(_camera_roll, -limit, limit)
	if absf(_camera_roll) < CAMERA_ROLL_SNAP_RAD:
		_camera_roll = 0.0


## Мгновенно снять наклон от ноши (посадка в машину, сброс состояния).
func reset_camera_roll() -> void:
	_camera_roll = 0.0


## Наклон камеры от ноши (радианы). Не пишет в камеру: единственный автор
## camera.rotation.z — Player, он складывает этот наклон со стрейфом/поворотом.
func get_camera_roll() -> float:
	return _camera_roll


# ---------------------------------------------------------------------------
# Визуал предмета в руках (не RigidBody3D!)
# ---------------------------------------------------------------------------

## Модель выбирается по item_id и живёт в HeldItemModels: тот же код для руки,
## мира и ящика, чтобы предмет не менял облик при подборе. Смена мгновенная.
func _build_visual(item_id: String, label_id: String = "") -> void:
	for child in _visual.get_children():
		_visual.remove_child(child)
		child.queue_free()

	var model := HeldItemModelsScript.build(item_id, label_id)
	_visual.add_child(model)


## Этикетка сохранена: если в руках бутылка с этикеткой, пересобираем модель сразу.
func _on_label_saved(label_id: String) -> void:
	if not is_carrying():
		return
	if not HeldItemModelsScript.BOTTLE_COLORS.has(carried_item_id) or carried_item_id == "empty_bottle":
		return
	_build_visual(carried_item_id, label_id)

