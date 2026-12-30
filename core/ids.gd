extends Node
## Детерминированные ID (autoload `Ids`).
## Одинаковые ID у всех клиентов — основа кооп-готовности: никаких get_instance_id().

const ID_PATTERN := "^[a-z0-9]+(_[a-z0-9]+)*$"
const MAX_ID_LENGTH := 64

## Сорта кваса (FlavorData.id из `data/flavors/*.tres`). Станции и лавка берут
## id отсюда, а цену и рецепт — из .tres, чтобы новый сорт не требовал правок кода.
const FLAVOR_CLASSIC_RYE := &"classic_rye"
const FLAVOR_OKROSHKA := &"okroshka"

## machine_id станков автоматизации Фазы 2.2 (BlueprintData.machine_id и
## MachineData.id в `data/*`). Станции держат те же строки локальными const,
## а этот список — точка сверки для Registry/тестов и будущей сети.
const MACHINE_AUTO_STIRRER := &"auto_stirrer"
const MACHINE_BREAD_CUTTER := &"bread_cutter"
const MACHINE_AUTO_BOTTLER := &"auto_bottler"

## Лесной сбор (пункт 2, новый лес): id предметов из `data/items/*.tres`.
## ForagePickup берёт их через экспорт, а этот список — точка сверки для сцены
## леса и тестов, чтобы id не расползались строками по коду.
const ITEM_FOREST_BERRIES := &"forest_berries"
const ITEM_FOREST_MUSHROOMS := &"forest_mushrooms"
const ITEM_WILD_HERBS := &"wild_herbs"

## Бутылки новых сортов кваса (`data/items/*.tres`): настаиваются из классики
## и лесных даров. Держим id рядом с лесным сбором — они растут из одного похода.
const ITEM_BOTTLE_KVASS_BERRY := &"bottle_kvass_berry"
const ITEM_BOTTLE_KVASS_HERBAL := &"bottle_kvass_herbal"

## Расходник для грядок (`data/items/fertilizer.tres`): стартовый запас даёт
## Степан, дальше — покупка в городе, когда он откроется.
## Грядка (PlotInteractable) списывает 1 шт. по [R] и сразу двигает рост ржи.
const ITEM_FERTILIZER := &"fertilizer"

var _regex: RegEx = RegEx.create_from_string(ID_PATTERN)


## station_id = "<landmark>_<branch>_<index>", index — двузначный (например, mill_mill_02).
func make_station_id(landmark: String, branch: String, index: int) -> String:
	return "%s_%s_%02d" % [_slug(landmark), _slug(branch), maxi(index, 0)]


## label_id = "<flavor_id>_<batch_id>".
func make_label_id(flavor_id: String, batch_id: Variant) -> String:
	return "%s_%s" % [_slug(flavor_id), _slug(str(batch_id))]


func make_plot_id(index: int) -> String:
	return "plot_%02d" % maxi(index, 1)


func make_container_id(kind: String, index: int) -> String:
	return "%s_%02d" % [_slug(kind), maxi(index, 1)]


func make_contract_id(season: int, index: int) -> String:
	return "c_s%d_%02d" % [maxi(season, 1), maxi(index, 1)]


## id экспортного заказа (ExportOrders): "e_s<день>_<номер>".
func make_export_id(season: int, index: int) -> String:
	return "e_s%d_%02d" % [maxi(season, 1), maxi(index, 1)]


func is_valid_id(candidate: String) -> bool:
	if candidate.is_empty() or candidate.length() > MAX_ID_LENGTH:
		return false
	if _regex == null:
		_regex = RegEx.create_from_string(ID_PATTERN)
	return _regex.search(candidate) != null


func _slug(raw: String) -> String:
	var out := raw.strip_edges().to_lower()
	out = out.replace(" ", "_").replace("-", "_")
	var cleaned := ""
	for i in out.length():
		var ch := out[i]
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_":
			cleaned += ch
	while cleaned.contains("__"):
		cleaned = cleaned.replace("__", "_")
	return cleaned.strip_edges().trim_prefix("_").trim_suffix("_")
