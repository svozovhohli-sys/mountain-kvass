extends InteractableBase
## Штабель брёвен на лесопилке: [E] складывает сосновые брёвна из рук, тачки
## или кузова пикапа рядом (ItemAccess, радиус 8 м). Когда в штабеле 16 брёвен
## (столько же, сколько в завале на въезде), завал разобран — Story.FLAG_SAWMILL_CLEARED.
##
## Счётчик живёт в WorldState.quest_flags[COUNT_FLAG], поэтому сейв помнит
## прогресс без отдельного поля. Визуал — MultiMesh из 16 брёвен-ступеней:
## visible_instance_count = числу уложенных.

const STACK_GROUP := "sawmill_stack"
## Столько брёвен в завале на въезде: полный штабель разбирает завал.
const TOTAL := 16
## Предел склада на пилораме после расчистки (штабель — площадка пилорамы).
const MAX_STORED := 60
const ITEM_ID := "sawmill_log"
const ITEM_TITLE := "сосновые брёвна"
const COUNT_FLAG := "sawmill_stack_logs"
const StoryScript := preload("res://core/story.gd")

const BARK := Color(0.27, 0.21, 0.158)
const CUT := Color(0.62, 0.47, 0.30)

## Пирамида брёвен: [ярус, сдвиг по Z от центра штабеля]; 6+4+3+2+1 = 16.
## Бревно штабеля — то же 3.6-метровое бревно, что лежит в завале (sawmill_log).
const LAYER_COUNTS: Array[int] = [6, 4, 3, 2, 1]
const LOG_RADIUS := 0.25
const LOG_HALF := 1.8
const STACK_BASE_Y := 0.14
## Шаг ярусов: 2r·sin(60°) — верхние брёвна лежат в ложбинах нижних.
const LAYER_STEP := 0.433
const LOG_Z_STEP := 0.52

var _stack_mm: MultiMesh
var _label: Label3D


func _ready() -> void:
	super._ready()
	add_to_group(STACK_GROUP)
	_build_collision()
	_build_visual()
	EventBus.game_loaded.connect(_refresh)
	EventBus.state_changed.connect(_on_state_changed)
	_refresh()


func is_cleared() -> bool:
	return bool(WorldState.quest_flags.get(StoryScript.FLAG_SAWMILL_CLEARED, false))


## Сколько брёвен сейчас в штабеле. До расчистки счёт идёт до TOTAL, после —
## это запас брёвен на пилораме (до MAX_STORED).
func stored() -> int:
	var raw := maxi(int(WorldState.quest_flags.get(COUNT_FLAG, 0)), 0)
	return clampi(raw, 0, MAX_STORED)


## Пилорама забирает бревно из штабеля: true — одно бревно списано.
func take_log(count: int = 1) -> bool:
	if count <= 0 or not is_cleared() or stored() < count:
		return false
	WorldState.quest_flags[COUNT_FLAG] = stored() - count
	_refresh()
	return true


func _build_collision() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.7, 2.4, 3.3)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 1.2, 0.0)
	add_child(collision)


## 16 брёвен-ступеней: MultiMesh с одним бурым стволом; ярусы сужаются кверху.
func _build_visual() -> void:
	var transforms: Array[Transform3D] = []
	for layer in LAYER_COUNTS.size():
		var count: int = LAYER_COUNTS[layer]
		var y := STACK_BASE_Y + LOG_RADIUS + LAYER_STEP * float(layer)
		for i in count:
			var z := (float(i) - float(count - 1) * 0.5) * LOG_Z_STEP
			# Лёгкий разнобой по X и рысканию: штабель живой, а не чертёж.
			var x := sin(float(layer * 7 + i * 3)) * 0.10
			var yaw := sin(float(layer * 5 + i * 11)) * 0.028
			transforms.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z)))
	var log_mesh := _log_mesh()
	# Цвет в вершинах: кора и светлые торцы, без текстуры — один материал на весь
	# MultiMesh (иначе SurfaceTool-меш рисуется белым по умолчанию).
	var log_material := StandardMaterial3D.new()
	log_material.vertex_color_use_as_albedo = true
	log_material.vertex_color_is_srgb = true
	log_material.roughness = 1.0
	log_mesh.surface_set_material(0, log_material)
	_stack_mm = MultiMesh.new()
	_stack_mm.transform_format = MultiMesh.TRANSFORM_3D
	_stack_mm.mesh = log_mesh
	_stack_mm.instance_count = TOTAL
	for i in transforms.size():
		_stack_mm.set_instance_transform(i, transforms[i])
	_stack_mm.visible_instance_count = 0
	var instance := MultiMeshInstance3D.new()
	instance.name = "StackLogs"
	instance.multimesh = _stack_mm
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	_label = Label3D.new()
	_label.name = "Counter"
	_label.font_size = 56
	_label.pixel_size = 0.0026
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.modulate = Color(1.0, 0.93, 0.76)
	_label.outline_size = 10
	_label.outline_modulate = Color(0.10, 0.07, 0.04)
	_label.position = Vector3(0.0, 3.25, 0.0)
	add_child(_label)


