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
const ROPE_COLOR := Color(0.46, 0.35, 0.21)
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

const SACK_SEEDS := Color(0.41, 0.36, 0.28)
const SACK_SEEDS_TIE := Color(0.30, 0.25, 0.16)
const SACK_GRAIN := Color(0.47, 0.40, 0.29)
const SACK_GRAIN_TIE := Color(0.34, 0.27, 0.18)
const SACK_RUSKS := Color(0.42, 0.31, 0.22)
const SACK_RUSKS_TIE := Color(0.29, 0.22, 0.15)
const SACK_FLOUR := Color(0.50, 0.46, 0.37)
const SACK_FLOUR_TIE := Color(0.36, 0.32, 0.26)
const SACK_FERTILIZER := Color(0.36, 0.29, 0.22)
const SACK_FERTILIZER_TIE := Color(0.27, 0.32, 0.21)

const YEAST_PACK := Color(0.48, 0.42, 0.32)
const YEAST_BAND := Color(0.38, 0.19, 0.105)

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
## Глина/глазурь, дерево и прочие цвета новых предметов быта (молоко, мёд, кега
## и горшочек держат палитру локально — в своих функциях).
const CHEESE_RIND := Color(0.50, 0.32, 0.12)
const CHEESE_PASTE := Color(0.70, 0.52, 0.22)
const CHEESE_CUT := Color(0.76, 0.59, 0.28)
const GINGER_SKIN := Color(0.42, 0.34, 0.21)
const GINGER_CUT := Color(0.52, 0.40, 0.25)
const GINGER_TIP := Color(0.50, 0.33, 0.24)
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
const EMPTY_GLASS := Color(0.14, 0.21, 0.115)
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


## Бутылка кваса: тело, плечи, горлышко, этикетка с полосой и пробка.
## Пустая тара (empty_bottle) — своя ветка, см. _empty_bottle.
## Центр модели — в центре коллизии (низ на y = -0.15 * BOTTLE_SCALE).
static func _bottle(root: Node3D, p_item_id: String, p_label_id: String) -> void:
	if p_item_id == "empty_bottle":
		_empty_bottle(root)
		return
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
		"berry_juice":
			glass = Color(0.46, 0.12, 0.20)
			label = Color(0.94, 0.86, 0.82)
		"herb_juice":
			glass = Color(0.28, 0.44, 0.22)
			label = Color(0.90, 0.92, 0.76)
	# Точёный силуэт, как у бутылки в руках (KvassModels.build_kvass_bottle):
	# корпус с округлым дном, плавные плечики, горлышко с валиком под пробку.
	_add_lathe(root, [
		Vector2(0.0, -0.1500), Vector2(0.0360, -0.1500), Vector2(0.0440, -0.1478),
		Vector2(0.0492, -0.1430), Vector2(0.0500, -0.1386), Vector2(0.0500, 0.0262)],
		16, glass, 0.25, 0.0)
	_add_lathe(root, [
		Vector2(0.0500, 0.0262), Vector2(0.0458, 0.0435), Vector2(0.0412, 0.0570),
		Vector2(0.0320, 0.0720), Vector2(0.0210, 0.0833)], 16, glass, 0.25, 0.0)
	_add_lathe(root, [
		Vector2(0.0210, 0.0833), Vector2(0.0180, 0.1310), Vector2(0.0238, 0.1376),
		Vector2(0.0238, 0.1443), Vector2(0.0190, 0.1500)], 14, glass, 0.25, 0.0)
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
	# Масштабируем детали, а не root: root.scale может задавать внешний узел.
	for child in root.get_children():
		var part := child as Node3D
		part.position *= BOTTLE_SCALE
		part.scale *= BOTTLE_SCALE


## Пустая бутылка (возвратная тара): один цельный точёный силуэт тёмно-оливкового
## стекла — толстое дно с каблучком, корпус, плавные плечи, горлышко с валиком и
## венчиком. Внутри — тёмная воронка пустоты (видна в горлышке), по корпусу —
## формованные пояски (под этикетку, на плече и на горлышке), на стекле два блика
## и три капли. Низ на y = -0.150 * BOTTLE_SCALE.
static func _empty_bottle(root: Node3D) -> void:
	var glass := _glass_material(EMPTY_GLASS)
	# Стекло: дно -> каблучок -> корпус -> плечи -> горлышко -> валик -> венчик
	# с заворотом внутрь (толщина стенки читается по кромке).
	var body := _add_lathe(root, [
		Vector2(0.0000, -0.1500), Vector2(0.0280, -0.1500), Vector2(0.0390, -0.1485),
		Vector2(0.0462, -0.1452), Vector2(0.0498, -0.1400), Vector2(0.0502, -0.1300),
		Vector2(0.0500, -0.0900), Vector2(0.0500, -0.0400), Vector2(0.0500, 0.0230),
		Vector2(0.0472, 0.0405), Vector2(0.0420, 0.0555), Vector2(0.0334, 0.0700),
		Vector2(0.0228, 0.0815), Vector2(0.0190, 0.0890), Vector2(0.0182, 0.1280),
		Vector2(0.0196, 0.1350), Vector2(0.0237, 0.1385), Vector2(0.0240, 0.1452),
		Vector2(0.0216, 0.1500), Vector2(0.0190, 0.1500), Vector2(0.0182, 0.1470)],
		20, EMPTY_GLASS, 0.25, 0.0)
	body.name = "EmptyBody"
	body.material_override = glass
	# Нутро — дочернее к телу: тёмная воронка от горлышка до дна (иначе в горлышке
	# светится фон).
	var inner_tool := SurfaceTool.new()
	inner_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(inner_tool, [
		Vector2(0.0182, 0.1470), Vector2(0.0172, 0.1300), Vector2(0.0168, 0.0950),
		Vector2(0.0204, 0.0780), Vector2(0.0340, 0.0580), Vector2(0.0400, 0.0330),
		Vector2(0.0400, 0.0200), Vector2(0.0000, 0.0160)], 14, 0.0)
	var inner := _finish_part(root, inner_tool, Color(0.045, 0.075, 0.04), 0.95, 0.0, true)
	inner.name = "EmptyInner"
	root.remove_child(inner)
	body.add_child(inner)
	# Формованные пояски стекла: под этикетку, на плече и на горлышке.
	var band_tool := SurfaceTool.new()
	band_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band: Array in [
		[-0.0770, -0.0740, 0.0500, 0.0513],
		[0.0225, 0.0272, 0.0494, 0.0512],
		[0.1180, 0.1216, 0.0184, 0.0198],
	]:
		var y0: float = band[0]
		var y1: float = band[1]
		_lathe_tris(band_tool, [Vector2(float(band[2]), y0), Vector2(float(band[3]), y0 + 0.0008),
			Vector2(float(band[3]), y1 - 0.0008), Vector2(float(band[2]), y1)], 16, 0.0)
	var bands_part := _finish_part(root, band_tool, EMPTY_GLASS.lightened(0.06), 0.12, 0.24)
	bands_part.name = "EmptyBands"
	# Пояски — дочерние к телу: у пустой тары остаются 3 детали Visual.
	root.remove_child(bands_part)
	body.add_child(bands_part)
	# Блики стекла: вытянутые светлые штрихи по левому боку (корпус, плечо, горлышко).
	var glint_tool := SurfaceTool.new()
	glint_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for glint: Array in [
		[-0.55, 0.0500, -0.0240, 0.0030, 0.0560, 0.0016],
		[-0.34, 0.0432, 0.0480, 0.0022, 0.0130, 0.0014],
		[-0.42, 0.0186, 0.1080, 0.0014, 0.0150, 0.0012],
	]:
		var a: float = glint[0]
		var dir := Vector3(sin(a), 0.0, cos(a))
		_add_ellipsoid(glint_tool, dir * float(glint[1]) + Vector3(0.0, float(glint[2]), 0.0),
			Vector3(float(glint[3]), float(glint[4]), float(glint[5])), 8, 3,
			Basis(Vector3.UP, a))
	_finish_part(root, glint_tool, Color(0.44, 0.56, 0.38), 0.06, 0.18).name = "EmptyGlints"
	# Капли: три стеклянные бусины на боку (бутылка сполоснута).
	var drop_tool := SurfaceTool.new()
	drop_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for drop: Array in [[0.78, -0.1050, 0.0034, 0.0042], [0.96, -0.0700, 0.0022, 0.0028],
			[0.62, -0.0340, 0.0028, 0.0036]]:
		var a: float = drop[0]
		_add_ellipsoid(drop_tool, Vector3(sin(a), 0.0, cos(a)) * 0.0498
			+ Vector3(0.0, float(drop[1]), 0.0),
			Vector3(float(drop[2]), float(drop[3]), 0.0016), 6, 3, Basis(Vector3.UP, a))
	_finish_part(root, drop_tool, Color(0.34, 0.46, 0.28), 0.04, 0.12).name = "EmptyDrops"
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


## Моток пеньковой верёвки: четыре витка кручёного каната (три пряди в сечении
## читаются светом и тенью, витки чередуют тон), свободный конец спускается с
## верхнего витка на землю к узлу с потрёпанной кисточкой из пяти прядей, бухта
## стянута тонкой перевязкой в один оборот. Низ на y = -0.0635 (коллайдер
## 0.26 x 0.16 x 0.26).
static func _rope(root: Node3D) -> void:
	# Тёплая пенька, без белёсого пересвета; витки чередуют свет и тень.
	var hemp := [Color(0.36, 0.255, 0.14), Color(0.27, 0.185, 0.10),
		Color(0.34, 0.24, 0.13), Color(0.26, 0.18, 0.095)]
	var tube := 0.0128
	var lay := 0.34
	# [центр, большой радиус, наклон (градусы), оборотов прядей на виток].
	var coils := [
		[Vector3(0.000, -0.0480, 0.000), 0.090, Vector3(2.0, 8.0, 1.5), 2],
		[Vector3(0.003, -0.0160, 0.004), 0.087, Vector3(-1.5, 70.0, 1.0), 2],
		[Vector3(-0.003, 0.0160, -0.003), 0.084, Vector3(1.0, 135.0, -1.5), 2],
		[Vector3(0.002, 0.0480, 0.002), 0.083, Vector3(-2.0, 200.0, -1.0), 2],
	]
	for k in coils.size():
		var spec: Array = coils[k]
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_rope_ring(tool, spec[0] as Vector3, float(spec[1]), tube, spec[2] as Vector3,
			int(spec[3]), 28, 12, lay)
		_finish_part(root, tool, hemp[k], 0.95).name = "RopeCoil%d" % k
	# Свободный конец: сходит с верхнего витка снаружи бухты и ложится на землю к узлу.
	var tail := [
		Vector3(0.036, 0.047, 0.075), Vector3(0.052, 0.044, 0.084),
		Vector3(0.068, 0.036, 0.090), Vector3(0.083, 0.020, 0.092),
		Vector3(0.094, 0.000, 0.090), Vector3(0.099, -0.022, 0.086),
		Vector3(0.098, -0.040, 0.082), Vector3(0.091, -0.049, 0.079),
	]
	var tail_tool := SurfaceTool.new()
	tail_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_rope_tube(tail_tool, tail, tube, 10, false, 0, 62.0, lay)
	_finish_part(root, tail_tool, hemp[1], 0.95).name = "RopeTail"
	# Узел на конце (лежит у внешнего края бухты): два бугра и стяжка у шейки.
	var knot := Vector3(0.081, -0.049, 0.081)
	var knot_tool := SurfaceTool.new()
	knot_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_ellipsoid(knot_tool, knot, Vector3(0.020, 0.017, 0.020), 10, 5)
	_add_ellipsoid(knot_tool, knot + Vector3(0.008, 0.005, 0.004), Vector3(0.014, 0.013, 0.014),
		8, 4)
	_rope_ring(knot_tool, Vector3(0.094, -0.047, 0.079), 0.0175, 0.0040,
		Vector3(20.0, 35.0, -40.0), 1, 12, 5, 0.0)
	_finish_part(root, knot_tool, Color(0.30, 0.21, 0.115), 0.95).name = "RopeKnot"
	# Потрёпанный хвост-кисточка: пять тонких прядей веером по земле.
	var tassel := SurfaceTool.new()
	tassel.begin(Mesh.PRIMITIVE_TRIANGLES)
	for fray: Array in [[12.0, 0.026, 0.0034], [28.0, 0.030, 0.0030], [45.0, 0.032, 0.0038],
			[62.0, 0.030, 0.0030], [78.0, 0.024, 0.0026]]:
		var ang := deg_to_rad(float(fray[0]))
		var tip := Vector3(knot.x + cos(ang) * float(fray[1]), -0.0585,
			knot.z + sin(ang) * float(fray[1]))
		var p1 := knot.lerp(tip, 0.35) + Vector3(0.0, 0.007, 0.0)
		var p2 := knot.lerp(tip, 0.72) + Vector3(0.0, 0.002, 0.0)
		_tube_tris(tassel, [knot + Vector3(0.005, -0.004, 0.003), p1, p2, tip], float(fray[2]), 4)
	_finish_part(root, tassel, Color(0.39, 0.28, 0.155), 0.95).name = "RopeTassel"
	# Перевязка: шнур в один оборот поперёк бухты, по контуру стопки витков.
	var bind_dir := Vector3(-0.574, 0.0, 0.819)
	var bind_pts: Array = []
	for i in 20:
		var t := TAU * float(i) / 20.0
		var c := cos(t)
		var s := sin(t)
		bind_pts.append(bind_dir * (0.107 * signf(c) * pow(absf(c), 0.55))
			+ Vector3.UP * (0.063 * signf(s) * pow(absf(s), 0.55)))
	var bind_tool := SurfaceTool.new()
	bind_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_rope_tube(bind_tool, bind_pts, 0.0072, 6, true, 2, 0.0, 0.0)
	_finish_part(root, bind_tool, Color(0.29, 0.205, 0.115), 0.95).name = "RopeBinding"


## Брёвна пирамидкой 3+2 разных диаметров и длины: тёмная кора с продольными
## рёбрами и парой тёмных наростов-сучков, светлые торцы с годовыми кольцами
## (три тона) и радиальной трещинкой; у берёзы (mark.a > 0) — тёмные
## чёрточки-чечевички. Низ на y = -0.11, верх ~ +0.054 — в коллайдере 0.36 x 0.22 x 0.26.
static func _logs(root: Node3D, bark: Color, cut: Color, mark: Color) -> void:
	var birch := mark.a > 0.0
	var bark_main := bark if birch else Color(0.24, 0.19, 0.145)
	var bark_knot := bark.darkened(0.22) if birch else Color(0.17, 0.13, 0.10)
	var cut_main := cut.darkened(0.18) if birch else Color(0.62, 0.49, 0.31)
	var cut_ring := cut_main.darkened(0.22)
	var cut_pith := cut_main.darkened(0.40)
	var crack_col := cut_main.darkened(0.68)
	var bark_tool := SurfaceTool.new()
	bark_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var knot_tool := SurfaceTool.new()
	knot_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cut_tool := SurfaceTool.new()
	cut_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring_tool := SurfaceTool.new()
	ring_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pith_tool := SurfaceTool.new()
	pith_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crack_tool := SurfaceTool.new()
	crack_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mark_tool := SurfaceTool.new()
	mark_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Оси полена: локальный Y — вдоль бревна (мировой X), локальный X — вверх,
	# локальный Z — вперёд (+Z).
	var axis_basis := Basis(Vector3.BACK, PI * 0.5)
	# [центр, полу-длина, радиус, рыскание, крен вокруг оси, угол радиальной трещинки].
	var specs := [
		[Vector3(0.0, -0.0680, -0.0890), 0.170, 0.042, 2.0, -5.0, 40.0],
		[Vector3(0.0, -0.0630, 0.0000), 0.176, 0.047, -1.5, 3.0, 150.0],
		[Vector3(0.0, -0.0700, 0.0870), 0.163, 0.040, 2.5, 6.0, 250.0],
		[Vector3(0.002, 0.0100, -0.0440), 0.150, 0.044, -2.0, -7.0, 100.0],
		[Vector3(-0.002, 0.0055, 0.0440), 0.138, 0.041, 3.0, 5.0, 300.0],
	]
	for idx in specs.size():
		var spec: Array = specs[idx]
		var at: Vector3 = spec[0]
		var half: float = spec[1]
		var radius: float = spec[2]
		var roll := deg_to_rad(float(spec[4]))
		var basis := Basis(Vector3.UP, deg_to_rad(float(spec[3]))) * Basis(Vector3.RIGHT, roll) * axis_basis
		# Кора: слегка пузатый цилиндр с продольными рёбрами, к торцам рёбра сходят.
		var log_profile: Array = [
			Vector2(radius * 0.92, -half), Vector2(radius, 0.0), Vector2(radius * 0.92, half),
		]
		_add_fluted_lathe(bark_tool, log_profile, 10, 0.0, 5, 0.14,
			[0.0, 1.0, 0.0], basis, at)
		# Торцы: светлый спил, кольцо годового слоя средним тоном, тёмная сердцевина.
		# Профиль идёт от края к оси — нормаль наружу, вдоль оси бревна.
		for end: float in [-1.0, 1.0]:
			var face_basis := basis if end > 0.0 else basis * Basis(Vector3.RIGHT, PI)
			var face_at := at + basis * Vector3(0.0, half * end, 0.0)
			var face_r := radius * 0.93
			_lathe_tris(cut_tool, [Vector2(face_r, 0.0), Vector2(0.0, 0.0)], 9, 0.0,
				face_basis, face_at)
			_lathe_tris(ring_tool, [Vector2(face_r * 0.86, 0.0006), Vector2(face_r * 0.56, 0.0006)],
				9, 0.0, face_basis, face_at)
			_lathe_tris(pith_tool, [Vector2(face_r * 0.24, 0.0008), Vector2(0.0, 0.0008)],
				9, 0.0, face_basis, face_at)
			# Радиальная трещинка от сердцевины к краю — на внешнем торце.
			if end > 0.0:
				var ca := deg_to_rad(float(spec[5])) - roll
				var cd := Vector3(cos(ca), 0.0, sin(ca))
				_add_ellipsoid(crack_tool, face_at + face_basis * (cd * face_r * 0.56 + Vector3(0.0, 0.0014, 0.0)),
					Vector3(face_r * 0.42, 0.0010, 0.0012), 4, 2,
					face_basis * Basis(cd, Vector3.UP, Vector3(-cd.z, 0.0, cd.x)))
		# Сучок: тёмный нарост-бугорок цвета коры (не белая «пуговица»), у двух брёвен.
		if idx == 1 or idx == 3:
			var ka := deg_to_rad(205.0 + float(idx) * 35.0) - roll
			var kd := Vector3(cos(ka), 0.0, sin(ka))
			_add_ellipsoid(knot_tool,
				at + basis * Vector3(kd.x * radius * 0.97, 0.032 * (1.0 if idx == 1 else -1.0), kd.z * radius * 0.97),
				Vector3(0.008, 0.012, 0.009), 6, 3,
				basis * Basis(kd, Vector3.UP, Vector3(-kd.z, 0.0, kd.x)))
		# Берёзовые чёрточки-чечевички: плоские тёмные «капли» на коре вдоль бревна.
		if birch:
			for k in 3:
				var ma := deg_to_rad(float((idx * 53 + k * 125) % 360)) - roll
				var mdir := Vector3(cos(ma), 0.0, sin(ma))
				var mx := float(((idx + k * 2) % 5) - 2) * 0.042
				var mlen := 0.015 + 0.006 * float((k + idx) % 3)
				var mark_basis := basis * Basis(Vector3.UP, mdir, Vector3.UP.cross(mdir))
				_add_ellipsoid(mark_tool, at + basis * (Vector3(0.0, mx, 0.0) + mdir * 0.0422),
					Vector3(mlen, 0.0040, 0.0058), 10, 4, mark_basis)
	var bark_node := _finish_part(root, bark_tool, bark_main, 0.92)
	bark_node.name = "LogsBark"
	var knot_node := _finish_part(root, knot_tool, bark_knot, 0.92)
	knot_node.name = "LogsKnots"
	var cut_node := _finish_part(root, cut_tool, cut_main, 0.85)
	cut_node.name = "LogsCut"
	var ring_node := _finish_part(root, ring_tool, cut_ring, 0.88)
	ring_node.name = "LogsCutRing"
	var pith_node := _finish_part(root, pith_tool, cut_pith, 0.9)
	pith_node.name = "LogsCutPith"
	var crack_node := _finish_part(root, crack_tool, crack_col, 0.95)
	crack_node.name = "LogsCracks"
	if birch:
		var mark_node := _finish_part(root, mark_tool, mark, 0.95)
		mark_node.name = "LogsMarks"


## Длинное бревно с завала лесопилки: 3.6 м вдоль локальной X. Тёмная тёплая
## коричнево-серая кора с продольными рёбрами и полосами, тёплый светло-
## коричневый спил с двумя годовыми кольцами и радиальной трещиной, 4 тёмных
## нароста-сучка в тон коры (не белые). Низ на y = -0.25 (дно коллайдера
## 3.6 × 0.5 × 0.5).
static func _sawmill_log(root: Node3D) -> void:
	var bark := Color(0.27, 0.21, 0.158)
	var bark_dark := Color(0.18, 0.145, 0.11)
	var bark_light := Color(0.35, 0.28, 0.20)
	var cut := Color(0.62, 0.47, 0.30)
	var cut_ring := Color(0.47, 0.34, 0.20)
	var crack := Color(0.17, 0.115, 0.07)
	# Полудлина 1.78: с выпуклым спилом и трещиной (+0.02) длина ровно 3.6 м.
	var half := 1.78
	var basis := Basis(Vector3.BACK, PI * 0.5)
	var bark_tool := SurfaceTool.new()
	bark_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark_tool := SurfaceTool.new()
	dark_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var light_tool := SurfaceTool.new()
	light_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cut_tool := SurfaceTool.new()
	cut_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring_tool := SurfaceTool.new()
	ring_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crack_tool := SurfaceTool.new()
	crack_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Кора: лёгкая конусность (комель толще) и 8 продольных рёбер-волн.
	var profile: Array = [
		Vector2(0.228, -half), Vector2(0.246, -half + 0.09), Vector2(0.252, -1.15),
		Vector2(0.240, -0.42), Vector2(0.246, 0.30), Vector2(0.252, 0.98),
		Vector2(0.250, half - 0.09), Vector2(0.236, half),
	]
	_add_fluted_lathe(bark_tool, profile, 24, 0.3, 8, 0.085,
		[0.25, 0.8, 1.0, 0.85, 1.0, 0.9, 0.75, 0.25], basis, Vector3.ZERO)
	# Продольные полосы коры: узкие тёмные и светлые валики вдоль ствола.
	for sp: Array in [
		[-1.15, 0.48, 38.0, 0.018, 0], [-0.72, 0.36, 132.0, 0.016, 1],
		[-0.08, 0.46, 250.0, 0.017, 0], [0.44, 0.30, 88.0, 0.015, 1],
		[0.86, 0.32, 305.0, 0.016, 0], [1.32, 0.24, 175.0, 0.016, 1],
	]:
		var a := deg_to_rad(float(sp[2]))
		var dir := Vector3(cos(a), 0.0, sin(a))
		var strip_basis := basis * Basis(dir, Vector3.UP, dir.cross(Vector3.UP))
		var strip_at := basis * (Vector3(0.0, float(sp[0]), 0.0) + dir * 0.2430)
		_add_ellipsoid(light_tool if int(sp[4]) == 1 else dark_tool, strip_at,
			Vector3(0.0075, float(sp[1]), float(sp[3])), 6, 3, strip_basis)
	# Сучки: тёмные короткие наросты в тон коры со срезом-кольцом на конце.
	for kn: Array in [
		[-1.20, 0.250, 46.0, 0.052], [-0.22, 0.243, 196.0, 0.046],
		[0.60, 0.249, 288.0, 0.058], [1.40, 0.250, 118.0, 0.048],
	]:
		var a := deg_to_rad(float(kn[2]))
		var dir := Vector3(cos(a), 0.0, sin(a))
		var kr := float(kn[3])
		var stub_basis := basis * Basis(Quaternion(Vector3.UP, dir))
		var stub_at := basis * (Vector3(0.0, float(kn[0]), 0.0) + dir * (float(kn[1]) - 0.040))
		_add_fluted_lathe(bark_tool, [Vector2(kr * 1.34, -0.05), Vector2(kr * 1.06, -0.016),
			Vector2(kr * 0.88, 0.018), Vector2(kr * 0.66, 0.038)], 8, 0.0, 4, 0.12,
			[0.0, 0.8, 0.9, 0.2], stub_basis, stub_at)
		_lathe_tris(light_tool, [Vector2(kr * 0.66, 0.038), Vector2(kr * 0.56, 0.046),
			Vector2(0.0, 0.050)], 8, 0.0, stub_basis, stub_at)
	# Торцы: тёплый спил с фаской от коры, два годовых кольца и радиальная трещина.
	for end: float in [-1.0, 1.0]:
		var r := 0.228 if end < 0.0 else 0.236
		var end_basis := basis if end > 0.0 else basis * Basis(Vector3.RIGHT, PI)
		var end_at := basis * Vector3(0.0, end * half, 0.0)
		var face_r := r - 0.014
		_lathe_tris(cut_tool, [Vector2(r, 0.0010), Vector2(face_r, 0.0150), Vector2(0.0, 0.0175)],
			16, 0.0, end_basis, end_at)
		for k: Array in [[0.70, 0.62], [0.36, 0.28]]:
			_lathe_tris(ring_tool, [Vector2(face_r * float(k[0]), 0.0178),
				Vector2(face_r * float(k[1]), 0.0178)], 16, 0.0, end_basis, end_at)
		var ca := deg_to_rad(38.0 if end > 0.0 else 212.0)
		var cd := Vector3(cos(ca), 0.0, sin(ca))
		_add_ellipsoid(crack_tool, end_at + end_basis * (cd * face_r * 0.52 + Vector3(0.0, 0.0182, 0.0)),
			Vector3(face_r * 0.44, 0.0014, 0.0022), 8, 2,
			end_basis * Basis(cd, Vector3.UP, cd.cross(Vector3.UP)))
	_finish_part(root, bark_tool, bark, 0.95).name = "SawmillLogBark"
	_finish_part(root, dark_tool, bark_dark, 0.95).name = "SawmillLogStripsDark"
	_finish_part(root, light_tool, bark_light, 0.93).name = "SawmillLogStripsLight"
	_finish_part(root, cut_tool, cut, 0.88).name = "SawmillLogCut"
	_finish_part(root, ring_tool, cut_ring, 0.90).name = "SawmillLogRings"
	_finish_part(root, crack_tool, crack, 0.95).name = "SawmillLogCrack"


## Стопка досок: четыре длинные доски разной длины/толщины со сдвигом и
## короткая обрезь поверх; тёплая сосна (три тона), продольные полосы-волокна,
## светлые торцы-срезы со следом пилы, тёмные сучки и шляпки гвоздей.
## Низ на y ≈ -0.065 (коллайдер 0.62 x 0.13 x 0.34).
static func _boards(root: Node3D, fine: bool) -> void:
	var woods := [
		Color(0.38, 0.27, 0.15), Color(0.33, 0.23, 0.13), Color(0.43, 0.31, 0.17),
	]
	var end_col := Color(0.46, 0.35, 0.21)
	var grain_col := Color(0.22, 0.14, 0.07)
	var nail_col := Color(0.19, 0.18, 0.17)
	if fine:
		# Строганые доски: светлее и чище — без сучков и гвоздей.
		for i in woods.size():
			woods[i] = (woods[i] as Color).lightened(0.07)
		end_col = end_col.lightened(0.05)
	var wood_tools: Array = []
	for i in woods.size():
		var wt := SurfaceTool.new()
		wt.begin(Mesh.PRIMITIVE_TRIANGLES)
		wood_tools.append(wt)
	var end_tool := SurfaceTool.new()
	end_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grain_tool := SurfaceTool.new()
	grain_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nail_tool := SurfaceTool.new()
	nail_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [x, z, длина, толщина, глубина, рыскание (градусы), тон]; нижний ярус — две
	# доски рядом, остальные лежат на них с перекрытием (стопка не висит в воздухе).
	var specs := [
		[0.000, -0.086, 0.618, 0.036, 0.104, 0.0, 0],
		[-0.008, 0.080, 0.596, 0.036, 0.104, 0.4, 1],
		[0.004, -0.010, 0.570, 0.028, 0.100, -1.2, 2],
		[0.030, -0.008, 0.510, 0.024, 0.094, 3.0, 0],
		[-0.088, -0.028, 0.240, 0.022, 0.086, -7.0, 1],
	]
	# Ярусы: b1 и b2 — на дне, дальше по одной; y верхней грани предыдущего яруса.
	var layer_y := [-0.065, -0.065, -0.029, -0.001, 0.023]
	for b_idx in specs.size():
		var sp: Array = specs[b_idx]
		var length := float(sp[2])
		var thick := float(sp[3])
		var depth := float(sp[4])
		var basis := Basis(Vector3.UP, deg_to_rad(float(sp[5])))
		var center := Vector3(float(sp[0]), float(layer_y[b_idx]) + thick * 0.5, float(sp[1]))
		var tone: SurfaceTool = wood_tools[int(sp[6])]
		_add_brick(tone, center, Vector3(length, thick, depth), basis)
		# Торцы-срезы: светлее и теплее доски, со следом запила.
		for side: float in [-1.0, 1.0]:
			_add_brick(end_tool, center + basis * Vector3(side * (length * 0.5 - 0.006), 0.0, 0.0),
				Vector3(0.012, thick + 0.0016, depth + 0.0016), basis)
			for cut in [0.0, 0.22]:
				_add_brick(grain_tool, center + basis * Vector3(
					side * (length * 0.5 + 0.0002), 0.0, (float(cut) - 0.06) * depth * 0.8),
					Vector3(0.0012, thick * 0.84, 0.0018), basis)
		# Продольные полосы-волокна по верхней пласти и по кромке.
		for g in 2:
			var gz := (0.24 - 0.52 * float(g)) * depth
			var g_len := length * (0.78 - 0.24 * float(g))
			var g_shift := (float((b_idx + g) % 3) - 1.0) * length * 0.08
			_add_brick(grain_tool, center + basis * Vector3(g_shift, thick * 0.5 + 0.0004, gz),
				Vector3(g_len, 0.0026, 0.0042 if g == 0 else 0.0030), basis)
		_add_brick(grain_tool, center + basis * Vector3(-length * 0.10, -0.18 * thick,
			depth * 0.5 + 0.0002), Vector3(length * 0.62, 0.0030, 0.0024), basis)
		# Сучок (только у черновых досок): тёмный овальный глазок на пласти.
		if not fine and (b_idx == 3 or b_idx == 4):
			_add_ellipsoid(grain_tool, center + basis * Vector3(
				0.135 if b_idx == 3 else 0.040, thick * 0.5 + 0.0002,
				0.018 if b_idx == 3 else 0.0), Vector3(0.016, 0.0016, 0.010), 10, 3, basis)
		# Гвозди: шляпки у концов открытых досок.
		var nails: Array = []
		if b_idx == 1:
			nails = [[0.252, 0.020], [0.252, 0.036]]
		elif b_idx == 3:
			nails = [[0.190, -0.020], [0.190, 0.020]]
		elif b_idx == 4:
			nails = [[-0.086, 0.0], [0.088, 0.0]]
		if not fine:
			for nail in nails:
				_add_ellipsoid(nail_tool, center + basis * Vector3(float(nail[0]),
					thick * 0.5 + 0.0008, float(nail[1])), Vector3(0.0065, 0.0028, 0.0065),
					8, 3, basis)
	for i in woods.size():
		_finish_part(root, wood_tools[i], woods[i], 0.88).name = "BoardsWood%d" % i
	_finish_part(root, end_tool, end_col, 0.9).name = "BoardsEnds"
	_finish_part(root, grain_tool, grain_col, 0.92).name = "BoardsGrain"
	_finish_part(root, nail_tool, nail_col, 0.5, 0.6).name = "BoardsNails"


