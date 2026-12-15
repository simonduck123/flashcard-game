class_name CommunityLibrary
extends RefCounted
## The public library of decks that players share with each other.
##
## There is no server yet, so this is a stand-in: the "online" decks are
## CSV files that ship inside the game, and fetching them just waits a
## moment. The menu only talks to fetch_catalog() and download(), and both
## are awaited, so swapping in real HTTP requests later means changing this
## file only. A server would return the same catalog entries as JSON and
## the same CSV text for each deck.

const DIR := "res://decks/community/"
## Pretend network delay, in seconds.
const FAKE_DELAY := 0.5

## What a server's "list decks" call would return.
const CATALOG: Array[Dictionary] = [
	{"id": "french_basics", "name": "French Basics", "language": "French", "author": "camille_r",
		"description": "Greetings, family, food and first verbs for a trip to France.", "words": 24, "downloads": 1840},
	{"id": "spanish_verbs", "name": "Spanish Top 20 Verbs", "language": "Spanish", "author": "profe_dani",
		"description": "The twenty verbs you hear in every Spanish conversation.", "words": 20, "downloads": 1312},
	{"id": "italian_cafe", "name": "Italian Café", "language": "Italian", "author": "giulia.b",
		"description": "Order coffee, read the menu and ask for the bill.", "words": 20, "downloads": 956},
	{"id": "german_animals", "name": "German Animals", "language": "German", "author": "tierfreund",
		"description": "Farm, forest and zoo animals with der, die and das.", "words": 20, "downloads": 702},
	{"id": "dutch_starter", "name": "Dutch Starter", "language": "Dutch", "author": "fietsfan",
		"description": "Hallo! Everyday Dutch words, bicycles and cheese included.", "words": 20, "downloads": 415},
]


## The list of public decks, most downloaded first. `query` filters by
## name, language or author.
static func fetch_catalog(tree: SceneTree, query := "") -> Array[Dictionary]:
	await tree.create_timer(FAKE_DELAY, true, false, true).timeout
	var found: Array[Dictionary] = []
	var needle := query.strip_edges().to_lower()
	for entry in CATALOG:
		var haystack := ("%s %s %s" % [entry.name, entry.language, entry.author]).to_lower()
		if needle.is_empty() or haystack.contains(needle):
			found.append(entry)
	return found


## Downloads one deck and adds it to the player's decks.
## Returns the same result as DeckLibrary.install().
static func download(tree: SceneTree, id: String) -> Dictionary:
	await tree.create_timer(FAKE_DELAY, true, false, true).timeout
	var path := DIR + id + ".csv"
	var entry := _entry(id)
	if entry.is_empty() or not FileAccess.file_exists(path):
		return {"id": "", "error": "Could not download this deck. Try again later.", "words": 0, "skipped": 0}
	return DeckLibrary.install(FileAccess.get_file_as_string(path), {
		"id": installed_id(id), "name": entry.name, "language": entry.language,
		"author": entry.author, "description": entry.description}, "community")


## The id a library deck gets once it is on the device.
static func installed_id(id: String) -> String:
	return "community_" + id


static func is_installed(id: String) -> bool:
	return DeckLibrary.has(installed_id(id))


static func _entry(id: String) -> Dictionary:
	for entry in CATALOG:
		if entry.id == id:
			return entry
	return {}
