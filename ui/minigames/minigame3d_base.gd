class_name Minigame3DBase
extends MinigameBase
## Общий 3D-фреймворк мини-игр у реального станка в мире (пилот — выпечка).
##
## Чем отличается от 2D-рамы (WarmMinigame):
##   * игрок НЕ блокируется: камера от первого лица, прицел в центре, руки не
##     рисуем — предметы левитируют/летят по дуге; мышь остаётся захваченной;
##   * окно процесса — сам мир: под станком живёт `_world_root` (локальные
##     координаты станка), а HUD/бирки/маркер рисует `ui/minigame3d_overlay.gd`
##     и `ui/minimap.gd` по статическому реестру `Minigame3DBase.active()`;
##   * у процесса общий таймер (`time_limit`, по умолчанию 45 с): истёк у станка
##     (< NEAR_RADIUS) — `_timeout_result()`, истёк вдали — `explode("timeout")`;
##     пока игрок вдали и качество процесса < 20 % — тоже `explode("quality")`;
##   * Esc ближе NEAR_RADIUS — отмена (станок цел), вдали — событие не трогаем,
##     PauseMenu ставит игру на паузу вместе с процессом (process_mode PAUSABLE);
##   * в headless не открывается: станция берёт `auto_result()` (skip_in_headless).
##
## Как подключать следующую игру (образец — `baking_minigame.gd`):
##   1. `class_name MyMinigame extends Minigame3DBase`, переопределить
##      `auto_result()`, `_build_scene()`, `_tick(delta)`, `prompt_text()`,
##      `_fill_hud(state)`; по желанию `_teardown_scene()`, `_timeout_result()`,
##      `_on_primary_pressed/released`, `_on_secondary_pressed`.
##   2. В `_build_scene()` строить процедурные объекты на `_world_root` и
##      регистрировать цели прицела: `_set_target("id", local_pos, radius)`.
##   3. Станция-владелец в `_on_process_broken(info)` списывает сырьё и помечает
##      поломку (payload.broken), в `_ready()`/`game_loaded` зовёт
##      `Minigame3DBase.apply_broken_visual(self, is_broken())`.

## Порог «игрок у станка»: ближе — процесс под присмотром, дальше — сам по себе.
const NEAR_RADIUS := 4.0
## Лимит времени процесса по умолчанию (с).
const DEFAULT_TIME_LIMIT := 45.0
## Ниже этого качества вдали от станка процесс «взрывается».
const MIN_SAFE_QUALITY := 0.2
## Максимальная дальность прицела-наведения по целям (м).
const AIM_RANGE := 8.0
## Метаданные станка для визуала поломки/взрыва и миров процесса.
const META_BROKEN := "kvass_broken_visual"
const META_WORLD := "kvass_mg_world"
const META_FX := "kvass_fx"

## Единственный активный 3D-процесс (слабая ссылка: станция может удалить игру).
static var _active_ref: WeakRef = null

## Станок-владелец (узел в мире) и его идентификатор/название.
var station: Node3D = null
var station_id: String = ""
## Короткое имя станка (для блокировки «Сначала заверши/дождись: …») и
## заголовок самой игры (HUD/бирка).
var station_title: String = ""
var title: String = ""
## Таймер процесса и модельное время анимаций.
var time_limit: float = DEFAULT_TIME_LIMIT
var time_left: float = DEFAULT_TIME_LIMIT
var elapsed: float = 0.0
## Что под прицелом сейчас ("" — мимо) и расстояние по лучу.
var aimed_id: String = ""
var aimed_distance: float = 0.0

var _world_root: Node3D = null
var _targets: Dictionary = {}
var _done := false


## Активный 3D-процесс (null — ни один не идёт). Спрашивают HUD, миникарта,
## PauseMenu, StationInteractable.
static func active() -> Minigame3DBase:
	if _active_ref == null:
		return null
	var game := _active_ref.get_ref() as Minigame3DBase
	if game == null or not is_instance_valid(game) or not game.is_open():
		return null
	return game


