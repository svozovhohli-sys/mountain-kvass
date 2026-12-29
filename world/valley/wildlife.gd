extends Node3D
## Живность долины: куры во дворе, зайцы на лугу, бабочки над цветами,
## стрекозы над ручьём и кот на веранде.
##
## Узел самостоятельный, как ValleyLife: valley.gd создаёт его и отдаёт
## builder (высота рельефа) и player (кого пугаться). Коллизий нет — живность не
## мешает ходить и не перехватывает луч [E].
##
## Бюджет draw calls (HD 8670M): по MultiMesh на кур, зайцев и крылья плюс кот
## из трёх мешей (тело, голова, хвост) — всего 6. Тени не отбрасываются.

const SEED := 70417

# --- Куры ---
const CHICKEN_COUNT := 6
## Свободный пятачок двора: восточнее тропы на дорогу, южнее пикапа.
const CHICKEN_AREA := Rect2(1.8, 12.4, 4.6, 5.6)
const CHICKEN_WALK_SPEED := 0.45
const CHICKEN_RUN_SPEED := 2.2
const CHICKEN_SCARE_RADIUS := 2.0
## Оперение: белое, рыжее, палевое (множитель цвета вершин).
const CHICKEN_TINTS: Array[Color] = [
	Color(1.0, 1.0, 1.0), Color(0.82, 0.52, 0.30), Color(0.95, 0.80, 0.55),
]

# --- Зайцы ---
const RABBIT_HOMES: Array[Vector2] = [
	Vector2(-17.0, 12.0), Vector2(-11.0, 27.0), Vector2(12.0, 31.0), Vector2(-21.0, -9.0),
]
const RABBIT_SCARE_RADIUS := 7.0
const RABBIT_ROAM := 4.0
## Дальше этого от норки заяц не убегает.
const RABBIT_LEASH := 11.0
const RABBIT_HOP_TIME := 0.38

# --- Насекомые ---
const BUTTERFLY_HOMES: Array[Vector2] = [
	Vector2(-4.2, 8.4), Vector2(3.6, 7.8), Vector2(6.6, 6.2), Vector2(-6.6, 7.0),
	Vector2(-8.6, 5.6), Vector2(-8.4, -5.8), Vector2(-10.6, 5.8), Vector2(1.2, 19.6),
	Vector2(4.4, 27.0), Vector2(1.8, -14.6),
]
const BUTTERFLY_COLORS: Array[Color] = [
	Color(1.0, 0.62, 0.12), Color(1.0, 0.92, 0.35), Color(0.96, 0.97, 1.0),
	Color(0.45, 0.62, 1.0), Color(0.95, 0.40, 0.25),
]
const DRAGONFLY_HOMES: Array[Vector2] = [
	Vector2(-6.0, -20.0), Vector2(2.5, -19.4), Vector2(8.0, -20.6),
]
const DRAGONFLY_COLOR := Color(0.25, 0.85, 0.80)

# --- Кот ---
## Настил веранды дома героя, между креслом и проходом.
const CAT_POSITION := Vector3(-1.7, 0.05, 5.95)

## Границы суток, когда куры и насекомые бодрствуют.
const WAKE_TIME := 0.23
const SLEEP_TIME := 0.77

var builder: Node
var player: Node3D

var _rng := RandomNumberGenerator.new()
var _clock := 0.0
var _chickens: Array[Dictionary] = []
var _rabbits: Array[Dictionary] = []
var _chicken_mm: MultiMesh
var _rabbit_mm: MultiMesh
var _wing_mm: MultiMesh
var _cat_head: MeshInstance3D
var _cat_tail: MeshInstance3D
var _sphere_cache := {}


func _ready() -> void:
	_rng.seed = SEED
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	_build_chickens(material)
	_build_rabbits(material)
	_build_insects()
	_build_cat(material)
	_process(0.0)


func _process(delta: float) -> void:
	_clock += delta
	var time := WorldState.time_of_day
	var awake := time > WAKE_TIME and time < SLEEP_TIME
	_update_chickens(delta, awake)
	_update_rabbits(delta)
	_update_insects(awake)
	_update_cat()


# ---------------------------------------------------------------------------
# Куры
# ---------------------------------------------------------------------------

