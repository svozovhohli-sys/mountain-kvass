class_name ValleyAudio
extends Node
## Процедурный звуковой ландшафт долины: тихий ручей, воздух долины и редкие
## птичьи трели утром и вечером. Внешних .ogg в проекте нет: обе подложки
## синтезируются в AudioStreamGenerator прямо в _process — как «шум эфира»
## у PorchRadio.
##
## Три независимые подложки — три AudioStreamPlayer с низким volume_db:
##   StreamPlayer — бегущая вода: белый шум через полосовой фильтр (~700 Гц)
##                  и более тихая вторая полоса («блеск» на камнях) с
##                  медленными «переливами» громкости;
##   AirPlayer    — ветер (два каскадных однополюсных ФНЧ плюс совсем тихая
##                  воздушная ВЧ-полоса) с медленными порывами, поверх него —
##                  редкие короткие трели птиц;
##   RainPlayer   — дождь: «шелест» двух полос (~2.4 и ~5.2 кГц) и мягкий низкий
##                  гул (~350 Гц). Включается плавно, только пока LightRain
##                  сообщает is_raining(); при сухой погоде молчит.
##
## Все каналы получают один и тот же сэмпл: для фонового шума стерео-ширина не
## слышна, а стоит вдвое дороже — на HD 8670M с A8-5550M это лишнее.
##
## В headless и на Dummy-драйвере звука узел не создаёт плееров, ничего не
## проигрывает и не пишет в консоль (как PorchRadio).
##
## Буфер заполняется ровно на get_frames_available(): переполнения нет по
## определению. MAX_FRAMES_PER_TICK ограничивает «догон» после загрузки или
## паузы окна, чтобы всплеск работы не попадал в один кадр.

## Частота синтеза: 22050 Гц хватает фоновому шуму и птицам, а CPU грузит
## вдвое меньше, чем 44100 (важно для A8-5550M).
const MIX_RATE := 22050.0
## Полсекунды буфера — запас, чтобы кадровый джиттер не давал щелчков.
const BUFFER_LENGTH := 0.5
## Не больше стольких кадров за один _process: 2048 ≈ 93 мс звука.
const MAX_FRAMES_PER_TICK := 2048
## Плавное появление и уход ландшафта: без щелчка на старте и в паузе.
const FADE_SECONDS := 1.8

## Низкая громкость плееров: ручей тише воздуха, вместе — еле слышный фон.
const STREAM_VOLUME_DB := -22.0
const AIR_VOLUME_DB := -18.0
## Дождь слышен отчётливее фона, но не перекрывает ручей и ветер.
const RAIN_VOLUME_DB := -14.0

# --- Дождь ---
## «Шелест» капель: широкая полоса ~2.4 кГц (Q 0.7) и более тихая ~5.2 кГц.
const RAIN_HISS_FREQ := 2400.0
const RAIN_HISS_Q := 0.7
const RAIN_HISS_LEVEL := 0.28
const RAIN_BRIGHT_FREQ := 5200.0
const RAIN_BRIGHT_Q := 0.8
const RAIN_BRIGHT_GAIN := 0.2
## Мягкий низкий «гул» дальней пелены дождя.
const RAIN_RUMBLE_FREQ := 350.0
const RAIN_RUMBLE_Q := 0.8
const RAIN_RUMBLE_LEVEL := 0.5
## Очень медленное «дыхание» гула: раз в ~11 секунд.
const RAIN_MOD_HZ := 0.09
const RAIN_MOD_DEPTH := 0.16
## Плавное появление и уход дождя (сек): не щёлкает при смене погоды.
const RAIN_FADE_SECONDS := 2.5

