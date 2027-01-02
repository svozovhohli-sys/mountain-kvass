extends RefCounted
## Общий конструктор домов города (Empire of Kvass).
##
## Геометрия города собирается в батчи по материалам: один SurfaceTool на
## материал на все дома района (1 материал = 1 draw call). Палитра и ключи
## материалов фиксированы здесь, чтобы 20 разных домов выглядели в одной
## стилистике (тёплый камень, кирпич, штукатурка, черепица, дерево).
##
## Дома строятся пакетами `world/city/houses/house_batch_N.gd`:
##   static func build(geo: Dictionary) -> Array
## Каждый дом добавляет примитивы в `geo` и возвращает запись коллайдера:
##   {"name": "House01", "pos": Vector3(x, y_center, z), "size": Vector3(w, h, d)}
##
## Координаты мировые (как в city_zone.gd): дорога z = 59 (полоса 56..62),
## северный ряд домов z ≈ 79–80 (фасад смотрит на юг, front = -1.0),
## южный ряд z ≈ 34–35 (фасад смотрит на север, front = +1.0).
## `fz = z + front * (d * 0.5 + 0.04)` — плоскость фасада.

const PALETTE := {
	# Стены
	"brick_red": Color(0.56, 0.27, 0.19),
	"brick_brown": Color(0.44, 0.25, 0.17),
	"brick_ochre": Color(0.60, 0.42, 0.24),
	"plaster_cream": Color(0.84, 0.78, 0.64),
	"plaster_ochre": Color(0.78, 0.63, 0.36),
	"plaster_rose": Color(0.80, 0.62, 0.56),
	"plaster_sage": Color(0.60, 0.66, 0.52),
	"plaster_white": Color(0.90, 0.88, 0.82),
	"timber": Color(0.47, 0.33, 0.20),
	"timber_honey": Color(0.62, 0.45, 0.26),
	"timber_dark": Color(0.30, 0.21, 0.13),
	# Камень
	"stone": Color(0.66, 0.64, 0.58),
	"stone_dark": Color(0.50, 0.50, 0.47),
	"stone_warm": Color(0.72, 0.66, 0.54),
	"cream": Color(0.90, 0.88, 0.80),
	"white_trim": Color(0.94, 0.92, 0.86),
	# Крыши
	"roof_red": Color(0.60, 0.29, 0.18),
	"roof_brown": Color(0.40, 0.26, 0.18),
	"roof_slate": Color(0.34, 0.37, 0.44),
	"roof_green": Color(0.24, 0.38, 0.28),
	"roof_dark": Color(0.24, 0.22, 0.22),
	# Дерево и металл
	"wood": Color(0.33, 0.22, 0.13),
	"wood_light": Color(0.58, 0.42, 0.24),
	"wood_dark": Color(0.24, 0.16, 0.10),
	"metal": Color(0.16, 0.17, 0.19),
	"brass": Color(0.76, 0.59, 0.28),
	"iron": Color(0.13, 0.14, 0.16),
	"lamp": Color(1.0, 0.84, 0.50),
	# Окна и двери
	"glass": Color(0.12, 0.18, 0.24),
	# Тёплое окно: днём тёмное стекло, вечером светится (см. _warm_material/set_night).
	"glass_warm": Color(0.25, 0.20, 0.12),
	"glass_glint": Color(0.60, 0.70, 0.78),
	"door_red": Color(0.45, 0.16, 0.13),
	"door_green": Color(0.20, 0.36, 0.22),
	"door_blue": Color(0.20, 0.30, 0.44),
	"door_brown": Color(0.36, 0.24, 0.14),
	"shutter_green": Color(0.24, 0.42, 0.26),
	"shutter_blue": Color(0.26, 0.38, 0.50),
	"shutter_red": Color(0.50, 0.22, 0.18),
	# Навесы, цветы, зелень
	"awning_red": Color(0.66, 0.24, 0.20),
	"awning_green": Color(0.20, 0.44, 0.28),
	"awning_blue": Color(0.22, 0.36, 0.56),
	"flowers": Color(0.76, 0.30, 0.36),
	"flowers_yellow": Color(0.86, 0.72, 0.28),
	"foliage": Color(0.24, 0.40, 0.20),
}

## Материалы с особой настройкой (блеск/эмиссия).
const ROUGH := {
	"glass": 0.15, "glass_warm": 0.22, "glass_glint": 0.08, "lamp": 0.3, "brass": 0.35,
	"metal": 0.45, "iron": 0.5, "roof_red": 0.8, "roof_brown": 0.85, "roof_slate": 0.75,
	"roof_green": 0.75, "wood": 0.9, "wood_light": 0.9, "wood_dark": 0.9,
}
const EMISSIVE := {
	"lamp": Color(1.0, 0.70, 0.34),
}
## Доля тёплых (светящихся вечером) окон среди обычных.
const WARM_CHANCE := 0.36

