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
	"bottle_kvass_herbal", "bottle_kvass_legend", "bottle_kvass_smoked",
	"bottle_kvass_honey", "bottle_kvass_ginger", "vinegar_kvass", "empty_bottle",
	"bottle_vinegar", "berry_juice", "herb_juice",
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
	"crushed_grain", "dried_malt", "smoked_malt",
]

## Цвета «краски сорта» на кегах, ящиках и пробках (ключ — сорт кваса).
const SORT_PAINT := {
	"classic": Color(0.22, 0.42, 0.24),
	"okroshka": Color(0.80, 0.62, 0.22),
	"berry": Color(0.66, 0.20, 0.28),
	"herbal": Color(0.28, 0.50, 0.22),
	"legend": Color(0.84, 0.66, 0.26),
	"smoked": Color(0.36, 0.22, 0.14),
	"honey": Color(0.86, 0.58, 0.16),
	"ginger": Color(0.62, 0.48, 0.24),
}
## Молочный/глиняный, деревянный и прочие цвета новых предметов быта.
const JUG_CLAY := Color(0.78, 0.62, 0.44)
const MILK_CREAM := Color(0.90, 0.88, 0.80)
const POT_GLAZE := Color(0.70, 0.48, 0.26)
const HONEY_AMBER := Color(0.82, 0.48, 0.08)
const CHEESE_RIND := Color(0.74, 0.52, 0.22)
const CHEESE_PASTE := Color(0.90, 0.80, 0.46)
const GINGER_SKIN := Color(0.78, 0.60, 0.36)
const GINGER_CUT := Color(0.90, 0.80, 0.52)
const KEG_WOOD := Color(0.56, 0.36, 0.18)
const KEG_IRON := Color(0.36, 0.34, 0.32)
const CRATE_WOOD := Color(0.66, 0.50, 0.30)
const CRATE_BATTEN := Color(0.46, 0.32, 0.18)
const BOTTLE_CRATE_GLASS := Color(0.20, 0.32, 0.22)
const PAPER_SHEET := Color(0.90, 0.86, 0.74)
const INK_DARK := Color(0.27, 0.22, 0.18)
const WAX_RED := Color(0.62, 0.16, 0.14)

const KVASS_CLASSIC_GLASS := Color(0.16, 0.30, 0.16)
const KVASS_OKROSHKA_GLASS := Color(0.52, 0.30, 0.12)
const VINEGAR_GLASS := Color(0.72, 0.76, 0.66)
const BERRY_GLASS := Color(0.38, 0.10, 0.18)
const HERBAL_GLASS := Color(0.24, 0.36, 0.15)
const LEGEND_GLASS := Color(0.56, 0.36, 0.10)
const LEGEND_LABEL := Color(0.96, 0.88, 0.60)
const EMPTY_GLASS := Color(0.74, 0.78, 0.72)
const BERRY_LABEL := Color(0.95, 0.83, 0.85)
const HERBAL_LABEL := Color(0.88, 0.92, 0.70)
const CLASSIC_LABEL := Color(0.92, 0.86, 0.66)
const OKROSHKA_LABEL := Color(0.86, 0.90, 0.74)
const VINEGAR_LABEL := Color(0.90, 0.90, 0.86)
const LABEL_ACCENT := Color(0.45, 0.14, 0.12)
const SMOKED_GLASS := Color(0.26, 0.14, 0.08)
const SMOKED_LABEL := Color(0.72, 0.56, 0.40)
const HONEY_GLASS := Color(0.62, 0.40, 0.10)
const HONEY_LABEL := Color(0.96, 0.83, 0.42)
const GINGER_GLASS := Color(0.42, 0.30, 0.13)
const GINGER_LABEL := Color(0.93, 0.82, 0.58)
## Золотая печать ярмарки (флаг fair_golden_mark): поясок и медальон на этикетке.
const GOLD_FOIL := Color(0.88, 0.70, 0.26)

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
## Границы мира по горизонтали: долина, город за восточным тоннелем (до x = 334)
## и лесопилка за западным (до x = -240). Раньше предел был ±120, и покупка в
## городе/лесопилке с занятыми руками телепортировалась во двор долины.
const WORLD_MIN_X := -260.0
const WORLD_MAX_X := 344.0
const WORLD_LIMIT_Z := 120.0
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
	mass = bottle_mass if is_bottle(item_id) else (18.0 if item_id == "sawmill_log" else material_mass)
	_build()


func _physics_process(_delta: float) -> void:
	# Дыра в коллайдере/телепорт/бросок «в бесконечность» не должны терять
	# предмет навсегда: мягко возвращаем его на двор и гасим скорости.
	if _collected or _is_in_bounds():
		return
	_return_to_safe_point()


## Предмет в пределах мира: над порогом падения и не вылетел по x/z.
func _is_in_bounds() -> bool:
	var at := global_position
	return at.y >= FALL_LIMIT_Y \
			and at.x >= WORLD_MIN_X and at.x <= WORLD_MAX_X \
			and absf(at.z) <= WORLD_LIMIT_Z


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
	elif p_item_id == "sawmill_log":
		_sawmill_log(root)
	elif p_item_id == "cloth":
		_cloth(root)
	elif p_item_id == "scrap_metal":
		_scrap(root)
	elif p_item_id == "boards" or p_item_id == "fine_boards":
		_boards(root, p_item_id == "fine_boards")
	elif p_item_id == "engine":
		_engine(root)
	elif p_item_id == "canister":
		_canister(root)
	elif p_item_id == "milk":
		_milk_jug(root)
	elif p_item_id == "honey":
		_honey_pot(root)
	elif p_item_id == "cheese":
		_cheese_wheel(root)
	elif p_item_id == "ginger":
		_ginger_root(root)
	elif p_item_id == "empty_keg" or p_item_id.begins_with("keg_"):
		_keg(root, p_item_id)
	elif p_item_id.begins_with("crate_"):
		_crate(root, p_item_id)
	elif p_item_id == "notebook_page_3":
		_page(root)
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
		"rye_seeds", "rye_grain", "rye_rusks", "rye_flour", "fertilizer", "crushed_grain", "dried_malt", "smoked_malt":
			box.size = Vector3(0.24, 0.27, 0.22)
		"yeast":
			box.size = Vector3(0.16, 0.12, 0.09)
		"forest_berries":
			box.size = Vector3(0.21, 0.14, 0.18)
		"wild_herbs":
			box.size = Vector3(0.18, 0.24, 0.14)
		"pine_wood", "birch_wood", "wood", "firewood":
			box.size = Vector3(0.36, 0.22, 0.26)
		"sawmill_log":
			box.size = Vector3(3.6, 0.5, 0.5)
		"cloth":
			box.size = Vector3(0.34, 0.24, 0.26)
		"scrap_metal":
			box.size = Vector3(0.40, 0.16, 0.30)
		"boards", "fine_boards":
			box.size = Vector3(0.62, 0.13, 0.34)
		"engine":
			box.size = Vector3(0.50, 0.46, 0.42)
		"milk":
			box.size = Vector3(0.24, 0.28, 0.20)
		"honey":
			box.size = Vector3(0.22, 0.32, 0.22)
		"cheese":
			box.size = Vector3(0.30, 0.16, 0.24)
		"ginger":
			box.size = Vector3(0.22, 0.12, 0.16)
		"notebook_page_3":
			box.size = Vector3(0.22, 0.27, 0.10)
		"empty_keg":
			box.size = Vector3(0.38, 0.31, 0.31)
		_:
			box.size = Vector3(0.24, 0.18, 0.20)
	if p_item_id.begins_with("keg_"):
		box.size = Vector3(0.38, 0.31, 0.31)
	elif p_item_id.begins_with("crate_"):
		box.size = Vector3(0.40, 0.18, 0.29)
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
		"bottle_kvass_legend":
			glass = LEGEND_GLASS
			label = LEGEND_LABEL
		"bottle_kvass_smoked":
			glass = SMOKED_GLASS
			label = SMOKED_LABEL
		"bottle_kvass_honey":
			glass = HONEY_GLASS
			label = HONEY_LABEL
		"bottle_kvass_ginger":
			glass = GINGER_GLASS
			label = GINGER_LABEL
		"vinegar_kvass", "bottle_vinegar":
			glass = VINEGAR_GLASS
			label = VINEGAR_LABEL
		"empty_bottle":
			glass = EMPTY_GLASS
		"berry_juice":
			glass = Color(0.46, 0.12, 0.20)
			label = Color(0.94, 0.86, 0.82)
		"herb_juice":
			glass = Color(0.28, 0.44, 0.22)
			label = Color(0.90, 0.92, 0.76)
	# Точёный силуэт, как у бутылки в руках (KvassModels.build_kvass_bottle):
	# корпус с округлым дном, плавные плечики, горлышко с валиком под пробку.
	var body := _add_lathe(root, [
		Vector2(0.0, -0.1500), Vector2(0.0360, -0.1500), Vector2(0.0440, -0.1478),
		Vector2(0.0492, -0.1430), Vector2(0.0500, -0.1386), Vector2(0.0500, 0.0262)],
		16, glass, 0.25, 0.0)
	var shoulder := _add_lathe(root, [
		Vector2(0.0500, 0.0262), Vector2(0.0458, 0.0435), Vector2(0.0412, 0.0570),
		Vector2(0.0320, 0.0720), Vector2(0.0210, 0.0833)], 16, glass, 0.25, 0.0)
	var neck := _add_lathe(root, [
		Vector2(0.0210, 0.0833), Vector2(0.0180, 0.1310), Vector2(0.0238, 0.1376),
		Vector2(0.0238, 0.1443), Vector2(0.0190, 0.1500)], 14, glass, 0.25, 0.0)
	# Пустая тара: без этикетки и пробки, стекло светлее и полупрозрачное —
	# такую бутылку видно с земли сразу, не подходя к ней.
	if p_item_id != "empty_bottle":
		var label_id := p_label_id
		if label_id.is_empty():
			var world := _autoload("WorldState")
			if world != null:
				label_id = String(world.get("active_label_id"))
		var label_part := _add_lathe(root, [Vector2(0.0508, -0.0740), Vector2(0.0508, 0.0040)],
			16, label, 0.9)
		label_part.material_override = label_material(label_id, label)
		_add_lathe(root, [Vector2(0.0522, -0.0125), Vector2(0.0522, 0.0035)], 16,
			LABEL_ACCENT, 0.9)
		_add_lathe(root, [Vector2(0.0, 0.1500), Vector2(0.0215, 0.1500),
			Vector2(0.0215, 0.1780), Vector2(0.0185, 0.1800)], 12, CORK_COLOR, 0.95)
		# Золотая печать ярмарки: золотой поясок поверх этикетки и ободок под горлышком.
		if has_golden_mark() and p_item_id.begins_with("bottle_kvass_"):
			_add_lathe(root, [Vector2(0.0528, -0.0450), Vector2(0.0528, -0.0250)], 16,
				GOLD_FOIL, 0.32)
			_add_lathe(root, [Vector2(0.0516, 0.0060), Vector2(0.0516, 0.0160)], 16,
				GOLD_FOIL, 0.32)
	else:
		var empty_glass := _glass_material(EMPTY_GLASS)
		for part: MeshInstance3D in [body, shoulder, neck]:
			part.material_override = empty_glass
	# Масштабируем детали, а не root: root.scale может задавать внешний узел.
	for child in root.get_children():
		var part := child as Node3D
		part.position *= BOTTLE_SCALE
		part.scale *= BOTTLE_SCALE


