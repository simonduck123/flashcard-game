extends Node2D
## Loads all cards from CSV, gives the player a small starting deck and deals
## a hand at the bottom of the screen. Dragging a card up plays it: the player
## answers a multiple choice question, and a correct answer raises the
## player's attack damage and performs the card's attack (standard, split or
## combo). A turn is at least two cards, then the enemies hit back. Beating
## every enemy ends the round, adds new cards to the deck and spawns a
## harder group. Nothing is saved yet.

const DECK_PATH := "res://decks/german_basics.csv"
const HAND_SIZE := 4
const OPTION_COUNT := 4
const CARD_GAP := 16.0
const HAND_BOTTOM_MARGIN := 56.0
## How far above its slot a card must be released to count as played.
const PLAY_DISTANCE := 130.0
const BASE_ATTACK := 10
const START_DECK_SIZE := 8
const CARDS_PER_ROUND := 3
const STRIKE_DELAY := 0.12
## Cards the player may always play in a turn. A combo allows more.
const TURN_CARDS := 2

var cards: Array[Dictionary] = []   # every card in the CSV: {word, translation, example, power, multiplier}
var pool: Array[Dictionary] = []    # cards the player has not been given yet
var deck: Array[Dictionary] = []    # the player's cards, each with an attack "type"
var draw_pile: Array[int] = []      # indices into deck, shuffled
var hand: Array[CardView] = []      # one entry per slot, null while empty
var played: CardView = null         # the card being asked about
var correct_count := 0
var wrong_count := 0
var total_damage := 0
var attack_damage := BASE_ATTACK
var round_number := 1
## Cards of the same type answered correctly in a row within one turn
## stack up into a combo.
var stack_type := ""
var stack_count := 0
var plays_this_turn := 0
var busy := false

@onready var track: Track = %Track
@onready var hand_node: Control = %Hand
@onready var quiz: Quiz = %Quiz
@onready var reward: Reward = %Reward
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
	pool = cards.duplicate()
	pool.shuffle()
	_gain_cards(START_DECK_SIZE)
	hand.resize(HAND_SIZE)
	track.player.died.connect(_game_over)
	track.spawn_round(round_number)
	_layout_hand()
	_start_turn()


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
	var card := CardView.new().setup(deck[draw_pile.pop_back()])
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
	_set_busy(true)
	quiz.ask(card.data.get("word", ""), card.data.get("translation", ""), build_options(card.data))


## A right answer raises the player's attack and performs the card's attack.
## Either way the card is used up for this turn.
func _on_quiz_finished(correct: bool) -> void:
	var card := played
	var fade := card.create_tween()
	fade.tween_property(card, "modulate:a", 0.0, 0.2)
	fade.tween_callback(card.queue_free)
	hand[hand.find(card)] = null
	played = null
	plays_this_turn += 1

	if correct:
		correct_count += 1
		attack_damage += card.attack_value()
		var type: String = card.data.type
		stack_count = stack_count + 1 if type == stack_type else 1
		stack_type = type
		_update_status()
		await _perform_attack(type, stack_count)
		# Give the last enemy hit time to fall over.
		await get_tree().create_timer(0.6).timeout
	else:
		wrong_count += 1
		stack_type = ""
		stack_count = 0

	if track.enemies.is_empty():
		await _end_round()
		_start_turn()
	elif turn_is_over():
		_update_status("Enemy turn")
		await track.enemy_turn()
		if track.player.is_alive():
			_start_turn()
	else:
		_set_busy(false)
		_update_status()


## The turn ends when the hand is empty, or once the player has played
## their cards for the turn and the last card did not continue a combo.
func turn_is_over() -> bool:
	if hand.all(func(c: CardView) -> bool: return c == null):
		return true
	return plays_this_turn >= TURN_CARDS and stack_count < 2


## Starts the player's turn with a full hand and no combo.
func _start_turn() -> void:
	plays_this_turn = 0
	stack_type = ""
	stack_count = 0
	for slot in HAND_SIZE:
		if hand[slot] == null:
			_deal(slot)
	_set_busy(false)
	_update_status()


