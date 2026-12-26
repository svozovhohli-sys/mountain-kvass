class_name OvenStation
extends StationInteractable
## Печь и сухари (этап 2). 2 rye_grain -> мини-игра обжарки -> 2 rye_rusks.
##
## Три режима обжарки — это зоны на бегунке: светлая / средняя / тёмная.
## Режим уходит в WorldState.batch_quality["roast"] и потом влияет на цену
## бутылки в лавке (светлая дешевле, средняя — база).
##
## Фаза 2.2: скрафченная «Сухарорезка» (machine_id = bread_cutter) режет хлеб
## ровными ломтями, поэтому из той же партии выходит на один сухарь больше.
## Обжарку по-прежнему выбирает игрок — автоматизация ускоряет, но не решает.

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


func _ready() -> void:
	super._ready()
	# Готовая low-poly печь из KvassModels: основание на y = 0, лицом в +Z.
	add_child(KvassModels.build_oven())
	_add_flue_and_smoke()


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
	if WorldState.get_item_count(GRAIN) < GRAIN_COST:
		return "[E] Нужно %d меры зерна" % GRAIN_COST
	return super.get_prompt(_player)


func _build_minigame(_player: Node) -> MinigameBase:
	if WorldState.get_item_count(GRAIN) < GRAIN_COST:
		EventBus.notification.emit("Нужно %d меры зерна" % GRAIN_COST)
		return null
	return TimingMinigame.new()


func _make_context(player: Node) -> Dictionary:
	var ctx := super._make_context(player)
	ctx["title"] = "Обжарка сухарей"
	ctx["hint"] = "Останови бегунок. Светлая — мягкий вкус, тёмная — смелая горчинка."
	ctx["button"] = "Вынуть противень"
	ctx["speed"] = 0.55
	ctx["zones"] = [
		{
			"from": 0.0, "to": 0.33, "label": "Светлая", "value": "light",
			"color": Color(0.86, 0.80, 0.58, 0.55),
			"marker_color": Color(0.96, 0.92, 0.70),
		},
		{
			"from": 0.33, "to": 0.66, "label": "Средняя", "value": "medium",
			"color": Color(0.78, 0.52, 0.24, 0.55),
			"marker_color": Color(1.0, 0.78, 0.42),
		},
		{
			"from": 0.66, "to": 1.0, "label": "Тёмная", "value": "dark",
			"color": Color(0.36, 0.22, 0.14, 0.65),
			"marker_color": Color(0.80, 0.52, 0.32),
		},
	]
	return ctx


func _apply_minigame_result(result: Dictionary) -> void:
	roast(String(result.get("value", "medium")))


## Публичная логика (её же дёргает test_step3, минуя UI).
func roast(roast_mode: String) -> bool:
	if not consume_item(GRAIN, GRAIN_COST):
		EventBus.notification.emit("Нужно %d меры зерна" % GRAIN_COST)
		return false
	var mode := roast_mode if ROAST_NAMES.has(roast_mode) else "medium"
	WorldState.batch_quality["roast"] = mode
	var out := RUSKS_OUT + (CUTTER_BONUS if has_bread_cutter() else 0)
	WorldState.apply_intent({
		"action": "set_station",
		"station_id": station_id,
		"data": {"state": "done", "payload": {"roast": mode, "rusks": out}},
	})
	WorldState.apply_intent({"action": "add_item", "item_id": RUSKS, "qty": out})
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
