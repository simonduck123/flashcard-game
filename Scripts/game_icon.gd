class_name GameIcon
extends Control
## Small hand-drawn icons for cards, skills, weapons, relics, talents and
## blessings, so the game can show a picture instead of a line of text.
## Everything is drawn with shapes in a 100x100 box, so icons stay sharp
## at any size and need no image files.
##
## Use GameIcon.make("card", "fire", 64) and add it like any Control.

## Dark outline around every shape, so icons read on light and dark panels.
const INK := Color(0.1, 0.07, 0.16)
const STEEL := Color(0.86, 0.89, 0.95)
const STEEL_DARK := Color(0.55, 0.6, 0.7)
const WOOD := Color(0.55, 0.33, 0.16)
const GOLD := Color(1, 0.8, 0.25)
const FLAME := Color(1.0, 0.45, 0.1)
const FLAME_CORE := Color(1.0, 0.85, 0.25)
const HEART := Color(0.92, 0.2, 0.3)
const LEAF := Color(0.3, 0.8, 0.4)
const ICE := Color(0.6, 0.9, 1.0)
const BOLT := Color(1.0, 0.9, 0.25)
const PAPER := Color(0.98, 0.95, 0.88)
const PURPLE := Color(0.62, 0.38, 0.95)
const GEM := Color(1.0, 0.42, 0.78)

## Which drawing each game id uses, per kind.
const SHAPES := {
	"card": {"strike": "sword", "sweep": "sweep", "flurry": "daggers", "fire": "flame",
		"guard": "shield", "heal": "medkit", "charge": "charge"},
	"ability": {"sharp": "sharp", "streak": "streak", "vampire": "fangs", "thorns": "thorns",
		"kindling": "kindling", "thunder": "bolt", "second_wind": "wind", "crit": "crosshair",
		"quick": "quick_draw", "iron": "iron", "brain": "bulb", "chain": "chain",
		"echo": "echo", "vitality": "heart_plus"},
	"weapon": {"sky_lightning": "storm_cloud", "chain_bolt": "chain_bolt", "meteor": "meteor",
		"boomerang": "boomerang", "poison": "flask", "frost": "snowflake", "blades": "shuriken",
		"ghost_sword": "ghost_sword", "holy": "sun", "laser": "laser", "drone": "drone",
		"black_hole": "black_hole", "storm_god": "storm_god", "plague_comet": "plague_comet",
		"frost_laser": "frost_laser", "blade_storm": "blade_storm", "mech_swarm": "mech_swarm",
		"eclipse": "eclipse"},
	"relic": {"twin_souls": "twins", "glass_dice": "dice", "berserker": "axe",
		"chain_reaction": "explosion", "overclock": "gear", "phoenix": "feather",
		"endless": "infinity", "time_warp": "hourglass", "golden": "golden_card", "lucky": "clover"},
	"talent": {"tough": "heart", "might": "dumbbell", "scholar": "book", "armor": "chestplate",
		"recovery": "medkit", "keen": "eye", "fortune": "coin_stack", "gem_finder": "gem_search",
		"mender": "green_heart", "pocket": "purse", "phoenix": "feather", "prodigy": "rocket",
		"slayer": "crown_sword"},
	"ui": {"gem": "gem", "mystery": "mystery"},
	"blessing": {"classic": "card", "reverse": "swap", "sentence": "speech", "glass": "cannon",
		"fire": "flame", "big_deck": "card_stack", "speed": "stopwatch"},
}

var shape := ""


## An icon for a game id. `kind` is card, ability, weapon, relic, talent,
## blessing or ui. Unknown ids draw a plain star rather than failing.
static func make(kind: String, id: String, icon_size := 64.0) -> GameIcon:
	var icon := GameIcon.new()
	icon.shape = SHAPES.get(kind, {}).get(id, "star")
	icon.custom_minimum_size = Vector2(icon_size, icon_size)
	icon.size = icon.custom_minimum_size
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return icon


## The icon in a round coloured badge, for list rows and choice tiles.
static func badge(kind: String, id: String, color: Color, badge_size := 84.0) -> Control:
	var back := Panel.new()
	back.custom_minimum_size = Vector2(badge_size, badge_size)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := StyleBoxFlat.new()
	style.bg_color = color.darkened(0.45)
	style.border_color = color
	style.set_border_width_all(3)
	style.set_corner_radius_all(int(badge_size / 2))
	back.add_theme_stylebox_override("panel", style)
	var icon := make(kind, id, badge_size * 0.8)
	icon.position = Vector2.ONE * badge_size * 0.1
	back.add_child(icon)
	return back


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var k := minf(size.x, size.y) / 100.0
	draw_set_transform(Vector2((size.x - 100 * k) / 2, (size.y - 100 * k) / 2), 0, Vector2(k, k))
	if has_method("_icon_" + shape):
		call("_icon_" + shape)
	else:
		_icon_star()


# --- Drawing helpers -------------------------------------------------------
# All in the 100x100 box. Shapes are filled, then outlined in INK.

