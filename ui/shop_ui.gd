class_name ShopUi
extends MinigameBase
## Лавка у дороги: продажа бутылок, торг, скупка лесных даров, выплата долга.
##
## Цена бутылки считается по batch_quality: база и вилка — из FlavorData сорта
## (классика 100–140 ₽, окрошечный 150–200 ₽). Обжарка и брожение дают
## надбавки, а качество варки, розлива и зерна множит итог (×1.0 при идеале).
## Этикетка в расчёт НЕ входит: косметика не должна влиять на экономику (DESIGN.md §4.7).
## Все покупки/продажи идут через WorldState.apply_intent.
##
## Механика Фазы 2.2 «Торг»: при продаже кваса открывается HaggleMinigame;
## итоговая выручка приходит из его finished(result), а списание бутылки и
## деньги остаются здесь, в одном месте.
##
## Разделы открываются по сюжету (решение в `_rebuild`) и есть в «Лавке города»
## (`mode == "city_sales"`, в мире — `City/CitySalesShop`):
##   - «Заказы долины» — после первой продажи Степану (`first_sale_done`);
##   - «Скупка лесных даров» — после знакомства с Ниной (`Story.FLAG_NINA_MET`);
##   - «Настои» и «Оборудование лавки» — после `Story.FLAG_ACT2_DONE`;
##   - «Экспортные заказы» — после расчистки лесопилки (`sawmill_cleared`);
##   - карточки сортов кваса: классика — всегда, окрошечный — после
##     `Story.FLAG_ACT2_DONE`, остальные — после `Story.FLAG_ACT3_DONE` и
##     первой полученной бутылки такого вида (флаг `seen_<item_id>` в
##     quest_flags, чтобы после продажи сорт не пропадал из списка).
##
## Касса самообслуживания (ShopCatalog.SELF_CHECKOUT) — покупка-флаг
## `has_self_checkout`. Пока её нет, лавка принимает квас ТОЛЬКО через торг
## (кнопка «Продать» перенаправляет в HaggleMinigame); касса открывает
## мгновенную продажу в один клик. Публичные sell_bottle()/sell_okroshka()
## остаются мгновенным путём для headless-тестов и для купленной кассы.
##
## Лесные дары (Фаза 2.3):
##   - скупка ягод, грибов и трав поштучно (цены — ShopCatalog.SELL_GOODS);
##   - настои: классическая бутылка + ягоды/травы превращаются в ягодный или
##     травяной сорт прямо в лавке (рецепты лежат в data/recipes/, но кнопка
##     «Настоять» не требует бочки — попробовать новый вкус можно сразу).
##
## Пикап у лавки: отдельной кнопки «Продать груз из кузова» больше нет. Товар
## у прилавка считается по одному правилу — ItemAccess: руки игрока, кузов
## ближайшей тачки и кузов ближайшего пикапа (радиус ItemAccess.REACH от
## shop_point). Списание идёт тем же путём (руки → тачка → кузов), поэтому
## предметы не теряются и не удваиваются, а карточки показывают «у вас» ровно
## то, что реально можно взять. Опт +10% за ≥6 бутылок остаётся у рейса [R]
## у прилавка (PickupTruck.deliver_to_shop) — там же, где он был, и отдельной
## плашки не требует.

const HaggleScript := preload("res://ui/haggle_minigame.gd")
const KvassThemeScript := preload("res://ui/kvass_theme.gd")
const ShopCatalogScript := preload("res://data/shop_catalog.gd")
const ValleyContractsScript := preload("res://core/contracts.gd")
const ExportOrdersScript := preload("res://core/export_orders.gd")
const StoryQuestsScript := preload("res://core/story_quests.gd")
const CityHelpScript := preload("res://core/city_help.gd")
const HutorScript := preload("res://core/hutor.gd")
## Группа пикапа (PickupTruck.TRUCK_GROUP).
## Строкой, а не preload: pickup_truck.gd сам грузит shop_ui.gd, цикл недопустим.
const TRUCK_GROUP := "pickup_truck"
const TRUCK_SHOP_REACH := 8.0
## Точка продавца в «Лавке города» (локально от узла павильона CitySalesShop):
## внутри, за прилавком, взгляд через окно продавца на улицу (-Z). Камеру
## продавцу даёт 3D-торг (ui/haggle_minigame.gd), поза игрока возвращается после.
const SELLER_LOCAL := Vector3(-1.10, 0.02, -0.35)

## Постоянные покупатели. speed — темп ползунка торга (чем больше, тем он быстрее
## и тем труднее попасть в зелёную зону).
const CLIENTS := [
	{"name": "Купец Захар", "speed": 1.30, "note": "торгуется жёстко, ползунок летает"},
	{"name": "Соседка Глафира", "speed": 0.95, "note": "не спешит и любит выгодные сделки"},
	{"name": "Путник Тимофей", "speed": 1.15, "note": "с дороги, берёт что есть, но считает"},
	{"name": "Трактирщик Мирон", "speed": 1.05, "note": "берёт оптом, торгуется по-деловому"},
]

const BOTTLE := "bottle_kvass_classic"
const OKROSHKA_BOTTLE := "bottle_kvass_okroshka"
const BERRY_BOTTLE := "bottle_kvass_berry"
const HERBAL_BOTTLE := "bottle_kvass_herbal"
const LEGEND_BOTTLE := "bottle_kvass_legend"
const SMOKED_BOTTLE := "bottle_kvass_smoked"
const HONEY_BOTTLE := "bottle_kvass_honey"
const GINGER_BOTTLE := "bottle_kvass_ginger"
const NEW_SORT_BOTTLES: Array[String] = [SMOKED_BOTTLE, HONEY_BOTTLE, GINGER_BOTTLE]
const VINEGAR := "vinegar_kvass"

## База цены новых сортов. Качество партии множит её (quality_factor), как и
## у сортов из FlavorData: брак дешевле, идеал — ровно 210 / 195 ₽.
const BERRY_PRICE := 210
const HERBAL_PRICE := 195

## kind -> {bottle, ingredient, name, icon} для секции «Настои из лесных даров».
const INFUSIONS := {
	"berry": {
		"bottle": "bottle_kvass_berry",
		"ingredient": "forest_berries",
		"name": "Ягодный квас",
		"icon": "bottle_berry",
	},
	"herbal": {
		"bottle": "bottle_kvass_herbal",
		"ingredient": "wild_herbs",
		"name": "Травяной квас",
		"icon": "bottle_herbal",
	},
}

## Сорта (FlavorData.id, см. core/ids.gd). Цена приходит из .tres, а не из кода.
const SORT_CLASSIC := "classic_rye"
const SORT_OKROSHKA := "okroshka"

const BASE_PRICE := 100
const MAX_PRICE := 140
const VINEGAR_PRICE := 40

const ROAST_BONUS := {"light": 0, "medium": 15, "dark": 10}
const FERMENT_BONUS := 25

## Качество остальных этапов партии — множитель вокруг цены, а не жёсткая
## надбавка: идеальный процесс (ok / ok / grain 1.0) даёт ×1.0 и не меняет
## прежние цены, а брак честно снижает выручку. Отсутствующий ключ (старый
## сейв или партия без этапа) считается идеальным.
const BOIL_FACTORS := {"spilled": 0.7, "weak": 0.88, "ok": 1.0}
const BOTTLE_FACTORS := {"thin": 0.85, "ok": 1.0, "foam": 0.8}
## Даже плохое зерно — это зерно: factor не падает до нуля.
const GRAIN_MIN_FACTOR := 0.7

const ICON_PX := 64
const CARD_MIN_WIDTH := 392.0
const CARD_BG := Color(0.10, 0.088, 0.072, 1.0)
const SELL_ACCENT := Color(0.46, 0.72, 0.5)
const MARKET_ACCENT := Color(0.78, 0.66, 0.36)
const DISABLED_ACCENT := Color(0.36, 0.36, 0.38)

## Базовая вёрстка окна (1280×720). Числа живут здесь, а не в `_build_ui`, чтобы
## `_apply_ui_scale` пересчитывал всё окно под физический размер монитора:
## на маленьком/узком экране панель ужимается и не обрезается скроллом.
const PANEL_WIDTH := 860.0
const PANEL_MARGIN_X := 20
const PANEL_MARGIN_Y := 16
const BOX_SEPARATION := 8
const CARD_SEPARATION := 8
const CARD_PAD_X := 10.0
const CARD_PAD_Y := 8.0
const TITLE_FONT_SIZE := 24
const MONEY_FONT_SIZE := 16
const SECTION_FONT_SIZE := 16
const HINT_FONT_SIZE := 14
const STATUS_FONT_SIZE := 14
## Покупки дороже этой суммы и «Продать все» спрашивают подтверждение.
const CONFIRM_PRICE := 10000
const ICON_DEFAULT_PX := 56
const SCROLL_MIN_HEIGHT := 400.0
## Сколько места кроме скролла занимают заголовки, статус и кнопка «Закрыть».
const NON_SCROLL_HEIGHT := 200.0

## kind -> ImageTexture. Иконки процедурные, поэтому кэш статический:
## карточки пересобираются на каждую покупку, а картинки — один раз.
static var _icon_cache: Dictionary = {}

var _panel: PanelContainer
var _margin: MarginContainer
var _vbox: VBoxContainer
var _content: VBoxContainer
var _scroll: ScrollContainer
var _title_label: Label
var _money_label: Label
var _sell_flow: HFlowContainer
var _sell_hint_label: Label
var _contracts_flow: HFlowContainer
var _forest_flow: HFlowContainer
var _infusion_flow: HFlowContainer
var _equipment_flow: HFlowContainer
## Секции, скрываемые до сюжетной точки открытия (см. шапку файла).
var _orders_box: VBoxContainer
var _forest_box: VBoxContainer
var _infusion_box: VBoxContainer
var _equipment_box: VBoxContainer
var _status_label: Label
var _supply_grid: GridContainer = null
## Магазин города: секция «Улучшения» (Пахарь, тиры станков, конвейер) —
## открывается расчисткой лесопилки (sawmill_cleared) и строится только в
## режиме city_supply.
var _upgrades_box: VBoxContainer = null
var _upgrades_flow: HFlowContainer = null
## Лавка города (city_sales): секция «Экспортные заказы» — открывается
## расчисткой лесопилки (sawmill_cleared), сдаётся здесь же.
var _export_box: VBoxContainer = null
var _export_flow: HFlowContainer = null
var _export_title: Label = null
## Магазин города: секция «Рецепты кваса» (разовые покупки-флаги).
var _recipes_flow: HFlowContainer = null
## Своя лавка (mode = "own_shop"): выбор наценки.
var _own_price_flow: HFlowContainer = null
## Точка прилавка задаётся миром (городские лавки и своя лавка) до открытия.
var shop_point: Vector3 = Vector3.ZERO
var title := "Лавка города"
## Режимы: "city_sales" — лавка города (продажа кваса, заказы долины, лесные
## дары, настои, оборудование лавки, экспорт); "city_supply" — магазин товаров;
## "own_shop" — своя лавка у дороги (Акт V): продажа кваса в один клик по цене
## с выбранной наценкой (StoryQuests.ROADSIDE_MODES).
var mode := "city_sales"
var _haggle: MinigameBase = null
## Индекс текущего покупателя в CLIENTS; меняется после каждой сделки торга.
var _client_index := 0
## Исходная поза игрока до входа в 3D-торг (вернуть после сделки/отмены).
var _seller_return: Dictionary = {}
## Заголовок вкладки «Заказы»: в нём показываем число доступных заказов.
var _orders_title: Label = null
## Модальное подтверждение дорогих/необратимых действий (своя панель поверх лавки).
var _confirm_layer: Control = null
var _confirm_label: Label = null
var _confirm_action: Callable = Callable()
var _confirm_open := false


func _ready() -> void:
	_build_ui()
	super._ready()


func _open() -> void:
	_rebuild()


func _unhandled_input(event: InputEvent) -> void:
	# Открыто подтверждение: Esc отменяет его, а не закрывает лавку.
	if _confirm_open:
		if event.is_action_pressed("pause_menu") or event.is_action_pressed("ui_cancel"):
			_cancel_confirm()
			get_viewport().set_input_as_handled()
		return
	# Пока открыт торг, Esc принадлежит ему — лавку не закрываем.
	if _haggle != null:
		return
	super._unhandled_input(event)


# ---------------------------------------------------------------------------
# Подтверждение действий и формат денег
# ---------------------------------------------------------------------------

