class_name PhysProp
extends RigidBody3D
## Физический предмет мира: бутылка кваса или крафт-материал.
##
## Зачем RigidBody3D: бутылки и материалы должны реально лежать на земле и падать в
## него, а не висеть мешами. Их единицы (стартовые пропы + то, что игрок
## оставил), поэтому даже на HD 8670M это не «слайд-шоу» (ср. DEVLOG #001:
## проблема была в десятках тел, а не в физике как таковой).
##
## Слои: 1 (мир) — рейкаст игрока (InteractRay, mask 1) видит предмет, и он же
## стоит на терраине (его коллайдеры тоже слой 1). Группа "interactable" —
## подсказки HUD ([E]/[R]) работают так же, как у станков, хотя тело не
## StaticBody3D: игрок ищет цель по группе, а не по типу узла.
##
## Модель строится по item_id процедурно (как у ResourcePickup): на глаз видно,
## что лежит — бутылка с этикеткой и пробкой, кадка с водой/суслом, льняной
## мешочек зерна, пачка дрожжей, гроздь ягод, пучок трав и т.п.
## Никаких .tres-моделей и импорта: низкополигональные примитивы + 1 материал
## на деталь, тени выключены ради draw calls.

const GROUP := "interactable"
## Слой «мир»: его видят рейкаст игрока (mask 1) и коллайдеры террейна.
const PHYS_LAYER := 1
const PHYS_MASK := 1

const BOTTLE_IDS: Array[String] = [
	"bottle_kvass_classic", "bottle_kvass_okroshka", "bottle_kvass_berry",
	"bottle_kvass_herbal", "vinegar_kvass", "empty_bottle", "bottle_vinegar",
]
## Масштаб мировой бутылки: общий для модели и коллизии.
const BOTTLE_SCALE := 1.15

## Палитра — в тон ResourcePickup/KvassModels, чтобы пропы не выбивались.
const ROPE_COLOR := Color(0.88, 0.82, 0.64)
const PINE_BARK := Color(0.58, 0.33, 0.16)
const PINE_CUT := Color(0.84, 0.66, 0.42)
const BIRCH_BARK := Color(0.94, 0.91, 0.82)
const BIRCH_MARK := Color(0.30, 0.28, 0.26)
const BIRCH_CUT := Color(0.90, 0.84, 0.68)
const CLOTH_CREAM := Color(0.92, 0.88, 0.76)
const CLOTH_BLUE := Color(0.28, 0.38, 0.56)
const SCRAP_STEEL := Color(0.34, 0.36, 0.39)
const SCRAP_RUST := Color(0.45, 0.27, 0.17)
const CORK_COLOR := Color(0.72, 0.55, 0.33)

## Силуэты складских предметов. Правило то же, что у ресурсов долины: ни один
## канал albedo не выше 0.90 — на GL Compatibility белый цвет выжигает блики.
const BUCKET_WOOD := Color(0.56, 0.37, 0.19)
const BUCKET_HOOP := Color(0.30, 0.28, 0.25)
const BUCKET_HANDLE := Color(0.44, 0.42, 0.38)
const WATER_FILL := Color(0.34, 0.52, 0.64)
const WORT_FILL := Color(0.76, 0.53, 0.21)
const KVASS_FILL := Color(0.46, 0.21, 0.04)
const KVASS_OKROSHKA_FILL := Color(0.62, 0.36, 0.08)

const SACK_SEEDS := Color(0.56, 0.58, 0.34)
const SACK_SEEDS_TIE := Color(0.36, 0.38, 0.20)
const SACK_GRAIN := Color(0.80, 0.68, 0.38)
const SACK_GRAIN_TIE := Color(0.56, 0.44, 0.22)
const SACK_RUSKS := Color(0.62, 0.42, 0.25)
const SACK_RUSKS_TIE := Color(0.42, 0.26, 0.14)
const SACK_FLOUR := Color(0.88, 0.85, 0.76)
const SACK_FLOUR_TIE := Color(0.66, 0.62, 0.52)
const SACK_FERTILIZER := Color(0.38, 0.30, 0.20)
const SACK_FERTILIZER_TIE := Color(0.30, 0.44, 0.24)

