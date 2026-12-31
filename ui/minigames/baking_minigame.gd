class_name BakingMinigame
extends Minigame3DBase
## Выпечка сухарей у настоящей печи (3D-пилот, `Minigame3DBase`).
##
## Игрок стоит у печи от первого лица, ничего не блокируется: слева/справа у
## печи лежит стопка из 6 поленьев и стоит кочерга. Навёлся на полено, ЛКМ (Q) —
## оно левитирует за прицелом; навёлся на топку, ЛКМ (Q) / отпустил после
## переноса — полено летит по дуге в топку и поднимает жар. Кочерга: ЛКМ (Q)
## берёт её, ЛКМ (Q) по топке — удар/удержание сбивает жар, ПКМ (X) возвращает.
##
## Правила 1:1 со старой 2D-выпечкой: жар 0..1 (полено +0.36, затухание 0.03/с),
## печётся в 0.30–0.72 (6%/с), выше 0.72 копится ожог 0.12/с → сгорание (over).
## Результат: {value, quality, bake, logs_left}; ok→средняя, over→тёмная обжарка.
## Таймер 45 с: истёк у печи — продукт качества 0 (станок цел); истёк вдали
## (≥4 м) или качество <20% вдали — печь взрывается и ломается до ремонта.

const WARM_LO := 0.30
const WARM_HI := 0.72
const BAKE_RATE := 6.0
const BURN_RATE := 0.12
const BURN_RECOVER := 0.06
const LOGS_TOTAL := 6
const LOG_HEAT := 0.36
const FUEL_DECAY := 0.03
const HEAT_SPEED := 0.45
const RAKE_RATE := 0.26
const POKE_DROP := 0.14
const TIME_LIMIT := 45.0
const LOG_FLY_TIME := 0.38
const LOG_R := 0.07
const LOG_LEN := 0.46

## Локальные координаты станка (печь смотрит в +Z модели).
const FIREBOX := Vector3(0.0, 0.46, 0.53)
const RAKE_HOME_POS := Vector3(-0.96, 0.02, 0.84)
const RAKE_HOME_ROT := Vector3(-14.0, 0.0, 10.0)
const RAKE_TARGET_CENTER := Vector3(-1.02, 0.70, 0.70)
## Стопка поленьев у печи справа: три внизу, два сверху, одно на макушке.
const LOG_SLOTS := [
	Vector3(0.92, 0.07, 0.68), Vector3(1.06, 0.07, 0.68), Vector3(1.20, 0.07, 0.68),
	Vector3(0.99, 0.19, 0.68), Vector3(1.13, 0.19, 0.68),
	Vector3(1.06, 0.31, 0.68),
]
const LOG_TARGET_RADIUS := 0.17
const FIREBOX_RADIUS := 0.34
const RAKE_RADIUS := 0.34
const PIN_LOCAL := Vector3(0.0, 2.32, 0.55)

const COL_COLD := Color(0.55, 0.62, 0.70)
const COL_WARM := Color(0.92, 0.58, 0.22)
const COL_HOT := Color(0.78, 0.22, 0.12)
const COL_GOOD := Color(0.42, 0.72, 0.32)

var _heat := 0.0
var _stoke := 0.0
var _bake := 0.0
var _burn := 0.0
## Сколько поленьев ещё не сожжено (в стопке + взятое в руку).
var _logs_left := LOGS_TOTAL
var _time := 0.0
var _good_time := 0.0
var _hot_time := 0.0
var _finished := false

## Визуал: поленья, полёт, кочерга, огонь, противень с сухарями.
var _log_nodes: Array[Node3D] = []
var _log_taken: Array[bool] = []
var _log_burned: Array[bool] = []
var _held_log := -1
var _log_from_press := false
var _flying: Array[Dictionary] = []
var _rake_node: Node3D = null
var _rake_held := false
var _raking := false
var _rake_lunge := 0.0
var _primary_down := false
var _flames: Array[MeshInstance3D] = []
var _flame_mat: StandardMaterial3D = null
var _ember_mat: StandardMaterial3D = null
var _ember_mesh: MeshInstance3D = null
var _fire_light: OmniLight3D = null
var _bread_mats: Array[StandardMaterial3D] = []


