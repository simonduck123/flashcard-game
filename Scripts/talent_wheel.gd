class_name TalentWheel
extends Control
## Full-screen wheel of chance for one talent draw. The wheel drops in, you
## tap to spin it, it ticks past the pointer and slows down on the talent
## you get. Every slice is the same size and equally likely, so the wheel
## shows the real odds. The better the tier it lands on, the bigger the
## show: Rare adds a flash and shockwaves, Legendary charges up first and
## then bursts into rainbow rays and a shower of stars.
##
## The talent is already paid for and saved when the wheel opens (see
## Profile.draw_talent); this only shows the result.

signal finished
## The player asked for another spin from the result screen.
signal again

## The wheel is laid out at this radius and then scaled to fit the screen.
const RADIUS := 300.0
const ICON_SIZE := 66.0
const TURNS := 5
const SPIN_TIME := 4.6
const GRAVITY := 900.0

## {wheel, slice, id, level} from Profile.draw_talent.
var result: Dictionary
## Builds the tile for a talent: make_tile.call(id, size) -> Control.
var make_tile: Callable
## Testing aid: spin without waiting for a tap.
var auto := false

var wheel: Array
var target := 0
var tier := "common"
## 0 Common, 1 Rare, 2 Legendary. Scales the show.
var best := 0
var color := Color.WHITE
var state := "enter"

## Animated values, all used by the drawing code.
var spin := 0.0
var wheel_scale := 0.0
var wheel_y := 0.4
var focus_y := 0.4
var win := 0.0
var glow := 0.0
var rays := 0.0
var ray_spin := 0.0
var flash := 0.0
var shake := 0.0
var pointer_kick := 0.0
var time := 0.0
var particles: Array[Dictionary] = []
var rings: Array[Dictionary] = []

var _disc: Node2D
var _top: Control
var _title: Label
var _odds: HBoxContainer
var _hint: Label
var _spin_tween: Tween
var _last_tick := 0
var _star_timer := 0.0


func setup(draw: Dictionary, tile_maker: Callable) -> void:
	result = draw
	make_tile = tile_maker
	wheel = draw.wheel
	target = draw.slice
	tier = Talents.tier_of(draw.id)
	best = Talents.TIER_ORDER.find(tier)
	color = Talents.tier_color(tier)
	# The wheel starts turned to a random spot, so the start says nothing
	# about where it will stop.
	spin = randf() * TAU
	_last_tick = int(floor(spin / (TAU / wheel.size())))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_disc = Node2D.new()
	_disc.draw.connect(_draw_disc)
	add_child(_disc)
	var seg := TAU / wheel.size()
	for i in wheel.size():
		var a := (i + 0.5) * seg
		var icon := GameIcon.make("talent", wheel[i], ICON_SIZE)
		icon.position = Vector2.UP.rotated(a) * RADIUS * 0.74 - Vector2.ONE * ICON_SIZE / 2
		icon.pivot_offset = Vector2.ONE * ICON_SIZE / 2
		icon.rotation = a
		_disc.add_child(icon)

	_top = Control.new()
	_top.set_anchors_preset(Control.PRESET_FULL_RECT)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.draw.connect(_draw_top)
	add_child(_top)

	_title = _label("Talent Wheel", 46, Color.WHITE)
	# On the left, clear of the menu's gold and gem counters, which stay
	# visible above the wheel.
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_title.offset_left = 24
	add_child(_title)

	# The real odds of this spin, counted from the slices on the wheel.
	_odds = UIKit.hbox(22)
	_odds.alignment = BoxContainer.ALIGNMENT_CENTER
	_odds.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_odds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for t in Talents.TIER_ORDER:
		var count := wheel.filter(func(id: String) -> bool: return Talents.tier_of(id) == t).size()
		if count > 0:
			_odds.add_child(_label("%s %d%%" % [Talents.TIERS[t].name, roundi(100.0 * count / wheel.size())], 22,
				Talents.tier_color(t).lightened(0.25)))
	add_child(_odds)

	_hint = _label("Tap to spin!", 40, Color.WHITE)
	_hint.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_hint.modulate.a = 0.0
	add_child(_hint)

	Sfx.play("swipe")
	var t := create_tween()
	t.tween_property(self, "wheel_scale", 1.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void:
		state = "wait"
		Sfx.play("hit", -6.0)
		if auto:
			get_tree().create_timer(0.5).timeout.connect(_spin))
	t.tween_property(_hint, "modulate:a", 1.0, 0.25)


