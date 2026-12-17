class_name GameData
extends RefCounted
## All the tuning tables for a run: card types, abilities, run blessings and
## enemies. Kept in one place so balancing never means hunting through code.

## What a card does when its word is answered correctly.
## weight: how often a new card rolls this type.
const CARD_TYPES := {
	"strike": {"help": "One strong hit on the enemy in front, for 100% of your ATK.", "name": "STRIKE", "info": "Hit the front enemy", "color": Color(0.86, 0.26, 0.2), "weight": 6},
	"sweep": {"help": "Hits every enemy at once for 50% of your ATK. Best against groups.", "name": "SWEEP", "info": "50% to every enemy", "color": Color(0.2, 0.5, 0.92), "weight": 3},
	"flurry": {"help": "Three fast hits on the front enemy, each 45% of your ATK (135% in total). Every hit can crit or burn on its own.", "name": "FLURRY", "info": "3 quick hits of 45%", "color": Color(0.62, 0.32, 0.88), "weight": 3},
	"fire": {"help": "Hits the front enemy for 70% of your ATK and sets it on fire. It then burns for 3 turns.", "name": "FIRE", "info": "70% hit + burn 3 turns", "color": Color(0.96, 0.5, 0.1), "weight": 2},
	"guard": {"help": "Gives you a shield worth 80% of your ATK, plus a light 30% hit. Shield soaks up damage before your HP does, and falls away when the round ends.", "name": "GUARD", "info": "Shield + a light hit", "color": Color(0.5, 0.58, 0.68), "weight": 2},
	"charge": {"help": "Deals no damage itself, but your next right answer deals double.", "name": "CHARGE", "info": "Your next card x2", "color": Color(0.93, 0.76, 0.14), "weight": 2},
}

