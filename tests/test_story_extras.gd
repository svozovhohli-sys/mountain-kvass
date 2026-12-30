extends SceneTree
## Автономные проверки «хвостов» 30.12.2026 (без загрузки valley.tscn):
##   * новые бутылки в PhysProp/HeldItemModels и золотая печать ярмарки;
##   * новая модель ржи на грядке (колосья, стадии, поникание к спелости);
##   * сцена кредитора: флаг, журнал, страница 3/3 предметом;
##   * ролевые NPC города: водитель (+10% экспорту), повариха (скупка сыра), судьи.
## Запуск: godot --headless --path <project> --script res://tests/test_story_extras.gd

var _world: Node
var _checks := 0
var _failures := 0


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if ok:
		print("  [OK] %s" % what)
	else:
		_failures += 1
		print("  [FAIL] %s" % what)


func _check_eq(a: Variant, b: Variant, what: String) -> void:
	_check(a == b, "%s (получено %s, ожидалось %s)" % [what, str(a), str(b)])


func _init() -> void:
	await process_frame
	_world = root.get_node_or_null("WorldState")
	if _world == null:
		printerr("RESULT: FAIL (нет автолоада WorldState)")
		quit(1)
		return
	print("=== Empire of Kvass :: story extras (rye / creditor / role NPC / bottles) ===")
	_test_bottles()
	await _test_golden_seal()
	await _test_rye_visual()
	await _test_creditor()
	await _test_role_npcs()
	print("\n--- итог: %d проверок, %d падений ---" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: PASS")
		quit(0)
	else:
		print("RESULT: FAIL")
		quit(1)


func _test_bottles() -> void:
	print("\n[Новые бутылки]")
	for id in ["bottle_kvass_smoked", "bottle_kvass_honey", "bottle_kvass_ginger"]:
		_check(PhysProp.BOTTLE_IDS.has(id), "PhysProp.BOTTLE_IDS: %s" % id)
	# HeldItemModels грузим через load() после старта дерева: в --script-режиме
	# автолоады (WorldState) появляются только к первому кадру.
	var hm: Script = load("res://entities/player/held_item_models.gd")
	var colors: Dictionary = hm.get_script_constant_map().get("BOTTLE_COLORS", {})
	for id in ["bottle_kvass_smoked", "bottle_kvass_honey", "bottle_kvass_ginger"]:
		_check(colors.has(id), "HeldItemModels.BOTTLE_COLORS: %s" % id)
		var model: Node3D = hm.call("build", id)
		_check(model != null and model.get_node_or_null("Bottle") != null, "модель в руках собирается: %s" % id)
		if model != null:
			model.free()


func _test_golden_seal() -> void:
	print("\n[Золотая печать ярмарки]")
	_world.reset_new_game()
	_world.quest_flags.erase("fair_golden_mark")
	var plain := PhysProp.new()
	plain.item_id = "bottle_kvass_classic"
	root.add_child(plain)
	await process_frame
	var plain_parts := _visual_parts(plain)
	plain.queue_free()
	await process_frame
	_world.quest_flags["fair_golden_mark"] = true
	var gold := PhysProp.new()
	gold.item_id = "bottle_kvass_classic"
	root.add_child(gold)
	await process_frame
	_check(_visual_parts(gold) == plain_parts + 2,
		"с золотым знаком у бутылки появляется печать (%d = %d + 2)" % [_visual_parts(gold), plain_parts])
	var empty := PhysProp.new()
	empty.item_id = "empty_bottle"
	root.add_child(empty)
	await process_frame
	_check_eq(_visual_parts(empty), 3, "пустая тара печать не получает (только стекло)")
	gold.queue_free()
	empty.queue_free()
	await process_frame
	_world.reset_new_game()


func _visual_parts(prop: Node) -> int:
	var visual := prop.get_node_or_null("Visual")
	return visual.get_child_count() if visual != null else 0


func _test_rye_visual() -> void:
	print("\n[Рожь на грядке]")
	_world.reset_new_game()
	var plot_script: GDScript = load("res://stations/milling/plot_interactable.gd")
	var plot: Node3D = plot_script.new()
	plot.set("plot_id", "plot_01")
	root.add_child(plot)
	await process_frame
	var rye := plot.get_node_or_null("RyeVisual") as Node3D
	_check(rye != null, "у ржи есть корневой узел RyeVisual")
	if rye == null:
		plot.queue_free()
		return
	var stalks := rye.get_node_or_null("Stalks") as MeshInstance3D
	var ears := rye.get_node_or_null("Ears") as MeshInstance3D
	_check(stalks != null and stalks.mesh != null and stalks.mesh.get_surface_count() >= 1,
		"стебли с листьями собраны в меш")
	_check(ears != null and ears.mesh != null, "колосья — отдельный меш")
	# Всходы (0.25): колосьев ещё нет, стебли зелёные.
	_world.apply_intent({"action": "set_plot", "plot_id": "plot_01",
		"data": {"crop": "rye", "growth": 0.25, "watered": false}})
	plot.call("_refresh_visual")
	_check(stalks.visible and not ears.visible, "на всходах видны только зелёные стебли")
	var early := (stalks.material_override as StandardMaterial3D).albedo_color
	# Середина роста (0.6): колосья появились, зелёные.
	_world.apply_intent({"action": "set_plot", "plot_id": "plot_01",
		"data": {"crop": "rye", "growth": 0.6, "watered": false}})
	plot.call("_refresh_visual")
	_check(stalks.visible and ears.visible, "в середине роста появляются колосья")
	var up_mesh: Mesh = ears.mesh
	# Спелость (1.0): колосья золотые и поникшие.
	_world.apply_intent({"action": "set_plot", "plot_id": "plot_01",
		"data": {"crop": "rye", "growth": 1.0, "watered": false}})
	plot.call("_refresh_visual")
	_check(stalks.visible and ears.visible, "спелая рожь: стебли и колосья видны")
	var ripe_ear := (ears.material_override as StandardMaterial3D).albedo_color
	_check(ripe_ear.r > early.r + 0.25 and ripe_ear.g > early.g + 0.05,
		"к спелости колосья золотые, а не бледно-зелёные (%.2f,%.2f,%.2f)" % [ripe_ear.r, ripe_ear.g, ripe_ear.b])
	_check(ears.mesh != up_mesh, "к 100%% колосья меняются на поникшие")
	plot.queue_free()
	await process_frame
	_world.reset_new_game()


func _test_creditor() -> void:
	print("\n[Кредитор: сцена, журнал, страница 3/3]")
	_world.reset_new_game()
	_world.quest_flags["act4_done"] = true
	_world.quest_flags["roadside_shop_open"] = true
	_world.quest_flags.erase("creditor_visit_done")
	_world.quest_flags.erase("notebook_page_3_given")
	var before_entries: int = _journal_count()
	var creditor_script: GDScript = load("res://world/landmarks/creditor_visitor.gd")
	var creditor: Node = creditor_script.new()
	root.add_child(creditor)
	await process_frame
	_check(creditor.visible, "кредитор появился у ящика")
	creditor.call("interact", null)
	await process_frame
	_check(bool(_world.quest_flags.get("creditor_visit_done", false)), "визит кредитора зачтён")
	_check(bool(_world.quest_flags.get("notebook_page_3_given", false)), "страница 3/3 выдана один раз")
	_check_eq(_world.get_item_count("notebook_page_3"), 1, "предмет notebook_page_3 у игрока")
	_check(_journal_count() >= before_entries + 2, "сцена и получение страницы записаны в журнал")
	_check(not creditor.visible, "после визита кредитор исчезает")
	await _close_dialog("CreditorDialog")
	creditor.queue_free()
	await process_frame
	_world.reset_new_game()


func _close_dialog(node_name: String) -> void:
	var dlg := root.find_child(node_name, true, false)
	if dlg != null and dlg.has_method("cancel"):
		dlg.call("cancel")
	await process_frame


func _journal_count() -> int:
	var j := root.get_node_or_null("Journal")
	if j == null or not j.has_method("entries"):
		return 0
	return (j.call("entries") as Array).size()


func _test_role_npcs() -> void:
	print("\n[Ролевые NPC города]")
	_world.reset_new_game()
	var role_script: GDScript = load("res://world/landmarks/role_npc.gd")
	# Водитель: первый разговор включает +10% к экспорту.
	var driver: Node = role_script.new()
	driver.name = "DriverNpc"
	driver.set("speaker", "Водитель Пётр")
	driver.set("role", "driver")
	root.add_child(driver)
	await process_frame
	_check(not bool(_world.quest_flags.get("driver_met", false)), "до разговора driver_met не стоит")
	driver.call("interact", null)
	await process_frame
	_check(bool(_world.quest_flags.get("driver_met", false)), "разговор с водителем ставит driver_met")
	_check(root.find_child("DriverNpcDialog", true, false) != null, "диалог водителя открыт")
	await _close_dialog("DriverNpcDialog")
	driver.queue_free()
	await process_frame
	# Повариха: скупает сыр по 220 ₽.
	var cook: Node = role_script.new()
	cook.name = "CookNpc"
	cook.set("speaker", "Повариха Аксинья")
	cook.set("role", "cook")
	root.add_child(cook)
	await process_frame
	var money_before := int(_world.money)
	cook.call("interact", null)
	await process_frame
	_check_eq(int(_world.money), money_before, "без сыра повариха денег не платит")
	await _close_dialog("CookNpcDialog")
	_world.apply_intent({"action": "add_item", "item_id": "cheese", "qty": 1})
	_check(String(cook.call("get_prompt", null)).contains("сыр"), "подсказка поварихи предлагает продать сыр")
	cook.call("interact", null)
	await process_frame
	_check_eq(int(_world.money), money_before + 220, "повариха заплатила 220 ₽ за сыр")
	_check_eq(_world.get_item_count("cheese"), 0, "сыр списан")
	await _close_dialog("CookNpcDialog")
	cook.queue_free()
	await process_frame
	# Судьи: реплики зависят от этапа ярмарки.
	var judge: Node = role_script.new()
	judge.name = "Judge1"
	judge.set("speaker", "Судья-старшина")
	judge.set("role", "judge")
	root.add_child(judge)
	await process_frame
	judge.call("interact", null)
	await process_frame
	_check(root.find_child("Judge1Dialog", true, false) != null, "судья отвечает диалогом")
	await _close_dialog("Judge1Dialog")
	judge.queue_free()
	await process_frame
	_world.reset_new_game()