## [x0, y0, x1, y1, ...] moved to `at`, turned by `angle` and scaled.
func _pts(flat: Array, at := Vector2.ZERO, angle := 0.0, s := 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		out.append(at + Vector2(flat[i], flat[i + 1]).rotated(angle) * s)
	return out


func _fill(points: PackedVector2Array, color: Color, line := 4.0) -> void:
	draw_colored_polygon(points, color)
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, INK, line, true)


## A line with a dark edge, like a felt pen stroke.
func _stroke(points: PackedVector2Array, color: Color, width := 6.0) -> void:
	draw_polyline(points, INK, width + 5, true)
	draw_polyline(points, color, width, true)
	for p in [points[0], points[points.size() - 1]]:
		draw_circle(p, (width + 5) / 2, INK)
		draw_circle(p, width / 2, color)


func _circle(at: Vector2, r: float, color: Color, line := 4.0) -> void:
	draw_circle(at, r + line / 2, INK)
	draw_circle(at, r - line / 2 + 0.5, color)


func _arc(at: Vector2, r: float, from: float, to: float, color: Color, width := 6.0) -> void:
	draw_arc(at, r, from, to, 32, INK, width + 5, true)
	draw_arc(at, r, from, to, 32, color, width, true)


## Circles merged into one blob with a single outline, for clouds and smoke.
func _blob(circles: Array, color: Color) -> void:
	for c in circles:
		draw_circle(Vector2(c[0], c[1]), c[2] + 3, INK)
	for c in circles:
		draw_circle(Vector2(c[0], c[1]), c[2], color)


func _star_points(at: Vector2, outer: float, inner: float, points: int, turn := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points * 2:
		var r := outer if i % 2 == 0 else inner
		out.append(at + Vector2.UP.rotated(turn + PI * i / points) * r)
	return out


func _rect(at: Vector2, w: float, h: float, angle := 0.0) -> PackedVector2Array:
	return _pts([-w / 2, -h / 2, w / 2, -h / 2, w / 2, h / 2, -w / 2, h / 2], at, angle)


## A sword with its guard at `at`, pointing along `angle` (0 = straight up).
func _sword(at: Vector2, angle: float, s := 1.0, blade := STEEL) -> void:
	_fill(_pts([-7, 0, -7, -46, 0, -58, 7, -46, 7, 0], at, angle, s), blade)
	draw_polyline(_pts([0, -4, 0, -46], at, angle, s), STEEL_DARK, 2.5 * s, true)
	_fill(_pts([-4, 4, 4, 4, 4, 22, -4, 22], at, angle, s), WOOD)
	_fill(_pts([-18, -4, 18, -4, 18, 4, -18, 4], at, angle, s), GOLD)
	_circle(at + Vector2(0, 26).rotated(angle) * s, 5 * s, GOLD, 3)


func _dagger(at: Vector2, angle: float, s := 1.0) -> void:
	_fill(_pts([-6, 0, -6, -26, 0, -38, 6, -26, 6, 0], at, angle, s), STEEL)
	_fill(_pts([-4, 3, 4, 3, 4, 16, -4, 16], at, angle, s), Color(0.35, 0.2, 0.45))
	_fill(_pts([-13, -3, 13, -3, 13, 3, -13, 3], at, angle, s), GOLD)


func _flame(at: Vector2, s := 1.0, outer := FLAME, inner := FLAME_CORE) -> void:
	_fill(_pts([0, -40, 12, -18, 22, -28, 27, -4, 24, 16, 14, 30, 0, 34, -14, 30, -24, 16, -26, -2, -18, -22, -10, -8], at, 0, s), outer)
	draw_colored_polygon(_pts([0, -6, 8, 8, 11, 20, 0, 29, -11, 20, -8, 8], at, 0, s), inner)


func _bolt(at: Vector2, s := 1.0, color := BOLT) -> void:
	_fill(_pts([8, -42, -18, 4, -1, 4, -9, 42, 19, -8, 2, -8, 13, -42], at, 0, s), color)


func _heart(at: Vector2, s := 1.0, color := HEART) -> void:
	var out := PackedVector2Array()
	for i in 48:
		var t := TAU * i / 48
		out.append(at + Vector2(16 * pow(sin(t), 3), -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t))) * 2.2 * s)
	_fill(out, color)
	draw_circle(at + Vector2(-16, -12) * s, 5 * s, Color(1, 1, 1, 0.45))


func _plus(at: Vector2, s := 1.0, color := Color.WHITE) -> void:
	_fill(_pts([-5, -16, 5, -16, 5, -5, 16, -5, 16, 5, 5, 5, 5, 16, -5, 16, -5, 5, -16, 5, -16, -5, -5, -5], at, 0, s), color, 3)


func _shield_shape(at: Vector2, s := 1.0, color := Color(0.45, 0.6, 0.85)) -> void:
	_fill(_pts([0, -38, 32, -28, 30, 6, 0, 38, -30, 6, -32, -28], at, 0, s), color)
	draw_colored_polygon(_pts([0, -30, 0, 28, -22, 4, -24, -22], at, 0, s), Color(1, 1, 1, 0.18))


