extends InteractableBase
## Деревянная тачка во дворе сарая — грузовая тележка на десять мест.
##
## Сначала это была только декорация к крафту «handcart»: узел собирал модель,
## а сам крафт жил в player.gd как невидимый бафф скорости. Теперь тачка —
## полноценный транспорт и хранилище:
##   * до MAX_ITEMS предметов в кузове (items); каждая единица видна в кузове
##     коробкой или бутылкой своего цвета — по слоту, до десяти штук;
##   * [E]/[R] как у InteractableBase: положить ношу, достать последний предмет
##     или взяться за ручки и катить тачку впереди себя (она едет по рельефу
##     и крутит колёса от пройденного пути);
##   * в группе "handcart" — станки, верстак и лавка находят ближайшую тачку
##     без ссылок на конкретный узел.
##
## Модель сделана из простых коробок и цилиндров (кузов из досок с бортами,
## две ручки, два колеса со спицами на оси, упорная ножка), поэтому внешних
## ассетов и текстур не тянет. Груз — два MultiMesh-слоя (бутылки и коробки):
## один draw call на слой, без физики и без лишних источников света.
##
## Видимость и коллизия включаются только когда тачка собрана
## (`"handcart" in WorldState.machines_built`). Состояние перечитывается на
## machine_crafted, state_changed и game_loaded, поэтому после крафта или
## загрузки сейва проп появляется/исчезает без перезапуска сцены.
##
## Узел необязателен в сцене: Valley создаёт его сам (`_ensure_handcart_prop()`),
## если тачки в долине ещё нет.

## Отдельная группа: по ней Valley понимает, что проп уже подключён.
const HANDCART_GROUP := "handcart_prop"
## Группа ближайшей тачки: по ней станки, верстак и лавка ищут тележку.
const CART_GROUP := "handcart"
## id станка в WorldState.machines_built (data/machines/handcart.tres).
const HANDCART_MACHINE_ID := "handcart"

## Сколько предметов влезает в кузов (Q-решение: 6 мест).
const MAX_ITEMS := 6
## Вместимость кузова этого экземпляра (по умолчанию MAX_ITEMS = 6).
var max_items: int = MAX_ITEMS

## Слой земли/пропов: по нему игрок и физика видят тачку.
const PHYS_LAYER := 1

const WOOD_LIGHT := Color(0.62, 0.47, 0.30)
const WOOD_DARK := Color(0.44, 0.31, 0.19)
const WOOD_EDGE := Color(0.52, 0.38, 0.23)
const METAL_COLOR := Color(0.34, 0.35, 0.38)

## Кузов: 0.82 × 1.04 м, дно на y = 0.445, борта поднимаются до 0.705.
const TRAY_WIDTH := 0.82
const TRAY_LENGTH := 1.04
const TRAY_Z := -0.10
const TRAY_FLOOR_Y := 0.42
const FLOOR_THICKNESS := 0.05
const SIDE_HEIGHT := 0.26
const SIDE_THICKNESS := 0.03

## Колёса: радиус 0.265, стоят по бокам кузова, ось — на высоте ступицы.
const WHEEL_RADIUS := 0.265
const WHEEL_X := 0.46
const WHEEL_Y := WHEEL_RADIUS
const WHEEL_Z := -0.08
## Спицы: 8 на колесо (один меш-«паук» и два экземпляра MultiMesh), радиальные, в плоскости YZ.
const SPOKES_PER_WHEEL := 8
## Слияние статичных деталей корпуса: материал → [вершины, нормали, индексы].
var _merge: Dictionary = {}
## Профиль колеса: деревянный обод, железная шина и спицы с утолщением у ступицы.
const RIM_INNER_RADIUS := 0.192
const RIM_OUTER_RADIUS := 0.256
const TYRE_INNER_RADIUS := 0.252
const TYRE_OUTER_RADIUS := WHEEL_RADIUS
const HUB_RADIUS := 0.058
const SPOKE_INNER := 0.040
const SPOKE_OUTER := 0.198
const SPOKE_LENGTH := SPOKE_OUTER - SPOKE_INNER
const SPOKE_MID_RADIUS := (SPOKE_OUTER + SPOKE_INNER) * 0.5

## Упорная ножка под задней частью кузова: тачка стоит на двух колёсах и ножке.
const LEG_Z := 0.52
const LEG_HEIGHT := TRAY_FLOOR_Y - FLOOR_THICKNESS * 0.5
const FOOT_SIZE := Vector3(0.20, 0.035, 0.16)

## Ручки: тонкие бруски от заднего борта вверх-назад, с тёмными наконечниками.
const HANDLE_X := 0.30
const HANDLE_Y := 0.52
const HANDLE_Z := 0.72
const HANDLE_LENGTH := 0.70
const HANDLE_TILT_DEG := -8.0
const GRIP_SIZE := Vector3(0.075, 0.09, 0.18)

