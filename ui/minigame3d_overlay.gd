extends Control
## Слой индикации 3D-процессов (создаёт HUD): нижняя полоса с названием, таймером
## и шкалами активного `Minigame3DBase`, плюс 3D-бирки над станцией — билборд
## активного процесса (таймер/качество/статус) и «Сломано: …» над сломанным
## станком из группы station_interactable. Ничего не мутирует и не ест ввод.

const PANEL_W_MAX := 840.0
const PANEL_H := 134.0
const PANEL_BOTTOM := 62.0
const COL_PANEL_BG := Color(0.075, 0.062, 0.05, 0.88)
const COL_PANEL_BORDER := Color(0.62, 0.44, 0.24, 0.95)
const COL_TITLE := Color(1.0, 0.93, 0.78)
const COL_STATUS := Color(0.95, 0.88, 0.74, 0.92)
const COL_HINT := Color(0.80, 0.72, 0.60, 0.85)
const COL_BAR_BACK := Color(0.16, 0.135, 0.11, 0.95)
const COL_BAR_FRAME := Color(0.42, 0.31, 0.20, 0.95)
const COL_PIN_BG := Color(0.075, 0.062, 0.05, 0.88)
const COL_BROKEN := Color(0.96, 0.34, 0.24)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Индикация должна быть видна и в паузе (мир под ней замирает).
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if not is_inside_tree() or size.x <= 0.0 or size.y <= 0.0:
		return
	var active := Minigame3DBase.active()
	if active != null:
		_draw_process_panel(active)
	_draw_pins(active)


# ---------------------------------------------------------------------------
# Нижняя полоса активного процесса
# ---------------------------------------------------------------------------

func _draw_process_panel(game: Minigame3DBase) -> void:
	var state := game.hud_state()
	var w := minf(PANEL_W_MAX, size.x - 24.0)
	var x := (size.x - w) * 0.5
	var y := size.y - PANEL_H - PANEL_BOTTOM
	var rect := Rect2(x, y, w, PANEL_H)
	draw_style_box(_panel_box(COL_PANEL_BG, COL_PANEL_BORDER, 14), rect)

	var font := ThemeDB.fallback_font
	var time_left := maxf(float(state.get("time_left", 0.0)), 0.0)
	var time_all := maxf(float(state.get("time_limit", 1.0)), 0.01)
	var time_text := "%d:%02d" % [int(time_left) / 60, int(time_left) % 60]
	var time_col := COL_TITLE if time_left > 10.0 else COL_BROKEN
	draw_string(font, Vector2(x + 18.0, y + 30.0), String(state.get("title", "")),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 21, COL_TITLE)
	draw_string(font, Vector2(x + w - 118.0, y + 31.0), time_text,
		HORIZONTAL_ALIGNMENT_RIGHT, 100, 23, time_col)

	var status := String(state.get("status", ""))
	draw_string(font, Vector2(x + 18.0, y + 54.0), status,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 15, COL_STATUS)
	var near := bool(state.get("near", true))
	var place := "у станка" if near else "вы отошли — процесс идёт сам"
	draw_string(font, Vector2(x + w * 0.45, y + 54.0), place,
		HORIZONTAL_ALIGNMENT_RIGHT, w * 0.55 - 18.0, 13,
		COL_HINT if near else Color(1.0, 0.74, 0.40, 0.95))

	var bars: Array = state.get("bars", [])
	if not bars.is_empty():
		var gap := 12.0
		var cell_w := (w - 36.0 - gap * float(bars.size() - 1)) / float(bars.size())
		for i in bars.size():
			var bar: Dictionary = bars[i]
			var cx := x + 18.0 + float(i) * (cell_w + gap)
			var label := String(bar.get("label", ""))
			var value_text := String(bar.get("text", ""))
			var value := clampf(float(bar.get("value", 0.0)), 0.0, 1.0)
			var color: Color = bar.get("color", COL_TITLE)
			draw_string(font, Vector2(cx, y + 80.0), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_HINT)
			draw_string(font, Vector2(cx, y + 80.0), value_text,
				HORIZONTAL_ALIGNMENT_RIGHT, cell_w, 13, color)
			var bar_rect := Rect2(cx, y + 88.0, cell_w, 14.0)
			draw_rect(bar_rect, COL_BAR_BACK, true)
			if bar.has("lo") or bar.has("hi"):
				var lo := clampf(float(bar.get("lo", 0.0)), 0.0, 1.0)
				var hi := clampf(float(bar.get("hi", 1.0)), 0.0, 1.0)
				var zone := Rect2(cx + cell_w * lo, y + 88.0, cell_w * (hi - lo), 14.0)
				draw_rect(zone, Color(color.r, color.g, color.b, 0.20), true)
				for t: float in [lo, hi]:
					var tx := cx + cell_w * t
					draw_line(Vector2(tx, y + 86.0), Vector2(tx, y + 104.0), COL_TITLE, 1.5)
			if value > 0.0:
				draw_rect(Rect2(cx, y + 88.0, cell_w * value, 14.0), color, true)
			draw_rect(bar_rect, COL_BAR_FRAME, false, 1.5)
	var hint := String(state.get("hint", ""))
	if not hint.is_empty():
		draw_string(font, Vector2(x + 18.0, y + PANEL_H - 10.0), hint,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_HINT)
	# Доля оставшегося времени тонкой полоской по нижней кромке панели.
	var ratio := clampf(time_left / time_all, 0.0, 1.0)
	draw_rect(Rect2(x + 14.0, rect.end.y - 4.0, (w - 28.0) * ratio, 2.5),
		Color(time_col.r, time_col.g, time_col.b, 0.75), true)


