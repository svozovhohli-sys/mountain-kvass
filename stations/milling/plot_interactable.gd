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
## Визуал — два SurfaceTool-меша на грядку (стебли 720 тр., колосья 672 тр.):
## 16 кустов рядами по 4 на гребнях борозд, по 3 стебля. Масштаб по Y = growth,
## поэтому рост виден без пересборки.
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
## Палитра ржи по стадиям: сочно-зелёные всходы → соломенные стебли → золотые колосья.
const GROW_GREEN := Color(0.30, 0.55, 0.22)
const GROW_STRAW := Color(0.60, 0.62, 0.29)
const RIPE_STRAW := Color(0.74, 0.62, 0.30)
const EAR_GREEN := Color(0.50, 0.64, 0.27)
const EAR_GOLD := Color(0.84, 0.67, 0.25)

## Колыхание ржи: стебли неподвижны (пучок не уходит под грунт), плавно
## покачиваются только колосья — ±1.7° вокруг точки на уровне почвы.
const SWAY_AMPLITUDE := 0.03
const SWAY_SPEED := 1.6

## Посадка рядами по гребням борозд грядки (valley_builder._plot): 4 борозды-валика
## вдоль длинной оси X на z = -0.51, -0.17, 0.17, 0.51, в каждой 4 куста.
## Верх валика y = 0.26, склон опускается на 0.105 к полуширине 0.125.
const ROW_Z: Array[float] = [-0.51, -0.17, 0.17, 0.51]
const ROW_X: Array[float] = [-0.66, -0.22, 0.22, 0.66]
const STALKS_PER_TUFT := 3
const RIDGE_TOP_Y := 0.26
const RIDGE_RISE := 0.105
const RIDGE_HALF_W := 0.125
## Заглубление основания стебля в валик, чтобы низ не парил над почвой.
const STEM_EMBED := 0.015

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
var _ears: MeshInstance3D
var _ear_mesh_up: ArrayMesh
var _ear_mesh_droop: ArrayMesh
var _ear_material: StandardMaterial3D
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
	# После загрузки сейва (F9/сон/меню) грядка сразу показывает сохранённую рожь.
	EventBus.game_loaded.connect(_refresh_visual)
	_refresh_visual()


func _exit_tree() -> void:
	if EventBus.day_changed.is_connected(_on_day_changed):
		EventBus.day_changed.disconnect(_on_day_changed)
	if EventBus.game_loaded.is_connected(_refresh_visual):
		EventBus.game_loaded.disconnect(_refresh_visual)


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

## Рожь: 16 кустов (4 ряда по 4 на гребнях борозд) по 3 стебля — 48 стеблей с
## листьями и колосьями. Стебли и колосья — два меша (2 draw calls на грядку):
## стебли зелёные в росте и соломенные к спелости, колосья появляются с
## середины роста, золотеют и к 100% поникают.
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

	_ear_material = StandardMaterial3D.new()
	_ear_material.albedo_color = EAR_GOLD
	_ear_material.roughness = 0.88
	_ear_material.metallic_specular = 0.12
	_ear_mesh_up = _build_ear_mesh(14.0, 0.0)
	_ear_mesh_droop = _build_ear_mesh(44.0, 0.09)
	_ears = MeshInstance3D.new()
	_ears.name = "Ears"
	_ears.mesh = _ear_mesh_up
	_ears.material_override = _ear_material
	_ears.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_soil_marker.add_child(_ears)


## 16 кустов (4 ряда × 4) на гребнях борозд по 3 стебля — 48 стеблей.
func _stalk_count() -> int:
	return ROW_Z.size() * ROW_X.size()


## Детерминированные точки посадки: ряд на каждой борозде, равный шаг по длине
## и ширине, небольшие отклонения от seed (plot_id), чтобы ряды не были линейкой.
func _stalk_layout() -> Array:
	var out: Array = []
	var seed_v := float(absi(hash(plot_id)) % 997) * 0.01
	var i := 0
	for rz in ROW_Z:
		for rx in ROW_X:
			out.append({
				"x": rx + (_rnd(seed_v, i * 5 + 1) - 0.5) * 0.10,
				"z": float(rz) + (_rnd(seed_v, i * 5 + 2) - 0.5) * 0.03,
				"ridge_z": float(rz),
				"h": 0.82 + 0.12 * _rnd(seed_v, i * 5 + 3),
				"a": _rnd(seed_v, i * 5 + 4) * TAU,
				"seed": seed_v,
				"i": i,
			})
			i += 1
	return out


func _rnd(seed_v: float, k: int) -> float:
	var v := sin(seed_v * 12.9898 + float(k) * 78.233) * 43758.5453
	return v - floor(v)


## Локальная высота (от RyeVisual) поверхности валика под точкой z.
func _ground_y(z: float, ridge_z: float) -> float:
	var rise := clampf(absf(z - ridge_z) / RIDGE_HALF_W, 0.0, 1.0) * RIDGE_RISE
	return RIDGE_TOP_Y - rise - _soil_marker.position.y - STEM_EMBED


