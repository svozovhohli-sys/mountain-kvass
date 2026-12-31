extends Node3D
## Ворота лесопилки: проём в стене хребта у западного портала дороги (x -70,
## z 59). Открываются после выплаты 50 000 ₽ (Story.FLAG_SAWMILL_UNLOCKED):
## коллизии стены у проёма выключаются, тёмный задник и каменный завал
## скрываются. act2_done тоже считается открытием — старые сейвы, где Акт II
## закрылся сразу по деньгам, не остаются с запертым проёмом.
## Коллизии и задник передаёт ValleyBuilder; тест вызывает apply() без сцены.

const StoryScript := preload("res://core/story.gd")
## Группа, по которой ворота можно перечитать снаружи (как city_gate).
const GROUP := "sawmill_gate"
## Точка завала в мировых координатах: в глубине проёма, перед задником.
const ROCKFALL_POSITION := Vector3(-72.2, 0.0, 59.0)
## Сид процедурного завала: один и тот же при каждом запуске, но камни разные.
const ROCKFALL_SEED := 730219

## Коллизии стены хребта, перекрывающие проём лесопилки.
var wall_shapes: Array[CollisionShape3D] = []
## Задник портала (тёмная заглушка), скрывается при открытии.
var backdrop: Node3D
## Каменный завал в проёме, скрывается вместе с задником.
var rockfall: Node3D


## Открыт ли проход к лесопилке по флагам сюжета (выплачено 50 000 ₽).
static func is_open(flags: Dictionary) -> bool:
	return bool(flags.get(StoryScript.FLAG_SAWMILL_UNLOCKED, false)) \
		or bool(flags.get(StoryScript.FLAG_ACT2_DONE, false))


## Привести проём к состоянию флага. Возвращает true, если проём открыт.
func apply(flags: Dictionary) -> bool:
	var open := is_open(flags)
	for shape in wall_shapes:
		if not is_instance_valid(shape):
			continue
		# В дереве физику меняем отложенно, вне сцены (тест) — сразу.
		if shape.is_inside_tree():
			shape.set_deferred("disabled", open)
		else:
			shape.disabled = open
	if is_instance_valid(backdrop):
		backdrop.visible = not open
	if rockfall != null:
		rockfall.visible = not open
	return open


## Перечитать флаги WorldState (вызывается при загрузке и по state_changed).
func refresh() -> void:
	apply(WorldState.quest_flags)


func _ready() -> void:
	add_to_group(GROUP)
	_build_rockfall()
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(refresh)
	refresh()


func _on_state_changed(_topic: String) -> void:
	refresh()


## Каменный завал в проёме: стена из ~40 РАЗНЫХ валунов (у каждого свой
## случайный многогранник, размер, поворот и оттенок), один меш с цветом в
## вершинах (1 draw call). Закрывает проём целиком — от земли до перемычки и
## от стены до стены, чтобы тёмного тоннеля за камнями не было видно; спереди
## осыпь вывалившихся на дорогу камней.
func _build_rockfall() -> void:
	rockfall = Node3D.new()
	rockfall.name = "Rockfall"
	rockfall.position = ROCKFALL_POSITION
	add_child(rockfall)
	var rng := RandomNumberGenerator.new()
	rng.seed = ROCKFALL_SEED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Тёмная «засыпка» за валунами: в щелях между камнями видна не чёрная
	# заглушка тоннеля, а тёмная порода в тени.
	_append_box(st, Vector3(0.10, 1.85, 0.0), Vector3(0.10, 4.5, 7.6), Color(0.13, 0.115, 0.10))
	# Основная стена: 5 рядов по 6 валунов (z -2.75..+2.75, шаг 1.1; y 0.42..3.34,
	# шаг 0.73) с разбросом: соседи перекрываются, просветов нет.
	for row in 5:
		for col in 6:
			var z := -2.75 + 1.10 * float(col) + rng.randf_range(-0.24, 0.24)
			var y := 0.42 + 0.73 * float(row) + rng.randf_range(-0.14, 0.14)
			var radii := Vector3(rng.randf_range(0.66, 0.88), rng.randf_range(0.60, 0.82),
				rng.randf_range(0.76, 1.02))
			var center := Vector3(0.44 + rng.randf_range(-0.14, 0.12), y, z)
			_append_rock(st, rng, center, radii)
	# Верхний ряд — три камня под самую перемычку (y ~3.6): прячутся за рамой
	# проёма, но закрывают тёмный зазор сверху.
	for k in 3:
		var top_z := -1.9 + 1.9 * float(k) + rng.randf_range(-0.15, 0.15)
		_append_rock(st, rng, Vector3(0.48 + rng.randf_range(-0.1, 0.1), 3.62, top_z),
			Vector3(rng.randf_range(0.70, 0.85), rng.randf_range(0.55, 0.70),
				rng.randf_range(0.90, 1.10)))
	# Осыпь у портала: камни вывалились из проёма на дорогу, середина кучи
	# выпирает навстречу.
	for k in 9:
		var side := -1.0 if k % 2 == 0 else 1.0
		var out_z := side * rng.randf_range(0.4, 2.9)
		var rx := rng.randf_range(0.34, 0.66)
		var ry := rx * rng.randf_range(0.70, 0.95)
		var out_x := 1.92 + rng.randf_range(0.0, 0.62)
		_append_rock(st, rng, Vector3(out_x, ry * 0.72, out_z),
			Vector3(rx, ry, rng.randf_range(0.42, 0.80)))
	for k in 3:
		var big_z := -2.1 + 2.0 * float(k) + rng.randf_range(-0.3, 0.3)
		var big_r := rng.randf_range(0.52, 0.72)
		_append_rock(st, rng, Vector3(1.52 + rng.randf_range(0.0, 0.25), big_r * 0.68, big_z),
			Vector3(big_r, big_r * 0.82, big_r * rng.randf_range(0.95, 1.15)))
	var instance := MeshInstance3D.new()
	instance.name = "Rocks"
	instance.mesh = st.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.92
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rockfall.add_child(instance)