# --- Ручей ---
## Полосовой фильтр на ~700 Гц при Q 1.1 — это «журчание воды», а не шипение
## и не гул. Вторая полоса (1.85 кГц) тише и добавляет «блеск» на камнях.
const STREAM_FREQ := 700.0
const STREAM_Q := 1.1
const STREAM_BRIGHT_FREQ := 1850.0
const STREAM_BRIGHT_Q := 0.9
const STREAM_BRIGHT_GAIN := 0.32
## Медленная модуляция громкости: две несоизмеримые частоты дают неровные
## «переливы», которые не читаются как механическое тремоло.
const STREAM_MOD_HZ := 0.31
const STREAM_MOD2_HZ := 0.63
const STREAM_MOD_DEPTH := 0.3
const STREAM_LEVEL := 0.5

# --- Воздух долины ---
## Два каскадных однополюсных ФНЧ на ~420 Гц: мягкий низкий ветер без «песка».
const WIND_CUTOFF := 420.0
const WIND_LEVEL := 0.8
## Порывы: две медленные синусоиды ходят вокруг постоянного уровня.
const WIND_GUST_HZ := 0.045
const WIND_GUST2_HZ := 0.11
const WIND_GUST_DEPTH := 0.45
## Воздушная ВЧ-полоса (шум минус ФНЧ 2.6 кГц) — «высота» долины, совсем тихо.
const AIR_CUTOFF := 2600.0
const AIR_LEVEL := 0.012

# --- Птицы ---
## Утро и вечер по WorldState.time_of_day (0.30 — 07:12, 0.75 — закат): трели
## звучат только в этих окнах, днём и ночью птиц не слышно.
const BIRD_MORNING_START := 0.24
const BIRD_MORNING_END := 0.36
const BIRD_EVENING_START := 0.70
const BIRD_EVENING_END := 0.84
## Редкость: между трелями 8–19 секунд. Окно утра/вечера — около двух
## реальных минут, значит за него успевает 6–8 трелей.
const BIRD_INTERVAL_MIN := 8.0
const BIRD_INTERVAL_MAX := 19.0
## Вне окна проверяем время раз в 2 секунды, а не каждый сэмпл.
const BIRD_IDLE_RECHECK := 2.0
## Трель: 3–5 коротких нот с паузой 45–90 мс между ними.
const BIRD_NOTES_MIN := 3
const BIRD_NOTES_MAX := 5
const BIRD_NOTE_LEN_MIN := 0.05
const BIRD_NOTE_LEN_MAX := 0.12
const BIRD_GAP_MIN := 0.045
const BIRD_GAP_MAX := 0.09
## Тон ноты: база 2.1–3.3 кГц и глиссандо вверх/вниз на 0.35–0.7 октавы.
const BIRD_FREQ_MIN := 2100.0
const BIRD_FREQ_MAX := 3300.0
const BIRD_GLIDE_UP := 0.7
const BIRD_GLIDE_DOWN := 0.35
const BIRD_ATTACK := 0.006
const BIRD_DECAY := 12.0
const BIRD_VIBRATO_HZ := 26.0
const BIRD_VIBRATO_DEPTH := 0.025
const BIRD_LEVEL := 0.18


## Биквад RBJ (Audio EQ Cookbook) в прямой форме I: полосовой фильтр для
## «журчания» ручья. Коэффициенты считаются один раз при старте, поэтому в
## горячем цикле остаются только умножения и сложения.
class Biquad:
	var b0 := 0.0
	var b1 := 0.0
	var b2 := 0.0
	var a1 := 0.0
	var a2 := 0.0
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0

	## Полосовой фильтр (constant peak gain) с центром freq и добротностью q.
	func bandpass(freq: float, q: float, rate: float) -> void:
		var w0 := TAU * freq / rate
		var alpha := sin(w0) / (2.0 * q)
		var cos_w0 := cos(w0)
		var a0 := 1.0 + alpha
		b0 = alpha / a0
		b1 = 0.0
		b2 = -alpha / a0
		a1 = -2.0 * cos_w0 / a0
		a2 = (1.0 - alpha) / a0

	func process(x: float) -> float:
		var y := b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		return y


