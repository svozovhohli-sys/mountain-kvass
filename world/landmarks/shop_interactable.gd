class_name ShopInteractable
extends StationInteractable
## Лавка у дороги: [E] — диалог торговли.
##
## Продаём бутылки по вилке сорта (классика 100–140 ₽, окрошечный 150–200 ₽)
## и уксус (40 ₽), покупаем расходники, гасим долг. Экономика — в ShopUi через intents.

func _build_minigame(_player: Node) -> MinigameBase:
	var ui := ShopUi.new()
	ui.name = "ShopUi"
	return ui


## Текущая цена бутылки по качеству партии (для тестов и HUD).
func price_for_current_batch() -> int:
	return ShopUi.price_for(WorldState.batch_quality)
