extends Node2D
## A run of the swipe card roguelike.
##
## Your words are cards. One card at a time sits in the middle of the
## screen with two answers under it. Swipe the card toward the right answer
## (or tap it) and the card's effect fires at the enemies: strike, sweep,
## fire and so on. Right answers in a row build a streak multiplier, and
## the same card type twice in a row is a chain. Enemies count down and hit
## back. Kills give XP, every level up offers a new or upgraded ability, and
## every cleared round shows a new word card with two powers to pick from. Each card asks its word
## in a random direction, and the starting words are
## the ones you have seen least lately, so no two runs feel the same.
##
## A run is one global level (see GameData.level_mult): 20 rounds, with a
## boss every 5th round. Beat the last boss to unlock the next level, which
## starts at the next round of the ladder (level 2 is rounds 21-40).
## The level is the same whatever deck you play. In code a round is a
## "wave".
##
## HP only comes back after a boss (GameData.BOSS_HEAL). Shield from any
## source falls away when the round ends.
##
## Rounds 5 and 15 are mini bosses, 10 a big boss and 20 the final boss,
## and bosses can bring escorts. Between bosses, after the 2nd or 3rd fight,
## comes an encounter (merchant, stranger, ruins or library) where coins,
## dropped by enemies during the run, buy card and skill upgrades, new
## skills and new words.
##
## The deck, the hero's look and gear come from the Profile autoload, set
## up on the start menu. Gear adds stats, pets act every few right answers,
## every cleared round pays gold, and every run drops new gear. Training
## (bought with gold) multiplies ATK and HP, so the hero keeps up with
## higher levels. Talents (see Talents) are permanent upgrades drawn on
## the menu's Talents tab with gems, which drop from bosses and now and
## then from other rounds.

const MENU_SCENE := "res://Scenes/Menu.tscn"
const START_DECK := 8
const BASE_ATK := 8
## Each right answer in a streak adds this much damage, up to STREAK_CAP.
const STREAK_STEP := 0.1
const STREAK_CAP := 15
## Each extra card of the same type in a row adds this much.
const CHAIN_STEP := 0.25
const QUICK_TIME := 2.5
const ATK_PER_LEVEL := 3
## XP per kill is set by the track (Track.ROUND_XP, GameData.BOSS_TIERS).
## Hero level n needs XP_BASE * XP_GROWTH^(n-1) XP. Quick at first, then
## slower: with no XP bonus a full level of 20 rounds ends near Hero Lv 10.
const XP_BASE := 8.0
const XP_GROWTH := 1.35
## Bonus gold for beating a level the first time (times the level's gold
## multiplier).
const FIRST_CLEAR_GOLD := 200
const GEM_COLOR := Color(1, 0.5, 0.85)
const WEAPON_NOTE := "Weapons fire by themselves. ATK is the number at the top right."
const ARTICLES := ["der ", "die ", "das ", "el ", "la ", "los ", "las ", "de ", "het "]

var all_cards: Array[Dictionary] = []
var pool: Array[Dictionary] = []        # words not in the deck yet
var deck: Array[Dictionary] = []        # this run's cards
var draw_pile: Array[Dictionary] = []
var progress := WordProgress.new()
var abilities := {}                     # ability id -> level
var level := 1
var xp := 0
var atk := BASE_ATK
var wave := 1
var stage := 1                          # the global level being played
var cleared := false
## Training multipliers. Every flat ATK, HP or shield bonus is scaled by
## these, so they stay worth having on high levels.
var atk_scale := 1.0
var hp_scale := 1.0
var streak := 0
var best_streak := 0
var last_type := ""
var chain := 0
var charged := 1.0
var thunder_count := 0
var right_total := 0
var wrong_total := 0
var missed: Array[String] = []
var pending_levels := 0
var active: SwipeCard = null
var question := {}
var asked_at := 0.0
var resolving := true
var autoplay := false
var weapons: WeaponSystem
var relics: Array[String] = []
var deck_id := GameData.DEFAULT_DECK
var language := "German"
var gear := {}                          # summed stats of equipped items
var pet := {}                           # the equipped pet item, or {}
var pet_charge := 0
var bosses_beaten := 0
var run_over := false
var gold := 0                           # earned this run, paid out at the end
var gems := 0                           # earned this run, for the talent wheel
var revived := false                    # the Second Life talent was used
var wave_cards := 0                     # cards played this round, for autoplay stats
## Coins drop from enemies and are spent in encounters during this run only.
var coins := 0:
	set(value):
		coins = value
		if _coin_label != null:
			_update_coins()
var encounter_at := 0                   # the round after which the next encounter comes
var last_encounter := ""

@onready var track: Track = %Track
@onready var ui: CanvasLayer = %UI
@onready var choice: ChoicePanel = %Choice

var _wave_label: Label
var _level_label: Label
var _atk_label: Label
var _xp_bar: ProgressBar
var _skills: HFlowContainer
## This run's coins: a coin icon and the count, top right under the XP bar.
var _coin_pill: PanelContainer
var _coin_label: Label
var _shown_coins := -1
var _streak_label: Label
var _feedback_label: Label
var _footer: Label
var _card_layer: Control
var _ghosts: Array[Panel] = []
var _buttons: Array[Button] = []
var _announcing := 0
var _pause_button: Button
var _pause_menu: Control


func _ready() -> void:
	randomize()
	autoplay = OS.get_cmdline_user_args().has("--autoplay")
	ChoicePanel.autoplay = autoplay
	if OS.get_cmdline_user_args().has("--fast"):
		# Testing aid: run the game 30 times faster, for balance checks.
		Engine.time_scale = 30.0
	get_tree().quit_on_go_back = false
	deck_id = Profile.deck_id
	stage = Profile.level
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--level="):
			# Testing aid: play a given level.
			stage = clampi(int(arg.trim_prefix("--level=")), 1, GameData.MAX_LEVEL)
	atk_scale = Profile.training_mult("atk")
	hp_scale = Profile.training_mult("hp")
	track.level_mult = GameData.level_mult(stage)
	track.enemy_hp = GameData.enemy_hp_mult(stage)
	language = Profile.deck().language
	gear = Profile.gear_stats()
	pet = Profile.pet()
	all_cards = GameData.load_deck(Profile.deck().path)
	track.player.display_name = Profile.player_name
	track.player.body_color = Profile.skin_color()
	track.player.gear = Profile.equipped_ids()
	_build_ui()
	if OS.get_cmdline_user_args().has("--tough"):
		# Testing aid: a sturdy player so autoplay reaches late waves.
		track.player.max_hp = 5000
		track.player.hp = 5000
	get_viewport().size_changed.connect(_layout)
	_layout()
	if all_cards.size() < 2:
		_streak_label.text = "Could not load %s" % Profile.deck().path
		return
	weapons = WeaponSystem.new(self, track)
	add_child(weapons)
	track.enemy_killed.connect(_on_enemy_killed)
	track.player_hit.connect(_on_player_hit)
	_start_run()


# --- Run flow -------------------------------------------------------------

