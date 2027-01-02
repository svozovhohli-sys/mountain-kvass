class_name PickupTruck
extends InteractableBase
## Старенький пикап во дворе: грузовой «склад на колёсах» между мастерской и лавкой.
##
## Зачем он нужен. Руками за один рейс до лавки уносится 1–4 бутылки, а варка
## даёт ящик (6+) — приходится бегать. Пикап собирает товар в кузов и отвозит
## его в лавку оптом:
##
##   [E]         — погрузить 1 шт. (из рук, иначе первый подходящий из запаса)
##   [Shift+E]   — погрузить всё выбранного вида (бутылки/дары) разом
##   [F]         — сесть за руль (рядом с машиной) и выйти обратно
##   [R]         — выгрузить кузов физически рядом с машиной (руки/тачка/куча)
##
## Продажа — только у прилавка лавки (ShopInteractable), пикап должен стоять в
## радиусе SHOP_RANGE. Сесть за руль можно, только если Игнат уже отдал машину
## (act1_done + truck_unlocked) и руки пусты. Пока флагов нет, пикапа во дворе
## нет вовсе: не видно, коллайдеры выключены, подсказок нет (_sync_availability).
##
## Грузятся только «товарные» предметы: бутылки кваса/уксуса и лесные дары
## (теги bottle / sale / forage). Вместимость кузова — MAX_ITEMS; на борту
## Label3D-счётчик «КУЗОВ n/24».
##
## Оптовая доставка: если в кузове ≥ WHOLESALE_MIN_BOTTLES бутылок кваса, лавка
## платит +WHOLESALE_BONUS ко всей сумме рейса. Рейс занимает TRIP_MINUTES
## игрового времени (мир тикает те же часы, что и суточный цикл).
##
## Вождение: [F] у машины — Player прячется и замирает, камера переходит на
## погоню сзади-сверху, колесо руля и скорость читаются по модели. Машина
## катится по WASD/стрелкам, плавно ложится на terrain_height (с креном и
## тангажом) и не выезжает за границы долины. [F] за рулём — высадка у двери
## водителя. Визуал собран из MultiMesh-слоёв (кузов-коробки, стёкла,
## колёса-цилиндры, спицы, груз), поэтому машина стоит единицы draw call.
##
## Физика: тело остаётся StaticBody3D (это InteractableBase), а за рулём перед
## каждым шагом проверяется intersect_shape коробками кузова и кабины. Низ
## проверочных коробок поднят над грунтом: рельеф лежит в одном теле со стенами
## (TerrainCollision), и его нельзя исключить из запроса по отдельности.

const TRUCK_GROUP := "pickup_truck"
const MAX_ITEMS := 24

## Опт: столько бутылок кваса (не уксуса) включают надбавку за объём.
const WHOLESALE_MIN_BOTTLES := 6
const WHOLESALE_BONUS := 0.10
## Длительность рейса в игровых минутах: 25 мин ≈ 28 реальных секунд дня
## (DAY_LENGTH_SECONDS = 1080 с на 24 ч).
const TRIP_MINUTES := 25.0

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
const RUBBER := Color(0.13, 0.13, 0.15)
const AMBER := Color(0.93, 0.56, 0.10)
const PLATE_INK := Color(0.11, 0.11, 0.13)
const MIRROR := Color(0.72, 0.80, 0.84)

# --- Колёса и габариты для вождения ---
## Радиус колеса/ширина: тележка стоит на земле, origin машины — на грунте.
const WHEEL_RADIUS := 0.44
const WHEEL_WIDTH := 0.30
const WHEEL_TRACK_HALF := 0.86
## Колёсные пары: передняя ось впереди (машина смотрит в -Z), задняя — сзади.
const WHEEL_FRONT_Z := -1.40
const WHEEL_REAR_Z := 1.40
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
## Крылья — плавная дуга вокруг колеса; радиус и толщина полосы.
const FENDER_RADIUS := 0.55

# --- Коллизия ---
## Корпус (рама, капот, двери, борта) и кабина — под размеры модели.
const HULL_SIZE := Vector3(2.04, 1.10, 4.40)
const HULL_CENTER := Vector3(0.0, 0.85, 0.0)
const CAB_SIZE := Vector3(1.84, 0.55, 1.30)
const CAB_CENTER := Vector3(0.0, 1.65, -0.40)
## Просвет проверочной коробки при езде: ниже него — рельеф и мелочь под днищем.
const DRIVE_CLEARANCE := 0.42
## Препятствия машины: 1 — мир (стены, рельеф, предметы), 4 — камни (слой 3,
## см. ValleyBuilder.ROCK_LAYER). Слой камней игрок не видит: ходит как раньше.
const OBSTACLE_MASK := 1 | 4

# --- Езда ---
const ENTER_RANGE := 3.8
## Текст для прямого вызова can_enter()/get_prompt(), пока машины у игрока нет:
## Игнат отдаёт сам пикап, а не ключи.
const UNLOCK_HINT := "Пикап появится после 10 000 ₽ и разговора с Игнатом"
const GROUND_OFFSET := 0.02
## Высадка: сначала у двери водителя (слева, машина смотрит в -Z), затем
## у пассажирской, позади борта и перед бампером — первое свободное место.
const EXIT_OFFSET := Vector3(-1.55, 0.0, -0.40)
const EXIT_OFFSETS: Array[Vector3] = [
	EXIT_OFFSET, Vector3(1.55, 0.0, -0.40), Vector3(-1.55, 0.0, 1.20),
	Vector3(1.55, 0.0, 1.20), Vector3(0.0, 0.0, 2.75), Vector3(0.0, 0.0, -2.75),
]
const EXIT_LIFT := 0.20
const MAX_FORWARD_SPEED := 11.0
const MAX_REVERSE_SPEED := 4.5
const ENGINE_ACCEL := 5.0
const REVERSE_ACCEL := 3.0
const BRAKE_ACCEL := 11.0
const COAST_DRAG := 1.6
const AIR_DRAG := 0.012
const SLOPE_GRAVITY := 3.5
const MAX_STEER_DEG := 34.0
## На полной скорости руль «тяжелеет» — меньше угол, нет разворотов волчком.
const HIGH_SPEED_STEER_DEG := 12.0
const STEER_RATE := 1.8
const STEER_RETURN_RATE := 2.8
const TERRAIN_TILT_LERP := 8.0
const HEIGHT_LERP := 14.0
## Подвеска: пружина кузова (крен в повороте, клевок при торможении).
const SPRING_STIFFNESS := 60.0
const SPRING_DAMPING := 9.0
const WHEEL_TRAVEL := 0.14
const CAMERA_POSITION := Vector3(0.0, 2.85, 5.60)
const CAMERA_PIVOT := Vector3(0.0, 1.70, 0.0)
## Границы, за которые машина не выпускает игрока (поляна/дорога/двор долины).
const DRIVE_MIN_X := -62.0
const DRIVE_MAX_X := 62.0
## После act2_done (проём к лесопилке открыт) можно доехать до завала: он
## лежит на x = -140 (брёвна до ~-135.6), поэтому граница -134. После расчистки
## (sawmill_cleared) открыт весь двор лесопилки до x = -226.
const SAWMILL_DRIVE_MIN_BLOCKED_X := -134.0
const SAWMILL_DRIVE_MIN_X := -226.0
## После заправки канистрой (pickup_fueled) открывается дорога в город до x = 334.
const CITY_DRIVE_MAX_X := 334.0
const CANISTER_ID := "canister"
const DRIVE_MIN_Z := -52.0
const DRIVE_MAX_Z := 76.0

## Визуал груза: до стольких единиц показываем в кузове, остальное — счётчиком.
const MAX_VISUALS := 8
const CARGO_SLOT_XS: Array[float] = [-0.55, -0.18, 0.19, 0.56]
const CARGO_SLOT_ZS: Array[float] = [0.80, 1.50]
const CARGO_Y := 1.19
## Верх доски платформы (ход 1.01 + толщина 0.04): на него встают бутылки.
const CARGO_FLOOR_Y := 1.03
## Бутылка стоит вертикально: диаметр 12 см, высота 30 см (как в руках ~ 26 см).
const BOTTLE_SCALE := Vector3(0.12, 0.30, 0.12)
## Этикетка — чуть толще стекла и короче: видна полоской по центру бутылки.
const LABEL_SCALE := Vector3(0.136, 0.13, 0.136)
## Прочий товар (дары, тара) — коробки.
const CARGO_SCALE := Vector3(0.30, 0.30, 0.30)
## Радиус сдачи товара лавке: пикап должен стоять не дальше (плоско, м) от прилавка.
const SHOP_RANGE := 8.0

const PhysPropScript := preload("res://entities/physics/phys_prop.gd")
const HeldItemModelsScript := preload("res://entities/player/held_item_models.gd")
const ShopUiScript := preload("res://ui/shop_ui.gd")
const ShopCatalogScript := preload("res://data/shop_catalog.gd")
const PackingDozenScript := preload("res://ui/minigames/packing_dozen_minigame.gd")
const MINIGAME_LAYER_GROUP := "minigame_layer"
## Качество «Дюжины» в headless (как auto_result мини-игры).
const PACKING_AUTO_QUALITY := 0.8
## Лимит 3D-процесса упаковки в кузове (как у станка crate_packer).
const PACKING_TIME_LIMIT := 45.0

# --- Звук (процедурный, см. pickup_sound.gd) ---
const PickupSoundScript := preload("res://entities/vehicle/pickup_sound.gd")
## Дверь водителя и кузов — точки звука в локальных координатах машины.
const DOOR_SOUND_POS := Vector3(-0.9, 1.0, -0.4)
const CARGO_SOUND_POS := Vector3(0.0, 1.2, 1.2)
## Резкое торможение: падение |скорости| быстрее этого (м/с²) — скрип тормоза.
const BRAKE_SQUEAL_DECEL := 8.0
const BRAKE_SQUEAL_MIN_SPEED := 2.5
## Дорожная полоса у лавки (как TERRAIN_FLAT_ROAD в ValleyBuilder): x0, z0, x1, z1.
const ROAD_RECT := Vector4(-86.0, 52.0, 86.0, 69.0)

## Единицы груза в порядке погрузки. Дубликаты — это и есть «стопка».
var items: Array[String] = []

