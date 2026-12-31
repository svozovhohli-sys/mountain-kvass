class_name FermentingMinigame
extends Minigame3DBase
## Контроль брожения у дубовой бочки (3D-процесс, `Minigame3DBase`).
##
## Игрок стоит у бочки от первого лица, прицел в центре, руки не рисуем:
## перед ним процедурная бочка с открытым верхом, шапкой пены, пузырями и
## краном-клапаном, слева — столбик-манометр со стрелкой давления. Пробел /
## ЛКМ/Q (или ЛКМ по пене) — сбить пену; G / ЛКМ/Q по клапану — стравить газ.
##
## Правила 1:1 со старой 2D-версией: брожение 0..100% (6.67%/с, 15 с), пена
## растёт волнами и всплесками каждые 3.5–6 с, давление растёт 14%/с. Сброс
## газа в зелёной зоне 48–68% даёт буст ×1.8 на 2.5 с и +0.08 качества; мимо
## зоны — пена +6% и −0.06 качества; удар по пене <18% — −0.04 качества.
## Результат: {value: "optimal"|"over"|"under", quality, progress}; "over" —
## перекис (станция отдаст уксус), "under" — недоброд.
## Таймер 15 с: истёк у бочки — продукт качества 0 (value "under", бочка цела);
## истёк вдали (≥4 м) или качество <20% вдали — взрыв и поломка бочки до
## ремонта (1 доска + 1 верёвка), сырьё сгорает, результата нет.

const GAME_TIME := 15.0
const TIME_LIMIT := GAME_TIME
const PROGRESS_BASE := 100.0 / GAME_TIME
## Ускорение брожения от удачного сброса газа (множитель скорости на время).
const PROGRESS_BOOST := 1.8
const BOOST_TIME := 2.5

## Пена: базовый рост, рост с брожением, волны (амплитуда и период).
const FOAM_BASE := 6.5
const FOAM_RAMP := 0.05
const WAVE_AMP := 3.5
const WAVE_PERIOD := 2.8
const SKIM_AMOUNT := 22.0
## Пена меньше этого порога при ударе — промах (пустая трата).
const SKIM_MIN := 18.0
const WARN_AT := 80.0
const FOAM_MAX := 100.0
## Вспенивание: короткий всплеск пены, сигнализируется заранее вспышкой.
const SURGE_EVERY_MIN := 3.5
const SURGE_EVERY_MAX := 6.0
const SURGE_WARN := 1.0
const SURGE_AMOUNT := 14.0

## Давление: растёт само, сбрасывается газом. Зелёная зона — сброс удачный.
const PRESSURE_RATE := 14.0
const PRESSURE_VENT := 34.0
const PRESSURE_GREEN := Vector2(48.0, 68.0)
const PRESSURE_MAX := 100.0
## Сброс вне зоны — пена подскакивает и чуть падает качество.
const VENT_MISS_FOAM := 6.0
## Качество стартует с базы; удачный сброс добавляет бонус, промахи снимают.
const QUALITY_BASE := 0.6
const VENT_HIT_QUALITY := 0.08
const VENT_MISS_QUALITY := 0.06
const SKIM_MISS_QUALITY := 0.04

## Длительность анимаций сброса пены и стравливания газа (с).
const SKIM_ANIM_TIME := 0.30
const VENT_ANIM_TIME := 0.35
const STATUS_FLASH_TIME := 1.2

## Локальные координаты станка (бочка смотрит в +Z модели, к игроку).
const BARREL_Z := 0.72
const WORT_LOW_Y := 0.68
const WORT_HIGH_Y := 0.86
const FOAM_LOCAL := Vector3(0.0, 0.96, BARREL_Z)
const FOAM_RADIUS := 0.27
const TAP_Y := 0.88
const VALVE_LOCAL := Vector3(0.0, TAP_Y, BARREL_Z + 0.45)
const VALVE_RADIUS := 0.22
const SPOUT_LOCAL := Vector3(0.0, TAP_Y - 0.02, BARREL_Z + 0.45)
const GAUGE_X := -0.64
const GAUGE_Y_LO := 0.92
const GAUGE_Y_HI := 1.62
const BUBBLES := 6
const FOAM_PUFFS := 7
const PIN_LOCAL := Vector3(0.0, 1.85, 0.55)
const BUBBLE_SPOTS := [
	Vector2(0.10, 0.5), Vector2(0.22, 1.8), Vector2(0.08, 3.1),
	Vector2(0.24, 4.2), Vector2(0.14, 5.3), Vector2(0.20, 2.6),
]

