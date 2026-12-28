class_name CraftUi
extends MinigameBase
## Верстак: список известных чертежей и крафт станков.
##
## Чертёж — это machine_id в WorldState.blueprints_known; требования берутся
## из BlueprintData.required_resources, а не хардкодятся в UI. Крафт списывает
## ресурсы и шлёт intent "craft_machine" — сам станок в мире появляется
## отдельно (в Фазе 1 это опция штампа на столе этикеток).
##
## Ресурсы существуют физически: руки игрока, кузов ближайшей тачки и кузов
## ближайшего пикапа (ItemAccess). Скрытого инвентаря-словаря верстак не читает,
## поэтому «Нужно» показывает ровно то, что можно взять руками у станка, а
## списание идёт тем же путём — руки → тачка → кузов.

var _list: VBoxContainer
var _status_label: Label


## Точка, вокруг которой верстак ищет ресурсы: игрок у станка (его руки и есть
## первый источник), иначе — сам игрок долины, иначе начало координат.
func _access_origin() -> Vector3:
	var player := context.get("player") as Node3D
	if player != null and player.is_inside_tree():
		return player.global_position
	var fallback := ItemAccess.get_player(get_tree()) as Node3D
	if fallback != null:
		return fallback.global_position
	return Vector3.ZERO


## Хватает ли материалов рядом со станком: руки + ближайшая тачка + кузов пикапа.
func _can_afford(requirements: Dictionary) -> bool:
	var tree := get_tree()
	var here := _access_origin()
	for item_id in requirements:
		if ItemAccess.count_near(tree, here, String(item_id)) < int(requirements[item_id]):
			return false
	return true


func _ready() -> void:
	_build_ui()
	super._ready()


func _open() -> void:
	_rebuild()


func _rebuild() -> void:
	if _list == null:
		return
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()

	# Короткая подпись, откуда верстак возьмёт ресурсы: руки / тачка / пикап.
	# describe_sources_near терпит null, но player всё равно ищем безопасно.
	var player := context.get("player") as Node3D
	if player == null or not player.is_inside_tree():
		player = ItemAccess.get_player(get_tree()) as Node3D
	_add_label("Источники: " + ItemAccess.describe_sources_near(player))

	var machine_ids: Array = context.get("blueprints", [])
	if machine_ids.is_empty():
		_add_label("Известных чертежей нет. Ищите их в мире.")
		return

	for machine_id in machine_ids:
		var blueprint: BlueprintData = Registry.get_blueprint_by_machine(String(machine_id))
		if blueprint == null:
			continue
		_add_blueprint_row(String(machine_id), blueprint)


func _add_blueprint_row(machine_id: String, blueprint: BlueprintData) -> void:
	var built := (WorldState.machines_built as Array).has(machine_id)
	var affordable := _can_afford(blueprint.required_resources)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 3)
	row.add_child(text)

	var title := Label.new()
	title.text = String(blueprint.display_name)
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.96, 0.93, 0.85))
	text.add_child(title)

	# Понятная строка «какой бафф даёт станок» — из BlueprintData.description,
	# а не из кода UI. Перенос по словам: длинный текст не налезает на соседей.
	var description_text := String(blueprint.description).strip_edges()
	if not description_text.is_empty():
		var description := Label.new()
		description.text = description_text
		description.add_theme_font_size_override("font_size", 11)
		description.add_theme_color_override("font_color", Color(0.7, 0.78, 0.66))
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_child(description)

	var requirements := Label.new()
	requirements.text = _requirements_text(blueprint.required_resources)
	requirements.add_theme_font_size_override("font_size", 12)
	requirements.add_theme_color_override(
		"font_color",
		Color(0.86, 0.88, 0.74) if affordable else Color(0.95, 0.62, 0.55)
	)
	requirements.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(requirements)

	var button := Button.new()
	button.custom_minimum_size = Vector2(110, 30)
	button.text = "Собран" if built else "Собрать"
	button.disabled = built or not affordable
	if not built:
		button.pressed.connect(craft.bind(machine_id))
	row.add_child(button)

	_list.add_child(row)


## Публичный крафт (его же дёргает test_step3, минуя UI).
func craft(machine_id: String) -> bool:
	var blueprint: BlueprintData = Registry.get_blueprint_by_machine(machine_id)
	if blueprint == null:
		_set_status("Чертёж не найден")
		return false
	# Правило проекта: станок собирается только по открытому чертежу.
	if not (WorldState.blueprints_known as Array).has(machine_id):
		_set_status("Чертёж не открыт — сначала найдите его в мире")
		_rebuild()
		return false
	if (WorldState.machines_built as Array).has(machine_id):
		_set_status("Уже собран")
		return false
	if not _can_afford(blueprint.required_resources):
		_set_status("Не хватает материалов рядом с верстаком")
		_rebuild()
		return false
	var tree := get_tree()
	var here := _access_origin()
	# Списываем ровно по требованию чертежа: руки → ближайшая тачка → кузов
	# пикапа. Если физический запас изменился между проверкой и списанием,
	# уже взятое возвращаем, чтобы предметы не пропали.
	var consumed: Array = []
	for item_id in blueprint.required_resources:
		var need := int(blueprint.required_resources[item_id])
		var taken := ItemAccess.consume_near(tree, here, String(item_id), need)
		if taken > 0:
			consumed.append([String(item_id), taken])
		if taken < need:
			_refund(consumed)
			_set_status("Не хватает материалов рядом с верстаком")
			_rebuild()
			return false
	WorldState.apply_intent({"action": "craft_machine", "machine_id": machine_id})
	_set_status("Собрано: %s" % String(blueprint.display_name))
	_rebuild()
	return true


## Вернуть списанное, если крафт не состоялся: в руки/тачку, иначе физически
## рядом со станком — предмет не должен исчезнуть из мира.
func _refund(consumed: Array) -> void:
	if consumed.is_empty():
		return
	var tree := get_tree()
	var here := _access_origin()
	for entry in consumed:
		ItemAccess.give_near(tree, here, String(entry[0]), int(entry[1]), true)


func _requirements_text(requirements: Dictionary) -> String:
	var parts: Array[String] = []
	var tree := get_tree()
	var here := _access_origin()
	for item_id in requirements:
		var item: ItemData = Registry.get_item(String(item_id))
		var name := String(item.display_name) if item != null else String(item_id)
		var have := ItemAccess.count_near(tree, here, String(item_id))
		var need := int(requirements[item_id])
		parts.append("%s %d/%d" % [name, have, need])
	return "Нужно: " + ", ".join(parts)


func _add_label(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color(0.78, 0.8, 0.72))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(label)


func _set_status(text: String) -> void:
	if _status_label != null:
		_status_label.text = text


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.06, 0.07, 0.5)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	var title := Label.new()
	title.text = "Верстак"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.74))
	box.add_child(title)

	var hint := Label.new()
	hint.text = "Только известные чертежи. Ресурсы берутся из рук, ближайшей тачки и кузова пикапа."
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.72, 0.74, 0.68))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)

	# Описания чертежей длинные: список живёт в скролле, чтобы окно не уезжало
	# за пределы экрана на 720p.
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 340)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", Color(0.82, 0.88, 0.74))
	box.add_child(_status_label)

	var close_button := Button.new()
	close_button.text = "Закрыть (Esc)"
	close_button.custom_minimum_size = Vector2(0, 34)
	close_button.pressed.connect(cancel)
	box.add_child(close_button)