func _build_chickens(material: Material) -> void:
	var white := Color(0.94, 0.91, 0.84)
	var orange := Color(0.93, 0.62, 0.15)
	var red := Color(0.82, 0.14, 0.12)
	var dark := Color(0.10, 0.08, 0.07)
	var tool := _begin()
	# Корпус: яйцевидное тело и округлая грудь.
	_blob(tool, Vector3(0.0, 0.235, -0.015), Vector3(0.115, 0.118, 0.16), white, Basis.IDENTITY, 18, 9)
	_blob(tool, Vector3(0.0, 0.25, 0.065), Vector3(0.095, 0.105, 0.10), white, Basis.IDENTITY, 16, 8)
	# Шея и голова.
	_blob(tool, Vector3(0.0, 0.322, 0.085), Vector3(0.055, 0.085, 0.058), white, Basis(Vector3.RIGHT, 0.18), 16, 8)
	var head := Vector3(0.0, 0.392, 0.118)
	_blob(tool, head, Vector3(0.06, 0.06, 0.062), white, Basis.IDENTITY, 18, 9)
	# Гребень: пять долей от затылка ко лбу, вросших в череп.
	for lobe: Array in [
		[Vector3(0.0, 0.044, -0.043), Vector3(0.010, 0.024, 0.018)],
		[Vector3(0.0, 0.060, -0.018), Vector3(0.013, 0.032, 0.020)],
		[Vector3(0.0, 0.065, 0.007), Vector3(0.014, 0.034, 0.021)],
		[Vector3(0.0, 0.058, 0.031), Vector3(0.012, 0.030, 0.019)],
		[Vector3(0.0, 0.040, 0.051), Vector3(0.010, 0.022, 0.016)],
	]:
		var comb_at: Vector3 = lobe[0]
		var comb_r: Vector3 = lobe[1]
		_blob(tool, head + comb_at, comb_r, red, Basis.IDENTITY, 10, 5)
	# Клюв (конус, приплюснутый сверху) и серёжки под ним.
	_cone(tool, head + Vector3(0.0, -0.012, 0.052), 0.055, 0.024, 0.003, orange,
		Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.0, 1.0, 0.72)), 10)
	for side in [-1.0, 1.0]:
		_blob(tool, Vector3(0.014 * side, 0.330, 0.156), Vector3(0.011, 0.030, 0.013), red, Basis.IDENTITY, 10, 5)
	for side in [-1.0, 1.0]:
		_blob(tool, head + Vector3(0.044 * side, 0.014, 0.030), Vector3(0.0125, 0.0125, 0.0125), dark, Basis.IDENTITY, 10, 5)
	# Крылья вдоль боков с маховыми перьями у заднего края.
	for side in [-1.0, 1.0]:
		_blob(tool, Vector3(0.098 * side, 0.255, -0.01), Vector3(0.030, 0.072, 0.118), white.darkened(0.08),
			Basis.from_euler(Vector3(-0.32, 0.0, -side * 0.10)), 14, 7)
		for feather: Array in [
			[Vector3(0.092, 0.19, -0.115), Vector3(0.018, 0.055, 0.024), -2.35, 0.14],
			[Vector3(0.099, 0.21, -0.085), Vector3(0.018, 0.050, 0.026), -2.15, 0.11],
			[Vector3(0.104, 0.23, -0.055), Vector3(0.018, 0.045, 0.028), -1.95, 0.09],
		]:
			var f_at: Vector3 = feather[0]
			var f_r: Vector3 = feather[1]
			f_at.x *= side
			_blob(tool, f_at, f_r, white.darkened(float(feather[3])),
				Basis.from_euler(Vector3(float(feather[2]), 0.0, -side * 0.08)), 10, 5)
	# Хвост-веер: пять перьев из крестца вверх и назад.
	var tail_base := Vector3(0.0, 0.295, -0.13)
	for feather: Array in [
		[0.0, -0.55, 0.0, 0.088, 0.026, 0.032, 0.06],
		[0.028, -0.62, 0.30, 0.082, 0.024, 0.030, 0.10],
		[0.052, -0.72, 0.55, 0.072, 0.022, 0.028, 0.14],
	]:
		var sides: Array = [-1.0, 1.0] if float(feather[0]) > 0.0 else [0.0]
		for side: float in sides:
			var t_basis := Basis.from_euler(Vector3(float(feather[1]), 0.0, -side * float(feather[2])))
			var t_base := tail_base + Vector3(float(feather[0]) * side, 0.0, 0.0)
			var half: float = feather[3]
			var t_at := t_base + t_basis * Vector3(0.0, half * 0.85, 0.0)
			_blob(tool, t_at, Vector3(float(feather[4]), half, float(feather[5])),
				white.darkened(float(feather[6])), t_basis, 12, 6)
	# Лапы: перо на бедре, цевка, три пальца вперёд и один назад.
	for side in [-1.0, 1.0]:
		var x: float = 0.047 * float(side)
		_blob(tool, Vector3(x, 0.148, 0.0), Vector3(0.038, 0.05, 0.05), white, Basis.IDENTITY, 12, 6)
		_blob(tool, Vector3(x, 0.085, 0.005), Vector3(0.011, 0.072, 0.011), orange, Basis.IDENTITY, 10, 5)
		_blob(tool, Vector3(x, 0.032, 0.004), Vector3(0.013, 0.013, 0.014), orange, Basis.IDENTITY, 10, 5)
		_blob(tool, Vector3(x, 0.012, 0.045), Vector3(0.012, 0.012, 0.045), orange, Basis.IDENTITY, 10, 5)
		for splay in [-1.0, 1.0]:
			_blob(tool, Vector3(x + 0.018 * splay, 0.011, 0.036), Vector3(0.010, 0.011, 0.038), orange,
				Basis(Vector3.UP, 0.5 * splay), 8, 4)
		_blob(tool, Vector3(x, 0.012, -0.012), Vector3(0.009, 0.011, 0.024), orange, Basis.IDENTITY, 8, 4)
	_chicken_mm = _multimesh("Chickens", _commit(tool, material), CHICKEN_COUNT)

	for i in CHICKEN_COUNT:
		var spot := _chicken_spot()
		_chickens.append({
			"pos": spot, "target": spot, "yaw": _rng.randf() * TAU,
			"wait": _rng.randf_range(0.0, 3.0), "peck": true, "fleeing": false,
			# Первая птица — петух: крупнее и ярче.
			"scale": 1.25 if i == 0 else _rng.randf_range(0.9, 1.05),
		})
		_chicken_mm.set_instance_color(i,
			Color(0.75, 0.32, 0.16) if i == 0 else CHICKEN_TINTS[i % CHICKEN_TINTS.size()])


