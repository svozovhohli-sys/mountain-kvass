class_name CarryComponent
extends Node
## «Руки» игрока: один предмет в руках, без физики.
##
## Почему не RigidBody3D: на HD 8670M десяток rigid body — уже слайд-шоу
## (см. DEVLOG #001). Предмет — обычный MeshInstance3D, который плавно догоняет
## HeldItemAnchor перед камерой. drop_carry() не прячет предмет в «рюкзак», а
## ставит его на землю перед игроком физическим PhysProp — вещь остаётся в мире.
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
## Физическое тело брошенного предмета. Тот же preload-подход, что и у моделей.
const PhysPropScript := preload("res://entities/physics/phys_prop.gd")
## Группа переносного ящика: по ней находим тело, которое сейчас «в руках».
const CARRY_CRATE_GROUP := "carry_crate"
## Слои мира, которые возвращаем телу при броске (как у PhysProp/CarryCrate).
const PHYS_LAYER := 1
const PHYS_MASK := 1
## Бросок уходит не камнем вниз, а дугой: к скорости добавляем подъём.
const THROW_LIFT := Vector3(0.0, 1.8, 0.0)
## Лёгкий крутящий момент, чтобы полёт читался живым, но не «вертелся волчком».
const THROW_SPIN := 2.5
## [F] «оставить»: предмет встаёт в 1.1 м перед игроком и на 0.35 м над землёй —
## ровно на высоте, с которой физика сама укладывает его на грунт.
const DROP_FORWARD := 1.1
const DROP_LIFT := 0.35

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
## (так будут работать станки). drop_carry() в инвентарь больше не возвращает:
## предмет остаётся в мире физическим телом — «рюкзака» в игре нет.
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


## Взять 1 шт. предмета из инвентаря в руки. Остаток совместимости до Шага Б/В:
## UI инвентаря в HUD уже нет, метод зовут только старые тесты и будущие станки.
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


## Оставить предмет [F]: перед игроком появляется PhysProp с тем же item_id.
## В «невидимый рюкзак» не уходит ничего — вещь остаётся в мире и берётся снова [E].
## Объект мира (переносной ящик CarryCrate) возвращается на землю сам: новый
## PhysProp не спавним, иначе получилась бы «вторая» копия.
func drop_carry() -> void:
	if not is_carrying():
		return

	var item_id := carried_item_id
	var display_name := get_carried_display_name()
	var is_world_object := bool(carried_meta.get("world_object", false))
	_clear()

	if is_world_object:
		EventBus.notification.emit("Опущено: %s" % display_name)
		return

	var dropped: Node = _spawn_prop(item_id, {}, _drop_point(), Vector3.ZERO, Vector3.ZERO)
	if dropped == null:
		# Мир не принял тело (нет сцены) — предмет лучше вернуть в руки, чем потерять.
		pick_up(item_id)
		EventBus.notification.emit("Не удалось оставить %s" % display_name)
		return
	EventBus.notification.emit("Оставлено: %s" % display_name)


# ---------------------------------------------------------------------------
# Внутреннее
# ---------------------------------------------------------------------------

## Бросок предмета из рук [ПКМ]. Возвращает брошенное тело (PhysProp/CarryCrate)
## или null, если руки пусты / предмет не удалось выпустить.
##
## Предмет НЕ уходит в инвентарь: он остаётся в мире физическим телом. Для
## world_object (ящик) оживляем уже существующее тело, для обычного предмета
## (бутылка, материал) спавним новый PhysProp — ровно один, без «второй копии».
func throw_carried(origin: Vector3, direction: Vector3, speed: float) -> Node:
	if not is_carrying():
		return null

	var item_id := carried_item_id
	var item_meta := carried_meta.duplicate(true)
	var display_name := get_carried_display_name()
	var dir := direction.normalized() if direction.length_squared() > 0.0001 else Vector3.FORWARD
	var launch := dir * maxf(speed, 0.0) + THROW_LIFT
	var spin := _throw_spin(dir)

	var thrown: Node = _throw_world_object(origin, launch, spin)
	if thrown == null:
		thrown = _spawn_prop(item_id, item_meta, origin, launch, spin)
	if thrown == null:
		# Мир не принял тело (нет сцены) — предмет лучше оставить в руках, чем потерять.
		return null

	_clear()
	EventBus.notification.emit("Брошено: %s" % display_name)
	return thrown


## Отпустить существующее тело мира (переносной ящик). Ящик сам «решает»
## в _process(), что ношу убрали, поэтому сначала отвязываем его от рук.
func _throw_world_object(origin: Vector3, launch: Vector3, spin: Vector3) -> Node:
	var body := _find_world_object()
	if body == null:
		return null
	body.set("carried", false)
	body.set("_carrier", null)
	body.global_position = origin
	body.collision_layer = PHYS_LAYER
	body.collision_mask = PHYS_MASK
	body.visible = true
	# Скорость — только после возврата физике: у замороженного тела импульс копится.
	body.freeze = false
	body.linear_velocity = launch
	body.angular_velocity = spin
	body.sleeping = false
	return body


## Тело, которое сейчас держат в руках как world_object. Мета может хранить
## прямую ссылку на узел (будущее) или флаг true — тогда ищем ящик по группе.
func _find_world_object() -> RigidBody3D:
	var stored: Variant = carried_meta.get("world_object")
	if stored is RigidBody3D:
		return stored as RigidBody3D
	# Флаг bool(true) — значит «ищи тело в группе ящиков»; null/прочее — не world_object.
	if not (stored is bool) or not bool(stored):
		return null
	for candidate in get_tree().get_nodes_in_group(CARRY_CRATE_GROUP):
		if not (candidate is RigidBody3D):
			continue
		var flag: Variant = candidate.get("carried")
		if flag is bool and bool(flag):
			return candidate as RigidBody3D
	return null


## Обычный предмет в мире: новый PhysProp с тем же item_id/метой, сразу по физике.
## Общий путь для [ПКМ]-броска и [F]-«оставить» (там скорости нулевые).
func _spawn_prop(item_id: String, item_meta: Dictionary, origin: Vector3,
		launch: Vector3, spin: Vector3) -> Node:
	var parent: Node = get_tree().current_scene
	if parent == null:
		parent = get_tree().root
	if parent == null:
		return null
	var prop := PhysPropScript.new() as RigidBody3D
	prop.set("item_id", item_id)
	prop.set("meta", item_meta)
	parent.add_child(prop)
	prop.global_position = origin
	prop.linear_velocity = launch
	prop.angular_velocity = spin
	prop.sleeping = false
	return prop


## Точка [F]-«оставить»: чуть впереди игрока и над землёй (см. DROP_FORWARD/DROP_LIFT).
## Смотрит туда же, куда и тело игрока (-Z базиса), — предмет ложится на виду.
func _drop_point() -> Vector3:
	var player := get_parent() as Node3D
	if player == null:
		return Vector3(0.0, DROP_LIFT, 0.0)
	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = Vector3.FORWARD
	return player.global_position + forward.normalized() * DROP_FORWARD \
			+ Vector3(0.0, DROP_LIFT, 0.0)


## Ось «кувырка» броска: поперёк направления полёта, с запасом для броска вверх.
func _throw_spin(direction: Vector3) -> Vector3:
	var axis := direction.cross(Vector3.UP)
	if axis.length_squared() < 0.0001:
		axis = Vector3.RIGHT
	return axis.normalized() * THROW_SPIN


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

