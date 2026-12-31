class_name WeedingMinigame
extends Minigame3DBase
## Прополка (рожь) у грядки — 3D-версия (`Minigame3DBase`).
##
## Игрок стоит у грядки от первого лица, прицел в центре, руки не рисуем:
## на грядке процедурные 3D-сорняки (5) и колосья ржи (6). Навёлся на сорняк,
## удерживаешь ЛКМ / Q / Пробел и ведёшь прицел вверх — сорняк выдёргивается
## (анимация вверх + комья земли и капли). Потянул колос — штраф −0.12
## (пол 0.2), колос остаётся на грядке и гнётся. Все сорняки выполоты — ok.
##
## Правила 1:1 со старой 2D-прополкой: таймер 12 с (`context.time`), истёк —
## fail с left (сорняки остались) и quality; `Esc` — отмена (полив не идёт).
## Результат: {value:"ok", quality} или {value:"fail", left, quality}.
## Грядка не ломается (исключение из правила поломок): на таймауте вдали
## (≥4 м) — штатный fail, без взрыва и ремонта; вдали таймер идёт сам.

const TIME_LIMIT := 12.0
const WEED_COUNT_DEFAULT := 5
const RYE_COUNT := 6
const RYE_PENALTY := 0.12
const MIN_QUALITY := 0.2
## Сколько секунд держать, чтобы выдернуть растение.
const PULL_TIME := 0.55
## Добавка прогресса за радиан подъёма прицела вверх (тянешь — быстрее).
const PITCH_GAIN := 1.4
## Насколько растение приподнимается, пока его тянут (м).
const PULL_LIFT := 0.10
const PULL_ANIM_TIME := 0.35
## Насколько выдернутый сорняк улетает вверх (м).
const ESCAPE_HEIGHT := 0.62
const BEND_ANGLE := 1.0

## Цели прицела: центр растения над землёй и радиус наведения (м).
const WEED_RADIUS := 0.17
const RYE_RADIUS := 0.14
const WEED_TARGET_H := 0.20
const RYE_TARGET_H := 0.44

## Грядка (локальные координаты станка): короб 2.2 × 1.6, борозды вдоль X.
const BED_X := 0.80
const BED_Z := 0.56
const ROW_Z: Array[float] = [-0.51, -0.17, 0.17, 0.51]
const RIDGE_TOP_Y := 0.26
const RIDGE_HALF_W := 0.125
const RIDGE_RISE := 0.105
const SOIL_Y := 0.16

const COL_GOOD := Color(0.42, 0.72, 0.32)
const COL_BAD := Color(0.96, 0.52, 0.26)
const COL_GOLD := Color(0.92, 0.74, 0.30)
const COL_SOIL := Color(0.26, 0.16, 0.08)
const COL_DROP := Color(0.55, 0.78, 0.95, 0.85)

## Растения: id, kind ("weed"/"rye"), node, base, target_local, radius,
## state ("idle"/"pulled"/"bent"), anim (0..1), lean, bend_dir, spin, x, z.
var _plants: Array[Dictionary] = []
var _weeds_total := 0
var _weeds_left := 0
var _quality := 1.0
var _pull_id := ""
var _pull_progress := 0.0
var _primary_down := false
var _last_pitch := 0.0
var _have_pitch := false
var _finished := false
var _time := 0.0
var _status := ""
var _rng := RandomNumberGenerator.new()

var _mounds: MultiMeshInstance3D = null
var _soil_mat: StandardMaterial3D = null
var _drop_mat: StandardMaterial3D = null
var _drops: Array[MeshInstance3D] = []
## Частицы выдёргивания: {node, vel, t, ttl}.
var _fx: Array[Dictionary] = []


func auto_result() -> Dictionary:
	return {"value": "ok", "quality": 1.0}


func _open() -> void:
	# Таймер прополки — `context.time` (12 с), а база ждёт `time_limit`.
	if not context.has("time_limit"):
		context["time_limit"] = float(context.get("time", TIME_LIMIT))
	super._open()


