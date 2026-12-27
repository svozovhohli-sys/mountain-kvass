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

var _label_materials: Array[StandardMaterial3D] = []
var _bottles_root: Node3D
var _upgrade_visual: Node3D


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
	var count := mini(BOTTLE_COUNT, ready)
	_apply_label(label_id, count)
	WorldState.apply_intent({
		"action": "set_station",
		"station_id": station_id,
		"data": {"state": "stamped", "payload": {"label_id": label_id, "count": count}},
	})
	EventBus.notification.emit("Штамп: этикетка размножена на %d шт." % count)


## Публичная: сколько готовых бутылок кваса (классика + окрошечный) ждёт этикетку.
## Считаем физический слой: руки игрока, ближайшая тачка и кузов пикапа —
## иначе принесённая с розлива бутылка не штамповалась бы.
func ready_bottle_count(_player: Node = null) -> int:
	var total := 0
	for item_id in BOTTLE_IDS:
		total += count_input(item_id)
	return total


# ---------------------------------------------------------------------------
# Визуал штампа (UpgradeVisual): ручной пресс с металлическим основанием
# ---------------------------------------------------------------------------

func _build_upgrade_visual() -> void:
	_upgrade_visual = Node3D.new()
	_upgrade_visual.name = "UpgradeVisual"
	_upgrade_visual.position = UPGRADE_POS
	_upgrade_visual.visible = _has_stamp()
	add_child(_upgrade_visual)

	var steel := _upgrade_material(Color(0.55, 0.57, 0.6), 0.85, 0.35)
	var dark := _upgrade_material(Color(0.22, 0.22, 0.24), 0.9, 0.5)
	var birch := _upgrade_material(Color(0.78, 0.62, 0.42), 0.8, 0.0)
	var paper := _upgrade_material(Color(0.96, 0.95, 0.9), 0.95, 0.0)
	var ink := _upgrade_material(Color(0.7, 0.12, 0.1), 0.95, 0.0)

	# Металлическое основание.
	_upgrade_box(_upgrade_visual, Vector3(0.14, 0.012, 0.14), Vector3(0.0, 0.006, 0.0), steel)
	# Стопка чистых этикеток под штампом.
	for i in 4:
		_upgrade_box(_upgrade_visual, Vector3(0.10, 0.004, 0.08),
			Vector3(0.0, 0.014 + 0.004 * float(i), -0.01), paper)
	# Подушечка с краской на передней кромке основания.
	_upgrade_box(_upgrade_visual, Vector3(0.06, 0.008, 0.03), Vector3(0.0, 0.016, 0.05), ink)
	# Две стойки и поперечина рамы.
	for x: float in [-0.05, 0.05]:
		_upgrade_cylinder(_upgrade_visual, 0.007, 0.104, Vector3(x, 0.064, -0.05), steel)
	_upgrade_box(_upgrade_visual, Vector3(0.12, 0.012, 0.02), Vector3(0.0, 0.116, -0.05), dark)
	# Штемпельная головка и шток.
	_upgrade_cylinder(_upgrade_visual, 0.008, 0.074, Vector3(0.0, 0.079, -0.01), steel)
	_upgrade_box(_upgrade_visual, Vector3(0.09, 0.012, 0.07), Vector3(0.0, 0.036, -0.01), dark)
	# Рычаг с деревянной ручкой.
	_upgrade_beam(_upgrade_visual, Vector3(0.0, 0.116, -0.05), Vector3(0.0, 0.165, 0.06), 0.008, steel)
	var handle := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.014
	sphere.height = 0.028
	handle.mesh = sphere
	handle.material_override = birch
	handle.position = Vector3(0.0, 0.165, 0.06)
	_upgrade_visual.add_child(handle)


func _upgrade_material(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


func _upgrade_box(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)


func _upgrade_cylinder(parent: Node3D, radius: float, height: float, at: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)


## Тонкая балка от from до to (цилиндр, ориентированный по отрезку).
func _upgrade_beam(parent: Node3D, from: Vector3, to: Vector3, radius: float, mat: Material) -> void:
	var delta := to - from
	var up := delta.normalized()
	var ref := Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x_axis := ref.cross(up).normalized()
	var z_axis := x_axis.cross(up).normalized()
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = delta.length()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = Transform3D(Basis(x_axis, up, z_axis), (from + to) * 0.5)
	parent.add_child(mi)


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


# ---------------------------------------------------------------------------
# 3D-бутылки
# ---------------------------------------------------------------------------

## Стол этикеток из KvassModels: столешница на y = 0.845, коврик — 0.85.
func _build_table() -> void:
	add_child(KvassModels.build_label_table())


func _build_bottles() -> void:
	_bottles_root = Node3D.new()
	_bottles_root.name = "BottlePreview"
	add_child(_bottles_root)

	for index in range(BOTTLE_COUNT):
		# Готовая low-poly бутылка кваса: основание на y = 0, этикетка — дочерний
		# LabelMesh с cull_mode = CULL_DISABLED (виден с обеих сторон).
		var root := KvassModels.build_kvass_bottle(true)
		root.name = "Bottle%d" % (index + 1)
		# Столешница на 0.845, коврик — на 0.85: ставим ровно на коврик, без зазора.
		root.position = Vector3(-0.32 + float(index) * 0.32, 0.85, 0.0)
		_bottles_root.add_child(root)

		var label_mesh := root.get_node_or_null("LabelMesh") as MeshInstance3D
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
