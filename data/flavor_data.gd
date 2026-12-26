class_name FlavorData
extends Resource
## Сорт кваса: базовая вилка цены за бутылку и ссылка на рецепт.

@export var id: String = ""
@export var display_name: String = ""
@export var base_price_min: int = 0
@export var base_price_max: int = 0
@export var recipe_ref: String = ""


func clamp_price(value: int) -> int:
	return clampi(value, base_price_min, base_price_max)