func _init() -> void:
	# Пустой Control-пустышка: контракт MinigameBase (группа ui_overlay, сигналы),
	# но никакого 2D-окна нет — всё действие в 3D-мире.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2.ZERO
	# MinigameLayer — CanvasLayer с process_mode=ALWAYS (ради 2D-окон), а процесс
	# в мире обязан вставать на паузу вместе с деревом.
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	super._ready()


## Игрок управляет собой и смотрит от первого лица: 3D-режим никого не запирает.
func _lock_player(_locked: bool) -> void:
	pass


## В headless не открывается: станция берёт `auto_result()`.
func skip_in_headless() -> bool:
	return true


func _open() -> void:
	station = context.get("station") as Node3D
	station_id = String(context.get("station_id", ""))
	station_title = String(context.get("station_name", context.get("title", "Станок")))
	title = String(context.get("title", station_title))
	time_limit = float(context.get("time_limit", DEFAULT_TIME_LIMIT))
	time_left = time_limit
	elapsed = 0.0
	_done = false
	aimed_id = ""
	_targets.clear()
	_active_ref = weakref(self)
	# Автолоад ищем по пути, а не идентификатором: скрипт грузится и из --script
	# тестов, где глобальные имена автолоадов не видны на этапе компиляции.
	var bus := get_node_or_null("/root/EventBus")
	if bus != null and not bus.is_connected("game_loaded", _on_game_loaded):
		bus.connect("game_loaded", _on_game_loaded)
	_make_world_root()
	_build_scene()


## Загрузка сейва: активный процесс не сохраняется — после загрузки его нет.
func _on_game_loaded() -> void:
	if is_open():
		cancel()


func _close() -> void:
	var bus := get_node_or_null("/root/EventBus") if is_inside_tree() else null
	if bus != null and bus.is_connected("game_loaded", _on_game_loaded):
		bus.disconnect("game_loaded", _on_game_loaded)
	if _active_ref != null and _active_ref.get_ref() == self:
		_active_ref = null
	_teardown_scene()
	if _world_root != null and is_instance_valid(_world_root):
		_world_root.queue_free()
	_world_root = null
	_targets.clear()
	aimed_id = ""


func _make_world_root() -> void:
	_world_root = Node3D.new()
	_world_root.name = "Minigame3DWorld"
	_world_root.set_meta(META_WORLD, true)
	if station != null and is_instance_valid(station) and station.is_inside_tree():
		station.add_child(_world_root)
		_world_root.transform = Transform3D.IDENTITY
	else:
		var host: Node = get_parent()
		if host == null and is_inside_tree():
			host = get_tree().root
		if host != null:
			host.add_child(_world_root)


func _process(delta: float) -> void:
	if not is_open() or _done:
		return
	elapsed += delta
	time_left = maxf(time_left - delta, 0.0)
	_update_aim()
	_tick(delta)
	if _done or not is_open():
		return
	if time_left <= 0.0:
		if is_player_near():
			_on_timeout_near()
		else:
			explode("timeout")


# ---------------------------------------------------------------------------
# Точки расширения новой игры
# ---------------------------------------------------------------------------

## Построить процедурные объекты на `_world_root` (локальные координаты станка)
## и зарегистрировать цели прицела.
func _build_scene() -> void:
	pass


## Прибрать ссылки на объекты мира (сам `_world_root` удалит база).
func _teardown_scene() -> void:
	pass


## Логика процесса за кадр (пока идёт таймер). Вызывать finish_game()/explode().
func _tick(_delta: float) -> void:
	pass


## Результат при истечении таймера, пока игрок у станка (продукт испорчен).
func _timeout_result() -> Dictionary:
	return {"value": "timeout", "quality": 0.0}


## Метка бирки/HUD положения в мире для FX взрыва (локально у станка).
func _explosion_origin_local() -> Vector3:
	return Vector3(0.0, 1.0, 0.3)


## Доп. поля live-отладки (TestDriver.state.json → process3d).
func _debug_extra() -> Dictionary:
	return {}


