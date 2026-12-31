class_name BrewingMinigame
extends Minigame3DBase
## Варка сусла у котла (3D-процесс, `Minigame3DBase`).
##
## Игрок стоит у котла от первого лица, прицел в центре, руки не рисуем:
## процедурные медный обод котла, сусло, деревянная ложка, пар, пузыри, брызги
## и (после урока бабки Нины) лоток с ягодами и травами.
##
## ЛКМ (Q) — зажать, наведясь на котёл, и вести прицел по кругу внутри сусла:
## угловая скорость 1.2–4.5 рад/с копит прогресс (12 с до готовности), быстрее
## 4.5 — брызги: предупреждение и штраф к качеству до 0.3. Прогресс темнит
## сусло от светлого к янтарному.
##
## Добавки: лоток открывается только после урока бабки Нины
## (`Story.FLAG_FORAGE_LESSON`): до него в игре нет ни лотка, ни целей, ни намёков.
## ЛКМ (Q) по кучке берёт ягоды/травы (только реально доступные через ItemAccess:
## руки, ближайшая тачка, кузов), ЛКМ (Q) по котлу или отпускание над котлом —
## бросок по дуге; ПКМ (X) возвращает. Одна добавка на партию: новая заменяет
## прошлую, сусло окрашивается (рубин / зелень). Списание — в станции (boil()).
##
## Авто-помешивание (context["auto_stir"] = true, «Мешалка сусла»): ложка крутится
## сама, брызг нет, качество 100%, когда прогресс заполнен (12 с) — партия
## закрывается сама; добавки можно бросать, пока идёт авто-помешивание.
##
## Результат: { "value": "ok" | "weak", "quality": 0..1, "progress": 0..1,
##              "additive": "" | "berry" | "herbal" }.
## "ok" — прогресс заполнен и качество не ниже OK_QUALITY; "weak" — иначе.
## Качество — доля прогресса за вычетом штрафа за брызги (у авто — прогресс).
## Таймер 35 с: истёк у котла — weak с качеством 0 (котёл цел); истёк вдали
## (≥4 м) или качество <20% вдали — взрыв/поломка котла до ремонта
## (1 доска + 1 лом), сырьё сгорает, результата нет.

const TIME_LIMIT := 35.0
const CALM_MIN_SPEED := 1.2
const CALM_MAX_SPEED := 4.5
const SPEED_SMOOTH := 8.0
const CALM_NEED := 12.0
const SPLASH_PENALTY_RATE := 0.02
const MAX_SPLASH_PENALTY := 0.3
const SPLASH_FLASH := 0.6
const OK_QUALITY := 0.5
const AUTO_SPIN_SPEED := 2.6
const SPEED_BAR_MAX := 6.0
## Минимальный радиус круга прицела: ближе к центру угол не считаем (как в 2D).
const MIN_TURN_RADIUS := 0.045
## Насколько можно выйти за край сусла, продолжая мешать.
const GRAB_MARGIN := 0.06
const FLY_TIME := 0.35
const ADDITIVE_SPLASH_TIME := 0.8
const ADDITIVE_BURST := 14
const NOTE_TIME := 2.0
const BUBBLES := 6

## Локальные координаты станка (котёл смотрит в +Z модели).
const WORT_Y := 0.905
const WORT_RADIUS := 0.348
const POT_TARGET := Vector3(0.0, 0.97, 0.0)
const POT_TARGET_RADIUS := 0.40
const POT_CENTER := Vector3(0.0, 0.905, 0.0)
const PIN_LOCAL := Vector3(0.0, 1.95, 0.35)
## Лоток добавок — столик слева от котла.
const TRAY_X := -0.82
const TRAY_Z := 0.44
const TRAY_TOP_Y := 0.74
const BERRY_TARGET := Vector3(-1.04, 0.84, 0.44)
const HERB_TARGET := Vector3(-0.60, 0.84, 0.44)
const TRAY_RADIUS := 0.12
const ITEM_TITLES := {"forest_berries": "Ягоды", "wild_herbs": "Травы"}
const ADDITIVE_BY_ITEM := {"forest_berries": "berry", "wild_herbs": "herbal"}
const ITEM_BY_TARGET := {"berries": "forest_berries", "herbs": "wild_herbs"}
const TARGET_BY_ITEM := {"forest_berries": "berries", "wild_herbs": "herbs"}
const TARGET_BY_ADDITIVE := {"berry": "berries", "herbal": "herbs"}
const ADDITIVE_TITLE := {"berry": "Ягоды", "herbal": "Травы"}