## Двигатель грузовика с лесопилки: чугунный картер с поддоном, три ребристых
## цилиндра, алюминиевая голова с рёбрами, свечи с проводами на трамблёр,
## ржавый выпускной коллектор, впускной с латунным карбюратором и воздушным
## фильтром; слева маховик, справа шкивы с ремнём и вентилятор.
## Центр — в центре коллизии (0.50 × 0.46 × 0.42), низ на y = -0.23.
static func _engine(root: Node3D) -> void:
	var iron := Color(0.17, 0.19, 0.21)
	var steel := Color(0.29, 0.31, 0.34)
	var rust := Color(0.23, 0.14, 0.085)
	var brass := Color(0.34, 0.23, 0.10)
	var rubber := Color(0.13, 0.13, 0.14)
	var porcelain := Color(0.52, 0.48, 0.40)
	var iron_tool := SurfaceTool.new()
	iron_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel_tool := SurfaceTool.new()
	steel_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rust_tool := SurfaceTool.new()
	rust_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var brass_tool := SurfaceTool.new()
	brass_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rubber_tool := SurfaceTool.new()
	rubber_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plug_tool := SurfaceTool.new()
	plug_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along_x := Basis(Vector3.BACK, PI * 0.5)
	# --- Картер и поддон ---
	_add_superellipsoid(iron_tool, Vector3(0.0, -0.168, 0.0), Vector3(0.176, 0.058, 0.098),
		Basis.IDENTITY, 0.34, 0.34, 16, 4)
	_add_brick(iron_tool, Vector3(0.0, -0.112, 0.0), Vector3(0.405, 0.022, 0.208))
	_add_brick(iron_tool, Vector3(0.0, -0.080, 0.0), Vector3(0.390, 0.060, 0.196))
	_add_brick(iron_tool, Vector3(0.197, -0.086, 0.0), Vector3(0.026, 0.118, 0.142))
	_add_brick(brass_tool, Vector3(0.100, -0.222, 0.0), Vector3(0.026, 0.012, 0.026))
	# Болты фланца поддона.
	for z_side: float in [-1.0, 1.0]:
		for bx: float in [-0.150, 0.0, 0.150]:
			_add_brick(steel_tool, Vector3(bx, -0.112, z_side * 0.105), Vector3(0.014, 0.010, 0.010))
	# --- Три ребристых цилиндра ---
	var cyl_x := [-0.108, 0.0, 0.108]
	for cx: float in cyl_x:
		_lathe_tris(iron_tool, [
			Vector2(0.032, 0.000), Vector2(0.032, 0.030), Vector2(0.050, 0.031),
			Vector2(0.050, 0.040), Vector2(0.032, 0.041), Vector2(0.032, 0.070),
			Vector2(0.050, 0.071), Vector2(0.050, 0.080), Vector2(0.032, 0.081),
			Vector2(0.032, 0.126), Vector2(0.000, 0.126),
		], 8, 0.0, Basis.IDENTITY, Vector3(cx, -0.058, 0.0))
	# --- Голова блока с рёбрами ---
	_add_brick(steel_tool, Vector3(0.0, 0.089, 0.0), Vector3(0.348, 0.042, 0.110))
	for fin_y: float in [0.078, 0.091, 0.104]:
		_add_brick(steel_tool, Vector3(0.0, fin_y, 0.0), Vector3(0.380, 0.008, 0.142))
	# Гайки головки (латунь), трамблёр и свечи с проводами.
	for bx: float in [-0.150, 0.0, 0.150]:
		for z_side: float in [-1.0, 1.0]:
			_add_brick(brass_tool, Vector3(bx, 0.111, z_side * 0.040), Vector3(0.013, 0.006, 0.013))
	_lathe_tris(brass_tool, [Vector2(0.000, 0.000), Vector2(0.024, 0.000),
		Vector2(0.024, 0.022), Vector2(0.019, 0.026), Vector2(0.000, 0.026)],
		8, 0.0, Basis.IDENTITY, Vector3(-0.166, 0.108, -0.020))
	for cx: float in cyl_x:
		_lathe_tris(plug_tool, [Vector2(0.000, 0.000), Vector2(0.0090, 0.000),
			Vector2(0.0090, 0.010), Vector2(0.0075, 0.014), Vector2(0.0050, 0.024),
			Vector2(0.000, 0.026)], 6, 0.0, Basis.IDENTITY, Vector3(cx, 0.108, 0.0))
		_tube_tris(rubber_tool, [
			Vector3(cx, 0.131, 0.0), Vector3(cx, 0.150, -0.010),
			Vector3(lerpf(cx, -0.166, 0.6), 0.152, -0.024),
			Vector3(-0.166, 0.136, -0.020)], 0.0034, 5)
	# --- Выпускной коллектор (+Z): ржавый, три патрубка в общую трубу ---
	_lathe_tris(rust_tool, [Vector2(0.000, -0.170), Vector2(0.020, -0.170),
		Vector2(0.020, 0.170), Vector2(0.000, 0.170)], 9, 0.0, along_x,
		Vector3(0.0, 0.088, 0.142))
	for cx: float in cyl_x:
		_tube_tris(rust_tool, [Vector3(cx, 0.088, 0.048), Vector3(cx, 0.088, 0.144)], 0.0135, 7)
	_add_brick(rust_tool, Vector3(-0.160, 0.088, 0.142), Vector3(0.010, 0.058, 0.058))
	_tube_tris(rust_tool, [Vector3(-0.168, 0.088, 0.142), Vector3(-0.194, 0.086, 0.148),
		Vector3(-0.208, 0.062, 0.154), Vector3(-0.212, 0.020, 0.156)], 0.019, 7)
	# --- Впускной коллектор (-Z) с латунным карбюратором и воздушным фильтром ---
	_lathe_tris(steel_tool, [Vector2(0.000, -0.150), Vector2(0.019, -0.150),
		Vector2(0.019, 0.150), Vector2(0.000, 0.150)], 8, 0.0, along_x,
		Vector3(0.0, 0.086, -0.136))
	for cx: float in cyl_x:
		_tube_tris(steel_tool, [Vector3(cx, 0.088, -0.050), Vector3(cx, 0.086, -0.140)], 0.012, 6)
	var carb_at := Vector3(0.030, 0.086, -0.136)
	_lathe_tris(brass_tool, [Vector2(0.000, 0.000), Vector2(0.022, 0.000),
		Vector2(0.028, 0.008), Vector2(0.028, 0.040), Vector2(0.024, 0.048),
		Vector2(0.024, 0.056), Vector2(0.000, 0.056)], 8, 0.0, Basis.IDENTITY, carb_at)
	_lathe_tris(iron_tool, [Vector2(0.000, 0.000), Vector2(0.056, 0.000),
		Vector2(0.066, 0.008), Vector2(0.066, 0.022), Vector2(0.056, 0.030),
		Vector2(0.000, 0.030)], 10, 0.0, Basis.IDENTITY, carb_at + Vector3(0.0, 0.054, 0.0))
	_add_brick(brass_tool, carb_at + Vector3(0.0, 0.090, 0.0), Vector3(0.018, 0.010, 0.018))
	# --- Маховик слева ---
	_lathe_tris(iron_tool, [
		Vector2(0.000, -0.016), Vector2(0.036, -0.016), Vector2(0.040, -0.011),
		Vector2(0.100, -0.011), Vector2(0.104, -0.016), Vector2(0.132, -0.016),
		Vector2(0.132, 0.016), Vector2(0.104, 0.016), Vector2(0.100, 0.011),
		Vector2(0.040, 0.011), Vector2(0.036, 0.016), Vector2(0.000, 0.016),
	], 12, 0.0, along_x, Vector3(-0.216, -0.085, 0.0))
	_lathe_tris(brass_tool, [Vector2(0.000, -0.004), Vector2(0.016, -0.004),
		Vector2(0.016, 0.004), Vector2(0.000, 0.004)], 6, 0.0, along_x,
		Vector3(-0.238, -0.085, 0.0))
	# --- Шкивы, ремень и вентилятор справа ---
	_lathe_tris(iron_tool, [Vector2(0.000, -0.015), Vector2(0.024, -0.015),
		Vector2(0.052, -0.012), Vector2(0.052, -0.007), Vector2(0.042, 0.000),
		Vector2(0.052, 0.007), Vector2(0.052, 0.012), Vector2(0.024, 0.015),
		Vector2(0.000, 0.015)], 10, 0.0, along_x, Vector3(0.225, -0.085, 0.0))
	_lathe_tris(iron_tool, [Vector2(0.000, -0.015), Vector2(0.016, -0.015),
		Vector2(0.038, -0.012), Vector2(0.038, -0.007), Vector2(0.029, 0.000),
		Vector2(0.038, 0.007), Vector2(0.038, 0.012), Vector2(0.016, 0.015),
		Vector2(0.000, 0.015)], 8, 0.0, along_x, Vector3(0.225, 0.030, 0.0))
	_lathe_tris(steel_tool, [Vector2(0.000, -0.010), Vector2(0.016, -0.010),
		Vector2(0.018, -0.004), Vector2(0.018, 0.004), Vector2(0.016, 0.010),
		Vector2(0.000, 0.010)], 6, 0.0, along_x, Vector3(0.240, 0.030, 0.0))
	for k in 4:
		var ang := deg_to_rad(20.0 + 90.0 * float(k))
		var radial := Vector3(0.0, cos(ang), sin(ang))
		_add_brick(steel_tool, Vector3(0.246, 0.030, 0.0) + radial * 0.060,
			Vector3(0.006, 0.062, 0.026), Basis(Vector3.RIGHT, ang) * Basis(Vector3.UP, deg_to_rad(26.0)))
	# Ремень: замкнутая петля вокруг шкивов (плоскость YZ, x = 0.225).
	var c1 := Vector2(-0.085, 0.0)
	var c2 := Vector2(0.030, 0.0)
	var r1 := 0.045
	var r2 := 0.032
	var d := c2 - c1
	var e := d / d.length()
	var k_slope := (r2 - r1) / d.length()
	var n := e * k_slope + Vector2(-e.y, e.x) * sqrt(maxf(1.0 - k_slope * k_slope, 0.0))
	var a0 := atan2(n.y, n.x)
	var belt_pts: Array = []
	for j in 4:
		var a := a0 + PI * float(j) / 3.0
		belt_pts.append(Vector3(0.225, c1.x + r1 * cos(a), c1.y + r1 * sin(a)))
	for j in 4:
		var a := a0 + PI + PI * float(j) / 3.0
		belt_pts.append(Vector3(0.225, c2.x + r2 * cos(a), c2.y + r2 * sin(a)))
	belt_pts.append(belt_pts[0])
	_tube_tris(rubber_tool, belt_pts, 0.0065, 5)
	_finish_part(root, iron_tool, iron, 0.62, 0.35).name = "EngineIron"
	_finish_part(root, steel_tool, steel, 0.45, 0.5).name = "EngineSteel"
	_finish_part(root, rust_tool, rust, 0.78, 0.25).name = "EngineExhaust"
	_finish_part(root, brass_tool, brass, 0.40, 0.6).name = "EngineBrass"
	_finish_part(root, rubber_tool, rubber, 0.85).name = "EngineRubber"
	_finish_part(root, plug_tool, porcelain, 0.45).name = "EnginePlugs"


