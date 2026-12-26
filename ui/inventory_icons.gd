extends RefCounted
## Процедурные иконки предметов 64×64 для инвентаря.
##
## Готовых иконок в assets/ нет, поэтому форма выбирается по типу предмета
## (теги и id из data/items), цвет — по виду (квас, ягоды, зерно…).
## Текстуры кэшируются по item_id. Логики предметов не касается.

const SIZE := 64

static var _cache: Dictionary = {}


static func get_icon(item_id: String, item: ItemData) -> Texture2D:
	if _cache.has(item_id):
		return _cache[item_id]
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var kind := _kind(item_id, item)
	_draw(img, kind, _tint(item_id, kind))
	var tex := ImageTexture.create_from_image(img)
	_cache[item_id] = tex
	return tex


static func _kind(item_id: String, item: ItemData) -> String:
	var tags: Array[String] = []
	if item != null:
		tags = item.tags
	if item_id.contains("bucket"):
		return "bucket"
	if tags.has("bottle"):
		return "bottle"
	if tags.has("container"):
		return "crate"
	if tags.has("wood") or item_id.contains("firewood"):
		return "log"
	if tags.has("seed"):
		return "seed"
	if tags.has("grain"):
		return "ear"
	if tags.has("flour") or tags.has("farming") or item_id.contains("flour"):
		return "sack"
	if tags.has("metal"):
		return "metal"
	if tags.has("rope"):
		return "rope"
	if tags.has("cloth"):
		return "cloth"
	if tags.has("forage"):
		if item_id.contains("mushroom"):
			return "mushroom"
		if item_id.contains("herbs"):
			return "leaf"
		return "berry"
	if tags.has("liquid"):
		return "jug"
	if tags.has("food"):
		return "loaf"
	return "jar"


static func _tint(item_id: String, kind: String) -> Color:
	if item_id == "empty_bottle":
		return Color(0.6, 0.78, 0.72, 0.7)
	if item_id.contains("berry"):
		return Color(0.62, 0.16, 0.36)
	if item_id.contains("herbal"):
		return Color(0.36, 0.6, 0.32)
	if item_id.contains("okroshka"):
		return Color(0.78, 0.86, 0.5)
	if item_id.contains("vinegar") or item_id.contains("spoiled"):
		return Color(0.55, 0.5, 0.22)
	if item_id.contains("fermented"):
		return Color(0.8, 0.5, 0.18)
	match kind:
		"bottle": return Color(0.6, 0.32, 0.1)
		"bucket": return Color(0.35, 0.55, 0.8)
		"crate": return Color(0.62, 0.45, 0.25)
		"log": return Color(0.5, 0.33, 0.18)
		"seed": return Color(0.55, 0.45, 0.28)
		"ear": return Color(0.9, 0.78, 0.32)
		"sack": return Color(0.9, 0.87, 0.78)
		"metal": return Color(0.6, 0.62, 0.66)
		"rope": return Color(0.75, 0.62, 0.38)
		"cloth": return Color(0.85, 0.82, 0.74)
		"mushroom": return Color(0.72, 0.5, 0.36)
		"berry": return Color(0.7, 0.2, 0.3)
		"leaf": return Color(0.4, 0.66, 0.3)
		"jug": return Color(0.5, 0.7, 0.55)
		"loaf": return Color(0.82, 0.6, 0.32)
		_: return Color(0.7, 0.7, 0.7)


