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
	"Держи ключи от пикапа. Подойди к кузову и нажми [E] — груз загрузить, а [F] — сесть за руль.",
	"В кузове вози товар в лавку. Тоннель к городу короче пешком не сделаешь — на колёсах быстрее.",
]
## Урок про платежи (лавки у дороги больше нет): долг вносится Степану по [R].
const CONTRACTS_NOTE := "Платёж по долгу вноси Степану: подойди к нему и нажми [R] — он передаст кредиторам."
## Реплики на случай, когда все уроки прочитаны и чертёж уже выдан: пустой
## DialogUi рисует заглушку «…», а NPC должен говорить как живой.
const NINA_IDLE_LINE := "Дары леса любят терпение. Заглядывай, когда созреет сбор."
const IGNAT_IDLE_LINE := "Держи инструмент в чистоте — и всё заработает как часы."
const GENERIC_IDLE_LINE := "Дел много, а разговор короткий — заходи, когда будет что обсудить."

## Сюжетные реплики по актам II–V: говорятся один раз на акт, у каждого жителя
## свой флаг (act2_done_nina_greeted / act2_done_ignat_greeted), чтобы не занимать
## флаг Степана act2_done_greeted.
const ACT_GREETED_SUFFIX := "_greeted"
const ACT_FLAGS_ORDER: Array[String] = ["act5_done", "act4_done", "act3_done", "act2_done"]
const NINA_ACT_GREETINGS := {
	"act2_done": [
		"Лесопилка твоя дымком запахла, а в погребе теперь не пусто. Вижу, внучок, корни пустил.",
		"Двор — не картинка, двор — забота. Да ты и сам уже понял, не маленький.",
	],
	"act3_done": [
		"Зиму пережили, купца не испугались. А мои травы, глядишь, и в лютый мороз тебя грели.",
		"Теперь и у меня душа на месте: знаю, что квас твой не хуже моего.",
	],
	"act4_done": [
		"На ярмарке, сказывают, твой квас в один голос хвалили. А я и не сомневалась.",
		"Шторм прошёл — не сломил. Значит, настоящий квасовар вырос, не тепличный.",
	],
	"act5_done": [
		"Лавка своя у дороги, кредитор уехал, а ты всё у котла. Вот это, внучок, и есть хозяйская жилка.",
		"Миллион закрыт — а долина-то осталась. Теперь вари в удовольствие, не в долг.",
	],
}
const IGNAT_ACT_GREETINGS := {
	"act2_done": [
		"Лесопилка заработала, доски пошли — значит, ремесло в долине живо. Матвей бы порадовался.",
		"Ты, сосед, не гонись за всем сразу. Сначала механизм, потом скорость — иначе шестерни крошить.",
	],
	"act3_done": [
		"Зимой механизмы не мёрзнут, коли смазаны. Гляжу, и ты не замёрз — значит, и хозяйство устоит.",
		"Купец не обманул — и ты не продешевил. Это тоже ремесло.",
	],
	"act4_done": [
		"Ярмарка, легенда, шторм — а ты всё на ногах. Вал не сорвало, и это главное.",
		"Теперь у тебя клеймо на бутылке, а у меня в мастерской порядок. Двум мастерам — почёт.",
	],
	"act5_done": [
		"Своя лавка у дороги и кредитор за порогом — вся механика на месте. Ты её сам собрал, без чертежа.",
		"Дальше уже не станки — дальше люди. Кому-то ведь и учителем быть придётся.",
	],
}

