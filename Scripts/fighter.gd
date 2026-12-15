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
## Equipped gear, slot -> item id. Drawn on the player.
var gear := {}
## Off on the menu screens, where only the character is shown.
var show_bars := true
## Off for gear icons, which draw only the gear.
var show_body := true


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
	if not show_body:
		_draw_gear_body()
		_draw_gear_top()
		return
	draw_rect(body, body_color)
	draw_rect(body, body_color.darkened(0.5), false, 2.0)
	_draw_gear_body()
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
	_draw_gear_top()
	if not show_bars:
		return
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


# --- Gear -----------------------------------------------------------------

func _item(slot: String) -> Dictionary:
	var id: String = gear.get(slot, "")
	return Equipment.ITEMS[id] if Equipment.ITEMS.has(id) else {}


## Armor and charm sit on the body, under the eyes.
func _draw_gear_body() -> void:
	var w := BODY_SIZE.x / 2
	var armor := _item("armor")
	if not armor.is_empty():
		var c: Color = armor.color
		draw_rect(Rect2(-w - 3, -40, BODY_SIZE.x + 6, 34), c)
		draw_rect(Rect2(-w - 3, -40, BODY_SIZE.x + 6, 34), c.darkened(0.45), false, 2.0)
		draw_rect(Rect2(-w - 3, -14, BODY_SIZE.x + 6, 5), c.darkened(0.35))
		if gear.armor == "shadow_cloak":
			draw_line(Vector2(0, -40), Vector2(0, -14), c.lightened(0.25), 2.0)
		if gear.armor in ["knight_plate", "chainmail"]:
			for x in [-14.0, 0.0, 14.0]:
				draw_line(Vector2(x, -38), Vector2(x, -16), c.lightened(0.3), 1.5)
	var boots := _item("boots")
	if not boots.is_empty():
		var c: Color = boots.color
		for x in [-w - 3, w - 21]:
			draw_rect(Rect2(x, -13, 24, 13), c)
			draw_rect(Rect2(x, -13, 24, 13), c.darkened(0.45), false, 2.0)
			draw_rect(Rect2(x, -13, 24, 4), c.lightened(0.2))
	var charm := _item("charm")
	if not charm.is_empty():
		var at := Vector2(0, -32)
		draw_line(Vector2(-10, -42), at, Color(1, 0.9, 0.5), 1.5)
		draw_line(Vector2(10, -42), at, Color(1, 0.9, 0.5), 1.5)
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -6), at + Vector2(6, 0), at + Vector2(0, 6), at + Vector2(-6, 0)]), charm.color)


