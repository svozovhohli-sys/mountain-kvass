class_name StationInteractable
extends InteractableBase
## База ручной станции Тир 0: занимает станок в WorldState, открывает мини-игру
## и честно отпускает станок по закрытию.
##
## Почему лок берётся здесь, а не в мини-игре: станок — это место в мире
## (печь, бочка), а мини-игра — только UI. Если игрок свернул окно или нажал
## Esc, лок всё равно снимается в `_close_minigame()`, а не остаётся висеть.
##
## Станция не хранит прогресс: состояние партии — в WorldState.batch_quality,
## состояние станка — в WorldState.stations[station_id].

const MINIGAME_LAYER_GROUP := "minigame_layer"
## Группа станций: HUD рисует 3D-бирки «Сломано: …», миникарта — маркеры.
const STATION_GROUP := "station_interactable"
const StoryQuestsScript := preload("res://core/story_quests.gd")

## Идентификатор станка (должен проходить Ids.is_valid_id).
@export var station_id: String = ""
## Человеческое имя для подсказки: «[E] Печь и сухари».
@export var station_name: String = ""
## Коллайдер станции. Ноль — не создавать (наследник строит свой).
@export var collider_size: Vector3 = Vector3(1.4, 1.5, 1.4)
@export var collider_offset_y: float = 0.75

var _minigame: MinigameBase = null
var _busy := false


func _ready() -> void:
	super._ready()
	add_to_group(STATION_GROUP)
	if collider_size != Vector3.ZERO:
		_build_box_collider(collider_size, collider_offset_y)


func _build_box_collider(size: Vector3, offset_y: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, offset_y, 0.0)
	add_child(collision)


## Тир апгрейда станка из магазина города (2–3; 0 — не куплен). Живёт в
## WorldState.stations[station_id].tier, как и штатное состояние станка.
func upgrade_tier() -> int:
	if not Ids.is_valid_id(station_id):
		return 0
	return clampi(int(WorldState.get_station(station_id).get("tier", 0)), 0, 3)


## Бонус тира 2–3 к выходу продукции: 1 на тире 2, 2 на тире 3, 0 без апгрейда.
func tier_bonus() -> int:
	return clampi(upgrade_tier() - 1, 0, 2)


## Станок сломан большим штормом (Акт IV): payload.broken = true.
func is_broken() -> bool:
	return StoryQuestsScript.station_broken(station_id)


## Подсказка починки сломанного станка (2 доски + 1 лом).
func repair_prompt() -> String:
	var missing := StoryQuestsScript.missing_text(_item_tree(), _item_origin(),
		StoryQuestsScript.STORM_REPAIR_COST)
	if missing.is_empty():
		return "[E] Починить станок — 2 доски, 1 лом"
	return "[E] Починить станок (нужно: %s)" % missing


## Что нужно для починки (текст для 3D-бирки сломанного станка).
func repair_cost_text() -> String:
	return StoryQuestsScript.items_text(StoryQuestsScript.STORM_REPAIR_COST)


## Текст 3D-бирки над станцией в мире: пусто — бирку не рисуем.
func world_pin_text() -> String:
	if is_broken():
		return "Сломано: %s" % repair_cost_text()
	return ""


## Точка привязки 3D-бирки в мире (над станком).
func world_pin_anchor() -> Vector3:
	return global_position + Vector3.UP * 2.5


## Починить сломанный станок за доски и лом.
func repair_broken() -> bool:
	if not is_broken():
		return false
	var result: Dictionary = StoryQuestsScript.repair_station(_item_tree(), _item_origin(), station_id)
	if not bool(result.get("ok", false)):
		if String(result.get("error", "")) == "not_enough":
			EventBus.notification.emit("Для починки не хватает: %s" % StoryQuestsScript.missing_text(
				_item_tree(), _item_origin(), StoryQuestsScript.STORM_REPAIR_COST))
		return false
	return true


