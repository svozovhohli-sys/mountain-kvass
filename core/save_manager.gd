extends Node
## Сохранения (autoload `SaveManager`).
## `user://saves/slot_<n>.json`, версионированный JSON, атомарная запись через .tmp + rename.

const CURRENT_VERSION: int = 1
const SAVE_DIR := "user://saves"
const SLOT_PREFIX := "slot_"
const SLOT_EXTENSION := ".json"
const TMP_SUFFIX := ".tmp"

## Миграции: version -> Callable(data: Dictionary) -> Dictionary (обязан поднять version).
const MIGRATIONS: Dictionary = {}

## Физический мир (пропы, руки, кузова) живёт в сцене, а не в WorldState,
## поэтому SaveManager добавляет его отдельной секцией поверх чистого сейва
## состояния: {"props": [...], "handcart": {...}, "truck": {...},
## "crates": [...], "carried": {...}}. Старые сейвы секции не имеют — тогда
## текущее содержимое мира не трогаем (обратная совместимость).
const PHYS_WORLD_KEY := "phys_world"

## Группы, по которым ищем физическое содержимое мира.
const PROP_GROUP := "phys_prop"
const CRATE_GROUP := "carry_crate"
const HANDCART_GROUP := "handcart"
const TRUCK_GROUP := "pickup_truck"
const PLAYER_GROUP := "player"
## Группы, которые узел ставит сам в _ready() — в сейв их не пишем.
const AUTO_GROUPS: Array[String] = ["phys_prop", "interactable"]
## Слой мира: коллайдеры пропов, ящика и террейна (см. PhysProp.PHYS_LAYER).
const PHYS_LAYER := 1

## Физический предмет мира. Скрипт грузим лениво, а не через preload: autoload
## SaveManager компилируется раньше class_name-кэша (headless --script), а сам
## PhysProp ссылается на автолоады — ленивый load избавляет от ошибок компиляции
## на старте.
const PHYS_PROP_PATH := "res://entities/physics/phys_prop.gd"
var _phys_prop_script: Script = null


func ensure_dir() -> bool:
	if DirAccess.dir_exists_absolute(SAVE_DIR):
		return true
	var err := DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	if err != OK:
		push_error("SaveManager: не удалось создать %s (ошибка %d)" % [SAVE_DIR, err])
		return false
	return true


func slot_path(slot: int = 1) -> String:
	return SAVE_DIR.path_join("%s%d%s" % [SLOT_PREFIX, slot, SLOT_EXTENSION])


func slot_exists(slot: int = 1) -> bool:
	return FileAccess.file_exists(slot_path(slot))


func save_slot(slot: int = 1) -> bool:
	if not ensure_dir():
		return false

	var data: Dictionary = WorldState.to_dict()
	data["version"] = CURRENT_VERSION
	data["saved_at"] = Time.get_datetime_string_from_system(true)
	data["slot"] = slot
	# Физический мир сцены: пропы, содержимое тачки/пикапа/ящика и предмет в
	# руках. Секцию не пишем, если сцены игры сейчас нет вовсе (headless-тесты
	# состояния), — тогда загрузка старый мир не тронет.
	var phys_world := _capture_phys_world()
	if not phys_world.is_empty():
		data[PHYS_WORLD_KEY] = phys_world

	var final_path := slot_path(slot)
	var tmp_path := final_path + TMP_SUFFIX

	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: не удалось открыть %s (ошибка %d)" % [tmp_path, FileAccess.get_open_error()])
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		push_error("SaveManager: ошибка записи %s (ошибка %d)" % [tmp_path, write_error])
		return false

	var final_abs := ProjectSettings.globalize_path(final_path)
	var tmp_abs := ProjectSettings.globalize_path(tmp_path)
	var err := DirAccess.rename_absolute(tmp_abs, final_abs)
	if err != OK:
		# Windows не всегда переименовывает поверх существующего файла — тогда удаляем старый.
		if FileAccess.file_exists(final_path):
			DirAccess.remove_absolute(final_abs)
			err = DirAccess.rename_absolute(tmp_abs, final_abs)
	if err != OK:
		push_error("SaveManager: не удалось переименовать %s -> %s (ошибка %d)" % [tmp_abs, final_abs, err])
		return false

	if EventBus:
		EventBus.notification.emit("Сохранено (слот %d)" % slot)
	return true


