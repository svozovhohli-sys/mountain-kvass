extends Node3D
## Друг из прошлой жизни: приезжает к крыльцу, когда долг закрыт, и просит в
## долг — финал игры = ответ другу (ui/ending_ui.gd). Процедурная фигура в
## стиле Phase2Props (пальто, кепка, шарф, чемодан), один меш с цветом в
## вершинах, смотрит в +Z. Появляется только на время финала: EndingUi зовёт
## spawn_at(), а после выбора убирает (queue_free).

const P := preload("res://assets/models/custom/phase2_props.gd")
const GROUP := "friend_visitor"
const GROUND_OFFSET := 0.02


func _ready() -> void:
	add_to_group(GROUP)
	var st: SurfaceTool = P._begin()
	var coat := Color(0.40, 0.34, 0.26)
	var coat_dark := Color(0.31, 0.26, 0.20)
	var trousers := Color(0.24, 0.26, 0.32)
	var boots := Color(0.20, 0.14, 0.10)
	var skin := P.SKIN
	var cap := Color(0.26, 0.24, 0.22)
	var scarf := Color(0.55, 0.20, 0.16)
	var case_col := Color(0.46, 0.31, 0.18)
	var case_dark := Color(0.30, 0.20, 0.11)

	# Ботинки и брюки.
	for side: float in [-1.0, 1.0]:
		P._ellipsoid_smooth(st, Vector3(side * 0.11, 0.055, 0.055),
			Vector3(0.065, 0.06, 0.13), 14, 8, boots.darkened(0.15))
		P._ellipsoid_smooth(st, Vector3(side * 0.11, 0.44, 0.0),
			Vector3(0.078, 0.38, 0.088), 14, 8, trousers)
	# Пальто: гладкое тело вращения от подола до плеч.
	P._lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.245, 0.50), Vector2(0.262, 0.62), Vector2(0.252, 0.88),
		Vector2(0.238, 1.10), Vector2(0.246, 1.28), Vector2(0.232, 1.42),
		Vector2(0.150, 1.50), Vector2(0.085, 1.53),
	], 24, coat, 0.86, false, true)
	# Пояс и отвороты полы.
	P._torus_smooth(st, Vector3(0.0, 0.96, 0.0), 0.252, 0.222, 0.022, 24, 6, coat_dark)
	P._box(st, Vector3(0.0, 0.60, 0.225), Vector3(0.02, 0.24, 0.012), coat.darkened(0.18))
	# Шарф-хомут на шее.
	P._torus_smooth(st, Vector3(0.0, 1.49, 0.005), 0.125, 0.110, 0.042, 20, 8, scarf)
	P._ellipsoid_smooth(st, Vector3(0.09, 1.40, 0.13), Vector3(0.035, 0.10, 0.025), 10, 6, scarf.darkened(0.08))
	# Голова, нос, глаза, уши.
	P._ellipsoid_smooth(st, Vector3(0.0, 1.64, 0.01), Vector3(0.115, 0.132, 0.118), 20, 12, skin)
	P._ellipsoid_smooth(st, Vector3(0.0, 1.625, 0.118), Vector3(0.022, 0.030, 0.026), 10, 6, skin.darkened(0.06))
	for side: float in [-1.0, 1.0]:
		P._ellipsoid_smooth(st, Vector3(side * 0.046, 1.665, 0.108),
			Vector3(0.014, 0.011, 0.008), 10, 6, Color(0.16, 0.12, 0.10))
		P._ellipsoid_smooth(st, Vector3(side * 0.050, 1.700, 0.108),
			Vector3(0.026, 0.006, 0.007), 10, 5, Color(0.28, 0.20, 0.14))
		P._ellipsoid_smooth(st, Vector3(side * 0.115, 1.64, 0.01),
			Vector3(0.020, 0.034, 0.022), 10, 6, skin.darkened(0.06))
	# Кепка с козырьком.
	P._ellipsoid_smooth(st, Vector3(0.0, 1.755, -0.005), Vector3(0.128, 0.075, 0.130), 20, 8, cap)
	P._ellipsoid_smooth(st, Vector3(0.0, 1.722, 0.115), Vector3(0.100, 0.014, 0.085), 14, 5, cap.darkened(0.15))
	# Руки: левая опущена, правая держит чемодан.
	for side: float in [-1.0, 1.0]:
		P._ellipsoid_smooth(st, Vector3(side * 0.245, 1.36, 0.0),
			Vector3(0.078, 0.075, 0.072), 14, 8, coat)
		if side < 0.0:
			P._tube_smooth(st, [
				Vector3(-0.25, 1.34, 0.0), Vector3(-0.295, 1.12, 0.03),
				Vector3(-0.305, 0.90, 0.07)], [0.070, 0.062, 0.050], 12, coat)
			P._ellipsoid_smooth(st, Vector3(-0.305, 0.83, 0.08), Vector3(0.046, 0.062, 0.046), 12, 7, skin)
		else:
			P._tube_smooth(st, [
				Vector3(0.25, 1.34, 0.0), Vector3(0.315, 1.12, 0.03),
				Vector3(0.33, 0.94, 0.10)], [0.070, 0.062, 0.050], 12, coat)
			P._ellipsoid_smooth(st, Vector3(0.33, 0.875, 0.11), Vector3(0.046, 0.058, 0.046), 12, 7, skin)
	# Чемодан в правой руке: корпус, ремни, ручка и уголки.
	P._box(st, Vector3(0.34, 0.64, 0.11), Vector3(0.46, 0.32, 0.15), case_col)
	for sx: float in [-0.13, 0.13]:
		P._box(st, Vector3(0.34 + sx, 0.64, 0.11), Vector3(0.045, 0.335, 0.16), case_dark)
	P._box(st, Vector3(0.34, 0.81, 0.11), Vector3(0.18, 0.035, 0.05), case_dark)
	for sx: float in [-0.225, 0.225]:
		for sy: float in [0.485, 0.795]:
			P._box(st, Vector3(0.34 + sx, sy, 0.11), Vector3(0.035, 0.035, 0.158), coat.darkened(0.1))
	add_child(P._finish(st, "FriendVisitorMesh"))


## Заспавнить друга у крыльца (если уже есть — вернуть его). Позиция — в
## мировых координатах, у двора героя; земля там ровная (y ≈ 0).
static func spawn_at(parent: Node, world_pos: Vector3) -> Node3D:
	var tree := parent.get_tree()
	if tree != null:
		var existing := tree.get_first_node_in_group(GROUP) as Node3D
		if existing != null and is_instance_valid(existing):
			return existing
	var friend := new() as Node3D
	friend.name = "FriendVisitor"
	parent.add_child(friend)
	friend.global_position = Vector3(world_pos.x, world_pos.y + GROUND_OFFSET, world_pos.z)
	return friend


## Убрать друга из мира (финал выбран / свободная игра).
static func despawn(tree: SceneTree) -> void:
	if tree == null:
		return
	for node in tree.get_nodes_in_group(GROUP):
		if is_instance_valid(node):
			node.queue_free()