func _on_primary_pressed() -> void:
	pass


func _on_primary_released() -> void:
	pass


func _on_secondary_pressed() -> void:
	pass


func _on_timeout_near() -> void:
	finish_game(_timeout_result())


# ---------------------------------------------------------------------------
# Ввод 3D-режима: ЛКМ / ПКМ и клавиатурные дубли [Q] / [X]
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or _done:
		return
	if event.is_action_pressed("pause_menu") or event.is_action_pressed("ui_cancel"):
		# У станка Esc отменяет процесс; вдали — не трогаем, PauseMenu откроет паузу.
		if is_player_near():
			cancel()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			_update_aim()
			if button.pressed:
				_on_primary_pressed()
			else:
				_on_primary_released()
			get_viewport().set_input_as_handled()
		elif button.button_index == MOUSE_BUTTON_RIGHT and button.pressed:
			_update_aim()
			_on_secondary_pressed()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.echo:
			return
		var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
		if code == KEY_Q:
			_update_aim()
			if key.pressed:
				_on_primary_pressed()
			else:
				_on_primary_released()
			get_viewport().set_input_as_handled()
		elif code == KEY_X and key.pressed:
			_update_aim()
			_on_secondary_pressed()
			get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# Прицел: аналитический луч из центра камеры по сферическим целям
# ---------------------------------------------------------------------------

## Зарегистрировать/обновить цель прицела. `local_pos` — в координатах станка
## (или мир, если станка нет). `enabled=false` — цель временно недоступна.
func _set_target(id: String, local_pos: Vector3, radius: float, enabled: bool = true) -> void:
	var entry: Dictionary = _targets.get(id, {})
	entry["pos"] = local_pos
	entry["radius"] = maxf(radius, 0.01)
	entry["enabled"] = enabled
	_targets[id] = entry


func _remove_target(id: String) -> void:
	_targets.erase(id)


func _target_world(entry: Dictionary) -> Vector3:
	var local: Vector3 = entry["pos"]
	if station != null and is_instance_valid(station) and station.is_inside_tree():
		return station.to_global(local)
	return local


func _update_aim() -> void:
	aimed_id = ""
	aimed_distance = 0.0
	if not is_inside_tree():
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var origin := camera.global_position
	var dir := -camera.global_transform.basis.z.normalized()
	var best := AIM_RANGE
	for id in _targets:
		var entry: Dictionary = _targets[id]
		if not bool(entry.get("enabled", true)):
			continue
		var to := _target_world(entry) - origin
		var along := to.dot(dir)
		if along < 0.15 or along > AIM_RANGE:
			continue
		var perp := (to - dir * along).length()
		if perp <= float(entry["radius"]) and along < best:
			best = along
			aimed_id = String(id)
			aimed_distance = along


# ---------------------------------------------------------------------------
# Состояние для HUD/бирок/миникарты
# ---------------------------------------------------------------------------

## Ближе порога — игрок «у станка». Без игрока (юнит-тест) считаем, что рядом.
func is_player_near() -> bool:
	if station == null or not is_instance_valid(station) or not station.is_inside_tree():
		return true
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return true
	return player.global_position.distance_to(station.global_position) <= NEAR_RADIUS


## Верхняя строка 3D-бирки и подсказка у прицела.
func prompt_text() -> String:
	return title


## Состояние нижней полосы HUD. `bars` — массив:
## {label, text, value(0..1), color, lo?, hi?} (lo/hi — границы «тёплой» зоны).
func hud_state() -> Dictionary:
	var state := {
		"title": title,
		"time_left": time_left,
		"time_limit": time_limit,
		"status": "",
		"bars": [],
		"near": is_player_near(),
	}
	_fill_hud(state)
	return state


func _fill_hud(_state: Dictionary) -> void:
	pass


