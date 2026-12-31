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
## Множитель из настроек (Settings.mouse_sensitivity), по умолчанию 1.0.
var mouse_sensitivity: float = MOUSE_SENSITIVITY
const PITCH_LIMIT_DEG := 85.0
const INTERACT_RANGE := 3.6
## Сколько уровней вверх подниматься от коллайдера к InteractableBase.
const INTERACT_PARENT_DEPTH := 4

# --- Бросок предмета [ПКМ] ---
## Комфортная сила короткого броска: предмет летит вперёд, а не «плюётся».
const THROW_MIN_SPEED := 6.0
## Потолок замаха: дольше THROW_CHARGE_TIME силу не наращиваем — бросок неуправляем.
const THROW_MAX_SPEED := 14.0
const THROW_CHARGE_TIME := 0.8
## Точка вылета перед камерой: предмет не цепляет собственный коллайдер игрока.
const THROW_ORIGIN_OFFSET := 0.6
## И чуть ниже уровня глаз — бросок идёт «из рук», а не из лица.
const THROW_ORIGIN_DROP := 0.15

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var interact_ray: RayCast3D = $Head/Camera3D/InteractRay
@onready var carry: CarryComponent = $CarryComponent

## Управление заблокировано (меню/инвентарь/катсцена).
var input_locked: bool = false
## Что сейчас под прицелом (InteractableBase или null). HUD читает это поле.
var focus_target: Node = null
## Машина, за рулём которой сейчас игрок (null — пешком). Пикап зовёт
## enter_vehicle()/exit_vehicle(); Player при этом замирает, прячется и не
## крутит камеру — картинку показывает камера машины.
var driving_vehicle: Node = null
## Замах ПКМ: держим кнопку — сила растёт (см. THROW_* выше).
var _throw_charging := false
## Сколько секунд держим ПКМ (0..THROW_CHARGE_TIME). Сила зависит только от
## времени, поэтому замах одинаков на любом FPS.
var _throw_charge := 0.0

## На каком расстоянии от центра машины [F] сажает за руль.
const VEHICLE_ENTER_RANGE := 3.8
const VEHICLE_GROUP := "pickup_truck"
## Собранная деревянная тачка (data/machines/handcart.tres): пока она есть в
## WorldState.machines_built, тяжёлую ношу везёт она — штрафа скорости нет.
const HANDCART_MACHINE_ID := "handcart"
var _saved_collision_layer := 0
var _saved_collision_mask := 0

var _bob_time := 0.0
var _bob_offset := 0.0
const BOB_HEIGHT := 0.035
const BOB_SPEED := 9.5
## Спринт частит покачивание и шаги одним множителем: ноги и камера в такт.
const BOB_SPRINT_MULT := 1.35
## Ниже этой горизонтальной скорости игрок «стоит» — шагов нет (как и качания).
const STEP_MIN_SPEED := 0.8

# --- Шаги: процедурный звук (entities/player/player_footsteps.gd) ---
const FootstepsScript := preload("res://entities/player/player_footsteps.gd")
## Поверхность под ногами для тембра шага. Долина — трава и земля; строка
## оставлена точкой расширения под будущую разметку дорог.
const DEFAULT_SURFACE := "grass"