func _start_run() -> void:
	progress.start_run()
	pool = all_cards.duplicate(true)
	_apply_gear()
	_update_hud()

	var subtitle: String = Profile.deck().name
	subtitle += "\nRounds %d-%d, a boss every %d rounds" % [GameData.global_round(stage, 1), GameData.global_round(stage, GameData.ROUNDS_PER_LEVEL), GameData.BOSS_EVERY]
	subtitle += "\nEnemies drop coins. Spend them in encounters on the road."
	_apply_talents()
	_apply_training()

	# The starting weapon is the only pick before the first fight, unless the
	# Head Start talent gives more.
	pending_levels += int(talent_value("prodigy"))
	for card in progress.take_fresh(pool, START_DECK):
		deck.append(_make_card(card))

	# Show this run's words once before the fight, so it's a little lesson too.
	var lines := deck.map(func(c: Dictionary) -> String: return "%s  =  %s" % [c.word, c.translation])
	await choice.ask("Level %d" % stage, subtitle + "\n\nThese are your cards:",
		[{"title": "Let's go", "body": "\n".join(PackedStringArray(lines)), "color": Color(0.5, 0.58, 0.68)}])
	await _pick_starting_weapon()
	if OS.get_cmdline_user_args().has("--fusion-test"):
		# Testing aid: start with a fusion ready.
		weapons.owned = {"sky_lightning": 3, "chain_bolt": 3}
		pending_levels += 1
	if pending_levels > 0:
		await _level_up_picks("Head Start: a free extra pick")
	await _start_wave()
	_next_card()


func _pick_starting_weapon() -> void:
	var ids: Array = GameData.WEAPONS.keys()
	ids.shuffle()
	ids = ids.slice(0, 3)
	var options := ids.map(func(id: String) -> Dictionary:
		return {"title": GameData.WEAPONS[id].name, "body": GameData.weapon_text(id, 1),
			"color": GameData.WEAPONS[id].color, "tag": "WEAPON", "note": WEAPON_NOTE, "icon": ["weapon", id]})
	var id: String = ids[await choice.ask("Pick a weapon", "It fires on its own while you answer", options)]
	weapons.add_or_upgrade(id)
	_update_hud()


## A copy of a CSV card for this run, with a random type.
func _make_card(source: Dictionary) -> Dictionary:
	var card := source.duplicate()
	card["type"] = GameData.random_card_type()
	return card


func _start_wave() -> void:
	if wave % GameData.BOSS_EVERY == 1:
		# The encounter of this stretch comes after its 2nd or 3rd fight.
		encounter_at = wave + randi_range(1, 2)
	track.spawn_wave(wave)
	var start_shield := roundi((GameData.ability_value("iron", abilities.get("iron", 0)) + talent_value("armor") + gear_value("shield")) * hp_scale)
	if start_shield > 0:
		track.player.add_shield(start_shield)
	if autoplay:
		print("WAVE %d/%d  level %d  hp %d/%d  atk %d  hero_lv %d" % [wave, GameData.ROUNDS_PER_LEVEL, stage, track.player.hp, track.player.max_hp, atk, level])
	var tier := GameData.boss_tier(wave)
	if tier != "":
		Sfx.play("boss")
		_announce(GameData.BOSS_TIERS[tier].label, Color(1, 0.4, 0.3) if tier != "mini" else Color(1, 0.65, 0.35))
	else:
		Sfx.play("wave")
		_announce("Round %d" % GameData.global_round(stage, wave), Color.WHITE)
	_update_hud()
	# The hero runs up the road to this round's enemies before the first card.
	await track.arrive()


func _next_card() -> void:
	if draw_pile.is_empty():
		draw_pile = deck.duplicate()
		draw_pile.shuffle()
	var card: Dictionary = draw_pile.pop_back()
	question = _make_question(card)
	active = SwipeCard.new().setup(card, question)
	active.swiped.connect(_answer)
	_card_layer.add_child(active)
	var home := _card_home()
	active.set_home(home)
	active.position = home + Vector2(0, 60)
	active.modulate.a = 0.0
	var t := active.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.set_parallel(true)
	t.tween_property(active, "position", home, 0.25)
	t.tween_property(active, "modulate:a", 1.0, 0.15)
	for i in 2:
		_buttons[i].text = question.options[i]
		_buttons[i].modulate = Color.WHITE
		_buttons[i].disabled = false
	_feedback_label.text = ""
	_update_ghosts()
	_update_hud()
	active.locked = false
	resolving = false
	asked_at = Time.get_ticks_msec() / 1000.0
	if autoplay:
		var side: int = question.answer_side if randf() < 0.85 else -question.answer_side
		get_tree().create_timer(0.9).timeout.connect(_answer.bind(side))


## `side` is -1 for the left answer and 1 for the right one.
func _answer(side: int) -> void:
	if resolving or active == null:
		return
	resolving = true
	wave_cards += 1
	var correct: bool = side == question.answer_side
	var fast := Time.get_ticks_msec() / 1000.0 - asked_at <= QUICK_TIME
	var card := active.data
	Sfx.play("swipe")
	Sfx.play("correct" if correct else "wrong")
	active.fly_out(side, correct)
	active = null
	var right_button := _buttons[0 if question.answer_side == -1 else 1]
	var picked_button := _buttons[0 if side == -1 else 1]
	for button in _buttons:
		button.disabled = true
		button.modulate = Color(1, 1, 1, 0.4)
	right_button.modulate = Color(0.5, 1.0, 0.55)
	if not correct:
		picked_button.modulate = Color(1.0, 0.45, 0.45)
	progress.record(card.word, correct)
	progress.save()

	if correct:
		right_total += 1
		await _play_card(card, fast)
	else:
		wrong_total += 1
		await _miss(card)

	await weapons.after_card(correct, card)
	if not track.living().is_empty():
		await get_tree().create_timer(0.2).timeout
		var ticks := 2 if not correct else 1
		await track.enemy_phase(ticks)
	if not track.player.is_alive():
		if talent_value("phoenix") > 0 and not revived:
			await _second_life()
		else:
			await _game_over()
			return
	if run_over:
		return
	await get_tree().create_timer(0.25).timeout
	if track.living().is_empty():
		# Also gives the level up pick, if this card earned one.
		await _wave_clear()
	elif pending_levels > 0:
		await _level_up_picks()
	if run_over:
		return
	_next_card()


# --- Cards ----------------------------------------------------------------

func _play_card(card: Dictionary, fast: bool) -> void:
	streak += 1
	best_streak = maxi(best_streak, streak)
	chain = chain + 1 if card.type == last_type else 1
	last_type = card.type

	var mult := card_scale(card)
	var streak_step := STREAK_STEP + GameData.ability_value("streak", abilities.get("streak", 0)) / 100.0
	mult *= 1.0 + (streak_for_bonus() - 1) * streak_step
	var shouts: Array[String] = []
	if chain >= 2:
		mult *= 1.0 + (chain - 1) * (CHAIN_STEP + GameData.ability_value("chain", abilities.get("chain", 0)) / 100.0)
		shouts.append("%s CHAIN x%d" % [GameData.CARD_TYPES[card.type].name, chain])
	if fast and abilities.has("quick"):
		mult *= 1.0 + GameData.ability_value("quick", abilities.quick) / 100.0
		shouts.append("QUICK!")
	if charged > 1.0 and card.type != "charge":
		mult *= charged
		shouts.append("CHARGED x%.1f" % charged)
		charged = 1.0
	mult *= damage_bonus()
	if not shouts.is_empty():
		_announce("  ".join(PackedStringArray(shouts)), GameData.CARD_TYPES[card.type].color.lightened(0.3))
	_update_hud()

	await _perform(card, mult)
	if relics.has("twin_souls") and not track.living().is_empty():
		await get_tree().create_timer(0.15).timeout
		await _perform(card, mult)
	if abilities.has("echo") and randf() * 100.0 < GameData.ability_value("echo", abilities.echo) and not track.living().is_empty():
		await get_tree().create_timer(0.2).timeout
		_announce("ECHO!", Color(0.85, 0.85, 1))
		await _perform(card, mult)
	if abilities.has("thunder"):
		thunder_count += 1
		if thunder_count % 4 == 0 and not track.living().is_empty():
			await get_tree().create_timer(0.15).timeout
			_announce("THUNDER!", Color(1, 0.95, 0.4))
			track.lightning(roundi(atk * GameData.ability_value("thunder", abilities.thunder) / 100.0 * damage_bonus()))
	if not pet.is_empty() and not track.living().is_empty():
		pet_charge += 1
		if pet_charge >= pet.pet.every:
			pet_charge = 0
			await _pet_act()
	await get_tree().create_timer(0.3).timeout