## Качение: тачка держится впереди игрока (центр кузова) и плавно его догоняет.
const PUSH_DISTANCE := 1.7
## 1/с: доля оставшегося расстояния, которую тачка проходит за секунду.
const PUSH_FOLLOW := 9.0
## 1/с: скорость доворота кузова по курсу игрока.
const PUSH_TURN := 9.0

## Груз в кузове: две колонки по три слота (6 = MAX_ITEMS).
const CARGO_SLOT_XS: Array[float] = [-0.18, 0.18]
const CARGO_SLOT_ZS: Array[float] = [-0.24, 0.0, 0.24]
## Верх настила дна: на него встают коробки и бутылки.
const CARGO_FLOOR_Y := 0.465
## Бутылка — цилиндр радиусом 0.5 и высотой 1, масштабируется до 10×24 см.
const CARGO_BOTTLE_SCALE := Vector3(0.10, 0.24, 0.10)
## Всё прочее (мешки, доски, тара) — небольшой ящичек.
const CARGO_BOX_SCALE := Vector3(0.22, 0.19, 0.22)

## Палитра груза в тон долине (бутылки берут цвет стекла из HeldItemModels).
const CARGO_SACK := Color(0.78, 0.68, 0.48)
const CARGO_WOOD := Color(0.55, 0.40, 0.24)
const CARGO_ROPE := Color(0.86, 0.80, 0.62)
const SACK_IDS: Array[String] = ["rye_seeds", "rye_flour", "fertilizer"]
const WOOD_IDS: Array[String] = ["pine_wood", "birch_wood", "firewood"]
const ROPE_IDS: Array[String] = ["rope", "hemp_rope"]

## Цвет стекла по сорту — тот же, что у бутылки в руках.
const HeldItemModelsScript := preload("res://entities/player/held_item_models.gd")

## Груз в порядке погрузки. Дубликаты — это и есть «стопка».
var items: Array[String] = []

var _wood_light: StandardMaterial3D
var _wood_dark: StandardMaterial3D
var _wood_edge: StandardMaterial3D
var _metal: StandardMaterial3D

## Кто катит тачку (Player). null — тачка стоит на месте.
var _pusher: Node3D = null
## Угол прокрутки колёс (радианы) от пройденного пути.
var _wheel_spin := 0.0
var _spokes: MultiMesh
var _spoke_centers: Array[Vector3] = []
var _spoke_angles: Array[float] = []

## Груз: бутылки — цилиндры стекла, прочее — коробки (по MultiMesh на слой).
var _cargo_bottles: MultiMesh
var _cargo_goods: MultiMesh

## ValleyBuilder: у него берём высоту рельефа. Ищем вверх по дереву, кэшируем.
var _builder: Node = null


func _ready() -> void:
	super._ready()
	add_to_group(HANDCART_GROUP)
	add_to_group(CART_GROUP)
	collision_layer = PHYS_LAYER
	# Тачка не толкает другие тела: она сама едет вслед за игроком.
	collision_mask = 0
	_build_materials()
	_build_cart()
	_build_cargo_layer()
	_build_collision()
	_refresh_cargo()
	# Крафт, любая мутация мира и загрузка сейва — повод перечитать состояние.
	EventBus.machine_crafted.connect(_on_machine_crafted)
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(_refresh_visibility)
	_refresh_visibility()


func _exit_tree() -> void:
	# Шина — автолоад: без отписки сигналы держали бы освобождённый узел.
	if EventBus.machine_crafted.is_connected(_on_machine_crafted):
		EventBus.machine_crafted.disconnect(_on_machine_crafted)
	if EventBus.state_changed.is_connected(_on_state_changed):
		EventBus.state_changed.disconnect(_on_state_changed)
	if EventBus.game_loaded.is_connected(_refresh_visibility):
		EventBus.game_loaded.disconnect(_refresh_visibility)


## true — тачка собрана на верстаке и должна стоять в долине.
func is_built() -> bool:
	return (WorldState.machines_built as Array).has(HANDCART_MACHINE_ID)


# ---------------------------------------------------------------------------
# Хранилище
# ---------------------------------------------------------------------------

## Положить предмет в кузов. false — кузов полон или id пустой.
func add_item(item_id: String) -> bool:
	if item_id.is_empty() or is_full():
		return false
	items.append(item_id)
	_refresh_cargo()
	return true


## Достать предмет: последний по порядку погрузки, либо (если указан item_id)
## последний предмет этого вида. Возвращает id ("" — такого предмета нет).
func take_item(item_id: String = "") -> String:
	if items.is_empty():
		return ""
	var index := items.size() - 1
	if not item_id.is_empty():
		index = items.rfind(item_id)
		if index < 0:
			return ""
	var taken := items[index]
	items.remove_at(index)
	_refresh_cargo()
	return taken


func count_of(item_id: String) -> int:
	var total := 0
	for stored in items:
		if stored == item_id:
			total += 1
	return total