# ---------------------------------------------------------------------------
# Сборка 3D-сцены на грядке (процедурно, материалы KvassModels)
# ---------------------------------------------------------------------------

func _build_scene() -> void:
	# Раскладка детерминированная: одна и та же грядка каждый раз, тесты и
	# живой кадр не зависят от случайности.
	_rng.seed = 0x57656564
	_plants.clear()
	_drops.clear()
	_fx.clear()
	_weeds_left = 0
	_weeds_total = 0
	_quality = 1.0
	_pull_id = ""
	_pull_progress = 0.0
	_primary_down = false
	_have_pitch = false
	_finished = false
	_time = 0.0
	_status = ""
	if _world_root == null:
		return
	_soil_mat = StandardMaterial3D.new()
	_soil_mat.albedo_color = COL_SOIL
	_soil_mat.roughness = 1.0
	_drop_mat = StandardMaterial3D.new()
	_drop_mat.albedo_color = COL_DROP
	_drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_drop_mat.roughness = 0.08
	_drop_mat.metallic_specular = 0.7
	var weed_count := clampi(int(context.get("count", WEED_COUNT_DEFAULT)), 1, 8)
	_spawn_plants(weed_count)
	_build_mounds()
	_update_targets()


func _teardown_scene() -> void:
	_plants.clear()
	_drops.clear()
	_fx.clear()
	_mounds = null
	_soil_mat = null
	_drop_mat = null
	_pull_id = ""
	_pull_progress = 0.0


func _spawn_plants(weed_count: int) -> void:
	_place_plants(weed_count, "weed")
	_place_plants(RYE_COUNT, "rye")
	for p in _plants:
		if String(p["kind"]) == "weed":
			_weeds_total += 1
	_weeds_left = _weeds_total


## Растения на грядке с разнесением, чтобы цели прицела не перекрывались.
func _place_plants(count: int, kind: String) -> void:
	var radius := WEED_RADIUS if kind == "weed" else RYE_RADIUS
	var placed := 0
	var tries := 0
	var gap := 0.03
	while placed < count and tries < 4000:
		tries += 1
		if tries == 2000:
			gap = 0.0
		elif tries == 3000:
			gap = -0.05
		var x := _rng.randf_range(-BED_X, BED_X)
		var z := _rng.randf_range(-BED_Z, BED_Z)
		var free := true
		for p in _plants:
			var other := Vector2(float(p["x"]), float(p["z"]))
			if Vector2(x, z).distance_to(other) < radius + float(p["radius"]) + gap:
				free = false
				break
		if free:
			_add_plant(kind, x, z)
			placed += 1
	# Крайний случай: места не хватило — досыпаем без разноса, но нас всегда count.
	while placed < count:
		_add_plant(kind, _rng.randf_range(-BED_X, BED_X), _rng.randf_range(-BED_Z, BED_Z))
		placed += 1


func _ground_y(z: float) -> float:
	var y := SOIL_Y
	for rz in ROW_Z:
		var dz := absf(z - float(rz))
		if dz <= RIDGE_HALF_W:
			y = maxf(y, RIDGE_TOP_Y - dz / RIDGE_HALF_W * RIDGE_RISE)
	return y


func _add_plant(kind: String, x: float, z: float) -> void:
	var index := _plants.size()
	var id := "%s_%d" % [kind, index]
	var node := _make_weed_node() if kind == "weed" else _make_rye_node()
	_world_root.add_child(node)
	var base := Vector3(x, _ground_y(z) - 0.01, z)
	node.position = base
	var target_h := WEED_TARGET_H if kind == "weed" else RYE_TARGET_H
	var radius := WEED_RADIUS if kind == "weed" else RYE_RADIUS
	_add_drop(node, kind)
	_plants.append({
		"id": id, "kind": kind, "node": node, "base": base,
		"target_local": base + Vector3(0.0, target_h, 0.0),
		"radius": radius, "state": "idle", "anim": 0.0, "lean": 0.0,
		"bend_dir": 1.0 if _rng.randf() >= 0.5 else -1.0,
		"spin": _rng.randf_range(-1.0, 1.0),
		"x": x, "z": z,
	})


