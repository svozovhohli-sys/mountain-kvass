class_name PlayerFootsteps
extends Node3D
## Шаги игрока в первом лице. Внешних .ogg/.wav в проекте нет, поэтому всё
## синтезируется кодом (как у PickupSound и ValleyAudio): при _ready() собираем
## по 4 слегка разных семпла AudioStreamWAV на каждую поверхность — 16-bit
## mono, 22050 Гц, ~0.10–0.14 с.
##
## Шаг — это не удар, а вес тела: низкий «топ» 90–140 Гц с мягкой атакой плюс
## короткий шорох земли через ФНЧ. Пик нормализован с запасом (PEAK < 1.0),
## хвост семпла сведён в ноль — щелчка на старте и в конце нет.
##
## Каждый вариант живёт в своём AudioStreamPlayer (не 3D: шаги не должны
## «уезжать» в сторону от поворота камеры). Варианты играют по кругу, поэтому
## частый спринт не обрезает хвост предыдущему шагу, а разброс pitch_scale
## не даёт звучать «пулемётом».
##
## В headless и на Dummy-драйвере узел ничего не создаёт: step() молча выходит.

const MIX_RATE := 22050
const VARIANTS := 4
const STEP_SECONDS_MIN := 0.10
const STEP_SECONDS_MAX := 0.14
## Громкость: тихо и мягко, чтобы на длинной пробежке не надоедало.
## Спринт — на SPRINT_VOLUME_DB громче, плюс лёгкий случайный разброс.
const STEP_VOLUME_DB := -13.0
const SPRINT_VOLUME_DB := 1.5
const VOLUME_JITTER_DB := 0.5
## Разброс высоты: один и тот же семпл не звучит одинаково дважды.
const PITCH_MIN := 0.92
const PITCH_MAX := 1.08
const SPRINT_PITCH_MIN := 0.96
const SPRINT_PITCH_MAX := 1.10
## Пик после нормализации: запас от клиппинга даже на самом громком шаге.
const PEAK := 0.7
## Хвост семпла, который гарантированно сводится в ноль (секунды).
const FADE_SECONDS := 0.012

## Профили поверхностей. thump_* — низкий удар стопы, noise_* — шорох земли
## (срез ФНЧ, уровень и скорость затухания). Неизвестный hint = трава.
const SURFACES := {
	"grass": {
		"thump_lo": 95.0, "thump_hi": 128.0, "thump_decay": 17.0, "thump_level": 0.9,
		"noise_cutoff": 1300.0, "noise_level": 0.5, "noise_decay": 30.0,
	},
	"dirt": {
		"thump_lo": 88.0, "thump_hi": 120.0, "thump_decay": 15.0, "thump_level": 1.0,
		"noise_cutoff": 1900.0, "noise_level": 0.55, "noise_decay": 26.0,
	},
	"gravel": {
		"thump_lo": 100.0, "thump_hi": 140.0, "thump_decay": 20.0, "thump_level": 0.7,
		"noise_cutoff": 3200.0, "noise_level": 0.85, "noise_decay": 38.0,
	},
	"wood": {
		"thump_lo": 120.0, "thump_hi": 140.0, "thump_decay": 22.0, "thump_level": 1.0,
		"noise_cutoff": 900.0, "noise_level": 0.35, "noise_decay": 34.0,
	},
}

var _audio_available := false
var _players: Array[AudioStreamPlayer] = []
## surface_hint -> Array[AudioStreamWAV] (по VARIANTS на каждую поверхность).
var _streams := {}
var _next := 0


func _ready() -> void:
	# headless или Dummy-драйвер: семплы не собираем, узел спит (как PickupSound).
	if DisplayServer.get_name() == "headless" \
			or AudioServer.get_driver_name().to_lower() == "dummy":
		return

	for surface in SURFACES:
		var variants: Array[AudioStreamWAV] = []
		for index in VARIANTS:
			# Зерно детерминированное: варианты одинаковы от запуска к запуску,
			# но отличаются друг от друга — так шаги не «дребезжат» повтором.
			variants.append(_build_step(SURFACES[surface], surface.hash() + index * 977))
		_streams[surface] = variants

	for index in VARIANTS:
		var player := AudioStreamPlayer.new()
		player.name = "Step%d" % index
		add_child(player)
		_players.append(player)
	_audio_available = true


