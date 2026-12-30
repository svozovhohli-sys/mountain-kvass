extends SceneTree
## Headless-тесты хутора (Акт III+): Hutor (открытие, чертежи, дневные лимиты,
## упаковка/кеги, погреб), все 12 точек HutorStation (10 станков + погреб +
## завал), Дед Ефим (молоко/имбирь с лимитами и списанием денег) и зона хутора
## (скрыта до act3_done, коллайдеры, завал). valley.tscn не грузим.
## Запуск:
##   godot --headless --path <project> --script res://tests/test_hutor.gd

const HutorStationPath := "res://stations/hutor/hutor_station.gd"
const EfimNpcPath := "res://world/hutor/efim_npc.gd"
const HutorZonePath := "res://world/hutor/hutor_zone.gd"

var _world: Node
var _bus: Node
var _ids: Node
var _hutor: Script

var _failures := 0
var _checks := 0
var _notes: Array[String] = []


func _init() -> void:
	await process_frame

	print("=== Empire of Kvass :: hutor tests ===")
	_world = root.get_node_or_null("WorldState")
	_bus = root.get_node_or_null("EventBus")
	_ids = root.get_node_or_null("Ids")
	if _world == null or _bus == null or _ids == null or root.get_node_or_null("Registry") == null:
		printerr("RESULT: FAIL (автолоады WorldState/EventBus/Ids/Registry не найдены)")
		quit(1)
		return
	_hutor = load("res://core/hutor.gd")
	if _hutor == null:
		printerr("RESULT: FAIL (не загрузился core/hutor.gd)")
		quit(1)
		return
	var catcher := func(text: String) -> void:
		_notes.append(text)
	Signal(_bus, "notification").connect(catcher)

	_test_hutor_core()
	_test_dry_stations()
	_test_honey()
	_test_keg_and_crate()
	_test_press_ice_mash()
	_test_cellar_station()
	_test_rubble_station()
	await _test_efim()
	await _test_zone()

	print("\n--- итог: %d проверок, %d падений ---" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: PASS")
		quit(0)
	else:
		printerr("RESULT: FAIL")
		quit(1)


# ---------------------------------------------------------------------------
# Hutor: открытие, чертежи, дневные лимиты, упаковка, погреб
# ---------------------------------------------------------------------------

func _test_hutor_core() -> void:
	print("\n[Hutor: открытие и чертежи]")
	_world.reset_new_game()
	_check(not _hutor.is_open(), "в начале хутор закрыт")
	_check(not _hutor.ensure_unlocked(), "закрытый хутор чертежи не выдаёт")
	_check_eq((_world.blueprints_known as Array).size(), 0, "чертежей в начале нет")

	_world.quest_flags["act3_done"] = true
	_check(_hutor.is_open(), "act3_done открывает хутор")
	_check(_hutor.ensure_unlocked(), "ensure_unlocked выдаёт чертежи")
	_check_eq((_world.blueprints_known as Array).size(), 10, "выдано 10 чертежей")
	var all_bp := true
	for mid in _hutor.MACHINE_IDS:
		if not (_world.blueprints_known as Array).has("bp_%s" % String(mid)):
			all_bp = false
	_check(all_bp, "все bp_<id> попали в blueprints_known")
	_check(bool(_world.quest_flags.get(_hutor.BLUEPRINTS_FLAG, false)), "флаг чертежей стоит")
	_check(not _hutor.ensure_unlocked(), "повторно чертежи не выдаются")
	_check_eq((_world.blueprints_known as Array).size(), 10, "чертежей по-прежнему 10")

	print("\n[Hutor: дневные лимиты]")
	_world.reset_new_game()
	_check_eq(_hutor.efim_milk_left(), 2, "молока у Ефима 2 в день")
	_check_eq(_hutor.efim_ginger_left(), 1, "имбиря 1 в день")
	_check_eq(_hutor.honey_left(), 1, "мёда 1 в день без медогонки")
	_check(_hutor.use_daily("milk", _hutor.EFIM_MILK_LIMIT), "1-е молоко списано")
	_check(_hutor.use_daily("milk", _hutor.EFIM_MILK_LIMIT), "2-е молоко списано")
	_check(not _hutor.use_daily("milk", _hutor.EFIM_MILK_LIMIT), "3-е молоко сверх лимита — отказ")
	_check_eq(_hutor.efim_milk_left(), 0, "молоко на сегодня кончилось")
	(_world.machines_built as Array).append("honey_extractor")
	_check_eq(_hutor.honey_limit(), 2, "с медогонкой лимит мёда 2")
	_check_eq(_hutor.honey_left(), 2, "мёда с медогонкой 2 в день")
	_check(_hutor.use_daily("honey", _hutor.honey_limit()), "1-й мёд списан")
	_check(_hutor.use_daily("honey", _hutor.honey_limit()), "2-й мёд списан")
	_check(not _hutor.use_daily("honey", _hutor.honey_limit()), "3-й мёд сверх лимита — отказ")
	_world.day += 1
	_check_eq(_hutor.efim_milk_left(), 2, "на новый день молоко снова 2")
	_check_eq(_hutor.honey_left(), 2, "на новый день мёд снова 2")

	print("\n[Hutor: ящики и кеги]")
	_world.reset_new_game()
	_add_item("bottle_kvass_classic", 24)
	var bulk: Array = _hutor.available_bulk_sorts(self, Vector3.ZERO)
	_check(bulk.size() == 1 and String(bulk[0]) == "classic", "на 12+ бутылок хватает только классики")
	var packed: Dictionary = _hutor.pack_crate("classic", self, Vector3.ZERO)
	_check(bool(packed.get("ok", false)), "pack_crate: ящик собран")
	_check_eq(_count("crate_classic"), 1, "ящик классики в запасе")
	_check_eq(_count("bottle_kvass_classic"), 12, "12 бутылок списано")
	var kegged: Dictionary = _hutor.fill_keg("classic", self, Vector3.ZERO, true)
	_check(not bool(kegged.get("ok", false)) and String(kegged.get("error", "")) == "not_enough",
		"кега без пустой кеги не льётся")
	_check(String(kegged.get("missing", "")).contains("Пустая кега"), "missing называет пустую кегу")
	_check_eq(_count("bottle_kvass_classic"), 12, "неудача кеги бутылки не тронула")
	_add_item("empty_keg", 1)
	kegged = _hutor.fill_keg("classic", self, Vector3.ZERO, true)
	_check(bool(kegged.get("ok", false)), "кега с пустой кегой налита")
	_check_eq(_count("keg_classic"), 1, "кега классики в запасе")
	_check_eq(_count("empty_keg"), 0, "пустая кега списана")
	_world.reset_new_game()
	_add_item("bottle_kvass_smoked", 12)
	kegged = _hutor.fill_keg("smoked", self, Vector3.ZERO, false)
	_check(bool(kegged.get("ok", false)), "собранная кеговая льёт без пустой кеги")
	_check_eq(_count("keg_smoked"), 1, "кега копчёного в запасе")
	_check_eq(_count("empty_keg"), 0, "пустая кега не понадобилась")

	print("\n[Hutor: погреб и выдержка]")
	_world.reset_new_game()
	_check_eq(_hutor.cellar_put({"boards": 3}), 0, "невыдерживаемое в погреб не кладётся")
	_check_eq(_hutor.cellar_put({"bottle_kvass_classic": 3}), 3, "3 бутылки заложены")
	_check_eq(_hutor.cellar_qty("bottle_kvass_classic"), 3, "в погребе 3 бутылки")
	_check(not _hutor.cellar_ripe("bottle_kvass_classic"), "сразу не созрело")
	_check_eq(_hutor.cellar_days_left("bottle_kvass_classic"), 2, "осталось 2 дня")
	var early: Dictionary = _hutor.cellar_take("bottle_kvass_classic", self, Vector3.ZERO)
	_check(bool(early.get("ok", false)) and not bool(early.get("aged", false)),
		"недозревшее забрано без aged")
	_check_eq(_hutor.aged_count("bottle_kvass_classic"), 0, "aged не начислен")
	_check_eq(_count("bottle_kvass_classic"), 3, "недозревшие 3 бутылки вернулись в запас")
	_check_eq(_hutor.cellar_put({"bottle_kvass_classic": 3}), 3, "заложено заново 3 бутылки")
	_world.day += 1
	_check_eq(_hutor.cellar_days_left("bottle_kvass_classic"), 1, "через день остался 1 день")
	_check(not _hutor.cellar_ripe("bottle_kvass_classic"), "через день ещё не созрело")
	_world.day += 1
	_check(_hutor.cellar_ripe("bottle_kvass_classic"), "через 2 дня созрело")
	var taken: Dictionary = _hutor.cellar_take("bottle_kvass_classic", self, Vector3.ZERO)
	_check(bool(taken.get("ok", false)) and bool(taken.get("aged", false)),
		"выдержанное забрано с aged=true")
	_check_eq(int(taken.get("qty", 0)), 3, "вернулось 3 бутылки")
	_check_eq(_count("bottle_kvass_classic"), 6, "созревшие 3 бутылки добавились к запасу")
	_check_eq(_hutor.aged_count("bottle_kvass_classic"), 3, "aged_count = 3")
	_check(_hutor.consume_aged("bottle_kvass_classic"), "consume_aged #1")
	_check(_hutor.consume_aged("bottle_kvass_classic"), "consume_aged #2")
	_check(_hutor.consume_aged("bottle_kvass_classic"), "consume_aged #3")
	_check(not _hutor.consume_aged("bottle_kvass_classic"), "consume_aged #4 — пусто")
	_check_eq(_hutor.cellar_put({"crate_classic": 1}), 1, "ящик тоже выдерживается")
	_check_eq(_hutor.cellar_put({"keg_classic": 2}), 2, "кеги тоже выдерживаются")


# ---------------------------------------------------------------------------
# Мгновенные станки: сушилка, коптильня, сыроварня, крупорушка
# ---------------------------------------------------------------------------

func _test_dry_stations() -> void:
	print("\n[Сушилка]")
	_world.reset_new_game()
	var dryer := _station("dryer", "hutor_dryer_01")
	_check(String(dryer.call("get_prompt", null)).contains("Сушилка"), "сушилка: подсказка")
	_notes.clear()
	dryer.call("interact", null)
	_check_eq(_count("dried_malt"), 0, "сушилка без зерна ничего не даёт")
	_check(_toasts().contains("нужно 2"), "сушилка тостит про нехватку зерна")
	_add_item("rye_grain", 2)
	_notes.clear()
	dryer.call("interact", null)
	_check_eq(_count("dried_malt"), 2, "сушилка: 2 зерна → 2 солода")
	_check_eq(_count("rye_grain"), 0, "сушилка списала зерно")
	_check(_toasts().contains("солод"), "сушилка тостит о солоде")
	_add_item("rye_grain", 2)
	(_world.machines_built as Array).append("dryer")
	_check(String(dryer.call("get_prompt", null)).contains("3"), "сушилка с собранным станком обещает 3")
	_notes.clear()
	dryer.call("interact", null)
	_check_eq(_count("dried_malt"), 5, "собранная сушилка даёт +1 (всего 5)")
	_check(_toasts().contains("+3"), "тост сушилки показывает +3")
	dryer.queue_free()

	print("\n[Коптильня]")
	_world.reset_new_game()
	var smoke := _station("smokehouse", "hutor_smokehouse_01")
	_add_item("dried_malt", 1)
	smoke.call("interact", null)
	_check_eq(_count("smoked_malt"), 0, "коптильня: 1 солода мало")
	_check_eq(_count("dried_malt"), 1, "нехватка не списывает солод")
	_add_item("dried_malt", 1)
	smoke.call("interact", null)
	_check_eq(_count("smoked_malt"), 2, "коптильня: 2 солода → 2 копчёных")
	_check_eq(_count("dried_malt"), 0, "коптильня списала солод")
	_add_item("dried_malt", 2)
	(_world.machines_built as Array).append("smokehouse")
	smoke.call("interact", null)
	_check_eq(_count("smoked_malt"), 5, "собранная коптильня даёт +1 (всего 5)")
	smoke.queue_free()

	print("\n[Сыроварня]")
	_world.reset_new_game()
	var dairy := _station("cheese_dairy", "hutor_cheese_01")
	_add_item("milk", 1)
	dairy.call("interact", null)
	_check_eq(_count("cheese"), 0, "сыроварня: 1 молока мало")
	_check_eq(_count("milk"), 1, "нехватка молока не списывает")
	_add_item("milk", 1)
	dairy.call("interact", null)
	_check_eq(_count("cheese"), 1, "сыроварня: 2 молока → 1 сыр")
	_check_eq(_count("milk"), 0, "сыроварня списала молоко")
	_add_item("milk", 2)
	(_world.machines_built as Array).append("cheese_dairy")
	dairy.call("interact", null)
	_check_eq(_count("cheese"), 3, "собранная сыроварня даёт 2 сыра (+2)")
	dairy.queue_free()

	print("\n[Крупорушка]")
	_world.reset_new_game()
	var crusher := _station("crusher", "hutor_crusher_01")
	_add_item("rye_grain", 2)
	crusher.call("interact", null)
	_check_eq(_count("crushed_grain"), 2, "крупорушка: 2 зерна → 2 дроблёных")
	_add_item("rye_grain", 2)
	(_world.machines_built as Array).append("crusher")
	crusher.call("interact", null)
	_check_eq(_count("crushed_grain"), 5, "собранная крупорушка даёт +1 (всего 5)")
	_notes.clear()
	crusher.call("interact", null)
	_check(_toasts().contains("нужно 2"), "крупорушка без зерна тостит про нехватку")
	crusher.queue_free()


# ---------------------------------------------------------------------------
# Пасека (мини-игра «Дымок и соты» + дневной лимит)
# ---------------------------------------------------------------------------

func _test_honey() -> void:
	print("\n[Пасека: медогонка]")
	_world.reset_new_game()
	var honey := _station("honey_extractor", "hutor_honey_01")
	_check(String(honey.call("get_prompt", null)).contains("осталось 1 сегодня"),
		"пасека: подсказка про 1 мёд в день")
	_notes.clear()
	honey.call("interact", null)
	_check_eq(_count("honey"), 1, "пасека: собран 1 мёд")
	_check_eq(_hutor.honey_left(), 0, "дневной лимит мёда израсходован")
	_check(_toasts().contains("Мёд собран"), "тост «Мёд собран»")
	_check(not _world.is_station_locked("hutor_honey_01"), "лок станции отпущен после мини-игры")
	_notes.clear()
	honey.call("interact", null)
	_check_eq(_count("honey"), 1, "второй мёд за день не выдаётся")
	_check(_toasts().contains("приходи завтра"), "тост: пчёлы отдали мёд, приходи завтра")

	(_world.machines_built as Array).append("honey_extractor")
	_check_eq(_hutor.honey_left(), 1, "с медогонкой остался ещё 1 мёд на сегодня")
	_check(String(honey.call("get_prompt", null)).contains("осталось 1 сегодня"),
		"подсказка показывает остаток с медогонкой")
	honey.call("interact", null)
	_check_eq(_count("honey"), 2, "с медогонкой собран второй мёд")
	_check_eq(_hutor.honey_left(), 0, "лимит 2 мёда исчерпан")

	_world.day += 1
	_check_eq(_hutor.honey_left(), 2, "на новый день с медогонкой снова 2 мёда")
	_check(String(honey.call("get_prompt", null)).contains("осталось 2 сегодня"),
		"подсказка на новый день: осталось 2")
	honey.queue_free()


# ---------------------------------------------------------------------------
# Кеговая и упаковка «Дюжина»
# ---------------------------------------------------------------------------

func _test_keg_and_crate() -> void:
	print("\n[Кеговая установка]")
	_world.reset_new_game()
	var keg := _station("keg_station", "hutor_keg_01")
	_check(String(keg.call("get_alt_prompt", null)).contains("Сорт кеги: классический"),
		"кеговая: [R] показывает сорт")
	keg.call("alt_interact", null)
	_check(String(keg.call("get_alt_prompt", null)).contains("окрошечный"),
		"кеговая: [R] переключил сорт на окрошечный")
	for i in 7:
		keg.call("alt_interact", null)
	_check(String(keg.call("get_alt_prompt", null)).contains("классический"),
		"кеговая: сорт вернулся по кругу к классике")
	_notes.clear()
	keg.call("interact", null)
	_check(_toasts().contains("Не хватает") or _toasts().contains("бутылок"), "без бутылок — тост о нехватке")
	_add_item("bottle_kvass_classic", 12)
	_notes.clear()
	keg.call("interact", null)
	_check_eq(_count("keg_classic"), 0, "без пустой кеги кега не налита")
	_check(_toasts().contains("Пустая кега"), "тост называет нехватку пустой кеги")
	_check_eq(_count("bottle_kvass_classic"), 12, "бутылки при неудаче целы")
	_add_item("empty_keg", 1)
	_notes.clear()
	keg.call("interact", null)
	_check_eq(_count("keg_classic"), 1, "кега классики налита")
	_check_eq(_count("bottle_kvass_classic"), 0, "12 бутылок списаны")
	_check_eq(_count("empty_keg"), 0, "пустая кега списана")
	_check(_toasts().contains("Кега"), "тост «Кега … готова»")
	# Собранная кеговая: без пустой кеги
	(_world.machines_built as Array).append("keg_station")
	keg.call("alt_interact", null)
	_check(String(keg.call("get_alt_prompt", null)).contains("окрошечный"), "выбран окрошечный сорт")
	_add_item("bottle_kvass_okroshka", 12)
	keg.call("interact", null)
	_check_eq(_count("keg_okroshka"), 1, "собранная кеговая льёт без пустой кеги")
	_check_eq(_count("empty_keg"), 0, "пустая кега не израсходована")
	keg.queue_free()

	print("\n[Упаковка «Дюжина»]")
	_world.reset_new_game()
	var packer := _station("crate_packer", "hutor_pack_01")
	_check(String(packer.call("get_alt_prompt", null)).contains("Сорт ящика: классический"),
		"упаковка: [R] показывает сорт")
	_add_item("bottle_kvass_classic", 11)
	_notes.clear()
	packer.call("interact", null)
	_check_eq(_count("crate_classic"), 0, "11 бутылок — ящик не собран")
	_check(_toasts().contains("Не хватает"), "тост «Не хватает: …»")
	_check_eq(_count("bottle_kvass_classic"), 11, "нехватка бутылки не списывает")
	_add_item("bottle_kvass_classic", 1)
	_notes.clear()
	packer.call("interact", null)
	_check_eq(_count("crate_classic"), 1, "мини-игра «Дюжина» (headless) собрала ящик")
	_check_eq(_count("bottle_kvass_classic"), 0, "12 бутылок списаны")
	_check(_toasts().contains("качество упаковки"), "тост с качеством упаковки")
	_check(not _world.is_station_locked("hutor_pack_01"), "лок упаковки отпущен")
	# Собранный упаковщик: сразу без мини-игры
	(_world.machines_built as Array).append("crate_packer")
	packer.call("alt_interact", null)
	packer.call("alt_interact", null)
	_check(String(packer.call("get_alt_prompt", null)).contains("ягодный настой"),
		"упаковка: выбран ягодный сорт")
	_add_item("bottle_kvass_berry", 12)
	_notes.clear()
	packer.call("interact", null)
	_check_eq(_count("crate_berry"), 1, "собранный упаковщик упаковал ящик сразу")
	_check(_toasts().contains("Ящик") and _toasts().contains("собран"), "тост «Ящик … собран»")
	packer.queue_free()


# ---------------------------------------------------------------------------
# Пресс, ледник, заторный чан
# ---------------------------------------------------------------------------

func _test_press_ice_mash() -> void:
	print("\n[Пресс-давильня]")
	_world.reset_new_game()
	var press := _station("press", "hutor_press_01")
	_notes.clear()
	press.call("interact", null)
	_check(_toasts().contains("Нужны 2 ягоды"), "пресс без сырья тостит про ягоды/травы")
	_check(String(press.call("get_prompt", null)).contains("нужны 2 ягоды"), "пресс: подсказка про сырьё")
	_add_item("forest_berries", 2)
	_check(String(press.call("get_prompt", null)).contains("ягодный сок"), "пресс: подсказка про ягодный сок")
	press.call("interact", null)
	_check_eq(_count("berry_juice"), 1, "пресс: 2 ягоды → 1 ягодный сок")
	_check_eq(_count("forest_berries"), 0, "ягоды списаны")
	_add_item("forest_berries", 1)
	press.call("interact", null)
	_check_eq(_count("berry_juice"), 1, "1 ягоды мало")
	_check_eq(_count("forest_berries"), 1, "нехватка ягод не списывает")
	_add_item("wild_herbs", 2)
	_check(String(press.call("get_prompt", null)).contains("травяной сок"), "пресс: подсказка про травяной сок")
	press.call("interact", null)
	_check_eq(_count("herb_juice"), 1, "пресс: 2 пучка трав → 1 травяной сок")
	_check_eq(_count("wild_herbs"), 0, "травы списаны")
	(_world.machines_built as Array).append("press")
	_add_item("forest_berries", 2)
	press.call("interact", null)
	_check_eq(_count("berry_juice"), 3, "собранный пресс даёт 2 сока (+1)")
	press.queue_free()

	print("\n[Ледник]")
	_world.reset_new_game()
	var ice := _station("icehouse", "hutor_icehouse_01")
	_world.batch_quality["wort_temp"] = 80.0
	_check(String(ice.call("get_prompt", null)).contains("Остудить сусло льдом"),
		"ледник: при горячем сусле подсказка про охлаждение")
	_notes.clear()
	ice.call("interact", null)
	_check_eq(float(_world.batch_quality.get("wort_temp", 0.0)), 18.0, "ледник остудил сусло до 18 °C")
	_check(_toasts().contains("18 °C"), "тост: сусло остыло до 18 °C")
	_check(String(ice.call("get_prompt", null)).contains("холод для молока"),
		"ледник: без горячего сусла подсказка про холод")
	_notes.clear()
	ice.call("interact", null)
	_check_eq(float(_world.batch_quality.get("wort_temp", 0.0)), 18.0, "повторно сусло не меняется")
	_check(_toasts().contains("хранятся в холоде"), "тост ледника про молоко, сыр и мёд")
	_world.batch_quality.erase("wort_temp")
	ice.call("interact", null)
	_check(not _world.batch_quality.has("wort_temp"), "без горячего сусла ледник ничего не пишет")
	ice.queue_free()

	print("\n[Заторный чан]")
	_world.reset_new_game()
	var tun := _station("mash_tun", "hutor_mash_tun_01")
	_add_item("crushed_grain", 1)
	_notes.clear()
	tun.call("interact", null)
	_check_eq(_count("wort_bucket"), 0, "без воды сусло не затирается")
	_check_eq(_count("crushed_grain"), 1, "дроблёное зерно не списалось")
	_check(_toasts().contains("ведро воды"), "тост про ведро воды")
	_add_item("water_bucket", 1)
	_notes.clear()
	tun.call("interact", null)
	_check_eq(_count("wort_bucket"), 1, "заторный чан: зерно + вода → ведро сусла")
	_check_eq(_count("crushed_grain"), 0, "дроблёное зерно списано")
	_check_eq(_count("water_bucket"), 0, "вода списана")
	_check(_toasts().contains("сусло"), "тост о готовом сусле")
	(_world.machines_built as Array).append("mash_tun")
	_add_item("crushed_grain", 1)
	_add_item("water_bucket", 1)
	tun.call("interact", null)
	_check_eq(_count("wort_bucket"), 3, "собранный заторный чан даёт 2 сусла (+1)")
	tun.queue_free()


# ---------------------------------------------------------------------------
# Погреб (HutorStation kind="cellar")
# ---------------------------------------------------------------------------

func _test_cellar_station() -> void:
	print("\n[Погреб на хуторе]")
	_world.reset_new_game()
	var cellar := _station("cellar", "hutor_cellar_01")
	_check(String(cellar.call("get_prompt", null)).contains("заложить"), "пустой погреб: подсказка заложить")
	_add_item("bottle_kvass_classic", 8)
	_notes.clear()
	cellar.call("interact", null)
	_check_eq(_hutor.cellar_qty("bottle_kvass_classic"), 6, "в погреб заложено максимум 6 бутылок")
	_check_eq(_count("bottle_kvass_classic"), 2, "списано 6 из 8 бутылок")
	_check(_toasts().contains("Заложено на выдержку"), "тост о закладке на выдержку")
	_check(String(cellar.call("get_prompt", null)).contains("осталось дней 2"),
		"подсказка: выдержка, осталось дней 2")
	_notes.clear()
	cellar.call("interact", null)
	_check(_toasts().contains("Выдержка: осталось дней 2"), "тост: выдержка, осталось дней 2")
	_check_eq(_count("bottle_kvass_classic"), 2, "недозревшее не выдаётся")
	_world.day += 2
	_check(String(cellar.call("get_prompt", null)).contains("Забрать"),
		"подсказка: выдержанное готово к выдаче")
	_notes.clear()
	cellar.call("interact", null)
	_check_eq(_count("bottle_kvass_classic"), 8, "созревшие 6 бутылок вернулись")
	_check_eq(_hutor.aged_count("bottle_kvass_classic"), 6, "aged_count = 6")
	_check(_toasts().contains("Выдержанный") and _toasts().contains("+27%"), "тост про выдержанный квас и +27%")
	_check_eq(_hutor.cellar_qty("bottle_kvass_classic"), 0, "погреб по классике опустел")
	# Другой сорт по [R]
	cellar.call("alt_interact", null)
	_check(String(cellar.call("get_alt_prompt", null)).contains("Сорт погреба: окрошечный"),
		"[R] переключил сорт погреба на окрошечный")
	_notes.clear()
	cellar.call("interact", null)
	_check(_toasts().contains("нет бутылок"), "нет окрошечных бутылок — тост о нехватке")
	cellar.queue_free()


# ---------------------------------------------------------------------------
# Завал
# ---------------------------------------------------------------------------

func _test_rubble_station() -> void:
	print("\n[Завал на хуторе]")
	_world.reset_new_game()
	var rubble := _station("rubble", "hutor_rubble_01")
	_check(String(rubble.call("get_prompt", null)).contains("Разобрать завал"), "завал: подсказка разобрать")
	_notes.clear()
	rubble.call("interact", null)
	_check(bool(_world.quest_flags.get("hutor_rubble_cleared", false)), "флаг hutor_rubble_cleared стоит")
	_check_eq(_count("scrap_metal"), 2, "завал дал 2 лома")
	_check_eq(_count("boards"), 1, "завал дал 1 доску")
	_check(_toasts().contains("Завал разобран"), "тост «Завал разобран»")
	_check(String(rubble.call("get_prompt", null)).is_empty(), "разобранный завал: подсказка пустая")
	var visual: Variant = rubble.get("_rubble_visual")
	_check(visual is Node3D and not (visual as Node3D).visible, "визуал брёвен спрятан")
	_check_eq(rubble.collision_layer, 0, "коллайдер завала выключен")
	_check(not _world.is_station_locked("hutor_rubble_01"), "лок завала отпущен")
	_notes.clear()
	rubble.call("interact", null)
	_check_eq(_count("scrap_metal"), 2, "повторно завал награду не даёт")
	_check(_toasts().is_empty(), "повторный [E] по завалу молчит")
	rubble.queue_free()


# ---------------------------------------------------------------------------
# Дед Ефим
# ---------------------------------------------------------------------------

func _test_efim() -> void:
	print("\n[Дед Ефим]")
	_world.reset_new_game()
	var efim_script: Script = load(EfimNpcPath)
	var efim: Node = efim_script.new()
	efim.name = "TestEfim"
	root.add_child(efim)
	await process_frame
	_check(efim.is_in_group("interactable"), "Ефим — интерактивный NPC")
	_check(String(efim.get("speaker")) == "Дед Ефим", "speaker = «Дед Ефим»")
	_check(efim.get_node_or_null("Body") != null, "у Ефима есть модель-тело")

	# Закрытый хутор — короткий диалог
	_check(String(efim.call("get_prompt", null)).contains("Дед Ефим"), "закрытый хутор: обычная подсказка")
	efim.call("interact", null)
	await process_frame
	var dialog: Node = efim.get("_dialog")
	_check(dialog != null, "закрытый хутор: Ефим открывает диалог")
	_check(_dialog_text(dialog).contains("Акт III"), "диалог объясняет, что хутор откроет Акт III")
	if dialog != null:
		dialog.call("cancel")
	await process_frame
	_check(efim.get("_dialog") == null, "диалог закрылся")

	# Открытый хутор, но денег нет
	_world.quest_flags[_hutor.OPEN_FLAG] = true
	var prompt := String(efim.call("get_prompt", null))
	_check(prompt.contains("молоко (10 ₽, осталось 2)"), "подсказка: молоко 10 ₽, осталось 2")
	_check(prompt.contains("имбирь (25 ₽, осталось 1)"), "подсказка: имбирь 25 ₽, осталось 1")
	_notes.clear()
	efim.call("interact", null)
	await process_frame
	dialog = efim.get("_dialog")
	_check(dialog != null and _dialog_text(dialog).contains("Денег"), "без денег — диалог про нехватку денег")
	_check_eq(_count("milk"), 0, "без денег молоко не выдано")
	_check_eq(int(_world.money), 0, "деньги не изменились")
	_check_eq((_world.blueprints_known as Array).size(), 10, "разговор с Ефимом выдал 10 чертежей")
	if dialog != null:
		dialog.call("cancel")
	await process_frame

	# Покупка: 2 молока, затем имбирь
	_world.apply_intent({"action": "add_money", "amount": 100})
	_notes.clear()
	efim.call("interact", null)
	_check_eq(int(_world.money), 90, "молоко списало 10 ₽")
	_check_eq(_count("milk"), 1, "молоко выдано")
	_check_eq(_hutor.efim_milk_left(), 1, "осталось 1 молоко")
	_check(_toasts().contains("молоко"), "тост о покупке молока")
	_check(efim.get("_dialog") == null, "покупка идёт без диалога")
	efim.call("interact", null)
	_check_eq(int(_world.money), 80, "второе молоко списало 10 ₽")
	_check_eq(_count("milk"), 2, "выдано второе молоко")
	_check_eq(_hutor.efim_milk_left(), 0, "молоко на сегодня кончилось")
	_notes.clear()
	efim.call("interact", null)
	_check_eq(int(_world.money), 55, "имбирь списал 25 ₽")
	_check_eq(_count("ginger"), 1, "имбирь выдан")
	_check_eq(_hutor.efim_ginger_left(), 0, "имбирь на сегодня кончился")
	_check(_toasts().contains("имбирь"), "тост о покупке имбиря")
	efim.call("interact", null)
	await process_frame
	dialog = efim.get("_dialog")
	_check(dialog != null, "после лимитов — диалог")
	_check(_dialog_text(dialog).contains("завтра"), "диалог: всё выбрано, приходи завтра")
	_check(_dialog_text(dialog).contains("Чертежи"), "диалог: чертежи у тебя")
	_check_eq(int(_world.money), 55, "лишних списаний нет")
	_check_eq(_count("ginger"), 1, "имбирь сверх лимита не выдан")
	if dialog != null:
		dialog.call("cancel")
	await process_frame

	# Новый день и нехватка денег
	_world.day += 1
	_check_eq(_hutor.efim_milk_left(), 2, "на новый день молоко снова 2")
	_check_eq(_hutor.efim_ginger_left(), 1, "на новый день имбирь снова 1")
	_world.apply_intent({"action": "add_money", "amount": -50})
	_check_eq(int(_world.money), 5, "в кошельке 5 ₽")
	efim.call("interact", null)
	await process_frame
	dialog = efim.get("_dialog")
	_check(dialog != null and _dialog_text(dialog).contains("Денег"), "5 ₽ — диалог про нехватку денег")
	_check_eq(_count("milk"), 2, "мало денег — молоко не выдано")
	if dialog != null:
		dialog.call("cancel")
	await process_frame
	efim.queue_free()
	await process_frame


# ---------------------------------------------------------------------------
# Зона хутора (без valley.tscn: родитель-заглушка без builder → высота 0)
# ---------------------------------------------------------------------------

func _test_zone() -> void:
	print("\n[Зона хутора]")
	_world.reset_new_game()
	var zone_script: Script = load(HutorZonePath)
	var holder := Node3D.new()
	holder.name = "FakeValleyForHutor"
	root.add_child(holder)
	var zone := zone_script.new() as Node3D
	zone.name = "Hutor"
	holder.add_child(zone)
	await process_frame
	_check(not zone.visible, "закрытый хутор скрыт")
	var dryer := zone.get_node_or_null("Station_dryer") as Node3D
	_check(dryer != null, "в зоне есть станция сушилки")
	var all_hidden := true
	for child in zone.get_children():
		if child is CollisionObject3D and (child as CollisionObject3D).collision_layer != 0:
			all_hidden = false
	_check(all_hidden, "у скрытого хутора коллайдеры в слое 0")
	_check((_world.blueprints_known as Array).is_empty(), "пока хутор закрыт, чертежей нет")

	_world.quest_flags["act3_done"] = true
	_bus.emit_signal("state_changed", "act3_done")
	await process_frame
	_check(zone.visible, "с act3_done хутор открыт и виден")
	_check(dryer != null and dryer.collision_layer != 0, "коллайдер сушилки включён")
	_check_eq((_world.blueprints_known as Array).size(), 10, "открытие хутора выдало 10 чертежей")

	var kinds := ["dryer", "smokehouse", "honey_extractor", "cheese_dairy", "keg_station",
		"crate_packer", "press", "icehouse", "crusher", "mash_tun", "cellar", "rubble"]
	var stations: Array[Node3D] = []
	var all_present := true
	var all_inside := true
	var all_grounded := true
	for k in kinds:
		var st := zone.get_node_or_null("Station_%s" % k) as Node3D
		if st == null:
			all_present = false
			continue
		stations.append(st)
		var p := st.global_position
		if p.x < 36.0 or p.x > 58.0 or p.z < 20.0 or p.z > 40.0:
			all_inside = false
		if p.y < -2.0 or p.y > 4.0:
			all_grounded = false
	_check(all_present, "в зоне все 12 станций (10 станков + погреб + завал)")
	_check(all_inside, "все станции внутри пятна x 36…58, z 20…40")
	_check(all_grounded, "высоты станций в пределах склона 0…2 м")
	var min_dist := 999.0
	for i in stations.size():
		for j in range(i + 1, stations.size()):
			var d := Vector2(stations[i].global_position.x - stations[j].global_position.x,
				stations[i].global_position.z - stations[j].global_position.z).length()
			min_dist = minf(min_dist, d)
	_check(min_dist >= 3.0, "станции разнесены минимум на 3 м (%.2f)" % min_dist)
	var ids_ok := true
	for st in stations:
		if not _ids.is_valid_id(String(st.get("station_id"))):
			ids_ok = false
	_check(ids_ok, "station_id всех станций валидны по Ids")
	var efim := zone.get_node_or_null("Efim")
	_check(efim != null, "в зоне стоит Дед Ефим")
	_check(zone.get_node_or_null("EfimHouse") != null, "в зоне есть дом Ефима")
	_check(zone.get_node_or_null("Hives") != null, "в зоне есть пасека (улья)")
	_check(zone.get_node_or_null("Fence") != null and zone.get_node_or_null("Path") != null,
		"в зоне есть забор и дорожка")
	_check(zone.get_node_or_null("HutorSign") is Label3D
		and (zone.get_node_or_null("HutorSign") as Label3D).text == "ХУТОР", "табличка «ХУТОР»")

	# Разобранный завал: брёвна скрыты, коллайдер выключен
	_world.quest_flags["hutor_rubble_cleared"] = true
	_bus.emit_signal("state_changed", "hutor_rubble_cleared")
	await process_frame
	var rubble := zone.get_node_or_null("Station_rubble") as Node3D
	_check(rubble != null and rubble.collision_layer == 0, "разобранный завал без коллайдера")
	var rubble_visual: Variant = rubble.get("_rubble_visual") if rubble != null else null
	_check(rubble_visual is Node3D and not (rubble_visual as Node3D).visible,
		"визуал брёвен завала скрыт")
	_check(dryer != null and dryer.collision_layer != 0, "остальные станции хутора активны")

	# Закрытие хутора снова всё прячет
	_world.quest_flags["act3_done"] = false
	_bus.emit_signal("state_changed", "act3_done")
	await process_frame
	_check(not zone.visible, "при снятии act3_done хутор снова скрыт")
	_check(dryer == null or dryer.collision_layer == 0, "коллайдеры снова в слое 0")
	holder.queue_free()
	await process_frame


# ---------------------------------------------------------------------------
# Хелперы
# ---------------------------------------------------------------------------

func _station(kind: String, station_id: String) -> Node:
	var script: Script = load(HutorStationPath)
	var st: Node = script.new()
	st.name = "TestStation_%s" % kind
	st.set("kind", kind)
	st.set("station_id", station_id)
	root.add_child(st)
	return st


func _add_item(item_id: String, qty: int) -> void:
	_world.apply_intent({"action": "add_item", "item_id": item_id, "qty": qty})


func _count(item_id: String) -> int:
	return int(_world.get_item_count(item_id))


func _toasts() -> String:
	return "\n".join(_notes)


func _dialog_text(dialog: Node) -> String:
	if dialog == null:
		return ""
	var ctx: Dictionary = dialog.get("context")
	var lines: Array = ctx.get("lines", [])
	return "\n".join(lines)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  [PASS] %s" % message)
	else:
		_failures += 1
		printerr("  [FAIL] %s" % message)


func _check_eq(actual: Variant, expected: Variant, message: String) -> void:
	_check(actual == expected, "%s (ожидалось: %s, получено: %s)" % [
		message, str(expected), str(actual)])
