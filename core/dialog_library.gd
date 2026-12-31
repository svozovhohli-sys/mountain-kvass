extends RefCounted
## Загрузчик JSON-сценариев диалогов: data/dialogs/<id>.json.
## Формат: { "start": "intro", "nodes": { "intro": { "lines": [ ... ],
## "choices": [ {"text": "...", "say": "...", "next": "...", "id": "..."} ],
## "next": "..." } } }. Строка реплики — либо строка (говорит NPC), либо
## {"speaker": "npc"|"player"|"narrator", "text": "..."}. Условия и эффекты
## остаются в GDScript NPC (выбор стартового узла, колбэки по result).

static var _cache: Dictionary = {}


static func load_script(script_id: String) -> Dictionary:
	if _cache.has(script_id):
		return _cache[script_id]
	var path := "res://data/dialogs/%s.json" % script_id
	if not FileAccess.file_exists(path):
		push_warning("DialogLibrary: нет сценария %s" % path)
		_cache[script_id] = {}
		return {}
	var raw := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("DialogLibrary: битый JSON %s" % path)
		_cache[script_id] = {}
		return {}
	var data: Dictionary = parsed
	if not data.has("start") and data.has("nodes"):
		var keys: Array = (data["nodes"] as Dictionary).keys()
		data["start"] = String(keys[0]) if not keys.is_empty() else ""
	_cache[script_id] = data
	return data


static func clear_cache() -> void:
	_cache.clear()