func has_item(item_id: String) -> bool:
	return count_of(item_id) > 0


func cargo_total() -> int:
	return items.size()


func is_full() -> bool:
	return items.size() >= max_items


## Сводка для подсказки: «бутылка кваса ×6, земляника ×2 …» (не больше трёх видов).
func cargo_summary() -> String:
	if items.is_empty():
		return "пусто"
	var counts := {}
	var order: Array[String] = []
	for stored in items:
		if not counts.has(stored):
			order.append(stored)
		counts[stored] = int(counts.get(stored, 0)) + 1
	var parts: Array[String] = []
	for item_id in order:
		parts.append("%s ×%d" % [_item_name(item_id), int(counts[item_id])])
		if parts.size() >= 3:
			break
	var text := ", ".join(parts)
	if order.size() > 3:
		text += " …"
	return text


# ---------------------------------------------------------------------------
# Взаимодействие ([E] / [R])
# ---------------------------------------------------------------------------

func get_prompt(player: Node) -> String:
	if not is_built():
		return ""
	var count := "%d/%d" % [items.size(), max_items]
	if _is_pushing(player):
		return "[E] Отпустить тачку"
	if _is_carrying(player):
		if is_full():
			return "[E] Тачка полна (%s)" % count
		return "[E] Положить в тачку (%s)" % count
	if _pusher != null:
		return ""
	return "[E] Взять тачку за ручки"


func get_alt_prompt(player: Node) -> String:
	if not is_built():
		return ""
	if _is_pushing(player):
		return ""
	if _is_carrying(player):
		return "[R] Катить тачку"
	if _pusher != null:
		return ""
	if items.is_empty():
		return ""
	return "[R] Достать: %s" % _item_name(items[items.size() - 1])


func interact(player: Node) -> void:
	if not is_built():
		return
	if _is_pushing(player):
		_stop_pushing()
		return
	if _is_carrying(player):
		_store_held_item(player)
		return
	_start_pushing(player)


func alt_interact(player: Node) -> void:
	if not is_built():
		return
	if _is_pushing(player):
		_stop_pushing()
		return
	if _is_carrying(player):
		_start_pushing(player)
		return
	_take_last_to_hands(player)


## [E] с ношей: переложить предмет из рук в кузов.
func _store_held_item(player: Node) -> void:
	var carry := _carry_of(player)
	if carry == null or not bool(carry.call("is_carrying")):
		return
	if is_full():
		EventBus.notification.emit("Тачка полна (%d/%d)" % [items.size(), max_items])
		return
	var held := String(carry.get("carried_item_id"))
	if not add_item(held):
		EventBus.notification.emit("Тачка полна (%d/%d)" % [items.size(), max_items])
		return
	carry.call("consume_carried")
	EventBus.notification.emit("В тачку: %s (%d/%d)" % [
		_item_name(held), items.size(), max_items,
	])


## [R] с пустыми руками: последний предмет из кузова — в руки.
func _take_last_to_hands(player: Node) -> void:
	var carry := _carry_of(player)
	if carry == null:
		return
	if items.is_empty():
		EventBus.notification.emit("Тачка пуста")
		return
	var item_id := items[items.size() - 1]
	if not bool(carry.call("pick_up", item_id)):
		EventBus.notification.emit("Не удалось взять %s" % _item_name(item_id))
		return
	take_item(item_id)
	EventBus.notification.emit("Из тачки: %s" % _item_name(item_id))


## Пока тачку катят, игрок может смотреть мимо неё (она впереди и ниже линии
## взгляда). [E]/[R] всё равно отпускают тачку — но только если прицел не занят
## другим объектом: тогда событие уже обработано его interact(), и мы его не видим.
func _unhandled_input(event: InputEvent) -> void:
	if _pusher == null:
		return
	if not event.is_action_pressed("interact") and not event.is_action_pressed("alt_interact"):
		return
	if _pusher.has_method("get_focus_target"):
		var focus: Variant = _pusher.call("get_focus_target")
		if focus != null and focus != self:
			return
	_stop_pushing()
	get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# Качение
# ---------------------------------------------------------------------------

## Взяться за ручки: тачка встаёт впереди игрока и едет за ним до отпускания.
func _start_pushing(player: Node) -> void:
	if not (player is Node3D):
		return
	if _pusher != null and _pusher != player:
		EventBus.notification.emit("Тачку уже катят")
		return
	_pusher = player as Node3D
	EventBus.notification.emit("Тачка катится за вами — [E] отпустить")


## Отпустить тачку: она остаётся стоять на земле там, где её оставили.
func _stop_pushing() -> void:
	if _pusher == null:
		return
	_pusher = null
	var at := global_position
	at.y = _ground_height(at.x, at.z)
	global_position = at
	EventBus.notification.emit("Тачка отпущена")