## Бутылки (стекло цвета сорта), их этикетки и прочий товар — три слоя MultiMesh.
var _cargo_multimesh: MultiMesh
var _cargo_label_mm: MultiMesh
var _cargo_goods_mm: MultiMesh
var _counter: Label3D
var _packing: MinigameBase = null
## Звук пикапа (двигатель, качение, тормоз, дверь, погрузка). Узел создаётся в _ready.
var _sound: Node3D = null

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
## Высота рельефа под колёсами относительно плоскости кузова (ход подвески).
var _wheel_travel: Array[float] = [0.0, 0.0, 0.0, 0.0]
## Крен/тангаж кузова на пружинах: x — тангаж, y — крен.
var _lean := Vector2.ZERO
var _lean_velocity := Vector2.ZERO
## Подрессоренные узлы и их исходные трансформы.
var _sprung: Dictionary = {}
## Фары живут в MultiMesh колёс, но качаются вместе с кузовом (индекс → база).
var _headlights: Dictionary = {}
var _query_shapes: Array = []

## Доступность машины: до разговора с Игнатом её во дворе нет (см. _sync_availability).
var _availability_on := false
## Первая синхронизация применяется всегда, даже если состояние «как по умолчанию».
var _availability_applied := false


func _ready() -> void:
	super._ready()
	add_to_group(TRUCK_GROUP)
	_build_body()
	_build_fenders()
	_build_glass()
	_build_cabin_rounds()
	_build_wheels()
	_build_spokes()
	_build_trim()
	_build_steering_wheel()
	_build_drive_camera()
	_build_cargo_layer()
	_build_collider()
	_sound = PickupSoundScript.new()
	_sound.name = "Sound"
	add_child(_sound)
	for node_name in ["Body", "Glass", "CabinRounds", "Trim", "CargoCounter", "CargoVisual",
			"CargoLabel", "CargoGoods", "SteeringWheel"]:
		var node := get_node_or_null(NodePath(node_name)) as Node3D
		if node != null:
			_sprung[node] = node.transform
	_refresh_cargo()
	_update_wheels()
	# Ключи/флаги могут прийти сигналом (разговор, загрузка сейва) или правкой
	# quest_flags напрямую (тест): _physics_process ловит второе, сигналы — первое.
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(_sync_availability)
	_sync_availability()


# ---------------------------------------------------------------------------
# Доступность: пикап отдаёт Игнат, а не стоит во дворе с первого дня
# ---------------------------------------------------------------------------

## Синхронизирует видимость и физику с has_keys(). Пока ключей нет, машины во
## дворе словно нет: её не видно, коллайдеры выключены, подсказки пусты. Как
## только флаги выставлены (разговор с Игнатом, сейв или тест) — всё включается
## сразу, без перезагрузки сцены.
func _sync_availability() -> void:
	var unlocked := has_keys()
	if _availability_applied and unlocked == _availability_on:
		return
	_availability_applied = true
	_availability_on = unlocked
	visible = unlocked
	# set_deferred: смена disabled может прийти из _physics_process, где менять
	# состояние коллизий на месте нельзя.
	for child in get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).set_deferred("disabled", not unlocked)


func _on_state_changed(_topic: String) -> void:
	_sync_availability()


# ---------------------------------------------------------------------------
# Посадка и езда
# ---------------------------------------------------------------------------

## Человек за рулём? HUD/подсказки могут спросить.
func is_driven() -> bool:
	return _driver != null and is_instance_valid(_driver)


## Есть ли у игрока ключи от пикапа: нужен акт I и разговор с Игнатом.
## Пока false — машины во дворе нет (см. _sync_availability).
func has_keys() -> bool:
	return bool(WorldState.quest_flags.get(Story.FLAG_ACT1_DONE, false)) \
			and bool(WorldState.quest_flags.get(Story.FLAG_TRUCK_UNLOCKED, false))


## Пикап заправлен канистрой: дорога в город открыта (флаг живёт в сейве).
func is_fueled() -> bool:
	return bool(WorldState.quest_flags.get(Story.FLAG_PICKUP_FUELED, false))


## Восточная граница езды: до заправки — долина, после — дорога до города.
func drive_max_x() -> float:
	return CITY_DRIVE_MAX_X if is_fueled() else DRIVE_MAX_X


## Западная граница езды: долина → проём лесопилки после 50 000 ₽ выплаты
## (sawmill_unlocked, до завала; act2_done — старые сейвы) → весь двор
## лесопилки после расчистки завала (sawmill_cleared).
func drive_min_x() -> float:
	if bool(WorldState.quest_flags.get(Story.FLAG_SAWMILL_CLEARED, false)):
		return SAWMILL_DRIVE_MIN_X
	if bool(WorldState.quest_flags.get(Story.FLAG_SAWMILL_UNLOCKED, false)) \
			or bool(WorldState.quest_flags.get(Story.FLAG_ACT2_DONE, false)):
		return SAWMILL_DRIVE_MIN_BLOCKED_X
	return DRIVE_MIN_X


## Можно ли заправить [E]: игрок рядом, в руках канистра, машина ещё не заправлена.
func _can_refuel(player: Node) -> bool:
	if is_fueled() or not has_keys():
		return false
	var body := player as Node3D
	if body == null or body.global_position.distance_to(global_position) > ENTER_RANGE:
		return false
	var carry := _carry_of(player)
	return carry != null and String(carry.get("carried_item_id")) == CANISTER_ID


## Одноразовая заправка: канистра уходит из рук, флаг pickup_fueled открывает город.
func _refuel(player: Node) -> void:
	var carry := _carry_of(player)
	if carry != null:
		carry.call("consume_carried")
	WorldState.quest_flags[Story.FLAG_PICKUP_FUELED] = true
	EventBus.notification.emit("Пикап заправлен — дорога в город открыта")


## Может ли этот игрок сесть: машина свободна, он стоит рядом, есть ключи и
## руки пусты.
func can_enter(player: Node) -> bool:
	if is_driven() or player == null or not is_instance_valid(player):
		return false
	var body := player as Node3D
	if body == null:
		return false
	if body.global_position.distance_to(global_position) > ENTER_RANGE:
		return false
	# Машину отдаёт механик Игнат (флаг ставится при первом разговоре, после 10 000 ₽).
	# Пока машины нет, подсказки нет — но при прямом вызове объясняем, что к чему.
	if not has_keys():
		EventBus.notification.emit(UNLOCK_HINT)
		return false
	# В руках любой предмет мешает сесть: его некуда деть за рулём.
	var carry := _carry_of(player)
	if carry != null and bool(carry.call("is_carrying")):
		EventBus.notification.emit("Сначала уберите предмет [F]")
		return false
	return true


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
	_sound_call("play_door", [DOOR_SOUND_POS])
	_sound_call("set_engine", [true])
	EventBus.notification.emit("[WASD] Ехать · [F] Выйти")
	return true


## [F] за рулём: останавливаемся и аккуратно высаживаем у двери водителя.
func exit_vehicle(player: Node = null) -> void:
	if _driver == null:
		return
	var driver := _driver
	_driver = null
	_sound_call("set_engine", [false])
	_sound_call("play_door", [DOOR_SOUND_POS])
	_speed = 0.0
	_steer = 0.0
	_lean = Vector2.ZERO
	_lean_velocity = Vector2.ZERO
	_apply_suspension()
	_update_wheels()
	if _drive_camera != null:
		_drive_camera.current = false
	var exit_point := _find_exit_point()
	if driver != null and is_instance_valid(driver) and driver.has_method("exit_vehicle"):
		driver.call("exit_vehicle", exit_point)
	elif player != null and is_instance_valid(player) and player.has_method("exit_vehicle"):
		player.call("exit_vehicle", exit_point)


## Первое место вокруг машины, где капсула игрока не в стене и путь от кабины
## не перекрыт. Если всё занято — на крышу: оттуда можно спрыгнуть.
func _find_exit_point() -> Vector3:
	force_update_transform()
	var space := get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.75
	for offset in EXIT_OFFSETS:
		var point := global_transform * offset
		point.y = _ground_height(point.x, point.z) + EXIT_LIFT
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = capsule
		query.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP * 0.875)
		query.collision_mask = OBSTACLE_MASK
		query.exclude = _obstacle_exclude()
		if not space.intersect_shape(query, 1).is_empty():
			continue
		var ray := PhysicsRayQueryParameters3D.create(
			to_global(Vector3(0.0, 1.0, offset.z * 0.5)), point + Vector3.UP, OBSTACLE_MASK,
			_obstacle_exclude())
		if space.intersect_ray(ray).is_empty():
			return point
	return to_global(CAB_CENTER + Vector3.UP * 0.6)


func _physics_process(delta: float) -> void:
	# Флаги могут поменяться без сигнала (сейв, тест): ловим смену здесь.
	if not _availability_applied or has_keys() != _availability_on:
		_sync_availability()
	if _driver == null:
		return
	if not is_instance_valid(_driver):
		_driver = null
		_sound_call("set_engine", [false])
		if _drive_camera != null:
			_drive_camera.current = false
		return

	var old_speed := _speed
	_update_speed(_drive_throttle(), delta)
	if absf(old_speed) > BRAKE_SQUEAL_MIN_SPEED \
			and (absf(old_speed) - absf(_speed)) / delta > BRAKE_SQUEAL_DECEL:
		_sound_call("play_squeal")
	_sound_call("set_motion", [clampf(absf(_speed) / MAX_FORWARD_SPEED, 0.0, 1.0), _on_road_surface()])
	var steer_input := _drive_steer_input()

	# Руль: угол тем меньше, чем быстрее едем; возвращается быстрее, чем крутится.
	var speed_ratio := clampf(absf(_speed) / MAX_FORWARD_SPEED, 0.0, 1.0)
	var max_steer := deg_to_rad(lerpf(MAX_STEER_DEG, HIGH_SPEED_STEER_DEG, speed_ratio))
	var rate := STEER_RETURN_RATE if is_zero_approx(steer_input) else STEER_RATE
	_steer = move_toward(_steer, max_steer * steer_input, rate * delta)
	var yaw_rate := (_speed / WHEELBASE) * tan(_steer)

	_move(yaw_rate * delta, delta)
	_update_suspension((_speed - old_speed) / delta, _speed * yaw_rate, delta)

	# Игрок «в машине»: скрыт, но его позиция едет вместе с кабиной.
	if _driver is Node3D:
		(_driver as Node3D).global_position = to_global(Vector3(0.0, 0.55, -0.45))

	_spin = wrapf(_spin - _speed * delta / WHEEL_RADIUS, -PI, PI)
	_update_wheels()
	_update_camera()


