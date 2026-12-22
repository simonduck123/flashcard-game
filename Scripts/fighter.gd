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
## An enemy's light hit. Its next move (see GameData.ATTACKS) multiplies it.
var attack := 0
## How often this enemy picks each move, e.g. {"light": 4, "heavy": 2}.
var moves := {"light": 1}
## The move it is winding up, and the turns until it lands.
var move := "light"
var countdown := 1
## Turns added to every wind-up (the Time Warp relic).
var slow := 0
## What this enemy drops when it dies: coins for this run, and XP.
var coins := 0
var xp_value := 0.0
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
## Which creature this is, e.g. "slime" or "ogre". Picks extra details.
var kind := ""
## True while the hero runs along the road (set by the track).
var walking := false
## Drives the idle animation, the hit shake and blinking.
var _time := randf() * 10.0
var _hurt := 0.0
## The hit flash, which also fades the fighter out when it dies.
var _flash: Tween
var _blink := randf_range(1.0, 4.0)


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
	if hp - lost == 0:
		Sfx.play("die" if not is_player else "hurt")
	elif lost == 0:
		Sfx.play("block")
	elif is_player:
		Sfx.play("hurt")
	else:
		Sfx.play("crit" if big else "hit", 0.0 if big else -2.0)
	hp -= lost
	if blocked > 0 and lost == 0:
		float_text("block", Color(0.7, 0.8, 0.95))
	else:
		float_text("-" + GameData.short(amount), color, big)
	queue_redraw()
	_hurt = 1.0
	burst(color if lost > 0 else Color(0.75, 0.85, 1.0), 10)
	if _flash != null:
		_flash.kill()
	var flash := create_tween()
	_flash = flash
	flash.tween_property(self, "modulate", Color(1, 0.4, 0.4), 0.08)
	flash.tween_property(self, "modulate", Color.WHITE, 0.12)
	if hp == 0:
		defeated.emit()
		burst(body_color.lightened(0.2), 22)
		flash.tween_property(self, "modulate:a", 0.0, 0.3)
		flash.tween_callback(func() -> void: died.emit())
	return lost


## Brings a fallen fighter back with `amount` hp (the Second Life talent).
func revive(amount: int) -> void:
	if _flash != null:
		_flash.kill()
	hp = clampi(amount, 1, max_hp)
	modulate = Color.WHITE
	float_text("+" + GameData.short(hp), Color(0.4, 1, 0.5), true)
	burst(Color(1, 0.75, 0.3), 26)
	queue_redraw()


func heal(amount: int) -> void:
	amount = mini(amount, max_hp - hp)
	if amount <= 0 or not is_alive():
		return
	hp += amount
	if is_player:
		Sfx.play("heal")
	float_text("+" + GameData.short(amount), Color(0.4, 1, 0.5))
	queue_redraw()


## Drops any shield left over. Called as soon as a round is won.
func clear_shield() -> void:
	if shield == 0:
		return
	shield = 0
	queue_redraw()


func add_shield(amount: int) -> void:
	if amount <= 0:
		return
	shield += amount
	Sfx.play("shield")
	float_text("+%s shield" % GameData.short(amount), Color(0.7, 0.8, 0.95))
	queue_redraw()


func ignite(damage: int, turns := 3) -> void:
	burn_damage = maxi(burn_damage, damage)
	burn_turns = maxi(burn_turns, turns)
	queue_redraw()


func poison(damage: int, turns: int) -> void:
	poison_damage += damage
	poison_turns = maxi(poison_turns, turns)
	queue_redraw()


## Damage the winding-up move will deal.
func move_damage() -> int:
	return maxi(1, roundi(attack * GameData.ATTACKS[move].mult))


## Picks the next move at random by weight and starts its countdown.
## `sooner` takes turns off the wait (never below 1).
func pick_move(sooner := 0) -> void:
	move = GameData.weighted_pick(moves)
	countdown = maxi(1, GameData.ATTACKS[move].turns + slow - sooner)
	queue_redraw()


## Pushes the next attack back.
func freeze(turns: int) -> void:
	countdown += turns
	Sfx.play("freeze")
	float_text("frozen", Color(0.6, 0.9, 1))
	modulate = Color(0.6, 0.85, 1)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.8)
	queue_redraw()


## Where effects should aim, in global coordinates.
func center() -> Vector2:
	return global_position + Vector2(0, -BODY_SIZE.y * 0.5 * scale.y)


