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
const STEP_VOLUME_DB := -17.0
const SPRINT_VOLUME_DB := 1.0
const VOLUME_JITTER_DB := 0.5
## Разброс высоты: один и тот же семпл не звучит одинаково дважды (узкий —
## широкий разброс давал «мультяшный» писк).
const PITCH_MIN := 0.95
const PITCH_MAX := 1.05
const SPRINT_PITCH_MIN := 0.98
const SPRINT_PITCH_MAX := 1.06
## Пик после нормализации: запас от клиппинга даже на самом громком шаге.
const PEAK := 0.7
## Хвост семпла, который гарантированно сводится в ноль (секунды).
const FADE_SECONDS := 0.012

## Профили поверхностей. thump_* — низкий удар стопы, noise_* — шорох земли
## (срез ФНЧ, уровень и скорость затухания). Неизвестный hint = трава.
## Все три слоя — шумовые (без тонального синуса: он звучал как «бип»):
##   thud_*  — глухой «топ» тела (шум через два каскада ФНЧ ~80–150 Гц);
##   tap_*   — короткое касание носка/подошвы (ФВЧ-шум, приходит на 12–28 мс позже);
##   scuff_* — шорох покрытия (ФНЧ-шум с более долгим хвостом).
const SURFACES := {
	"grass": {
		"thud_lo": 85.0, "thud_hi": 125.0, "thud_decay": 42.0, "thud_lvl": 0.8,
		"tap_cut": 850.0, "tap_decay": 70.0, "tap_lvl": 0.3,
		"scuff_cut": 1300.0, "scuff_decay": 20.0, "scuff_lvl": 0.85,
	},
	"dirt": {
		"thud_lo": 80.0, "thud_hi": 115.0, "thud_decay": 38.0, "thud_lvl": 0.9,
		"tap_cut": 1050.0, "tap_decay": 80.0, "tap_lvl": 0.35,
		"scuff_cut": 1700.0, "scuff_decay": 18.0, "scuff_lvl": 0.75,
	},
	"gravel": {
		"thud_lo": 95.0, "thud_hi": 135.0, "thud_decay": 50.0, "thud_lvl": 0.55,
		"tap_cut": 2400.0, "tap_decay": 110.0, "tap_lvl": 0.7,
		"scuff_cut": 3200.0, "scuff_decay": 32.0, "scuff_lvl": 0.9,
	},
	"wood": {
		"thud_lo": 110.0, "thud_hi": 150.0, "thud_decay": 55.0, "thud_lvl": 0.95,
		"tap_cut": 950.0, "tap_decay": 95.0, "tap_lvl": 0.5,
		"scuff_cut": 1200.0, "scuff_decay": 34.0, "scuff_lvl": 0.35,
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

	# Разброс внутри варианта: срезы фильтров, скорости затухания, уровни слоёв.
	var thud_hz := rng.randf_range(float(profile["thud_lo"]), float(profile["thud_hi"]))
	var thud_alpha := 1.0 - exp(-TAU * thud_hz / MIX_RATE)
	var thud_decay := float(profile["thud_decay"]) * rng.randf_range(0.9, 1.1)
	var thud_lvl := float(profile["thud_lvl"]) * rng.randf_range(0.85, 1.15)
	var tap_cut := float(profile["tap_cut"]) * rng.randf_range(0.85, 1.15)
	var tap_alpha := 1.0 - exp(-TAU * tap_cut / MIX_RATE)
	var tap_decay := float(profile["tap_decay"]) * rng.randf_range(0.9, 1.15)
	var tap_lvl := float(profile["tap_lvl"]) * rng.randf_range(0.8, 1.2)
	# Носок касается чуть позже пятки — второй, более звонкий слой запаздывает.
	var tap_delay := rng.randf_range(0.012, 0.028)
	var scuff_cut := float(profile["scuff_cut"]) * rng.randf_range(0.85, 1.15)
	var scuff_alpha := 1.0 - exp(-TAU * scuff_cut / MIX_RATE)
	var scuff_decay := float(profile["scuff_decay"]) * rng.randf_range(0.9, 1.15)
	var scuff_lvl := float(profile["scuff_lvl"]) * rng.randf_range(0.85, 1.15)

	var thud_lp1 := 0.0
	var thud_lp2 := 0.0
	var tap_lp := 0.0
	var scuff_lp := 0.0
	var peak := 0.0001
	for index in range(count):
		var t := float(index) / MIX_RATE

		# «Топ» тела: шум через два каскада ФНЧ (~80–150 Гц), мягкая атака.
		var n_thud := rng.randf_range(-1.0, 1.0)
		thud_lp1 += (n_thud - thud_lp1) * thud_alpha
		thud_lp2 += (thud_lp1 - thud_lp2) * thud_alpha
		var thud := thud_lp2 * exp(-t * thud_decay) * _attack(t, 0.006) * 3.0

		# Касание подошвы/носка: яркий короткий шум (ФВЧ = шум минус его НЧ-часть).
		var tap := 0.0
		var tap_t := t - tap_delay
		if tap_t > 0.0:
			var n_tap := rng.randf_range(-1.0, 1.0)
			tap_lp += (n_tap - tap_lp) * tap_alpha
			tap = (n_tap - tap_lp) * exp(-tap_t * tap_decay) * _attack(tap_t, 0.004) * 0.55

		# Шорох покрытия: глухой шум с долгим хвостом.
		var n_scuff := rng.randf_range(-1.0, 1.0)
		scuff_lp += (n_scuff - scuff_lp) * scuff_alpha
		var scuff := scuff_lp * exp(-t * scuff_decay) * _attack(t, 0.02)

		var value := thud * thud_lvl + tap * tap_lvl + scuff * scuff_lvl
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
