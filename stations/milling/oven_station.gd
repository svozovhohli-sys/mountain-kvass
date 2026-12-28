class_name OvenStation
extends StationInteractable
## Печь и сухари (этап 2). 2 rye_grain -> мини-игра обжарки -> 2 rye_rusks.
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

const GRAIN := "rye_grain"
const RUSKS := "rye_rusks"
const GRAIN_COST := 2
const RUSKS_OUT := 2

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

var _upgrade_visual: Node3D


func _ready() -> void:
	super._ready()
	# Готовая low-poly печь из KvassModels: основание на y = 0, лицом в +Z.
	add_child(KvassModels.build_oven())
	_add_flue_and_smoke()
	_setup_upgrade_visual()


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
	if not has_input(GRAIN, GRAIN_COST):
		return "[E] Нужно %d меры зерна (в руках или рядом)" % GRAIN_COST
	return super.get_prompt(_player)


func _build_minigame(_player: Node) -> MinigameBase:
	if not has_input(GRAIN, GRAIN_COST):
		EventBus.notification.emit("Нужно %d меры зерна (в руках или рядом)" % GRAIN_COST)
		return null
	return BakingScript.new()


func _make_context(player: Node) -> Dictionary:
	var ctx := super._make_context(player)
	ctx["title"] = "Выпечка сухарей"
	ctx["hint"] = "[E] Печь: тащи поленья в топку, кочергой сбивай жар. Сухари — в золоте 45–75%."
	return ctx


func _apply_minigame_result(result: Dictionary) -> void:
	var value := String(result.get("value", "medium"))
	roast(String(RESULT_ROAST.get(value, value)))


## Публичная логика (её же дёргает test_step3, минуя UI).
func roast(roast_mode: String) -> bool:
	if not consume_item(GRAIN, GRAIN_COST):
		EventBus.notification.emit("Нужно %d меры зерна (в руках или рядом)" % GRAIN_COST)
		return false
	var mode := roast_mode if ROAST_NAMES.has(roast_mode) else "medium"
	WorldState.batch_quality["roast"] = mode
	var out := RUSKS_OUT + (CUTTER_BONUS if has_bread_cutter() else 0)
	WorldState.apply_intent({
		"action": "set_station",
		"station_id": station_id,
		"data": {"state": "done", "payload": {"roast": mode, "rusks": out}},
	})
	# Сухари — физически: в руки, в тачку или кучкой у печи.
	give_output(RUSKS, out)
	if has_bread_cutter():
		EventBus.notification.emit(
			"Сухари готовы: обжарка %s — сухарорезка дала +%d" % [ROAST_NAMES[mode], CUTTER_BONUS]
		)
	else:
		EventBus.notification.emit("Сухари готовы: обжарка %s" % ROAST_NAMES[mode])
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


## Сухарорезка: столик перед печью слева, доска с ножом-гильотиной и ломти.
func _build_upgrade_visual() -> Node3D:
	var b := KvassModels.Builder.new()
	var at := Vector3(-0.72, 0.0, 0.90)
	for x: float in [-0.25, 0.25]:
		for z: float in [-0.12, 0.12]:
			b.box("dark", at + Vector3(x, 0.33, z), Vector3(0.05, 0.66, 0.05))
	b.box("oak", at + Vector3(0.0, 0.68, 0.0), Vector3(0.62, 0.05, 0.36))
	b.box("birch", at + Vector3(0.0, 0.72, 0.0), Vector3(0.52, 0.03, 0.28))
	# Шарнирная стойка, приподнятый нож и ручка на конце.
	var hinge := at + Vector3(-0.22, 0.81, 0.0)
	var tip := hinge + Vector3(0.40, 0.17, 0.0)
	b.box("iron", at + Vector3(-0.22, 0.775, 0.0), Vector3(0.05, 0.09, 0.07))
	b.cyl("brass", hinge, 0.022, 0.022, 0.10, 8, Vector3(90.0, 0.0, 0.0))
	var tilt := Vector3(0.0, 0.0, rad_to_deg(atan2(0.17, 0.40)))
	b.box("steel", (hinge + tip) * 0.5, Vector3(0.44, 0.085, 0.012), tilt)
	b.box("iron", (hinge + tip) * 0.5 + Vector3(-0.018, 0.042, 0.0),
		Vector3(0.44, 0.022, 0.022), tilt)
	b.beam("dark", tip, tip + Vector3(0.12, 0.05, 0.0), 0.04)
	# Буханка под ножом и готовые ломти.
	b.box("bread", at + Vector3(-0.06, 0.775, 0.0), Vector3(0.18, 0.08, 0.11))
	for i in 3:
		b.box("bread", at + Vector3(0.09 + 0.05 * float(i), 0.772, 0.02),
			Vector3(0.025, 0.08, 0.11), Vector3(0.0, 8.0 * float(i), -14.0 * float(i + 1)))
	return KvassModels._finish(b, "UpgradeVisual")
