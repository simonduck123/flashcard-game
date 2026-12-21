class_name Track
extends Node2D
## The battle strip at the top of the screen. The hero stays in one spot on
## the left and runs on the spot, while the world scrolls past from right to
## left: each round's enemies come in from the right, the next enemy slides
## up after one is beaten, and encounters (a merchant's cart, ruins and so
## on) roll in along the road between fights.
##
## Things on the road have a world x, measured in screen widths. What is on
## screen is set by `_camera`, also in screen widths: screen x =
## (world x - _camera) * screen width.

signal enemy_killed(enemy: Fighter)
signal player_hit(enemy: Fighter, amount: int)

const MAX_ENEMIES := 3
const PLAYER_HP := 90
## Where things stand, as a fraction of the screen width.
const ENEMY_SLOTS := [0.5, 0.68, 0.86]
const PLAYER_GAP := 0.3
## Where the hero always stands, as a fraction of the screen width.
const PLAYER_X := 0.2
## How fast the hero runs between things, in screen widths per second.
const RUN_SPEED := 0.9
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
## Extra enemy HP on this level (GameData.enemy_hp_mult).
var enemy_hp := 1.0
var slow := 0
## Turns taken off every enemy wind-up (the Speed Run blessing).
var haste := 0
## How many enemies the current round started with (XP is split between them).
var wave_size := 1
@onready var fx: Fx = Fx.new()
var _lunge: Tween
var _time := 0.0
## How far along the road the view is, in screen widths.
var _camera := 0.0
var _travel: Tween
## Encounter props on the road: {"id": String, "x": world x}.
var _props: Array[Dictionary] = []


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
	base.hp *= level_mult * enemy_hp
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


## Runs the hero up to the round that spawn_wave just put on the road.
## Awaitable: returns once the front enemy is in reach.
func arrive() -> void:
	await _run_to(_camera_for(front_enemy()))


## Rolls an encounter's prop (merchant cart, ruins and so on) in along the
## road and stops in front of it. Awaitable.
func show_encounter(id: String) -> void:
	var at := _camera + 1.0 + PLAYER_X + PLAYER_GAP
	_props.append({"id": id, "x": at})
	await _run_to(at - PLAYER_X - PLAYER_GAP)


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
	# New enemies wait one screen further on, so the hero runs up to them.
	enemy.set_meta("world_x", _camera + 1.0 + ENEMY_SLOTS[slot])
	enemy.set_meta("nudge", 0.0)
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
			var nudge := func(v: float) -> void: enemy.set_meta("nudge", v)
			var lunge := enemy.create_tween()
			lunge.tween_method(nudge, 0.0, -40.0, 0.08)
			lunge.tween_method(nudge, -40.0, 0.0, 0.14)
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
	if front_enemy() != null:
		_run_to(_camera_for(front_enemy()))


## The camera that puts `target` a fixed gap in front of the hero.
func _camera_for(target: Fighter) -> float:
	if target == null:
		return _camera
	return float(target.get_meta("world_x")) - PLAYER_X - PLAYER_GAP


## Scrolls the world until the camera reaches `to`, with the hero running
## on the spot. Awaitable.
func _run_to(to: float) -> void:
	if _travel != null and _travel.is_running():
		_travel.kill()
	var dist := to - _camera
	if dist <= 0.001:
		player.walking = false
		return
	player.walking = true
	_travel = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_travel.tween_property(self, "_camera", to, clampf(dist / RUN_SPEED, 0.35, 1.4))
	var mine := _travel
	await _travel.finished
	if _travel == mine:
		player.walking = false


func _layout() -> void:
	_place()
	queue_redraw()


## Puts the hero in its spot and everything on the road where the camera
## says. Called every frame, so the scroll is smooth.
func _place() -> void:
	var size := get_viewport_rect().size
	var y := ground_y()
	if _lunge == null or not _lunge.is_running():
		player.position = Vector2(size.x * PLAYER_X, y)
	for enemy in enemies:
		var world_x: float = enemy.get_meta("world_x")
		enemy.position = Vector2((world_x - _camera) * size.x + float(enemy.get_meta("nudge", 0.0)), y)
	# Props left far behind are gone for good.
	_props = _props.filter(func(p: Dictionary) -> bool: return p.x - _camera > -0.5)


func _process(delta: float) -> void:
	_time += delta
	_place()
	queue_redraw()


func _draw() -> void:
	var size := get_viewport_rect().size
	var y := ground_y()
	var boss := enemies.any(func(e: Fighter) -> bool: return e.is_boss)
	Scenery.draw(self, Rect2(Vector2.ZERO, size), y, _time, boss, _camera * size.x)
	for prop in _props:
		Props.draw(self, prop.id, Vector2((prop.x - _camera) * size.x, y), _time)
	# Below the ground, the same purple as the menus, behind the cards.
	var under := y + 92.0
	Scenery.gradient(self, Rect2(0, under, size.x, size.y - under), Scenery.DIRT_LOW, UIKit.BG)
