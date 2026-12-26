class_name RecipeData
extends Resource
## Рецепт переработки на станке. inputs: {item_id: qty}.

@export var id: String = ""
@export var display_name: String = ""
@export var inputs: Dictionary = {}
@export var output_id: String = ""
@export var output_qty: int = 1
@export var station_type: String = ""
@export var craft_time: float = 1.0


func input_ids() -> Array:
	return inputs.keys()
