extends InteractableBase
## Редкий горный сбор (личный квест Нины, Акт III): три растения в долине.
## Видно только когда квест начат и растение ещё не собрано; [E] ставит флаг.
## Три разных растения: чабрец (низкая подушка-полукустарник), золотой корень
## (розетка + золотые щитки на цветоносах) и душица (ветвистые стебли с кистями).

const StoryQuestsScript := preload("res://core/story_quests.gd")
const NODE_GROUP := "rare_herb"

@export var herb_index: int = 0

var _visual: Node3D
var _leaf_tool: SurfaceTool
var _bloom_tool: SurfaceTool
var _rng := RandomNumberGenerator.new()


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
	var idx := clampi(herb_index, 0, 2)
	var glow: Color = [Color(0.86, 0.58, 0.90), Color(1.0, 0.84, 0.34), Color(0.80, 0.50, 0.86)][idx]
	# Два материала: листва/стебли/земля (вершинный цвет) и соцветия с лёгким свечением.
	var leaf := _mat(Color(1.0, 1.0, 1.0))
	leaf.vertex_color_use_as_albedo = true
	leaf.vertex_color_is_srgb = true
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf.roughness = 0.86
	leaf.metallic_specular = 0.12
	var blossom := _mat(Color(1.0, 1.0, 1.0), glow.darkened(0.55))
	blossom.vertex_color_use_as_albedo = true
	blossom.vertex_color_is_srgb = true
	blossom.cull_mode = BaseMaterial3D.CULL_DISABLED
	blossom.roughness = 0.68
	blossom.metallic_specular = 0.16
	blossom.emission_energy_multiplier = 0.12
	_leaf_tool = SurfaceTool.new()
	_leaf_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bloom_tool = SurfaceTool.new()
	_bloom_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_rng.seed = 4177 + idx * 7919
	match idx:
		0:
			_build_thyme()
		1:
			_build_golden_root()
		_:
			_build_oregano()
	var mesh := ArrayMesh.new()
	_leaf_tool.commit(mesh)
	_bloom_tool.commit(mesh)
	mesh.surface_set_material(0, leaf)
	mesh.surface_set_material(1, blossom)
	var bush := MeshInstance3D.new()
	bush.name = "Bush"
	bush.mesh = mesh
	_visual.add_child(bush)
	var title := String(StoryQuestsScript.NINA_HERBS[idx]["title"])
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


# ---------------------------------------------------------------------------
# Чабрец: низкая ветвистая подушка-полукустарник с лиловыми кистями
# ---------------------------------------------------------------------------

