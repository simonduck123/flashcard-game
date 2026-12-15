class_name Equipment
extends RefCounted
## Gear the player keeps between runs. Each item fits one slot and gives
## stats for every run. Pets also act in battle every few right answers.
## Items are bought with coins earned in runs.
##
## stats keys:
##   atk: flat ATK        hp: flat max HP      shield: shield every wave
##   crit: % crit chance  xp: % more XP        damage: % more damage
##   heal: % of max HP healed after each wave  coins: % more coins

const SLOTS := ["weapon", "helmet", "armor", "charm", "pet"]
const SLOT_NAMES := {"weapon": "Weapon", "helmet": "Helmet", "armor": "Armor", "charm": "Charm", "pet": "Pet"}

const RARITIES := {
	"common": {"name": "Common", "color": Color(0.7, 0.72, 0.76)},
	"rare": {"name": "Rare", "color": Color(0.3, 0.6, 1.0)},
	"epic": {"name": "Epic", "color": Color(0.72, 0.4, 1.0)},
	"legendary": {"name": "Legendary", "color": Color(1.0, 0.72, 0.2)},
}

const STAT_TEXT := {
	"atk": "+%d ATK", "hp": "+%d max HP", "shield": "+%d shield every wave",
	"crit": "+%d%% crit chance", "xp": "+%d%% XP", "damage": "+%d%% damage",
	"heal": "Heal +%d%% after each wave", "coins": "+%d%% coins",
}

## Pets: kind is what they do, every is how many right answers between
## actions, power is a percent (of ATK for attacks, of max HP for heals).
const ITEMS := {
	# Weapons
	"wooden_sword": {"name": "Wooden Sword", "slot": "weapon", "rarity": "common", "price": 0, "color": Color(0.72, 0.52, 0.3), "stats": {"atk": 2}},
	"iron_sword": {"name": "Iron Sword", "slot": "weapon", "rarity": "common", "price": 120, "color": Color(0.78, 0.8, 0.85), "stats": {"atk": 4}},
	"magic_staff": {"name": "Magic Staff", "slot": "weapon", "rarity": "rare", "price": 300, "color": Color(0.55, 0.4, 0.95), "stats": {"atk": 3, "xp": 15}},
	"battle_axe": {"name": "Battle Axe", "slot": "weapon", "rarity": "rare", "price": 380, "color": Color(0.6, 0.62, 0.68), "stats": {"atk": 7}},
	"flame_blade": {"name": "Flame Blade", "slot": "weapon", "rarity": "epic", "price": 850, "color": Color(1, 0.45, 0.15), "stats": {"atk": 8, "crit": 5}},
	"dragon_slayer": {"name": "Dragon Slayer", "slot": "weapon", "rarity": "legendary", "price": 2000, "color": Color(1, 0.8, 0.3), "stats": {"atk": 14, "crit": 8}},
	# Helmets
	"leather_cap": {"name": "Leather Cap", "slot": "helmet", "rarity": "common", "price": 80, "color": Color(0.6, 0.4, 0.25), "stats": {"hp": 10}},
	"wizard_hat": {"name": "Wizard Hat", "slot": "helmet", "rarity": "rare", "price": 280, "color": Color(0.35, 0.3, 0.8), "stats": {"xp": 20}},
	"iron_helm": {"name": "Iron Helm", "slot": "helmet", "rarity": "rare", "price": 320, "color": Color(0.7, 0.72, 0.78), "stats": {"hp": 20, "shield": 4}},
	"crown": {"name": "Crown of Wisdom", "slot": "helmet", "rarity": "legendary", "price": 1600, "color": Color(1, 0.8, 0.2), "stats": {"hp": 20, "xp": 30, "crit": 5}},
	# Armor
	"cloth_tunic": {"name": "Cloth Tunic", "slot": "armor", "rarity": "common", "price": 0, "color": Color(0.55, 0.65, 0.45), "stats": {"hp": 10}},
	"chainmail": {"name": "Chainmail", "slot": "armor", "rarity": "rare", "price": 260, "color": Color(0.62, 0.66, 0.72), "stats": {"hp": 30}},
	"shadow_cloak": {"name": "Shadow Cloak", "slot": "armor", "rarity": "epic", "price": 850, "color": Color(0.25, 0.2, 0.35), "stats": {"crit": 8, "damage": 10}},
	"knight_plate": {"name": "Knight Plate", "slot": "armor", "rarity": "epic", "price": 900, "color": Color(0.85, 0.87, 0.92), "stats": {"hp": 45, "shield": 8}},
	# Charms
	"lucky_coin": {"name": "Lucky Coin", "slot": "charm", "rarity": "common", "price": 150, "color": Color(1, 0.82, 0.25), "stats": {"coins": 25}},
	"heart_locket": {"name": "Heart Locket", "slot": "charm", "rarity": "rare", "price": 300, "color": Color(0.95, 0.35, 0.5), "stats": {"hp": 10, "heal": 5}},
	"scholar_ring": {"name": "Scholar Ring", "slot": "charm", "rarity": "rare", "price": 320, "color": Color(0.4, 0.8, 0.95), "stats": {"xp": 25}},
	"ruby_amulet": {"name": "Ruby Amulet", "slot": "charm", "rarity": "epic", "price": 900, "color": Color(0.9, 0.15, 0.25), "stats": {"damage": 15}},
	# Pets
	"puppy": {"name": "Puppy", "slot": "pet", "rarity": "common", "price": 200, "color": Color(0.8, 0.6, 0.35), "stats": {},
		"pet": {"kind": "bite", "every": 4, "power": 60}},
	"owl": {"name": "Owl", "slot": "pet", "rarity": "rare", "price": 420, "color": Color(0.65, 0.5, 0.35), "stats": {"xp": 10},
		"pet": {"kind": "heal", "every": 5, "power": 8}},
	"turtle": {"name": "Turtle", "slot": "pet", "rarity": "rare", "price": 420, "color": Color(0.35, 0.7, 0.4), "stats": {},
		"pet": {"kind": "shield", "every": 4, "power": 70}},
	"fox": {"name": "Fire Fox", "slot": "pet", "rarity": "epic", "price": 950, "color": Color(1, 0.5, 0.2), "stats": {},
		"pet": {"kind": "fire", "every": 3, "power": 55}},
	"baby_dragon": {"name": "Baby Dragon", "slot": "pet", "rarity": "legendary", "price": 2100, "color": Color(0.3, 0.75, 0.45), "stats": {"damage": 5},
		"pet": {"kind": "breath", "every": 4, "power": 75}},
}