const YEAST_PACK := Color(0.88, 0.84, 0.64)
const YEAST_BAND := Color(0.50, 0.32, 0.17)

const BERRY_BODY := Color(0.44, 0.09, 0.16)
const BERRY_LEAF := Color(0.30, 0.46, 0.20)
const HERB_STEM := Color(0.30, 0.44, 0.19)
const HERB_LEAF := Color(0.40, 0.55, 0.23)
const HERB_TIE := Color(0.60, 0.50, 0.30)

## Мешки: сыпучее и хлебное лежит в льняных мешочках, отличается только цветом.
const SACK_IDS: Array[String] = [
	"rye_seeds", "rye_grain", "rye_rusks", "rye_flour", "fertilizer",
]

const KVASS_CLASSIC_GLASS := Color(0.16, 0.30, 0.16)
const KVASS_OKROSHKA_GLASS := Color(0.52, 0.30, 0.12)
const VINEGAR_GLASS := Color(0.72, 0.76, 0.66)
const BERRY_GLASS := Color(0.38, 0.10, 0.18)
const HERBAL_GLASS := Color(0.24, 0.36, 0.15)
const EMPTY_GLASS := Color(0.74, 0.78, 0.72)
const BERRY_LABEL := Color(0.95, 0.83, 0.85)
const HERBAL_LABEL := Color(0.88, 0.92, 0.70)
const CLASSIC_LABEL := Color(0.92, 0.86, 0.66)
const OKROSHKA_LABEL := Color(0.86, 0.90, 0.74)
const VINEGAR_LABEL := Color(0.90, 0.90, 0.86)
const LABEL_ACCENT := Color(0.45, 0.14, 0.12)

## id предмета. Меняется до add_child(), модель строится в _ready().
@export var item_id: String = "bottle_kvass_classic"
## Масса: бутылка лёгкая, кучка материала тяжелее (но обе поднимаются руками).
@export var bottle_mass: float = 0.6
@export var material_mass: float = 1.2

## Метаданные «откуда предмет» (перенос из рук, бросок). В физике не участвуют:
## это память для будущих систем (квесты, учёт брошенного), а не логика.
var meta: Dictionary = {}

## Уже подобрано/убрано — предмет больше не предлагает [E].
var _collected := false

## Страховка от падения под карту: ниже этого порога предмет «потерян».
const FALL_LIMIT_Y := -10.0
## Границы двора: дальше по горизонтали предмет уже вылетел из долины.
const WORLD_LIMIT_XZ := 120.0
## Безопасная точка возврата — двор у сарая (та же, где стартуют пропы).
const SAFE_POINT := Vector3(0.0, 1.5, 4.0)


## Автолоады (Registry, WorldState, EventBus, LabelStore) ищем узлом от /root, а
## не по глобальному идентификатору: при `--script`-прогонах (tests/*.gd) авто-
## лоады ещё не зарегистрированы в момент компиляции зависимостей, и прямое
## обращение даёт «Identifier not found: Registry» в логе тестов. В игре узлы
## всегда есть — поведение не меняется; нет узла — вернётся null (фича тихо
## деградирует, но скрипт остаётся работоспособным).
static func _autoload(singleton: String) -> Node:
	var loop := Engine.get_main_loop()
	if not (loop is SceneTree):
		return null
	var tree := loop as SceneTree
	if tree.root == null:
		return null
	return tree.root.get_node_or_null(NodePath(singleton))


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group("phys_prop")
	collision_layer = PHYS_LAYER
	collision_mask = PHYS_MASK
	mass = bottle_mass if is_bottle(item_id) else material_mass
	_build()


