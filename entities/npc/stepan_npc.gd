class_name StepanNpc
extends InteractableBase
## Дед Степан — единственный NPC вертикального среза. Стоит у своей мастерской.
##
## Скрытое обучение вместо туториал-оверлея: первый разговор выдаёт стартовый
## набор и коротко объясняет, где грядки, ручей и станки. Первую партию из
## 6 бутылок классики Степан покупает сам по цене лавки (флаг first_sale_done),
## а следующим разговором платит 1 000 ₽ и отдаёт чертёж штампа этикеток.
##
## Силуэт — процедурная модель KvassModels.build_stepan_npc(): ~1.75 м,
## слита по материалам (несколько draw calls), в лоу-поли стиле долины.

const STARTER_ITEMS := {
	"rye_seeds": 4,
	"yeast": 3,
	"empty_bottle": 12,
	"rye_grain": 2,
	# Удобрение больше не покупается (маркетплейс убран) — стартовый запас на грядки.
	"fertilizer": 3,
}
## Стартовый набор больше не прячется в инвентарь: Степан раскладывает его
## физическими пропами веером перед собой. Группа-метка делает спавн
## идемпотентным — повторный разговор не дублирует предметы.
const STARTER_PROP_GROUP := "stepan_starter_prop"
## Канистра для пикапа: отдельная группа, чтобы не сбивать раскладку стартового набора.
const CANISTER_PROP_GROUP := "stepan_canister_prop"
const CANISTER_ITEM_ID := "canister"
const CANISTER_SIDE_OFFSET := 1.25
## Веер: два ряда по дуге перед NPC, чтобы 24 предмета не лежали кучей.
const STARTER_FAN_RADIUS := 1.22
const STARTER_FAN_ROW_GAP := 0.55
const STARTER_FAN_SPREAD_DEG := 52.0
## Подъём над землёй: тело чуть падает и укладывается само (как у пропов Valley).
const STARTER_GROUND_LIFT := 0.25
const REWARD_MONEY := 1000
const REWARD_BLUEPRINT := "label_stamp"
## Первая партия, которую Степан покупает по цене лавки.
const FIRST_BATCH_SIZE := 6
const FIRST_BATCH_ITEM := "bottle_kvass_classic"
## Цена и формула — из ShopUi, чтобы Степан платил столько же, сколько лавка.
const ShopUiScript := preload("res://ui/shop_ui.gd")
## Секунд на плавный разворот к игроку при разговоре: он не должен говорить
## спиной, даже если игрок подошёл со стороны сруба.
const TURN_DURATION := 0.35

## Окно платежа по долгу грузим явным preload: не зависим от кэша class_name.
const DebtUiScript := preload("res://ui/debt_ui.gd")
## Физический предмет мира: стартовый набор лежит на земле, а не в «рюкзаке».
const PhysPropScript := preload("res://entities/physics/phys_prop.gd")
## Кат-сцена «Дорога в город»: один раз после закрытия диалога с Актом I.
const CityIntroScript := preload("res://world/city/city_intro.gd")

const FLAG_INTRO := "stepan_intro_done"
const FLAG_REWARD := "stepan_reward_paid"
const FLAG_FIRST_SALE := "first_sale_done"
## Степан отправил игрока искать страницу тетради (после первой партии и станка
## или 10 000 ₽, до находки).
const FLAG_SENT_FOR_PAGE := "stepan_sent_for_page"
const StoryQuestsScript := preload("res://core/story_quests.gd")

