class_name RemoteMarketInteractable
extends InteractableBase
## Удалённый рынок у дальнего края долины: станция сдачи для пикапа.
##
## Открывается с Актом IV (Story.is_remote_market_open). Сдача — только рейсом
## пикапа: [R] работает, когда кузов подогнан к маркеру (PickupTruck.deliver_to_market
## сам проверяет дистанцию). Пешком груз не сдать. Рынок берёт тот же товар, что
## и лавка, но платит надбавку за рейс (см. PickupTruck.MARKET_BONUS).
##
## Модель — простой маркер: столб и доска из двух коробок, без текстур.

## Группа для поиска рынка из пикапа. Строка совпадает с PickupTruck.REMOTE_MARKET_GROUP
## (без preload в обе стороны, чтобы не получить цикл скриптов).
const MARKET_GROUP := "remote_market"
## Позиция на дальнем краю долины: за кольцом леса (радиус ~62 > 58) и внутри
## границ движения пикапа (X ±62, Z −52…76).
const MARKET_POSITION := Vector3(-50.0, 0.0, -36.0)

const POST_COLOR := Color(0.42, 0.28, 0.16)
const BOARD_COLOR := Color(0.86, 0.79, 0.63)
const ROOF_COLOR := Color(0.33, 0.43, 0.51)


func _ready() -> void:
	super._ready()
	add_to_group(MARKET_GROUP)
	_build_visual()
	_build_collision()
	if EventBus.has_signal("state_changed"):
		EventBus.state_changed.connect(_on_state_changed)
	if EventBus.has_signal("game_loaded"):
		EventBus.game_loaded.connect(_refresh_visibility)
	_refresh_visibility()


## Пока перевал закрыт (до Акта III/IV), на поляне ничего нет: ни вывески, ни
## коллизии, ни метки на миникарте. Рынок появляется вместе с открытием
## удалённой торговли (Story.is_remote_market_open).
func _refresh_visibility() -> void:
	var open := Story.is_remote_market_open()
	visible = open
	for child in get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).set_deferred("disabled", not open)


func _on_state_changed(_topic: String) -> void:
	_refresh_visibility()


func _build_visual() -> void:
	_add_box(Vector3(0.0, 1.0, 0.0), Vector3(0.16, 2.0, 0.16), POST_COLOR)
	_add_box(Vector3(0.0, 1.9, 0.0), Vector3(1.6, 0.5, 0.08), BOARD_COLOR)
	_add_box(Vector3(0.0, 2.2, 0.0), Vector3(1.8, 0.08, 0.2), ROOF_COLOR)


func _add_box(pos: Vector3, size: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	add_child(instance)


func _build_collision() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.6, 2.2, 0.3)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 1.1, 0.0)
	add_child(collision)


## Основной [E] у рынка не назначен: вся работа идёт через [R].
func get_prompt(_player: Node) -> String:
	return ""


func get_alt_prompt(_player: Node) -> String:
	if not Story.is_remote_market_open():
		return ""
	var truck := _truck()
	if truck == null:
		return "[R] Рынок: нужен пикап"
	if int(truck.call("cargo_total")) <= 0:
		return "[R] Рынок: кузов пуст"
	return String(truck.call("market_delivery_prompt"))


## [R]: рейс на рынок. Проверка открытости и дистанции — в пикапе.
func alt_interact(_player: Node) -> void:
	if not Story.is_remote_market_open():
		EventBus.notification.emit("Рынок ещё закрыт: дорога на перевал откроется позже")
		return
	var truck := _truck()
	if truck == null:
		EventBus.notification.emit("Пешком груз не сдать: нужен пикап у рынка")
		return
	truck.call("deliver_to_market")


func _truck() -> Node:
	return get_tree().get_first_node_in_group("pickup_truck")
