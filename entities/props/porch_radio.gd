class_name PorchRadio
extends InteractableBase
## Физическое ретро-радио на веранде: [E] вкл/выкл, [R] следующая волна.
##
## Звук полностью процедурный (AudioStreamGenerator): никаких внешних .ogg в
## репозитории. Три «волны» — три разных синтезатора:
##   0 «Горная волна»   — мягкий пентатонический перебор + дрон,
##   1 «Старое радио»    — тёплый вальс + виниловый треск,
##   2 «Вечерний эфир»   — горный эмбиент + редкие колокольчики.
## При включении и смене канала — 0.4 с радиопомех.
##
## Источник правды — WorldState.radio. Радио подписано на EventBus.radio_changed
## и дополнительно сверяет состояние с WorldState каждый кадр: так оно
## подхватывает и загрузку сейва (from_dict не эмитит сигналов).
##
## В --headless и на Dummy-драйвере звука аудио-ветка просто не включается:
## ни ошибок, ни спама в консоль.

const TRACK_NAMES: Array[String] = ["Горная волна", "Старое радио", "Вечерний эфир"]
const TRACK_COUNT := 3

const MIX_RATE := 22050.0
const BUFFER_LENGTH := 0.25
## Длительность радиопомех при включении/переключении, сек.
const TUNING_NOISE_TIME := 0.4

const LAMP_ON_GREEN := Color(0.42, 1.0, 0.52)
const LAMP_ON_AMBER := Color(1.0, 0.68, 0.28)
const LAMP_OFF := Color(0.22, 0.2, 0.16)

# --- пентатоника (канал 0) ---
const PENTATONIC_STEPS: Array[int] = [0, 2, 4, 7, 9]
const PENTATONIC_PATTERN: Array[int] = [0, 2, 4, 2, 3, 1, 4, 2]
const PENTATONIC_BASE_FREQ := 220.0
# --- вальс (канал 1) ---
const WALTZ_CHORDS: Array = [
	[220.0, 261.63, 329.63],
	[196.0, 246.94, 293.66],
	[174.61, 220.0, 261.63],
	[196.0, 246.94, 311.13],
]

@onready var audio_player: AudioStreamPlayer3D = $AudioStreamPlayer3D

var _playback: AudioStreamGeneratorPlayback = null
var _audio_available := false
var _lamp: MeshInstance3D = null
var _lamp_material: StandardMaterial3D = null
var _lamp_pulse := 0.0

var _on := false
var _track := 0

var _synth_time := 0.0
var _noise_time := 0.0
var _noise_lp := 0.0
var _note_timer := 0.0
var _note_age := 0.0
var _note_index := 0
var _note_freq := PENTATONIC_BASE_FREQ
var _beat_timer := 0.0
var _beat_age := 0.0
var _beat_index := 0
var _crackle := 0.0
var _bell_timer := 0.0
var _bell_age := 10.0


func _ready() -> void:
	super._ready()
	_build_body()
	_lamp_material = _duplicate_lamp_material()
	_setup_audio()
	EventBus.radio_changed.connect(_on_radio_changed)
	_apply_state(bool(WorldState.radio.get("on", false)), int(WorldState.radio.get("track_index", 0)), true)


func _process(delta: float) -> void:
	_detect_external_change()
	_animate_lamp(delta)
	if not _on or _playback == null:
		return
	_fill_audio_buffer()


# ---------------------------------------------------------------------------
# Взаимодействие
# ---------------------------------------------------------------------------

func get_prompt(_player: Node) -> String:
	return "[E] Выключить радио" if _on else "[E] Включить радио"


func get_alt_prompt(_player: Node) -> String:
	return "[R] Волна: %s" % TRACK_NAMES[clampi(_track, 0, TRACK_NAMES.size() - 1)]


func interact(_player: Node) -> void:
	WorldState.apply_intent({"action": "toggle_radio"})


func alt_interact(_player: Node) -> void:
	WorldState.apply_intent({"action": "next_radio_track", "track_count": TRACK_COUNT})