const COL_LIQUID_LIGHT := Color(0.96, 0.84, 0.46)
const COL_LIQUID_AMBER := Color(0.66, 0.30, 0.06)
const COL_BERRY := Color(0.62, 0.08, 0.20)
const COL_HERB := Color(0.36, 0.60, 0.20)
const COL_GOOD := Color(0.42, 0.72, 0.32)
const COL_BAD := Color(0.96, 0.34, 0.24)
const COL_GOLD := Color(0.95, 0.78, 0.30)
const COL_WARM := Color(0.93, 0.66, 0.26)
const BUBBLE_SPOTS := [
	Vector2(0.07, 0.05), Vector2(-0.12, 0.10), Vector2(0.16, -0.08),
	Vector2(-0.05, -0.17), Vector2(-0.19, -0.03), Vector2(0.03, 0.19),
]

var _progress := 0.0
var _shown_progress := 0.0
var _splash_penalty := 0.0
var _time := 0.0
var _flash := 0.0
var _finished := false
var _auto_stir := false
var _stir_hold := false
var _has_angle := false
var _last_angle := 0.0
var _speed := 0.0
var _pointer := POT_CENTER + Vector3(0.17, 0.0, 0.12)
var _spoon_in_pot := false
var _aim_valid := false
var _rng := RandomNumberGenerator.new()

## "" / "berry" / "herbal" — что сейчас в котле.
var _additive := ""
var _additive_mix := 0.0
var _splash_left := 0.0
var _drop_acc := 0.0
## Предмет, который держим/бросаем ("" — ничего).
var _held_item := ""
var _taken_from_press := false
var _note := ""
var _note_color := COL_GOOD
var _note_time := 0.0

## Визуал: обод, сусло, ложка, пузыри, пар, лоток, переносимые добавки, капли.
var _pot_ring: Node3D = null
var _wort_mesh: MeshInstance3D = null
var _wort_mat: StandardMaterial3D = null
var _spoon_node: Node3D = null
var _spoon_pos := Vector3.ZERO
var _bubbles: Array[MeshInstance3D] = []
var _steam: CPUParticles3D = null
var _tray_node: Node3D = null
var _berry_pile: Node3D = null
var _herb_pile: Node3D = null
var _carry_nodes: Dictionary = {}
var _drop_mesh: SphereMesh = null
var _drop_mat: StandardMaterial3D = null
## Капли: {node, vel, t, ttl}.
var _fx: Array[Dictionary] = []
## Брошенные в котёл добавки: {node, item, from, to, t}.
var _flying: Array[Dictionary] = []


func auto_result() -> Dictionary:
	return {"value": "ok", "quality": 1.0, "progress": 1.0, "additive": ""}


func _open() -> void:
	if not context.has("time_limit"):
		context["time_limit"] = TIME_LIMIT
	super._open()


# ---------------------------------------------------------------------------
# Сборка 3D-сцены у котла (процедурно из материалов KvassModels)
# ---------------------------------------------------------------------------

func _build_scene() -> void:
	_rng.randomize()
	_auto_stir = bool(context.get("auto_stir", false))
	_progress = 0.0
	_shown_progress = 0.0
	_splash_penalty = 0.0
	_time = 0.0
	_flash = 0.0
	_finished = false
	_stir_hold = false
	_has_angle = false
	_last_angle = 0.0
	_speed = 0.0
	_pointer = POT_CENTER + Vector3(0.17, 0.0, 0.12)
	_spoon_in_pot = false
	_aim_valid = false
	_additive = ""
	_additive_mix = 0.0
	_splash_left = 0.0
	_drop_acc = 0.0
	_held_item = ""
	_taken_from_press = false
	_note = ""
	_note_time = 0.0
	_fx.clear()
	_flying.clear()
	_bubbles.clear()
	_carry_nodes.clear()
	_pot_ring = null
	_wort_mesh = null
	_wort_mat = null
	_spoon_node = null
	_steam = null
	_tray_node = null
	_berry_pile = null
	_herb_pile = null
	if _world_root == null:
		return
	_build_pot()
	_build_spoon()
	_build_bubbles()
	_build_steam()
	_build_drops()
	_build_carry_nodes()
	# Лоток добавок существует только после урока бабки Нины: до флага — ни
	# столика, ни кучек, ни целей, ни намёков.
	if _additives_unlocked():
		_build_tray()
	_refresh_targets()


func _teardown_scene() -> void:
	_pot_ring = null
	_wort_mesh = null
	_wort_mat = null
	_spoon_node = null
	_steam = null
	_tray_node = null
	_berry_pile = null
	_herb_pile = null
	_bubbles.clear()
	_carry_nodes.clear()
	_fx.clear()
	_flying.clear()
	_drop_mesh = null
	_drop_mat = null


