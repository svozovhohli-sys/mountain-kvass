extends InteractableBase
## Утепление мастерской (конец Акта II → «Холодные ветра»): щит у сарая.
## Холод приходит после разбора завала на лесопилке (StoryQuests.cold_season):
## пока мастерская не утеплена, брожение в бочке вялое (см.
## BarrelStation.ferment). [E] тратит 4 доски, 2 ткани и 2 верёвки и ставит
## `cold_prep_done` — холод больше не мешает, а условие закрытия Акта II
## выполнено (вместе с 50 000 ₽ выплат и разобранным завалом).
##
## Виден после разбора завала и после утепления (как напоминание, что сделано).

const StoryQuestsScript := preload("res://core/story_quests.gd")
const NODE_GROUP := "cold_prep"

var _frame: Node3D
var _done: Node3D
var _pending: Node3D
var _sign: Label3D


func _ready() -> void:
	super._ready()
	add_to_group(NODE_GROUP)
	_build_collision()
	_build_visual()
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(_refresh)
	_refresh()


func _build_collision() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.7, 1.9, 0.5)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 0.95, 0.0)
	add_child(collision)


func _mat(color: Color, roughness: float = 0.9, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


## Накопитель геометрии визуала: один SurfaceTool на материал, на выходе один
## MeshInstance3D на материал внутри узла состояния (1 материал = 1 draw call).
class _Batch:
	var tools: Dictionary = {}
	var mats: Dictionary = {}
	var _box: BoxMesh
	var _cyl: CylinderMesh
	var _ball: SphereMesh

	func _tool(key: String, material: Material) -> SurfaceTool:
		if not tools.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[key] = st
			mats[key] = material
		return tools[key]

	func box(key: String, material: Material, size: Vector3, pos: Vector3,
			rot: Vector3 = Vector3.ZERO) -> void:
		if _box == null:
			_box = BoxMesh.new()
			_box.size = Vector3.ONE
		var xf := Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos)
		_tool(key, material).append_from(_box, 0, xf)

	func cyl(key: String, material: Material, radius: float, height: float, pos: Vector3,
			rot: Vector3 = Vector3.ZERO) -> void:
		if _cyl == null:
			_cyl = CylinderMesh.new()
			_cyl.top_radius = 1.0
			_cyl.bottom_radius = 1.0
			_cyl.height = 1.0
			_cyl.radial_segments = 12
			_cyl.rings = 1
		var xf := Transform3D(Basis.from_euler(rot) * Basis.from_scale(Vector3(radius, height, radius)), pos)
		_tool(key, material).append_from(_cyl, 0, xf)

	func tapered(key: String, material: Material, r_bottom: float, r_top: float, height: float,
			pos: Vector3, rot: Vector3 = Vector3.ZERO, segments: int = 12) -> void:
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = r_bottom
		mesh.top_radius = r_top
		mesh.height = height
		mesh.radial_segments = segments
		mesh.rings = 1
		_tool(key, material).append_from(mesh, 0, Transform3D(Basis.from_euler(rot), pos))

	func ball(key: String, material: Material, radii: Vector3, pos: Vector3,
			rot: Vector3 = Vector3.ZERO) -> void:
		if _ball == null:
			_ball = SphereMesh.new()
			_ball.radius = 1.0
			_ball.height = 2.0
			_ball.radial_segments = 10
			_ball.rings = 5
		var xf := Transform3D(Basis.from_euler(rot) * Basis.from_scale(radii), pos)
		_tool(key, material).append_from(_ball, 0, xf)

	## Тело вращения вокруг оси Y с поворотом rot (как KvassModels.Builder.lathe,
	## но в общий батч материала): profile — точки (радиус, высота).
	func lathe(key: String, material: Material, profile: Array, pos: Vector3,
			rot: Vector3 = Vector3.ZERO, segments: int = 12,
			cap_bottom: bool = true, cap_top: bool = true) -> void:
		var st := _tool(key, material)
		var basis := Basis.from_euler(rot)
		for s in segments:
			var a0 := TAU * float(s) / float(segments)
			var a1 := TAU * float(s + 1) / float(segments)
			var d0 := Vector3(sin(a0), 0.0, cos(a0))
			var d1 := Vector3(sin(a1), 0.0, cos(a1))
			for i in profile.size() - 1:
				var p: Vector2 = profile[i]
				var q: Vector2 = profile[i + 1]
				var slope := Vector2(q.y - p.y, p.x - q.x).normalized()
				var n0 := basis * (d0 * slope.x + Vector3.UP * slope.y)
				var n1 := basis * (d1 * slope.x + Vector3.UP * slope.y)
				var v0 := pos + basis * (d0 * p.x + Vector3.UP * p.y)
				var v1 := pos + basis * (d1 * p.x + Vector3.UP * p.y)
				var v2 := pos + basis * (d1 * q.x + Vector3.UP * q.y)
				var v3 := pos + basis * (d0 * q.x + Vector3.UP * q.y)
				_tri(st, v0, v1, v2, n0, n1, n1)
				_tri(st, v0, v2, v3, n0, n1, n0)
			for cap: int in [0, 1]:
				if (cap == 0 and not cap_bottom) or (cap == 1 and not cap_top):
					continue
				var e: Vector2 = profile[0] if cap == 0 else profile[profile.size() - 1]
				var n := basis * (Vector3.DOWN if cap == 0 else Vector3.UP)
				var mid := pos + basis * (Vector3.UP * e.y)
				_tri(st, mid, mid + basis * (d0 * e.x), mid + basis * (d1 * e.x), n, n, n)

	func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
			na: Vector3, nb: Vector3, nc: Vector3) -> void:
		var face := (b - a).cross(c - a)
		if face.length_squared() < 1e-12:
			return
		if face.dot(na + nb + nc) > 0.0:
			st.set_normal(na)
			st.add_vertex(a)
			st.set_normal(nc)
			st.add_vertex(c)
			st.set_normal(nb)
			st.add_vertex(b)
		else:
			st.set_normal(na)
			st.add_vertex(a)
			st.set_normal(nb)
			st.add_vertex(b)
			st.set_normal(nc)
			st.add_vertex(c)

	func commit(parent: Node3D) -> void:
		for key: String in tools:
			var tool: SurfaceTool = tools[key]
			tool.set_material(mats[key])
			var instance := MeshInstance3D.new()
			instance.name = key
			instance.mesh = tool.commit()
			parent.add_child(instance)