## What a card does. `mult` already includes streak, chain and bonuses.
func _perform(card: Dictionary, mult: float) -> void:
	var damage := atk * mult
	match card.type:
		"strike":
			_hit(track.front_enemy(), damage, true)
		"sweep":
			track._lunge_player()
			for enemy in track.living():
				_hit(enemy, damage * 0.5)
		"flurry":
			for i in 3:
				_hit(track.front_enemy(), damage * 0.45)
				await get_tree().create_timer(0.12).timeout
		"fire":
			var target := track.front_enemy()
			_hit(target, damage * 0.7)
			if target != null and target.is_alive():
				target.ignite(maxi(2, roundi(damage * 0.3)), 3)
		"guard":
			track.player.add_shield(roundi(damage * 0.8))
			_hit(track.front_enemy(), damage * 0.3)
		"charge":
			charged = 2.0 * card_scale(card)
			_announce("Next card x%.1f" % charged, GameData.CARD_TYPES.charge.color)
	_update_hud()


## One hit on one enemy, with crits and kindling.
func _hit(target, damage: float, big := false) -> void:
	# Weapons can aim at an enemy that was freed during their animation.
	if target == null or not is_instance_valid(target) or not target.is_alive():
		return
	var enemy: Fighter = target
	track._lunge_player()
	var color := Color(1, 0.85, 0.2)
	var crit_chance := GameData.ability_value("crit", abilities.get("crit", 0)) + talent_value("keen") + gear_value("crit")
	if relics.has("glass_dice"):
		crit_chance += 25.0
	if randf() * 100.0 < crit_chance:
		damage *= 4.0 if relics.has("glass_dice") else 2.0
		color = Color(1, 0.35, 0.65)
		big = true
	if enemy.is_boss:
		damage *= 1.0 + talent_value("slayer") / 100.0
	enemy.take_damage(maxi(1, roundi(damage)), color, big)
	if abilities.has("kindling") and enemy.is_alive() and randf() * 100.0 < GameData.ability_value("kindling", abilities.kindling):
		enemy.ignite(maxi(2, roundi(atk * 0.4)), 3)


func streak_for_bonus() -> int:
	return streak if relics.has("endless") else mini(streak, STREAK_CAP)


## How strong a card is on its own: +50% per level above 1, times its multiplier.
func card_scale(card: Dictionary) -> float:
	return (1.0 + 0.5 * (card.power - 1)) * card.multiplier


func damage_bonus() -> float:
	var bonus := 1.0 + (GameData.ability_value("sharp", abilities.get("sharp", 0)) + gear_value("damage")) / 100.0
	if relics.has("berserker"):
		bonus += 1.5 * (1.0 - float(track.player.hp) / float(track.player.max_hp))
	return bonus


func _miss(card: Dictionary) -> void:
	streak = streak / 2 if relics.has("endless") else 0
	chain = 0
	last_type = ""
	charged = 1.0
	if not missed.has(card.word):
		missed.append(card.word)
	_feedback_label.text = "%s  =  %s" % [card.word, card.translation]
	_update_hud()
	if abilities.has("second_wind") and card.type != "charge":
		await _perform(card, card_scale(card) * GameData.ability_value("second_wind", abilities.second_wind) / 100.0 * damage_bonus())
	# A missed word comes back soon so you can get it right.
	draw_pile.insert(maxi(0, draw_pile.size() - 2), card)
	await get_tree().create_timer(1.1).timeout


# --- Questions ------------------------------------------------------------

## Builds a two answer question for a card. The style is rolled fresh for
## every card: meaning (learning language to native), reverse (native to
## learning language) or gap (fill the blank in the example sentence).
func _make_question(card: Dictionary) -> Dictionary:
	var modes: Dictionary = GameData.QUESTION_MODES.duplicate()
	# Gaps only for decks that turn them on: a blank like "My sister is ___"
	# often fits both answers, so the built in decks stick to word pairs.
	var gap := _gap_sentence(card) if Profile.deck().get("gaps", false) else ""
	if gap.is_empty():
		modes.erase("gap")
	var other := _distractor(card)
	var q := {}
	match GameData.weighted_pick(modes):
		"reverse":
			q = {"prompt": "Say it in %s" % language, "text": card.translation, "right": card.word, "wrong": other.word}
		"gap":
			q = {"prompt": "Fill the gap", "text": gap, "right": bare(card.word), "wrong": bare(other.word)}
		_:
			q = {"prompt": "What does it mean?", "text": card.word, "right": card.translation, "wrong": other.translation}
	q["answer_side"] = [-1, 1].pick_random()
	q["options"] = [q.right, q.wrong] if q.answer_side == -1 else [q.wrong, q.right]
	return q


## A wrong answer that looks like the right one: same kind of word if possible.
func _distractor(card: Dictionary) -> Dictionary:
	var kind := word_kind(card)
	var same: Array[Dictionary] = []
	var any: Array[Dictionary] = []
	for other in all_cards:
		if other.word == card.word or other.translation == card.translation:
			continue
		any.append(other)
		if word_kind(other) == kind:
			same.append(other)
	return same.pick_random() if not same.is_empty() and randf() < 0.75 else any.pick_random()


static func word_kind(card: Dictionary) -> String:
	if card.translation.begins_with("to "):
		return "verb"
	if bare(card.word) != card.word:
		return "noun"
	return "other"


static func bare(word: String) -> String:
	for article in ARTICLES:
		if word.begins_with(article):
			return word.substr(article.length())
	return word


## The card's example sentence with its word blanked out, or "" if the word
## doesn't appear as written (verbs are often conjugated). Words of more than
## one part, like Vietnamese "cảm ơn", are blanked as a whole.
func _gap_sentence(card: Dictionary) -> String:
	var example: String = card.get("example", "")
	var target := bare(card.word).to_lower().split(" ", false)
	var parts := example.split(" ")
	var n := target.size()
	if n == 0:
		return ""
	for i in parts.size() - n + 1:
		var found := true
		for j in n:
			if _word_core(parts[i + j]).to_lower() != target[j]:
				found = false
				break
		if not found:
			continue
		var first := parts[i]
		var last := parts[i + n - 1]
		var first_core := _word_core(first)
		var last_core := _word_core(last)
		var before := first.substr(0, first.find(first_core))
		var after := last.substr(last.rfind(last_core) + last_core.length())
		var blanked := parts.slice(0, i)
		blanked.append(before + "_____" + after)
		blanked.append_array(parts.slice(i + n))
		return " ".join(blanked)
	return ""


static func _word_core(part: String) -> String:
	return part.rstrip(",.!?;:'\"").lstrip("\"'")


# --- Leveling and rewards -------------------------------------------------