## 48 стеблей (16 кустов × 3): основание на валике, лёгкий наклон наружу от
## центра куста. Общие данные для меша стеблей и колосьев, чтобы колосья
## сидели ровно на макушках.
func _stalk_positions() -> Array:
	var out: Array = []
	for raw in _stalk_layout():
		var p: Dictionary = raw
		var seed_v := float(p["seed"])
		var i := int(p["i"])
		for k in STALKS_PER_TUFT:
			var f := i * 31 + k * 3
			var ang := float(p["a"]) + TAU * float(k) / float(STALKS_PER_TUFT) \
				+ (_rnd(seed_v, f) - 0.5) * 0.9
			var r := 0.018 + 0.022 * _rnd(seed_v, f + 1)
			var bx := float(p["x"]) + cos(ang) * r
			var bz := float(p["z"]) + sin(ang) * r * 0.55
			var h := float(p["h"]) * (0.78 + 0.24 * _rnd(seed_v, f + 2))
			var lean := 0.05 + 0.07 * _rnd(seed_v, f + 2)
			var lx := cos(ang) * lean + (0.5 - _rnd(seed_v, f + 4)) * 0.05
			var lz := sin(ang) * lean * 0.7 + (0.5 - _rnd(seed_v, f + 5)) * 0.05
			out.append({
				"bx": bx, "bz": bz, "by": _ground_y(bz, float(p["ridge_z"])),
				"tx": bx + lx, "tz": bz + lz, "h": h,
				"cx": float(p["x"]), "cz": float(p["z"]),
				"ang": ang, "seed": seed_v, "i": i, "k": k,
			})
	return out


func _build_stalk_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	# Без крышек: 6 тр. на сегмент при radial_segments = 3.
	var seg_low := CylinderMesh.new()
	seg_low.top_radius = 0.72
	seg_low.bottom_radius = 1.0
	seg_low.height = 1.0
	seg_low.radial_segments = 3
	seg_low.rings = 1
	seg_low.cap_top = false
	seg_low.cap_bottom = false
	var seg_high := CylinderMesh.new()
	seg_high.top_radius = 0.45
	seg_high.bottom_radius = 1.0
	seg_high.height = 1.0
	seg_high.radial_segments = 3
	seg_high.rings = 1
	seg_high.cap_top = false
	seg_high.cap_bottom = false
	var leaf := CylinderMesh.new()
	leaf.top_radius = 0.0
	leaf.bottom_radius = 1.0
	leaf.height = 1.0
	leaf.radial_segments = 3
	leaf.rings = 1
	leaf.cap_top = false
	leaf.cap_bottom = false
	for raw in _stalk_positions():
		var s: Dictionary = raw
		var base := Vector3(float(s["bx"]), float(s["by"]), float(s["bz"]))
		var tip := Vector3(float(s["tx"]), float(s["by"]) + float(s["h"]), float(s["tz"]))
		var mid := base.lerp(tip, 0.52)
		var d1 := mid - base
		var r1 := 0.0135
		tool.append_from(seg_low, 0, Transform3D(
			_basis_from_y(d1) * Basis.from_scale(Vector3(r1, d1.length(), r1)),
			base + d1 * 0.5))
		var d2 := tip - mid
		var r2 := r1 * 0.72
		tool.append_from(seg_high, 0, Transform3D(
			_basis_from_y(d2) * Basis.from_scale(Vector3(r2, d2.length(), r2)),
			mid + d2 * 0.5))
		# Один узкий лист-клин из нижней половины стебля, вверх и наружу от куста.
		var seed_v := float(s["seed"])
		var i := int(s["i"])
		var k := int(s["k"])
		var la := float(s["ang"]) + (float(k) - 0.5) * 1.1 \
			+ (_rnd(seed_v, i * 17 + k * 5 + 40) - 0.5) * 0.6
		var elev := 0.55 + 0.35 * _rnd(seed_v, i * 17 + k * 5 + 41)
		var ldir := Vector3(cos(la) * cos(elev), sin(elev), sin(la) * cos(elev))
		var llen := 0.24 + 0.12 * _rnd(seed_v, i * 17 + k * 5 + 42)
		var lwid := 0.020 + 0.008 * _rnd(seed_v, i * 17 + k * 5 + 43)
		var lb := _basis_from_y(ldir) \
			* Basis.from_scale(Vector3(lwid, llen, lwid * 0.42))
		tool.append_from(leaf, 0, Transform3D(lb, base + d1 * 0.55 + ldir * (llen * 0.45)))
	return tool.commit()


