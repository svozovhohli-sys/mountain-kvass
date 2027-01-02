extends InteractableBase
## Ярмарка на перевале (Акт IV): три этапа (весна / лето / осень), судьи
## просят квас «к жаре», «к мясу» и «детям» — игрок сдаёт партию из трёх
## сортов (StoryQuests.FAIR_STAGES). После летней ярмарки открывается рецепт
## «Легенды долины» и начинается большой шторм; после осенней — золотой знак
## качества (+20% к цене кваса). Стоит в городе у дороги, видна всегда.

const StoryQuestsScript := preload("res://core/story_quests.gd")
const NODE_GROUP := "fair"
const MINIGAME_LAYER_GROUP := "minigame_layer"
const DIALOG_ID := "fair"
const DialogPlayerScript := preload("res://ui/dialog_player.gd")
const DialogLibraryScript := preload("res://core/dialog_library.gd")

var _dialog: Node = null
var _stand: Node3D = null


func _ready() -> void:
	super._ready()
	add_to_group(NODE_GROUP)
	_build_collider()
	_build_visual()
	EventBus.state_changed.connect(_on_state_changed)
	_refresh()


func _build_collider() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(5.4, 2.6, 2.4)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 1.3, 0.0)
	add_child(collision)


func _mat(color: Color, roughness: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	parent.add_child(instance)


func _cyl(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material,
		rot: Vector3 = Vector3.ZERO) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.rotation = rot
	parent.add_child(instance)


# --- детали ярмарки (в общем батче KvassModels.Builder: 1 материал = 1 surface) ---

## Бутылка кваса: донце в base, янтарное стекло, бумажная этикетка и пробка.
func _bottle(b: KvassModels.Builder, base: Vector3) -> void:
	b.lathe("amber", base, [Vector2(0.040, 0.0), Vector2(0.047, 0.02), Vector2(0.047, 0.14),
		Vector2(0.033, 0.185), Vector2(0.017, 0.215), Vector2(0.017, 0.272)], 8)
	b.cyl("paper", base + Vector3(0.0, 0.085, 0.0), 0.0495, 0.0495, 0.062, 8)
	b.cyl("paper", base + Vector3(0.0, 0.282, 0.0), 0.02, 0.018, 0.026, 6)


## Глиняный горшок с открытым горлом (посуда).
func _pot(b: KvassModels.Builder, pos: Vector3, s: float) -> void:
	var prof := [Vector2(0.058, 0.0), Vector2(0.092, 0.045), Vector2(0.102, 0.11),
		Vector2(0.084, 0.165), Vector2(0.096, 0.20), Vector2(0.078, 0.20),
		Vector2(0.070, 0.13), Vector2(0.0, 0.115)]
	var scaled: Array = []
	for p: Vector2 in prof:
		scaled.append(Vector2(p.x * s, p.y * s))
	b.lathe("shirt", pos, scaled, 10)


## Плетёная корзина-чаша с плоским дном (для хлеба и капусты).
func _basket(b: KvassModels.Builder, pos: Vector3, r: float, h: float) -> void:
	b.lathe("pine", pos, [Vector2(r * 0.62, 0.0), Vector2(r * 0.92, h * 0.30),
		Vector2(r, h * 0.82), Vector2(r * 0.94, h), Vector2(r * 0.84, h)], 12)
	b.lathe("dark", pos + Vector3(0.0, h * 0.96, 0.0), [Vector2(r * 0.84, 0.0), Vector2(r * 0.97, 0.0),
		Vector2(r * 0.97, 0.022), Vector2(r * 0.84, 0.022)], 12, Vector3.ZERO, false, false)


## Бочка: пузатое тело вращения, железные обручи, крышка.
func _barrel(b: KvassModels.Builder, base: Vector3, r: float, h: float) -> void:
	b.lathe("oak", base, [Vector2(r * 0.78, 0.0), Vector2(r * 0.95, h * 0.28),
		Vector2(r, h * 0.5), Vector2(r * 0.93, h * 0.78), Vector2(r * 0.78, h)], 12)
	b.cyl("dark", base + Vector3(0.0, h + 0.005, 0.0), r * 0.76, r * 0.76, 0.02, 12)
	for hoop: Array in [[0.16, 0.865], [0.5, 1.004], [0.84, 0.885]]:
		var rho: float = r * float(hoop[1])
		b.lathe("iron", base + Vector3(0.0, h * float(hoop[0]), 0.0),
			[Vector2(rho, -0.02), Vector2(rho + 0.011, -0.02), Vector2(rho + 0.011, 0.02),
			Vector2(rho, 0.02), Vector2(rho, -0.02)], 12, Vector3.ZERO, false, false)


## Флажок-треугольник остриём вниз в плоскости XY (толщина по Z).
func _pennant(b: KvassModels.Builder, key: String, tip: Vector3, w: float, h: float) -> void:
	b.extrude(key, [Vector2(tip.x - w * 0.5, tip.y + h), Vector2(tip.x + w * 0.5, tip.y + h),
		Vector2(tip.x, tip.y)], tip.z - 0.008, tip.z + 0.008)


## Гирлянда-свага между двумя точками: провисающая нить и флажки.
func _swag(b: KvassModels.Builder, a: Vector3, c: Vector3, z: float, sag: float) -> void:
	var pts: Array = []
	for i in 7:
		var t := float(i) / 6.0
		var p := a.lerp(c, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		p.z = z
		pts.append(p)
	b.tube("dark", pts, 0.012, 5)
	var colors := ["red", "linen", "blue"]
	for i in 5:
		var t2 := (float(i) + 0.5) / 5.0
		var p2 := a.lerp(c, t2)
		p2.y -= sag * 4.0 * t2 * (1.0 - t2)
		_pennant(b, colors[i % 3], Vector3(p2.x, p2.y - 0.03, z + 0.012), 0.13, 0.17)


## Фонарь, подвешенный на top (конец кронштейна).
func _lantern(b: KvassModels.Builder, top: Vector3) -> void:
	b.box("dark", top + Vector3(0.0, -0.07, 0.0), Vector3(0.016, 0.14, 0.016))
	b.lathe("iron", top + Vector3(0.0, -0.20, 0.0), [Vector2(0.088, 0.0), Vector2(0.088, 0.016),
		Vector2(0.032, 0.062), Vector2(0.0, 0.066)], 8)
	b.cyl("glow", top + Vector3(0.0, -0.272, 0.0), 0.055, 0.052, 0.14, 8)
	b.cyl("iron", top + Vector3(0.0, -0.355, 0.0), 0.068, 0.072, 0.026, 8)


## Лошадка карусели: корпус, шея, голова, ноги и хвост вдоль касательной.
func _carousel_horse(b: KvassModels.Builder, center: Vector3, angle: float) -> void:
	var radial := Vector3(cos(angle), 0.0, sin(angle))
	var tangent := Vector3(-sin(angle), 0.0, cos(angle))
	var yaw := atan2(-tangent.z, tangent.x)
	b.box("pine", center, Vector3(0.14, 0.062, 0.048), Vector3(0.0, yaw, 0.0))
	b.box("pine", center + tangent * 0.058 + Vector3(0.0, 0.055, 0.0), Vector3(0.045, 0.09, 0.04),
		Vector3(0.0, yaw, -0.35))
	b.box("pine", center + tangent * 0.095 + Vector3(0.0, 0.098, 0.0), Vector3(0.08, 0.042, 0.038),
		Vector3(0.0, yaw, -0.15))
	b.box("dark", center - tangent * 0.075 + Vector3(0.0, 0.012, 0.0), Vector3(0.02, 0.075, 0.02),
		Vector3(0.0, yaw, 0.35))
	for side_t: float in [-1.0, 1.0]:
		for side_r: float in [-1.0, 1.0]:
			var leg := center + tangent * (side_t * 0.045) + radial * (side_r * 0.017) + Vector3(0.0, -0.075, 0.0)
			b.box("dark", leg, Vector3(0.017, 0.10, 0.017), Vector3(0.0, yaw, side_t * 0.18))


func _build_visual() -> void:
	# Карточка зовёт _build_visual до add_child, а _ready — ещё раз: второй вызов пропускаем.
	if _stand != null:
		return
	_stand = Node3D.new()
	_stand.name = "Fair"
	add_child(_stand)
	var b := KvassModels.Builder.new()
	var canvas_names := [["red", "linen"], ["blue", "linen"]]
	var stall_x := [-1.74, 1.74]
	var pitch := deg_to_rad(13.0)
	var s_pitch := sin(pitch)
	var c_pitch := cos(pitch)

	# Два прилавка-навеса по краям: столбы, дощатый прилавок, полосатый шатёр
	# с фестонами, товар у каждого свой.
	for si in 2:
		var cx: float = float(stall_x[si])
		var col_a: String = canvas_names[si][0]
		var col_b: String = canvas_names[si][1]
		for sx: float in [-0.82, 0.82]:
			b.box("dark", Vector3(cx + sx, 1.14, 0.62), Vector3(0.11, 2.28, 0.11))
			b.box("dark", Vector3(cx + sx, 1.30, -0.48), Vector3(0.11, 2.60, 0.11))
			b.box("dark", Vector3(cx + sx, 0.05, 0.62), Vector3(0.24, 0.10, 0.30))
			b.box("dark", Vector3(cx + sx, 0.05, -0.48), Vector3(0.24, 0.10, 0.30))
			# Подкосы под навес.
			b.beam("dark", Vector3(cx + sx * 0.90, 1.94, 0.62), Vector3(cx + sx * 0.58, 2.22, 0.62), 0.055)
		b.box("dark", Vector3(cx, 2.26, 0.62), Vector3(1.86, 0.09, 0.10))
		b.box("dark", Vector3(cx, 2.58, -0.48), Vector3(1.86, 0.09, 0.10))
		# Прилавок: столешница, дощатый перед, рама, нижняя полка.
		b.box("oak", Vector3(cx, 0.955, 0.30), Vector3(1.86, 0.07, 0.74))
		for i in 7:
			b.box("oak", Vector3(cx - 0.75 + 0.25 * float(i), 0.52, 0.625), Vector3(0.235, 0.80, 0.04))
		b.box("dark", Vector3(cx, 0.10, 0.63), Vector3(1.84, 0.09, 0.07))
		b.box("dark", Vector3(cx, 0.90, 0.63), Vector3(1.84, 0.07, 0.07))
		for sx2: float in [-0.87, 0.87]:
			b.box("dark", Vector3(cx + sx2, 0.52, 0.62), Vector3(0.09, 0.86, 0.08))
		# Боковины прилавка — из четырёх досок с зазорами и укосиной.
		for sx2: float in [-0.88, 0.88]:
			for k in 4:
				b.box("oak", Vector3(cx + sx2, 0.165 + 0.205 * float(k), 0.20),
					Vector3(0.045, 0.185, 0.80))
			b.beam("dark", Vector3(cx + sx2, 0.14, -0.14), Vector3(cx + sx2, 0.88, 0.54), 0.05)
		b.box("pine", Vector3(cx, 0.34, 0.28), Vector3(1.70, 0.045, 0.60))
		# Полосатый скат: 6 полос, перед ниже переда, зад выше.
		for i in 6:
			var key := col_a if i % 2 == 0 else col_b
			var ox := -0.775 + 0.31 * float(i)
			b.box(key, Vector3(cx + ox, 2.44, 0.12), Vector3(0.305, 0.045, 1.72), Vector3(pitch, 0.0, 0.0))
			# Фестон-полукруг под передней кромкой (полудиск, верх примыкает к скату).
			var fy := 2.44 - 0.86 * s_pitch
			var fz := 0.12 + 0.86 * c_pitch
			var scallop: Array = []
			for k in 9:
				var fa := PI + PI * float(k) / 8.0
				scallop.append(Vector2(cx + ox + 0.15 * cos(fa), fy + 0.15 * sin(fa)))
			b.extrude(key, scallop, fz - 0.012, fz + 0.022)
		# Товар на прилавке (столешница y = 0.99).
		var ct := 0.99
		if si == 0:
			# Левая лавка: квасной бочонок с краником, бутыли, корзина с хлебом.
			var kx := cx - 0.56
			_barrel(b, Vector3(kx, ct, 0.22), 0.17, 0.36)
			b.cyl("brass", Vector3(kx, ct + 0.11, 0.22 + 0.175), 0.024, 0.022, 0.08, 8, Vector3(90.0, 0.0, 0.0))
			b.box("brass", Vector3(kx, ct + 0.135, 0.435), Vector3(0.018, 0.08, 0.018))
			b.box("oak", Vector3(kx, ct + 0.175, 0.435), Vector3(0.06, 0.022, 0.022))
			for i in 4:
				_bottle(b, Vector3(cx - 0.24 + 0.115 * float(i), ct, 0.49))
			_basket(b, Vector3(cx + 0.36, ct, 0.34), 0.24, 0.17)
			b.ball("bread", Vector3(cx + 0.24, ct + 0.19, 0.30), Vector3(0.12, 0.07, 0.085), 8, 4)
			b.ball("bread", Vector3(cx + 0.45, ct + 0.19, 0.34), Vector3(0.12, 0.07, 0.08), 8, 4)
			b.ball("bread", Vector3(cx + 0.36, ct + 0.225, 0.44), Vector3(0.15, 0.065, 0.07), 8, 4)
			b.ball("bread", Vector3(cx + 0.30, ct + 0.255, 0.24), Vector3(0.13, 0.055, 0.065), 8, 4)
			# Кружка-ковш на прилавке.
			b.lathe("oak", Vector3(cx + 0.66, ct, 0.50), [Vector2(0.055, 0.0), Vector2(0.062, 0.02),
				Vector2(0.062, 0.12), Vector2(0.052, 0.12), Vector2(0.05, 0.03), Vector2(0.0, 0.025)], 8)
		else:
			# Правая лавка: глиняные горшки, сыры на полотне, яблоки в ящике, ткани.
			_pot(b, Vector3(cx - 0.66, ct, 0.32), 1.05)
			_pot(b, Vector3(cx - 0.44, ct, 0.14), 0.80)
			_pot(b, Vector3(cx - 0.24, ct, 0.34), 0.92)
			b.box("linen", Vector3(cx + 0.14, ct + 0.008, 0.30), Vector3(0.46, 0.016, 0.42))
			b.lathe("ochre", Vector3(cx + 0.04, ct + 0.016, 0.28), [Vector2(0.125, 0.0),
				Vector2(0.135, 0.025), Vector2(0.13, 0.07), Vector2(0.0, 0.07)], 10)
			b.lathe("ochre", Vector3(cx + 0.07, ct + 0.086, 0.31), [Vector2(0.10, 0.0),
				Vector2(0.108, 0.022), Vector2(0.102, 0.062), Vector2(0.0, 0.062)], 10)
			b.lathe("ochre", Vector3(cx + 0.30, ct + 0.016, 0.42), [Vector2(0.075, 0.0),
				Vector2(0.082, 0.02), Vector2(0.078, 0.05), Vector2(0.0, 0.05)], 8)
			KvassModels._crate(b, Vector3(cx + 0.56, ct, 0.38), Vector3(0.36, 0.24, 0.26))
			for k in 5:
				var ax := cx + 0.47 + 0.09 * float(k % 3) + 0.02 * float(k >> 1)
				b.ball("red", Vector3(ax, ct + 0.225 + 0.02 * float(k >> 1), 0.38 - 0.07 + 0.12 * float(k % 2)),
					Vector3(0.055, 0.052, 0.055), 8, 4)
				if k % 3 == 1:
					b.box("dark", Vector3(ax, ct + 0.275, 0.38 - 0.07 + 0.12 * float(k % 2)),
						Vector3(0.012, 0.03, 0.012))
			# Стопка сложенных тканей и свисающий край.
			var cloth_keys := ["green", "linen", "blue", "green"]
			for k in 4:
				b.box(cloth_keys[k], Vector3(cx + 0.46, ct + 0.03 + 0.052 * float(k), 0.02),
					Vector3(0.32, 0.046, 0.24), Vector3(0.0, 0.05 * float(k - 1), 0.0))
			b.box("blue", Vector3(cx + 0.62, ct - 0.10, 0.655), Vector3(0.24, 0.34, 0.025),
				Vector3(-0.14, 0.0, 0.0))
			b.cyl("amber", Vector3(cx - 0.06, ct + 0.07, 0.52), 0.055, 0.06, 0.14, 8)
			b.cyl("linen", Vector3(cx - 0.06, ct + 0.15, 0.52), 0.058, 0.062, 0.03, 8)
			b.cyl("paper", Vector3(cx - 0.06, ct + 0.075, 0.52), 0.057, 0.057, 0.05, 8)

	# Центральные ворота с вывеской «ЯРМАРКА» и столик с каруселью.
	for sx: float in [-0.56, 0.56]:
		b.box("dark", Vector3(sx, 1.43, 0.50), Vector3(0.12, 2.86, 0.12))
		b.box("dark", Vector3(sx, 0.06, 0.50), Vector3(0.26, 0.12, 0.34))
		b.beam("dark", Vector3(sx * 0.72, 2.12, 0.50), Vector3(sx * 0.30, 2.32, 0.50), 0.06)
	b.box("dark", Vector3(0.0, 2.84, 0.50), Vector3(1.38, 0.09, 0.11))
	b.box("dark", Vector3(0.0, 2.56, 0.50), Vector3(1.98, 0.52, 0.07))
	b.box("red", Vector3(0.0, 2.56, 0.545), Vector3(1.84, 0.38, 0.03))
	b.box("red", Vector3(0.0, 2.56, 0.455), Vector3(1.84, 0.38, 0.03))
	for sz: float in [-1.0, 1.0]:
		var zface: float = 0.5 + sz * 0.052
		b.box("linen", Vector3(0.0, 2.56 + 0.20, zface), Vector3(1.88, 0.032, 0.022))
		b.box("linen", Vector3(0.0, 2.56 - 0.20, zface), Vector3(1.88, 0.032, 0.022))
		for dx: float in [-0.78, 0.78]:
			b.box("linen", Vector3(dx, 2.56, zface), Vector3(0.10, 0.10, 0.022), Vector3(0.0, 0.0, PI * 0.25))
			b.ball("brass", Vector3(dx, 2.56, zface + sz * 0.012), Vector3(0.03, 0.03, 0.018), 6, 3)
	b.ball("brass", Vector3(0.0, 2.94, 0.50), Vector3(0.055, 0.075, 0.055), 8, 4)
	for sx: float in [-0.56, 0.56]:
		b.ball("brass", Vector3(sx, 2.88, 0.50), Vector3(0.042, 0.042, 0.042), 6, 3)

	# Столик с мини-каруселью.
	b.box("oak", Vector3(0.0, 0.865, 0.34), Vector3(1.10, 0.07, 0.64))
	for sx: float in [-0.42, 0.42]:
		b.box("dark", Vector3(sx, 0.43, 0.34), Vector3(0.07, 0.82, 0.50))
	b.box("dark", Vector3(0.0, 0.22, 0.34), Vector3(0.84, 0.06, 0.08))
	b.box("red", Vector3(0.0, 0.905, 0.34), Vector3(0.86, 0.016, 0.66))
	b.box("red", Vector3(0.0, 0.82, 0.665), Vector3(0.86, 0.18, 0.022))
	var car := Vector3(0.0, 0.92, 0.36)
	b.cyl("dark", car + Vector3(0.0, 0.03, 0.0), 0.30, 0.28, 0.07, 12)
	b.lathe("red", car + Vector3(0.0, 0.065, 0.0), [Vector2(0.30, 0.0), Vector2(0.31, 0.0),
		Vector2(0.31, 0.022), Vector2(0.28, 0.03)], 12, Vector3.ZERO, false, false)
	b.cyl("brass", car + Vector3(0.0, 0.36, 0.0), 0.024, 0.022, 0.70, 8)
	b.lathe("red", car + Vector3(0.0, 0.66, 0.0), [Vector2(0.33, 0.0), Vector2(0.30, 0.035),
		Vector2(0.10, 0.19), Vector2(0.03, 0.235), Vector2(0.0, 0.24)], 12)
	b.lathe("linen", car + Vector3(0.0, 0.655, 0.0), [Vector2(0.325, 0.0), Vector2(0.338, 0.0),
		Vector2(0.338, 0.045), Vector2(0.325, 0.045), Vector2(0.325, 0.0)], 12, Vector3.ZERO, false, false)
	b.ball("brass", car + Vector3(0.0, 0.93, 0.0), Vector3(0.045, 0.06, 0.045), 8, 4)
	for k in 4:
		var ca := PI * 0.25 + PI * 0.5 * float(k)
		var radial := Vector3(cos(ca), 0.0, sin(ca))
		var hc := car + radial * 0.21 + Vector3(0.0, 0.37, 0.0)
		b.cyl("brass", car + radial * 0.21 + Vector3(0.0, 0.36, 0.0), 0.013, 0.013, 0.60, 6)
		_carousel_horse(b, hc, ca)

	# Фонари: два на воротах и два на внешних столбах прилавков.
	for sx: float in [-1.0, 1.0]:
		b.box("iron", Vector3(sx * 0.70, 2.06, 0.56), Vector3(0.26, 0.028, 0.028))
		_lantern(b, Vector3(sx * 0.82, 2.05, 0.56))
	for sx: float in [-1.0, 1.0]:
		b.box("iron", Vector3(sx * 2.52, 2.02, 0.66), Vector3(0.028, 0.028, 0.22))
		_lantern(b, Vector3(sx * 2.52, 2.01, 0.76))

	# Гирлянды флажков перед навесами: кронштейны на столбах и провисающая нить.
	for sx: float in [-1.0, 1.0]:
		b.box("dark", Vector3(sx * 2.54, 2.14, 0.84), Vector3(0.05, 0.05, 0.44))
		b.beam("dark", Vector3(sx * 2.50, 1.92, 0.64), Vector3(sx * 2.54, 2.12, 1.00), 0.035)
		b.box("dark", Vector3(sx * 0.56, 2.21, 0.77), Vector3(0.05, 0.05, 0.54))
		b.beam("dark", Vector3(sx * 0.56, 2.02, 0.54), Vector3(sx * 0.56, 2.19, 0.98), 0.035)
		_swag(b, Vector3(sx * 2.54, 2.12, 1.05), Vector3(sx * 0.56, 2.19, 1.05), 1.05, 0.20)

	# Прилавок у земли: бочка, ящик с яблоками, мешок и корзина с капустой.
	_barrel(b, Vector3(-2.42, 0.0, 0.84), 0.25, 0.62)
	KvassModels._crate(b, Vector3(-1.02, 0.0, 0.86), Vector3(0.50, 0.28, 0.36))
	for k in 6:
		var gcol := k % 3
		var grow := 1 if k >= 3 else 0
		var ax2 := -1.02 - 0.16 + 0.08 * float(gcol) + 0.02 * float(grow)
		b.ball("red", Vector3(ax2, 0.305 + 0.02 * float(grow), 0.86 - 0.08 + 0.16 * float(k % 2)),
			Vector3(0.058, 0.055, 0.058), 8, 4)
	b.ball("green", Vector3(-1.10, 0.335, 0.86), Vector3(0.06, 0.055, 0.06), 8, 4)
	b.ball("bread", Vector3(1.04, 0.19, 0.84), Vector3(0.17, 0.20, 0.14), 10, 5)
	b.ball("bread", Vector3(1.04, 0.385, 0.84), Vector3(0.075, 0.05, 0.07), 8, 4)
	b.cyl("linen", Vector3(1.04, 0.35, 0.84), 0.06, 0.06, 0.024, 8)
	_basket(b, Vector3(2.42, 0.0, 0.84), 0.27, 0.24)
	b.ball("green", Vector3(2.33, 0.27, 0.82), Vector3(0.095, 0.09, 0.095), 8, 4)
	b.ball("green", Vector3(2.51, 0.27, 0.86), Vector3(0.09, 0.085, 0.09), 8, 4)
	b.ball("green", Vector3(2.42, 0.34, 0.84), Vector3(0.09, 0.085, 0.09), 8, 4)

	_stand.add_child(KvassModels._finish(b, "FairModel"))

	# Вывеска «ЯРМАРКА»: спереди (к дороге, +Z) и сзади — обе читаются.
	var sign := Label3D.new()
	sign.name = "Sign"
	sign.text = "ЯРМАРКА"
	sign.font_size = 68
	sign.pixel_size = 0.0034
	sign.modulate = Color(1.0, 0.94, 0.78)
	sign.outline_size = 12
	sign.outline_modulate = Color(0.12, 0.08, 0.05)
	sign.position = Vector3(0.0, 2.56, 0.585)
	_stand.add_child(sign)
	var back := Label3D.new()
	back.name = "SignBack"
	back.text = "ЯРМАРКА"
	back.font_size = 68
	back.pixel_size = 0.0034
	back.modulate = Color(1.0, 0.94, 0.78)
	back.outline_size = 12
	back.outline_modulate = Color(0.12, 0.08, 0.05)
	back.position = Vector3(0.0, 2.56, 0.415)
	back.rotation_degrees.y = 180.0
	_stand.add_child(back)


func _on_state_changed(_topic: String) -> void:
	_refresh()


func _refresh() -> void:
	pass


func get_prompt(_player: Node) -> String:
	if not StoryQuestsScript.fair_open():
		return "Ярмарка откроется в Акте IV"
	var next: Dictionary = StoryQuestsScript.fair_next()
	if next.is_empty():
		return "Ярмарка: все три этапа пройдены"
	return "[E] Ярмарка: «%s»" % String(next.get("title", ""))


func interact(_player: Node) -> void:
	if _dialog != null:
		return
	if not StoryQuestsScript.fair_open():
		_show_dialog(_player, "closed")
		return
	var next: Dictionary = StoryQuestsScript.fair_next()
	if next.is_empty():
		_show_dialog(_player, "done")
		return
	var items: Dictionary = next.get("items", {})
	var tree := get_tree()
	if StoryQuestsScript.has_items(tree, global_position, items):
		var result: Dictionary = StoryQuestsScript.fair_deliver(tree, global_position)
		if bool(result.get("ok", false)):
			_show_dialog(_player, "delivered", [
				String(next.get("result", "Партия принята!")),
				"Награда: +%d ₽" % int(result.get("reward", 0)),
			])
			return
	var missing := StoryQuestsScript.missing_text(tree, global_position, items)
	_show_dialog(_player, "missing", [
		"%s — %s" % [String(next.get("title", "")), String(next.get("request", ""))],
		"Не хватает: %s. Принеси партию к прилавку (руки, тачка или пикап рядом)." % missing,
	])


func _show_dialog(player: Node, node: String, lines: Array = []) -> void:
	var dialog: Node = DialogPlayerScript.new()
	dialog.name = "FairDialog"
	dialog.finished.connect(_on_dialog_finished)
	dialog.cancelled.connect(_on_dialog_finished)
	_dialog = dialog
	var layer := get_tree().get_first_node_in_group(MINIGAME_LAYER_GROUP)
	if layer != null:
		layer.add_child(dialog)
	else:
		get_tree().root.add_child(dialog)
	dialog.call("open", DialogLibraryScript.load_script(DIALOG_ID), {
		"id": DIALOG_ID, "title": "Ярмарка на перевале", "speaker": "Ярмарка на перевале",
		"npc": self, "player": player, "start": node, "lines": lines, "camera": true,
	})


func _on_dialog_finished(_result: Variant = {}) -> void:
	if _dialog != null:
		if is_instance_valid(_dialog):
			_dialog.queue_free()
		_dialog = null