func _on_enemy_killed(enemy: Fighter) -> void:
	var gain := enemy.xp_value
	if enemy.coins > 0:
		coins += enemy.coins
		enemy.float_text("+%d coins" % enemy.coins, UIKit.GOLD)
	var bonus := 1.0 + (GameData.ability_value("brain", abilities.get("brain", 0)) + talent_value("scholar") + gear_value("xp")) / 100.0
	xp += roundi(gain * bonus)
	if relics.has("chain_reaction"):
		_explode.call_deferred(enemy.center(), roundi(enemy.max_hp * 0.5))
	while xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		atk += roundi(ATK_PER_LEVEL * atk_scale)
		pending_levels += 1
		Sfx.play("level_up")
		_announce("LEVEL UP!", Color(0.6, 0.9, 1))
	_update_hud()


func _explode(at: Vector2, damage: int) -> void:
	Sfx.play("boom", -4.0)
	track.fx.ring(at, Color(1, 0.55, 0.1), 110)
	for other in track.living():
		other.take_damage(damage, Color(1, 0.55, 0.1))


func _on_player_hit(enemy: Fighter, amount: int) -> void:
	Profile.vibrate()
	if abilities.has("thorns") and enemy.is_alive():
		enemy.take_damage(maxi(1, roundi(amount * GameData.ability_value("thorns", abilities.thorns) / 100.0)), Color(0.6, 1, 0.5))


func xp_needed() -> int:
	return roundi(XP_BASE * pow(XP_GROWTH, level - 1))


func _level_up_picks(subtitle := "Pick a weapon, a skill or an upgrade") -> void:
	while pending_levels > 0:
		pending_levels -= 1
		var offers := _level_offers(4 if relics.has("lucky") else 3)
		if offers.is_empty():
			atk += 3
			continue
		var options := offers.map(_offer_option)
		var offer: Dictionary = offers[await choice.ask("Hero Lv %d!" % level, subtitle, options)]
		match offer.kind:
			"fusion":
				weapons.fuse(offer.id)
				track.fx.flash(GameData.FUSIONS[offer.id].color)
				_announce("FUSION!", GameData.FUSIONS[offer.id].color)
			"weapon":
				weapons.add_or_upgrade(offer.id)
			_:
				_gain_ability(offer.id)
		_update_hud()


## One more level of a skill (level 1 if new).
func _gain_ability(id: String) -> void:
	abilities[id] = abilities.get(id, 0) + 1
	if id == "vitality":
		var gain := roundi(GameData.ability_value("vitality", abilities[id]) * hp_scale)
		track.player.max_hp += gain
		track.player.queue_redraw()


## What a level up can offer: a ready fusion first, then a mix of weapons
## (new or upgrades) and skills. Each entry: {kind, id}.
func _level_offers(count: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in weapons.fusions_ready():
		result.append({"kind": "fusion", "id": id})
	result = result.slice(0, 1)
	var weapon_offers: Array[Dictionary] = []
	for id in GameData.WEAPONS:
		var lv := weapons.level_of(id)
		if lv > 0 and lv < GameData.MAX_WEAPON_LEVEL:
			weapon_offers.append({"kind": "weapon", "id": id})
		elif lv == 0 and weapons.can_add() and not _fused_away(id):
			weapon_offers.append({"kind": "weapon", "id": id})
	var skill_offers: Array[Dictionary] = []
	for id in GameData.ABILITIES:
		if abilities.get(id, 0) < GameData.MAX_ABILITY_LEVEL:
			skill_offers.append({"kind": "ability", "id": id})
	weapon_offers.shuffle()
	# Weapons that can fuse with one you own go last, so they are offered first.
	weapon_offers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(_partner_of(a.id) != "") < int(_partner_of(b.id) != ""))
	skill_offers.shuffle()
	# Alternate so there is always a weapon and a skill to choose from.
	while result.size() < count and not (weapon_offers.is_empty() and skill_offers.is_empty()):
		var take_weapon := result.size() % 2 == 0
		if take_weapon and not weapon_offers.is_empty() or skill_offers.is_empty():
			result.append(weapon_offers.pop_back())
		else:
			result.append(skill_offers.pop_back())
	return result


## The owned weapon that `id` fuses with, or "".
func _partner_of(id: String) -> String:
	for fusion in GameData.FUSIONS:
		var parts: Array = GameData.FUSIONS[fusion].parts
		if id in parts:
			var other: String = parts[1] if parts[0] == id else parts[0]
			if weapons.level_of(other) > 0:
				return other
	return ""


## The fusion a base weapon belongs to.
static func fusion_of(id: String) -> String:
	for fusion in GameData.FUSIONS:
		if id in GameData.FUSIONS[fusion].parts:
			return fusion
	return ""


## True if a weapon was used up in a fusion you own.
func _fused_away(id: String) -> bool:
	for fusion in weapons.owned:
		if GameData.FUSIONS.has(fusion) and id in GameData.FUSIONS[fusion].parts:
			return true
	return false


func _offer_option(offer: Dictionary) -> Dictionary:
	match offer.kind:
		"fusion":
			var f: Dictionary = GameData.FUSIONS[offer.id]
			var parts: Array = f.parts.map(func(p: String) -> String: return GameData.WEAPONS[p].name)
			return {"title": f.name, "tag": "FUSION", "color": f.color, "big": true, "icon": ["weapon", offer.id],
				"body": "%s + %s\n%s" % [parts[0], parts[1], f.desc]}
		"weapon":
			var w: Dictionary = GameData.WEAPONS[offer.id]
			var next := weapons.level_of(offer.id) + 1
			var fusion: Dictionary = GameData.FUSIONS[fusion_of(offer.id)]
			var partner: String = fusion.parts[1] if fusion.parts[0] == offer.id else fusion.parts[0]
			var body := GameData.weapon_text(offer.id, next)
			var note := "Fuses with %s into %s once both are Lv 3." % [GameData.WEAPONS[partner].name, fusion.name]
			return {"title": w.name, "color": w.color, "body": body, "note": note, "icon": ["weapon", offer.id],
				"tag": "NEW WEAPON" if next == 1 else "WEAPON Lv %d > %d" % [next - 1, next]}
		_:
			var a: Dictionary = GameData.ABILITIES[offer.id]
			var next: int = abilities.get(offer.id, 0) + 1
			return {"title": a.name, "body": GameData.ability_text(offer.id, next), "color": a.color, "icon": ["ability", offer.id],
				"tag": "NEW SKILL" if next == 1 else "SKILL Lv %d > %d" % [next - 1, next]}


## After a mini or big boss: pick one wild relic that changes the rest of
## the run. The final boss ends the run, so it pays extra gems instead.
func _relic_pick() -> void:
	var ids: Array = GameData.RELICS.keys().filter(func(id: String) -> bool: return not relics.has(id))
	if ids.is_empty():
		return
	ids.shuffle()
	ids = ids.slice(0, 3)
	var options := ids.map(func(id: String) -> Dictionary:
		var r: Dictionary = GameData.RELICS[id]
		return {"title": r.name, "body": r.desc, "color": r.color, "tag": "RELIC", "big": true, "icon": ["relic", id]})
	var id: String = ids[await choice.ask("Boss defeated!", "Choose a relic. It changes the rest of your run.", options)]
	relics.append(id)
	match id:
		"twin_souls":
			track.hp_mult = 1.5
		"overclock":
			weapons.overclock = true
		"time_warp":
			track.slow = 1
		"golden":
			for card in deck:
				card.power += 1
	_update_hud()


