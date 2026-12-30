extends InteractableBase
## Старый грузовик с открытым капотом на лесопилке. Пока завал не разобран —
## «капот открыт, двигателя нет». После расчистки у пилорамы появляется
## двигатель-проп: [E] с двигателем в руках ставит мотор → флаг van_built,
## грузовик становится фургоном с кузовом на 48 мест (группа "van_storage",
## ItemAccess видит его кузов рядом как тачку/пикап).
## У готового фургона: [E] — погрузить предмет из рук, [R] — выгрузить всё.

const StoryScript := preload("res://core/story.gd")
const ENGINE_ITEM := "engine"
const FLAG_VAN_BUILT := "van_built"
const VAN_GROUP := "van_storage"
const MAX_ITEMS := 48

## Кузов фургона (строки item_id). Публичный — его читает ItemAccess через
## duck typing (count_of / add_item / take_item / is_full / is_built).
var items: Array[String] = []
## true, пока фургон выгружается: иначе give_near кладёт предмет обратно в него.
var _locked := false


func _ready() -> void:
	super._ready()
	add_to_group(VAN_GROUP)
	_build_collision()


func _build_collision() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(5.0, 2.3, 2.0)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 1.15, 0.0)
	add_child(collision)


func is_built() -> bool:
	return bool(WorldState.quest_flags.get(FLAG_VAN_BUILT, false))


func is_full() -> bool:
	return items.size() >= MAX_ITEMS


func count_of(item_id: String) -> int:
	var total := 0
	for id in items:
		if id == item_id:
			total += 1
	return total


func add_item(item_id: String) -> bool:
	if _locked or not is_built() or is_full() or item_id.is_empty():
		return false
	items.append(item_id)
	return true


func take_item(item_id: String) -> String:
	if not is_built():
		return ""
	var index := items.rfind(item_id)
	if index < 0:
		return ""
	items.remove_at(index)
	return item_id


func _carry() -> Node:
	return ItemAccess.get_carry(get_tree())


func get_prompt(_player: Node) -> String:
	if is_built():
		var carry := _carry()
		if carry != null and bool(carry.call("is_carrying")):
			if is_full():
				return "Фургон полон (%d/%d)" % [items.size(), MAX_ITEMS]
			return "[E] Погрузить в фургон: %s (%d/%d)" % [
				String(carry.call("get_carried_display_name")), items.size(), MAX_ITEMS]
		return "Фургон на ходу · кузов %d/%d" % [items.size(), MAX_ITEMS]
	if not bool(WorldState.quest_flags.get(StoryScript.FLAG_SAWMILL_CLEARED, false)):
		return "Старый грузовик: капот открыт, двигателя нет"
	var carry := _carry()
	if carry != null and String(carry.get("carried_item_id")) == ENGINE_ITEM:
		return "[E] Поставить двигатель в грузовик"
	return "Грузовик без двигателя — нужен мотор с лесопилки"


func get_alt_prompt(_player: Node) -> String:
	if is_built() and not items.is_empty():
		return "[R] Выгрузить из фургона (%d шт.)" % items.size()
	return ""


func interact(_player: Node) -> void:
	var carry := _carry()
	if is_built():
		if carry == null or not bool(carry.call("is_carrying")):
			return
		if is_full():
			EventBus.notification.emit("Фургон полон (%d/%d)" % [items.size(), MAX_ITEMS])
			return
		var display := String(carry.call("get_carried_display_name"))
		var held := String(carry.call("consume_carried"))
		if held.is_empty():
			return
		items.append(held)
		EventBus.notification.emit("В фургон: %s (%d/%d)" % [display, items.size(), MAX_ITEMS])
		return
	if not bool(WorldState.quest_flags.get(StoryScript.FLAG_SAWMILL_CLEARED, false)):
		EventBus.notification.emit("Старый грузовик: сначала разберите завал на лесопилке")
		return
	if carry == null or String(carry.get("carried_item_id")) != ENGINE_ITEM:
		EventBus.notification.emit("Нужен двигатель: он ждёт у пилорамы")
		return
	carry.call("consume_carried")
	WorldState.quest_flags[FLAG_VAN_BUILT] = true
	EventBus.notification.emit("Двигатель на месте — фургон на ходу! Кузов на 48 мест.")
	EventBus.state_changed.emit(FLAG_VAN_BUILT)


func alt_interact(_player: Node) -> void:
	if not is_built() or items.is_empty():
		return
	var tree := get_tree()
	if tree == null:
		return
	var moved := 0
	_locked = true
	while not items.is_empty():
		var item_id := String(items.pop_back())
		if ItemAccess.give_near(tree, global_position, item_id, 1, true) <= 0:
			items.append(item_id)
			break
		moved += 1
	_locked = false
	EventBus.notification.emit("Из фургона выгружено: %d" % moved)
