class_name ChestOpening
extends Control
## Full-screen chest opening. The chest drops in, you tap it a few times to
## break it open, then the gear pops out. The glow leaking from the chest
## shifts toward the colour of the best piece inside as you tap, and the
## better that piece, the bigger the show: more taps, shaking, light rays,
## shockwaves, a screen flash and, from Mythic up, rainbow rays and a
## shower of stars.

signal finished

const CHEST_SIZE := 300.0
const GRAVITY := 900.0

var chest: Dictionary
var loot: Array
## Builds the tile (with its name) for one piece of gear.
var make_tile: Callable
var best := 0
var taps := 0
var taps_needed := 3
var state := "drop"

## Animated values, all drawn in _draw.
var drop_y := -1100.0
var chest_scale := Vector2.ONE
var chest_y := 0.36
var glow := 0.0
var glow_color := Color.WHITE
var lid_open := 0.0
var rays := 0.0
var ray_spin := 0.0
var flash := 0.0
var shake := 0.0
var time := 0.0
var particles: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var _star_timer := 0.0

var _hint: Label


func setup(chest_info: Dictionary, pieces: Array, tile_maker: Callable) -> void:
	chest = chest_info
	loot = pieces
	make_tile = tile_maker
	for p in loot:
		best = maxi(best, p.tier)
	taps_needed = 3 + (1 if best >= Equipment.SHINY_TIER else 0) + (1 if best >= 5 else 0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	glow_color = Color(1, 0.95, 0.8)

	_hint = UIKit.label("Tap to open!", 40, Color.WHITE)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_hint.add_theme_constant_override("outline_size", 8)
	_hint.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_hint.modulate.a = 0.0
	add_child(_hint)

	var t := create_tween()
	t.tween_property(self, "drop_y", 0.0, 0.7).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	t.parallel().tween_callback(_land).set_delay(0.38)
	t.tween_callback(func() -> void: state = "wait")
	t.tween_property(_hint, "modulate:a", 1.0, 0.25)


## The highest-tier colour, or warm white for Common so it still glows.
func _tier_glow() -> Color:
	return Color(1, 0.95, 0.8) if best == 0 else Equipment.tier_color(best)


func _center() -> Vector2:
	return Vector2(size.x / 2, size.y * chest_y)


func _land() -> void:
	Sfx.play("hit")
	shake = 10.0
	_squish(Vector2(1.25, 0.75))
	for i in 14:
		var dir := Vector2(-1 if i % 2 == 0 else 1, -randf_range(0.1, 0.5)).normalized()
		_spark(_center() + Vector2(0, CHEST_SIZE * 0.45), dir * randf_range(150, 380), Color(0.8, 0.75, 0.7, 0.7), randf_range(5, 10), 0.5)


func _squish(amount: Vector2) -> void:
	chest_scale = amount
	create_tween().tween_property(self, "chest_scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if state == "wait":
			_tap()


func _tap() -> void:
	taps += 1
	var k := float(taps) / taps_needed
	Sfx.play("hit")
	Sfx.play("block", -4.0 + taps * 1.5)
	_squish(Vector2(0.82, 1.18) if taps % 2 == 1 else Vector2(1.2, 0.8))
	shake = 8.0 + best * 3.0 * k
	# The leaking light shifts from the chest's own colour toward the tier.
	glow_color = Color(1, 0.95, 0.8).lerp(_tier_glow(), k)
	create_tween().tween_property(self, "glow", k * (0.35 + 0.09 * best), 0.15)
	for i in 6 + best * 2:
		_spark(_center(), Vector2.from_angle(randf_range(-PI, 0)) * randf_range(200, 500), glow_color, randf_range(4, 8), 0.6)
	if taps >= taps_needed:
		_open()
	else:
		_hint.text = "Keep tapping!" if taps < taps_needed - 1 else "One more!"
		_hint.scale = Vector2(1.2, 1.2)
		_hint.pivot_offset = _hint.size / 2
		create_tween().tween_property(_hint, "scale", Vector2.ONE, 0.2)


func _open() -> void:
	state = "open"
	_hint.hide()
	var color := _tier_glow()
	glow_color = color
	Sfx.play("reward")
	if best >= 2:
		Sfx.play("freeze")
	if best >= Equipment.SHINY_TIER:
		Sfx.play("crit")
	if best >= 4:
		Sfx.play("zap")
	shake = 14.0 + best * 6.0
	flash = 0.25 + 0.08 * best
	_squish(Vector2(1.35, 0.7))

	var t := create_tween().set_parallel(true)
	t.tween_property(self, "lid_open", 1.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "glow", minf(1.0, 0.5 + 0.08 * best), 0.3)
	t.tween_property(self, "rays", 1.0, 0.6).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "flash", 0.0, 0.7).set_delay(0.05)
	t.chain().tween_property(self, "chest_y", 0.26, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(self, "chest_scale", Vector2(0.78, 0.78), 0.45)
	t.chain().tween_callback(_show_loot)

	for i in 24 + best * 18:
		var dir := Vector2.from_angle(randf_range(-PI * 0.95, -PI * 0.05))
		var c := color if randf() < 0.7 else Color.WHITE
		if best >= 5:
			c = Color.from_hsv(randf(), 0.6, 1.0)
		_spark(_center(), dir * randf_range(300, 900 + best * 60), c, randf_range(5, 11), randf_range(0.8, 1.5))
	for i in 1 + best / 2:
		get_tree().create_timer(i * 0.14).timeout.connect(func() -> void:
			rings.append({"r": 40.0, "a": 0.9, "color": color, "w": 10.0 + best * 1.5}))


func _show_loot() -> void:
	state = "done"
	var panel := UIKit.vbox(14)
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_top = size.y * 0.45
	panel.offset_bottom = -30
	panel.alignment = BoxContainer.ALIGNMENT_BEGIN
	add_child(panel)

	var big := best >= 2
	var title := UIKit.label("%s!" % Equipment.tier_name(best).to_upper() if big else chest.name, 52 if big else 40,
		_tier_glow().lightened(0.2) if big else chest.color.lightened(0.3))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	title.add_theme_constant_override("outline_size", 10)
	panel.add_child(title)
	title.pivot_offset = Vector2(size.x / 2, 30)
	title.scale = Vector2(0.2, 0.2)
	create_tween().tween_property(title, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var holder := CenterContainer.new()
	var grid := GridContainer.new()
	grid.columns = mini(4, loot.size())
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	holder.add_child(grid)
	panel.add_child(holder)
	# Worst first, so the best piece lands last.
	var order := loot.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.tier < b.tier)
	for i in order.size():
		var cell: Control = make_tile.call(order[i])
		cell.modulate.a = 0.0
		grid.add_child(cell)
		var delay := 0.15 + i * 0.16
		var pt := create_tween()
		pt.tween_interval(delay)
		pt.tween_callback(func() -> void:
			cell.pivot_offset = cell.size / 2
			cell.scale = Vector2(0.3, 0.3)
			Sfx.play("pick")
			if order[i].tier >= Equipment.SHINY_TIER:
				rings.append({"r": 20.0, "a": 0.8, "color": Equipment.tier_color(order[i].tier), "w": 6.0,
					"at": cell.get_global_rect().get_center() - global_position}))
		pt.tween_property(cell, "modulate:a", 1.0, 0.15)
		pt.parallel().tween_property(cell, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if Profile.merges_ready() > 0:
		var hint := UIKit.label("You have gear ready to merge on the Hero screen.", 20, UIKit.GREEN.lightened(0.3), true)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		panel.add_child(hint)
	var ok_box := CenterContainer.new()
	var ok := UIKit.button("Nice!", UIKit.BLUE, 30, 84)
	ok.custom_minimum_size.x = 320
	ok.modulate.a = 0.0
	ok.pressed.connect(func() -> void: finished.emit())
	ok_box.add_child(ok)
	panel.add_child(ok_box)
	create_tween().tween_property(ok, "modulate:a", 1.0, 0.3).set_delay(0.3 + order.size() * 0.16)


func _spark(at: Vector2, velocity: Vector2, color: Color, radius: float, life: float, gravity := GRAVITY) -> void:
	particles.append({"p": at, "v": velocity, "c": color, "r": radius, "life": life, "max": life, "g": gravity})


func _process(delta: float) -> void:
	time += delta
	ray_spin += delta * (0.25 + 0.05 * best)
	shake = maxf(0.0, shake - delta * 40.0)
	for p in particles:
		p.v.y += p.g * delta
		p.v *= 1.0 - delta * 0.8
		p.p += p.v * delta
		p.life -= delta
	particles = particles.filter(func(p: Dictionary) -> bool: return p.life > 0.0)
	for r in rings:
		r.r += delta * (700.0 + best * 80.0)
		r.a -= delta * 1.1
	rings = rings.filter(func(r: Dictionary) -> bool: return r.a > 0.0)

	if state == "wait":
		_hint.position.y = size.y * 0.6 + sin(time * 5.0) * 8.0
		_hint.size.x = size.x
		# High tiers can't stay still: the chest rattles while you wait.
		if best >= Equipment.SHINY_TIER and taps > 0:
			shake = maxf(shake, 1.5 + best * 0.4)
	# A gentle shower of stars for Mythic and up.
	if state != "drop" and lid_open > 0.0 and best >= 4:
		_star_timer -= delta
		if _star_timer <= 0.0:
			_star_timer = 0.09 - 0.01 * (best - 4)
			var c := Color.from_hsv(randf(), 0.5, 1.0) if best >= 5 else _tier_glow().lightened(0.3)
			_spark(Vector2(randf() * size.x, -10), Vector2(randf_range(-30, 30), randf_range(80, 200)), c, randf_range(3, 6), 4.0, 0.0)
	queue_redraw()


func _draw() -> void:
	var shake_off := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.02, 0.08, 0.9))
	var c := _center() + shake_off + Vector2(0, drop_y)

	# Soft glow around the chest.
	var pulse := 1.0 + (0.15 * sin(time * 7.0) if best >= Equipment.SHINY_TIER else 0.0)
	if glow > 0.0:
		# Many faint discs stacked up read as one smooth glow.
		for i in 24:
			draw_circle(c, CHEST_SIZE * (0.35 + i * 0.075 * (0.6 + glow)) * pulse, Color(glow_color, 0.022 * glow))

	# Light rays.
	if rays > 0.0:
		var count := 8 + best * 2
		var length := (520.0 + best * 70.0) * rays
		for i in count:
			var a: float = ray_spin * (1 if i % 2 == 0 else -0.6) + TAU * i / count
			var w: float = (0.09 + 0.01 * best) * (1.0 if i % 2 == 0 else 0.6)
			var col := Color.from_hsv(fmod(i / float(count) + time * 0.2, 1.0), 0.55, 1.0) if best >= 5 else glow_color
			var pts := PackedVector2Array([c, c + Vector2.from_angle(a - w) * length, c + Vector2.from_angle(a + w) * length])
			var cols := PackedColorArray([Color(col, (0.3 + 0.05 * best) * rays), Color(col, 0.0), Color(col, 0.0)])
			draw_polygon(pts, cols)

	for r in rings:
		var at: Vector2 = r.get("at", c)
		draw_arc(at, r.r, 0, TAU, 64, Color(r.color, r.a), r.w * r.a + 2.0, true)

	_draw_chest(c)

	for p in particles:
		var fade: float = clampf(p.life / p.max * 2.0, 0.0, 1.0)
		draw_circle(p.p, p.r * (0.5 + 0.5 * fade), Color(p.c, p.c.a * fade))

	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(Color.WHITE.lerp(glow_color, 0.4), flash))