func _process(delta: float) -> void:
	if not show_body:
		return
	_time += delta
	_hurt = maxf(0.0, _hurt - delta * 4.0)
	_blink -= delta
	if _blink < -0.12:
		_blink = randf_range(2.0, 5.0)
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	if not show_body:
		_draw_gear_body()
		_draw_gear_top()
		return
	# Soft shadow on the ground. Bats float, so theirs is smaller.
	var flying := kind == "bat"
	draw_set_transform(Vector2(0, 1), 0, Vector2(1, 0.22))
	draw_circle(Vector2.ZERO, 22.0 if flying else 34.0, Color(0, 0, 0, 0.28))
	# Idle breathing: a gentle squash around the feet, plus a shake when hit.
	var breath := sin(_time * 3.2) * 0.035
	var shake := sin(_time * 70.0) * 5.0 * _hurt
	var lift := (-10.0 + sin(_time * 6.0) * 5.0) if flying else 0.0
	if walking:
		# Running on the spot: a quick hop each step, leaning forward.
		lift = -absf(sin(_time * 11.0)) * 9.0
		breath = absf(sin(_time * 11.0)) * 0.06 - 0.03
	draw_set_transform(Vector2(shake, lift), 0.06 if walking else 0.0, Vector2(1.0 - breath, 1.0 + breath))
	match kind:
		"slime":
			_draw_slime()
		"bat":
			_draw_bat()
		_:
			_draw_block()
	draw_set_transform(Vector2(shake, lift), 0, Vector2(1.0 - breath, 1.0 + breath))
	if burn_turns > 0:
		for fx in [-14.0, 0.0, 14.0]:
			var flick := sin(_time * 14.0 + fx) * 4.0
			draw_colored_polygon(PackedVector2Array([Vector2(fx - 6, -2), Vector2(fx, -24 - flick), Vector2(fx + 6, -2)]), Color(1, 0.45, 0.1, 0.9))
			draw_colored_polygon(PackedVector2Array([Vector2(fx - 3, -2), Vector2(fx, -14 - flick), Vector2(fx + 3, -2)]), Color(1, 0.9, 0.3))
	if poison_turns > 0:
		for i in 3:
			var t := fmod(_time * 0.8 + i / 3.0, 1.0)
			draw_circle(Vector2(-18 + i * 18, -BODY_SIZE.y * (0.3 + t * 0.8)), 4.0 * (1.0 - t * 0.5), Color(0.5, 0.95, 0.3, 0.9 * (1.0 - t)))
	draw_set_transform(Vector2.ZERO)
	if not show_bars:
		return
	# Name, hp and a rounded hp bar above the body.
	var top := -BODY_SIZE.y + lift - _head_room()
	var bar := Rect2(Vector2(-BODY_SIZE.x / 2 - 6, top - 26), Vector2(BODY_SIZE.x + 12, 10))
	_box(bar.grow(2), Color(0.05, 0.04, 0.12, 0.85), 6)
	var filled := bar
	filled.size.x *= float(hp) / float(max_hp)
	if filled.size.x >= 4:
		var fill := Color(0.35, 0.9, 0.45) if is_player else Color(0.95, 0.3, 0.32)
		_box(filled, fill, 5)
		_box(Rect2(filled.position + Vector2(2, 1), Vector2(filled.size.x - 4, 3)), fill.lightened(0.35), 2)
	if shield > 0:
		var shield_bar := Rect2(bar.position - Vector2(0, 8), Vector2(bar.size.x * minf(1.0, float(shield) / float(max_hp)), 5))
		_box(shield_bar, Color(0.75, 0.88, 1.0), 3)
	var hp_text := GameData.short(hp)
	if shield > 0:
		hp_text += " +" + GameData.short(shield)
	_text(font, Vector2(-60, top - 33), hp_text, 12, Color(1, 1, 1, 0.9))
	_text(font, Vector2(-60, top - 50), display_name, 15, Color.WHITE)
	if not is_player:
		# Countdown to this enemy's next attack, under its feet, coloured by
		# how hard it will hit, with the damage beside it.
		var info: Dictionary = GameData.ATTACKS[move]
		var danger := countdown <= 1
		var at := Vector2(0, 19)
		var pulse := 1.0 + (0.12 * sin(_time * 10.0) if danger else 0.0)
		var badge: Color = info.color
		if move == "light" and danger:
			badge = Color(0.6, 0.3, 0.4)
		draw_circle(at, 12.5 * pulse, Color(0.05, 0.04, 0.12, 0.9))
		draw_circle(at, 10.5 * pulse, badge)
		draw_string(font, at + Vector2(-20, 5), str(countdown), HORIZONTAL_ALIGNMENT_CENTER, 40, 14)
		_text(font, Vector2(-60, 46), "%s %s" % [info.name, GameData.short(move_damage())], 11 if move == "heavy" else 10, Color(1, 0.7, 0.6).lerp(Color(1, 0.35, 0.3), 0.0 if move == "light" else 0.6))


