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
## деревянный паровой комбайн «Пахарь»: корпус из досок на раме, синий бункер
## с горкой зерна, медный котёл с трубой и топкой, штурвал с рычагами, лестница,
## фары, спицевые колёса в железных шинах, семяпровод с сошником; тир 2 — синий
## бак с водой и шлангом к сошнику; тир 3 — вращающиеся жатвенные грабли с
## зубьями, режущая планка, серп на борту и мешок зерна.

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
	# Карточка зовёт _build_visual до add_child, а _ready — ещё раз: второй вызов пропускаем.
	if _visual != null:
		return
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
	_label.position = Vector3(-0.05, 1.98, 0.0)
	add_child(_label)


## Спицевое колесо в плоскости XY (ось Z): деревянный обод, железная шина,
## латунная ступица с железным колпаком и спицы-бруски.
func _wheel(b: KvassModels.Builder, wx: float, wz: float, radius: float,
		half_w: float, spokes: int) -> void:
	var c := Vector3(wx, radius, wz)
	var rot := Vector3(90.0, 0.0, 0.0)
	var r_in := radius * 0.80
	var r_out := radius * 0.945
	# Обод (кольцо: торец, коническая полка, внутренняя стенка).
	b.lathe("oak", c, [Vector2(r_in, -half_w), Vector2(r_out, -half_w), Vector2(r_out, half_w),
		Vector2(r_in, half_w), Vector2(r_in, -half_w)], 16, rot, false, false)
	b.lathe("oak", c, [Vector2(r_in - 0.006, -half_w * 0.55), Vector2(r_in, -half_w * 0.55),
		Vector2(r_in, half_w * 0.55), Vector2(r_in - 0.006, half_w * 0.55),
		Vector2(r_in - 0.006, -half_w * 0.55)], 16, rot, false, false)
	# Железная шина с буртиком.
	b.lathe("iron", c, [Vector2(r_out, -half_w * 1.10), Vector2(radius, -half_w * 1.10),
		Vector2(radius, half_w * 1.10), Vector2(r_out, half_w * 1.10), Vector2(r_out, -half_w * 1.10)],
		16, rot, false, false)
	# Латунная ступица и железный колпак оси.
	b.lathe("brass", c, [Vector2(0.0, -half_w * 1.65), Vector2(radius * 0.14, -half_w * 1.65),
		Vector2(radius * 0.17, -half_w * 1.1), Vector2(radius * 0.17, half_w * 1.1),
		Vector2(radius * 0.14, half_w * 1.5), Vector2(0.0, half_w * 1.5)], 10, rot)
	b.cyl("iron", c, radius * 0.065, radius * 0.065, half_w * 3.6, 8, rot)
	# Спицы.
	for k in spokes:
		var a := TAU * float(k) / float(spokes) + 0.15
		var d := Vector3(cos(a), sin(a), 0.0)
		b.beam("oak", c + d * (radius * 0.15), c + d * (r_in + 0.012), radius * 0.085)