## Радиус рулона ткани на расстоянии ax от середины — по нему садятся тканые
## полоски у кромок.
static func _cloth_roll_r(ax: float) -> float:
	var pts := [[0.0, 0.0478], [0.062, 0.0470], [0.095, 0.0455], [0.103, 0.0405], [0.104, 0.028]]
	for i in pts.size() - 1:
		var a: Array = pts[i]
		var b: Array = pts[i + 1]
		if ax <= float(b[0]):
			return lerpf(float(a[1]), float(b[1]),
				clampf((ax - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0))
	return 0.028


## Ткань: стопка мягких сложенных полотен — синька в два слоя, небелёный лён
## в два слоя, верх — клетчатое полотно в два слоя с шотландкой; углы скруглены,
## слои чуть повёрнуты, края свисают волной. Рулон небелёного льна сдвинут к
## заднему краю стопки (чтобы клетка читалась шире), с ткаными полосками у
## кромок, спиральным срезом и перевязью-бечёвкой с бантом; с рулона на перед
## стопки спускается полотнище с красной каймой и бахромой. Низ на y = -0.12
## (коллайдер 0.34 x 0.24 x 0.26).
static func _cloth(root: Node3D) -> void:
	var indigo := Color(0.115, 0.160, 0.250)
	var linen := Color(0.36, 0.29, 0.185)
	var plaid_base := Color(0.34, 0.31, 0.24)
	var plaid_line := Color(0.52, 0.46, 0.35)
	var red := Color(0.44, 0.13, 0.10)
	var blue := Color(0.15, 0.21, 0.32)
	var roll_col := Color(0.47, 0.41, 0.30)
	var ends := Color(0.56, 0.50, 0.37)
	var twine := Color(0.27, 0.20, 0.12)
	var fringe := Color(0.56, 0.50, 0.37)
	var indigo_tool := SurfaceTool.new()
	indigo_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var linen_tool := SurfaceTool.new()
	linen_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plaid_tool := SurfaceTool.new()
	plaid_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plaid_line_tool := SurfaceTool.new()
	plaid_line_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flap_tool := SurfaceTool.new()
	flap_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var red_tool := SurfaceTool.new()
	red_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blue_tool := SurfaceTool.new()
	blue_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roll_tool := SurfaceTool.new()
	roll_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var end_tool := SurfaceTool.new()
	end_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var twine_tool := SurfaceTool.new()
	twine_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fringe_tool := SurfaceTool.new()
	fringe_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Стопка: мягкие сложенные полотна — округлые «подушки» вразнобой, каждый
	# следующий слой меньше и легче; края свисают волной (см. драпировки ниже).
	var fold_tools: Array = [indigo_tool, linen_tool, plaid_tool]
	var folds := [
		[Vector3(-0.005, -0.1075, 0.004), Vector3(0.158, 0.0125, 0.120), 4.0, 0],
		[Vector3(0.005, -0.0850, 0.000), Vector3(0.151, 0.0120, 0.114), -5.0, 0],
		[Vector3(-0.004, -0.0630, -0.004), Vector3(0.145, 0.0120, 0.108), 6.0, 1],
		[Vector3(0.004, -0.0405, 0.002), Vector3(0.136, 0.0115, 0.101), -7.0, 1],
		[Vector3(-0.004, -0.0180, 0.002), Vector3(0.126, 0.0115, 0.091), 5.0, 2],
		[Vector3(0.000, 0.0030, 0.000), Vector3(0.117, 0.0110, 0.085), 8.0, 2],
	]
	# Полускруглённый профиль (e=0.5): уже не «плита», но ещё ровная под клетку.
	for fold in folds:
		_add_superellipsoid(fold_tools[int(fold[3])], fold[0], fold[1],
			Basis(Vector3.UP, deg_to_rad(float(fold[2]))), 0.5, 0.5, 18, 6)
	# Свисающий край нижней синьки спереди слева — мягкая волна с подвёрнутым
	# уголком (строки развёрнуты, чтобы лицевая сторона смотрела на +Z).
	var in_rows: Array = []
	for k in 4:
		var t := float(k) / 3.0
		var row: Array = []
		for j in 7:
			var u := float(j) / 6.0
			var hem := 0.012 * sin(u * PI)
			row.append(Vector3(
				lerpf(-0.126, -0.058, u) + 0.004 * sin(u * 5.0 + t * 2.0) * t,
				lerpf(-0.078, -0.104, t * t * 0.80 + t * 0.20) - hem * t + 0.004 * sin(u * 6.0 + 0.4) * t,
				lerpf(0.104, 0.124, clampf(t / 0.5, 0.0, 1.0)) + 0.004 * sin(u * 5.0 + t * 1.5) * t))
		row.reverse()
		in_rows.append(row)
	_cloth_strip(indigo_tool, in_rows)
	# Свисающий край верхнего льна с правого бока — поверх синьки, волной.
	var ln_rows: Array = []
	for k in 5:
		var t := float(k) / 4.0
		var row: Array = []
		for j in 7:
			var u := float(j) / 6.0
			row.append(Vector3(
				lerpf(0.112, 0.142, clampf(t / 0.45, 0.0, 1.0)) - 0.004 * t + 0.004 * sin(u * 5.0 + 1.6) * t,
				lerpf(-0.033, -0.068 - 0.016 * sin(u * PI), t * t * 0.85 + t * 0.15)
					+ 0.004 * sin(u * 6.5 + 0.8) * t,
				lerpf(-0.050, 0.020, u) + 0.004 * sin(u * 6.0 + t * 3.0) * t))
		ln_rows.append(row)
	_cloth_strip(linen_tool, ln_rows)
	# Клетка верхнего полотна: широкие кремовые полосы по утку и основе с узкой
	# красной нитью; полосы повторяют выпуклость верхнего слоя (не висят в воздухе).
	var top_rx := 0.117
	var top_rz := 0.085
	var top_cy := 0.003
	var top_ry := 0.011
	var top_basis := Basis(Vector3.UP, deg_to_rad(8.0))
	var plaid_point := func(lx: float, lz: float, lift: float) -> Vector3:
		var ax := clampf(lx / top_rx, -0.99, 0.99)
		var az := clampf(lz / top_rz, -0.99, 0.99)
		ax = ax * ax * ax * ax
		az = az * az * az * az
		var ly := top_cy + top_ry * sqrt(maxf(0.02, 1.0 - ax - az)) + lift
		return top_basis * Vector3(lx, 0.0, lz) + Vector3(0.0, ly, 0.0)
	for zc: float in [-0.022, 0.018, 0.056]:
		var rows_c: Array = []
		var rows_r: Array = []
		for i in 11:
			var x := lerpf(-0.098, 0.098, float(i) / 10.0)
			rows_c.append([plaid_point.call(x, zc - 0.009, 0.0008), plaid_point.call(x, zc + 0.009, 0.0008)])
			rows_r.append([plaid_point.call(x, zc - 0.0028, 0.0012), plaid_point.call(x, zc + 0.0028, 0.0012)])
		_cloth_strip(plaid_line_tool, rows_c)
		_cloth_strip(red_tool, rows_r)
	for xc: float in [-0.090, -0.030, 0.030, 0.090]:
		var rows_c: Array = []
		var rows_r: Array = []
		for i in 11:
			var z := lerpf(-0.030, 0.078, float(i) / 10.0)
			rows_c.append([plaid_point.call(xc + 0.009, z, 0.0008), plaid_point.call(xc - 0.009, z, 0.0008)])
			rows_r.append([plaid_point.call(xc + 0.0028, z, 0.0012), plaid_point.call(xc - 0.0028, z, 0.0012)])
		_cloth_strip(plaid_line_tool, rows_c)
		_cloth_strip(red_tool, rows_r)
	# Мягкие заломы на клетчатом полотне: невысокие валики-складки по плоской части.
	for wspec: Array in [[0.040, 0.040, 0.024, 0.0050, 0.40], [-0.050, 0.032, 0.020, 0.0046, 0.55],
			[0.072, -0.002, 0.017, 0.0042, -0.20]]:
		_add_ellipsoid(plaid_tool, plaid_point.call(float(wspec[0]), float(wspec[1]), 0.0006),
			Vector3(float(wspec[2]), 0.0034, float(wspec[3])), 8, 3,
			top_basis * Basis(Vector3.UP, float(wspec[4])))
	# Свисающий край клетчатого полотна с переднего правого угла — через край
	# стопки, волной, с округлым низом; строки развёрнуты лицом на +Z.
	var pr_rows: Array = []
	for k in 6:
		var t := float(k) / 5.0
		var s_t := t * t * 0.80 + t * 0.20
		var row: Array = []
		for j in 7:
			var u := float(j) / 6.0
			var lx := lerpf(0.046, 0.106, u)
			var q := clampf(lx / top_rx, -0.99, 0.99)
			var qz := clampf(0.068 / top_rz, -0.99, 0.99)
			q = q * q * q * q
			qz = qz * qz * qz * qz
			var y0 := top_cy + top_ry * sqrt(maxf(0.05, 1.0 - q - qz)) + 0.002
			var hem := 0.016 * pow(2.0 * u - 1.0, 2.0)
			row.append(Vector3(
				lx * (1.0 - 0.09 * t) + 0.005 * sin(t * 5.5 + u * 3.0) * t,
				lerpf(y0, -0.040 - hem, s_t) + 0.005 * sin(u * 5.0 + 0.6) * t,
				lerpf(0.068, 0.094, clampf(t / 0.45, 0.0, 1.0)) + 0.006 * sin(u * 6.0 + t * 2.2) * t))
		row.reverse()
		pr_rows.append(row)
	_cloth_strip(plaid_tool, pr_rows)
	# Рулон сдвинут к заднему краю и чуть уменьшен, чтобы шотландка читалась
	# шире; ось вдоль X с лёгким рысканием, сечение чуть сплюснуто.
	var roll_at := Vector3(0.012, 0.0500, -0.060)
	var roll_basis := Basis(Vector3.UP, deg_to_rad(-7.0)) * Basis(Vector3.BACK, -PI * 0.5) \
		* Basis.from_scale(Vector3(0.88, 1.0, 0.95))
	var roll_half := 0.090
	_lathe_tris(roll_tool, [
		Vector2(0.0280, -roll_half), Vector2(0.0405, -roll_half + 0.0010),
		Vector2(0.0455, -roll_half + 0.0090), Vector2(0.0470, -roll_half + 0.0420),
		Vector2(0.0478, 0.0), Vector2(0.0470, roll_half - 0.0420),
		Vector2(0.0455, roll_half - 0.0090), Vector2(0.0405, roll_half - 0.0010),
		Vector2(0.0280, roll_half)], 16, 0.0, roll_basis, roll_at)
	# Тканые полоски у кромок рулона: красная с синей нитью.
	for bspec: Array in [[0.0700, 0.0065, 0], [0.0550, 0.0030, 1],
			[-0.0550, 0.0030, 1], [-0.0700, 0.0065, 0]]:
		var by: float = bspec[0]
		var bh: float = bspec[1]
		var br := _cloth_roll_r(absf(by)) + 0.0010
		_lathe_tris(blue_tool if int(bspec[2]) == 1 else red_tool,
			[Vector2(br, by - bh), Vector2(br, by + bh)], 16, 0.0, roll_basis, roll_at)
	# Торцы рулона: спиральный срез ткани с витками.
	var end_profile: Array = [
		Vector2(0.0280, 0.0000), Vector2(0.0280, 0.0012), Vector2(0.0220, 0.0016),
		Vector2(0.0180, 0.0000), Vector2(0.0124, 0.0016), Vector2(0.0084, 0.0000),
		Vector2(0.0000, 0.0012),
	]
	_lathe_tris(end_tool, end_profile, 10, 0.0, roll_basis,
		roll_at + roll_basis * Vector3(0.0, roll_half, 0.0))
	_lathe_tris(end_tool, end_profile, 10, 0.0, roll_basis * Basis(Vector3.RIGHT, PI),
		roll_at - roll_basis * Vector3(0.0, roll_half, 0.0))
	# Бечёвка-перевязь вокруг рулона, узел и бант на верхнем переде.
	var roll_axis := (roll_basis * Vector3(0.0, 1.0, 0.0)).normalized()
	var roll_up := -(roll_basis * Vector3(1.0, 0.0, 0.0)).normalized()
	var roll_front := (roll_basis * Vector3(0.0, 0.0, 1.0)).normalized()
	var ring_at := roll_at + roll_axis * (-0.030)
	var ring_pts: Array = []
	for k in 12:
		var a := TAU * float(k) / 12.0
		ring_pts.append(ring_at + roll_up * (0.0442 * cos(a)) + roll_front * (0.0475 * sin(a)))
	_rope_tube(twine_tool, ring_pts, 0.0034, 5, true, 2)
	var bow_a := 0.80
	var bow_out := (roll_up * cos(bow_a) + roll_front * sin(bow_a)).normalized()
	var bow_t := (roll_front * (cos(bow_a) * 0.0475) - roll_up * (sin(bow_a) * 0.0442)).normalized()
	var knot := ring_at + roll_up * (0.0442 * cos(bow_a)) + roll_front * (0.0475 * sin(bow_a)) \
		+ bow_out * 0.0028
	_add_ellipsoid(twine_tool, knot, Vector3(0.0068, 0.0062, 0.0068), 8, 3)
	for side: float in [-1.0, 1.0]:
		_bow_loop(twine_tool, knot + roll_axis * (side * 0.0105) + bow_out * 0.0012, roll_axis,
			bow_t, bow_out, 0.0115, 0.0075, 0.0032)
		_ribbon(twine_tool, [knot + bow_out * 0.0020 + roll_axis * (side * 0.0030),
			knot + bow_out * 0.0050 + roll_axis * (side * 0.0072) + Vector3.DOWN * 0.015,
			knot + bow_out * 0.0078 + roll_axis * (side * 0.0112) + Vector3.DOWN * 0.030],
			roll_axis, 0.0034)
	# Полотнище сходит с рулона на клетчатое полотно и свисает с переда волной
	# с красной каймой и бахромой; идёт левее центра, чтобы не закрывать клетку.
	var path := [
		[-0.0600, 0.0925], [-0.0430, 0.0905], [-0.0270, 0.0820], [-0.0175, 0.0680],
		[-0.0135, 0.0530], [-0.0020, 0.0340], [0.0080, 0.0200], [0.0220, 0.0155],
		[0.0420, 0.0145], [0.0620, 0.0115], [0.0800, 0.0100], [0.0920, 0.0030],
		[0.1000, -0.0120], [0.1055, -0.0300], [0.1095, -0.0500],
	]
	var yaw6 := Basis(Vector3.UP, deg_to_rad(-6.0))
	var cols := 8
	var flap_rows: Array = []
	for k in path.size():
		var pz: float = path[k][0]
		var py: float = path[k][1]
		var hang := clampf(float(k - 10) / 4.0, 0.0, 1.0)
		var row: Array = []
		for j in cols:
			var t := float(j) / float(cols - 1)
			var wave := sin(t * 5.6 + float(k) * 0.42 + 0.6)
			var z := pz + hang * (0.0050 * sin(t * 6.8 + 0.4) + 0.0022 * wave)
			var y := py + hang * (0.0045 * sin(t * 7.2 + 1.1) - 0.0020 * wave) \
				+ 0.0012 * wave * (1.0 - hang)
			row.append(yaw6 * Vector3(lerpf(-0.086, -0.036, t), y, z))
		flap_rows.append(row)
	_cloth_strip(flap_tool, flap_rows)
	# Красная кайма по нижнему краю и бахрома из льняных нитей.
	var hem_rows: Array = []
	for k in [13, 14]:
		var hr: Array = []
		for p: Vector3 in flap_rows[k]:
			hr.append(p + Vector3(0.0, -0.0012, 0.0010))
		hem_rows.append(hr)
	_cloth_strip(red_tool, hem_rows)
	for j in 12:
		var fi := float(j) / 11.0 * float(cols - 1)
		var i0 := mini(int(fi), cols - 2)
		var hp: Vector3 = (flap_rows[14][i0] as Vector3).lerp(flap_rows[14][i0 + 1], fi - float(i0))
		_add_ellipsoid(fringe_tool, hp + Vector3(0.0005 * sin(float(j) * 2.1), -0.0085, 0.0012),
			Vector3(0.0018, 0.0095, 0.0018), 4, 2)
	_finish_part(root, indigo_tool, indigo, 0.95).name = "ClothIndigo"
	_finish_part(root, linen_tool, linen, 0.95).name = "ClothLinen"
	_finish_part(root, plaid_tool, plaid_base, 0.95).name = "ClothPlaid"
	_finish_part(root, plaid_line_tool, plaid_line, 0.95, 0.0, true).name = "ClothPlaidLine"
	_finish_part(root, flap_tool, roll_col, 0.95, 0.0, true).name = "ClothFlap"
	_finish_part(root, red_tool, red, 0.95, 0.0, true).name = "ClothRed"
	_finish_part(root, blue_tool, blue, 0.95, 0.0, true).name = "ClothBlue"
	_finish_part(root, roll_tool, roll_col, 0.95).name = "ClothRoll"
	_finish_part(root, end_tool, ends, 0.95).name = "ClothRollEnds"
	_finish_part(root, twine_tool, twine, 0.95, 0.0, true).name = "ClothTwine"
	_finish_part(root, fringe_tool, fringe, 0.95).name = "ClothFringe"


## Полоса-лента ткани по сетке строк (строка — поперечный срез из точек): нормали
## по центральным разностям, двусторонний материал скрывает отсутствие толщины.
static func _cloth_strip(tool: SurfaceTool, rows: Array) -> void:
	var nr := rows.size()
	var nc: int = (rows[0] as Array).size()
	var nrm: Array = []
	for k in nr:
		var nrow: Array = []
		var ku := mini(k + 1, nr - 1)
		var kd := maxi(k - 1, 0)
		for j in nc:
			var jl := maxi(j - 1, 0)
			var jr := mini(j + 1, nc - 1)
			var along: Vector3 = (rows[ku][j] as Vector3) - (rows[kd][j] as Vector3)
			var across: Vector3 = (rows[k][jr] as Vector3) - (rows[k][jl] as Vector3)
			var n := across.cross(along)
			nrow.append(n.normalized() if n.length_squared() > 1e-12 else Vector3.UP)
		nrm.append(nrow)
	for k in nr - 1:
		for j in nc - 1:
			var p00: Vector3 = rows[k][j]
			var p01: Vector3 = rows[k][j + 1]
			var p10: Vector3 = rows[k + 1][j]
			var p11: Vector3 = rows[k + 1][j + 1]
			_tri(tool, p00, p01, p11, nrm[k][j], nrm[k][j + 1], nrm[k + 1][j + 1])
			_tri(tool, p00, p11, p10, nrm[k][j], nrm[k + 1][j + 1], nrm[k + 1][j])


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


## Мешок (семена/зерно/сухари/мука/удобрение): мешковина — мягкое пузатое тело
## с продольными складками и плоским дном, перехват-завязка с бечёвкой, узлом и
## двумя хвостами, над перехватом — присборенный раскрытый верх; на боку
## светлая заплата со штопкой и тёмный штамп-клеймо.
## Низ на y = -0.135, верх +0.135 — в коллайдере 0.24 x 0.27 x 0.22.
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
			bag = Color(0.56, 0.47, 0.31)
			tie = Color(0.37, 0.30, 0.19)
		"dried_malt":
			bag = Color(0.50, 0.37, 0.22)
			tie = Color(0.32, 0.24, 0.15)
		"smoked_malt":
			bag = Color(0.31, 0.26, 0.22)
			tie = Color(0.23, 0.19, 0.16)
	# Тело: плоское дно -> пузо -> плечи -> перехват под бечёвку. Продольные
	# складки мешковины — волнистость лата (глубже на пузе, сходят к дну и горлу).
	var body_tool := SurfaceTool.new()
	body_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_fluted_lathe(body_tool, [
		Vector2(0.0000, -0.1350), Vector2(0.0600, -0.1350), Vector2(0.0980, -0.1250),
		Vector2(0.1085, -0.0950), Vector2(0.1085, -0.0420), Vector2(0.0960, 0.0060),
		Vector2(0.0690, 0.0500), Vector2(0.0360, 0.0810)], 14, 0.0, 5, 0.12,
		[0.0, 0.0, 0.3, 0.8, 1.0, 0.9, 0.7, 0.35])
	_finish_part(root, body_tool, bag, 0.96).name = "SackBody"

	# Присборенный верх над завязкой: «юбка»-раструб с мягкими складками и
	# подвёрнутым краем; внутрь уходит тёмное горло (не дыра в фон).
	var ruffle_tool := SurfaceTool.new()
	ruffle_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_fluted_lathe(ruffle_tool, [
		Vector2(0.0360, 0.0810), Vector2(0.0430, 0.0920), Vector2(0.0530, 0.1060),
		Vector2(0.0592, 0.1190), Vector2(0.0578, 0.1290), Vector2(0.0500, 0.1345),
		Vector2(0.0410, 0.1332), Vector2(0.0340, 0.1260)], 24, 0.45, 8, 0.10,
		[0.15, 0.6, 1.0, 1.0, 1.0, 0.9, 0.7, 0.5])
	_finish_part(root, ruffle_tool, bag.lightened(0.05), 0.96).name = "SackMouth"
	var throat_tool := SurfaceTool.new()
	throat_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_fluted_lathe(throat_tool, [
		Vector2(0.0340, 0.1260), Vector2(0.0290, 0.1100), Vector2(0.0000, 0.0920)],
		24, 0.45, 8, 0.10, [0.5, 0.5, 0.0])
	_finish_part(root, throat_tool, Color(0.26, 0.21, 0.15), 0.96, 0.0, true).name = "SackThroat"

	# Бечёвка: два витка на перехвате, узел-бантик (две петли) и два хвоста.
	var tie_tool := SurfaceTool.new()
	tie_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(tie_tool, _ring_profile(0.0392, 0.0044, 0.0800, 5), 14, 0.0, Basis.IDENTITY,
		Vector3.ZERO, true)
	_lathe_tris(tie_tool, _ring_profile(0.0408, 0.0038, 0.0868, 5), 14, 0.0, Basis.IDENTITY,
		Vector3.ZERO, true)
	_add_ellipsoid(tie_tool, Vector3(0.004, 0.0815, 0.0442), Vector3(0.0086, 0.0092, 0.0070), 8, 4)
	_rope_ring(tie_tool, Vector3(0.0182, 0.0838, 0.0492), 0.0090, 0.0028,
		Vector3(76.0, 24.0, 0.0), 0, 8, 4, 0.0)
	_rope_ring(tie_tool, Vector3(-0.0098, 0.0830, 0.0488), 0.0080, 0.0026,
		Vector3(70.0, -38.0, 12.0), 0, 8, 4, 0.0)
	_tube_tris(tie_tool, [
		Vector3(0.006, 0.0780, 0.0450), Vector3(0.015, 0.0580, 0.0700),
		Vector3(0.023, 0.0320, 0.0880), Vector3(0.021, 0.0040, 0.0970),
		Vector3(0.012, -0.0240, 0.1050)], 0.0030, 5)
	_tube_tris(tie_tool, [
		Vector3(0.000, 0.0780, 0.0450), Vector3(-0.010, 0.0600, 0.0690),
		Vector3(-0.021, 0.0340, 0.0880), Vector3(-0.027, 0.0080, 0.0990),
		Vector3(-0.025, -0.0180, 0.1060)], 0.0028, 5)
	_finish_part(root, tie_tool, tie, 0.95).name = "SackTwine"

	# Заплата со штопкой на левом боку, в ложбине складки (чуть светлее мешковины).
	var patch_tool := SurfaceTool.new()
	patch_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dir_p := Vector3(sin(-0.628), 0.0, cos(-0.628))
	var patch_basis := Basis(Vector3.UP, atan2(dir_p.x, dir_p.z))
	_add_superellipsoid(patch_tool, dir_p * 0.0965 + Vector3(0.0, -0.0580, 0.0),
		Vector3(0.0250, 0.0220, 0.0048), patch_basis, 0.42, 0.42, 12, 4)
	_finish_part(root, patch_tool, bag.lightened(0.05), 0.96).name = "SackPatch"
	var stitch_tool := SurfaceTool.new()
	stitch_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for dy: float in [-0.0170, 0.0170]:
		_add_ellipsoid(stitch_tool, dir_p * 0.1002 + Vector3(0.0, -0.0580 + dy, 0.0),
			Vector3(0.0170, 0.0016, 0.0014), 6, 2, patch_basis)
	_finish_part(root, stitch_tool, tie.darkened(0.1), 0.95).name = "SackStitches"

	# Тёмный штамп-клеймо на правом боку (без текста): плашка и две «строки».
	var stamp_tool := SurfaceTool.new()
	stamp_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dir_s := Vector3(sin(0.628), 0.0, cos(0.628))
	var stamp_basis := Basis(Vector3.UP, atan2(dir_s.x, dir_s.z))
	_add_superellipsoid(stamp_tool, dir_s * 0.0965 + Vector3(0.0, -0.0560, 0.0),
		Vector3(0.0240, 0.0150, 0.0040), stamp_basis, 0.38, 0.38, 12, 4)
	_finish_part(root, stamp_tool, Color(0.25, 0.19, 0.14), 0.95).name = "SackStamp"
	var print_tool := SurfaceTool.new()
	print_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for dy: float in [-0.0045, 0.0045]:
		_add_ellipsoid(print_tool, dir_s * 0.0998 + Vector3(0.0, -0.0560 + dy, 0.0),
			Vector3(0.0155, 0.0018, 0.0012), 6, 2, stamp_basis)
	_finish_part(root, print_tool, bag.darkened(0.08), 0.95).name = "SackPrint"

	# Швы мешка: подшитый низ (утолщённый пояс по складкам) и боковой шов-рубец
	# по гребню складки от дна до перехвата.
	var hem_tool := SurfaceTool.new()
	hem_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_fluted_lathe(hem_tool, [
		Vector2(0.0983, -0.1250), Vector2(0.1012, -0.1238), Vector2(0.1022, -0.1212),
		Vector2(0.1004, -0.1186)], 14, 0.0, 5, 0.12, [0.31, 0.33, 0.38, 0.42])
	_finish_part(root, hem_tool, bag.darkened(0.10), 0.96).name = "SackHem"
	var seam_dir := Vector3(sin(2.513), 0.0, cos(2.513))
	var seam_pts: Array = []
	for sp: Array in [[0.1000, -0.1200], [0.1085, -0.0900], [0.1085, -0.0450],
			[0.1028, -0.0200], [0.0960, 0.0060], [0.0690, 0.0500], [0.0450, 0.0740]]:
		seam_pts.append(seam_dir * float(sp[0]) + Vector3(0.0, float(sp[1]), 0.0))
	var seam_tool := SurfaceTool.new()
	seam_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube_tris(seam_tool, seam_pts, 0.0026, 4)
	_finish_part(root, seam_tool, bag.darkened(0.22), 0.95).name = "SackSeam"


## Дрожжи: спрессованный брикет в пергаментно-бумажной обёртке тёплого кремово-
## бежевого цвета (не белый): подвёрнутые концы и клапан сверху, надорванный
## уголок со светлой дрожжевой массой и крошками, приглушённый красно-коричневый
## пояс-этикетка с кремовой окантовкой, штрихами-надписью, шпагат в один оборот
## и круглая печать-пломба со знаком из трёх клеток поверх перевязки.
## Низ на y = -0.055, верх +0.049 (коллайдер 0.16 x 0.12 x 0.09).
static func _yeast_pack(root: Node3D) -> void:
	var paper := YEAST_PACK
	var paper_fold := Color(0.41, 0.35, 0.26)
	var crease := Color(0.32, 0.26, 0.18)
	var yeast := Color(0.66, 0.58, 0.42)
	var band := YEAST_BAND
	var band_dark := Color(0.25, 0.11, 0.065)
	var trim := Color(0.50, 0.43, 0.32)
	var pack_tool := SurfaceTool.new()
	pack_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fold_tool := SurfaceTool.new()
	fold_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crease_tool := SurfaceTool.new()
	crease_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var yeast_tool := SurfaceTool.new()
	yeast_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var band_tool := SurfaceTool.new()
	band_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trim_tool := SurfaceTool.new()
	trim_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stamp_tool := SurfaceTool.new()
	stamp_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Брикет: скруглённая подушечка с плоскими гранями и мягкими фасками.
	_add_superellipsoid(pack_tool, Vector3(0.0, -0.0050, 0.0), Vector3(0.0750, 0.0500, 0.0375),
		Basis.IDENTITY, 0.30, 0.30, 18, 7)
	# Подвёрнутые концы обёртки: утолщённые «язычки» на торцах и клапан сверху слева.
	_add_superellipsoid(fold_tool, Vector3(-0.0705, -0.0050, 0.0), Vector3(0.0085, 0.0450, 0.0340),
		Basis.from_euler(Vector3(0.0, 0.0, deg_to_rad(-3.0))), 0.34, 0.34, 12, 4)
	_add_superellipsoid(fold_tool, Vector3(0.0705, -0.0050, 0.0), Vector3(0.0085, 0.0450, 0.0340),
		Basis.from_euler(Vector3(0.0, 0.0, deg_to_rad(3.0))), 0.34, 0.34, 12, 4)
	_add_superellipsoid(fold_tool, Vector3(-0.0380, 0.0420, 0.0), Vector3(0.0320, 0.0068, 0.0330),
		Basis.from_euler(Vector3(0.0, 0.0, deg_to_rad(-5.0))), 0.34, 0.34, 14, 4)
	# Заломы бумаги на передней грани: вертикальный справа и короткий слева внизу.
	_add_ellipsoid(crease_tool, Vector3(0.0460, 0.0260, 0.0366),
		Vector3(0.0018, 0.0120, 0.0014), 4, 2)
	_add_ellipsoid(crease_tool, Vector3(-0.0420, -0.0410, 0.0358),
		Vector3(0.0130, 0.0016, 0.0013), 4, 2)
	# Надорванный уголок внизу справа: видна светлая спрессованная масса и крошки
	# на самой грани брикета (не парят).
	_add_ellipsoid(yeast_tool, Vector3(0.0555, -0.0360, 0.0314),
		Vector3(0.0176, 0.0112, 0.0040), 12, 6)
	_add_ellipsoid(yeast_tool, Vector3(0.0300, -0.0360, 0.0368),
		Vector3(0.0028, 0.0025, 0.0025), 6, 3)
	_add_ellipsoid(yeast_tool, Vector3(0.0410, -0.0500, 0.0330),
		Vector3(0.0026, 0.0022, 0.0022), 6, 3)
	_add_ellipsoid(yeast_tool, Vector3(0.0660, -0.0500, 0.0252),
		Vector3(0.0028, 0.0024, 0.0024), 6, 3)
	# Пояс-этикетка вокруг брикета: приглушённый красно-коричневый, кремовая
	# окантовка по краям, надпись-штрихи «буквами» и круглая печать.
	_add_superellipsoid(band_tool, Vector3(0.0, -0.0080, 0.0), Vector3(0.0775, 0.0170, 0.0395),
		Basis.IDENTITY, 0.20, 0.22, 20, 5)
	for side: float in [-1.0, 1.0]:
		_add_superellipsoid(trim_tool, Vector3(0.0, -0.0080 + side * 0.0132, 0.0),
			Vector3(0.0784, 0.0018, 0.0403), Basis.IDENTITY, 0.20, 0.22, 16, 2)
	# Надпись на поясе: по три штриха-«буквы» слева и справа от печати.
	for side: float in [-1.0, 1.0]:
		for k in 3:
			var wide := (k + (0 if side > 0.0 else 1)) % 2 == 0
			_add_brick(stamp_tool, Vector3(side * (0.0265 + 0.0105 * float(k)), -0.0080,
				0.0394), Vector3(0.0052 if wide else 0.0034, 0.0076, 0.0018))
	# Перевязка: шпагат в один оборот вокруг брикета — кольцо по сечению y/z.
	var twine_tool := SurfaceTool.new()
	twine_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var twine_pts: Array = []
	var twine_radii := Vector3(0.0775, 0.0525, 0.0400)
	var twine_at := Vector3(0.0, -0.0050, 0.0)
	for i in 8:
		twine_pts.append(_super_point(PI * 0.5, -PI * 0.5 + PI * float(i) / 8.0, twine_radii,
			0.30, 0.30) + twine_at)
	for i in 8:
		twine_pts.append(_super_point(-PI * 0.5, PI * 0.5 - PI * float(i) / 8.0, twine_radii,
			0.30, 0.30) + twine_at)
	_rope_tube(twine_tool, twine_pts, 0.0017, 5, true, 0, 0.0, 0.0)
	_finish_part(root, twine_tool, Color(0.41, 0.32, 0.20), 0.95).name = "YeastTwine"
	# Печать поверх перевязки: кремовый кружок с тёмным ободком и знаком-дрожжами
	# (три почкующиеся клетки), скрепляет шпагат на передней грани.
	_add_superellipsoid(trim_tool, Vector3(0.0, -0.0080, 0.0410),
		Vector3(0.0140, 0.0140, 0.0026), Basis.IDENTITY, 0.55, 0.55, 14, 3)
	var ring_tool := SurfaceTool.new()
	ring_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(ring_tool, _ring_profile(0.0112, 0.0012, 0.0, 5), 14, 0.0,
		Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, -0.0080, 0.0426), true)
	_finish_part(root, ring_tool, band_dark, 0.9).name = "YeastSealRing"
	var dot_tool := SurfaceTool.new()
	dot_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for dot: Array in [[0.0, 0.0, 0.0024], [0.0052, 0.0044, 0.0015],
			[-0.0046, -0.0040, 0.0015]]:
		_add_ellipsoid(dot_tool, Vector3(float(dot[0]), -0.0080 + float(dot[1]), 0.0432),
			Vector3(float(dot[2]), float(dot[2]), 0.0010), 6, 2)
	_finish_part(root, dot_tool, band_dark, 0.9).name = "YeastSealMark"
	_finish_part(root, pack_tool, paper, 0.88).name = "YeastPack"
	_finish_part(root, fold_tool, paper_fold, 0.90).name = "YeastFold"
	_finish_part(root, crease_tool, crease, 0.92).name = "YeastCreases"
	_finish_part(root, yeast_tool, yeast, 0.95).name = "YeastCrumb"
	_finish_part(root, band_tool, band, 0.90).name = "YeastBand"
	_finish_part(root, trim_tool, trim, 0.88).name = "YeastTrim"
	_finish_part(root, stamp_tool, band_dark, 0.90).name = "YeastStamp"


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


