class_name BlueprintData
extends Resource
## Чертёж станка. Станки выше Тира 0 не покупаются: только чертёж + крафт на верстаке.

@export var id: String = ""
@export var display_name: String = ""
@export var machine_id: String = ""
@export var source_landmark: String = ""
@export var required_resources: Dictionary = {}
@export var tier: int = 1
@export_multiline var description: String = ""