## A round is beaten: take any level up pick, then pick a new card, and the
## next round comes. Beating a boss is the only thing that heals.
func _wave_clear() -> void:
	if autoplay:
		print("CLEAR round %d  cards %d  hp %d/%d" % [wave, wave_cards, track.player.hp, track.player.max_hp])
	wave_cards = 0
	# Shield falls away as soon as the fight ends, so none is left showing
	# during the rewards and encounters.
	track.player.clear_shield()
	await get_tree().create_timer(0.5).timeout
	var boss_round := wave % GameData.BOSS_EVERY == 0
	if boss_round:
		track.player.heal(roundi(track.player.max_hp * (GameData.BOSS_HEAL + (talent_value("recovery") + gear_value("heal")) / 100.0)))
	elif talent_value("mender") > 0:
		track.player.heal(roundi(track.player.max_hp * talent_value("mender") / 100.0))
	var wave_gold := roundi(Equipment.wave_gold(wave) * GameData.level_gold_mult(stage) * (1.0 + talent_value("fortune") / 100.0))
	gold += wave_gold
	Sfx.play("coins")
	_announce("+%s gold" % GameData.short(wave_gold), UIKit.GOLD)
	# Gems for the talent wheel: every boss drops some, other rounds sometimes.
	var final_boss := wave >= GameData.ROUNDS_PER_LEVEL
	var found := Talents.boss_gems(final_boss) if boss_round else int(randf() * 100.0 < Talents.GEM_CHANCE + talent_value("gem_finder"))
	if found > 0:
		gems += found
		_announce("+%d gem%s" % [found, "" if found == 1 else "s"], GEM_COLOR)
		if autoplay:
			print("GEM round %d  gems %d" % [wave, gems])
	_update_hud()
	if boss_round:
		bosses_beaten += 1
	if final_boss:
		await _level_cleared()
		return
	# A level up on the winning card pays out now, before the next round.
	if pending_levels > 0:
		await _level_up_picks()
	if boss_round:
		await _relic_pick()
	await _new_word_pick()
	if wave == encounter_at:
		await _encounter()
	wave += 1
	await _start_wave()


## Every cleared round teaches one new word. The word and its meaning
## show big on a card, with just two powers to pick from below it, so the
## choice stays quick for new players. Once every word is in the deck, you
## level up a card instead.
func _new_word_pick() -> void:
	var fresh := progress.take_fresh(pool, 1)
	if fresh.is_empty():
		await _upgrade_card_pick("Round %d cleared!" % GameData.global_round(stage, wave), "You know every word in the deck. Pick a card to level up.")
		return
	var card: Dictionary = fresh[0].duplicate()
	# The word after a boss comes one level stronger.
	if wave % GameData.BOSS_EVERY == 0:
		card.power += 1
	# Two different types, each rolled by how common it is.
	var first := GameData.random_card_type()
	var second := first
	while second == first:
		second = GameData.random_card_type()
	var types := [first, second]
	var options := types.map(func(id: String) -> Dictionary:
		var type: Dictionary = GameData.CARD_TYPES[id]
		return {"title": type.name, "body": type.info, "color": type.color, "icon": ["card", id]})
	card["type"] = types[await choice.ask("", "Pick its power", options, _new_word_card(card))]
	deck.append(card)
	# The new word shows up right away so you practise it.
	draw_pile.append(card)


## The big card that shows a new word and its meaning.
func _new_word_card(card: Dictionary) -> Control:
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face := Control.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.custom_minimum_size = Vector2(500, 340)
	holder.add_child(face)
	face.add_child(SwipeCard.make_panel(UIKit.GOLD, Color(0.98, 0.95, 0.88)))
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	face.add_child(box)
	var heading := "NEW WORD" if card.power <= 1 else "NEW WORD  ·  Lv %d" % card.power
	var tag := SwipeCard.label(heading, 22, Color(0.55, 0.42, 0.1))
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tag)
	var word_text: String = card.word
	var word := SwipeCard.label(word_text, 64 if word_text.length() <= 12 else (46 if word_text.length() <= 22 else 34), Color(0.12, 0.1, 0.08))
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	word.custom_minimum_size.x = 460
	box.add_child(word)
	var meaning := SwipeCard.label(card.translation, 36, Color(0.12, 0.1, 0.08, 0.6))
	meaning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meaning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meaning.custom_minimum_size.x = 460
	box.add_child(meaning)
	return holder


## Three cards from the deck to choose from; the picked one levels up.
func _upgrade_card_pick(title: String, subtitle: String) -> void:
	var picks: Array = deck.duplicate()
	picks.shuffle()
	picks = picks.slice(0, 3)
	var options := picks.map(func(c: Dictionary) -> Dictionary:
		var type: Dictionary = GameData.CARD_TYPES[c.type]
		return {"title": c.word, "big": true, "tag": "%s  Lv %d > %d" % [type.name, c.power, c.power + 1],
			"body": "means \"%s\"" % c.translation, "note": "This card gets 50% stronger.", "color": type.color})
	var upgraded: Dictionary = picks[await choice.ask(title, subtitle, options)]
	upgraded.power += 1
	_update_hud()


# --- Encounters -----------------------------------------------------------

## A random encounter between fights, never the same kind twice in a row.
func _encounter() -> void:
	var weights := {}
	for id in GameData.ENCOUNTERS:
		if id != last_encounter:
			weights[id] = GameData.ENCOUNTERS[id].weight
	var id := GameData.weighted_pick(weights)
	last_encounter = id
	# The encounter comes along the road before its choice opens.
	await track.show_encounter(id)
	Sfx.play("reward")
	if autoplay:
		print("ENCOUNTER %s after round %d  coins %d" % [id, wave, coins])
	match id:
		"merchant":
			await _merchant()
		"stranger":
			await _stranger()
		"ruins":
			await _ruins()
		"library":
			await _library()
	_update_hud()


func _encounter_subtitle(id: String, extra := "") -> String:
	return "%s\nYou have %d coins.%s" % [GameData.ENCOUNTERS[id].text, coins, extra]


## The merchant sells one of each kind of upgrade. Buy as many as you can
## pay for, then leave.
func _merchant() -> void:
	var stock: Array[Dictionary] = []
	for kind in ["card_up", "word", "skill_up", "skill_new"]:
		var item := _shop_item(kind)
		if not item.is_empty():
			stock.append(item)
	var extra := ""
	while true:
		var options := stock.map(_shop_option)
		options.append({"title": "Leave", "body": "Back on the road.", "color": Color(0.5, 0.58, 0.68)})
		var pick: int = await choice.ask("Merchant", _encounter_subtitle("merchant", extra), options)
		if pick >= stock.size():
			break
		var item: Dictionary = stock[pick]
		if item.price > coins:
			extra = "\nNot enough coins for that."
			continue
		extra = ""
		stock.remove_at(pick)
		await _buy(item)
	_return_unsold(stock)


## The stranger offers one deal at half price, or a few coins for a chat.
func _stranger() -> void:
	var kinds := ["card_up", "word", "skill_up", "skill_new"]
	kinds.shuffle()
	var item := {}
	for kind in kinds:
		item = _shop_item(kind)
		if not item.is_empty():
			break
	item.price = int(item.price / 2)
	var gift := 8
	var extra := ""
	while true:
		var deal := _shop_option(item)
		deal.tag = "HALF PRICE  %d coins" % item.price
		var options := [deal, {"title": "Chat", "tag": "+%d coins" % gift, "color": Color(0.55, 0.7, 0.95),
			"body": "Swap stories. The stranger pays you for news from the road."}]
		var pick: int = await choice.ask("Stranger", _encounter_subtitle("stranger", extra), options)
		if pick == 1:
			coins += gift
			Sfx.play("coins")
			_return_unsold([item])
			return
		if item.price > coins:
			extra = "\nNot enough coins for that."
			continue
		await _buy(item)
		return


