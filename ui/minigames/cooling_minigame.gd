class_name CoolingMinigame
extends Minigame3DBase
## Охлаждение сусла у котла (3D-процесс, `Minigame3DBase`).
##
## Игрок стоит у котла от первого лица, ничего не блокируется: над чаном
## левитирует ложка-мешалка, слева от котла — столбик-термометр с зелёной
## зоной 22–28 °C, на поверхности сусла — пузыри и пар. ЛКМ / Q / Пробел по
## котлу или ложке — «Размешать / Остудить»: температура падает на 4.5±1 °C.
##
## Правила 1:1 со старой 2D-версией: термометр стартует с context["temp"]
## (≈90 °C), пассивно остывает 0.9 °C/с; нужно удержать 22–28 °C одну секунду
## (ok), ниже 20 °C — перестудили (cold). Результат {kind:"cool", value, temp};
## станция ставит температуру партии из результата.
## Таймер 45 с: истёк у котла — продукт качества 0 (value=timeout, котел цел);
## истёк вдали (≥4 м) или качество <20% вдали — котёл взрывается и ломается
## до ремонта (1 доска + 1 лом), горячая партия сгорает, результата нет.

const START_TEMP := 90.0
const CORRIDOR_MIN := 22.0
const CORRIDOR_MAX := 28.0
const COLD_LIMIT := 20.0
const HOLD_NEEDED := 1.0
const PASSIVE_RATE := 0.9
const STIR_DROP := 4.5
const STIR_JITTER := 1.0
const SCALE_MIN := 15.0
const SCALE_MAX := 95.0
const TIME_LIMIT := 45.0
const STIR_ANIM_TIME := 0.5
const SPOON_WORK_RADIUS := 0.20
const SPOON_DIP_Y := 0.855
const BUBBLES := 6

## Локальные координаты станка (котёл смотрит в +Z модели).
const BOILER_TARGET := Vector3(0.0, 0.97, 0.06)
const BOILER_RADIUS := 0.40
const SPOON_HOME := Vector3(0.50, 1.00, 0.20)
const SPOON_TARGET := Vector3(0.57, 1.30, 0.20)
const SPOON_RADIUS := 0.26
const WORT_Y := 0.898
const THERMO_X := -0.80
const THERMO_Z := 0.40
const THERMO_FRONT_Z := 0.472
const THERMO_BOTTOM := 1.00
const THERMO_TOP := 1.60
const THERMO_SPAN := THERMO_TOP - THERMO_BOTTOM
const PIN_LOCAL := Vector3(0.0, 1.95, 0.35)
const BUBBLE_SPOTS := [
	Vector2(0.05, 0.2), Vector2(0.18, 1.1), Vector2(0.26, 2.3),
	Vector2(0.12, 3.4), Vector2(0.30, 4.6), Vector2(0.22, 5.5),
]

const COL_HOT := Color(0.78, 0.22, 0.12)
const COL_COLD := Color(0.42, 0.60, 0.82)
const COL_GOOD := Color(0.42, 0.72, 0.32)
const COL_WARM := Color(0.93, 0.66, 0.26)

var _temp := START_TEMP
var _start_temp := START_TEMP
var _hold := 0.0
var _stirs := 0
var _finished := false
var _stir_anim := 0.0
var _rng := RandomNumberGenerator.new()

## Визуал: ложка-мешалка, ртутный столбик, сусло, пузыри, пар.
var _spoon_node: Node3D = null
var _mercury_col: MeshInstance3D = null
var _mercury_mat: StandardMaterial3D = null
var _wort_mat: StandardMaterial3D = null
var _bubbles: Array[MeshInstance3D] = []
var _steam: CPUParticles3D = null


## Headless: станция делает обычное «размешать» (−8 °C), см. BoilerStation.
func auto_result() -> Dictionary:
	return {"kind": "cool"}


# ---------------------------------------------------------------------------
# Сборка 3D-сцены у котла (процедурно из материалов KvassModels)
# ---------------------------------------------------------------------------

