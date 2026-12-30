extends Node3D
## Хутор (открывается с Акта III, флаг act3_done): пятно x 36…58, z 20…40 к
## востоку от дома Степана и мастерской. Домик Ефима, пасека с ульями,
## сыроварня, сушилка, коптильня, кеговая, упаковка, пресс, ледник, крупорушка,
## заторный чан, погреб и завал — 12 станций HutorStation, разнесённых на 3–5 м.
##
## Зона видна и активна только при HutorScript.is_open(): при закрытом хуторе всё
## скрыто, process_mode выключен, коллайдеры переведены в слой 0. При открытии
## HutorScript.ensure_unlocked() выдаёт 10 чертежей хуторских станков.

const HutorScript := preload("res://core/hutor.gd")
const HutorStationScript := preload("res://stations/hutor/hutor_station.gd")
const EfimNpcScript := preload("res://world/hutor/efim_npc.gd")
const LampPoolScript := preload("res://world/lamp_pool.gd")

const RUBBLE_FLAG := "hutor_rubble_cleared"
## Дальше этого от камеры мелкие постройки хутора не рисуются (см. _apply_render_range).
const HUTOR_RENDER_RANGE := 46.0

## Пятно хутора и его планировка. Координаты — мировые XZ, высота — рельеф.
const MIN_X := 36.5
const MAX_X := 58.0
const MIN_Z := 20.0
const MAX_Z := 40.0
const ENTRANCE_Z := 27.5
const PATH_Z := 27.5

const HOUSE_POS := Vector2(51.5, 36.0)
const EFIM_POS := Vector2(53.6, 32.8)
const HIVE_POSITIONS: Array[Vector2] = [
	Vector2(38.9, 34.2), Vector2(40.3, 33.7), Vector2(41.7, 34.2),
	Vector2(39.6, 35.9), Vector2(41.2, 36.1),
]
const HIVE_SMOKE_POS := Vector2(40.4, 34.8)

const HONEY_POS := Vector2(44.2, 35.6)
const CHEESE_POS := Vector2(39.0, 29.6)
const DRYER_POS := Vector2(43.0, 29.4)
const SMOKEHOUSE_POS := Vector2(47.0, 29.6)
const PRESS_POS := Vector2(51.0, 29.4)
const CRUSHER_POS := Vector2(55.0, 29.6)
const ICEHOUSE_POS := Vector2(38.8, 24.2)
const MASH_TUN_POS := Vector2(42.8, 24.4)
const CELLAR_POS := Vector2(46.8, 23.6)
const KEG_POS := Vector2(50.8, 24.4)
const CRATE_POS := Vector2(54.8, 24.4)
const RUBBLE_POS := Vector2(54.8, 21.2)

const LANTERN_POSITIONS: Array[Vector2] = [
	Vector2(36.9, 28.9), Vector2(46.8, 28.4), Vector2(46.8, 33.2), Vector2(50.4, 33.0),
]

var _active := false
var _initialized := false
var _rubble_node: Node = null
var _rubble_applied := false


func _ready() -> void:
	_build_house()
	_build_fence()
	_build_path()
	_build_hives()
	_build_lanterns()
	_build_signs()
	_build_stations()
	_build_efim()
	_apply_render_range(self)
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(_refresh)
	_refresh()


## Дальность отрисовки построек хутора: со двора Степана (40–60 м) станции, ульи
## и вывески уже не читаются глазом, но стоят ~110 draw calls; в самом хуторе
## (до 25 м) всё в пределах дальности.
func _apply_render_range(node: Node) -> void:
	if node is GeometryInstance3D and node != self:
		var geo := node as GeometryInstance3D
		geo.visibility_range_end = HUTOR_RENDER_RANGE
		geo.visibility_range_end_margin = 6.0
	for ch in node.get_children():
		_apply_render_range(ch)


func _on_state_changed(_topic: String) -> void:
	_refresh()


