extends Node3D
## Звук пикапа. Внешних файлов нет: всё синтезируется кодом, как у ValleyAudio
## и PorchRadio.
##
## Непрерывные звуки — двигатель, качение по земле и скрип тормоза — идут в один
## AudioStreamGenerator (EnginePlayer, без пространственности: слышно только за
## рулём). Плеер работает только пока кто-то сидит за рулём (set_engine(true)):
## запуск — короткое «ррр» стартера и нарастание гула, остановка — быстрый спад.
## Вне машины генератор не питается и плеер остановлен.
##
## Короткие удары — дверь и погрузка в кузов — готовые семплы AudioStreamWAV,
## каждый в своём AudioStreamPlayer3D (их слышно и снаружи, у машины).
##
## В headless и на Dummy-драйвере узел ничего не создаёт и не тратит CPU.

const MIX_RATE := 22050.0
const BUFFER_LENGTH := 0.25
const MAX_FRAMES_PER_TICK := 2048

const ENGINE_VOLUME_DB := -2.0
const SFX_VOLUME_DB := -2.0
const SFX_UNIT_SIZE := 5.0
const SFX_MAX_DISTANCE := 28.0

## Двигатель: частота первой гармоники на холостом ходу и на полном газу.
## Низко и без верхов: гул, а не визг. Гармоники 2–4 дают «тембр» на динамиках,
## которые не воспроизводят инфразвук (30 Гц слышно только на большой колонке).
const IDLE_HZ := 62.0
const DRIVE_HZ := 115.0
const IDLE_LEVEL := 0.18
const DRIVE_LEVEL := 0.30
## Тембр: веса 2–4-й гармоник и лёгкое «тарахтение» в такт вспышкам.
const HARMONIC_2 := 0.45
const HARMONIC_3 := 0.18
const HARMONIC_4 := 0.08
const HARMONIC_SUM := 1.71
const RATTLE_DEPTH := 0.12
## Скорость сглаживания высоты и громкости (1/с): без зиппера при разгоне.
const SMOOTH_RATE := 5.0
## Запуск: стартер крутит ~1 с, гул нарастает; остановка — быстрый спад.
const START_SECONDS := 1.1
const STOP_SECONDS := 0.3
const CRANK_SECONDS := 0.9
const CRANK_HZ := 95.0
const CRANK_LEVEL := 0.035

## Качение: шум через ФНЧ. На дороге ярче и громче, на траве глуше и темнее.
const ROLL_LEVEL_ROAD := 0.20
const ROLL_LEVEL_GRASS := 0.10
const ROLL_CUTOFF_MIN := 180.0
const ROLL_CUTOFF_MAX := 900.0
const ROLL_SURFACE_RATE := 1.5

## Тормоз: короткий писк с лёгким «подвыванием» тона, плавно затухает.
const SQUEAL_SECONDS := 0.7
const SQUEAL_HZ := 2300.0
const SQUEAL_WOBBLE := 140.0
const SQUEAL_LEVEL := 0.035

## Дверь: глухой «щёлк» — низкий удар плюс короткий шумовой клик.
const DOOR_SECONDS := 0.25
## Погрузка: удар по кузову и три звяканья бутылок с паузой между ними.
const CARGO_SECONDS := 0.45
const CARGO_CLINK_GAP := 0.07

var _audio_available := false
var _stream_player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _door_player: AudioStreamPlayer3D
var _cargo_player: AudioStreamPlayer3D

## Состояние управления (его выставляет пикап).
var _engine_on := false
var _ratio := 0.0
var _on_road := false
var _squeal_left := 0.0

## Состояние синтеза. Всё копится по сэмплам, поэтому буфер можно заливать
## кусками любого размера.
var _time := 0.0
var _engine_gain := 0.0
var _crank_left := 0.0
var _phase := 0.0
var _freq := IDLE_HZ
var _level := IDLE_LEVEL
var _ratio_smooth := 0.0
var _roll_lp := 0.0
var _roll_cutoff := ROLL_CUTOFF_MIN
var _surface := 0.0
var _squeal_phase := 0.0