## Abilities offered on level up. Every ability goes to level 3.
## values: the number used at level 1, 2 and 3. desc: formatted with it.
const ABILITIES := {
	"sharp": {"name": "Sharp Mind", "desc": "All your cards and weapons deal +%d%% damage.", "values": [20, 40, 60], "color": Color(0.86, 0.26, 0.2)},
	"streak": {"name": "Hot Streak", "desc": "A streak is right answers in a row. Each one normally adds +10%% damage. This adds another +%d%% per answer.", "values": [5, 10, 15], "color": Color(0.96, 0.5, 0.1)},
	"thorns": {"name": "Thorns", "desc": "When an enemy hits you, it takes %d%% of that hit back as damage.", "values": [40, 80, 120], "color": Color(0.35, 0.6, 0.25)},
	"kindling": {"name": "Kindling", "desc": "Every hit has a %d%% chance to set the enemy on fire. A burning enemy loses HP on each of the next 3 turns.", "values": [15, 30, 45], "color": Color(0.96, 0.5, 0.1)},
	"thunder": {"name": "Thunder", "desc": "On every 4th right answer, lightning hits all enemies for %d%% of your ATK.", "values": [60, 110, 160], "color": Color(0.95, 0.85, 0.25)},
	"second_wind": {"name": "Second Wind", "desc": "A wrong answer normally does nothing. With this, the card still hits for %d%% of its damage.", "values": [30, 55, 80], "color": Color(0.5, 0.75, 0.9)},
	"crit": {"name": "Critical Eye", "desc": "Every hit has a %d%% chance to be a critical hit, which deals double damage.", "values": [12, 24, 36], "color": Color(0.95, 0.3, 0.55)},
	"quick": {"name": "Quick Draw", "desc": "Answer in under 2.5 seconds and that card deals +%d%% damage.", "values": [25, 50, 80], "color": Color(0.3, 0.85, 0.85)},
	"iron": {"name": "Iron Skin", "desc": "You start every round with %d shield. Shield soaks up damage before your HP does, and falls away when the round ends.", "values": [12, 24, 40], "color": Color(0.5, 0.58, 0.68)},
	"brain": {"name": "Big Brain", "desc": "Enemies give +%d%% XP, so you level up faster.", "values": [30, 60, 100], "color": Color(0.62, 0.32, 0.88)},
	"chain": {"name": "Chain Master", "desc": "A chain is the same card type played twice or more in a row. It normally adds +25%% each time. This adds another +%d%%.", "values": [25, 50, 80], "color": Color(0.2, 0.5, 0.92)},
	"echo": {"name": "Echo", "desc": "Each card you answer right has a %d%% chance to fire a second time for free.", "values": [12, 24, 36], "color": Color(0.85, 0.85, 0.95)},
	"vitality": {"name": "Vitality", "desc": "Your max HP goes up by %d. It doesn't heal you, but boss heals grow with it.", "values": [25, 25, 25], "color": Color(0.22, 0.72, 0.4)},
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

## Enemy looks and stats, relative to the round's base numbers.
## moves: how often it picks each attack (see ATTACKS).
const ENEMIES := {
	"slime": {"name": "Slime", "color": Color(0.35, 0.75, 0.4), "hp": 1.0, "atk": 1.0, "moves": {"light": 4, "medium": 4, "heavy": 2}},
	"bat": {"name": "Bat", "color": Color(0.5, 0.35, 0.7), "hp": 0.6, "atk": 0.7, "moves": {"light": 7, "medium": 3, "heavy": 0}},
	"goblin": {"name": "Goblin", "color": Color(0.7, 0.5, 0.25), "hp": 0.9, "atk": 1.2, "moves": {"light": 4, "medium": 4, "heavy": 2}},
	"golem": {"name": "Golem", "color": Color(0.55, 0.55, 0.6), "hp": 1.7, "atk": 1.5, "moves": {"light": 1, "medium": 3, "heavy": 6}},
	"imp": {"name": "Imp", "color": Color(0.85, 0.3, 0.3), "hp": 0.75, "atk": 0.9, "moves": {"light": 6, "medium": 3, "heavy": 1}},
}

## Enemy attacks. Every time an enemy has attacked it picks its next move:
## a light hit next turn, a medium hit in 2 turns or a heavy hit in 3. The
## longer the wait, the harder it hits, so you can race to kill it first.
## mult is times the enemy's light hit.
const ATTACKS := {
	"light": {"name": "Hit", "turns": 1, "mult": 1.0, "color": Color(0.3, 0.26, 0.5)},
	"medium": {"name": "Smash", "turns": 2, "mult": 2.5, "color": Color(0.85, 0.5, 0.15)},
	"heavy": {"name": "HEAVY", "turns": 3, "mult": 4.5, "color": Color(0.9, 0.22, 0.25)},
}
## An enemy's light hit, as a share of its round's attack number. Picked so
## the average damage per turn stays near the old one-hit-every-3-turns.
const LIGHT_HIT := 0.25

## Bosses. Rounds 5 and 15 are mini bosses, round 10 a big boss and round
## 20, the last of the level, the final boss. Bosses bring escorts: weaker
## enemies of the listed kinds that stand in front of them.
##   hp, atk: times a normal enemy of that round.
##   escorts: [fewest, most] escorts.  scale: drawn size.
##   coins, xp: dropped when the boss dies.
const BOSS_TIERS := {
	"mini": {"label": "MINI BOSS", "hp": 2.0, "atk": 1.15, "escorts": [0, 1], "scale": 1.9, "coins": 20, "xp": 25.0,
		"moves": {"light": 4, "medium": 4, "heavy": 2}},
	"big": {"label": "BIG BOSS", "hp": 4.0, "atk": 1.8, "escorts": [1, 2], "scale": 2.2, "coins": 30, "xp": 35.0,
		"moves": {"light": 3, "medium": 4, "heavy": 3}},
	"final": {"label": "FINAL BOSS", "hp": 5.5, "atk": 2.25, "escorts": [2, 2], "scale": 2.25, "coins": 30, "xp": 40.0,
		"moves": {"light": 3, "medium": 3, "heavy": 4}},
}
const MINI_BOSSES := [
	{"name": "Goblin Chief", "kind": "goblin", "color": Color(0.8, 0.45, 0.15), "escorts": ["goblin", "bat"]},
	{"name": "Stone Golem", "kind": "golem", "color": Color(0.5, 0.5, 0.62), "escorts": ["slime", "imp"]},
	{"name": "Imp Lord", "kind": "imp", "color": Color(0.7, 0.15, 0.3), "escorts": ["imp", "bat"]},
]
const BIG_BOSSES := [
	{"name": "Ogre", "kind": "ogre", "color": Color(0.75, 0.3, 0.3), "escorts": ["goblin", "golem"]},
	{"name": "Witch", "kind": "witch", "color": Color(0.45, 0.25, 0.6), "escorts": ["bat", "imp"]},
]
const FINAL_BOSSES := [
	{"name": "Dragon", "kind": "dragon", "color": Color(0.2, 0.55, 0.35), "escorts": ["imp", "golem", "bat"]},
]
## Escorts are this much of a normal enemy's HP and attack.
const ESCORT_HP := 0.45
const ESCORT_ATK := 0.6
## Every 5th round is a boss.
const BOSS_EVERY := 5


## "" for a normal round, else "mini", "big" or "final".
static func boss_tier(round_in_level: int) -> String:
	if round_in_level % BOSS_EVERY != 0:
		return ""
	if round_in_level >= ROUNDS_PER_LEVEL:
		return "final"
	return "big" if round_in_level % (BOSS_EVERY * 2) == 0 else "mini"


## --- Encounters and coins -------------------------------------------------
## Between bosses there are 4 normal fights. After the 2nd or 3rd of them
## (picked at random) comes an encounter. Coins drop from enemies and are
## spent in encounters. They belong to this run only and are gone when it
## ends, unlike gold.
## Coins a normal round drops, split between its enemies, and per escort.
const ROUND_COINS := 8
const ESCORT_COINS := 3
const ENCOUNTERS := {
	"merchant": {"name": "Merchant", "weight": 4, "color": Color(0.95, 0.75, 0.25),
		"text": "A travelling merchant opens a cart full of wares."},
	"stranger": {"name": "Stranger", "weight": 2, "color": Color(0.55, 0.7, 0.95),
		"text": "A hooded stranger waves you over to the side of the road."},
	"ruins": {"name": "Ruins", "weight": 2, "color": Color(0.6, 0.55, 0.45),
		"text": "Crumbling ruins. Something glints between the stones."},
	"library": {"name": "Old Library", "weight": 2, "color": Color(0.45, 0.8, 0.6),
		"text": "Dusty shelves full of old word books."},
}
## Merchant prices in coins. The stranger sells one of these at half price.
const PRICES := {"card_up": 15, "word": 25, "skill_up": 30, "skill_new": 45}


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


## Weapons fire on their own while you answer. Most charge up with right
## answers ("every": how many), some fire on every card you play.
## You can carry MAX_WEAPONS. Each goes to Lv 5. Two weapons at Lv 3+ that
## belong together can be fused into one evolved weapon.
## values: [count, percent] per level, used by the weapon code.
const MAX_WEAPONS := 4
const MAX_WEAPON_LEVEL := 5
const WEAPONS := {
	"sky_lightning": {"name": "Sky Lightning", "every": 3, "color": Color(1, 0.95, 0.4),
		"desc": "Every 3 right answers, %d lightning bolt(s) fall on random enemies for %d%% of your ATK each.",
		"values": [[1, 80], [2, 90], [2, 115], [3, 125], [4, 145]]},
	"chain_bolt": {"name": "Thunderbolt", "every": 4, "color": Color(0.55, 0.85, 1),
		"desc": "Every 4 right answers, a bolt jumps from enemy to enemy %d times, for %d%% of your ATK per jump.",
		"values": [[2, 70], [3, 80], [3, 100], [4, 110], [5, 130]]},
	"meteor": {"name": "Meteor", "every": 5, "color": Color(1, 0.45, 0.15),
		"desc": "Every 5 right answers, a meteor hits the front enemy for %d%% of your ATK. The others take %d%% of that.",
		"values": [[250, 40], [300, 45], [360, 50], [430, 60], [520, 70]]},
	"boomerang": {"name": "Boomerang", "every": 0, "color": Color(0.85, 0.65, 0.35),
		"desc": "Each right answer has a %d%% chance to throw it. It hits every enemy on the way out and on the way back, for %d%% of your ATK each time.",
		"values": [[30, 35], [40, 40], [50, 45], [60, 50], [70, 60]]},
	"poison": {"name": "Poison Cloud", "every": 3, "color": Color(0.55, 0.9, 0.3),
		"desc": "Every 3 right answers, poison all enemies for %d turns. They lose %d%% of your ATK each turn, and new doses add up.",
		"values": [[4, 25], [4, 30], [5, 40], [5, 50], [6, 60]]},
	"frost": {"name": "Frost Orb", "every": 4, "color": Color(0.6, 0.9, 1),
		"desc": "Every 4 right answers, freeze the front enemy so its next attack comes %d turn(s) later, and hit it for %d%% of your ATK.",
		"values": [[1, 80], [1, 100], [2, 110], [2, 130], [3, 150]]},
	"blades": {"name": "Spinning Blades", "every": 0, "color": Color(0.8, 0.8, 0.9),
		"desc": "After every card you play, %d blade(s) hit all enemies for %d%% of your ATK.",
		"values": [[1, 15], [1, 22], [2, 20], [2, 26], [3, 28]]},
	"ghost_sword": {"name": "Ghost Sword", "every": 0, "color": Color(0.75, 0.6, 1),
		"desc": "Your STRIKE and FLURRY cards add %d extra ghost slash(es), each %d%% of your ATK.",
		"values": [[1, 50], [2, 50], [2, 65], [3, 70], [4, 80]]},
	"holy": {"name": "Holy Light", "every": 5, "color": Color(1, 0.95, 0.7),
		"desc": "Every 5 right answers, you gain a shield worth %d%% of your ATK. It also hits every enemy for %d%% of your ATK.",
		"values": [[80, 30], [110, 40], [140, 50], [180, 60], [230, 75]]},
	"laser": {"name": "Laser Beam", "every": 6, "color": Color(1, 0.3, 0.4),
		"desc": "Every 6 right answers, a laser fires %d time(s) through all enemies for %d%% of your ATK.",
		"values": [[1, 200], [1, 250], [2, 160], [2, 200], [3, 190]]},
	"drone": {"name": "Battle Drone", "every": 0, "color": Color(0.5, 0.95, 0.75),
		"desc": "After every card, even a wrong answer, the drone fires %d shot(s) of %d%% of your ATK at random enemies.",
		"values": [[1, 30], [2, 28], [2, 36], [3, 38], [4, 42]]},
	"black_hole": {"name": "Black Hole", "every": 7, "color": Color(0.6, 0.35, 0.9),
		"desc": "Every 7 right answers, every enemy loses %d%% of its current HP, plus %d%% of your ATK. Great against bosses.",
		"values": [[10, 50], [13, 60], [16, 70], [20, 85], [25, 100]]},
}

## Evolved weapons. Offered on level up when you own both parts at Lv 3+.
const FUSIONS := {
	"storm_god": {"name": "Storm God", "parts": ["sky_lightning", "chain_bolt"], "every": 2, "color": Color(0.8, 0.95, 1),
		"desc": "Every 2 right answers, 5 sky bolts fall. Each hits for 130% of your ATK and jumps to a second enemy."},
	"plague_comet": {"name": "Plague Comet", "parts": ["meteor", "poison"], "every": 4, "color": Color(0.7, 1, 0.3),
		"desc": "Every 4 right answers, a toxic comet hits the front enemy for 450% of your ATK and poisons all enemies for 6 turns."},
	"frost_laser": {"name": "Absolute Zero", "parts": ["frost", "laser"], "every": 4, "color": Color(0.5, 0.95, 1),
		"desc": "Every 4 right answers, an ice beam hits all enemies for 300% of your ATK and delays their attacks by 2 turns."},
	"blade_storm": {"name": "Blade Storm", "parts": ["boomerang", "blades"], "every": 0, "color": Color(0.95, 0.85, 0.6),
		"desc": "After every card you play, blades hit all enemies 3 times for 40% of your ATK."},
	"mech_swarm": {"name": "Mech Swarm", "parts": ["drone", "ghost_sword"], "every": 0, "color": Color(0.6, 1, 0.9),
		"desc": "After every card, 6 drones fire for 45% of your ATK each, and every STRIKE card is copied 3 times."},
	"eclipse": {"name": "Eclipse", "parts": ["holy", "black_hole"], "every": 5, "color": Color(1, 0.8, 0.4),
		"desc": "Every 5 right answers, every enemy loses 25% of its HP and you gain that much shield."},
}

## Wild run-changing relics. Pick one after every boss.
const RELICS := {
	"twin_souls": {"name": "Twin Souls", "desc": "Every card you answer right fires twice. In return, enemies have +50% HP.", "color": Color(0.85, 0.85, 1)},
	"glass_dice": {"name": "Loaded Dice", "desc": "+25% chance for a critical hit, and critical hits deal 4 times the damage instead of double.", "color": Color(0.95, 0.3, 0.55)},
	"berserker": {"name": "Berserker Blood", "desc": "The lower your HP, the more damage (up to +150%).", "color": Color(0.8, 0.1, 0.15)},
	"chain_reaction": {"name": "Chain Reaction", "desc": "Enemies explode when they die, hitting the others for 50% of their max HP.", "color": Color(1, 0.55, 0.1)},
	"overclock": {"name": "Overclock", "desc": "Every weapon needs 1 fewer right answer to fire.", "color": Color(0.3, 0.85, 0.85)},
	"endless": {"name": "Endless Streak", "desc": "Your streak bonus keeps growing past 15, and a wrong answer only halves your streak instead of ending it.", "color": Color(1, 0.75, 0.3)},
	"time_warp": {"name": "Time Warp", "desc": "Enemies wait 1 more card before every attack.", "color": Color(0.6, 0.5, 1)},
	"golden": {"name": "Golden Deck", "desc": "Every card in your deck levels up right now (+50% each).", "color": Color(0.95, 0.8, 0.3)},
	"lucky": {"name": "Four-Leaf Clover", "desc": "Level ups offer 4 choices instead of 3.", "color": Color(0.3, 0.85, 0.4)},
}


static func weapon_text(id: String, level: int) -> String:
	if FUSIONS.has(id):
		return FUSIONS[id].desc
	var w: Dictionary = WEAPONS[id]
	var v: Array = w.values[clampi(level, 1, MAX_WEAPON_LEVEL) - 1]
	return w.desc % v


static func weapon_info(id: String) -> Dictionary:
	return FUSIONS[id] if FUSIONS.has(id) else WEAPONS[id]


## Permanent perks. Beating a boss lets you pick one, and it stays for
## every future run (saved with your word progress). Each can be taken
## up to MAX_PERK_LEVEL times. value: how much one level gives.
const MAX_PERK_LEVEL := 10
const PERKS := {
	"tough": {"name": "Tough", "desc": "+%d max HP at the start of every run.", "value": 10, "color": Color(0.22, 0.72, 0.4)},
	"might": {"name": "Might", "desc": "+%d ATK at the start of every run.", "value": 1, "color": Color(0.86, 0.26, 0.2)},
	"scholar": {"name": "Scholar", "desc": "+%d%% XP from enemies in every run.", "value": 8, "color": Color(0.62, 0.32, 0.88)},
	"armor": {"name": "Armor", "desc": "Start every round with %d shield in every run.", "value": 4, "color": Color(0.5, 0.58, 0.68)},
	"recovery": {"name": "Recovery", "desc": "Heal %d%% more of your max HP after every boss.", "value": 3, "color": Color(0.3, 0.85, 0.6)},
	"keen": {"name": "Keen Eye", "desc": "+%d%% chance for a critical hit (double damage) in every run.", "value": 3, "color": Color(0.95, 0.3, 0.55)},
}


static func perk_text(id: String, level: int) -> String:
	return PERKS[id].desc % (PERKS[id].value * level)


## The word decks that ship with the game. Decks the player imports or
## downloads are added by DeckLibrary. Each deck keeps its own best wave. language: used in prompts like "Say it in German".
const DECKS := {
	"german_basics": {"name": "German Basics", "language": "German", "path": "res://decks/german_basics.csv",
		"desc": "Hello, thank you, family, food and everyday verbs.", "color": Color(0.86, 0.26, 0.2)},
	"german_food_travel": {"name": "German Food & Travel", "language": "German", "path": "res://decks/german_food_travel.csv",
		"desc": "Order food, pay the bill and find the train station.", "color": Color(0.96, 0.6, 0.15)},
	"spanish_basics": {"name": "Spanish Basics", "language": "Spanish", "path": "res://decks/spanish_basics.csv",
		"desc": "Hola! The first 30 words for getting around in Spanish.", "color": Color(0.95, 0.75, 0.15)},
	"german_b1_work": {"name": "German B1: Work & Study", "language": "German", "path": "res://decks/german_b1_work.csv",
		"desc": "Applications, interviews, contracts and life at the office.", "color": Color(0.24, 0.45, 0.85)},
	"german_b1_opinions": {"name": "German B1: Opinions", "language": "German", "path": "res://decks/german_b1_opinions.csv",
		"desc": "Say what you think: obwohl, trotzdem, deshalb and feelings.", "color": Color(0.55, 0.3, 0.8)},
	"german_b1_everyday": {"name": "German B1: Everyday Life", "language": "German", "path": "res://decks/german_b1_everyday.csv",
		"desc": "Health, renting a flat, neighbours and the environment.", "color": Color(0.2, 0.65, 0.6)},
	"dutch_b2": {"name": "Dutch B2", "language": "Dutch", "path": "res://decks/dutch_b2.csv",
		"desc": "Debate and discuss: society, policy, ondanks and bovendien.", "color": Color(0.95, 0.5, 0.1)},
	"vietnamese_basics": {"name": "Vietnamese Basics", "language": "Vietnamese", "path": "res://decks/vietnamese_basics.csv",
		"desc": "Xin chào! Greetings, family, numbers and first verbs.", "color": Color(0.85, 0.15, 0.2)},
	"vietnamese_food": {"name": "Vietnamese Food", "language": "Vietnamese", "path": "res://decks/vietnamese_food.csv",
		"desc": "Phở, bánh mì and cà phê: order and pay like a local.", "color": Color(0.3, 0.7, 0.3)},
	"vietnamese_travel": {"name": "Vietnamese Travel", "language": "Vietnamese", "path": "res://decks/vietnamese_travel.csv",
		"desc": "Buses, motorbikes, directions and finding your hotel.", "color": Color(0.95, 0.8, 0.2)},
}
const DEFAULT_DECK := "german_basics"


## Reads a deck CSV. See DeckLibrary for the format.
static func load_deck(path: String) -> Array[Dictionary]:
	return DeckLibrary.load_cards(path)


## --- Levels ---------------------------------------------------------------
## The game is played in global levels, 1 to MAX_LEVEL, the same whatever
## deck you pick. A level is ROUNDS_PER_LEVEL rounds with a boss every
## BOSS_EVERY rounds, so the rounds climb in steps of 20: level 1 is rounds
## 1-20, level 2 is rounds 21-40 and so on. Beat the last boss and the next
## level unlocks, so quitting after that starts you at the next round. Lose
## and you try the same level again. There is no energy: play as you like.
const MAX_LEVEL := 100
const ROUNDS_PER_LEVEL := 20
## Beating a boss heals this share of your max HP. It is the only heal.
const BOSS_HEAL := 0.25


## The round number counted over every level: round 3 of level 2 is 23.
static func global_round(level: int, round_in_level: int) -> int:
	return (level - 1) * ROUNDS_PER_LEVEL + round_in_level


## How much stronger (HP and attack) enemies are on each level. Two parts:
## an early climb that soaks up the perks and gear a player collects over
## the first hundred or so levels (it levels off at 7x), and a steady
## growth of 2.5% per level that training keeps up with.
## Level 1: x1, 10: x2.3, 50: x15, 100: x67, 200: x920, 500: x1.6M.
## Tuned with the autoplay bot (85% right, random picks, best gear worn,
## all gold on training): it wins ~90% of levels 1-40, ~65-80% after that,
## slowly getting harder; lucky gear drops can push that up to ~100%.
const LEVEL_GROWTH := 1.025
## Enemies on level 1 compared with the old endless mode. A bit below 1 so
## the first levels are friendly.
const BASE_DIFFICULTY := 0.9
const EARLY_CLIMB := 6.0
const EARLY_LEVELS := 60.0


static func level_mult(level: int) -> float:
	var l := float(clampi(level, 1, MAX_LEVEL) - 1)
	return BASE_DIFFICULTY * pow(LEVEL_GROWTH, l) * (1.0 + EARLY_CLIMB * (1.0 - exp(-l / EARLY_LEVELS)))


## Gold grows with the level, so training keeps pace with the enemies.
static func level_gold_mult(level: int) -> float:
	return level_mult(level)


## --- Training -------------------------------------------------------------
## Gold buys training levels that last forever and never stop. This is how
## the hero keeps up with levels in the hundreds, where gear and perks are
## long maxed out. Each level multiplies the stat by TRAINING_STEP and costs
## a bit more than the last.
const TRAINING := {
	"atk": {"name": "Strength", "desc": "+3% ATK in every run, for good", "color": Color(0.86, 0.26, 0.2)},
	"hp": {"name": "Vitality", "desc": "+3% max HP and shield in every run, for good", "color": Color(0.22, 0.72, 0.4)},
}
const TRAINING_STEP := 1.03
## Each training level costs this much more than the last. A little faster
## than TRAINING_STEP and the gold growth, so the levels slowly pull ahead of
## the hero: the game gets a bit harder the further you go, and lucky gear
## drops can make up the difference.
const TRAINING_COST_GROWTH := 1.0305
const TRAINING_BASE_COST := 2000.0


static func training_mult(training_level: int) -> float:
	return pow(TRAINING_STEP, training_level)


## Gold for the next training level when you are at `training_level`.
static func training_cost(training_level: int) -> int:
	return roundi(TRAINING_BASE_COST * pow(TRAINING_COST_GROWTH, training_level))


## Big numbers in short form: 950, 12.3K, 4.5M, 1.2B.
static func short(value: float) -> String:
	var v := absf(value)
	var sign := "-" if value < 0 else ""
	if v < 10000:
		return sign + str(roundi(v))
	for unit in [[1e12, "T"], [1e9, "B"], [1e6, "M"], [1e3, "K"]]:
		if v >= unit[0]:
			var n: float = v / unit[0]
			return sign + ("%.1f%s" % [n, unit[1]] if n < 100 else "%d%s" % [int(n), unit[1]])
	return sign + str(roundi(v))