## Разгон с затухающей тягой, тормоз против хода, накат и уклон.
func _update_speed(throttle: float, delta: float) -> void:
	if absf(throttle) > 0.01:
		if absf(_speed) > 0.05 and signf(throttle) != signf(_speed):
			# Сначала тормозим до нуля, задний ход начнётся со следующего тика.
			_speed = move_toward(_speed, 0.0, BRAKE_ACCEL * delta)
		else:
			var limit := MAX_FORWARD_SPEED if throttle > 0.0 else MAX_REVERSE_SPEED
			var power := ENGINE_ACCEL if throttle > 0.0 else REVERSE_ACCEL
			var ratio := clampf(absf(_speed) / limit, 0.0, 1.0)
			_speed += throttle * power * (1.0 - 0.75 * ratio * ratio) * delta
	else:
		_speed = move_toward(_speed, 0.0, (COAST_DRAG + AIR_DRAG * _speed * _speed) * delta)
	# Уклон действует только на катящуюся машину: стоящая держится «на ручнике».
	if absf(_speed) > 0.3:
		_speed -= sin(_pitch) * SLOPE_GRAVITY * delta
	_speed = clampf(_speed, -MAX_REVERSE_SPEED, MAX_FORWARD_SPEED)


## Шаг машины с проверкой препятствий: прямо → без поворота → скольжение по
## осям → стоп с лёгким отскоком.
func _move(yaw_step: float, delta: float) -> void:
	var here := global_position
	var forward := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var step := forward * _speed * delta
	var next := here + step

	# Границы езды: мягко упираемся, а не телепортируемся.
	var clamped_x := clampf(next.x, drive_min_x(), drive_max_x())
	var clamped_z := clampf(next.z, DRIVE_MIN_Z, DRIVE_MAX_Z)
	if not is_equal_approx(clamped_x, next.x) or not is_equal_approx(clamped_z, next.z):
		_speed *= 0.4
	next.x = clamped_x
	next.z = clamped_z

	var attempts: Array = [
		[next, _yaw + yaw_step, 1.0],
		[next, _yaw, 0.97],
		[Vector3(next.x, here.y, here.z), _yaw, 0.92],
		[Vector3(here.x, here.y, next.z), _yaw, 0.92],
		[here, _yaw + yaw_step, 0.5],
	]
	var stuck_depth := _penetration(Transform3D(basis, here))
	for attempt in attempts:
		var target: Vector3 = attempt[0]
		var yaw: float = attempt[1]
		# Скольжение, которое почти не сдвигает машину, — это упор, а не езда.
		if target != here and target != next \
				and Vector2(target.x - here.x, target.z - here.z).length() < step.length() * 0.25:
			continue
		var pose := _terrain_pose(target, yaw, delta)
		var depth := _penetration(pose["transform"])
		# Если уже в чём-то (объект подошёл сам) — разрешаем только выбираться.
		if depth <= 0.0 or depth < stuck_depth - 0.001:
			_yaw = yaw
			_pitch = pose["pitch"]
			_roll = pose["roll"]
			_wheel_travel = pose["travel"]
			global_position = (pose["transform"] as Transform3D).origin
			rotation = Vector3(_pitch, _yaw, _roll)
			_speed *= float(attempt[2])
			return
	_speed = -_speed * 0.2


## Поза на рельефе: высота и наклон по четырём пятнам контакта.
func _terrain_pose(origin: Vector3, yaw: float, delta: float) -> Dictionary:
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var heights: Array[float] = []
	for local in WHEEL_LOCAL:
		heights.append(_wheel_ground(origin, forward, right, local))
	var ground := (heights[0] + heights[1] + heights[2] + heights[3]) * 0.25
	var pitch_target := atan2(
		(heights[0] + heights[1] - heights[2] - heights[3]) * 0.5, WHEELBASE)
	var roll_target := atan2(
		(heights[1] + heights[3] - heights[0] - heights[2]) * 0.5, WHEEL_TRACK_HALF * 2.0)
	var weight := clampf(delta * TERRAIN_TILT_LERP, 0.0, 1.0)
	var pitch := lerp_angle(_pitch, pitch_target, weight)
	var roll := lerp_angle(_roll, roll_target, weight)
	var height := lerpf(global_position.y, ground + GROUND_OFFSET,
		clampf(delta * HEIGHT_LERP, 0.0, 1.0))
	var pose := Transform3D(
		Basis.from_euler(Vector3(pitch, yaw, roll)), Vector3(origin.x, height, origin.z))
	var travel: Array[float] = []
	for index in 4:
		var local: Vector3 = WHEEL_LOCAL[index]
		var plane := (pose * Vector3(local.x, 0.0, local.z)).y
		travel.append(clampf(heights[index] - plane, -WHEEL_TRAVEL, WHEEL_TRAVEL))
	return {"transform": pose, "pitch": pitch, "roll": roll, "travel": travel}


## Исключения для запросов: сама машина и сборы (грибы/ягоды/травы). Они стоят
## на слое мира, но машина их мнёт, а не упирается.
func _obstacle_exclude() -> Array[RID]:
	var exclude: Array[RID] = [get_rid()]
	for node in get_tree().get_nodes_in_group(ForagePickup.FORAGE_GROUP):
		if node is CollisionObject3D:
			exclude.append((node as CollisionObject3D).get_rid())
	return exclude


## Насколько глубоко машина в этой позе заходит в препятствия. 0 — свободно.
func _penetration(pose: Transform3D) -> float:
	var space := get_world_3d().direct_space_state
	var depth := 0.0
	for entry in _query_shapes:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = entry[0]
		query.transform = pose * Transform3D(Basis.IDENTITY, entry[1])
		query.collision_mask = OBSTACLE_MASK
		query.exclude = _obstacle_exclude()
		var contacts := space.collide_shape(query, 8)
		for index in range(0, contacts.size(), 2):
			depth = maxf(depth, maxf(contacts[index].distance_to(contacts[index + 1]), 0.001))
	return depth


func _update_suspension(accel: float, lateral: float, delta: float) -> void:
	# Разгон приседает на корму, тормоз клюёт носом, в повороте кренит наружу.
	var target := Vector2(
		clampf(accel * 0.005, -0.055, 0.055), clampf(-lateral * 0.006, -0.06, 0.06))
	_lean_velocity += ((target - _lean) * SPRING_STIFFNESS - _lean_velocity * SPRING_DAMPING) * delta
	_lean += _lean_velocity * delta
	_apply_suspension()


func _apply_suspension() -> void:
	var lean := Basis.from_euler(Vector3(_lean.x, 0.0, _lean.y))
	var pivot := Vector3(0.0, 0.70, 0.0)
	var offset := Transform3D(lean, pivot - lean * pivot)
	for node in _sprung:
		(node as Node3D).transform = offset * (_sprung[node] as Transform3D)
	for index in _headlights:
		_wheels_mm.set_instance_transform(index, offset * (_headlights[index] as Transform3D))


## Камера не проваливается в стены: луч от кабины, при попадании — ближе.
func _update_camera() -> void:
	if _drive_camera == null:
		return
	var from := to_global(CAMERA_PIVOT)
	var to := to_global(CAMERA_POSITION)
	var ray := PhysicsRayQueryParameters3D.create(from, to, OBSTACLE_MASK, _obstacle_exclude())
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		_drive_camera.position = CAMERA_POSITION
	else:
		_drive_camera.global_position = (hit["position"] as Vector3).move_toward(from, 0.25)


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
	# Западный портал (x < -118): земля лесопилки — плоская плита SawmillZone
	# (y = 0), рельеф долины туда не продолжается.
	if x < -118.0:
		return 0.0
	# Город (x >= 120): ровная плита CityGround (верх на y = 0). terrain_height
	# долины за сеткой 240×240 продолжает считать холмы, и без этой ветки машина
	# у въезда в город взбиралась на невидимый склон (тангаж до 25°, +1–3 м).
	if x >= 120.0:
		return 0.0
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


## Звук пикапа: вызов метода узла PickupSound. Без него (headless, до _ready) молчим.
func _sound_call(method: String, args: Array = []) -> void:
	if _sound != null:
		_sound.callv(method, args)


## Машина на дорожной полосе у лавки (качение там громче и ярче, чем на траве).
func _on_road_surface() -> bool:
	var point := global_position
	return point.x >= ROAD_RECT.x and point.x <= ROAD_RECT.z \
			and point.z >= ROAD_RECT.y and point.z <= ROAD_RECT.w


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
		if not _is_hand_loadable(held):
			EventBus.notification.emit("Этот предмет нельзя положить в кузов")
			return false
		carry.call("consume_carried")
		items.append(held)
		_refresh_cargo()
		_sound_call("play_cargo", [CARGO_SOUND_POS])
		EventBus.notification.emit("В кузов: %s (%d/%d)" % [
			_item_name(held), items.size(), MAX_ITEMS,
		])
		return true

	var item_id := _pick_inventory_item()
	if item_id.is_empty():
		EventBus.notification.emit("Нечего грузить: возьми бутылку в руки или подвези тачку")
		return false
	if not _take_from_inventory(item_id, 1):
		return false
	items.append(item_id)
	_refresh_cargo()
	_sound_call("play_cargo", [CARGO_SOUND_POS])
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
		if _is_hand_loadable(held):
			carry.call("consume_carried")
			items.append(held)
			moved += 1
			target_id = held
		else:
			EventBus.notification.emit("Этот предмет нельзя положить в кузов")
			return 0

	if target_id.is_empty():
		target_id = _pick_inventory_item()
	if target_id.is_empty():
		if moved == 0:
			EventBus.notification.emit("Нечего грузить: возьми товар в руки или подвези тачку")
		return moved

	while not is_full() and _take_from_inventory(target_id, 1):
		items.append(target_id)
		moved += 1

	_refresh_cargo()
	if moved > 0:
		_sound_call("play_cargo", [CARGO_SOUND_POS])
		EventBus.notification.emit("В кузов: %s ×%d (всего %d/%d)" % [
			_item_name(target_id), moved, items.size(), MAX_ITEMS,
		])
	return moved


## Любой предмет из рук можно положить в кузов.
func _is_hand_loadable(item_id: String) -> bool:
	return not item_id.is_empty() and Ids.is_valid_id(item_id)