## Полировка камеры: просадка на приземлении, FOV-кик на спринте, наклон (roll).
## Всё мягко и с возвратом — это «вес тела», а не стиль.
## Проседание: потолок в метрах и скорость падения, на которой он набирается.
const LAND_DIP_MAX := 0.12
const LAND_DIP_SPEED_REF := 8.0
const LAND_DIP_RECOVER := 7.0
## Спринт расширяет FOV на столько градусов относительно базового (72° в сцене).
const SPRINT_FOV_KICK_DEG := 6.0
const FOV_LERP := 5.0
## Наклон: амплитуда по осям и жёсткий потолок итогового rotation.z — ±2°.
## Камера не должна «заваливаться»: это деликатный вес тела, а не крен.
## Половину потолка занимает игрок (стрейф + поворот мыши), половину — ноша
## (CarryComponent), поэтому даже с тяжёлой ношей сумма не выходит за ±0.035 рад.
const ROLL_LIMIT_RAD := 0.035
const PLAYER_ROLL_LIMIT_RAD := ROLL_LIMIT_RAD * 0.5
const STRAFE_ROLL_DEG := 0.9
const TURN_ROLL_DEG := 0.7
const ROLL_LERP := 5.0
const TURN_ROLL_DECAY := 8.0
## Импульс поворота мыши (пиксели) — ограничен, чтобы рывок не валил камеру.
const TURN_IMPULSE_LIMIT := 40.0
const TURN_IMPULSE_TO_ROLL := 0.04
## Меньше этого наклон считается нулём — камера не дрожит у горизонта.
const ROLL_SNAP_RAD := 0.0005

var _land_dip := 0.0
var _base_fov := 72.0
var _sprinting := false
## Наклон от стрейфа/поворота; наклон от ноши живёт в CarryComponent и складывается.
## _roll — сглаженное текущее значение (никогда не копится: каждый кадр ведём его
## к цели, посчитанной только из текущего ввода).
var _roll := 0.0
var _turn_impulse := 0.0

## Узел звука шагов. Создаётся программно в _ready(): сцена не меняется.
var _footsteps: Node3D = null
## Фаза между шагами в радианах покачивания: шаг — на каждом полупериоде.
var _step_phase := 0.0
var _stepping := false


func _ready() -> void:
	add_to_group("player")
	if interact_ray != null:
		interact_ray.target_position = Vector3(0.0, 0.0, -INTERACT_RANGE)
		interact_ray.enabled = true
	if camera != null:
		_base_fov = camera.fov
	_build_footsteps()
	var settings := get_node_or_null("/root/Settings")
	if settings != null:
		set_mouse_sensitivity_multiplier(float(settings.get("mouse_sensitivity")))
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Чувствительность мыши = базовая константа × множитель из настроек (0.2..3.0).
func set_mouse_sensitivity_multiplier(mult: float) -> void:
	mouse_sensitivity = MOUSE_SENSITIVITY * clampf(mult, 0.2, 3.0)


func _physics_process(delta: float) -> void:
	# За рулём телом управляет машина: Player не падает, не скользит и не
	# пересчитывает фокус, пока камера показывает поездку.
	if driving_vehicle != null:
		_cancel_throw()
		return
	_update_throw_charge(delta)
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
			and (has_handcart() or not carry.is_carrying_heavy())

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
	# Собранная тачка снимает штраф ноши: вес везёт она, а не спина
	# (множитель 0.75 живёт в CarryComponent и остаётся там для «ручного» переноса).
	if has_handcart():
		return speed
	return speed * carry.get_speed_multiplier()


## Есть ли у игрока собранная деревянная тачка. Пока она есть, тяжёлые предметы
## (ведра, мешки) не замедляют ходьбу и не запрещают бег.
func has_handcart() -> bool:
	return WorldState.machines_built.has(HANDCART_MACHINE_ID)


func _input(event: InputEvent) -> void:
	if input_locked:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		rotate_y(-motion.relative.x * mouse_sensitivity)
		# Импульс поворота копится между кадрами и затухает в _physics_process().
		_turn_impulse = clampf(
			_turn_impulse + motion.relative.x,
			-TURN_IMPULSE_LIMIT,
			TURN_IMPULSE_LIMIT
		)
		head.rotation.x = clampf(
			head.rotation.x - motion.relative.y * mouse_sensitivity,
			deg_to_rad(-PITCH_LIMIT_DEG),
			deg_to_rad(PITCH_LIMIT_DEG)
		)