## Котёл с трубой и топкой (зад машины, -X): медный барабан, бандажи, искры.
func _boiler(b: KvassModels.Builder, base: Vector3) -> void:
	b.box("dark", base + Vector3(0.0, 0.02, 0.0), Vector3(0.42, 0.05, 0.42))
	b.lathe("copper", base, [Vector2(0.13, 0.0), Vector2(0.175, 0.06), Vector2(0.175, 0.64),
		Vector2(0.155, 0.74), Vector2(0.10, 0.82), Vector2(0.055, 0.86)], 14)
	for hy: float in [0.12, 0.40, 0.68]:
		var rho := 0.181 if hy != 0.68 else 0.177
		b.lathe("iron", base + Vector3(0.0, hy, 0.0), [Vector2(rho, -0.022), Vector2(rho + 0.012, -0.022),
			Vector2(rho + 0.012, 0.022), Vector2(rho, 0.022), Vector2(rho, -0.022)],
			14, Vector3.ZERO, false, false)
	# Топка на левом борту (-Z): железная дверца со светящейся щелью и ручкой.
	b.box("iron", base + Vector3(0.0, 0.15, -0.185), Vector3(0.17, 0.16, 0.035))
	b.box("glow", base + Vector3(0.0, 0.135, -0.207), Vector3(0.10, 0.035, 0.012))
	b.box("iron", base + Vector3(0.06, 0.15, -0.215), Vector3(0.022, 0.07, 0.016))
	b.box("iron", base + Vector3(0.0, 0.26, -0.20), Vector3(0.19, 0.022, 0.03))
	# Труба с раструбом, бандажом и искрогасителем.
	var st := base + Vector3(-0.07, 0.80, -0.06)
	b.cyl("iron", st + Vector3(0.0, 0.26, 0.0), 0.05, 0.045, 0.52, 10)
	b.lathe("iron", st + Vector3(0.0, 0.50, 0.0), [Vector2(0.045, 0.0), Vector2(0.05, 0.02),
		Vector2(0.085, 0.09), Vector2(0.075, 0.10)], 10)
	b.lathe("brass", st + Vector3(0.0, 0.20, 0.0), [Vector2(0.054, -0.016), Vector2(0.062, -0.016),
		Vector2(0.062, 0.016), Vector2(0.054, 0.016), Vector2(0.054, -0.016)], 10, Vector3.ZERO, false, false)
	# Свисток-колокол на верхней крышке котла.
	b.cyl("brass", base + Vector3(0.07, 0.92, 0.02), 0.03, 0.026, 0.10, 8)
	b.ball("brass", base + Vector3(0.07, 0.99, 0.02), Vector3(0.042, 0.045, 0.042), 8, 4)
	b.box("brass", base + Vector3(0.07, 1.03, 0.02), Vector3(0.09, 0.014, 0.02))
	# Манометр на боку к зрителю (+Z): белый циферблат в медной оправе.
	b.lathe("brass", base + Vector3(-0.06, 0.72, 0.158), [Vector2(0.0, 0.0), Vector2(0.062, 0.0),
		Vector2(0.068, 0.03), Vector2(0.0, 0.03)], 10, Vector3(90.0, 0.0, 0.0))
	b.lathe("paper", base + Vector3(-0.06, 0.72, 0.188), [Vector2(0.0, 0.0), Vector2(0.048, 0.0),
		Vector2(0.048, 0.008), Vector2(0.0, 0.008)], 10, Vector3(90.0, 0.0, 0.0))
	b.box("iron", base + Vector3(-0.045, 0.728, 0.201), Vector3(0.03, 0.008, 0.006), Vector3(0.0, 0.0, 0.7))


## Штурвал на наклонной колонке и два рычага с латунными набалдашниками.
func _controls(b: KvassModels.Builder) -> void:
	var hub_pos := Vector3(-0.46, 1.06, 0.19)
	var tilt := 0.44
	b.beam("iron", Vector3(-0.40, 0.46, 0.19), hub_pos + Vector3(0.015, -0.02, 0.0), 0.036)
	var basis := Basis.from_euler(Vector3(0.0, 0.0, tilt))
	var u := basis.x * 0.135
	var v := basis.z * 0.135
	b.lathe("brass", hub_pos, [Vector2(0.126, -0.014), Vector2(0.158, -0.014),
		Vector2(0.158, 0.014), Vector2(0.126, 0.014), Vector2(0.126, -0.014)],
		14, Vector3(0.0, 0.0, rad_to_deg(tilt)), false, false)
	b.ball("brass", hub_pos, Vector3(0.038, 0.04, 0.038), 8, 4)
	for k in 4:
		var a := PI * 0.25 + PI * 0.5 * float(k)
		var d := u * cos(a) + v * sin(a)
		b.beam("brass", hub_pos + d * 0.18, hub_pos + d * 0.99, 0.02)
	b.ball("dark", hub_pos + v * 0.99, Vector3(0.032, 0.032, 0.032), 6, 3)
	# Сектор рычагов на корпусе за бункером и два рычага с латунными шариками.
	b.box("iron", Vector3(-0.55, 1.005, 0.26), Vector3(0.16, 0.035, 0.22))
	b.beam("iron", Vector3(-0.55, 1.02, 0.32), Vector3(-0.42, 1.20, 0.32), 0.026)
	b.ball("brass", Vector3(-0.42, 1.20, 0.32), Vector3(0.034, 0.034, 0.034), 8, 4)
	b.beam("iron", Vector3(-0.55, 1.02, 0.20), Vector3(-0.65, 1.19, 0.20), 0.026)
	b.ball("brass", Vector3(-0.65, 1.19, 0.20), Vector3(0.034, 0.034, 0.034), 8, 4)