static var _prims: Dictionary = {}
static var _textures: Dictionary = {}
static var _warm_mat: StandardMaterial3D


## Новая пустая заготовка батча: {tools: {mat: SurfaceTool}, mats: {mat: Material}, extra: []}.
static func new_geo() -> Dictionary:
	return {"tools": {}, "mats": {}, "extra": []}


## Процедурный узор материала (64×64, L8): «пластик» убираем мятой штукатуркой,
## кирпичной кладкой, рядами черепицы, древесными волокнами и листвой.
## Текстура умножается на albedo_color и повторяется в мировых метрах (triplanar).
static func _pattern_texture(kind: String) -> ImageTexture:
	if _textures.has(kind):
		return _textures[kind]
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_L8)
	for y in size:
		for x in size:
			var fx := float(x)
			var fy := float(y)
			var v := 1.0
			match kind:
				"plaster":
					# Тонкая шероховатая штукатурка: только мелкое зерно, без волн.
					v = 0.955 + 0.022 * (_hash2(x, y, 17) - 0.5) \
						+ 0.012 * sin(TAU * fx / size * 6.0 + cos(TAU * fy / size * 5.0)) \
						+ 0.010 * sin(TAU * (fx - fy) / size * 3.0)
					if _hash2(x, y, 53) > 0.985:
						v -= 0.06
				"brick":
					var row := int(fy / 8.0)
					var off := 8 if row % 2 == 1 else 0
					var bx := int((x + off) / 16.0) % 4
					if y % 8 == 0 or (x + off) % 16 == 0:
						v = 0.97
					else:
						v = 0.80 + _hash2(bx, row, 5) * 0.13 + (_hash2(x, y, 3) - 0.5) * 0.06
				"roof":
					var row := int(fy / 8.0)
					var off2 := 4 if row % 2 == 1 else 0
					var tx := int((x + off2) / 8.0) % 8
					if y % 8 == 0:
						v = 0.72
					elif (x + off2) % 8 == 0:
						v = 0.80
					else:
						v = 0.86 + _hash2(tx, row, 11) * 0.14 + (fy - float(int(fy / 8.0) * 8)) * 0.004
				"wood":
					var grain := 0.5 + 0.5 * sin(TAU * (fy / size * 4.0 + 0.35 * sin(TAU * fx / size * 2.0)))
					v = 0.82 + 0.12 * grain + (_hash2(x, y, 23) - 0.5) * 0.05
				"stone":
					var row2 := int(fy / 8.0)
					var off3 := 8 if row2 % 2 == 1 else 0
					var sx2 := int((x + off3) / 16.0) % 4
					if y % 8 == 0 or (x + off3) % 16 == 0:
						v = 0.93
					else:
						v = 0.84 + _hash2(sx2, row2, 31) * 0.12 + (_hash2(x, y, 7) - 0.5) * 0.05
				"leaves":
					var n := sin(TAU * fx / size * 4.0 + sin(TAU * fy / size * 3.0) * 2.4) \
						* sin(TAU * fy / size * 5.0 + 1.1)
					v = 0.72 + 0.28 * (0.5 + 0.5 * n) + (_hash2(x, y, 41) - 0.5) * 0.18
			v = clampf(v, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v))
	var tex := ImageTexture.create_from_image(img)
	_textures[kind] = tex
	return tex


static func _hash2(x: int, y: int, salt: int) -> float:
	var h: int = (x * 374761393 + y * 668265263 + salt * 1442695041) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h & 0xffff) / 65535.0


## Наложить процедурный узор на материал (triplanar в координатах вершин батча,
## то есть в мировых метрах): scale — число повторов узора на метр.
static func apply_pattern(material: StandardMaterial3D, kind: String, scale: float = 1.0) -> void:
	if kind.is_empty() or material == null:
		return
	material.albedo_texture = _pattern_texture(kind)
	material.uv1_triplanar = true
	material.uv1_scale = Vector3(scale, scale, scale)
	material.uv1_triplanar_sharpness = 4.0


## Какой узор положен ключу палитры (пусто — без узора: стекло, металл, ткань).
static func pattern_of(key: String) -> Array:
	if key.begins_with("plaster_") or key == "cream":
		return ["plaster", 2.0]
	if key == "white_trim":
		return ["plaster", 2.6]
	if key.begins_with("brick_"):
		return ["brick", 1.0]
	if key.begins_with("roof_"):
		return ["roof", 1.15]
	if key in ["wood", "wood_light", "wood_dark"] or key.begins_with("timber") \
			or key.begins_with("door_") or key.begins_with("shutter_"):
		return ["wood", 1.8]
	if key in ["stone", "stone_dark", "stone_warm"]:
		return ["stone", 0.9]
	if key == "foliage":
		return ["leaves", 2.2]
	return []


