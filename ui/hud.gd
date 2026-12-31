extends CanvasLayer
## Игровой HUD: прицел, подсказки взаимодействия, часы/деньги/долг, perf-блок,
## заметка дела, уведомления, бейдж ноши и затемнение для сна.
##
## HUD ничего не мутирует, кроме собственного отображения: он читает
## WorldState/EventBus, а блокировку управления отдаёт игроку через
## player.set_input_locked(). Автолоад-независим: узлы ищутся по группе.
##
## process_mode = ALWAYS: уведомления и тосты работают и в паузе.

const NOTIFICATION_LIFETIME := 3.5
const NOTIFICATION_FADE := 0.4
const MAX_NOTIFICATIONS := 5
const PERF_REFRESH_INTERVAL := 0.25
## Порог, ниже которого полоска замаха броска считается пустой и скрывается.
const THROW_BAR_MIN_RATIO := 0.01

## Финальный экран грузим явным preload — без зависимости от кэша class_name.
const EndingUiScript := preload("res://ui/ending_ui.gd")
const IntroOverlayScript := preload("res://ui/intro_overlay.gd")
const MinimapScript := preload("res://ui/minimap.gd")
const DebtUiScript := preload("res://ui/debt_ui.gd")
const JournalUiScript := preload("res://ui/journal_ui.gd")
const Minigame3dOverlayScript := preload("res://ui/minigame3d_overlay.gd")

@onready var prompt_label: Label = $Root/PromptLabel
@onready var alt_prompt_label: Label = $Root/AltPromptLabel
@onready var day_label: Label = $Root/StatsBox/DayLabel
@onready var act_label: Label = $Root/StatsBox/ActLabel
@onready var time_label: Label = $Root/StatsBox/TimeLabel
@onready var money_label: Label = $Root/StatsBox/MoneyLabel
@onready var debt_label: Label = $Root/StatsBox/DebtLabel
@onready var debt_stage_label: Label = $Root/StatsBox/DebtStageLabel
@onready var debt_total_label: Label = $Root/StatsBox/DebtTotalLabel
@onready var perf_box: PanelContainer = $Root/PerfBox
@onready var fps_label: Label = $Root/PerfBox/Margin/Lines/FpsLabel
@onready var ms_label: Label = $Root/PerfBox/Margin/Lines/MsLabel
@onready var draw_label: Label = $Root/PerfBox/Margin/Lines/DrawLabel
@onready var tris_label: Label = $Root/PerfBox/Margin/Lines/TrisLabel
@onready var preset_label: Label = $Root/PerfBox/Margin/Lines/PresetLabel
@onready var notifications: VBoxContainer = $Root/Notifications
@onready var quest_label: Label = $Root/QuestLabel
@onready var carried_label: Label = $Root/CarriedLabel
@onready var fade_rect: ColorRect = $Root/FadeRect
## Прицел — чистый индикатор: им управляет HUD, узел в сцене остаётся на месте.
@onready var _crosshair: Control = get_node_or_null("Root/Crosshair")

var _perf_timer := 0.0
var _last_carried_text := ""
var _ending_ui: Control = null
var _intro_ui: Control = null
var _minimap: Control = null
var _journal_ui: Control = null
var _loaded_save := false
## Полоска замаха броска (ПКМ) — создаётся кодом, в сцене её нет.
var _throw_charge_bar: ProgressBar = null


