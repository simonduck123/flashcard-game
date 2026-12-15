class_name GameData
extends RefCounted
## All the tuning tables for a run: card types, abilities, run blessings and
## enemies. Kept in one place so balancing never means hunting through code.

## What a card does when its word is answered correctly.
## weight: how often a new card rolls this type.
const CARD_TYPES := {
	"strike": {"name": "STRIKE", "info": "Hit the front enemy", "color": Color(0.86, 0.26, 0.2), "weight": 6},
	"sweep": {"name": "SWEEP", "info": "50% to every enemy", "color": Color(0.2, 0.5, 0.92), "weight": 3},
	"flurry": {"name": "FLURRY", "info": "3 quick hits of 45%", "color": Color(0.62, 0.32, 0.88), "weight": 3},
	"fire": {"name": "FIRE", "info": "70% hit + burn 3 turns", "color": Color(0.96, 0.5, 0.1), "weight": 2},
	"guard": {"name": "GUARD", "info": "Shield + a light hit", "color": Color(0.5, 0.58, 0.68), "weight": 2},
	"heal": {"name": "HEAL", "info": "Heal 12% of max HP", "color": Color(0.22, 0.72, 0.4), "weight": 1},
	"charge": {"name": "CHARGE", "info": "Your next card x2", "color": Color(0.93, 0.76, 0.14), "weight": 2},
}

## Abilities offered on level up. Every ability goes to level 3.
## values: the number used at level 1, 2 and 3. desc: formatted with it.
const ABILITIES := {
	"sharp": {"name": "Sharp Mind", "desc": "+%d%% damage on every card", "values": [20, 40, 60], "color": Color(0.86, 0.26, 0.2)},
	"streak": {"name": "Hot Streak", "desc": "Each answer in a streak adds +%d%% more", "values": [5, 10, 15], "color": Color(0.96, 0.5, 0.1)},
	"vampire": {"name": "Vampire Fangs", "desc": "Heal %d%% of the damage you deal", "values": [6, 12, 18], "color": Color(0.7, 0.12, 0.25)},
	"thorns": {"name": "Thorns", "desc": "Reflect %d%% of damage you take", "values": [40, 80, 120], "color": Color(0.35, 0.6, 0.25)},
	"kindling": {"name": "Kindling", "desc": "%d%% chance any hit sets the enemy on fire", "values": [15, 30, 45], "color": Color(0.96, 0.5, 0.1)},
	"thunder": {"name": "Thunder", "desc": "Every 4th right answer: lightning hits all for %d%%", "values": [60, 110, 160], "color": Color(0.95, 0.85, 0.25)},
	"second_wind": {"name": "Second Wind", "desc": "Wrong answers still deal %d%% damage", "values": [30, 55, 80], "color": Color(0.5, 0.75, 0.9)},
	"crit": {"name": "Critical Eye", "desc": "%d%% chance a hit deals double", "values": [12, 24, 36], "color": Color(0.95, 0.3, 0.55)},
	"quick": {"name": "Quick Draw", "desc": "Answer within 2.5s for +%d%% damage", "values": [25, 50, 80], "color": Color(0.3, 0.85, 0.85)},
	"iron": {"name": "Iron Skin", "desc": "Start every wave with %d shield", "values": [12, 24, 40], "color": Color(0.5, 0.58, 0.68)},
	"brain": {"name": "Big Brain", "desc": "+%d%% XP from enemies", "values": [30, 60, 100], "color": Color(0.62, 0.32, 0.88)},
	"chain": {"name": "Chain Master", "desc": "Same type in a row: +%d%% more chain bonus", "values": [25, 50, 80], "color": Color(0.2, 0.5, 0.92)},
	"echo": {"name": "Echo", "desc": "%d%% chance a card plays twice", "values": [12, 24, 36], "color": Color(0.85, 0.85, 0.95)},
	"vitality": {"name": "Vitality", "desc": "+%d max HP and heal that much", "values": [25, 25, 25], "color": Color(0.22, 0.72, 0.4)},
}
const MAX_ABILITY_LEVEL := 3

## One blessing is picked at the start of every run. It changes how the
## words are asked and gives a perk, so runs play differently.
## modes: how often each question style shows up.
const BLESSINGS := {
	"classic": {"name": "Classic", "desc": "Mostly German to English. Start with one free ability.", "modes": {"meaning": 7, "reverse": 2, "gap": 1}, "color": Color(0.5, 0.58, 0.68)},
	"reverse": {"name": "Mirror Run", "desc": "Cards show English, you pick the German. +40% XP.", "modes": {"meaning": 1, "reverse": 8, "gap": 1}, "color": Color(0.2, 0.5, 0.92)},
	"sentence": {"name": "Story Run", "desc": "Fill the gap in real sentences. +30% damage.", "modes": {"meaning": 3, "reverse": 2, "gap": 6}, "color": Color(0.62, 0.32, 0.88)},
	"glass": {"name": "Glass Cannon", "desc": "+60% damage but only 60 max HP.", "modes": {"meaning": 5, "reverse": 3, "gap": 2}, "color": Color(0.86, 0.26, 0.2)},
	"fire": {"name": "Wildfire", "desc": "Start with Kindling, and every new card might be FIRE.", "modes": {"meaning": 5, "reverse": 3, "gap": 2}, "color": Color(0.96, 0.5, 0.1)},
	"big_deck": {"name": "Big Deck", "desc": "Start with 4 extra words. Wrong answers hurt less.", "modes": {"meaning": 5, "reverse": 3, "gap": 2}, "color": Color(0.22, 0.72, 0.4)},
	"speed": {"name": "Speed Run", "desc": "Start with Quick Draw 2. Enemies act a little faster.", "modes": {"meaning": 6, "reverse": 3, "gap": 1}, "color": Color(0.3, 0.85, 0.85)},
}

## Enemy looks and stats, relative to the wave's base numbers.
## cd: how many of your cards before it attacks.
const ENEMIES := {
	"slime": {"name": "Slime", "color": Color(0.35, 0.75, 0.4), "hp": 1.0, "atk": 1.0, "cd": 3},
	"bat": {"name": "Bat", "color": Color(0.5, 0.35, 0.7), "hp": 0.6, "atk": 0.7, "cd": 2},
	"goblin": {"name": "Goblin", "color": Color(0.7, 0.5, 0.25), "hp": 0.9, "atk": 1.2, "cd": 3},
	"golem": {"name": "Golem", "color": Color(0.55, 0.55, 0.6), "hp": 1.7, "atk": 1.5, "cd": 4},
	"imp": {"name": "Imp", "color": Color(0.85, 0.3, 0.3), "hp": 0.75, "atk": 0.9, "cd": 2},
}
const BOSSES := [
	{"name": "Ogre", "color": Color(0.75, 0.3, 0.3)},
	{"name": "Witch", "color": Color(0.45, 0.25, 0.6)},
	{"name": "Dragon", "color": Color(0.2, 0.55, 0.35)},
]
## Every 5th wave is a boss.
const BOSS_EVERY := 5


static func ability_text(id: String, level: int) -> String:
	var ability: Dictionary = ABILITIES[id]
	return ability.desc % ability.values[clampi(level, 1, MAX_ABILITY_LEVEL) - 1]


static func ability_value(id: String, level: int) -> float:
	if level <= 0:
		return 0.0
	return float(ABILITIES[id].values[mini(level, MAX_ABILITY_LEVEL) - 1])


## A random key from a {key: weight} table.
static func weighted_pick(weights: Dictionary) -> String:
	var total := 0.0
	for key in weights:
		total += float(weights[key])
	var roll := randf() * total
	for key in weights:
		roll -= float(weights[key])
		if roll <= 0.0:
			return key
	return weights.keys().back()


static func random_card_type(bias := "") -> String:
	var weights := {}
	for key in CARD_TYPES:
		weights[key] = CARD_TYPES[key].weight
	if bias != "" and weights.has(bias):
		weights[bias] += 4
	return weighted_pick(weights)