## Общий материал тёплых окон: один на весь город, энергию свечения ведёт set_night().
static func _warm_material() -> StandardMaterial3D:
	if _warm_mat != null:
		return _warm_mat
	var m := StandardMaterial3D.new()
	m.albedo_color = PALETTE["glass_warm"]
	m.roughness = float(ROUGH["glass_warm"])
	m.metallic = 0.22
	m.metallic_specular = 0.45
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = Color(1.0, 0.72, 0.38)
	m.emission_energy_multiplier = 0.03
	_warm_mat = m
	return m


## Вечернее свечение тёплых окон: 0 — день (тёмное стекло), 1 — ночь.
static func set_night(night: float) -> void:
	if _warm_mat != null:
		_warm_mat.emission_energy_multiplier = lerpf(0.03, 1.9, clampf(night, 0.0, 1.0))


## Детерминированный выбор стекла окна: ~36% обычных окон тёплые (светятся вечером).
static func glass_for(glass_mat: String, x: float, y: float, z: float) -> String:
	if glass_mat != "glass":
		return glass_mat
	var h := _hash2(int(floor(x * 3.1)) + int(floor(z * 1.7)), int(floor(y * 4.3) + 59), 29)
	return "glass_warm" if h < WARM_CHANCE else "glass"


## Тип переплёта окна (0 — крест, 1 — Т с двумя створками, 2 — 2×2 сетка).
static func window_kind(x: float, y: float, z: float) -> int:
	return int(_hash2(int(floor(x * 2.3)), int(floor(y * 3.1 + z * 1.7)), 71) * 3.0) % 3


static func ensure_materials(geo: Dictionary) -> void:
	var mats: Dictionary = geo["mats"]
	for key in PALETTE:
		if mats.has(key):
			continue
		if key == "glass_warm":
			mats[key] = _warm_material()
			continue
		if key == "glass_glint":
			var glint := StandardMaterial3D.new()
			glint.albedo_color = PALETTE[key]
			glint.roughness = float(ROUGH[key])
			glint.metallic = 0.55
			glint.metallic_specular = 0.6
			glint.cull_mode = BaseMaterial3D.CULL_DISABLED
			glint.emission_enabled = true
			glint.emission = Color(0.55, 0.66, 0.78)
			glint.emission_energy_multiplier = 0.12
			mats[key] = glint
			continue
		var material := StandardMaterial3D.new()
		material.albedo_color = PALETTE[key]
		material.roughness = float(ROUGH.get(key, 0.9))
		# Двусторонние материалы: ручные пирамиды крыш и тонкие панели видны
		# с любой стороны и не зависят от порядка обхода вершин.
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		if EMISSIVE.has(key):
			material.emission_enabled = true
			material.emission = EMISSIVE[key]
			material.emission_energy_multiplier = 0.9
		# Убираем «пластиковый» блик: матовые стены почти без зеркального отклика,
		# стекло — полузеркальное, металл/латунь — металлические.
		if key in ["glass", "glass_warm"]:
			material.metallic = 0.35
			material.metallic_specular = 0.45
		elif key in ["metal", "iron", "brass"]:
			material.metallic = 0.55
			material.metallic_specular = 0.45
		else:
			material.metallic_specular = 0.12
		var pattern := pattern_of(key)
		if not pattern.is_empty():
			apply_pattern(material, String(pattern[0]), float(pattern[1]))
		mats[key] = material


static func _prim(key: String) -> PrimitiveMesh:
	if _prims.has(key):
		return _prims[key]
	var mesh: PrimitiveMesh
	match key:
		"prism":
			var prism := PrismMesh.new()
			prism.size = Vector3.ONE
			mesh = prism
		"cyl":
			var cyl := CylinderMesh.new()
			cyl.top_radius = 1.0
			cyl.bottom_radius = 1.0
			cyl.height = 1.0
			cyl.radial_segments = 16
			cyl.rings = 1
			mesh = cyl
		"cyl8":
			var thin := CylinderMesh.new()
			thin.top_radius = 1.0
			thin.bottom_radius = 1.0
			thin.height = 1.0
			thin.radial_segments = 8
			thin.rings = 1
			mesh = thin
		"cone":
			var cone := CylinderMesh.new()
			cone.top_radius = 0.02
			cone.bottom_radius = 1.0
			cone.height = 1.0
			cone.radial_segments = 16
			cone.rings = 1
			mesh = cone
		"ball":
			var ball := SphereMesh.new()
			ball.radius = 1.0
			ball.height = 2.0
			ball.radial_segments = 12
			ball.rings = 6
			mesh = ball
		"torus":
			var torus := TorusMesh.new()
			torus.inner_radius = 0.9
			torus.outer_radius = 1.0
			torus.rings = 16
			torus.ring_segments = 6
			mesh = torus
		_:
			var box := BoxMesh.new()
			box.size = Vector3.ONE
			mesh = box
	_prims[key] = mesh
	return mesh