## Крынка молока: обливная глиняная крынка с округлым пузом, лепным пояском и
## раструбом-венчиком с носиком, ручкой-дужкой; верх накрыт льняной тряпицей в
## сборку, перехваченной суровой нитью с бантом; по плечу — молочный потёк с
## каплей, по низу — пояски и ромбы красной обварной росписью.
## Низ на y = -0.14, верх тряпицы +0.12 (коллайдер 0.24 x 0.28 x 0.20).
static func _milk_jug(root: Node3D) -> void:
	var clay := Color(0.37, 0.225, 0.13)
	var glaze := Color(0.51, 0.38, 0.23)
	var slip := Color(0.33, 0.12, 0.085)
	var milk := Color(0.70, 0.66, 0.55)
	var linen := Color(0.40, 0.39, 0.355)
	var twine := Color(0.29, 0.21, 0.125)
	var slip_tool := SurfaceTool.new()
	slip_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Нижняя часть крынки — тёплая обожжённая глина без глазури.
	var low := SurfaceTool.new()
	low.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(low, [Vector2(0.0000, -0.1400), Vector2(0.0480, -0.1400), Vector2(0.0610, -0.1330),
		Vector2(0.0730, -0.1170), Vector2(0.0870, -0.0860), Vector2(0.0905, -0.0540),
		Vector2(0.0860, -0.0230), Vector2(0.0740, 0.0090)], 16, 0.0)
	_finish_part(root, low, clay, 0.84).name = "MilkJugClay"
	# Верх крынки — глазурь: плечи, шейка, раструб-венчик, носик и ручка-дужка.
	var up := SurfaceTool.new()
	up.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(up, [Vector2(0.0740, 0.0090), Vector2(0.0600, 0.0380), Vector2(0.0510, 0.0570),
		Vector2(0.0490, 0.0635), Vector2(0.0560, 0.0710), Vector2(0.0660, 0.0770),
		Vector2(0.0715, 0.0845), Vector2(0.0722, 0.0905), Vector2(0.0695, 0.0952),
		Vector2(0.0640, 0.0968), Vector2(0.0600, 0.0930), Vector2(0.0588, 0.0800)], 16, 0.0)
	_tube_tris(up, [Vector3(0.070, 0.034, 0.0), Vector3(0.088, 0.040, 0.0),
		Vector3(0.102, 0.050, 0.0), Vector3(0.108, 0.064, 0.0),
		Vector3(0.104, 0.078, 0.0), Vector3(0.093, 0.088, 0.0),
		Vector3(0.078, 0.090, 0.0), Vector3(0.066, 0.087, 0.0)], 0.0085, 7)
	_add_superellipsoid(up, Vector3(0.0, 0.0895, 0.0680), Vector3(0.0250, 0.0105, 0.0165),
		Basis(Vector3.RIGHT, deg_to_rad(-14.0)), 0.55, 0.60, 12, 5)
	_finish_part(root, up, glaze, 0.34).name = "MilkJug"
	# Льняная тряпица: убрана внутрь венчика, шапкой лежит над горлом, в сборке.
	var c_rows := [
		[0.0624, 0.0890, 0.00],
		[0.0606, 0.0972, 0.03],
		[0.0520, 0.1052, 0.05],
		[0.0380, 0.1116, 0.05],
		[0.0230, 0.1160, 0.03],
		[0.0090, 0.1188, 0.00],
		[0.0000, 0.1195, 0.00],
	]
	var c_tool := SurfaceTool.new()
	c_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_all: Array = []
	for k in c_rows.size():
		var rr: float = c_rows[k][0]
		var yy: float = c_rows[k][1]
		var pl: float = c_rows[k][2]
		var row: Array = []
		for j in 17:
			var a := TAU * float(j) / 16.0
			var wob := 1.0 + pl * cos(8.0 * a + 0.4)
			row.append(Vector3(sin(a) * rr * wob, yy + pl * 0.02 * cos(8.0 * a + 0.4),
				cos(a) * rr * wob))
		c_all.append(row)
	_cloth_strip(c_tool, c_all.slice(0, 3))
	_cloth_strip(c_tool, c_all.slice(3, 7))
	_cloth_strip(slip_tool, c_all.slice(2, 4))
	_finish_part(root, c_tool, linen, 0.95, 0.0, true).name = "MilkCloth"
	# Суровая нить в перехвате на шейке, узел и бант спереди-справа.
	var twine_tool := SurfaceTool.new()
	twine_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring_pts: Array = []
	for k in 14:
		var a := TAU * float(k) / 14.0
		ring_pts.append(Vector3(sin(a) * 0.0518, 0.0635, cos(a) * 0.0518))
	_rope_tube(twine_tool, ring_pts, 0.0036, 5, true, 2)
	var bow_a := -0.72
	var bow_n := Vector3(sin(bow_a), 0.0, cos(bow_a))
	var bow_t := Vector3(cos(bow_a), 0.0, -sin(bow_a))
	var knot := bow_n * 0.0556 + Vector3(0.0, 0.0635, 0.0)
	_add_ellipsoid(twine_tool, knot, Vector3(0.0064, 0.0060, 0.0064), 8, 3)
	for side: float in [-1.0, 1.0]:
		_bow_loop(twine_tool, knot + bow_n * 0.0016 + bow_t * (side * 0.0102), bow_t,
			Vector3.UP, bow_n, 0.0105, 0.0072, 0.0032)
		_ribbon(twine_tool, [knot + bow_n * 0.0022 - bow_t * (side * 0.0022) + Vector3.DOWN * 0.004,
			bow_n * 0.0582 + bow_t * (side * 0.0060) + Vector3.DOWN * 0.017,
			bow_n * 0.0642 + bow_t * (side * 0.0098) + Vector3.DOWN * 0.031], bow_t, 0.0034)
	_finish_part(root, twine_tool, twine, 0.95, 0.0, true).name = "MilkTwine"
	# Молоко: капля под носиком, потёк по плечу из-под тряпицы и капля на пузе.
	var milk_tool := SurfaceTool.new()
	milk_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_ellipsoid(milk_tool, Vector3(0.0, 0.0800, 0.0816), Vector3(0.0055, 0.0080, 0.0050), 8, 3)
	_honey_drip(milk_tool, 0.06, 0.0360, 0.0612, 0.0185, 0.0082, 0.0056, 0.46)
	_add_ellipsoid(milk_tool, Vector3(0.003, 0.0130, 0.0718), Vector3(0.0085, 0.0098, 0.0062), 8, 3)
	_finish_part(root, milk_tool, milk, 0.32).name = "MilkDrip"
	# Обварная роспись: лепной поясок на плече, два пояска и ромбы по пузу.
	_lathe_tris(slip_tool, [Vector2(0.0704, 0.0116), Vector2(0.0732, 0.0152),
		Vector2(0.0712, 0.0188), Vector2(0.0666, 0.0232)], 16, 0.0)
	_lathe_tris(slip_tool, [Vector2(0.0872, -0.0312), Vector2(0.0880, -0.0262)], 16, 0.0)
	_lathe_tris(slip_tool, [Vector2(0.0906, -0.0612), Vector2(0.0912, -0.0562)], 16, 0.0)
	for k in 8:
		var a := TAU * (float(k) + 0.5) / 8.0
		var n := Vector3(sin(a), 0.0, cos(a))
		var t := Vector3(cos(a), 0.0, -sin(a))
		_add_brick(slip_tool, n * 0.0897 + Vector3(0.0, -0.0430, 0.0), Vector3(0.0115, 0.0115, 0.0030),
			Basis(t, Vector3.UP, n) * Basis(Vector3.BACK, PI * 0.25))
	_finish_part(root, slip_tool, slip, 0.62).name = "MilkSlip"


