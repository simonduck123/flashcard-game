class_name DeckLibrary
extends RefCounted
## Every deck the player can play: the ones that ship with the game plus
## the ones they imported or downloaded, which live in user://decks.
##
## A deck is one plain CSV file, so anyone can write and share one:
##
##   # name: French Basics
##   # language: French
##   # author: marie
##   # description: The first words you need in France.
##   word,translation,example
##   bonjour,hello,"Bonjour, ça va ?"
##
## The "# key: value" lines at the top are optional. Only the word and
## translation columns are needed; example, power and multiplier are extra.
## "# gaps: on" turns on fill-the-gap questions from the example sentences.
## It is off by default, because a blank can often be filled by more than
## one of the two answers.
## Files from spreadsheets (semicolons or tabs, no header row) work too.

const USER_DIR := "user://decks"
## A deck needs enough words to fill a starting hand.
const MIN_WORDS := 8
const MAX_WORDS := 2000
const META_KEYS := ["name", "language", "author", "description", "gaps"]
## Other names people use for the columns, mapped to ours.
const COLUMN_ALIASES := {
	"word": "word", "front": "word", "term": "word", "question": "word", "foreign": "word",
	"translation": "translation", "back": "translation", "definition": "translation",
	"meaning": "translation", "answer": "translation", "english": "translation",
	"example": "example", "sentence": "example", "example sentence": "example",
	"power": "power", "multiplier": "multiplier",
}
const COLORS := [
	Color(0.36, 0.56, 0.95), Color(0.3, 0.75, 0.55), Color(0.72, 0.45, 0.9), Color(0.93, 0.45, 0.6),
	Color(0.25, 0.72, 0.82), Color(0.9, 0.55, 0.3), Color(0.6, 0.75, 0.3),
]
const TEMPLATE := """# name: My Deck
# language: French
# author: your name
# description: A short line about what is in this deck.
word,translation,example
bonjour,hello,"Bonjour, ça va ?"
merci,thank you,Merci beaucoup !
"""

## id -> deck info, built on first use. Cleared whenever a deck is added or removed.
static var _decks := {}
static var _loaded := false


# --- Reading ---------------------------------------------------------------

## id -> {id, name, language, desc, author, color, path, source, words, gaps}.
## source is "builtin", "imported" or "community".
static func all() -> Dictionary:
	if not _loaded:
		_scan()
	return _decks


static func has(id: String) -> bool:
	return all().has(id)


## The deck's info. Falls back to the default deck if it was removed.
static func info(id: String) -> Dictionary:
	var decks := all()
	return decks[id] if decks.has(id) else decks[GameData.DEFAULT_DECK]


static func cards(id: String) -> Array[Dictionary]:
	return load_cards(info(id).path)


## True for "on", "yes" or "true" in a deck's "# gaps:" line.
static func gaps_on(value: String) -> bool:
	return value.strip_edges().to_lower() in ["on", "yes", "true", "1"]


static func load_cards(path: String) -> Array[Dictionary]:
	var cards_out: Array[Dictionary] = []
	if not FileAccess.file_exists(path):
		push_error("Could not open deck %s" % path)
		return cards_out
	cards_out.assign(parse(FileAccess.get_file_as_string(path)).cards)
	return cards_out


static func _scan() -> void:
	_decks = {}
	_loaded = true
	for id in GameData.DECKS:
		var deck: Dictionary = GameData.DECKS[id].duplicate()
		deck.merge({"id": id, "author": "Flashcard Heroes", "source": "builtin", "gaps": false,
			"words": load_cards(deck.path).size()})
		_decks[id] = deck
	var dir := DirAccess.open(USER_DIR)
	if dir == null:
		return
	var files := Array(dir.get_files())
	files.sort()
	for file: String in files:
		if file.get_extension() != "csv":
			continue
		var id := file.get_basename()
		var path := USER_DIR.path_join(file)
		var parsed := parse(FileAccess.get_file_as_string(path))
		if _decks.has(id) or parsed.cards.size() < 2:
			continue
		var meta: Dictionary = parsed.meta
		_decks[id] = {
			"id": id, "path": path, "words": parsed.cards.size(),
			"name": meta.get("name", id.capitalize()),
			"language": meta.get("language", "the other language"),
			"desc": meta.get("description", "%d words" % parsed.cards.size()),
			"author": meta.get("author", ""),
			"source": meta.get("source", "imported"),
			"gaps": gaps_on(meta.get("gaps", "")),
			"color": COLORS[absi(hash(id)) % COLORS.size()],
		}


