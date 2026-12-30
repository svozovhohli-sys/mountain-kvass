extends Node
## Неодушевлённый процедурный звук локаций (docs/REVIVAL_PLAN.md, звук):
##   * долина/хутор — шелест флажков и гирлянд на ветру;
##   * город — редкий колокольный звон (парные гармоники с затуханием);
##   * лесопилка — пила (жужжащий пилорамный диск) и размеренные удары-стук.
## Всё синтезируется в AudioStreamGenerator в _process, как ValleyAudio; без
## файлов, без звуков живности. В headless/Dummy-драйвере плеер не создаётся.

const MIX_RATE := 22050.0
const BUFFER_LENGTH := 0.5
const MAX_FRAMES_PER_TICK := 2048
const VOLUME_DB := -20.0
const FADE_SECONDS := 1.2
const ZONE_FADE := 1.8

const CITY_X := 104.0
const SAWMILL_X := -112.0

# Колокол: основной тон ~494 Гц (си) и негармонические обертоны.
const BELL_F0 := 494.0
const BELL_RATIOS: Array[float] = [0.5, 1.0, 2.0, 2.4, 3.0, 4.2, 5.4]
const BELL_AMPS: Array[float] = [0.45, 1.0, 0.55, 0.34, 0.22, 0.15, 0.09]
const BELL_DECAYS: Array[float] = [0.55, 0.9, 1.4, 1.9, 2.5, 3.4, 4.4]
const BELL_LEVEL := 0.11
const BELL_PERIOD_MIN := 7.5
const BELL_PERIOD_MAX := 11.0
const BELL_TAIL := 5.0

# Пила: низкий «вой» пилорамы + стук.
const SAW_FREQ := 132.0
const SAW_LEVEL := 0.055
const KNOCK_PERIOD := 0.62
const KNOCK_FREQ := 235.0
const KNOCK_LEVEL := 0.10

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _available := false
var _gain := 0.0
var _w_valley := 1.0
var _w_city := 0.0
var _w_saw := 0.0

# Флажки: два полосовых фильтра + «дрожь» ветра.
var _flag_a := Biquad.new()
var _flag_b := Biquad.new()
var _flag_phase := 0.0
var _flag_phase2 := 0.0

# Колокол: фазы/огибающие партиалов.
var _bell_timer := 3.0
var _bell_age := 99.0
var _bell_phase := PackedFloat32Array()
var _bell_env := PackedFloat32Array()
var _bell_step := PackedFloat32Array()
var _bell_decay := PackedFloat32Array()

# Пила: пилообразный тон, шумовой шорох и стук.
var _saw_phase := 0.0
var _saw_noise := 0.0
var _knock_phase := 0.0
var _knock_age := 99.0
var _knock_timer := 0.4


## Зона по X игрока (для звука и тестов): лесопилка / город / долина.
static func zone_name(x: float) -> String:
	if x <= SAWMILL_X:
		return "sawmill"
	if x >= CITY_X:
		return "city"
	return "valley"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_flag_a.bandpass(820.0, 1.4, MIX_RATE)
	_flag_b.bandpass(2100.0, 1.2, MIX_RATE)
	_flag_phase = randf() * TAU
	_flag_phase2 = randf() * TAU
	_bell_phase.resize(BELL_RATIOS.size())
	_bell_env.resize(BELL_RATIOS.size())
	_bell_step.resize(BELL_RATIOS.size())
	_bell_decay.resize(BELL_RATIOS.size())
	for i in BELL_RATIOS.size():
		_bell_phase[i] = 0.0
		_bell_env[i] = 0.0
		_bell_step[i] = TAU * BELL_F0 * BELL_RATIOS[i] / MIX_RATE
		_bell_decay[i] = exp(-BELL_DECAYS[i] / MIX_RATE)
	_setup_player()


func _setup_player() -> void:
	if DisplayServer.get_name() == "headless" \
			or AudioServer.get_driver_name().to_lower() == "dummy":
		return
	_player = AudioStreamPlayer.new()
	_player.name = "InanimatePlayer"
	_player.volume_db = VOLUME_DB
	add_child(_player)
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = MIX_RATE
	generator.buffer_length = BUFFER_LENGTH
	_player.stream = generator
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback
	_available = _playback != null


func _exit_tree() -> void:
	_available = false
	_playback = null
	if is_instance_valid(_player):
		_player.stop()


func _process(delta: float) -> void:
	if not _available or _playback == null:
		return
	var target := 0.0 if get_tree().paused else 1.0
	_gain = move_toward(_gain, target, delta / FADE_SECONDS)
	var zone := _player_zone()
	_w_valley = move_toward(_w_valley, 1.0 if zone == "valley" else 0.0, delta * ZONE_FADE)
	_w_city = move_toward(_w_city, 1.0 if zone == "city" else 0.0, delta * ZONE_FADE)
	_w_saw = move_toward(_w_saw, 1.0 if zone == "sawmill" else 0.0, delta * ZONE_FADE)
	if _gain <= 0.0:
		_push_silence()
		return
	_fill_buffer()


