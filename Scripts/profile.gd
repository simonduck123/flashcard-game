extends Node
## The player's profile, loaded once at startup (autoload "Profile").
## Holds everything that lasts between runs apart from word stats and
## permanent perks (those are in WordProgress): name and look, coins,
## owned and equipped gear, the chosen deck, run history and settings.

signal changed

const PATH := "user://profile.cfg"
const HISTORY_SIZE := 20

var player_name := "Hero"
var skin := 0
var coins := 0
var deck_id := GameData.DEFAULT_DECK
var owned: Array = []
## slot -> item id
var equipped := {}
## Newest first. Each: {deck, wave, right, wrong, level, coins, bosses, time}
var history: Array = []
## deck id -> best wave reached
var best := {}
var totals := {"runs": 0, "right": 0, "wrong": 0, "coins": 0, "bosses": 0}
var settings := {"volume": 0.8, "vibration": true, "speed": 1.0}


func _ready() -> void:
	load_profile()
	apply_settings()


func load_profile() -> void:
	var file := ConfigFile.new()
	var fresh := file.load(PATH) != OK
	player_name = file.get_value("player", "name", "Hero")
	skin = file.get_value("player", "skin", 0)
	coins = file.get_value("player", "coins", 0)
	deck_id = file.get_value("player", "deck", GameData.DEFAULT_DECK)
	if not DeckLibrary.has(deck_id):
		deck_id = GameData.DEFAULT_DECK
	owned = file.get_value("gear", "owned", Equipment.STARTER_ITEMS.duplicate())
	equipped = file.get_value("gear", "equipped", {"weapon": "wooden_sword", "armor": "cloth_tunic"})
	history = file.get_value("runs", "history", [])
	best = file.get_value("runs", "best", {})
	var saved_totals: Dictionary = file.get_value("runs", "totals", {})
	totals.merge(saved_totals, true)
	var saved_settings: Dictionary = file.get_value("settings", "values", {})
	settings.merge(saved_settings, true)
	# Drop anything that no longer exists after an update.
	owned = owned.filter(func(id: String) -> bool: return Equipment.ITEMS.has(id))
	for slot in equipped.keys():
		if not owned.has(equipped[slot]):
			equipped.erase(slot)
	if fresh:
		save()


func save() -> void:
	var file := ConfigFile.new()
	file.set_value("player", "name", player_name)
	file.set_value("player", "skin", skin)
	file.set_value("player", "coins", coins)
	file.set_value("player", "deck", deck_id)
	file.set_value("gear", "owned", owned)
	file.set_value("gear", "equipped", equipped)
	file.set_value("runs", "history", history)
	file.set_value("runs", "best", best)
	file.set_value("runs", "totals", totals)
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
	return Equipment.total_stats(equipped)


func pet() -> Dictionary:
	var id: String = equipped.get("pet", "")
	return Equipment.ITEMS[id] if Equipment.ITEMS.has(id) else {}


# --- Gear -----------------------------------------------------------------

func can_buy(id: String) -> bool:
	return not owned.has(id) and coins >= Equipment.ITEMS[id].price


func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	coins -= Equipment.ITEMS[id].price
	owned.append(id)
	equip(id)
	return true


func equip(id: String) -> void:
	if owned.has(id):
		equipped[Equipment.ITEMS[id].slot] = id
		save()


func unequip(slot: String) -> void:
	equipped.erase(slot)
	save()


# --- Runs -----------------------------------------------------------------

## Coins for a finished run, before gear bonuses.
static func run_coins(wave: int, right: int, bosses: int) -> int:
	return 10 * wave + 2 * right + 40 * bosses


## Stores a finished run and pays out its coins. Returns the coins earned.
func finish_run(deck: String, wave: int, right: int, wrong: int, level: int, bosses: int) -> int:
	var earned := roundi(run_coins(wave, right, bosses) * (1.0 + gear_stats().coins / 100.0))
	coins += earned
	totals.runs += 1
	totals.right += right
	totals.wrong += wrong
	totals.coins += earned
	totals.bosses += bosses
	best[deck] = maxi(best.get(deck, 0), wave)
	history.push_front({"deck": deck, "wave": wave, "right": right, "wrong": wrong, "level": level,
		"coins": earned, "bosses": bosses, "time": Time.get_unix_time_from_system()})
	history = history.slice(0, HISTORY_SIZE)
	save()
	return earned


func best_wave(deck := "") -> int:
	if deck != "":
		return best.get(deck, 0)
	var top := 0
	for key in best:
		top = maxi(top, best[key])
	return top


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


## Wipes the profile, word stats and permanent perks.
func reset_all() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(WordProgress.PATH))
	load_profile()
	apply_settings()
	changed.emit()