func _physics_process(_delta: float) -> void:
	# Дыра в коллайдере/телепорт/бросок «в бесконечность» не должны терять
	# предмет навсегда: мягко возвращаем его на двор и гасим скорости.
	if _collected or _is_in_bounds():
		return
	_return_to_safe_point()


## Предмет в пределах двора: над порогом падения и не вылетел по x/z.
func _is_in_bounds() -> bool:
	return global_position.y >= FALL_LIMIT_Y \
			and absf(global_position.x) <= WORLD_LIMIT_XZ \
			and absf(global_position.z) <= WORLD_LIMIT_XZ


## Вернуть потерянный предмет на безопасную точку без импульса.
func _return_to_safe_point() -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_position = SAFE_POINT
	sleeping = false


# ---------------------------------------------------------------------------
# Состояние
# ---------------------------------------------------------------------------

func is_bottle(id: String) -> bool:
	return BOTTLE_IDS.has(id)


func get_display_name() -> String:
	var registry := _autoload("Registry")
	var item: ItemData = null
	if registry != null:
		item = registry.call("get_item", item_id) as ItemData
	if item != null and not item.display_name.is_empty():
		return item.display_name
	return item_id.replace("_", " ")


# ---------------------------------------------------------------------------
# Взаимодействие
# ---------------------------------------------------------------------------

## [E]: взять предмет в руки. Если руки заняты — предмет остаётся лежать,
## и подсказка честно об этом говорит.
func get_prompt(player: Node = null) -> String:
	if _collected:
		return ""
	var carry := _carry_of(player)
	if carry != null and bool(carry.call("is_carrying")):
		return "Руки заняты: %s" % get_display_name()
	return "[E] Взять: %s" % get_display_name()


## Альтернативного действия у пропа нет: предмет всегда берётся [E] в руки.
func get_alt_prompt(_player: Node = null) -> String:
	return ""


func interact(player: Node) -> void:
	if _collected:
		return
	var carry := _carry_of(player)
	if carry == null:
		return
	if bool(carry.call("is_carrying")):
		var bus := _autoload("EventBus")
		if bus != null:
			# Читаем сигнал по имени: EventBus как идентификатор тут недоступен (см. _autoload).
			var notification_signal: Signal = bus.get("notification")
			notification_signal.emit("Руки заняты: %s остаётся лежать" % get_display_name())
		return
	if not bool(carry.call("pick_up", item_id, {"from_world": true})):
		return
	_collect()


## Предмет исчез из мира: коллайдер и физику выключаем сразу, узел удаляем
## отложенно (queue_free безопасен и внутри колбэка рейкаста).
func _collect() -> void:
	_collected = true
	collision_layer = 0
	collision_mask = 0
	freeze = true
	queue_free()


# ---------------------------------------------------------------------------
# Сборка тела
# ---------------------------------------------------------------------------

func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var visual := build_visual(item_id)
	visual.name = "Visual"
	add_child(visual)

	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = build_shape(item_id)
	add_child(collision)


func _carry_of(player: Node) -> Node:
	if player == null or not is_instance_valid(player):
		return null
	var carry: Variant = player.get("carry")
	return carry as Node


# ---------------------------------------------------------------------------
# Модели по item_id (статические)
# ---------------------------------------------------------------------------