func _build_scene() -> void:
	_rng.randomize()
	# Термометр стартует с реальной температуры партии, а не всегда с 90 °C.
	_temp = clampf(float(context.get("temp", START_TEMP)), 0.0, START_TEMP)
	_start_temp = _temp
	_hold = 0.0
	_stirs = 0
	_finished = false
	_stir_anim = 0.0
	_bubbles.clear()
	if _world_root == null:
		return
	_build_thermo()
	_build_spoon()
	_build_wort()
	_build_steam()
	_set_target("boiler", BOILER_TARGET, BOILER_RADIUS)
	_set_target("spoon", SPOON_TARGET, SPOON_RADIUS)


func _teardown_scene() -> void:
	_spoon_node = null
	_mercury_col = null
	_mercury_mat = null
	_wort_mat = null
	_bubbles.clear()
	_steam = null


func _y_for(temp: float) -> float:
	var t := clampf((temp - SCALE_MIN) / (SCALE_MAX - SCALE_MIN), 0.0, 1.0)
	return THERMO_BOTTOM + t * THERMO_SPAN


func _build_thermo() -> void:
	var x := THERMO_X
	var z := THERMO_Z
	var mid_y := (THERMO_TOP + THERMO_BOTTOM) * 0.5
	var b := KvassModels.Builder.new()
	# Подставка, столб и задник термометра.
	b.box("dark", Vector3(x, 0.035, z), Vector3(0.30, 0.07, 0.26))
	b.box("oak", Vector3(x, 0.86, z), Vector3(0.07, 1.72, 0.07))
	b.box("dark", Vector3(x, mid_y, z + 0.035), Vector3(0.26, 0.74, 0.035))
	b.box("dark", Vector3(x, THERMO_TOP + 0.035, z + 0.05), Vector3(0.26, 0.035, 0.06))
	# Зелёная полоса коридора 22–28 °C на заднике.
	var corr_lo := _y_for(CORRIDOR_MIN)
	var corr_hi := _y_for(CORRIDOR_MAX)
	b.box("green", Vector3(x, (corr_lo + corr_hi) * 0.5, z + 0.058),
		Vector3(0.22, maxf(corr_hi - corr_lo, 0.012), 0.008))
	# Деления: 90, 60, 30 °C — латунные риски слева от шкалы.
	for mark: float in [90.0, 60.0, 30.0]:
		b.box("brass", Vector3(x - 0.088, _y_for(mark), z + 0.066), Vector3(0.05, 0.012, 0.012))
	for mark: float in [CORRIDOR_MIN, CORRIDOR_MAX]:
		b.box("paper", Vector3(x + 0.088, _y_for(mark), z + 0.066), Vector3(0.036, 0.010, 0.010))
	# Латунная рамка трубки.
	for side: float in [-0.045, 0.045]:
		b.box("brass", Vector3(x + side, mid_y, z + 0.062), Vector3(0.012, THERMO_SPAN + 0.06, 0.02))
	var post := KvassModels._finish(b, "CoolThermo")
	_world_root.add_child(post)

	# Ртутный столбик и колба: своя светящаяся «ртуть», цвет от горячего к холодному.
	_mercury_mat = StandardMaterial3D.new()
	_mercury_mat.roughness = 0.35
	_mercury_mat.albedo_color = Color(0.80, 0.30, 0.18)
	_mercury_mat.emission_enabled = true
	_mercury_mat.emission = Color(0.80, 0.30, 0.18)
	_mercury_mat.emission_energy_multiplier = 0.35
	_mercury_col = MeshInstance3D.new()
	_mercury_col.name = "MercuryColumn"
	var col_mesh := CylinderMesh.new()
	col_mesh.top_radius = 0.016
	col_mesh.bottom_radius = 0.016
	col_mesh.height = 1.0
	col_mesh.radial_segments = 8
	col_mesh.rings = 1
	col_mesh.material = _mercury_mat
	_mercury_col.mesh = col_mesh
	_mercury_col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_root.add_child(_mercury_col)
	_mercury_col.position = Vector3(x, THERMO_BOTTOM + 0.3, THERMO_FRONT_Z)

	var bulb := MeshInstance3D.new()
	bulb.name = "MercuryBulb"
	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.052
	bulb_mesh.height = 0.104
	bulb_mesh.radial_segments = 10
	bulb_mesh.rings = 5
	bulb_mesh.material = _mercury_mat
	bulb.mesh = bulb_mesh
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_root.add_child(bulb)
	bulb.position = Vector3(x, THERMO_BOTTOM - 0.035, THERMO_FRONT_Z)


