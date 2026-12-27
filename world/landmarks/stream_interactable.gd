class_name StreamInteractable
extends InteractableBase
## Ручей у мостика: [E] — зачерпнуть ведро воды.
##
## Ведро — «тяжёлый» предмет, поэтому вода набирается строго в руки: в руках
## она замедляет ходьбу до 75% и покачивает камеру (CarryComponent). Если руки
## заняты, ведро никуда не уходит (никакого невидимого инвентаря) — игрок
## получает мягкую подсказку освободить руки и набрать заново.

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
	if carry != null and bool(carry.call("is_carrying")):
		return "Освободите руки, чтобы набрать воды"
	return "[E] Набрать воды"


func interact(player: Node) -> void:
	var carry := _carry(player)
	if carry == null:
		return

	if String(carry.get("carried_item_id")) == WATER_ITEM:
		EventBus.notification.emit("Ведро уже полно")
		return

	# Вода — только в руки: занятые руки не «складывают» ведро в инвентарь.
	if bool(carry.call("is_carrying")):
		EventBus.notification.emit("Освободите руки, чтобы набрать воды")
		return

	if bool(carry.call("pick_up", WATER_ITEM)):
		return
	# pick_up не принял предмет (например, руки занял кто-то другой в тот же кадр).
	EventBus.notification.emit("Освободите руки, чтобы набрать воды")


func _carry(player: Node) -> Node:
	if player == null:
		return null
	return player.get("carry")
