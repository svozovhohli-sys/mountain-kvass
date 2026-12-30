class_name QuestGuide
extends Node3D
## Визуальная навигация обучения: золотистый ромб над текущей целью и
## пунктирная дорожка по полу от игрока к ней.
##
## Узел самостоятельный: valley.gd создаёт его рядом с ValleyLife, а всё
## остальное — внутри. Цель берётся из Story/WorldState (quest_step), поэтому
## после загрузки сейва и смены вехи маркер переезжает сам, без ручных вызовов.
##
## Бюджет draw calls (HD 8670M): ромб — 1 MeshInstance3D, дорожка — 1
## MultiMeshInstance3D (все тики одним вызовом). Материалы простые: ромб
## светится эмиссией, тики — unshaded, тени оба не отбрасывают.
##
## Дорожка пересобирается ~10 раз в секунду (REFRESH_INTERVAL), а не каждый
## кадр: игрок движется плавно, а 40 set_instance_transform в кадр — лишняя
## работа для слабого ноутбука. Ромб при этом анимируется каждый кадр: это
## только поворот и сдвиг одного узла.

## Как часто пересобирать дорожку (секунды). 0.1 = 10 раз в секунду.
const REFRESH_INTERVAL := 0.1
## Тиков в дорожке. Шаг подбирается под дистанцию, поэтому линия всегда
## доходит от игрока до цели, а не обрывается на полпути. 24 хватает при
## MAX_TICK_SPACING: короче — меньше draw-работы на слабом ноутбуке.
const TICK_COUNT := 24
const MIN_TICK_SPACING := 0.55
const MAX_TICK_SPACING := 1.6
## Тики лежат чуть выше полотна тропинок (0.048) и дороги (0.04): иначе на
## стыке плоскостей начинается z-fighting.
const TICK_LIFT := 0.06
const TICK_SIZE := 0.18
const TICK_COLOR := Color(1.0, 0.93, 0.72, 0.85)

const MARKER_COLOR := Color(1.0, 0.80, 0.30)
const MARKER_EMISSION := 1.9
const MARKER_RADIUS := 0.24
const MARKER_HALF_HEIGHT := 0.36
const MARKER_BOB_SPEED := 2.1
const MARKER_BOB_HEIGHT := 0.10
const MARKER_PULSE := 0.06
const MARKER_SPIN_SPEED := 1.1

## Цели вех в мировых координатах долины (совпадают с valley.tscn и
## ValleyBuilder). Высота — над землёй: над верстаком ромб поднят выше крыши
## сарая, иначе снаружи его не видно.
const STEPAN_POSITION := Vector3(19.4, 0.0, 14.4)
const STEPAN_HEIGHT := 2.3
## Печь-котёл-бочка под навесом Степана.
const BREW_POSITION := Vector3(18.5, 0.0, 18.5)
const BREW_HEIGHT := 2.0
const PLOT_POSITION := Vector3(-7.0, 0.0, -2.4)
const PLOT_HEIGHT := 1.6
const WORKBENCH_POSITION := Vector3(10.4, 0.0, -13.9)
const WORKBENCH_HEIGHT := 3.8
## Жители из ValleyBuilder (BABA_NINA_POSITION / MASTER_IGNAT_POSITION).
const NINA_POSITION := Vector3(-5.5, 0.0, 18.0)
const NINA_HEIGHT := 2.0
const IGNAT_POSITION := Vector3(16.0, 0.0, 14.2)
const IGNAT_HEIGHT := 2.1
## Страница тетради за станками у дома Степана (valley.gd →
## NOTEBOOK_PAGE_POSITION). Если узел уже в дереве, точку берём у него, а это
## значение — фолбэк до его появления и в тестах без сцены долины.
const NOTEBOOK_PAGE_FALLBACK_POSITION := Vector3(11.4, 0.0, -16.1)
const NOTEBOOK_PAGE_HEIGHT := 1.2
## Группа узла страницы (NotebookPageScript.NOTEBOOK_GROUP).
const NOTEBOOK_PAGE_GROUP := "notebook_page"
## Завал на лесопилке за западным тоннелем (Акт II): совпадает с
## SawmillZone.BLOCK_X / ROAD_Z. Ромб поднят над брёвнами, чтобы маркер читался
## и с дороги.
const SAWMILL_BLOCK_POSITION := Vector3(-140.0, 0.0, 59.0)
const SAWMILL_BLOCK_HEIGHT := 2.4

## Флаги, которые нужны только гиду (в Story их нет).
const FLAG_SENT_FOR_PAGE := "stepan_sent_for_page"

var _marker: MeshInstance3D
var _line: MultiMeshInstance3D
var _multimesh: MultiMesh
## Поворот тика на 45°: квадратик читается ромбиком, как и маркер.
var _tick_basis := Basis(Vector3.UP, PI * 0.25)

## ValleyBuilder: у него берём высоту рельефа, чтобы тики не висели в воздухе
## и не утопали в холмах. Ссылка необязательна — без неё считаем землю плоской.
var _builder: Node
var _player: Node3D