func _build_pot() -> void:
	# Латунный обод поверх медного котла станции.
	var b := KvassModels.Builder.new()
	b.lathe("brass", Vector3(0.0, 0.882, 0.0), [
		Vector2(0.378, 0.0), Vector2(0.378, 0.022), Vector2(0.352, 0.030),
		Vector2(0.348, 0.012),
	], 20, Vector3.ZERO, false, false)
	_pot_ring = KvassModels._finish(b, "BrewPotRim")
	_world_root.add_child(_pot_ring)

	# Поверхность сусла: светлая → янтарная по прогрессу, с оттенком добавки.
	_wort_mat = StandardMaterial3D.new()
	_wort_mat.roughness = 0.2
	_wort_mat.albedo_color = COL_LIQUID_LIGHT
	_wort_mesh = MeshInstance3D.new()
	_wort_mesh.name = "BrewWort"
	var disc := CylinderMesh.new()
	disc.top_radius = WORT_RADIUS
	disc.bottom_radius = WORT_RADIUS
	disc.height = 0.012
	disc.radial_segments = 20
	disc.rings = 1
	disc.material = _wort_mat
	_wort_mesh.mesh = disc
	_wort_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_root.add_child(_wort_mesh)
	_wort_mesh.position = Vector3(0.0, WORT_Y, 0.0)


func _build_spoon() -> void:
	# Деревянная ложка: черпак в центре узла, рукоять уходит наружу по +X.
	var b := KvassModels.Builder.new()
	b.ball("dark", Vector3.ZERO, Vector3(0.058, 0.020, 0.048), 8, 4, false)
	b.beam("pine", Vector3(0.045, 0.008, 0.0), Vector3(0.36, 0.085, 0.0), 0.030)
	b.ball("oak", Vector3(0.372, 0.09, 0.0), Vector3(0.028, 0.024, 0.028), 6, 3)
	_spoon_node = KvassModels._finish(b, "BrewSpoon")
	_world_root.add_child(_spoon_node)
	_spoon_pos = _rest_pointer()
	_spoon_node.position = _spoon_pos


func _build_bubbles() -> void:
	var bubble_mat := StandardMaterial3D.new()
	bubble_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bubble_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bubble_mat.albedo_color = Color(0.98, 0.93, 0.78, 0.75)
	var sphere := SphereMesh.new()
	sphere.radius = 0.026
	sphere.height = 0.052
	sphere.radial_segments = 6
	sphere.rings = 3
	sphere.material = bubble_mat
	for i in BUBBLES:
		var bubble := MeshInstance3D.new()
		bubble.name = "BrewBubble%d" % i
		bubble.mesh = sphere
		bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_world_root.add_child(bubble)
		_bubbles.append(bubble)


func _build_steam() -> void:
	_steam = AmbientFx.steam(10)
	_steam.position = Vector3(0.0, 0.95, 0.0)
	_world_root.add_child(_steam)


func _build_drops() -> void:
	_drop_mat = StandardMaterial3D.new()
	_drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_drop_mat.albedo_color = Color(0.96, 0.78, 0.36, 0.9)
	_drop_mesh = SphereMesh.new()
	_drop_mesh.radius = 0.015
	_drop_mesh.height = 0.03
	_drop_mesh.radial_segments = 6
	_drop_mesh.rings = 3
	_drop_mesh.material = _drop_mat


func _make_berries_node(node_name: String) -> Node3D:
	var b := KvassModels.Builder.new()
	for off: Vector3 in [Vector3(-0.045, 0.028, 0.0), Vector3(0.03, 0.03, 0.025),
			Vector3(0.0, 0.03, -0.035), Vector3(0.05, 0.028, -0.02),
			Vector3(-0.02, 0.056, 0.012), Vector3(0.012, 0.06, -0.01)]:
		b.ball("red", off, Vector3(0.032, 0.030, 0.032), 7, 3)
	b.box("green", Vector3(0.0, 0.088, 0.0), Vector3(0.07, 0.008, 0.03), Vector3(0.0, 24.0, 14.0))
	return KvassModels._finish(b, node_name)


func _make_herbs_node(node_name: String) -> Node3D:
	var b := KvassModels.Builder.new()
	for i in 5:
		var dx := -0.04 + 0.02 * float(i)
		b.beam("green", Vector3(dx, 0.0, 0.0),
			Vector3(dx * 1.6, 0.13 + 0.02 * float(i % 2), 0.02 * float(i % 3)), 0.014)
	b.box("linen", Vector3(0.0, 0.055, 0.0), Vector3(0.055, 0.02, 0.045))
	return KvassModels._finish(b, node_name)


