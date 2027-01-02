class_name OvenStation
extends StationInteractable
## Печь и сухари (этап 2). 1 rye_grain -> мини-игра обжарки -> 1 rye_rusk.
##
## Мини-игра «Выпечка» (ui/minigames/baking_minigame.gd): подкидывай поленья,
## следи за шкалой обжарки и доставай сухари в золоте (45–75%). Три режима —
## сырые (under) / золотистые (ok) / подгоревшие (over).
## Режим уходит в WorldState.batch_quality["roast"] и потом влияет на цену
## бутылки в лавке (светлая дешевле, средняя — база).
##
## Фаза 2.2: скрафченная «Сухарорезка» (machine_id = bread_cutter) режет хлеб
## ровными ломтями, поэтому из той же партии выходит на один сухарь больше.
## Обжарку по-прежнему выбирает игрок — автоматизация ускоряет, но не решает.

const BakingScript := preload("res://ui/minigames/baking_minigame.gd")
const HutorScript := preload("res://core/hutor.gd")

const GRAIN := "rye_grain"
const RUSKS := "rye_rusks"
const GRAIN_COST := 1
const RUSKS_OUT := 1

## Фаза 2.2: автоматизация нарезки. Станок собирается на верстаке.
const BREAD_CUTTER := "bread_cutter"
## Лишний сухарь с партии: ровная машинная нарезка без обрезков.
const CUTTER_BONUS := 1

const ROAST_NAMES := {
	"light": "светлая",
	"medium": "средняя",
	"dark": "тёмная",
}

## value мини-игры -> режим обжарки. Старые light/medium/dark проходят как есть.
const RESULT_ROAST := {
	"under": "light",
	"ok": "medium",
	"over": "dark",
}

## Поломка печи из-за перегрева/взрыва 3D-процесса (не шторм): чинится
## 1 доской и 1 тканью. Хранится в payload станка рядом с broken.
const BREAKDOWN_COST := {"boards": 1, "cloth": 1}
const BREAKDOWN_REASON := "burnout"

var _upgrade_visual: Node3D


func _ready() -> void:
	super._ready()
	# Готовая low-poly печь из KvassModels: основание на y = 0, лицом в +Z.
	add_child(KvassModels.build_oven())
	_add_flue_and_smoke()
	_setup_upgrade_visual()
	EventBus.game_loaded.connect(_refresh_broken_visual)
	EventBus.station_changed.connect(_on_station_changed)
	_refresh_broken_visual()


## Труба печи в модели заканчивается на 2.3 м — под навесом мастерской. Добавляем
## короткую вытяжку сквозь навес и выпускаем дымок над крышей: иначе он бился бы
## в потолок и «просачивался» через скат.
func _add_flue_and_smoke() -> void:
	const FLUE_BOTTOM := 2.20
	const FLUE_TOP := 3.02
	var offset := Vector3(-0.20, 0.0, -0.28)   # колпак трубы в модели печи

	var pipe := MeshInstance3D.new()
	pipe.name = "Flue"
	pipe.mesh = _flue_mesh(FLUE_TOP - FLUE_BOTTOM)
	pipe.position = offset + Vector3(0.0, (FLUE_TOP + FLUE_BOTTOM) * 0.5, 0.0)
	pipe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pipe)

	var smoke := AmbientFx.smoke(12)
	smoke.position = offset + Vector3(0.0, FLUE_TOP + 0.06, 0.0)
	add_child(smoke)


func _flue_mesh(height: float) -> Mesh:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.37, 0.34, 0.32)   # закопчённый кирпич
	material.roughness = 0.95
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.30, height, 0.30)
	mesh.material = material
	return mesh


func get_prompt(_player: Node) -> String:
	if _minigame is Minigame3DBase and _minigame.is_open():
		return (_minigame as Minigame3DBase).prompt_text()
	if is_broken():
		return repair_prompt()
	if not has_input(GRAIN, GRAIN_COST):
		return "[E] Нужно зерно: %d (в руках или рядом)" % GRAIN_COST
	return super.get_prompt(_player)


