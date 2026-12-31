class_name SmokyHoneyMinigame
extends Minigame3DBase
## «Дымок и соты» (пасека, 3D-процесс, `Minigame3DBase`).
##
## Игрок стоит у медогонки от первого лица, прицел в центре, руки не рисуем:
## над баком доска-шкала «гул пчёл» (стрелка синусом ходит по шкале: зелёная
## зона по центру, жёлтая — терпимо, красная — мимо), справа на подставке
## дымарь, слева на подставке рамка с сотами и пчёлы. Пробел / ЛКМ / Q по дымарю или
## сотам — дымок; в зелёной зоне (|гул − 0.5| ≤ 0.10) ступень засчитывается
## легко, в жёлтой (≤ 0.25) — с штрафом 0.03, дальше — промах 0.05 без ступени.
## Нужно 4 ступени, скорость стрелки растёт на 0.3 рад/с за ступень.
##
## Правила 1:1 со старой 2D-версией. Результат: {value: "ok", quality}, где
## quality = 1 − штраф, пол 0.5, округление до сотых. auto_result — 0.8.
## Таймер 45 с (TIME_LIMIT): истёк у станка — продукт качества 0 (value "ok",
## качество 0), станок цел; истёк вдали (≥4 м) или точность < 20% вдали —
## взрыв и поломка станка (медогонка чинится 1 доска + 1 ткань).

const LEVELS := 4
const GOOD_RANGE := 0.10  # |гул − центр| ≤ 0.10 — ровный гул
const OK_RANGE := 0.25  # ≤ 0.25 — терпимо, засчитывается с небольшим штрафом
const OK_PENALTY := 0.03
const MISS_PENALTY := 0.05
const MIN_QUALITY := 0.5
const BASE_SPEED := 1.6
const SPEED_STEP := 0.3
const TIME_LIMIT := 45.0
const FLASH_TIME := 2.0
const HINT := "Пробел/ЛКМ по дымарю или сотам — дымок в зелёной зоне гула · Esc у станка — отмена"
const BEE_COUNT := 5
const SMOKE_PUFFS := 5
const SMOKE_MAX := 30

## Локальные координаты станка (медогонка смотрит в +Z модели, к игроку).
const TABLE_Y := 0.405
const GAUGE_Y := 1.86
const GAUGE_Z := 0.06
const GAUGE_HALF := 0.45
const GAUGE_W := 0.90
const BAR_H := 0.046
const SMOKER_POS := Vector3(0.64, 1.055, 0.30)
const SMOKER_SCALE := 1.15
const SMOKER_NOZZLE := Vector3(0.564, 1.37, 0.30)
const SMOKER_TARGET := Vector3(0.64, 1.23, 0.30)
const SMOKER_RADIUS := 0.27
const COMB_POS := Vector3(-0.50, 1.06, 0.42)
const HONEYCOMB_TARGET := Vector3(-0.50, 1.06, 0.44)
const HONEYCOMB_RADIUS := 0.26
const PIN_LOCAL := Vector3(0.0, 2.3, 0.12)

const COL_GOOD := Color(0.42, 0.72, 0.32)
const COL_WARN := Color(0.90, 0.62, 0.20)
const COL_HOT := Color(0.80, 0.24, 0.16)
const COL_IDLE := Color(0.95, 0.82, 0.45)

var _level := 0
var _penalty := 0.0
var _phase := 0.0
var _time := 0.0
var _finished := false
var _flash_text := ""
var _flash_time := 0.0
var _comb_kick := 0.0
var _rng := RandomNumberGenerator.new()

## Визуал: шкала-гул со стрелкой и ступенями, соты на подставке, пчёлы, дым.
var _gauge_arrow: Node3D = null
var _arrow_mat: StandardMaterial3D = null
var _steps: Array[MeshInstance3D] = []
var _step_off_mat: StandardMaterial3D = null
var _step_on_mat: StandardMaterial3D = null
var _comb_frame: Node3D = null
var _bees: Array[Node3D] = []
var _smoke_mat: StandardMaterial3D = null
var _puffs: Array[Dictionary] = []


func auto_result() -> Dictionary:
	return {"value": "ok", "quality": 0.8}


func _open() -> void:
	# Лимит процесса — 45 с, если станция не передала свой (у бочки Shift+E контекст без лимита).
	if not context.has("time_limit"):
		context["time_limit"] = TIME_LIMIT
	super._open()


