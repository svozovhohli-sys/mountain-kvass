class_name PouringMinigame
extends Minigame3DBase
## Розлив кваса по бутылкам у стола розлива (3D-версия, `Minigame3DBase`).
##
## Игрок стоит у стола от первого лица, прицел в центре. На столе три бутылки,
## над ними по рельсе ездит ведро-налив и 3D-рычаг «Готово» справа. ЛКМ (Q) —
## держать и вести прицелом: ведро едет за прицелом и льёт в бутылку под ним;
## мимо — лужа на столе, перелив > 1.0 — пена. Все три ≥ 0.72 — автоконец;
## «Готово» (E, либо Q/ЛКМ по рычагу) — при любой ≥ 0.30.
##
## Правила 1:1 со старой 2D-версией: налив 0..1.22, FULL_FILL 0.72,
## READY_FILL 0.30, THIN_FILL 0.58, OVERFILL 1.0, скорость 0.62/с.
## Результат: {value:"ok"|"thin"|"foam", label, fill}; таймаут у стола —
## тот же формат + quality=0. Таймер 45 с: истёк вдали (≥4 м) или качество
## <20% вдали — взрыв и поломка стола до ремонта (1 доска + 1 лом).

const BOTTLE_COUNT := 3
const POUR_RATE := 0.62
const MAX_FILL := 1.22
const FULL_FILL := 0.72
const READY_FILL := 0.30
const THIN_FILL := 0.58
const OVERFILL_FILL := 1.0
const FOAM_FROM := 0.88
const POUR_TILT_FROM := 0.2
const BUCKET_MAX_TILT := 0.5
const TIME_LIMIT := 45.0

## Локальные координаты станка (стол смотрит в +Z модели, столешница y = 0.86).
const TABLE_Y := 0.86
const BOTTLE_X := [-0.36, 0.0, 0.36]
const BOTTLE_Z := 0.29
const BOTTLE_TARGET_Y := 1.05
const BOTTLE_MOUTH_Y := 0.305
const BOTTLE_TARGET_RADIUS := 0.14
const BUCKET_Y := 1.40
const BUCKET_Z := 0.30
const LEVER_POS := Vector3(0.63, 0.86, 0.30)
const LEVER_TARGET := Vector3(0.63, 1.05, 0.30)
const LEVER_RADIUS := 0.14
const PIN_LOCAL := Vector3(0.0, 1.85, 0.15)

const COL_GOOD := Color(0.42, 0.72, 0.32)
const COL_WARM := Color(0.86, 0.56, 0.20)
const COL_HOT := Color(0.78, 0.22, 0.12)

var _fills: Array[float] = []
var _puddles: Array[Dictionary] = []
var _time := 0.0
var _tilt := 0.0
var _pouring := false
var _primary_down := false
var _finished := false
var _bucket_x := 0.0
var _lever_pull := 0.0

## Визуал: бутылки (стекло, жидкость, пена), ведро, струя, рычаг, лужи.
var _bottle_nodes: Array[Node3D] = []
var _liquid_nodes: Array[MeshInstance3D] = []
var _foam_nodes: Array[Node3D] = []
var _bucket_node: Node3D = null
var _stream_node: MeshInstance3D = null
var _lever_arm: Node3D = null
var _puddle_mesh: CylinderMesh = null
var _puddle_mat: StandardMaterial3D = null
var _liquid_mat: StandardMaterial3D = null
var _foam_mat: StandardMaterial3D = null
var _stream_mat: StandardMaterial3D = null


func auto_result() -> Dictionary:
	return {"value": "ok", "label": "Ровно", "fill": 0.72}


# ---------------------------------------------------------------------------
# Сборка 3D-сцены у стола розлива
# ---------------------------------------------------------------------------

func _build_scene() -> void:
	_fills.clear()
	for i in BOTTLE_COUNT:
		_fills.append(0.0)
	_puddles.clear()
	_time = 0.0
	_tilt = 0.0
	_pouring = false
	_primary_down = false
	_finished = false
	_bucket_x = float(BOTTLE_X[1])
	_lever_pull = 0.0
	_bottle_nodes.clear()
	_liquid_nodes.clear()
	_foam_nodes.clear()
	_bucket_node = null
	_stream_node = null
	_lever_arm = null
	if _world_root == null:
		return
	_make_materials()
	_build_rail()
	_build_bottles()
	_build_bucket()
	_build_stream()
	_build_lever()
	_build_puddles()
	for i in BOTTLE_COUNT:
		_set_target("bottle_%d" % i, Vector3(float(BOTTLE_X[i]), BOTTLE_TARGET_Y, BOTTLE_Z),
			BOTTLE_TARGET_RADIUS)
	_set_target("done", LEVER_TARGET, LEVER_RADIUS)
	_update_targets()