## Helmet, weapon and pet go over everything else.
func _draw_gear_top() -> void:
	var top := -BODY_SIZE.y
	var w := BODY_SIZE.x / 2
	var helmet := _item("helmet")
	if not helmet.is_empty():
		var c: Color = helmet.color
		match gear.helmet:
			"wizard_hat":
				draw_colored_polygon(PackedVector2Array([Vector2(-w - 8, top + 4), Vector2(6, top - 22), Vector2(w + 8, top + 4)]), c)
				draw_circle(Vector2(6, top - 22), 4, Color(1, 0.9, 0.3))
			"crown":
				draw_colored_polygon(PackedVector2Array([
					Vector2(-20, top + 2), Vector2(-20, top - 12), Vector2(-10, top - 4), Vector2(0, top - 15),
					Vector2(10, top - 4), Vector2(20, top - 12), Vector2(20, top + 2)]), c)
				draw_circle(Vector2(0, top - 3), 3, Color(0.9, 0.15, 0.25))
			_:
				draw_rect(Rect2(-w - 3, top - 8, BODY_SIZE.x + 6, 18), c)
				draw_rect(Rect2(-w - 3, top - 8, BODY_SIZE.x + 6, 18), c.darkened(0.45), false, 2.0)
				if gear.helmet == "iron_helm":
					draw_line(Vector2(0, top - 8), Vector2(0, top + 10), c.darkened(0.4), 3.0)
	var weapon := _item("weapon")
	if not weapon.is_empty():
		var c: Color = weapon.color
		var hand := Vector2(w + 6, -26)
		var id: String = gear.weapon
		if id == "magic_staff":
			draw_line(hand + Vector2(0, 20), hand + Vector2(0, -58), Color(0.5, 0.35, 0.2), 4.0)
			draw_circle(hand + Vector2(0, -62), 8, c)
			draw_circle(hand + Vector2(0, -62), 4, c.lightened(0.5))
		elif id == "battle_axe":
			draw_line(hand + Vector2(0, 12), hand + Vector2(0, -50), Color(0.45, 0.3, 0.18), 4.0)
			draw_colored_polygon(PackedVector2Array([hand + Vector2(2, -50), hand + Vector2(20, -60), hand + Vector2(20, -30), hand + Vector2(2, -38)]), c)
		else:
			var length := 56.0 if id in ["dragon_slayer", "flame_blade"] else 46.0
			draw_colored_polygon(PackedVector2Array([hand + Vector2(-3, -6), hand + Vector2(-3, -length), hand + Vector2(0, -length - 7), hand + Vector2(3, -length), hand + Vector2(3, -6)]), c)
			draw_line(hand + Vector2(-9, -6), hand + Vector2(9, -6), c.darkened(0.4), 4.0)
			draw_line(hand + Vector2(0, -6), hand + Vector2(0, 4), Color(0.4, 0.26, 0.15), 4.0)
	var pet := _item("pet")
	if not pet.is_empty():
		_draw_pet(gear.pet, pet.color, Vector2(-w - 30, 0))


## A small creature standing behind the player.
func _draw_pet(id: String, c: Color, feet: Vector2) -> void:
	var body := Rect2(feet + Vector2(-14, -22), Vector2(28, 20))
	if id == "baby_dragon":
		draw_colored_polygon(PackedVector2Array([feet + Vector2(-4, -20), feet + Vector2(-22, -38), feet + Vector2(4, -26)]), c.darkened(0.25))
	if id == "turtle":
		draw_circle(feet + Vector2(0, -10), 14, c.darkened(0.3))
		draw_circle(feet + Vector2(14, -10), 6, c)
		draw_circle(feet + Vector2(16, -12), 1.8, Color.BLACK)
		return
	draw_rect(body, c)
	var head := feet + Vector2(12, -26)
	draw_circle(head, 10, c)
	if id in ["puppy", "fox"]:
		draw_colored_polygon(PackedVector2Array([head + Vector2(-8, -4), head + Vector2(-4, -16), head + Vector2(0, -6)]), c.darkened(0.3))
		draw_colored_polygon(PackedVector2Array([head + Vector2(2, -6), head + Vector2(7, -16), head + Vector2(9, -3)]), c.darkened(0.3))
	if id == "owl":
		draw_circle(head + Vector2(-3, 0), 4, Color.WHITE)
		draw_circle(head + Vector2(5, 0), 4, Color.WHITE)
		draw_circle(head + Vector2(-3, 0), 2, Color.BLACK)
		draw_circle(head + Vector2(5, 0), 2, Color.BLACK)
		return
	draw_circle(head + Vector2(4, -2), 2.2, Color.BLACK)
	if id == "fox" or id == "baby_dragon":
		draw_line(feet + Vector2(-14, -12), feet + Vector2(-24, -22), c, 5.0)


## Where a slot's gear sits, relative to the feet, before scaling. Used
## to centre gear icons.
static func gear_anchor(slot: String) -> Vector2:
	match slot:
		"weapon":
			return Vector2(BODY_SIZE.x / 2 + 6, -50)
		"helmet":
			return Vector2(0, -BODY_SIZE.y - 2)
		"armor":
			return Vector2(0, -23)
		"boots":
			return Vector2(0, -7)
		"charm":
			return Vector2(0, -34)
		"pet":
			return Vector2(-BODY_SIZE.x / 2 - 30, -16)
	return Vector2.ZERO


## Where the pet's attacks start from, in global coordinates.
func pet_center() -> Vector2:
	return global_position + Vector2(-BODY_SIZE.x / 2 - 30, -16) * scale
