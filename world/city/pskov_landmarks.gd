extends RefCounted
## Псковские ориентиры компактного центра города (Empire of Kvass):
## Поганкины палаты (Некрасова, 5), Двор Постникова (Олега Кошевого, 2),
## церковь Василия на Горке (Октябрьский пр., 5, 1337), ПсковГУ (Ленина, 2),
## Дом Советов (Некрасова, 23) и памятник княгине Ольге (Детский парк).
## Геометрия — в общий батч по материалам (узел CityPskov), как дома города.
## build(geo) возвращает список коллайдеров {name, pos, size}.

const Kit := preload("res://world/city/house_kit.gd")
const P := preload("res://world/city/houses/house_parts.gd")


## Дополнительные материалы сверх палитры домов (купол, оранжевая черепица, бронза).
static func _extra(geo: Dictionary, key: String, color: Color, roughness: float = 0.7,
		metallic: float = 0.0) -> void:
	var mats: Dictionary = geo["mats"]
	if mats.has(key):
		return
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	m.metallic_specular = 0.45 if metallic > 0.0 else 0.14
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if key == "tile_orange":
		Kit.apply_pattern(m, "roof", 1.35)
	elif key == "dome":
		m.metallic = 0.35
		m.roughness = 0.55
		m.metallic_specular = 0.45
	mats[key] = m


static func build(geo: Dictionary) -> Array:
	Kit.ensure_materials(geo)
	_extra(geo, "dome", Color(0.56, 0.58, 0.61), 0.38, 0.5)
	_extra(geo, "tile_orange", Color(0.76, 0.40, 0.20), 0.85)
	_extra(geo, "bronze", Color(0.27, 0.20, 0.12), 0.42, 0.55)
	_extra(geo, "gold", Color(0.85, 0.68, 0.30), 0.3, 0.8)
	var out: Array = []
	out.append(_pogankiny(geo))
	out.append(_postnikov(geo))
	out.append(_vasily_church(geo))
	out.append(_pskovgu(geo))
	out.append(_sovetov(geo))
	out.append(_olga(geo))
	return out


## A. Поганкины палаты: белокаменные палаты XVII в. с тёплой серо-белой
## штукатуркой, графитовыми вальмовыми кровлями со слуховыми печурками,
## мелкими окнами с каменными наличниками, решётками и тёмными ставнями,
## поребриком под ступенчатым карнизом, крыльцом-всходами с аркадой, щипцом
## и пристроенным рундуком под шатром.
static func _pogankiny(geo: Dictionary) -> Dictionary:
	var wall := "wall_white"
	_extra(geo, wall, Color(0.74, 0.72, 0.67), 0.9)
	Kit.apply_pattern(geo["mats"][wall], "plaster", 2.0)
	var trim := "stone_dark"
	var roof := "roof_graph"
	_extra(geo, roof, Color(0.12, 0.12, 0.125), 0.8)
	Kit.apply_pattern(geo["mats"][roof], "roof", 1.35)
	# Вальмовая кровля с коньком вдоль X; ridge = 0 — шатёр-пирамида (трубы, рундук).
	var hip := func(x: float, z: float, w: float, d: float, y0: float, rh: float, ridge: float, ov: float) -> void:
		var hw := w * 0.5 + ov
		var hd := d * 0.5 + ov
		var a := Vector3(x - hw, y0, z - hd)
		var b := Vector3(x + hw, y0, z - hd)
		var c := Vector3(x + hw, y0, z + hd)
		var e := Vector3(x - hw, y0, z + hd)
		var r2 := Vector3(x + ridge * 0.5, y0 + rh, z)
		var tris: Array = [[a, b, r2], [b, c, r2], [c, e, r2], [e, a, r2]]
		if ridge > 0.05:
			var r1 := Vector3(x - ridge * 0.5, y0 + rh, z)
			tris = [[a, b, r2], [a, r2, r1], [b, c, r2], [c, e, r1], [c, r1, r2], [e, a, r1]]
		var tmp := SurfaceTool.new()
		tmp.begin(Mesh.PRIMITIVE_TRIANGLES)
		for tri in tris:
			for v: Vector3 in tri:
				tmp.set_uv(Vector2(v.x, v.z))
				tmp.add_vertex(v)
		tmp.generate_normals()
		(geo["extra"] as Array).append({"mesh": tmp.commit(), "mat": roof})
	# Слуховые печурки на скатах: белый объём, тёмный щипец, заслонка и доска-очелье.
	# zc — центр, yf — высота ската у передней грани, em — выступ над скатом, side — сторона (±Z).
	var dormer := func(x: float, zc: float, dp: float, yf: float, w: float, side: float, em: float) -> void:
		var top := yf + em
		var hh := em + 0.10
		Kit.box(geo, wall, Vector3(x, top - hh * 0.5, zc), Vector3(w, hh, dp))
		Kit.prism(geo, roof, Vector3(x, top + 0.15, zc), Vector3(w + 0.36, 0.42, dp + 0.26))
		Kit.box(geo, "wood_dark", Vector3(x, top - 0.22, zc + side * (dp * 0.5 + 0.02)),
			Vector3(w * 0.46, 0.34, 0.06))
		Kit.box(geo, trim, Vector3(x, top - 0.02, zc + side * (dp * 0.5 + 0.03)),
			Vector3(w * 0.68, 0.07, 0.10))
	# Два объёма: главный западный и меньший восточный, каждый под своей кровлей.
	for v in [[126.5, 47.5, 10.0, 9.0, 6.7, 2.5, 3.2], [134.1, 45.9, 5.2, 7.4, 5.4, 1.9, 1.6]]:
		var vx: float = v[0]
		var vz: float = v[1]
		var vw: float = v[2]
		var vd: float = v[3]
		var vh: float = v[4]
		P.base(geo, vx, vz, vw, vd, wall, vh)
		P.band(geo, trim, vx, vz, vw, vd, 0.56, 0.12)
		P.band(geo, trim, vx, vz, vw, vd, vh * 0.5 + 0.25, 0.10)
		Kit.box(geo, trim, Vector3(vx, vh - 0.08, vz), Vector3(vw + 0.20, 0.16, vd + 0.20))
		Kit.box(geo, wall, Vector3(vx, vh - 0.22, vz), Vector3(vw + 0.14, 0.14, vd + 0.14))
		hip.call(vx, vz, vw, vd, vh, float(v[5]), float(v[6]), 0.32)
		# Угловые лопатки — светлые выступы, читаемые по тени.
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				Kit.box(geo, wall, Vector3(vx + sx * (vw * 0.5 - 0.16), 0.42 + (vh - 0.42) * 0.5,
					vz + sz * (vd * 0.5 + 0.04)), Vector3(0.46, vh - 0.42, 0.10))
				Kit.box(geo, wall, Vector3(vx + sx * (vw * 0.5 + 0.04), 0.42 + (vh - 0.42) * 0.5,
					vz + sz * (vd * 0.5 - 0.16)), Vector3(0.10, vh - 0.42, 0.46))
	# Печурки на скатах: две на главном объёме (спереди и сзади), по одной на восточном.
	for dx: float in [124.3, 128.7]:
		dormer.call(dx, 50.10, 1.20, 7.540, 1.30, 1.0, 0.60)
	for dx: float in [124.4, 128.6]:
		dormer.call(dx, 44.90, 1.20, 7.540, 1.30, -1.0, 0.60)
	dormer.call(134.1, 48.05, 1.10, 6.024, 1.00, 1.0, 0.50)
	dormer.call(134.1, 43.75, 1.10, 6.024, 1.00, -1.0, 0.50)
	# Поребрик-зубчики под карнизами обоих объёмов (уличный и дворовый фасады)
	# и железные связи-накладки на поясе.
	for i in 17:
		var tx := 121.95 + 0.57 * float(i)
		Kit.box(geo, trim, Vector3(tx, 6.30, 52.03), Vector3(0.28, 0.14, 0.10))
		Kit.box(geo, trim, Vector3(tx, 6.30, 42.97), Vector3(0.28, 0.14, 0.10))
	for i in 9:
		var tx := 131.85 + 0.57 * float(i)
		Kit.box(geo, trim, Vector3(tx, 5.00, 49.63), Vector3(0.28, 0.14, 0.10))
		Kit.box(geo, trim, Vector3(tx, 5.00, 42.17), Vector3(0.28, 0.14, 0.10))
	for ix: float in [123.6, 127.55, 129.5]:
		Kit.box(geo, "iron", Vector3(ix, 3.60, 52.06), Vector3(0.18, 0.18, 0.06))
	# Главный объём, фасад к площади (+Z): верхний ярус окон со ставнями, нижний — с решётками.
	P.rows(geo, [122.7, 124.5, 126.5, 128.6, 130.4], [5.15], 52.0, 1.0, 0.62, 0.92, trim, "wood_dark")
	P.windows_at(geo, [122.7, 130.4], 1.95, 52.0, 1.0, 0.58, 0.80, trim)
	for wx: float in [122.7, 130.4]:
		for bx: float in [-0.17, 0.0, 0.17]:
			Kit.box(geo, "iron", Vector3(wx + bx, 1.95, 52.135), Vector3(0.035, 0.84, 0.04))
	# Дворовый фасад главного объёма (-Z): окна и арочная дверь с козырьком.
	P.rows(geo, [122.8, 124.6, 126.5, 128.4, 130.2], [5.15], 43.0, -1.0, 0.62, 0.92, trim, "wood_dark")
	P.windows_at(geo, [123.0, 125.0, 128.0, 130.0], 1.95, 43.0, -1.0, 0.58, 0.80, trim)
	Kit.door_front(geo, 126.5, 43.0, -1.0, 1.05, 1.95, "wood_dark", trim, true, true, true)
	# Восточный объём: фасады +Z и -Z.
	P.rows(geo, [133.05, 135.15], [4.25], 49.6, 1.0, 0.60, 0.88, trim, "wood_dark")
	P.rows(geo, [133.05, 135.15], [1.95], 49.6, 1.0, 0.56, 0.78, trim)
	for wx: float in [133.05, 135.15]:
		for bx: float in [-0.16, 0.0, 0.16]:
			Kit.box(geo, "iron", Vector3(wx + bx, 1.95, 49.735), Vector3(0.035, 0.82, 0.04))
	P.rows(geo, [133.05, 135.15], [4.25], 42.2, -1.0, 0.60, 0.88, trim, "wood_dark")
	P.rows(geo, [133.05, 135.15], [1.95], 42.2, -1.0, 0.56, 0.78, trim)
	# Торцы: западный главного объёма и восточный восточного.
	P.rows_side(geo, 121.5, [44.7, 47.5, 50.3], [5.15], -1.0, 0.62, 0.92, trim, "wood_dark")
	P.side_windows(geo, 121.5, [44.7, 47.5, 50.3], 1.95, -1.0, 0.58, 0.80, trim)
	P.rows_side(geo, 136.7, [43.5, 45.9, 48.3], [4.25], 1.0, 0.60, 0.88, trim, "wood_dark")
	P.side_windows(geo, 136.7, [43.5, 45.9, 48.3], 1.95, 1.0, 0.56, 0.78, trim)
	# Побеленные трубы с шатровыми колпаками.
	for ch in [[123.5, 7.75, 46.2, 1.75], [129.5, 7.75, 48.8, 1.75], [134.3, 6.3, 45.2, 1.7]]:
		var chx: float = ch[0]
		var chy: float = ch[1]
		var chz: float = ch[2]
		var chh: float = ch[3]
		Kit.box(geo, wall, Vector3(chx, chy + chh * 0.5, chz), Vector3(0.48, chh, 0.48))
		Kit.box(geo, trim, Vector3(chx, chy + chh - 0.05, chz), Vector3(0.60, 0.10, 0.60))
		hip.call(chx, chz, 0.46, 0.46, chy + chh, 0.32, 0.0, 0.10)
	# Крыльцо-рундук на +Z: каменный низ, белая аркада с двумя арками, щипец
	# с графитовой кровлей и пристроенный справа рундук под шатром.
	var px0 := 125.2
	Kit.box(geo, "stone_dark", Vector3(px0, 0.15, 53.0), Vector3(3.6, 0.30, 2.2))
	Kit.box(geo, trim, Vector3(px0, 0.31, 53.0), Vector3(3.5, 0.05, 2.1))
	# Всходы: две ступени перед площадкой и каменные тумбы-парапеты по краям.
	Kit.box(geo, trim, Vector3(px0, 0.13, 54.16), Vector3(3.4, 0.14, 0.28))
	Kit.box(geo, trim, Vector3(px0, 0.06, 54.35), Vector3(3.1, 0.12, 0.26))
	for sx: float in [-1.0, 1.0]:
		Kit.box(geo, wall, Vector3(px0 + sx * 1.72, 0.36, 54.02), Vector3(0.28, 0.72, 0.66))
		Kit.box(geo, trim, Vector3(px0 + sx * 1.72, 0.75, 54.02), Vector3(0.36, 0.08, 0.74))
	for px: float in [-1.55, 0.0, 1.55]:
		Kit.box(geo, wall, Vector3(px0 + px, 1.24, 53.62), Vector3(0.52, 1.88, 0.44))
		Kit.box(geo, trim, Vector3(px0 + px, 0.42, 53.62), Vector3(0.64, 0.22, 0.56))
		Kit.box(geo, trim, Vector3(px0 + px, 2.14, 53.62), Vector3(0.64, 0.14, 0.56))
	for sx: float in [-1.0, 1.0]:
		Kit.box(geo, wall, Vector3(px0 + sx * 1.58, 1.24, 52.85), Vector3(0.36, 1.88, 1.55))
	# Две арки: слева дубовая дверь, справа тёмный проход.
	for ax: float in [px0 - 0.78, px0 + 0.78]:
		var open_mat := "wood_dark" if ax < px0 else "iron"
		Kit.box(geo, open_mat, Vector3(ax, 1.0, 53.36), Vector3(0.98, 1.40, 0.05))
		Kit.arch_fan(geo, open_mat, ax, 1.64, 53.39, 1.0, 0.49, 0.34, 6)
		Kit.arch_voussoirs(geo, trim, ax, 1.64, 53.68, 1.0, 0.49, 0.34, 0.15, 0.18, 5, true)
	Kit.box(geo, "wood", Vector3(px0 - 0.78, 1.0, 53.40), Vector3(0.84, 1.36, 0.07))
	Kit.box(geo, "wood_dark", Vector3(px0 - 0.78, 0.66, 53.445), Vector3(0.86, 0.09, 0.04))
	Kit.box(geo, "wood_dark", Vector3(px0 - 0.78, 1.34, 53.445), Vector3(0.86, 0.09, 0.04))
	Kit.ball(geo, "brass", Vector3(px0 - 0.48, 1.02, 53.47), Vector3(0.05, 0.05, 0.05))
	# Карниз, белый щипец с нишкой и графитовая кровля.
	Kit.box(geo, trim, Vector3(px0, 2.21, 53.36), Vector3(3.56, 0.16, 1.02))
	Kit.prism(geo, wall, Vector3(px0, 2.85, 53.78), Vector3(3.44, 1.16, 0.14))
	Kit.prism(geo, roof, Vector3(px0, 2.92, 52.95), Vector3(3.74, 1.36, 1.75))
	Kit.box(geo, trim, Vector3(px0, 2.80, 53.86), Vector3(0.42, 0.46, 0.05))
	Kit.box(geo, "glass", Vector3(px0, 2.80, 53.885), Vector3(0.26, 0.30, 0.03))
	# Рундук справа от аркады.
	var rx := 127.95
	Kit.box(geo, "stone_dark", Vector3(rx, 0.16, 53.0), Vector3(1.86, 0.32, 2.0))
	Kit.box(geo, wall, Vector3(rx, 1.83, 53.0), Vector3(1.7, 3.02, 1.95))
	Kit.box(geo, trim, Vector3(rx, 3.36, 53.0), Vector3(1.86, 0.14, 2.12))
	hip.call(rx, 53.0, 1.7, 1.95, 3.42, 0.72, 0.5, 0.14)
	Kit.box(geo, "iron", Vector3(rx, 2.06, 53.97), Vector3(0.72, 1.36, 0.06))
	Kit.arch_fan(geo, "iron", rx, 2.74, 54.0, 1.0, 0.36, 0.32, 6)
	Kit.arch_voussoirs(geo, trim, rx, 2.74, 53.97, 1.0, 0.37, 0.33, 0.14, 0.14, 5, true)
	Kit.box(geo, trim, Vector3(rx, 1.32, 54.0), Vector3(0.90, 0.12, 0.16))
	Kit.box(geo, trim, Vector3(rx, 0.10, 54.14), Vector3(1.5, 0.20, 0.26))
	return {"name": "Pogankiny", "pos": Vector3(129.1, 4.91, 48.19), "size": Vector3(15.88, 9.82, 12.66)}


