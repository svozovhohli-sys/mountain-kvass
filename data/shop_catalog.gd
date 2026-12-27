extends RefCounted
class_name ShopCatalog
## Каталог маркетплейса лавки у дороги: что можно купить и за сколько.
##
## Это данные, а не UI: карточки рисует ShopUi, а цены живут здесь, чтобы
## экономику автоматизации можно было проверить и подкрутить в одном месте.
##
## Цены честные: полный набор на все пять станков Фазы 2.2
## (мешалка, хлеборезка, розлив, тележка, штамп) стоит ~970 ₽ — это
## 7–8 проданных бутылок классики (100–140 ₽), а не «подписка на игру».
## Дешёвые материалы (25–45 ₽) — лес и железо; ткань и верёвка дороже,
## потому что их не набрать за один поход в лес.

const GOODS: Array = [
	{"item_id": "birch_wood", "price": 30, "icon": "birch"},
	{"item_id": "pine_wood", "price": 25, "icon": "pine"},
	{"item_id": "cloth", "price": 60, "icon": "cloth"},
	{"item_id": "rope", "price": 45, "icon": "rope"},
	{"item_id": "scrap_metal", "price": 40, "icon": "metal"},
	{"item_id": "empty_bottle", "price": 15, "icon": "bottle_empty"},
	{"item_id": "yeast", "price": 60, "icon": "jar"},
	{"item_id": "rye_seeds", "price": 50, "icon": "seeds"},
	# Расходник для грядок: 1 шт. по [R] на растущей ржи — сразу +50% роста.
	{"item_id": "fertilizer", "price": 35, "icon": "fertilizer"},
]

## Скупка лесных даров: излишки сбора лавка принимает поштучно. Цены ниже
## покупных материалов, но поход в лес всё равно окупается, а ягоды и травы
## нужны ещё и на настои (data/recipes/recipe_bottle_berry|herbal).
const SELL_GOODS: Array = [
	{"item_id": "forest_berries", "price": 18, "icon": "berries"},
	{"item_id": "forest_mushrooms", "price": 22, "icon": "mushrooms"},
	{"item_id": "wild_herbs", "price": 15, "icon": "herbs"},
]

## Улучшения лавки: не предметы инвентаря, а одноразовые покупки. Ставятся
## флагом в WorldState.quest_flags, поэтому в GOODS им не место.
const SELF_CHECKOUT := {
	"id": "self_checkout",
	"flag": "has_self_checkout",
	"name": "Касса самообслуживания",
	"price": 5000,
	"icon": "checkout",
	"description": "Покупатель сам пробивает бутылку — продажа без торга, в один клик.",
}


static func find(item_id: String) -> Dictionary:
	for good in GOODS:
		if String(good["item_id"]) == item_id:
			return good
	return {}


static func price_of(item_id: String) -> int:
	return int(find(item_id).get("price", 0))


## Данные скупки лесного дара. Пустой словарь — лавка такое не берёт.
static func find_sell(item_id: String) -> Dictionary:
	for good in SELL_GOODS:
		if String(good["item_id"]) == item_id:
			return good
	return {}


static func sell_price_of(item_id: String) -> int:
	return int(find_sell(item_id).get("price", 0))