## How far hats, horns and crowns stick up above the body, so the hp bar
## sits above them.
func _head_room() -> float:
	match kind:
		"witch":
			return 44.0
		"imp", "dragon":
			return 16.0
	return 14.0 if is_boss else 0.0


## Centred text with a dark outline, so it reads on any sky.
func _text(font: Font, at: Vector2, text: String, font_size: int, color: Color) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 120, font_size, 4, Color(0.05, 0.03, 0.12, 0.85))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 120, font_size, color)


func _box(r: Rect2, color: Color, radius: int, border := Color.TRANSPARENT, border_width := 0) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(border_width)
	s.anti_aliasing = true
	draw_style_box(s, r)


## The standard rounded body, with a few extras for each kind of creature.
func _draw_block() -> void:
	var c := body_color
	var top := -BODY_SIZE.y
	var w := BODY_SIZE.x / 2
	var dark := c.darkened(0.45)
	# Bits behind the body.
	match kind:
		"imp":
			var tail := PackedVector2Array()
			for i in 9:
				var t := i / 8.0
				tail.append(Vector2(w + 2 + t * 20, -10 - t * 26 + sin(t * 4.0 + _time * 3.0) * 5.0))
			draw_polyline(tail, dark, 4.0)
			var tip := tail[tail.size() - 1]
			draw_colored_polygon(PackedVector2Array([tip + Vector2(-6, 2), tip + Vector2(0, -9), tip + Vector2(6, 2)]), dark)
		"dragon":
			var flap := sin(_time * 4.0) * 6.0
			for side in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([
					Vector2(side * (w - 6), top + 26), Vector2(side * (w + 30), top + 4 - flap),
					Vector2(side * (w + 22), top + 30), Vector2(side * (w + 30), top + 44 + flap * 0.4), Vector2(side * (w - 4), top + 48)]), c.darkened(0.3))
			for i in 4:
				var sx := -w + 8 + i * 13.0
				draw_colored_polygon(PackedVector2Array([Vector2(sx - 6, top + 2), Vector2(sx, top - 10), Vector2(sx + 6, top + 2)]), Color(0.95, 0.75, 0.3))
		"goblin":
			for side in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([Vector2(side * (w - 2), top + 14), Vector2(side * (w + 20), top + 6), Vector2(side * (w - 2), top + 32)]), c)
				draw_colored_polygon(PackedVector2Array([Vector2(side * (w - 1), top + 18), Vector2(side * (w + 12), top + 12), Vector2(side * (w - 1), top + 27)]), c.lightened(0.25))
	var body := Rect2(Vector2(-w, top), BODY_SIZE)
	_box(body, c, 14 if not is_player else 10, dark, 3)
	# A light band on top and a darker belly give it some roundness.
	_box(Rect2(-w + 6, top + 5, BODY_SIZE.x - 12, 8), Color(c.lightened(0.3), 0.55), 4)
	_box(Rect2(-w + 6, -16, BODY_SIZE.x - 12, 11), Color(dark, 0.35), 5)
	match kind:
		"golem":
			draw_polyline(PackedVector2Array([Vector2(-w + 8, top + 40), Vector2(-w + 18, top + 48), Vector2(-w + 14, top + 60)]), dark, 2.0)
			draw_polyline(PackedVector2Array([Vector2(w - 10, top + 8), Vector2(w - 18, top + 16), Vector2(w - 12, top + 24)]), dark, 2.0)
			_box(Rect2(-w - 2, top - 3, 24, 9), Color(0.4, 0.7, 0.35), 4)
		"imp":
			for side in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([Vector2(side * 8, top + 1), Vector2(side * 20, top - 16), Vector2(side * 20, top + 1)]), Color(0.25, 0.1, 0.12))
	_draw_gear_body()
	_draw_face(Vector2(0, top + 24))
	match kind:
		"ogre":
			for side in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([Vector2(side * 10, top + 44), Vector2(side * 13, top + 33), Vector2(side * 16, top + 44)]), Color(1, 0.96, 0.85))
		"dragon":
			for side in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([Vector2(side * 14, top + 2), Vector2(side * 26, top - 18), Vector2(side * 22, top + 4)]), Color(0.95, 0.9, 0.75))
		"witch":
			draw_colored_polygon(PackedVector2Array([Vector2(-w - 10, top + 6), Vector2(-4, top - 44), Vector2(12, top - 30), Vector2(w + 10, top + 6)]), Color(0.18, 0.1, 0.25))
			_box(Rect2(-w - 12, top + 1, BODY_SIZE.x + 24, 8), Color(0.18, 0.1, 0.25), 4)
			_box(Rect2(-w + 2, top - 3, BODY_SIZE.x - 4, 5), Color(0.95, 0.6, 0.2), 2)
	if is_boss and kind != "witch":
		# A little crown so bosses stand out.
		draw_colored_polygon(PackedVector2Array([
			Vector2(-18, top), Vector2(-18, top - 12), Vector2(-9, top - 5), Vector2(0, top - 14),
			Vector2(9, top - 5), Vector2(18, top - 12), Vector2(18, top)]), Color(1, 0.8, 0.2))
		draw_circle(Vector2(0, top - 4), 2.5, Color(0.9, 0.15, 0.25))
	_draw_gear_top()


