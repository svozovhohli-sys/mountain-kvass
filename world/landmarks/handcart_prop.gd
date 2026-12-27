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
## Переносной ящик — физическое тело мира, а не строка в кузове тачки.
const CRATE_ID := "kvass_crate"

## Сколько предметов влезает в кузов.
const MAX_ITEMS := 10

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
## Спицы: 4 на колесо, по 45°, в плоскости YZ (ось колеса — X).
const SPOKES_PER_WHEEL := 4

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

## Груз в кузове: две колонки по пять слотов (10 = MAX_ITEMS).
const CARGO_SLOT_XS: Array[float] = [-0.18, 0.18]
const CARGO_SLOT_ZS: Array[float] = [-0.34, -0.17, 0.0, 0.17, 0.34]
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
	return items.size() >= MAX_ITEMS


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
	var count := "%d/%d" % [items.size(), MAX_ITEMS]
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
		return "[R] Отпустить тачку"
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
		EventBus.notification.emit("Тачка полна (%d/%d)" % [items.size(), MAX_ITEMS])
		return
	var held := String(carry.get("carried_item_id"))
	var meta: Dictionary = {}
	var raw_meta: Variant = carry.get("carried_meta")
	if raw_meta is Dictionary:
		meta = raw_meta
	# Переносной ящик — отдельное физическое тело, а не строка в кузове.
	if held == CRATE_ID or bool(meta.get("world_object", false)):
		EventBus.notification.emit("Ящик в тачку не грузится — поставьте его [F]")
		return
	if not add_item(held):
		EventBus.notification.emit("Тачка полна (%d/%d)" % [items.size(), MAX_ITEMS])
		return
	carry.call("consume_carried")
	EventBus.notification.emit("В тачку: %s (%d/%d)" % [
		_item_name(held), items.size(), MAX_ITEMS,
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

	_build_tray(visual)
	_build_handles(visual)
	_build_support_leg(visual)
	_build_wheels(visual)


func _build_tray(root: Node3D) -> void:
	# Дно и три доски настила: кузов читается собранным из досок, а не плитой.
	_add_box(root, Vector3(TRAY_WIDTH, FLOOR_THICKNESS, TRAY_LENGTH),
		Vector3(0.0, TRAY_FLOOR_Y, TRAY_Z), _wood_light)
	var plank_y := TRAY_FLOOR_Y + FLOOR_THICKNESS * 0.5 + 0.008
	for x: float in [-0.27, 0.0, 0.27]:
		_add_box(root, Vector3(0.25, 0.02, TRAY_LENGTH - 0.04),
			Vector3(x, plank_y, TRAY_Z), _wood_edge)

	# Борта: две длинные стенки и передний/задний бортик.
	var side_y := TRAY_FLOOR_Y + FLOOR_THICKNESS * 0.5 + SIDE_HEIGHT * 0.5
	for side: float in [-1.0, 1.0]:
		_add_box(root, Vector3(SIDE_THICKNESS, SIDE_HEIGHT, TRAY_LENGTH),
			Vector3(side * (TRAY_WIDTH * 0.5 + SIDE_THICKNESS * 0.5), side_y, TRAY_Z),
			_wood_light)
	_add_box(root, Vector3(TRAY_WIDTH + SIDE_THICKNESS * 2.0, SIDE_HEIGHT, SIDE_THICKNESS),
		Vector3(0.0, side_y, TRAY_Z - TRAY_LENGTH * 0.5 - SIDE_THICKNESS * 0.5), _wood_light)
	_add_box(root, Vector3(TRAY_WIDTH + SIDE_THICKNESS * 2.0, SIDE_HEIGHT, SIDE_THICKNESS),
		Vector3(0.0, side_y, TRAY_Z + TRAY_LENGTH * 0.5 + SIDE_THICKNESS * 0.5), _wood_light)

	# Верхний обод по бортам: тёмная кромка, чтобы край не выглядел срезом.
	var rim_y := side_y + SIDE_HEIGHT * 0.5 - 0.015
	for side: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.045, 0.03, TRAY_LENGTH + 0.06),
			Vector3(side * (TRAY_WIDTH * 0.5 + SIDE_THICKNESS * 0.5), rim_y, TRAY_Z),
			_wood_edge)


