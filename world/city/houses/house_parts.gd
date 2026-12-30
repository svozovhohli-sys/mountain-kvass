extends RefCounted
## Вспомогательные узлы для пакетов домов города (world/city/houses/house_batch_*.gd):
## цоколь+стены, угловые камни, пояса, брёвна, ряды окон, коллайдер. Всё в мировых
## координатах; фасад дома — на плоскости z + front * d * 0.5 (front = ±1).

const Kit := preload("res://world/city/house_kit.gd")


## Цоколь и стены. low_h — высота нижнего (иного) материала над цоколем (0 — нет).
## Возвращает верх стен h (для крыши).
static func base(geo: Dictionary, x: float, z: float, w: float, d: float, wall_mat: String,
		h: float, low_mat: String = "", low_h: float = 0.0, plinth_h: float = 0.42,
		plinth_mat: String = "stone_dark") -> float:
	Kit.box(geo, plinth_mat, Vector3(x, plinth_h * 0.5, z),
		Vector3(w + 0.26, plinth_h, d + 0.26))
	var top_wall := h
	if not low_mat.is_empty() and low_h > 0.0:
		Kit.box(geo, low_mat, Vector3(x, plinth_h + low_h * 0.5, z), Vector3(w, low_h, d))
		var upper := maxf(0.0, top_wall - plinth_h - low_h)
		if upper > 0.05:
			Kit.box(geo, wall_mat, Vector3(x, plinth_h + low_h + upper * 0.5, z),
				Vector3(w, upper, d))
	else:
		Kit.box(geo, wall_mat, Vector3(x, plinth_h + (top_wall - plinth_h) * 0.5, z),
			Vector3(w, top_wall - plinth_h, d))
	return top_wall


## Угловые камни (квадры) по четырём углам: длинные/короткие через ряд.
static func quoins(geo: Dictionary, x: float, z: float, w: float, d: float, h: float,
		mat: String = "cream", pitch: float = 0.62, y0: float = 0.5) -> void:
	var count := int((h - y0 - 0.1) / pitch)
	for i in count:
		var y := y0 + pitch * float(i) + (pitch - 0.08) * 0.5
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				if (i + int(sx > 0.0)) % 2 == 0:
					Kit.box(geo, mat, Vector3(x + sx * (w * 0.5 - 0.15), y, z + sz * (d * 0.5 + 0.035)),
						Vector3(0.52, pitch - 0.08, 0.09))
				else:
					Kit.box(geo, mat, Vector3(x + sx * (w * 0.5 + 0.035), y, z + sz * (d * 0.5 - 0.15)),
						Vector3(0.09, pitch - 0.08, 0.52))


## Горизонтальный пояс (карниз/тяга) по периметру.
static func band(geo: Dictionary, mat: String, x: float, z: float, w: float, d: float,
		y: float, h: float = 0.18) -> void:
	Kit.box(geo, mat, Vector3(x, y, z), Vector3(w + 0.08, h, d + 0.08))


## Брёвна: тонкие выступающие швы по стенам с шагом pitch.
static func logs(geo: Dictionary, mat: String, x: float, z: float, w: float, d: float,
		y0: float, y1: float, pitch: float = 0.34) -> void:
	var y := y0
	while y < y1 - 0.06:
		Kit.box(geo, mat, Vector3(x, y, z), Vector3(w + 0.06, 0.05, d + 0.06))
		y += pitch


## Равномерные X-координаты count окон на стене шириной width с центром x.
static func xs_spread(x: float, width: float, count: int, margin: float = 1.0) -> Array:
	var out: Array = []
	if count <= 0:
		return out
	if count == 1:
		out.append(x)
		return out
	var span := maxf(0.2, width - margin * 2.0)
	for i in count:
		out.append(x - span * 0.5 + span * float(i) / float(count - 1))
	return out


## Ряд окон на фасаде/сзади: xs — центры по X, z — плоскость стены, front — её нормаль.
static func windows_at(geo: Dictionary, xs: Array, y: float, wall_z: float, front: float,
		ww: float = 0.85, wh: float = 1.05, trim: String = "white_trim",
		shutters: String = "", glass_mat: String = "glass", flowers: String = "") -> void:
	for raw in xs:
		Kit.window_front(geo, float(raw), y, wall_z, front, ww, wh, trim, shutters, glass_mat, flowers)