## Мировая точка цели (без покачивания) — от неё считается и маркер, и линия.
var _target_world := Vector3.ZERO
var _clock := 0.0
var _refresh_timer := 0.0
var _visible := false


func _ready() -> void:
	var parent := get_parent()
	if parent != null:
		_builder = parent.get_node_or_null("ValleyBuilder")
	_build_marker()
	_build_line()
	EventBus.quest_updated.connect(_on_quest_updated)
	EventBus.game_loaded.connect(_on_game_loaded)
	_refresh()


func _process(delta: float) -> void:
	_clock += delta
	_refresh_timer += delta
	if _refresh_timer >= REFRESH_INTERVAL:
		_refresh_timer = 0.0
		_refresh()
	if _visible:
		_animate_marker(delta)


# ---------------------------------------------------------------------------
# Сборка визуала
# ---------------------------------------------------------------------------

## Ромб — октаэдр из 8 треугольников: дешевле любой готовой сферы и точно
## читается как маркер. Нормали считаем по граням и при нужде разворачиваем
## обход вершин, поэтому меш не зависит от порядка точек в списке.
func _build_marker() -> void:
	_marker = MeshInstance3D.new()
	_marker.name = "Marker"
	_marker.mesh = _diamond_mesh()
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	add_child(_marker)


func _build_line() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(TICK_SIZE, 0.02, TICK_SIZE)
	mesh.material = _tick_material()

	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.mesh = mesh
	_multimesh.instance_count = TICK_COUNT
	_multimesh.visible_instance_count = 0

	_line = MultiMeshInstance3D.new()
	_line.name = "Line"
	_line.multimesh = _multimesh
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.visible = false
	add_child(_line)


func _diamond_mesh() -> ArrayMesh:
	var top := Vector3(0.0, MARKER_HALF_HEIGHT, 0.0)
	var bottom := Vector3(0.0, -MARKER_HALF_HEIGHT, 0.0)
	var ring := [
		Vector3(MARKER_RADIUS, 0.0, 0.0),
		Vector3(0.0, 0.0, MARKER_RADIUS),
		Vector3(-MARKER_RADIUS, 0.0, 0.0),
		Vector3(0.0, 0.0, -MARKER_RADIUS),
	]
	var faces := [
		[top, ring[0], ring[1]], [top, ring[1], ring[2]],
		[top, ring[2], ring[3]], [top, ring[3], ring[0]],
		[bottom, ring[1], ring[0]], [bottom, ring[2], ring[1]],
		[bottom, ring[3], ring[2]], [bottom, ring[0], ring[3]],
	]

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for face in faces:
		var a: Vector3 = face[0]
		var b: Vector3 = face[1]
		var c: Vector3 = face[2]
		var normal := (b - a).cross(c - a)
		# Октаэдр выпуклый и стоит в начале координат: если нормаль смотрит
		# внутрь, значит обход вершин обратный — меняем b и c местами.
		if normal.dot((a + b + c) / 3.0) < 0.0:
			var swap := b
			b = c
			c = swap
			normal = -normal
		normal = normal.normalized()
		vertices.append(a)
		vertices.append(b)
		vertices.append(c)
		normals.append(normal)
		normals.append(normal)
		normals.append(normal)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _marker_material())
	return mesh


func _marker_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = MARKER_COLOR
	material.emission_enabled = true
	material.emission = MARKER_COLOR
	material.emission_energy_multiplier = MARKER_EMISSION
	material.roughness = 0.6
	material.disable_receive_shadows = true
	return material


func _tick_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = TICK_COLOR
	material.disable_receive_shadows = true
	return material


# ---------------------------------------------------------------------------
# Обновление цели
# ---------------------------------------------------------------------------

## Веха -> мировая точка. Ромб — только для учебных целей (первые шаги
## знакомства с хозяйством, уроки Нины и Игната, страница тетради). Долговой
## этап (pay_debt), финал и свободная игра маркер не показывают: игрок платит
## сам. Исключение — Степан или страница тетради, если они ждут игрока.
## Пустой словарь — цель не показываем.
func _resolve_target() -> Dictionary:
	var step := String(WorldState.quest_step)
	if step == Story.STEP_FREEPLAY or step == Story.STEP_ENDING:
		return {}
	# Акт I: тетрадь найдена, Степан ждёт, чтобы её принять.
	if _flag(Story.FLAG_NOTEBOOK_FOUND) and not _flag(Story.FLAG_ACT1_DONE):
		return _stepan_target()
	# Степан отправил за страницей тетради, а её ещё нет.
	if _flag(FLAG_SENT_FOR_PAGE) and not _flag(Story.FLAG_NOTEBOOK_FOUND):
		return _notebook_page_target()
	# Тоннель к лесопилке открыт (50 000 ₽, act2_done), а завал брёвен ещё не
	# разобран — ведём к завалу за западным порталом.
	if _flag(Story.FLAG_ACT2_DONE) and not _flag(Story.FLAG_SAWMILL_CLEARED):
		return {"position": SAWMILL_BLOCK_POSITION, "height": SAWMILL_BLOCK_HEIGHT}
	if step == Story.STEP_PAY_DEBT:
		return {}
	if step == Story.STEP_INTRO or step == Story.STEP_STEPAN_REWARD:
		return _stepan_target()
	if step == Story.STEP_GROW_RYE:
		return {"position": PLOT_POSITION, "height": PLOT_HEIGHT}
	if step == Story.STEP_FIRST_SALE:
		# Первую партию из 6 бутылок классики покупает Степан.
		return _stepan_target()
	if step == Story.STEP_FIRST_MACHINE or step == Story.STEP_AUTOMATE:
		# После награды: уроки Нины и Игната, затем верстак.
		if not _flag(Story.FLAG_NINA_QUEST_DONE):
			return {"position": NINA_POSITION, "height": NINA_HEIGHT}
		if not _flag(Story.FLAG_IGNAT_QUEST_DONE):
			return {"position": IGNAT_POSITION, "height": IGNAT_HEIGHT}
		return {"position": WORKBENCH_POSITION, "height": WORKBENCH_HEIGHT}
	return {}