## Завал на лесопилке разобран, а Акт II ещё не закрыт: реакция одна на жителя.
const FLAG_NINA_SAWMILL_GREETED := "nina_sawmill_greeted"
const FLAG_IGNAT_SAWMILL_GREETED := "ignat_sawmill_greeted"
const NINA_SAWMILL_LINES: Array[String] = [
	"Слышала, завал на лесопилке растаскал? Ох и молодец. Матвей бы обрадовался — он туда за досками ходил.",
	"Доски теперь пойдут, а с ними и изба ладнее станет. Ты только спину не надорви, богатырь.",
]
const IGNAT_SAWMILL_LINES: Array[String] = [
	"Завал на лесопилке разобрал? Доски, что Матвей оттуда брал, — они и в дело пошли, и в науку.",
	"Лесопилка — это не только брёвна: своя доска дешевле купленной, а значит, и станок дешевле станет.",
]

## Дождь в долине: Нина не даёт бегать с ведром, когда грядки поит небо.
const NINA_RAIN_LINES: Array[String] = [
	"Дождь сам грядки напоит, не бегай с ведром. Посиди под навесом, чаю попей.",
	"В такую погоду квас настаивается мягче. Слышишь, как по крыше стучит? То долина поит.",
]

## Игнат после ключей: пикап и тачка в деле — говорят один раз.
const FLAG_IGNAT_TRUCK_NOTE := "ignat_truck_note_seen"
const IGNAT_TRUCK_NOTE_LINES: Array[String] = [
	"Пикап на ходу, тачка под рукой — теперь товар не на горбу. Ты только кузов не перегружай, мосты-то не казённые.",
	"Ключи в замке, кузов загружен — и в лавку. Хорошая машина, коли с умом, а не ради форсу.",
]

## Личный квест жителя закрыт: тёплая реплика вместо общей заглушки.
const NINA_QUEST_DONE_LINES: Array[String] = [
	"Ты мои лесные дары не зря собирал — теперь и квас у тебя лесной, и душа спокойная.",
	"Заходи почаще, внучок. Я тебе и травы насушить успею, и советом помогу.",
]
const IGNAT_QUEST_DONE_LINES: Array[String] = [
	"Хозяйство на ходу: ворот крутит, пикап возит, руки свободны. Рад, что не зря тебе чертёж отдал.",
	"Ты, сосед, мастером стал. Заходи — чай с сухарём найдётся, а найдётся что починить, так и вовсе спасибо.",
]

## Секретная школа / свободная игра: финальные реплики жителей.
const NINA_SCHOOL_LINES: Array[String] = [
	"Школа квасоваров? Ну, внучок, это ты удумал не хуже дедова рецепта. Травы и рецепты мои — твоим ученикам.",
	"Только не гони их в шею: квас любит терпение, а человек — доброе слово.",
]
const NINA_FREEPLAY_LINES: Array[String] = [
	"Долг позади, а долина всё та же: ручей, грядки да печь. Живи, внучок, теперь уже для себя.",
	"Свободная жизнь — она как хороший квас: неспешная да светлая. Заходи, чай всегда найдётся.",
]
const IGNAT_SCHOOL_LINES: Array[String] = [
	"Школа? Что ж, станок станком, а ремесло передать — это посерьёзнее. Учи пацанов не только гайки крутить, но и головой думать.",
	"Если что сломается в учениках — не чини кувалдой. Покажи чертёж, пусть сами догадаются.",
]
const IGNAT_FREEPLAY_LINES: Array[String] = [
	"Долг закрыт, колёса крутятся, лавка стоит — механизм работает без твоего понукания. Хорошая машина.",
	"Теперь живи как хочешь: хоть в город, хоть здесь. Только пикап не бросай на морозе.",
]

const StoryQuestsScript := preload("res://core/story_quests.gd")
const CityHelpScript := preload("res://core/city_help.gd")
const DialogPlayerScript := preload("res://ui/dialog_player.gd")
const DialogLibraryScript := preload("res://core/dialog_library.gd")

var _dialog: Node = null


## Сценарий диалога в data/dialogs/<id>.json: у Нины/Игната — свои, у прочих — общий.
func _dialog_script_id() -> String:
	if name == NINA_NODE:
		return "nina"
	if name == IGNAT_NODE:
		return "ignat"
	return "ambient"


func _ready() -> void:
	super._ready()
	_build_collider()