func _teardown_scene() -> void:
	_bottle_nodes.clear()
	_liquid_nodes.clear()
	_foam_nodes.clear()
	_puddles.clear()
	_bucket_node = null
	_stream_node = null
	_lever_arm = null
	_puddle_mesh = null
	_puddle_mat = null
	_liquid_mat = null
	_foam_mat = null
	_stream_mat = null


func _make_materials() -> void:
	_liquid_mat = StandardMaterial3D.new()
	_liquid_mat.albedo_color = Color(0.72, 0.38, 0.07, 0.94)
	_liquid_mat.roughness = 0.22
	_liquid_mat.metallic = 0.05
	_foam_mat = StandardMaterial3D.new()
	_foam_mat.albedo_color = Color(0.96, 0.93, 0.84)
	_foam_mat.roughness = 0.92
	_stream_mat = StandardMaterial3D.new()
	_stream_mat.albedo_color = Color(0.86, 0.55, 0.16, 0.92)
	_stream_mat.roughness = 0.2
	_stream_mat.emission_enabled = true
	_stream_mat.emission = Color(0.55, 0.30, 0.06)
	_stream_mat.emission_energy_multiplier = 0.3
	_puddle_mat = StandardMaterial3D.new()
	_puddle_mat.albedo_color = Color(0.56, 0.30, 0.07, 0.82)
	_puddle_mat.roughness = 0.20
	_puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA


func _build_rail() -> void:
	var b := KvassModels.Builder.new()
	for side: float in [-0.56, 0.56]:
		b.box("iron", Vector3(side, 1.22, BUCKET_Z), Vector3(0.035, 0.72, 0.035))
		b.box("iron", Vector3(side, 0.875, BUCKET_Z), Vector3(0.12, 0.03, 0.10))
	b.cyl("steel", Vector3(0.0, 1.58, BUCKET_Z), 0.015, 0.015, 1.16, 8, Vector3(0.0, 0.0, 90.0))
	_world_root.add_child(KvassModels._finish(b, "PourRail"))


func _make_bottle(index: int) -> Node3D:
	var b := KvassModels.Builder.new()
	# Стеклянная бутылка: тулово, плечи, горлышко, губа.
	b.lathe("glass", Vector3.ZERO, [
		Vector2(0.050, 0.0), Vector2(0.054, 0.010), Vector2(0.054, 0.175),
		Vector2(0.045, 0.205), Vector2(0.021, 0.235), Vector2(0.019, 0.292),
		Vector2(0.026, 0.300), Vector2(0.026, 0.310),
	], 10, Vector3.ZERO, true, false)
	# Зелёная/охристая риска «идеал» (0.72 высоты тулова).
	b.lathe("ochre", Vector3(0.0, 0.012 + 0.165 * FULL_FILL, 0.0), [
		Vector2(0.0545, -0.006), Vector2(0.058, -0.006), Vector2(0.058, 0.006),
		Vector2(0.0545, 0.006),
	], 10, Vector3.ZERO, false, false)
	var root := KvassModels._finish(b, "PourBottle%d" % index)
	var liquid := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.046
	cyl.bottom_radius = 0.046
	cyl.height = 0.165
	cyl.radial_segments = 10
	cyl.rings = 1
	cyl.material = _liquid_mat
	liquid.mesh = cyl
	liquid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	liquid.visible = false
	root.add_child(liquid)
	_liquid_nodes.append(liquid)
	var foam := Node3D.new()
	foam.name = "Foam"
	foam.position = Vector3(0.0, BOTTLE_MOUTH_Y, 0.0)
	foam.visible = false
	for i in 3:
		var puff := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.026 + 0.006 * float(i % 2)
		sphere.height = sphere.radius * 2.0
		sphere.radial_segments = 7
		sphere.rings = 4
		sphere.material = _foam_mat
		puff.mesh = sphere
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.position = Vector3(-0.022 + 0.022 * float(i), 0.010 * float(i % 2), 0.012 * float(i - 1))
		foam.add_child(puff)
	root.add_child(foam)
	_foam_nodes.append(foam)
	return root


