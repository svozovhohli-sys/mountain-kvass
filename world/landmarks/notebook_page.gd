extends InteractableBase
## Страница тетради деда на камне за сараем: [E] — подобрать.
##
## Первая страница старой тетради — намёк на рецепт горного кваса. Лежит на
## небольшом камне в траве за задней стеной сарая: игрок видит тёплый золотистый
## огонёк из-за угла и сам решает подойти. Модель собрана из простых коробок
## (камень, пожелтевший лист и три строки «чернил»), поэтому узел не зависит от
## ассетов и не тянет лишних текстур.
##
## Подсказка и действие — как у остальных интерактивов долины. Подбор ставит
## WorldState.quest_flags["notebook_found"], а сам узел после этого прячется:
## второй раз страницу не найти.
##
## Узел необязателен в сцене: Valley создаёт его сам (`_ensure_notebook_page()`),
## если интерактивной страницы в долине ещё нет.

## Отдельная группа: по ней Valley понимает, что страница уже подключена.
const NOTEBOOK_GROUP := "notebook_page"
## Флаг сюжета: страница найдена. Пока false — лист лежит на камне.
const FLAG_NOTEBOOK_FOUND := "notebook_found"

## Текст страницы — уходит уведомлением HUD.
const NOTEBOOK_TEXT := "Страница 1: секрет горного кваса — выдержать рожь, " \
	+ "остудить сусло в прохладе, не торопить брожение... Отнеси Деду Степану!"

const STONE_COLOR := Color(0.54, 0.55, 0.52)
const PAGE_COLOR := Color(0.94, 0.87, 0.66)
const INK_COLOR := Color(0.36, 0.28, 0.18)
const GLOW_COLOR := Color(1.0, 0.84, 0.48)

## Камень: 0.9 × 0.36 × 0.72, верх на y = 0.36 — на нём лежит лист.
const STONE_SIZE := Vector3(0.9, 0.36, 0.72)
## Лист чуть выше камня, чтобы не мерцал с его гранью (z-fighting).
const PAGE_LIFT := 0.37
const PAGE_SIZE := Vector3(0.42, 0.02, 0.3)
## Мягкий золотистый свет: радиус 3 м по заданию, тень не нужна — у камня нет
## ничего, что стоило бы затенять, а теневой проход только тратит кадр.
const GLOW_ENERGY := 1.0
const GLOW_RANGE := 3.0
## Покачивание и «дыхание» огонька: маленькие амплитуды, чтобы лист не летал.
const PAGE_SWAY := 0.05
const GLOW_SWAY := 0.16

var _page_pivot: Node3D
var _glow: OmniLight3D
var _page_material: StandardMaterial3D
var _time := 0.0


func _ready() -> void:
	super._ready()
	add_to_group(NOTEBOOK_GROUP)
	_build_stone()
	_build_page()
	_build_light()
	_build_collision()
	# Сюжет ставит флаг не только подбором: страницу может «найти» и Степан по
	# сценарию, а загрузка сейва приходит с готовым флагом. Поэтому видимость
	# пересчитываем на любое изменение мира и на загрузку.
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.game_loaded.connect(_refresh_visibility)
	_refresh_visibility()


func is_found() -> bool:
	return bool(WorldState.quest_flags.get(FLAG_NOTEBOOK_FOUND, false))


func get_prompt(_player: Node) -> String:
	if is_found():
		return ""
	return "[E] Взять страницу тетради"


func interact(_player: Node) -> void:
	if is_found():
		return
	WorldState.quest_flags[FLAG_NOTEBOOK_FOUND] = true
	EventBus.notification.emit(NOTEBOOK_TEXT)
	# Подходящий общий сигнал: HUD и сюжет перечитывают состояние по topic'у.
	EventBus.state_changed.emit(FLAG_NOTEBOOK_FOUND)
	_refresh_visibility()


