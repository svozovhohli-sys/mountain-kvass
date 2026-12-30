extends InteractableBase
## Конвейер у мастерской (один на долину, 3 уровня — покупаются в магазине
## города после лесопилки, ShopCatalog.CONVEYOR): магнит ленты везёт всё, что
## на неё положили (любой физический проп), к концу — на приёмный стол.
## Каждый 10-й доставленный предмет заедает ленту (Q19): она встаёт, лампа
## краснеет, [E] у конвейера — толчок и снова ход. Уровни: 1 — 0.55 м/с
## (10 000 ₽), 2 — 0.85 м/с, 3 — 1.2 м/с. До покупки конвейера нет в мире.
## Состояние — в WorldState.quest_flags: conveyor_level, conveyor_moved
## (счётчик доставленных), conveyor_jammed.

const P := preload("res://assets/models/custom/phase2_props.gd")
const ShopCatalogScript := preload("res://data/shop_catalog.gd")

const CONVEYOR_GROUP := "conveyor"
const LENGTH := 8.0
const BELT_TOP := 0.805
const LANE_HALF := 0.62
const SLAT_COUNT := 16
const TRAY_LENGTH := 1.15
## Предмет считается «на ленте»: x в [0.1, LENGTH-0.05], |z| <= LANE_HALF,
## y от BELT_TOP-0.25 до 2.0 (можно бросить на ленту сверху).
const COUNT_LINE := 0.55

var _visual: Node3D
var _slats: MultiMeshInstance3D
var _lamp: MeshInstance3D
var _lamp_mat: StandardMaterial3D
var _collider: CollisionShape3D
var _tray_collider: CollisionShape3D
var _counted: Dictionary = {}
var _slat_offset := 0.0
var _shown_level := -1
var _shown_jam := false
var _shown_lamp := -1


func _ready() -> void:
	super._ready()
	add_to_group(CONVEYOR_GROUP)
	_build_visual()
	_build_slats()
	_build_lamp()
	_build_colliders()
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(_refresh_visual)
	_refresh_visual()


func _on_state_changed(_topic: String) -> void:
	_refresh_visual()


## Уровень конвейера: 0 — не куплен, 1..3.
func get_level() -> int:
	return clampi(int(WorldState.quest_flags.get(String(ShopCatalogScript.CONVEYOR["flag_level"]), 0)), 0, 3)


func is_jammed() -> bool:
	return bool(WorldState.quest_flags.get(String(ShopCatalogScript.CONVEYOR["flag_jammed"]), false))


func moved_count() -> int:
	return int(WorldState.quest_flags.get(String(ShopCatalogScript.CONVEYOR["flag_moved"]), 0))


func _refresh_visual() -> void:
	var level := get_level()
	var jammed := is_jammed()
	if level == _shown_level and jammed == _shown_jam:
		return
	_shown_level = level
	_shown_jam = jammed
	var built := level > 0
	if _visual != null:
		_visual.visible = built
	if _slats != null:
		_slats.visible = built
	if _lamp != null:
		_lamp.visible = built
	for shape in [_collider, _tray_collider]:
		if shape != null:
			if shape.is_inside_tree():
				shape.set_deferred("disabled", not built)
			else:
				(shape as CollisionShape3D).disabled = not built


# ---------------------------------------------------------------------------
# Подсказки и действие
# ---------------------------------------------------------------------------

func get_prompt(_player: Node) -> String:
	var level := get_level()
	if level <= 0:
		return ""
	if is_jammed():
		return "[E] Толкнуть конвейер — заело на %d-м предмете" % moved_count()
	return "Конвейер ур. %d: лента идёт (предметов: %d)" % [level, moved_count()]


func get_alt_prompt(_player: Node) -> String:
	return ""


## [E]: если лента заела — толчок снимает заедание.
func interact(_player: Node) -> void:
	if get_level() <= 0:
		return
	if not is_jammed():
		return
	WorldState.quest_flags[String(ShopCatalogScript.CONVEYOR["flag_jammed"])] = false
	EventBus.notification.emit("Конвейер снова идёт")
	_refresh_visual()