## Золотой знак качества ярмарки (Акт IV): золотая печать на бутылках кваса.
static func has_golden_mark() -> bool:
	var world := _autoload("WorldState")
	if world == null:
		return false
	var flags: Variant = world.get("quest_flags")
	return flags is Dictionary and bool((flags as Dictionary).get("fair_golden_mark", false))


## Моток верёвки: три витка толстой кручёной верёвки друг на друге и хвост,
## спускающийся с верхнего витка на землю. Низ на y = -0.08 (дно коллайдера).
static func _rope(root: Node3D) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Три витка: [центр, большой радиус, наклон (градусы), оборотов спирали на виток].
	for coil in [
		[Vector3(0.0, -0.0555, 0.0), 0.078, Vector3(0.0, 8.0, 0.0), 3],
		[Vector3(0.004, -0.0140, 0.002), 0.074, Vector3(1.5, 74.0, 0.0), 2],
		[Vector3(-0.003, 0.0275, -0.001), 0.068, Vector3(-1.5, 150.0, 0.0), 2],
	]:
		_rope_ring(tool, coil[0], float(coil[1]), 0.0245, coil[2], int(coil[3]), 40, 10)
	# Хвост: сходит с верхнего витка наружу, ложится на землю и загибается.
	_rope_tube(tool, [
		Vector3(0.040, 0.040, 0.026), Vector3(0.054, 0.039, 0.036),
		Vector3(0.068, 0.035, 0.046), Vector3(0.080, 0.027, 0.054),
		Vector3(0.086, 0.016, 0.057), Vector3(0.088, 0.000, 0.057),
		Vector3(0.090, -0.018, 0.054), Vector3(0.088, -0.036, 0.050),
		Vector3(0.086, -0.050, 0.048), Vector3(0.088, -0.0565, 0.056),
		Vector3(0.078, -0.0565, 0.068), Vector3(0.064, -0.0565, 0.074),
	], 0.0235, 10, false, 0, 24.0)
	var node := _finish_part(root, tool, ROPE_COLOR, 0.95)
	node.name = "RopeCoil"


## Брёвна пирамидкой 3+2: кора с мягкой продольной волной, светлые торцы с
## годовыми кольцами, сучки; у берёзы (mark.a > 0) — тёмные чёрточки-чечевички.
## Низ на y = -0.11, верх ~ +0.064 — внутри коллайдера 0.36 x 0.22 x 0.26.
static func _logs(root: Node3D, bark: Color, cut: Color, mark: Color) -> void:
	var bark_light := bark.lightened(0.08)
	var bark_tool := SurfaceTool.new()
	bark_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var light_tool := SurfaceTool.new()
	light_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cut_tool := SurfaceTool.new()
	cut_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mark_tool := SurfaceTool.new()
	mark_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Оси полена: локальный Y — вдоль бревна (мировой X), локальный X — вверх,
	# локальный Z — вперёд (+Z); угол сучка/чёрточки меряется от верха к +Z.
	var axis_basis := Basis(Vector3.BACK, PI * 0.5)
	# [центр, полу-длина, рыскание, крен вокруг оси, x сучка, угол сучка (от верха к +Z)].
	var specs := [
		[Vector3(0.0, -0.0640, -0.0830), 0.168, 2.0, -5.0, -0.090, 305.0],
		[Vector3(0.0, -0.0640, 0.0000), 0.172, -1.5, 3.0, 0.000, -1.0],
		[Vector3(0.0, -0.0640, 0.0830), 0.165, 2.5, 6.0, -0.060, 55.0],
		[Vector3(0.002, 0.0185, -0.0415), 0.150, -2.0, -7.0, 0.070, 320.0],
		[Vector3(-0.002, 0.0185, 0.0415), 0.142, 3.0, 5.0, -0.075, 55.0],
	]
	for idx in specs.size():
		var spec: Array = specs[idx]
		var at: Vector3 = spec[0]
		var half: float = spec[1]
		var roll := deg_to_rad(float(spec[3]))
		var basis := Basis(Vector3.UP, deg_to_rad(float(spec[2]))) * Basis(Vector3.RIGHT, roll) * axis_basis
		# Кора: цилиндр с мягкой продольной волной, к торцам волна сходит на нет.
		var log_profile: Array = [
			Vector2(0.0438, -half), Vector2(0.0456, -half + 0.010), Vector2(0.0460, 0.0),
			Vector2(0.0456, half - 0.010), Vector2(0.0438, half),
		]
		_add_fluted_lathe(bark_tool, log_profile, 26, 0.0, 7, 0.05,
			[0.0, 0.7, 1.0, 0.7, 0.0], basis, at)
		# Торцы: слегка выступающий светлый срез с кольцом-канавкой.
		var face_profile: Array = [
			Vector2(0.0446, -0.0025), Vector2(0.0446, 0.0004), Vector2(0.0428, 0.0016),
			Vector2(0.0265, 0.0016), Vector2(0.0251, 0.0004), Vector2(0.0237, 0.0016),
			Vector2(0.0000, 0.0016),
		]
		_lathe_tris(cut_tool, face_profile, 18, 0.0, basis, at + basis * Vector3(0.0, half, 0.0))
		_lathe_tris(cut_tool, face_profile, 18, 0.0, basis * Basis(Vector3.RIGHT, PI),
			at - basis * Vector3(0.0, half, 0.0))
		# Сук: короткий отросток с корой и срезом, вжатый в бок полена.
		if float(spec[5]) > -90.0:
			var stub_angle := deg_to_rad(float(spec[5])) - roll
			var stub_dir := Vector3(cos(stub_angle), 0.0, sin(stub_angle))
			var stub_basis := basis * Basis(Quaternion(Vector3.UP, stub_dir))
			var stub_at := at + basis * (Vector3(0.0, float(spec[4]), 0.0) + stub_dir * 0.0405)
			_lathe_tris(light_tool, [Vector2(0.0122, -0.0140), Vector2(0.0134, -0.0040),
				Vector2(0.0126, 0.0036), Vector2(0.0108, 0.0068)], 12, 0.0, stub_basis, stub_at)
			_lathe_tris(cut_tool, [Vector2(0.0110, 0.0048), Vector2(0.0110, 0.0076),
				Vector2(0.0094, 0.0092), Vector2(0.0000, 0.0096)], 12, 0.0, stub_basis, stub_at)
		# Берёзовые чёрточки-чечевички: плоские тёмные «капли» на коре вдоль бревна.
		if mark.a > 0.0:
			for k in 3:
				var ma := deg_to_rad(float((idx * 53 + k * 125) % 360)) - roll
				var mdir := Vector3(cos(ma), 0.0, sin(ma))
				var mx := float(((idx + k * 2) % 5) - 2) * 0.042
				var mlen := 0.015 + 0.006 * float((k + idx) % 3)
				var mark_basis := basis * Basis(Vector3.UP, mdir, Vector3.UP.cross(mdir))
				_add_ellipsoid(mark_tool, at + basis * (Vector3(0.0, mx, 0.0) + mdir * 0.0422),
					Vector3(mlen, 0.0040, 0.0058), 10, 4, mark_basis)
	var bark_node := _finish_part(root, bark_tool, bark, 0.9)
	bark_node.name = "LogsBark"
	var light_node := _finish_part(root, light_tool, bark_light, 0.9)
	light_node.name = "LogsBarkLight"
	var cut_node := _finish_part(root, cut_tool, cut, 0.9)
	cut_node.name = "LogsCut"
	if mark.a > 0.0:
		var mark_node := _finish_part(root, mark_tool, mark, 0.95)
		mark_node.name = "LogsMarks"


## Длинное бревно с завала лесопилки: 3.6 м вдоль локальной X, торцы с
## годовыми кольцами, волнистая кора, пара сучков. Тот же силуэт, что у брёвен
## штабеля (sawmill_stack._log_mesh), поэтому штабель и завал читаются одним
## материалом. Низ на y = -0.25 (дно коллайдера 3.6 × 0.5 × 0.5).
static func _sawmill_log(root: Node3D) -> void:
	var bark := Color(0.44, 0.29, 0.17)
	var bark_light := Color(0.55, 0.38, 0.22)
	var cut := Color(0.83, 0.67, 0.44)
	var half := 1.8
	var bark_tool := SurfaceTool.new()
	bark_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cut_tool := SurfaceTool.new()
	cut_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var knot_tool := SurfaceTool.new()
	knot_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Ось бревна — локальная Y детали вращения, basis кладёт её вдоль X.
	var basis := Basis(Vector3.BACK, PI * 0.5)
	# Кора: лёгкая конусность (комель толще) и мягкая продольная волна.
	var profile: Array = [
		Vector2(0.222, -half), Vector2(0.238, -half + 0.06), Vector2(0.247, -1.0),
		Vector2(0.239, -0.35), Vector2(0.250, 0.4), Vector2(0.263, 1.1),
		Vector2(0.262, half - 0.06), Vector2(0.250, half),
	]
	_add_fluted_lathe(bark_tool, profile, 36, 0.27, 10, 0.06,
		[0.0, 0.6, 1.0, 0.8, 1.0, 0.9, 0.6, 0.0], basis, Vector3.ZERO)
	# Торцы: светлый срез с двумя кольцами-канавками (годичные кольца).
	for end: float in [-1.0, 1.0]:
		var r := 0.222 if end < 0.0 else 0.250
		var face: Array = [
			Vector2(r, 0.0), Vector2(r, 0.008), Vector2(r * 0.97, 0.016),
			Vector2(r * 0.92, 0.022), Vector2(r * 0.72, 0.022),
			Vector2(r * 0.66, 0.016), Vector2(r * 0.62, 0.022),
			Vector2(r * 0.40, 0.022), Vector2(r * 0.34, 0.016),
			Vector2(r * 0.30, 0.022), Vector2(r * 0.16, 0.024), Vector2(0.0, 0.026),
		]
		var end_basis := basis if end > 0.0 else basis * Basis(Vector3.RIGHT, PI)
		_lathe_tris(cut_tool, face, 24, 0.0, end_basis, basis * Vector3(0.0, end * half, 0.0))
		# Тёмное колечко коры у самого торца — граница среза и ствола.
		_lathe_tris(bark_tool, [Vector2(r + 0.004, -0.004), Vector2(r + 0.004, 0.004),
			Vector2(r - 0.004, 0.004), Vector2(r - 0.004, -0.004)], 24, 0.0,
			end_basis, basis * Vector3(0.0, end * half, 0.0))
	# Сучки: короткие отростки в коре со срезом на конце (светлее коры).
	var knots := [
		[Vector3(0.0, -0.85, 0.0), 50.0, 0.052, 0.250],
		[Vector3(0.0, 0.35, 0.0), 195.0, 0.044, 0.256],
		[Vector3(0.0, 1.15, 0.0), 300.0, 0.058, 0.260],
	]
	for knot: Array in knots:
		var angle := deg_to_rad(float(knot[1]))
		var dir := Vector3(sin(angle), 0.0, cos(angle))
		var kr := float(knot[2])
		var stub_basis := basis * Basis(Quaternion(Vector3.UP, dir))
		var at: Vector3 = (knot[0] as Vector3) + dir * (float(knot[3]) - 0.02)
		var stub_at := basis * at
		_add_fluted_lathe(knot_tool, [Vector2(kr * 1.15, -0.06), Vector2(kr, 0.01),
			Vector2(kr * 0.9, 0.045), Vector2(kr * 0.74, 0.06)], 14, 0.0, 6, 0.12,
			[0.0, 1.0, 0.8, 0.0], stub_basis, stub_at)
		_lathe_tris(cut_tool, [Vector2(kr * 0.76, 0.056), Vector2(kr * 0.72, 0.07),
			Vector2(kr * 0.44, 0.08), Vector2(0.0, 0.083)], 14, 0.0, stub_basis, stub_at)
	_finish_part(root, bark_tool, bark, 0.95).name = "SawmillLogBark"
	_finish_part(root, knot_tool, bark_light, 0.92).name = "SawmillLogKnots"
	_finish_part(root, cut_tool, cut, 0.88).name = "SawmillLogCut"