static func _tool(geo: Dictionary, mat: String) -> SurfaceTool:
	var tools: Dictionary = geo["tools"]
	if tools.has(mat):
		return tools[mat]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tools[mat] = tool
	return tool


## Базовый примитив: prim — box / prism / cyl / cyl8 / cone / ball / torus.
## rot — углы Эйлера в радианах (X, Y, Z), size — габарит в осях примитива.
static func put(geo: Dictionary, mat: String, pos: Vector3, size: Vector3,
		rot := Vector3.ZERO, prim := "box") -> void:
	ensure_materials(geo)
	if not (geo["mats"] as Dictionary).has(mat):
		push_warning("CityHouseKit: неизвестный материал '%s'" % mat)
		return
	var xf := Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos)
	_tool(geo, mat).append_from(_prim(prim), 0, xf)


static func box(geo: Dictionary, mat: String, pos: Vector3, size: Vector3,
		rot := Vector3.ZERO) -> void:
	put(geo, mat, pos, size, rot, "box")


static func prism(geo: Dictionary, mat: String, pos: Vector3, size: Vector3) -> void:
	put(geo, mat, pos, size, Vector3.ZERO, "prism")


static func cyl(geo: Dictionary, mat: String, pos: Vector3, radius: float, height: float,
		rot := Vector3.ZERO, prim := "cyl") -> void:
	put(geo, mat, pos, Vector3(radius, height, radius), rot, prim)


static func cone(geo: Dictionary, mat: String, pos: Vector3, radius: float, height: float,
		rot := Vector3.ZERO) -> void:
	put(geo, mat, pos, Vector3(radius, height, radius), rot, "cone")


static func ball(geo: Dictionary, mat: String, pos: Vector3, radii: Vector3) -> void:
	put(geo, mat, pos, radii, Vector3.ZERO, "ball")


static func torus(geo: Dictionary, mat: String, pos: Vector3, ring: float, tube: float,
		rot := Vector3.ZERO) -> void:
	put(geo, mat, pos, Vector3(ring / 0.95, tube / 0.05, ring / 0.95), rot, "torus")


# ---------------------------------------------------------------------------
# Готовые узлы дома (все координаты — мировые)
# ---------------------------------------------------------------------------

## Двускатная крыша: конёк вдоль Z, фронтоны-треугольники смотрят на дорогу.
## wall_top — верх стен; roof_h — высота конька; overhang — свес по краям.
static func gable_roof(geo: Dictionary, mat: String, x: float, z: float, w: float,
		d: float, wall_top: float, roof_h: float, overhang: float = 0.45) -> void:
	prism(geo, mat, Vector3(x, wall_top + roof_h * 0.5, z),
		Vector3(w + overhang * 2.0, roof_h, d + overhang * 2.0))


## Четырёхскатная (вальмовая) крыша: пирамида с прямоугольным основанием.
static func hip_roof(geo: Dictionary, mat: String, x: float, z: float, w: float,
		d: float, wall_top: float, roof_h: float, overhang: float = 0.5) -> void:
	ensure_materials(geo)
	var hx := (w + overhang * 2.0) * 0.5
	var hz := (d + overhang * 2.0) * 0.5
	var a := Vector3(x - hx, wall_top, z - hz)
	var b := Vector3(x + hx, wall_top, z - hz)
	var c := Vector3(x + hx, wall_top, z + hz)
	var e := Vector3(x - hx, wall_top, z + hz)
	var apex := Vector3(x, wall_top + roof_h, z)
	var tmp := SurfaceTool.new()
	tmp.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri in [[a, b, apex], [b, c, apex], [c, e, apex], [e, a, apex]]:
		for v: Vector3 in tri:
			# UV обязателен: иначе формат вершин не совпадает с примитивами
			# SurfaceTool, и append_from молча теряет крышу (плавающий барабан).
			tmp.set_uv(Vector2(v.x, v.z))
			tmp.add_vertex(v)
	tmp.generate_normals()
	var mesh := tmp.commit()
	# Отдельный доп-меш: append_from нестандартной сетки в общий SurfaceTool
	# после примитивов молча теряет крышу (проверено в редакторе моделей).
	(geo["extra"] as Array).append({"mesh": mesh, "mat": mat})


## Печная труба: кирпичный столб с каменной шапкой.
static func chimney(geo: Dictionary, x: float, y_base: float, z: float, height: float,
		mat: String = "brick_red") -> void:
	box(geo, mat, Vector3(x, y_base + height * 0.5, z), Vector3(0.55, height, 0.55))
	box(geo, "stone_dark", Vector3(x, y_base + height + 0.05, z), Vector3(0.70, 0.12, 0.70))


