class_name ResourcePickup
extends InteractableBase
## Кучка стартовых материалов у сарая: [E] — забрать и она исчезает.
##
## Зачем в мире лежит «готовая» берёза и лом: оба чертежа Фазы 1 должны
## реально крафтиться без консоли, а лес пилить пока нечем. Это не чит,
## а тот же принцип, что «чертёж лежит на верстаке»: материалы — часть мира.
##
## Модель строится по item_id: на глаз видно, что лежит — бухта верёвки,
## брёвна пирамидкой, свёрнутая ткань или куча лома. Иначе в сарае лежали
## пять одинаковых коричневых брусков.

const PILE_COLOR := Color(0.46, 0.36, 0.25)

## Группы item_id, у которых есть свой силуэт (с алиасами из DESIGN).
const ROPE_IDS: Array[String] = ["rope", "hemp_rope", "cord"]
const PINE_IDS: Array[String] = ["pine_wood", "pine_logs", "firewood"]
const BIRCH_IDS: Array[String] = ["birch_wood", "birch_logs"]
const CLOTH_IDS: Array[String] = ["cloth", "fabric"]
const SCRAP_IDS: Array[String] = ["scrap_metal", "scrap", "metal_scrap"]

## Палитра — в тон KvassModels, чтобы кучки не выбивались из долины.
const ROPE_COLOR := Color(0.88, 0.82, 0.64)
const PINE_BARK := Color(0.58, 0.33, 0.16)
const PINE_CUT := Color(0.84, 0.66, 0.42)
const BIRCH_BARK := Color(0.94, 0.91, 0.82)
const BIRCH_MARK := Color(0.30, 0.28, 0.26)
const BIRCH_CUT := Color(0.90, 0.84, 0.68)
const CLOTH_CREAM := Color(0.92, 0.88, 0.76)
const CLOTH_BLUE := Color(0.28, 0.38, 0.56)
const SCRAP_STEEL := Color(0.34, 0.36, 0.39)
const SCRAP_RUST := Color(0.45, 0.27, 0.17)

@export var item_id: String = "birch_wood"
@export var qty: int = 2
@export var display_name: String = "материалы"

var _taken := false
var _visual: Node3D


func _ready() -> void:
	super._ready()
	_build_collision()
	_build_visual()


func get_prompt(_player: Node) -> String:
	if _taken:
		return ""
	return "[E] Забрать: %s ×%d" % [display_name, qty]


func interact(_player: Node) -> void:
	if _taken:
		return
	# Материалы попадают в мир, а не в невидимый инвентарь: сначала в руки,
	# затем в ближайшую тачку. Не приняли никуда — кучка остаётся лежать.
	var given := ItemAccess.give_near(get_tree(), global_position, item_id, qty, false)
	if given <= 0:
		EventBus.notification.emit("Руки заняты: %s остаётся лежать" % display_name)
		return
	if given < qty:
		qty -= given
		EventBus.notification.emit("Взято: %s ×%d (ещё %d осталось)" % [
			display_name, given, qty,
		])
		return
	_taken = true
	EventBus.notification.emit("Взято: %s ×%d" % [display_name, given])
	_set_empty()


func _set_empty() -> void:
	if _visual != null:
		_visual.visible = false
	# Коллайдер убираем отложенно: физика не любит правки из колбэка рейкаста.
	var collision := get_node_or_null("Collision") as CollisionShape3D
	if collision != null:
		collision.set_deferred("disabled", true)


func _build_collision() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.9, 0.6, 0.9)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 0.25, 0.0)
	add_child(collision)


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Pile"
	add_child(_visual)

	var mesh := MeshInstance3D.new()
	mesh.name = "PileMesh"
	mesh.mesh = _item_mesh()
	mesh.material_override = _mesh_material()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(mesh)


# ---------------------------------------------------------------------------
# Модели по item_id
# ---------------------------------------------------------------------------

## Силуэт выбирается по id: одна поверхность с цветом в вершинах, 1 draw call.
func _item_mesh() -> ArrayMesh:
	var cm := ColoredMesh.new()
	if ROPE_IDS.has(item_id):
		_rope(cm)
	elif PINE_IDS.has(item_id):
		_logs(cm, PINE_BARK, PINE_CUT, Color(0.0, 0.0, 0.0, 0.0))
	elif BIRCH_IDS.has(item_id):
		_logs(cm, BIRCH_BARK, BIRCH_CUT, BIRCH_MARK)
	elif CLOTH_IDS.has(item_id):
		_cloth(cm)
	elif SCRAP_IDS.has(item_id):
		_scrap(cm)
	else:
		_pile(cm)
	return cm.commit()


## Моток верёвки: три витка-тора друг на друге, хвост с узлом и свес с катушки.
func _rope(cm: ColoredMesh) -> void:
	var shade := Color(0.63, 0.54, 0.36)
	# Кручёные пряди: косая полоса цвета по виткам и вдоль хвостов.
	var coil_fn := func(i: int, j: int) -> Color:
		var f := 0.5 + 0.5 * sin(TAU * (float(j) / 8.0 + 3.0 * float(i) / 20.0))
		return ROPE_COLOR.lerp(shade, 0.56 * f)
	var tail_fn := func(k: int, s: int) -> Color:
		var f := 0.5 + 0.5 * sin(TAU * (float(s) / 8.0 + 0.55 * float(k)))
		return ROPE_COLOR.lerp(shade, 0.56 * f)
	for entry in [
		# центр, R, r, yaw°, овал (x, z), наклон (x, z)°
		[Vector3(0.0, 0.042, 0.0), 0.200, 0.042, 4.0, Vector2(1.0, 0.97), Vector2(0.0, 0.0)],
		[Vector3(0.014, 0.128, -0.008), 0.186, 0.042, -15.0, Vector2(1.0, 0.94), Vector2(0.0, 0.0)],
		[Vector3(-0.012, 0.212, 0.010), 0.170, 0.042, 20.0, Vector2(0.97, 1.0), Vector2(-0.5, 0.4)],
	]:
		var tilt: Vector2 = entry[5]
		var basis := Basis(Vector3.UP, deg_to_rad(float(entry[3]))) \
			* Basis(Vector3.RIGHT, deg_to_rad(tilt.x)) \
			* Basis(Vector3.BACK, deg_to_rad(tilt.y))
		cm.torus_smooth(entry[0], float(entry[1]), float(entry[2]), 20, 8, basis,
			ROPE_COLOR, coil_fn, entry[4])
	# Хвост, уходящий вправо и заканчивающийся узлом.
	cm.tube([
		Vector3(0.068, 0.042, 0.188), Vector3(0.141, 0.042, 0.141),
		Vector3(0.208, 0.042, 0.108), Vector3(0.280, 0.042, 0.090),
		Vector3(0.335, 0.043, 0.108), Vector3(0.356, 0.046, 0.145),
		Vector3(0.346, 0.047, 0.170), Vector3(0.326, 0.047, 0.200),
		Vector3(0.300, 0.044, 0.222), Vector3(0.272, 0.042, 0.230),
	], 0.042, 8, ROPE_COLOR, tail_fn)
	cm.torus_smooth(Vector3(0.336, 0.052, 0.185), 0.026, 0.026, 12, 6,
		_axis_basis(Vector3(-0.020, 0.0, 0.030)), ROPE_COLOR.lerp(shade, 0.22))
	# Свободный конец с верхнего витка, спускается на землю слева.
	cm.tube([
		Vector3(-0.118, 0.217, 0.137), Vector3(-0.148, 0.212, 0.098),
		Vector3(-0.198, 0.197, 0.086), Vector3(-0.252, 0.162, 0.084),
		Vector3(-0.290, 0.112, 0.080), Vector3(-0.306, 0.070, 0.070),
		Vector3(-0.308, 0.042, 0.046),
	], 0.042, 8, ROPE_COLOR, tail_fn)


