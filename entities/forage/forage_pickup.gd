class_name ForagePickup
extends StaticBody3D
## Лесной сбор в новом лесу: [E] — забрать ягоды/грибы/травы, кустик пустеет
## до следующего утра (по `EventBus.day_changed`).
##
## Наследуем StaticBody3D напрямую, а не InteractableBase: сбор — одноразовая
## мелочь, а не станок и не мебель. Но контракт взаимодействия повторяем 1:1 —
## группа "interactable" и слои 1+2, — чтобы RayCast3D игрока и HUD нашли его
## без правок. Меш и подсветку ставит сцена: скрипт только про логику, и сам
## добавляет коллизию, если её забыли.

## Совпадает с InteractableBase.GROUP: по этой группе игрок выбирает цель.
const GROUP := "interactable"
## Сборы — отдельная группа: пикап исключает их из проверки препятствий, иначе
## кустик с ягодами блокирует машину, хотя игрок его просто обходит/мнёт.
const FORAGE_GROUP := "forage"
## Слой 1 (мир) + слой 2: рейкаст игрока (маска 1) находит, игрок не проходит сквозь.
## См. InteractableBase.INTERACT_LAYER.
const INTERACT_LAYER := 1 | 2
const DEFAULT_COLLISION_SIZE := Vector3(0.8, 0.8, 0.8)

@export var item_id: StringName = &"forest_berries"
@export var display_name: String = "Лесные ягоды"
@export var amount: int = 1
@export var respawn_on_new_day: bool = true

## Собрано и ждёт нового дня: подсказку не показываем, луч не цепляет.
var _collected := false


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(FORAGE_GROUP)
	collision_layer = INTERACT_LAYER
	collision_mask = 0
	_ensure_collision()
	# Слушаем всегда: флаг respawn_on_new_day можно переключить в инспекторе
	# уже после _ready(), поэтому проверяем его в обработчике, а не здесь.
	EventBus.day_changed.connect(_on_day_changed)


func get_prompt(_player: Node) -> String:
	if _collected:
		return ""
	return "[E] Собрать: %s" % display_name


func get_alt_prompt(_player: Node) -> String:
	return ""


func interact(_player: Node) -> void:
	if _collected:
		return
	var wanted := maxi(amount, 1)
	# Сбор — физическая добыча: в руки, затем в ближайшую тачку. Если не приняли
	# никуда, кустик не пустеет и игрок получает подсказку освободить руки.
	var given := ItemAccess.give_near(get_tree(), global_position, String(item_id), wanted, false)
	if given <= 0:
		EventBus.notification.emit("Руки заняты: %s остаётся на кусте" % display_name)
		return
	amount = wanted - given
	EventBus.notification.emit("Собрано: %s ×%d" % [display_name, given])
	if amount > 0:
		return
	_set_collected(true)


## [R] на сборе ничего не делает: альтернативного действия нет.
func alt_interact(_player: Node) -> void:
	pass


func _on_day_changed(_day: int, _time_of_day: float) -> void:
	if not _collected or not respawn_on_new_day:
		return
	_set_collected(false)


## Спрятать/показать себя и коллизию. Коллизию правим отложенно: физика не любит
## правки из колбэка рейкаста или из сигнала посреди шага.
func _set_collected(collected: bool) -> void:
	_collected = collected
	visible = not collected
	for child in get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).set_deferred("disabled", collected)


## Если сцена не дала CollisionShape3D, делаем примитивный бокс: пустышка без
## коллизии не ловится лучом и выглядит как баг.
func _ensure_collision() -> void:
	for child in get_children():
		if child is CollisionShape3D:
			return
	var shape := BoxShape3D.new()
	shape.size = DEFAULT_COLLISION_SIZE
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, DEFAULT_COLLISION_SIZE.y * 0.5, 0.0)
	add_child(collision)