## Окно на фасаде (front = -1.0 северный ряд / +1.0 южный ряд).
## Ставит стекло (тёмное с бликом или тёплое), профилированный наличник с
## сандриком и подоконником, переплёт одного из 3 типов, ставни с жиковинами
## и ящик с цветами.
static func window_front(geo: Dictionary, x: float, y: float, z: float, front: float,
		w: float = 0.85, h: float = 1.0, trim: String = "white_trim",
		shutter: String = "", glass_mat: String = "glass", flowers: String = "") -> void:
	var fz := z + front * 0.03
	var glass_key := glass_for(glass_mat, x, y, z)
	var kind := window_kind(x, y, z)
	box(geo, glass_key, Vector3(x, y, fz), Vector3(w, h, 0.08))
	# Косой блик на тёмном стекле (на тёплых окнах не нужен).
	if glass_key == "glass" and w >= 0.6:
		box(geo, "glass_glint", Vector3(x - w * 0.18, y + h * 0.12, fz + front * 0.055),
			Vector3(w * 0.20, h * 0.52, 0.012), Vector3(0.0, 0.0, -0.42))
	# Наличник: боковые доски, двухступенчатый сандрик, подоконник с apron.
	for side: float in [-1.0, 1.0]:
		box(geo, trim, Vector3(x + side * (w * 0.5 + 0.075), y, fz + front * 0.035),
			Vector3(0.15, h + 0.24, 0.18))
		box(geo, trim, Vector3(x + side * (w * 0.5 + 0.155), y - h * 0.5 + 0.02, fz + front * 0.03),
			Vector3(0.05, h * 0.62, 0.14))
		box(geo, trim, Vector3(x + side * (w * 0.5 + 0.155), y + h * 0.5 - 0.06, fz + front * 0.03),
			Vector3(0.05, h * 0.62, 0.14))
	box(geo, trim, Vector3(x, y + h * 0.5 + 0.085, fz + front * 0.05),
		Vector3(w + 0.44, 0.12, 0.20))
	box(geo, trim, Vector3(x, y + h * 0.5 + 0.165, fz + front * 0.075),
		Vector3(w + 0.60, 0.06, 0.30))
	box(geo, trim, Vector3(x, y - h * 0.5 - 0.045, fz + front * 0.075),
		Vector3(w + 0.46, 0.10, 0.30))
	box(geo, trim, Vector3(x, y - h * 0.5 - 0.125, fz + front * 0.035),
		Vector3(w + 0.28, 0.07, 0.16))
	# Переплёт: стойка, поперечина-фрамуга; тип 1 — вторая стойка, тип 2 — сетка 2×2.
	box(geo, trim, Vector3(x, y, fz + front * 0.03), Vector3(0.065, h, 0.08))
	box(geo, trim, Vector3(x, y + h * 0.10, fz + front * 0.03), Vector3(w, 0.06, 0.08))
	if kind >= 1:
		box(geo, trim, Vector3(x + w * 0.25, y, fz + front * 0.028), Vector3(0.045, h, 0.07))
	if kind == 2 and w >= 0.7:
		box(geo, trim, Vector3(x - w * 0.25, y, fz + front * 0.028), Vector3(0.045, h, 0.07))
	# Ставни: полотно, две филёнки-планки и кованые жиковины.
	if not shutter.is_empty():
		for side: float in [-1.0, 1.0]:
			var sx := x + side * (w * 0.5 + 0.31)
			box(geo, shutter, Vector3(sx, y, fz + front * 0.045), Vector3(0.36, h + 0.06, 0.06))
			box(geo, trim, Vector3(sx, y + h * 0.30, fz + front * 0.08), Vector3(0.28, 0.035, 0.02))
			box(geo, trim, Vector3(sx, y - h * 0.30, fz + front * 0.08), Vector3(0.28, 0.035, 0.02))
			for hy: float in [-0.28, 0.28]:
				box(geo, "iron", Vector3(x + side * (w * 0.5 + 0.13), y + h * hy, fz + front * 0.06),
					Vector3(0.10, 0.045, 0.05))
	if not flowers.is_empty():
		box(geo, "wood", Vector3(x, y - h * 0.5 - 0.17, z + front * 0.16), Vector3(w + 0.12, 0.14, 0.20))
		ball(geo, "foliage", Vector3(x, y - h * 0.5 - 0.06, z + front * 0.16), Vector3(w * 0.42, 0.07, 0.09))
		for i in 3:
			ball(geo, flowers, Vector3(x - w * 0.30 + float(i) * w * 0.30, y - h * 0.5 + 0.0, z + front * 0.20),
				Vector3(0.07, 0.07, 0.07))


