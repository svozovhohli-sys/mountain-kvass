extends InteractableBase
## Своя лавка у дороги (Акт V): строится после Акта IV за 50 000 ₽ + 6 досок
## + 2 улучшенные доски. После постройки [E] открывает ShopUi в режиме
## "own_shop": квас продаётся в один клик по цене с выбранной наценкой
## (по совести +15% / вровень / с наценкой +30%).

const StoryQuestsScript := preload("res://core/story_quests.gd")
const NODE_GROUP := "roadside_shop"

var _dialog: MinigameBase = null
var _visual: Node3D
var _built: Node3D
var _site: Node3D
var _sign: Label3D


func _ready() -> void:
	super._ready()
	add_to_group(NODE_GROUP)
	_build_collider()
	_build_visual()
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(_refresh)
	_refresh()


func _build_collider() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 2.4, 1.8)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 1.2, 0.0)
	add_child(collision)


func _mat(color: Color, roughness: float = 0.9, metallic: float = 0.0,
		emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	parent.add_child(instance)


## Накопитель геометрии: один MeshInstance3D на материал (1 материал = 1 surface).
class _Batch:
	var tools: Dictionary = {}
	var mats: Dictionary = {}
	var _box: BoxMesh
	var _cyl: CylinderMesh
	var _ball: SphereMesh
	var _prism: CylinderMesh

	func _tool(key: String, material: Material) -> SurfaceTool:
		if not tools.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[key] = st
			mats[key] = material
		return tools[key]

	func _append(key: String, material: Material, mesh: Mesh, xf: Transform3D) -> void:
		_tool(key, material).append_from(mesh, 0, xf)

	func box(key: String, material: Material, size: Vector3, pos: Vector3,
			rot: Vector3 = Vector3.ZERO) -> void:
		if _box == null:
			_box = BoxMesh.new()
			_box.size = Vector3.ONE
		_append(key, material, _box, Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos))

	func cyl(key: String, material: Material, radius: float, height: float, pos: Vector3,
			rot: Vector3 = Vector3.ZERO) -> void:
		if _cyl == null:
			_cyl = CylinderMesh.new()
			_cyl.top_radius = 1.0
			_cyl.bottom_radius = 1.0
			_cyl.height = 1.0
			_cyl.radial_segments = 12
			_cyl.rings = 1
		_append(key, material, _cyl, Transform3D(
			Basis.from_euler(rot) * Basis.from_scale(Vector3(radius, height, radius)), pos))

	func ball(key: String, material: Material, radii: Vector3, pos: Vector3,
			rot: Vector3 = Vector3.ZERO) -> void:
		if _ball == null:
			_ball = SphereMesh.new()
			_ball.radius = 1.0
			_ball.height = 2.0
			_ball.radial_segments = 8
			_ball.rings = 4
		_append(key, material, _ball, Transform3D(Basis.from_euler(rot) * Basis.from_scale(radii), pos))

	## Треугольный флажок остриём вниз: плоскость XY, толщина по Z,
	## верхняя кромка на pos.y + 0.5*s, остриё на pos.y - s.
	func pennant(key: String, material: Material, s: float, thick: float, pos: Vector3) -> void:
		if _prism == null:
			_prism = CylinderMesh.new()
			_prism.top_radius = 1.0
			_prism.bottom_radius = 1.0
			_prism.height = 1.0
			_prism.radial_segments = 3
			_prism.rings = 1
		var basis := Basis(Vector3(0.0, 0.0, 1.0), -PI * 0.5) \
			* Basis(Vector3(1.0, 0.0, 0.0), PI * 0.5) * Basis.from_scale(Vector3(s, thick, s))
		_append(key, material, _prism, Transform3D(basis, pos))

	## Тело вращения вокруг Y с поворотом rot.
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


## Бутылка кваса: донце в pos, янтарное стекло, бумажная этикетка и пробка.
func _bottle(b: _Batch, amber: Material, cream: Material, pos: Vector3) -> void:
	b.lathe("amber", amber, [Vector2(0.040, 0.0), Vector2(0.044, 0.018), Vector2(0.044, 0.14),
		Vector2(0.033, 0.18), Vector2(0.016, 0.212), Vector2(0.016, 0.27)], pos, Vector3.ZERO, 8)
	b.cyl("cream", cream, 0.046, 0.06, pos + Vector3(0.0, 0.09, 0.0))
	b.cyl("cream", cream, 0.019, 0.026, pos + Vector3(0.0, 0.278, 0.0))