const COL_WORT_LIGHT := Color(0.80, 0.52, 0.22)
const COL_WORT_DARK := Color(0.52, 0.28, 0.12)
const COL_FOAM := Color(0.98, 0.93, 0.80)
const COL_WARN := Color(0.80, 0.22, 0.18)
const COL_GOOD := Color(0.42, 0.72, 0.32)
const COL_HOT := Color(0.78, 0.22, 0.12)
const COL_IDLE := Color(0.86, 0.70, 0.38)

var _progress := 0.0
var _foam := 0.0
var _pressure := 0.0
var _boost_left := 0.0
var _surge_timer := 0.0
var _surge_pending := false
var _surge_flash := 0.0
var _quality := 1.0
var _finished := false
var _time := 0.0
var _wave_phase := 0.0
var _skim_anim := 0.0
var _vent_anim := 0.0
var _flash_text := ""
var _flash_time := 0.0
var _rng := RandomNumberGenerator.new()

## Визуал: сусло, пена-шапка, пузыри, кран с рукоятью, стрелка давления, облачка.
var _wort_node: MeshInstance3D = null
var _wort_mat: StandardMaterial3D = null
var _foam_node: Node3D = null
var _foam_mat: StandardMaterial3D = null
var _bubbles: Array[MeshInstance3D] = []
var _valve_handle: Node3D = null
var _pressure_arrow: Node3D = null
var _arrow_mat: StandardMaterial3D = null
var _gas_mat: StandardMaterial3D = null
var _puffs: Array[Dictionary] = []


func auto_result() -> Dictionary:
	return {"value": "optimal", "quality": 0.7}


func _open() -> void:
	# Таймер брожения — 15 с, если станция не передала свой.
	if not context.has("time_limit"):
		context["time_limit"] = TIME_LIMIT
	super._open()


# ---------------------------------------------------------------------------
# Сборка 3D-сцены у бочки (процедурно из материалов KvassModels)
# ---------------------------------------------------------------------------

func _build_scene() -> void:
	_progress = 0.0
	_foam = 0.0
	_pressure = 0.0
	_boost_left = 0.0
	_surge_pending = false
	_surge_flash = 0.0
	_quality = QUALITY_BASE
	_finished = false
	_time = 0.0
	_wave_phase = 0.0
	_skim_anim = 0.0
	_vent_anim = 0.0
	_flash_text = ""
	_flash_time = 0.0
	_puffs.clear()
	_bubbles.clear()
	_wort_node = null
	_wort_mat = null
	_foam_node = null
	_foam_mat = null
	_valve_handle = null
	_pressure_arrow = null
	_arrow_mat = null
	_gas_mat = null
	_rng.randomize()
	_surge_timer = _rng.randf_range(SURGE_EVERY_MIN, SURGE_EVERY_MAX)
	if _world_root == null:
		return
	_make_materials()
	_build_barrel()
	_build_wort()
	_build_foam()
	_build_valve()
	_build_gauge()
	_build_bubbles()
	_set_target("foam", FOAM_LOCAL, FOAM_RADIUS)
	_set_target("valve", VALVE_LOCAL, VALVE_RADIUS)


func _teardown_scene() -> void:
	_wort_node = null
	_wort_mat = null
	_foam_node = null
	_foam_mat = null
	_bubbles.clear()
	_valve_handle = null
	_pressure_arrow = null
	_arrow_mat = null
	_gas_mat = null
	_puffs.clear()


