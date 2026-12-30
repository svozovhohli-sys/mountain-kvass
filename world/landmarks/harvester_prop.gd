extends Node3D
## «Пахарь» — станок у огорода с тремя тирами (покупка в магазине товаров
## города после расчистки лесопилки, см. ShopCatalog.HARVESTER и ShopUi):
##   тир 1 (25 000 ₽) — сеет пустые грядки, пока у грядки есть семена ржи
##           (руки/тачка/проп — как у ручной посадки);
##   тир 2 — ещё и поливает: растущая рожь не сохнет (сбор — на игроке);
##   тир 3 — делает всё: поливает, собирает созревшую рожь (зерно падает у
##           грядки) и засевает освободившуюся грядку заново.
## Тир живёт в WorldState.stations[STATION_ID].tier (0 — не куплен): штатная
## сериализация станков, отдельного поля не нужно. Раз в TICK Пахарь трогает
## одну грядку по кругу (группа "plots"). Визуал процедурный (Phase2Props):
## тележка-сеялка с бункером, тир 2 — бочка с водой и шланг, тир 3 — ящик
## урожая с серпом.

const P := preload("res://assets/models/custom/phase2_props.gd")

const STATION_ID := "garden_harvester_01"
const GROUP := "harvester"
const MAX_TIER := 3
## Раз в столько секунд Пахарь делает один шаг (одна грядка за шаг).
const TICK := 1.2
const SEED_ITEM := "rye_seeds"

var _visual: Node3D
var _water_parts: Node3D
var _harvest_parts: Node3D
var _label: Label3D
var _plots: Array = []
var _next_index := 0
var _accum := 0.0
var _shown_tier := -1


func _ready() -> void:
	add_to_group(GROUP)
	_build_visual()
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(_refresh_visual)
	_refresh_visual()


func _on_state_changed(_topic: String) -> void:
	_refresh_visual()


## Тир Пахаря: 0 — не куплен, 1..3.
func get_tier() -> int:
	var station := WorldState.get_station(STATION_ID)
	return clampi(int(station.get("tier", 0)), 0, MAX_TIER)


func _refresh_visual() -> void:
	var tier := get_tier()
	if tier == _shown_tier:
		return
	_shown_tier = tier
	if _visual != null:
		_visual.visible = tier >= 1
	if _water_parts != null:
		_water_parts.visible = tier >= 2
	if _harvest_parts != null:
		_harvest_parts.visible = tier >= 3
	if _label != null:
		_label.visible = tier >= 1
		_label.text = "Пахарь · тир %d" % tier if tier >= 1 else ""


func _process(delta: float) -> void:
	if get_tier() <= 0:
		return
	_accum += delta
	if _accum < TICK:
		return
	_accum = 0.0
	tick_once()


## Один шаг Пахаря: следующая по кругу грядка. Публичная — её зовут тесты.
func tick_once() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	var tier := get_tier()
	if tier <= 0:
		return false
	if _plots.is_empty():
		_plots = tree.get_nodes_in_group("plots")
		_plots.sort_custom(func(a: Node, b: Node) -> bool:
			return String(a.get("plot_id")) < String(b.get("plot_id")))
	if _plots.is_empty():
		return false
	var plot: Node = _plots[_next_index % _plots.size()]
	_next_index += 1
	if plot == null or not is_instance_valid(plot):
		return false
	return act_on_plot(plot, tier)


## Действие на одной грядке по тиру. true — что-то сделал.
func act_on_plot(plot: Node, tier: int) -> bool:
	var plot_id := String(plot.get("plot_id"))
	var data := WorldState.get_plot(plot_id)
	if String(data.get("crop", "")).is_empty():
		if tier < 1:
			return false
		# Сеем только когда у грядки реально есть семена (иначе plant() сыпал бы
		# «Нет семян ржи» в уведомления каждый тик). plant() спишет 1 семечко.
		if not bool(plot.call("has_input", SEED_ITEM, 1)):
			return false
		var planted := bool(plot.call("plant"))
		if planted:
			_refresh_plot(plot)
		return planted
	if bool(plot.call("is_ripe")):
		if tier < 3:
			return false
		var harvested := bool(plot.call("harvest", null))
		if harvested:
			_refresh_plot(plot)
		return harvested
	if tier >= 2 and not bool(data.get("watered", false)):
		# Полив без ведра: Пахарь тянет воду сам; прополка/качество — на игроке.
		WorldState.apply_intent({
			"action": "set_plot", "plot_id": plot_id, "data": {"watered": true},
		})
		_refresh_plot(plot)
		return true
	return false


