extends Node
## Журнал событий игры (autoload `Journal`, открывается по Enter): все
## уведомления, письма, цели и диалоги подряд.
##
## Хранилище — `WorldState.journal` (массив {kind, text, day, time}), поэтому
## журнал уезжает в JSON-сейв без отдельного поля. Здесь только запись и
## подписка на шину: notification → "notice" (письма кредитора и прочие вести
## приходят им же), quest_updated → "goal"; диалоги (DialogUi) и кат-сцены
## (CutscenePlayer) зовут Journal.add() сами. Повтор подряд в тот же день не
## дублируется (например, два одинаковых тоста подряд).

const KIND_NOTICE := "notice"
const KIND_GOAL := "goal"
const KIND_DIALOG := "dialog"
const KIND_SCENE := "scene"


func _ready() -> void:
	EventBus.notification.connect(_on_notification)
	EventBus.quest_updated.connect(_on_quest_updated)


func _on_notification(text: String) -> void:
	add(KIND_NOTICE, text)


func _on_quest_updated(_step_id: String, text: String) -> void:
	if text.is_empty():
		return
	add(KIND_GOAL, "Цель: %s" % text)


## Добавить запись в журнал. Пустой текст игнорируется.
func add(kind: String, text: String) -> void:
	var clean := text.strip_edges()
	if clean.is_empty():
		return
	var world := get_node_or_null("/root/WorldState")
	if world == null:
		return
	var entries: Array = world.get("journal")
	var day := int(world.get("day"))
	var time_of_day := float(world.get("time_of_day"))
	if not entries.is_empty():
		var last: Dictionary = entries[entries.size() - 1]
		if String(last.get("kind", "")) == kind and String(last.get("text", "")) == clean \
				and int(last.get("day", 0)) == day:
			return
	entries.append({
		"kind": kind,
		"text": clean,
		"day": day,
		"time": time_of_day,
	})
	var limit := 400
	while entries.size() > limit:
		entries.pop_front()


## Все записи журнала (ссылка на массив WorldState.journal, хронологический порядок).
func entries() -> Array:
	var world := get_node_or_null("/root/WorldState")
	if world == null:
		return []
	var list: Array = world.get("journal")
	return list