func _make_materials() -> void:
	_wort_mat = StandardMaterial3D.new()
	_wort_mat.roughness = 0.24
	_wort_mat.albedo_color = COL_WORT_LIGHT
	_foam_mat = StandardMaterial3D.new()
	_foam_mat.roughness = 0.95
	_foam_mat.albedo_color = COL_FOAM
	_gas_mat = StandardMaterial3D.new()
	_gas_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_gas_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_gas_mat.albedo_color = Color(0.94, 0.92, 0.86, 0.78)
	_arrow_mat = StandardMaterial3D.new()
	_arrow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arrow_mat.albedo_color = COL_IDLE


func _gauge_y(pressure: float) -> float:
	return lerpf(GAUGE_Y_LO, GAUGE_Y_HI, clampf(pressure / PRESSURE_MAX, 0.0, 1.0))


func _build_barrel() -> void:
	var at := Vector3(0.0, 0.0, BARREL_Z)
	var b := KvassModels.Builder.new()
	# Открытая кверху бочка: наружные клёпки, верхний венец и тёмная внутренняя стенка.
	b.lathe("oak", at, [Vector2(0.29, 0.0), Vector2(0.335, 0.18), Vector2(0.365, 0.46),
		Vector2(0.35, 0.72), Vector2(0.325, 0.90), Vector2(0.345, 0.945), Vector2(0.295, 0.945)],
		14, Vector3.ZERO, true, false)
	b.lathe("dark", at, [Vector2(0.295, 0.945), Vector2(0.30, 0.86), Vector2(0.30, 0.64)],
		14, Vector3.ZERO, false, false)
	# Три железных обруча.
	for hoop: Vector3 in [Vector3(0.18, 0.337, 0.034), Vector3(0.46, 0.365, 0.036),
			Vector3(0.78, 0.339, 0.032)]:
		var y := hoop.x
		var r := hoop.y + 0.006
		var h := hoop.z
		b.lathe("iron", at, [Vector2(r, y - h), Vector2(r + 0.008, y - h + 0.008),
			Vector2(r + 0.008, y + h - 0.008), Vector2(r, y + h)], 14, Vector3.ZERO, false, false)
	# Продольные стыки клёпок: тонкие тёмные рёбра по бокам.
	for i in 7:
		var a := TAU * float(i) / 7.0
		b.box("dark", at + Vector3(sin(a) * 0.360, 0.46, cos(a) * 0.360),
			Vector3(0.014, 0.56, 0.014))
	_world_root.add_child(KvassModels._finish(b, "FermentBarrel"))


func _build_wort() -> void:
	_wort_node = MeshInstance3D.new()
	_wort_node.name = "FermentWort"
	var disc := CylinderMesh.new()
	disc.top_radius = 0.295
	disc.bottom_radius = 0.295
	disc.height = 0.012
	disc.radial_segments = 16
	disc.rings = 1
	disc.material = _wort_mat
	_wort_node.mesh = disc
	_wort_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_root.add_child(_wort_node)
	_wort_node.position = Vector3(0.0, WORT_LOW_Y, BARREL_Z)


func _build_foam() -> void:
	_foam_node = Node3D.new()
	_foam_node.name = "FermentFoam"
	_world_root.add_child(_foam_node)
	var disc := MeshInstance3D.new()
	disc.name = "FoamCap"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.30
	cyl.bottom_radius = 0.30
	cyl.height = 0.035
	cyl.radial_segments = 16
	cyl.rings = 1
	cyl.material = _foam_mat
	disc.mesh = cyl
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_foam_node.add_child(disc)
	# Шапка пены: кучка шаров по кругу и в центре.
	for i in FOAM_PUFFS + 1:
		var puff := MeshInstance3D.new()
		puff.name = "FoamPuff%d" % i
		var sphere := SphereMesh.new()
		sphere.radius = 0.085
		sphere.height = 0.17
		sphere.radial_segments = 7
		sphere.rings = 4
		sphere.material = _foam_mat
		puff.mesh = sphere
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var angle := TAU * float(i % FOAM_PUFFS) / float(FOAM_PUFFS)
		var rad := 0.0 if i == FOAM_PUFFS else (0.19 if i % 2 == 0 else 0.11)
		puff.position = Vector3(sin(angle) * rad, 0.025 + 0.012 * float(i % 2), cos(angle) * rad)
		puff.scale = Vector3(1.0, 0.55, 1.0)
		_foam_node.add_child(puff)


