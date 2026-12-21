extends Node
## The player's profile, loaded once at startup (autoload "Profile").
## Holds everything that lasts between runs apart from word stats (those
## are in WordProgress): name and look, gold and gems, talents, the gear
## bag and what is equipped, the chosen deck, run history and settings.

signal changed

const PATH := "user://profile.cfg"
const HISTORY_SIZE := 20

var player_name := "Hero"
var skin := 0
var gold := 0
## Gems drop in runs and pay for spins of the talent wheel. See Talents.
var gems := 0
## Talent id -> level. Talents last forever and work in every run.
var talents := {}
## Spins in a row that did not land on a legendary talent (Talents.PITY).
var talent_dry := 0
var deck_id := GameData.DEFAULT_DECK
## The global level you play next, the same for every deck. Beating it
## unlocks the next one. See GameData.level_mult.
var level := 1
## Training bought with gold: stat ("atk" or "hp") -> training level.
var training := {"atk": 0, "hp": 0}
## Set when a run ends, so the menu opens on the rewards screen. Not saved.
## {deck, stage, cleared, wave, right, wrong, streak, level, gold, loot, missed}
var last_run := {}
## Every piece of gear you have: {uid, id, tier}. Equipped ones too.
var bag: Array = []
## slot -> uid of the equipped piece
var equipped := {}
var _next_uid := 1
## Newest first. Each: {deck, stage, cleared, wave, right, wrong, level, loot, bosses, time}
## (stage is the global level, level the hero level reached in the run)
var history: Array = []
## deck id -> best wave reached
var best := {}
const NEW_TOTALS := {"runs": 0, "right": 0, "wrong": 0, "loot": 0, "gold": 0, "chests": 0, "merges": 0, "bosses": 0}
var totals := NEW_TOTALS.duplicate()
## Achievement id -> how many of its tiers have been claimed. See Achievements.
var achievements := {}
var settings := {"volume": 0.8, "vibration": true, "speed": 1.0}

## Daily streak: how many days in a row the game has been opened.
var streak := 0
var best_streak := 0
## Local dates ("YYYY-MM-DD") the game was opened on, newest first.
var days_played: Array = []
## The date progress was last reset. Opening the game again that day does
## not start a streak or pay streak gold, so a reset really starts from 0.
var reset_on := ""
## Set when today's first visit grows or restarts the streak, so the menu
## can show it: {streak, gold, lost}. lost is the streak that was broken
## (0 if none). Not saved.
var streak_news := {}
const DAYS_KEPT := 60
## Gold for opening the game each day: this times the streak day (up to
## day STREAK_GOLD_DAYS), doubled every 7th day, and grown with your level
## like all other gold.
const STREAK_GOLD := 20
const STREAK_GOLD_DAYS := 7
## Free chests for long streaks: [every N days, chest]. Biggest first; on a
## day that hits more than one, only the biggest is given.
const STREAK_CHESTS := [[365, "diamond"], [100, "golden"], [10, "wooden"]]


func _ready() -> void:
	load_profile()
	apply_settings()
	check_in()


func _notification(what: int) -> void:
	# A phone can keep the game open in the background for days.
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		check_in()


