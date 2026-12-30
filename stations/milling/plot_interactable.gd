class_name PlotInteractable
extends StationInteractable
## Грядка ржи (plot_01..plot_06). Одна кнопка на состояние, мини-игры нет:
## действие бинарное — посадить / полить / собрать.
##
## Состояние живёт только в WorldState.plots[plot_id]:
##   crop=""            — пустая грядка, [E] сажает 1 rye_seeds;
##   crop="rye"         — растёт (growth 0.2 → 1.0), [E] поливает из ведра,
##                        [R] сыплет удобрение (fertilizer) и разом двигает рост;
##   growth >= 1.0      — созрела, [E] даёт +1 rye_grain и снова пустеет.
##
## Качество грядки (plot.quality, 0..1) при сборе уходит в
## WorldState.batch_quality["grain"] и потом влияет на цену кваса: хорошая
## прополка держит 1.0, плохая снижает, удобрение возвращает часть.
##
## Рост: по времени, пока грядка полита (GROWTH_PER_SECOND), плюс крупный
## скачок на новый день (advance_day / сон) — чтобы ждать не приходилось
## реальные полчаса. Полив на новый день сбрасывается в WorldState.
## Сбор первой ржи двигает сюжет (Story.on_rye_harvested): веха grow_rye
## закрывается, и маркер QuestGuide уезжает с грядки.
##
## Визуал — один SurfaceTool-меш из 6 колосков на грядку: 6 draw calls на все
## грядки, а не 36. Масштаб меша = growth, поэтому рост виден без пересборки.
##
## Затаптывание: по растущей ржи нельзя бегать. Два прохода по грядке
## (с паузой не меньше TRAMPLE_COOLDOWN) или прыжок прямо на неё ломают рожь —
## она сбрасывается в пустую грядку, а семена снова падают рядом с грядкой.
## Игрок «на ржи», когда стоит на её коллайдере: рядом с грядкой ([E] полить
## или собрать) зона не срабатывает, иначе полив ломал бы собственный урожай.

const WeedingScript := preload("res://ui/minigames/weeding_minigame.gd")

const CROP_ID := "rye"
const HARVEST_ITEM := "rye_grain"
const HARVEST_QTY := 1
const SEED_ITEM := "rye_seeds"
const WATER_ITEM := "water_bucket"
## Удобрение: 1 шт. на грядку, сразу +50% роста. Стартовый запас — в наборе
## Степана (StepanNpc.STARTER_ITEMS).
const FERTILIZER_ITEM := "fertilizer"
const FERTILIZER_BOOST := 0.5

## Качество грядки (plot.quality, 0..1) при сборе уезжает в
## WorldState.batch_quality["grain"] и влияет на цену партии. Хорошая прополка
## держит его на 1.0, плохая — снижает, удобрение частично возвращает.
const PLOT_QUALITY_MAX := 1.0
const WEED_FAIL_PENALTY := 0.2
const FERTILIZER_QUALITY_BONUS := 0.15

const GROWTH_START := 0.2
## Полный рост политой ржи — 100 с реального времени (в 2.5 раза дольше
## прежних 40 с): урожай не «выскакивает» на глазах, а удобрение и сон
## реально экономят игроку время.
const GROWTH_PER_SECOND := 0.008
const GROWTH_PER_DAY_WATERED := 0.5
const GROWTH_PER_DAY_DRY := 0.4
## Парник (станок «Парник» на верстаке): рожь растёт вдвое быстрее — и по
## времени, и за день.
const GREENHOUSE_MACHINE := "greenhouse"
const GREENHOUSE_GROWTH_MULT := 2.0


## Множитель роста ржи: 2.0 с построенным парником (WorldState.machines_built),
## иначе 1.0. Статический — его же проверяет тест.
static func growth_multiplier() -> float:
	var loop := Engine.get_main_loop()
	if not (loop is SceneTree):
		return 1.0
	var world: Node = (loop as SceneTree).root.get_node_or_null("WorldState")
	if world == null:
		return 1.0
	var built: Variant = world.get("machines_built")
	if built is Array and (built as Array).has(GREENHOUSE_MACHINE):
		return GREENHOUSE_GROWTH_MULT
	return 1.0
const GROWTH_TICK := 0.5
const RIPE_THRESHOLD := 0.999

const STALK_HEIGHT := 0.8
const STALK_COLOR := Color(0.66, 0.63, 0.28)

## Колыхание ржи: мягкий маятник по Z (и чуть по X), амплитуда ~3°. Дёшево —
## только rotation у меша, ни скелетов, ни шейдеров, ни пересборки геометрии.
const SWAY_AMPLITUDE := 0.055
const SWAY_SPEED := 1.6

