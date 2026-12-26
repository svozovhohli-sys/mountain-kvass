class_name AmbientNpc
extends InteractableBase
## Живой NPC без квестов: стоит в долине и по [E] коротко заговаривает.
##
## Отдельных скриптов под Бабу Нину и Мастера Игната нет: они отличаются только
## моделью, подсказкой и парой реплик, поэтому всё это — поля, а не наследники.
## Модель приходит снаружи (Phase2Props.build_*): сам NPC строит только
## коллайдер и диалог, никакой логики мира у него нет.
##
## Коллайдер — цилиндр, а не коробка: туловища моделей круглые (юбка Нины,
## фартук Игната), и радиуса 0.45–0.47 хватает, чтобы силуэт вписался целиком,
## не оставляя игроку «невидимых» углов, за которые он цепляется.

## Имя в заголовке диалога: «Баба Нина», «Мастер Игнат».
@export var speaker: String = "Житель"
## Текст подсказки: «[E] Поговорить с Бабой Ниной».
@export var prompt: String = "[E] Поговорить"
## Реплики по порядку; диалог листает их кнопкой «Далее».
@export var lines: Array[String] = []
## Вводная реплика первого [E] (docs/STORY_50H.md, Акт I). Пусто — первого
## разговора нет, работают обычные lines.
@export var intro_lines: Array[String] = []
## Флаг WorldState.quest_flags «уже познакомились» (nina_met / ignat_met).
## Пусто — знакомства не отслеживаем.
@export var met_flag: String = ""
## Чертёж-подарок при первом разговоре: machine_id (пусто — ничего не даёт).
## Сам .tres берётся через Registry, поэтому здесь только id станка.
@export var grants_machine_id: String = ""
## Реплика о чертеже. Пусто — соберём из display_name в Registry.
@export var grant_line: String = ""
## Цилиндр-коллайдер: радиус по самому широкому месту модели, высота — до макушки.
@export var collider_radius := 0.45
@export var collider_height := 1.9

var _dialog: MinigameBase = null


func _ready() -> void:
	super._ready()
	_build_collider()


## Готовая модель: ступни на y = 0, лицом в +Z (см. Phase2Props).
func set_body(body: Node3D) -> void:
	body.name = "Body"
	add_child(body)


func get_prompt(_player: Node) -> String:
	return prompt


func interact(_player: Node) -> void:
	# Повторный [E] не должен открывать второй диалог поверх первого.
	if _dialog != null:
		return
	_show_dialog()


func _build_collider() -> void:
	var shape := CylinderShape3D.new()
	shape.radius = collider_radius
	shape.height = collider_height
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, collider_height * 0.5, 0.0)
	add_child(collision)


func _show_dialog() -> void:
	var dialog := DialogUi.new()
	# Имя узла — по имени NPC: BabaNinaDialog, MasterIgnatDialog.
	dialog.name = "%sDialog" % name
	dialog.finished.connect(_on_dialog_finished)
	dialog.cancelled.connect(_on_dialog_finished)
	_dialog = dialog

	# Первый [E]: вводная реплика вместо обычных и короткий тост о знакомстве.
	var first_meeting := _is_first_meeting()
	var dialog_lines: Array = (intro_lines if first_meeting else lines).duplicate()
	if first_meeting:
		WorldState.quest_flags[met_flag] = true
		EventBus.notification.emit("Новое знакомство: %s" % speaker)

	# Чертёж-подарок выдаём до открытия: его реплика сразу попадает в диалог.
	var granted := _grant_blueprint_line()
	if not granted.is_empty():
		dialog_lines.append(granted)

	var layer := get_tree().get_first_node_in_group(StationInteractable.MINIGAME_LAYER_GROUP)
	if layer != null:
		layer.add_child(dialog)
	else:
		get_tree().root.add_child(dialog)
	dialog.open({"title": speaker, "lines": dialog_lines})


## Первый разговор: есть флаг знакомства и он ещё не взведён.
func _is_first_meeting() -> bool:
	if met_flag.is_empty() or intro_lines.is_empty():
		return false
	return not bool(WorldState.quest_flags.get(met_flag, false))


## Один раз отдаёт чертёж grants_machine_id и возвращает реплику о нём.
## Пустая строка — чертежа нет, уже открыт или для него нет .tres.
func _grant_blueprint_line() -> String:
	if grants_machine_id.is_empty():
		return ""
	if (WorldState.blueprints_known as Array).has(grants_machine_id):
		return ""
	var blueprint: BlueprintData = Registry.get_blueprint_by_machine(grants_machine_id)
	if blueprint == null:
		push_warning("%s: нет .tres для machine_id '%s'" % [name, grants_machine_id])
		return ""
	WorldState.apply_intent({"action": "unlock_blueprint", "machine_id": grants_machine_id})
	EventBus.notification.emit("Получен чертёж: %s" % String(blueprint.display_name))
	if not grant_line.is_empty():
		return grant_line
	var short_name := String(blueprint.display_name).trim_prefix("Чертёж: ")
	return "Вот тебе чертёж «%s». Собери станок на верстаке в сарае — руками столько не наработаешь." % short_name


func _on_dialog_finished(_result: Variant = {}) -> void:
	if _dialog != null:
		if is_instance_valid(_dialog):
			_dialog.queue_free()
		_dialog = null