func _panel_box(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	return sb


# ---------------------------------------------------------------------------
# 3D-бирки над станками (проекция мира на экран)
# ---------------------------------------------------------------------------

func _draw_pins(active: Minigame3DBase) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var active_station: Node = null
	if active != null:
		active_station = active.station
		var pin := active.pin_state()
		if bool(pin.get("visible", true)):
			_draw_pin(pin.get("anchor", Vector3.ZERO), String(pin.get("text", "")),
				String(pin.get("text2", "")), pin.get("color", COL_TITLE))
	for node in tree.get_nodes_in_group("station_interactable"):
		if node == active_station:
			continue
		if not (node is Node3D) or not (node as Node3D).is_visible_in_tree():
			continue
		if not node.has_method("world_pin_text"):
			continue
		var text := String(node.call("world_pin_text"))
		if text.is_empty():
			continue
		var anchor: Vector3 = node.call("world_pin_anchor")
		_draw_pin(anchor, text, "[E] Починить", COL_BROKEN)


func _draw_pin(anchor_world: Vector3, text: String, text2: String, accent: Color) -> void:
	if text.is_empty():
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.is_position_behind(anchor_world):
		return
	var p := camera.unproject_position(anchor_world)
	if p.x < -60.0 or p.x > size.x + 60.0 or p.y < -30.0 or p.y > size.y + 30.0:
		return
	var font := ThemeDB.fallback_font
	var fs1 := 16
	var fs2 := 13
	var w1 := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs1).x
	var has2 := not text2.is_empty()
	var w2 := font.get_string_size(text2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x if has2 else 0.0
	var bw := maxf(maxf(w1, w2) + 30.0, 150.0)
	var bh := 34.0 + (22.0 if has2 else 0.0)
	var r := Rect2(p.x - bw * 0.5, p.y - bh - 12.0, bw, bh)
	r.position.x = clampf(r.position.x, 8.0, maxf(size.x - bw - 8.0, 8.0))
	r.position.y = clampf(r.position.y, 8.0, maxf(size.y - bh - 8.0, 8.0))
	draw_style_box(_panel_box(COL_PIN_BG, accent, 10), r)
	var stem_x := clampf(p.x, r.position.x + 18.0, r.end.x - 18.0)
	var tip_y := minf(maxf(p.y, r.end.y + 6.0), r.end.y + 26.0)
	draw_line(Vector2(stem_x, r.end.y), Vector2(stem_x, tip_y), accent, 2.0)
	draw_circle(Vector2(stem_x, tip_y), 3.5, accent)
	draw_string(font, Vector2(r.position.x + 15.0, r.position.y + 23.0), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, fs1, COL_TITLE)
	if has2:
		draw_string(font, Vector2(r.position.x + 15.0, r.position.y + 44.0), text2,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(1.0, 0.93, 0.82, 0.92))
