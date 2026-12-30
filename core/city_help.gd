class_name CityHelp
extends RefCounted
## Поручения горожан «принеси предметы» (город, доступны с Акта I).
##
## Состояние — только флаги `WorldState.quest_flags[errand_flag(id)]`, без
## отдельной секции сейва. Скрытная механика: никакого HUD, журнала и
## уведомлений EventBus.notification — игрок видит лишь диалоги жителей.
## Сдача идёт через StoryQuests (руки → тачка → пикап → фургон → пропы рядом;
## без игрока в дереве — запасной путь WorldState.inventory), награда — деньги.
##
## За каждое сданное поручение цена продажи кваса в «Лавке города» (city_sales)
## растёт на +1.5%, а редким сортам — на +2.25% за поручение: множители
## 1 + 0.015*n и 1 + 0.0225*n (см. sale_multiplier).

const StoryQuestsScript := preload("res://core/story_quests.gd")

const FLAG_PREFIX := "city_help_"
const PER_ERRAND := 0.015
const RARE_BONUS := 0.0225
## Редкие сорта: им за поручение идёт RARE_BONUS вместо PER_ERRAND.
const RARE_SORTS: Array[String] = [
	"bottle_kvass_legend", "bottle_kvass_berry", "bottle_kvass_herbal",
]

