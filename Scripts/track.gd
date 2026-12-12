class_name Track
extends Node2D
## The left-to-right track across the middle of the screen. The player stands
## on the left and walks forward to the next enemy after each one is beaten.

## Looks of the enemies when a round has several: [name, color].
const SMALL_ENEMIES := [
	["Slime", Color(0.35, 0.75, 0.4)],
	["Bat", Color(0.5, 0.35, 0.7)],
	["Goblin", Color(0.7, 0.5, 0.25)],
]
## Look of the enemy when it stands alone.
const BIG_ENEMY := ["Ogre", Color(0.75, 0.3, 0.3)]
const MAX_ENEMIES := 3
## Total HP and total attack of all enemies in round 1. Placeholder values.
const ROUND_HP := 60.0
const ROUND_ATTACK := 6.0
## Each round adds this share of the round 1 totals.
const ROUND_GROWTH := 0.25
## A group gets a bit more than an even share, since Split hits all of them.
const GROUP_BONUS := 1.15
const PLAYER_HP := 100
## Where things stand, as a fraction of the screen width.
const ENEMY_SLOTS := [0.45, 0.65, 0.85]
const PLAYER_GAP := 0.33
## Height of the track line, as a fraction of the screen height.
const GROUND := 0.45
## Characters are drawn larger so they read well on a phone.
const FIGHTER_SCALE := Vector2(1.5, 1.5)
const BIG_SCALE := Vector2(2.1, 2.1)

var player: Fighter
var enemies: Array[Fighter] = []
## Text drawn at the top of the screen, set by the main script.
var title := ""
var _lunge: Tween


func _ready() -> void:
	player = Fighter.new().setup("You", PLAYER_HP, Color(0.3, 0.55, 0.9), true)
	player.scale = FIGHTER_SCALE
	add_child(player)
	get_viewport().size_changed.connect(_layout)
	_layout()


## HP and attack of each enemy for a round with `count` enemies.
## Later rounds are harder; several enemies share the round's totals.
static func enemy_stats(round_number: int, count: int) -> Dictionary:
	var growth := 1.0 + ROUND_GROWTH * (round_number - 1)
	var share := 1.0 / count if count == 1 else GROUP_BONUS / count
	return {
		"hp": maxi(1, roundi(ROUND_HP * growth * share)),
		"attack": maxi(1, roundi(ROUND_ATTACK * growth * share)),
	}


## Puts a new group of 1 to 3 enemies on the track.
func spawn_round(round_number: int, count: int = randi_range(1, MAX_ENEMIES)) -> void:
	var stats := enemy_stats(round_number, count)
	for i in count:
		var look: Array = BIG_ENEMY if count == 1 else SMALL_ENEMIES[i]
		var enemy := Fighter.new().setup(look[0], stats.hp, look[1])
		enemy.attack = stats.attack
		enemy.set_meta("slot", ENEMY_SLOTS[i])
		enemy.scale = BIG_SCALE if count == 1 else FIGHTER_SCALE
		enemy.died.connect(_on_enemy_died.bind(enemy))
		add_child(enemy)
		enemies.append(enemy)
	_layout()


func front_enemy() -> Fighter:
	for enemy in enemies:
		if enemy.is_alive():
			return enemy
	return null


## Hits the closest living enemy. Returns false if there is nobody to hit.
func attack(damage: int) -> bool:
	var target := front_enemy()
	if target == null:
		return false
	_lunge_player()
	target.take_damage(damage)
	return true


## Hits every living enemy for the same damage. Returns how many were hit.
func attack_all(damage: int) -> int:
	var targets := enemies.filter(func(e: Fighter) -> bool: return e.is_alive())
	if not targets.is_empty():
		_lunge_player()
	for target: Fighter in targets:
		target.take_damage(damage)
	return targets.size()


## Every living enemy hits the player, one after another.
func enemy_turn() -> void:
	for enemy: Fighter in enemies.duplicate():
		if not is_instance_valid(enemy) or not enemy.is_alive() or not player.is_alive():
			continue
		var start := enemy.position.x
		var lunge := enemy.create_tween()
		lunge.tween_property(enemy, "position:x", start - 30, 0.08)
		lunge.tween_property(enemy, "position:x", start, 0.12)
		player.take_damage(enemy.attack)
		await get_tree().create_timer(0.4).timeout


func enemies_left() -> int:
	return enemies.filter(func(e: Fighter) -> bool: return e.is_alive()).size()


func _lunge_player() -> void:
	if _lunge != null and _lunge.is_running():
		return
	var start := player.position
	_lunge = player.create_tween()
	_lunge.tween_property(player, "position:x", start.x + 24, 0.05)
	_lunge.tween_property(player, "position:x", start.x, 0.06)


func _on_enemy_died(enemy: Fighter) -> void:
	enemies.erase(enemy)
	enemy.queue_free()
	if not enemies.is_empty():
		_walk_player(true)


func _layout() -> void:
	var size := get_viewport_rect().size
	for enemy in enemies:
		enemy.position = Vector2(size.x * enemy.get_meta("slot"), size.y * GROUND)
	_walk_player(false)
	queue_redraw()


## Puts the player a fixed distance before the front enemy.
func _walk_player(animate: bool) -> void:
	var size := get_viewport_rect().size
	var target := front_enemy()
	var slot: float = target.get_meta("slot") if target else ENEMY_SLOTS[0]
	var to := Vector2(size.x * (slot - PLAYER_GAP), size.y * GROUND)
	if animate:
		player.create_tween().tween_property(player, "position", to, 0.5)
	else:
		player.position = to


func _draw() -> void:
	var size := get_viewport_rect().size
	var y := size.y * GROUND
	var left := size.x * 0.04
	var right := size.x * 0.96
	draw_line(Vector2(left, y), Vector2(right, y), Color(1, 1, 1, 0.7), 3.0)
	# Tick marks so the track reads as a path going right.
	var x := left
	while x <= right:
		draw_line(Vector2(x, y), Vector2(x, y + 8), Color(1, 1, 1, 0.35), 2.0)
		x += 40.0
	draw_string(ThemeDB.fallback_font, Vector2(0, 60), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 34)