func _chicken_spot() -> Vector2:
	return Vector2(
		_rng.randf_range(CHICKEN_AREA.position.x, CHICKEN_AREA.end.x),
		_rng.randf_range(CHICKEN_AREA.position.y, CHICKEN_AREA.end.y))


func _update_chickens(delta: float, awake: bool) -> void:
	for i in _chickens.size():
		var hen: Dictionary = _chickens[i]
		var pos: Vector2 = hen.pos
		var target: Vector2 = hen.target
		var threat := _player_offset(pos)
		if threat.length() < CHICKEN_SCARE_RADIUS:
			var away := pos - threat.normalized() * 1.8
			target = away.clamp(CHICKEN_AREA.position, CHICKEN_AREA.end)
			# Зажали в углу — прорываемся в другое место загона.
			if target.distance_to(pos) < 0.4:
				target = hen.target if hen.fleeing else _chicken_spot()
			hen.fleeing = true
		var speed: float = CHICKEN_RUN_SPEED if hen.fleeing else CHICKEN_WALK_SPEED
		var moving: bool = pos.distance_to(target) > 0.05 and (awake or hen.fleeing)
		if moving:
			var step := target - pos
			hen.yaw = lerp_angle(hen.yaw, atan2(step.x, step.y), minf(delta * 12.0, 1.0))
			pos = pos.move_toward(target, speed * delta)
		else:
			hen.fleeing = false
			hen.wait -= delta
			if awake and hen.wait <= 0.0:
				target = _chicken_spot()
				hen.wait = _rng.randf_range(1.5, 5.0)
				hen.peck = _rng.randf() < 0.7
		hen.pos = pos
		hen.target = target

		var lift := 0.0
		var pitch := 0.0
		if moving:
			lift = absf(sin(_clock * speed * 14.0 + i)) * 0.025
		elif not awake:
			lift = -0.09    # спит, поджав лапы
		elif hen.peck:
			pitch = maxf(sin(_clock * 7.0 + i * 1.7), 0.0) * 0.75
		_chicken_mm.set_instance_transform(i,
			_pose(pos, hen.yaw, pitch, lift, hen.scale))


# ---------------------------------------------------------------------------
# Зайцы
# ---------------------------------------------------------------------------