## 3D-бирка над станцией: {text, text2, anchor (мир), color, visible}.
func pin_state() -> Dictionary:
	var anchor := Vector3.ZERO
	if station != null and is_instance_valid(station):
		anchor = station.to_global(Vector3(0.0, 2.6, 0.0))
	return {
		"text": title,
		"text2": "%d с" % int(ceil(time_left)),
		"anchor": anchor,
		"color": Color(1.0, 0.82, 0.45),
		"visible": true,
	}


func _debug_state() -> Dictionary:
	var extra := _debug_extra()
	var state := {
		"station_id": station_id,
		"title": title,
		"time_left": snappedf(time_left, 0.01),
		"elapsed": snappedf(elapsed, 0.01),
		"near": is_player_near(),
		"aimed": aimed_id,
	}
	for key in extra:
		state[key] = extra[key]
	return state


# ---------------------------------------------------------------------------
# Завершение
# ---------------------------------------------------------------------------

func finish_game(result: Dictionary) -> void:
	if _done or not is_open():
		return
	_done = true
	finish(result)


## Станок «взрывается»: анимация (тряска/искры/дым/перекос/потемнение), визуал
## поломки остаётся на станке, результата нет — сигнал broken, finished молчит.
func explode(reason: String = "explode") -> void:
	if _done or not is_open():
		return
	_done = true
	if station != null and is_instance_valid(station):
		apply_broken_visual(station, true)
		play_explosion(station, _explosion_origin_local())
	break_off({"reason": reason, "station_id": station_id})


# ---------------------------------------------------------------------------
# Визуал поломки/ремонта и взрыв (общий для всех станций)
# ---------------------------------------------------------------------------

## Поставить/снять визуал поломки станка: перекос всех дочерних моделей вокруг
## основания, тёмная «гарь» поверх мешей (material_overlay) и столб дыма.
## Идемпотентно: повторный вызов с тем же значением ничего не ломает.
static func apply_broken_visual(station_node: Node3D, broken: bool) -> void:
	if station_node == null or not is_instance_valid(station_node):
		return
	if broken:
		if station_node.has_meta(META_BROKEN):
			return
		var tilt := Basis(Vector3(1.0, 0.0, 0.0), deg_to_rad(-4.5)) \
				* Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(6.5))
		var transforms: Array = []
		for child in station_node.get_children():
			if not (child is Node3D) or child.has_meta(META_WORLD) or child.has_meta(META_FX):
				continue
			var body := child as Node3D
			transforms.append([body, body.transform])
			var t := body.transform
			body.transform = Transform3D(tilt * t.basis, tilt * t.origin)
		var soot := _soot_material()
		var overlays: Array = []
		for mesh in _mesh_descendants(station_node):
			overlays.append([mesh, mesh.material_overlay])
			mesh.material_overlay = soot
		var fx := Node3D.new()
		fx.name = "BrokenSmoke"
		fx.set_meta(META_FX, true)
		station_node.add_child(fx)
		fx.position = Vector3(0.15, 1.9, 0.15)
		fx.add_child(AmbientFx.smoke(10))
		station_node.set_meta(META_BROKEN, {"transforms": transforms, "overlays": overlays, "fx": fx})
		return
	if not station_node.has_meta(META_BROKEN):
		return
	var data: Dictionary = station_node.get_meta(META_BROKEN)
	for pair in data.get("transforms", []):
		var body := pair[0] as Node3D
		if body != null and is_instance_valid(body):
			body.transform = pair[1]
	for pair in data.get("overlays", []):
		var mesh := pair[0] as MeshInstance3D
		if mesh != null and is_instance_valid(mesh):
			mesh.material_overlay = pair[1]
	var fx := data.get("fx") as Node
	if fx != null and is_instance_valid(fx):
		fx.queue_free()
	station_node.remove_meta(META_BROKEN)


static func _mesh_descendants(root: Node) -> Array:
	var out: Array = []
	for child in root.get_children():
		if child.has_meta(META_FX) or child.has_meta(META_WORLD):
			continue
		if child is MeshInstance3D:
			out.append(child)
		out.append_array(_mesh_descendants(child))
	return out


