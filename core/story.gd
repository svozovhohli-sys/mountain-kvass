extends Node
## Сюжетный дирижёр (autoload `Story`): вехи, письма кредиторов и финал.
##
## Данные мира по-прежнему живут в WorldState, а Story лишь решает, какая
## веха следующая, и не даёт игроку потерять цель. Цепочка:
##   разговор со Степаном -> первая рожь -> первая продажа -> награда ->
##   первый станок -> автоматизация -> погашение долга -> выбор концовки.
##
## Долг гасится частями (10 000 / 50 000 / 200 000 / 500 000 / 1 000 000).
## На каждом пороге приходит письмо кредитора (EventBus.notification), а на
## нуле Story ставит веху «ending_choice» и шлёт EventBus.ending_ready —
## HUD открывает экран финала. ПОСЛЕ финала хозяйство не сбрасывается:
## `enter_freeplay()` оставляет деньги, станки и долину игроку.
##
## Story не хранит собственного состояния: всё, что нужно для сейва, лежит в
## WorldState (quest_step, quest_flags, ending_flag), поэтому загрузка слота
## восстанавливает сюжет без отдельной сериализации.

const STEP_INTRO := "talk_stepan_intro"
const STEP_GROW_RYE := "grow_rye"
## Первая продажа: между собранной рожью и наградой Степана есть ещё варка
## и лавка — иначе маркер вёл бы к Степану, который до продажи не платит.
const STEP_FIRST_SALE := "first_sale"
const STEP_STEPAN_REWARD := "stepan_reward"
const STEP_FIRST_MACHINE := "first_machine"
const STEP_AUTOMATE := "automate"
const STEP_PAY_DEBT := "pay_debt"
const STEP_ENDING := "ending_choice"
const STEP_FREEPLAY := "freeplay"

## Флаг в WorldState.quest_flags: первая рожь уже собрана. Нужен, чтобы веха
## grow_rye закрывалась и на сейвах, где сбор случился до появления обработчика.
const FLAG_RYE_HARVESTED := "rye_harvested"

## Заказы долины (см. core/contracts.gd). Счётчик сданных заказов и флаг
## «первый заказ закрыт» пишет ValleyContracts; Story на них опирается в письмах.
const FLAG_CONTRACTS_DONE := "contracts_completed"
const FLAG_FIRST_CONTRACT := "first_contract_done"

## Явный preload: не зависим от кэша class_name (headless-прогоны и свежие клоны).
const ValleyContractsScript := preload("res://core/contracts.gd")

## Станки, которые закрывают веху автоматизации (Фаза 2.2).
const AUTOMATION_MACHINES: Array[String] = [
	"auto_stirrer", "bread_cutter", "auto_bottler",
]

## Пороги долга. paid — сколько уже выплачено; flag не даёт письму повториться.
## Тон писем — часть сюжета: от казённого «во избежание мер» к почти человеческому.
const DEBT_STAGES := [
	{
		"paid": 10_000,
		"flag": "debt_stage_10k",
		"letter": "Кредитор: «Первый платёж дошёл. Признаться, мы ставили на другой исход.»",
	},
	{
		"paid": 50_000,
		"flag": "debt_stage_50k",
		"letter": "Кредитор: «Сроки поджимают, но деньги идут ровно. Не сбавляйте шаг.»",
	},
	{
		"paid": 200_000,
		"flag": "debt_stage_200k",
		"letter": "Кредитор: «Чем вы там занимаетесь в горах? Нам доложили — квасом. Любопытно.»",
	},
	{
		"paid": 500_000,
		"flag": "debt_stage_500k",
		"letter": "Кредитор: «Половина. Мы недооценили вас — и, кажется, впервые не спешим с процентами.»",
	},
	{
		"paid": 1_000_000,
		"flag": "debt_stage_1m",
		"letter": "Кредитор: «Долг закрыт. Без аплодисментов — просто закрыт. Дверь за вами, и она не заперта.»",
	},
]

## Финальные ветки: текст эпилога и подпись кнопки «жить дальше».
const ENDINGS := {
	"creditor": {
		"title": "Остаться в долине",
		"lines": [
			"Миллион закрыт. Ты выдыхаешь — и впервые за год смотришь не на цифры, а на долину.",
			"Вечером у крыльца останавливается машина. Друг из прошлой жизни — тот, кого ты не видел с самого отъезда. Просит в долг. Не под проценты, не с распиской, просто просит.",
			"Ты соглашаешься. Круг замкнулся: тот, кто бежал от кредиторов, стал кредитором.",
			"Домик, печь, ручей. Квас теперь варят не ради долга, а потому что это твоя жизнь.",
		],
		"continue_label": "Жить дальше в долине (свободная игра)",
	},
	"celebrity": {
		"title": "Уехать в город",
		"lines": [
			"Ты возвращаешься в город — не беглецом с распиской, а мастером, чьего кваса ждут.",
			"У прилавка очередь. Кто-то на улице узнаёт тебя и просит автограф на бутылке.",
			"Квас стал легендой. Но горы всё ещё снятся — ручей, печь и запах сухарей.",
		],
		"continue_label": "Вернуться в горы (свободная игра)",
	},
}

## true — экран финала уже запрошен; не плодим повторные сигналы.
var _ending_offered := false


func _ready() -> void:
	EventBus.money_changed.connect(_on_money_changed)
	EventBus.machine_crafted.connect(_on_machine_crafted)
	EventBus.contract_completed.connect(_on_contract_completed)
	# Смена дня/сон обновляет заказы долины даже без захода в лавку. Подписка
	# ровно одна и только здесь: refresh() состояние читает, но не подписывается.
	if not EventBus.day_changed.is_connected(_on_day_changed):
		EventBus.day_changed.connect(_on_day_changed)
	EventBus.game_loaded.connect(refresh)
	refresh()


# ---------------------------------------------------------------------------
# Вехи и тексты заданий
# ---------------------------------------------------------------------------

## Поставить веху и обновить текст «Дела» в HUD.
func set_step(step_id: String) -> void:
	WorldState.apply_intent({
		"action": "set_quest_step",
		"step_id": step_id,
		"text": get_quest_text(step_id),
	})


## Человеческий текст цели. Для долга — с живым остатком.
func get_quest_text(step_id: String) -> String:
	match step_id:
		STEP_INTRO:
			return "поговорить с Дедом Степаном"
		STEP_GROW_RYE:
			return "посадить рожь и полить её из колодца или ручья"
		STEP_FIRST_SALE:
			return "сварить квас из первой ржи и продать бутылку в лавке у дороги"
		STEP_STEPAN_REWARD:
			return "вернуться к Деду Степану за наградой"
		STEP_FIRST_MACHINE:
			return "собрать первый станок на верстаке в сарае"
		STEP_AUTOMATE:
			return "собрать станки автоматизации: мешалку, сухаререзку или разливочный"
		STEP_PAY_DEBT:
			return "погасить долг: осталось %s ₽ — платежи у Степана [R] или в лавке" % _format_money(WorldState.debt)
		STEP_ENDING:
			return "долг закрыт — решить, кем ты стал"
		STEP_FREEPLAY:
			return "свободная игра: жить в долине и варить квас"
		_:
			return step_id.replace("_", " ")


## Следующая цель после первой продажи и награды Степана: сначала станок,
## потом автоматика, но если игрок собрал автоматику раньше — сразу к долгу.
func goal_after_reward() -> void:
	if _has_automation():
		set_step(STEP_PAY_DEBT)
	elif not WorldState.machines_built.is_empty():
		set_step(STEP_AUTOMATE)
	else:
		set_step(STEP_FIRST_MACHINE)


## Рожь собрана (грядка вызвала после того, как зерно легло в инвентарь).
## Веха grow_rye закрыта, дальше — первая продажа, награда или текущая цель.
## Повторные сборы безопасны: чужая веха не перебивается.
func on_rye_harvested() -> void:
	WorldState.quest_flags[FLAG_RYE_HARVESTED] = true
	if String(WorldState.quest_step) != STEP_GROW_RYE:
		return
	_advance_after_rye()


