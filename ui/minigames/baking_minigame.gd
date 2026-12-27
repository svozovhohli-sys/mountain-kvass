class_name BakingMinigame
extends "res://ui/minigames/warm_minigame.gd"
## Выпечка хлеба (печь): тактильная drag-and-drop мини-игра без кнопок тепла.
## Слева — поленья: тащи в топку, жар плавно растёт. Справа — кочерга: води по
## топке или кликни по ней, чтобы разгрести угли и сбить жар. В центре — печь и
## буханка, которая румянеется от бледной к золотистой по мере прогресса.
##
## Цель: держать жар в тёплой зоне, пока хлеб не пропечётся. В перегреве хлеб
## понемногу сгорает. Игра завершается сама: выпечка дошла до 100% — хлеб готов,
## ожог достиг единицы — хлеб сгорел.
##
## Результат: value "ok" — хлеб пропёкся; "over" — сгорел. quality 0..1 честно
## считается по времени в тёплой зоне.

const WARM_LO := 0.30
const WARM_HI := 0.72
## Скорость прогресса выпечки в тёплой зоне, % в секунду (~15 с активной игры).
const BAKE_RATE := 6.0
## Перегрев: накопление ожога и его медленное восстановление, в секунду.
const BURN_RATE := 0.12
const BURN_RECOVER := 0.06
## Топливо: прибавка от полена, затухание, скорость подъёма жара, разгребание.
## Полено даёт резкий «прыжок» жара, который потом быстро оседает.
const LOGS_TOTAL := 6
const LOG_HEAT := 0.36
const FUEL_DECAY := 0.03
const HEAT_SPEED := 0.45
const RAKE_RATE := 0.26
const POKE_DROP := 0.14
## Скорость, с которой полено догоняет курсор (1/с, больше — резче).
const LOG_FOLLOW := 16.0

const CANVAS_SIZE := Vector2(380, 212)
const MOUTH := Rect2(140, 108, 100, 40)
const RAKE_HOME := Vector2(340, 36)
const LOG_COLUMN := Rect2(10, 26, 78, 127)

const DRAG_NONE := 0
const DRAG_LOG := 1
const DRAG_RAKE := 2

const COL_COLD := Color(0.55, 0.62, 0.70)
const COL_WARM := Color(0.92, 0.58, 0.22)
const COL_HOT := Color(0.78, 0.22, 0.12)

var _canvas: Control
var _heat := 0.0
var _stoke := 0.0
var _bake := 0.0
var _burn := 0.0
var _logs := LOGS_TOTAL
var _time := 0.0
var _elapsed := 0.0
var _good_time := 0.0
var _hot_time := 0.0
var _drag := DRAG_NONE
var _drag_pos := Vector2.ZERO
## Сглаженная позиция перетаскиваемого полена (догоняет _drag_pos).
var _log_visual := Vector2.ZERO
var _finished := false


func _default_title() -> String:
	return "Выпечка хлеба"


func auto_result() -> Dictionary:
	return {"value": "ok", "quality": 0.6}


func _build_content(content: VBoxContainer) -> void:
	_canvas = _make_canvas(CANVAS_SIZE)
	_canvas.draw.connect(_on_scene_draw)
	_canvas.gui_input.connect(_on_canvas_gui_input)
	content.add_child(_canvas)


func _on_open() -> void:
	_heat = 0.0
	_stoke = 0.0
	_bake = 0.0
	_burn = 0.0
	_logs = LOGS_TOTAL
	_time = 0.0
	_elapsed = 0.0
	_good_time = 0.0
	_hot_time = 0.0
	_drag = DRAG_NONE
	_log_visual = Vector2.ZERO
	_finished = false
	_hint_label.text = "Тащи поленья в топку. Кочергой разгребай угли, если жарко."
	_set_status("Положи первое полено в топку")
	_canvas.queue_redraw()


