extends InteractableBase
## Почтовый ящик у дороги: письма кредитора и внесение платежа по [R].
##
## Модель ящика уже стоит в долине (ValleyBuilder), а этот узел добавляет
## интерактивную зону. Письма — главный индикатор прогресса долга: их тон
## меняется по мере выплат (DESIGN.md §2.4). Платёж открывает то же окно,
## что и у Деда Степана.

const MAILBOX_GROUP := "mailbox"
const MINIGAME_LAYER_GROUP := "minigame_layer"
const DebtUiScript := preload("res://ui/debt_ui.gd")
const DIALOG_ID := "mailbox"
const DialogPlayerScript := preload("res://ui/dialog_player.gd")
const DialogLibraryScript := preload("res://core/dialog_library.gd")

var _dialog: Node = null
var _debt_ui: MinigameBase = null


func _ready() -> void:
	super._ready()
	add_to_group(MAILBOX_GROUP)
	_build_collision()


## Коллайдер повторяет модель ящика из ValleyBuilder: столбик 0.1×1.1×0.1 и
## корпус 0.42×0.34×0.6 на высоте 1.2. Раньше здесь стояла коробка 0.7×1.8×0.8
## от самой земли — игрок цеплялся за воздух вокруг ящика. Запас в пару
## сантиметров оставлен, чтобы луч [E] уверенно ловил и корпус, и стойку.
func _build_collision() -> void:
	_add_box("CollisionPost", Vector3(0.16, 1.1, 0.16), Vector3(0.0, 0.55, 0.0))
	_add_box("Collision", Vector3(0.46, 0.42, 0.64), Vector3(0.0, 1.2, 0.0))


func _add_box(node_name: String, size: Vector3, offset: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.name = node_name
	collision.shape = shape
	collision.position = offset
	add_child(collision)


func get_prompt(_player: Node) -> String:
	return "[E] Почтовый ящик"


func get_alt_prompt(_player: Node) -> String:
	if _dialog != null or _debt_ui != null:
		return ""
	if WorldState.debt <= 0 or WorldState.money <= 0:
		return ""
	return "[R] Внести платёж по долгу"


func interact(_player: Node) -> void:
	if _dialog != null or _debt_ui != null:
		return
	_show_letter()


func alt_interact(player: Node) -> void:
	if _dialog != null or _debt_ui != null:
		return
	if WorldState.debt <= 0 or WorldState.money <= 0:
		return
	_open_debt_ui(player)


# ---------------------------------------------------------------------------
# Письмо
# ---------------------------------------------------------------------------

func _show_letter() -> void:
	var dialog: Node = DialogPlayerScript.new()
	dialog.name = "MailboxDialog"
	dialog.finished.connect(_on_dialog_finished)
	dialog.cancelled.connect(_on_dialog_finished)
	_dialog = dialog

	var layer := get_tree().get_first_node_in_group(MINIGAME_LAYER_GROUP)
	if layer != null:
		layer.add_child(dialog)
	else:
		get_tree().root.add_child(dialog)

	# Письмо + короткая приписка о сданных заказах долины (если они были).
	var lines: Array = Story.get_letter_lines()
	var contracts_note := String(Story.get_contracts_note())
	if not contracts_note.is_empty():
		lines.append(contracts_note)
	dialog.call("open", DialogLibraryScript.load_script(DIALOG_ID), {
		"id": DIALOG_ID, "title": "Письмо кредитора", "speaker": "Письмо кредитора",
		"start": String(Story.get_letter_id()), "lines": lines, "camera": false,
	})


func _on_dialog_finished(_result: Variant = {}) -> void:
	if _dialog != null:
		if is_instance_valid(_dialog):
			_dialog.queue_free()
		_dialog = null


# ---------------------------------------------------------------------------
# Платёж
# ---------------------------------------------------------------------------

func _open_debt_ui(player: Node) -> void:
	var game := DebtUiScript.new() as MinigameBase
	if game == null:
		return
	game.name = "MailboxDebtUi"
	game.finished.connect(_on_debt_ui_finished)
	game.cancelled.connect(_on_debt_ui_finished)
	_debt_ui = game

	var layer := get_tree().get_first_node_in_group(MINIGAME_LAYER_GROUP)
	if layer != null:
		layer.add_child(game)
	else:
		get_tree().root.add_child(game)
	game.open({"npc": "mailbox", "player": player})


func _on_debt_ui_finished(_result: Variant = {}) -> void:
	if _debt_ui != null:
		if is_instance_valid(_debt_ui):
			_debt_ui.queue_free()
		_debt_ui = null