## Деньги с пробелами-разделителями разрядов: 1 000 000 ₽.
static func format_money(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	var count := 0
	for i in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = " " + out
	return ("-" if value < 0 else "") + out


## Обёртка для кнопки: дорогая покупка сначала спрашивает подтверждение.
func _confirmed(action: Callable, price: int, title: String) -> Callable:
	if price < CONFIRM_PRICE:
		return action
	return func() -> void:
		_ask_confirm("Купить «%s» за %s ₽?" % [title, format_money(price)], action)


func _confirm_sell_all(item_id: String, price: int, have: int) -> void:
	if have <= 0:
		return
	_ask_confirm(
		"Продать всё «%s» ×%d за %s ₽?" % [_item_name(item_id), have, format_money(price * have)],
		sell_forest.bind(item_id, 0)
	)


func _ask_confirm(text: String, on_yes: Callable) -> void:
	if _confirm_layer == null:
		on_yes.call()
		return
	_confirm_label.text = text
	_confirm_action = on_yes
	_confirm_open = true
	_confirm_layer.visible = true


func _on_confirm_yes() -> void:
	var action := _confirm_action
	_cancel_confirm()
	if action.is_valid():
		action.call()


func _cancel_confirm() -> void:
	_confirm_open = false
	_confirm_action = Callable()
	if _confirm_layer != null:
		_confirm_layer.visible = false


# ---------------------------------------------------------------------------
# Цена
# ---------------------------------------------------------------------------

## Публичная формула классики: её же проверяет test_step3 (этикетка бонуса не даёт).
## Сама вилка — из `data/flavors/classic_rye.tres` (100–140 ₽).
static func price_for(quality: Dictionary) -> int:
	return price_for_flavor(SORT_CLASSIC, quality)


## Цена бутылки сорта: база и вилка — из FlavorData (base_price_min/max),
## надбавки за обжарку и удачное брожение — общие. Качество варки, розлива и
## зерна двигает итог множителем quality_factor (×1.0 при идеале). Если .tres
## не найден, работает старая вилка классики, чтобы лавка не падала.
static func price_for_flavor(flavor_id: String, quality: Dictionary) -> int:
	var low := BASE_PRICE
	var high := MAX_PRICE
	var flavor: FlavorData = Registry.get_flavor(flavor_id) if Registry != null else null
	if flavor != null and flavor.base_price_max > 0:
		low = maxi(flavor.base_price_min, 1)
		high = maxi(flavor.base_price_max, low)
	var price := float(low)
	var roast := String(quality.get("roast", "medium"))
	price += float(ROAST_BONUS.get(roast, 0))
	if String(quality.get("ferment", "optimal")) == "optimal":
		price += float(FERMENT_BONUS)
	return clampi(int(round(price * quality_factor(quality))), low, high)


## Множитель цены от качества партии: варка, розлив и зерно. Идеальная
## цепочка (boil="ok", bottle="ok", grain=1.0) — ровно ×1.0, поэтому цены
## сортов из FlavorData остаются прежними.
static func quality_factor(quality: Dictionary) -> float:
	var factor := 1.0
	factor *= float(BOIL_FACTORS.get(String(quality.get("boil", "ok")), 1.0))
	factor *= float(BOTTLE_FACTORS.get(String(quality.get("bottle", "ok")), 1.0))
	var grain := clampf(float(quality.get("grain", 1.0)), 0.0, 1.0)
	factor *= lerpf(GRAIN_MIN_FACTOR, 1.0, grain)
	return clampf(factor, 0.1, 2.0)


## Цена «фиксированных» сортов (ягодный, травяной): база постоянная, но
## качество партии всё равно двигает её множителем — это не жёсткий фикс.
static func price_with_quality_multiplier(base: int, quality: Dictionary) -> int:
	return maxi(1, int(round(float(base) * quality_factor(quality))))


func bottle_price() -> int:
	return price_for(WorldState.batch_quality)


func okroshka_price() -> int:
	return price_for_flavor(SORT_OKROSHKA, WorldState.batch_quality)


## Ягодный и травяной сорта: база 210 / 195 ₽ из INFUSIONS-каталога, но цена
## умножается на качество партии — плохая варка/розлив/зерно дешевле.
func berry_price() -> int:
	return price_with_quality_multiplier(BERRY_PRICE, WorldState.batch_quality)


func herbal_price() -> int:
	return price_with_quality_multiplier(HERBAL_PRICE, WorldState.batch_quality)


## «Легенда долины»: идеальное качество, цена фиксированная (420 ₽) плюс бонусы.
func legend_price() -> int:
	return _sale_price(ShopCatalogScript.LEGEND_PRICE, LEGEND_BOTTLE)


## Базовая цена предмета из ItemData (новые бутылки, ящики и кеги).
func _item_base_price(item_id: String) -> int:
	var item: ItemData = Registry.get_item(item_id) if Registry != null else null
	return maxi(1, int(item.base_price)) if item != null else 1


## Новые хуторские сорта: база ItemData × качество партии (как у настоев).
func _sort_bottle_price(item_id: String) -> int:
	return price_with_quality_multiplier(_item_base_price(item_id), WorldState.batch_quality)


func smoked_price() -> int:
	return _sort_bottle_price(SMOKED_BOTTLE)


func honey_price() -> int:
	return _sort_bottle_price(HONEY_BOTTLE)


func ginger_price() -> int:
	return _sort_bottle_price(GINGER_BOTTLE)


## Опт: ящик/кега — база ItemData (12 бутылок +10%) × множители режима.
## Для предпросмотра на карточке (не списывает выдержку).
func wholesale_price(item_id: String) -> int:
	return _sale_price(_item_base_price(item_id), item_id)


## Реальная продажа: списать выдержку и умножить цену на AGED_MULTIPLIER (×1.27).
func _sale_with_aged(price: int, item_id: String) -> Dictionary:
	var aged := HutorScript.consume_aged(item_id)
	if aged:
		price = int(round(float(price) * HutorScript.AGED_MULTIPLIER))
	return {"price": price, "aged": aged}


func _aged_suffix(aged: bool) -> String:
	return " (выдержанный +27%)" if aged else ""


## Своя лавка у дороги (Акт V).
func _is_own_shop() -> bool:
	return mode == "own_shop"


## Итоговая цена продажи: золотой знак качества (+20%), наценка своей лавки и —
## только в «Лавке города» (city_sales) — бонус за поручения горожан.
func _sale_price(base: int, item_id: String = "") -> int:
	var extra := 1.0
	if mode == "city_sales" and not item_id.is_empty():
		extra = CityHelpScript.sale_multiplier(item_id)
	return StoryQuestsScript.sale_price(base, _is_own_shop(), extra)


## Цена для карточки «Продажа кваса»: в «Лавке города» показываем итоговую с
## бонусом горожан, в остальных режимах — прежнюю базовую цену.
func _card_price(base: int, item_id: String) -> int:
	return _sale_price(base, item_id) if mode == "city_sales" else base


## В своей лавке торга нет: продажа в один клик, как с кассой самообслуживания.
func _instant_sale() -> bool:
	return has_self_checkout() or _is_own_shop()


## Публичная: куплена ли касса самообслуживания (флаг в WorldState.quest_flags).
func has_self_checkout() -> bool:
	return bool(WorldState.quest_flags.get(String(ShopCatalogScript.SELF_CHECKOUT["flag"]), false))


# ---------------------------------------------------------------------------
# Действия
# ---------------------------------------------------------------------------

## Публичная: мгновенная продажа бутылки. Путь headless-тестов и купленной
## кассы самообслуживания; «Продать» без кассы UI перенаправляет в торг.
func sell_bottle() -> void:
	if _haggle != null:
		return
	if not _consume(BOTTLE, 1):
		_set_status("Нет бутылок кваса")
		return
	var deal := _sale_with_aged(_sale_price(bottle_price(), BOTTLE), BOTTLE)
	var price := int(deal["price"])
	WorldState.apply_intent({"action": "add_money", "amount": price})
	_mark_shop_sale()
	_set_status("Продано за %s ₽%s" % [format_money(price), _aged_suffix(bool(deal["aged"]))])
	_rebuild()


## Окрошечный сорт: лавка принимает его по своей вилке из FlavorData.
## Публичная, как и sell_bottle(): мгновенный путь для тестов и кассы.
func sell_okroshka() -> void:
	if _haggle != null:
		return
	if not _consume(OKROSHKA_BOTTLE, 1):
		_set_status("Нет бутылок окрошечного")
		return
	var deal := _sale_with_aged(_sale_price(okroshka_price(), OKROSHKA_BOTTLE), OKROSHKA_BOTTLE)
	var price := int(deal["price"])
	WorldState.apply_intent({"action": "add_money", "amount": price})
	_mark_shop_sale()
	_set_status("Окрошечный продан за %s ₽%s" % [format_money(price), _aged_suffix(bool(deal["aged"]))])
	_rebuild()


## Кнопка «Продать» классики: без кассы самообслуживания уводит в торг.
func sell_bottle_pressed() -> void:
	if _instant_sale():
		sell_bottle()
		return
	sell_bottle_haggled()


## Кнопка «Продать» окрошечного: без кассы самообслуживания уводит в торг.
func sell_okroshka_pressed() -> void:
	if _instant_sale():
		sell_okroshka()
		return
	sell_okroshka_haggled()


## Ягодный сорт: база BERRY_PRICE, умноженная на качество партии; путь — как
## у остальных сортов. Публичная, как и sell_bottle(): мгновенный путь для
## тестов и купленной кассы.
func sell_berry() -> void:
	if _haggle != null:
		return
	if not _consume(BERRY_BOTTLE, 1):
		_set_status("Нет бутылок ягодного")
		return
	var deal := _sale_with_aged(_sale_price(berry_price(), BERRY_BOTTLE), BERRY_BOTTLE)
	var price := int(deal["price"])
	WorldState.apply_intent({"action": "add_money", "amount": price})
	_mark_shop_sale()
	_set_status("Ягодный продан за %s ₽%s" % [format_money(price), _aged_suffix(bool(deal["aged"]))])
	_rebuild()


## Травяной сорт: база HERBAL_PRICE, умноженная на качество партии.
func sell_herbal() -> void:
	if _haggle != null:
		return
	if not _consume(HERBAL_BOTTLE, 1):
		_set_status("Нет бутылок травяного")
		return
	var deal := _sale_with_aged(_sale_price(herbal_price(), HERBAL_BOTTLE), HERBAL_BOTTLE)
	var price := int(deal["price"])
	WorldState.apply_intent({"action": "add_money", "amount": price})
	_mark_shop_sale()
	_set_status("Травяной продан за %s ₽%s" % [format_money(price), _aged_suffix(bool(deal["aged"]))])
	_rebuild()


## «Легенда долины»: идеальное качество, 420 ₽ (плюс золотой знак / наценка).
func sell_legend() -> void:
	if _haggle != null:
		return
	if not _consume(LEGEND_BOTTLE, 1):
		_set_status("Нет бутылок «Легенды долины»")
		return
	var deal := _sale_with_aged(legend_price(), LEGEND_BOTTLE)
	var price := int(deal["price"])
	WorldState.apply_intent({"action": "add_money", "amount": price})
	_mark_shop_sale()
	_set_status("«Легенда долины» продана за %s ₽%s" % [format_money(price), _aged_suffix(bool(deal["aged"]))])
	_rebuild()


## Новые хуторские сорта: общий путь продажи и выдержки.
func _sell_new_sort(item_id: String, base: int, title: String, fail_text: String) -> void:
	if _haggle != null:
		return
	if not _consume(item_id, 1):
		_set_status(fail_text)
		return
	var deal := _sale_with_aged(_sale_price(base, item_id), item_id)
	var price := int(deal["price"])
	WorldState.apply_intent({"action": "add_money", "amount": price})
	_mark_shop_sale()
	_set_status("%s продан за %s ₽%s" % [title, format_money(price), _aged_suffix(bool(deal["aged"]))])
	_rebuild()


func sell_smoked() -> void:
	_sell_new_sort(SMOKED_BOTTLE, smoked_price(), "Копчёный", "Нет бутылок копчёного")


func sell_honey() -> void:
	_sell_new_sort(HONEY_BOTTLE, honey_price(), "Медовый", "Нет бутылок медового")


func sell_ginger() -> void:
	_sell_new_sort(GINGER_BOTTLE, ginger_price(), "Имбирный", "Нет бутылок имбирного")


func sell_smoked_pressed() -> void:
	if _instant_sale():
		sell_smoked()
		return
	sell_smoked_haggled()


func sell_honey_pressed() -> void:
	if _instant_sale():
		sell_honey()
		return
	sell_honey_haggled()


func sell_ginger_pressed() -> void:
	if _instant_sale():
		sell_ginger()
		return
	sell_ginger_haggled()


## Опт: продать 1 ящик или кегу по базе ItemData × множители режима.
func sell_wholesale(item_id: String) -> bool:
	if _haggle != null:
		return false
	if not (HutorScript.is_crate(item_id) or HutorScript.is_keg(item_id)):
		_set_status("Лавка берёт оптом только ящики и кеги")
		return false
	if not _consume(item_id, 1):
		_set_status("Нет: %s" % _item_name(item_id))
		return false
	var deal := _sale_with_aged(_sale_price(_item_base_price(item_id), item_id), item_id)
	var price := int(deal["price"])
	WorldState.apply_intent({"action": "add_money", "amount": price})
	_mark_shop_sale()
	_set_status("%s продан за %s ₽%s" % [_item_name(item_id), format_money(price), _aged_suffix(bool(deal["aged"]))])
	_rebuild()
	return true


## Кнопка «Продать» ягодного: без кассы самообслуживания уводит в торг.
func sell_berry_pressed() -> void:
	if _instant_sale():
		sell_berry()
		return
	sell_berry_haggled()


## Кнопка «Продать» травяного: без кассы самообслуживания уводит в торг.
func sell_herbal_pressed() -> void:
	if _instant_sale():
		sell_herbal()
		return
	sell_herbal_haggled()


## Кнопка «Продать» «Легенду долины»: в своей лавке и с кассой — в один клик,
## иначе торг.
func sell_legend_pressed() -> void:
	if _instant_sale():
		sell_legend()
		return
	sell_legend_haggled()


## Скупка лесного дара: qty <= 0 — продать всё, что есть. Возвращает выручку.
func sell_forest(item_id: String, qty: int = 1) -> int:
	if _haggle != null:
		return 0
	var price := ShopCatalogScript.sell_price_of(item_id)
	if price <= 0:
		_set_status("Лавка такое не берёт")
		return 0
	var have := _have(item_id)
	var amount := have if qty <= 0 else mini(qty, have)
	if amount <= 0:
		_set_status("Нечего продавать: %s" % _item_name(item_id))
		return 0
	if not _consume(item_id, amount):
		return 0
	var income := price * amount
	WorldState.apply_intent({"action": "add_money", "amount": income})
	_set_status("Сдано: %s ×%d за %s ₽" % [_item_name(item_id), amount, format_money(income)])
	_rebuild()
	return income


## Настой: классическая бутылка + лесной дар -> ягодный/травяной сорт.
## Публичная: рецепты те же, что в data/recipes/, но бочка тут не нужна.
func infuse(kind: String) -> bool:
	if _haggle != null:
		return false
	if not INFUSIONS.has(kind):
		_set_status("Такого настоя пока нет")
		return false
	if not StoryQuestsScript.infusion_known(kind):
		_set_status("Нужен рецепт настоя — он продаётся в магазине города")
		_rebuild()
		return false
	var data: Dictionary = INFUSIONS[kind]
	var ingredient := String(data["ingredient"])
	if not can_infuse(kind):
		_set_status("Нужны классический квас и %s" % _item_name(ingredient))
		_rebuild()
		return false
	if not _consume(BOTTLE, 1):
		_rebuild()
		return false
	if not _consume(ingredient, 1):
		# Классику вернём, чтобы ингредиент не пропал зря.
		ItemAccess.give_near(get_tree(), shop_point, BOTTLE, 1, true)
		_rebuild()
		return false
	# Новый сорт тоже появляется физически: руки → тачка → пол у прилавка.
	ItemAccess.give_near(get_tree(), shop_point, String(data["bottle"]), 1, true)
	_set_status("Настояно: %s" % String(data["name"]))
	_rebuild()
	return true


## Публичная проверка для UI и тестов: есть ли всё для настоя.
## Источник — ItemAccess: руки, ближайшая тачка и кузов ближайшего пикапа.
func can_infuse(kind: String) -> bool:
	if not INFUSIONS.has(kind) or not StoryQuestsScript.infusion_known(kind):
		return false
	var data: Dictionary = INFUSIONS[kind]
	return (
		_have(BOTTLE) > 0
		and _have(String(data["ingredient"])) > 0
	)


func sell_vinegar() -> void:
	if _haggle != null:
		return
	if not _consume(VINEGAR, 1):
		_set_status("Нет уксусного кваса")
		return
	WorldState.apply_intent({"action": "add_money", "amount": VINEGAR_PRICE})
	_set_status("Уксус сдан за %s ₽" % format_money(VINEGAR_PRICE))
	_rebuild()


## Покупка у прилавка: деньги списываются, товар появляется физически —
## руки (если свободны), ближайшая тачка, иначе PhysProp у shop_point.
func buy_item(item_id: String, price: int) -> void:
	if _haggle != null:
		return
	if WorldState.money < price:
		_set_status("Не хватает денег")
		return
	WorldState.apply_intent({"action": "add_money", "amount": -price})
	var given := ItemAccess.give_near(get_tree(), shop_point, item_id, 1, true)
	if given <= 0:
		WorldState.apply_intent({"action": "add_money", "amount": price})
		_set_status("Не удалось выдать товар")
		return
	_set_status("Куплено: %s за %s ₽" % [_item_name(item_id), format_money(price)])
	_rebuild()


## Публичная: покупка кассы самообслуживания. Это не предмет, а флаг
## `quest_flags["has_self_checkout"]`: он снимает обязательный торг.
func buy_self_checkout() -> void:
	if _haggle != null:
		return
	if has_self_checkout():
		_set_status("Касса самообслуживания уже стоит")
		return
	var data := ShopCatalogScript.SELF_CHECKOUT
	var price := int(data["price"])
	if WorldState.money < price:
		_set_status("Не хватает денег: касса стоит %s ₽" % format_money(price))
		return
	WorldState.apply_intent({"action": "add_money", "amount": -price})
	WorldState.quest_flags[String(data["flag"])] = true
	EventBus.notification.emit("Касса самообслуживания установлена: продажа без торга")
	_set_status("Куплено: %s за %s ₽" % [String(data["name"]), format_money(price)])
	_rebuild()


func pay_debt(amount: int) -> void:
	if _haggle != null:
		return
	var payable := amount
	if payable <= 0:
		payable = mini(WorldState.money, WorldState.debt)
	var result: Dictionary = WorldState.apply_intent({"action": "pay_debt", "amount": payable})
	if bool(result.get("ok", false)):
		_set_status("Долг уменьшен на %s ₽" % format_money(int(result.get("paid", 0))))
	else:
		_set_status("Платить пока нечем")
	_rebuild()


## Единственный пикап долины (группа PickupTruck.TRUCK_GROUP); null — машины нет.
func _find_truck() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group(TRUCK_GROUP)


## Пикап, стоящий у прилавка (плоская дистанция ≤ TRUCK_SHOP_REACH). Нужен
## только для подсказки: сам учёт товара делает ItemAccess по shop_point.
func _shop_truck() -> Node:
	var truck := _find_truck()
	if truck == null or not _truck_at_shop(truck):
		return null
	return truck


func _truck_at_shop(truck: Node) -> bool:
	var node := truck as Node3D
	if node == null:
		return false
	var here := Vector2(node.global_position.x, node.global_position.z)
	var shop := Vector2(shop_point.x, shop_point.z)
	return here.distance_to(shop) <= TRUCK_SHOP_REACH


## Доступный товар у прилавка: руки игрока + ближайшая тачка + кузов ближайшего
## пикапа (ItemAccess). Это число видят карточки («у вас: N») и по нему
## считается, что вообще можно продать: «есть в наличии» = «можно взять».
func _have(item_id: String) -> int:
	return ItemAccess.count_near(get_tree(), shop_point, item_id)


## Публичная: сдать заказ долины (деньги, списание товара и флаги — в ValleyContracts).
func deliver_contract(contract_id: String) -> bool:
	if _haggle != null:
		return false
	var result: Dictionary = ValleyContractsScript.deliver(contract_id, get_tree(), shop_point)
	if not bool(result.get("ok", false)):
		match String(result.get("error", "")):
			"not_enough":
				_set_status("Не хватает товара для заказа")
			"not_active":
				_set_status("Заказ уже закрыт или просрочен")
			_:
				_set_status("Такого заказа уже нет")
		_rebuild()
		return false
	_set_status("Заказ сдан: +%s ₽" % format_money(int(result.get("reward", 0))))
	_rebuild()
	return true


# ---------------------------------------------------------------------------
# Торг
# ---------------------------------------------------------------------------

## Открывает мини-игру торга для проданной бутылки. Публичная: её дёргает UI.
func start_haggle(item_id: String, base_price: int, speed := HaggleScript.DEFAULT_SPEED) -> void:
	if _haggle != null:
		return
	if _have(item_id) <= 0:
		_set_status("Продавать нечего — сначала разлейте квас")
		_rebuild()
		return
	var game := HaggleScript.new() as MinigameBase
	if game == null:
		return
	_haggle = game
	game.name = "HaggleMinigame"
	add_child(game)
	game.finished.connect(_on_haggle_finished.bind(item_id))
	game.cancelled.connect(_on_haggle_cancelled)
	game.tree_exited.connect(_on_haggle_tree_exited)
	# 3D-торг идёт от лица продавца: 2D-окно лавки прячем до конца торга,
	# игрока переносим внутрь павильона за прилавок и смотрим наружу.
	visible = false
	_lock_player(false)
	_enter_seller_view()
	game.open({
		"base_price": base_price,
		"speed": speed,
		"title": "Торг: %s" % String(_current_client().get("name", "покупатель")),
		"hint": "Останови ползунок в зелёной зоне — покупатель даст +25% к цене.",
		"station": context.get("station") as Node3D,
		"station_id": String(context.get("station_id", "")),
		"station_name": String(context.get("station_name", title)),
		"time_limit": HaggleScript.TIME_LIMIT,
	})


## Текущий покупатель (для карточек продажи и темпа торга).
func _current_client() -> Dictionary:
	return CLIENTS[_client_index % CLIENTS.size()]


## Игрок на время 3D-торга — продавец внутри «Лавки города»: за прилавком,
## лицом к окну продавца и покупателю на улице. Исходную позу запоминаем.
func _enter_seller_view() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var player := ItemAccess.get_player(tree) as Node3D
	var station := context.get("station") as Node3D
	if player == null or station == null or not is_instance_valid(station):
		return
	var head := player.get_node_or_null("Head") as Node3D
	_seller_return = {
		"player": player,
		"pos": player.global_position,
		"rot": player.rotation,
		"head": head,
		"pitch": head.rotation.x if head != null else 0.0,
	}
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO
	player.global_position = station.global_position + station.global_transform.basis * SELLER_LOCAL
	player.rotation = Vector3(0.0, deg_to_rad(HaggleScript.SELLER_YAW_DEG), 0.0)
	if head != null:
		head.rotation = Vector3(deg_to_rad(HaggleScript.SELLER_PITCH_DEG), 0.0, 0.0)


## Вернуть игрока туда, где он стоял до торга (позиция, разворот, наклон головы).
func _leave_seller_view() -> void:
	if _seller_return.is_empty():
		return
	var player := _seller_return.get("player") as Node3D
	if player != null and is_instance_valid(player):
		if player is CharacterBody3D:
			(player as CharacterBody3D).velocity = Vector3.ZERO
		player.global_position = _seller_return.get("pos", player.global_position)
		player.rotation = _seller_return.get("rot", player.rotation)
		var head := _seller_return.get("head") as Node3D
		if head != null and is_instance_valid(head):
			head.rotation.x = float(_seller_return.get("pitch", 0.0))
	_seller_return = {}


func _exit_tree() -> void:
	_leave_seller_view()


func _haggle_speed() -> float:
	return float(_current_client().get("speed", HaggleScript.DEFAULT_SPEED))


## База для торга: в «Лавке города» — уже с золотым знаком и бонусом горожан,
## в остальных режимах — прежняя цена прейскуранта.
func _haggle_base(base: int, item_id: String) -> int:
	return _sale_price(base, item_id) if mode == "city_sales" else base


func sell_bottle_haggled() -> void:
	start_haggle(BOTTLE, _haggle_base(bottle_price(), BOTTLE), _haggle_speed())


func sell_okroshka_haggled() -> void:
	start_haggle(OKROSHKA_BOTTLE, _haggle_base(okroshka_price(), OKROSHKA_BOTTLE), _haggle_speed())


func sell_berry_haggled() -> void:
	start_haggle(BERRY_BOTTLE, _haggle_base(berry_price(), BERRY_BOTTLE), _haggle_speed())


func sell_herbal_haggled() -> void:
	start_haggle(HERBAL_BOTTLE, _sale_price(herbal_price(), HERBAL_BOTTLE), _haggle_speed())


func sell_legend_haggled() -> void:
	start_haggle(LEGEND_BOTTLE, legend_price(), _haggle_speed())


func sell_smoked_haggled() -> void:
	start_haggle(SMOKED_BOTTLE, _haggle_base(smoked_price(), SMOKED_BOTTLE), _haggle_speed())


func sell_honey_haggled() -> void:
	start_haggle(HONEY_BOTTLE, _haggle_base(honey_price(), HONEY_BOTTLE), _haggle_speed())


func sell_ginger_haggled() -> void:
	start_haggle(GINGER_BOTTLE, _haggle_base(ginger_price(), GINGER_BOTTLE), _haggle_speed())


func _on_haggle_finished(result: Dictionary, item_id: String) -> void:
	var paid := int(result.get("price", 0))
	var zone := String(result.get("zone", "ok"))
	_drop_haggle()
	_client_index = (_client_index + 1) % CLIENTS.size()
	if not _consume(item_id, 1):
		_set_status("Товар закончился — сделка не состоялась")
		_rebuild()
		return
	var deal := _sale_with_aged(paid, item_id)
	paid = int(deal["price"])
	if paid > 0:
		WorldState.apply_intent({"action": "add_money", "amount": paid})
	_mark_shop_sale()
	var aged_note := _aged_suffix(bool(deal["aged"]))
	match zone:
		"good":
			EventBus.notification.emit("Выгодная сделка! +25%% к выручке: %s ₽%s" % [format_money(paid), aged_note])
			_set_status("Выгодная сделка! Покупатель заплатил %s ₽ (+25%%)%s" % [format_money(paid), aged_note])
		"walked":
			_set_status("Покупатель сбил цену: %s ₽ (−15%%)%s" % [format_money(paid), aged_note])
		_:
			_set_status("Обычная цена: %s ₽%s" % [format_money(paid), aged_note])
	_rebuild()


func _on_haggle_cancelled() -> void:
	_drop_haggle()
	_set_status("Торг отменён")
	_rebuild()


func _on_haggle_tree_exited() -> void:
	_haggle = null
	_leave_seller_view()
	# Торг исчез без finished/cancelled, пока лавка открыта — возвращаем окно и лок.
	if is_open():
		visible = true
		_lock_player(true)


func _drop_haggle() -> void:
	if _haggle != null:
		if is_instance_valid(_haggle):
			_haggle.queue_free()
		_haggle = null
	# Торг закончен: игрок возвращается на место перед лавкой, окно и лок — как были.
	_leave_seller_view()
	visible = true
	_lock_player(true)


## Продажа в лавку (город, своя лавка) — НЕ первая партия Степану:
## first_sale_done ставит только Степан за 6 бутылок классики, иначе он платил
## бы награду и звал за тетрадью после одной бутылки, сбытой на стороне.
func _mark_shop_sale() -> void:
	if bool(WorldState.quest_flags.get("first_shop_sale_done", false)):
		return
	WorldState.quest_flags["first_shop_sale_done"] = true


## Списание товара в счёт продажи/настоя: руки → ближайшая тачка → кузов
## ближайшего пикапа, всё через ItemAccess.consume_near. Не хватает — сделка
## не проходит, а предметы остаются там, где лежали (без дублей и потерь).
func _consume(item_id: String, qty: int) -> bool:
	if qty <= 0:
		return true
	return ItemAccess.consume_near(get_tree(), shop_point, item_id, qty) >= qty


# ---------------------------------------------------------------------------
# UI
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if theme == null:
		theme = KvassThemeScript.get_theme()

	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.06, 0.07, 0.5)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(860, 0)
	center.add_child(panel)
	_panel = panel

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", PANEL_MARGIN_X)
	margin.add_theme_constant_override("margin_top", PANEL_MARGIN_Y)
	margin.add_theme_constant_override("margin_right", PANEL_MARGIN_X)
	margin.add_theme_constant_override("margin_bottom", PANEL_MARGIN_Y)
	panel.add_child(margin)
	_margin = margin

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", BOX_SEPARATION)
	margin.add_child(box)
	_vbox = box

	_title_label = _make_label(title, TITLE_FONT_SIZE, Color(1.0, 0.92, 0.74))
	box.add_child(_title_label)

	_money_label = _make_label("", MONEY_FONT_SIZE, Color(0.92, 0.93, 0.86))
	box.add_child(_money_label)

	# Высокий диалог не влезает в 720p — содержимое живёт в скролле.
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, SCROLL_MIN_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	_scroll = scroll

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", BOX_SEPARATION)
	scroll.add_child(content)
	_content = content

	if mode != "city_supply":
		_add_section(content, "Продажа кваса")

		# Подсказка динамическая: зависит от того, куплена ли касса самообслуживания.
		_sell_hint_label = _make_label("", HINT_FONT_SIZE, Color(0.7, 0.73, 0.67), true)
		content.add_child(_sell_hint_label)

		_sell_flow = _make_flow()
		content.add_child(_sell_flow)

		# Своя лавка (Акт V): цена назначается игроком.
		if mode == "own_shop":
			_add_section(content, "Цена в своей лавке",
				"Вы назначаете цену — покупатели берут в один клик. Золотой знак качества даёт +20% сверху.")
			_own_price_flow = _make_flow()
			content.add_child(_own_price_flow)

	# Лавка города: долинные секции и экспортные заказы (видны по сюжету).
	if mode == "city_sales":
		_export_box = _make_section_box(content)
		_export_title = _add_section(
			_export_box,
			"Экспортные заказы (×3)",
			"Крупные партии для города: платят втрое против обычной цены. Открыты расчисткой лесопилки."
		)
		_export_flow = _make_flow()
		_export_box.add_child(_export_flow)

		_orders_box = _make_section_box(content)
		_orders_title = _add_section(
			_orders_box,
			"Заказы (+50%)",
			"Соседи просят квас и лесные дары к сроку: за срочность платят на 35–50% больше."
		)

		_contracts_flow = _make_flow()
		_orders_box.add_child(_contracts_flow)

		_forest_box = _make_section_box(content)
		_add_section(
			_forest_box,
			"Скупка лесных даров",
			"Ягоды, грибы и травы лавка берёт поштучно: поход в лес окупается."
		)

		_forest_flow = _make_flow()
		_forest_box.add_child(_forest_flow)

		_infusion_box = _make_section_box(content)
		_add_section(
			_infusion_box,
			"Настои из лесных даров",
			"Классическая бутылка + ягоды или травы — новый сорт без бочки."
		)

		_infusion_flow = _make_flow()
		_infusion_box.add_child(_infusion_flow)

		_equipment_box = _make_section_box(content)
		_add_section(_equipment_box, "Оборудование лавки", "Разовая покупка: меняет правила продажи кваса.")

		_equipment_flow = _make_flow()
		_equipment_box.add_child(_equipment_flow)

	if mode == "city_supply":
		# Рецепты кваса (разовые покупки-флаги): открывают сорта и «Легенду долины».
		_add_section(content, "Рецепты кваса",
			"Разовые покупки: открывают сорта и настои раньше срока. «Легенда долины» — только по рецепту после летней ярмарки.")
		_recipes_flow = _make_flow()
		content.add_child(_recipes_flow)
		_add_section(content, "Товары", "Расходники и материалы — с доставкой к прилавку.")
		_supply_grid = GridContainer.new()
		_supply_grid.columns = 2
		_supply_grid.add_theme_constant_override("h_separation", CARD_SEPARATION)
		_supply_grid.add_theme_constant_override("v_separation", CARD_SEPARATION)
		content.add_child(_supply_grid)

		# Улучшения (Пахарь, тиры станков, конвейер): видны после лесопилки.
		_upgrades_box = _make_section_box(content)
		_add_section(
			_upgrades_box,
			"Улучшения станков и Пахаря",
			"Открываются расчисткой лесопилки: доски — с пилорамы, деньги — с продаж."
		)
		_upgrades_flow = _make_flow()
		_upgrades_box.add_child(_upgrades_flow)

	_status_label = _make_label("", STATUS_FONT_SIZE, Color(0.82, 0.88, 0.74), true)
	box.add_child(_status_label)

	var close_button := _make_button("Закрыть (Esc)", Vector2(0, 34))
	close_button.pressed.connect(cancel)
	box.add_child(close_button)

	_build_confirm_layer()


## Слой подтверждения поверх окна лавки: вопрос, «Да» и «Отмена».
func _build_confirm_layer() -> void:
	var layer := Control.new()
	layer.name = "ConfirmLayer"
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.visible = false
	add_child(layer)
	_confirm_layer = layer

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.04, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(440, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)

	_confirm_label = _make_label("", 16, Color(0.96, 0.93, 0.85), true)
	_confirm_label.custom_minimum_size = Vector2(400, 0)
	box.add_child(_confirm_label)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)

	var no_button := _make_button("Отмена", Vector2(110, 32))
	no_button.pressed.connect(_cancel_confirm)
	row.add_child(no_button)

	var yes_button := _make_button("Да", Vector2(110, 32))
	yes_button.pressed.connect(_on_confirm_yes)
	row.add_child(yes_button)


## HFlowContainer с базовыми отступами (масштабируются в `_apply_ui_scale`).
func _make_flow() -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", CARD_SEPARATION)
	flow.add_theme_constant_override("v_separation", CARD_SEPARATION)
	return flow


## Контейнер секции целиком (заголовок + подсказка + карточки): секцию можно
## скрыть до сюжетной точки, не разбирая её содержимое.
func _make_section_box(parent: Node) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", BOX_SEPARATION)
	parent.add_child(box)
	return box


