class_name WeaponSystem
extends Node
## The weapons you carry in a run. They fire on their own as you answer:
## most charge up with right answers, a few fire on every card. Weapons
## level up to Lv 5, and pairs at Lv 3+ can fuse into evolved weapons.

## The main script: gives atk, damage_bonus() and _hit().
var game: Node
var track: Track
## weapon id -> level. Fusions are always level 1.
var owned := {}
var charge := {}
## Set by the Overclock relic.
var overclock := false


func _init(p_game: Node, p_track: Track) -> void:
	game = p_game
	track = p_track


func level_of(id: String) -> int:
	return owned.get(id, 0)


func interval(id: String) -> int:
	var every: int = GameData.weapon_info(id).every
	return maxi(1, every - (1 if overclock else 0)) if every > 0 else 0


func can_add() -> bool:
	return owned.size() < GameData.MAX_WEAPONS


func add_or_upgrade(id: String) -> void:
	owned[id] = level_of(id) + 1
	charge[id] = charge.get(id, 0)


## Fusions you could make right now.
func fusions_ready() -> Array[String]:
	var ready: Array[String] = []
	for id in GameData.FUSIONS:
		var parts: Array = GameData.FUSIONS[id].parts
		if not owned.has(id) and level_of(parts[0]) >= 3 and level_of(parts[1]) >= 3:
			ready.append(id)
	return ready


func fuse(id: String) -> void:
	for part in GameData.FUSIONS[id].parts:
		owned.erase(part)
		charge.erase(part)
	owned[id] = 1
	charge[id] = 0


## Chip text for the HUD, like "Meteor 3  2/5".
func chip_text(id: String) -> String:
	var info := GameData.weapon_info(id)
	var text: String = info.name
	text += " MAX" if GameData.FUSIONS.has(id) or level_of(id) >= GameData.MAX_WEAPON_LEVEL else " %d" % level_of(id)
	if interval(id) > 0:
		text += "  %d/%d" % [charge.get(id, 0), interval(id)]
	return text


## Runs after every card. `card` is the card just played.
func after_card(correct: bool, card: Dictionary) -> void:
	for id in owned.keys():
		if track.living().is_empty():
			return
		if not owned.has(id):
			continue
		var every := interval(id)
		if every > 0:
			if not correct:
				continue
			charge[id] = charge.get(id, 0) + 1
			if charge[id] < every:
				continue
			charge[id] = 0
		await _fire(id, correct, card)
	game._update_hud()


func _damage(percent: float) -> float:
	return game.atk * game.damage_bonus() * percent / 100.0


func _v(id: String) -> Array:
	return GameData.WEAPONS[id].values[level_of(id) - 1]


func _wait(time: float) -> void:
	await get_tree().create_timer(time).timeout