func _unhandled_input(event: InputEvent) -> void:
	# За рулём единственная кнопка игрока — [F] (выход). WASD читает сама машина.
	if driving_vehicle != null:
		if event.is_action_pressed("drop_carry"):
			driving_vehicle.call("exit_vehicle", self)
			get_viewport().set_input_as_handled()
		return
	if input_locked:
		return
	if event.is_action_pressed("drop_carry"):
		# [F] рядом с пикапом = сесть. Если машины рядом нет — это прежний
		# «сброс ноши» в инвентарь.
		if _try_enter_vehicle():
			get_viewport().set_input_as_handled()
			return
		# Любой предмет в руках у машины: [F] не сажает за руль и не выкидывает
		# ношу — только короткая подсказка. Сам предмет остаётся в руках.
		if _vehicle_in_reach() != null and carry.is_carrying():
			_notify_hands_block_vehicle()
			get_viewport().set_input_as_handled()
			return
		carry.drop_carry()
		return
	# [ПКМ]: бросок предмета из рук. Короткое нажатие — ровный бросок,
	# удержание до THROW_CHARGE_TIME — замах вплоть до THROW_MAX_SPEED.
	if event.is_action_pressed("throw_item"):
		if _can_throw():
			_begin_throw_charge()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_released("throw_item"):
		if _throw_charging:
			_release_throw()
			get_viewport().set_input_as_handled()
		return
	if focus_target == null or not is_instance_valid(focus_target):
		return
	if event.is_action_pressed("interact"):
		focus_target.interact(self)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("alt_interact"):
		focus_target.alt_interact(self)
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# Бросок предмета [ПКМ]
# ---------------------------------------------------------------------------

## Можно ли сейчас бросить: руки заняты, игрок управляет собой и мир не на паузе.
func _can_throw() -> bool:
	return not input_locked \
			and driving_vehicle == null \
			and not get_tree().paused \
			and carry != null \
			and carry.is_carrying()


## Начало замаха: сила всегда стартует с THROW_MIN_SPEED.
func _begin_throw_charge() -> void:
	_throw_charging = true
	_throw_charge = 0.0


## Сброс замаха без броска (пауза, машина, потеря ноши).
func _cancel_throw() -> void:
	_throw_charging = false
	_throw_charge = 0.0


## Замах растёт по времени удержания, а не по кадрам — сила не зависит от FPS.
func _update_throw_charge(delta: float) -> void:
	if not _throw_charging:
		return
	if not _can_throw():
		_cancel_throw()
		return
	_throw_charge = minf(_throw_charge + delta, THROW_CHARGE_TIME)


## Отпускание ПКМ: бросок в направлении взгляда камеры. Короткое нажатие
## (замах ≈ 0) даёт ровные THROW_MIN_SPEED, полный замах — THROW_MAX_SPEED.
func _release_throw() -> void:
	var charge := _throw_charge
	_cancel_throw()
	if not _can_throw() or camera == null:
		return
	var direction := -camera.global_transform.basis.z.normalized()
	var origin := camera.global_position + direction * THROW_ORIGIN_OFFSET
	origin.y -= THROW_ORIGIN_DROP
	var ratio := clampf(charge / THROW_CHARGE_TIME, 0.0, 1.0)
	carry.throw_carried(origin, direction, lerpf(THROW_MIN_SPEED, THROW_MAX_SPEED, ratio))


## Текущий замах ПКМ для UI: 0.0..1.0, где 1.0 — THROW_CHARGE_TIME набрано.
## Пока бросок не заряжается, всегда 0.0 (шкала не «залипает» после броска).
func get_throw_charge_ratio() -> float:
	if not _throw_charging:
		return 0.0
	return clampf(_throw_charge / maxf(THROW_CHARGE_TIME, 0.001), 0.0, 1.0)