func load_profile() -> void:
	var file := ConfigFile.new()
	var fresh := file.load(PATH) != OK
	player_name = file.get_value("player", "name", "Hero")
	skin = file.get_value("player", "skin", 0)
	gold = file.get_value("player", "gold", 0)
	gems = file.get_value("player", "gems", 0)
	talents = file.get_value("talents", "levels", _old_perks() if not file.has_section("talents") else {})
	talent_dry = file.get_value("talents", "dry", 0)
	# Drop anything that no longer exists after an update.
	for id in talents.keys():
		if not Talents.LIST.has(id):
			talents.erase(id)
		else:
			talents[id] = clampi(talents[id], 1, Talents.max_level(id))
	deck_id = file.get_value("player", "deck", GameData.DEFAULT_DECK)
	level = clampi(file.get_value("player", "level", 1), 1, GameData.MAX_LEVEL)
	training = {"atk": 0, "hp": 0}
	training.merge(file.get_value("player", "training", {}), true)
	if not DeckLibrary.has(deck_id):
		deck_id = GameData.DEFAULT_DECK
	bag = file.get_value("bag", "pieces", [])
	equipped = file.get_value("bag", "equipped", {})
	_next_uid = file.get_value("bag", "next_uid", 1)
	history = file.get_value("runs", "history", [])
	best = file.get_value("runs", "best", {})
	# Start from zero so a reset doesn't keep the old numbers in memory.
	totals = NEW_TOTALS.duplicate()
	totals.merge(file.get_value("runs", "totals", {}), true)
	streak = file.get_value("streak", "days", 0)
	best_streak = file.get_value("streak", "best", 0)
	days_played = file.get_value("streak", "played", [])
	reset_on = file.get_value("streak", "reset_on", "")
	achievements = file.get_value("achievements", "claimed", {})
	var saved_settings: Dictionary = file.get_value("settings", "values", {})
	settings.merge(saved_settings, true)
	# Drop anything that no longer exists after an update.
	bag = bag.filter(func(piece: Dictionary) -> bool: return Equipment.ITEMS.has(piece.id))
	for slot in equipped.keys():
		if piece(equipped[slot]).is_empty():
			equipped.erase(slot)
	if not file.has_section("bag"):
		bag.clear()
		equipped.clear()
		for id in Equipment.STARTER_ITEMS:
			equip(add_piece(id, 0).uid)
		fresh = true
	if fresh:
		save()


func save() -> void:
	var file := ConfigFile.new()
	file.set_value("player", "name", player_name)
	file.set_value("player", "skin", skin)
	file.set_value("player", "gold", gold)
	file.set_value("player", "gems", gems)
	file.set_value("talents", "levels", talents)
	file.set_value("talents", "dry", talent_dry)
	file.set_value("player", "deck", deck_id)
	file.set_value("player", "level", level)
	file.set_value("player", "training", training)
	file.set_value("bag", "pieces", bag)
	file.set_value("bag", "equipped", equipped)
	file.set_value("bag", "next_uid", _next_uid)
	file.set_value("runs", "history", history)
	file.set_value("runs", "best", best)
	file.set_value("runs", "totals", totals)
	file.set_value("streak", "days", streak)
	file.set_value("streak", "best", best_streak)
	file.set_value("streak", "played", days_played)
	file.set_value("streak", "reset_on", reset_on)
	file.set_value("achievements", "claimed", achievements)
	file.set_value("settings", "values", settings)
	file.save(PATH)
	changed.emit()


func skin_color() -> Color:
	return Equipment.SKINS[skin % Equipment.SKINS.size()]


func deck() -> Dictionary:
	if not DeckLibrary.has(deck_id):
		deck_id = GameData.DEFAULT_DECK
	return DeckLibrary.info(deck_id)


func choose_deck(id: String) -> void:
	deck_id = id
	save()


func gear_stats() -> Dictionary:
	return Equipment.total_stats(equipped_pieces())


func equipped_pieces() -> Array:
	return equipped.values().map(piece).filter(func(p: Dictionary) -> bool: return not p.is_empty())


## slot -> item id, for drawing the hero.
func equipped_ids() -> Dictionary:
	var result := {}
	for slot in equipped:
		result[slot] = piece(equipped[slot]).id
	return result


## The equipped pet as {name, color, pet: {kind, every, power}}, or {}.
func pet() -> Dictionary:
	var p := piece(equipped.get("pet", -1))
	if p.is_empty():
		return {}
	var item: Dictionary = Equipment.ITEMS[p.id]
	return {"name": item.name, "color": item.color, "pet": Equipment.pet_of(p.id, p.tier)}


# --- Gear -----------------------------------------------------------------

func piece(uid: int) -> Dictionary:
	for p in bag:
		if p.uid == uid:
			return p
	return {}


func is_equipped(uid: int) -> bool:
	return equipped.values().has(uid)


func add_piece(id: String, tier: int) -> Dictionary:
	var p := {"uid": _next_uid, "id": id, "tier": tier}
	_next_uid += 1
	bag.append(p)
	return p


func equip(uid: int) -> void:
	var p := piece(uid)
	if not p.is_empty():
		equipped[Equipment.ITEMS[p.id].slot] = uid
		save()