## Брёвна пирамидкой 3-2-1: кора с пятнами, торцы с кольцами, сучки.
## `mark` — цвет берёзовых чёрточек; прозрачный mark — сосна без чёрточек.
func _logs(cm: ColoredMesh, bark: Color, cut: Color, mark: Color) -> void:
	var birch := mark.a > 0.0
	var r := 0.082
	var y2 := 0.221
	var y3 := 0.360
	var specs := [
		# центр, yaw°, длина, seed, сучки [[смещение вдоль оси, угол°, радиус, высота], ...]
		[Vector3(0.008, r, -0.170), 2.0, 0.780, 3, [[-0.165, -35.0, 0.027, 0.030]]],
		[Vector3(-0.012, r, 0.000), -3.5, 0.760, 11, []],
		[Vector3(0.020, r, 0.170), 4.5, 0.720, 7, [[0.125, 100.0, 0.025, 0.028]]],
		[Vector3(0.022, y2, -0.085), -4.0, 0.700, 19, [[-0.115, -35.0, 0.028, 0.032]]],
		[Vector3(-0.020, y2, 0.085), 3.0, 0.750, 23, [[0.155, 35.0, 0.026, 0.030]]],
		[Vector3(-0.010, y3, 0.000), 1.5, 0.730, 31, [[0.075, 18.0, 0.028, 0.031]]],
	]
	for idx in specs.size():
		var spec: Array = specs[idx]
		var knots: Array = spec[4]
		# У берёзы оставляем только видимые спереди сучки, чтобы уложиться в бюджет.
		if birch and (idx == 0 or idx == 3):
			knots = []
		_log(cm, spec[0], float(spec[1]), float(spec[2]), r, int(spec[3]), birch,
			bark, cut, mark, knots)


## Одно бревно вдоль локальной оси X: скруглённая кора, кольцевой спил, сучки.
func _log(cm: ColoredMesh, center: Vector3, yaw: float, length: float, radius: float,
		seed: int, birch: bool, bark: Color, cut: Color, mark: Color, knots: Array) -> void:
	var u := Vector3(cos(deg_to_rad(yaw)), 0.0, -sin(deg_to_rad(yaw)))
	var v := Vector3(sin(deg_to_rad(yaw)), 0.0, cos(deg_to_rad(yaw)))
	var basis := Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.BACK, -PI * 0.5)
	var hl := length * 0.5
	var r_end := radius * 0.87
	var cham := 0.014
	# Скос, кора, скос.
	var profile: Array = [Vector2(r_end, -hl), Vector2(radius, -hl + cham),
		Vector2(radius, hl - cham), Vector2(r_end, hl)]
	var bark_fn := func(i: int, k: int) -> Color:
		var h := _hash01(i, k, seed) * 0.7 + _hash01(i + 5, k + 2, seed + 9) * 0.3
		if birch:
			if k != 1:
				return bark.lerp(Color(0.66, 0.60, 0.50), 0.55)
			if h > 0.78:
				return bark.lerp(Color(0.78, 0.74, 0.66), (h - 0.78) * 2.2)
			return bark.lerp(Color(0.99, 0.98, 0.95), 0.20 + h * 0.45)
		if k != 1:
			return bark.lerp(bark.darkened(0.42), 0.30 + h * 0.45)
		return bark.lerp(bark.darkened(0.45), clampf(0.05 + h * 0.9, 0.0, 1.0)) \
			.lerp(bark.lightened(0.22), maxf(0.0, h - 0.68) * 2.2)
	cm.lathe(center, basis, profile, 16, bark, bark_fn)
	# Торцы: сердцевина темнее, внешнее кольцо — цвет спила.
	var cap_rings: Array = [[0.50, cut.darkened(0.17)], [1.0, cut]]
	cm.disc(center + u * hl, basis, r_end, 16, cap_rings)
	cm.disc(center - u * hl, basis * Basis(Vector3.RIGHT, PI), r_end, 16, cap_rings)
	if birch:
		_birch_marks(cm, center, u, v, radius, hl, cham, seed, mark)
	# Сучки-обрубки, вросшие в кору.
	for kn in knots:
		var dir := (Vector3.UP * cos(deg_to_rad(float(kn[1])))
			+ v * sin(deg_to_rad(float(kn[1])))).normalized()
		var kr: float = kn[2]
		var kh: float = kn[3]
		var kc := center + u * float(kn[0]) + dir * (radius - 0.006)
		var kb := _axis_basis(dir)
		cm.lathe(kc, kb, [Vector2(kr, -0.012), Vector2(kr * 0.92, kh * 0.55),
			Vector2(kr * 0.50, kh)], 8, bark.darkened(0.25), func(i: int, k: int) -> Color:
				return bark.darkened(0.14).lerp(bark.darkened(0.52),
					_hash01(i, k, seed + 3) * 0.45 + 0.15 * float(k)))
		cm.disc(kc + dir * kh, kb, kr * 0.50, 8, [[1.0, bark.darkened(0.46)]])


## Берёзовые чёрточки-лентикулы: короткие тёмные дуги по коре, вровень с ней.
func _birch_marks(cm: ColoredMesh, center: Vector3, u: Vector3, q: Vector3,
		radius: float, hl: float, cham: float, seed: int, mark: Color) -> void:
	for d in 4:
		var a_c := TAU * _hash01(d, 1, seed)
		# Чёрточки только на верхней и боковых сторонах — низ бревна не виден.
		if cos(a_c) < -0.15:
			a_c = PI - a_c
		var s_c := (_hash01(d, 2, seed) * 2.0 - 1.0) * (hl - cham - 0.08)
		var dlen := 0.05 + _hash01(d, 3, seed) * 0.065
		var ang := 0.16 + _hash01(d, 4, seed) * 0.22
		var col := mark.lerp(Color(0.42, 0.38, 0.34), 0.35)
		for j in 2:
			var s0 := s_c - dlen * 0.5 + dlen * 0.5 * float(j)
			var s1 := s0 + dlen * 0.5
			for i in 2:
				var a0 := a_c - ang * 0.5 + ang * 0.5 * float(i)
				var a1 := a0 + ang * 0.5
				var d00 := Vector3.UP * cos(a0) + q * sin(a0)
				var d10 := Vector3.UP * cos(a1) + q * sin(a1)
				var r := radius + 0.0015
				cm.tri_c(center + u * s0 + d00 * r, center + u * s0 + d10 * r,
					center + u * s1 + d10 * r, d00, d10, d10, col, col, col)
				cm.tri_c(center + u * s0 + d00 * r, center + u * s1 + d10 * r,
					center + u * s1 + d00 * r, d00, d10, d00, col, col, col)