var _stream_player: AudioStreamPlayer
var _air_player: AudioStreamPlayer
var _rain_player: AudioStreamPlayer
var _stream_playback: AudioStreamGeneratorPlayback
var _air_playback: AudioStreamGeneratorPlayback
var _rain_playback: AudioStreamGeneratorPlayback
var _audio_available := false

## Общий «регулятор жизни»: 0 — тишина (старт, пауза меню), 1 — полный фон.
var _gain := 0.0
## Громкость дождя: 0 — сухо, 1 — льёт. Догоняет погоду плавно (RAIN_FADE_SECONDS).
var _rain_gain := 0.0
var _day_time := 0.30

## Ручей: два полосовых биквада и фазы их медленных модуляторов. Фазы
## копятся по сэмплам, поэтому буфер можно заливать кусками любого размера —
## звук не «склеивается» ступенькой.
var _stream_body := Biquad.new()
var _stream_bright := Biquad.new()
var _stream_phase := 0.0
var _stream_phase2 := 0.0

## Дождь: два полосовых фильтра «шелеста», полоса гула и фаза медленного дыхания.
var _rain_hiss := Biquad.new()
var _rain_bright := Biquad.new()
var _rain_rumble := Biquad.new()
var _rain_phase := 0.0

## Ветер: состояния двух каскадных ФНЧ, ВЧ-полосы и фазы порывов.
var _wind_lp1 := 0.0
var _wind_lp2 := 0.0
var _air_lp := 0.0
var _wind_alpha := 0.0
var _air_alpha := 0.0
var _wind_phase := 0.0
var _wind_phase2 := 0.0

## Птицы: трель — это состояние, а не отдельный узел. Одна трель идёт в один
## момент времени, поэтому одного набора полей хватает.
var _bird_active := false
var _bird_timer := 5.0
var _bird_notes_left := 0
var _bird_note_left := 0.0
var _bird_note_len := 0.0
var _bird_gap_left := 0.0
var _bird_freq := 2200.0
var _bird_glide := 0.0
var _bird_phase := 0.0


func _ready() -> void:
	# PROCESS_MODE_ALWAYS: в паузе меню узел не замирает, а плавно уводит фон в
	# тишину и держит буфер заполненным. Иначе плеер «пересыхал» бы на паузе и
	# после возврата в игру догонял буфер рывком.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_day_time = clampf(float(WorldState.time_of_day), 0.0, 1.0)

	_stream_body.bandpass(STREAM_FREQ, STREAM_Q, MIX_RATE)
	_stream_bright.bandpass(STREAM_BRIGHT_FREQ, STREAM_BRIGHT_Q, MIX_RATE)
	_rain_hiss.bandpass(RAIN_HISS_FREQ, RAIN_HISS_Q, MIX_RATE)
	_rain_bright.bandpass(RAIN_BRIGHT_FREQ, RAIN_BRIGHT_Q, MIX_RATE)
	_rain_rumble.bandpass(RAIN_RUMBLE_FREQ, RAIN_RUMBLE_Q, MIX_RATE)
	_wind_alpha = _one_pole_alpha(WIND_CUTOFF)
	_air_alpha = _one_pole_alpha(AIR_CUTOFF)
	# Случайные начальные фазы: долина «звучит» по-разному от запуска к запуску.
	_stream_phase = randf() * TAU
	_stream_phase2 = randf() * TAU
	_rain_phase = randf() * TAU
	_wind_phase = randf() * TAU
	_wind_phase2 = randf() * TAU
	# Первая трель возможна уже через пару секунд: долина «просыпается» сразу.
	_bird_timer = randf_range(2.0, BIRD_INTERVAL_MAX)

	_setup_players()


