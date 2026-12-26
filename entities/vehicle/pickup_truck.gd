class_name PickupTruck
extends InteractableBase
## Старенький пикап во дворе: грузовой «склад на колёсах» между мастерской и лавкой.
##
## Зачем он нужен. Руками за один рейс до лавки уносится 1–4 бутылки, а варка
## даёт ящик (6+) — приходится бегать. Пикап собирает товар в кузов и отвозит
## его в лавку оптом:
##
##   [E]         — погрузить 1 шт. (из рук, иначе первый подходящий из инвентаря)
##   [Shift+E]   — погрузить всё выбранного вида (бутылки/дары) разом
##   [F]         — сесть за руль (рядом с машиной) и выйти обратно
##   [R]         — рейс в лавку: продать весь товар из кузова
##   [Shift+R]   — выгрузить кузов обратно в инвентарь
##
## Грузятся только «товарные» предметы: бутылки кваса/уксуса и лесные дары
## (теги bottle / sale / forage). Плюс ящик кваса, если он лежит в инвентаре.
## Вместимость кузова — MAX_ITEMS; на борту Label3D-счётчик «КУЗОВ n/24».
##
## Оптовая доставка: если в кузове ≥ WHOLESALE_MIN_BOTTLES бутылок кваса, лавка
## платит +WHOLESALE_BONUS ко всей сумме рейса. Рейс занимает TRIP_MINUTES
## игрового времени (мир тикает те же часы, что и суточный цикл).
##
## Вождение: [F] у машины — Player прячется и замирает, камера переходит на
## погоню сзади-сверху, колесо руля и скорость читаются по модели. Машина
## катится по WASD/стрелкам, плавно ложится на terrain_height (с креном и
## тангажом) и не выезжает за границы долины. [F] за рулём — высадка у двери
## водителя. Визуал собран из MultiMesh-слоёв (кузов-коробки, колёса-цилиндры,
## спицы, груз), поэтому машина стоит единицы draw call, а не десятки.

const TRUCK_GROUP := "pickup_truck"
const MAX_ITEMS := 24

## Опт: столько бутылок кваса (не уксуса) включают надбавку за объём.
const WHOLESALE_MIN_BOTTLES := 6
const WHOLESALE_BONUS := 0.10
## Длительность рейса в игровых минутах: 25 мин ≈ 28 реальных секунд дня
## (DAY_LENGTH_SECONDS = 1080 с на 24 ч).
const TRIP_MINUTES := 25.0

## id для ручного ящика (тяжёлый контейнер из CarryCrate). Из рук его не берём:
## объект мира вернулся бы на землю и получил бы «двойника» в кузове.
const CRATE_ID := "kvass_crate"

const BODY := Color(0.33, 0.43, 0.51)
const BODY_LIGHT := Color(0.43, 0.53, 0.60)
const BODY_DARK := Color(0.20, 0.26, 0.31)
const CREAM := Color(0.86, 0.79, 0.63)
const WOOD := Color(0.54, 0.36, 0.20)
const WOOD_LIGHT := Color(0.66, 0.47, 0.27)
const WOOD_DARK := Color(0.42, 0.28, 0.16)
const GLASS := Color(0.17, 0.24, 0.27)
const METAL := Color(0.58, 0.60, 0.62)
const METAL_DARK := Color(0.35, 0.37, 0.39)
const TIRE := Color(0.10, 0.10, 0.11)
const HUB := Color(0.77, 0.77, 0.73)
const LIGHT := Color(1.0, 0.90, 0.60)
const TAIL := Color(0.72, 0.17, 0.14)
const SEAT := Color(0.33, 0.22, 0.15)

# --- Колёса и габариты для вождения ---
## Радиус колеса/ширина: тележка стоит на земле, origin машины — на грунте.
const WHEEL_RADIUS := 0.42
const WHEEL_WIDTH := 0.28
const WHEEL_TRACK_HALF := 0.86
## Колёсные пары: передняя ось впереди (машина смотрит в -Z), задняя — сзади.
const WHEEL_FRONT_Z := -1.36
const WHEEL_REAR_Z := 1.36
const WHEELBASE := WHEEL_REAR_Z - WHEEL_FRONT_Z
## Четыре колеса в порядке: левое-переднее, правое-переднее, задние.
const WHEEL_LOCAL: Array[Vector3] = [
	Vector3(-WHEEL_TRACK_HALF, WHEEL_RADIUS, WHEEL_FRONT_Z),
	Vector3(WHEEL_TRACK_HALF, WHEEL_RADIUS, WHEEL_FRONT_Z),
	Vector3(-WHEEL_TRACK_HALF, WHEEL_RADIUS, WHEEL_REAR_Z),
	Vector3(WHEEL_TRACK_HALF, WHEEL_RADIUS, WHEEL_REAR_Z),
]
const TIRE_SCALE := Vector3(WHEEL_RADIUS * 2.0, WHEEL_WIDTH, WHEEL_RADIUS * 2.0)
const HUB_SCALE := Vector3(0.50, WHEEL_WIDTH + 0.04, 0.50)
const WHEEL_STATIC_COUNT := 12

# --- Езда ---
const ENTER_RANGE := 3.8
const GROUND_OFFSET := 0.02
## Высадка у двери водителя: слева от кабины (машина смотрит в -Z) и над землёй.
const EXIT_OFFSET := Vector3(-1.30, 0.0, -0.40)
const EXIT_LIFT := 0.35
const MAX_FORWARD_SPEED := 11.0
const MAX_REVERSE_SPEED := 4.5
const ENGINE_ACCEL := 5.5
const BRAKE_ACCEL := 11.0
const COAST_DRAG := 2.2
const MAX_STEER_DEG := 32.0
const STEER_RATE := 3.4
const TERRAIN_TILT_LERP := 7.0
## Границы, за которые машина не выпускает игрока (поляна/дорога/двор долины).
const DRIVE_MIN_X := -62.0
const DRIVE_MAX_X := 62.0
const DRIVE_MIN_Z := -52.0
const DRIVE_MAX_Z := 76.0