## Заголовок секции; возвращает Label заголовка, чтобы менять подпись на лету.
func _add_section(parent: Node, text: String, hint: String = "") -> Label:
	var label := _make_label(text, SECTION_FONT_SIZE, Color(1.0, 0.9, 0.68))
	parent.add_child(label)
	if hint.is_empty():
		return label
	var note := _make_label(hint, HINT_FONT_SIZE, Color(0.7, 0.73, 0.67), true)
	parent.add_child(note)
	return label


## Заказы долины («Лавка города») открываются после первой продажи Степану.
func _orders_open() -> bool:
	return bool(WorldState.quest_flags.get("first_sale_done", false))


## Скупка лесных даров — после знакомства с Ниной (урок сбора у неё же).
func _forest_open() -> bool:
	return bool(WorldState.quest_flags.get(Story.FLAG_NINA_MET, false))


## Настои и оборудование лавки — после закрытия Акта II.
func _act2_open() -> bool:
	return bool(WorldState.quest_flags.get(Story.FLAG_ACT2_DONE, false))


## Сорт кваса известен игроку: классика — с самого начала, окрошечный — после
## Акта II, остальные — после Акта III (и первой полученной бутылки такого
## вида). Флаг `seen_*` запоминается в сейве, иначе после продажи последней
## бутылки карточка сорта пропала бы из списка.
func _kind_known(item_id: String) -> bool:
	if item_id == BOTTLE:
		return true
	if item_id == OKROSHKA_BOTTLE:
		if not StoryQuestsScript.okroshka_known():
			return false
	elif item_id == BERRY_BOTTLE:
		if not StoryQuestsScript.berry_known():
			return false
	elif item_id == HERBAL_BOTTLE:
		if not StoryQuestsScript.herbal_known():
			return false
	elif item_id == LEGEND_BOTTLE:
		if not StoryQuestsScript.legend_available():
			return false
	elif NEW_SORT_BOTTLES.has(item_id):
		if not HutorScript.is_open():
			return false
	else:
		return false
	var flag := "seen_" + item_id
	if bool(WorldState.quest_flags.get(flag, false)):
		return true
	if _have(item_id) > 0:
		WorldState.quest_flags[flag] = true
		return true
	return false


func _rebuild() -> void:
	if _content == null:
		return
	# Прокрутка переживает пересборку: покупка в середине списка не кидает вверх.
	var scroll_pos := _scroll.scroll_vertical if _scroll != null else 0
	_clear_children(_sell_flow)
	_clear_children(_contracts_flow)
	_clear_children(_forest_flow)
	_clear_children(_supply_grid)
	_clear_children(_infusion_flow)
	_clear_children(_equipment_flow)
	_clear_children(_upgrades_flow)
	_clear_children(_export_flow)
	_clear_children(_recipes_flow)
	_clear_children(_own_price_flow)

	# Сюжетные секции: видны только после своей точки открытия (см. шапку).
	if _orders_box != null:
		_orders_box.visible = _orders_open()
	if _forest_box != null:
		_forest_box.visible = _forest_open()
	if _infusion_box != null:
		_infusion_box.visible = _act2_open()
	if _equipment_box != null:
		_equipment_box.visible = _act2_open()
	if _upgrades_box != null:
		_upgrades_box.visible = _upgrades_open()
	if _export_box != null:
		_export_box.visible = _export_open()

	# Источники рядом — только подсказка: без игрока в группе вернётся "Нет доступа".
	var near_sources := ItemAccess.describe_sources_near(ItemAccess.get_player(get_tree()) as Node3D)
	_money_label.text = (
		"В кармане: %s ₽   ·   Долг: %s ₽" % [
			format_money(WorldState.money), format_money(WorldState.debt)]
		+ "   ·   " + near_sources
	)

	var truck_near := _shop_truck() != null
	if _sell_hint_label != null:
		if has_self_checkout():
			_sell_hint_label.text = "Касса самообслуживания работает: продажа в один клик, торг — по желанию (+25%)."
		else:
			_sell_hint_label.text = (
				"Пока нет кассы самообслуживания, квас принимают только через торг:"
				+ " зелёная зона +25%, красная — минус 15%."
			)
		if truck_near:
			_sell_hint_label.text += (
				"\nПикап стоит у прилавка: груз из кузова учтён в наличии наравне с руками."
			)

	# Сорта кваса: классика всегда, остальные — по сюжету и с первой полученной бутылки.
	if _sell_flow != null:
		if _kind_known(BOTTLE):
			_add_sell_card(
				"bottle",
				"Бутылка кваса — классика",
				"Ржаной сорт. Этикетка — косметика, на цену не влияет.",
				_card_price(bottle_price(), BOTTLE),
				_have(BOTTLE),
				sell_bottle_pressed,
				sell_bottle_haggled
			)
		if _kind_known(OKROSHKA_BOTTLE):
			_add_sell_card(
				"bottle_okroshka",
				"Бутылка кваса — окрошечный",
				"Летний сорт, лавка берёт дороже.",
				_card_price(okroshka_price(), OKROSHKA_BOTTLE),
				_have(OKROSHKA_BOTTLE),
				sell_okroshka_pressed,
				sell_okroshka_haggled
			)
		if _kind_known(BERRY_BOTTLE):
			_add_sell_card(
				"bottle_berry",
				"Бутылка кваса — ягодный",
				"Настой на лесных ягодах: рубиновый, с кислинкой.",
				_card_price(berry_price(), BERRY_BOTTLE),
				_have(BERRY_BOTTLE),
				sell_berry_pressed,
				sell_berry_haggled
			)
		if _kind_known(HERBAL_BOTTLE):
			_add_sell_card(
				"bottle_herbal",
				"Бутылка кваса — травяной",
				"Настой на диких травах: лёгкий, луговой.",
				_card_price(herbal_price(), HERBAL_BOTTLE),
				_have(HERBAL_BOTTLE),
				sell_herbal_pressed,
				sell_herbal_haggled
			)
		if _kind_known(LEGEND_BOTTLE):
			_add_sell_card(
				"bottle_legend",
				"Бутылка кваса — «Легенда долины»",
				"Идеальное качество: ровная обжарка, выдержка и редкие травы. 420 ₽.",
				legend_price(),
				_have(LEGEND_BOTTLE),
				sell_legend_pressed,
				sell_legend_haggled
			)
		if _kind_known(SMOKED_BOTTLE):
			_add_sell_card(
				"bottle_smoked",
				"Бутылка кваса — копчёный",
				"Копчёный солод: дымок и ржаная корка.",
				_card_price(smoked_price(), SMOKED_BOTTLE),
				_have(SMOKED_BOTTLE),
				sell_smoked_pressed,
				sell_smoked_haggled
			)
		if _kind_known(HONEY_BOTTLE):
			_add_sell_card(
				"bottle_honey",
				"Бутылка кваса — медовый",
				"Липовый мёд с пасеки: мягкий, золотистый.",
				_card_price(honey_price(), HONEY_BOTTLE),
				_have(HONEY_BOTTLE),
				sell_honey_pressed,
				sell_honey_haggled
			)
		if _kind_known(GINGER_BOTTLE):
			_add_sell_card(
				"bottle_ginger",
				"Бутылка кваса — имбирный",
				"Жгучий имбирный корень: согревает в стужу.",
				_card_price(ginger_price(), GINGER_BOTTLE),
				_have(GINGER_BOTTLE),
				sell_ginger_pressed,
				sell_ginger_haggled
			)
		if mode == "city_sales" or mode == "own_shop":
			_render_wholesale_cards()
		if _kind_known(VINEGAR):
			_add_sell_card(
				"vinegar",
				"Уксусный квас",
				"Перекис — не беда: лавка берёт и такой.",
				VINEGAR_PRICE,
				_have(VINEGAR),
				sell_vinegar,
				Callable()
			)

	if _orders_box != null and _orders_open():
		_render_contracts()
	if _export_box != null and _export_open():
		_render_export_orders()

	if _forest_flow != null:
		for good in ShopCatalogScript.SELL_GOODS:
			_add_forest_card(good)

	if _supply_grid != null:
		for good in ShopCatalogScript.SUPPLY_GOODS:
			_add_supply_card(good)

	if _upgrades_box != null and _upgrades_open():
		_render_upgrades()

	if _recipes_flow != null:
		_render_recipes()
	if _own_price_flow != null:
		_render_own_price()

	if _infusion_flow != null:
		for kind in INFUSIONS:
			_add_infusion_card(String(kind))

	_add_self_checkout_card()
	# Карточки только что пересобраны: применяем к новым узлам текущий масштаб.
	_apply_ui_scale(ui_scale)
	if _scroll != null and scroll_pos > 0:
		_scroll.scroll_vertical = scroll_pos
		# Раскладка новых карточек досчитывается к концу кадра — повторяем.
		_scroll.set_deferred("scroll_vertical", scroll_pos)


