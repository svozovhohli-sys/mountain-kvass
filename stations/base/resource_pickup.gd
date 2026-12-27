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


## Бухта верёвки: три кольца друг на друге и короткий хвост вбок.
func _rope(cm: ColoredMesh) -> void:
	for entry in [
		[0.05, 0.25, 0.0],
		[0.135, 0.235, 25.0],
		[0.22, 0.22, -18.0],
	]:
		var basis := Basis(Vector3.UP, deg_to_rad(float(entry[2])))
		cm.torus(Vector3(0.0, float(entry[0]), 0.0), float(entry[1]), 0.045,
			12, 5, basis, ROPE_COLOR)
	# Хвост верёвки: без него кольцо читается как бублик, а не как моток.
	cm.cylinder(Vector3(0.31, 0.05, 0.10), 0.035, 0.26, 6,
		Basis(Vector3.BACK, PI * 0.5), [ROPE_COLOR], ROPE_COLOR)


## Брёвна пирамидкой: два внизу, одно сверху. `mark` — цвет поперечных полос
## (берёзовые «чёрточки»); прозрачный mark — брёвна без полос.
func _logs(cm: ColoredMesh, bark: Color, cut: Color, mark: Color) -> void:
	var bands: Array = [bark]
	if mark.a > 0.0:
		bands = [bark, mark, bark, mark, bark, mark, bark]
	var horizontal := Basis(Vector3.BACK, PI * 0.5)
	for entry in [
		[Vector3(0.0, 0.09, -0.10), 8.0, 0.72],
		[Vector3(0.0, 0.09, 0.10), -6.0, 0.72],
		[Vector3(0.0, 0.27, 0.0), 14.0, 0.66],
	]:
		var basis := Basis(Vector3.UP, deg_to_rad(float(entry[1]))) * horizontal
		cm.cylinder(entry[0], 0.09, float(entry[2]), 10, basis, bands, cut)


## Ткань: свёрнутый рулон в кремовую полоску и стопка отреза сверху.
func _cloth(cm: ColoredMesh) -> void:
	var along_z := Basis(Vector3.RIGHT, PI * 0.5)
	cm.cylinder(Vector3(0.0, 0.115, 0.0), 0.115, 0.50, 12, along_z,
		[CLOTH_CREAM, CLOTH_BLUE, CLOTH_CREAM], CLOTH_CREAM)
	cm.cylinder(Vector3(-0.20, 0.075, 0.06), 0.075, 0.42, 10, along_z,
		[CLOTH_BLUE], CLOTH_BLUE)
	cm.box(Vector3(0.0, 0.27, 0.02), Vector3(0.34, 0.035, 0.26),
		Vector3(0.0, 8.0, 0.0), CLOTH_CREAM)
	cm.box(Vector3(0.0, 0.305, 0.02), Vector3(0.30, 0.03, 0.24),
		Vector3(0.0, -14.0, 0.0), CLOTH_BLUE)


## Лом металла: тёмные пластины вразнобой, ржавая жестянка и шестерёнка.
func _scrap(cm: ColoredMesh) -> void:
	cm.box(Vector3(0.0, 0.025, 0.0), Vector3(0.54, 0.04, 0.36),
		Vector3(0.0, 10.0, 2.0), SCRAP_STEEL)
	cm.box(Vector3(0.02, 0.07, 0.02), Vector3(0.46, 0.03, 0.30),
		Vector3(2.0, -24.0, -3.0), SCRAP_RUST)
	cm.box(Vector3(-0.06, 0.11, -0.04), Vector3(0.38, 0.03, 0.26),
		Vector3(-3.0, 36.0, 4.0), SCRAP_STEEL)
	var gear := Vector3(0.16, 0.13, 0.10)
	cm.cylinder(gear, 0.10, 0.045, 10, Basis.IDENTITY, [SCRAP_STEEL], SCRAP_STEEL)
	for i in 8:
		var a := TAU * float(i) / 8.0
		cm.box(gear + Vector3(sin(a), 0.0, cos(a)) * 0.115, Vector3(0.045, 0.045, 0.03),
			Vector3(0.0, rad_to_deg(a), 0.0), SCRAP_STEEL)


## Запасной вид для незнакомого id: прежние четыре бруска в куче.
func _pile(cm: ColoredMesh) -> void:
	for entry in [
		[Vector3(0.0, 0.08, 0.0), 8.0],
		[Vector3(0.10, 0.16, -0.12), -24.0],
		[Vector3(-0.12, 0.10, 0.14), 40.0],
		[Vector3(0.02, 0.24, 0.06), 70.0],
	]:
		cm.box(entry[0], Vector3(0.55, 0.16, 0.2), Vector3(0.0, float(entry[1]), 0.0),
			PILE_COLOR)