func _is_pushing(player: Node) -> bool:
	return _pusher != null and _pusher == player


func _physics_process(delta: float) -> void:
	if _pusher == null:
		return
	if not is_instance_valid(_pusher) or not _pusher.is_inside_tree() \
			or not is_inside_tree() or not is_built():
		_pusher = null
		return

	var forward := _flat_forward(_pusher)
	var target := _pusher.global_position + forward * PUSH_DISTANCE

	# Сглаживание по кадру, не зависящее от FPS: на поворотах тачка не
	# телепортируется, но и не отстаёт на бегу.
	var weight := clampf(1.0 - exp(-PUSH_FOLLOW * delta), 0.0, 1.0)
	var from := global_position
	var next := from.lerp(target, weight)
	next.y = _ground_height(next.x, next.z)
	global_position = next

	# Кузов смотрит по курсу игрока: передок тачки — локальная -Z.
	var yaw := atan2(-forward.x, -forward.z)
	rotation.y = lerp_angle(rotation.y, yaw, clampf(1.0 - exp(-PUSH_TURN * delta), 0.0, 1.0))

	# Колёса крутятся от пройденного пути: смещение берём в локальной системе
	# тачки, поэтому задний ход крутит их в обратную сторону.
	var local := global_transform.basis.inverse() * (next - from)
	_spin_wheels(local.z / WHEEL_RADIUS)


## Прокрутить колёса на угол (радианы). Путь вперёд (local z < 0) даёт
## отрицательный угол — спицы крутятся «вперёд», как у настоящего колеса.
func _spin_wheels(radians: float) -> void:
	if absf(radians) < 0.00001:
		return
	_wheel_spin = fmod(_wheel_spin + radians, TAU)
	_update_spokes()


func _flat_forward(node: Node3D) -> Vector3:
	var forward := -node.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		return Vector3.FORWARD
	return forward.normalized()


func _carry_of(player: Node) -> Node:
	if player == null or not is_instance_valid(player):
		return null
	var carry: Variant = player.get("carry")
	return carry as Node


func _is_carrying(player: Node) -> bool:
	var carry := _carry_of(player)
	return carry != null and bool(carry.call("is_carrying"))


# ---------------------------------------------------------------------------
# Рельеф: высота берётся у ValleyBuilder.terrain_height
# ---------------------------------------------------------------------------

func _ground_height(x: float, z: float) -> float:
	if _builder == null or not is_instance_valid(_builder):
		_builder = _find_builder()
	if _builder == null:
		return 0.0
	return float(_builder.call("terrain_height", x, z))


func _find_builder() -> Node:
	var node: Node = get_parent()
	while node != null:
		var builder := node.get_node_or_null("ValleyBuilder")
		if builder != null and builder.has_method("terrain_height"):
			return builder
		node = node.get_parent()
	return null


# ---------------------------------------------------------------------------
# Модель
# ---------------------------------------------------------------------------

func _build_materials() -> void:
	_wood_light = _material(WOOD_LIGHT, 0.88)
	_wood_dark = _material(WOOD_DARK, 0.92)
	_wood_edge = _material(WOOD_EDGE, 0.9)
	_metal = _material(METAL_COLOR, 0.55, 0.5)