func _add_sell_card(
	icon_kind: String,
	title: String,
	subtitle: String,
	price: int,
	have: int,
	sell_action: Callable,
	haggle_action: Callable
) -> void:
	var card := _make_card(SELL_ACCENT if have > 0 else DISABLED_ACCENT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)

	row.add_child(_make_icon(icon_kind))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)

	info.add_child(_make_label(title, 16, Color(0.96, 0.93, 0.85)))
	info.add_child(_make_label(subtitle, HINT_FONT_SIZE, Color(0.72, 0.76, 0.7), true))
	info.add_child(_make_label("%s ₽ · у вас: %d" % [format_money(price), have], STATUS_FONT_SIZE, Color(0.88, 0.92, 0.66)))
	if haggle_action.is_valid() and not has_self_checkout():
		var client := _current_client()
		info.add_child(_make_label(
			"Покупатель: %s — %s" % [String(client.get("name", "")), String(client.get("note", ""))],
			HINT_FONT_SIZE,
			Color(0.86, 0.8, 0.52),
			true
		))

	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 4)
	buttons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(buttons)

	var sell := _make_button("Продать", Vector2(126, 28))
	sell.disabled = have <= 0
	# Без кассы самообслуживания мгновенной продажи нет: та же кнопка ведёт в торг.
	if has_self_checkout() or not haggle_action.is_valid():
		sell.pressed.connect(sell_action)
	else:
		sell.pressed.connect(haggle_action)
	buttons.add_child(sell)

	if haggle_action.is_valid() and has_self_checkout():
		var haggle := _make_button("Поторговаться!", Vector2(126, 28))
		haggle.disabled = have <= 0
		haggle.pressed.connect(haggle_action)
		buttons.add_child(haggle)

	_sell_flow.add_child(card)


## Опт (лавка города и своя лавка): карточки только для имеющихся ящиков и кег.
func _render_wholesale_cards() -> void:
	for sort in HutorScript.SORT_ORDER:
		for item_id in [HutorScript.crate_item(sort), HutorScript.keg_item(sort)]:
			var have := _have(item_id)
			if have <= 0:
				continue
			var is_crate := HutorScript.is_crate(item_id)
			var aged_hint := " · есть выдержанные (+27%)" if HutorScript.aged_count(item_id) > 0 else ""
			_add_sell_card(
				"boards" if is_crate else "metal",
				_item_name(item_id),
				"12 бутылок · опт +10%" + aged_hint,
				_card_price(_item_base_price(item_id), item_id),
				have,
				sell_wholesale.bind(item_id),
				Callable()
			)


## Секция «Заказы долины» в «Лавке города»: добрать заказы на сегодня и нарисовать карточки.
func _render_contracts() -> void:
	if _contracts_flow == null:
		return
	ValleyContractsScript.ensure_daily(WorldState.day)
	var contracts: Array = ValleyContractsScript.active()
	if _orders_title != null:
		_orders_title.text = "Заказы (+50%%) · доступно: %d" % contracts.size()
	if contracts.is_empty():
		_contracts_flow.add_child(_make_label(
			"На сегодня заказов нет — соседи принесут новые завтра.",
			STATUS_FONT_SIZE,
			Color(0.7, 0.73, 0.67),
			true
		))
		return
	for contract in contracts:
		_add_contract_card(contract)


## Карточка заказа: кто просит, что нужно, сколько платит и до какого дня.
func _add_contract_card(contract: Dictionary) -> void:
	var item_id := String(contract.get("item_id", ""))
	var qty := int(contract.get("qty", 1))
	var have := _have(item_id)
	var reward := int(contract.get("reward", 0))
	var bonus := int(contract.get("bonus_pct", 0))
	var deadline := int(contract.get("deadline_day", WorldState.day))
	var ready := have >= qty

	var card := _make_card(SELL_ACCENT if ready else MARKET_ACCENT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)

	row.add_child(_make_icon(String(contract.get("icon", "jar"))))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)

	info.add_child(_make_label(
		"%s — %s" % [String(contract.get("title", "Заказ")), String(contract.get("customer", "сосед"))],
		14,
		Color(0.96, 0.93, 0.85)
	))
	info.add_child(_make_label(String(contract.get("note", "")), HINT_FONT_SIZE, Color(0.72, 0.76, 0.7), true))
	info.add_child(_make_label(
		"Нужно: %s ×%d · у вас: %d" % [_item_name(item_id), qty, have],
		STATUS_FONT_SIZE,
		Color(0.88, 0.92, 0.66)
	))
	info.add_child(_make_label(
		"Награда: %s ₽ (+%d%%) · срок: день %d" % [format_money(reward), bonus, deadline],
		HINT_FONT_SIZE,
		Color(0.86, 0.8, 0.52)
	))

	var deliver := _make_button("Сдать заказ", Vector2(120, 30))
	deliver.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	deliver.disabled = not ready
	deliver.pressed.connect(deliver_contract.bind(String(contract.get("id", ""))))
	row.add_child(deliver)

	_contracts_flow.add_child(card)


# ---------------------------------------------------------------------------
# Экспортные заказы (лавка города, после расчистки лесопилки)
# ---------------------------------------------------------------------------

## Секция экспортных заказов открывается расчисткой лесопилки.
func _export_open() -> bool:
	return bool(WorldState.quest_flags.get(Story.FLAG_SAWMILL_CLEARED, false))


## Секция «Экспортные заказы»: добрать заказы на сегодня и нарисовать карточки.
func _render_export_orders() -> void:
	if _export_flow == null:
		return
	var orders: Array = ExportOrdersScript.ensure_daily(WorldState.day)
	if _export_title != null:
		_export_title.text = "Экспортные заказы (×3) · доступно: %d" % orders.size()
	if orders.is_empty():
		_export_flow.add_child(_make_label(
			"На сегодня экспортных заказов нет — город пришлёт новые завтра.",
			STATUS_FONT_SIZE,
			Color(0.7, 0.73, 0.67),
			true
		))
		return
	for order in orders:
		_add_export_card(order)


## Карточка экспортного заказа: город, что нужно, награда ×3 и срок.
func _add_export_card(order: Dictionary) -> void:
	var item_id := String(order.get("item_id", ""))
	var qty := int(order.get("qty", 1))
	var have := _have(item_id)
	var reward := int(order.get("reward", 0))
	var deadline := int(order.get("deadline_day", WorldState.day))
	var ready := have >= qty

	var card := _make_card(SELL_ACCENT if ready else MARKET_ACCENT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	row.add_child(_make_icon(String(order.get("icon", "jar"))))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)
	info.add_child(_make_label(
		"%s — %s" % [String(order.get("title", "Экспорт")), String(order.get("customer", "город"))],
		14, Color(0.96, 0.93, 0.85)))
	info.add_child(_make_label(String(order.get("note", "")), HINT_FONT_SIZE, Color(0.72, 0.76, 0.7), true))
	info.add_child(_make_label(
		"Нужно: %s ×%d · у вас: %d" % [_item_name(item_id), qty, have],
		STATUS_FONT_SIZE, Color(0.88, 0.92, 0.66)))
	info.add_child(_make_label(
		"Награда ×3: %s ₽ · срок: день %d (осталось %d дн.)" % [
			format_money(reward), deadline, ExportOrdersScript.days_left(order)],
		HINT_FONT_SIZE, Color(0.86, 0.8, 0.52)))

	var deliver := _make_button("Сдать", Vector2(110, 30))
	deliver.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	deliver.disabled = not ready
	deliver.pressed.connect(deliver_export_order.bind(String(order.get("id", ""))))
	row.add_child(deliver)
	_export_flow.add_child(card)


## Публичная: сдать экспортный заказ (деньги ×3 и списание — в ExportOrders).
func deliver_export_order(order_id: String) -> bool:
	if _haggle != null:
		return false
	var result: Dictionary = ExportOrdersScript.deliver(order_id, get_tree(), shop_point)
	if not bool(result.get("ok", false)):
		match String(result.get("error", "")):
			"not_enough":
				_set_status("Не хватает товара для экспортного заказа")
			"not_active":
				_set_status("Экспортный заказ уже закрыт или просрочен")
			_:
				_set_status("Такого экспортного заказа уже нет")
		_rebuild()
		return false
	_set_status("Экспорт сдан: +%s ₽ (×3)" % format_money(int(result.get("reward", 0))))
	_rebuild()
	return true


## Карточка скупки лесного дара: две кнопки — поштучно и «всё, что есть».
func _add_forest_card(good: Dictionary) -> void:
	var item_id := String(good["item_id"])
	var price := int(good["price"])
	var have := _have(item_id)
	var card := _make_card(MARKET_ACCENT if have > 0 else DISABLED_ACCENT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)

	row.add_child(_make_icon(String(good.get("icon", ""))))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)

	info.add_child(_make_label(_item_name(item_id), 16, Color(0.96, 0.93, 0.85)))
	info.add_child(_make_label("Скупка: %s ₽ за шт." % format_money(price), HINT_FONT_SIZE, Color(0.72, 0.76, 0.7), true))
	info.add_child(_make_label("у вас: %d" % have, STATUS_FONT_SIZE, Color(0.88, 0.92, 0.66)))

	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 4)
	buttons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(buttons)

	var sell_one := _make_button("Продать 1", Vector2(126, 28))
	sell_one.disabled = have <= 0
	sell_one.pressed.connect(sell_forest.bind(item_id, 1))
	buttons.add_child(sell_one)

	var sell_all := _make_button("Продать все (%d)" % have, Vector2(126, 28))
	sell_all.disabled = have <= 0
	sell_all.pressed.connect(_confirm_sell_all.bind(item_id, price, have))
	buttons.add_child(sell_all)

	_forest_flow.add_child(card)


## Карточка настоя: «Настоять» активна, когда есть классика и лесной дар.
func _add_infusion_card(kind: String) -> void:
	var data: Dictionary = INFUSIONS[kind]
	var ingredient := String(data["ingredient"])
	var ready := can_infuse(kind)
	var card := _make_card(SELL_ACCENT if ready else DISABLED_ACCENT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)

	row.add_child(_make_icon(String(data["icon"])))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)

	info.add_child(_make_label(String(data["name"]), 16, Color(0.96, 0.93, 0.85)))
	info.add_child(_make_label(
		"Нужно: %s ×1 + %s ×1" % [_item_name(BOTTLE), _item_name(ingredient)],
		HINT_FONT_SIZE,
		Color(0.72, 0.76, 0.7),
		true
	))
	info.add_child(_make_label(
		"у вас: квас %d · %s %d" % [
			_have(BOTTLE),
			_item_name(ingredient),
			_have(ingredient),
		],
		STATUS_FONT_SIZE,
		Color(0.88, 0.92, 0.66)
	))

	var brew := _make_button("Настоять", Vector2(96, 30))
	brew.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brew.disabled = not ready
	brew.pressed.connect(infuse.bind(kind))
	row.add_child(brew)

	_infusion_flow.add_child(card)


## Карточка кассы самообслуживания: куплена -> «Куплено» и кнопка неактивна.
func _add_self_checkout_card() -> void:
	if _equipment_flow == null:
		return
	var data := ShopCatalogScript.SELF_CHECKOUT
	var price := int(data["price"])
	var owned := has_self_checkout()
	var affordable := WorldState.money >= price

	var accent := DISABLED_ACCENT
	if owned:
		accent = SELL_ACCENT
	elif affordable:
		accent = MARKET_ACCENT

	var card := _make_card(accent)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)

	row.add_child(_make_icon(String(data.get("icon", ""))))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)

	info.add_child(_make_label(String(data["name"]), 16, Color(0.96, 0.93, 0.85)))
	info.add_child(_make_label(String(data.get("description", "")), HINT_FONT_SIZE, Color(0.72, 0.76, 0.7), true))
	if owned:
		info.add_child(_make_label("Куплено · продажа без торга", STATUS_FONT_SIZE, Color(0.66, 0.9, 0.62)))
	else:
		info.add_child(_make_label("%s ₽ · пока не куплено" % format_money(price), STATUS_FONT_SIZE, Color(0.88, 0.92, 0.66)))

	var buy := _make_button("Куплено" if owned else "Купить", Vector2(96, 30))
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.disabled = owned or not affordable
	buy.pressed.connect(buy_self_checkout)
	row.add_child(buy)

	if owned:
		# После покупки позиция остаётся на месте, но выводится только как «Куплено».
		card.tooltip_text = "Касса самообслуживания уже установлена"
	_equipment_flow.add_child(card)


