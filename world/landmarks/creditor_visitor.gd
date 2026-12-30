extends InteractableBase
## Визит кредитора (Акт V): человек в городском пальто у почтового ящика.
## Появляется после постройки своей лавки; разговор раскрывает тайну тетради
## (страница 3/3) и ставит `creditor_visit_done`. После — исчезает.

const StoryQuestsScript := preload("res://core/story_quests.gd")
const Phase2PropsScript := preload("res://assets/models/custom/phase2_props.gd")
const NODE_GROUP := "creditor_visitor"
const MINIGAME_LAYER_GROUP := "minigame_layer"

const TITLE := "Кредитор"
const LINES: Array[String] = [
	"Гость: «Ящик у вас перекошен».",
	"Ты: «Зато письма доходят».",
	"Гость: «Знаю. Я их писал».",
	"Гость: «Деньги вы переводите исправно. Я пришёл за квасом. И вернуть чужое».",
	"Гость: «Мой отец дал вашему деду ссуду под дом. Тот опоздал на год, а отец не взял ни копейки пени — только расписку».",
	"Гость: «На странице: „Долг отдан. Если внук придёт пустой — не жалейте его, дайте дело“».",
	"Гость: «Пугал я по работе. Читал ваши платежи — по собственному желанию. А кружку возьму за свои».",
]

var _dialog: MinigameBase = null
var _body: Node3D = null


func _ready() -> void:
	super._ready()
	add_to_group(NODE_GROUP)
	_build_collider()
	_body = Phase2PropsScript.build_creditor()
	_body.name = "Body"
	add_child(_body)
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(_refresh)
	_refresh()


func _build_collider() -> void:
	var shape := CylinderShape3D.new()
	shape.radius = 0.45
	shape.height = 1.85
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 0.925, 0.0)
	add_child(collision)


func _on_state_changed(_topic: String) -> void:
	_refresh()


func _refresh() -> void:
	visible = StoryQuestsScript.creditor_available()


func get_prompt(_player: Node) -> String:
	if not StoryQuestsScript.creditor_available():
		return ""
	return "[E] Поговорить с человеком у ящика"


func interact(_player: Node) -> void:
	if _dialog != null or not StoryQuestsScript.creditor_available():
		return
	var dialog := DialogUi.new()
	dialog.name = "CreditorDialog"
	dialog.finished.connect(_on_dialog_finished)
	dialog.cancelled.connect(_on_dialog_finished)
	_dialog = dialog
	var layer := get_tree().get_first_node_in_group(MINIGAME_LAYER_GROUP)
	if layer != null:
		layer.add_child(dialog)
	else:
		get_tree().root.add_child(dialog)
	dialog.open({"title": TITLE, "lines": LINES})
	StoryQuestsScript.complete_creditor_visit()
	_refresh()


func _on_dialog_finished(_result: Variant = {}) -> void:
	if _dialog != null:
		if is_instance_valid(_dialog):
			_dialog.queue_free()
		_dialog = null