func _player_zone() -> String:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return "valley"
	return zone_name(player.global_position.x)


func _push_silence() -> void:
	var frames := mini(_playback.get_frames_available(), MAX_FRAMES_PER_TICK)
	if frames <= 0:
		return
	var buffer := PackedVector2Array()
	buffer.resize(frames)
	for i in frames:
		buffer[i] = Vector2.ZERO
	_playback.push_buffer(buffer)


func _fill_buffer() -> void:
	var frames := mini(_playback.get_frames_available(), MAX_FRAMES_PER_TICK)
	if frames <= 0:
		return
	var buffer := PackedVector2Array()
	buffer.resize(frames)
	var inv_rate := 1.0 / MIX_RATE
	var gain := _gain
	var g_flags := _w_valley * gain
	var g_bell := _w_city * gain
	var g_saw := _w_saw * gain
	var bell_count := _bell_phase.size()

	for index in frames:
		var sample := 0.0

		# --- Флажки на ветру (долина/хутор): шум, гейтированный дрожью ---
		if g_flags > 0.0005:
			_flag_phase += TAU * 2.7 * inv_rate
			_flag_phase2 += TAU * 0.43 * inv_rate
			if _flag_phase >= TAU:
				_flag_phase -= TAU
			if _flag_phase2 >= TAU:
				_flag_phase2 -= TAU
			var flutter := 0.5 + 0.5 * sin(_flag_phase) * (0.65 + 0.35 * sin(_flag_phase2))
			var noise := randf_range(-1.0, 1.0)
			var flags := (_flag_a.process(noise) + _flag_b.process(noise) * 0.5) * flutter * 0.16
			sample += flags * g_flags

		# --- Колокол (город): звон раз в 7.5–11 с, 7 партиалов ---
		if g_bell > 0.0005:
			_bell_timer -= inv_rate
			if _bell_timer <= 0.0:
				_bell_timer = randf_range(BELL_PERIOD_MIN, BELL_PERIOD_MAX)
				_bell_age = 0.0
				for k in bell_count:
					_bell_phase[k] = 0.0
					_bell_env[k] = BELL_AMPS[k]
			if _bell_age < BELL_TAIL:
				_bell_age += inv_rate
				var sum := 0.0
				for k in bell_count:
					_bell_env[k] *= _bell_decay[k]
					_bell_phase[k] += _bell_step[k]
					if _bell_phase[k] >= TAU:
						_bell_phase[k] -= TAU
					sum += sin(_bell_phase[k]) * _bell_env[k]
				sample += sum * BELL_LEVEL * g_bell

		# --- Лесопилка: пила и стук ---
		if g_saw > 0.0005:
			_saw_phase += TAU * SAW_FREQ * inv_rate
			if _saw_phase >= TAU:
				_saw_phase -= TAU
			var saw_wave := 2.0 * (_saw_phase / TAU) - 1.0
			var noise := randf_range(-1.0, 1.0)
			_saw_noise += (noise - _saw_noise) * 0.25
			var saw := (saw_wave * 0.45 + _saw_noise * 0.55) * (0.72 + 0.28 * sin(_saw_phase * 0.5))
			sample += saw * SAW_LEVEL * g_saw

			_knock_timer -= inv_rate
			if _knock_timer <= 0.0:
				_knock_timer = KNOCK_PERIOD + randf_range(-0.03, 0.03)
				_knock_age = 0.0
				_knock_phase = 0.0
			if _knock_age < 0.16:
				_knock_age += inv_rate
				_knock_phase += TAU * KNOCK_FREQ * inv_rate
				var env := exp(-_knock_age * 26.0)
				sample += (sin(_knock_phase) * 0.8 + randf_range(-1.0, 1.0) * 0.2) * env * KNOCK_LEVEL * g_saw

		sample = clampf(sample, -1.0, 1.0)
		buffer[index] = Vector2(sample, sample)
	_playback.push_buffer(buffer)


## Полосовой биквад (Direct Form II Transposed) — как в ValleyAudio.
class Biquad:
	var b0 := 1.0
	var b1 := 0.0
	var b2 := 0.0
	var a1 := 0.0
	var a2 := 0.0
	var z1 := 0.0
	var z2 := 0.0

	func bandpass(freq: float, q: float, sample_rate: float) -> void:
		var w0 := TAU * freq / sample_rate
		var alpha := sin(w0) / (2.0 * maxf(q, 0.01))
		var a0 := 1.0 + alpha
		b0 = alpha / a0
		b1 = 0.0
		b2 = -alpha / a0
		a1 = -2.0 * cos(w0) / a0
		a2 = (1.0 - alpha) / a0

	func process(x: float) -> float:
		var y := b0 * x + z1
		z1 = b1 * x - a1 * y + z2
		z2 = b2 * x - a2 * y
		return y
