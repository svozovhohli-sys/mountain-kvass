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
	# Заслонка, приставленная сбоку от топки, с ручкой.
	b.box("iron", Vector3(0.47, 0.59, 0.55), Vector3(0.24, 0.37, 0.025), Vector3(-5.0, 0.0, 0.0))
	b.tube("iron", [Vector3(0.42, 0.62, 0.56), Vector3(0.43, 0.62, 0.62),
		Vector3(0.51, 0.62, 0.62), Vector3(0.52, 0.62, 0.56)], 0.012, 5)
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
	# Кирпичное кольцо очага.
	for i in 10:
		var deg := 36.0 * float(i)
		var a := deg_to_rad(deg)
		b.box("brick" if i % 2 == 0 else "brick_light",
			Vector3(sin(a) * 0.46, 0.08, cos(a) * 0.46), Vector3(0.27, 0.16, 0.13),
			Vector3(0.0, deg, 0.0))
	b.cyl("soot", Vector3(0.0, 0.015, 0.0), 0.42, 0.42, 0.03, 10)
	# Дрова, угли, пламя.
	for yaw: float in [20.0, 80.0, 140.0]:
		b.cyl("dark", Vector3(0.0, 0.08, 0.0), 0.035, 0.035, 0.62, 6, Vector3(0.0, yaw, 90.0))
	for i in 6:
		var a := TAU * float(i) / 6.0
		b.ball("ember", Vector3(sin(a) * 0.17, 0.07, cos(a) * 0.17), Vector3(0.07, 0.04, 0.07), 6, 2)
		b.lathe("flame", Vector3(sin(a + 0.5) * 0.12, 0.08, cos(a + 0.5) * 0.12),
			[Vector2(0.045, 0.0), Vector2(0.065, 0.07), Vector2(0.0, 0.20 + 0.05 * float(i % 3))], 5)
	# Кованый треножник: ноги и кольцо под дном.
	for i in 3:
		var a := TAU * float(i) / 3.0 + PI / 3.0
		var dir := Vector3(sin(a), 0.0, cos(a))
		b.beam("iron", dir * 0.55 + Vector3(0.0, 0.02, 0.0), dir * 0.34 + Vector3(0.0, 0.50, 0.0), 0.045)
	b.lathe("iron", Vector3(0.0, 0.44, 0.0), [Vector2(0.31, 0.0), Vector2(0.36, 0.0),
		Vector2(0.36, 0.045), Vector2(0.31, 0.045)], 10, Vector3.ZERO, false, false)
	# Медный чан с ободами.
	b.lathe("copper", Vector3(0.0, 0.36, 0.0), [Vector2(0.18, 0.0), Vector2(0.34, 0.08),
		Vector2(0.41, 0.24), Vector2(0.39, 0.52), Vector2(0.43, 0.56), Vector2(0.37, 0.56),
		Vector2(0.36, 0.49)], 12, Vector3.ZERO, true, false)
	b.cyl("wort", Vector3(0.0, 0.84, 0.0), 0.362, 0.362, 0.02, 12)
	for spec: Vector2 in [Vector2(0.415, 0.58), Vector2(0.40, 0.79)]:
		b.lathe("brass", Vector3(0.0, spec.y, 0.0), [Vector2(spec.x - 0.015, 0.0),
			Vector2(spec.x + 0.008, 0.012), Vector2(spec.x - 0.015, 0.03)], 12, Vector3.ZERO, false, false)
	for side: float in [-1.0, 1.0]:
		b.tube("iron", [Vector3(side * 0.39, 0.84, -0.10), Vector3(side * 0.50, 0.82, -0.07),
			Vector3(side * 0.50, 0.82, 0.07), Vector3(side * 0.39, 0.84, 0.10)], 0.018, 5)
	# Отводная трубка с краном.
	b.tube("copper", [Vector3(0.0, 0.60, 0.39), Vector3(0.0, 0.60, 0.55),
		Vector3(0.0, 0.57, 0.60), Vector3(0.0, 0.49, 0.61)], 0.024, 6)
	b.cyl("brass", Vector3(0.0, 0.635, 0.52), 0.012, 0.012, 0.06, 5)
	b.box("dark", Vector3(0.0, 0.675, 0.52), Vector3(0.11, 0.025, 0.025))
	# Деревянная мешалка на стойке рядом.
	b.box("oak", Vector3(0.74, 0.03, 0.0), Vector3(0.22, 0.06, 0.22))
	b.beam("pine", Vector3(0.74, 0.18, 0.02), Vector3(0.66, 1.16, -0.02), 0.035)
	b.box("pine", Vector3(0.74, 0.19, 0.02), Vector3(0.13, 0.26, 0.03), Vector3(0.0, 0.0, 4.5))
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
		b.lathe("oak", axis + Vector3(0.0, 0.0, side * 0.45), [Vector2(0.345, -0.015),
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
	# Тиски спереди слева: губки, винт, вороток.
	b.box("iron", Vector3(-0.68, 0.965, 0.33), Vector3(0.24, 0.07, 0.14))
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

	# Фуражка: околыш, округлая тулья, козырёк и латунная кокарда.
	b.lathe("wool", Vector3(0.0, 1.675, -0.003), [
		Vector2(0.128, 0.0), Vector2(0.133, 0.018), Vector2(0.134, 0.040),
		Vector2(0.130, 0.055),
	], 24, Vector3.ZERO, false, false)
	b.lathe("felt", Vector3(0.0, 1.718, -0.006), [
		Vector2(0.128, 0.0), Vector2(0.145, 0.018), Vector2(0.152, 0.040),
		Vector2(0.142, 0.060), Vector2(0.100, 0.076), Vector2(0.0, 0.082),
	], 24, Vector3.ZERO, false, false)
	# Козырёк — только спереди: плоский эллипс, сдвинутый к носку фуражки.
	b.ball("leather", Vector3(0.0, 1.678, 0.172), Vector3(0.104, 0.013, 0.066), 20, 6)
	b.ball("brass", Vector3(0.0, 1.700, 0.134), Vector3(0.020, 0.020, 0.010), 14, 6, false)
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
	# Две рифлёные ручки.
	for x: float in [0.115, 0.27]:
		var at := Vector3(x, 0.17, 0.175)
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
	indicator.position = Vector3(0.34, 0.245, 0.174)
	root.add_child(indicator)
	return root


# ---------------------------------------------------------------------------
# 10. Кресло для веранды
# ---------------------------------------------------------------------------

static func build_chair() -> Node3D:
	var b := Builder.new()
	for side: float in [-1.0, 1.0]:
		var x := side * 0.31
		b.beam("oak", Vector3(x, 0.001, 0.29), Vector3(x, 0.66, 0.27), 0.065)
		b.beam("oak", Vector3(x, 0.008, -0.34), Vector3(x, 0.42, -0.24), 0.065)
		# Стойка спинки с наклоном назад.
		b.beam("oak", Vector3(x * 0.92, 0.40, -0.24), Vector3(x * 0.92, 1.12, -0.44), 0.065)
		b.box("pine", Vector3(side * 0.34, 0.675, 0.015), Vector3(0.11, 0.04, 0.66))
		b.ball("pine", Vector3(side * 0.34, 0.675, 0.345), Vector3(0.062, 0.028, 0.05), 8, 4)
		b.box("dark", Vector3(x, 0.20, -0.01), Vector3(0.035, 0.035, 0.58))
	b.box("dark", Vector3(0.0, 0.20, 0.0), Vector3(0.60, 0.035, 0.035))
	# Сиденье из досок и льняная подушка.
	for i in 5:
		b.box("pine", Vector3(0.0, 0.41, -0.24 + 0.135 * float(i)), Vector3(0.62, 0.035, 0.12))
	b.box("dark", Vector3(0.0, 0.375, 0.30), Vector3(0.60, 0.05, 0.035))
	b.box("linen", Vector3(0.0, 0.455, 0.02), Vector3(0.50, 0.055, 0.46))
	b.box("shirt", Vector3(0.0, 0.485, 0.02), Vector3(0.51, 0.008, 0.07))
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
			b.box("dark", Vector3(x, 1.20, z), Vector3(0.13, 2.20, 0.13))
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
	var gable: Array = [Vector2(-1.40, 2.30), Vector2(1.40, 2.30), Vector2(0.0, 2.82)]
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

## height — полная высота вместе с колпаком (не меньше 0.8 м); 148 треугольников.
static func build_chimney(height: float = 1.4) -> Node3D:
	var b := Builder.new()
	var total := maxf(height, 0.8)
	var neck := total - 0.42
	# Цоколь и ствол с парой выступающих кирпичей.
	b.box("brick_light", Vector3(0.0, 0.05, 0.0), Vector3(0.54, 0.10, 0.54))
	b.box("brick", Vector3(0.0, (0.10 + neck) * 0.5, 0.0), Vector3(0.42, neck - 0.10, 0.42))
	b.box("brick_light", Vector3(-0.08, lerpf(0.10, neck, 0.35), 0.212), Vector3(0.18, 0.075, 0.014))
	b.box("brick_light", Vector3(0.07, lerpf(0.10, neck, 0.70), 0.212), Vector3(0.18, 0.075, 0.014))
	# Ступенчатый карниз и закопчённое устье.
	b.box("brick_light", Vector3(0.0, neck + 0.035, 0.0), Vector3(0.50, 0.07, 0.50))
	b.box("brick", Vector3(0.0, neck + 0.10, 0.0), Vector3(0.58, 0.06, 0.58))
	b.box("soot", Vector3(0.0, neck + 0.14, 0.0), Vector3(0.26, 0.02, 0.26))
	# Дымник: четыре стойки и четырёхскатный колпак.
	for x: float in [-0.19, 0.19]:
		for z: float in [-0.19, 0.19]:
			b.box("iron", Vector3(x, neck + 0.205, z), Vector3(0.03, 0.15, 0.03))
	b.lathe("iron", Vector3(0.0, neck + 0.28, 0.0), [Vector2(0.42, 0.0), Vector2(0.42, 0.025),
		Vector2(0.0, 0.14)], 4, Vector3(0.0, 45.0, 0.0), true, false)
	return _finish(b, "Chimney")


# ---------------------------------------------------------------------------
# 13. Деревянный мостик через ручей
# ---------------------------------------------------------------------------

## Проход вдоль Z, настил на y = 0.22; 216–312 треугольников (при 5 м — 288).
static func build_wooden_bridge(length: float = 5.0, width: float = 2.4) -> Node3D:
	var b := Builder.new()
	# Два продольных бруса.
	for side: float in [-1.0, 1.0]:
		b.box("dark", Vector3(side * (width * 0.5 - 0.30), 0.08, 0.0), Vector3(0.18, 0.16, length))
	# Поперечные доски: зазор, лёгкий разнобой по длине, сдвигу и повороту.
	var count := clampi(roundi(length / 0.36), 8, 16)
	var pitch := length / float(count)
	for i in count:
		var z := -length * 0.5 + pitch * (float(i) + 0.5)
		b.box("pine" if i % 3 == 1 else "oak",
			Vector3(0.025 * sin(float(i) * 2.3), 0.19 + 0.004 * sin(float(i) * 4.1), z),
			Vector3(width - 0.05 - 0.04 * absf(sin(float(i) * 1.7)), 0.06, pitch - 0.025),
			Vector3(0.0, 0.8 * sin(float(i) * 3.1), 0.0))
	# Низкие перила на трёх стойках с каждой стороны.
	for side: float in [-1.0, 1.0]:
		var x := side * (width * 0.5 - 0.12)
		for z: float in [-length * 0.5 + 0.18, 0.0, length * 0.5 - 0.18]:
			b.box("dark", Vector3(x, 0.50, z), Vector3(0.11, 0.58, 0.11))
		b.box("pine", Vector3(x, 0.82, 0.0), Vector3(0.13, 0.07, length - 0.12))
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


## Пучок из 4 изогнутых травинок, ~0.3 м, 24 треугольника.
static func make_grass_tuft_mesh() -> ArrayMesh:
	var b := ColorBuilder.new()
	var root_color := Color(0.27, 0.40, 0.15)
	var mid_color := Color(0.45, 0.59, 0.21)
	var tip_color := Color(0.70, 0.74, 0.32)
	var heights: Array[float] = [0.32, 0.25, 0.29, 0.22]
	for i in 4:
		var a := TAU * float(i) / 4.0 + 0.35
		var out := Vector3(sin(a), 0.0, cos(a))
		var side := Vector3(out.z, 0.0, -out.x)
		var h := heights[i]
		var base := out * 0.025
		var mid := out * 0.06 + Vector3(0.0, h * 0.6, 0.0)
		var tip := out * 0.14 + Vector3(0.0, h, 0.0)
		var n := (Vector3.UP + out * 0.35).normalized()
		b.leaf(base - side * 0.022, base + side * 0.022, mid + side * 0.015, n,
			root_color, root_color, mid_color)
		b.leaf(base - side * 0.022, mid + side * 0.015, mid - side * 0.015, n,
			root_color, mid_color, mid_color)
		b.leaf(mid - side * 0.015, mid + side * 0.015, tip, n, mid_color, mid_color, tip_color)
	return _finish_colored(b)


## Полевая ромашка: стебель, два листка и головка, ~0.3 м, 38 треугольников.
static func make_flower_tuft_mesh() -> ArrayMesh:
	var b := ColorBuilder.new()
	var stem_low := Color(0.28, 0.41, 0.16)
	var stem_high := Color(0.47, 0.60, 0.23)
	var petal := Color(0.97, 0.94, 0.82)
	var petal_root := Color(0.93, 0.84, 0.60)
	var heart := Color(0.95, 0.68, 0.14)
	var head := Vector3(0.015, 0.28, 0.01)
	# Трёхгранный стебель.
	for i in 3:
		var a0 := TAU * float(i) / 3.0
		var a1 := TAU * float(i + 1) / 3.0
		var d0 := Vector3(sin(a0), 0.0, cos(a0))
		var d1 := Vector3(sin(a1), 0.0, cos(a1))
		var out := d0 + d1
		b.tri(d0 * 0.009, d1 * 0.009, head + d1 * 0.006, out, d0, d1, d1,
			stem_low, stem_low, stem_high)
		b.tri(d0 * 0.009, head + d1 * 0.006, head + d0 * 0.006, out, d0, d1, d0,
			stem_low, stem_high, stem_high)
	# Листки у основания.
	for dir: Vector3 in [Vector3(0.9, 0.0, 0.45), Vector3(-0.7, 0.0, -0.7)]:
		var out := dir.normalized()
		var side := Vector3(out.z, 0.0, -out.x) * 0.028
		var mid := out * 0.055 + Vector3(0.0, 0.07, 0.0)
		var tip := out * 0.12 + Vector3(0.0, 0.085, 0.0)
		b.leaf(Vector3.ZERO, mid + side, mid - side, Vector3.UP, stem_low, stem_high, stem_high)
		b.leaf(mid + side, tip, mid - side, Vector3.UP, stem_high, stem_high, stem_high)
	# Пять лепестков и жёлтая серединка.
	for i in 5:
		var a := TAU * float(i) / 5.0
		var out := Vector3(sin(a), 0.0, cos(a))
		var side := Vector3(out.z, 0.0, -out.x) * 0.027
		var mid := head + out * 0.045 + Vector3(0.0, 0.01, 0.0)
		var tip := head + out * 0.078 + Vector3(0.0, 0.004, 0.0)
		b.leaf(head, mid + side, mid - side, Vector3.UP, petal_root, petal, petal)
		b.leaf(mid + side, tip, mid - side, Vector3.UP, petal, petal, petal)
	var top := head + Vector3(0.0, 0.032, 0.0)
	for i in 4:
		var a0 := TAU * float(i) / 4.0
		var a1 := TAU * float(i + 1) / 4.0
		var d0 := Vector3(sin(a0), 0.0, cos(a0))
		var d1 := Vector3(sin(a1), 0.0, cos(a1))
		var p0 := head + d0 * 0.028 + Vector3(0.0, 0.009, 0.0)
		var p1 := head + d1 * 0.028 + Vector3(0.0, 0.009, 0.0)
		var n := (d0 + d1 + Vector3.UP * 1.5).normalized()
		b.tri(p0, p1, top, n, n, n, n, heart, heart, heart)
	return _finish_colored(b)


## Кустик из 4 деформированных икосаэдров, ~1.0 × 0.66 м, 80 треугольников.
static func make_bush_mesh() -> ArrayMesh:
	var b := ColorBuilder.new()
	var t := (1.0 + sqrt(5.0)) * 0.5
	var corners: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var faces: Array[int] = [
		0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11,
		1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9,
		4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	# Лопасть: центр (xyz) и радиус (w).
	var lobes: Array[Vector4] = [Vector4(0.0, 0.34, -0.03, 0.34), Vector4(0.27, 0.19, 0.08, 0.25),
		Vector4(-0.26, 0.21, 0.06, 0.27), Vector4(0.02, 0.17, 0.24, 0.22)]
	var low := Color(0.20, 0.33, 0.14)
	var high := Color(0.52, 0.64, 0.25)
	for l in lobes.size():
		var center := Vector3(lobes[l].x, lobes[l].y, lobes[l].z)
		var points: Array[Vector3] = []
		var normals: Array[Vector3] = []
		var tints: Array[Color] = []
		for i in corners.size():
			var dir := corners[i].normalized().rotated(Vector3.UP, 0.7 * float(l))
			var p := center + dir * lobes[l].w * (1.0 + 0.16 * sin(float(i * 7 + l * 3)))
			p.y = maxf(p.y, 0.0)
			points.append(p)
			normals.append((dir + Vector3.UP * 0.35).normalized())
			tints.append(low.lerp(high, clampf(p.y / 0.66 + 0.04 * float(l % 2), 0.0, 1.0)))
		for f in range(0, faces.size(), 3):
			var i := faces[f]
			var j := faces[f + 1]
			var k := faces[f + 2]
			var outward := (points[i] + points[j] + points[k]) / 3.0 - center
			b.tri(points[i], points[j], points[k], outward,
				normals[i], normals[j], normals[k], tints[i], tints[j], tints[k])
	return _finish_colored(b)


## Гранёный речной валун, ~0.83 × 0.35 м, 42 треугольника.
static func make_rock_mesh() -> ArrayMesh:
	var b := ColorBuilder.new()
	var segments := 7
	# Кольца снизу вверх: (радиус, высота).
	var profile: Array[Vector2] = [Vector2(0.28, 0.0), Vector2(0.36, 0.13), Vector2(0.23, 0.28)]
	var rings: Array = []
	for r in profile.size():
		var ring: Array[Vector3] = []
		for s in segments:
			var a := TAU * (float(s) + 0.3 * float(r)) / float(segments)
			var radius := profile[r].x * (1.0 + 0.16 * sin(float(s * 5 + r * 3)))
			var y := profile[r].y
			if r > 0:
				y += 0.035 * sin(float(s * 3 + r))
			ring.append(Vector3(sin(a) * radius * 1.1, y, cos(a) * radius * 0.88))
		rings.append(ring)
	var bottom := Vector3.ZERO
	var apex := Vector3(0.04, 0.35, -0.02)
	var middle := Vector3(0.0, 0.14, 0.0)
	var faces: Array = []
	for s in segments:
		var next := (s + 1) % segments
		faces.append([bottom, rings[0][s], rings[0][next]])
		for r in profile.size() - 1:
			faces.append([rings[r][s], rings[r][next], rings[r + 1][next]])
			faces.append([rings[r][s], rings[r + 1][next], rings[r + 1][s]])
		faces.append([rings[profile.size() - 1][s], rings[profile.size() - 1][next], apex])
	for f in faces.size():
		var p: Vector3 = faces[f][0]
		var q: Vector3 = faces[f][1]
		var w: Vector3 = faces[f][2]
		var outward := (p + q + w) / 3.0 - middle
		var n := (q - p).cross(w - p).normalized()
		if n.dot(outward) < 0.0:
			n = -n
		var shade := 0.93 + 0.07 * sin(float(f) * 2.3)
		var color := Color(0.56 * shade, 0.53 * shade, 0.47 * shade)
		b.tri(p, q, w, outward, n, n, n, color, color, color)
	return _finish_colored(b)


# ---------------------------------------------------------------------------
# Лесной сбор: ягодный кустик, грибы и пучок трав. Это не декорация леса, а
# объекты взаимодействия, поэтому каждый меш — один материал (1 draw call) и
# основание на y = 0: ForagePickup ставит узел строго на terrain_height.
# ---------------------------------------------------------------------------

## Гранёный «комок» (икосаэдр), вписанный в эллипсоид radii: листва куста,
## ягода, цветочная головка. low/high — цвет у основания и у макушки.
static func _add_ico_blob(b: ColorBuilder, center: Vector3, radii: Vector3,
		low: Color, high: Color, phase: float) -> void:
	var t := (1.0 + sqrt(5.0)) * 0.5
	var corners: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var faces: Array[int] = [
		0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11,
		1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9,
		4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	var points: Array[Vector3] = []
	var normals: Array[Vector3] = []
	var tints: Array[Color] = []
	var low_y := center.y - radii.y
	var span := maxf(radii.y * 2.0, 0.001)
	for i in corners.size():
		var dir := corners[i].normalized().rotated(Vector3.UP, phase)
		var p := center + Vector3(dir.x * radii.x, dir.y * radii.y, dir.z * radii.z)
		points.append(p)
		normals.append((Vector3(dir.x, dir.y * 0.8 + 0.35, dir.z)).normalized())
		tints.append(low.lerp(high, clampf((p.y - low_y) / span, 0.0, 1.0)))
	for f in range(0, faces.size(), 3):
		var i := faces[f]
		var j := faces[f + 1]
		var k := faces[f + 2]
		var outward := (points[i] + points[j] + points[k]) / 3.0 - center
		b.tri(points[i], points[j], points[k], outward,
			normals[i], normals[j], normals[k],
			tints[i], tints[j], tints[k])


## Гриб: суженная книзу ножка и коническая шляпка с тёмным исподом, чтобы
## снизу не просвечивало небо.
static func _add_mushroom(b: ColorBuilder, base: Vector3, stem_radius: float,
		stem_height: float, cap_radius: float, stem_low: Color, stem_high: Color,
		cap_edge: Color, cap_top: Color, phase: float) -> void:
	var sides := 5
	for s in sides:
		var a0 := TAU * float(s) / float(sides) + phase
		var a1 := TAU * float(s + 1) / float(sides) + phase
		var d0 := Vector3(sin(a0), 0.0, cos(a0))
		var d1 := Vector3(sin(a1), 0.0, cos(a1))
		var p0 := base + d0 * stem_radius * 0.78
		var p1 := base + d1 * stem_radius * 0.78
		var q0 := base + d0 * stem_radius + Vector3(0.0, stem_height, 0.0)
		var q1 := base + d1 * stem_radius + Vector3(0.0, stem_height, 0.0)
		var outward := (d0 + d1).normalized()
		b.tri(p0, p1, q1, outward, d0, d1, d1, stem_low, stem_low, stem_high)
		b.tri(p0, q1, q0, outward, d0, d1, d0, stem_low, stem_high, stem_high)

	var cap_base := base + Vector3(0.0, stem_height, 0.0)
	var apex := cap_base + Vector3(0.0, cap_radius * 0.85, 0.0)
	var under := cap_edge.darkened(0.35)
	for s in sides:
		var a0 := TAU * float(s) / float(sides) + phase
		var a1 := TAU * float(s + 1) / float(sides) + phase
		var d0 := Vector3(sin(a0), 0.0, cos(a0))
		var d1 := Vector3(sin(a1), 0.0, cos(a1))
		var p0 := cap_base + d0 * cap_radius
		var p1 := cap_base + d1 * cap_radius
		var n0 := (d0 + Vector3.UP * 0.9).normalized()
		var n1 := (d1 + Vector3.UP * 0.9).normalized()
		var outward := ((p0 + p1) * 0.5 - cap_base + Vector3.UP * cap_radius * 0.4).normalized()
		b.tri(p0, p1, apex, outward,
			n0, n1, Vector3.UP, cap_edge, cap_edge, cap_top)
		b.tri(cap_base, p1, p0, Vector3.DOWN,
			Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, under, under, under)


## Кустик лесных ягод: три зелёные лопасти и четыре красных шарика сверху.
## ~0.5 м, 140 треугольников; цвет в вершинах, 1 материал.
static func make_berry_bush_mesh() -> ArrayMesh:
	var b := ColorBuilder.new()
	var low := Color(0.14, 0.26, 0.11)
	var high := Color(0.34, 0.49, 0.20)
	_add_ico_blob(b, Vector3(0.0, 0.24, 0.0), Vector3(0.26, 0.22, 0.24), low, high, 0.3)
	_add_ico_blob(b, Vector3(0.20, 0.17, 0.06), Vector3(0.18, 0.16, 0.17), low, high, 1.1)
	_add_ico_blob(b, Vector3(-0.18, 0.16, -0.05), Vector3(0.17, 0.15, 0.18), low, high, 2.0)
	var berry_dark := Color(0.52, 0.06, 0.10)
	var berry := Color(0.80, 0.13, 0.18)
	for i in 4:
		var a := TAU * float(i) / 4.0 + 0.4
		var p := Vector3(sin(a) * 0.23, 0.36 + 0.02 * float(i % 2), cos(a) * 0.21)
		_add_ico_blob(b, p, Vector3.ONE * 0.05, berry_dark, berry, 0.7 * float(i))
	return _finish_colored(b)


## Россыпь из трёх грибов: бежевые ножки и коричнево-красные шляпки.
## ~0.35 м, 75 треугольников; цвет в вершинах, 1 материал.
static func make_mushroom_clump_mesh() -> ArrayMesh:
	var b := ColorBuilder.new()
	var stem_low := Color(0.66, 0.57, 0.42)
	var stem_high := Color(0.90, 0.83, 0.66)
	var brown_edge := Color(0.45, 0.22, 0.10)
	var brown_top := Color(0.72, 0.38, 0.17)
	var red_edge := Color(0.52, 0.12, 0.10)
	var red_top := Color(0.72, 0.22, 0.16)
	_add_mushroom(b, Vector3(0.0, 0.0, 0.0), 0.055, 0.20, 0.16,
		stem_low, stem_high, brown_edge, brown_top, 0.0)
	_add_mushroom(b, Vector3(0.17, 0.0, 0.07), 0.042, 0.14, 0.12,
		stem_low, stem_high, red_edge, red_top, 0.9)
	_add_mushroom(b, Vector3(-0.13, 0.0, -0.06), 0.038, 0.11, 0.10,
		stem_low, stem_high, brown_edge, brown_top, 1.8)
	return _finish_colored(b)


## Пучок диких трав: семь изумрудных травинок и три цветочные головки
## (две фиолетовые, одна жёлтая). ~0.55 м, 102 треугольника, 1 материал.
static func make_herb_clump_mesh() -> ArrayMesh:
	var b := ColorBuilder.new()
	var root := Color(0.08, 0.28, 0.14)
	var mid := Color(0.15, 0.52, 0.29)
	var tip := Color(0.32, 0.72, 0.38)
	var blades := 7
	for i in blades:
		var a := TAU * float(i) / float(blades) + 0.2
		var out := Vector3(sin(a), 0.0, cos(a))
		var side := Vector3(out.z, 0.0, -out.x)
		var h := 0.40 + 0.12 * sin(float(i) * 2.1)
		var base := out * 0.03
		var middle := out * 0.10 + Vector3(0.0, h * 0.55, 0.0) + side * (0.02 * sin(float(i)))
		var end := out * 0.18 + Vector3(0.0, h, 0.0)
		var n := (Vector3.UP + out * 0.4).normalized()
		b.leaf(base - side * 0.012, base + side * 0.012, middle + side * 0.010, n,
			root, root, mid)
		b.leaf(base - side * 0.012, middle + side * 0.010, middle - side * 0.010, n,
			root, mid, mid)
		b.leaf(middle - side * 0.010, middle + side * 0.010, end, n,
			mid, mid, tip)
	var purple_dark := Color(0.30, 0.12, 0.42)
	var purple := Color(0.58, 0.30, 0.72)
	var yellow_dark := Color(0.66, 0.54, 0.10)
	var yellow := Color(0.94, 0.84, 0.28)
	for i in 3:
		var a := TAU * float(i) / 3.0 + 0.9
		var p := Vector3(sin(a) * 0.14, 0.46 + 0.03 * float(i), cos(a) * 0.13)
		if i == 2:
			_add_ico_blob(b, p, Vector3.ONE * 0.035, yellow_dark, yellow, 0.4)
		else:
			_add_ico_blob(b, p, Vector3.ONE * 0.035, purple_dark, purple, 0.4 + float(i))
	return _finish_colored(b)


# ---------------------------------------------------------------------------
# Деревья и горы: гранёный low-poly с цветом в вершинах, 1 поверхность.
# ---------------------------------------------------------------------------

## Гранёный треугольник: нормаль грани развёрнута в сторону outward.
static func _flat_tri(builder: ColorBuilder, a: Vector3, b: Vector3, c: Vector3,
		outward: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.dot(outward) < 0.0:
		n = -n
	builder.tri(a, b, c, outward, n, n, n, ca, cb, cc)


## Кольцо вершин в плоскости XZ.
static func _ring(center: Vector3, radius: float, segments: int, yaw := 0.0) -> Array[Vector3]:
	var ring: Array[Vector3] = []
	for s in segments:
		var a := yaw + TAU * float(s) / float(segments)
		ring.append(center + Vector3(sin(a), 0.0, cos(a)) * radius)
	return ring


## Горная ель из 5 асимметричных ярусов, ~7.6 м, 300 треугольников.
static func make_pine_tree_mesh() -> ArrayMesh:
	var b := ColorBuilder.new()
	# Ствол: комель с расширением и сбег кверху.
	var bark_dark := Color(0.32, 0.20, 0.12)
	var bark_warm := Color(0.50, 0.32, 0.18)
	var trunk: Array[Vector2] = [Vector2(0.34, 0.0), Vector2(0.23, 0.45),
		Vector2(0.16, 3.2), Vector2(0.05, 6.3)]
	for i in trunk.size() - 1:
		var low := _ring(Vector3(0.0, trunk[i].y, 0.0), trunk[i].x, 6)
		var high := _ring(Vector3(0.0, trunk[i + 1].y, 0.0), trunk[i + 1].x, 6)
		for s in 6:
			var t := (s + 1) % 6
			var color := bark_warm if s % 2 == 0 else bark_dark
			var out := low[s] + low[t] - Vector3(0.0, 2.0 * trunk[i].y, 0.0)
			_flat_tri(b, low[s], low[t], high[t], out, color, color, color)
			_flat_tri(b, low[s], high[t], high[s], out, color, color, color)
	# Ярусы: [низ, радиус, вершина, число зубцов * 2].
	var tiers: Array[Vector4] = [Vector4(1.30, 2.25, 3.50, 16), Vector4(2.45, 1.92, 4.55, 14),
		Vector4(3.60, 1.58, 5.55, 14), Vector4(4.70, 1.22, 6.55, 12), Vector4(5.70, 0.88, 7.60, 10)]
	var deep := Color(0.10, 0.23, 0.16)
	var light := Color(0.34, 0.50, 0.24)
	for k in tiers.size():
		var spec := tiers[k]
		var count := int(spec.w)
		var height := spec.z - spec.x
		var center := Vector3(0.10 * sin(float(k) * 2.4), spec.x, 0.10 * cos(float(k) * 1.9))
		if k == tiers.size() - 1:
			center = Vector3(0.0, spec.x, 0.0)
		var tone := deep.lerp(light, float(k) / float(tiers.size() - 1))
		var apex := Vector3(center.x * 0.4, spec.z, center.z * 0.4)
		var heart := center + Vector3(0.0, height * 0.24, 0.0)
		var rim: Array[Vector3] = []
		var mid: Array[Vector3] = []
		for s in count:
			var a := 0.73 * float(k) + TAU * float(s) / float(count)
			var dir := Vector3(sin(a), 0.0, cos(a))
			var tip := s % 2 == 0
			# Чётные вершины — свисающие лапы, нечётные — выемки между ними.
			var reach := (1.0 if tip else 0.70) * (1.0 + 0.13 * sin(float(s * 5 + k * 3))
				+ 0.08 * sin(a + float(k) * 2.1))
			var droop := (-0.16 if tip else 0.10) + 0.09 * sin(float(s * 3 + k * 7))
			rim.append(center + dir * spec.y * reach + Vector3(0.0, droop, 0.0))
			mid.append(center + dir * spec.y * 0.48
				+ Vector3(0.0, height * (0.43 + 0.05 * sin(float(s * 7 + k))), 0.0))
		for s in count:
			var t := (s + 1) % count
			var shade := 0.93 + 0.09 * sin(float(s * 4 + k))
			var inner := tone * shade
			var top := tone.lightened(0.07) * shade
			var edge_s := tone.lightened(0.16 if s % 2 == 0 else 0.02)
			var edge_t := tone.lightened(0.16 if t % 2 == 0 else 0.02)
			var under := tone.darkened(0.38)
			inner.a = 1.0
			top.a = 1.0
			_flat_tri(b, apex, mid[s], mid[t], Vector3.UP, top, inner, inner)
			_flat_tri(b, mid[s], rim[s], rim[t], Vector3.UP, inner, edge_s, edge_t)
			_flat_tri(b, mid[s], rim[t], mid[t], Vector3.UP, inner, edge_t, inner)
			_flat_tri(b, heart, rim[t], rim[s], Vector3.DOWN, under, under, under)
	return _finish_colored(b)


## Берёза с отметинами на коре и кроной из 6 лопастей, ~6.7 м, 336 треугольников.
static func make_birch_tree_mesh() -> ArrayMesh:
	var b := ColorBuilder.new()
	var white := Color(0.90, 0.87, 0.78)
	var cream := Color(0.79, 0.76, 0.68)
	var mark := Color(0.23, 0.20, 0.18)
	# Уровни ствола; узкие пояски — тёмные отметины.
	var levels: Array[float] = [0.0, 0.38, 0.98, 1.10, 1.92, 2.01, 2.78, 2.92, 3.75, 4.75]
	var rings: Array = []
	for i in levels.size():
		var y := levels[i]
		var ring := _ring(Vector3(0.11 * sin(y * 0.8), y, 0.0),
			lerpf(0.19, 0.07, y / 4.75) + (0.05 if i == 0 else 0.0), 6)
		# Косой срез колец, чтобы пояски не выглядели одинаковыми.
		if i > 0 and i < levels.size() - 1:
			for s in 6:
				ring[s].y += 0.035 * sin(float(s * 2 + i * 3))
		rings.append(ring)
	for i in levels.size() - 1:
		var band := i == 2 or i == 4 or i == 6
		for s in 6:
			var t := (s + 1) % 6
			var color := white if (s + i) % 3 != 0 else cream
			if i == 0:
				color = mark.lerp(cream, 0.2 if s % 2 == 0 else 0.5)
			elif band and (s + i) % 6 < 3:
				color = mark
			var p: Vector3 = rings[i][s]
			var q: Vector3 = rings[i][t]
			var u: Vector3 = rings[i + 1][t]
			var v: Vector3 = rings[i + 1][s]
			var out := (p + q) * 0.5 - Vector3(0.11 * sin(levels[i] * 0.8), levels[i], 0.0)
			_flat_tri(b, p, q, u, out, color, color, color)
			_flat_tri(b, p, u, v, out, color, color, color)
	# Развилка: две ветви, уходящие в крону.
	for branch: Array in [[Vector3(0.07, 3.15, 0.0), Vector3(1.00, 4.55, 0.25)],
			[Vector3(0.02, 3.55, 0.0), Vector3(-0.90, 4.80, -0.20)]]:
		var from: Vector3 = branch[0]
		var to: Vector3 = branch[1]
		var low := _ring(from, 0.085, 3, 0.4)
		var high := _ring(to, 0.035, 3, 0.4)
		for s in 3:
			var t := (s + 1) % 3
			var out := (low[s] + low[t]) * 0.5 - from
			_flat_tri(b, low[s], low[t], high[t], out, cream, cream, cream)
			_flat_tri(b, low[s], high[t], high[s], out, cream, cream, cream)
	# Крона: [центр, радиусы, цвет].
	var lobes: Array = [
		[Vector3(0.00, 4.85, 0.05), Vector3(1.25, 1.05, 1.20), Color(0.54, 0.57, 0.20)],
		[Vector3(1.05, 4.55, 0.30), Vector3(0.95, 0.80, 0.90), Color(0.66, 0.59, 0.19)],
		[Vector3(-1.00, 4.80, -0.20), Vector3(1.00, 0.85, 0.95), Color(0.48, 0.53, 0.20)],
		[Vector3(0.20, 4.30, -0.85), Vector3(0.90, 0.72, 0.85), Color(0.43, 0.48, 0.18)],
		[Vector3(-0.25, 4.15, 0.80), Vector3(0.82, 0.68, 0.78), Color(0.62, 0.55, 0.18)],
		[Vector3(0.18, 5.82, -0.05), Vector3(0.90, 0.85, 0.88), Color(0.75, 0.65, 0.23)]]
	# Широты колец лопасти, снизу вверх.
	var latitudes: Array[float] = [-0.90, -0.05, 0.82]
	for l in lobes.size():
		var center: Vector3 = lobes[l][0]
		var size: Vector3 = lobes[l][1]
		var tone: Color = lobes[l][2]
		var points: Array[Vector3] = [center + Vector3(0.0, -size.y, 0.0)]
		for r in latitudes.size():
			for s in 6:
				var a := TAU * (float(s) + 0.5 * float(r % 2)) / 6.0 + 0.9 * float(l)
				var lat := latitudes[r] + 0.16 * sin(float(s * 5 + r * 2 + l))
				var bump := 1.0 + 0.19 * sin(float(s * 7 + r * 11 + l * 3))
				points.append(center + Vector3(sin(a) * cos(lat), sin(lat),
					cos(a) * cos(lat)) * size * bump)
		points.append(center + Vector3(0.07 * sin(float(l)), size.y, 0.05))
		var faces: Array = []
		for s in 6:
			var t := (s + 1) % 6
			faces.append([0, 1 + s, 1 + t])
			for r in latitudes.size() - 1:
				var low := 1 + r * 6
				var high := low + 6
				# Шахматные кольца: диагонали зависят от чётности.
				if r % 2 == 0:
					faces.append([low + s, low + t, high + s])
					faces.append([low + t, high + t, high + s])
				else:
					faces.append([low + s, high + t, high + s])
					faces.append([low + s, low + t, high + t])
			faces.append([13 + s, 13 + t, 19])
		for face: Array in faces:
			var p: Array[Vector3] = [points[face[0]], points[face[1]], points[face[2]]]
			var outward := (p[0] + p[1] + p[2]) / 3.0 - center
			var flat := (p[1] - p[0]).cross(p[2] - p[0]).normalized()
			if flat.dot(outward) < 0.0:
				flat = -flat
			var normals: Array[Vector3] = []
			var tints: Array[Color] = []
			for point in p:
				var local := (point - center) / size
				# Смесь гладкой и гранёной нормали даёт мягкую «пушистую» крону.
				normals.append((local.normalized() + flat + Vector3.UP * 0.35).normalized())
				var color := tone.darkened(0.28).lerp(tone.lightened(0.16),
					clampf(local.y * 0.5 + 0.5, 0.0, 1.0))
				tints.append(color)
			b.tri(p[0], p[1], p[2], outward, normals[0], normals[1], normals[2],
				tints[0], tints[1], tints[2])
	return _finish_colored(b)


## Псевдослучайное число 0..1, одинаковое при каждом запуске.
static func _hash01(i: int, j: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(j) * 78.233) * 43758.5453, 1.0)


## Гребень 0..1 с острым изломом: count гребней на полный круг (стык без шва).
static func _ridge(a: float, count: int, phase: float, power: float) -> float:
	return pow(1.0 - absf(sin(a * float(count) * 0.5 + phase)), power)


## Цвет грани: узкая хвойная кромка -> три тона сланца -> молочный снег.
## side — разворот грани вдоль хребта (-1..1), height и snow_line — в метрах.
static func _mountain_color(height: float, side: float, snow_line: float, noise: float) -> Color:
	if height > snow_line:
		if side < -0.25:
			return Color(0.76, 0.81, 0.89)
		return Color(0.95, 0.96, 0.97) if noise > 0.3 else Color(0.87, 0.90, 0.94)
	if height < 8.5 + 1.5 * (noise - 0.5):
		return Color(0.20, 0.29, 0.21) if noise < 0.6 else Color(0.34, 0.32, 0.27)
	var tone := side + 0.7 * (noise - 0.5)
	if tone < -0.18:
		return Color(0.29, 0.32, 0.37)
	if tone > 0.22:
		return Color(0.60, 0.61, 0.63)
	return Color(0.43, 0.45, 0.49)


## Замкнутый скалистый хребет со снежными пиками вокруг начала координат,
## 2160 треугольников. radius — расстояние до гребня; подножие на y = -3,
## гребень от ~25 м, пики до ~62 м (высоты масштабируются вместе с radius).
## recesses: [{angle, half_angle, push}] — локально отодвинуть склон от порталов.
static func make_mountain_ring_mesh(radius: float = 115.0, recesses: Array = []) -> ArrayMesh:
	var b := ColorBuilder.new()
	var segments := 120
	var scale := radius / 115.0
	var step := TAU / float(segments)
	# Ряды от долины наружу: (смещение от гребня в долях radius, доля высоты гребня).
	var rows: Array[Vector2] = [Vector2(-0.200, 0.0), Vector2(-0.166, 0.12),
		Vector2(-0.132, 0.20), Vector2(-0.102, 0.37), Vector2(-0.070, 0.46),
		Vector2(-0.042, 0.70), Vector2(-0.018, 0.77), Vector2(0.006, 1.0),
		Vector2(0.062, 0.56), Vector2(0.130, 0.0)]
	var summit_row := 7
	# Главные пики: (номер сегмента, высота над хребтом, полуширина в сегментах).
	var peaks: Array[Vector3] = [Vector3(7, 25.0, 9.0), Vector3(14, 13.0, 6.0),
		Vector3(27, 17.0, 7.0), Vector3(43, 29.0, 11.0), Vector3(50, 16.0, 6.0),
		Vector3(61, 21.0, 8.0), Vector3(76, 27.0, 10.0), Vector3(89, 14.0, 6.0),
		Vector3(99, 30.0, 10.0), Vector3(111, 18.0, 7.0)]
	var grid: Array = []
	var crests := PackedFloat32Array()
	for i in segments:
		var a := step * float(i)
		var crest := 24.0 + 2.5 * sin(3.0 * a + 1.3) + 7.0 * _ridge(a, 13, 0.4, 1.5) \
			+ 4.5 * _ridge(a, 29, 1.7, 1.2) + 4.0 * (_hash01(i, 41) - 0.5)
		var summit := 0.0
		for peak in peaks:
			var distance := absf(angle_difference(a, step * peak.x))
			var near := maxf(0.0, 1.0 - distance / (step * peak.z))
			summit = maxf(summit, peak.y * pow(near, 1.5))
		crest = (crest + summit) * scale
		crests.append(crest)
		var column: Array[Vector3] = []
		for r in rows.size():
			var offset := rows[r].x * radius
			var angle := a
			var y := -3.0
			if r > 0 and r < rows.size() - 1:
				# Косые контрфорсы и кулуары: выступ к долине и по высоте.
				var spur := _ridge(a, 17, float(r) * 0.33, 1.3)
				y = crest * rows[r].y
				if r != summit_row:
					angle += step * 0.7 * (_hash01(i, r + 5) - 0.5)
					offset += radius * (0.009 * (_hash01(i, r) - 0.5) - 0.020 * spur)
					y *= 0.86 + 0.34 * spur + 0.16 * (_hash01(i, r + 11) - 0.5)
			column.append(Vector3(sin(angle) * (radius + offset), y,
				cos(angle) * (radius + offset)))
		grid.append(column)
	# Локальные выемки у порталов: нижние и средние ряды отодвигаются по
	# радиусу, чтобы склон не влезал в тоннель; гребень и высоты не трогаем.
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
			for r in range(1, rows.size() - 1):
				var v: Vector3 = grid[i][r]
				grid[i][r] = v + dir * push
	for i in segments:
		var next := (i + 1) % segments
		var a := step * (float(i) + 0.5)
		var radial := Vector3(sin(a), 0.0, cos(a))
		var tangent := Vector3(cos(a), 0.0, -sin(a))
		var crest := (crests[i] + crests[next]) * 0.5
		for r in rows.size() - 1:
			var p: Vector3 = grid[i][r]
			var q: Vector3 = grid[next][r]
			var u: Vector3 = grid[next][r + 1]
			var v: Vector3 = grid[i][r + 1]
			var faces: Array = [[p, q, u], [p, u, v]] if (i + r) % 2 == 0 else [[p, q, v], [q, u, v]]
			var outward := Vector3.UP + radial * (-0.8 if r < summit_row else 0.8)
			for f in 2:
				var face: Array = faces[f]
				var p0: Vector3 = face[0]
				var p1: Vector3 = face[1]
				var p2: Vector3 = face[2]
				var n := (p1 - p0).cross(p2 - p0).normalized()
				if n.dot(outward) < 0.0:
					n = -n
				var height := (p0.y + p1.y + p2.y) / 3.0
				var noise := _hash01(i * 2 + f, r + 23)
				# Снег: выше рваной границы, на высоких пиках спускается по склону.
				var snow_line := clampf(crest * 0.64, 23.0 * scale, 33.0 * scale) \
					+ 7.0 * scale * (_hash01(i * 2 + f, r + 57) - 0.5)
				var color := _mountain_color(height / scale, n.dot(tangent),
					snow_line / scale, noise) * (0.95 + 0.08 * noise)
				color.a = 1.0
				_flat_tri(b, p0, p1, p2, outward, color, color, color)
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


## Колодец ~1.9 × 2.35 × 1.4 м: каменный сруб, двускатный козырёк, ворот и ведро.
## Тот же силуэт, но с гладкой сегментацией: кольцо сруба — 32 сегмента, стойки и
## ворот — тела вращения, кровля — черепица, ведро — 24 сегмента с трубой-дужкой.
static func build_well() -> Node3D:
	var b := Builder.new()
	var seg := 32
	var turn := Vector3(0.0, 180.0 / float(seg), 0.0)
	# Кладка: полое кольцо сруба с лёгким пузом, фасками и скруглённой кромкой.
	b.lathe("steel", Vector3.ZERO, [
		Vector2(0.615, 0.0), Vector2(0.635, 0.055), Vector2(0.625, 0.200),
		Vector2(0.605, 0.500), Vector2(0.585, 0.635), Vector2(0.565, 0.660),
		Vector2(0.475, 0.660), Vector2(0.448, 0.648), Vector2(0.440, 0.600),
		Vector2(0.440, 0.300),
	], seg, turn, false, false)
	# Светлый валик-венец сверху сруба (округлый профиль).
	b.lathe("linen", Vector3.ZERO, [
		Vector2(0.648, 0.635), Vector2(0.660, 0.660), Vector2(0.655, 0.730),
		Vector2(0.635, 0.775), Vector2(0.600, 0.785), Vector2(0.480, 0.785),
		Vector2(0.440, 0.778), Vector2(0.422, 0.755), Vector2(0.425, 0.705),
		Vector2(0.432, 0.660),
	], seg, turn, false, false)
	# Тёмная вода: несколько концентрических колец для плотной сетки.
	b.lathe("blue", Vector3(0.0, 0.40, 0.0), [
		Vector2(0.452, 0.0), Vector2(0.34, 0.0), Vector2(0.22, 0.0),
		Vector2(0.11, 0.0), Vector2(0.0, 0.001),
	], seg, turn, false, false)

	# Стойки — круглые точеные столбы с утолщением у основания и под кровлей.
	for x: float in [-0.70, 0.70]:
		b.lathe("dark", Vector3(x, 0.0, 0.0), [
			Vector2(0.078, 0.0), Vector2(0.072, 0.075), Vector2(0.058, 0.140),
			Vector2(0.055, 0.600), Vector2(0.060, 1.200), Vector2(0.055, 1.800),
			Vector2(0.062, 2.100), Vector2(0.074, 2.190), Vector2(0.068, 2.280),
			Vector2(0.0, 2.290),
		], 16, Vector3.ZERO, true, false)
	# Верхняя круглая связь между стойками.
	b.cyl("oak", Vector3(0.0, 1.86, 0.0), 0.050, 0.050, 1.52, 16, Vector3(0.0, 0.0, 90.0))
	for x: float in [-0.76, 0.76]:
		b.ball("oak", Vector3(x, 1.86, 0.0), Vector3(0.058, 0.058, 0.058), 12, 6)

	# Двускатная крыша: плиты, ряд черепицы поверх и светлые причелины.
	var pitch := 34.0
	var cols := 9
	var rows := 3
	var tile_w := 1.78 / float(cols)
	for side: float in [-1.0, 1.0]:
		var tilt := side * pitch
		var tilt_basis := Basis.from_euler(Vector3(deg_to_rad(tilt), 0.0, 0.0))
		var slab_center := Vector3(0.0, 2.08, side * 0.36)
		b.box("red", slab_center, Vector3(1.82, 0.07, 0.90), Vector3(tilt, 0.0, 0.0))
		for row in rows:
			var lz := -0.28 + float(row) * 0.28
			for col in cols:
				var lx := -0.89 + (float(col) + 0.5) * tile_w
				var tile_center: Vector3 = slab_center + tilt_basis * Vector3(lx, 0.043, lz)
				b.box("red", tile_center, Vector3(tile_w - 0.008, 0.016, 0.265),
					Vector3(tilt, 0.0, 0.0))
		b.box("birch", Vector3(0.0, 1.83, side * 0.73), Vector3(1.86, 0.08, 0.05),
			Vector3(tilt, 0.0, 0.0))
	# Круглый конёк-бревно с шарами на концах.
	b.cyl("dark", Vector3(0.0, 2.34, 0.0), 0.060, 0.060, 1.90, 16, Vector3(0.0, 0.0, 90.0))
	for x: float in [-0.96, 0.96]:
		b.ball("dark", Vector3(x, 2.34, 0.0), Vector3(0.064, 0.064, 0.064), 12, 6)

	# Ворот: точёное бревно с железными обручами и намоткой верёвки.
	b.lathe("pine", Vector3(0.0, 1.38, 0.0), [
		Vector2(0.075, -0.65), Vector2(0.090, -0.60), Vector2(0.086, -0.56),
		Vector2(0.086, 0.56), Vector2(0.090, 0.60), Vector2(0.075, 0.65),
	], 20, Vector3(0.0, 0.0, 90.0), true, true)
	for x: float in [-0.56, 0.56]:
		b.cyl("iron", Vector3(x, 1.38, 0.0), 0.094, 0.094, 0.045, 20, Vector3(0.0, 0.0, 90.0))
	for i in 5:
		b.cyl("linen", Vector3(-0.070 + float(i) * 0.026, 1.38, 0.0),
			0.0915, 0.0915, 0.016, 20, Vector3(0.0, 0.0, 90.0))
	# Кованая ручка: ось, рычаг, круглая рукоять.
	b.cyl("iron", Vector3(0.78, 1.38, 0.0), 0.022, 0.022, 0.28, 14, Vector3(0.0, 0.0, 90.0))
	b.cyl("iron", Vector3(0.88, 1.27, 0.0), 0.020, 0.020, 0.26, 14, Vector3.ZERO)
	b.ball("iron", Vector3(0.88, 1.14, 0.0), Vector3(0.034, 0.034, 0.034), 12, 6)
	b.cyl("oak", Vector3(0.95, 1.16, 0.0), 0.028, 0.028, 0.16, 14, Vector3(0.0, 0.0, 90.0))

	# Верёвка-трос от ворота к ведру и узел.
	b.tube("linen", [
		Vector3(0.0, 1.38, 0.086), Vector3(0.0, 1.31, 0.083),
		Vector3(0.0, 1.23, 0.081), Vector3(0.0, 1.15, 0.080),
	], 0.010, 8)
	b.ball("linen", Vector3(0.0, 1.145, 0.080), Vector3(0.020, 0.020, 0.020), 10, 5)

	# Ведёрко: 24 сегмента, скруглённое дно и венец, железный обруч и дужка-труба.
	var bucket := Vector3(0.0, 0.84, 0.08)
	b.lathe("oak", bucket, [
		Vector2(0.090, 0.0), Vector2(0.105, 0.012), Vector2(0.118, 0.085),
		Vector2(0.130, 0.185), Vector2(0.133, 0.200), Vector2(0.122, 0.200),
		Vector2(0.113, 0.190), Vector2(0.097, 0.060), Vector2(0.084, 0.042),
		Vector2(0.0, 0.042),
	], 24, Vector3.ZERO, true, false)
	b.lathe("iron", bucket + Vector3(0.0, 0.05, 0.0), [
		Vector2(0.118, 0.0), Vector2(0.128, 0.010), Vector2(0.128, 0.035),
		Vector2(0.119, 0.048),
	], 24, Vector3.ZERO, false, false)
	var handle_points: Array[Vector3] = []
	var arc: Array[Vector3] = [
		Vector3(-0.131, 0.186, 0.0), Vector3(-0.122, 0.228, 0.0),
		Vector3(-0.098, 0.270, 0.0), Vector3(-0.060, 0.300, 0.0),
		Vector3(0.0, 0.312, 0.0), Vector3(0.060, 0.300, 0.0),
		Vector3(0.098, 0.270, 0.0), Vector3(0.122, 0.228, 0.0),
		Vector3(0.131, 0.186, 0.0),
	]
	for p in arc:
		handle_points.append(bucket + p)
	b.tube("iron", handle_points, 0.0095, 8)

	var root := Node3D.new()
	root.name = "Well"
	var instance := MeshInstance3D.new()
	instance.name = "WellMesh"
	instance.mesh = _merge_colored(b)
	root.add_child(instance)
	return root
