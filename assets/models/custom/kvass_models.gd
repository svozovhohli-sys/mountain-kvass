class_name KvassModels
extends RefCounted
## Процедурные low-poly модели «Empire of Kvass» (gl_compatibility, OpenGL 3.3).
##
## Общие правила для всех build_*():
##   * основание модели на y = 0, «лицо» смотрит в +Z;
##   * геометрия слита по материалам: 1 MeshInstance3D = 1 материал = 1 draw call;
##   * материалы кэшируются и общие для всех экземпляров — для перекраски одного
##     экземпляра используйте material_override (свои копии есть только у
##     LabelMesh и IndicatorMesh);
##   * коллизий, источников света и скриптов внутри нет.

## Палитра: [цвет, roughness, metallic, энергия эмиссии, имя меша].
const PALETTE := {
	"pine": [Color(0.70, 0.49, 0.27), 0.82, 0.0, 0.0, "PineWood"],
	"oak": [Color(0.52, 0.33, 0.17), 0.82, 0.0, 0.0, "OakWood"],
	"dark": [Color(0.31, 0.19, 0.11), 0.82, 0.0, 0.0, "DarkWood"],
	"birch": [Color(0.87, 0.81, 0.67), 0.82, 0.0, 0.0, "BirchWood"],
	"brick": [Color(0.62, 0.27, 0.18), 0.92, 0.0, 0.0, "Brick"],
	"brick_light": [Color(0.75, 0.40, 0.26), 0.92, 0.0, 0.0, "BrickTrim"],
	"soot": [Color(0.07, 0.055, 0.05), 1.0, 0.0, 0.0, "Soot"],
	"iron": [Color(0.21, 0.21, 0.23), 0.45, 0.75, 0.0, "Iron"],
	"steel": [Color(0.58, 0.60, 0.62), 0.45, 0.75, 0.0, "Steel"],
	"copper": [Color(0.79, 0.45, 0.25), 0.35, 0.85, 0.0, "Copper"],
	"brass": [Color(0.80, 0.62, 0.28), 0.35, 0.85, 0.0, "Brass"],
	"linen": [Color(0.80, 0.71, 0.52), 0.95, 0.0, 0.0, "Linen"],
	"paper": [Color(0.94, 0.90, 0.78), 0.90, 0.0, 0.0, "Paper"],
	"felt": [Color(0.31, 0.40, 0.29), 0.95, 0.0, 0.0, "Felt"],
	"wool": [Color(0.25, 0.27, 0.25), 0.95, 0.0, 0.0, "Wool"],
	"shirt": [Color(0.67, 0.25, 0.18), 0.92, 0.0, 0.0, "Shirt"],
	"vest": [Color(0.36, 0.25, 0.15), 0.90, 0.0, 0.0, "Vest"],
	"leather": [Color(0.16, 0.10, 0.07), 0.65, 0.0, 0.0, "Leather"],
	"skin": [Color(0.86, 0.60, 0.45), 0.80, 0.0, 0.0, "Skin"],
	"beard": [Color(0.80, 0.78, 0.73), 0.95, 0.0, 0.0, "Beard"],
	"red": [Color(0.70, 0.18, 0.14), 0.60, 0.0, 0.0, "RedPaint"],
	"blue": [Color(0.18, 0.34, 0.55), 0.60, 0.0, 0.0, "BluePaint"],
	"ochre": [Color(0.85, 0.62, 0.18), 0.60, 0.0, 0.0, "OchrePaint"],
	"green": [Color(0.24, 0.45, 0.24), 0.60, 0.0, 0.0, "GreenPaint"],
	"wort": [Color(0.42, 0.21, 0.05), 0.25, 0.0, 0.0, "KvassWort"],
	"bread": [Color(0.55, 0.30, 0.12), 0.95, 0.0, 0.0, "Rusks"],
	"amber": [Color(0.78, 0.43, 0.08, 0.80), 0.16, 0.1, 0.0, "AmberGlass"],
	"glass": [Color(0.86, 0.80, 0.62, 0.45), 0.12, 0.1, 0.0, "ClearGlass"],
	"ember": [Color(1.0, 0.34, 0.06), 0.9, 0.0, 1.8, "Embers"],
	"flame": [Color(1.0, 0.62, 0.14, 0.72), 0.9, 0.0, 1.6, "Flame"],
	"glow": [Color(1.0, 0.76, 0.40), 0.5, 0.0, 1.4, "WarmGlow"],
}

static var _materials: Dictionary = {}


# ---------------------------------------------------------------------------
# Материалы и сборка мешей
# ---------------------------------------------------------------------------

static func _make_material(key: String) -> StandardMaterial3D:
	var spec: Array = PALETTE[key]
	var color: Color = spec[0]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = spec[1]
	material.metallic = spec[2]
	var energy: float = spec[3]
	if energy > 0.0:
		material.emission_enabled = true
		material.emission = Color(color.r, color.g, color.b)
		material.emission_energy_multiplier = energy
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


static func _material(key: String) -> StandardMaterial3D:
	if not _materials.has(key):
		_materials[key] = _make_material(key)
	return _materials[key]


## Накопитель геометрии: по одному набору массивов на материал.
class Builder extends RefCounted:
	var verts: Dictionary = {}
	var norms: Dictionary = {}

	## Треугольник; порядок вершин подбирается по нормали (лицевая грань — CW).
	func tri(key: String, a: Vector3, b: Vector3, c: Vector3,
			na: Vector3, nb: Vector3, nc: Vector3) -> void:
		var face := (b - a).cross(c - a)
		if face.length_squared() < 1e-12:
			return
		if not verts.has(key):
			verts[key] = PackedVector3Array()
			norms[key] = PackedVector3Array()
		if face.dot(na + nb + nc) > 0.0:
			verts[key].append_array(PackedVector3Array([a, c, b]))
			norms[key].append_array(PackedVector3Array([na, nc, nb]))
		else:
			verts[key].append_array(PackedVector3Array([a, b, c]))
			norms[key].append_array(PackedVector3Array([na, nb, nc]))

	func quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
		tri(key, a, b, c, n, n, n)
		tri(key, a, c, d, n, n, n)

	## Брусок; rot — углы Эйлера в градусах.
	func box(key: String, center: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
		var basis := Basis.from_euler(rot * (PI / 180.0))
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
				quad(key, center + basis * (o - du - dv), center + basis * (o + du - dv),
					center + basis * (o + du + dv), center + basis * (o - du + dv), basis * n)

	## Брусок между двумя точками (ножки, спицы, конечности).
	func beam(key: String, a: Vector3, b: Vector3, thick: float) -> void:
		var dir := b - a
		var basis := Basis(Quaternion(Vector3.UP, dir.normalized()))
		box(key, (a + b) * 0.5, Vector3(thick, dir.length(), thick),
			basis.get_euler() * (180.0 / PI))

	## Тело вращения. profile — точки (радиус, высота) снизу вверх.
	func lathe(key: String, origin: Vector3, profile: Array, segments: int,
			rot := Vector3.ZERO, cap_bottom := true, cap_top := true) -> void:
		var basis := Basis.from_euler(rot * (PI / 180.0))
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
				var v0 := origin + basis * (d0 * p.x + Vector3.UP * p.y)
				var v1 := origin + basis * (d1 * p.x + Vector3.UP * p.y)
				var v2 := origin + basis * (d1 * q.x + Vector3.UP * q.y)
				var v3 := origin + basis * (d0 * q.x + Vector3.UP * q.y)
				tri(key, v0, v1, v2, n0, n1, n1)
				tri(key, v0, v2, v3, n0, n1, n0)
			for cap: int in [0, 1]:
				if (cap == 0 and not cap_bottom) or (cap == 1 and not cap_top):
					continue
				var e: Vector2 = profile[0] if cap == 0 else profile[profile.size() - 1]
				var n := basis * (Vector3.DOWN if cap == 0 else Vector3.UP)
				var mid := origin + basis * (Vector3.UP * e.y)
				tri(key, mid, mid + basis * (d0 * e.x), mid + basis * (d1 * e.x), n, n, n)

	## Цилиндр/конус с центром в center.
	func cyl(key: String, center: Vector3, r_bottom: float, r_top: float, height: float,
			segments := 8, rot := Vector3.ZERO) -> void:
		lathe(key, center, [Vector2(r_bottom, -height * 0.5), Vector2(r_top, height * 0.5)],
			segments, rot)

	## Низкополигональный эллипсоид.
	func ball(key: String, center: Vector3, radius: Vector3, segments := 8, rings := 4,
			reduce_small := true) -> void:
		# Мелким деталям лишние грани не нужны — их всё равно не видно.
		var biggest := maxf(radius.x, maxf(radius.y, radius.z))
		if reduce_small and biggest < 0.04:
			segments = mini(segments, 5)
			rings = mini(rings, 2)
		elif reduce_small and biggest < 0.08:
			segments = mini(segments, 6)
			rings = mini(rings, 3)
		var point := func(s: int, r: int) -> Vector3:
			var a := TAU * float(s) / float(segments)
			var t := PI * float(r) / float(rings) - PI * 0.5
			return Vector3(sin(a) * cos(t), sin(t), cos(a) * cos(t))
		for s in segments:
			for r in rings:
				var d0: Vector3 = point.call(s, r)
				var d1: Vector3 = point.call(s + 1, r)
				var d2: Vector3 = point.call(s + 1, r + 1)
				var d3: Vector3 = point.call(s, r + 1)
				tri(key, center + d0 * radius, center + d1 * radius, center + d2 * radius,
					(d0 / radius).normalized(), (d1 / radius).normalized(), (d2 / radius).normalized())
				tri(key, center + d0 * radius, center + d2 * radius, center + d3 * radius,
					(d0 / radius).normalized(), (d2 / radius).normalized(), (d3 / radius).normalized())

	## Трубка по ломаной (краны, ручки, гидрозатвор).
	func tube(key: String, points: Array, radius: float, segments := 6) -> void:
		var rings: Array = []
		for i in points.size():
			var prev: Vector3 = points[maxi(i - 1, 0)]
			var next: Vector3 = points[mini(i + 1, points.size() - 1)]
			var basis := Basis(Quaternion(Vector3.UP, (next - prev).normalized()))
			var ring: Array[Vector3] = []
			for s in segments:
				var a := TAU * float(s) / float(segments)
				ring.append(basis * Vector3(sin(a), 0.0, cos(a)))
			rings.append(ring)
		for i in points.size() - 1:
			var p: Vector3 = points[i]
			var q: Vector3 = points[i + 1]
			for s in segments:
				var t := (s + 1) % segments
				var n0: Vector3 = rings[i][s]
				var n1: Vector3 = rings[i][t]
				var n2: Vector3 = rings[i + 1][t]
				var n3: Vector3 = rings[i + 1][s]
				tri(key, p + n0 * radius, p + n1 * radius, q + n2 * radius, n0, n1, n2)
				tri(key, p + n0 * radius, q + n2 * radius, q + n3 * radius, n0, n2, n3)

	## Выдавливание выпуклого контура (в плоскости XY) вдоль Z от z0 до z1.
	func extrude(key: String, outline: Array, z0: float, z1: float) -> void:
		var mid := Vector2.ZERO
		for point: Vector2 in outline:
			mid += point / float(outline.size())
		for i in outline.size():
			var p: Vector2 = outline[i]
			var q: Vector2 = outline[(i + 1) % outline.size()]
			var n2 := Vector2(q.y - p.y, p.x - q.x).normalized()
			if n2.dot((p + q) * 0.5 - mid) < 0.0:
				n2 = -n2
			quad(key, Vector3(p.x, p.y, z0), Vector3(q.x, q.y, z0),
				Vector3(q.x, q.y, z1), Vector3(p.x, p.y, z1), Vector3(n2.x, n2.y, 0.0))
			for z: float in [z0, z1]:
				var n := Vector3(0.0, 0.0, signf(z - (z0 + z1) * 0.5))
				tri(key, Vector3(mid.x, mid.y, z), Vector3(p.x, p.y, z), Vector3(q.x, q.y, z), n, n, n)


static func _finish(builder: Builder, root_name: String) -> Node3D:
	var root := Node3D.new()
	root.name = root_name
	for key: String in builder.verts:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = builder.verts[key]
		arrays[Mesh.ARRAY_NORMAL] = builder.norms[key]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, _material(key))
		var instance := MeshInstance3D.new()
		instance.name = PALETTE[key][4]
		instance.mesh = mesh
		if key in ["amber", "glass", "ember", "flame", "glow"]:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(instance)
	return root


# ---------------------------------------------------------------------------
# Общие детали
# ---------------------------------------------------------------------------

## Маленькая бутылка для полок и стоек (bottom — точка дна).
static func _small_bottle(b: Builder, bottom: Vector3) -> void:
	b.lathe("amber", bottom, [Vector2(0.045, 0.0), Vector2(0.048, 0.17),
		Vector2(0.018, 0.23), Vector2(0.018, 0.30)], 5, Vector3.ZERO, false, true)
	b.box("birch", bottom + Vector3(0.0, 0.315, 0.0), Vector3(0.03, 0.032, 0.03))


## Открытый дощатый ящик, center — центр дна.
static func _crate(b: Builder, center: Vector3, size: Vector3) -> void:
	b.box("dark", center + Vector3(0.0, 0.015, 0.0), Vector3(size.x, 0.03, size.z))
	for side: float in [-1.0, 1.0]:
		for level: float in [0.3, 0.78]:
			b.box("pine", center + Vector3(0.0, size.y * level, side * size.z * 0.5),
				Vector3(size.x, size.y * 0.36, 0.022))
		b.box("pine", center + Vector3(side * size.x * 0.5, size.y * 0.5, 0.0),
			Vector3(0.024, size.y, size.z))


## Четыре ножки стола; half — половинный разнос по X/Z.
static func _legs(b: Builder, key: String, half: Vector2, height: float, thick: float) -> void:
	for x: float in [-half.x, half.x]:
		for z: float in [-half.y, half.y]:
			b.box(key, Vector3(x, height * 0.5, z), Vector3(thick, height, thick))


## Столешница из трёх досок; top_y — уровень рабочей поверхности.
static func _planks(b: Builder, key: String, width: float, depth: float, top_y: float,
		thick: float) -> void:
	var plank := depth / 3.0
	for i in 3:
		b.box(key, Vector3(0.0, top_y - thick * 0.5, (float(i) - 1.0) * plank),
			Vector3(width, thick, plank - 0.008))


# ---------------------------------------------------------------------------
# 1. Русская печь
# ---------------------------------------------------------------------------

static func build_oven() -> Node3D:
	var b := Builder.new()
	# Постамент из брёвен и досок.
	b.box("dark", Vector3(0.0, 0.08, 0.0), Vector3(1.50, 0.16, 1.20))
	b.box("oak", Vector3(0.0, 0.20, 0.0), Vector3(1.60, 0.08, 1.30))
	# Тело печи, пояски и свод.
	b.box("brick", Vector3(0.0, 0.62, -0.05), Vector3(1.30, 0.76, 1.00))
	b.box("brick_light", Vector3(0.0, 1.03, -0.05), Vector3(1.40, 0.08, 1.10))
	var vault: Array = []
	for i in 9:
		var a := PI * float(i) / 8.0
		vault.append(Vector2(cos(a) * 0.62, 1.07 + sin(a) * 0.38))
	b.extrude("brick", vault, -0.55, 0.42)
	# Арка топки: кирпичные клинья вокруг закопчённого зева.
	var mouth: Array = []
	for i in 7:
		var a := PI * float(i) / 6.0
		mouth.append(Vector2(cos(a) * 0.29, 0.64 + sin(a) * 0.29))
	mouth.append(Vector2(-0.29, 0.40))
	mouth.append(Vector2(0.29, 0.40))
	b.extrude("soot", mouth, 0.44, 0.465)
	for i in 7:
		var deg := 180.0 * float(i) / 6.0
		var a := deg_to_rad(deg)
		b.box("brick_light", Vector3(cos(a) * 0.35, 0.64 + sin(a) * 0.35, 0.47),
			Vector3(0.11, 0.135, 0.09), Vector3(0.0, 0.0, deg))
	for x: float in [-0.35, 0.35]:
		b.box("brick_light", Vector3(x, 0.50, 0.47), Vector3(0.11, 0.26, 0.09))
	b.box("brick_light", Vector3(0.0, 0.37, 0.52), Vector3(0.86, 0.07, 0.20))
	# Угли и поленья в топке.
	for i in 5:
		var x := -0.18 + 0.09 * float(i)
		b.ball("ember", Vector3(x, 0.43, 0.50 + 0.025 * float(i % 2)), Vector3(0.055, 0.035, 0.045), 6, 2)
	b.cyl("dark", Vector3(0.0, 0.47, 0.49), 0.03, 0.03, 0.34, 6, Vector3(0.0, 0.0, 78.0))
	# Заслонка стоит на полу и прислонена к переднему краю пода, ручкой наружу.
	var lid_tilt := deg_to_rad(-16.0)
	var lid_basis := Basis(Vector3.RIGHT, lid_tilt)
	var lid_at := Vector3(0.43, 0.206, 0.682)
	b.box("iron", lid_at, Vector3(0.24, 0.42, 0.025), Vector3(-16.0, 0.0, 0.0))
	var lid_handle: Array[Vector3] = []
	for hp: Vector3 in [Vector3(-0.045, 0.055, 0.030), Vector3(-0.045, 0.055, 0.085),
			Vector3(0.045, 0.055, 0.085), Vector3(0.045, 0.055, 0.030)]:
		lid_handle.append(lid_at + lid_basis * hp)
	b.tube("iron", lid_handle, 0.012, 5)
	# Труба с колпаком.
	b.box("brick", Vector3(-0.20, 1.69, -0.28), Vector3(0.34, 0.62, 0.34))
	b.box("brick_light", Vector3(-0.20, 2.02, -0.28), Vector3(0.42, 0.08, 0.42))
	for x: float in [-0.33, -0.07]:
		b.box("iron", Vector3(x, 2.11, -0.28), Vector3(0.03, 0.12, 0.30))
	b.cyl("iron", Vector3(-0.20, 2.23, -0.28), 0.30, 0.02, 0.14, 4, Vector3(0.0, 45.0, 0.0))
	# Полка с сухарями на левом боку.
	b.box("pine", Vector3(-0.76, 0.92, 0.0), Vector3(0.24, 0.035, 0.70))
	for z: float in [-0.26, 0.26]:
		b.beam("dark", Vector3(-0.66, 0.72, z), Vector3(-0.83, 0.91, z), 0.035)
	for i in 6:
		b.box("bread", Vector3(-0.76 + 0.03 * float(i % 2), 0.965, -0.26 + 0.10 * float(i)),
			Vector3(0.12, 0.05, 0.075), Vector3(0.0, 25.0 * float(i % 3) - 25.0, 0.0))
	# Поленница справа (на уровне пола).
	var logs: Array[Vector2] = [Vector2(0.92, 0.09), Vector2(1.10, 0.09), Vector2(1.28, 0.09),
		Vector2(1.01, 0.245), Vector2(1.19, 0.245), Vector2(1.10, 0.40)]
	for p in logs:
		b.cyl("dark", Vector3(p.x, p.y, 0.0), 0.09, 0.09, 0.56, 7, Vector3(90.0, 0.0, 0.0))
		b.cyl("birch", Vector3(p.x, p.y, 0.285), 0.068, 0.068, 0.012, 7, Vector3(90.0, 0.0, 0.0))
	return _finish(b, "Oven")