func _fire(id: String, correct: bool, card: Dictionary) -> void:
	var fx := track.fx
	var info := GameData.weapon_info(id)
	var color: Color = info.color
	match id:
		"sky_lightning":
			var v := _v(id)
			game._announce(info.name, color)
			for i in v[0]:
				var target: Fighter = track.living().pick_random() if not track.living().is_empty() else null
				if target == null:
					break
				fx.sky_bolt(target.center(), color)
				game._hit(target, _damage(v[1]))
				await _wait(0.12)
		"chain_bolt":
			var v := _v(id)
			game._announce(info.name, color)
			var from := track.player.center()
			for i in v[0]:
				var targets := track.living()
				if targets.is_empty():
					break
				var target: Fighter = targets[i % targets.size()]
				fx.bolt(from, target.center(), color)
				game._hit(target, _damage(v[1]))
				from = target.center()
				await _wait(0.1)
		"meteor":
			var v := _v(id)
			var target := track.front_enemy()
			game._announce(info.name + "!", color)
			await fx.meteor(target.center(), color)
			game._hit(target, _damage(v[0]), true)
			for other in track.living():
				if not is_instance_valid(target) or other != target:
					game._hit(other, _damage(v[0] * v[1] / 100.0))
		"boomerang":
			var v := _v(id)
			if not correct or randf() * 100.0 >= v[0]:
				return
			var start := track.player.center()
			var far := Vector2(track.get_viewport_rect().size.x + 40, start.y)
			await fx.projectile(start, far, color, 16.0, 0.25, true)
			for e in track.living():
				game._hit(e, _damage(v[1]))
			await fx.projectile(far, start, color, 16.0, 0.25, true)
			for e in track.living():
				game._hit(e, _damage(v[1]))
		"poison":
			var v := _v(id)
			for e in track.living():
				fx.ring(e.center(), color, 55)
				e.poison(maxi(1, roundi(_damage(v[1]))), v[0])
			game._announce("Poisoned!", color)
		"frost":
			var v := _v(id)
			var target := track.front_enemy()
			await fx.projectile(track.player.center(), target.center(), color, 14.0, 0.2)
			fx.ring(target.center(), color, 70)
			game._hit(target, _damage(v[1]))
			if is_instance_valid(target) and target.is_alive():
				target.freeze(v[0])
		"blades":
			var v := _v(id)
			for i in v[0]:
				for e in track.living():
					fx.projectile(track.player.center(), e.center(), color, 10.0, 0.15, true)
				await _wait(0.15)
				for e in track.living():
					game._hit(e, _damage(v[1]))
		"ghost_sword":
			if not correct or card.type not in ["strike", "flurry"]:
				return
			var v := _v(id)
			for i in v[0]:
				var target := track.front_enemy()
				if target == null:
					break
				fx.bolt(target.center() + Vector2(-50, -50), target.center() + Vector2(50, 50), color, 5.0)
				game._hit(target, _damage(v[1]))
				await _wait(0.1)
		"holy":
			var v := _v(id)
			fx.ring(track.player.center(), color, 90)
			track.player.add_shield(roundi(game.atk * v[0] / 100.0))
			game._announce(info.name, color)
			for enemy in track.living():
				game._hit(enemy, _damage(v[1]))
		"laser":
			var v := _v(id)
			game._announce("LASER!", color)
			for i in v[0]:
				fx.beam(track.player.center(), color)
				for e in track.living():
					game._hit(e, _damage(v[1]))
				await _wait(0.25)
		"drone":
			var v := _v(id)
			var origin := track.player.center() + Vector2(-10, -110)
			for i in v[0]:
				var target: Fighter = track.living().pick_random() if not track.living().is_empty() else null
				if target == null:
					break
				await fx.projectile(origin, target.center(), color, 6.0, 0.12)
				game._hit(target, _damage(v[1]))
		"black_hole":
			var v := _v(id)
			game._announce(info.name, color)
			for e in track.living():
				fx.vortex(e.center(), color)
			await _wait(0.45)
			for e in track.living():
				game._hit(e, e.hp * v[0] / 100.0 + _damage(v[1]))
		# --- Fusions ---
		"storm_god":
			game._announce("STORM GOD", color)
			fx.flash(color)
			for i in 5:
				var targets := track.living()
				if targets.is_empty():
					break
				var target: Fighter = targets.pick_random()
				fx.sky_bolt(target.center(), color)
				game._hit(target, _damage(130))
				var others := track.living().filter(func(e: Fighter) -> bool: return e != target)
				if not others.is_empty():
					var jump: Fighter = others.pick_random()
					fx.bolt(target.center(), jump.center(), color, 4.0)
					game._hit(jump, _damage(130))
				await _wait(0.1)
		"plague_comet":
			var target := track.front_enemy()
			game._announce("PLAGUE COMET", color)
			await fx.meteor(target.center(), color)
			game._hit(target, _damage(450), true)
			for e in track.living():
				e.poison(maxi(1, roundi(_damage(60))), 6)
				fx.ring(e.center(), color, 60)
		"frost_laser":
			game._announce("ABSOLUTE ZERO", color)
			fx.beam(track.player.center(), color, 40.0)
			fx.flash(color)
			for e in track.living():
				game._hit(e, _damage(300))
				if e.is_alive():
					e.freeze(2)
		"blade_storm":
			for i in 3:
				for e in track.living():
					fx.projectile(track.player.center(), e.center(), color, 12.0, 0.12, true)
				await _wait(0.12)
				for e in track.living():
					game._hit(e, _damage(40))
		"mech_swarm":
			for i in 6:
				var targets := track.living()
				if targets.is_empty():
					break
				var target: Fighter = targets.pick_random()
				fx.projectile(track.player.center() + Vector2(randf_range(-60, 20), randf_range(-140, -90)), target.center(), color, 6.0, 0.12)
				await _wait(0.06)
				game._hit(target, _damage(45))
			if correct and card.type == "strike":
				for i in 3:
					var target := track.front_enemy()
					if target == null:
						break
					fx.bolt(target.center() + Vector2(-50, -50), target.center() + Vector2(50, 50), color, 5.0)
					game._hit(target, game.atk * game.damage_bonus())
					await _wait(0.08)
		"eclipse":
			game._announce("ECLIPSE", color)
			fx.flash(Color(0.1, 0.05, 0.2))
			var total := 0
			for e in track.living():
				fx.vortex(e.center(), color)
				total += e.take_damage(maxi(1, roundi(e.hp * 0.25)), color, true)
			track.player.add_shield(total)
	await _wait(0.15)