func _ready() -> void:
	add_to_group("hud")
	# Perf-блок по умолчанию — только в debug-сборке: релизному игроку он не нужен.
	perf_box.visible = OS.is_debug_build()
	fade_rect.visible = false

	_minimap = MinimapScript.new() as Control
	_minimap.name = "Minimap"
	$Root.add_child(_minimap)

	_throw_charge_bar = _build_throw_charge_bar()
	$Root.add_child(_throw_charge_bar)

	# Полоса/бирки 3D-процессов: под затемнением сна, но поверх мира и HUD.
	var overlay_3d := Minigame3dOverlayScript.new() as Control
	overlay_3d.name = "Minigame3DOverlay"
	$Root.add_child(overlay_3d)
	$Root.move_child(overlay_3d, fade_rect.get_index())

	EventBus.notification.connect(_on_notification)
	EventBus.quest_updated.connect(_on_quest_updated)
	EventBus.money_changed.connect(func(_money: int, _debt: int) -> void: _refresh_stats())
	EventBus.ending_ready.connect(_on_ending_ready)
	EventBus.game_loaded.connect(_on_game_loaded)

	_refresh_stats()
	_refresh_quest()
	prompt_label.text = ""
	alt_prompt_label.text = ""
	carried_label.text = ""
	# Сейв мог быть загружен до появления HUD — финал проверяем и на старте.
	_maybe_show_ending.call_deferred()
	_maybe_show_intro.call_deferred()


## Полоска замаха броска: тонкая, без текстур — янтарный fill на тёмном фоне.
## Живёт по центру чуть ниже прицела и по умолчанию скрыта.
func _build_throw_charge_bar() -> ProgressBar:
	var bar := ProgressBar.new()
	bar.name = "ThrowChargeBar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.anchor_left = 0.5
	bar.anchor_top = 0.5
	bar.anchor_right = 0.5
	bar.anchor_bottom = 0.5
	bar.offset_left = -60.0
	bar.offset_top = 12.0
	bar.offset_right = 60.0
	bar.offset_bottom = 20.0
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 0.0
	bar.visible = false

	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.04, 0.03, 0.02, 0.55)
	background.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", background)

	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.95, 0.72, 0.25)
	fill.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _process(delta: float) -> void:
	_refresh_clock()
	_update_perf(delta)
	_update_crosshair()
	_update_throw_charge()
	_update_interaction_prompts()
	_update_carried_indicator()


# ---------------------------------------------------------------------------
# Ввод
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	# В паузе HUD не перехватывает ввод — этим занят PauseMenu.
	if get_tree().paused:
		return
	if event.is_action_pressed("toggle_perf_hud"):
		# Action остаётся в InputMap (на него смотрит tests/test_core.gd),
		# но в релизе переключать нечего — perf-блок скрыт.
		if not OS.is_debug_build():
			return
		perf_box.visible = not perf_box.visible
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("journal"):
		toggle_journal()
		get_viewport().set_input_as_handled()


## Enter: открыть/закрыть «Журнал событий игры» (ui/journal_ui.gd). Не
## открывается поверх другого оверлея (лавка, диалог, верстак, финал).
func toggle_journal() -> void:
	if _journal_ui != null and is_instance_valid(_journal_ui):
		if bool(_journal_ui.call("is_open")):
			_journal_ui.call("cancel")
		return
	if MinigameBase.any_overlay_open(get_tree()) or _ending_ui != null or _intro_ui != null:
		return
	var ui := JournalUiScript.new() as Control
	if ui == null:
		return
	ui.name = "JournalUi"
	ui.connect("cancelled", _on_journal_closed)
	ui.connect("finished", _on_journal_closed)
	$Root.add_child(ui)
	ui.call("open", {})
	_journal_ui = ui


func _on_journal_closed() -> void:
	if _journal_ui != null and is_instance_valid(_journal_ui):
		_journal_ui.queue_free()
	_journal_ui = null


## Панели инвентаря в HUD больше нет: предметы лежат в мире или в руках.
## Заглушки оставлены для PauseMenu/TestDriver, которые спрашивают это состояние.
func is_inventory_open() -> bool:
	return false


func close_inventory() -> void:
	pass


# ---------------------------------------------------------------------------
# Часы / деньги / долг
# ---------------------------------------------------------------------------