func _no_shadow(node: Node) -> void:
	for child in node.get_children():
		if child is GeometryInstance3D:
			(child as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Сорняк: три кособоких стебля, колючие листья в стороны, тёмные головки.
func _make_weed_node() -> Node3D:
	var b := KvassModels.Builder.new()
	var bend := _rng.randf_range(-1.0, 1.0)
	b.cyl("green", Vector3(0.0, 0.14, 0.0), 0.015, 0.010, 0.28, 5, Vector3(6.0, 0.0, 8.0 * bend))
	b.cyl("green", Vector3(0.028, 0.12, 0.012), 0.013, 0.008, 0.24, 5, Vector3(-8.0, 0.0, -26.0 + 8.0 * bend))
	b.cyl("green", Vector3(-0.03, 0.10, -0.01), 0.013, 0.008, 0.21, 5, Vector3(12.0, 0.0, 24.0 - 6.0 * bend))
	for i in 4:
		var ang := 45.0 + 90.0 * float(i) + 12.0 * bend
		var rad := deg_to_rad(ang)
		var center := Vector3(cos(rad) * 0.085, 0.12 + 0.035 * float(i % 2), sin(rad) * 0.085)
		b.box("green", center, Vector3(0.15, 0.014, 0.04),
			Vector3(0.0, -ang, 28.0 if i % 2 == 0 else -28.0))
	b.ball("dark", Vector3(0.0, 0.30, 0.0), Vector3(0.034, 0.05, 0.034), 6, 3)
	b.ball("dark", Vector3(0.07 * bend + 0.03, 0.23, 0.012), Vector3(0.028, 0.038, 0.028), 6, 3)
	b.ball("dark", Vector3(-0.03, 0.20, -0.01), Vector3(0.026, 0.036, 0.026), 6, 3)
	var node := KvassModels._finish(b, "Weed")
	_no_shadow(node)
	return node


## Колос ржи: соломенный стебель, узкие листья, золотистый колос с остями.
func _make_rye_node() -> Node3D:
	var b := KvassModels.Builder.new()
	var lean := _rng.randf_range(-5.0, 5.0)
	b.cyl("linen", Vector3(0.0, 0.23, 0.0), 0.011, 0.008, 0.46, 5, Vector3(0.0, 0.0, lean))
	b.box("green", Vector3(-0.05, 0.19, 0.0), Vector3(0.12, 0.012, 0.03), Vector3(0.0, 0.0, 34.0))
	b.box("green", Vector3(0.045, 0.13, 0.008), Vector3(0.10, 0.012, 0.028), Vector3(0.0, 0.0, -30.0))
	b.ball("ochre", Vector3(0.0, 0.50, 0.0), Vector3(0.032, 0.085, 0.032), 6, 3)
	for i in 5:
		var side := 0.024 if i % 2 == 0 else -0.024
		b.ball("ochre", Vector3(side, 0.455 + 0.024 * float(i), 0.0),
			Vector3(0.022, 0.032, 0.022), 5, 2, false)
	for i in 3:
		b.box("ochre", Vector3(-0.018 + 0.018 * float(i), 0.60 + 0.012 * float(i), 0.0),
			Vector3(0.008, 0.11, 0.008), Vector3(0.0, 0.0, -8.0 + 8.0 * float(i)))
	var node := KvassModels._finish(b, "RyeEar")
	_no_shadow(node)
	return node


## Капля росы на растении (блестящая, полупрозрачная).
func _add_drop(parent: Node3D, kind: String) -> void:
	var drop := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.016
	mesh.height = 0.048
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = _drop_mat
	drop.mesh = mesh
	drop.name = "Drop"
	drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind == "rye":
		drop.position = Vector3(_rng.randf_range(-0.03, 0.03), 0.42, 0.024)
	else:
		drop.position = Vector3(0.055 * (1.0 if _rng.randf() >= 0.5 else -1.0), 0.18, 0.032)
	parent.add_child(drop)
	_drops.append(drop)


## Разрыхлённая земля под каждым растением — один MultiMesh.
func _build_mounds() -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.075
	cyl.bottom_radius = 0.11
	cyl.height = 0.03
	cyl.radial_segments = 8
	cyl.rings = 1
	cyl.material = _soil_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cyl
	mm.instance_count = _plants.size()
	for i in _plants.size():
		var base: Vector3 = _plants[i]["base"]
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(base.x, base.y + 0.014, base.z)))
	_mounds = MultiMeshInstance3D.new()
	_mounds.name = "WeedMounds"
	_mounds.multimesh = mm
	_mounds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_root.add_child(_mounds)