## Стопка досок: три плашки со светлой гранью и тёмными торцами; улучшенные —
## светлее. Низ на y ≈ -0.065 (дно коллайдера 0.62 × 0.13 × 0.34).
static func _boards(root: Node3D, fine: bool) -> void:
	var plank := Color(0.86, 0.74, 0.52) if fine else Color(0.76, 0.58, 0.36)
	var edge := plank.lightened(0.16)
	var dark := plank.darkened(0.32)
	_add_box(root, Vector3(0.62, 0.036, 0.34), Vector3(0.0, -0.045, 0.0), plank, 0.9)
	_add_box(root, Vector3(0.625, 0.012, 0.345), Vector3(0.0, -0.040, 0.0), edge, 0.9)
	_add_box(root, Vector3(0.56, 0.036, 0.30), Vector3(0.03, -0.006, 0.02), plank, 0.9, 0.0,
		Vector3(0.0, 5.0, 0.0))
	_add_box(root, Vector3(0.565, 0.012, 0.304), Vector3(0.03, -0.001, 0.02), edge, 0.9, 0.0,
		Vector3(0.0, 5.0, 0.0))
	_add_box(root, Vector3(0.50, 0.032, 0.26), Vector3(-0.03, 0.030, -0.01), plank, 0.9, 0.0,
		Vector3(0.0, -6.0, 0.0))
	_add_box(root, Vector3(0.11, 0.034, 0.342), Vector3(0.255, -0.045, 0.0), dark, 0.95)
	_add_box(root, Vector3(0.07, 0.030, 0.264), Vector3(0.185, 0.030, -0.01), dark, 0.95)


## Двигатель грузовика с лесопилки: чугунный блок с головкой, шкивом, патрубком
## и поддоном. Центр — в центре коллизии (0.50 × 0.46 × 0.42).
static func _engine(root: Node3D) -> void:
	var block := Color(0.24, 0.25, 0.27)
	var head := Color(0.34, 0.36, 0.38)
	var rust := Color(0.46, 0.25, 0.15)
	var steel := Color(0.62, 0.64, 0.66)
	_add_box(root, Vector3(0.46, 0.24, 0.34), Vector3(0.0, -0.05, 0.0), block, 0.6, 0.4)
	_add_box(root, Vector3(0.44, 0.10, 0.30), Vector3(0.0, 0.12, 0.0), head, 0.6, 0.4)
	_add_box(root, Vector3(0.30, 0.08, 0.26), Vector3(0.02, 0.20, 0.0), rust, 0.85)
	_add_box(root, Vector3(0.06, 0.20, 0.20), Vector3(0.26, 0.02, 0.0), steel, 0.4, 0.6)
	_add_box(root, Vector3(0.10, 0.10, 0.40), Vector3(-0.14, 0.16, 0.0), rust, 0.85)
	_add_box(root, Vector3(0.08, 0.26, 0.08), Vector3(-0.14, 0.24, 0.14), steel, 0.4, 0.6)
	_add_box(root, Vector3(0.40, 0.06, 0.30), Vector3(0.0, -0.20, 0.0), Color(0.16, 0.16, 0.18), 0.7)


## Ткань: стопка сложенных полотен (кремовое и синее) и рулон-болт поверх них
## с двумя синими полосами и спиральными торцами. Низ на y = -0.12.
static func _cloth(root: Node3D) -> void:
	var cream_tool := SurfaceTool.new()
	cream_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blue_tool := SurfaceTool.new()
	blue_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var end_tool := SurfaceTool.new()
	end_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Сложенные полотна: два слоя-«подушки» со скруглёнными рёбрами.
	_add_superellipsoid(cream_tool, Vector3(0.0, -0.0920, 0.0), Vector3(0.155, 0.0280, 0.115),
		Basis.from_euler(Vector3(0.0, deg_to_rad(4.0), 0.0)), 0.30, 0.30, 28, 10)
	_add_superellipsoid(blue_tool, Vector3(0.008, -0.0400, -0.004), Vector3(0.146, 0.0260, 0.107),
		Basis.from_euler(Vector3(0.0, deg_to_rad(-7.0), 0.0)), 0.30, 0.30, 28, 10)
	# Рулон поверх стопки: ось вдоль X, чуть развёрнут; торцы — спиральные срезы.
	var roll_at := Vector3(0.0, 0.0440, 0.004)
	var roll_basis := Basis(Vector3.UP, deg_to_rad(13.0)) * Basis(Vector3.BACK, -PI * 0.5)
	var roll_r := 0.0540
	var roll_half := 0.148
	_lathe_tris(cream_tool, [
		Vector2(roll_r - 0.008, -roll_half), Vector2(roll_r, -roll_half + 0.004),
		Vector2(roll_r, -roll_half + 0.020), Vector2(roll_r, 0.0),
		Vector2(roll_r, roll_half - 0.020), Vector2(roll_r, roll_half - 0.004),
		Vector2(roll_r - 0.008, roll_half),
	], 26, 0.0, roll_basis, roll_at)
	# Две синие полосы-обвязки вокруг рулона.
	for offset: float in [-0.070, 0.070]:
		_lathe_tris(blue_tool, [Vector2(0.0500, -0.0110), Vector2(0.0552, -0.0110),
			Vector2(0.0558, -0.0070), Vector2(0.0558, 0.0070), Vector2(0.0552, 0.0110),
			Vector2(0.0500, 0.0110)], 26, 0.0, roll_basis, roll_at + roll_basis * Vector3(0.0, offset, 0.0))
	# Торцы рулона: спиральные срезы с канавками-витками.
	var end_profile: Array = [
		Vector2(0.0462, -0.0030), Vector2(0.0462, 0.0008), Vector2(0.0440, 0.0016),
		Vector2(0.0330, 0.0016), Vector2(0.0318, 0.0002), Vector2(0.0306, 0.0016),
		Vector2(0.0180, 0.0016), Vector2(0.0168, 0.0002), Vector2(0.0156, 0.0016),
		Vector2(0.0000, 0.0016),
	]
	_lathe_tris(end_tool, end_profile, 22, 0.0, roll_basis, roll_at + roll_basis * Vector3(0.0, roll_half, 0.0))
	_lathe_tris(end_tool, end_profile, 22, 0.0, roll_basis * Basis(Vector3.RIGHT, PI),
		roll_at - roll_basis * Vector3(0.0, roll_half, 0.0))
	_finish_part(root, cream_tool, CLOTH_CREAM, 0.95).name = "ClothCream"
	_finish_part(root, blue_tool, CLOTH_BLUE, 0.95).name = "ClothBlue"
	_finish_part(root, end_tool, CLOTH_CREAM.darkened(0.12), 0.95).name = "ClothEnds"


## Лом металла: стопка гнутых листов (сталь и ржавчина), изогнутая труба,
## выглядывающая из кучи на землю, и шестерёнка с зубьями, приставленная сбоку.
## Низ на y = -0.08 (дно коллайдера 0.40 x 0.16 x 0.30).
static func _scrap(root: Node3D) -> void:
	var steel_tool := SurfaceTool.new()
	steel_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rust_tool := SurfaceTool.new()
	rust_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark_tool := SurfaceTool.new()
	dark_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Листы: тонкие стальные полосы со скруглёнными рёбрами, вразнобой; верхний — ржавый.
	_add_superellipsoid(steel_tool, Vector3(-0.010, -0.0680, 0.000), Vector3(0.180, 0.0120, 0.124),
		Basis.from_euler(Vector3(deg_to_rad(1.0), deg_to_rad(6.0), deg_to_rad(0.5))), 0.18, 0.18, 28, 8)
	_add_superellipsoid(dark_tool, Vector3(0.020, -0.0460, 0.012), Vector3(0.150, 0.0110, 0.104),
		Basis.from_euler(Vector3(deg_to_rad(-1.5), deg_to_rad(-18.0), deg_to_rad(2.0))), 0.18, 0.18, 26, 8)
	_add_superellipsoid(rust_tool, Vector3(-0.030, -0.0240, -0.014), Vector3(0.120, 0.0110, 0.084),
		Basis.from_euler(Vector3(deg_to_rad(2.0), deg_to_rad(24.0), deg_to_rad(-3.0))), 0.18, 0.18, 24, 8)
	# Изогнутая труба: из-под верхнего листа через край кучи на землю.
	_tube_tris(steel_tool, [
		Vector3(0.020, -0.022, -0.010),
		Vector3(0.045, 0.000, 0.020),
		Vector3(0.072, 0.006, 0.052),
		Vector3(0.100, -0.006, 0.080),
		Vector3(0.118, -0.032, 0.092),
		Vector3(0.125, -0.0565, 0.096),
	], 0.0215, 12)
	# Шестерёнка: лежит плашмя на ржавом листе, зубья — волнистым ободом.
	var gear_at := Vector3(-0.058, 0.0070, 0.022)
	var gear_basis := Basis(Vector3.UP, deg_to_rad(-24.0)) * Basis(Vector3.RIGHT, deg_to_rad(68.0))
	var gear_profile: Array = [
		Vector2(0.0000, -0.0100), Vector2(0.0340, -0.0100), Vector2(0.0460, -0.0100),
		Vector2(0.0540, -0.0080), Vector2(0.0560, -0.0040), Vector2(0.0560, 0.0040),
		Vector2(0.0540, 0.0080), Vector2(0.0460, 0.0100), Vector2(0.0340, 0.0100),
		Vector2(0.0000, 0.0100),
	]
	_add_fluted_lathe(steel_tool, gear_profile, 32, 0.0, 8, 0.16,
		[0.0, 0.0, 0.15, 0.8, 1.0, 1.0, 0.8, 0.15, 0.0, 0.0], gear_basis, gear_at)
	# Ступица шестерёнки с двух сторон.
	_lathe_tris(dark_tool, [Vector2(0.0000, -0.0145), Vector2(0.0130, -0.0145),
		Vector2(0.0155, -0.0115), Vector2(0.0155, 0.0115), Vector2(0.0130, 0.0145),
		Vector2(0.0000, 0.0145)], 16, 0.0, gear_basis, gear_at)
	_finish_part(root, steel_tool, SCRAP_STEEL, 0.6, 0.5).name = "ScrapSteel"
	_finish_part(root, rust_tool, SCRAP_RUST, 0.8, 0.25).name = "ScrapRust"
	_finish_part(root, dark_tool, SCRAP_STEEL.darkened(0.2), 0.55, 0.55).name = "ScrapDark"


