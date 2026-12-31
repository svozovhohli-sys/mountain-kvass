class_name PackingDozenMinigame
extends Minigame3DBase
## «Упаковка дюжины» у упаковщика хутора и у пикапа (3D-версия, Minigame3DBase).
##
## Игрок у ящика от первого лица, прицел в центре, руки не рисуем: бутылки
## левитируют. 12 бутылок приходят по одной — высокая (зелёная) или низкая
## (янтарная). ЛКМ (Q) по слоту ящика 4×3 ставит бутылку: высокие — в средний
## ряд, низкие — к краям. Подходящие слоты подсвечены. Ошибка обратима:
## ПКМ (X), Backspace или 3D-кнопка «Вернуть» справа от ящика.
##
## Качество — среднее совпадение по уложенным бутылкам (1.0 / 0.6), как в 2D.
## Результат: {value:"ok", quality}. Таймер 45 с: истёк у станка/пикапа —
## finished {value:"ok", quality:0} (ящик/станок цел); истёк или качество <20%
## вдали (≥4 м) — break_off/broken: у станка ломается упаковщик (станция сама
## бьёт дюжину бутылок), у пикапа упаковка отменяется без поломки машины.

const DOZEN := 12
const COLS := 4
const ROWS := 3
const MATCH_SCORE := 1.0
const MISS_SCORE := 0.6
const TIME_LIMIT := 45.0
const PLACE_TIME := 0.22

## Ящик 4×3 в локальных координатах ящика (низ на y = 0): столбцы X, ряды Z
## (ряд 0 — дальний, 1 — средний, 2 — ближний к игроку).
const COL_X := [-0.24, -0.08, 0.08, 0.24]
const ROW_Z := [-0.155, 0.0, 0.155]
const CRATE_HALF_X := 0.33
const CRATE_HALF_Z := 0.24
const BOTTLE_BASE_Y := 0.032
const SLOT_TARGET_Y := 0.16
const SLOT_RADIUS := 0.075
## Бутылка «в руках» (левитирует слева над ящиком) и кнопка «Вернуть» справа.
const HAND_LOCAL := Vector3(-0.46, 0.34, 0.16)
const UNDO_LOCAL := Vector3(0.46, 0.0, 0.10)
const UNDO_TARGET_OFFSET := Vector3(0.0, 0.065, 0.0)
const UNDO_RADIUS := 0.09
## Стол перед станком (столешница y = 0.88, как у верстака) и доска на борту пикапа.
const TABLE_TOP_Y := 0.88
const TABLE_Z := 0.80
const STATION_CRATE_POS := Vector3(0.0, TABLE_TOP_Y, TABLE_Z)
const TRUCK_CRATE_POS := Vector3(0.0, 1.06, 1.15)
const PIN_HEIGHT := 0.95

const COL_GOOD := Color(0.42, 0.72, 0.32)
const COL_WARM := Color(0.86, 0.56, 0.20)
const COL_HOT := Color(0.78, 0.22, 0.12)

var _queue: Array[bool] = []  # true — высокая бутылка, по порядку
var _placed: Array[int] = []  # слот для каждой уложенной бутылки, по порядку
var _finished := false
var _time := 0.0
var _undo_pulse := 0.0
var _notice := ""
var _last_aimed := ""
var _rng := RandomNumberGenerator.new()
var _crate_pos := STATION_CRATE_POS

## Визуал: ящик, площадки слотов, бутылка в руках, кнопка возврата, полёт.
var _crate_root: Node3D = null
var _hand_node: Node3D = null
var _undo_node: Node3D = null
var _slot_pads: Array[MeshInstance3D] = []
var _slot_nodes: Array = []
var _anims: Array[Dictionary] = []
var _pad_mesh: BoxMesh = null
var _mat_pad_dim: StandardMaterial3D = null
var _mat_pad_fit: StandardMaterial3D = null
var _mat_pad_aim: StandardMaterial3D = null


func auto_result() -> Dictionary:
	return {"value": "ok", "quality": 0.8}


# ---------------------------------------------------------------------------
# Сборка 3D-сцены у ящика (станок хутора или борт пикапа)
# ---------------------------------------------------------------------------

