extends RefCounted
class_name Phase2Props
## Low-poly пропы фазы 2. Персонажи: ступни на y = 0, лицом к +Z.
## Колесо: центр в (0, 0, 0), лежит в плоскости XY, ось вращения — Z.

const SKIN := Color(0.91, 0.72, 0.58)
const EYE := Color(0.16, 0.11, 0.09)

static var _material: StandardMaterial3D


static func build_baba_nina() -> Node3D:
	var st := _begin()
	var skirt := Color(0.45, 0.19, 0.22)
	var blouse := Color(0.33, 0.40, 0.52)
	var apron := Color(0.91, 0.85, 0.70)
	var shawl := Color(0.68, 0.33, 0.20)
	var kerchief := Color(0.80, 0.42, 0.24)
	var boot := Color(0.24, 0.16, 0.11)

	for side in [-1.0, 1.0]:
		_box(st, Vector3(side * 0.11, 0.06, 0.08), Vector3(0.13, 0.12, 0.25), boot)

	_prism(st, Vector3(0, 0.08, 0), Vector3(0, 0.92, 0), Vector2(0.33, 0.29), Vector2(0.19, 0.15), 10, skirt)
	# Фартук повторяет наклон юбки.
	_hexa(st, [
		Vector3(-0.17, 0.27, 0.28), Vector3(0.17, 0.27, 0.28), Vector3(0.17, 0.27, 0.30), Vector3(-0.17, 0.27, 0.30),
		Vector3(-0.12, 0.93, 0.15), Vector3(0.12, 0.93, 0.15), Vector3(0.12, 0.93, 0.17), Vector3(-0.12, 0.93, 0.17),
	], apron)
	# Лиф кверху сужается (0.19 -> 0.17), чтобы плечи и грудь гарантированно
	# уходили внутрь платка.
	_prism(st, Vector3(0, 0.90, 0), Vector3(0, 1.30, 0), Vector2(0.19, 0.15), Vector2(0.17, 0.13), 8, blouse)
	# Платок на плечах. Раньше это был один узкий конус (0.30 -> 0.09 на высоте
	# 1.10..1.37): выше уровня груди его радиус падал до 0.144 против 0.21
	# у лифа, и конус резал блузу на груди и плечах. Теперь платок облегает лиф
	# снаружи (зазор 2-3 см по всему сечению) и выше верха лифа собирается
	# в воротник вокруг шеи — поверхности нигде не пересекаются.
	_prism(st, Vector3(0, 1.10, 0.005), Vector3(0, 1.31, 0.005), Vector2(0.215, 0.17), Vector2(0.19, 0.155), 8, shawl, true, false)
	# Воротник: опорные кольца на стыке совпадают вершина к вершине, а торцов на
	# стыке нет — копланарных дисков не появилось. Верхний торец (0.092/0.09)
	# шире головы на этой высоте, поэтому шея и затылок закрыты, а подбородок
	# выходит из воротника.
	_prism(st, Vector3(0, 1.31, 0.005), Vector3(0, 1.35, 0.005), Vector2(0.19, 0.155), Vector2(0.092, 0.09), 8, shawl, false, true)

	for side in [-1.0, 1.0]:
		_prism(st, Vector3(side * 0.23, 1.24, 0), Vector3(side * 0.29, 0.82, 0.07), Vector2(0.075, 0.075), Vector2(0.052, 0.052), 6, blouse)
		_box(st, Vector3(side * 0.295, 0.78, 0.075), Vector3(0.07, 0.09, 0.07), SKIN)

	_ellipsoid(st, Vector3(0, 1.45, 0.005), Vector3(0.12, 0.135, 0.12), 8, 4, SKIN)
	_ellipsoid(st, Vector3(0, 1.48, -0.035), Vector3(0.145, 0.14, 0.13), 8, 4, kerchief)
	# Узел платка под подбородком: сидит на воротнике и выступает вперёд на
	# ~2 см, но не задевает голову (низ головы на этой высоте ~0.06 по Z).
	_box(st, Vector3(0, 1.30, 0.155), Vector3(0.10, 0.06, 0.06), kerchief)
	# Хвост платка за спиной: свисает с затылка снаружи плечевой части, поэтому
	# воротник и спинку не протыкает.
	_box(st, Vector3(0, 1.34, -0.20), Vector3(0.14, 0.26, 0.035), kerchief, Basis(Vector3.RIGHT, 0.3))
	for side in [-1.0, 1.0]:
		_box(st, Vector3(side * 0.04, 1.47, 0.115), Vector3(0.022, 0.016, 0.014), EYE)
	_box(st, Vector3(0, 1.43, 0.125), Vector3(0.028, 0.045, 0.035), SKIN.darkened(0.08))

	return _finish(st, "BabaNina")