## Ткань: два волнистых рулона с перевязкой и распущенное волнистое полотно.
func _cloth(cm: ColoredMesh) -> void:
	var cream := CLOTH_CREAM
	var cream_dark := cream.darkened(0.16)
	var cream_mid := cream.darkened(0.07)
	var blue := CLOTH_BLUE
	var blue_dark := blue.darkened(0.20)
	var blue_mid := blue.darkened(0.08)
	var blue_hi := blue.lightened(0.16)
	var roll_b := _axis_basis(Vector3.RIGHT)

	# Большой кремовый рулон с синими полосами (вдоль X).
	var r1 := 0.112
	var l1 := 0.50
	var c1 := Vector3(-0.020, r1, -0.075)
	var col1 := func(i: int, k: int) -> Color:
		if i == 9 or i == 10 or i == 15:
			return blue.lerp(blue_mid, 0.5 if i == 10 else 0.0)
		return cream.lerp(cream_mid, 0.30 if (i + k * 2) % 4 == 0 else 0.0)
	cm.roll(c1, roll_b, l1, r1, 7, 18, cream, col1, 0.032, 0.4, 0.001)
	var cap1: Array = [[0.24, cream.darkened(0.42)], [0.56, cream], [1.0, cream_mid]]
	cm.disc(c1 + Vector3(l1 * 0.5, 0.0, 0.0), roll_b, r1, 18, cap1)
	cm.disc(c1 - Vector3(l1 * 0.5, 0.0, 0.0), roll_b * Basis(Vector3.RIGHT, PI), r1, 18, cap1)

	# Малый синий рулон с кремовыми полосками — лежит сверху, чуть наискось.
	var r2 := 0.072
	var l2 := 0.40
	var c2 := Vector3(-0.075, 0.288, -0.071)
	var roll_b2 := Basis(Vector3.UP, deg_to_rad(-5.0)) * roll_b
	var axis2 := (roll_b2 * Vector3.UP).normalized()
	var col2 := func(i: int, k: int) -> Color:
		if i == 7 or i == 11:
			return cream.lerp(cream_mid, 0.25)
		return blue.lerp(blue_mid, 0.35 if (i * 2 + k) % 5 == 0 else 0.0)
	cm.roll(c2, roll_b2, l2, r2, 7, 14, blue, col2, 0.030, 1.7)
	var cap2: Array = [[0.26, blue.darkened(0.46)], [0.58, blue_hi], [1.0, blue_dark]]
	cm.disc(c2 + axis2 * (l2 * 0.5), roll_b2, r2, 14, cap2)
	cm.disc(c2 - axis2 * (l2 * 0.5), roll_b2 * Basis(Vector3.RIGHT, PI), r2, 14, cap2)

	# Перевязки с узлами и короткими концами.
	_tie(cm, c1, roll_b, r1, 0.185, 0.052, blue, blue_mid, blue_dark, 0.010)
	_tie(cm, c2, roll_b2, r2, -0.055, 0.040, cream, cream_mid, cream_dark, 0.007)

	# Распущенное волнистое полотно из-под большого рулона.
	var fw := 0.44
	var fd := 0.30
	var wave := func(x: float, z: float) -> float:
		var e := z + fd * 0.5
		var base := 0.007 + 0.060 * exp(-e / 0.055)
		var amp := 0.040 * clampf(e / 0.085, 0.0, 1.0) \
			* (1.0 - 0.30 * clampf((e - 0.22) / 0.08, 0.0, 1.0))
		var f := 0.5 + 0.5 * sin(x * 36.0 + 1.4 * sin(z * 12.0 + 0.5) + 0.7)
		return base + amp * f * f
	var flap_col := func(_x: float, z: float) -> Color:
		if z > -0.075 and z < 0.0:
			return blue.lerp(cream, 0.12)
		return cream
	cm.sheet(Vector3(-0.020, 0.0, 0.175), Basis.IDENTITY, fw, fd, 10, 4, 0.014,
		cream, cream_mid, wave, flap_col)


## Перевязка рулона: кольцо-лента, узел сверху и два коротких конца по ткани.
func _tie(cm: ColoredMesh, roll_c: Vector3, roll_b: Basis, r: float, s: float, width: float,
		color: Color, color_hi: Color, color_lo: Color, proud: float) -> void:
	var axis := (roll_b * Vector3.UP).normalized()
	var base := roll_c + axis * s
	# Лента вокруг рулона; у земли радиус поджимается, чтобы не уйти под пол.
	var band := [
		[r - 0.005, -width * 0.5], [r + proud, -width * 0.5 + 0.008],
		[r + proud, width * 0.5 - 0.008], [r - 0.005, width * 0.5],
	]
	var seg := 14
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		var d0 := roll_b * Vector3(sin(a0), 0.0, cos(a0))
		var d1 := roll_b * Vector3(sin(a1), 0.0, cos(a1))
		var cap0 := minf(100.0, (base.y - 0.0006) / maxf(-d0.y, 0.001))
		var cap1 := minf(100.0, (base.y - 0.0006) / maxf(-d1.y, 0.001))
		if d0.y >= 0.0:
			cap0 = 100.0
		if d1.y >= 0.0:
			cap1 = 100.0
		for k in 3:
			var p0a: Array = band[k]
			var p1a: Array = band[k + 1]
			var q00 := base + d0 * minf(float(p0a[0]), cap0) + axis * float(p0a[1])
			var q10 := base + d1 * minf(float(p0a[0]), cap1) + axis * float(p0a[1])
			var q01 := base + d0 * minf(float(p1a[0]), cap0) + axis * float(p1a[1])
			var q11 := base + d1 * minf(float(p1a[0]), cap1) + axis * float(p1a[1])
			var col := color.lerp(color_hi, 0.25 if k == 1 else 0.0).lerp(color_lo,
				_hash01(i, k, 4) * 0.25)
			cm.tri_c(q00, q10, q11, d0, d1, d1, col, col, col)
			cm.tri_c(q00, q11, q01, d0, d1, d0, col, col, col)
	var across := Vector3.UP.cross(axis).normalized()
	var kc := base + Vector3.UP * (r + proud + 0.004)
	cm.ellipsoid(kc, Vector3(0.030, 0.038, 0.020), 10, 4, _axis_basis(axis), color,
		func(_i: int, k: int) -> Color:
			return color.lerp(color_hi, 0.35 * (1.0 - absf(float(k) - 1.5) / 1.5)))
	# Концы перевязки лежат на ткани, повторяя изгиб рулона.
	var rs := r + 0.004
	for tail in [
		[[0.026, -0.004], [0.046, -0.024], [0.058, -0.046]],
		[[-0.026, -0.004], [-0.044, 0.020], [-0.054, 0.042]],
	]:
		var pts: Array = []
		for p in tail:
			var t: float = p[0]
			var o: float = p[1]
			pts.append(Vector3(base.x + axis.x * t + across.x * o,
				roll_c.y + sqrt(maxf(rs * rs - o * o, 0.0001)) + 0.004,
				base.z + axis.z * t + across.z * o))
		cm.tube(pts, 0.011, 6, color.lerp(color_hi, 0.2), Callable(), false)


