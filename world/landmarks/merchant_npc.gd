extends InteractableBase
## Купец Аркадий Лыков (Акт III, «Холодные ветра»): стоит у дороги в долине,
## пока открыт Акт II (лесопилка) и не закрыт его последний заказ. Заказы —
## 4 подряд (StoryQuests.MERCHANT_ORDERS): игрок приносит партии кваса, [E]
## отдаёт их, получает деньги; после четвёртого заказа Лыков уезжает
## (`merchant_rival_done`).

const StoryQuestsScript := preload("res://core/story_quests.gd")
const Phase2PropsScript := preload("res://assets/models/custom/phase2_props.gd")
const NODE_GROUP := "merchant_lykov"
const MINIGAME_LAYER_GROUP := "minigame_layer"
const DIALOG_ID := "merchant"
const DialogPlayerScript := preload("res://ui/dialog_player.gd")
const DialogLibraryScript := preload("res://core/dialog_library.gd")

var speaker := "Купец Лыков"
var prompt := "[E] Поговорить с купцом Лыковым"
var _dialog: Node = null
var _body: Node3D = null


func _ready() -> void:
	super._ready()
	add_to_group(NODE_GROUP)
	_build_collider()
	_body = Phase2PropsScript.build_merchant_lykov()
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
	visible = StoryQuestsScript.merchant_available()


func get_prompt(_player: Node) -> String:
	if not StoryQuestsScript.merchant_available():
		return ""
	return prompt


func interact(player: Node) -> void:
	if _dialog != null or not StoryQuestsScript.merchant_available():
		return
	var lines: Array[String] = []
	var order: Dictionary = StoryQuestsScript.merchant_order()
	if order.is_empty():
		return
	var title := String(order.get("title", "Заказ"))
	var request := String(order.get("request", ""))
	var items: Dictionary = order.get("items", {})
	var tree := get_tree()
	var stage := StoryQuestsScript.merchant_stage()
	if stage == 0:
		lines.append("Лыков: «Коллега! Слышал, ты квас варишь. Аркадий Лыков, негоциант. Давай так: сдашь мои заказы — признаю, что твой квас лучше моего порошка».")
	if StoryQuestsScript.has_items(tree, global_position, items):
		var result: Dictionary = StoryQuestsScript.merchant_deliver(tree, global_position)
		if bool(result.get("ok", false)):
			lines.append("Лыков: «%s» — «Принято! Держи %d ₽»." % [title, int(result.get("reward", 0))])
			if StoryQuestsScript.merchant_stage() >= StoryQuestsScript.MERCHANT_ORDERS.size():
				lines.append("Лыков: «Все заказы закрыты — с твоим квасом мне тут ловить нечего. Уезжаю, оставляю визитку: „Передумаете — найдите“».")
			else:
				var next_order: Dictionary = StoryQuestsScript.merchant_order()
				lines.append("Следующий заказ — «%s»: %s" % [
					String(next_order.get("title", "")), String(next_order.get("request", ""))])
			_refresh()
			_show_dialog(lines, player)
			return
	lines.append("Лыков: «%s»" % request)
	var missing := StoryQuestsScript.missing_text(tree, global_position, items)
	if not missing.is_empty():
		lines.append("Не хватает: %s. Принеси — приму по уговору: +%d ₽." % [missing, int(order.get("reward", 0))])
	_show_dialog(lines, player)


func _show_dialog(lines: Array[String], player: Node = null) -> void:
	var dialog: Node = DialogPlayerScript.new()
	dialog.name = "MerchantDialog"
	dialog.finished.connect(_on_dialog_finished)
	dialog.cancelled.connect(_on_dialog_finished)
	_dialog = dialog
	var layer := get_tree().get_first_node_in_group(MINIGAME_LAYER_GROUP)
	if layer != null:
		layer.add_child(dialog)
	else:
		get_tree().root.add_child(dialog)
	dialog.call("open", DialogLibraryScript.load_script(DIALOG_ID), {
		"id": DIALOG_ID, "title": speaker, "speaker": speaker,
		"npc": self, "player": player, "start": "missing" if lines.is_empty() else "order",
		"lines": lines, "camera": true,
	})


func _on_dialog_finished(_result: Variant = {}) -> void:
	if _dialog != null:
		if is_instance_valid(_dialog):
			_dialog.queue_free()
		_dialog = null
	_refresh()