func get_prompt(_player: Node) -> String:
	if _busy:
		if _minigame is Minigame3DBase and _minigame.is_open():
			return (_minigame as Minigame3DBase).prompt_text()
		return "…"
	if is_broken():
		return repair_prompt()
	if station_name.is_empty():
		return super.get_prompt(_player)
	return "[E] %s" % station_name


## Название уже идущего процесса (2D/3D мини-игры), который мешает запустить
## новый; пусто — можно запускать. Диалоги/лавка/верстак сюда не входят: они
## запирают игрока сами и станции в этот момент недоступны.
func _active_process_title() -> String:
	var g3d := Minigame3DBase.active()
	if g3d != null:
		return g3d.station_title
	if not is_inside_tree():
		return ""
	for node in get_tree().get_nodes_in_group(MinigameBase.OVERLAY_GROUP):
		if not (node is MinigameBase) or not (node as MinigameBase).is_open():
			continue
		var scr := node.get_script() as Script
		if scr == null or not scr.resource_path.contains("/minigames/"):
			continue
		var ctx: Dictionary = (node as MinigameBase).context
		return String(ctx.get("title", ctx.get("station_name", "процесс")))
	return ""


func get_alt_prompt(_player: Node) -> String:
	if is_broken():
		return ""
	return super.get_alt_prompt(_player)


func interact(player: Node) -> void:
	if _busy or _minigame != null:
		return
	if is_broken():
		repair_broken()
		return
	if not Ids.is_valid_id(station_id):
		push_warning("%s: некорректный station_id '%s'" % [name, station_id])
		return
	# Один активный процесс: пока идёт чужая мини-игра (2D или 3D), новый не запускаем.
	var active_title := _active_process_title()
	if not active_title.is_empty():
		EventBus.notification.emit("Сначала заверши/дождись: %s" % active_title)
		return
	if not WorldState.try_claim(station_id, 0):
		EventBus.notification.emit("Станок занят")
		return

	var game := _build_minigame(player)
	if game == null:
		WorldState.release(station_id, 0)
		return

	if MinigameBase.is_headless() and game.skip_in_headless():
		# Headless (тесты, сервер без окна): тайминговая мини-игра не открывается и не
		# ждёт ввода — сразу применяется обычная логика с результатом по умолчанию.
		var auto := game.auto_result()
		game.free()
		_apply_minigame_result(auto)
		WorldState.release(station_id, 0)
		return

	_busy = true
	_minigame = game
	game.finished.connect(_on_minigame_finished)
	game.cancelled.connect(_on_minigame_cancelled)
	game.broken.connect(_on_minigame_broken)
	game.tree_exited.connect(_on_minigame_tree_exited)

	var layer := _minigame_layer()
	if game.get_parent() == null:
		if layer != null:
			layer.add_child(game)
		else:
			get_tree().root.add_child(game)
	game.open(_make_context(player))


# ---------------------------------------------------------------------------
# Точки расширения
# ---------------------------------------------------------------------------

## Создать мини-игру. null — станция не готова (нет предметов) и уже объяснила почему.
func _build_minigame(_player: Node) -> MinigameBase:
	return null


## Применить результат мини-игры. Вызывается ДО снятия лока.
func _apply_minigame_result(_result: Dictionary) -> void:
	pass


## Контекст для мини-игры: станция + партия + игрок.
func _make_context(player: Node) -> Dictionary:
	return {
		"station_id": station_id,
		"station_name": station_name,
		"station": self,
		"player": player,
		"batch_quality": WorldState.batch_quality.duplicate(true),
	}


# ---------------------------------------------------------------------------
# Закрытие
# ---------------------------------------------------------------------------

func _on_minigame_finished(result: Dictionary) -> void:
	_apply_minigame_result(result)
	_close_minigame()


func _on_minigame_cancelled() -> void:
	_close_minigame()


func _on_minigame_broken(info: Dictionary) -> void:
	# Процесс сорван поломкой: сырьё сгорает, результата нет, станок сломан.
	_on_process_broken(info)
	_close_minigame()