## Печь сломана именно перегревом/взрывом процесса (ремонт: доска + ткань).
func is_burnout_broken() -> bool:
	if not is_broken() or not Ids.is_valid_id(station_id):
		return false
	var payload: Variant = WorldState.get_station(station_id).get("payload", {})
	return payload is Dictionary and String((payload as Dictionary).get("broken_reason", "")) == BREAKDOWN_REASON


func repair_cost_text() -> String:
	if is_burnout_broken():
		return "1 доска, 1 ткань"
	return super.repair_cost_text()


func repair_prompt() -> String:
	if is_burnout_broken():
		var missing := StoryQuestsScript.missing_text(_item_tree(), _item_origin(), BREAKDOWN_COST)
		if missing.is_empty():
			return "[E] Починить печь — 1 доска, 1 ткань"
		return "[E] Починить печь (нужно: %s)" % missing
	return super.repair_prompt()


func repair_broken() -> bool:
	if is_burnout_broken():
		if not StoryQuestsScript.consume_items(_item_tree(), _item_origin(), BREAKDOWN_COST):
			EventBus.notification.emit("Для починки печи не хватает: %s" % StoryQuestsScript.missing_text(
				_item_tree(), _item_origin(), BREAKDOWN_COST))
			return false
		WorldState.apply_intent({
			"action": "set_station",
			"station_id": station_id,
			"data": {"payload": {"broken": false, "broken_reason": ""}},
		})
		EventBus.notification.emit("Печь починена.")
		StoryQuestsScript.check_storm_done()
		return true
	return super.repair_broken()


## Процесс сорван взрывом: сырьё сгорает, печь ломается до ремонта доской и тканью.
func _on_process_broken(_info: Dictionary) -> void:
	take_input(GRAIN, GRAIN_COST)
	WorldState.apply_intent({
		"action": "set_station",
		"station_id": station_id,
		"data": {"payload": {"broken": true, "broken_reason": BREAKDOWN_REASON}},
	})
	EventBus.notification.emit("Печь сломалась! Починить: 1 доска, 1 ткань")


func _on_station_changed(id: String) -> void:
	if id == station_id:
		_refresh_broken_visual()


func _refresh_broken_visual() -> void:
	Minigame3DBase.apply_broken_visual(self, is_broken())


func world_pin_anchor() -> Vector3:
	return to_global(Vector3(0.0, 2.35, 0.55))


func _build_minigame(_player: Node) -> MinigameBase:
	if not has_input(GRAIN, GRAIN_COST):
		EventBus.notification.emit("Нужно зерно: %d (в руках или рядом)" % GRAIN_COST)
		return null
	return BakingScript.new()


func _make_context(player: Node) -> Dictionary:
	var ctx := super._make_context(player)
	ctx["title"] = "Выпечка сухарей"
	ctx["station_name"] = station_name
	ctx["hint"] = "[E] Печь: поленья в топку, кочергой сбивай жар. Сухари — в тепле 30–72%."
	ctx["time_limit"] = BakingScript.TIME_LIMIT
	return ctx


func _apply_minigame_result(result: Dictionary) -> void:
	var value := String(result.get("value", "medium"))
	roast(String(RESULT_ROAST.get(value, value)))


## Публичная логика (её же дёргает test_step3, минуя UI).
func roast(roast_mode: String) -> bool:
	if not consume_item(GRAIN, GRAIN_COST):
		EventBus.notification.emit("Нужно зерно: %d (в руках или рядом)" % GRAIN_COST)
		return false
	var mode := roast_mode if ROAST_NAMES.has(roast_mode) else "medium"
	WorldState.batch_quality["roast"] = mode
	var tier_gain := tier_bonus()
	var out := RUSKS_OUT + (CUTTER_BONUS if has_bread_cutter() else 0) + tier_gain
	WorldState.apply_intent({
		"action": "set_station",
		"station_id": station_id,
		"data": {"state": "done", "payload": {"roast": mode, "rusks": out}},
	})
	# Сухари — физически: в руки, в тачку или кучкой у печи.
	give_output(RUSKS, out)
	var tail := ""
	if has_bread_cutter():
		tail += " — сухарорезка дала +%d" % CUTTER_BONUS
	if tier_gain > 0:
		tail += " — печь тира %d дала ещё +%d" % [upgrade_tier(), tier_gain]
	EventBus.notification.emit("Сухари готовы: обжарка %s%s" % [ROAST_NAMES[mode], tail])
	HutorScript.note_use("oven")
	if has_bread_cutter():
		HutorScript.note_use("cutter")
	return true