func _build_scene() -> void:
	_rng.randomize()
	_queue.clear()
	for _i in DOZEN:
		_queue.append(_rng.randf() < 0.5)
	_placed.clear()
	_slot_pads.clear()
	_slot_nodes.clear()
	_anims.clear()
	_finished = false
	_time = 0.0
	_undo_pulse = 0.0
	_notice = ""
	_last_aimed = ""
	_crate_root = null
	_hand_node = null
	_undo_node = null
	_pad_mesh = null
	_mat_pad_dim = null
	_mat_pad_fit = null
	_mat_pad_aim = null
	if _world_root == null:
		return
	var on_truck := _station_is_truck()
	_crate_pos = TRUCK_CRATE_POS if on_truck else STATION_CRATE_POS
	_slot_nodes.resize(DOZEN)
	_make_pad_materials()
	_build_surface(on_truck)
	_build_crate()
	_undo_node = _make_undo_button()
	_crate_root.add_child(_undo_node)
	_undo_node.position = UNDO_LOCAL
	_update_targets()
	_refresh_hand()
	_refresh_pads()


func _teardown_scene() -> void:
	_slot_pads.clear()
	_slot_nodes.clear()
	_anims.clear()
	_crate_root = null
	_hand_node = null
	_undo_node = null
	_pad_mesh = null
	_mat_pad_dim = null
	_mat_pad_fit = null
	_mat_pad_aim = null


## Пикап — не станок: у него нет is_broken(), зато есть cargo_total().
func _station_is_truck() -> bool:
	return station != null and is_instance_valid(station) and station.has_method("cargo_total")


func _make_pad_materials() -> void:
	_mat_pad_dim = _pad_material(Color(0.27, 0.19, 0.11))
	_mat_pad_fit = _pad_material(Color(0.72, 0.55, 0.22))
	_mat_pad_aim = _pad_material(Color(0.95, 0.80, 0.36))


func _pad_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	return mat


func _build_surface(on_truck: bool) -> void:
	var b := KvassModels.Builder.new()
	if on_truck:
		# Борт пикапа: доска-подставка на полу кузова и низкие бортики.
		b.box("pine", Vector3(0.0, 1.04, TRUCK_CRATE_POS.z), Vector3(1.16, 0.04, 0.62))
		for sx: float in [-0.57, 0.57]:
			b.box("oak", Vector3(sx, 1.095, TRUCK_CRATE_POS.z), Vector3(0.03, 0.11, 0.62))
		for sz: float in [-0.295, 0.295]:
			b.box("oak", Vector3(0.0, 1.095, TRUCK_CRATE_POS.z + sz), Vector3(1.16, 0.11, 0.03))
	else:
		# Стол перед станком: столешница, передняя царга и четыре ножки.
		b.box("oak", Vector3(0.02, TABLE_TOP_Y - 0.025, TABLE_Z), Vector3(1.16, 0.05, 0.64))
		b.box("pine", Vector3(0.02, 0.80, TABLE_Z + 0.30), Vector3(1.04, 0.09, 0.035))
		for sx: float in [-0.50, 0.54]:
			for sz: float in [TABLE_Z - 0.24, TABLE_Z + 0.24]:
				b.box("dark", Vector3(sx, (TABLE_TOP_Y - 0.05) * 0.5, sz),
					Vector3(0.07, TABLE_TOP_Y - 0.05, 0.07))
	_world_root.add_child(KvassModels._finish(b, "PackBoard" if on_truck else "PackTable"))


func _build_crate() -> void:
	_crate_root = Node3D.new()
	_crate_root.name = "PackCrate"
	_crate_root.position = _crate_pos
	_world_root.add_child(_crate_root)
	var b := KvassModels.Builder.new()
	# Дно, две планки на борт и угловые стойки ящика 4×3.
	b.box("pine", Vector3(0.0, 0.015, 0.0), Vector3(CRATE_HALF_X * 2.0, 0.03, CRATE_HALF_Z * 2.0))
	for wy: float in [0.055, 0.105]:
		for sz: float in [-1.0, 1.0]:
			b.box("oak" if wy < 0.08 else "pine",
				Vector3(0.0, wy, sz * (CRATE_HALF_Z - 0.012)),
				Vector3(CRATE_HALF_X * 2.0, 0.036, 0.024))
		for sx: float in [-1.0, 1.0]:
			b.box("pine" if wy < 0.08 else "oak",
				Vector3(sx * (CRATE_HALF_X - 0.012), wy, 0.0),
				Vector3(0.024, 0.036, CRATE_HALF_Z * 2.0))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box("oak", Vector3(sx * (CRATE_HALF_X - 0.02), 0.07, sz * (CRATE_HALF_Z - 0.02)),
				Vector3(0.04, 0.14, 0.04))
	_crate_root.add_child(KvassModels._finish(b, "CrateMesh"))

	# Площадки слотов: подсвечивают, куда подходит бутылка в руках.
	_pad_mesh = BoxMesh.new()
	_pad_mesh.size = Vector3(0.125, 0.008, 0.12)
	for i in DOZEN:
		var pad := MeshInstance3D.new()
		pad.name = "SlotPad%d" % i
		pad.mesh = _pad_mesh
		pad.position = Vector3(float(COL_X[i % COLS]), 0.034, float(ROW_Z[int(float(i) / float(COLS))]))
		pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pad.material_override = _mat_pad_dim
		_crate_root.add_child(pad)
		_slot_pads.append(pad)


