class_name InteractableBase
extends StaticBody3D
## База для всего, с чем игрок взаимодействует взглядом ([E] / [R]).
##
## Почему StaticBody3D, а не Area3D: RayCast3D игрока ловит коллайдер тела без
## отдельной возни с маской областей, а само тело заодно служит физическим
## препятствием (радио на веранде, кровать в доме). Слой 1+2 — чтобы рейкаст
## с маской 1 попадал, а игрок (маска 1) при этом не проходил сквозь предмет.
##
## Наследники, переопределяющие `_ready()`, обязаны вызывать `super._ready()`.
## Никакой логики мира здесь нет: подсказки — текст, действия — вызовы
## WorldState.apply_intent() из наследника.

const GROUP := "interactable"
## Слой 1 (мир) + слой 2: рейкаст игрока и его коллизия видят предмет одинаково.
const INTERACT_LAYER := 1 | 2


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = INTERACT_LAYER
	collision_mask = 0


## Подсказка основного действия. Пустая строка — действие не предлагается.
func get_prompt(_player: Node) -> String:
	return "[E] Взаимодействовать"


## Подсказка альтернативного действия ([R]). По умолчанию нет.
func get_alt_prompt(_player: Node) -> String:
	return ""


## Основное действие ([E]). Переопределяется наследником.
func interact(_player: Node) -> void:
	pass


## Альтернативное действие ([R]). По умолчанию ничего не делает.
func alt_interact(_player: Node) -> void:
	pass