# ---------------------------------------------------------------------------
# 2. Медный котёл
# ---------------------------------------------------------------------------

static func build_boiler() -> Node3D:
	var b := Builder.new()
	# Плотный кирпичный очаг: кладка лентой без зазоров и светлый пояс сверху.
	b.lathe("brick", Vector3.ZERO, [
		Vector2(0.550, 0.0), Vector2(0.565, 0.05), Vector2(0.550, 0.11), Vector2(0.500, 0.13),
		Vector2(0.370, 0.13), Vector2(0.350, 0.10), Vector2(0.350, 0.0),
	], 10, Vector3(0.0, -18.0, 0.0), false, false)
	b.lathe("brick", Vector3(0.0, 0.125, 0.0), [
		Vector2(0.555, 0.0), Vector2(0.570, 0.022), Vector2(0.545, 0.05),
		Vector2(0.365, 0.05), Vector2(0.340, 0.022), Vector2(0.340, 0.0),
	], 10, Vector3(0.0, -18.0, 0.0), false, false)
	b.cyl("soot", Vector3(0.0, 0.015, 0.0), 0.36, 0.36, 0.03, 10)
	# Дрова, угли и невысокое пламя (без бумажных «ёлочек»).
	for yaw: float in [20.0, 80.0, 140.0]:
		b.cyl("dark", Vector3(0.0, 0.075, 0.0), 0.032, 0.032, 0.58, 6, Vector3(0.0, yaw, 90.0))
	for i in 5:
		var a := TAU * float(i) / 5.0
		b.ball("ember", Vector3(sin(a) * 0.15, 0.08, cos(a) * 0.15), Vector3(0.085, 0.04, 0.085), 6, 2)
		b.lathe("ember", Vector3(sin(a + 0.6) * 0.12, 0.09, cos(a + 0.6) * 0.12),
			[Vector2(0.062, 0.0), Vector2(0.060, 0.04), Vector2(0.032, 0.09),
			Vector2(0.0, 0.16 + 0.03 * float(i % 3))], 5)
	# Кованый треножник: ноги стоят на кирпичном уступе, кольцо под дном.
	for i in 3:
		var a := TAU * float(i) / 3.0 + PI / 3.0
		var dir := Vector3(sin(a), 0.0, cos(a))
		b.beam("iron", dir * 0.47 + Vector3(0.0, 0.17, 0.0), dir * 0.34 + Vector3(0.0, 0.50, 0.0), 0.045)
	b.lathe("iron", Vector3(0.0, 0.44, 0.0), [Vector2(0.31, 0.0), Vector2(0.36, 0.0),
		Vector2(0.36, 0.045), Vector2(0.31, 0.045)], 12, Vector3.ZERO, false, false)
	# Медный чан с ободами.
	b.lathe("copper", Vector3(0.0, 0.36, 0.0), [Vector2(0.18, 0.0), Vector2(0.34, 0.08),
		Vector2(0.41, 0.24), Vector2(0.39, 0.52), Vector2(0.43, 0.56), Vector2(0.37, 0.56),
		Vector2(0.36, 0.49)], 14, Vector3.ZERO, true, false)
	# Сусло с лёгкой выпуклостью — блик читается сверху.
	b.lathe("wort", Vector3(0.0, 0.865, 0.0), [Vector2(0.372, 0.0), Vector2(0.372, 0.004),
		Vector2(0.28, 0.013), Vector2(0.15, 0.021), Vector2(0.0, 0.025)], 14, Vector3.ZERO, false, false)
	for spec: Vector2 in [Vector2(0.415, 0.58), Vector2(0.40, 0.79)]:
		b.lathe("brass", Vector3(0.0, spec.y, 0.0), [Vector2(spec.x - 0.015, 0.0),
			Vector2(spec.x + 0.008, 0.012), Vector2(spec.x - 0.015, 0.03)], 14, Vector3.ZERO, false, false)
	for side: float in [-1.0, 1.0]:
		b.tube("iron", [Vector3(side * 0.39, 0.84, -0.10), Vector3(side * 0.50, 0.82, -0.07),
			Vector3(side * 0.50, 0.82, 0.07), Vector3(side * 0.39, 0.84, 0.10)], 0.018, 5)
	# Отводная трубка с краном.
	b.tube("copper", [Vector3(0.0, 0.60, 0.39), Vector3(0.0, 0.60, 0.55),
		Vector3(0.0, 0.57, 0.60), Vector3(0.0, 0.49, 0.61)], 0.024, 6)
	b.cyl("brass", Vector3(0.0, 0.635, 0.52), 0.012, 0.012, 0.06, 5)
	b.box("dark", Vector3(0.0, 0.675, 0.52), Vector3(0.11, 0.025, 0.025))
	# Деревянная мешалка стоит в чане, опираясь на борт; сверху Т-образная рукоять.
	b.beam("pine", Vector3(0.10, 0.86, 0.06), Vector3(0.66, 1.24, 0.30), 0.038)
	b.beam("oak", Vector3(0.694, 1.24, 0.206), Vector3(0.626, 1.24, 0.394), 0.045)
	return _finish(b, "Boiler")


# ---------------------------------------------------------------------------
# 3. Дубовая бочка на козлах
# ---------------------------------------------------------------------------

static func build_barrel() -> Node3D:
	var b := Builder.new()
	# Козлы: два ложемента на ножках и продольные связи.
	for z: float in [-0.28, 0.28]:
		for side: float in [-1.0, 1.0]:
			b.beam("dark", Vector3(side * 0.38, 0.016, z), Vector3(side * 0.27, 0.30, z), 0.09)
			b.box("oak", Vector3(side * 0.22, 0.36, z), Vector3(0.24, 0.09, 0.11),
				Vector3(0.0, 0.0, side * 28.0))
		b.box("oak", Vector3(0.0, 0.28, z), Vector3(0.66, 0.08, 0.10))
	for side: float in [-1.0, 1.0]:
		b.box("dark", Vector3(side * 0.31, 0.15, 0.0), Vector3(0.06, 0.06, 0.56))
	# Корпус лежит вдоль Z, днище с краном смотрит вперёд.
	var axis := Vector3(0.0, 0.72, 0.0)
	var lie := Vector3(90.0, 0.0, 0.0)
	b.lathe("oak", axis, [Vector2(0.33, -0.46), Vector2(0.385, -0.25), Vector2(0.405, 0.0),
		Vector2(0.385, 0.25), Vector2(0.33, 0.46)], 12, lie, false, false)
	for side: float in [-1.0, 1.0]:
		b.cyl("pine", axis + Vector3(0.0, 0.0, side * 0.44), 0.325, 0.325, 0.02, 12, lie)
		b.lathe("oak", axis + Vector3(0.0, 0.0, side * 0.45), [Vector2(0.345, -0.015 * side),
			Vector2(0.318, 0.015 * side)], 12, lie, false, false)
	# Четыре железных обруча.
	for hoop: Vector2 in [Vector2(-0.39, 0.358), Vector2(-0.17, 0.397),
			Vector2(0.17, 0.397), Vector2(0.39, 0.358)]:
		b.lathe("iron", axis + Vector3(0.0, 0.0, hoop.x), [Vector2(hoop.y - 0.012, -0.028),
			Vector2(hoop.y + 0.008, -0.022), Vector2(hoop.y + 0.008, 0.022),
			Vector2(hoop.y - 0.012, 0.028)], 12, lie, false, false)
	# Деревянный кран.
	b.cyl("dark", Vector3(0.0, 0.52, 0.51), 0.035, 0.028, 0.14, 8, lie)
	b.cyl("dark", Vector3(0.0, 0.48, 0.56), 0.018, 0.022, 0.07, 6)
	b.cyl("birch", Vector3(0.0, 0.58, 0.55), 0.014, 0.014, 0.08, 5)
	b.box("birch", Vector3(0.0, 0.625, 0.55), Vector3(0.11, 0.028, 0.028))
	# Крышка-люк, пробка и S-образный гидрозатвор.
	b.cyl("pine", Vector3(0.0, 1.13, 0.0), 0.13, 0.12, 0.05, 10)
	b.cyl("birch", Vector3(0.0, 1.18, 0.0), 0.035, 0.045, 0.06, 8)
	b.tube("glass", [Vector3(0.0, 1.20, 0.0), Vector3(0.0, 1.32, 0.0), Vector3(0.035, 1.355, 0.0),
		Vector3(0.07, 1.31, 0.0), Vector3(0.09, 1.265, 0.0), Vector3(0.125, 1.265, 0.0),
		Vector3(0.14, 1.31, 0.0), Vector3(0.14, 1.37, 0.0)], 0.016, 6)
	b.ball("glass", Vector3(0.14, 1.395, 0.0), Vector3(0.035, 0.035, 0.035), 8, 4)
	return _finish(b, "Barrel")


# ---------------------------------------------------------------------------
# 4. Стол розлива
# ---------------------------------------------------------------------------

static func build_bottling_bench() -> Node3D:
	var b := Builder.new()
	_legs(b, "dark", Vector2(0.64, 0.30), 0.80, 0.09)
	_planks(b, "pine", 1.50, 0.76, 0.86, 0.07)
	for z: float in [-0.30, 0.30]:
		b.box("oak", Vector3(0.0, 0.25, z), Vector3(1.28, 0.07, 0.05))
	b.box("oak", Vector3(0.0, 0.26, 0.0), Vector3(1.24, 0.03, 0.54))
	# Медный таз для мойки с водой.
	b.lathe("copper", Vector3(-0.45, 0.86, 0.02), [Vector2(0.16, 0.0), Vector2(0.23, 0.13),
		Vector2(0.25, 0.14), Vector2(0.215, 0.14), Vector2(0.17, 0.05)], 12,
		Vector3.ZERO, true, false)
	b.cyl("glass", Vector3(-0.45, 0.955, 0.02), 0.198, 0.198, 0.012, 12)
	# Воронка в горлышке бутыли.
	_small_bottle(b, Vector3(-0.08, 0.86, 0.12))
	b.lathe("steel", Vector3(-0.08, 1.17, 0.12), [Vector2(0.012, 0.0), Vector2(0.014, 0.05),
		Vector2(0.085, 0.14), Vector2(0.075, 0.14), Vector2(0.008, 0.055)], 10,
		Vector3.ZERO, false, false)
	# Стойка с четырьмя пустыми бутылками.
	b.box("oak", Vector3(0.40, 0.875, -0.14), Vector3(0.58, 0.03, 0.18))
	for x: float in [0.125, 0.675]:
		b.box("dark", Vector3(x, 0.95, -0.14), Vector3(0.03, 0.18, 0.14))
	for z: float in [-0.22, -0.07]:
		b.box("dark", Vector3(0.40, 0.99, z), Vector3(0.58, 0.025, 0.02))
	for i in 4:
		_small_bottle(b, Vector3(0.20 + 0.135 * float(i), 0.89, -0.14))
	# Ящик с тарой на полу рядом.
	_crate(b, Vector3(1.05, 0.0, 0.05), Vector3(0.46, 0.28, 0.34))
	for x: float in [0.94, 1.06, 1.16]:
		_small_bottle(b, Vector3(x, 0.03, 0.05))
	return _finish(b, "BottlingBench")


# ---------------------------------------------------------------------------
# 5. Стол этикеток (поверхность y = 0.85; центр свободен под превью)
# ---------------------------------------------------------------------------

static func build_label_table() -> Node3D:
	var b := Builder.new()
	_legs(b, "oak", Vector2(0.60, 0.33), 0.79, 0.08)
	_planks(b, "pine", 1.40, 0.82, 0.845, 0.055)
	b.box("oak", Vector3(0.0, 0.74, -0.33), Vector3(1.14, 0.10, 0.04))
	b.box("oak", Vector3(0.0, 0.74, 0.33), Vector3(1.14, 0.10, 0.04))
	for x: float in [-0.60, 0.60]:
		b.box("dark", Vector3(x, 0.24, 0.0), Vector3(0.05, 0.05, 0.62))
	b.box("dark", Vector3(0.0, 0.24, 0.0), Vector3(1.18, 0.05, 0.05))
	# Коврик: тонкий, чтобы превью-бутылки стояли на y = 0.85.
	b.box("felt", Vector3(0.0, 0.8475, 0.03), Vector3(0.96, 0.005, 0.44))
	# Баночки с красками.
	var paints: Array[String] = ["red", "ochre", "green", "blue"]
	for i in 4:
		var at := Vector3(-0.46 + 0.14 * float(i), 0.89, -0.28)
		b.cyl("glass", at, 0.048, 0.048, 0.08, 8)
		b.cyl(paints[i], at + Vector3(0.0, -0.012, 0.0), 0.04, 0.04, 0.052, 8)
		b.cyl("birch", at + Vector3(0.0, 0.047, 0.0), 0.032, 0.032, 0.012, 8)
	# Кружка с кистями и кисточка на коврике.
	b.cyl("copper", Vector3(0.18, 0.905, -0.29), 0.045, 0.052, 0.11, 8)
	for side: float in [-1.0, 0.0, 1.0]:
		var top := Vector3(0.18 + side * 0.07, 1.11, -0.29)
		b.beam("birch", Vector3(0.18, 0.92, -0.29), top, 0.012)
		b.ball("leather", top + Vector3(side * 0.008, 0.022, 0.0), Vector3(0.012, 0.028, 0.012), 5, 2)
	b.cyl("oak", Vector3(0.50, 0.862, 0.14), 0.008, 0.008, 0.22, 6, Vector3(90.0, 35.0, 0.0))
	b.box("steel", Vector3(0.431, 0.862, 0.041), Vector3(0.02, 0.016, 0.035), Vector3(0.0, 35.0, 0.0))
	b.ball("red", Vector3(0.414, 0.862, 0.017), Vector3(0.012, 0.01, 0.022), 5, 2)
	# Стопка бумажных этикеток.
	for i in 6:
		b.box("paper", Vector3(0.52, 0.849 + 0.008 * float(i), -0.24), Vector3(0.20, 0.007, 0.14),
			Vector3(0.0, 4.0 * float(i % 3) - 4.0, 0.0))
	return _finish(b, "LabelTable")


# ---------------------------------------------------------------------------
# 6. Верстак
# ---------------------------------------------------------------------------

static func build_workbench() -> Node3D:
	var b := Builder.new()
	_legs(b, "dark", Vector2(0.82, 0.29), 0.82, 0.12)
	_planks(b, "oak", 1.90, 0.78, 0.93, 0.11)
	_planks(b, "pine", 1.66, 0.62, 0.30, 0.04)
	# Тиски спереди слева: плита с выступом под подвижную губку, губки, винт, вороток.
	b.box("iron", Vector3(-0.68, 0.965, 0.38), Vector3(0.24, 0.07, 0.24))
	for z: float in [0.34, 0.45]:
		b.box("iron", Vector3(-0.68, 1.05, z), Vector3(0.24, 0.10, 0.055))
	b.cyl("steel", Vector3(-0.68, 0.99, 0.51), 0.025, 0.025, 0.12, 8, Vector3(90.0, 0.0, 0.0))
	b.cyl("steel", Vector3(-0.68, 0.99, 0.57), 0.01, 0.01, 0.22, 6, Vector3(0.0, 0.0, 90.0))
	# Молоток.
	b.box("birch", Vector3(-0.25, 0.95, 0.10), Vector3(0.34, 0.032, 0.04), Vector3(0.0, 18.0, 0.0))
	b.box("iron", Vector3(-0.09, 0.962, 0.048), Vector3(0.065, 0.06, 0.16), Vector3(0.0, 18.0, 0.0))
	# Пила: полотно-трапеция и рукоять.
	var blade: Array = [Vector2(0.0, 1.02), Vector2(0.52, 0.985), Vector2(0.52, 0.935), Vector2(0.0, 0.935)]
	b.extrude("steel", blade, -0.205, -0.195)
	b.box("dark", Vector3(-0.07, 0.99, -0.20), Vector3(0.15, 0.12, 0.035), Vector3(0.0, 0.0, -10.0))
	# Угольник.
	b.box("steel", Vector3(0.30, 0.936, 0.26), Vector3(0.34, 0.008, 0.045))
	b.box("dark", Vector3(0.145, 0.944, 0.16), Vector3(0.05, 0.024, 0.22))
	# Ящик с гвоздями.
	_crate(b, Vector3(0.68, 0.93, 0.08), Vector3(0.30, 0.10, 0.22))
	for i in 7:
		var at := Vector3(0.58 + 0.033 * float(i), 0.975, 0.05 + 0.028 * float(i % 3))
		b.beam("steel", at, at + Vector3(0.02, 0.05, 0.05 - 0.04 * float(i % 3)), 0.01)
	# Заготовки на нижней полке.
	for i in 3:
		b.box("birch", Vector3(-0.30, 0.34, -0.17 + 0.15 * float(i)),
			Vector3(0.72, 0.08, 0.10), Vector3(0.0, 3.0 * float(i - 1), 0.0))
	for i in 2:
		b.box("pine", Vector3(-0.30, 0.42, -0.09 + 0.16 * float(i)), Vector3(0.64, 0.08, 0.11))
		b.box("pine", Vector3(0.46, 0.35, -0.10 + 0.17 * float(i)), Vector3(0.42, 0.10, 0.13),
			Vector3(0.0, -8.0, 0.0))
	return _finish(b, "Workbench")


# ---------------------------------------------------------------------------
# 7. Бутылка кваса (~0.34 м)
# ---------------------------------------------------------------------------

static func build_kvass_bottle(with_label_node: bool = true) -> Node3D:
	var b := Builder.new()
	# Корпус — главный силуэт: на High/Ultra граней вдвое больше (seg).
	b.lathe("amber", Vector3.ZERO, [Vector2(0.040, 0.0), Vector2(0.046, 0.004),
		Vector2(0.050, 0.012), Vector2(0.050, 0.185), Vector2(0.042, 0.215),
		Vector2(0.021, 0.245), Vector2(0.018, 0.295), Vector2(0.024, 0.302),
		Vector2(0.024, 0.309), Vector2(0.019, 0.315)], GraphicsSettings.seg(14))
	# Корковая пробка и бугельная скоба.
	b.cyl("birch", Vector3(0.0, 0.325, 0.0), 0.017, 0.020, 0.028, 10)
	b.cyl("red", Vector3(0.0, 0.342, 0.0), 0.021, 0.019, 0.008, 8)
	b.tube("steel", [Vector3(-0.021, 0.280, 0.0), Vector3(-0.028, 0.322, 0.0),
		Vector3(-0.016, 0.348, 0.0), Vector3(0.016, 0.348, 0.0), Vector3(0.028, 0.322, 0.0),
		Vector3(0.021, 0.280, 0.0)], 0.0025, 5)
	b.lathe("steel", Vector3(0.0, 0.277, 0.0), [Vector2(0.0205, 0.0), Vector2(0.0205, 0.007)],
		10, Vector3.ZERO, false, false)
	var root := _finish(b, "KvassBottle")
	if with_label_node:
		root.add_child(_label_patch(0.0515, 0.055, 0.155, 140.0))
	return root


