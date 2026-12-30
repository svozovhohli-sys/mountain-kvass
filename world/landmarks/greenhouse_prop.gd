extends Node3D
## Парник у огорода: застеклённый навес из процедурного меша (цвет в вершинах,
## 1 draw call). Появляется и включает коллизию, только когда станок «Парник»
## построен на верстаке (WorldState.machines_built.has("greenhouse")).
## Сам читает флаг в _ready и слушает state_changed / game_loaded.

const P := preload("res://assets/models/custom/phase2_props.gd")
const MACHINE_ID := "greenhouse"
const SIZE := Vector3(3.0, 2.2, 6.0)

var _prop: Node3D
var _collider: CollisionShape3D


func _ready() -> void:
	_build()
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(_refresh)
	_refresh()


func is_built() -> bool:
	return (WorldState.machines_built as Array).has(MACHINE_ID)


func _on_state_changed(_topic: String) -> void:
	_refresh()


func _refresh() -> void:
	var built := is_built()
	if _prop != null:
		_prop.visible = built
	if _collider != null:
		if _collider.is_inside_tree():
			_collider.set_deferred("disabled", not built)
		else:
			_collider.disabled = not built


func _build() -> void:
	_prop = _build_mesh()
	_prop.name = "Visual"
	add_child(_prop)
	_collider = CollisionShape3D.new()
	_collider.name = "Collision"
	var shape := BoxShape3D.new()
	shape.size = SIZE
	_collider.shape = shape
	_collider.position = Vector3(0.0, SIZE.y * 0.5, 0.0)
	add_child(_collider)


func _build_mesh() -> Node3D:
	var st: SurfaceTool = P._begin()
	var wood := Color(0.46, 0.33, 0.19)
	var wood_dark := Color(0.32, 0.22, 0.12)
	var glass := Color(0.68, 0.80, 0.78)
	var glass_light := Color(0.80, 0.90, 0.88)
	var stone := Color(0.55, 0.53, 0.48)
	var soil := Color(0.24, 0.17, 0.11)
	var greens := Color(0.28, 0.46, 0.20)
	var w: float = SIZE.x
	var h: float = SIZE.y
	var d: float = SIZE.z
	var hx := w * 0.5
	var hz := d * 0.5
	# Цоколь и плита.
	P._box(st, Vector3(0.0, 0.02, 0.0), Vector3(w + 0.3, 0.1, d + 0.3), stone)
	P._box(st, Vector3(0.0, 0.18, 0.0), Vector3(w, 0.36, d), wood_dark)
	# Каркас: шесть стоек, обвязка по верху.
	for sx in [-hx, hx]:
		for sz in [-hz, 0.0, hz]:
			P._box(st, Vector3(sx, 0.36 + (h - 0.36) * 0.5, sz),
				Vector3(0.12, h - 0.36, 0.12), wood)
	for sz in [-hz, 0.0, hz]:
		P._box(st, Vector3(0.0, h - 0.06, sz), Vector3(w, 0.12, 0.12), wood_dark)
	for sx in [-hx, hx]:
		P._box(st, Vector3(sx, h - 0.06, 0.0), Vector3(0.12, 0.12, d), wood_dark)
	# Двускатная стеклянная кровля: конёк на h + 0.55 по оси Z.
	var ridge_y := h + 0.55
	var slope := sqrt(hx * hx + (ridge_y - h) * (ridge_y - h))
	var ang := atan2(ridge_y - h, hx)
	for side in [-1.0, 1.0]:
		var mid := Vector3(float(side) * hx * 0.5, (h + ridge_y) * 0.5, 0.0)
		var basis := Basis(Vector3.BACK, -float(side) * ang)
		P._box(st, mid + Vector3(0.0, 0.04, 0.0), Vector3(slope, 0.06, d + 0.2),
			glass_light if side > 0 else glass, basis)
		for sz in [-hz, 0.0, hz]:
			P._box(st, mid + Vector3(0.0, 0.09, sz), Vector3(slope, 0.08, 0.08), wood, basis)
	P._box(st, Vector3(0.0, ridge_y + 0.02, 0.0), Vector3(0.16, 0.12, d + 0.24), wood_dark)
	# Стеклянные стены между стойками.
	for side in [-1.0, 1.0]:
		P._box(st, Vector3(float(side) * (hx - 0.02), 0.36 + (h - 0.36) * 0.5, 0.0),
			Vector3(0.04, h - 0.42, d - 0.12), glass)
	for sz in [-hz + 0.03, hz - 0.03]:
		P._box(st, Vector3(-hx * 0.5 - 0.03, 0.36 + (h - 0.36) * 0.5, sz),
			Vector3(w * 0.5 - 0.14, h - 0.42, 0.04), glass)
		P._box(st, Vector3(hx * 0.5 + 0.03, 0.36 + (h - 0.36) * 0.5, sz),
			Vector3(w * 0.5 - 0.14, h - 0.42, 0.04), glass_light)
	# Дверца на торце +Z: рама, стекло, ручка.
	P._box(st, Vector3(0.0, 1.18, hz + 0.03), Vector3(0.86, 1.64, 0.06), wood)
	P._box(st, Vector3(0.0, 1.18, hz + 0.065), Vector3(0.66, 1.42, 0.03), glass_light)
	P._box(st, Vector3(0.30, 1.2, hz + 0.11), Vector3(0.05, 0.16, 0.05), wood_dark)
	# Грядки внутри: земля и три рядка зелени.
	P._box(st, Vector3(0.0, 0.4, 0.0), Vector3(w - 0.4, 0.1, d - 0.4), soil)
	for i in 3:
		P._box(st, Vector3(-0.9 + 0.9 * float(i), 0.52, 0.0),
			Vector3(0.5, 0.16, d - 1.0), greens)
	return P._finish(st, "Greenhouse")