## Точка на стенке круглого горшка: угол (рад; 0 — вперёд +Z), радиус, высота.
static func _pot_pt(angle: float, radius: float, y: float) -> Vector3:
	return Vector3(sin(angle) * radius, y, cos(angle) * radius)


## Вязкий потёк мёда по стенке: вытянутая капля-язык, прижатая к стенке горшка
## (локальный Y — вниз по стенке с наклоном наружу, Z — от стенки наружу).
static func _honey_drip(tool: SurfaceTool, angle: float, y: float, r: float,
		half_len: float, half_w: float, thick: float, slope: float = 0.30) -> void:
	var n := Vector3(sin(angle), 0.0, cos(angle))
	var t := Vector3(cos(angle), 0.0, -sin(angle))
	var down := (n * slope + Vector3.DOWN).normalized()
	_add_ellipsoid(tool, n * r + Vector3.UP * y, Vector3(half_w, half_len, thick), 8, 3,
		Basis(-t, down, n))


## Петля банта: плоское кольцо-эллипс в плоскости (e1, e2), ширина вдоль n.
static func _bow_loop(tool: SurfaceTool, center: Vector3, e1: Vector3, e2: Vector3,
		n: Vector3, r1: float, r2: float, half_w: float, steps: int = 8) -> void:
	var rows: Array = []
	for i in steps + 1:
		var a := TAU * float(i) / float(steps)
		var p := center + e1 * (r1 * cos(a)) + e2 * (r2 * sin(a))
		rows.append([p - n * half_w, p + n * half_w])
	_cloth_strip(tool, rows)


## Плоский хвостик ленты по точкам пути, ширина вдоль width_dir.
static func _ribbon(tool: SurfaceTool, points: Array, width_dir: Vector3, half_w: float) -> void:
	var rows: Array = []
	for p: Vector3 in points:
		rows.append([p - width_dir * half_w, p + width_dir * half_w])
	_cloth_strip(tool, rows)


## Горшочек мёда: обливной керамический горшок с рельефным поясом-«бусинами»,
## ручкой-дужкой и светлой глазурью по венчику; внутри янтарный мёд с бликом,
## по стенке вязкие потёки с каплей; резная деревянная мутовка с ручкой-шишкой;
## дальний край прикрыт льняной тряпицей, перехваченной суровой нитью с бантом.
## Низ на y = -0.16, верх ручки мутовки +0.145 (коллайдер 0.22 x 0.32 x 0.22).
static func _honey_pot(root: Node3D) -> void:
	var glaze := Color(0.34, 0.205, 0.105)
	var cream := Color(0.58, 0.48, 0.33)
	var honey_col := Color(0.38, 0.20, 0.04)
	var wood_lt := Color(0.60, 0.45, 0.27)
	var wood_dk := Color(0.38, 0.24, 0.125)
	var cloth_col := Color(0.27, 0.32, 0.385)
	var hem_col := Color(0.42, 0.14, 0.10)
	var twine := Color(0.30, 0.22, 0.13)
	# Корпус горшка — тёмная обливная глина (блик по пузу).
	var pot := SurfaceTool.new()
	pot.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(pot, [Vector2(0.0000, -0.1600), Vector2(0.0500, -0.1600), Vector2(0.0610, -0.1520),
		Vector2(0.0890, -0.1260), Vector2(0.1000, -0.0880), Vector2(0.1000, -0.0500),
		Vector2(0.0920, -0.0180), Vector2(0.0800, 0.0050), Vector2(0.0790, 0.0125)], 16, 0.0)
	_finish_part(root, pot, glaze, 0.30).name = "HoneyPot"
	# Венчик, внутренняя стенка и ручка-дужка — светлая глазурь.
	var rim := SurfaceTool.new()
	rim.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(rim, [Vector2(0.0790, 0.0125), Vector2(0.0830, 0.0190), Vector2(0.0910, 0.0230),
		Vector2(0.0925, 0.0268), Vector2(0.0890, 0.0292), Vector2(0.0810, 0.0288),
		Vector2(0.0760, 0.0240), Vector2(0.0730, 0.0100), Vector2(0.0725, -0.0100)], 16, 0.0)
	_tube_tris(rim, [Vector3(-0.093, -0.054, 0.0), Vector3(-0.099, -0.040, 0.0),
		Vector3(-0.101, -0.021, 0.0), Vector3(-0.096, -0.004, 0.0),
		Vector3(-0.085, 0.009, 0.0), Vector3(-0.071, 0.015, 0.0)], 0.0070, 6)
	_finish_part(root, rim, cream, 0.26).name = "HoneyRim"
	# Рельефный поясок из «бусин» по пузу.
	var relief := SurfaceTool.new()
	relief.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_fluted_lathe(relief, [Vector2(0.1000, -0.0760), Vector2(0.1056, -0.0705),
		Vector2(0.1056, -0.0515), Vector2(0.1000, -0.0460)], 36, 0.15, 12, 0.032,
		[0.6, 1.0, 1.0, 0.6])
	_finish_part(root, relief, cream, 0.26).name = "HoneyRelief"
	# Мёд: гладкая поверхность с бликом, у мутовки — мениск, по стенке — потёки.
	var axis_d := Vector3(0.40, 0.90, 0.15).normalized()
	var origin := Vector3(-0.020, -0.028, 0.004)
	var head_b := Basis(Quaternion(Vector3.UP, axis_d))
	var honey := SurfaceTool.new()
	honey.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(honey, [Vector2(0.0736, -0.0090), Vector2(0.0728, 0.0010), Vector2(0.0560, 0.0028),
		Vector2(0.0300, 0.0038), Vector2(0.0, 0.0042)], 16, 0.0)
	_add_ellipsoid(honey, origin + axis_d * 0.035, Vector3(0.0165, 0.0045, 0.0165), 8, 3, head_b)
	_honey_drip(honey, deg_to_rad(-36.0), -0.004, 0.0836, 0.0230, 0.0135, 0.0074)
	_add_ellipsoid(honey, _pot_pt(deg_to_rad(-36.0), 0.0968, -0.035),
		Vector3(0.0115, 0.0145, 0.0095), 8, 3)
	_honey_drip(honey, deg_to_rad(44.0), 0.000, 0.0830, 0.0145, 0.0100, 0.0062)
	_add_ellipsoid(honey, _pot_pt(deg_to_rad(44.0), 0.0942, -0.017),
		Vector3(0.0090, 0.0110, 0.0078), 8, 3)
	_finish_part(root, honey, honey_col, 0.22).name = "HoneyFill"
	# Мутовка: резная головка в мёду (светлый бук) и ручка-шишка (тёмный орех).
	var head := SurfaceTool.new()
	head.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(head, [Vector2(0.0000, 0.0000), Vector2(0.0090, 0.0000), Vector2(0.0140, 0.0055),
		Vector2(0.0205, 0.0095), Vector2(0.0220, 0.0145), Vector2(0.0135, 0.0195),
		Vector2(0.0195, 0.0245), Vector2(0.0215, 0.0310), Vector2(0.0135, 0.0365),
		Vector2(0.0175, 0.0420), Vector2(0.0185, 0.0490), Vector2(0.0100, 0.0550),
		Vector2(0.0080, 0.0600)], 10, 0.0, head_b, origin)
	_finish_part(root, head, wood_lt, 0.58).name = "HoneyDipperHead"
	var stick := SurfaceTool.new()
	stick.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(stick, [Vector2(0.0082, 0.0580), Vector2(0.0080, 0.0900), Vector2(0.0086, 0.1200),
		Vector2(0.0096, 0.1460), Vector2(0.0078, 0.1520), Vector2(0.0078, 0.1640),
		Vector2(0.0125, 0.1700), Vector2(0.0152, 0.1780), Vector2(0.0152, 0.1880),
		Vector2(0.0120, 0.1950), Vector2(0.0070, 0.1990), Vector2(0.0, 0.2005)],
		8, 0.0, head_b, origin)
	_finish_part(root, stick, wood_dk, 0.66).name = "HoneyDipperStick"
	# Тряпица на дальнем краю горшка: лежит на борту венчика, собрана под нитью,
	# ниже — красный рюш. Внутрь горшка не заходит, мёд и мутовка открыты.
	var c_rows := [
		[0.0820, 0.0312, 0.02],
		[0.0914, 0.0300, 0.03],
		[0.0948, 0.0240, 0.04],
		[0.0936, 0.0120, 0.045],
		[0.0870, 0.0020, 0.035],
		[0.0854, -0.0015, 0.025],
		[0.0886, -0.0080, 0.04],
		[0.0972, -0.0205, 0.04],
	]
	var a0 := deg_to_rad(100.0)
	var a1 := deg_to_rad(260.0)
	var cols := 9
	var c_tool := SurfaceTool.new()
	c_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hem_tool := SurfaceTool.new()
	hem_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows_all: Array = []
	for k in c_rows.size():
		var rr: float = c_rows[k][0]
		var yy: float = c_rows[k][1]
		var pl: float = c_rows[k][2]
		var row: Array = []
		for j in cols:
			var a := lerpf(a0, a1, float(j) / float(cols - 1))
			var wob := 1.0 + pl * cos(11.0 * a + 0.7)
			row.append(Vector3(sin(a) * rr * wob, yy + pl * 0.055 * cos(11.0 * a + 0.7),
				cos(a) * rr * wob))
		rows_all.append(row)
	_cloth_strip(c_tool, rows_all.slice(0, 5))
	_finish_part(root, c_tool, cloth_col, 0.95, 0.0, true).name = "HoneyCloth"
	var hem_rows: Array = []
	for k in [5, 6, 7]:
		var hr: Array = []
		for p: Vector3 in rows_all[k]:
			hr.append(Vector3(p.x * 1.006, p.y - 0.0006, p.z * 1.006))
		hem_rows.append(hr)
	_cloth_strip(hem_tool, hem_rows)
	_finish_part(root, hem_tool, hem_col, 0.95, 0.0, true).name = "HoneyClothHem"
	# Суровая нить в перехвате, узел и бант на переде.
	var twine_tool := SurfaceTool.new()
	twine_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring_pts: Array = []
	for k in 14:
		var a := TAU * float(k) / 14.0
		ring_pts.append(Vector3(sin(a) * 0.0856, -0.0012, cos(a) * 0.0856))
	_rope_tube(twine_tool, ring_pts, 0.0036, 5, true, 2)
	var bow_a := 0.62
	var bow_n := Vector3(sin(bow_a), 0.0, cos(bow_a))
	var bow_t := Vector3(cos(bow_a), 0.0, -sin(bow_a))
	var knot := bow_n * 0.0880 + Vector3(0.0, -0.0012, 0.0)
	_add_ellipsoid(twine_tool, knot, Vector3(0.0066, 0.0062, 0.0066), 8, 3)
	for side: float in [-1.0, 1.0]:
		_bow_loop(twine_tool, knot + bow_t * (side * 0.0115) + bow_n * 0.0018, bow_t,
			Vector3.UP, bow_n, 0.0125, 0.0082, 0.0034)
		_ribbon(twine_tool, [knot + bow_n * 0.0022 - bow_t * (side * 0.0025) + Vector3.DOWN * 0.004,
			bow_n * 0.0910 + bow_t * (side * 0.0065) + Vector3.DOWN * 0.016,
			bow_n * 0.0962 + bow_t * (side * 0.0120) + Vector3.DOWN * 0.030], bow_t, 0.0036)
	_finish_part(root, twine_tool, twine, 0.95, 0.0, true).name = "HoneyTwine"


## Часть детали вращения по дуге a_from..a_to (радиус, высота — как у _lathe_tris):
## для вырезанного сектора. caps замыкает дугу двумя плоскими стенками-веером от
## оси к профилю (нормали — по касательной к дуге, наружу из сектора).
static func _arc_lathe(tool: SurfaceTool, profile: Array, segments: int, a_from: float,
		a_to: float, origin: Vector3, caps: bool) -> void:
	var count := profile.size()
	var slopes: Array[Vector2] = []
	for i in count:
		var prev: Vector2 = profile[maxi(i - 1, 0)]
		var next: Vector2 = profile[mini(i + 1, count - 1)]
		var tangent := (next - prev).normalized()
		slopes.append(Vector2(tangent.y, -tangent.x))
	for i in count - 1:
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[i + 1]
		for s in segments:
			var a0 := lerpf(a_from, a_to, float(s) / float(segments))
			var a1 := lerpf(a_from, a_to, float(s + 1) / float(segments))
			var d0 := Vector3(sin(a0), 0.0, cos(a0))
			var d1 := Vector3(sin(a1), 0.0, cos(a1))
			var n0 := (d0 * slopes[i].x + Vector3.UP * slopes[i].y).normalized()
			var n1 := (d1 * slopes[i].x + Vector3.UP * slopes[i].y).normalized()
			var n2 := (d1 * slopes[i + 1].x + Vector3.UP * slopes[i + 1].y).normalized()
			var n3 := (d0 * slopes[i + 1].x + Vector3.UP * slopes[i + 1].y).normalized()
			var v0 := origin + d0 * p.x + Vector3.UP * p.y
			var v1 := origin + d1 * p.x + Vector3.UP * p.y
			var v2 := origin + d1 * q.x + Vector3.UP * q.y
			var v3 := origin + d0 * q.x + Vector3.UP * q.y
			if p.x > 0.00001:
				_tri(tool, v0, v1, v2, n0, n1, n2)
			if q.x > 0.00001:
				_tri(tool, v0, v2, v3, n0, n2, n3)
	if not caps:
		return
	for edge in 2:
		var a := a_from if edge == 0 else a_to
		var d := Vector3(sin(a), 0.0, cos(a))
		var n := Vector3(cos(a), 0.0, -sin(a)) * (1.0 if edge == 0 else -1.0)
		for i in count - 1:
			var p: Vector2 = profile[i]
			var q: Vector2 = profile[i + 1]
			var ap := origin + Vector3.UP * p.y
			var aq := origin + Vector3.UP * q.y
			_tri(tool, ap, origin + d * p.x + Vector3.UP * p.y, origin + d * q.x + Vector3.UP * q.y, n, n, n)
			_tri(tool, ap, origin + d * q.x + Vector3.UP * q.y, aq, n, n, n)


