class_name Track
extends Node2D
## The left-to-right track across the middle of the screen. The player stands
## on the left and walks forward to the next enemy after each one is beaten.

signal wave_cleared(wave: int)

## Enemies in one wave: [name, hp, color]. Placeholder values to tune later.
const WAVE := [
	["Slime", 30, Color(0.35, 0.75, 0.4)],
	["Bat", 40, Color(0.5, 0.35, 0.7)],
	["Goblin", 50, Color(0.7, 0.5, 0.25)],
]
## Where things stand, as a fraction of the screen width.
const ENEMY_SLOTS := [0.45, 0.65, 0.85]
const PLAYER_GAP := 0.33
## Height of the track line, as a fraction of the screen height.
const GROUND := 0.45
## Characters are drawn larger so they read well on a phone.
const FIGHTER_SCALE := Vector2(1.5, 1.5)

var player: Fighter
var enemies: Array[Fighter] = []
var wave := 0
## How many enemies have been beaten so far. Each one ends a round.
var defeated := 0
## Text drawn at the top of the screen, set by the main script.
var title := ""
var _lunge: Tween


func _ready() -> void:
	player = Fighter.new().setup("You", 10, Color(0.3, 0.55, 0.9), true)
	player.scale = FIGHTER_SCALE
	add_child(player)
	get_viewport().size_changed.connect(_layout)
	spawn_wave()


func spawn_wave() -> void:
	wave += 1
	for i in WAVE.size():
		var data: Array = WAVE[i]
		var enemy := Fighter.new().setup(data[0], data[1], data[2])
		enemy.set_meta("slot", ENEMY_SLOTS[i])
		enemy.scale = FIGHTER_SCALE
		enemy.died.connect(_on_enemy_died.bind(enemy))
		add_child(enemy)
		enemies.append(enemy)
	_layout()
	queue_redraw()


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


func _lunge_player() -> void:
	if _lunge != null and _lunge.is_running():
		return
	var start := player.position
	_lunge = player.create_tween()
	_lunge.tween_property(player, "position:x", start.x + 24, 0.05)
	_lunge.tween_property(player, "position:x", start.x, 0.06)


func enemies_left() -> int:
	return enemies.filter(func(e: Fighter) -> bool: return e.is_alive()).size()


func _on_enemy_died(enemy: Fighter) -> void:
	enemies.erase(enemy)
	defeated += 1
	enemy.queue_free()
	if enemies.is_empty():
		wave_cleared.emit(wave)
		spawn_wave()
	else:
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