## A cut gem seen from the side: flat top, point at the bottom.
func _gem(at: Vector2, s := 1.0, color := GEM) -> void:
	var outline := _pts([-30, -14, -16, -32, 16, -32, 30, -14, 0, 36], at, 0, s)
	draw_colored_polygon(outline, color)
	draw_colored_polygon(_pts([-16, -32, 16, -32, 9, -14, -9, -14], at, 0, s), color.lightened(0.5))
	draw_colored_polygon(_pts([-30, -14, -16, -32, -9, -14], at, 0, s), color.lightened(0.25))
	draw_colored_polygon(_pts([-9, -14, 9, -14, 0, 36], at, 0, s), color.lightened(0.15))
	draw_colored_polygon(_pts([9, -14, 30, -14, 0, 36], at, 0, s), color.darkened(0.2))
	draw_polyline(_pts([-30, -14, 30, -14], at, 0, s), Color(INK, 0.5), 2.0, true)
	outline.append(outline[0])
	draw_polyline(outline, INK, 4.0, true)


func _card_shape(at: Vector2, angle := 0.0, s := 1.0, fill := PAPER, border := Color(0.86, 0.26, 0.2)) -> void:
	_fill(_rect(at, 40 * s, 56 * s, angle), fill)
	var inner := _rect(at, 30 * s, 46 * s, angle)
	inner.append(inner[0])
	draw_polyline(inner, border, 3 * s, true)


func _cloud(at: Vector2, s := 1.0, color := Color(0.85, 0.88, 0.95)) -> void:
	_blob([[at.x - 20 * s, at.y + 4 * s, 14 * s], [at.x, at.y - 6 * s, 19 * s], [at.x + 20 * s, at.y + 4 * s, 14 * s],
		[at.x, at.y + 8 * s, 14 * s]], color)


func _drone_shape(at: Vector2, s := 1.0) -> void:
	for side in [-1, 1]:
		_stroke(_pts([0, 0, 22 * side, -10], at, 0, s), STEEL_DARK, 4 * s)
		draw_line(at + Vector2(22 * side - 11, -14) * s, at + Vector2(22 * side + 11, -14) * s, INK, 5 * s, true)
	_fill(_pts([-14, -6, 14, -6, 10, 10, -10, 10], at, 0, s), Color(0.5, 0.95, 0.75))
	draw_circle(at + Vector2(0, 2) * s, 4 * s, Color(1, 0.3, 0.3))


func _meteor_shape(at: Vector2, rock: Color, trail: Color) -> void:
	for i in 3:
		var off := Vector2(1, 1) * (i - 1) * 11
		_stroke(PackedVector2Array([at + off + Vector2(10, -10), at + off + Vector2(36, -36)]), trail, 6)
	_circle(at, 20, rock)
	draw_circle(at + Vector2(-6, 4), 5, rock.darkened(0.35))
	draw_circle(at + Vector2(7, -5), 3.5, rock.darkened(0.35))


func _snowflake_shape(at: Vector2, s := 1.0) -> void:
	for i in 3:
		var a := PI / 3 * i
		_stroke(PackedVector2Array([at + Vector2(0, -36).rotated(a) * s, at + Vector2(0, 36).rotated(a) * s]), ICE, 6 * s)
	for i in 6:
		var a := PI / 3 * i
		var mid := at + Vector2(0, -22).rotated(a) * s
		draw_line(mid, mid + Vector2(-9, -9).rotated(a) * s, ICE, 4 * s, true)
		draw_line(mid, mid + Vector2(9, -9).rotated(a) * s, ICE, 4 * s, true)
	_circle(at, 7 * s, Color.WHITE, 3)


func _shuriken_shape(at: Vector2, s := 1.0, turn := 0.3) -> void:
	_fill(_star_points(at, 38 * s, 11 * s, 4, turn), STEEL)
	_circle(at, 6 * s, Color(0.3, 0.3, 0.4), 3)


# --- Card types ------------------------------------------------------------

func _icon_sword() -> void:
	_sword(Vector2(40, 64), PI / 4, 1.15)


func _icon_sweep() -> void:
	_arc(Vector2(50, 58), 38, PI * 1.05, PI * 1.95, Color(0.55, 0.8, 1.0), 7)
	for i in 3:
		draw_arc(Vector2(50, 58), 28 - i * 7, PI * 1.15, PI * 1.85, 24, Color(0.55, 0.8, 1.0, 0.6 - i * 0.18), 3, true)
	_sword(Vector2(64, 72), PI * 0.62, 0.85)


func _icon_daggers() -> void:
	_dagger(Vector2(30, 74), -0.5, 1.15)
	_dagger(Vector2(70, 74), 0.5, 1.15)
	_dagger(Vector2(50, 78), 0, 1.25)


func _icon_flame() -> void:
	_flame(Vector2(50, 54), 1.15)


func _icon_shield() -> void:
	_shield_shape(Vector2(50, 50), 1.15)
	_stroke(PackedVector2Array([Vector2(50, 22), Vector2(50, 72)]), GOLD, 5)
	_stroke(PackedVector2Array([Vector2(30, 40), Vector2(70, 40)]), GOLD, 5)


func _icon_medkit() -> void:
	_circle(Vector2(50, 50), 38, Color(0.22, 0.72, 0.4))
	_plus(Vector2(50, 50), 1.6)