## B. Двор Постникова: белокаменные палаты с ярко-терракотовыми черепичными
## кровлями с коньковыми брусьями и слуховыми окнами, выпусками-кронштейнами
## под свесами, зелёными ставнями, белыми трубами с черепичными колпаками и
## флюгерами; ворота с архивольтом, замком, боковым киотом и щипцом под черепицей.
static func _postnikov(geo: Dictionary) -> Dictionary:
	var wall := "wall_white"
	_extra(geo, wall, Color(0.74, 0.72, 0.67), 0.9)
	Kit.apply_pattern(geo["mats"][wall], "plaster", 2.0)
	var trim := "white_trim"
	var stone := "stone"
	var roof := "tile_terra"
	_extra(geo, roof, Color(0.50, 0.235, 0.125), 0.85)
	Kit.apply_pattern(geo["mats"][roof], "roof", 1.35)
	var shut := "shutter_green"
	# Вальмовая кровля западного объёма (конёк вдоль X) и шатровые колпаки труб.
	var hip := func(x: float, z: float, w: float, d: float, y0: float, rh: float, ridge: float, ov: float) -> void:
		var hw := w * 0.5 + ov
		var hd := d * 0.5 + ov
		var a := Vector3(x - hw, y0, z - hd)
		var b := Vector3(x + hw, y0, z - hd)
		var c := Vector3(x + hw, y0, z + hd)
		var e := Vector3(x - hw, y0, z + hd)
		var r2 := Vector3(x + ridge * 0.5, y0 + rh, z)
		var tris: Array = [[a, b, r2], [b, c, r2], [c, e, r2], [e, a, r2]]
		if ridge > 0.05:
			var r1 := Vector3(x - ridge * 0.5, y0 + rh, z)
			tris = [[a, b, r2], [a, r2, r1], [b, c, r2], [c, e, r1], [c, r1, r2], [e, a, r1]]
		var tmp := SurfaceTool.new()
		tmp.begin(Mesh.PRIMITIVE_TRIANGLES)
		for tri in tris:
			for v: Vector3 in tri:
				tmp.set_uv(Vector2(v.x, v.z))
				tmp.add_vertex(v)
		tmp.generate_normals()
		(geo["extra"] as Array).append({"mesh": tmp.commit(), "mat": roof})
		# Коньковый брус из той же черепицы: читается по тени.
		if ridge > 0.05:
			Kit.box(geo, roof, Vector3(x, y0 + rh + 0.04, z), Vector3(ridge + 0.20, 0.10, 0.18))
	# Слуховое окно на черепичном скате: белый объём, черепичный щипец, окно в белой раме.
	# zc — центр, yf — высота ската у передней грани, em — выступ над скатом, side — сторона (±Z).
	var dormer := func(x: float, zc: float, dp: float, yf: float, w: float, side: float, em: float) -> void:
		var top := yf + em
		var hh := em + 0.10
		Kit.box(geo, wall, Vector3(x, top - hh * 0.5, zc), Vector3(w, hh, dp))
		Kit.prism(geo, roof, Vector3(x, top + 0.15, zc), Vector3(w + 0.38, 0.42, dp + 0.26))
		Kit.box(geo, "glass", Vector3(x, top - 0.20, zc + side * (dp * 0.5 + 0.02)),
			Vector3(w * 0.42, 0.38, 0.06))
		Kit.box(geo, trim, Vector3(x, top - 0.02, zc + side * (dp * 0.5 + 0.03)),
			Vector3(w * 0.70, 0.08, 0.10))
		for sx: float in [-1.0, 1.0]:
			Kit.box(geo, trim, Vector3(x + sx * w * 0.26, top - 0.20, zc + side * (dp * 0.5 + 0.03)),
				Vector3(0.07, 0.40, 0.08))
	# Западный объём (главные палаты): вальмовая черепичная кровля.
	var wx := 246.8
	var wz := 44.0
	P.base(geo, wx, wz, 8.2, 6.0, wall, 6.6)
	P.band(geo, stone, wx, wz, 8.2, 6.0, 0.58, 0.12)
	P.band(geo, stone, wx, wz, 8.2, 6.0, 3.45, 0.12)
	Kit.box(geo, stone, Vector3(wx, 6.52, wz), Vector3(8.4, 0.16, 6.2))
	Kit.box(geo, wall, Vector3(wx, 6.36, wz), Vector3(8.28, 0.12, 6.08))
	hip.call(wx, wz, 8.2, 6.0, 6.6, 2.6, 2.4, 0.42)
	dormer.call(245.7, 46.15, 1.0, 7.185, 1.15, 1.0, 0.62)
	dormer.call(248.3, 41.85, 1.0, 7.185, 1.15, -1.0, 0.62)
	# Восточный объём: крутой щипец на улицу, конёк вдоль Z.
	var ex := 255.2
	var ez := 43.9
	P.base(geo, ex, ez, 4.0, 6.4, wall, 6.5)
	P.band(geo, stone, ex, ez, 4.0, 6.4, 0.58, 0.12)
	P.band(geo, stone, ex, ez, 4.0, 6.4, 3.35, 0.12)
	Kit.box(geo, stone, Vector3(ex, 6.42, ez), Vector3(4.2, 0.16, 6.6))
	Kit.box(geo, wall, Vector3(ex, 6.26, ez), Vector3(4.08, 0.12, 6.48))
	# Кровля и белые щипцы: треугольник стены чуть впереди торца кровли, по краям — черепица.
	Kit.prism(geo, roof, Vector3(ex, 8.0, ez), Vector3(4.72, 3.0, 6.4))
	Kit.box(geo, roof, Vector3(ex, 9.54, ez), Vector3(0.18, 0.12, 6.5))
	Kit.prism(geo, wall, Vector3(ex, 7.97, 47.11), Vector3(3.96, 2.94, 0.10))
	Kit.prism(geo, wall, Vector3(ex, 7.97, 40.69), Vector3(3.96, 2.94, 0.10))
	# Флюгер на коньке восточного щипца.
	Kit.box(geo, "iron", Vector3(ex, 9.86, 47.06), Vector3(0.05, 0.62, 0.05))
	Kit.box(geo, "iron", Vector3(ex + 0.14, 10.08, 47.06), Vector3(0.34, 0.05, 0.03))
	# Выпуски-кронштейны под свесами кровли (тёмные торцы брёвен).
	for i in 16:
		var rx := 242.55 + 0.58 * float(i)
		Kit.box(geo, "wood_dark", Vector3(rx, 6.53, 47.30), Vector3(0.10, 0.14, 0.24))
		Kit.box(geo, "wood_dark", Vector3(rx, 6.53, 40.70), Vector3(0.10, 0.14, 0.24))
	for i in 11:
		var rz := 40.95 + 0.58 * float(i)
		Kit.box(geo, "wood_dark", Vector3(252.96, 6.43, rz), Vector3(0.24, 0.14, 0.10))
		Kit.box(geo, "wood_dark", Vector3(257.44, 6.43, rz), Vector3(0.24, 0.14, 0.10))
	# Угловые лопатки (белые, читаются по тени) для обоих объёмов.
	for v in [[wx, wz, 8.2, 6.0, 6.6], [ex, ez, 4.0, 6.4, 6.5]]:
		var vx: float = v[0]
		var vz: float = v[1]
		var vw: float = v[2]
		var vd: float = v[3]
		var vh: float = v[4]
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				Kit.box(geo, wall, Vector3(vx + sx * (vw * 0.5 - 0.16), 0.42 + (vh - 0.42) * 0.5,
					vz + sz * (vd * 0.5 + 0.04)), Vector3(0.46, vh - 0.42, 0.10))
				Kit.box(geo, wall, Vector3(vx + sx * (vw * 0.5 + 0.04), 0.42 + (vh - 0.42) * 0.5,
					vz + sz * (vd * 0.5 - 0.16)), Vector3(0.10, vh - 0.42, 0.46))
	# Западный объём: окна с зелёными ставнями на трёх фасадах.
	var wxs := [243.75, 245.275, 246.8, 248.325, 249.85]
	P.rows(geo, wxs, [4.85], 47.0, 1.0, 0.60, 0.96, trim, shut)
	P.rows(geo, wxs, [1.90], 47.0, 1.0, 0.60, 1.02, trim, shut)
	P.rows(geo, [244.2, 245.93, 247.67, 249.4], [4.85, 1.90], 41.0, -1.0, 0.60, 0.96, trim, shut)
	P.rows_side(geo, 242.7, [42.4, 44.0, 45.6], [4.85, 1.90], -1.0, 0.60, 0.96, trim, shut)
	# Восточный объём: щипцовый фасад, окна на всех сторонах и в щипце.
	var exs := [254.3, 256.1]
	P.rows(geo, exs, [4.75, 1.90], 47.1, 1.0, 0.62, 0.98, trim, shut)
	P.rows(geo, [ex], [7.95], 47.1, 1.0, 0.42, 0.60, trim)
	P.rows(geo, exs, [4.75], 40.7, -1.0, 0.62, 0.98, trim, shut)
	P.rows(geo, [ex], [7.95], 40.7, -1.0, 0.42, 0.60, trim)
	P.rows_side(geo, 253.2, [42.4, 45.0], [4.75, 1.90], -1.0, 0.62, 0.98, trim, shut)
	P.rows_side(geo, 257.2, [42.3, 45.1], [4.75, 1.90], 1.0, 0.62, 0.98, trim, shut)
	# Побеленные трубы с черепичными колпаками и железными флюгерами.
	for ch in [[245.75, 8.65, 44.0, 1.45], [246.85, 8.65, 44.0, 1.45], [247.95, 8.65, 44.0, 1.45],
			[ex, 8.65, 41.6, 1.50]]:
		var chx: float = ch[0]
		var chy: float = ch[1]
		var chz: float = ch[2]
		var chh: float = ch[3]
		Kit.box(geo, wall, Vector3(chx, chy + chh * 0.5, chz), Vector3(0.46, chh, 0.46))
		Kit.box(geo, trim, Vector3(chx, chy + chh + 0.02, chz), Vector3(0.56, 0.08, 0.56))
		hip.call(chx, chz, 0.44, 0.44, chy + chh + 0.04, 0.30, 0.0, 0.09)
		Kit.box(geo, "iron", Vector3(chx, chy + chh + 0.52, chz), Vector3(0.035, 0.40, 0.035))
		Kit.box(geo, "iron", Vector3(chx + 0.12, chy + chh + 0.65, chz), Vector3(0.26, 0.05, 0.03))
	# Въездные ворота между объёмами: белая стена, арочный проезд с каменным
	# архивольтом и замком, дубовые створки, сверху щипец под черепицей.
	var gx := 251.95
	Kit.box(geo, "stone_dark", Vector3(gx, 0.20, 46.75), Vector3(3.0, 0.40, 0.74))
	Kit.box(geo, wall, Vector3(gx, 1.98, 46.75), Vector3(2.9, 3.20, 0.64))
	Kit.box(geo, stone, Vector3(gx, 3.50, 46.75), Vector3(2.56, 0.14, 0.78))
	# Проём: тёмная ниша с веером, клинчатый каменный архивольт с замком и пилястры.
	Kit.box(geo, "wood_dark", Vector3(gx, 1.05, 47.075), Vector3(1.56, 2.12, 0.05))
	Kit.arch_fan(geo, "wood_dark", gx, 2.08, 47.105, 1.0, 0.78, 0.55, 8)
	Kit.arch_voussoirs(geo, "stone_dark", gx, 2.08, 47.07, 1.0, 0.80, 0.56, 0.20, 0.18, 9, true)
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, "stone_dark", Vector3(gx + side * 0.89, 1.04, 47.09), Vector3(0.20, 2.08, 0.14))
		Kit.box(geo, "stone_dark", Vector3(gx + side * 0.91, 2.13, 47.10), Vector3(0.30, 0.12, 0.20))
	# Дубовые створки с железными жиковинами и кольцами.
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, "wood_dark", Vector3(gx + side * 0.39, 1.05, 47.10), Vector3(0.76, 2.06, 0.07))
		for by: float in [0.55, 1.55]:
			Kit.box(geo, "wood", Vector3(gx + side * 0.39, by, 47.15), Vector3(0.78, 0.10, 0.05))
		Kit.ball(geo, "metal", Vector3(gx + side * 0.12, 1.12, 47.17), Vector3(0.06, 0.06, 0.04))
	Kit.box(geo, stone, Vector3(gx, 0.10, 47.42), Vector3(2.3, 0.20, 0.6))
	# Щипец над воротами: белый треугольник в обрамлении черепичной кровли,
	# в тимпане — небольшая ниша-киот с белой рамкой.
	Kit.prism(geo, roof, Vector3(gx, 4.20, 46.68), Vector3(3.0, 1.24, 0.94))
	Kit.prism(geo, wall, Vector3(gx, 4.103, 46.78), Vector3(2.60, 1.05, 0.84))
	Kit.box(geo, trim, Vector3(gx, 4.06, 47.21), Vector3(0.40, 0.48, 0.05))
	Kit.box(geo, "glass", Vector3(gx, 4.06, 47.24), Vector3(0.26, 0.34, 0.04))
	Kit.box(geo, trim, Vector3(gx, 3.78, 47.24), Vector3(0.50, 0.07, 0.10))
	Kit.ball(geo, trim, Vector3(gx, 4.76, 47.13), Vector3(0.09, 0.09, 0.09))
	# Задняя соединительная стена с калиткой под черепичным вальмом.
	Kit.box(geo, "stone_dark", Vector3(252.05, 0.20, 40.95), Vector3(2.6, 0.40, 0.62))
	Kit.box(geo, wall, Vector3(252.05, 1.82, 40.95), Vector3(2.5, 2.84, 0.5))
	Kit.put(geo, roof, Vector3(252.05, 3.42, 40.95), Vector3(0.78, 0.34, 2.7),
		Vector3(0.0, PI * 0.5, 0.0), "prism")
	Kit.box(geo, "wood_dark", Vector3(252.05, 1.25, 40.68), Vector3(0.95, 1.9, 0.06))
	Kit.box(geo, "wood", Vector3(252.05, 1.55, 40.645), Vector3(0.80, 0.10, 0.04))
	Kit.box(geo, "wood", Vector3(252.05, 0.90, 40.645), Vector3(0.80, 0.10, 0.04))
	Kit.box(geo, trim, Vector3(252.05, 2.26, 40.67), Vector3(1.22, 0.12, 0.10))
	Kit.box(geo, trim, Vector3(251.58, 1.25, 40.67), Vector3(0.12, 1.9, 0.10))
	Kit.box(geo, trim, Vector3(252.52, 1.25, 40.67), Vector3(0.12, 1.9, 0.10))
	return {"name": "Postnikov", "pos": Vector3(249.92, 5.435, 44.11), "size": Vector3(15.32, 10.87, 7.26)}