func _build_visual() -> void:
	# Карточка зовёт _build_visual до add_child, а _ready — ещё раз: второй вызов пропускаем.
	if _frame != null:
		return
	# Тёплая палитра: тёмное дерево каркаса, доски, пакля/лён, охра правила,
	# дёготь и металл инструмента — без кипенно-белых материалов.
	var timber := _mat(Color(0.25, 0.17, 0.10), 0.9)
	var plank := _mat(Color(0.42, 0.285, 0.155), 0.9)
	var hemp := _mat(Color(0.60, 0.53, 0.38), 1.0)
	var rule := _mat(Color(0.72, 0.54, 0.17), 0.75)
	var tar := _mat(Color(0.09, 0.08, 0.07), 0.35)
	var iron := _mat(Color(0.34, 0.35, 0.36), 0.5, 0.45)

	# Каркас-леса у стены: стойки на пятках, верхняя перекладина с подкосами,
	# две горизонтальные направляющие под доски. На правой стойке — жёлтое
	# правило-маяк с зажимами и мерными штрихами, под перекладиной — отвес.
	_frame = Node3D.new()
	_frame.name = "Frame"
	add_child(_frame)
	var f := _Batch.new()
	for side: float in [-1.0, 1.0]:
		f.box("timber", timber, Vector3(0.11, 2.02, 0.11), Vector3(side * 0.85, 1.01, 0.10))
		f.box("timber", timber, Vector3(0.28, 0.07, 0.38), Vector3(side * 0.85, 0.035, 0.10))
		f.box("timber", timber, Vector3(0.065, 0.48, 0.065), Vector3(side * 0.635, 1.80, 0.10),
			Vector3(0.0, 0.0, side * 45.0))
	f.box("timber", timber, Vector3(1.96, 0.12, 0.12), Vector3(0.0, 2.02, 0.10))
	# Направляющие под доски (видны, пока стена не обшита).
	for gy: float in [0.58, 1.40]:
		f.box("timber", timber, Vector3(1.62, 0.07, 0.055), Vector3(0.0, gy, -0.02))
	# Жёлтое правило на правой стойке + мерные штрихи.
	f.box("rule", rule, Vector3(0.09, 1.74, 0.045), Vector3(0.85, 1.06, 0.19))
	for i in 12:
		var ty := 0.34 + 0.14 * float(i)
		var long_tick := i % 4 == 0
		f.box("iron", iron, Vector3(0.055 if long_tick else 0.032, 0.012, 0.006),
			Vector3(0.848, ty, 0.216))
	# Зажимы правила: пакля вокруг стойки, железные прижимы и винт с рукояткой.
	for ly: float in [0.55, 1.55]:
		f.box("hemp", hemp, Vector3(0.165, 0.085, 0.15), Vector3(0.85, ly, 0.145))
		f.box("iron", iron, Vector3(0.20, 0.03, 0.09), Vector3(0.85, ly + 0.072, 0.185))
		f.box("iron", iron, Vector3(0.20, 0.03, 0.09), Vector3(0.85, ly - 0.072, 0.185))
		f.box("iron", iron, Vector3(0.022, 0.20, 0.022), Vector3(0.94, ly, 0.185))
		f.box("iron", iron, Vector3(0.02, 0.02, 0.11), Vector3(0.94, ly, 0.185))
	# Отвес: пеньковая нить, узел, железный груз с остриём.
	f.box("hemp", hemp, Vector3(0.016, 0.52, 0.016), Vector3(0.40, 1.70, 0.12))
	f.box("hemp", hemp, Vector3(0.05, 0.045, 0.05), Vector3(0.40, 1.935, 0.12))
	f.cyl("iron", iron, 0.045, 0.06, Vector3(0.40, 1.445, 0.12))
	f.tapered("iron", iron, 0.0, 0.045, 0.10, Vector3(0.40, 1.365, 0.12))
	f.commit(_frame)

	# Утеплено: ряд досок внахлёст, прижимные планки с гвоздями, пакля в щелях,
	# нижняя обвязка и верхний нащельник.
	_done = Node3D.new()
	_done.name = "Insulated"
	_frame.add_child(_done)
	var d := _Batch.new()
	d.box("timber", timber, Vector3(1.74, 0.08, 0.10), Vector3(0.0, 0.075, 0.015))
	d.box("timber", timber, Vector3(1.70, 0.07, 0.09), Vector3(0.0, 1.66, 0.015))
	var row_dx := [0.012, -0.01, 0.014, -0.012, 0.008]
	var row_dz := [0.0, 0.004, -0.003, 0.005, -0.002]
	for i in 5:
		d.box("plank", plank, Vector3(1.58, 0.285, 0.055),
			Vector3(float(row_dx[i]), 0.2575 + float(i) * 0.302, 0.015 + float(row_dz[i])))
	for bx: float in [-0.50, 0.50]:
		d.box("timber", timber, Vector3(0.075, 1.50, 0.028), Vector3(bx, 0.86, 0.056))
		for i in 5:
			var ny := 0.2575 + float(i) * 0.302
			for nx: float in [-0.018, 0.018]:
				d.cyl("iron", iron, 0.013, 0.016, Vector3(bx + nx, ny, 0.072), Vector3(PI * 0.5, 0.0, 0.0))
	# Пакля, выбитая из щелей между досками (рваные пряди разной длины).
	var caulk := [
		[0.4085, -0.44, 0.40, 0.03], [0.4085, 0.12, 0.32, -0.05], [0.4085, 0.54, 0.28, 0.02],
		[0.7105, -0.58, 0.26, -0.03], [0.7105, -0.18, 0.42, 0.02], [0.7105, 0.42, 0.36, -0.03],
		[0.7105, 0.70, 0.12, 0.02],
		[1.0125, -0.52, 0.34, 0.02], [1.0125, -0.08, 0.26, -0.03], [1.0125, 0.36, 0.40, 0.03],
		[1.0125, 0.70, 0.10, -0.02],
		[1.3145, -0.36, 0.42, -0.02], [1.3145, 0.20, 0.34, 0.03], [1.3145, 0.62, 0.24, -0.03],
	]
	for c: Array in caulk:
		d.box("hemp", hemp, Vector3(float(c[2]), 0.038, 0.05),
			Vector3(float(c[1]), float(c[0]), 0.048), Vector3(0.0, 0.0, float(c[3])))
	d.commit(_done)

	# Сезон холода: стопка досок, рулоны утеплителя, бухта пеньки, ведро с мастикой
	# и кистью, молоток, скобы в жестянке, рулетка и брезентовые рукавицы.
	_pending = Node3D.new()
	_pending.name = "Materials"
	_frame.add_child(_pending)
	var p := _Batch.new()
	var yaws := [3.0, -2.0, 2.0, -1.0]
	var sx := [-0.02, 0.02, -0.01, 0.015]
	for i in 4:
		p.box("plank", plank, Vector3(1.02, 0.062, 0.27),
			Vector3(-0.34 + float(sx[i]), 0.031 + float(i) * 0.066, 0.40),
			Vector3(0.0, deg_to_rad(float(yaws[i])), 0.0))
	# Рулоны утеплителя: два внизу, один сверху, перевязаны жёлтой лентой.
	var roll_x := 0.74
	var roll_axis := Vector3(0.0, 0.0, PI * 0.5)
	for rz: float in [0.33, 0.56]:
		p.cyl("hemp", hemp, 0.10, 0.36, Vector3(roll_x, 0.105, rz), roll_axis)
		for ox: float in [-0.085, 0.085]:
			p.cyl("rule", rule, 0.104, 0.045, Vector3(roll_x + ox, 0.105, rz), roll_axis)
	p.cyl("hemp", hemp, 0.10, 0.36, Vector3(roll_x, 0.272, 0.445), roll_axis)
	for ox: float in [-0.085, 0.085]:
		p.cyl("rule", rule, 0.104, 0.045, Vector3(roll_x + ox, 0.272, 0.445), roll_axis)
	# Бухта пеньковой верёвки на стопке досок.
	for k in 3:
		p.cyl("hemp", hemp, 0.095 - 0.006 * float(k), 0.04,
			Vector3(-0.58 + 0.004 * float(k), 0.282 + float(k) * 0.04, 0.40))
	# Ведро с мастикой и кистью.
	var bucket := Vector3(0.40, 0.0, 0.42)
	p.tapered("iron", iron, 0.105, 0.14, 0.28, bucket + Vector3(0.0, 0.14, 0.0))
	p.cyl("iron", iron, 0.148, 0.026, bucket + Vector3(0.0, 0.283, 0.0))
	p.cyl("tar", tar, 0.126, 0.022, bucket + Vector3(0.0, 0.27, 0.0))
	for side: float in [-1.0, 1.0]:
		p.box("iron", iron, Vector3(0.016, 0.18, 0.016), bucket + Vector3(side * 0.11, 0.38, -0.02),
			Vector3(0.0, 0.0, side * 0.32))
	p.box("iron", iron, Vector3(0.224, 0.016, 0.016), bucket + Vector3(0.0, 0.463, -0.02))
	# Кисть в ведре: рукоять наружу, обмакнутая щетина и потёк мастики по борту.
	p.box("plank", plank, Vector3(0.026, 0.50, 0.026), Vector3(0.44, 0.42, 0.39),
		Vector3(0.16, 0.0, -0.24))
	p.box("tar", tar, Vector3(0.09, 0.11, 0.05), Vector3(0.385, 0.30, 0.435), Vector3(0.16, 0.0, -0.24))
	p.box("tar", tar, Vector3(0.034, 0.11, 0.012), Vector3(0.455, 0.215, 0.565))
	# Молоток на стопке досок (рукоять вдоль Z, боёк поперёк).
	var hyaw := deg_to_rad(24.0)
	var hdir := Vector3(sin(hyaw), 0.0, cos(hyaw))
	var hpos := Vector3(0.035, 0.293, 0.40)
	p.box("plank", plank, Vector3(0.026, 0.03, 0.26), hpos, Vector3(0.0, hyaw, 0.0))
	var head_pos := hpos + hdir * 0.115
	p.box("iron", iron, Vector3(0.115, 0.042, 0.048), head_pos, Vector3(0.0, hyaw, 0.0))
	p.box("iron", iron, Vector3(0.03, 0.036, 0.06), head_pos + hdir * 0.028, Vector3(0.35, hyaw, 0.0))
	# Жестянка со скобами и три скобы стоймя.
	p.box("iron", iron, Vector3(0.11, 0.035, 0.09), Vector3(-0.09, 0.278, 0.33),
		Vector3(0.0, deg_to_rad(14.0), 0.0))
	for k in 3:
		var st_yaw := deg_to_rad(-8.0 + 11.0 * float(k))
		var sp := Vector3(-0.09 + 0.032 * float(k) - 0.02, 0.282, 0.385 + 0.008 * float(k))
		var sdir := Vector3(cos(st_yaw), 0.0, sin(st_yaw))
		p.box("iron", iron, Vector3(0.011, 0.05, 0.011), sp + Vector3(-0.017, 0.0, 0.0),
			Vector3(-0.2, 0.0, 0.0))
		p.box("iron", iron, Vector3(0.011, 0.05, 0.011), sp + Vector3(0.017, 0.0, 0.0),
			Vector3(-0.2, 0.0, 0.0))
		p.box("iron", iron, Vector3(0.045, 0.011, 0.011), sp + Vector3(0.0, 0.025, -0.005))
	# Рулетка: жёлтый корпус, клипса и выдвинутая лента с крючком.
	var tyaw := deg_to_rad(-22.0)
	var tp := Vector3(-0.075, 0.284, 0.475)
	p.box("rule", rule, Vector3(0.10, 0.044, 0.12), tp, Vector3(0.0, tyaw, 0.0))
	p.box("iron", iron, Vector3(0.035, 0.048, 0.016), tp + Vector3(0.03, 0.004, -0.058),
		Vector3(0.0, tyaw, 0.0))
	var tdir := Vector3(-sin(tyaw), 0.0, cos(tyaw))
	p.box("rule", rule, Vector3(0.03, 0.006, 0.13), tp + tdir * 0.115 + Vector3(0.0, -0.024, 0.0),
		Vector3(0.0, tyaw, 0.0))
	p.box("iron", iron, Vector3(0.03, 0.02, 0.012), tp + tdir * 0.178 + Vector3(0.0, -0.02, 0.0),
		Vector3(0.0, tyaw, 0.0))
	# Рукавицы: две брезентовые варежки с большим пальцем и крагой.
	var gloves := [[-0.36, 0.33, 0.35], [-0.27, 0.46, -0.3]]
	for g: Array in gloves:
		var gp := Vector3(float(g[0]), 0.268, float(g[1]))
		var gy: float = float(g[2])
		var gdir := Vector3(sin(gy), 0.0, cos(gy))
		var gside := Vector3(cos(gy), 0.0, -sin(gy))
		p.box("hemp", hemp, Vector3(0.085, 0.04, 0.125), gp, Vector3(0.0, gy, 0.0))
		p.box("hemp", hemp, Vector3(0.036, 0.036, 0.06), gp + gside * 0.055 + gdir * 0.012,
			Vector3(0.0, gy + 0.45, 0.0))
		p.box("hemp", hemp, Vector3(0.092, 0.05, 0.04), gp - gdir * 0.085, Vector3(0.0, gy, 0.0))
	p.commit(_pending)

	_sign = Label3D.new()
	_sign.name = "Sign"
	_sign.font_size = 44
	_sign.pixel_size = 0.0038
	_sign.outline_size = 8
	_sign.modulate = Color(1.0, 0.94, 0.80)
	_sign.outline_modulate = Color(0.10, 0.07, 0.04)
	_sign.position = Vector3(0.0, 2.14, 0.24)
	_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_frame.add_child(_sign)


func _on_state_changed(_topic: String) -> void:
	_refresh()


func _refresh() -> void:
	var act3 := StoryQuestsScript.cold_season()
	var done := bool(WorldState.quest_flags.get("cold_prep_done", false))
	visible = act3 or done
	_frame.visible = true
	_done.visible = done
	_pending.visible = act3 and not done
	_sign.text = "Утеплено" if done else "Утеплиться"


func get_prompt(_player: Node) -> String:
	if not visible:
		return ""
	if bool(WorldState.quest_flags.get("cold_prep_done", false)):
		return ""
	return "[E] Утеплиться — 4 доски, 2 ткани, 2 верёвки"


func interact(_player: Node) -> void:
	if not visible or bool(WorldState.quest_flags.get("cold_prep_done", false)):
		return
	var tree := get_tree()
	var missing := StoryQuestsScript.missing_text(tree, global_position, StoryQuestsScript.COLD_COST)
	var result: Dictionary = StoryQuestsScript.insulate(tree, global_position)
	if not bool(result.get("ok", false)):
		if String(result.get("error", "")) == "not_enough":
			EventBus.notification.emit("Для утепления не хватает: %s" % missing)
		return
	_refresh()
