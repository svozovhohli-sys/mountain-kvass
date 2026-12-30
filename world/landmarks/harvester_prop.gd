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
## одну грядку по кругу (группа "plots").
## Визуал — в стиле станков KvassModels (Builder, общие материалы-палитра):
## ручная сеялка на колёсах (деревянный диск, железная шина, латунная ступица),
## бункер с горкой семян, семяпровод с сошником и ручки; тир 2 — бочка с водой
## и шланг к сошнику; тир 3 — жатвенная рейка с зубьями, серп и ящик зерна.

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
# Визуал (KvassModels.Builder: та же палитра и гладкие формы, что у станков)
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
	_label.position = Vector3(0.0, 2.05, 0.0)
	add_child(_label)


## Колесо в плоскости XY (ось Z): деревянный диск с фаской, железная шина по
## ободу и латунная ступица с колпаком.
func _wheel(b: KvassModels.Builder, wx: float, wz: float, radius: float, half_w: float) -> void:
	var c := Vector3(wx, radius, wz)
	var rot := Vector3(90.0, 0.0, 0.0)
	b.lathe("oak", c, [
		Vector2(0.0, -half_w), Vector2(radius * 0.90, -half_w),
		Vector2(radius * 0.93, -half_w * 0.70), Vector2(radius * 0.93, half_w * 0.70),
		Vector2(radius * 0.90, half_w), Vector2(0.0, half_w),
	], 16, rot)
	b.lathe("iron", c, [
		Vector2(radius * 0.88, -half_w * 1.08), Vector2(radius, -half_w * 1.08),
		Vector2(radius, half_w * 1.08), Vector2(radius * 0.88, half_w * 1.08),
	], 16, rot, false, false)
	b.cyl("brass", c, radius * 0.24, radius * 0.19, half_w * 2.7, 10, rot)
	b.cyl("iron", c, radius * 0.10, radius * 0.10, half_w * 2.9, 8, rot)


## Ручная сеялка: рама на двух колёсах с ручками, бункер с горкой семян,
## семяпровод с сошником (перед — +X, к грядкам).
func _build_body() -> Node3D:
	var b := KvassModels.Builder.new()
	# Колёса (r = 0.36, ось Z) и ось.
	for side: float in [-1.0, 1.0]:
		_wheel(b, -0.10, side * 0.46, 0.36, 0.045)
	b.cyl("iron", Vector3(-0.10, 0.36, 0.0), 0.035, 0.035, 1.02, 8, Vector3(90.0, 0.0, 0.0))
	# Рама: два бруса вдоль X, поперечины и ручки-оглобли с перекладиной.
	for side: float in [-1.0, 1.0]:
		b.box("oak", Vector3(-0.02, 0.50, side * 0.28), Vector3(1.00, 0.065, 0.075))
		b.beam("oak", Vector3(-0.48, 0.52, side * 0.28), Vector3(-0.92, 0.88, side * 0.32), 0.06)
		b.box("dark", Vector3(-0.10, 0.455, side * 0.31), Vector3(0.16, 0.12, 0.05))
	b.box("oak", Vector3(-0.44, 0.50, 0.0), Vector3(0.075, 0.07, 0.64))
	b.box("oak", Vector3(0.42, 0.50, 0.0), Vector3(0.075, 0.07, 0.64))
	b.box("dark", Vector3(-0.92, 0.885, 0.0), Vector3(0.07, 0.07, 0.78))
	# Бункер: дно, четыре наклонных стенки, верхний ободок.
	b.box("pine", Vector3(0.08, 0.72, 0.0), Vector3(0.52, 0.05, 0.40))
	b.box("pine", Vector3(0.40, 0.90, 0.0), Vector3(0.045, 0.44, 0.58), Vector3(0.0, 0.0, -20.0))
	b.box("pine", Vector3(-0.24, 0.90, 0.0), Vector3(0.045, 0.44, 0.58), Vector3(0.0, 0.0, 20.0))
	b.box("pine", Vector3(0.08, 0.90, 0.255), Vector3(0.64, 0.44, 0.045), Vector3(20.0, 0.0, 0.0))
	b.box("pine", Vector3(0.08, 0.90, -0.255), Vector3(0.64, 0.44, 0.045), Vector3(-20.0, 0.0, 0.0))
	for side: float in [-1.0, 1.0]:
		b.box("dark", Vector3(0.08, 1.115, side * 0.315), Vector3(0.86, 0.045, 0.05))
	b.box("dark", Vector3(-0.315, 1.115, 0.0), Vector3(0.05, 0.045, 0.64))
	b.box("dark", Vector3(0.455, 1.115, 0.0), Vector3(0.05, 0.045, 0.64))
	# Горка семян в бункере (чуть выше ободка).
	b.ball("ochre", Vector3(0.08, 1.06, 0.0), Vector3(0.30, 0.10, 0.20), 14, 6, false)
	# Семяпровод от бункера вниз к сошнику и сам сошник.
	b.tube("iron", [
		Vector3(0.33, 0.74, 0.0), Vector3(0.45, 0.68, 0.0), Vector3(0.53, 0.56, 0.0),
		Vector3(0.58, 0.42, 0.0), Vector3(0.60, 0.30, 0.0),
	], 0.032, 8)
	b.box("steel", Vector3(0.61, 0.20, 0.0), Vector3(0.06, 0.30, 0.12), Vector3(0.0, 0.0, -16.0))
	b.beam("iron", Vector3(0.48, 0.50, 0.0), Vector3(0.60, 0.28, 0.0), 0.045)
	# Маленький рычаг нормы высева у ручки.
	b.beam("brass", Vector3(-0.52, 0.56, 0.14), Vector3(-0.62, 0.78, 0.14), 0.03)
	b.ball("iron", Vector3(-0.62, 0.78, 0.14), Vector3.ONE * 0.035, 8, 4, false)
	return KvassModels._finish(b, "HarvesterBody")