## Одно бревно вдоль оси X (длина 3.6 м, радиус ~0.25): тёмная тёплая кора с
## продольными рёбрами и полосами, тёмные наросты-сучки в тон коры, тёплый
## спил с двумя поднятыми годовыми кольцами и радиальной трещиной.
## Тот же стиль, что у пропа sawmill_log из завала.
func _log_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark_dark := Color(0.18, 0.145, 0.11)
	var bark_light := Color(0.35, 0.28, 0.20)
	var cut_ring := Color(0.47, 0.34, 0.20)
	var crack := Color(0.17, 0.115, 0.07)
	# Полудлина 1.78 и выпуклый спил (+0.018) дают длину ровно 3.6 м.
	var half := LOG_HALF - 0.02
	var basis := Basis(Vector3.BACK, PI * 0.5)
	# Кора: лёгкая конусность (комель толще) и 8 продольных рёбер-волн.
	var profile: Array = [
		Vector2(0.228, -half), Vector2(0.246, -half + 0.09), Vector2(0.252, -1.15),
		Vector2(0.240, -0.42), Vector2(0.246, 0.30), Vector2(0.252, 0.98),
		Vector2(0.250, half - 0.09), Vector2(0.236, half),
	]
	_fluted(st, profile, 20, 0.3, 8, 0.085,
		[0.25, 0.8, 1.0, 0.85, 1.0, 0.9, 0.75, 0.25], basis, Vector3.ZERO, BARK)
	# Продольные полосы коры: узкие тёмные и светлые валики вдоль ствола.
	for sp: Array in [
		[-1.15, 0.48, 38.0, 0.018, 0], [-0.72, 0.36, 132.0, 0.016, 1],
		[-0.08, 0.46, 250.0, 0.017, 0], [0.44, 0.30, 88.0, 0.015, 1],
		[0.86, 0.32, 305.0, 0.016, 0], [1.32, 0.24, 175.0, 0.016, 1],
	]:
		var a := deg_to_rad(float(sp[2]))
		var dir := Vector3(cos(a), 0.0, sin(a))
		var strip_basis := basis * Basis(dir, Vector3.UP, dir.cross(Vector3.UP))
		var strip_at := basis * (Vector3(0.0, float(sp[0]), 0.0) + dir * 0.2430)
		_ellipsoid(st, strip_at, Vector3(0.0075, float(sp[1]), float(sp[3])), 6, 3,
			strip_basis, bark_light if int(sp[4]) == 1 else bark_dark)
	# Сучки: тёмные короткие наросты в тон коры со светлым срезом на конце.
	for kn: Array in [
		[-1.20, 0.250, 46.0, 0.052], [-0.22, 0.243, 196.0, 0.046],
		[0.60, 0.249, 288.0, 0.058], [1.40, 0.250, 118.0, 0.048],
	]:
		var a := deg_to_rad(float(kn[2]))
		var dir := Vector3(cos(a), 0.0, sin(a))
		var kr := float(kn[3])
		var stub_basis := basis * Basis(Quaternion(Vector3.UP, dir))
		var stub_at := basis * (Vector3(0.0, float(kn[0]), 0.0) + dir * (float(kn[1]) - 0.040))
		_fluted(st, [Vector2(kr * 1.34, -0.05), Vector2(kr * 1.06, -0.016),
			Vector2(kr * 0.88, 0.018), Vector2(kr * 0.66, 0.038)], 8, 0.0, 4, 0.12,
			[0.0, 0.8, 0.9, 0.2], stub_basis, stub_at, BARK)
		_lathe(st, [Vector2(kr * 0.66, 0.038), Vector2(kr * 0.56, 0.046),
			Vector2(0.0, 0.050)], 8, 0.0, stub_basis, stub_at, bark_light)
	# Торцы: тёплый спил с фаской от коры, два поднятых годовых кольца и трещина.
	for end: float in [-1.0, 1.0]:
		var r := 0.228 if end < 0.0 else 0.236
		var end_basis := basis if end > 0.0 else basis * Basis(Vector3.RIGHT, PI)
		var end_at := basis * Vector3(0.0, end * half, 0.0)
		var face_r := r - 0.014
		_lathe(st, [Vector2(r, 0.0010), Vector2(face_r, 0.0150), Vector2(0.0, 0.0175)],
			14, 0.0, end_basis, end_at, CUT)
		for k: Array in [[0.70, 0.62], [0.36, 0.28]]:
			_lathe(st, [Vector2(face_r * float(k[0]), 0.0178),
				Vector2(face_r * float(k[1]), 0.0178)], 14, 0.0, end_basis, end_at, cut_ring)
		var ca := deg_to_rad(38.0 if end > 0.0 else 212.0)
		var cd := Vector3(cos(ca), 0.0, sin(ca))
		_ellipsoid(st, end_at + end_basis * (cd * face_r * 0.52 + Vector3(0.0, 0.0182, 0.0)),
			Vector3(face_r * 0.44, 0.0014, 0.0022), 8, 2,
			end_basis * Basis(cd, Vector3.UP, cd.cross(Vector3.UP)), crack)
	return st.commit()


