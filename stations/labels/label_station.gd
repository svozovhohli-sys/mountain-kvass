class_name LabelStation
extends StationInteractable
## Стол этикеток (этап 6): [E] — открыть 2D-холст, [R] — штамп на партию.
##
## На столе стоят три низкополигональные бутылки. Сохранённая этикетка сразу
## ложится на них отдельным StandardMaterial3D (albedo_texture +
## cull_mode = CULL_DISABLED), поэтому рисунок виден в мире, а не в меню.
##
## Скрафченный «Штамп этикеток» (machine_id = label_stamp) даёт [R]:
## мгновенно копирует активную этикетку на партию готовых бутылок — это
## автоматизация времени, не качества (DESIGN.md §4.7). Визуал штампа —
## отдельная нода UpgradeVisual (ручной пресс на столе), видна только при
## собранном штампе.
##
## Партию задаёт то, что реально лежит рядом со станком (руки, тачка, кузов):
## штампуется min(BOTTLE_COUNT, найденных готовых бутылок кваса). Нет бутылок —
## нет штамповки (иначе стол клеил этикетки на воздух).
##
## Штамп НЕ спавнит и не съедает бутылки: он только копирует этикетку на уже
## существующую партию, никаких фейковых или неподбираемых дубликатов и никакого дюпа.

const HutorScript := preload("res://core/hutor.gd")
const BOTTLE_COUNT := 3
## Все сорта кваса, которые штампуются на столе: классика, окрошечный, ягодный
## и травяной. Список нужен только для подсчёта готовой тары рядом со станком.
const BOTTLE_IDS: Array[String] = [
	"bottle_kvass_classic", "bottle_kvass_okroshka",
	"bottle_kvass_berry", "bottle_kvass_herbal",
]

## Ручной пресс-штамп: стоит на столе справа-спереди, не перекрывая превью-бутылки
## (они на x = -0.32..0.32, z = 0) и краску/кружку (z < -0.2).
const UPGRADE_POS := Vector3(-0.52, 0.85, 0.16)

const _VC_MATTE := 0
const _VC_METAL := 1
const _VC_GLASS := 2

var _label_materials: Array[StandardMaterial3D] = []
var _bottles_root: Node3D
var _upgrade_visual: Node3D
## Накопитель статичных мешей: вид материала → [вершины, нормали, цвета, индексы].
var _bake_parts: Dictionary = {}
## Общие vertex-color материалы (цвет детали берётся из albedo исходника).
static var _vc_materials: Dictionary = {}


func _ready() -> void:
	super._ready()
	_build_table()
	_build_bottles()
	_build_upgrade_visual()
	EventBus.label_saved.connect(_on_label_saved)
	EventBus.machine_crafted.connect(_on_machine_crafted)
	if not String(WorldState.active_label_id).is_empty():
		_apply_label(WorldState.active_label_id, BOTTLE_COUNT)


func _exit_tree() -> void:
	if EventBus.label_saved.is_connected(_on_label_saved):
		EventBus.label_saved.disconnect(_on_label_saved)
	if EventBus.machine_crafted.is_connected(_on_machine_crafted):
		EventBus.machine_crafted.disconnect(_on_machine_crafted)


func get_prompt(_player: Node) -> String:
	return "[E] Нарисовать этикетку"


func get_alt_prompt(player: Node) -> String:
	if not _has_stamp():
		return ""
	if String(WorldState.active_label_id).is_empty():
		return "[R] Штамп: сначала нарисуйте этикетку"
	if ready_bottle_count(player) <= 0:
		return "[R] Штамп: нужны готовые бутылки кваса"
	return "[R] Штамп: скопировать этикетку на партию"


func interact(player: Node) -> void:
	super.interact(player)


func alt_interact(player: Node) -> void:
	if not _has_stamp():
		EventBus.notification.emit("Нужен штамп этикеток (крафт на верстаке)")
		return
	var label_id := String(WorldState.active_label_id)
	if label_id.is_empty():
		EventBus.notification.emit("Сначала нарисуйте этикетку")
		return
	# Штампуем только готовые бутылки: из инвентаря или принесённые в руках.
	var ready := ready_bottle_count(player)
	if ready <= 0:
		EventBus.notification.emit("Нет бутылок для штамповки!")
		return
	var count := mini(stamp_limit(), ready)
	_apply_label(label_id, count)
	WorldState.apply_intent({
		"action": "set_station",
		"station_id": station_id,
		"data": {"state": "stamped", "payload": {"label_id": label_id, "count": count}},
	})
	EventBus.notification.emit("Штамп: этикетка размножена на %d шт." % count)
	HutorScript.note_use("labels")