# --- Parsing ---------------------------------------------------------------

## Turns deck text into {meta, cards, error, skipped}. error is "" when the
## deck can be played. skipped counts rows that had no word or translation.
static func parse(text: String) -> Dictionary:
	var result := {"meta": {}, "cards": [], "error": "", "skipped": 0}
	text = text.trim_prefix("﻿").replace("\r\n", "\n").replace("\r", "\n")

	# "# key: value" lines before the table describe the deck.
	var lines := text.split("\n")
	var start := 0
	while start < lines.size():
		var line := lines[start].strip_edges()
		if line.begins_with("#"):
			var pair := line.trim_prefix("#").split(":", true, 1)
			var key := pair[0].strip_edges().to_lower()
			if pair.size() == 2 and (key in META_KEYS or key == "source"):
				# A spreadsheet may pad the line with empty cells: "# name: X,,"
				var value := pair[1].strip_edges().rstrip(",;\t").strip_edges().left(120)
				if not value.is_empty():
					result.meta[key] = value
		elif not line.is_empty():
			break
		start += 1
	var body := "\n".join(lines.slice(start))
	if body.strip_edges().is_empty():
		result.error = "This file has no words in it."
		return result

	var rows := _rows(body, _delimiter(lines[start]))
	var columns := {}
	var first: Array = rows[0].map(func(cell: String) -> String: return cell.strip_edges().to_lower())
	for i in first.size():
		if COLUMN_ALIASES.has(first[i]) and not columns.has(COLUMN_ALIASES[first[i]]):
			columns[COLUMN_ALIASES[first[i]]] = i
	if columns.has("word") and columns.has("translation"):
		rows.remove_at(0)
	else:
		# No header row: take the columns in the usual order.
		columns = {"word": 0, "translation": 1, "example": 2}

	var seen := {}
	for row: Array in rows:
		var card := {}
		for key in columns:
			card[key] = str(row[columns[key]]).strip_edges() if columns[key] < row.size() else ""
		if row.size() == 1 and str(row[0]).strip_edges().is_empty():
			continue
		if card.word.is_empty() or card.translation.is_empty() or seen.has(card.word):
			result.skipped += 1
			continue
		seen[card.word] = true
		if not card.has("example"):
			card["example"] = ""
		# Every card has a power (its level) and a multiplier. Missing values default to 1.
		card["power"] = _to_int(card.get("power", ""), 1)
		card["multiplier"] = _to_int(card.get("multiplier", ""), 1)
		result.cards.append(card)
		if result.cards.size() >= MAX_WORDS:
			break

	if result.cards.is_empty():
		result.error = "No words found. Each line needs a word and its translation, separated by a comma."
	elif result.cards.size() < MIN_WORDS:
		result.error = "Only %d words found. A deck needs at least %d." % [result.cards.size(), MIN_WORDS]
	return result


## Comma, semicolon or tab: whichever the first line of the table uses most.
static func _delimiter(line: String) -> String:
	var best := ","
	for candidate in [";", "\t"]:
		if line.count(candidate) > line.count(best):
			best = candidate
	return best


## Splits CSV text into rows of cells. Handles "quoted, cells", "" for a
## quote inside quotes, and line breaks inside quotes.
static func _rows(text: String, delimiter: String) -> Array:
	var rows := []
	var row := []
	var cell := ""
	var quoted := false
	var i := 0
	while i < text.length():
		var ch := text[i]
		if quoted:
			if ch == '"':
				if i + 1 < text.length() and text[i + 1] == '"':
					cell += '"'
					i += 1
				else:
					quoted = false
			else:
				cell += ch
		elif ch == '"' and cell.strip_edges().is_empty():
			quoted = true
			cell = ""
		elif ch == delimiter:
			row.append(cell)
			cell = ""
		elif ch == "\n":
			row.append(cell)
			rows.append(row)
			row = []
			cell = ""
		else:
			cell += ch
		i += 1
	if not cell.is_empty() or not row.is_empty():
		row.append(cell)
		rows.append(row)
	return rows


