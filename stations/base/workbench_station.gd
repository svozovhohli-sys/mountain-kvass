class_name WorkbenchStation
extends StationInteractable
## Верстак в сарае: [E] — список известных чертежей и крафт станков.
##
## Крафтятся оба станка Фазы 1: штамп этикеток (Степан) и тачка (чертёж
## из сарая). Требования — из BlueprintData, а не из кода станции.

## Пол сарая в valley_builder — настил толщиной 6 см, верх на y = 0.06.
const SHED_FLOOR_Y := 0.06

func _ready() -> void:
	super._ready()
	# Верстак с тисками и инструментом из KvassModels: стоит на полу сарая.
	var bench := KvassModels.build_workbench()
	bench.position = Vector3(0.0, SHED_FLOOR_Y, 0.0)
	add_child(bench)


func _build_minigame(_player: Node) -> MinigameBase:
	var ui := CraftUi.new()
	ui.name = "CraftUi"
	return ui


func _make_context(player: Node) -> Dictionary:
	var ctx := super._make_context(player)
	ctx["blueprints"] = (WorldState.blueprints_known as Array).duplicate()
	return ctx