## Сколько бутылок штампует один ход: 3 базово, тир 2–3 — 6 и 9.
func stamp_limit() -> int:
	return BOTTLE_COUNT + tier_bonus() * BOTTLE_COUNT


## Публичная: сколько готовых бутылок кваса (классика + окрошечный) ждёт этикетку.
## Считаем физический слой: руки игрока, ближайшая тачка и кузов пикапа —
## иначе принесённая с розлива бутылка не штамповалась бы.
func ready_bottle_count(_player: Node = null) -> int:
	var total := 0
	for item_id in BOTTLE_IDS:
		total += count_input(item_id)
	return total


# ---------------------------------------------------------------------------
# Визуал штампа (UpgradeVisual): ручной винтовой пресс-штамп
# ---------------------------------------------------------------------------

func _build_upgrade_visual() -> void:
	var b := KvassModels.Builder.new()
	# Дубовая подставка (низ на y = -0.005: доска стола 0.845, коврик 0.85).
	b.box("oak", Vector3(0.0, 0.005, -0.005), Vector3(0.200, 0.020, 0.200))
	b.box("iron", Vector3(0.0, 0.022, -0.005), Vector3(0.172, 0.014, 0.176))
	for sx: float in [-1.0, 1.0]:
		b.cyl("brass", Vector3(sx * 0.068, 0.031, 0.072), 0.009, 0.009, 0.010, 10)
		b.cyl("brass", Vector3(sx * 0.068, 0.031, -0.075), 0.009, 0.009, 0.010, 10)
	# Стопка чистых этикеток под штампом.
	for i in 5:
		b.box("paper", Vector3(0.0, 0.0308 + 0.0036 * float(i), -0.018),
			Vector3(0.100, 0.0034, 0.070), Vector3(0.0, 3.0 * float(i % 3) - 3.0, 0.0))
	# Латунный лоток с красной штемпельной подушкой на переднем крае.
	b.box("brass", Vector3(0.0, 0.032, 0.058), Vector3(0.112, 0.006, 0.050))
	for sz: float in [-1.0, 1.0]:
		b.box("brass", Vector3(0.0, 0.042, 0.058 + sz * 0.022), Vector3(0.112, 0.014, 0.006))
	for sx: float in [-1.0, 1.0]:
		b.box("brass", Vector3(sx * 0.053, 0.042, 0.058), Vector3(0.006, 0.014, 0.038))
	b.box("red", Vector3(0.0, 0.039, 0.058), Vector3(0.098, 0.008, 0.036))
	# Задние стойки станины и траверса.
	for sx: float in [-1.0, 1.0]:
		b.lathe("iron", Vector3(sx * 0.052, 0.029, -0.078), [Vector2(0.020, 0.0),
			Vector2(0.020, 0.008), Vector2(0.013, 0.014), Vector2(0.011, 0.060),
			Vector2(0.011, 0.125), Vector2(0.016, 0.136), Vector2(0.016, 0.150),
			Vector2(0.012, 0.154)], 12, Vector3.ZERO, true, true)
	b.box("iron", Vector3(0.0, 0.190, -0.045), Vector3(0.150, 0.026, 0.090))
	# Латунная гайка, винт с резьбой и вороток с точёными рукоятями.
	b.lathe("brass", Vector3(0.0, 0.203, -0.020), [Vector2(0.028, 0.0), Vector2(0.028, 0.010),
		Vector2(0.020, 0.016), Vector2(0.020, 0.024)], 14, Vector3.ZERO, false, true)
	var thread: Array = []
	for i in 10:
		thread.append(Vector2(0.0095, 0.010 * float(i)))
		thread.append(Vector2(0.0135, 0.010 * float(i) + 0.005))
	thread.append(Vector2(0.0135, 0.097))
	b.lathe("brass", Vector3(0.0, 0.080, -0.020), thread, 12, Vector3.ZERO, false, false)
	b.cyl("steel", Vector3(0.0, 0.218, -0.020), 0.011, 0.011, 0.030, 12)
	b.cyl("steel", Vector3(0.0, 0.232, -0.020), 0.008, 0.008, 0.160, 10, Vector3(0.0, 0.0, 90.0))
	b.cyl("brass", Vector3(0.0, 0.228, -0.020), 0.020, 0.020, 0.022, 14)
	for sx: float in [-1.0, 1.0]:
		b.lathe("pine", Vector3(sx * 0.038, 0.232, -0.020), [Vector2(0.015, 0.0),
			Vector2(0.019, 0.008), Vector2(0.021, 0.022), Vector2(0.019, 0.036),
			Vector2(0.015, 0.044)], 14, Vector3(0.0, 0.0, -sx * 90.0), true, true)
	# Штемпельная головка: стальная колодка и красная подушка штампа.
	b.box("iron", Vector3(0.0, 0.074, -0.020), Vector3(0.104, 0.016, 0.072))
	b.box("red", Vector3(0.0, 0.060, -0.020), Vector3(0.086, 0.010, 0.056))
	# Собранные KvassModels меши (по ноде на материал) сливаем в 2 поверхности.
	var source := KvassModels._finish(b, "UpgradeVisual")
	_bake_parts = {}
	_bake_add_tree(source, Transform3D.IDENTITY)
	source.free()
	_upgrade_visual = _bake_commit(self, "UpgradeVisual")
	_upgrade_visual.position = UPGRADE_POS
	_upgrade_visual.visible = _has_stamp()


