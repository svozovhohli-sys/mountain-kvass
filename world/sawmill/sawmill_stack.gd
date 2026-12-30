extends InteractableBase
## Штабель брёвен на лесопилке: [E] складывает сосновые брёвна из рук, тачки
## или кузова пикапа рядом (ItemAccess, радиус 8 м). Когда в штабеле 16 брёвен
## (столько же, сколько в завале на въезде), завал разобран — Story.FLAG_SAWMILL_CLEARED.
##
## Счётчик живёт в WorldState.quest_flags[COUNT_FLAG], поэтому сейв помнит
## прогресс без отдельного поля. Визуал — MultiMesh из 16 брёвен-ступеней:
## visible_instance_count = числу уложенных.

const STACK_GROUP := "sawmill_stack"
## Столько брёвен в завале на въезде: полный штабель разбирает завал.
const TOTAL := 16
## Предел склада на пилораме после расчистки (штабель — площадка пилорамы).
const MAX_STORED := 60
const ITEM_ID := "pine_wood"
const ITEM_TITLE := "сосновые брёвна"
const COUNT_FLAG := "sawmill_stack_logs"
const StoryScript := preload("res://core/story.gd")

const BARK := Color(0.46, 0.30, 0.17)
const CUT := Color(0.84, 0.70, 0.46)

## Пирамида брёвен: [ярус, сдвиг по Z от центра штабеля]; 6+4+3+2+1 = 16.
const LAYER_COUNTS: Array[int] = [6, 4, 3, 2, 1]

var _stack_mm: MultiMesh
var _label: Label3D


func _ready() -> void:
	super._ready()
	add_to_group(STACK_GROUP)
	_build_collision()
	_build_visual()
	EventBus.game_loaded.connect(_refresh)
	EventBus.state_changed.connect(_on_state_changed)
	_refresh()


func is_cleared() -> bool:
	return bool(WorldState.quest_flags.get(StoryScript.FLAG_SAWMILL_CLEARED, false))


## Сколько брёвен сейчас в штабеле. До расчистки счёт идёт до TOTAL, после —
## это запас брёвен на пилораме (до MAX_STORED).
func stored() -> int:
	var raw := maxi(int(WorldState.quest_flags.get(COUNT_FLAG, 0)), 0)
	return clampi(raw, 0, MAX_STORED)


## Пилорама забирает бревно из штабеля: true — одно бревно списано.
func take_log(count: int = 1) -> bool:
	if count <= 0 or not is_cleared() or stored() < count:
		return false
	WorldState.quest_flags[COUNT_FLAG] = stored() - count
	_refresh()
	return true


func _build_collision() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.9, 2.4, 3.2)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 1.2, 0.0)
	add_child(collision)


## 16 брёвен-ступеней: MultiMesh с одним бурым стволом; ярусы сужаются кверху.
func _build_visual() -> void:
	var transforms: Array[Transform3D] = []
	for layer in LAYER_COUNTS.size():
		var count: int = LAYER_COUNTS[layer]
		var y := 0.28 + 0.5 * float(layer)
		for i in count:
			var z := (float(i) - float(count - 1) * 0.5) * 0.58
			transforms.append(Transform3D(Basis.IDENTITY, Vector3(0.0, y, z)))
	var log_mesh := _log_mesh()
	# Цвет в вершинах: кора и светлые торцы, без текстуры — один материал на весь
	# MultiMesh (иначе SurfaceTool-меш рисуется белым по умолчанию).
	var log_material := StandardMaterial3D.new()
	log_material.vertex_color_use_as_albedo = true
	log_material.vertex_color_is_srgb = true
	log_material.roughness = 1.0
	log_mesh.surface_set_material(0, log_material)
	_stack_mm = MultiMesh.new()
	_stack_mm.transform_format = MultiMesh.TRANSFORM_3D
	_stack_mm.mesh = log_mesh
	_stack_mm.instance_count = TOTAL
	for i in transforms.size():
		_stack_mm.set_instance_transform(i, transforms[i])
	_stack_mm.visible_instance_count = 0
	var instance := MultiMeshInstance3D.new()
	instance.name = "StackLogs"
	instance.multimesh = _stack_mm
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	_label = Label3D.new()
	_label.name = "Counter"
	_label.font_size = 56
	_label.pixel_size = 0.0026
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.modulate = Color(1.0, 0.93, 0.76)
	_label.outline_size = 10
	_label.outline_modulate = Color(0.10, 0.07, 0.04)
	_label.position = Vector3(0.0, 3.25, 0.0)
	add_child(_label)


