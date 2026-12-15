class_name Scenery
extends RefCounted
## Draws the dusk landscape behind fights: a gradient sky with stars and a
## moon, drifting clouds, two rows of hills and a grassy ground. Used by the
## battle track and the hero stage on the menu, so both look like one world.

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
## `time` drives the clouds and twinkling, `boss` turns the sky red.
static func draw(ci: CanvasItem, rect: Rect2, ground: float, time: float, boss := false) -> void:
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
		var cx := x0 + fposmod(w * (0.2 + i * 0.37) - time * (8.0 + i * 4.0), span) - 150.0
		var cy := top + sky_h * (0.3 + i * 0.13)
		# Solid colours, so overlapping puffs don't make dark patches.
		var shade := sky_top.lerp(sky_low, (cy - top) / sky_h).lerp(Color(1, 0.9, 1), 0.14 + i * 0.03)
		_cloud(ci, Vector2(cx, cy), 0.7 + i * 0.2, shade)

	# Two rows of rolling hills.
	_hills(ci, x0, w, ground, sky_h * 0.32, 0.011, 1.3, HILLS_FAR.lerp(sky_low, 0.25))
	_hills(ci, x0, w, ground, sky_h * 0.18, 0.017, 4.1, HILLS_NEAR)

	# Ground: grass on top, then earth fading into the backdrop below.
	var grass_h := 22.0
	ci.draw_rect(Rect2(x0, ground, w, grass_h), GRASS)
	ci.draw_rect(Rect2(x0, ground, w, 5), GRASS_LIGHT)
	var x := x0 + 6.0
	while x < x0 + w:
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x, ground + 1), Vector2(x + 5, ground - 7), Vector2(x + 9, ground + 1)]), GRASS)
		x += 23.0 + fmod(x * 7.3, 11.0)
	var earth := minf(bottom - ground - grass_h, 70.0)
	if earth > 0:
		gradient(ci, Rect2(x0, ground + grass_h, w, earth), DIRT_TOP, DIRT_LOW)
		# A few pebbles in the earth.
		rng.seed = 3
		for i in int(w / 60):
			var p := Vector2(x0 + rng.randf() * w, ground + grass_h + 8 + rng.randf() * (earth - 16))
			ci.draw_circle(p, 2.0 + rng.randf() * 3.0, Color(1, 1, 1, 0.06))


## A vertical two-colour gradient.
static func gradient(ci: CanvasItem, r: Rect2, from: Color, to: Color) -> void:
	if r.size.y <= 0:
		return
	ci.draw_polygon(
		PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([from, from, to, to]))


static func _hills(ci: CanvasItem, x0: float, w: float, base: float, height: float, freq: float, phase: float, color: Color) -> void:
	var points := PackedVector2Array([Vector2(x0, base + 1)])
	var x := 0.0
	while x <= w + 8:
		var y := base - height * (0.55 + 0.3 * sin(x * freq + phase) + 0.15 * sin(x * freq * 2.7 + phase * 2.0))
		points.append(Vector2(x0 + x, y))
		x += 8.0
	points.append(Vector2(x0 + w + 8, base + 1))
	ci.draw_colored_polygon(points, color)


static func _cloud(ci: CanvasItem, at: Vector2, s: float, color: Color) -> void:
	for blob in [Vector3(-34, 4, 20), Vector3(-12, -6, 26), Vector3(16, -2, 24), Vector3(38, 6, 16)]:
		ci.draw_circle(at + Vector2(blob.x, blob.y) * s, blob.z * s, color)