## Круг сыра с вынутым клином: головка с тёмной восковой коркой по боку и
## светлым срезом, в вырезе — тот же клин (выдвинут на пару сантиметров, почти
## вплотную к стенкам выреза), на срезах — глазки-дырки, рядом крошки.
## Низ на y = -0.08, верх +0.022 (коллайдер 0.30 x 0.16 x 0.24).
static func _cheese_wheel(root: Node3D) -> void:
	var radius := 0.108
	var bottom := -0.080
	var top := 0.022
	var notch := deg_to_rad(27.0)
	var wheel_at := Vector3(-0.034, 0.0, -0.014)
	var wheel_profile: Array = [
		Vector2(0.0, bottom), Vector2(radius * 0.94, bottom), Vector2(radius, bottom + 0.010),
		Vector2(radius * 1.01, (bottom + top) * 0.5), Vector2(radius, top - 0.010),
		Vector2(radius * 0.94, top), Vector2(0.0, top),
	]
	var paste_tool := SurfaceTool.new()
	paste_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_arc_lathe(paste_tool, wheel_profile, 20, PI * 0.5 + notch, PI * 0.5 - notch + TAU,
		wheel_at, true)
	_finish_part(root, paste_tool, CHEESE_PASTE, 0.78).name = "CheeseWheel"

	# Клин из выреза: тот же сектор, выдвинут наружу вдоль оси выреза (щель ~5 мм).
	var wedge_r := 0.102
	var wedge_at := wheel_at + Vector3(0.013, 0.0, 0.0)
	var wedge_top := top - 0.002
	var wedge_half := deg_to_rad(25.5)
	var wedge_profile: Array = [
		Vector2(0.0, bottom + 0.002), Vector2(wedge_r * 0.94, bottom + 0.002),
		Vector2(wedge_r, bottom + 0.011), Vector2(wedge_r, wedge_top - 0.009),
		Vector2(wedge_r * 0.94, wedge_top), Vector2(0.0, wedge_top),
	]
	var wedge_tool := SurfaceTool.new()
	wedge_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_arc_lathe(wedge_tool, wedge_profile, 6, PI * 0.5 - wedge_half, PI * 0.5 + wedge_half,
		wedge_at, true)
	_finish_part(root, wedge_tool, CHEESE_CUT, 0.78).name = "CheeseWedge"

	# Восковая корка: тёмный ободок по всему боку головки (с фасками) и по дуге
	# клина, чуть выпуклый — верх и низ остаются светлым срезом.
	var rind_tool := SurfaceTool.new()
	rind_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rind_profile: Array = [
		Vector2(radius * 0.955, bottom + 0.0015), Vector2(radius + 0.0012, bottom + 0.010),
		Vector2(radius + 0.0018, (bottom + top) * 0.5),
		Vector2(radius + 0.0012, top - 0.010), Vector2(radius * 0.955, top - 0.0015),
	]
	_arc_lathe(rind_tool, rind_profile, 20, PI * 0.5 + notch, PI * 0.5 - notch + TAU,
		wheel_at, false)
	var wedge_rind: Array = [
		Vector2(wedge_r * 0.955, bottom + 0.0035), Vector2(wedge_r + 0.0014, bottom + 0.011),
		Vector2(wedge_r + 0.0018, (bottom + wedge_top) * 0.5),
		Vector2(wedge_r + 0.0014, wedge_top - 0.009), Vector2(wedge_r * 0.955, wedge_top - 0.0015),
	]
	_arc_lathe(rind_tool, wedge_rind, 6, PI * 0.5 - wedge_half, PI * 0.5 + wedge_half,
		wedge_at, false)
	_finish_part(root, rind_tool, CHEESE_RIND, 0.82).name = "CheeseRind"

	# Глазки-дырки: тёмные овальные впадинки на срезе клина и на верхушке головки.
	var hole_tool := SurfaceTool.new()
	hole_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for h: Array in [[0.052, 9.0, 0.0080], [0.072, -13.0, 0.0068], [0.036, -5.0, 0.0060],
			[0.062, 26.0, 0.0052]]:
		var ha := PI * 0.5 + deg_to_rad(float(h[1]))
		_add_ellipsoid(hole_tool, wedge_at + Vector3(sin(ha) * float(h[0]), wedge_top + 0.0004, cos(ha) * float(h[0])),
			Vector3(float(h[2]), 0.0010, float(h[2]) * 0.82), 8, 2)
	for h: Array in [[0.062, 150.0, 0.0090], [0.038, 205.0, 0.0072], [0.070, 118.0, 0.0060]]:
		var ha := deg_to_rad(float(h[1]))
		_add_ellipsoid(hole_tool, wheel_at + Vector3(sin(ha) * float(h[0]), top + 0.0004, cos(ha) * float(h[0])),
			Vector3(float(h[2]), 0.0010, float(h[2]) * 0.82), 8, 2)
	_finish_part(root, hole_tool, Color(0.60, 0.44, 0.19), 0.85).name = "CheeseHoles"

	# Крошки у выреза.
	var crumb_tool := SurfaceTool.new()
	crumb_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_ellipsoid(crumb_tool, Vector3(0.092, bottom + 0.0050, 0.038), Vector3(0.008, 0.0050, 0.0065), 6, 2)
	_add_ellipsoid(crumb_tool, Vector3(0.097, bottom + 0.0035, -0.070), Vector3(0.005, 0.0035, 0.0055), 6, 2)
	_finish_part(root, crumb_tool, CHEESE_PASTE, 0.85).name = "CheeseCrumbs"


## Отросток корня по ломаной из 1–2 отрезков: капсула на каждый отрезок и
## округлое «колено» в изгибе. Возвращает [кончик, направление кончика].
static func _ginger_finger(tool: SurfaceTool, points: Array, radius: float) -> Array:
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var dir := (b - a).normalized()
		_add_ellipsoid(tool, (a + b) * 0.5,
			Vector3(a.distance_to(b) * 0.5 + radius * 0.30, radius, radius), 8, 3,
			Basis(Quaternion(Vector3.RIGHT, dir)))
		if i > 0:
			_add_ellipsoid(tool, a, Vector3(radius * 0.88, radius, radius), 6, 2,
				Basis(Quaternion(Vector3.RIGHT, dir)))
	var tip: Vector3 = points[points.size() - 1]
	var prev: Vector3 = points[points.size() - 2]
	var tip_dir: Vector3 = (tip - prev).normalized()
	return [tip + tip_dir * radius * 0.30, tip_dir]


## Кольцевая бороздка-перехват поперёк отростка: тёмный узкий поясок, чуть
## выступающий над кожицей (читается как узел корня).
static func _ginger_groove(tool: SurfaceTool, center: Vector3, dir: Vector3, radius: float) -> void:
	_add_ellipsoid(tool, center, Vector3(radius * 0.22, radius * 1.045, radius * 1.045), 7, 2,
		Basis(Quaternion(Vector3.RIGHT, dir)))


## Корень имбиря: вытянутое корневище-«ладонь» с изломом и отростки, разнесённые
## по X/Y/Z: один вверх-назад с ростком, один вбок-вперёд, боковые и нижние;
## поперёк — бороздки-перехваты (тёмные узлы), на кончиках тёплые срезы, сверху
## бугорки-почки. Низ на y ≈ -0.058, верх ~ +0.056 (коллайдер 0.22 x 0.12 x 0.16).
static func _ginger_root(root: Node3D) -> void:
	var skin := SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := SurfaceTool.new()
	dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pink := SurfaceTool.new()
	pink.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cut := SurfaceTool.new()
	cut.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Корневище-«ладонь»: два отрезка с изломом, вытянуто вдоль X и чуть дугой.
	var core := [Vector3(-0.048, -0.030, -0.020), Vector3(-0.006, -0.024, -0.008),
		Vector3(0.040, -0.028, 0.010)]
	_ginger_finger(skin, core, 0.025)
	_ginger_groove(dark, (core[0] as Vector3).lerp(core[1], 0.45), (core[1] - core[0]).normalized(), 0.025)
	_ginger_groove(dark, (core[1] as Vector3).lerp(core[2], 0.55), (core[2] - core[1]).normalized(), 0.025)
	# Отростки: [точки ломаной, радиус, метка: 0 — гладкий, 1 — срез, 2 — росток].
	var fingers := [
		# левый задний палец с тёплым срезом
		[[Vector3(-0.034, -0.028, -0.012), Vector3(-0.070, -0.040, -0.030), Vector3(-0.088, -0.034, -0.014)], 0.018, 1],
		# палец вбок-вперёд и вверх, срез на конце
		[[Vector3(-0.018, -0.026, 0.000), Vector3(-0.044, -0.012, 0.038), Vector3(-0.030, -0.004, 0.062)], 0.017, 1],
		# палец вверх-назад с розовым ростком
		[[Vector3(0.020, -0.024, 0.002), Vector3(0.038, 0.004, -0.024), Vector3(0.054, 0.033, -0.044)], 0.018, 2],
		# правый прямой палец со срезом
		[[Vector3(0.028, -0.028, 0.000), Vector3(0.088, -0.036, -0.012)], 0.017, 1],
		# нижний передний палец вбок-вперёд
		[[Vector3(0.006, -0.028, 0.012), Vector3(0.030, -0.038, 0.036), Vector3(0.048, -0.042, 0.056)], 0.015, 0],
		# короткий нижний задний отросток
		[[Vector3(-0.008, -0.034, -0.010), Vector3(-0.020, -0.042, -0.046)], 0.014, 0],
	]
	for i in fingers.size():
		var f: Array = fingers[i]
		var pts: Array = f[0]
		var r: float = f[1]
		var res := _ginger_finger(skin, pts, r)
		var tip: Vector3 = res[0]
		var tip_dir: Vector3 = res[1]
		# Бороздки-перехваты: на изогнутых — на конце излома, на прямых — у основания.
		if pts.size() > 2:
			_ginger_groove(dark, (pts[1] as Vector3).lerp(pts[2], 0.42),
				((pts[2] as Vector3) - (pts[1] as Vector3)).normalized(), r)
		elif i <= 4:
			_ginger_groove(dark, (pts[0] as Vector3).lerp(pts[1], 0.42),
				((pts[1] as Vector3) - (pts[0] as Vector3)).normalized(), r)
		var tip_axis := Basis(Quaternion(Vector3.RIGHT, tip_dir))
		match int(f[2]):
			1:
				# Срез: плоская тёплая «пятачка» на конце, вровень с округлостью отростка.
				_add_ellipsoid(cut, tip - tip_dir * (r * 0.30), Vector3(r * 0.32, r * 0.50, r * 0.50), 6, 2, tip_axis)
			2:
				_add_ellipsoid(pink, tip + tip_dir * (r * 0.02), Vector3(r * 0.36, r * 0.44, r * 0.44), 6, 2, tip_axis)
	# Бугорки-почки на корневище.
	for bud: Array in [[Vector3(-0.014, -0.004, 0.006), 0.0085], [Vector3(0.016, -0.006, -0.002), 0.008],
			[Vector3(-0.042, -0.008, -0.016), 0.007]]:
		_add_ellipsoid(skin, bud[0], Vector3(float(bud[1]) * 0.85, float(bud[1]) * 1.25, float(bud[1])), 6, 2)
	_finish_part(root, skin, GINGER_SKIN, 0.86).name = "GingerRoot"
	_finish_part(root, dark, GINGER_SKIN.darkened(0.58), 0.92).name = "GingerCreases"
	_finish_part(root, pink, GINGER_TIP, 0.84).name = "GingerTip"
	_finish_part(root, cut, GINGER_CUT, 0.82).name = "GingerCut"


## Радиус дубовой клёпки кеги на расстоянии ax от середины — по нему садятся
## обручи, этикетка и кран, чтобы детали повторяли пузо бочки.
static func _keg_r(ax: float) -> float:
	var pts := [[0.0, 0.1495], [0.058, 0.1431], [0.115, 0.1293], [0.166, 0.1102], [0.176, 0.0954]]
	for i in pts.size() - 1:
		var a: Array = pts[i]
		var b: Array = pts[i + 1]
		if ax <= float(b[0]):
			var span := float(b[0]) - float(a[0])
			return lerpf(float(a[1]), float(b[1]), clampf((ax - float(a[0])) / span, 0.0, 1.0))
	return 0.0954


## Кега (пустая или с квасом сорта): лежачая дубовая бочка из 12 клёпок с жёлобами
## по швам, четыре кованых обруча с заклёпками, утопленные дощатые донышки, сверху
## втулка с бунгом (у пустой — открытая шпунтовая дыра), у полной — деревянный кран
## и бумажная этикетка-лента с орнаментом цвета сорта.
## Габарит 0.36 x 0.31 x 0.31 — в коллайдере 0.38 x 0.31 x 0.31.
static func _keg(root: Node3D, p_item_id: String) -> void:
	var oak := Color(0.275, 0.18, 0.098)
	var oak_head := Color(0.32, 0.21, 0.115)
	var oak_light := Color(0.40, 0.27, 0.148)
	var oak_dark := Color(0.115, 0.07, 0.04)
	var paper := Color(0.50, 0.45, 0.33)
	var iron_col := Color(0.22, 0.215, 0.21)
	var rivet_col := Color(0.34, 0.33, 0.31)
	var filled := p_item_id != "empty_keg"
	var paint := _sort_paint(p_item_id)
	var axis := Basis(Vector3.BACK, PI * 0.5)
	var staves := 12
	var groove := 0.052
	var phase := PI * 0.5
	# Клёпки: три сэмпла на доску — жёлоба по швам читаются и на свету, и в тени.
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_fluted_lathe(wood, [
		Vector2(0.0954, -0.1760), Vector2(0.1102, -0.1660), Vector2(0.1293, -0.1150),
		Vector2(0.1431, -0.0580), Vector2(0.1495, 0.0000), Vector2(0.1431, 0.0580),
		Vector2(0.1293, 0.1150), Vector2(0.1102, 0.1660), Vector2(0.0954, 0.1760),
	], staves * 3, phase, staves, groove, [0.0, 0.5, 0.9, 1.0, 1.0, 1.0, 0.9, 0.5, 0.0], axis)
	_finish_part(root, wood, oak, 0.84).name = "KegWood"
	# Донышки: чуть выпуклые, утоплены в обод; стенка обода изнутри и швы досок.
	var heads := SurfaceTool.new()
	heads.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seams := SurfaceTool.new()
	seams.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		_lathe_tris(heads, [Vector2(0.0, side * 0.1695), Vector2(0.0954, side * 0.1660)], 16, 0.0, axis)
		var wall_a := Vector2(0.0954, 0.1762) if side > 0.0 else Vector2(0.0954, -0.1660)
		var wall_b := Vector2(0.0954, 0.1660) if side > 0.0 else Vector2(0.0954, -0.1762)
		_lathe_tris(heads, [wall_a, wall_b], 16, 0.0, axis)
		for zz: float in [-0.044, 0.0, 0.044]:
			var chord := 2.0 * sqrt(0.0954 * 0.0954 - zz * zz)
			_add_brick(seams, Vector3(side * 0.1688, 0.0, zz), Vector3(0.0014, chord * 0.96, 0.0024))
	_finish_part(root, heads, oak_head, 0.86).name = "KegHeads"
	_finish_part(root, seams, oak_dark, 0.95).name = "KegHeadSeams"
	# Четыре кованых обруча (пара у ободов, пара на пузе), на каждом — заклёпки.
	var iron := SurfaceTool.new()
	iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rivets := SurfaceTool.new()
	rivets.begin(Mesh.PRIMITIVE_TRIANGLES)
	for hoop: Array in [[0.070, 0.0105], [-0.070, 0.0105], [0.140, 0.0100], [-0.140, 0.0100]]:
		var xc: float = hoop[0]
		var hw: float = hoop[1]
		var r_b := _keg_r(absf(xc + hw)) + 0.0062
		var r_a := _keg_r(absf(xc - hw)) + 0.0062
		_lathe_tris(iron, [Vector2(r_b - 0.011, -hw), Vector2(r_b, -hw + 0.0026),
			Vector2(r_a, hw - 0.0026), Vector2(r_a - 0.011, hw)], 16, 0.0, axis,
			Vector3(xc, 0.0, 0.0))
		var rr := _keg_r(absf(xc)) + 0.0058
		for k in 4:
			var th := deg_to_rad(50.0 + 90.0 * float(k))
			_add_ellipsoid(rivets, Vector3(xc + (0.0016 if k % 2 == 0 else -0.0016),
				rr * cos(th), rr * sin(th)), Vector3(0.0026, 0.0036, 0.0036), 5, 2)
	_finish_part(root, iron, iron_col, 0.46, 0.55).name = "KegHoops"
	_finish_part(root, rivets, rivet_col, 0.40, 0.60).name = "KegRivets"
	# Втулка под бунг сверху и сам бунг; у пустой кеги вместо бунга — тёмная дыра.
	var trim := SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe_tris(trim, [Vector2(0.0258, 0.1430), Vector2(0.0276, 0.1500), Vector2(0.0264, 0.1534),
		Vector2(0.0214, 0.1544), Vector2(0.0184, 0.1534), Vector2(0.0184, 0.1445)], 10, 0.0)
	if filled:
		_lathe_tris(trim, [Vector2(0.0166, 0.1446), Vector2(0.0166, 0.1520), Vector2(0.0192, 0.1530),
			Vector2(0.0192, 0.1540), Vector2(0.0150, 0.1546), Vector2(0.0, 0.1547)], 10, 0.0)
	_finish_part(root, trim, oak_light, 0.72).name = "KegBung"
	if not filled:
		var hole := SurfaceTool.new()
		hole.begin(Mesh.PRIMITIVE_TRIANGLES)
		_lathe_tris(hole, [Vector2(0.0184, 0.1530), Vector2(0.0, 0.1512)], 10, 0.0)
		_finish_part(root, hole, oak_dark, 1.0).name = "KegBungHole"
	# Деревянный кран-шпунт у полной кеги: втулка в клёпке, носик и ручка-штырь.
	if filled:
		var tap := SurfaceTool.new()
		tap.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tdir := Vector3(0.0, -0.26, 0.9657).normalized()
		var tbase := Vector3(-0.105, 0.0, 0.0) + tdir * (_keg_r(0.105) - 0.010)
		_lathe_tris(tap, [Vector2(0.0, -0.014), Vector2(0.0205, -0.014), Vector2(0.0205, 0.0035),
			Vector2(0.0180, 0.0078), Vector2(0.0122, 0.0098), Vector2(0.0122, 0.0215),
			Vector2(0.0098, 0.0290), Vector2(0.0072, 0.0332), Vector2(0.0, 0.0346)],
			10, 0.0, Basis(Quaternion(Vector3.UP, tdir)), tbase)
		var upv := (Vector3.UP - tdir * tdir.dot(Vector3.UP)).normalized()
		var peg_at := tbase + tdir * 0.0180
		_tube_tris(tap, [peg_at - upv * 0.012, peg_at + upv * 0.026], 0.0058, 6)
		_finish_part(root, tap, oak_light, 0.70).name = "KegTap"
	# Бумажная этикетка-лента по клёпкам: кремовое поле, цветные каёмки и ромбы сорта.
	if paint.a > 0.0:
		var lbl := SurfaceTool.new()
		lbl.begin(Mesh.PRIMITIVE_TRIANGLES)
		_add_fluted_lathe(lbl, [Vector2(_keg_r(0.047) + 0.0022, -0.047),
			Vector2(_keg_r(0.0) + 0.0024, 0.0), Vector2(_keg_r(0.047) + 0.0022, 0.047)],
			staves * 3, phase, staves, groove, [1.0, 1.0, 1.0], axis)
		_finish_part(root, lbl, paper, 0.92).name = "KegLabel"
		var orn := SurfaceTool.new()
		orn.begin(Mesh.PRIMITIVE_TRIANGLES)
		for xs: float in [-0.0390, 0.0390]:
			var rs := _keg_r(absf(xs)) + 0.0032
			_add_fluted_lathe(orn, [Vector2(rs, -xs - 0.0044), Vector2(rs, -xs + 0.0044)],
				staves * 3, phase, staves, groove, [1.0, 1.0], axis)
		for face: float in [1.0, -1.0]:
			for spec: Array in [[0.0, 0.0215], [-0.0265, 0.0125], [0.0265, 0.0125]]:
				var ox: float = spec[0]
				var sz: float = spec[1]
				var rz := _keg_r(absf(ox)) + 0.0022 + 0.0012
				_add_brick(orn, Vector3(ox, 0.0, face * rz), Vector3(sz, sz, 0.0034),
					Basis(Vector3.BACK, PI * 0.25))
		_finish_part(root, orn, paint, 0.78).name = "KegOrnament"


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