## Банка: стеклянное тело, тканевая крышка и бумажная этикетка.
func _jar(b: _Batch, glass_m: Material, cream: Material, pos: Vector3,
		r: float = 0.065, h: float = 0.18) -> void:
	b.lathe("glass", glass_m, [Vector2(r * 0.86, 0.0), Vector2(r, 0.028), Vector2(r, h - 0.028),
		Vector2(r * 0.84, h)], pos, Vector3.ZERO, 8)
	b.cyl("cream", cream, r * 0.97, 0.052, pos + Vector3(0.0, h - 0.026, 0.0))
	b.cyl("cream", cream, r * 1.012, h * 0.34, pos + Vector3(0.0, h * 0.44, 0.0))


## Мешок с перевязкой (донце в pos).
func _sack(b: _Batch, burlap: Material, cream: Material, pos: Vector3, s: float = 1.0) -> void:
	b.ball("burlap", burlap, Vector3(0.17, 0.20, 0.14) * s, pos + Vector3(0.0, 0.19 * s, 0.0))
	b.ball("burlap", burlap, Vector3(0.075, 0.05, 0.07) * s, pos + Vector3(0.0, 0.392 * s, 0.0))
	b.cyl("cream", cream, 0.058 * s, 0.024, pos + Vector3(0.0, 0.352 * s, 0.0))


## Фонарь на кронштейне: top — точка крепления кронштейна (конец стрелы).
func _lantern(b: _Batch, iron: Material, glow: Material, wood_dark: Material, top: Vector3) -> void:
	b.box("wood_dark", wood_dark, Vector3(0.016, 0.10, 0.016), top + Vector3(0.0, -0.05, 0.0))
	b.lathe("iron", iron, [Vector2(0.10, 0.0), Vector2(0.10, 0.018), Vector2(0.036, 0.074),
		Vector2(0.0, 0.078)], top + Vector3(0.0, -0.20, 0.0), Vector3.ZERO, 8)
	b.cyl("glow", glow, 0.056, 0.15, top + Vector3(0.0, -0.275, 0.0))
	b.cyl("iron", iron, 0.074, 0.028, top + Vector3(0.0, -0.362, 0.0))