## Личный квест Степана «Колодец и колесо» (Акт III, личный квест для школы):
## пока колодец не почищен и колесо Матвея не поставлено — Степан просит.
const STEPAN_QUEST_LINES := {
	"start": [
		"Слышал, колодец во дворе мутнеет? Ещё с той поры, как на карьере гремели. Вода уходит — значит, жила забилась.",
		"Почисти колодец: две верёвки и две ткани, обвяжись — и вычерпай ил. [R] у колодца.",
	],
	"well": [
		"Колодец чист? Добро. Теперь второе: на ручье вмёрзло старое колесо Матвея.",
		"Поставь его на место — две доски и одна улучшенная доска. Колесо снова закрутится, и вода пойдёт как надо.",
	],
	"wheel": [
		"Колодец чист, а колесо Матвея всё ждёт. Две доски и одна улучшенная доска — и оно снова закрутится на ручье.",
	],
	"done": [
		"Колесо крутится… Я этот родник чуть не убил. Теперь постерегу.",
		"Спасибо, сосед. Дверь моего дома для тебя всегда открыта.",
	],
}

## Завязка: долг в миллион — старый кредит прежнего хозяина хутора, долина —
## далеко от банков, квас — самый быстрый честный заработок. Дальше — шаги.
const INTRO_LINES: Array[String] = [
	"А, сосед! Миллион долга за хутором — это старый кредит прежнего хозяина. Тебе его оставили, и разгребать тебе.",
	"Долина тихая и далеко от банков. Здесь никто не спросит, откуда ты приехал, — зато и отсиживаться не выйдет.",
	"Квас — самый быстрый честный заработок: вода, рожь и время. Жара идёт, а долг ждать не станет.",
	"Грядки за домом, шесть штук. Семена есть — посади и полей из колодца или ручья. Потом печь, котёл, бочка, продажа.",
]

const REMINDER_LINES: Array[String] = [
	"Рожь растёт не по щучьему веленью. Посади, полей, дай ей день-другой.",
	"Печь, котёл, бочка — всё под моим навесом. Приноси что выросло.",
	"Нужна первая партия — шесть бутылок классики. Принеси, куплю по той же цене, что в лавке.",
	"И не забудь: лом и брёвна в сарае, чертежи там же. Верстак сам себя не соберёт.",
]

const REWARD_LINES: Array[String] = [
	"Продал первую?! Вот это по-нашему.",
	"Держи тысячу — уговор дороже денег. И чертёж моего штампа: будешь свой рисунок на всю партию отпечатывать.",
	"Штамп собери на верстаке в сарае. Материалы там же, под ногами.",
	"Дальше — автоматизация, брат: улучшения для станков, чтобы руки беречь.",
	"А долг гаси частями. Деньги неси мне — нажми [R] рядом со мной, я передам кредиторам.",
]

## Подсказки после награды: только ближайшие дела — станки, тара и этикетки.
## Дальние затеи (дары за мостом, котёл, транспорт) игрок узнаёт сам.
const NUDGE_LINES: Array[String] = [
	"Смотри дальше: чем больше станков в хозяйстве, тем быстрее идёт варка и розлив — с них и выручка.",
	"Бутылки разливай у мастерской, а этикетки печатай на столе этикеток под навесом: этикетка — для красоты и порядка.",
	"Загляни к соседям, когда управишься: у каждого в долине своё хозяйство и свой разговор.",
]

const FIRST_MACHINE_LINES: Array[String] = [
	"Верстак в сарае, чертёж у тебя. Собери первый станок — начни со штампа.",
	"Станок — это не роскошь, а время. Пока руки заняты, голова должна думать о следующей партии.",
	"Материалы: берёза, сосна, лом, ткань, верёвка. Всё в сарае лежит.",
]

const AUTOMATE_LINES: Array[String] = [
	"Штамп — хорошо. Теперь автоматика: собери улучшения для хозяйства и станков, чтобы варка и розлив шли сами.",
	"Чертежи ищи у людей: у каждого мастера своя затея, а что-то валяется по сараям и у розлива.",
	"Когда поток пойдёт сам — сможешь варить больше, чем руками. Тогда и до миллиона недалеко.",
]

const PAY_DEBT_LINES: Array[String] = [
	"Долг — дело долгое, но ты уже не тот, что приехал с пустыми руками.",
	"Неси деньги мне: [R] — внести платёж. Можно частями: тысяча, десять тысяч — кредиторы считают.",
	"Как наберётся на порог — напишут. Тон писем меняется, ты заметишь.",
]