## Карточка магазина товаров: покупка идёт тем же ItemAccess, что и продажа.
func _add_supply_card(good: Dictionary) -> void:
	var item_id := String(good["item_id"])
	var price := int(good["price"])
	var have := _have(item_id)
	var affordable := WorldState.money >= price

	var card := _make_card(MARKET_ACCENT if affordable else DISABLED_ACCENT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)

	row.add_child(_make_icon(String(good.get("icon", ""))))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)

	info.add_child(_make_label(_item_name(item_id), 16, Color(0.96, 0.93, 0.85)))
	info.add_child(_make_label(_used_by_text(item_id), HINT_FONT_SIZE, Color(0.72, 0.76, 0.7), true))
	info.add_child(_make_label("%s ₽ · у вас: %d" % [format_money(price), have], STATUS_FONT_SIZE, Color(0.88, 0.92, 0.66)))

	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 4)
	buttons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(buttons)

	var buy := _make_button("Купить", Vector2(96, 30))
	buy.disabled = not affordable
	buy.pressed.connect(buy_item.bind(item_id, price))
	buttons.add_child(buy)

	# Покупка пачкой: пять штук подряд, пока хватает денег.
	var buy_five := _make_button("×5", Vector2(96, 26))
	buy_five.tooltip_text = "Купить 5 шт. (%s ₽)" % format_money(price * 5)
	buy_five.disabled = WorldState.money < price * 5
	buy_five.pressed.connect(_buy_item_qty.bind(item_id, price, 5))
	buttons.add_child(buy_five)

	_supply_grid.add_child(card)


## Купить count штук подряд (каждая покупка идёт обычным путём buy_item).
func _buy_item_qty(item_id: String, price: int, count: int) -> void:
	var bought := 0
	for _i in count:
		if WorldState.money < price:
			break
		buy_item(item_id, price)
		bought += 1
	if bought > 1:
		_set_status("Куплено: %s ×%d" % [_item_name(item_id), bought])


## Для какой автоматизации пригодится материал: только уже известные игроку станки.
func _used_by_text(item_id: String) -> String:
	var names: Array[String] = []
	var used_anywhere := false
	var known: Array = WorldState.blueprints_known
	var built: Array = WorldState.machines_built
	if Registry != null:
		for blueprint in Registry.get_all_blueprints():
			var required: Dictionary = blueprint.required_resources
			if not required.has(item_id):
				continue
			used_anywhere = true
			var machine_id := String(blueprint.machine_id)
			if not (known.has(machine_id) or built.has(machine_id)):
				continue
			var machine: MachineData = Registry.get_machine(machine_id)
			var name := String(machine.display_name) if machine != null else String(blueprint.display_name)
			if not names.has(name):
				names.append(name)
	if names.is_empty():
		return "Материал для станков" if used_anywhere else "Расходник"
	return "Нужно на: " + ", ".join(names)


# ---------------------------------------------------------------------------
# Улучшения магазина города (Пахарь, тиры станков, конвейер)
# ---------------------------------------------------------------------------

## Секция улучшений открывается расчисткой лесопилки (sawmill_cleared).
func _upgrades_open() -> bool:
	return bool(WorldState.quest_flags.get(Story.FLAG_SAWMILL_CLEARED, false))


## Текущий тир Пахаря (0 — не куплен, 1..3) из WorldState.stations.
func _harvester_tier() -> int:
	var station_id := String(ShopCatalogScript.HARVESTER["station_id"])
	return clampi(int(WorldState.get_station(station_id).get("tier", 0)), 0, 3)


## Карточки улучшений магазина города: Пахарь, тиры станков 2–3 и конвейер.
func _render_upgrades() -> void:
	if _upgrades_flow == null:
		return
	_render_harvester_upgrade()
	for entry in ShopCatalogScript.STATION_UPGRADES:
		_render_station_upgrade(entry)
	_render_conveyor_upgrade()


func _render_harvester_upgrade() -> void:
	var data: Dictionary = ShopCatalogScript.HARVESTER
	var current := _harvester_tier()
	var entry: Dictionary = ShopCatalogScript.harvester_tier(current + 1)
	var icon := String(data.get("icon", "seeds"))
	if entry.is_empty():
		_add_upgrade_card(icon, "Пахарь · тир %d из 3 — всё готово" % current,
			"Сеет, поливает и собирает рожь сам.", "Куплено", false, "", Callable())
		return
	var price := int(entry["price"])
	var boards := int(entry["boards"])
	var fine := int(entry["fine_boards"])
	var have_boards := _have("boards")
	var have_fine := _have("fine_boards")
	var cost_parts: Array[String] = ["%s ₽" % format_money(price)]
	if boards > 0:
		cost_parts.append("доски %d/%d" % [have_boards, boards])
	if fine > 0:
		cost_parts.append("улучшенные доски %d/%d" % [have_fine, fine])
	var affordable := WorldState.money >= price and have_boards >= boards and have_fine >= fine
	_add_upgrade_card(icon, String(entry["title"]), String(entry["description"]),
		"Тир %d из 3 · %s" % [current + 1, " · ".join(cost_parts)],
		true, "Купить", _confirmed(buy_harvester_tier, price, String(entry["title"])), affordable)


## Покупка следующего тира Пахаря: деньги + доски/улучшенные доски у прилавка.
## Публичная — её же зовут тесты.
func buy_harvester_tier() -> bool:
	if not _upgrades_open():
		_set_status("Улучшения открываются расчисткой лесопилки")
		_rebuild()
		return false
	var station_id := String(ShopCatalogScript.HARVESTER["station_id"])
	var current := _harvester_tier()
	var entry: Dictionary = ShopCatalogScript.harvester_tier(current + 1)
	if entry.is_empty():
		return false
	if not _pay_upgrade(int(entry["price"]), int(entry["boards"]), int(entry["fine_boards"])):
		_rebuild()
		return false
	WorldState.apply_intent({
		"action": "set_station", "station_id": station_id,
		"data": {"tier": current + 1},
	})
	_set_status("Пахарь: тир %d куплен" % (current + 1))
	_rebuild()
	return true


# --- Тиры станков 2–3 --------------------------------------------------------

func _station_tier(station_id: String) -> int:
	return clampi(int(WorldState.get_station(station_id).get("tier", 0)), 0, 3)


## Карточка следующего тира станка. Пока не собран тир 1 (крафтовый станок),
## вместо кнопки — подсказка, что сначала собрать.
func _render_station_upgrade(entry: Dictionary) -> void:
	var station_id := String(entry["station_id"])
	var current := _station_tier(station_id)
	var next: Dictionary = ShopCatalogScript.next_station_tier(entry, current)
	var icon := String(entry.get("icon", "jar"))
	var station_name := String(entry.get("name", "Станок"))
	var max_tier := _max_station_tier(entry)
	if next.is_empty():
		_add_upgrade_card(icon, "%s · тир %d — всё готово" % [station_name, max_tier],
			"Станок улучшен до максимума.", "Куплено", false, "", Callable())
		return
	var machine := String(entry.get("machine", ""))
	if current < 2 and not machine.is_empty() \
			and not (WorldState.machines_built as Array).has(machine):
		_add_upgrade_card(icon, String(next["title"]), String(next["description"]),
			"Сначала соберите станок тира 1 на верстаке", false, "", Callable())
		return
	var price := int(next["price"])
	var boards := int(next["boards"])
	var fine := int(next["fine_boards"])
	var have_boards := _have("boards")
	var have_fine := _have("fine_boards")
	var cost_parts: Array[String] = ["%s ₽" % format_money(price)]
	if boards > 0:
		cost_parts.append("доски %d/%d" % [have_boards, boards])
	if fine > 0:
		cost_parts.append("улучшенные доски %d/%d" % [have_fine, fine])
	var affordable := WorldState.money >= price and have_boards >= boards and have_fine >= fine
	_add_upgrade_card(icon, String(next["title"]), String(next["description"]),
		"Тир %d из %d · %s" % [int(next["tier"]), max_tier, " · ".join(cost_parts)],
		true, "Купить",
		_confirmed(buy_station_upgrade.bind(station_id), price, String(next["title"])), affordable)


## Последний (максимальный) тир станка в каталоге: 3 у большинства, 2 у парника.
func _max_station_tier(entry: Dictionary) -> int:
	var tiers: Array = entry.get("tiers", [])
	if tiers.is_empty():
		return 0
	return int((tiers[tiers.size() - 1] as Dictionary).get("tier", 0))


## Покупка следующего тира станка (2–3): тир 1 — крафтовый станок с верстака.
## Публичная — её же зовут тесты.
func buy_station_upgrade(station_id: String) -> bool:
	if not _upgrades_open():
		_set_status("Улучшения открываются расчисткой лесопилки")
		_rebuild()
		return false
	var entry: Dictionary = ShopCatalogScript.station_upgrade(station_id)
	if entry.is_empty():
		return false
	var current := _station_tier(station_id)
	var next: Dictionary = ShopCatalogScript.next_station_tier(entry, current)
	if next.is_empty():
		return false
	var machine := String(entry.get("machine", ""))
	if current < 2 and not machine.is_empty() \
			and not (WorldState.machines_built as Array).has(machine):
		_set_status("Сначала соберите станок тира 1 на верстаке")
		_rebuild()
		return false
	if not _pay_upgrade(int(next["price"]), int(next["boards"]), int(next["fine_boards"])):
		_rebuild()
		return false
	WorldState.apply_intent({
		"action": "set_station", "station_id": station_id,
		"data": {"tier": int(next["tier"])},
	})
	_set_status("%s: тир %d куплен" % [String(entry.get("name", "Станок")), int(next["tier"])])
	_rebuild()
	return true


# --- Конвейер ----------------------------------------------------------------

func _conveyor_level() -> int:
	var raw: Variant = WorldState.quest_flags.get(String(ShopCatalogScript.CONVEYOR["flag_level"]), 0)
	return clampi(int(raw), 0, 3)


func _render_conveyor_upgrade() -> void:
	var data: Dictionary = ShopCatalogScript.CONVEYOR
	var current := _conveyor_level()
	var next: Dictionary = ShopCatalogScript.conveyor_level(current + 1)
	var icon := String(data.get("icon", "metal"))
	if next.is_empty():
		_add_upgrade_card(icon, "Конвейер · ур. 3 — всё готово",
			"Лента быстрее не бывает.", "Куплено", false, "", Callable())
		return
	var price := int(next["price"])
	var boards := int(next["boards"])
	var fine := int(next["fine_boards"])
	var have_boards := _have("boards")
	var have_fine := _have("fine_boards")
	var cost_parts: Array[String] = ["%s ₽" % format_money(price)]
	if boards > 0:
		cost_parts.append("доски %d/%d" % [have_boards, boards])
	if fine > 0:
		cost_parts.append("улучшенные доски %d/%d" % [have_fine, fine])
	var affordable := WorldState.money >= price and have_boards >= boards and have_fine >= fine
	_add_upgrade_card(icon, String(next["title"]), String(next["description"]),
		"Уровень %d из 3 · %s" % [int(next["level"]), " · ".join(cost_parts)],
		true, "Купить", _confirmed(buy_conveyor_level, price, String(next["title"])), affordable)


## Покупка следующего уровня конвейера (1 — лента за 10 000 ₽, 2–3 — быстрее).
func buy_conveyor_level() -> bool:
	if not _upgrades_open():
		_set_status("Улучшения открываются расчисткой лесопилки")
		_rebuild()
		return false
	var current := _conveyor_level()
	var next: Dictionary = ShopCatalogScript.conveyor_level(current + 1)
	if next.is_empty():
		return false
	if not _pay_upgrade(int(next["price"]), int(next["boards"]), int(next["fine_boards"])):
		_rebuild()
		return false
	WorldState.quest_flags[String(ShopCatalogScript.CONVEYOR["flag_level"])] = int(next["level"])
	EventBus.state_changed.emit("conveyor_level")
	_set_status("Конвейер: уровень %d куплен" % int(next["level"]))
	_rebuild()
	return true


## Общая оплата улучшения: деньги + доски/улучшенные доски у прилавка.
## true — списано; иначе статус уже объясняет, чего не хватает.
func _pay_upgrade(price: int, boards: int, fine: int) -> bool:
	if WorldState.money < price:
		_set_status("Не хватает денег: нужно %s ₽" % format_money(price))
		return false
	var tree := get_tree()
	if boards > 0 and ItemAccess.count_near(tree, shop_point, "boards") < boards:
		_set_status("Нужны доски с пилорамы: %d шт. у прилавка" % boards)
		return false
	if fine > 0 and ItemAccess.count_near(tree, shop_point, "fine_boards") < fine:
		_set_status("Нужны улучшенные доски: %d шт. у прилавка" % fine)
		return false
	if boards > 0 and ItemAccess.consume_near(tree, shop_point, "boards", boards) < boards:
		_set_status("Доски не списались — покупка отменена")
		return false
	if fine > 0 and ItemAccess.consume_near(tree, shop_point, "fine_boards", fine) < fine:
		_set_status("Улучшенные доски не списались — покупка отменена")
		return false
	if price > 0:
		WorldState.apply_intent({"action": "add_money", "amount": -price})
	return true


## Карточка улучшения: иконка, название, описание, цена и кнопка покупки.
## action.invalid() — карточка-итог без кнопки; affordable=false — кнопка серая.
func _add_upgrade_card(icon_kind: String, title: String, description: String,
		cost_text: String, has_button: bool, button_text: String,
		action: Callable, affordable: bool = false) -> void:
	var accent := MARKET_ACCENT if (affordable or not action.is_valid()) else DISABLED_ACCENT
	if not has_button:
		accent = SELL_ACCENT
	var card := _make_card(accent)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	row.add_child(_make_icon(icon_kind))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)
	info.add_child(_make_label(title, 16, Color(0.96, 0.93, 0.85)))
	info.add_child(_make_label(description, HINT_FONT_SIZE, Color(0.72, 0.76, 0.7), true))
	info.add_child(_make_label(cost_text, STATUS_FONT_SIZE, Color(0.88, 0.92, 0.66)))
	if has_button and action.is_valid():
		var buy := _make_button(button_text, Vector2(110, 30))
		buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy.disabled = not affordable
		buy.pressed.connect(action)
		row.add_child(buy)
	_upgrades_flow.add_child(card)


