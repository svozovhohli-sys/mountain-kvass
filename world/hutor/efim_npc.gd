extends AmbientNpc
## Дед Ефим — хозяин хутора (открывается с Акта III, флаг act3_done).
## Торгует молоком (10 ₽, 2 в день) и имбирем (25 ₽, 1 в день), напоминает про
## чертежи хуторских станков. Пока хутор закрыт — короткий разговор про Акт III.

const HutorScript := preload("res://core/hutor.gd")
const Phase2PropsScript := preload("res://assets/models/custom/phase2_props.gd")

const LINES: Array[String] = [
	"Хутор — место неспешное: пчёлы мёд дают, корова молоко, а в погребе квас дозревает.",
	"Молоко бери по 10 ₽, имбирь — по 25 ₽. Два молока и один имбирь в день — больше не дам, хозяйство не резиновое.",
	"Чертежи хуторских станков я тебе отдал — сушилка, коптильня, сыроварня да прочая снасть. Строй на верстаке.",
	"Квас в погребе два дня выдержи — и в цене прибавит. Только забери вовремя, пока не скис.",
]


func _ready() -> void:
	if speaker == "Житель":
		speaker = "Дед Ефим"
	if prompt == "[E] Поговорить":
		prompt = "[E] Поговорить: Дед Ефим"
	if lines.is_empty():
		lines.assign(LINES)
	super._ready()
	set_body(Phase2PropsScript.build_citizen(Color(0.40, 0.25, 0.14), Color(0.13, 0.11, 0.10)))


func _dialog_script_id() -> String:
	return "efim"


func get_prompt(_player: Node) -> String:
	if not HutorScript.is_open():
		return prompt
	return "[E] Дед Ефим: молоко (%d ₽, осталось %d) / имбирь (%d ₽, осталось %d)" % [
		HutorScript.EFIM_MILK_PRICE, HutorScript.efim_milk_left(),
		HutorScript.EFIM_GINGER_PRICE, HutorScript.efim_ginger_left(),
	]


func interact(_player: Node) -> void:
	if _dialog != null:
		return
	if not HutorScript.is_open():
		_open_dialog(["Хутор откроется, когда закроешь Акт III: утеплишь мастерскую, проводишь Лыкова и закончишь квесты троих."])
		return
	HutorScript.ensure_unlocked()
	var money := int(WorldState.money)
	if HutorScript.efim_milk_left() > 0 and money >= HutorScript.EFIM_MILK_PRICE:
		_buy("milk", "Молоко", HutorScript.EFIM_MILK_PRICE, HutorScript.EFIM_MILK_LIMIT)
		return
	if HutorScript.efim_ginger_left() > 0 and money >= HutorScript.EFIM_GINGER_PRICE:
		_buy("ginger", "Имбирь", HutorScript.EFIM_GINGER_PRICE, HutorScript.EFIM_GINGER_LIMIT)
		return
	_open_dialog(_idle_lines(money))


func _buy(item_id: String, title: String, price: int, limit: int) -> void:
	WorldState.apply_intent({"action": "add_money", "amount": -price})
	HutorScript.use_daily(item_id, limit)
	HutorScript.give(_tree(), _origin(), item_id, 1)
	EventBus.notification.emit("Куплено у Деда Ефима: %s (−%d ₽)" % [title.to_lower(), price])


func _idle_lines(money: int) -> Array:
	var out: Array = []
	if money < HutorScript.EFIM_MILK_PRICE:
		out.append("Денег нет? Молоко — 10 ₽, имбирь — 25 ₽. Как наторгуешь, приходи.")
	elif HutorScript.efim_milk_left() <= 0 and HutorScript.efim_ginger_left() <= 0:
		out.append("Всё на сегодня выбрано — приходи завтра: молоко и имбирь со двора по разу в день.")
	else:
		out.append("На сегодня осталось: молоко — %d, имбирь — %d. Молоко по 10 ₽, имбирь по 25 ₽." % [
			HutorScript.efim_milk_left(), HutorScript.efim_ginger_left()])
	if bool(WorldState.quest_flags.get(HutorScript.BLUEPRINTS_FLAG, false)):
		out.append("Чертежи хуторских станков у тебя — строй на верстаке, а пасека и погреб уже ждут.")
	else:
		out.append("Чертежи хуторских станков я тебе отдал — гляди в тетради, там десять листов.")
	return out