func _build_tray() -> void:
	# Столик слева от котла: столешница, ножки и две кучки — ягоды и травы.
	var b := KvassModels.Builder.new()
	b.box("pine", Vector3(TRAY_X, TRAY_TOP_Y - 0.025, TRAY_Z), Vector3(0.74, 0.05, 0.42))
	b.box("oak", Vector3(TRAY_X, TRAY_TOP_Y - 0.065, TRAY_Z), Vector3(0.64, 0.04, 0.32))
	for side: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.beam("dark", Vector3(TRAY_X + side * 0.30, 0.0, TRAY_Z + sz * 0.15),
				Vector3(TRAY_X + side * 0.28, TRAY_TOP_Y - 0.05, TRAY_Z + sz * 0.13), 0.05)
	_tray_node = KvassModels._finish(b, "BrewTray")
	_world_root.add_child(_tray_node)
	_berry_pile = _make_berries_node("BrewBerriesPile")
	_world_root.add_child(_berry_pile)
	_berry_pile.position = Vector3(BERRY_TARGET.x, TRAY_TOP_Y, BERRY_TARGET.z)
	_herb_pile = _make_herbs_node("BrewHerbsPile")
	_world_root.add_child(_herb_pile)
	_herb_pile.position = Vector3(HERB_TARGET.x, TRAY_TOP_Y, HERB_TARGET.z)


func _build_carry_nodes() -> void:
	# Предметы «в руке»/в полёте: те же кучки, увеличенные и подвешенные у камеры.
	for item: String in ["forest_berries", "wild_herbs"]:
		var node := _make_berries_node("BrewBerriesCarry") if item == "forest_berries" \
			else _make_herbs_node("BrewHerbsCarry")
		_world_root.add_child(node)
		node.scale = Vector3(1.3, 1.3, 1.3)
		node.visible = false
		_carry_nodes[item] = node


func _carry_node(item: String) -> Node3D:
	if not _carry_nodes.has(item):
		return null
	var node := _carry_nodes[item] as Node3D
	if node != null and not is_instance_valid(node):
		return null
	return node


func _refresh_targets() -> void:
	_set_target("pot", POT_TARGET, POT_TARGET_RADIUS)
	if _additives_unlocked() and _tray_node != null:
		_set_target("berries", BERRY_TARGET, TRAY_RADIUS)
		_set_target("herbs", HERB_TARGET, TRAY_RADIUS)
	else:
		_remove_target("berries")
		_remove_target("herbs")


# ---------------------------------------------------------------------------
# Добавки: лоток и доступность через ItemAccess
# ---------------------------------------------------------------------------

## Лоток добавок открыт только после урока бабки Нины (Story.FLAG_FORAGE_LESSON).
func _additives_unlocked() -> bool:
	return bool(WorldState.quest_flags.get(Story.FLAG_FORAGE_LESSON, false))


## Сколько добавки есть при себе: руки игрока + ближайшая тачка + кузов пикапа.
func _additive_count(item_id: String) -> int:
	var tree := get_tree()
	if tree != null and _uses_item_access(tree):
		return ItemAccess.count_near(tree, _item_origin(), item_id)
	return WorldState.get_item_count(item_id)


func _uses_item_access(tree: SceneTree) -> bool:
	var player: Variant = context.get("player", null)
	if player is Node3D and (player as Node3D).is_inside_tree():
		return true
	return ItemAccess.get_player(tree) != null


func _item_origin() -> Vector3:
	var origin: Variant = context.get("origin", null)
	if origin is Vector3:
		return origin
	var player: Variant = context.get("player", null)
	if player is Node3D:
		return (player as Node3D).global_position
	var found := ItemAccess.get_player(get_tree())
	if found is Node3D:
		return (found as Node3D).global_position
	return Vector3.ZERO


# ---------------------------------------------------------------------------
# Ввод: ЛКМ/Q — мешать и брать/бросать добавки, ПКМ/X — вернуть
# ---------------------------------------------------------------------------

func _on_primary_pressed() -> void:
	if _finished:
		return
	if _held_item != "":
		if aimed_id == "pot":
			_throw_held()
		return
	var item := String(ITEM_BY_TARGET.get(aimed_id, ""))
	if item != "":
		_take_item(item)
		return
	if _auto_stir or aimed_id != "pot":
		return
	_stir_hold = true
	_has_angle = false


func _on_primary_released() -> void:
	_stir_hold = false
	_has_angle = false
	if _taken_from_press and _held_item != "":
		_taken_from_press = false
		if aimed_id == "pot":
			_throw_held()


func _on_secondary_pressed() -> void:
	if _held_item != "":
		_return_held()


func _take_item(item: String) -> void:
	if not _additives_unlocked() or _held_item != "":
		return
	if not ITEM_TITLES.has(item):
		return
	if _additive_count(item) < 1:
		_show_note("Нет: %s (в руках, тачке или кузове)" % String(ITEM_TITLES[item]).to_lower(), COL_BAD)
		return
	_held_item = item
	_taken_from_press = true
	var node := _carry_node(item)
	if node != null:
		var target_id := String(TARGET_BY_ITEM[item])
		var at: Vector3 = BERRY_TARGET if target_id == "berries" else HERB_TARGET
		node.position = Vector3(at.x, TRAY_TOP_Y, at.z)
		node.visible = true