# ---------------------------------------------------------------------------
# Сборка 3D-сцены у медогонки (процедурно из материалов KvassModels)
# ---------------------------------------------------------------------------

func _build_scene() -> void:
	_level = 0
	_penalty = 0.0
	_phase = 0.0
	_time = 0.0
	_finished = false
	_flash_text = ""
	_flash_time = 0.0
	_comb_kick = 0.0
	_puffs.clear()
	_bees.clear()
	_steps.clear()
	_gauge_arrow = null
	_arrow_mat = null
	_step_off_mat = null
	_step_on_mat = null
	_comb_frame = null
	_smoke_mat = null
	_rng.randomize()
	if _world_root == null:
		return
	_make_materials()
	_build_gauge()
	_build_smoker()
	_build_honeycomb()
	_build_bees()
	_set_target("smoker", SMOKER_TARGET, SMOKER_RADIUS)
	_set_target("honeycomb", HONEYCOMB_TARGET, HONEYCOMB_RADIUS)
	_update_steps()


func _teardown_scene() -> void:
	_steps.clear()
	_bees.clear()
	_puffs.clear()
	_gauge_arrow = null
	_arrow_mat = null
	_step_off_mat = null
	_step_on_mat = null
	_comb_frame = null
	_smoke_mat = null


func _unshaded(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	return mat


func _make_materials() -> void:
	_arrow_mat = _unshaded(COL_IDLE)
	_step_off_mat = _unshaded(Color(0.45, 0.36, 0.22, 0.55))
	_step_on_mat = _unshaded(Color(0.95, 0.64, 0.18, 0.95))
	_smoke_mat = _unshaded(Color(0.82, 0.82, 0.80, 0.55))


func _zone_rect(half_range: float) -> Rect2:
	return Rect2(-half_range * GAUGE_W, GAUGE_Y, half_range * 2.0 * GAUGE_W, BAR_H)


func _add_bar(rect: Rect2, z: float, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(rect.size.x, rect.size.y, 0.010)
	mesh.material = _unshaded(color)
	node.mesh = mesh
	node.position = Vector3(rect.position.x + rect.size.x * 0.5, rect.position.y, z)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_root.add_child(node)
	return node


func _build_gauge() -> void:
	# Доска-шкала над баком: стойки от стола, подложка, три зоны гула и стрелка.
	var b := KvassModels.Builder.new()
	for sx: float in [-0.40, 0.40]:
		b.box("dark", Vector3(sx, 1.12, GAUGE_Z), Vector3(0.05, 1.43, 0.05))
		b.box("dark", Vector3(sx, TABLE_Y + 0.02, GAUGE_Z + 0.05), Vector3(0.10, 0.04, 0.16))
	b.box("oak", Vector3(0.0, GAUGE_Y, GAUGE_Z), Vector3(0.96, 0.28, 0.035))
	b.box("linen", Vector3(0.0, GAUGE_Y, GAUGE_Z + 0.022), Vector3(0.88, 0.22, 0.012))
	_world_root.add_child(KvassModels._finish(b, "SmokyGaugeBoard"))
	_add_bar(Rect2(-GAUGE_HALF, GAUGE_Y, GAUGE_W, BAR_H), GAUGE_Z + 0.034, Color(0.24, 0.16, 0.08))
	_add_bar(_zone_rect(OK_RANGE), GAUGE_Z + 0.040, Color(0.86, 0.78, 0.35))
	_add_bar(_zone_rect(GOOD_RANGE), GAUGE_Z + 0.046, COL_GOOD)
	_add_bar(Rect2(-0.006, GAUGE_Y - 0.038, 0.012, 0.076), GAUGE_Z + 0.050, Color(0.96, 0.93, 0.84))
	# Стрелка гула: яркая планка с ползунком сверху, цвет — по зоне гула.
	_gauge_arrow = Node3D.new()
	_gauge_arrow.name = "SmokyGaugeArrow"
	_world_root.add_child(_gauge_arrow)
	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.030, 0.170, 0.014)
	body_mesh.material = _arrow_mat
	body.mesh = body_mesh
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gauge_arrow.add_child(body)
	var knob := MeshInstance3D.new()
	var knob_mesh := BoxMesh.new()
	knob_mesh.size = Vector3(0.064, 0.050, 0.020)
	knob_mesh.material = _arrow_mat
	knob.mesh = knob_mesh
	knob.position = Vector3(0.0, 0.098, 0.0)
	knob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gauge_arrow.add_child(knob)
	_gauge_arrow.position = Vector3(0.0, GAUGE_Y, GAUGE_Z + 0.062)
	# Четыре ступени под шкалой: закрашены — пройденные.
	for k in LEVELS:
		var step := MeshInstance3D.new()
		step.name = "SmokyStep%d" % k
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.075, 0.042, 0.012)
		mesh.material = _step_off_mat
		step.mesh = mesh
		step.position = Vector3(-0.15 + 0.10 * float(k), GAUGE_Y - 0.092, GAUGE_Z + 0.030)
		step.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_world_root.add_child(step)
		_steps.append(step)