## Ведро-кадка: точёный деревянный корпус (плавная пятка, сужение, округлые
## плечики), железные торы — обод по кромке и срединный обруч, плоская
## поверхность жидкости, дужка-дуга из 17 точек в ушках-петлях на стенке.
##
## Почему корпус без верхней крышки: плоская крышка легла бы ровно в плоскость
## жидкости и мигала (z-fighting, ср. HeldItemModels._bucket). Корпус
## двусторонний, чтобы изнутри кадка не выглядела дырявой.
## Низ модели на y = -0.11 — ровно на коллайдере (0.22 высоты).
static func _bucket(root: Node3D, p_item_id: String) -> void:
	var fill := WATER_FILL
	if p_item_id == "wort_bucket":
		fill = WORT_FILL
	elif p_item_id == "fermented_kvass":
		fill = KVASS_FILL
	elif p_item_id == "fermented_kvass_okroshka":
		fill = KVASS_OKROSHKA_FILL
	var segments := _segments(16)
	# Фаза поворота: грань стенки смотрит точно в ±X, чтобы ушки-петли легли на неё.
	var phase := PI * 0.5 - PI / float(segments)

	# Корпус (высота 0.22, r 0.098 -> 0.125): 8 точек профиля — пятка, сужение,
	# округлые плечики к борту.
	var wall_profile := [Vector2(0.1000, -0.1100), Vector2(0.1102, -0.1089),
		Vector2(0.1154, -0.1041), Vector2(0.1173, -0.0960),
		Vector2(0.1200, -0.0254), Vector2(0.1223, 0.0508),
		Vector2(0.1244, 0.0888), Vector2(0.1262, 0.1100)]
	var wall_at := func(y: float) -> float:
		for i in wall_profile.size() - 1:
			var a: Vector2 = wall_profile[i]
			var b: Vector2 = wall_profile[i + 1]
			if y <= b.y:
				return lerpf(a.x, b.x, clampf((y - a.y) / (b.y - a.y), 0.0, 1.0))
		return (wall_profile[wall_profile.size() - 1] as Vector2).x
	var wall := _add_lathe(root, wall_profile, segments, BUCKET_WOOD, 0.85, 0.0, true, phase)
	wall.name = "BucketWall"

	# Дно: закрывает пятку снизу и даёт внутренний пол; край совпадает с низом
	# стенки, дерево то же — корпус точёный.
	var bottom := _add_lathe(root, [Vector2(0.0, -0.1100), Vector2(0.1005, -0.1100),
		Vector2(0.1130, -0.1068), Vector2(0.1170, -0.0956), Vector2(0.0, -0.0948)],
		segments, BUCKET_WOOD, 0.85, 0.0, false, phase)
	bottom.name = "BucketFloor"

	# Жидкость: плоский диск ниже кромки и чуть уже внутренней стенки —
	# совпадающих граней нет; двусторонний, чтобы читался и с изнанки.
	var liquid := _add_lathe(root, [Vector2(0.112, 0.0), Vector2(0.0, 0.0)], 12,
		fill, 0.25, 0.0, true)
	liquid.position = Vector3(0.0, 0.068, 0.0)

	# Железо — одна деталь (1 draw call): обод-тор по кромке (обнимает верх
	# стенки) и срединный обруч-тор ниже уровня жидкости.
	var iron := SurfaceTool.new()
	iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(iron, _ring_profile(0.1265, 0.0068, 0.1138, 8), segments, phase,
		Basis.IDENTITY, Vector3.ZERO, true)
	_lathe_tris(iron, _ring_profile(float(wall_at.call(0.055)) + 0.0016, 0.0052, 0.055, 6),
		segments, phase, Basis.IDENTITY, Vector3.ZERO, true)
	var band := _finish_part(root, iron, BUCKET_HOOP, 0.45, 0.55)
	band.name = "BucketHoop"

	# Дужка — одна деталь (1 draw call): петли-ушки на бобышках у стенки и
	# дуга-проволока из 17 точек, продетая сквозь петли.
	var steel := SurfaceTool.new()
	steel.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Ушки-петли — на высоте обода: бобышка на стенке, кольцо-петля обнимает
	# тор-обод снаружи, дужка продета сквозь петлю.
	var ear_y := 0.108
	var slope: float = (float(wall_at.call(ear_y)) - float(wall_at.call(ear_y - 0.020))) / 0.020
	var tilt := atan(slope)
	var facet: float = float(wall_at.call(ear_y)) * cos(PI / float(segments))
	for side: float in [-1.0, 1.0]:
		var ear_basis := Basis(Vector3(0.0, 0.0, 1.0), -side * (PI * 0.5 + tilt))
		var axis := ear_basis * Vector3.UP
		var base := Vector3(side * facet, ear_y, 0.0) + axis * 0.0002
		_lathe_tris(steel, [Vector2(0.0, 0.0), Vector2(0.0128, 0.0),
			Vector2(0.0132, 0.0060), Vector2(0.0, 0.0072)], 10, 0.0, ear_basis, base)
		_lathe_tris(steel, _ring_profile(0.0135, 0.0030, 0.0, 6), 10, 0.0, ear_basis,
			base + axis * 0.0072, true)
	var pivot_at := Vector2(facet + 0.0074 * cos(tilt), ear_y - 0.0074 * sin(tilt))
	var apex_y := 0.126
	var rise := apex_y - pivot_at.y
	var radius := (pivot_at.x * pivot_at.x + rise * rise) / (2.0 * rise)
	var half_angle := asin(pivot_at.x / radius)
	var arc: Array = []
	for k in 17:
		var angle := -half_angle + 2.0 * half_angle * float(k) / 16.0
		arc.append(Vector3(radius * sin(angle), apex_y - radius + radius * cos(angle), 0.0))
	_tube_tris(steel, arc, 0.0065, 8)
	var handle := _finish_part(root, steel, BUCKET_HANDLE, 0.4, 0.5)
	handle.name = "BucketHandle"


## Мешок (семена/зерно/сухари/мука/удобрение): пузатое тело, стянутая бечёвкой
## горловина с отворотом-«ухом», бечёвка с узлом и хвостиками, заплата на пузе.
## Низ на y = -0.135, верх отворота +0.135 — в коллайдере 0.24 x 0.27 x 0.22.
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
		"crushed_grain":
			bag = Color(0.84, 0.76, 0.58)
			tie = Color(0.60, 0.50, 0.34)
		"dried_malt":
			bag = Color(0.74, 0.62, 0.44)
			tie = Color(0.50, 0.38, 0.24)
		"smoked_malt":
			bag = Color(0.52, 0.42, 0.32)
			tie = Color(0.34, 0.26, 0.20)
	# Тело: дно -> пузо -> плечи -> перехват -> отворот -> горловина внутрь.
	var body_profile: Array = [
		Vector2(0.0000, -0.1350), Vector2(0.0450, -0.1350), Vector2(0.0800, -0.1310),
		Vector2(0.0960, -0.1180), Vector2(0.1060, -0.0900), Vector2(0.1100, -0.0500),
		Vector2(0.1090, -0.0100), Vector2(0.1010, 0.0300), Vector2(0.0850, 0.0600),
		Vector2(0.0620, 0.0820), Vector2(0.0460, 0.0940), Vector2(0.0420, 0.1020),
		Vector2(0.0500, 0.1120), Vector2(0.0620, 0.1220), Vector2(0.0660, 0.1300),
		Vector2(0.0600, 0.1350), Vector2(0.0500, 0.1300), Vector2(0.0400, 0.1180),
		Vector2(0.0000, 0.1120),
	]
	var body_tool := SurfaceTool.new()
	body_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(body_tool, body_profile, 28, 0.0)
	_finish_part(root, body_tool, bag, 0.95).name = "SackBody"

	# Бечёвка: два витка на перехвате, узел и два хвостика по пузу.
	var tie_tool := SurfaceTool.new()
	tie_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(tie_tool, _ring_profile(0.0460, 0.0048, 0.0990, 8), 20, 0.0, Basis.IDENTITY,
		Vector3.ZERO, true)
	_lathe_tris(tie_tool, _ring_profile(0.0478, 0.0044, 0.1065, 8), 20, 0.0, Basis.IDENTITY,
		Vector3.ZERO, true)
	_add_ellipsoid(tie_tool, Vector3(0.004, 0.1010, 0.0510), Vector3(0.0088, 0.0098, 0.0074), 10, 5)
	for dir: float in [-1.0, 1.0]:
		_tube_tris(tie_tool, [
			Vector3(0.004 + dir * 0.002, 0.0980, 0.0535),
			Vector3(dir * 0.012, 0.0780, 0.0700),
			Vector3(dir * 0.019, 0.0500, 0.0870),
			Vector3(dir * 0.020, 0.0200, 0.0950),
			Vector3(dir * 0.016, -0.0040, 0.1000),
		], 0.0032, 6)
	_finish_part(root, tie_tool, tie, 0.95).name = "SackTwine"

	# Заплата на пузе (чуть светлее бечёвки) — мешок читается поношенным.
	var patch_tool := SurfaceTool.new()
	patch_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dir2 := Vector3(sin(0.30), 0.0, cos(0.30))
	_add_superellipsoid(patch_tool, dir2 * 0.1070 + Vector3(0.0, -0.0280, 0.0),
		Vector3(0.0260, 0.0300, 0.0050), Basis(Vector3.UP, atan2(dir2.x, dir2.z)),
		0.42, 0.42, 16, 5)
	_finish_part(root, patch_tool, tie.lightened(0.18), 0.95).name = "SackPatch"


## Дрожжи: бумажный брикет в обёртке — кремовая подушечка, бурый бумажный пояс,
## верхний подворот и печатная этикетка на передней грани.
## Низ на y = -0.06, верх +0.055 (коллайдер 0.16 x 0.12 x 0.09).
static func _yeast_pack(root: Node3D) -> void:
	var pack_tool := SurfaceTool.new()
	pack_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var band_tool := SurfaceTool.new()
	band_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var label_tool := SurfaceTool.new()
	label_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var print_tool := SurfaceTool.new()
	print_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Брикет: скруглённая подушечка.
	_add_superellipsoid(pack_tool, Vector3(0.0, -0.0070, 0.0), Vector3(0.0770, 0.0520, 0.0380),
		Basis.IDENTITY, 0.36, 0.36, 24, 10)
	# Пояс-обёртка: чуть шире и толще брикета, с мягкими рёбрами.
	_add_superellipsoid(band_tool, Vector3(0.0, -0.0070, 0.0), Vector3(0.0790, 0.0230, 0.0400),
		Basis.IDENTITY, 0.24, 0.24, 24, 8)
	# Верхний подворот бумаги и этикетка на передней грани с двумя строками «печати».
	_add_superellipsoid(pack_tool, Vector3(0.004, 0.0435, 0.0), Vector3(0.0700, 0.0110, 0.0345),
		Basis.from_euler(Vector3(0.0, 0.0, deg_to_rad(-4.0))), 0.30, 0.30, 20, 6)
	_add_superellipsoid(label_tool, Vector3(-0.006, -0.0070, 0.0368), Vector3(0.0330, 0.0170, 0.0042),
		Basis.IDENTITY, 0.42, 0.42, 16, 5)
	for line in [[0.0050, 0.0190, 0.0030, -0.0080], [-0.0050, 0.0120, 0.0030, -0.0110]]:
		_add_superellipsoid(print_tool, Vector3(float(line[3]), -0.0070 + float(line[0]), 0.0408),
			Vector3(float(line[1]), float(line[2]), 0.0016), Basis.IDENTITY, 0.5, 0.5, 12, 4)
	_finish_part(root, pack_tool, YEAST_PACK, 0.85).name = "YeastPack"
	_finish_part(root, band_tool, YEAST_BAND, 0.9).name = "YeastBand"
	_finish_part(root, label_tool, YEAST_PACK.lightened(0.05), 0.9).name = "YeastLabel"
	_finish_part(root, print_tool, YEAST_BAND.darkened(0.15), 0.9).name = "YeastPrint"