# ---------------------------------------------------------------------------
# Публичный API
# ---------------------------------------------------------------------------

## Один шаг. is_sprinting — громче и чуть выше по тону, surface_hint — какая
## земля под ногами ("grass", "dirt", "gravel", "wood"; иначе трава).
func step(is_sprinting: bool, surface_hint: String = "grass") -> void:
	if not _audio_available or _players.is_empty():
		return
	# Пауза и оверлеи: во время меню шагов быть не должно (страховка на случай,
	# если вызывающий успел дёрнуть step() в том же кадре, что и пауза).
	var tree := get_tree()
	if tree != null and tree.paused:
		return

	var key := surface_hint if _streams.has(surface_hint) else "grass"
	var index := _next
	_next = (_next + 1) % _players.size()
	var player := _players[index]
	var variants: Array = _streams[key]
	player.stream = variants[index % variants.size()] as AudioStreamWAV
	player.volume_db = STEP_VOLUME_DB + (SPRINT_VOLUME_DB if is_sprinting else 0.0) \
			+ randf_range(-VOLUME_JITTER_DB, VOLUME_JITTER_DB)
	player.pitch_scale = randf_range(
		SPRINT_PITCH_MIN if is_sprinting else PITCH_MIN,
		SPRINT_PITCH_MAX if is_sprinting else PITCH_MAX
	)
	player.play()


# ---------------------------------------------------------------------------
# Синтез семпла
# ---------------------------------------------------------------------------

## Один короткий шаг по профилю поверхности. Пик нормализован, хвост сведён.
func _build_step(profile: Dictionary, seed_value: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value

	var duration := rng.randf_range(STEP_SECONDS_MIN, STEP_SECONDS_MAX)
	var count := int(duration * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)

	# Разброс внутри варианта: частота «топа», скорости затухания, яркость шороха.
	var thump_hz := rng.randf_range(float(profile["thump_lo"]), float(profile["thump_hi"]))
	var thump_decay := float(profile["thump_decay"]) * rng.randf_range(0.9, 1.1)
	var thump_level := float(profile["thump_level"])
	var noise_decay := float(profile["noise_decay"]) * rng.randf_range(0.9, 1.15)
	var noise_level := float(profile["noise_level"]) * rng.randf_range(0.85, 1.15)
	var noise_alpha := 1.0 - exp(-TAU * float(profile["noise_cutoff"]) / MIX_RATE)
	# Стопа касается земли чуть позже «топа» — шорох слегка запаздывает.
	var noise_delay := rng.randf_range(0.004, 0.012)

	var noise_lp := 0.0
	var phase := 0.0
	var peak := 0.0001
	for index in range(count):
		var t := float(index) / MIX_RATE

		# «Топ»: частота скользит вниз за первые ~15 мс — это «плюх», а не нота.
		var freq := thump_hz * (1.0 + 0.4 * exp(-t * 70.0))
		phase += TAU * freq / MIX_RATE
		var thump := sin(phase) * exp(-t * thump_decay) * _attack(t, 0.004)
		var value := thump * thump_level

		# Шорох земли: шум через ФНЧ (трава глуше, гравий ярче), мягкая атака.
		noise_lp += (rng.randf_range(-1.0, 1.0) - noise_lp) * noise_alpha
		var local := maxf(t - noise_delay, 0.0)
		var scuff := noise_lp * exp(-local * noise_decay) * _attack(t - noise_delay, 0.008)
		value += scuff * noise_level

		samples[index] = value
		peak = maxf(peak, absf(value))

	# Нормализация в PEAK и плавный хвост: обрезать семпл «в лоб» нельзя — щелчок.
	var gain := PEAK / peak
	var fade := float(count) - FADE_SECONDS * MIX_RATE
	for index in range(count):
		var tail := clampf((float(index) - fade) / (FADE_SECONDS * MIX_RATE), 0.0, 1.0)
		samples[index] *= gain * (1.0 - tail)
	return _to_wav(samples)


## Мягкая атака: 0 до t <= 0, линейный подъём за seconds. Без неё начало
## семпла даёт щелчок.
func _attack(t: float, seconds: float) -> float:
	if t <= 0.0:
		return 0.0
	return clampf(t / seconds, 0.0, 1.0)


## Float-семплы (-1..1) в 16-битный mono WAV.
func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for index in range(samples.size()):
		data.encode_s16(index * 2, int(clampf(samples[index], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav
