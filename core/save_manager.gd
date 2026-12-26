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

	if not WorldState.from_dict(data):
		push_error("SaveManager: WorldState.from_dict отклонил данные слота %d" % slot)
		return false

	if EventBus:
		EventBus.notification.emit("Загружено (слот %d)" % slot)
		EventBus.game_loaded.emit()
	return true


func delete_slot(slot: int = 1) -> bool:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return false
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK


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
