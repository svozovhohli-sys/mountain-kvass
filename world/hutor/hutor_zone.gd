extends Node3D
## Хутор (открывается с Акта III, флаг act3_done): пятно x 36…58, z 20…40 к
## востоку от дома Степана и мастерской. Тринадцать точек HutorStation собраны
## в четыре тематических кластера вокруг широкой площади (z 24…30) с дорожкой
## по центру: пасека/мёд (медогонка у ульев), овин (сушильня + коптильня),
## сыроварня/пресс у дома Ефима и кладовая линия вдоль южного забора (ледник,
## заторный чан, крупорушка, погреб, упаковка, кеговая); завал — в юго-восточном
## углу за кеговой. У каждого кластера свой навес, между кластерами плетни.
##
## Зона видна и активна только при HutorScript.is_open(): при закрытом хуторе всё
## скрыто, process_mode выключен, коллайдеры переведены в слой 0. При открытии
## HutorScript.ensure_unlocked() выдаёт 10 чертежей хуторских станков.

const HutorScript := preload("res://core/hutor.gd")
const HutorStationScript := preload("res://stations/hutor/hutor_station.gd")
const EfimNpcScript := preload("res://world/hutor/efim_npc.gd")
const LampPoolScript := preload("res://world/lamp_pool.gd")
const WindFlagsScript := preload("res://world/wind_flags.gd")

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

## Кластер «Пасека/мёд»: медогонка под односкатным навесом у ульев.
const HONEY_POS := Vector2(43.3, 34.55)
## Кластер «Овин»: сушильня и коптильня под общей двускатной крышей (z +1.3).
const DRYER_POS := Vector2(42.2, 30.7)
const SMOKEHOUSE_POS := Vector2(45.3, 31.0)
## Кластер «Сыроварня/пресс»: навес у дома Ефима, восточнее колодца.
const CHEESE_POS := Vector2(51.5, 30.8)
const PRESS_POS := Vector2(54.6, 30.5)
## Кластер «Кладовая линия» вдоль южного забора (z −1.2 от прежнего ряда):
## холод → зерно → затор → погреб → упаковка → кеговая; завал — за кеговой.
const ICEHOUSE_POS := Vector2(38.6, 22.8)
const MASH_TUN_POS := Vector2(41.8, 23.0)
const CRUSHER_POS := Vector2(45.0, 22.8)
const CELLAR_POS := Vector2(48.2, 22.7)
const KEG_POS := Vector2(51.4, 22.9)
const CRATE_POS := Vector2(54.8, 24.4)
const RUBBLE_POS := Vector2(54.6, 21.2)