func _return_held() -> void:
	if _held_item == "":
		return
	var node := _carry_node(_held_item)
	if node != null:
		node.visible = false
	_held_item = ""
	_taken_from_press = false


func _throw_held() -> void:
	if _held_item == "":
		return
	var item := _held_item
	_held_item = ""
	_taken_from_press = false
	var node := _carry_node(item)
	if node == null:
		_apply_additive(item)
		return
	node.visible = true
	_flying.append({
		"node": node, "item": item, "from": node.position,
		"to": POT_CENTER + Vector3(0.0, 0.03, 0.0), "t": 0.0,
	})


func _apply_additive(item: String) -> void:
	var replaced := _additive != ""
	_additive = String(ADDITIVE_BY_ITEM.get(item, ""))
	_splash_left = ADDITIVE_SPLASH_TIME
	_burst_drops(ADDITIVE_BURST)
	var what := "ягоды — сусло краснеет" if _additive == "berry" else "травы — сусло зеленеет"
	_show_note(("Добавка заменена: " if replaced else "В котле: ") + what, COL_GOOD)


func _show_note(text: String, color: Color) -> void:
	_note = text
	_note_color = color
	_note_time = NOTE_TIME


# ---------------------------------------------------------------------------
# Логика процесса (правила 1:1 со старой 2D-варкой)
# ---------------------------------------------------------------------------

func _tick(delta: float) -> void:
	_time += delta
	_flash = maxf(0.0, _flash - delta)
	_splash_left = maxf(0.0, _splash_left - delta)
	_note_time = maxf(0.0, _note_time - delta)
	_additive_mix = move_toward(_additive_mix, 1.0 if _additive != "" else 0.0, delta * 1.5)
	_tick_flying(delta)
	_tick_fx(delta)

	var splash := false
	if _auto_stir:
		_auto_tick(delta)
	else:
		splash = _manual_tick(delta)

	if not is_player_near():
		# Отошёл — прицелом котёл не помешаешь, таймер идёт сам.
		_stir_hold = false
		_taken_from_press = false
		_has_angle = false

	if splash:
		_drop_acc += delta * 16.0
		while _drop_acc >= 1.0:
			_drop_acc -= 1.0
			_spawn_splash_drop()

	_shown_progress = lerpf(_shown_progress, _progress, clampf(delta * 6.0, 0.0, 1.0))
	_animate(delta)

	if _finished:
		return
	if _progress >= 1.0:
		_complete()
		return
	# Вдали от котла плохое качество (<20%) рвёт процесс взрывом; у котла — нет.
	if not is_player_near() and _quality() < MIN_SAFE_QUALITY:
		explode("quality")


## Ручное помешивание: угловая скорость прицела вокруг центра котла.
func _manual_tick(delta: float) -> bool:
	var aim := _aim_on_wort()
	var off3 := aim - POT_CENTER
	var off := Vector2(off3.x, off3.z)
	var dist := off.length()
	var in_pot := _aim_valid and dist <= WORT_RADIUS + GRAB_MARGIN
	_spoon_in_pot = in_pot
	if in_pot:
		_pointer = POT_CENTER + Vector3(off.x, 0.0, off.y).limit_length(WORT_RADIUS - 0.025)

	var measuring := false
	var sample := 0.0
	if _stir_hold and in_pot and dist >= MIN_TURN_RADIUS:
		var angle := off.angle()
		if _has_angle:
			var step := wrapf(angle - _last_angle, -PI, PI)
			sample = absf(step) / maxf(delta, 0.0001)
			measuring = true
		_last_angle = angle
		_has_angle = true
	else:
		_has_angle = false
	# Сглаживание по времени (1 − e^(−k·dt)): на низком FPS скорость не скачет.
	_speed = lerpf(_speed, sample if measuring else 0.0, clampf(1.0 - exp(-SPEED_SMOOTH * delta), 0.0, 1.0))

	var calm := measuring and _speed >= CALM_MIN_SPEED and _speed <= CALM_MAX_SPEED
	var splash := measuring and _speed > CALM_MAX_SPEED
	if calm:
		_progress = minf(_progress + delta / CALM_NEED, 1.0)
	if splash:
		_splash_penalty = minf(_splash_penalty + delta * SPLASH_PENALTY_RATE, MAX_SPLASH_PENALTY)
		_flash = SPLASH_FLASH
	return splash


## Авто-помешивание: ложка крутится сама и ровно, брызг нет.
func _auto_tick(delta: float) -> void:
	_progress = minf(_progress + delta / CALM_NEED, 1.0)
	_speed = (CALM_MIN_SPEED + CALM_MAX_SPEED) * 0.5
	_spoon_in_pot = true
	var angle := _time * AUTO_SPIN_SPEED
	_pointer = POT_CENTER + Vector3(cos(angle), 0.0, sin(angle)) * 0.19