func _build_thyme() -> void:
	var c_lb := Color(0.07, 0.135, 0.06)
	var c_lm := Color(0.16, 0.31, 0.115)
	var c_lt := Color(0.36, 0.47, 0.18)
	var c_sb := Color(0.31, 0.22, 0.13)
	var c_st := Color(0.27, 0.35, 0.16)
	var c_in := Color(0.52, 0.25, 0.62)
	var c_out := Color(0.76, 0.48, 0.86)
	var c_ctr := Color(0.90, 0.70, 0.82)
	_soil(Vector3.ZERO, 0.15, 0.030, 5)
	var shoots := 21
	for i in shoots:
		var az := TAU * float(i) / float(shoots) + _rng.randf_range(-0.16, 0.16)
		var out := Vector3(sin(az), 0.0, cos(az))
		var lat := Vector3(-out.z, 0.0, out.x)
		var base := out * _rng.randf_range(0.02, 0.065) + Vector3(0.0, 0.016, 0.0)
		var h := _rng.randf_range(0.09, 0.19)
		var lean := _rng.randf_range(0.38, 0.88)
		var bend := _rng.randf_range(-0.20, 0.20)
		var pts: Array = []
		var radii: Array = []
		var cols: Array = []
		for k in 4:
			var t := float(k) / 3.0
			var p := base + out * (lean * h * (t * 0.82 + 0.18 * t * t)) \
				+ lat * (bend * h * t * t) + Vector3(0.0, h * (t - 0.16 * t * t), 0.0)
			pts.append(p)
			radii.append(lerpf(0.0050, 0.0016, t))
			cols.append(c_sb.lerp(c_st, clampf(t * 1.35, 0.0, 1.0)))
		_tube(_leaf_tool, pts, radii, cols, 4)
		var lat2 := Vector3(-out.z, 0.0, out.x)
		for j in 7:
			var t := clampf(0.10 + 0.78 * float(j) / 6.0 + _rng.randf_range(-0.03, 0.03), 0.08, 0.94)
			var p := _sample_path(pts, t)
			var tang := _path_tangent(pts, t)
			for sgn: float in [-1.0, 1.0]:
				var ldir: Vector3 = (tang * 0.62 + lat2 * (0.72 * sgn) + out * 0.26 + Vector3.UP * 0.34).normalized()
				var llen := _rng.randf_range(0.024, 0.036)
				_leaf(p, ldir, Vector3.UP + lat2 * _rng.randf_range(-0.40, 0.40),
					llen, llen * _rng.randf_range(0.26, 0.31),
					c_lb, c_lm, c_lt, _rng.randf_range(0.20, 0.42), 0.38, 2)
		# Мелкие листья в основании побега (гуще у земли).
		for j in 3:
			var ba := az + TAU * float(j) / 3.0 + _rng.randf_range(-0.3, 0.3)
			var bdir := (Vector3(sin(ba), 0.0, cos(ba)) + Vector3.UP * 0.55).normalized()
			_leaf(base + Vector3(0.0, 0.010, 0.0), bdir, Vector3.UP, _rng.randf_range(0.022, 0.032),
				_rng.randf_range(0.007, 0.010), c_lb, c_lm, c_lt, 0.30, 0.35, 1)
		var tip := pts[pts.size() - 1] as Vector3
		var tdir := _path_tangent(pts, 1.0)
		for f in _rng.randi_range(4, 6):
			var fo := Vector3(_rng.randf_range(-0.011, 0.011), _rng.randf_range(0.0, 0.016), _rng.randf_range(-0.011, 0.011))
			var fn := (Vector3.UP * 0.78 + out * 0.32 + tdir * 0.2
				+ Vector3(_rng.randf_range(-0.22, 0.22), 0.0, _rng.randf_range(-0.22, 0.22))).normalized()
			_flower(tip + fo, fn, _rng.randf_range(0.010, 0.014), 5, c_ctr, c_in, c_out,
				_rng.randf() * TAU, false)
		for b in 2:
			var bd := (tdir * 0.7 + out * 0.4 + Vector3(_rng.randf_range(-0.4, 0.4), 0.3, _rng.randf_range(-0.4, 0.4))).normalized()
			_bud(tip + Vector3(_rng.randf_range(-0.009, 0.009), _rng.randf_range(-0.004, 0.006), _rng.randf_range(-0.009, 0.009)),
				bd, _rng.randf_range(0.006, 0.009), c_in, c_out)


# ---------------------------------------------------------------------------
# Золотой корень: розетка мясистых листьев, золотистый каудекс и щитки цветков
# ---------------------------------------------------------------------------

