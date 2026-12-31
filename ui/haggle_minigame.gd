class_name HaggleMinigame
extends Minigame3DBase
## Мини-игра «Торг с покупателем» у реального прилавка (3D-версия, `Minigame3DBase`).
##
## Игрок стоит у лавки от первого лица, прицел в центре, руки не рисуем: на
## прилавке процедурные покупатель, бутылка кваса, мешок с деньгами и монеты,
## над прилавком — 3D-шкала с зонами и бегунком-стрелкой.
##
## Правила 1:1 со старой 2D-версией:
##   красная зона — «Покупатель ушёл»: цена минус 15% (сделка всё равно идёт,
##                  но дешевле — иначе игрок терял бы бутылку без выручки);
##   жёлтая       — обычная цена по прейскуранту лавки;
##   зелёная      — «Выгодная сделка»: плюс 25%, узкая (0.11 полосы) и каждый
##                  торг стоит в новом случайном месте (0.20–0.69).
##
## Бегунок летает по шкале с отскоком от краёв и чуть ускоряется за каждый
## отскок (+0.06, максимум 1.5 полосы/с). Пробел/ЛКМ (или jump/ui_accept) —
## остановить и назвать цену; второй нажим — «Забрать выручку».
##
## Таймер 25 с: истёк (у прилавка или вдали) — покупатель уходит без сделки
## (`cancelled`, бутылка не списывается, без штрафа); лавка не ломается,
## взрывов и ремонта у торга нет. Esc у прилавка — «Уйти» без сделки.
##
## Мини-игра не трогает деньги и инвентарь: она только считает итоговую цену
## и отдаёт её вместе с зоной в finished(result). ShopUi сама списывает
## бутылку и начисляет выручку — экономика остаётся в одном месте.
##
## Контекст: {"base_price": int, "speed": float, "title": String, "hint": String,
##            "station": Node3D, "station_id": String, "station_name": String}.
## Результат: {"zone", "multiplier", "base_price", "price", "label"}.

const TIME_LIMIT := 25.0
## Скорость ползунка (полос в секунду). Чем больше — тем труднее попасть.
const DEFAULT_SPEED := 1.05
## Прирост скорости за каждый отскок: ползунок чуть ускоряется.
const SPEED_STEP := 0.06
const SPEED_MAX := 1.5
## Отскок от краёв: доля скорости, которую ползунок сохраняет (1.0 — без потерь).
const BOUNCE_KEEP := 1.0

const MULT_GOOD := 1.25
const MULT_OK := 1.0
const MULT_WALKED := 0.85

## Ширина зелёной зоны (доля полосы) — 0.11 вместо прежних 0.20.
const GOOD_WIDTH := 0.11
## Жёлтая зона по обе стороны от зелёной.
const OK_WIDTH := 0.16
## Левый край зелёной зоны берётся случайно в этом диапазоне: жёлтые зоны
## целиком умещаются на полосе, и зелёная не прилипает к центру.
const GOOD_MIN_LEFT := 0.20
const GOOD_MAX_LEFT := 0.69

const COLOR_WALKED := Color(0.42, 0.18, 0.18, 0.95)
const COLOR_OK := Color(0.44, 0.38, 0.16, 0.95)
const COLOR_GOOD := Color(0.20, 0.40, 0.24, 0.95)
const MARKER_WALKED := Color(0.95, 0.48, 0.42)
const MARKER_OK := Color(0.95, 0.86, 0.5)
const MARKER_GOOD := Color(0.64, 0.95, 0.6)
const LABEL_WALKED := "Покупатель ушёл — цена −15%"
const LABEL_OK := "Обычная цена"
const LABEL_GOOD := "Выгодная сделка! +25%"

