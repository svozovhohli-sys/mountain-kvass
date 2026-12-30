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

const BARK := Color(0.46, 0.30, 0.17)
const CUT := Color(0.84, 0.70, 0.46)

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


## Одно бревно вдоль оси X (длина 3.6 м, радиус ~0.25): кора с лёгкой
## конусностью и чередованием тона граней, светлые торцы с годовыми кольцами.
## Тот же силуэт, что у пропа sawmill_log из завала.
func _log_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 12
	var cut_dark := CUT.darkened(0.15)
	var xs := [-LOG_HALF, -0.9, 0.0, 0.9, LOG_HALF]
	var radii: Array[float] = []
	for x in xs:
		var t := (float(x) + LOG_HALF) / (2.0 * LOG_HALF)
		radii.append(lerpf(0.232, 0.262, t) + 0.004 * sin(t * PI * 3.0))
	# Кора: пояса вдоль бревна, нормали радиальные — ствол круглый.
	for s in sides:
		var a0 := TAU * float(s) / float(sides)
		var a1 := TAU * float(s + 1) / float(sides)
		var n0 := Vector3(0.0, cos(a0), sin(a0))
		var n1 := Vector3(0.0, cos(a1), sin(a1))
		var tone := 0.86 + 0.14 * absf(sin(float(s) * 2.3 + 0.7))
		var col := Color(BARK.r * tone, BARK.g * tone, BARK.b * tone)
		for j in xs.size() - 1:
			var xa: float = xs[j]
			var xb: float = xs[j + 1]
			var ra: float = radii[j]
			var rb: float = radii[j + 1]
			var a := Vector3(xa, cos(a0) * ra, sin(a0) * ra)
			var b := Vector3(xa, cos(a1) * ra, sin(a1) * ra)
			var c := Vector3(xb, cos(a1) * rb, sin(a1) * rb)
			var d := Vector3(xb, cos(a0) * rb, sin(a0) * rb)
			_tri_smooth(st, a, n0, b, n1, c, n1, col)
			_tri_smooth(st, a, n0, c, n1, d, n0, col)
	# Торцы: кольца-годовые круги (светлый / чуть темнее) от центра к коре.
	var cut_rings := [0.0, 0.24, 0.30, 0.50, 0.56, 0.76, 0.82, 0.95, 1.0]
	for end: float in [-1.0, 1.0]:
		var x_end := LOG_HALF * end
		var n_end := Vector3(end, 0.0, 0.0)
		var r_end: float = radii[0] if end < 0.0 else radii[radii.size() - 1]
		for k in cut_rings.size() - 1:
			var r0: float = r_end * float(cut_rings[k])
			var r1: float = r_end * float(cut_rings[k + 1])
			var col := CUT if k % 2 == 0 else cut_dark
			for s in sides:
				var a0 := TAU * float(s) / float(sides)
				var a1 := TAU * float(s + 1) / float(sides)
				var p00 := Vector3(x_end, cos(a0) * r0, sin(a0) * r0)
				var p01 := Vector3(x_end, cos(a1) * r0, sin(a1) * r0)
				var p10 := Vector3(x_end, cos(a0) * r1, sin(a0) * r1)
				var p11 := Vector3(x_end, cos(a1) * r1, sin(a1) * r1)
				_tri_smooth(st, p00, n_end, p10, n_end, p11, n_end, col)
				_tri_smooth(st, p00, n_end, p11, n_end, p01, n_end, col)
	return st.commit()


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
