extends RefCounted
## Кат-сцена «Дорога в город»: один раз после Акта I (act1_done), когда проём
## в тоннеле уже открыт. Три плана: долина -> дорога -> проём в сторону города.
## Флаг city_intro_done ставится в конце сцены (включая пропуск по Esc/Space:
## CutscenePlayer в этом случае тоже вызывает on_done) — повтор невозможен.
## В headless плеер вызывает on_done сразу, поэтому play() завершается синхронно.

const StoryScript := preload("res://core/story.gd")
const CutscenePlayerScript := preload("res://ui/cutscene_player.gd")

## ROAD_Z и портал x = 70 из ValleyBuilder / CityZone: дорога на z = 59,
## город начинается с x = 120.
const ROAD_Z := 59.0
const PORTAL_X := 70.0
const CITY_X := 120.0


## Играть ли сцену: Акт I закрыт, а сама сцена ещё не показана.
static func should_play() -> bool:
	return bool(WorldState.quest_flags.get(StoryScript.FLAG_ACT1_DONE, false)) \
		and not bool(WorldState.quest_flags.get(StoryScript.FLAG_CITY_INTRO_DONE, false))


## Проигрывает сцену на переданной камере (она должна быть в дереве; плеер
## удаляет её по окончании). По завершении ставит city_intro_done и зовёт on_done.
static func play(camera: Camera3D, on_done: Callable = Callable()) -> void:
	var finish := func() -> void:
		WorldState.quest_flags[StoryScript.FLAG_CITY_INTRO_DONE] = true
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


## Три плана, всего 11 секунд (Q24: 5–15 с).
static func _shots() -> Array[Dictionary]:
	var shots: Array[Dictionary] = [
		# 1. Из долины вдоль дороги на восток, к хребту.
		{
			"from": Vector3(-28.0, 3.2, 55.0), "to": Vector3(-12.0, 2.6, 58.0),
			"look_from": Vector3(30.0, 1.8, ROAD_Z), "look_to": Vector3(65.0, 1.9, ROAD_Z),
			"duration": 3.0,
			"caption": "Дорога в город\nНа восток, за перевал",
		},
		# 2. Пролёт по дороге к порталу x = 70.
		{
			"from": Vector3(-12.0, 2.6, 58.5), "to": Vector3(54.0, 2.2, ROAD_Z),
			"look_from": Vector3(65.0, 1.9, ROAD_Z), "look_to": Vector3(PORTAL_X, 1.8, ROAD_Z),
			"duration": 4.0,
			"caption": "Проём в хребте открыт\nПуть свободен",
		},
		# 3. Через проём в сторону города (x около 120).
		{
			"from": Vector3(54.0, 2.1, ROAD_Z), "to": Vector3(66.0, 1.9, ROAD_Z),
			"look_from": Vector3(CITY_X, 1.6, ROAD_Z), "look_to": Vector3(CITY_X + 20.0, 1.6, ROAD_Z),
			"duration": 4.0,
			"caption": "Город ждёт\nНовые покупатели и большие заказы",
		},
	]
	return shots