func auto_result() -> Dictionary:
	return {"value": "ok", "quality": 0.6}


# ---------------------------------------------------------------------------
# Сборка 3D-сцены у печи (процедурно из материалов KvassModels)
# ---------------------------------------------------------------------------

func _build_scene() -> void:
	_heat = 0.0
	_stoke = 0.0
	_bake = 0.0
	_burn = 0.0
	_logs_left = LOGS_TOTAL
	_time = 0.0
	_good_time = 0.0
	_hot_time = 0.0
	_finished = false
	_held_log = -1
	_log_from_press = false
	_raking = false
	_rake_lunge = 0.0
	_rake_held = false
	_primary_down = false
	_flying.clear()
	_log_nodes.clear()
	_log_taken.clear()
	_log_burned.clear()
	_flames.clear()
	_bread_mats.clear()
	if _world_root == null:
		return
	_build_logs()
	_build_rake()
	_build_fire()
	_build_bread_tray()
	_set_target("firebox", FIREBOX, FIREBOX_RADIUS)
	_update_targets()


func _teardown_scene() -> void:
	_log_nodes.clear()
	_log_taken.clear()
	_log_burned.clear()
	_flying.clear()
	_flames.clear()
	_bread_mats.clear()
	_rake_node = null
	_flame_mat = null
	_ember_mat = null
	_ember_mesh = null
	_fire_light = null


func _make_log_node() -> Node3D:
	var b := KvassModels.Builder.new()
	# Кора-цилиндр вдоль Z и светлые торцы-спилы.
	b.cyl("dark", Vector3.ZERO, LOG_R, LOG_R, LOG_LEN, 9, Vector3(90.0, 0.0, 0.0))
	for side: float in [-1.0, 1.0]:
		b.cyl("birch", Vector3(0.0, 0.0, side * (LOG_LEN * 0.5 - 0.004)),
			LOG_R * 0.78, LOG_R * 0.78, 0.012, 9, Vector3(90.0, 0.0, 0.0))
	return KvassModels._finish(b, "BakeLog")


func _build_logs() -> void:
	for i in LOGS_TOTAL:
		var node := _make_log_node()
		_world_root.add_child(node)
		node.position = LOG_SLOTS[i]
		node.rotation_degrees = Vector3(0.0, 7.0 * float(i % 3) - 7.0, 0.0)
		_log_nodes.append(node)
		_log_taken.append(false)
		_log_burned.append(false)


func _build_rake() -> void:
	var b := KvassModels.Builder.new()
	b.box("oak", Vector3(0.0, 0.56, 0.0), Vector3(0.038, 1.12, 0.038))
	b.box("brass", Vector3(0.0, 1.10, 0.0), Vector3(0.052, 0.06, 0.052))
	b.box("iron", Vector3(0.0, 1.15, 0.09), Vector3(0.04, 0.052, 0.22))
	for z: float in [0.02, 0.075, 0.13, 0.185]:
		b.box("iron", Vector3(0.0, 1.09, z), Vector3(0.028, 0.15, 0.028))
	_rake_node = KvassModels._finish(b, "BakeRake")
	_world_root.add_child(_rake_node)
	_rake_node.position = RAKE_HOME_POS
	_rake_node.rotation_degrees = RAKE_HOME_ROT
	_set_target("rake", RAKE_TARGET_CENTER, RAKE_RADIUS, true)