static func _draw(img: Image, kind: String, c: Color) -> void:
	var paper := Color(0.96, 0.94, 0.88)
	match kind:
		"bottle":
			_rect(img, 28, 6, 36, 22, c)
			_disc(img, 32, 40, 14, 18, c)
			_rect(img, 27, 3, 37, 8, Color(0.85, 0.78, 0.6))
			_rect(img, 22, 34, 42, 48, paper)
			_rect(img, 20, 28, 23, 52, c.lightened(0.35))
		"bucket":
			for y in range(16, 54):
				var t := float(y - 16) / 38.0
				var hw := lerpf(18.0, 14.0, t)
				_rect(img, int(32.0 - hw), y, int(32.0 + hw), y + 1, c)
			_rect(img, 13, 10, 51, 13, c.darkened(0.3))
			_rect(img, 13, 10, 15, 18, c.darkened(0.3))
			_rect(img, 49, 10, 51, 18, c.darkened(0.3))
		"crate":
			_rect(img, 10, 12, 54, 54, c)
			_rect(img, 10, 30, 54, 32, c.darkened(0.3))
			_rect(img, 10, 44, 54, 46, c.darkened(0.3))
			_rect(img, 10, 12, 12, 54, c.darkened(0.2))
			_rect(img, 52, 12, 54, 54, c.darkened(0.2))
		"log":
			_rect(img, 6, 22, 52, 42, c)
			_disc(img, 52, 32, 10, 10, c.lightened(0.3))
			_ring(img, 52, 32, 6, 3, c.darkened(0.4))
		"seed":
			# Мешочек с горловиной и горсть мелких тёмных зёрнышек перед ним
			_disc(img, 32, 33, 15, 14, c)
			_rect(img, 26, 14, 38, 22, c.darkened(0.2))
			_rect(img, 22, 22, 42, 25, c.darkened(0.4))
			_disc(img, 26, 28, 2.5, 4.0, c.lightened(0.25))
			var seed_c := Color(0.3, 0.24, 0.12)
			for p in [[16, 54], [23, 58], [30, 53], [37, 58], [44, 54], [51, 58], [27, 49], [40, 49]]:
				_disc(img, p[0], p[1], 1.6, 2.6, seed_c)
		"ear":
			# Колосок ржи: ось и пары зёрен вдоль неё
			_rect(img, 31, 8, 33, 60, Color(0.55, 0.45, 0.2))
			_disc(img, 32, 8, 2.5, 4.0, c)
			for i in range(5):
				var y := 15.0 + float(i) * 8.0
				_disc(img, 26, y, 3.0, 4.5, c)
				_disc(img, 38, y, 3.0, 4.5, c)
				_disc(img, 26, y - 2, 1.2, 1.8, c.lightened(0.35))
				_disc(img, 38, y - 2, 1.2, 1.8, c.lightened(0.35))
		"sack":
			_disc(img, 32, 38, 20, 20, c)
			_rect(img, 26, 12, 38, 22, c.darkened(0.1))
			_rect(img, 22, 22, 42, 25, Color(0.5, 0.4, 0.28))
		"metal":
			_rect(img, 14, 14, 50, 50, c)
			_disc(img, 32, 32, 9, 9, c.darkened(0.35))
			_disc(img, 30, 30, 3, 3, c.lightened(0.4))
		"rope":
			_ring(img, 32, 32, 24, 15, c)
			_ring(img, 32, 32, 14, 7, c.darkened(0.25))
		"cloth":
			_rect(img, 10, 12, 54, 50, c)
			_rect(img, 20, 12, 22, 50, c.darkened(0.2))
			_rect(img, 38, 12, 40, 50, c.darkened(0.2))
		"mushroom":
			_disc(img, 32, 26, 22, 14, c)
			_rect(img, 26, 30, 38, 56, Color(0.95, 0.92, 0.85))
			_disc(img, 22, 22, 3, 3, Color(1, 1, 1, 0.9))
			_disc(img, 40, 20, 2, 2, Color(1, 1, 1, 0.9))
			_disc(img, 32, 30, 2, 2, Color(1, 1, 1, 0.9))
		"berry":
			_disc(img, 20, 36, 10, 10, c)
			_disc(img, 36, 30, 10, 10, c)
			_disc(img, 38, 46, 10, 10, c)
			_disc(img, 17, 33, 2.5, 2.5, Color(1, 1, 1, 0.8))
			_disc(img, 33, 27, 2.5, 2.5, Color(1, 1, 1, 0.8))
			_disc(img, 35, 43, 2.5, 2.5, Color(1, 1, 1, 0.8))
		"leaf":
			_disc(img, 32, 32, 20, 12, c)
			_rect(img, 31, 12, 33, 52, c.darkened(0.3))
		"jug":
			_disc(img, 32, 38, 18, 20, c)
			_rect(img, 26, 10, 38, 24, c)
			_rect(img, 24, 6, 40, 12, Color(0.85, 0.78, 0.6))
			_rect(img, 20, 34, 26, 52, c.lightened(0.3))
		"loaf":
			_disc(img, 32, 36, 24, 16, c)
			_disc(img, 32, 30, 20, 8, c.lightened(0.15))
			_rect(img, 22, 34, 42, 37, c.darkened(0.25))
		_:
			_rect(img, 16, 14, 48, 52, c)
			_rect(img, 14, 8, 50, 16, Color(0.5, 0.5, 0.5))
			_rect(img, 20, 28, 44, 42, paper)


static func _put(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < SIZE and y < SIZE:
		img.set_pixel(x, y, c)


static func _rect(img: Image, x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	for y in range(y0, y1):
		for x in range(x0, x1):
			_put(img, x, y, c)


static func _disc(img: Image, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for y in range(int(floor(cy - ry)), int(ceil(cy + ry)) + 1):
		for x in range(int(floor(cx - rx)), int(ceil(cx + rx)) + 1):
			var dx := (x + 0.5 - cx) / rx
			var dy := (y + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				_put(img, x, y, c)


static func _ring(img: Image, cx: float, cy: float, r_out: float, r_in: float, c: Color) -> void:
	for y in range(int(floor(cy - r_out)), int(ceil(cy + r_out)) + 1):
		for x in range(int(floor(cx - r_out)), int(ceil(cx + r_out)) + 1):
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length()
			if d <= r_out and d >= r_in:
				_put(img, x, y, c)
