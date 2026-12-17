class_name Equipment
extends RefCounted
## Gear the player keeps between runs. Gear drops at the end of every run.
## Every piece has a tier. Three of the same item at the same tier merge
## into one of the next tier, which is much stronger.
##
## stats keys:
##   atk: flat ATK        hp: flat max HP      shield: shield every wave
##   crit: % crit chance  xp: % more XP        damage: % more damage
##   heal: % more of max HP healed after each boss

const SLOTS := ["weapon", "helmet", "armor", "boots", "charm", "pet"]
const SLOT_NAMES := {"weapon": "Weapon", "helmet": "Helmet", "armor": "Armor", "boots": "Boots", "charm": "Charm", "pet": "Pet"}

## Each tier multiplies the item's stats.
const TIERS := [
	{"name": "Common", "color": Color(0.62, 0.65, 0.7), "mult": 1.0},
	{"name": "Rare", "color": Color(0.3, 0.6, 1.0), "mult": 1.6},
	{"name": "Epic", "color": Color(0.72, 0.4, 1.0), "mult": 2.5},
	{"name": "Legendary", "color": Color(1.0, 0.72, 0.2), "mult": 3.8},
	{"name": "Mythic", "color": Color(1.0, 0.3, 0.3), "mult": 5.5},
	{"name": "Ancient", "color": Color(0.2, 0.92, 0.72), "mult": 8.0},
	{"name": "Divine", "color": Color(1.0, 0.45, 0.85), "mult": 11.5},
	{"name": "Cosmic", "color": Color(0.55, 0.92, 1.0), "mult": 16.5},
]
const MAX_TIER := 7
## From this tier up, gear glows (tiles, chest openings).
const SHINY_TIER := 3
const MERGE_COUNT := 3

const STAT_TEXT := {
	"atk": "+%d ATK", "hp": "+%d max HP", "shield": "+%d shield every round",
	"crit": "+%d%% crit chance", "xp": "+%d%% XP", "damage": "+%d%% damage",
	"heal": "Heal +%d%% after each boss",
}

## Base items, at Common tier. Pets: kind is what they do, every is how
## many right answers between actions, power is a percent (of ATK for
## attacks and shields) that grows with the tier.
const ITEMS := {
	# Weapons
	"iron_sword": {"name": "Sword", "slot": "weapon", "color": Color(0.8, 0.82, 0.88), "stats": {"atk": 3, "crit": 2}},
	"battle_axe": {"name": "Battle Axe", "slot": "weapon", "color": Color(0.6, 0.62, 0.68), "stats": {"atk": 5}},
	"magic_staff": {"name": "Magic Staff", "slot": "weapon", "color": Color(0.55, 0.4, 0.95), "stats": {"atk": 2, "xp": 10}},
	# Helmets
	"iron_helm": {"name": "Iron Helm", "slot": "helmet", "color": Color(0.7, 0.72, 0.78), "stats": {"hp": 10, "shield": 2}},
	"wizard_hat": {"name": "Wizard Hat", "slot": "helmet", "color": Color(0.35, 0.3, 0.8), "stats": {"hp": 5, "xp": 10}},
	"crown": {"name": "Crown", "slot": "helmet", "color": Color(1, 0.8, 0.2), "stats": {"crit": 3, "xp": 5}},
	# Armor
	"chainmail": {"name": "Chainmail", "slot": "armor", "color": Color(0.62, 0.66, 0.72), "stats": {"hp": 20}},
	"knight_plate": {"name": "Knight Plate", "slot": "armor", "color": Color(0.85, 0.87, 0.92), "stats": {"hp": 12, "shield": 4}},
	"shadow_cloak": {"name": "Shadow Cloak", "slot": "armor", "color": Color(0.3, 0.24, 0.42), "stats": {"crit": 4, "damage": 5}},
	# Boots
	"leather_boots": {"name": "Leather Boots", "slot": "boots", "color": Color(0.6, 0.4, 0.25), "stats": {"hp": 8, "heal": 2}},
	"swift_boots": {"name": "Swift Boots", "slot": "boots", "color": Color(0.3, 0.8, 0.85), "stats": {"crit": 2, "damage": 4}},
	"iron_boots": {"name": "Iron Boots", "slot": "boots", "color": Color(0.55, 0.57, 0.62), "stats": {"hp": 6, "shield": 3}},
	# Charms
	"heart_locket": {"name": "Heart Locket", "slot": "charm", "color": Color(0.95, 0.35, 0.5), "stats": {"hp": 8, "heal": 3}},
	"scholar_ring": {"name": "Scholar Ring", "slot": "charm", "color": Color(0.4, 0.8, 0.95), "stats": {"xp": 15}},
	"ruby_amulet": {"name": "Ruby Amulet", "slot": "charm", "color": Color(0.9, 0.15, 0.25), "stats": {"damage": 8}},
	# Pets
	"puppy": {"name": "Puppy", "slot": "pet", "color": Color(0.8, 0.6, 0.35), "stats": {},
		"pet": {"kind": "bite", "every": 4, "power": 50}},
	"owl": {"name": "Owl", "slot": "pet", "color": Color(0.65, 0.5, 0.35), "stats": {"xp": 5},
		"pet": {"kind": "swoop", "every": 5, "power": 25}},
	"turtle": {"name": "Turtle", "slot": "pet", "color": Color(0.35, 0.7, 0.4), "stats": {},
		"pet": {"kind": "shield", "every": 4, "power": 50}},
	"fox": {"name": "Fire Fox", "slot": "pet", "color": Color(1, 0.5, 0.2), "stats": {},
		"pet": {"kind": "fire", "every": 4, "power": 40}},
	"baby_dragon": {"name": "Baby Dragon", "slot": "pet", "color": Color(0.3, 0.75, 0.45), "stats": {},
		"pet": {"kind": "breath", "every": 5, "power": 40}},
}