## Готовая модель: ступни на y = 0, лицом в +Z (см. Phase2Props).
func set_body(body: Node3D) -> void:
	body.name = "Body"
	add_child(body)


func get_prompt(_player: Node) -> String:
	if CityHelpScript.has_resident(name) \
			and CityHelpScript.can_turn_in(name, _tree(), _origin()):
		return "[E] Отдать: %s" % speaker
	return prompt


func interact(_player: Node) -> void:
	# Повторный [E] не должен открывать второй диалог поверх первого.
	if _dialog != null:
		return
	# Горожане с поручениями (CityHelp): просьба, сдача предметов, благодарность.
	if CityHelpScript.has_resident(name):
		_interact_city_help()
		return
	# Шторм (Акт IV): соседи бесплатно латают сломанные станки.
	if StoryQuestsScript.storm_active():
		var fixed := StoryQuestsScript.help_repair_station()
		if not fixed.is_empty():
			var line := "Слышала, буря станки повалила? Я верёвкой да тряпкой подлатала. Счёт? Убери."
			if name == IGNAT_NODE:
				line = "Да что там чинить! Ремень подтянул, вал смазал. Счёт? Убери."
			_open_dialog([line])
			return
	_show_dialog()


## Диалог горожанина с поручением: если предметы уже при нём — сдать, иначе
## попросить и объяснить, чего не хватает. После всех поручений жителя — тёплые
## реплики. Без уведомлений: только диалог.
func _interact_city_help() -> void:
	var tree := _tree()
	var origin := _origin()
	var result: Dictionary = CityHelpScript.turn_in(name, tree, origin)
	if bool(result.get("ok", false)):
		var lines: Array = CityHelpScript.thanks_lines(String(result.get("id", "")))
		if bool(result.get("resident_done", false)):
			lines.append_array(CityHelpScript.warm_lines(name))
		if lines.is_empty():
			lines.append("Спасибо за помощь!")
		_open_dialog(lines)
		return
	var errand: Dictionary = CityHelpScript.next_errand(name)
	if errand.is_empty():
		_open_dialog(CityHelpScript.warm_lines(name))
		return
	var lines: Array = CityHelpScript.ask_lines(name)
	var missing := CityHelpScript.missing_text(name, tree, origin)
	if missing.is_empty():
		lines.append("Принеси, что просил, — тогда и рассчитаемся.")
	else:
		lines.append("Нужно: %s. Не хватает: %s." % [
			StoryQuestsScript.items_text(errand["items"]), missing])
	_open_dialog(lines)


func _tree() -> SceneTree:
	return get_tree() if is_inside_tree() else null


func _origin() -> Vector3:
	return global_position if is_inside_tree() else Vector3.ZERO


## Пауза ходячего горожанина во время диалога: set_talking реализует
## city_walker.gd — ищем его на самом NPC, родителе-ходоке или дочернем узле.
func _set_talking(talking: bool) -> void:
	var target: Node = null
	if has_method("set_talking"):
		target = self
	elif get_parent() != null and get_parent().has_method("set_talking"):
		target = get_parent()
	else:
		for child in get_children():
			if child.has_method("set_talking"):
				target = child
				break
	if target != null:
		target.call("set_talking", talking)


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

	# Учебный урок и сюжетные реплики — только после знакомства и не поверх вводной.
	# Урок остаётся первым: порядок уже существующих реплик не меняем.
	if not first_meeting:
		dialog_lines.append_array(_lesson_lines())
		dialog_lines.append_array(_story_lines())

	# Пустой набор не открываем: короткая живая реплика по имени NPC.
	if dialog_lines.is_empty():
		dialog_lines.append(_idle_line())

	_open_dialog(dialog_lines)