## Окно на боковой стене (side = -1.0 левая / +1.0 правая сторона по X).
static func window_side(geo: Dictionary, x: float, y: float, z: float, side: float,
		w: float = 0.85, h: float = 1.0, trim: String = "white_trim",
		shutter: String = "", glass_mat: String = "glass") -> void:
	var sx := x + side * 0.03
	var glass_key := glass_for(glass_mat, x + side * 13.0, y, z + 7.0)
	box(geo, glass_key, Vector3(sx, y, z), Vector3(0.08, h, w))
	if glass_key == "glass" and w >= 0.6:
		box(geo, "glass_glint", Vector3(sx + side * 0.045, y + h * 0.12, z - w * 0.18),
			Vector3(0.012, h * 0.52, w * 0.20), Vector3(0.42, 0.0, 0.0))
	for k: float in [-1.0, 1.0]:
		box(geo, trim, Vector3(sx + side * 0.035, y, z + k * (w * 0.5 + 0.075)),
			Vector3(0.18, h + 0.24, 0.15))
		box(geo, trim, Vector3(sx + side * 0.03, y - h * 0.5 + 0.02, z + k * (w * 0.5 + 0.155)),
			Vector3(0.14, h * 0.62, 0.05))
		box(geo, trim, Vector3(sx + side * 0.03, y + h * 0.5 - 0.06, z + k * (w * 0.5 + 0.155)),
			Vector3(0.14, h * 0.62, 0.05))
	box(geo, trim, Vector3(sx + side * 0.05, y + h * 0.5 + 0.085, z), Vector3(0.20, 0.12, w + 0.44))
	box(geo, trim, Vector3(sx + side * 0.075, y + h * 0.5 + 0.165, z), Vector3(0.30, 0.06, w + 0.60))
	box(geo, trim, Vector3(sx + side * 0.075, y - h * 0.5 - 0.045, z), Vector3(0.30, 0.10, w + 0.46))
	box(geo, trim, Vector3(sx + side * 0.035, y - h * 0.5 - 0.125, z), Vector3(0.16, 0.07, w + 0.28))
	box(geo, trim, Vector3(sx + side * 0.03, y, z), Vector3(0.08, h, 0.065))
	box(geo, trim, Vector3(sx + side * 0.03, y + h * 0.10, z), Vector3(0.08, 0.06, w))
	if not shutter.is_empty():
		for k: float in [-1.0, 1.0]:
			var sz := z + k * (w * 0.5 + 0.31)
			box(geo, shutter, Vector3(sx + side * 0.045, y, sz), Vector3(0.06, h + 0.06, 0.36))
			box(geo, trim, Vector3(sx + side * 0.08, y + h * 0.30, sz), Vector3(0.02, 0.035, 0.28))
			box(geo, trim, Vector3(sx + side * 0.08, y - h * 0.30, sz), Vector3(0.02, 0.035, 0.28))
			for hy: float in [-0.28, 0.28]:
				box(geo, "iron", Vector3(sx + side * 0.06, y + h * hy, z + k * (w * 0.5 + 0.13)),
					Vector3(0.05, 0.045, 0.10))


## Сегментная арка-архивольт над проёмом: count клинчатых камней по дуге эллипса
## с центром (x, cy), внутренними полуосями half_w/rise и шириной band.
## z — плоскость стены, front — её нормаль (±1); арка выступает из стены на ~0.12 м.
static func arch_voussoirs(geo: Dictionary, mat: String, x: float, cy: float, z: float,
		front: float, half_w: float, rise: float, band: float = 0.13,
		depth: float = 0.16, count: int = 5, keystone: bool = true) -> void:
	ensure_materials(geo)
	var prev := Vector2(half_w, 0.0)
	for i in count:
		var a := PI * float(i + 1) / float(count)
		var next := Vector2(cos(a) * half_w, sin(a) * rise)
		var mid := (prev + next) * 0.5
		var outward := Vector2(mid.x / maxf(half_w * half_w, 0.0001),
			mid.y / maxf(rise * rise, 0.0001))
		outward = outward.normalized() if outward.length_squared() > 1e-8 else Vector2.UP
		var tangent := next - prev
		var center2 := mid + outward * band * 0.5
		box(geo, mat, Vector3(x + center2.x, cy + center2.y, z + front * 0.04),
			Vector3(tangent.length() + 0.035, band, depth), Vector3(0.0, 0.0, tangent.angle()))
		prev = next
	if keystone:
		box(geo, mat, Vector3(x, cy + rise + band * 0.5 + 0.005, z + front * 0.05),
			Vector3(clampf(half_w * 0.32, 0.15, 0.26), band + 0.09, depth + 0.03))