# ---------------------------------------------------------------------------
# Корпус
# ---------------------------------------------------------------------------

## Готовая модель ретро-приёмника из KvassModels (основание на y = 0).
## Индикатор живёт отдельным узлом IndicatorMesh со своим материалом —
## переносим его в корень, чтобы у него был прямой путь $Lamp.
func _build_body() -> void:
	var body := KvassModels.build_retro_radio()
	body.name = "Body"
	add_child(body)

	var indicator := body.get_node_or_null("IndicatorMesh") as MeshInstance3D
	if indicator == null:
		return
	indicator.reparent(self, false)
	indicator.name = "Lamp"
	_lamp = indicator


# ---------------------------------------------------------------------------
# Синхронизация с миром
# ---------------------------------------------------------------------------

func _on_radio_changed(is_on: bool, track_index: int) -> void:
	_apply_state(is_on, track_index, true)


## Дешёвая сверка: ловит загрузку сейва (WorldState.from_dict не шлёт сигналов).
func _detect_external_change() -> void:
	var world_on := bool(WorldState.radio.get("on", false))
	var world_track := int(WorldState.radio.get("track_index", 0))
	if world_on != _on or world_track != _track:
		_apply_state(world_on, world_track, true)


func _apply_state(is_on: bool, track_index: int, retune: bool) -> void:
	var was_on := _on
	var track_changed := track_index != _track
	_on = is_on
	_track = clampi(track_index, 0, TRACK_COUNT - 1)

	if _on:
		if not was_on or _playback == null:
			_start_audio()
		if retune or not was_on or track_changed:
			_noise_time = TUNING_NOISE_TIME
			_note_timer = 0.0
			_note_age = 0.0
			_beat_timer = 0.0
			_beat_age = 0.0
			_bell_timer = 0.0
			_bell_age = 10.0
	else:
		_stop_audio()

	_update_lamp_color()


# ---------------------------------------------------------------------------
# Аудио
# ---------------------------------------------------------------------------

func _setup_audio() -> void:
	audio_player.unit_size = 4.0
	audio_player.max_distance = 24.0
	audio_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE

	# headless или отсутствие устройства вывода — тихо живём без звука.
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name().to_lower() == "dummy":
		_audio_available = false
		return

	var generator := AudioStreamGenerator.new()
	generator.mix_rate = MIX_RATE
	generator.buffer_length = BUFFER_LENGTH
	audio_player.stream = generator
	_audio_available = true


func _start_audio() -> void:
	if not _audio_available:
		return
	audio_player.play()
	var playback := audio_player.get_stream_playback()
	_playback = playback as AudioStreamGeneratorPlayback
	if _playback == null:
		# Драйвер не дал генератор — работаем молча, без ошибок в консоль.
		_audio_available = false
		audio_player.stop()


func _stop_audio() -> void:
	_playback = null
	if audio_player.playing:
		audio_player.stop()


func _fill_audio_buffer() -> void:
	var frames := _playback.get_frames_available()
	if frames <= 0:
		return
	var buffer := PackedVector2Array()
	buffer.resize(frames)
	var step := 1.0 / MIX_RATE
	for i in range(frames):
		var value := _sample(step)
		buffer[i] = Vector2(value, value)
	_playback.push_buffer(buffer)


func _sample(delta: float) -> float:
	_synth_time += delta
	var t := _synth_time
	var value := 0.0

	if _noise_time > 0.0:
		_noise_time -= delta
		var noise := randf_range(-1.0, 1.0)
		_noise_lp += (noise - _noise_lp) * 0.22
		value += _noise_lp * 0.3 * clampf(_noise_time / TUNING_NOISE_TIME, 0.0, 1.0)

	match _track:
		1:
			value += _sample_waltz(t, delta)
		2:
			value += _sample_ambient(t, delta)
		_:
			value += _sample_pentatonic(t, delta)

	return clampf(value, -0.95, 0.95)


