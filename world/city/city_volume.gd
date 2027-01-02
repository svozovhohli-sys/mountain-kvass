extends RefCounted
## Объём города на low-пресете (без тяжёлых теней):
## 1) мягкие blob-тени — радиальный альфа-градиент на плоскости XZ; статика
##    (деревья, фонари, лавки, крупный декор) в одном MultiMesh на весь город,
##    персонажи — по кваду-ребёнку, который едет вместе с ними;
## 2) запечённые AO-подтёки у цоколей зданий — один меш с альфа-градиентом от
##    стены наружу (без новых draw call на дом).
## Оба слоя — Unshaded + Alpha, работают на любом пресете, теней не отбрасывают.

const BLOB_Y := 0.058
const AO_Y := 0.046
const BLOB_ALPHA := 0.62
const AO_ALPHA := 0.58
## Ширина AO-подтёка от стены наружу, м.
const AO_WIDTH := 0.95

static var _blob_mat: StandardMaterial3D
static var _blob_mesh: PlaneMesh
static var _ao_mat: StandardMaterial3D
static var _ao_tex: ImageTexture


## Радиальный градиент: плотное тёмное ядро, плавный сход к нулю на краю круга.
static func _radial_texture() -> ImageTexture:
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var dx := (float(x) + 0.5) / float(size) * 2.0 - 1.0
			var dy := (float(y) + 0.5) / float(size) * 2.0 - 1.0
			var d := clampf(sqrt(dx * dx + dy * dy), 0.0, 1.0)
			var t := 1.0 - d
			var a := t * t * (3.0 - 2.0 * t) * BLOB_ALPHA
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func blob_material() -> StandardMaterial3D:
	if _blob_mat != null:
		return _blob_mat
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	m.albedo_texture = _radial_texture()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.disable_receive_shadows = true
	m.render_priority = 1
	_blob_mat = m
	return m


static func blob_mesh() -> PlaneMesh:
	if _blob_mesh == null:
		_blob_mesh = PlaneMesh.new()
		_blob_mesh.size = Vector2(1.0, 1.0)
		_blob_mesh.material = blob_material()
	return _blob_mesh


## AO-градиент: v=0 (у стены) — тёмный, v=1 (наружу) — прозрачный.
static func _ao_texture() -> ImageTexture:
	if _ao_tex != null:
		return _ao_tex
	var w := 8
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var t := float(y) / float(h - 1)
		var a := AO_ALPHA * pow(1.0 - t, 2.2)
		for x in w:
			img.set_pixel(x, y, Color(0.02, 0.025, 0.03, a))
	_ao_tex = ImageTexture.create_from_image(img)
	return _ao_tex


static func ao_material() -> StandardMaterial3D:
	if _ao_mat != null:
		return _ao_mat
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	m.albedo_texture = _ao_texture()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	m.render_priority = 1
	_ao_mat = m
	return m


## Трансформ blob-тени: эллипс sx × sz (в метрах, это полный диаметр) с поворотом yaw.
static func blob_xf(x: float, z: float, sx: float, sz: float, yaw: float = 0.0,
		y: float = BLOB_Y) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(sx, 1.0, sz)),
		Vector3(x, y, z))


## Тень-ребёнок персонажа (едет вместе с ним; персонажи не масштабируются).
static func add_person_shadow(npc: Node3D, radius: float = 0.52) -> void:
	if npc == null or npc.get_node_or_null("BlobShadow") != null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "BlobShadow"
	mi.mesh = blob_mesh()
	mi.position = Vector3(0.0, BLOB_Y, 0.0)
	mi.scale = Vector3(radius * 2.0, 1.0, radius * 2.0 * 0.9)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("city_volume", true)
	npc.add_child(mi)


## Статика: один MultiMeshInstance3D на все blob-тени города.
static func build_shadows(root: Node3D, xforms: Array, node_name: String = "CityBlobShadows") -> void:
	if root == null or xforms.is_empty() or root.get_node_or_null(node_name) != null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = blob_mesh()
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.set_meta("city_volume", true)
	root.add_child(mmi)


## Квад AO-полосы от внутренней кромки (a0→b0) к внешней (a1→b1).
static func _ao_strip(st: SurfaceTool, a0: Vector3, b0: Vector3, a1: Vector3, b1: Vector3) -> void:
	var pts := [
		[a0, Vector2(0.0, 0.0)], [b0, Vector2(1.0, 0.0)], [b1, Vector2(1.0, 1.0)],
		[a0, Vector2(0.0, 0.0)], [b1, Vector2(1.0, 1.0)], [a1, Vector2(0.0, 1.0)],
	]
	for e in pts:
		st.set_normal(Vector3.UP)
		st.set_uv(e[1])
		st.add_vertex(e[0])


## Запечённые AO-подтёки у цоколей: footprints — [{x, z, w, d}] (полные габариты).
static func build_ao(root: Node3D, footprints: Array) -> void:
	if root == null or footprints.is_empty() or root.get_node_or_null("CityAO") != null:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for raw in footprints:
		var f: Dictionary = raw
		var cx := float(f.get("x", 0.0))
		var cz := float(f.get("z", 0.0))
		var hw := float(f.get("w", 4.0)) * 0.5 + 0.02
		var hd := float(f.get("d", 4.0)) * 0.5 + 0.02
		var w := float(f.get("ao", AO_WIDTH))
		var y := AO_Y
		# Север (-Z), восток (+X), юг (+Z), запад (-X): трапеции с фаской в углах.
		_ao_strip(st, Vector3(cx - hw, y, cz - hd), Vector3(cx + hw, y, cz - hd),
			Vector3(cx - hw - w, y, cz - hd - w), Vector3(cx + hw + w, y, cz - hd - w))
		_ao_strip(st, Vector3(cx + hw, y, cz - hd), Vector3(cx + hw, y, cz + hd),
			Vector3(cx + hw + w, y, cz - hd - w), Vector3(cx + hw + w, y, cz + hd + w))
		_ao_strip(st, Vector3(cx + hw, y, cz + hd), Vector3(cx - hw, y, cz + hd),
			Vector3(cx + hw + w, y, cz + hd + w), Vector3(cx - hw - w, y, cz + hd + w))
		_ao_strip(st, Vector3(cx - hw, y, cz + hd), Vector3(cx - hw, y, cz - hd),
			Vector3(cx - hw - w, y, cz + hd + w), Vector3(cx - hw - w, y, cz - hd - w))
	var mi := MeshInstance3D.new()
	mi.name = "CityAO"
	mi.mesh = st.commit()
	mi.material_override = ao_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("city_volume", true)
	root.add_child(mi)