## label_id — этикетка бутылки; пусто — активная из WorldState.
static func build_visual(p_item_id: String, label_id: String = "") -> Node3D:
	var root := Node3D.new()
	if BOTTLE_IDS.has(p_item_id):
		_bottle(root, p_item_id, label_id)
	elif p_item_id == "water_bucket" or p_item_id == "wort_bucket" \
			or p_item_id == "fermented_kvass" or p_item_id == "fermented_kvass_okroshka":
		_bucket(root, p_item_id)
	elif SACK_IDS.has(p_item_id):
		_sack(root, p_item_id)
	elif p_item_id == "yeast":
		_yeast_pack(root)
	elif p_item_id == "forest_berries":
		_berries(root)
	elif p_item_id == "wild_herbs":
		_herbs(root)
	elif p_item_id == "rope":
		_rope(root)
	elif p_item_id == "birch_wood":
		_logs(root, BIRCH_BARK, BIRCH_CUT, BIRCH_MARK)
	elif p_item_id == "pine_wood" or p_item_id == "wood" \
			or p_item_id == "firewood":
		_logs(root, PINE_BARK, PINE_CUT, Color(0.0, 0.0, 0.0, 0.0))
	elif p_item_id == "cloth":
		_cloth(root)
	elif p_item_id == "scrap_metal":
		_scrap(root)
	else:
		# Незнакомый id — аккуратный брусок, чтобы предмет всё равно читался.
		_add_box(root, Vector3(0.22, 0.16, 0.18), Vector3.ZERO,
			Color(0.62, 0.55, 0.42), 0.9)
	return root


## Коллизия по силуэту: бутылка — цилиндр, материалы — коробка.
static func build_shape(p_item_id: String) -> Shape3D:
	if BOTTLE_IDS.has(p_item_id):
		var cylinder := CylinderShape3D.new()
		cylinder.radius = 0.052 * BOTTLE_SCALE
		cylinder.height = 0.30 * BOTTLE_SCALE
		return cylinder
	var box := BoxShape3D.new()
	match p_item_id:
		"rope":
			box.size = Vector3(0.26, 0.16, 0.26)
		"water_bucket", "wort_bucket", "fermented_kvass", "fermented_kvass_okroshka":
			box.size = Vector3(0.27, 0.24, 0.27)
		"rye_seeds", "rye_grain", "rye_rusks", "rye_flour", "fertilizer":
			box.size = Vector3(0.24, 0.27, 0.22)
		"yeast":
			box.size = Vector3(0.16, 0.12, 0.09)
		"forest_berries":
			box.size = Vector3(0.21, 0.14, 0.18)
		"wild_herbs":
			box.size = Vector3(0.18, 0.24, 0.14)
		"pine_wood", "birch_wood", "wood", "firewood":
			box.size = Vector3(0.36, 0.22, 0.26)
		"cloth":
			box.size = Vector3(0.34, 0.24, 0.26)
		"scrap_metal":
			box.size = Vector3(0.40, 0.16, 0.30)
		_:
			box.size = Vector3(0.24, 0.18, 0.20)
	return box


## Бутылка: тело, плечи, горлышко, этикетка с полосой и пробка.
## Центр модели — в центре коллизии (низ на y = -0.15 * BOTTLE_SCALE).
static func _bottle(root: Node3D, p_item_id: String, p_label_id: String) -> void:
	var glass := KVASS_CLASSIC_GLASS
	var label := CLASSIC_LABEL
	match p_item_id:
		"bottle_kvass_okroshka":
			glass = KVASS_OKROSHKA_GLASS
			label = OKROSHKA_LABEL
		"bottle_kvass_berry":
			glass = BERRY_GLASS
			label = BERRY_LABEL
		"bottle_kvass_herbal":
			glass = HERBAL_GLASS
			label = HERBAL_LABEL
		"vinegar_kvass", "bottle_vinegar":
			glass = VINEGAR_GLASS
			label = VINEGAR_LABEL
		"empty_bottle":
			glass = EMPTY_GLASS
	var body := _add_cylinder(root, 0.045, 0.22, -0.04, glass, 0.25)
	var shoulder := _add_cylinder(root, 0.036, 0.04, 0.085, glass, 0.25)
	var neck := _add_cylinder(root, 0.019, 0.09, 0.105, glass, 0.25)
	# Пустая тара: без этикетки и пробки, стекло светлее и полупрозрачное —
	# такую бутылку видно с земли сразу, не подходя к ней.
	if p_item_id != "empty_bottle":
		var label_id := p_label_id
		if label_id.is_empty():
			var world := _autoload("WorldState")
			if world != null:
				label_id = String(world.get("active_label_id"))
		var label_part := _add_cylinder(root, 0.0465, 0.07, -0.035, label, 0.9)
		label_part.material_override = label_material(label_id, label)
		_add_cylinder(root, 0.0475, 0.014, -0.005, LABEL_ACCENT, 0.9)
		_add_cylinder(root, 0.021, 0.03, 0.165, CORK_COLOR, 0.95)
	else:
		var empty_glass := _glass_material(EMPTY_GLASS)
		for part: MeshInstance3D in [body, shoulder, neck]:
			part.material_override = empty_glass
	# Масштабируем детали, а не root: root.scale может задавать внешний узел.
	for child in root.get_children():
		var part := child as Node3D
		part.position *= BOTTLE_SCALE
		part.scale *= BOTTLE_SCALE