## Лом металла: плиты, гнутая пластина, две шестерни, труба, гайки и болт.
func _scrap(cm: ColoredMesh) -> void:
	var steel := SCRAP_STEEL
	var rust := SCRAP_RUST
	var steel_hi := steel.lightened(0.18)
	var steel_lo := steel.darkened(0.16)
	var rust_lo := rust.darkened(0.14)
	var top_a := 0.030
	# A: стальная плита-основание на земле.
	cm.extrude(Vector3.ZERO, Basis.IDENTITY, 0.0, top_a, _chamfer_rect(0.68, 0.44, 0.045),
		PackedVector2Array(), steel, steel.darkened(0.20))
	# B: ржавая плита на основании.
	var b_yaw := -10.0
	var b_pos := Vector3(-0.125, top_a, -0.040)
	cm.extrude(b_pos, Basis(Vector3.UP, deg_to_rad(b_yaw)), 0.0, 0.025,
		_chamfer_rect(0.34, 0.24, 0.035), PackedVector2Array(), rust, rust_lo)
	# C: гнутая стальная пластина-арка, края лежат на ржавой плите.
	var c_basis := Basis(Vector3.UP, deg_to_rad(b_yaw + 16.0))
	var c_center := b_pos + Vector3(0.0, 0.025, 0.0)
	var c_h := 0.048
	var arch := func(x: float, z: float) -> float:
		var u := clampf(z / 0.085, -1.0, 1.0)
		return 0.006 + (c_h + 0.004 * sin(x * 26.0 + 0.5)) * (1.0 - u * u)
	var c_col := func(x: float, z: float) -> Color:
		var patch := 0.5 + 0.5 * sin(x * 27.0 + 1.1 * sin(z * 33.0)) * cos(z * 23.0 + x * 7.0)
		var tone := 0.5 + 0.5 * sin(x * 14.0 + z * 10.0 + 1.0)
		var c := steel.lerp(steel_hi, 0.25 + 0.5 * tone)
		return c.lerp(rust.lightened(0.08), clampf((patch - 0.58) * 2.2, 0.0, 0.72))
	cm.sheet(c_center, c_basis, 0.20, 0.17, 8, 4, 0.012, steel_hi, steel_lo, arch, c_col)
	# G1: большая шестерня со спицами и ступицей (лежит на основании справа).
	_gear(cm, Vector3(0.185, top_a, -0.035), 12.0, 10, 0.125, 0.102, 0.072, 0.030,
		0.038, 0.042, 5, 16, steel, steel_hi, 3)
	# G2: малая сплошная шестерня спереди, с ржавым оттенком.
	_gear(cm, Vector3(0.030, top_a, 0.140), 25.0, 8, 0.070, 0.056, 0.0, 0.022,
		0.026, 0.036, 0, 12, steel.lerp(rust, 0.42), steel_hi, 9)
	# Труба: полая, лежит на основании слева-спереди.
	var p0 := Vector3(-0.285, top_a + 0.042, 0.159)
	var p1 := Vector3(-0.100, top_a + 0.042, 0.174)
	var paxis := (p1 - p0).normalized()
	var plen := (p1 - p0).length()
	var pipe_fn := func(i: int, k: int) -> Color:
		if k == 2:
			return steel.darkened(0.55)
		if k == 1 or k == 3:
			return steel_hi.lerp(steel, 0.35)
		var h := _hash01(i, 0, 17)
		if h > 0.62:
			return rust.lerp(rust.lightened(0.14), (h - 0.62) * 2.2)
		return steel.lerp(steel_hi, h * 1.2)
	cm.lathe((p0 + p1) * 0.5, _axis_basis(paxis), [
		Vector2(0.042, -plen * 0.5), Vector2(0.042, plen * 0.5),
		Vector2(0.031, plen * 0.5), Vector2(0.031, -plen * 0.5),
		Vector2(0.042, -plen * 0.5),
	], 16, steel, pipe_fn)
	# Гайки на плите и на ободе большой шестерни.
	_nut(cm, Vector3(0.215, top_a, 0.160), 18.0, 0.023, 0.014, steel)
	_nut(cm, Vector3(0.255, top_a, 0.115), -24.0, 0.020, 0.012, steel.lerp(rust, 0.35))
	var g1_center := Vector3(0.185, top_a, -0.035)
	_nut(cm, g1_center + Vector3(0.883, 0.030, -0.469) * 0.085, 40.0, 0.014, 0.011, steel_hi)
	# Болт стоит на шляпке.
	_bolt(cm, Vector3(0.285, top_a, 0.158), 30.0, steel)


## Шестерня: зубчатый обод (кольцо со спицами) или сплошной диск + ступица.
func _gear(cm: ColoredMesh, center: Vector3, yaw: float, teeth: int, r_tip: float,
		r_root: float, r_rim_in: float, thickness: float, hub_r: float, hub_h: float,
		spokes: int, hub_seg: int, color: Color, hub_color: Color, seed: int) -> void:
	var basis := Basis(Vector3.UP, deg_to_rad(yaw))
	var outer := _gear_outline(teeth, r_tip, r_root)
	var inner := PackedVector2Array()
	if r_rim_in > 0.0:
		inner = _circle_pts(r_rim_in, outer.size())
	cm.extrude(center, basis, 0.0, thickness, outer, inner, color.lightened(0.10),
		color.darkened(0.16), color.darkened(0.34))
	# Ступица: снизу заподлицо с ободом (стоит на плите), сверху выступает.
	var r_lo := hub_r * 0.86
	cm.lathe(center, basis, [
		Vector2(r_lo, 0.0), Vector2(hub_r, 0.007), Vector2(hub_r, hub_h - 0.007),
		Vector2(hub_r * 0.84, hub_h),
	], hub_seg, hub_color, func(i: int, k: int) -> Color:
		return hub_color.lerp(color.darkened(0.14), _hash01(i, k, seed) * 0.40))
	cm.disc(center + basis * Vector3(0.0, hub_h, 0.0), basis, hub_r * 0.84,
		hub_seg, [[0.42, color.darkened(0.58)], [1.0, hub_color.lightened(0.08)]])
	if spokes <= 0:
		return
	var dist := (hub_r + r_rim_in) * 0.5
	var sw := maxf(0.022, r_tip * 0.19)
	var slen := r_rim_in - hub_r + 0.020
	for s in spokes:
		var a := TAU * float(s) / float(spokes) + 0.30
		var dir := Vector3(sin(a), 0.0, cos(a))
		var c := center + basis * (dir * dist + Vector3.UP * (thickness * 0.5))
		cm.box_basis(c, Vector3(sw, thickness * 0.66, slen),
			basis * Basis(Vector3.UP, a), color.lightened(0.14))


## Шестигранная гайка с отверстием; лежит на поверхности pos (y — низ гайки).
func _nut(cm: ColoredMesh, pos: Vector3, yaw: float, r: float, thick: float,
		color: Color) -> void:
	cm.extrude(pos, Basis(Vector3.UP, deg_to_rad(yaw)), 0.0, thick, _hex_pts(r),
		_circle_pts(r * 0.46, 6), color.lightened(0.10), color.darkened(0.16),
		color.darkened(0.55))