# ---------------------------------------------------------------------------
# Лента: магнит, перевозка, заедание
# ---------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	var level := get_level()
	if level <= 0:
		return
	var jammed := is_jammed()
	var speed := ShopCatalogScript.conveyor_speed(level)
	var tree := get_tree()
	if tree == null:
		return
	var origin := global_position
	var start_x := origin.x + 0.12
	var end_x := origin.x + LENGTH - 0.05
	var lane_z := origin.z
	for node in tree.get_nodes_in_group("phys_prop"):
		if not (node is RigidBody3D) or node.is_queued_for_deletion():
			continue
		var rb := node as RigidBody3D
		if rb.freeze:
			continue
		var p := rb.global_position
		var id := rb.get_instance_id()
		if p.x < start_x or p.x > end_x or absf(p.z - lane_z) > LANE_HALF \
				or p.y < BELT_TOP - 0.25 or p.y > 2.0:
			if _counted.has(id):
				_counted.erase(id)
			continue
		if jammed:
			rb.linear_velocity = Vector3(0.0, rb.linear_velocity.y, 0.0)
			continue
		# Магнит: тянет к середине ленты и везёт вдоль +X.
		rb.linear_velocity = Vector3(speed, rb.linear_velocity.y,
			clampf((lane_z - p.z) * 5.0, -1.5, 1.5))
		rb.angular_velocity = Vector3.ZERO
		if p.x >= origin.x + LENGTH - COUNT_LINE and not _counted.has(id):
			_counted[id] = true
			_deliver_one()


## Предмет доставлен к концу ленты: счётчик +1; каждый 10-й — заедание.
func _deliver_one() -> void:
	var moved := moved_count() + 1
	WorldState.quest_flags[String(ShopCatalogScript.CONVEYOR["flag_moved"])] = moved
	var every := maxi(1, int(ShopCatalogScript.CONVEYOR["jam_every"]))
	if moved % every == 0:
		WorldState.quest_flags[String(ShopCatalogScript.CONVEYOR["flag_jammed"])] = true
		EventBus.notification.emit("Конвейер заело на %d-м предмете — толкните [E]" % moved)
	_refresh_visual()


func _process(delta: float) -> void:
	var level := get_level()
	if level <= 0 or _slats == null:
		return
	if not is_jammed():
		_slat_offset = fposmod(_slat_offset + ShopCatalogScript.conveyor_speed(level) * delta, LENGTH)
	_update_slats()
	_update_lamp(level)


func _update_slats() -> void:
	var mm := _slats.multimesh
	for i in SLAT_COUNT:
		var x := fposmod(float(i) * LENGTH / float(SLAT_COUNT) + _slat_offset, LENGTH)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(x, 0.793, 0.0)))


func _update_lamp(level: int) -> void:
	var state := 2 if is_jammed() else 1
	if state == _shown_lamp:
		return
	_shown_lamp = state
	if _lamp_mat != null:
		var jammed := state == 2
		_lamp_mat.albedo_color = Color(0.85, 0.2, 0.15) if jammed else Color(0.25, 0.8, 0.35)
		_lamp_mat.emission = Color(0.55, 0.10, 0.06) if jammed else Color(0.12, 0.45, 0.18)


# ---------------------------------------------------------------------------
# Визуал (Phase2Props, один меш) — начало координат = начало ленты (x = 0)
# ---------------------------------------------------------------------------