func _build_rabbits(material: Material) -> void:
	var fur := Color(0.60, 0.50, 0.40)
	var cream := Color(0.93, 0.89, 0.82)
	var dark := Color(0.08, 0.06, 0.05)
	var inner := Color(0.86, 0.68, 0.60)
	var tool := _begin()
	# Округлое тело, грудь и кремовое пятно на ней.
	_blob(tool, Vector3(0.0, 0.165, -0.035), Vector3(0.112, 0.135, 0.185), fur, Basis.IDENTITY, 18, 9)
	_blob(tool, Vector3(0.0, 0.185, 0.075), Vector3(0.092, 0.105, 0.09), fur.lightened(0.05), Basis.IDENTITY, 16, 8)
	_blob(tool, Vector3(0.0, 0.175, 0.118), Vector3(0.058, 0.078, 0.058), cream, Basis.IDENTITY, 14, 7)
	# Голова, щёки, глаза, нос.
	var head := Vector3(0.0, 0.30, 0.155)
	_blob(tool, head, Vector3(0.083, 0.08, 0.088), fur, Basis.IDENTITY, 18, 9)
	for side in [-1.0, 1.0]:
		_blob(tool, Vector3(0.04 * side, 0.282, 0.20), Vector3(0.048, 0.04, 0.045), fur.lightened(0.07), Basis.IDENTITY, 12, 6)
		_blob(tool, Vector3(0.061 * side, 0.322, 0.207), Vector3(0.016, 0.018, 0.014), dark, Basis.IDENTITY, 12, 6)
		# Уши: длинные, чуть разведены и завалены назад, внутри розовая впадинка.
		var ear := Basis.from_euler(Vector3(-0.20, 0.0, -side * 0.14))
		var ear_at := Vector3(0.036 * side, 0.365, 0.135) + ear * Vector3(0.0, 0.092, 0.0)
		_blob(tool, ear_at, Vector3(0.027, 0.098, 0.045), fur.lightened(0.1), ear, 14, 7)
		_blob(tool, ear_at + ear * Vector3(0.0, 0.012, 0.030), Vector3(0.016, 0.072, 0.026), inner, ear, 12, 6)
		# Задние лапы: округлое бедро и длинная ступня на земле.
		_blob(tool, Vector3(0.078 * side, 0.115, -0.075), Vector3(0.052, 0.10, 0.115), fur.darkened(0.06), Basis.IDENTITY, 14, 7)
		_blob(tool, Vector3(0.078 * side, 0.032, 0.0), Vector3(0.04, 0.032, 0.10), fur.darkened(0.10), Basis.IDENTITY, 14, 7)
		# Передние лапки, опираются в землю.
		_blob(tool, Vector3(0.048 * side, 0.085, 0.128), Vector3(0.028, 0.085, 0.034), fur.darkened(0.08),
			Basis(Vector3.RIGHT, -0.12), 12, 6)
	_blob(tool, Vector3(0.0, 0.298, 0.247), Vector3(0.013, 0.011, 0.010), fur.darkened(0.35), Basis.IDENTITY, 10, 5)
	# Хвост-помпон: пушистый комок из нескольких шариков.
	for puff: Array in [
		[Vector3(0.0, 0.21, -0.228), 0.060],
		[Vector3(0.028, 0.24, -0.224), 0.038],
		[Vector3(-0.030, 0.236, -0.226), 0.038],
		[Vector3(0.006, 0.168, -0.248), 0.036],
		[Vector3(0.030, 0.187, -0.246), 0.034],
		[Vector3(-0.028, 0.19, -0.246), 0.034],
	]:
		var puff_at: Vector3 = puff[0]
		var puff_r: float = puff[1]
		_blob(tool, puff_at, Vector3(puff_r, puff_r, puff_r), cream, Basis.IDENTITY, 12, 6)
	_rabbit_mm = _multimesh("Rabbits", _commit(tool, material), RABBIT_HOMES.size())

	for i in RABBIT_HOMES.size():
		var home := RABBIT_HOMES[i]
		_rabbits.append({
			"from": home, "to": home, "t": 1.0, "yaw": _rng.randf() * TAU,
			"wait": _rng.randf_range(0.5, 4.0),
		})
		_rabbit_mm.set_instance_color(i, Color.WHITE)