func _icon_charge() -> void:
	_arc(Vector2(50, 50), 36, -PI * 0.4, PI * 1.4, GOLD, 6)
	_fill(_pts([0, -8, 10, 4, -10, 4], Vector2(50 + 36 * cos(-PI * 0.4) + 2, 50 + 36 * sin(-PI * 0.4)), 1.0), GOLD, 3)
	_bolt(Vector2(50, 50), 0.8)


# --- Abilities ---------------------------------------------------------------

func _icon_sharp() -> void:
	_sword(Vector2(50, 68), 0, 0.95)
	_fill(_star_points(Vector2(78, 24), 13, 4, 4), Color.WHITE, 3)
	_fill(_star_points(Vector2(22, 34), 9, 3, 4), Color.WHITE, 3)


func _icon_streak() -> void:
	for i in 3:
		var x := 22 + i * 22
		var c := FLAME.lerp(FLAME_CORE, i / 2.0)
		_fill(_pts([0, -26, 16, 0, 0, 26, -8, 26, 8, 0, -8, -26], Vector2(x, 50)), c, 3.5)


func _icon_fangs() -> void:
	_fill(_pts([-40, -8, -20, -22, 0, -16, 20, -22, 40, -8, 30, 16, 0, 26, -30, 16], Vector2(50, 44)), Color(0.75, 0.15, 0.28))
	_fill(_pts([-32, -6, 32, -6, 24, 10, -24, 10], Vector2(50, 44)), Color(0.25, 0.05, 0.1), 3)
	_fill(_pts([-20, -6, -8, -6, -14, 18], Vector2(50, 44)), Color.WHITE, 3)
	_fill(_pts([8, -6, 20, -6, 14, 18], Vector2(50, 44)), Color.WHITE, 3)
	_fill(_drop(Vector2(64, 80), 0.5), HEART, 3)


func _icon_thorns() -> void:
	_fill(_star_points(Vector2(50, 50), 42, 24, 9), Color(0.35, 0.6, 0.25))
	_circle(Vector2(50, 50), 16, Color(0.5, 0.78, 0.35))


func _icon_kindling() -> void:
	_fill(_pts([-30, 8, 30, -8, 32, 0, -28, 16], Vector2(50, 80)), WOOD, 3)
	_fill(_pts([-30, -8, 30, 8, 28, 16, -32, 0], Vector2(50, 80)), WOOD.darkened(0.2), 3)
	_flame(Vector2(50, 50), 0.85)
	for p in [Vector2(22, 26), Vector2(80, 32), Vector2(74, 12)]:
		_circle(p, 3.5, FLAME_CORE, 2)


func _icon_bolt() -> void:
	_bolt(Vector2(50, 50), 1.1)


func _icon_wind() -> void:
	var c := Color(0.6, 0.85, 1.0)
	_stroke(PackedVector2Array([Vector2(12, 34), Vector2(62, 34)]), c, 6)
	_arc(Vector2(62, 24), 10, PI / 2, PI * 2.2, c, 6)
	_stroke(PackedVector2Array([Vector2(18, 54), Vector2(76, 54)]), c, 6)
	_arc(Vector2(76, 44), 10, PI / 2, PI * 2.2, c, 6)
	_stroke(PackedVector2Array([Vector2(24, 72), Vector2(56, 72)]), c, 6)
	_arc(Vector2(56, 80), 8, -PI / 2, PI * 0.9, c, 6)


func _icon_crosshair() -> void:
	var red := Color(0.95, 0.3, 0.45)
	_arc(Vector2(50, 50), 30, 0, TAU, red, 6)
	_arc(Vector2(50, 50), 13, 0, TAU, red, 5)
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_stroke(PackedVector2Array([Vector2(50, 50) + d * 22, Vector2(50, 50) + d * 44]), Color.WHITE, 5)
	_circle(Vector2(50, 50), 4, Color.WHITE, 2)


## Two cards being pulled from a deck, with speed lines.
func _icon_quick_draw() -> void:
	var speed := Color(0.3, 0.85, 0.85)
	for y in [30, 46, 62]:
		_stroke(PackedVector2Array([Vector2(6, y + 4), Vector2(24, y + 4)]), speed, 4)
	_card_shape(Vector2(44, 56), -0.25, 1.0, PAPER.darkened(0.12), Color(0.2, 0.5, 0.92))
	_card_shape(Vector2(64, 50), 0.3, 1.05, PAPER, Color(0.86, 0.26, 0.2))
	_fill(_pts([0, -10, 6, 0, 0, 10, -6, 0], Vector2(64, 50), 0.3), Color(0.86, 0.26, 0.2), 2)


func _icon_iron() -> void:
	_shield_shape(Vector2(50, 50), 1.15, Color(0.6, 0.65, 0.72))
	for p in [Vector2(30, 24), Vector2(70, 24), Vector2(30, 52), Vector2(70, 52), Vector2(50, 78)]:
		_circle(p, 3.5, STEEL, 2)


func _icon_bulb() -> void:
	for i in 5:
		var a := -PI / 2 + (i - 2) * 0.55
		var d := Vector2(cos(a), sin(a))
		_stroke(PackedVector2Array([Vector2(50, 40) + d * 34, Vector2(50, 40) + d * 44]), GOLD, 4)
	_circle(Vector2(50, 40), 24, Color(1, 0.95, 0.55))
	_fill(_rect(Vector2(50, 72), 22, 14), STEEL_DARK, 3)
	_fill(_rect(Vector2(50, 83), 14, 6), Color(0.4, 0.4, 0.5), 3)
	draw_arc(Vector2(50, 44), 8, PI, TAU, 12, Color(1, 0.6, 0.1), 3, true)


