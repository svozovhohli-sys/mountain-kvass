class_name PlotInteractable
extends StationInteractable
## Грядка ржи (plot_01..plot_06). Одна кнопка на состояние, мини-игры нет:
## действие бинарное — посадить / полить / собрать.
##
## Состояние живёт только в WorldState.plots[plot_id]:
##   crop=""            — пустая грядка, [E] сажает 1 rye_seeds;
##   crop="rye"         — растёт (growth 0.2 → 1.0), [E] поливает из ведра;
##   growth >= 1.0      — созрела, [E] даёт +3 rye_grain и снова пустеет.
##
## Рост: по времени, пока грядка полита (GROWTH_PER_SECOND), плюс крупный
## скачок на новый день (advance_day / сон) — чтобы ждать не приходилось
## реальные полчаса. Полив на новый день сбрасывается в WorldState.
##
## Визуал — один SurfaceTool-меш из 6 колосков на грядку: 6 draw calls на все
## грядки, а не 36. Масштаб меша = growth, поэтому рост виден без пересборки.

const CROP_ID := "rye"
const HARVEST_ITEM := "rye_grain"
const HARVEST_QTY := 3
const SEED_ITEM := "rye_seeds"
const WATER_ITEM := "water_bucket"

const GROWTH_START := 0.2
const GROWTH_PER_SECOND := 0.02
const GROWTH_PER_DAY_WATERED := 0.5
const GROWTH_PER_DAY_DRY := 0.4
const GROWTH_TICK := 0.5
const RIPE_THRESHOLD := 0.999

const STALK_HEIGHT := 0.8
const STALK_COLOR := Color(0.66, 0.63, 0.28)

## Колыхание ржи: мягкий маятник по Z (и чуть по X), амплитуда ~3°. Дёшево —
## только rotation у меша, ни скелетов, ни шейдеров, ни пересборки геометрии.
const SWAY_AMPLITUDE := 0.055
const SWAY_SPEED := 1.6

@export var plot_id: String = "plot_01"

var _visual: MeshInstance3D
var _soil_marker: Node3D
var _grow_accum := 0.0
var _sway_time := 0.0


func _ready() -> void:
	super._ready()
	_build_visual()
	# Свой сдвиг фазы у каждой грядки: шесть грядок не качаются синхронно.
	_sway_time = float(absi(hash(plot_id)) % 628) * 0.01
	EventBus.day_changed.connect(_on_day_changed)
	_refresh_visual()


func _exit_tree() -> void:
	if EventBus.day_changed.is_connected(_on_day_changed):
		EventBus.day_changed.disconnect(_on_day_changed)


# ---------------------------------------------------------------------------
# Подсказки и действие
# ---------------------------------------------------------------------------

func get_prompt(player: Node) -> String:
	var plot := WorldState.get_plot(plot_id)
	if String(plot.get("crop", "")).is_empty():
		if WorldState.get_item_count(SEED_ITEM) > 0:
			return "[E] Посадить рожь"
		return "Нужны семена ржи"
	if is_ripe():
		return "[E] Собрать рожь (+%d)" % HARVEST_QTY
	if not bool(plot.get("watered", false)):
		if has_input(player, WATER_ITEM):
			return "[E] Полить рожь"
		return "Рожь хочет пить — нужно ведро воды"
	return "Рожь растёт: %d%%" % int(round(float(plot.get("growth", 0.0)) * 100.0))


func interact(player: Node) -> void:
	if not WorldState.try_claim(station_id, 0):
		EventBus.notification.emit("Грядка занята")
		return

	var plot := WorldState.get_plot(plot_id)
	var acted := false
	if String(plot.get("crop", "")).is_empty():
		acted = plant()
	elif is_ripe():
		acted = harvest(player)
	else:
		acted = water(player)

	WorldState.release(station_id, 0)
	if acted:
		_refresh_visual()


# ---------------------------------------------------------------------------
# Действия (публичные: их же дёргает test_step3)
# ---------------------------------------------------------------------------

func plant() -> bool:
	var plot := WorldState.get_plot(plot_id)
	if not String(plot.get("crop", "")).is_empty():
		return false
	if not consume_item(SEED_ITEM, 1):
		EventBus.notification.emit("Нет семян ржи")
		return false

	WorldState.apply_intent({
		"action": "set_plot",
		"plot_id": plot_id,
		"data": {"crop": CROP_ID, "growth": GROWTH_START, "watered": false},
	})
	EventBus.notification.emit("Рожь посеяна")
	return true


func water(player: Node) -> bool:
	var plot := WorldState.get_plot(plot_id)
	if String(plot.get("crop", "")).is_empty():
		return false
	if bool(plot.get("watered", false)):
		return false
	if not has_input(player, WATER_ITEM):
		EventBus.notification.emit("Нужно ведро воды из ручья")
		return false
	if not take_input(player, WATER_ITEM):
		return false

	WorldState.apply_intent({
		"action": "set_plot",
		"plot_id": plot_id,
		"data": {"watered": true},
	})
	EventBus.notification.emit("Грядка полита")
	return true