func _update_rabbits(delta: float) -> void:
	for i in _rabbits.size():
		var rabbit: Dictionary = _rabbits[i]
		var home := RABBIT_HOMES[i]
		rabbit.t = minf(rabbit.t + delta / RABBIT_HOP_TIME, 1.0)
		rabbit.wait -= delta
		if rabbit.t >= 1.0:
			var pos: Vector2 = rabbit.to
			var threat := _player_offset(pos)
			var scared := threat.length() < RABBIT_SCARE_RADIUS
			if scared or rabbit.wait <= 0.0:
				var next: Vector2
				if scared:
					next = pos - threat.normalized() * 1.5
					next = home + (next - home).limit_length(RABBIT_LEASH)
				else:
					next = home + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf() * RABBIT_ROAM
					next = pos + (next - pos).limit_length(0.8)
					rabbit.wait = _rng.randf_range(1.0, 5.0)
				if next.distance_to(pos) > 0.05:
					rabbit.from = pos
					rabbit.to = next
					rabbit.t = 0.0
					rabbit.yaw = atan2(next.x - pos.x, next.y - pos.y)
		var at: Vector2 = (rabbit.from as Vector2).lerp(rabbit.to, rabbit.t)
		var arc := sin(rabbit.t * PI)
		_rabbit_mm.set_instance_transform(i,
			_pose(at, rabbit.yaw, -arc * 0.25, arc * 0.22, 1.0))


# ---------------------------------------------------------------------------
# Бабочки и стрекозы: по два крыла-инстанса на насекомое
# ---------------------------------------------------------------------------

func _build_insects() -> void:
	var tool := _begin()
	tool.set_color(Color.WHITE)
	tool.set_normal(Vector3.UP)
	for point: Vector3 in [
		Vector3(0.0, 0.0, 0.02), Vector3(0.11, 0.0, 0.09), Vector3(0.09, 0.0, -0.01),
		Vector3(0.0, 0.0, 0.01), Vector3(0.09, 0.0, -0.01), Vector3(0.06, 0.0, -0.08),
	]:
		tool.add_vertex(point)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	var count := BUTTERFLY_HOMES.size() + DRAGONFLY_HOMES.size()
	_wing_mm = _multimesh("Insects", _commit(tool, material), count * 2)
	for i in count:
		var color := DRAGONFLY_COLOR
		if i < BUTTERFLY_HOMES.size():
			color = BUTTERFLY_COLORS[i % BUTTERFLY_COLORS.size()]
		_wing_mm.set_instance_color(i * 2, color)
		_wing_mm.set_instance_color(i * 2 + 1, color)


func _update_insects(awake: bool) -> void:
	var holder := get_node("Insects") as MultiMeshInstance3D
	holder.visible = awake
	if not awake:
		return
	var butterflies := BUTTERFLY_HOMES.size()
	for i in butterflies + DRAGONFLY_HOMES.size():
		var dragonfly := i >= butterflies
		var phase := i * 2.39
		var t := _clock * (1.6 if dragonfly else 0.55) + phase
		var home := DRAGONFLY_HOMES[i - butterflies] if dragonfly else BUTTERFLY_HOMES[i]
		var reach := Vector2(2.6, 0.7) if dragonfly else Vector2(1.3, 1.3)
		var offset := Vector2(sin(t * 0.7) * reach.x, sin(t * 1.13 + phase) * reach.y)
		var velocity := Vector2(cos(t * 0.7) * 0.7 * reach.x, cos(t * 1.13 + phase) * 1.13 * reach.y)
		var at := home + offset
		var height := 0.45 if dragonfly else 0.65 + sin(t * 2.3) * 0.25
		var origin := Vector3(at.x, maxf(_ground(at), 0.0) + height + sin(t * 9.0) * 0.03, at.y)
		var body := Transform3D(Basis(Vector3.UP, atan2(velocity.x, velocity.y)), origin)
		var flap := sin(_clock * (38.0 if dragonfly else 13.0) + phase) * (0.35 if dragonfly else 0.95)
		var shape := Basis.from_scale(Vector3(1.7, 1.0, 0.45) if dragonfly else Vector3.ONE)
		for side in 2:
			var mirror := 1.0 if side == 0 else -1.0
			var wing := Basis.from_scale(Vector3(mirror, 1.0, 1.0)) * Basis(Vector3.BACK, flap) * shape
			_wing_mm.set_instance_transform(i * 2 + side, body * Transform3D(wing, Vector3.ZERO))


# ---------------------------------------------------------------------------
# Кот
# ---------------------------------------------------------------------------

