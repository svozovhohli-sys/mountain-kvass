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
## автоматизация времени, не качества (DESIGN.md §4.7).
##
## Партию задаёт ИНВЕНТАРЬ, а не превью: штампуется min(BOTTLE_COUNT, реально
## готовых бутылок кваса). Нет бутылок — нет штамповки (иначе стол клеил
## этикетки на воздух).

const BOTTLE_COUNT := 3
const BOTTLE_IDS: Array[String] = ["bottle_kvass_classic", "bottle_kvass_okroshka"]

var _label_materials: Array[StandardMaterial3D] = []
var _bottles_root: Node3D


func _ready() -> void:
	super._ready()
	_build_table()
	_build_bottles()
	EventBus.label_saved.connect(_on_label_saved)
	if not String(WorldState.active_label_id).is_empty():
		_apply_label(WorldState.active_label_id, BOTTLE_COUNT)


func _exit_tree() -> void:
	if EventBus.label_saved.is_connected(_on_label_saved):
		EventBus.label_saved.disconnect(_on_label_saved)


func get_prompt(_player: Node) -> String:
	return "[E] Нарисовать этикетку"


func get_alt_prompt(_player: Node) -> String:
	if not _has_stamp():
		return ""
	if String(WorldState.active_label_id).is_empty():
		return "[R] Штамп: сначала нарисуйте этикетку"
	if ready_bottle_count() <= 0:
		return "[R] Штамп: нужны готовые бутылки кваса"
	return "[R] Штамп: скопировать этикетку на партию"


func interact(player: Node) -> void:
	super.interact(player)


func alt_interact(_player: Node) -> void:
	if not _has_stamp():
		EventBus.notification.emit("Нужен штамп этикеток (крафт на верстаке)")
		return
	var label_id := String(WorldState.active_label_id)
	if label_id.is_empty():
		EventBus.notification.emit("Сначала нарисуйте этикетку")
		return
	# Штампуем только то, что реально лежит в инвентаре готовым к продаже.
	var ready := ready_bottle_count()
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
func ready_bottle_count() -> int:
	var total := 0
	for item_id in BOTTLE_IDS:
		total += WorldState.get_item_count(item_id)
	return total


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