func _draw_chest(c: Vector2) -> void:
	var s := CHEST_SIZE
	var color: Color = chest.color
	var dark := color.darkened(0.5)
	var w := s * 0.86
	var body_h := s * 0.42
	var lid_h := s * 0.28
	# Scale around the chest's base so squishes look grounded.
	var base := c + Vector2(0, body_h * chest_scale.y * 0.5)
	draw_set_transform(base, 0.0, chest_scale)
	var top := -body_h

	# Light pouring out of the open chest.
	if lid_open > 0.0:
		var beam_h := s * (1.2 + best * 0.2) * lid_open
		var pts := PackedVector2Array([Vector2(-w * 0.42, top), Vector2(w * 0.42, top),
			Vector2(w * 0.75, top - beam_h), Vector2(-w * 0.75, top - beam_h)])
		var cols := PackedColorArray([Color(glow_color, 0.85), Color(glow_color, 0.85), Color(glow_color, 0.0), Color(glow_color, 0.0)])
		draw_polygon(pts, cols)

	# Legendary and up: the whole chest glows and its colour shifts as you tap.
	var aura := glow if best >= Equipment.SHINY_TIER and lid_open == 0.0 else 0.0
	if aura > 0.0:
		var pulse := 0.75 + 0.25 * sin(time * 9.0)
		for i in 6:
			var grow := 6.0 + i * 7.0
			draw_rect(Rect2(-w / 2 - grow, top - lid_h - grow, w + grow * 2, body_h + lid_h + grow * 2),
				Color(glow_color, 0.12 * aura * pulse), false, 8.0)
		color = color.lerp(glow_color, 0.35 * aura)
		dark = color.darkened(0.5)

	# Body.
	draw_rect(Rect2(-w / 2, top, w, body_h), color.darkened(0.15))
	draw_rect(Rect2(-w / 2, top, w, body_h), dark, false, 6.0)
	for bx in [-w * 0.3, w * 0.3]:
		draw_line(Vector2(bx, top), Vector2(bx, 0), dark, 8.0)

	# Light leaking through the seam as you tap.
	if lid_open == 0.0 and glow > 0.0:
		draw_line(Vector2(-w / 2, top), Vector2(w / 2, top), Color(glow_color, minf(1.0, glow * 2.2)), 6.0 + glow * 14.0)

	# Lid: lifts, tips back and flies up as it opens.
	var lid_off := Vector2(w * 0.08, -s * 0.55) * lid_open
	draw_set_transform(base + (lid_off + Vector2(-w / 2, top)) * chest_scale, -0.5 * lid_open, chest_scale)
	var lid := Rect2(0, -lid_h, w, lid_h)
	draw_rect(lid, color)
	draw_rect(lid, dark, false, 6.0)
	for bx in [w * 0.2, w * 0.8]:
		draw_line(Vector2(bx, -lid_h), Vector2(bx, 0), dark, 8.0)
	# Lock.
	var lock_col := Color(1, 0.88, 0.4).lerp(glow_color.lightened(0.4), minf(1.0, glow * 1.5))
	draw_rect(Rect2(w / 2 - 17, -14, 34, 40), lock_col)
	draw_rect(Rect2(w / 2 - 17, -14, 34, 40), dark, false, 4.0)
	draw_set_transform(Vector2.ZERO)
