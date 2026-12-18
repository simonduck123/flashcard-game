class_name Scenery
extends RefCounted
## Draws the dusk landscape behind fights: a gradient sky with stars and a
## moon, drifting clouds, two rows of hills and a grassy ground. Used by the
## battle track and the hero stage on the menu, so both look like one world.
##
## `scroll` is how far along the road the view is, in pixels. The ground
## and what stands on it move at full speed, the hills slower and the
## clouds slowest, so the world has depth as the hero runs. The sky, stars
## and moon are too far away to move.

const SKY_TOP := Color(0.13, 0.1, 0.34)
const SKY_LOW := Color(0.55, 0.33, 0.62)
const BOSS_TOP := Color(0.22, 0.06, 0.16)
const BOSS_LOW := Color(0.78, 0.3, 0.3)
const HILLS_FAR := Color(0.33, 0.24, 0.52)
const HILLS_NEAR := Color(0.24, 0.18, 0.42)
const GRASS := Color(0.32, 0.68, 0.38)
const GRASS_LIGHT := Color(0.52, 0.85, 0.48)
const DIRT_TOP := Color(0.36, 0.24, 0.32)
const DIRT_LOW := Color(0.2, 0.15, 0.36)


## Fills `rect` with the scene. `ground` is the y of the ground line,
## `time` drives the clouds and twinkling, `boss` turns the sky red,
## `scroll` moves the landscape (see above).
static func draw(ci: CanvasItem, rect: Rect2, ground: float, time: float, boss := false, scroll := 0.0) -> void:
	var x0 := rect.position.x
	var w := rect.size.x
	var top := rect.position.y
	var bottom := rect.end.y
	var sky_top := BOSS_TOP if boss else SKY_TOP
	var sky_low := BOSS_LOW if boss else SKY_LOW
	gradient(ci, Rect2(x0, top, w, ground - top), sky_top, sky_low)

	# Stars, placed the same way every frame so they only twinkle.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var sky_h := ground - top
	for i in 40:
		var p := Vector2(x0 + rng.randf() * w, top + rng.randf() * sky_h * 0.6)
		var a := 0.35 + 0.35 * sin(time * (1.5 + rng.randf() * 2.0) + i)
		ci.draw_circle(p, 1.0 + rng.randf() * 1.6, Color(1, 1, 1, a))

	# Moon with a soft glow.
	var moon := Vector2(x0 + w * 0.64, top + sky_h * 0.42)
	var moon_r := clampf(sky_h * 0.07, 14, 34)
	for g in 4:
		ci.draw_circle(moon, moon_r * (1.6 + g * 0.6), Color(1, 0.9, 0.85, 0.05))
	ci.draw_circle(moon, moon_r, Color(1, 0.94, 0.82) if not boss else Color(1, 0.7, 0.5))
	ci.draw_circle(moon + Vector2(-moon_r * 0.3, -moon_r * 0.2), moon_r * 0.22, Color(0.9, 0.82, 0.72, 0.7))
	ci.draw_circle(moon + Vector2(moon_r * 0.35, moon_r * 0.3), moon_r * 0.14, Color(0.9, 0.82, 0.72, 0.7))

	# Clouds drift slowly to the left and wrap around.
	for i in 3:
		var span := w + 300.0
		var cx := x0 + fposmod(w * (0.2 + i * 0.37) - time * (8.0 + i * 4.0) - scroll * 0.08, span) - 150.0
		var cy := top + sky_h * (0.3 + i * 0.13)
		# Solid colours, so overlapping puffs don't make dark patches.
		var shade := sky_top.lerp(sky_low, (cy - top) / sky_h).lerp(Color(1, 0.9, 1), 0.14 + i * 0.03)
		_cloud(ci, Vector2(cx, cy), 0.7 + i * 0.2, shade)

	# Two rows of rolling hills.
	_hills(ci, x0, w, ground, sky_h * 0.32, 0.011, 1.3, HILLS_FAR.lerp(sky_low, 0.25), scroll * 0.2)
	_trees(ci, x0, w, ground - sky_h * 0.08, sky_h, scroll * 0.45, HILLS_NEAR.darkened(0.15))
	_hills(ci, x0, w, ground, sky_h * 0.18, 0.017, 4.1, HILLS_NEAR, scroll * 0.45)
	_roadside(ci, x0, w, ground, scroll)

	# Ground: grass on top, then earth fading into the backdrop below.
	var grass_h := 22.0
	ci.draw_rect(Rect2(x0, ground, w, grass_h), GRASS)
	ci.draw_rect(Rect2(x0, ground, w, 5), GRASS_LIGHT)
	# Grass tufts every 24 px of road, each with its own small jitter.
	var first := floori(scroll / 24.0)
	for i in range(first, first + int(w / 24.0) + 2):
		var x := x0 + i * 24.0 - scroll + _hash(i) * 10.0
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x, ground + 1), Vector2(x + 5, ground - 7), Vector2(x + 9, ground + 1)]), GRASS)
	var earth := minf(bottom - ground - grass_h, 70.0)
	if earth > 0:
		gradient(ci, Rect2(x0, ground + grass_h, w, earth), DIRT_TOP, DIRT_LOW)
		# A few pebbles in the earth, one per 60 px of road.
		var cell := floori(scroll / 60.0)
		for i in range(cell, cell + int(w / 60.0) + 2):
			var p := Vector2(x0 + (i + _hash(i * 3 + 1)) * 60.0 - scroll, ground + grass_h + 8 + _hash(i * 3 + 2) * (earth - 16))
			ci.draw_circle(p, 2.0 + _hash(i * 3 + 3) * 3.0, Color(1, 1, 1, 0.06))