## true — «Сухарорезка» скрафчена на верстаке (Фаза 2.2).
func has_bread_cutter() -> bool:
	return (WorldState.machines_built as Array).has(BREAD_CUTTER)


# ---------------------------------------------------------------------------
# Визуал апгрейда
# ---------------------------------------------------------------------------

func _setup_upgrade_visual() -> void:
	_upgrade_visual = _build_upgrade_visual()
	add_child(_upgrade_visual)
	_refresh_upgrade_visual()
	EventBus.machine_crafted.connect(_on_machine_crafted)
	EventBus.game_loaded.connect(_refresh_upgrade_visual)


func _refresh_upgrade_visual() -> void:
	_upgrade_visual.visible = has_bread_cutter()


func _on_machine_crafted(machine_id: String) -> void:
	if machine_id == BREAD_CUTTER:
		_refresh_upgrade_visual()


## Сухарорезка: дубовый столик с точеными ножками, проножками, царгами и нагелями,
## нижняя полка с корзиной, буханками и мешочком муки; разделочный щит из реек с
## торцевыми планками и желобком; чугунная стойка с шарниром, латунной шестернёй,
## храповиком с собачкой и кривошипом; рычаг-гильотина с направляющими, обухом,
## заклёпками, предохранителем и точёной рукоятью; буханка с надрезами и мукой,
## двухцветные ломти с корочкой и крошки.
func _build_upgrade_visual() -> Node3D:
	var b := KvassModels.Builder.new()
	var at := Vector3(-0.72, 0.0, 0.90)
	# Столик: фигурные точёные ножки с пояском и капителью.
	for x: float in [-0.245, 0.245]:
		for z: float in [-0.125, 0.125]:
			b.lathe("dark", at + Vector3(x, 0.0, z), [Vector2(0.042, 0.0),
				Vector2(0.042, 0.028), Vector2(0.035, 0.044), Vector2(0.031, 0.070),
				Vector2(0.040, 0.098), Vector2(0.030, 0.125), Vector2(0.027, 0.200),
				Vector2(0.031, 0.265), Vector2(0.041, 0.300), Vector2(0.041, 0.326),
				Vector2(0.029, 0.352), Vector2(0.026, 0.450), Vector2(0.031, 0.505),
				Vector2(0.025, 0.540), Vector2(0.027, 0.590), Vector2(0.036, 0.622),
				Vector2(0.042, 0.640), Vector2(0.042, 0.660)], 14, Vector3.ZERO, true, false)
	# Царги под столешницей.
	for z: float in [-0.125, 0.125]:
		b.box("oak", at + Vector3(0.0, 0.635, z), Vector3(0.50, 0.050, 0.028))
	for x: float in [-0.245, 0.245]:
		b.box("oak", at + Vector3(x, 0.635, 0.0), Vector3(0.028, 0.050, 0.26))
		b.box("oak", at + Vector3(x, 0.170, 0.0), Vector3(0.028, 0.030, 0.26))
	# Точёные продольные проножки между передними и задними ножками.
	for x: float in [-0.245, 0.245]:
		b.lathe("dark", at + Vector3(x, 0.105, -0.125), [Vector2(0.015, 0.0),
			Vector2(0.022, 0.030), Vector2(0.015, 0.060), Vector2(0.013, 0.125),
			Vector2(0.022, 0.190), Vector2(0.015, 0.220), Vector2(0.022, 0.250)],
			10, Vector3(90.0, 0.0, 0.0), false, false)
	# Нагели в узлах царг и проножек.
	for x: float in [-0.245, 0.245]:
		for z: float in [-0.125, 0.125]:
			b.cyl("oak_dark", at + Vector3(x + signf(x) * 0.016, 0.635, z),
				0.008, 0.008, 0.012, 6, Vector3(0.0, 0.0, 90.0))
			b.cyl("oak_dark", at + Vector3(x + signf(x) * 0.016, 0.170, z),
				0.007, 0.007, 0.012, 6, Vector3(0.0, 0.0, 90.0))
	for z: float in [-0.125, 0.125]:
		for x: float in [-0.170, 0.170]:
			b.cyl("oak_dark", at + Vector3(x, 0.635, z + signf(z) * 0.016),
				0.008, 0.008, 0.012, 6, Vector3(90.0, 0.0, 0.0))
	# Нижняя полка из трёх досок с передним бортиком.
	for i in 3:
		b.box("pine", at + Vector3(0.0, 0.195, -0.082 + 0.082 * float(i)),
			Vector3(0.44, 0.020, 0.078))
	b.box("oak", at + Vector3(0.0, 0.207, 0.125), Vector3(0.44, 0.026, 0.012))
	# Столешница из трёх дубовых досок с торцевыми планками (верх на y = 0.705).
	for i in 3:
		b.box("oak", at + Vector3(0.0, 0.6825, -0.119 + 0.119 * float(i)),
			Vector3(0.62, 0.045, 0.116))
	for x: float in [-0.310, 0.310]:
		b.box("oak_dark", at + Vector3(x, 0.6825, 0.0), Vector3(0.016, 0.048, 0.356))
	# Разделочный щит из пяти реек (верх на y = 0.731), торцевые рейки и желобок.
	for i in 5:
		b.box("oak" if i % 2 == 0 else "pine", at + Vector3(-0.184 + 0.092 * float(i), 0.718, 0.0),
			Vector3(0.090, 0.026, 0.270))
	for x: float in [-0.230, 0.230]:
		b.box("oak_dark", at + Vector3(x, 0.720, 0.0), Vector3(0.020, 0.030, 0.278))
		b.cyl("brass", at + Vector3(x, 0.720, 0.090), 0.006, 0.006, 0.010, 6, Vector3(90.0, 0.0, 0.0))
		b.cyl("brass", at + Vector3(x, 0.720, -0.090), 0.006, 0.006, 0.010, 6, Vector3(90.0, 0.0, 0.0))
	for x: float in [-0.188, 0.188]:
		b.box("dark", at + Vector3(x, 0.7315, 0.0), Vector3(0.008, 0.004, 0.200))
	for z: float in [-0.100, 0.100]:
		b.box("dark", at + Vector3(0.0, 0.7315, z), Vector3(0.384, 0.004, 0.008))
	# Чугунная подошва на столешнице с болтами, стойка с косынкой и проушины шарнира.
	var hx := -0.266
	var hy := 0.930
	b.box("iron", at + Vector3(hx, 0.711, 0.0), Vector3(0.070, 0.012, 0.180))
	for sx: float in [-0.024, 0.024]:
		for z: float in [-0.074, 0.074]:
			b.cyl("brass", at + Vector3(hx + sx, 0.721, z), 0.009, 0.009, 0.010, 6)
	b.box("iron", at + Vector3(hx - 0.034, 0.774, 0.0), Vector3(0.014, 0.125, 0.070),
		Vector3(0.0, 0.0, -34.0))
	b.cyl("brass", at + Vector3(hx - 0.052, 0.735, 0.0), 0.007, 0.007, 0.078, 6, Vector3(90.0, 0.0, 0.0))
	b.lathe("iron", at + Vector3(hx, 0.717, 0.0), [Vector2(0.036, 0.0), Vector2(0.036, 0.010),
		Vector2(0.026, 0.018), Vector2(0.023, 0.190), Vector2(0.027, 0.214),
		Vector2(0.034, 0.220), Vector2(0.034, 0.232)], 16, Vector3.ZERO, true, false)
	var hinge := at + Vector3(hx, hy, 0.0)
	for z: float in [-0.034, 0.034]:
		b.box("iron", hinge + Vector3(0.0, -0.005, z), Vector3(0.050, 0.075, 0.018))
		b.cyl("brass", hinge + Vector3(0.0, 0.0, z * 1.30), 0.021, 0.021, 0.012, 12, Vector3(90.0, 0.0, 0.0))
	b.cyl("brass", hinge, 0.016, 0.016, 0.112, 14, Vector3(90.0, 0.0, 0.0))
	b.ball("brass", hinge + Vector3(0.0, 0.0, -0.056), Vector3(0.018, 0.018, 0.012), 10, 4, false)
	# Латунная шестерня на оси шарнира (спереди) с чугунной ступицей.
	b.cyl("iron", hinge + Vector3(0.0, 0.0, 0.048), 0.022, 0.022, 0.036, 14, Vector3(90.0, 0.0, 0.0))
	_upgrade_gear(b, "brass", hinge + Vector3(0.0, 0.0, 0.065), 0.046, 0.011, 0.020, 16)
	b.ball("steel", hinge + Vector3(0.0, 0.0, 0.076), Vector3(0.012, 0.012, 0.008), 10, 4, false)
	# Храповик сзади: зубчатое колесо, собачка на шарнире-кронштейне и пружина.
	_upgrade_gear(b, "steel", hinge + Vector3(0.0, 0.0, -0.060), 0.028, 0.009, 0.012, 10)
	b.box("iron", hinge + Vector3(-0.052, 0.020, -0.056), Vector3(0.018, 0.032, 0.030))
	b.box("iron", hinge + Vector3(-0.040, 0.004, -0.062), Vector3(0.052, 0.014, 0.012),
		Vector3(0.0, 0.0, -50.0))
	b.ball("brass", hinge + Vector3(-0.052, 0.020, -0.074), Vector3(0.010, 0.010, 0.008), 8, 4, false)
	b.box("brass", hinge + Vector3(-0.036, 0.036, -0.066), Vector3(0.040, 0.006, 0.006),
		Vector3(0.0, 0.0, -22.0))
	# Рукоять-кривошип на переднем торце оси шестерни с точёной деревянной ручкой.
	var crank_a := deg_to_rad(-120.0)
	var crank_end := hinge + Vector3(cos(crank_a) * 0.070, sin(crank_a) * 0.070, 0.086)
	b.box("iron", (hinge + Vector3(0.0, 0.0, 0.086) + crank_end) * 0.5,
		Vector3(0.022, 0.086, 0.012), Vector3(0.0, 0.0, 150.0))
	b.ball("brass", hinge + Vector3(0.0, 0.0, 0.086), Vector3(0.016, 0.016, 0.010), 10, 4, false)
	b.cyl("brass", crank_end + Vector3(0.0, 0.0, 0.004), 0.018, 0.018, 0.014, 10, Vector3(90.0, 0.0, 0.0))
	b.lathe("oak", crank_end + Vector3(0.0, 0.0, 0.010), [Vector2(0.012, 0.0),
		Vector2(0.018, 0.008), Vector2(0.021, 0.030), Vector2(0.018, 0.060),
		Vector2(0.012, 0.076), Vector2(0.016, 0.094), Vector2(0.012, 0.104)],
		12, Vector3(90.0, 0.0, 0.0), true, true)
	# Рычаг (угол 22°): балка, направляющие штанги, обух, гильотина.
	var dir := Vector3(cos(deg_to_rad(22.0)), sin(deg_to_rad(22.0)), 0.0)
	var perp := Vector3(dir.y, -dir.x, 0.0)
	b.box("iron", hinge + dir * 0.230, Vector3(0.460, 0.050, 0.026), Vector3(0.0, 0.0, 22.0))
	for z: float in [-0.054, 0.054]:
		b.cyl("steel", hinge + dir * 0.240 + perp * 0.036 + Vector3(0.0, 0.0, z),
			0.008, 0.008, 0.300, 8, Vector3(0.0, 0.0, -68.0))
	for s: float in [0.085, 0.395]:
		b.box("iron", hinge + dir * s + perp * 0.036, Vector3(0.034, 0.070, 0.138),
			Vector3(0.0, 0.0, 22.0))
	b.box("steel", hinge + dir * 0.250 + perp * 0.066, Vector3(0.330, 0.085, 0.010),
		Vector3(0.0, 0.0, 22.0))
	b.box("steel", hinge + dir * 0.250 + perp * 0.112, Vector3(0.330, 0.016, 0.004),
		Vector3(0.0, 0.0, 22.0))
	b.box("iron", hinge + dir * 0.250 + perp * 0.034, Vector3(0.340, 0.022, 0.026),
		Vector3(0.0, 0.0, 22.0))
	for s: float in [0.105, 0.200, 0.295, 0.390]:
		b.ball("brass", hinge + dir * s + perp * 0.034 + Vector3(0.0, 0.0, 0.014),
			Vector3(0.006, 0.006, 0.006), 8, 4, false)
	# Предохранитель: дубовый башмак на режущей кромке и защёлка у шарнира.
	b.box("oak_dark", hinge + dir * 0.250 + perp * 0.128, Vector3(0.270, 0.022, 0.024),
		Vector3(0.0, 0.0, 22.0))
	for s: float in [0.140, 0.360]:
		b.box("brass", hinge + dir * s + perp * 0.118, Vector3(0.016, 0.036, 0.032),
			Vector3(0.0, 0.0, 22.0))
	b.tube("iron", [hinge + Vector3(-0.020, 0.040, 0.046), hinge + dir * 0.040 + Vector3(0.0, 0.030, 0.046),
		hinge + dir * 0.085 + Vector3(0.0, 0.016, 0.046)], 0.006, 6)
	b.ball("brass", hinge + dir * 0.085 + Vector3(0.0, 0.016, 0.056), Vector3(0.012, 0.012, 0.010), 8, 4, false)
	# Деревянная рукоять с латунной обоймой и навершием на конце рычага.
	b.cyl("brass", hinge + dir * 0.445, 0.024, 0.024, 0.034, 14, Vector3(0.0, 0.0, -68.0))
	b.lathe("oak", hinge + dir * 0.440, [Vector2(0.024, 0.0), Vector2(0.030, 0.008),
		Vector2(0.034, 0.040), Vector2(0.031, 0.082), Vector2(0.024, 0.112),
		Vector2(0.030, 0.126), Vector2(0.022, 0.148), Vector2(0.010, 0.156)],
		14, Vector3(0.0, 0.0, -68.0), true, true)
	b.cyl("brass", hinge + dir * 0.580, 0.016, 0.016, 0.014, 10, Vector3(0.0, 0.0, -68.0))
	# Круглая буханка с надрезами и присыпкой мукой.
	var loaf := at + Vector3(-0.085, 0.787, 0.0)
	b.ball("bread", loaf, Vector3(0.082, 0.056, 0.056), 20, 10, false)
	for i in 3:
		b.box("oak_dark", loaf + Vector3(-0.036 + 0.036 * float(i), 0.050, 0.0),
			Vector3(0.009, 0.010, 0.066), Vector3(0.0, -35.0 + 35.0 * float(i), 0.0))
	for i in 6:
		var fa := TAU * float(i) / 6.0
		b.ball("paper", loaf + Vector3(cos(fa) * 0.040, 0.050 - absf(sin(fa)) * 0.012, sin(fa) * 0.026),
			Vector3(0.016, 0.004, 0.012), 6, 3, false)
	# Четыре ломтя: корка (bread) и светлый срез (linen), плюс крошки на щите.
	for i in 4:
		var sz := 0.020 + 0.012 * float(i % 2)
		var slice_center := at + Vector3(0.055 + 0.040 * float(i), 0.786, sz)
		b.ball("bread", slice_center, Vector3(0.011, 0.054, 0.046), 14, 7, false)
		b.ball("linen", slice_center, Vector3(0.0125, 0.047, 0.039), 14, 7, false)
	for i in 9:
		var ca := float(i) * 2.1
		b.ball("bread", at + Vector3(0.045 + 0.028 * float(i % 5) + cos(ca) * 0.02,
			0.7345, 0.055 * sin(ca)), Vector3(0.006, 0.004, 0.005), 5, 3, false)
	# Полка: корзина с буханками и мешочек муки.
	_upgrade_basket(b, "oak_light", at + Vector3(0.125, 0.205, 0.0))
	_upgrade_sack(b, at + Vector3(-0.130, 0.205, -0.010), 0.92)
	return KvassModels._finish(b, "UpgradeVisual")