## Локальные координаты сцены продавца «Лавки города» (CitySalesShop): игрок
## стоит ВНУТРИ павильона за прилавком (cam z=-0.35) и смотрит через открытое
## окно продавца наружу (-Z). Столешница внешнего прилавка — y=0.91
## (city_zone._shop_counter), покупатель — на улице перед прилавком.
const SELLER_YAW_DEG := -14.7
const SELLER_PITCH_DEG := -10.0
const COUNTER_Y := 0.91
const SCALE_X := -0.72
const SCALE_Y := 1.94
const SCALE_Z := -1.75
const SCALE_WIDTH := 1.04
const SCALE_HEIGHT := 0.11
const PIN_LOCAL := Vector3(-0.72, 2.28, -1.80)
const CUSTOMER_POS := Vector3(-0.72, 0.0, -3.00)
const BOTTLE_POS := Vector3(-0.40, COUNTER_Y, -1.66)
const BAG_POS := Vector3(-1.13, COUNTER_Y, -1.64)
const COINS_POS := Vector3(-0.30, COUNTER_Y, -1.66)

## Текущие зоны шкалы: пересчитываются в каждом торге (`_roll_zones`).
var ZONES: Array = []

var _base_price := 0
var _speed := DEFAULT_SPEED
var _position := 0.0
var _direction := 1.0
var _moving := false
var _price_named := false
var _finished := false
var _result: Dictionary = {}
var _bounces := 0
var _time := 0.0
var _status := ""
var _marker_flash := 0.0
var _rng := RandomNumberGenerator.new()

var _scale_root: Node3D = null
var _zone_meshes: Array[MeshInstance3D] = []
var _marker_node: Node3D = null
var _marker_mat: StandardMaterial3D = null
var _customer_node: Node3D = null
var _bottle_node: Node3D = null
var _bag_node: Node3D = null
var _coins_node: Node3D = null


## Множитель выручки по зоне. Публичный: его же проверяют тесты и лавка.
static func multiplier_for(zone: String) -> float:
	match zone:
		"good":
			return MULT_GOOD
		"walked":
			return MULT_WALKED
		_:
			return MULT_OK


## Итоговая цена за бутылку с учётом зоны торга.
static func offer_price(base_price: int, zone: String) -> int:
	return int(round(float(base_price) * multiplier_for(zone)))


# ---------------------------------------------------------------------------
# Открытие и сборка 3D-сцены у прилавка
# ---------------------------------------------------------------------------

func auto_result() -> Dictionary:
	return {
		"zone": "ok",
		"multiplier": MULT_OK,
		"base_price": 0,
		"price": 0,
		"label": LABEL_OK,
	}


func _open() -> void:
	if not context.has("time_limit"):
		context["time_limit"] = TIME_LIMIT
	_base_price = int(context.get("base_price", 0))
	_speed = float(context.get("speed", DEFAULT_SPEED))
	_position = 0.0
	_direction = 1.0
	_moving = true
	_price_named = false
	_finished = false
	_result = {}
	_bounces = 0
	_time = 0.0
	_status = ""
	_marker_flash = 0.0
	if context.has("zone_seed"):
		_rng.seed = int(context.get("zone_seed"))
	else:
		_rng.randomize()
	_roll_zones()
	super._open()


## Новое случайное положение зелёной зоны и жёлтых вокруг неё. Публично
## видны через `zone_at`.
func _roll_zones() -> void:
	var left := _rng.randf_range(GOOD_MIN_LEFT, GOOD_MAX_LEFT)
	var good_right := left + GOOD_WIDTH
	var ok_left := maxf(left - OK_WIDTH, 0.0)
	var ok_right := minf(good_right + OK_WIDTH, 1.0)
	ZONES = [
		_zone(0.0, ok_left, "walked", LABEL_WALKED, COLOR_WALKED, MARKER_WALKED),
		_zone(ok_left, left, "ok", LABEL_OK, COLOR_OK, MARKER_OK),
		_zone(left, good_right, "good", LABEL_GOOD, COLOR_GOOD, MARKER_GOOD),
		_zone(good_right, ok_right, "ok", LABEL_OK, COLOR_OK, MARKER_OK),
		_zone(ok_right, 1.0, "walked", LABEL_WALKED, COLOR_WALKED, MARKER_WALKED),
	]


func _zone(from: float, to: float, value: String, label: String,
		color: Color, marker: Color) -> Dictionary:
	return {
		"from": from, "to": to, "value": value,
		"label": label, "color": color, "marker_color": marker,
	}


func _build_scene() -> void:
	_zone_meshes.clear()
	_scale_root = null
	_marker_node = null
	_marker_mat = null
	_customer_node = null
	_bottle_node = null
	_bag_node = null
	_coins_node = null
	if _world_root == null:
		return
	_build_customer()
	_build_bottle()
	_build_bag()
	_build_coins()
	_build_scale()
	_update_marker()