## Реплики на шаге pay_debt по фактически выплаченному (пороги Story.DEBT_STAGES):
## до 10k — тетрадь и первый платёж, дальше — намёки на Акт II–V.
const PAY_DEBT_STAGE_LINES := {
	"under_10k": [
		"Первый десяток тысяч — он самый тяжёлый: с него кредитор впервые поднимет голову и напишет тебе письмо.",
		"Наберёшь десять — приходи, у меня для тебя тетрадь дедова припрятана. А там и до лесопилки рукой подать.",
	],
	"10k": [
		"Десять тысяч уже в деле, тетрадь при тебе. За западным тоннелем — лесопилка, да тоннель камнями завалило.",
		"Наберёшь пятьдесят тысяч — завал в тоннеле разберут, и доски пойдут. Доски — это ящики, навесы и всё хозяйство, что держится гвоздём.",
		"До пятидесяти тысяч доберёшься — считай, Акт II закрыт.",
	],
	"50k": [
		"Пятьдесят тысяч! Тоннель к лесопилке открыт — ступай, разбери завал брёвен во дворе.",
		"Брёвна — в штабель, а там и пилорама доски даст. Доски — это ящики, навесы и парник.",
		"Накопишь двести пятьдесят — зима на перевале сама напомнит, что Акт III не за горами.",
	],
	"250k": [
		"Двести пятьдесят тысяч — половина пути. Зима на перевале позади, купец тебя не перехитрил.",
		"Теперь оглянись на усадьбу: старый хутор не просто брёвна, за ним — корни твоей долины.",
		"Кредитор уже пишет не казённо, а по-человечески. Ещё двести пятьдесят — и заговорит как сосед.",
	],
	"500k": [
		"Полмиллиона на счету! Кредитор в письмах уже не грозит, а почти кланяется.",
		"Остался последний рывок: своя лавка у дороги да визит кредитора. Тут и решится — город или долина.",
		"Наберёшь миллион — сам всё поймёшь. А пока не сбавляй: квас ждать не любит.",
	],
	"1m": [
		"Миллион закрыт. Кредитор уехал, долг остался в бумагах, а ты — здесь.",
		"Теперь выбирай: город или долина. Оба пути твои, я тебе не судья.",
	],
}

## Короткий отклик на шаге pay_debt, когда акт II–V уже закрыт.
const ACT_DEBT_LINES := {
	"act2_done": [
		"Лесопилка и усадьба — Акт II позади, двор стоит на досках твоего труда.",
		"Дальше холод и купцы: зима на перевале не спросит, готов ли ты.",
	],
	"act3_done": [
		"Зиму пережил, купца не испугался — Акт III закрыт.",
		"Впереди ярмарка: там судьи и люди, покажи, что умеешь.",
	],
	"act4_done": [
		"Ярмарка позади, золотой знак на бутылке — Акт IV за тобой.",
		"Остался последний шаг: долг до конца, лавка у дороги и кредитор на пороге.",
	],
	"act5_done": [
		"Миллион закрыт, кредитор уехал — Акт V позади.",
		"Теперь твой черёд: город или долина. Дверь не закрывай.",
	],
}

## Завал на лесопилке расчищен, а Акт II ещё не закрыт — Степан это заметил.
const SAWMILL_CLEARED_LINES: Array[String] = [
	"Слышал, завал на лесопилке разобрал? Теперь там доски пойдут — одна к одной.",
	"Доски — это ящики, навесы и новый сарай. Хозяйство с них и растёт.",
]
const FLAG_SAWMILL_GREETED := "stepan_sawmill_greeted"

const DEBT_CLEARED_LINES: Array[String] = [
	"Слышал, долг закрыт. Не поздравляю — тут не с чем поздравлять, просто работа сделана.",
	"Теперь решай сам: остаться в долине или вернуться в город. Оба пути — твои.",
	"А если останешься — печь твоя, ручей твой. Вари. В горах квас всегда нужен.",
]

