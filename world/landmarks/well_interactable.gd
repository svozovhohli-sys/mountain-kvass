class_name WellInteractable
extends StreamInteractable
## Колодец во дворе у дома героя: [E] — зачерпнуть ведро воды.
##
## Вода в долине одна и та же, поэтому всю логику «ведро в руки» берём у ручья
## (StreamInteractable): руки свободны — игрок несёт ведро сам и чувствует вес
## (CarryComponent), руки заняты — мягкая подсказка освободить руки, без
## невидимого инвентаря.
## Отличие только в декорации, коллайдере и подсказке: до колодца идти
## два шага от крыльца, а до мостика — через весь двор.
##
## Узел необязателен в сцене: Valley создаёт его сам поверх модели колодца
## (`_ensure_well()`), если интерактивного колодца там ещё нет.

## Отдельная группа: по ней Valley понимает, что колодец уже подключён
## в сцене, и не ставит второй интерактивный узел на то же место.
const WELL_GROUP := "well"

## Каменное кольцо модели колодца — r = 0.65, стойки козырька — ±0.82,
## поэтому цилиндр r = 0.92 охватывает сруб целиком: луч игрока попадает
## в интерактивный колодец раньше, чем в его декорацию (WellCollision, r = 0.85).
const COLLIDER_RADIUS := 0.92
const COLLIDER_HEIGHT := 1.5
const StoryQuestsScript := preload("res://core/story_quests.gd")


func _ready() -> void:
	super._ready()
	add_to_group(WELL_GROUP)


func _build_collider() -> void:
	var shape := CylinderShape3D.new()
	shape.radius = COLLIDER_RADIUS
	shape.height = COLLIDER_HEIGHT
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	# Цилиндр растёт от земли вверх: низ утоплен в грунт, верх — над козырьком.
	collision.position = Vector3(0.0, COLLIDER_HEIGHT * 0.5, 0.0)
	add_child(collision)


func get_prompt(player: Node) -> String:
	var carry := _carry(player)
	if carry != null and String(carry.get("carried_item_id")) == WATER_ITEM:
		return "В руках уже ведро воды"
	if carry != null and bool(carry.call("is_carrying")):
		return "Освободите руки, чтобы набрать воды"
	return "[E] Набрать воды из колодца"


## [R] — почистить колодец (личный квест Степана, Акт III): 2 верёвки + 2 ткани.
func get_alt_prompt(_player: Node) -> String:
	if not StoryQuestsScript.well_clean_available():
		return ""
	return "[R] Почистить колодец — 2 верёвки, 2 ткани"


func alt_interact(_player: Node) -> void:
	if not StoryQuestsScript.well_clean_available():
		return
	var origin := global_position if is_inside_tree() else Vector3.ZERO
	var tree := get_tree() if is_inside_tree() else null
	var missing := StoryQuestsScript.missing_text(tree, origin, StoryQuestsScript.STEPAN_WELL_COST)
	var result: Dictionary = StoryQuestsScript.clean_well(tree, origin)
	if not bool(result.get("ok", false)) and String(result.get("error", "")) == "not_enough":
		EventBus.notification.emit("Для чистки колодца не хватает: %s" % missing)