static func build_master_ignat() -> Node3D:
	var st := _begin()
	var shirt := Color(0.64, 0.56, 0.42)
	var pants := Color(0.22, 0.24, 0.30)
	var leather := Color(0.46, 0.27, 0.13)
	var hair := Color(0.36, 0.22, 0.12)
	var cap := Color(0.23, 0.29, 0.27)
	var boot := Color(0.16, 0.11, 0.08)

	for side in [-1.0, 1.0]:
		_box(st, Vector3(side * 0.13, 0.08, 0.05), Vector3(0.17, 0.16, 0.29), boot)
		_prism(st, Vector3(side * 0.13, 0.14, 0), Vector3(side * 0.11, 0.91, 0), Vector2(0.09, 0.09), Vector2(0.115, 0.115), 5, pants, false, false)
	_box(st, Vector3(0, 0.94, 0), Vector3(0.43, 0.14, 0.25), pants)
	_prism(st, Vector3(0, 0.99, 0), Vector3(0, 1.49, 0), Vector2(0.23, 0.15), Vector2(0.31, 0.17), 8, shirt)

	# Кожаный фартук: подол и нагрудник с лямками.
	_box(st, Vector3(0, 0.80, 0.165), Vector3(0.38, 0.50, 0.035), leather)
	_box(st, Vector3(0, 1.18, 0.170), Vector3(0.28, 0.30, 0.035), leather)
	for side in [-1.0, 1.0]:
		_box(st, Vector3(side * 0.11, 1.40, 0.168), Vector3(0.04, 0.17, 0.025), leather.darkened(0.2))

	for side in [-1.0, 1.0]:
		var shoulder := Vector3(side * 0.31, 1.40, 0)
		var elbow := Vector3(side * 0.38, 1.12, 0)
		var wrist := Vector3(side * 0.39, 0.87, 0.07)
		_prism(st, shoulder, elbow, Vector2(0.095, 0.095), Vector2(0.07, 0.07), 5, shirt, true, false)
		_prism(st, elbow, wrist, Vector2(0.065, 0.065), Vector2(0.048, 0.048), 5, SKIN, false, false)
		_box(st, Vector3(side * 0.392, 0.82, 0.08), Vector3(0.095, 0.12, 0.095), SKIN)

	_ellipsoid(st, Vector3(0, 1.605, 0), Vector3(0.13, 0.145, 0.13), 8, 4, SKIN)
	_prism(st, Vector3(0, 1.39, 0.12), Vector3(0, 1.565, 0.095), Vector2(0.045, 0.03), Vector2(0.11, 0.055), 6, hair)
	for side in [-1.0, 1.0]:
		_box(st, Vector3(side * 0.04, 1.57, 0.145), Vector3(0.085, 0.028, 0.035), hair.darkened(0.15), Basis(Vector3.BACK, -side * 0.25))
		_box(st, Vector3(side * 0.045, 1.645, 0.125), Vector3(0.024, 0.018, 0.016), EYE)
	_box(st, Vector3(0, 1.605, 0.135), Vector3(0.035, 0.055, 0.045), SKIN.darkened(0.1))

	_prism(st, Vector3(0, 1.69, -0.005), Vector3(0, 1.78, -0.005), Vector2(0.138, 0.138), Vector2(0.152, 0.145), 8, cap)
	_box(st, Vector3(0, 1.695, 0.155), Vector3(0.17, 0.022, 0.09), cap.darkened(0.3))

	return _finish(st, "MasterIgnat")


static func build_water_wheel(radius: float = 1.6) -> Node3D:
	var st := _begin()
	var wood := Color(0.48, 0.31, 0.17)
	var dark := Color(0.31, 0.20, 0.11)
	var paddle := Color(0.55, 0.38, 0.21)
	var half_width := radius * 0.22
	var rim_depth := radius * 0.07

	for side in [-1.0, 1.0]:
		var z: float = side * half_width
		# Обод из 10 сегментов без скрытых торцов.
		for i in 10:
			var points: Array[Vector3] = []
			for k in [i, i + 1]:
				var dir := Vector3(cos(TAU * k / 10.0), sin(TAU * k / 10.0), 0.0)
				points.append(dir * radius * 0.77 + Vector3(0, 0, z - rim_depth * 0.5))
				points.append(dir * radius * 0.90 + Vector3(0, 0, z - rim_depth * 0.5))
				points.append(dir * radius * 0.90 + Vector3(0, 0, z + rim_depth * 0.5))
				points.append(dir * radius * 0.77 + Vector3(0, 0, z + rim_depth * 0.5))
			_hexa(st, points, wood, false, false)
		# Три сквозные перекладины дают шесть спиц.
		for i in 3:
			_box(st, Vector3(0, 0, z), Vector3(radius * 1.58, radius * 0.075, rim_depth * 0.8), dark, Basis(Vector3.BACK, PI * i / 3.0), false)

	for i in 10:
		var basis := Basis(Vector3.BACK, TAU * i / 10.0 + PI / 10.0)
		_box(st, basis * Vector3(radius * 0.87, 0, 0), Vector3(radius * 0.26, radius * 0.055, half_width * 2.5), paddle, basis)

	_prism(st, Vector3(0, 0, -half_width * 1.5), Vector3(0, 0, half_width * 1.5), Vector2.ONE * radius * 0.13, Vector2.ONE * radius * 0.13, 8, dark)

	return _finish(st, "WaterWheel")