func _material(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


## Кузов, ручки, ножка и колёса. Всё — дети одного Node3D "Visual", поэтому
## visible корневого тела скрывает модель целиком, а коллизия живёт отдельно.
func _build_cart() -> void:
	var visual := Node3D.new()
	visual.name = "Visual"
	add_child(visual)

	_merge = {}
	_build_tray(visual)
	_build_handles(visual)
	_build_support_leg(visual)
	_build_wheels(visual)
	_commit_mesh(visual, "Body")


func _build_tray(root: Node3D) -> void:
	# Подрамник: продольные и поперечные балки под дном.
	for side: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.06, 0.045, TRAY_LENGTH - 0.04),
			Vector3(side * 0.28, TRAY_FLOOR_Y - FLOOR_THICKNESS * 0.5 - 0.022, TRAY_Z), _wood_dark)
	for z_off: float in [-0.40, 0.38, WHEEL_Z]:
		_add_box(root, Vector3(TRAY_WIDTH - 0.06, 0.04, 0.055),
			Vector3(0.0, TRAY_FLOOR_Y - FLOOR_THICKNESS * 0.5 - 0.020, TRAY_Z + z_off), _wood_dark)
	# Ось крепится к подрамнику через деревянные подушки.
	for side: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.06, 0.13, 0.08),
			Vector3(side * 0.36, WHEEL_Y + 0.065, WHEEL_Z), _wood_dark)

	# Днище и пять досок настила поверх него.
	_add_box(root, Vector3(TRAY_WIDTH, FLOOR_THICKNESS, TRAY_LENGTH),
		Vector3(0.0, TRAY_FLOOR_Y, TRAY_Z), _wood_dark)
	var plank_y := TRAY_FLOOR_Y + FLOOR_THICKNESS * 0.5 + 0.010
	for i in 5:
		var x := (float(i) - 2.0) * 0.162
		_add_box(root, Vector3(0.154, 0.020, TRAY_LENGTH - 0.04),
			Vector3(x, plank_y, TRAY_Z), _wood_light)

	# Борта: по три горизонтальные доски на сторону.
	var bottom_y := TRAY_FLOOR_Y + FLOOR_THICKNESS * 0.5
	var side_x := TRAY_WIDTH * 0.5 + SIDE_THICKNESS * 0.5
	var board_h := 0.078
	var board_gap := 0.013
	for side: float in [-1.0, 1.0]:
		for row in 3:
			var y := bottom_y + board_h * 0.5 + float(row) * (board_h + board_gap)
			_add_box(root, Vector3(SIDE_THICKNESS, board_h, TRAY_LENGTH),
				Vector3(side * side_x, y, TRAY_Z), _wood_light)
	# Передний и задний борта: по две доски.
	var end_h := 0.122
	for end_sign: float in [-1.0, 1.0]:
		var z := TRAY_Z + end_sign * (TRAY_LENGTH * 0.5 + SIDE_THICKNESS * 0.5)
		for row in 2:
			var y := bottom_y + end_h * 0.5 + float(row) * (end_h + 0.012)
			_add_box(root, Vector3(TRAY_WIDTH, end_h, SIDE_THICKNESS),
				Vector3(0.0, y, z), _wood_light)

	# Верхний обод по всем четырём бортам.
	var top_y := bottom_y + SIDE_HEIGHT + 0.014
	for side: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.058, 0.034, TRAY_LENGTH + 0.10),
			Vector3(side * side_x, top_y, TRAY_Z), _wood_edge)
	for end_sign: float in [-1.0, 1.0]:
		var z := TRAY_Z + end_sign * (TRAY_LENGTH * 0.5 + 0.015)
		_add_box(root, Vector3(TRAY_WIDTH + 0.10, 0.034, 0.058),
			Vector3(0.0, top_y, z), _wood_edge)

	# Угловые стойки-столбики со скруглёнными шапками.
	var corner_x := side_x + 0.030
	for cxs: float in [-1.0, 1.0]:
		for czs: float in [-1.0, 1.0]:
			var cz := TRAY_Z + czs * (TRAY_LENGTH * 0.5 + 0.015)
			var post_top := top_y + 0.022
			var post_h := post_top - bottom_y
			_add_cylinder(root, Vector3(cxs * corner_x, bottom_y + post_h * 0.5, cz),
				0.026, 0.032, post_h, _wood_dark, Vector3.ZERO, "CornerPost")
			_add_sphere(root, Vector3(cxs * corner_x, post_top, cz), 0.034, _wood_dark)

	# Металлические полосы-оковки на бортах и деревянные штифты.
	for side: float in [-1.0, 1.0]:
		for z_off: float in [-0.40, 0.40]:
			_add_box(root, Vector3(0.010, SIDE_HEIGHT + 0.03, 0.052),
				Vector3(side * (side_x + SIDE_THICKNESS * 0.5 + 0.003),
					bottom_y + SIDE_HEIGHT * 0.5, TRAY_Z + z_off), _metal)
			for row in 2:
				var peg_y := bottom_y + 0.065 + float(row) * 0.13
				_add_sphere(root, Vector3(side * (side_x + SIDE_THICKNESS * 0.5 + 0.009),
					peg_y, TRAY_Z + z_off), 0.0065, _wood_edge)