func _stepan_target() -> Dictionary:
	return {"position": STEPAN_POSITION, "height": STEPAN_HEIGHT}


## Цель — страница тетради. Узел мог ещё не появиться (valley.gd создаёт его
## отложенно), поэтому без него берём фолбэк-координату из valley.gd.
func _notebook_page_target() -> Dictionary:
	var tree := get_tree()
	var page: Node3D = null
	if tree != null:
		page = tree.get_first_node_in_group(NOTEBOOK_PAGE_GROUP) as Node3D
	if page != null:
		var point := page.global_position
		return {"position": Vector3(point.x, 0.0, point.z), "height": NOTEBOOK_PAGE_HEIGHT}
	return {"position": NOTEBOOK_PAGE_FALLBACK_POSITION, "height": NOTEBOOK_PAGE_HEIGHT}


func _flag(flag: String) -> bool:
	return bool(WorldState.quest_flags.get(flag, false))


func _refresh() -> void:
	if _marker == null or _line == null:
		return
	var target := _resolve_target()
	if target.is_empty():
		_set_visible(false)
		return

	var position: Vector3 = target["position"]
	var height := float(target["height"])
	_target_world = Vector3(
		position.x, _ground_height(position.x, position.z) + height, position.z
	)
	_marker.global_position = _target_world
	_marker.scale = Vector3.ONE
	_set_visible(true)
	_refresh_line()


func _refresh_line() -> void:
	var player := _get_player()
	if player == null:
		_multimesh.visible_instance_count = 0
		return

	# MultiMesh живёт в локальных координатах узла, а игрок и цель — в мировых.
	var from := to_local(player.global_position)
	var to := to_local(_target_world)
	from.y = 0.0
	to.y = 0.0

	var distance := from.distance_to(to)
	if distance < MIN_TICK_SPACING:
		_multimesh.visible_instance_count = 0
		return

	var spacing := clampf(distance / float(TICK_COUNT), MIN_TICK_SPACING, MAX_TICK_SPACING)
	var count := clampi(int(ceil(distance / spacing)), 1, TICK_COUNT)
	var direction := (to - from) / distance
	for i in range(count):
		var point := from + direction * (spacing * (float(i) + 0.5))
		point.y = _ground_height(point.x, point.z) + TICK_LIFT
		_multimesh.set_instance_transform(i, Transform3D(_tick_basis, point))
	_multimesh.visible_instance_count = count


func _set_visible(value: bool) -> void:
	_visible = value
	if _marker != null:
		_marker.visible = value
	if _line != null:
		_line.visible = value


## Лёгкое покачивание и поворот: маркер «парит», а не висит гвоздём.
func _animate_marker(delta: float) -> void:
	_marker.rotation.y += delta * MARKER_SPIN_SPEED
	var bob := sin(_clock * MARKER_BOB_SPEED) * MARKER_BOB_HEIGHT
	_marker.global_position = _target_world + Vector3(0.0, bob, 0.0)
	var pulse := 1.0 + sin(_clock * MARKER_BOB_SPEED * 1.7) * MARKER_PULSE
	_marker.scale = Vector3(pulse, pulse, pulse)


# ---------------------------------------------------------------------------
# Помощники
# ---------------------------------------------------------------------------

## Высота рельефа из ValleyBuilder: тики повторяют землю, а не режут холмы.
## Без билдера (отдельная сцена, тесты) считаем землю плоской.
func _ground_height(x: float, z: float) -> float:
	# За пределами сетки долины (±120) земля плоская: город и лесопилка стоят
	# на нуле, а terrain_height там — уже склон хребта.
	if x < -120.0 or x > 120.0:
		return 0.0
	if _builder != null and _builder.has_method("terrain_height"):
		return float(_builder.call("terrain_height", x, z))
	return 0.0


func _get_player() -> Node3D:
	if _player != null and is_instance_valid(_player):
		return _player
	_player = get_tree().get_first_node_in_group("player") as Node3D
	return _player


func _on_quest_updated(_step_id: String, _text: String) -> void:
	_refresh()


func _on_game_loaded() -> void:
	_refresh()