## Explore for treasure, or play it safe.
func _ruins() -> void:
	var options := [
		{"title": "Explore", "color": Color(0.85, 0.65, 0.3), "body": "Could be treasure, could be an old trick card, could be a trap."},
		{"title": "Walk past", "tag": "+5 coins", "color": Color(0.5, 0.58, 0.68), "body": "A few coins lie by the road."}]
	if await choice.ask("Ruins", _encounter_subtitle("ruins"), options) == 1:
		coins += 5
		return
	var roll := randf()
	var title := ""
	var body := ""
	if roll < 0.45:
		var found := randi_range(20, 35)
		coins += found
		Sfx.play("coins")
		title = "Treasure!"
		body = "You find %d coins." % found
	elif roll < 0.75:
		var picks: Array = deck.duplicate()
		picks.shuffle()
		var names: Array[String] = []
		for card in picks.slice(0, 2):
			card.power += 1
			names.append(card.word)
		title = "Ancient tablet"
		body = "Old writing makes two of your cards stronger: %s." % ", ".join(PackedStringArray(names))
	else:
		var hurt := maxi(1, mini(track.player.hp - 1, roundi(track.player.max_hp * 0.1)))
		track.player.take_damage(hurt, Color(1, 0.35, 0.3))
		title = "Trap!"
		body = "A falling stone hits you for %d HP." % hurt
	await choice.ask(title, "", [{"title": "Onward", "body": body, "color": GameData.ENCOUNTERS.ruins.color}])


## Study a card for free, or sell your notes for coins.
func _library() -> void:
	var options := [
		{"title": "Study", "tag": "FREE", "color": GameData.ENCOUNTERS.library.color, "body": "Level up one of your cards."},
		{"title": "Sell old notes", "tag": "+15 coins", "color": UIKit.GOLD, "body": "The librarian buys your scribbles."}]
	if await choice.ask("Old Library", _encounter_subtitle("library"), options) == 0:
		await _upgrade_card_pick("Study", "Pick a card to level up.")
	else:
		coins += 15
		Sfx.play("coins")


## One thing a shop can sell, or {} if there is nothing of that kind.
##   card_up: level up a card you pick.  word: a new word, one level up.
##   skill_up: a level for a skill you have.  skill_new: a skill you lack.
func _shop_item(kind: String) -> Dictionary:
	var item := {"kind": kind, "price": GameData.PRICES[kind]}
	match kind:
		"card_up":
			if deck.is_empty():
				return {}
		"word":
			# A bought word comes one level up. Once every word is in the
			# deck, it is a stronger copy of one you have.
			var fresh := progress.take_fresh(pool, 1)
			var card: Dictionary
			if fresh.is_empty():
				card = deck.pick_random().duplicate()
				card.power += 1
			else:
				card = _make_card(fresh[0])
				card.power = 2
				item["fresh"] = fresh[0]
			item["card"] = card
		"skill_up":
			var owned := abilities.keys().filter(func(id: String) -> bool: return abilities[id] < GameData.MAX_ABILITY_LEVEL)
			if owned.is_empty():
				return {}
			item["id"] = owned.pick_random()
		"skill_new":
			var unowned := GameData.ABILITIES.keys().filter(func(id: String) -> bool: return not abilities.has(id))
			if unowned.is_empty():
				return {}
			item["id"] = unowned.pick_random()
	return item


func _shop_option(item: Dictionary) -> Dictionary:
	var option := {"tag": "%d coins" % item.price}
	if item.price > coins:
		option["note"] = "You need %d more coins." % (item.price - coins)
	match item.kind:
		"card_up":
			option.merge({"title": "Sharpen a card", "body": "Pick a card to level up. It gets 50% stronger.", "color": Color(0.95, 0.75, 0.25)})
		"word":
			var card: Dictionary = item.card
			var type: Dictionary = GameData.CARD_TYPES[card.type]
			option.merge({"title": "%s  =  %s" % [card.word, card.translation], "color": type.color,
				"body": "A new %s word card, already Lv %d." % [type.name, card.power]})
		"skill_up":
			var a: Dictionary = GameData.ABILITIES[item.id]
			var next: int = abilities[item.id] + 1
			option.merge({"title": "%s Lv %d > %d" % [a.name, next - 1, next], "color": a.color, "body": GameData.ability_text(item.id, next)})
		"skill_new":
			var a: Dictionary = GameData.ABILITIES[item.id]
			option.merge({"title": "New skill: %s" % a.name, "color": a.color, "body": GameData.ability_text(item.id, 1)})
	return option


func _buy(item: Dictionary) -> void:
	coins -= item.price
	Sfx.play("coins")
	match item.kind:
		"card_up":
			await _upgrade_card_pick("Sharpen a card", "Pick a card to level up.")
		"word":
			deck.append(item.card)
			draw_pile.append(item.card)
			item.erase("fresh")
			_announce("New word: %s" % item.card.word, UIKit.GOLD)
		"skill_up", "skill_new":
			_gain_ability(item.id)
			_announce("%s %d" % [GameData.ABILITIES[item.id].name, abilities[item.id]], GameData.ABILITIES[item.id].color)
	_update_hud()


## Words that were offered but not bought go back into the pool.
func _return_unsold(items: Array) -> void:
	for item in items:
		if item.has("fresh"):
			pool.append(item.fresh)


## Training multiplies everything the hero starts the run with.
func _apply_training() -> void:
	atk = roundi(atk * atk_scale)
	var hp := roundi(track.player.max_hp * hp_scale)
	track.player.max_hp = hp
	track.player.hp = hp
	track.player.queue_redraw()


## Talents that change what the hero starts the run with. The others are
## read where they are used (see talent_value).
func _apply_talents() -> void:
	var hp := int(talent_value("tough"))
	track.player.max_hp += hp
	track.player.hp += hp
	track.player.queue_redraw()
	atk += int(talent_value("might"))
	coins += int(talent_value("pocket"))


## A stat from equipped gear, e.g. "crit" or "xp".
func gear_value(key: String) -> float:
	return float(gear.get(key, 0))


## What a talent gives at the level the player owns, 0 without it.
func talent_value(id: String) -> float:
	return Profile.talent_value(id)


## The Second Life talent: once per run the hero gets back up instead of
## dying, and the fight goes on.
func _second_life() -> void:
	revived = true
	if autoplay:
		print("SECOND LIFE in round %d" % wave)
	await get_tree().create_timer(0.6).timeout
	track.player.revive(roundi(track.player.max_hp * talent_value("phoenix") / 100.0))
	Sfx.play("reward")
	track.fx.flash(Talents.LIST.phoenix.color)
	track.fx.ring(track.player.center(), Talents.LIST.phoenix.color, 140)
	_announce("SECOND LIFE!", Talents.LIST.phoenix.color.lightened(0.2))
	_update_hud()
	await get_tree().create_timer(0.6).timeout


## The last boss of the level is down: the next level unlocks.
func _level_cleared() -> void:
	cleared = true
	run_over = true
	_pause_button.visible = false
	Sfx.play("reward")
	track.fx.flash(UIKit.GOLD)
	_announce("LEVEL %d CLEARED!" % stage, UIKit.GOLD)
	await get_tree().create_timer(1.6).timeout
	_finish_run()
	get_tree().change_scene_to_file(MENU_SCENE)


func _game_over() -> void:
	run_over = true
	_pause_button.visible = false
	Sfx.play("game_over")
	_announce("DEFEATED", Color(1, 0.4, 0.3))
	await get_tree().create_timer(1.2).timeout
	_finish_run()
	get_tree().change_scene_to_file(MENU_SCENE)


