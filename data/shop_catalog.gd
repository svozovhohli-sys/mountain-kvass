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
	# Хуторские расходники: молоко и имбирь для новых сортов, пустая кега под опт.
	{"item_id": "milk", "price": 25, "icon": "jar"},
	{"item_id": "ginger", "price": 40, "icon": "seeds"},
	{"item_id": "empty_keg", "price": 120, "icon": "metal"},
]

## Скупка лесных даров: излишки сбора лавка принимает поштучно. Цены ниже
## покупных материалов, но поход в лес всё равно окупается, а ягоды и травы
## нужны ещё и на настои (data/recipes/recipe_bottle_berry|herbal).
const SELL_GOODS: Array = [
	{"item_id": "forest_berries", "price": 18, "icon": "berries"},
	{"item_id": "forest_mushrooms", "price": 22, "icon": "mushrooms"},
	{"item_id": "wild_herbs", "price": 15, "icon": "herbs"},
]

## Продажа «все улучшения сразу» (dev-меню): открывает и покупает всё, что уже
## доступно по сюжету на текущий момент. Список — здесь, чтобы кнопка и тесты
## не расходились с каталогом.
const CONVEYOR := {
	"name": "Конвейер",
	"icon": "metal",
	"max_level": 3,
	## Заедает каждый 10-й доставленный предмет; толчок — [E] у конвейера (Q19).
	"jam_every": 10,
	"flag_level": "conveyor_level",
	"flag_moved": "conveyor_moved",
	"flag_jammed": "conveyor_jammed",
	"levels": [
		{
			"level": 1, "price": 10000, "boards": 0, "fine_boards": 0, "speed": 0.55,
			"title": "Конвейер · ур. 1 — лента",
			"description": "Магнитит всё, что положили на ленту, и везёт к концу. Заедает раз в 10 предметов — толкнуть [E].",
		},
		{
			"level": 2, "price": 25000, "boards": 4, "fine_boards": 0, "speed": 0.85,
			"title": "Конвейер · ур. 2 — быстрая лента",
			"description": "Скорость ленты 0.85 м/с — в полтора раза быстрее первой.",
		},
		{
			"level": 3, "price": 55000, "boards": 0, "fine_boards": 4, "speed": 1.20,
			"title": "Конвейер · ур. 3 — привод на ремне",
			"description": "Скорость ленты 1.2 м/с — самая быстрая в долине.",
		},
	],
}

## Тиры станков 2–3 (после тира 1 — крафтового станка с верстака): покупаются
## в магазине города после лесопилки за деньги и доски с пилорамы. Тир живёт в
## WorldState.stations[station_id].tier; бонус тира — +1/+2 к выходу (см.
## StationInteractable.tier_bonus). machine — что должно быть собрано для
## тира 2 (пусто — станок без крафтовой автоматики, например бочка).
const STATION_UPGRADES: Array = [
	{
		"station_id": "stepan_oven_01",
		"machine": "bread_cutter",
		"name": "Печь и сухари",
		"icon": "jar",
		"tiers": [
			{
				"tier": 2, "price": 20000, "boards": 4, "fine_boards": 0,
				"title": "Печь · тир 2 — жаркая заслонка",
				"description": "+1 сухарь с каждой выпечки.",
			},
			{
				"tier": 3, "price": 45000, "boards": 0, "fine_boards": 4,
				"title": "Печь · тир 3 — двойной противень",
				"description": "Ещё +1 сухарь с выпечки (всего +2 к базовому выходу).",
			},
		],
	},
	{
		"station_id": "stepan_boiler_01",
		"machine": "auto_stirrer",
		"name": "Котёл для сусла",
		"icon": "jar",
		"tiers": [
			{
				"tier": 2, "price": 25000, "boards": 4, "fine_boards": 0,
				"title": "Котёл · тир 2 — медный кожух",
				"description": "+1 ведро сусла с каждой варки.",
			},
			{
				"tier": 3, "price": 50000, "boards": 0, "fine_boards": 4,
				"title": "Котёл · тир 3 — паровая рубашка",
				"description": "Ещё +1 ведро сусла с варки (всего +2).",
			},
		],
	},
	{
		"station_id": "stepan_barrel_01",
		"machine": "",
		"name": "Дубовая бочка",
		"icon": "jar",
		"tiers": [
			{
				"tier": 2, "price": 18000, "boards": 4, "fine_boards": 0,
				"title": "Бочка · тир 2 — дубовая клёпка",
				"description": "+1 порция кваса с каждой партии брожения.",
			},
			{
				"tier": 3, "price": 40000, "boards": 0, "fine_boards": 4,
				"title": "Бочка · тир 3 — двойное дно",
				"description": "Ещё +1 порция с партии (всего +2 к 6 базовым).",
			},
		],
	},
	{
		"station_id": "stepan_bottling_01",
		"machine": "auto_bottler",
		"name": "Розлив и закупорка",
		"icon": "bottle",
		"tiers": [
			{
				"tier": 2, "price": 22000, "boards": 4, "fine_boards": 0,
				"title": "Розлив · тир 2 — дозатор-наполнитель",
				"description": "+1 бутылка с каждой порции кваса.",
			},
			{
				"tier": 3, "price": 48000, "boards": 0, "fine_boards": 4,
				"title": "Розлив · тир 3 — вторая линия",
				"description": "Ещё +1 бутылка с порции (всего +2).",
			},
		],
	},
	{
		"station_id": "greenhouse",
		"machine": "greenhouse",
		"name": "Парник",
		"icon": "seeds",
		"tiers": [
			{
				"tier": 2, "price": 30000, "boards": 4, "fine_boards": 0,
				"title": "Парник · тир 2 — автопосадка ржи",
				"description": "Сам засевает пустые грядки, пока у грядки есть семена ржи (как Пахарь тира 1).",
			},
		],
	},
	{
		"station_id": "stepan_labels_01",
		"machine": "label_stamp",
		"name": "Стол этикеток",
		"icon": "checkout",
		"tiers": [
			{
				"tier": 2, "price": 15000, "boards": 4, "fine_boards": 0,
				"title": "Штамп · тир 2 — широкий пресс",
				"description": "Штампует до 6 бутылок за ход вместо 3.",
			},
			{
				"tier": 3, "price": 35000, "boards": 0, "fine_boards": 4,
				"title": "Штамп · тир 3 — ленточный пресс",
				"description": "Штампует до 9 бутылок за ход.",
			},
		],
	},
]