func _process(delta: float) -> void:
	if not is_open() or _finished:
		return
	_time += delta
	_elapsed += delta
	if _drag == DRAG_LOG:
		_log_visual = _log_visual.lerp(_drag_pos, clampf(LOG_FOLLOW * delta, 0.0, 1.0))

	if _drag == DRAG_RAKE and MOUTH.grow(6.0).has_point(_rake_head()):
		_stoke = maxf(_stoke - RAKE_RATE * delta, 0.0)
	_stoke = maxf(_stoke - FUEL_DECAY * delta, 0.0)
	_heat = move_toward(_heat, _stoke, HEAT_SPEED * delta)

	var warm := _heat >= WARM_LO and _heat <= WARM_HI
	var hot := _heat > WARM_HI
	if warm:
		_bake = minf(_bake + BAKE_RATE * delta, 100.0)
		_good_time += delta
	elif hot:
		_hot_time += delta
		_burn = minf(_burn + BURN_RATE * delta, 1.0)
	if not hot:
		_burn = maxf(_burn - BURN_RECOVER * delta, 0.0)

	if _burn >= 1.0:
		_set_status("Хлеб сгорел!", COL_BAD)
		_finish("over", 0.0)
		return
	if _bake >= 100.0:
		_set_status("Хлеб пропёкся — готово!", COL_GOOD)
		_finish("ok", _quality())
		return

	_set_status(_status_text(), COL_GOOD if warm else (COL_BAD if hot else COL_TEXT))
	_canvas.queue_redraw()


func _status_text() -> String:
	var zone := "холодно — подкинь полено"
	if _heat > WARM_HI:
		zone = "жарко — разгреби кочергой"
	elif _heat >= WARM_LO:
		zone = "тепло — хлеб печётся"
	return "Хлеб %d%% · жар %d%% · %s" % [int(round(_bake)), int(round(_heat * 100.0)), zone]


# ---------------------------------------------------------------------------
# Ввод: drag-and-drop
# ---------------------------------------------------------------------------

func _on_canvas_gui_input(event: InputEvent) -> void:
	if not is_open() or _finished:
		return
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		if button.pressed:
			_press(button.position)
		else:
			_release(button.position)
	elif event is InputEventMouseMotion and _drag != DRAG_NONE:
		_drag_pos = (event as InputEventMouseMotion).position
		_canvas.queue_redraw()


func _press(pos: Vector2) -> void:
	if _logs > 0 and LOG_COLUMN.has_point(pos):
		_drag = DRAG_LOG
		_drag_pos = pos
		_log_visual = pos
	elif _rake_hit().has_point(pos):
		_drag = DRAG_RAKE
		_drag_pos = pos
	elif MOUTH.grow(6.0).has_point(pos):
		# Клик по топке — короткий удар кочергой.
		_stoke = maxf(_stoke - POKE_DROP, 0.0)
	_canvas.queue_redraw()


func _release(pos: Vector2) -> void:
	if _drag == DRAG_LOG and MOUTH.grow(10.0).has_point(pos):
		_add_log()
	_drag = DRAG_NONE
	_canvas.queue_redraw()


func _add_log() -> void:
	if not is_open() or _finished or _logs <= 0:
		return
	_logs -= 1
	_stoke = minf(_stoke + LOG_HEAT, 1.0)
	_canvas.queue_redraw()


## Честное качество: доля времени в тёплой зоне минус половина доли перегрева,
## умноженная на степень пропечённости.
func _quality() -> float:
	var t := maxf(_elapsed, 0.001)
	var raw := _good_time / t - 0.5 * _hot_time / t
	return clampf(raw, 0.0, 1.0) * clampf(_bake / 100.0, 0.0, 1.0)


func _finish(value: String, quality: float) -> void:
	if _finished:
		return
	_finished = true
	finish({
		"value": value,
		"quality": clampf(quality, 0.0, 1.0),
		"bake": _bake,
		"logs_left": _logs,
	})


# ---------------------------------------------------------------------------
# Геометрия
# ---------------------------------------------------------------------------