# ---------------------------------------------------------------------------
# Модель и свет
# ---------------------------------------------------------------------------

func _build_stone() -> void:
	var mesh := BoxMesh.new()
	mesh.size = STONE_SIZE
	var material := StandardMaterial3D.new()
	material.albedo_color = STONE_COLOR
	material.roughness = 0.95
	var instance := MeshInstance3D.new()
	instance.name = "Stone"
	instance.mesh = mesh
	instance.material_override = material
	instance.position = Vector3(0.0, STONE_SIZE.y * 0.5, 0.0)
	# Лёгкий поворот: камень не читается «поставленной коробкой».
	instance.rotation_degrees.y = 11.0
	add_child(instance)


func _build_page() -> void:
	_page_pivot = Node3D.new()
	_page_pivot.name = "Page"
	_page_pivot.position = Vector3(0.0, PAGE_LIFT, 0.0)
	add_child(_page_pivot)

	_page_material = StandardMaterial3D.new()
	_page_material.albedo_color = PAGE_COLOR
	_page_material.roughness = 0.82
	# Слабое свечение самой бумаги: лист заметен и в сумерках, но не светится
	# как лампа — основной свет даёт OmniLight ниже.
	_page_material.emission_enabled = true
	_page_material.emission = GLOW_COLOR
	_page_material.emission_energy_multiplier = 0.25

	var sheet_mesh := BoxMesh.new()
	sheet_mesh.size = PAGE_SIZE
	var sheet := MeshInstance3D.new()
	sheet.name = "Sheet"
	sheet.mesh = sheet_mesh
	sheet.material_override = _page_material
	_page_pivot.add_child(sheet)

	# Три короткие «строки» чернил: издалека лист читается исписанной страницей.
	for index in 3:
		var line_mesh := BoxMesh.new()
		line_mesh.size = Vector3(0.26, 0.004, 0.012)
		var line := MeshInstance3D.new()
		line.name = "Ink%02d" % index
		line.mesh = line_mesh
		line.material_override = _ink_material()
		line.position = Vector3(0.0, PAGE_SIZE.y * 0.5 + 0.002, -0.085 + 0.055 * index)
		_page_pivot.add_child(line)


func _ink_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = INK_COLOR
	material.roughness = 0.9
	return material


func _build_light() -> void:
	_glow = OmniLight3D.new()
	_glow.name = "Glow"
	_glow.position = Vector3(0.0, 0.72, 0.0)
	_glow.light_color = GLOW_COLOR
	_glow.light_energy = GLOW_ENERGY
	_glow.omni_range = GLOW_RANGE
	_glow.omni_attenuation = 1.2
	_glow.shadow_enabled = false
	add_child(_glow)


func _build_collision() -> void:
	# Коробка по камню и листу: игрок смотрит сверху вниз и уверенно ловит [E].
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.95, 0.7, 0.8)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, 0.35, 0.0)
	add_child(collision)


# ---------------------------------------------------------------------------
# Видимость и анимация
# ---------------------------------------------------------------------------

func _on_state_changed(_topic: String) -> void:
	_refresh_visibility()


func _refresh_visibility() -> void:
	var found := is_found()
	visible = not found
	set_process(not found)
	for child in get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = found


func _process(delta: float) -> void:
	_time += delta
	if _page_pivot != null:
		# Ветерок шевелит лист: наклон в двух осях и микроподъём.
		_page_pivot.rotation.z = sin(_time * 1.3) * PAGE_SWAY
		_page_pivot.rotation.x = sin(_time * 0.9 + 1.2) * PAGE_SWAY * 0.6
		_page_pivot.position.y = PAGE_LIFT + sin(_time * 1.7) * 0.008
	if _glow != null:
		_glow.light_energy = GLOW_ENERGY + sin(_time * 2.1) * GLOW_SWAY
	if _page_material != null:
		_page_material.emission_energy_multiplier = 0.25 + sin(_time * 2.1) * 0.05