func _build_valve() -> void:
	var root := Node3D.new()
	root.name = "FermentTap"
	root.position = Vector3(0.0, 0.0, BARREL_Z)
	_world_root.add_child(root)
	var b := KvassModels.Builder.new()
	# Патрубок от стенки бочки вверху, кран-спуск вниз и ось рукояти.
	b.cyl("brass", Vector3(0.0, TAP_Y, 0.38), 0.032, 0.032, 0.18, 8, Vector3(90.0, 0.0, 0.0))
	b.cyl("brass", Vector3(0.0, TAP_Y, 0.47), 0.05, 0.05, 0.045, 8, Vector3(90.0, 0.0, 0.0))
	b.cyl("brass", Vector3(0.0, TAP_Y - 0.06, 0.47), 0.024, 0.024, 0.11, 8)
	b.cyl("iron", Vector3(0.0, TAP_Y + 0.075, 0.47), 0.014, 0.014, 0.10, 6)
	root.add_child(KvassModels._finish(b, "FermentTapMesh"))
	_valve_handle = Node3D.new()
	_valve_handle.name = "TapHandle"
	_valve_handle.position = Vector3(0.0, TAP_Y + 0.13, 0.47)
	root.add_child(_valve_handle)
	var hb := KvassModels.Builder.new()
	hb.cyl("brass", Vector3(0.0, -0.012, 0.0), 0.028, 0.028, 0.028, 8)
	hb.box("red", Vector3(0.0, 0.004, 0.0), Vector3(0.22, 0.036, 0.04))
	_valve_handle.add_child(KvassModels._finish(hb, "FermentTapHandle"))


func _build_gauge() -> void:
	var gx := GAUGE_X
	var gz := BARREL_Z
	var b := KvassModels.Builder.new()
	# Столбик-манометр слева от бочки: стойка, опора, панель и зелёная зона 48–68%.
	b.cyl("dark", Vector3(gx, 0.78, gz), 0.045, 0.035, 1.56, 7)
	b.box("dark", Vector3(gx, 0.03, gz), Vector3(0.22, 0.06, 0.20))
	b.box("linen", Vector3(gx, 1.27, gz + 0.06), Vector3(0.20, 0.74, 0.03))
	b.box("dark", Vector3(gx, 1.655, gz + 0.06), Vector3(0.24, 0.035, 0.05))
	var y_lo := _gauge_y(PRESSURE_GREEN.x)
	var y_hi := _gauge_y(PRESSURE_GREEN.y)
	b.box("green", Vector3(gx, (y_lo + y_hi) * 0.5, gz + 0.08), Vector3(0.12, y_hi - y_lo, 0.012))
	for mark: float in [0.0, 100.0]:
		b.box("dark", Vector3(gx + 0.07, _gauge_y(mark), gz + 0.085), Vector3(0.05, 0.012, 0.012))
	_world_root.add_child(KvassModels._finish(b, "FermentPressureGauge"))
	# Стрелка давления: яркая планка с остриём, цвет — по зоне давления.
	_pressure_arrow = Node3D.new()
	_pressure_arrow.name = "PressureArrow"
	_world_root.add_child(_pressure_arrow)
	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.15, 0.04, 0.02)
	body_mesh.material = _arrow_mat
	body.mesh = body_mesh
	body.position = Vector3(-0.01, 0.0, 0.0)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pressure_arrow.add_child(body)
	var tip := MeshInstance3D.new()
	var tip_mesh := PrismMesh.new()
	tip_mesh.size = Vector3(0.075, 0.075, 0.02)
	tip_mesh.material = _arrow_mat
	tip.mesh = tip_mesh
	tip.position = Vector3(0.10, 0.0, 0.0)
	tip.rotation_degrees = Vector3(0.0, 0.0, -90.0)
	tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pressure_arrow.add_child(tip)
	_pressure_arrow.position = Vector3(gx, _gauge_y(0.0), gz + 0.105)