func _build_cat(material: Material) -> void:
	var fur := Color(0.86, 0.52, 0.22)
	var cream := Color(0.97, 0.90, 0.78)
	var stripe := fur.darkened(0.32)
	var dark := Color(0.10, 0.08, 0.06)
	var cat := Node3D.new()
	cat.name = "Cat"
	cat.position = CAT_POSITION
	add_child(cat)

	var tool := _begin()
	# Корпус сидящего кота: зад, грудь, нагрудник и три полоски на спине.
	_blob(tool, Vector3(0.0, 0.15, -0.045), Vector3(0.105, 0.15, 0.13), fur, Basis.IDENTITY, 20, 10)
	_blob(tool, Vector3(0.0, 0.20, 0.045), Vector3(0.078, 0.108, 0.078), fur, Basis.IDENTITY, 18, 9)
	_blob(tool, Vector3(0.0, 0.175, 0.088), Vector3(0.055, 0.092, 0.042), cream, Basis.IDENTITY, 14, 7)
	# Полоски-кольца по телу: чуть крупнее корпуса в разрезе, тонкие по оси Z.
	for band: Array in [
		[Vector3(0.0, 0.15, -0.115), Vector3(0.0925, 0.132, 0.017)],
		[Vector3(0.0, 0.15, -0.05), Vector3(0.1097, 0.1567, 0.018)],
		[Vector3(0.0, 0.15, 0.02), Vector3(0.0905, 0.129, 0.016)],
	]:
		var band_at: Vector3 = band[0]
		var band_r: Vector3 = band[1]
		_blob(tool, band_at, band_r, stripe, Basis.IDENTITY, 18, 9)
	# Бёдра, передние лапы с пальцами и задние ступни.
	for side in [-1.0, 1.0]:
		var x: float = 0.044 * float(side)
		_blob(tool, Vector3(0.076 * side, 0.075, -0.025), Vector3(0.048, 0.072, 0.08), fur, Basis.IDENTITY, 14, 7)
		_blob(tool, Vector3(x, 0.10, 0.083), Vector3(0.029, 0.095, 0.032), fur, Basis.IDENTITY, 12, 6)
		_blob(tool, Vector3(x + 0.003 * side, 0.028, 0.098), Vector3(0.036, 0.028, 0.052), fur.lightened(0.05), Basis.IDENTITY, 12, 6)
		for toe in [-1.0, 1.0]:
			_blob(tool, Vector3(x + 0.003 * side + 0.013 * toe, 0.014, 0.138), Vector3(0.011, 0.012, 0.014), cream, Basis.IDENTITY, 8, 4)
		_blob(tool, Vector3(0.080 * side, 0.028, 0.022), Vector3(0.035, 0.028, 0.058), fur.lightened(0.03), Basis.IDENTITY, 12, 6)
	_part(cat, _commit(tool, material))

	tool = _begin()
	# Голова: череп, щёки, кремовая мордочка, нос, глаза с зрачками, полоски на лбу.
	_blob(tool, Vector3.ZERO, Vector3(0.10, 0.09, 0.09), fur, Basis.IDENTITY, 20, 10)
	for side in [-1.0, 1.0]:
		_blob(tool, Vector3(0.055 * side, -0.028, 0.022), Vector3(0.048, 0.044, 0.05), fur, Basis.IDENTITY, 14, 7)
		_blob(tool, Vector3(0.023 * side, -0.030, 0.078), Vector3(0.03, 0.025, 0.028), cream, Basis.IDENTITY, 12, 6)
		_blob(tool, Vector3(0.041 * side, 0.014, 0.078), Vector3(0.020, 0.018, 0.014), Color(0.35, 0.60, 0.20), Basis.IDENTITY, 12, 6)
		_blob(tool, Vector3(0.041 * side, 0.014, 0.088), Vector3(0.006, 0.015, 0.006), dark, Basis.IDENTITY, 10, 5)
		_blob(tool, Vector3(0.026 * side, 0.066, 0.015), Vector3(0.010, 0.022, 0.030), stripe,
			Basis.from_euler(Vector3(0.0, 0.0, -side * 0.22)), 10, 5)
		# Уши: конус, приплюснутый спереди-сзади, внутри меньший конус.
		var ear := Basis(Vector3.BACK, -side * 0.30) * Basis.from_scale(Vector3(1.0, 1.0, 0.62))
		var ear_base := Vector3(0.06 * side, 0.038, -0.005)
		_cone(tool, ear_base, 0.085, 0.038, 0.006, fur, ear, 12)
		_cone(tool, ear_base + Vector3(0.0, 0.008, 0.014), 0.060, 0.022, 0.004, Color(0.95, 0.78, 0.70), ear, 10)
		# Усы: три тонких луча от подушечки щеки в стороны.
		for k in 3:
			var whisker_end := Vector3(0.115 * side, -0.012 - 0.020 * k, 0.070 - 0.008 * k)
			_tube(tool, [Vector3(0.045 * side, -0.028, 0.086), whisker_end], [0.0022, 0.0009], [cream, cream], 5, false, true)
	_blob(tool, Vector3(0.0, -0.052, 0.062), Vector3(0.026, 0.018, 0.026), cream, Basis.IDENTITY, 10, 5)
	_blob(tool, Vector3(0.0, -0.012, 0.105), Vector3(0.015, 0.011, 0.012), Color(0.80, 0.40, 0.40), Basis.IDENTITY, 10, 5)
	_blob(tool, Vector3(0.0, 0.068, 0.015), Vector3(0.011, 0.024, 0.032), stripe, Basis.IDENTITY, 10, 5)
	_cat_head = _part(cat, _commit(tool, material))
	_cat_head.position = Vector3(0.0, 0.325, 0.085)

	# Хвост-труба: изогнут вверх, с тёмными кольцами и тёмным кончиком.
	tool = _begin()
	_tube(tool,
		[Vector3(0.0, 0.025, 0.04), Vector3(0.0, 0.0, -0.02), Vector3(0.0, 0.0, -0.08),
		Vector3(0.0, 0.02, -0.135), Vector3(0.0, 0.06, -0.175), Vector3(0.0, 0.11, -0.20),
		Vector3(0.0, 0.16, -0.205), Vector3(0.0, 0.205, -0.19), Vector3(0.0, 0.24, -0.165),
		Vector3(0.0, 0.255, -0.145), Vector3(0.0, 0.259, -0.132)],
		[0.034, 0.033, 0.031, 0.029, 0.028, 0.027, 0.026, 0.024, 0.021, 0.016, 0.006],
		[fur, stripe, fur, fur, stripe, fur, stripe, fur, stripe, fur.darkened(0.30), fur.darkened(0.45)], 14)
	_cat_tail = _part(cat, _commit(tool, material))
	_cat_tail.position = Vector3(0.0, 0.055, -0.155)


