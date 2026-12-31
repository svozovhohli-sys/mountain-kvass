extends InteractableBase
## Страница тетради деда на камне за сараем: [E] — подобрать.
##
## Первая страница старой тетради — намёк на рецепт горного кваса. Лежит на
## валуне в траве за задней стеной сарая: игрок видит тёплый золотистый огонёк
## из-за угла и сам решает подойти. Модель процедурная и не зависит от ассетов:
## многогранный валун с мхом и камешками, скруглённый лист с загнутым уголком,
## кожаная обложка с корешком и пять строк «чернил».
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

const STONE_COLOR := Color(0.54, 0.55, 0.52)
const PAGE_COLOR := Color(0.94, 0.87, 0.66)
const INK_COLOR := Color(0.36, 0.28, 0.18)
const GLOW_COLOR := Color(1.0, 0.84, 0.48)
const COVER_COLOR := Color(0.36, 0.25, 0.15)
const LEATHER_COLOR := Color(0.44, 0.30, 0.17)
const BAND_COLOR := Color(0.80, 0.63, 0.30)
const MOSS_COLOR := Color(0.25, 0.33, 0.16)

## Камень: 0.9 × 0.36 × 0.72, верх на y = 0.36 — на нём лежит лист.
const STONE_SIZE := Vector3(0.9, 0.36, 0.72)
## Валун и лист на нём повёрнуты на этот угол: лист лежит вдоль длинной оси.
const STONE_YAW_DEG := 11.0
## Лист чуть выше камня, чтобы не мерцал с его гранью (z-fighting).
const PAGE_LIFT := 0.37
const PAGE_SIZE := Vector3(0.42, 0.02, 0.3)
## Мягкий золотистый свет: радиус 3 м по заданию, тень не нужна — у камня нет
## ничего, что стоило бы затенять, а теневой проход только тратит кадр.
const GLOW_ENERGY := 1.0
const GLOW_RANGE := 3.0
## Покачивание и «дыхание» огонька: маленькие амплитуды, чтобы лист не летал.
const PAGE_SWAY := 0.05
const GLOW_SWAY := 0.16

## Лист (локально от центра листа): полуразмеры, толщина и параметры загнутого
## уголка (+X, +Z). Корешок и обложка чуть больше листа и лежат под ним.
const SHEET_HALF := Vector2(0.205, 0.148)
const SHEET_OFFSET_X := 0.014
const SHEET_THICK := 0.008
const CURL_LEN := 0.090
const CURL_LIFT := 0.080
const CURL_PULL := 0.040
const COVER_HALF := Vector2(0.232, 0.166)
const COVER_Y0 := -0.009
const COVER_Y1 := 0.005
const SPINE_X := -0.222
const SPINE_RADIUS := 0.014
const INK_LEFT_X := -0.141
const INK_RADIUS := 0.009
const INK_THICK := 0.0035
## Пять строк «чернил»: длина и Z центра (лист лежит в плоскости XZ).
const INK_LINES := [
	[0.250, -0.086],
	[0.260, -0.041],
	[0.230, 0.004],
	[0.255, 0.049],
	[0.150, 0.094],
]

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

## Валун: тело вращения с шумом по радиусу и высоте (гладкие нормали, 32
## сегмента), плоская площадка сверху под лист. Плюс камешки и мох у подошвы.
func _build_stone() -> void:
	var instance := MeshInstance3D.new()
	instance.name = "Stone"
	instance.mesh = _boulder_mesh()
	instance.material_override = _mat(STONE_COLOR, 0.95)
	# Лёгкий поворот: камень не читается «поставленной коробкой».
	instance.rotation_degrees.y = STONE_YAW_DEG
	add_child(instance)

	var pebbles := MeshInstance3D.new()
	pebbles.name = "Pebbles"
	pebbles.mesh = _blobs_mesh([
		[Vector3(0.38, 0.032, 0.21), Vector3(0.075, 0.045, 0.062), 0.4],
		[Vector3(-0.33, 0.036, -0.24), Vector3(0.07, 0.045, 0.085), -0.5],
		[Vector3(-0.43, 0.024, 0.16), Vector3(0.05, 0.032, 0.05), 0.9],
	])
	pebbles.material_override = _mat(STONE_COLOR.darkened(0.12), 0.95)
	add_child(pebbles)

	var moss := MeshInstance3D.new()
	moss.name = "Moss"
	moss.mesh = _blobs_mesh([
		[Vector3(0.33, 0.025, 0.13), Vector3(0.13, 0.040, 0.10), 0.2],
		[Vector3(-0.27, 0.025, 0.21), Vector3(0.11, 0.035, 0.09), -0.4],
		[Vector3(-0.21, 0.025, -0.25), Vector3(0.12, 0.040, 0.08), 0.6],
		[Vector3(0.18, 0.022, -0.27), Vector3(0.10, 0.030, 0.075), -0.2],
	])
	moss.material_override = _mat(MOSS_COLOR, 1.0)
	add_child(moss)