func _process(delta: float) -> void:
	if not _audio_available:
		return

	var target := 0.0 if get_tree().paused else 1.0
	_gain = move_toward(_gain, target, delta / FADE_SECONDS)
	_day_time = clampf(float(WorldState.time_of_day), 0.0, 1.0)
	# Дождь звучит только при живом фоне и только пока LightRain сообщает о дожде.
	var rain_target := 1.0 if _gain > 0.0 and _is_raining() else 0.0
	_rain_gain = move_toward(_rain_gain, rain_target, delta / RAIN_FADE_SECONDS)

	# Полностью погашенный фон не синтезируем: в паузе это чистая тишина, и
	# буфер всё равно остаётся полным, так что после возврата в игру щелчка нет.
	if _gain <= 0.0:
		_push_silence(_stream_playback)
		_push_silence(_air_playback)
		_push_silence(_rain_playback)
		return

	_fill_stream_buffer()
	_fill_air_buffer()
	if _rain_gain <= 0.0:
		_push_silence(_rain_playback)
	else:
		_fill_rain_buffer()


func _exit_tree() -> void:
	# Драйвер звука мог уйти раньше (выход из игры): проверяем валидность,
	# чтобы не ловить ошибку на освобождённых узлах.
	_audio_available = false
	_stream_playback = null
	_air_playback = null
	_rain_playback = null
	if is_instance_valid(_stream_player):
		_stream_player.stop()
	if is_instance_valid(_air_player):
		_air_player.stop()
	if is_instance_valid(_rain_player):
		_rain_player.stop()


# ---------------------------------------------------------------------------
# Запуск и остановка
# ---------------------------------------------------------------------------

## В headless (тесты, smoke) и на Dummy-драйвере аудио-ветка не включается
## вовсе: плееры даже не создаются, в консоль ничего не пишется.
func _setup_players() -> void:
	if DisplayServer.get_name() == "headless" \
			or AudioServer.get_driver_name().to_lower() == "dummy":
		_audio_available = false
		return

	_stream_player = _make_player("StreamPlayer", STREAM_VOLUME_DB)
	_air_player = _make_player("AirPlayer", AIR_VOLUME_DB)
	_rain_player = _make_player("RainPlayer", RAIN_VOLUME_DB)
	_stream_player.play()
	_air_player.play()
	_rain_player.play()

	_stream_playback = _stream_player.get_stream_playback() as AudioStreamGeneratorPlayback
	_air_playback = _air_player.get_stream_playback() as AudioStreamGeneratorPlayback
	_rain_playback = _rain_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if _stream_playback == null or _air_playback == null or _rain_playback == null:
		# Драйвер не дал генератор — работаем молча, без ошибок в консоль.
		_audio_available = false
		_stream_playback = null
		_air_playback = null
		_rain_playback = null
		_stream_player.stop()
		_air_player.stop()
		_rain_player.stop()
		return

	_audio_available = true


