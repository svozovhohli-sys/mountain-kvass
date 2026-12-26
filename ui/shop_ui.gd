class_name ShopUi
extends MinigameBase
## Диалог лавки у дороги: продажа бутылок, закупка расходников, выплата долга.
##
## Цена бутылки считается по batch_quality: база и вилка — из FlavorData сорта
## (классика 100–140 ₽, окрошечный 150–200 ₽). Этикетка в расчёт
## НЕ входит: косметика не должна влиять на экономику (DESIGN.md §4.7).
## Все покупки/продажи идут через WorldState.apply_intent.

const BOTTLE := "bottle_kvass_classic"
const OKROSHKA_BOTTLE := "bottle_kvass_okroshka"
const VINEGAR := "vinegar_kvass"

## Сорта (FlavorData.id, см. core/ids.gd). Цена приходит из .tres, а не из кода.
const SORT_CLASSIC := "classic_rye"
const SORT_OKROSHKA := "okroshka"

const BASE_PRICE := 100
const MAX_PRICE := 140
const VINEGAR_PRICE := 40

const EMPTY_BOTTLE_PRICE := 15
const YEAST_PRICE := 60
const SEEDS_PRICE := 50

const ROAST_BONUS := {"light": 0, "medium": 15, "dark": 10}
const FERMENT_BONUS := 25

var _money_label: Label
var _list: VBoxContainer
var _status_label: Label


func _ready() -> void:
	_build_ui()
	super._ready()


func _open() -> void:
	_rebuild()


# ---------------------------------------------------------------------------
# Цена
# ---------------------------------------------------------------------------

## Публичная формула классики: её же проверяет test_step3 (этикетка бонуса не даёт).
## Сама вилка — из `data/flavors/classic_rye.tres` (100–140 ₽).
static func price_for(quality: Dictionary) -> int:
	return price_for_flavor(SORT_CLASSIC, quality)


## Цена бутылки сорта: база и вилка — из FlavorData (base_price_min/max),
## надбавки за обжарку и удачное брожение — общие. Если .tres не найден,
## работает старая вилка классики, чтобы лавка не падала.
static func price_for_flavor(flavor_id: String, quality: Dictionary) -> int:
	var low := BASE_PRICE
	var high := MAX_PRICE
	var flavor: FlavorData = Registry.get_flavor(flavor_id) if Registry != null else null
	if flavor != null and flavor.base_price_max > 0:
		low = maxi(flavor.base_price_min, 1)
		high = maxi(flavor.base_price_max, low)
	var price := low
	var roast := String(quality.get("roast", "medium"))
	price += int(ROAST_BONUS.get(roast, 0))
	if String(quality.get("ferment", "optimal")) == "optimal":
		price += FERMENT_BONUS
	return clampi(price, low, high)


func bottle_price() -> int:
	return price_for(WorldState.batch_quality)


func okroshka_price() -> int:
	return price_for_flavor(SORT_OKROSHKA, WorldState.batch_quality)


# ---------------------------------------------------------------------------
# Действия
# ---------------------------------------------------------------------------

func sell_bottle() -> void:
	if not _consume(BOTTLE, 1):
		_set_status("Нет бутылок кваса")
		return
	var price := bottle_price()
	WorldState.apply_intent({"action": "add_money", "amount": price})
	_mark_first_sale()
	_set_status("Продано за %d ₽" % price)
	_rebuild()


## Окрошечный сорт: лавка принимает его по своей вилке из FlavorData.
func sell_okroshka() -> void:
	if not _consume(OKROSHKA_BOTTLE, 1):
		_set_status("Нет бутылок окрошечного")
		return
	var price := okroshka_price()
	WorldState.apply_intent({"action": "add_money", "amount": price})
	_mark_first_sale()
	_set_status("Окрошечный продан за %d ₽" % price)
	_rebuild()


func sell_vinegar() -> void:
	if not _consume(VINEGAR, 1):
		_set_status("Нет уксусного кваса")
		return
	WorldState.apply_intent({"action": "add_money", "amount": VINEGAR_PRICE})
	_set_status("Уксус сдан за %d ₽" % VINEGAR_PRICE)
	_rebuild()


