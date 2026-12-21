class_name Talents
extends RefCounted
## Talents: permanent upgrades that stay for every future run. Clearing
## rounds drops gems. Gems and some gold buy one spin of the talent wheel
## on the Talents tab, and the wheel decides which talent you get. Landing
## on a talent you already own levels it up. Which talents you own, and
## your gems, are saved in the Profile.

## The three tiers. max: the highest level a talent of the tier reaches.
## slices: how many of the wheel's SLICES belong to the tier, which is the
## chance of landing on it (14 of 20 is 70%).
const TIERS := {
	"common": {"name": "Common", "color": Color(0.3, 0.72, 1.0), "max": 10, "slices": 14},
	"rare": {"name": "Rare", "color": Color(0.72, 0.4, 1.0), "max": 5, "slices": 5},
	"legendary": {"name": "Legendary", "color": Color(1.0, 0.72, 0.2), "max": 3, "slices": 1},
}
const TIER_ORDER := ["common", "rare", "legendary"]
const SLICES := 20
## Where each tier sits on the wheel, so the colours are spread around it.
const LEGENDARY_SLICES := [0]
const RARE_SLICES := [2, 6, 10, 14, 18]
## After this many spins in a row without a legendary, the next one is sure
## to be legendary.
const PITY := 30

## A spin costs this many gems on level 1, and one more every DRAW_STEP
## levels, up to DRAW_GEMS_MAX (see draw_gems). Gems don't grow with the
## level, so the top price stays close to what one cleared level gives. A
## spin also costs this much gold times the level's gold growth
## (GameData.level_gold_mult), a small share of what a level pays.
const DRAW_GEMS := 1
const DRAW_STEP := 5
const DRAW_GEMS_MAX := 8
const DRAW_GOLD := 30.0
## Every boss round drops a gem, and the final boss drops more, because the
## run ends there and a relic would be wasted. A normal round drops one with
## this chance (in %), plus the Gem Finder talent. About 8 gems for a
## cleared level.
const BOSS_GEMS := 1
const FINAL_BOSS_GEMS := 3
const GEM_CHANCE := 15.0

## id -> {name, desc (formatted with value * level), value, tier, color}.
## The six common talents are the old boss perks, with the same ids and
## numbers, so perk levels from older saves carry over.
const LIST := {
	"tough": {"name": "Tough", "tier": "common", "desc": "+%d max HP at the start of every run.", "value": 10, "color": Color(0.22, 0.72, 0.4)},
	"might": {"name": "Might", "tier": "common", "desc": "+%d ATK at the start of every run.", "value": 1, "color": Color(0.86, 0.26, 0.2)},
	"scholar": {"name": "Scholar", "tier": "common", "desc": "+%d%% XP from enemies in every run.", "value": 8, "color": Color(0.62, 0.32, 0.88)},
	"armor": {"name": "Armor", "tier": "common", "desc": "Start every round with %d shield in every run.", "value": 4, "color": Color(0.5, 0.58, 0.68)},
	"recovery": {"name": "Recovery", "tier": "common", "desc": "Heal %d%% more of your max HP after every boss.", "value": 3, "color": Color(0.3, 0.85, 0.6)},
	"keen": {"name": "Keen Eye", "tier": "common", "desc": "+%d%% chance for a critical hit (double damage) in every run.", "value": 3, "color": Color(0.95, 0.3, 0.55)},

	"fortune": {"name": "Fortune", "tier": "rare", "desc": "+%d%% gold from every round you clear.", "value": 10, "color": Color(1, 0.8, 0.25)},
	"gem_finder": {"name": "Gem Finder", "tier": "rare", "desc": "+%d%% chance to find a gem after a normal round.", "value": 3, "color": Color(1, 0.45, 0.8)},
	"mender": {"name": "Mender", "tier": "rare", "desc": "Heal %d%% of your max HP after every normal round.", "value": 1, "color": Color(0.4, 0.9, 0.55)},
	"pocket": {"name": "Pocket Money", "tier": "rare", "desc": "Start every run with %d coins to spend in encounters.", "value": 10, "color": Color(0.85, 0.6, 0.3)},

	"phoenix": {"name": "Second Life", "tier": "legendary", "desc": "Once per run, when you would die, you get back up with %d%% of your HP.", "value": 25, "color": Color(1, 0.55, 0.2)},
	"prodigy": {"name": "Head Start", "tier": "legendary", "desc": "Start every run with %d extra free skill picks.", "value": 1, "color": Color(0.4, 0.8, 1)},
	"slayer": {"name": "Giant Slayer", "tier": "legendary", "desc": "Your cards and weapons deal +%d%% damage to bosses.", "value": 15, "color": Color(0.9, 0.25, 0.3)},
}


