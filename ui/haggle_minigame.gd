class_name HaggleMinigame
extends MinigameBase
## Мини-игра «Торг»: назвать цену так, чтобы покупатель не ушёл.
##
## Ползунок бегает по шкале, зоны:
##   красная  — «Покупатель ушёл»: цена минус 15% (сделка всё равно состоится,
##              но дешевле — иначе игрок терял бы бутылку без выручки);
##   жёлтая   — обычная цена по прейскуранту лавки;
##   зелёная  — «Выгодная сделка»: плюс 25% к выручке. Узкая (≈11% полосы) и
##              каждый торг стоит в новом случайном месте.
##
## Мини-игра не трогает деньги и инвентарь: она только считает итоговую цену
## и отдаёт её вместе с зоной в finished(result). Лавка (ShopUi) сама
## списывает бутылку и начисляет выручку — экономика остаётся в одном месте.
##
## Контекст: {"base_price": int, "title": String, "hint": String}.
## Результат: {"zone", "multiplier", "base_price", "price", "label"}.

const BAR_WIDTH := 480.0
const BAR_HEIGHT := 34.0
## Скорость ползунка (полос в секунду). Чем больше — тем труднее попасть.
const DEFAULT_SPEED := 1.05
## Прирост скорости за каждый полный проход: ползунок чуть ускоряется.
const SPEED_STEP := 0.06
const SPEED_MAX := 1.5
## Отскок от краёв: доля скорости, которую ползунок сохраняет (1.0 — без потерь).
const BOUNCE_KEEP := 1.0

const MULT_GOOD := 1.25
const MULT_OK := 1.0
const MULT_WALKED := 0.85

## Ширина зелёной зоны (доля полосы) — 0.11 вместо прежних 0.20.
const GOOD_WIDTH := 0.11
## Жёлтая зона по обе стороны от зелёной (прежде — 0.22 и 0.28, теперь уже).
const OK_WIDTH := 0.16
## Левый край зелёной зоны берётся случайно в этом диапазоне: жёлтые зоны
## целиком умещаются на полосе, и зелёная не прилипает к центру.
const GOOD_MIN_LEFT := 0.20
const GOOD_MAX_LEFT := 0.69

const COLOR_WALKED := Color(0.42, 0.18, 0.18, 0.95)
const COLOR_OK := Color(0.44, 0.38, 0.16, 0.95)
const COLOR_GOOD := Color(0.20, 0.40, 0.24, 0.95)
const MARKER_WALKED := Color(0.95, 0.48, 0.42)
const MARKER_OK := Color(0.95, 0.86, 0.5)
const MARKER_GOOD := Color(0.64, 0.95, 0.6)
const LABEL_WALKED := "Покупатель ушёл — цена −15%"
const LABEL_OK := "Обычная цена"
const LABEL_GOOD := "Выгодная сделка! +25%"

## Текущие зоны шкалы: пересчитываются в каждом торге (`_roll_zones`).
var ZONES: Array = []

var _title_label: Label
var _hint_label: Label
var _price_label: Label
var _bar: Control
var _zones_root: Control
var _marker: ColorRect
var _zone_label: Label
var _result_label: Label
var _action_button: Button

var _base_price := 0
var _speed := DEFAULT_SPEED
var _position := 0.0
var _direction := 1.0
var _moving := false
var _price_named := false
var _result: Dictionary = {}
var _rng := RandomNumberGenerator.new()


## Множитель выручки по зоне. Публичный: его же проверяют тесты и лавка.
static func multiplier_for(zone: String) -> float:
	match zone:
		"good":
			return MULT_GOOD
		"walked":
			return MULT_WALKED
		_:
			return MULT_OK


## Итоговая цена за бутылку с учётом зоны торга.
static func offer_price(base_price: int, zone: String) -> int:
	return int(round(float(base_price) * multiplier_for(zone)))


func _ready() -> void:
	_rng.randomize()
	_roll_zones()
	_build_ui()
	super._ready()