func _build_smoker() -> void:
	# Подставка-пюпитр справа от станка: пята, стойка и полка на уровне глаз.
	var ped := KvassModels.Builder.new()
	ped.box("dark", Vector3(0.64, 0.03, 0.30), Vector3(0.26, 0.06, 0.24))
	ped.box("oak", Vector3(0.64, 0.53, 0.30), Vector3(0.075, 1.0, 0.075))
	ped.box("oak", Vector3(0.64, 1.03, 0.30), Vector3(0.27, 0.05, 0.25))
	_world_root.add_child(KvassModels._finish(ped, "SmokySmokerPedestal"))
	# Жестяной дымарь на полке: тулово с обручами, носик к сотам, ручка и угли.
	var root := Node3D.new()
	root.name = "SmokySmoker"
	root.position = SMOKER_POS
	root.scale = Vector3.ONE * SMOKER_SCALE
	_world_root.add_child(root)
	var b := KvassModels.Builder.new()
	b.lathe("copper", Vector3.ZERO, [Vector2(0.070, 0.0), Vector2(0.082, 0.02),
		Vector2(0.082, 0.18), Vector2(0.070, 0.205)], 10, Vector3.ZERO, true, false)
	b.cyl("iron", Vector3(0.0, 0.03, 0.0), 0.086, 0.086, 0.022, 10)
	b.cyl("iron", Vector3(0.0, 0.165, 0.0), 0.086, 0.086, 0.022, 10)
	b.cyl("brass", Vector3(-0.035, 0.235, 0.0), 0.036, 0.016, 0.10, 8, Vector3(0.0, 0.0, 38.0))
	b.box("dark", Vector3(0.105, 0.11, 0.0), Vector3(0.03, 0.10, 0.03))
	b.box("dark", Vector3(0.085, 0.165, 0.0), Vector3(0.05, 0.028, 0.03))
	b.box("dark", Vector3(0.085, 0.055, 0.0), Vector3(0.05, 0.028, 0.03))
	b.box("soot", Vector3(0.0, 0.10, 0.082), Vector3(0.05, 0.07, 0.014))
	b.box("ember", Vector3(0.0, 0.10, 0.088), Vector3(0.03, 0.045, 0.012))
	root.add_child(KvassModels._finish(b, "SmokySmokerMesh"))


func _build_honeycomb() -> void:
	# Подставка слева от станка: ножка с пятой и наклонная рамка с сотами.
	var stand := KvassModels.Builder.new()
	stand.box("dark", Vector3(-0.50, 0.03, 0.42), Vector3(0.26, 0.06, 0.22))
	stand.box("oak", Vector3(-0.50, 0.52, 0.40), Vector3(0.055, 1.04, 0.055))
	stand.box("oak", Vector3(-0.50, 0.98, 0.415), Vector3(0.40, 0.05, 0.06))
	_world_root.add_child(KvassModels._finish(stand, "SmokyCombStand"))
	_comb_frame = Node3D.new()
	_comb_frame.name = "SmokyCombFrame"
	_comb_frame.position = COMB_POS
	_comb_frame.rotation_degrees = Vector3(-10.0, 0.0, 0.0)
	_world_root.add_child(_comb_frame)
	var fb := KvassModels.Builder.new()
	for sx: float in [-0.16, 0.16]:
		fb.box("oak", Vector3(sx, 0.0, 0.0), Vector3(0.04, 0.40, 0.035))
	for sy: float in [-0.19, 0.19]:
		fb.box("oak", Vector3(0.0, sy, 0.0), Vector3(0.36, 0.045, 0.035))
	fb.box("ochre", Vector3(0.0, 0.0, 0.0), Vector3(0.28, 0.34, 0.016))
	for row in 4:
		for col in 3:
			var cell := Vector3(-0.086 + 0.086 * float(col), -0.12 + 0.08 * float(row), 0.0)
			fb.box("bread", cell + Vector3(0.0, 0.0, 0.010), Vector3(0.062, 0.058, 0.008))
			fb.box("ochre", cell + Vector3(0.0, 0.0, 0.016), Vector3(0.036, 0.032, 0.006))
	_comb_frame.add_child(KvassModels._finish(fb, "SmokyCombMesh"))