func _refresh() -> void:
	var open := HutorScript.is_open()
	if open:
		HutorScript.ensure_unlocked()
	if not _initialized or open != _active:
		_initialized = true
		_apply_active(open)
	_update_rubble()


func _apply_active(active: bool) -> void:
	_active = active
	visible = active
	process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	_apply_collision(self, active)


## Включить/выключить коллайдеры всего поддерева, запомнив родной слой тела.
func _apply_collision(node: Node, active: bool) -> void:
	if node is CollisionObject3D:
		var body := node as CollisionObject3D
		if not body.has_meta("hutor_layer"):
			var layer := body.collision_layer
			if layer == 0:
				layer = InteractableBase.INTERACT_LAYER
			body.set_meta("hutor_layer", layer)
		var hidden := bool(body.get_meta("hutor_hidden", false))
		body.collision_layer = int(body.get_meta("hutor_layer")) if active and not hidden else 0
	for child in node.get_children():
		_apply_collision(child, active)


func _update_rubble() -> void:
	if _rubble_node == null:
		return
	var cleared := bool(WorldState.quest_flags.get(RUBBLE_FLAG, false))
	if cleared == _rubble_applied:
		return
	_rubble_applied = cleared
	_rubble_node.call("refresh_cleared")
	_apply_collision(self, _active)


func _ground(x: float, z: float) -> float:
	var parent := get_parent()
	if parent != null:
		var builder: Variant = parent.get("builder")
		if builder != null and builder.has_method("terrain_height"):
			return float(builder.call("terrain_height", x, z))
	return 0.0


# ---------------------------------------------------------------------------
# Станции и Ефим
# ---------------------------------------------------------------------------

func _build_stations() -> void:
	_add_station("honey_extractor", "hutor_honey_01", HONEY_POS, 180.0)
	_add_station("cheese_dairy", "hutor_cheese_01", CHEESE_POS, 180.0)
	_add_station("dryer", "hutor_dryer_01", DRYER_POS, 180.0)
	_add_station("smokehouse", "hutor_smokehouse_01", SMOKEHOUSE_POS, 180.0)
	_add_station("press", "hutor_press_01", PRESS_POS, 180.0)
	_add_station("crusher", "hutor_crusher_01", CRUSHER_POS, 180.0)
	_add_station("icehouse", "hutor_icehouse_01", ICEHOUSE_POS, 0.0)
	_add_station("mash_tun", "hutor_mash_tun_01", MASH_TUN_POS, 0.0)
	_add_station("cellar", "hutor_cellar_01", CELLAR_POS, 0.0)
	_add_station("keg_station", "hutor_keg_01", KEG_POS, 0.0)
	_add_station("crate_packer", "hutor_pack_01", CRATE_POS, 0.0)
	_rubble_node = _add_station("rubble", "hutor_rubble_01", RUBBLE_POS, 0.0)


func _add_station(kind: String, station_id: String, pos: Vector2, yaw: float) -> Node:
	var st: Variant = HutorStationScript.new()
	st.name = "Station_%s" % kind
	st.kind = kind
	st.station_id = station_id
	match kind:
		"cellar":
			st.station_name = "Погреб"
		"rubble":
			st.station_name = "Завал"
		_:
			st.station_name = String(HutorScript.MACHINE_NAMES.get(kind, kind.capitalize()))
	st.position = Vector3(pos.x, _ground(pos.x, pos.y), pos.y)
	st.rotation_degrees.y = yaw
	add_child(st)
	return st


func _build_efim() -> void:
	var efim := EfimNpcScript.new() as Node3D
	efim.name = "Efim"
	efim.position = Vector3(EFIM_POS.x, _ground(EFIM_POS.x, EFIM_POS.y), EFIM_POS.y)
	efim.rotation_degrees.y = 180.0
	add_child(efim)


# ---------------------------------------------------------------------------
# Визуал хутора
# ---------------------------------------------------------------------------