func _build_bubbles() -> void:
	var bubble_mat := StandardMaterial3D.new()
	bubble_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bubble_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bubble_mat.albedo_color = Color(1.0, 0.92, 0.70, 0.55)
	for i in BUBBLES:
		var bubble := MeshInstance3D.new()
		bubble.name = "FermentBubble%d" % i
		var mesh := SphereMesh.new()
		mesh.radius = 0.028
		mesh.height = 0.056
		mesh.radial_segments = 6
		mesh.rings = 3
		mesh.material = bubble_mat
		bubble.mesh = mesh
		bubble.visible = false
		bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_world_root.add_child(bubble)
		_bubbles.append(bubble)


# ---------------------------------------------------------------------------
# Ввод: ЛКМ/Q по целям базы, Пробел — пена, G — газ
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
			_skim()
			get_viewport().set_input_as_handled()
		elif code == KEY_G:
			_vent()
			get_viewport().set_input_as_handled()


func _on_primary_pressed() -> void:
	if _finished:
		return
	if aimed_id == "foam":
		_skim()
	elif aimed_id == "valve":
		_vent()


# ---------------------------------------------------------------------------
# Логика процесса (правила 1:1 со старой 2D-версией)
# ---------------------------------------------------------------------------

func _in_green() -> bool:
	return _pressure >= PRESSURE_GREEN.x and _pressure <= PRESSURE_GREEN.y


func _quality_value() -> float:
	return clampf(_quality, 0.0, 1.0)


func _tick(delta: float) -> void:
	_time += delta
	_wave_phase = fmod(_wave_phase + delta * TAU / WAVE_PERIOD, TAU)

	# Брожение: базовая скорость плюс ускорение от удачного сброса газа.
	var speed := PROGRESS_BASE
	if _boost_left > 0.0:
		_boost_left = maxf(_boost_left - delta, 0.0)
		speed *= PROGRESS_BOOST
	_progress = minf(_progress + speed * delta, 100.0)

	# Пена растёт волнами и всплесками, давление копится до сброса.
	_foam = clampf(_foam + (FOAM_BASE + FOAM_RAMP * _progress) * delta, 0.0, FOAM_MAX)
	_pressure = minf(_pressure + PRESSURE_RATE * delta, PRESSURE_MAX)

	# Вспенивание: предупреждение вспышкой, затем короткий всплеск пены.
	_surge_timer -= delta
	if _surge_timer <= SURGE_WARN and not _surge_pending:
		_surge_pending = true
		_surge_flash = SURGE_WARN
	if _surge_timer <= 0.0:
		_surge_pending = false
		_foam = minf(_foam + SURGE_AMOUNT, FOAM_MAX)
		_surge_timer = _rng.randf_range(SURGE_EVERY_MIN, SURGE_EVERY_MAX)
		_surge_flash = 0.4

	_animate(delta)

	if _pressure >= PRESSURE_MAX:
		_finish_result("over")
		return
	if _foam >= FOAM_MAX:
		_finish_result("over")
		return
	if _progress >= 100.0:
		_finish_result("optimal")
		return
	# Вдали от бочки плохое качество (<20%) рвёт процесс взрывом; у бочки — нет.
	if not is_player_near() and _quality_value() < MIN_SAFE_QUALITY:
		explode("quality")


func _finish_result(value: String) -> void:
	if _finished:
		return
	_finished = true
	var quality := clampf(_quality, 0.0, 1.0)
	if value == "under":
		quality *= 0.6
	finish_game({
		"value": value,
		"quality": quality,
		"progress": _progress,
	})


func _timeout_result() -> Dictionary:
	return {
		"value": "under",
		"quality": 0.0,
		"progress": _progress,
	}


func _explosion_origin_local() -> Vector3:
	return Vector3(0.0, 0.75, BARREL_Z)