## Лестница на борт (+Z) к бункеру: два поручня-тетивы и перекладины.
func _ladder(b: KvassModels.Builder) -> void:
	var bottom := Vector3(0.03, 0.05, 0.66)
	var top := Vector3(0.03, 1.27, 0.31)
	for sx: float in [-0.12, 0.12]:
		b.beam("oak", bottom + Vector3(sx, 0.0, 0.0), top + Vector3(sx, 0.0, 0.0), 0.045)
	for k in 4:
		var t := 0.16 + 0.22 * float(k)
		var p := bottom.lerp(top, t)
		b.box("pine", p, Vector3(0.25, 0.035, 0.05))
	b.beam("iron", top + Vector3(-0.14, 0.0, 0.0), top + Vector3(0.14, 0.0, 0.0), 0.03)


## Фары на кронштейнах у носа: латунные корпуса со светящимися стёклами.
func _headlight(b: KvassModels.Builder, z: float) -> void:
	var p := Vector3(0.47, 1.02, z)
	b.beam("iron", Vector3(0.42, 0.95, z), p + Vector3(-0.02, -0.02, 0.0), 0.03)
	b.lathe("brass", p + Vector3(-0.06, 0.0, 0.0), [Vector2(0.03, 0.0), Vector2(0.075, 0.02),
		Vector2(0.085, 0.07), Vector2(0.078, 0.11)], 10, Vector3(0.0, 0.0, -90.0), true, false)
	b.cyl("glow", p + Vector3(0.052, 0.0, 0.0), 0.074, 0.074, 0.014, 10, Vector3(0.0, 0.0, -90.0))
	b.lathe("brass", p + Vector3(0.03, 0.0, 0.0), [Vector2(0.088, 0.0), Vector2(0.092, 0.0),
		Vector2(0.092, 0.022), Vector2(0.082, 0.022), Vector2(0.082, 0.0)], 10,
		Vector3(0.0, 0.0, -90.0), false, false)


