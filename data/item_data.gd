class_name ItemData
extends Resource
## Описание предмета. Данные, не логика: сцены ссылаются на .tres, а не хардкодят параметры.

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var tags: Array[String] = []
@export var stack_max: int = 99
@export var base_price: int = 0
## true, если на предмет можно наклеить нарисованную игроком этикетку (бутылка/кега).
@export var label_slot: bool = false


func has_tag(tag: String) -> bool:
	return tags.has(tag)


func is_heavy() -> bool:
	return tags.has("heavy")