func _ready() -> void:
	# PROCESS_MODE_ALWAYS: в паузе узел не замирает, а гасит звук плавно (как
	# ValleyAudio), и после возврата не догоняет буфер рывком.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# headless или Dummy-драйвер: тихо живём без звука.
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name().to_lower() == "dummy":
		return

	var generator := AudioStreamGenerator.new()
	generator.mix_rate = MIX_RATE
	generator.buffer_length = BUFFER_LENGTH
	_stream_player = AudioStreamPlayer.new()
	_stream_player.name = "EnginePlayer"
	_stream_player.volume_db = ENGINE_VOLUME_DB
	_stream_player.stream = generator
	add_child(_stream_player)

	_door_player = _make_sfx_player("DoorPlayer", _door_stream())
	_cargo_player = _make_sfx_player("CargoPlayer", _cargo_stream())
	_audio_available = true


func _process(delta: float) -> void:
	if not _audio_available:
		return

	var running := _engine_on and not get_tree().paused
	var target := 1.0 if running else 0.0
	_engine_gain = move_toward(_engine_gain, target, delta / (START_SECONDS if running else STOP_SECONDS))

	# Ни гула, ни писка — плеер останавливаем: вне машины звука быть не должно.
	if _engine_gain <= 0.0 and _squeal_left <= 0.0:
		_stop_stream()
		return

	_ensure_playing()
	if _playback == null:
		return
	var frames := mini(_playback.get_frames_available(), MAX_FRAMES_PER_TICK)
	if frames <= 0:
		return

	var buffer := PackedVector2Array()
	buffer.resize(frames)
	var step := 1.0 / MIX_RATE
	for index in range(frames):
		var value := _sample(step)
		buffer[index] = Vector2(value, value)
	_playback.push_buffer(buffer)


# ---------------------------------------------------------------------------
# Управление из пикапа
# ---------------------------------------------------------------------------

## Сели за руль — заводим (стартер и нарастание). Вышли — глушим.
func set_engine(on: bool) -> void:
	if _engine_on == on:
		return
	_engine_on = on
	if on:
		_crank_left = CRANK_SECONDS


## ratio — доля от максимальной скорости (0..1), on_road — машина на дороге.
func set_motion(ratio: float, on_road: bool) -> void:
	_ratio = clampf(ratio, 0.0, 1.0)
	_on_road = on_road


## Резкое торможение: писк. Повторный вызов во время писка ничего не меняет.
func play_squeal() -> void:
	if not _audio_available or _squeal_left > 0.0:
		return
	_squeal_left = SQUEAL_SECONDS


## Дверь: at — место двери в локальных координатах пикапа.
func play_door(at: Vector3) -> void:
	if not _audio_available:
		return
	_door_player.position = at
	_door_player.play()


## Погрузка или сдача груза в кузов: at — место кузова (локально).
func play_cargo(at: Vector3) -> void:
	if not _audio_available:
		return
	_cargo_player.position = at
	_cargo_player.play()


# ---------------------------------------------------------------------------
# Непрерывный звук (генератор)
# ---------------------------------------------------------------------------

