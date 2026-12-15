class_name Fighter
extends Node2D
## A character standing on the track: the player or an enemy.
## Drawn with simple shapes and text so we can swap in art later.

## Emitted the moment hp reaches 0.
signal defeated
## Emitted once the defeat animation is over.
signal died

const BODY_SIZE := Vector2(56, 72)

var display_name := "???"
var max_hp := 1
var hp := 1
var body_color := Color.WHITE
var is_player := false
var is_boss := false
## Damage this fighter deals when it attacks. Only used by enemies.
var attack := 0
## Enemies attack when the countdown reaches 0, then it resets to `cooldown`.
var cooldown := 3
var countdown := 3
## Blocks damage before HP does.
var shield := 0
## Burning enemies take `burn_damage` every time enemies act, for `burn_turns`.
var burn_damage := 0
var burn_turns := 0
## Poison stacks: each new dose adds to the damage per turn.
var poison_damage := 0
var poison_turns := 0


func setup(p_name: String, p_hp: int, p_color: Color, p_is_player := false) -> Fighter:
	display_name = p_name
	max_hp = p_hp
	hp = p_hp
	body_color = p_color
	is_player = p_is_player
	return self


func is_alive() -> bool:
	return hp > 0


## Lowers shield and then hp, shows a floating number and emits `died` at
## 0 hp. Returns the hp actually lost.
func take_damage(amount: int, color := Color(1, 0.85, 0.2), big := false) -> int:
	if not is_alive() or amount <= 0:
		return 0
	var blocked := mini(shield, amount)
	shield -= blocked
	var lost := mini(hp, amount - blocked)
	hp -= lost
	if blocked > 0 and lost == 0:
		float_text("block", Color(0.7, 0.8, 0.95))
	else:
		float_text("-%d" % amount, color, big)
	queue_redraw()
	var flash := create_tween()
	flash.tween_property(self, "modulate", Color(1, 0.4, 0.4), 0.08)
	flash.tween_property(self, "modulate", Color.WHITE, 0.12)
	if hp == 0:
		defeated.emit()
		flash.tween_property(self, "modulate:a", 0.0, 0.3)
		flash.tween_callback(func() -> void: died.emit())
	return lost


func heal(amount: int) -> void:
	amount = mini(amount, max_hp - hp)
	if amount <= 0 or not is_alive():
		return
	hp += amount
	float_text("+%d" % amount, Color(0.4, 1, 0.5))
	queue_redraw()


func add_shield(amount: int) -> void:
	if amount <= 0:
		return
	shield += amount
	float_text("+%d shield" % amount, Color(0.7, 0.8, 0.95))
	queue_redraw()


func ignite(damage: int, turns := 3) -> void:
	burn_damage = maxi(burn_damage, damage)
	burn_turns = maxi(burn_turns, turns)
	queue_redraw()


func poison(damage: int, turns: int) -> void:
	poison_damage += damage
	poison_turns = maxi(poison_turns, turns)
	queue_redraw()


## Pushes the next attack back.
func freeze(turns: int) -> void:
	countdown += turns
	float_text("frozen", Color(0.6, 0.9, 1))
	modulate = Color(0.6, 0.85, 1)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.8)
	queue_redraw()


## Where effects should aim, in global coordinates.
func center() -> Vector2:
	return global_position + Vector2(0, -BODY_SIZE.y * 0.5 * scale.y)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	# Body stands on the track line at y = 0.
	var body := Rect2(Vector2(-BODY_SIZE.x / 2, -BODY_SIZE.y), BODY_SIZE)
	draw_rect(body, body_color)
	draw_rect(body, body_color.darkened(0.5), false, 2.0)
	if is_boss:
		# A little crown so bosses stand out.
		var top := -BODY_SIZE.y
		draw_colored_polygon(PackedVector2Array([
			Vector2(-18, top), Vector2(-18, top - 12), Vector2(-9, top - 5), Vector2(0, top - 14),
			Vector2(9, top - 5), Vector2(18, top - 12), Vector2(18, top)]), Color(1, 0.8, 0.2))
	# Eyes look right for the player and left for enemies.
	var look := 6.0 if is_player else -6.0
	for ex in [-10.0, 10.0]:
		draw_circle(Vector2(ex + look, -BODY_SIZE.y + 22), 5.0, Color.WHITE)
		draw_circle(Vector2(ex + look * 1.4, -BODY_SIZE.y + 22), 2.5, Color.BLACK)
	if burn_turns > 0:
		for fx in [-14.0, 0.0, 14.0]:
			draw_colored_polygon(PackedVector2Array([Vector2(fx - 5, -4), Vector2(fx, -20), Vector2(fx + 5, -4)]), Color(1, 0.55, 0.1, 0.9))
	if poison_turns > 0:
		for px in [-16.0, 16.0]:
			draw_circle(Vector2(px, -BODY_SIZE.y * 0.45), 5.0, Color(0.5, 0.95, 0.3, 0.85))
	# HP bar and name above the body.
	var bar := Rect2(Vector2(-BODY_SIZE.x / 2 - 4, -BODY_SIZE.y - 24), Vector2(BODY_SIZE.x + 8, 8))
	draw_rect(bar, Color(0.15, 0.15, 0.15))
	var filled := bar
	filled.size.x *= float(hp) / float(max_hp)
	draw_rect(filled, Color(0.3, 0.85, 0.35) if is_player else Color(0.9, 0.25, 0.25))
	if shield > 0:
		var shield_bar := bar
		shield_bar.position.y -= 5
		shield_bar.size.y = 4
		shield_bar.size.x *= minf(1.0, float(shield) / float(max_hp))
		draw_rect(shield_bar, Color(0.75, 0.85, 1.0))
	var hp_text := "%d" % hp
	if shield > 0:
		hp_text += " +%d" % shield
	draw_string(font, Vector2(-60, -BODY_SIZE.y - 30), hp_text, HORIZONTAL_ALIGNMENT_CENTER, 120, 12, Color(1, 1, 1, 0.85))
	draw_string(font, Vector2(-60, -BODY_SIZE.y - 46), display_name, HORIZONTAL_ALIGNMENT_CENTER, 120, 15)
	if not is_player:
		# Countdown to this enemy's next attack, under its feet.
		var danger := countdown <= 1
		var center := Vector2(0, 18)
		draw_circle(center, 11, Color(0.85, 0.2, 0.2) if danger else Color(0.2, 0.2, 0.25))
		draw_string(font, center + Vector2(-20, 5), str(countdown), HORIZONTAL_ALIGNMENT_CENTER, 40, 14)
		draw_string(font, Vector2(-60, 46), "ATK %d" % attack, HORIZONTAL_ALIGNMENT_CENTER, 120, 10, Color(1, 0.6, 0.5))


## A number or word that floats up and fades out.
func float_text(text: String, color: Color, big := false) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 30 if big else 22)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 5)
	label.position = Vector2((-40 + randf_range(-10, 10)) / scale.x, -BODY_SIZE.y - 70)
	label.size = Vector2(80, 30)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.scale = Vector2.ONE / scale
	add_child(label)
	var t := label.create_tween()
	t.set_parallel(true)
	t.tween_property(label, "position:y", label.position.y - 40, 0.7)
	t.tween_property(label, "modulate:a", 0.0, 0.7).set_delay(0.2)
	t.chain().tween_callback(label.queue_free)