const FREEPLAY_LINES: Array[String] = [
	"Живёшь? Вот и славно. Квас — дело неспешное.",
	"Заходи, когда будет что показать. Или просто посидеть на скамейке.",
]

const CALM_LINES: Array[String] = [
	"Квас — дело неспешное. Напористый квас — это уже не квас.",
	"Заходи, когда будет что показать. Или просто посидеть на скамейке.",
]

## Финал Акта I: тетрадь деда с тремя вырванными страницами.
const NOTEBOOK_LINES: Array[String] = [
	"Ты: «Степан Ильич, что за карьер? Тетрадь под половицей нашёл, три страницы вырваны».",
	"(перестаёт строгать) Где взял?.. «М. Хлеб, вода, время». Матвеева.",
	"Значит, кому-то надо было. Убери тетрадку от сырости.",
	"И вари по первой странице — по остальным тебе рано.",
]

## Игрок выплатил 10 000 ₽, но тетрадь ещё не найдена: Степан шлёт за страницей.
const PAGE_SEARCH_LINES: Array[String] = [
	"Ты: «Степан Ильич, я набрал 10 000 ₽. Ты говорил про тетрадь — что дальше?»",
	"Страница не у меня. Поищи её за станками, у стены мастерской, или под брёвнами у дома. Найдёшь — приходи, тогда и поговорим.",
]

## Тёплая реплика Степана при первом разговоре после закрытия акта (II–V).
## Показывается один раз на самом высоком закрытом акте; см. _pending_act_flag().
const ACT_GREETED_SUFFIX := "_greeted"
const ACT_GREETINGS := {
	"act2_done": [
		"Смотрю на твой двор и радуюсь. Ящики по двенадцать, сухарорезка гудит — это уже хозяйство, а не огород.",
		"Накладную из санатория не выбрасывай. Пригодится, когда будешь ящики считать.",
	],
	"act3_done": [
		"Зима на перевале, а у тебя в мастерской тепло. Вот это и называется — свой дом.",
		"Конопатку не забывай: щель свистит тише, но не молчит. Заткни её — и вой ветра стихнет.",
	],
	"act4_done": [
		"Ярмарка — не лавка. Там судьи, там люди смотрят. Ты не тушевался — молодец.",
		"Золотой знак на бутылке, а квас всё тот же. Клеймо клеймом, вкус вкусом.",
	],
	"act5_done": [
		"Миллион — цифра. А вот что ты людей квасом накормил — это уже не цифра.",
		"Скоро решишь: город или долина. Оба пути твои. Я одно скажу — дверь не закрывай.",
	],
}

var _dialog: MinigameBase = null
var _debt_ui: MinigameBase = null
var _turn_tween: Tween = null
## Диалог закрыл Акт I — после его закрытия один раз играем кат-сцену города.
var _city_intro_pending := false
## Плановые точки, которые раскладка назначила стартовым пропам при спавне.
var starter_spawn_positions: Array[Vector3] = []


func _ready() -> void:
	super._ready()
	_build_collision()
	_build_body()
	_sync_canister.call_deferred()


func _physics_process(_delta: float) -> void:
	# Флаг city_intro_done ставит кат-сцена (в т.ч. из Valley); ловим его появлением пропа.
	_sync_canister()