## What you own on a fresh profile.
const STARTER_ITEMS := ["wooden_sword", "cloth_tunic"]

## Body colors for the character screen.
const SKINS := [
	Color(0.3, 0.55, 0.9), Color(0.86, 0.3, 0.3), Color(0.25, 0.7, 0.45), Color(0.95, 0.7, 0.2),
	Color(0.62, 0.35, 0.85), Color(0.95, 0.5, 0.65), Color(0.2, 0.75, 0.8), Color(0.45, 0.45, 0.5),
]


static func pet_text(pet: Dictionary) -> String:
	match pet.kind:
		"bite":
			return "Every %d right answers, bites the front enemy for %d%% of your ATK." % [pet.every, pet.power]
		"heal":
			return "Every %d right answers, heals you for %d%% of your max HP." % [pet.every, pet.power]
		"shield":
			return "Every %d right answers, gives you a shield worth %d%% of your ATK." % [pet.every, pet.power]
		"fire":
			return "Every %d right answers, a fire bite on the front enemy for %d%% of your ATK that sets it burning." % [pet.every, pet.power]
		"breath":
			return "Every %d right answers, breathes fire on every enemy for %d%% of your ATK and sets them burning." % [pet.every, pet.power]
	return ""


## All the lines that describe an item, for the shop and the character screen.
static func describe(id: String) -> String:
	var item: Dictionary = ITEMS[id]
	var lines: Array[String] = []
	for key in item.stats:
		lines.append(STAT_TEXT[key] % item.stats[key])
	if item.has("pet"):
		lines.append(pet_text(item.pet))
	return "\n".join(PackedStringArray(lines))


## Adds up the stats of every equipped item. `equipped`: slot -> item id.
static func total_stats(equipped: Dictionary) -> Dictionary:
	var total := {}
	for key in STAT_TEXT:
		total[key] = 0
	for slot in equipped:
		var id: String = equipped[slot]
		if not ITEMS.has(id):
			continue
		for key in ITEMS[id].stats:
			total[key] += ITEMS[id].stats[key]
	return total


static func rarity_color(id: String) -> Color:
	return RARITIES[ITEMS[id].rarity].color
