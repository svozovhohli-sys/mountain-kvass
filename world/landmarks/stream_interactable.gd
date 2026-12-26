class_name StreamInteractable
extends InteractableBase
## Ручей у мостика: [E] — зачерпнуть ведро воды.
##
## Ведро — «тяжёлый» предмет, поэтому приоритет у рук: в руках оно замедляет
## ходьбу до 75% и покачивает камеру (CarryComponent). Если руки заняты —
## ведро просто уходит в инвентарь, чтобы игрок не застревал без воды.

const WATER_ITEM := "water_bucket"


func _ready() -> void:
	super._ready()
	_build_collider()


func _build_collider() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.6, 0.8, 2.0)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 0.4, 0.0)
	add_child(collision)


func get_prompt(player: Node) -> String:
	var carry := _carry(player)
	if carry != null and String(carry.get("carried_item_id")) == WATER_ITEM:
		return "В руках уже ведро воды"
	return "[E] Набрать воды"


func interact(player: Node) -> void:
	var carry := _carry(player)
	if carry == null:
		return

	if String(carry.get("carried_item_id")) == WATER_ITEM:
		EventBus.notification.emit("Ведро уже полно")
		return

	if not bool(carry.call("is_carrying")):
		if bool(carry.call("pick_up", WATER_ITEM)):
			return

	# Руки заняты: воду несём в инвентаре, без штрафа к скорости.
	WorldState.apply_intent({"action": "add_item", "item_id": WATER_ITEM, "qty": 1})
	EventBus.notification.emit("Ведро воды убрано в инвентарь")


func _carry(player: Node) -> Node:
	if player == null:
		return null
	return player.get("carry")