func _build_golden_root() -> void:
	var c_lb := Color(0.08, 0.16, 0.07)
	var c_lm := Color(0.17, 0.33, 0.11)
	var c_lt := Color(0.42, 0.53, 0.20)
	var c_root_a := Color(0.48, 0.32, 0.15)
	var c_root_b := Color(0.76, 0.59, 0.27)
	var c_stem_a := Color(0.36, 0.24, 0.14)
	var c_stem_b := Color(0.42, 0.45, 0.19)
	var c_in := Color(0.85, 0.58, 0.13)
	var c_out := Color(1.0, 0.88, 0.36)
	var c_ctr := Color(1.0, 0.96, 0.74)
	_soil(Vector3.ZERO, 0.165, 0.040, 4)
	# Золотистый корень-каудекс: узловатые отростки с кольцевыми утолщениями.
	for i in 4:
		var a := TAU * float(i) / 4.0 + 0.55 + _rng.randf_range(-0.2, 0.2)
		var out := Vector3(sin(a), 0.0, cos(a))
		var pts: Array = []
		var radii: Array = []
		var cols: Array = []
		for k in 4:
			var t := float(k) / 3.0
			pts.append(out * (0.018 + 0.058 * t) + Vector3(0.0, 0.018 + 0.050 * sin(t * PI * 0.85), 0.0))
			radii.append(lerpf(0.021, 0.009, t) * (1.0 + 0.14 * sin(float(k) * 2.6 + float(i))))
			cols.append(c_root_a.lerp(c_root_b, 0.30 + 0.50 * float(k % 2)))
		_tube(_leaf_tool, pts, radii, cols, 6)
	# Розетка прикорневых мясистых листьев.
	for i in 6:
		var a := TAU * float(i) / 6.0 + _rng.randf_range(-0.15, 0.15)
		var out := Vector3(sin(a), 0.0, cos(a))
		var base := out * 0.028 + Vector3(0.0, 0.028, 0.0)
		var ldir := (out * 0.95 + Vector3.UP * 0.24).normalized()
		_leaf(base, ldir, Vector3.UP + out * 0.3, _rng.randf_range(0.085, 0.112), _rng.randf_range(0.034, 0.044),
			c_lb, c_lm, c_lt, _rng.randf_range(0.25, 0.45), 0.35, 3)
	# Цветоносы с очередными листьями и золотыми щитками.
	for i in 7:
		var a := TAU * float(i) / 7.0 + 0.31 + _rng.randf_range(-0.2, 0.2)
		var out := Vector3(sin(a), 0.0, cos(a))
		var side := Vector3(-out.z, 0.0, out.x)
		var base := out * _rng.randf_range(0.025, 0.06) + Vector3(0.0, 0.03, 0.0)
		var h := _rng.randf_range(0.23, 0.36)
		var lean := _rng.randf_range(0.10, 0.32)
		var bend := _rng.randf_range(-0.06, 0.06)
		var pts: Array = []
		var radii: Array = []
		var cols: Array = []
		for k in 5:
			var t := float(k) / 4.0
			pts.append(base + out * (lean * h * t * t + 0.02 * t) + side * (bend * h * t * t) + Vector3(0.0, h * t, 0.0))
			radii.append(lerpf(0.0075, 0.0028, t))
			cols.append(c_stem_a.lerp(c_stem_b, clampf(t * 1.2, 0.0, 1.0)))
		_tube(_leaf_tool, pts, radii, cols, 5)
		for j in 7:
			var t := clampf(0.12 + 0.72 * float(j) / 6.0 + _rng.randf_range(-0.03, 0.03), 0.08, 0.90)
			var p := _sample_path(pts, t)
			var tang := _path_tangent(pts, t)
			var sgn := 1.0 if j % 2 == 0 else -1.0
			var ldir := (tang * 0.72 + side * (0.62 * sgn) + out * 0.25 + Vector3.UP * 0.15).normalized()
			_leaf(p, ldir, Vector3.UP + out * (0.3 * sgn), _rng.randf_range(0.042, 0.062),
				_rng.randf_range(0.013, 0.017), c_lb, c_lm, c_lt, _rng.randf_range(0.15, 0.35), 0.40, 2)
		var tip := pts[pts.size() - 1] as Vector3
		var tdir := _path_tangent(pts, 1.0)
		for f in _rng.randi_range(12, 16):
			var fa := _rng.randf_range(0.0, TAU)
			var fr := sqrt(_rng.randf()) * 0.052
			var fpos := tip + out * (cos(fa) * fr) + side * (sin(fa) * fr) \
				+ Vector3(0.0, 0.014 - fr * 0.28 + _rng.randf_range(-0.006, 0.010), 0.0)
			var fn := (Vector3.UP * 0.9 + out * 0.28 + side * _rng.randf_range(-0.22, 0.22)).normalized()
			_flower(fpos, fn, _rng.randf_range(0.016, 0.021), 5, c_ctr, c_in, c_out, _rng.randf() * TAU, true)
		for b in 3:
			var ba := _rng.randf_range(0.0, TAU)
			var br := _rng.randf_range(0.02, 0.045)
			var bd := (tdir + out * _rng.randf_range(0.2, 0.6) + side * _rng.randf_range(-0.5, 0.5)).normalized()
			_bud(tip + out * (cos(ba) * br) + side * (sin(ba) * br) + Vector3(0.0, 0.004, 0.0),
				bd, _rng.randf_range(0.007, 0.010), c_in, c_out)


# ---------------------------------------------------------------------------
# Душица: ветвистые стебли с супротивными листьями и лиловыми мутовками
# ---------------------------------------------------------------------------