## Хвост лениво ходит из стороны в сторону, голова следит за подошедшим игроком.
func _update_cat() -> void:
	_cat_tail.rotation = Vector3(0.12, sin(_clock * 1.4) * 0.7, 0.0)
	var yaw := 0.0
	var offset := _player_offset(Vector2(CAT_POSITION.x, CAT_POSITION.z))
	if offset.length() < 5.0:
		yaw = clampf(atan2(offset.x, offset.y), -1.3, 1.3)
	_cat_head.rotation.y = lerp_angle(_cat_head.rotation.y, yaw, 0.08)


# ---------------------------------------------------------------------------
# Общее
# ---------------------------------------------------------------------------

## Вектор от точки до игрока по земле; без игрока — «бесконечно далеко».
func _player_offset(from: Vector2) -> Vector2:
	if not is_instance_valid(player):
		return Vector2(1000.0, 0.0)
	var at := player.global_position
	return Vector2(at.x, at.z) - from


func _ground(point: Vector2) -> float:
	if builder != null and builder.has_method("terrain_height"):
		return float(builder.call("terrain_height", point.x, point.y))
	return 0.0


func _pose(at: Vector2, yaw: float, pitch: float, lift: float, size: float) -> Transform3D:
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	return Transform3D(basis.scaled(Vector3.ONE * size), Vector3(at.x, _ground(at) + lift, at.y))


func _begin() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


## Гладкий эллипсоид одного цвета: базовый кирпич всех зверей.
## basis задаёт наклон/скручивание, radial/rings — плотность сетки.
## Сетка ужата: зверь в 0.3–0.6 м с 2–3 м не показывает лишних колец, а без
## них куры, зайцы и кот дешевеют почти втрое (glTF-стиль мягких нормалей цел).
func _blob(tool: SurfaceTool, center: Vector3, radius: Vector3, color: Color,
		basis: Basis = Basis.IDENTITY, radial: int = 14, rings: int = 7) -> void:
	radial = maxi(6, int(round(float(radial) * 0.6)))
	rings = maxi(3, int(round(float(rings) * 0.6)))
	var arrays := _sphere_arrays(radial, rings)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		tool.set_color(color)
		tool.set_normal((basis * (normals[index] / radius).normalized()).normalized())
		tool.add_vertex(center + basis * (vertices[index] * radius))