func _icon_chain() -> void:
	for i in 3:
		var at := Vector2(24 + i * 26, 30 + i * 20)
		var link := PackedVector2Array()
		for j in 25:
			var t := TAU * j / 24
			link.append(at + Vector2(cos(t) * 18, sin(t) * 10).rotated(0.65))
		draw_polyline(link, INK, 12, true)
		draw_polyline(link, Color(0.55, 0.75, 1.0), 6, true)


func _icon_echo() -> void:
	var c := Color(0.85, 0.85, 0.95)
	for i in 3:
		_arc(Vector2(34, 50), 22 + i * 13, -0.9, 0.9, Color(c, 1.0 - i * 0.25), 5)
	_card_shape(Vector2(30, 50), 0, 0.7, PAPER, PURPLE)


func _icon_heart_plus() -> void:
	_heart(Vector2(50, 52), 1.1)
	_plus(Vector2(50, 50), 0.9)


# --- Weapons -----------------------------------------------------------------

func _icon_storm_cloud() -> void:
	_bolt(Vector2(52, 66), 0.65)
	_cloud(Vector2(50, 32), 1.05, Color(0.75, 0.78, 0.88))


func _icon_chain_bolt() -> void:
	var nodes := PackedVector2Array([Vector2(14, 22), Vector2(42, 46), Vector2(30, 60), Vector2(62, 82), Vector2(86, 58)])
	_stroke(nodes, Color(0.55, 0.85, 1), 6)
	for p in [nodes[0], nodes[2], nodes[4]]:
		_circle(p, 9, Color(0.7, 0.3, 0.3))


func _icon_meteor() -> void:
	_meteor_shape(Vector2(40, 60), Color(0.65, 0.4, 0.3), FLAME)


func _icon_boomerang() -> void:
	_fill(_pts([-38, 10, -6, -30, 6, -30, 38, 10, 30, 18, 0, -14, -30, 18], Vector2(50, 54)), Color(0.85, 0.65, 0.35))
	for p in [Vector2(14, 24), Vector2(86, 24)]:
		draw_arc(p, 8, 0, TAU, 16, Color(1, 1, 1, 0.5), 3, true)


func _icon_flask() -> void:
	var green := Color(0.55, 0.9, 0.3)
	_fill(_rect(Vector2(50, 26), 16, 22), Color(0.8, 0.9, 0.8), 3)
	_circle(Vector2(50, 60), 26, green)
	draw_circle(Vector2(42, 54), 6, Color(1, 1, 1, 0.4))
	_fill(_rect(Vector2(50, 14), 22, 6), WOOD, 3)
	for b in [[64, 26, 5], [76, 16, 3.5], [32, 20, 3]]:
		_circle(Vector2(b[0], b[1]), b[2], green, 2)


func _icon_snowflake() -> void:
	_snowflake_shape(Vector2(50, 50), 1.1)


func _icon_shuriken() -> void:
	for i in 2:
		draw_arc(Vector2(50, 50), 44 - i * 4, PI * (0.1 + i), PI * (0.6 + i), 16, Color(0.8, 0.8, 0.9, 0.6), 4, true)
	_shuriken_shape(Vector2(50, 50))


func _icon_ghost_sword() -> void:
	_sword(Vector2(40, 64), PI / 4, 1.1, Color(0.8, 0.7, 1.0))
	for i in 3:
		var y := 30 + i * 14
		draw_arc(Vector2(78, y), 8, PI * 0.5, PI * 1.5, 12, Color(0.75, 0.6, 1, 0.7), 3, true)


func _icon_sun() -> void:
	for i in 8:
		var d := Vector2.UP.rotated(TAU * i / 8)
		_stroke(PackedVector2Array([Vector2(50, 50) + d * 30, Vector2(50, 50) + d * 44]), Color(1, 0.95, 0.7), 5)
	_circle(Vector2(50, 50), 22, Color(1, 0.88, 0.4))
	_plus(Vector2(50, 50), 0.8, Color(1, 1, 0.9))


func _icon_laser() -> void:
	var red := Color(1, 0.3, 0.4)
	draw_line(Vector2(34, 50), Vector2(98, 50), Color(red, 0.35), 22, true)
	draw_line(Vector2(34, 50), Vector2(98, 50), red, 10, true)
	draw_line(Vector2(34, 50), Vector2(98, 50), Color.WHITE, 3, true)
	_fill(_pts([-22, -16, 14, -10, 14, 10, -22, 16], Vector2(26, 50)), STEEL_DARK)
	_circle(Vector2(38, 50), 7, red, 3)


func _icon_drone() -> void:
	_drone_shape(Vector2(50, 54), 1.5)