func _mouth_rect() -> Rect2:
	return MOUTH


func _rake_pos() -> Vector2:
	return _drag_pos if _drag == DRAG_RAKE else RAKE_HOME


## Рабочий конец кочерги (кончик, которым гребут угли).
func _rake_head() -> Vector2:
	return _rake_pos() + Vector2(-38.0, 0.0)


func _rake_hit() -> Rect2:
	var rp := _rake_pos()
	return Rect2(rp.x - 48.0, rp.y - 14.0, 84.0, 28.0)


# ---------------------------------------------------------------------------
# Рисование
# ---------------------------------------------------------------------------

func _on_scene_draw() -> void:
	var font := ThemeDB.fallback_font
	_draw_oven()
	_draw_logs(font)
	_draw_rake(font)
	_draw_thermo(font)
	_draw_bake_bar(font)


func _draw_oven() -> void:
	var body := Rect2(110, 18, 160, 130)
	_canvas.draw_rect(body, Color(0.47, 0.31, 0.19))
	_canvas.draw_rect(body, Color(0.36, 0.23, 0.14), false, 3.0)
	_canvas.draw_rect(Rect2(122, 30, 136, 72), Color(0.22, 0.15, 0.10))
	_draw_bread(Vector2(190, 66), Vector2(44, 22))

	var mouth := _mouth_rect()
	_canvas.draw_rect(mouth, Color(0.14, 0.10, 0.08))
	_canvas.draw_rect(mouth, Color(0.30, 0.20, 0.12), false, 2.0)
	var ember := Color(0.40, 0.16, 0.08).lerp(Color(0.96, 0.52, 0.14), clampf(_heat * 1.4, 0.0, 1.0))
	_canvas.draw_rect(Rect2(mouth.position.x + 8.0, mouth.end.y - 10.0, mouth.size.x - 16.0, 6.0), ember)
	_draw_flames(mouth)


## Буханка румянится: бледная корочка → золотистая; при перегреве темнеет.
func _draw_bread(center: Vector2, radii: Vector2) -> void:
	var b := clampf(_bake / 100.0, 0.0, 1.0)
	var crust := Color(0.96, 0.90, 0.74).lerp(Color(0.84, 0.52, 0.18), b)
	crust = crust.lerp(Color(0.36, 0.20, 0.12), clampf(_burn, 0.0, 1.0) * 0.8)
	var crumb := Color(0.98, 0.95, 0.86).lerp(Color(0.92, 0.80, 0.52), b)
	_canvas.draw_colored_polygon(_ellipse_points(center, radii), crust)
	_canvas.draw_colored_polygon(_ellipse_points(center, radii * 0.84), crumb)
	var slash := crust.darkened(0.18)
	_canvas.draw_line(center + Vector2(-16.0, -6.0), center + Vector2(-4.0, -11.0), slash, 2.0)
	_canvas.draw_line(center + Vector2(4.0, -9.0), center + Vector2(16.0, -4.0), slash, 2.0)


