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
	# Станина: точёные фигурные ножки, плита с латунной окантовкой и винтами.
	for fx: float in [-0.070, 0.070]:
		for fz: float in [-0.060, 0.060]:
			b.lathe("iron", Vector3(fx, 0.0, fz), [Vector2(0.024, 0.0), Vector2(0.027, 0.006),
				Vector2(0.018, 0.015), Vector2(0.016, 0.025), Vector2(0.023, 0.031)],
				10, Vector3.ZERO, true, true)
	b.box("oak", Vector3(0.0, 0.030, 0.0), Vector3(0.200, 0.022, 0.184))
	b.box("iron", Vector3(0.0, 0.021, 0.0), Vector3(0.164, 0.012, 0.150))
	for bz: float in [-0.0925, 0.0925]:
		b.box("brass", Vector3(0.0, 0.031, bz), Vector3(0.180, 0.009, 0.005))
	for bx: float in [-0.1002, 0.1002]:
		b.box("brass", Vector3(bx, 0.031, 0.0), Vector3(0.005, 0.009, 0.170))
	for sx: float in [-1.0, 1.0]:
		b.cyl("brass", Vector3(sx * 0.086, 0.043, 0.076), 0.010, 0.010, 0.005, 8)
		b.cyl("brass", Vector3(sx * 0.086, 0.043, -0.076), 0.010, 0.010, 0.005, 8)
	# Латунная табличка с заклёпками на переднем торце плиты.
	b.box("brass", Vector3(0.0, 0.030, 0.0962), Vector3(0.070, 0.012, 0.004))
	for nx: float in [-0.028, 0.028]:
		b.ball("steel", Vector3(nx, 0.030, 0.099), Vector3(0.004, 0.004, 0.002), 5, 2)
	# Станина-скоба пресса (смещена влево): две стойки, траверса, латунные щёчки.
	for ux: float in [-0.086, -0.018]:
		b.box("iron", Vector3(ux, 0.126, -0.079), Vector3(0.030, 0.190, 0.026))
		var px := ux + (-0.019 if ux < -0.05 else 0.019)
		b.box("brass", Vector3(px, 0.130, -0.079), Vector3(0.005, 0.115, 0.022))
		for ry: float in [0.086, 0.130, 0.174]:
			b.ball("steel", Vector3(px + signf(px) * 0.003, ry, -0.079), Vector3(0.006, 0.006, 0.006), 5, 2)
	b.box("iron", Vector3(-0.052, 0.225, -0.036), Vector3(0.104, 0.032, 0.112))
	b.box("iron", Vector3(-0.052, 0.209, -0.036), Vector3(0.088, 0.010, 0.092))
	for rx: float in [-0.094, -0.010]:
		for ry: float in [0.219, 0.231]:
			b.ball("brass", Vector3(rx, ry, 0.022), Vector3(0.007, 0.007, 0.006), 5, 2)
	# Прижимная плита: стальная колодка, латунная подошва, красная подушка штампа,
	# направляющие штыри с латунными втулками и винт с гайкой на траверсе.
	for gx: float in [-0.088, -0.016]:
		b.cyl("steel", Vector3(gx, 0.155, -0.012), 0.007, 0.007, 0.125, 8)
		b.cyl("brass", Vector3(gx, 0.214, -0.012), 0.013, 0.013, 0.024, 10)
	b.cyl("steel", Vector3(-0.052, 0.160, 0.0), 0.015, 0.015, 0.128, 10)
	b.cyl("brass", Vector3(-0.052, 0.203, 0.0), 0.024, 0.024, 0.012, 12)
	b.lathe("brass", Vector3(-0.052, 0.241, 0.0), [Vector2(0.030, 0.0), Vector2(0.030, 0.012),
		Vector2(0.020, 0.018), Vector2(0.020, 0.028), Vector2(0.0, 0.028)], 12, Vector3.ZERO, true, false)
	b.box("iron", Vector3(-0.052, 0.082, 0.0), Vector3(0.058, 0.024, 0.060))
	b.box("brass", Vector3(-0.052, 0.064, 0.0), Vector3(0.050, 0.010, 0.052))
	b.box("red", Vector3(-0.052, 0.0545, 0.0), Vector3(0.042, 0.009, 0.044))
	# Рычаг с точёной рукоятью и тягой к прижимной плите.
	b.box("iron", Vector3(0.008, 0.243, -0.040), Vector3(0.030, 0.018, 0.052))
	for ez: float in [-0.055, -0.025]:
		b.box("iron", Vector3(0.018, 0.256, ez), Vector3(0.026, 0.042, 0.009))
	b.cyl("brass", Vector3(0.019, 0.270, -0.040), 0.011, 0.011, 0.050, 10, Vector3(90.0, 0.0, 0.0))
	b.box("steel", Vector3(0.020, 0.2785, 0.024), Vector3(0.016, 0.020, 0.132), Vector3(-7.6, 0.0, 0.0))
	b.lathe("oak", Vector3(0.020, 0.279, 0.086), [Vector2(0.0, 0.0), Vector2(0.014, 0.0),
		Vector2(0.019, 0.008), Vector2(0.021, 0.024), Vector2(0.018, 0.040), Vector2(0.0, 0.046)],
		12, Vector3(82.4, 0.0, 0.0), false, false)
	b.ball("brass", Vector3(0.020, 0.273, 0.026), Vector3(0.012, 0.012, 0.012), 6, 3)
	b.box("brass", Vector3(-0.029, 0.102, 0.012), Vector3(0.014, 0.022, 0.018))
	b.tube("steel", [Vector3(0.020, 0.272, 0.026), Vector3(-0.029, 0.106, 0.012)], 0.008, 6)
	b.ball("brass", Vector3(-0.029, 0.106, 0.012), Vector3(0.012, 0.012, 0.012), 6, 3)
	# Катушка с лентой этикеток в скобе между стойками: ось, бумажный рулон,
	# рисунки на торце, лента вниз к плите, ролик-подача и напечатанные этикетки.
	b.box("iron", Vector3(-0.052, 0.152, -0.080), Vector3(0.100, 0.030, 0.020))
	b.cyl("brass", Vector3(-0.052, 0.152, -0.044), 0.007, 0.007, 0.056, 8, Vector3(90.0, 0.0, 0.0))
	b.ball("brass", Vector3(-0.052, 0.152, -0.014), Vector3(0.011, 0.011, 0.011), 6, 3)
	b.lathe("paper", Vector3(-0.052, 0.152, -0.064), [Vector2(0.0, 0.0), Vector2(0.031, 0.002),
		Vector2(0.034, 0.010), Vector2(0.034, 0.030), Vector2(0.031, 0.038), Vector2(0.0, 0.040)],
		16, Vector3(90.0, 0.0, 0.0), true, true)
	for i in 4:
		var ra := TAU * float(i) / 4.0 + 0.4
		var rp := Vector3(-0.052 + cos(ra) * 0.019, 0.152 + sin(ra) * 0.019, -0.0222)
		b.box("paper", rp, Vector3(0.015, 0.012, 0.003), Vector3(0.0, 0.0, rad_to_deg(ra)))
		b.box("red" if i % 2 == 0 else "ochre", rp + Vector3(0.0, 0.0, 0.002),
			Vector3(0.011, 0.003, 0.002), Vector3(0.0, 0.0, rad_to_deg(ra)))
	var tape_a := Vector3(-0.052, 0.118, -0.026)
	var tape_c := Vector3(-0.052, 0.049, -0.010)
	var tape_basis := Basis.looking_at((tape_c - tape_a).normalized(), Vector3.BACK)
	b.box("paper", (tape_a + tape_c) * 0.5, Vector3(0.046, 0.004, tape_a.distance_to(tape_c)),
		tape_basis.get_euler() * (180.0 / PI))
	b.box("paper", Vector3(0.002, 0.0465, 0.0), Vector3(0.168, 0.003, 0.044))
	b.box("paper", Vector3(0.088, 0.050, 0.0), Vector3(0.012, 0.003, 0.044), Vector3(0.0, 0.0, 38.0))
	# Напечатанные этикетки на ленте (свежая — сразу справа от плиты).
	for li in 3:
		var lx: float = [-0.006, 0.050, 0.074][li]
		var ink: String = ["red", "ochre", "green"][li]
		b.box("paper", Vector3(lx, 0.0492, 0.0), Vector3(0.022, 0.003, 0.032))
		b.box(ink, Vector3(lx, 0.0512, -0.010), Vector3(0.022, 0.002, 0.007))
		b.box("soot", Vector3(lx - 0.002, 0.0512, 0.003), Vector3(0.013, 0.002, 0.004))
		b.box("soot", Vector3(lx - 0.004, 0.0512, 0.010), Vector3(0.009, 0.002, 0.003))
	# Латунный подающий ролик с прижимными стойками.
	b.cyl("brass", Vector3(0.028, 0.059, 0.0), 0.008, 0.008, 0.054, 10, Vector3(90.0, 0.0, 0.0))
	for pz: float in [-0.030, 0.030]:
		b.box("brass", Vector3(0.028, 0.050, pz), Vector3(0.012, 0.020, 0.006))
	# Стопка готовых этикеток и две готовые бутылочки с этикетками.
	for i in 5:
		b.box("paper", Vector3(0.026, 0.0435 + 0.0038 * float(i), 0.072),
			Vector3(0.044, 0.0034, 0.030), Vector3(0.0, 3.0 * float(i % 3) - 3.0, 0.0))
	b.box("red", Vector3(0.026, 0.0635, 0.062), Vector3(0.044, 0.0016, 0.007), Vector3(0.0, 3.0, 0.0))
	b.box("soot", Vector3(0.024, 0.0638, 0.074), Vector3(0.028, 0.0014, 0.005), Vector3(0.0, 3.0, 0.0))
	for bpos: Vector3 in [Vector3(0.074, 0.041, 0.034), Vector3(0.052, 0.041, 0.052)]:
		b.lathe("amber", bpos, [Vector2(0.0, 0.0), Vector2(0.013, 0.0), Vector2(0.014, 0.006),
			Vector2(0.014, 0.042), Vector2(0.010, 0.056), Vector2(0.0075, 0.066),
			Vector2(0.0075, 0.072), Vector2(0.009, 0.074)], 10, Vector3.ZERO, false, true)
		b.cyl("paper", bpos + Vector3(0.0, 0.026, 0.0), 0.0146, 0.0146, 0.024, 10)
		b.box("red", bpos + Vector3(0.0, 0.026, 0.0142), Vector3(0.016, 0.005, 0.002))
		b.cyl("brass", bpos + Vector3(0.0, 0.076, 0.0), 0.008, 0.008, 0.007, 8)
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
