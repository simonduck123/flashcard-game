class_name Achievements
extends RefCounted
## Milestones that pay gold, shown on the Profile tab. Each achievement has
## tiers that never run out: "Learn 10 words", 25, 50, 100, then every 100
## after that. Reaching a tier makes it ready to claim; claiming pays its
## gold. Which tiers were claimed is saved in Profile.achievements.

## id -> {name, desc (with %s for the goal), stat, steps, then, color}.
## `steps` are the first goals; after the last one the goal grows by `then`
## each tier, or is multiplied by `times` for numbers that grow very fast,
## like gold. `stat` says which number it counts, see Profile.achievement_stat.
const LIST := {
	"words": {"name": "Word Collector", "desc": "Learn %s words", "stat": "words",
		"steps": [10, 25, 50, 100], "then": 100, "color": UIKit.GREEN},
	"runs": {"name": "Adventurer", "desc": "Play %s runs", "stat": "runs",
		"steps": [10, 25, 50, 100], "then": 100, "color": UIKit.RED},
	"right": {"name": "Sharp Mind", "desc": "Answer %s cards right", "stat": "right",
		"steps": [100, 500, 1000, 2500, 5000], "then": 5000, "color": UIKit.BLUE},
	"bosses": {"name": "Boss Hunter", "desc": "Beat %s bosses", "stat": "bosses",
		"steps": [5, 10, 25, 50, 100], "then": 100, "color": UIKit.PURPLE},
	"levels": {"name": "Climber", "desc": "Clear %s levels", "stat": "levels",
		"steps": [10, 25, 50, 100], "then": 100, "color": UIKit.ORANGE},
	"streak": {"name": "Dedicated", "desc": "Reach a %s day streak", "stat": "streak",
		"steps": [3, 7, 14, 30, 60, 100, 200, 365], "then": 365, "color": UIKit.PINK},
	"gold": {"name": "Gold Digger", "desc": "Collect %s gold", "stat": "gold",
		"steps": [100, 1000, 10000, 100000], "times": 10, "color": Color(1.0, 0.85, 0.35)},
	"chests": {"name": "Treasure Hunter", "desc": "Open %s chests", "stat": "chests",
		"steps": [5, 25, 50, 100], "then": 100, "color": UIKit.TEAL},
}

## Gold for claiming tier `tier` (0 = the first) before the level bonus:
## this times (tier + 1), capped at MAX_TIER_GOLD_STEPS.
const TIER_GOLD := 100
const MAX_TIER_GOLD_STEPS := 20


## The goal of tier `tier` (0 = the first) of achievement `id`.
static func goal(id: String, tier: int) -> int:
	var a: Dictionary = LIST[id]
	var steps: Array = a.steps
	if tier < steps.size():
		return steps[tier]
	if a.has("times"):
		return int(minf(steps[-1] * pow(a.times, tier - steps.size() + 1), 1e18))
	return steps[-1] + (tier - steps.size() + 1) * int(a.then)


## The highest tier reached with `value`, as a count (0 = none reached yet).
static func tiers_reached(id: String, value: int) -> int:
	var tier := 0
	while value >= goal(id, tier):
		tier += 1
	return tier


## Gold for claiming tier `tier`, grown with the player's level like all
## other gold so it stays worth having.
static func reward(tier: int, level: int) -> int:
	return roundi(TIER_GOLD * mini(tier + 1, MAX_TIER_GOLD_STEPS) * GameData.level_gold_mult(level))


static func text(id: String, tier: int) -> String:
	return LIST[id].desc % GameData.short(goal(id, tier))