func _sample(step: float) -> float:
	_time += step
	var smooth := minf(1.0, SMOOTH_RATE * step)

	# Гул: частота и громкость плавно идут к целям, пока ротор раскручивается.
	var target_freq := lerpf(IDLE_HZ, DRIVE_HZ, _ratio) * lerpf(0.75, 1.0, _engine_gain)
	_freq += (target_freq - _freq) * smooth
	var target_level := lerpf(IDLE_LEVEL, DRIVE_LEVEL, _ratio) * _engine_gain
	_level += (target_level - _level) * smooth
	_ratio_smooth += (_ratio - _ratio_smooth) * smooth

	_phase = fposmod(_phase + _freq * step, 1.0)
	var harmonics := sin(TAU * _phase) + sin(TAU * _phase * 2.0) * HARMONIC_2 \
			+ sin(TAU * _phase * 3.0) * HARMONIC_3 + sin(TAU * _phase * 4.0) * HARMONIC_4
	# «Тарахтение»: лёгкая амплитудная модуляция в такт неровным вспышкам.
	var rattle := 1.0 - RATTLE_DEPTH * (0.5 - 0.5 * cos(TAU * _phase * 2.0))
	var value := harmonics / HARMONIC_SUM * _level * rattle

	# Стартер: «ррр» на ~95 Гц с биениями, гаснет к концу прокрутки.
	if _crank_left > 0.0:
		_crank_left -= step
		var envelope := clampf(_crank_left / 0.2, 0.0, 1.0)
		var wobble := 0.5 + 0.5 * sin(TAU * 7.0 * _time)
		value += sin(TAU * CRANK_HZ * _time) * CRANK_LEVEL * wobble * envelope

	# Качение: шум через ФНЧ. Громкость и срез — от скорости, тон — от поверхности.
	_surface = move_toward(_surface, 1.0 if _on_road else 0.0, step * ROLL_SURFACE_RATE)
	var target_cutoff := lerpf(ROLL_CUTOFF_MIN, ROLL_CUTOFF_MAX, _ratio)
	_roll_cutoff += (target_cutoff - _roll_cutoff) * smooth
	var alpha := 1.0 - exp(-TAU * _roll_cutoff * step)
	_roll_lp += (randf_range(-1.0, 1.0) - _roll_lp) * alpha
	var roll_level := lerpf(ROLL_LEVEL_GRASS, ROLL_LEVEL_ROAD, _surface) * _ratio_smooth * _engine_gain
	value += _roll_lp * roll_level

	# Тормоз: писк с плавным «подвыванием» тона и затуханием в конце.
	if _squeal_left > 0.0:
		_squeal_left -= step
		var age := SQUEAL_SECONDS - _squeal_left
		var freq := SQUEAL_HZ + SQUEAL_WOBBLE * sin(TAU * 5.0 * age)
		_squeal_phase = fposmod(_squeal_phase + TAU * freq * step, TAU)
		var envelope := clampf(age / 0.06, 0.0, 1.0) * clampf(_squeal_left / 0.25, 0.0, 1.0)
		value += (sin(_squeal_phase) * 0.8 + sin(_squeal_phase * 2.0) * 0.2) \
				* SQUEAL_LEVEL * envelope

	return clampf(value, -0.95, 0.95)


func _ensure_playing() -> void:
	if _stream_player == null or _stream_player.playing:
		return
	_stream_player.play()
	_playback = _stream_player.get_stream_playback() as AudioStreamGeneratorPlayback


func _stop_stream() -> void:
	_playback = null
	if _stream_player != null and _stream_player.playing:
		_stream_player.stop()


# ---------------------------------------------------------------------------
# Короткие звуки (семплы, собираются один раз)
# ---------------------------------------------------------------------------

func _make_sfx_player(node_name: String, stream: AudioStreamWAV) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name = node_name
	player.stream = stream
	player.volume_db = SFX_VOLUME_DB
	player.unit_size = SFX_UNIT_SIZE
	player.max_distance = SFX_MAX_DISTANCE
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(player)
	return player


func _door_stream() -> AudioStreamWAV:
	var count := int(DOOR_SECONDS * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rattle := 0.0
	for index in range(count):
		var t := float(index) / MIX_RATE
		var thump := sin(TAU * 140.0 * t) * exp(-t * 34.0) * 0.8
		rattle += (randf_range(-1.0, 1.0) - rattle) * 0.12
		var click := rattle * exp(-t * 60.0) * 0.5
		samples[index] = (thump + click) * 0.6
	return _to_wav(samples)


func _cargo_stream() -> AudioStreamWAV:
	var count := int(CARGO_SECONDS * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var scrape := 0.0
	for index in range(count):
		var t := float(index) / MIX_RATE
		# Глухой удар по доскам кузова.
		var value := sin(TAU * 90.0 * t) * exp(-t * 16.0) * 0.45
		# Три звяканья бутылок: тон с обертоном, каждое гаснет быстро.
		for clink in range(3):
			var local := t - CARGO_CLINK_GAP * float(clink)
			if local >= 0.0:
				value += (sin(TAU * 1750.0 * local) + sin(TAU * 2620.0 * local) * 0.6) \
						* exp(-local * 38.0) * 0.22
		# Шорох досок: сглаженный шум, затухает за первые полсекунды.
		scrape += (randf_range(-1.0, 1.0) - scrape) * 0.3
		value += scrape * exp(-t * 9.0) * 0.15
		samples[index] = value
	return _to_wav(samples)


## Float-семплы (-1..1) в 16-битный mono WAV.
func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for index in range(samples.size()):
		data.encode_s16(index * 2, int(clampf(samples[index], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(MIX_RATE)
	wav.stereo = false
	wav.data = data
	return wav
