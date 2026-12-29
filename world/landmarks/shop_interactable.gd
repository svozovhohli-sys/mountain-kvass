class_name ShopInteractable
extends StationInteractable
## Лавка у дороги: [E] — диалог торговли.
##
## Продаём бутылки по вилке сорта (классика 100–140 ₽, окрошечный 150–200 ₽)
## и уксус (40 ₽), покупаем расходники, гасим долг. Экономика — в ShopUi через intents.
##
## [R] у прилавка — принять груз с пикапа: если в кузове есть товар, лавка
## забирает его целиком (оптом +10% за ≥6 бутылок). Кузов и его экономика живут
## в PickupTruck; лавка только даёт точку сдачи у дороги. Пикап должен стоять
## не дальше SHOP_RANGE (плоская дистанция): иначе [R] просит подогнать машину.

## Скрипт пикапа грузим явным preload, как остальные узлы: не зависим от кэша
## class_name (в чистом клоне .godot/ пуст).
const PickupTruckScript := preload("res://entities/vehicle/pickup_truck.gd")
## Радиус сдачи: совпадает с PickupTruck.SHOP_RANGE (8.0 м, плоская дистанция).
const SHOP_RANGE := 8.0

## Точка прилавка для ItemAccess и настройки окна (долина / город).
@export var shop_point: Vector3 = ShopUi.SHOP_POINT
@export var title: String = "Лавка у дороги"
@export var mode: String = "valley"


func _build_minigame(_player: Node) -> MinigameBase:
	var ui := ShopUi.new()
	ui.name = "ShopUi"
	ui.shop_point = shop_point
	ui.title = title
	ui.mode = mode
	return ui


## Текущая цена бутылки по качеству партии (для тестов и HUD).
func price_for_current_batch() -> int:
	return ShopUi.price_for(WorldState.batch_quality)


## [R]: «Принять груз с пикапа». Пусто — груза нет или лавке нечего взять.
## Пикап далеко — подсказка просит подогнать его к лавке.
func get_alt_prompt(_player: Node) -> String:
	var truck := _truck()
	if truck == null:
		return ""
	var prompt := String(truck.call("shop_delivery_prompt"))
	if prompt.is_empty():
		return ""
	if not _truck_in_range(truck):
		# Городские лавки не зовут [R], пока пикап с грузом не в радиусе приёма.
		if mode.begins_with("city_"):
			return ""
		return "[R] Принять груз: подгоните пикап к лавке"
	return prompt


func alt_interact(_player: Node) -> void:
	var truck := _truck()
	if truck == null:
		return
	if not _truck_in_range(truck):
		EventBus.notification.emit("Подгоните пикап к лавке")
		return
	truck.call("deliver_to_shop")


## Пикап один на долину и добавляется в группу PickupTruck.TRUCK_GROUP.
func _truck() -> Node:
	return get_tree().get_first_node_in_group(PickupTruckScript.TRUCK_GROUP)


## Пикап у прилавка: плоская дистанция до точки сдачи shop_point не больше SHOP_RANGE.
## У городской лавки узел стоит у обочины, а груз принимается на дороге.
func _truck_in_range(truck: Node) -> bool:
	var node := truck as Node3D
	if node == null:
		return false
	var here := Vector2(node.global_position.x, node.global_position.z)
	var shop := Vector2(shop_point.x, shop_point.z)
	return here.distance_to(shop) <= SHOP_RANGE