func _on_machine_crafted(_machine_id: String) -> void:
	if _upgrade_visual != null:
		_upgrade_visual.visible = _has_stamp()


# ---------------------------------------------------------------------------
# Мини-игра (холст)
# ---------------------------------------------------------------------------

func _build_minigame(_player: Node) -> MinigameBase:
	var canvas := _shared_canvas()
	if canvas == null:
		EventBus.notification.emit("Стол этикеток недоступен")
		return null
	return canvas


func _shared_canvas() -> MinigameBase:
	var existing := get_tree().get_first_node_in_group("label_canvas")
	if existing is MinigameBase:
		var canvas := existing as MinigameBase
		if canvas.get_parent() != null:
			canvas.reusable = true
		return canvas
	var packed := load("res://ui/label_canvas.tscn") as PackedScene
	if packed == null:
		return null
	var instance := packed.instantiate() as MinigameBase
	if instance != null:
		instance.reusable = true
	return instance


func _apply_minigame_result(result: Dictionary) -> void:
	var label_id := String(result.get("label_id", ""))
	if label_id.is_empty():
		return
	_apply_label(label_id, BOTTLE_COUNT)
	HutorScript.note_use("labels")


# ---------------------------------------------------------------------------
# 3D-бутылки
# ---------------------------------------------------------------------------

## Стол этикеток из KvassModels: столешница на y = 0.845, коврик — 0.85.
func _build_table() -> void:
	# 14 материалов стола сливаются в 3 поверхности: матовое, металл, стекло.
	var table := KvassModels.build_label_table()
	_bake_parts = {}
	_bake_add_tree(table, Transform3D.IDENTITY)
	table.free()
	_bake_commit(self, "LabelTable")


func _build_bottles() -> void:
	_bottles_root = Node3D.new()
	_bottles_root.name = "BottlePreview"
	add_child(_bottles_root)

	_bake_parts = {}
	for index in range(BOTTLE_COUNT):
		# Готовая low-poly бутылка кваса: основание на y = 0, этикетка — дочерний
		# LabelMesh с cull_mode = CULL_DISABLED (виден с обеих сторон).
		var root := KvassModels.build_kvass_bottle(true)
		root.name = "Bottle%d" % (index + 1)
		# Столешница на 0.845, коврик — на 0.85: ставим ровно на коврик, без зазора.
		root.position = Vector3(-0.32 + float(index) * 0.32, 0.85, 0.0)
		_bottles_root.add_child(root)

		var label_mesh := root.get_node_or_null("LabelMesh") as MeshInstance3D
		for child in root.get_children():
			if child != label_mesh:
				# Стекло, пробка, скоба и подложка этикетки — в общий меш тел бутылок.
				_bake_add_mesh(child as MeshInstance3D, Transform3D(Basis.IDENTITY, root.position))
				root.remove_child(child)
				child.free()
		if label_mesh == null:
			continue
		# Имя Label — контракт для тестов и сохранённых сцен.
		label_mesh.name = "Label"

		# Своя копия материала: сюда ложится PNG из холста.
		var label_material := StandardMaterial3D.new()
		label_material.albedo_color = Color(1, 1, 1, 1)
		label_material.roughness = 0.85
		label_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_label_materials.append(label_material)

		label_mesh.material_override = label_material
		label_mesh.visible = false
	_bake_commit(_bottles_root, "Bodies")