func _skim() -> void:
	if not is_open() or _finished:
		return
	var from_y := _foam_y()
	if _foam < SKIM_MIN:
		# Бить по пустой пене — теряем качество.
		_quality = maxf(_quality - SKIM_MISS_QUALITY, 0.0)
		_set_flash("Пены мало — впустую")
	else:
		_set_flash("Пена снята")
		_spawn_foam_puffs(from_y)
	_foam = maxf(_foam - SKIM_AMOUNT, 0.0)
	_skim_anim = SKIM_ANIM_TIME


func _vent() -> void:
	if not is_open() or _finished:
		return
	if _in_green():
		_pressure = maxf(_pressure - PRESSURE_VENT, 0.0)
		_boost_left = BOOST_TIME
		_quality = minf(_quality + VENT_HIT_QUALITY, 1.0)
		_set_flash("Газ сброшен в зелёной зоне — брожение ускорено!")
	else:
		_pressure = maxf(_pressure - PRESSURE_VENT * 0.5, 0.0)
		_foam = minf(_foam + VENT_MISS_FOAM, FOAM_MAX)
		_quality = maxf(_quality - VENT_MISS_QUALITY, 0.0)
		_set_flash("Газ сброшен мимо зоны — пена поднялась")
	_vent_anim = VENT_ANIM_TIME
	_spawn_gas_puffs()


func _set_flash(text: String) -> void:
	_flash_text = text
	_flash_time = STATUS_FLASH_TIME


func _status_text() -> String:
	if _flash_time > 0.0 and not _flash_text.is_empty():
		return _flash_text
	var left := maxi(int(ceil(time_left)), 0)
	var mood := "брожение идёт"
	if _surge_pending:
		mood = "вспенивание!"
	elif _foam >= WARN_AT:
		mood = "пена у края!"
	elif _boost_left > 0.0:
		mood = "брожение ускорено"
	elif _in_green():
		mood = "клапан: зелёная зона"
	elif _pressure >= PRESSURE_GREEN.y:
		mood = "давление растёт"
	return "Брожение %d%% · пена %d%% · давление %d%% · %d с · %s" % [
		int(_progress), int(_foam), int(_pressure), left, mood,
	]


# ---------------------------------------------------------------------------
# Анимация мира: сусло, пена, пузыри, кран, стрелка давления, облачка
# ---------------------------------------------------------------------------

func _foam_y() -> float:
	var k := clampf(_progress / 100.0, 0.0, 1.0)
	var wort_y := lerpf(WORT_LOW_Y, WORT_HIGH_Y, k)
	return wort_y + 0.012 + 0.085 * clampf(_foam / FOAM_MAX, 0.0, 1.0)