## Дары леса: горка лесных ягод на подстилке из трёх листьев, пара листьев
## сверху. Низ на y = -0.07 (коллайдер 0.21 x 0.14 x 0.18).
static func _berries(root: Node3D) -> void:
	var leaf_tool := SurfaceTool.new()
	leaf_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf_dark_tool := SurfaceTool.new()
	leaf_dark_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Подстилка: три больших листа веером, черешки сходятся в центре.
	for k in 3:
		var yaw := deg_to_rad(float(k) * 120.0 + 15.0)
		var dir := Vector3(sin(yaw), 0.0, cos(yaw))
		var basis := Basis.from_euler(Vector3(deg_to_rad(5.0), yaw, 0.0))
		_add_ellipsoid(leaf_dark_tool if k == 1 else leaf_tool, dir * 0.032 + Vector3(0.0, -0.0625, 0.0),
			Vector3(0.042, 0.0075, 0.058), 16, 6, basis)
	# Ягоды: нижнее кольцо, среднее, верхушка и пара сбоку.
	var berry_tool := SurfaceTool.new()
	berry_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var light_tool := SurfaceTool.new()
	light_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark_tool := SurfaceTool.new()
	dark_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var berries: Array = []
	for k in 8:
		var ang := TAU * float(k) / 8.0 + 0.2
		berries.append(Vector4(sin(ang) * 0.058, -0.038 + 0.003 * float(k % 2), cos(ang) * 0.058,
			0.028 + 0.003 * float(k % 3)))
	for k in 4:
		var ang := TAU * float(k) / 4.0 + 0.75
		berries.append(Vector4(sin(ang) * 0.030, -0.006 + 0.003 * float(k % 2), cos(ang) * 0.030, 0.029))
	berries.append(Vector4(0.0, 0.020, 0.0, 0.029))
	berries.append(Vector4(0.070, -0.042, 0.034, 0.024))
	berries.append(Vector4(-0.062, -0.042, 0.048, 0.024))
	for i in berries.size():
		var b: Vector4 = berries[i]
		var tool := berry_tool
		if i % 3 == 1:
			tool = light_tool
		elif i % 3 == 2:
			tool = dark_tool
		_add_ellipsoid(tool, Vector3(b.x, b.y, b.z), Vector3(b.w, b.w * 0.94, b.w), 12, 6)
	# Верхние листья: внутренний конец утоплен в верхнюю ягоду.
	_add_ellipsoid(leaf_tool, Vector3(0.016, 0.041, 0.010), Vector3(0.014, 0.0034, 0.026), 12, 5,
		Basis.from_euler(Vector3(deg_to_rad(24.0), deg_to_rad(65.0), deg_to_rad(0.0))))
	_add_ellipsoid(leaf_dark_tool, Vector3(-0.020, 0.040, 0.016), Vector3(0.012, 0.0030, 0.024), 12, 5,
		Basis.from_euler(Vector3(deg_to_rad(22.0), deg_to_rad(-50.0), deg_to_rad(0.0))))
	_finish_part(root, leaf_tool, BERRY_LEAF, 0.85).name = "BerryLeaves"
	_finish_part(root, leaf_dark_tool, BERRY_LEAF.darkened(0.15), 0.85).name = "BerryLeavesDark"
	_finish_part(root, berry_tool, BERRY_BODY, 0.35).name = "BerriesBody"
	_finish_part(root, light_tool, BERRY_BODY.lightened(0.08), 0.35).name = "BerriesLight"
	_finish_part(root, dark_tool, BERRY_BODY.darkened(0.08), 0.35).name = "BerriesDark"


## Дары леса: пучок душистых трав — семь стеблей с листьями и светлыми
## соцветиями, перевязанный бечёвкой у основания. Низ на y = -0.12; верх ~ +0.112.
static func _herbs(root: Node3D) -> void:
	var stem_tool := SurfaceTool.new()
	stem_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf_tool := SurfaceTool.new()
	leaf_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf_dark_tool := SurfaceTool.new()
	leaf_dark_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blossom_tool := SurfaceTool.new()
	blossom_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tie_tool := SurfaceTool.new()
	tie_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tie_y := -0.086
	for i in 7:
		var angle := TAU * float(i) / 7.0 + 0.25
		var dir2 := Vector3(sin(angle), 0.0, cos(angle))
		var tangent := Vector3(-dir2.z, 0.0, dir2.x)
		var knot := Vector3(dir2.x * 0.016, tie_y, dir2.z * 0.012)
		var top_y := 0.052 + 0.034 * float((i * 3) % 4) / 3.0
		var top_xz := 0.020 + 0.022 * float((i * 2) % 3) / 2.0
		var top := Vector3(dir2.x * top_xz, top_y, dir2.z * top_xz * 0.72)
		var base := Vector3(dir2.x * 0.010, -0.1140, dir2.z * 0.008)
		var p1 := knot.lerp(top, 0.33) + dir2 * 0.016
		var p2 := knot.lerp(top, 0.67) + dir2 * 0.016
		_tube_tris(stem_tool, [base, knot, p1, p2, top], 0.0052, 6)
		var curve := [knot, p1, p2, top]
		# Листья вдоль стебля: вытянутые, отогнутые наружу-вверх, в шахматном порядке.
		for k in 4:
			var on := _curve_at(curve, 0.26 + 0.22 * float(k))
			var flip := 1.0 if k % 2 == 0 else -1.0
			var dir := (dir2 * 0.80 + Vector3.UP * (0.45 + 0.05 * float(k)) + tangent * 0.34 * flip).normalized()
			var length := 0.030 + 0.006 * float((k + i) % 3) / 2.0
			var width := 0.0095 + 0.0022 * float((k + i) % 2)
			var basis := Basis(Quaternion(Vector3.UP, dir))
			_add_ellipsoid(leaf_dark_tool if (k + i) % 2 == 0 else leaf_tool,
				on + dir * (length * 0.58), Vector3(width, length, 0.0052), 8, 4, basis)
		if i % 2 == 0 or i == 5:
			for blob in [[0.0, 0.0080, 0.0125], [0.014, 0.0170, 0.0110], [-0.011, 0.0150, 0.0102]]:
				_add_ellipsoid(blossom_tool, top + tangent * float(blob[0]) + Vector3.UP * float(blob[1]),
					Vector3(float(blob[2]), float(blob[2]) * 0.85, float(blob[2])), 10, 5)
	# Перевязь: два витка бечёвки, узел и два коротких хвостика вдоль стеблей.
	_lathe_tris(tie_tool, _ring_profile(0.0185, 0.0055, tie_y - 0.0045, 8), 18, 0.0,
		Basis.IDENTITY, Vector3.ZERO, true)
	_lathe_tris(tie_tool, _ring_profile(0.0185, 0.0050, tie_y + 0.0045, 8), 18, 0.0,
		Basis.IDENTITY, Vector3.ZERO, true)
	_add_ellipsoid(tie_tool, Vector3(0.002, tie_y, 0.0245), Vector3(0.0090, 0.0100, 0.0075), 10, 5)
	for dir: float in [-1.0, 1.0]:
		_tube_tris(tie_tool, [
			Vector3(0.002 + dir * 0.003, tie_y - 0.006, 0.0250),
			Vector3(dir * 0.007, tie_y - 0.017, 0.0240),
			Vector3(dir * 0.011, tie_y - 0.030, 0.0180),
		], 0.0030, 6)
	_finish_part(root, stem_tool, HERB_STEM, 0.9).name = "HerbStems"
	_finish_part(root, leaf_tool, HERB_LEAF, 0.82).name = "HerbLeaves"
	_finish_part(root, leaf_dark_tool, HERB_LEAF.darkened(0.12), 0.82).name = "HerbLeavesDark"
	_finish_part(root, blossom_tool, Color(0.86, 0.82, 0.64), 0.85).name = "HerbBlossoms"
	_finish_part(root, tie_tool, HERB_TIE, 0.9).name = "HerbTwine"


## Канистра (бензин от Степана; та же модель в руках через HeldItemModels):
## железный корпус-подушка с мягкими фасками, штампованный крест на обеих
## щеках, горловина с ребристой пробкой, ручка-труба дугой. Вписана в коллайдер
## 0.24 x 0.18 x 0.20 (низ на y = -0.09, верх пробки/ручки на y = +0.09).
static func _canister(root: Node3D) -> void:
	var paint := Color(0.34, 0.40, 0.32)
	var paint_light := Color(0.43, 0.49, 0.40)
	var steel := Color(0.55, 0.57, 0.58)
	var body_tool := SurfaceTool.new()
	body_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stamp_tool := SurfaceTool.new()
	stamp_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel_tool := SurfaceTool.new()
	steel_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Корпус: скруглённый параллелепипед с мягкими фасками.
	_add_superellipsoid(body_tool, Vector3(0.0, -0.0200, 0.0), Vector3(0.1120, 0.0700, 0.0520),
		Basis.IDENTITY, 0.22, 0.22, 28, 12)
	# Х-штамп на обеих щеках: две диагональные выпуклые полосы крест-накрест.
	for side: float in [-1.0, 1.0]:
		for tilt: float in [-38.0, 38.0]:
			_add_superellipsoid(stamp_tool, Vector3(0.0, -0.0200, side * 0.0502),
				Vector3(0.0500, 0.0110, 0.0042),
				Basis(Vector3.BACK, deg_to_rad(tilt)), 0.40, 0.40, 18, 6)
	# Горловина с фланцем.
	_lathe_tris(steel_tool, [Vector2(0.0000, 0.0), Vector2(0.0350, 0.0), Vector2(0.0350, 0.0070),
		Vector2(0.0270, 0.0110), Vector2(0.0255, 0.0140), Vector2(0.0255, 0.0260),
		Vector2(0.0000, 0.0260)], 22, 0.0, Basis.IDENTITY, Vector3(0.062, 0.046, 0.0))
	# Пробка с ребристым боком (волнистый точёный профиль).
	_add_fluted_lathe(steel_tool, [Vector2(0.0000, 0.0), Vector2(0.0225, 0.0),
		Vector2(0.0285, 0.0035), Vector2(0.0285, 0.0165), Vector2(0.0260, 0.0205),
		Vector2(0.0000, 0.0215)], 48, 0.0, 12, 0.07,
		[0.0, 0.0, 0.7, 1.0, 0.5, 0.0], Basis.IDENTITY, Vector3(0.062, 0.068, 0.0))
	# Ручка-труба: дуга от левого плеча к горловине, концы утоплены в корпус.
	_tube_tris(steel_tool, [
		Vector3(-0.088, 0.040, 0.0), Vector3(-0.089, 0.056, 0.0),
		Vector3(-0.085, 0.070, 0.0), Vector3(-0.074, 0.079, 0.0),
		Vector3(-0.058, 0.0822, 0.0), Vector3(-0.030, 0.0828, 0.0),
		Vector3(0.000, 0.0828, 0.0), Vector3(0.018, 0.0812, 0.0),
		Vector3(0.030, 0.074, 0.0), Vector3(0.036, 0.060, 0.0),
		Vector3(0.038, 0.040, 0.0),
	], 0.0075, 10)
	_finish_part(root, body_tool, paint, 0.45, 0.5).name = "CanisterBody"
	_finish_part(root, stamp_tool, paint_light, 0.42, 0.5).name = "CanisterStamp"
	_finish_part(root, steel_tool, steel, 0.35, 0.65).name = "CanisterSteel"