func _ellipse_points(center: Vector2, radii: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 32:
		var a := TAU * float(i) / 32.0
		points.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	return points


func _draw_flames(mouth: Rect2) -> void:
	if _heat <= 0.05:
		return
	var base_y := mouth.end.y - 14.0
	var count := 4
	for i in count:
		var cx := mouth.position.x + 18.0 + (mouth.size.x - 36.0) * (float(i) + 0.5) / float(count)
		var phase := _time * 3.4 + float(i) * 1.9
		var height := (8.0 + 40.0 * _heat) * (0.78 + 0.22 * sin(phase))
		var sway := sin(phase * 1.4) * 4.0
		var half := 6.0 + 4.0 * _heat
		var outer := PackedVector2Array([
			Vector2(cx - half, base_y),
			Vector2(cx + sway, base_y - height),
			Vector2(cx + half, base_y),
		])
		_canvas.draw_colored_polygon(outer, Color(0.94, 0.38, 0.09))
		var inner_half := half * 0.5
		var inner := PackedVector2Array([
			Vector2(cx - inner_half, base_y),
			Vector2(cx + sway * 0.6, base_y - height * 0.6),
			Vector2(cx + inner_half, base_y),
		])
		_canvas.draw_colored_polygon(inner, Color(1.0, 0.82, 0.26))


func _draw_logs(font: Font) -> void:
	var shown := _logs - (1 if _drag == DRAG_LOG else 0)
	for i in maxi(shown, 0):
		_draw_log(Rect2(10.0, 26.0 + float(i) * 22.0, 78.0, 17.0), false)
	if _drag == DRAG_LOG:
		# Полено в руке: центр следует за курсором с лёгким запаздыванием.
		_draw_log(Rect2(_log_visual - Vector2(39.0, 8.5), Vector2(78.0, 17.0)), true)
	_canvas.draw_string(font, Vector2(10.0, 16.0), "поленья",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_HINT)


## Полено: цилиндр, вид сбоку. Слева — закруглённый бок с корой, справа — торец
## со светлым спилом и годовыми кольцами. `lifted` — полено в руке (тень крупнее).
func _draw_log(rect: Rect2, lifted: bool) -> void:
	var h := rect.size.y
	var cy := rect.position.y + h * 0.5
	var ry := h * 0.5
	var cap_rx := h * 0.40
	var x0 := rect.position.x
	var xc := rect.end.x - cap_rx

	# Тень на столе/в топке; в руке — мягче и дальше.
	var lift := 4.0 if lifted else 2.0
	var shadow := Color(0.10, 0.06, 0.03, 0.28 if lifted else 0.18)
	_canvas.draw_colored_polygon(_log_body(x0 + lift, cy + lift * 0.6, ry, xc + lift), shadow)
	_canvas.draw_colored_polygon(_ellipse_points(Vector2(xc + lift, cy + lift * 0.6),
		Vector2(cap_rx, ry)), shadow)

	# Кора.
	var bark := Color(0.47, 0.30, 0.17)
	_canvas.draw_colored_polygon(_log_body(x0, cy, ry, xc), bark)
	# Светлая полоса света сверху и тёмные трещины коры.
	_canvas.draw_line(Vector2(x0 + ry, rect.position.y + h * 0.22),
		Vector2(xc - 2.0, rect.position.y + h * 0.22), Color(0.66, 0.48, 0.30, 0.85), 1.5)
	var crack := Color(0.30, 0.19, 0.10, 0.8)
	for i in 3:
		var gx := x0 + ry + 10.0 + float(i) * 18.0
		if gx + 6.0 < xc - 2.0:
			_canvas.draw_line(Vector2(gx, cy + ry * 0.15), Vector2(gx + 6.0, cy + ry * 0.75), crack, 1.0)

	# Торец: светлый спил с двумя кольцами и сердцевиной.
	var cut := Color(0.94, 0.80, 0.58)
	var center := Vector2(xc, cy)
	_canvas.draw_colored_polygon(_ellipse_points(center, Vector2(cap_rx, ry)), cut)
	var ring := Color(0.72, 0.52, 0.31)
	_draw_closed_ellipse(center, Vector2(cap_rx * 0.68, ry * 0.68), ring, 1.0)
	_draw_closed_ellipse(center, Vector2(cap_rx * 0.36, ry * 0.36), ring, 1.0)
	_canvas.draw_circle(center, 1.2, ring)
	_draw_closed_ellipse(center, Vector2(cap_rx, ry), bark.darkened(0.15), 1.2)


func _draw_closed_ellipse(center: Vector2, radii: Vector2, color: Color, width: float) -> void:
	var points := _ellipse_points(center, radii)
	points.append(points[0])
	_canvas.draw_polyline(points, color, width)


## Контур бока полена: полукруг слева (закругление коры) + прямая до торца.
func _log_body(x0: float, cy: float, ry: float, xc: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var cx := x0 + ry
	for i in 13:
		var a := -PI * 0.5 - PI * float(i) / 12.0
		points.append(Vector2(cx + cos(a) * ry, cy + sin(a) * ry))
	points.append(Vector2(xc, cy + ry))
	points.append(Vector2(xc, cy - ry))
	return points


## Кочерга: деревянная ручка справа, металлический крюк с зубьями слева.
func _draw_rake(font: Font) -> void:
	var rp := _rake_pos()
	var wood := Color(0.55, 0.38, 0.22)
	var wood_dark := Color(0.38, 0.25, 0.14)
	var metal := Color(0.56, 0.58, 0.62)
	var metal_dark := Color(0.34, 0.36, 0.40)

	# Ручка: ровный брус с закруглённым концом и тёмная обойма у металла.
	_canvas.draw_rect(Rect2(rp.x - 30.0, rp.y - 3.0, 60.0, 6.0), wood)
	_canvas.draw_circle(Vector2(rp.x + 30.0, rp.y), 3.0, wood)
	_canvas.draw_line(Vector2(rp.x + 30.0, rp.y - 3.0), Vector2(rp.x + 30.0, rp.y + 3.0), wood_dark, 1.0)
	_canvas.draw_rect(Rect2(rp.x - 32.0, rp.y - 4.0, 4.0, 8.0), metal_dark)

	# Металлический крюк: горизонтальная планка и три зуба вниз.
	_canvas.draw_rect(Rect2(rp.x - 46.0, rp.y - 3.0, 16.0, 6.0), metal)
	_canvas.draw_rect(Rect2(rp.x - 46.0, rp.y - 3.0, 16.0, 6.0), metal_dark, false, 1.0)
	for tx in [-45.0, -39.0, -33.0]:
		_canvas.draw_line(Vector2(rp.x + tx, rp.y + 3.0), Vector2(rp.x + tx + 1.0, rp.y + 9.0), metal, 2.0)
	_canvas.draw_string(font, Vector2(292.0, 16.0), "кочерга",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_HINT)


func _heat_color() -> Color:
	if _heat > WARM_HI:
		return COL_HOT
	if _heat >= WARM_LO:
		return COL_WARM
	return COL_COLD


func _draw_thermo(font: Font) -> void:
	var bar := Rect2(10.0, 170.0, 360.0, 10.0)
	_canvas.draw_rect(bar, Color(0.86, 0.80, 0.68))
	var x0 := bar.position.x + bar.size.x * WARM_LO
	var x1 := bar.position.x + bar.size.x * WARM_HI
	_canvas.draw_rect(Rect2(x0, bar.position.y, x1 - x0, bar.size.y), Color(0.98, 0.76, 0.22, 0.6))
	_canvas.draw_rect(Rect2(bar.position.x, bar.position.y, bar.size.x * clampf(_heat, 0.0, 1.0), bar.size.y),
		_heat_color())
	_canvas.draw_rect(bar, Color(0.40, 0.25, 0.14), false, 2.0)
	_canvas.draw_string(font, Vector2(10.0, 166.0), "жар %d%%" % int(round(_heat * 100.0)),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_HINT)


func _draw_bake_bar(font: Font) -> void:
	var bar := Rect2(10.0, 192.0, 360.0, 10.0)
	_canvas.draw_rect(bar, Color(0.86, 0.80, 0.68))
	var b := clampf(_bake / 100.0, 0.0, 1.0)
	var fill := Color(0.96, 0.90, 0.74).lerp(Color(0.84, 0.52, 0.18), b)
	_canvas.draw_rect(Rect2(bar.position.x, bar.position.y, bar.size.x * b, bar.size.y), fill)
	_canvas.draw_rect(bar, Color(0.40, 0.25, 0.14), false, 2.0)
	_canvas.draw_string(font, Vector2(10.0, 188.0), "выпечка %d%%" % int(round(_bake)),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_HINT)