func _animate(delta: float) -> void:
	_surge_flash = maxf(_surge_flash - delta, 0.0)
	_flash_time = maxf(_flash_time - delta, 0.0)
	_skim_anim = maxf(_skim_anim - delta, 0.0)
	_vent_anim = maxf(_vent_anim - delta, 0.0)
	_update_puffs(delta)

	var k := clampf(_progress / 100.0, 0.0, 1.0)
	var wort_y := lerpf(WORT_LOW_Y, WORT_HIGH_Y, k)
	if _wort_mat != null:
		_wort_mat.albedo_color = COL_WORT_LIGHT.lerp(COL_WORT_DARK, k)
	if _wort_node != null:
		_wort_node.position = Vector3(0.0, wort_y, BARREL_Z)

	# Пена: шапка растёт к краю, «дышит» волной, на сбивание — сжимается.
	if _foam_node != null:
		var fk := clampf(_foam / FOAM_MAX, 0.0, 1.0)
		_foam_node.visible = _foam > 0.5
		if _foam_node.visible:
			var pulse := sin(_wave_phase) * 0.03 * (0.5 + 0.5 * fk)
			var skim_k := _skim_anim / SKIM_ANIM_TIME
			var width := 0.70 + 0.30 * clampf(fk * 3.0, 0.0, 1.0)
			_foam_node.position = Vector3(0.0, _foam_y(), BARREL_Z)
			_foam_node.scale = Vector3(
				width * (1.0 + pulse),
				0.50 + 0.70 * fk - 0.30 * skim_k,
				width * (1.0 - pulse))
	if _foam_mat != null:
		var foam_col := COL_FOAM
		if _surge_flash > 0.0:
			foam_col = COL_FOAM.lerp(Color(1.0, 0.80, 0.42), 0.45 + 0.45 * sin(_time * 16.0))
		_foam_mat.albedo_color = foam_col

	# Кран-клапан: рукоять делает четверть оборота при стравливании газа.
	if _valve_handle != null:
		var vk := clampf(1.0 - _vent_anim / VENT_ANIM_TIME, 0.0, 1.0)
		_valve_handle.rotation_degrees = Vector3(0.0, 85.0 * sin(vk * PI), 0.0)

	# Стрелка манометра: ходит по шкале, цвет — по зоне давления.
	if _pressure_arrow != null:
		_pressure_arrow.position = Vector3(GAUGE_X, _gauge_y(_pressure), BARREL_Z + 0.105)
	if _arrow_mat != null:
		var arrow_col := COL_IDLE
		if _pressure > PRESSURE_GREEN.y:
			arrow_col = COL_HOT
		elif _in_green():
			arrow_col = COL_GOOD
		_arrow_mat.albedo_color = arrow_col

	# Пузыри в сусле: поднимаются от поверхности к пене.
	for i in _bubbles.size():
		var bubble := _bubbles[i]
		var spot: Vector2 = BUBBLE_SPOTS[i % BUBBLE_SPOTS.size()]
		var cycle := fmod(elapsed * (0.5 + 0.55 * (0.4 + k)) + float(i) * 0.37, 1.0)
		bubble.position = Vector3(sin(spot.y) * spot.x, wort_y + 0.012 + 0.10 * cycle,
			BARREL_Z + cos(spot.y) * spot.x)
		bubble.scale = Vector3.ONE * maxf(0.02, sin(cycle * PI) * (0.45 + 0.55 * k))
		bubble.visible = k > 0.01 or _foam > 1.0


func _update_puffs(delta: float) -> void:
	for i in range(_puffs.size() - 1, -1, -1):
		var entry: Dictionary = _puffs[i]
		var node := entry.get("node") as MeshInstance3D
		entry["t"] = float(entry["t"]) + delta
		if float(entry["t"]) >= float(entry["ttl"]) or node == null or not is_instance_valid(node):
			if node != null and is_instance_valid(node):
				node.queue_free()
			_puffs.remove_at(i)
			continue
		var vel: Vector3 = entry["vel"]
		vel.y += float(entry.get("grav", 0.0)) * delta
		entry["vel"] = vel
		node.position += (vel + Vector3.UP * float(entry.get("rise", 0.0))) * delta
		var f := float(entry["t"]) / float(entry["ttl"])
		node.scale = Vector3.ONE * lerpf(float(entry["s0"]), float(entry["s1"]), f)


func _spawn_foam_puffs(from_y: float) -> void:
	if _world_root == null or _foam_mat == null:
		return
	for i in 5:
		var node := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.06
		sphere.height = 0.12
		sphere.radial_segments = 6
		sphere.rings = 3
		sphere.material = _foam_mat
		node.mesh = sphere
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var angle := TAU * float(i) / 5.0 + _rng.randf_range(-0.3, 0.3)
		node.position = Vector3(cos(angle) * 0.16, from_y, BARREL_Z + sin(angle) * 0.16)
		node.scale = Vector3.ONE * 1.3
		_world_root.add_child(node)
		_puffs.append({
			"node": node,
			"vel": Vector3(cos(angle) * 0.7, 1.0 + _rng.randf_range(0.0, 0.5), sin(angle) * 0.7),
			"grav": -3.0, "rise": 0.0, "t": 0.0, "ttl": 0.55, "s0": 1.3, "s1": 0.2,
		})