## [F] рядом с машиной: пробуем сесть. true — посадили (событие поглощено).
## С предметом в руках не садимся никогда — сначала подсказка
## (_notify_hands_block_vehicle), чтобы ноша не потерялась при посадке.
func _try_enter_vehicle() -> bool:
	var target := _vehicle_in_reach()
	if target == null or carry.is_carrying():
		return false
	return bool(target.call("try_enter", self))


## Короткая подсказка вместо посадки: любой предмет сначала убирают из рук
## (сброс [F]). Предмет при этом не ломается.
func _notify_hands_block_vehicle() -> void:
	EventBus.notification.emit("Сначала уберите предмет [F]")


## Кого сажать: сначала цель под прицелом, иначе ближайшая машина в радиусе.
func _vehicle_in_reach() -> Node:
	if focus_target != null and is_instance_valid(focus_target):
		# Прицел занят другим объектом — [F] остаётся «сбросом ноши», не сажаем.
		return focus_target if focus_target.has_method("try_enter") else null
	var best: Node = null
	var best_distance := VEHICLE_ENTER_RANGE
	for node in get_tree().get_nodes_in_group(VEHICLE_GROUP):
		if not (node is Node3D):
			continue
		var distance := global_position.distance_to((node as Node3D).global_position)
		if distance <= best_distance:
			best_distance = distance
			best = node
	return best


## Пикап посадил игрока: прячем тело, снимаем коллизию, гасим пешую камеру.
func enter_vehicle(vehicle: Node) -> void:
	if driving_vehicle != null or vehicle == null:
		return
	driving_vehicle = vehicle
	_saved_collision_layer = collision_layer
	_saved_collision_mask = collision_mask
	collision_layer = 0
	collision_mask = 0
	visible = false
	velocity = Vector3.ZERO
	# Пешком больше не идём: такт шагов сбрасываем, чтобы после выхода из машины
	# не прозвучал «задержавшийся» шаг от старой фазы.
	_stepping = false
	_step_phase = 0.0
	# Пока едем, _physics_process не крутит камеру: выравниваем сразу, иначе
	# последний наклон «залипнет» до выхода из машины.
	reset_camera_roll()
	set_input_locked(true)
	# За рулём мышь не нужна: обзор ведёт камера машины.
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if camera != null:
		camera.current = false


## Пикап высадил игрока: возвращаем тело в точку у двери и пешую камеру.
func exit_vehicle(at_position: Vector3) -> void:
	if driving_vehicle == null:
		return
	driving_vehicle = null
	global_position = at_position
	velocity = Vector3.ZERO
	visible = true
	collision_layer = _saved_collision_layer
	collision_mask = _saved_collision_mask
	if camera != null:
		camera.current = true
	reset_camera_roll()
	set_input_locked(false)


## Блокировка управления + переключение курсора. Идемпотентно.
func set_input_locked(locked: bool) -> void:
	# Пока сидим в машине, внешние окна (инвентарь) не могут «разблокировать»
	# игрока и вернуть ему управление — выход только через exit_vehicle().
	if driving_vehicle != null and not locked:
		return
	input_locked = locked
	if locked:
		focus_target = null
		_cancel_throw()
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
		_bob_time += delta * _bob_rate()
	else:
		_bob_time = lerpf(_bob_time, 0.0, clampf(delta * 6.0, 0.0, 1.0))
	_update_footsteps(delta, speed)
	var target := sin(_bob_time) * BOB_HEIGHT if is_on_floor() else 0.0
	_bob_offset = lerpf(_bob_offset, target, clampf(delta * 12.0, 0.0, 1.0))
	# Просадка при приземлении идёт в ту же ось, но со своим знаком и затуханием.
	camera.position.y = _bob_offset - _land_dip


## Частота покачивания. Спринт частит шаги, и камера идёт с ними в такт —
## покачивание не «отстаёт» от ног.
func _bob_rate() -> float:
	return BOB_SPEED * (BOB_SPRINT_MULT if _sprinting else 1.0)


