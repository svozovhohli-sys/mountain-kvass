class_name BlueprintPickup
extends InteractableBase
## Находимый чертёж: [E] — подобрать. Экземпляр в мире один разовый.
##
## Чертежи не покупаются (DESIGN.md, Фаза 1): тачку игрок находит у верстака
## в сарае. WorldState хранит только machine_id в blueprints_known — сам
## .tres читается через Registry.

@export var machine_id: String = "handcart"
@export var display_name: String = "Чертёж: тачка"
## Флаг сюжета (WorldState.quest_flags), открывающий чертёж. Пусто — чертёж
## лежит в мире со старта (прежнее поведение). Иначе появляется только после
## того, как флаг станет true: см. _sync_visibility().
@export var required_flag: String = ""

var _taken := false
var _visual: Node3D
## Текущее состояние «скрыт гейтом» — чтобы не дёргать visible/collision зря.
var _gated_hidden := false


func _ready() -> void:
	super._ready()
	_build_collision()
	_build_visual()
	if not required_flag.is_empty():
		EventBus.state_changed.connect(_on_state_changed)
		EventBus.game_loaded.connect(_sync_visibility)
	_sync_visibility()


## Сюжетный гейт: чертёж виден и интерактивен только при пройденном флаге.
## Вызывается в _ready(), на изменениях WorldState и при загрузке сейва.
## Безопасно вызывать откуда угодно: повторный вызов без смены состояния
## ничего не делает.
func _sync_visibility() -> void:
	if _taken:
		if visible:
			visible = false
		return
	var hidden := not _flag_passed()
	if hidden == _gated_hidden:
		return
	_gated_hidden = hidden
	visible = not hidden
	if _visual != null:
		_visual.visible = not hidden
	var collision := get_node_or_null("Collision") as CollisionShape3D
	if collision != null:
		collision.set_deferred("disabled", hidden)


func _on_state_changed(_topic: String) -> void:
	_sync_visibility()


## Флаг гейта пройден? Пустой required_flag — чертёж доступен всегда.
func _flag_passed() -> bool:
	if required_flag.is_empty():
		return true
	return bool(WorldState.quest_flags.get(required_flag, false))


## Чертёж ещё не подобран и гейт пройден — можно предлагать [E].
func _is_available() -> bool:
	return not _taken and _flag_passed()


func get_prompt(_player: Node) -> String:
	_sync_visibility()
	if not _is_available():
		return ""
	return "[E] Подобрать чертёж: %s" % _blueprint_title()


## Русское название станка для подсказки. Источник — данные (.tres через
## Registry): в bp_*.tres display_name вида «Чертёж: деревянная тачка», префикс
## срезаем, чтобы не дублировать его в подсказке. Export display_name — только
## запасной вариант (в сцене он короткий: «тачка»).
func _blueprint_title() -> String:
	var blueprint := Registry.get_blueprint_by_machine(machine_id)
	if blueprint != null:
		var title := _strip_blueprint_prefix(String(blueprint.display_name))
		if not title.is_empty():
			return title
	var machine := Registry.get_machine(machine_id)
	if machine != null:
		var machine_title := String(machine.display_name).strip_edges()
		if not machine_title.is_empty():
			return machine_title
	var fallback := _strip_blueprint_prefix(display_name)
	if not fallback.is_empty():
		return fallback
	return machine_id


func _strip_blueprint_prefix(title: String) -> String:
	var clean := title.strip_edges()
	if clean.begins_with("Чертёж:"):
		clean = clean.trim_prefix("Чертёж:").strip_edges()
	return clean


func interact(_player: Node) -> void:
	_sync_visibility()
	if not _is_available():
		return
	_taken = true
	WorldState.apply_intent({"action": "unlock_blueprint", "machine_id": machine_id})
	EventBus.notification.emit("Найден чертёж: %s" % display_name)
	if _visual != null:
		_visual.visible = false
	var collision := get_node_or_null("Collision") as CollisionShape3D
	if collision != null:
		collision.set_deferred("disabled", true)


func _build_collision() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.7, 0.4, 0.5)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 0.15, 0.0)
	add_child(collision)


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Paper"
	add_child(_visual)

	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.88, 0.83, 0.68)
	material.roughness = 1.0

	var sheet := BoxMesh.new()
	sheet.size = Vector3(0.42, 0.02, 0.3)
	var top := MeshInstance3D.new()
	top.mesh = sheet
	top.material_override = material
	top.position = Vector3(0.0, 0.06, 0.0)
	top.rotation.y = deg_to_rad(18.0)
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(top)

	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color(0.35, 0.3, 0.24)
	var marks := BoxMesh.new()
	marks.size = Vector3(0.3, 0.006, 0.03)
	for index in range(3):
		var line := MeshInstance3D.new()
		line.mesh = marks
		line.material_override = ink
		line.position = Vector3(0.0, 0.075, -0.08 + float(index) * 0.08)
		line.rotation.y = deg_to_rad(18.0)
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual.add_child(line)