func _spawn_gas_puffs() -> void:
	if _world_root == null or _gas_mat == null:
		return
	for i in 5:
		var node := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.07
		sphere.height = 0.14
		sphere.radial_segments = 6
		sphere.rings = 3
		sphere.material = _gas_mat
		node.mesh = sphere
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.position = SPOUT_LOCAL + Vector3(_rng.randf_range(-0.04, 0.04),
			_rng.randf_range(-0.02, 0.02), 0.0)
		node.scale = Vector3.ONE * 0.8
		_world_root.add_child(node)
		_puffs.append({
			"node": node,
			"vel": Vector3(_rng.randf_range(-0.22, 0.22), 0.7 + _rng.randf_range(0.0, 0.4),
				0.5 + _rng.randf_range(0.0, 0.4)),
			"grav": 0.0, "rise": 0.6, "t": 0.0, "ttl": 0.6, "s0": 0.8, "s1": 2.4,
		})


# ---------------------------------------------------------------------------
# Подсказки, HUD, бирка, live-отладка
# ---------------------------------------------------------------------------

func prompt_text() -> String:
	if aimed_id == "foam":
		return "[ЛКМ/Q/Пробел] Сбить пену"
	if aimed_id == "valve":
		if _in_green():
			return "[ЛКМ/Q/G] Стравить газ — брожение ускорится!"
		return "[ЛКМ/Q/G] Стравить газ (зелёная зона 48–68%)"
	return "Сбивай пену [Пробел] и стравливай газ [G] в зелёной зоне · [Esc] у бочки — отмена"


func _fill_hud(state: Dictionary) -> void:
	var foam_col := Color(0.86, 0.46, 0.20)
	if _foam >= WARN_AT:
		foam_col = COL_WARN
	var pressure_col := Color(0.45, 0.55, 0.75)
	if _pressure > PRESSURE_GREEN.y:
		pressure_col = COL_HOT
	elif _in_green():
		pressure_col = COL_GOOD
	state["title"] = "Контроль брожения"
	state["status"] = _status_text()
	state["hint"] = "Пробел/ЛКМ по пене — сбить пену · G/ЛКМ по клапану — газ в зелёной зоне 48–68% · Esc у бочки — отмена"
	state["bars"] = [
		{"label": "БРОЖЕНИЕ", "text": "%d%%" % int(round(_progress)),
			"value": clampf(_progress / 100.0, 0.0, 1.0), "color": Color(0.50, 0.66, 0.30)},
		{"label": "ПЕНА", "text": "%d%%" % int(round(_foam)),
			"value": clampf(_foam / FOAM_MAX, 0.0, 1.0), "color": foam_col},
		{"label": "ДАВЛЕНИЕ", "text": "%d%%" % int(round(_pressure)),
			"value": clampf(_pressure / PRESSURE_MAX, 0.0, 1.0), "color": pressure_col,
			"lo": PRESSURE_GREEN.x / PRESSURE_MAX, "hi": PRESSURE_GREEN.y / PRESSURE_MAX},
	]


func pin_state() -> Dictionary:
	var anchor := Vector3.ZERO
	if station != null and is_instance_valid(station):
		anchor = station.to_global(PIN_LOCAL)
	var col := COL_IDLE
	if _foam >= WARN_AT or _pressure > PRESSURE_GREEN.y:
		col = COL_HOT
	elif _in_green() or _boost_left > 0.0:
		col = COL_GOOD
	return {
		"text": "Контроль брожения · %d с" % int(ceil(time_left)),
		"text2": "Брожение %d%% · пена %d%% · давление %d%% · качество %d%%" % [
			int(round(_progress)), int(round(_foam)), int(round(_pressure)),
			int(round(_quality_value() * 100.0))],
		"anchor": anchor,
		"color": col,
		"visible": true,
	}


func _debug_extra() -> Dictionary:
	return {
		"progress": snappedf(_progress, 0.01),
		"foam": snappedf(_foam, 0.01),
		"pressure": snappedf(_pressure, 0.01),
		"quality": snappedf(_quality_value(), 0.001),
		"boost_left": snappedf(_boost_left, 0.01),
		"surge_pending": _surge_pending,
		"green": _in_green(),
		"puffs": _puffs.size(),
		"skimming": _skim_anim > 0.0,
		"venting": _vent_anim > 0.0,
	}