## Гладкий шум силуэта валуна: 0.55/0.30/0.15 от трёх гармоник, диапазон ±1.
func _stone_wobble(angle: float, level: float) -> float:
	return 0.55 * sin(3.0 * angle + 0.7 + 1.6 * level) \
		+ 0.30 * sin(5.0 * angle + 2.4 - 2.1 * level) \
		+ 0.15 * sin(2.0 * angle - 1.1 + 0.5 * level)


## Валун: 26 сегментов × 10 колец профиля; бока гуляют шумом (выступы, впадины,
## наклон плеч), а верхняя площадка остаётся ровной под обложку.
func _boulder_mesh() -> ArrayMesh:
	var segs := 26
	# Профиль (радиус, высота) в долях полуосей; верх — ровная площадка r=0.70.
	var profile := [
		Vector2(0.0, 0.0), Vector2(0.55, 0.0), Vector2(0.88, 0.11),
		Vector2(0.99, 0.36), Vector2(1.0, 0.53), Vector2(0.98, 0.68),
		Vector2(0.92, 0.82), Vector2(0.83, 0.92), Vector2(0.74, 0.98),
		Vector2(0.70, 1.0), Vector2(0.0, 1.0),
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


## Набор эллипсоидов (камешки, мох): [позиция, полуоси, поворот вокруг Y].
func _blobs_mesh(blobs: Array) -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 9
	ball.rings = 4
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
	_page_material.albedo_color = PAGE_COLOR
	_page_material.roughness = 0.82
	# Слабое свечение самой бумаги: лист заметен и в сумерках, но не светится
	# как лампа — основной свет даёт OmniLight ниже.
	_page_material.emission_enabled = true
	_page_material.emission = GLOW_COLOR
	_page_material.emission_energy_multiplier = 0.25

	# Кожаная обложка под листом.
	var cover := MeshInstance3D.new()
	cover.name = "Cover"
	cover.mesh = _rounded_slab(COVER_HALF.x, COVER_HALF.y, COVER_Y0, COVER_Y1, 0.032, 4, 1)
	cover.material_override = _mat(COVER_COLOR, 0.75)
	_page_pivot.add_child(cover)

	# Корешок: кожаный валик слева и два латунных бинта.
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
	for bz in [-0.10, 0.10]:
		var band := CylinderMesh.new()
		band.top_radius = SPINE_RADIUS + 0.0015
		band.bottom_radius = SPINE_RADIUS + 0.0015
		band.height = 0.012
		band.radial_segments = 12
		band.rings = 1
		band_tool.append_from(band, 0,
			Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0.0, 0.0)), Vector3(0.0, 0.0, bz)))
	bands.mesh = band_tool.commit()
	bands.material_override = _band_material()
	bands.position = Vector3(SPINE_X, 0.0, 0.0)
	_page_pivot.add_child(bands)

	# Лист: скруглённый, с загнутым уголком (+X, +Z).
	var sheet := MeshInstance3D.new()
	sheet.name = "Sheet"
	sheet.mesh = _rounded_slab(SHEET_HALF.x, SHEET_HALF.y, 0.003, 0.003 + SHEET_THICK,
		0.03, 4, 1, true)
	sheet.material_override = _page_material
	sheet.position = Vector3(SHEET_OFFSET_X, 0.0, 0.0)
	_page_pivot.add_child(sheet)

	# Пять строк «чернил»: скруглённые штрихи-плашки, лежат на листе. Все строки
	# одного цвета — один меш и одна поверхность.
	var ink_parts: Array = []
	for index in INK_LINES.size():
		var length: float = INK_LINES[index][0]
		ink_parts.append([
			_rounded_slab(length * 0.5, INK_RADIUS, 0.0, INK_THICK, INK_RADIUS, 1, 1, false, true),
			Vector3(INK_LEFT_X + length * 0.5, 0.0085, float(INK_LINES[index][1])),
		])
	var ink := MeshInstance3D.new()
	ink.name = "Ink"
	ink.mesh = _merge_translated(ink_parts)
	ink.material_override = _ink_material()
	_page_pivot.add_child(ink)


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
	_glow.omni_attenuation = 1.2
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
		_page_material.emission_energy_multiplier = 0.25 + sin(_time * 2.1) * 0.05