## Корпус: рама, спицевые колёса, дощатый кузов, синий бункер с зерном, котёл,
## штурвал, лестница, фары и семяпровод с сошником (тир 1).
func _build_body() -> Node3D:
	var b := KvassModels.Builder.new()
	# 1. Ходовая: задние большие и передние малые колёса, оси.
	_wheel(b, -0.42, -0.50, 0.40, 0.06, 10)
	_wheel(b, -0.42, 0.50, 0.40, 0.06, 10)
	_wheel(b, 0.56, -0.44, 0.27, 0.05, 8)
	_wheel(b, 0.56, 0.44, 0.27, 0.05, 8)
	b.cyl("iron", Vector3(-0.42, 0.40, 0.0), 0.038, 0.038, 1.06, 8, Vector3(90.0, 0.0, 0.0))
	b.cyl("iron", Vector3(0.56, 0.27, 0.0), 0.032, 0.032, 0.94, 8, Vector3(90.0, 0.0, 0.0))
	# 2. Рама: продольные брусья, поперечины, железные накладки.
	for sz: float in [-0.33, 0.33]:
		b.box("oak", Vector3(0.04, 0.45, sz), Vector3(1.74, 0.085, 0.085))
	for bx: float in [-0.80, -0.22, 0.38, 0.84]:
		b.box("oak", Vector3(bx, 0.45, 0.0), Vector3(0.085, 0.08, 0.75))
	for bx: float in [-0.80, 0.84]:
		for sz: float in [-0.33, 0.33]:
			b.box("iron", Vector3(bx, 0.50, sz), Vector3(0.12, 0.03, 0.11))
			b.box("iron", Vector3(bx, 0.40, sz), Vector3(0.12, 0.03, 0.11))
	# 3. Дощатый кузов под бункером: дно, борта в три доски, торцы, железные полосы.
	b.box("pine", Vector3(-0.11, 0.52, 0.0), Vector3(1.06, 0.07, 0.68))
	for sz: float in [-0.34, 0.34]:
		for k in 3:
			b.box("oak" if k % 2 == 0 else "pine", Vector3(-0.11, 0.60 + 0.155 * float(k), sz),
				Vector3(1.04, 0.14, 0.045))
		for bx: float in [-0.60, 0.37]:
			b.box("dark", Vector3(bx, 0.74, sz + (0.026 if sz > 0.0 else -0.026)), Vector3(0.07, 0.44, 0.03))
		for bx: float in [-0.34, 0.12]:
			b.box("iron", Vector3(bx, 0.74, sz + (0.03 if sz > 0.0 else -0.03)), Vector3(0.035, 0.44, 0.018))
			for ry: float in [0.60, 0.74, 0.88]:
				b.cyl("iron", Vector3(bx, ry, sz + (0.045 if sz > 0.0 else -0.045)), 0.014, 0.014, 0.018, 6, Vector3(90.0, 0.0, 0.0))
	b.box("pine", Vector3(-0.635, 0.74, 0.0), Vector3(0.045, 0.44, 0.66))
	b.box("pine", Vector3(0.405, 0.74, 0.0), Vector3(0.045, 0.44, 0.66))
	for sz: float in [-0.24, 0.24]:
		b.box("dark", Vector3(-0.66, 0.74, sz), Vector3(0.03, 0.46, 0.06))
	# 4. Синий бункер с зерном: четыре наклонных доски, обвязка, железные угольники.
	var hc := Vector3(0.02, 1.10, 0.0)
	b.box("blue", hc + Vector3(0.0, -0.165, 0.0), Vector3(0.50, 0.04, 0.42))
	var tilt_x := 0.20
	var tilt_z := 0.28
	b.box("blue", hc + Vector3(0.255, 0.0, 0.0), Vector3(0.04, 0.36, 0.44), Vector3(0.0, 0.0, -rad_to_deg(tilt_z)))
	b.box("blue", hc + Vector3(-0.255, 0.0, 0.0), Vector3(0.04, 0.36, 0.44), Vector3(0.0, 0.0, rad_to_deg(tilt_z)))
	b.box("blue", hc + Vector3(0.0, 0.0, 0.215), Vector3(0.46, 0.36, 0.04), Vector3(rad_to_deg(tilt_x), 0.0, 0.0))
	b.box("blue", hc + Vector3(0.0, 0.0, -0.215), Vector3(0.46, 0.36, 0.04), Vector3(-rad_to_deg(tilt_x), 0.0, 0.0))
	# Верхний обод бункера и железные угольники на гранях.
	for sz: float in [-0.25, 0.25]:
		b.box("blue", hc + Vector3(0.0, 0.19, sz), Vector3(0.68, 0.055, 0.05))
	for sx: float in [-0.32, 0.32]:
		b.box("blue", hc + Vector3(sx, 0.19, 0.0), Vector3(0.05, 0.055, 0.52))
	for sz2: float in [-0.13, 0.13]:
		for sx2: float in [-1.0, 1.0]:
			b.box("iron", hc + Vector3(sx2 * 0.279, 0.0, sz2), Vector3(0.022, 0.37, 0.035),
				Vector3(0.0, 0.0, -sx2 * rad_to_deg(tilt_z)))
	# Горка зерна в бункере (выше обода).
	b.ball("ochre", hc + Vector3(0.0, 0.175, 0.0), Vector3(0.27, 0.105, 0.205), 12, 5, false)
	# 5. Котёл, штурвал с рычагами, лестница, фары.
	_boiler(b, Vector3(-0.73, 0.46, -0.13))
	_controls(b)
	_ladder(b)
	_headlight(b, 0.30)
	_headlight(b, -0.30)
	# 6. Семяпровод от бункера к сошнику и сам сошник (сеет на всех тирах).
	b.tube("iron", [
		Vector3(0.20, 0.99, 0.0), Vector3(0.32, 0.94, 0.0), Vector3(0.46, 0.90, 0.0),
		Vector3(0.56, 0.76, 0.0), Vector3(0.65, 0.56, 0.0), Vector3(0.73, 0.34, 0.0),
		Vector3(0.78, 0.22, 0.0),
	], 0.032, 8)
	b.box("dark", Vector3(0.44, 0.90, 0.0), Vector3(0.06, 0.13, 0.13))
	b.beam("iron", Vector3(0.76, 0.46, 0.0), Vector3(0.80, 0.24, 0.0), 0.045)
	b.box("steel", Vector3(0.82, 0.16, 0.0), Vector3(0.075, 0.25, 0.11), Vector3(0.0, 0.0, -18.0))
	b.box("steel", Vector3(0.79, 0.09, 0.0), Vector3(0.15, 0.03, 0.12), Vector3(0.0, 0.0, 8.0))
	return KvassModels._finish(b, "HarvesterBody")


