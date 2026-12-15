class_name Fx
extends Node2D
## Simple shape-and-tween visual effects for weapons: bolts, meteors,
## beams, projectiles and rings. Everything fades out and frees itself.


## A jagged lightning line between two points.
func bolt(from: Vector2, to: Vector2, color: Color, width := 6.0) -> void:
	Sfx.play("zap")
	var line := Line2D.new()
	line.width = width
	line.default_color = color
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	var steps := 7
	for i in steps + 1:
		var p := from.lerp(to, float(i) / steps)
		if i > 0 and i < steps:
			p += Vector2(randf_range(-18, 18), randf_range(-6, 6))
		line.add_point(to_local(p))
	add_child(line)
	var glow := line.duplicate() as Line2D
	glow.width = width * 3
	glow.default_color = Color(color, 0.3)
	add_child(glow)
	for node: Line2D in [line, glow]:
		var t := node.create_tween()
		t.tween_property(node, "modulate:a", 0.0, 0.3)
		t.tween_callback(node.queue_free)


## A bolt from the top of the screen down onto `to`.
func sky_bolt(to: Vector2, color: Color) -> void:
	bolt(Vector2(to.x + randf_range(-40, 40), 0), to, color, 7.0)
	ring(to, color, 50)


## An expanding circle that fades out.
func ring(at: Vector2, color: Color, radius := 60.0, filled := true) -> void:
	var node := Node2D.new()
	node.position = to_local(at)
	node.draw.connect(func() -> void:
		if filled:
			node.draw_circle(Vector2.ZERO, radius, Color(color, 0.45))
		node.draw_arc(Vector2.ZERO, radius, 0, TAU, 32, color, 4.0))
	node.scale = Vector2(0.2, 0.2)
	add_child(node)
	var t := node.create_tween().set_parallel(true)
	t.tween_property(node, "scale", Vector2.ONE, 0.25).set_ease(Tween.EASE_OUT)
	t.tween_property(node, "modulate:a", 0.0, 0.4)
	t.chain().tween_callback(node.queue_free)


## A ball flying from `from` to `to`. Await it to wait for the impact.
func projectile(from: Vector2, to: Vector2, color: Color, radius := 8.0, time := 0.2, spin := false) -> void:
	Sfx.play("throw", -4.0)
	var node := Node2D.new()
	node.position = to_local(from)
	node.draw.connect(func() -> void:
		if spin:
			node.draw_rect(Rect2(-radius, -radius / 3, radius * 2, radius * 2 / 3), color)
			node.draw_rect(Rect2(-radius / 3, -radius, radius * 2 / 3, radius * 2), color)
		else:
			node.draw_circle(Vector2.ZERO, radius * 1.8, Color(color, 0.3))
			node.draw_circle(Vector2.ZERO, radius, color))
	add_child(node)
	var t := node.create_tween().set_parallel(true)
	t.tween_property(node, "position", to_local(to), time)
	if spin:
		t.tween_property(node, "rotation", TAU * 2, time)
	t.chain().tween_callback(node.queue_free)
	await t.finished


## A big burning rock falling from the sky.
func meteor(to: Vector2, color: Color) -> void:
	var from := to + Vector2(-260, -to.y - 60)
	await projectile(from, to, color, 26.0, 0.35)
	Sfx.play("boom")
	ring(to, color, 120)
	ring(to, Color(1, 0.9, 0.5), 60)


## A wide horizontal beam from the player across the screen.
func beam(from: Vector2, color: Color, height := 26.0) -> void:
	Sfx.play("beam")
	var rect := ColorRect.new()
	rect.color = color
	rect.position = to_local(from) - Vector2(0, height / 2)
	rect.size = Vector2(get_viewport_rect().size.x - from.x, height)
	add_child(rect)
	var core := ColorRect.new()
	core.color = Color.WHITE
	core.position = Vector2(0, height * 0.35)
	core.size = Vector2(rect.size.x, height * 0.3)
	rect.add_child(core)
	var t := rect.create_tween()
	t.tween_property(rect, "scale:y", 0.1, 0.35).set_delay(0.1)
	t.parallel().tween_property(rect, "modulate:a", 0.0, 0.35).set_delay(0.1)
	t.tween_callback(rect.queue_free)


## Tints the whole battle area for a moment.
func flash(color: Color) -> void:
	var rect := ColorRect.new()
	rect.color = Color(color, 0.35)
	rect.size = get_viewport_rect().size
	rect.position = to_local(Vector2.ZERO)
	add_child(rect)
	var t := rect.create_tween()
	t.tween_property(rect, "modulate:a", 0.0, 0.35)
	t.tween_callback(rect.queue_free)


## A dark swirl that pulls in, for the black hole.
func vortex(at: Vector2, color: Color) -> void:
	Sfx.play("vortex")
	var node := Node2D.new()
	node.position = to_local(at)
	node.draw.connect(func() -> void:
		node.draw_circle(Vector2.ZERO, 70, Color(0.05, 0, 0.1, 0.8))
		for i in 3:
			node.draw_arc(Vector2.ZERO, 40 + i * 18, i, i + 4.0, 24, color, 5.0))
	add_child(node)
	var t := node.create_tween().set_parallel(true)
	t.tween_property(node, "rotation", TAU, 0.6)
	t.tween_property(node, "scale", Vector2(0.1, 0.1), 0.6).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(node.queue_free)