## Сорт из id кеги/ящика: «keg_classic» / «crate_berry» -> «classic» / «berry».
static func _sort_of(p_item_id: String) -> String:
	return p_item_id.trim_prefix("keg_").trim_prefix("crate_")


## Краска сорта для кег/ящиков/пробок; у пустой кеги краски нет (альфа 0).
static func _sort_paint(p_item_id: String) -> Color:
	if p_item_id == "empty_keg":
		return Color(0, 0, 0, 0)
	return SORT_PAINT.get(_sort_of(p_item_id), SORT_PAINT["classic"])


## Кувшин молока: глиняная крынка с округлым пузом, ручкой-дугой на боку,
## горло накрыто льняной салфеткой с бечёвкой. Низ на y = -0.14, верх +0.133.
static func _milk_jug(root: Node3D) -> void:
	var jug_tool := SurfaceTool.new()
	jug_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(jug_tool, [
		Vector2(0.0, -0.1400), Vector2(0.0500, -0.1400), Vector2(0.0700, -0.1280),
		Vector2(0.0820, -0.1000), Vector2(0.0860, -0.0500), Vector2(0.0800, 0.0000),
		Vector2(0.0640, 0.0400), Vector2(0.0450, 0.0700), Vector2(0.0400, 0.0900),
		Vector2(0.0480, 0.0980), Vector2(0.0480, 0.1080), Vector2(0.0400, 0.1130)],
		18, 0.0)
	_tube_tris(jug_tool, [
		Vector3(0.066, 0.046, 0.0), Vector3(0.104, 0.046, 0.0),
		Vector3(0.114, 0.074, 0.0), Vector3(0.094, 0.098, 0.0),
		Vector3(0.050, 0.100, 0.0),
	], 0.010, 8)
	_finish_part(root, jug_tool, JUG_CLAY, 0.82).name = "MilkJug"
	var cap_tool := SurfaceTool.new()
	cap_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(cap_tool, [Vector2(0.0540, 0.1010), Vector2(0.0550, 0.1120),
		Vector2(0.0420, 0.1260), Vector2(0.0200, 0.1310), Vector2(0.0, 0.1330)], 16, 0.0)
	_finish_part(root, cap_tool, MILK_CREAM, 0.95).name = "MilkCloth"
	var tie_tool := SurfaceTool.new()
	tie_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(tie_tool, _ring_profile(0.0535, 0.0045, 0.1060, 6), 16, 0.0,
		Basis.IDENTITY, Vector3.ZERO, true)
	_finish_part(root, tie_tool, Color(0.62, 0.48, 0.28), 0.95).name = "MilkTie"


## Горшочек мёда: обливной глиняный горшок с мёдом по венчик и деревянной
## ложкой-мешалкой, воткнутой в мёд. Низ на y = -0.16, верх ложки +0.155.
static func _honey_pot(root: Node3D) -> void:
	var pot_tool := SurfaceTool.new()
	pot_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(pot_tool, [
		Vector2(0.0, -0.1600), Vector2(0.0560, -0.1600), Vector2(0.0840, -0.1460),
		Vector2(0.0980, -0.1100), Vector2(0.0980, -0.0700), Vector2(0.0860, -0.0300),
		Vector2(0.0720, 0.0000), Vector2(0.0760, 0.0080), Vector2(0.0740, 0.0160),
		Vector2(0.0660, 0.0100), Vector2(0.0620, -0.0100)], 18, 0.0)
	_finish_part(root, pot_tool, POT_GLAZE, 0.5).name = "HoneyPot"
	var honey_tool := SurfaceTool.new()
	honey_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(honey_tool, [Vector2(0.0670, -0.0040), Vector2(0.0400, 0.0040),
		Vector2(0.0180, 0.0060), Vector2(0.0, 0.0065)], 16, 0.0)
	_finish_part(root, honey_tool, HONEY_AMBER, 0.14, 0.1).name = "HoneyFill"
	var wood_tool := SurfaceTool.new()
	wood_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube_tris(wood_tool, [Vector3(0.000, 0.000, 0.0), Vector3(0.024, 0.052, 0.0),
		Vector3(0.050, 0.104, 0.0)], 0.0085, 8)
	_lathe_tris(wood_tool, [Vector2(0.0, -0.028), Vector2(0.010, -0.022),
		Vector2(0.018, -0.014), Vector2(0.012, -0.006), Vector2(0.018, 0.002),
		Vector2(0.012, 0.010), Vector2(0.018, 0.018), Vector2(0.010, 0.024),
		Vector2(0.0, 0.028)], 12, 0.0, Basis(Vector3.BACK, -0.45), Vector3(0.060, 0.121, 0.0))
	_finish_part(root, wood_tool, Color(0.74, 0.60, 0.38), 0.8).name = "HoneyDipper"


## Круг сыра: головка с румяной коркой и светлой серединой, рядом приставлен
## отрезанный ломоть. Низ на y = -0.08, верх ломтя +0.072 (коллайдер 0.30x0.16x0.24).
static func _cheese_wheel(root: Node3D) -> void:
	var rind_tool := SurfaceTool.new()
	rind_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(rind_tool, [
		Vector2(0.0, -0.0800), Vector2(0.1050, -0.0800), Vector2(0.1080, -0.0730),
		Vector2(0.1080, -0.0180), Vector2(0.1040, -0.0110), Vector2(0.0, -0.0110)],
		22, 0.0, Basis.IDENTITY, Vector3(-0.030, 0.0, -0.020))
	_finish_part(root, rind_tool, CHEESE_RIND, 0.8).name = "CheeseRind"
	var paste_tool := SurfaceTool.new()
	paste_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(paste_tool, [Vector2(0.0940, -0.0130), Vector2(0.0900, -0.0090),
		Vector2(0.0, -0.0080)], 20, 0.0, Basis.IDENTITY, Vector3(-0.030, 0.0, -0.020))
	# Ломоть-клин, приставленный к головке сбоку.
	_add_superellipsoid(paste_tool, Vector3(0.100, -0.004, 0.028), Vector3(0.034, 0.070, 0.050),
		Basis.from_euler(Vector3(0.0, deg_to_rad(24.0), deg_to_rad(-14.0))), 0.5, 0.5, 16, 8)
	_finish_part(root, paste_tool, CHEESE_PASTE, 0.72).name = "CheesePaste"


## Корень имбиря: узловатые отростки-дольки с бледным срезом на кончике.
## Низ на y = -0.06, верх +0.004 (коллайдер 0.22x0.12x0.16).
static func _ginger_root(root: Node3D) -> void:
	var skin := SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lobes := [
		[Vector3(0.0, -0.030, 0.0), Vector3(0.072, 0.030, 0.040), 14.0],
		[Vector3(0.054, -0.032, 0.026), Vector3(0.044, 0.027, 0.030), -32.0],
		[Vector3(-0.052, -0.030, -0.022), Vector3(0.046, 0.028, 0.032), 38.0],
		[Vector3(0.012, -0.034, -0.040), Vector3(0.034, 0.025, 0.028), -12.0],
		[Vector3(-0.030, -0.026, 0.034), Vector3(0.030, 0.024, 0.024), 20.0]]
	for lobe in lobes:
		_add_superellipsoid(skin, lobe[0], lobe[1],
			Basis(Vector3.UP, deg_to_rad(float(lobe[2]))), 0.72, 0.72, 14, 7)
	_finish_part(root, skin, GINGER_SKIN, 0.85).name = "GingerRoot"
	var cut := SurfaceTool.new()
	cut.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_superellipsoid(cut, Vector3(-0.097, -0.028, -0.040), Vector3(0.011, 0.020, 0.024),
		Basis.IDENTITY, 0.75, 0.75, 12, 5)
	_finish_part(root, cut, GINGER_CUT, 0.8).name = "GingerCut"


## Кега (пустая или с квасом сорта): дубовая бочка лёжа вдоль X с двумя
## железными обручами, шпунтом-пробкой и краской сорта по центру.
## Габарит 0.36 x 0.31 x 0.31 — в коллайдере 0.38 x 0.32 x 0.32.
static func _keg(root: Node3D, p_item_id: String) -> void:
	var axis := Basis(Vector3.BACK, PI * 0.5)
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(wood, [Vector2(0.0, -0.1800), Vector2(0.0980, -0.1800),
		Vector2(0.1260, -0.1500), Vector2(0.1480, 0.0000), Vector2(0.1260, 0.1500),
		Vector2(0.0980, 0.1800), Vector2(0.0, 0.1800)], 18, 0.0, axis)
	if p_item_id != "empty_keg":
		_lathe_tris(wood, [Vector2(0.0, 0.1400), Vector2(0.0200, 0.1400),
			Vector2(0.0220, 0.1660), Vector2(0.0180, 0.1720), Vector2(0.0, 0.1730)], 10, 0.0)
	_finish_part(root, wood, KEG_WOOD, 0.85).name = "KegWood"
	var iron := SurfaceTool.new()
	iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	for hx: float in [-0.126, 0.126]:
		_lathe_tris(iron, [Vector2(0.1280, -0.0240), Vector2(0.1560, -0.0240),
			Vector2(0.1560, 0.0240), Vector2(0.1280, 0.0240)], 18, 0.0, axis,
			Vector3(hx, 0.0, 0.0), true)
	_finish_part(root, iron, KEG_IRON, 0.5, 0.55).name = "KegHoops"
	var paint := _sort_paint(p_item_id)
	if paint.a > 0.0:
		var band := SurfaceTool.new()
		band.begin(Mesh.PRIMITIVE_TRIANGLES)
		_lathe_tris(band, [Vector2(0.1370, -0.0520), Vector2(0.1540, -0.0520),
			Vector2(0.1540, 0.0520), Vector2(0.1370, 0.0520)], 18, 0.0, axis,
			Vector3.ZERO, true)
		_finish_part(root, band, paint, 0.7).name = "KegPaint"