func _make_bottle(tall: bool) -> Node3D:
	var b := KvassModels.Builder.new()
	var key := "green" if tall else "amber"
	if tall:
		# Высокая: узкое высокое тулово, длинное горлышко, поясок-этикетка.
		b.lathe(key, Vector3.ZERO, [
			Vector2(0.046, 0.0), Vector2(0.048, 0.012), Vector2(0.048, 0.195),
			Vector2(0.038, 0.228), Vector2(0.020, 0.252), Vector2(0.018, 0.290),
			Vector2(0.023, 0.296), Vector2(0.023, 0.305),
		], 8, Vector3.ZERO, true, true)
		b.lathe("linen", Vector3.ZERO, [
			Vector2(0.049, 0.060), Vector2(0.050, 0.062), Vector2(0.050, 0.125), Vector2(0.049, 0.127),
		], 8, Vector3.ZERO, false, false)
	else:
		# Низкая: приземистая и широкая.
		b.lathe(key, Vector3.ZERO, [
			Vector2(0.055, 0.0), Vector2(0.058, 0.010), Vector2(0.058, 0.112),
			Vector2(0.046, 0.142), Vector2(0.024, 0.162), Vector2(0.022, 0.196),
			Vector2(0.028, 0.202), Vector2(0.028, 0.212),
		], 8, Vector3.ZERO, true, true)
		b.lathe("linen", Vector3.ZERO, [
			Vector2(0.059, 0.032), Vector2(0.060, 0.034), Vector2(0.060, 0.078), Vector2(0.059, 0.080),
		], 8, Vector3.ZERO, false, false)
	return KvassModels._finish(b, "PackBottleTall" if tall else "PackBottleShort")


func _make_undo_button() -> Node3D:
	var b := KvassModels.Builder.new()
	b.box("dark", Vector3(0.0, 0.015, 0.0), Vector3(0.14, 0.03, 0.11))
	b.box("red", Vector3(0.0, 0.05, 0.0), Vector3(0.11, 0.04, 0.08))
	b.box("linen", Vector3(0.0, 0.073, 0.0), Vector3(0.07, 0.006, 0.03))
	return KvassModels._finish(b, "PackUndoButton")


# ---------------------------------------------------------------------------
# Цели прицела и ввод: ЛКМ/Q — поставить/вернуть, ПКМ/X/Backspace — вернуть
# ---------------------------------------------------------------------------

func _slot_local(index: int) -> Vector3:
	return Vector3(float(COL_X[index % COLS]), BOTTLE_BASE_Y,
		float(ROW_Z[int(float(index) / float(COLS))]))


## Центр слота в локальных координатах станка (цель прицела, снаружи для тестов).
func slot_target_local(index: int) -> Vector3:
	return _crate_pos + Vector3(float(COL_X[index % COLS]), SLOT_TARGET_Y,
		float(ROW_Z[int(float(index) / float(COLS))]))


func undo_target_local() -> Vector3:
	return _crate_pos + UNDO_LOCAL + UNDO_TARGET_OFFSET


func _update_targets() -> void:
	for i in DOZEN:
		_set_target("slot_%d" % i, slot_target_local(i), SLOT_RADIUS,
			not _finished and not _placed.has(i))
	_set_target("undo", undo_target_local(), UNDO_RADIUS, not _finished)


func _slot_index(id: String) -> int:
	if not id.begins_with("slot_"):
		return -1
	var idx := int(id.substr(5))
	return idx if idx >= 0 and idx < DOZEN else -1


func _unhandled_input(event: InputEvent) -> void:
	if is_open() and not _finished and event is InputEventKey:
		var key := event as InputEventKey
		var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
		if code == KEY_BACKSPACE and key.pressed and not key.echo:
			_undo()
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)


func _on_primary_pressed() -> void:
	if _finished or not is_player_near():
		return
	if aimed_id == "undo":
		_undo()
		return
	var slot := _slot_index(aimed_id)
	if slot >= 0 and not _placed.has(slot):
		_place(slot)


func _on_secondary_pressed() -> void:
	if _finished:
		return
	_undo()