## C. Церковь Василия на Горке (1337): тёплый белый четверик с ярусом
## полукруглых кокошников-арок на поясе, тёмная луковичная глава на высоком
## барабане, вторая глава над приделом, три апсиды, крыльцо с зелёной кровлей,
## галерея и белая звонница с черепичным шатром и главкой.
static func _vasily_church(geo: Dictionary) -> Dictionary:
	var wall := "wall_white"
	_extra(geo, wall, Color(0.74, 0.72, 0.67), 0.9)
	Kit.apply_pattern(geo["mats"][wall], "plaster", 2.0)
	var dark := "dome_dark"
	_extra(geo, dark, Color(0.12, 0.12, 0.13), 0.5, 0.35)
	var trim := "white_trim"
	var stone := "stone_dark"
	var tile := "roof_brown"
	# Четверик с цоколем-плитой.
	P.base(geo, 176.5, 46.4, 5.6, 4.8, wall, 5.9, "", 0.0, 0.42, stone)
	Kit.hip_roof(geo, "roof_dark", 176.5, 46.4, 5.6, 4.8, 5.86, 1.65, 0.30)
	# Кокошники: ярус полукруглых арок на белом поясе-фризе по всем четырём фасадам.
	# Арка — половина цилиндра (ось по нормали фасада), её низ скрыт поясом.
	var arcs := func(c: Vector3, half: float, axis_x: bool) -> void:
		var rot := Vector3(0.0, 0.0, -PI * 0.5) if axis_x else Vector3(PI * 0.5, 0.0, 0.0)
		Kit.put(geo, wall, c, Vector3(half, 0.34, half), rot, "cyl")
	for sz: float in [-1.0, 1.0]:
		Kit.box(geo, wall, Vector3(176.5, 5.40, 46.4 + sz * 2.55), Vector3(5.64, 0.92, 0.32))
		for i in 4:
			arcs.call(Vector3(176.5 - 2.10 + 1.40 * float(i), 5.86, 46.4 + sz * 2.56), 0.70, false)
	for sx: float in [-1.0, 1.0]:
		Kit.box(geo, wall, Vector3(176.5 + sx * 2.95, 5.40, 46.4), Vector3(0.32, 0.92, 4.70))
		for i in 4:
			arcs.call(Vector3(176.5 + sx * 2.96, 5.86, 46.4 - 1.80 + 1.20 * float(i)), 0.60, true)
	# Три апсиды с востока под черепичными конхами с узкими окнами.
	for az: float in [45.0, 46.4, 47.8]:
		Kit.put(geo, stone, Vector3(179.6, 0.21, az), Vector3(1.06, 0.42, 1.06), Vector3.ZERO, "cyl8")
		Kit.cyl(geo, wall, Vector3(179.6, 2.26, az), 1.0, 3.68)
		Kit.cyl(geo, stone, Vector3(179.6, 4.04, az), 1.06, 0.12)
		Kit.cone(geo, tile, Vector3(179.6, 4.46, az), 1.16, 0.72)
	Kit.box(geo, "glass", Vector3(179.6, 2.55, 48.77), Vector3(0.24, 0.95, 0.10))
	Kit.box(geo, trim, Vector3(179.6, 3.10, 48.78), Vector3(0.40, 0.10, 0.12))
	Kit.box(geo, trim, Vector3(179.6, 2.02, 48.80), Vector3(0.46, 0.10, 0.18))
	Kit.box(geo, "glass", Vector3(179.6, 2.55, 44.03), Vector3(0.24, 0.95, 0.10))
	Kit.box(geo, trim, Vector3(179.6, 3.10, 44.02), Vector3(0.40, 0.10, 0.12))
	Kit.box(geo, trim, Vector3(179.6, 2.02, 44.00), Vector3(0.46, 0.10, 0.18))
	for sx: float in [-1.0, 1.0]:
		Kit.box(geo, trim, Vector3(179.6 + sx * 0.16, 2.55, 48.78), Vector3(0.10, 1.05, 0.12))
		Kit.box(geo, trim, Vector3(179.6 + sx * 0.16, 2.55, 44.02), Vector3(0.10, 1.05, 0.12))
	# Барабан с узкими окнами, каменным фризом и белым венцом.
	Kit.cyl(geo, wall, Vector3(176.5, 7.22, 46.4), 1.28, 2.46)
	Kit.cyl(geo, stone, Vector3(176.5, 8.14, 46.4), 1.33, 0.34)
	Kit.cyl(geo, trim, Vector3(176.5, 8.44, 46.4), 1.44, 0.16)
	for i in 6:
		var a := float(i) * PI / 3.0 + PI / 6.0
		var dir := Vector3(sin(a), 0.0, cos(a))
		Kit.box(geo, "glass", Vector3(176.5, 7.25, 46.4) + dir * 1.27, Vector3(0.22, 0.95, 0.10),
			Vector3(0.0, a, 0.0))
		Kit.box(geo, trim, Vector3(176.5, 7.82, 46.4) + dir * 1.29, Vector3(0.38, 0.10, 0.14),
			Vector3(0.0, a, 0.0))
	# Главная глава: тёмная луковица (две сферы + остриё), яблоко и крест.
	Kit.ball(geo, dark, Vector3(176.5, 9.45, 46.4), Vector3(1.52, 1.15, 1.52))
	Kit.ball(geo, dark, Vector3(176.5, 10.15, 46.4), Vector3(0.93, 1.22, 0.93))
	Kit.cone(geo, dark, Vector3(176.5, 11.65, 46.4), 0.32, 0.86)
	Kit.ball(geo, "gold", Vector3(176.5, 12.14, 46.4), Vector3(0.16, 0.16, 0.16))
	Kit.box(geo, "gold", Vector3(176.5, 12.78, 46.4), Vector3(0.065, 1.0, 0.065))
	Kit.box(geo, "gold", Vector3(176.5, 12.95, 46.4), Vector3(0.50, 0.065, 0.065))
	Kit.box(geo, "gold", Vector3(176.5, 12.74, 46.4), Vector3(0.26, 0.05, 0.05), Vector3(0.0, 0.0, 0.55))
	# Узкие окна четверика.
	P.rows(geo, [174.9, 178.1], [3.1], 48.8, 1.0, 0.34, 1.15, trim)
	P.rows(geo, [174.7, 176.4], [3.1], 44.0, -1.0, 0.34, 1.15, trim)
	P.side_windows(geo, 173.7, [45.3, 47.5], 3.1, -1.0, 0.34, 1.15, trim)
	# Крыльцо на +Z: каменная паперть, белые столбы, зелёная кровля с щипцом.
	Kit.box(geo, "stone_dark", Vector3(176.4, 0.16, 49.5), Vector3(3.5, 0.32, 1.45))
	Kit.box(geo, stone, Vector3(176.4, 0.08, 50.35), Vector3(2.4, 0.16, 0.5))
	for sx: float in [-1.0, 1.0]:
		Kit.box(geo, wall, Vector3(176.4 + sx * 1.55, 1.41, 50.0), Vector3(0.36, 2.18, 0.36))
		Kit.box(geo, stone, Vector3(176.4 + sx * 1.55, 0.41, 50.0), Vector3(0.46, 0.18, 0.46))
		Kit.box(geo, stone, Vector3(176.4 + sx * 1.55, 2.44, 50.0), Vector3(0.46, 0.12, 0.46))
		Kit.box(geo, wall, Vector3(176.4 + sx * 1.55, 0.83, 49.4), Vector3(0.26, 1.02, 1.25))
	Kit.prism(geo, "roof_green", Vector3(176.4, 2.98, 49.42), Vector3(3.7, 0.96, 2.0))
	Kit.prism(geo, wall, Vector3(176.4, 2.92, 50.40), Vector3(3.3, 0.84, 0.10))
	Kit.box(geo, trim, Vector3(176.4, 2.86, 50.47), Vector3(0.36, 0.40, 0.05))
	Kit.box(geo, "glass", Vector3(176.4, 2.86, 50.495), Vector3(0.22, 0.26, 0.03))
	# Арочный вход: тёмное полотно с веером, дубовые створки и белый архивольт.
	Kit.box(geo, "wood_dark", Vector3(176.4, 1.0, 48.83), Vector3(1.04, 1.94, 0.05))
	Kit.arch_fan(geo, "wood_dark", 176.4, 1.96, 48.85, 1.0, 0.52, 0.27, 6)
	Kit.arch_voussoirs(geo, trim, 176.4, 1.96, 48.81, 1.0, 0.54, 0.28, 0.11, 0.14, 5, true)
	for sx: float in [-1.0, 1.0]:
		Kit.box(geo, "wood", Vector3(176.4 + sx * 0.26, 0.99, 48.87), Vector3(0.50, 1.86, 0.05))
		Kit.box(geo, "wood_dark", Vector3(176.4 + sx * 0.26, 0.62, 48.905), Vector3(0.52, 0.09, 0.04))
		Kit.box(geo, "wood_dark", Vector3(176.4 + sx * 0.26, 1.42, 48.905), Vector3(0.52, 0.09, 0.04))
	# Галерея между звонницей и крыльцом: белая стенка с дверцей под односкатной кровлей.
	Kit.box(geo, stone, Vector3(174.1, 0.20, 48.9), Vector3(1.3, 0.40, 1.0))
	Kit.box(geo, wall, Vector3(174.1, 1.475, 48.9), Vector3(1.2, 2.15, 0.9))
	Kit.box(geo, tile, Vector3(174.1, 2.80, 48.92), Vector3(1.42, 0.10, 1.30), Vector3(0.26, 0.0, 0.0))
	Kit.box(geo, "wood_dark", Vector3(174.1, 1.16, 49.36), Vector3(0.66, 1.56, 0.05))
	Kit.box(geo, trim, Vector3(174.1, 1.98, 49.36), Vector3(0.82, 0.10, 0.08))
	Kit.box(geo, stone, Vector3(174.1, 0.08, 49.54), Vector3(0.92, 0.16, 0.36))
	# Звонница слева от крыльца: белый четверик, ярус звона с арками, главка.
	P.base(geo, 172.45, 48.1, 2.2, 2.2, wall, 3.6, "", 0.0, 0.42, stone)
	Kit.box(geo, stone, Vector3(172.45, 3.64, 48.1), Vector3(2.44, 0.14, 2.44))
	Kit.box(geo, wall, Vector3(172.45, 4.56, 48.1), Vector3(2.2, 1.72, 2.2))
	Kit.window_front(geo, 172.45, 2.30, 49.2, 1.0, 0.28, 0.95, trim)
	Kit.window_side(geo, 171.35, 2.30, 48.1, -1.0, 0.28, 0.95, trim)
	for sz: float in [-1.0, 1.0]:
		Kit.box(geo, "iron", Vector3(172.45, 4.35, 48.1 + sz * 1.10), Vector3(1.10, 1.30, 0.06))
		Kit.arch_fan(geo, "iron", 172.45, 5.0, 48.1 + sz * 1.135, sz, 0.54, 0.24, 6)
		Kit.arch_voussoirs(geo, stone, 172.45, 5.0, 48.1 + sz * 1.10, sz, 0.56, 0.25, 0.12, 0.14, 5, true)
	for sx: float in [-1.0, 1.0]:
		Kit.box(geo, "iron", Vector3(172.45 + sx * 1.10, 4.28, 48.1), Vector3(0.06, 1.16, 1.00))
		Kit.cyl(geo, "iron", Vector3(172.45 + sx * 1.09, 4.86, 48.1), 0.50, 0.08,
			Vector3(0.0, 0.0, PI * 0.5))
	Kit.box(geo, stone, Vector3(172.45, 5.48, 48.1), Vector3(2.44, 0.14, 2.44))
	Kit.box(geo, trim, Vector3(172.45, 5.61, 48.1), Vector3(2.58, 0.12, 2.58))
	# Черепичный шатёр над ярусом звона, низкий барабанчик и глава с крестом.
	Kit.hip_roof(geo, tile, 172.45, 48.1, 2.3, 2.3, 5.66, 0.66, 0.10)
	Kit.cyl(geo, wall, Vector3(172.45, 6.50, 48.1), 0.58, 1.10)
	Kit.put(geo, stone, Vector3(172.45, 7.00, 48.1), Vector3(0.64, 0.10, 0.64), Vector3.ZERO, "cyl8")
	Kit.ball(geo, dark, Vector3(172.45, 7.52, 48.1), Vector3(0.84, 0.64, 0.84))
	Kit.ball(geo, dark, Vector3(172.45, 7.94, 48.1), Vector3(0.52, 0.68, 0.52))
	Kit.cone(geo, dark, Vector3(172.45, 8.68, 48.1), 0.18, 0.48)
	Kit.ball(geo, "gold", Vector3(172.45, 8.98, 48.1), Vector3(0.09, 0.09, 0.09))
	Kit.box(geo, "gold", Vector3(172.45, 9.44, 48.1), Vector3(0.045, 0.76, 0.045))
	Kit.box(geo, "gold", Vector3(172.45, 9.56, 48.1), Vector3(0.30, 0.045, 0.045))
	# Придел на юго-восточном углу: малый объём под черепицей, высокий барабан с
	# узкими окнами и тёмная луковичная глава — вторая по высоте в силуэте.
	P.base(geo, 178.35, 43.75, 2.4, 1.5, wall, 5.0, "", 0.0, 0.42, stone)
	Kit.box(geo, stone, Vector3(178.35, 4.98, 43.75), Vector3(2.6, 0.14, 1.7))
	Kit.hip_roof(geo, tile, 178.35, 43.75, 2.4, 1.5, 5.02, 0.62, 0.16)
	Kit.cyl(geo, wall, Vector3(178.35, 6.15, 43.75), 0.54, 1.70)
	Kit.cyl(geo, stone, Vector3(178.35, 6.72, 43.75), 0.58, 0.22)
	Kit.cyl(geo, trim, Vector3(178.35, 6.96, 43.75), 0.62, 0.10)
	for i in 4:
		var az := float(i) * PI * 0.5
		var adir := Vector3(sin(az), 0.0, cos(az))
		Kit.box(geo, "glass", Vector3(178.35, 6.30, 43.75) + adir * 0.53, Vector3(0.18, 0.62, 0.08),
			Vector3(0.0, az, 0.0))
	Kit.ball(geo, dark, Vector3(178.35, 7.44, 43.75), Vector3(0.74, 0.60, 0.74))
	Kit.ball(geo, dark, Vector3(178.35, 8.00, 43.75), Vector3(0.46, 0.60, 0.46))
	Kit.cone(geo, dark, Vector3(178.35, 8.66, 43.75), 0.16, 0.42)
	Kit.ball(geo, "gold", Vector3(178.35, 8.92, 43.75), Vector3(0.08, 0.08, 0.08))
	Kit.box(geo, "gold", Vector3(178.35, 9.32, 43.75), Vector3(0.042, 0.68, 0.042))
	Kit.box(geo, "gold", Vector3(178.35, 9.43, 43.75), Vector3(0.26, 0.042, 0.042))
	Kit.window_front(geo, 178.35, 2.5, 43.0, -1.0, 0.30, 1.0, trim)
	return {"name": "VasilyChurch", "pos": Vector3(175.955, 6.64, 46.70), "size": Vector3(9.65, 13.28, 7.84)}


## D. ПсковГУ, главный корпус (ул. Ленина, 2): светло-серый четырёхэтажный
## классицизм с рустованным нижним этажом, шестиколонным белым портиком на всё
## верхнее трёхэтажье, зубчиками, пилястрами за колоннами, фронтоном с
## выступающим венчающим карнизом и гербом, лестницей с тумбами и фонарями,
## флагом и тёмной кровлей.
static func _pskovgu(geo: Dictionary) -> Dictionary:
	var x := 217.0
	var z := 29.1
	var w := 30.0
	var d := 9.4
	var h := 14.6
	var wall := "gu_wall"
	var white := "gu_white"
	var rust := "gu_rust"
	var roof := "gu_roof"
	_extra(geo, wall, Color(0.57, 0.56, 0.535), 0.9)
	Kit.apply_pattern(geo["mats"][wall], "plaster", 2.0)
	_extra(geo, white, Color(0.84, 0.83, 0.79), 0.8)
	_extra(geo, rust, Color(0.50, 0.505, 0.50), 0.92)
	Kit.apply_pattern(geo["mats"][rust], "stone", 1.3)
	_extra(geo, roof, Color(0.24, 0.25, 0.27), 0.8)
	Kit.apply_pattern(geo["mats"][roof], "roof", 1.2)
	# Вальмовая кровля с коньком вдоль X.
	var hip := func(cx: float, cz: float, bw: float, bd: float, y0: float, rh: float, ridge: float, ov: float) -> void:
		var hw := bw * 0.5 + ov
		var hd := bd * 0.5 + ov
		var a := Vector3(cx - hw, y0, cz - hd)
		var b := Vector3(cx + hw, y0, cz - hd)
		var c := Vector3(cx + hw, y0, cz + hd)
		var e := Vector3(cx - hw, y0, cz + hd)
		var r2 := Vector3(cx + ridge * 0.5, y0 + rh, cz)
		var r1 := Vector3(cx - ridge * 0.5, y0 + rh, cz)
		var tris: Array = [[a, b, r2], [a, r2, r1], [b, c, r2], [c, e, r1], [c, r1, r2], [e, a, r1]]
		var tmp := SurfaceTool.new()
		tmp.begin(Mesh.PRIMITIVE_TRIANGLES)
		for tri in tris:
			for v: Vector3 in tri:
				tmp.set_uv(Vector2(v.x, v.z))
				tmp.add_vertex(v)
		tmp.generate_normals()
		(geo["extra"] as Array).append({"mesh": tmp.commit(), "mat": roof})
	# Стены: нижний этаж — серый руст, верхние три — светло-серый тёплый камень.
	P.base(geo, x, z, w, d, wall, h, rust, 3.78, 0.42, rust)
	for i in 6:
		P.band(geo, rust, x, z, w, d, 0.78 + 0.58 * float(i), 0.40)
	P.band(geo, white, x, z, w, d, 4.36, 0.26)
	P.band(geo, white, x, z, w, d, 7.56, 0.14)
	P.band(geo, white, x, z, w, d, 10.92, 0.14)
	Kit.box(geo, white, Vector3(x, 14.42, z), Vector3(w + 0.40, 0.34, d + 0.40))
	Kit.box(geo, white, Vector3(x, 14.66, z), Vector3(w + 0.72, 0.16, d + 0.72))
	hip.call(x, z, w, d, 14.74, 1.75, w - d - 1.0, 0.42)
	# Центральная часть: внизу — рустованный подиум до линии колонн, выше —
	# стена ризалита в плоскости фасада с белыми пилястрами по краям.
	Kit.box(geo, rust, Vector3(x, 2.1, 34.95), Vector3(14.9, 4.2, 2.3))
	Kit.box(geo, rust, Vector3(x, 0.21, 34.95), Vector3(15.2, 0.42, 2.6))
	for i in 6:
		Kit.box(geo, rust, Vector3(x, 0.78 + 0.58 * float(i), 34.95), Vector3(15.04, 0.40, 2.44))
	Kit.box(geo, white, Vector3(x, 4.30, 34.9), Vector3(15.3, 0.24, 2.64))
	Kit.box(geo, wall, Vector3(x, 9.42, 34.05), Vector3(14.4, 10.44, 0.9))
	Kit.box(geo, white, Vector3(x, 7.56, 34.06), Vector3(14.6, 0.14, 1.0))
	Kit.box(geo, white, Vector3(x, 10.92, 34.06), Vector3(14.6, 0.14, 1.0))
	# Пилястры ризалита за колоннами — глубина портика.
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, white, Vector3(x + side * 6.95, 9.33, 34.53), Vector3(0.52, 9.95, 0.14))
	for cx: float in [210.75, 213.25, 215.75, 218.25, 220.75, 223.25]:
		Kit.box(geo, white, Vector3(cx, 9.20, 34.58), Vector3(0.62, 9.36, 0.16))
	# Шесть колонн с плинтами, базами, шейками и капителями; антаблемент; фронтон.
	for cx: float in [210.75, 213.25, 215.75, 218.25, 220.75, 223.25]:
		Kit.box(geo, white, Vector3(cx, 4.56, 35.62), Vector3(0.98, 0.28, 0.98))
		Kit.cyl(geo, white, Vector3(cx, 4.76, 35.62), 0.44, 0.10)
		Kit.cyl(geo, white, Vector3(cx, 9.16, 35.62), 0.35, 8.88)
		Kit.cyl(geo, white, Vector3(cx, 13.56, 35.62), 0.39, 0.10)
		Kit.box(geo, white, Vector3(cx, 13.70, 35.62), Vector3(0.82, 0.18, 0.82))
		Kit.box(geo, white, Vector3(cx, 13.87, 35.62), Vector3(1.08, 0.16, 1.08))
	Kit.box(geo, white, Vector3(x, 14.14, 34.75), Vector3(15.4, 0.40, 2.4))
	Kit.box(geo, white, Vector3(x, 14.59, 34.72), Vector3(15.1, 0.52, 2.05))
	Kit.box(geo, white, Vector3(x, 14.95, 34.62), Vector3(16.2, 0.22, 2.5))
	# Зубчики-модильоны под карнизом портика (на фризе).
	for i in 29:
		Kit.box(geo, white, Vector3(209.6 + 0.52 * float(i), 14.76, 35.84), Vector3(0.26, 0.14, 0.16))
	# Фронтон: утопленный тимпан (z = 35.0 — перед ним вывеска «ПСКОВГУ»),
	# выступающий белый венчающий карниз по скатам и бронзовый герб в тимпане.
	Kit.prism(geo, white, Vector3(x, 16.51, 34.30), Vector3(16.0, 2.9, 1.4))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, white, Vector3(x + side * 4.02, 16.60, 35.34), Vector3(8.62, 0.34, 0.76),
			Vector3(0.0, 0.0, -side * 0.3478))
	Kit.box(geo, "bronze", Vector3(x, 16.82, 35.03), Vector3(0.92, 0.66, 0.07))
	Kit.put(geo, "bronze", Vector3(x, 16.84, 35.07), Vector3(0.32, 0.36, 0.10), Vector3.ZERO, "ball")
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, "bronze", Vector3(x + side * 0.70, 16.74, 35.04), Vector3(0.86, 0.12, 0.06),
			Vector3(0.0, 0.0, side * 0.30))
	# Флагшток с триколором на вершине фронтона.
	Kit.cyl(geo, "metal", Vector3(x, 18.72, 34.4), 0.055, 1.66)
	for tr in [[19.38, white], [19.18, "awning_blue"], [18.98, "awning_red"]]:
		Kit.box(geo, String(tr[1]), Vector3(x + 0.78, float(tr[0]), 34.4), Vector3(1.45, 0.20, 0.05))
	# Парадный вход: три арочные двери в рустованном подиуме, белые пилястры и архивольты.
	for dx: float in [214.7, 217.0, 219.3]:
		Kit.box(geo, "wood_dark", Vector3(dx, 1.66, 36.14), Vector3(1.28, 2.56, 0.10))
		Kit.arch_fan(geo, "wood_dark", dx, 2.94, 36.19, 1.0, 0.64, 0.30, 8)
		Kit.arch_voussoirs(geo, white, dx, 2.94, 36.12, 1.0, 0.66, 0.31, 0.22, 0.20, 4, true)
		for side: float in [-1.0, 1.0]:
			Kit.box(geo, white, Vector3(dx + side * 0.75, 1.66, 36.15), Vector3(0.22, 2.56, 0.16))
			Kit.box(geo, "wood", Vector3(dx + side * 0.32, 1.66, 36.20), Vector3(0.56, 2.44, 0.04))
		Kit.box(geo, "wood_dark", Vector3(dx, 2.2, 36.23), Vector3(1.14, 0.10, 0.04))
		Kit.box(geo, "brass", Vector3(dx - 0.12, 1.6, 36.24), Vector3(0.07, 0.07, 0.05))
	# Парадная лестница: ступени, боковые тумбы-парапеты с фонарями, фонари у входа.
	Kit.box(geo, rust, Vector3(x, 0.14, 36.44), Vector3(8.6, 0.28, 0.44))
	Kit.box(geo, rust, Vector3(x, 0.08, 36.62), Vector3(9.2, 0.16, 0.36))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, rust, Vector3(x + side * 4.15, 0.36, 36.26), Vector3(0.55, 0.72, 1.0))
		Kit.box(geo, white, Vector3(x + side * 4.15, 0.77, 36.26), Vector3(0.66, 0.10, 1.08))
		Kit.lantern(geo, x + side * 4.15, 1.10, 36.26, 1.0)
		Kit.lantern(geo, x + side * 1.15, 3.25, 36.08, 1.0)
	# Окна крыльев (главный фасад, +Z) — четыре ряда, белые рамы с переплётами.
	var xs_wing := [203.6, 205.7, 207.8, 226.2, 228.3, 230.4]
	P.windows_at(geo, xs_wing, 2.35, 33.8, 1.0, 1.10, 1.55, white)
	for fl in [[5.95, 1.9], [9.35, 1.85], [12.6, 1.55]]:
		P.windows_at(geo, xs_wing, float(fl[0]), 33.8, 1.0, 1.15, float(fl[1]), white)
	P.pilasters(geo, [202.25, 209.85, 224.15, 231.75], 4.5, 14.2, 33.8, 1.0, white, 0.44, 0.12)
	# Окна ризалита между колоннами.
	var xs_ris := [212.0, 214.5, 217.0, 219.5, 222.0]
	for fl in [[5.95, 1.9], [9.35, 1.85], [12.6, 1.55]]:
		P.windows_at(geo, xs_ris, float(fl[0]), 34.5, 1.0, 1.05, float(fl[1]), white)
	P.windows_at(geo, [211.4, 222.6], 2.35, 36.1, 1.0, 1.0, 1.55, white)
	# Дворовый фасад (-Z): сетка окон на всех этажах и служебная дверь.
	var xs_back := [204.4, 207.5, 210.6, 213.7, 220.3, 223.4, 226.5, 229.6]
	P.windows_at(geo, [204.4, 229.6, 213.7, 220.3], 2.35, 24.4, -1.0, 1.0, 1.55, white)
	for fl in [[5.95, 1.9], [9.35, 1.85], [12.6, 1.55]]:
		P.windows_at(geo, xs_back, float(fl[0]), 24.4, -1.0, 1.05, float(fl[1]), white)
	P.pilasters(geo, [202.25, 217.0, 231.75], 4.5, 14.2, 24.4, -1.0, white, 0.44, 0.12)
	Kit.box(geo, "wood_dark", Vector3(x, 1.42, 24.34), Vector3(1.30, 2.30, 0.10))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, white, Vector3(x + side * 0.76, 1.42, 24.35), Vector3(0.20, 2.30, 0.14))
	Kit.box(geo, white, Vector3(x, 2.64, 24.35), Vector3(1.90, 0.18, 0.18))
	Kit.box(geo, rust, Vector3(x, 0.11, 24.05), Vector3(2.0, 0.22, 0.72))
	# Торцы (±X): окна всех четырёх этажей.
	for side: float in [-1.0, 1.0]:
		var xw := 202.0 if side < 0.0 else 232.0
		P.side_windows(geo, xw, [26.6, 29.1, 31.6], 2.35, side, 1.0, 1.55, white)
		for fl in [[5.95, 1.9], [9.35, 1.85], [12.6, 1.55]]:
			P.side_windows(geo, xw, [26.6, 29.1, 31.6], float(fl[0]), side, 1.05, float(fl[1]), white)
	return {"name": "PskovGU", "pos": Vector3(217.0, 9.78, 30.245), "size": Vector3(30.88, 19.56, 13.15)}