func _refresh_plot(plot: Node) -> void:
	if plot.has_method("_refresh_visual"):
		plot.call("_refresh_visual")


# ---------------------------------------------------------------------------
# Визуал (Phase2Props, один меш на часть)
# ---------------------------------------------------------------------------

func _build_visual() -> void:
	_visual = _build_body()
	_visual.name = "Body"
	add_child(_visual)
	_water_parts = _build_water_parts()
	_water_parts.name = "WaterParts"
	add_child(_water_parts)
	_harvest_parts = _build_harvest_parts()
	_harvest_parts.name = "HarvestParts"
	add_child(_harvest_parts)
	_label = Label3D.new()
	_label.name = "Label"
	_label.font_size = 52
	_label.pixel_size = 0.0042
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.modulate = Color(1.0, 0.93, 0.76)
	_label.outline_size = 10
	_label.outline_modulate = Color(0.10, 0.07, 0.04)
	_label.position = Vector3(0.0, 2.15, 0.0)
	add_child(_label)


## Тележка-сеялка: рама на колёсах, бункер с горкой семян, семяпровод с
## сошником (перед — +X, к грядкам), ручки и рычаг.
func _build_body() -> Node3D:
	var st: SurfaceTool = P._begin()
	var wood := Color(0.50, 0.36, 0.22)
	var dark := Color(0.32, 0.22, 0.12)
	var iron := Color(0.28, 0.29, 0.31)
	var steel := Color(0.60, 0.62, 0.64)
	var seed := Color(0.78, 0.66, 0.38)
	P._box(st, Vector3(0.0, 0.62, 0.0), Vector3(1.15, 0.14, 0.78), dark)
	for z in [-0.42, 0.42]:
		P._prism(st, Vector3(0.05, 0.30, float(z) - 0.06), Vector3(0.05, 0.30, float(z) + 0.06),
			Vector2(0.30, 0.30), Vector2(0.30, 0.30), 12, iron)
		P._prism(st, Vector3(0.05, 0.30, float(z) - 0.075), Vector3(0.05, 0.30, float(z) + 0.075),
			Vector2(0.10, 0.10), Vector2(0.10, 0.10), 8, steel)
	P._prism(st, Vector3(0.05, 0.30, -0.50), Vector3(0.05, 0.30, 0.50),
		Vector2(0.035, 0.035), Vector2(0.035, 0.035), 6, iron)
	for sx in [-0.38, 0.38]:
		for sz in [-0.30, 0.30]:
			P._box(st, Vector3(float(sx), 0.86, float(sz)), Vector3(0.07, 0.36, 0.07), wood)
	# Бункер-воронка (перевёрнутая пирамида) и горка семян.
	P._prism(st, Vector3(0.0, 1.06, 0.0), Vector3(0.0, 1.52, 0.0),
		Vector2(0.20, 0.20), Vector2(0.38, 0.38), 4, wood)
	P._box(st, Vector3(0.0, 1.52, 0.0), Vector3(0.60, 0.06, 0.60), dark)
	P._prism(st, Vector3(0.0, 1.55, 0.0), Vector3(0.0, 1.68, 0.0),
		Vector2(0.26, 0.26), Vector2(0.05, 0.05), 6, seed)
	# Семяпровод к земле и сошник.
	P._prism(st, Vector3(0.18, 1.06, 0.0), Vector3(0.52, 0.78, 0.0),
		Vector2(0.055, 0.055), Vector2(0.045, 0.045), 6, wood)
	P._box(st, Vector3(0.56, 0.62, 0.0), Vector3(0.10, 0.42, 0.16), iron)
	# Ручки-оглобли и рычаг.
	for sz in [-0.20, 0.20]:
		P._prism(st, Vector3(-0.28, 0.68, sz), Vector3(-0.94, 1.04, sz * 1.4),
			Vector2(0.035, 0.035), Vector2(0.03, 0.03), 6, wood)
	P._prism(st, Vector3(-0.35, 0.70, 0.0), Vector3(-0.35, 1.04, 0.0),
		Vector2(0.03, 0.03), Vector2(0.03, 0.03), 6, steel)
	return P._finish(st, "HarvesterBody")


