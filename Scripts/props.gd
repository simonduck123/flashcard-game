class_name Props
extends RefCounted
## Things the hero meets on the road between fights, drawn standing on the
## ground: the merchant's cart, the hooded stranger, the ruins and the old
## library. The track scrolls them in before the encounter's choice opens.


## Draws the prop for encounter `id` with its feet at `at`.
static func draw(ci: CanvasItem, id: String, at: Vector2, time: float) -> void:
	var color: Color = GameData.ENCOUNTERS[id].color if GameData.ENCOUNTERS.has(id) else Color.WHITE
	# Soft shadow on the ground.
	ci.draw_set_transform(at + Vector2(0, 1), 0, Vector2(1, 0.2))
	ci.draw_circle(Vector2.ZERO, 70.0, Color(0, 0, 0, 0.28))
	ci.draw_set_transform(at)
	match id:
		"merchant":
			_cart(ci, color, time)
		"stranger":
			_stranger(ci, color, time)
		"ruins":
			_ruins(ci, color)
		"library":
			_library(ci, color)
	ci.draw_set_transform(Vector2.ZERO)
	var font := ThemeDB.fallback_font
	var label: String = GameData.ENCOUNTERS[id].name if GameData.ENCOUNTERS.has(id) else id
	ci.draw_string_outline(font, at + Vector2(-100, -150), label, HORIZONTAL_ALIGNMENT_CENTER, 200, 18, 5, Color(0.05, 0.04, 0.12, 0.85))
	ci.draw_string(font, at + Vector2(-100, -150), label, HORIZONTAL_ALIGNMENT_CENTER, 200, 18, color.lightened(0.3))


## A wooden cart with a striped awning and a lantern.
static func _cart(ci: CanvasItem, color: Color, time: float) -> void:
	var wood := Color(0.55, 0.36, 0.24)
	var dark := wood.darkened(0.4)
	# Wares box.
	ci.draw_rect(Rect2(-62, -62, 124, 44), wood)
	ci.draw_rect(Rect2(-62, -62, 124, 6), wood.lightened(0.2))
	for i in 4:
		ci.draw_line(Vector2(-62 + 31 * i, -56), Vector2(-62 + 31 * i, -18), dark, 2.0)
	# Goods peeking out.
	ci.draw_circle(Vector2(-36, -66), 9, Color(0.9, 0.3, 0.3))
	ci.draw_circle(Vector2(-18, -68), 8, Color(0.35, 0.8, 0.45))
	ci.draw_rect(Rect2(4, -78, 16, 16), Color(0.45, 0.6, 0.95))
	ci.draw_circle(Vector2(36, -67), 8, color)
	# Poles and a striped awning.
	ci.draw_line(Vector2(-56, -62), Vector2(-56, -118), dark, 4.0)
	ci.draw_line(Vector2(56, -62), Vector2(56, -118), dark, 4.0)
	for i in 6:
		var x := -70.0 + i * (140.0 / 6.0)
		var c := color if i % 2 == 0 else Color(1, 0.96, 0.88)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x, -128), Vector2(x + 140.0 / 6.0, -128), Vector2(x + 140.0 / 6.0, -108), Vector2(x, -112)]), c)
	ci.draw_rect(Rect2(-72, -132, 144, 6), color.darkened(0.3))
	# A lantern that glows softly.
	var glow := 0.5 + 0.2 * sin(time * 3.0)
	ci.draw_circle(Vector2(64, -98), 14, Color(1, 0.85, 0.4, 0.15 * glow))
	ci.draw_rect(Rect2(59, -104, 10, 12), Color(1, 0.85, 0.45, 0.6 + glow * 0.4))
	# Wheels.
	for x in [-38.0, 38.0]:
		ci.draw_circle(Vector2(x, -16), 16, dark)
		ci.draw_circle(Vector2(x, -16), 11, wood)
		ci.draw_circle(Vector2(x, -16), 4, dark)


## A cloaked figure with glowing eyes, beside a little sign post.
static func _stranger(ci: CanvasItem, color: Color, time: float) -> void:
	var cloak := color.darkened(0.45)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-34, 0), Vector2(-20, -70), Vector2(0, -98), Vector2(20, -70), Vector2(34, 0)]), cloak)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-20, -70), Vector2(0, -98), Vector2(20, -70), Vector2(14, -54), Vector2(-14, -54)]), cloak.lightened(0.15))
	ci.draw_circle(Vector2(0, -68), 13, Color(0.06, 0.05, 0.12))
	var blink := 1.0 if fmod(time, 3.5) > 0.12 else 0.2
	for x in [-5.0, 5.0]:
		ci.draw_circle(Vector2(x, -69), 2.6 * blink, color.lightened(0.5))
	# Sign post.
	var wood := Color(0.5, 0.34, 0.24)
	ci.draw_line(Vector2(52, 0), Vector2(52, -72), wood.darkened(0.3), 5.0)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(34, -70), Vector2(76, -70), Vector2(86, -60), Vector2(76, -50), Vector2(34, -50)]), wood)


## Broken stone pillars and a fallen block, with something glinting.
static func _ruins(ci: CanvasItem, color: Color) -> void:
	var stone := color
	var light := stone.lightened(0.25)
	var pillars := [Vector3(-48, 22, 110), Vector3(-8, 22, 70), Vector3(40, 22, 96)]
	for p in pillars:
		ci.draw_rect(Rect2(p.x - p.y / 2, -p.z, p.y, p.z), stone)
		ci.draw_rect(Rect2(p.x - p.y / 2, -p.z, 5, p.z), light)
		# A broken, jagged top.
		ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - p.y / 2, -p.z), Vector2(p.x - 3, -p.z - 10), Vector2(p.x + 4, -p.z - 3), Vector2(p.x + p.y / 2, -p.z - 8), Vector2(p.x + p.y / 2, -p.z)]), stone)
	ci.draw_rect(Rect2(-66, -96, 120, 12), stone.darkened(0.1))
	ci.draw_rect(Rect2(10, -18, 46, 18), stone.darkened(0.15))
	ci.draw_circle(Vector2(16, -24), 4, Color(1, 0.9, 0.5))
	ci.draw_circle(Vector2(16, -24), 9, Color(1, 0.9, 0.5, 0.25))


## A small stone hut with a bookshelf through its open front.
static func _library(ci: CanvasItem, color: Color) -> void:
	var wall := Color(0.62, 0.55, 0.62)
	ci.draw_rect(Rect2(-60, -92, 120, 92), wall)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-72, -92), Vector2(0, -136), Vector2(72, -92)]), color.darkened(0.35))
	ci.draw_rect(Rect2(-42, -76, 84, 76), Color(0.22, 0.15, 0.2))
	var book_colors := [Color(0.9, 0.35, 0.35), color, Color(0.45, 0.6, 0.95), Color(0.95, 0.8, 0.35), Color(0.7, 0.5, 0.85)]
	for row in 3:
		var y := -70.0 + row * 24.0
		ci.draw_rect(Rect2(-42, y + 18, 84, 3), Color(0.45, 0.3, 0.22))
		var x := -38.0
		var i := row
		while x < 34:
			var bw := 7.0 + (i % 3) * 2.0
			ci.draw_rect(Rect2(x, y + 2 + (i % 2) * 2, bw, 16 - (i % 2) * 2), book_colors[i % book_colors.size()])
			x += bw + 1
			i += 1