## Выгрузить кузов физически рядом с машиной: руки игрока → ближайшая тачка →
## PhysProp у кузова. Невидимого инвентаря в игре нет, поэтому товар не
## «прячется в рюкзак», а падает у борта (или сразу в руки, если игрок рядом и
## руки пусты). Возвращает число выгруженных единиц.
func unload_all(_player: Node = null) -> int:
	if items.is_empty():
		EventBus.notification.emit("Кузов пуст")
		return 0
	var tree := get_tree()
	var moved := 0
	while not items.is_empty():
		var item_id: String = items.back()
		# give_near отдаёт по одной: руки → тачка → проп у машины. 0 — мир не
		# принял предмет; единицу оставляем в кузове, ничего не теряем.
		if ItemAccess.give_near(tree, global_position, item_id, 1, true) < 1:
			break
		items.pop_back()
		moved += 1
	_refresh_cargo()
	if moved > 0:
		_sound_call("play_cargo", [CARGO_SOUND_POS])
		EventBus.notification.emit("Выгружено из кузова: %d шт. — у машины" % moved)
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
		_mark_shop_sale()

	var message := "Рейс в лавку: продано %d шт. за %d ₽" % [units, total]
	if bonus > 0:
		message += " (в т.ч. +%d ₽ за опт)" % bonus
	if items.is_empty():
		message += ". Кузов пуст."
	else:
		message += ". В кузове осталось %d шт." % items.size()
	EventBus.notification.emit(message)
	_sound_call("play_cargo", [CARGO_SOUND_POS])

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
	# Пикапа ещё нет во дворе — и подсказки нет (см. _sync_availability).
	if not has_keys():
		return ""
	var count := "%d/%d" % [items.size(), MAX_ITEMS]
	if is_driven():
		return ""
	# Короткая строка без названия предмета: длинная подсказка с «Пустая бутылка»
	# занимала пол-экрана. Подробности (что именно грузится) видно по счётчику.
	if _can_refuel(player):
		return "[E] Заправить пикап"
	var held := ""
	var carry := _carry_of(player)
	if carry != null and bool(carry.call("is_carrying")):
		held = String(carry.get("carried_item_id"))
	var can_load := false
	if not held.is_empty():
		can_load = is_loadable(held)
	if not can_load:
		can_load = not _pick_inventory_item().is_empty()
	var load := "[E] Погрузить груз (%s)" % count if can_load else "[E] Груз (%s)" % count
	# С ношей в руках «[F] Сесть» — обманка: can_enter всё равно откажет. Вместо неё
	# коротко говорим, что сделать с предметом (те же слова, что и в уведомлении).
	if not held.is_empty():
		return "%s · Сначала уберите предмет [F]" % load
	var seat := "[F] Сесть" if has_keys() else UNLOCK_HINT
	return "%s · %s" % [load, seat]


## [R] у пикапа — только выгрузка кузова наружу (руки/тачка/куча у борта).
## Продажи здесь нет: товар сдаётся лавке у прилавка (ShopInteractable).
func get_alt_prompt(_player: Node) -> String:
	if items.is_empty():
		return ""
	return "[R] Выгрузить кузов (%d шт.)" % items.size()


func alt_interact(player: Node) -> void:
	unload_all(player)


func interact(player: Node) -> void:
	# Канистра в руках у машины: [E] заправляет пикап (одноразово).
	if _can_refuel(player):
		_refuel(player)
		return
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
	game.broken.connect(_on_packing_cancelled)
	_packing = game

	var layer := get_tree().get_first_node_in_group(MINIGAME_LAYER_GROUP)
	if layer != null:
		layer.add_child(game)
	else:
		get_tree().root.add_child(game)
	# Пикап — «станок» для 3D-процесса: мир игры крепится к кузову, а не к (0,0,0).
	game.open({
		"title": "Упаковка дюжины",
		"station_name": "Упаковка дюжины",
		"station": self,
		"time_limit": PACKING_TIME_LIMIT,
	})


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


# ---------------------------------------------------------------------------
# Предметы
# ---------------------------------------------------------------------------

## Что вообще можно положить в кузов: бутылки (тег bottle), товар на продажу
## (sale) и лесные дары (forage).
func is_loadable(item_id: String) -> bool:
	if item_id.is_empty() or not Ids.is_valid_id(item_id):
		return false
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