func _sample_pentatonic(t: float, delta: float) -> float:
	_note_timer -= delta
	_note_age += delta
	if _note_timer <= 0.0:
		_note_timer += 0.42
		_note_age = 0.0
		_note_index = (_note_index + 1) % PENTATONIC_PATTERN.size()
		var step: int = PENTATONIC_STEPS[PENTATONIC_PATTERN[_note_index]]
		var octave := 2.0 if _note_index >= 6 else 1.0
		_note_freq = PENTATONIC_BASE_FREQ * pow(2.0, float(step) / 12.0) * octave

	var envelope := exp(-_note_age * 3.0) * clampf(_note_age * 40.0, 0.0, 1.0)
	var tone := sin(TAU * _note_freq * t) * 0.55 + sin(TAU * _note_freq * 2.0 * t) * 0.12
	var drone := sin(TAU * 110.0 * t) * 0.05 + sin(TAU * 165.0 * t) * 0.02
	return (tone * envelope + drone) * 0.55


func _sample_waltz(t: float, delta: float) -> float:
	_beat_timer -= delta
	_beat_age += delta
	if _beat_timer <= 0.0:
		_beat_timer += 0.5
		_beat_age = 0.0
		_beat_index = (_beat_index + 1) % 12

	var bar := _beat_index / 3
	var beat := _beat_index % 3
	var chord: Array = WALTZ_CHORDS[bar % WALTZ_CHORDS.size()]
	var value := 0.0
	if beat == 0:
		value += sin(TAU * float(chord[0]) * t) * 0.5
		value += sin(TAU * float(chord[0]) * 2.0 * t) * 0.12
	else:
		for freq in chord:
			value += sin(TAU * float(freq) * 2.0 * t) * 0.13
	value *= exp(-_beat_age * 3.2) * 0.5

	# Виниловый треск — редкие импульсы, гаснут экспоненциально.
	if randf() < 0.0006:
		_crackle = randf_range(-1.0, 1.0)
	_crackle *= 0.94
	return value + _crackle * 0.08


func _sample_ambient(t: float, delta: float) -> float:
	_bell_timer -= delta
	_bell_age += delta
	if _bell_timer <= 0.0:
		_bell_timer += 3.6
		_bell_age = 0.0

	var drone := sin(TAU * 98.0 * t + sin(t * 0.31) * 1.2) * 0.2
	drone += sin(TAU * 146.83 * t + sin(t * 0.19) * 1.6) * 0.11
	drone += sin(TAU * 196.0 * t) * 0.05
	var bell := sin(TAU * 1174.66 * _bell_age) * exp(-_bell_age * 1.5) * 0.1
	return (drone + bell) * 0.5


# ---------------------------------------------------------------------------
# Лампочка-индикатор
# ---------------------------------------------------------------------------

func _update_lamp_color() -> void:
	if _lamp_material == null:
		return
	# У IndicatorMesh свой StandardMaterial3D: гасим/зажигаем настоящую эмиссию.
	_lamp_material.emission_enabled = _on
	if not _on:
		_lamp_material.albedo_color = LAMP_OFF
		_lamp_material.emission_energy_multiplier = 0.0
		return
	var glow := LAMP_ON_AMBER if _track == 1 else LAMP_ON_GREEN
	_lamp_material.albedo_color = glow
	_lamp_material.emission = glow
	_lamp_material.emission_energy_multiplier = 2.2


func _animate_lamp(delta: float) -> void:
	if _lamp_material == null or not _on:
		return
	_lamp_pulse = fmod(_lamp_pulse + delta * 2.2, TAU)
	_lamp_material.emission_energy_multiplier = 2.2 + sin(_lamp_pulse) * 0.35


func _duplicate_lamp_material() -> StandardMaterial3D:
	if _lamp == null or _lamp.mesh == null:
		return null
	var source := _lamp.mesh.surface_get_material(0)
	if source == null:
		return null
	var material := source.duplicate() as StandardMaterial3D
	_lamp.material_override = material
	return material
