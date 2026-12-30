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
## и партия из 6 бутылок классики для Степана — до неё он награду не платит.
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

## Флаги Акта I («Первый ковш», docs/STORY_50H.md, раздел 2).
const FLAG_NINA_MET := "nina_met"
const FLAG_IGNAT_MET := "ignat_met"
const FLAG_ACT1_LETTER_10K := "act1_letter_10k_shown"
const FLAG_NOTEBOOK_FOUND := "notebook_found"
## Степан отправил игрока искать 3D-страницу тетради за сараем (флаг ставит
## check_act1_finale; сам notebook_found ставит подбор страницы в мире).
const FLAG_STEPAN_SENT_FOR_PAGE := "stepan_sent_for_page"
const FLAG_ACT1_DONE := "act1_done"
## Кат-сцена «Дорога в город» показана (один раз после Акта I, см. world/city/city_intro.gd).
const FLAG_CITY_INTRO_DONE := "city_intro_done"
## Степан выложил канистру после кат-сцены города; пикап заправлен ею (проезд до города).
const FLAG_CANISTER_GIVEN := "canister_given"
const FLAG_PICKUP_FUELED := "pickup_fueled"
## Порог платежа, после которого тетрадь деда становится доступна
## (или первая партия Степану + первый станок).
const ACT1_PAYMENT := 10_000

## Учебные флаги поверх вех (не меняют цепочку вех, только разовые уроки у жителей):
## Нина — дары леса (ягоды/травы для кваса); Степан/Нина/Игнат — доска заказов (+50%);
## Игнат — ключи от пикапа: [E] кузов, [F] сесть и тоннель в лавку.
const FLAG_FORAGE_LESSON := "forage_lesson_done"
const FLAG_CONTRACTS_LESSON := "contracts_lesson_done"
const FLAG_TRUCK_UNLOCKED := "truck_unlocked"

## Акт II: лесопилка, погреб, хутор, итог акта (docs/STORY_50H.md, часть 3).
const FLAG_SAWMILL_CLEARED := "sawmill_cleared"
const FLAG_DAIRY_OPENED := "dairy_opened"
const FLAG_HOMESTEAD_FOUND := "homestead_found"
const FLAG_ACT2_DONE := "act2_done"
## Акт III: холод, купец, личные квесты троицы (часть 2, раздел 6).
const FLAG_COLD_PREP_DONE := "cold_prep_done"
const FLAG_MERCHANT_RIVAL_DONE := "merchant_rival_done"
const FLAG_STEPAN_QUEST_DONE := "stepan_quest_done"
const FLAG_NINA_QUEST_DONE := "nina_quest_done"
const FLAG_IGNAT_QUEST_DONE := "ignat_quest_done"
const FLAG_ACT3_DONE := "act3_done"
## Акт IV: ярмарка, легенда долины, шторм.
const FLAG_LEGEND_RECIPE_UNLOCKED := "legend_recipe_unlocked"
const FLAG_STORM_SURVIVED := "storm_survived"
const FLAG_ACT4_DONE := "act4_done"
## Акт V: своя лавка, визит кредитора.
const FLAG_ROADSIDE_SHOP_OPEN := "roadside_shop_open"
const FLAG_CREDITOR_VISIT_DONE := "creditor_visit_done"
const FLAG_ACT5_DONE := "act5_done"
## Удалённый рынок у дальнего края долины: открывается вместе с Актом IV
## (см. advance_act_if_ready). Сдача там — только с пикапом рядом.
const FLAG_REMOTE_MARKET_OPEN := "remote_market_open"
## Открывает секретную концовку «school» (см. is_school_ending_unlocked()).
const FLAG_SCHOOL_UNLOCKED := "school_unlocked"