## Эллиптический веер (арочное завершение двери/окна) в плоскости XY:
## треугольники от центра (x, cy) к дуге (half_w, rise), плоскость z, нормаль front.
static func arch_fan(geo: Dictionary, mat: String, x: float, cy: float, z: float,
		front: float, half_w: float, rise: float, segments: int = 8) -> void:
	ensure_materials(geo)
	if not (geo["mats"] as Dictionary).has(mat):
		return
	var tmp := SurfaceTool.new()
	tmp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := Vector3(0.0, 0.0, front)
	var c := Vector3(x, cy, z)
	for i in segments:
		var a0 := PI * float(i) / float(segments)
		var a1 := PI * float(i + 1) / float(segments)
		var p0 := Vector3(x + cos(a0) * half_w, cy + sin(a0) * rise, z)
		var p1 := Vector3(x + cos(a1) * half_w, cy + sin(a1) * rise, z)
		# Лицевая сторона (front > 0) смотрит в +Z: для неё порядок вершин обратный.
		var tri: Array = [c, p0, p1] if front < 0.0 else [c, p1, p0]
		for v: Vector3 in tri:
			tmp.set_normal(n)
			tmp.set_uv(Vector2((v.x - x) / maxf(half_w, 0.001), (v.y - cy) / maxf(rise, 0.001)))
			tmp.add_vertex(v)
	var mesh := tmp.commit()
	# Отдельным доп-мешем: append_from нестандартной сетки в общий SurfaceTool
	# после примитивов не рисуется (проверено в редакторе: веер арки пропадал).
	(geo["extra"] as Array).append({"mesh": mesh, "mat": mat})


## Дверь на фасаде: полотно, косяки, порог-ступень, ручка; canopy — козырёк.
## arch = true — арочное завершение (веер полотна, клинчатый архивольт и замок).
static func door_front(geo: Dictionary, x: float, z: float, front: float,
		w: float = 1.0, h: float = 2.0, door_mat: String = "door_brown",
		trim: String = "stone", canopy: bool = true, step: bool = true,
		arch: bool = false) -> void:
	var fz := z + front * 0.04
	box(geo, door_mat, Vector3(x, h * 0.5 + 0.06, fz), Vector3(w, h, 0.10))
	# Филенки двери и латунная ручка.
	box(geo, "wood_dark", Vector3(x, h * 0.60, fz + front * 0.055), Vector3(w * 0.62, h * 0.26, 0.03))
	box(geo, "wood_dark", Vector3(x, h * 0.28, fz + front * 0.055), Vector3(w * 0.62, h * 0.24, 0.03))
	ball(geo, "brass", Vector3(x + w * 0.30, h * 0.46, fz + front * 0.08), Vector3(0.045, 0.045, 0.045))
	var canopy_y := h + 0.42
	if arch:
		var spring := h + 0.06
		var rise := w * 0.28
		var band := 0.13
		arch_fan(geo, door_mat, x, spring, fz + front * 0.05, front, w * 0.5, rise, 8)
		arch_voussoirs(geo, trim, x, spring, fz, front, w * 0.5, rise, band, 0.16, 7, true)
		for side: float in [-1.0, 1.0]:
			box(geo, trim, Vector3(x + side * (w * 0.5 + 0.07), spring * 0.5, fz + front * 0.02),
				Vector3(0.14, spring, 0.18))
		canopy_y = spring + rise + band + 0.08
	else:
		for side: float in [-1.0, 1.0]:
			box(geo, trim, Vector3(x + side * (w * 0.5 + 0.07), h * 0.5 + 0.12, fz + front * 0.02),
				Vector3(0.14, h + 0.24, 0.18))
		box(geo, trim, Vector3(x, h + 0.16, fz + front * 0.02), Vector3(w + 0.36, 0.16, 0.20))
	if step:
		box(geo, "stone", Vector3(x, 0.10, z + front * 0.42), Vector3(w + 0.50, 0.20, 0.72))
	if canopy:
		box(geo, "roof_brown", Vector3(x, canopy_y, z + front * 0.42), Vector3(w + 0.70, 0.08, 0.86),
			Vector3(front * 0.20, 0.0, 0.0))
		# Два деревянных кронштейна: от стены к настилу козырька (вне арки).
		var bx_off := w * 0.5 + (0.27 if arch else 0.20)
		for side: float in [-1.0, 1.0]:
			put(geo, "wood_dark", Vector3(x + side * bx_off, canopy_y - 0.20, z + front * 0.21),
				Vector3(0.07, 0.56, 0.07), Vector3(front * 0.75, 0.0, 0.0), "box")