## Тир 2: синий бак с водой на корме, краник, водомерная трубка и шланг к сошнику.
func _build_water_parts() -> Node3D:
	var b := KvassModels.Builder.new()
	var base := Vector3(-0.70, 0.50, 0.235)
	b.box("dark", base + Vector3(0.0, 0.02, 0.0), Vector3(0.30, 0.04, 0.30))
	b.lathe("blue", base, [Vector2(0.095, 0.0), Vector2(0.118, 0.04), Vector2(0.118, 0.50),
		Vector2(0.100, 0.56), Vector2(0.055, 0.60), Vector2(0.0, 0.60)], 12)
	for hy: float in [0.10, 0.44]:
		b.lathe("iron", base + Vector3(0.0, hy, 0.0), [Vector2(0.121, -0.018), Vector2(0.131, -0.018),
			Vector2(0.131, 0.018), Vector2(0.121, 0.018), Vector2(0.121, -0.018)],
			12, Vector3.ZERO, false, false)
	b.cyl("brass", base + Vector3(0.0, 0.625, 0.0), 0.042, 0.036, 0.035, 8)
	b.ball("brass", base + Vector3(0.0, 0.655, 0.0), Vector3(0.026, 0.024, 0.026), 6, 3)
	# Водомерная трубка на боку: латунная оправа и стекло с уровнем.
	b.box("brass", base + Vector3(0.0, 0.30, 0.126), Vector3(0.03, 0.26, 0.022))
	b.box("glass", base + Vector3(0.0, 0.26, 0.139), Vector3(0.014, 0.14, 0.012))
	# Краник с вентилем и шланг по борту к сошнику.
	var tap := base + Vector3(0.0, 0.12, 0.12)
	b.cyl("brass", tap + Vector3(0.0, 0.0, 0.04), 0.024, 0.024, 0.10, 8, Vector3(90.0, 0.0, 0.0))
	b.box("brass", tap + Vector3(0.0, 0.05, 0.045), Vector3(0.018, 0.07, 0.018))
	b.cyl("dark", tap + Vector3(0.0, 0.085, 0.045), 0.03, 0.03, 0.016, 8)
	b.tube("dark", [
		tap + Vector3(0.0, -0.01, 0.09), Vector3(-0.74, 0.86, 0.43), Vector3(-0.64, 1.14, 0.37),
		Vector3(-0.40, 1.32, 0.335), Vector3(0.0, 1.40, 0.30), Vector3(0.36, 1.33, 0.275),
		Vector3(0.50, 1.12, 0.23), Vector3(0.58, 0.86, 0.14), Vector3(0.66, 0.58, 0.06),
		Vector3(0.74, 0.34, 0.015), Vector3(0.80, 0.20, 0.0),
	], 0.024, 7)
	# Опорная подушка бака на раме.
	b.box("iron", base + Vector3(0.0, -0.015, 0.0), Vector3(0.21, 0.05, 0.26))
	return KvassModels._finish(b, "HarvesterWater")