func _build_handles(root: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.055, 0.055, HANDLE_LENGTH),
			Vector3(side * HANDLE_X, HANDLE_Y, HANDLE_Z), _wood_dark,
			Vector3(HANDLE_TILT_DEG, 0.0, 0.0))
		# Тёмный наконечник-хват: ручки заметны издалека и не «спички».
		_add_box(root, GRIP_SIZE,
			Vector3(side * HANDLE_X, HANDLE_Y + 0.09, HANDLE_Z + HANDLE_LENGTH * 0.5),
			_wood_edge)


func _build_support_leg(root: Node3D) -> void:
	_add_box(root, Vector3(0.08, LEG_HEIGHT, 0.08),
		Vector3(0.0, LEG_HEIGHT * 0.5, LEG_Z), _wood_dark)
	_add_box(root, FOOT_SIZE, Vector3(0.0, FOOT_SIZE.y * 0.5, LEG_Z), _wood_edge)


func _build_wheels(root: Node3D) -> void:
	# Обод — низкополигональный тор, повёрнутый осью вдоль X (плоскость YZ).
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = WHEEL_RADIUS - 0.06
	rim_mesh.outer_radius = WHEEL_RADIUS
	rim_mesh.rings = 8
	rim_mesh.ring_segments = 8
	for side: float in [-1.0, 1.0]:
		var rim := MeshInstance3D.new()
		rim.name = "WheelL" if side < 0.0 else "WheelR"
		rim.mesh = rim_mesh
		rim.material_override = _wood_dark
		rim.position = Vector3(side * WHEEL_X, WHEEL_Y, WHEEL_Z)
		rim.rotation.z = PI * 0.5
		root.add_child(rim)

	# Спицы — один MultiMesh на оба колеса: 8 инстансов = 1 draw call.
	# Их трансформы пересчитываются при качении: колесо видно крутящимся.
	var spoke_mesh := BoxMesh.new()
	spoke_mesh.size = Vector3(0.04, (WHEEL_RADIUS - 0.06) * 2.0, 0.03)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = spoke_mesh
	multimesh.instance_count = 2 * SPOKES_PER_WHEEL
	var index := 0
	for side: float in [-1.0, 1.0]:
		var center := Vector3(side * WHEEL_X, WHEEL_Y, WHEEL_Z)
		for step in SPOKES_PER_WHEEL:
			var angle := PI * 0.25 + PI * 0.5 * float(step)
			_spoke_centers.append(center)
			_spoke_angles.append(angle)
			multimesh.set_instance_transform(
				index, Transform3D(Basis(Vector3.RIGHT, angle), center))
			index += 1
	var spokes := MultiMeshInstance3D.new()
	spokes.name = "Spokes"
	spokes.multimesh = multimesh
	spokes.material_override = _wood_dark
	root.add_child(spokes)
	_spokes = multimesh

	# Ось между колёсами.
	var axle_mesh := CylinderMesh.new()
	axle_mesh.top_radius = 0.035
	axle_mesh.bottom_radius = 0.035
	axle_mesh.height = WHEEL_X * 2.0 + 0.1
	axle_mesh.radial_segments = 8
	axle_mesh.rings = 1
	var axle := MeshInstance3D.new()
	axle.name = "Axle"
	axle.mesh = axle_mesh
	axle.material_override = _metal
	axle.position = Vector3(0.0, WHEEL_Y, WHEEL_Z)
	axle.rotation.z = PI * 0.5
	root.add_child(axle)


## Спицы крутятся вместе с колесом: угол = базовый + пройденный путь / радиус.
func _update_spokes() -> void:
	if _spokes == null:
		return
	for index in _spoke_angles.size():
		_spokes.set_instance_transform(index, Transform3D(
			Basis(Vector3.RIGHT, _spoke_angles[index] + _wheel_spin),
			_spoke_centers[index]))


func _add_box(root: Node3D, size: Vector3, position: Vector3,
		material: StandardMaterial3D, rotation_degrees_value := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation_degrees = rotation_degrees_value
	root.add_child(instance)
	return instance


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
