extends Node3D
## Парник на лесопилке: деревянный каркас, стеклянные стены и кровля (отдельный
## прозрачный материал, сквозь стёкла видны грядки), земляные рядки внутри.
## Появляется и включает коллизию, только когда станок «Парник» построен на
## верстаке (WorldState.machines_built.has("greenhouse")).
## Апгрейд «Парник · тир 2 — автопосадка ржи» (магазин города после лесопилки,
## WorldState.stations["greenhouse"].tier >= 2): парник сам засевает пустые
## грядки, пока у грядки есть семена ржи (как Пахарь тира 1).
## Сам читает флаги в _ready и слушает state_changed / game_loaded.
## Геометрия: x — ширина (3 м), z — длина (6 м), дверь на торце +Z.

const P := preload("res://assets/models/custom/phase2_props.gd")
const MACHINE_ID := "greenhouse"
const SIZE := Vector3(3.0, 2.2, 6.0)
const DOOR_HALF := 0.46
## Тир апгрейда «автопосадка» (покупка в магазине города) и такт обхода грядок.
const AUTO_SEED_TIER := 2
const AUTO_SEED_TICK := 1.2
const SEED_ITEM := "rye_seeds"

const WOOD := Color(0.48, 0.34, 0.19)
const WOOD_LIGHT := Color(0.60, 0.44, 0.25)
const WOOD_DARK := Color(0.32, 0.22, 0.12)
const STONE := Color(0.55, 0.53, 0.48)
const SOIL := Color(0.26, 0.19, 0.12)
const SOIL_DARK := Color(0.19, 0.14, 0.09)
const GREENS := Color(0.30, 0.52, 0.22)
const GREENS_LIGHT := Color(0.48, 0.66, 0.28)

var _prop: Node3D
var _glass: MeshInstance3D
var _collider: CollisionShape3D
var _label: Label3D
var _accum := 0.0


func _ready() -> void:
	_build()
	_build_label()
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(_refresh)
	_refresh()


func is_built() -> bool:
	return (WorldState.machines_built as Array).has(MACHINE_ID)


## Тир апгрейда парника из магазина города: 0 — базовый, 2 — автопосадка ржи.
func get_tier() -> int:
	return clampi(int(WorldState.get_station(MACHINE_ID).get("tier", 0)), 0, 3)


## Автопосадка включена: парник построен и куплен апгрейд тира 2+.
func has_auto_seed() -> bool:
	return is_built() and get_tier() >= AUTO_SEED_TIER


func _on_state_changed(_topic: String) -> void:
	_refresh()


func _refresh() -> void:
	var built := is_built()
	if _prop != null:
		_prop.visible = built
	if _glass != null:
		_glass.visible = built
	if _collider != null:
		if _collider.is_inside_tree():
			_collider.set_deferred("disabled", not built)
		else:
			_collider.disabled = not built
	if _label != null:
		var auto := has_auto_seed()
		_label.visible = auto
		_label.text = "Парник · автопосадка ржи" if auto else ""


## Такт автопосадки: раз в AUTO_SEED_TICK засевает все пустые грядки, у которых
## есть семена ржи (руки/тачка/пропы у грядки — как у ручной посадки).
func _process(delta: float) -> void:
	if not has_auto_seed():
		_accum = 0.0
		return
	_accum += delta
	if _accum < AUTO_SEED_TICK:
		return
	_accum = 0.0
	tick_once()


## Один проход автопосадки (публичная — её же зовёт тест). Возвращает число
## засеянных грядок.
func tick_once() -> int:
	if not has_auto_seed():
		return 0
	var tree := get_tree()
	if tree == null:
		return 0
	var plots: Array = tree.get_nodes_in_group("plots")
	plots.sort_custom(func(a: Node, b: Node) -> bool:
		return String(a.get("plot_id")) < String(b.get("plot_id")))
	var planted := 0
	for plot in plots:
		if not is_instance_valid(plot):
			continue
		var plot_id := String(plot.get("plot_id"))
		if not String(WorldState.get_plot(plot_id).get("crop", "")).is_empty():
			continue
		# Как у Пахаря: без семян у грядки даже не пробуем (plant() сыпал бы
		# «Нет семян ржи» в уведомления каждый такт).
		if not bool(plot.call("has_input", SEED_ITEM, 1)):
			continue
		if bool(plot.call("plant")):
			if plot.has_method("_refresh_visual"):
				plot.call("_refresh_visual")
			planted += 1
	return planted