## Ящик с шестью бутылками кваса одного сорта: дощатый короб с угловыми
## стойками, краской сорта на передней стенке и цветными пробками.
## Низ на y = -0.09, верх пробок +0.109 — в коллайдере 0.40 x 0.22 x 0.29.
static func _crate(root: Node3D, p_item_id: String) -> void:
	var paint := _sort_paint(p_item_id)
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var batten := SurfaceTool.new()
	batten.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_brick(wood, Vector3(0.0, -0.076, 0.0), Vector3(0.370, 0.028, 0.270))
	for side: float in [-1.0, 1.0]:
		_add_brick(batten, Vector3(0.0, -0.030, side * 0.130), Vector3(0.370, 0.056, 0.018))
		_add_brick(batten, Vector3(0.0, 0.040, side * 0.130), Vector3(0.370, 0.048, 0.018))
		_add_brick(batten, Vector3(side * 0.176, -0.030, 0.0), Vector3(0.018, 0.056, 0.252))
		_add_brick(batten, Vector3(side * 0.176, 0.040, 0.0), Vector3(0.018, 0.048, 0.252))
		for zs: float in [-1.0, 1.0]:
			_add_brick(batten, Vector3(side * 0.176, -0.012, zs * 0.128),
				Vector3(0.032, 0.156, 0.032))
	_finish_part(root, wood, CRATE_WOOD, 0.9).name = "CrateBoard"
	_finish_part(root, batten, CRATE_BATTEN, 0.9).name = "CrateBattens"
	var glass := SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var caps := SurfaceTool.new()
	caps.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ix in 3:
		for iz in 2:
			var bx := -0.104 + 0.104 * float(ix)
			var bz := -0.062 + 0.124 * float(iz)
			_lathe_tris(glass, [Vector2(0.0, -0.062), Vector2(0.026, -0.062),
				Vector2(0.030, -0.052), Vector2(0.030, 0.028), Vector2(0.020, 0.048),
				Vector2(0.012, 0.056), Vector2(0.012, 0.086), Vector2(0.0, 0.086)],
				10, 0.0, Basis.IDENTITY, Vector3(bx, 0.0, bz))
			_lathe_tris(caps, [Vector2(0.0, 0.086), Vector2(0.014, 0.086),
				Vector2(0.014, 0.104), Vector2(0.010, 0.108), Vector2(0.0, 0.109)],
				8, 0.0, Basis.IDENTITY, Vector3(bx, 0.0, bz))
	_finish_part(root, glass, BOTTLE_CRATE_GLASS, 0.25, 0.05).name = "CrateBottles"
	_finish_part(root, caps, paint, 0.55).name = "CrateCaps"
	var label := SurfaceTool.new()
	label.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_brick(label, Vector3(0.0, 0.010, 0.1405), Vector3(0.180, 0.038, 0.008))
	_finish_part(root, label, paint, 0.7).name = "CratePaint"


## Страница 3/3 из тетради: лист бумаги с рукописными строками и красной
## сургучной печатью, слегка наклонён к зрителю. Габарит 0.20 x 0.274 x 0.09.
static func _page(root: Node3D) -> void:
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(-15.0))
	var paper := SurfaceTool.new()
	paper.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_superellipsoid(paper, Vector3.ZERO, Vector3(0.100, 0.140, 0.0040),
		tilt, 0.10, 0.10, 16, 8)
	_finish_part(root, paper, PAPER_SHEET, 0.92).name = "PagePaper"
	var ink := SurfaceTool.new()
	ink.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var y := 0.076 - 0.034 * float(i)
		if i < 4:
			_add_brick(ink, Vector3(-0.004, y, 0.0048), Vector3(0.140, 0.0075, 0.0030), tilt)
		else:
			_add_brick(ink, Vector3(0.022, y, 0.0048), Vector3(0.090, 0.0075, 0.0030), tilt)
	_finish_part(root, ink, INK_DARK, 0.9).name = "PageInk"
	var seal := SurfaceTool.new()
	seal.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_superellipsoid(seal, Vector3(0.060, -0.086, 0.0060), Vector3(0.024, 0.024, 0.0045),
		tilt, 0.85, 0.85, 12, 5)
	_finish_part(root, seal, WAX_RED, 0.4).name = "PageSeal"