# ---------------------------------------------------------------------------
# Цели прицела и ввод
# ---------------------------------------------------------------------------

func _update_targets() -> void:
	for p in _plants:
		var id := String(p["id"])
		if String(p["state"]) == "idle":
			_set_target(id, p["target_local"], float(p["radius"]), true)
		else:
			_remove_target(id)


func _index_of(id: String) -> int:
	if not (id.begins_with("weed_") or id.begins_with("rye_")):
		return -1
	var idx := int(id.get_slice("_", 1))
	if idx < 0 or idx >= _plants.size() or String(_plants[idx]["id"]) != id:
		return -1
	return idx


func _on_primary_pressed() -> void:
	if _finished:
		return
	_primary_down = true
	if _pull_id == "":
		_try_grab_aimed()


func _on_primary_released() -> void:
	_primary_down = false
	_cancel_pull()


## Клавиатурный дубль: Пробел работает как ЛКМ/Q (удержание — тянуть).
func _unhandled_input(event: InputEvent) -> void:
	if is_open() and not _finished and event is InputEventKey:
		var key := event as InputEventKey
		if not key.echo:
			var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
			if code == KEY_SPACE:
				_update_aim()
				if key.pressed:
					_on_primary_pressed()
				else:
					_on_primary_released()
				get_viewport().set_input_as_handled()
				return
	super._unhandled_input(event)


func _try_grab_aimed() -> bool:
	var index := _index_of(aimed_id)
	if index < 0:
		return false
	if String(_plants[index]["state"]) != "idle":
		return false
	_pull_id = aimed_id
	_pull_progress = 0.0
	return true


## Отпустил раньше порога — растение возвращается в грядку.
func _cancel_pull() -> void:
	if _pull_id != "":
		var index := _index_of(_pull_id)
		if index >= 0:
			_plants[index]["lean"] = 0.0
	_pull_id = ""
	_pull_progress = 0.0


# ---------------------------------------------------------------------------
# Логика процесса (правила 1:1 со старой 2D-прополкой)
# ---------------------------------------------------------------------------

func _tick(delta: float) -> void:
	_time += delta
	_tick_pull(delta)
	_tick_fx(delta)
	_animate_plants(delta)
	if _finished:
		return
	# Таймер истёк — штатный fail с left/quality (грядка не ломается даже вдали:
	# здесь, до проверки базы на explode("timeout")).
	if time_left <= 0.0:
		_finished = true
		_pull_id = ""
		_pull_progress = 0.0
		finish_game(_timeout_result())


func _tick_pull(delta: float) -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var pitch := camera.global_rotation.x if camera != null else 0.0
	var pitch_delta := pitch - _last_pitch if _have_pitch else 0.0
	_last_pitch = pitch
	_have_pitch = true
	if _finished:
		return
	if _pull_id == "":
		if _primary_down:
			_try_grab_aimed()
		return
	if not _primary_down:
		return
	# Тянем: удержание + движение прицела вверх ускоряет выдёргивание.
	_pull_progress += delta / PULL_TIME + maxf(pitch_delta, 0.0) * PITCH_GAIN
	var index := _index_of(_pull_id)
	if index < 0:
		_cancel_pull()
		return
	_plants[index]["lean"] = clampf(_pull_progress, 0.0, 1.0)
	if _pull_progress >= 1.0:
		_complete_pull(index)