## Точка и нормаль детали вращения с продольной волной (рёбра коры) вокруг Y.
func _flute_corner(p: Vector2, tangent: Vector2, slope: Vector2, w: float, a: float,
		phase: float, staves: int, depth: float, basis: Basis, origin: Vector3,
		nrm_basis: Basis) -> Array:
	var d := Vector3(sin(a), 0.0, cos(a))
	var e := Vector3(cos(a), 0.0, -sin(a))
	if p.x <= 0.00001 or w <= 0.00001:
		return [origin + basis * (d * p.x + Vector3.UP * p.y),
			(nrm_basis * (d * slope.x + Vector3.UP * slope.y)).normalized()]
	var wave := float(staves) * (a - phase)
	var m := 1.0 - depth * w * 0.5 * (1.0 - cos(wave))
	var dm := -depth * w * 0.5 * float(staves) * sin(wave)
	var local := d * (p.x * m * tangent.y) - e * (p.x * dm * tangent.y) \
		- Vector3.UP * (p.x * p.x * m * m * tangent.x)
	return [origin + basis * (d * (p.x * m) + Vector3.UP * p.y),
		(nrm_basis * local).normalized()]


## Деталь вращения с волнистым профилем (рёбра коры), цвет в вершинах.
func _fluted(st: SurfaceTool, profile: Array, segments: int, phase: float, staves: int,
		depth: float, weights: Array, basis: Basis, origin: Vector3, color: Color) -> void:
	var count := profile.size()
	var nrm_basis := basis.inverse().transposed()
	var tangents: Array[Vector2] = []
	var slopes: Array[Vector2] = []
	for i in count:
		var prev: Vector2 = profile[maxi(i - 1, 0)]
		var next: Vector2 = profile[mini(i + 1, count - 1)]
		var tangent := (next - prev).normalized()
		tangents.append(next - prev)
		slopes.append(Vector2(tangent.y, -tangent.x))
	for i in count - 1:
		var j := i + 1
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[j]
		var wp: float = float(weights[i]) if i < weights.size() else 1.0
		var wq: float = float(weights[j]) if j < weights.size() else 1.0
		for s in segments:
			var a0 := phase + TAU * float(s) / float(segments)
			var a1 := phase + TAU * float(s + 1) / float(segments)
			var c0 := _flute_corner(p, tangents[i], slopes[i], wp, a0, phase, staves, depth, basis, origin, nrm_basis)
			var c1 := _flute_corner(p, tangents[i], slopes[i], wp, a1, phase, staves, depth, basis, origin, nrm_basis)
			var c2 := _flute_corner(q, tangents[j], slopes[j], wq, a1, phase, staves, depth, basis, origin, nrm_basis)
			var c3 := _flute_corner(q, tangents[j], slopes[j], wq, a0, phase, staves, depth, basis, origin, nrm_basis)
			if p.x > 0.00001:
				_tri_smooth(st, c0[0], c0[1], c1[0], c1[1], c2[0], c2[1], color)
			if q.x > 0.00001:
				_tri_smooth(st, c0[0], c0[1], c2[0], c2[1], c3[0], c3[1], color)