## Болт: шестигранная шляпка на поверхности pos и резьбовой стержень вверх.
func _bolt(cm: ColoredMesh, pos: Vector3, yaw: float, color: Color) -> void:
	cm.extrude(pos, Basis(Vector3.UP, deg_to_rad(yaw)), 0.0, 0.015, _hex_pts(0.024),
		PackedVector2Array(), color, color.darkened(0.16))
	cm.disc(pos + Vector3(0.0, 0.015, 0.0), Basis.IDENTITY, 0.0205, 6,
		[[0.55, color.lightened(0.08)], [1.0, color.darkened(0.06)]])
	cm.lathe(pos, Basis.IDENTITY, [
		Vector2(0.0115, 0.013), Vector2(0.0115, 0.039), Vector2(0.0085, 0.047),
	], 10, color.lightened(0.04), func(i: int, k: int) -> Color:
		return color.lightened(0.12).lerp(color.darkened(0.24),
			_hash01(i, k, 5) * 0.65))
	cm.disc(pos + Vector3(0.0, 0.047, 0.0), Basis.IDENTITY, 0.0085, 10,
		[[1.0, color.lightened(0.18)]])


## Запасной вид для незнакомого id: горка из четырёх шлифованных брусков.
func _pile(cm: ColoredMesh) -> void:
	var specs := [
		# центр, yaw°, размер (ширина, высота, глубина), оттенок
		[Vector3(0.0, 0.0, -0.081), 0.0, Vector3(0.58, 0.078, 0.162), 0.90],
		[Vector3(0.015, 0.0, 0.081), 0.0, Vector3(0.54, 0.078, 0.162), 0.82],
		[Vector3(0.010, 0.078, 0.0), 14.0, Vector3(0.46, 0.070, 0.150), 1.0],
		[Vector3(-0.015, 0.148, 0.004), -9.0, Vector3(0.40, 0.068, 0.140), 1.08],
	]
	for spec in specs:
		var size: Vector3 = spec[2]
		var basis := Basis(Vector3.UP, deg_to_rad(float(spec[1])))
		var col: Color = PILE_COLOR.lerp(PILE_COLOR.lightened(0.22), maxf(0.0, float(spec[3]) - 0.9) * 3.0)
		col = col.lerp(PILE_COLOR.darkened(0.22), maxf(0.0, 0.95 - float(spec[3])) * 1.6)
		cm.extrude(spec[0], basis, 0.0, size.y,
			_chamfer_rect(size.x, size.z, minf(size.z, size.x) * 0.14),
			PackedVector2Array(), col, col.darkened(0.28))


# ---------------------------------------------------------------------------
# Мелкие помощники геометрии
# ---------------------------------------------------------------------------

## Детерминированный «шум» 0..1 для пятен коры и раскраски.
func _hash01(a: int, b: int, seed: int) -> float:
	return fposmod(sin(float(a) * 12.9898 + float(b) * 78.233 + float(seed) * 37.719) * 43758.5453, 1.0)


## Базис, совмещающий локальную ось Y с направлением dir.
func _axis_basis(dir: Vector3) -> Basis:
	var yy := dir.normalized()
	var ref := Vector3.UP if absf(yy.y) < 0.95 else Vector3.RIGHT
	var xx := ref.cross(yy).normalized()
	var zz := xx.cross(yy).normalized()
	return Basis(xx, yy, zz)


## Прямоугольник со срезанными углами в локальной плоскости XZ (8 точек).
func _chamfer_rect(w: float, d: float, c: float) -> PackedVector2Array:
	var hw := w * 0.5
	var hd := d * 0.5
	return PackedVector2Array([
		Vector2(-hw + c, -hd), Vector2(hw - c, -hd), Vector2(hw, -hd + c),
		Vector2(hw, hd - c), Vector2(hw - c, hd), Vector2(-hw + c, hd),
		Vector2(-hw, hd - c), Vector2(-hw, -hd + c),
	])


