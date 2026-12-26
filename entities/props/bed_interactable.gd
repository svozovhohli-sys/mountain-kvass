class_name BedInteractable
extends InteractableBase
## Кровать в доме героя: [E] — лечь спать, наступает следующий день.
##
## День двигает только WorldState (intent "advance_day"), а HUD плавно гасит
## экран. В headless/без HUD сон срабатывает мгновенно и без анимации.

## Во сколько просыпаемся (0.30 = 07:12, как в стартовом состоянии).
const WAKE_TIME_OF_DAY := 0.30
const FADE_OUT_TIME := 0.6
const FADE_IN_TIME := 0.9
const HOLD_BLACK_TIME := 0.35

var _sleeping := false


func get_prompt(_player: Node) -> String:
	return "[E] Лечь спать (следующий день)" if not _sleeping else "…"


func get_alt_prompt(_player: Node) -> String:
	return ""


func interact(_player: Node) -> void:
	if _sleeping:
		return
	_sleeping = true

	var hud := get_tree().get_first_node_in_group("hud")
	var animated := hud != null and DisplayServer.get_name() != "headless"

	if animated:
		await hud.fade_out(FADE_OUT_TIME)

	_advance_day()

	if animated:
		await get_tree().create_timer(HOLD_BLACK_TIME).timeout
		await hud.fade_in(FADE_IN_TIME)

	_sleeping = false


func _advance_day() -> void:
	var result: Dictionary = WorldState.apply_intent({
		"action": "advance_day",
		"days": 1,
		"time_of_day": WAKE_TIME_OF_DAY,
	})
	if bool(result.get("ok", false)):
		EventBus.notification.emit("Наступило утро дня %d" % WorldState.day)