static func _vc_material(kind: int) -> StandardMaterial3D:
	if not _vc_materials.has(kind):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color.WHITE
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.85
		if kind == _VC_METAL:
			material.metallic = 0.78
			material.roughness = 0.40
		elif kind == _VC_GLASS:
			material.metallic = 0.1
			material.roughness = 0.13
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_vc_materials[kind] = material
	return _vc_materials[kind]


## Влить меш узла в накопитель; вид поверхности — по albedo исходного материала.
func _bake_add_mesh(source: MeshInstance3D, xform: Transform3D) -> void:
	if source == null or source.mesh == null:
		return
	for s in source.mesh.get_surface_count():
		var material := source.mesh.surface_get_material(s) as StandardMaterial3D
		if material == null:
			continue
		var kind := _VC_MATTE
		if material.albedo_color.a < 0.99:
			kind = _VC_GLASS
		elif material.metallic > 0.3:
			kind = _VC_METAL
		var part: Array = _bake_parts.get(kind, [])
		if part.is_empty():
			part = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
		var arrays: Array = source.mesh.surface_get_arrays(s)
		var src_v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var src_n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var src_i = arrays[Mesh.ARRAY_INDEX]
		var verts: PackedVector3Array = part[0]
		var norms: PackedVector3Array = part[1]
		var colors: PackedColorArray = part[2]
		var indices: PackedInt32Array = part[3]
		var base := verts.size()
		for i in src_v.size():
			verts.append(xform * src_v[i])
			norms.append((xform.basis * src_n[i]).normalized())
			colors.append(material.albedo_color)
		if src_i != null and (src_i as PackedInt32Array).size() > 0:
			for k in src_i:
				indices.append(base + int(k))
		else:
			for i in src_v.size():
				indices.append(base + i)
		part[0] = verts
		part[1] = norms
		part[2] = colors
		part[3] = indices
		_bake_parts[kind] = part


## Обойти дерево KvassModels и влить все его меши в накопитель.
func _bake_add_tree(node: Node3D, parent_xform: Transform3D) -> void:
	var xform := parent_xform * node.transform
	_bake_add_mesh(node as MeshInstance3D, xform)
	for child in node.get_children():
		var child3d := child as Node3D
		if child3d != null:
			_bake_add_tree(child3d, xform)


## Выложить накопленное под новым узлом: по MeshInstance на вид материала.
func _bake_commit(parent: Node, node_name: String) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	var labels := {_VC_MATTE: "Matte", _VC_METAL: "Metal", _VC_GLASS: "Glass"}
	for kind: int in _bake_parts:
		var part: Array = _bake_parts[kind]
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = part[0]
		arrays[Mesh.ARRAY_NORMAL] = part[1]
		arrays[Mesh.ARRAY_COLOR] = part[2]
		arrays[Mesh.ARRAY_INDEX] = part[3]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, _vc_material(kind))
		var instance := MeshInstance3D.new()
		instance.name = labels[kind]
		instance.mesh = mesh
		if kind == _VC_GLASS:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(instance)
	_bake_parts = {}
	parent.add_child(root)
	return root


func _has_stamp() -> bool:
	return (WorldState.machines_built as Array).has("label_stamp")


func _on_label_saved(label_id: String) -> void:
	if _label_materials.is_empty():
		return
	_apply_label(label_id, 1)


func _apply_label(label_id: String, count: int) -> void:
	var texture := LabelStore.get_texture(label_id)
	if texture == null:
		return
	for index in range(mini(count, _label_materials.size())):
		var material := _label_materials[index]
		material.albedo_texture = texture
		material.albedo_color = Color(1, 1, 1, 1)
		var band := _bottles_root.get_node_or_null("Bottle%d/Label" % (index + 1)) as MeshInstance3D
		if band != null:
			band.visible = true