static func _get_material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.85
	return _material


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _finish(st: SurfaceTool, node_name: String) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Mesh"
	mesh_instance.mesh = st.commit()
	mesh_instance.material_override = _get_material()
	root.add_child(mesh_instance)
	return root


## Треугольник выпуклой детали: нормаль всегда направлена от её центра inside.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, inside: Vector3, color: Color) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1e-12:
		return
	normal = normal.normalized()
	if normal.dot((a + b + c) / 3.0 - inside) < 0.0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	# В Godot лицевая сторона — обход по часовой стрелке.
	for vertex in [a, c, b]:
		st.set_color(color)
		st.set_normal(normal)
		st.add_vertex(vertex)


## Восемь точек: 0-3 — один торец, 4-7 — другой, в том же порядке.
static func _hexa(st: SurfaceTool, p: Array, color: Color, cap_start: bool = true, cap_end: bool = true) -> void:
	var center := Vector3.ZERO
	for point: Vector3 in p:
		center += point / 8.0
	var faces := [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
	if cap_start:
		faces.append([0, 1, 2, 3])
	if cap_end:
		faces.append([4, 5, 6, 7])
	for f: Array in faces:
		_tri(st, p[f[0]], p[f[1]], p[f[2]], center, color)
		_tri(st, p[f[0]], p[f[2]], p[f[3]], center, color)


## Брус; with_ends = false убирает торцы по локальной оси X.
static func _box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color, basis: Basis = Basis.IDENTITY, with_ends: bool = true) -> void:
	var h := size * 0.5
	var points: Array[Vector3] = []
	for x in [-h.x, h.x]:
		for yz in [Vector2(-h.y, -h.z), Vector2(h.y, -h.z), Vector2(h.y, h.z), Vector2(-h.y, h.z)]:
			points.append(center + basis * Vector3(x, yz.x, yz.y))
	_hexa(st, points, color, with_ends, with_ends)


## Усечённая эллиптическая призма между центрами c0 и c1.
static func _prism(st: SurfaceTool, c0: Vector3, c1: Vector3, r0: Vector2, r1: Vector2, sides: int, color: Color, cap_start: bool = true, cap_end: bool = true) -> void:
	var axis := (c1 - c0).normalized()
	var u := axis.cross(Vector3.BACK).normalized() if absf(axis.z) < 0.9 else Vector3.RIGHT
	var v := u.cross(axis).normalized()
	var start: Array[Vector3] = []
	var end: Array[Vector3] = []
	for i in sides:
		var angle := TAU * i / sides + PI / sides
		start.append(c0 + u * cos(angle) * r0.x + v * sin(angle) * r0.y)
		end.append(c1 + u * cos(angle) * r1.x + v * sin(angle) * r1.y)
	var center := (c0 + c1) * 0.5
	for i in sides:
		var j := (i + 1) % sides
		_tri(st, start[i], start[j], end[j], center, color)
		_tri(st, start[i], end[j], end[i], center, color)
	for i in range(1, sides - 1):
		if cap_start:
			_tri(st, start[0], start[i], start[i + 1], center, color)
		if cap_end:
			_tri(st, end[0], end[i], end[i + 1], center, color)


static func _ellipsoid(st: SurfaceTool, center: Vector3, radii: Vector3, segments: int, rings: int, color: Color) -> void:
	var point := func(ring: int, segment: int) -> Vector3:
		var lat := -PI * 0.5 + PI * ring / rings
		var lon := TAU * segment / segments
		return center + Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon)) * radii
	for r in rings:
		for s in segments:
			var a: Vector3 = point.call(r, s)
			var b: Vector3 = point.call(r, s + 1)
			var c: Vector3 = point.call(r + 1, s + 1)
			var d: Vector3 = point.call(r + 1, s)
			# У полюсов по одному треугольнику вместо двух.
			if r > 0:
				_tri(st, a, b, c, center, color)
			if r < rings - 1:
				_tri(st, a, c, d, center, color)
