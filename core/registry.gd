extends Node
## Реестр данных (autoload `Registry`).
## Сканирует `res://data/*` и раскладывает .tres по id. Сцены и логика работают с id,
## а не с путями к файлам — так же эти id уедут в сеть в Фазе 4.

const ItemDataScript := preload("res://data/item_data.gd")
const RecipeDataScript := preload("res://data/recipe_data.gd")
const BlueprintDataScript := preload("res://data/blueprint_data.gd")
const MachineDataScript := preload("res://data/machine_data.gd")
const FlavorDataScript := preload("res://data/flavor_data.gd")

const SCAN_DIRS := {
	"items": "res://data/items",
	"recipes": "res://data/recipes",
	"blueprints": "res://data/blueprints",
	"machines": "res://data/machines",
	"flavors": "res://data/flavors",
}

var items: Dictionary = {}
var recipes: Dictionary = {}
var blueprints: Dictionary = {}
var machines: Dictionary = {}
var flavors: Dictionary = {}

var _machine_to_blueprint: Dictionary = {}
var _warned_dirs: Dictionary = {}


func _ready() -> void:
	reload()


## Полная перезагрузка каталога. Дешёвая операция: данных десятки, не тысячи.
func reload() -> void:
	items.clear()
	recipes.clear()
	blueprints.clear()
	machines.clear()
	flavors.clear()
	_machine_to_blueprint.clear()
	_warned_dirs.clear()

	_load_dir("items", items, ItemDataScript)
	_load_dir("recipes", recipes, RecipeDataScript)
	_load_dir("blueprints", blueprints, BlueprintDataScript)
	_load_dir("machines", machines, MachineDataScript)
	_load_dir("flavors", flavors, FlavorDataScript)

	for bp_id in blueprints:
		var bp: Resource = blueprints[bp_id]
		var machine_id := String(bp.machine_id)
		if not machine_id.is_empty():
			_machine_to_blueprint[machine_id] = bp_id


func _load_dir(kind: String, target: Dictionary, expected_script: Script) -> void:
	var dir_path: String = SCAN_DIRS[kind]
	var dir := DirAccess.open(dir_path)
	if dir == null:
		# Каталог отсутствует — это не фатально, но лучше знать.
		if not _warned_dirs.has(dir_path):
			_warned_dirs[dir_path] = true
			push_warning("Registry: каталог данных не найден: %s" % dir_path)
		return

	for file_name in _list_tres_files(dir):
		var res_path := dir_path.path_join(file_name)
		var res := ResourceLoader.load(res_path)
		if res == null:
			push_warning("Registry: не удалось загрузить %s" % res_path)
			continue
		var script: Script = res.get_script()
		if script != expected_script:
			push_warning("Registry: %s не является %s, пропущен" % [res_path, kind])
			continue
		var res_id := String(res.get("id"))
		if res_id.is_empty():
			push_warning("Registry: у %s пустой id, пропущен" % res_path)
			continue
		if target.has(res_id):
			push_warning("Registry: дубликат id '%s' в %s (%s)" % [res_id, kind, res_path])
			continue
		target[res_id] = res


## Имена .tres в каталоге. В экспортированном проекте файлы называются *.tres.remap —
## поэтому срезаем суффикс .remap и грузим по исходному пути.
func _list_tres_files(dir: DirAccess) -> Array[String]:
	var out: Array[String] = []
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while not file_name.is_empty():
		if not dir.current_is_dir():
			var clean := file_name
			if clean.ends_with(".remap"):
				clean = clean.trim_suffix(".remap")
			if clean.ends_with(".tres"):
				out.append(clean)
		file_name = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out


func get_item(id: String) -> ItemDataScript:
	if items.has(id):
		return items[id]
	return null


func get_recipe(id: String) -> RecipeDataScript:
	if recipes.has(id):
		return recipes[id]
	return null


func get_blueprint(id: String) -> BlueprintDataScript:
	if blueprints.has(id):
		return blueprints[id]
	return null


func get_blueprint_by_machine(machine_id: String) -> BlueprintDataScript:
	var bp_id: String = _machine_to_blueprint.get(machine_id, "")
	if bp_id.is_empty():
		return null
	return get_blueprint(bp_id)


func get_machine(id: String) -> MachineDataScript:
	if machines.has(id):
		return machines[id]
	return null


func get_flavor(id: String) -> FlavorDataScript:
	if flavors.has(id):
		return flavors[id]
	return null


func get_all_items() -> Array:
	var out: Array = items.values()
	out.sort_custom(func(a, b): return String(a.id) < String(b.id))
	return out


func get_all_recipes() -> Array:
	var out: Array = recipes.values()
	out.sort_custom(func(a, b): return String(a.id) < String(b.id))
	return out


func get_all_blueprints() -> Array:
	var out: Array = blueprints.values()
	out.sort_custom(func(a, b): return String(a.id) < String(b.id))
	return out


func get_all_machines() -> Array:
	var out: Array = machines.values()
	out.sort_custom(func(a, b): return String(a.id) < String(b.id))
	return out


func get_all_flavors() -> Array:
	var out: Array = flavors.values()
	out.sort_custom(func(a, b): return String(a.id) < String(b.id))
	return out


func counts() -> Dictionary:
	return {
		"items": items.size(),
		"recipes": recipes.size(),
		"blueprints": blueprints.size(),
		"machines": machines.size(),
		"flavors": flavors.size(),
	}