## Визуал груза: до стольких коробок показываем в кузове, остальное — счётчиком.
const MAX_VISUALS := 8
const CARGO_SLOT_XS: Array[float] = [-0.55, -0.18, 0.19, 0.56]
const CARGO_SLOT_ZS: Array[float] = [0.55, 1.25]
const CARGO_Y := 0.98
const CARGO_SCALE := Vector3(0.30, 0.30, 0.30)

const PhysPropScript := preload("res://entities/physics/phys_prop.gd")
const ShopUiScript := preload("res://ui/shop_ui.gd")
const ShopCatalogScript := preload("res://data/shop_catalog.gd")
const PackingDozenScript := preload("res://ui/minigames/packing_dozen_minigame.gd")
const MINIGAME_LAYER_GROUP := "minigame_layer"
## Качество «Дюжины» в headless (как auto_result мини-игры).
const PACKING_AUTO_QUALITY := 0.8

## Единицы груза в порядке погрузки. Дубликаты — это и есть «стопка».
var items: Array[String] = []

var _cargo_multimesh: MultiMesh
var _cargo_instance: MultiMeshInstance3D
var _counter: Label3D
var _packing: MinigameBase = null

# --- Вождение ---
## Кто за рулём (Player). null — машина стоит, погрузка/рейс как раньше.
var _driver: Node = null
var _speed := 0.0
var _steer := 0.0
var _spin := 0.0
var _pitch := 0.0
var _roll := 0.0
var _yaw := 0.0
var _wheels_mm: MultiMesh
var _spokes_mm: MultiMesh
var _drive_camera: Camera3D
var _builder: Node = null


func _ready() -> void:
	super._ready()
	add_to_group(TRUCK_GROUP)
	_build_body()
	_build_wheels()
	_build_spokes()
	_build_steering_wheel()
	_build_drive_camera()
	_build_cargo_layer()
	_build_collider()
	_refresh_cargo()
	_update_wheels()


# ---------------------------------------------------------------------------
# Посадка и езда
# ---------------------------------------------------------------------------

## Человек за рулём? HUD/подсказки могут спросить.
func is_driven() -> bool:
	return _driver != null and is_instance_valid(_driver)


## Может ли этот игрок сесть: машина свободна и он стоит рядом.
func can_enter(player: Node) -> bool:
	if is_driven() or player == null or not is_instance_valid(player):
		return false
	var body := player as Node3D
	if body == null:
		return false
	return body.global_position.distance_to(global_position) <= ENTER_RANGE


## [F] рядом с машиной: сажаем игрока. false — уже занято/далеко.
func try_enter(player: Node) -> bool:
	if not can_enter(player):
		return false
	_driver = player
	_speed = 0.0
	_steer = 0.0
	_spin = 0.0
	_pitch = 0.0
	_roll = 0.0
	_yaw = rotation.y
	if _drive_camera != null:
		_drive_camera.current = true
	player.call("enter_vehicle", self)
	EventBus.notification.emit("[WASD] Ехать · [F] Выйти")
	return true


## [F] за рулём: останавливаемся и аккуратно высаживаем у двери водителя.
func exit_vehicle(player: Node = null) -> void:
	if _driver == null:
		return
	var driver := _driver
	_driver = null
	_speed = 0.0
	_steer = 0.0
	_spin = 0.0
	if _drive_camera != null:
		_drive_camera.current = false
	var exit_point := global_transform * EXIT_OFFSET
	exit_point.y = _ground_height(exit_point.x, exit_point.z) + EXIT_LIFT
	if driver != null and is_instance_valid(driver) and driver.has_method("exit_vehicle"):
		driver.call("exit_vehicle", exit_point)
	elif player != null and is_instance_valid(player) and player.has_method("exit_vehicle"):
		player.call("exit_vehicle", exit_point)


func _physics_process(delta: float) -> void:
	if _driver == null:
		return
	if not is_instance_valid(_driver):
		_driver = null
		if _drive_camera != null:
			_drive_camera.current = false
		return

	var throttle := _drive_throttle()
	var steer_input := _drive_steer_input()

	# Газ и тормоз: если ввод направлен против хода — это торможение, а не разгон.
	if absf(throttle) > 0.01:
		var accel := ENGINE_ACCEL
		if absf(_speed) > 0.2 and signf(throttle) != signf(_speed):
			accel = BRAKE_ACCEL
		_speed += throttle * accel * delta
	else:
		_speed = move_toward(_speed, 0.0, COAST_DRAG * delta)
	_speed = clampf(_speed, -MAX_REVERSE_SPEED, MAX_FORWARD_SPEED)

	# Руль: передние колёса визуально доворачиваются туда же, куда едет машина.
	var steer_target := deg_to_rad(MAX_STEER_DEG) * steer_input
	_steer = move_toward(_steer, steer_target, STEER_RATE * delta)
	if absf(_speed) > 0.05:
		_yaw += (_speed / WHEELBASE) * tan(_steer) * delta

	var forward := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	var next := global_position + forward * _speed * delta

	# Границы долины: мягко упираемся, а не телепортируемся.
	var clamped_x := clampf(next.x, DRIVE_MIN_X, DRIVE_MAX_X)
	var clamped_z := clampf(next.z, DRIVE_MIN_Z, DRIVE_MAX_Z)
	if not is_equal_approx(clamped_x, next.x) or not is_equal_approx(clamped_z, next.z):
		_speed *= 0.4
	next.x = clamped_x
	next.z = clamped_z

	# Рельеф: высоту берём по четырём пятнам контакта, поэтому машина ложится
	# на склон целиком (тангаж/крен), а не «клюёт» носом в одну точку.
	var fl := _wheel_ground(next, forward, right, WHEEL_LOCAL[0])
	var fr := _wheel_ground(next, forward, right, WHEEL_LOCAL[1])
	var rl := _wheel_ground(next, forward, right, WHEEL_LOCAL[2])
	var rr := _wheel_ground(next, forward, right, WHEEL_LOCAL[3])
	var front_h := (fl + fr) * 0.5
	var rear_h := (rl + rr) * 0.5
	var left_h := (fl + rl) * 0.5
	var right_h := (fr + rr) * 0.5
	var ground := (fl + fr + rl + rr) * 0.25
	var pitch_target := atan2(front_h - rear_h, WHEELBASE)
	var roll_target := atan2(right_h - left_h, WHEEL_TRACK_HALF * 2.0)
	var lerp_weight := clampf(delta * TERRAIN_TILT_LERP, 0.0, 1.0)
	_pitch = lerp_angle(_pitch, pitch_target, lerp_weight)
	_roll = lerp_angle(_roll, roll_target, lerp_weight)

	global_position = Vector3(next.x, ground + GROUND_OFFSET, next.z)
	rotation = Vector3(_pitch, _yaw, _roll)

	# Игрок «в машине»: скрыт, но его позиция едет вместе с кабиной.
	if _driver is Node3D:
		(_driver as Node3D).global_position = to_global(Vector3(0.0, 0.55, -0.45))

	_spin -= _speed * delta / WHEEL_RADIUS
	_update_wheels()