func _build_handles(root: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		var hx := side * HANDLE_X
		# Скруглённый деревянный брус-рукоять с лёгким сужением к хвату.
		_add_cylinder(root, Vector3(hx, HANDLE_Y, HANDLE_Z), 0.022, 0.028,
			HANDLE_LENGTH, _wood_dark, Vector3(90.0 + HANDLE_TILT_DEG, 0.0, 0.0), "HandleShaft")
		# Металлическая пластина-крепление на заднем борту.
		_add_box(root, Vector3(0.085, 0.11, 0.014), Vector3(hx, 0.487, 0.457), _metal)
		for px: float in [-0.028, 0.028]:
			_add_sphere(root, Vector3(hx + px, 0.487, 0.466), 0.007, _wood_edge)
		# Хват: скруглённая деревянная ручка с металлической обоймой и торцевыми шариками.
		var grip_y := HANDLE_Y + (1.070 - HANDLE_Z) * 0.1405
		_add_cylinder(root, Vector3(hx, grip_y, 1.070), 0.043, 0.043, 0.10,
			_wood_edge, Vector3(90.0, 0.0, 0.0), "Grip")
		_add_sphere(root, Vector3(hx, grip_y, 1.020), 0.043, _wood_edge)
		_add_sphere(root, Vector3(hx, grip_y, 1.120), 0.043, _wood_edge)
		_add_cylinder(root, Vector3(hx, grip_y, 0.972), 0.049, 0.049, 0.018,
			_metal, Vector3(90.0, 0.0, 0.0))


func _build_support_leg(root: Node3D) -> void:
	# Двухъярусная пятка: широкая тёмная подошва и светлая накладка.
	_add_box(root, FOOT_SIZE, Vector3(0.0, FOOT_SIZE.y * 0.5, LEG_Z), _wood_dark)
	_add_box(root, Vector3(FOOT_SIZE.x * 0.8, 0.018, FOOT_SIZE.z * 0.8),
		Vector3(0.0, FOOT_SIZE.y + 0.006, LEG_Z), _wood_edge)
	var foot_top := FOOT_SIZE.y + 0.018
	var leg_h := LEG_HEIGHT - foot_top + 0.01
	_add_cylinder(root, Vector3(0.0, foot_top + leg_h * 0.5, LEG_Z),
		0.036, 0.046, leg_h, _wood_dark, Vector3.ZERO, "SupportLeg")
	# Металлические обоймы-кольца на ножке.
	_add_cylinder(root, Vector3(0.0, foot_top + 0.030, LEG_Z),
		0.050, 0.050, 0.024, _metal)
	_add_cylinder(root, Vector3(0.0, LEG_HEIGHT - 0.012, LEG_Z),
		0.047, 0.052, 0.024, _metal)


func _build_wheels(root: Node3D) -> void:
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = RIM_INNER_RADIUS
	rim_mesh.outer_radius = RIM_OUTER_RADIUS
	rim_mesh.rings = GraphicsSettings.seg(24)
	rim_mesh.ring_segments = GraphicsSettings.seg(8)
	var tyre_mesh := TorusMesh.new()
	tyre_mesh.inner_radius = TYRE_INNER_RADIUS
	tyre_mesh.outer_radius = TYRE_OUTER_RADIUS
	tyre_mesh.rings = GraphicsSettings.seg(24)
	tyre_mesh.ring_segments = GraphicsSettings.seg(6)
	var side_basis := Basis.from_euler(Vector3(0.0, 0.0, PI * 0.5))
	for side: float in [-1.0, 1.0]:
		var center := Vector3(side * WHEEL_X, WHEEL_Y, WHEEL_Z)
		# Деревянный обод и железная шина уходят в общий меш по материалам.
		_append_mesh(_wood_edge, rim_mesh, Transform3D(side_basis, center))
		_append_mesh(_metal, tyre_mesh, Transform3D(side_basis, center))
		# Ступица с металлическими колпаками.
		_add_cylinder(root, center, HUB_RADIUS, HUB_RADIUS + 0.004, 0.095,
			_wood_dark, Vector3(0.0, 0.0, 90.0))
		_add_cylinder(root, Vector3(side * (WHEEL_X + 0.054), WHEEL_Y, WHEEL_Z),
			0.034, 0.036, 0.026, _metal, Vector3(0.0, 0.0, 90.0))
		_add_cylinder(root, Vector3(side * (WHEEL_X - 0.054), WHEEL_Y, WHEEL_Z),
			0.032, 0.032, 0.022, _metal, Vector3(0.0, 0.0, 90.0))

	# Спицы — один меш-«паук» на колесо, два экземпляра MultiMesh; при качении
	# трансформы экземпляров пересчитываются (поворот вокруг оси колеса).
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _spokes_mesh()
	multimesh.instance_count = 2
	var index := 0
	for side: float in [-1.0, 1.0]:
		var center := Vector3(side * WHEEL_X, WHEEL_Y, WHEEL_Z)
		_spoke_centers.append(center)
		_spoke_angles.append(0.0)
		multimesh.set_instance_transform(index, _spoke_transform(center, 0.0))
		index += 1
	var spokes := MultiMeshInstance3D.new()
	spokes.name = "Spokes"
	spokes.multimesh = multimesh
	spokes.material_override = _wood_dark
	root.add_child(spokes)
	_spokes = multimesh

	# Ось между колёсами.
	var axle_mesh := CylinderMesh.new()
	axle_mesh.top_radius = 0.028
	axle_mesh.bottom_radius = 0.028
	axle_mesh.height = WHEEL_X * 2.0 + 0.08
	axle_mesh.radial_segments = GraphicsSettings.seg(12)
	axle_mesh.rings = 1
	_append_mesh(_metal, axle_mesh, Transform3D(side_basis, Vector3(0.0, WHEEL_Y, WHEEL_Z)))


## Меш спиц одного колеса вокруг локального центра (плоскость YZ, ось — X):
## все 8 спиц в одном ArrayMesh, чтобы MultiMesh крутил колесо одним трансформом.
func _spokes_mesh() -> ArrayMesh:
	var spoke := CylinderMesh.new()
	spoke.top_radius = 0.011
	spoke.bottom_radius = 0.018
	spoke.height = SPOKE_LENGTH
	spoke.radial_segments = GraphicsSettings.seg(6)
	spoke.rings = 1
	var arrays: Array = spoke.surface_get_arrays(0)
	var src_v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var src_n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var src_i: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var indices := PackedInt32Array()
	for step in SPOKES_PER_WHEEL:
		var angle := TAU * float(step) / float(SPOKES_PER_WHEEL) + PI / float(SPOKES_PER_WHEEL)
		var basis := Basis(Vector3.RIGHT, angle)
		var offset := basis * Vector3(0.0, SPOKE_MID_RADIUS, 0.0)
		var base := verts.size()
		for i in src_v.size():
			verts.append(basis * src_v[i] + offset)
			norms.append((basis * src_n[i]).normalized())
		for k in src_i:
			indices.append(base + k)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh


func _spoke_transform(center: Vector3, angle: float) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, angle), center)


