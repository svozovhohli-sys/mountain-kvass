extends CanvasLayer
## Игровой HUD: прицел, подсказки взаимодействия, часы/деньги/долг, perf-блок,
## заметка дела, уведомления, индикатор ноши, инвентарь и затемнение для сна.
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

## Финальный экран грузим явным preload — без зависимости от кэша class_name.
const EndingUiScript := preload("res://ui/ending_ui.gd")
const IntroOverlayScript := preload("res://ui/intro_overlay.gd")
const MinimapScript := preload("res://ui/minimap.gd")
const DebtUiScript := preload("res://ui/debt_ui.gd")
const InventoryIcons := preload("res://ui/inventory_icons.gd")
const INVENTORY_CELL_SIZE := Vector2(116, 124)
const INVENTORY_ICON_SIZE := Vector2(64, 64)
const INVENTORY_HINT := "ЛКМ — взять в руку | Tab / I / Esc — закрыть"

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
@onready var inventory_panel: PanelContainer = $Root/InventoryPanel
@onready var inventory_scroll: ScrollContainer = $Root/InventoryPanel/Margin/VBox/Scroll
@onready var inventory_grid: GridContainer = $Root/InventoryPanel/Margin/VBox/Scroll/Grid
@onready var inventory_empty: Label = $Root/InventoryPanel/Margin/VBox/Empty
@onready var inventory_footer: Label = $Root/InventoryPanel/Margin/VBox/Footer
@onready var fade_rect: ColorRect = $Root/FadeRect
## Прицел — чистый индикатор: им управляет HUD, узел в сцене остаётся на месте.
@onready var _crosshair: Control = get_node_or_null("Root/Crosshair")

var _inventory_open := false
var _perf_timer := 0.0
var _last_carried_text := ""
var _ending_ui: Control = null
var _intro_ui: Control = null
var _minimap: Control = null
var _loaded_save := false


func _ready() -> void:
	add_to_group("hud")
	perf_box.visible = true
	fade_rect.visible = false

	_minimap = MinimapScript.new() as Control
	_minimap.name = "Minimap"
	$Root.add_child(_minimap)

	EventBus.notification.connect(_on_notification)
	EventBus.inventory_changed.connect(_refresh_inventory)
	EventBus.quest_updated.connect(_on_quest_updated)
	EventBus.money_changed.connect(func(_money: int, _debt: int) -> void: _refresh_stats())
	EventBus.ending_ready.connect(_on_ending_ready)
	EventBus.game_loaded.connect(_on_game_loaded)

	_refresh_stats()
	_refresh_quest()
	_refresh_inventory()
	prompt_label.text = ""
	alt_prompt_label.text = ""
	carried_label.text = ""
	# Сейв мог быть загружен до появления HUD — финал проверяем и на старте.
	_maybe_show_ending.call_deferred()
	_maybe_show_intro.call_deferred()


func _process(delta: float) -> void:
	_refresh_clock()
	_update_perf(delta)
	_update_crosshair()
	_update_interaction_prompts()
	_update_carried_indicator()


# ---------------------------------------------------------------------------
# Ввод
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	# В паузе HUD не перехватывает инвентарь — этим занят PauseMenu.
	if get_tree().paused:
		return
	if event.is_action_pressed("toggle_perf_hud"):
		perf_box.visible = not perf_box.visible
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory_toggle"):
		if _inventory_open:
			close_inventory()
		else:
			open_inventory()
		get_viewport().set_input_as_handled()


func open_inventory() -> void:
	_inventory_open = true
	inventory_panel.visible = true
	_refresh_inventory()
	_set_player_input_locked(true)


func close_inventory() -> void:
	if not _inventory_open:
		return
	_inventory_open = false
	inventory_panel.visible = false
	_set_player_input_locked(false)


func is_inventory_open() -> bool:
	return _inventory_open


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
	debt_total_label.visible = debt_open
	debt_label.text = "Долг: %s ₽" % _format_money(WorldState.debt)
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

## Прицел рисуется на CanvasLayer-10 и перекрывал бы меню паузы/инвентарь/мини-игры.
## HUD живёт в process_mode = ALWAYS, поэтому синхронизацию видимости делаем здесь же.
func _update_crosshair() -> void:
	if _crosshair == null:
		return
	var tree := get_tree()
	var in_world := not tree.paused and not is_inventory_open()
	_crosshair.visible = in_world and not MinigameBase.any_overlay_open(tree)