func _build_bottles() -> void:
	for i in BOTTLE_COUNT:
		var node := _make_bottle(i)
		_world_root.add_child(node)
		node.position = Vector3(float(BOTTLE_X[i]), TABLE_Y, BOTTLE_Z)
		_bottle_nodes.append(node)


func _build_bucket() -> void:
	var b := KvassModels.Builder.new()
	# Ведро: сужающееся книзу тулово, обод и ручка-дуга к рельсе.
	b.lathe("steel", Vector3(0.0, -0.10, 0.0), [
		Vector2(0.082, 0.0), Vector2(0.090, 0.010), Vector2(0.116, 0.190),
		Vector2(0.120, 0.200), Vector2(0.114, 0.206), Vector2(0.080, 0.014),
	], 10, Vector3.ZERO, true, false)
	b.lathe("brass", Vector3(0.0, -0.10, 0.0), [
		Vector2(0.120, 0.188), Vector2(0.126, 0.198), Vector2(0.126, 0.212),
		Vector2(0.116, 0.212),
	], 10, Vector3.ZERO, false, false)
	b.tube("iron", [
		Vector3(-0.112, 0.10, 0.0), Vector3(-0.085, 0.175, 0.0), Vector3(-0.040, 0.215, 0.0),
		Vector3(0.0, 0.228, 0.0), Vector3(0.040, 0.215, 0.0), Vector3(0.085, 0.175, 0.0),
		Vector3(0.112, 0.10, 0.0),
	], 0.008, 5)
	# Квас внутри ведра (виден сверху).
	b.cyl("wort", Vector3(0.0, 0.078, 0.0), 0.103, 0.103, 0.012, 10)
	_bucket_node = KvassModels._finish(b, "PourBucket")
	_world_root.add_child(_bucket_node)
	_bucket_node.position = Vector3(_bucket_x, BUCKET_Y, BUCKET_Z)


func _build_stream() -> void:
	_stream_node = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.016
	cyl.bottom_radius = 0.008
	cyl.height = 1.0
	cyl.radial_segments = 6
	cyl.rings = 1
	cyl.material = _stream_mat
	_stream_node.mesh = cyl
	_stream_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_root.add_child(_stream_node)
	_stream_node.visible = false


func _build_lever() -> void:
	var root := Node3D.new()
	root.name = "PourDoneLever"
	root.position = LEVER_POS
	_world_root.add_child(root)
	var b := KvassModels.Builder.new()
	b.box("iron", Vector3(0.0, 0.02, 0.0), Vector3(0.14, 0.04, 0.14))
	b.box("dark", Vector3(0.0, 0.045, 0.0), Vector3(0.10, 0.012, 0.10))
	b.cyl("brass", Vector3(0.0, 0.075, 0.0), 0.030, 0.030, 0.06, 8)
	root.add_child(KvassModels._finish(b, "LeverBase"))
	_lever_arm = Node3D.new()
	_lever_arm.name = "LeverArm"
	_lever_arm.position = Vector3(0.0, 0.09, 0.0)
	root.add_child(_lever_arm)
	var a := KvassModels.Builder.new()
	a.box("steel", Vector3(0.0, 0.14, 0.0), Vector3(0.028, 0.28, 0.028))
	a.ball("red", Vector3(0.0, 0.29, 0.0), Vector3(0.045, 0.050, 0.045), 8, 4, false)
	_lever_arm.add_child(KvassModels._finish(a, "LeverArmMesh"))


func _build_puddles() -> void:
	_puddle_mesh = CylinderMesh.new()
	_puddle_mesh.top_radius = 1.0
	_puddle_mesh.bottom_radius = 1.0
	_puddle_mesh.height = 0.004
	_puddle_mesh.radial_segments = 12
	_puddle_mesh.rings = 1
	_puddle_mesh.material = _puddle_mat


# ---------------------------------------------------------------------------
# Цели и ввод
# ---------------------------------------------------------------------------

func _update_targets() -> void:
	for i in BOTTLE_COUNT:
		_set_target("bottle_%d" % i, Vector3(float(BOTTLE_X[i]), BOTTLE_TARGET_Y, BOTTLE_Z),
			BOTTLE_TARGET_RADIUS)
	_set_target("done", LEVER_TARGET, LEVER_RADIUS)


