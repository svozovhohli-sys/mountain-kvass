class_name Player
extends CharacterBody3D
## Игрок от первого лица: ходьба/бег/прыжок, mouselook, луч взаимодействия.
##
## Всё взаимодействие — через InteractableBase в группе "interactable":
## [E] interact(), [R] alt_interact(), [F] сброс ноши. UI только читает
## focus_target и рисует подсказки — логики в HUD нет.
##
## set_input_locked(true) — единая точка «игрок не управляет собой»: меню,
## инвентарь, диалоги и будущие мини-игры дёргают только её.

const WALK_SPEED := 4.8
const RUN_SPEED := 7.2
const JUMP_VELOCITY := 4.8
const GRAVITY := 18.0
const GROUND_ACCEL := 45.0
const AIR_ACCEL := 12.0
const MOUSE_SENSITIVITY := 0.0026
const PITCH_LIMIT_DEG := 85.0
const INTERACT_RANGE := 3.6
## Сколько уровней вверх подниматься от коллайдера к InteractableBase.
const INTERACT_PARENT_DEPTH := 4

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var interact_ray: RayCast3D = $Head/Camera3D/InteractRay
@onready var carry: CarryComponent = $CarryComponent

## Управление заблокировано (меню/инвентарь/катсцена).
var input_locked: bool = false
## Что сейчас под прицелом (InteractableBase или null). HUD читает это поле.
var focus_target: Node = null

var _bob_time := 0.0
var _bob_offset := 0.0
const BOB_HEIGHT := 0.035
const BOB_SPEED := 9.5

## Полировка камеры: просадка на приземлении, FOV-кик на спринте, наклон (roll).
## Всё мягко и с возвратом — это «вес тела», а не стиль.
## Проседание: потолок в метрах и скорость падения, на которой он набирается.
const LAND_DIP_MAX := 0.12
const LAND_DIP_SPEED_REF := 8.0
const LAND_DIP_RECOVER := 7.0
## Спринт расширяет FOV на столько градусов относительно базового (72° в сцене).
const SPRINT_FOV_KICK_DEG := 6.0
const FOV_LERP := 5.0
## Наклон: амплитуда по осям и общий потолок (±2.2° — деликатно).
const STRAFE_ROLL_DEG := 1.8
const TURN_ROLL_DEG := 1.6
const ROLL_LIMIT_DEG := 2.2
const ROLL_LERP := 5.0
const TURN_ROLL_DECAY := 8.0
## Импульс поворота мыши (пиксели) — ограничен, чтобы рывок не валил камеру.
const TURN_IMPULSE_LIMIT := 40.0
const TURN_IMPULSE_TO_ROLL := 0.04

var _land_dip := 0.0
var _base_fov := 72.0
var _sprinting := false
## Наклон от стрейфа/поворота; наклон от ноши живёт в CarryComponent и складывается.
var _roll := 0.0
var _turn_impulse := 0.0


func _ready() -> void:
	add_to_group("player")
	if interact_ray != null:
		interact_ray.target_position = Vector3(0.0, 0.0, -INTERACT_RANGE)
		interact_ray.enabled = true
	if camera != null:
		_base_fov = camera.fov
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	var was_on_floor := is_on_floor()
	# Вертикальная скорость берём до move_and_slide(): он гасит её о пол.
	var fall_speed := maxf(-velocity.y, 0.0)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	var direction := Vector3.ZERO
	var strafe := 0.0
	if not input_locked:
		var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		strafe = input_vector.x
		direction = (transform.basis * Vector3(input_vector.x, 0.0, input_vector.y))
		direction.y = 0.0
		if direction.length_squared() > 0.0001:
			direction = direction.normalized()

	_sprinting = not input_locked \
			and direction.length_squared() > 0.0001 \
			and Input.is_action_pressed("sprint") \
			and not carry.is_carrying_heavy()

	var target_speed := _target_speed()
	var accel := GROUND_ACCEL if is_on_floor() else AIR_ACCEL
	var planar := Vector3(velocity.x, 0.0, velocity.z)
	planar = planar.move_toward(direction * target_speed, accel * delta)
	velocity.x = planar.x
	velocity.z = planar.z

	if not input_locked and Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	move_and_slide()
	_update_focus()
	_update_landing(was_on_floor, fall_speed, delta)
	_update_head_bob(delta, planar.length())
	_update_camera_fov(delta)
	_update_camera_roll(delta, strafe)


func _target_speed() -> float:
	# Бег с тяжёлой ношей недоступен — вес должен чувствоваться, а не прощаться.
	# _sprinting уже учитывает направление, Shift и ношу (см. _physics_process).
	var speed := RUN_SPEED if _sprinting else WALK_SPEED
	return speed * carry.get_speed_multiplier()