func _drive_throttle() -> float:
	var value := 0.0
	if Input.is_action_pressed("move_forward") or Input.is_key_pressed(KEY_UP):
		value += 1.0
	if Input.is_action_pressed("move_back") or Input.is_key_pressed(KEY_DOWN):
		value -= 1.0
	return clampf(value, -1.0, 1.0)


func _drive_steer_input() -> float:
	var value := 0.0
	if Input.is_action_pressed("move_left") or Input.is_key_pressed(KEY_LEFT):
		value += 1.0
	if Input.is_action_pressed("move_right") or Input.is_key_pressed(KEY_RIGHT):
		value -= 1.0
	return clampf(value, -1.0, 1.0)


## Мировая высота рельефа под конкретным колесом.
func _wheel_ground(origin: Vector3, forward: Vector3, right: Vector3, local: Vector3) -> float:
	var point := origin + forward * (-local.z) + right * local.x
	return _ground_height(point.x, point.z)


## terrain_height из ValleyBuilder. Ищем вверх по дереву, кэшируем: Valley может
## быть и current_scene, и просто дочерним узлом теста.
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
# Состояние кузова
# ---------------------------------------------------------------------------

func cargo_total() -> int:
	return items.size()


func is_full() -> bool:
	return items.size() >= MAX_ITEMS


func count_of(item_id: String) -> int:
	var total := 0
	for id in items:
		if id == item_id:
			total += 1
	return total


## Сводка для подсказки: «бутылка кваса ×6, земляника ×2 …» (не больше трёх видов).
func cargo_summary() -> String:
	var counts := _counts()
	if counts.is_empty():
		return "пусто"
	var parts: Array[String] = []
	for item_id in counts:
		parts.append("%s ×%d" % [_item_name(item_id), int(counts[item_id])])
		if parts.size() >= 3:
			break
	var text := ", ".join(parts)
	if counts.size() > 3:
		text += " …"
	return text


# ---------------------------------------------------------------------------
# Погрузка
# ---------------------------------------------------------------------------

## [E]: одна единица — из рук, иначе из инвентаря. false — грузить нечего/полно.
func load_from_player(player: Node) -> bool:
	if is_full():
		EventBus.notification.emit("Кузов полон (%d/%d)" % [items.size(), MAX_ITEMS])
		return false

	var carry := _carry_of(player)
	if carry != null and bool(carry.call("is_carrying")):
		var held := String(carry.get("carried_item_id"))
		var meta: Variant = carry.get("carried_meta")
		var is_world_object := meta is Dictionary and bool((meta as Dictionary).get("world_object", false))
		if not is_loadable(held) or is_world_object or held == CRATE_ID:
			EventBus.notification.emit("В кузов грузят квас, заготовки и лесные дары")
			return false
		carry.call("consume_carried")
		items.append(held)
		_refresh_cargo()
		EventBus.notification.emit("В кузов: %s (%d/%d)" % [
			_item_name(held), items.size(), MAX_ITEMS,
		])
		return true

	var item_id := _pick_inventory_item()
	if item_id.is_empty():
		EventBus.notification.emit("Нечего грузить: квас разлит в бутылки, а дары — в инвентаре")
		return false
	if not _take_from_inventory(item_id, 1):
		return false
	items.append(item_id)
	_refresh_cargo()
	EventBus.notification.emit("В кузов: %s (%d/%d)" % [
		_item_name(item_id), items.size(), MAX_ITEMS,
	])
	return true


## [Shift+E]: погрузить всё выбранного вида — из рук и из инвентаря.
## Возвращает, сколько единиц переехало в кузов.
func load_all_from_player(player: Node) -> int:
	var moved := 0

	var carry := _carry_of(player)
	var target_id := ""
	if carry != null and bool(carry.call("is_carrying")):
		var held := String(carry.get("carried_item_id"))
		var meta: Variant = carry.get("carried_meta")
		var is_world_object := meta is Dictionary and bool((meta as Dictionary).get("world_object", false))
		if is_loadable(held) and not is_world_object and held != CRATE_ID:
			carry.call("consume_carried")
			items.append(held)
			moved += 1
			target_id = held
		else:
			EventBus.notification.emit("В кузов грузят квас, заготовки и лесные дары")
			return 0

	if target_id.is_empty():
		target_id = _pick_inventory_item()
	if target_id.is_empty():
		if moved == 0:
			EventBus.notification.emit("Нечего грузить: в инвентаре нет товара")
		return moved

	while not is_full() and _take_from_inventory(target_id, 1):
		items.append(target_id)
		moved += 1

	_refresh_cargo()
	if moved > 0:
		EventBus.notification.emit("В кузов: %s ×%d (всего %d/%d)" % [
			_item_name(target_id), moved, items.size(), MAX_ITEMS,
		])
	return moved