## Плетёная корзина с двумя буханками на нижней полке (стоит на origin.y).
func _upgrade_basket(b: KvassModels.Builder, key: String, origin: Vector3) -> void:
	b.lathe(key, origin, [Vector2(0.062, 0.0), Vector2(0.082, 0.012), Vector2(0.090, 0.045),
		Vector2(0.086, 0.080), Vector2(0.078, 0.086), Vector2(0.074, 0.080),
		Vector2(0.078, 0.045), Vector2(0.058, 0.012)], 14, Vector3.ZERO, true, false)
	for hy: float in [0.026, 0.060]:
		b.lathe("oak_dark", origin + Vector3(0.0, hy, 0.0), [Vector2(0.085, 0.0),
			Vector2(0.091, 0.006), Vector2(0.085, 0.012)], 14, Vector3.ZERO, false, false)
	for i in 8:
		var a := TAU * float(i) / 8.0
		b.box("oak_dark", origin + Vector3(sin(a) * 0.084, 0.045, cos(a) * 0.084),
			Vector3(0.010, 0.072, 0.010), Vector3(0.0, rad_to_deg(a), 0.0))
	b.tube("oak_dark", [origin + Vector3(-0.080, 0.074, 0.0), origin + Vector3(-0.052, 0.112, 0.0),
		origin + Vector3(0.052, 0.112, 0.0), origin + Vector3(0.080, 0.074, 0.0)], 0.008, 6)
	b.ball("bread", origin + Vector3(-0.026, 0.078, 0.004), Vector3(0.046, 0.030, 0.038), 12, 6, false)
	b.ball("bread", origin + Vector3(0.036, 0.074, -0.006), Vector3(0.040, 0.028, 0.034), 12, 6, false)