func _mesh_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.85
	material.metallic = 0.1
	return material


## Накопитель геометрии с цветом в вершинах: 1 поверхность = 1 draw call.
## Цвет плоский (на треугольник), нормаль — тоже, поэтому фасетки low-poly
## читаются как задумано.
class ColoredMesh extends RefCounted:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var colors := PackedColorArray()

	## Треугольник; обход вершин подбирается по нормали (как в KvassModels.Builder).
	func tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, color: Color) -> void:
		var face := (b - a).cross(c - a)
		if face.length_squared() < 1e-12:
			return
		if face.dot(n) > 0.0:
			verts.append_array(PackedVector3Array([a, c, b]))
		else:
			verts.append_array(PackedVector3Array([a, b, c]))
		norms.append_array(PackedVector3Array([n, n, n]))
		colors.append_array(PackedColorArray([color, color, color]))

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3,
			color: Color) -> void:
		tri(a, b, c, n, color)
		tri(a, c, d, n, color)

	## Брусок; rot — углы Эйлера в градусах.
	func box(center: Vector3, size: Vector3, rot: Vector3, color: Color) -> void:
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
				var world_n := (basis * n).normalized()
				quad(center + basis * (o - du - dv), center + basis * (o + du - dv),
					center + basis * (o + du + dv), center + basis * (o - du + dv),
					world_n, color)

	## Цилиндр по локальной оси Y; bands — цвета боковых полос снизу вверх
	## (полосы равной высоты), торцы красятся cap_color.
	func cylinder(center: Vector3, radius: float, height: float, segments: int,
			basis: Basis, bands: Array, cap_color: Color) -> void:
		var band_h := height / float(maxi(bands.size(), 1))
		for band in bands.size():
			var y0 := -height * 0.5 + band_h * float(band)
			var y1 := y0 + band_h
			var color: Color = bands[band]
			for s in segments:
				var a0 := TAU * float(s) / float(segments)
				var a1 := TAU * float(s + 1) / float(segments)
				var d0 := Vector3(sin(a0), 0.0, cos(a0))
				var d1 := Vector3(sin(a1), 0.0, cos(a1))
				var n := (basis * (d0 + d1).normalized()).normalized()
				quad(center + basis * (d0 * radius + Vector3.UP * y0),
					center + basis * (d1 * radius + Vector3.UP * y0),
					center + basis * (d1 * radius + Vector3.UP * y1),
					center + basis * (d0 * radius + Vector3.UP * y1), n, color)
		for cap: int in [0, 1]:
			var y := -height * 0.5 if cap == 0 else height * 0.5
			var n := (basis * (Vector3.DOWN if cap == 0 else Vector3.UP)).normalized()
			var mid := center + basis * (Vector3.UP * y)
			for s in segments:
				var a0 := TAU * float(s) / float(segments)
				var a1 := TAU * float(s + 1) / float(segments)
				tri(mid, mid + basis * Vector3(sin(a0), 0.0, cos(a0)) * radius,
					mid + basis * Vector3(sin(a1), 0.0, cos(a1)) * radius, n, cap_color)

	## Тор (кольцо) в плоскости XZ; basis поворачивает его целиком.
	func torus(center: Vector3, major: float, minor: float, major_segments: int,
			minor_segments: int, basis: Basis, color: Color) -> void:
		for i in major_segments:
			var a0 := TAU * float(i) / float(major_segments)
			var a1 := TAU * float(i + 1) / float(major_segments)
			for j in minor_segments:
				var b0 := TAU * float(j) / float(minor_segments)
				var b1 := TAU * float(j + 1) / float(minor_segments)
				var am := (a0 + a1) * 0.5
				var bm := (b0 + b1) * 0.5
				var n := (basis * (Vector3(sin(am), 0.0, cos(am)) * cos(bm)
					+ Vector3.UP * sin(bm))).normalized()
				quad(_torus_point(center, major, minor, a0, b0, basis),
					_torus_point(center, major, minor, a1, b0, basis),
					_torus_point(center, major, minor, a1, b1, basis),
					_torus_point(center, major, minor, a0, b1, basis), n, color)

	func _torus_point(center: Vector3, major: float, minor: float, a: float, b: float,
			basis: Basis) -> Vector3:
		var radial := Vector3(sin(a), 0.0, cos(a))
		return center + basis * (radial * (major + minor * cos(b))
			+ Vector3.UP * (minor * sin(b)))

	func commit() -> ArrayMesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = colors
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh
