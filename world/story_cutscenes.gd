extends Node
## Кат-сцены этапов долга (один раз на этап, 5–9 с, пропуск Esc/Space):
##   50 000 ₽ (act2_done)   — «Открытие лесопилки» (world/sawmill/sawmill_intro.gd);
##   250 000 ₽ (act3_done)  — «Половина пути»: двор и лесопилка;
##   500 000 ₽ (act4_done)  — «Полмиллиона»: дорога в город и лавка города;
##   1 000 000 ₽            — «Долг закрыт» + финал с другом (ui/ending_ui.gd).
## Слушает state_changed (Story.advance_act_if_ready эмитит флаг акта) и
## game_loaded (старые сейвы, где флаг уже стоит). В headless сцена не идёт —
## флаг этапа просто ставится.

const CutscenePlayerScript := preload("res://ui/cutscene_player.gd")

const STAGES := [
	{
		"flag": "act3_done",
		"done": "cutscene_250k_done",
		"shots": [
			{
				"from": Vector3(-16.0, 4.2, 20.0), "to": Vector3(-6.0, 7.5, 24.0),
				"look_from": Vector3(0.0, 1.5, 2.0), "look_to": Vector3(4.0, 1.5, 0.0),
				"duration": 3.6,
				"caption": "Половина пути\nДолг: 250 000 ₽ из 1 000 000",
			},
			{
				"from": Vector3(-40.0, 6.5, 45.0), "to": Vector3(-64.0, 4.0, 56.0),
				"look_from": Vector3(-120.0, 2.0, 59.0), "look_to": Vector3(-150.0, 1.8, 59.0),
				"duration": 3.6,
				"caption": "Лесопилка работает\nДоски, фургон и экспорт",
			},
		],
	},
	{
		"flag": "act4_done",
		"done": "cutscene_500k_done",
		"shots": [
			{
				"from": Vector3(40.0, 3.2, 57.0), "to": Vector3(72.0, 3.0, 59.0),
				"look_from": Vector3(90.0, 2.0, 59.0), "look_to": Vector3(160.0, 2.0, 59.0),
				"duration": 3.6,
				"caption": "Полмиллиона позади\nДорога в город открыта",
			},
			{
				"from": Vector3(132.0, 4.0, 48.0), "to": Vector3(170.0, 3.4, 53.0),
				"look_from": Vector3(150.0, 1.5, 59.0), "look_to": Vector3(200.0, 1.5, 59.0),
				"duration": 3.6,
				"caption": "Лавка города и магазин товаров\nЗаказы, тиры станков, конвейер",
			},
		],
	},
]

var _playing := false


func _ready() -> void:
	add_to_group("story_cutscenes")
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(_maybe_play)
	_maybe_play.call_deferred()


func _on_state_changed(_topic: String) -> void:
	_maybe_play.call_deferred()


## Публичная: запустить недостающую кат-сцену этапа, если он уже достигнут.
func _maybe_play() -> void:
	if _playing or not is_inside_tree():
		return
	for stage: Dictionary in STAGES:
		if not bool(WorldState.quest_flags.get(String(stage["flag"]), false)):
			continue
		if bool(WorldState.quest_flags.get(String(stage["done"]), false)):
			continue
		_start(stage)
		return


func _start(stage: Dictionary) -> void:
	var done_flag := String(stage["done"])
	_playing = true
	var host := get_parent() as Node3D
	if host == null:
		_finish(null, done_flag)
		return
	var camera := Camera3D.new()
	camera.name = "StageCutsceneCamera"
	camera.fov = 58.0
	host.add_child(camera)
	var player: Node = CutscenePlayerScript.new()
	get_tree().root.add_child(player)
	var shots: Array[Dictionary] = []
	for raw in stage["shots"]:
		shots.append(raw as Dictionary)
	player.play_sequence(camera, shots, _finish.bind(camera, done_flag))


func _finish(camera: Variant, done_flag: String) -> void:
	WorldState.quest_flags[done_flag] = true
	if camera != null and camera is Node and is_instance_valid(camera):
		(camera as Node).queue_free()
	_playing = false
	_maybe_play.call_deferred()