## Полосатый навес-маркиза над витриной/крыльцом.
static func awning(geo: Dictionary, x: float, y: float, z: float, front: float,
		w: float, mat: String, stripes: int = 5, depth: float = 0.95) -> void:
	var z_out := z + front * depth
	var tilt := front * 0.30
	var stripe_w := w / float(maxi(stripes, 1))
	for i in stripes:
		var smat := mat if i % 2 == 0 else "cream"
		var sx := x - w * 0.5 + stripe_w * (float(i) + 0.5)
		box(geo, smat, Vector3(sx, y - 0.14, z + front * depth * 0.5),
			Vector3(stripe_w + 0.005, 0.06, depth * 1.06), Vector3(tilt, 0.0, 0.0))
		box(geo, smat, Vector3(sx, y - 0.30, z_out), Vector3(stripe_w + 0.005, 0.24, 0.05))
	box(geo, "metal", Vector3(x, y - 0.40, z_out), Vector3(w + 0.06, 0.035, 0.035))


## Балкон с перилами (front — сторона фасада) на двух кронштейнах-подкосах.
static func balcony(geo: Dictionary, x: float, y: float, z: float, front: float,
		w: float, depth: float = 0.85, rail_mat: String = "iron", deck_mat: String = "wood") -> void:
	box(geo, deck_mat, Vector3(x, y, z + front * depth * 0.5), Vector3(w, 0.10, depth))
	# Кронштейны под настилом: от стены к передней трети балкона.
	for side: float in [-1.0, 1.0]:
		var bx := x + side * (w * 0.5 - 0.24)
		put(geo, rail_mat, Vector3(bx, y - 0.325, z + front * depth * 0.31),
			Vector3(0.06, sqrt(0.45 * 0.45 + depth * depth * 0.62 * 0.62), 0.06),
			Vector3(front * atan2(depth * 0.62, 0.45), 0.0, 0.0), "box")
	box(geo, rail_mat, Vector3(x, y + 0.92, z + front * (depth - 0.04)), Vector3(w, 0.06, 0.06))
	for side: float in [-1.0, 1.0]:
		box(geo, rail_mat, Vector3(x + side * w * 0.5, y + 0.50, z + front * (depth - 0.04)),
			Vector3(0.06, 0.90, 0.06))
		box(geo, rail_mat, Vector3(x + side * w * 0.5, y + 0.92, z + front * depth * 0.5),
			Vector3(0.06, 0.06, depth))
	for i in 5:
		var bx := x - w * 0.5 + w * float(i) / 4.0
		box(geo, rail_mat, Vector3(bx, y + 0.50, z + front * (depth - 0.04)),
			Vector3(0.035, 0.84, 0.035))


## Крыльцо с навесом на столбах и ступенькой.
static func porch(geo: Dictionary, x: float, z: float, front: float, w: float,
		depth: float = 1.5, roof_mat: String = "roof_brown", post_mat: String = "wood",
		deck_mat: String = "wood_light", roof_y: float = 2.55) -> void:
	box(geo, deck_mat, Vector3(x, 0.16, z + front * depth * 0.5), Vector3(w, 0.28, depth))
	box(geo, "wood_dark", Vector3(x, 0.08, z + front * (depth + 0.22)), Vector3(w * 0.72, 0.16, 0.42))
	for side: float in [-1.0, 1.0]:
		box(geo, post_mat, Vector3(x + side * (w * 0.5 - 0.10), roof_y * 0.5 + 0.14, z + front * (depth - 0.12)),
			Vector3(0.12, roof_y, 0.12))
	box(geo, roof_mat, Vector3(x, roof_y + 0.12, z + front * depth * 0.5), Vector3(w + 0.45, 0.10, depth + 0.45),
		Vector3(front * 0.18, 0.0, 0.0))


## Фонарь на кронштейне у двери.
static func lantern(geo: Dictionary, x: float, y: float, z: float, front: float) -> void:
	box(geo, "metal", Vector3(x, y + 0.22, z + front * 0.08), Vector3(0.06, 0.06, 0.22))
	box(geo, "lamp", Vector3(x, y, z + front * 0.20), Vector3(0.17, 0.24, 0.17))
	cone(geo, "metal", Vector3(x, y + 0.20, z + front * 0.20), 0.16, 0.14)


## Финальная сборка: один MeshInstance3D на материал под узлом-держателем.
static func finish(geo: Dictionary, parent: Node, node_name: String) -> Node3D:
	var holder := Node3D.new()
	holder.name = node_name
	parent.add_child(holder)
	var mats: Dictionary = geo["mats"]
	var tools: Dictionary = geo["tools"]
	for key in tools:
		var tool: SurfaceTool = tools[key]
		tool.set_material(mats[key])
		var instance := MeshInstance3D.new()
		instance.name = String(key).to_pascal_case()
		instance.mesh = tool.commit()
		holder.add_child(instance)
	var index := 0
	for extra: Dictionary in geo["extra"]:
		index += 1
		var mi := MeshInstance3D.new()
		mi.name = "Extra%02d" % index
		mi.mesh = extra["mesh"]
		mi.material_override = mats[extra["mat"]]
		holder.add_child(mi)
	return holder