## Изогнутая этикетка на лицевой стороне (+Z); UV: (0,0) — левый верхний угол.
static func _label_patch(radius: float, y0: float, y1: float, arc_deg: float) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 10
	for i in steps + 1:
		var u := float(i) / float(steps)
		var a := deg_to_rad(arc_deg) * (u - 0.5)
		var n := Vector3(sin(a), 0.0, cos(a))
		for v: float in [0.0, 1.0]:
			tool.set_normal(n)
			tool.set_uv(Vector2(u, v))
			tool.add_vertex(n * radius + Vector3(0.0, lerpf(y1, y0, v), 0.0))
	for i in steps:
		var k := i * 2
		for index: int in [k, k + 2, k + 1, k + 1, k + 2, k + 3]:
			tool.add_index(index)
	var mesh := tool.commit()
	var material := _make_material("paper")
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, material)
	var instance := MeshInstance3D.new()
	instance.name = "LabelMesh"
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


# ---------------------------------------------------------------------------
# 8. Дед Степан (~1.75 м)
# ---------------------------------------------------------------------------

## Фрагмент оболочки-цилиндра (жилетка, накидка) по дуге от центральной оси +Z.
static func _shell_patch(b: Builder, key: String, y0: float, y1: float,
		r0: float, r1: float, angle_center: float, half_angle: float,
		rows: int, cols: int, offset: float) -> void:
	for row in rows:
		var t0 := float(row) / float(rows)
		var t1 := float(row + 1) / float(rows)
		var ya := lerpf(y0, y1, t0)
		var yb := lerpf(y0, y1, t1)
		var ra := lerpf(r0, r1, t0) + offset
		var rb := lerpf(r0, r1, t1) + offset
		for col in cols:
			var u0 := float(col) / float(cols)
			var u1 := float(col + 1) / float(cols)
			var a0 := angle_center + lerpf(-half_angle, half_angle, u0)
			var a1 := angle_center + lerpf(-half_angle, half_angle, u1)
			var n00 := Vector3(sin(a0), 0.0, cos(a0))
			var n01 := Vector3(sin(a1), 0.0, cos(a1))
			var p00 := Vector3(sin(a0) * ra, ya, cos(a0) * ra)
			var p01 := Vector3(sin(a1) * ra, ya, cos(a1) * ra)
			var p10 := Vector3(sin(a0) * rb, yb, cos(a0) * rb)
			var p11 := Vector3(sin(a1) * rb, yb, cos(a1) * rb)
			b.tri(key, p00, p01, p11, n00, n01, n01)
			b.tri(key, p00, p11, p10, n00, n01, n00)


static func build_stepan_npc() -> Node3D:
	var b := Builder.new()
	for side: float in [-1.0, 1.0]:
		var leg := Vector3(side * 0.125, 0.0, 0.0)
		# Сапоги: округлая подошва, носок, голенище и отворот.
		b.ball("dark", leg + Vector3(0.0, 0.035, 0.060), Vector3(0.115, 0.040, 0.185), 18, 6)
		b.ball("leather", leg + Vector3(0.0, 0.098, 0.080), Vector3(0.104, 0.085, 0.168), 18, 9)
		b.lathe("leather", leg, [
			Vector2(0.106, 0.045), Vector2(0.108, 0.130), Vector2(0.118, 0.240),
			Vector2(0.124, 0.360), Vector2(0.126, 0.425),
		], 20, Vector3.ZERO, true, false)
		b.lathe("leather", leg, [
			Vector2(0.126, 0.385), Vector2(0.142, 0.405), Vector2(0.143, 0.445),
			Vector2(0.128, 0.462),
		], 20, Vector3.ZERO, false, true)
		# Плотные брючины с напуском над сапогом.
		b.lathe("wool", leg, [
			Vector2(0.118, 0.455), Vector2(0.138, 0.505), Vector2(0.133, 0.560),
			Vector2(0.127, 0.660), Vector2(0.134, 0.780), Vector2(0.140, 0.880),
		], 20, Vector3.ZERO, false, false)

		# Рукава: округлое плечо, верхняя часть, локоть, предплечье, манжета.
		var shoulder := Vector3(side * 0.255, 1.355, 0.0)
		var elbow := Vector3(side * 0.335, 1.110, 0.015)
		var wrist := Vector3(side * 0.350, 0.875, 0.065)
		b.ball("shirt", shoulder, Vector3(0.090, 0.088, 0.088), 18, 10)
		b.tube("shirt", [shoulder, shoulder.lerp(elbow, 0.5) + Vector3(side * 0.012, 0.0, 0.0), elbow], 0.086, 16)
		b.ball("shirt", elbow, Vector3(0.082, 0.084, 0.082), 16, 9)
		b.tube("shirt", [elbow, elbow.lerp(wrist, 0.55) + Vector3(side * 0.006, 0.0, 0.012), wrist], 0.073, 16)
		b.ball("shirt", wrist + Vector3(0.0, 0.025, 0.0), Vector3(0.078, 0.045, 0.078), 16, 6, false)
		# Кисти и большой палец.
		b.ball("skin", wrist + Vector3(0.0, -0.060, 0.018), Vector3(0.050, 0.072, 0.052), 16, 9, false)
		b.ball("skin", wrist + Vector3(-side * 0.040, -0.035, 0.035), Vector3(0.022, 0.036, 0.025), 10, 6, false)

	# Таз, рубаха навыпуск с пузом, пояс-кушак с узлом и кистями.
	b.ball("wool", Vector3(0.0, 0.865, 0.0), Vector3(0.225, 0.145, 0.170), 20, 10)
	b.lathe("shirt", Vector3.ZERO, [
		Vector2(0.252, 0.735), Vector2(0.262, 0.790), Vector2(0.252, 0.880),
		Vector2(0.235, 0.960), Vector2(0.232, 1.080), Vector2(0.238, 1.200),
		Vector2(0.236, 1.300), Vector2(0.218, 1.385), Vector2(0.150, 1.445),
		Vector2(0.100, 1.470),
	], 24, Vector3.ZERO, false, true)
	# Планка рубахи и пуговицы.
	b.box("shirt", Vector3(0.0, 1.120, 0.238), Vector3(0.028, 0.500, 0.014))
	for y: float in [1.060, 1.160, 1.260, 1.360]:
		b.ball("brass", Vector3(0.0, y, 0.248), Vector3(0.012, 0.012, 0.008), 12, 6, false)
	# Кушак.
	b.lathe("ochre", Vector3.ZERO, [
		Vector2(0.244, 0.930), Vector2(0.256, 0.955), Vector2(0.254, 0.985),
		Vector2(0.240, 1.005),
	], 24, Vector3.ZERO, false, false)
	b.ball("ochre", Vector3(0.085, 0.955, 0.245), Vector3(0.045, 0.040, 0.030), 14, 8, false)
	b.tube("ochre", [
		Vector3(0.080, 0.940, 0.250), Vector3(0.078, 0.870, 0.265), Vector3(0.060, 0.790, 0.262),
	], 0.022, 12)
	b.tube("ochre", [
		Vector3(0.100, 0.940, 0.240), Vector3(0.124, 0.870, 0.252), Vector3(0.136, 0.805, 0.246),
	], 0.020, 12)
	# Жилетка: две передние полы и спинка — оболочки по форме рубахи (над кушаком).
	for side: float in [-1.0, 1.0]:
		_shell_patch(b, "vest", 1.000, 1.385, 0.238, 0.222, side * 0.56, 0.39, 8, 7, 0.016)
		# Лямка жилетки через плечо соединяет переднюю полу со спинкой.
		b.tube("vest", [
			Vector3(side * 0.140, 1.360, 0.195),
			Vector3(side * 0.150, 1.415, 0.120),
			Vector3(side * 0.155, 1.450, 0.0),
			Vector3(side * 0.150, 1.415, -0.120),
			Vector3(side * 0.140, 1.360, -0.195),
		], 0.028, 12)
	_shell_patch(b, "vest", 1.000, 1.385, 0.238, 0.222, PI, 1.05, 8, 10, 0.014)
	for side: float in [-1.0, 1.0]:
		b.ball("vest", Vector3(side * 0.130, 1.055, 0.214), Vector3(0.040, 0.030, 0.012), 14, 8, false)

	# Воротник-стойка, шея и голова.
	b.lathe("shirt", Vector3.ZERO, [
		Vector2(0.118, 1.440), Vector2(0.128, 1.470), Vector2(0.105, 1.495),
	], 20, Vector3.ZERO, false, false)
	b.cyl("skin", Vector3(0.0, 1.465, 0.005), 0.076, 0.072, 0.110, 18)
	b.ball("skin", Vector3(0.0, 1.590, 0.005), Vector3(0.126, 0.145, 0.122), 24, 14)
	# Нос, уши, глаза, брови.
	b.ball("skin", Vector3(0.0, 1.575, 0.128), Vector3(0.034, 0.040, 0.036), 16, 9)
	for side: float in [-1.0, 1.0]:
		b.ball("skin", Vector3(side * 0.128, 1.585, 0.005), Vector3(0.022, 0.040, 0.028), 14, 8)
		b.ball("leather", Vector3(side * 0.048, 1.620, 0.112), Vector3(0.013, 0.014, 0.010), 14, 8, false)
		b.ball("beard", Vector3(side * 0.050, 1.645, 0.108), Vector3(0.036, 0.013, 0.014), 14, 6, false)
		# Небольшие бакенбарды у висков — уши остаются видны.
		b.ball("beard", Vector3(side * 0.112, 1.540, -0.012), Vector3(0.030, 0.072, 0.050), 16, 9)

	# Пышные усы и борода из нескольких прядей.
	b.ball("beard", Vector3(0.0, 1.552, 0.142), Vector3(0.024, 0.022, 0.022), 12, 7, false)
	for side: float in [-1.0, 1.0]:
		b.tube("beard", [
			Vector3(side * 0.012, 1.555, 0.146), Vector3(side * 0.045, 1.543, 0.145),
			Vector3(side * 0.082, 1.535, 0.132), Vector3(side * 0.115, 1.550, 0.110),
		], 0.020, 10)
	b.ball("beard", Vector3(0.0, 1.575, -0.055), Vector3(0.118, 0.115, 0.090), 22, 12)
	b.ball("beard", Vector3(0.0, 1.475, 0.078), Vector3(0.118, 0.125, 0.085), 22, 12)
	b.ball("beard", Vector3(0.0, 1.390, 0.105), Vector3(0.082, 0.110, 0.060), 18, 10)
	b.ball("beard", Vector3(0.0, 1.325, 0.115), Vector3(0.050, 0.090, 0.040), 14, 8)
	for side: float in [-1.0, 1.0]:
		b.ball("beard", Vector3(side * 0.060, 1.355, 0.100), Vector3(0.040, 0.075, 0.035), 14, 8, false)

	# Фуражка сидит на голове: околыш по диаметру лба (не шире черепа),
	# округлая тулья, козырёк спереди и латунная кокарда.
	b.lathe("wool", Vector3(0.0, 1.656, -0.003), [
		Vector2(0.112, 0.0), Vector2(0.116, 0.016), Vector2(0.120, 0.034),
		Vector2(0.118, 0.048),
	], 24, Vector3.ZERO, false, false)
	b.lathe("felt", Vector3(0.0, 1.698, -0.006), [
		Vector2(0.118, 0.0), Vector2(0.138, 0.016), Vector2(0.148, 0.038),
		Vector2(0.140, 0.060), Vector2(0.102, 0.074), Vector2(0.0, 0.080),
	], 24, Vector3.ZERO, false, false)
	b.ball("leather", Vector3(0.0, 1.660, 0.160), Vector3(0.104, 0.012, 0.066), 20, 6)
	b.ball("brass", Vector3(0.0, 1.681, 0.113), Vector3(0.018, 0.018, 0.010), 14, 6, false)
	return _finish(b, "StepanNPC")


# ---------------------------------------------------------------------------
# 9. Ламповый радиоприёмник
# ---------------------------------------------------------------------------

static func build_retro_radio() -> Node3D:
	var b := Builder.new()
	for x: float in [-0.28, 0.28]:
		for z: float in [-0.10, 0.10]:
			b.cyl("dark", Vector3(x, 0.02, z), 0.025, 0.035, 0.04, 8)
	# Корпус со скошенными углами (восьмигранный контур).
	var shell: Array = [Vector2(-0.39, 0.04), Vector2(0.39, 0.04), Vector2(0.41, 0.07),
		Vector2(0.41, 0.42), Vector2(0.35, 0.49), Vector2(-0.35, 0.49),
		Vector2(-0.41, 0.42), Vector2(-0.41, 0.07)]
	b.extrude("oak", shell, -0.16, 0.15)
	# Лицевая рамка.
	for y: float in [0.085, 0.435]:
		b.box("dark", Vector3(0.0, y, 0.158), Vector3(0.74, 0.03, 0.022))
	for x: float in [-0.357, 0.03, 0.357]:
		b.box("dark", Vector3(x, 0.26, 0.158), Vector3(0.028, 0.34, 0.022))
	# Тканевая решётка с планками.
	b.box("linen", Vector3(-0.163, 0.26, 0.153), Vector3(0.36, 0.32, 0.008))
	for i in 5:
		b.box("oak", Vector3(-0.163, 0.14 + 0.06 * float(i), 0.163), Vector3(0.36, 0.016, 0.014))
	# Шкала с подсветкой, риски и стрелка.
	b.box("brass", Vector3(0.193, 0.345, 0.155), Vector3(0.28, 0.13, 0.012))
	b.box("glow", Vector3(0.193, 0.345, 0.163), Vector3(0.25, 0.10, 0.006))
	for i in 9:
		b.box("leather", Vector3(0.089 + 0.026 * float(i), 0.365, 0.167),
			Vector3(0.004, 0.022 if i % 2 == 0 else 0.013, 0.002))
	b.box("red", Vector3(0.225, 0.345, 0.168), Vector3(0.006, 0.09, 0.003))
	# Две рифлёные ручки (насадки прижаты к лицевой панели, без зазора).
	for x: float in [0.115, 0.27]:
		var at := Vector3(x, 0.17, 0.157)
		b.cyl("brass", at, 0.048, 0.048, 0.012, 12, Vector3(90.0, 0.0, 0.0))
		b.cyl("leather", at + Vector3(0.0, 0.0, 0.022), 0.038, 0.034, 0.036, 10, Vector3(90.0, 0.0, 0.0))
		for i in 8:
			var a := TAU * float(i) / 8.0
			b.box("leather", at + Vector3(sin(a) * 0.038, cos(a) * 0.038, 0.02),
				Vector3(0.008, 0.008, 0.028), Vector3(0.0, 0.0, -45.0 * float(i)))
		b.box("paper", at + Vector3(0.0, 0.018, 0.042), Vector3(0.006, 0.028, 0.003))
	# Латунные накладки и телескопическая антенна.
	b.box("brass", Vector3(0.0, 0.462, 0.152), Vector3(0.22, 0.012, 0.008))
	b.cyl("steel", Vector3(0.30, 0.50, -0.09), 0.022, 0.018, 0.025, 8)
	var start := Vector3(0.30, 0.50, -0.09)
	var dir := Vector3(0.28, 0.96, 0.0).normalized()
	for i in 3:
		b.tube("steel", [start + dir * 0.17 * float(i), start + dir * 0.17 * float(i + 1)],
			0.008 - 0.002 * float(i), 5)
	b.ball("steel", start + dir * 0.52, Vector3(0.012, 0.012, 0.012), 6, 3)
	var root := _finish(b, "RetroRadio")
	# Индикатор: отдельный меш со своим материалом на поверхности 0.
	var lamp := Builder.new()
	lamp.ball("glass", Vector3.ZERO, Vector3(0.022, 0.022, 0.014), 8, 4)
	var holder := _finish(lamp, "Lamp")
	var indicator := holder.get_child(0) as MeshInstance3D
	holder.remove_child(indicator)
	holder.free()
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.22, 0.20, 0.16)
	material.roughness = 0.3
	material.emission_enabled = true
	material.emission = Color(1.0, 0.68, 0.28)
	material.emission_energy_multiplier = 0.0
	indicator.mesh.surface_set_material(0, material)
	indicator.name = "IndicatorMesh"
	indicator.position = Vector3(0.305, 0.250, 0.160)
	root.add_child(indicator)
	return root


# ---------------------------------------------------------------------------
# 10. Кресло для веранды
# ---------------------------------------------------------------------------

static func build_chair() -> Node3D:
	var b := Builder.new()
	for side: float in [-1.0, 1.0]:
		var x := side * 0.31
		b.beam("oak", Vector3(x, 0.001, 0.29), Vector3(x, 0.655, 0.27), 0.065)
		b.beam("oak", Vector3(x, 0.008, -0.34), Vector3(x, 0.42, -0.24), 0.065)
		# Стойка спинки с наклоном назад.
		b.beam("oak", Vector3(x * 0.92, 0.40, -0.24), Vector3(x * 0.92, 1.12, -0.44), 0.065)
		# Подлокотник лежит на передней ножке и стойке спинки, без набалдашников-«ушек».
		b.box("pine", Vector3(side * 0.315, 0.680, -0.02), Vector3(0.095, 0.04, 0.68))
		b.box("dark", Vector3(x, 0.20, -0.01), Vector3(0.035, 0.035, 0.58))
		b.box("dark", Vector3(x, 0.375, 0.0), Vector3(0.035, 0.05, 0.52))
	b.box("dark", Vector3(0.0, 0.20, 0.0), Vector3(0.60, 0.035, 0.035))
	# Сиденье из досок и мягкая подушка: горкой, красная ткань в тон деревенской мебели.
	for i in 5:
		b.box("pine", Vector3(0.0, 0.41, -0.24 + 0.135 * float(i)), Vector3(0.68, 0.035, 0.12))
	b.box("dark", Vector3(0.0, 0.375, 0.30), Vector3(0.68, 0.05, 0.035))
	var pillow := [[0.455, 0.050], [0.495, 0.062], [0.500, 0.068], [0.495, 0.062], [0.455, 0.050]]
	for i in 5:
		var slice: Array = pillow[i]
		b.box("shirt", Vector3(0.0, 0.43 + float(slice[1]) * 0.5, 0.02 + 0.086 * (float(i) - 2.0)),
			Vector3(float(slice[0]), float(slice[1]), 0.090))
	# Спинка: перекладины и верхняя фигурная доска.
	var tilt := Vector3(-15.5, 0.0, 0.0)
	b.box("pine", Vector3(0.0, 0.56, -0.284), Vector3(0.56, 0.07, 0.035), tilt)
	for i in 4:
		b.box("pine", Vector3(-0.18 + 0.12 * float(i), 0.80, -0.35), Vector3(0.065, 0.46, 0.025), tilt)
	b.box("oak", Vector3(0.0, 1.05, -0.42), Vector3(0.66, 0.13, 0.05), tilt)
	b.box("oak", Vector3(0.0, 1.13, -0.443), Vector3(0.34, 0.06, 0.045), tilt)
	return _finish(b, "Chair")


# ---------------------------------------------------------------------------
# 11. Лавка у дороги
# ---------------------------------------------------------------------------