func _refresh_clock() -> void:
	var total_minutes := int(WorldState.time_of_day * 1440.0) % 1440
	day_label.text = "День %d" % WorldState.day
	time_label.text = "%02d:%02d" % [total_minutes / 60, total_minutes % 60]
	# Акт меняется от событий (тетрадь, смена дня, сейв); дешёвый геттер на каждом кадре.
	act_label.text = Story.get_act_label() if Story != null else ""


func _refresh_stats() -> void:
	day_label.text = "День %d" % WorldState.day
	money_label.text = "Деньги: %s ₽" % _format_money(WorldState.money)
	var debt_open := _payment_open()
	debt_label.visible = debt_open
	debt_stage_label.visible = debt_open
	# «Всего долг» объединён со строкой долга (остаток «из» исходного миллиона):
	# отдельная строка DebtTotalLabel остаётся в дереве для совместимости, но скрыта.
	debt_total_label.visible = false
	debt_label.text = "Долг: %s ₽ из %s ₽" % [
		_format_money(WorldState.debt),
		_format_money(WorldState.DEFAULT_DEBT),
	]
	_refresh_debt_stage()


## Платёж по долгу ещё не открыт сюжетом? Тогда блок долга в HUD — спойлер:
## прячем его целиком до первой продажи, пока игрок не узнал цифры.
func _payment_open() -> bool:
	if Story != null:
		return bool(Story.is_payment_open())
	return bool(WorldState.quest_flags.get("first_sale_done", false))


## Этап рассрочки и общий долг. Пороги — из Story.DEBT_STAGES (через хелпер окна долга).
func _refresh_debt_stage() -> void:
	var stages: Array = Story.DEBT_STAGES if Story != null else []
	var info: Dictionary = DebtUiScript.compute_stage_info(WorldState.debt_paid(), stages)
	if int(info["target"]) <= 0:
		debt_stage_label.text = "Все этапы рассрочки пройдены"
	else:
		debt_stage_label.text = "Этап %d: %s / %s ₽" % [
			int(info["index"]),
			_format_money(int(info["paid"])),
			_format_money(int(info["target"])),
		]
	debt_total_label.text = "Всего долг: %s ₽" % _format_money(WorldState.DEFAULT_DEBT)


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
# Perf-блок (F3)
# ---------------------------------------------------------------------------

func _update_perf(delta: float) -> void:
	_perf_timer -= delta
	if _perf_timer > 0.0:
		return
	_perf_timer = PERF_REFRESH_INTERVAL
	if not perf_box.visible:
		return

	var fps := Engine.get_frames_per_second()
	fps_label.text = "FPS: %d" % fps
	ms_label.text = "ms: %.1f" % (1000.0 / maxf(float(fps), 1.0))
	draw_label.text = "Draw calls: %d" % int(
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	)
	tris_label.text = "Tris: %d" % int(
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	)
	preset_label.text = "Preset: %s / vsync %s" % [
		GraphicsSettings.get_preset(),
		"on" if GraphicsSettings.get_vsync() else "off",
	]


# ---------------------------------------------------------------------------
# Прицел и подсказки
# ---------------------------------------------------------------------------

## Прицел живёт на CanvasLayer HUD (layer -1, под паузой и мини-играми) и не
## должен висеть поверх них. HUD в process_mode = ALWAYS, поэтому синхронизацию
## видимости делаем здесь же.
func _update_crosshair() -> void:
	if _crosshair == null:
		return
	var tree := get_tree()
	var active := Minigame3DBase.active()
	# 3D-процесс — не 2D-окно: прицел остаётся, пока идёт процесс.
	_crosshair.visible = not tree.paused and (active != null or not MinigameBase.any_overlay_open(tree))
	if active != null and not active.aimed_id.is_empty():
		_crosshair.color = Color(1.0, 0.80, 0.36, 0.95)
	else:
		_crosshair.color = Color(1.0, 0.98, 0.9, 0.75)


## Замах броска ПКМ: полоска видна только пока игрок реально держит замах.
func _update_throw_charge() -> void:
	if _throw_charge_bar == null:
		return
	var player := _player()
	if player == null or not player.has_method("get_throw_charge_ratio"):
		_throw_charge_bar.visible = false
		return
	var ratio := clampf(float(player.call("get_throw_charge_ratio")), 0.0, 1.0)
	_throw_charge_bar.value = ratio * 100.0
	_throw_charge_bar.visible = ratio > THROW_BAR_MIN_RATIO


func _update_interaction_prompts() -> void:
	var player := _player()
	if player == null or bool(player.get("input_locked")):
		prompt_label.text = ""
		alt_prompt_label.text = ""
		return

	# У активного 3D-процесса подсказка зависит от того, на что наведён прицел.
	var active_3d := Minigame3DBase.active()
	if active_3d != null and active_3d.is_player_near():
		prompt_label.text = active_3d.prompt_text()
		alt_prompt_label.text = ""
		return

	var target: Variant = player.call("get_focus_target")
	if target == null or not is_instance_valid(target):
		prompt_label.text = ""
		alt_prompt_label.text = ""
		return

	prompt_label.text = String(target.call("get_prompt", player))
	alt_prompt_label.text = String(target.call("get_alt_prompt", player))


## Компактный бейдж ноши: строка внизу экрана. Пустые руки — бейдж скрыт,
## чтобы не занимать кадр пустотой; предмет в руках — название и подсказка [F].
func _update_carried_indicator() -> void:
	var player := _player()
	if player == null:
		return
	var carry: Variant = player.get("carry")
	if carry == null or not bool(carry.call("is_carrying")):
		if not _last_carried_text.is_empty():
			_last_carried_text = ""
			carried_label.text = ""
		return

	var text := "В руках: %s   [F] оставить" % String(carry.call("get_carried_display_name"))
	if text != _last_carried_text:
		_last_carried_text = text
		carried_label.text = text


# ---------------------------------------------------------------------------
# Дело и уведомления
# ---------------------------------------------------------------------------

func _refresh_quest() -> void:
	var step := String(WorldState.quest_step)
	var text := _step_text(step)
	quest_label.text = "Дело: %s" % text


## Текст вехи: сначала спрашиваем Story (у него живые остатки долга), потом
## локальный словарь — HUD не должен падать, если сюжетный автолоад не поднялся.
func _step_text(step_id: String) -> String:
	if Story != null:
		return Story.get_quest_text(step_id)
	return _quest_text(step_id)


func _quest_text(step_id: String) -> String:
	match step_id:
		"talk_stepan_intro":
			return "поговорить с Дедом Степаном"
		"grow_rye":
			return "посадить рожь и полить её из колодца или ручья"
		"first_sale":
			return "сварить квас из первой ржи и продать Степану первую партию из 6 бутылок классики"
		"stepan_reward":
			return "вернуться к Деду Степану за наградой"
		"first_machine":
			return "собрать первый станок на верстаке в сарае"
		"automate":
			return "собрать улучшения для хозяйства и станков — варка и розлив пойдут сами"
		"pay_debt":
			return "погасить долг: осталось %s ₽ — платежи у Степана [R]" % _format_money(WorldState.debt)
		"ending_choice":
			return "долг закрыт — решить, кем ты стал"
		"freeplay":
			return "свободная игра: жить в долине и варить квас"
		"":
			return "—"
		_:
			return step_id.replace("_", " ")


func _on_quest_updated(step_id: String, text: String) -> void:
	if text.is_empty():
		quest_label.text = "Дело: %s" % _step_text(step_id)
	else:
		quest_label.text = "Дело: %s" % text
	# Веха могла открыть платёж (награда/долг) без изменения денег — блок
	# долга должен появиться сразу, а не после следующего платежа.
	_refresh_stats()