## Точка расширения: станция сама списывает сгоревшее сырьё и помечает поломку.
func _on_process_broken(_info: Dictionary) -> void:
	pass


func _on_minigame_tree_exited() -> void:
	# Мини-игру убрали из дерева без finished/cancelled (смена сцены) — не теряем лок.
	if _minigame != null:
		_close_minigame()


func _close_minigame() -> void:
	if _minigame != null:
		if is_instance_valid(_minigame) and not _minigame.reusable:
			_minigame.queue_free()
		_minigame = null
	_busy = false
	WorldState.release(station_id, 0)


func _minigame_layer() -> Node:
	return get_tree().get_first_node_in_group(MINIGAME_LAYER_GROUP)


# ---------------------------------------------------------------------------
# Предметы: физический слой ItemAccess (руки → ближайшая тачка → кузов пикапа)
# ---------------------------------------------------------------------------

## Станок не держит собственного инвентаря и не читает WorldState.inventory:
## вход берётся из мира (руки игрока, тачка, кузов), выход возвращается туда же.
## Если станок ещё не в дереве (юнит-тест) или в сцене нет игрока (headless без
## valley), физического слоя нет — тогда мягкий запасной путь на WorldState,
## чтобы станок не падал с null-ошибкой.

## Точка станка в мире: от неё ItemAccess ищет тачку и кузов пикапа.
func _item_origin() -> Vector3:
	# global_position доступен и вне дерева (считается от родителей), но
	# get_tree() тогда null — это отдельно проверяет _uses_item_access().
	return global_position


## Работает ли физический слой: станок в дереве и в сцене есть игрок.
## Без игрока руки/тачку/кузов не найти, поэтому остаётся запасной путь.
func _uses_item_access() -> bool:
	if not is_inside_tree():
		return false
	return ItemAccess.get_player(get_tree()) != null


func _item_tree() -> SceneTree:
	return get_tree() if is_inside_tree() else null


func _carry(player: Node) -> Node:
	if player == null:
		return null
	return player.get("carry")


func carried_item(player: Node = null) -> String:
	var carry := _carry(player)
	if carry == null:
		carry = ItemAccess.get_carry(_item_tree())
	if carry == null:
		return ""
	return String(carry.get("carried_item_id"))


## Сколько item_id доступно станку: руки + ближайшая тачка + кузов пикапа.
func count_input(item_id: String) -> int:
	if _uses_item_access():
		return ItemAccess.count_near(get_tree(), _item_origin(), item_id)
	return WorldState.get_item_count(item_id)


## Есть ли предмет в нужном количестве (по умолчанию — хотя бы 1).
func has_input(item_id: String, qty: int = 1) -> bool:
	return count_input(item_id) >= maxi(qty, 0)


## Забрать qty предметов в порядке руки → тачка → кузов. true — списано всё.
func take_input(item_id: String, qty: int = 1) -> bool:
	if qty <= 0:
		return true
	if _uses_item_access():
		return ItemAccess.consume_near(get_tree(), _item_origin(), item_id, qty) >= qty
	var result: Dictionary = WorldState.apply_intent({
		"action": "consume_item", "item_id": item_id, "qty": qty,
	})
	return bool(result.get("ok", false))


## Выдать предмет в мир: пустые руки рядом со станком → ближайшая тачка →
## PhysProp у станка. Возвращает, сколько реально выдано.
func give_output(item_id: String, qty: int = 1) -> int:
	if qty <= 0 or item_id.is_empty():
		return 0
	if _uses_item_access():
		return ItemAccess.give_near(get_tree(), _item_origin(), item_id, qty, true)
	# Нет сцены/игрока: предмет не теряем, кладём в совместимый WorldState.
	WorldState.apply_intent({"action": "add_item", "item_id": item_id, "qty": qty})
	return qty


## Списать qty предметов из мира (то же, что take_input: руки → тачка → кузов).
func consume_item(item_id: String, qty: int = 1) -> bool:
	return take_input(item_id, qty)