## Страница рукописи: тёплый пергамент с волнистыми кромками и завёрнутым нижним-
## правым уголком, шесть строк чернил из слов-плашек и буквица-инициал, сургучная
## печать с оттиском-гербом и свисающими лентами, поверх — гусиное перо. Лист
## наклонён к зрителю на 15°. Габарит ~0.21 x 0.28 x 0.09 (коллайдер 0.22 x 0.27 x 0.10).
static func _page(root: Node3D) -> void:
	var hw := 0.100
	var hh := 0.138
	var nx := 8
	var ny := 10
	var thick := 0.0025
	var tilt := deg_to_rad(-15.0)
	# Точка листа в его плоскости (u, v в -1..1): волна сильнее у кромок, кромки
	# волнистые, нижний-правый уголок (u = 1, v = -1) загнут вверх и подтянут.
	var sheet := func(u: float, v: float) -> Vector3:
		var x := u * hw + 0.0030 * sin(v * 5.5 + 0.6) * u * u
		var y := v * hh + 0.0025 * sin(u * 6.0) * v * v
		var ef := 0.25 + 0.75 * clampf((maxf(absf(u), absf(v)) - 0.45) / 0.55, 0.0, 1.0)
		var z := ef * (0.0036 * sin(u * 2.6 + v * 1.7) + 0.0024 * sin(v * 4.2 - u * 1.3))
		var t := clampf((u - 0.30) / 0.70, 0.0, 1.0) * clampf((-v - 0.35) / 0.65, 0.0, 1.0)
		var k := t * t
		return Vector3(x - 0.026 * k, y + 0.026 * k, z + 0.016 * k)
	# Точка на лицевой стороне листа в координатах (x, y) + подъём над бумагой.
	var on_page := func(x: float, y: float, lift: float) -> Vector3:
		var p: Vector3 = sheet.call(x / hw, y / hh)
		return p + Vector3(0.0, 0.0, thick + lift)
	# --- Лист: сетка фронт + тыл + кромка ---
	var pts: Array = []
	var nrm: Array = []
	for iy in ny + 1:
		var v := float(iy) / float(ny) * 2.0 - 1.0
		var row: Array = []
		for ix in nx + 1:
			row.append(sheet.call(float(ix) / float(nx) * 2.0 - 1.0, v))
		pts.append(row)
	for iy in ny + 1:
		var nrow: Array = []
		for ix in nx + 1:
			var du: Vector3 = (pts[iy][mini(ix + 1, nx)] as Vector3) - (pts[iy][maxi(ix - 1, 0)] as Vector3)
			var dv: Vector3 = (pts[mini(iy + 1, ny)][ix] as Vector3) - (pts[maxi(iy - 1, 0)][ix] as Vector3)
			nrow.append(du.cross(dv).normalized())
		nrm.append(nrow)
	var paper := SurfaceTool.new()
	paper.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paper_back := SurfaceTool.new()
	paper_back.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fz := Vector3(0.0, 0.0, thick)
	for iy in ny:
		for ix in nx:
			var p00: Vector3 = pts[iy][ix]
			var p01: Vector3 = pts[iy][ix + 1]
			var p10: Vector3 = pts[iy + 1][ix]
			var p11: Vector3 = pts[iy + 1][ix + 1]
			var n00: Vector3 = nrm[iy][ix]
			var n01: Vector3 = nrm[iy][ix + 1]
			var n10: Vector3 = nrm[iy + 1][ix]
			var n11: Vector3 = nrm[iy + 1][ix + 1]
			_tri(paper, p00 + fz, p01 + fz, p11 + fz, n00, n01, n11)
			_tri(paper, p00 + fz, p11 + fz, p10 + fz, n00, n11, n10)
			_tri(paper_back, p00 - fz, p01 - fz, p11 - fz, -n00, -n01, -n11)
			_tri(paper_back, p00 - fz, p11 - fz, p10 - fz, -n00, -n11, -n10)
	var rim: Array = []
	for ix in nx:
		rim.append(Vector2i(ix, 0))
	for iy in ny:
		rim.append(Vector2i(nx, iy))
	for ix in range(nx, 0, -1):
		rim.append(Vector2i(ix, ny))
	for iy in range(ny, 0, -1):
		rim.append(Vector2i(0, iy))
	for i in rim.size():
		var ai: Vector2i = rim[i]
		var bi: Vector2i = rim[(i + 1) % rim.size()]
		var a: Vector3 = pts[ai.y][ai.x]
		var b: Vector3 = pts[bi.y][bi.x]
		var rn := Vector3(a.x + b.x, a.y + b.y, 0.0).normalized()
		_tri(paper_back, a + fz, b + fz, b - fz, rn, rn, rn)
		_tri(paper_back, a + fz, b - fz, a - fz, rn, rn, rn)
	# --- Чернила: заголовок и шесть строк слов-плашек ---
	var ink := SurfaceTool.new()
	ink.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Vector3(0.0, 0.0, 1.0)
	var word := func(x0: float, x1: float, y: float, half: float) -> void:
		var a: Vector3 = on_page.call(x0, y + half, 0.0007)
		var b: Vector3 = on_page.call(x1, y + half, 0.0007)
		var c: Vector3 = on_page.call(x1, y - half, 0.0007)
		var d: Vector3 = on_page.call(x0, y - half, 0.0007)
		_tri(ink, a, b, c, up, up, up)
		_tri(ink, a, c, d, up, up, up)
	word.call(-0.050, -0.006, 0.094, 0.0052)
	word.call(0.002, 0.060, 0.094, 0.0050)
	var lines := [
		[0.60, [3, 1, 4, 2]], [0.90, [4, 1, 2, 3, 2]],
		[0.84, [2, 5, 1, 3]], [0.94, [3, 2, 4, 1, 3]],
		[0.74, [5, 2, 3, 1]], [0.44, [3, 2, 2]],
	]
	for li in lines.size():
		var spec: Array = lines[li]
		var widths: Array = spec[1]
		var total := 0.0
		for w: int in widths:
			total += float(w)
		var gap := 0.0058
		var usable := float(spec[0]) * 0.150 - gap * float(widths.size() - 1)
		var cursor := -0.078
		for wi in widths.size():
			var wl := usable * float(widths[wi]) / total
			word.call(cursor, cursor + wl, 0.064 - 0.0235 * float(li), 0.0042)
			cursor += wl + gap
	# Буквица-инициал: киноварный квадрат, внутри золотая вязь «В».
	var initial := SurfaceTool.new()
	initial.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_brick(initial, on_page.call(-0.080, 0.094, 0.0016), Vector3(0.032, 0.036, 0.0024))
	var gilt := SurfaceTool.new()
	gilt.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bar: Array in [
		[-0.0835, 0.0940, 0.0048, 0.0240], [-0.0835, 0.1045, 0.0096, 0.0040],
		[-0.0835, 0.0835, 0.0096, 0.0040], [-0.0772, 0.1000, 0.0130, 0.0042],
		[-0.0772, 0.0885, 0.0130, 0.0042], [-0.0716, 0.0942, 0.0044, 0.0126],
	]:
		_add_brick(gilt, on_page.call(float(bar[0]), float(bar[1]), 0.0034),
			Vector3(float(bar[2]), float(bar[3]), 0.0022))
	# --- Сургучная печать с оттиском-гербом (крест-щит и две точки) ---
	var seal_tool := SurfaceTool.new()
	seal_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seal_at: Vector3 = on_page.call(0.054, -0.086, 0.0050)
	_add_superellipsoid(seal_tool, seal_at, Vector3(0.025, 0.025, 0.0060), Basis.IDENTITY,
		0.80, 0.80, 14, 5)
	var crest := SurfaceTool.new()
	crest.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_brick(crest, seal_at + Vector3(0.0, 0.0, 0.0054), Vector3(0.0062, 0.028, 0.0034))
	_add_brick(crest, seal_at + Vector3(0.0, 0.005, 0.0054), Vector3(0.023, 0.0062, 0.0034))
	for dot_x: float in [-0.0085, 0.0085]:
		_add_ellipsoid(crest, seal_at + Vector3(dot_x, -0.0095, 0.0052),
			Vector3(0.0042, 0.0042, 0.0022), 6, 3)
	# --- Ленты из-под печати, свисают к нижней кромке листа ---
	var ribbons := SurfaceTool.new()
	ribbons.begin(Mesh.PRIMITIVE_TRIANGLES)
	for off: float in [-0.011, 0.009]:
		var rpts: Array = []
		for i in 4:
			var t := float(i) / 3.0
			rpts.append(on_page.call(0.054 + off * (1.0 + 0.7 * t), -0.094 - 0.042 * t,
				0.0020 + 0.0016 * t))
		_ribbon(ribbons, rpts, Vector3(1.0, 0.0, 0.0), 0.0068)
	# --- Гусиное перо поверх страницы: стержень-дуга и три доли опахала ---
	var nib := Vector3(-0.012, -0.126, 0.0105)
	var tip := Vector3(-0.095, -0.068, 0.0115)
	var bow := Vector3(-0.048, -0.102, 0.0150)
	var shaft_pts := [nib, nib.lerp(bow, 0.55), bow, bow.lerp(tip, 0.55), tip]
	var shaft := SurfaceTool.new()
	shaft.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube_tris(shaft, shaft_pts, 0.0021, 5)
	var vane := SurfaceTool.new()
	vane.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dir := (tip - bow).normalized()
	var side := Vector3(dir.y, -dir.x, 0.0).normalized()
	var vane_basis := Basis(side, dir, side.cross(dir))
	for petal: Array in [
		[0.70, 0.030, 0.0165, 0.000, 0.10],
		[0.42, 0.024, 0.0135, 0.004, -0.24],
		[0.92, 0.018, 0.0105, -0.002, 0.26],
	]:
		var at: Vector3 = _curve_at(shaft_pts, 0.35 + 0.65 * float(petal[0]))
		at += side * float(petal[3]) + Vector3(0.0, 0.0, 0.0012)
		_add_ellipsoid(vane, at, Vector3(float(petal[2]), float(petal[1]), 0.0016), 8, 3,
			vane_basis * Basis(Vector3.BACK, float(petal[4])))
	var parts := {
		"PagePaper": _finish_part(root, paper, Color(0.53, 0.44, 0.32), 0.93),
		"PagePaperBack": _finish_part(root, paper_back, Color(0.72, 0.61, 0.44), 0.93),
		"PageInk": _finish_part(root, ink, Color(0.13, 0.10, 0.085), 0.88),
		"PageInitial": _finish_part(root, initial, Color(0.46, 0.125, 0.095), 0.80),
		"PageInitialGilt": _finish_part(root, gilt, Color(0.80, 0.64, 0.30), 0.45, 0.25),
		"PageSeal": _finish_part(root, seal_tool, Color(0.52, 0.12, 0.10), 0.42),
		"PageCrest": _finish_part(root, crest, Color(0.36, 0.075, 0.065), 0.45),
		"PageRibbons": _finish_part(root, ribbons, Color(0.40, 0.10, 0.085), 0.85, 0.0, true),
		"PageQuill": _finish_part(root, vane, Color(0.65, 0.60, 0.50), 0.80),
		"PageQuillShaft": _finish_part(root, shaft, Color(0.40, 0.32, 0.20), 0.75),
	}
	for part_name: String in parts:
		var part: MeshInstance3D = parts[part_name]
		part.name = part_name
		part.rotation.x = tilt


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


## Стекло пустой бутылки: тёмно-оливковое, глянцевое, с лёгким металлическим
## отливом — на ярком свету даёт блик, как настоящее бутылочное стекло.
static func _glass_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.10
	material.metallic = 0.22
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
## с наклоном tilt_deg; `rounds` — целое число оборотов прядей на виток,
## поэтому шов витка не виден; `strand` — глубина ложбин между прядями.
static func _rope_ring(tool: SurfaceTool, center: Vector3, major: float, tube: float,
		tilt_deg: Vector3, rounds: int, path_segments: int, cross_segments: int,
		strand: float = 0.125) -> void:
	var tilt := Basis.from_euler(Vector3(deg_to_rad(tilt_deg.x), deg_to_rad(tilt_deg.y),
		deg_to_rad(tilt_deg.z)))
	var points: Array = []
	for i in path_segments:
		var phi := TAU * float(i) / float(path_segments)
		points.append(center + tilt * Vector3(major * cos(phi), 0.0, major * sin(phi)))
	_rope_tube(tool, points, tube, cross_segments, true, rounds, 0.0, strand)


## Кручёная верёвка по точкам: сечение — три округлые пряди (радиус ходит
## волной cos(3a)), свитые вдоль каната; рама сечения переносится вдоль
## (parallel transport), поэтому пряди не крутятся рывком на изгибах. На
## замкнутом витке фаза делает целое число оборотов `rounds` (шов скрыт), у
## открытого хвоста крутка задаётся `twist` (рад/м). strand — амплитуда
## волны прядей (0 — гладкий шнур).
static func _rope_tube(tool: SurfaceTool, points: Array, radius: float, segments: int,
		closed_loop: bool = false, rounds: int = 0, twist: float = 62.0,
		strand: float = 0.125) -> void:
	var count := points.size()
	var lengths: Array[float] = [0.0]
	for i in range(1, count):
		lengths.append(lengths[i - 1] + (points[i] as Vector3).distance_to(points[i - 1]))
	var total := lengths[count - 1]
	if closed_loop:
		total += (points[0] as Vector3).distance_to(points[count - 1])
	total = maxf(total, 0.0001)
	var rows: Array = []
	var prev_e1 := Vector3.ZERO
	for i in count:
		var prev: Vector3 = points[(i - 1 + count) % count] if closed_loop else points[maxi(i - 1, 0)]
		var next: Vector3 = points[(i + 1) % count] if closed_loop else points[mini(i + 1, count - 1)]
		var tangent := (next - prev).normalized()
		var e1: Vector3
		if i == 0:
			var ref := Vector3.UP if absf(tangent.y) < 0.85 else Vector3.RIGHT
			e1 = tangent.cross(ref).normalized()
		else:
			e1 = prev_e1 - tangent * prev_e1.dot(tangent)
			if e1.length_squared() < 0.0001:
				e1 = tangent.cross(Vector3.RIGHT)
			e1 = e1.normalized()
		prev_e1 = e1
		var e2 := tangent.cross(e1)
		var phase := TAU * float(rounds) * lengths[i] / total if closed_loop else twist * lengths[i]
		var row: Array = []
		for s in segments:
			var a := TAU * float(s) / float(segments)
			var wave := 3.0 * (a - phase)
			var rho := radius * (1.0 + strand * cos(wave))
			var drho := -radius * 3.0 * strand * sin(wave)
			var er := e1 * cos(a) + e2 * sin(a)
			var et := -e1 * sin(a) + e2 * cos(a)
			row.append([(points[i] as Vector3) + er * rho, (er * rho - et * drho).normalized()])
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
