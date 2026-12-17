class_name Track
extends Node2D
## The battle strip at the top of the screen. The player stands on the left
## and walks forward to the next enemy after each one is beaten.

signal enemy_killed(enemy: Fighter)
signal player_hit(enemy: Fighter, amount: int)

const MAX_ENEMIES := 3
const PLAYER_HP := 100
## Where things stand, as a fraction of the screen width.
const ENEMY_SLOTS := [0.5, 0.68, 0.86]
const PLAYER_GAP := 0.3
## Height of the ground line, as a fraction of the screen height.
const GROUND := 0.34
const FIGHTER_SCALE := Vector2(1.55, 1.55)
## XP for clearing a normal round (split between its enemies), and per
## boss escort. Bosses give GameData.BOSS_TIERS xp.
const ROUND_XP := 10.0
const ESCORT_XP := 2.0

var player: Fighter
var enemies: Array[Fighter] = []
## Set by relics: enemy HP multiplier and extra cards before each attack.
var hp_mult := 1.0
## How much stronger enemies are on this global level (HP and attack).
var level_mult := 1.0
var slow := 0
## Turns taken off every enemy wind-up (the Speed Run blessing).
var haste := 0
## How many enemies the current round started with (XP is split between them).
var wave_size := 1
@onready var fx: Fx = Fx.new()
var _lunge: Tween
var _time := 0.0


func _ready() -> void:
	player = Fighter.new().setup("You", PLAYER_HP, Color(0.3, 0.55, 0.9), true)
	player.scale = FIGHTER_SCALE
	add_child(player)
	add_child(fx)
	get_viewport().size_changed.connect(_layout)
	_layout()


func ground_y() -> float:
	return get_viewport_rect().size.y * GROUND


## Base HP and attack of a single enemy in round `wave`. A level has 20
## rounds, so enemies grow at half the old per-round pace: round 20 is as
## tough as round 10 was when a level had 10 rounds.
static func wave_stats(wave: int) -> Dictionary:
	var w := float(wave - 1) * 0.5
	return {"hp": 34.0 + 13.0 * w + 1.6 * w * w, "atk": 5.0 + 1.3 * w}


## Puts a new group of enemies on the track. Every 5th round is a boss
## (see GameData.boss_tier), often with escorts. `speed_bonus` makes
## enemies attack sooner.
func spawn_wave(wave: int, speed_bonus := 0) -> void:
	haste = speed_bonus
	wave_size = 1
	var base := wave_stats(wave)
	base.hp *= level_mult
	base.atk *= level_mult
	var tier := GameData.boss_tier(wave)
	if tier != "":
		_spawn_boss(tier, base)
	else:
		var count := 1 if wave <= 1 else randi_range(1, mini(MAX_ENEMIES, 1 + wave / 4))
		wave_size = count
		# Several enemies split the wave between them, with a bit extra.
		var share := 1.0 if count == 1 else 1.25 / count
		var kinds := GameData.ENEMIES.keys()
		for i in count:
			var id: String = kinds.pick_random()
			var kind: Dictionary = GameData.ENEMIES[id]
			var hp := roundi(base.hp * kind.hp * share)
			var atk: float = base.atk * kind.atk * (1.0 if count == 1 else 0.7)
			var enemy := _add_enemy(kind.name, kind.color, hp, atk, kind.moves, i)
			enemy.kind = id
			enemy.coins = maxi(1, roundi(float(GameData.ROUND_COINS) / count)) + randi_range(0, 1)
			enemy.xp_value = ROUND_XP / count
	_layout()


## A boss, with its escorts in front of it.
func _spawn_boss(tier: String, base: Dictionary) -> void:
	var info: Dictionary = GameData.BOSS_TIERS[tier]
	var list: Array = {"mini": GameData.MINI_BOSSES, "big": GameData.BIG_BOSSES, "final": GameData.FINAL_BOSSES}[tier]
	var look: Dictionary = list.pick_random()
	var escorts := randi_range(info.escorts[0], info.escorts[1])
	for i in escorts:
		var id: String = look.escorts.pick_random()
		var kind: Dictionary = GameData.ENEMIES[id]
		var hp := roundi(base.hp * kind.hp * GameData.ESCORT_HP)
		var atk: float = base.atk * kind.atk * GameData.ESCORT_ATK
		var minion := _add_enemy(kind.name, kind.color, hp, atk, kind.moves, i)
		minion.kind = id
		minion.coins = GameData.ESCORT_COINS
		minion.xp_value = ESCORT_XP
	wave_size = escorts + 1
	var boss := _add_enemy(look.name, look.color, roundi(base.hp * info.hp), base.atk * info.atk, info.moves, escorts)
	boss.kind = look.kind
	boss.is_boss = true
	boss.scale = Vector2(info.scale, info.scale)
	boss.coins = info.coins
	boss.xp_value = info.xp