func _build_house() -> void:
	var house := _build_house_model()
	house.name = "EfimHouse"
	house.position = Vector3(HOUSE_POS.x, _ground(HOUSE_POS.x, HOUSE_POS.y), HOUSE_POS.y)
	add_child(house)
	var smoke := AmbientFx.smoke(10)
	smoke.name = "ChimneySmoke"
	smoke.position = Vector3(1.25, 5.25, 0.65)
	house.add_child(smoke)
	var body := StaticBody3D.new()
	body.name = "HouseCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.8, 2.8, 3.7)
	var collision := CollisionShape3D.new()
	collision.name = "Shape"
	collision.shape = shape
	collision.position = Vector3(0.0, 1.4, 0.0)
	body.add_child(collision)
	house.add_child(body)


func _build_house_model() -> Node3D:
	var b := KvassModels.Builder.new()
	var w := 4.6
	var d := 3.6
	b.box("dark", Vector3(0.0, 0.15, 0.0), Vector3(w + 0.3, 0.30, d + 0.3))
	for i in 5:
		b.box("oak" if i % 2 == 0 else "pine", Vector3(0.0, 0.54 + float(i) * 0.47, 0.0),
			Vector3(w, 0.44, d))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.cyl("dark", Vector3(sx * w * 0.5, 1.45, sz * d * 0.5), 0.15, 0.15, 2.6, 8)
	# Фронтоны и двускатная крыша, конёк вдоль Z.
	var gable: Array = [Vector2(-w * 0.5 - 0.1, 2.72), Vector2(w * 0.5 + 0.1, 2.72),
		Vector2(0.0, 4.05)]
	b.extrude("pine", gable, -d * 0.5, d * 0.5)
	var slope := rad_to_deg(atan2(1.33, w * 0.5 + 0.35))
	for side in [-1.0, 1.0]:
		b.box("dark", Vector3(side * (w * 0.25 + 0.08), 3.42, 0.0),
			Vector3(2.95, 0.10, d + 0.8), Vector3(0.0, 0.0, side * -slope))
	b.box("oak", Vector3(0.0, 4.06, 0.0), Vector3(0.18, 0.12, d + 0.9))
	# Труба.
	b.box("brick", Vector3(1.25, 4.35, 0.65), Vector3(0.48, 1.40, 0.48))
	b.box("brick_light", Vector3(1.25, 5.08, 0.65), Vector3(0.58, 0.10, 0.58))
	# Дверь и окна на переднем торце (-Z) и на восточной стене.
	b.box("dark", Vector3(-0.95, 1.38, -d * 0.5 - 0.04), Vector3(0.95, 1.85, 0.10))
	b.box("linen", Vector3(-0.95, 1.45, -d * 0.5 - 0.085), Vector3(0.55, 0.60, 0.03))
	b.box("iron", Vector3(-0.60, 1.35, -d * 0.5 - 0.10), Vector3(0.06, 0.18, 0.05))
	b.box("glow", Vector3(0.85, 1.65, -d * 0.5 - 0.03), Vector3(0.78, 0.78, 0.06))
	b.box("dark", Vector3(0.85, 2.07, -d * 0.5 - 0.06), Vector3(0.90, 0.08, 0.08))
	b.box("dark", Vector3(0.85, 1.23, -d * 0.5 - 0.06), Vector3(0.90, 0.08, 0.08))
	b.box("dark", Vector3(0.85, 1.65, -d * 0.5 - 0.06), Vector3(0.08, 0.80, 0.08))
	b.box("glow", Vector3(w * 0.5 + 0.04, 1.70, 0.2), Vector3(0.06, 0.72, 0.72))
	b.box("dark", Vector3(w * 0.5 + 0.07, 2.10, 0.2), Vector3(0.08, 0.08, 0.86))
	b.box("dark", Vector3(w * 0.5 + 0.07, 1.30, 0.2), Vector3(0.08, 0.08, 0.86))
	return KvassModels._finish(b, "EfimHouseModel")