## Ключ — имя узла NPC в городе (static-жители и ходячие Walker02/Walker05).
## Поручения жителя предлагаются строго по порядку: следующее — после сдачи
## предыдущего. ask/thanks/warm — реплики диалога, items — что принести,
## reward — награда деньгами.
const RESIDENTS: Dictionary = {
	"CitizenFyodor": {
		"errands": [
			{
				"id": "fyodor_classic",
				"items": {"bottle_kvass_classic": 3},
				"reward": 200,
				"ask": [
					"Выручай, квасовар: к вечеру родня нагрянет, а на столе пусто. Нужна твоя классика.",
					"Принеси, сколько прошу, — не пожалеешь.",
				],
				"thanks": [
					"Вот это квас! Спасибо, что не дал ударить в грязь лицом. Держи за труды — и заходи ещё.",
				],
			},
			{
				"id": "fyodor_okroshka",
				"items": {"bottle_kvass_okroshka": 2},
				"reward": 300,
				"ask": [
					"А теперь, если не спешишь, выручи ещё раз: жара стоит, а окрошечного у меня нет.",
					"Окрошечный твой в городе хвалят — вот бы к обеду.",
				],
				"thanks": [
					"Окрошечный — в самый раз! Уважил, спасибо. Будет с чем за стол сесть.",
				],
			},
		],
		"warm": [
			"Твой квас в городе теперь всякий знает. Заходи, для доброго человека у меня всегда место за столом есть.",
			"И не думай, что забыл: соседям тебя расхваливаю. Ты уж вари, вари.",
		],
	},
	"CitizenMarya": {
		"errands": [
			{
				"id": "marya_boards",
				"items": {"boards": 3},
				"reward": 250,
				"ask": [
					"Мастерскую при доме ладим, а досок не хватает. С лесопилки доски добрые идут — привези, заплачу честью.",
				],
				"thanks": [
					"Доски — любо-дорого! Мастеру на радость, и тебе спасибо. Вот твоя плата.",
				],
			},
			{
				"id": "marya_legend",
				"items": {"bottle_kvass_legend": 2},
				"reward": 400,
				"ask": [
					"Ходят слухи, у тебя «Легенда долины» та самая, что на ярмарке хвалили. Достань-ка к воскресному столу — не поскуплюсь.",
				],
				"thanks": [
					"Ах, какой букет! Вот уж уважил купчиху. Спасибо, это тебе за труды.",
				],
			},
		],
		"warm": [
			"Твоя «Легенда» теперь и в городе в цене. Что бы мы без тебя, квасовар, делали?",
			"Заходи, милый. Хороший человек — всегда желанный гость.",
		],
	},
	"CitizenProkhor": {
		"errands": [
			{
				"id": "prokhor_berries",
				"items": {"forest_berries": 3},
				"reward": 200,
				"ask": [
					"Почту разношу по всему городу, а к вечеру захотелось квасу с лесной ягодой. Принеси лесных ягод — у тебя они с долины свежие.",
				],
				"thanks": [
					"Вот спасибо! Теперь и письма разносятся веселее. Держи за заботу.",
				],
			},
		],
		"warm": [
			"Как ягоды в квас кинешь — так и душа отдыхает. Спасибо, выручил по-соседски.",
			"В городе тебя теперь добрым словом поминают. Заходи, письмо от родных не залежалось?",
		],
	},
	"CitizenEgor": {
		"errands": [
			{
				"id": "egor_berry",
				"items": {"bottle_kvass_berry": 2},
				"reward": 350,
				"ask": [
					"Ярмарка на носу, а для почётных гостей нужен сорт не простой. Принеси ягодного твоего — не срамись перед городом, отблагодарю.",
				],
				"thanks": [
					"Уважил, староста доволен! Вот тебе за хлопоты. Праздник будет на славу.",
				],
			},
		],
		"warm": [
			"Твой ягодный на ярмарке первым делом пойдёт. Есть в тебе, квасовар, городская жилка.",
			"Город тебя не забудет, будь уверен. Заходи — староста хоть и строг, а добрым людям рад.",
		],
	},
	"Walker02": {
		"errands": [
			{
				"id": "student_classic",
				"items": {"bottle_kvass_classic": 2},
				"reward": 150,
				"ask": [
					"Простите... студент я, стипендию на книги спустил. Квасом вашим классикой очень хочется подкрепиться перед экзаменом.",
					"Деньги есть, не подумайте!",
				],
				"thanks": [
					"Спасибо огромное! Теперь точно сдам. Вот, как обещал, — держите.",
				],
			},
		],
		"warm": [
			"Экзамены сдал — ваш квас помог! Сокурсникам про вас рассказал, так что ждите гостей.",
			"Как сессия — так я к вам. Спасибо, что выручаете простого студента.",
		],
	},
	"Walker05": {
		"errands": [
			{
				"id": "master_rope",
				"items": {"rope": 2},
				"reward": 150,
				"ask": [
					"На стройке забора верёвка порвалась, а до получки далеко. Не выручишь парой мотков? Я в долгу не останусь.",
				],
				"thanks": [
					"Вот спасибо! Забор простоит теперь. Держи, что обещал, — честно заработано.",
				],
			},
		],
		"warm": [
			"С вашей верёвкой забор — на совесть. Если что по хозяйству подладить — зовите, я мастеровой.",
			"Хороший вы человек, квасовар. В городе таких ценят.",
		],
	},
}


# ---------------------------------------------------------------------------
# Реестр и флаги
# ---------------------------------------------------------------------------

static func errand_flag(errand_id: String) -> String:
	return FLAG_PREFIX + errand_id


static func has_resident(resident: String) -> bool:
	return RESIDENTS.has(resident)


static func errands_of(resident: String) -> Array:
	if not RESIDENTS.has(resident):
		return []
	return (RESIDENTS[resident] as Dictionary).get("errands", [])


static func errand_done(errand_id: String) -> bool:
	return bool(WorldState.quest_flags.get(errand_flag(errand_id), false))


static func total_errands() -> int:
	var total := 0
	for resident in RESIDENTS:
		total += errands_of(String(resident)).size()
	return total


static func errands_done() -> int:
	var done := 0
	for resident in RESIDENTS:
		for errand in errands_of(String(resident)):
			if errand_done(String(errand["id"])):
				done += 1
	return done


static func all_done() -> bool:
	return errands_done() >= total_errands()


## Все поручения жителя сданы (у неизвестного жителя поручений нет — false).
static func resident_done(resident: String) -> bool:
	var errands := errands_of(resident)
	if errands.is_empty():
		return false
	for errand in errands:
		if not errand_done(String(errand["id"])):
			return false
	return true


