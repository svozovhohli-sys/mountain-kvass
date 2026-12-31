extends InteractableBase
## Ярмарка на перевале (Акт IV): три этапа (весна / лето / осень), судьи
## просят квас «к жаре», «к мясу» и «детям» — игрок сдаёт партию из трёх
## сортов (StoryQuests.FAIR_STAGES). После летней ярмарки открывается рецепт
## «Легенды долины» и начинается большой шторм; после осенней — золотой знак
## качества (+20% к цене кваса). Стоит в городе у дороги, видна всегда.

const StoryQuestsScript := preload("res://core/story_quests.gd")
const NODE_GROUP := "fair"
const MINIGAME_LAYER_GROUP := "minigame_layer"
const DIALOG_ID := "fair"
const DialogPlayerScript := preload("res://ui/dialog_player.gd")
const DialogLibraryScript := preload("res://core/dialog_library.gd")

var _dialog: Node = null


func _ready() -> void:
	super._ready()
	add_to_group(NODE_GROUP)
	_build_collider()
	_build_visual()
	EventBus.state_changed.connect(_on_state_changed)
	_refresh()


func _build_collider() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(5.4, 2.6, 2.4)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 1.3, 0.0)
	add_child(collision)


func _mat(color: Color, roughness: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	parent.add_child(instance)


func _cyl(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material,
		rot: Vector3 = Vector3.ZERO) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.rotation = rot
	parent.add_child(instance)


func _build_visual() -> void:
	var stand := Node3D.new()
	stand.name = "Fair"
	add_child(stand)
	var wood := _mat(Color(0.42, 0.29, 0.17))
	var wood_dark := _mat(Color(0.27, 0.19, 0.12))
	var canvas_a := _mat(Color(0.78, 0.30, 0.24), 0.97)
	var canvas_b := _mat(Color(0.90, 0.84, 0.68), 0.97)
	var cloth := _mat(Color(0.24, 0.42, 0.30), 0.97)
	# Два прилавка-навеса по краям и центральный стол с бочонком.
	for side: float in [-1.0, 1.0]:
		var cx := side * 1.75
		for sx: float in [-0.8, 0.8]:
			_box(stand, Vector3(0.10, 2.15, 0.10), Vector3(cx + sx, 1.075, -0.72), wood_dark)
			_box(stand, Vector3(0.10, 2.15, 0.10), Vector3(cx + sx, 1.075, 0.72), wood_dark)
		_box(stand, Vector3(1.85, 0.10, 0.80), Vector3(cx, 0.92, 0.0), wood)
		# Полосатый навес-скат.
		for i in 4:
			var mat := canvas_a if i % 2 == 0 else canvas_b
			_box(stand, Vector3(0.46, 0.08, 1.95), Vector3(cx - 0.69 + float(i) * 0.46, 2.24, -0.05),
				mat)
		# Товар на прилавке: бутылки (цилиндры) и корзинка.
		for b in 3:
			_cyl(stand, 0.07, 0.32, Vector3(cx - 0.5 + float(b) * 0.22, 1.13, 0.05), cloth)
		_cyl(stand, 0.16, 0.22, Vector3(cx + 0.48, 1.08, 0.0), wood)
	# Центральная арка с вывеской.
	_box(stand, Vector3(0.14, 2.7, 0.14), Vector3(-0.55, 1.35, 0.5), wood_dark)
	_box(stand, Vector3(0.14, 2.7, 0.14), Vector3(0.55, 1.35, 0.5), wood_dark)
	_box(stand, Vector3(1.70, 0.36, 0.10), Vector3(0.0, 2.52, 0.5), canvas_a)
	var title := "ЯРМАРКА"
	var sign := Label3D.new()
	sign.name = "Sign"
	sign.text = title
	sign.font_size = 64
	sign.pixel_size = 0.0034
	sign.modulate = Color(1.0, 0.94, 0.78)
	sign.outline_size = 12
	sign.outline_modulate = Color(0.12, 0.08, 0.05)
	# Ярмарка стоит на южной обочине и смотрит на север, к дороге (+Z):
	# надпись вынесена перед щитом (z = 0.57), иначе прячется за доской.
	sign.position = Vector3(0.0, 2.52, 0.58)
	stand.add_child(sign)
	# Флажки-гирлянда между стойками.
	for i in 6:
		var mat := canvas_a if i % 2 == 0 else canvas_b
		_box(stand, Vector3(0.18, 0.18, 0.04), Vector3(-0.75 + float(i) * 0.30, 2.05, 0.55), mat)


func _on_state_changed(_topic: String) -> void:
	_refresh()


func _refresh() -> void:
	pass


func get_prompt(_player: Node) -> String:
	if not StoryQuestsScript.fair_open():
		return "Ярмарка откроется в Акте IV"
	var next: Dictionary = StoryQuestsScript.fair_next()
	if next.is_empty():
		return "Ярмарка: все три этапа пройдены"
	return "[E] Ярмарка: «%s»" % String(next.get("title", ""))


func interact(_player: Node) -> void:
	if _dialog != null:
		return
	if not StoryQuestsScript.fair_open():
		_show_dialog(_player, "closed")
		return
	var next: Dictionary = StoryQuestsScript.fair_next()
	if next.is_empty():
		_show_dialog(_player, "done")
		return
	var items: Dictionary = next.get("items", {})
	var tree := get_tree()
	if StoryQuestsScript.has_items(tree, global_position, items):
		var result: Dictionary = StoryQuestsScript.fair_deliver(tree, global_position)
		if bool(result.get("ok", false)):
			_show_dialog(_player, "delivered", [
				String(next.get("result", "Партия принята!")),
				"Награда: +%d ₽" % int(result.get("reward", 0)),
			])
			return
	var missing := StoryQuestsScript.missing_text(tree, global_position, items)
	_show_dialog(_player, "missing", [
		"%s — %s" % [String(next.get("title", "")), String(next.get("request", ""))],
		"Не хватает: %s. Принеси партию к прилавку (руки, тачка или пикап рядом)." % missing,
	])


func _show_dialog(player: Node, node: String, lines: Array = []) -> void:
	var dialog: Node = DialogPlayerScript.new()
	dialog.name = "FairDialog"
	dialog.finished.connect(_on_dialog_finished)
	dialog.cancelled.connect(_on_dialog_finished)
	_dialog = dialog
	var layer := get_tree().get_first_node_in_group(MINIGAME_LAYER_GROUP)
	if layer != null:
		layer.add_child(dialog)
	else:
		get_tree().root.add_child(dialog)
	dialog.call("open", DialogLibraryScript.load_script(DIALOG_ID), {
		"id": DIALOG_ID, "title": "Ярмарка на перевале", "speaker": "Ярмарка на перевале",
		"npc": self, "player": player, "start": node, "lines": lines, "camera": true,
	})


func _on_dialog_finished(_result: Variant = {}) -> void:
	if _dialog != null:
		if is_instance_valid(_dialog):
			_dialog.queue_free()
		_dialog = null