func _update_interaction_prompts() -> void:
	var player := _player()
	if player == null or bool(player.get("input_locked")):
		prompt_label.text = ""
		alt_prompt_label.text = ""
		return

	var target: Variant = player.call("get_focus_target")
	if target == null or not is_instance_valid(target):
		prompt_label.text = ""
		alt_prompt_label.text = ""
		return

	prompt_label.text = String(target.call("get_prompt", player))
	alt_prompt_label.text = String(target.call("get_alt_prompt", player))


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

	var text := "В руках: %s" % String(carry.call("get_carried_display_name"))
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
			return "сварить квас из первой ржи и продать бутылку в лавке у дороги"
		"stepan_reward":
			return "вернуться к Деду Степану за наградой"
		"first_machine":
			return "собрать первый станок на верстаке в сарае"
		"automate":
			return "собрать улучшения для хозяйства и станков — варка и розлив пойдут сами"
		"pay_debt":
			return "погасить долг: осталось %s ₽ — платежи у Степана [R] или в лавке" % _format_money(WorldState.debt)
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

	var tween := create_tween()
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
	_refresh_inventory()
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
# Инвентарь
# ---------------------------------------------------------------------------

func _refresh_inventory() -> void:
	if inventory_grid == null:
		return

	for child in inventory_grid.get_children():
		inventory_grid.remove_child(child)
		child.queue_free()

	var ids: Array[String] = []
	var total_items := 0
	for item_id in WorldState.inventory:
		var qty := int(WorldState.inventory[item_id])
		if qty <= 0:
			continue
		ids.append(String(item_id))
		total_items += qty

	ids.sort_custom(func(a: String, b: String) -> bool: return _item_title(a) < _item_title(b))
	for item_id in ids:
		inventory_grid.add_child(_make_inventory_cell(item_id, int(WorldState.inventory[item_id])))

	var is_empty := ids.is_empty()
	inventory_scroll.visible = not is_empty
	inventory_empty.visible = is_empty
	inventory_footer.visible = not is_empty
	inventory_footer.text = "Всего предметов: %d   |   %s" % [total_items, INVENTORY_HINT]


func _make_inventory_cell(item_id: String, qty: int) -> Control:
	var item: ItemData = Registry.get_item(item_id)

	var cell := PanelContainer.new()
	cell.custom_minimum_size = INVENTORY_CELL_SIZE
	cell.mouse_filter = Control.MOUSE_FILTER_STOP
	cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cell.tooltip_text = _item_title(item_id)
	if item != null and not item.description.is_empty():
		cell.tooltip_text = "%s\n%s" % [_item_title(item_id), item.description]
	cell.gui_input.connect(_on_inventory_cell_input.bind(item_id))

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(box)

	var icon := TextureRect.new()
	icon.texture = InventoryIcons.get_icon(item_id, item)
	icon.custom_minimum_size = INVENTORY_ICON_SIZE
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(icon)

	var name_label := Label.new()
	name_label.text = _item_title(item_id)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.custom_minimum_size = Vector2(INVENTORY_CELL_SIZE.x - 12, 0)
	name_label.add_theme_font_size_override("font_size", 12)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_label)

	var qty_label := Label.new()
	qty_label.text = "×%d" % qty
	qty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	qty_label.add_theme_font_size_override("font_size", 14)
	qty_label.add_theme_color_override("font_color", Color(1, 0.93, 0.78, 1))
	qty_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(qty_label)

	return cell


## ЛКМ по ячейке: взять 1 шт. в руку и закрыть инвентарь (чтобы сразу нести к станции).
func _on_inventory_cell_input(event: InputEvent, item_id: String) -> void:
	var mouse := event as InputEventMouseButton
	if mouse == null or not mouse.pressed or mouse.button_index != MOUSE_BUTTON_LEFT:
		return
	get_viewport().set_input_as_handled()
	_take_item_to_hands(item_id)


func _take_item_to_hands(item_id: String) -> void:
	var player := _player()
	var carry: Variant = player.get("carry") if player != null else null
	if carry == null:
		EventBus.notification.emit("Нельзя взять предмет: нет рук у игрока.")
		return

	var error := String(carry.call("take_from_inventory", item_id))
	match error:
		"":
			close_inventory()
		"hands_locked":
			EventBus.notification.emit("Руки заняты ящиком: опустите его [F].")
		"no_item":
			EventBus.notification.emit("Этого предмета уже нет в инвентаре.")
		_:
			EventBus.notification.emit("Не удалось взять предмет в руку.")


## Русское название из data/items; если предмет не найден в реестре — id как запасной вариант.
func _item_title(item_id: String) -> String:
	var item: ItemData = Registry.get_item(item_id)
	if item != null and not item.display_name.is_empty():
		return String(item.display_name)
	return item_id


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