func _teardown_scene() -> void:
	_zone_meshes.clear()
	_scale_root = null
	_marker_node = null
	_marker_mat = null
	_customer_node = null
	_bottle_node = null
	_bag_node = null
	_coins_node = null


func _unshaded(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat


## Покупатель у прилавка: ноги, тулуп, руки, голова, борода, шапка.
func _build_customer() -> void:
	var b := KvassModels.Builder.new()
	for sx: float in [-0.11, 0.11]:
		b.box("wool", Vector3(sx, 0.42, 0.0), Vector3(0.16, 0.72, 0.18))
		b.box("leather", Vector3(sx, 0.06, 0.04), Vector3(0.17, 0.12, 0.26))
	b.box("shirt", Vector3(0.0, 0.98, 0.0), Vector3(0.46, 0.62, 0.24))
	b.box("vest", Vector3(0.0, 0.94, 0.0), Vector3(0.42, 0.50, 0.27))
	for sx: float in [-0.28, 0.28]:
		b.box("shirt", Vector3(sx, 1.00, 0.03), Vector3(0.13, 0.56, 0.16))
		b.ball("skin", Vector3(sx, 0.70, 0.06), Vector3(0.065, 0.075, 0.065), 6, 3)
	b.ball("skin", Vector3(0.0, 1.44, 0.0), Vector3(0.16, 0.19, 0.16), 8, 5)
	b.ball("beard", Vector3(0.0, 1.34, 0.10), Vector3(0.11, 0.12, 0.09), 6, 3)
	b.lathe("felt", Vector3(0.0, 1.57, 0.0), [
		Vector2(0.17, 0.0), Vector2(0.16, 0.10), Vector2(0.06, 0.17),
	], 8)
	_customer_node = KvassModels._finish(b, "HaggleCustomer")
	_world_root.add_child(_customer_node)
	_customer_node.position = CUSTOMER_POS
	# Модель сделана лицом в +Z: покупатель на улице лицом к продавцу в окне.
	_customer_node.rotation_degrees = Vector3.ZERO


## Бутылка кваса на прилавке: стекло, квас внутри, этикетка, пробка.
func _build_bottle() -> void:
	var root := Node3D.new()
	root.name = "HaggleBottle"
	_world_root.add_child(root)
	root.position = BOTTLE_POS
	var b := KvassModels.Builder.new()
	b.lathe("glass", Vector3.ZERO, [
		Vector2(0.050, 0.0), Vector2(0.054, 0.010), Vector2(0.054, 0.175),
		Vector2(0.045, 0.205), Vector2(0.024, 0.235), Vector2(0.022, 0.292),
		Vector2(0.029, 0.300), Vector2(0.029, 0.312),
	], 10, Vector3.ZERO, true, false)
	b.cyl("wort", Vector3(0.0, 0.098, 0.0), 0.043, 0.043, 0.17, 10)
	b.cyl("paper", Vector3(0.0, 0.105, 0.0), 0.0555, 0.0555, 0.075, 10)
	b.cyl("birch", Vector3(0.0, 0.322, 0.0), 0.023, 0.023, 0.035, 8)
	var bottle := KvassModels._finish(b, "HaggleBottleMesh")
	root.add_child(bottle)
	_bottle_node = root


## Мешок с выручкой на прилавке: холщовый куль, перевязь, монета-печать.
func _build_bag() -> void:
	var b := KvassModels.Builder.new()
	b.lathe("linen", Vector3.ZERO, [
		Vector2(0.10, 0.0), Vector2(0.16, 0.05), Vector2(0.18, 0.16),
		Vector2(0.14, 0.25), Vector2(0.06, 0.30), Vector2(0.045, 0.34),
	], 9, Vector3.ZERO, true, true)
	b.cyl("brass", Vector3(0.0, 0.335, 0.0), 0.06, 0.06, 0.025, 9)
	b.lathe("linen", Vector3(0.0, 0.36, 0.0), [
		Vector2(0.045, 0.0), Vector2(0.085, 0.06), Vector2(0.04, 0.12),
	], 8)
	b.cyl("brass", Vector3(0.0, 0.16, 0.17), 0.035, 0.035, 0.012, 8, Vector3(90.0, 0.0, 0.0))
	_bag_node = KvassModels._finish(b, "HaggleMoneyBag")
	_world_root.add_child(_bag_node)
	_bag_node.position = BAG_POS


## Горка монет рядом с бутылкой.
func _build_coins() -> void:
	var root := Node3D.new()
	root.name = "HaggleCoins"
	_world_root.add_child(root)
	root.position = COINS_POS
	var b := KvassModels.Builder.new()
	for i in 4:
		b.cyl("brass", Vector3(0.0, 0.008 + 0.016 * float(i), 0.0), 0.035, 0.035, 0.012, 9)
	b.cyl("brass", Vector3(0.075, 0.008, 0.04), 0.035, 0.035, 0.012, 9)
	b.cyl("ochre", Vector3(0.06, 0.008, -0.045), 0.033, 0.033, 0.012, 9)
	b.cyl("brass", Vector3(-0.06, 0.008, 0.06), 0.033, 0.033, 0.012, 9)
	root.add_child(KvassModels._finish(b, "HaggleCoinsMesh"))
	_coins_node = root


## 3D-шкала над прилавком: подложка, латунная рамка, цветные зоны и бегунок.
func _build_scale() -> void:
	_scale_root = Node3D.new()
	_scale_root.name = "HaggleScale"
	_scale_root.position = Vector3(SCALE_X, 0.0, 0.0)
	_world_root.add_child(_scale_root)

	var panel := MeshInstance3D.new()
	var pmesh := BoxMesh.new()
	pmesh.size = Vector3(SCALE_WIDTH + 0.14, SCALE_HEIGHT + 0.12, 0.04)
	panel.mesh = pmesh
	panel.material_override = _unshaded(Color(0.09, 0.10, 0.11, 1.0))
	panel.position = Vector3(0.0, SCALE_Y, SCALE_Z - 0.025)
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scale_root.add_child(panel)

	var fr := KvassModels.Builder.new()
	var top_y := SCALE_Y + SCALE_HEIGHT * 0.5 + 0.02
	var bot_y := SCALE_Y - SCALE_HEIGHT * 0.5 - 0.02
	fr.box("brass", Vector3(0.0, top_y, SCALE_Z - 0.01), Vector3(SCALE_WIDTH + 0.12, 0.025, 0.05))
	fr.box("brass", Vector3(0.0, bot_y, SCALE_Z - 0.01), Vector3(SCALE_WIDTH + 0.12, 0.025, 0.05))
	for sx: float in [-SCALE_WIDTH * 0.5 - 0.05, SCALE_WIDTH * 0.5 + 0.05]:
		fr.box("brass", Vector3(sx, SCALE_Y, SCALE_Z - 0.01), Vector3(0.025, SCALE_HEIGHT + 0.065, 0.05))
	_scale_root.add_child(KvassModels._finish(fr, "HaggleScaleFrame"))

	for zone in ZONES:
		var from := float(zone.get("from", 0.0))
		var to := float(zone.get("to", 1.0))
		var w := maxf((to - from) * SCALE_WIDTH, 0.004)
		var strip := MeshInstance3D.new()
		var smesh := BoxMesh.new()
		smesh.size = Vector3(w, SCALE_HEIGHT, 0.02)
		strip.mesh = smesh
		var c: Color = zone.get("color", Color(0.4, 0.4, 0.4))
		strip.material_override = _unshaded(Color(
			minf(c.r * 1.5, 1.0), minf(c.g * 1.5, 1.0), minf(c.b * 1.5, 1.0), 1.0))
		strip.position = Vector3(
			lerpf(-SCALE_WIDTH * 0.5, SCALE_WIDTH * 0.5, (from + to) * 0.5),
			SCALE_Y, SCALE_Z)
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_scale_root.add_child(strip)
		_zone_meshes.append(strip)

	_marker_node = Node3D.new()
	_marker_node.name = "HaggleMarker"
	_scale_root.add_child(_marker_node)
	_marker_mat = _unshaded(Color(1.0, 0.94, 0.72, 1.0))
	var needle := MeshInstance3D.new()
	var nmesh := BoxMesh.new()
	nmesh.size = Vector3(0.035, SCALE_HEIGHT + 0.10, 0.035)
	needle.mesh = nmesh
	needle.material_override = _marker_mat
	needle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	needle.position = Vector3(0.0, SCALE_Y, SCALE_Z + 0.035)
	_marker_node.add_child(needle)
	var arrow := MeshInstance3D.new()
	var amesh := CylinderMesh.new()
	amesh.top_radius = 0.065
	amesh.bottom_radius = 0.0
	amesh.height = 0.12
	amesh.radial_segments = 4
	amesh.rings = 1
	arrow.mesh = amesh
	arrow.material_override = _marker_mat
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arrow.position = Vector3(0.0, SCALE_Y + SCALE_HEIGHT * 0.5 + 0.13, SCALE_Z + 0.035)
	_marker_node.add_child(arrow)


func _update_marker() -> void:
	var x := lerpf(-SCALE_WIDTH * 0.5, SCALE_WIDTH * 0.5, _position)
	if _marker_node != null:
		_marker_node.position = Vector3(x, 0.0, 0.0)
	var zone := zone_at(_position)
	var color: Color = zone.get("marker_color", Color(1.0, 0.94, 0.72))
	if _marker_mat != null:
		_marker_mat.albedo_color = color


func _animate(delta: float) -> void:
	if _customer_node != null:
		var bob := 0.0 if _price_named else sin(_time * 2.4) * 0.012
		_customer_node.position = CUSTOMER_POS + Vector3(0.0, bob, 0.0)
		_customer_node.rotation.z = sin(_time * 1.7) * 0.015
	_marker_flash = maxf(_marker_flash - delta * 1.6, 0.0)
	if _coins_node != null:
		var s := 1.0 + 0.14 * _marker_flash
		_coins_node.scale = Vector3(s, s, s)


# ---------------------------------------------------------------------------
# Ввод: Пробел / ЛКМ (Q) — стоп; второй нажим — «Забрать выручку»
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if is_open() and not _finished:
		if event is InputEventKey:
			var key := event as InputEventKey
			var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
			if key.pressed and not key.echo and (
					code == KEY_SPACE or event.is_action_pressed("jump") or event.is_action_pressed("ui_accept")):
				_on_action_pressed()
				get_viewport().set_input_as_handled()
				return
		elif event.is_action_pressed("jump") or event.is_action_pressed("ui_accept"):
			_on_action_pressed()
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)


