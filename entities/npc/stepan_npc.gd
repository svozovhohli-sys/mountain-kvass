class_name StepanNpc
extends InteractableBase
## Дед Степан — единственный NPC вертикального среза. Стоит у своей мастерской.
##
## Скрытое обучение вместо туториал-оверлея: первый разговор выдаёт стартовый
## набор и коротко объясняет, где грядки, ручей и станки. После первой
## проданной бутылки (ShopUi ставит quest_flags["first_sale_done"]) Степан
## платит 1 000 ₽ и отдаёт чертёж штампа этикеток.
##
## Силуэт — процедурная модель KvassModels.build_stepan_npc(): ~1.75 м,
## слита по материалам (несколько draw calls), в лоу-поли стиле долины.

const STARTER_ITEMS := {
	"rye_seeds": 4,
	"yeast": 2,
	"empty_bottle": 4,
	"rye_grain": 2,
}
const REWARD_MONEY := 1000
const REWARD_BLUEPRINT := "label_stamp"

const FLAG_INTRO := "stepan_intro_done"
const FLAG_REWARD := "stepan_reward_paid"
const FLAG_FIRST_SALE := "first_sale_done"

const INTRO_LINES: Array[String] = [
	"А, сосед! Долг-то за тобой, а земля стоит пустая. Начнём с малого.",
	"Грядки за домом, шесть штук. Семена у тебя уже есть — посади и полей из ручья.",
	"Ручей за огородом, мостик найдёшь. Ведро тяжёлое, но вода — половина кваса.",
	"Соберёшь рожь — неси в печь на моей мастерской: обжарка, потом котёл, потом бочка.",
	"Дальше розлив и стол этикеток. Этикетку рисуешь сам, для души — на цену она не влияет.",
	"Готовые бутылки — в лавку у дороги. Продашь первую — зайди, у меня для тебя найдётся.",
]

const REMINDER_LINES: Array[String] = [
	"Рожь растёт не по щучьему веленью. Посади, полей, дай ей день-другой.",
	"Печь, котёл, бочка — всё под моим навесом. Приноси что выросло.",
	"И не забудь: лом и брёвна в сарае, чертежи там же. Верстак сам себя не соберёт.",
]

const REWARD_LINES: Array[String] = [
	"Продал первую?! Вот это по-нашему.",
	"Держи тысячу — уговор дороже денег. И чертёж моего штампа: будешь свой рисунок на всю партию отпечатывать.",
	"Штамп собери на верстаке в сарае. Материалы там же, под ногами.",
	"Дальше сам. Долг большой, но руки у тебя, вижу, на месте.",
]

const CALM_LINES: Array[String] = [
	"Квас — дело неспешное. Напористый квас — это уже не квас.",
	"Заходи, когда будет что показать. Или просто посидеть на скамейке.",
]

var _dialog: MinigameBase = null


func _ready() -> void:
	super._ready()
	_build_collision()
	_build_body()


func get_prompt(_player: Node) -> String:
	return "[E] Поговорить с Дедом Степаном"


func interact(_player: Node) -> void:
	if _dialog != null:
		return

	var lines: Array = []
	if not bool(WorldState.quest_flags.get(FLAG_INTRO, false)):
		_grant_starter_kit()
		lines = INTRO_LINES.duplicate()
	elif bool(WorldState.quest_flags.get(FLAG_FIRST_SALE, false)) \
			and not bool(WorldState.quest_flags.get(FLAG_REWARD, false)):
		_grant_reward()
		lines = REWARD_LINES.duplicate()
	elif not bool(WorldState.quest_flags.get(FLAG_FIRST_SALE, false)):
		lines = REMINDER_LINES.duplicate()
	else:
		lines = CALM_LINES.duplicate()

	_show_dialog(lines)


# ---------------------------------------------------------------------------
# Награды
# ---------------------------------------------------------------------------

func _grant_starter_kit() -> void:
	WorldState.quest_flags[FLAG_INTRO] = true
	for item_id in STARTER_ITEMS:
		WorldState.apply_intent({
			"action": "add_item",
			"item_id": String(item_id),
			"qty": int(STARTER_ITEMS[item_id]),
		})
	WorldState.apply_intent({
		"action": "set_quest_step",
		"step_id": "grow_rye",
		"text": "посадить рожь и полить её из ручья",
	})
	EventBus.notification.emit("Дед Степан выдал стартовый набор")


func _grant_reward() -> void:
	WorldState.quest_flags[FLAG_REWARD] = true
	WorldState.apply_intent({"action": "add_money", "amount": REWARD_MONEY})
	WorldState.apply_intent({"action": "unlock_blueprint", "machine_id": REWARD_BLUEPRINT})
	WorldState.quest_flags["bp_label_stamp_known"] = true
	WorldState.apply_intent({
		"action": "set_quest_step",
		"step_id": "sell_more",
		"text": "варить квас, продавать и гасить долг",
	})
	EventBus.notification.emit("Степан заплатил %d ₽ и отдал чертёж штампа" % REWARD_MONEY)


# ---------------------------------------------------------------------------
# Диалог
# ---------------------------------------------------------------------------

func _show_dialog(lines: Array) -> void:
	var dialog := DialogUi.new()
	dialog.name = "StepanDialog"
	dialog.finished.connect(_on_dialog_finished)
	dialog.cancelled.connect(_on_dialog_finished)
	_dialog = dialog

	var layer := get_tree().get_first_node_in_group(StationInteractable.MINIGAME_LAYER_GROUP)
	if layer != null:
		layer.add_child(dialog)
	else:
		get_tree().root.add_child(dialog)
	dialog.open({"title": "Дед Степан", "lines": lines})


func _on_dialog_finished(_result: Variant = {}) -> void:
	if _dialog != null:
		if is_instance_valid(_dialog):
			_dialog.queue_free()
		_dialog = null


# ---------------------------------------------------------------------------
# Силуэт
# ---------------------------------------------------------------------------

func _build_collision() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.75, 1.9, 0.55)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 0.95, 0.0)
	add_child(collision)


func _build_body() -> void:
	# Готовая модель Деда Степана из KvassModels: основание на y = 0, лицом в +Z.
	var body := KvassModels.build_stepan_npc()
	body.name = "Body"
	add_child(body)