func _build_hive() -> Node3D:
	var b := KvassModels.Builder.new()
	b.box("dark", Vector3(0.0, 0.06, 0.0), Vector3(0.66, 0.12, 0.56))
	b.box("pine", Vector3(0.0, 0.45, 0.0), Vector3(0.56, 0.66, 0.46))
	b.box("ochre", Vector3(0.0, 0.82, 0.0), Vector3(0.66, 0.10, 0.56))
	b.box("dark", Vector3(0.0, 0.90, 0.0), Vector3(0.50, 0.08, 0.42))
	b.box("soot", Vector3(0.0, 0.20, 0.24), Vector3(0.22, 0.05, 0.04))
	return KvassModels._finish(b, "Hive")


func _build_hives() -> void:
	var hives := Node3D.new()
	hives.name = "Hives"
	add_child(hives)
	for i in HIVE_POSITIONS.size():
		var p := HIVE_POSITIONS[i]
		var hive := _build_hive()
		hive.name = "Hive%d" % (i + 1)
		hive.position = Vector3(p.x, _ground(p.x, p.y), p.y)
		hive.rotation_degrees.y = 170.0 + float(i % 3) * 8.0
		hives.add_child(hive)
	var smoke := AmbientFx.smoke(8)
	smoke.name = "HivesSmoke"
	smoke.position = Vector3(HIVE_SMOKE_POS.x, _ground(HIVE_SMOKE_POS.x, HIVE_SMOKE_POS.y) + 1.3,
		HIVE_SMOKE_POS.y)
	add_child(smoke)


func _build_fence() -> void:
	var b := KvassModels.Builder.new()
	_fence_run(b, Vector2(MIN_X, MAX_Z), Vector2(MAX_X, MAX_Z))
	_fence_run(b, Vector2(MIN_X, MIN_Z), Vector2(MAX_X, MIN_Z))
	_fence_run(b, Vector2(MAX_X, MIN_Z), Vector2(MAX_X, MAX_Z))
	_fence_run(b, Vector2(MIN_X, MIN_Z), Vector2(MIN_X, ENTRANCE_Z - 1.6))
	_fence_run(b, Vector2(MIN_X, ENTRANCE_Z + 1.6), Vector2(MIN_X, MAX_Z))
	add_child(KvassModels._finish(b, "Fence"))


func _fence_run(b: KvassModels.Builder, from: Vector2, to: Vector2) -> void:
	var dir := to - from
	var length := dir.length()
	if length <= 0.01:
		return
	var posts := maxi(1, int(round(length / 2.0)))
	for i in posts + 1:
		var p := from + dir * (float(i) / float(posts))
		b.box("dark", Vector3(p.x, _ground(p.x, p.y) + 0.65, p.y), Vector3(0.14, 1.30, 0.14))
	var segments := maxi(1, int(ceil(length / 2.0)))
	for i in segments:
		var p0 := from + dir * (float(i) / float(segments))
		var p1 := from + dir * (float(i + 1) / float(segments))
		var mid := (p0 + p1) * 0.5
		var seg := p1 - p0
		var yaw := rad_to_deg(atan2(seg.x, seg.y))
		var gy := _ground(mid.x, mid.y)
		for rail_y in [0.45, 0.95]:
			b.box("pine", Vector3(mid.x, gy + rail_y, mid.y), Vector3(0.08, 0.14, seg.length()),
				Vector3(0.0, yaw, 0.0))


func _build_path() -> void:
	var b := KvassModels.Builder.new()
	_path_line(b, Vector2(35.0, PATH_Z), Vector2(57.2, PATH_Z))
	_path_line(b, Vector2(46.8, PATH_Z), Vector2(46.8, 33.4))
	_path_line(b, Vector2(46.8, 33.4), Vector2(52.0, 33.4))
	add_child(KvassModels._finish(b, "Path"))


