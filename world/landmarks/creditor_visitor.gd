extends InteractableBase
## Визит кредитора (Акт V): человек в городском пальте у почтового ящика.
## Появляется после постройки своей лавки; разговор раскрывает тайну тетради
## (страница 3/3), ставит `creditor_visit_done`, пишет сцену и страницу в журнал,
## выдаёт предмет `notebook_page_3` и проигрывает короткую сцену с камерой
## (в headless камера не создаётся — диалог и выдача идут синхронно).

const StoryQuestsScript := preload("res://core/story_quests.gd")
const ItemAccessScript := preload("res://core/item_access.gd")
const Phase2PropsScript := preload("res://assets/models/custom/phase2_props.gd")
const NODE_GROUP := "creditor_visitor"
const MINIGAME_LAYER_GROUP := "minigame_layer"
const PAGE_ID := "notebook_page_3"
const PAGE_FLAG := "notebook_page_3_given"

const TITLE := "Кредитор"
const LINES: Array[String] = [
	"Гость: «Ящик у вас перекошен».",
	"Ты: «Зато письма доходят».",
	"Гость: «Знаю. Я их писал».",
	"Гость: «Деньги вы переводите исправно. Я пришёл за квасом. И вернуть чужое».",
	"Гость: «Мой отец дал вашему деду ссуду под дом. Тот опоздал на год, а отец не взял ни копейки пени — только расписку».",
	"Гость: «На странице: „Долг отдан. Если внук придёт пустой — не жалейте его, дайте дело“».",
	"Гость: «Пугал я по работе. Читал ваши платежи — по собственному желанию. А кружку возьму за свои».",
	"Гость достаёт из кармана сложенный вчетверо лист: «Это последняя страница тетради. Держите — теперь она ваша по праву».",
]

var _dialog: MinigameBase = null
var _body: Node3D = null
var _scene_cam: Camera3D = null
var _scene_target := Vector3.ZERO
var _player_cam: Camera3D = null
var _tween: Tween = null


func _ready() -> void:
	super._ready()
	add_to_group(NODE_GROUP)
	_build_collider()
	_body = Phase2PropsScript.build_creditor()
	_body.name = "Body"
	add_child(_body)
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(_refresh)
	_refresh()


func _process(_delta: float) -> void:
	if _scene_cam != null and is_instance_valid(_scene_cam):
		_scene_cam.look_at(_scene_target, Vector3.UP)


func _build_collider() -> void:
	var shape := CylinderShape3D.new()
	shape.radius = 0.45
	shape.height = 1.85
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 0.925, 0.0)
	add_child(collision)


func _on_state_changed(_topic: String) -> void:
	_refresh()


func _refresh() -> void:
	visible = StoryQuestsScript.creditor_available()
	if not visible and _scene_cam != null:
		_end_camera_scene()


func get_prompt(_player: Node) -> String:
	if not StoryQuestsScript.creditor_available():
		return ""
	return "[E] Поговорить с человеком у ящика"


func interact(_player: Node) -> void:
	if _dialog != null or not StoryQuestsScript.creditor_available():
		return
	_journal("scene", "Кредитор у почтового ящика: «Я пришёл за квасом. И вернуть чужое». Он раскрыл тайну тетради: ссуду деду дал его отец, а на странице 3/3 — «Долг отдан. Если внук придёт пустой — не жалейте его, дайте дело».")
	var dialog := DialogUi.new()
	dialog.name = "CreditorDialog"
	dialog.finished.connect(_on_dialog_finished)
	dialog.cancelled.connect(_on_dialog_finished)
	_dialog = dialog
	var layer := get_tree().get_first_node_in_group(MINIGAME_LAYER_GROUP)
	if layer != null:
		layer.add_child(dialog)
	else:
		get_tree().root.add_child(dialog)
	dialog.open({"title": TITLE, "lines": LINES})
	StoryQuestsScript.complete_creditor_visit()
	_grant_page(_player)
	_play_camera_scene(_player)
	_refresh()


## Страница 3/3 — физический предмет: в руки/тачку/к пикапу рядом с ящиком.
func _grant_page(player_node: Node) -> void:
	if bool(WorldState.quest_flags.get(PAGE_FLAG, false)):
		return
	WorldState.quest_flags[PAGE_FLAG] = true
	var tree := get_tree()
	var origin := global_position + Vector3(0.0, 1.1, 0.0)
	if tree != null and ItemAccessScript.get_player(tree) != null:
		ItemAccessScript.give_near(tree, origin, PAGE_ID, 1, true)
	else:
		WorldState.apply_intent({"action": "add_item", "item_id": PAGE_ID, "qty": 1})
	_journal("notice", "Получена страница тетради 3/3 — последняя страница дедовой тетради.")


func _journal(kind: String, text: String) -> void:
	var j := get_node_or_null("/root/Journal")
	if j != null and j.has_method("add"):
		j.call("add", kind, text)


## Короткая сцена: камера плавно подъезжает к разговору у ящика и возвращается
## к игроку. В headless пропускается, чтобы тесты шли синхронно.
func _play_camera_scene(player_node: Node) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var player := player_node as Node3D
	if player == null:
		return
	_player_cam = player.get("camera") as Camera3D
	if _player_cam == null:
		return
	_end_camera_scene()
	_scene_cam = Camera3D.new()
	_scene_cam.name = "CreditorSceneCamera"
	_scene_cam.fov = 52.0
	_scene_cam.near = 0.05
	var host: Node = get_tree().current_scene
	if host == null:
		host = get_tree().root
	host.add_child(_scene_cam)
	_scene_target = global_position + Vector3(0.0, 1.3, 0.0)
	var outward := (global_position - player.global_position)
	outward.y = 0.0
	if outward.length() < 0.1:
		outward = Vector3(0.0, 0.0, 1.0)
	outward = outward.normalized()
	var side := outward.cross(Vector3.UP).normalized()
	var start := global_position + outward * 2.3 + side * 1.7 + Vector3(0.0, 2.05, 0.0)
	var finish := global_position + outward * 1.25 + side * 0.75 + Vector3(0.0, 1.55, 0.0)
	_scene_cam.position = start
	_scene_cam.look_at(_scene_target, Vector3.UP)
	_scene_cam.make_current()
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(_scene_cam, "position", finish, 3.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_interval(1.2)
	_tween.tween_callback(_end_camera_scene)


func _end_camera_scene() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if _scene_cam != null and is_instance_valid(_scene_cam):
		_scene_cam.queue_free()
	_scene_cam = null
	if _player_cam != null and is_instance_valid(_player_cam) and _player_cam.is_inside_tree():
		_player_cam.make_current()
	_player_cam = null


func _on_dialog_finished(_result: Variant = {}) -> void:
	if _dialog != null:
		if is_instance_valid(_dialog):
			_dialog.queue_free()
		_dialog = null