## A vertical two-colour gradient.
static func gradient(ci: CanvasItem, r: Rect2, from: Color, to: Color) -> void:
	if r.size.y <= 0:
		return
	ci.draw_polygon(
		PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([from, from, to, to]))


## A steady pseudo-random number in [0, 1) for `i`, so things placed along
## the road look the same every time they scroll by.
static func _hash(i: int) -> float:
	return fposmod(sin(i * 12.9898) * 43758.5453, 1.0)


static func _hills(ci: CanvasItem, x0: float, w: float, base: float, height: float, freq: float, phase: float, color: Color, scroll := 0.0) -> void:
	var points := PackedVector2Array([Vector2(x0, base + 1)])
	var x := 0.0
	while x <= w + 8:
		var u := x + scroll
		var y := base - height * (0.55 + 0.3 * sin(u * freq + phase) + 0.15 * sin(u * freq * 2.7 + phase * 2.0))
		points.append(Vector2(x0 + x, y))
		x += 8.0
	points.append(Vector2(x0 + w + 8, base + 1))
	ci.draw_colored_polygon(points, color)


static func _cloud(ci: CanvasItem, at: Vector2, s: float, color: Color) -> void:
	for blob in [Vector3(-34, 4, 20), Vector3(-12, -6, 26), Vector3(16, -2, 24), Vector3(38, 6, 16)]:
		ci.draw_circle(at + Vector2(blob.x, blob.y) * s, blob.z * s, color)


## Pine trees on the near hills, one every ~140 px, some gaps.
static func _trees(ci: CanvasItem, x0: float, w: float, base: float, sky_h: float, scroll: float, color: Color) -> void:
	var step := 140.0
	var first := floori(scroll / step)
	for i in range(first, first + int(w / step) + 2):
		if _hash(i * 7 + 5) < 0.35:
			continue
		var x := x0 + (i + _hash(i * 7) * 0.6) * step - scroll
		var h := sky_h * (0.16 + _hash(i * 7 + 1) * 0.1)
		ci.draw_rect(Rect2(x - 2, base - h * 0.25, 4, h * 0.3), color)
		for layer in 3:
			var lw := h * (0.34 - layer * 0.08)
			var ly := base - h * (0.2 + layer * 0.25)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x - lw, ly), Vector2(x, ly - h * 0.4), Vector2(x + lw, ly)]), color)


## Bushes, rocks and flowers standing on the road edge. They move at full
## speed with the ground, which is what makes the run feel like running.
static func _roadside(ci: CanvasItem, x0: float, w: float, ground: float, scroll: float) -> void:
	var step := 110.0
	var first := floori(scroll / step)
	for i in range(first, first + int(w / step) + 3):
		var roll := _hash(i * 5 + 11)
		var x := x0 + (i + _hash(i * 5 + 12) * 0.7) * step - scroll
		if roll < 0.35:
			# A round bush.
			var s := 0.8 + _hash(i * 5 + 13) * 0.6
			var dark := GRASS.darkened(0.35)
			ci.draw_circle(Vector2(x - 12 * s, ground - 6 * s), 12 * s, dark)
			ci.draw_circle(Vector2(x + 10 * s, ground - 7 * s), 13 * s, dark)
			ci.draw_circle(Vector2(x, ground - 13 * s), 15 * s, GRASS.darkened(0.2))
			ci.draw_circle(Vector2(x - 4 * s, ground - 18 * s), 6 * s, GRASS_LIGHT.darkened(0.1))
		elif roll < 0.55:
			# A grey rock.
			var s := 0.7 + _hash(i * 5 + 14) * 0.7
			ci.draw_colored_polygon(PackedVector2Array([
				Vector2(x - 16 * s, ground + 2), Vector2(x - 11 * s, ground - 10 * s), Vector2(x - 2 * s, ground - 15 * s),
				Vector2(x + 12 * s, ground - 9 * s), Vector2(x + 16 * s, ground + 2)]), Color(0.42, 0.38, 0.5))
			ci.draw_colored_polygon(PackedVector2Array([
				Vector2(x - 9 * s, ground - 9 * s), Vector2(x - 2 * s, ground - 13 * s), Vector2(x + 4 * s, ground - 10 * s)]), Color(0.58, 0.54, 0.66))
		elif roll < 0.8:
			# A couple of flowers.
			for f in 2:
				var fx := x + f * 12.0
				var petal: Color = [Color(1, 0.85, 0.35), Color(1, 0.55, 0.7), Color(0.75, 0.7, 1)][int(_hash(i * 5 + f) * 3.0)]
				ci.draw_line(Vector2(fx, ground + 1), Vector2(fx, ground - 12 - f * 3), GRASS.darkened(0.2), 2.0)
				ci.draw_circle(Vector2(fx, ground - 13 - f * 3), 4.0, petal)
				ci.draw_circle(Vector2(fx, ground - 13 - f * 3), 1.6, Color(1, 1, 0.85))