static func _soot_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.06, 0.05, 0.045, 0.62)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


## Процедурный взрыв: вспышка, разлёт искр, клубы дыма. Живёт на станке и сам
## удаляется через пару секунд; движение и угасание — твинами (без частиц).
static func play_explosion(station_node: Node3D, local_origin: Vector3 = Vector3(0.0, 1.0, 0.3)) -> void:
	if station_node == null or not is_instance_valid(station_node) or not station_node.is_inside_tree():
		return
	var fx := Node3D.new()
	fx.name = "ExplosionFx"
	fx.set_meta(META_FX, true)
	station_node.add_child(fx)
	fx.global_position = station_node.to_global(local_origin)

	# Вспышка-свет и раскалённый шар.
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.25)
	light.light_energy = 5.0
	light.omni_range = 5.0
	light.shadow_enabled = false
	fx.add_child(light)
	var tw_light := fx.create_tween()
	tw_light.tween_property(light, "light_energy", 0.0, 0.45)

	var flash := MeshInstance3D.new()
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 0.22
	flash_mesh.height = 0.44
	flash_mesh.radial_segments = 8
	flash_mesh.rings = 4
	var flash_mat := StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.albedo_color = Color(1.0, 0.68, 0.25, 0.9)
	flash_mesh.material = flash_mat
	flash.mesh = flash_mesh
	fx.add_child(flash)
	var tw_flash := fx.create_tween().set_parallel(true)
	tw_flash.tween_property(flash, "scale", Vector3(2.4, 2.4, 2.4), 0.35)
	tw_flash.tween_property(flash_mat, "albedo_color:a", 0.0, 0.35)

	# Искры: маленькие светящиеся кубики разлетаются и падают.
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.albedo_color = Color(1.0, 0.72, 0.28)
	spark_mat.emission_enabled = true
	spark_mat.emission = Color(1.0, 0.5, 0.15)
	spark_mat.emission_energy_multiplier = 2.4
	for i in 18:
		var angle := TAU * float(i) / 18.0
		var up := 0.4 + 0.9 * float((i * 5) % 7) / 6.0
		var speed := 1.6 + 1.8 * float((i * 3) % 5) / 4.0
		var dir := Vector3(cos(angle), up, sin(angle)).normalized()
		var spark := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.045, 0.045, 0.045)
		box.material = spark_mat
		spark.mesh = box
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx.add_child(spark)
		spark.position = Vector3.ZERO
		var land := dir * speed * 0.9 + Vector3(0.0, -0.9, 0.0)
		var tw := spark.create_tween().set_parallel(true)
		tw.tween_property(spark, "position", land, 0.95).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(spark, "scale", Vector3(0.05, 0.05, 0.05), 0.95)

	# Клубы дыма: растут, всплывают и тают.
	for i in 7:
		var puff := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.16 + 0.04 * float(i % 3)
		sphere.height = sphere.radius * 2.0
		sphere.radial_segments = 7
		sphere.rings = 4
		var puff_mat := StandardMaterial3D.new()
		puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		puff_mat.albedo_color = Color(0.20, 0.19, 0.185, 0.72)
		sphere.material = puff_mat
		puff.mesh = sphere
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx.add_child(puff)
		var a := TAU * float(i) / 7.0
		puff.position = Vector3(cos(a) * 0.12, 0.05, sin(a) * 0.12)
		var rise := Vector3(cos(a) * (0.5 + 0.2 * float(i % 3)), 1.1 + 0.35 * float(i % 4), sin(a) * 0.5)
		var tw := puff.create_tween().set_parallel(true)
		tw.tween_property(puff, "position", rise, 1.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		tw.tween_property(puff, "scale", Vector3(2.6, 2.6, 2.6), 1.7)
		tw.tween_property(puff_mat, "albedo_color:a", 0.0, 1.7)

	var tw_free := fx.create_tween()
	tw_free.tween_interval(2.2)
	tw_free.tween_callback(fx.queue_free)