## What a fresh profile starts with, all Common and equipped.
const STARTER_ITEMS := ["iron_sword", "chainmail"]

## Chance of each tier for a normal drop, and for a boss drop.
const DROP_WEIGHTS := {"0": 85, "1": 13, "2": 2}
const BOSS_DROP_WEIGHTS := {"1": 75, "2": 22, "3": 3}

## Chests sold in the store for gold. count: pieces inside. weights: the
## chance (in %) of each tier for every piece.
const CHESTS := {
	"wooden": {"name": "Wooden Chest", "price": 100, "count": 1, "color": Color(0.62, 0.42, 0.24),
		"weights": {"0": 80, "1": 18, "2": 2}},
	"silver": {"name": "Silver Chest", "price": 400, "count": 3, "color": Color(0.72, 0.76, 0.82),
		"weights": {"0": 45, "1": 45, "2": 9, "3": 1}},
	"golden": {"name": "Golden Chest", "price": 1500, "count": 5, "color": Color(1.0, 0.78, 0.25),
		"weights": {"1": 58, "2": 32, "3": 9, "4": 1}},
	"diamond": {"name": "Diamond Chest", "price": 6000, "count": 6, "color": Color(0.45, 0.88, 1.0),
		"weights": {"2": 55, "3": 33, "4": 10, "5": 2}},
}

## Body colors for the profile screen.
const SKINS := [
	Color(0.3, 0.55, 0.9), Color(0.86, 0.3, 0.3), Color(0.25, 0.7, 0.45), Color(0.95, 0.7, 0.2),
	Color(0.62, 0.35, 0.85), Color(0.95, 0.5, 0.65), Color(0.2, 0.75, 0.8), Color(0.45, 0.45, 0.5),
]


static func tier_color(tier: int) -> Color:
	return TIERS[clampi(tier, 0, MAX_TIER)].color


static func tier_name(tier: int) -> String:
	return TIERS[clampi(tier, 0, MAX_TIER)].name


## Every tier name in order, for help text: "Common, Rare, ... Cosmic".
static func tier_list() -> String:
	return ", ".join(PackedStringArray(TIERS.map(func(t: Dictionary) -> String: return t.name)))


## The item's stats at a tier.
static func stats_of(id: String, tier: int) -> Dictionary:
	var mult: float = TIERS[clampi(tier, 0, MAX_TIER)].mult
	var result := {}
	for key in ITEMS[id].stats:
		result[key] = maxi(1, roundi(ITEMS[id].stats[key] * mult))
	return result


## The pet's ability at a tier: power grows, and it acts one answer sooner
## from Legendary up, and one more from Divine up.
static func pet_of(id: String, tier: int) -> Dictionary:
	if not ITEMS[id].has("pet"):
		return {}
	var pet: Dictionary = ITEMS[id].pet.duplicate()
	pet.power = roundi(pet.power * TIERS[clampi(tier, 0, MAX_TIER)].mult)
	if tier >= 3:
		pet.every = maxi(2, pet.every - 1)
	if tier >= 6:
		pet.every = maxi(2, pet.every - 1)
	return pet


static func pet_text(pet: Dictionary) -> String:
	match pet.kind:
		"bite":
			return "Every %d right answers, bites the front enemy for %d%% of your ATK." % [pet.every, pet.power]
		"swoop":
			return "Every %d right answers, swoops over every enemy for %d%% of your ATK." % [pet.every, pet.power]
		"shield":
			return "Every %d right answers, gives you a shield worth %d%% of your ATK." % [pet.every, pet.power]
		"fire":
			return "Every %d right answers, a fire bite on the front enemy for %d%% of your ATK that sets it burning." % [pet.every, pet.power]
		"breath":
			return "Every %d right answers, breathes fire on every enemy for %d%% of your ATK and sets them burning." % [pet.every, pet.power]
	return ""


## All the lines that describe an item at a tier.
static func describe(id: String, tier: int) -> String:
	var lines: Array[String] = []
	var stats := stats_of(id, tier)
	for key in stats:
		lines.append(STAT_TEXT[key] % stats[key])
	var pet := pet_of(id, tier)
	if not pet.is_empty():
		lines.append(pet_text(pet))
	return "\n".join(PackedStringArray(lines))


## Adds up stats of item instances ({id, tier}).
static func total_stats(pieces: Array) -> Dictionary:
	var total := {}
	for key in STAT_TEXT:
		total[key] = 0
	for piece in pieces:
		if not ITEMS.has(piece.id):
			continue
		var stats := stats_of(piece.id, piece.tier)
		for key in stats:
			total[key] += stats[key]
	return total


## A random drop: {id, tier}.
static func roll_drop(boss := false) -> Dictionary:
	var weights := BOSS_DROP_WEIGHTS if boss else DROP_WEIGHTS
	var tier := int(GameData.weighted_pick(weights))
	return {"id": ITEMS.keys().pick_random(), "tier": tier}


## The pieces inside one chest: [{id, tier}].
static func roll_chest(chest_id: String) -> Array:
	var chest: Dictionary = CHESTS[chest_id]
	var result := []
	for i in chest.count:
		result.append({"id": ITEMS.keys().pick_random(), "tier": int(GameData.weighted_pick(chest.weights))})
	return result


## Gold for clearing a round. Boss rounds pay triple. A level has 20
## rounds, so each pays a little less than when it had 10.
static func wave_gold(wave: int) -> int:
	var gold := 5 + (3 * wave) / 2
	return gold * 3 if wave % GameData.BOSS_EVERY == 0 else gold