## Гладкая деталь вращения по профилю (радиус, высота) вокруг Y, цвет в вершинах.
func _lathe(st: SurfaceTool, profile: Array, segments: int, phase: float, basis: Basis,
		origin: Vector3, color: Color) -> void:
	var count := profile.size()
	var nrm_basis := basis.inverse().transposed()
	var slopes: Array[Vector2] = []
	for i in count:
		var prev: Vector2 = profile[maxi(i - 1, 0)]
		var next: Vector2 = profile[mini(i + 1, count - 1)]
		var tangent := (next - prev).normalized()
		slopes.append(Vector2(tangent.y, -tangent.x))
	for i in count - 1:
		var j := i + 1
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[j]
		for s in segments:
			var a0 := phase + TAU * float(s) / float(segments)
			var a1 := phase + TAU * float(s + 1) / float(segments)
			var d0 := Vector3(sin(a0), 0.0, cos(a0))
			var d1 := Vector3(sin(a1), 0.0, cos(a1))
			var v0 := origin + basis * (d0 * p.x + Vector3.UP * p.y)
			var v1 := origin + basis * (d1 * p.x + Vector3.UP * p.y)
			var v2 := origin + basis * (d1 * q.x + Vector3.UP * q.y)
			var v3 := origin + basis * (d0 * q.x + Vector3.UP * q.y)
			var n0 := (nrm_basis * (d0 * slopes[i].x + Vector3.UP * slopes[i].y)).normalized()
			var n1 := (nrm_basis * (d1 * slopes[i].x + Vector3.UP * slopes[i].y)).normalized()
			var n2 := (nrm_basis * (d1 * slopes[j].x + Vector3.UP * slopes[j].y)).normalized()
			var n3 := (nrm_basis * (d0 * slopes[j].x + Vector3.UP * slopes[j].y)).normalized()
			if p.x > 0.00001:
				_tri_smooth(st, v0, n0, v1, n1, v2, n2, color)
			if q.x > 0.00001:
				_tri_smooth(st, v0, n0, v2, n2, v3, n3, color)


## Гладкий эллипсоид в SurfaceTool, цвет в вершинах (полоса коры, трещина).
func _ellipsoid(st: SurfaceTool, center: Vector3, radii: Vector3, segments: int,
		rings: int, basis: Basis, color: Color) -> void:
	var rows: Array = []
	for r in rings + 1:
		var phi := -PI * 0.5 + PI * float(r) / float(rings)
		var row: Array = []
		for s in segments:
			var theta := TAU * float(s) / float(segments)
			var unit := Vector3(cos(phi) * sin(theta), sin(phi), cos(phi) * cos(theta))
			row.append([center + basis * Vector3(unit.x * radii.x, unit.y * radii.y, unit.z * radii.z),
				(basis * Vector3(unit.x / radii.x, unit.y / radii.y, unit.z / radii.z)).normalized()])
		rows.append(row)
	for r in rings:
		for s in segments:
			var t := (s + 1) % segments
			var a: Array = rows[r][s]
			var b: Array = rows[r][t]
			var c: Array = rows[r + 1][t]
			var d: Array = rows[r + 1][s]
			_tri_smooth(st, a[0], a[1], b[0], b[1], c[0], c[1], color)
			_tri_smooth(st, a[0], a[1], c[0], c[1], d[0], d[1], color)