func load_slot(slot: int = 1) -> bool:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		push_warning("SaveManager: слот %d пуст" % slot)
		return false

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("SaveManager: не удалось открыть %s (ошибка %d)" % [path, FileAccess.get_open_error()])
		return false
	var text := file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_error("SaveManager: битый JSON в %s" % path)
		return false

	var data: Dictionary = parsed
	var version := int(data.get("version", 0))
	if version > CURRENT_VERSION:
		push_error("SaveManager: сейв версии %d новее поддерживаемой %d" % [version, CURRENT_VERSION])
		return false

	data = _migrate(data, version)
	if data.is_empty():
		return false

	# Снимок физического мира до from_dict: состояние мира сбрасывается, а секцию
	# сцены применяем уже к живому дереву. Старый сейв без неё — мир не трогаем.
	var phys_world: Variant = null
	if data.get(PHYS_WORLD_KEY) is Dictionary:
		phys_world = (data[PHYS_WORLD_KEY] as Dictionary).duplicate(true)

	if not WorldState.from_dict(data):
		push_error("SaveManager: WorldState.from_dict отклонил данные слота %d" % slot)
		return false

	if phys_world is Dictionary:
		_apply_phys_world(phys_world)

	if EventBus:
		EventBus.notification.emit("Загружено (слот %d)" % slot)
		EventBus.game_loaded.emit()
	return true


func delete_slot(slot: int = 1) -> bool:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return false
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK


# ---------------------------------------------------------------------------
# Физический мир: снимок и восстановление
# ---------------------------------------------------------------------------

## Собрать секцию "phys_world" из текущей сцены. Пустой словарь — сцены игры
## нет вовсе (чистый headless-прогон состояния): секцию в сейв не пишем.
func _capture_phys_world() -> Dictionary:
	var tree := get_tree()
	if tree == null:
		return {}

	var props: Array = []
	for node in tree.get_nodes_in_group(PROP_GROUP):
		if not (node is Node3D) or node.is_queued_for_deletion():
			continue
		# Ящик — отдельное тело со своим содержимым (секция "crates").
		if node.is_in_group(CRATE_GROUP):
			continue
		var raw_id: Variant = node.get("item_id")
		if not (raw_id is String) or String(raw_id).is_empty():
			continue
		var item_id := String(raw_id)
		props.append({
			"item_id": item_id,
			"pos": _vec3_to_array((node as Node3D).global_position),
			"rot": _vec3_to_array((node as Node3D).global_rotation),
			"groups": _saved_groups(node),
		})

	var crates: Array = []
	for node in tree.get_nodes_in_group(CRATE_GROUP):
		if not (node is Node3D) or node.is_queued_for_deletion():
			continue
		crates.append({
			"items": _string_array(node.get("items")),
			"pos": _vec3_to_array((node as Node3D).global_position),
		})

	var section := {"props": props, "crates": crates}

	var cart := tree.get_first_node_in_group(HANDCART_GROUP)
	if cart is Node3D:
		section["handcart"] = {
			"items": _string_array(cart.get("items")),
			"pos": _vec3_to_array((cart as Node3D).global_position),
			"rot": _vec3_to_array((cart as Node3D).global_rotation),
		}

	var truck := tree.get_first_node_in_group(TRUCK_GROUP)
	if truck is Node3D:
		section["truck"] = {
			"items": _string_array(truck.get("items")),
			"pos": _vec3_to_array((truck as Node3D).global_position),
			"rot": _vec3_to_array((truck as Node3D).global_rotation),
		}

	# Предмет в руках. Переносной ящик (world_object) сюда не попадает: он уже
	# сохранён в "crates" своим телом, а в руках — лишь его item_id.
	var carry := _find_carry(tree)
	if carry != null and bool(carry.call("is_carrying")):
		var held := String(carry.get("carried_item_id"))
		var meta: Variant = carry.get("carried_meta")
		var is_world_object := meta is Dictionary \
				and bool((meta as Dictionary).get("world_object", false))
		if not held.is_empty() and not is_world_object:
			section["carried"] = {"item_id": held}

	if props.is_empty() and crates.is_empty() and not section.has("handcart") \
			and not section.has("truck") and not section.has("carried"):
		return {}
	return section