func _build_spoon() -> void:
	# Деревянная ложка-мешалка: черпак, рукоять с набалдашником; левитирует над чаном.
	var b := KvassModels.Builder.new()
	b.ball("dark", Vector3(0.0, 0.035, 0.0), Vector3(0.095, 0.030, 0.080), 10, 4, false)
	b.beam("pine", Vector3(0.035, 0.06, 0.0), Vector3(0.16, 0.74, 0.0), 0.030)
	b.beam("oak", Vector3(0.16, 0.74, 0.0), Vector3(0.175, 0.80, 0.0), 0.048)
	b.ball("brass", Vector3(0.176, 0.815, 0.0), Vector3(0.022, 0.022, 0.022), 6, 3)
	_spoon_node = KvassModels._finish(b, "CoolSpoon")
	_world_root.add_child(_spoon_node)
	_spoon_node.position = SPOON_HOME
	_spoon_node.rotation_degrees = Vector3(0.0, -18.0, 0.0)


func _build_wort() -> void:
	# Поверхность сусла в чане: остывая, светлеет.
	_wort_mat = StandardMaterial3D.new()
	_wort_mat.roughness = 0.22
	_wort_mat.albedo_color = Color(0.46, 0.22, 0.06)
	var surface := MeshInstance3D.new()
	surface.name = "WortSurface"
	var disc := CylinderMesh.new()
	disc.top_radius = 0.355
	disc.bottom_radius = 0.355
	disc.height = 0.012
	disc.radial_segments = 16
	disc.rings = 1
	disc.material = _wort_mat
	surface.mesh = disc
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_root.add_child(surface)
	surface.position = Vector3(0.0, WORT_Y, 0.0)

	# Пузыри на поверхности: свои у каждого, растут и лопаются, пока сусло горячее.
	var bubble_mat := StandardMaterial3D.new()
	bubble_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bubble_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bubble_mat.albedo_color = Color(0.93, 0.84, 0.62, 0.78)
	for i in BUBBLES:
		var bubble := MeshInstance3D.new()
		bubble.name = "Bubble%d" % i
		var mesh := SphereMesh.new()
		mesh.radius = 0.03
		mesh.height = 0.06
		mesh.radial_segments = 6
		mesh.rings = 3
		mesh.material = bubble_mat
		bubble.mesh = mesh
		bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bubble.visible = false
		_world_root.add_child(bubble)
		_bubbles.append(bubble)


func _build_steam() -> void:
	_steam = AmbientFx.steam(10)
	_steam.position = Vector3(0.0, 0.93, 0.0)
	_world_root.add_child(_steam)


# ---------------------------------------------------------------------------
# Ввод: ЛКМ / Q — основной дубль базы, Пробел — размешать у котла/ложки
# ---------------------------------------------------------------------------

func _on_primary_pressed() -> void:
	if aimed_id == "boiler" or aimed_id == "spoon":
		_stir()


func _unhandled_input(event: InputEvent) -> void:
	super._unhandled_input(event)
	if not is_open() or _done:
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
		if code == KEY_SPACE and key.pressed and not key.echo:
			_update_aim()
			if aimed_id == "boiler" or aimed_id == "spoon":
				_stir()
				get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# Логика процесса (правила 1:1 со старой 2D-версией)
# ---------------------------------------------------------------------------

func _tick(delta: float) -> void:
	_temp = maxf(_temp - PASSIVE_RATE * delta, 0.0)
	if _in_corridor(_temp):
		_hold += delta
	else:
		_hold = 0.0
	_animate(delta)

	if _hold >= HOLD_NEEDED:
		_finish("ok")
		return
	if _temp < COLD_LIMIT:
		_finish("cold")
		return
	# Вдали от котла плохое качество (<20%) рвёт процесс взрывом; у котла — нет.
	if not is_player_near() and _quality() < MIN_SAFE_QUALITY:
		explode("quality")