## Мешочек муки с перевязкой и присыпкой (стоит на origin.y).
func _upgrade_sack(b: KvassModels.Builder, origin: Vector3, scale: float) -> void:
	b.lathe("linen", origin, [Vector2(0.050 * scale, 0.0), Vector2(0.064 * scale, 0.020),
		Vector2(0.066 * scale, 0.066), Vector2(0.052 * scale, 0.096),
		Vector2(0.024 * scale, 0.110)], 10, Vector3.ZERO, true, false)
	b.lathe("leather", origin + Vector3(0.0, 0.102, 0.0), [Vector2(0.020, 0.0),
		Vector2(0.030, 0.008), Vector2(0.020, 0.016)], 10, Vector3.ZERO, false, false)
	b.lathe("linen", origin + Vector3(0.0, 0.114, 0.0), [Vector2(0.018, 0.0),
		Vector2(0.034, 0.018), Vector2(0.022, 0.032)], 10, Vector3.ZERO, true, false)
	b.ball("paper", origin + Vector3(0.004, 0.146, 0.0), Vector3(0.022, 0.012, 0.022), 8, 4, false)
	b.box("paper", origin + Vector3(0.0, 0.050, 0.060 * scale), Vector3(0.060, 0.034, 0.008))
	b.box("red", origin + Vector3(0.0, 0.050, 0.065 * scale), Vector3(0.036, 0.008, 0.004))