func _build_oregano() -> void:
	var c_lb := Color(0.07, 0.14, 0.06)
	var c_lm := Color(0.16, 0.28, 0.11)
	var c_lt := Color(0.33, 0.43, 0.17)
	var c_sb := Color(0.33, 0.22, 0.17)
	var c_st := Color(0.28, 0.38, 0.17)
	var c_in := Color(0.42, 0.16, 0.52)
	var c_out := Color(0.72, 0.40, 0.84)
	var c_ctr := Color(0.86, 0.62, 0.80)
	var c_bract := Color(0.36, 0.17, 0.42)
	_soil(Vector3(0.0, 0.0, 0.0), 0.17, 0.032, 5)
	var stems := 17
	for i in stems:
		var az := TAU * float(i) / float(stems) + _rng.randf_range(-0.16, 0.16)
		var out := Vector3(sin(az), 0.0, cos(az))
		var side := Vector3(-out.z, 0.0, out.x)
		var base := out * _rng.randf_range(0.02, 0.08) + Vector3(0.0, 0.02, 0.0)
		var h := _rng.randf_range(0.12, 0.25)
		var lean := _rng.randf_range(0.22, 0.70)
		var bend := _rng.randf_range(-0.08, 0.08)
		var pts: Array = []
		var radii: Array = []
		var cols: Array = []
		for k in 4:
			var t := float(k) / 3.0
			pts.append(base + out * (lean * h * t * t + 0.025 * t) + side * (bend * h * t * t) + Vector3(0.0, h * t, 0.0))
			radii.append(lerpf(0.0056, 0.0022, t))
			cols.append(c_sb.lerp(c_st, clampf(t * 1.25, 0.0, 1.0)))
		_tube(_leaf_tool, pts, radii, cols, 4)
		# Супротивные листья: 6 пар по всему стеблю, кверху мельче.
		for j in 6:
			var t := clampf(0.13 + 0.73 * float(j) / 5.0 + _rng.randf_range(-0.02, 0.02), 0.10, 0.90)
			var p := _sample_path(pts, t)
			var tang := _path_tangent(pts, t)
			for sgn: float in [-1.0, 1.0]:
				var ldir: Vector3 = (side * (0.78 * sgn) + tang * 0.30 + out * 0.20 + Vector3.UP * 0.22).normalized()
				var llen := lerpf(0.052, 0.030, float(j) / 5.0) * _rng.randf_range(0.88, 1.10)
				_leaf(p, ldir, Vector3.UP + side * (0.25 * sgn), llen, llen * 0.45,
					c_lb, c_lm, c_lt, _rng.randf_range(0.18, 0.40), 0.42, 2 if j < 3 else 1)
		# Боковой побег у каждого третьего стебля.
		if i % 3 == 0:
			var fp := _sample_path(pts, 0.58)
			var fdir := (out * _rng.randf_range(0.35, 0.7) + side * (1.0 if (i / 3) % 2 == 0 else -1.0) * 0.75
				+ Vector3.UP * 0.85).normalized()
			var flen := _rng.randf_range(0.07, 0.11)
			var fpts: Array = []
			var frad: Array = []
			var fcols: Array = []
			for k in 3:
				var t := float(k) / 2.0
				fpts.append(fp + fdir * (flen * t) + Vector3.UP * (0.02 * t * t))
				frad.append(lerpf(0.0042, 0.0020, t))
				fcols.append(c_sb.lerp(c_st, 0.5 + 0.5 * t))
			_tube(_leaf_tool, fpts, frad, fcols, 4)
			for j in 2:
				var lp := _sample_path(fpts, 0.35 + 0.35 * float(j))
				for sgn: float in [-1.0, 1.0]:
					var ldir: Vector3 = (side * (sgn * 0.8) + fdir * 0.4 + Vector3.UP * 0.2).normalized()
					_leaf(lp, ldir, Vector3.UP, 0.030, 0.013, c_lb, c_lm, c_lt, 0.25, 0.40, 1)
			var ftip := fpts[fpts.size() - 1] as Vector3
			for f in 4:
				var fa := TAU * float(f) / 4.0 + _rng.randf_range(-0.3, 0.3)
				var fd2 := Vector3(sin(fa), 0.0, cos(fa))
				_flower(ftip + fd2 * 0.008, (Vector3.UP * 0.75 + fd2 * 0.5).normalized(),
					_rng.randf_range(0.010, 0.014), 5, c_ctr, c_in, c_out, _rng.randf() * TAU, false)
		# Верхушечная кисть: прицветники + 2–3 мутовки мелких цветков и бутоны.
		var tip := pts[pts.size() - 1] as Vector3
		for b in 3:
			var ba := TAU * float(b) / 3.0 + _rng.randf_range(-0.3, 0.3)
			var bdir := (Vector3(sin(ba), 0.0, cos(ba)) * 0.85 + Vector3.UP * 0.35).normalized()
			_leaf(tip - Vector3(0.0, 0.012 + 0.008 * float(b), 0.0), bdir, Vector3.UP, 0.022, 0.012,
				c_bract.darkened(0.15), c_bract, c_bract.lightened(0.18), 0.30, 0.30, 1)
		var whorls := 3
		for w in whorls:
			var wpos := tip + Vector3(0.0, -0.026 + 0.022 * float(w), 0.0)
			var fcount := 5 + int(_rng.randf() * 2.0)
			for f in fcount:
				var fa := TAU * float(f) / float(fcount) + _rng.randf_range(-0.25, 0.25) + float(w) * 0.45
				var fd := Vector3(sin(fa), 0.0, cos(fa))
				_flower(wpos + fd * _rng.randf_range(0.008, 0.020) + Vector3(0.0, _rng.randf_range(0.0, 0.006), 0.0),
					(Vector3.UP * 0.75 + fd * 0.55).normalized(), _rng.randf_range(0.013, 0.017), 5,
					c_ctr, c_in, c_out, _rng.randf() * TAU, false)
			for b in 2:
				var ba := _rng.randf_range(0.0, TAU)
				var bd := (Vector3(sin(ba), 0.0, cos(ba)) + Vector3.UP * 0.8).normalized()
				_bud(wpos + Vector3(sin(ba), 0.0, cos(ba)) * 0.014, bd, _rng.randf_range(0.007, 0.010), c_in, c_out)