func _build_fire() -> void:
	_flame_mat = StandardMaterial3D.new()
	_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flame_mat.albedo_color = Color(1.0, 0.55, 0.12, 0.82)
	_flame_mat.emission_enabled = true
	_flame_mat.emission = Color(1.0, 0.42, 0.10)
	_flame_mat.emission_energy_multiplier = 2.0
	_flame_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 5:
		var flame := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.0
		mesh.bottom_radius = 0.075
		mesh.height = 0.34
		mesh.radial_segments = 6
		mesh.rings = 1
		mesh.material = _flame_mat
		flame.mesh = mesh
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_world_root.add_child(flame)
		flame.visible = false
		_flames.append(flame)

	_ember_mat = StandardMaterial3D.new()
	_ember_mat.albedo_color = Color(0.35, 0.12, 0.05)
	_ember_mat.emission_enabled = true
	_ember_mat.emission = Color(1.0, 0.36, 0.08)
	_ember_mat.emission_energy_multiplier = 0.2
	_ember_mesh = MeshInstance3D.new()
	var ember_sphere := SphereMesh.new()
	ember_sphere.radius = 0.1
	ember_sphere.height = 0.2
	ember_sphere.radial_segments = 8
	ember_sphere.rings = 4
	ember_sphere.material = _ember_mat
	_ember_mesh.mesh = ember_sphere
	_ember_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_root.add_child(_ember_mesh)
	_ember_mesh.position = FIREBOX + Vector3(0.0, -0.03, 0.05)
	_ember_mesh.scale = Vector3(2.2, 0.42, 0.75)

	_fire_light = OmniLight3D.new()
	_fire_light.light_color = Color(1.0, 0.56, 0.22)
	_fire_light.omni_range = 4.2
	_fire_light.light_energy = 0.0
	_fire_light.shadow_enabled = false
	_world_root.add_child(_fire_light)
	_fire_light.position = FIREBOX + Vector3(0.0, 0.22, 0.42)


func _build_bread_tray() -> void:
	# Противень с тремя ломтями на своде печи: румянятся от бледного теста к
	# золотистой корке и темнеют при перегреве (как буханка в старой 2D-сцене).
	var b := KvassModels.Builder.new()
	b.box("dark", Vector3.ZERO, Vector3(0.52, 0.028, 0.30))
	b.box("iron", Vector3(0.0, 0.016, 0.0), Vector3(0.48, 0.008, 0.26))
	var tray := KvassModels._finish(b, "BakeTray")
	_world_root.add_child(tray)
	tray.position = Vector3(0.0, 1.71, 0.03)
	for i in 3:
		var mat := StandardMaterial3D.new()
		mat.roughness = 0.92
		mat.albedo_color = Color(0.94, 0.83, 0.63)
		_bread_mats.append(mat)
		var slice := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.095
		sphere.height = 0.19
		sphere.radial_segments = 10
		sphere.rings = 5
		sphere.material = mat
		slice.mesh = sphere
		slice.position = Vector3(-0.14 + 0.14 * float(i), 0.05, 0.0)
		slice.scale = Vector3(1.0, 0.42, 0.82)
		slice.rotation_degrees = Vector3(0.0, 12.0 * float(i) - 12.0, 0.0)
		tray.add_child(slice)


# ---------------------------------------------------------------------------
# Цели прицела
# ---------------------------------------------------------------------------

func _update_targets() -> void:
	for i in LOGS_TOTAL:
		var available := not _log_taken[i] and not _log_burned[i]
		if available:
			_set_target("log_%d" % i, LOG_SLOTS[i], LOG_TARGET_RADIUS, true)
		else:
			_remove_target("log_%d" % i)
	if _rake_node != null:
		_set_target("rake", RAKE_TARGET_CENTER, RAKE_RADIUS, not _rake_held)
	else:
		_remove_target("rake")


func _log_id_index(id: String) -> int:
	if not id.begins_with("log_"):
		return -1
	return int(id.substr(4))


# ---------------------------------------------------------------------------
# Ввод: ЛКМ/Q — основное, ПКМ/X — вернуть
# ---------------------------------------------------------------------------

func _on_primary_pressed() -> void:
	_primary_down = true
	if _rake_held:
		if aimed_id == "firebox":
			_stoke = maxf(_stoke - POKE_DROP, 0.0)
			_raking = true
			_rake_lunge = 0.25
		return
	if _held_log >= 0:
		if aimed_id == "firebox":
			_throw_held_log()
		return
	if aimed_id == "rake":
		_take_rake()
		return
	var index := _log_id_index(aimed_id)
	if index >= 0 and not _log_taken[index] and not _log_burned[index]:
		_take_log(index)