## Качество: доля прогресса минус штраф за брызги (у авто — просто прогресс).
func _quality() -> float:
	var q := 1.0 if _auto_stir else clampf(1.0 - _splash_penalty, 0.0, 1.0)
	return clampf(q * clampf(_progress, 0.0, 1.0), 0.0, 1.0)


func _complete() -> void:
	if _finished:
		return
	_finished = true
	_stir_hold = false
	var quality := _quality()
	var ok := quality >= OK_QUALITY
	finish_game({
		"value": "ok" if ok else "weak",
		"quality": quality,
		"progress": _progress,
		"additive": _additive,
	})


## Таймер истёк у котла: продукт качества 0 (weak), котёл цел.
func _timeout_result() -> Dictionary:
	return {"value": "weak", "quality": 0.0, "progress": _progress, "additive": _additive}


func _explosion_origin_local() -> Vector3:
	return Vector3(0.0, 1.0, 0.08)


func _rest_pointer() -> Vector3:
	return POT_CENTER + Vector3(0.17, 0.0, 0.12)


# ---------------------------------------------------------------------------
# Луч прицела и точка на сусле
# ---------------------------------------------------------------------------

## Луч прицела в локальных координатах станка: [origin, dir].
func _ray_local() -> Array:
	if not is_inside_tree():
		return []
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return []
	var origin := camera.global_position
	var dir := -camera.global_transform.basis.z.normalized()
	if station != null and is_instance_valid(station) and station.is_inside_tree():
		var inv := station.global_transform.affine_inverse()
		origin = inv * origin
		dir = inv.basis * dir
	return [origin, dir]


## Точка, куда смотрит прицел на плоскости сусла; _aim_valid — попал ли луч.
func _aim_on_wort() -> Vector3:
	_aim_valid = false
	var ray := _ray_local()
	if ray.is_empty():
		return POT_CENTER
	var origin: Vector3 = ray[0]
	var dir: Vector3 = ray[1]
	if dir.y > -0.0005:
		return POT_CENTER
	var t := (WORT_Y - origin.y) / dir.y
	if t <= 0.15 or t > AIM_RANGE:
		return POT_CENTER
	_aim_valid = true
	return origin + dir * t


# ---------------------------------------------------------------------------
# Анимация мира: сусло, ложка, пузыри, добавки, капли
# ---------------------------------------------------------------------------

func _animate(delta: float) -> void:
	# Сусло: светлое → янтарное по прогрессу, затем оттенок добавки.
	if _wort_mat != null:
		var liquid := COL_LIQUID_LIGHT.lerp(COL_LIQUID_AMBER, _shown_progress)
		if _additive_mix > 0.0:
			var tint := COL_BERRY if _additive == "berry" else COL_HERB
			liquid = liquid.lerp(tint, 0.8 * _additive_mix)
		_wort_mat.albedo_color = liquid

	# Ложка: в котле — под прицелом/по кругу авто, иначе лежит на ободе.
	var target := _pointer if _spoon_in_pot else _rest_pointer()
	_spoon_pos = _spoon_pos.lerp(target, clampf(delta * 16.0, 0.0, 1.0))
	if _spoon_node != null:
		var dirv := Vector2(_spoon_pos.x - POT_CENTER.x, _spoon_pos.z - POT_CENTER.z)
		var a := dirv.angle() if dirv.length() > 0.01 else 0.0
		var dip := 0.014 if (_stir_hold or _auto_stir) else 0.05
		_spoon_node.position = Vector3(_spoon_pos.x, WORT_Y + dip, _spoon_pos.z)
		_spoon_node.rotation = Vector3(0.0, -a, 0.0)

	# Пузыри: чем ближе к готовности и чем сильнее бурление — тем активнее.
	var intensity := clampf(0.35 + 0.65 * _shown_progress + (0.35 if _splash_left > 0.0 else 0.0), 0.0, 1.4)
	for i in _bubbles.size():
		var bubble := _bubbles[i]
		var spot: Vector2 = BUBBLE_SPOTS[i % BUBBLE_SPOTS.size()]
		var cycle := fmod(_time * (0.45 + 0.8 * intensity) + float(i) * 0.37, 1.0)
		bubble.position = Vector3(spot.x, WORT_Y + 0.008 + 0.018 * cycle * intensity, spot.y)
		var s := maxf(0.25, sin(cycle * PI) * (0.45 + 0.55 * intensity))
		bubble.scale = Vector3(s, s * 0.6, s)

	# Держим добавку перед камерой (как полено у печи).
	if _held_item != "":
		var node := _carry_node(_held_item)
		if node != null and _world_root != null:
			var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
			if camera != null:
				var cb := camera.global_transform.basis
				var hold_world := camera.global_position - cb.z * 0.62 + cb.x * 0.24 - cb.y * 0.22
				var hold_local := _world_root.to_local(hold_world)
				node.position = node.position.lerp(hold_local, clampf(delta * 14.0, 0.0, 1.0))
				node.rotation = Vector3(0.25, _time * 1.6, 0.0)