func _build_label() -> void:
	_label = Label3D.new()
	_label.name = "AutoSeedLabel"
	_label.font_size = 52
	_label.pixel_size = 0.0040
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.modulate = Color(1.0, 0.93, 0.76)
	_label.outline_size = 10
	_label.outline_modulate = Color(0.10, 0.07, 0.04)
	_label.position = Vector3(0.0, 3.25, 0.0)
	_label.visible = false
	add_child(_label)


func _build() -> void:
	_prop = _build_mesh()
	_prop.name = "Visual"
	add_child(_prop)
	_glass = _build_glass()
	_glass.name = "Glass"
	add_child(_glass)
	_collider = CollisionShape3D.new()
	_collider.name = "Collision"
	var shape := BoxShape3D.new()
	shape.size = SIZE
	_collider.shape = shape
	_collider.position = Vector3(0.0, SIZE.y * 0.5, 0.0)
	add_child(_collider)


## Каркас, цоколь, дверь и грядки внутри (непрозрачная часть, 1 материал).
func _build_mesh() -> Node3D:
	var st: SurfaceTool = P._begin()
	var w: float = SIZE.x
	var h: float = SIZE.y
	var d: float = SIZE.z
	var hx := w * 0.5
	var hz := d * 0.5
	# Цоколь из бутового камня и деревянная обвязка поверх него.
	P._box(st, Vector3(0.0, 0.02, 0.0), Vector3(w + 0.34, 0.10, d + 0.34), STONE)
	P._box(st, Vector3(0.0, 0.19, 0.0), Vector3(w, 0.30, d), WOOD_DARK)
	P._box(st, Vector3(0.0, 0.37, 0.0), Vector3(w + 0.08, 0.07, d + 0.08), WOOD)
	# Стойки длинных стен (x = ±hx): пять на сторону.
	for sx in [-hx, hx]:
		for sz in [-hz, -hz * 0.5, 0.0, hz * 0.5, hz]:
			P._box(st, Vector3(sx, 0.40 + (h - 0.40) * 0.5, sz),
				Vector3(0.12, h - 0.40, 0.12), WOOD)
	# Средние стойки торцов; на торце +Z — ещё косяки двери.
	for sz in [-hz, hz]:
		for sx in [-hx * 0.5, hx * 0.5]:
			P._box(st, Vector3(sx, 0.40 + (h - 0.40) * 0.5, sz),
				Vector3(0.10, h - 0.40, 0.10), WOOD)
	for dx in [-DOOR_HALF, DOOR_HALF]:
		P._box(st, Vector3(dx, 0.40 + (h - 0.40) * 0.5, hz),
			Vector3(0.09, h - 0.40, 0.11), WOOD_LIGHT)
	P._box(st, Vector3(0.0, 2.02, hz), Vector3(DOOR_HALF * 2.0 + 0.12, 0.09, 0.11), WOOD_LIGHT)
	P._box(st, Vector3(0.32, 1.22, hz + 0.09), Vector3(0.05, 0.18, 0.05), WOOD_DARK)
	# Верхняя обвязка по периметру и подконьковая балка.
	for sz in [-hz, hz]:
		P._box(st, Vector3(0.0, h + 0.03, sz), Vector3(w + 0.1, 0.12, 0.12), WOOD_LIGHT)
	for sx in [-hx, hx]:
		P._box(st, Vector3(sx, h + 0.03, 0.0), Vector3(0.12, 0.12, d + 0.1), WOOD_LIGHT)
	# Двускатная кровля: конёк на h + 0.55, стропила по скатам и слеги.
	var ridge_y := h + 0.55
	var ang := atan2(ridge_y - h, hx)
	var slope_len := sqrt(hx * hx + (ridge_y - h) * (ridge_y - h))
	for side in [-1.0, 1.0]:
		var mid := Vector3(float(side) * hx * 0.5, (h + ridge_y) * 0.5, 0.0)
		var basis := Basis(Vector3.BACK, -float(side) * ang)
		for sz in [-hz, -hz * 0.5, 0.0, hz * 0.5, hz]:
			P._box(st, mid + basis * Vector3(0.0, 0.02, 0.0) + Vector3(0.0, 0.0, sz),
				Vector3(slope_len + 0.06, 0.09, 0.09), WOOD, basis)
		# Лобовые доски ската спереди и сзади (чуть выступают за каркас).
		for sz in [-hz, hz]:
			P._box(st, mid + basis * Vector3(0.0, -0.02, 0.0) + Vector3(0.0, 0.0, float(sz) * 1.02),
				Vector3(slope_len + 0.18, 0.07, 0.08), WOOD_DARK, basis)
	P._box(st, Vector3(0.0, ridge_y + 0.04, 0.0), Vector3(0.16, 0.14, d + 0.28), WOOD_DARK)
	# Грядки внутри: тёмная земля и три рядка зелени с бороздками.
	P._box(st, Vector3(0.0, 0.42, 0.0), Vector3(w - 0.5, 0.12, d - 0.5), SOIL)
	for i in 3:
		var gx := -0.85 + 0.85 * float(i)
		P._box(st, Vector3(gx, 0.50, 0.0), Vector3(0.54, 0.08, d - 1.1), SOIL_DARK)
		P._box(st, Vector3(gx, 0.56, 0.0), Vector3(0.46, 0.10, d - 1.3), GREENS)
		for k in 5:
			var gz := -2.1 + 1.05 * float(k)
			P._box(st, Vector3(gx, 0.66, gz), Vector3(0.34, 0.14, 0.62),
				GREENS_LIGHT if (i + k) % 2 == 0 else GREENS)
	return P._finish(st, "Greenhouse")