func unequip(slot: String) -> void:
	equipped.erase(slot)
	save()


## All pieces with the same item and tier as `p`.
func copies_of(p: Dictionary) -> Array:
	return bag.filter(func(o: Dictionary) -> bool: return o.id == p.id and o.tier == p.tier)


func can_merge(p: Dictionary) -> bool:
	return p.tier < Equipment.MAX_TIER and copies_of(p).size() >= Equipment.MERGE_COUNT


## Merges 3 copies of `p` into one piece of the next tier. If one of them
## is equipped, the new piece takes its place. Returns the new piece.
func merge(p: Dictionary) -> Dictionary:
	if not can_merge(p):
		return {}
	var copies := copies_of(p)
	# The equipped copy (if any) is the one that survives.
	copies.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(is_equipped(a.uid)) > int(is_equipped(b.uid)))
	var keep: Dictionary = copies[0]
	for i in range(1, Equipment.MERGE_COUNT):
		bag.erase(copies[i])
	keep.tier += 1
	totals.merges += 1
	save()
	return keep


## Merges everything that can be merged, lowest tiers first. Returns the
## new pieces.
func merge_all() -> Array:
	var made := []
	for tier in Equipment.MAX_TIER:
		var found := true
		while found:
			found = false
			for p in bag:
				if p.tier == tier and can_merge(p):
					made.append(merge(p))
					found = true
					break
	# Only keep the final result of chains (Common -> Rare -> Epic).
	return made.filter(func(p: Dictionary) -> bool: return bag.has(p)).reduce(
		func(acc: Array, p: Dictionary) -> Array: return acc if acc.has(p) else acc + [p], [])


## How many merges are possible right now.
func merges_ready() -> int:
	var seen := {}
	var count := 0
	for p in bag:
		var key := "%s/%d" % [p.id, p.tier]
		if seen.has(key):
			continue
		seen[key] = true
		if p.tier < Equipment.MAX_TIER:
			count += copies_of(p).size() / Equipment.MERGE_COUNT
	return count


# --- Runs -----------------------------------------------------------------

## How many gear drops a run gives: one, plus one better drop per boss.
## Kept low so gear fills in slowly over hundreds of levels, and a lucky
## drop is a real boost.
static func run_drops(_wave: int) -> int:
	return 1


## Stores a finished run and hands out its gear. Returns the new pieces.
## `stage` is the global level that was played and `cleared` whether it was
## beaten, which unlocks the next one. `hero_level` is the level the hero
## reached during the run.
func finish_run(deck: String, stage: int, cleared: bool, wave: int, right: int, wrong: int, hero_level: int, bosses: int, earned_gold := 0, earned_gems := 0) -> Array:
	if cleared and stage == level:
		level = mini(level + 1, GameData.MAX_LEVEL)
	gold += earned_gold
	totals.gold += earned_gold
	gems += earned_gems
	var loot := []
	for i in run_drops(wave):
		var drop := Equipment.roll_drop()
		loot.append(add_piece(drop.id, drop.tier))
	for i in bosses:
		var drop := Equipment.roll_drop(true)
		loot.append(add_piece(drop.id, drop.tier))
	totals.runs += 1
	totals.right += right
	totals.wrong += wrong
	totals.loot += loot.size()
	totals.bosses += bosses
	best[deck] = maxi(best.get(deck, 0), wave)
	history.push_front({"deck": deck, "stage": stage, "cleared": cleared, "wave": wave, "right": right, "wrong": wrong, "level": hero_level,
		"loot": loot.size(), "gold": earned_gold, "gems": earned_gems, "bosses": bosses, "time": Time.get_unix_time_from_system()})
	history = history.slice(0, HISTORY_SIZE)
	save()
	return loot


## Buys and opens a chest. Returns the new pieces, or [] if you can't
## afford it.
func open_chest(chest_id: String) -> Array:
	var chest: Dictionary = Equipment.CHESTS[chest_id]
	if gold < chest.price:
		return []
	gold -= chest.price
	totals.chests += 1
	var loot := []
	for drop in Equipment.roll_chest(chest_id):
		loot.append(add_piece(drop.id, drop.tier))
	totals.loot += loot.size()
	save()
	return loot