## E. Дом Советов (ул. Некрасова, 23): длинное трёхэтажное здание в тёплой
## охре с белым шестиколонным портиком на балюстраде, зубчиками фриза,
## фронтоном с охристым тимпаном, венчающим карнизом и гербом, белыми
## пилястрами, входной лестницей с парапетами, флагом и серо-синей кровлей.
static func _sovetov(geo: Dictionary) -> Dictionary:
	var x := 247.0
	var z := 75.0
	var w := 30.0
	var d := 6.4
	var h := 11.4
	var wall := "sv_wall"
	var white := "sv_white"
	var roof := "sv_roof"
	_extra(geo, wall, Color(0.66, 0.49, 0.26), 0.9)
	Kit.apply_pattern(geo["mats"][wall], "plaster", 2.0)
	_extra(geo, white, Color(0.84, 0.83, 0.79), 0.8)
	_extra(geo, roof, Color(0.25, 0.28, 0.32), 0.78)
	Kit.apply_pattern(geo["mats"][roof], "roof", 1.2)
	var hip := func(cx: float, cz: float, bw: float, bd: float, y0: float, rh: float, ridge: float, ov: float) -> void:
		var hw := bw * 0.5 + ov
		var hd := bd * 0.5 + ov
		var a := Vector3(cx - hw, y0, cz - hd)
		var b := Vector3(cx + hw, y0, cz - hd)
		var c := Vector3(cx + hw, y0, cz + hd)
		var e := Vector3(cx - hw, y0, cz + hd)
		var r2 := Vector3(cx + ridge * 0.5, y0 + rh, cz)
		var r1 := Vector3(cx - ridge * 0.5, y0 + rh, cz)
		var tris: Array = [[a, b, r2], [a, r2, r1], [b, c, r2], [c, e, r1], [c, r1, r2], [e, a, r1]]
		var tmp := SurfaceTool.new()
		tmp.begin(Mesh.PRIMITIVE_TRIANGLES)
		for tri in tris:
			for v: Vector3 in tri:
				tmp.set_uv(Vector2(v.x, v.z))
				tmp.add_vertex(v)
		tmp.generate_normals()
		(geo["extra"] as Array).append({"mesh": tmp.commit(), "mat": roof})
	P.base(geo, x, z, w, d, wall, h, "", 0.0, 0.42, "stone_dark")
	# Белая рустовка нижнего этажа (горизонтальные швы), пояса и карниз.
	for i in 6:
		P.band(geo, white, x, z, w, d, 0.72 + 0.54 * float(i), 0.15)
	P.band(geo, white, x, z, w, d, 4.08, 0.24)
	P.band(geo, white, x, z, w, d, 7.60, 0.14)
	Kit.box(geo, white, Vector3(x, 11.08, z), Vector3(w + 0.44, 0.34, d + 0.44))
	Kit.box(geo, white, Vector3(x, 11.31, z), Vector3(w + 0.72, 0.12, d + 0.72))
	hip.call(x, z, w, d, 11.36, 1.35, w - d - 1.5, 0.5)
	# Угловые белые лопатки.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			Kit.box(geo, white, Vector3(x + sx * (w * 0.5 - 0.13), 0.42 + (h - 0.42) * 0.5,
				z + sz * (d * 0.5 + 0.03)), Vector3(0.48, h - 0.42, 0.08))
			Kit.box(geo, white, Vector3(x + sx * (w * 0.5 + 0.03), 0.42 + (h - 0.42) * 0.5,
				z + sz * (d * 0.5 - 0.13)), Vector3(0.08, h - 0.42, 0.48))
	# Центральный ризалит на всю высоту (фронт z = 70.9) с белой рустовкой и лопатками.
	Kit.box(geo, wall, Vector3(x, 5.7, 71.35), Vector3(11.2, 11.4, 0.9))
	for i in 6:
		Kit.box(geo, white, Vector3(x, 0.72 + 0.54 * float(i), 70.9), Vector3(11.2, 0.15, 0.10))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, white, Vector3(x + side * 5.36, 7.58, 70.88), Vector3(0.40, 6.9, 0.14))
	# Балкон-балюстрада на уровне второго этажа, на который опираются колонны.
	Kit.box(geo, white, Vector3(x, 4.22, 70.28), Vector3(11.5, 0.16, 1.26))
	Kit.box(geo, white, Vector3(x, 4.42, 69.72), Vector3(11.4, 0.10, 0.18))
	Kit.box(geo, white, Vector3(x, 4.98, 69.72), Vector3(11.5, 0.12, 0.22))
	for i in 13:
		Kit.box(geo, white, Vector3(241.8 + 0.857 * float(i), 4.70, 69.72), Vector3(0.10, 0.46, 0.10))
	# Шесть колонн с базами, шейками и капителями.
	for cx: float in [x - 3.7, x - 2.22, x - 0.74, x + 0.74, x + 2.22, x + 3.7]:
		Kit.box(geo, white, Vector3(cx, 4.45, 70.20), Vector3(0.80, 0.30, 0.80))
		Kit.cyl(geo, white, Vector3(cx, 4.64, 70.20), 0.34, 0.08)
		Kit.cyl(geo, white, Vector3(cx, 7.32, 70.20), 0.27, 5.46)
		Kit.cyl(geo, white, Vector3(cx, 10.01, 70.20), 0.31, 0.08)
		Kit.box(geo, white, Vector3(cx, 10.13, 70.20), Vector3(0.80, 0.18, 0.74))
		Kit.box(geo, white, Vector3(cx, 10.29, 70.20), Vector3(0.88, 0.16, 0.86))
	# Антаблемент: белый архитрав, охристый фриз с зубчиками, белый карниз.
	Kit.box(geo, white, Vector3(x, 10.52, 70.35), Vector3(11.9, 0.30, 1.32))
	Kit.box(geo, wall, Vector3(x, 10.88, 70.35), Vector3(11.7, 0.44, 1.10))
	for i in 31:
		Kit.box(geo, white, Vector3(241.35 + 0.3767 * float(i), 10.99, 69.73), Vector3(0.22, 0.14, 0.16))
	Kit.box(geo, white, Vector3(x, 11.15, 70.28), Vector3(12.6, 0.22, 1.56))
	# Фронтон: белый тимпан (грань z = 70.45 — перед ней вывеска «ДОМ СОВЕТОВ»)
	# с охристым полем, выступающим белым венчающим карнизом и белым гербом-рельефом.
	Kit.prism(geo, white, Vector3(x, 12.33, 70.95), Vector3(12.8, 2.0, 1.0))
	Kit.prism(geo, wall, Vector3(x, 12.06, 70.48), Vector3(10.4, 1.48, 0.08))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, white, Vector3(x + side * 3.28, 12.40, 70.25), Vector3(6.98, 0.30, 0.50),
			Vector3(0.0, 0.0, -side * 0.303))
	Kit.put(geo, white, Vector3(x, 12.16, 70.42), Vector3(0.44, 0.38, 0.07), Vector3.ZERO, "ball")
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, white, Vector3(x + side * 0.66, 12.04, 70.42), Vector3(1.0, 0.15, 0.06),
			Vector3(0.0, 0.0, side * 0.55))
	# Флаг на кровле с белым основанием-тумбой.
	Kit.box(geo, white, Vector3(x, 12.60, 74.4), Vector3(0.30, 0.26, 0.30))
	Kit.cyl(geo, "metal", Vector3(x, 13.46, 74.4), 0.05, 2.2)
	for tr in [[14.36, white], [14.18, "awning_blue"], [14.00, "awning_red"]]:
		Kit.box(geo, String(tr[1]), Vector3(x + 0.62, float(tr[0]), 74.4), Vector3(1.16, 0.17, 0.04))
	# Окна ризалита: чередование арочных и треугольных сандриков над вторым этажом.
	var xs_ris := [x - 4.5, x - 3.0, x - 1.5, x, x + 1.5, x + 3.0, x + 4.5]
	P.rows(geo, xs_ris, [5.82], 70.9, -1.0, 0.82, 1.82, white)
	P.rows(geo, xs_ris, [9.20], 70.9, -1.0, 0.80, 1.50, white)
	for i in xs_ris.size():
		var rx: float = xs_ris[i]
		Kit.box(geo, white, Vector3(rx, 10.06, 70.86), Vector3(1.14, 0.12, 0.14))
		if i % 2 == 1:
			Kit.box(geo, white, Vector3(rx, 6.86, 70.87), Vector3(1.22, 0.10, 0.16))
			Kit.prism(geo, white, Vector3(rx, 7.08, 70.84), Vector3(1.16, 0.32, 0.14))
		else:
			Kit.arch_voussoirs(geo, white, rx, 6.76, 70.9, -1.0, 0.56, 0.26, 0.14, 0.15, 3, true)
	# Вход: центральный арочный портал в ризалите с белым архивольтом и пилястрами.
	for dx: float in [x - 2.6, x, x + 2.6]:
		Kit.box(geo, "wood_dark", Vector3(dx, 1.62, 70.84), Vector3(1.30, 2.52, 0.10))
		Kit.arch_fan(geo, "wood_dark", dx, 2.88, 70.79, -1.0, 0.65, 0.26, 8)
		Kit.arch_voussoirs(geo, white, dx, 2.88, 70.9, -1.0, 0.67, 0.27, 0.17, 0.16, 4, true)
		for side: float in [-1.0, 1.0]:
			Kit.box(geo, white, Vector3(dx + side * 0.76, 1.62, 70.86), Vector3(0.22, 2.52, 0.16))
		Kit.box(geo, "brass", Vector3(dx - 0.14, 1.58, 70.78), Vector3(0.07, 0.07, 0.05))
	# Входная лестница: три ступени от порталов к улице и белые парапеты-тумбы.
	Kit.box(geo, "stone", Vector3(x, 0.32, 70.74), Vector3(5.6, 0.28, 0.72))
	Kit.box(geo, "stone", Vector3(x, 0.21, 70.42), Vector3(6.4, 0.26, 0.62))
	Kit.box(geo, "stone", Vector3(x, 0.10, 70.12), Vector3(7.2, 0.20, 0.60))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, white, Vector3(x + side * 3.75, 0.56, 70.52), Vector3(0.44, 0.80, 1.5))
		Kit.box(geo, "stone", Vector3(x + side * 3.75, 0.99, 70.52), Vector3(0.54, 0.10, 1.6))
	P.windows_at(geo, [x - 4.5, x + 4.5], 2.15, 70.9, -1.0, 0.82, 1.5, white)
	# Крылья главного фасада (z = 71.8, нормаль -Z): три этажа, сандрики над вторым.
	for xs: Array in [[233.5, 235.8, 238.1, 240.4], [253.6, 255.9, 258.2, 260.5]]:
		P.rows(geo, xs, [2.15], 71.8, -1.0, 0.85, 1.50, white)
		P.rows(geo, xs, [5.82], 71.8, -1.0, 0.92, 1.82, white)
		P.rows(geo, xs, [9.20], 71.8, -1.0, 0.88, 1.45, white)
		for i in 4:
			var wx: float = xs[i]
			Kit.box(geo, white, Vector3(wx, 10.02, 71.76), Vector3(1.22, 0.12, 0.14))
			if i % 2 == 0:
				Kit.arch_voussoirs(geo, white, wx, 6.76, 71.8, -1.0, 0.60, 0.26, 0.14, 0.15, 3, true)
			else:
				Kit.box(geo, white, Vector3(wx, 6.86, 71.77), Vector3(1.32, 0.10, 0.16))
				Kit.prism(geo, white, Vector3(wx, 7.08, 71.74), Vector3(1.26, 0.32, 0.14))
	P.pilasters(geo, [232.25, 240.85, 253.15, 261.75], 4.25, 11.0, 71.8, -1.0, white, 0.42, 0.14)
	# Дворовый фасад (+Z, z = 78.2): окна всех этажей, пилястры, служебный вход.
	var xs_back := [234.5, 238.6, 242.7, 251.3, 255.4, 259.5]
	P.rows(geo, [234.5, 238.6, 255.4, 259.5], [2.15], 78.2, 1.0, 0.85, 1.50, white)
	P.rows(geo, xs_back, [5.82], 78.2, 1.0, 0.92, 1.82, white)
	P.rows(geo, xs_back, [9.20], 78.2, 1.0, 0.88, 1.45, white)
	P.pilasters(geo, [232.25, 241.4, 252.6, 261.75], 4.25, 11.0, 78.2, 1.0, white, 0.42, 0.14)
	Kit.box(geo, "wood_dark", Vector3(x, 1.66, 78.26), Vector3(1.40, 2.56, 0.10))
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, white, Vector3(x + side * 0.82, 1.66, 78.24), Vector3(0.22, 2.56, 0.16))
	Kit.box(geo, white, Vector3(x, 3.06, 78.24), Vector3(2.0, 0.18, 0.18))
	Kit.box(geo, "stone", Vector3(x, 0.12, 78.55), Vector3(2.1, 0.24, 0.7))
	# Торцы (±X): окна всех трёх этажей.
	for side: float in [-1.0, 1.0]:
		var xw := 232.0 if side < 0.0 else 262.0
		P.side_windows(geo, xw, [73.4, 75.0, 76.6], 2.15, side, 0.85, 1.50, white)
		P.side_windows(geo, xw, [73.4, 75.0, 76.6], 5.82, side, 0.90, 1.82, white)
		P.side_windows(geo, xw, [73.4, 75.0, 76.6], 9.20, side, 0.88, 1.45, white)
	return {"name": "DomSovetov", "pos": Vector3(247.0, 7.28, 74.20), "size": Vector3(31.04, 14.56, 9.44)}