## Стекло: скаты кровли, длинные стены, торцы и дверное полотно — один
## прозрачный меш (albedo с альфой, двусторонний, гладкий).
func _build_glass() -> MeshInstance3D:
	var st: SurfaceTool = P._begin()
	var w: float = SIZE.x
	var h: float = SIZE.y
	var d: float = SIZE.z
	var hx := w * 0.5
	var hz := d * 0.5
	var ridge_y := h + 0.55
	var ang := atan2(ridge_y - h, hx)
	var slope_len := sqrt(hx * hx + (ridge_y - h) * (ridge_y - h))
	for side in [-1.0, 1.0]:
		var mid := Vector3(float(side) * hx * 0.5, (h + ridge_y) * 0.5, 0.0)
		var basis := Basis(Vector3.BACK, -float(side) * ang)
		P._box(st, mid + basis * Vector3(0.0, 0.055, 0.0), Vector3(slope_len, 0.03, d + 0.12),
			Color.WHITE, basis)
	# Длинные стены (x = ±hx) — цельные полотна между обвязкой и крышей.
	for sx in [-hx, hx]:
		P._box(st, Vector3(float(sx), 0.40 + (h - 0.40) * 0.5, 0.0),
			Vector3(0.03, h - 0.44, d - 0.16), Color.WHITE)
	# Торец -Z: два полотна по сторонам от средней стойки.
	for sx in [-hx * 0.5, hx * 0.5]:
		P._box(st, Vector3(float(sx), 0.40 + (h - 0.40) * 0.5, -hz),
			Vector3(w * 0.5 - 0.10, h - 0.44, 0.03), Color.WHITE)
	# Торец +Z: боковые стёкла по сторонам двери и само дверное полотно.
	var side_w := (w * 0.5 - DOOR_HALF - 0.10) * 0.5
	for sx: float in [-(DOOR_HALF + 0.07 + side_w), DOOR_HALF + 0.07 + side_w]:
		P._box(st, Vector3(sx, 0.40 + (h - 0.40) * 0.5, hz),
			Vector3(side_w, h - 0.44, 0.03), Color.WHITE)
	P._box(st, Vector3(0.0, 1.22, hz + 0.03), Vector3(DOOR_HALF * 2.0 - 0.12, 1.48, 0.03), Color.WHITE)
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.62, 0.82, 0.86, 0.40)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.roughness = 0.12
	glass.metallic_specular = 0.65
	mi.material_override = glass
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