## Гранёный брусок в SurfaceTool (без сглаживания): полки ящиков, строки
## рукописи. Нормали — по граням, обход разворачивает _tri.
static func _add_brick(tool: SurfaceTool, center: Vector3, size: Vector3,
		basis: Basis = Basis.IDENTITY) -> void:
	var h := size * 0.5
	for axis in 3:
		var ua := (axis + 1) % 3
		var va := (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = side
			var p := Vector3.ZERO
			p[axis] = h[axis] * side
			var u := Vector3.ZERO
			u[ua] = h[ua]
			var v := Vector3.ZERO
			v[va] = h[va]
			var wn := (basis * n).normalized()
			var a := center + basis * (p - u - v)
			var b := center + basis * (p + u - v)
			var c := center + basis * (p + u + v)
			var d := center + basis * (p - u + v)
			_tri(tool, a, b, c, wn, wn, wn)
			_tri(tool, a, c, d, wn, wn, wn)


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


## Сегменты окружностей: на High/Ultra вдвое больше (GraphicsSettings.seg).
## Автолоад ищем по имени, как в _autoload: phys_prop компилируется до автолоадов.
static func _segments(base: int) -> int:
	var graphics := _autoload("GraphicsSettings")
	if graphics == null:
		return base
	return int(graphics.call("seg", base))


## Деталь вращения по профилю (радиус, высота): нормали плавные и по кругу, и
## вдоль профиля — фаски, валики и торы читаются округлыми. Радиус 0 замыкает
## полюс без вырожденных треугольников; closed замыкает профиль в кольцо (тор);
## basis/origin ставят деталь (ось Y -> произвольная, например ось петли).
static func _lathe_tris(tool: SurfaceTool, profile: Array, segments: int, phase: float,
		basis: Basis = Basis.IDENTITY, origin: Vector3 = Vector3.ZERO,
		closed: bool = false) -> void:
	var count := profile.size()
	var normal_basis := basis.inverse().transposed()
	var slopes: Array[Vector2] = []
	for i in count:
		var prev: Vector2 = profile[(i - 1 + count) % count] if closed else profile[maxi(i - 1, 0)]
		var next: Vector2 = profile[(i + 1) % count] if closed else profile[mini(i + 1, count - 1)]
		var tangent := (next - prev).normalized()
		slopes.append(Vector2(tangent.y, -tangent.x))
	var edges := count if closed else count - 1
	for i in edges:
		var j := (i + 1) % count
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[j]
		for s in segments:
			var a0 := phase + TAU * float(s) / float(segments)
			var a1 := phase + TAU * float(s + 1) / float(segments)
			var d0 := Vector3(sin(a0), 0.0, cos(a0))
			var d1 := Vector3(sin(a1), 0.0, cos(a1))
			var v0 := origin + basis * (d0 * p.x + Vector3.UP * p.y)
			var v1 := origin + basis * (d1 * p.x + Vector3.UP * p.y)
			var v2 := origin + basis * (d1 * q.x + Vector3.UP * q.y)
			var v3 := origin + basis * (d0 * q.x + Vector3.UP * q.y)
			var n0 := (normal_basis * (d0 * slopes[i].x + Vector3.UP * slopes[i].y)).normalized()
			var n1 := (normal_basis * (d1 * slopes[i].x + Vector3.UP * slopes[i].y)).normalized()
			var n2 := (normal_basis * (d1 * slopes[j].x + Vector3.UP * slopes[j].y)).normalized()
			var n3 := (normal_basis * (d0 * slopes[j].x + Vector3.UP * slopes[j].y)).normalized()
			if p.x > 0.00001:
				_tri(tool, v0, v1, v2, n0, n1, n2)
			if q.x > 0.00001:
				_tri(tool, v0, v2, v3, n0, n2, n3)


## Круглый профиль кольца (тор, петля-ушко) радиуса major с трубой tube вокруг
## центра center_y — замкнутый контур для _lathe_tris(closed = true).
static func _ring_profile(major: float, tube: float, center_y: float, points: int) -> Array:
	var profile: Array = []
	for i in points:
		var angle := TAU * float(i) / float(points)
		profile.append(Vector2(major + tube * cos(angle), center_y + tube * sin(angle)))
	return profile


## Труба постоянной толщины по точкам дуги в плоскости XY (дужка ведра):
## кольца смотрят вдоль касательной, нормали — радиальные (гладкая проволока).
static func _tube_tris(tool: SurfaceTool, points: Array, radius: float, segments: int) -> void:
	var rings: Array = []
	var tangents: Array[Vector3] = []
	for i in points.size():
		var prev: Vector3 = points[maxi(i - 1, 0)]
		var next: Vector3 = points[mini(i + 1, points.size() - 1)]
		var tangent := (next - prev).normalized()
		tangents.append(tangent)
		var basis := Basis(Quaternion(Vector3.UP, tangent))
		var ring: Array[Vector3] = []
		for s in segments:
			var angle := TAU * float(s) / float(segments)
			ring.append(basis * Vector3(sin(angle), 0.0, cos(angle)))
		rings.append(ring)
	for i in points.size() - 1:
		var p: Vector3 = points[i]
		var q: Vector3 = points[i + 1]
		for s in segments:
			var t := (s + 1) % segments
			var n0: Vector3 = rings[i][s]
			var n1: Vector3 = rings[i][t]
			var n2: Vector3 = rings[i + 1][t]
			var n3: Vector3 = rings[i + 1][s]
			_tri(tool, p + n0 * radius, p + n1 * radius, q + n2 * radius, n0, n1, n2)
			_tri(tool, p + n0 * radius, q + n2 * radius, q + n3 * radius, n0, n2, n3)
	# Торцы закрыты: конец трубы не светит открытым срезом, если чуть выглянет.
	for end: int in [0, points.size() - 1]:
		var center: Vector3 = points[end]
		var cap_normal: Vector3 = tangents[end] * (-1.0 if end == 0 else 1.0)
		var cap: Array = rings[end]
		for s in segments:
			var a: Vector3 = cap[s]
			var b: Vector3 = cap[(s + 1) % segments]
			_tri(tool, center, center + a * radius, center + b * radius,
				cap_normal, cap_normal, cap_normal)


## Вращение профиля с плавной «волнистостью» (клёпки, кора, зубья, рёбра
## пробки): радиус точки профиля i умножается на
## m = 1 - depth*weight[i]*(1 - cos(staves*(a - phase)))/2. Нормали — по частным
## производным, поэтому волна читается округлой; weight гасит её там, где нужно
## стыковаться с гладкими деталями.
static func _add_fluted_lathe(tool: SurfaceTool, profile: Array, segments: int, phase: float,
		staves: int, depth: float, weights: Array, basis: Basis = Basis.IDENTITY,
		origin: Vector3 = Vector3.ZERO, closed: bool = false) -> void:
	var count := profile.size()
	var normal_basis := basis.inverse().transposed()
	var tangents: Array[Vector2] = []
	var slopes: Array[Vector2] = []
	for i in count:
		var prev: Vector2 = profile[(i - 1 + count) % count] if closed else profile[maxi(i - 1, 0)]
		var next: Vector2 = profile[(i + 1) % count] if closed else profile[mini(i + 1, count - 1)]
		var tangent := (next - prev).normalized()
		tangents.append(next - prev)
		slopes.append(Vector2(tangent.y, -tangent.x))
	var edges := count if closed else count - 1
	for i in edges:
		var j := (i + 1) % count
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[j]
		var wp: float = float(weights[i]) if i < weights.size() else 1.0
		var wq: float = float(weights[j]) if j < weights.size() else 1.0
		for s in segments:
			var a0 := phase + TAU * float(s) / float(segments)
			var a1 := phase + TAU * float(s + 1) / float(segments)
			var c0 := _fluted_corner(p, tangents[i], slopes[i], wp, a0, phase, staves, depth, basis, origin, normal_basis)
			var c1 := _fluted_corner(p, tangents[i], slopes[i], wp, a1, phase, staves, depth, basis, origin, normal_basis)
			var c2 := _fluted_corner(q, tangents[j], slopes[j], wq, a1, phase, staves, depth, basis, origin, normal_basis)
			var c3 := _fluted_corner(q, tangents[j], slopes[j], wq, a0, phase, staves, depth, basis, origin, normal_basis)
			if p.x > 0.00001:
				_tri(tool, c0[0], c1[0], c2[0], c0[1], c1[1], c2[1])
			if q.x > 0.00001:
				_tri(tool, c0[0], c2[0], c3[0], c0[1], c2[1], c3[1])


## Уголок волнистой детали вращения: [позиция, нормаль] в мировых координатах.
static func _fluted_corner(p: Vector2, tangent: Vector2, slope: Vector2, w: float,
		a: float, phase: float, staves: int, depth: float, basis: Basis, origin: Vector3,
		normal_basis: Basis) -> Array:
	var d := Vector3(sin(a), 0.0, cos(a))
	var e := Vector3(cos(a), 0.0, -sin(a))
	if p.x <= 0.00001 or w <= 0.00001:
		return [origin + basis * (d * p.x + Vector3.UP * p.y),
			(normal_basis * (d * slope.x + Vector3.UP * slope.y)).normalized()]
	var wave := float(staves) * (a - phase)
	var m := 1.0 - depth * w * 0.5 * (1.0 - cos(wave))
	var dm := -depth * w * 0.5 * float(staves) * sin(wave)
	var local := d * (p.x * m * tangent.y) - e * (p.x * dm * tangent.y) \
		- Vector3.UP * (p.x * p.x * m * m * tangent.x)
	return [origin + basis * (d * (p.x * m) + Vector3.UP * p.y),
		(normal_basis * local).normalized()]


## Гладкий эллипсоид в SurfaceTool: полюса сходятся в точку, вырожденные
## треугольники отбрасывает _tri. basis — только поворот.
static func _add_ellipsoid(tool: SurfaceTool, center: Vector3, radii: Vector3,
		segments: int = 12, rings: int = 6, basis: Basis = Basis.IDENTITY) -> void:
	var rows: Array = []
	for r in rings + 1:
		var phi := -PI * 0.5 + PI * float(r) / float(rings)
		var row: Array = []
		for s in segments:
			var theta := TAU * float(s) / float(segments)
			var unit := Vector3(cos(phi) * sin(theta), sin(phi), cos(phi) * cos(theta))
			var pos := center + basis * Vector3(unit.x * radii.x, unit.y * radii.y, unit.z * radii.z)
			var nrm := (basis * Vector3(unit.x / radii.x, unit.y / radii.y,
				unit.z / radii.z)).normalized()
			row.append([pos, nrm])
		rows.append(row)
	for r in rings:
		for s in segments:
			var t := (s + 1) % segments
			var a: Array = rows[r][s]
			var b: Array = rows[r][t]
			var c: Array = rows[r + 1][t]
			var d: Array = rows[r + 1][s]
			_tri(tool, a[0], b[0], c[0], a[1], b[1], c[1])
			_tri(tool, a[0], c[0], d[0], a[1], c[1], d[1])


## Скруглённый параллелепипед (суперэллипсоид): e1/e2 ~ 0.2-0.35 — плоские грани,
## мягкие фаски и скруглённые углы; нормали аналитические, гладкие по форме.
static func _add_superellipsoid(tool: SurfaceTool, center: Vector3, radii: Vector3,
		basis: Basis = Basis.IDENTITY, e1: float = 0.24, e2: float = 0.24,
		segments: int = 24, rings: int = 10) -> void:
	var rows: Array = []
	for r in rings + 1:
		var v := -PI * 0.5 + PI * float(r) / float(rings)
		var row: Array = []
		for s in segments:
			var u := -PI + TAU * float(s) / float(segments)
			row.append([center + basis * _super_point(u, v, radii, e1, e2),
				(basis * _super_normal(u, v, radii, e1, e2)).normalized()])
		rows.append(row)
	for r in rings:
		for s in segments:
			var t := (s + 1) % segments
			var a: Array = rows[r][s]
			var b: Array = rows[r][t]
			var c: Array = rows[r + 1][t]
			var d: Array = rows[r + 1][s]
			_tri(tool, a[0], b[0], c[0], a[1], b[1], c[1])
			_tri(tool, a[0], c[0], d[0], a[1], c[1], d[1])


static func _super_point(u: float, v: float, radii: Vector3, e1: float, e2: float) -> Vector3:
	var cv := signf(cos(v)) * pow(absf(cos(v)), e1)
	var sv := signf(sin(v)) * pow(absf(sin(v)), e1)
	var cu := signf(cos(u)) * pow(absf(cos(u)), e2)
	var su := signf(sin(u)) * pow(absf(sin(u)), e2)
	return Vector3(radii.x * cv * cu, radii.y * sv, radii.z * cv * su)


static func _super_normal(u: float, v: float, radii: Vector3, e1: float, e2: float) -> Vector3:
	var cv := signf(cos(v)) * pow(absf(cos(v)), 2.0 - e1)
	var sv := signf(sin(v)) * pow(absf(sin(v)), 2.0 - e1)
	var cu := signf(cos(u)) * pow(absf(cos(u)), 2.0 - e2)
	var su := signf(sin(u)) * pow(absf(sin(u)), 2.0 - e2)
	return Vector3(cv * cu / radii.x, sv / radii.y, cv * su / radii.z)


## Точка на ломаной из 3D-точек по параметру t (0..1) — для листьев на стебле.
static func _curve_at(points: Array, t: float) -> Vector3:
	var scaled := clampf(t, 0.0, 1.0) * float(points.size() - 1)
	var i := mini(int(scaled), points.size() - 2)
	return (points[i] as Vector3).lerp(points[i + 1], scaled - float(i))


## Замкнутый виток кручёной верёвки: кольцо точек по окружности радиуса major
## с наклоном tilt_deg; `rounds` — целое число оборотов прядей, поэтому шов
## витка не виден.
static func _rope_ring(tool: SurfaceTool, center: Vector3, major: float, tube: float,
		tilt_deg: Vector3, rounds: int, path_segments: int, cross_segments: int) -> void:
	var tilt := Basis.from_euler(Vector3(deg_to_rad(tilt_deg.x), deg_to_rad(tilt_deg.y),
		deg_to_rad(tilt_deg.z)))
	var points: Array = []
	for i in path_segments:
		var phi := TAU * float(i) / float(path_segments)
		points.append(center + tilt * Vector3(major * cos(phi), 0.0, major * sin(phi)))
	_rope_tube(tool, points, tube, cross_segments, true, rounds)


## Верёвочная труба по точкам (витки и хвост мотка): гладкое сечение, нормали
## чуть повёрнуты по спирали — намёк на кручёные пряди без бугров. На замкнутом
## витке фаза делает целое число оборотов, поэтому шов не виден.
static func _rope_tube(tool: SurfaceTool, points: Array, radius: float, segments: int,
		closed_loop: bool = false, rounds: int = 0, twist: float = 24.0) -> void:
	var count := points.size()
	var lengths: Array[float] = [0.0]
	for i in range(1, count):
		lengths.append(lengths[i - 1] + (points[i] as Vector3).distance_to(points[i - 1]))
	var total := lengths[count - 1]
	if closed_loop:
		total += (points[0] as Vector3).distance_to(points[count - 1])
	var rows: Array = []
	for i in count:
		var prev: Vector3 = points[(i - 1 + count) % count] if closed_loop else points[maxi(i - 1, 0)]
		var next: Vector3 = points[(i + 1) % count] if closed_loop else points[mini(i + 1, count - 1)]
		var basis := Basis(Quaternion(Vector3.UP, (next - prev).normalized()))
		var phase := TAU * float(rounds) * lengths[i] / total if closed_loop else twist * lengths[i]
		var row: Array = []
		for s in segments:
			var a := TAU * float(s) / float(segments)
			var wave := 3.0 * (a + phase)
			# Силуэт — гладкая труба; «пряди» видны только лёгким наклоном нормалей
			# по спирали, без волнистых бугров на силуэте.
			var drad := -radius * 0.10 * sin(wave)
			var e := Vector3(sin(a), 0.0, cos(a))
			var et := Vector3(cos(a), 0.0, -sin(a))
			row.append([(points[i] as Vector3) + basis * (e * radius),
				(basis * (e * radius - et * drad)).normalized()])
		rows.append(row)
	var bands := count if closed_loop else count - 1
	for i in bands:
		var j := (i + 1) % count
		for s in segments:
			var t := (s + 1) % segments
			var a: Array = rows[i][s]
			var b: Array = rows[i][t]
			var c: Array = rows[j][t]
			var d: Array = rows[j][s]
			_tri(tool, a[0], b[0], c[0], a[1], b[1], c[1])
			_tri(tool, a[0], c[0], d[0], a[1], c[1], d[1])
	if not closed_loop:
		for end: int in [0, count - 1]:
			var center: Vector3 = points[end]
			var other: Vector3 = points[1] if end == 0 else points[count - 2]
			var cap_normal := (center - other).normalized()
			var row: Array = rows[end]
			for s in segments:
				var a: Array = row[s]
				var b: Array = row[(s + 1) % segments]
				_tri(tool, center, a[0], b[0], cap_normal, cap_normal, cap_normal)


## Треугольник с лицевой гранью по нормали (Godot: лицевая грань — CW),
## как KvassModels.Builder.tri; вырожденные отбрасываются.
static func _tri(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var face := (b - a).cross(c - a)
	if face.length_squared() < 1e-12:
		return
	var flip := face.dot(na + nb + nc) > 0.0
	var order: Array = [a, c, b, na, nc, nb] if flip else [a, b, c, na, nb, nc]
	for corner in 3:
		tool.set_normal((order[corner + 3] as Vector3).normalized())
		tool.add_vertex(order[corner])


## Готовая деталь вращения под узлом (профиль и phase — как в _lathe_tris).
static func _add_lathe(root: Node3D, profile: Array, segments: int, color: Color,
		roughness: float, metallic: float = 0.0, double_sided: bool = false,
		phase: float = 0.0) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(tool, profile, segments, phase)
	return _finish_part(root, tool, color, roughness, metallic, double_sided)


## Меш-узел из накопленного SurfaceTool: один материал, тени выключены, как у
## остальных деталей PhysProp.
static func _finish_part(root: Node3D, tool: SurfaceTool, color: Color, roughness: float,
		metallic: float = 0.0, double_sided: bool = false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = tool.commit()
	instance.material_override = _material(color, roughness, metallic, double_sided)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(instance)
	return instance
