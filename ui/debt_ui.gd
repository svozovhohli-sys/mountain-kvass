extends MinigameBase
## Внесение платежа по долгу — у Деда Степана ([R]) и в почтовом ящике.
##
## Долг гасится частями, поэтому окно показывает остаток, деньги на руках и
## кнопки на 1 000 / 10 000 / «всё, что есть». Экономика — по-прежнему в
## WorldState, пороги писем и финал ловит Story через EventBus.money_changed.

const PRESET_PAYMENTS: Array[int] = [1_000, 10_000]


func _ready() -> void:
	_build_ui()
	super._ready()


func _open() -> void:
	_rebuild()


## Публичная точка для кнопок и тестов: amount <= 0 — «всё, что есть».
func pay(amount: int) -> Dictionary:
	var payable := amount
	if payable <= 0:
		payable = mini(WorldState.money, WorldState.debt)
	var result: Dictionary = Story.pay_debt(payable)
	if bool(result.get("ok", false)):
		_set_status("Внесено %s ₽. Осталось %s ₽." % [
			_format_money(int(result.get("paid", 0))),
			_format_money(WorldState.debt),
		])
	else:
		_set_status("Платить пока нечем")
	_rebuild()
	return result


var _money_label: Label
var _debt_label: Label
var _list: VBoxContainer
var _status_label: Label


# ---------------------------------------------------------------------------
# UI
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.06, 0.07, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(500, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	var title := Label.new()
	title.text = "Платёж по долгу"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.74))
	box.add_child(title)

	_debt_label = Label.new()
	_debt_label.add_theme_font_size_override("font_size", 15)
	box.add_child(_debt_label)

	_money_label = Label.new()
	_money_label.add_theme_font_size_override("font_size", 14)
	box.add_child(_money_label)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	box.add_child(_list)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", Color(0.82, 0.88, 0.74))
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status_label)

	var close_button := Button.new()
	close_button.text = "Закрыть (Esc)"
	close_button.custom_minimum_size = Vector2(0, 34)
	close_button.pressed.connect(cancel)
	box.add_child(close_button)


func _rebuild() -> void:
	if _list == null:
		return
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()

	var debt := WorldState.debt
	var money := WorldState.money
	_debt_label.text = "Долг: %s ₽" % _format_money(maxi(debt, 0))
	_money_label.text = "Денег на руках: %s ₽" % _format_money(money)

	if debt <= 0:
		_set_status("Долг закрыт.")
		return

	_add_row(
		"Внести всё, что есть (%s ₽)" % _format_money(mini(money, debt)),
		money > 0,
		pay.bind(0)
	)
	for preset in PRESET_PAYMENTS:
		_add_row(
			"Внести %s ₽" % _format_money(preset),
			money >= preset and debt >= preset,
			pay.bind(preset)
		)


func _add_row(title: String, enabled: bool, action: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 14)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)

	var button := Button.new()
	button.text = "→"
	button.custom_minimum_size = Vector2(52, 30)
	button.disabled = not enabled
	button.pressed.connect(action)
	row.add_child(button)

	_list.add_child(row)


func _set_status(text: String) -> void:
	if _status_label != null:
		_status_label.text = text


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