## Моток верёвки: два кольца друг на друге и короткий хвост вбок.
static func _rope(root: Node3D) -> void:
	for entry in [[-0.02, 0.11, 0.0], [0.04, 0.10, 25.0]]:
		var mesh := TorusMesh.new()
		mesh.inner_radius = 0.052
		mesh.outer_radius = float(entry[1])
		mesh.rings = 12
		mesh.ring_segments = 6
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.position = Vector3(0.0, float(entry[0]), 0.0)
		instance.rotation_degrees = Vector3(0.0, float(entry[2]), 0.0)
		instance.material_override = _material(ROPE_COLOR, 0.95)
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(instance)
	_add_cylinder(root, 0.016, 0.20, -0.02, ROPE_COLOR, 0.95, 0.0,
		Vector3(0.0, 0.0, 90.0), Vector3(0.13, -0.02, 0.02))


## Брёвна пирамидкой: два внизу, одно сверху. `mark` — цвет поперечных полос
## (берёзовые «чёрточки»); прозрачный mark — брёвна без полос.
static func _logs(root: Node3D, bark: Color, cut: Color, mark: Color) -> void:
	var lying := Vector3(0.0, 0.0, 90.0)
	for entry in [
		[Vector3(0.0, -0.03, -0.06), 6.0],
		[Vector3(0.0, -0.03, 0.06), -6.0],
		[Vector3(0.0, 0.05, 0.0), 14.0],
	]:
		var at: Vector3 = entry[0]
		_add_cylinder(root, 0.055, 0.34, at.y, bark, 0.9, 0.0,
			lying, Vector3(at.x, 0.0, at.z))
		# Торцы светлее коры — бревно читается срубленным, а не палкой.
		for side: float in [-1.0, 1.0]:
			_add_cylinder(root, 0.052, 0.012, at.y, cut, 0.9, 0.0,
				lying, Vector3(side * 0.17, 0.0, at.z))
		if mark.a > 0.0:
			for side: float in [-0.07, 0.08]:
				_add_cylinder(root, 0.0565, 0.012, at.y, mark, 0.95, 0.0,
					lying, Vector3(side, 0.0, at.z))


## Ткань: свёрнутый рулон с синей полосой и стопка отреза сверху.
static func _cloth(root: Node3D) -> void:
	var along_x := Vector3(0.0, 0.0, 90.0)
	_add_cylinder(root, 0.085, 0.32, -0.02, CLOTH_CREAM, 0.95, 0.0, along_x)
	_add_cylinder(root, 0.088, 0.05, -0.02, CLOTH_BLUE, 0.95, 0.0, along_x)
	_add_box(root, Vector3(0.28, 0.05, 0.24), Vector3(0.0, 0.08, 0.0),
		CLOTH_CREAM, 0.95)
	_add_box(root, Vector3(0.24, 0.04, 0.20), Vector3(0.0, 0.11, 0.0),
		CLOTH_BLUE, 0.95)