## Gems for beating a boss. `final`: the last boss of the level.
static func boss_gems(final: bool) -> int:
	return FINAL_BOSS_GEMS if final else BOSS_GEMS


static func tier_of(id: String) -> String:
	return LIST[id].tier


static func tier_color(tier: String) -> Color:
	return TIERS[tier].color


static func max_level(id: String) -> int:
	return TIERS[LIST[id].tier].max


## What `level` levels of a talent give, as a sentence.
static func text(id: String, level: int) -> String:
	var t: Dictionary = LIST[id]
	var amount: int = t.value * maxi(level, 1)
	var s: String = t.desc % amount
	# "1 extra free skill picks" reads wrong.
	return s.replace("1 extra free skill picks", "1 extra free skill pick") if amount == 1 else s


static func value(id: String, level: int) -> float:
	return float(LIST[id].value * level)


## Every talent of a tier, in the order of LIST.
static func ids_of(tier: String) -> Array:
	return LIST.keys().filter(func(id: String) -> bool: return LIST[id].tier == tier)


## The talents of a tier that can still go up a level. `levels`: id -> level.
static func open_ids(tier: String, levels: Dictionary) -> Array:
	return ids_of(tier).filter(func(id: String) -> bool: return levels.get(id, 0) < max_level(id))


## True if any talent can still be drawn.
static func any_open(levels: Dictionary) -> bool:
	return TIER_ORDER.any(func(tier: String) -> bool: return not open_ids(tier, levels).is_empty())


## Gems for one spin on global level `level`: 1 on levels 1-5, 2 on levels
## 6-10, and so on, up to 8 from level 36.
static func draw_gems(level: int) -> int:
	return mini(DRAW_GEMS + (level - 1) / DRAW_STEP, DRAW_GEMS_MAX)


## The next level where a spin costs more gems, or 0 at the top price.
static func next_rise(level: int) -> int:
	return 0 if draw_gems(level) >= DRAW_GEMS_MAX else ((level - 1) / DRAW_STEP + 1) * DRAW_STEP + 1


## Gold for one spin on global level `level`.
static func draw_gold(level: int) -> int:
	return roundi(DRAW_GOLD * GameData.level_gold_mult(level))


## The tier a slice stands for when every talent of its own tier is maxed:
## the nearest tier below that still has room, or else the nearest above.
static func _open_tier(tier: String, levels: Dictionary) -> String:
	var at := TIER_ORDER.find(tier)
	for i in range(at, -1, -1):
		if not open_ids(TIER_ORDER[i], levels).is_empty():
			return TIER_ORDER[i]
	for i in range(at + 1, TIER_ORDER.size()):
		if not open_ids(TIER_ORDER[i], levels).is_empty():
			return TIER_ORDER[i]
	return ""


## The wheel for one spin: SLICES talent ids, one per slice. Every slice is
## as likely as any other, so what the wheel shows is the real chance. The
## talents of a tier are dealt over its slices in a random order. Empty if
## every talent is maxed.
static func build_wheel(levels: Dictionary) -> Array:
	if not any_open(levels):
		return []
	var decks := {}
	var wheel := []
	for i in SLICES:
		var tier := "legendary" if i in LEGENDARY_SLICES else ("rare" if i in RARE_SLICES else "common")
		tier = _open_tier(tier, levels)
		if not decks.has(tier) or decks[tier].is_empty():
			var ids := open_ids(tier, levels)
			ids.shuffle()
			decks[tier] = ids
		wheel.append(decks[tier].pop_back())
	return wheel


## Which slice of `wheel` a spin lands on. With `force_legendary` (the pity
## rule) it lands on a legendary slice if the wheel has one.
static func roll(wheel: Array, force_legendary := false) -> int:
	if force_legendary:
		var gold := range(wheel.size()).filter(func(i: int) -> bool: return tier_of(wheel[i]) == "legendary")
		if not gold.is_empty():
			return gold.pick_random()
	return randi() % wheel.size()