func _build_visual() -> void:
	if _visual != null:
		return
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	# Палитра лавки: тёплое дерево, черепица, зелень вывески, кремовый холст,
	# кумач флажков, стекло/янтарь товаров, мешковина, железо, листва и цветы.
	var wood := _mat(Color(0.44, 0.30, 0.17), 0.9)
	var wood_dark := _mat(Color(0.25, 0.17, 0.10), 0.9)
	var tile := _mat(Color(0.50, 0.23, 0.14), 0.85)
	var tile_dark := _mat(Color(0.35, 0.16, 0.10), 0.85)
	var green := _mat(Color(0.15, 0.33, 0.23), 0.85)
	var cream := _mat(Color(0.86, 0.79, 0.62), 0.95)
	var red := _mat(Color(0.64, 0.19, 0.14), 0.9)
	var amber := _mat(Color(0.68, 0.40, 0.11), 0.25)
	var glass := _mat(Color(0.74, 0.72, 0.60), 0.2, 0.1)
	var burlap := _mat(Color(0.58, 0.48, 0.32), 1.0)
	var iron := _mat(Color(0.29, 0.29, 0.29), 0.5, 0.5)
	var leaf := _mat(Color(0.21, 0.38, 0.15), 0.95)
	var flower := _mat(Color(0.88, 0.66, 0.20), 0.8)
	var glow := _mat(Color(1.0, 0.78, 0.42), 0.5, 0.0, Color(1.0, 0.70, 0.34), 1.5)

	# Место под лавку: штабель досок на козлах, столбик с двусторонней доской.
	_site = Node3D.new()
	_site.name = "Site"
	_visual.add_child(_site)
	var st := _Batch.new()
	for tx: float in [-0.55, 0.55]:
		st.box("wood_dark", wood_dark, Vector3(0.07, 0.50, 0.07), Vector3(tx, 0.25, -0.10),
			Vector3(0.0, 0.0, 0.22))
		st.box("wood_dark", wood_dark, Vector3(0.07, 0.50, 0.07), Vector3(tx, 0.25, 0.14),
			Vector3(0.0, 0.0, -0.22))
		st.box("wood_dark", wood_dark, Vector3(0.09, 0.08, 0.56), Vector3(tx, 0.50, 0.02))
	var site_yaws := [2.0, -1.5, 1.0, -2.0]
	for i in 4:
		st.box("wood", wood, Vector3(1.9, 0.07, 0.28),
			Vector3(0.0, 0.58 + float(i) * 0.075, 0.02), Vector3(0.0, deg_to_rad(float(site_yaws[i])), 0.0))
	st.box("wood_dark", wood_dark, Vector3(0.11, 1.55, 0.11), Vector3(1.16, 0.775, 0.20))
	st.box("wood_dark", wood_dark, Vector3(0.98, 0.34, 0.07), Vector3(1.16, 1.42, 0.20))
	st.box("wood", wood, Vector3(0.80, 0.20, 0.035), Vector3(1.16, 1.42, 0.24))
	st.box("wood", wood, Vector3(0.80, 0.20, 0.035), Vector3(1.16, 1.42, 0.16))
	st.commit(_site)

	# Готовая лавка: дощатый прилавок с навесом, полки с товаром, черепичная
	# крыша, вывески с обеих сторон, флажки, фонари, бочка, ящик и цветники.
	_built = Node3D.new()
	_built.name = "Shop"
	_visual.add_child(_built)
	var b := _Batch.new()

	# Подиум, столбы, обвязка и стойки крыши.
	b.box("wood_dark", wood_dark, Vector3(3.0, 0.10, 1.8), Vector3(0.0, 0.05, 0.0))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box("wood_dark", wood_dark, Vector3(0.13, 2.20, 0.13), Vector3(sx * 1.37, 1.10, sz * 0.72))
			b.box("wood_dark", wood_dark, Vector3(0.06, 0.40, 0.06), Vector3(sx * 1.37, 1.95, sz * 0.55),
				Vector3(sz * 0.55, 0.0, 0.0))
	b.box("wood_dark", wood_dark, Vector3(2.88, 0.10, 0.12), Vector3(0.0, 2.15, -0.72))
	b.box("wood_dark", wood_dark, Vector3(2.88, 0.10, 0.12), Vector3(0.0, 2.15, 0.72))
	for sx: float in [-1.0, 1.0]:
		b.box("wood_dark", wood_dark, Vector3(0.12, 0.10, 1.56), Vector3(sx * 1.37, 2.15, 0.0))
		# Фронтоны: доски, стянутые к коньку, и круглый вент.
		for row: Array in [[2.25, 0.78], [2.34, 0.63], [2.43, 0.48], [2.52, 0.33], [2.61, 0.18]]:
			b.box("wood", wood, Vector3(0.05, 0.075, float(row[1]) * 2.0),
				Vector3(sx * 1.37, float(row[0]), 0.0))
		b.cyl("wood_dark", wood_dark, 0.07, 0.05, Vector3(sx * 1.40, 2.35, 0.0), Vector3(0.0, 0.0, PI * 0.5))
	# Коньковый прогон и стропила.
	b.box("wood_dark", wood_dark, Vector3(3.34, 0.10, 0.10), Vector3(0.0, 2.70, 0.0))
	var ang := atan2(0.56, 1.0)
	for sx: float in [-1.36, 1.36]:
		for sz: float in [-1.0, 1.0]:
			var a := Vector3(sx, 2.15, sz * 0.98)
			var c := Vector3(sx, 2.70, 0.0)
			var mid := (a + c) * 0.5
			var d := c - a
			b.box("wood_dark", wood_dark, Vector3(0.08, d.length(), 0.08), mid,
				Vector3(atan2(d.z, d.y), 0.0, 0.0))
	# Черепица: 5 рядов на скат, кирпичная перевязка, тёмные вкрапления.
	for sz: float in [-1.0, 1.0]:
		var rot_tile := Vector3(sz * ang, 0.0, 0.0)
		for course in 5:
			var u := 0.08 + 0.19 * float(course)
			var ty := 2.14 + 0.56 * u + 0.03
			var tz := sz * (1.0 - u)
			var odd := course % 2 == 1
			var count := 10 if odd else 11
			for col in count:
				var tx := -1.5 + 0.30 * float(col) + (0.15 if odd else 0.0)
				var key := "tile_dark" if (course * 3 + col) % 5 == 0 else "tile"
				b.box(key, tile_dark if key == "tile_dark" else tile, Vector3(0.29, 0.05, 0.275),
					Vector3(tx, ty, tz), rot_tile)
		# Лобовая доска карниза.
		b.box("wood_dark", wood_dark, Vector3(3.28, 0.06, 0.06), Vector3(0.0, 2.12, sz * 1.0))

	# Задняя стена из вертикальных досок и три полки с товаром.
	for i in 11:
		b.box("wood", wood, Vector3(0.236, 1.96, 0.045), Vector3(-1.20 + 0.24 * float(i), 1.10, 0.72))
	# Снаружи задняя стена: обвязка, реечный нащельник и ставень-окошко.
	for ny: float in [0.42, 1.58]:
		b.box("wood_dark", wood_dark, Vector3(2.72, 0.07, 0.035), Vector3(0.0, ny, 0.752))
	b.box("wood_dark", wood_dark, Vector3(0.62, 0.54, 0.035), Vector3(-0.55, 1.22, 0.756))
	b.box("cream", cream, Vector3(0.48, 0.40, 0.02), Vector3(-0.55, 1.22, 0.762))
	for sx2: float in [-1.0, 1.0]:
		b.box("green", green, Vector3(0.15, 0.46, 0.03), Vector3(-0.55 + sx2 * 0.365, 1.22, 0.768))
		b.box("wood_dark", wood_dark, Vector3(0.11, 0.015, 0.012), Vector3(-0.55 + sx2 * 0.365, 1.22, 0.788))
	b.box("wood_dark", wood_dark, Vector3(0.5, 0.02, 0.015), Vector3(-0.55, 1.22, 0.778))
	b.box("wood_dark", wood_dark, Vector3(0.02, 0.42, 0.015), Vector3(-0.55, 1.22, 0.778))
	# Боковые дощатые панели низа (закрывают нутро лавки с бортов).
	for sx3: float in [-1.0, 1.0]:
		for i in 7:
			b.box("wood", wood, Vector3(0.045, 0.80, 0.192), Vector3(sx3 * 1.365, 0.505, -0.624 + 0.208 * float(i)))
		b.box("wood_dark", wood_dark, Vector3(0.055, 0.07, 1.50), Vector3(sx3 * 1.375, 0.93, 0.0))
		b.box("wood_dark", wood_dark, Vector3(0.055, 0.07, 1.50), Vector3(sx3 * 1.375, 0.10, 0.0))
		# Подвесной ящик с цветами на борту.
		b.box("wood", wood, Vector3(0.11, 0.13, 0.52), Vector3(sx3 * 1.43, 0.80, 0.02))
		b.box("wood_dark", wood_dark, Vector3(0.09, 0.02, 0.46), Vector3(sx3 * 1.43, 0.87, 0.02))
		for k in 5:
			var fz := -0.18 + 0.10 * float(k)
			var bh2 := 0.12 + 0.04 * float(k % 3)
			b.box("leaf", leaf, Vector3(0.012, bh2, 0.04), Vector3(sx3 * 1.45, 0.87 + bh2 * 0.45, fz),
				Vector3(0.0, 0.0, -sx3 * 0.45))
			if k % 2 == 0:
				b.ball("flower" if sx3 < 0.0 else "red", flower if sx3 < 0.0 else red,
					Vector3(0.04, 0.03, 0.04), Vector3(sx3 * 1.475, 0.94 + bh2 * 0.55, fz))
	for shelf_y: float in [0.60, 1.02, 1.44, 1.86]:
		b.box("wood_dark", wood_dark, Vector3(2.62, 0.045, 0.32), Vector3(0.0, shelf_y, 0.535))
		for sx: float in [-1.22, -0.42, 0.42, 1.22]:
			b.box("wood_dark", wood_dark, Vector3(0.045, 0.16, 0.24), Vector3(sx, shelf_y - 0.10, 0.57))
	# Полка 1.86: мешки, банки, бутылки.
	var top_y := 1.8825
	_sack(b, burlap, cream, Vector3(-0.92, top_y, 0.53), 0.70)
	_sack(b, burlap, cream, Vector3(-0.56, top_y, 0.53), 0.66)
	for i in 3:
		_jar(b, glass, cream, Vector3(-0.12 + 0.19 * float(i), top_y, 0.53), 0.06, 0.17)
	for i in 4:
		_bottle(b, amber, cream, Vector3(0.52 + 0.18 * float(i), top_y, 0.53))
	# Полка 1.46: бутыли, стопка полотна, банки.
	var s2 := 1.4625
	for i in 5:
		_bottle(b, amber, cream, Vector3(-1.12 + 0.17 * float(i), s2, 0.53))
	for k in 3:
		b.box("cream" if k != 1 else "green", cream if k != 1 else green,
			Vector3(0.44, 0.055, 0.24), Vector3(-0.16, s2 + 0.028 + 0.058 * float(k), 0.53),
			Vector3(0.0, 0.06 * float(k - 1), 0.0))
	for i in 2:
		_jar(b, glass, cream, Vector3(0.52 + 0.21 * float(i), s2, 0.53), 0.07, 0.19)
	# Полка 1.02: сырные круги, банки, бутылки.
	var s3 := 1.0425
	_jar(b, glass, cream, Vector3(-1.08, s3, 0.53), 0.07, 0.18)
	_jar(b, glass, cream, Vector3(-0.88, s3, 0.53), 0.06, 0.16)
	for k in 2:
		b.cyl("flower", flower, 0.12 - 0.02 * float(k), 0.075, Vector3(-0.42, s3 + 0.0375 + 0.08 * float(k), 0.52))
		b.cyl("cream", cream, 0.13 - 0.02 * float(k), 0.01, Vector3(-0.42, s3 + 0.075 + 0.08 * float(k), 0.52))
	_sack(b, burlap, cream, Vector3(0.10, s3, 0.54), 0.62)
	for i in 4:
		var hx := 0.55 + 0.19 * float(i)
		b.cyl("amber", amber, 0.055, 0.14, Vector3(hx, s3 + 0.07, 0.53))
		b.cyl("cream", cream, 0.057, 0.045, Vector3(hx, s3 + 0.085, 0.53))
		b.cyl("wood", wood, 0.045, 0.02, Vector3(hx, s3 + 0.15, 0.53))
	# Полка 0.62: мешки и бочонок.
	var s4 := 0.6225
	_sack(b, burlap, cream, Vector3(-1.02, s4, 0.53), 0.85)
	_sack(b, burlap, cream, Vector3(-0.60, s4, 0.53), 0.78)
	b.lathe("wood", wood, [Vector2(0.15, 0.0), Vector2(0.18, 0.10), Vector2(0.18, 0.24),
		Vector2(0.15, 0.34)], Vector3(0.05, s4, 0.52), Vector3.ZERO, 10)
	for hy: float in [0.06, 0.27]:
		b.lathe("iron", iron, [Vector2(0.181, -0.02), Vector2(0.192, -0.02),
			Vector2(0.192, 0.02), Vector2(0.181, 0.02), Vector2(0.181, -0.02)],
			Vector3(0.05, s4 + hy, 0.52), Vector3.ZERO, 10, false, false)
	for i in 2:
		_jar(b, glass, cream, Vector3(0.52 + 0.21 * float(i), s4, 0.53), 0.07, 0.18)

	# Прилавок: дощатый перед, стойки, столешница с свесом.
	for i in 9:
		b.box("wood", wood, Vector3(0.238, 0.80, 0.045), Vector3(-0.98 + 0.245 * float(i), 0.50, -0.78))
	b.box("wood_dark", wood_dark, Vector3(2.44, 0.08, 0.075), Vector3(0.0, 0.10, -0.795))
	b.box("wood_dark", wood_dark, Vector3(2.44, 0.07, 0.075), Vector3(0.0, 0.90, -0.795))
	for sx: float in [-1.19, 1.19]:
		b.box("wood_dark", wood_dark, Vector3(0.09, 0.86, 0.08), Vector3(sx, 0.50, -0.78))
	b.box("wood", wood, Vector3(2.56, 0.075, 0.68), Vector3(0.0, 0.965, -0.61))
	b.box("wood_dark", wood_dark, Vector3(2.58, 0.03, 0.05), Vector3(0.0, 0.93, -0.935))
	for sx: float in [-0.95, 0.95]:
		b.box("wood_dark", wood_dark, Vector3(0.06, 0.14, 0.16), Vector3(sx, 0.86, -0.86),
			Vector3(0.55, 0.0, 0.0))
	var ct := 1.0025
	# На прилавке: бутыли, банки, сыр, блюдо с яблоками, бочонок с краником.
	for i in 4:
		_bottle(b, amber, cream, Vector3(-0.94 + 0.165 * float(i), ct, -0.62))
	_jar(b, glass, cream, Vector3(-0.24, ct, -0.64), 0.07, 0.19)
	_jar(b, glass, cream, Vector3(-0.04, ct, -0.60), 0.065, 0.17)
	for k in 2:
		b.cyl("flower", flower, 0.115 - 0.015 * float(k), 0.075, Vector3(0.24, ct + 0.038 + 0.08 * float(k), -0.60))
		b.cyl("cream", cream, 0.124 - 0.015 * float(k), 0.01, Vector3(0.24, ct + 0.078 + 0.08 * float(k), -0.60))
	b.lathe("wood", wood, [Vector2(0.06, 0.0), Vector2(0.15, 0.035), Vector2(0.17, 0.08),
		Vector2(0.15, 0.085), Vector2(0.055, 0.045)], Vector3(0.60, ct, -0.60), Vector3.ZERO, 10)
	for k in 4:
		var ax := 0.53 + 0.09 * float(k % 2) + 0.02 * float(k >> 1)
		b.ball("red", red, Vector3(0.052, 0.05, 0.052), Vector3(ax, ct + 0.085 + 0.02 * float(k >> 1), -0.60 - 0.02 * float(k)))
	b.lathe("wood", wood, [Vector2(0.13, 0.0), Vector2(0.16, 0.10), Vector2(0.16, 0.26),
		Vector2(0.13, 0.34)], Vector3(0.98, ct, -0.56), Vector3.ZERO, 10)
	for hy: float in [0.06, 0.27]:
		b.lathe("iron", iron, [Vector2(0.161, -0.018), Vector2(0.172, -0.018),
			Vector2(0.172, 0.018), Vector2(0.161, 0.018), Vector2(0.161, -0.018)],
			Vector3(0.98, ct + hy, -0.56), Vector3.ZERO, 10, false, false)
	b.cyl("wood_dark", wood_dark, 0.115, 0.02, Vector3(0.98, ct + 0.345, -0.56))
	b.cyl("amber", amber, 0.035, 0.09, Vector3(0.98, ct + 0.14, -0.69), Vector3(PI * 0.5, 0.0, 0.0))
	b.box("wood_dark", wood_dark, Vector3(0.03, 0.07, 0.03), Vector3(0.98, ct + 0.115, -0.72))

	# Нижняя полка-приступок спереди и два цветника на ней.
	b.box("wood_dark", wood_dark, Vector3(2.44, 0.05, 0.22), Vector3(0.0, 0.175, -0.91))
	for sx: float in [-1.0, 1.0]:
		var px := sx * 0.72
		b.box("wood", wood, Vector3(0.62, 0.14, 0.16), Vector3(px, 0.27, -0.92))
		b.box("wood_dark", wood_dark, Vector3(0.56, 0.02, 0.12), Vector3(px, 0.337, -0.92))
		for k in 6:
			var bx := px - 0.22 + 0.088 * float(k)
			var bh := 0.14 + 0.05 * float((k * 7) % 3)
			var tilt := -0.25 + 0.10 * float(k % 5)
			b.box("leaf", leaf, Vector3(0.035, bh, 0.012), Vector3(bx, 0.34 + bh * 0.5, -0.92),
				Vector3(0.0, 0.5 * float(k % 3) - 0.5, tilt))
			if k % 3 != 2:
				b.box("leaf", leaf, Vector3(0.08, 0.02, 0.045), Vector3(bx + 0.03, 0.36 + bh * 0.55, -0.91),
					Vector3(0.3, 0.0, tilt * 0.6))
		for k in 4:
			var fx := px - 0.18 + 0.12 * float(k)
			var fy := 0.47 + 0.035 * float((k * 5) % 3)
			b.ball("flower" if sx < 0.0 else "red", flower if sx < 0.0 else red,
				Vector3(0.045, 0.03, 0.045), Vector3(fx, fy, -0.91))
			b.cyl("leaf", leaf, 0.008, 0.10, Vector3(fx, fy - 0.05, -0.915))

	# Бочка справа и ящик с яблоками слева на подиуме.
	var br := Vector3(1.32, 0.10, -0.34)
	b.lathe("wood", wood, [Vector2(0.19, 0.0), Vector2(0.232, 0.16), Vector2(0.238, 0.30),
		Vector2(0.225, 0.46), Vector2(0.20, 0.58)], br, Vector3.ZERO, 12)
	for hoop: Array in [[0.08, 0.203], [0.23, 0.241], [0.40, 0.236], [0.54, 0.214]]:
		b.lathe("iron", iron, [Vector2(float(hoop[1]), -0.022), Vector2(float(hoop[1]) + 0.011, -0.022),
			Vector2(float(hoop[1]) + 0.011, 0.022), Vector2(float(hoop[1]), 0.022),
			Vector2(float(hoop[1]), -0.022)],
			br + Vector3(0.0, float(hoop[0]), 0.0), Vector3.ZERO, 12, false, false)
	var cr := Vector3(-1.30, 0.10, -0.32)
	b.box("wood", wood, Vector3(0.52, 0.03, 0.36), cr + Vector3(0.0, 0.015, 0.0))
	for k: float in [-1.0, 1.0]:
		for lv: float in [0.10, 0.24]:
			b.box("wood", wood, Vector3(0.52, 0.075, 0.024), cr + Vector3(0.0, lv, k * 0.17))
			b.box("wood", wood, Vector3(0.024, 0.075, 0.36), cr + Vector3(k * 0.25, lv, 0.0))
		for sz2: float in [-1.0, 1.0]:
			b.box("wood_dark", wood_dark, Vector3(0.04, 0.30, 0.04), cr + Vector3(k * 0.245, 0.15, sz2 * 0.165))
	for k in 5:
		var ox := -0.17 + 0.085 * float(k % 3) + 0.03 * float(k >> 1)
		b.ball("red", red, Vector3(0.06, 0.055, 0.06), cr + Vector3(ox, 0.30 + 0.02 * float(k >> 1), -0.07 + 0.12 * float(k % 2)))

	# Крыша-вывески: резная доска с двух сторон, кронштейны и подкосы.
	for sz: float in [-1.0, 1.0]:
		b.box("wood_dark", wood_dark, Vector3(2.26, 0.50, 0.06), Vector3(0.0, 2.38, sz * 0.98))
		b.box("green", green, Vector3(2.10, 0.36, 0.035), Vector3(0.0, 2.38, sz * 1.012))
		# Чистая изнанка щита, чтобы доска не читалась голым деревом с торца.
		b.box("green", green, Vector3(1.98, 0.26, 0.02), Vector3(0.0, 2.38, sz * 0.945))
		b.box("cream", cream, Vector3(1.90, 0.016, 0.02), Vector3(0.0, 2.38 + 0.105, sz * 0.93))
		b.box("cream", cream, Vector3(1.90, 0.016, 0.02), Vector3(0.0, 2.38 - 0.105, sz * 0.93))
		b.box("cream", cream, Vector3(2.02, 0.018, 0.02), Vector3(0.0, 2.38 + 0.145, sz * 1.034))
		b.box("cream", cream, Vector3(2.02, 0.018, 0.02), Vector3(0.0, 2.38 - 0.145, sz * 1.034))
		for dx: float in [-0.88, 0.88]:
			b.box("cream", cream, Vector3(0.07, 0.07, 0.02), Vector3(dx, 2.38, sz * 1.035),
				Vector3(0.0, 0.0, PI * 0.25))
		for sx: float in [-1.02, 1.02]:
			b.box("wood_dark", wood_dark, Vector3(0.06, 0.42, 0.06), Vector3(sx, 2.34, sz * 0.935),
				Vector3(sz * 0.18, 0.0, 0.0))

	# Полосатый навес над прилавком (сторона покупателя, -Z) с фестонами.
	var awn_ang := 0.45
	for i in 10:
		var ax2 := -1.17 + 0.26 * float(i)
		var key := "green" if i % 2 == 0 else "cream"
		b.box(key, green if i % 2 == 0 else cream, Vector3(0.256, 0.035, 0.38),
			Vector3(ax2, 2.02, -1.10), Vector3(-awn_ang, 0.0, 0.0))
		b.cyl(key, green if i % 2 == 0 else cream, 0.126, 0.028, Vector3(ax2, 1.94, -1.272),
			Vector3(PI * 0.5, 0.0, 0.0))

	# Флажки-гирлянды спереди и сзади (провисающая нить + треугольники).
	for sz: float in [-1.0, 1.0]:
		var gz := sz * 0.90
		var prev := Vector3(-1.30, 1.90, gz)
		for i in range(1, 9):
			var gx := -1.30 + 0.325 * float(i)
			var gy := 1.90 - 0.11 * (1.0 - pow(gx / 1.30, 2.0))
			var cur := Vector3(gx, gy, gz)
			var gd := cur - prev
			b.box("wood_dark", wood_dark, Vector3(gd.length() + 0.01, 0.014, 0.014),
				(prev + cur) * 0.5, Vector3(0.0, 0.0, atan2(gd.y, gd.x)))
			prev = cur
		for i in 8:
			var fx2 := -1.14 + 0.325 * float(i)
			var fy2 := 1.90 - 0.11 * (1.0 - pow(fx2 / 1.30, 2.0))
			b.pennant("red" if i % 2 == 0 else "cream", red if i % 2 == 0 else cream,
				0.088, 0.018, Vector3(fx2, fy2 - 0.036, gz - sz * 0.012))

	# Фонари на кронштейнах у всех четырёх столбов.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var from := Vector3(sx * 1.36, 1.90, sz * 0.72)
			var top := Vector3(sx * 1.16, 1.98, sz * 0.90)
			var d := top - from
			b.box("iron", iron, Vector3(d.length() + 0.04, 0.028, 0.028), (from + top) * 0.5,
				Vector3(0.0, atan2(-d.z, d.x), 0.0))
			_lantern(b, iron, glow, wood_dark, top)

	# Травинки у подиума и бочки.
	for tuft: Array in [[-1.46, -0.86, 5], [1.46, -0.88, 4], [1.02, 0.84, 4], [-1.20, 0.84, 4]]:
		for k in int(tuft[2]):
			var gx2: float = float(tuft[0]) + 0.05 * float(k) - 0.07
			var gh := 0.10 + 0.035 * float(k % 3)
			b.box("leaf", leaf, Vector3(0.022, gh, 0.01),
				Vector3(gx2, 0.10 + gh * 0.5, float(tuft[1])), Vector3(0.0, 0.0, -0.3 + 0.2 * float(k % 4)))
	b.commit(_built)

	# Вывески: _sign смотрит на дорогу (локальный -Z, в игре корень повёрнут на 180°),
	# вторая — на двор, чтобы надпись читалась с обеих сторон и не зеркалилась.
	_sign = _make_sign("Sign", Vector3(0.0, 2.38, -1.052), 180.0)
	_built.add_child(_sign)
	var back_sign := _make_sign("SignBack", Vector3(0.0, 2.38, 1.052), 0.0)
	_built.add_child(back_sign)