## Треугольник с плавными нормалями: лицевая сторона разворачивается по ним.
func _tri_smooth(st: SurfaceTool, a: Vector3, na: Vector3, b: Vector3, nb: Vector3,
		c: Vector3, nc: Vector3, color: Color) -> void:
	var face := (b - a).cross(c - a)
	if face.length_squared() < 1e-12:
		return
	if face.dot(na + nb + nc) > 0.0:
		var tb := b
		b = c
		c = tb
		var tn := nb
		nb = nc
		nc = tn
	for v: Array in [[a, na], [b, nb], [c, nc]]:
		st.set_color(color)
		st.set_normal(v[1] as Vector3)
		st.add_vertex(v[0] as Vector3)


func _refresh() -> void:
	var have := stored()
	if _stack_mm != null:
		# Визуально штабель — пирамида из 16 брёвен; излишек считает подпись.
		_stack_mm.visible_instance_count = mini(have, TOTAL)
	if _label != null:
		if is_cleared():
			_label.text = "Пилорама: брёвен %d" % have
		else:
			_label.text = "Штабель %d/%d" % [have, TOTAL]


func _on_state_changed(_topic: String) -> void:
	_refresh()


func get_prompt(_player: Node) -> String:
	var have := stored()
	if is_cleared():
		if have >= MAX_STORED:
			return "Штабель пилорамы полон: %d/%d" % [have, MAX_STORED]
		var has_logs := get_tree() != null \
			and ItemAccess.count_near(get_tree(), global_position, ITEM_ID) > 0
		if has_logs:
			return "[E] Сложить брёвна в штабель пилорамы (%d)" % have
		return "Штабель пилорамы: брёвен %d — принесите %s" % [have, ITEM_TITLE]
	if have >= TOTAL:
		return "Штабель полон — завал разобран"
	var tree := get_tree()
	if tree != null and ItemAccess.count_near(tree, global_position, ITEM_ID) > 0:
		return "[E] Сложить брёвна в штабель (%d/%d)" % [have, TOTAL]
	return "Штабель брёвен: %d/%d — принесите %s" % [have, TOTAL, ITEM_TITLE]


func interact(_player: Node) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var was_cleared := is_cleared()
	var goal := MAX_STORED if was_cleared else TOTAL
	var taken := 0
	while stored() < goal:
		if ItemAccess.consume_near(tree, global_position, ITEM_ID, 1) < 1:
			break
		WorldState.quest_flags[COUNT_FLAG] = stored() + 1
		taken += 1
	if taken <= 0:
		EventBus.notification.emit("Нужны брёвна: в руках, тачке или кузове рядом")
		return
	_refresh()
	if not was_cleared:
		EventBus.notification.emit("В штабель: +%d брёвен (%d/%d)" % [taken, stored(), TOTAL])
		if stored() >= TOTAL:
			_complete()
	else:
		EventBus.notification.emit("В штабель пилорамы: +%d (всего %d)" % [taken, stored()])


## Штабель полон: завал на въезде разобран, лесопилка открыта.
func _complete() -> void:
	# В штабеле ровно 16 брёвен (завал разобран) — с них и начинает пилорама.
	WorldState.quest_flags[COUNT_FLAG] = maxi(stored(), TOTAL)
	WorldState.quest_flags[StoryScript.FLAG_SAWMILL_CLEARED] = true
	# Лесопилка открывает чертёж парника (нужны улучшенные доски с пилорамы).
	WorldState.apply_intent({"action": "unlock_blueprint", "machine_id": "greenhouse"})
	EventBus.notification.emit("Завал разобран! Лесопилка открыта: пилорама, фургон и чертёж парника.")
	_refresh()
	EventBus.state_changed.emit(StoryScript.FLAG_SAWMILL_CLEARED)