## Применить снимок к текущему миру: старые пропы убираем, сохранённые спавним,
## кузова/ящик/руки приводим к сейву.
func _apply_phys_world(section: Dictionary) -> void:
	var tree := get_tree()
	if tree == null:
		return

	if section.get("props") is Array:
		_clear_phys_props(tree)
		_spawn_saved_props(tree, section["props"])

	if section.get("handcart") is Dictionary:
		_apply_container(tree.get_first_node_in_group(HANDCART_GROUP), section["handcart"])

	if section.get("truck") is Dictionary:
		_apply_container(tree.get_first_node_in_group(TRUCK_GROUP), section["truck"])

	_apply_crates(tree, section.get("crates", []))

	# Руки: предмет из сейва (или пусто). Переносной ящик уже возвращён в "crates".
	var carry := _find_carry(tree)
	if carry != null:
		var held := ""
		if section.get("carried") is Dictionary:
			held = String((section["carried"] as Dictionary).get("item_id", ""))
		_set_carried(carry, held)


## Убрать старые PhysProp мира. Ящик (CarryCrate) не трогаем — он живёт в "crates".
func _clear_phys_props(tree: SceneTree) -> void:
	for node in tree.get_nodes_in_group(PROP_GROUP):
		if node.is_queued_for_deletion() or node.is_in_group(CRATE_GROUP):
			continue
		node.queue_free()


## Заспавнить пропы из сейва с их item_id, позой и сохранёнными группами
## (например "stepan_starter_prop").
func _spawn_saved_props(tree: SceneTree, entries: Array) -> void:
	var parent := tree.current_scene
	if parent == null:
		parent = tree.root
	if parent == null:
		return
	var prop_script := _get_phys_prop_script()
	if prop_script == null:
		return

	for index in entries.size():
		var entry: Variant = entries[index]
		if not (entry is Dictionary):
			continue
		var item_id := String((entry as Dictionary).get("item_id", ""))
		if item_id.is_empty():
			continue
		var prop := prop_script.new() as Node3D
		if prop == null:
			continue
		# item_id задаём до add_child: модель строится в _ready().
		prop.set("item_id", item_id)
		prop.name = "PhysProp_%s_%d" % [item_id, index]
		parent.add_child(prop)
		prop.global_position = _array_to_vec3(entry.get("pos", null), prop.global_position)
		prop.global_rotation = _array_to_vec3(entry.get("rot", null), prop.global_rotation)
		var groups: Variant = entry.get("groups", [])
		if groups is Array:
			for group in groups:
				var group_name := String(group)
				if not group_name.is_empty():
					prop.add_to_group(group_name)


## Восстановить содержимое кузова тачки/пикапа и позу самого узла.
func _apply_container(node: Node, data: Dictionary) -> void:
	if node == null or not is_instance_valid(node):
		return
	_assign_items(node, data.get("items", []))
	if node is Node3D:
		var body := node as Node3D
		if data.has("pos"):
			body.global_position = _array_to_vec3(data["pos"], body.global_position)
		if data.has("rot"):
			body.global_rotation = _array_to_vec3(data["rot"], body.global_rotation)
	if node.has_method("_refresh_cargo"):
		node.call("_refresh_cargo")


## Восстановить содержимое и место переносных ящиков. Ящик, который держали в
## руках, снова ставится на землю: в сейве он хранится своим телом, не в руках.
func _apply_crates(tree: SceneTree, raw: Variant) -> void:
	if not (raw is Array):
		return
	var nodes: Array = []
	for node in tree.get_nodes_in_group(CRATE_GROUP):
		if node is Node3D and not node.is_queued_for_deletion():
			nodes.append(node)
	var entries: Array = raw
	for index in mini(nodes.size(), entries.size()):
		if not (entries[index] is Dictionary):
			continue
		_apply_crate(nodes[index], entries[index])


func _apply_crate(crate: Node, data: Dictionary) -> void:
	_assign_items(crate, data.get("items", []))
	if bool(crate.get("carried")):
		crate.set("carried", false)
		crate.set("_carrier", null)
		if crate is VisualInstance3D:
			(crate as VisualInstance3D).visible = true
		if crate is CollisionObject3D:
			(crate as CollisionObject3D).collision_layer = PHYS_LAYER
			(crate as CollisionObject3D).collision_mask = PHYS_LAYER
		if crate is RigidBody3D:
			(crate as RigidBody3D).freeze = false
	if crate is Node3D and data.has("pos"):
		var body := crate as Node3D
		body.global_position = _array_to_vec3(data["pos"], body.global_position)
	if crate.has_method("_refresh_contents"):
		crate.call("_refresh_contents")


## Привести руки к сейву: текущий предмет убираем без побочных эффектов (не
## выбрасываем в мир), затем берём сохранённый.
func _set_carried(carry: Node, item_id: String) -> void:
	if carry.has_method("consume_carried"):
		carry.call("consume_carried")
	if item_id.is_empty():
		return
	if carry.has_method("pick_up"):
		carry.call("pick_up", item_id)


# ---------------------------------------------------------------------------
# Хелперы физического мира
# ---------------------------------------------------------------------------

## Компонент рук игрока (как ItemAccess.get_carry, но без preload тяжёлых узлов).
func _find_carry(tree: SceneTree) -> Node:
	var player := tree.get_first_node_in_group(PLAYER_GROUP)
	if player == null:
		return null
	var direct := player.get_node_or_null("CarryComponent")
	if direct != null:
		return direct
	for child in player.get_children():
		if String(child.name) == "CarryComponent" or child.has_method("is_carrying"):
			return child
	return null


## Содержимое кузова: JSON хранит обычный Array, а поля items типизированы
## Array[String] — приводим, иначе присваивание отклоняется.
func _assign_items(node: Node, raw: Variant) -> void:
	var items: Array[String] = []
	if raw is Array:
		for value in raw:
			var text := String(value)
			if not text.is_empty():
				items.append(text)
	node.set("items", items)


## Скрипт PhysProp: ленивый load с кэшем (см. PHYS_PROP_PATH).
func _get_phys_prop_script() -> Script:
	if _phys_prop_script == null:
		_phys_prop_script = load(PHYS_PROP_PATH) as Script
	return _phys_prop_script


## Группы узла, которые не восстанавливаются автоматически в _ready().
func _saved_groups(node: Node) -> Array:
	var out: Array = []
	for group in node.get_groups():
		var group_name := String(group)
		if AUTO_GROUPS.has(group_name) or out.has(group_name):
			continue
		out.append(group_name)
	return out


func _string_array(raw: Variant) -> Array:
	var out: Array = []
	if raw is Array:
		for value in raw:
			var text := String(value)
			if not text.is_empty():
				out.append(text)
	return out


func _vec3_to_array(value: Vector3) -> Array:
	return [value.x, value.y, value.z]


func _array_to_vec3(raw: Variant, fallback: Vector3) -> Vector3:
	if raw is Array and (raw as Array).size() >= 3:
		var arr: Array = raw
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	if raw is Vector3:
		return raw
	return fallback


func _migrate(data: Dictionary, from_version: int) -> Dictionary:
	var version := from_version
	var current := data
	while version < CURRENT_VERSION:
		if not MIGRATIONS.has(version):
			push_error("SaveManager: нет миграции с версии %d" % version)
			return {}
		var migrator: Variant = MIGRATIONS[version]
		if not (migrator is Callable):
			push_error("SaveManager: миграция версии %d — не Callable" % version)
			return {}
		var migrated: Variant = (migrator as Callable).call(current)
		if not (migrated is Dictionary):
			push_error("SaveManager: миграция версии %d вернула не Dictionary" % version)
			return {}
		current = migrated
		var next_version := int(current.get("version", version + 1))
		if next_version <= version:
			current["version"] = version + 1
			next_version = version + 1
		version = next_version
	current["version"] = CURRENT_VERSION
	return current
