extends RefCounted
class_name ShopCatalog
## Каталог лавки у дороги: скупка лесных даров и улучшения лавки.
##
## Это данные, а не UI: карточки рисует ShopUi, а цены живут здесь, чтобы
## экономику можно было проверить и подкрутить в одном месте.
##
## Магазин товаров в городе: расходники и материалы за наличные.
const SUPPLY_GOODS: Array = [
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
	# Доски с лесопилки (волна 3): своя доска с пилорамы дешевле магазинной.
	{"item_id": "boards", "price": 28, "icon": "boards"},
	{"item_id": "fine_boards", "price": 85, "icon": "boards_fine"},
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
## флагом в WorldState.quest_flags, отдельного предмета не понадобилось.
const SELF_CHECKOUT := {
	"id": "self_checkout",
	"flag": "has_self_checkout",
	"name": "Касса самообслуживания",
	"price": 5000,
	"icon": "checkout",
	"description": "Покупатель сам пробивает бутылку — продажа без торга, в один клик.",
}

## Пахарь у огорода: три тира покупаются в магазине товаров города (после
## расчистки лесопилки). Тир живёт в WorldState.stations[station_id].tier
## (0 — не куплен). Цены: тир 1 — 25 000 ₽ (Q18), тиры 2–3 — дороже и с
## досками пилорамы (обычные и улучшенные).
const HARVESTER := {
	"station_id": "garden_harvester_01",
	"name": "Пахарь",
	"icon": "seeds",
	"tiers": [
		{
			"tier": 1, "price": 25000, "boards": 0, "fine_boards": 0,
			"title": "Пахарь · тир 1 — сеет",
			"description": "Сам засевает пустые грядки, пока у грядки лежат семена ржи (в руках, тачке или рядом).",
		},
		{
			"tier": 2, "price": 60000, "boards": 4, "fine_boards": 0,
			"title": "Пахарь · тир 2 — сеет и поливает",
			"description": "К севу добавляется полив: рожь не сохнет. Сбор урожая — всё ещё руками.",
		},
		{
			"tier": 3, "price": 120000, "boards": 0, "fine_boards": 4,
			"title": "Пахарь · тир 3 — делает всё",
			"description": "Сеет, поливает, собирает созревшую рожь и засевает грядку заново.",
		},
	],
}


## Запись тира Пахаря по номеру (1..3). Пустой словарь — такого тира нет.
static func harvester_tier(tier: int) -> Dictionary:
	for entry in HARVESTER["tiers"]:
		if int(entry["tier"]) == tier:
			return entry
	return {}


## Данные скупки лесного дара. Пустой словарь — лавка такое не берёт.
static func find_sell(item_id: String) -> Dictionary:
	for good in SELL_GOODS:
		if String(good["item_id"]) == item_id:
			return good
	return {}


static func sell_price_of(item_id: String) -> int:
	return int(find_sell(item_id).get("price", 0))