func _on_notification(text: String) -> void:
	while notifications.get_child_count() >= MAX_NOTIFICATIONS:
		var oldest := notifications.get_child(0)
		notifications.remove_child(oldest)
		oldest.queue_free()

	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.74, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_font_size_override("font_size", 15)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notifications.add_child(label)

	# Tween живёт на самом label: при вытеснении (remove_child + queue_free из-за
	# MAX_NOTIFICATIONS) он уничтожается вместе с нодой, а не пишет в консоль
	# «Target object freed before starting, aborting Tweener».
	var tween := label.create_tween()
	tween.tween_interval(NOTIFICATION_LIFETIME)
	tween.tween_property(label, "modulate:a", 0.0, NOTIFICATION_FADE)
	tween.tween_callback(label.queue_free)


# ---------------------------------------------------------------------------
# Финал: долг закрыт -> выбор концовки
# ---------------------------------------------------------------------------

func _on_ending_ready() -> void:
	# Сигнал приходит прямо из WorldState-интента: открываем экран на следующем
	# кадре, чтобы окно лавки/платежа успело спокойно закрыться.
	_maybe_show_ending.call_deferred()


func _on_game_loaded() -> void:
	_loaded_save = true
	_refresh_stats()
	_refresh_quest()
	_maybe_show_ending.call_deferred()
	# Загрузка сейва прерывает вступление, если оно ещё шло (без отметки «просмотрено»).
	if _intro_ui != null:
		_intro_ui.queue_free()
		_intro_ui = null
		_set_player_input_locked(false)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Вступление — только при Новой игре: день 1, ничего не выплачено, флаг не стоит.
func _maybe_show_intro() -> void:
	if _intro_ui != null or _loaded_save:
		return
	if bool(WorldState.quest_flags.get(IntroOverlayScript.FLAG_INTRO_SEEN, false)):
		return
	if WorldState.day != 1 or WorldState.debt_paid() > 0:
		return
	if DisplayServer.get_name() == "headless":
		return
	var ui := IntroOverlayScript.new() as Control
	ui.name = "IntroOverlay"
	$Root.add_child(ui)
	ui.call("open")
	_intro_ui = ui
	ui.connect("tree_exited", _on_intro_closed)


func _on_intro_closed() -> void:
	_intro_ui = null


func _maybe_show_ending() -> void:
	if _ending_ui != null or Story == null:
		return
	if not Story.is_ending_ready():
		return
	close_inventory()
	_cancel_open_minigames()

	var ui := EndingUiScript.new() as Control
	if ui == null:
		return
	ui.name = "EndingUi"
	ui.connect("closed", _on_ending_closed)
	$Root.add_child(ui)
	ui.call("open")
	_ending_ui = ui


func _on_ending_closed() -> void:
	_ending_ui = null


## Закрыть окна станков/лавки, чтобы финальный экран не открывался поверх них.
func _cancel_open_minigames() -> void:
	var layer := get_tree().get_first_node_in_group("minigame_layer")
	if layer == null:
		return
	for child in layer.get_children():
		if child is MinigameBase and bool(child.call("is_open")):
			child.call("cancel")


# ---------------------------------------------------------------------------
# Затемнение (сон)
# ---------------------------------------------------------------------------

func fade_out(duration: float = 0.6) -> void:
	fade_rect.visible = true
	var tween := create_tween()
	tween.tween_property(fade_rect, "color:a", 1.0, duration)
	await tween.finished


func fade_in(duration: float = 0.9) -> void:
	fade_rect.visible = true
	var tween := create_tween()
	tween.tween_property(fade_rect, "color:a", 0.0, duration)
	await tween.finished
	fade_rect.visible = false


# ---------------------------------------------------------------------------
# Хелперы
# ---------------------------------------------------------------------------

func _player() -> Node:
	return get_tree().get_first_node_in_group("player")


func _set_player_input_locked(locked: bool) -> void:
	var player := _player()
	if player != null and player.has_method("set_input_locked"):
		player.set_input_locked(locked)