static func _to_int(text: String, fallback: int) -> int:
	return maxi(1, text.to_int()) if text.is_valid_int() else fallback


# --- Adding and removing ---------------------------------------------------

## Saves deck text as one of the player's decks. `defaults` fills in a name,
## language and so on when the text itself does not say (for example the
## file name). Returns {id, error, words, skipped}.
static func install(text: String, defaults := {}, source := "imported") -> Dictionary:
	var parsed := parse(text)
	if parsed.error != "":
		return {"id": "", "error": parsed.error, "words": parsed.cards.size(), "skipped": parsed.skipped}
	var meta: Dictionary = parsed.meta
	for key in defaults:
		if not meta.has(key) and not str(defaults[key]).strip_edges().is_empty():
			meta[key] = str(defaults[key]).strip_edges()
	if not meta.has("name"):
		meta["name"] = "My deck"
	meta["source"] = source

	# The same deck again replaces the old copy instead of piling up.
	var id := str(defaults.get("id", ""))
	if id.is_empty():
		id = _slug(meta.name)
	if GameData.DECKS.has(id):
		id += "_custom"
	DirAccess.make_dir_recursive_absolute(USER_DIR)
	var file := FileAccess.open(USER_DIR.path_join(id + ".csv"), FileAccess.WRITE)
	if file == null:
		return {"id": "", "error": "Could not save the deck on this device.", "words": 0, "skipped": 0}
	file.store_string(to_csv(meta, parsed.cards))
	file.close()
	_loaded = false
	return {"id": id, "error": "", "words": parsed.cards.size(), "skipped": parsed.skipped}


## Reads a deck file from the device and installs it.
static func install_file(path: String) -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return {"id": "", "error": "Could not read that file.", "words": 0, "skipped": 0}
	if bytes.size() > 2_000_000:
		return {"id": "", "error": "That file is too big to be a deck.", "words": 0, "skipped": 0}
	return install(bytes.get_string_from_utf8(), {"name": path.get_file().get_basename().capitalize()})


## Only decks the player added can be removed.
static func remove(id: String) -> void:
	if has(id) and info(id).source != "builtin":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(info(id).path))
		_loaded = false


## The deck as shareable CSV text, with its "# key: value" lines on top.
static func export_text(id: String) -> String:
	var deck := info(id)
	return to_csv({"name": deck.name, "language": deck.language, "author": deck.author,
		"description": deck.desc, "gaps": "on" if deck.get("gaps", false) else ""}, cards(id))


static func to_csv(meta: Dictionary, deck_cards: Array) -> String:
	var out := ""
	for key in META_KEYS + ["source"]:
		if not str(meta.get(key, "")).is_empty():
			out += "# %s: %s\n" % [key, str(meta[key]).replace("\n", " ")]
	var extra := deck_cards.any(func(c: Dictionary) -> bool: return c.power != 1 or c.multiplier != 1)
	out += "word,translation,example" + (",power,multiplier" if extra else "") + "\n"
	for card: Dictionary in deck_cards:
		var cells := [card.word, card.translation, card.get("example", "")]
		if extra:
			cells += [str(card.power), str(card.multiplier)]
		out += ",".join(PackedStringArray(cells.map(_quote))) + "\n"
	return out


static func _quote(cell: String) -> String:
	if cell.contains(",") or cell.contains('"') or cell.contains("\n"):
		return '"%s"' % cell.replace('"', '""')
	return cell


static func _slug(text: String) -> String:
	var out := ""
	for ch in text.to_lower().strip_edges():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif not out.ends_with("_"):
			out += "_"
	out = out.trim_prefix("_").trim_suffix("_").left(40)
	return out if not out.is_empty() else "deck_%d" % (absi(hash(text)) % 100000)