static func build_shop_kiosk() -> Node3D:
	var b := Builder.new()
	b.box("dark", Vector3(0.0, 0.05, 0.0), Vector3(2.90, 0.10, 1.90))
	for x: float in [-1.30, 1.30]:
		for z: float in [-0.80, 0.80]:
			b.box("dark", Vector3(x, 1.25, z), Vector3(0.13, 2.30, 0.13))
	# Задняя стенка и прилавок из досок.
	for i in 6:
		b.box("oak", Vector3(0.0, 0.26 + 0.355 * float(i), -0.82), Vector3(2.60, 0.34, 0.06))
	for i in 9:
		b.box("pine" if i % 2 == 0 else "oak", Vector3(-1.12 + 0.28 * float(i), 0.53, 0.78),
			Vector3(0.265, 0.86, 0.05))
	b.box("birch", Vector3(0.0, 1.00, 0.80), Vector3(2.76, 0.08, 0.46))
	# Двускатный козырёк с фронтоном.
	var pitch := rad_to_deg(atan2(0.58, 1.65))
	for side: float in [-1.0, 1.0]:
		b.box("red", Vector3(side * 0.82, 2.58, 0.05), Vector3(1.78, 0.07, 2.15),
			Vector3(0.0, 0.0, side * -pitch))
		b.box("birch", Vector3(side * 0.82, 2.55, 1.14), Vector3(1.78, 0.10, 0.05),
			Vector3(0.0, 0.0, side * -pitch))
	b.box("dark", Vector3(0.0, 2.90, 0.05), Vector3(0.14, 0.09, 2.20))
	# Фронтоны-щипцы: от верха задней/передней стенки до низа скатов (без щелей).
	var gable: Array = [Vector2(-1.40, 2.205), Vector2(1.40, 2.205), Vector2(1.40, 2.354),
		Vector2(0.0, 2.819), Vector2(-1.40, 2.354)]
	b.extrude("pine", gable, 0.82, 0.88)
	b.extrude("pine", gable, -0.88, -0.82)
	b.box("dark", Vector3(0.0, 2.28, 0.86), Vector3(2.76, 0.10, 0.10))
	# Чистая вывеска-дощечка в рамке.
	b.box("birch", Vector3(0.0, 2.06, 0.89), Vector3(1.30, 0.28, 0.05))
	for y: float in [1.91, 2.21]:
		b.box("dark", Vector3(0.0, y, 0.90), Vector3(1.38, 0.035, 0.06))
	for x: float in [-0.60, 0.60]:
		b.box("iron", Vector3(x, 2.24, 0.90), Vector3(0.025, 0.10, 0.02))
	# Полки с бутылками и ящиками.
	for y: float in [1.20, 1.68]:
		b.box("pine", Vector3(0.0, y, -0.66), Vector3(2.46, 0.05, 0.27))
	for i in 6:
		_small_bottle(b, Vector3(-1.05 + 0.17 * float(i), 1.225, -0.66))
	for i in 4:
		_small_bottle(b, Vector3(0.45 + 0.19 * float(i), 1.705, -0.66))
	_crate(b, Vector3(0.65, 1.225, -0.66), Vector3(0.52, 0.22, 0.24))
	_crate(b, Vector3(-0.70, 1.705, -0.66), Vector3(0.46, 0.22, 0.24))
	_crate(b, Vector3(-0.95, 0.10, 1.14), Vector3(0.50, 0.30, 0.32))
	_small_bottle(b, Vector3(0.85, 1.04, 0.80))
	_small_bottle(b, Vector3(0.99, 1.04, 0.82))
	# Боковой кованый фонарь.
	b.tube("iron", [Vector3(1.36, 1.98, 0.84), Vector3(1.50, 2.04, 0.90),
		Vector3(1.64, 1.98, 0.92), Vector3(1.64, 1.90, 0.92)], 0.018, 5)
	var lantern := Vector3(1.64, 1.73, 0.92)
	b.cyl("glow", lantern, 0.07, 0.085, 0.18, 6)
	b.cyl("iron", lantern + Vector3(0.0, -0.11, 0.0), 0.07, 0.095, 0.04, 6)
	b.cyl("iron", lantern + Vector3(0.0, 0.13, 0.0), 0.12, 0.02, 0.09, 6)
	return _finish(b, "ShopKiosk")


# ---------------------------------------------------------------------------
# 12. Кирпичная труба
# ---------------------------------------------------------------------------

## height — полная высота вместе с колпаком (не меньше 0.8 м).
static func build_chimney(height: float = 1.4) -> Node3D:
	var b := Builder.new()
	var total := maxf(height, 0.8)
	# Все отметки по высоте — доли эталона 1.4 м: короткая труба (0.8) не
	# сжимает пояса и карниз в комок, а вид 1.4 остаётся прежним.
	var s := total / 1.4
	var neck := 0.98 * s
	# Цоколь, ствол и выступающие угловые лопатки кладки.
	b.box("brick", Vector3(0.0, 0.06 * s, 0.0), Vector3(0.56, 0.12 * s, 0.56))
	var shaft_mid := (0.12 * s + neck) * 0.5
	var shaft_h := neck - 0.12 * s
	b.box("brick", Vector3(0.0, shaft_mid, 0.0), Vector3(0.40, shaft_h, 0.40))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			b.box("brick_light", Vector3(x * 0.185, shaft_mid, z * 0.185), Vector3(0.09, shaft_h, 0.09))
	# Пояса кладки по стволу (вместо кирпичей-наклеек).
	for k: float in [0.34, 0.68]:
		b.box("brick_light", Vector3(0.0, lerpf(0.12 * s, neck, k), 0.0), Vector3(0.46, 0.055 * s, 0.46))
	# Ступенчатый карниз с закопчённым устьем.
	b.box("brick_light", Vector3(0.0, neck + 0.035 * s, 0.0), Vector3(0.50, 0.07 * s, 0.50))
	b.box("brick_light", Vector3(0.0, neck + 0.09 * s, 0.0), Vector3(0.58, 0.06 * s, 0.58))
	b.box("brick", Vector3(0.0, neck + 0.135 * s, 0.0), Vector3(0.63, 0.035 * s, 0.63))
	b.box("soot", Vector3(0.0, neck + 0.155 * s, 0.0), Vector3(0.26, 0.012 * s, 0.26))
	# Дымник: закопчённая труба с железным ободом и приземистый колпак на ней.
	b.cyl("soot", Vector3(0.0, neck + 0.23 * s, 0.0), 0.14, 0.125, 0.16 * s, 8)
	b.cyl("iron", Vector3(0.0, neck + 0.315 * s, 0.0), 0.155, 0.155, 0.025 * s, 8)
	b.lathe("iron", Vector3(0.0, neck + 0.325 * s, 0.0), [Vector2(0.30, 0.0), Vector2(0.30, 0.022 * s),
		Vector2(0.23, 0.040 * s), Vector2(0.09, 0.080 * s), Vector2(0.0, 0.095 * s)], 8,
		Vector3(0.0, 22.5, 0.0), true, false)
	return _finish(b, "Chimney")


# ---------------------------------------------------------------------------
# 13. Деревянный мостик через ручей
# ---------------------------------------------------------------------------

## Проход вдоль Z: плоский настил (верх на y = 0.22, вровень с коллизией),
## под ним лёгкая арка продольных брусьев, сваи-опоры на дне ручья, торцевые
## устои и перила с верхней и средней перекладинами.
static func build_wooden_bridge(length: float = 5.0, width: float = 2.4) -> Node3D:
	var b := Builder.new()
	var half := length * 0.5
	var arch := func(z: float) -> float:
		return 0.04 * (1.0 - pow(z / half, 2.0))
	# Два продольных бруса, выгнутых по дуге тремя сегментами (под настилом).
	var beam_x := width * 0.5 - 0.30
	for side: float in [-1.0, 1.0]:
		for k in 3:
			var z0 := -half + length * float(k) / 3.0
			var z1 := -half + length * float(k + 1) / 3.0
			b.beam("dark", Vector3(side * beam_x, 0.095 + arch.call(z0), z0),
				Vector3(side * beam_x, 0.095 + arch.call(z1), z1), 0.16)
	# Поперечные доски настила: верх плоский на y = 0.22, без подъёма к середине.
	var count := clampi(roundi(length / 0.36), 8, 16)
	var pitch := length / float(count)
	for i in count:
		var z := -half + pitch * (float(i) + 0.5)
		b.box("oak", Vector3(0.025 * sin(float(i) * 2.3), 0.19, z),
			Vector3(width - 0.05 - 0.04 * absf(sin(float(i) * 1.7)), 0.06, pitch - 0.025),
			Vector3(0.0, 0.8 * sin(float(i) * 3.1), 0.0))
	# Сваи на два ряда, насадки и поперечные связи (мост стоит на дне ручья).
	for bz: float in [-half * 0.38, half * 0.38]:
		for side: float in [-1.0, 1.0]:
			b.lathe("dark", Vector3(side * beam_x, -0.58, bz),
				[Vector2(0.115, 0.0), Vector2(0.095, 0.64)], 8, Vector3.ZERO, false, true)
		b.box("oak", Vector3(0.0, 0.0, bz), Vector3(width - 0.34, 0.10, 0.18))
		b.box("oak", Vector3(0.0, -0.36, bz), Vector3(width - 0.40, 0.08, 0.09))
	# Торцевые устои-лежни под концами настила.
	for ez: float in [-half + 0.14, half - 0.14]:
		b.box("dark", Vector3(0.0, 0.03, ez), Vector3(width - 0.20, 0.20, 0.24))
	# Перила: стойки и две перекладины с каждой стороны.
	var rail_x := width * 0.5 - 0.12
	var rail_len := length - 0.24
	for side: float in [-1.0, 1.0]:
		var x := side * rail_x
		for pz: float in [-half + 0.18, -half * 0.34, half * 0.34, half - 0.18]:
			b.box("dark", Vector3(x, 0.50, pz), Vector3(0.10, 0.58, 0.10))
		b.box("oak", Vector3(x, 0.82, 0.0), Vector3(0.12, 0.07, rail_len))
		b.box("oak", Vector3(x, 0.56, 0.0), Vector3(0.07, 0.06, rail_len))
	return _finish(b, "WoodenBridge")


# ---------------------------------------------------------------------------
# Растительность и камни для MultiMesh: 1 поверхность = 1 draw call,
# цвет — в вершинах, основание на y = 0. Меш создаётся заново при каждом вызове,
# материал общий.
# ---------------------------------------------------------------------------

## Накопитель геометрии с цветом в вершинах (без индексов).
class ColorBuilder extends RefCounted:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var colors := PackedColorArray()

	## Треугольник, лицевой стороной обращённый в сторону outward.
	func tri(a: Vector3, b: Vector3, c: Vector3, outward: Vector3,
			na: Vector3, nb: Vector3, nc: Vector3, ca: Color, cb: Color, cc: Color) -> void:
		if (b - a).cross(c - a).dot(outward) > 0.0:
			verts.append_array(PackedVector3Array([a, c, b]))
			norms.append_array(PackedVector3Array([na, nc, nb]))
			colors.append_array(PackedColorArray([ca, cc, cb]))
		else:
			verts.append_array(PackedVector3Array([a, b, c]))
			norms.append_array(PackedVector3Array([na, nb, nc]))
			colors.append_array(PackedColorArray([ca, cb, cc]))

	## Двусторонний лист: обе стороны с одной нормалью, чтобы изнанка не темнела.
	func leaf(a: Vector3, b: Vector3, c: Vector3, n: Vector3,
			ca: Color, cb: Color, cc: Color) -> void:
		var face := (b - a).cross(c - a)
		tri(a, b, c, face, n, n, n, ca, cb, cc)
		tri(a, b, c, -face, n, n, n, ca, cb, cc)

	func commit() -> ArrayMesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = colors
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh


static func _finish_colored(builder: ColorBuilder) -> ArrayMesh:
	if not _materials.has("vertex_color"):
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.95
		_materials["vertex_color"] = material
	var mesh := builder.commit()
	mesh.surface_set_material(0, _materials["vertex_color"])
	return mesh


static func _shade(color: Color, k: float) -> Color:
	return Color(clampf(color.r * k, 0.0, 1.0), clampf(color.g * k, 0.0, 1.0),
		clampf(color.b * k, 0.0, 1.0), 1.0)


## Ортонормированный базис с осью Y вдоль up (для куполов и наклонных шляпок).
static func _basis_up(up: Vector3) -> Basis:
	var y := up.normalized()
	var x := y.cross(Vector3.FORWARD)
	if x.length_squared() < 1e-6:
		x = Vector3.RIGHT
	x = x.normalized()
	return Basis(x, y, x.cross(y))


## Горизонтальное (перпендикулярное up) направление по азимуту a.
static func _radial(up: Vector3, a: float) -> Vector3:
	var bs := _basis_up(up)
	return bs.x * sin(a) + bs.z * cos(a)


## Тело вращения/труба по кольцам с гладкими нормалями и цветом в вершинах.
## centers — локальные центры колец, radii — радиусы (0 в крайнем кольце = остриё),
## cols — цвет кольца. noise и stripe — разнобой тона по кругу и через зубей.
static func _loft_c(b: ColorBuilder, xform: Transform3D, centers: Array, radii: Array,
		seg: int, cols: Array, noise := 0.0, stripe := 0.0) -> void:
	var n := centers.size()
	var basis3 := xform.basis.orthonormalized()
	var pts: Array = []
	var nrms: Array = []
	var ccs: Array = []
	for k in n:
		var c: Vector3 = centers[k]
		var r: float = radii[k]
		var col: Color = cols[k]
		if r <= 0.0001:
			pts.append([xform * c])
			nrms.append([basis3 * (Vector3.DOWN if k == 0 else Vector3.UP)])
			ccs.append([col])
			continue
		var prev_i := maxi(k - 1, 0)
		var next_i := mini(k + 1, n - 1)
		var dr: float = maxf(radii[next_i], 0.0) - maxf(radii[prev_i], 0.0)
		var dy: float = (centers[next_i] as Vector3).y - (centers[prev_i] as Vector3).y
		var ring: Array[Vector3] = []
		var ring_n: Array[Vector3] = []
		var ring_c: Array[Color] = []
		for s in seg:
			var a := TAU * float(s) / float(seg)
			var rad := Vector3(sin(a), 0.0, cos(a))
			ring.append(xform * (c + rad * r))
			var nl := Vector3(rad.x * dy, -dr, rad.z * dy)
			if nl.length_squared() < 1e-12:
				nl = rad
			ring_n.append((basis3 * nl.normalized()).normalized())
			var tint := 1.0 + noise * sin(TAU * 3.0 * float(s) / float(seg) + 1.7 * float(k))
			if stripe != 0.0:
				tint *= 1.0 + stripe * (1.0 if s % 2 == 0 else -1.0)
			ring_c.append(_shade(col, tint))
		pts.append(ring)
		nrms.append(ring_n)
		ccs.append(ring_c)
	for k in n - 1:
		var ap: Array = pts[k]
		var bp: Array = pts[k + 1]
		var an: Array = nrms[k]
		var bn: Array = nrms[k + 1]
		var ac: Array = ccs[k]
		var bc: Array = ccs[k + 1]
		if ap.size() == 1 and bp.size() == 1:
			continue
		if bp.size() == 1:
			for s in seg:
				var t := (s + 1) % seg
				b.tri(ap[s], ap[t], bp[0], an[s] + an[t] + bn[0],
					an[s], an[t], bn[0], ac[s], ac[t], bc[0])
		elif ap.size() == 1:
			for s in seg:
				var t := (s + 1) % seg
				b.tri(ap[0], bp[s], bp[t], an[0] + bn[s] + bn[t],
					an[0], bn[s], bn[t], ac[0], bc[s], bc[t])
		else:
			for s in seg:
				var t := (s + 1) % seg
				var outv: Vector3 = an[s] + an[t] + bn[t] + bn[s]
				b.tri(ap[s], ap[t], bp[t], outv, an[s], an[t], bn[t],
					ac[s], ac[t], bc[t])
				b.tri(ap[s], bp[t], bp[s], outv, an[s], bn[t], bn[s],
					ac[s], bc[t], bc[s])


## Множитель радиуса «пушистой» доли: низкочастотная бугра по сфере.
static func _blob_bump(az: float, lat: float, phase: float, bump: float) -> float:
	if bump == 0.0:
		return 1.0
	return 1.0 + bump * (sin(az * 3.0 + phase) * cos(lat * 2.0)
		+ 0.55 * sin(az * 5.0 - phase * 1.7 + lat * 3.0))


## Гладкий «комок» листвы/ягоды: эллипсоид с мягкими нормалями, градиентом
## цвета снизу вверх и лёгкой бугрой. floor_y подрезает низ по земле.
static func _smooth_blob(b: ColorBuilder, center: Vector3, radii: Vector3, seg: int,
		rings: int, low: Color, high: Color, phase := 0.0, bump := 0.0,
		floor_y := -1000.0) -> void:
	var pts: Array = []
	var nrms: Array = []
	var ccs: Array = []
	for k in rings:
		var lat := -PI * 0.5 + PI * float(k + 1) / float(rings + 1)
		var row: Array[Vector3] = []
		var row_n: Array[Vector3] = []
		var row_c: Array[Color] = []
		for s in seg:
			var az := TAU * float(s) / float(seg)
			var d := Vector3(sin(az) * cos(lat), sin(lat), cos(az) * cos(lat))
			var bw := _blob_bump(az, lat, phase, bump)
			var p := center + Vector3(d.x * radii.x, d.y * radii.y, d.z * radii.z) * bw
			p.y = maxf(p.y, floor_y)
			row.append(p)
			row_n.append(Vector3(d.x / radii.x, d.y / radii.y, d.z / radii.z).normalized())
			var t := clampf(d.y * 0.5 + 0.5 + 0.06 * sin(az * 2.0 + phase), 0.0, 1.0)
			t = t * t * (3.0 - 2.0 * t)
			row_c.append(low.lerp(high, t))
		pts.append(row)
		nrms.append(row_n)
		ccs.append(row_c)
	var south := center + Vector3(0.0, -radii.y * _blob_bump(0.0, -PI * 0.5, phase, bump), 0.0)
	var north := center + Vector3(0.0, radii.y * _blob_bump(0.0, PI * 0.5, phase, bump), 0.0)
	south.y = maxf(south.y, floor_y)
	north.y = maxf(north.y, floor_y)
	var n_south := Vector3.DOWN
	var n_north := Vector3.UP
	var last := rings - 1
	for s in seg:
		var t := (s + 1) % seg
		b.tri(south, pts[0][s], pts[0][t], n_south + nrms[0][s] + nrms[0][t],
			n_south, nrms[0][s], nrms[0][t], low, ccs[0][s], ccs[0][t])
		b.tri(pts[last][s], pts[last][t], north, n_north + nrms[last][s] + nrms[last][t],
			nrms[last][s], nrms[last][t], n_north, ccs[last][s], ccs[last][t], high)
	for k in last:
		for s in seg:
			var t := (s + 1) % seg
			var outv: Vector3 = nrms[k][s] + nrms[k][t] + nrms[k + 1][t] + nrms[k + 1][s]
			b.tri(pts[k][s], pts[k][t], pts[k + 1][t], outv,
				nrms[k][s], nrms[k][t], nrms[k + 1][t], ccs[k][s], ccs[k][t], ccs[k + 1][t])
			b.tri(pts[k][s], pts[k + 1][t], pts[k + 1][s], outv,
				nrms[k][s], nrms[k + 1][t], nrms[k + 1][s], ccs[k][s], ccs[k + 1][t], ccs[k + 1][s])