func _open() -> void:
	_base_price = int(context.get("base_price", 0))
	_speed = float(context.get("speed", DEFAULT_SPEED))
	_position = 0.0
	_direction = 1.0
	_moving = true
	_price_named = false
	_result = {}
	_title_label.text = String(context.get("title", "Торг за квас"))
	_hint_label.text = String(
		context.get("hint", "Останови ползунок в зелёной зоне — покупатель даст +25%.")
	)
	_price_label.text = "Прейскурант лавки: %d ₽ за бутылку" % _base_price
	_result_label.text = ""
	_action_button.text = "Назвать цену (Пробел)"
	_action_button.disabled = false
	# seed НЕ перетираем: _ready() уже перемешал генератор, а тест успевает
	# выставить свой `_rng.seed` перед open(). Каждый торг всё равно получает
	# новые зоны — генератор идёт дальше по своей последовательности.
	_roll_zones()
	_build_zones()
	_update_marker()


## Новое случайное положение зелёной зоны и жёлтых вокруг неё. Публично
## видны через `zone_at`; тесты могут задать `_rng.seed` до `open()` —
## поэтому seed здесь НЕ перетирается (перемешиваем только в _ready()).
func _roll_zones() -> void:
	var left := _rng.randf_range(GOOD_MIN_LEFT, GOOD_MAX_LEFT)
	var good_right := left + GOOD_WIDTH
	var ok_left := maxf(left - OK_WIDTH, 0.0)
	var ok_right := minf(good_right + OK_WIDTH, 1.0)
	ZONES = [
		_zone(0.0, ok_left, "walked", LABEL_WALKED, COLOR_WALKED, MARKER_WALKED),
		_zone(ok_left, left, "ok", LABEL_OK, COLOR_OK, MARKER_OK),
		_zone(left, good_right, "good", LABEL_GOOD, COLOR_GOOD, MARKER_GOOD),
		_zone(good_right, ok_right, "ok", LABEL_OK, COLOR_OK, MARKER_OK),
		_zone(ok_right, 1.0, "walked", LABEL_WALKED, COLOR_WALKED, MARKER_WALKED),
	]


func _zone(from: float, to: float, value: String, label: String,
		color: Color, marker: Color) -> Dictionary:
	return {
		"from": from, "to": to, "value": value,
		"label": label, "color": color, "marker_color": marker,
	}


func _close() -> void:
	_moving = false


func _process(delta: float) -> void:
	if not is_open() or not _moving:
		return
	_position += delta * _speed * _direction
	if _position >= 1.0:
		_position = 2.0 - _position
		_direction = -1.0
		_on_bounce()
	elif _position <= 0.0:
		_position = -_position
		_direction = 1.0
		_on_bounce()
	_position = clampf(_position, 0.0, 1.0)
	_update_marker()


## Отскок от края: ползунок чуть ускоряется, но не выше SPEED_MAX.
func _on_bounce() -> void:
	_speed = minf(_speed * BOUNCE_KEEP + SPEED_STEP, SPEED_MAX)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open():
		return
	if event.is_action_pressed("jump") or event.is_action_pressed("ui_accept"):
		_on_action_pressed()
		get_viewport().set_input_as_handled()
		return
	super._unhandled_input(event)


