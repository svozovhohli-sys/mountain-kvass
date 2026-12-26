class_name HeldItemAnchor
extends Node3D
## Узел крепления viewmodel: точка перед камерой, где «висит» предмет в руках.
##
## Сам предмет рисует CarryComponent (CarriedVisual догоняет этот узел), поэтому
## узел отвечает только за «жизнь» кадра: дыхание, покачивание на ходу и мягкое
## отставание при повороте головы. Никакой физики и коллизий — это не тело, а рука.
##
## Базовое положение задаётся трансформом узла в player.tscn (правый низ кадра),
## наклон — hold_rotation_deg: предмет развёрнут к игроку на три четверти.

const PLAYER_GROUP := "player"
## Опорная скорость ходьбы: на ней покачивание максимальное (бег лишь ускоряет фазу).
const WALK_REFERENCE_SPEED := 4.8

## Наклон предмета в руке относительно камеры (градусы).
@export var hold_rotation_deg := Vector3(-4.0, -14.0, 6.0)
## Амплитуда и скорость покачивания при ходьбе (метры, Гц).
@export var walk_bob := 0.012
@export var walk_bob_speed := 7.5
## Дыхание: всегда, даже на месте.
@export var breath_bob := 0.0035
@export var breath_speed := 1.6
## Пределы «отставания» при повороте камеры (градусы) и скорость отклика.
@export var look_sway_deg := 5.0
@export var look_sway_pitch_deg := 4.0
@export var look_sway_response := 14.0

# ---------------------------------------------------------------------------
# Плескание жидкости в ведре (узел SloshPivot модели, см. HeldItemModels)
# ---------------------------------------------------------------------------
## Имя узла жидкости и его группа: есть только у вёдер (вода/сусло).
const SLOSH_NODE_NAME := "SloshPivot"
const SLOSH_GROUP := "held_slosh"
const CARRIED_VISUAL := "CarriedVisual"
## Больше 14° поверхность не наклоняем: вода выплеснулась бы через край.
const SLOSH_MAX_TILT_DEG := 14.0
## Пружина к горизонту и затухание. Недодемпфировано (ζ ≈ 0.28) — чтобы после
## толчка вода делала одно-два колыхания, как настоящая.
const SLOSH_STIFFNESS := 55.0
const SLOSH_DAMPING := 4.2
## Пересчёт разницы скоростей игрока (м/с) в момент силы (рад/с). Полный
## разгон с места до 4.8 м/с даёт наклон около 7°, как у настоящего ведра.
const SLOSH_KICK_GAIN := 0.40
## Один кадр не может дать больше 6 м/с разницы (это уже удар), иначе вода
## улетает на предел при первом же телепорте/спавне.
const SLOSH_KICK_LIMIT := 6.0
## Доля вертикальной разницы скоростей, которая встряхивает поверхность.
const SLOSH_JUMP_GAIN := 0.6
## Плечо до ведра для центробежного эффекта при повороте камеры (метр) и
## пересчёт его в момент силы.
const SLOSH_LOOK_RADIUS := 0.5
const SLOSH_CAMERA_GAIN := 0.75
## Центробежное «ускорение» камеры тоже режем — резкий разворот не выплёскивает.
const SLOSH_ACCEL_LIMIT := 14.0
## Боковое колыхание от шагов (градусы на полной скорости) и мелкая рябь на месте.
const SLOSH_WALK_DEG := 3.0
const SLOSH_RIPPLE_DEG := 0.5
const SLOSH_RIPPLE_SPEED := 2.1

var _base_position := Vector3.ZERO
var _base_rotation := Vector3.ZERO

var _time := 0.0
var _walk_phase := 0.0
var _walk_amount := 0.0
var _yaw_sway := 0.0
var _pitch_sway := 0.0
var _prev_yaw := 0.0
var _prev_pitch := 0.0
var _has_prev_rotation := false
## Угловые скорости камеры (рад/с) — нужны плесканию, считаются в _update_look_sway.
var _look_yaw_speed := 0.0
var _look_pitch_speed := 0.0

## Состояние жидкости: наклон поверхности (x, z в радианах) и его скорость.
var _slosh_angle := Vector2.ZERO
var _slosh_velocity := Vector2.ZERO
var _slosh_node: Node3D
var _prev_player_velocity := Vector3.ZERO
var _has_prev_player_velocity := false

var _camera: Camera3D
var _player: Node3D


func _ready() -> void:
	_base_position = position
	_base_rotation = hold_rotation_deg * (PI / 180.0)
	rotation = _base_rotation


func _process(delta: float) -> void:
	_time += delta
	_update_look_sway(delta)

	var speed := _player_speed()
	var moving := speed > 0.4
	if moving:
		_walk_phase += delta * walk_bob_speed * clampf(speed / WALK_REFERENCE_SPEED, 0.5, 1.6)
	_walk_amount = lerpf(_walk_amount, 1.0 if moving else 0.0, clampf(delta * 6.0, 0.0, 1.0))

	var bob_x := sin(_walk_phase) * walk_bob * _walk_amount
	var bob_y := -absf(cos(_walk_phase)) * walk_bob * 0.6 * _walk_amount
	var breath_y := sin(_time * breath_speed) * breath_bob
	var breath_x := sin(_time * breath_speed * 0.55 + 0.9) * breath_bob * 0.8

	position = _base_position + Vector3(bob_x + breath_x, bob_y + breath_y, 0.0)
	rotation = _base_rotation + Vector3(_pitch_sway, _yaw_sway, -_yaw_sway * 0.6)

	_update_slosh(delta)


## Мягкое отставание предмета от резкого поворота головы.
func _update_look_sway(delta: float) -> void:
	var camera := _camera_ref()
	if camera == null:
		return
	var euler := camera.global_rotation
	if not _has_prev_rotation:
		_prev_yaw = euler.y
		_prev_pitch = euler.x
		_has_prev_rotation = true
		return

	var delta_yaw := wrapf(euler.y - _prev_yaw, -PI, PI)
	var delta_pitch := wrapf(euler.x - _prev_pitch, -PI, PI)
	_prev_yaw = euler.y
	_prev_pitch = euler.x

	var safe_delta := maxf(delta, 0.0001)
	_look_yaw_speed = delta_yaw / safe_delta
	_look_pitch_speed = delta_pitch / safe_delta

	var yaw_limit := deg_to_rad(look_sway_deg)
	var pitch_limit := deg_to_rad(look_sway_pitch_deg)
	var target_yaw := clampf(-delta_yaw * 10.0, -yaw_limit, yaw_limit)
	var target_pitch := clampf(-delta_pitch * 10.0, -pitch_limit, pitch_limit)
	var weight := clampf(delta * look_sway_response, 0.0, 1.0)
	_yaw_sway = lerpf(_yaw_sway, target_yaw, weight)
	_pitch_sway = lerpf(_pitch_sway, target_pitch, weight)


func _camera_ref() -> Camera3D:
	if _camera == null and get_parent() is Camera3D:
		_camera = get_parent() as Camera3D
	return _camera


func _player_ref() -> Node3D:
	if _player != null and is_instance_valid(_player):
		return _player
	_player = get_tree().get_first_node_in_group(PLAYER_GROUP) as Node3D
	return _player


## Горизонтальная скорость игрока: по ней решается, покачивать предмет или нет.
func _player_speed() -> float:
	var player := _player_ref()
	if player is CharacterBody3D:
		var velocity := (player as CharacterBody3D).velocity
		return Vector2(velocity.x, velocity.z).length()
	return 0.0


# ---------------------------------------------------------------------------
# Плескание жидкости (только у вёдер: у них в модели есть SloshPivot)
# ---------------------------------------------------------------------------

## Пружинно-демпфированная поверхность воды: толчки от ходьбы, разгона,
## остановки, прыжков и поворота камеры наклоняют её по X/Z, а пружина
## возвращает в горизонт. Ведро физикой не является, поэтому вся «вода» —
## это два числа угла и их скорости, никаких коллизий.
func _update_slosh(delta: float) -> void:
	var pivot := _slosh_pivot()
	# Скорость игрока читаем всегда: иначе при взятии ведра на ходу накопился
	# бы ложный толчок «с места в карьер».
	var kick := _slosh_kick(delta)
	if pivot == null:
		return

	# Кадр после фриза/загрузки бывает огромным — интегрируем малым шагом,
	# иначе пружина вылетает за предел в один кадр.
	var step := clampf(delta, 0.0, 1.0 / 30.0)
	_slosh_velocity += kick
	_slosh_velocity += _slosh_force() * step
	_slosh_velocity += (-SLOSH_STIFFNESS * _slosh_angle - SLOSH_DAMPING * _slosh_velocity) * step
	_slosh_angle += _slosh_velocity * step

	var limit := deg_to_rad(SLOSH_MAX_TILT_DEG)
	_slosh_angle = _slosh_angle.clamp(Vector2(-limit, -limit), Vector2(limit, limit))
	pivot.rotation = Vector3(_slosh_angle.x, 0.0, _slosh_angle.y)


## Импульс от разницы скоростей за кадр (рад/с): разгон, остановка, прыжок,
## посадка. Пропорционален Δv, а не ускорению: резкое торможение плескает
## ровно так же сильно, как резкий разгон, и не зависит от частоты кадров.
func _slosh_kick(delta: float) -> Vector2:
	var player := _player_ref()
	if not (player is CharacterBody3D) or delta <= 0.0001:
		return Vector2.ZERO
	var velocity := (player as CharacterBody3D).velocity
	if not _has_prev_player_velocity:
		_prev_player_velocity = velocity
		_has_prev_player_velocity = true
		return Vector2.ZERO
	var delta_velocity := (velocity - _prev_player_velocity).limit_length(SLOSH_KICK_LIMIT)
	_prev_player_velocity = velocity

	# Ведро висит в системе камеры, поэтому и Δv переводим в её оси.
	var local := delta_velocity
	var camera := _camera_ref()
	if camera != null:
		local = camera.global_basis.inverse() * delta_velocity

	# Разгон вперёд (—Z камеры) валит воду назад (+Z), боковой — на другой борт.
	var kick := Vector2(local.z, -local.x) * SLOSH_KICK_GAIN
	# Прыжок/посадка встряхивает поверхность в двух осях по-разному.
	kick += Vector2(local.y, -local.y * 0.7) * SLOSH_KICK_GAIN * SLOSH_JUMP_GAIN
	return kick


## Постоянные моменты, раскачивающие поверхность (рад/с²): поворот камеры,
## шаги и мелкая рябь. Импульсы разгона/торможения считает _slosh_kick.
func _slosh_force() -> Vector2:
	var force := Vector2.ZERO

	# Поворот камеры: ведро висит перед ней, поэтому на развороте возникает
	# центробежное ускорение, которое «наливает» воду на внешний борт.
	var yaw_speed := _look_yaw_speed
	var pitch_speed := _look_pitch_speed
	var centrifugal := Vector3(-yaw_speed * absf(yaw_speed) * SLOSH_LOOK_RADIUS, 0.0,
		-pitch_speed * absf(pitch_speed) * SLOSH_LOOK_RADIUS * 0.6
	).limit_length(SLOSH_ACCEL_LIMIT)
	force += Vector2(centrifugal.z, -centrifugal.x) * SLOSH_CAMERA_GAIN

	# Шаги: вода отстаёт от ведра в такт покачиванию рук.
	force.y += sin(_walk_phase) * _walk_amount * deg_to_rad(SLOSH_WALK_DEG) * SLOSH_STIFFNESS
	# Мелкая рябь: даже стоя поверхность не бывает идеально плоской.
	var ripple := deg_to_rad(SLOSH_RIPPLE_DEG) * SLOSH_STIFFNESS
	force.x += sin(_time * SLOSH_RIPPLE_SPEED) * ripple
	force.y += sin(_time * SLOSH_RIPPLE_SPEED * 0.77 + 1.7) * ripple
	return force


## Узел жидкости модели, которая сейчас в руках. Кэшируется: модель меняется
## редко, а искать её каждый кадр в дереве незачем.
func _slosh_pivot() -> Node3D:
	if _slosh_node != null and is_instance_valid(_slosh_node):
		return _slosh_node
	_slosh_node = null
	if not is_inside_tree():
		return null
	var player := _player_ref()
	if player == null:
		return null
	var visual := player.find_child(CARRIED_VISUAL, true, false)
	if visual == null:
		return null
	for node in get_tree().get_nodes_in_group(SLOSH_GROUP):
		if node is Node3D and visual.is_ancestor_of(node):
			_slosh_node = node as Node3D
			break
	if _slosh_node == null:
		_slosh_node = visual.find_child(SLOSH_NODE_NAME, true, false) as Node3D
	return _slosh_node