# ---------------------------------------------------------------------------
# Рецепты кваса (магазин города) и цена своей лавки (Акт V)
# ---------------------------------------------------------------------------

## Карточки рецептов: куплено -> «Куплено», не открыто сюжетом -> подсказка.
func _render_recipes() -> void:
	for raw in ShopCatalogScript.RECIPES:
		var entry: Dictionary = raw
		var recipe_id := String(entry["id"])
		var flag := String(entry.get("flag", recipe_id))
		var owned := bool(WorldState.quest_flags.get(flag, false))
		var requires := String(entry.get("requires", ""))
		var locked := not requires.is_empty() and not bool(WorldState.quest_flags.get(requires, false))
		var price := int(entry["price"])
		var affordable := WorldState.money >= price and not locked
		var accent := SELL_ACCENT if owned else (MARKET_ACCENT if affordable else DISABLED_ACCENT)
		var card := _make_card(accent)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		row.add_child(_make_icon(String(entry.get("icon", "jar"))))
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		row.add_child(info)
		info.add_child(_make_label(String(entry["name"]), 16, Color(0.96, 0.93, 0.85)))
		info.add_child(_make_label(String(entry.get("description", "")), HINT_FONT_SIZE, Color(0.72, 0.76, 0.7), true))
		var cost_text := "Куплено" if owned else "%s ₽" % format_money(price)
		if locked:
			cost_text = "Откроется после летней ярмарки"
		elif not owned:
			cost_text += " · пока не куплено"
		info.add_child(_make_label(cost_text, STATUS_FONT_SIZE, Color(0.88, 0.92, 0.66)))
		var buy := _make_button("Куплено" if owned else "Купить", Vector2(96, 30))
		buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy.disabled = owned or not affordable
		buy.pressed.connect(_confirmed(buy_recipe.bind(recipe_id), price, String(entry["name"])))
		row.add_child(buy)
		_recipes_flow.add_child(card)


## Покупка рецепта кваса: разовый флаг в WorldState.quest_flags. Публичная.
func buy_recipe(recipe_id: String) -> bool:
	var entry: Dictionary = ShopCatalogScript.recipe_entry(recipe_id)
	if entry.is_empty():
		return false
	var flag := String(entry.get("flag", recipe_id))
	if bool(WorldState.quest_flags.get(flag, false)):
		_set_status("Рецепт уже куплен")
		_rebuild()
		return false
	var requires := String(entry.get("requires", ""))
	if not requires.is_empty() and not bool(WorldState.quest_flags.get(requires, false)):
		_set_status("Рецепт откроется после летней ярмарки")
		_rebuild()
		return false
	var price := int(entry["price"])
	if WorldState.money < price:
		_set_status("Не хватает денег: рецепт стоит %s ₽" % format_money(price))
		_rebuild()
		return false
	WorldState.apply_intent({"action": "add_money", "amount": -price})
	StoryQuestsScript.give_recipe(flag)
	EventBus.notification.emit("Куплен рецепт: %s" % String(entry["name"]))
	_set_status("Рецепт куплен: %s" % String(entry["name"]))
	_rebuild()
	return true


## Кнопки наценки своей лавки (Акт V).
func _render_own_price() -> void:
	var current := StoryQuestsScript.own_price_mode()
	for index in StoryQuestsScript.ROADSIDE_MODES.size():
		var entry: Dictionary = StoryQuestsScript.ROADSIDE_MODES[index]
		var active := index == current
		var button := _make_button(String(entry["title"]) + ("  ✓" if active else ""), Vector2(220, 34))
		button.disabled = active
		button.pressed.connect(set_own_price_mode.bind(index))
		_own_price_flow.add_child(button)
	var hint := _make_label(
		"Ваша цена сейчас: %s. Золотой знак качества: %s." % [
			StoryQuestsScript.own_price_title(),
			"есть (+20%)" if StoryQuestsScript.golden_mark() else "пока нет"],
		STATUS_FONT_SIZE, Color(0.78, 0.82, 0.72))
	_own_price_flow.add_child(hint)


## Переключить цену своей лавки. Публичная — её же зовут тесты.
func set_own_price_mode(index: int) -> void:
	StoryQuestsScript.set_own_price_mode(index)
	_set_status("Цена в своей лавке: %s" % StoryQuestsScript.own_price_title())
	_rebuild()


func _make_card(accent: Color) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.set_meta("accent", accent)
	_style_card(card, accent)
	return card


## Оформление карточки. Вынесено из `_make_card`, потому что масштаб окна может
## смениться, пока лавка открыта: `_apply_ui_scale` перекрашивает и пересчитывает
## ширину/отступы уже существующих карточек.
func _style_card(card: PanelContainer, accent: Color) -> void:
	card.set_meta("accent", accent)
	card.custom_minimum_size = Vector2(_card_width(), 0.0)
	var style := StyleBoxFlat.new()
	style.bg_color = CARD_BG
	style.border_color = accent
	style.set_border_width_all(maxi(1, _scaled_int(2.0)))
	style.set_corner_radius_all(_scaled_int(10.0))
	style.content_margin_left = _scaled(CARD_PAD_X)
	style.content_margin_right = _scaled(CARD_PAD_X)
	style.content_margin_top = _scaled(CARD_PAD_Y)
	style.content_margin_bottom = _scaled(CARD_PAD_Y)
	card.add_theme_stylebox_override("panel", style)