## Спицы крутятся вместе с колесом: угол = пройденный путь / радиус.
func _update_spokes() -> void:
	if _spokes == null:
		return
	for index in _spoke_angles.size():
		_spokes.set_instance_transform(index,
			_spoke_transform(_spoke_centers[index], _spoke_angles[index] + _wheel_spin))


## Накопить примитив в общий меш материала (вершины/нормали/индексы).
func _append_mesh(material: StandardMaterial3D, mesh: Mesh, xform: Transform3D) -> void:
	var part: Array = _merge.get(material, [])
	if part.is_empty():
		part = [PackedVector3Array(), PackedVector3Array(), PackedInt32Array()]
	var verts: PackedVector3Array = part[0]
	var norms: PackedVector3Array = part[1]
	var indices: PackedInt32Array = part[2]
	var arrays: Array = mesh.surface_get_arrays(0)
	var src_v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var src_n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var src_i = arrays[Mesh.ARRAY_INDEX]
	var base := verts.size()
	for i in src_v.size():
		verts.append(xform * src_v[i])
		norms.append((xform.basis * src_n[i]).normalized())
	if src_i != null and (src_i as PackedInt32Array).size() > 0:
		for k in src_i:
			indices.append(base + int(k))
	else:
		for i in src_v.size():
			indices.append(base + i)
	part[0] = verts
	part[1] = norms
	part[2] = indices
	_merge[material] = part


## Собрать все накопленные детали в один MeshInstance3D: одна поверхность на материал.
func _commit_mesh(root: Node3D, node_name: String) -> void:
	var mesh := ArrayMesh.new()
	for material: StandardMaterial3D in _merge:
		var part: Array = _merge[material]
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = part[0]
		arrays[Mesh.ARRAY_NORMAL] = part[1]
		arrays[Mesh.ARRAY_INDEX] = part[2]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	_merge.clear()
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	root.add_child(instance)


func _add_box(_root: Node3D, size: Vector3, position: Vector3,
		material: StandardMaterial3D, rotation_degrees_value := Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_append_mesh(material, mesh,
		Transform3D(Basis.from_euler(rotation_degrees_value * (PI / 180.0)), position))


func _add_cylinder(_root: Node3D, position: Vector3, top_radius: float, bottom_radius: float,
		height: float, material: StandardMaterial3D, rotation_degrees_value := Vector3.ZERO,
		_node_name := "") -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = GraphicsSettings.seg(12)
	mesh.rings = 1
	_append_mesh(material, mesh,
		Transform3D(Basis.from_euler(rotation_degrees_value * (PI / 180.0)), position))


func _add_sphere(_root: Node3D, position: Vector3, radius: float,
		material: StandardMaterial3D) -> void:
	# Мелким шарикам (штифты, заклёпки) хватает пары колец, крупным — побольше.
	var radial := 10
	var rings := 5
	if radius <= 0.01:
		radial = 5
		rings = 2
	elif radius <= 0.02:
		radial = 6
		rings = 3
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = GraphicsSettings.seg(radial)
	mesh.rings = rings
	_append_mesh(material, mesh, Transform3D(Basis.IDENTITY, position))


func _build_collision() -> void:
	# Коробка по кузову и колёсам: ручки торчат наружу, но игроку достаточно
	# упираться в саму тачку, а не в тонкие бруски.
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.02, 0.76, 1.22)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 0.38, -0.02)
	add_child(collision)


# ---------------------------------------------------------------------------
# Груз в кузове
# ---------------------------------------------------------------------------