## Одно бревно вдоль оси X (длина 2.8 м, радиус 0.26): кора и светлые торцы.
func _log_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radius := 0.26
	var half := 1.4
	var sides := 10
	var points: Array = []
	for s in sides:
		var a := TAU * float(s) / float(sides)
		points.append(Vector2(cos(a) * radius, sin(a) * radius))
	for s in sides:
		var p0: Vector2 = points[s]
		var p1: Vector2 = points[(s + 1) % sides]
		var a := Vector3(-half, p0.x, p0.y)
		var b := Vector3(-half, p1.x, p1.y)
		var c := Vector3(half, p1.x, p1.y)
		var d := Vector3(half, p0.x, p0.y)
		var n := Vector3(0.0, (p0.x + p1.x) * 0.5, (p0.y + p1.y) * 0.5).normalized()
		for tri in [[a, b, c], [a, c, d]]:
			for v: Vector3 in tri:
				st.set_color(BARK)
				st.set_normal(n)
				st.add_vertex(v)
		# Торцы: веером от центра (нормаль вдоль ±X).
		for end_x: float in [-half, half]:
			var n_end := Vector3(signf(end_x), 0.0, 0.0)
			var center := Vector3(end_x, 0.0, 0.0)
			var e0 := Vector3(end_x, p0.x, p0.y)
			var e1 := Vector3(end_x, p1.x, p1.y)
			for tri in [[center, e0, e1]]:
				for v: Vector3 in tri:
					st.set_color(CUT)
					st.set_normal(n_end)
					st.add_vertex(v)
	return st.commit()


func _refresh() -> void:
	var have := stored()
	if _stack_mm != null:
		# Визуально штабель — пирамида из 16 брёвен; излишек считает подпись.
		_stack_mm.visible_instance_count = mini(have, TOTAL)
	if _label != null:
		if is_cleared():
			_label.text = "Пилорама: брёвен %d" % have
		else:
			_label.text = "Штабель %d/%d" % [have, TOTAL]


func _on_state_changed(_topic: String) -> void:
	_refresh()


func get_prompt(_player: Node) -> String:
	var have := stored()
	if is_cleared():
		if have >= MAX_STORED:
			return "Штабель пилорамы полон: %d/%d" % [have, MAX_STORED]
		var has_logs := get_tree() != null \
			and ItemAccess.count_near(get_tree(), global_position, ITEM_ID) > 0
		if has_logs:
			return "[E] Сложить брёвна в штабель пилорамы (%d)" % have
		return "Штабель пилорамы: брёвен %d — принесите %s" % [have, ITEM_TITLE]
	if have >= TOTAL:
		return "Штабель полон — завал разобран"
	var tree := get_tree()
	if tree != null and ItemAccess.count_near(tree, global_position, ITEM_ID) > 0:
		return "[E] Сложить брёвна в штабель (%d/%d)" % [have, TOTAL]
	return "Штабель брёвен: %d/%d — принесите %s" % [have, TOTAL, ITEM_TITLE]


func interact(_player: Node) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var was_cleared := is_cleared()
	var goal := MAX_STORED if was_cleared else TOTAL
	var taken := 0
	while stored() < goal:
		if ItemAccess.consume_near(tree, global_position, ITEM_ID, 1) < 1:
			break
		WorldState.quest_flags[COUNT_FLAG] = stored() + 1
		taken += 1
	if taken <= 0:
		EventBus.notification.emit("Нужны брёвна: в руках, тачке или кузове рядом")
		return
	_refresh()
	if not was_cleared:
		EventBus.notification.emit("В штабель: +%d брёвен (%d/%d)" % [taken, stored(), TOTAL])
		if stored() >= TOTAL:
			_complete()
	else:
		EventBus.notification.emit("В штабель пилорамы: +%d (всего %d)" % [taken, stored()])


## Штабель полон: завал на въезде разобран, лесопилка открыта.
func _complete() -> void:
	# В штабеле ровно 16 брёвен (завал разобран) — с них и начинает пилорама.
	WorldState.quest_flags[COUNT_FLAG] = maxi(stored(), TOTAL)
	WorldState.quest_flags[StoryScript.FLAG_SAWMILL_CLEARED] = true
	# Лесопилка открывает чертёж парника (нужны улучшенные доски с пилорамы).
	WorldState.apply_intent({"action": "unlock_blueprint", "machine_id": "greenhouse"})
	EventBus.notification.emit("Завал разобран! Лесопилка открыта: пилорама, фургон и чертёж парника.")
	_refresh()
	EventBus.state_changed.emit(StoryScript.FLAG_SAWMILL_CLEARED)