## Тир 2: бочка с водой на корме и шланг-труба к сошнику.
func _build_water_parts() -> Node3D:
	var st: SurfaceTool = P._begin()
	var wood := Color(0.44, 0.32, 0.19)
	var iron := Color(0.28, 0.29, 0.31)
	var water := Color(0.34, 0.52, 0.64)
	P._prism(st, Vector3(-0.52, 0.70, 0.0), Vector3(-0.52, 1.20, 0.0),
		Vector2(0.21, 0.21), Vector2(0.24, 0.24), 12, wood)
	for ring_y: float in [0.84, 0.90, 1.06, 1.12]:
		P._prism(st, Vector3(-0.52, ring_y, 0.0), Vector3(-0.52, ring_y + 0.035, 0.0),
			Vector2(0.245, 0.245), Vector2(0.245, 0.245), 12, iron)
	P._prism(st, Vector3(-0.52, 1.19, 0.0), Vector3(-0.52, 1.205, 0.0),
		Vector2(0.19, 0.19), Vector2(0.19, 0.19), 12, water)
	# Кран сбоку и шланг к сошнику (по правому борту).
	P._prism(st, Vector3(-0.40, 0.82, 0.16), Vector3(-0.28, 0.80, 0.22),
		Vector2(0.035, 0.035), Vector2(0.035, 0.035), 6, iron)
	P._prism(st, Vector3(-0.28, 0.80, 0.22), Vector3(0.20, 0.74, 0.34),
		Vector2(0.035, 0.035), Vector2(0.035, 0.035), 6, iron)
	P._prism(st, Vector3(0.20, 0.74, 0.34), Vector3(0.54, 0.64, 0.14),
		Vector2(0.035, 0.035), Vector2(0.03, 0.03), 6, iron)
	return P._finish(st, "HarvesterWater")


## Тир 3: ящик урожая с горкой зерна, серп на стойке и жатвенная рейка.
func _build_harvest_parts() -> Node3D:
	var st: SurfaceTool = P._begin()
	var wood := Color(0.52, 0.38, 0.22)
	var dark := Color(0.32, 0.22, 0.12)
	var grain := Color(0.82, 0.68, 0.34)
	var steel := Color(0.60, 0.62, 0.64)
	# Ящик на левом борту и зерно горкой.
	P._box(st, Vector3(0.15, 0.86, -0.56), Vector3(0.62, 0.36, 0.26), wood)
	P._box(st, Vector3(0.15, 1.05, -0.56), Vector3(0.66, 0.05, 0.30), dark)
	P._prism(st, Vector3(0.15, 1.08, -0.56), Vector3(0.15, 1.22, -0.56),
		Vector2(0.24, 0.10), Vector2(0.06, 0.03), 6, grain)
	# Серп на стойке справа.
	P._prism(st, Vector3(0.46, 0.70, 0.42), Vector3(0.46, 1.55, 0.42),
		Vector2(0.03, 0.03), Vector2(0.025, 0.025), 6, wood)
	P._box(st, Vector3(0.62, 1.60, 0.42), Vector3(0.34, 0.05, 0.03), steel,
		Basis(Vector3.BACK, deg_to_rad(-28.0)))
	P._box(st, Vector3(0.84, 1.76, 0.42), Vector3(0.26, 0.05, 0.03), steel,
		Basis(Vector3.BACK, deg_to_rad(-70.0)))
	# Жатвенная рейка с зубьями впереди.
	P._box(st, Vector3(0.60, 0.50, 0.0), Vector3(0.06, 0.06, 0.90), dark)
	for k in 5:
		P._box(st, Vector3(0.64, 0.38, -0.36 + 0.18 * float(k)), Vector3(0.03, 0.24, 0.03), steel)
	return P._finish(st, "HarvesterHarvest")