## [Shift+R]: вернуть весь кузов в инвентарь. Возвращает число выгруженных.
func unload_all(_player: Node = null) -> int:
	if items.is_empty():
		EventBus.notification.emit("Кузов пуст")
		return 0
	var moved := 0
	while not items.is_empty():
		var item_id: String = items.pop_back()
		var result: Dictionary = WorldState.apply_intent({
			"action": "add_item", "item_id": item_id, "qty": 1,
		})
		if not bool(result.get("ok", false)):
			# Инвентарь не принял — возвращаем единицу обратно, ничего не теряем.
			items.append(item_id)
			break
		moved += 1
	_refresh_cargo()
	if moved > 0:
		EventBus.notification.emit("Выгружено из кузова: %d шт." % moved)
	return moved


# ---------------------------------------------------------------------------
# Рейс в лавку (оптовая продажа)
# ---------------------------------------------------------------------------

## Сколько единиц в кузове лавка вообще готова взять.
func sellable_count() -> int:
	var total := 0
	for item_id in items:
		if _unit_price(item_id) > 0:
			total += 1
	return total


## Бутылки кваса (без уксуса и пустой тары) — для порога оптовой надбавки.
func bottle_units() -> int:
	var total := 0
	for item_id in items:
		if item_id.begins_with("bottle_kvass_"):
			total += 1
	return total


## Подсказка для [R] у прилавка лавки. Пустая строка — груза нет.
func shop_delivery_prompt() -> String:
	var sellable := sellable_count()
	if sellable <= 0:
		return ""
	var text := "[R] Принять груз с пикапа: %d шт." % sellable
	if bottle_units() >= WHOLESALE_MIN_BOTTLES:
		text += " (+10% за опт)"
	return text


## Рейс в лавку: продаём всё, что лавка берёт, остальное остаётся в кузове.
## Тратит TRIP_MINUTES игрового времени. Возвращает отчёт для тестов/UI.
func deliver_to_shop() -> Dictionary:
	if items.is_empty():
		EventBus.notification.emit("Кузов пуст — везти нечего")
		return {"ok": false, "error": "empty"}

	var plan := _sell_plan()
	if plan.is_empty():
		EventBus.notification.emit("Лавка не берёт груз из кузова: нужен квас или лесные дары")
		return {"ok": false, "error": "not_sellable"}

	var base_total := 0
	var units := 0
	for item_id in plan:
		var entry: Dictionary = plan[item_id]
		base_total += int(entry["qty"]) * int(entry["price"])
		units += int(entry["qty"])

	var bottles := bottle_units()
	var bonus := 0
	if bottles >= WHOLESALE_MIN_BOTTLES:
		bonus = int(round(float(base_total) * WHOLESALE_BONUS))
	var total := base_total + bonus

	for item_id in plan:
		_remove_units(item_id, int(plan[item_id]["qty"]))
	_refresh_cargo()

	WorldState.apply_intent({"action": "add_money", "amount": total})
	WorldState.apply_intent({"action": "spend_time", "minutes": TRIP_MINUTES})
	if bottles > 0:
		_mark_first_sale()

	var message := "Рейс в лавку: продано %d шт. за %d ₽" % [units, total]
	if bonus > 0:
		message += " (в т.ч. +%d ₽ за опт)" % bonus
	if items.is_empty():
		message += ". Кузов пуст."
	else:
		message += ". В кузове осталось %d шт." % items.size()
	EventBus.notification.emit(message)

	return {
		"ok": true,
		"units": units,
		"base_total": base_total,
		"bonus": bonus,
		"total": total,
		"bottles": bottles,
		"left": items.size(),
	}


# ---------------------------------------------------------------------------
# Взаимодействие
# ---------------------------------------------------------------------------

func get_prompt(player: Node) -> String:
	var count := "%d/%d" % [items.size(), MAX_ITEMS]
	if is_driven():
		return ""
	# Короткая строка без названия предмета: длинная подсказка с «Пустая бутылка»
	# занимала пол-экрана. Подробности (что именно грузится) видно по счётчику.
	var can_load := false
	var carry := _carry_of(player)
	if carry != null and bool(carry.call("is_carrying")):
		var held := String(carry.get("carried_item_id"))
		can_load = is_loadable(held) and held != CRATE_ID
	if not can_load:
		can_load = not _pick_inventory_item().is_empty()
	if can_load:
		return "[E] Погрузить груз (%s) · [F] Сесть" % count
	return "[E] Груз (%s) · [F] Сесть" % count


func get_alt_prompt(_player: Node) -> String:
	if items.is_empty():
		return ""
	if sellable_count() <= 0:
		return "[R] Выгрузить кузов (%d шт.)" % items.size()
	var text := "[R] Рейс в лавку: продать %d шт." % sellable_count()
	if bottle_units() >= WHOLESALE_MIN_BOTTLES:
		text += " (+10% за опт)"
	text += "   [Shift+R] выгрузить"
	return text


func interact(player: Node) -> void:
	# Ctrl+E — сборка ящика «Дюжина» (мини-игра, без расхода товара из кузова).
	if Input.is_key_pressed(KEY_CTRL):
		_open_packing()
		return
	if Input.is_key_pressed(KEY_SHIFT):
		load_all_from_player(player)
		return
	load_from_player(player)


## Мини-игра «Дюжина»: тост по качеству. Открывается по [Ctrl+E], пока кузов не
## занят другой сборкой. В headless — сразу результат по умолчанию.
func _open_packing() -> void:
	if _packing != null:
		return
	if MinigameBase.is_headless():
		_on_packing_finished({"quality": PACKING_AUTO_QUALITY})
		return
	var game := PackingDozenScript.new() as MinigameBase
	if game == null:
		return
	game.name = "PickupPackingDozen"
	game.finished.connect(_on_packing_finished)
	game.cancelled.connect(_on_packing_cancelled)
	_packing = game

	var layer := get_tree().get_first_node_in_group(MINIGAME_LAYER_GROUP)
	if layer != null:
		layer.add_child(game)
	else:
		get_tree().root.add_child(game)
	game.open({"title": "Сборка ящика «Дюжина»"})