## Затаптывание ржи.
## TRAMPLE_HITS проходов (каждый не раньше чем через TRAMPLE_COOLDOWN секунд)
## ломают рожь; приземление с прыжка — сразу.
## Возврат семян равен расходу на посадку (1), иначе посадка и затаптывание
## превращаются в бесконечный источник семян.
const TRAMPLE_SEEDS := 1
const TRAMPLE_HITS := 2
const TRAMPLE_COOLDOWN := 0.7
## Игрок считается стоящим на ржи, если его ноги не ниже кромки коллайдера
## грядки (верх = collider_offset_y + collider_size.y / 2) с этим допуском.
const TRAMPLE_FEET_MARGIN := 0.15
## Падение быстрее этого (м/с) на входе в зону — приземление с прыжка.
const TRAMPLE_JUMP_SPEED := -1.5

@export var plot_id: String = "plot_01"

var _visual: MeshInstance3D
var _soil_marker: Node3D
var _grow_accum := 0.0
var _sway_time := 0.0
## Кэш игрока: поиск по группе — один раз, дальше только проверка позиции.
var _player_ref: Node3D
var _trample_hits := 0
var _trample_cooldown := 0.0
var _on_rye := false
var _airborne_over_rye := false
## Игрок, который полил через прополку: нужен при применении результата.
var _weed_player: Node = null


func _ready() -> void:
	super._ready()
	# Пахарь (HarvesterProp) обходит грядки по группе "plots".
	add_to_group("plots")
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

func get_prompt(_player: Node) -> String:
	var plot := WorldState.get_plot(plot_id)
	if String(plot.get("crop", "")).is_empty():
		if has_input(SEED_ITEM):
			return "[E] Посадить рожь"
		return "Нужны семена ржи"
	if is_ripe():
		return "[E] Собрать рожь (+%d)" % HARVEST_QTY
	if not bool(plot.get("watered", false)):
		if has_input(WATER_ITEM):
			return "[E] Прополоть и полить рожь"
		return "Рожь хочет пить — нужно ведро воды"
	# Рожь зреет по времени: пока ждём, у игрока есть другие дела во дворе.
	return "Рожь растёт: %d%%" % int(round(float(plot.get("growth", 0.0)) * 100.0))


## [R] на растущей грядке: удобрение из инвентаря ускоряет рост.
func get_alt_prompt(_player: Node) -> String:
	if not can_fertilize():
		return ""
	return "[R] Удобрить рожь (+%d%% роста)" % int(round(FERTILIZER_BOOST * 100.0))


func alt_interact(player: Node) -> void:
	if not can_fertilize():
		return
	if not WorldState.try_claim(station_id, 0):
		EventBus.notification.emit("Грядка занята")
		return
	var acted := fertilize(player)
	WorldState.release(station_id, 0)
	if acted:
		_refresh_visual()


func interact(player: Node) -> void:
	if _needs_weeding(player):
		# Полив идёт через прополку: мини-игра открывается в базовом конвейере станции.
		super.interact(player)
		return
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

## Растущая непролитая рожь + ведро в руках/тачке: полив идёт через прополку.
func _needs_weeding(_player: Node) -> bool:
	var plot := WorldState.get_plot(plot_id)
	return not String(plot.get("crop", "")).is_empty() \
		and not is_ripe() \
		and not bool(plot.get("watered", false)) \
		and has_input(WATER_ITEM)


func _build_minigame(player: Node) -> MinigameBase:
	if not _needs_weeding(player):
		return null
	_weed_player = player
	return WeedingScript.new()


func _apply_minigame_result(result: Dictionary) -> void:
	var player := _weed_player
	_weed_player = null
	if String(result.get("value", "")) != "ok":
		# Сорняки остались: грядка хуже, и полив отложен до следующей попытки.
		_apply_quality_penalty(WEED_FAIL_PENALTY)
		EventBus.notification.emit("Сорняки не выполоты — полив отложен, грядка заросла")
		return
	# Числовое качество прополки (0..1, штраф за выдернутые колосья уже учтён)
	# уходит в качество грядки, а при сборе — в WorldState.batch_quality["grain"].
	# Так же хранят своё качество бочка («smoke») и котёл («boil_quality»).
	_set_plot_quality(float(result.get("quality", PLOT_QUALITY_MAX)))
	EventBus.notification.emit("Грядка прополота")
	if water(player):
		_refresh_visual()