## Канистра от Степана: одна, после кат-сцены города. Флаг canister_given не даёт
## ей появиться повторно; при загрузке уже сыгранной сцены срабатывает сразу.
func _sync_canister() -> void:
	if get_tree() == null:
		return
	if bool(WorldState.quest_flags.get(Story.FLAG_CANISTER_GIVEN, false)):
		return
	if not bool(WorldState.quest_flags.get(Story.FLAG_CITY_INTRO_DONE, false)):
		return
	if get_tree().get_first_node_in_group(CANISTER_PROP_GROUP) != null:
		WorldState.quest_flags[Story.FLAG_CANISTER_GIVEN] = true
		return
	var parent := get_tree().current_scene
	if parent == null:
		parent = get_parent()
	if parent == null:
		return
	var right := global_transform.basis.x
	right.y = 0.0
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	right = right.normalized()
	var spot := global_position + right * CANISTER_SIDE_OFFSET
	spot.y = _ground_height(spot.x, spot.z) + STARTER_GROUND_LIFT
	var prop := PhysPropScript.new() as RigidBody3D
	if prop == null:
		return
	prop.set("item_id", CANISTER_ITEM_ID)
	prop.name = "CanisterProp"
	prop.set("meta", {"from_world": true})
	parent.add_child(prop)
	prop.global_position = spot
	prop.add_to_group(CANISTER_PROP_GROUP)
	WorldState.quest_flags[Story.FLAG_CANISTER_GIVEN] = true


func get_prompt(_player: Node) -> String:
	return "[E] Поговорить с Дедом Степаном"


## Пока долг не закрыт и есть деньги — Степан принимает платёж по [R].
func get_alt_prompt(_player: Node) -> String:
	if _dialog != null or _debt_ui != null:
		return ""
	if WorldState.debt <= 0 or WorldState.money <= 0:
		return ""
	return "[R] Внести платёж по долгу (%s ₽ на руках)" % _format_money(WorldState.money)


func interact(player: Node) -> void:
	if _dialog != null or _debt_ui != null:
		return
	_face_player(player)

	# Шторм (Акт IV): Степан бесплатно латает один из сломанных станков.
	if StoryQuestsScript.storm_active():
		var fixed := StoryQuestsScript.help_repair_station()
		if not fixed.is_empty():
			_show_dialog(["Слышал, ветром печь и котёл повалило? Я подлатал, где расшаталось. Счёт? Убери."])
			return

	var lines: Array = []
	if not bool(WorldState.quest_flags.get(FLAG_INTRO, false)):
		_grant_starter_kit()
		lines = INTRO_LINES.duplicate()
	elif bool(WorldState.quest_flags.get(FLAG_FIRST_SALE, false)) \
			and not bool(WorldState.quest_flags.get(FLAG_REWARD, false)):
		_grant_reward()
		lines = REWARD_LINES.duplicate()
		lines.append_array(NUDGE_LINES)
	elif bool(WorldState.quest_flags.get(Story.FLAG_NOTEBOOK_FOUND, false)) \
			and not bool(WorldState.quest_flags.get(Story.FLAG_ACT1_DONE, false)):
		WorldState.quest_flags[Story.FLAG_ACT1_DONE] = true
		# Личный квест Степана (stepan_quest_done) теперь закрывается в Акте III
		# («Колодец и колесо»), а не тетрадью.
		WorldState.quest_flags[FLAG_SENT_FOR_PAGE] = false
		# Флаг поставлен напрямую, а гейтованные чертежи (BlueprintPickup) слушают
		# именно state_changed: без сигнала чертёж разливочного станка оставался
		# скрытым до перезагрузки сейва.
		EventBus.state_changed.emit(Story.FLAG_ACT1_DONE)
		EventBus.notification.emit("Акт I завершён: Первый ковш")
		get_tree().call_group("city_gate", "refresh")
		_city_intro_pending = true
		lines = NOTEBOOK_LINES.duplicate()
	elif not bool(WorldState.quest_flags.get(Story.FLAG_NOTEBOOK_FOUND, false)) \
			and WorldState.debt_paid() >= Story.ACT1_PAYMENT:
		WorldState.quest_flags[FLAG_SENT_FOR_PAGE] = true
		lines = PAGE_SEARCH_LINES.duplicate()
	elif not bool(WorldState.quest_flags.get(FLAG_FIRST_SALE, false)):
		var sold := _try_sell_first_batch()
		lines = sold if not sold.is_empty() else REMINDER_LINES.duplicate()
	elif bool(WorldState.quest_flags.get(Story.FLAG_SAWMILL_CLEARED, false)) \
			and not bool(WorldState.quest_flags.get(Story.FLAG_ACT2_DONE, false)) \
			and not bool(WorldState.quest_flags.get(FLAG_SAWMILL_GREETED, false)):
		WorldState.quest_flags[FLAG_SAWMILL_GREETED] = true
		lines = SAWMILL_CLEARED_LINES.duplicate()
	elif StoryQuestsScript.stepan_quest_ready():
		lines = _stepan_quest_lines()
	elif _pending_act_flag() != "":
		var act_flag := _pending_act_flag()
		WorldState.quest_flags[act_flag + ACT_GREETED_SUFFIX] = true
		lines = (ACT_GREETINGS[act_flag] as Array).duplicate()
	elif WorldState.debt <= 0:
		# HUD уже показывает финал; если игрок успел подойти — говорим по-человечески.
		lines = (FREEPLAY_LINES if WorldState.is_freeplay() else DEBT_CLEARED_LINES).duplicate()
	else:
		lines = _goal_lines()

	_show_dialog(lines)


