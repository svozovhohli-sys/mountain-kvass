extends Node3D
## Ночной пул тёплых OmniLight3D для фонарей с эмиссивными плафонами (lamp/glow):
## сами плафоны видны и днём, а окружение реально освещают только ближайшие к
## игроку фонари (не больше pool_size) и только вечером/ночью. Тени выключены —
## мягкая заливка без теневых проходов. positions — в координатах родителя,
## родитель (City/Hutor) стоит в нуле мира.

const DAY_START := 0.25
const DAY_END := 0.72
const DUSK_FADE := 0.05
const MIN_ENERGY := 0.01

var positions: Array[Vector3] = []
var pool_size := 4
var light_color := Color(1.0, 0.78, 0.45)
var light_energy := 2.0
var light_range := 12.0
## Дальше этого от игрока до ближайшего фонаря пул не зажигается (0 — без лимита).
var max_distance := 40.0

var _lights: Array[OmniLight3D] = []
var _player: Node3D
var _order: Array = []


## Ночная яркость 0..1 по тем же границам дня, что у ValleyLife.
static func night_factor(t: float) -> float:
	if t < DAY_START or t > DAY_END:
		return 1.0
	var dawn := smoothstep(DAY_START, DAY_START + DUSK_FADE, t)
	var dusk := 1.0 - smoothstep(DAY_END - DUSK_FADE, DAY_END, t)
	return 1.0 - minf(dawn, dusk)


func _process(_delta: float) -> void:
	var night := night_factor(clampf(float(WorldState.time_of_day), 0.0, 1.0))
	if night <= MIN_ENERGY or positions.is_empty():
		_set_lights_off()
		return
	var player := _get_player()
	if player == null:
		_set_lights_off()
		return
	_ensure_lights()
	var at := player.global_position
	_order.clear()
	for i in positions.size():
		_order.append([at.distance_squared_to(positions[i]), i])
	_order.sort_custom(func(a, b): return a[0] < b[0])
	for k in _lights.size():
		var light := _lights[k]
		var entry: Array = _order[k]
		var near: bool = max_distance <= 0.0 or entry[0] <= max_distance * max_distance
		light.position = positions[int(entry[1])]
		light.light_energy = light_energy * night
		light.visible = near


func _ensure_lights() -> void:
	var want := mini(pool_size, positions.size())
	while _lights.size() > want:
		var extra: OmniLight3D = _lights.pop_back()
		extra.queue_free()
	while _lights.size() < want:
		var light := OmniLight3D.new()
		light.name = "LampLight%d" % _lights.size()
		light.light_color = light_color
		light.light_energy = 0.0
		light.omni_range = light_range
		light.light_specular = 0.15
		light.shadow_enabled = false
		light.visible = false
		add_child(light)
		_lights.append(light)


func _set_lights_off() -> void:
	for light in _lights:
		if light.visible:
			light.visible = false


func _get_player() -> Node3D:
	if _player != null and is_instance_valid(_player):
		return _player
	_player = get_tree().get_first_node_in_group("player") as Node3D
	return _player