## Следующее (первое несданное) поручение жителя; {} — все сданы или жителя
## нет в реестре. Порядок в RESIDENTS и задаёт последовательность поручений.
static func next_errand(resident: String) -> Dictionary:
	for errand in errands_of(resident):
		if not errand_done(String(errand["id"])):
			return errand
	return {}


static func next_errand_id(resident: String) -> String:
	var errand := next_errand(resident)
	return String(errand.get("id", "")) if not errand.is_empty() else ""


static func errand_by_id(errand_id: String) -> Dictionary:
	for resident in RESIDENTS:
		for errand in errands_of(String(resident)):
			if String(errand["id"]) == errand_id:
				return errand
	return {}


## Что нужно принести по текущему поручению жителя ({} — поручений нет).
static func items_of(resident: String) -> Dictionary:
	var errand := next_errand(resident)
	return errand.get("items", {}) if not errand.is_empty() else {}


# ---------------------------------------------------------------------------
# Сдача
# ---------------------------------------------------------------------------

## Можно ли уже сдать следующее поручение: все предметы «при себе».
static func can_turn_in(resident: String, tree: SceneTree, origin: Vector3) -> bool:
	var errand := next_errand(resident)
	if errand.is_empty():
		return false
	return StoryQuestsScript.has_items(tree, origin, errand["items"])


## Чего не хватает для следующего поручения жителя (пусто — всё есть).
static func missing_text(resident: String, tree: SceneTree, origin: Vector3) -> String:
	var errand := next_errand(resident)
	if errand.is_empty():
		return ""
	return StoryQuestsScript.missing_text(tree, origin, errand["items"])


## Сдать следующее поручение жителя: списать предметы, начислить деньги, поставить
## флаг и перепроверить условия школы. Без EventBus.notification.
static func turn_in(resident: String, tree: SceneTree, origin: Vector3) -> Dictionary:
	var errand := next_errand(resident)
	if errand.is_empty():
		return {"ok": false, "error": "none"}
	var items: Dictionary = errand["items"]
	if not StoryQuestsScript.consume_items(tree, origin, items):
		return {
			"ok": false,
			"error": "not_enough",
			"missing": StoryQuestsScript.missing_text(tree, origin, items),
		}
	var reward := int(errand["reward"])
	WorldState.apply_intent({"action": "add_money", "amount": reward})
	WorldState.quest_flags[errand_flag(String(errand["id"]))] = true
	EventBus.state_changed.emit("city_help")
	Story.refresh_school_unlock()
	return {
		"ok": true,
		"id": String(errand["id"]),
		"reward": reward,
		"resident_done": resident_done(resident),
		"all_done": all_done(),
	}


## Реплики благодарности за конкретное поручение.
static func thanks_lines(errand_id: String) -> Array:
	var errand := errand_by_id(errand_id)
	if errand.is_empty():
		return []
	return (errand.get("thanks", []) as Array).duplicate()


## Тёплые реплики жителя, когда все его поручения сданы.
static func warm_lines(resident: String) -> Array:
	if not RESIDENTS.has(resident):
		return []
	return ((RESIDENTS[resident] as Dictionary).get("warm", []) as Array).duplicate()


## Реплики-просьбы следующего поручения (без строки «чего не хватает»).
static func ask_lines(resident: String) -> Array:
	var errand := next_errand(resident)
	if errand.is_empty():
		return []
	return (errand.get("ask", []) as Array).duplicate()


# ---------------------------------------------------------------------------
# Бонус к цене «Лавки города»
# ---------------------------------------------------------------------------

## Множитель цены продажи в «Лавке города»: 1 + 0.015*n для любого кваса и
## 1 + 0.0225*n для редких сортов (legend/berry/herbal), n — сдано поручений.
static func sale_multiplier(item_id: String) -> float:
	var step := RARE_BONUS if RARE_SORTS.has(item_id) else PER_ERRAND
	return 1.0 + step * float(errands_done())