## Фонари: оба конца площади, перекрёсток троп и углы кластеров.
const LANTERN_POSITIONS: Array[Vector2] = [
	Vector2(36.9, 28.9), Vector2(40.8, 26.5), Vector2(46.8, 28.4), Vector2(46.8, 33.2),
	Vector2(50.4, 33.0), Vector2(52.2, 28.7), Vector2(56.3, 26.6),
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
	_build_revival()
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
	# Пасека/мёд.
	_add_station("honey_extractor", "hutor_honey_01", HONEY_POS, 180.0)
	# Овин (сушильня + коптильня): фронт на площадь, лицом на юг.
	_add_station("dryer", "hutor_dryer_01", DRYER_POS, 180.0)
	_add_station("smokehouse", "hutor_smokehouse_01", SMOKEHOUSE_POS, 180.0)
	# Сыроварня и пресс — у дома Ефима.
	_add_station("cheese_dairy", "hutor_cheese_01", CHEESE_POS, 180.0)
	_add_station("press", "hutor_press_01", PRESS_POS, 180.0)
	# Кладовая линия вдоль южного забора: фронт на север, к площади.
	_add_station("icehouse", "hutor_icehouse_01", ICEHOUSE_POS, 0.0)
	_add_station("mash_tun", "hutor_mash_tun_01", MASH_TUN_POS, 0.0)
	_add_station("crusher", "hutor_crusher_01", CRUSHER_POS, 0.0)
	_add_station("cellar", "hutor_cellar_01", CELLAR_POS, 0.0)
	_add_station("crate_packer", "hutor_pack_01", CRATE_POS, 0.0)
	_add_station("keg_station", "hutor_keg_01", KEG_POS, 0.0)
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
	# Дорожки от площади к кластерам: в овин (между сушильней и коптильней),
	# к медогонке, к сыроварне и прессу, к южным станциям и заторной.
	_path_line(b, Vector2(43.7, PATH_Z), Vector2(43.7, 31.1))
	_path_line(b, Vector2(46.8, 33.4), Vector2(43.6, 33.42))
	_path_line(b, Vector2(51.5, 33.35), Vector2(51.5, 31.85))
	_path_line(b, Vector2(54.6, PATH_Z), Vector2(54.6, 29.55))
	_path_line(b, Vector2(38.25, PATH_Z), Vector2(38.25, 24.55))
	_path_line(b, Vector2(41.8, PATH_Z), Vector2(41.8, 24.35))
	_path_line(b, Vector2(48.2, PATH_Z), Vector2(48.2, 24.05))
	_path_line(b, Vector2(51.4, PATH_Z), Vector2(51.4, 25.25))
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
	# Указатель-столб у входа: три доски-стрелки на кластеры, лицом на юг.
	var dir_y := _ground(37.6, 29.66)
	b.box("dark", Vector3(37.6, dir_y + 1.18, 29.66), Vector3(0.13, 2.36, 0.13))
	b.box("pine", Vector3(37.6, dir_y + 2.38, 29.66), Vector3(0.19, 0.07, 0.19))
	for board in [["ПАСЕКА", 37.26, 2.10, 1.15, "SignPaseka"], ["СЫРОВАРНЯ", 37.98, 1.76, 1.35, "SignSyrovarnya"],
			["ПОГРЕБ", 37.90, 1.42, 1.05, "SignPogreb"]]:
		var bx := float(board[1])
		var by := float(board[2])
		var bw := float(board[3])
		b.box("pine", Vector3(bx, dir_y + by, 29.565), Vector3(bw, 0.27, 0.045))
		var arrow := Label3D.new()
		arrow.name = String(board[4])
		arrow.text = String(board[0])
		arrow.font_size = 44
		arrow.pixel_size = 0.0052
		arrow.modulate = Color(1.0, 0.93, 0.76)
		arrow.outline_size = 10
		arrow.outline_modulate = Color(0.10, 0.07, 0.04)
		arrow.position = Vector3(bx, dir_y + by, 29.535)
		arrow.rotation_degrees.y = 180.0
		add_child(arrow)
	add_child(KvassModels._finish(b, "Signs"))


# ---------------------------------------------------------------------------
# Наполнение локаций (docs/REVIVAL_PLAN.md, Хутор)
# ---------------------------------------------------------------------------
## Только визуальный декор: все пропсы в одном Builder (1 draw call на материал),
## крупное — с коллизиями в RevivalColliders; гирлянды флажков — WindFlags.
## Навесы кластеров, плетни, яблони, мешки и цветы — в том же Builder'е и той же
## палитре, что и раньше (новых материалов не добавляют). Фонари у столбов уже
## дают ночной пул (LampLights), животных нет.
func _build_revival() -> void:
	if get_node_or_null("RevivalProps") != null:
		return
	var b := KvassModels.Builder.new()
	# 1. Пасека: два бревна-дуплянки, мёд-кадки у медогонки, рамка с сотами.
	for p in [Vector2(39.8, 37.8), Vector2(42.0, 37.6)]:
		var y: float = _ground(p.x, p.y)
		b.cyl("oak", Vector3(p.x, y + 0.62, p.y), 0.24, 0.24, 0.78, 9, Vector3(0.0, 0.0, 90.0))
		b.box("dark", Vector3(p.x, y + 0.18, p.y), Vector3(0.5, 0.36, 0.24))
		b.box("dark", Vector3(p.x + 0.26, y + 0.09, p.y), Vector3(0.28, 0.18, 0.3))
		b.ball("dark", Vector3(p.x - 0.02, y + 0.72, p.y + 0.225), Vector3(0.035, 0.035, 0.02), 6, 3)
	for p in [Vector2(45.35, 34.2), Vector2(45.62, 34.68)]:
		var y: float = _ground(p.x, p.y)
		b.cyl("oak", Vector3(p.x, y + 0.31, p.y), 0.26, 0.25, 0.62, 10)
		for hy in [0.14, 0.48]:
			b.cyl("iron", Vector3(p.x, y + hy, p.y), 0.275, 0.275, 0.045, 10)
		b.cyl("ochre", Vector3(p.x, y + 0.625, p.y), 0.22, 0.22, 0.03, 10)
	var fy: float = _ground(38.6, 33.4)
	b.box("pine", Vector3(38.6, fy + 0.36, 33.42), Vector3(0.5, 0.68, 0.045), Vector3(74.0, 0.0, -12.0))
	b.box("ochre", Vector3(38.6, fy + 0.37, 33.47), Vector3(0.36, 0.5, 0.03), Vector3(74.0, 0.0, -12.0))

	# 2. Сеновал и колодец: стог у дома Ефима, телега у пасеки, колодец-журавль,
	# две поленницы (у пасеки и под задней стеной овина), корыто.
	var hay: float = _ground(47.4, 36.5)
	b.cyl("ochre", Vector3(47.4, hay + 0.42, 36.5), 0.84, 0.86, 0.84, 11)
	b.cyl("ochre", Vector3(47.4, hay + 1.24, 36.5), 0.84, 0.07, 0.82, 11)
	b.cyl("ochre", Vector3(47.4, hay + 1.68, 36.5), 0.10, 0.03, 0.20, 6)
	var cy: float = _ground(39.4, 31.4)
	b.box("pine", Vector3(39.4, cy + 0.62, 31.4), Vector3(1.7, 0.42, 0.9))
	b.box("dark", Vector3(39.4, cy + 0.86, 30.95), Vector3(1.7, 0.28, 0.06))
	b.box("dark", Vector3(39.4, cy + 0.86, 31.85), Vector3(1.7, 0.28, 0.06))
	b.ball("ochre", Vector3(39.4, cy + 1.02, 31.4), Vector3(0.78, 0.30, 0.42), 9, 4)
	for wx in [38.6, 40.2]:
		for wz in [30.9, 31.9]:
			b.cyl("dark", Vector3(wx, cy + 0.34, wz), 0.34, 0.34, 0.09, 10, Vector3(90.0, 0.0, 0.0))
	for sz in [31.1, 31.7]:
		b.box("pine", Vector3(40.65, cy + 0.55, sz), Vector3(0.9, 0.07, 0.07))
	var wy: float = _ground(48.9, 31.6)
	b.cyl("dark", Vector3(48.9, wy + 0.18, 31.6), 0.58, 0.58, 0.36, 10)
	b.cyl("iron", Vector3(48.9, wy + 0.37, 31.6), 0.60, 0.60, 0.05, 10)
	for sx in [-0.52, 0.52]:
		b.box("dark", Vector3(48.9 + sx, wy + 1.05, 31.6), Vector3(0.1, 2.1, 0.1))
	b.box("pine", Vector3(48.9, wy + 2.10, 31.6), Vector3(1.3, 0.1, 0.1))
	b.box("pine", Vector3(49.15, wy + 1.95, 31.6), Vector3(0.09, 2.7, 0.09), Vector3(0.0, 0.0, 14.0))
	b.cyl("dark", Vector3(49.52, wy + 1.40, 31.6), 0.016, 0.016, 0.7, 5)
	b.cyl("dark", Vector3(49.52, wy + 0.90, 31.6), 0.16, 0.13, 0.22, 8)
	var py: float = _ground(36.9, 32.0)
	for row in 4:
		for col in 3:
			b.cyl("pine", Vector3(36.9 + (float(col) - 1.0) * 0.33 + (0.08 if row % 2 == 1 else 0.0),
				py + 0.10 + float(row) * 0.16, 32.0), 0.08, 0.08, 0.58, 7, Vector3(90.0, 0.0, 0.0))
	var py2: float = _ground(45.6, 32.55)
	for row in 4:
		for col in 3:
			b.cyl("pine", Vector3(45.6 + (float(col) - 1.0) * 0.33 + (0.08 if row % 2 == 1 else 0.0),
				py2 + 0.10 + float(row) * 0.16, 32.55), 0.08, 0.08, 0.58, 7, Vector3(90.0, 0.0, 0.0))
	var ty: float = _ground(41.55, 32.62)
	b.box("dark", Vector3(41.55, ty + 0.34, 32.62), Vector3(1.3, 0.30, 0.42))
	for sx in [-0.5, 0.5]:
		b.box("dark", Vector3(41.55 + sx, ty + 0.13, 32.62), Vector3(0.09, 0.26, 0.36))

	# 3. Двор и станции: корзины у колодца, крынки, кеги в восточном углу, ящик,
	# мешки с зерном у заторной и погреба.
	for p in [Vector2(48.25, 29.68), Vector2(48.78, 29.9)]:
		var y: float = _ground(p.x, p.y)
		b.cyl("pine", Vector3(p.x, y + 0.11, p.y), 0.20, 0.22, 0.22, 8)
		for k in 2:
			b.ball("ochre" if k == 0 else "red",
				Vector3(p.x + (0.07 if k == 0 else -0.06), y + 0.24, p.y + (0.03 if k == 0 else 0.05)),
				Vector3(0.08, 0.08, 0.08), 6, 3)
	for p in [Vector2(49.75, 32.6), Vector2(50.05, 32.7)]:
		var y: float = _ground(p.x, p.y)
		b.cyl("brick_light", Vector3(p.x, y + 0.11, p.y), 0.095, 0.075, 0.22, 8)
		b.cyl("brick_light", Vector3(p.x, y + 0.25, p.y), 0.05, 0.06, 0.06, 8)
	for p in [Vector2(57.2, 24.75), Vector2(57.25, 25.35), Vector2(57.3, 25.95)]:
		var y: float = _ground(p.x, p.y)
		b.cyl("pine", Vector3(p.x, y + 0.28, p.y), 0.26, 0.22, 0.56, 10)
		for hy2 in [0.12, 0.44]:
			b.cyl("iron", Vector3(p.x, y + hy2, p.y), 0.265, 0.265, 0.04, 10)
	var ky: float = _ground(57.3, 23.05)
	b.box("pine", Vector3(57.3, ky + 0.25, 23.05), Vector3(0.5, 0.5, 0.5))
	for p in [Vector2(43.2, 23.55), Vector2(43.62, 23.72), Vector2(43.95, 23.52),
			Vector2(47.05, 24.6), Vector2(48.55, 23.85), Vector2(48.95, 23.82)]:
		_sack(b, p)

	# 4. Въезд: почтовый ящик, цветы, камни.
	var my: float = _ground(37.3, 26.2)
	b.box("dark", Vector3(37.3, my + 0.6, 26.2), Vector3(0.08, 1.2, 0.08))
	b.box("brick_light", Vector3(37.3, my + 1.32, 26.2), Vector3(0.36, 0.30, 0.26))
	b.box("red", Vector3(37.52, my + 1.36, 26.2), Vector3(0.03, 0.14, 0.1))
	for p in [Vector2(39.8, 26.7), Vector2(42.2, 28.4), Vector2(44.8, 26.6)]:
		_flower_clump(b, p)
	for p in [Vector2(40.6, 28.5), Vector2(43.5, 26.5)]:
		var y: float = _ground(p.x, p.y)
		b.ball("dark", Vector3(p.x, y + 0.09, p.y), Vector3(0.34, 0.20, 0.28), 7, 3)

	# 5. Сад: три старые яблони + две новые (юго-западный угол и у сыроварни),
	# тыквы, подсолнухи, пруд-кадка.
	for p in [Vector2(56.4, 34.2), Vector2(56.8, 38.2), Vector2(44.8, 38.6),
			Vector2(37.35, 21.2), Vector2(56.95, 29.65)]:
		_apple_tree(b, p)
	for p in [Vector2(55.2, 35.6), Vector2(54.9, 37.0), Vector2(45.9, 38.2), Vector2(43.9, 38.4),
			Vector2(37.95, 21.85), Vector2(56.5, 29.15)]:
		var y: float = _ground(p.x, p.y)
		b.ball("ochre", Vector3(p.x, y + 0.17, p.y), Vector3(0.26, 0.20, 0.26), 8, 3)
	for p in [Vector2(46.0, 39.3), Vector2(46.4, 39.4), Vector2(42.8, 39.0), Vector2(55.6, 39.3)]:
		var y: float = _ground(p.x, p.y)
		b.cyl("green", Vector3(p.x, y + 0.7, p.y), 0.026, 0.026, 1.4, 5)
		b.ball("ochre", Vector3(p.x, y + 1.44, p.y), Vector3(0.22, 0.22, 0.08), 8, 4)
		b.ball("dark", Vector3(p.x, y + 1.44, p.y + 0.045), Vector3(0.10, 0.10, 0.05), 6, 3)
	var oy: float = _ground(57.0, 36.2)
	b.cyl("pine", Vector3(57.0, oy + 0.26, 36.2), 0.56, 0.60, 0.52, 12)
	b.cyl("iron", Vector3(57.0, oy + 0.13, 36.2), 0.59, 0.59, 0.05, 12)
	b.cyl("iron", Vector3(57.0, oy + 0.39, 36.2), 0.59, 0.59, 0.05, 12)
	b.cyl("blue", Vector3(57.0, oy + 0.50, 36.2), 0.50, 0.50, 0.03, 12)
	for k in 5:
		var a := float(k) * 1.256 + 0.5
		b.cyl("green", Vector3(57.0 + cos(a) * 0.46, oy + 0.82, 36.2 + sin(a) * 0.46),
			0.020, 0.016, 0.72, 5)
	b.ball("green", Vector3(57.18, oy + 0.525, 36.02), Vector3(0.20, 0.03, 0.16), 7, 2)
	b.ball("green", Vector3(56.82, oy + 0.525, 36.34), Vector3(0.17, 0.03, 0.14), 7, 2)

	# 6. Навесы кластеров: пасека (односкатный), овин, сыроварня, заторная.
	# 6a. Пасека: односкатный навес над медогонкой, высокий край — к ульям.
	var a_y: float = _ground(43.48, 34.47)
	for post in [[42.30, 33.50, 2.06], [42.30, 35.45, 2.62], [44.66, 33.50, 2.06],
			[44.66, 35.45, 2.62]]:
		_shed_post(b, float(post[0]), float(post[1]), a_y, float(post[2]))
	_shed_lean(b, 42.05, 44.90, 33.28, 35.66, a_y, 2.02, 2.72)
	# 6b. Овин: двускатная крыша над сушильней и коптильней, задняя дощатая стена;
	# в заднем скате — дымник над трубой коптильни, чтобы дым уходил наружу.
	var o_y: float = _ground(43.6, 31.0)
	for post in [[41.28, 30.05], [41.28, 31.90], [46.22, 30.05], [46.22, 31.90]]:
		_shed_post(b, float(post[0]), float(post[1]), o_y, 2.92)
	_shed_gable(b, 41.05, 46.32, 30.975, 1.32, o_y, 2.95, 3.75, 43.9, 46.4)
	_plank_wall(b, 41.26, 46.24, 32.08, 2.80)
	# 6c. Сыроварня и пресс — навес у дома Ефима.
	var c_y: float = _ground(53.05, 30.85)
	for post in [[50.50, 29.95], [50.50, 31.75], [55.45, 29.95], [55.45, 31.75]]:
		_shed_post(b, float(post[0]), float(post[1]), c_y, 2.62)
	_shed_gable(b, 50.25, 55.70, 30.85, 1.15, c_y, 2.65, 3.25)
	# 6d. Заторная: навес над заторным чаном и крупорушкой, задняя стена.
	var m_y: float = _ground(43.35, 23.07)
	for post in [[40.75, 22.10], [40.75, 24.05], [45.95, 22.10], [45.95, 24.05]]:
		_shed_post(b, float(post[0]), float(post[1]), m_y, 2.77)
	_shed_gable(b, 40.45, 46.25, 23.07, 1.22, m_y, 2.80, 3.40)
	_plank_wall(b, 40.80, 45.90, 22.20, 2.80)

	# 7. Плетни-разделители между кластерами (низкие, с проходами спереди).
	for run in [[Vector2(42.40, 32.20), Vector2(42.40, 33.35)],
			[Vector2(49.95, 29.95), Vector2(49.95, 31.75)],
			[Vector2(55.85, 30.20), Vector2(55.85, 32.30)],
			[Vector2(40.20, 21.80), Vector2(40.20, 23.20)],
			[Vector2(46.60, 21.80), Vector2(46.60, 23.20)],
			[Vector2(49.55, 21.50), Vector2(49.55, 22.50)],
			[Vector2(53.15, 22.40), Vector2(53.15, 23.95)]]:
		_wattle_run(b, run[0], run[1])

	# 8. Цветы и трава у дома Ефима, у пасеки и по кромкам площади.
	for p in [Vector2(49.55, 34.02), Vector2(50.2, 34.0), Vector2(51.95, 34.03),
			Vector2(52.55, 34.0), Vector2(54.15, 34.75), Vector2(54.1, 35.5),
			Vector2(54.05, 36.3), Vector2(48.9, 35.3), Vector2(38.25, 33.1),
			Vector2(37.4, 34.6), Vector2(43.7, 37.7)]:
		_flower_clump(b, p)
	for p in [Vector2(37.1, 30.4), Vector2(53.1, 34.04), Vector2(54.2, 34.08),
			Vector2(56.9, 33.4), Vector2(37.9, 29.9), Vector2(56.9, 27.2),
			Vector2(40.5, 24.6), Vector2(44.4, 24.75)]:
		_grass_tuft(b, p)

	var props := KvassModels._finish(b, "RevivalProps")
	add_child(props)
	# Гирлянды флажков: вход (старая) и фронтоны всех четырёх навесов.
	for g in [
		[Vector3(39.0, _ground(39.0, 26.2), 26.2), Vector3(39.0, _ground(39.0, 28.8), 28.8),
			0.22, 6, 0.34, "HutorFlags"],
		[Vector3(42.15, a_y + 2.68, 35.60), Vector3(44.80, a_y + 2.68, 35.60),
			0.10, 5, 0.22, "ApiaryFlags"],
		[Vector3(41.45, o_y + 2.88, 29.73), Vector3(46.05, o_y + 2.88, 29.73),
			0.24, 10, 0.28, "OvinFlags"],
		[Vector3(50.55, c_y + 2.60, 29.74), Vector3(55.40, c_y + 2.60, 29.74),
			0.24, 10, 0.28, "DairyFlags"],
		[Vector3(40.80, m_y + 2.74, 24.30), Vector3(45.90, m_y + 2.74, 24.30),
			0.24, 10, 0.28, "MaltFlags"],
	]:
		var garland := WindFlagsScript.new()
		garland.name = String(g[5])
		add_child(garland)
		garland.call("setup", g[0], g[1], float(g[2]), int(g[3]), float(g[4]))

	var body := StaticBody3D.new()
	body.name = "RevivalColliders"
	body.collision_layer = 1
	body.collision_mask = 0
	# [x, z, ширина, глубина, высота]: крупные пропсы, задние стены навесов,
	# плетни между кластерами и стволы новых яблонь.
	for c in [[47.4, 36.5, 1.7, 1.7, 1.7], [39.4, 31.4, 1.9, 1.2, 1.05], [48.9, 31.6, 1.25, 1.25, 1.5],
			[36.9, 32.0, 1.05, 0.65, 0.9], [57.0, 36.2, 1.25, 1.25, 0.55],
			[43.75, 32.08, 5.06, 0.14, 2.9], [43.35, 22.20, 5.18, 0.14, 2.85],
			[42.40, 32.775, 0.12, 1.15, 0.9], [49.95, 30.85, 0.12, 1.8, 0.9],
			[55.85, 31.25, 0.12, 2.1, 0.9], [40.20, 22.5, 0.12, 1.4, 0.9],
			[46.60, 22.5, 0.12, 1.4, 0.9], [49.55, 22.0, 0.12, 1.0, 0.9],
			[53.15, 23.175, 0.12, 1.55, 0.9], [37.35, 21.2, 0.34, 0.34, 2.0],
			[56.95, 29.65, 0.34, 0.34, 2.0]]:
		var shape := BoxShape3D.new()
		shape.size = Vector3(float(c[2]), float(c[4]), float(c[3]))
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = Vector3(float(c[0]), _ground(float(c[0]), float(c[1])) + float(c[4]) * 0.5, float(c[1]))
		body.add_child(col)
	add_child(body)


# ---------------------------------------------------------------------------
# Деревенская фактура: навесы, плетни, сад (всё в RevivalProps)
# ---------------------------------------------------------------------------

## Столб навеса: от земли с запасом в грунт до отметки base_y + top.
func _shed_post(b: KvassModels.Builder, x: float, z: float, base_y: float, top: float) -> void:
	var foot := _ground(x, z) - 0.2
	var height := base_y + top - foot
	if height <= 0.1:
		return
	b.box("dark", Vector3(x, foot + height * 0.5, z), Vector3(0.14, height, 0.14))


## Односкатный навес тёсом: скат поднимается от z_low (h_low) к z_high (h_high).
func _shed_lean(b: KvassModels.Builder, x0: float, x1: float, z_low: float, z_high: float,
		base_y: float, h_low: float, h_high: float) -> void:
	var run := z_high - z_low
	var rise := h_high - h_low
	var ang := rad_to_deg(atan2(rise, run))
	var slope := sqrt(run * run + rise * rise) + 0.16
	var rot := Vector3(-ang, 0.0, 0.0)
	var mid_x := (x0 + x1) * 0.5
	var mid_z := (z_low + z_high) * 0.5
	var mid_y := base_y + (h_low + h_high) * 0.5
	var planks := maxi(3, int(round((x1 - x0) / 0.5)))
	var pw := (x1 - x0) / float(planks)
	for i in planks:
		var key := "pine" if i % 3 == 0 else ("oak" if i % 3 == 1 else "dark")
		b.box(key, Vector3(x0 + pw * (float(i) + 0.5), mid_y + 0.05, mid_z),
			Vector3(pw - 0.02, 0.055, slope), rot)
	for rx: float in [x0 + 0.2, mid_x, x1 - 0.2]:
		b.box("dark", Vector3(rx, mid_y - 0.03, mid_z), Vector3(0.07, 0.085, slope), rot)
	for ez: float in [z_low, z_high]:
		var ey := base_y + (h_low if ez == z_low else h_high)
		b.box("dark", Vector3(mid_x, ey - 0.04, ez), Vector3(x1 - x0 + 0.04, 0.09, 0.10))


## Двускатная крыша тёсом: конёк вдоль X на zc, карнизы на zc ± half (высоты
## eave/ridge от base_y). vent_x0..vent_x1 — проём дымника в заднем (+Z) скате.
func _shed_gable(b: KvassModels.Builder, x0: float, x1: float, zc: float, half: float,
		base_y: float, eave: float, ridge: float, vent_x0: float = 0.0,
		vent_x1: float = 0.0) -> void:
	var rise := ridge - eave
	var ang := rad_to_deg(atan2(rise, half))
	var slope := sqrt(half * half + rise * rise) + 0.16
	var planks := maxi(3, int(round((x1 - x0) / 0.5)))
	var pw := (x1 - x0) / float(planks)
	var mid_x := (x0 + x1) * 0.5
	for side: float in [-1.0, 1.0]:
		var rot := Vector3(ang * side, 0.0, 0.0)
		var cz := zc + side * half * 0.5
		var cy := base_y + (eave + ridge) * 0.5 + 0.05
		for i in planks:
			var px := x0 + pw * (float(i) + 0.5)
			if side > 0.0 and vent_x1 > vent_x0 and px > vent_x0 and px < vent_x1:
				continue
			var key := "pine" if i % 3 == 0 else ("oak" if i % 3 == 1 else "dark")
			b.box(key, Vector3(px, cy, cz), Vector3(pw - 0.02, 0.055, slope), rot)
		for rx: float in [x0 + 0.35, mid_x, x1 - 0.35]:
			b.box("dark", Vector3(rx, cy - 0.075, cz), Vector3(0.07, 0.085, slope), rot)
		b.box("dark", Vector3(mid_x, base_y + eave - 0.03, zc + side * half),
			Vector3(x1 - x0 + 0.06, 0.09, 0.10))
	if vent_x1 > vent_x0:
		for vx: float in [vent_x0, vent_x1]:
			b.box("dark", Vector3(vx, base_y + (eave + ridge) * 0.5 + 0.02, zc + half * 0.5),
				Vector3(0.07, 0.10, slope), Vector3(ang, 0.0, 0.0))
	b.box("dark", Vector3(mid_x, base_y + ridge + 0.09, zc), Vector3(x1 - x0 + 0.1, 0.10, 0.15))
	# Фронтоны по торцам: три доски-ступеньки в треугольнике над карнизом.
	for ex: float in [x0 + 0.05, x1 - 0.05]:
		for k in 3:
			var dz := (float(k) - 1.0) * half * 0.62
			var foot := base_y + eave - 0.12
			var top := base_y + eave + rise * (1.0 - absf(dz) / half) - 0.02
			if top - foot < 0.08:
				continue
			b.box("oak" if k != 1 else "pine", Vector3(ex, (foot + top) * 0.5, zc + dz),
				Vector3(0.05, top - foot, half * 0.58))


## Дощатая стена навеса: вертикальные доски вразбежку и верхний прогон.
func _plank_wall(b: KvassModels.Builder, x0: float, x1: float, z: float, height: float) -> void:
	var foot := _ground((x0 + x1) * 0.5, z) - 0.2
	var top := _ground((x0 + x1) * 0.5, z) + height
	var n := maxi(1, int(round((x1 - x0) / 0.42)))
	var w := (x1 - x0) / float(n)
	for i in n:
		var uneven := 0.04 if i % 2 == 0 else -0.03
		b.box("pine" if i % 3 == 0 else ("oak" if i % 3 == 1 else "dark"),
			Vector3(x0 + w * (float(i) + 0.5), (foot + top + uneven) * 0.5, z),
			Vector3(w - 0.02, top + uneven - foot, 0.05))
	b.box("dark", Vector3((x0 + x1) * 0.5, top + 0.03, z), Vector3(x1 - x0 + 0.08, 0.09, 0.11))


## Плетень: колья через полметра и прутья в два ряда накрест.
func _wattle_run(b: KvassModels.Builder, from: Vector2, to: Vector2) -> void:
	var dir := to - from
	var length := dir.length()
	if length <= 0.05:
		return
	var yaw := rad_to_deg(atan2(dir.x, dir.y))
	var side := Vector2(dir.y, -dir.x) / length
	var stakes := maxi(1, int(ceil(length / 0.5)))
	for i in stakes + 1:
		var p := from + dir * (float(i) / float(stakes))
		var gy := _ground(p.x, p.y)
		b.cyl("dark", Vector3(p.x, gy + 0.46, p.y), 0.045, 0.032, 0.96, 6)
	for row in 2:
		for s: float in [-1.0, 1.0]:
			var mid := (from + to) * 0.5 + side * 0.035 * s
			var gy := _ground(mid.x, mid.y)
			b.cyl("oak" if row == 0 else "pine",
				Vector3(mid.x, gy + 0.34 + 0.28 * float(row) + 0.035 * s, mid.y),
				0.03, 0.03, length + 0.06, 5, Vector3(90.0, yaw, 0.0))


## Яблоня: ствол, три шатра листвы и яблоки (старый сад и две новые яблони).
func _apple_tree(b: KvassModels.Builder, p: Vector2) -> void:
	var y := _ground(p.x, p.y)
	b.cyl("dark", Vector3(p.x, y + 0.85, p.y), 0.13, 0.10, 1.7, 8)
	b.ball("green", Vector3(p.x, y + 2.45, p.y), Vector3(1.15, 0.95, 1.15), 9, 4)
	b.ball("green", Vector3(p.x - 0.55, y + 2.05, p.y + 0.2), Vector3(0.78, 0.68, 0.78), 8, 4)
	b.ball("green", Vector3(p.x + 0.5, y + 2.1, p.y - 0.15), Vector3(0.74, 0.66, 0.74), 8, 4)
	for k in 6:
		var a: float = float(k) * 1.07 + 0.4
		var rr: float = 0.92 if k % 2 == 0 else 0.60
		b.ball("red" if k % 2 == 0 else "ochre",
			Vector3(p.x + cos(a) * rr, y + 2.2 + 0.28 * sin(a * 2.0), p.y + sin(a) * rr * 0.9),
			Vector3(0.085, 0.085, 0.085), 6, 3)


## Мешок рогожный: приплюснутое тело, стянутая горловина и тёмная обвязка.
func _sack(b: KvassModels.Builder, p: Vector2) -> void:
	var y := _ground(p.x, p.y)
	b.ball("linen", Vector3(p.x, y + 0.25, p.y), Vector3(0.21, 0.26, 0.17), 8, 4)
	b.ball("linen", Vector3(p.x, y + 0.50, p.y), Vector3(0.11, 0.09, 0.09), 6, 3)
	b.cyl("dark", Vector3(p.x, y + 0.44, p.y), 0.085, 0.095, 0.035, 7)


## Клумба-кустик: зелень и три цветка (красный, охристый, льняной).
func _flower_clump(b: KvassModels.Builder, p: Vector2) -> void:
	var y := _ground(p.x, p.y)
	b.ball("green", Vector3(p.x, y + 0.14, p.y), Vector3(0.26, 0.20, 0.26), 8, 3)
	b.ball("red", Vector3(p.x - 0.08, y + 0.26, p.y + 0.04), Vector3(0.08, 0.07, 0.08), 6, 3)
	b.ball("ochre", Vector3(p.x + 0.09, y + 0.25, p.y - 0.05), Vector3(0.08, 0.07, 0.08), 6, 3)
	b.ball("linen", Vector3(p.x, y + 0.27, p.y + 0.12), Vector3(0.07, 0.06, 0.07), 6, 3)


## Пучок травы у дома и по кромкам площади.
func _grass_tuft(b: KvassModels.Builder, p: Vector2) -> void:
	var y := _ground(p.x, p.y)
	b.ball("green", Vector3(p.x, y + 0.09, p.y), Vector3(0.22, 0.16, 0.20), 7, 3)