func _on_primary_pressed() -> void:
	_on_action_pressed()


func _on_primary_released() -> void:
	pass


func _on_action_pressed() -> void:
	if _finished or not is_open():
		return
	# Второй нажим — «забрать выручку» и закрыть торг.
	if _price_named:
		_finished = true
		finish_game(_result)
		return
	var zone := zone_at(_position)
	var zone_value := String(zone.get("value", "ok"))
	var price := offer_price(_base_price, zone_value)
	_result = {
		"zone": zone_value,
		"multiplier": multiplier_for(zone_value),
		"base_price": _base_price,
		"price": price,
		"label": String(zone.get("label", "")),
	}
	_price_named = true
	_moving = false
	_marker_flash = 1.0
	match zone_value:
		"good":
			_status = "Выгодная сделка! +25%% → %d ₽ · Пробел/ЛКМ — забрать выручку" % price
		"walked":
			_status = "Покупатель сбил цену: −15%% → %d ₽ · Пробел/ЛКМ — забрать выручку" % price
		_:
			_status = "Обычная цена → %d ₽ · Пробел/ЛКМ — забрать выручку" % price


# ---------------------------------------------------------------------------
# Логика процесса (правила 1:1 со старой 2D-версией)
# ---------------------------------------------------------------------------

func _tick(delta: float) -> void:
	if _finished:
		return
	# Таймер истёк — покупатель уходит без сделки, без штрафа и без поломок
	# (здесь, до проверки базы на explode("timeout")).
	if time_left <= 0.0:
		_leave_without_deal()
		return
	_time += delta
	if _moving:
		_position += delta * _speed * _direction
		if _position >= 1.0:
			_position = 2.0 - _position
			_direction = -1.0
			_on_bounce()
		elif _position <= 0.0:
			_position = -_position
			_direction = 1.0
			_on_bounce()
		_position = clampf(_position, 0.0, 1.0)
	_animate(delta)
	_update_marker()