func alt_interact(player: Node) -> void:
	if _dialog != null or _debt_ui != null:
		return
	if WorldState.debt <= 0 or WorldState.money <= 0:
		return
	_face_player(player)
	_open_debt_ui(player)


## Плавный разворот к игроку по горизонтали: модель смотрит в +Z, поэтому
## целевой yaw — atan2(dx, dz). Кратчайший путь через wrapf, чтобы из -170° в
## +170° он не крутился почти на полный оборот. Вызывается на [E]/[R] — Степан
## никогда не говорит спиной, даже если игрок подошёл со стороны сруба.
func _face_player(player: Node) -> void:
	var target := player as Node3D
	if target == null:
		return
	var to := target.global_position - global_position
	to.y = 0.0
	if to.length_squared() < 0.0001:
		return
	var target_yaw := atan2(to.x, to.z)
	var delta := wrapf(target_yaw - rotation.y, -PI, PI)
	if absf(delta) < deg_to_rad(2.0):
		rotation.y = target_yaw
		return
	if _turn_tween != null and _turn_tween.is_valid():
		_turn_tween.kill()
	_turn_tween = create_tween()
	_turn_tween.tween_property(self, "rotation:y", rotation.y + delta, TURN_DURATION) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Флаг самого высокого закрытого акта (II–V), если Степан ещё не говорил о нём.
## Пустая строка — либо ничего не закрыто, либо реплика уже была сказана.
func _pending_act_flag() -> String:
	for act_flag in ["act5_done", "act4_done", "act3_done", "act2_done"]:
		if not bool(WorldState.quest_flags.get(act_flag, false)):
			continue
		if bool(WorldState.quest_flags.get(act_flag + ACT_GREETED_SUFFIX, false)):
			return ""
		return act_flag
	return ""


## Личный квест Степана: колодец и колесо Матвея (Акт III).
func _stepan_quest_lines() -> Array:
	var stage := StoryQuestsScript.stepan_quest_stage()
	if stage < 1:
		StoryQuestsScript.stepan_quest_start()
		return (STEPAN_QUEST_LINES["start"] as Array).duplicate()
	var well_done := bool(WorldState.quest_flags.get("stepan_well_cleaned", false))
	var wheel_done := bool(WorldState.quest_flags.get("stepan_wheel_fixed", false))
	if well_done and wheel_done:
		StoryQuestsScript.stepan_quest_turn_in()
		return (STEPAN_QUEST_LINES["done"] as Array).duplicate()
	if not well_done:
		return (STEPAN_QUEST_LINES["start"] as Array).duplicate()
	return (STEPAN_QUEST_LINES["wheel"] as Array).duplicate()


## Текущая цель словами Степана — игрок всегда понимает, что делать дальше.
func _goal_lines() -> Array:
	match String(WorldState.quest_step):
		"first_machine":
			return FIRST_MACHINE_LINES.duplicate()
		"automate":
			return AUTOMATE_LINES.duplicate()
		"pay_debt":
			return _pay_debt_lines()
		"ending_choice":
			return PAY_DEBT_LINES.duplicate()
		"freeplay":
			return FREEPLAY_LINES.duplicate()
		_:
			return CALM_LINES.duplicate()