func _add_enemy(p_name: String, color: Color, hp: int, atk: float, moves: Dictionary, slot: int) -> Fighter:
	var enemy := Fighter.new().setup(p_name, maxi(1, roundi(hp * hp_mult)), color)
	enemy.attack = maxi(1, roundi(atk * GameData.LIGHT_HIT))
	enemy.moves = moves
	enemy.slow = slow
	enemy.pick_move(haste)
	enemy.set_meta("slot", ENEMY_SLOTS[slot])
	enemy.scale = FIGHTER_SCALE
	enemy.defeated.connect(func() -> void: enemy_killed.emit(enemy))
	enemy.died.connect(_on_enemy_died.bind(enemy))
	add_child(enemy)
	move_child(fx, -1)
	enemies.append(enemy)
	return enemy


func living() -> Array[Fighter]:
	return enemies.filter(func(e: Fighter) -> bool: return e.is_alive())


func front_enemy() -> Fighter:
	for enemy in enemies:
		if enemy.is_alive():
			return enemy
	return null


## Hits the closest living enemy. Returns the hp it lost.
func hit_front(damage: int, color := Color(1, 0.85, 0.2), big := false) -> int:
	var target := front_enemy()
	if target == null:
		return 0
	_lunge_player()
	return target.take_damage(damage, color, big)


## Enemies count down by `ticks`. Burning enemies take damage, and any
## that reach 0 attack the player. Returns the total damage the player took.
func enemy_phase(ticks: int) -> int:
	var taken := 0
	for entry in enemies.duplicate():
		# Enemies can be freed while we wait between attacks.
		if not is_instance_valid(entry) or not entry.is_alive() or not player.is_alive():
			continue
		var enemy: Fighter = entry
		if enemy.burn_turns > 0:
			enemy.burn_turns -= 1
			enemy.take_damage(enemy.burn_damage, Color(1, 0.55, 0.1))
			if not enemy.is_alive():
				continue
		if enemy.poison_turns > 0:
			enemy.poison_turns -= 1
			enemy.take_damage(enemy.poison_damage, Color(0.55, 1, 0.35))
			if enemy.poison_turns == 0:
				enemy.poison_damage = 0
			if not enemy.is_alive():
				continue
		enemy.countdown -= ticks
		enemy.queue_redraw()
		if enemy.countdown <= 0:
			var damage := enemy.move_damage()
			var heavy := enemy.move == "heavy"
			enemy.pick_move(haste)
			var start := enemy.position.x
			var lunge := enemy.create_tween()
			lunge.tween_property(enemy, "position:x", start - 40, 0.08)
			lunge.tween_property(enemy, "position:x", start, 0.14)
			var before := player.hp
			player.take_damage(damage, Color(1, 0.35, 0.3), heavy)
			taken += before - player.hp
			player_hit.emit(enemy, damage)
			enemy.queue_redraw()
			await get_tree().create_timer(0.35).timeout
	return taken


func lightning(damage: int) -> void:
	for enemy in living():
		enemy.take_damage(damage, Color(1, 1, 0.5), true)
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 0.7, 0.35)
	flash.size = get_viewport_rect().size
	flash.size.y = ground_y() + 80
	add_child(flash)
	var t := flash.create_tween()
	t.tween_property(flash, "modulate:a", 0.0, 0.3)
	t.tween_callback(flash.queue_free)


func _lunge_player() -> void:
	if _lunge != null and _lunge.is_running():
		return
	var start := player.position
	_lunge = player.create_tween()
	_lunge.tween_property(player, "position:x", start.x + 26, 0.05)
	_lunge.tween_property(player, "position:x", start.x, 0.07)


func _on_enemy_died(enemy: Fighter) -> void:
	enemies.erase(enemy)
	enemy.queue_free()
	if not enemies.is_empty():
		_walk_player(true)


func _layout() -> void:
	var size := get_viewport_rect().size
	for enemy in enemies:
		enemy.position = Vector2(size.x * enemy.get_meta("slot"), ground_y())
	_walk_player(false)
	queue_redraw()


## Puts the player a fixed distance before the front enemy.
func _walk_player(animate: bool) -> void:
	var size := get_viewport_rect().size
	var target := front_enemy()
	var slot: float = target.get_meta("slot") if target else ENEMY_SLOTS[0]
	var to := Vector2(size.x * (slot - PLAYER_GAP), ground_y())
	if animate:
		player.create_tween().tween_property(player, "position", to, 0.45)
	else:
		player.position = to


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var size := get_viewport_rect().size
	var y := ground_y()
	var boss := enemies.any(func(e: Fighter) -> bool: return e.is_boss)
	Scenery.draw(self, Rect2(Vector2.ZERO, size), y, _time, boss)
	# Below the ground, the same purple as the menus, behind the cards.
	var under := y + 92.0
	Scenery.gradient(self, Rect2(0, under, size.x, size.y - under), Scenery.DIRT_LOW, UIKit.BG)