## Шаги привязаны к фазе покачивания: шаг — на каждом полупериоде sin, там,
## где голова проходит середину хода. Стоит игрок, летит в прыжке, идёт пауза
## или управление заблокировано — шагов нет. После остановки первый шаг
## прозвучит сразу, как удар первой стопы.
func _update_footsteps(delta: float, speed: float) -> void:
	var moving := is_on_floor() and speed > STEP_MIN_SPEED and not input_locked \
			and not get_tree().paused
	if not moving:
		_stepping = false
		_step_phase = 0.0
		return
	if not _stepping:
		_stepping = true
		_play_step()
		return
	_step_phase += delta * _bob_rate()
	if _step_phase >= PI:
		_step_phase -= PI
		_play_step()


## Один шаг процедурного звука (entities/player/player_footsteps.gd).
## Узел создаётся в _ready(); в headless он спит и step() ничего не делает.
func _play_step() -> void:
	if _footsteps == null:
		return
	_footsteps.call("step", _sprinting, DEFAULT_SURFACE)


func _build_footsteps() -> void:
	_footsteps = FootstepsScript.new()
	_footsteps.name = "Footsteps"
	# Узел у ног (пол игрока — его origin), а не у камеры: шаг идёт от тела.
	_footsteps.position = Vector3(0.0, 0.1, 0.0)
	add_child(_footsteps)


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


## Наклон камеры от стрейфа, поворота мыши и ноши. Единственный автор
## camera.rotation.z: цель считается только из текущего ввода, поэтому наклон
## не накапливается кадр за кадром; плавно возвращаемся к 0.0, когда игрок
## стоит или не крутит камеру, а итог всегда режем потолком ±ROLL_LIMIT_RAD.
func _update_camera_roll(delta: float, strafe: float) -> void:
	if camera == null:
		return
	# Импульс поворота затухает экспоненциально (без зависимости от FPS) и
	# обнуляется, когда становится пылью: «истории поворотов» не остаётся.
	_turn_impulse = lerpf(_turn_impulse, 0.0, clampf(1.0 - exp(-TURN_ROLL_DECAY * delta), 0.0, 1.0))
	if absf(_turn_impulse) < 0.01:
		_turn_impulse = 0.0

	# Цель этого кадра — только текущий ввод. Нет стрейфа и нет импульса мыши —
	# цель ровно 0.0, и камера сама выравнивается.
	var strafe_roll := -clampf(strafe, -1.0, 1.0) * deg_to_rad(STRAFE_ROLL_DEG)
	var turn_roll := -clampf(_turn_impulse * TURN_IMPULSE_TO_ROLL, -1.0, 1.0) * deg_to_rad(TURN_ROLL_DEG)
	var target := clampf(strafe_roll + turn_roll, -PLAYER_ROLL_LIMIT_RAD, PLAYER_ROLL_LIMIT_RAD)

	_roll = lerpf(_roll, target, clampf(1.0 - exp(-ROLL_LERP * delta), 0.0, 1.0))
	if absf(target) < ROLL_SNAP_RAD and absf(_roll) < ROLL_SNAP_RAD:
		_roll = 0.0

	# Наклон от тяжёлой ноши (CarryComponent) складываем и пишем один раз,
	# ограничив сумму: за ±2° камера не уходит никогда.
	var carry_roll := carry.get_camera_roll() if carry != null else 0.0
	camera.rotation.z = clampf(_roll + carry_roll, -ROLL_LIMIT_RAD, ROLL_LIMIT_RAD)


## Мгновенно выровнять камеру. Зовём при посадке в машину и при сбросе ноши:
## даже если _physics_process перестал идти, наклон не «залипнет».
func reset_camera_roll() -> void:
	_roll = 0.0
	_turn_impulse = 0.0
	if carry != null:
		carry.reset_camera_roll()
	if camera != null:
		camera.rotation.z = 0.0