## Реплика на шаге pay_debt: сначала короткий отклик по закрытому акту (II–V),
## иначе — по фактически выплаченной сумме (пороги Story.DEBT_STAGES).
func _pay_debt_lines() -> Array:
	for act_flag in ["act5_done", "act4_done", "act3_done", "act2_done"]:
		if bool(WorldState.quest_flags.get(act_flag, false)):
			return (ACT_DEBT_LINES[act_flag] as Array).duplicate()
	var paid := WorldState.debt_paid()
	var key := "under_10k"
	if paid >= 1_000_000:
		key = "1m"
	elif paid >= 500_000:
		key = "500k"
	elif paid >= 250_000:
		key = "250k"
	elif paid >= 50_000:
		key = "50k"
	elif paid >= 10_000:
		key = "10k"
	return (PAY_DEBT_STAGE_LINES[key] as Array).duplicate()


# ---------------------------------------------------------------------------
# Награды
# ---------------------------------------------------------------------------

## Первый разговор: стартовый набор не выдаётся в инвентарь, а раскладывается
## физическими предметами на земле перед Степаном — ни один предмет не живёт в
## «невидимом рюкзаке». Взять его игрок может обычным [E].
func _grant_starter_kit() -> void:
	WorldState.quest_flags[FLAG_INTRO] = true
	_spawn_starter_props()
	Story.set_step(Story.STEP_GROW_RYE)
	EventBus.notification.emit("Дед Степан разложил стартовый набор во дворе рядом с собой")


## Веер из PhysProp перед Степаном: две дуги, предметы садятся на terrain_height.
## Идемпотентно по группе STARTER_PROP_GROUP — второй разговор ничего не плодит.
func _spawn_starter_props() -> void:
	if get_tree() == null or get_tree().get_first_node_in_group(STARTER_PROP_GROUP) != null:
		return
	var parent := get_tree().current_scene
	if parent == null:
		parent = get_parent()
	if parent == null:
		return

	# Разворачиваем словарь qty в плоский список id: одна вещь — одно тело.
	var item_ids: Array[String] = []
	for item_id in STARTER_ITEMS:
		for _copy in range(int(STARTER_ITEMS[item_id])):
			item_ids.append(String(item_id))
	if item_ids.is_empty():
		return

	# Перед Степаном: модель смотрит в +Z, к моменту выдачи он уже повёрнут к игроку.
	var forward := global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = Vector3.FORWARD
	forward = forward.normalized()

	starter_spawn_positions.clear()
	var row_count := ceili(float(item_ids.size()) / 2.0)
	for index in item_ids.size():
		var row := index % 2
		var column := floori(float(index) / 2.0)
		var t := 0.5 if row_count <= 1 else float(column) / float(row_count - 1)
		var angle := deg_to_rad(lerpf(-STARTER_FAN_SPREAD_DEG, STARTER_FAN_SPREAD_DEG, t))
		var radius := STARTER_FAN_RADIUS + float(row) * STARTER_FAN_ROW_GAP
		var spot := global_position + forward.rotated(Vector3.UP, angle) * radius
		spot.y = _ground_height(spot.x, spot.z) + STARTER_GROUND_LIFT

		var prop := PhysPropScript.new() as RigidBody3D
		if prop == null:
			continue
		prop.set("item_id", item_ids[index])
		prop.name = "StarterProp_%s_%d" % [item_ids[index], index]
		prop.set("meta", {"from_world": true, "starter": true})
		parent.add_child(prop)
		prop.global_position = spot
		prop.add_to_group(STARTER_PROP_GROUP)
		starter_spawn_positions.append(spot)