## Рецепты кваса (магазин товаров города): разовая покупка-флаг. Открывают
## сорта раньше сюжетных актов, а «Легенда долины» — только по рецепту после
## летней ярмарки (requires — флаг-условие, пусто — без условия).
const RECIPES: Array = [
	{
		"id": "recipe_okroshka", "flag": "recipe_okroshka",
		"name": "Рецепт окрошечного кваса", "price": 8000, "icon": "bottle_okroshka",
		"requires": "",
		"description": "Открывает окрошечный сорт в бочке [R] и в продаже — не дожидаясь Акта II.",
	},
	{
		"id": "recipe_berry", "flag": "recipe_berry",
		"name": "Рецепт ягодного настоя", "price": 15000, "icon": "berries",
		"requires": "",
		"description": "Ягодный настой в лавке долины и ягодный сорт в продаже — не дожидаясь Акта III.",
	},
	{
		"id": "recipe_herbal", "flag": "recipe_herbal",
		"name": "Рецепт травяного настоя", "price": 15000, "icon": "herbs",
		"requires": "",
		"description": "Травяной настой в лавке долины и травяной сорт в продаже — не дожидаясь Акта III.",
	},
	{
		"id": "recipe_legend", "flag": "recipe_legend",
		"name": "Рецепт «Легенды долины»", "price": 40000, "icon": "bottle_berry",
		"requires": "legend_recipe_unlocked",
		"description": "Особый сорт «Легенда долины» в бочке: идеальное качество, 420 ₽ за бутылку. Открывается после летней ярмарки.",
	},
]

## Цена бутылки «Легенды долины» (фиксированная, качество идеальное).
const LEGEND_PRICE := 420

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


## Рецепт кваса по id ({} — нет такого).
static func recipe_entry(recipe_id: String) -> Dictionary:
	for entry in RECIPES:
		if String(entry["id"]) == recipe_id:
			return entry
	return {}


## Запись тира Пахаря по номеру (1..3). Пустой словарь — такого тира нет.
static func harvester_tier(tier: int) -> Dictionary:
	for entry in HARVESTER["tiers"]:
		if int(entry["tier"]) == tier:
			return entry
	return {}


## Описание станка из STATION_UPGRADES по station_id ({} — нет такого).
static func station_upgrade(station_id: String) -> Dictionary:
	for entry in STATION_UPGRADES:
		if String(entry["station_id"]) == station_id:
			return entry
	return {}


## Следующий тир станка после current (2 или 3); {} — уже максимум.
static func next_station_tier(entry: Dictionary, current: int) -> Dictionary:
	for tier in entry.get("tiers", []):
		if int(tier["tier"]) > current:
			return tier
	return {}


## Описание уровня конвейера (1..3); {} — нет такого.
static func conveyor_level(level: int) -> Dictionary:
	for entry in CONVEYOR["levels"]:
		if int(entry["level"]) == level:
			return entry
	return {}


## Скорость ленты конвейера по уровню (м/с); 0 — конвейер не куплен.
static func conveyor_speed(level: int) -> float:
	var entry := conveyor_level(level)
	return float(entry.get("speed", 0.0))


## Данные скупки лесного дара. Пустой словарь — лавка такое не берёт.
static func find_sell(item_id: String) -> Dictionary:
	for good in SELL_GOODS:
		if String(good["item_id"]) == item_id:
			return good
	return {}


static func sell_price_of(item_id: String) -> int:
	return int(find_sell(item_id).get("price", 0))