# ---------------------------------------------------------------------------
# Геометрические примитивы растений (вершинные цвета, без новых материалов)
# ---------------------------------------------------------------------------

func _add_tri(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		na: Vector3, nb: Vector3, nc: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	tool.set_normal(na)
	tool.set_color(ca)
	tool.add_vertex(a)
	tool.set_normal(nb)
	tool.set_color(cb)
	tool.add_vertex(b)
	tool.set_normal(nc)
	tool.set_color(cc)
	tool.add_vertex(c)


func _add_quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3,
		ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	_add_tri(tool, a, b, c, na, nb, nc, ca, cb, cc)
	_add_tri(tool, a, c, d, na, nc, nd, ca, cc, cd)


## Точка на ломаной pts по доле длины t (0..1).
func _sample_path(pts: Array, t: float) -> Vector3:
	var f := clampf(t, 0.0, 1.0) * float(pts.size() - 1)
	var i := mini(int(floor(f)), pts.size() - 2)
	var a: Vector3 = pts[i]
	var b: Vector3 = pts[i + 1]
	return a.lerp(b, f - float(i))


func _path_tangent(pts: Array, t: float) -> Vector3:
	var a := _sample_path(pts, clampf(t - 0.08, 0.0, 1.0))
	var b := _sample_path(pts, clampf(t + 0.08, 0.0, 1.0))
	var d := b - a
	return d.normalized() if d.length_squared() > 1e-9 else Vector3.UP


## Трубка переменного радиуса вдоль ломаной pts (стебли, корни).
func _tube(tool: SurfaceTool, pts: Array, radii: Array, cols: Array, sides: int = 5) -> void:
	var n := pts.size()
	if n < 2:
		return
	var rings: Array = []
	var rnorms: Array = []
	for i in n:
		var p: Vector3 = pts[i]
		var prev: Vector3 = pts[maxi(i - 1, 0)]
		var next: Vector3 = pts[mini(i + 1, n - 1)]
		var tang := next - prev
		if tang.length_squared() < 1e-9:
			tang = Vector3.UP
		tang = tang.normalized()
		var ref := Vector3.RIGHT if absf(tang.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
		var u := tang.cross(ref).normalized()
		var v := tang.cross(u).normalized()
		var ring: Array = []
		var rn: Array = []
		var r = radii[i]
		for s in sides:
			var a := TAU * float(s) / float(sides)
			var off := u * cos(a) + v * sin(a)
			ring.append(p + off * float(r))
			rn.append(off)
		rings.append(ring)
		rnorms.append(rn)
	for i in n - 1:
		var ca: Color = cols[i]
		var cb: Color = cols[i + 1]
		for s in sides:
			var t := (s + 1) % sides
			_add_quad(tool, rings[i][s], rings[i][t], rings[i + 1][t], rings[i + 1][s],
				rnorms[i][s], rnorms[i][t], rnorms[i + 1][t], rnorms[i + 1][s], ca, ca, cb, cb)


## Лист: изогнутая по длине пластинка с V-образным сгибом по центральной жилке.
## segs=1 (4 тр.) — мелкие листья, 2 (8 тр.) — средние, 3 (12 тр.) — крупные.
func _leaf(base: Vector3, dir: Vector3, up: Vector3, length: float, width: float,
		c0: Color, c1: Color, c2: Color, curl: float, fold: float, segs: int) -> void:
	var d := dir.normalized()
	var u := up - d * up.dot(d)
	if u.length_squared() < 1e-6:
		u = Vector3.RIGHT - d * d.x
	u = u.normalized()
	var s := d.cross(u).normalized()
	var n_sec := maxi(segs, 1)
	var left_pts: Array = []
	var mid_pts: Array = []
	var right_pts: Array = []
	var cols: Array = []
	var norms: Array = []
	for i in n_sec + 1:
		var t := float(i) / float(n_sec)
		var p := base + d * (length * t) + u * (curl * length * t * t)
		var wprof := pow(maxf(sin(PI * clampf(t * 0.90 + 0.06, 0.0, 1.0)), 0.0), 0.9) * (1.0 - 0.25 * t * t * t * t)
		var w := width * wprof
		var tang := (d + u * (2.0 * curl * t)).normalized()
		var nrm := tang.cross(s).normalized()
		if nrm.dot(u) < 0.0:
			nrm = -nrm
		var col: Color = c0.lerp(c1, clampf(t * 2.0, 0.0, 1.0)) if t <= 0.5 \
			else c1.lerp(c2, clampf((t - 0.5) * 2.0, 0.0, 1.0))
		left_pts.append(p - s * w)
		right_pts.append(p + s * w)
		mid_pts.append(p + nrm * (w * fold))
		cols.append(col)
		norms.append(nrm)
	for i in n_sec:
		var nl: Vector3 = norms[i]
		var nr: Vector3 = norms[i + 1]
		var cl: Color = cols[i]
		var cr: Color = cols[i + 1]
		var cl_d := cl.darkened(0.14)
		var cr_d := cr.darkened(0.14)
		_add_quad(_leaf_tool, left_pts[i], mid_pts[i], mid_pts[i + 1], left_pts[i + 1],
			nl, nl, nr, nr, cl_d, cl, cr, cr_d)
		_add_quad(_leaf_tool, mid_pts[i], right_pts[i], right_pts[i + 1], mid_pts[i + 1],
			nl, nl, nr, nr, cl, cl_d, cr_d, cr)


## Цветок-звёздочка: rich=false — 5 треугольных лепестков + диск (8 тр.),
## rich=true — лепестки с изгибом из квадра + треугольника (20 тр.).
func _flower(pos: Vector3, normal: Vector3, size: float, petals: int,
		c_center: Color, c_inner: Color, c_outer: Color, rot: float, rich: bool) -> void:
	var n := normal.normalized()
	var ref := Vector3.UP if absf(n.dot(Vector3.UP)) < 0.85 else Vector3.RIGHT
	var u := n.cross(ref).normalized()
	var v := n.cross(u).normalized()
	if not rich:
		for k in petals:
			var a := TAU * float(k) / float(petals) + rot
			var d := u * cos(a) + v * sin(a)
			var sd := -u * sin(a) + v * cos(a)
			var bl := pos + d * (size * 0.12) - sd * (size * 0.20) + n * (size * 0.10)
			var br := pos + d * (size * 0.12) + sd * (size * 0.20) + n * (size * 0.10)
			var tip := pos + d * size + n * (size * 0.34)
			_add_tri(_bloom_tool, bl, br, tip, n, n, (n * 0.7 + d * 0.5).normalized(),
				c_inner, c_inner, c_outer)
		var cpos := pos + n * (size * 0.14)
		var s0 := u * (size * 0.125)
		var s1 := (u * -0.5 + v * 0.866) * (size * 0.125)
		var s2 := (u * -0.5 - v * 0.866) * (size * 0.125)
		_add_tri(_bloom_tool, cpos, cpos + s0, cpos + s1, n, n, n, c_center, c_center, c_center)
		_add_tri(_bloom_tool, cpos, cpos + s1, cpos + s2, n, n, n, c_center, c_center, c_center)
		_add_tri(_bloom_tool, cpos, cpos + s2, cpos + s0, n, n, n, c_center, c_center, c_center)
		return
	for k in petals:
		var a := TAU * float(k) / float(petals) + rot
		var d := u * cos(a) + v * sin(a)
		var sd := -u * sin(a) + v * cos(a)
		var bl := pos + d * (size * 0.10) - sd * (size * 0.16) + n * (size * 0.08)
		var br := pos + d * (size * 0.10) + sd * (size * 0.16) + n * (size * 0.08)
		var ml := pos + d * (size * 0.60) - sd * (size * 0.32) + n * (size * 0.24)
		var mr := pos + d * (size * 0.60) + sd * (size * 0.32) + n * (size * 0.24)
		var tip := pos + d * size + n * (size * 0.40)
		var nn := (n * 0.65 + d * 0.55).normalized()
		var im := c_inner.lerp(c_outer, 0.55)
		_add_quad(_bloom_tool, bl, br, mr, ml, n, n, nn, nn, c_inner, c_inner, im, im)
		_add_tri(_bloom_tool, ml, mr, tip, nn, nn, (n * 0.4 + d * 0.8).normalized(), im, im, c_outer)
	var cpos := pos + n * (size * 0.20)
	for k in 5:
		var a0 := TAU * float(k) / 5.0
		var a1 := TAU * float(k + 1) / 5.0
		var p0 := cpos + (u * cos(a0) + v * sin(a0)) * (size * 0.20)
		var p1 := cpos + (u * cos(a1) + v * sin(a1)) * (size * 0.20)
		_add_tri(_bloom_tool, cpos, p0, p1, n, n, n, c_center, c_center, c_center)


## Бутон: веретеновидный четырёхгранник (4 тр.).
func _bud(pos: Vector3, dir: Vector3, size: float, c0: Color, c1: Color) -> void:
	var d := dir.normalized()
	var ref := Vector3.UP if absf(d.dot(Vector3.UP)) < 0.85 else Vector3.RIGHT
	var u := d.cross(ref).normalized()
	var v := d.cross(u).normalized()
	var ring_c := pos + d * (size * 0.55)
	var apex := pos + d * (size * 1.9)
	var r := size * 0.42
	var p0 := ring_c + u * r
	var p1 := ring_c + v * r
	var p2 := ring_c - u * r
	var p3 := ring_c - v * r
	var cm := c0.lerp(c1, 0.55)
	_add_tri(_bloom_tool, p0, p1, apex, (u + d * 0.4).normalized(), (v + d * 0.4).normalized(), d, c0, cm, c1)
	_add_tri(_bloom_tool, p1, p2, apex, (v + d * 0.4).normalized(), (-u + d * 0.4).normalized(), d, c0, cm, c1)
	_add_tri(_bloom_tool, p2, p3, apex, (-u + d * 0.4).normalized(), (-v + d * 0.4).normalized(), d, c0, cm, c1)
	_add_tri(_bloom_tool, p3, p0, apex, (-v + d * 0.4).normalized(), (u + d * 0.4).normalized(), d, c0, cm, c1)


## Камешек: низкополигональная гранёная галька (10 тр.).
func _pebble(center: Vector3, radii: Vector3, yaw: float, c_top: Color, c_bot: Color) -> void:
	var top := center + Vector3(0.0, radii.y, 0.0)
	var bot := center - Vector3(0.0, radii.y * 0.6, 0.0)
	var ring: Array = []
	for k in 5:
		var a := TAU * float(k) / 5.0 + yaw
		var jr := 0.82 + 0.28 * fposmod(sin(float(k) * 7.1 + yaw * 3.3) * 43758.5, 1.0)
		ring.append(center + Vector3(cos(a) * radii.x * jr, radii.y * 0.15, sin(a) * radii.z * jr))
	for k in 5:
		var a: Vector3 = ring[k]
		var b: Vector3 = ring[(k + 1) % 5]
		var na := (a - center).normalized()
		var nb := (b - center).normalized()
		var cm := c_bot.lerp(c_top, 0.55)
		_add_tri(_leaf_tool, a, b, top, na, nb, Vector3.UP, cm, cm, c_top)
		_add_tri(_leaf_tool, b, a, bot, nb, na, Vector3.DOWN, c_bot, c_bot, c_bot.darkened(0.25))


## Травинка: изогнутая лента из двух квадраов (4 тр.).
func _grass_blade(pos: Vector3, dir: Vector3, length: float, width: float, c0: Color, c1: Color) -> void:
	var d := dir.normalized()
	var side := d.cross(Vector3.UP)
	if side.length_squared() < 1e-5:
		side = Vector3.RIGHT
	side = side.normalized()
	var p0 := pos
	var p1 := pos + d * (length * 0.5) + Vector3(0.0, length * 0.05, 0.0)
	var p2 := pos + d * length + Vector3(0.0, length * 0.14, 0.0) + side * (width * 0.45)
	var n := side.cross(d).normalized()
	var cm := c0.lerp(c1, 0.5)
	_add_quad(_leaf_tool, p0 - side * width, p0 + side * width, p1 + side * (width * 0.75), p1 - side * (width * 0.75),
		n, n, n, n, c0, c0, cm, cm)
	_add_quad(_leaf_tool, p1 - side * (width * 0.75), p1 + side * (width * 0.75), p2 + side * (width * 0.2), p2 - side * (width * 0.2),
		n, n, n, n, cm, cm, c1, c1)


## Земляная подушка под кустиком: тёмная земля с мшистыми пятнами, камешки и
## травинки по кромке — растение «сидит» на земле, а не парит над ней.
func _soil(center: Vector3, radius: float, height: float, pebbles: int) -> void:
	var seg := 16
	var c_edge := Color(0.20, 0.14, 0.09)
	var c_mid := Color(0.27, 0.19, 0.12)
	var c_moss := Color(0.22, 0.27, 0.12)
	var c_top := Color(0.31, 0.23, 0.14)
	var r0: Array = []
	var r1: Array = []
	var n0: Array = []
	var n1: Array = []
	for s in seg:
		var a := TAU * float(s) / float(seg)
		var wob := 1.0 + 0.09 * sin(a * 3.0 + float(herb_index)) + 0.05 * sin(a * 5.0 + 1.7)
		r0.append(center + Vector3(sin(a) * radius * wob, 0.0, cos(a) * radius * wob))
		r1.append(center + Vector3(sin(a) * radius * 0.58 * wob, height * 0.72, cos(a) * radius * 0.58 * wob))
		n0.append(Vector3(sin(a), 0.5, cos(a)).normalized())
		n1.append(Vector3(sin(a) * 0.46, 1.0, cos(a) * 0.46).normalized())
	var top := center + Vector3(0.0, height, 0.0)
	for s in seg:
		var t := (s + 1) % seg
		var am := TAU * (float(s) + 0.5) / float(seg)
		var col0 := c_edge.lerp(c_moss, clampf(0.35 + 0.25 * sin(am * 4.0 + 1.1), 0.0, 1.0))
		var col1 := c_mid.lerp(c_moss, clampf(0.25 + 0.22 * sin(am * 3.0), 0.0, 1.0))
		_add_quad(_leaf_tool, r0[s], r0[t], r1[t], r1[s], n0[s], n0[t], n1[t], n1[s], col0, col0, col1, col1)
		_add_tri(_leaf_tool, r1[s], r1[t], top, n1[s], n1[t], Vector3.UP, col1, col1, c_top)
	for i in pebbles:
		var pa := TAU * float(i) / float(maxi(pebbles, 1)) + 0.7 + _rng.randf_range(-0.3, 0.3)
		var pr := radius * _rng.randf_range(0.70, 0.96)
		var sz := _rng.randf_range(0.012, 0.022)
		_pebble(Vector3(center.x + sin(pa) * pr, sz * 0.32, center.z + cos(pa) * pr),
			Vector3(sz, sz * 0.60, sz * _rng.randf_range(0.75, 1.15)), _rng.randf() * TAU,
			Color(0.52, 0.49, 0.42), Color(0.30, 0.28, 0.25))
	for i in 8:
		var ga := _rng.randf_range(0.0, TAU)
		var gr := radius * _rng.randf_range(0.72, 1.05)
		var gh := _rng.randf_range(0.028, 0.055)
		var gd := Vector3(sin(ga) * 0.28 + _rng.randf_range(-0.2, 0.2), 1.0,
			cos(ga) * 0.28 + _rng.randf_range(-0.2, 0.2)).normalized()
		var dry := _rng.randf() < 0.2
		_grass_blade(Vector3(center.x + sin(ga) * gr, 0.0, center.z + cos(ga) * gr), gd, gh,
			_rng.randf_range(0.003, 0.005),
			Color(0.36, 0.31, 0.16) if dry else Color(0.10, 0.19, 0.075),
			Color(0.62, 0.53, 0.28) if dry else Color(0.28, 0.40, 0.15))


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
