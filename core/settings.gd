extends Node
## Пользовательские настройки (autoload `Settings`): громкость, чувствительность
## мыши и оконный режим. Живут в user://settings.cfg рядом с пресетом графики:
## при сохранении чужие секции файла не трогаем.

const SETTINGS_PATH := "user://settings.cfg"
const SECTION_AUDIO := "audio"
const SECTION_INPUT := "input"
const SECTION_VIDEO := "video"
const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"
const SENS_MIN := 0.2
const SENS_MAX := 3.0
## Громкость ниже порога — полная тишина (0 дБ = 1.0).
const MUTE_EPSILON := 0.001
## Имена узлов музыки/эмбиента (valley_audio, location_audio): остальные плееры — SFX.
## shortcut: аудио-шины расставляются по именам узлов; при добавлении новых
## звуковых систем лучше явно задавать bus в их коде.
const MUSIC_PLAYER_NAMES: Array[String] = ["StreamPlayer", "AirPlayer", "RainPlayer", "InanimatePlayer"]

var master_volume := 1.0
var music_volume := 1.0
var sfx_volume := 1.0
var mouse_sensitivity := 1.0
var fullscreen := true


func _ready() -> void:
	_load()
	apply_audio()
	if DisplayServer.get_name() != "headless":
		apply_window_mode()


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	master_volume = clampf(float(cfg.get_value(SECTION_AUDIO, "master", master_volume)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value(SECTION_AUDIO, "music", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value(SECTION_AUDIO, "sfx", sfx_volume)), 0.0, 1.0)
	mouse_sensitivity = clampf(float(cfg.get_value(SECTION_INPUT, "mouse_sensitivity", mouse_sensitivity)), SENS_MIN, SENS_MAX)
	fullscreen = bool(cfg.get_value(SECTION_VIDEO, "fullscreen", fullscreen))


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value(SECTION_AUDIO, "master", master_volume)
	cfg.set_value(SECTION_AUDIO, "music", music_volume)
	cfg.set_value(SECTION_AUDIO, "sfx", sfx_volume)
	cfg.set_value(SECTION_INPUT, "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value(SECTION_VIDEO, "fullscreen", fullscreen)
	var err := cfg.save(SETTINGS_PATH)
	if err != OK:
		push_error("Settings: не удалось сохранить %s (ошибка %d)" % [SETTINGS_PATH, err])


func get_volume(kind: String) -> float:
	match kind:
		"master":
			return master_volume
		"music":
			return music_volume
		_:
			return sfx_volume


func set_volume(kind: String, value: float, persist: bool = true) -> void:
	var clamped := clampf(value, 0.0, 1.0)
	match kind:
		"master":
			master_volume = clamped
		"music":
			music_volume = clamped
		_:
			sfx_volume = clamped
	apply_audio()
	if persist:
		save()


func set_mouse_sensitivity(value: float, persist: bool = true) -> void:
	mouse_sensitivity = clampf(value, SENS_MIN, SENS_MAX)
	if persist:
		save()


func is_fullscreen() -> bool:
	return fullscreen


func set_fullscreen(enabled: bool, persist: bool = true) -> void:
	fullscreen = enabled
	apply_window_mode()
	if persist:
		save()


func toggle_fullscreen() -> bool:
	set_fullscreen(not fullscreen)
	return fullscreen


func apply_window_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	)


func apply_audio() -> void:
	_ensure_buses()
	_set_bus_volume("Master", master_volume)
	_set_bus_volume(BUS_MUSIC, music_volume)
	_set_bus_volume(BUS_SFX, sfx_volume)
	_route_players()


func _ensure_buses() -> void:
	for bus_name in [BUS_MUSIC, BUS_SFX]:
		if AudioServer.get_bus_index(bus_name) != -1:
			continue
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")


func _set_bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, linear <= MUTE_EPSILON)
	AudioServer.set_bus_volume_db(idx, linear_to_db(clampf(linear, MUTE_EPSILON, 1.0)))


## Разложить уже созданные плееры по шинам Music/SFX (трогаем только те, что
## ещё сидят на Master). Новые плееры остаются на Master — он тоже регулируется.
func _route_players() -> void:
	if not is_inside_tree():
		return
	if AudioServer.get_bus_index(BUS_SFX) == -1 or AudioServer.get_bus_index(BUS_MUSIC) == -1:
		return
	for type_name in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for node in get_tree().root.find_children("*", type_name, true, false):
			if node.has_meta("ux_bus_routed"):
				continue
			if String(node.get("bus")) != "Master":
				continue
			node.set("bus", BUS_MUSIC if _is_music_player(node) else BUS_SFX)
			node.set_meta("ux_bus_routed", true)


func _is_music_player(node: Node) -> bool:
	if MUSIC_PLAYER_NAMES.has(String(node.name)):
		return true
	var parent := node.get_parent()
	for _i in 2:
		if parent == null:
			break
		if String(parent.name).to_lower().contains("radio"):
			return true
		parent = parent.get_parent()
	return false