func _tick_flying(delta: float) -> void:
	for i in range(_flying.size() - 1, -1, -1):
		var fly: Dictionary = _flying[i]
		fly["t"] = float(fly["t"]) + delta / FLY_TIME
		var t := clampf(float(fly["t"]), 0.0, 1.0)
		var node := fly["node"] as Node3D
		var from: Vector3 = fly["from"]
		var to: Vector3 = fly["to"]
		if node != null and is_instance_valid(node):
			node.position = from.lerp(to, t) + Vector3.UP * sin(t * PI) * 0.32
			node.rotation = Vector3(0.3 * t, _time * 5.0, 0.2 * t)
		if t >= 1.0:
			_flying.remove_at(i)
			if node != null and is_instance_valid(node):
				node.visible = false
			_apply_additive(String(fly["item"]))


func _spawn_drop(pos: Vector3, vel: Vector3, ttl: float) -> void:
	if _world_root == null or _drop_mesh == null or _fx.size() >= 70:
		return
	var drop := MeshInstance3D.new()
	drop.mesh = _drop_mesh
	drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_root.add_child(drop)
	drop.position = pos
	_fx.append({"node": drop, "vel": vel, "t": 0.0, "ttl": ttl})


## Всплеск от добавки: капли разлетаются по всему котлу.
func _burst_drops(count: int) -> void:
	for i in count:
		var a := _rng.randf_range(0.0, TAU)
		var r := _rng.randf_range(0.04, WORT_RADIUS * 0.85)
		var pos := POT_CENTER + Vector3(cos(a) * r, 0.02, sin(a) * r)
		var sp := _rng.randf_range(0.35, 0.95)
		_spawn_drop(pos, Vector3(cos(a) * sp, _rng.randf_range(1.1, 2.0), sin(a) * sp),
			_rng.randf_range(0.4, 0.65))


## Капля от быстрого помешивания: летит наружу от ложки.
func _spawn_splash_drop() -> void:
	var base_ang := atan2(_pointer.z - POT_CENTER.z, _pointer.x - POT_CENTER.x)
	var a := base_ang + _rng.randf_range(-0.9, 0.9)
	var r := _rng.randf_range(0.05, WORT_RADIUS * 0.8)
	var pos := POT_CENTER + Vector3(cos(a) * r, 0.02, sin(a) * r)
	var sp := _rng.randf_range(0.55, 1.1)
	_spawn_drop(pos, Vector3(cos(a) * sp, _rng.randf_range(1.1, 1.8), sin(a) * sp),
		_rng.randf_range(0.35, 0.55))


func _tick_fx(delta: float) -> void:
	for i in range(_fx.size() - 1, -1, -1):
		var f: Dictionary = _fx[i]
		f["t"] = float(f["t"]) + delta
		var node := f["node"] as MeshInstance3D
		if node == null or not is_instance_valid(node):
			_fx.remove_at(i)
			continue
		var vel: Vector3 = f["vel"]
		vel.y -= 9.8 * delta
		f["vel"] = vel
		node.position += vel * delta
		var k := 1.0 - clampf(float(f["t"]) / float(f["ttl"]), 0.0, 1.0)
		node.scale = Vector3.ONE * maxf(k, 0.05)
		if float(f["t"]) >= float(f["ttl"]) or node.position.y < 0.0:
			node.queue_free()
			_fx.remove_at(i)


# ---------------------------------------------------------------------------
# Подсказки, HUD, бирка, live-отладка
# ---------------------------------------------------------------------------

func _status_text() -> String:
	if _note_time > 0.0 and not _note.is_empty():
		return _note
	if _auto_stir:
		if _progress >= 1.0:
			return "Однородно · качество 100%"
		if _additives_unlocked():
			return "Мешалка сама: %d%% · закиньте добавку" % int(round(_progress * 100.0))
		return "Мешалка сама: %d%%" % int(round(_progress * 100.0))
	var quality := int(round(_quality() * 100.0))
	var left := ceili(maxf(time_left, 0.0))
	if _flash > 0.0:
		return "Брызги! Помедленнее · качество %d%%" % quality
	if _stir_hold:
		if _speed > CALM_MAX_SPEED:
			return "Брызги! Помедленнее · качество %d%%" % quality
		if _speed >= CALM_MIN_SPEED:
			return "Ровно: %d%% · качество %d%% · осталось %d с" % [
				int(round(_progress * 100.0)), quality, left,
			]
		return "Крути прицелом по кругу внутри котла · осталось %d с" % left
	return "Зажми ЛКМ/Q на котле и веди прицел по кругу · осталось %d с" % left