## Открыть диалог-катсцену с готовыми репликами (сценарий — data/dialogs).
func _open_dialog(lines: Array) -> void:
	var script_id := _dialog_script_id()
	var dialog: Node = DialogPlayerScript.new()
	# Имя узла — по имени NPC: BabaNinaDialog, MasterIgnatDialog.
	dialog.name = "%sDialog" % name
	dialog.finished.connect(_on_dialog_finished)
	dialog.cancelled.connect(_on_dialog_finished)
	_dialog = dialog
	_set_talking(true)
	var layer := get_tree().get_first_node_in_group(StationInteractable.MINIGAME_LAYER_GROUP)
	if layer != null:
		layer.add_child(dialog)
	else:
		get_tree().root.add_child(dialog)
	dialog.call("open", DialogLibraryScript.load_script(script_id), {
		"id": script_id, "title": speaker, "speaker": speaker,
		"npc": self, "lines": lines, "camera": true,
	})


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
	# Личный квест Нины (nina_quest_done) теперь закрывается в Акте III —
	# «Редкий горный сбор» (см. _nina_story_lines).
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
	# Личный квест Игната (ignat_quest_done) теперь закрывается в Акте III —
	# «Кеговая установка» (см. _ignat_personal_lines).
	return out


## Флаг «этот житель уже говорил про акт»: у Нины и Игната он свой, чтобы
## реплика одного не глушила реплику другого и Степана.
func _act_greeted_flag(act_flag: String) -> String:
	var who := "nina" if name == NINA_NODE else "ignat"
	return "%s_%s%s" % [act_flag, who, ACT_GREETED_SUFFIX]


## Самый высокий закрытый акт (II–V), о котором этот житель ещё не говорил.
## Пустая строка — либо ничего не закрыто, либо реплика уже была сказана.
func _pending_act_flag() -> String:
	if name != NINA_NODE and name != IGNAT_NODE:
		return ""
	for act_flag in ACT_FLAGS_ORDER:
		if not _flag(act_flag):
			continue
		if _flag(_act_greeted_flag(act_flag)):
			return ""
		return act_flag
	return ""


## Живые сюжетные реплики поверх обычных lines: акты, события долины и личный
## квест. Учебные уроки уже добавлены до этого вызова.
func _story_lines() -> Array:
	if name == NINA_NODE:
		return _nina_story_lines()
	if name == IGNAT_NODE:
		return _ignat_story_lines()
	return []


func _nina_story_lines() -> Array:
	if _flag(Story.FLAG_SCHOOL_UNLOCKED):
		return NINA_SCHOOL_LINES.duplicate()
	if String(WorldState.quest_step) == Story.STEP_FREEPLAY:
		return NINA_FREEPLAY_LINES.duplicate()
	var act_flag := _pending_act_flag()
	if act_flag != "":
		WorldState.quest_flags[_act_greeted_flag(act_flag)] = true
		return (NINA_ACT_GREETINGS[act_flag] as Array).duplicate()
	# Завал разобран — реплика один раз, независимо от того, закрыт ли уже Акт II
	# (свой флаг, чтобы не зависеть от порядка закрытия акта).
	if _flag(Story.FLAG_SAWMILL_CLEARED) and not _flag(FLAG_NINA_SAWMILL_GREETED):
		WorldState.quest_flags[FLAG_NINA_SAWMILL_GREETED] = true
		return NINA_SAWMILL_LINES.duplicate()
	if _is_raining():
		return NINA_RAIN_LINES.duplicate()
	if _flag(Story.FLAG_NINA_QUEST_DONE):
		return NINA_QUEST_DONE_LINES.duplicate()
	if StoryQuestsScript.nina_quest_ready():
		return _nina_personal_lines()
	return []


## Личный квест Нины «Редкий горный сбор» (Акт III).
func _nina_personal_lines() -> Array:
	if StoryQuestsScript.nina_quest_stage() < 1:
		StoryQuestsScript.nina_quest_start()
		return [
			"Охрипла я что-то, внучок. Есть у меня горный сбор, я его двенадцать лет не брала: чабрец, золотой корень да душица.",
			"Собери их, пока снег не лёг: чабрец — за огородом, золотой корень — у старой пасеки за сараем, душица — на склоне за домом Степана. Потом приходи.",
		]
	if StoryQuestsScript.nina_herbs_count() < StoryQuestsScript.NINA_HERBS.size():
		var left: Array[String] = []
		for herb in StoryQuestsScript.NINA_HERBS:
			if not bool(WorldState.quest_flags.get(String(herb["flag"]), false)):
				left.append(String(herb["title"]))
		return ["Сбор ещё не полон. Осталось найти: %s. Ищи по меткам в долине." % ", ".join(left)]
	var result: Dictionary = StoryQuestsScript.nina_turn_in()
	if bool(result.get("ok", false)):
		return [
			"Вот он, сбор. Заварим — и душа отойдёт. А это тебе: страница 2/3. Он сказал: «Отдашь, когда внук наклонится за травой сам».",
			"Заваривай в тени, не пересушивай. И заходи почаще, внучок.",
		]
	return []


func _ignat_story_lines() -> Array:
	if _flag(Story.FLAG_SCHOOL_UNLOCKED):
		return IGNAT_SCHOOL_LINES.duplicate()
	if String(WorldState.quest_step) == Story.STEP_FREEPLAY:
		return IGNAT_FREEPLAY_LINES.duplicate()
	var act_flag := _pending_act_flag()
	if act_flag != "":
		WorldState.quest_flags[_act_greeted_flag(act_flag)] = true
		return (IGNAT_ACT_GREETINGS[act_flag] as Array).duplicate()
	if _flag(Story.FLAG_SAWMILL_CLEARED) and not _flag(FLAG_IGNAT_SAWMILL_GREETED):
		WorldState.quest_flags[FLAG_IGNAT_SAWMILL_GREETED] = true
		return IGNAT_SAWMILL_LINES.duplicate()
	if _flag(Story.FLAG_TRUCK_UNLOCKED) and not _flag(FLAG_IGNAT_TRUCK_NOTE):
		WorldState.quest_flags[FLAG_IGNAT_TRUCK_NOTE] = true
		return IGNAT_TRUCK_NOTE_LINES.duplicate()
	if _flag(Story.FLAG_IGNAT_QUEST_DONE):
		return IGNAT_QUEST_DONE_LINES.duplicate()
	if StoryQuestsScript.ignat_quest_ready():
		return _ignat_personal_lines()
	return []


## Личный квест Игната «Кеговая установка» (Акт III).
func _ignat_personal_lines() -> Array:
	if StoryQuestsScript.ignat_quest_stage() < 1:
		StoryQuestsScript.ignat_quest_start()
		return [
			"Кузница холодная, а руки «не те». Задумал я кеговую установку — последнюю, двенадцатую.",
			"Нужны 4 улучшенные доски, 6 лома и 2 верёвки. Принеси — соберём вместе.",
		]
	var tree := get_tree() if is_inside_tree() else null
	var origin := global_position if is_inside_tree() else Vector3.ZERO
	var result: Dictionary = StoryQuestsScript.ignat_turn_in(tree, origin)
	if bool(result.get("ok", false)):
		return [
			"Готово. Кеговая установка — двенадцать. Он на двенадцатом и встал.",
			"Держи, сосед: мастер без ученика — как ворот без ремня. Может, и учить кого придётся.",
		]
	var missing := StoryQuestsScript.missing_text(tree, origin, StoryQuestsScript.IGNAT_COST)
	return ["Для кеговой установки не хватает: %s. Принеси — соберём." % missing]


## Идёт ли дождь: узел LightRain живёт в долине, но NPC может оказаться и в
## сцене без него (юнит-тест) — тогда считаем, что сухо.
func _is_raining() -> bool:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return false
	var rain := tree.root.find_child("LightRain", true, false)
	return rain != null and rain.has_method("is_raining") and bool(rain.call("is_raining"))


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
		_set_talking(false)