## Точка на бугристой поверхности доли (для посадки ягод на листву).
static func _blob_point(center: Vector3, radii: Vector3, dir: Vector3, phase: float,
		bump: float) -> Vector3:
	var d := dir.normalized()
	var az := atan2(d.x, d.z)
	var lat := asin(clampf(d.y, -1.0, 1.0))
	var bw := _blob_bump(az, lat, phase, bump)
	return center + Vector3(d.x * radii.x, d.y * radii.y, d.z * radii.z) * bw


## Ромбовидный листок (двусторонний, 4 треугольника): root -> tip, полуширина
## width, приподнятый край cup, нормаль n — общая для обеих сторон.
static func _diamond_leaf(b: ColorBuilder, root: Vector3, tip: Vector3, width: float,
		cup: float, col_root: Color, col_tip: Color, n: Vector3) -> void:
	var dir := tip - root
	var side := dir.cross(Vector3.UP)
	if side.length_squared() < 1e-8:
		side = Vector3.RIGHT
	side = side.normalized()
	var mid := root + dir * 0.48 + Vector3.UP * cup
	var l := mid + side * width + Vector3.UP * cup * 0.5
	var r := mid - side * width + Vector3.UP * cup * 0.5
	var cm := col_root.lerp(col_tip, 0.55)
	b.leaf(root, l, tip, n, col_root, cm, col_tip)
	b.leaf(root, tip, r, n, col_root, col_tip, cm)


## Лепесток-лодочка: ромбик от кольца inner_r наружу, края подняты на up.
static func _petal(b: ColorBuilder, center: Vector3, radial: Vector3, up: Vector3,
		inner_r: float, length: float, half_w: float, lift: float,
		c_root: Color, c_tip: Color) -> void:
	var side := radial.cross(up).normalized()
	var root := center + radial * inner_r
	var mid := center + radial * (inner_r + length * 0.55) + up * (length * lift)
	var tip := center + radial * (inner_r + length) + up * (length * lift * 1.8)
	var l := mid + side * half_w + up * (half_w * 0.55)
	var r := mid - side * half_w + up * (half_w * 0.55)
	var cm := c_root.lerp(c_tip, 0.62)
	var n := (up + radial * 0.22).normalized()
	b.leaf(root, l, tip, n, c_root, cm, c_tip)
	b.leaf(root, tip, r, n, c_root, c_tip, cm)


## Низкий купол (серединка цветка): seg треугольников от кольца к макушке.
static func _dome(b: ColorBuilder, center: Vector3, up: Vector3, radius: float,
		height: float, seg: int, edge_col: Color, top_col: Color) -> void:
	_loft_c(b, Transform3D(_basis_up(up), center),
		[Vector3.ZERO, Vector3(0.0, height, 0.0)], [radius, 0.0], seg, [edge_col, top_col])


## Гранёный камень: плоские грани, серый гранит, случайный разнобой тона.
static func _faceted_stone(b: ColorBuilder, origin: Vector3, scale: Vector3, rings: Array,
		top: Vector3, segments: int, base_color: Color, phase: float) -> void:
	var rows: Array = []
	var ring_count := rings.size()
	for k in ring_count:
		var spec: Vector2 = rings[k]
		var row: Array[Vector3] = []
		for s in segments:
			var az := TAU * float(s) / float(segments) + 0.12 * float(k)
			var wob := 1.0 + 0.13 * sin(az * 2.0 + phase) + 0.06 * sin(az * 3.0 + phase * 1.7) \
				+ 0.04 * sin(az * 2.0 + float(k) * 1.9 + phase)
			var r := spec.x * wob * (0.94 + 0.10 * float(k) / float(maxi(ring_count - 1, 1)))
			var y := spec.y
			if k > 0:
				y += spec.y * 0.16 * sin(az * 2.0 + phase + 0.6)
			row.append(origin + Vector3(sin(az) * r * scale.x, maxf(y, 0.0) * scale.y,
				cos(az) * r * scale.z))
		rows.append(row)
	var apex := origin + Vector3(top.x * scale.x, top.y * scale.y, top.z * scale.z)
	var mid := Vector3(origin.x, origin.y + (apex.y - origin.y) * 0.42, origin.z)
	var fidx := 0
	for s in segments:
		var t := (s + 1) % segments
		_stone_face(b, origin, rows[0][s], rows[0][t], mid, base_color, fidx, phase, origin.y, apex.y)
		fidx += 1
	for k in ring_count - 1:
		for s in segments:
			var t := (s + 1) % segments
			if (s + k) % 2 == 0:
				_stone_face(b, rows[k][s], rows[k][t], rows[k + 1][t], mid, base_color, fidx,
					phase, origin.y, apex.y)
				_stone_face(b, rows[k][s], rows[k + 1][t], rows[k + 1][s], mid, base_color,
					fidx + 1, phase, origin.y, apex.y)
			else:
				_stone_face(b, rows[k][s], rows[k][t], rows[k + 1][s], mid, base_color, fidx,
					phase, origin.y, apex.y)
				_stone_face(b, rows[k][t], rows[k + 1][t], rows[k + 1][s], mid, base_color,
					fidx + 1, phase, origin.y, apex.y)
			fidx += 2
	for s in segments:
		var t := (s + 1) % segments
		_stone_face(b, rows[ring_count - 1][s], rows[ring_count - 1][t], apex, mid,
			base_color, fidx, phase, origin.y, apex.y)
		fidx += 1


static func _stone_face(b: ColorBuilder, p: Vector3, q: Vector3, w: Vector3, mid: Vector3,
		base_color: Color, fidx: int, phase: float, y0: float, y1: float) -> void:
	var n := (q - p).cross(w - p)
	if n.length_squared() < 1e-16:
		return
	n = n.normalized()
	var centroid := (p + q + w) / 3.0
	if n.dot(centroid - mid) < 0.0:
		n = -n
	var hf := clampf((centroid.y - y0) / maxf(y1 - y0, 0.001), 0.0, 1.0)
	var shade := lerpf(0.80, 1.10, hf) * (0.94 + 0.10 * sin(float(fidx) * 2.3 + phase * 4.1))
	var col := Color(
		clampf(base_color.r * shade, 0.0, 1.0),
		clampf(base_color.g * shade * (0.99 + 0.03 * sin(float(fidx) * 1.7 + phase)), 0.0, 1.0),
		clampf(base_color.b * shade * (1.0 + 0.05 * sin(float(fidx) * 1.1 + phase * 2.0)), 0.0, 1.0),
		1.0)
	b.tri(p, q, w, n, n, n, n, col, col, col)


## Тонкая изогнутая травинка-лента: 3 сегмента, острый кончик, двусторонняя.
## p0 — комель, out — наружу, side — поперёк ленты, h — высота, lean — вынос,
## droop — провис кончика, w — полуширина у комля. 10 треугольников.
static func _blade_c(b: ColorBuilder, p0: Vector3, out: Vector3, side: Vector3, h: float,
		lean: float, droop: float, w: float, c0: Color, c1: Color, c2: Color) -> void:
	var p1 := p0 + out * (lean * 0.30) + Vector3.UP * (h * 0.42)
	var p2 := p0 + out * (lean * 0.68) + Vector3.UP * (h * 0.78)
	var tip := p0 + out * lean + Vector3.UP * (h - droop)
	var w1 := w * 0.86
	var w2 := w * 0.48
	var n := (Vector3.UP + out * 0.55).normalized()
	var a0 := p0 - side * w
	var b0 := p0 + side * w
	var a1 := p1 - side * w1
	var b1 := p1 + side * w1
	var a2 := p2 - side * w2
	var b2 := p2 + side * w2
	b.leaf(a0, b0, b1, n, c0, c0, c1)
	b.leaf(a0, b1, a1, n, c0, c1, c1)
	b.leaf(a1, b1, b2, n, c1, c1, c2)
	b.leaf(a1, b2, a2, n, c1, c2, c2)
	b.leaf(a2, b2, tip, n, c2, c2, c2)


## Короткая травинка для пучка: 1 или 2 сегмента-излома, двусторонняя.
## kink = false — ромб-листок (4 тр.), true — с изломом и острым кончиком (6 тр.).
static func _grass_blade(b: ColorBuilder, p0: Vector3, out: Vector3, side: Vector3,
		h: float, lean: float, w: float, kink: bool, c0: Color, c1: Color, c2: Color) -> void:
	var n := (Vector3.UP + out * 0.55).normalized()
	var tip := p0 + out * lean + Vector3.UP * (h - lean * 0.18)
	if not kink:
		var mid := p0 + out * (lean * 0.45) + Vector3.UP * (h * 0.58)
		var wm := w * 0.70
		b.leaf(p0 - side * w, mid + side * wm, tip, n, c0, c1, c2)
		b.leaf(p0 + side * w, tip, mid - side * wm, n, c0, c2, c1)
		return
	var p1 := p0 + out * (lean * 0.42) + Vector3.UP * (h * 0.58)
	var w1 := w * 0.62
	b.leaf(p0 - side * w, p0 + side * w, p1 + side * w1, n, c0, c0, c1)
	b.leaf(p0 - side * w, p1 + side * w1, p1 - side * w1, n, c0, c1, c1)
	b.leaf(p1 - side * w1, p1 + side * w1, tip, n, c1, c1, c2)


## Густой пучок из десяти коротких травинок: 6 с изломом по 6 тр. и 4 ромбом
## по 4 тр. — 52 треугольника. Высокие в центре, раскидистые по краю; комли
## разнесены на 3–4 см, чтобы в TOP читался плотный кустик, а не звезда.
## ~0.32 м; тёмный комель -> светлее к кончику.
static func make_grass_tuft_mesh() -> ArrayMesh:
	var b := ColorBuilder.new()
	var root_color := Color(0.075, 0.135, 0.045)
	var mid_color := Color(0.115, 0.20, 0.065)
	var tip_color := Color(0.185, 0.285, 0.10)
	# [азимут, высота, вынос, полуширина, излом 0/1, вынос комля].
	var blades: Array = [
		[0.15, 0.30, 0.022, 0.019, 1, 0.004], [0.95, 0.26, 0.052, 0.018, 1, 0.018],
		[1.80, 0.19, 0.060, 0.021, 0, 0.026], [2.55, 0.32, 0.026, 0.018, 1, 0.008],
		[3.30, 0.23, 0.044, 0.020, 0, 0.020], [4.10, 0.28, 0.054, 0.018, 1, 0.022],
		[4.90, 0.18, 0.062, 0.021, 0, 0.028], [5.65, 0.31, 0.028, 0.018, 1, 0.006],
		[1.35, 0.16, 0.016, 0.019, 0, 0.003], [3.85, 0.33, 0.034, 0.018, 1, 0.012]]
	for i in blades.size():
		var spec: Array = blades[i]
		var a: float = spec[0]
		var out := Vector3(sin(a), 0.0, cos(a))
		# Лента развёрнута по-разному: в TOP пучок-фонтан, а не крест-вертушка.
		var side_a := a + 0.9 + 0.55 * sin(float(i) * 2.3)
		var side := Vector3(sin(side_a), 0.0, cos(side_a))
		var tone := 0.93 + 0.10 * sin(float(i) * 1.9 + 0.5)
		_grass_blade(b, out * float(spec[5]), out, side, spec[1], spec[2], spec[3],
			int(spec[4]) == 1, _shade(root_color, tone), _shade(mid_color, tone),
			_shade(tip_color, tone))
	return _finish_colored(b)


## Полевые цветы: три головки разной высоты на тонких изогнутых стеблях,
## у каждой 5–8 лепестков-лодочек вокруг жёлтой серединки, головки наклонены;
## три узких прикорневых листа. ~0.32 м, ~170 треугольников; лепестки кремовые
## с холодным оттенком, не кипенно-белые.
static func make_flower_tuft_mesh() -> ArrayMesh:
	var b := ColorBuilder.new()
	var stem_low := Color(0.08, 0.15, 0.06)
	var stem_mid := Color(0.13, 0.23, 0.085)
	var stem_high := Color(0.19, 0.30, 0.11)
	var leaf_low := Color(0.06, 0.13, 0.045)
	var leaf_mid := Color(0.11, 0.20, 0.07)
	var heart_edge := Color(0.46, 0.31, 0.06)
	var heart := Color(0.70, 0.52, 0.12)
	# Головки: [вершина, ось (наклон), лепестков, длина, полуширина, теплота 0..1].
	var heads: Array = [
		[Vector3(0.012, 0.300, 0.0), Vector3(0.26, 1.0, 0.34), 8, 0.046, 0.016, 0.35],
		[Vector3(-0.095, 0.205, 0.055), Vector3(-0.44, 1.0, 0.32), 6, 0.036, 0.014, 0.85],
		[Vector3(0.098, 0.150, -0.035), Vector3(0.50, 1.0, -0.24), 5, 0.028, 0.011, 0.15]]
	for hi in heads.size():
		var hspec: Array = heads[hi]
		var head: Vector3 = hspec[0]
		var up: Vector3 = (hspec[1] as Vector3).normalized()
		var count: int = hspec[2]
		var plen: float = hspec[3]
		var pw: float = hspec[4]
		var warm: float = hspec[5]
		var petal_tip := Color(0.45, 0.52, 0.63).lerp(Color(0.62, 0.55, 0.40), warm)
		var petal_root := Color(0.34, 0.31, 0.25).lerp(Color(0.44, 0.37, 0.24), warm)
		# Стебель: три-четыре кольца по три грани, плавный изгиб к головке.
		var foot := Vector3(head.x * 0.16, 0.0, head.z * 0.16)
		var sw := head - up * (plen * 0.10)
		var bow := Vector3(head.z * 0.55, 0.0, -head.x * 0.55)
		var rings: Array = [foot, foot.lerp(head, 0.42) + bow * 0.5,
			foot.lerp(head, 0.78) + bow * 0.35, sw]
		var rads: Array = [0.0085 - 0.001 * float(hi), 0.0070 - 0.0008 * float(hi),
			0.0058 - 0.0006 * float(hi), 0.0048 - 0.0005 * float(hi)]
		if hi == 2:
			rings = [foot, foot.lerp(head, 0.55) + bow * 0.4, sw]
			rads = [0.0065, 0.0055, 0.0045]
			_loft_c(b, Transform3D.IDENTITY, rings, rads, 3, [stem_low, stem_mid, stem_high])
		else:
			_loft_c(b, Transform3D.IDENTITY, rings, rads, 3,
				[stem_low, stem_mid, stem_mid.lerp(stem_high, 0.6), stem_high])
		# Лепестки-лодочки: часть поднята, часть почти плоская — головка не «тарелка».
		for i in count:
			var a := TAU * float(i) / float(count) + 0.31 * float(hi) + 0.12 * sin(float(i) * 2.1)
			var radial := _radial(up, a)
			var lift := 0.06 + 0.26 * absf(sin(float(i) * 1.7 + 0.6 + float(hi)))
			_petal(b, head, radial, up, 0.009 + 0.003 * float(hi), plen, pw, lift,
				petal_root, petal_tip)
		_dome(b, head + up * 0.0015, up, 0.0155 - 0.0028 * float(hi), 0.011 - 0.0015 * float(hi),
			5 + (hi % 2), heart_edge, heart)
	# Три узких прикорневых листа дугой.
	var leaves: Array = [
		[0.75, 0.115, 0.075, 0.014], [2.70, 0.090, 0.090, 0.012], [4.60, 0.072, 0.060, 0.012]]
	for i in leaves.size():
		var lspec: Array = leaves[i]
		var a: float = lspec[0]
		var out := Vector3(sin(a), 0.0, cos(a))
		var side := Vector3(out.z, 0.0, -out.x)
		var tone := 0.94 + 0.08 * sin(float(i) * 1.8)
		_blade_c(b, out * 0.005, out, side, lspec[1], lspec[2], 0.035, lspec[3],
			_shade(leaf_low, tone), _shade(leaf_mid, tone), _shade(leaf_mid, tone * 1.08))
	return _finish_colored(b)


## Пышный куст из семи округлых подушек листвы разного размера и формы на
## коротком стволике с веточками; по силуэту — зелёные листки, в листве — четыре
## ягоды-бусины. ~1.0 × 0.7 м, ~366 треугольников: низ тёмный, верх светлее.
static func make_bush_mesh() -> ArrayMesh:
	var b := ColorBuilder.new()
	var deep := Color(0.06, 0.14, 0.055)
	var mid := Color(0.13, 0.25, 0.09)
	var fresh := Color(0.23, 0.34, 0.12)
	# [центр, радиусы, сегменты, кольца, тон, бугра, фаза] — подушки разного
	# размера и степени «пушистости», приподняты над землёй на веточках.
	var lobes: Array = [
		[Vector3(0.0, 0.46, -0.03), Vector3(0.27, 0.19, 0.25), 9, 3, 0.70, 0.10, 0.9],
		[Vector3(-0.26, 0.30, 0.05), Vector3(0.21, 0.19, 0.20), 8, 2, 0.36, 0.13, 2.2],
		[Vector3(0.27, 0.29, 0.03), Vector3(0.20, 0.18, 0.20), 8, 2, 0.46, 0.11, 3.4],
		[Vector3(0.01, 0.27, -0.22), Vector3(0.22, 0.20, 0.17), 8, 2, 0.30, 0.14, 4.7],
		[Vector3(0.03, 0.20, 0.19), Vector3(0.19, 0.155, 0.16), 7, 2, 0.34, 0.15, 1.6],
		[Vector3(0.17, 0.50, 0.09), Vector3(0.15, 0.125, 0.15), 7, 2, 0.86, 0.10, 5.3],
		[Vector3(-0.16, 0.475, -0.11), Vector3(0.145, 0.12, 0.14), 7, 2, 0.78, 0.12, 2.9]]
	for i in lobes.size():
		var spec: Array = lobes[i]
		var center: Vector3 = spec[0]
		var radii: Vector3 = spec[1]
		var tone: float = spec[4]
		var low := deep.lerp(mid, tone * 0.55)
		var high := mid.lerp(fresh, 0.15 + tone * 0.60)
		_smooth_blob(b, center, radii, int(spec[2]), int(spec[3]), low, high,
			float(spec[6]), float(spec[5]), 0.0)
	# Короткий стволик с комельком и три веточки в подушки листвы.
	var bark_low := Color(0.14, 0.09, 0.05)
	var bark_high := Color(0.27, 0.18, 0.10)
	var bark_cols: Array = [bark_low, bark_low.lerp(bark_high, 0.5), bark_high]
	_loft_c(b, Transform3D.IDENTITY,
		[Vector3(0.0, 0.0, 0.01), Vector3(0.004, 0.07, 0.0), Vector3(0.01, 0.17, -0.01)],
		[0.050, 0.036, 0.030], 4, [bark_low, bark_low.lerp(bark_high, 0.45), bark_high])
	var twigs: Array = [
		[Vector3(0.005, 0.10, 0.0), Vector3(-0.10, 0.22, 0.02), Vector3(-0.24, 0.31, 0.05)],
		[Vector3(0.008, 0.10, 0.0), Vector3(0.12, 0.21, 0.01), Vector3(0.26, 0.30, 0.03)],
		[Vector3(0.006, 0.11, -0.01), Vector3(0.01, 0.20, -0.10), Vector3(0.01, 0.28, -0.21)]]
	for twig in twigs:
		_loft_c(b, Transform3D.IDENTITY, twig, [0.024, 0.018, 0.011], 3, bark_cols)
	# Зелёные листки-«вихры» по краю подушек: [подушка, направление, вылет, подъём, полуширина].
	var leaf_low := mid.lerp(fresh, 0.25)
	var leaf_high := mid.lerp(fresh, 0.55)
	var leaf_specs: Array = [
		[5, Vector3(0.55, 0.76, 0.34), 0.052, 0.020, 0.038],
		[6, Vector3(-0.62, 0.72, 0.30), 0.050, 0.018, 0.036],
		[2, Vector3(0.95, 0.22, 0.22), 0.050, 0.010, 0.038],
		[1, Vector3(-0.94, 0.26, 0.22), 0.050, 0.010, 0.038],
		[4, Vector3(0.30, 0.30, 0.90), 0.048, 0.014, 0.036],
		[3, Vector3(-0.40, 0.42, -0.81), 0.048, 0.014, 0.036],
		[0, Vector3(0.30, 0.92, 0.24), 0.046, 0.020, 0.036],
		[4, Vector3(-0.55, 0.45, 0.70), 0.044, 0.016, 0.034]]
	for spec in leaf_specs:
		var li := int(spec[0])
		var lobe: Array = lobes[li]
		var center: Vector3 = lobe[0]
		var radii: Vector3 = lobe[1]
		var d: Vector3 = (spec[1] as Vector3).normalized()
		var surf := _blob_point(center, radii, d, float(lobe[6]), float(lobe[5]))
		var root := center + (surf - center) * 0.84
		var tip := surf + d * float(spec[2]) + Vector3.UP * float(spec[3])
		_diamond_leaf(b, root, tip, spec[4], 0.014, leaf_low, leaf_high,
			(Vector3.UP + d * 0.45).normalized())
	# Четыре ягоды-бусины, вросшие в листву спереди и сбоку.
	var berry_low := Color(0.34, 0.05, 0.06)
	var berry_mid := Color(0.56, 0.12, 0.10)
	var berry_high := Color(0.72, 0.20, 0.13)
	var berries: Array = [
		[4, Vector3(0.34, 0.22, 0.91), 0.030], [2, Vector3(0.86, 0.16, 0.48), 0.028],
		[1, Vector3(-0.82, 0.20, 0.54), 0.028], [0, Vector3(0.10, 0.30, 0.95), 0.026]]
	for spec in berries:
		var li := int(spec[0])
		var lobe: Array = lobes[li]
		var center: Vector3 = lobe[0]
		var radii: Vector3 = lobe[1]
		var d: Vector3 = (spec[1] as Vector3).normalized()
		var surf := _blob_point(center, radii, d, float(lobe[6]), float(lobe[5]))
		var pos := center + (surf - center) * 0.93
		var br: float = spec[2]
		_loft_c(b, Transform3D(Basis(), pos),
			[Vector3(0.0, -br, 0.0), Vector3.ZERO, Vector3(0.0, br, 0.0)],
			[0.0, br, 0.0], 6, [berry_low, berry_mid, berry_high])
	return _finish_colored(b)


## Гранёный речной валун: округлая глыба-ядро на широком основании,
## боковой скол-выступ пониже, задний уступ и передняя ступенька-обломок.
## ~1.05 × 0.70 м, 240 треугольников; тёплый серый камень, не белый.
static func make_rock_mesh() -> ArrayMesh:
	var b := ColorBuilder.new()
	# Ядро: полное пузо и скошенная макушка вбок, а не низкая лепёшка.
	_faceted_stone(b, Vector3.ZERO, Vector3(1.0, 1.0, 0.86),
		[Vector2(0.30, 0.0), Vector2(0.41, 0.11), Vector2(0.43, 0.32),
			Vector2(0.35, 0.52), Vector2(0.19, 0.64)],
		Vector3(0.05, 0.70, -0.03), 11, Color(0.36, 0.34, 0.31), 0.6)
	# Боковой выступ-скол справа, своей вершиной пониже ядра.
	_faceted_stone(b, Vector3(0.38, 0.0, 0.08), Vector3(1.0, 1.0, 0.92),
		[Vector2(0.21, 0.0), Vector2(0.25, 0.12), Vector2(0.20, 0.30), Vector2(0.10, 0.40)],
		Vector3(0.02, 0.44, 0.0), 8, Color(0.34, 0.322, 0.29), 2.3)
	# Задний-левый уступ у земли.
	_faceted_stone(b, Vector3(-0.33, 0.0, -0.10), Vector3(1.0, 1.0, 0.90),
		[Vector2(0.17, 0.0), Vector2(0.19, 0.09), Vector2(0.13, 0.20)],
		Vector3(0.0, 0.24, 0.0), 7, Color(0.32, 0.305, 0.28), 4.1)
	# Передняя низкая ступенька-обломок, вросшая в основание ядра.
	_faceted_stone(b, Vector3(0.06, 0.0, 0.32), Vector3(1.0, 1.0, 0.90),
		[Vector2(0.14, 0.0), Vector2(0.12, 0.10)],
		Vector3(0.01, 0.17, 0.0), 6, Color(0.38, 0.355, 0.31), 5.4)
	return _finish_colored(b)


## Кустик лесных ягод: пять округлых подушек листвы на коротком стволике с
## веточками, десять круглых малиновых ягод, вросших в подушки, и три
## листка-вихра. ~0.80 × 0.55 м, ~350 треугольников; 1 материал.
static func make_berry_bush_mesh() -> ArrayMesh:
	var b := ColorBuilder.new()
	var deep := Color(0.05, 0.125, 0.05)
	var mid := Color(0.105, 0.215, 0.08)
	var fresh := Color(0.20, 0.31, 0.115)
	# [центр, радиусы, сегменты, кольца, тон, бугра, фаза] — как у n_bush, но
	# куст чуть компактнее и приземистее, чтобы ягоды сидели на виду.
	var lobes: Array = [
		[Vector3(0.0, 0.36, -0.02), Vector3(0.25, 0.19, 0.23), 8, 3, 0.66, 0.09, 0.9],
		[Vector3(-0.22, 0.235, 0.04), Vector3(0.185, 0.165, 0.175), 7, 2, 0.34, 0.12, 2.2],
		[Vector3(0.23, 0.23, 0.03), Vector3(0.18, 0.16, 0.175), 7, 2, 0.46, 0.10, 3.4],
		[Vector3(0.02, 0.19, 0.16), Vector3(0.175, 0.14, 0.15), 7, 2, 0.30, 0.13, 4.7],
		[Vector3(0.02, 0.215, -0.17), Vector3(0.185, 0.155, 0.155), 7, 2, 0.40, 0.12, 1.6]]
	for i in lobes.size():
		var spec: Array = lobes[i]
		var tone: float = spec[4]
		_smooth_blob(b, spec[0], spec[1], int(spec[2]), int(spec[3]),
			deep.lerp(mid, tone * 0.55), mid.lerp(fresh, 0.15 + tone * 0.60),
			float(spec[6]), float(spec[5]), 0.0)
	# Короткий стволик с комельком и веточки в подушки листвы.
	var bark_low := Color(0.13, 0.085, 0.05)
	var bark_high := Color(0.25, 0.17, 0.095)
	var bark_cols: Array = [bark_low, bark_low.lerp(bark_high, 0.5), bark_high]
	_loft_c(b, Transform3D.IDENTITY,
		[Vector3(0.0, 0.0, 0.01), Vector3(0.004, 0.06, 0.0), Vector3(0.01, 0.15, -0.01)],
		[0.046, 0.033, 0.027], 4, bark_cols)
	var twigs: Array = [
		[Vector3(0.005, 0.09, 0.0), Vector3(-0.09, 0.18, 0.02), Vector3(-0.21, 0.25, 0.04)],
		[Vector3(0.008, 0.09, 0.0), Vector3(0.11, 0.17, 0.01), Vector3(0.22, 0.24, 0.03)],
		[Vector3(0.006, 0.10, -0.01), Vector3(0.02, 0.16, 0.09), Vector3(0.02, 0.21, 0.15)]]
	for twig in twigs:
		_loft_c(b, Transform3D.IDENTITY, twig, [0.022, 0.017, 0.010], 3, bark_cols)
	# Ягоды: тёмный бордовый низ -> спелая малина сверху; круглые, сидят в листве.
	var berry_low := Color(0.19, 0.02, 0.04)
	var berry_mid := Color(0.35, 0.045, 0.075)
	var berry_high := Color(0.48, 0.08, 0.115)
	# [подушка, направление, радиус] — восемь ягод на верхних и боковых скатах.
	var berries: Array = [
		[2, Vector3(0.60, 0.44, 0.66), 0.046], [1, Vector3(-0.78, 0.36, 0.50), 0.043],
		[3, Vector3(0.20, 0.52, 0.83), 0.048], [3, Vector3(-0.46, 0.26, 0.85), 0.041],
		[0, Vector3(0.32, 0.80, 0.34), 0.044], [0, Vector3(-0.44, 0.76, 0.28), 0.041],
		[4, Vector3(0.46, 0.36, -0.81), 0.043], [4, Vector3(-0.42, 0.32, -0.85), 0.041]]
	for spec in berries:
		var li := int(spec[0])
		var lobe: Array = lobes[li]
		var center: Vector3 = lobe[0]
		var radii: Vector3 = lobe[1]
		var d: Vector3 = (spec[1] as Vector3).normalized()
		var surf := _blob_point(center, radii, d, float(lobe[6]), float(lobe[5]))
		var pos := center + (surf - center) * 0.93
		var br: float = spec[2]
		_smooth_blob(b, pos, Vector3(br, br * 0.94, br), 6, 2,
			berry_low, berry_mid.lerp(berry_high, 0.35 + 0.25 * float(li % 2)),
			1.1 * float(li) + 0.6, 0.0)
	# Три листка-вихра на верхних подушках.
	var leaf_low := mid.lerp(fresh, 0.25)
	var leaf_high := mid.lerp(fresh, 0.55)
	var leaf_specs: Array = [
		[0, Vector3(-0.20, 0.90, -0.38), 0.048, 0.020, 0.036],
		[2, Vector3(0.95, 0.24, 0.22), 0.048, 0.010, 0.036],
		[4, Vector3(0.30, 0.30, 0.90), 0.046, 0.014, 0.034]]
	for spec in leaf_specs:
		var lobe: Array = lobes[int(spec[0])]
		var center: Vector3 = lobe[0]
		var radii: Vector3 = lobe[1]
		var d: Vector3 = (spec[1] as Vector3).normalized()
		var surf := _blob_point(center, radii, d, float(lobe[6]), float(lobe[5]))
		var leaf_root := center + (surf - center) * 0.84
		var leaf_tip := surf + d * float(spec[2]) + Vector3.UP * float(spec[3])
		_diamond_leaf(b, leaf_root, leaf_tip, spec[4], 0.014, leaf_low, leaf_high,
			(Vector3.UP + d * 0.45).normalized())
	return _finish_colored(b)


## Гриб: ровная ножка с комельком (светло-бежевая), округлый купол-шляпка
## с валиком-краем и тёмным исподом-пластинками, плотно сидящий на ножке.
## seg — сегменты; stem_rings — колец ножки (2–4).
static func _mushroom_c(b: ColorBuilder, base: Vector3, axis: Vector3, height: float,
		stem_r: float, cap_r: float, cap_h: float, seg: int, stem_rings: int,
		stem_low: Color, stem_high: Color, cap_edge: Color, cap_top: Color) -> void:
	var up := axis.normalized()
	var bend := Vector3(0.08 * height * up.x, 0.0, 0.08 * height * up.z)
	var centers: Array = []
	var radii: Array = []
	var cols: Array = []
	if stem_rings >= 4:
		centers = [Vector3.ZERO, Vector3(bend.x * 0.12, height * 0.09, bend.z * 0.12),
			Vector3(bend.x * 0.65, height * 0.58, bend.z * 0.65), Vector3(bend.x, height, bend.z)]
		radii = [stem_r * 1.38, stem_r * 1.22, stem_r * 1.02, stem_r * 0.94]
		cols = [stem_low, stem_low, stem_low.lerp(stem_high, 0.6), stem_high]
	elif stem_rings == 3:
		centers = [Vector3.ZERO, Vector3(bend.x * 0.6, height * 0.55, bend.z * 0.6),
			Vector3(bend.x, height, bend.z)]
		radii = [stem_r * 1.35, stem_r * 1.04, stem_r * 0.94]
		cols = [stem_low, stem_low.lerp(stem_high, 0.55), stem_high]
	else:
		centers = [Vector3.ZERO, Vector3(bend.x, height, bend.z)]
		radii = [stem_r * 1.32, stem_r * 0.94]
		cols = [stem_low, stem_high]
	_loft_c(b, Transform3D(Basis(), base), centers, radii, seg, cols, 0.04)
	# Шляпка сидит на верхушке ножки: край-валик свисает ниже стыка.
	var cap_xf := Transform3D(_basis_up(up), base + Vector3(bend.x, height, bend.z) - up * (0.12 * cap_h))
	_loft_c(b, cap_xf,
		[Vector3(0.0, -0.14 * cap_h, 0.0), Vector3(0.0, 0.04 * cap_h, 0.0),
			Vector3(0.0, 0.56 * cap_h, 0.0), Vector3(0.0, 0.88 * cap_h, 0.0),
			Vector3(0.0, 1.0 * cap_h, 0.0)],
		[cap_r * 0.86, cap_r, cap_r * 0.83, cap_r * 0.46, 0.0], seg,
		[cap_edge, cap_edge, cap_edge.lerp(cap_top, 0.35), cap_edge.lerp(cap_top, 0.78), cap_top],
		0.05)
	# Испод-воронка с радиальными пластинками: лучи чередуют тёмный и светлый тон.
	var under := cap_edge.darkened(0.38)
	_loft_c(b, cap_xf,
		[Vector3(0.0, -0.05 * cap_h, 0.0), Vector3(0.0, -0.13 * cap_h, 0.0)],
		[0.0, cap_r * 0.84], seg, [under.lightened(0.22), under], 0.0, 0.5)


## Россыпь из трёх грибов разного размера (большой, средний, малыш) с
## коричнево-рыжими шляпками в светлых крапинках и бежевыми ножками.
## ~0.46 м, ~300 треугольников.
static func make_mushroom_clump_mesh() -> ArrayMesh:
	var b := ColorBuilder.new()
	var stem_low := Color(0.50, 0.42, 0.29)
	var stem_high := Color(0.74, 0.66, 0.50)
	var brown_edge := Color(0.28, 0.15, 0.06)
	var brown_top := Color(0.54, 0.29, 0.11)
	var rust_edge := Color(0.33, 0.13, 0.06)
	var rust_top := Color(0.62, 0.27, 0.10)
	var tan_edge := Color(0.34, 0.20, 0.09)
	var tan_top := Color(0.60, 0.38, 0.16)
	# [основание, ось, высота, ножка, шляпка, высота шляпки, сегменты, колец].
	var shrooms: Array = [
		[Vector3(0.0, 0.0, 0.0), Vector3(0.04, 1.0, 0.03), 0.21, 0.050, 0.150, 0.125, 9, 4,
			brown_edge, brown_top],
		[Vector3(0.165, 0.0, 0.065), Vector3(0.28, 1.0, 0.14), 0.135, 0.038, 0.108, 0.095, 7, 3,
			rust_edge, rust_top],
		[Vector3(-0.145, 0.0, 0.065), Vector3(-0.30, 1.0, 0.16), 0.095, 0.030, 0.082, 0.075, 6, 2,
			tan_edge, tan_top]]
	for spec in shrooms:
		_mushroom_c(b, spec[0], spec[1], spec[2], spec[3], spec[4], spec[5], spec[6], spec[7],
			stem_low, stem_high, spec[8], spec[9])
	# Светлые крапинки-нашлёпки на шляпках большого и среднего гриба.
	var spot_edge := Color(0.60, 0.50, 0.34)
	var spot_top := Color(0.72, 0.63, 0.46)
	var spots: Array = [[0, 0.5, 0.60, 0.017], [0, 2.1, 0.48, 0.014], [0, 3.7, 0.64, 0.016],
		[0, 5.2, 0.46, 0.013], [1, 1.2, 0.56, 0.013], [1, 4.1, 0.50, 0.012]]
	for sp in spots:
		var sh: Array = shrooms[int(sp[0])]
		var base: Vector3 = sh[0]
		var up: Vector3 = (sh[1] as Vector3).normalized()
		var h: float = sh[2]
		var cr: float = sh[4]
		var ch: float = sh[5]
		var az: float = sp[1]
		var lat: float = sp[2]
		var d := Vector3(sin(az) * cos(lat), sin(lat), cos(az) * cos(lat))
		var basis := _basis_up(up)
		var bend := Vector3(0.08 * h * up.x, 0.0, 0.08 * h * up.z)
		var orig := base + Vector3(bend.x, h, bend.z) - up * (0.12 * ch)
		var local := Vector3(d.x * cr * 0.91, 0.04 * ch + d.y * ch * 0.93, d.z * cr * 0.91) - d * 0.001
		_dome(b, orig + basis * local, (basis * d).normalized(), sp[3], 0.004, 5, spot_edge, spot_top)
	return _finish_colored(b)


