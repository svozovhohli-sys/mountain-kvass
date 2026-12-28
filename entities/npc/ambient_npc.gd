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

## Учебные реплики после знакомства (второй и далее [E]). Выбираются по имени узла,
## потому что .tres/реплики builder'а не меняем. Флаг урока ставится один раз.
const NINA_NODE := "BabaNina"
const IGNAT_NODE := "MasterIgnat"
const NINA_FORAGE_LINES: Array[String] = [
	"Кто в лес за ягодами да травами ходит — тот и квас богатый варит. Лесные дары ищи за мостом, у опушки: малина, смородина, мята — подбирай у кустов по [E].",
	"Ягоду закидывай прямо в котёл, пока сусло варится. Траву — туда же, в котёл. Лесной квас в городе берут охотнее.",
]
const IGNAT_HANDCART_LINES: Array[String] = [
	"Сначала тачка, сосед. Чертёж деревянной тачки лежит в сарае — собери её на верстаке, руками столько не натаскаешь.",
	"Ключи от пикапа дам, когда закроешь Акт I у Степана: 10 000 ₽ и тетрадь. Приходи тогда.",
]
const IGNAT_TRUCK_LINES: Array[String] = [
	"Держи ключи от пикапа. Подойди к кузову и нажми [E] — ящики грузить, а [F] — сесть за руль.",
	"В кузове вози ящики в лавку. Тоннель к городу короче пешком не сделаешь — на колёсах быстрее.",
]
## Заказы: сдаются в лавке, +50% за заказ (Степан тоже об этом говорит).
const CONTRACTS_NOTE := "Заказы долины на доске в лавке: сдашь — +50% к цене."
## Реплики на случай, когда все уроки прочитаны и чертёж уже выдан: пустой
## DialogUi рисует заглушку «…», а NPC должен говорить как живой.
const NINA_IDLE_LINE := "Дары леса любят терпение. Заглядывай, когда созреет сбор."
const IGNAT_IDLE_LINE := "Держи инструмент в чистоте — и всё заработает как часы."
const GENERIC_IDLE_LINE := "Дел много, а разговор короткий — заходи, когда будет что обсудить."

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

	# Учебный урок — только после знакомства и не поверх вводной реплики.
	if not first_meeting:
		dialog_lines.append_array(_lesson_lines())

	# Пустой набор не открываем: DialogUi показал бы заглушку «…» — вместо неё
	# короткая живая реплика по имени NPC.
	if dialog_lines.is_empty():
		dialog_lines.append(_idle_line())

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


## Реплика-заглушка на «всё уже сказано»: по имени NPC, иначе общая.
func _idle_line() -> String:
	if name == NINA_NODE:
		return NINA_IDLE_LINE
	if name == IGNAT_NODE:
		return IGNAT_IDLE_LINE
	return GENERIC_IDLE_LINE


## Учебные реплики: Нина — лесные дары, Игнат — тачка и ключи от пикапа. Каждый
## урок ставит свой флаг и выдаётся один раз. Пустой массив — урока нет.
func _lesson_lines() -> Array:
	if name == NINA_NODE:
		return _nina_lesson()
	if name == IGNAT_NODE:
		return _ignat_lesson()
	return []


## Нина: первый повторный [E] — урок про лес и котёл; квест закрывается на
## следующем разговоре или раньше, если ягоды/травы уже при себе (руки/тачка/кузов).
func _nina_lesson() -> Array:
	var out: Array = []
	var lesson_seen := _flag(Story.FLAG_FORAGE_LESSON)
	if not lesson_seen:
		WorldState.quest_flags[Story.FLAG_FORAGE_LESSON] = true
		out.append_array(NINA_FORAGE_LINES)
	# Доска заказов — только после открытия платежа (первая продажа): до этого
	# «+50% за заказ» — спойлер о системе, которой игрок ещё не видел.
	if not _flag(Story.FLAG_CONTRACTS_LESSON) and Story.is_payment_open():
		WorldState.quest_flags[Story.FLAG_CONTRACTS_LESSON] = true
		out.append(CONTRACTS_NOTE)
	if not _flag(Story.FLAG_NINA_QUEST_DONE) and (lesson_seen or _has_forage()):
		WorldState.quest_flags[Story.FLAG_NINA_QUEST_DONE] = true
		Story.refresh_school_unlock()
		EventBus.notification.emit("Баба Нина: лесные дары — твой квас")
	return out


## Игнат: сначала тачка; ключи от пикапа — только после закрытия Акта I.
## Квест закрыт, когда есть и мешалка (auto_stirrer), и пикап.
func _ignat_lesson() -> Array:
	var out: Array = []
	if not _flag(Story.FLAG_TRUCK_UNLOCKED):
		if _flag(Story.FLAG_ACT1_DONE):
			WorldState.quest_flags[Story.FLAG_TRUCK_UNLOCKED] = true
			EventBus.notification.emit("Мастер Игнат выдал ключи от пикапа")
			out.append_array(IGNAT_TRUCK_LINES)
		else:
			out.append_array(IGNAT_HANDCART_LINES)
	if not _flag(Story.FLAG_IGNAT_QUEST_DONE) and _flag(Story.FLAG_TRUCK_UNLOCKED) and _has_stirrer():
		WorldState.quest_flags[Story.FLAG_IGNAT_QUEST_DONE] = true
		Story.refresh_school_unlock()
		EventBus.notification.emit("Мастер Игнат: мешалка и пикап — хозяйство на ходу")
	return out


func _flag(flag: String) -> bool:
	return bool(WorldState.quest_flags.get(flag, false))


## Ягоды или травы «при себе» (руки, ближайшая тачка, кузов пикапа) — Нина
## считает урок усвоенным. Невидимого инвентаря нет, поэтому смотрим физический
## слой ItemAccess; без игрока в дереве (юнит-тест) — прежний запасной счётчик.
func _has_forage() -> bool:
	var tree := get_tree()
	if tree != null and ItemAccess.get_player(tree) != null:
		return ItemAccess.count_near(tree, global_position, "forest_berries") > 0 \
				or ItemAccess.count_near(tree, global_position, "wild_herbs") > 0
	return WorldState.get_item_count("forest_berries") > 0 or WorldState.get_item_count("wild_herbs") > 0


## Мешалка получена: чертёж от Игната или уже собранный станок.
func _has_stirrer() -> bool:
	return (WorldState.blueprints_known as Array).has("auto_stirrer") \
		or (WorldState.machines_built as Array).has("auto_stirrer")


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