func _bottle_index(id: String) -> int:
	if not id.begins_with("bottle_"):
		return -1
	var idx := int(id.substr(7))
	return idx if idx >= 0 and idx < BOTTLE_COUNT else -1


func _unhandled_input(event: InputEvent) -> void:
	if is_open() and not _finished and event is InputEventKey:
		var key := event as InputEventKey
		var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
		if code == KEY_E and key.pressed and not key.echo:
			_try_done()
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)


func _on_primary_pressed() -> void:
	if aimed_id == "done":
		_try_done()
		return
	if not is_player_near():
		return
	_primary_down = true
	_pouring = true


func _on_primary_released() -> void:
	_primary_down = false
	_pouring = false


func _try_done() -> bool:
	if _finished or not is_player_near() or not _started():
		return false
	_lever_pull = 1.0
	_complete()
	return true


# ---------------------------------------------------------------------------
# Логика процесса (правила 1:1 со старой 2D-версией)
# ---------------------------------------------------------------------------

func _pour_amount() -> float:
	return clampf((_tilt - POUR_TILT_FROM) / (1.0 - POUR_TILT_FROM), 0.0, 1.0)


func _tick(delta: float) -> void:
	_time += delta
	if not is_player_near():
		# Игрок отошёл: руками не льём, процесс (таймер/качество) идёт сам.
		_pouring = false
		_primary_down = false
	_tilt = move_toward(_tilt, 1.0 if _pouring else 0.0, delta * (6.0 if _pouring else 9.0))
	var amount := _pour_amount()
	if amount > 0.0:
		var idx := _bottle_index(aimed_id)
		if idx >= 0:
			_fills[idx] = minf(_fills[idx] + POUR_RATE * delta, MAX_FILL)
			if _fills[idx] > OVERFILL_FILL:
				_spill(delta, Vector3(float(BOTTLE_X[idx]), TABLE_Y, BOTTLE_Z))
			if _all_full():
				_complete()
				return
		elif aimed_id != "done":
			_spill(delta, _aim_table_hit())

	_animate(delta)

	if _finished:
		return
	if not is_player_near() and _quality() < MIN_SAFE_QUALITY:
		explode("quality")


func _overfilled_count() -> int:
	var count := 0
	for fill in _fills:
		if fill > OVERFILL_FILL:
			count += 1
	return count


func _full_count() -> int:
	var count := 0
	for fill in _fills:
		if fill >= FULL_FILL:
			count += 1
	return count


func _poured_count() -> int:
	var count := 0
	for fill in _fills:
		if fill > 0.0:
			count += 1
	return count


func _started() -> bool:
	for fill in _fills:
		if fill >= READY_FILL:
			return true
	return false


func _all_full() -> bool:
	for fill in _fills:
		if fill < FULL_FILL:
			return false
	return true


func _average_fill() -> float:
	if _fills.is_empty():
		return 0.0
	var total := 0.0
	for fill in _fills:
		total += clampf(fill, 0.0, 1.0)
	return total / float(_fills.size())


func _average_percent() -> int:
	return int(round(_average_fill() * 100.0))


func _quality() -> float:
	var q := _average_fill() / FULL_FILL
	for fill in _fills:
		if fill > OVERFILL_FILL:
			q -= 0.30
	return clampf(q, 0.0, 1.0)


func _verdict() -> Dictionary:
	var average := _average_fill()
	var value := "ok"
	var label := "Ровно"
	if _overfilled_count() > 0:
		value = "foam"
		label = "Пена"
	elif average < THIN_FILL:
		value = "thin"
		label = "Недолив"
	return {"value": value, "label": label, "fill": snappedf(average, 0.01)}


func _complete() -> void:
	if _finished:
		return
	_finished = true
	_pouring = false
	finish_game(_verdict())


func _timeout_result() -> Dictionary:
	return {
		"value": "thin",
		"label": "Недолив",
		"fill": snappedf(_average_fill(), 0.01),
		"quality": 0.0,
	}


func _explosion_origin_local() -> Vector3:
	return Vector3(0.0, 1.05, 0.20)


# ---------------------------------------------------------------------------
# Мир: ведро, струя, бутылки, пена, лужи, рычаг
# ---------------------------------------------------------------------------