## Следующая веха после собранной ржи: продажа -> награда -> хозяйство.
## Вынесено отдельно, чтобы страховка в refresh() вела туда же.
func _advance_after_rye() -> void:
	if not bool(WorldState.quest_flags.get("first_sale_done", false)):
		set_step(STEP_FIRST_SALE)
	elif not bool(WorldState.quest_flags.get("stepan_reward_paid", false)):
		set_step(STEP_STEPAN_REWARD)
	else:
		goal_after_reward()


# ---------------------------------------------------------------------------
# Долг: платежи, письма, финал
# ---------------------------------------------------------------------------

## Погасить часть долга (amount <= 0 — всё, что есть). Экономика — в WorldState.
func pay_debt(amount: int) -> Dictionary:
	var payable := amount
	if payable <= 0:
		payable = mini(WorldState.money, WorldState.debt)
	if payable <= 0:
		return {"ok": false, "error": "nothing_to_pay"}
	return WorldState.apply_intent({"action": "pay_debt", "amount": payable})


## Долг закрыт, но концовка ещё не выбрана (значит, пора показать финал).
func is_ending_ready() -> bool:
	return WorldState.is_debt_paid() and String(WorldState.ending_flag).is_empty()


func is_freeplay() -> bool:
	return WorldState.is_freeplay()


## Перечитать состояние после загрузки сейва / сброса партии.
func refresh() -> void:
	_ending_offered = false
	# Заказы долины: на новом дне их стоит добрать даже без захода в лавку.
	ValleyContractsScript.ensure_daily(WorldState.day)
	# Страховка для старых сейвов: рожь уже собрана, а веха застряла на grow_rye.
	if String(WorldState.quest_step) == STEP_GROW_RYE \
			and bool(WorldState.quest_flags.get(FLAG_RYE_HARVESTED, false)):
		_advance_after_rye()
	_check_debt_progress()
	if is_ending_ready():
		_offer_ending()


## Эпилог концовки (копия, чтобы UI не мог испортить константу).
func get_ending(ending_id: String) -> Dictionary:
	var data: Variant = ENDINGS.get(ending_id, {})
	if not (data is Dictionary):
		return {}
	return (data as Dictionary).duplicate(true)


## Текст последнего письма кредитора — его читает почтовый ящик.
## Первая строка всегда начинается с «Кредитор:» — по ней UI и тесты узнают письмо.
func get_letter_lines() -> Array[String]:
	var paid := WorldState.debt_paid()
	if WorldState.is_debt_paid():
		return [
			"Кредитор: «Долг закрыт. Документы закрыты, звонки прекращены.»",
			"«Не станем делать вид, что это было легко. Но вы дошли.»",
			"Больше писем не будет. Только долина, печь и ручей.",
		]
	if paid >= 500_000:
		return [
			"Кредитор: «Мы недооценили вас. Осталось совсем немного.»",
			"«Если нужна отсрочка — скажите. Впрочем, вы и так идёте вперёд.»",
			"«И ещё: в горах, говорят, варят лучший квас в округе. Неужели это вы?»",
		]
	if paid >= 200_000:
		return [
			"Кредитор: «Чем вы там занимаетесь? Нам стало любопытно.»",
			"«Судя по платежам — чем-то настоящим. Так не платят те, кто бежит.»",
			"«Продолжайте. И письма читайте до конца — там бывает полезное.»",
		]
	if paid >= 50_000:
		return [
			"Кредитор: «Сроки поджимают, но вы платите. Это меняет разговор.»",
			"«Напоминаем: остаток %s ₽.»" % _format_money(WorldState.debt),
			"«Держите темп — и, глядишь, мы ещё поговорим по-человечески.»",
		]
	if paid >= 10_000:
		return [
			"Кредитор: «Вы серьёзно? Первый платёж получен.»",
			"«Остаток: %s ₽. Не останавливайтесь — мы следим за счётом.»" % _format_money(WorldState.debt),
			"«Признаться, в горах на вас уже ставили меньше, чем вы стоите.»",
		]
	return [
		"Кредитор: «Во избежание дальнейших мер настоятельно рекомендуем внести платёж.»",
		"«Остаток: %s ₽. Ждём.»" % _format_money(WorldState.debt),
		"«Долина большая, но расписка длиннее. Начните с малого — хотя бы с тысячи.»",
	]