func _make_sign(node_name: String, pos: Vector3, yaw_deg: float) -> Label3D:
	var sign := Label3D.new()
	sign.name = node_name
	sign.text = "СВОЯ ЛАВКА"
	sign.font_size = 64
	sign.pixel_size = 0.0036
	sign.modulate = Color(1.0, 0.94, 0.78)
	sign.outline_size = 12
	sign.outline_modulate = Color(0.10, 0.07, 0.04)
	sign.position = pos
	sign.rotation_degrees.y = yaw_deg
	return sign


func _on_state_changed(_topic: String) -> void:
	_refresh()


func _refresh() -> void:
	var open := StoryQuestsScript.roadside_open()
	visible = bool(WorldState.quest_flags.get("act4_done", false)) or open
	_site.visible = not open
	_built.visible = open


func get_prompt(_player: Node) -> String:
	if not visible:
		return ""
	if StoryQuestsScript.roadside_open():
		return "[E] Своя лавка — продать квас (%s)" % StoryQuestsScript.own_price_title()
	return "[E] Построить свою лавку: 50 000 ₽, 6 досок, 2 улучш. доски"


func interact(_player: Node) -> void:
	if _dialog != null or not visible:
		return
	if not StoryQuestsScript.roadside_open():
		var result: Dictionary = StoryQuestsScript.build_roadside(get_tree(), global_position)
		if not bool(result.get("ok", false)):
			match String(result.get("error", "")):
				"no_money":
					EventBus.notification.emit("На лавку нужно 50 000 ₽ (не хватает %d ₽)" % maxi(0, StoryQuestsScript.ROADSIDE_PRICE - WorldState.money))
				"not_enough":
					EventBus.notification.emit("Для лавки не хватает: %s" % StoryQuestsScript.missing_text(
						get_tree(), global_position, StoryQuestsScript.ROADSIDE_COST))
				"locked":
					EventBus.notification.emit("Своя лавка откроется в Акте V.")
		_refresh()
		return
	_open_shop()


func _open_shop() -> void:
	var ui := ShopUi.new()
	ui.name = "OwnShopUi"
	ui.shop_point = global_position
	ui.title = "Своя лавка"
	ui.mode = "own_shop"
	ui.finished.connect(_on_shop_finished)
	ui.cancelled.connect(_on_shop_finished)
	ui.tree_exited.connect(_on_shop_tree_exited)
	_dialog = ui
	var layer := get_tree().get_first_node_in_group(StationInteractable.MINIGAME_LAYER_GROUP)
	if layer != null:
		layer.add_child(ui)
	else:
		get_tree().root.add_child(ui)
	ui.open({})


func _on_shop_finished(_result: Variant = {}) -> void:
	_close_shop()


func _on_shop_tree_exited() -> void:
	_dialog = null


func _close_shop() -> void:
	if _dialog != null:
		if is_instance_valid(_dialog) and not _dialog.reusable:
			_dialog.queue_free()
		_dialog = null
