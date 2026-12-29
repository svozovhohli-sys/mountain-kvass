extends RefCounted
class_name ShopCatalog
## Каталог лавки у дороги: скупка лесных даров и улучшения лавки.
##
## Это данные, а не UI: карточки рисует ShopUi, а цены живут здесь, чтобы
## экономику можно было проверить и подкрутить в одном месте.
##
## Маркетплейс материалов (GOODS) убран: покупные материалы игрок добывает
## в мире (кучи у сарая, стартовый набор Степана); замена по плану — магазин
## товаров в городе (docs/DEV_PLAN.md).

## Скупка лесных даров: излишки сбора лавка принимает поштучно. Цены ниже
## покупных материалов, но поход в лес всё равно окупается, а ягоды и травы
## нужны ещё и на настои (data/recipes/recipe_bottle_berry|herbal).
const SELL_GOODS: Array = [
	{"item_id": "forest_berries", "price": 18, "icon": "berries"},
	{"item_id": "forest_mushrooms", "price": 22, "icon": "mushrooms"},
	{"item_id": "wild_herbs", "price": 15, "icon": "herbs"},
]

## Улучшения лавки: не предметы инвентаря, а одноразовые покупки. Ставятся
## флагом в WorldState.quest_flags, отдельного предмета не понадобилось.
const SELF_CHECKOUT := {
	"id": "self_checkout",
	"flag": "has_self_checkout",
	"name": "Касса самообслуживания",
	"price": 5000,
	"icon": "checkout",
	"description": "Покупатель сам пробивает бутылку — продажа без торга, в один клик.",
}


## Данные скупки лесного дара. Пустой словарь — лавка такое не берёт.
static func find_sell(item_id: String) -> Dictionary:
	for good in SELL_GOODS:
		if String(good["item_id"]) == item_id:
			return good
	return {}


static func sell_price_of(item_id: String) -> int:
	return int(find_sell(item_id).get("price", 0))
