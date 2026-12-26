extends Node
## Хранилище 2D-этикеток (autoload `LabelStore`).
## PNG лежат в `user://labels/<label_id>.png`; в сейве — только id и путь.
## Кэш ImageTexture живёт здесь, чтобы бутылки и холст использовали один и тот же объект.

const LABEL_DIR := "user://labels"
const DEFAULT_LABEL_ID := "default_label"
const LABEL_EXTENSION := ".png"

## label_id -> ImageTexture
var _texture_cache: Dictionary = {}


func _ready() -> void:
	ensure_dir()


func ensure_dir() -> bool:
	if DirAccess.dir_exists_absolute(LABEL_DIR):
		return true
	var err := DirAccess.make_dir_recursive_absolute(LABEL_DIR)
	if err != OK:
		push_error("LabelStore: не удалось создать %s (ошибка %d)" % [LABEL_DIR, err])
		return false
	return true


func path_for(label_id: String) -> String:
	return LABEL_DIR.path_join(label_id + LABEL_EXTENSION)


## Сохраняет картинку этикетки. Возвращает user:// путь или "" при ошибке.
func save_label(label_id: String, image: Image) -> String:
	if image == null:
		push_error("LabelStore: save_label получил null Image")
		return ""
	if not Ids.is_valid_id(label_id):
		push_error("LabelStore: некорректный label_id '%s'" % label_id)
		return ""
	if not ensure_dir():
		return ""

	var path := path_for(label_id)
	var err := image.save_png(path)
	if err != OK:
		push_error("LabelStore: не удалось записать %s (ошибка %d)" % [path, err])
		return ""

	_texture_cache.erase(label_id)
	if EventBus:
		EventBus.label_saved.emit(label_id)
	return path


## Читает PNG с диска. null, если файла нет.
func load_image(label_id: String) -> Image:
	var path := path_for(label_id)
	if not FileAccess.file_exists(path):
		return null
	# В Godot 4 у Image нет load_png(): формат определяет метод load().
	var image := Image.new()
	var err: int = image.load(path)
	if err != OK:
		push_error("LabelStore: не удалось прочитать %s (ошибка %d)" % [path, err])
		return null
	return image


## Текстура для 3D-этикетки. Кэшируется; при save_label кэш инвалидируется.
func get_texture(label_id: String) -> ImageTexture:
	if _texture_cache.has(label_id):
		var cached: ImageTexture = _texture_cache[label_id]
		if cached != null:
			return cached
		_texture_cache.erase(label_id)

	var image := load_image(label_id)
	if image == null:
		return null
	var texture := ImageTexture.create_from_image(image)
	_texture_cache[label_id] = texture
	return texture


func exists(label_id: String) -> bool:
	return FileAccess.file_exists(path_for(label_id))


func get_default_label_id() -> String:
	return DEFAULT_LABEL_ID


func delete_label(label_id: String) -> bool:
	_texture_cache.erase(label_id)
	var path := path_for(label_id)
	if not FileAccess.file_exists(path):
		return false
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK


func clear_cache() -> void:
	_texture_cache.clear()