func _on_primary_released() -> void:
	_primary_down = false
	_raking = false
	if _log_from_press and _held_log >= 0:
		_log_from_press = false
		if aimed_id == "firebox":
			_throw_held_log()


func _on_secondary_pressed() -> void:
	if _rake_held:
		_return_rake()
	elif _held_log >= 0:
		_return_held_log()


func _take_log(index: int) -> void:
	_held_log = index
	_log_taken[index] = true
	_log_from_press = true
	_update_targets()


func _return_held_log() -> void:
	if _held_log < 0:
		return
	var index := _held_log
	_held_log = -1
	_log_taken[index] = false
	var node := _log_nodes[index]
	node.position = LOG_SLOTS[index]
	node.rotation_degrees = Vector3(0.0, 7.0 * float(index % 3) - 7.0, 0.0)
	_update_targets()


func _throw_held_log() -> void:
	if _held_log < 0:
		return
	var index := _held_log
	_held_log = -1
	_log_from_press = false
	_logs_left = maxi(_logs_left - 1, 0)
	var node := _log_nodes[index]
	_flying.append({
		"index": index,
		"node": node,
		"from": node.position,
		"to": FIREBOX + Vector3(0.0, -0.02, -0.02),
		"t": 0.0,
	})
	_update_targets()


func _take_rake() -> void:
	_rake_held = true
	_raking = false
	_update_targets()


func _return_rake() -> void:
	if not _rake_held or _rake_node == null:
		return
	_rake_held = false
	_raking = false
	_rake_lunge = 0.0
	_rake_node.position = RAKE_HOME_POS
	_rake_node.rotation_degrees = RAKE_HOME_ROT
	_update_targets()


# ---------------------------------------------------------------------------
# Логика процесса (правила 1:1 со старой 2D-выпечкой)
# ---------------------------------------------------------------------------

func _tick(delta: float) -> void:
	_time += delta
	# Кочерга: удержание ЛКМ/Q по топке гребе́т жар непрерывно.
	if _rake_held and _primary_down and aimed_id == "firebox":
		_stoke = maxf(_stoke - RAKE_RATE * delta, 0.0)
	_stoke = maxf(_stoke - FUEL_DECAY * delta, 0.0)
	_heat = move_toward(_heat, _stoke, HEAT_SPEED * delta)

	var warm := _heat >= WARM_LO and _heat <= WARM_HI
	var hot := _heat > WARM_HI
	if warm:
		_bake = minf(_bake + BAKE_RATE * delta, 100.0)
		_good_time += delta
	elif hot:
		_hot_time += delta
		_burn = minf(_burn + BURN_RATE * delta, 1.0)
	if not hot:
		_burn = maxf(_burn - BURN_RECOVER * delta, 0.0)

	_animate(delta)

	if _burn >= 1.0:
		_finish("over", 0.0)
		return
	if _bake >= 100.0:
		_finish("ok", _quality())
		return
	# Вдали от станка плохое качество (<20%) рвёт процесс взрывом; у станка — нет.
	if not is_player_near() and _quality() < MIN_SAFE_QUALITY:
		explode("quality")


func _quality() -> float:
	var t := maxf(elapsed, 0.001)
	var raw := _good_time / t - 0.5 * _hot_time / t
	return clampf(raw, 0.0, 1.0) * clampf(_bake / 100.0, 0.0, 1.0)


func _finish(value: String, quality: float) -> void:
	if _finished:
		return
	_finished = true
	finish_game({
		"value": value,
		"quality": clampf(quality, 0.0, 1.0),
		"bake": _bake,
		"logs_left": _logs_left,
	})


func _timeout_result() -> Dictionary:
	return {
		"value": "over",
		"quality": 0.0,
		"bake": _bake,
		"logs_left": _logs_left,
	}


func _zone() -> int:
	if _heat > WARM_HI:
		return 2
	if _heat >= WARM_LO:
		return 1
	return 0


func _status_text() -> String:
	if _heat > WARM_HI:
		return "Жарко — сбей жар кочергой"
	if _heat >= WARM_LO:
		return "Тепло — сухари печутся"
	if _logs_left <= 0:
		return "Холодно — поленья кончились, жар оседает"
	return "Холодно — подкинь полено в топку"