func _on_packing_finished(result: Dictionary = {}) -> void:
	var quality := float(result.get("quality", PACKING_AUTO_QUALITY))
	EventBus.notification.emit(
		"Ящик «Дюжина» собран: аккуратность %d%%" % int(round(quality * 100.0))
	)
	_release_packing()


func _on_packing_cancelled(_result: Variant = {}) -> void:
	_release_packing()


func _release_packing() -> void:
	if _packing != null:
		if is_instance_valid(_packing):
			_packing.queue_free()
		_packing = null


func alt_interact(player: Node) -> void:
	if items.is_empty():
		EventBus.notification.emit("Кузов пуст — везти нечего")
		return
	# Shift — выгрузить обратно; без Shift — рейс. Если лавке нечего предложить,
	# [R] честно выгружает кузов, а не молчит.
	if Input.is_key_pressed(KEY_SHIFT) or _sell_plan().is_empty():
		unload_all(player)
		return
	deliver_to_shop()


# ---------------------------------------------------------------------------
# Предметы
# ---------------------------------------------------------------------------

## Что вообще можно положить в кузов: бутылки (тег bottle), товар на продажу
## (sale), лесные дары (forage) и ящик кваса — если он в инвентаре.
func is_loadable(item_id: String) -> bool:
	if item_id.is_empty() or not Ids.is_valid_id(item_id):
		return false
	if item_id == CRATE_ID:
		return true
	var item: ItemData = Registry.get_item(item_id)
	if item == null:
		return false
	return item.has_tag("bottle") or item.has_tag("sale") or item.has_tag("forage")


## Приоритет при автовыборе из инвентаря: готовый квас, потом дары, потом тара.
func _load_priority(item_id: String) -> int:
	if item_id.begins_with("bottle_kvass_"):
		return 40
	if item_id == "vinegar_kvass":
		return 30
	if item_id == "forest_berries" or item_id == "forest_mushrooms" or item_id == "wild_herbs":
		return 35
	if item_id == "empty_bottle":
		return 20
	if item_id == CRATE_ID:
		return 10
	return 1


func _pick_inventory_item() -> String:
	var best := ""
	var best_priority := -1
	for key in WorldState.inventory:
		var item_id := String(key)
		if int(WorldState.inventory[key]) <= 0:
			continue
		if not is_loadable(item_id):
			continue
		var priority := _load_priority(item_id)
		if priority > best_priority:
			best_priority = priority
			best = item_id
	return best


func _take_from_inventory(item_id: String, qty: int) -> bool:
	var result: Dictionary = WorldState.apply_intent({
		"action": "consume_item", "item_id": item_id, "qty": qty,
	})
	return bool(result.get("ok", false))


## Есть ли у лавки цена на предмет и какая. 0 — не берёт.
## Цены берём из ShopUi — одна экономика на лавку и на пикап, без дублей.
func _unit_price(item_id: String) -> int:
	match item_id:
		"bottle_kvass_classic":
			return ShopUiScript.price_for(WorldState.batch_quality)
		"bottle_kvass_okroshka":
			return ShopUiScript.price_for_flavor("okroshka", WorldState.batch_quality)
		"bottle_kvass_berry":
			return ShopUiScript.price_with_quality_multiplier(
				int(ShopUiScript.BERRY_PRICE), WorldState.batch_quality)
		"bottle_kvass_herbal":
			return ShopUiScript.price_with_quality_multiplier(
				int(ShopUiScript.HERBAL_PRICE), WorldState.batch_quality)
		"vinegar_kvass":
			return int(ShopUiScript.VINEGAR_PRICE)
		_:
			return int(ShopCatalogScript.sell_price_of(item_id))


## id -> {qty, price}: что именно лавка заберёт из кузова.
func _sell_plan() -> Dictionary:
	var plan := {}
	for item_id in items:
		if plan.has(item_id):
			plan[item_id]["qty"] = int(plan[item_id]["qty"]) + 1
			continue
		var price := _unit_price(item_id)
		if price > 0:
			plan[item_id] = {"qty": 1, "price": price}
	return plan


func _remove_units(item_id: String, qty: int) -> void:
	var left := qty
	for index in range(items.size() - 1, -1, -1):
		if left <= 0:
			break
		if items[index] == item_id:
			items.remove_at(index)
			left -= 1


func _mark_first_sale() -> void:
	if bool(WorldState.quest_flags.get("first_sale_done", false)):
		return
	WorldState.quest_flags["first_sale_done"] = true
	Story.set_step(Story.STEP_STEPAN_REWARD)
	EventBus.notification.emit("Первая бутылка продана! Степан ждёт.")


func _counts() -> Dictionary:
	var counts := {}
	for item_id in items:
		counts[item_id] = int(counts.get(item_id, 0)) + 1
	return counts


func _item_name(item_id: String) -> String:
	var item: ItemData = Registry.get_item(item_id)
	if item != null and not item.display_name.is_empty():
		return item.display_name
	return item_id.replace("_", " ")


func _carry_of(player: Node) -> Node:
	if player == null or not is_instance_valid(player):
		return null
	var carry: Variant = player.get("carry")
	return carry as Node


# ---------------------------------------------------------------------------
# Визуал: кузов-коробки, колёса-цилиндры, спицы, руль, груз (+ Label3D)
# ---------------------------------------------------------------------------

