extends Node2D
## Loads a deck from CSV and deals a hand of cards at the bottom of the
## screen. Dragging a card up plays it: the player answers a multiple choice
## question, and a correct answer hits the front enemy on the track for
## power x multiplier damage. Nothing is saved yet.

const DECK_PATH := "res://decks/german_basics.csv"
const HAND_SIZE := 4
const OPTION_COUNT := 4
const CARD_GAP := 16.0
const HAND_BOTTOM_MARGIN := 56.0
## How far above its slot a card must be released to count as played.
const PLAY_DISTANCE := 130.0

var cards: Array[Dictionary] = []   # each: {word, translation, example, power, multiplier}
var draw_pile: Array[int] = []      # indices into cards, shuffled
var hand: Array[CardView] = []      # one entry per slot, null while empty
var played: CardView = null         # the card being asked about
var correct_count := 0
var wrong_count := 0
var total_damage := 0

@onready var track: Track = %Track
@onready var hand_node: Control = %Hand
@onready var quiz: Quiz = %Quiz
@onready var status_label: Label = %StatusLabel
@onready var hint_label: Label = %HintLabel


func _ready() -> void:
	randomize()
	cards = load_deck(DECK_PATH)
	quiz.finished.connect(_on_quiz_finished)
	get_viewport().size_changed.connect(_layout_hand)
	if cards.is_empty():
		hint_label.text = "Could not load %s" % DECK_PATH
		return
	hand.resize(HAND_SIZE)
	for slot in HAND_SIZE:
		_deal(slot)
	_layout_hand()
	_update_status()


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


## Where the card in `slot` rests, in the hand's coordinates.
func slot_position(slot: int) -> Vector2:
	var screen := get_viewport_rect().size
	var total := HAND_SIZE * CardView.CARD_SIZE.x + (HAND_SIZE - 1) * CARD_GAP
	var x := (screen.x - total) / 2 + slot * (CardView.CARD_SIZE.x + CARD_GAP)
	return Vector2(x, screen.y - CardView.CARD_SIZE.y - HAND_BOTTOM_MARGIN)


## The translation choices for a card: the right one plus others from the deck.
func build_options(card: Dictionary) -> Array[String]:
	var answer: String = card.get("translation", "")
	var others: Array[String] = []
	for other in cards:
		var text: String = other.get("translation", "")
		if text != answer and not text.is_empty() and not others.has(text):
			others.append(text)
	others.shuffle()
	var options: Array[String] = [answer]
	options.append_array(others.slice(0, OPTION_COUNT - 1))
	options.shuffle()
	return options


## Draws a card from the pile into an empty hand slot.
func _deal(slot: int) -> void:
	if draw_pile.is_empty():
		_refill_pile()
	if draw_pile.is_empty():
		return
	var card := CardView.new().setup(cards[draw_pile.pop_back()])
	card.dropped.connect(_on_card_dropped)
	hand_node.add_child(card)
	hand[slot] = card
	var to := slot_position(slot)
	card.position = Vector2(to.x, get_viewport_rect().size.y + 20)
	_move_card(card, to)


func _on_card_dropped(card: CardView) -> void:
	var slot := hand.find(card)
	var home := slot_position(slot)
	if card.position.y > home.y - PLAY_DISTANCE:
		_move_card(card, home)
		return
	played = card
	card.locked = true
	quiz.ask(card.data.get("word", ""), card.data.get("translation", ""), build_options(card.data))


## A right answer hits the front enemy. Either way the card is used up
## and a new one is drawn into its slot.
func _on_quiz_finished(correct: bool) -> void:
	if correct:
		correct_count += 1
		var damage := played.damage()
		if track.attack(damage):
			total_damage += damage
	else:
		wrong_count += 1
	var slot := hand.find(played)
	var fade := played.create_tween()
	fade.tween_property(played, "modulate:a", 0.0, 0.2)
	fade.tween_callback(played.queue_free)
	played = null
	hand[slot] = null
	_deal(slot)
	_update_status()


func _move_card(card: CardView, to: Vector2) -> void:
	card.locked = true
	var tween := card.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "position", to, 0.2)
	tween.tween_callback(func() -> void: card.locked = card == played)


func _layout_hand() -> void:
	for slot in hand.size():
		if hand[slot] != null and hand[slot] != played:
			hand[slot].position = slot_position(slot)
	hint_label.position.y = slot_position(0).y - 48
	hint_label.size.x = get_viewport_rect().size.x


## Fills the pile with every card that is not already in the hand.
func _refill_pile() -> void:
	var held := hand.filter(func(c: CardView) -> bool: return c != null).map(func(c: CardView) -> Dictionary: return c.data)
	draw_pile.clear()
	for i in cards.size():
		if not held.has(cards[i]):
			draw_pile.append(i)
	draw_pile.shuffle()


func _to_int(text: String, fallback: int) -> int:
	return text.to_int() if text.is_valid_int() else fallback


func _update_status() -> void:
	status_label.text = "Correct: %d   |   Wrong: %d   |   Damage: %d" % [correct_count, wrong_count, total_damage]