## Saves the run to the profile and hands out gear. Returns the new pieces.
## The menu then opens on the rewards screen.
func _finish_run() -> Array:
	if autoplay:
		print("RUN_END level=%d cleared=%s wave=%d hero_lv=%d" % [stage, cleared, wave, level])
		if OS.get_cmdline_user_args().has("--once"):
			get_tree().quit()
	progress.finish_run(wave)
	if cleared and stage == Profile.level:
		# The first clear of a level pays a bonus: half a level's gold again.
		gold += roundi(GameData.level_gold_mult(stage) * FIRST_CLEAR_GOLD)
	var loot := Profile.finish_run(deck_id, stage, cleared, wave, right_total, wrong_total, level, bosses_beaten, gold, gems)
	var review := missed.slice(0, 6).map(func(w: String) -> String:
		return "%s = %s" % [w, all_cards.filter(func(c: Dictionary) -> bool: return c.word == w)[0].translation])
	Profile.last_run = {"deck": deck_id, "stage": stage, "cleared": cleared, "wave": wave,
		"right": right_total, "wrong": wrong_total, "streak": best_streak, "level": level,
		"gold": gold, "gems": gems, "loot": loot, "missed": review}
	return loot


# --- Gear and pets --------------------------------------------------------

## Flat stats from equipped gear. The rest are read where they are used.
func _apply_gear() -> void:
	atk += int(gear_value("atk"))
	track.player.max_hp += int(gear_value("hp"))
	track.player.hp += int(gear_value("hp"))
	track.player.queue_redraw()


## The pet does its thing every few right answers.
func _pet_act() -> void:
	var info: Dictionary = pet.pet
	var power: float = info.power / 100.0
	var from := track.player.pet_center()
	var fx := track.fx
	_announce(pet.name.to_upper() + "!", pet.color.lightened(0.3))
	match info.kind:
		"bite", "fire":
			var target := track.front_enemy()
			if target == null:
				return
			await fx.projectile(from, target.center(), pet.color, 12.0, 0.2)
			_hit(target, atk * power * damage_bonus())
			if info.kind == "fire" and is_instance_valid(target) and target.is_alive():
				target.ignite(maxi(2, roundi(atk * 0.35)), 3)
		"breath":
			for enemy in track.living():
				fx.projectile(from, enemy.center(), pet.color, 12.0, 0.2)
			await get_tree().create_timer(0.2).timeout
			for enemy in track.living():
				_hit(enemy, atk * power * damage_bonus())
				if enemy.is_alive():
					enemy.ignite(maxi(2, roundi(atk * 0.3)), 3)
		"swoop":
			for enemy in track.living():
				fx.projectile(from, enemy.center(), pet.color, 10.0, 0.2)
			await get_tree().create_timer(0.2).timeout
			for enemy in track.living():
				_hit(enemy, atk * power * damage_bonus())
		"shield":
			fx.ring(from, pet.color, 70)
			track.player.add_shield(roundi(atk * power))
	_update_hud()


# --- Pause ----------------------------------------------------------------

func _notification(what: int) -> void:
	# The Android back button opens and closes the pause menu, and leaving
	# the app pauses the run.
	if _pause_menu == null or run_over:
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_set_paused(not _pause_menu.visible)
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		_set_paused(true)


func _set_paused(on: bool) -> void:
	get_tree().paused = on
	_pause_menu.visible = on


func _build_pause_menu() -> void:
	_pause_menu = Control.new()
	_pause_menu.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_pause_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_menu.visible = false
	var dim := ColorRect.new()
	dim.color = Color(UIKit.BG.darkened(0.3), 0.95)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_menu.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_menu.add_child(center)
	var box := UIKit.vbox(18)
	box.custom_minimum_size.x = 620
	center.add_child(box)
	var title := UIKit.label("Paused", 52)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var resume := UIKit.button("Resume", UIKit.GREEN, 36, 110)
	resume.pressed.connect(_set_paused.bind(false))
	box.add_child(resume)
	box.add_child(UIKit.settings_rows())
	var quit := UIKit.button("Quit run", UIKit.RED.darkened(0.2), 26, 80)
	var armed := [false]
	quit.pressed.connect(func() -> void:
		if not armed[0]:
			armed[0] = true
			quit.text = "Tap again to quit (you keep your gold, gems and gear)"
			return
		run_over = true
		_finish_run()
		get_tree().paused = false
		get_tree().change_scene_to_file(MENU_SCENE))
	box.add_child(quit)
	ui.add_child(_pause_menu)


# --- UI -------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left"):
		_answer(-1)
	elif event.is_action_pressed("ui_right"):
		_answer(1)


func _build_ui() -> void:
	_wave_label = SwipeCard.label("", 28, Color.WHITE)
	ui.add_child(_wave_label)
	_level_label = SwipeCard.label("", 24, Color(0.7, 0.9, 1))
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(_level_label)
	_atk_label = SwipeCard.label("", 24, Color(1, 0.75, 0.6))
	_atk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui.add_child(_atk_label)
	for hud in [_wave_label, _level_label, _atk_label]:
		hud.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.15, 0.8))
		hud.add_theme_constant_override("outline_size", 6)

	_xp_bar = ProgressBar.new()
	_xp_bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.45)
	bg.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.35, 0.75, 1)
	fill.set_corner_radius_all(6)
	_xp_bar.add_theme_stylebox_override("background", bg)
	_xp_bar.add_theme_stylebox_override("fill", fill)
	ui.add_child(_xp_bar)

	_skills = HFlowContainer.new()
	_skills.add_theme_constant_override("h_separation", 8)
	_skills.add_theme_constant_override("v_separation", 8)
	_skills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_skills)

	_coin_pill = UIKit.card(Color(0, 0, 0, 0.45), UIKit.GOLD, 2, 12)
	_coin_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var coin_row := UIKit.hbox(6)
	coin_row.add_child(UIKit.coin(26))
	_coin_label = SwipeCard.label("0", 24, UIKit.GOLD)
	_coin_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.15, 0.8))
	_coin_label.add_theme_constant_override("outline_size", 6)
	coin_row.add_child(_coin_label)
	_coin_pill.add_child(coin_row)
	ui.add_child(_coin_pill)

	_streak_label = SwipeCard.label("", 30, Color.WHITE)
	_streak_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(_streak_label)
	_feedback_label = SwipeCard.label("", 28, Color(1, 0.6, 0.55))
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(_feedback_label)

	_card_layer = Control.new()
	_card_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(_card_layer)

	var colors := [UIKit.BLUE.darkened(0.08), UIKit.ORANGE.darkened(0.05)]
	for i in 2:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", 32)
		button.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.25))
		button.add_theme_constant_override("outline_size", 4)
		# Chunky, with a darker bottom edge that squashes when pressed.
		for state in ["normal", "hover", "pressed", "disabled"]:
			var c: Color = colors[i].darkened(0.2) if state == "pressed" else colors[i]
			var style := UIKit.style(c, 24, c.darkened(0.4), 0, 12)
			style.border_width_bottom = 0 if state == "pressed" else 8
			style.content_margin_top = 20 if state == "pressed" else 12
			style.shadow_color = Color(0, 0, 0, 0.3)
			style.shadow_size = 8
			style.shadow_offset = Vector2(0, 4)
			button.add_theme_stylebox_override(state, style)
		button.add_theme_color_override("font_disabled_color", Color.WHITE)
		button.pressed.connect(func() -> void: _answer(-1 if i == 0 else 1))
		ui.add_child(button)
		_buttons.append(button)

	_pause_button = UIKit.button("II", Color(0, 0, 0, 0.45), 26, 56)
	_pause_button.size = Vector2(64, 56)
	_pause_button.pressed.connect(_set_paused.bind(true))
	ui.add_child(_pause_button)

	_footer = SwipeCard.label("", 20, Color(1, 1, 1, 0.5))
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(_footer)
	# Keep the pick panel above everything else, and the pause menu above that.
	ui.move_child(choice, -1)
	# The coin count stays above the pick panel, so it shows at encounters too.
	ui.move_child(_coin_pill, -1)
	_update_coins()
	_build_pause_menu()