# ---------------------------------------------------------------------------
# Анимация мира: левитация полена, полёт в топку, кочерга, огонь, корка
# ---------------------------------------------------------------------------

func _animate(delta: float) -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null:
		var cam_basis := camera.global_transform.basis
		var hold_point := camera.global_position - cam_basis.z * 0.85 + cam_basis.x * 0.28 - cam_basis.y * 0.26
		if _held_log >= 0 and _held_log < _log_nodes.size():
			var node := _log_nodes[_held_log]
			var cur := node.global_position
			node.global_position = cur.lerp(hold_point, clampf(14.0 * delta, 0.0, 1.0))
			node.global_rotation = Vector3(deg_to_rad(-18.0), camera.global_rotation.y, deg_to_rad(22.0))
		if _rake_held and _rake_node != null:
			# Кочерга в «манипуляторе» справа: рукоять у камеры, крюк вперёд.
			_rake_lunge = maxf(_rake_lunge - delta, 0.0)
			var lunge := _rake_lunge / 0.25
			var rake_point := camera.global_position - cam_basis.z * (0.72 + 0.4 * lunge) \
					+ cam_basis.x * 0.42 - cam_basis.y * 0.42
			_rake_node.global_position = _rake_node.global_position.lerp(rake_point, clampf(16.0 * delta, 0.0, 1.0))
			# Рукоять смотрит вперёд-вверх, крюк — в сторону топки.
			var fwd := -cam_basis.z
			var z_axis := (fwd + Vector3.UP * 0.35).normalized()
			var x_axis := cam_basis.x.normalized()
			var y_axis := z_axis.cross(x_axis).normalized()
			x_axis = y_axis.cross(z_axis).normalized()
			_rake_node.global_transform = Transform3D(Basis(x_axis, y_axis, z_axis), _rake_node.global_position)

	# Летящие в топку поленья: дуга, в конце — тлеющее полено в устье.
	for i in range(_flying.size() - 1, -1, -1):
		var fly: Dictionary = _flying[i]
		fly["t"] = float(fly["t"]) + delta / LOG_FLY_TIME
		var t := clampf(float(fly["t"]), 0.0, 1.0)
		var node := fly["node"] as Node3D
		var from: Vector3 = fly["from"]
		var to: Vector3 = fly["to"]
		var pos := from.lerp(to, t) + Vector3.UP * sin(t * PI) * 0.42
		node.position = pos
		node.rotation_degrees = Vector3(0.0, 20.0 * t, 25.0 * t)
		if t >= 1.0:
			_flying.remove_at(i)
			var index := int(fly["index"])
			_log_burned[index] = true
			_stoke = minf(_stoke + LOG_HEAT, 1.0)
			node.position = FIREBOX + Vector3(-0.14 + 0.14 * float(index % 3), -0.02, -0.05)
			node.rotation_degrees = Vector3(0.0, 0.0, 84.0 + 6.0 * float(index % 2))
			node.scale = Vector3(0.7, 0.7, 0.7)

	# Огонь в топке: высота/яркость от жара, мерцание от _time.
	var heat := clampf(_heat, 0.0, 1.0)
	for i in _flames.size():
		var flame := _flames[i]
		flame.visible = heat > 0.05
		if not flame.visible:
			continue
		var phase := _time * 3.4 + float(i) * 1.9
		var flicker := 0.78 + 0.22 * sin(phase)
		var height := (0.28 + 0.9 * heat) * flicker
		var ox := -0.17 + 0.085 * float(i)
		var sway := sin(phase * 1.4) * 0.025
		flame.position = Vector3(FIREBOX.x + ox + sway, FIREBOX.y - 0.03 + 0.17 * height, FIREBOX.z + 0.02)
		flame.rotation_degrees = Vector3(0.0, 0.0, sin(phase) * 6.0)
		flame.scale = Vector3(0.75 + 0.5 * heat, height, 0.7)
	if _ember_mat != null:
		_ember_mat.emission_energy_multiplier = 0.2 + 3.0 * heat
	if _fire_light != null:
		_fire_light.light_energy = (0.15 + 1.7 * heat) * (0.88 + 0.12 * sin(_time * 9.0))

	# Корка сухарей на противне.
	var b := clampf(_bake / 100.0, 0.0, 1.0)
	var burn := clampf(_burn, 0.0, 1.0)
	var crust := Color(0.94, 0.83, 0.63).lerp(Color(0.86, 0.55, 0.20), b)
	crust = crust.lerp(Color(0.25, 0.14, 0.08), burn * 0.85)
	for mat in _bread_mats:
		mat.albedo_color = crust