## Отскок от края: ползунок чуть ускоряется, но не выше SPEED_MAX.
func _on_bounce() -> void:
	_bounces += 1
	_speed = minf(_speed * BOUNCE_KEEP + SPEED_STEP, SPEED_MAX)


func _leave_without_deal() -> void:
	if _finished:
		return
	_finished = true
	_moving = false
	_status = "Покупатель ушёл, не дождавшись цены"
	cancel()


func _close() -> void:
	_moving = false
	super._close()


## Публичная: по ней лавка и тесты понимают, в какой зоне остановился ползунок.
func zone_at(position: float) -> Dictionary:
	for zone in ZONES:
		if position >= float(zone.get("from", 0.0)) and position <= float(zone.get("to", 1.0)):
			return zone
	return {}


func _zone_by_value(value: String) -> Dictionary:
	for zone in ZONES:
		if String(zone.get("value", "")) == value:
			return zone
	return {}


# ---------------------------------------------------------------------------
# Подсказки, HUD, бирка, live-отладка
# ---------------------------------------------------------------------------

func prompt_text() -> String:
	if _price_named:
		return "Пробел/ЛКМ — забрать выручку (%d ₽)" % int(_result.get("price", 0))
	return "Пробел/ЛКМ — назвать цену · Esc у прилавка — уйти"