## Ряд окон на боковой стене: x_wall — плоскость стены по X, side = ±1, zs — центры по Z.
static func side_windows(geo: Dictionary, x_wall: float, zs: Array, y: float, side: float,
		ww: float = 0.85, wh: float = 1.0, trim: String = "white_trim",
		shutters: String = "", glass_mat: String = "glass") -> void:
	for raw in zs:
		Kit.window_side(geo, x_wall, y, float(raw), side, ww, wh, trim, shutters, glass_mat)


## Окна на заднем фасаде (front переворачивается): xs — центры по X.
static func back_windows(geo: Dictionary, z_center: float, d: float, front: float, xs: Array,
		y: float, ww: float = 0.85, wh: float = 1.0, trim: String = "white_trim",
		shutters: String = "", glass_mat: String = "glass") -> void:
	var back_z := z_center - front * d * 0.5
	windows_at(geo, xs, y, back_z, -front, ww, wh, trim, shutters, glass_mat, "")


## Слуховое окно на скате (по центру фасада): коробка, двускатная крышка, окно.
static func dormer(geo: Dictionary, x: float, wall_z: float, front: float, h: float, rh: float,
		width: float, wall_mat: String, roof_mat: String, trim: String) -> void:
	var dh := 0.95 if width > 0.8 else 0.76
	var dz := 0.85
	var dz_c := wall_z + front * (dz * 0.5 - 0.42)
	var front_face := dz_c + front * dz * 0.5
	var y0 := h + rh * 0.16
	Kit.box(geo, wall_mat, Vector3(x, y0 + dh * 0.5, dz_c), Vector3(width * 1.5, dh, dz))
	Kit.prism(geo, roof_mat, Vector3(x, y0 + dh + 0.25, dz_c), Vector3(width * 1.5 + 0.6, 0.50, dz + 0.1))
	Kit.window_front(geo, x, y0 + dh * 0.42, front_face, front, width * 0.72, dh * 0.56, trim)


## Крытая веранда во всю ширину фасада: настил, 4 столба, перила слева, скат.
## Проход к двери (door_x) остаётся свободным от перил.
static func veranda(geo: Dictionary, x: float, wall_z: float, front: float, width: float,
		door_x: float, roof_mat: String, post_mat: String = "wood_light", deck_mat: String = "wood_light") -> void:
	var depth := 1.5
	var deck_z := wall_z + front * depth * 0.5
	Kit.box(geo, deck_mat, Vector3(x, 0.15, deck_z), Vector3(width, 0.30, depth))
	Kit.box(geo, "stone", Vector3(door_x, 0.09, wall_z + front * (depth + 0.25)), Vector3(1.6, 0.18, 0.5))
	var posts := [x - width * 0.5 + 0.10, x - width * 0.26, x + width * 0.03, x + width * 0.5 - 0.10]
	var pz := wall_z + front * (depth - 0.10)
	for px in posts:
		Kit.box(geo, post_mat, Vector3(float(px), 0.30 + 1.06, pz), Vector3(0.13, 2.12, 0.13))
	# Перила между первыми тремя столбами (слева от двери).
	for i in 2:
		var a := float(posts[i])
		var b := float(posts[i + 1])
		Kit.box(geo, post_mat, Vector3((a + b) * 0.5, 1.44, pz), Vector3(b - a, 0.07, 0.07))
		var k := maxi(3, int((b - a) / 0.24))
		for j in k + 1:
			var bx := a + (b - a) * float(j) / float(k)
			Kit.box(geo, post_mat, Vector3(bx, 0.89, pz), Vector3(0.045, 1.04, 0.045))
	# Скат навеса.
	Kit.box(geo, roof_mat, Vector3(x, 2.78, wall_z + front * (depth * 0.55 + 0.18)),
		Vector3(width + 0.5, 0.10, depth + 0.55), Vector3(front * 0.20, 0.0, 0.0))


## Запись коллайдера дома для city_zone.gd.
static func collider(house_name: String, x: float, z: float, w: float, d: float,
		total_h: float) -> Dictionary:
	return {"name": house_name, "pos": Vector3(x, total_h * 0.5, z), "size": Vector3(w, total_h, d)}


## Двускатная крыша с коньком вдоль X (параллельно фасаду): скаты на север и юг,
## треугольные щипцы — на торцах ±X. gable_mat — материал щипцов (или "" — скаты).
static func gable_x_roof(geo: Dictionary, roof_mat: String, gable_mat: String, x: float,
		z: float, w: float, d: float, wall_top: float, roof_h: float, overhang: float = 0.45) -> void:
	Kit.put(geo, roof_mat, Vector3(x, wall_top + roof_h * 0.5, z),
		Vector3(d + overhang * 2.0, roof_h, w + overhang * 2.0), Vector3(0.0, PI * 0.5, 0.0), "prism")
	if not gable_mat.is_empty():
		for side: float in [-1.0, 1.0]:
			Kit.put(geo, gable_mat, Vector3(x + side * (w * 0.5 - 0.02), wall_top + roof_h * 0.5, z),
				Vector3(d - 0.04, roof_h - 0.06, 0.08), Vector3(0.0, PI * 0.5, 0.0), "prism")


## Ряды окон по нескольким этажам: ys — центры по высоте.
static func rows(geo: Dictionary, xs: Array, ys: Array, wall_z: float, front: float,
		ww: float, wh: float, trim: String = "white_trim", shutters: String = "",
		glass_mat: String = "glass") -> void:
	for y in ys:
		windows_at(geo, xs, float(y), wall_z, front, ww, wh, trim, shutters, glass_mat)


## Ряды окон на боковой стене по нескольким этажам: ys — центры по высоте.
static func rows_side(geo: Dictionary, x_wall: float, zs: Array, ys: Array, side: float,
		ww: float, wh: float, trim: String = "white_trim", shutters: String = "",
		glass_mat: String = "glass") -> void:
	for y in ys:
		side_windows(geo, x_wall, zs, float(y), side, ww, wh, trim, shutters, glass_mat)


## Арочные завершения над окнами (полувалик в цвете наличника) — для «архитектуры
## губернского Пскова»: дом Батова, Гельдта, Курбатова.
static func arches(geo: Dictionary, xs: Array, y: float, h: float, wall_z: float,
		front: float, ww: float, trim: String = "white_trim") -> void:
	for raw in xs:
		Kit.put(geo, trim, Vector3(float(raw), y + h * 0.5 + 0.02, wall_z + front * 0.02),
			Vector3(ww * 0.5 + 0.15, 0.36, 0.14), Vector3.ZERO, "ball")


## Ряды арочных окон: rows() + arches() на каждом этаже.
static func arched_rows(geo: Dictionary, xs: Array, ys: Array, wall_z: float, front: float,
		ww: float, wh: float, trim: String = "white_trim", glass_mat: String = "glass") -> void:
	rows(geo, xs, ys, wall_z, front, ww, wh, trim, "", glass_mat)
	for y in ys:
		arches(geo, xs, float(y), wh, wall_z, front, ww, trim)


## Пилястры (плоские лопатки) на фасаде: xs — центры, y0..y1 — высота.
static func pilasters(geo: Dictionary, xs: Array, y0: float, y1: float, wall_z: float,
		front: float, mat: String = "white_trim", width: float = 0.34, depth: float = 0.12) -> void:
	for raw in xs:
		Kit.box(geo, mat, Vector3(float(raw), (y0 + y1) * 0.5, wall_z + front * depth * 0.5),
			Vector3(width, y1 - y0, depth))


## Эркер (выступающий объём) на фасаде: центр (x, y_center), ширина w, высота h,
## выступ depth. rows_y — центры окон на передней грани, bay_xs — их X относительно x.
static func bay(geo: Dictionary, x: float, y_center: float, wall_z: float, front: float,
		w: float, h: float, depth: float, wall_mat: String, trim_mat: String,
		rows_y: Array, bay_xs: Array, ww: float, wh: float, glass_mat: String = "glass") -> void:
	var cz := wall_z + front * depth * 0.5
	Kit.box(geo, wall_mat, Vector3(x, y_center, cz), Vector3(w, h, depth))
	Kit.box(geo, "stone_dark" if wall_mat != "stone_dark" else "stone_warm",
		Vector3(x, y_center + h * 0.5 + 0.08, cz), Vector3(w + 0.28, 0.18, depth + 0.26))
	Kit.box(geo, trim_mat, Vector3(x, y_center - h * 0.5 - 0.08, cz), Vector3(w + 0.20, 0.16, depth + 0.20))
	var face_z := wall_z + front * depth
	for raw in rows_y:
		for bx in bay_xs:
			Kit.window_front(geo, x + float(bx), float(raw), face_z, front, ww, wh, trim_mat, "", glass_mat)