## Два MultiMesh-слоя груза: бутылки (цилиндр стекла) и коробки. Пустые на
## старте, наполняются в _refresh_cargo() при каждом изменении items.
func _build_cargo_layer() -> void:
	var material := _vertex_color_material()

	var bottle_mesh := CylinderMesh.new()
	bottle_mesh.top_radius = 0.5
	bottle_mesh.bottom_radius = 0.5
	bottle_mesh.height = 1.0
	bottle_mesh.radial_segments = 10
	bottle_mesh.rings = 1
	_cargo_bottles = MultiMesh.new()
	_cargo_bottles.transform_format = MultiMesh.TRANSFORM_3D
	_cargo_bottles.use_colors = true
	_cargo_bottles.mesh = bottle_mesh
	_cargo_bottles.instance_count = 0
	add_child(_cargo_layer("CargoBottles", _cargo_bottles, material))

	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3.ONE
	_cargo_goods = MultiMesh.new()
	_cargo_goods.transform_format = MultiMesh.TRANSFORM_3D
	_cargo_goods.use_colors = true
	_cargo_goods.mesh = box_mesh
	_cargo_goods.instance_count = 0
	add_child(_cargo_layer("CargoGoods", _cargo_goods, material))


func _cargo_layer(node_name: String, multimesh: MultiMesh,
		material: Material) -> MultiMeshInstance3D:
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Груз живёт внутри кузова; AABB фиксированный — не пересчитывается каждый кадр.
	instance.custom_aabb = AABB(Vector3(-0.4, 0.42, -0.6), Vector3(0.8, 0.4, 1.0))
	return instance


## Один материал на оба слоя: цвет берётся из instance color MultiMesh.
func _vertex_color_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.85
	return material


## Пересобрать видимый груз. Вызывается только при изменениях items.
func _refresh_cargo() -> void:
	if _cargo_bottles == null or _cargo_goods == null:
		return
	var bottle_count := 0
	var goods_count := 0
	for item_id in items:
		if _is_bottle(item_id):
			bottle_count += 1
		else:
			goods_count += 1
	_cargo_bottles.instance_count = bottle_count
	_cargo_goods.instance_count = goods_count

	var bottle_index := 0
	var goods_index := 0
	for index in items.size():
		var item_id := items[index]
		var slot := index % (CARGO_SLOT_XS.size() * CARGO_SLOT_ZS.size())
		var column := slot % CARGO_SLOT_XS.size()
		var row := floori(float(slot) / float(CARGO_SLOT_XS.size()))
		var at := Vector3(CARGO_SLOT_XS[column], 0.0, TRAY_Z + CARGO_SLOT_ZS[row])
		if _is_bottle(item_id):
			at.y = CARGO_FLOOR_Y + CARGO_BOTTLE_SCALE.y * 0.5
			_cargo_bottles.set_instance_transform(bottle_index,
				Transform3D(Basis.from_scale(CARGO_BOTTLE_SCALE), at))
			_cargo_bottles.set_instance_color(bottle_index, _cargo_color(item_id))
			bottle_index += 1
		else:
			at.y = CARGO_FLOOR_Y + CARGO_BOX_SCALE.y * 0.5
			_cargo_goods.set_instance_transform(goods_index,
				Transform3D(Basis.from_scale(CARGO_BOX_SCALE), at))
			_cargo_goods.set_instance_color(goods_index, _cargo_color(item_id))
			goods_index += 1


## Бутылка (готовый квас, уксус, пустая тара) — рисуем стеклом, а не коробкой.
func _is_bottle(item_id: String) -> bool:
	return HeldItemModelsScript.BOTTLE_COLORS.has(item_id)


## Цвет груза: стекло по сорту, мешки/доски/верёвка — своими оттенками,
## незнакомый предмет — стабильный пастельный цвет из его id.
func _cargo_color(item_id: String) -> Color:
	if HeldItemModelsScript.BOTTLE_COLORS.has(item_id):
		var spec: Array = HeldItemModelsScript.BOTTLE_COLORS[item_id]
		return spec[0]
	if SACK_IDS.has(item_id):
		return CARGO_SACK
	if WOOD_IDS.has(item_id):
		return CARGO_WOOD
	if ROPE_IDS.has(item_id):
		return CARGO_ROPE
	var hue := float(absi(item_id.hash()) % 360) / 360.0
	return Color.from_hsv(hue, 0.42, 0.82)


func _item_name(item_id: String) -> String:
	var item: ItemData = Registry.get_item(item_id)
	if item != null and not item.display_name.is_empty():
		return item.display_name
	return item_id.replace("_", " ")


# ---------------------------------------------------------------------------
# Видимость по состоянию мира
# ---------------------------------------------------------------------------

func _on_machine_crafted(machine_id: String) -> void:
	if machine_id == HANDCART_MACHINE_ID:
		_refresh_visibility()


func _on_state_changed(_topic: String) -> void:
	_refresh_visibility()


## Пока тачка не собрана, её не видно и она не мешает физике: гасим и меши, и
## формы коллайдера, и слой. После крафта/загрузки сейва всё возвращается.
func _refresh_visibility() -> void:
	var built := is_built()
	visible = built
	collision_layer = PHYS_LAYER if built else 0
	for child in get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = not built
	if not built and _pusher != null:
		_pusher = null