func _card_home() -> Vector2:
	var screen := get_viewport_rect().size
	return Vector2((screen.x - SwipeCard.CARD_SIZE.x) / 2, screen.y - 640)


func _layout() -> void:
	var screen := get_viewport_rect().size
	var margin := 24.0
	_wave_label.position = Vector2(margin, 18)
	_level_label.position = Vector2(0, 22)
	_level_label.size = Vector2(screen.x, 30)
	_pause_button.position = Vector2(screen.x - 64 - margin, 12)
	_pause_button.size = Vector2(64, 56)
	_atk_label.position = Vector2(screen.x - 300 - margin - 80, 22)
	_atk_label.size = Vector2(300, 30)
	_xp_bar.position = Vector2(margin, 64)
	_xp_bar.size = Vector2(screen.x - margin * 2, 14)
	_place_coin_pill()
	_skills.position = Vector2(margin, 92)
	_skills.size = Vector2(screen.x - margin * 3 - _coin_pill.size.x, 80)
	var home := _card_home()
	_streak_label.position = Vector2(0, home.y - 92)
	_streak_label.size = Vector2(screen.x, 40)
	_feedback_label.position = Vector2(0, home.y - 52)
	_feedback_label.size = Vector2(screen.x, 40)
	var button_w := (screen.x - margin * 3) / 2
	for i in 2:
		_buttons[i].position = Vector2(margin + i * (button_w + margin), screen.y - 240)
		_buttons[i].size = Vector2(button_w, 124)
	_footer.position = Vector2(0, screen.y - 90)
	_footer.size = Vector2(screen.x, 30)
	if active != null:
		active.set_home(home)
	_update_ghosts()


## The next two cards peek out from under the active one.
func _update_ghosts() -> void:
	for ghost in _ghosts:
		ghost.queue_free()
	_ghosts.clear()
	var home := _card_home()
	for i in 2:
		var index := draw_pile.size() - 1 - i
		var color := Color(0.4, 0.4, 0.45)
		if index >= 0:
			color = GameData.CARD_TYPES[draw_pile[index].type].color
		var ghost := SwipeCard.make_panel(color, Color(0.98, 0.95, 0.88).darkened(0.15 + 0.15 * i))
		ghost.set_anchors_preset(Control.PRESET_TOP_LEFT)
		var shrink := 24.0 * (i + 1)
		ghost.position = home + Vector2(shrink, 22.0 * (i + 1))
		ghost.size = SwipeCard.CARD_SIZE - Vector2(shrink * 2, 0)
		if i == 0 and index >= 0:
			# While no card is up, the next one shows what it will do.
			var hint := UIKit.hbox(10)
			hint.add_child(SwipeCard.label("Next", 26, color.darkened(0.2)))
			hint.add_child(GameIcon.make("card", draw_pile[index].type, 72))
			hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
			hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
			hint.grow_vertical = Control.GROW_DIRECTION_BOTH
			ghost.add_child(hint)
		_card_layer.add_child(ghost)
		_card_layer.move_child(ghost, 0)
		_ghosts.append(ghost)


func _update_hud() -> void:
	_wave_label.text = "Level %d   Round %d/%d" % [stage, GameData.global_round(stage, wave), GameData.global_round(stage, GameData.ROUNDS_PER_LEVEL)]
	# The hero's level in this run sits with ATK, away from the global level.
	_level_label.text = ""
	_atk_label.text = "Hero Lv %d   ATK %s" % [level, GameData.short(atk)]
	_xp_bar.max_value = xp_needed()
	_xp_bar.value = xp
	for chip in _skills.get_children():
		chip.queue_free()
	if weapons != null:
		for id in weapons.owned:
			_add_chip(["weapon", id], weapons.chip_text(id), GameData.weapon_info(id).color, true)
	for id in relics:
		_add_chip(["relic", id], "", GameData.RELICS[id].color, true)
	for id in abilities:
		_add_chip(["ability", id], str(abilities[id]), GameData.ABILITIES[id].color, false)
	_update_streak()


func _update_coins() -> void:
	if coins == _shown_coins:
		return
	var gained := _shown_coins >= 0 and coins > _shown_coins
	_shown_coins = coins
	_coin_label.text = GameData.short(coins)
	_coin_pill.reset_size()
	_place_coin_pill()
	if gained:
		# A little bounce when coins come in.
		_coin_pill.pivot_offset = _coin_pill.size / 2
		var t := _coin_pill.create_tween()
		t.tween_property(_coin_pill, "scale", Vector2(1.2, 1.2), 0.08)
		t.tween_property(_coin_pill, "scale", Vector2.ONE, 0.15)


func _place_coin_pill() -> void:
	var screen := get_viewport_rect().size
	_coin_pill.position = Vector2(screen.x - 24 - _coin_pill.size.x, 92)


## A small HUD badge: the icon, then a short number like a level or charge.
func _add_chip(icon: Array, text: String, color: Color, solid: bool) -> void:
	var chip := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color.darkened(0.55), 0.9) if solid else Color(0, 0, 0, 0.4)
	style.border_color = color
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 6
	style.content_margin_right = 10 if text != "" else 6
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	chip.add_theme_stylebox_override("panel", style)
	var row := UIKit.hbox(4)
	row.add_child(GameIcon.make(icon[0], icon[1], 32))
	if text != "":
		row.add_child(SwipeCard.label(text, 17, color.lightened(0.3)))
	chip.add_child(row)
	_skills.add_child(chip)


func _update_streak() -> void:
	if streak >= 2:
		var step := STREAK_STEP + GameData.ability_value("streak", abilities.get("streak", 0)) / 100.0
		_streak_label.text = "Streak %d   x%.1f" % [streak, 1.0 + (streak_for_bonus() - 1) * step]
		_streak_label.add_theme_color_override("font_color", Color(1, 0.75, 0.3))
	else:
		_streak_label.text = "Swipe the card to the right answer"
		_streak_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	var next := ""
	if draw_pile.size() > 0:
		next = "   Next: %s" % GameData.CARD_TYPES[draw_pile.back().type].name
	_footer.text = "Deck %d%s   Gold %d" % [deck.size(), next, gold]
	if not pet.is_empty():
		_footer.text += "   %s %d/%d" % [pet.name, pet_charge, pet.pet.every]


func _announce(text: String, color: Color) -> void:
	var screen := get_viewport_rect().size
	var label := SwipeCard.label(text, 40, color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(screen.x, 50)
	_announcing += 1
	label.position = Vector2(0, track.ground_y() - 230 + 48 * ((_announcing - 1) % 3))
	label.pivot_offset = label.size / 2
	label.scale = Vector2(0.6, 0.6)
	ui.add_child(label)
	ui.move_child(label, choice.get_index())
	var t := label.create_tween()
	t.tween_property(label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.6)
	t.tween_property(label, "modulate:a", 0.0, 0.3)
	t.tween_callback(func() -> void:
		_announcing -= 1
		label.queue_free())