func _sphere_arrays(radial: int, rings: int) -> Array:
	var key := radial * 100 + rings
	if not _sphere_cache.has(key):
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = radial
		sphere.rings = rings
		_sphere_cache[key] = sphere.get_mesh_arrays()
	return _sphere_cache[key]


## Усечённый конус/остриё: base — центр нижнего торца, ось — +Y basis.
func _cone(tool: SurfaceTool, base: Vector3, height: float, bot_r: float, top_r: float,
		color: Color, basis: Basis = Basis.IDENTITY, radial: int = 10) -> void:
	radial = maxi(5, int(round(float(radial) * 0.7)))
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top_r
	cylinder.bottom_radius = bot_r
	cylinder.height = height
	cylinder.radial_segments = radial
	cylinder.rings = 1
	var arrays := cylinder.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var normal_basis := basis.inverse().transposed()
	var lift := Vector3(0.0, height * 0.5, 0.0)
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		tool.set_color(color)
		tool.set_normal((normal_basis * normals[index]).normalized())
		tool.add_vertex(base + basis * (vertices[index] + lift))


## Труба по точкам пути: радиусы и цвета задаются по кольцам, торцы закрыты.
func _tube(tool: SurfaceTool, points: Array, radii: Array, colors: Array, sides: int,
		start_cap: bool = true, end_cap: bool = true) -> void:
	var count := points.size()
	var tangents: Array[Vector3] = []
	for i in count:
		var t: Vector3 = points[mini(i + 1, count - 1)] - points[maxi(i - 1, 0)]
		tangents.append(t.normalized())
	var up: Vector3 = Vector3.UP if absf(tangents[0].dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var frame: Vector3 = (up - tangents[0] * up.dot(tangents[0])).normalized()
	var rings: Array = []
	for i in count:
		if i > 0:
			var axis := tangents[i - 1].cross(tangents[i])
			if axis.length() > 1e-6:
				frame = frame.rotated(axis.normalized(), tangents[i - 1].angle_to(tangents[i]))
			frame = (frame - tangents[i] * frame.dot(tangents[i])).normalized()
		var side: Vector3 = tangents[i].cross(frame)
		var radius: float = radii[i]
		var ring: Array = []
		for s in sides + 1:
			var ang := TAU * float(s % sides) / float(sides)
			var dir: Vector3 = frame * cos(ang) + side * sin(ang)
			var at: Vector3 = points[i] + dir * radius
			ring.append([at, dir, colors[i]])
		rings.append(ring)
	for i in count - 1:
		for s in sides:
			var p00: Array = rings[i][s]
			var p01: Array = rings[i][s + 1]
			var p10: Array = rings[i + 1][s]
			var p11: Array = rings[i + 1][s + 1]
			_tri(tool, p00, p11, p10)
			_tri(tool, p00, p01, p11)
	if start_cap:
		var c: Vector3 = points[0]
		var n: Vector3 = -tangents[0]
		for s in sides:
			_tri(tool, [c, n, colors[0]], [rings[0][s + 1][0], n, colors[0]], [rings[0][s][0], n, colors[0]])
	if end_cap:
		var c: Vector3 = points[count - 1]
		var n: Vector3 = tangents[count - 1]
		for s in sides:
			_tri(tool, [c, n, colors[count - 1]], [rings[count - 1][s][0], n, colors[count - 1]],
				[rings[count - 1][s + 1][0], n, colors[count - 1]])


func _tri(tool: SurfaceTool, a: Array, b: Array, c: Array) -> void:
	for v: Array in [a, b, c]:
		tool.set_color(v[2])
		tool.set_normal(v[1])
		tool.add_vertex(v[0])


func _commit(tool: SurfaceTool, material: Material) -> ArrayMesh:
	var mesh := tool.commit()
	mesh.surface_set_material(0, material)
	return mesh


func _multimesh(node_name: String, mesh: Mesh, count: int) -> MultiMesh:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = count
	# Звери двигаются каждый кадр: фиксированные границы вместо пересчёта.
	multimesh.custom_aabb = AABB(Vector3(-35.0, -3.0, -35.0), Vector3(70.0, 10.0, 75.0))
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return multimesh


func _part(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance
