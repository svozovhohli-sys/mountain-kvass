extends InteractableBase
## Страница тетради деда на камне за сараем: [E] — подобрать.
##
## Первая страница старой тетради — намёк на рецепт горного кваса. Лежит на
## валуне в траве за задней стеной сарая: игрок видит тёплый золотистый огонёк
## из-за угла и сам решает подойти. Модель процедурная и не зависит от ассетов:
## серый валун с мхом, лишайником и трещинами, стопка страниц в кожаной обложке
## с корешком, латунными уголками, закладкой, тёмными чернильными строками
## и гусиным пером.
##
## Подсказка и действие — как у остальных интерактивов долины. Лист появляется
## только после того, как Степан отправил за ним (stepan_sent_for_page), и
## прячется, как только найден: подбор ставит WorldState.quest_flags["notebook_found"].
##
## Узел необязателен в сцене: Valley создаёт его сам (`_ensure_notebook_page()`),
## если интерактивной страницы в долине ещё нет.

## Отдельная группа: по ней Valley понимает, что страница уже подключена.
const NOTEBOOK_GROUP := "notebook_page"
## Флаг сюжета: страница найдена. Пока false — лист лежит на камне.
const FLAG_NOTEBOOK_FOUND := "notebook_found"
## Флаги сюжета, после которых страница появляется: Степан отправил за ней
## (Story.FLAG_STEPAN_SENT_FOR_PAGE) или уже выплатил награду за первую партию
## (stepan_reward_paid). До этого страницы на камне нет — иначе Акт I
## закрывался бы в первый же день.
const FLAG_SENT_FOR_PAGE := "stepan_sent_for_page"
const FLAG_REWARD_PAID := "stepan_reward_paid"

## Текст страницы — уходит уведомлением HUD.
const NOTEBOOK_TEXT := "Страница 1: секрет горного кваса — выдержать рожь, " \
	+ "остудить сусло в прохладе, не торопить брожение... Отнеси Деду Степану!"

const STONE_COLOR := Color(0.235, 0.245, 0.24)
const STONE_DARK := Color(0.17, 0.18, 0.18)
const CRACK_COLOR := Color(0.09, 0.09, 0.09)
const LICHEN_COLOR := Color(0.30, 0.32, 0.26)
const PAGE_COLOR := Color(0.37, 0.34, 0.28)
const PAGE_EDGE_COLOR := Color(0.35, 0.32, 0.265)
const INK_COLOR := Color(0.075, 0.06, 0.045)
const GLOW_COLOR := Color(1.0, 0.84, 0.48)
const COVER_COLOR := Color(0.30, 0.19, 0.10)
const LEATHER_COLOR := Color(0.36, 0.22, 0.11)
const BAND_COLOR := Color(0.80, 0.63, 0.30)
const MOSS_COLOR := Color(0.12, 0.17, 0.085)
const BOOKMARK_COLOR := Color(0.62, 0.10, 0.08)
const QUILL_COLOR := Color(0.80, 0.75, 0.62)

## Камень: 0.9 × 0.36 × 0.72, верх на y = 0.36 — на нём лежит лист.
const STONE_SIZE := Vector3(0.9, 0.36, 0.72)
## Валун и лист на нём повёрнуты на этот угол: лист лежит вдоль длинной оси.
const STONE_YAW_DEG := 11.0
## Лист чуть выше камня, чтобы не мерцал с его гранью (z-fighting).
const PAGE_LIFT := 0.37
const PAGE_SIZE := Vector3(0.42, 0.02, 0.3)
## Мягкий золотистый свет: радиус 3 м по заданию, тень не нужна — у камня нет
## ничего, что стоило бы затенять, а теневой проход только тратит кадр.
const GLOW_ENERGY := 0.08
const GLOW_RANGE := 3.0
## Покачивание и «дыхание» огонька: маленькие амплитуды, чтобы лист не летал.
const PAGE_SWAY := 0.05
const GLOW_SWAY := 0.06
## Слабое собственное свечение бумаги: только чтобы лист не проваливался в тень.
const PAGE_EMISSION := 0.015

## Лист (локально от центра листа): полуразмеры, толщина и параметры загнутого
## уголка (+X, +Z). Корешок и обложка чуть больше листа и лежат под ним.
const SHEET_HALF := Vector2(0.205, 0.148)
const SHEET_OFFSET_X := 0.014
const SHEET_THICK := 0.008
const CURL_LEN := 0.105
const CURL_LIFT := 0.098
const CURL_PULL := 0.050
const COVER_HALF := Vector2(0.232, 0.166)
const COVER_Y0 := -0.009
const COVER_Y1 := 0.005
const PAGES_Y0 := 0.003
const PAGES_Y1 := 0.013
const SHEET_Y0 := 0.013
const INK_Y := 0.0205
const SPINE_X := -0.222
const SPINE_RADIUS := 0.014
const INK_LEFT_X := -0.141
const INK_RADIUS := 0.009
const INK_THICK := 0.0035
## Семь строк «чернил»: длина и Z центра (лист лежит в плоскости XZ).
const INK_LINES := [
	[0.252, -0.094],
	[0.262, -0.063],
	[0.232, -0.032],
	[0.258, -0.001],
	[0.240, 0.030],
	[0.214, 0.061],
	[0.112, 0.096],
]
## Доли слов в строке (в процентах) — пробелы делают запись рукописной.
const INK_WORDS := [
	[36, 27, 37],
	[22, 30, 18, 30],
	[40, 28, 32],
	[26, 28, 20, 26],
	[42, 24, 34],
	[34, 28, 38],
	[55, 45],
]
const INK_GAP := 0.012

var _page_pivot: Node3D
var _glow: OmniLight3D
var _page_material: StandardMaterial3D
var _time := 0.0


func _ready() -> void:
	super._ready()
	add_to_group(NOTEBOOK_GROUP)
	_build_stone()
	_build_page()
	_build_light()
	_build_collision()
	# Сюжет ставит флаг не только подбором: страницу может «найти» и Степан по
	# сценарию, а загрузка сейва приходит с готовым флагом. Поэтому видимость
	# пересчитываем на любое изменение мира и на загрузку.
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(_refresh_visibility)
	_refresh_visibility()


func is_found() -> bool:
	return bool(WorldState.quest_flags.get(FLAG_NOTEBOOK_FOUND, false))


## Страница доступна после первой продажи/награды Степана (он отправил за ней
## или уже заплатил за первую партию) и пока не найдена.
func is_available() -> bool:
	if is_found():
		return false
	return bool(WorldState.quest_flags.get(FLAG_SENT_FOR_PAGE, false)) \
		or bool(WorldState.quest_flags.get(FLAG_REWARD_PAID, false))


func get_prompt(_player: Node) -> String:
	if not is_available():
		return ""
	return "[E] Взять страницу тетради"


func interact(_player: Node) -> void:
	if not is_available():
		return
	WorldState.quest_flags[FLAG_NOTEBOOK_FOUND] = true
	EventBus.notification.emit(NOTEBOOK_TEXT)
	# Подходящий общий сигнал: HUD и сюжет перечитывают состояние по topic'у.
	EventBus.state_changed.emit(FLAG_NOTEBOOK_FOUND)
	_refresh_visibility()


# ---------------------------------------------------------------------------
# Модель и свет
# ---------------------------------------------------------------------------

## Валун: тело вращения с шумом по радиусу и высоте (гладкие нормали),
## плоская площадка сверху под книгу. Плюс камешки, мох, лишайник и трещины.
func _build_stone() -> void:
	var instance := MeshInstance3D.new()
	instance.name = "Stone"
	instance.mesh = _boulder_mesh()
	instance.material_override = _mat(STONE_COLOR, 0.97)
	# Лёгкий поворот: камень не читается «поставленной коробкой».
	instance.rotation_degrees.y = STONE_YAW_DEG
	add_child(instance)

	# Трещины и лишайник в той же локальной системе, что и валун.
	var deco := Node3D.new()
	deco.name = "StoneDeco"
	deco.rotation_degrees.y = STONE_YAW_DEG
	add_child(deco)

	var cracks := MeshInstance3D.new()
	cracks.name = "Cracks"
	cracks.mesh = _cracks_mesh()
	cracks.material_override = _mat(CRACK_COLOR, 1.0)
	deco.add_child(cracks)

	var lichen := MeshInstance3D.new()
	lichen.name = "Lichen"
	lichen.mesh = _blobs_mesh([
		[Vector3(-0.262, 0.360, 0.160), Vector3(0.055, 0.012, 0.045), 0.3],
		[Vector3(-0.218, 0.360, 0.204), Vector3(0.034, 0.010, 0.030), -0.5],
		[Vector3(-0.332, 0.205, 0.292), Vector3(0.048, 0.040, 0.022), 0.2],
		[Vector3(0.250, 0.360, -0.192), Vector3(0.038, 0.011, 0.032), 0.7],
	], 7, 3)
	lichen.material_override = _mat(LICHEN_COLOR, 1.0)
	deco.add_child(lichen)

	var pebbles := MeshInstance3D.new()
	pebbles.name = "Pebbles"
	pebbles.mesh = _blobs_mesh([
		[Vector3(0.38, 0.032, 0.21), Vector3(0.075, 0.045, 0.062), 0.4],
		[Vector3(-0.33, 0.036, -0.24), Vector3(0.07, 0.045, 0.085), -0.5],
		[Vector3(-0.43, 0.024, 0.16), Vector3(0.05, 0.032, 0.05), 0.9],
		[Vector3(0.42, 0.020, -0.15), Vector3(0.045, 0.028, 0.04), 0.2],
	], 7, 3)
	pebbles.material_override = _mat(STONE_DARK, 0.95)
	add_child(pebbles)

	var moss := MeshInstance3D.new()
	moss.name = "Moss"
	moss.mesh = _blobs_mesh([
		[Vector3(0.33, 0.025, 0.13), Vector3(0.13, 0.040, 0.10), 0.2],
		[Vector3(-0.27, 0.025, 0.21), Vector3(0.11, 0.035, 0.09), -0.4],
		[Vector3(-0.21, 0.025, -0.25), Vector3(0.12, 0.040, 0.08), 0.6],
		[Vector3(0.18, 0.022, -0.27), Vector3(0.10, 0.030, 0.075), -0.2],
		# Мох, наползший на плечо и задний склон валуна.
		[Vector3(-0.255, 0.361, -0.135), Vector3(0.095, 0.015, 0.072), 0.2],
		[Vector3(-0.105, 0.359, -0.222), Vector3(0.070, 0.012, 0.042), -0.3],
		[Vector3(-0.405, 0.080, -0.070), Vector3(0.042, 0.050, 0.070), 0.3],
		[Vector3(0.425, 0.070, -0.060), Vector3(0.030, 0.038, 0.050), -0.2],
	], 7, 3)
	moss.material_override = _mat(MOSS_COLOR, 1.0)
	add_child(moss)


## Гладкий шум силуэта валуна: 0.55/0.30/0.15 от трёх гармоник, диапазон ±1.
func _stone_wobble(angle: float, level: float) -> float:
	return 0.55 * sin(3.0 * angle + 0.7 + 1.6 * level) \
		+ 0.30 * sin(5.0 * angle + 2.4 - 2.1 * level) \
		+ 0.15 * sin(2.0 * angle - 1.1 + 0.5 * level)


## Валун: 22 сегмента × 9 колец профиля; бока гуляют шумом (выступы, впадины,
## наклон плеч), а верхняя площадка остаётся ровной под обложку.
func _boulder_mesh() -> ArrayMesh:
	var segs := 20
	# Профиль (радиус, высота) в долях полуосей; верх — ровная площадка r=0.70.
	var profile := [
		Vector2(0.0, 0.0), Vector2(0.55, 0.0), Vector2(0.90, 0.12),
		Vector2(1.0, 0.40), Vector2(1.0, 0.56), Vector2(0.97, 0.72),
		Vector2(0.90, 0.85), Vector2(0.78, 0.95), Vector2(0.70, 1.0), Vector2(0.0, 1.0),
	]
	var hx := STONE_SIZE.x * 0.5
	var hz := STONE_SIZE.z * 0.5
	var h := STONE_SIZE.y
	var rings := profile.size()
	var verts := PackedVector3Array()
	var indices := PackedInt32Array()
	for k in rings:
		var p: Vector2 = profile[k]
		for j in segs:
			var phi := TAU * float(j) / float(segs)
			var side := clampf(sin(PI * p.y) * 1.5, 0.0, 1.0) if p.x > 0.0 else 0.0
			# Радиус: выступы по бокам, общая асимметрия и (ниже площадки) неровный контур.
			var rim := 1.0 - smoothstep(0.86, 0.99, p.y)
			var r := p.x * (1.0 + 0.115 * _stone_wobble(phi, p.y) * side \
				+ (0.045 * cos(phi - 0.8) + 0.032 * _stone_wobble(phi * 1.3 + 0.4, 0.55)) * rim)
			# Высота: плечи валуна гуляют по кругу, площадка под лист не двигается.
			var shoulder := smoothstep(0.42, 0.84, p.y) * (1.0 - smoothstep(0.86, 0.99, p.y))
			var y := p.y + (0.060 * _stone_wobble(phi + 2.2, p.y * 0.7) * side \
				+ 0.090 * _stone_wobble(phi + 0.9, 1.0) * shoulder)
			verts.append(Vector3(r * hx * cos(phi), y * h, r * hz * sin(phi)))
	for k in rings - 1:
		for j in segs:
			var a := k * segs + j
			var b := k * segs + (j + 1) % segs
			var c := (k + 1) * segs + (j + 1) % segs
			var d := (k + 1) * segs + j
			indices.append_array(PackedInt32Array([a, b, c, a, c, d]))
	return _smooth_mesh(verts, indices)


## Трещины: тёмные узкие сколы, повторяющие эллипс валуна на передней (+Z) и
## левой (-X) сторонах.
func _cracks_mesh() -> ArrayMesh:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := STONE_SIZE.x * 0.5
	var hz := STONE_SIZE.z * 0.5
	# Ломаные на передней грани: (x, y) в метрах.
	var front := [
		[-0.30, 0.27, -0.21, 0.215], [-0.21, 0.215, -0.245, 0.155],
		[-0.245, 0.155, -0.145, 0.100], [-0.145, 0.100, -0.165, 0.045],
		[-0.045, 0.255, 0.010, 0.200], [0.010, 0.200, -0.020, 0.140],
		[-0.020, 0.140, 0.030, 0.095],
	]
	for s: Array in front:
		var ax: float = float(s[0])
		var ay: float = float(s[1])
		var bx: float = float(s[2])
		var by: float = float(s[3])
		var mx := (ax + bx) * 0.5
		var my := (ay + by) * 0.5
		var frac := clampf(0.86 + my * 0.40, 0.86, 1.0)
		var surf := hz * sqrt(maxf(0.06, 1.0 - pow(mx / (hx * 1.03), 2.0))) * frac
		var d := Vector2(bx - ax, by - ay)
		var xf := Transform3D(
			Basis(Vector3(0.0, 0.0, 1.0), atan2(d.y, d.x)) * Basis.from_scale(Vector3(d.length() + 0.014, 0.011, 0.04)),
			Vector3(mx, my, surf - 0.013))
		tool.append_from(box, 0, xf)
	# Ломаная на левой грани: (z, y).
	var left := [
		[0.085, 0.250, 0.035, 0.190], [0.035, 0.190, 0.090, 0.130],
		[0.090, 0.130, 0.040, 0.068],
	]
	for s: Array in left:
		var az: float = float(s[0])
		var ay2: float = float(s[1])
		var bz: float = float(s[2])
		var by2: float = float(s[3])
		var mz := (az + bz) * 0.5
		var my2 := (ay2 + by2) * 0.5
		var frac2 := clampf(0.86 + my2 * 0.40, 0.86, 1.0)
		var surf2 := -hx * sqrt(maxf(0.06, 1.0 - pow(mz / (hz * 1.03), 2.0))) * frac2
		var d2 := Vector2(bz - az, by2 - ay2)
		var xf2 := Transform3D(
			Basis(Vector3(1.0, 0.0, 0.0), atan2(-d2.y, d2.x)) * Basis.from_scale(Vector3(0.04, 0.011, d2.length() + 0.014)),
			Vector3(surf2 + 0.013, my2, mz))
		tool.append_from(box, 0, xf2)
	return tool.commit()


## Набор эллипсоидов (камешки, мох, лишайник): [позиция, полуоси, поворот вокруг Y].
func _blobs_mesh(blobs: Array, segs: int = 7, rings: int = 3) -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = segs
	ball.rings = rings
	var tool := SurfaceTool.new()
	for blob in blobs:
		var pos: Vector3 = blob[0]
		var radii: Vector3 = blob[1]
		var basis := Basis(Vector3.UP, float(blob[2])) * Basis.from_scale(radii)
		tool.append_from(ball, 0, Transform3D(basis, pos))
	return tool.commit()


## Меш из вершин и индексов с гладкими нормалями (накопление по треугольникам).
func _smooth_mesh(verts: PackedVector3Array, indices: PackedInt32Array) -> ArrayMesh:
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for i in indices.size() / 3:
		var ia := indices[i * 3]
		var ib := indices[i * 3 + 1]
		var ic := indices[i * 3 + 2]
		var fn := (verts[ic] - verts[ia]).cross(verts[ib] - verts[ia])
		normals[ia] += fn
		normals[ib] += fn
		normals[ic] += fn
	for i in normals.size():
		normals[i] = normals[i].normalized() if normals[i].length_squared() > 1e-12 \
			else Vector3.UP
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_page() -> void:
	_page_pivot = Node3D.new()
	_page_pivot.name = "Page"
	_page_pivot.position = Vector3(0.0, PAGE_LIFT, 0.0)
	_page_pivot.rotation_degrees.y = STONE_YAW_DEG
	add_child(_page_pivot)

	_page_material = StandardMaterial3D.new()
	# Приглушённая бумага: тёплый пергамент, без пересвета в TOP.
	_page_material.albedo_color = PAGE_COLOR
	_page_material.roughness = 0.9
	# Слабое собственное свечение: лист заметен в сумерках, но не белеет
	# пятном — основной свет даёт OmniLight ниже.
	_page_material.emission_enabled = true
	_page_material.emission = GLOW_COLOR
	_page_material.emission_energy_multiplier = PAGE_EMISSION

	# Кожаная обложка под листом.
	var cover := MeshInstance3D.new()
	cover.name = "Cover"
	cover.mesh = _rounded_slab(COVER_HALF.x, COVER_HALF.y, COVER_Y0, COVER_Y1, 0.032, 4, 1)
	cover.material_override = _mat(COVER_COLOR, 0.75)
	_page_pivot.add_child(cover)

	# Стопка страниц под верхним листом (видна с торца).
	var pages := MeshInstance3D.new()
	pages.name = "Pages"
	pages.mesh = _rounded_slab(COVER_HALF.x - 0.018, COVER_HALF.y - 0.016, PAGES_Y0, PAGES_Y1,
		0.03, 3, 1, false, true)
	pages.material_override = _mat(PAGE_EDGE_COLOR, 0.9)
	_page_pivot.add_child(pages)

	# Корешок: кожаный валик, два латунных бинта и латунные уголки обложки.
	var spine := MeshInstance3D.new()
	spine.name = "Spine"
	var roll := CylinderMesh.new()
	roll.top_radius = SPINE_RADIUS
	roll.bottom_radius = SPINE_RADIUS
	roll.height = COVER_HALF.y * 2.0 - 0.006
	roll.radial_segments = 12
	roll.rings = 1
	spine.mesh = roll
	spine.material_override = _mat(LEATHER_COLOR, 0.6)
	spine.position = Vector3(SPINE_X, 0.0, 0.0)
	spine.rotation_degrees.x = 90.0
	_page_pivot.add_child(spine)

	var bands := MeshInstance3D.new()
	bands.name = "SpineBands"
	var band_tool := SurfaceTool.new()
	var band := CylinderMesh.new()
	band.top_radius = SPINE_RADIUS + 0.0015
	band.bottom_radius = SPINE_RADIUS + 0.0015
	band.height = 0.012
	band.radial_segments = 12
	band.rings = 1
	for bz in [-0.10, 0.10]:
		band_tool.append_from(band, 0,
			Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0.0, 0.0)), Vector3(SPINE_X, 0.0, bz)))
	# Латунные уголки-накладки на углах обложки (кроме корешка).
	var corner_box := BoxMesh.new()
	corner_box.size = Vector3(0.042, 0.008, 0.042)
	for cx: float in [COVER_HALF.x - 0.024, -COVER_HALF.x + 0.024]:
		for cz: float in [COVER_HALF.y - 0.024, -COVER_HALF.y + 0.024]:
			if cx < 0.0:
				continue
			band_tool.append_from(corner_box, 0, Transform3D(Basis.IDENTITY,
				Vector3(cx, COVER_Y1 + 0.001, cz)))
	bands.mesh = band_tool.commit()
	bands.material_override = _band_material()
	_page_pivot.add_child(bands)

	# Лист: скруглённый, с загнутым уголком (+X, +Z), поверх стопки страниц.
	var sheet := MeshInstance3D.new()
	sheet.name = "Sheet"
	sheet.mesh = _rounded_slab(SHEET_HALF.x, SHEET_HALF.y, SHEET_Y0, SHEET_Y0 + SHEET_THICK,
		0.03, 4, 1, true)
	sheet.material_override = _page_material
	sheet.position = Vector3(SHEET_OFFSET_X, 0.0, 0.0)
	_page_pivot.add_child(sheet)

	# Семь строк «чернил» с пробелами между словами: плоские плашки поверх
	# листа (по 2 треугольника на слово — дешевле прежних коробок).
	var ink_tool := SurfaceTool.new()
	ink_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in INK_LINES.size():
		var length: float = INK_LINES[index][0]
		var tz: float = INK_LINES[index][1]
		var parts: Array = INK_WORDS[index]
		var sum := 0.0
		for part: int in parts:
			sum += float(part)
		var usable := length - INK_GAP * float(parts.size() - 1)
		var cursor := INK_LEFT_X
		for part: int in parts:
			var w := usable * float(part) / sum
			_ink_quad(ink_tool, cursor, cursor + w, tz, INK_RADIUS, INK_Y + INK_THICK)
			cursor += w + INK_GAP
	# Тёмный стержень пера (рахис) — связывает перо с листом и даёт контраст.
	var rib_a := Vector3(0.262, 0.0112, 0.112)
	var rib_b := Vector3(0.297, 0.0238, -0.128)
	var rib_side := Vector3((rib_b - rib_a).z, 0.0, -(rib_b - rib_a).x).normalized() * 0.006
	_ink_strip(ink_tool, [rib_a - rib_side, rib_a + rib_side, rib_b + rib_side, rib_b - rib_side])
	var ink := MeshInstance3D.new()
	ink.name = "Ink"
	ink.mesh = ink_tool.commit()
	ink.material_override = _ink_material()
	_page_pivot.add_child(ink)

	# Закладка: алая лента из-под листа через край обложки на камень.
	var bookmark := MeshInstance3D.new()
	bookmark.name = "Bookmark"
	var ribbon := BoxMesh.new()
	ribbon.size = Vector3.ONE
	var bm_tool := SurfaceTool.new()
	bm_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Array in [
		[Vector3(0.078, 0.025, -0.104), Vector3(0.044, 0.004, 0.092), 0.10],
		[Vector3(0.088, 0.005, -0.178), Vector3(0.044, 0.004, 0.074), 0.16],
		[Vector3(0.102, -0.0075, -0.238), Vector3(0.044, 0.004, 0.074), 0.30],
	]:
		var c: Vector3 = part[0]
		var s: Vector3 = part[1]
		bm_tool.append_from(ribbon, 0, Transform3D(
			Basis(Vector3.UP, float(part[2])) * Basis.from_scale(s), c))
	var bm := MeshInstance3D.new()
	bm.name = "BookmarkMesh"
	bm.mesh = bm_tool.commit()
	bm.material_override = _mat(BOOKMARK_COLOR, 0.85)
	bookmark.add_child(bm)
	_page_pivot.add_child(bookmark)

	# Гусиное перо на камне справа от книги: стержень и четыре доли опахала.
	var quill := MeshInstance3D.new()
	quill.name = "Quill"
	quill.mesh = _quill_mesh()
	quill.material_override = _mat(QUILL_COLOR, 0.7)
	_page_pivot.add_child(quill)


## Плашка «чернильного» слова на листе: горизонтальный прямоугольник, лицом вверх.
func _ink_quad(tool: SurfaceTool, x0: float, x1: float, z: float, half_w: float, y: float) -> void:
	_ink_strip(tool, [Vector3(x0, y, z - half_w), Vector3(x1, y, z - half_w),
		Vector3(x1, y, z + half_w), Vector3(x0, y, z + half_w)])


## Четырёхугольник «чернил» обеими сторонами (нормаль вверх) — виден и с земли,
## и при взгляде сверху; поверхность плоская, поэтому дешевле коробки.
func _ink_strip(tool: SurfaceTool, p: Array) -> void:
	var a: Vector3 = p[0]
	var b: Vector3 = p[1]
	var c: Vector3 = p[2]
	var d: Vector3 = p[3]
	for tri: Array in [[a, b, c], [a, c, d], [a, c, b], [a, d, c]]:
		for v: Vector3 in tri:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(v)


## Перо: стержень-ручка вдоль правого края книги и объёмное опахало из четырёх
## долей, приподнятое над камнем, чтобы читалось и в TOP, и в боковых видах.
func _quill_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.0088
	shaft.bottom_radius = 0.0030
	shaft.height = 0.318
	shaft.radial_segments = 8
	shaft.rings = 1
	var a := Vector3(0.258, 0.000, 0.158)
	var c := Vector3(0.300, 0.020, -0.150)
	var dir := c - a
	var shaft_basis := Basis(Quaternion(Vector3.UP, dir.normalized()))
	tool.append_from(shaft, 0, Transform3D(shaft_basis, (a + c) * 0.5))
	var vane := SphereMesh.new()
	vane.radius = 1.0
	vane.height = 2.0
	vane.radial_segments = 8
	vane.rings = 3
	# Лопасти опахала: широкое перо у основания, уже к кончику; чуть развёрнуты
	# ребром, чтобы давали объём в боковых видах.
	var roll := Basis(Vector3.BACK, -0.22)
	for part: Array in [
		[Vector3(0.286, 0.0145, -0.022), Vector3(0.052, 0.012, 0.102), 0.10],
		[Vector3(0.291, 0.0170, -0.070), Vector3(0.046, 0.011, 0.070), 0.12],
		[Vector3(0.296, 0.0190, -0.108), Vector3(0.032, 0.009, 0.048), 0.14],
		[Vector3(0.299, 0.0205, -0.136), Vector3(0.017, 0.007, 0.026), 0.15],
	]:
		var pos: Vector3 = part[0]
		var radii: Vector3 = part[1]
		tool.append_from(vane, 0, Transform3D(
			roll * Basis(Vector3.UP, float(part[2])) * Basis.from_scale(radii), pos))
	return tool.commit()


## Склеить меши с одинаковыми атрибутами (вершины/нормали/индексы), сдвинув каждый.
func _merge_translated(parts: Array) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var indices := PackedInt32Array()
	for part in parts:
		var src: Array = (part[0] as Mesh).surface_get_arrays(0)
		var offset: Vector3 = part[1]
		var base := verts.size()
		for v in (src[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			verts.append(v + offset)
		norms.append_array(src[Mesh.ARRAY_NORMAL])
		for k in (src[Mesh.ARRAY_INDEX] as PackedInt32Array):
			indices.append(base + k)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Загнутый уголок листа: приподнимает и подтягивает угол (+X, +Z).
func _page_curl(q: Vector2) -> Vector3:
	var dist := ((SHEET_HALF.x - q.x) + (SHEET_HALF.y - q.y)) * 0.5
	var t := clampf((CURL_LEN - dist) / CURL_LEN, 0.0, 1.0)
	var k := t * t
	return Vector3(-CURL_PULL * 0.7071 * k, CURL_LIFT * k, -CURL_PULL * 0.7071 * k)


## Скруглённая в плане пластина (XZ) толщиной y0..y1 с гладкими нормалями.
## curl — загнуть угол (+X, +Z). Пластина строится кольцами к центру;
## simple — облегчённый вариант для мелких штрихов (3 кольца).
func _rounded_slab(hw: float, hd: float, y0: float, y1: float, corner: float,
		arc: int, side: int, curl := false, simple := false) -> ArrayMesh:
	var pts: Array[Vector2] = []
	for c in 4:
		var cx := (hw - corner) * (1.0 if c == 0 or c == 3 else -1.0)
		var cz := (hd - corner) * (1.0 if c == 0 or c == 1 else -1.0)
		var a0 := float(c) * PI * 0.5
		for j in arc + 1:
			var a := a0 + PI * 0.5 * float(j) / float(arc)
			pts.append(Vector2(cx + corner * cos(a), cz + corner * sin(a)))
		var nc := (c + 1) % 4
		var nx := (hw - corner) * (1.0 if nc == 0 or nc == 3 else -1.0)
		var nz := (hd - corner) * (1.0 if nc == 0 or nc == 1 else -1.0)
		var a1 := float(nc) * PI * 0.5
		var start := pts[pts.size() - 1]
		var end := Vector2(nx + corner * cos(a1), nz + corner * sin(a1))
		for j in range(1, side):
			pts.append(start.lerp(end, float(j) / float(side)))
	var n := pts.size()
	var scales := [1.0, 0.5, 0.0] if simple \
		else [1.0, 0.90, 0.72, 0.45, 0.0]
	var rings := scales.size()
	var stride := rings * n
	var verts := PackedVector3Array()
	var indices := PackedInt32Array()
	for layer in 2:
		var y := y1 if layer == 0 else y0
		for s in scales:
			for p in pts:
				var q: Vector2 = p * float(s)
				var off := _page_curl(q) if curl else Vector3.ZERO
				verts.append(Vector3(q.x + off.x, y + off.y, q.y + off.z))
	for layer in 2:
		var base_o := layer * stride
		for k in rings - 1:
			for j in n:
				var j1 := (j + 1) % n
				var a := base_o + k * n + j
				var b := base_o + k * n + j1
				var c := base_o + (k + 1) * n + j1
				var d := base_o + (k + 1) * n + j
				if layer == 0:
					indices.append_array(PackedInt32Array([a, b, c, a, c, d]))
				else:
					indices.append_array(PackedInt32Array([a, c, b, a, d, c]))
	# Торец по контуру: нижнее кольцо (слой 1) и верхнее кольцо (слой 0).
	for j in n:
		var j1 := (j + 1) % n
		var a := stride + j
		var b := stride + j1
		var c := j1
		var d := j
		indices.append_array(PackedInt32Array([a, b, c, a, c, d]))
	return _smooth_mesh(verts, indices)


func _mat(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


func _band_material() -> StandardMaterial3D:
	var material := _mat(BAND_COLOR, 0.35)
	material.metallic = 0.7
	return material


func _ink_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = INK_COLOR
	material.roughness = 0.9
	return material


func _build_light() -> void:
	_glow = OmniLight3D.new()
	_glow.name = "Glow"
	_glow.position = Vector3(0.0, 0.72, 0.0)
	_glow.light_color = GLOW_COLOR
	_glow.light_energy = GLOW_ENERGY
	_glow.omni_range = GLOW_RANGE
	_glow.omni_attenuation = 2.4
	_glow.shadow_enabled = false
	add_child(_glow)


func _build_collision() -> void:
	# Коробка по камню и листу: игрок смотрит сверху вниз и уверенно ловит [E].
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.95, 0.7, 0.8)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 0.35, 0.0)
	add_child(collision)


# ---------------------------------------------------------------------------
# Видимость и анимация
# ---------------------------------------------------------------------------

func _on_state_changed(_topic: String) -> void:
	_refresh_visibility()


func _refresh_visibility() -> void:
	var available := is_available()
	visible = available
	set_process(available)
	for child in get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = not available


func _process(delta: float) -> void:
	_time += delta
	if _page_pivot != null:
		# Ветерок шевелит лист: наклон в двух осях и микроподъём.
		_page_pivot.rotation.z = sin(_time * 1.3) * PAGE_SWAY
		_page_pivot.rotation.x = sin(_time * 0.9 + 1.2) * PAGE_SWAY * 0.6
		_page_pivot.position.y = PAGE_LIFT + sin(_time * 1.7) * 0.008
	if _glow != null:
		_glow.light_energy = GLOW_ENERGY + sin(_time * 2.1) * GLOW_SWAY
	if _page_material != null:
		_page_material.emission_energy_multiplier = PAGE_EMISSION + sin(_time * 2.1) * 0.006