## A wobbly jelly dome with a shine.
func _draw_slime() -> void:
	var c := body_color
	var points := PackedVector2Array()
	var wobble := sin(_time * 5.0) * 2.0
	for i in 25:
		var a := PI + PI * i / 24.0
		points.append(Vector2(cos(a) * (32 + wobble), sin(a) * (60 - wobble) - 4))
	for i in 7:
		var x := 32.0 - i * (64.0 / 6.0)
		points.append(Vector2(x, -2 + (3.0 if i % 2 == 0 else -1.0)))
	draw_colored_polygon(points, c)
	points.append(points[0])
	draw_polyline(points, c.darkened(0.45), 3.0, true)
	draw_circle(Vector2(-15, -44), 6, Color(1, 1, 1, 0.4))
	draw_circle(Vector2(-6, -50), 3, Color(1, 1, 1, 0.4))
	_draw_face(Vector2(0, -32))


## A round body with flapping wings, drawn floating.
func _draw_bat() -> void:
	var c := body_color
	var center := Vector2(0, -44)
	var flap := sin(_time * 12.0)
	for side in [-1.0, 1.0]:
		var tip := center + Vector2(side * 44, -18 - flap * 14)
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(side * 12, -10), tip, center + Vector2(side * 36, 4 - flap * 4),
			center + Vector2(side * 26, 2), center + Vector2(side * 18, 12)]), c.darkened(0.25))
	draw_circle(center, 25, c.darkened(0.45))
	draw_circle(center, 22, c)
	for side in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([center + Vector2(side * 6, -18), center + Vector2(side * 16, -34), center + Vector2(side * 18, -14)]), c)
	draw_circle(center + Vector2(-7, -10), 4, Color(1, 1, 1, 0.3))
	_draw_face(center + Vector2(0, -2))
	for side in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([center + Vector2(side * 3 - 2, 10), center + Vector2(side * 3, 16), center + Vector2(side * 3 + 2, 10)]), Color.WHITE)


## Eyes with a shine, a blink every few seconds and, on enemies, angry brows.
func _draw_face(at: Vector2) -> void:
	var look := 6.0 if is_player else -6.0
	var shut := _blink < 0.0
	for ex in [-10.0, 10.0]:
		var eye := at + Vector2(ex + look, 0)
		if shut:
			draw_line(eye + Vector2(-5, 0), eye + Vector2(5, 0), Color(0.08, 0.06, 0.12), 2.5)
			continue
		draw_circle(eye, 5.5, Color.WHITE)
		draw_circle(eye + Vector2(look * 0.4, 0.5), 3.0, Color(0.08, 0.06, 0.12))
		draw_circle(eye + Vector2(look * 0.4 - 1.2, -1.2), 1.1, Color.WHITE)
		if not is_player:
			# Brows slope down toward the middle of the face.
			var to_mid := -1.0 if ex > 0 else 1.0
			draw_line(eye + Vector2(-to_mid * 6, -10), eye + Vector2(to_mid * 5, -6), Color(0.08, 0.06, 0.12), 2.5)
	if _hurt > 0.3:
		draw_circle(at + Vector2(look, 12), 4, Color(0.08, 0.06, 0.12))


## A quick spray of sparks from the middle of the body.
func burst(color: Color, amount: int) -> void:
	var p := CPUParticles2D.new()
	p.position = Vector2(0, -BODY_SIZE.y * 0.5)
	p.one_shot = true
	p.amount = amount
	p.lifetime = 0.5
	p.explosiveness = 1.0
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = 90.0
	p.initial_velocity_max = 190.0
	p.gravity = Vector2(0, 380)
	p.scale_amount_min = 2.5
	p.scale_amount_max = 5.0
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color, 0.0))
	p.color_ramp = fade
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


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