# ---------------------------------------------------------------------------
# Подсказки, HUD, бирка, live-отладка
# ---------------------------------------------------------------------------

func prompt_text() -> String:
	if aimed_id.begins_with("log_"):
		return "[ЛКМ/Q] Взять полено"
	if aimed_id == "firebox":
		if _held_log >= 0:
			return "[ЛКМ/Q] Бросить полено в топку"
		if _rake_held:
			return "[ЛКМ/Q] Сбить жар кочергой · [ПКМ/X] убрать кочергу"
		return "Топка: возьми полено или кочергу"
	if aimed_id == "rake":
		return "[ЛКМ/Q] Взять кочергу"
	if _held_log >= 0:
		return "Полено в руке: наведись на топку и [ЛКМ/Q], [ПКМ/X] — вернуть"
	if _rake_held:
		return "Кочерга в руке: [ЛКМ/Q] по топке — сбить жар · [ПКМ/X] — вернуть"
	return "Поленья справа, кочерга слева · [Esc] у печи — отмена"


func _fill_hud(state: Dictionary) -> void:
	var heat_col := COL_COLD
	if _heat > WARM_HI:
		heat_col = COL_HOT
	elif _heat >= WARM_LO:
		heat_col = COL_WARM
	var q := _quality()
	state["title"] = "Выпечка сухарей"
	state["status"] = _status_text()
	state["hint"] = "ЛКМ/Q — взять/бросить · ПКМ/X — вернуть · Esc у печи — отмена"
	state["bars"] = [
		{"label": "ЖАР", "text": "%d%%" % int(round(_heat * 100.0)), "value": _heat,
			"color": heat_col, "lo": WARM_LO, "hi": WARM_HI},
		{"label": "ГОТОВНОСТЬ", "text": "%d%%" % int(round(_bake)), "value": _bake / 100.0,
			"color": Color(0.95, 0.72, 0.28)},
		{"label": "ОЖОГ", "text": "%d%%" % int(round(_burn * 100.0)), "value": _burn,
			"color": COL_HOT},
		{"label": "КАЧЕСТВО", "text": "%d%%" % int(round(q * 100.0)), "value": q,
			"color": COL_GOOD if q >= MIN_SAFE_QUALITY else COL_HOT},
	]


func pin_state() -> Dictionary:
	var anchor := Vector3.ZERO
	if station != null and is_instance_valid(station):
		anchor = station.to_global(PIN_LOCAL)
	var zone_col := COL_COLD
	if _heat > WARM_HI:
		zone_col = COL_HOT
	elif _heat >= WARM_LO:
		zone_col = COL_WARM
	return {
		"text": "Выпечка сухарей · %d с" % int(ceil(time_left)),
		"text2": "Жар %d%% · Готово %d%% · Качество %d%%" % [
			int(round(_heat * 100.0)), int(round(_bake)), int(round(_quality() * 100.0))],
		"anchor": anchor,
		"color": zone_col,
		"visible": true,
	}


func _debug_extra() -> Dictionary:
	var free_logs: Array = []
	for i in LOGS_TOTAL:
		if not _log_taken[i] and not _log_burned[i]:
			free_logs.append(i)
	return {
		"heat": snappedf(_heat, 0.001),
		"stoke": snappedf(_stoke, 0.001),
		"bake": snappedf(_bake, 0.01),
		"burn": snappedf(_burn, 0.001),
		"quality": snappedf(_quality(), 0.001),
		"logs_left": _logs_left,
		"held_log": _held_log,
		"rake_held": _rake_held,
		"free_logs": free_logs,
		"flying": _flying.size(),
	}