func buy_item(item_id: String, price: int) -> void:
	if WorldState.money < price:
		_set_status("Не хватает денег")
		return
	WorldState.apply_intent({"action": "add_money", "amount": -price})
	WorldState.apply_intent({"action": "add_item", "item_id": item_id, "qty": 1})
	_set_status("Куплено: %s" % item_id)
	_rebuild()


func pay_debt(amount: int) -> void:
	var payable := amount
	if payable <= 0:
		payable = mini(WorldState.money, WorldState.debt)
	var result: Dictionary = WorldState.apply_intent({"action": "pay_debt", "amount": payable})
	if bool(result.get("ok", false)):
		_set_status("Долг уменьшен на %d ₽" % int(result.get("paid", 0)))
	else:
		_set_status("Платить пока нечем")
	_rebuild()


func _mark_first_sale() -> void:
	if bool(WorldState.quest_flags.get("first_sale_done", false)):
		return
	WorldState.quest_flags["first_sale_done"] = true
	WorldState.apply_intent({
		"action": "set_quest_step",
		"step_id": "stepan_reward",
		"text": "вернуться к Деду Степану за наградой",
	})
	EventBus.notification.emit("Первая бутылка продана! Степан ждёт.")


func _consume(item_id: String, qty: int) -> bool:
	var result: Dictionary = WorldState.apply_intent({
		"action": "consume_item", "item_id": item_id, "qty": qty,
	})
	return bool(result.get("ok", false))


# ---------------------------------------------------------------------------
# UI
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.06, 0.07, 0.5)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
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
	title.text = "Лавка у дороги"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.74))
	box.add_child(title)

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

	_money_label.text = "Деньги: %d ₽   Долг: %d ₽" % [WorldState.money, WorldState.debt]

	_add_row(
		"Продать бутылку кваса (%d ₽)" % bottle_price(),
		"У вас: %d" % WorldState.get_item_count(BOTTLE),
		WorldState.get_item_count(BOTTLE) > 0,
		sell_bottle
	)
	_add_row(
		"Продать бутылку окрошечного (%d ₽)" % okroshka_price(),
		"У вас: %d" % WorldState.get_item_count(OKROSHKA_BOTTLE),
		WorldState.get_item_count(OKROSHKA_BOTTLE) > 0,
		sell_okroshka
	)
	_add_row(
		"Сдать уксусный квас (%d ₽)" % VINEGAR_PRICE,
		"У вас: %d" % WorldState.get_item_count(VINEGAR),
		WorldState.get_item_count(VINEGAR) > 0,
		sell_vinegar
	)
	_add_row(
		"Купить пустую бутылку (%d ₽)" % EMPTY_BOTTLE_PRICE,
		"Бутылки — расходник розлива",
		WorldState.money >= EMPTY_BOTTLE_PRICE,
		buy_item.bind("empty_bottle", EMPTY_BOTTLE_PRICE)
	)
	_add_row(
		"Купить закваску (%d ₽)" % YEAST_PRICE,
		"Дрожжи для бочки",
		WorldState.money >= YEAST_PRICE,
		buy_item.bind("yeast", YEAST_PRICE)
	)
	_add_row(
		"Купить семена ржи (%d ₽)" % SEEDS_PRICE,
		"Посев на грядку",
		WorldState.money >= SEEDS_PRICE,
		buy_item.bind("rye_seeds", SEEDS_PRICE)
	)
	_add_row(
		"Погасить 100 ₽ долга",
		"",
		WorldState.money > 0 and WorldState.debt > 0,
		pay_debt.bind(100)
	)
	_add_row(
		"Погасить всё, что можно",
		"",
		WorldState.money > 0 and WorldState.debt > 0,
		pay_debt.bind(0)
	)


func _add_row(title: String, hint: String, enabled: bool, action: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var label := Label.new()
	label.text = title if hint.is_empty() else "%s — %s" % [title, hint]
	label.add_theme_font_size_override("font_size", 13)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label)

	var button := Button.new()
	button.text = "→"
	button.custom_minimum_size = Vector2(52, 28)
	button.disabled = not enabled
	button.pressed.connect(action)
	row.add_child(button)

	_list.add_child(row)


func _set_status(text: String) -> void:
	if _status_label != null:
		_status_label.text = text