func _complete_pull(index: int) -> void:
	var plant := _plants[index]
	var id := String(plant["id"])
	# Удерживать дальше нельзя: следующее растение — только новым нажатием.
	_pull_id = ""
	_pull_progress = 0.0
	_primary_down = false
	plant["lean"] = 0.0
	_remove_target(id)
	_spawn_fx(plant)
	if String(plant["kind"]) == "rye":
		# Колос остаётся на грядке и гнётся; штраф к качеству, но не ниже пола.
		plant["state"] = "bent"
		plant["anim"] = 0.0
		_quality = maxf(_quality - RYE_PENALTY, MIN_QUALITY)
		_status = "Ой, это рожь! Качество −%d%%" % int(round(RYE_PENALTY * 100.0))
		return
	plant["state"] = "pulled"
	plant["anim"] = 0.0
	_weeds_left = maxi(_weeds_left - 1, 0)
	if _weeds_left <= 0:
		_finished = true
		finish_game({"value": "ok", "quality": snappedf(_quality, 0.01)})
		return
	_status = "Есть! Сорняков осталось: %d · качество %d%%" % [_weeds_left, _quality_percent()]


func _timeout_result() -> Dictionary:
	return {"value": "fail", "left": _weeds_left, "quality": snappedf(_quality, 0.01)}


func _quality_percent() -> int:
	return int(round(_quality * 100.0))


func _status_text() -> String:
	if not _status.is_empty():
		return _status
	return "Сорняков осталось: %d · качество %d%%" % [_weeds_left, _quality_percent()]


# ---------------------------------------------------------------------------
# Анимация: подъём при вытягивании, выдёргивание вверх, наклон колоса, частицы
# ---------------------------------------------------------------------------

func _animate_plants(delta: float) -> void:
	for p in _plants:
		var node := p["node"] as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var base: Vector3 = p["base"]
		var kind := String(p["kind"])
		var state := String(p["state"])
		if state == "idle":
			var lean := float(p.get("lean", 0.0))
			node.position = base + Vector3(0.0, lean * (PULL_LIFT if kind == "weed" else 0.06), 0.0)
			var wob := sin(_time * 26.0) * 0.06 * lean
			if kind == "weed":
				node.rotation = Vector3(wob, 0.0, wob)
			else:
				node.rotation = Vector3(0.0, 0.0, wob * 2.5)
		elif state == "pulled":
			var a := clampf(float(p["anim"]) + delta / PULL_ANIM_TIME, 0.0, 1.0)
			p["anim"] = a
			var ease := 1.0 - pow(1.0 - a, 2.0)
			node.position = base + Vector3(0.0, ease * ESCAPE_HEIGHT, 0.0)
			node.rotation = Vector3(0.15 * a, 0.0, float(p["spin"]) * 0.9 * a)
			var s := 1.0 - 0.55 * clampf((a - 0.55) / 0.45, 0.0, 1.0)
			node.scale = Vector3(s, s, s)
			if a >= 1.0:
				node.visible = false
		elif state == "bent":
			var a := clampf(float(p["anim"]) + delta / PULL_ANIM_TIME, 0.0, 1.0)
			p["anim"] = a
			var b := 1.0 - pow(1.0 - a, 2.0)
			node.rotation = Vector3(0.0, 0.0, float(p["bend_dir"]) * BEND_ANGLE * b)


## Комья земли и капли брызгают вверх при выдёргивании.
func _spawn_fx(plant: Dictionary) -> void:
	if _world_root == null:
		return
	var base: Vector3 = plant["base"]
	var origin := base + Vector3(0.0, 0.10, 0.0)
	for i in 5:
		var clod := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.035, 0.03, 0.035)
		box.material = _soil_mat
		clod.mesh = box
		clod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_world_root.add_child(clod)
		clod.position = origin
		var ang := _rng.randf_range(0.0, TAU)
		var sp := _rng.randf_range(0.35, 0.9)
		_fx.append({
			"node": clod,
			"vel": Vector3(cos(ang) * sp, _rng.randf_range(1.1, 1.9), sin(ang) * sp),
			"t": 0.0, "ttl": _rng.randf_range(0.45, 0.7),
		})
	for i in 3:
		var drop := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.016
		mesh.height = 0.048
		mesh.radial_segments = 6
		mesh.rings = 3
		mesh.material = _drop_mat
		drop.mesh = mesh
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_world_root.add_child(drop)
		drop.position = origin + Vector3(0.0, 0.12, 0.0)
		var ang := _rng.randf_range(0.0, TAU)
		var sp := _rng.randf_range(0.25, 0.6)
		_fx.append({
			"node": drop,
			"vel": Vector3(cos(ang) * sp, _rng.randf_range(0.9, 1.5), sin(ang) * sp),
			"t": 0.0, "ttl": _rng.randf_range(0.4, 0.6),
		})