## Луч прицела в локальных координатах станка: [origin, dir].
func _ray_local() -> Array:
	if not is_inside_tree():
		return []
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return []
	var origin := camera.global_position
	var dir := -camera.global_transform.basis.z.normalized()
	if station != null and is_instance_valid(station) and station.is_inside_tree():
		var inv := station.global_transform.affine_inverse()
		origin = inv * origin
		dir = inv.basis * dir
	return [origin, dir]


## Точка прицела на столешнице (для ведра «мимо» и лужи).
func _aim_table_hit() -> Vector3:
	var ray := _ray_local()
	if ray.is_empty():
		return Vector3(_bucket_x, TABLE_Y, BOTTLE_Z)
	var origin: Vector3 = ray[0]
	var dir: Vector3 = ray[1]
	if absf(dir.y) < 0.0001:
		return Vector3(_bucket_x, TABLE_Y, BOTTLE_Z)
	var t := (TABLE_Y - origin.y) / dir.y
	if t < 0.3:
		return Vector3(_bucket_x, TABLE_Y, BOTTLE_Z)
	var hit := origin + dir * t
	hit.x = clampf(hit.x, -0.66, 0.66)
	hit.z = clampf(hit.z, -0.32, 0.40)
	hit.y = TABLE_Y
	return hit


func _spill(delta: float, at: Vector3) -> void:
	for entry in _puddles:
		var pos: Vector3 = entry["pos"]
		if Vector2(pos.x - at.x, pos.z - at.z).length() < 0.16:
			entry["r"] = minf(float(entry["r"]) + delta * 0.30, 0.14)
			_apply_puddle(entry)
			return
	if _puddles.size() >= 8 or _puddle_mesh == null:
		return
	var node := MeshInstance3D.new()
	node.mesh = _puddle_mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = Vector3(at.x, TABLE_Y + 0.004, at.z)
	_world_root.add_child(node)
	var entry := {"node": node, "r": 0.045, "pos": at}
	_puddles.append(entry)
	_apply_puddle(entry)


func _apply_puddle(entry: Dictionary) -> void:
	var node := entry["node"] as MeshInstance3D
	if node == null or not is_instance_valid(node):
		return
	var r := float(entry["r"])
	node.scale = Vector3(r, 1.0, r * 0.78)


func _animate(delta: float) -> void:
	var idx := _bottle_index(aimed_id)
	# Ведро едет по рельсе за прицелом.
	var goal := _bucket_x
	if idx >= 0:
		goal = float(BOTTLE_X[idx])
	elif aimed_id != "done":
		goal = _aim_table_hit().x
	goal = clampf(goal, -0.55, 0.55)
	_bucket_x = lerpf(_bucket_x, goal, clampf(12.0 * delta, 0.0, 1.0))
	if _bucket_node != null:
		_bucket_node.position = Vector3(_bucket_x, BUCKET_Y, BUCKET_Z)
		_bucket_node.rotation.z = -_tilt * BUCKET_MAX_TILT

	# Струя из ведра в бутылку под прицелом или на стол мимо.
	var amount := _pour_amount()
	if _stream_node != null:
		_stream_node.visible = amount > 0.0 and not _finished
		if _stream_node.visible:
			var from := Vector3(_bucket_x, BUCKET_Y - 0.10, BUCKET_Z - 0.04)
			var to: Vector3
			if idx >= 0:
				to = Vector3(float(BOTTLE_X[idx]), TABLE_Y + BOTTLE_MOUTH_Y, BOTTLE_Z)
			else:
				to = _aim_table_hit()
			var length := maxf(from.distance_to(to), 0.02)
			_stream_node.position = (from + to) * 0.5
			var thick := 0.6 + 0.6 * amount
			_stream_node.scale = Vector3(thick, length, thick)

	# Бутылки: жидкость, пена, лёгкое покачивание при наливе.
	for i in BOTTLE_COUNT:
		var fill := _fills[i]
		if i < _liquid_nodes.size():
			var liquid := _liquid_nodes[i]
			var level := clampf(fill, 0.0, 1.0)
			liquid.visible = level > 0.005
			if liquid.visible:
				liquid.scale = Vector3(1.0, maxf(level, 0.02), 1.0)
				liquid.position = Vector3(0.0, 0.012 + 0.0825 * maxf(level, 0.02), 0.0)
		if i < _foam_nodes.size():
			var foam := _foam_nodes[i]
			var foam_amt := clampf((fill - FOAM_FROM) / (MAX_FILL - FOAM_FROM), 0.0, 1.0)
			foam.visible = fill > FOAM_FROM
			if foam.visible:
				var over := clampf((fill - OVERFILL_FILL) / (MAX_FILL - OVERFILL_FILL), 0.0, 1.0)
				var s := 0.45 + 0.85 * foam_amt + 0.6 * over
				foam.scale = Vector3(s, s * (1.0 + 0.4 * over), s)

	# Рычаг «Готово» нажимается и возвращается.
	_lever_pull = maxf(_lever_pull - delta * 3.0, 0.0)
	if _lever_arm != null:
		_lever_arm.rotation.x = -0.7 * _lever_pull