## Зубчатое колесо в плоскости XY (ось Z): root_r — радиус впадин, tooth_h —
## высота зуба, thick — толщина, teeth — число зубьев.
func _upgrade_gear(b: KvassModels.Builder, key: String, center: Vector3, root_r: float,
		tooth_h: float, thick: float, teeth: int) -> void:
	var ring: Array[Vector3] = []
	var step := TAU / float(teeth)
	var offsets: Array[float] = [-0.30, -0.17, 0.17, 0.30]
	for i in teeth:
		var a := step * float(i)
		for k in 4:
			var rad := root_r + (tooth_h if k == 1 or k == 2 else 0.0)
			var ang := a + offsets[k] * step
			ring.append(Vector3(cos(ang) * rad, sin(ang) * rad, 0.0))
	var front := Vector3(0.0, 0.0, thick * 0.5)
	var back := Vector3(0.0, 0.0, -thick * 0.5)
	var n := ring.size()
	for i in n:
		var p: Vector3 = ring[i]
		var q: Vector3 = ring[(i + 1) % n]
		var edge := (q - p).normalized()
		var side_n := Vector3(edge.y, -edge.x, 0.0)
		b.quad(key, center + p + back, center + q + back, center + q + front, center + p + front, side_n)
		b.tri(key, center + front, center + p + front, center + q + front, Vector3.BACK, Vector3.BACK, Vector3.BACK)
		b.tri(key, center + back, center + p + back, center + q + back, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD)