func _icon_black_hole() -> void:
	var spiral := PackedVector2Array()
	for i in 80:
		var t := i / 79.0
		spiral.append(Vector2(50, 50) + Vector2.RIGHT.rotated(t * TAU * 2.2) * (8 + 36 * t))
	draw_polyline(spiral, INK, 10, true)
	draw_polyline(spiral, PURPLE, 5, true)
	_circle(Vector2(50, 50), 13, Color(0.08, 0.02, 0.15), 4)


func _icon_storm_god() -> void:
	_bolt(Vector2(36, 68), 0.6)
	_bolt(Vector2(66, 70), 0.6)
	_cloud(Vector2(50, 30), 1.1, Color(0.8, 0.95, 1))
	_fill(_star_points(Vector2(50, 22), 9, 4, 5), GOLD, 2)


func _icon_plague_comet() -> void:
	_meteor_shape(Vector2(40, 60), Color(0.45, 0.75, 0.2), Color(0.7, 1, 0.3))
	for p in [Vector2(20, 88), Vector2(64, 88)]:
		_fill(_drop(p, 0.35), Color(0.55, 0.9, 0.3), 2)


func _icon_frost_laser() -> void:
	draw_line(Vector2(0, 74), Vector2(100, 74), Color(ICE, 0.35), 20, true)
	draw_line(Vector2(0, 74), Vector2(100, 74), ICE, 8, true)
	_snowflake_shape(Vector2(50, 38), 0.9)


func _icon_blade_storm() -> void:
	for i in 3:
		_arc(Vector2(50, 50), 44 - i * 9, PI * (0.2 + i * 0.6), PI * (0.9 + i * 0.6), Color(0.95, 0.85, 0.6), 4)
	_shuriken_shape(Vector2(50, 50), 0.8, 0.0)
	_fill(_pts([-34, 6, -4, -18, 4, -18, 34, 6, 26, 12, 0, -8, -26, 12], Vector2(50, 84), 0, 0.6), Color(0.85, 0.65, 0.35), 3)


func _icon_mech_swarm() -> void:
	_drone_shape(Vector2(28, 34), 0.85)
	_drone_shape(Vector2(72, 34), 0.85)
	_drone_shape(Vector2(50, 70), 1.0)


func _icon_eclipse() -> void:
	for i in 12:
		var d := Vector2.UP.rotated(TAU * i / 12)
		draw_line(Vector2(50, 50) + d * 34, Vector2(50, 50) + d * 46, Color(1, 0.8, 0.4), 4, true)
	_circle(Vector2(50, 50), 30, Color(1, 0.8, 0.4))
	_circle(Vector2(58, 44), 26, Color(0.12, 0.06, 0.22))


# --- Relics ------------------------------------------------------------------

func _icon_twins() -> void:
	for side in [-1, 1]:
		var at := Vector2(50 + side * 14, 52)
		var c := Color(0.85, 0.85, 1) if side < 0 else Color(0.7, 0.75, 1)
		_fill(_pts([-18, 30, -18, -8, -14, -22, 0, -30, 14, -22, 18, -8, 18, 30, 9, 22, 0, 30, -9, 22], at), c)
		draw_circle(at + Vector2(-6, -8), 3, INK)
		draw_circle(at + Vector2(6, -8), 3, INK)


func _icon_dice() -> void:
	_fill(_rect(Vector2(50, 50), 64, 64, 0.2), Color(0.98, 0.9, 0.95))
	for p in [Vector2(-18, -18), Vector2(18, -18), Vector2(0, 0), Vector2(-18, 18), Vector2(18, 18)]:
		draw_circle(Vector2(50, 50) + p.rotated(0.2), 6, Color(0.95, 0.3, 0.55))


func _icon_axe() -> void:
	_stroke(PackedVector2Array([Vector2(24, 88), Vector2(66, 18)]), WOOD, 8)
	_fill(_pts([0, -8, 26, -26, 34, 4, 14, 20, 4, 10], Vector2(52, 36)), STEEL)
	_fill(_drop(Vector2(82, 74), 0.5), Color(0.8, 0.1, 0.15), 3)


func _icon_explosion() -> void:
	_fill(_star_points(Vector2(50, 52), 46, 24, 10, 0.15), Color(1, 0.55, 0.1))
	_fill(_star_points(Vector2(50, 52), 26, 13, 8), FLAME_CORE, 3)


func _icon_gear() -> void:
	var teeth := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32
		var r := 42.0 if i % 4 < 2 else 32.0
		teeth.append(Vector2(50, 50) + Vector2.UP.rotated(a) * r)
	_fill(teeth, Color(0.3, 0.85, 0.85))
	_circle(Vector2(50, 50), 12, Color(0.1, 0.25, 0.3))


func _icon_feather() -> void:
	_fill(_pts([0, -44, 18, -24, 20, 4, 8, 28, 0, 34, -10, 26, -18, 2, -16, -24], Vector2(54, 46), 0.45), Color(1, 0.6, 0.2))
	draw_colored_polygon(_pts([0, -36, 12, -18, 12, 4, 4, 20, -4, 8, -8, -16], Vector2(54, 46), 0.45), Color(1, 0.85, 0.3))
	_stroke(_pts([0, -40, 0, 52], Vector2(54, 46), 0.45), Color(0.85, 0.3, 0.1), 3)