func _build_bees() -> void:
	# Полосатые пчёлы: тело, тёмные полоски и прозрачные крылья.
	for i in BEE_COUNT:
		var node := Node3D.new()
		node.name = "SmokyBee%d" % i
		_world_root.add_child(node)
		var b := KvassModels.Builder.new()
		b.ball("ochre", Vector3.ZERO, Vector3(0.030, 0.024, 0.040), 6, 3)
		b.ball("dark", Vector3(0.0, 0.0, 0.006), Vector3(0.032, 0.026, 0.012), 6, 3)
		b.ball("dark", Vector3(0.0, 0.0, -0.016), Vector3(0.028, 0.022, 0.010), 6, 3)
		b.ball("glass", Vector3(-0.022, 0.018, 0.0), Vector3(0.022, 0.004, 0.028), 5, 2)
		b.ball("glass", Vector3(0.022, 0.018, 0.0), Vector3(0.022, 0.004, 0.028), 5, 2)
		node.add_child(KvassModels._finish(b, "SmokyBeeMesh"))
		node.position = COMB_POS + Vector3(0.0, 0.02, 0.07)
		_bees.append(node)


func _update_steps() -> void:
	for k in _steps.size():
		var mesh := _steps[k].mesh as BoxMesh
		if mesh != null:
			mesh.material = _step_on_mat if k < _level else _step_off_mat


# ---------------------------------------------------------------------------
# Ввод: Пробел — дымок всегда, ЛКМ/Q — по дымарю или сотам (цели базы)
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	super._unhandled_input(event)
	if not is_open() or _done or _finished:
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
		if code == KEY_SPACE:
			_puff()
			get_viewport().set_input_as_handled()


func _on_primary_pressed() -> void:
	if _finished or not is_open():
		return
	if aimed_id == "smoker" or aimed_id == "honeycomb":
		_puff()


# ---------------------------------------------------------------------------
# Логика процесса (правила 1:1 со старой 2D-версией)
# ---------------------------------------------------------------------------

## Уровень гула 0..1: 0.5 — центр, ровный гул.
func _hum() -> float:
	return 0.5 + 0.5 * sin(_phase)


## Текущая точность без пола 0.5: ниже 0.2 вдали — станок рвёт процесс взрывом.
func _raw_quality() -> float:
	return clampf(1.0 - _penalty, 0.0, 1.0)


## Итоговое качество партии: 1 − штраф, пол 0.5, округление до сотых.
func _final_quality() -> float:
	return snappedf(clampf(1.0 - _penalty, MIN_QUALITY, 1.0), 0.01)


func _tick(delta: float) -> void:
	_time += delta
	_phase += delta * (BASE_SPEED + SPEED_STEP * float(_level))
	_animate(delta)
	if _finished:
		return
	# Вдали от станка плохая точность (<20%) рвёт процесс взрывом; у станка — нет.
	if not is_player_near() and _raw_quality() < MIN_SAFE_QUALITY:
		explode("quality")


func _puff() -> void:
	if _finished or not is_open():
		return
	var offset := absf(_hum() - 0.5)
	if offset <= GOOD_RANGE:
		_spawn_smoke(2)
		_advance("Ровный гул: рамка пошла легко.")
	elif offset <= OK_RANGE:
		_penalty += OK_PENALTY
		_spawn_smoke(1)
		_advance("Почти ровно: рамку тянем, чуть шумно.")
	else:
		_penalty += MISS_PENALTY
		_spawn_smoke(0)
		_comb_kick = -0.7
		_set_flash("Поспешил: пчёлы зашумели, рамка подалась назад. Подожди ровного гула.")