## F. Памятник княгине Ольге (Детский парк): серый гранитный постамент с бронзовой
## табличкой и тёмная бронзовая фигура в плаще-колоколе с покрывалом, крестом у груди
## и мечом в опущенной левой руке.
static func _olga(geo: Dictionary) -> Dictionary:
	var x := 196.5
	var z := 51.5
	var fig := "olga_bronze"
	var cloak := "olga_patina"
	var stone := "olga_stone"
	var stone_d := "olga_plinth"
	_extra(geo, fig, Color(0.18, 0.20, 0.18), 0.44, 0.55)
	_extra(geo, cloak, Color(0.14, 0.19, 0.17), 0.52, 0.45)
	_extra(geo, "olga_face", Color(0.33, 0.34, 0.29), 0.40, 0.60)
	_extra(geo, "olga_cross", Color(0.56, 0.44, 0.24), 0.35, 0.75)
	_extra(geo, stone, Color(0.52, 0.52, 0.50), 0.9)
	Kit.apply_pattern(geo["mats"][stone], "stone", 1.1)
	_extra(geo, stone_d, Color(0.38, 0.39, 0.39), 0.92)
	Kit.apply_pattern(geo["mats"][stone_d], "stone", 1.1)
	# Постамент: две ступени, квадратная плита, гранитный барабан с карнизом, бронзовый венец.
	Kit.put(geo, stone_d, Vector3(x, 0.10, z), Vector3(1.16, 0.20, 1.16), Vector3.ZERO, "cyl8")
	Kit.put(geo, stone, Vector3(x, 0.27, z), Vector3(1.00, 0.14, 1.00), Vector3.ZERO, "cyl8")
	Kit.box(geo, stone_d, Vector3(x, 0.44, z), Vector3(1.44, 0.20, 1.44))
	Kit.put(geo, stone, Vector3(x, 0.85, z), Vector3(0.68, 0.62, 0.68), Vector3.ZERO, "cyl8")
	Kit.put(geo, stone, Vector3(x, 1.63, z), Vector3(0.61, 0.94, 0.61), Vector3.ZERO, "cyl8")
	Kit.put(geo, stone_d, Vector3(x, 2.16, z), Vector3(0.74, 0.12, 0.74), Vector3.ZERO, "cyl8")
	Kit.put(geo, stone, Vector3(x, 2.28, z), Vector3(0.69, 0.12, 0.69), Vector3.ZERO, "cyl8")
	Kit.put(geo, cloak, Vector3(x, 2.44, z), Vector3(0.65, 0.18, 0.65), Vector3.ZERO, "cyl8")
	# Бронзовая табличка с золотыми строками на передней грани.
	Kit.box(geo, "bronze", Vector3(x, 1.70, z + 0.60), Vector3(0.70, 0.46, 0.06))
	for row in [[1.80, 0.54], [1.70, 0.44], [1.60, 0.50]]:
		Kit.box(geo, "gold", Vector3(x, float(row[0]), z + 0.64), Vector3(float(row[1]), 0.03, 0.02))
	var y0 := 2.53
	# Плащ-колокол: конус-основа и десять крупных складок по кругу.
	Kit.put(geo, cloak, Vector3(x, y0 + 0.98, z), Vector3(0.50, 1.96, 0.40), Vector3.ZERO, "cone")
	for i in 10:
		var az := TAU * float(i) / 10.0 + 0.314
		Kit.put(geo, cloak, Vector3(x + 0.36 * sin(az), y0 + 0.87, z + 0.29 * cos(az)),
			Vector3(0.085, 1.74, 0.085), Vector3(-0.16, az, 0.0), "cone")
	# Центральная орнаментальная лента спереди, пояс с пряжкой.
	Kit.put(geo, fig, Vector3(x, y0 + 0.83, z + 0.33), Vector3(0.10, 1.62, 0.045), Vector3(-0.10, 0.0, 0.0))
	Kit.put(geo, cloak, Vector3(x, y0 + 1.66, z), Vector3(0.29, 0.11, 0.205), Vector3.ZERO, "cyl")
	Kit.box(geo, "olga_cross", Vector3(x, y0 + 1.66, z + 0.205), Vector3(0.09, 0.09, 0.05))
	# Стан, плечи, покрывало на плечах и за спиной.
	Kit.put(geo, fig, Vector3(x, y0 + 1.94, z), Vector3(0.29, 0.56, 0.20), Vector3.ZERO, "cyl")
	Kit.put(geo, fig, Vector3(x, y0 + 2.19, z), Vector3(0.35, 0.15, 0.21), Vector3.ZERO, "ball")
	Kit.put(geo, cloak, Vector3(x, y0 + 2.13, z - 0.025), Vector3(0.42, 0.15, 0.25), Vector3.ZERO, "ball")
	Kit.put(geo, cloak, Vector3(x, y0 + 1.95, z - 0.10), Vector3(0.27, 0.60, 0.17), Vector3.ZERO, "cone")
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, cloak, Vector3(x + side * 0.29, y0 + 1.87, z + 0.10), Vector3(0.09, 0.52, 0.07),
			Vector3(0.0, 0.0, side * 0.20))
	# Шея, голова с читаемым профилем (нос, бровь, подбородок), покрывало-капюшон.
	Kit.cyl(geo, "olga_face", Vector3(x, y0 + 2.27, z + 0.01), 0.072, 0.14)
	Kit.put(geo, "olga_face", Vector3(x, y0 + 2.39, z + 0.035), Vector3(0.125, 0.16, 0.135), Vector3.ZERO, "ball")
	Kit.put(geo, "olga_face", Vector3(x, y0 + 2.375, z + 0.175), Vector3(0.036, 0.095, 0.036), Vector3(PI * 0.5, 0.0, 0.0), "cone")
	Kit.box(geo, "olga_face", Vector3(x, y0 + 2.42, z + 0.135), Vector3(0.15, 0.028, 0.05))
	Kit.box(geo, "olga_face", Vector3(x, y0 + 2.30, z + 0.125), Vector3(0.10, 0.06, 0.06))
	Kit.put(geo, cloak, Vector3(x, y0 + 2.41, z - 0.07), Vector3(0.18, 0.20, 0.17), Vector3.ZERO, "ball")
	# Венец с покрывалом: обруч, округлая тулья, навершие — та же тёмная бронза.
	Kit.put(geo, fig, Vector3(x, y0 + 2.53, z + 0.0), Vector3(0.15, 0.11, 0.15), Vector3.ZERO, "cyl")
	Kit.box(geo, fig, Vector3(x, y0 + 2.55, z + 0.125), Vector3(0.26, 0.07, 0.05))
	Kit.put(geo, fig, Vector3(x, y0 + 2.59, z - 0.005), Vector3(0.14, 0.085, 0.145), Vector3.ZERO, "ball")
	Kit.box(geo, fig, Vector3(x, y0 + 2.685, z), Vector3(0.06, 0.10, 0.06))
	# Руки-цилиндры по двум точкам (плечо → локоть/кисть).
	var limb := func(a: Vector3, b: Vector3, r: float, mat: String) -> void:
		var dv := (b - a).normalized()
		Kit.put(geo, mat, (a + b) * 0.5, Vector3(r, a.distance_to(b) + 0.06, r),
			Vector3(acos(clampf(dv.y, -1.0, 1.0)), atan2(dv.x, dv.z), 0.0), "cyl")
	# Правая рука (слева от зрителя) прижата к груди и держит крест.
	limb.call(Vector3(x - 0.30, 4.68, z + 0.03), Vector3(x - 0.42, 4.20, z + 0.11), 0.085, cloak)
	limb.call(Vector3(x - 0.42, 4.20, z + 0.11), Vector3(x - 0.10, 4.28, z + 0.27), 0.07, cloak)
	Kit.put(geo, fig, Vector3(x - 0.09, 4.29, z + 0.28), Vector3(0.07, 0.075, 0.07), Vector3.ZERO, "ball")
	Kit.box(geo, "olga_cross", Vector3(x - 0.09, 4.47, z + 0.30), Vector3(0.055, 0.46, 0.05))
	Kit.box(geo, "olga_cross", Vector3(x - 0.09, 4.54, z + 0.30), Vector3(0.25, 0.05, 0.05))
	Kit.box(geo, "olga_cross", Vector3(x - 0.09, 4.35, z + 0.30), Vector3(0.17, 0.045, 0.05),
		Vector3(0.0, 0.0, 0.5))
	# Левая рука опущена и держит меч клинком вниз у бедра.
	limb.call(Vector3(x + 0.30, 4.68, z + 0.03), Vector3(x + 0.43, 4.18, z + 0.08), 0.085, cloak)
	limb.call(Vector3(x + 0.43, 4.18, z + 0.08), Vector3(x + 0.46, 3.85, z + 0.22), 0.07, cloak)
	Kit.put(geo, fig, Vector3(x + 0.46, 3.84, z + 0.22), Vector3(0.07, 0.075, 0.07), Vector3.ZERO, "ball")
	Kit.box(geo, fig, Vector3(x + 0.47, 3.12, z + 0.22), Vector3(0.075, 1.18, 0.035))
	Kit.box(geo, fig, Vector3(x + 0.46, 3.72, z + 0.22), Vector3(0.30, 0.055, 0.08))
	Kit.box(geo, fig, Vector3(x + 0.46, 3.85, z + 0.22), Vector3(0.06, 0.22, 0.06))
	Kit.box(geo, fig, Vector3(x + 0.46, 3.975, z + 0.22), Vector3(0.085, 0.085, 0.085))
	# Носки обуви из-под подола.
	for side: float in [-1.0, 1.0]:
		Kit.box(geo, fig, Vector3(x + side * 0.14, 2.58, z + 0.36), Vector3(0.11, 0.08, 0.16))
	return {"name": "OlgaMonument", "pos": Vector3(x, 2.635, z), "size": Vector3(2.36, 5.27, 2.36)}