## Текущее качество грядки (0..1). Нет ключа — грядка здорова.
func _plot_quality() -> float:
	var plot := WorldState.get_plot(plot_id)
	return clampf(float(plot.get("quality", PLOT_QUALITY_MAX)), 0.0, PLOT_QUALITY_MAX)


func _set_plot_quality(value: float) -> void:
	WorldState.apply_intent({
		"action": "set_plot",
		"plot_id": plot_id,
		"data": {"quality": clampf(value, 0.0, PLOT_QUALITY_MAX)},
	})


func _apply_quality_penalty(amount: float) -> void:
	_set_plot_quality(_plot_quality() - maxf(amount, 0.0))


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
		"data": {
			"crop": CROP_ID, "growth": GROWTH_START, "watered": false,
			"quality": PLOT_QUALITY_MAX,
		},
	})
	_grace_trample()
	EventBus.notification.emit("Рожь посеяна")
	return true


func water(_player: Node) -> bool:
	var plot := WorldState.get_plot(plot_id)
	if String(plot.get("crop", "")).is_empty():
		return false
	if bool(plot.get("watered", false)):
		return false
	if not has_input(WATER_ITEM):
		EventBus.notification.emit("Нужно ведро воды из колодца или ручья")
		return false
	if not take_input(WATER_ITEM):
		return false

	WorldState.apply_intent({
		"action": "set_plot",
		"plot_id": plot_id,
		"data": {"watered": true},
	})
	_grace_trample()
	EventBus.notification.emit("Грядка полита")
	return true


func harvest(_player: Node) -> bool:
	if not is_ripe():
		return false
	# Качество грядки уходит в партию: именно из этого зерна потом варят квас.
	var grain_quality := _plot_quality()
	var result: Dictionary = WorldState.apply_intent({
		"action": "set_plot",
		"plot_id": plot_id,
		"data": {
			"crop": "", "growth": 0.0, "watered": false,
			"quality": PLOT_QUALITY_MAX,
		},
	})
	if not bool(result.get("ok", false)):
		return false
	WorldState.batch_quality["grain"] = grain_quality
	# Урожай — физический: в руки, в тачку или кучкой у грядки.
	give_output(HARVEST_ITEM, HARVEST_QTY)
	EventBus.notification.emit(
		"Собрано зерно: +%d (качество %d%%)" % [HARVEST_QTY, int(round(grain_quality * 100.0))]
	)
	# Зерно уже в мире — закрываем веху grow_rye. Story сам не даст
	# откатить чужую веху и сам разошлёт EventBus.quest_updated (маркер уедет).
	Story.on_rye_harvested()
	return true


## Растущую рожь можно удобрить: 1 fertilizer из рук/тачки — +50% роста.
func can_fertilize(_player: Node = null) -> bool:
	var plot := WorldState.get_plot(plot_id)
	return not String(plot.get("crop", "")).is_empty() \
		and not is_ripe() \
		and has_input(FERTILIZER_ITEM)


func fertilize(_player: Node = null) -> bool:
	var plot := WorldState.get_plot(plot_id)
	if String(plot.get("crop", "")).is_empty() or is_ripe():
		return false
	if not take_input(FERTILIZER_ITEM):
		EventBus.notification.emit("Нет удобрения — купите в лавке у дороги")
		return false

	WorldState.apply_intent({
		"action": "set_plot",
		"plot_id": plot_id,
		"data": {
			"growth": minf(float(plot.get("growth", 0.0)) + FERTILIZER_BOOST, 1.0),
			"quality": minf(_plot_quality() + FERTILIZER_QUALITY_BONUS, PLOT_QUALITY_MAX),
		},
	})
	_grace_trample()
	EventBus.notification.emit("Грядка удобрена: рожь подросла")
	return true


func is_ripe() -> bool:
	var plot := WorldState.get_plot(plot_id)
	return not String(plot.get("crop", "")).is_empty() \
		and float(plot.get("growth", 0.0)) >= RIPE_THRESHOLD


# ---------------------------------------------------------------------------
# Затаптывание (публичные: их же дёргают тесты)
# ---------------------------------------------------------------------------

## Один проход по ржи. true — рожь сломалась (грядка пуста, семена у игрока).
func trample(hits: int = 1) -> bool:
	var plot := WorldState.get_plot(plot_id)
	if hits <= 0 or String(plot.get("crop", "")).is_empty():
		return false
	_trample_hits += hits
	if _trample_hits < TRAMPLE_HITS:
		EventBus.notification.emit("Рожь примята — ещё раз, и сломается")
		return false
	_trample_hits = 0
	return break_crop()