## Пряный пучок: три ребристых стебля с компактными зонтиками-«шапками» из
## мелких цветочков (сиренево-розовый, жёлтый, кремовый — по 7 бугорков-бусин
## в шапке) и узкие оливковые листья дугой. ~0.54 м, ~335 треугольников.
static func make_herb_clump_mesh() -> ArrayMesh:
	var b := ColorBuilder.new()
	var leaf_low := Color(0.05, 0.095, 0.022)
	var leaf_mid := Color(0.10, 0.19, 0.04)
	var leaf_tip := Color(0.17, 0.27, 0.065)
	var stem_low := Color(0.06, 0.10, 0.04)
	var stem_mid := Color(0.10, 0.16, 0.06)
	var stem_high := Color(0.15, 0.22, 0.08)
	# Зонтики: [вершина, радиус кольца цветочков, радиус цветочка, тёмный, средний, светлый, фаза].
	var umbels: Array = [
		[Vector3(0.085, 0.50, 0.03), 0.036, 0.021,
			Color(0.30, 0.16, 0.30), Color(0.46, 0.30, 0.44), Color(0.58, 0.42, 0.55), 0.4],
		[Vector3(-0.085, 0.47, -0.055), 0.033, 0.019,
			Color(0.38, 0.30, 0.08), Color(0.52, 0.44, 0.14), Color(0.64, 0.56, 0.24), 2.1],
		[Vector3(0.005, 0.42, 0.105), 0.030, 0.018,
			Color(0.38, 0.35, 0.27), Color(0.52, 0.49, 0.38), Color(0.62, 0.58, 0.46), 4.3]]
	for ui in umbels.size():
		var uspec: Array = umbels[ui]
		var top: Vector3 = uspec[0]
		var rr: float = uspec[1]
		var fr_r: float = uspec[2]
		var dark: Color = uspec[3]
		var midc: Color = uspec[4]
		var light: Color = uspec[5]
		var phase: float = uspec[6]
		# Стебель: три кольца, лёгкая дуга к зонтику.
		var foot := Vector3(top.x * 0.12, 0.0, top.z * 0.12)
		var bow := Vector3(-top.z * 0.45, 0.0, top.x * 0.45)
		var lift := Vector3(0.0, 0.006, 0.0)
		_loft_c(b, Transform3D.IDENTITY,
			[foot, foot.lerp(top, 0.52) + bow, top - lift],
			[0.0085, 0.0065, 0.0050], 3, [stem_low, stem_mid, stem_high])
		# Зонтик: ложе и венок из пяти цветочков-бусин + шестой сверху.
		var top_c := top + Vector3(0.0, 0.004, 0.0)
		_smooth_blob(b, top_c, Vector3(rr * 0.80, rr * 0.35, rr * 0.80), 5, 1,
			dark, midc, phase, 0.10, -1000.0)
		for k in 5:
			var az := TAU * float(k) / 5.0 + phase
			var fr := fr_r * (0.94 + 0.16 * sin(float(k) * 1.7 + phase))
			var fc := top_c + Vector3(sin(az) * rr,
				0.010 + 0.004 * sin(float(k) * 2.3 + phase), cos(az) * rr)
			var shade := float(k % 3) / 2.0
			var c_lo := dark.lerp(midc, 0.25 + 0.5 * shade)
			var c_hi := midc.lerp(light, 0.25 + 0.6 * shade)
			_smooth_blob(b, fc, Vector3(fr, fr * 0.82, fr), 5, 1, c_lo, c_hi,
				1.1 + 0.9 * float(k) + phase, 0.16, -1000.0)
		_smooth_blob(b, top_c + Vector3(0.0, 0.016, 0.0),
			Vector3(fr_r * 1.08, fr_r * 0.85, fr_r * 1.08), 5, 1,
			midc, light, phase + 0.8, 0.16, -1000.0)
	# Узкие листья дугой: [комель, азимут, длина, вынос, полуширина].
	var leaves: Array = [
		[Vector3(0.010, 0.008, 0.012), 0.60, 0.200, 0.105, 0.013],
		[Vector3(-0.010, 0.008, -0.012), 2.60, 0.180, 0.125, 0.012],
		[Vector3(0.004, 0.008, -0.006), 4.40, 0.160, 0.095, 0.012],
		[Vector3(0.032, 0.175, 0.016), 1.55, 0.150, 0.090, 0.011],
		[Vector3(-0.036, 0.190, -0.022), 4.05, 0.140, 0.080, 0.011],
		[Vector3(0.004, 0.125, 0.040), 0.15, 0.130, 0.080, 0.010],
		[Vector3(0.050, 0.300, 0.018), 1.40, 0.120, 0.075, 0.010],
		[Vector3(-0.056, 0.290, -0.037), 4.20, 0.115, 0.070, 0.010],
		[Vector3(0.003, 0.260, 0.070), 0.45, 0.110, 0.065, 0.009]]
	for i in leaves.size():
		var lspec: Array = leaves[i]
		var a: float = lspec[1]
		var out := Vector3(sin(a), 0.0, cos(a))
		var side_a := a + 0.6 * sin(float(i) * 1.9 + 0.5)
		var side := Vector3(sin(side_a), 0.0, cos(side_a))
		var length: float = lspec[2]
		var tone := 0.93 + 0.10 * sin(float(i) * 1.7 + 0.3)
		_blade_c(b, lspec[0], out, side, length * 0.85, lspec[3], length * 0.22, lspec[4],
			_shade(leaf_low, tone), _shade(leaf_mid, tone), _shade(leaf_tip, tone))
	return _finish_colored(b)


## Горная ель: ствол с комлем и шесть ярусов ветвей-лап с игольчатыми
## кончиками, ~7.6 м, 502 треугольника; гладкие нормали, цвет в вершинах.
static func make_pine_tree_mesh() -> ArrayMesh:
	var b := ColorBuilder.new()
	var bark_dark := Color(0.26, 0.17, 0.10)
	var bark_warm := Color(0.47, 0.31, 0.17)
	# Ствол: комель с расширением и сбег кверху, лёгкая дуга.
	_loft_c(b, Transform3D.IDENTITY,
		[Vector3(0.0, 0.0, 0.0), Vector3(0.015, 0.45, 0.0), Vector3(0.03, 1.70, -0.01),
			Vector3(0.01, 3.40, -0.01), Vector3(-0.01, 5.0, 0.0), Vector3(0.0, 6.60, 0.0)],
		[0.34, 0.21, 0.155, 0.115, 0.07, 0.0], 8,
		[bark_dark, bark_dark.lerp(bark_warm, 0.45), bark_warm, bark_warm,
			bark_warm.darkened(0.12), bark_warm.darkened(0.22)], 0.09)
	# Ярусы: [низ, радиус, макушка, зубцов, поворот]. Зубцов чётное число и
	# вдвое меньше прежнего (18→12): лапы всё те же, а ель на 130 треугольников
	# дешевле — на 152 соснах и 84 дубах это четверть леса по геометрии.
	var tiers: Array = [
		[1.15, 2.20, 3.25, 12, 0.00], [2.20, 1.96, 4.20, 12, 0.34],
		[3.20, 1.67, 5.10, 10, 0.68], [4.10, 1.39, 5.95, 10, 0.18],
		[4.95, 1.10, 6.80, 8, 0.52], [5.80, 0.80, 7.60, 8, 0.86]]
	var deep := Color(0.09, 0.22, 0.15)
	var light := Color(0.35, 0.51, 0.25)
	var needle_tip := Color(0.47, 0.61, 0.29)
	var last_tier := tiers.size() - 1
	for k in tiers.size():
		var y_base: float = tiers[k][0]
		var radius: float = tiers[k][1]
		var y_top: float = tiers[k][2]
		var count: int = tiers[k][3]
		var rot: float = tiers[k][4]
		var height := y_top - y_base
		var ox := 0.07 * sin(float(k) * 2.3) if k < last_tier else 0.0
		var oz := 0.07 * cos(float(k) * 1.7) if k < last_tier else 0.0
		var axis := Vector3(ox, 0.0, oz)
		var apex := axis + Vector3(0.0, y_top, 0.0)
		var under := axis + Vector3(0.0, y_base + height * 0.28, 0.0)
		var tone := deep.lerp(light, float(k) / float(last_tier))
		var c_top := tone.lightened(0.06)
		var c_under := tone.darkened(0.46)
		var mid_ring: Array[Vector3] = []
		var rim_ring: Array[Vector3] = []
		var dirs: Array[Vector3] = []
		for s in count:
			var a := rot + TAU * float(s) / float(count)
			var dir := Vector3(sin(a), 0.0, cos(a))
			dirs.append(dir)
			var wob := 1.0 + 0.07 * sin(float(s * 5 + k * 3)) + 0.05 * sin(a * 3.0 + float(k) * 1.9)
			var mid_y := lerpf(y_base, y_top, 0.42) + 0.04 * height * sin(float(s * 3 + k))
			mid_ring.append(axis + dir * radius * 0.52 * wob + Vector3(0.0, mid_y, 0.0))
			if s % 2 == 0:
				# Свисающая лапа-зубец: длиннее и ниже выемки.
				var reach := 1.0 + 0.11 * sin(float(s * 5 + k * 3)) + 0.07 * sin(a * 2.0 + float(k) * 2.7)
				var rim_y := y_base - height * 0.06 + 0.08 * height * sin(float(s * 3 + k * 2))
				rim_ring.append(axis + dir * radius * reach + Vector3(0.0, rim_y, 0.0))
			else:
				rim_ring.append(axis + dir * radius * 0.62 + Vector3(0.0, y_base + height * 0.10, 0.0))
		var n_top := Vector3.UP
		var n_under := Vector3.DOWN
		for s in count:
			var t := (s + 1) % count
			var shade_s := 0.94 + 0.08 * sin(float(s * 4 + k * 2))
			var shade_t := 0.94 + 0.08 * sin(float(t * 4 + k * 2))
			var cs_mid := _shade(tone, shade_s)
			var ct_mid := _shade(tone, shade_t)
			var cs_rim := _shade(tone.lightened(0.13 if s % 2 == 0 else -0.06), shade_s)
			var ct_rim := _shade(tone.lightened(0.13 if t % 2 == 0 else -0.06), shade_t)
			var nm_s := (dirs[s] * height + Vector3.UP * radius).normalized()
			var nm_t := (dirs[t] * height + Vector3.UP * radius).normalized()
			var nr_s := (dirs[s] * height * 0.85 + Vector3.UP * radius).normalized()
			var nr_t := (dirs[t] * height * 0.85 + Vector3.UP * radius).normalized()
			b.tri(apex, mid_ring[s], mid_ring[t], nm_s + nm_t + n_top,
				n_top, nm_s, nm_t, c_top, cs_mid, ct_mid)
			b.tri(mid_ring[s], rim_ring[s], rim_ring[t], nm_s + nr_s + nr_t,
				nm_s, nr_s, nr_t, cs_mid, cs_rim, ct_rim)
			b.tri(mid_ring[s], rim_ring[t], mid_ring[t], nm_s + nr_t + nm_t,
				nm_s, nr_t, nm_t, cs_mid, ct_rim, ct_mid)
			b.tri(under, rim_ring[t], rim_ring[s], n_under + nr_t + nr_s,
				n_under, n_under, n_under, c_under, c_under, c_under)
			if s % 2 == 0:
				# Игольчатая кисть на конце лапы: двусторонний треугольник-веер.
				var a := rot + TAU * float(s) / float(count)
				var tangent := Vector3(cos(a), 0.0, -sin(a))
				var ext := radius * 0.11 + 0.17 + 0.06 * sin(float(s) * 1.3 + float(k) * 2.1)
				var half_w := 0.07 + 0.035 * radius / 2.2
				var sprig_tip := rim_ring[s] + dirs[s] * ext + Vector3.DOWN * (0.14 + 0.05 * sin(float(s + k * 3)))
				b.leaf(rim_ring[s] - tangent * half_w, rim_ring[s] + tangent * half_w,
					sprig_tip, (Vector3.UP * 0.75 + dirs[s] * 0.45).normalized(),
					cs_rim, cs_rim, _shade(needle_tip, 0.95 + 0.08 * sin(float(s * 2 + k))))
	return _finish_colored(b)


## Берёза: белёсый ствол с чёрными поясами-чечевичками и тёмным комлем,
## развилка на три ветви и воздушная крона из девяти небольших
## оливково-золотистых кластеров с просветами и свисающими веточками.
## ~6.5 м, ~445 треугольников.
static func make_birch_tree_mesh() -> ArrayMesh:
	var b := ColorBuilder.new()
	var bark_light := Color(0.57, 0.55, 0.49)
	var bark_cream := Color(0.48, 0.46, 0.40)
	var bark_dark := Color(0.09, 0.08, 0.075)
	var bark_mid := Color(0.27, 0.24, 0.20)
	# Ствол: лёгкая S-дуга, тёмный комель, вершина теряется в кроне.
	var ys: Array[float] = [0.0, 0.22, 0.70, 1.25, 1.80, 2.35, 2.85, 3.32]
	var radii: Array[float] = [0.235, 0.175, 0.142, 0.128, 0.114, 0.100, 0.084, 0.0]
	var centers: Array[Vector3] = []
	for y in ys:
		centers.append(Vector3(0.15 * sin(y * 0.62), y, 0.05 * sin(y * 0.8)))
	_loft_c(b, Transform3D.IDENTITY, centers, radii, 8,
		[bark_dark, bark_mid, bark_cream, bark_light, bark_cream, bark_light,
			bark_cream, bark_light], 0.07)
	# Радиус ствола на высоте y: (x центра, z центра, радиус).
	var trunk_at := func(y: float) -> Vector3:
		for i in ys.size() - 1:
			if y >= ys[i] and y <= ys[i + 1]:
				var r := lerpf(radii[i], radii[i + 1], (y - ys[i]) / (ys[i + 1] - ys[i]))
				return Vector3(0.15 * sin(y * 0.62), 0.05 * sin(y * 0.8), r)
		return Vector3(0.15 * sin(y * 0.62), 0.05 * sin(y * 0.8), 0.0)
	# Чёрные пояса коры: кольца-«чулки» вокруг ствола разной толщины.
	var bands: Array[Vector2] = [Vector2(0.46, 0.070), Vector2(0.92, 0.036),
		Vector2(1.42, 0.080), Vector2(2.02, 0.042), Vector2(2.52, 0.064),
		Vector2(2.98, 0.048)]
	for bi in bands.size():
		var by := bands[bi].x
		var bh := bands[bi].y
		var lo: Vector3 = trunk_at.call(by - bh)
		var hi: Vector3 = trunk_at.call(by + bh)
		var col := _shade(bark_dark, 0.9 + 0.22 * _hash01(bi, 7))
		_loft_c(b, Transform3D.IDENTITY,
			[Vector3(lo.x, by - bh, lo.y), Vector3(hi.x, by + bh, hi.y)],
			[lo.z + 0.011, hi.z + 0.011], 6, [col, col])
	# Чечевички: косые тёмные штрихи-линзы, облегающие кору.
	var dashes: Array[Vector3] = [Vector3(0.62, 0.55, 0.42), Vector3(1.12, 2.90, 0.34),
		Vector3(1.68, 4.50, 0.40), Vector3(2.25, 1.50, 0.44), Vector3(2.72, 3.60, 0.36)]
	for di in dashes.size():
		var dash := dashes[di]
		var y := dash.x
		var tr: Vector3 = trunk_at.call(y)
		var r := tr.z + 0.009
		var az := dash.y
		var half := dash.z
		var half_h := 0.020 + 0.010 * absf(sin(float(di) * 1.7))
		var col := _shade(bark_dark, 0.9 + 0.22 * _hash01(di, 13))
		var corners: Array[Vector3] = []
		var norms: Array[Vector3] = []
		for corner in [[-1.0, -1.0], [-1.0, 1.0], [1.0, 1.0], [1.0, -1.0]]:
			var da: float = float(corner[0]) * half
			var a := az + da
			var cy: float = y + da * half * 0.55 + float(corner[1]) * half_h
			corners.append(Vector3(tr.x + sin(a) * r, cy, tr.y + cos(a) * r))
			norms.append(Vector3(sin(a), 0.0, cos(a)))
		var outv: Vector3 = norms[0] + norms[2]
		b.tri(corners[0], corners[1], corners[2], outv, norms[0], norms[1], norms[2], col, col, col)
		b.tri(corners[0], corners[2], corners[3], outv, norms[0], norms[2], norms[3], col, col, col)
	# Три ветви: развилка из ствола, концы теряются в кластерах листвы.
	var branch_cols: Array[Color] = [bark_cream.darkened(0.18), bark_cream, bark_light]
	var branches: Array = [
		[Vector3(0.14, 2.60, 0.04), Vector3(0.42, 3.75, 0.14), Vector3(0.92, 4.78, 0.26)],
		[Vector3(0.16, 2.84, 0.04), Vector3(-0.30, 4.00, -0.08), Vector3(-0.86, 4.96, -0.16)],
		[Vector3(0.15, 3.00, 0.03), Vector3(0.28, 4.22, -0.24), Vector3(0.22, 5.05, -0.54)]]
	for br in branches:
		_loft_c(b, Transform3D.IDENTITY, [br[0], br[1], br[2]], [0.070, 0.042, 0.0], 4,
			[branch_cols[0], branch_cols[1], branch_cols[2]], 0.06)
	# Крона: девять небольших кластеров с просветами — от тёмной оливы
	# в тени до тёплой золотистой листвы на макушке; не белые.
	var crown_low := Color(0.085, 0.115, 0.04)
	var crown_mid := Color(0.24, 0.285, 0.085)
	var crown_hi := Color(0.44, 0.42, 0.125)
	# [центр, радиусы, сегменты, кольца, тон].
	var lobes: Array = [
		[Vector3(0.04, 6.02, 0.00), Vector3(0.66, 0.52, 0.62), 6, 2, 0.92],
		[Vector3(0.78, 5.38, 0.22), Vector3(0.56, 0.44, 0.52), 5, 2, 0.72],
		[Vector3(-0.80, 5.46, -0.16), Vector3(0.58, 0.46, 0.54), 5, 2, 0.64],
		[Vector3(0.10, 5.18, 0.72), Vector3(0.54, 0.42, 0.50), 5, 2, 0.84],
		[Vector3(-0.10, 5.10, -0.74), Vector3(0.56, 0.42, 0.50), 5, 2, 0.58],
		[Vector3(1.28, 4.88, -0.06), Vector3(0.44, 0.34, 0.40), 5, 2, 0.60],
		[Vector3(-1.26, 4.96, 0.08), Vector3(0.44, 0.35, 0.40), 5, 2, 0.70],
		[Vector3(0.62, 5.02, -0.60), Vector3(0.46, 0.36, 0.42), 5, 2, 0.50],
		[Vector3(-0.58, 5.04, 0.56), Vector3(0.46, 0.36, 0.42), 5, 2, 0.78]]
	for i in lobes.size():
		var spec: Array = lobes[i]
		var tone: float = spec[4]
		_smooth_blob(b, spec[0], spec[1], int(spec[2]), int(spec[3]),
			crown_low.lerp(crown_mid, tone * 0.5), crown_mid.lerp(crown_hi, 0.15 + tone * 0.72),
			0.7 + 1.1 * float(i), 0.14, 0.0)
	# Свисающие веточки-серёжки под кластерами: тонкий прутик с листком на конце.
	var strands: Array = [
		[Vector3(0.36, 5.18, 0.46), Vector3(0.40, 4.98, 0.50), Vector3(0.46, 4.76, 0.52)],
		[Vector3(-0.52, 5.10, -0.44), Vector3(-0.57, 4.90, -0.47), Vector3(-0.63, 4.68, -0.49)],
		[Vector3(1.06, 4.74, 0.22), Vector3(1.12, 4.54, 0.26), Vector3(1.19, 4.32, 0.28)]]
	for st in strands:
		var tip: Vector3 = st[2]
		_loft_c(b, Transform3D.IDENTITY, [st[0], st[1], tip], [0.016, 0.011, 0.0], 3,
			[crown_mid, crown_mid.lerp(crown_hi, 0.4), crown_hi])
		var side := Vector3(1.0, 0.0, 0.0) + Vector3(0.0, 0.0, 0.6 if tip.x > 0.0 else -0.6)
		_diamond_leaf(b, tip, tip + Vector3(side.x * 0.045, -0.085, side.z * 0.045), 0.022, 0.0,
			crown_mid.lerp(crown_hi, 0.35), crown_hi, Vector3.UP)
	return _finish_colored(b)


## Гранёный треугольник: нормаль грани развёрнута в сторону outward.
static func _flat_tri(builder: ColorBuilder, a: Vector3, b: Vector3, c: Vector3,
		outward: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.dot(outward) < 0.0:
		n = -n
	builder.tri(a, b, c, outward, n, n, n, ca, cb, cc)


## Псевдослучайное число 0..1, одинаковое при каждом запуске.
static func _hash01(i: int, j: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(j) * 78.233) * 43758.5453, 1.0)


## Гребень 0..1 с острым изломом: count гребней на полный круг (стык без шва).
static func _ridge(a: float, count: int, phase: float, power: float) -> float:
	return pow(1.0 - absf(sin(a * float(count) * 0.5 + phase)), power)