# ---------------------------------------------------------------------------
# Ход игры (правила 1:1 со старой 2D-версией)
# ---------------------------------------------------------------------------

func _place(slot: int) -> void:
	if _finished or slot < 0 or slot >= DOZEN or _placed.has(slot) or _crate_root == null:
		return
	_notice = ""
	var tall := _hand_tall()
	var node := _make_bottle(tall)
	_crate_root.add_child(node, true)
	node.position = HAND_LOCAL
	_anims.append({"node": node, "from": HAND_LOCAL, "to": _slot_local(slot),
		"t": 0.0, "dur": PLACE_TIME})
	_slot_nodes[slot] = node
	_placed.append(slot)
	_update_targets()
	if _placed.size() >= DOZEN:
		_complete()
		return
	_refresh_hand()
	_refresh_pads()


func _undo() -> void:
	if _finished:
		return
	_undo_pulse = 1.0
	if _placed.is_empty():
		_notice = "Ящик пуст — возвращать нечего"
		return
	_notice = ""
	var slot: int = _placed.pop_back()
	var node: Variant = _slot_nodes[slot]
	_slot_nodes[slot] = null
	if node != null and is_instance_valid(node):
		_remove_anim(node as Node3D)
		(node as Node3D).queue_free()
	_update_targets()
	_refresh_hand()
	_refresh_pads()


func _complete() -> void:
	if _finished:
		return
	_finished = true
	_refresh_hand()
	_update_targets()
	_refresh_pads()
	var quality := snappedf(_quality(), 0.01)
	finish_game({"value": "ok", "quality": quality})


## Среднее совпадение уложенных бутылок с их рядами (0..1).
func _quality() -> float:
	if _placed.is_empty():
		return 0.0
	var total := 0.0
	for i in _placed.size():
		total += _slot_score(_placed[i], _queue[i])
	return total / float(_placed.size())


func _slot_score(slot: int, tall: bool) -> float:
	var row := floori(float(slot) / float(COLS))
	var middle := row == ROWS / 2
	return MATCH_SCORE if middle == tall else MISS_SCORE


func _hand_tall() -> bool:
	return _queue[_placed.size()] if _placed.size() < DOZEN else false


func _timeout_result() -> Dictionary:
	return {"value": "ok", "quality": 0.0}


func _explosion_origin_local() -> Vector3:
	return _crate_pos + Vector3(0.0, 0.15, 0.0)


## Как база, но визуал поломки (перекос/гарь/дым) — только у станка: пикап
## не ломаем, у него взрыв лишь отменяет упаковку (broken → _on_packing_cancelled).
func explode(reason: String = "explode") -> void:
	if _done or not is_open():
		return
	_done = true
	if station != null and is_instance_valid(station):
		if station.has_method("is_broken"):
			apply_broken_visual(station, true)
		play_explosion(station, _explosion_origin_local())
	break_off({"reason": reason, "station_id": station_id})


# ---------------------------------------------------------------------------
# Логика процесса и анимация
# ---------------------------------------------------------------------------

func _tick(delta: float) -> void:
	_time += delta
	_animate(delta)
	if _finished:
		return
	# Вдали от ящика плохое качество (<20%) рвёт процесс взрывом; у ящика — нет.
	if not is_player_near() and _quality() < MIN_SAFE_QUALITY:
		explode("quality")


func _animate(delta: float) -> void:
	if _hand_node != null and is_instance_valid(_hand_node):
		_hand_node.position = HAND_LOCAL + Vector3(0.0, sin(_time * 2.4) * 0.012, 0.0)
		_hand_node.rotation.y = sin(_time * 1.3) * 0.3
	_undo_pulse = maxf(_undo_pulse - delta * 5.0, 0.0)
	if _undo_node != null and is_instance_valid(_undo_node):
		_undo_node.position = UNDO_LOCAL + Vector3(0.0, -0.022 * sin(_undo_pulse * PI), 0.0)
	for i in range(_anims.size() - 1, -1, -1):
		var fly: Dictionary = _anims[i]
		var node := fly["node"] as Node3D
		if node == null or not is_instance_valid(node):
			_anims.remove_at(i)
			continue
		fly["t"] = float(fly["t"]) + delta / float(fly["dur"])
		var t := clampf(float(fly["t"]), 0.0, 1.0)
		var k := t * t * (3.0 - 2.0 * t)
		var from: Vector3 = fly["from"]
		var to: Vector3 = fly["to"]
		node.position = from.lerp(to, k) + Vector3(0.0, sin(t * PI) * 0.16, 0.0)
		if t >= 1.0:
			node.position = to
			_anims.remove_at(i)
	if aimed_id != _last_aimed:
		_last_aimed = aimed_id
		_refresh_pads()