func _build_body() -> void:
	var parts: Array = [
		# [позиция, размер, цвет, (необязательно) поворот в градусах]
		# --- рама, бамперы, подножки ---
		[Vector3(0.0, 0.50, 0.02), Vector3(1.58, 0.20, 4.02), BODY_DARK],
		[Vector3(0.0, 0.60, -2.06), Vector3(1.84, 0.16, 0.16), METAL],
		[Vector3(0.0, 0.60, 2.06), Vector3(1.84, 0.15, 0.14), METAL],
		[Vector3(-0.94, 0.50, -0.38), Vector3(0.16, 0.07, 1.18), BODY_DARK],
		[Vector3(0.94, 0.50, -0.38), Vector3(0.16, 0.07, 1.18), BODY_DARK],
		# --- кабина: низ, пояс, крыша со скруглением ---
		[Vector3(0.0, 0.88, -0.42), Vector3(1.74, 0.56, 1.30), BODY],
		[Vector3(0.0, 1.16, -0.42), Vector3(1.68, 0.08, 1.24), BODY_LIGHT],
		[Vector3(0.0, 1.60, -0.40), Vector3(1.58, 0.10, 1.18), BODY],
		[Vector3(0.0, 1.66, -0.40), Vector3(1.46, 0.06, 1.02), BODY_LIGHT],
		[Vector3(0.0, 1.54, -0.40), Vector3(1.62, 0.05, 1.22), BODY_DARK],
		# --- капот и скошенный нос ---
		[Vector3(0.0, 0.98, -1.44), Vector3(1.62, 0.30, 1.02), BODY],
		[Vector3(0.0, 1.15, -1.40), Vector3(1.48, 0.07, 0.86), BODY_LIGHT],
		[Vector3(0.0, 1.14, -1.88), Vector3(1.56, 0.09, 0.36), BODY_LIGHT, Vector3(-16, 0, 0)],
		[Vector3(0.0, 1.15, -0.94), Vector3(1.60, 0.09, 0.20), BODY_LIGHT],
		[Vector3(0.0, 0.90, -2.00), Vector3(1.62, 0.40, 0.12), BODY],
		# --- крылья над колёсами ---
		[Vector3(-0.88, 0.84, -1.36), Vector3(0.22, 0.12, 1.00), BODY],
		[Vector3(0.88, 0.84, -1.36), Vector3(0.22, 0.12, 1.00), BODY],
		[Vector3(-0.88, 0.84, 1.36), Vector3(0.22, 0.12, 1.00), BODY],
		[Vector3(0.88, 0.84, 1.36), Vector3(0.22, 0.12, 1.00), BODY],
		# --- стёкла, наклонное лобовое, стойки и рамки ---
		[Vector3(0.0, 1.38, -1.02), Vector3(1.50, 0.52, 0.05), GLASS, Vector3(14, 0, 0)],
		[Vector3(-0.79, 1.38, -1.02), Vector3(0.08, 0.55, 0.09), BODY, Vector3(14, 0, 0)],
		[Vector3(0.79, 1.38, -1.02), Vector3(0.08, 0.55, 0.09), BODY, Vector3(14, 0, 0)],
		[Vector3(0.0, 1.58, -0.93), Vector3(1.62, 0.09, 0.12), BODY],
		[Vector3(-0.865, 1.36, -0.40), Vector3(0.04, 0.36, 0.98), GLASS],
		[Vector3(0.865, 1.36, -0.40), Vector3(0.04, 0.36, 0.98), GLASS],
		[Vector3(-0.855, 1.36, 0.14), Vector3(0.10, 0.50, 0.10), BODY],
		[Vector3(0.855, 1.36, 0.14), Vector3(0.10, 0.50, 0.10), BODY],
		[Vector3(0.0, 1.42, 0.14), Vector3(1.44, 0.26, 0.05), GLASS],
		[Vector3(0.0, 1.10, 0.18), Vector3(1.70, 0.50, 0.06), BODY],
		# --- решётка радиатора ---
		[Vector3(0.0, 0.92, -2.06), Vector3(0.96, 0.28, 0.06), METAL_DARK],
		[Vector3(0.0, 0.86, -2.10), Vector3(0.88, 0.035, 0.03), METAL],
		[Vector3(0.0, 0.92, -2.10), Vector3(0.88, 0.035, 0.03), METAL],
		[Vector3(0.0, 0.98, -2.10), Vector3(0.88, 0.035, 0.03), METAL],
		# --- задние фонари, номер и ручка борта ---
		[Vector3(-0.62, 1.08, 2.04), Vector3(0.16, 0.10, 0.05), TAIL],
		[Vector3(0.62, 1.08, 2.04), Vector3(0.16, 0.10, 0.05), TAIL],
		[Vector3(0.0, 0.86, 2.04), Vector3(0.38, 0.15, 0.03), CREAM],
		[Vector3(0.0, 1.05, 2.04), Vector3(0.24, 0.05, 0.04), METAL_DARK],
		# --- зеркала и ручки дверей ---
		[Vector3(-0.92, 1.30, -0.93), Vector3(0.08, 0.04, 0.04), METAL],
		[Vector3(0.92, 1.30, -0.93), Vector3(0.08, 0.04, 0.04), METAL],
		[Vector3(-1.03, 1.31, -0.93), Vector3(0.05, 0.16, 0.20), BODY_DARK],
		[Vector3(1.03, 1.31, -0.93), Vector3(0.05, 0.16, 0.20), BODY_DARK],
		[Vector3(-0.88, 1.06, -0.30), Vector3(0.03, 0.05, 0.18), METAL],
		[Vector3(0.88, 1.06, -0.30), Vector3(0.03, 0.05, 0.18), METAL],
		# --- кузов: дощатый пол, бортики, каркас ---
		[Vector3(0.0, 0.75, 1.11), Vector3(1.70, 0.06, 1.80), BODY_DARK],
		[Vector3(-0.68, 0.81, 1.11), Vector3(0.31, 0.06, 1.78), WOOD],
		[Vector3(-0.34, 0.81, 1.11), Vector3(0.31, 0.06, 1.78), WOOD_LIGHT],
		[Vector3(0.00, 0.81, 1.11), Vector3(0.31, 0.06, 1.78), WOOD],
		[Vector3(0.34, 0.81, 1.11), Vector3(0.31, 0.06, 1.78), WOOD_LIGHT],
		[Vector3(0.68, 0.81, 1.11), Vector3(0.31, 0.06, 1.78), WOOD],
		[Vector3(-0.87, 1.02, 1.11), Vector3(0.08, 0.36, 1.78), WOOD],
		[Vector3(0.87, 1.02, 1.11), Vector3(0.08, 0.36, 1.78), WOOD],
		[Vector3(-0.87, 1.21, 1.11), Vector3(0.12, 0.05, 1.84), WOOD_DARK],
		[Vector3(0.87, 1.21, 1.11), Vector3(0.12, 0.05, 1.84), WOOD_DARK],
		[Vector3(0.0, 1.01, 0.25), Vector3(1.72, 0.38, 0.06), WOOD],
		[Vector3(0.0, 1.21, 0.25), Vector3(1.76, 0.05, 0.10), WOOD_DARK],
		[Vector3(-0.87, 1.03, 0.25), Vector3(0.10, 0.40, 0.10), METAL_DARK],
		[Vector3(0.87, 1.03, 0.25), Vector3(0.10, 0.40, 0.10), METAL_DARK],
		[Vector3(-0.87, 1.03, 1.95), Vector3(0.10, 0.40, 0.10), METAL_DARK],
		[Vector3(0.87, 1.03, 1.95), Vector3(0.10, 0.40, 0.10), METAL_DARK],
		# --- откидной задний борт с петлями ---
		[Vector3(0.0, 1.00, 1.99), Vector3(1.74, 0.40, 0.06), WOOD_LIGHT],
		[Vector3(0.0, 1.21, 1.99), Vector3(1.78, 0.05, 0.10), WOOD_DARK],
		[Vector3(-0.78, 0.81, 2.04), Vector3(0.12, 0.08, 0.07), METAL],
		[Vector3(0.78, 0.81, 2.04), Vector3(0.12, 0.08, 0.07), METAL],
		# --- салон: сиденье, торпедо, рулевая колонка ---
		[Vector3(0.0, 1.14, -0.36), Vector3(0.66, 0.16, 0.50), SEAT],
		[Vector3(0.0, 1.37, -0.16), Vector3(0.66, 0.46, 0.14), SEAT],
		[Vector3(0.0, 1.22, -0.96), Vector3(1.50, 0.16, 0.18), BODY_DARK],
		[Vector3(-0.34, 1.25, -0.84), Vector3(0.05, 0.05, 0.22), METAL_DARK, Vector3(20, 0, 0)],
	]
	var instance := _make_colored_multimesh(parts, "Body")
	add_child(instance)

	_counter = Label3D.new()
	_counter.name = "CargoCounter"
	_counter.font_size = 40
	_counter.pixel_size = 0.006
	_counter.outline_size = 6
	_counter.modulate = Color(0.98, 0.94, 0.80)
	_counter.position = Vector3(0.0, 1.38, 2.10)
	_counter.text = "КУЗОВ 0/%d" % MAX_ITEMS
	add_child(_counter)