## Лом металла: пластины вразнобой, ржавая жестянка и шестерёнка.
static func _scrap(root: Node3D) -> void:
	_add_box(root, Vector3(0.36, 0.03, 0.26), Vector3(0.0, -0.04, 0.0),
		SCRAP_STEEL, 0.7, 0.5, Vector3(0.0, 10.0, 2.0))
	_add_box(root, Vector3(0.30, 0.03, 0.22), Vector3(0.02, 0.0, 0.02),
		SCRAP_RUST, 0.8, 0.3, Vector3(2.0, -24.0, -3.0))
	_add_box(root, Vector3(0.24, 0.03, 0.18), Vector3(-0.03, 0.04, -0.03),
		SCRAP_STEEL, 0.6, 0.5, Vector3(-3.0, 36.0, 4.0))
	_add_cylinder(root, 0.075, 0.035, 0.07, SCRAP_STEEL, 0.55, 0.6,
		Vector3.ZERO, Vector3(0.12, 0.0, 0.06))


## Ведро-кадка: деревянная стенка (усечённый цилиндр), дно, обруч, поверхность
## жидкости внутри и простая дужка поперёк кромки.
##
## Почему стенка без верхней крышки: у CylinderMesh крышка легла бы ровно в
## плоскость жидкости и мигала (z-fighting, ср. HeldItemModels._bucket). Стенка
## двусторонняя, чтобы изнутри кадка не выглядела дырявой.
## Низ модели на y = -0.11 — ровно на коллайдере (0.22 высоты).
static func _bucket(root: Node3D, p_item_id: String) -> void:
	var fill := WATER_FILL
	if p_item_id == "wort_bucket":
		fill = WORT_FILL
	elif p_item_id == "fermented_kvass":
		fill = KVASS_FILL
	elif p_item_id == "fermented_kvass_okroshka":
		fill = KVASS_OKROSHKA_FILL
	var r_bottom := 0.098
	var r_top := 0.125
	var height := 0.22
	var half := height * 0.5

	var wall := _add_cylinder_ex(root, Vector3.ZERO, r_top, r_bottom, height,
		BUCKET_WOOD, 0.85, 0.0, Vector3.ZERO, false, true, true)
	wall.name = "BucketWall"

	# Обруч: короткий цилиндр чуть шире стенки на своей высоте.
	var hoop_y := 0.055
	var hoop_r := lerpf(r_bottom, r_top, (hoop_y + half) / height) + 0.005
	_add_cylinder_ex(root, Vector3(0.0, hoop_y, 0.0), hoop_r, hoop_r, 0.024,
		BUCKET_HOOP, 0.45, 0.55)

	# Жидкость: ниже кромки и чуть уже внутренней стенки — совпадающих граней нет.
	_add_cylinder_ex(root, Vector3(0.0, 0.062, 0.0), 0.112, 0.112,
		0.012, fill, 0.25)

	# Дужка: тонкий брусок поперёк кромки, упирается концами в борта.
	_add_cylinder_ex(root, Vector3(0.0, 0.116, 0.0), 0.008, 0.008, 0.245,
		BUCKET_HANDLE, 0.4, 0.5, Vector3(0.0, 0.0, 90.0))