func _advance(note: String) -> void:
	_level += 1
	_comb_kick = 1.0
	_update_steps()
	if _level >= LEVELS:
		_complete()
		return
	_set_flash("%s · ступень %d из %d" % [note, _level + 1, LEVELS])


func _complete() -> void:
	if _finished:
		return
	_finished = true
	finish_game({"value": "ok", "quality": _final_quality()})


func _timeout_result() -> Dictionary:
	return {"value": "ok", "quality": 0.0}


func _explosion_origin_local() -> Vector3:
	return Vector3(0.0, 0.85, 0.20)


func _set_flash(text: String) -> void:
	_flash_text = text
	_flash_time = FLASH_TIME


# ---------------------------------------------------------------------------
# Анимация мира: стрелка гула, соты, пчёлы, дым
# ---------------------------------------------------------------------------

func _animate(delta: float) -> void:
	_flash_time = maxf(_flash_time - delta, 0.0)
	_comb_kick = move_toward(_comb_kick, 0.0, delta * 2.4)
	_update_puffs(delta)
	var hum := _hum()
	var offset := absf(hum - 0.5)
	# Стрелка гула: синус по шкале, цвет — по зоне (зелёная/жёлтая/красная).
	if _gauge_arrow != null:
		_gauge_arrow.position = Vector3((hum - 0.5) * GAUGE_W, GAUGE_Y, GAUGE_Z + 0.062)
	if _arrow_mat != null:
		var col := COL_HOT
		if offset <= GOOD_RANGE:
			col = COL_GOOD
		elif offset <= OK_RANGE:
			col = COL_WARN
		_arrow_mat.albedo_color = col
	# Соты на подставке: покачиваются от дымка (успех — вперёд, промах — назад).
	if _comb_frame != null:
		_comb_frame.rotation_degrees = Vector3(-10.0, 14.0 * _comb_kick * sin(_time * 16.0), 0.0)
	# Пчёлы: спокойно кружат у сот, когда гул ровный, и мечутся у краёв шкалы.
	var agitation := clampf(offset / 0.5, 0.0, 1.0)
	for i in _bees.size():
		var bee := _bees[i]
		var speed := 0.9 + 4.2 * agitation
		var angle := _time * speed * (1.0 if i % 2 == 0 else -1.0) + TAU * float(i) / float(_bees.size())
		var radius := 0.20 + 0.05 * float(i % 3) + 0.035 * sin(_time * 3.0 + float(i))
		var jitter := Vector3(
			sin(_time * (17.0 + float(i)) + float(i) * 1.7),
			sin(_time * (23.0 + float(i)) + float(i) * 2.3),
			sin(_time * (19.0 + float(i)) + float(i) * 3.1)) * (0.008 + 0.075 * agitation)
		bee.position = COMB_POS + Vector3(cos(angle) * radius,
			0.02 + 0.10 * sin(_time * 2.2 + float(i) * 1.3), sin(angle) * radius * 0.55 + 0.07) + jitter
		bee.rotation.y = -angle


func _update_puffs(delta: float) -> void:
	for i in range(_puffs.size() - 1, -1, -1):
		var entry: Dictionary = _puffs[i]
		var node := entry.get("node") as MeshInstance3D
		entry["t"] = float(entry["t"]) + delta
		var f := float(entry["t"]) / float(entry["ttl"])
		if f >= 1.0 or node == null or not is_instance_valid(node):
			if node != null and is_instance_valid(node):
				node.queue_free()
			_puffs.remove_at(i)
			continue
		node.position += (entry["vel"] as Vector3) * delta
		var s := lerpf(float(entry["s0"]), float(entry["s1"]), f) * sin(clampf(f, 0.0, 1.0) * PI)
		node.scale = Vector3.ONE * maxf(s, 0.01)