func _remove_anim(node: Node3D) -> void:
	for i in range(_anims.size() - 1, -1, -1):
		if _anims[i]["node"] == node:
			_anims.remove_at(i)


## Бутылка «в руках»: левитирует слева над ящиком, пока ящик не полон.
func _refresh_hand() -> void:
	if _hand_node != null and is_instance_valid(_hand_node):
		_hand_node.queue_free()
	_hand_node = null
	if _finished or _placed.size() >= DOZEN or _crate_root == null:
		return
	_hand_node = _make_bottle(_hand_tall())
	_crate_root.add_child(_hand_node, true)
	_hand_node.position = HAND_LOCAL


func _refresh_pads() -> void:
	var tall := _hand_tall()
	var aimed_slot := _slot_index(aimed_id)
	for i in mini(_slot_pads.size(), DOZEN):
		var pad := _slot_pads[i]
		if pad == null or not is_instance_valid(pad):
			continue
		var occupied := _placed.has(i)
		pad.visible = not occupied
		if occupied:
			continue
		var fit := not _finished and _placed.size() < DOZEN and _slot_score(i, tall) >= MATCH_SCORE
		if i == aimed_slot:
			pad.material_override = _mat_pad_aim
		elif fit:
			pad.material_override = _mat_pad_fit
		else:
			pad.material_override = _mat_pad_dim


# ---------------------------------------------------------------------------
# Подсказки, HUD, бирка, live-отладка
# ---------------------------------------------------------------------------

func prompt_text() -> String:
	if aimed_id == "undo":
		return "[ЛКМ/Q] Вернуть последнюю бутылку" if not _placed.is_empty() else "Возвращать нечего"
	var slot := _slot_index(aimed_id)
	if slot >= 0:
		if _placed.has(slot):
			return "Слот %d занят" % (slot + 1)
		var tall := _hand_tall()
		return "[ЛКМ/Q] Поставить %s в слот %d (%s)" % [
			"высокую" if tall else "низкую", slot + 1, "средний ряд" if tall else "край"]
	if not _placed.is_empty():
		return "Уложено %d из %d · [ПКМ/X/Backspace] вернуть · Esc у ящика — отмена" % [
			_placed.size(), DOZEN]
	return "Целься в слот ящика и [ЛКМ/Q] — поставить бутылку · Esc у ящика — отмена"


func _status_text() -> String:
	if _finished:
		return "Ящик собран! Качество %d%%" % int(round(snappedf(_quality(), 0.01) * 100.0))
	if not _notice.is_empty():
		return _notice
	if _placed.is_empty():
		return "Уложено 0 из %d · начни с бутылки в руках" % DOZEN
	return "Уложено %d из %d · качество %d%%" % [
		_placed.size(), DOZEN, int(round(_quality() * 100.0))]


func _fill_hud(state: Dictionary) -> void:
	var q := _quality()
	state["title"] = "Упаковка дюжины"
	state["status"] = _status_text()
	state["hint"] = "Высокая — в средний ряд, низкая — к краям · ПКМ/X/Backspace — вернуть · Esc у ящика — отмена"
	state["bars"] = [
		{"label": "УЛОЖЕНО", "text": "%d из %d" % [_placed.size(), DOZEN],
			"value": float(_placed.size()) / float(DOZEN), "color": COL_WARM},
		{"label": "КАЧЕСТВО", "text": "%d%%" % int(round(q * 100.0)), "value": q,
			"color": COL_GOOD if q >= 0.8 else (COL_WARM if q >= MIN_SAFE_QUALITY else COL_HOT)},
	]


func pin_state() -> Dictionary:
	var anchor := Vector3.ZERO
	if station != null and is_instance_valid(station):
		anchor = station.to_global(_crate_pos + Vector3(0.0, PIN_HEIGHT, 0.0))
	var q := _quality()
	var col := COL_GOOD if q >= 0.8 else COL_WARM
	if _finished:
		col = COL_GOOD
	return {
		"text": "Упаковка дюжины · %d с" % int(ceil(time_left)),
		"text2": "Уложено %d из %d · качество %d%%" % [
			_placed.size(), DOZEN, int(round(q * 100.0))],
		"anchor": anchor,
		"color": col,
		"visible": true,
	}


func _debug_extra() -> Dictionary:
	return {
		"placed": _placed.size(),
		"quality": snappedf(_quality(), 0.001),
		"hand_tall": _hand_tall(),
		"placed_slots": _placed.duplicate(),
	}