## Авто-переход актов: флаг закрытия акта ставится, когда выплачено >= paid
## и предыдущий акт уже закрыт. Проверка в _check_debt_progress().
const ACT_ADVANCES := [
	{"flag": FLAG_ACT2_DONE, "requires": FLAG_ACT1_DONE, "paid": 50_000},
	{"flag": FLAG_ACT3_DONE, "requires": FLAG_ACT2_DONE, "paid": 250_000},
	{"flag": FLAG_ACT4_DONE, "requires": FLAG_ACT3_DONE, "paid": 500_000},
	{"flag": FLAG_ACT5_DONE, "requires": FLAG_ACT4_DONE, "paid": 1_000_000},
]

## Основные станки для секретной концовки школы (все зарегистрированные в data/machines).
const MAIN_MACHINES: Array[String] = [
	"handcart", "label_stamp", "auto_stirrer", "bread_cutter", "auto_bottler",
]

## Явный preload: не зависим от кэша class_name (headless-прогоны и свежие клоны).
const ValleyContractsScript := preload("res://core/contracts.gd")
const ExportOrdersScript := preload("res://core/export_orders.gd")
const StoryQuestsScript := preload("res://core/story_quests.gd")
const CityHelpScript := preload("res://core/city_help.gd")

## Станки, которые закрывают веху автоматизации (Фаза 2.2).
const AUTOMATION_MACHINES: Array[String] = [
	"auto_stirrer", "bread_cutter", "auto_bottler",
]

## Этапы рассрочки (цели для игрока): сколько нужно выплатить до следующего этапа.
## Текст цели и HUD берут текущий этап из get_debt_stage_info().
const DEBT_STAGES := [10_000, 50_000, 250_000, 500_000, 1_000_000]

