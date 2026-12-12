class_name Fighter
extends Node2D
## A character standing on the track: the player or an enemy.
## Drawn with simple shapes and text so we can swap in art later.

signal died

const BODY_SIZE := Vector2(56, 72)

var display_name := "???"
var max_hp := 1
var hp := 1
var body_color := Color.WHITE
var is_player := false
## Damage this fighter deals when it attacks. Only used by enemies for now.
var attack := 0


func setup(p_name: String, p_hp: int, p_color: Color, p_is_player := false) -> Fighter:
	display_name = p_name
	max_hp = p_hp
	hp = p_hp
	body_color = p_color
	is_player = p_is_player
	return self


func is_alive() -> bool:
	return hp > 0


## Lowers hp, shows a floating damage number and emits `died` at 0 hp.
func take_damage(amount: int) -> void:
	if not is_alive():
		return
	hp = max(hp - amount, 0)
	_show_damage(amount)
	queue_redraw()
	var flash := create_tween()
	flash.tween_property(self, "modulate", Color(1, 0.4, 0.4), 0.08)
	flash.tween_property(self, "modulate", Color.WHITE, 0.12)
	if hp == 0:
		flash.tween_property(self, "modulate:a", 0.0, 0.3)
		flash.tween_callback(func() -> void: died.emit())


func _draw() -> void:
	var font := ThemeDB.fallback_font
	# Body stands on the track line at y = 0.
	var body := Rect2(Vector2(-BODY_SIZE.x / 2, -BODY_SIZE.y), BODY_SIZE)
	draw_rect(body, body_color)
	draw_rect(body, body_color.darkened(0.5), false, 2.0)
	# Eyes look right for the player and left for enemies.
	var look := 6.0 if is_player else -6.0
	for ex in [-10.0, 10.0]:
		draw_circle(Vector2(ex + look, -BODY_SIZE.y + 22), 5.0, Color.WHITE)
		draw_circle(Vector2(ex + look * 1.4, -BODY_SIZE.y + 22), 2.5, Color.BLACK)
	# Name above the body.
	var name_y := -BODY_SIZE.y - 44
	draw_string(font, Vector2(-60, name_y), display_name, HORIZONTAL_ALIGNMENT_CENTER, 120, 18)
	# HP bar between the name and the body.
	var bar := Rect2(Vector2(-BODY_SIZE.x / 2, -BODY_SIZE.y - 20), Vector2(BODY_SIZE.x, 8))
	draw_rect(bar, Color(0.15, 0.15, 0.15))
	var filled := bar
	filled.size.x *= float(hp) / float(max_hp)
	draw_rect(filled, Color(0.3, 0.85, 0.35) if is_player else Color(0.9, 0.25, 0.25))
	draw_string(font, Vector2(-60, -BODY_SIZE.y - 24), "%d / %d" % [hp, max_hp], HORIZONTAL_ALIGNMENT_CENTER, 120, 12, Color(1, 1, 1, 0.8))
	if attack > 0:
		draw_string(font, Vector2(-60, 22), "ATK %d" % attack, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, Color(1, 0.6, 0.5))


func _show_damage(amount: int) -> void:
	var label := Label.new()
	label.text = "-%d" % amount
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", Color(1, 0.85, 0.2))
	label.position = Vector2(-12, -BODY_SIZE.y - 90)
	add_child(label)
	var t := label.create_tween()
	t.set_parallel(true)
	t.tween_property(label, "position:y", label.position.y - 40, 0.6)
	t.tween_property(label, "modulate:a", 0.0, 0.6)
	t.chain().tween_callback(label.queue_free)