# ---------------------------------------------------------------------------
# Подсказки, HUD, бирка, live-отладка
# ---------------------------------------------------------------------------

func prompt_text() -> String:
	var idx := _bottle_index(aimed_id)
	if idx >= 0:
		var fill := _fills[idx]
		if fill > OVERFILL_FILL:
			return "Бутылка %d перелита — пена!" % (idx + 1)
		if fill >= FULL_FILL:
			return "Бутылка %d налита до риски" % (idx + 1)
		return "[ЛКМ/Q] Лить в бутылку %d (%d%%)" % [idx + 1, int(round(clampf(fill, 0.0, 1.0) * 100.0))]
	if aimed_id == "done":
		if _started():
			return "[ЛКМ/Q/E] Готово — закончить розлив"
		return "Готово: сначала налей ≥30% хоть в одну бутылку"
	return "Целься в бутылку и держи ЛКМ/Q · [E] Готово · Esc у стола — отмена"


func _status_text() -> String:
	if _overfilled_count() > 0:
		return "Перелив: пена выше горлышка — итог будет «Пена»"
	if _pouring and _pour_amount() > 0.0 and _bottle_index(aimed_id) < 0 and aimed_id != "done":
		return "Мимо! Держи струю в горлышке бутылки"
	if _poured_count() == 0:
		return "Налей до риски: целься в бутылку и держи ЛКМ/Q"
	return "До риски %d из %d · налив %d%% · [E] или рычаг — «Готово»" % [
		_full_count(), BOTTLE_COUNT, _average_percent(),
	]


func _fill_hud(state: Dictionary) -> void:
	var q := _quality()
	state["title"] = "Розлив по бутылкам"
	state["status"] = _status_text()
	state["hint"] = "ЛКМ/Q — лить · мимо — лужа · [E] или рычаг — Готово · Esc у стола — отмена"
	state["bars"] = [
		{"label": "НАЛИВ", "text": "%d%%" % _average_percent(), "value": _average_fill(),
			"color": COL_WARM, "lo": THIN_FILL, "hi": FULL_FILL},
		{"label": "БУТЫЛКИ", "text": "%d из %d" % [_full_count(), BOTTLE_COUNT],
			"value": float(_full_count()) / float(BOTTLE_COUNT), "color": COL_GOOD},
		{"label": "КАЧЕСТВО", "text": "%d%%" % int(round(q * 100.0)), "value": q,
			"color": COL_GOOD if q >= MIN_SAFE_QUALITY else COL_HOT},
	]


func pin_state() -> Dictionary:
	var anchor := Vector3.ZERO
	if station != null and is_instance_valid(station):
		anchor = station.to_global(PIN_LOCAL)
	var q := _quality()
	var col := COL_WARM
	if _overfilled_count() > 0:
		col = COL_HOT
	elif _full_count() >= BOTTLE_COUNT:
		col = COL_GOOD
	return {
		"text": "Розлив по бутылкам · %d с" % int(ceil(time_left)),
		"text2": "Готово %d из %d · налив %d%% · качество %d%%" % [
			_full_count(), BOTTLE_COUNT, _average_percent(), int(round(q * 100.0))],
		"anchor": anchor,
		"color": col,
		"visible": true,
	}


func _debug_extra() -> Dictionary:
	return {
		"fills": _fills.duplicate(),
		"average": snappedf(_average_fill(), 0.001),
		"quality": snappedf(_quality(), 0.001),
		"full": _full_count(),
		"overfilled": _overfilled_count(),
		"puddles": _puddles.size(),
		"pouring": _pouring,
		"tilt": snappedf(_tilt, 0.001),
		"bucket_x": snappedf(_bucket_x, 0.001),
	}
