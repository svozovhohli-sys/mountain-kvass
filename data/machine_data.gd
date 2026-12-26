class_name MachineData
extends Resource
## Станок ветки автоматизации. throughput — единиц продукции в минуту на Тир 1/2.

@export var id: String = ""
@export var display_name: String = ""
@export var tier: int = 1
@export var branch: String = ""
@export var throughput: float = 1.0
## "manual" | "water" | "steam" | "animal" | "electric"
@export var power_source: String = "manual"