func _icon_infinity() -> void:
	var loop := PackedVector2Array()
	for i in 65:
		var t := TAU * i / 64
		var d := 1 + sin(t) * sin(t)
		loop.append(Vector2(50, 50) + Vector2(cos(t) / d, sin(t) * cos(t) / d) * 40)
	draw_polyline(loop, INK, 15, true)
	draw_polyline(loop, Color(1, 0.75, 0.3), 9, true)


func _icon_hourglass() -> void:
	_fill(_rect(Vector2(50, 14), 50, 8), WOOD, 3)
	_fill(_rect(Vector2(50, 86), 50, 8), WOOD, 3)
	_fill(_pts([-20, -32, 20, -32, 4, 0, 20, 32, -20, 32, -4, 0], Vector2(50, 50)), Color(0.85, 0.85, 1))
	draw_colored_polygon(_pts([-12, 14, 12, 14, 18, 30, -18, 30], Vector2(50, 50)), Color(0.6, 0.5, 1))
	draw_colored_polygon(_pts([-14, -24, 14, -24, 0, -8], Vector2(50, 50)), Color(0.6, 0.5, 1))


func _icon_golden_card() -> void:
	_card_shape(Vector2(50, 52), 0.12, 1.4, Color(1, 0.88, 0.45), Color(0.8, 0.55, 0.1))
	_fill(_star_points(Vector2(50, 52), 16, 7, 5, 0.12), Color.WHITE, 3)


func _icon_clover() -> void:
	_stroke(PackedVector2Array([Vector2(50, 52), Vector2(58, 72), Vector2(70, 90)]), Color(0.2, 0.6, 0.25), 5)
	_blob([[38, 38, 13], [62, 38, 13], [38, 62, 13], [62, 62, 13]], Color(0.3, 0.85, 0.4))
	draw_circle(Vector2(50, 50), 6, Color(0.2, 0.65, 0.3))


# --- Talents -----------------------------------------------------------------

func _icon_heart() -> void:
	_heart(Vector2(50, 52), 1.2)


func _icon_dumbbell() -> void:
	_fill(_rect(Vector2(50, 50), 54, 8, -0.4), STEEL_DARK, 3)
	for side in [-1, 1]:
		var at := Vector2(50, 50) + Vector2(side * 30, 0).rotated(-0.4)
		_fill(_rect(at, 14, 46, -0.4), Color(0.86, 0.26, 0.2))


func _icon_book() -> void:
	_fill(_pts([50, 22, 90, 14, 90, 80, 50, 88, 10, 80, 10, 14]), Color(0.55, 0.3, 0.8))
	_fill(_pts([50, 26, 86, 18, 86, 76, 50, 84]), PAPER)
	_fill(_pts([50, 26, 14, 18, 14, 76, 50, 84]), PAPER.darkened(0.06))
	for i in 3:
		var y := 36 + i * 12
		draw_line(Vector2(22, y - 2), Vector2(44, y + 2), Color(0.62, 0.32, 0.88), 3, true)
		draw_line(Vector2(56, y + 2), Vector2(78, y - 2), Color(0.62, 0.32, 0.88), 3, true)


func _icon_chestplate() -> void:
	_fill(_pts([-30, -30, -12, -36, 0, -26, 12, -36, 30, -30, 36, -4, 26, 0, 26, 34, -26, 34, -26, 0, -36, -4], Vector2(50, 52)), Color(0.6, 0.66, 0.76))
	draw_line(Vector2(50, 28), Vector2(50, 84), Color(0.4, 0.45, 0.55), 3, true)
	draw_arc(Vector2(50, 40), 16, PI * 0.15, PI * 0.85, 12, Color(0.4, 0.45, 0.55), 3, true)


func _icon_eye() -> void:
	# Two circle arcs meeting at the corners make the almond shape.
	var almond := PackedVector2Array()
	var r := 51.6
	var half := asin(42 / r)
	for i in 17:
		almond.append(Vector2(50, 80) + Vector2.UP.rotated(lerpf(-half, half, i / 16.0)) * r)
	for i in range(1, 16):
		almond.append(Vector2(50, 20) + Vector2.DOWN.rotated(lerpf(-half, half, i / 16.0)) * r)
	_fill(almond, Color.WHITE)
	_circle(Vector2(50, 50), 17, Color(0.95, 0.3, 0.55))
	draw_circle(Vector2(50, 50), 8, INK)
	draw_circle(Vector2(45, 45), 4, Color.WHITE)


func _icon_coin_stack() -> void:
	for at in [Vector2(34, 64), Vector2(66, 64), Vector2(50, 36)]:
		_circle(at, 21, GOLD)
		draw_arc(at, 13, 0, TAU, 24, GOLD.darkened(0.3), 3, true)


func _icon_gem_search() -> void:
	_gem(Vector2(42, 44), 1.0)
	_stroke(PackedVector2Array([Vector2(76, 76), Vector2(90, 90)]), WOOD, 7)
	draw_circle(Vector2(64, 64), 17, Color(0.8, 0.95, 1, 0.4))
	_arc(Vector2(64, 64), 17, 0, TAU, STEEL, 5)


func _icon_green_heart() -> void:
	_heart(Vector2(50, 52), 1.2, Color(0.25, 0.78, 0.45))
	_plus(Vector2(50, 50), 1.0)