func _multiplier_text(zone_value: String) -> String:
	match zone_value:
		"good":
			return "+25%"
		"walked":
			return "−15%"
		_:
			return "цена"


func _status_text() -> String:
	if not _status.is_empty():
		return _status
	var zone := zone_at(_position)
	match String(zone.get("value", "ok")):
		"good":
			return "Зелёная зона: +25% к цене — жми Пробел/ЛКМ"
		"walked":
			return "Красная зона: −15% — жми Пробел/ЛКМ или лови зелёную"
		_:
			return "Жёлтая зона: обычная цена · прейскурант %d ₽" % _base_price


func _fill_hud(state: Dictionary) -> void:
	state["title"] = title
	state["status"] = _status_text()
	state["hint"] = "Пробел/ЛКМ — стоп/забрать выручку · Esc у прилавка — уйти"
	var zone := zone_at(_position)
	var zone_value := String(zone.get("value", "ok"))
	var bar := {
		"label": "ШКАЛА",
		"text": _multiplier_text(zone_value),
		"value": _position,
		"color": zone.get("marker_color", Color(1.0, 0.94, 0.72)),
	}
	var good := _zone_by_value("good")
	if not good.is_empty():
		bar["lo"] = float(good.get("from", 0.0))
		bar["hi"] = float(good.get("to", 1.0))
	state["bars"] = [bar]


func pin_state() -> Dictionary:
	var anchor := Vector3.ZERO
	if station != null and is_instance_valid(station):
		anchor = station.to_global(PIN_LOCAL)
	var zone := zone_at(_position)
	var col: Color = zone.get("marker_color", Color(1.0, 0.82, 0.45))
	var text2 := "Зона: %s" % String(zone.get("label", ""))
	if _price_named:
		text2 = "%s → %d ₽" % [String(_result.get("label", "")), int(_result.get("price", 0))]
	return {
		"text": "%s · %d с" % [title, int(ceil(time_left))],
		"text2": text2,
		"anchor": anchor,
		"color": col,
		"visible": true,
	}


func _debug_extra() -> Dictionary:
	var current := zone_at(_position)
	var good := _zone_by_value("good")
	var shown_zone := String(_result.get("zone", "")) if _price_named else String(current.get("value", ""))
	return {
		"base_price": _base_price,
		"price": int(_result.get("price", 0)),
		"zone": shown_zone,
		"position": snappedf(_position, 0.001),
		"speed": snappedf(_speed, 0.001),
		"direction": _direction,
		"moving": _moving,
		"price_named": _price_named,
		"bounces": _bounces,
		"good_from": snappedf(float(good.get("from", 0.0)), 0.001),
		"good_to": snappedf(float(good.get("to", 0.0)), 0.001),
	}