## Цвет грани хребта: тёмная сине-зелёная тайга у подошвы -> серо-каменные
## склоны -> холодный снег (серо-голубой, не кипенно-белый).
## height и snow_line — в метрах, side — разворот грани вдоль хребта (-1..1),
## noise — разнобой 0..1.
static func _mountain_color(height: float, side: float, snow_line: float, noise: float) -> Color:
	if height > snow_line:
		if side < -0.25:
			return Color(0.33, 0.40, 0.56)
		if side > 0.25 and noise > 0.45:
			return Color(0.60, 0.65, 0.74)
		return Color(0.48, 0.55, 0.68) if noise > 0.4 else Color(0.40, 0.47, 0.62)
	if height < 9.0 + 2.0 * (noise - 0.5):
		return Color(0.11, 0.19, 0.15) if noise < 0.62 else Color(0.20, 0.20, 0.18)
	var tone := side + 0.7 * (noise - 0.5)
	if tone < -0.20:
		return Color(0.15, 0.19, 0.25)
	if tone > 0.24:
		return Color(0.36, 0.38, 0.42)
	return Color(0.24, 0.27, 0.32)


## Замкнутый горный массив вокруг долины в три яруса: передний невысокий
## хребет, главный снежный хребет с пиками и седловинами и задний хребет;
## у склонов есть толщина и внешний спуск, а не бумажная стенка.
## 3600 треугольников. radius — расстояние до гребня главного хребта.
## Внутренняя юбка (ряды 0–1, r 92 и 97.8 м) утоплена под землю (y -9 и -4.5:
## террейн у края долины не ниже -0.7 м), видимый склон начинается с ~101 м —
## за границей газона (86 м) и подножия-коллайдера (92 м), поэтому снег и
## скалы не вылезают из-под травы. Передний хребет — низкое предгорье (~6–12 м),
## главный от ~25 м, пики до ~60 м; снег только на главном и заднем хребтах
## (выше ~33 м). Высоты масштабируются вместе с radius.
## recesses: [{angle, half_angle, push}] — локально отодвинуть склон от порталов.
static func make_mountain_ring_mesh(radius: float = 115.0, recesses: Array = []) -> ArrayMesh:
	var b := ColorBuilder.new()
	var segments := 120
	var scale := radius / 115.0
	var step := TAU / float(segments)
	# Ряды поперёк кольца: смещение от главного гребня в долях radius.
	# Гребни: передний (-0.054), главный (+0.004), задний (+0.078).
	# Ряды 0–1 — утопленная юбка, 2–5 — подножие и предгорье, 6–7 — седло.
	var offs: Array[float] = [-0.200, -0.150, -0.118, -0.096, -0.074, -0.054, -0.034,
		-0.016, 0.004, 0.026, 0.044, 0.062, 0.078, 0.102, 0.124, 0.150]
	var row_count := offs.size()
	var front_row := 5
	var main_row := 8
	var back_row := 12
	# Полуширины скатов хребтов в долях radius: соседние хребты сходятся в седловинах.
	var front_w := 0.064
	var main_w := 0.070
	var back_w := 0.066
	# Пики: (номер сегмента, высота над хребтом, полуширина в сегментах).
	var main_peaks: Array[Vector3] = [Vector3(7, 25.0, 9.0), Vector3(14, 13.0, 6.0),
		Vector3(27, 17.0, 7.0), Vector3(43, 29.0, 11.0), Vector3(50, 16.0, 6.0),
		Vector3(61, 21.0, 8.0), Vector3(76, 27.0, 10.0), Vector3(89, 14.0, 6.0),
		Vector3(99, 30.0, 10.0), Vector3(111, 18.0, 7.0)]
	# Передний хребет: свои невысокие вершины, не совпадающие с главными пиками.
	var front_peaks: Array[Vector3] = [Vector3(4, 5.0, 5.0), Vector3(21, 4.0, 4.0),
		Vector3(35, 6.5, 6.0), Vector3(56, 4.5, 5.0), Vector3(70, 6.0, 6.0),
		Vector3(84, 4.5, 4.0), Vector3(104, 5.5, 5.0), Vector3(116, 5.0, 5.0)]
	# Задний хребет: выше переднего, но ниже главных пиков.
	var back_peaks: Array[Vector3] = [Vector3(11, 15.0, 7.0), Vector3(24, 10.0, 5.0),
		Vector3(39, 14.0, 6.0), Vector3(52, 19.0, 8.0), Vector3(66, 12.0, 6.0),
		Vector3(82, 15.0, 6.0), Vector3(95, 10.0, 5.0), Vector3(108, 17.0, 7.0)]
	var peak_sum := func(a: float, peaks: Array) -> float:
		var total := 0.0
		for peak in peaks:
			var distance := absf(angle_difference(a, step * peak.x))
			var near := maxf(0.0, 1.0 - distance / (step * peak.z))
			total = maxf(total, float(peak.y) * pow(near, 1.5))
		return total
	var grid: Array = []
	var crests := PackedFloat32Array()
	for i in segments:
		var a := step * float(i)
		var h_front := ((8.0 + 1.5 * sin(4.0 * a + 0.9) + 3.0 * _ridge(a, 9, 0.8, 1.4) \
			+ 1.8 * _ridge(a, 21, 2.3, 1.1) + 1.8 * (_hash01(i, 31) - 0.5)) \
			+ float(peak_sum.call(a, front_peaks))) * scale
		var h_main := ((24.0 + 2.5 * sin(3.0 * a + 1.3) + 7.0 * _ridge(a, 13, 0.4, 1.5) \
			+ 4.5 * _ridge(a, 29, 1.7, 1.2) + 4.0 * (_hash01(i, 41) - 0.5)) \
			+ float(peak_sum.call(a, main_peaks))) * scale
		var h_back := ((17.0 + 2.5 * sin(5.0 * a + 2.4) + 5.0 * _ridge(a, 11, 1.6, 1.5) \
			+ 3.0 * _ridge(a, 23, 0.4, 1.2) + 3.0 * (_hash01(i, 53) - 0.5)) \
			+ float(peak_sum.call(a, back_peaks))) * scale
		crests.append(maxf(h_main, maxf(h_front, h_back)) / scale)
		var column: Array[Vector3] = []
		for r in row_count:
			var offset := offs[r] * radius
			var angle := a
			var y := -3.0
			if r == 0:
				# Внутренняя юбка: с запасом ниже самой низкой точки земли у края
				# долины (террейн там не ниже -0.7 м), чтобы не торчать из травы.
				y = -9.0
			elif r == 1:
				y = -4.5
			elif r < row_count - 1:
				# Высота — верх огибающей трёх хребтов: между ними седловины.
				var tf := maxf(0.0, 1.0 - absf(offs[r] + 0.054) / front_w)
				var tm := maxf(0.0, 1.0 - absf(offs[r] - 0.004) / main_w)
				var tb := maxf(0.0, 1.0 - absf(offs[r] - 0.078) / back_w)
				if r <= front_row:
					# Предгорье — только передний хребет, без подпора главного;
					# подножие (r2) уходит на 1.5 м в грунт, склон выходит из земли.
					y = h_front * tf - (1.5 if r < front_row else 0.0)
				else:
					y = maxf(h_front * tf, maxf(h_main * tm, h_back * tb))
				if r != front_row and r != main_row and r != back_row:
					# Косые контрфорсы и кулуары: выступ к долине и по высоте.
					var spur := _ridge(a, 17, float(r) * 0.33, 1.3)
					angle += step * 0.7 * (_hash01(i, r + 5) - 0.5)
					offset += radius * (0.009 * (_hash01(i, r) - 0.5) - 0.020 * spur)
					y *= 0.84 + 0.34 * spur + 0.18 * (_hash01(i, r + 11) - 0.5)
				else:
					# Гребни чуть пилят по высоте и уходят вбок, чтобы не быть линейкой.
					angle += step * 0.22 * (_hash01(i, r + 9) - 0.5)
					y *= 0.95 + 0.10 * _hash01(i, r + 3)
			column.append(Vector3(sin(angle) * (radius + offset), y,
				cos(angle) * (radius + offset)))
		grid.append(column)
	# Локальные выемки у порталов: нижние и средние ряды отодвигаются по
	# радиусу, чтобы склон не влезал в тоннель; гребни и высоты не трогаем.
	for i in segments:
		var a := step * float(i)
		for recess in recesses:
			var dist := absf(angle_difference(a, float(recess["angle"])))
			var half := float(recess["half_angle"])
			if dist >= half:
				continue
			var weight := 0.5 + 0.5 * cos(PI * dist / half)
			var push := float(recess["push"]) * weight
			var dir := Vector3(sin(a), 0.0, cos(a))
			# all_rows — подвинуть весь столбец (включая подошвы): нужно, чтобы
			# увести подножие хребта от города, а не только средние ряды склона.
			var all_rows := bool(recess.get("all_rows", false))
			for r in range(0 if all_rows else 1, row_count if all_rows else row_count - 1):
				var v: Vector3 = grid[i][r]
				grid[i][r] = v + dir * push
	for i in segments:
		var next := (i + 1) % segments
		var a := step * (float(i) + 0.5)
		var tangent := Vector3(cos(a), 0.0, -sin(a))
		var local_crest: float = (crests[i] + crests[next]) * 0.5
		for r in row_count - 1:
			var p: Vector3 = grid[i][r]
			var q: Vector3 = grid[next][r]
			var u: Vector3 = grid[next][r + 1]
			var v: Vector3 = grid[i][r + 1]
			var faces: Array = [[p, q, u], [p, u, v]] if (i + r) % 2 == 0 else [[p, q, v], [q, u, v]]
			for f in 2:
				var face: Array = faces[f]
				var p0: Vector3 = face[0]
				var p1: Vector3 = face[1]
				var p2: Vector3 = face[2]
				# Лицо смотрит наружу от тела горы: у внутреннего склона — к долине
				# (−радиал), у внешнего — от кольца; с подъёмом вверх. Раньше нормаль
				# разворачивали по n.y > 0: у наклонных граней главного хребта, где
				# ряд заходит вперёд (контрфорс), грань отсекалась как изнанка — в
				# стене появлялась треугольная дыра цвета неба (бело-голубой лист).
				var out_ref := Vector3(sin(a), 0.0, cos(a)) \
					* (1.0 if r >= main_row else -1.0) + Vector3.UP * 0.5
				var n := (p1 - p0).cross(p2 - p0).normalized()
				if n.dot(out_ref) < 0.0:
					n = -n
				var height := (p0.y + p1.y + p2.y) / 3.0
				var noise := _hash01(i * 2 + f, r + 23)
				# Снег: только шапки главного и заднего хребтов (выше ~33 м); передний
				# хребет-предгорье (до ~22 м) остаётся скально-зелёным.
				var snow_line := clampf(local_crest * 0.70, 34.0, 40.0) \
					+ 4.0 * (_hash01(i * 2 + f, r + 57) - 0.5)
				var color := _mountain_color(height / scale, n.dot(tangent),
					snow_line, noise) * (0.94 + 0.10 * noise)
				color.a = 1.0
				_flat_tri(b, p0, p1, p2, n, color, color, color)
	return _finish_colored(b)


# ---------------------------------------------------------------------------
# 14. Деревенский колодец
# ---------------------------------------------------------------------------

## Переносит геометрию Builder в один меш: цвет палитры уходит в вершины.
static func _merge_colored(builder: Builder) -> ArrayMesh:
	var merged := ColorBuilder.new()
	for key: String in builder.verts:
		var points: PackedVector3Array = builder.verts[key]
		merged.verts.append_array(points)
		merged.norms.append_array(builder.norms[key])
		var base: Color = PALETTE[key][0]
		for i in points.size():
			# Лёгкий разнобой тона по граням (6 вершин — один прямоугольник).
			var shade := 0.92 + 0.14 * _hash01(floori(float(i) / 6.0), key.length())
			merged.colors.append(Color(base.r * shade, base.g * shade, base.b * shade))
	return _finish_colored(merged)


## Колодец ~1.9 × 2.35 × 1.4 м: деревянный сруб в три венца, дубовый обод, двускатный
## козырёк с терракотовой черепицей, ворот в железных обручах и ведро с дужкой.
static func build_well() -> Node3D:
	var b := Builder.new()
	var seg := 16
	# Сруб: тёмная основа, три венца брёвен (тёплое дерево) и дубовый обод сверху.
	b.lathe("dark", Vector3.ZERO, [
		Vector2(0.600, 0.0), Vector2(0.585, 0.40), Vector2(0.565, 0.76),
		Vector2(0.500, 0.785), Vector2(0.475, 0.770), Vector2(0.465, 0.40),
	], seg, Vector3.ZERO, false, false)
	for i in 3:
		b.lathe("oak" if i % 2 == 0 else "pine", Vector3(0.0, 0.015 + 0.245 * float(i), 0.0), [
			Vector2(0.590, 0.0), Vector2(0.625, 0.045), Vector2(0.635, 0.110),
			Vector2(0.625, 0.175), Vector2(0.590, 0.220),
		], seg, Vector3.ZERO, false, false)
	b.lathe("oak", Vector3(0.0, 0.735, 0.0), [
		Vector2(0.655, 0.0), Vector2(0.665, 0.025), Vector2(0.650, 0.055),
		Vector2(0.500, 0.062), Vector2(0.462, 0.050), Vector2(0.462, 0.0),
	], seg, Vector3.ZERO, false, false)
	# Тёмная вода: несколько концентрических колец для плотной сетки.
	b.lathe("blue", Vector3(0.0, 0.40, 0.0), [
		Vector2(0.470, 0.0), Vector2(0.34, 0.0), Vector2(0.22, 0.0),
		Vector2(0.11, 0.0), Vector2(0.0, 0.001),
	], seg, Vector3.ZERO, false, false)

	# Стойки — круглые точеные столбы с утолщением у основания и под кровлей.
	for x: float in [-0.70, 0.70]:
		b.lathe("dark", Vector3(x, 0.0, 0.0), [
			Vector2(0.078, 0.0), Vector2(0.072, 0.075), Vector2(0.058, 0.140),
			Vector2(0.055, 0.600), Vector2(0.060, 1.200), Vector2(0.055, 1.800),
			Vector2(0.062, 2.100), Vector2(0.074, 2.190), Vector2(0.068, 2.280),
			Vector2(0.0, 2.290),
		], 12, Vector3.ZERO, true, false)
	# Верхняя круглая связь между стойками.
	b.cyl("oak", Vector3(0.0, 1.86, 0.0), 0.050, 0.050, 1.52, 12, Vector3(0.0, 0.0, 90.0))
	for x: float in [-0.76, 0.76]:
		b.ball("oak", Vector3(x, 1.86, 0.0), Vector3(0.058, 0.058, 0.058), 8, 4)

	# Двускатная крыша: тёмные плиты, дранка тёплым дубом и дубовые причелины.
	var pitch := 34.0
	var cols := 7
	var rows := 3
	var tile_w := 1.78 / float(cols)
	for side: float in [-1.0, 1.0]:
		var tilt := side * pitch
		var tilt_basis := Basis.from_euler(Vector3(deg_to_rad(tilt), 0.0, 0.0))
		var slab_center := Vector3(0.0, 2.08, side * 0.36)
		b.box("dark", slab_center, Vector3(1.82, 0.07, 0.90), Vector3(tilt, 0.0, 0.0))
		for row in rows:
			var lz := -0.30 + float(row) * 0.29
			for col in cols:
				var lx := -0.89 + (float(col) + 0.5) * tile_w
				var tile_center: Vector3 = slab_center + tilt_basis * Vector3(lx, 0.045, lz)
				b.box("oak", tile_center, Vector3(tile_w - 0.012, 0.02, 0.275),
					Vector3(tilt, 0.0, 0.0))
		b.box("oak", Vector3(0.0, 1.83, side * 0.73), Vector3(1.86, 0.08, 0.05),
			Vector3(tilt, 0.0, 0.0))
	# Круглый конёк-бревно с шарами на концах.
	b.cyl("dark", Vector3(0.0, 2.34, 0.0), 0.060, 0.060, 1.90, 12, Vector3(0.0, 0.0, 90.0))
	for x: float in [-0.96, 0.96]:
		b.ball("dark", Vector3(x, 2.34, 0.0), Vector3(0.064, 0.064, 0.064), 8, 4)

	# Ворот: точёное бревно с железными обручами и намоткой верёвки.
	b.lathe("pine", Vector3(0.0, 1.38, 0.0), [
		Vector2(0.075, -0.65), Vector2(0.090, -0.60), Vector2(0.086, -0.56),
		Vector2(0.086, 0.56), Vector2(0.090, 0.60), Vector2(0.075, 0.65),
	], 14, Vector3(0.0, 0.0, 90.0), true, true)
	for x: float in [-0.56, 0.56]:
		b.cyl("iron", Vector3(x, 1.38, 0.0), 0.094, 0.094, 0.045, 14, Vector3(0.0, 0.0, 90.0))
	for i in 4:
		b.cyl("linen", Vector3(-0.040 + float(i) * 0.027, 1.38, 0.0),
			0.0915, 0.0915, 0.016, 14, Vector3(0.0, 0.0, 90.0))
	# Кованая ручка: ось, рычаг подлиннее, круглая рукоять.
	b.cyl("iron", Vector3(0.78, 1.38, 0.0), 0.022, 0.022, 0.28, 10, Vector3(0.0, 0.0, 90.0))
	b.cyl("iron", Vector3(0.88, 1.23, 0.0), 0.020, 0.020, 0.30, 10, Vector3.ZERO)
	b.ball("iron", Vector3(0.88, 1.08, 0.0), Vector3(0.034, 0.034, 0.034), 8, 4)
	b.cyl("oak", Vector3(0.96, 1.10, 0.0), 0.028, 0.028, 0.16, 10, Vector3(0.0, 0.0, 90.0))

	# Верёвка-трос от ворота к ведру и узел.
	b.tube("linen", [
		Vector3(0.0, 1.38, 0.086), Vector3(0.0, 1.31, 0.083),
		Vector3(0.0, 1.23, 0.081), Vector3(0.0, 1.15, 0.080),
	], 0.010, 6)
	b.ball("linen", Vector3(0.0, 1.145, 0.080), Vector3(0.020, 0.020, 0.020), 6, 3)

	# Ведёрко: 16 сегментов, скруглённое дно и венец, железный обруч и дужка-труба.
	var bucket := Vector3(0.0, 0.84, 0.08)
	b.lathe("oak", bucket, [
		Vector2(0.090, 0.0), Vector2(0.105, 0.012), Vector2(0.118, 0.085),
		Vector2(0.130, 0.185), Vector2(0.133, 0.200), Vector2(0.122, 0.200),
		Vector2(0.113, 0.190), Vector2(0.097, 0.060), Vector2(0.084, 0.042),
		Vector2(0.0, 0.042),
	], 16, Vector3.ZERO, true, false)
	b.lathe("iron", bucket + Vector3(0.0, 0.05, 0.0), [
		Vector2(0.118, 0.0), Vector2(0.128, 0.010), Vector2(0.128, 0.035),
		Vector2(0.119, 0.048),
	], 16, Vector3.ZERO, false, false)
	var handle_points: Array[Vector3] = []
	var arc: Array[Vector3] = [
		Vector3(-0.131, 0.186, 0.0), Vector3(-0.118, 0.238, 0.0),
		Vector3(-0.080, 0.285, 0.0), Vector3(0.0, 0.312, 0.0), Vector3(0.080, 0.285, 0.0),
		Vector3(0.118, 0.238, 0.0), Vector3(0.131, 0.186, 0.0),
	]
	for p in arc:
		handle_points.append(bucket + p)
	b.tube("iron", handle_points, 0.0095, 6)

	var root := Node3D.new()
	root.name = "Well"
	var instance := MeshInstance3D.new()
	instance.name = "WellMesh"
	instance.mesh = _merge_colored(b)
	root.add_child(instance)
	return root