## Мешок (семена/зерно/сухари/мука/удобрение): пузатое тело, сужающаяся шея и
## завязка. Отличаются только цветом ткани и бечёвки: издалека силуэт один,
## вблизи цвет читает содержимое (олива / пшеница / румяная корка).
## Низ на y = -0.13, верх «уха» на y = +0.126 — в коллайдере 0.27 высоты.
static func _sack(root: Node3D, p_item_id: String) -> void:
	var bag := SACK_SEEDS
	var tie := SACK_SEEDS_TIE
	match p_item_id:
		"rye_grain":
			bag = SACK_GRAIN
			tie = SACK_GRAIN_TIE
		"rye_rusks":
			bag = SACK_RUSKS
			tie = SACK_RUSKS_TIE
		"rye_flour":
			bag = SACK_FLOUR
			tie = SACK_FLOUR_TIE
		"fertilizer":
			bag = SACK_FERTILIZER
			tie = SACK_FERTILIZER_TIE
	# Тело: сплюснутая сфера — мешок «пузатый», а не бочка.
	_add_sphere(root, Vector3(0.0, -0.030, 0.0), Vector3(0.118, 0.100, 0.105),
		bag, 0.95)
	# Шея: цилиндр с сужением вверх (в руке такой мешок держат за горло).
	_add_cylinder_ex(root, Vector3(0.0, 0.078, 0.0), 0.036, 0.075, 0.095,
		bag.lightened(0.04), 0.95)
	# Завязка: кольцо бечёвки, шире шеи на своей высоте.
	_add_cylinder_ex(root, Vector3(0.0, 0.096, 0.0), 0.054, 0.054, 0.026,
		tie, 0.95)


## Дрожжи: кремово-жёлтая пачка-брикет, коричневая полоса-обёртка и верхний
## подворот бумаги. Плоская и компактная — на земле читается как пачка, а не
## как брусок.
static func _yeast_pack(root: Node3D) -> void:
	_add_box(root, Vector3(0.145, 0.105, 0.075), Vector3(0.0, -0.005, 0.0),
		YEAST_PACK, 0.85)
	_add_box(root, Vector3(0.152, 0.032, 0.082), Vector3(0.0, -0.012, 0.0),
		YEAST_BAND, 0.9)
	_add_box(root, Vector3(0.138, 0.012, 0.078), Vector3(0.0, 0.051, 0.0),
		YEAST_PACK.darkened(0.08), 0.9)


## Дары леса: ягоды — гроздь тёмно-бордовых шариков на зелёном листке.
static func _berries(root: Node3D) -> void:
	# Листок под ягодами: сплюснутая сфера, читается как лист, а не как диск.
	_add_sphere(root, Vector3(0.0, -0.055, 0.0), Vector3(0.105, 0.012, 0.078),
		BERRY_LEAF, 0.9)
	# x, y, z, радиус — гроздь из четырёх ягод разного размера.
	for spec: Vector4 in [
		Vector4(-0.038, -0.016, 0.012, 0.038),
		Vector4(0.032, -0.020, 0.024, 0.036),
		Vector4(0.008, 0.010, -0.028, 0.034),
		Vector4(0.050, 0.004, -0.008, 0.030),
	]:
		_add_sphere(root, Vector3(spec.x, spec.y, spec.z),
			Vector3(spec.w, spec.w * 0.92, spec.w), BERRY_BODY, 0.5)


## Дары леса: травы — пучок зелёных стеблей с листьями и перевязью у корня.
static func _herbs(root: Node3D) -> void:
	var base := Vector3(0.0, -0.115, 0.0)
	for i in 5:
		var angle := TAU * float(i) / 5.0
		var spread := 0.055 if i > 0 else 0.0
		var top := Vector3(sin(angle) * spread,
			0.055 + 0.012 * float(i % 2), cos(angle) * spread)
		_add_segment(root, base, top, 0.006, HERB_STEM, 0.9)
		# Лист на конце стебля: вытянутая сплюснутая сфера.
		_add_sphere(root, top + Vector3(0.0, 0.020, 0.0),
			Vector3(0.026, 0.038, 0.020), HERB_LEAF, 0.85)
	# Перевязь у основания — пучок читается собранным, а не раскиданным.
	_add_cylinder_ex(root, Vector3(0.0, -0.082, 0.0), 0.020, 0.021, 0.030,
		HERB_TIE, 0.9)


# ---------------------------------------------------------------------------
# Примитивы
# ---------------------------------------------------------------------------

