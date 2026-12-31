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
	var tri3 := func(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
			na: Vector3, nb: Vector3, nc: Vector3,
			ca: Color, cb: Color, cc: Color) -> void:
		tool.set_normal(na)
		tool.set_color(ca)
		tool.add_vertex(a)
		tool.set_normal(nb)
		tool.set_color(cb)
		tool.add_vertex(b)
		tool.set_normal(nc)
		tool.set_color(cc)
		tool.add_vertex(c)
	var c_stem := Color(0.20, 0.155, 0.09)
	var c_stem_t := Color(0.30, 0.24, 0.14)
	var c_leaf := Color(0.10, 0.20, 0.08)
	var c_leaf_t := Color(0.27, 0.38, 0.15)
	var c_deep := Color(0.085, 0.18, 0.075)
	var c_fresh := Color(0.23, 0.34, 0.125)
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Чабрец — низкая подушка-коврик: четыре приплюснутых холмика листвы слиты в
	# один кустик; по поверхности — мелкие овальные листочки, на макушках —
	# мутовки бутонов, у земли стелются деревянистые стебельки. 445 тр.
	var cushions: Array = [
		[Vector3(0.0, 0.0, 0.0), Vector3(0.145, 0.315, 0.140), 8],
		[Vector3(0.070, 0.0, 0.036), Vector3(0.105, 0.245, 0.098), 5],
		[Vector3(-0.066, 0.0, -0.044), Vector3(0.108, 0.255, 0.100), 5],
		[Vector3(0.008, 0.0, -0.082), Vector3(0.088, 0.190, 0.084), 5]]
	# Гладкий купол-полуэллипсоид: два ряда по углу подъёма и вершина; низ открыт.
	# Ядро чуть меньше лиственной поверхности, чтобы силуэт давали листья.
	var core := 0.84
	for c in cushions:
		var cc: Vector3 = c[0]
		var cr: Vector3 = c[1]
		var seg: int = c[2]
		var rows: Array = []
		var row_n: Array = []
		for k in 2:
			var phi := 0.12 + 0.60 * float(k)
			var row: Array = []
			var rn: Array = []
			var rc := c_deep.lerp(c_fresh, 0.25 + 0.55 * float(k))
			for s in seg:
				var a := TAU * float(s) / float(seg) + 0.22 * float(k)
				var wob := 1.0 + 0.07 * sin(a * 3.0 + cc.x * 20.0 + float(k))
				var dx := sin(a) * cos(phi) * wob
				var dz := cos(a) * cos(phi) * wob
				var shade := 0.88 + 0.22 * fposmod(sin(a * 5.0 + float(k) * 2.3 + cc.x * 31.0)
					* 43758.5453, 1.0)
				row.append([cc + Vector3(dx * cr.x, sin(phi) * cr.y, dz * cr.z) * core,
					Color(rc.r * shade, rc.g * shade, rc.b * shade)])
				rn.append(Vector3(dx / cr.x, sin(phi) / cr.y, dz / cr.z).normalized())
			rows.append(row)
			row_n.append(rn)
		var apex := cc + Vector3(0.0, cr.y * core, 0.0)
		for k in 1:
			for s in seg:
				var t := (s + 1) % seg
				var p0: Array = rows[k][s]
				var p1: Array = rows[k][t]
				var p2: Array = rows[k + 1][t]
				var p3: Array = rows[k + 1][s]
				tri3.call(st, p0[0], p1[0], p2[0], row_n[k][s], row_n[k][t], row_n[k + 1][t],
					p0[1], p1[1], p2[1])
				tri3.call(st, p0[0], p2[0], p3[0], row_n[k][s], row_n[k + 1][t], row_n[k + 1][s],
					p0[1], p2[1], p3[1])
		var c_top := c_deep.lerp(c_fresh, 0.95)
		for s in seg:
			var t := (s + 1) % seg
			var p0: Array = rows[1][s]
			var p1: Array = rows[1][t]
			tri3.call(st, p0[0], p1[0], apex, row_n[1][s], row_n[1][t], Vector3.UP,
				p0[1], p1[1], c_top)
	# Точка на поверхности подушки: a — азимут, t — доля высоты 0..1.
	var on_cushion := func(ci: int, a: float, t: float) -> Array:
		var c: Array = cushions[ci]
		var cc: Vector3 = c[0]
		var cr: Vector3 = c[1] * core
		var rr := sqrt(maxf(0.0, 1.0 - t * t))
		var radial := Vector3(sin(a), 0.0, cos(a))
		var p := cc + Vector3(radial.x * cr.x * rr, cr.y * t, radial.z * cr.z * rr)
		var n := Vector3(radial.x * rr / cr.x, t / cr.y, radial.z * rr / cr.z).normalized()
		return [p, radial, n]
	# Листва: мелкие овальные листочки (3–5 мм) черепицей по всей подушке,
	# приподняты наружу-вверх; точки — по хэшу, чтобы не было видимых рядов.
	var leaf_counts: Array = [80, 20, 20, 20]
	for ci in cushions.size():
		for j in leaf_counts[ci]:
			var h1 := fposmod(sin(float(j) * 12.9898 + float(ci) * 7.233) * 43758.5453, 1.0)
			var h2 := fposmod(sin(float(j) * 4.1414 + float(ci) * 3.71 + 1.3) * 15731.743, 1.0)
			var sp: Array = on_cushion.call(ci, h1 * TAU, 0.08 + 0.86 * h2)
			var p: Vector3 = sp[0]
			var radial: Vector3 = sp[1]
			var surf_n: Vector3 = sp[2]
			var ldir := (surf_n * 0.55 + radial * 0.50 + Vector3.UP * 0.40).normalized()
			var lside := ldir.cross(surf_n).normalized()
			var llen := 0.022 + 0.006 * float((j + ci) % 2)
			var lw := 0.0080 + 0.0020 * float((j * 2 + ci) % 2)
			var lb := p - ldir * 0.007
			var lmid := lb + ldir * (llen * 0.48)
			var lt := lb + ldir * llen
			var cm := c_leaf.lerp(c_leaf_t, 0.45)
			quad.call(st, lb, lmid + lside * lw, lt, lmid - lside * lw,
				(surf_n * 0.80 + ldir * 0.35).normalized(), c_leaf, cm, c_leaf_t, cm)
	# Деревянистые стебельки у земли: тонкие, стелются из-под подушки наружу.
	for i in 6:
		var a := TAU * float(i) / 6.0 + 0.2 * sin(float(i) * 1.7)
		var out := Vector3(sin(a), 0.0, cos(a))
		var side := Vector3(-out.z, 0.0, out.x)
		var p_a := out * 0.020 + Vector3(0.0, 0.012, 0.0)
		var p_b := out * (0.152 + 0.016 * sin(float(i) * 2.3)) + Vector3(0.0, 0.020, 0.0)
		for k in 3:
			var a0 := TAU * float(k) / 3.0 + 0.5
			var a1 := TAU * float(k + 1) / 3.0 + 0.5
			var d0 := side * cos(a0) + Vector3.UP * sin(a0)
			var d1 := side * cos(a1) + Vector3.UP * sin(a1)
			quad.call(st, p_a + d0 * 0.0065, p_a + d1 * 0.0065, p_b + d1 * 0.0035,
				p_b + d0 * 0.0035, (d0 + d1).normalized(), c_stem, c_stem, c_stem_t, c_stem_t)
	st.commit(mesh)
	# Соцветия: компактные мутовки из трёх мелких розово-сиреневых бутончиков,
	# сидящих прямо в листве на макушках подушек, а не на голых стеблях.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		var ci := i % cushions.size()
		var a := float(i) * 2.399 + 0.9
		var t := 0.60 + 0.32 * fposmod(float(i) * 0.618, 1.0)
		var sp: Array = on_cushion.call(ci, a, t)
		var p: Vector3 = sp[0]
		var surf_n: Vector3 = sp[2]
		var bup := (surf_n + Vector3.UP * 0.8).normalized()
		var bside := bup.cross(Vector3.FORWARD)
		if bside.length_squared() < 1e-6:
			bside = Vector3.RIGHT
		bside = bside.normalized()
		var c0 := bc.darkened(0.32)
		for k in 3:
			var faz := TAU * float(k) / 3.0 + 0.6 * float(i)
			var rad := bside * cos(faz) + bup.cross(bside) * sin(faz)
			var bdir := (bup * 0.72 + rad * 0.70).normalized()
			var bmid := p + bup * 0.009 + rad * 0.007
			var bperp := bdir.cross(rad).normalized()
			var hw := 0.0062 + 0.0016 * float((i + k) % 2)
			quad.call(st, bmid - bdir * hw, bmid + bperp * (hw * 0.85), bmid + bdir * hw,
				bmid - bperp * (hw * 0.85), rad, c0, c0.lerp(bc, 0.5), bc, c0.lerp(bc, 0.5))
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