func _spawn_smoke(zone: int) -> void:
	if _world_root == null or _smoke_mat == null or _puffs.size() >= SMOKE_MAX:
		return
	for i in SMOKE_PUFFS:
		var node := MeshInstance3D.new()
		node.name = "SmokyPuff"
		var sphere := SphereMesh.new()
		sphere.radius = 0.055
		sphere.height = 0.11
		sphere.radial_segments = 7
		sphere.rings = 4
		sphere.material = _smoke_mat
		node.mesh = sphere
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var from := SMOKER_NOZZLE + Vector3(_rng.randf_range(-0.02, 0.02),
			_rng.randf_range(-0.01, 0.02), _rng.randf_range(-0.02, 0.02))
		node.position = from
		_world_root.add_child(node)
		var target := COMB_POS + Vector3(_rng.randf_range(-0.12, 0.12), _rng.randf_range(-0.14, 0.14), 0.05)
		var vel := (target - from).normalized() * (0.95 + 0.20 * float(zone))
		vel += Vector3(_rng.randf_range(-0.10, 0.10), 0.18, _rng.randf_range(-0.06, 0.06))
		if zone == 0:
			# Мимо: дым уходит в сторону, к сотам не доходит.
			vel = Vector3(-0.45 + _rng.randf_range(-0.15, 0.15), 0.34, _rng.randf_range(-0.08, 0.08))
		_puffs.append({
			"node": node, "vel": vel, "t": 0.0, "ttl": 0.70 + 0.10 * float(i % 3),
			"s0": 0.55, "s1": 1.9 + 0.35 * float(zone),
		})


# ---------------------------------------------------------------------------
# Подсказки, HUD, бирка, live-отладка
# ---------------------------------------------------------------------------

func prompt_text() -> String:
	if aimed_id == "smoker":
		return "[ЛКМ/Q/Пробел] Дымить дымарём — жми, когда стрелка гула в зелёной зоне"
	if aimed_id == "honeycomb":
		return "[ЛКМ/Q/Пробел] Дымить под соты — жми, когда стрелка гула в зелёной зоне"
	return "Следи за стрелкой гула: в зелёной зоне по центру — дыми [Пробел] · [Esc] у станка — отмена"


func _status_text() -> String:
	if _flash_time > 0.0 and not _flash_text.is_empty():
		return _flash_text
	return "Гул пчёл: зелёный — ровно, жёлтый — терпимо · ступень %d из %d · %d с" % [
		mini(_level + 1, LEVELS), LEVELS, maxi(int(ceil(time_left)), 0)]


func _fill_hud(state: Dictionary) -> void:
	var hum := _hum()
	var offset := absf(hum - 0.5)
	var hum_col := COL_HOT
	if offset <= GOOD_RANGE:
		hum_col = COL_GOOD
	elif offset <= OK_RANGE:
		hum_col = COL_WARN
	var q := _raw_quality()
	state["title"] = "Дымок и соты"
	state["status"] = _status_text()
	state["hint"] = HINT
	state["bars"] = [
		{"label": "ГУЛ", "text": "%d%%" % int(round(hum * 100.0)), "value": hum,
			"color": hum_col, "lo": 0.5 - GOOD_RANGE, "hi": 0.5 + GOOD_RANGE},
		{"label": "СТУПЕНИ", "text": "%d из %d" % [_level, LEVELS],
			"value": float(_level) / float(LEVELS), "color": COL_IDLE},
		{"label": "КАЧЕСТВО", "text": "%d%%" % int(round(q * 100.0)), "value": q,
			"color": COL_GOOD if q >= MIN_SAFE_QUALITY else COL_HOT},
	]


func pin_state() -> Dictionary:
	var anchor := Vector3.ZERO
	if station != null and is_instance_valid(station):
		anchor = station.to_global(PIN_LOCAL)
	var col := COL_IDLE
	var offset := absf(_hum() - 0.5)
	if offset <= GOOD_RANGE:
		col = COL_GOOD
	elif offset > OK_RANGE:
		col = COL_HOT
	return {
		"text": "Дымок и соты · %d с" % int(ceil(time_left)),
		"text2": "Гул %d%% · ступени %d из %d · качество %d%%" % [
			int(round(_hum() * 100.0)), _level, LEVELS, int(round(_raw_quality() * 100.0))],
		"anchor": anchor,
		"color": col,
		"visible": true,
	}


func _debug_extra() -> Dictionary:
	return {
		"hum": snappedf(_hum(), 0.001),
		"level": _level,
		"levels": LEVELS,
		"penalty": snappedf(_penalty, 0.001),
		"quality": snappedf(_raw_quality(), 0.001),
		"final_quality": _final_quality(),
		"puffs": _puffs.size(),
		"flash": _flash_text,
	}