static func _add_cylinder(root: Node3D, radius: float, height: float, y: float,
		color: Color, roughness: float, metallic: float = 0.0,
		rotation_deg: Vector3 = Vector3.ZERO,
		offset: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius * 0.96
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 1
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = Vector3(offset.x, y + offset.y, offset.z)
	instance.rotation_degrees = rotation_deg
	instance.material_override = _material(color, roughness, metallic)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(instance)
	return instance


## Материал этикетки бутылки: PNG из LabelStore, без неё — ровная бумага цвета сорта.
static func label_material(label_id: String, paper: Color) -> StandardMaterial3D:
	var texture: ImageTexture = null
	if not label_id.is_empty():
		var labels := _autoload("LabelStore")
		if labels != null:
			texture = labels.call("get_texture", label_id) as ImageTexture
	var material: StandardMaterial3D
	if texture == null:
		material = _material(paper, 0.9)
	else:
		material = _material(Color(1, 1, 1, 1), 0.85)
		# Текстура этикетки не тонируется: белый множитель 1.0, а не обрезка 0.9.
		material.albedo_color = Color(1, 1, 1, 1)
		material.albedo_texture = texture
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func _add_box(root: Node3D, size: Vector3, position: Vector3, color: Color,
		roughness: float, metallic: float = 0.0,
		rotation_deg: Vector3 = Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = position
	instance.rotation_degrees = rotation_deg
	instance.material_override = _material(color, roughness, metallic)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(instance)


static func _material(color: Color, roughness: float, metallic: float = 0.0,
		double_sided: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = _tone_safe(color)
	material.roughness = roughness
	material.metallic = metallic
	if double_sided:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## Потолок albedo 0.90 по каналам RGB: на GL Compatibility почти-белый цвет
## выжигает блики (см. docs/GRAPHICS_PLAN.md, палитра долины). Альфа не трогается.
static func _tone_safe(color: Color) -> Color:
	return Color(minf(color.r, 0.90), minf(color.g, 0.90), minf(color.b, 0.90),
		color.a)


## Стекло пустой бутылки: светлее и полупрозрачнее полной, чтобы пустую тару
## видно было сразу. Обычный StandardMaterial3D, без кастомных шейдеров.
static func _glass_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color.r, color.g, color.b, 0.45)
	material.roughness = 0.12
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## Цилиндр с точным центром и управляемыми торцами: стенке кадки верхняя
## крышка не нужна (иначе она копланарна жидкости), жидкости — нужны обе.
static func _add_cylinder_ex(root: Node3D, center: Vector3, top_radius: float,
		bottom_radius: float, height: float, color: Color, roughness: float,
		metallic: float = 0.0, rotation_deg: Vector3 = Vector3.ZERO,
		cap_top: bool = true, cap_bottom: bool = true,
		double_sided: bool = false) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	mesh.cap_top = cap_top
	mesh.cap_bottom = cap_bottom
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = center
	instance.rotation_degrees = rotation_deg
	instance.material_override = _material(color, roughness, metallic, double_sided)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(instance)
	return instance


## Эллипсоид: SphereMesh единичного радиуса, сжатый масштабом узла.
static func _add_sphere(root: Node3D, center: Vector3, radii: Vector3, color: Color,
		roughness: float) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = center
	instance.scale = radii
	instance.material_override = _material(color, roughness)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(instance)
	return instance


## Тонкий цилиндр между двумя точками: стебли трав, веточки.
static func _add_segment(root: Node3D, from: Vector3, to: Vector3, radius: float,
		color: Color, roughness: float) -> MeshInstance3D:
	var direction := to - from
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = maxf(direction.length(), 0.001)
	mesh.radial_segments = 6
	mesh.rings = 1
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.transform = Transform3D(
		Basis(Quaternion(Vector3.UP, direction.normalized())), (from + to) * 0.5)
	instance.material_override = _material(color, roughness)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(instance)
	return instance