## Грань бокса (плоская нормаль, один цвет) — для тёмной засыпки за камнями.
func _append_box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var p: Array = []
	for x in [-h.x, h.x]:
		for yz in [Vector2(-h.y, -h.z), Vector2(h.y, -h.z), Vector2(h.y, h.z), Vector2(-h.y, h.z)]:
			p.append(center + Vector3(x, yz.x, yz.y))
	var faces := [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
	for f: Array in faces:
		for tri in [[f[0], f[1], f[2]], [f[0], f[2], f[3]]]:
			var a: Vector3 = p[tri[0]]
			var b: Vector3 = p[tri[1]]
			var c: Vector3 = p[tri[2]]
			var normal := (b - a).cross(c - a).normalized()
			if normal.dot((a + b + c) / 3.0 - center) < 0.0:
				var swap := b
				b = c
				c = swap
				normal = -normal
			for v in [a, c, b]:
				st.set_color(color)
				st.set_normal(normal)
				st.add_vertex(v)


## Один валун-многогранник: сплюснутый книзу шар с рваным радиусом по вершинам
## (каждый камень свой), плоские грани с разным тоном — читается колотым камнем.
## center и radii — в системе rockfall (его начало = ROCKFALL_POSITION).
func _append_rock(st: SurfaceTool, rng: RandomNumberGenerator, center: Vector3, radii: Vector3) -> void:
	var warm := rng.randf()
	var shade := rng.randf_range(0.84, 1.06)
	var base := Color(0.44, 0.43, 0.41).lerp(Color(0.58, 0.50, 0.40), warm)
	base = Color(base.r * shade, base.g * shade, base.b * shade)
	var seg := 7
	var rings := 5
	var basis := Basis(Vector3.UP, rng.randf() * TAU)
	var grid: Array = []
	for r in rings + 1:
		var lat := -PI * 0.5 + PI * float(r) / float(rings)
		var row: Array = []
		for s in seg:
			var lon := TAU * float(s) / float(seg)
			var dir := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
			var k := rng.randf_range(0.76, 1.16) if r > 0 and r < rings else rng.randf_range(0.94, 1.08)
			var p := dir * k
			if p.y < -0.5:
				p.y = -0.5 - (p.y + 0.5) * 0.4
			row.append(center + basis * Vector3(p.x * radii.x, p.y * radii.y, p.z * radii.z))
		grid.append(row)
	for r in rings:
		for s in seg:
			var t := (s + 1) % seg
			_rock_tri(st, rng, grid[r][s], grid[r][t], grid[r + 1][t], center, base)
			_rock_tri(st, rng, grid[r][s], grid[r + 1][t], grid[r + 1][s], center, base)


## Грань валуна: плоская нормаль наружу, свой оттенок; нижние грани темнее.
func _rock_tri(st: SurfaceTool, rng: RandomNumberGenerator, a: Vector3, b: Vector3,
		c: Vector3, center: Vector3, base: Color) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1e-10:
		return
	normal = normal.normalized()
	if normal.dot((a + b + c) / 3.0 - center) < 0.0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	var tone := rng.randf_range(0.86, 1.08)
	if normal.y < -0.25:
		tone *= 0.80
	var col := Color(minf(base.r * tone, 1.0), minf(base.g * tone, 1.0), minf(base.b * tone, 1.0))
	for v in [a, c, b]:
		st.set_color(col)
		st.set_normal(normal)
		st.add_vertex(v)