## Правильный шестиугольник (гайка/шляпка болта) в плоскости XZ.
func _hex_pts(r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 6:
		var a := TAU * float(i) / 6.0
		pts.append(Vector2(sin(a), cos(a)) * r)
	return pts


## Окружность из n точек в плоскости XZ.
func _circle_pts(r: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		pts.append(Vector2(sin(a), cos(a)) * r)
	return pts


## Зубчатый контур шестерни: по 4 точки на зуб (впадина — вершина — впадина).
func _gear_outline(teeth: int, r_tip: float, r_root: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var step := TAU / float(teeth)
	for t in teeth:
		var a := step * float(t)
		for entry in [[-0.31, r_root], [-0.18, r_tip], [0.18, r_tip], [0.31, r_root]]:
			var ang := a + step * float(entry[0])
			pts.append(Vector2(sin(ang), cos(ang)) * float(entry[1]))
	return pts


func _mesh_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.85
	material.metallic = 0.1
	return material


## Накопитель геометрии с цветом в вершинах: 1 поверхность = 1 draw call.
## Гладкие тела (лате, тор, труба, эллипсоид, рулон, лист) несут нормали в
## вершинах; грани металла (выдавливание, бруски) — плоские, как задумано.
class ColoredMesh extends RefCounted:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var colors := PackedColorArray()

	func tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, color: Color) -> void:
		tri_c(a, b, c, n, n, n, color, color, color)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, color: Color) -> void:
		tri(a, b, c, n, color)
		tri(a, c, d, n, color)

	## Треугольник с нормалями и цветами в вершинах; обход подбирается по нормали.
	func tri_c(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3,
			ca: Color, cb: Color, cc: Color) -> void:
		var face := (b - a).cross(c - a)
		if face.length_squared() < 1e-14:
			return
		if face.dot(na + nb + nc) > 0.0:
			verts.append_array(PackedVector3Array([a, c, b]))
			norms.append_array(PackedVector3Array([na, nc, nb]))
			colors.append_array(PackedColorArray([ca, cc, cb]))
		else:
			verts.append_array(PackedVector3Array([a, b, c]))
			norms.append_array(PackedVector3Array([na, nb, nc]))
			colors.append_array(PackedColorArray([ca, cb, cc]))

	## Брусок, ориентированный базисом (без масштаба в basis).
	func box_basis(center: Vector3, size: Vector3, basis: Basis, color: Color) -> void:
		var h := size * 0.5
		for axis in 3:
			for side: float in [-1.0, 1.0]:
				var n := Vector3.ZERO
				var u := Vector3.ZERO
				var v := Vector3.ZERO
				n[axis] = side
				u[(axis + 1) % 3] = 1.0
				v[(axis + 2) % 3] = 1.0
				var o := n * h[axis]
				var du := u * h[(axis + 1) % 3]
				var dv := v * h[(axis + 2) % 3]
				var world_n := (basis * n).normalized()
				quad(center + basis * (o - du - dv), center + basis * (o + du - dv),
					center + basis * (o + du + dv), center + basis * (o - du + dv),
					world_n, color)

	## Тело вращения вокруг локальной оси Y (basis задаёт ось и наклон):
	## profile — точки (радиус, высота) по порядку обхода; нормали гладкие
	## по профилю. color_fn(i, k) -> Color (сектор по кругу, полоса профиля).
	func lathe(center: Vector3, basis: Basis, profile: Array, segments: int,
			color: Color, color_fn: Callable = Callable()) -> void:
		var rings := profile.size()
		if rings < 2:
			return
		var n2: Array[Vector2] = []
		n2.resize(rings)
		for k in rings:
			var pk: Vector2 = profile[k]
			var prev: Vector2 = profile[maxi(k - 1, 0)]
			var next: Vector2 = profile[mini(k + 1, rings - 1)]
			var t := next - prev
			if t.length_squared() < 1e-12:
				n2[k] = Vector2(1.0, 0.0)
			elif pk.x < 1e-6 and (k == 0 or k == rings - 1):
				n2[k] = Vector2(0.0, -1.0 if k == 0 else 1.0)
			else:
				t = t.normalized()
				n2[k] = Vector2(t.y, -t.x)
		for k in rings - 1:
			var r0: Vector2 = profile[k]
			var r1: Vector2 = profile[k + 1]
			for i in segments:
				var a0 := TAU * float(i) / float(segments)
				var a1 := TAU * float(i + 1) / float(segments)
				var d0 := Vector3(sin(a0), 0.0, cos(a0))
				var d1 := Vector3(sin(a1), 0.0, cos(a1))
				var p00 := center + basis * (d0 * r0.x + Vector3.UP * r0.y)
				var p10 := center + basis * (d1 * r0.x + Vector3.UP * r0.y)
				var p11 := center + basis * (d1 * r1.x + Vector3.UP * r1.y)
				var p01 := center + basis * (d0 * r1.x + Vector3.UP * r1.y)
				var n00 := (basis * Vector3(d0.x * n2[k].x, n2[k].y, d0.z * n2[k].x)).normalized()
				var n10 := (basis * Vector3(d1.x * n2[k].x, n2[k].y, d1.z * n2[k].x)).normalized()
				var n11 := (basis * Vector3(d1.x * n2[k + 1].x, n2[k + 1].y, d1.z * n2[k + 1].x)).normalized()
				var n01 := (basis * Vector3(d0.x * n2[k + 1].x, n2[k + 1].y, d0.z * n2[k + 1].x)).normalized()
				var col := color
				if color_fn.is_valid():
					col = color_fn.call(i, k)
				tri_c(p00, p10, p11, n00, n10, n11, col, col, col)
				tri_c(p00, p11, p01, n00, n11, n01, col, col, col)

	## Плоский торец концентрическими кольцами, лицом по локальной +Y basis.
	## rings — массив [доля радиуса (0..1), цвет] по возрастанию доли.
	func disc(center: Vector3, basis: Basis, radius: float, segments: int,
			rings: Array) -> void:
		var n := (basis * Vector3.UP).normalized()
		var prev_frac := 0.0
		for band in rings.size():
			var frac: float = rings[band][0]
			var col: Color = rings[band][1]
			var r_in := radius * prev_frac
			var r_out := radius * frac
			for s in segments:
				var a0 := TAU * float(s) / float(segments)
				var a1 := TAU * float(s + 1) / float(segments)
				var d0 := Vector3(sin(a0), 0.0, cos(a0))
				var d1 := Vector3(sin(a1), 0.0, cos(a1))
				if prev_frac <= 0.0:
					tri(center, center + basis * (d0 * r_out),
						center + basis * (d1 * r_out), n, col)
				else:
					quad(center + basis * (d0 * r_in), center + basis * (d1 * r_in),
						center + basis * (d1 * r_out), center + basis * (d0 * r_out), n, col)
			prev_frac = frac

	## Гладкий тор в плоскости XZ; oval сжимает кольцо по осям X/Z.
	func torus_smooth(center: Vector3, major: float, minor: float, major_seg: int,
			minor_seg: int, basis: Basis, color: Color, color_fn: Callable = Callable(),
			oval := Vector2.ONE) -> void:
		for i in major_seg:
			var a0 := TAU * float(i) / float(major_seg)
			var a1 := TAU * float(i + 1) / float(major_seg)
			for j in minor_seg:
				var b0 := TAU * float(j) / float(minor_seg)
				var b1 := TAU * float(j + 1) / float(minor_seg)
				var col := color
				if color_fn.is_valid():
					col = color_fn.call(i, j)
				var p00 := _torus_point(center, major, minor, a0, b0, basis, oval)
				var p10 := _torus_point(center, major, minor, a1, b0, basis, oval)
				var p11 := _torus_point(center, major, minor, a1, b1, basis, oval)
				var p01 := _torus_point(center, major, minor, a0, b1, basis, oval)
				var n00 := _torus_normal(basis, a0, b0, oval)
				var n10 := _torus_normal(basis, a1, b0, oval)
				var n11 := _torus_normal(basis, a1, b1, oval)
				var n01 := _torus_normal(basis, a0, b1, oval)
				tri_c(p00, p10, p11, n00, n10, n11, col, col, col)
				tri_c(p00, p11, p01, n00, n11, n01, col, col, col)

	func _torus_point(center: Vector3, major: float, minor: float, a: float, b: float,
			basis: Basis, oval: Vector2) -> Vector3:
		var ring := Vector3(sin(a), 0.0, cos(a))
		var c := Vector3(ring.x * major * oval.x, 0.0, ring.z * major * oval.y)
		var out := Vector3(ring.x * oval.y, 0.0, ring.z * oval.x).normalized()
		return center + basis * (c + out * (minor * cos(b)) + Vector3.UP * (minor * sin(b)))

	func _torus_normal(basis: Basis, a: float, b: float, oval: Vector2) -> Vector3:
		var ring := Vector3(sin(a), 0.0, cos(a))
		var out := Vector3(ring.x * oval.y, 0.0, ring.z * oval.x).normalized()
		return (basis * (out * cos(b) + Vector3.UP * sin(b))).normalized()

	## Круглая труба/верёвка по ломаной path. Торцы закруглённые (round_ends)
	## или плоские. color_fn(k, s) -> Color (сегмент вдоль пути, сектор сечения).
	func tube(path: Array, radius: float, sides: int, color: Color,
			color_fn: Callable = Callable(), round_ends := true) -> void:
		var n := path.size()
		if n < 2:
			return
		var pts: Array[Vector3] = []
		for p in path:
			pts.append(p)
		var tans: Array[Vector3] = []
		var nrms: Array[Vector3] = []
		for i in n:
			var t := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
			tans.append(t)
			var prev := nrms[i - 1] if i > 0 else Vector3.UP.cross(t)
			if prev.length_squared() < 1e-8:
				prev = Vector3.RIGHT.cross(t)
			var nn := prev - t * prev.dot(t)
			if nn.length_squared() < 1e-8:
				nn = Vector3.RIGHT.cross(t)
			nrms.append(nn.normalized())
		var rc: Array[Vector3] = []
		var rt: Array[Vector3] = []
		var rn: Array[Vector3] = []
		var rr: Array[float] = []
		var ext := 0
		if round_ends:
			ext = 3
			# полюс и два кольца скругления в начале
			for e in [[-1.0, 0.0], [-0.93, 0.34], [-0.62, 0.74]]:
				rc.append(pts[0] + tans[0] * radius * float(e[0]))
				rt.append(tans[0])
				rn.append(nrms[0])
				rr.append(radius * float(e[1]))
		for i in n:
			rc.append(pts[i])
			rt.append(tans[i])
			rn.append(nrms[i])
			rr.append(radius)
		if round_ends:
			for e in [[0.62, 0.74], [0.93, 0.34], [1.0, 0.0]]:
				rc.append(pts[n - 1] + tans[n - 1] * radius * float(e[0]))
				rt.append(tans[n - 1])
				rn.append(nrms[n - 1])
				rr.append(radius * float(e[1]))
		var count := rc.size()
		for k in count - 1:
			var b0 := rt[k].cross(rn[k]).normalized()
			var b1 := rt[k + 1].cross(rn[k + 1]).normalized()
			var pi := clampi(k - ext, 0, n - 1)
			var first_pole := round_ends and k == 0
			var last_pole := round_ends and k == count - 2
			for s in sides:
				var a0 := TAU * float(s) / float(sides)
				var a1 := TAU * float(s + 1) / float(sides)
				var d00 := rn[k] * cos(a0) + b0 * sin(a0)
				var d10 := rn[k] * cos(a1) + b0 * sin(a1)
				var d01 := rn[k + 1] * cos(a0) + b1 * sin(a0)
				var d11 := rn[k + 1] * cos(a1) + b1 * sin(a1)
				var n00 := (-rt[k] if first_pole else d00)
				var n10 := (-rt[k] if first_pole else d10)
				var n01 := (rt[k + 1] if last_pole else d01)
				var n11 := (rt[k + 1] if last_pole else d11)
				var p00 := rc[k] + d00 * rr[k]
				var p10 := rc[k] + d10 * rr[k]
				var p01 := rc[k + 1] + d01 * rr[k + 1]
				var p11 := rc[k + 1] + d11 * rr[k + 1]
				var col := color
				if color_fn.is_valid():
					col = color_fn.call(pi, s)
				tri_c(p00, p10, p11, n00, n10, n11, col, col, col)
				tri_c(p00, p11, p01, n00, n11, n01, col, col, col)
		if not round_ends:
			for end in 2:
				var k := 0 if end == 0 else n - 1
				var c := pts[k]
				var tn := (-tans[k] if end == 0 else tans[k]).normalized()
				var b := tans[k].cross(nrms[k]).normalized()
				for s in sides:
					var a0 := TAU * float(s) / float(sides)
					var a1 := TAU * float(s + 1) / float(sides)
					var p0 := c + (nrms[k] * cos(a0) + b * sin(a0)) * radius
					var p1 := c + (nrms[k] * cos(a1) + b * sin(a1)) * radius
					tri(c, p0, p1, tn, color)

	## Эллипсоид: seg_u секторов по кругу, seg_v поясов от полюса до полюса.
	func ellipsoid(center: Vector3, radii: Vector3, seg_u: int, seg_v: int,
			basis: Basis, color: Color, color_fn: Callable = Callable()) -> void:
		var inv_r := Vector3(1.0 / radii.x, 1.0 / radii.y, 1.0 / radii.z)
		for k in seg_v:
			var v0 := -PI * 0.5 + PI * float(k) / float(seg_v)
			var v1 := -PI * 0.5 + PI * float(k + 1) / float(seg_v)
			for i in seg_u:
				var a0 := TAU * float(i) / float(seg_u)
				var a1 := TAU * float(i + 1) / float(seg_u)
				var l00 := Vector3(sin(a0) * cos(v0), sin(v0), cos(a0) * cos(v0)) * radii
				var l10 := Vector3(sin(a1) * cos(v0), sin(v0), cos(a1) * cos(v0)) * radii
				var l11 := Vector3(sin(a1) * cos(v1), sin(v1), cos(a1) * cos(v1)) * radii
				var l01 := Vector3(sin(a0) * cos(v1), sin(v1), cos(a0) * cos(v1)) * radii
				var n00 := (basis * (l00 * inv_r)).normalized()
				var n10 := (basis * (l10 * inv_r)).normalized()
				var n11 := (basis * (l11 * inv_r)).normalized()
				var n01 := (basis * (l01 * inv_r)).normalized()
				var col := color
				if color_fn.is_valid():
					col = color_fn.call(i, k)
				tri_c(center + basis * l00, center + basis * l10, center + basis * l11,
					n00, n10, n11, col, col, col)
				tri_c(center + basis * l00, center + basis * l11, center + basis * l01,
					n00, n11, n01, col, col, col)

	## Выдавленный контур в локальной плоскости XZ (y0..y1) с плоскими гранями.
	## inner пуст — сплошная деталь (веер от центра); иначе кольцо (outer[i] ↔ inner[i]).
	func extrude(center: Vector3, basis: Basis, y0: float, y1: float,
			outer: PackedVector2Array, inner: PackedVector2Array, cap_color: Color,
			side_color: Color, inner_color: Color = Color(0, 0, 0, 0)) -> void:
		var n := outer.size()
		if n < 3:
			return
		var top_n := (basis * Vector3.UP).normalized()
		var bot_n := -top_n
		var cen := Vector2.ZERO
		for p in outer:
			cen += p
		cen /= float(n)
		var has_in := inner.size() > 0
		var c_in := Vector2.ZERO
		if has_in:
			for p in inner:
				c_in += p
			c_in /= float(inner.size())
		var wall_in := inner_color
		if wall_in.a <= 0.0:
			wall_in = side_color.darkened(0.25)
		var bt := center + basis * Vector3(0.0, y1, 0.0)
		var bb := center + basis * Vector3(0.0, y0, 0.0)
		var ctop := bt + basis * Vector3(cen.x, 0.0, cen.y)
		var cbot := bb + basis * Vector3(cen.x, 0.0, cen.y)
		var cen3 := Vector3(cen.x, 0.0, cen.y)
		var cin3 := Vector3(c_in.x, 0.0, c_in.y)
		for i in n:
			var j := (i + 1) % n
			var o0 := outer[i]
			var o1 := outer[j]
			var t0 := bt + basis * Vector3(o0.x, 0.0, o0.y)
			var t1 := bt + basis * Vector3(o1.x, 0.0, o1.y)
			var b0 := bb + basis * Vector3(o0.x, 0.0, o0.y)
			var b1 := bb + basis * Vector3(o1.x, 0.0, o1.y)
			if has_in:
				var i0 := inner[i]
				var i1 := inner[j]
				quad(t0, t1, bt + basis * Vector3(i1.x, 0.0, i1.y),
					bt + basis * Vector3(i0.x, 0.0, i0.y), top_n, cap_color)
				quad(b0, b1, bb + basis * Vector3(i1.x, 0.0, i1.y),
					bb + basis * Vector3(i0.x, 0.0, i0.y), bot_n, cap_color)
			else:
				tri(ctop, t0, t1, top_n, cap_color)
				tri(cbot, b0, b1, bot_n, cap_color)
			# Наружная стенка.
			var e := o1 - o0
			if e.length_squared() > 1e-12:
				var en := Vector3(e.y, 0.0, -e.x).normalized()
				var mid := Vector3((o0.x + o1.x) * 0.5, 0.0, (o0.y + o1.y) * 0.5)
				if en.dot(mid - cen3) < 0.0:
					en = -en
				quad(b0, b1, t1, t0, (basis * en).normalized(), side_color)
			# Стенка отверстия.
			if has_in:
				var i0b := inner[i]
				var i1b := inner[j]
				var ie := i1b - i0b
				if ie.length_squared() > 1e-12:
					var ien := Vector3(ie.y, 0.0, -ie.x).normalized()
					var midi := Vector3((i0b.x + i1b.x) * 0.5, 0.0, (i0b.y + i1b.y) * 0.5)
					if ien.dot(midi - cin3) < 0.0:
						ien = -ien
					quad(bb + basis * Vector3(i0b.x, 0.0, i0b.y),
						bb + basis * Vector3(i1b.x, 0.0, i1b.y),
						bt + basis * Vector3(i1b.x, 0.0, i1b.y),
						bt + basis * Vector3(i0b.x, 0.0, i0b.y),
						(basis * -ien).normalized(), wall_in)

	## Тонкий лист-сетка с рельефом y = height_fn.call(x, z) в локальных осях
	## (x — ширина, z — глубина): верх и низ с толщиной, по периметру рёбра.
	func sheet(center: Vector3, basis: Basis, width: float, depth: float, cols: int,
			rows: int, thickness: float, color_top: Color, color_bottom: Color,
			height_fn: Callable, color_fn: Callable = Callable()) -> void:
		var nx := cols + 1
		var nz := rows + 1
		var inv := basis.inverse()
		var top: Array[Vector3] = []
		var bot: Array[Vector3] = []
		var nrm_t: Array[Vector3] = []
		top.resize(nx * nz)
		bot.resize(nx * nz)
		nrm_t.resize(nx * nz)
		var eps := minf(width / float(cols), depth / float(rows)) * 0.3
		for j in nz:
			for i in nx:
				var x := -width * 0.5 + width * float(i) / float(cols)
				var z := -depth * 0.5 + depth * float(j) / float(rows)
				var h: float = height_fn.call(x, z)
				var hx: float = (float(height_fn.call(x + eps, z))
					- float(height_fn.call(x - eps, z))) / (2.0 * eps)
				var hz: float = (float(height_fn.call(x, z + eps))
					- float(height_fn.call(x, z - eps))) / (2.0 * eps)
				var k := j * nx + i
				top[k] = center + basis * Vector3(x, h + thickness * 0.5, z)
				bot[k] = center + basis * Vector3(x, h - thickness * 0.5, z)
				nrm_t[k] = (basis * Vector3(-hx, 1.0, -hz)).normalized()
		for j in rows:
			for i in cols:
				var k00 := j * nx + i
				var k10 := k00 + 1
				var k01 := k00 + nx
				var k11 := k01 + 1
				var cx := -width * 0.5 + width * (float(i) + 0.5) / float(cols)
				var cz := -depth * 0.5 + depth * (float(j) + 0.5) / float(rows)
				var ct := color_top
				var cb := color_bottom
				if color_fn.is_valid():
					ct = color_fn.call(cx, cz)
					cb = ct.darkened(0.12)
				tri_c(top[k00], top[k10], top[k11], nrm_t[k00], nrm_t[k10], nrm_t[k11], ct, ct, ct)
				tri_c(top[k00], top[k11], top[k01], nrm_t[k00], nrm_t[k11], nrm_t[k01], ct, ct, ct)
				tri_c(bot[k00], bot[k10], bot[k11], -nrm_t[k00], -nrm_t[k10], -nrm_t[k11], cb, cb, cb)
				tri_c(bot[k00], bot[k11], bot[k01], -nrm_t[k00], -nrm_t[k11], -nrm_t[k01], cb, cb, cb)
		# Рёбра по периметру.
		var edges: Array = []
		for i in cols:
			edges.append([i, i + 1])
			edges.append([rows * nx + i, rows * nx + i + 1])
		for j in rows:
			edges.append([j * nx, (j + 1) * nx])
			edges.append([j * nx + cols, (j + 1) * nx + cols])
		for e in edges:
			var ta := top[int(e[0])]
			var tb := top[int(e[1])]
			var ba := bot[int(e[0])]
			var bb := bot[int(e[1])]
			var en := (tb - ta).cross(ba - ta)
			if en.length_squared() < 1e-14:
				continue
			en = en.normalized()
			var mid := (ta + tb + ba + bb) * 0.25 - center
			var out_w := mid - basis * Vector3(0.0, (inv * mid).y, 0.0)
			if en.dot(out_w) < 0.0:
				en = -en
			quad(ta, tb, bb, ba, en, color_bottom)

	## Рулон вдоль локальной оси Y: круглые кольца с лёгкой волнистостью
	## (затухает к торцам, чтобы диски-торцы точно совпадали с краем).
	## color_fn(i, k) -> Color: i — сектор по кругу, k — кольцо вдоль оси.
	## floor_y — уровень пола: нижняя выпуклость рулона поджимается к нему.
	func roll(center: Vector3, basis: Basis, length: float, radius: float, rings: int,
			segments: int, color: Color, color_fn: Callable = Callable(),
			wobble := 0.03, seed := 0.0, floor_y := -1e6) -> void:
		var hl := length * 0.5
		var grid: Array = []
		var ngrid: Array = []
		for k in rings + 1:
			var u := float(k) / float(rings)
			var s := -hl + length * u
			var env := wobble * pow(sin(PI * u), 2.0)
			var env_a := wobble * pow(sin(PI * clampf(u - 0.18 / float(rings), 0.0, 1.0)), 2.0)
			var env_b := wobble * pow(sin(PI * clampf(u + 0.18 / float(rings), 0.0, 1.0)), 2.0)
			var ds := length / float(rings) * 0.18
			var row: Array[Vector3] = []
			var nrow: Array[Vector3] = []
			for i in segments:
				var a := TAU * float(i) / float(segments)
				var p := _roll_pt(a, s, radius, env, seed)
				if floor_y > -1e5:
					var wy := (basis * Vector3(p.x, 0.0, p.z)).y
					if wy < -1e-5 and center.y + wy < floor_y:
						var shrink := (floor_y - center.y) / wy
						p.x *= shrink
						p.z *= shrink
				var pa0 := _roll_pt(a - 0.04, s, radius, env, seed)
				var pa1 := _roll_pt(a + 0.04, s, radius, env, seed)
				var ps0 := _roll_pt(a, s - ds, radius, env_a, seed)
				var ps1 := _roll_pt(a, s + ds, radius, env_b, seed)
				var n := (pa1 - pa0).cross(ps1 - ps0)
				var radial := Vector3(sin(a), 0.0, cos(a))
				if n.length_squared() < 1e-14:
					n = radial
				n = n.normalized()
				if n.dot(radial) < 0.0:
					n = -n
				row.append(p)
				nrow.append(n)
			grid.append(row)
			ngrid.append(nrow)
		for k in rings:
			for i in segments:
				var j := (i + 1) % segments
				var col := color
				if color_fn.is_valid():
					col = color_fn.call(i, k)
				var p00 := center + basis * (grid[k][i] as Vector3)
				var p10 := center + basis * (grid[k][j] as Vector3)
				var p11 := center + basis * (grid[k + 1][j] as Vector3)
				var p01 := center + basis * (grid[k + 1][i] as Vector3)
				var n00 := (basis * (ngrid[k][i] as Vector3)).normalized()
				var n10 := (basis * (ngrid[k][j] as Vector3)).normalized()
				var n11 := (basis * (ngrid[k + 1][j] as Vector3)).normalized()
				var n01 := (basis * (ngrid[k + 1][i] as Vector3)).normalized()
				tri_c(p00, p10, p11, n00, n10, n11, col, col, col)
				tri_c(p00, p11, p01, n00, n11, n01, col, col, col)

	func _roll_pt(a: float, s: float, radius: float, env: float, seed: float) -> Vector3:
		var c1 := 0.62 * sin(2.0 * a + 1.3 + seed)
		var c2 := 0.38 * sin(3.0 * a - 0.7 + 1.9 * seed + s * 4.0)
		var r := radius * (1.0 + env * (c1 + c2))
		return Vector3(sin(a) * r, s, cos(a) * r)

	func commit() -> ArrayMesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = colors
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh
