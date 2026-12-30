extends AmbientNpc
## Ходячий горожанин центра Пскова: неторопливо ходит по маршруту туда-обратно,
## на остановках разворачивается и идёт обратно. На [E] отвечает как обычный
## AmbientNpc (реплики; у Walker02/05 — поручения помощи из core/city_help.gd).
## На время диалога AmbientNpc зовёт set_talking(true/false) — ходьба замирает.
##
## Ноги — отдельные оси LegL/LegR внутри тела (Phase2Props.build_citizen_walker):
## в шаге они качаются в противофазе, корпус чуть подпрыгивает на каждом шаге.

@export var waypoints: Array[Vector3] = []
@export var speed := 1.0
@export var pause_seconds := 2.0

## Пара шагов в секунду при скорости 1.0 м/с (одна пара = полный цикл качелей).
const STRIDE_HZ := 0.85
## Амплитуда качелей ноги в бедре, рад (~29°).
const LEG_SWING_RAD := 0.5
## Подъём корпуса на шаге, м.
const STEP_BOB := 0.022
## Скорость набора/сброса размаха качелей (1/с).
const WALK_BLEND_RATE := 8.0

var _target := 1
var _dir := 1
var _pause := 0.0
var _talking := false
var _body: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _stride_phase := 0.0
var _walk_blend := 0.0


func _ready() -> void:
	super._ready()
	_body = get_node_or_null("Body") as Node3D
	if _body != null:
		_leg_l = _body.get_node_or_null("LegL") as Node3D
		_leg_r = _body.get_node_or_null("LegR") as Node3D
	var moving := waypoints.size() >= 2
	set_process(moving)
	if moving:
		position = waypoints[0]
		_face(waypoints[1])
		_target = 1
		_dir = 1


func set_talking(talking: bool) -> void:
	_talking = talking


func _process(delta: float) -> void:
	var moving := false
	if not _talking and waypoints.size() >= 2:
		if _pause > 0.0:
			_pause -= delta
		else:
			var target: Vector3 = waypoints[_target]
			var pos := position
			var to := Vector3(target.x - pos.x, 0.0, target.z - pos.z)
			var step := speed * delta
			if to.length() <= step:
				position = Vector3(target.x, pos.y, target.z)
				_pause = pause_seconds
				if _target + _dir >= waypoints.size() or _target + _dir < 0:
					_dir = -_dir
				_target += _dir
				_face(waypoints[_target])
			else:
				var move := to.normalized() * step
				position = pos + move
				_face(position + move)
				moving = true
	_animate_walk(delta, moving)


## Шаг: ноги в противофазе, корпус приподнимается на середине шага; на
## остановке и в разговоре ноги плавно выравниваются в ноль.
func _animate_walk(delta: float, moving: bool) -> void:
	_walk_blend = move_toward(_walk_blend, 1.0 if moving else 0.0, delta * WALK_BLEND_RATE)
	if _leg_l == null or _leg_r == null:
		return
	if _walk_blend <= 0.001:
		if _stride_phase != 0.0:
			_stride_phase = 0.0
			_leg_l.rotation.x = 0.0
			_leg_r.rotation.x = 0.0
			if _body != null:
				_body.position.y = 0.0
		return
	_stride_phase = fmod(_stride_phase + delta * STRIDE_HZ * TAU * maxf(speed, 0.4), TAU)
	var swing := sin(_stride_phase) * LEG_SWING_RAD * _walk_blend
	_leg_l.rotation.x = swing
	_leg_r.rotation.x = -swing
	if _body != null:
		_body.position.y = absf(sin(_stride_phase)) * STEP_BOB * _walk_blend


func _face(point: Vector3) -> void:
	var d := point - position
	if d.length_squared() > 0.0001:
		rotation.y = atan2(d.x, d.z)