## Тир 3: жатвенные грабли-решётка с зубьями, режущая планка с пальцами,
## серп на борту бункера и мешок зерна на крюке.
func _build_harvest_parts() -> Node3D:
	var b := KvassModels.Builder.new()
	var hub := Vector3(1.02, 0.62, 0.0)
	var r_reel := 0.215
	# Ось решётки, торцевые кольца и кронштейны к корпусу.
	b.cyl("iron", hub, 0.03, 0.03, 0.94, 8, Vector3(90.0, 0.0, 0.0))
	for sz: float in [-0.40, 0.40]:
		b.lathe("oak", hub + Vector3(0.0, 0.0, sz), [Vector2(r_reel - 0.035, -0.028),
			Vector2(r_reel, -0.028), Vector2(r_reel, 0.028), Vector2(r_reel - 0.035, 0.028),
			Vector2(r_reel - 0.035, -0.028)], 14, Vector3(90.0, 0.0, 0.0), false, false)
		b.beam("iron", Vector3(0.42, 0.86, sz), hub + Vector3(-0.02, 0.0, sz + (0.045 if sz > 0.0 else -0.045)), 0.05)
		b.beam("iron", Vector3(0.82, 0.46, sz * 0.82), Vector3(0.99, 0.56, sz + (0.03 if sz > 0.0 else -0.03)), 0.04)
		b.ball("brass", hub + Vector3(0.0, 0.0, sz + (0.05 if sz > 0.0 else -0.05)),
			Vector3(0.042, 0.042, 0.03), 8, 4)
	# Пять гребёнок-грабель: брусок вдоль Z + стальные зубья наружу.
	for k in 5:
		var a := TAU * float(k) / 5.0 + 0.35
		var dir := Vector3(cos(a), sin(a), 0.0)
		var c := hub + dir * r_reel
		b.box("pine", c, Vector3(0.065, 0.055, 0.80), Vector3(0.0, 0.0, rad_to_deg(a) - 90.0))
		for t in 6:
			var tz := -0.30 + 0.12 * float(t)
			var root := hub + dir * (r_reel + 0.01) + Vector3(0.0, 0.0, tz)
			var tip := hub + dir * (r_reel + 0.14) + Vector3(0.055, 0.0, tz)
			b.beam("steel", root, tip, 0.022)
	# Режущая планка перед решёткой, пальцы-сегменты и башмаки.
	b.box("steel", Vector3(1.08, 0.215, 0.0), Vector3(0.06, 0.04, 0.86))
	for k in 7:
		var fz := -0.36 + 0.12 * float(k)
		b.beam("steel", Vector3(1.10, 0.22, fz), Vector3(1.21, 0.15, fz), 0.03)
		b.beam("steel", Vector3(1.09, 0.20, fz), Vector3(1.15, 0.26, fz), 0.022)
	for sz: float in [-0.42, 0.42]:
		b.beam("dark", Vector3(0.80, 0.34, sz), Vector3(1.02, 0.22, sz), 0.055)
		b.box("dark", Vector3(1.02, 0.30, sz), Vector3(0.32, 0.12, 0.04), Vector3(0.0, 0.0, 12.0))
		b.beam("iron", Vector3(1.02, 0.22, sz), Vector3(1.02, 0.58, sz), 0.045)
	# Серп на борту бункера (+Z): рукоять и изогнутое лезвие на крючках.
	var sy := 1.10
	var sz_side := 0.30
	b.beam("oak", Vector3(-0.14, sy - 0.02, sz_side), Vector3(0.10, sy + 0.04, sz_side), 0.045)
	b.ball("oak", Vector3(-0.15, sy - 0.025, sz_side), Vector3(0.032, 0.032, 0.032), 6, 3)
	b.tube("steel", [
		Vector3(0.10, sy + 0.04, sz_side), Vector3(0.22, sy + 0.06, sz_side + 0.005),
		Vector3(0.33, sy + 0.00, sz_side + 0.01), Vector3(0.38, sy - 0.10, sz_side + 0.015),
		Vector3(0.36, sy - 0.20, sz_side + 0.015),
	], 0.024, 8)
	for hz: Array in [[-0.02, 1.08], [0.20, 1.12]]:
		b.box("iron", Vector3(float(hz[0]), float(hz[1]), 0.262), Vector3(0.03, 0.06, 0.075))
	# Мешок зерна на крюке с левого борта (-Z).
	var sack := Vector3(-0.04, 0.86, -0.49)
	b.ball("linen", sack, Vector3(0.15, 0.185, 0.11), 10, 5)
	b.ball("linen", sack + Vector3(0.0, 0.185, 0.0), Vector3(0.068, 0.055, 0.062), 8, 4)
	b.cyl("dark", sack + Vector3(0.0, 0.155, 0.0), 0.052, 0.052, 0.024, 8)
	b.ball("ochre", sack + Vector3(0.0, 0.235, 0.0), Vector3(0.058, 0.045, 0.052), 8, 4)
	b.box("iron", Vector3(-0.04, 0.99, -0.36), Vector3(0.04, 0.035, 0.22))
	b.beam("iron", Vector3(-0.04, 0.99, -0.44), Vector3(-0.04, 1.02, -0.49), 0.028)
	return KvassModels._finish(b, "HarvesterHarvest")