func _make_icon(kind: String, px: int = ICON_DEFAULT_PX) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = item_icon(kind)
	rect.set_meta("base_size", Vector2(px, px))
	rect.custom_minimum_size = Vector2(px, px) * ui_scale
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _make_label(text: String, size: int, color: Color, wrap: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.set_meta("base_font_size", size)
	label.add_theme_font_size_override("font_size", _scaled_int(size))
	label.add_theme_color_override("font_color", color)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


## Кнопка с базовым размером в метаданных: `_apply_ui_scale` пересчитает её
## под текущий ui_scale, поэтому окно не разъезжается на больших разрешениях.
func _make_button(text: String, min_size: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	button.set_meta("base_size", min_size)
	_scale_button(button)
	return button


func _scale_button(button: Button) -> void:
	if button == null or not button.has_meta("base_size"):
		return
	button.custom_minimum_size = (button.get_meta("base_size") as Vector2) * ui_scale


func _item_name(item_id: String) -> String:
	var item: ItemData = Registry.get_item(item_id) if Registry != null else null
	return String(item.display_name) if item != null else item_id


# ---------------------------------------------------------------------------
# Масштаб окна (MinigameBase._apply_ui_scale)
# ---------------------------------------------------------------------------

## Размер, доступный оверлею в логических координатах. Якоря FULL_RECT дают его
## же; в первом кадре size ещё нулевой — тогда опираемся на rect вьюпорта.
func _available_size() -> Vector2:
	var rect := get_viewport_rect().size
	if rect.x > 0.0 and rect.y > 0.0:
		return rect
	return UI_BASE_SIZE


## Ширина панели: базовая 860 × масштаб, но не шире окна — иначе на маленьком
## или узком разрешении окно лавки обрезалось бы по краям.
func _panel_width() -> float:
	var available := _available_size().x
	if available <= 0.0:
		return _scaled(PANEL_WIDTH)
	return minf(_scaled(PANEL_WIDTH), maxf(available - _scaled(PANEL_MARGIN_X), CARD_MIN_WIDTH))


func _content_width() -> float:
	return maxf(_panel_width() - _scaled(PANEL_MARGIN_X) * 2.0, 1.0)


func _card_width() -> float:
	return clampf(_scaled(CARD_MIN_WIDTH), 1.0, _content_width())


## Масштаб UI: панель, отступы, шрифты, карточки, иконки и кнопки под текущий
## физический размер окна. Вызывается базой в `_ready()` и при смене размера
## окна, а также после каждой пересборки карточек (`_rebuild`).
func _apply_ui_scale(_factor: float) -> void:
	if _panel != null:
		_panel.custom_minimum_size = Vector2(_panel_width(), 0.0)
	if _margin != null:
		_margin.add_theme_constant_override("margin_left", _scaled_int(PANEL_MARGIN_X))
		_margin.add_theme_constant_override("margin_right", _scaled_int(PANEL_MARGIN_X))
		_margin.add_theme_constant_override("margin_top", _scaled_int(PANEL_MARGIN_Y))
		_margin.add_theme_constant_override("margin_bottom", _scaled_int(PANEL_MARGIN_Y))
	if _vbox != null:
		_vbox.add_theme_constant_override("separation", _scaled_int(BOX_SEPARATION))
	if _content != null:
		_content.add_theme_constant_override("separation", _scaled_int(BOX_SEPARATION))
	if _scroll != null:
		# Скролл занимает всё, что осталось от окна, но не больше базовой высоты:
		# так на 720p окно целиком влезает, а на большом экране список выше.
		var room := maxf(_scaled(160.0), _available_size().y - _scaled(NON_SCROLL_HEIGHT))
		_scroll.custom_minimum_size = Vector2(0.0, minf(_scaled(SCROLL_MIN_HEIGHT), room))
	for flow in [_sell_flow, _contracts_flow, _forest_flow, _infusion_flow, _equipment_flow,
			_upgrades_flow, _export_flow]:
		var container := flow as HFlowContainer
		if container != null:
			container.add_theme_constant_override("h_separation", _scaled_int(CARD_SEPARATION))
			container.add_theme_constant_override("v_separation", _scaled_int(CARD_SEPARATION))
	if _supply_grid != null:
		_supply_grid.add_theme_constant_override("h_separation", _scaled_int(CARD_SEPARATION))
		_supply_grid.add_theme_constant_override("v_separation", _scaled_int(CARD_SEPARATION))
		var two_columns := _content_width() >= _card_width() * 2.0 + _scaled(CARD_SEPARATION)
		_supply_grid.columns = 2 if two_columns else 1
	for box in [_orders_box, _forest_box, _infusion_box, _equipment_box, _export_box]:
		var section := box as VBoxContainer
		if section != null:
			section.add_theme_constant_override("separation", _scaled_int(BOX_SEPARATION))
	for node in find_children("*", "Label", true, false):
		var label := node as Label
		if label != null and label.has_meta("base_font_size"):
			label.add_theme_font_size_override(
				"font_size", _scaled_int(float(label.get_meta("base_font_size")))
			)
	for node in find_children("*", "Button", true, false):
		_scale_button(node as Button)
	for node in find_children("*", "TextureRect", true, false):
		var rect := node as TextureRect
		if rect != null and rect.has_meta("base_size"):
			rect.custom_minimum_size = (rect.get_meta("base_size") as Vector2) * ui_scale
	for node in find_children("*", "PanelContainer", true, false):
		var card := node as PanelContainer
		if card != null and card.has_meta("accent"):
			_style_card(card, card.get_meta("accent") as Color)


func _set_status(text: String) -> void:
	if _status_label != null:
		_status_label.text = text


# ---------------------------------------------------------------------------
# Иконки: процедурные «превью» товара (64×64, RGBA), без внешних ассетов
# ---------------------------------------------------------------------------

## Публичная: иконку по kind можно переиспользовать в других UI.
static func item_icon(kind: String) -> Texture2D:
	if _icon_cache.has(kind):
		return _icon_cache[kind]
	var image := Image.create(ICON_PX, ICON_PX, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	match kind:
		"birch":
			_paint_birch(image)
		"pine":
			_paint_pine(image)
		"cloth":
			_paint_cloth(image)
		"rope":
			_paint_rope(image)
		"metal":
			_paint_metal(image)
		"seeds":
			_paint_seeds(image)
		"fertilizer":
			_paint_fertilizer(image)
		"berries":
			_paint_berries(image)
		"mushrooms":
			_paint_mushrooms(image)
		"herbs":
			_paint_herbs(image)
		"jar":
			_paint_jar(image)
		"bottle_empty":
			_paint_bottle(image, Color(0.74, 0.8, 0.82), Color(0.55, 0.48, 0.4))
		"bottle":
			_paint_bottle(image, Color(0.34, 0.62, 0.32), Color(0.93, 0.84, 0.5))
		"bottle_okroshka":
			_paint_bottle(image, Color(0.78, 0.6, 0.22), Color(0.95, 0.9, 0.62))
		"bottle_berry":
			_paint_bottle(image, Color(0.55, 0.16, 0.28), Color(0.9, 0.55, 0.62))
		"bottle_herbal":
			_paint_bottle(image, Color(0.32, 0.5, 0.26), Color(0.85, 0.9, 0.6))
		"bottle_legend":
			_paint_bottle(image, Color(0.78, 0.56, 0.16), Color(0.98, 0.92, 0.62))
		"bottle_smoked":
			_paint_bottle(image, Color(0.32, 0.22, 0.16), Color(0.86, 0.72, 0.42))
		"bottle_honey":
			_paint_bottle(image, Color(0.78, 0.58, 0.16), Color(0.98, 0.84, 0.35))
		"bottle_ginger":
			_paint_bottle(image, Color(0.68, 0.62, 0.24), Color(0.85, 0.92, 0.6))
		"vinegar":
			_paint_bottle(image, Color(0.5, 0.28, 0.16), Color(0.85, 0.8, 0.66))
		"boards":
			_paint_boards(image, Color(0.78, 0.62, 0.40))
		"boards_fine":
			_paint_boards(image, Color(0.90, 0.78, 0.55))
		"checkout":
			_paint_checkout(image)
		_:
			_paint_placeholder(image)
	var texture := ImageTexture.create_from_image(image)
	_icon_cache[kind] = texture
	return texture


static func _box(image: Image, x: int, y: int, w: int, h: int, color: Color) -> void:
	image.fill_rect(Rect2i(x, y, w, h), color)


static func _disc(image: Image, cx: int, cy: int, radius: int, color: Color) -> void:
	_blob(image, cx, cy, 0.0, float(radius), color)


static func _ring(image: Image, cx: int, cy: int, outer: int, inner: int, color: Color) -> void:
	_blob(image, cx, cy, float(inner), float(outer), color)


static func _blob(image: Image, cx: int, cy: int, inner: float, outer: float, color: Color) -> void:
	var width := image.get_width()
	var height := image.get_height()
	var outer_i := int(outer)
	var inner2 := inner * inner
	var outer2 := outer * outer
	for y in range(cy - outer_i, cy + outer_i + 1):
		if y < 0 or y >= height:
			continue
		for x in range(cx - outer_i, cx + outer_i + 1):
			if x < 0 or x >= width:
				continue
			var dx := float(x - cx)
			var dy := float(y - cy)
			var d2 := dx * dx + dy * dy
			if d2 <= outer2 and d2 >= inner2:
				image.set_pixel(x, y, color)


static func _paint_birch(image: Image) -> void:
	var bark := Color(0.94, 0.91, 0.83)
	var shade := Color(0.78, 0.74, 0.64)
	var mark := Color(0.28, 0.25, 0.22)
	var cut := Color(0.88, 0.8, 0.64)
	_box(image, 6, 22, 44, 18, bark)
	_box(image, 6, 34, 44, 6, shade)
	_box(image, 12, 26, 6, 3, mark)
	_box(image, 26, 30, 4, 2, mark)
	_box(image, 36, 25, 7, 3, mark)
	_box(image, 14, 33, 4, 2, mark)
	_disc(image, 50, 31, 9, cut)
	_disc(image, 50, 31, 6, cut.darkened(0.12))
	_disc(image, 50, 31, 3, cut.darkened(0.24))


static func _paint_pine(image: Image) -> void:
	var bark := Color(0.55, 0.35, 0.19)
	var shade := Color(0.41, 0.26, 0.13)
	var cut := Color(0.87, 0.68, 0.38)
	_box(image, 6, 22, 44, 18, bark)
	_box(image, 6, 34, 44, 6, shade)
	_box(image, 10, 27, 10, 2, shade)
	_box(image, 24, 24, 8, 2, shade)
	_box(image, 20, 32, 12, 2, shade.darkened(0.1))
	_disc(image, 50, 31, 9, cut)
	_ring(image, 50, 31, 9, 7, cut.darkened(0.18))
	_ring(image, 50, 31, 5, 3, cut.darkened(0.18))


## Доски: три бруска-дощечки со светлой гранью и тёмным торцом.
static func _paint_boards(image: Image, plank: Color) -> void:
	var edge := plank.lightened(0.18)
	var end := plank.darkened(0.30)
	for i in 3:
		var y := 12 + i * 14
		var shift := (i % 2) * 4
		_box(image, 6 + shift, y, 52 - shift, 9, plank)
		_box(image, 6 + shift, y, 52 - shift, 2, edge)
		_box(image, 6 + shift, y + 7, 52 - shift, 2, end)
		_box(image, 6 + shift, y, 4, 9, end)
		_box(image, 30, y + 3, 6, 2, end)


static func _paint_cloth(image: Image) -> void:
	var base := Color(0.44, 0.56, 0.74)
	var light := Color(0.6, 0.71, 0.87)
	var dark := Color(0.31, 0.4, 0.55)
	_box(image, 8, 16, 48, 34, base)
	_box(image, 8, 16, 48, 5, light)
	_box(image, 8, 45, 48, 5, dark)
	_box(image, 8, 30, 48, 2, light)
	for x in [17, 27, 37, 47]:
		_box(image, x, 22, 2, 22, dark)
	for x in range(10, 54, 5):
		_box(image, x, 41, 2, 2, light)


static func _paint_rope(image: Image) -> void:
	var tan := Color(0.76, 0.61, 0.35)
	var dark := Color(0.55, 0.42, 0.22)
	var width := image.get_width()
	var height := image.get_height()
	var cx := 30
	var cy := 31
	var inner := 12.0
	var outer := 22.0
	for y in range(cy - 23, cy + 24):
		if y < 0 or y >= height:
			continue
		for x in range(cx - 23, cx + 24):
			if x < 0 or x >= width:
				continue
			var dx := float(x - cx)
			var dy := float(y - cy)
			var d := sqrt(dx * dx + dy * dy)
			if d > outer or d < inner:
				continue
			image.set_pixel(x, y, dark if (x + y) % 9 < 3 else tan)
	# Свободный конец верёвки.
	_box(image, 44, 44, 4, 12, tan)
	_box(image, 44, 50, 4, 6, dark)


static func _paint_metal(image: Image) -> void:
	var steel := Color(0.6, 0.65, 0.7)
	var light := Color(0.79, 0.84, 0.88)
	var dark := Color(0.4, 0.45, 0.5)
	var rust := Color(0.62, 0.36, 0.22)
	var clear := Color(0, 0, 0, 0)
	_box(image, 8, 18, 48, 30, steel)
	_box(image, 8, 18, 48, 5, light)
	_box(image, 8, 43, 48, 5, dark)
	# Рваные края — это лом, а не лист с проката.
	_box(image, 8, 18, 8, 6, clear)
	_box(image, 48, 42, 8, 6, clear)
	_box(image, 44, 18, 6, 4, clear)
	for bolt in [Vector2i(16, 27), Vector2i(47, 27), Vector2i(16, 40), Vector2i(47, 40)]:
		_disc(image, bolt.x, bolt.y, 3, dark)
		_disc(image, bolt.x - 1, bolt.y - 1, 1, light)
	_box(image, 28, 33, 7, 4, rust)
	_box(image, 33, 22, 4, 3, rust)


static func _paint_seeds(image: Image) -> void:
	var sack := Color(0.79, 0.7, 0.5)
	var sack_shade := Color(0.62, 0.53, 0.36)
	var grain := Color(0.93, 0.8, 0.42)
	var leaf := Color(0.45, 0.7, 0.36)
	_box(image, 14, 22, 34, 30, sack)
	_box(image, 14, 46, 34, 6, sack_shade)
	_box(image, 14, 22, 34, 4, sack.lightened(0.12))
	_box(image, 24, 14, 16, 10, sack_shade)
	_box(image, 23, 20, 18, 4, Color(0.55, 0.4, 0.24))
	_disc(image, 46, 47, 3, grain)
	_disc(image, 52, 42, 2, grain)
	_disc(image, 41, 52, 2, grain)
	_box(image, 31, 8, 2, 8, leaf)
	_disc(image, 35, 9, 3, leaf)


## Удобрение: холщовый мешок с тёмной землёй и парой зелёных всходов.
static func _paint_fertilizer(image: Image) -> void:
	var sack := Color(0.55, 0.45, 0.3)
	var sack_light := Color(0.68, 0.57, 0.4)
	var sack_dark := Color(0.4, 0.32, 0.21)
	var soil := Color(0.28, 0.2, 0.13)
	var grain := Color(0.85, 0.74, 0.45)
	var sprout := Color(0.45, 0.72, 0.36)
	# Мешок: горловина сверху, бока и дно в тени.
	_box(image, 16, 24, 32, 30, sack)
	_box(image, 16, 24, 5, 30, sack_light)
	_box(image, 43, 24, 5, 30, sack_dark)
	_box(image, 16, 48, 32, 6, sack_dark)
	# Стянутая горловина.
	_box(image, 22, 18, 20, 8, sack_light.lightened(0.08))
	_box(image, 21, 24, 22, 4, sack_dark)
	_box(image, 19, 17, 5, 3, sack_dark)
	_box(image, 40, 17, 5, 3, sack_dark)
	# Просыпанные крупинки у дна.
	for spot in [[20, 54], [25, 57], [31, 55], [37, 58], [43, 54]]:
		_disc(image, int(spot[0]), int(spot[1]), 2, soil)
	_disc(image, 29, 42, 2, grain)
	_disc(image, 35, 38, 2, grain)
	# Росток, торчащий из горловины: удобрение — про рост.
	_box(image, 32, 8, 2, 11, sprout.darkened(0.25))
	_disc(image, 28, 9, 3, sprout)
	_disc(image, 37, 7, 3, sprout.lightened(0.08))


## Лесные ягоды: горсть тёмно-красных ягод на зелёном листе.
static func _paint_berries(image: Image) -> void:
	var leaf := Color(0.36, 0.58, 0.3)
	var berry := Color(0.72, 0.13, 0.22)
	var berry_dark := Color(0.5, 0.09, 0.16)
	var shine := Color(0.98, 0.78, 0.78)
	_disc(image, 22, 24, 9, leaf)
	_disc(image, 44, 24, 8, leaf.darkened(0.08))
	_disc(image, 24, 38, 9, berry)
	_disc(image, 40, 36, 10, berry)
	_disc(image, 32, 47, 8, berry_dark)
	_disc(image, 48, 47, 7, berry_dark)
	_disc(image, 17, 49, 6, berry)
	_disc(image, 22, 35, 2, shine)
	_disc(image, 38, 33, 2, shine)


## Лесные грибы: два боровика — шляпка и светлая ножка.
static func _paint_mushrooms(image: Image) -> void:
	var stem := Color(0.9, 0.84, 0.7)
	var stem_shade := Color(0.72, 0.64, 0.5)
	var cap := Color(0.55, 0.31, 0.16)
	var cap_light := Color(0.68, 0.42, 0.22)
	var spot := Color(0.82, 0.7, 0.5)
	var ground := Color(0.24, 0.3, 0.16)
	_box(image, 25, 30, 12, 24, stem)
	_box(image, 25, 30, 4, 24, stem_shade)
	_disc(image, 31, 30, 16, cap)
	_disc(image, 27, 26, 4, cap_light)
	_disc(image, 36, 28, 2, spot)
	_box(image, 47, 44, 8, 12, stem)
	_disc(image, 51, 44, 10, cap_light)
	_box(image, 40, 54, 22, 3, ground)


## Дикие травы: пучок стеблей, перевязанный верёвкой.
static func _paint_herbs(image: Image) -> void:
	var stem := Color(0.34, 0.56, 0.28)
	var leaf := Color(0.5, 0.72, 0.34)
	var tie := Color(0.62, 0.47, 0.26)
	for x in [18, 26, 34, 42]:
		_box(image, x, 12, 3, 38, stem)
	_disc(image, 20, 26, 5, leaf)
	_disc(image, 38, 22, 5, leaf)
	_disc(image, 28, 34, 4, leaf.darkened(0.08))
	_disc(image, 44, 34, 4, leaf)
	_box(image, 16, 40, 32, 6, tie)
	_box(image, 16, 45, 32, 2, tie.darkened(0.2))


static func _paint_jar(image: Image) -> void:
	var glass := Color(0.72, 0.8, 0.83, 0.85)
	var content := Color(0.85, 0.72, 0.42)
	var lid := Color(0.5, 0.45, 0.38)
	var highlight := Color(0.95, 0.98, 1.0, 0.55)
	_box(image, 20, 20, 24, 34, glass)
	_box(image, 22, 30, 20, 22, content)
	_box(image, 22, 30, 20, 3, content.lightened(0.15))
	_box(image, 18, 14, 28, 7, lid)
	_box(image, 22, 24, 3, 22, highlight)


static func _paint_bottle(image: Image, glass: Color, cap: Color) -> void:
	var clear := Color(0, 0, 0, 0)
	var label := Color(0.95, 0.93, 0.85)
	_box(image, 22, 28, 20, 28, glass)
	_box(image, 24, 22, 16, 8, glass)
	_box(image, 28, 14, 8, 9, glass)
	_box(image, 27, 9, 10, 5, cap)
	# Скругление плеч и донышка.
	_box(image, 22, 28, 3, 3, clear)
	_box(image, 39, 28, 3, 3, clear)
	_box(image, 25, 32, 3, 20, glass.lightened(0.35))
	_box(image, 38, 44, 3, 12, glass.darkened(0.3))
	_box(image, 22, 52, 20, 4, glass.darkened(0.22))
	# Этикетка.
	_box(image, 24, 40, 16, 9, label)
	_box(image, 27, 42, 4, 4, glass.darkened(0.15))
	_box(image, 34, 43, 4, 2, cap.darkened(0.1))


## Касса самообслуживания: терминал со экраном, клавишами и чеком.
static func _paint_checkout(image: Image) -> void:
	var body := Color(0.30, 0.34, 0.40)
	var body_dark := Color(0.20, 0.23, 0.28)
	var screen := Color(0.35, 0.72, 0.46)
	var screen_glow := Color(0.62, 0.92, 0.68)
	var key := Color(0.86, 0.87, 0.84)
	var paper := Color(0.95, 0.94, 0.88)
	# Корпус с подставкой.
	_box(image, 10, 26, 44, 26, body)
	_box(image, 10, 46, 44, 6, body_dark)
	_box(image, 14, 50, 36, 4, body_dark)
	# Экран кассира.
	_box(image, 15, 18, 30, 14, body_dark)
	_box(image, 17, 20, 26, 10, screen)
	_box(image, 19, 22, 12, 2, screen_glow)
	_box(image, 19, 26, 18, 2, screen.lightened(0.25))
	# Клавиатура.
	for row in range(3):
		for col in range(4):
			_box(image, 16 + col * 7, 31 + row * 5, 5, 3, key)
	# Чек, торчащий справа.
	_box(image, 47, 14, 10, 22, paper)
	_box(image, 49, 17, 6, 1, body_dark)
	_box(image, 49, 20, 6, 1, body_dark)
	_box(image, 49, 23, 4, 1, body_dark)


static func _paint_placeholder(image: Image) -> void:
	var gray := Color(0.5, 0.52, 0.55)
	_box(image, 16, 16, 32, 32, gray)
	_box(image, 16, 16, 32, 3, gray.lightened(0.2))