## Тир 2: бочка с водой на корме, краник и шланг к сошнику.
func _build_water_parts() -> Node3D:
	var b := KvassModels.Builder.new()
	var barrel := Vector3(-0.34, 0.575, 0.0)
	# Бочка: пузатое тело вращения на подставке.
	b.box("dark", Vector3(-0.34, 0.555, 0.0), Vector3(0.38, 0.05, 0.38))
	b.lathe("oak", barrel, [
		Vector2(0.125, 0.0), Vector2(0.155, 0.07), Vector2(0.168, 0.17),
		Vector2(0.158, 0.27), Vector2(0.132, 0.34),
	], 14, Vector3.ZERO, true, false)
	for hoop: Array in [[0.065, 0.158], [0.255, 0.160]]:
		b.cyl("iron", barrel + Vector3(0.0, float(hoop[0]), 0.0), float(hoop[1]) + 0.008,
			float(hoop[1]) + 0.008, 0.03, 14)
	# Вода в бочке (диск чуть ниже кромки).
	b.cyl("blue", barrel + Vector3(0.0, 0.325, 0.0), 0.118, 0.118, 0.014, 12)
	# Краник сбоку и шланг по правому борту вниз к сошнику.
	b.cyl("brass", Vector3(-0.34, 0.66, 0.165), 0.028, 0.028, 0.09, 8, Vector3(90.0, 0.0, 0.0))
	b.box("brass", Vector3(-0.34, 0.705, 0.215), Vector3(0.10, 0.022, 0.022))
	b.tube("iron", [
		Vector3(-0.34, 0.66, 0.225), Vector3(-0.20, 0.62, 0.34), Vector3(0.06, 0.58, 0.36),
		Vector3(0.30, 0.54, 0.30), Vector3(0.50, 0.44, 0.16), Vector3(0.59, 0.30, 0.07),
	], 0.026, 8)
	return KvassModels._finish(b, "HarvesterWater")


## Тир 3: жатвенная рейка с зубьями впереди, серп на бункере и ящик зерна.
func _build_harvest_parts() -> Node3D:
	var b := KvassModels.Builder.new()
	# Жатвенная рейка с зубьями и кронштейнами к раме.
	b.box("oak", Vector3(0.78, 0.40, 0.0), Vector3(0.05, 0.05, 0.86))
	for side: float in [-1.0, 1.0]:
		b.beam("iron", Vector3(0.42, 0.50, side * 0.28), Vector3(0.77, 0.42, side * 0.40), 0.04)
	for k in 7:
		var tz := -0.36 + 0.12 * float(k)
		b.beam("steel", Vector3(0.79, 0.38, tz), Vector3(0.87, 0.20, tz), 0.022)
	# Серп на левом борту бункера: рукоять и изогнутое лезвие.
	b.beam("oak", Vector3(-0.02, 1.14, -0.34), Vector3(0.20, 1.24, -0.34), 0.045)
	b.tube("steel", [
		Vector3(0.20, 1.24, -0.34), Vector3(0.32, 1.26, -0.34), Vector3(0.43, 1.20, -0.34),
		Vector3(0.49, 1.08, -0.34), Vector3(0.47, 0.96, -0.34),
	], 0.028, 8)
	# Ящик зерна на кронштейне справа-спереди + горка урожая.
	b.box("dark", Vector3(0.40, 0.50, -0.42), Vector3(0.05, 0.05, 0.26))
	b.box("pine", Vector3(0.40, 0.60, -0.52), Vector3(0.30, 0.22, 0.16))
	b.box("dark", Vector3(0.40, 0.715, -0.52), Vector3(0.33, 0.03, 0.19))
	b.ball("ochre", Vector3(0.37, 0.74, -0.52), Vector3(0.12, 0.055, 0.07), 12, 5, false)
	return KvassModels._finish(b, "HarvesterHarvest")