## Рейс в лавку — это продажа в лавку, а не первая партия Степану: first_sale_done
## ставит только он сам за 6 бутылок классики (иначе награда Степана падала бы
## за одну бутылку, сбытую в городе).
func _mark_shop_sale() -> void:
	if bool(WorldState.quest_flags.get("first_shop_sale_done", false)):
		return
	WorldState.quest_flags["first_shop_sale_done"] = true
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
		[Vector3(0.0, 0.52, 0.0), Vector3(1.20, 0.18, 4.04), BODY_DARK],
		[Vector3(0.0, 0.57, -2.13), Vector3(1.92, 0.17, 0.14), METAL],
		[Vector3(0.0, 0.57, 2.13), Vector3(1.92, 0.15, 0.13), METAL],
		# Клыки-ограничители на бамперах.
		[Vector3(-0.46, 0.65, -2.15), Vector3(0.075, 0.19, 0.075), METAL],
		[Vector3(0.46, 0.65, -2.15), Vector3(0.075, 0.19, 0.075), METAL],
		[Vector3(-0.46, 0.64, 2.145), Vector3(0.07, 0.17, 0.07), METAL],
		[Vector3(0.46, 0.64, 2.145), Vector3(0.07, 0.17, 0.07), METAL],
		[Vector3(-0.95, 0.53, -0.25), Vector3(0.18, 0.06, 1.40), BODY_DARK],
		[Vector3(0.95, 0.53, -0.25), Vector3(0.18, 0.06, 1.40), BODY_DARK],
		# Рифлёные накладки и кронштейны подножек.
		[Vector3(-0.985, 0.566, -0.25), Vector3(0.10, 0.012, 0.86), METAL],
		[Vector3(0.985, 0.566, -0.25), Vector3(0.10, 0.012, 0.86), METAL],
		[Vector3(-0.94, 0.49, -0.78), Vector3(0.15, 0.05, 0.07), BODY_DARK],
		[Vector3(0.94, 0.49, -0.78), Vector3(0.15, 0.05, 0.07), BODY_DARK],
		[Vector3(-0.94, 0.49, 0.28), Vector3(0.15, 0.05, 0.07), BODY_DARK],
		[Vector3(0.94, 0.49, 0.28), Vector3(0.15, 0.05, 0.07), BODY_DARK],
		# --- капот: узкий, между колёсами ---
		[Vector3(0.0, 0.88, -1.52), Vector3(1.36, 0.44, 1.02), BODY],
		[Vector3(0.0, 1.13, -1.48), Vector3(1.22, 0.08, 0.94), BODY_LIGHT],
		[Vector3(0.0, 1.11, -1.97), Vector3(1.28, 0.08, 0.18), BODY_LIGHT, Vector3(-22, 0, 0)],
		# Хромированная полоса по центру капота и молдинг передка.
		[Vector3(0.0, 1.176, -1.47), Vector3(0.04, 0.014, 0.90), METAL],
		[Vector3(0.0, 1.085, -2.045), Vector3(0.94, 0.03, 0.035), METAL],
		# Антенна на переднем крыле.
		[Vector3(0.80, 1.50, -1.16), Vector3(0.014, 0.58, 0.014), METAL, Vector3(-8, 0, 6)],
		# --- кабина полая: пол, двери, щиток, задняя стенка, пояс по кругу ---
		[Vector3(0.0, 0.74, -0.40), Vector3(1.66, 0.24, 1.17), BODY_DARK],
		[Vector3(-0.86, 0.92, -0.40), Vector3(0.08, 0.64, 1.24), BODY],
		[Vector3(0.86, 0.92, -0.40), Vector3(0.08, 0.64, 1.24), BODY],
		[Vector3(0.0, 0.92, -0.995), Vector3(1.64, 0.64, 0.05), BODY],
		[Vector3(0.0, 0.92, 0.195), Vector3(1.64, 0.64, 0.05), BODY],
		[Vector3(-0.87, 1.24, -0.40), Vector3(0.10, 0.06, 1.28), BODY_LIGHT],
		[Vector3(0.87, 1.24, -0.40), Vector3(0.10, 0.06, 1.28), BODY_LIGHT],
		[Vector3(0.0, 1.24, -1.015), Vector3(1.64, 0.06, 0.05), BODY_LIGHT],
		[Vector3(0.0, 1.24, 0.215), Vector3(1.64, 0.06, 0.05), BODY_LIGHT],
		# Хромированные молдинги по поясу дверей.
		[Vector3(-0.925, 1.245, -0.40), Vector3(0.012, 0.022, 1.26), METAL],
		[Vector3(0.925, 1.245, -0.40), Vector3(0.012, 0.022, 1.26), METAL],
		# --- скруглённая крыша ---
		[Vector3(0.0, 1.79, -0.36), Vector3(1.74, 0.10, 1.15), BODY],
		[Vector3(0.0, 1.87, -0.37), Vector3(1.56, 0.08, 0.96), CREAM],
		[Vector3(0.0, 1.91, -0.37), Vector3(1.20, 0.04, 0.70), CREAM],
		# Водостоки и хромовые рейки на крыше.
		[Vector3(-0.875, 1.775, -0.36), Vector3(0.022, 0.022, 1.10), METAL_DARK],
		[Vector3(0.875, 1.775, -0.36), Vector3(0.022, 0.022, 1.10), METAL_DARK],
		[Vector3(-0.70, 1.892, -0.37), Vector3(0.028, 0.014, 0.82), METAL],
		[Vector3(0.70, 1.892, -0.37), Vector3(0.028, 0.014, 0.82), METAL],
		# --- стойки (от пояса до крыши) и задняя стенка ---
		[Vector3(-0.83, 1.508, -0.938), Vector3(0.09, 0.51, 0.09), BODY, Vector3(13, 0, 0)],
		[Vector3(0.83, 1.508, -0.938), Vector3(0.09, 0.51, 0.09), BODY, Vector3(13, 0, 0)],
		[Vector3(-0.83, 1.505, 0.15), Vector3(0.11, 0.49, 0.12), BODY],
		[Vector3(0.83, 1.505, 0.15), Vector3(0.11, 0.49, 0.12), BODY],
		[Vector3(0.0, 1.365, 0.19), Vector3(1.55, 0.19, 0.05), BODY],
		# --- двери: щели и ручки ---
		[Vector3(-0.905, 0.95, -0.86), Vector3(0.012, 0.56, 0.02), BODY_DARK],
		[Vector3(0.905, 0.95, -0.86), Vector3(0.012, 0.56, 0.02), BODY_DARK],
		[Vector3(-0.905, 0.95, 0.06), Vector3(0.012, 0.56, 0.02), BODY_DARK],
		[Vector3(0.905, 0.95, 0.06), Vector3(0.012, 0.56, 0.02), BODY_DARK],
		[Vector3(-0.92, 1.10, -0.12), Vector3(0.03, 0.05, 0.18), METAL],
		[Vector3(0.92, 1.10, -0.12), Vector3(0.03, 0.05, 0.18), METAL],
		# --- решётка радиатора: рамка, 5 ламелей и 2 вертикальных ребра ---
		[Vector3(0.0, 0.86, -2.04), Vector3(0.78, 0.38, 0.04), METAL_DARK],
		[Vector3(0.0, 0.68, -2.055), Vector3(0.84, 0.03, 0.055), METAL],
		[Vector3(0.0, 1.04, -2.055), Vector3(0.84, 0.03, 0.055), METAL],
		[Vector3(-0.41, 0.86, -2.055), Vector3(0.03, 0.34, 0.055), METAL],
		[Vector3(0.41, 0.86, -2.055), Vector3(0.03, 0.34, 0.055), METAL],
		[Vector3(0.0, 0.735, -2.075), Vector3(0.74, 0.030, 0.03), METAL],
		[Vector3(0.0, 0.798, -2.075), Vector3(0.74, 0.030, 0.03), METAL],
		[Vector3(0.0, 0.861, -2.075), Vector3(0.74, 0.030, 0.03), METAL],
		[Vector3(0.0, 0.924, -2.075), Vector3(0.74, 0.030, 0.03), METAL],
		[Vector3(0.0, 0.987, -2.075), Vector3(0.74, 0.030, 0.03), METAL],
		[Vector3(-0.17, 0.86, -2.065), Vector3(0.035, 0.31, 0.035), METAL_DARK],
		[Vector3(0.17, 0.86, -2.065), Vector3(0.035, 0.31, 0.035), METAL_DARK],
		# --- задняя панель под бортом, фонари и номер ---
		[Vector3(0.0, 0.79, 2.085), Vector3(1.68, 0.30, 0.07), BODY_DARK],
		[Vector3(0.0, 0.93, 2.10), Vector3(1.74, 0.03, 0.08), METAL_DARK],
		[Vector3(-0.66, 0.78, 2.13), Vector3(0.18, 0.12, 0.06), TAIL],
		[Vector3(0.66, 0.78, 2.13), Vector3(0.18, 0.12, 0.06), TAIL],
		[Vector3(0.0, 0.93, 2.13), Vector3(0.72, 0.022, 0.05), METAL],
		# --- зеркала ---
		[Vector3(-0.95, 1.34, -0.95), Vector3(0.14, 0.04, 0.04), METAL],
		[Vector3(0.95, 1.34, -0.95), Vector3(0.14, 0.04, 0.04), METAL],
		[Vector3(-1.02, 1.40, -0.95), Vector3(0.06, 0.18, 0.14), BODY_DARK],
		[Vector3(1.02, 1.40, -0.95), Vector3(0.06, 0.18, 0.14), BODY_DARK],
		# --- открытая платформа: пол, доски, низкие борта ---
		[Vector3(0.0, 0.95, 1.21), Vector3(1.82, 0.08, 1.84), BODY_DARK],
		[Vector3(-0.68, 1.01, 1.21), Vector3(0.31, 0.04, 1.76), WOOD],
		[Vector3(-0.34, 1.01, 1.21), Vector3(0.31, 0.04, 1.76), WOOD_LIGHT],
		[Vector3(0.00, 1.01, 1.21), Vector3(0.31, 0.04, 1.76), WOOD],
		[Vector3(0.34, 1.01, 1.21), Vector3(0.31, 0.04, 1.76), WOOD_LIGHT],
		[Vector3(0.68, 1.01, 1.21), Vector3(0.31, 0.04, 1.76), WOOD],
		[Vector3(-0.91, 1.11, 1.21), Vector3(0.08, 0.18, 1.82), WOOD],
		[Vector3(0.91, 1.11, 1.21), Vector3(0.08, 0.18, 1.82), WOOD],
		[Vector3(-0.91, 1.31, 1.21), Vector3(0.08, 0.15, 1.82), WOOD_LIGHT],
		[Vector3(0.91, 1.31, 1.21), Vector3(0.08, 0.15, 1.82), WOOD_LIGHT],
		[Vector3(0.0, 1.19, 0.32), Vector3(1.82, 0.40, 0.06), WOOD],
		[Vector3(-0.91, 1.20, 0.34), Vector3(0.11, 0.42, 0.11), METAL_DARK],
		[Vector3(0.91, 1.20, 0.34), Vector3(0.11, 0.42, 0.11), METAL_DARK],
		[Vector3(-0.91, 1.20, 2.09), Vector3(0.11, 0.42, 0.11), METAL_DARK],
		[Vector3(0.91, 1.20, 2.09), Vector3(0.11, 0.42, 0.11), METAL_DARK],
		# Деревянные накладки на верхние кромки бортов и крюки для верёвки.
		[Vector3(-0.91, 1.405, 1.21), Vector3(0.115, 0.035, 1.86), WOOD_DARK],
		[Vector3(0.91, 1.405, 1.21), Vector3(0.115, 0.035, 1.86), WOOD_DARK],
		[Vector3(0.0, 1.41, 0.32), Vector3(1.82, 0.035, 0.08), WOOD_DARK],
		[Vector3(-0.957, 1.26, 0.55), Vector3(0.022, 0.025, 0.09), METAL],
		[Vector3(-0.957, 1.26, 1.21), Vector3(0.022, 0.025, 0.09), METAL],
		[Vector3(-0.957, 1.26, 1.87), Vector3(0.022, 0.025, 0.09), METAL],
		[Vector3(0.957, 1.26, 0.55), Vector3(0.022, 0.025, 0.09), METAL],
		[Vector3(0.957, 1.26, 1.21), Vector3(0.022, 0.025, 0.09), METAL],
		[Vector3(0.957, 1.26, 1.87), Vector3(0.022, 0.025, 0.09), METAL],
		# --- откидной задний борт с петлями ---
		[Vector3(0.0, 1.19, 2.10), Vector3(1.76, 0.36, 0.06), WOOD_LIGHT],
		[Vector3(0.0, 1.39, 2.10), Vector3(1.80, 0.05, 0.09), WOOD_DARK],
		[Vector3(-0.70, 0.99, 2.14), Vector3(0.12, 0.08, 0.05), METAL],
		[Vector3(0.70, 0.99, 2.14), Vector3(0.12, 0.08, 0.05), METAL],
		# --- салон: два сиденья с подголовниками (водитель слева, -X) ---
		[Vector3(-0.38, 0.90, -0.20), Vector3(0.44, 0.08, 0.36), METAL_DARK],
		[Vector3(0.38, 0.90, -0.20), Vector3(0.44, 0.08, 0.36), METAL_DARK],
		[Vector3(-0.38, 0.99, -0.20), Vector3(0.52, 0.12, 0.44), SEAT],
		[Vector3(0.38, 0.99, -0.20), Vector3(0.52, 0.12, 0.44), SEAT],
		[Vector3(-0.38, 1.25, 0.06), Vector3(0.52, 0.44, 0.10), SEAT, Vector3(10, 0, 0)],
		[Vector3(0.38, 1.25, 0.06), Vector3(0.52, 0.44, 0.10), SEAT, Vector3(10, 0, 0)],
		[Vector3(-0.38, 1.56, 0.10), Vector3(0.24, 0.11, 0.08), SEAT],
		[Vector3(0.38, 1.56, 0.10), Vector3(0.24, 0.11, 0.08), SEAT],
		# --- панель приборов: торпедо, козырёк щитка, циферблаты, бардачок ---
		[Vector3(0.0, 1.19, -0.885), Vector3(1.62, 0.14, 0.17), WOOD_DARK],
		[Vector3(-0.38, 1.28, -0.87), Vector3(0.34, 0.04, 0.14), BODY_DARK],
		[Vector3(-0.45, 1.20, -0.797), Vector3(0.09, 0.08, 0.012), CREAM],
		[Vector3(-0.31, 1.20, -0.797), Vector3(0.09, 0.08, 0.012), CREAM],
		[Vector3(0.38, 1.18, -0.797), Vector3(0.36, 0.08, 0.012), WOOD],
		# --- рулевая колонка, перекладина баранки, рычаг КПП ---
		[Vector3(-0.38, 1.198, -0.711), Vector3(0.05, 0.05, 0.20), METAL_DARK, Vector3(-25, 0, 0)],
		[Vector3(-0.38, 1.24, -0.62), Vector3(0.29, 0.025, 0.025), METAL_DARK],
		[Vector3(0.0, 1.01, -0.42), Vector3(0.035, 0.30, 0.035), METAL, Vector3(-12, 0, 0)],
		[Vector3(0.0, 1.17, -0.452), Vector3(0.07, 0.07, 0.07), BODY_DARK],
		# --- обшивка дверей ---
		[Vector3(-0.814, 1.06, -0.40), Vector3(0.012, 0.22, 0.96), CREAM],
		[Vector3(0.814, 1.06, -0.40), Vector3(0.012, 0.22, 0.96), CREAM],
		# --- брызговики: задние с кронштейнами и полосой, передние под дверьми ---
		[Vector3(-0.86, 0.50, 1.88), Vector3(0.30, 0.70, 0.03), RUBBER],
		[Vector3(0.86, 0.50, 1.88), Vector3(0.30, 0.70, 0.03), RUBBER],
		[Vector3(-0.86, 0.90, 1.885), Vector3(0.12, 0.10, 0.03), METAL_DARK],
		[Vector3(0.86, 0.90, 1.885), Vector3(0.12, 0.10, 0.03), METAL_DARK],
		[Vector3(-0.86, 0.26, 1.899), Vector3(0.24, 0.05, 0.008), CREAM],
		[Vector3(0.86, 0.26, 1.899), Vector3(0.24, 0.05, 0.008), CREAM],
		[Vector3(-0.86, 0.345, -0.93), Vector3(0.28, 0.29, 0.028), RUBBER],
		[Vector3(0.86, 0.345, -0.93), Vector3(0.28, 0.29, 0.028), RUBBER],
		[Vector3(-0.86, 0.56, -0.93), Vector3(0.14, 0.13, 0.024), METAL_DARK],
		[Vector3(0.86, 0.56, -0.93), Vector3(0.14, 0.13, 0.024), METAL_DARK],
		# --- задний номер: тёмная подложка, светлая табличка, знаки ---
		[Vector3(0.0, 0.765, 2.125), Vector3(0.44, 0.185, 0.024), PLATE_INK],
		[Vector3(0.0, 0.765, 2.142), Vector3(0.40, 0.135, 0.018), CREAM],
		[Vector3(-0.135, 0.765, 2.156), Vector3(0.045, 0.075, 0.010), PLATE_INK],
		[Vector3(-0.080, 0.765, 2.156), Vector3(0.035, 0.075, 0.010), PLATE_INK],
		[Vector3(-0.025, 0.765, 2.156), Vector3(0.030, 0.075, 0.010), PLATE_INK],
		[Vector3(0.030, 0.765, 2.156), Vector3(0.035, 0.075, 0.010), PLATE_INK],
		[Vector3(0.085, 0.765, 2.156), Vector3(0.030, 0.075, 0.010), PLATE_INK],
		[Vector3(0.140, 0.765, 2.156), Vector3(0.040, 0.075, 0.010), PLATE_INK],
		# --- передний номер на бампере ---
		[Vector3(0.0, 0.565, -2.208), Vector3(0.42, 0.145, 0.022), PLATE_INK],
		[Vector3(0.0, 0.565, -2.224), Vector3(0.38, 0.105, 0.016), CREAM],
		[Vector3(-0.125, 0.565, -2.236), Vector3(0.040, 0.058, 0.008), PLATE_INK],
		[Vector3(-0.072, 0.565, -2.236), Vector3(0.034, 0.058, 0.008), PLATE_INK],
		[Vector3(-0.020, 0.565, -2.236), Vector3(0.030, 0.058, 0.008), PLATE_INK],
		[Vector3(0.030, 0.565, -2.236), Vector3(0.034, 0.058, 0.008), PLATE_INK],
		[Vector3(0.082, 0.565, -2.236), Vector3(0.030, 0.058, 0.008), PLATE_INK],
		[Vector3(0.130, 0.565, -2.236), Vector3(0.036, 0.058, 0.008), PLATE_INK],
		# --- хромовые накладки и резиновые полосы бамперов, фаркоп ---
		[Vector3(0.0, 0.650, -2.135), Vector3(1.94, 0.022, 0.12), HUB],
		[Vector3(0.0, 0.640, 2.132), Vector3(1.94, 0.022, 0.11), HUB],
		[Vector3(0.0, 0.500, -2.203), Vector3(1.86, 0.030, 0.014), RUBBER],
		[Vector3(0.0, 0.505, 2.198), Vector3(1.86, 0.030, 0.014), RUBBER],
		[Vector3(0.0, 0.490, 2.215), Vector3(0.075, 0.060, 0.09), METAL_DARK],
		[Vector3(0.0, 0.545, 2.245), Vector3(0.055, 0.065, 0.055), METAL],
		# --- жалюзи на бортах капота, хромовая полоса, фигурка и эмблема ---
		[Vector3(-0.686, 1.00, -1.24), Vector3(0.012, 0.11, 0.04), METAL_DARK, Vector3(24, 0, 0)],
		[Vector3(-0.686, 1.00, -1.36), Vector3(0.012, 0.11, 0.04), METAL_DARK, Vector3(24, 0, 0)],
		[Vector3(-0.686, 1.00, -1.48), Vector3(0.012, 0.11, 0.04), METAL_DARK, Vector3(24, 0, 0)],
		[Vector3(0.686, 1.00, -1.24), Vector3(0.012, 0.11, 0.04), METAL_DARK, Vector3(24, 0, 0)],
		[Vector3(0.686, 1.00, -1.36), Vector3(0.012, 0.11, 0.04), METAL_DARK, Vector3(24, 0, 0)],
		[Vector3(0.686, 1.00, -1.48), Vector3(0.012, 0.11, 0.04), METAL_DARK, Vector3(24, 0, 0)],
		[Vector3(-0.684, 0.79, -1.52), Vector3(0.014, 0.028, 0.94), HUB],
		[Vector3(0.684, 0.79, -1.52), Vector3(0.014, 0.028, 0.94), HUB],
		[Vector3(0.0, 1.185, -2.005), Vector3(0.050, 0.030, 0.060), METAL_DARK],
		[Vector3(0.0, 1.218, -1.998), Vector3(0.020, 0.055, 0.110), METAL],
		[Vector3(-0.065, 1.232, -1.990), Vector3(0.130, 0.016, 0.035), METAL, Vector3(0, 0, -16)],
		[Vector3(0.065, 1.232, -1.990), Vector3(0.130, 0.016, 0.035), METAL, Vector3(0, 0, 16)],
		[Vector3(0.0, 1.040, -2.088), Vector3(0.16, 0.045, 0.03), METAL],
		[Vector3(0.0, 1.040, -2.106), Vector3(0.10, 0.024, 0.008), CREAM],
		# --- козырёк над лобовым стеклом с хромовой кромкой и дворники ---
		[Vector3(0.0, 1.742, -1.005), Vector3(1.62, 0.022, 0.14), BODY_LIGHT, Vector3(-18, 0, 0)],
		[Vector3(0.0, 1.720, -1.072), Vector3(1.64, 0.018, 0.018), HUB],
		[Vector3(-0.32, 1.322, -1.002), Vector3(0.36, 0.014, 0.014), RUBBER, Vector3(13, 0, 0)],
		[Vector3(0.32, 1.322, -1.002), Vector3(0.36, 0.014, 0.014), RUBBER, Vector3(13, 0, 0)],
		[Vector3(-0.50, 1.292, -1.008), Vector3(0.032, 0.055, 0.028), BODY_DARK],
		[Vector3(0.50, 1.292, -1.008), Vector3(0.032, 0.055, 0.028), BODY_DARK],
		# --- плафон над задним стеклом кабины ---
		[Vector3(0.0, 1.712, 0.215), Vector3(0.090, 0.030, 0.045), METAL_DARK],
		[Vector3(0.0, 1.700, 0.228), Vector3(0.070, 0.050, 0.035), CREAM],
		# --- личинки замков и хромовые полоски на порогах ---
		[Vector3(-0.912, 1.030, -0.040), Vector3(0.025, 0.035, 0.035), HUB],
		[Vector3(0.912, 1.030, -0.040), Vector3(0.025, 0.035, 0.035), HUB],
		[Vector3(-0.906, 0.622, -0.40), Vector3(0.018, 0.022, 1.12), HUB],
		[Vector3(0.906, 0.622, -0.40), Vector3(0.018, 0.022, 1.12), HUB],
		# --- рёбра бортов, стяжные полосы с заклёпками ---
		[Vector3(-0.953, 1.07, 1.21), Vector3(0.014, 0.024, 1.80), WOOD_DARK],
		[Vector3(0.953, 1.07, 1.21), Vector3(0.014, 0.024, 1.80), WOOD_DARK],
		[Vector3(-0.953, 1.16, 1.21), Vector3(0.014, 0.024, 1.80), WOOD_DARK],
		[Vector3(0.953, 1.16, 1.21), Vector3(0.014, 0.024, 1.80), WOOD_DARK],
		[Vector3(-0.953, 1.30, 1.21), Vector3(0.014, 0.024, 1.80), WOOD_DARK],
		[Vector3(0.953, 1.30, 1.21), Vector3(0.014, 0.024, 1.80), WOOD_DARK],
		[Vector3(-0.953, 1.36, 1.21), Vector3(0.014, 0.024, 1.80), WOOD_DARK],
		[Vector3(0.953, 1.36, 1.21), Vector3(0.014, 0.024, 1.80), WOOD_DARK],
		[Vector3(-0.957, 1.20, 0.70), Vector3(0.014, 0.40, 0.06), METAL_DARK],
		[Vector3(0.957, 1.20, 0.70), Vector3(0.014, 0.40, 0.06), METAL_DARK],
		[Vector3(-0.957, 1.20, 1.72), Vector3(0.014, 0.40, 0.06), METAL_DARK],
		[Vector3(0.957, 1.20, 1.72), Vector3(0.014, 0.40, 0.06), METAL_DARK],
		[Vector3(-0.966, 1.08, 0.70), Vector3(0.012, 0.032, 0.032), HUB],
		[Vector3(-0.966, 1.20, 0.70), Vector3(0.012, 0.032, 0.032), HUB],
		[Vector3(-0.966, 1.32, 0.70), Vector3(0.012, 0.032, 0.032), HUB],
		[Vector3(-0.966, 1.08, 1.72), Vector3(0.012, 0.032, 0.032), HUB],
		[Vector3(-0.966, 1.20, 1.72), Vector3(0.012, 0.032, 0.032), HUB],
		[Vector3(-0.966, 1.32, 1.72), Vector3(0.012, 0.032, 0.032), HUB],
		[Vector3(0.966, 1.08, 0.70), Vector3(0.012, 0.032, 0.032), HUB],
		[Vector3(0.966, 1.20, 0.70), Vector3(0.012, 0.032, 0.032), HUB],
		[Vector3(0.966, 1.32, 0.70), Vector3(0.012, 0.032, 0.032), HUB],
		[Vector3(0.966, 1.08, 1.72), Vector3(0.012, 0.032, 0.032), HUB],
		[Vector3(0.966, 1.20, 1.72), Vector3(0.012, 0.032, 0.032), HUB],
		[Vector3(0.966, 1.32, 1.72), Vector3(0.012, 0.032, 0.032), HUB],
		# --- маркеры на крыльях: янтарные спереди, красные сзади ---
		[Vector3(-0.87, 0.950, -1.72), Vector3(0.07, 0.07, 0.10), AMBER],
		[Vector3(0.87, 0.950, -1.72), Vector3(0.07, 0.07, 0.10), AMBER],
		[Vector3(-0.87, 0.950, 1.72), Vector3(0.07, 0.07, 0.10), TAIL],
		[Vector3(0.87, 0.950, 1.72), Vector3(0.07, 0.07, 0.10), TAIL],
		# --- задний борт: рёбра, стяжная полоса с заклёпками, защёлки ---
		[Vector3(0.0, 1.10, 2.140), Vector3(1.72, 0.035, 0.02), WOOD_DARK],
		[Vector3(0.0, 1.28, 2.140), Vector3(1.72, 0.035, 0.02), WOOD_DARK],
		[Vector3(0.0, 1.20, 2.144), Vector3(0.065, 0.32, 0.012), METAL_DARK],
		[Vector3(0.0, 1.08, 2.156), Vector3(0.010, 0.032, 0.032), HUB],
		[Vector3(0.0, 1.20, 2.156), Vector3(0.010, 0.032, 0.032), HUB],
		[Vector3(0.0, 1.32, 2.156), Vector3(0.010, 0.032, 0.032), HUB],
		[Vector3(-0.80, 1.37, 2.148), Vector3(0.06, 0.03, 0.03), METAL_DARK],
		[Vector3(0.80, 1.37, 2.148), Vector3(0.06, 0.03, 0.03), METAL_DARK],
	]
	var instance := _make_colored_multimesh(parts, "Body")
	add_child(instance)

	_counter = Label3D.new()
	_counter.name = "CargoCounter"
	_counter.font_size = 40
	_counter.pixel_size = 0.006
	_counter.outline_size = 6
	_counter.modulate = Color(0.98, 0.94, 0.80)
	_counter.position = Vector3(0.0, 1.20, 2.17)
	_counter.text = "КУЗОВ 0/%d" % MAX_ITEMS
	add_child(_counter)


## Стёкла — отдельный полупрозрачный слой: сквозь него видно сиденье и руль.
func _build_glass() -> void:
	var instance := _make_colored_multimesh([
		[Vector3(0.0, 1.508, -0.938), Vector3(1.57, 0.50, 0.03), GLASS, Vector3(13, 0, 0)],
		[Vector3(-0.86, 1.50, -0.39), Vector3(0.03, 0.48, 1.00), GLASS],
		[Vector3(0.86, 1.50, -0.39), Vector3(0.03, 0.48, 1.00), GLASS],
		[Vector3(0.0, 1.60, 0.19), Vector3(1.56, 0.28, 0.03), GLASS],
	], "Glass")
	var material := instance.material_override as StandardMaterial3D
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 1.0, 1.0, 0.45)
	material.roughness = 0.15
	add_child(instance)


## Скруглённые кромки сидений: валики-цилиндры по верху спинок, подголовников
## и по передней кромке подушек (отдельный слой, 1 draw call).
func _build_cabin_rounds() -> void:
	var across := Vector3(0, 0, 90)
	var parts: Array = []
	for x: float in [-0.38, 0.38]:
		parts.append([Vector3(x, 1.467, 0.098), Vector3(0.10, 0.52, 0.10), SEAT, across])
		parts.append([Vector3(x, 0.99, -0.42), Vector3(0.12, 0.52, 0.12), SEAT, across])
		parts.append([Vector3(x, 1.615, 0.10), Vector3(0.08, 0.24, 0.08), SEAT, across])
	add_child(_make_colored_multimesh(parts, "CabinRounds", _round_cylinder()))