func _icon_purse() -> void:
	var leather := Color(0.72, 0.46, 0.24)
	_fill(_pts([-16, -34, -6, -28, 0, -36, 6, -28, 16, -34, 12, -20, -12, -20], Vector2(50, 54)), leather.lightened(0.15))
	_fill(_pts([-22, -10, -12, -22, 12, -22, 22, -10, 32, 20, 22, 36, -22, 36, -32, 20], Vector2(50, 54)), leather)
	_fill(_rect(Vector2(50, 33), 30, 8), GOLD, 3)
	_circle(Vector2(50, 66), 12, GOLD, 3)


func _icon_rocket() -> void:
	var at := Vector2(46, 54)
	var turn := 0.7
	_fill(_pts([-8, 18, 0, 44, 8, 18], at, turn), FLAME, 3)
	_fill(_pts([-14, 2, -30, 24, -14, 18], at, turn), HEART, 3)
	_fill(_pts([14, 2, 30, 24, 14, 18], at, turn), HEART, 3)
	_fill(_pts([0, -46, 14, -22, 14, 18, -14, 18, -14, -22], at, turn), Color.WHITE)
	_circle(at + Vector2(0, -12).rotated(turn), 8, Color(0.4, 0.8, 1), 3)


func _icon_crown_sword() -> void:
	_sword(Vector2(50, 58), 0.0, 0.95)
	_fill(_pts([-32, 16, -32, -12, -16, 2, 0, -16, 16, 2, 32, -12, 32, 16], Vector2(50, 74)), GOLD)
	for x in [-18, 0, 18]:
		draw_circle(Vector2(50 + x, 82), 4, HEART)


# --- Menu bits ---------------------------------------------------------------

func _icon_gem() -> void:
	_gem(Vector2(50, 48), 1.3)


## A question mark, for talents not found yet.
func _icon_mystery() -> void:
	var c := Color(1, 1, 1, 0.9)
	draw_arc(Vector2(50, 36), 17, -PI, PI * 0.5, 24, c, 11, true)
	draw_line(Vector2(50, 53), Vector2(50, 64), c, 11, true)
	draw_circle(Vector2(50, 82), 7, c)


# --- Blessings ---------------------------------------------------------------

func _icon_card() -> void:
	_card_shape(Vector2(50, 50), 0, 1.4, PAPER, Color(0.5, 0.58, 0.68))
	_fill(_star_points(Vector2(50, 50), 12, 5, 4), Color(0.5, 0.58, 0.68), 3)


func _icon_swap() -> void:
	var blue := Color(0.4, 0.65, 1)
	_stroke(PackedVector2Array([Vector2(18, 36), Vector2(76, 36)]), blue, 7)
	_fill(_pts([0, -12, 16, 0, 0, 12], Vector2(78, 36)), blue, 3)
	_stroke(PackedVector2Array([Vector2(82, 64), Vector2(24, 64)]), Color.WHITE, 7)
	_fill(_pts([0, -12, -16, 0, 0, 12], Vector2(22, 64)), Color.WHITE, 3)


func _icon_speech() -> void:
	_fill(_pts([-40, -28, 40, -28, 40, 18, -6, 18, -22, 34, -18, 18, -40, 18], Vector2(50, 46)), Color.WHITE)
	for i in 3:
		draw_circle(Vector2(32 + i * 18, 42), 5, Color(0.62, 0.32, 0.88))


func _icon_cannon() -> void:
	_fill(_rect(Vector2(54, 42), 62, 24, -0.45), Color(0.4, 0.42, 0.5))
	_circle(Vector2(36, 66), 18, WOOD)
	_circle(Vector2(36, 66), 5, GOLD, 2)
	_fill(_star_points(Vector2(86, 22), 12, 5, 6), Color(1, 0.55, 0.1), 3)


func _icon_card_stack() -> void:
	_card_shape(Vector2(34, 54), -0.35, 1.1, PAPER.darkened(0.2), LEAF)
	_card_shape(Vector2(50, 50), 0, 1.1, PAPER.darkened(0.1), Color(0.2, 0.5, 0.92))
	_card_shape(Vector2(66, 54), 0.35, 1.1, PAPER, Color(0.86, 0.26, 0.2))


func _icon_stopwatch() -> void:
	_fill(_rect(Vector2(50, 14), 14, 10), STEEL_DARK, 3)
	_circle(Vector2(50, 56), 34, Color.WHITE)
	draw_arc(Vector2(50, 56), 26, -PI / 2, PI * 0.25, 24, Color(0.3, 0.85, 0.85, 0.6), 14)
	draw_line(Vector2(50, 56), Vector2(50, 34), INK, 5, true)
	draw_line(Vector2(50, 56), Vector2(66, 64), INK, 5, true)
	draw_circle(Vector2(50, 56), 4, INK)


func _icon_star() -> void:
	_fill(_star_points(Vector2(50, 52), 42, 18, 5), GOLD)


# --- Small shapes used by several icons -----------------------------------------

func _drop(at: Vector2, s := 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 24:
		var t := TAU * i / 24
		out.append(at + Vector2(sin(t) * 18 * (1 - cos(t)) / 2 * 1.4, -cos(t) * 26) * s)
	return out