func _tick_fx(delta: float) -> void:
	for i in range(_fx.size() - 1, -1, -1):
		var f: Dictionary = _fx[i]
		f["t"] = float(f["t"]) + delta
		var node := f["node"] as Node3D
		if node == null or not is_instance_valid(node):
			_fx.remove_at(i)
			continue
		var vel: Vector3 = f["vel"]
		vel.y -= 9.8 * delta
		f["vel"] = vel
		node.position += vel * delta
		var k := 1.0 - clampf(float(f["t"]) / float(f["ttl"]), 0.0, 1.0)
		node.scale = Vector3.ONE * maxf(k, 0.05)
		if float(f["t"]) >= float(f["ttl"]):
			node.queue_free()
			_fx.remove_at(i)


# ---------------------------------------------------------------------------
# Подсказки, HUD, бирка, live-отладка
# ---------------------------------------------------------------------------

func prompt_text() -> String:
	if _pull_id != "":
		return "Тяни вверх! Держи ЛКМ / Q / Пробел"
	if aimed_id.begins_with("weed_"):
		return "[ЛКМ/Q/Пробел] Удерживай на сорняке и веди прицел вверх"
	if aimed_id.begins_with("rye_"):
		return "Это колос ржи — не тяни!"
	if _weeds_left <= 0:
		return "Грядка чистая!"
	return "Наведись на сорняк · [Esc] у грядки — отмена"


func _fill_hud(state: Dictionary) -> void:
	var done := _weeds_total - _weeds_left
	var progress := clampf(_pull_progress, 0.0, 1.0)
	state["title"] = "Прополка"
	state["status"] = _status_text()
	state["hint"] = "Навёлся на сорняк — удерживай ЛКМ / Q / Пробел и веди прицел вверх · Esc у грядки — отмена"
	state["bars"] = [
		{"label": "СОРНЯКИ", "text": "%d / %d" % [done, _weeds_total],
			"value": float(done) / float(maxi(_weeds_total, 1)), "color": COL_GOOD},
		{"label": "ТЯГА", "text": "%d%%" % int(round(progress * 100.0)),
			"value": progress, "color": COL_GOLD},
		{"label": "КАЧЕСТВО", "text": "%d%%" % _quality_percent(), "value": _quality,
			"color": COL_GOOD if _quality > MIN_QUALITY + 0.001 else COL_BAD},
	]


func pin_state() -> Dictionary:
	var anchor := Vector3.ZERO
	if station != null and is_instance_valid(station):
		anchor = station.to_global(Vector3(0.0, 1.2, 0.0))
	return {
		"text": "Прополка · %d с" % int(ceil(time_left)),
		"text2": "Сорняков: %d · Качество %d%%" % [_weeds_left, _quality_percent()],
		"anchor": anchor,
		"color": COL_GOLD,
		"visible": true,
	}


func _debug_extra() -> Dictionary:
	var plant_list: Array = []
	for p in _plants:
		var t: Vector3 = p["target_local"]
		plant_list.append({
			"id": p["id"], "kind": p["kind"], "state": p["state"],
			"local": [snappedf(t.x, 0.001), snappedf(t.y, 0.001), snappedf(t.z, 0.001)],
		})
	return {
		"weeds_left": _weeds_left,
		"weeds_total": _weeds_total,
		"quality": snappedf(_quality, 0.001),
		"pulling": _pull_id,
		"pull_progress": snappedf(_pull_progress, 0.01),
		"plants": _plants.size(),
		"plant_list": plant_list,
	}