func _make_player(node_name: String, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.volume_db = volume_db
	add_child(player)

	var generator := AudioStreamGenerator.new()
	generator.mix_rate = MIX_RATE
	generator.buffer_length = BUFFER_LENGTH
	player.stream = generator
	return player


## Коэффициент однополюсного ФНЧ: alpha = 1 - exp(-2π fc / fs).
func _one_pole_alpha(cutoff: float) -> float:
	return 1.0 - exp(-TAU * cutoff / MIX_RATE)


# ---------------------------------------------------------------------------
# Ручей
# ---------------------------------------------------------------------------

func _fill_stream_buffer() -> void:
	if _stream_playback == null:
		return
	var frames := mini(_stream_playback.get_frames_available(), MAX_FRAMES_PER_TICK)
	if frames <= 0:
		return

	var buffer := PackedVector2Array()
	buffer.resize(frames)
	var step := 1.0 / MIX_RATE
	var phase := _stream_phase
	var phase2 := _stream_phase2
	var gain := _gain

	for index in range(frames):
		var noise := randf_range(-1.0, 1.0)
		var body := _stream_body.process(noise)
		var bright := _stream_bright.process(noise) * STREAM_BRIGHT_GAIN

		phase += TAU * STREAM_MOD_HZ * step
		if phase >= TAU:
			phase -= TAU
		phase2 += TAU * STREAM_MOD2_HZ * step
		if phase2 >= TAU:
			phase2 -= TAU
		var modulation := 1.0 + sin(phase) * STREAM_MOD_DEPTH \
				+ sin(phase2) * STREAM_MOD_DEPTH * 0.5

		var value := (body + bright) * modulation * STREAM_LEVEL * gain
		buffer[index] = Vector2(value, value)

	_stream_phase = phase
	_stream_phase2 = phase2
	_stream_playback.push_buffer(buffer)


# ---------------------------------------------------------------------------
# Воздух долины и птицы
# ---------------------------------------------------------------------------

func _fill_air_buffer() -> void:
	if _air_playback == null:
		return
	var frames := mini(_air_playback.get_frames_available(), MAX_FRAMES_PER_TICK)
	if frames <= 0:
		return

	var buffer := PackedVector2Array()
	buffer.resize(frames)
	var step := 1.0 / MIX_RATE
	var lp1 := _wind_lp1
	var lp2 := _wind_lp2
	var air_lp := _air_lp
	var phase := _wind_phase
	var phase2 := _wind_phase2
	var wind_alpha := _wind_alpha
	var air_alpha := _air_alpha
	var gain := _gain

	for index in range(frames):
		var white := randf_range(-1.0, 1.0)
		lp1 += (white - lp1) * wind_alpha
		lp2 += (lp1 - lp2) * wind_alpha
		air_lp += (white - air_lp) * air_alpha

		phase += TAU * WIND_GUST_HZ * step
		if phase >= TAU:
			phase -= TAU
		phase2 += TAU * WIND_GUST2_HZ * step
		if phase2 >= TAU:
			phase2 -= TAU
		var gust := 1.0 + sin(phase) * WIND_GUST_DEPTH \
				+ sin(phase2) * WIND_GUST_DEPTH * 0.4

		var value := lp2 * WIND_LEVEL * gust + (white - air_lp) * AIR_LEVEL
		value += _bird_sample(step)
		value *= gain
		buffer[index] = Vector2(value, value)

	_wind_lp1 = lp1
	_wind_lp2 = lp2
	_air_lp = air_lp
	_wind_phase = phase
	_wind_phase2 = phase2
	_air_playback.push_buffer(buffer)


# ---------------------------------------------------------------------------
# Дождь
# ---------------------------------------------------------------------------

## Идёт ли дождь: LightRain — соседний узел на том же родителе (Valley).
func _is_raining() -> bool:
	var parent := get_parent()
	if parent == null:
		return false
	var rain := parent.get_node_or_null("LightRain")
	return rain != null and rain.has_method("is_raining") and bool(rain.call("is_raining"))


func _fill_rain_buffer() -> void:
	if _rain_playback == null:
		return
	var frames := mini(_rain_playback.get_frames_available(), MAX_FRAMES_PER_TICK)
	if frames <= 0:
		return

	var buffer := PackedVector2Array()
	buffer.resize(frames)
	var step := 1.0 / MIX_RATE
	var phase := _rain_phase
	# Дождь гаснет и вместе с общим фоном (пауза), и своим _rain_gain.
	var gain := _rain_gain * _gain

	for index in range(frames):
		var noise := randf_range(-1.0, 1.0)
		var hiss := _rain_hiss.process(noise) * RAIN_HISS_LEVEL \
				+ _rain_bright.process(noise) * RAIN_BRIGHT_GAIN
		var rumble := _rain_rumble.process(noise) * RAIN_RUMBLE_LEVEL

		phase += TAU * RAIN_MOD_HZ * step
		if phase >= TAU:
			phase -= TAU
		var swell := 1.0 + sin(phase) * RAIN_MOD_DEPTH

		var value := (hiss + rumble * swell) * gain
		buffer[index] = Vector2(value, value)

	_rain_phase = phase
	_rain_playback.push_buffer(buffer)


## Птицы: редкие короткие трели только в утреннем и вечернем окне. Функция
## зовётся на каждый сэмпл, поэтому внутри — только дешёвая арифметика.
func _bird_sample(delta: float) -> float:
	if not _bird_active:
		_bird_timer -= delta
		if _bird_timer > 0.0:
			return 0.0
		# Время пришло. Вне окна не начинаем трель, а тихо ждём следующей
		# проверки: иначе к утру «накопилась» бы сотня отложенных трелей.
		if not _is_bird_window(_day_time):
			_bird_timer = BIRD_IDLE_RECHECK
			return 0.0
		_begin_bird_trill()
		return 0.0

	if _bird_gap_left > 0.0:
		_bird_gap_left -= delta
		if _bird_gap_left <= 0.0:
			_start_bird_note()
		return 0.0

	_bird_note_left -= delta
	if _bird_note_left <= 0.0:
		_bird_notes_left -= 1
		if _bird_notes_left <= 0:
			_end_bird_trill()
		else:
			_bird_gap_left = randf_range(BIRD_GAP_MIN, BIRD_GAP_MAX)
		return 0.0

	var elapsed := _bird_note_len - _bird_note_left
	var progress := clampf(elapsed / maxf(_bird_note_len, 0.001), 0.0, 1.0)
	var freq := _bird_freq * (1.0 + _bird_glide * progress)
	freq *= 1.0 + sin(TAU * BIRD_VIBRATO_HZ * elapsed) * BIRD_VIBRATO_DEPTH

	_bird_phase += TAU * freq * delta
	if _bird_phase >= TAU:
		_bird_phase -= TAU

	var envelope := clampf(elapsed / BIRD_ATTACK, 0.0, 1.0) * exp(-elapsed * BIRD_DECAY)
	var tone := sin(_bird_phase) + sin(_bird_phase * 2.0) * 0.25
	return tone * envelope * BIRD_LEVEL


func _is_bird_window(t: float) -> bool:
	if t >= BIRD_MORNING_START and t <= BIRD_MORNING_END:
		return true
	return t >= BIRD_EVENING_START and t <= BIRD_EVENING_END


func _begin_bird_trill() -> void:
	_bird_active = true
	_bird_notes_left = randi_range(BIRD_NOTES_MIN, BIRD_NOTES_MAX)
	_bird_gap_left = 0.0
	_start_bird_note()


## Одна нота трели: своя высота, направление глиссандо и длина. Фаза
## сбрасывается, но нота начинается с атаки от нуля — щелчка не слышно.
func _start_bird_note() -> void:
	_bird_note_len = randf_range(BIRD_NOTE_LEN_MIN, BIRD_NOTE_LEN_MAX)
	_bird_note_left = _bird_note_len
	_bird_freq = randf_range(BIRD_FREQ_MIN, BIRD_FREQ_MAX)
	_bird_glide = BIRD_GLIDE_UP if randf() < 0.5 else -BIRD_GLIDE_DOWN
	_bird_phase = 0.0


func _end_bird_trill() -> void:
	_bird_active = false
	_bird_note_left = 0.0
	_bird_gap_left = 0.0
	_bird_timer = randf_range(BIRD_INTERVAL_MIN, BIRD_INTERVAL_MAX)


# ---------------------------------------------------------------------------
# Буфер
# ---------------------------------------------------------------------------

## Тишина для погашенного фона: ровно доступное место в буфере, не больше.
## Так плеер не остаётся без данных на паузе, а _process остаётся дешёвым.
func _push_silence(playback: AudioStreamGeneratorPlayback) -> void:
	if playback == null:
		return
	var frames := mini(playback.get_frames_available(), MAX_FRAMES_PER_TICK)
	if frames <= 0:
		return
	var buffer := PackedVector2Array()
	buffer.resize(frames)
	playback.push_buffer(buffer)
