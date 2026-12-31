extends RefCounted
## Кат-сцена «Открытие лесопилки»: один раз после выплаты 50 000 ₽ — ворота
## открывает sawmill_unlocked (act2_done тоже считается: старые сейвы).
## Три плана: дорога на запад к тоннелю -> разобранный завал в проёме -> двор
## лесопилки. Флаг sawmill_intro_done ставится в конце сцены (включая пропуск
## по Esc/Space — CutscenePlayer и тогда зовёт on_done). В headless play()
## завершается синхронно.

const StoryScript := preload("res://core/story.gd")
const CutscenePlayerScript := preload("res://ui/cutscene_player.gd")

const ROAD_Z := 59.0
const PORTAL_X := -70.0
## Флаг в WorldState.quest_flags: сцена показана.
const FLAG_INTRO_DONE := "sawmill_intro_done"


## Играть ли сцену: 50 000 ₽ выплачены (ворота лесопилки открыты), а сцена
## ещё не была.
static func should_play() -> bool:
	var open := bool(WorldState.quest_flags.get(StoryScript.FLAG_SAWMILL_UNLOCKED, false)) \
		or bool(WorldState.quest_flags.get(StoryScript.FLAG_ACT2_DONE, false))
	return open and not bool(WorldState.quest_flags.get(FLAG_INTRO_DONE, false))


## Проигрывает сцену на переданной камере (она должна быть в дереве; плеер
## удаляет её по окончании). По завершении ставит sawmill_intro_done.
static func play(camera: Camera3D, on_done: Callable = Callable()) -> void:
	var finish := func() -> void:
		WorldState.quest_flags[FLAG_INTRO_DONE] = true
		if camera != null and is_instance_valid(camera):
			camera.queue_free()
		if on_done.is_valid():
			on_done.call()
	if camera == null or not camera.is_inside_tree():
		finish.call()
		return
	var player: Node = CutscenePlayerScript.new()
	camera.get_tree().root.add_child(player)
	player.play_sequence(camera, _shots(), finish)


## Три плана, всего ~10 секунд (Q24: 5–15 с).
static func _shots() -> Array[Dictionary]:
	return [
		# 1. Из долины по дороге на запад, к тоннелю.
		{
			"from": Vector3(-26.0, 3.0, 56.5), "to": Vector3(-56.0, 2.4, ROAD_Z),
			"look_from": Vector3(PORTAL_X, 1.8, ROAD_Z),
			"look_to": Vector3(PORTAL_X - 14.0, 1.9, ROAD_Z),
			"duration": 3.0,
			"caption": "Дорога на запад\nТоннель к лесопилке",
		},
		# 2. Проём: завал разобран, проезд свободен.
		{
			"from": Vector3(-58.0, 2.3, 55.4), "to": Vector3(-65.5, 1.9, ROAD_Z),
			"look_from": Vector3(PORTAL_X - 3.0, 1.6, ROAD_Z),
			"look_to": Vector3(-96.0, 1.6, ROAD_Z),
			"duration": 3.0,
			"caption": "Завал разобран\nПроезд открыт",
		},
		# 3. Двор лесопилки: пилорама, штабель и старый грузовик.
		{
			"from": Vector3(-148.0, 7.0, 42.0), "to": Vector3(-176.0, 4.2, 47.0),
			"look_from": Vector3(-190.0, 1.4, 59.0),
			"look_to": Vector3(-198.0, 1.6, 59.0),
			"duration": 4.0,
			"caption": "Лесопилка\nДоски, фургон и большой оборот",
		},
	]