func _hint_text() -> String:
	if _auto_stir:
		if _additives_unlocked():
			return "Мешалка крутится сама · ЛКМ/Q — взять добавку из лотка · Esc у котла — отмена"
		return "Мешалка крутится сама · Esc у котла — отмена"
	if _additives_unlocked():
		return "ЛКМ/Q — мешать и брать добавки из лотка · Esc у котла — отмена"
	return "Зажми ЛКМ/Q на котле и веди прицел по кругу · Esc у котла — отмена"


func prompt_text() -> String:
	if _held_item != "":
		if aimed_id == "pot":
			return "[ЛКМ/Q] Бросить %s в котёл · [ПКМ/X] — вернуть" % String(ITEM_TITLES[_held_item]).to_lower()
		return "%s в руке: наведись на котёл и [ЛКМ/Q], [ПКМ/X] — вернуть" % String(ITEM_TITLES[_held_item])
	if aimed_id == "berries":
		if _additive_count("forest_berries") < 1:
			return "Ягоды: нет при себе (руки, тачка или кузов)"
		return "[ЛКМ/Q] Взять ягоды для сусла"
	if aimed_id == "herbs":
		if _additive_count("wild_herbs") < 1:
			return "Травы: нет при себе (руки, тачка или кузов)"
		return "[ЛКМ/Q] Взять травы для сусла"
	if aimed_id == "pot":
		if _auto_stir:
			return "Котёл: мешалка крутится сама"
		if _stir_hold:
			return "Мешай: веди прицел по кругу внутри котла"
		return "[ЛКМ/Q] Зажми и веди прицел по кругу — мешать сусло"
	if _auto_stir:
		return "Мешалка крутится сама · [Esc] у котла — отмена"
	return "Котёл перед тобой · [Esc] у котла — отмена"


func _fill_hud(state: Dictionary) -> void:
	var q := _quality()
	var speed_col := COL_WARM
	if not _auto_stir:
		if _speed > CALM_MAX_SPEED:
			speed_col = COL_BAD
		elif _speed >= CALM_MIN_SPEED:
			speed_col = COL_GOOD
	var bars: Array = [
		{"label": "ПРОГРЕСС", "text": "%d%%" % int(round(_progress * 100.0)),
			"value": _progress, "color": COL_GOLD},
		{"label": "ТЕМП", "text": "авто" if _auto_stir else "%.1f рад/с" % _speed,
			"value": clampf(_speed / SPEED_BAR_MAX, 0.0, 1.0), "color": speed_col,
			"lo": CALM_MIN_SPEED / SPEED_BAR_MAX, "hi": CALM_MAX_SPEED / SPEED_BAR_MAX},
		{"label": "КАЧЕСТВО", "text": "%d%%" % int(round(q * 100.0)), "value": q,
			"color": COL_GOOD if q >= MIN_SAFE_QUALITY else COL_BAD},
	]
	if _additives_unlocked():
		var add_text := "Нет"
		if _held_item != "":
			add_text = "В руке: %s" % String(ITEM_TITLES[_held_item])
		elif _additive != "":
			add_text = String(ADDITIVE_TITLE.get(_additive, ""))
		bars.append({"label": "ДОБАВКА", "text": add_text,
			"value": 1.0 if _additive != "" else 0.0,
			"color": COL_WARM if _additive != "" else COL_GOOD})
	state["title"] = "Варка сусла"
	state["status"] = _status_text()
	state["hint"] = _hint_text()
	state["bars"] = bars


func pin_state() -> Dictionary:
	var anchor := Vector3.ZERO
	if station != null and is_instance_valid(station):
		anchor = station.to_global(PIN_LOCAL)
	var col := COL_WARM
	if _flash > 0.0:
		col = COL_BAD
	elif _progress >= 1.0:
		col = COL_GOOD
	var extra := " · %s" % String(ADDITIVE_TITLE.get(_additive, "")) if _additive != "" else ""
	return {
		"text": "Варка сусла · %d с" % int(ceil(time_left)),
		"text2": "Готово %d%% · Качество %d%%%s" % [
			int(round(_progress * 100.0)), int(round(_quality() * 100.0)), extra],
		"anchor": anchor,
		"color": col,
		"visible": true,
	}


func _debug_extra() -> Dictionary:
	return {
		"progress": snappedf(_progress, 0.001),
		"quality": snappedf(_quality(), 0.001),
		"speed": snappedf(_speed, 0.01),
		"splash_penalty": snappedf(_splash_penalty, 0.001),
		"elapsed": snappedf(_time, 0.01),
		"holding": _stir_hold,
		"auto_stir": _auto_stir,
		"additive": _additive,
		"held_item": _held_item,
		"tray": _tray_node != null,
		"flying": _flying.size(),
		"fx": _fx.size(),
	}
