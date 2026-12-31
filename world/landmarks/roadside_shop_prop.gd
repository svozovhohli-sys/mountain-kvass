extends InteractableBase
## Своя лавка у дороги (Акт V): строится после Акта IV за 50 000 ₽ + 6 досок
## + 2 улучшенные доски. После постройки [E] открывает ShopUi в режиме
## "own_shop": квас продаётся в один клик по цене с выбранной наценкой
## (по совести +15% / вровень / с наценкой +30%).

const StoryQuestsScript := preload("res://core/story_quests.gd")
const NODE_GROUP := "roadside_shop"

var _dialog: MinigameBase = null
var _visual: Node3D
var _built: Node3D
var _site: Node3D
var _sign: Label3D


func _ready() -> void:
	super._ready()
	add_to_group(NODE_GROUP)
	_build_collider()
	_build_visual()
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(_refresh)
	_refresh()


func _build_collider() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 2.4, 1.8)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 1.2, 0.0)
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


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	var wood := _mat(Color(0.50, 0.36, 0.21))
	var wood_dark := _mat(Color(0.30, 0.21, 0.13))
	var roof := _mat(Color(0.52, 0.27, 0.17))
	var green := _mat(Color(0.16, 0.36, 0.25))
	var amber := _mat(Color(0.42, 0.25, 0.10), 0.3)

	# Место под лавку: штабель досок и столбик-указатель.
	_site = Node3D.new()
	_site.name = "Site"
	_visual.add_child(_site)
	for i in 4:
		_box(_site, Vector3(1.9, 0.08, 0.28), Vector3(0.0, 0.05 + float(i) * 0.09, 0.0), wood)
	_box(_site, Vector3(0.12, 1.5, 0.12), Vector3(1.3, 0.75, 0.3), wood_dark)
	_box(_site, Vector3(0.9, 0.32, 0.06), Vector3(1.3, 1.35, 0.3), green)

	# Готовая лавка: прилавок, навес, вывеска, бутылки.
	_built = Node3D.new()
	_built.name = "Shop"
	_visual.add_child(_built)
	_box(_built, Vector3(2.4, 0.95, 0.75), Vector3(0.0, 0.475, 0.0), wood)
	_box(_built, Vector3(2.7, 0.08, 0.95), Vector3(0.0, 0.99, 0.0), wood_dark)
	for sx: float in [-1.15, 1.15]:
		_box(_built, Vector3(0.12, 2.1, 0.12), Vector3(sx, 1.05, 0.85), wood_dark)
		_box(_built, Vector3(0.12, 2.1, 0.12), Vector3(sx, 1.05, -0.65), wood_dark)
	_box(_built, Vector3(2.9, 0.12, 1.9), Vector3(0.0, 2.14, 0.10), roof)
	_box(_built, Vector3(2.5, 0.34, 0.08), Vector3(0.0, 2.44, 0.94), green)
	for i in 4:
		_box(_built, Vector3(0.11, 0.30, 0.11), Vector3(-0.7 + float(i) * 0.45, 1.16, 0.12), amber)
	_sign = Label3D.new()
	_sign.name = "Sign"
	_sign.text = "СВОЯ ЛАВКА"
	_sign.font_size = 56
	_sign.pixel_size = 0.0056
	_sign.modulate = Color(1.0, 0.94, 0.78)
	_sign.outline_size = 10
	_sign.outline_modulate = Color(0.12, 0.08, 0.05)
	# Корень лавки повёрнут на 180° к дороге (+Z мира), поэтому вывеска смотрит туда же.
	_sign.position = Vector3(0.0, 2.44, 0.895)
	_sign.rotation_degrees.y = 180.0
	_built.add_child(_sign)


func _on_state_changed(_topic: String) -> void:
	_refresh()


func _refresh() -> void:
	var open := StoryQuestsScript.roadside_open()
	visible = bool(WorldState.quest_flags.get("act4_done", false)) or open
	_site.visible = not open
	_built.visible = open


func get_prompt(_player: Node) -> String:
	if not visible:
		return ""
	if StoryQuestsScript.roadside_open():
		return "[E] Своя лавка — продать квас (%s)" % StoryQuestsScript.own_price_title()
	return "[E] Построить свою лавку: 50 000 ₽, 6 досок, 2 улучш. доски"


func interact(_player: Node) -> void:
	if _dialog != null or not visible:
		return
	if not StoryQuestsScript.roadside_open():
		var result: Dictionary = StoryQuestsScript.build_roadside(get_tree(), global_position)
		if not bool(result.get("ok", false)):
			match String(result.get("error", "")):
				"no_money":
					EventBus.notification.emit("На лавку нужно 50 000 ₽ (не хватает %d ₽)" % maxi(0, StoryQuestsScript.ROADSIDE_PRICE - WorldState.money))
				"not_enough":
					EventBus.notification.emit("Для лавки не хватает: %s" % StoryQuestsScript.missing_text(
						get_tree(), global_position, StoryQuestsScript.ROADSIDE_COST))
				"locked":
					EventBus.notification.emit("Своя лавка откроется в Акте V.")
		_refresh()
		return
	_open_shop()


func _open_shop() -> void:
	var ui := ShopUi.new()
	ui.name = "OwnShopUi"
	ui.shop_point = global_position
	ui.title = "Своя лавка"
	ui.mode = "own_shop"
	ui.finished.connect(_on_shop_finished)
	ui.cancelled.connect(_on_shop_finished)
	ui.tree_exited.connect(_on_shop_tree_exited)
	_dialog = ui
	var layer := get_tree().get_first_node_in_group(StationInteractable.MINIGAME_LAYER_GROUP)
	if layer != null:
		layer.add_child(ui)
	else:
		get_tree().root.add_child(ui)
	ui.open({})


func _on_shop_finished(_result: Variant = {}) -> void:
	_close_shop()


func _on_shop_tree_exited() -> void:
	_dialog = null


func _close_shop() -> void:
	if _dialog != null:
		if is_instance_valid(_dialog) and not _dialog.reusable:
			_dialog.queue_free()
		_dialog = null