# --- Talents --------------------------------------------------------------

func talent_level(id: String) -> int:
	return talents.get(id, 0)


## What a talent gives at the level you own, 0 if you don't have it.
func talent_value(id: String) -> float:
	return Talents.value(id, talent_level(id))


## Gems for the next spin of the talent wheel. Goes up with your level.
func draw_gems() -> int:
	return Talents.draw_gems(level)


## Gold for one spin of the talent wheel.
func draw_gold() -> int:
	return Talents.draw_gold(level)


func can_draw() -> bool:
	return gems >= draw_gems() and gold >= draw_gold() and Talents.any_open(talents)


## How many spins you can pay for right now.
func draws_ready() -> int:
	if not Talents.any_open(talents):
		return 0
	return mini(gems / draw_gems(), gold / maxi(1, draw_gold()))


## Spins until a legendary is certain, or 0 if every legendary is maxed.
func legendary_in() -> int:
	if Talents.open_ids("legendary", talents).is_empty():
		return 0
	return maxi(1, Talents.PITY - talent_dry)


## Pays for one spin of the talent wheel and gives you the talent it lands
## on. Returns {wheel, slice, id, level} for the wheel to show, where level
## is the talent's new level, or {} if you can't pay or all are maxed.
func draw_talent() -> Dictionary:
	if not can_draw():
		return {}
	var wheel := Talents.build_wheel(talents)
	var slice := Talents.roll(wheel, legendary_in() == 1)
	var id: String = wheel[slice]
	gems -= draw_gems()
	gold -= draw_gold()
	talents[id] = talent_level(id) + 1
	talent_dry = 0 if Talents.tier_of(id) == "legendary" else talent_dry + 1
	save()
	return {"wheel": wheel, "slice": slice, "id": id, "level": talents[id]}


## Perks from before talents were kept with the word stats. They are the
## common talents now, with the same ids.
func _old_perks() -> Dictionary:
	var file := ConfigFile.new()
	var found := {}
	if file.load(WordProgress.PATH) == OK and file.has_section("perks"):
		for id in file.get_section_keys("perks"):
			found[id] = file.get_value("perks", id, 0)
	return found


# --- Training -------------------------------------------------------------

func training_level(stat: String) -> int:
	return training.get(stat, 0)


## The multiplier a training stat gives every run.
func training_mult(stat: String) -> float:
	return GameData.training_mult(training_level(stat))


func training_cost(stat: String) -> int:
	return GameData.training_cost(training_level(stat))


## Buys one training level. Returns false if you can't afford it.
func train(stat: String) -> bool:
	var cost := training_cost(stat)
	if gold < cost:
		return false
	gold -= cost
	training[stat] = training_level(stat) + 1
	save()
	return true


## The highest level beaten so far.
func levels_cleared() -> int:
	return level - 1 if level < GameData.MAX_LEVEL else level


func best_wave(deck := "") -> int:
	if deck != "":
		return best.get(deck, 0)
	var top := 0
	for key in best:
		top = maxi(top, best[key])
	return top


# --- Daily streak ---------------------------------------------------------

## Today's local date as "YYYY-MM-DD".
static func today() -> String:
	return Time.get_date_string_from_system()


## Whole days from date `a` to date `b` (both "YYYY-MM-DD").
static func days_between(a: String, b: String) -> int:
	return roundi((Time.get_unix_time_from_datetime_string(b) - Time.get_unix_time_from_datetime_string(a)) / 86400.0)


## The gold you get for reaching day `day` of a streak.
func streak_gold(day: int) -> int:
	var gold_for_day := STREAK_GOLD * mini(day, STREAK_GOLD_DAYS) * (2 if day % 7 == 0 else 1)
	return roundi(gold_for_day * GameData.level_gold_mult(level))


## The chest you get on day `day` of a streak, or "".
static func streak_chest(day: int) -> String:
	for milestone in STREAK_CHESTS:
		if day % milestone[0] == 0:
			return milestone[1]
	return ""


## The next streak day with a chest after `day`: {day, chest}.
static func next_streak_chest(day: int) -> Dictionary:
	var d := day + 1
	while streak_chest(d) == "":
		d += 1
	return {"day": d, "chest": streak_chest(d)}