func _path_line(b: KvassModels.Builder, from: Vector2, to: Vector2) -> void:
	var dir := to - from
	var length := dir.length()
	if length <= 0.01:
		return
	var steps := maxi(1, int(ceil(length / 1.1)))
	for i in steps:
		var p := from + dir * ((float(i) + 0.5) / float(steps))
		b.box("linen", Vector3(p.x, _ground(p.x, p.y) + 0.025, p.y), Vector3(0.86, 0.06, 0.86))


func _build_lanterns() -> void:
	var spots: Array[Vector3] = []
	for p in LANTERN_POSITIONS:
		var b := KvassModels.Builder.new()
		b.box("dark", Vector3(0.0, 0.08, 0.0), Vector3(0.22, 0.16, 0.22))
		b.box("dark", Vector3(0.0, 1.05, 0.0), Vector3(0.10, 1.90, 0.10))
		b.box("iron", Vector3(0.0, 2.02, 0.0), Vector3(0.30, 0.05, 0.05))
		b.cyl("glow", Vector3(0.0, 1.80, 0.0), 0.07, 0.10, 0.24, 6)
		b.cyl("iron", Vector3(0.0, 1.94, 0.0), 0.13, 0.04, 0.08, 6)
		var lantern := KvassModels._finish(b, "Lantern")
		var base_y := _ground(p.x, p.y)
		lantern.position = Vector3(p.x, base_y, p.y)
		add_child(lantern)
		spots.append(Vector3(p.x, base_y + 1.80, p.y))
	# Плафоны фонарей — эмиссивный материал `glow`, реальный свет — ночной пул.
	var pool := LampPoolScript.new()
	pool.name = "LampLights"
	pool.positions = spots
	pool.pool_size = 2
	pool.light_energy = 1.5
	pool.light_range = 7.0
	pool.max_distance = 12.0
	add_child(pool)


func _build_signs() -> void:
	var b := KvassModels.Builder.new()
	var gate_y := _ground(36.9, 25.3)
	b.box("dark", Vector3(36.92, gate_y + 1.05, 25.3), Vector3(0.12, 2.10, 0.12))
	b.box("pine", Vector3(36.88, gate_y + 1.92, 25.3), Vector3(0.07, 0.48, 1.50))
	var hutor_sign := Label3D.new()
	hutor_sign.name = "HutorSign"
	hutor_sign.text = "ХУТОР"
	hutor_sign.font_size = 64
	hutor_sign.pixel_size = 0.0065
	hutor_sign.modulate = Color(1.0, 0.93, 0.76)
	hutor_sign.outline_size = 12
	hutor_sign.outline_modulate = Color(0.10, 0.07, 0.04)
	hutor_sign.position = Vector3(36.82, gate_y + 1.92, 25.3)
	hutor_sign.rotation_degrees.y = -90.0
	add_child(hutor_sign)

	var apiary_y := _ground(40.4, 32.6)
	b.box("dark", Vector3(40.4, apiary_y + 0.80, 32.6), Vector3(0.10, 1.60, 0.10))
	b.box("pine", Vector3(40.4, apiary_y + 1.50, 32.6), Vector3(1.10, 0.34, 0.07))
	var apiary_sign := Label3D.new()
	apiary_sign.name = "ApiarySign"
	apiary_sign.text = "ПАСЕКА"
	apiary_sign.font_size = 48
	apiary_sign.pixel_size = 0.006
	apiary_sign.modulate = Color(1.0, 0.93, 0.76)
	apiary_sign.outline_size = 10
	apiary_sign.outline_modulate = Color(0.10, 0.07, 0.04)
	apiary_sign.position = Vector3(40.4, apiary_y + 1.50, 32.54)
	apiary_sign.rotation_degrees.y = 180.0
	add_child(apiary_sign)
	add_child(KvassModels._finish(b, "Signs"))