func _in_corridor(temp: float) -> bool:
	return temp >= CORRIDOR_MIN and temp <= CORRIDOR_MAX


func _stir() -> void:
	if _finished:
		return
	_stirs += 1
	_temp -= STIR_DROP + _rng.randf_range(-STIR_JITTER, STIR_JITTER)
	_stir_anim = STIR_ANIM_TIME


## «Качество» охлаждения: в коридоре — 1; выше — насколько уже остудили от старта;
## ниже 22 °C — тем хуже, чем сильнее перестудили (к нулю).
func _quality() -> float:
	if _in_corridor(_temp):
		return 1.0
	if _temp > CORRIDOR_MAX:
		return clampf((_start_temp - _temp) / maxf(_start_temp - CORRIDOR_MAX, 1.0), 0.0, 1.0)
	return clampf(_temp / CORRIDOR_MIN, 0.0, 1.0)


func _norm(temp: float) -> float:
	return clampf((temp - SCALE_MIN) / (SCALE_MAX - SCALE_MIN), 0.0, 1.0)


func _finish(value: String) -> void:
	if _finished:
		return
	_finished = true
	finish_game({"kind": "cool", "value": value, "temp": _temp})


func _timeout_result() -> Dictionary:
	return {"kind": "cool", "value": "timeout", "temp": _temp, "quality": 0.0}


func _status_text() -> String:
	if _in_corridor(_temp):
		return "В коридоре — держи ещё %.1f с" % maxf(HOLD_NEEDED - _hold, 0.0)
	if _temp > CORRIDOR_MAX:
		return "Ещё остудить: %.1f °C · взмахов: %d" % [_temp, _stirs]
	return "Перестуживаешь — осторожнее"


# ---------------------------------------------------------------------------
# Анимация мира: ртуть, сусло, пузыри, пар, ложка-мешалка
# ---------------------------------------------------------------------------

func _animate(delta: float) -> void:
	var hot := clampf((_temp - CORRIDOR_MIN) / (START_TEMP - CORRIDOR_MIN), 0.0, 1.0)
	if _mercury_mat != null:
		_mercury_mat.albedo_color = Color(0.80, 0.30, 0.18).lerp(Color(0.30, 0.52, 0.78),
			clampf((90.0 - _temp) / 70.0, 0.0, 1.0))
	if _mercury_col != null:
		var level := maxf(_y_for(_temp) - THERMO_BOTTOM, 0.006)
		_mercury_col.scale = Vector3(1.0, level, 1.0)
		_mercury_col.position = Vector3(THERMO_X, THERMO_BOTTOM + level * 0.5, THERMO_FRONT_Z)
	if _wort_mat != null:
		_wort_mat.albedo_color = Color(0.46, 0.22, 0.06).lerp(Color(0.62, 0.46, 0.24), 1.0 - hot)
	if _steam != null:
		_steam.emitting = _temp > 40.0

	# Пузыри: кипяток пузырится, остывшее сусло — гладкое.
	var boil := clampf((_temp - 30.0) / 50.0, 0.0, 1.0)
	for i in _bubbles.size():
		var bubble := _bubbles[i]
		if boil <= 0.03:
			bubble.visible = false
			continue
		var spot: Vector2 = BUBBLE_SPOTS[i % BUBBLE_SPOTS.size()]
		var cycle := fmod(elapsed * (0.55 + 0.75 * boil) + float(i) * 0.37, 1.0)
		bubble.visible = true
		bubble.position = Vector3(sin(spot.y) * spot.x, WORT_Y + 0.006 + 0.03 * cycle * boil,
			cos(spot.y) * spot.x)
		bubble.scale = Vector3.ONE * maxf(0.015, sin(cycle * PI) * (0.35 + 0.85 * boil))

	# Ложка-мешалка: покоится над чаном, по взмаху ныряет и чертит круг по суслу.
	if _spoon_node != null:
		var pos := SPOON_HOME
		var turn := -18.0
		if _stir_anim > 0.0:
			_stir_anim = maxf(_stir_anim - delta, 0.0)
			var k := 1.0 - _stir_anim / STIR_ANIM_TIME
			var a_home := atan2(SPOON_HOME.x, SPOON_HOME.z)
			var enter := Vector3(sin(a_home) * SPOON_WORK_RADIUS, SPOON_DIP_Y,
				cos(a_home) * SPOON_WORK_RADIUS)
			if k < 0.22:
				var t := k / 0.22
				pos = SPOON_HOME.lerp(enter, t)
				turn = rad_to_deg(a_home) * t - 18.0 * (1.0 - t)
			elif k < 0.78:
				var t := (k - 0.22) / 0.56
				var ang := a_home + TAU * t
				pos = Vector3(sin(ang) * SPOON_WORK_RADIUS, SPOON_DIP_Y, cos(ang) * SPOON_WORK_RADIUS)
				turn = rad_to_deg(a_home) + 360.0 * t
			else:
				var t := (k - 0.78) / 0.22
				pos = enter.lerp(SPOON_HOME, t)
				turn = (rad_to_deg(a_home) + 360.0) * (1.0 - t) - 18.0 * t
		_spoon_node.position = pos
		_spoon_node.rotation_degrees = Vector3(0.0, turn, 0.0)