## Колёса, ступицы и круглые фары — один MultiMesh цилиндров. Колёса
## (индексы 0–7: 4 шины + 4 диска) переписываются каждый кадр в _update_wheels.
func _build_wheels() -> void:
	_wheels_mm = MultiMesh.new()
	_wheels_mm.transform_format = MultiMesh.TRANSFORM_3D
	_wheels_mm.use_colors = true
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.5
	cylinder.bottom_radius = 0.5
	cylinder.height = 1.0
	cylinder.radial_segments = 16
	cylinder.rings = 1
	_wheels_mm.mesh = cylinder
	_wheels_mm.instance_count = WHEEL_STATIC_COUNT
	for index in 4:
		_wheels_mm.set_instance_color(index, TIRE)
		_wheels_mm.set_instance_color(index + 4, HUB)

	var headlights: Array[Vector3] = [
		Vector3(-0.60, 1.02, -2.06), Vector3(0.60, 1.02, -2.06),
	]
	for index in headlights.size():
		var pos: Vector3 = headlights[index]
		# Обод фары темнее и шире, линза — светлая и чуть впереди (нос смотрит в -Z).
		var bezel_index := 8 + index
		var lens_index := 10 + index
		_wheels_mm.set_instance_color(bezel_index, METAL_DARK)
		_wheels_mm.set_instance_color(lens_index, LIGHT)
		_wheels_mm.set_instance_transform(
			bezel_index, _cyl_transform(pos, Vector3(0.36, 0.07, 0.36), Vector3(90, 0, 0)))
		_wheels_mm.set_instance_transform(
			lens_index, _cyl_transform(pos + Vector3(0.0, 0.0, -0.05),
				Vector3(0.27, 0.07, 0.27), Vector3(90, 0, 0)))

	var instance := MultiMeshInstance3D.new()
	instance.name = "Wheels"
	instance.multimesh = _wheels_mm
	instance.material_override = _vertex_color_material()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


## Спицы дисков: по две перекладины на колесо. Они крутятся вместе с колесом,
## поэтому вращение читается глазом, хотя шина — гладкий цилиндр.
func _build_spokes() -> void:
	_spokes_mm = MultiMesh.new()
	_spokes_mm.transform_format = MultiMesh.TRANSFORM_3D
	_spokes_mm.use_colors = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_spokes_mm.mesh = box
	_spokes_mm.instance_count = 8
	for index in 8:
		_spokes_mm.set_instance_color(index, HUB)

	var instance := MultiMeshInstance3D.new()
	instance.name = "WheelSpokes"
	instance.multimesh = _spokes_mm
	instance.material_override = _vertex_color_material()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


## Руль в кабине: тор-баранка на рулевой колонке (отдельный меш, 1 draw call).
func _build_steering_wheel() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.10
	torus.outer_radius = 0.18
	torus.rings = 12
	torus.ring_segments = 8
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.20, 0.16, 0.14)
	material.roughness = 0.7
	var wheel := MeshInstance3D.new()
	wheel.name = "SteeringWheel"
	wheel.mesh = torus
	wheel.material_override = material
	wheel.position = Vector3(-0.34, 1.27, -0.72)
	wheel.rotation_degrees = Vector3(72.0, 0.0, 0.0)
	wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wheel)


## Камера «сзади-сверху» на время поездки: дочерняя к машине, поэтому едет с ней.
func _build_drive_camera() -> void:
	_drive_camera = Camera3D.new()
	_drive_camera.name = "DriveCamera"
	_drive_camera.position = Vector3(0.0, 2.55, 5.15)
	_drive_camera.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
	_drive_camera.fov = 68.0
	_drive_camera.near = 0.05
	_drive_camera.far = 160.0
	_drive_camera.current = false
	add_child(_drive_camera)