## Пороги писем кредитора. paid — сколько уже выплачено; flag не даёт письму повториться.
## Тон писем — часть сюжета: от казённого «во избежание мер» к почти человеческому.
const DEBT_LETTERS := [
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
		"paid": 250_000,
		"flag": "debt_stage_250k",
		"letter": "Кредитор: «Получено. Опять. Итого 250 000 ₽, и наш юрист, как выяснилось, тоже пьёт ваш квас.»",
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
	"school": {
		"title": "Открыть школу квасоваров",
		"lines": [
			"Бывший сарай: три верстака, пять учеников. Степан учит слушать бочку, Нина — травы, Игнат — не терять чеки.",
			"Ученица спрашивает, где инструкция. Ты киваешь на Степана: он сидит и не открывает глаз.",
			"«Сойдёт» с первого раза я говорил двоим. Не зазнавайся.",
			"На чистой странице тетради ты пишешь: «Вари с людьми».",
		],
		"continue_label": "Остаться учителем (свободная игра)",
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
			return "поговорить с Дедом Степаном [E]"
		STEP_GROW_RYE:
			return "посадить рожь на грядке и полить её [E] из колодца или ручья; пока рожь зреет — набрать воды, заготовить дрова или осмотреть двор; когда созреет — собрать"
		STEP_FIRST_SALE:
			return "сварить квас из первой ржи: выпечка сухарей → варка → охлаждение → брожение → розлив в бутылку; этикетка — у верстака; продай первую партию из 6 бутылок классики Степану [E]"
		STEP_STEPAN_REWARD:
			return "вернуться к Деду Степану за наградой [E]; платёж по долгу — [R]"
		STEP_FIRST_MACHINE:
			return "собрать первый станок на верстаке в сарае: [E] у верстака, рецепт по чертежу"
		STEP_AUTOMATE:
			return "собрать улучшения для хозяйства и станков — варка и розлив пойдут сами"
		STEP_PAY_DEBT:
			var info := get_debt_stage_info()
			return "Этап %d: выплатить %s ₽ (осталось %s ₽; платёж у Степана [R])" % [
				int(info["stage"]),
				_format_money(int(info["target"])),
				_format_money(int(info["remaining"])),
			]
		STEP_ENDING:
			return "долг закрыт — решить, кем ты стал"
		STEP_FREEPLAY:
			return "свободная игра: жить в долине и варить квас"
		_:
			return step_id.replace("_", " ")


## Текущий этап рассрочки по WorldState.debt_paid(). Этап — номер (с 1) первого
## порога из DEBT_STAGES, который ещё не взят; после последнего — последний.
## Возвращает {stage, target, paid, remaining, label}.
func get_debt_stage_info() -> Dictionary:
	var paid := WorldState.debt_paid()
	var index := DEBT_STAGES.size() - 1
	for i in DEBT_STAGES.size():
		if paid < int(DEBT_STAGES[i]):
			index = i
			break
	var target := int(DEBT_STAGES[index])
	var stage := index + 1
	return {
		"stage": stage,
		"target": target,
		"paid": paid,
		"remaining": maxi(0, target - paid),
		"label": "Этап %d: %s ₽" % [stage, _format_money(target)],
	}


## Платёж по долгу открыт сюжетом: первая продажа случилась (или деньги уже
## шли в долг). До этого HUD не показывает сумму долга и этапы рассрочки —
## игрок ещё не знает ни цифр, ни того, что расчёт вообще открыт.
func is_payment_open() -> bool:
	if bool(WorldState.quest_flags.get("first_sale_done", false)):
		return true
	if WorldState.debt_paid() > 0:
		return true
	var step := String(WorldState.quest_step)
	return step == STEP_STEPAN_REWARD or step == STEP_PAY_DEBT \
		or step == STEP_ENDING or step == STEP_FREEPLAY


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


## Название текущего акта для HUD.
func get_act_label() -> String:
	if _flag(FLAG_ACT4_DONE):
		return "Акт V — Миллион и тишина"
	if _flag(FLAG_ACT3_DONE):
		return "Акт IV — Ярмарка на перевале"
	if _flag(FLAG_ACT2_DONE):
		return "Акт III — Холодные ветра"
	if _flag(FLAG_ACT1_DONE):
		return "Акт II — Ремесло и корни"
	return "Акт I — Первый ковш"


## Закрывает акт, если выплачено >= порога и предыдущий акт уже закрыт.
## Вызывается из _check_debt_progress() (а значит из refresh() и денежных сигналов).
func advance_act_if_ready() -> void:
	var paid := WorldState.debt_paid()
	for advance in ACT_ADVANCES:
		var flag := String(advance["flag"])
		if _flag(flag) or not _flag(String(advance["requires"])):
			continue
		if paid < int(advance["paid"]):
			break
		WorldState.quest_flags[flag] = true
		# Гейтованные узлы (SawmillGate, кат-сцена лесопилки) слушают state_changed,
		# а не опрашивают флаги: без сигнала проём оставался закрытым до перезагрузки.
		EventBus.state_changed.emit(flag)
	# Рынок открывается с Актом IV; флаг ставим отдельно, чтобы он не терялся
	# при остановке цикла выше.
	if _flag(FLAG_ACT3_DONE):
		WorldState.quest_flags[FLAG_REMOTE_MARKET_OPEN] = true


## Удалённый рынок открыт: флаг ИЛИ уже закрытый Акт IV (страховка для старых сейвов).
func is_remote_market_open() -> bool:
	return _flag(FLAG_REMOTE_MARKET_OPEN) or _flag(FLAG_ACT3_DONE)


## Секретная концовка «school»: закрыты квесты троицы, собраны основные станки
## и сданы все поручения горожан (или флаг school_unlocked уже выставлен —
## старые сейвы остаются открытыми).
func is_school_ending_unlocked() -> bool:
	if _flag(FLAG_SCHOOL_UNLOCKED):
		return true
	return _school_conditions_met()


## Ставит school_unlocked, как только выполнены условия школы. Флаг попадает в сейв,
## так что концовка не теряется после загрузки. Вызывается из refresh(), при крафте
## станка и после сдачи поручения горожанину (CityHelp.turn_in).
func refresh_school_unlock() -> void:
	if _flag(FLAG_SCHOOL_UNLOCKED):
		return
	if _school_conditions_met():
		WorldState.quest_flags[FLAG_SCHOOL_UNLOCKED] = true


func _school_conditions_met() -> bool:
	if not CityHelpScript.all_done():
		return false
	if not (_flag(FLAG_STEPAN_QUEST_DONE) and _flag(FLAG_NINA_QUEST_DONE) and _flag(FLAG_IGNAT_QUEST_DONE)):
		return false
	for machine_id in MAIN_MACHINES:
		if not WorldState.machines_built.has(machine_id):
			return false
	return true


## Однократно отправляет игрока за страницей тетради: первая партия продана
## Степану (first_sale_done) И собран хотя бы один станок, ИЛИ выплачено
## >= 10 000 ₽. Сам notebook_found здесь НЕ ставится: страницу игрок находит
## в мире (world/landmarks/notebook_page.gd), и уже подбор ставит флаг.
func check_act1_finale() -> void:
	if bool(WorldState.quest_flags.get(FLAG_NOTEBOOK_FOUND, false)):
		return
	if bool(WorldState.quest_flags.get(FLAG_STEPAN_SENT_FOR_PAGE, false)):
		return
	var first_batch := bool(WorldState.quest_flags.get("first_sale_done", false))
	var first_machine := not WorldState.machines_built.is_empty()
	if WorldState.debt_paid() < ACT1_PAYMENT and not (first_batch and first_machine):
		return
	# Дед идёт звать к 3D-странице тетради: флаг держит цель поиска в сейве,
	# а notebook_found выставит сама страница, когда игрок её подберёт.
	WorldState.quest_flags[FLAG_STEPAN_SENT_FOR_PAGE] = true
	EventBus.notification.emit("Дед Степан ждёт во дворе — хочет показать старую тетрадь.")


## Перечитать состояние после загрузки сейва / сброса партии.
func refresh() -> void:
	_ending_offered = false
	# Заказы долины: на новом дне их стоит добрать даже без захода в лавку.
	ValleyContractsScript.ensure_daily(WorldState.day)
	# Экспортные заказы города (после лесопилки) — так же по дням.
	ExportOrdersScript.ensure_daily(WorldState.day)
	# Страховка для старых сейвов: рожь уже собрана, а веха застряла на grow_rye.
	if String(WorldState.quest_step) == STEP_GROW_RYE \
			and bool(WorldState.quest_flags.get(FLAG_RYE_HARVESTED, false)):
		_advance_after_rye()
	_check_debt_progress()
	check_act1_finale()
	refresh_school_unlock()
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
	check_act1_finale()
	if is_ending_ready():
		_offer_ending()


## Новый день (сон в домике или любой advance_day): просроченные заказы долины
## гаснут, на день появляются свежие. ensure_daily идемпотентен по дню
## (WorldState.quest_flags["contracts_day"]), поэтому refresh() не дублирует заказы.
func _on_day_changed(day: int, _time_of_day: float) -> void:
	ValleyContractsScript.ensure_daily(day)
	ExportOrdersScript.ensure_daily(day)
	check_act1_finale()
	StoryQuestsScript.maybe_start_storm()


func _on_machine_crafted(machine_id: String) -> void:
	refresh_school_unlock()
	check_act1_finale()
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
	check_act1_finale()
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
	for stage in DEBT_LETTERS:
		if paid < int(stage["paid"]):
			continue
		var flag := String(stage["flag"])
		if bool(WorldState.quest_flags.get(flag, false)):
			continue
		WorldState.quest_flags[flag] = true
		if flag == "debt_stage_10k":
			WorldState.quest_flags[FLAG_ACT1_LETTER_10K] = true
		EventBus.notification.emit(String(stage["letter"]))
		if String(WorldState.quest_step) == STEP_PAY_DEBT:
			# Обновляем остаток в тексте текущей цели.
			set_step(STEP_PAY_DEBT)
	advance_act_if_ready()
	# Акт IV: после летней ярмарки (fair_stage >= 2) начинается большой шторм.
	StoryQuestsScript.maybe_start_storm()


func _offer_ending() -> void:
	if _ending_offered:
		return
	_ending_offered = true
	set_step(STEP_ENDING)
	EventBus.ending_ready.emit()


func _flag(flag: String) -> bool:
	return bool(WorldState.quest_flags.get(flag, false))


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
