class_name ShopInteractable
extends StationInteractable
## Лавка у дороги: [E] — диалог торговли.
##
## Продаём бутылки по вилке сорта (классика 100–140 ₽, окрошечный 150–200 ₽)
## и уксус (40 ₽), покупаем расходники, гасим долг. Экономика — в ShopUi через intents.
##
## [R] у прилавка — принять груз с пикапа: если в кузове есть товар, лавка
## забирает его целиком (оптом +10% за ≥6 бутылок). Кузов и его экономика живут
## в PickupTruck; лавка только даёт точку сдачи у дороги.

## Скрипт пикапа грузим явным preload, как остальные узлы: не зависим от кэша
## class_name (в чистом клоне .godot/ пуст).
const PickupTruckScript := preload("res://entities/vehicle/pickup_truck.gd")


func _build_minigame(_player: Node) -> MinigameBase:
	var ui := ShopUi.new()
	ui.name = "ShopUi"
	return ui


## Текущая цена бутылки по качеству партии (для тестов и HUD).
func price_for_current_batch() -> int:
	return ShopUi.price_for(WorldState.batch_quality)


## [R]: «Принять груз с пикапа». Пусто — груза нет или лавке нечего взять.
func get_alt_prompt(_player: Node) -> String:
	var truck := _truck()
	if truck == null:
		return ""
	return String(truck.call("shop_delivery_prompt"))


func alt_interact(_player: Node) -> void:
	var truck := _truck()
	if truck == null:
		return
	truck.call("deliver_to_shop")


## Пикап один на долину и добавляется в группу PickupTruck.TRUCK_GROUP.
func _truck() -> Node:
	return get_tree().get_first_node_in_group(PickupTruckScript.TRUCK_GROUP)