## Damage of one hit for an attack type at a given stack size.
## A stack of n same-type cards multiplies each hit by n.
func hit_damage(type: String, stack: int) -> int:
	var attack: Dictionary = CardView.ATTACKS[type]
	return max(1, roundi(attack_damage * attack.percent * stack))


## How many hits an attack type does at a given stack size.
## A stack of n same-type cards adds up the hits of all n cards.
func hit_count(type: String, stack: int) -> int:
	return CardView.ATTACKS[type].hits * stack


func _perform_attack(type: String, stack: int) -> void:
	var damage := hit_damage(type, stack)
	for i in hit_count(type, stack):
		if CardView.ATTACKS[type].all:
			total_damage += damage * track.attack_all(damage)
		elif track.attack(damage):
			total_damage += damage
		_update_status()
		await get_tree().create_timer(STRIKE_DELAY).timeout


## Beating every enemy ends the round: new cards join the deck and a
## harder group of enemies appears.
func _end_round() -> void:
	var gained := _gain_cards(CARDS_PER_ROUND)
	var text := "Round %d complete!" % round_number
	if not gained.is_empty():
		text += "\nNew cards for your deck"
	reward.show_cards(text, gained)
	await reward.closed
	round_number += 1
	track.spawn_round(round_number)


func _game_over() -> void:
	_update_status("Defeated")
	reward.show_cards("You were defeated\nin round %d" % round_number, [], "Try again")
	await reward.closed
	get_tree().reload_current_scene()


## Moves up to `count` cards from the pool into the player's deck, each with
## a random attack type, and shuffles them into the draw pile.
func _gain_cards(count: int) -> Array[Dictionary]:
	var gained: Array[Dictionary] = []
	while gained.size() < count and not pool.is_empty():
		var card: Dictionary = pool.pop_back().duplicate()
		card["type"] = CardView.ATTACKS.keys().pick_random()
		deck.append(card)
		draw_pile.append(deck.size() - 1)
		gained.append(card)
	draw_pile.shuffle()
	return gained


func _set_busy(value: bool) -> void:
	busy = value
	for card in hand:
		if card != null:
			card.locked = value


func _move_card(card: CardView, to: Vector2) -> void:
	card.locked = true
	var tween := card.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "position", to, 0.2)
	tween.tween_callback(func() -> void: card.locked = busy)


func _layout_hand() -> void:
	for slot in hand.size():
		if hand[slot] != null and hand[slot] != played:
			hand[slot].position = slot_position(slot)
	hint_label.position.y = slot_position(0).y - 48
	hint_label.size.x = get_viewport_rect().size.x


## Fills the pile with every card that is not already in the hand.
func _refill_pile() -> void:
	var held := hand.filter(func(c: CardView) -> bool: return c != null).map(func(c: CardView) -> String: return c.data.word)
	draw_pile.clear()
	for i in deck.size():
		if not held.has(deck[i].word):
			draw_pile.append(i)
	draw_pile.shuffle()


func _to_int(text: String, fallback: int) -> int:
	return text.to_int() if text.is_valid_int() else fallback


func _update_status(hint := "") -> void:
	track.title = "Round %d" % round_number
	track.queue_redraw()
	status_label.text = "HP: %d / %d   |   Attack: %d   |   Deck: %d / %d" % [track.player.hp, track.player.max_hp, attack_damage, deck.size(), cards.size()]
	if hint.is_empty():
		if stack_count >= 2:
			hint = "%s chain x%d! Play another %s to keep it going" % [CardView.ATTACKS[stack_type].name, stack_count, CardView.ATTACKS[stack_type].name]
		elif plays_this_turn == 0:
			hint = "Your turn: drag a card up to play it"
		elif stack_count == 1:
			hint = "One more card. Match the type to start a combo"
		else:
			hint = "One more card this turn"
	hint_label.text = hint
