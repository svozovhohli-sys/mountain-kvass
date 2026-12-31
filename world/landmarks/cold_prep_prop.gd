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
			pos: Vector3, segments: int = 12) -> void:
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = r_bottom
		mesh.top_radius = r_top
		mesh.height = height
		mesh.radial_segments = segments
		mesh.rings = 1
		_tool(key, material).append_from(mesh, 0, Transform3D(Basis.IDENTITY, pos))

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
	var timber := _mat(Color(0.27, 0.19, 0.12), 0.9)
	var plank := _mat(Color(0.46, 0.31, 0.17), 0.9)
	var hemp := _mat(Color(0.52, 0.45, 0.33), 1.0)
	var rule := _mat(Color(0.66, 0.50, 0.19), 0.85)
	var tar := _mat(Color(0.10, 0.08, 0.07), 0.35)
	var iron := _mat(Color(0.37, 0.37, 0.35), 0.55, 0.25)

	# Каркас-леса у стены: стойки, перекладина, подкосы, пятки; на правой стойке
	# закреплено жёлтое правило-маяк (две вязки пенькой), под перекладиной — отвес.
	_frame = Node3D.new()
	_frame.name = "Frame"
	add_child(_frame)
	var f := _Batch.new()
	f.box("timber", timber, Vector3(0.12, 2.0, 0.12), Vector3(-0.85, 1.0, 0.0))
	f.box("timber", timber, Vector3(0.12, 2.0, 0.12), Vector3(0.85, 1.0, 0.0))
	f.box("timber", timber, Vector3(1.85, 0.10, 0.10), Vector3(0.0, 1.95, 0.0))
	for side: float in [-1.0, 1.0]:
		f.box("timber", timber, Vector3(0.24, 0.06, 0.34), Vector3(side * 0.85, 0.03, 0.02))
		f.box("timber", timber, Vector3(0.07, 0.42, 0.07), Vector3(side * 0.66, 1.74, 0.0),
			Vector3(0.0, 0.0, side * 45.0))
	f.box("rule", rule, Vector3(0.085, 1.72, 0.05), Vector3(0.85, 1.02, 0.09))
	for ly: float in [0.55, 1.50]:
		f.box("hemp", hemp, Vector3(0.19, 0.055, 0.20), Vector3(0.85, ly, 0.035))
	f.box("hemp", hemp, Vector3(0.016, 0.46, 0.016), Vector3(0.48, 1.67, 0.11))
	f.cyl("iron", iron, 0.038, 0.10, Vector3(0.48, 1.385, 0.11))
	f.tapered("iron", iron, 0.0, 0.038, 0.07, Vector3(0.48, 1.30, 0.11), 10)
	f.commit(_frame)

	# Утеплено: ряд досок, прижимные планки и пакля в щелях.
	_done = Node3D.new()
	_done.name = "Insulated"
	_frame.add_child(_done)
	var d := _Batch.new()
	for i in 4:
		d.box("plank", plank, Vector3(1.55, 0.30, 0.06), Vector3(0.0, 0.25 + float(i) * 0.38, 0.06))
	for cy: float in [0.44, 1.20]:
		d.box("hemp", hemp, Vector3(1.56, 0.045, 0.09), Vector3(0.0, cy, 0.09))
		d.box("hemp", hemp, Vector3(0.46, 0.06, 0.095), Vector3(-0.44, cy + 0.008, 0.095))
		d.box("hemp", hemp, Vector3(0.34, 0.055, 0.095), Vector3(0.52, cy - 0.006, 0.095))
	for bx: float in [-0.50, 0.50]:
		d.box("timber", timber, Vector3(0.08, 1.50, 0.035), Vector3(bx, 0.81, 0.105))
	d.commit(_done)

	# Сезон холода: стопка досок, рулоны пакли, моток верёвки, ведро с мастикой
	# и палкой, мастерок и брезентовые рукавицы.
	_pending = Node3D.new()
	_pending.name = "Materials"
	_frame.add_child(_pending)
	var p := _Batch.new()
	var yaws := [2.5, -2.0, 1.5, -1.0]
	for i in 4:
		p.box("plank", plank, Vector3(1.10, 0.07, 0.30), Vector3(-0.30, 0.035 + float(i) * 0.075, 0.42),
			Vector3(0.0, deg_to_rad(float(yaws[i])), 0.0))
	for rz: float in [0.37, 0.585]:
		p.cyl("hemp", hemp, 0.105, 0.36, Vector3(0.76, 0.105, rz), Vector3(0.0, 0.0, PI * 0.5))
		p.cyl("rule", rule, 0.109, 0.07, Vector3(0.76, 0.105, rz), Vector3(0.0, 0.0, PI * 0.5))
	p.cyl("hemp", hemp, 0.10, 0.04, Vector3(-0.50, 0.315, 0.42))
	p.cyl("hemp", hemp, 0.092, 0.04, Vector3(-0.49, 0.355, 0.415))
	p.cyl("hemp", hemp, 0.084, 0.035, Vector3(-0.50, 0.392, 0.42))
	p.tapered("iron", iron, 0.105, 0.135, 0.26, Vector3(0.44, 0.13, 0.57))
	p.cyl("iron", iron, 0.14, 0.022, Vector3(0.44, 0.262, 0.57))
	p.cyl("tar", tar, 0.118, 0.03, Vector3(0.44, 0.252, 0.57))
	p.box("plank", plank, Vector3(0.028, 0.46, 0.028), Vector3(0.47, 0.39, 0.55), Vector3(0.20, 0.0, -0.17))
	p.box("plank", plank, Vector3(0.045, 0.045, 0.13), Vector3(-0.06, 0.335, 0.34))
	p.box("iron", iron, Vector3(0.024, 0.024, 0.11), Vector3(-0.06, 0.318, 0.43))
	p.box("iron", iron, Vector3(0.11, 0.014, 0.22), Vector3(-0.06, 0.306, 0.58))
	for i in 2:
		var mx := 0.07 + 0.09 * float(i)
		var mz := 0.43 + 0.05 * float(i)
		var yaw := deg_to_rad(18.0 - 40.0 * float(i))
		p.box("rule", rule, Vector3(0.10, 0.045, 0.17), Vector3(mx, 0.318, mz), Vector3(0.0, yaw, 0.0))
		p.box("rule", rule, Vector3(0.042, 0.042, 0.075), Vector3(mx - 0.055, 0.318, mz + 0.035),
			Vector3(0.0, yaw, 0.0))
	p.commit(_pending)

	_sign = Label3D.new()
	_sign.name = "Sign"
	_sign.font_size = 48
	_sign.pixel_size = 0.004
	_sign.outline_size = 8
	_sign.modulate = Color(1.0, 0.94, 0.80)
	_sign.outline_modulate = Color(0.10, 0.07, 0.04)
	_sign.position = Vector3(0.0, 2.22, 0.05)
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