func _stalk_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = GROW_GREEN
	material.roughness = 0.95
	material.metallic_specular = 0.1
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## Колосья: на каждом из 48 стеблей — веретеновидный колос (5 граней, 10 тр.)
## и веер из 5 плоских остей (5 тр.). tilt_deg — наклон колоса от вертикали
## наружу от куста, droop — насколько опустить его вдоль стебля.
func _build_ear_mesh(tilt_deg: float, droop: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for raw in _stalk_positions():
		var s: Dictionary = raw
		var seed_v := float(s["seed"])
		var i := int(s["i"])
		var k := int(s["k"])
		# Наружу от центра куста (своим наклоном стебель уже сдвинут в tx/tz).
		var out_dir := Vector2(float(s["bx"]) - float(s["cx"]), float(s["bz"]) - float(s["cz"]))
		if out_dir.length() < 0.01:
			out_dir = Vector2(cos(float(s["ang"])), sin(float(s["ang"])))
		out_dir = out_dir.normalized()
		var tilt := deg_to_rad(tilt_deg + (_rnd(seed_v, i * 13 + k * 7 + 3) - 0.5) * 14.0)
		var dir := Vector3(out_dir.x * sin(tilt), cos(tilt), out_dir.y * sin(tilt)).normalized()
		var tip := Vector3(float(s["tx"]), float(s["by"]) + float(s["h"]) - droop * 0.6, float(s["tz"]))
		var side := dir.cross(Vector3.UP)
		if side.length() < 0.05:
			side = Vector3.RIGHT
		side = side.normalized()
		var up2 := side.cross(dir).normalized()
		var elen := 0.10 + 0.03 * _rnd(seed_v, i * 13 + k * 7 + 4)
		var rad := elen * 0.21
		var b0 := tip - dir * 0.015
		var bm := b0 + dir * (elen * 0.44)
		var b1 := b0 + dir * elen
		var ring: Array[Vector3] = []
		for j in 5:
			var a := TAU * float(j) / 5.0 + _rnd(seed_v, i * 13 + k * 7 + 5) * 0.5
			ring.append(bm + (side * cos(a) + up2 * sin(a)) * rad)
		for j in 5:
			var p0 := ring[j]
			var p1 := ring[(j + 1) % 5]
			_add_tri(tool, b0, p0, p1)
			_add_tri(tool, b1, p1, p0)
		# Ости: узкие треугольники, продолжают ось колоса веером.
		for j in 4:
			var ang := TAU * float(j) / 4.0 + _rnd(seed_v, j + 11) * 0.5
			var spread := 0.0 if j == 0 else 0.20
			var ad := (dir + (side * cos(ang) + up2 * sin(ang)) * spread).normalized()
			var alen := 0.055 + 0.035 * _rnd(seed_v, j + 21)
			var rec := ad.cross(up2)
			if rec.length() < 0.05:
				rec = ad.cross(side)
			rec = rec.normalized() * 0.004
			var start := b1 - dir * 0.015
			_add_tri(tool, start + rec, start - rec, start + ad * alen)
	return tool.commit()


func _add_tri(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	tool.set_normal(n)
	tool.add_vertex(a)
	tool.set_normal(n)
	tool.add_vertex(b)
	tool.set_normal(n)
	tool.add_vertex(c)


func _basis_from_y(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var ref := Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD
	var x := ref.cross(y).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


func _refresh_visual() -> void:
	if _visual == null:
		return
	var plot := WorldState.get_plot(plot_id)
	var has_crop := not String(plot.get("crop", "")).is_empty()
	_visual.visible = has_crop
	if _ears != null:
		_ears.visible = false
	if not has_crop:
		return
	var growth := clampf(float(plot.get("growth", 0.0)), GROWTH_START, 1.0)
	var t := inverse_lerp(GROWTH_START, 1.0, growth)
	# 0.2 роста — низкие зелёные рядки, 1.0 — высокий стеблестой. XZ не
	# масштабируем: ряды остаются на гребнях борозд, куст не расползается.
	var plant_scale := Vector3(1.0, lerpf(0.28, 1.0, t), 1.0)
	_visual.scale = plant_scale
	var stem_col := GROW_GREEN.lerp(GROW_STRAW, smoothstep(0.45, 0.85, t))
	stem_col = stem_col.lerp(RIPE_STRAW, smoothstep(0.85, 1.0, t))
	var sm := _visual.material_override as StandardMaterial3D
	if sm != null:
		sm.albedo_color = stem_col
	if _ears == null:
		return
	var ear_t := smoothstep(0.26, 0.6, t)
	_ears.visible = ear_t > 0.02
	if not _ears.visible:
		return
	# Тот же масштаб, что у стеблей: колос сидит ровно на макушке стебля.
	_ears.scale = plant_scale
	var ear_col := EAR_GREEN.lerp(EAR_GOLD, smoothstep(0.5, 0.94, t))
	_ear_material.albedo_color = ear_col
	_ears.mesh = _ear_mesh_droop if growth >= RIPE_THRESHOLD else _ear_mesh_up


## Покачиваются только колосья, вокруг точки на уровне почвы: стебли
## неподвижны, поэтому пучок никогда не уходит под грунт.
func _animate_sway() -> void:
	if _ears == null or not _ears.visible:
		return
	var phase := _sway_time * SWAY_SPEED
	_ears.rotation.z = sin(phase) * SWAY_AMPLITUDE
	_ears.rotation.x = sin(phase * 0.63 + 1.1) * SWAY_AMPLITUDE * 0.6