func _build_visual() -> void:
	var st: SurfaceTool = P._begin()
	var wood := Color(0.46, 0.33, 0.20)
	var dark := Color(0.28, 0.20, 0.12)
	var iron := Color(0.28, 0.29, 0.31)
	var steel := Color(0.56, 0.58, 0.60)
	var rubber := Color(0.15, 0.15, 0.16)
	var motor := Color(0.24, 0.34, 0.30)
	# Лента и боковые балки станины.
	P._box(st, Vector3(LENGTH * 0.5, 0.76, 0.0), Vector3(LENGTH, 0.05, 0.78), rubber)
	for z in [-0.44, 0.44]:
		P._box(st, Vector3(LENGTH * 0.5, 0.70, float(z)), Vector3(LENGTH + 0.30, 0.18, 0.09), wood)
		P._box(st, Vector3(LENGTH * 0.5, 0.80, float(z)), Vector3(LENGTH + 0.30, 0.035, 0.11), dark)
	# Концевые барабаны.
	for x in [0.08, LENGTH - 0.08]:
		P._prism(st, Vector3(x, 0.735, -0.42), Vector3(x, 0.735, 0.42),
			Vector2(0.11, 0.11), Vector2(0.11, 0.11), 12, steel.darkened(0.25))
	# Ноги с поперечинами.
	for x in [0.45, 2.45, 4.45, 6.45, LENGTH - 0.45]:
		for z in [-0.40, 0.40]:
			P._box(st, Vector3(float(x), 0.31, float(z)), Vector3(0.10, 0.62, 0.10), dark)
		P._box(st, Vector3(float(x), 0.26, 0.0), Vector3(0.07, 0.07, 0.80), dark)
		P._box(st, Vector3(float(x), 0.62, 0.0), Vector3(0.09, 0.08, 0.80), wood)
	# Мотор с ремнём привода у дальнего конца.
	P._box(st, Vector3(LENGTH - 0.55, 0.52, -0.68), Vector3(0.52, 0.42, 0.30), motor)
	P._box(st, Vector3(LENGTH - 0.55, 0.76, -0.68), Vector3(0.56, 0.04, 0.34), iron)
	P._prism(st, Vector3(LENGTH - 0.98, 0.52, -0.68), Vector3(LENGTH - 1.02, 0.52, -0.68),
		Vector2(0.14, 0.14), Vector2(0.14, 0.14), 10, iron)
	P._box(st, Vector3(LENGTH - 0.80, 0.62, -0.55), Vector3(0.045, 0.30, 0.045), dark,
		Basis(Vector3.RIGHT, deg_to_rad(24.0)))
	# Приёмный стол у конца ленты (предметы падают на него).
	var tray_x := LENGTH + 0.62
	P._box(st, Vector3(tray_x, 0.62, 0.0), Vector3(TRAY_LENGTH, 0.06, 0.94), wood)
	for lx in [tray_x - 0.48, tray_x + 0.48]:
		for lz in [-0.40, 0.40]:
			P._box(st, Vector3(float(lx), 0.30, float(lz)), Vector3(0.09, 0.60, 0.09), dark)
	# Бортики стола с трёх сторон, чтобы предметы не скатывались.
	P._box(st, Vector3(tray_x, 0.70, -0.44), Vector3(TRAY_LENGTH, 0.12, 0.05), dark)
	for lx in [tray_x - 0.55, tray_x + 0.55]:
		P._box(st, Vector3(float(lx), 0.70, 0.0), Vector3(0.05, 0.12, 0.92), dark)
	# Табличка «КОНВЕЙЕР» на стойке у пульта.
	var label := Label3D.new()
	label.name = "Sign"
	label.text = "КОНВЕЙЕР"
	label.font_size = 56
	label.pixel_size = 0.0036
	label.modulate = Color(1.0, 0.93, 0.76)
	label.outline_size = 10
	label.outline_modulate = Color(0.10, 0.07, 0.04)
	label.position = Vector3(LENGTH - 0.35, 1.55, 0.58)
	label.rotation_degrees.y = 180.0
	_visual = P._finish(st, "ConveyorBody")
	add_child(_visual)
	add_child(label)
	# Стойка-пульт с лампой (сама лампа — отдельный узел ниже).
	var post_st: SurfaceTool = P._begin()
	P._box(post_st, Vector3(LENGTH - 0.35, 0.55, 0.58), Vector3(0.10, 1.1, 0.10), dark)
	P._box(post_st, Vector3(LENGTH - 0.35, 1.14, 0.58), Vector3(0.22, 0.10, 0.16), iron)
	var post := P._finish(post_st, "ConveyorPost")
	_visual.add_child(post)


## Бегущие поперечные планки ленты (MultiMesh, 1 draw call).
func _build_slats() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.07, 0.018, 0.76)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.33, 0.33, 0.35)
	material.roughness = 0.8
	mesh.material = material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = SLAT_COUNT
	_slats = MultiMeshInstance3D.new()
	_slats.name = "Slats"
	_slats.multimesh = mm
	_slats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_slats)
	_update_slats()


func _build_lamp() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.085
	mesh.height = 0.17
	mesh.radial_segments = 10
	mesh.rings = 4
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.albedo_color = Color(0.25, 0.8, 0.35)
	_lamp_mat.roughness = 0.4
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission = Color(0.2, 0.55, 0.25)
	_lamp = MeshInstance3D.new()
	_lamp.name = "Lamp"
	_lamp.mesh = mesh
	_lamp.material_override = _lamp_mat
	_lamp.position = Vector3(LENGTH - 0.35, 1.26, 0.58)
	_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lamp)


func _build_colliders() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(LENGTH + 0.20, BELT_TOP, 0.98)
	_collider = CollisionShape3D.new()
	_collider.name = "Collision"
	_collider.shape = shape
	_collider.position = Vector3(LENGTH * 0.5, BELT_TOP * 0.5, 0.0)
	add_child(_collider)
	var tray_shape := BoxShape3D.new()
	tray_shape.size = Vector3(TRAY_LENGTH + 0.1, 0.66, 0.96)
	_tray_collider = CollisionShape3D.new()
	_tray_collider.name = "TrayCollision"
	_tray_collider.shape = tray_shape
	_tray_collider.position = Vector3(LENGTH + 0.62, 0.33, 0.0)
	add_child(_tray_collider)