## Сломать рожь: грядка снова пустая и вскопанная, семена — в мир.
func break_crop() -> bool:
	var plot := WorldState.get_plot(plot_id)
	if String(plot.get("crop", "")).is_empty():
		return false
	var result: Dictionary = WorldState.apply_intent({
		"action": "set_plot",
		"plot_id": plot_id,
		"data": {
			"crop": "", "growth": 0.0, "watered": false,
			"quality": PLOT_QUALITY_MAX,
		},
	})
	if not bool(result.get("ok", false)):
		return false
	give_output(SEED_ITEM, TRAMPLE_SEEDS)
	EventBus.notification.emit("Рожь затоптана. Семена подобраны: +%d" % TRAMPLE_SEEDS)
	_refresh_visual()
	return true


# ---------------------------------------------------------------------------
# Затаптывание: следим, кто стоит на грядке
# ---------------------------------------------------------------------------

func _tick_trample(delta: float) -> void:
	if _trample_cooldown > 0.0:
		_trample_cooldown = maxf(0.0, _trample_cooldown - delta)

	var plot := WorldState.get_plot(plot_id)
	if String(plot.get("crop", "")).is_empty():
		_reset_trample()
		return

	var player := _player()
	if player == null or not _stands_on_rye(player):
		# Сошёл с грядки — «прыжок на рожь» больше не считается.
		_on_rye = false
		_airborne_over_rye = false
		return

	# В прыжке над рожью: шаг засчитываем только после приземления, а быстрое
	# падение запоминаем — это и есть «прыжок на рожь».
	if not player.is_on_floor():
		var velocity: Vector3 = player.get("velocity")
		if velocity.y <= TRAMPLE_JUMP_SPEED:
			_airborne_over_rye = true
		return

	if _on_rye:
		return
	_on_rye = true

	# Приземление с прыжка ломает рожь сразу, минуя счётчик проходов.
	if _airborne_over_rye:
		_airborne_over_rye = false
		_trample_hits = 0
		break_crop()
		return

	# Шаг по ржи: cooldown не даёт одному проходу засчитаться дважды.
	if _trample_cooldown > 0.0:
		return
	_trample_cooldown = TRAMPLE_COOLDOWN
	trample(1)


## Игрок «на ржи»: по горизонтали внутри пятна грядки, по высоте — на её
## коллайдере. Рядом с грядкой ([E] полить/собрать) зона не срабатывает:
## коллайдер отодвигает игрока на радиус капсулы за край пятна.
func _stands_on_rye(player: Node3D) -> bool:
	var size := collider_size if collider_size != Vector3.ZERO else Vector3(2.2, 0.6, 1.6)
	var local := to_local(player.global_position)
	var feet_level := collider_offset_y + size.y * 0.5 - TRAMPLE_FEET_MARGIN
	if local.y < feet_level:
		return false
	return absf(local.x) <= size.x * 0.5 and absf(local.z) <= size.z * 0.5


func _player() -> Node3D:
	if _player_ref == null or not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as Node3D
	return _player_ref


func _reset_trample() -> void:
	_trample_hits = 0
	_on_rye = false
	_airborne_over_rye = false


## Игрок только что работал на грядке руками (посадил/полил): его шаг по ней
## не считается — иначе можно «затоптать» рожь, стоя на ней во время полива.
func _grace_trample() -> void:
	_trample_hits = 0
	_trample_cooldown = TRAMPLE_COOLDOWN


# ---------------------------------------------------------------------------
# Рост
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_sway_time += delta
	_animate_sway()
	_tick_trample(delta)

	var plot := WorldState.get_plot(plot_id)
	if String(plot.get("crop", "")).is_empty() \
			or float(plot.get("growth", 0.0)) >= 1.0 \
			or not bool(plot.get("watered", false)):
		_grow_accum = 0.0
		return

	_grow_accum += delta
	if _grow_accum < GROWTH_TICK:
		return
	var growth := minf(float(plot.get("growth", 0.0)) + _grow_accum * GROWTH_PER_SECOND * growth_multiplier(), 1.0)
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
	# WorldState шлёт day_changed ДО сброса полива (dry_plots), поэтому здесь
	# watered ещё правдив: политой грядке достаётся «политый» прирост, сухой —
	# меньший. Так же ведут себя сон, естественная полночь и трата времени.
	var step := (GROWTH_PER_DAY_WATERED if bool(plot.get("watered", false)) else GROWTH_PER_DAY_DRY) * growth_multiplier()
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
