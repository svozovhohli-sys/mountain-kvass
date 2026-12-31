extends InteractableBase
## Редкий горный сбор (личный квест Нины, Акт III): три растения в долине.
## Видно только когда квест начат и растение ещё не собрано; [E] ставит флаг.

const StoryQuestsScript := preload("res://core/story_quests.gd")
const NODE_GROUP := "rare_herb"

@export var herb_index: int = 0

var _visual: Node3D


func _ready() -> void:
	super._ready()
	add_to_group(NODE_GROUP)
	_build_collision()
	_build_visual()
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(_refresh)
	_refresh()


func _build_collision() -> void:
	var shape := CylinderShape3D.new()
	shape.radius = 0.45
	shape.height = 0.9
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 0.45, 0.0)
	add_child(collision)


func _mat(color: Color, emission: Color = Color(0, 0, 0)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if emission != Color(0, 0, 0):
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = 0.5
	return m


func _build_visual() -> void:
	if _visual != null:
		return
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	# Два материала на весь кустик: зелень (стебли/листья, цвет вершинный) и соцветия.
	var leaf := _mat(Color(1.0, 1.0, 1.0))
	leaf.vertex_color_use_as_albedo = true
	leaf.vertex_color_is_srgb = true
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf.roughness = 0.85
	leaf.metallic_specular = 0.12
	var blossom_colors := [Color(0.72, 0.46, 0.74), Color(0.86, 0.68, 0.24), Color(0.62, 0.42, 0.78)]
	var bc: Color = blossom_colors[clampi(herb_index, 0, 2)]
	var blossom := _mat(Color(1.0, 1.0, 1.0), bc.darkened(0.45))
	blossom.vertex_color_use_as_albedo = true
	blossom.vertex_color_is_srgb = true
	blossom.cull_mode = BaseMaterial3D.CULL_DISABLED
	blossom.roughness = 0.8
	blossom.metallic_specular = 0.12
	blossom.emission_energy_multiplier = 0.2
	var tri := func(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3,
			ca: Color, cb: Color, cc: Color) -> void:
		tool.set_normal(n)
		tool.set_color(ca)
		tool.add_vertex(a)
		tool.set_color(cb)
		tool.add_vertex(b)
		tool.set_color(cc)
		tool.add_vertex(c)
	var quad := func(tool: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
			n: Vector3, c0: Color, c1: Color, c2: Color, c3: Color) -> void:
		tri.call(tool, p0, p1, p2, n, c0, c1, c2)
		tri.call(tool, p0, p2, p3, n, c0, c2, c3)
	var c_stem := Color(0.15, 0.18, 0.09)
	var c_stem_t := Color(0.22, 0.26, 0.12)
	var c_leaf := Color(0.08, 0.18, 0.08)
	var c_leaf_t := Color(0.20, 0.30, 0.13)
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Кустик чабреца: девять тонких стеблей-веточек, расходящихся подушкой.
	var leans := [0.20, 0.44, 0.30, 0.48, 0.24, 0.42, 0.34, 0.46, 0.28]
	var lens := [0.25, 0.30, 0.33, 0.27, 0.31, 0.28, 0.32, 0.26, 0.30]
	var tops: Array = []
	for i in 9:
		var az := float(i) * 2.399 + 0.35
		var lean: float = leans[i]
		var slen: float = lens[i]
		var out := Vector3(sin(az), 0.0, cos(az))
		var root := out * 0.025 + Vector3(0.0, 0.02, 0.0)
		var axis := (out * sin(lean) + Vector3.UP * cos(lean)).normalized()
		var u := Vector3(-out.z, 0.0, out.x)
		var v := axis.cross(u).normalized()
		var top := root + axis * slen
		tops.append([top, az, axis])
		# Стебель — тонкая сужающаяся четырёхгранная трубочка.
		for k in 4:
			var a0 := PI * 0.5 * float(k) + 0.4
			var a1 := a0 + PI * 0.5
			var d0 := u * cos(a0) + v * sin(a0)
			var d1 := u * cos(a1) + v * sin(a1)
			quad.call(st, root + d0 * 0.005, root + d1 * 0.005, top + d1 * 0.0025,
				top + d0 * 0.0025, (d0 + d1).normalized(), c_stem, c_stem, c_stem_t, c_stem_t)
		# Листья: пять пар мелких узких листочков вдоль стебля.
		for j in 5:
			var f := 0.16 + 0.185 * float(j)
			var p := root + axis * (slen * f)
			for sgn: float in [-1.0, 1.0]:
				var laz := az + sgn * 1.2 + 0.7 * float(j) + 0.25 * float(i % 2)
				var lout := Vector3(sin(laz), 0.0, cos(laz))
				var ldir := (lout * 0.85 + Vector3.UP * (0.34 + 0.07 * float(j))).normalized()
				var lside := Vector3(-lout.z, 0.0, lout.x)
				var llen := 0.030 + 0.008 * float((i + j) % 2)
				var lb := p + lout * 0.004
				var lt := lb + ldir * llen
				var lm := lb + ldir * (llen * 0.55)
				var ln := ldir.cross(lside).normalized()
				if ln.y < 0.0:
					ln = -ln
				var c_mid := c_leaf.lerp(c_leaf_t, 0.5)
				quad.call(st, lb, lm + lside * 0.006, lt, lm - lside * 0.006, ln,
					c_leaf, c_mid, c_leaf_t, c_mid)
		# Прикорневой лист у основания куста.
		var baz := az + 0.9
		var bout := Vector3(sin(baz), 0.0, cos(baz))
		var bdir := (bout * 0.9 + Vector3.UP * 0.30).normalized()
		var bside := Vector3(-bout.z, 0.0, bout.x)
		var bb := Vector3(root.x, 0.03, root.z) + bout * 0.01
		var bt := bb + bdir * 0.045
		var bm := bb + bdir * 0.024
		var bn := bdir.cross(bside).normalized()
		if bn.y < 0.0:
			bn = -bn
		quad.call(st, bb, bm + bside * 0.008, bt, bm - bside * 0.008, bn,
			c_leaf, c_leaf.lerp(c_leaf_t, 0.5), c_leaf_t, c_leaf.lerp(c_leaf_t, 0.5))
	st.commit(mesh)
	# Соцветия: мелкие розово-сиреневые цветочки-кисточки на верхушках стеблей.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for raw in tops:
		var top: Vector3 = raw[0]
		var taz: float = raw[1]
		var tax: Vector3 = raw[2]
		for tier in 3:
			var tier_c := top - tax * (0.012 + 0.020 * float(2 - tier))
			for m in 2:
				var faz := taz + float(tier) * 1.1 + float(m) * PI + 0.4
				var fout := Vector3(sin(faz), 0.0, cos(faz))
				var fdir := (fout * 0.80 + tax * 0.60).normalized()
				var fside := Vector3(-fout.z, 0.0, fout.x)
				var fc := tier_c + fout * 0.009
				var fw := 0.012 + 0.005 * float((tier + m) % 2)
				var fn := fdir.cross(fside).normalized()
				if fn.y < 0.0:
					fn = -fn
				var fc0 := bc.darkened(0.40)
				var fc1 := bc.darkened(0.12)
				quad.call(st, fc - fdir * fw, fc + fside * fw, fc + fdir * fw, fc - fside * fw,
					fn, fc0, fc0.lerp(fc1, 0.5), fc1, fc0.lerp(fc1, 0.5))
	st.commit(mesh)
	mesh.surface_set_material(0, leaf)
	mesh.surface_set_material(1, blossom)
	var bush := MeshInstance3D.new()
	bush.name = "Bush"
	bush.mesh = mesh
	_visual.add_child(bush)
	var title := String(StoryQuestsScript.NINA_HERBS[clampi(herb_index, 0, 2)]["title"])
	var sign := Label3D.new()
	sign.name = "Sign"
	sign.text = title
	sign.font_size = 40
	sign.pixel_size = 0.004
	sign.outline_size = 8
	sign.modulate = Color(1.0, 0.94, 0.80)
	sign.outline_modulate = Color(0.10, 0.07, 0.04)
	sign.position = Vector3(0.0, 1.05, 0.0)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_visual.add_child(sign)


func _on_state_changed(_topic: String) -> void:
	_refresh()


func _refresh() -> void:
	visible = StoryQuestsScript.nina_quest_ready() \
		and StoryQuestsScript.nina_quest_stage() >= 1 \
		and not StoryQuestsScript.herb_collected(herb_index)


func get_prompt(_player: Node) -> String:
	if not visible or herb_index < 0 or herb_index >= StoryQuestsScript.NINA_HERBS.size():
		return ""
	return String(StoryQuestsScript.NINA_HERBS[herb_index]["prompt"])


func interact(_player: Node) -> void:
	if not visible:
		return
	if StoryQuestsScript.collect_herb(herb_index):
		_refresh()
