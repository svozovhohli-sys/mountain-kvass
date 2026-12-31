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

## Сценарий диалогов в data/dialogs/stepan.json (условия и награды — здесь).
const DIALOG_ID := "stepan"
const FLAG_SAWMILL_GREETED := "stepan_sawmill_greeted"
const ACT_GREETED_SUFFIX := "_greeted"
const DialogPlayerScript := preload("res://ui/dialog_player.gd")
const DialogLibraryScript := preload("res://core/dialog_library.gd")

var _dialog: Node = null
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
			_show_dialog("storm_fix", [], player)
			return

	var node := ""
	var lines: Array = []
	if not bool(WorldState.quest_flags.get(FLAG_INTRO, false)):
		_grant_starter_kit()
		node = "intro"
	elif bool(WorldState.quest_flags.get(FLAG_FIRST_SALE, false)) \
			and not bool(WorldState.quest_flags.get(FLAG_REWARD, false)):
		_grant_reward()
		node = "reward"
	elif bool(WorldState.quest_flags.get(Story.FLAG_NOTEBOOK_FOUND, false)) \
			and bool(WorldState.quest_flags.get(FLAG_FIRST_SALE, false)) \
			and bool(WorldState.quest_flags.get(FLAG_REWARD, false)) \
			and not bool(WorldState.quest_flags.get(Story.FLAG_ACT1_DONE, false)):
		# Страница, найденная до продажи партии и награды, Акт I не открывает:
		# сначала первая партия Степану и награда, потом разговор о тетради.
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
		node = "notebook"
	elif not bool(WorldState.quest_flags.get(Story.FLAG_NOTEBOOK_FOUND, false)) \
			and WorldState.debt_paid() >= Story.ACT1_PAYMENT:
		WorldState.quest_flags[FLAG_SENT_FOR_PAGE] = true
		node = "page_search"
	elif not bool(WorldState.quest_flags.get(FLAG_FIRST_SALE, false)):
		var sold := _try_sell_first_batch()
		lines = sold
		node = "first_batch" if not sold.is_empty() else "reminder"
	elif bool(WorldState.quest_flags.get(Story.FLAG_SAWMILL_CLEARED, false)) \
			and not bool(WorldState.quest_flags.get(FLAG_SAWMILL_GREETED, false)):
		WorldState.quest_flags[FLAG_SAWMILL_GREETED] = true
		node = "sawmill_cleared"
	elif StoryQuestsScript.stepan_quest_ready():
		node = _stepan_quest_node()
	elif _pending_act_flag() != "":
		var act_flag := _pending_act_flag()
		WorldState.quest_flags[act_flag + ACT_GREETED_SUFFIX] = true
		node = act_flag
	elif WorldState.debt <= 0:
		# HUD уже показывает финал; если игрок успел подойти — говорим по-человечески.
		node = "freeplay" if WorldState.is_freeplay() else "debt_cleared"
	else:
		node = _goal_node()

	_show_dialog(node, lines, player)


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


## Личный квест Степана: колодец и колесо Матвея (Акт III). Возвращает узел сценария.
func _stepan_quest_node() -> String:
	var stage := StoryQuestsScript.stepan_quest_stage()
	if stage < 1:
		StoryQuestsScript.stepan_quest_start()
		return "quest_start"
	var well_done := bool(WorldState.quest_flags.get("stepan_well_cleaned", false))
	var wheel_done := bool(WorldState.quest_flags.get("stepan_wheel_fixed", false))
	if well_done and wheel_done:
		StoryQuestsScript.stepan_quest_turn_in()
		return "quest_done"
	if not well_done:
		return "quest_start"
	return "quest_wheel"


## Текущая цель словами Степана — игрок всегда понимает, что делать дальше.
func _goal_node() -> String:
	match String(WorldState.quest_step):
		"first_machine":
			return "first_machine"
		"automate":
			return "automate"
		"pay_debt":
			return _pay_debt_node()
		"ending_choice":
			return "ending_choice"
		"freeplay":
			return "freeplay"
		_:
			return "calm"


## Реплика на шаге pay_debt: сначала короткий отклик по закрытому акту (II–V),
## иначе — по фактически выплаченной сумме (пороги Story.DEBT_STAGES).
func _pay_debt_node() -> String:
	for act_flag in ["act5_done", "act4_done", "act3_done", "act2_done"]:
		if bool(WorldState.quest_flags.get(act_flag, false)):
			return "act_debt_" + act_flag
	var paid := WorldState.debt_paid()
	if paid >= 1_000_000:
		return "pay_debt_1m"
	if paid >= 500_000:
		return "pay_debt_500k"
	if paid >= 250_000:
		return "pay_debt_250k"
	if paid >= 50_000:
		return "pay_debt_50k"
	if paid >= 10_000:
		return "pay_debt_10k"
	return "pay_debt_under_10k"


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
	# 4-й аргумент count_near — радиус (REACH по умолчанию), а не количество:
	# раньше сюда передавался FIRST_BATCH_SIZE и партия искалась только в 6 м.
	if ItemAccess.count_near(tree, global_position, FIRST_BATCH_ITEM) < FIRST_BATCH_SIZE:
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

## Катсцена-диалог: узел берётся из data/dialogs/stepan.json; lines — только
## динамические реплики (суммы, цены), которые GDScript считает на месте.
func _show_dialog(node: String, lines: Array = [], player: Node = null) -> void:
	var dialog: Node = DialogPlayerScript.new()
	dialog.name = "StepanDialog"
	dialog.finished.connect(_on_dialog_finished)
	dialog.cancelled.connect(_on_dialog_finished)
	_dialog = dialog

	var layer := get_tree().get_first_node_in_group(StationInteractable.MINIGAME_LAYER_GROUP)
	if layer != null:
		layer.add_child(dialog)
	else:
		get_tree().root.add_child(dialog)
	dialog.call("open", DialogLibraryScript.load_script(DIALOG_ID), {
		"id": DIALOG_ID, "title": "Дед Степан", "speaker": "Дед Степан",
		"npc": self, "player": player, "start": node, "lines": lines,
	})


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