## Выхлоп с глушителем, стёкла зеркал, крышка бака и плафоны на крыше —
## один слой цилиндров (1 draw call).
func _build_trim() -> void:
	var along_z := Vector3(90, 0, 0)
	var along_x := Vector3(0, 0, 90)
	var parts: Array = [
		[Vector3(0.62, 0.36, 1.80), Vector3(0.085, 0.88, 0.085), METAL_DARK, along_z],
		[Vector3(0.60, 0.34, 1.12), Vector3(0.19, 0.56, 0.19), METAL_DARK, along_z],
		[Vector3(-1.02, 1.415, -0.877), Vector3(0.05, 0.018, 0.10), MIRROR, along_z],
		[Vector3(1.02, 1.415, -0.877), Vector3(0.05, 0.018, 0.10), MIRROR, along_z],
		[Vector3(0.962, 1.10, 0.95), Vector3(0.115, 0.020, 0.115), METAL_DARK, along_x],
		[Vector3(0.976, 1.10, 0.95), Vector3(0.05, 0.016, 0.05), METAL, along_x],
	]
	for x: float in [-0.52, 0.0, 0.52]:
		parts.append([Vector3(x, 1.845, -0.94), Vector3(0.075, 0.035, 0.075), AMBER, along_z])
	add_child(_make_colored_multimesh(parts, "Trim", _round_cylinder()))


func _round_cylinder() -> CylinderMesh:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.5
	cylinder.bottom_radius = 0.5
	cylinder.height = 1.0
	cylinder.radial_segments = GraphicsSettings.seg(14)
	cylinder.rings = 1
	return cylinder


## Колёса, ступицы и круглые фары — один MultiMesh цилиндров. Колёса
## (индексы 0–7: 4 шины + 4 диска) переписываются каждый кадр в _update_wheels.
func _build_wheels() -> void:
	_wheels_mm = MultiMesh.new()
	_wheels_mm.transform_format = MultiMesh.TRANSFORM_3D
	_wheels_mm.use_colors = true
	_wheels_mm.mesh = _make_revolved_puck(GraphicsSettings.seg(40))
	_wheels_mm.instance_count = WHEEL_STATIC_COUNT
	for index in 4:
		_wheels_mm.set_instance_color(index, TIRE)
		# Диск темнее хрома спиц, чтобы звезда читалась на его фоне.
		_wheels_mm.set_instance_color(index + 4, METAL_DARK)

	var headlights: Array[Vector3] = [
		Vector3(-0.52, 0.92, -2.05), Vector3(0.52, 0.92, -2.05),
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

	for index in range(8, WHEEL_STATIC_COUNT):
		_headlights[index] = _wheels_mm.get_instance_transform(index)

	var instance := MultiMeshInstance3D.new()
	instance.name = "Wheels"
	instance.multimesh = _wheels_mm
	instance.material_override = _vertex_color_material()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


## Гладкие дуги крыльев над всеми колёсами: один меш с цветом вершин (1 draw call).
## Каждая дуга — полоса-сегмент по радиусу вокруг колеса (16°…164°), с толщиной.
func _build_fenders() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := GraphicsSettings.seg(30)
	var a0 := deg_to_rad(16.0)
	var a1 := deg_to_rad(164.0)
	var r_out := FENDER_RADIUS + 0.035
	var r_in := FENDER_RADIUS - 0.035
	for wheel in WHEEL_LOCAL:
		var x0 := signf(wheel.x) * 0.70
		var x1 := signf(wheel.x) * 1.04
		for i in segments:
			var ta := lerpf(a0, a1, float(i) / float(segments))
			var tb := lerpf(a0, a1, float(i + 1) / float(segments))
			var oa := Vector2(wheel.y + sin(ta) * r_out, wheel.z + cos(ta) * r_out)
			var ob := Vector2(wheel.y + sin(tb) * r_out, wheel.z + cos(tb) * r_out)
			var ia := Vector2(wheel.y + sin(ta) * r_in, wheel.z + cos(ta) * r_in)
			var ib := Vector2(wheel.y + sin(tb) * r_in, wheel.z + cos(tb) * r_in)
			var o0a := Vector3(x0, oa.x, oa.y)
			var o1a := Vector3(x1, oa.x, oa.y)
			var o0b := Vector3(x0, ob.x, ob.y)
			var o1b := Vector3(x1, ob.x, ob.y)
			var i0a := Vector3(x0, ia.x, ia.y)
			var i1a := Vector3(x1, ia.x, ia.y)
			var i0b := Vector3(x0, ib.x, ib.y)
			var i1b := Vector3(x1, ib.x, ib.y)
			_fender_quad(st, o0a, o1a, o1b, o0b)
			_fender_quad(st, i0b, i1b, i1a, i0a)
			_fender_quad(st, o0b, o0a, i0a, i0b)
			_fender_quad(st, o1a, o1b, i1b, i1a)
		# Торцы дуги.
		var oa0 := Vector2(wheel.y + sin(a0) * r_out, wheel.z + cos(a0) * r_out)
		var ia0 := Vector2(wheel.y + sin(a0) * r_in, wheel.z + cos(a0) * r_in)
		var oa1 := Vector2(wheel.y + sin(a1) * r_out, wheel.z + cos(a1) * r_out)
		var ia1 := Vector2(wheel.y + sin(a1) * r_in, wheel.z + cos(a1) * r_in)
		_fender_quad(st,
			Vector3(x0, oa0.x, oa0.y), Vector3(x0, ia0.x, ia0.y),
			Vector3(x1, ia0.x, ia0.y), Vector3(x1, oa0.x, oa0.y))
		_fender_quad(st,
			Vector3(x1, oa1.x, oa1.y), Vector3(x1, ia1.x, ia1.y),
			Vector3(x0, ia1.x, ia1.y), Vector3(x0, oa1.x, oa1.y))
	st.generate_normals()
	var mesh := st.commit()
	var instance := MeshInstance3D.new()
	instance.name = "Fenders"
	instance.mesh = mesh
	instance.material_override = _vertex_color_material()
	add_child(instance)


func _fender_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for p in [a, b, c, a, c, d]:
		st.set_color(BODY)
		st.add_vertex(p)


func _make_revolved_puck(sides: int) -> ArrayMesh:
	# Точёный «диск»: скруглённые плечики и плоские торцы. Идёт и на шины,
	# и на ступицы, и на фары — форма читается гладкой на любом масштабе.
	var profile: Array[Vector2] = [
		Vector2(0.36, -0.50), Vector2(0.45, -0.485), Vector2(0.492, -0.43),
		Vector2(0.50, -0.34), Vector2(0.50, 0.34), Vector2(0.492, 0.43),
		Vector2(0.45, 0.485), Vector2(0.36, 0.50),
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in profile.size() - 1:
		var lo: Vector2 = profile[k]
		var hi: Vector2 = profile[k + 1]
		for i in sides:
			var a0 := TAU * float(i) / float(sides)
			var a1 := TAU * float(i + 1) / float(sides)
			var l0 := Vector3(cos(a0) * lo.x, lo.y, sin(a0) * lo.x)
			var l1 := Vector3(cos(a1) * lo.x, lo.y, sin(a1) * lo.x)
			var h0 := Vector3(cos(a0) * hi.x, hi.y, sin(a0) * hi.x)
			var h1 := Vector3(cos(a1) * hi.x, hi.y, sin(a1) * hi.x)
			st.add_vertex(h1)
			st.add_vertex(h0)
			st.add_vertex(l0)
			st.add_vertex(h1)
			st.add_vertex(l0)
			st.add_vertex(l1)
	var bottom_center := Vector3(0.0, profile[0].y, 0.0)
	var top_center := Vector3(0.0, profile[profile.size() - 1].y, 0.0)
	for i in sides:
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float(i + 1) / float(sides)
		var b0 := Vector3(cos(a0) * profile[0].x, profile[0].y, sin(a0) * profile[0].x)
		var b1 := Vector3(cos(a1) * profile[0].x, profile[0].y, sin(a1) * profile[0].x)
		var t0 := Vector3(cos(a0) * profile[profile.size() - 1].x,
			profile[profile.size() - 1].y, sin(a0) * profile[profile.size() - 1].x)
		var t1 := Vector3(cos(a1) * profile[profile.size() - 1].x,
			profile[profile.size() - 1].y, sin(a1) * profile[profile.size() - 1].x)
		st.add_vertex(bottom_center)
		st.add_vertex(b1)
		st.add_vertex(b0)
		st.add_vertex(top_center)
		st.add_vertex(t0)
		st.add_vertex(t1)
	st.index()
	st.generate_normals()
	return st.commit()


## Спицы дисков: по три перекладины на колесо (звезда на шесть лучей). Они крутятся вместе с колесом,
## поэтому вращение читается глазом, хотя шина — гладкий цилиндр.
func _build_spokes() -> void:
	_spokes_mm = MultiMesh.new()
	_spokes_mm.transform_format = MultiMesh.TRANSFORM_3D
	_spokes_mm.use_colors = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_spokes_mm.mesh = box
	# 0–11 спицы, 12–31 гайки (по 5 на колесо), 32–35 колпаки ступиц.
	_spokes_mm.instance_count = 36
	for index in 12:
		_spokes_mm.set_instance_color(index, HUB)
	for index in range(12, 32):
		_spokes_mm.set_instance_color(index, METAL)
	for index in range(32, 36):
		_spokes_mm.set_instance_color(index, CREAM)

	var instance := MultiMeshInstance3D.new()
	instance.name = "WheelSpokes"
	instance.multimesh = _spokes_mm
	instance.material_override = _vertex_color_material()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


## Руль в кабине: тор-баранка на рулевой колонке (отдельный меш, 1 draw call).
func _build_steering_wheel() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.135
	torus.outer_radius = 0.17
	torus.rings = GraphicsSettings.seg(24)
	torus.ring_segments = GraphicsSettings.seg(10)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.20, 0.16, 0.14)
	material.roughness = 0.7
	var wheel := MeshInstance3D.new()
	wheel.name = "SteeringWheel"
	wheel.mesh = torus
	wheel.material_override = material
	wheel.position = Vector3(-0.38, 1.24, -0.62)
	wheel.rotation_degrees = Vector3(65.0, 0.0, 0.0)
	wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wheel)