## Короткая приписка к письму кредитора о сданных заказах долины.
## Пустая строка — заказов ещё не было, приписка не нужна.
func get_contracts_note() -> String:
	var done := int(WorldState.quest_flags.get(FLAG_CONTRACTS_DONE, 0))
	if done <= 0:
		return ""
	return "P.S. По нашим сведениям, заказов долины сдано: %d. Долина вас заметила — и мы тоже." % done


## Открыть свободную игру: финал записан, хозяйство и долина остаются игроку.
func enter_freeplay(ending_id: String) -> bool:
	if not ENDINGS.has(ending_id):
		return false
	WorldState.apply_intent({"action": "set_ending", "ending_id": ending_id})
	WorldState.quest_flags["freeplay"] = true
	_ending_offered = false
	set_step(STEP_FREEPLAY)
	EventBus.ending_chosen.emit(ending_id)
	EventBus.notification.emit("Свободная игра: долина и хозяйство остаются с тобой")
	return true


## Начать историю заново (кнопка «Начать новую историю» на финальном экране).
func start_new_game() -> void:
	WorldState.reset_new_game()
	_ending_offered = false
	set_step(STEP_INTRO)
	EventBus.notification.emit("Новая история началась")


# ---------------------------------------------------------------------------
# Сигналы мира
# ---------------------------------------------------------------------------

func _on_money_changed(_money: int, _debt: int) -> void:
	_check_debt_progress()
	if is_ending_ready():
		_offer_ending()


## Новый день (сон в домике или любой advance_day): просроченные заказы долины
## гаснут, на день появляются свежие. ensure_daily идемпотентен по дню
## (WorldState.quest_flags["contracts_day"]), поэтому refresh() не дублирует заказы.
func _on_day_changed(day: int, _time_of_day: float) -> void:
	ValleyContractsScript.ensure_daily(day)


func _on_machine_crafted(machine_id: String) -> void:
	var step := String(WorldState.quest_step)
	if step == STEP_FIRST_MACHINE:
		if AUTOMATION_MACHINES.has(machine_id):
			set_step(STEP_PAY_DEBT)
		else:
			set_step(STEP_AUTOMATE)
	elif step == STEP_AUTOMATE and AUTOMATION_MACHINES.has(machine_id):
		set_step(STEP_PAY_DEBT)


## Первый сданный заказ долины — повод для благодарности Степана и кредитора.
## Счётчик и флаг пишет ValleyContracts; здесь только сюжетная реакция.
func _on_contract_completed(_contract_id: String, _reward: int) -> void:
	var done := int(WorldState.quest_flags.get(FLAG_CONTRACTS_DONE, 0))
	if done != 1:
		return
	WorldState.quest_flags[FLAG_FIRST_CONTRACT] = true
	EventBus.notification.emit(
		"Степан: «Слышал, первый заказ сдал? Долина запомнит — и кредиторы тоже.»"
	)


## Письма на порогах долга: каждое — один раз, флаг хранится в сейве.
func _check_debt_progress() -> void:
	var paid := WorldState.debt_paid()
	for stage in DEBT_STAGES:
		if paid < int(stage["paid"]):
			continue
		var flag := String(stage["flag"])
		if bool(WorldState.quest_flags.get(flag, false)):
			continue
		WorldState.quest_flags[flag] = true
		EventBus.notification.emit(String(stage["letter"]))
		if String(WorldState.quest_step) == STEP_PAY_DEBT:
			# Обновляем остаток в тексте текущей цели.
			set_step(STEP_PAY_DEBT)


func _offer_ending() -> void:
	if _ending_offered:
		return
	_ending_offered = true
	set_step(STEP_ENDING)
	EventBus.ending_ready.emit()


func _has_automation() -> bool:
	for machine_id in AUTOMATION_MACHINES:
		if WorldState.machines_built.has(machine_id):
			return true
	return false


func _format_money(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	var count := 0
	for i in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = " " + out
	return ("-" if value < 0 else "") + out