func _input(event: InputEvent) -> void:
	if input_locked:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		rotate_y(-motion.relative.x * MOUSE_SENSITIVITY)
		# Импульс поворота копится между кадрами и затухает в _physics_process().
		_turn_impulse = clampf(
			_turn_impulse + motion.relative.x,
			-TURN_IMPULSE_LIMIT,
			TURN_IMPULSE_LIMIT
		)
		head.rotation.x = clampf(
			head.rotation.x - motion.relative.y * MOUSE_SENSITIVITY,
			deg_to_rad(-PITCH_LIMIT_DEG),
			deg_to_rad(PITCH_LIMIT_DEG)
		)


func _unhandled_input(event: InputEvent) -> void:
	if input_locked:
		return
	if event.is_action_pressed("drop_carry"):
		carry.drop_carry()
		return
	if focus_target == null or not is_instance_valid(focus_target):
		return
	if event.is_action_pressed("interact"):
		focus_target.interact(self)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("alt_interact"):
		focus_target.alt_interact(self)
		get_viewport().set_input_as_handled()


## Блокировка управления + переключение курсора. Идемпотентно.
func set_input_locked(locked: bool) -> void:
	input_locked = locked
	if locked:
		focus_target = null
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if locked else Input.MOUSE_MODE_CAPTURED


## Кого сейчас видит луч (InteractableBase или null).
func get_focus_target() -> Node:
	return focus_target


func _update_focus() -> void:
	var found: Node = null
	if not input_locked and interact_ray != null:
		interact_ray.force_raycast_update()
		if interact_ray.is_colliding():
			var collider := interact_ray.get_collider()
			if collider is Node:
				found = _find_interactable(collider as Node)
	focus_target = found


func _find_interactable(from: Node) -> Node:
	var node: Node = from
	for _i in INTERACT_PARENT_DEPTH:
		if node == null:
			return null
		if node.is_in_group(InteractableBase.GROUP):
			return node
		node = node.get_parent()
	return null


func _update_head_bob(delta: float, speed: float) -> void:
	if speed > 0.4 and is_on_floor():
		_bob_time += delta * BOB_SPEED
	else:
		_bob_time = lerpf(_bob_time, 0.0, clampf(delta * 6.0, 0.0, 1.0))
	var target := sin(_bob_time) * BOB_HEIGHT if is_on_floor() else 0.0
	_bob_offset = lerpf(_bob_offset, target, clampf(delta * 12.0, 0.0, 1.0))
	# Просадка при приземлении идёт в ту же ось, но со своим знаком и затуханием.
	camera.position.y = _bob_offset - _land_dip


## Мягкое проседание камеры в момент касания земли.
## Глубина пропорциональна скорости падения (с потолком LAND_DIP_MAX), потом плавный возврат.
func _update_landing(was_on_floor: bool, fall_speed: float, delta: float) -> void:
	_land_dip = lerpf(_land_dip, 0.0, clampf(delta * LAND_DIP_RECOVER, 0.0, 1.0))
	if was_on_floor or not is_on_floor():
		return
	var depth := clampf(fall_speed / LAND_DIP_SPEED_REF, 0.0, 1.0) * LAND_DIP_MAX
	_land_dip = maxf(_land_dip, depth)


## Лёгкий FOV-кик на спринте: расширяем и плавно возвращаем к базовому.
func _update_camera_fov(delta: float) -> void:
	if camera == null:
		return
	var target := (_base_fov + SPRINT_FOV_KICK_DEG) if _sprinting else _base_fov
	camera.fov = lerpf(camera.fov, target, clampf(delta * FOV_LERP, 0.0, 1.0))


## Наклон камеры от стрейфа и поворота мыши. Наклон от тяжёлой ноши
## (CarryComponent) не затирается — складываем его с нашим и пишем один раз.
func _update_camera_roll(delta: float, strafe: float) -> void:
	if camera == null:
		return
	_turn_impulse = lerpf(_turn_impulse, 0.0, clampf(delta * TURN_ROLL_DECAY, 0.0, 1.0))
	var strafe_roll := -strafe * deg_to_rad(STRAFE_ROLL_DEG)
	var turn_roll := -clampf(_turn_impulse * TURN_IMPULSE_TO_ROLL, -1.0, 1.0) * deg_to_rad(TURN_ROLL_DEG)
	var limit := deg_to_rad(ROLL_LIMIT_DEG)
	var target := clampf(strafe_roll + turn_roll, -limit, limit)
	_roll = lerp_angle(_roll, target, clampf(delta * ROLL_LERP, 0.0, 1.0))
	var carry_roll := carry.get_camera_roll() if carry != null else 0.0
	camera.rotation.z = carry_roll + _roll