## Камера «сзади-сверху» на время поездки: дочерняя к машине, поэтому едет с ней.
func _build_drive_camera() -> void:
	_drive_camera = Camera3D.new()
	_drive_camera.name = "DriveCamera"
	_drive_camera.position = CAMERA_POSITION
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
		var pos: Vector3 = WHEEL_LOCAL[index] + Vector3.UP * _wheel_travel[index]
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
		# Спицы — на внешней стороне диска, чуть поверх шины: три перекладины
		# (звезда на шесть лучей), чтобы вращение колеса читалось отчётливее.
		var face := pos + turn * Vector3(side * 0.17, 0.0, 0.0)
		for spoke_index in 3:
			var spoke_angle := _spin + float(spoke_index) * PI / 3.0
			var spoke_basis := turn * Basis(Vector3.RIGHT, spoke_angle) \
					* Basis.from_scale(Vector3(0.038, 0.60, 0.050))
			_spokes_mm.set_instance_transform(index * 3 + spoke_index,
				Transform3D(spoke_basis, face))
		for lug in 5:
			var lug_angle := _spin + float(lug) * TAU / 5.0
			var lug_basis := turn * Basis(Vector3.RIGHT, lug_angle) \
					* Basis.from_scale(Vector3(0.028, 0.038, 0.038))
			var lug_pos := pos + turn * Vector3(side * 0.186,
				cos(lug_angle) * 0.088, sin(lug_angle) * 0.088)
			_spokes_mm.set_instance_transform(12 + index * 5 + lug,
				Transform3D(lug_basis, lug_pos))
		var cap_basis := turn * Basis(Vector3.RIGHT, PI * 0.25) \
				* Basis.from_scale(Vector3(0.030, 0.12, 0.12))
		_spokes_mm.set_instance_transform(32 + index, Transform3D(cap_basis,
			pos + turn * Vector3(side * 0.190, 0.0, 0.0)))


## Ось цилиндра — Y; Rz(90°) кладёт её вдоль X (ось колеса), затем поворот
## руля вокруг Y и прокрутка вокруг оси X.
func _wheel_basis(steer: float, spin: float, scale: Vector3) -> Basis:
	var orient := Basis(Vector3.BACK, PI * 0.5)
	return Basis(Vector3.UP, steer) * Basis(Vector3.RIGHT, spin) * orient \
			* Basis.from_scale(scale)


func _cyl_transform(pos: Vector3, size: Vector3, euler_deg: Vector3) -> Transform3D:
	var basis := Basis.from_euler(euler_deg * (PI / 180.0)) * Basis.from_scale(size)
	return Transform3D(basis, pos)


## Груз в кузове: бутылки — стеклянный цилиндр цвета сорта с этикеткой поверх,
## прочее (дары, тара, ящик) — коробки. Три MultiMesh-слоя, все пустые на старте.
func _build_cargo_layer() -> void:
	var bottle_cylinder := CylinderMesh.new()
	bottle_cylinder.top_radius = 0.5
	bottle_cylinder.bottom_radius = 0.5
	bottle_cylinder.height = 1.0
	bottle_cylinder.radial_segments = 12
	bottle_cylinder.rings = 1

	_cargo_multimesh = MultiMesh.new()
	_cargo_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_cargo_multimesh.use_colors = true
	_cargo_multimesh.mesh = bottle_cylinder
	_cargo_multimesh.instance_count = 0
	add_child(_cargo_layer_instance("CargoVisual", _cargo_multimesh, _vertex_color_material()))

	# Этикетка — бумажный цилиндр чуть толще стекла, на весь цвет бутылки один материал.
	_cargo_label_mm = MultiMesh.new()
	_cargo_label_mm.transform_format = MultiMesh.TRANSFORM_3D
	_cargo_label_mm.mesh = bottle_cylinder
	_cargo_label_mm.instance_count = 0
	add_child(_cargo_layer_instance("CargoLabel", _cargo_label_mm,
		PhysProp.label_material(String(WorldState.active_label_id), CREAM)))

	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_cargo_goods_mm = MultiMesh.new()
	_cargo_goods_mm.transform_format = MultiMesh.TRANSFORM_3D
	_cargo_goods_mm.use_colors = true
	_cargo_goods_mm.mesh = box
	_cargo_goods_mm.instance_count = 0
	add_child(_cargo_layer_instance("CargoGoods", _cargo_goods_mm, _vertex_color_material()))


func _cargo_layer_instance(node_name: String, multimesh: MultiMesh,
		material: Material) -> MultiMeshInstance3D:
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.custom_aabb = AABB(Vector3(-1.0, 0.9, 0.2), Vector3(2.0, 0.7, 2.0))
	return instance


## Две коробки под силуэт: корпус и кабина. Вторая пара (с поднятым низом)
## не висит в дереве — ею машина щупает препятствия при езде.
func _build_collider() -> void:
	_add_box("Collision", HULL_SIZE, HULL_CENTER)
	_add_box("CabCollision", CAB_SIZE, CAB_CENTER)
	var hull_top := HULL_CENTER.y + HULL_SIZE.y * 0.5
	var drive_hull := BoxShape3D.new()
	drive_hull.size = Vector3(HULL_SIZE.x, hull_top - DRIVE_CLEARANCE, HULL_SIZE.z)
	var drive_cab := BoxShape3D.new()
	drive_cab.size = CAB_SIZE
	_query_shapes = [
		[drive_hull, Vector3(0.0, (hull_top + DRIVE_CLEARANCE) * 0.5, 0.0)],
		[drive_cab, CAB_CENTER],
	]


func _add_box(node_name: String, size: Vector3, center: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.name = node_name
	collision.shape = shape
	collision.position = center
	add_child(collision)


## Пересобрать стопку груза и счётчик. Вызывается только при изменениях.
func _refresh_cargo() -> void:
	if _cargo_multimesh != null:
		# Видимые единицы идут по одной сетке слотов; бутылки и прочее делят сетку,
		# поэтому каждая единица получает свой слот и не налезает на соседа.
		var visible_count := mini(items.size(), MAX_VISUALS)
		var bottle_count := 0
		var goods_count := 0
		for index in visible_count:
			if _is_bottle_item(items[index]):
				bottle_count += 1
			else:
				goods_count += 1
		_cargo_multimesh.instance_count = bottle_count
		_cargo_label_mm.instance_count = bottle_count
		_cargo_goods_mm.instance_count = goods_count
		var bottle_index := 0
		var goods_index := 0
		for index in visible_count:
			var item_id := items[index]
			var slot := index % (CARGO_SLOT_XS.size() * CARGO_SLOT_ZS.size())
			var column := slot % CARGO_SLOT_XS.size()
			var row := floori(float(slot) / float(CARGO_SLOT_XS.size()))
			var x := CARGO_SLOT_XS[column]
			var z := CARGO_SLOT_ZS[row]
			if _is_bottle_item(item_id):
				var center := Vector3(x, CARGO_FLOOR_Y + BOTTLE_SCALE.y * 0.5, z)
				_cargo_multimesh.set_instance_transform(
					bottle_index, Transform3D(Basis.from_scale(BOTTLE_SCALE), center))
				_cargo_multimesh.set_instance_color(bottle_index, _cargo_color(item_id))
				_cargo_label_mm.set_instance_transform(
					bottle_index, Transform3D(Basis.from_scale(LABEL_SCALE), center))
				bottle_index += 1
			else:
				var scale := CARGO_SCALE
				if index >= MAX_VISUALS - 1 and items.size() > MAX_VISUALS:
					scale *= 1.15
				_cargo_goods_mm.set_instance_transform(
					goods_index, Transform3D(Basis.from_scale(scale), Vector3(x, CARGO_Y, z)))
				_cargo_goods_mm.set_instance_color(goods_index, _cargo_color(item_id))
				goods_index += 1
	if _counter != null:
		_counter.text = "КУЗОВ %d/%d" % [items.size(), MAX_ITEMS]


## Бутылка (готовый квас, уксус, пустая тара) — рисуем стеклом, а не коробкой.
func _is_bottle_item(item_id: String) -> bool:
	return item_id.begins_with("bottle_kvass_") or item_id == "vinegar_kvass" \
			or item_id == "empty_bottle"


## Цвет стекла по сорту — тот же, что у бутылки в руках (HeldItemModels).
func _cargo_color(item_id: String) -> Color:
	if HeldItemModelsScript.BOTTLE_COLORS.has(item_id):
		return HeldItemModelsScript.BOTTLE_COLORS[item_id][0]
	match item_id:
		"forest_berries":
			return Color(0.68, 0.15, 0.22)
		"forest_mushrooms":
			return Color(0.56, 0.37, 0.20)
		"wild_herbs":
			return Color(0.42, 0.62, 0.32)
		_:
			return Color(0.74, 0.66, 0.46)


func _make_colored_multimesh(parts: Array, node_name: String,
		mesh: Mesh = null) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	if mesh == null:
		var box := BoxMesh.new()
		box.size = Vector3.ONE
		mesh = box
	multimesh.mesh = mesh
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