## Высота земли в точке: terrain_height у ValleyBuilder (ищем вверх по дереву,
## как HandcartProp/PickupTruck). Нет долины — плоская земля y = 0.
func _ground_height(x: float, z: float) -> float:
	var node: Node = get_parent()
	while node != null:
		var builder := node.get_node_or_null("ValleyBuilder")
		if builder != null and builder.has_method("terrain_height"):
			return float(builder.call("terrain_height", x, z))
		node = node.get_parent()
	return 0.0


## Первая партия: 6 бутылок классики рядом со Степаном (руки/тачка/пикап/земля)
## уходят ему по цене лавки — 6 × ShopUi.price_for(batch_quality). Пустой массив —
## партии не хватило, разговор идёт по REMINDER_LINES.
func _try_sell_first_batch() -> Array:
	var tree := get_tree()
	if ItemAccess.count_near(tree, global_position, FIRST_BATCH_ITEM, FIRST_BATCH_SIZE) < FIRST_BATCH_SIZE:
		return []
	if ItemAccess.consume_near(tree, global_position, FIRST_BATCH_ITEM, FIRST_BATCH_SIZE) < FIRST_BATCH_SIZE:
		return []
	var price := ShopUiScript.price_for(WorldState.batch_quality)
	var total := price * FIRST_BATCH_SIZE
	# Флаг до add_money: money_changed сразу проверит финал Акта I.
	WorldState.quest_flags[FLAG_FIRST_SALE] = true
	WorldState.apply_intent({"action": "add_money", "amount": total})
	Story.set_step(Story.STEP_STEPAN_REWARD)
	EventBus.notification.emit("Первая партия продана Степану!")
	return _first_batch_lines(price, total)


## Ремарка к сумме за первую партию: сумма уже начислена.
func _first_batch_lines(price: int, total: int) -> Array:
	return [
		"Шесть бутылок классики — партия что надо. Беру по %d ₽ за штуку, вот твои %s ₽." % [
			price, _format_money(total)],
		"Деньги считаны. Заходи — будет ещё уговор за первую продажу.",
	]


func _grant_reward() -> void:
	WorldState.quest_flags[FLAG_REWARD] = true
	WorldState.apply_intent({"action": "add_money", "amount": REWARD_MONEY})
	WorldState.apply_intent({"action": "unlock_blueprint", "machine_id": REWARD_BLUEPRINT})
	WorldState.quest_flags["bp_label_stamp_known"] = true
	# Дальше — станок, автоматика и долг: цель подбирается по хозяйству игрока.
	Story.goal_after_reward()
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
	if _city_intro_pending:
		_city_intro_pending = false
		_maybe_play_city_intro()


## Кат-сцена «Дорога в город» сразу после диалога, закрывшего Акт I.
## Проём уже открыт (call_group "city_gate", "refresh" в interact).
func _maybe_play_city_intro() -> void:
	if get_tree() == null or not CityIntroScript.should_play():
		return
	var host: Node = get_tree().current_scene
	if host == null:
		host = get_tree().root
	var camera := Camera3D.new()
	camera.name = "CityIntroCamera"
	host.add_child(camera)
	CityIntroScript.play(camera, Callable())


# ---------------------------------------------------------------------------
# Платёж по долгу
# ---------------------------------------------------------------------------

func _open_debt_ui(player: Node) -> void:
	var game := DebtUiScript.new() as MinigameBase
	if game == null:
		return
	game.name = "StepanDebtUi"
	game.finished.connect(_on_debt_ui_finished)
	game.cancelled.connect(_on_debt_ui_finished)
	_debt_ui = game

	var layer := get_tree().get_first_node_in_group(StationInteractable.MINIGAME_LAYER_GROUP)
	if layer != null:
		layer.add_child(game)
	else:
		get_tree().root.add_child(game)
	game.open({"npc": name, "player": player})


func _on_debt_ui_finished(_result: Variant = {}) -> void:
	if _debt_ui != null:
		if is_instance_valid(_debt_ui):
			_debt_ui.queue_free()
		_debt_ui = null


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
