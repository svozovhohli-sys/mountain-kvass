extends SceneTree
## Headless-тесты миникарты: выбор локации по позиции игрока (долина / город /
## лесопилка), разворот по [M], легенда для каждой локации и целостность
## геометрии планов (грядки в заборе, хутор в долине, навес лесопилки в границах).
## Запуск:
##   godot --headless --path <project> --script res://tests/test_minimap.gd

var _failures: int = 0
var _checks: int = 0
var _minimap: Control
var _script: GDScript
var _c: Dictionary = {}


func _init() -> void:
	await process_frame
	print("=== Empire of Kvass :: minimap tests ===")
	_script = load("res://ui/minimap.gd")
	if _script == null:
		printerr("RESULT: FAIL (не загрузился ui/minimap.gd)")
		quit(1)
		return
	_c = _script.get_script_constant_map()
	_minimap = _script.new() as Control
	root.add_child(_minimap)
	await process_frame

	_test_areas()
	_test_expand_and_legend()
	_test_plan_geometry()

	_minimap.queue_free()
	await process_frame
	print("--- Итог: %d проверок, %d провалов ---" % [_checks, _failures])
	print("RESULT: %s" % ("PASS" if _failures == 0 else "FAIL"))
	quit(0 if _failures == 0 else 1)


func _area_id(area_name: String) -> int:
	return int((_c["Area"] as Dictionary)[area_name])


func _test_areas() -> void:
	print("[Локации]")
	var valley := _area_id("VALLEY")
	var city := _area_id("CITY")
	var sawmill := _area_id("SAWMILL")
	_check_eq(_script.area_for_position(Vector3(0.0, 0.0, 8.4)), valley, "двор героя — долина")
	_check_eq(_script.area_for_position(Vector3(46.0, 0.0, 28.0)), valley, "хутор — долина")
	_check_eq(_script.area_for_position(Vector3(-60.0, 0.0, 59.0)), valley, "дорога у тоннеля — долина")
	_check_eq(_script.area_for_position(Vector3(200.0, 0.0, 59.0)), city, "проспект Пскова — город")
	_check_eq(_script.area_for_position(Vector3(104.0, 0.0, 59.0)), city, "порог города x=104")
	_check_eq(_script.area_for_position(Vector3(103.9, 0.0, 59.0)), valley, "до порога города — долина")
	_check_eq(_script.area_for_position(Vector3(-160.0, 0.0, 60.0)), sawmill, "двор лесопилки — лесопилка")
	_check_eq(_script.area_for_position(Vector3(-84.0, 0.0, 59.0)), sawmill, "порог лесопилки x=-84")
	_check_eq(_script.area_for_position(Vector3(-83.9, 0.0, 59.0)), valley, "до порога лесопилки — долина")


func _test_expand_and_legend() -> void:
	print("[Разворот и легенда]")
	_check(not bool(_minimap.call("is_expanded")), "по умолчанию миникарта свёрнута")
	_check_eq(_minimap.custom_minimum_size, _c["MINI_SIZE"], "размер мини-карты")
	_minimap.call("toggle_expanded")
	_check(bool(_minimap.call("is_expanded")), "[M] разворачивает карту")
	_check_eq(_minimap.custom_minimum_size, _c["BIG_SIZE"], "размер развёрнутой карты")
	_minimap.call("toggle_expanded")
	_check(not bool(_minimap.call("is_expanded")), "повторный [M] сворачивает карту")

	_minimap.set("_area", _area_id("VALLEY"))
	var valley_legend := String(_minimap.call("_legend_text"))
	_check(valley_legend.contains("хутор") and valley_legend.contains("ручей"),
		"легенда долины: хутор и ручей")
	_minimap.set("_area", _area_id("CITY"))
	var city_legend := String(_minimap.call("_legend_text"))
	_check(city_legend.contains("Поганкины") and city_legend.contains("проспект"),
		"легенда города: палаты и проспект")
	_minimap.set("_area", _area_id("SAWMILL"))
	var sawmill_legend := String(_minimap.call("_legend_text")).to_lower()
	_check(sawmill_legend.contains("пилорама") and sawmill_legend.contains("завал"),
		"легенда лесопилки: пилорама и завал")
	_minimap.set("_area", _area_id("VALLEY"))


func _test_plan_geometry() -> void:
	print("[Геометрия планов]")
	var valley_bounds: Rect2 = _c["VALLEY_BOUNDS"]
	var fence: Rect2 = _c["VALLEY_GARDEN_FENCE"]
	var plots: Array = _c["VALLEY_PLOTS"]
	var hutor_rect: Rect2 = _c["HUTOR_RECT"]
	_check_eq(plots.size(), 6, "шесть грядок на плане долины")
	for plot: Rect2 in plots:
		_check(fence.grow(0.1).encloses(plot), "грядка %s внутри забора огорода" % str(plot))
	_check(valley_bounds.encloses(_c["VALLEY_HOUSE_RECT"]), "дом героя в границах долины")
	_check(valley_bounds.encloses(_c["VALLEY_SHED_RECT"]), "сарай в границах долины")
	_check(valley_bounds.encloses(_c["STEPAN_WORKSHOP_RECT"]), "навес Степана в границах долины")
	_check(valley_bounds.encloses(_c["STEPAN_HOUSE_RECT"]), "дом Степана в границах долины")
	_check(valley_bounds.has_point(_c["MARKET_POS"]), "лесной рынок в границах долины")
	_check(valley_bounds.encloses(hutor_rect), "хутор в границах долины")
	_check(hutor_rect.encloses(_c["HUTOR_HOUSE_RECT"]), "изба хутора внутри забора")
	for hz: Vector2 in _c["HUTOR_HIVES"]:
		_check(hutor_rect.has_point(hz), "улей %s на хуторе" % str(hz))
	for st: Vector2 in _c["HUTOR_STATIONS"]:
		_check(hutor_rect.has_point(st), "точка хутора %s на хуторе" % str(st))
	var sm_bounds: Rect2 = _c["SAWMILL_BOUNDS"]
	var sm_shed: Rect2 = _c["SAWMILL_SHED_RECT"]
	_check(sm_bounds.encloses(sm_shed), "навес пилорамы в границах лесопилки")
	_check(sm_bounds.encloses(_c["SAWMILL_GREENHOUSE_RECT"]), "парник в границах лесопилки")
	_check(sm_bounds.has_point(_c["SAWMILL_VAN_POS"]), "фургон в границах лесопилки")
	_check(sm_shed.encloses(_c["SAWMILL_STACK_RECT"]), "штабель под навесом пилорамы")
	_check((_c["SAWMILL_ROAD"] as Rect2).intersects(_c["SAWMILL_BLOCK_RECT"]),
		"завал лежит поперёк дороги лесопилки")
	_check_eq((_c["CITY_HOUSES"] as Array).size(), 17, "17 домов на плане города")
	var city_bounds: Rect2 = _c["CITY_BOUNDS"]
	for house: Rect2 in _c["CITY_HOUSES"]:
		_check(city_bounds.encloses(house), "дом города %s в границах плана" % str(house))


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if ok:
		print("  [PASS] %s" % what)
	else:
		_failures += 1
		print("  [FAIL] %s" % what)


func _check_eq(actual: Variant, expected: Variant, what: String) -> void:
	_check(actual == expected, "%s (ожидалось %s, получено %s)" % [what, str(expected), str(actual)])