# ---------------------------------------------------------------------------
# UI
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# STOP, а не IGNORE: под торгом остаётся открытая лавка, и клики не должны
	# проваливаться в её кнопки.
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.06, 0.07, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(BAR_WIDTH + 60.0, 0.0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 21)
	_title_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.74))
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title_label)

	_hint_label = Label.new()
	_hint_label.add_theme_font_size_override("font_size", 13)
	_hint_label.add_theme_color_override("font_color", Color(0.78, 0.8, 0.72))
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_hint_label)

	_price_label = Label.new()
	_price_label.add_theme_font_size_override("font_size", 13)
	_price_label.add_theme_color_override("font_color", Color(0.88, 0.9, 0.78))
	_price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_price_label)

	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(BAR_WIDTH, BAR_HEIGHT)
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_bar)

	var background := ColorRect.new()
	background.color = Color(0.10, 0.11, 0.12, 1.0)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bar.add_child(background)

	_zones_root = Control.new()
	_zones_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zones_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bar.add_child(_zones_root)

	_marker = ColorRect.new()
	_marker.color = Color(1.0, 0.94, 0.72)
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.anchor_bottom = 1.0
	_marker.offset_left = -2.0
	_marker.offset_right = 2.0
	_bar.add_child(_marker)

	_zone_label = Label.new()
	_zone_label.add_theme_font_size_override("font_size", 14)
	_zone_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_zone_label)

	_result_label = Label.new()
	_result_label.add_theme_font_size_override("font_size", 16)
	_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_result_label)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)

	_action_button = Button.new()
	_action_button.custom_minimum_size = Vector2(190, 36)
	_action_button.pressed.connect(_on_action_pressed)
	row.add_child(_action_button)

	var cancel_button := Button.new()
	cancel_button.text = "Уйти (Esc)"
	cancel_button.custom_minimum_size = Vector2(120, 36)
	cancel_button.pressed.connect(cancel)
	row.add_child(cancel_button)


func _build_zones() -> void:
	for child in _zones_root.get_children():
		_zones_root.remove_child(child)
		child.queue_free()
	for zone in ZONES:
		var strip := ColorRect.new()
		strip.color = zone.get("color", Color(0.4, 0.4, 0.4, 0.5))
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.anchor_left = float(zone.get("from", 0.0))
		strip.anchor_right = float(zone.get("to", 1.0))
		strip.anchor_bottom = 1.0
		strip.offset_top = 2.0
		strip.offset_bottom = -2.0
		_zones_root.add_child(strip)
	_bar.move_child(_marker, _bar.get_child_count() - 1)


func _update_marker() -> void:
	_marker.anchor_left = _position
	_marker.anchor_right = _position
	var zone := zone_at(_position)
	if zone.is_empty():
		_zone_label.text = ""
		return
	_zone_label.text = String(zone.get("label", ""))
	var color: Color = zone.get("marker_color", Color(1.0, 0.94, 0.72))
	_marker.color = color
	_zone_label.add_theme_color_override("font_color", color)


# ---------------------------------------------------------------------------
# Логика
# ---------------------------------------------------------------------------

## Публичная: по ней лавка и тесты понимают, в какой зоне остановился ползунок.
func zone_at(position: float) -> Dictionary:
	for zone in ZONES:
		if position >= float(zone.get("from", 0.0)) and position <= float(zone.get("to", 1.0)):
			return zone
	return {}


func _on_action_pressed() -> void:
	if not is_open():
		return
	# Второй нажим — «забрать выручку» и закрыть торг.
	if _price_named:
		_action_button.disabled = true
		finish(_result)
		return
	var zone := zone_at(_position)
	var zone_value := String(zone.get("value", "ok"))
	var price := offer_price(_base_price, zone_value)
	_result = {
		"zone": zone_value,
		"multiplier": multiplier_for(zone_value),
		"base_price": _base_price,
		"price": price,
		"label": String(zone.get("label", "")),
	}
	_price_named = true
	_moving = false
	_action_button.text = "Забрать выручку (Пробел)"
	match zone_value:
		"good":
			_result_label.text = "Выгодная сделка! +25%% → %d ₽" % price
			_result_label.add_theme_color_override("font_color", Color(0.64, 0.95, 0.6))
		"walked":
			_result_label.text = "Покупатель сбил цену: −15%% → %d ₽" % price
			_result_label.add_theme_color_override("font_color", Color(0.95, 0.62, 0.55))
		_:
			_result_label.text = "Обычная цена → %d ₽" % price
			_result_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.72))