func played_today() -> bool:
	return not days_played.is_empty() and days_played[0] == today()


## Counts today towards the streak the first time the game is opened on a
## new day: one more day if you played yesterday, otherwise it starts again
## at 1. Pays the day's gold and fills streak_news. `date` is for testing.
func check_in(date := "") -> void:
	var day := date if date != "" else today()
	var gap := 1
	if not days_played.is_empty():
		gap = days_between(days_played[0], day)
		if gap <= 0:
			return  # Already counted today, or the clock went backwards.
	elif reset_on != "" and days_between(reset_on, day) <= 0:
		return  # Progress was reset today: the streak starts tomorrow.
	var lost := streak if gap > 1 else 0
	streak = streak + 1 if gap == 1 else 1
	best_streak = maxi(best_streak, streak)
	days_played.push_front(day)
	days_played = days_played.slice(0, DAYS_KEPT)
	var reward := streak_gold(streak)
	gold += reward
	totals.gold += reward
	var chest := streak_chest(streak)
	var loot := []
	if chest != "":
		for drop in Equipment.roll_chest(chest):
			loot.append(add_piece(drop.id, drop.tier))
		totals.loot += loot.size()
	streak_news = {"streak": streak, "gold": reward, "lost": lost, "chest": chest, "loot": loot}
	save()


## The streak as it stands now: it only counts if you played today or
## yesterday, so a missed day shows 0 before the game resets it.
func current_streak() -> int:
	if days_played.is_empty() or days_between(days_played[0], today()) > 1:
		return 0
	return streak


# --- Achievements ---------------------------------------------------------

## The number an achievement counts. Words learned live in WordProgress, so
## the caller passes that in.
func achievement_stat(stat: String, words: int) -> int:
	match stat:
		"words":
			return words
		"levels":
			return levels_cleared()
		"streak":
			return best_streak
		_:
			return totals.get(stat, 0)


func achievement_claimed(id: String) -> int:
	return achievements.get(id, 0)


## Tiers of `id` reached but not yet claimed.
func achievement_ready(id: String, words: int) -> int:
	var reached := Achievements.tiers_reached(id, achievement_stat(Achievements.LIST[id].stat, words))
	return maxi(reached - achievement_claimed(id), 0)


## How many tiers are waiting to be claimed, over all achievements.
func achievements_ready(words: int) -> int:
	var count := 0
	for id in Achievements.LIST:
		count += achievement_ready(id, words)
	return count


## Claims the next tier of `id` if it was reached. Returns the gold paid, or
## 0 if there was nothing to claim.
func claim_achievement(id: String, words: int) -> int:
	if achievement_ready(id, words) <= 0:
		return 0
	var tier := achievement_claimed(id)
	var paid := Achievements.reward(tier, level)
	achievements[id] = tier + 1
	gold += paid
	totals.gold += paid
	save()
	return paid


## Claims every tier that is waiting. Returns {count, gold}.
func claim_all_achievements(words: int) -> Dictionary:
	var count := 0
	var paid := 0
	for id in Achievements.LIST:
		while achievement_ready(id, words) > 0:
			paid += claim_achievement(id, words)
			count += 1
	return {"count": count, "gold": paid}


# --- Settings -------------------------------------------------------------

func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	apply_settings()
	save()


func apply_settings() -> void:
	var volume: float = settings.volume
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001)))
	AudioServer.set_bus_mute(0, volume <= 0.01)
	Engine.time_scale = settings.speed


func vibrate(ms := 40) -> void:
	if settings.vibration:
		Input.vibrate_handheld(ms)


## Wipes all progress: gold, gems, level, training, talents, gear, run
## history, totals, the daily streak, achievement claims and word stats.
## Only the sound, speed and vibration settings are kept. The streak does
## not restart until tomorrow, so a reset leaves 0 gold and a 0 streak.
func reset_all() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(WordProgress.PATH))
	var kept_settings := settings.duplicate()
	load_profile()
	settings = kept_settings
	last_run = {}
	streak_news = {}
	reset_on = today()
	save()
	apply_settings()