# ---------------------------------------------------------------------------
# Подсказки, HUD, бирка, live-отладка
# ---------------------------------------------------------------------------

func prompt_text() -> String:
	if aimed_id == "spoon":
		return "[ЛКМ/Q/Пробел] Помешать ложкой-мешалкой — остудить сусло"
	if aimed_id == "boiler":
		return "[ЛКМ/Q/Пробел] Размешать сусло — остудить на ~4.5 °C"
	return "Котёл и ложка-мешалка перед тобой · [Esc] у котла — отмена"


func _fill_hud(state: Dictionary) -> void:
	var temp_col := COL_HOT
	if _in_corridor(_temp):
		temp_col = COL_GOOD
	elif _temp < CORRIDOR_MIN:
		temp_col = COL_COLD
	var q := _quality()
	var hold_k := clampf(_hold / HOLD_NEEDED, 0.0, 1.0)
	state["title"] = "Охлаждение сусла"
	state["status"] = _status_text()
	state["hint"] = "ЛКМ/Q/Пробел — мешать у котла или ложки · Esc у котла — отмена"
	state["bars"] = [
		{"label": "ТЕМПЕРАТУРА", "text": "%.1f °C" % _temp, "value": _norm(_temp),
			"color": temp_col, "lo": _norm(CORRIDOR_MIN), "hi": _norm(CORRIDOR_MAX)},
		{"label": "УДЕРЖАНИЕ", "text": "%d%%" % int(round(hold_k * 100.0)), "value": hold_k,
			"color": COL_GOOD},
		{"label": "ВЗМАХИ", "text": "%d" % _stirs, "value": clampf(float(_stirs) / 18.0, 0.0, 1.0),
			"color": COL_WARM},
		{"label": "КАЧЕСТВО", "text": "%d%%" % int(round(q * 100.0)), "value": q,
			"color": COL_GOOD if q >= MIN_SAFE_QUALITY else COL_HOT},
	]


func pin_state() -> Dictionary:
	var anchor := Vector3.ZERO
	if station != null and is_instance_valid(station):
		anchor = station.to_global(PIN_LOCAL)
	var zone_col := COL_HOT
	if _in_corridor(_temp):
		zone_col = COL_GOOD
	elif _temp < CORRIDOR_MIN:
		zone_col = COL_COLD
	return {
		"text": "Охлаждение сусла · %d с" % int(ceil(time_left)),
		"text2": "%.1f °C · взмахов %d · в коридоре %.1f с" % [_temp, _stirs, _hold],
		"anchor": anchor,
		"color": zone_col,
		"visible": true,
	}


func _debug_extra() -> Dictionary:
	return {
		"temp": snappedf(_temp, 0.01),
		"hold": snappedf(_hold, 0.001),
		"stirs": _stirs,
		"quality": snappedf(_quality(), 0.001),
		"corridor": _in_corridor(_temp),
		"stirring": _stir_anim > 0.0,
	}
