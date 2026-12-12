extends Node2D
## Loads a deck from CSV and lets the player draw random cards, reveal the
## translation and play the card. Playing a card counts it as reviewed and
## hits the front enemy on the track for power x multiplier damage.
## Nothing is saved yet.

const DECK_PATH := "res://decks/german_basics.csv"

enum State { IDLE, SHOWING_WORD, REVEALED }

var cards: Array[Dictionary] = []   # each: {word, translation, example, power, multiplier}
var draw_pile: Array[int] = []      # indices into cards, shuffled
var current := -1
var reviewed_count := 0
var total_damage := 0
var state := State.IDLE

@onready var word_label: Label = %WordLabel
@onready var translation_label: Label = %TranslationLabel
@onready var example_label: Label = %ExampleLabel
@onready var power_label: Label = %PowerLabel
@onready var status_label: Label = %StatusLabel
@onready var draw_button: Button = %DrawButton
@onready var reveal_button: Button = %RevealButton
@onready var reviewed_button: Button = %ReviewedButton
@onready var track: Track = %Track


func _ready() -> void:
	randomize()
	cards = load_deck(DECK_PATH)
	draw_button.pressed.connect(draw_card)
	reveal_button.pressed.connect(reveal_card)
	reviewed_button.pressed.connect(mark_reviewed)
	if cards.is_empty():
		word_label.text = "No cards found"
		status_label.text = "Could not load %s" % DECK_PATH
		draw_button.disabled = true
		reveal_button.disabled = true
		reviewed_button.disabled = true
		return
	_refill_pile()
	word_label.text = "Press Draw to start"
	_update_ui()


## Space or Enter does the next step: draw, reveal, then play the card.
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		match state:
			State.IDLE:
				draw_card()
			State.SHOWING_WORD:
				reveal_card()
			State.REVEALED:
				mark_reviewed()
		get_viewport().set_input_as_handled()


func load_deck(path: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Could not open deck %s: %s" % [path, error_string(FileAccess.get_open_error())])
		return result
	var header := file.get_csv_line()
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() < 2 or row[0].strip_edges().is_empty():
			continue
		var card := {}
		for i in header.size():
			card[header[i].strip_edges()] = row[i].strip_edges() if i < row.size() else ""
		# Every card has a power and a multiplier. Missing values default to 1.
		card["power"] = _to_int(card.get("power", ""), 1)
		card["multiplier"] = _to_int(card.get("multiplier", ""), 1)
		result.append(card)
	return result


func draw_card() -> void:
	if cards.is_empty():
		return
	if draw_pile.is_empty():
		_refill_pile()
	current = draw_pile.pop_back()
	var card := cards[current]
	word_label.text = card.get("word", "")
	translation_label.text = ""
	example_label.text = ""
	power_label.text = "Power %d  x%d" % [card.power, card.multiplier]
	state = State.SHOWING_WORD
	_update_ui()


func reveal_card() -> void:
	if state != State.SHOWING_WORD:
		return
	var card := cards[current]
	translation_label.text = card.get("translation", "")
	example_label.text = card.get("example", "")
	state = State.REVEALED
	_update_ui()


## Plays the card: counts it as reviewed, hits the front enemy for
## power x multiplier damage, and draws the next card.
func mark_reviewed() -> void:
	if state != State.REVEALED:
		return
	reviewed_count += 1
	var damage := card_damage(cards[current])
	if track.attack(damage):
		total_damage += damage
	draw_card()


## Damage a card deals when played. Combos and stacking will hook in here later.
func card_damage(card: Dictionary) -> int:
	return card.power * card.multiplier


func _to_int(text: String, fallback: int) -> int:
	return text.to_int() if text.is_valid_int() else fallback


func _refill_pile() -> void:
	draw_pile.clear()
	for i in cards.size():
		draw_pile.append(i)
	draw_pile.shuffle()
	# Avoid drawing the same card twice in a row across a reshuffle.
	if draw_pile.size() > 1 and draw_pile.back() == current:
		draw_pile.reverse()


func _update_ui() -> void:
	draw_button.disabled = state == State.SHOWING_WORD
	reveal_button.disabled = state != State.SHOWING_WORD
	reviewed_button.disabled = state != State.REVEALED
	status_label.text = "Reviewed: %d   |   Left in pile: %d / %d   |   Damage dealt: %d" % [reviewed_count, draw_pile.size(), cards.size(), total_damage]
