extends AmbientNpc
## Ходячий горожанин центра Пскова: неторопливо ходит по маршруту туда-обратно,
## на остановках разворачивается и идёт обратно. На [E] отвечает как обычный
## AmbientNpc (реплики; у Walker02/05 — поручения помощи из core/city_help.gd).
## На время диалога AmbientNpc зовёт set_talking(true/false) — ходьба замирает.

@export var waypoints: Array[Vector3] = []
@export var speed := 1.0
@export var pause_seconds := 2.0

var _target := 1
var _dir := 1
var _pause := 0.0
var _talking := false


func _ready() -> void:
	super._ready()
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
	if _talking or waypoints.size() < 2:
		return
	if _pause > 0.0:
		_pause -= delta
		return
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
		return
	var move := to.normalized() * step
	position = pos + move
	_face(position + move)


func _face(point: Vector3) -> void:
	var d := point - position
	if d.length_squared() > 0.0001:
		rotation.y = atan2(d.x, d.z)
