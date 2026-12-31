extends AmbientNpc
## Горожанин с ролью в центре Пскова (Empire of Kvass):
##   * driver — водитель Пётр у лавки города: первый разговор включает надбавку
##     +10% к экспортным заказам (флаг `driver_met`, см. ExportOrders);
##   * cook — повариха Аксинья у ярмарки: скупает сыр по 220 ₽ за головку;
##   * judge — один из трёх ярмарочных судей у прилавка: комментирует этапы
##     ярмарки и золотой знак качества.
## Диалоги открываются катсценой DialogPlayer через AmbientNpc._open_dialog().

const CHEESE_ITEM := "cheese"
const CHEESE_PRICE := 220

@export var role: String = ""


func _dialog_script_id() -> String:
	match role:
		"driver":
			return "role_driver"
		"cook":
			return "role_cook"
		"judge":
			return "role_judge"
	return super()


func get_prompt(_player: Node) -> String:
	if role == "cook" and _near_count(CHEESE_ITEM) > 0:
		return "[E] Продать сыр Аксинье (+%d ₽)" % CHEESE_PRICE
	if role == "driver":
		return "[E] Поговорить с водителем Петром"
	if role == "cook":
		return "[E] Поговорить с поварихой Аксиньей"
	if role == "judge":
		return "[E] Поговорить с судьёй"
	return prompt


func interact(player: Node) -> void:
	if _dialog != null:
		return
	match role:
		"driver":
			_driver_interact()
		"cook":
			_cook_interact()
		"judge":
			_judge_interact()
		_:
			super.interact(player)


func _near_count(item_id: String) -> int:
	if not is_inside_tree():
		return WorldState.get_item_count(item_id)
	return StoryQuestsScript.count_items(get_tree(), global_position, item_id)


func _driver_interact() -> void:
	var first := not bool(WorldState.quest_flags.get("driver_met", false))
	WorldState.quest_flags["driver_met"] = true
	var lines: Array[String] = []
	if first:
		lines = [
			"Пётр, дальнобойщик. Вожу квас по тракту — и твой в том числе.",
			"С моей подачи экспортные заказы у лавки города пойдут на 10% дороже: обоз надёжный, покупатели платят вперёд.",
		]
	else:
		lines = [
			"Экспортные заказы у лавки города теперь с надбавкой +10% — не продешеви.",
			"Грузи ящики в кузов: дюжина в ящике идёт оптом на 10% дороже бутылок.",
		]
	_open_dialog(lines)


func _cook_interact() -> void:
	var tree := get_tree()
	if _near_count(CHEESE_ITEM) > 0 and StoryQuestsScript.consume_items(tree, global_position, {CHEESE_ITEM: 1}):
		WorldState.apply_intent({"action": "add_money", "amount": CHEESE_PRICE})
		EventBus.notification.emit("Аксинья купила сыр: +%d ₽" % CHEESE_PRICE)
		_open_dialog([
			"Ах, какая головка! Свежий сыр с хутора — лучшая закуска к квасу. Держи %d ₽." % CHEESE_PRICE,
			"Принесёшь ещё — неси: я у ярмарки каждый день.",
		])
		return
	_open_dialog([
		"Я Аксинья, повариха при ярмарке. Принеси сыр с хутора — куплю по %d ₽ за головку." % CHEESE_PRICE,
		"Сыр варит сыроварня у деда Ефима: два кувшина молока — головка сыра.",
	])


func _judge_interact() -> void:
	var lines: Array[String] = []
	if bool(WorldState.quest_flags.get("fair_golden_mark", false)):
		lines = [
			"Золотой знак — твоему квасу! Теперь каждая бутылка с золотой печатью идёт на 20% дороже.",
			"Мы, судьи, пробовали все три этапа: «к жаре», «к мясу» и «детям». Достойно!",
		]
	elif StoryQuestsScript.fair_open():
		var next: Dictionary = StoryQuestsScript.fair_next()
		if next.is_empty():
			lines = ["Все три этапа ярмарки позади. Судьи довольны — золотой знак твой."]
		else:
			lines = [
				"Мы судьи ярмарки: следим, чтобы партия была из трёх сортов — к жаре, к мясу или детям.",
				"Сейчас ждём этап «%s». Приноси квас к прилавку — попробуем." % String(next.get("title", "...")),
			]
	else:
		lines = [
			"Ярмарка открывается в Акте IV. Тогда и попробуем твой квас.",
			"Три этапа, строгие судьи и золотой знак лучшему сорту.",
		]
	_open_dialog(lines)