func harvest(player: Node) -> bool:
	if not is_ripe():
		return false
	var result: Dictionary = WorldState.apply_intent({
		"action": "set_plot",
		"plot_id": plot_id,
		"data": {"crop": "", "growth": 0.0, "watered": false},
	})
	if not bool(result.get("ok", false)):
		return false
	WorldState.apply_intent({"action": "add_item", "item_id": HARVEST_ITEM, "qty": HARVEST_QTY})
	EventBus.notification.emit("Собрано зерно: +%d" % HARVEST_QTY)
	return true


func is_ripe() -> bool:
	var plot := WorldState.get_plot(plot_id)
	return not String(plot.get("crop", "")).is_empty() \
		and float(plot.get("growth", 0.0)) >= RIPE_THRESHOLD


# ---------------------------------------------------------------------------
# Рост
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_sway_time += delta
	_animate_sway()

	var plot := WorldState.get_plot(plot_id)
	if String(plot.get("crop", "")).is_empty() \
			or float(plot.get("growth", 0.0)) >= 1.0 \
			or not bool(plot.get("watered", false)):
		_grow_accum = 0.0
		return

	_grow_accum += delta
	if _grow_accum < GROWTH_TICK:
		return
	var growth := minf(float(plot.get("growth", 0.0)) + _grow_accum * GROWTH_PER_SECOND, 1.0)
	_grow_accum = 0.0
	WorldState.apply_intent({
		"action": "set_plot",
		"plot_id": plot_id,
		"data": {"growth": growth},
	})
	_refresh_visual()


func _on_day_changed(_day: int, _time_of_day: float) -> void:
	var plot := WorldState.get_plot(plot_id)
	if String(plot.get("crop", "")).is_empty() or float(plot.get("growth", 0.0)) >= 1.0:
		return
	# advance_day сам сбрасывает полив, поэтому «политость» смотрим до сна
	# по факту: сухая грядка тоже подрастает за день, просто медленнее.
	var step := GROWTH_PER_DAY_WATERED if bool(plot.get("watered", false)) else GROWTH_PER_DAY_DRY
	WorldState.apply_intent({
		"action": "set_plot",
		"plot_id": plot_id,
		"data": {"growth": minf(float(plot.get("growth", 0.0)) + step, 1.0)},
	})
	_refresh_visual()


# ---------------------------------------------------------------------------
# Визуал
# ---------------------------------------------------------------------------

func _build_visual() -> void:
	_soil_marker = Node3D.new()
	_soil_marker.name = "RyeVisual"
	_soil_marker.position = Vector3(0.0, 0.18, 0.0)
	add_child(_soil_marker)

	_visual = MeshInstance3D.new()
	_visual.name = "Stalks"
	_visual.mesh = _build_stalk_mesh()
	_visual.material_override = _stalk_material()
	_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_soil_marker.add_child(_visual)


## Шесть колосков в одной SurfaceTool-геометрии: 1 draw call на грядку.
func _build_stalk_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spike := CylinderMesh.new()
	spike.top_radius = 0.0
	spike.bottom_radius = 0.035
	spike.height = STALK_HEIGHT
	spike.radial_segments = 4
	spike.rings = 1
	var offsets := [
		Vector3(-0.55, 0.0, -0.30), Vector3(-0.05, 0.0, -0.42),
		Vector3(0.48, 0.0, -0.26), Vector3(-0.42, 0.0, 0.26),
		Vector3(0.10, 0.0, 0.40), Vector3(0.58, 0.0, 0.18),
	]
	var index := 0
	for offset in offsets:
		var lean := deg_to_rad(-8.0 + float(index) * 3.0)
		var basis := Basis(Vector3.BACK, lean) if index % 2 == 0 else Basis(Vector3.RIGHT, lean)
		basis = basis * Basis(Vector3.UP, float(index) * 0.9)
		basis = basis.scaled(Vector3(1.0, 1.0, 1.0))
		tool.append_from(spike, 0, Transform3D(basis, offset + Vector3(0.0, STALK_HEIGHT * 0.5, 0.0)))
		index += 1
	return tool.commit()


func _stalk_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = STALK_COLOR
	material.roughness = 1.0
	return material


func _refresh_visual() -> void:
	if _visual == null:
		return
	var plot := WorldState.get_plot(plot_id)
	var has_crop := not String(plot.get("crop", "")).is_empty()
	_visual.visible = has_crop
	if not has_crop:
		return
	var growth := clampf(float(plot.get("growth", 0.0)), GROWTH_START, 1.0)
	# 0.2 роста — едва проклюнувшиеся всходы, 1.0 — полный рост.
	var scale_y := lerpf(0.35, 1.0, inverse_lerp(GROWTH_START, 1.0, growth))
	_visual.scale = Vector3(1.0, scale_y, 1.0)
	var tint := Color(0.55, 0.62, 0.30).lerp(STALK_COLOR, inverse_lerp(GROWTH_START, 1.0, growth))
	var material := _visual.material_override as StandardMaterial3D
	if material != null:
		material.albedo_color = tint


## Маятник: колосья клонятся от корня (пивот меша — на уровне почвы).
func _animate_sway() -> void:
	if _visual == null or not _visual.visible:
		return
	var phase := _sway_time * SWAY_SPEED
	_visual.rotation.z = sin(phase) * SWAY_AMPLITUDE
	_visual.rotation.x = sin(phase * 0.63 + 1.1) * SWAY_AMPLITUDE * 0.5