func _update_wheels() -> void:
	if _wheels_mm == null:
		return
	for index in 4:
		var pos: Vector3 = WHEEL_LOCAL[index]
		# Поворачиваются только передние колёса (индексы 0 и 1).
		var steer := _steer if index < 2 else 0.0
		_wheels_mm.set_instance_transform(
			index, Transform3D(_wheel_basis(steer, _spin, TIRE_SCALE), pos))
		_wheels_mm.set_instance_transform(
			index + 4, Transform3D(_wheel_basis(steer, _spin, HUB_SCALE), pos))
		if _spokes_mm == null:
			continue
		var turn := Basis(Vector3.UP, steer)
		var side := -1.0 if pos.x < 0.0 else 1.0
		# Спицы — на внешней стороне диска, чуть поверх шины.
		var face := pos + turn * Vector3(side * 0.17, 0.0, 0.0)
		var spoke_a := turn * Basis(Vector3.RIGHT, _spin) \
				* Basis.from_scale(Vector3(0.045, 0.60, 0.045))
		var spoke_b := turn * Basis(Vector3.RIGHT, _spin + PI * 0.5) \
				* Basis.from_scale(Vector3(0.045, 0.60, 0.045))
		_spokes_mm.set_instance_transform(index * 2, Transform3D(spoke_a, face))
		_spokes_mm.set_instance_transform(index * 2 + 1, Transform3D(spoke_b, face))


## Ось цилиндра — Y; Rz(90°) кладёт её вдоль X (ось колеса), затем поворот
## руля вокруг Y и прокрутка вокруг оси X.
func _wheel_basis(steer: float, spin: float, scale: Vector3) -> Basis:
	var orient := Basis(Vector3.BACK, PI * 0.5)
	return Basis(Vector3.UP, steer) * Basis(Vector3.RIGHT, spin) * orient \
			* Basis.from_scale(scale)


func _cyl_transform(pos: Vector3, size: Vector3, euler_deg: Vector3) -> Transform3D:
	var basis := Basis.from_euler(euler_deg * (PI / 180.0)) * Basis.from_scale(size)
	return Transform3D(basis, pos)


func _build_cargo_layer() -> void:
	_cargo_multimesh = MultiMesh.new()
	_cargo_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_cargo_multimesh.use_colors = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_cargo_multimesh.mesh = box
	_cargo_multimesh.instance_count = 0

	_cargo_instance = MultiMeshInstance3D.new()
	_cargo_instance.name = "CargoVisual"
	_cargo_instance.multimesh = _cargo_multimesh
	_cargo_instance.material_override = _vertex_color_material()
	_cargo_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cargo_instance.custom_aabb = AABB(Vector3(-1.0, 0.6, 0.0), Vector3(2.0, 1.0, 2.2))
	add_child(_cargo_instance)


func _build_collider() -> void:
	var shape := BoxShape3D.new()
	# Коллайдер чуть выше борта: игроку не нужно целиться вниз, чтобы поймать
	# пикап лучом с высоты глаз, а машина всё равно остаётся препятствием.
	shape.size = Vector3(1.95, 2.1, 4.3)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 1.05, 0.0)
	add_child(collision)


## Пересобрать стопку груза и счётчик. Вызывается только при изменениях.
func _refresh_cargo() -> void:
	if _cargo_multimesh != null:
		var visible_count := mini(items.size(), MAX_VISUALS)
		_cargo_multimesh.instance_count = visible_count
		for index in visible_count:
			var slot := index % (CARGO_SLOT_XS.size() * CARGO_SLOT_ZS.size())
			var column := slot % CARGO_SLOT_XS.size()
			var row := floori(float(slot) / float(CARGO_SLOT_XS.size()))
			var offset := Vector3(CARGO_SLOT_XS[column], CARGO_Y, CARGO_SLOT_ZS[row])
			var scale := CARGO_SCALE
			if index >= MAX_VISUALS - 1 and items.size() > MAX_VISUALS:
				scale *= 1.15
			_cargo_multimesh.set_instance_transform(
				index, Transform3D(Basis.from_scale(scale), offset))
			_cargo_multimesh.set_instance_color(index, _cargo_color(items[index]))
	if _counter != null:
		_counter.text = "КУЗОВ %d/%d" % [items.size(), MAX_ITEMS]


func _cargo_color(item_id: String) -> Color:
	match item_id:
		"bottle_kvass_classic":
			return Color(0.32, 0.58, 0.32)
		"bottle_kvass_okroshka":
			return Color(0.80, 0.62, 0.24)
		"bottle_kvass_berry":
			return Color(0.56, 0.18, 0.30)
		"bottle_kvass_herbal":
			return Color(0.36, 0.52, 0.28)
		"vinegar_kvass":
			return Color(0.50, 0.30, 0.18)
		"empty_bottle":
			return Color(0.70, 0.76, 0.80)
		"forest_berries":
			return Color(0.68, 0.15, 0.22)
		"forest_mushrooms":
			return Color(0.56, 0.37, 0.20)
		"wild_herbs":
			return Color(0.42, 0.62, 0.32)
		_:
			return Color(0.74, 0.66, 0.46)


func _make_colored_multimesh(parts: Array, node_name: String) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	multimesh.mesh = box
	multimesh.instance_count = parts.size()
	for index in parts.size():
		var part: Array = parts[index]
		var position: Vector3 = part[0]
		var size: Vector3 = part[1]
		var color: Color = part[2]
		var rotation := Vector3.ZERO
		if part.size() >= 4:
			rotation = part[3]
		var basis := Basis.from_euler(rotation * (PI / 180.0)) * Basis.from_scale(size)
		multimesh.set_instance_transform(index, Transform3D(basis, position))
		multimesh.set_instance_color(index, color)
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.material_override = _vertex_color_material()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


## Один материал на все блоки: цвет берётся из instance color MultiMesh.
func _vertex_color_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.85
	return material