func _label(text: String, font_size: int, font_color: Color) -> Label:
	var l := UIKit.label(text, font_size, font_color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## How much the wheel is scaled to fit this screen.
func _fit() -> float:
	return minf(size.x * 0.44, size.y * 0.26) / RADIUS


func _center() -> Vector2:
	return Vector2(size.x / 2, size.y * wheel_y)


func _focus() -> Vector2:
	return Vector2(size.x / 2, size.y * focus_y)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if state == "wait":
			_spin()
		elif state == "spin" and _spin_tween != null:
			# An impatient tap hurries the wheel along.
			_spin_tween.set_speed_scale(4.0)


func _spin() -> void:
	if state != "wait":
		return
	state = "spin"
	Sfx.play("throw")
	create_tween().tween_property(_hint, "modulate:a", 0.0, 0.15)
	var seg := TAU / wheel.size()
	# Stop somewhere inside the slice, not always dead centre, so it can
	# creep to a halt right next to a neighbour.
	var stop := (target + 0.5 + randf_range(-0.36, 0.36)) * seg
	_spin_tween = create_tween()
	_spin_tween.tween_property(self, "spin", spin + TAU * TURNS + fposmod(-stop - spin, TAU), SPIN_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_spin_tween.tween_callback(_land)


## The wheel has stopped. A short beat on the winning slice, longer and
## louder for better tiers, before the talent bursts out.
func _land() -> void:
	state = "land"
	Sfx.play("pick")
	create_tween().tween_property(self, "win", 1.0, 0.2)
	create_tween().tween_property(self, "glow", 0.25 + 0.2 * best, 0.3 + 0.3 * best)
	if best >= 1:
		Sfx.play("shield")
	if best >= 2:
		Sfx.play("beam")
	get_tree().create_timer(0.45 + 0.4 * best).timeout.connect(_burst)


func _burst() -> void:
	state = "burst"
	Sfx.play("reward")
	if best >= 1:
		Sfx.play("freeze")
		Sfx.play("crit")
	if best >= 2:
		Sfx.play("zap")
		Sfx.play("boom", -6.0)
	shake = 10.0 + best * 9.0
	flash = 0.2 + 0.2 * best
	# Sparks fly out of the winning slice, which sits under the pointer.
	var from := _center() + Vector2.UP * RADIUS * 0.74 * _fit()
	for i in 22 + best * 30:
		var dir := Vector2.from_angle(randf_range(-PI, PI))
		var c := color if randf() < 0.7 else Color.WHITE
		if best >= 2:
			c = Color.from_hsv(randf(), 0.55, 1.0)
		_spark(from, dir * randf_range(250, 800 + best * 150), c, randf_range(5, 11), randf_range(0.7, 1.4))
	for i in 1 + best:
		get_tree().create_timer(i * 0.14).timeout.connect(func() -> void:
			rings.append({"r": 40.0, "a": 0.9, "color": color, "w": 10.0 + best * 3.0, "at": from}))

	var t := create_tween().set_parallel(true)
	t.tween_property(self, "flash", 0.0, 0.7).set_delay(0.05)
	t.tween_property(self, "glow", minf(1.0, 0.45 + 0.25 * best), 0.3)
	t.tween_property(self, "rays", 1.0, 0.6).set_ease(Tween.EASE_OUT)
	# The wheel steps back to make room for the talent.
	t.tween_property(self, "wheel_y", 0.17, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).set_delay(0.25)
	t.tween_property(self, "wheel_scale", 0.5, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).set_delay(0.25)
	t.tween_property(self, "focus_y", 0.5, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).set_delay(0.25)
	t.tween_property(_title, "modulate:a", 0.0, 0.2)
	t.tween_property(_odds, "modulate:a", 0.0, 0.2)
	t.chain().tween_callback(_show_talent)


func _show_talent() -> void:
	state = "done"
	var id: String = result.id
	var level: int = result.level
	var panel := UIKit.vbox(10)
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_top = size.y * 0.33
	panel.offset_bottom = -30
	panel.offset_left = 40
	panel.offset_right = -40
	panel.alignment = BoxContainer.ALIGNMENT_BEGIN
	add_child(panel)
	move_child(_top, -1)

	var big := best >= 1
	var title := _label(Talents.TIERS[tier].name.to_upper() + ("!" if big else ""), 56 if big else 40, color.lightened(0.25))
	title.add_theme_constant_override("outline_size", 10)
	panel.add_child(title)
	_pop(title, 0.0)

	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tile: Control = make_tile.call(id, 250.0)
	holder.add_child(tile)
	panel.add_child(holder)
	_pop(tile, 0.12)
	get_tree().create_timer(0.12).timeout.connect(func() -> void:
		Sfx.play("level_up" if level > 1 else "pick")
		rings.append({"r": 30.0, "a": 0.8, "color": color, "w": 8.0}))

	var status := "NEW TALENT" if level == 1 else "LEVEL %d > %d" % [level - 1, level]
	if level >= Talents.max_level(id):
		status += "   MAX"
	var status_label := _label(status, 28, UIKit.GREEN.lightened(0.35) if level == 1 else UIKit.GOLD)
	panel.add_child(status_label)
	var desc := _label(Talents.text(id, level), 24, Color(1, 1, 1, 0.9))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(desc)
	panel.add_child(UIKit.spacer(8))

	var buttons := UIKit.hbox(12)
	var ok := UIKit.button("Nice!", UIKit.BLUE, 30, 92)
	ok.pressed.connect(func() -> void: finished.emit())
	buttons.add_child(UIKit.expand(ok))
	if Profile.can_draw():
		var more := UIKit.button("Spin again", UIKit.GOLD.darkened(0.2), 30, 92)
		more.pressed.connect(func() -> void: again.emit())
		buttons.add_child(UIKit.expand(more))
	panel.add_child(buttons)
	var left := _label("You have %d gem%s and %s gold. The next spin costs %d gem%s and %s gold." % [Profile.gems, "" if Profile.gems == 1 else "s",
		GameData.short(Profile.gold), Profile.draw_gems(), "" if Profile.draw_gems() == 1 else "s", GameData.short(Profile.draw_gold())], 18, UIKit.TEXT_DIM)
	left.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_theme_constant_override("outline_size", 0)
	panel.add_child(left)
	for late in [status_label, desc, buttons, left]:
		late.modulate.a = 0.0
		create_tween().tween_property(late, "modulate:a", 1.0, 0.3).set_delay(0.35)
	if auto:
		get_tree().create_timer(3.0).timeout.connect(func() -> void: finished.emit())


## Pops a control in from small, after `delay`.
func _pop(c: Control, delay: float) -> void:
	c.modulate.a = 0.0
	var t := create_tween()
	t.tween_interval(delay)
	t.tween_callback(func() -> void:
		c.pivot_offset = c.size / 2
		c.scale = Vector2(0.2, 0.2))
	t.tween_property(c, "modulate:a", 1.0, 0.12)
	t.parallel().tween_property(c, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _spark(at: Vector2, velocity: Vector2, c: Color, radius: float, life: float, gravity := GRAVITY) -> void:
	particles.append({"p": at, "v": velocity, "c": c, "r": radius, "life": life, "max": life, "g": gravity})


## Puts the labels around the wheel, wherever it is on this screen.
func _place() -> void:
	var r := (RADIUS + 26) * _fit()
	var c := _center()
	_title.position.y = maxf(20.0, c.y - r - 118)
	_odds.position.y = c.y + r + 20
	_hint.position.y = c.y + r + 84 + sin(time * 5.0) * 8.0


func _process(delta: float) -> void:
	time += delta
	ray_spin += delta * (0.25 + 0.1 * best)
	shake = maxf(0.0, shake - delta * 40.0)
	pointer_kick = maxf(0.0, pointer_kick - delta * 7.0)
	for p in particles:
		p.v.y += p.g * delta
		p.v *= 1.0 - delta * 0.8
		p.p += p.v * delta
		p.life -= delta
	particles = particles.filter(func(p: Dictionary) -> bool: return p.life > 0.0)
	for r in rings:
		r.r += delta * (700.0 + best * 120.0)
		r.a -= delta * 1.1
	rings = rings.filter(func(r: Dictionary) -> bool: return r.a > 0.0)

	# A tick, and a flick of the pointer, every time a slice edge passes.
	var tick := int(floor(spin / (TAU / wheel.size())))
	if tick != _last_tick:
		_last_tick = tick
		pointer_kick = 1.0
		Sfx.play("tap", -5.0)
	# A Legendary rattles the wheel while it charges up.
	if state == "land" and best >= 2:
		shake = maxf(shake, 5.0)
	# A shower of stars for a Legendary.
	if (state == "burst" or state == "done") and best >= 2:
		_star_timer -= delta
		if _star_timer <= 0.0:
			_star_timer = 0.07
			_spark(Vector2(randf() * size.x, -10), Vector2(randf_range(-30, 30), randf_range(80, 200)),
				Color.from_hsv(randf(), 0.5, 1.0), randf_range(3, 6), 4.0, 0.0)

	_place()
	var off := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
	_disc.position = _center() + off
	_disc.scale = Vector2.ONE * _fit() * wheel_scale
	_disc.rotation = spin
	queue_redraw()
	_disc.queue_redraw()
	_top.queue_redraw()


## Behind the wheel: the dimmed screen, glow, light rays and the rim.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.02, 0.08, 0.94))
	var f := _focus()
	if glow > 0.0:
		var pulse := 1.0 + (0.12 * sin(time * 7.0) if best >= 1 else 0.0)
		# Many faint discs stacked up read as one smooth glow.
		for i in 24:
			draw_circle(f, RADIUS * (0.3 + i * 0.05 * (0.6 + glow)) * pulse, Color(color, 0.016 * glow))
	if rays > 0.0:
		var count := 8 + best * 3
		var length := (520.0 + best * 110.0) * rays
		for i in count:
			var a: float = ray_spin * (1 if i % 2 == 0 else -0.6) + TAU * i / count
			var w: float = (0.09 + 0.015 * best) * (1.0 if i % 2 == 0 else 0.6)
			var col := Color.from_hsv(fmod(i / float(count) + time * 0.2, 1.0), 0.55, 1.0) if best >= 2 else color
			var pts := PackedVector2Array([f, f + Vector2.from_angle(a - w) * length, f + Vector2.from_angle(a + w) * length])
			draw_polygon(pts, PackedColorArray([Color(col, (0.28 + 0.07 * best) * rays), Color(col, 0.0), Color(col, 0.0)]))

	# The rim, with a ring of bulbs that chase each other while it spins.
	var c := _disc.position
	var k := _fit() * wheel_scale
	if k <= 0.01:
		return
	draw_circle(c, (RADIUS + 26) * k, Color(0.1, 0.07, 0.2))
	draw_arc(c, (RADIUS + 26) * k, 0, TAU, 96, UIKit.GOLD.darkened(0.15), 6.0 * k, true)
	var bulbs := 20
	for i in bulbs:
		var chase := int(time * (10.0 if state == "spin" else 3.0))
		var on := (i + chase) % 2 == 0 if state != "spin" else (i + chase) % 4 == 0
		var at := c + Vector2.UP.rotated(TAU * i / bulbs) * (RADIUS + 13) * k
		if on:
			draw_circle(at, 12.0 * k, Color(1, 0.95, 0.6, 0.25))
		draw_circle(at, 6.5 * k, Color(1, 0.95, 0.6) if on else Color(0.45, 0.35, 0.2))


## The spinning disc, drawn around (0, 0) and turned by the node itself.
func _draw_disc() -> void:
	var n := wheel.size()
	var seg := TAU / n
	for i in n:
		var t := Talents.tier_of(wheel[i])
		var base := Talents.tier_color(t).darkened(0.12 if i % 2 == 0 else 0.3)
		if t == "legendary":
			base = Talents.tier_color(t).lerp(Color.WHITE, 0.2 + 0.2 * sin(time * 5.0))
		var pts := PackedVector2Array([Vector2.ZERO])
		var cols := PackedColorArray([base.darkened(0.4)])
		for s in 7:
			pts.append(Vector2.UP.rotated(i * seg + seg * s / 6.0) * RADIUS)
			cols.append(base)
		_disc.draw_polygon(pts, cols)
		# A lighter band along the outer edge.
		_disc.draw_arc(Vector2.ZERO, RADIUS - 9, i * seg - PI / 2, (i + 1) * seg - PI / 2, 8, base.lightened(0.3), 10.0, true)
		if win > 0.0:
			if i == target:
				var lit := PackedColorArray()
				lit.resize(pts.size())
				lit.fill(Color(1, 1, 1, (0.2 + 0.15 * sin(time * 12.0)) * win))
				_disc.draw_polygon(pts, lit)
			else:
				var dim := PackedColorArray()
				dim.resize(pts.size())
				dim.fill(Color(0, 0, 0, 0.55 * win))
				_disc.draw_polygon(pts, dim)
	for i in n:
		_disc.draw_line(Vector2.ZERO, Vector2.UP.rotated(i * seg) * RADIUS, Color(0.08, 0.05, 0.16, 0.8), 3.0, true)
	if win > 0.0:
		for edge in [target, target + 1]:
			_disc.draw_line(Vector2.UP.rotated(edge * seg) * 62.0, Vector2.UP.rotated(edge * seg) * RADIUS, Color(1, 1, 1, win), 6.0, true)
		_disc.draw_arc(Vector2.ZERO, RADIUS - 3, target * seg - PI / 2, (target + 1) * seg - PI / 2, 8, Color(1, 1, 1, win), 6.0, true)
	# Icons of the slices that lost fade back.
	for i in n:
		(_disc.get_child(i) as Control).modulate = Color(1, 1, 1, 1.0 - 0.6 * win) if i != target else Color.WHITE


## On top of everything: the hub, the pointer, sparks, rings and the flash.
func _draw_top() -> void:
	var c := _disc.position
	var k := _fit() * wheel_scale
	if k > 0.01:
		# Hub.
		_top.draw_circle(c, 64.0 * k, Color(0.1, 0.07, 0.2))
		_top.draw_circle(c, 56.0 * k, UIKit.GOLD.darkened(0.1))
		_top.draw_circle(c, 44.0 * k, UIKit.GOLD.lightened(0.25))
		_top.draw_circle(c + Vector2(-12, -14) * k, 12.0 * k, Color(1, 1, 1, 0.35))
		# Pointer: hangs from the rim and gets knocked aside by every slice.
		var hinge := c + Vector2.UP * (RADIUS + 40) * k
		_top.draw_set_transform(hinge, -pointer_kick * 0.45, Vector2(k, k))
		var tip := PackedVector2Array([Vector2(-30, -22), Vector2(30, -22), Vector2(0, 62)])
		_top.draw_colored_polygon(tip, Color(0.95, 0.25, 0.3))
		_top.draw_colored_polygon(PackedVector2Array([Vector2(-30, -22), Vector2(0, -22), Vector2(0, 62)]), Color(1, 0.45, 0.45))
		tip.append(tip[0])
		_top.draw_polyline(tip, Color(0.1, 0.07, 0.16), 5.0, true)
		_top.draw_circle(Vector2(0, -8), 9.0, Color(1, 0.9, 0.5))
		_top.draw_set_transform(Vector2.ZERO)

	for r in rings:
		var at: Vector2 = r.get("at", _focus())
		_top.draw_arc(at, r.r, 0, TAU, 64, Color(r.color, r.a), r.w * r.a + 2.0, true)
	for p in particles:
		var fade: float = clampf(p.life / p.max * 2.0, 0.0, 1.0)
		_top.draw_circle(p.p, p.r * (0.5 + 0.5 * fade), Color(p.c, p.c.a * fade))
	if flash > 0.0:
		_top.draw_rect(Rect2(Vector2.ZERO, size), Color(Color.WHITE.lerp(color, 0.4), flash))
