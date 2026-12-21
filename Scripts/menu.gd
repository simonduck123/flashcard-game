extends Control
## The start menu. A bottom tab bar switches between Home (play), Decks
## (your decks, the public library and importing your own), Hero (gear and
## merging), Talents (permanent upgrades drawn on the talent wheel), Store
## (chests for gold), Profile (name, look, stats and run history) and
## Settings. After a run it opens on the rewards screen.
## Everything is built in code, like the rest of the game.

const RUN_SCENE := "res://Scenes/Main.tscn"
## Play sits in the middle of the tab bar. Settings opens from Profile.
const TABS := ["store", "hero", "talents", "home", "decks", "profile"]
const TAB_NAMES := {"home": "PLAY", "decks": "Decks", "hero": "Hero", "talents": "Talents", "store": "Store", "profile": "Profile"}
const TAB_COLORS := {"home": UIKit.RED, "decks": UIKit.ORANGE, "hero": UIKit.PURPLE, "talents": UIKit.PINK, "store": UIKit.GOLD,
	"profile": UIKit.TEAL, "settings": UIKit.TEAL, "rewards": UIKit.RED}
const DECK_VIEWS := {"mine": "My decks", "library": "Library", "import": "Import"}

var _screen := "home"
var _hero_slot := "weapon"
var _progress := WordProgress.new()
var _deck_words := {}
var _content: Control
var _nav: HBoxContainer
var _reset_armed := false
## The Decks tab: which part is showing, and what the player has typed.
var _decks_view := "mine"
var _decks_message := ""
var _decks_message_ok := true
var _remove_armed := ""
var _library_query := ""
var _import_name := ""
var _import_language := ""
var _import_text := ""
var _file_dialog: FileDialog
## The counters in the header of the open screen.
var _gold_pill: PanelContainer
var _gem_pill: PanelContainer


func _ready() -> void:
	get_tree().quit_on_go_back = false
	var args := OS.get_cmdline_user_args()
	if args.has("--autoplay"):
		# Testing aid: skip the menu and play a run by itself.
		Profile.last_run = {}
		# Spin the talent wheel for every gem, like a player would.
		while not Profile.draw_talent().is_empty():
			pass
		# Spend gold on training like a player would, cheapest stat first.
		var stat := "atk" if Profile.training_cost("atk") <= Profile.training_cost("hp") else "hp"
		while Profile.train(stat):
			stat = "atk" if Profile.training_cost("atk") <= Profile.training_cost("hp") else "hp"
		# Merge gear and wear the best piece in every slot.
		Profile.merge_all()
		for p in Profile.bag:
			var slot: String = Equipment.ITEMS[p.id].slot
			var worn := Profile.piece(Profile.equipped.get(slot, -1))
			if worn.is_empty() or p.tier > worn.tier:
				Profile.equip(p.uid)
		start_run.call_deferred()
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UIKit.background())

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	var top := maxf(28.0, _safe_top())
	for side in ["left", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	margin.add_theme_constant_override("margin_top", int(top))
	add_child(margin)
	var column := UIKit.vbox(16)
	margin.add_child(column)
	_content = UIKit.vbox(18)
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_content)
	_nav = UIKit.hbox(6)
	column.add_child(_nav)

	for arg in args:
		if arg.begins_with("--screen="):
			_screen = arg.trim_prefix("--screen=")
		elif arg.begins_with("--slot="):
			_hero_slot = arg.trim_prefix("--slot=")
		elif arg.begins_with("--gold="):
			# Testing aid: start with gold to try the store.
			Profile.gold = arg.trim_prefix("--gold=").to_int()
		elif arg.begins_with("--gems="):
			# Testing aid: start with gems to try the talent wheel.
			Profile.gems = arg.trim_prefix("--gems=").to_int()
		elif arg.begins_with("--talents="):
			# Testing aid: this many free spins of the talent wheel.
			for i in arg.trim_prefix("--talents=").to_int():
				Profile.gems += Profile.draw_gems()
				Profile.gold += Profile.draw_gold()
				Profile.draw_talent()
		elif arg == "--legendary":
			# Testing aid: the next spin lands on a legendary talent.
			Profile.talent_dry = Talents.PITY
		elif arg.begins_with("--level="):
			# Testing aid: jump to a level.
			Profile.level = clampi(arg.trim_prefix("--level=").to_int(), 1, GameData.MAX_LEVEL)
		elif arg.begins_with("--streak="):
			# Testing aid: pretend you played every day for this many days
			# before today, then open the game today.
			var days := arg.trim_prefix("--streak=").to_int()
			var now := Time.get_unix_time_from_system()
			Profile.streak = 0
			Profile.days_played = []
			Profile.reset_on = ""
			for i in range(days, 0, -1):
				Profile.check_in(Time.get_date_string_from_unix_time(int(now) - i * 86400))
			Profile.check_in()
		elif arg.begins_with("--view="):
			_decks_view = arg.trim_prefix("--view=")
		elif arg.begins_with("--import="):
			# Testing aid: import a deck file straight away.
			_import_file(arg.trim_prefix("--import="))
		elif arg.begins_with("--loot="):
			# Testing aid: add random gear to try merging.
			for i in arg.trim_prefix("--loot=").to_int():
				var drop := Equipment.roll_drop()
				Profile.add_piece(drop.id, drop.tier)
	# On a computer you can also drop a deck file on the window.
	get_window().files_dropped.connect(func(files: PackedStringArray) -> void:
		if not files.is_empty():
			_import_file(files[0]))
	if not Profile.last_run.is_empty():
		_screen = "rewards"
	show_screen(_screen)
	if args.has("--spin"):
		# Testing aid: open the talent wheel and let it spin by itself.
		_spin_talent_wheel.call_deferred(true)


## The notch / status bar height on phones, in viewport pixels.
func _safe_top() -> float:
	var safe := DisplayServer.get_display_safe_area()
	var screen := DisplayServer.screen_get_size()
	if screen.y <= 0 or safe.size.y <= 0:
		return 0.0
	return safe.position.y * get_viewport_rect().size.y / screen.y


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and _content != null and _screen == "home":
		# Profile checks in first, so a new day shows straight away.
		Profile.check_in()
		show_screen("home")
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _screen == "home":
			get_tree().quit()
		elif _screen == "settings":
			show_screen("profile")
		else:
			show_screen("home")


func start_run() -> void:
	get_tree().change_scene_to_file(RUN_SCENE)


func show_screen(screen: String) -> void:
	var scroll := 0
	if screen == _screen and _content != null:
		var old := _content.find_children("*", "ScrollContainer", true, false)
		if not old.is_empty():
			scroll = (old[0] as ScrollContainer).scroll_vertical
	_screen = screen
	_reset_armed = false
	if screen != "rewards":
		Profile.last_run = {}
	if screen != "decks":
		_decks_message = ""
		_remove_armed = ""
	for child in _content.get_children():
		child.queue_free()
	match screen:
		"hero":
			_build_hero()
		"talents":
			_build_talents()
		"store":
			_build_store()
		"rewards":
			_build_rewards()
		"profile":
			_build_profile()
		"settings":
			_build_settings()
		"decks":
			_build_decks()
		_:
			_screen = "home"
			_build_home()
	_build_nav()
	if scroll > 0:
		_restore_scroll.call_deferred(scroll)
	if _screen == "home" and not Profile.streak_news.is_empty():
		_show_streak_news.call_deferred()


func _restore_scroll(value: int) -> void:
	await get_tree().process_frame
	var found := _content.find_children("*", "ScrollContainer", true, false)
	if not found.is_empty():
		(found[0] as ScrollContainer).scroll_vertical = value


func _build_nav() -> void:
	for child in _nav.get_children():
		child.queue_free()
	_nav.visible = _screen != "rewards"
	_nav.alignment = BoxContainer.ALIGNMENT_CENTER
	var current := "profile" if _screen == "settings" else _screen
	for tab in TABS:
		var active: bool = tab == current
		var color: Color = TAB_COLORS[tab]
		var b: Button
		if tab == "home":
			# The main button: bigger than the rest and always bright red.
			b = UIKit.button(TAB_NAMES[tab], color, 34, 112)
			b.custom_minimum_size.x = 176
			b.add_theme_color_override("font_outline_color", color.darkened(0.5))
			b.add_theme_constant_override("outline_size", 8)
		else:
			b = UIKit.button(TAB_NAMES[tab], color if active else color.darkened(0.5).lerp(UIKit.PANEL, 0.35), 21, 80)
			b.add_theme_color_override("font_color", Color.WHITE if active else color.lightened(0.45))
			UIKit.expand(b)
			b.size_flags_vertical = Control.SIZE_SHRINK_END
		if tab == "home" and _screen == "home":
			# Already on the home screen: the big button starts the run.
			b.pressed.connect(start_run)
		else:
			b.pressed.connect(show_screen.bind(tab))
		if tab == "profile":
			_add_badge(b, Profile.achievements_ready(_progress.learned_count()))
		elif tab == "talents":
			_add_badge(b, Profile.draws_ready())
		_nav.add_child(b)


## A small red dot with a number in the corner of a tab, for rewards waiting.
func _add_badge(b: Button, count: int) -> void:
	if count <= 0:
		return
	var dot := PanelContainer.new()
	dot.add_theme_stylebox_override("panel", UIKit.style(UIKit.RED, 16, Color.WHITE, 2, 0))
	dot.custom_minimum_size = Vector2(32, 32)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UIKit.label(str(mini(count, 9)) + ("+" if count > 9 else ""), 18, Color.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dot.add_child(l)
	dot.anchor_left = 1.0
	dot.anchor_right = 1.0
	dot.offset_left = -24
	dot.offset_right = 8
	dot.offset_top = -10
	dot.offset_bottom = 22
	b.add_child(dot)


## A title row with an optional back button.
func _header(title: String, back := "") -> HBoxContainer:
	var color: Color = TAB_COLORS.get(_screen, UIKit.BLUE)
	var row := UIKit.hbox(14)
	if back != "":
		var b := UIKit.button("<", color, 32, 72)
		b.custom_minimum_size.x = 72
		b.pressed.connect(show_screen.bind(back))
		row.add_child(b)
	var l := UIKit.label(title, 44, Color.WHITE)
	l.add_theme_color_override("font_outline_color", color.darkened(0.25))
	l.add_theme_constant_override("outline_size", 12)
	UIKit.expand(l)
	row.add_child(l)
	_gold_pill = UIKit.gold_pill(Profile.gold)
	row.add_child(_gold_pill)
	_content.add_child(row)
	return row


## A box that shows the player's character with their gear on.
func _hero_stage(height: float, char_scale: float) -> Control:
	var stage := PanelContainer.new()
	stage.custom_minimum_size.y = height
	# The panel's rounded shape clips the scenery; the border goes on top.
	stage.add_theme_stylebox_override("panel", UIKit.style(Scenery.SKY_TOP, 26, Color.TRANSPARENT, 0, 0))
	stage.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(holder)
	var frame := Panel.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var border := UIKit.style(Color.TRANSPARENT, 26, Color(1, 1, 1, 0.25), 3, 0)
	border.draw_center = false
	frame.add_theme_stylebox_override("panel", border)
	stage.add_child(frame)
	# The same dusk scene as the battles, so the hero stands in their world.
	var floor_at := func() -> float: return holder.size.y - 40.0
	var started := Time.get_ticks_msec()
	holder.draw.connect(func() -> void:
		Scenery.draw(holder, Rect2(Vector2.ZERO, holder.size), floor_at.call(), (Time.get_ticks_msec() - started) / 1000.0))
	var redraw := Timer.new()
	redraw.wait_time = 1.0 / 30.0
	redraw.autostart = true
	redraw.timeout.connect(holder.queue_redraw)
	holder.add_child(redraw)
	var fighter := Fighter.new().setup(Profile.player_name, 100, Profile.skin_color(), true)
	fighter.show_bars = false
	fighter.gear = Profile.equipped_ids()
	fighter.scale = Vector2(char_scale, char_scale)
	holder.add_child(fighter)
	stage.move_child(frame, -1)
	var place := func() -> void:
		fighter.position = Vector2(holder.size.x / 2 + 20 * char_scale, floor_at.call())
		holder.queue_redraw()
	holder.resized.connect(place)
	place.call_deferred()
	return stage


## Calls `action` when `control` is tapped, but not when a drag (to scroll
## the list) happens to end on it.
func _on_tap(control: Control, action: Callable) -> void:
	var start := [Vector2.INF]
	control.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				start[0] = event.global_position
			elif start[0].distance_to(event.global_position) < 24:
				Sfx.play("tap")
				action.call())


# --- Home -----------------------------------------------------------------

func _build_home() -> void:
	var top := UIKit.hbox(14)
	var profile_button := UIKit.button("  %s" % Profile.player_name, UIKit.PANEL, 26, 72)
	profile_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	profile_button.icon = _avatar_texture()
	profile_button.pressed.connect(show_screen.bind("profile"))
	top.add_child(profile_button)
	top.add_child(UIKit.expand(Control.new()))
	var streak_pill := _streak_pill()
	_on_tap(streak_pill, _show_streak)
	top.add_child(streak_pill)
	var ready := Profile.merges_ready()
	if ready > 0:
		var merge := UIKit.button("%d merge%s" % [ready, "" if ready == 1 else "s"], UIKit.GREEN, 22, 60)
		merge.custom_minimum_size.x = 150
		merge.pressed.connect(show_screen.bind("hero"))
		top.add_child(merge)
	top.add_child(UIKit.gold_pill(Profile.gold))
	_content.add_child(top)

	var title := UIKit.label("FLASHCARD\nHEROES", 64, Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", Color(0.85, 0.3, 0.2))
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_constant_override("line_spacing", -8)
	_content.add_child(title)

	var stage := _hero_stage(300, 2.5)
	stage.mouse_filter = Control.MOUSE_FILTER_STOP
	_on_tap(stage, show_screen.bind("hero"))
	_content.add_child(stage)
	var hint := UIKit.label("Tap your hero to change gear", 20, UIKit.TEXT_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(hint)

	_content.add_child(UIKit.spacer())
	_content.add_child(_level_card())
	_content.add_child(_deck_card(Profile.deck_id, true))



## The level you play next, on the home screen. Levels are the same for
## every deck.
func _level_card() -> PanelContainer:
	var c := UIKit.card(UIKit.PANEL, UIKit.RED, 2, 18)
	var box := UIKit.vbox(8)
	c.add_child(box)
	var row := UIKit.hbox(10)
	var title := UIKit.label("LEVEL %d" % Profile.level, 44, Color.WHITE)
	title.add_theme_color_override("font_outline_color", UIKit.RED.darkened(0.3))
	title.add_theme_constant_override("outline_size", 10)
	UIKit.expand(title)
	row.add_child(title)
	var of := UIKit.label("of %d" % GameData.MAX_LEVEL, 22, UIKit.TEXT_DIM)
	of.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(of)
	box.add_child(row)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 12
	bar.max_value = GameData.MAX_LEVEL
	bar.value = maxf(Profile.levels_cleared(), GameData.MAX_LEVEL * 0.01)
	bar.add_theme_stylebox_override("background", UIKit.style(Color(0, 0, 0, 0.4), 6, Color.TRANSPARENT, 0, 0))
	bar.add_theme_stylebox_override("fill", UIKit.style(UIKit.RED, 6, Color.TRANSPARENT, 0, 0))
	box.add_child(bar)
	box.add_child(UIKit.label("Rounds %d-%d, a boss every %d rounds. Beating a boss heals %d%%. Enemies x%s stronger than level 1." % [
		GameData.global_round(Profile.level, 1), GameData.global_round(Profile.level, GameData.ROUNDS_PER_LEVEL),
		GameData.BOSS_EVERY, roundi(GameData.BOSS_HEAL * 100),
		_mult_text(GameData.level_mult(Profile.level) / GameData.level_mult(1))], 20, Color(1, 1, 1, 0.8), true))
	return c


# --- Daily streak ---------------------------------------------------------

const STREAK_COLOR := Color(1.0, 0.5, 0.12)
const WEEKDAYS := ["S", "M", "T", "W", "T", "F", "S"]


## A little flame, drawn in code like the rest of the game. Grey when the
## streak is at 0.
func _flame(size: float, lit := true) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(size, size)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var outer := STREAK_COLOR if lit else Color(1, 1, 1, 0.35)
	var inner := UIKit.GOLD if lit else Color(1, 1, 1, 0.2)
	c.draw.connect(func() -> void:
		for layer in [[outer, 1.0], [inner, 0.55]]:
			var s: float = size * layer[1]
			var r := s * 0.3
			# A round bottom with a pointed tip, leaning a little to the right.
			var mid := Vector2(size / 2, size - r - (size - s) * 0.08)
			var tip := mid + Vector2(r * 0.25, -s * 0.68)
			var points := PackedVector2Array()
			for i in 17:
				var a := deg_to_rad(-20.0 + 220.0 * i / 16.0)
				points.append(mid + Vector2(cos(a), sin(a)) * r)
			points.append(mid + Vector2(-r * 0.55, -r * 1.1))
			points.append(tip)
			points.append(mid + Vector2(r * 0.85, -r * 0.9))
			c.draw_colored_polygon(points, layer[0]))
	return c


## The streak counter on the home screen. Tap it for the week view.
func _streak_pill() -> PanelContainer:
	var days := Profile.current_streak()
	var p := UIKit.card(Color(0, 0, 0, 0.35), STREAK_COLOR if days > 0 else Color(1, 1, 1, 0.25), 2, 10)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var row := UIKit.hbox(6)
	row.add_child(_flame(30, days > 0))
	row.add_child(UIKit.label(str(days), 26, STREAK_COLOR.lightened(0.3) if days > 0 else UIKit.TEXT_DIM))
	p.add_child(row)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


## The last 7 days as circles, lit on the days you played.
func _week_row() -> HBoxContainer:
	var row := UIKit.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var now := int(Time.get_unix_time_from_system())
	for i in range(6, -1, -1):
		var date := Time.get_date_dict_from_unix_time(now - i * 86400)
		var key := "%04d-%02d-%02d" % [date.year, date.month, date.day]
		var played := Profile.days_played.has(key)
		var col := UIKit.vbox(4)
		var dot := PanelContainer.new()
		dot.custom_minimum_size = Vector2(62, 62)
		dot.add_theme_stylebox_override("panel", UIKit.style(STREAK_COLOR if played else Color(0, 0, 0, 0.35), 31,
			Color.WHITE if i == 0 else Color.TRANSPARENT, 3 if i == 0 else 0, 0))
		var center := CenterContainer.new()
		center.add_child(_flame(34, played))
		dot.add_child(center)
		col.add_child(dot)
		var day_label := UIKit.label("Today" if i == 0 else WEEKDAYS[date.weekday], 18, Color.WHITE if i == 0 else UIKit.TEXT_DIM)
		day_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(day_label)
		row.add_child(col)
	return row


func _streak_title(days: int) -> Label:
	var t := UIKit.label("%d DAY STREAK" % days if days != 1 else "1 DAY STREAK", 44, STREAK_COLOR.lightened(0.35))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_outline_color", STREAK_COLOR.darkened(0.5))
	t.add_theme_constant_override("outline_size", 10)
	return t


func _centered_label(text: String, size: int, color: Color) -> Label:
	var l := UIKit.label(text, size, color, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## Tapping the streak pill: this week, your best and tomorrow's reward.
func _show_streak() -> void:
	var days := Profile.current_streak()
	var box := _popup()
	var top := CenterContainer.new()
	top.add_child(_flame(96, days > 0))
	box.add_child(top)
	box.add_child(_streak_title(days))
	box.add_child(_week_row())
	box.add_child(_centered_label("Best streak: %d days" % Profile.best_streak, 22, UIKit.TEXT_DIM))
	box.add_child(_milestone_row(days))
	box.add_child(_centered_label("Open the game every day to keep your streak going. Come back tomorrow for +%s gold." % GameData.short(Profile.streak_gold(days + 1)), 20, Color(1, 1, 1, 0.85)))
	var ok := UIKit.button("OK", UIKit.BLUE, 28, 76)
	ok.pressed.connect(_close_popups)
	box.add_child(ok)


## A chest with its name, for streak milestones.
func _chest_prize(chest_id: String, caption: String) -> PanelContainer:
	var chest: Dictionary = Equipment.CHESTS[chest_id]
	var c := UIKit.card(Color(0, 0, 0, 0.3), chest.color, 2, 14)
	var row := UIKit.hbox(16)
	c.add_child(row)
	row.add_child(_chest_icon(chest.color, 72))
	var text := UIKit.vbox(2)
	UIKit.expand(text)
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_child(UIKit.label(caption, 20, UIKit.TEXT_DIM, true))
	text.add_child(UIKit.label(chest.name, 28, chest.color.lightened(0.3)))
	row.add_child(text)
	return c


## The next free chest the streak is heading for.
func _milestone_row(days: int) -> PanelContainer:
	var next := Profile.next_streak_chest(days)
	var to_go: int = next.day - days
	return _chest_prize(next.chest, "Day %d: free chest (%d day%s to go)" % [next.day, to_go, "" if to_go == 1 else "s"])


## Shown on the first visit of a new day: the streak and the day's gold.
func _show_streak_news() -> void:
	var news: Dictionary = Profile.streak_news
	Profile.streak_news = {}
	if news.is_empty() or _screen != "home":
		return
	_close_popups()
	show_screen("home")  # Update the gold and streak counters.
	Sfx.play("reward")
	var box := _popup()
	var top := CenterContainer.new()
	top.add_child(_flame(110))
	box.add_child(top)
	box.add_child(_streak_title(news.streak))
	var message := "Welcome back! Your streak continues."
	if news.streak == 1 and news.lost > 1:
		message = "You missed a day, so your %d day streak ended. Start a new one today!" % news.lost
	elif news.streak == 1:
		message = "Your streak starts today. Come back tomorrow to keep it going!"
	elif news.streak % 7 == 0:
		message = "A whole week in a row! Today's gold is doubled."
	box.add_child(_centered_label(message, 22, Color(1, 1, 1, 0.85)))
	box.add_child(_week_row())
	var gold_row := UIKit.hbox(10)
	gold_row.alignment = BoxContainer.ALIGNMENT_CENTER
	gold_row.add_child(UIKit.coin(40))
	gold_row.add_child(UIKit.label("+%s gold" % GameData.short(news.gold), 34, UIKit.GOLD))
	box.add_child(gold_row)
	if news.chest != "":
		box.add_child(_chest_prize(news.chest, "Streak milestone!"))
	else:
		box.add_child(_milestone_row(news.streak))
	var ok := UIKit.button("Open chest" if news.chest != "" else "Collect", UIKit.GREEN, 30, 84)
	ok.pressed.connect(func() -> void:
		Sfx.play("coins")
		_close_popups()
		if news.chest != "":
			_open_chest_animated(Equipment.CHESTS[news.chest], news.loot))
	box.add_child(ok)


static func _mult_text(m: float) -> String:
	return "%.1f" % m if m < 100 else GameData.short(m)


func _avatar_texture() -> Texture2D:
	return ImageTexture.create_from_image(UIKit._circle_image(44, Profile.skin_color()))


## One of the player's decks: name, description and how far you got with it.
## On the home screen it has a Change button. In the Decks tab tapping the
## card picks it, and it can be copied to share or (if you added it) removed.
func _deck_card(id: String, on_home: bool) -> PanelContainer:
	var deck := DeckLibrary.info(id)
	var selected := id == Profile.deck_id
	var border: Color = deck.color if (selected or on_home) else Color(1, 1, 1, 0.08)
	var c := UIKit.card(UIKit.PANEL, border, 4 if selected and not on_home else 2)
	var box := UIKit.vbox(8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(box)
	var top := UIKit.hbox(10)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var source_names := {"builtin": "INCLUDED", "imported": "IMPORTED", "community": "FROM LIBRARY"}
	var tag := UIKit.label("DECK" if on_home else "%s  ·  %s" % [deck.language.to_upper(), source_names[deck.source]],
		18, deck.color.lightened(0.2))
	UIKit.expand(tag)
	top.add_child(tag)
	if selected and not on_home:
		top.add_child(UIKit.label("SELECTED", 18, UIKit.GREEN.lightened(0.3)))
	box.add_child(top)
	box.add_child(UIKit.label(deck.name, 36, Color.WHITE, true))
	box.add_child(UIKit.label(deck.desc, 20, UIKit.TEXT_DIM, true))

	var words := _words_of(id)
	var learned := _learned_count(id)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 14
	bar.max_value = maxi(1, words.size())
	bar.value = learned
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", UIKit.style(Color(0, 0, 0, 0.4), 7, Color.TRANSPARENT, 0, 0))
	bar.add_theme_stylebox_override("fill", UIKit.style(deck.color, 7, Color.TRANSPARENT, 0, 0))
	box.add_child(bar)

	var stats := UIKit.hbox(10)
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var info := UIKit.label("%d / %d words learned" % [learned, words.size()], 20, Color(1, 1, 1, 0.8))
	UIKit.expand(info)
	stats.add_child(info)
	if on_home:
		var change := UIKit.button("Change", UIKit.PANEL_LIGHT, 22, 56)
		change.custom_minimum_size.x = 140
		change.pressed.connect(_show_decks_view.bind("mine"))
		stats.add_child(change)
	box.add_child(stats)
	if on_home:
		return c

	var actions := UIKit.hbox(10)
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var by := UIKit.label("by %s" % deck.author if deck.author != "" else "", 18, UIKit.TEXT_DIM)
	by.clip_text = true
	UIKit.expand(by)
	actions.add_child(by)
	var share := _small_button("Copy CSV")
	share.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(DeckLibrary.export_text(id))
		_say("Copied \"%s\" as CSV text. Paste it anywhere to share it." % deck.name))
	actions.add_child(share)
	if deck.source != "builtin":
		var armed := _remove_armed == id
		var remove := _small_button("Tap again to remove" if armed else "Remove", UIKit.RED.darkened(0.2) if armed else UIKit.PANEL_LIGHT)
		remove.pressed.connect(func() -> void:
			if not armed:
				_remove_armed = id
				_decks_message = ""
				show_screen("decks")
				return
			DeckLibrary.remove(id)
			_deck_words.erase(id)
			if Profile.deck_id == id:
				Profile.choose_deck(GameData.DEFAULT_DECK)
			_say("Removed \"%s\". Your word progress is kept." % deck.name))
		actions.add_child(remove)
	box.add_child(actions)

	c.mouse_filter = Control.MOUSE_FILTER_PASS
	_on_tap(c, func() -> void:
		Profile.choose_deck(id)
		_say("\"%s\" is now your deck. Press Play to start." % deck.name))
	return c


func _words_of(id: String) -> Array[Dictionary]:
	if not _deck_words.has(id):
		_deck_words[id] = DeckLibrary.cards(id)
	return _deck_words[id]


func _learned_count(id: String) -> int:
	var count := 0
	for card in _words_of(id):
		if _progress.is_learned(card.word):
			count += 1
	return count


# --- Decks ----------------------------------------------------------------

## The Decks tab has three parts: the decks on this device, the public
## library to download more from, and importing a deck of your own.
func _build_decks() -> void:
	if not DECK_VIEWS.has(_decks_view):
		_decks_view = "mine"
	_header("Decks")
	var views := UIKit.hbox(8)
	for view in DECK_VIEWS:
		var b := UIKit.button(DECK_VIEWS[view], UIKit.BLUE if view == _decks_view else UIKit.PANEL, 22, 64)
		UIKit.expand(b)
		b.pressed.connect(_show_decks_view.bind(view))
		views.add_child(b)
	_content.add_child(views)
	if _decks_message != "":
		var color := UIKit.GREEN if _decks_message_ok else UIKit.RED
		var note := UIKit.card(Color(color, 0.18), color, 2, 14)
		note.add_child(UIKit.label(_decks_message, 20, Color.WHITE, true))
		_content.add_child(note)
	match _decks_view:
		"library":
			_build_decks_library()
		"import":
			_build_decks_import()
		_:
			_build_decks_mine()


## Opens the Decks tab on one of its parts, scrolled to the top.
func _show_decks_view(view: String) -> void:
	_decks_view = view
	_decks_message = ""
	_remove_armed = ""
	_screen = ""
	show_screen("decks")


## Shows a message at the top of the Decks tab.
func _say(message: String, ok := true) -> void:
	_decks_message = message
	_decks_message_ok = ok
	_remove_armed = ""
	show_screen("decks")


func _small_button(text: String, color := UIKit.PANEL_LIGHT) -> Button:
	var b := UIKit.button(text, color, 20, 52)
	b.custom_minimum_size.x = 130
	# Taps on the button should not also count as a tap on the card behind it.
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	return b


func _text_field(text: String, placeholder: String) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = text
	edit.placeholder_text = placeholder
	edit.custom_minimum_size.y = 60
	edit.add_theme_font_size_override("font_size", 24)
	edit.add_theme_stylebox_override("normal", UIKit.style(Color(0, 0, 0, 0.3), 14, Color(1, 1, 1, 0.15), 2, 12))
	edit.add_theme_stylebox_override("focus", UIKit.style(Color(0, 0, 0, 0.3), 14, UIKit.BLUE, 2, 12))
	edit.text_submitted.connect(func(_text: String) -> void: edit.release_focus())
	return edit


func _build_decks_mine() -> void:
	var list := UIKit.vbox(16)
	var decks := DeckLibrary.all()
	var ids := decks.keys()
	# Decks you added come first, then the ones that ship with the game.
	ids.sort_custom(func(a: String, b: String) -> bool:
		var a_own: bool = decks[a].source != "builtin"
		var b_own: bool = decks[b].source != "builtin"
		return a_own and not b_own if a_own != b_own else decks[a].name.naturalnocasecmp_to(decks[b].name) < 0)
	for id in ids:
		list.add_child(_deck_card(id, false))
	var more := UIKit.hbox(10)
	var browse := UIKit.button("Browse the library", UIKit.PANEL_LIGHT, 22, 68)
	browse.pressed.connect(_show_decks_view.bind("library"))
	more.add_child(UIKit.expand(browse))
	var add := UIKit.button("Import a deck", UIKit.PANEL_LIGHT, 22, 68)
	add.pressed.connect(_show_decks_view.bind("import"))
	more.add_child(UIKit.expand(add))
	list.add_child(more)
	_content.add_child(UIKit.scroller(list))


# The public library. CommunityLibrary fakes the server for now.

func _build_decks_library() -> void:
	var search := _text_field(_library_query, "Search by name, language or author")
	_content.add_child(search)
	var list := UIKit.vbox(16)
	_content.add_child(UIKit.scroller(list))
	search.text_changed.connect(func(text: String) -> void:
		_library_query = text
		_fill_library(list))
	_fill_library(list)


func _fill_library(list: VBoxContainer) -> void:
	var query := _library_query
	for child in list.get_children():
		child.queue_free()
	var loading := UIKit.label("Loading decks...", 22, UIKit.TEXT_DIM)
	loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading.custom_minimum_size.y = 120
	list.add_child(loading)
	var entries := await CommunityLibrary.fetch_catalog(get_tree(), query)
	# The player may have typed more, or left the screen, while we waited.
	if not is_instance_valid(list) or query != _library_query:
		return
	for child in list.get_children():
		child.queue_free()
	if entries.is_empty():
		var none := UIKit.label("No decks match \"%s\"." % query, 22, UIKit.TEXT_DIM, true)
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list.add_child(none)
	for entry in entries:
		list.add_child(_library_card(entry))
	var soon := UIKit.card(UIKit.PANEL, Color(1, 1, 1, 0.08), 2, 16)
	soon.add_child(UIKit.label("This is an early look with a few sample decks. Sharing your own decks with everyone is coming later. Until then, use Copy CSV on any deck to send it to a friend.",
		18, UIKit.TEXT_DIM, true))
	list.add_child(soon)


func _library_card(entry: Dictionary) -> PanelContainer:
	var local_id := CommunityLibrary.installed_id(entry.id)
	var installed := CommunityLibrary.is_installed(entry.id)
	var c := UIKit.card(UIKit.PANEL, Color(1, 1, 1, 0.08), 2)
	var box := UIKit.vbox(6)
	c.add_child(box)
	box.add_child(UIKit.label(entry.language.to_upper(), 18, UIKit.BLUE.lightened(0.3)))
	box.add_child(UIKit.label(entry.name, 32, Color.WHITE, true))
	box.add_child(UIKit.label(entry.description, 20, UIKit.TEXT_DIM, true))
	var row := UIKit.hbox(10)
	var facts := UIKit.label("%d words   by %s\n%s downloads" % [entry.words, entry.author, _short_number(entry.downloads)],
		18, Color(1, 1, 1, 0.8))
	facts.clip_text = true
	UIKit.expand(facts)
	row.add_child(facts)
	var action: Button
	if installed and Profile.deck_id == local_id:
		action = UIKit.button("Selected", UIKit.PANEL_LIGHT, 22, 60)
		action.disabled = true
	elif installed:
		action = UIKit.button("Use", UIKit.BLUE, 22, 60)
		action.pressed.connect(func() -> void:
			Profile.choose_deck(local_id)
			_say("\"%s\" is now your deck. Press Play to start." % entry.name))
	else:
		action = UIKit.button("Get", UIKit.GREEN, 22, 60)
		action.pressed.connect(func() -> void:
			action.disabled = true
			action.text = "Getting..."
			var result := await CommunityLibrary.download(get_tree(), entry.id)
			_deck_words.clear()
			if _screen != "decks":
				return
			if result.error != "":
				_say(result.error, false)
			else:
				_say("Added \"%s\" to your decks." % entry.name))
	action.custom_minimum_size.x = 150
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(action)
	box.add_child(row)
	return c


static func _short_number(n: int) -> String:
	return "%.1fk" % (n / 1000.0) if n >= 1000 else str(n)


# Importing your own deck, from a file or from pasted text.

func _build_decks_import() -> void:
	var body := UIKit.vbox(16)
	_content.add_child(UIKit.scroller(body))

	var from_file := UIKit.card()
	var file_box := UIKit.vbox(10)
	from_file.add_child(file_box)
	file_box.add_child(UIKit.label("From a file", 28))
	file_box.add_child(UIKit.label("A deck is a CSV file: one word per line, then a comma, then its translation. You can make one in any spreadsheet app and save it as CSV.",
		20, UIKit.TEXT_DIM, true))
	var choose := UIKit.button("Choose a file", UIKit.GREEN, 26, 76)
	choose.pressed.connect(_open_file_dialog)
	file_box.add_child(choose)
	if not OS.has_feature("mobile"):
		file_box.add_child(UIKit.label("You can also drop the file on this window.", 18, UIKit.TEXT_DIM, true))
	body.add_child(from_file)

	var pasted := UIKit.card()
	var paste_box := UIKit.vbox(10)
	pasted.add_child(paste_box)
	paste_box.add_child(UIKit.label("Or paste it", 28))
	var name_edit := _text_field(_import_name, "Deck name")
	name_edit.max_length = 40
	name_edit.text_changed.connect(func(text: String) -> void: _import_name = text)
	paste_box.add_child(name_edit)
	var language_edit := _text_field(_import_language, "Language, for example French")
	language_edit.max_length = 24
	language_edit.text_changed.connect(func(text: String) -> void: _import_language = text)
	paste_box.add_child(language_edit)
	var text_edit := TextEdit.new()
	text_edit.text = _import_text
	text_edit.placeholder_text = "bonjour,hello\nmerci,thank you\n..."
	text_edit.custom_minimum_size.y = 240
	text_edit.add_theme_font_size_override("font_size", 22)
	text_edit.add_theme_stylebox_override("normal", UIKit.style(Color(0, 0, 0, 0.3), 14, Color(1, 1, 1, 0.15), 2, 12))
	text_edit.add_theme_stylebox_override("focus", UIKit.style(Color(0, 0, 0, 0.3), 14, UIKit.BLUE, 2, 12))
	text_edit.text_changed.connect(func() -> void: _import_text = text_edit.text)
	paste_box.add_child(text_edit)
	var paste_row := UIKit.hbox(10)
	var paste := UIKit.button("Paste", UIKit.PANEL_LIGHT, 22, 68)
	paste.pressed.connect(func() -> void:
		_import_text = DisplayServer.clipboard_get()
		text_edit.text = _import_text)
	paste_row.add_child(UIKit.expand(paste))
	var add := UIKit.button("Add deck", UIKit.GREEN, 22, 68)
	add.pressed.connect(func() -> void:
		_after_import(DeckLibrary.install(_import_text, {"name": _import_name, "language": _import_language})))
	paste_row.add_child(UIKit.expand(add))
	paste_box.add_child(paste_row)
	body.add_child(pasted)

	var format := UIKit.card(UIKit.PANEL)
	var format_box := UIKit.vbox(10)
	format.add_child(format_box)
	format_box.add_child(UIKit.label("How to write a deck", 28))
	var sample := UIKit.card(Color(0, 0, 0, 0.35), Color.TRANSPARENT, 0, 14)
	sample.add_child(UIKit.label(DeckLibrary.TEMPLATE.strip_edges(), 17, Color(0.8, 0.9, 1.0), true))
	format_box.add_child(sample)
	format_box.add_child(UIKit.label("Only word and translation are needed, and a deck needs at least %d words. An example sentence adds fill-the-gap questions. The lines starting with # are optional and name the deck. Files that use semicolons or tabs work too." % DeckLibrary.MIN_WORDS,
		19, UIKit.TEXT_DIM, true))
	var copy := UIKit.button("Copy this template", UIKit.PANEL_LIGHT, 22, 64)
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(DeckLibrary.TEMPLATE)
		copy.text = "Copied")
	format_box.add_child(copy)
	body.add_child(format)


## The system's own file picker, so it also works on a phone.
func _open_file_dialog() -> void:
	if _file_dialog == null:
		_file_dialog = FileDialog.new()
		_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_file_dialog.use_native_dialog = true
		_file_dialog.title = "Choose a deck file"
		_file_dialog.filters = PackedStringArray(["*.csv,*.tsv,*.txt;Deck files;text/csv,text/tab-separated-values,text/plain"])
		_file_dialog.file_selected.connect(_import_file)
		add_child(_file_dialog)
	_file_dialog.popup_centered(Vector2i(640, 900))


func _import_file(path: String) -> void:
	_after_import(DeckLibrary.install_file(path))


## Shows how an import went: the new deck in My decks, or what was wrong.
func _after_import(result: Dictionary) -> void:
	_deck_words.clear()
	_remove_armed = ""
	_decks_message_ok = result.error == ""
	if result.error == "":
		_decks_message = "Added \"%s\" with %d words. Tap it to play it." % [DeckLibrary.info(result.id).name, result.words]
		if result.skipped > 0:
			_decks_message += " Skipped %d incomplete or repeated %s." % [result.skipped, "line" if result.skipped == 1 else "lines"]
		_decks_view = "mine"
		_import_name = ""
		_import_language = ""
		_import_text = ""
	else:
		_decks_message = result.error
		_decks_view = "import"
	_screen = ""
	show_screen("decks")


# --- Hero -----------------------------------------------------------------

## Classic gear screen: your hero in the middle, the six slots around it
## and the bag of spare gear below. Tap any piece to see it, equip it or
## merge it.
func _build_hero() -> void:
	_header("Your Hero")
	var body := UIKit.vbox(16)
	_content.add_child(UIKit.scroller(body))

	var gear_row := UIKit.hbox(12)
	var left := UIKit.vbox(12)
	var right := UIKit.vbox(12)
	for slot in ["weapon", "helmet", "armor"]:
		left.add_child(_slot_tile(slot))
	for slot in ["boots", "charm", "pet"]:
		right.add_child(_slot_tile(slot))
	gear_row.add_child(left)
	var stage := _hero_stage(SLOT_SIZE * 3 + 24, 2.5)
	UIKit.expand(stage)
	gear_row.add_child(stage)
	gear_row.add_child(right)
	body.add_child(gear_row)

	body.add_child(_gear_bonus_card())
	body.add_child(_training_card())

	var spare := Profile.bag.filter(func(p: Dictionary) -> bool: return not Profile.is_equipped(p.uid))
	spare.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.tier != b.tier:
			return a.tier > b.tier
		var sa := Equipment.SLOTS.find(Equipment.ITEMS[a.id].slot)
		var sb := Equipment.SLOTS.find(Equipment.ITEMS[b.id].slot)
		if sa != sb:
			return sa < sb
		return a.id < b.id)
	var bag_row := UIKit.hbox(12)
	var bag_label := UIKit.label("BAG  (%d)" % spare.size(), 22, UIKit.TEXT_DIM)
	bag_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UIKit.expand(bag_label)
	bag_row.add_child(bag_label)
	var ready := Profile.merges_ready()
	var merge_all := UIKit.button("Merge all (%d)" % ready if ready > 0 else "Merge all", UIKit.GREEN, 22, 60)
	merge_all.custom_minimum_size.x = 210
	merge_all.disabled = ready == 0
	merge_all.pressed.connect(func() -> void:
		var made := Profile.merge_all()
		Sfx.play("reward")
		show_screen("hero")
		_show_merged(made))
	bag_row.add_child(merge_all)
	body.add_child(bag_row)

	if spare.is_empty():
		body.add_child(UIKit.label("Your bag is empty. Gear drops at the end of every run.", 20, UIKit.TEXT_DIM, true))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for p in spare:
		grid.add_child(_gear_tile(p, Equipment.ITEMS[p.id].slot, BAG_SIZE))
	body.add_child(grid)
	var how := UIKit.label("Gear drops at the end of every run, and bosses drop better gear. Collect 3 of the same item at the same tier to merge them into the next tier: %s." % Equipment.tier_list(), 18, UIKit.TEXT_DIM, true)
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(how)


const SLOT_SIZE := 124.0
const BAG_SIZE := 124.0
## How big each slot's gear is drawn in a tile of size 124.
const ICON_SCALE := {"weapon": 1.25, "helmet": 1.4, "armor": 1.45, "boots": 1.6, "charm": 2.6, "pet": 1.7}


## An equipment slot around the hero. Empty slots show a faint outline of
## the kind of gear that goes there.
func _slot_tile(slot: String) -> Control:
	var p := Profile.piece(Profile.equipped.get(slot, -1))
	if not p.is_empty():
		return _gear_tile(p, slot, SLOT_SIZE)
	var tile := Panel.new()
	tile.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
	tile.add_theme_stylebox_override("panel", UIKit.style(Color(0, 0, 0, 0.3), 18, Color(1, 1, 1, 0.12), 2, 0))
	var outline := _gear_icon({"weapon": "iron_sword", "helmet": "iron_helm", "armor": "knight_plate",
		"boots": "leather_boots", "charm": "ruby_amulet", "pet": "puppy"}[slot], slot, SLOT_SIZE)
	outline.modulate = Color(1, 1, 1, 0.22)
	tile.add_child(outline)
	var name_label := UIKit.label(Equipment.SLOT_NAMES[slot], 16, Color(1, 1, 1, 0.35))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.position = Vector2(0, SLOT_SIZE - 26)
	name_label.size = Vector2(SLOT_SIZE, 22)
	tile.add_child(name_label)
	return tile


## A tappable square for one piece of gear, coloured by its tier.
func _gear_tile(p: Dictionary, slot: String, size: float, tappable := true) -> Control:
	var color := Equipment.tier_color(p.tier)
	var tile := Panel.new()
	tile.custom_minimum_size = Vector2(size, size)
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	tile.clip_contents = true
	var tile_style := UIKit.style(color.darkened(0.6), 18, color, 4, 0)
	if p.tier >= Equipment.SHINY_TIER:
		# Legendary and up glow, more the higher the tier.
		tile_style.shadow_color = Color(color, 0.55)
		tile_style.shadow_size = 6 + (p.tier - Equipment.SHINY_TIER) * 3
		tile_style.set_border_width_all(5)
	tile.add_theme_stylebox_override("panel", tile_style)
	tile.add_child(_gear_icon(p.id, slot, size))
	var tier := UIKit.label(Equipment.tier_name(p.tier), 15, color.lightened(0.35))
	tier.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tier.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	tier.add_theme_constant_override("outline_size", 4)
	tier.position = Vector2(0, size - 26)
	tier.size = Vector2(size, 22)
	tile.add_child(tier)
	if Profile.can_merge(p):
		var badge := UIKit.label("3x", 16, Color.WHITE)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var badge_box := PanelContainer.new()
		badge_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_box.add_theme_stylebox_override("panel", UIKit.style(UIKit.GREEN, 10, Color.TRANSPARENT, 0, 4))
		badge_box.add_child(badge)
		badge_box.position = Vector2(size - 46, 6)
		tile.add_child(badge_box)
	if tappable:
		_on_tap(tile, _show_piece.bind(p))
	return tile


## Just the gear itself, drawn the same way as on the hero, centred.
func _gear_icon(id: String, slot: String, size: float) -> Node2D:
	var icon := Fighter.new().setup("", 1, Profile.skin_color(), true)
	icon.show_bars = false
	icon.show_body = false
	icon.gear = {slot: id}
	var s: float = ICON_SCALE[slot] * size / 124.0
	icon.scale = Vector2(s, s)
	icon.position = Vector2(size / 2, size / 2 - 6) - Fighter.gear_anchor(slot) * s
	return icon


func _gear_bonus_card() -> PanelContainer:
	var c := UIKit.card(UIKit.PANEL, Color.TRANSPARENT, 0, 16)
	var box := UIKit.vbox(4)
	c.add_child(box)
	box.add_child(UIKit.label("Gear bonus in every run", 20, UIKit.TEXT_DIM))
	var stats := Profile.gear_stats()
	var parts: Array[String] = []
	for key in stats:
		if stats[key] > 0:
			parts.append(Equipment.STAT_TEXT[key] % stats[key])
	var text := "   ".join(PackedStringArray(parts)) if not parts.is_empty() else "Nothing equipped yet."
	var pet := Profile.pet()
	if not pet.is_empty():
		text += "\n%s: %s" % [pet.name, Equipment.pet_text(pet.pet)]
	box.add_child(UIKit.label(text, 20, Color.WHITE, true))
	return c


## Training: spend gold on ATK and HP that last forever. It never maxes
## out, so it is how the hero keeps up with high levels.
func _training_card() -> PanelContainer:
	var c := UIKit.card(UIKit.PANEL, UIKit.GOLD, 2, 16)
	var box := UIKit.vbox(10)
	c.add_child(box)
	box.add_child(UIKit.label("TRAINING", 22, UIKit.GOLD))
	for stat in GameData.TRAINING:
		var info: Dictionary = GameData.TRAINING[stat]
		var row := UIKit.hbox(12)
		var text := UIKit.vbox(0)
		UIKit.expand(text)
		text.add_child(UIKit.label("%s  Lv %d" % [info.name, Profile.training_level(stat)], 26, info.color.lightened(0.3)))
		text.add_child(UIKit.label("%s. Now x%s" % [info.desc, _mult_text(Profile.training_mult(stat))], 18, UIKit.TEXT_DIM, true))
		row.add_child(text)
		var cost := Profile.training_cost(stat)
		var buy := UIKit.button(GameData.short(cost), UIKit.GREEN, 24, 64)
		buy.icon = ImageTexture.create_from_image(UIKit._circle_image(26, UIKit.GOLD))
		buy.custom_minimum_size.x = 170
		buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy.disabled = Profile.gold < cost
		buy.pressed.connect(func() -> void:
			if Profile.train(stat):
				Sfx.play("level_up")
				show_screen("hero"))
		row.add_child(buy)
		box.add_child(row)
	box.add_child(UIKit.label("Training never maxes out. Higher levels pay more gold, so you can keep training to beat them.", 18, UIKit.TEXT_DIM, true))
	return c


# --- Popups ---------------------------------------------------------------

## A dimmed overlay with a card in the middle. Tapping outside closes it.
func _popup() -> VBoxContainer:
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.name = "Popup"
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and not event.pressed:
			overlay.queue_free())
	overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	var card := UIKit.card(UIKit.PANEL, Color(1, 1, 1, 0.1), 2, 28)
	card.custom_minimum_size.x = 620
	center.add_child(card)
	var box := UIKit.vbox(14)
	card.add_child(box)
	add_child(overlay)
	return box


func _close_popups() -> void:
	for child in get_children():
		if child.name.begins_with("Popup"):
			child.queue_free()


## Details of one piece, with Equip / Remove and Merge.
func _show_piece(p: Dictionary, title := "") -> void:
	_close_popups()
	var item: Dictionary = Equipment.ITEMS[p.id]
	var color := Equipment.tier_color(p.tier)
	var box := _popup()
	if title != "":
		var t := UIKit.label(title, 40, UIKit.GREEN.lightened(0.3))
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(t)
	var top := UIKit.hbox(20)
	top.add_child(_gear_tile_static(p, 170))
	var info := UIKit.vbox(4)
	UIKit.expand(info)
	info.add_child(UIKit.label(item.name, 36))
	info.add_child(UIKit.label("%s %s" % [Equipment.tier_name(p.tier), Equipment.SLOT_NAMES[item.slot]], 22, color.lightened(0.3)))
	info.add_child(UIKit.label(Equipment.describe(p.id, p.tier), 21, Color(1, 1, 1, 0.85), true))
	top.add_child(info)
	box.add_child(top)

	if p.tier < Equipment.MAX_TIER:
		var have := Profile.copies_of(p).size()
		var next := UIKit.card(Color(0, 0, 0, 0.3), Color.TRANSPARENT, 0, 14)
		var nb := UIKit.vbox(4)
		next.add_child(nb)
		nb.add_child(UIKit.label("Merge 3 into %s  (you have %d/%d)" % [Equipment.tier_name(p.tier + 1), mini(have, 3), Equipment.MERGE_COUNT], 20, Equipment.tier_color(p.tier + 1).lightened(0.3)))
		nb.add_child(UIKit.label(Equipment.describe(p.id, p.tier + 1), 19, UIKit.TEXT_DIM, true))
		box.add_child(next)
	else:
		box.add_child(UIKit.label("Mythic is the highest tier.", 20, UIKit.TEXT_DIM))

	var buttons := UIKit.hbox(12)
	if Profile.is_equipped(p.uid):
		var remove := UIKit.button("Remove", UIKit.PANEL_LIGHT, 26, 76)
		remove.pressed.connect(func() -> void:
			Profile.unequip(item.slot)
			_close_popups()
			show_screen("hero"))
		buttons.add_child(UIKit.expand(remove))
	else:
		var equip := UIKit.button("Equip", UIKit.BLUE, 26, 76)
		equip.pressed.connect(func() -> void:
			Profile.equip(p.uid)
			_close_popups()
			show_screen("hero"))
		buttons.add_child(UIKit.expand(equip))
	if p.tier < Equipment.MAX_TIER:
		var merge := UIKit.button("Merge", UIKit.GREEN, 26, 76)
		merge.disabled = not Profile.can_merge(p)
		merge.pressed.connect(func() -> void:
			var made := Profile.merge(p)
			Sfx.play("reward")
			show_screen("hero")
			_show_piece(made, "Merged!"))
		buttons.add_child(UIKit.expand(merge))
	box.add_child(buttons)


## A gear tile that isn't tappable, for popups.
func _gear_tile_static(p: Dictionary, size: float) -> Control:
	var tile := _gear_tile(p, Equipment.ITEMS[p.id].slot, size, false)
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return tile


func _show_merged(made: Array) -> void:
	if made.is_empty():
		return
	if made.size() == 1:
		_show_piece(made[0], "Merged!")
		return
	var box := _popup()
	var t := UIKit.label("Merged!", 40, UIKit.GREEN.lightened(0.3))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	for p in made:
		flow.add_child(_gear_tile_static(p, 124))
	box.add_child(flow)
	var ok := UIKit.button("Nice!", UIKit.BLUE, 28, 76)
	ok.pressed.connect(_close_popups)
	box.add_child(ok)


## Name and body colour.
func _look_card() -> PanelContainer:
	# Name and colour.
	var look := UIKit.card()
	var look_box := UIKit.vbox(12)
	look.add_child(look_box)
	var name_row := UIKit.hbox(12)
	name_row.add_child(UIKit.label("Name", 24, UIKit.TEXT_DIM))
	var name_edit := LineEdit.new()
	name_edit.text = Profile.player_name
	name_edit.max_length = 14
	name_edit.custom_minimum_size.y = 60
	name_edit.add_theme_font_size_override("font_size", 28)
	name_edit.add_theme_stylebox_override("normal", UIKit.style(Color(0, 0, 0, 0.3), 14, Color(1, 1, 1, 0.15), 2, 12))
	name_edit.add_theme_stylebox_override("focus", UIKit.style(Color(0, 0, 0, 0.3), 14, UIKit.BLUE, 2, 12))
	name_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	var save_name := func(text: String) -> void:
		var clean := text.strip_edges()
		Profile.player_name = clean if not clean.is_empty() else "Hero"
		Profile.save()
	name_edit.text_submitted.connect(func(text: String) -> void:
		save_name.call(text)
		name_edit.release_focus())
	name_edit.focus_exited.connect(func() -> void: save_name.call(name_edit.text))
	name_row.add_child(UIKit.expand(name_edit))
	look_box.add_child(name_row)
	var swatches := HFlowContainer.new()
	swatches.add_theme_constant_override("h_separation", 12)
	swatches.add_theme_constant_override("v_separation", 12)
	for i in Equipment.SKINS.size():
		var swatch := Button.new()
		swatch.focus_mode = Control.FOCUS_NONE
		swatch.mouse_filter = Control.MOUSE_FILTER_PASS
		swatch.custom_minimum_size = Vector2(64, 64)
		var picked := i == Profile.skin
		for state in ["normal", "hover", "pressed"]:
			swatch.add_theme_stylebox_override(state, UIKit.style(Equipment.SKINS[i], 32, Color.WHITE if picked else Color(0, 0, 0, 0.3), 5 if picked else 2, 0))
		swatch.pressed.connect(func() -> void:
			Profile.skin = i
			Profile.save()
			show_screen("profile"))
		swatches.add_child(swatch)
	look_box.add_child(swatches)
	return look


# --- Rewards --------------------------------------------------------------

## Shown after every run: how it went, the gold earned and the gear found.
func _build_rewards() -> void:
	var run: Dictionary = Profile.last_run
	var deck: Dictionary = DeckLibrary.info(run.deck)
	var body := UIKit.vbox(16)
	_content.add_child(UIKit.scroller(body))

	var won: bool = run.cleared
	var title := UIKit.label("LEVEL %d CLEARED!" % run.stage if won else "DEFEATED", 52, UIKit.GOLD if won else Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", Color(0.85, 0.3, 0.2))
	title.add_theme_constant_override("outline_size", 12)
	body.add_child(title)
	var sub := UIKit.label("%s   Level %d is next" % [deck.name, Profile.level] if won
		else "%s   Level %d, reached round %d of %d" % [deck.name, run.stage, GameData.global_round(run.stage, run.wave), GameData.global_round(run.stage, GameData.ROUNDS_PER_LEVEL)],
		24, UIKit.GOLD if won else UIKit.TEXT_DIM, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(sub)

	var answered: int = run.right + run.wrong
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	for tile in [["Right answers", "%d / %d" % [run.right, answered]], ["Best streak", str(run.streak)], ["Hero level", str(run.level)]]:
		var c := UIKit.card(UIKit.PANEL, Color.TRANSPARENT, 0, 14)
		UIKit.expand(c)
		var v := UIKit.vbox(0)
		v.add_child(UIKit.label(tile[1], 32, Color.WHITE))
		v.add_child(UIKit.label(tile[0], 18, UIKit.TEXT_DIM))
		c.add_child(v)
		grid.add_child(c)
	body.add_child(grid)

	body.add_child(_section("Rewards"))
	var gold_card := UIKit.card(UIKit.PANEL, UIKit.GOLD, 2, 18)
	var gold_row := UIKit.hbox(14)
	gold_card.add_child(gold_row)
	gold_row.add_child(UIKit.coin(44))
	var gold_text := UIKit.vbox(0)
	UIKit.expand(gold_text)
	gold_text.add_child(UIKit.label("+%s gold" % GameData.short(run.gold), 34, UIKit.GOLD))
	gold_text.add_child(UIKit.label("You now have %s. Train your hero or buy chests in the Store." % GameData.short(Profile.gold), 18, UIKit.TEXT_DIM, true))
	gold_row.add_child(gold_text)
	body.add_child(gold_card)

	var found_gems: int = run.get("gems", 0)
	if found_gems > 0:
		var gem_card := UIKit.card(UIKit.PANEL, UIKit.PINK, 2, 18)
		var gem_row := UIKit.hbox(14)
		gem_card.add_child(gem_row)
		gem_row.add_child(GameIcon.make("ui", "gem", 48))
		var gem_text := UIKit.vbox(0)
		UIKit.expand(gem_text)
		gem_text.add_child(UIKit.label("+%d gem%s" % [found_gems, "" if found_gems == 1 else "s"], 34, UIKit.PINK.lightened(0.2)))
		gem_text.add_child(UIKit.label("You now have %d. Spin the talent wheel on the Talents tab for a permanent upgrade." % Profile.gems, 18, UIKit.TEXT_DIM, true))
		gem_row.add_child(gem_text)
		body.add_child(gem_card)

	var loot: Array = run.loot.filter(func(p: Dictionary) -> bool: return Profile.bag.has(p))
	var gear_card := UIKit.card(UIKit.PANEL, Color.TRANSPARENT, 0, 18)
	var gear_box := UIKit.vbox(12)
	gear_card.add_child(gear_box)
	gear_box.add_child(UIKit.label("Gear found  (%d)" % run.loot.size(), 24))
	gear_box.add_child(_loot_grid(loot))
	if Profile.merges_ready() > 0:
		gear_box.add_child(UIKit.label("You have gear ready to merge on the Hero screen.", 18, UIKit.GREEN.lightened(0.3), true))
	body.add_child(gear_card)

	if not run.missed.is_empty():
		body.add_child(_section("Words to review"))
		var words := UIKit.card(UIKit.PANEL, Color.TRANSPARENT, 0, 16)
		words.add_child(UIKit.label("\n".join(PackedStringArray(run.missed)), 22, Color(1, 1, 1, 0.85), true))
		body.add_child(words)

	var buttons := UIKit.hbox(12)
	var home := UIKit.button("Continue", UIKit.BLUE, 30, 100)
	home.pressed.connect(func() -> void:
		Profile.last_run = {}
		show_screen("home"))
	buttons.add_child(UIKit.expand(home))
	if not won:
		var train := UIKit.button("Train", UIKit.PURPLE, 30, 100)
		train.pressed.connect(func() -> void:
			Profile.last_run = {}
			show_screen("hero"))
		buttons.add_child(UIKit.expand(train))
	var again := UIKit.button("Next level" if won else "Try again", UIKit.GREEN, 30, 100)
	again.pressed.connect(func() -> void:
		Profile.last_run = {}
		start_run())
	buttons.add_child(UIKit.expand(again))
	_content.add_child(buttons)


## Gear tiles with the item name under each one.
func _loot_grid(pieces: Array) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	for p in pieces:
		grid.add_child(_loot_cell(p))
	return grid


## One gear tile with the item name under it.
func _loot_cell(p: Dictionary) -> VBoxContainer:
	var cell := UIKit.vbox(4)
	cell.add_child(_gear_tile(p, Equipment.ITEMS[p.id].slot, 132, false))
	var name_label := UIKit.label(Equipment.ITEMS[p.id].name, 16, Color(1, 1, 1, 0.8), true)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.custom_minimum_size.x = 132
	cell.add_child(name_label)
	return cell


# --- Talents --------------------------------------------------------------

func _build_talents() -> void:
	var header := _header("Talents")
	_gem_pill = UIKit.gem_pill(Profile.gems)
	header.add_child(_gem_pill)
	header.move_child(_gem_pill, header.get_child_count() - 2)
	var body := UIKit.vbox(14)
	_content.add_child(UIKit.scroller(body))
	body.add_child(_wheel_card())

	for tier in Talents.TIER_ORDER:
		var ids := Talents.ids_of(tier)
		var found := ids.filter(func(id: String) -> bool: return Profile.talent_level(id) > 0).size()
		var color := Talents.tier_color(tier)
		var heading := UIKit.label("%s   %d/%d" % [Talents.TIERS[tier].name.to_upper(), found, ids.size()], 20, color.lightened(0.3))
		heading.custom_minimum_size.y = 34
		heading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		body.add_child(heading)
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		for id in ids:
			var tile := _talent_tile(id, TALENT_SIZE)
			tile.mouse_filter = Control.MOUSE_FILTER_PASS
			_on_tap(tile, _show_talent.bind(id))
			grid.add_child(tile)
		body.add_child(grid)
	var how := UIKit.label("Talents last forever and work in every run. Every boss drops a gem, the final boss drops %d, and other rounds sometimes drop one. Landing on a talent you already own makes it stronger." % Talents.FINAL_BOSS_GEMS, 18, UIKit.TEXT_DIM, true)
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(how)


const TALENT_SIZE := 159.0


## The card with the Spin button, what a spin costs and the odds.
func _wheel_card() -> PanelContainer:
	var c := UIKit.card(UIKit.PANEL, Color(UIKit.PINK, 0.6), 2, 20)
	var box := UIKit.vbox(10)
	c.add_child(box)
	var top := UIKit.hbox(16)
	top.add_child(_wheel_icon(120))
	var text := UIKit.vbox(4)
	UIKit.expand(text)
	text.add_child(UIKit.label("Talent Wheel", 32))
	text.add_child(UIKit.label("Spin it to win a permanent talent.", 20, Color(1, 1, 1, 0.8), true))
	var odds := HFlowContainer.new()
	odds.add_theme_constant_override("h_separation", 14)
	odds.add_theme_constant_override("v_separation", 2)
	for tier in Talents.TIER_ORDER:
		odds.add_child(UIKit.label("%s %d%%" % [Talents.TIERS[tier].name, roundi(100.0 * Talents.TIERS[tier].slices / Talents.SLICES)], 18,
			Talents.tier_color(tier).lightened(0.25)))
	text.add_child(odds)
	top.add_child(text)
	box.add_child(top)

	var spin := UIKit.button("SPIN", UIKit.PINK.darkened(0.15), 34, 92)
	spin.disabled = not Profile.can_draw()
	spin.pressed.connect(_spin_talent_wheel)
	box.add_child(spin)

	var cost := UIKit.hbox(8)
	cost.alignment = BoxContainer.ALIGNMENT_CENTER
	cost.add_child(UIKit.label("One spin costs", 20, UIKit.TEXT_DIM))
	cost.add_child(GameIcon.make("ui", "gem", 28))
	cost.add_child(UIKit.label(str(Profile.draw_gems()), 22, UIKit.PINK.lightened(0.2)))
	cost.add_child(UIKit.label("and", 20, UIKit.TEXT_DIM))
	cost.add_child(UIKit.coin(24))
	cost.add_child(UIKit.label(GameData.short(Profile.draw_gold()), 22, UIKit.GOLD))
	box.add_child(cost)
	var rise_at := Talents.next_rise(Profile.level)
	if rise_at > 0 and Talents.any_open(Profile.talents):
		var rise := UIKit.label("The price goes up to %d gems at level %d." % [Talents.draw_gems(rise_at), rise_at], 18, UIKit.TEXT_DIM, true)
		rise.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(rise)

	var note := ""
	var note_color := UIKit.TEXT_DIM
	if not Talents.any_open(Profile.talents):
		note = "Every talent is at its highest level. Well done!"
	elif Profile.gems < Profile.draw_gems():
		var short := Profile.draw_gems() - Profile.gems
		note = "You need %d more gem%s. Beat bosses (every 5th round) to get them." % [short, "" if short == 1 else "s"]
		note_color = UIKit.ORANGE.lightened(0.3)
	elif Profile.gold < Profile.draw_gold():
		note = "You need %s more gold." % GameData.short(Profile.draw_gold() - Profile.gold)
		note_color = UIKit.ORANGE.lightened(0.3)
	elif Profile.legendary_in() > 0:
		var n := Profile.legendary_in()
		note = "The next spin is sure to be Legendary!" if n == 1 else "A Legendary is certain within %d spins." % n
		if n == 1:
			note_color = Talents.tier_color("legendary").lightened(0.2)
	if note != "":
		var note_label := UIKit.label(note, 18, note_color, true)
		note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(note_label)
	return c


## A small still picture of the wheel, in the tier colours.
func _wheel_icon(size: float) -> Control:
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(size, size)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func() -> void:
		var c := Vector2(size, size) / 2
		var r := size * 0.44
		var ink := Color(0.1, 0.07, 0.2)
		icon.draw_circle(c, r + 5, ink)
		var n := 10
		for i in n:
			var tier := "legendary" if i == 0 else ("rare" if i % 3 == 0 else "common")
			var col := Talents.tier_color(tier).darkened(0.1 if i % 2 == 0 else 0.28)
			var pts := PackedVector2Array([c])
			for step in 5:
				pts.append(c + Vector2.UP.rotated(TAU * (i + step / 4.0) / n) * r)
			icon.draw_colored_polygon(pts, col)
			icon.draw_line(c, pts[1], ink, 2.0, true)
		icon.draw_circle(c, r * 0.24, ink)
		icon.draw_circle(c, r * 0.17, UIKit.GOLD)
		var tip := PackedVector2Array([c + Vector2(-9, -r - 8), c + Vector2(9, -r - 8), c + Vector2(0, -r + 12)])
		icon.draw_colored_polygon(tip, UIKit.RED)
		tip.append(tip[0])
		icon.draw_polyline(tip, ink, 2.5, true))
	return icon


## A square tile for one talent, in its tier colour, with its icon, name
## and level. A talent you have not found yet shows a question mark.
func _talent_tile(id: String, size: float) -> Control:
	var tier := Talents.tier_of(id)
	var color := Talents.tier_color(tier)
	var level := Profile.talent_level(id)
	var k := size / TALENT_SIZE
	var tile := Panel.new()
	tile.custom_minimum_size = Vector2(size, size)
	tile.clip_contents = false
	if level == 0:
		tile.add_theme_stylebox_override("panel", UIKit.style(Color(0.16, 0.15, 0.3), int(22 * k), Color(color, 0.3), int(3 * k), 0))
		var unknown := GameIcon.make("ui", "mystery", size * 0.5)
		unknown.position = Vector2(size * 0.25, size * 0.2)
		unknown.modulate = Color(1, 1, 1, 0.22)
		tile.add_child(unknown)
		return tile
	var tile_style := UIKit.style(color.darkened(0.6), int(22 * k), color, int(4 * k), 0)
	if tier != "common":
		# Rare and Legendary tiles glow.
		tile_style.shadow_color = Color(color, 0.5)
		tile_style.shadow_size = int((6 if tier == "rare" else 12) * k)
	tile.add_theme_stylebox_override("panel", tile_style)
	var icon := GameIcon.make("talent", id, size * 0.5)
	icon.position = Vector2(size * 0.25, size * 0.08)
	tile.add_child(icon)
	var name_label := UIKit.label(Talents.LIST[id].name, int(17 * k), Color.WHITE)
	var level_label := UIKit.label("MAX" if level >= Talents.max_level(id) else "Lv %d" % level, int(16 * k), color.lightened(0.4))
	var y := size * 0.6
	for l: Label in [name_label, level_label]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("outline_size", int(4 * k))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.position = Vector2(0, y)
		l.size = Vector2(size, size * 0.17)
		y += size * 0.18
		tile.add_child(l)
	return tile


## Details of one talent: what it gives now and at the next level.
func _show_talent(id: String) -> void:
	_close_popups()
	var info: Dictionary = Talents.LIST[id]
	var tier := Talents.tier_of(id)
	var color := Talents.tier_color(tier)
	var level := Profile.talent_level(id)
	var top_level := Talents.max_level(id)
	var box := _popup()
	var top := UIKit.hbox(20)
	var tile := _talent_tile(id, 170)
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(tile)
	var text := UIKit.vbox(4)
	UIKit.expand(text)
	if level == 0:
		text.add_child(UIKit.label("Not found yet", 34))
		text.add_child(UIKit.label("%s talent" % Talents.TIERS[tier].name, 22, color.lightened(0.3)))
		text.add_child(UIKit.label("Spin the talent wheel to find it. %d of the wheel's %d slices are %s." % [
			Talents.TIERS[tier].slices, Talents.SLICES, Talents.TIERS[tier].name], 21, Color(1, 1, 1, 0.85), true))
	else:
		text.add_child(UIKit.label(info.name, 34))
		text.add_child(UIKit.label("%s talent   Level %d of %d" % [Talents.TIERS[tier].name, level, top_level], 22, color.lightened(0.3)))
		text.add_child(UIKit.label(Talents.text(id, level), 21, Color(1, 1, 1, 0.85), true))
	top.add_child(text)
	box.add_child(top)
	if level > 0:
		var next := UIKit.card(Color(0, 0, 0, 0.3), Color.TRANSPARENT, 0, 14)
		var nb := UIKit.vbox(4)
		next.add_child(nb)
		if level < top_level:
			nb.add_child(UIKit.label("Land on it again for level %d" % (level + 1), 20, color.lightened(0.3)))
			nb.add_child(UIKit.label(Talents.text(id, level + 1), 19, UIKit.TEXT_DIM, true))
		else:
			nb.add_child(UIKit.label("This talent is at its highest level. It no longer shows up on the wheel.", 19, UIKit.TEXT_DIM, true))
		box.add_child(next)
	var ok := UIKit.button("Close", UIKit.PANEL_LIGHT, 26, 76)
	ok.pressed.connect(_close_popups)
	box.add_child(ok)


## Pays for a spin and plays the wheel. The gold and gem counters change
## right away and stay visible above the wheel. The rest of the screen is
## refreshed when the wheel closes, so the result is not given away early.
func _spin_talent_wheel(auto := false) -> void:
	var draw := Profile.draw_talent()
	if draw.is_empty():
		return
	_close_popups()
	UIKit.set_pill(_gold_pill, Profile.gold)
	UIKit.set_pill(_gem_pill, Profile.gems)
	for pill in [_gold_pill, _gem_pill]:
		pill.z_index = 1
	var anim := TalentWheel.new()
	anim.name = "PopupWheel"
	anim.auto = auto
	anim.setup(draw, _talent_tile)
	anim.finished.connect(func() -> void:
		anim.queue_free()
		show_screen(_screen))
	anim.again.connect(func() -> void:
		anim.queue_free()
		_spin_talent_wheel())
	add_child(anim)


# --- Store ----------------------------------------------------------------

func _build_store() -> void:
	_header("Store")
	var body := UIKit.vbox(16)
	_content.add_child(UIKit.scroller(body))
	body.add_child(UIKit.label("Chests hold random gear. Better chests hold more pieces and better tiers.", 20, UIKit.TEXT_DIM, true))
	for id in Equipment.CHESTS:
		body.add_child(_chest_card(id))
	body.add_child(UIKit.label("You earn gold for every round you clear, triple for a boss, and higher levels pay more. Gold also buys training on the Hero screen.", 18, UIKit.TEXT_DIM, true))


func _chest_card(id: String) -> PanelContainer:
	var chest: Dictionary = Equipment.CHESTS[id]
	var c := UIKit.card(UIKit.PANEL, Color(chest.color, 0.6), 2, 20)
	var row := UIKit.hbox(18)
	c.add_child(row)
	row.add_child(_chest_icon(chest.color, 130))

	var text := UIKit.vbox(6)
	UIKit.expand(text)
	text.add_child(UIKit.label(chest.name, 30))
	text.add_child(UIKit.label("%d piece%s of gear" % [chest.count, "" if chest.count == 1 else "s"], 20, Color(1, 1, 1, 0.8)))
	var chances := HFlowContainer.new()
	chances.add_theme_constant_override("h_separation", 12)
	chances.add_theme_constant_override("v_separation", 2)
	for tier in chest.weights:
		chances.add_child(UIKit.label("%s %d%%" % [Equipment.tier_name(int(tier)), chest.weights[tier]], 18,
			Equipment.tier_color(int(tier)).lightened(0.25)))
	text.add_child(chances)
	var buy := UIKit.button("  %d" % chest.price, UIKit.GOLD.darkened(0.25), 26, 64)
	buy.icon = _avatar_circle(24, UIKit.GOLD)
	buy.disabled = Profile.gold < chest.price
	buy.pressed.connect(func() -> void:
		var loot := Profile.open_chest(id)
		if loot.is_empty():
			return
		show_screen("store")
		_open_chest_animated(chest, loot))
	text.add_child(buy)
	row.add_child(text)
	return c


## A simple chest: box, lid, bands and a lock.
func _chest_icon(color: Color, size: float) -> Control:
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(size, size)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.draw.connect(func() -> void:
		var w := size * 0.86
		var x := (size - w) / 2
		var dark := color.darkened(0.45)
		icon.draw_rect(Rect2(x, size * 0.46, w, size * 0.4), color.darkened(0.15))
		icon.draw_rect(Rect2(x, size * 0.2, w, size * 0.26), color)
		icon.draw_rect(Rect2(x, size * 0.2, w, size * 0.66), dark, false, 4.0)
		icon.draw_line(Vector2(x, size * 0.46), Vector2(x + w, size * 0.46), dark, 4.0)
		for bx in [x + w * 0.2, x + w * 0.8]:
			icon.draw_line(Vector2(bx, size * 0.2), Vector2(bx, size * 0.86), dark, 5.0)
		icon.draw_rect(Rect2(size / 2 - 10, size * 0.4, 20, 24), Color(1, 0.88, 0.4))
		icon.draw_rect(Rect2(size / 2 - 10, size * 0.4, 20, 24), dark, false, 3.0))
	return icon


## Plays the chest drop and tap-to-open animation, then shows the loot.
func _open_chest_animated(chest: Dictionary, loot: Array) -> void:
	var anim := ChestOpening.new()
	anim.name = "PopupChest"
	anim.setup(chest, loot, _loot_cell)
	anim.finished.connect(anim.queue_free)
	add_child(anim)


func _avatar_circle(size: int, color: Color) -> Texture2D:
	return ImageTexture.create_from_image(UIKit._circle_image(size, color))


# --- Profile --------------------------------------------------------------

func _build_profile() -> void:
	var header := _header("Profile")
	var settings := UIKit.button("Settings", UIKit.TEAL.darkened(0.2), 22, 60)
	settings.custom_minimum_size.x = 150
	settings.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settings.pressed.connect(show_screen.bind("settings"))
	header.add_child(settings)
	header.move_child(settings, header.get_child_count() - 2)
	var body := UIKit.vbox(16)
	_content.add_child(UIKit.scroller(body))

	body.add_child(_hero_stage(220, 1.9))
	body.add_child(_look_card())

	var t: Dictionary = Profile.totals
	var answered: int = t.right + t.wrong
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	var tiles := [
		["Level", str(Profile.level)],
		["Accuracy", "%d%%" % roundi(100.0 * t.right / answered) if answered > 0 else "-"],
		["Right answers", str(t.right)],
		["Bosses beaten", str(t.bosses)],
		["Gold earned", GameData.short(t.gold)],
		["Day streak", str(Profile.current_streak())],
		["Best day streak", str(Profile.best_streak)],
		["Words learned", str(_progress.learned_count())],
	]
	for tile in tiles:
		var c := UIKit.card(UIKit.PANEL, Color.TRANSPARENT, 0, 16)
		UIKit.expand(c)
		var v := UIKit.vbox(0)
		v.add_child(UIKit.label(tile[1], 40, UIKit.GOLD))
		v.add_child(UIKit.label(tile[0], 20, UIKit.TEXT_DIM))
		c.add_child(v)
		grid.add_child(c)
	body.add_child(grid)

	var words := _progress.learned_count()
	var ready := Profile.achievements_ready(words)
	var title_row := UIKit.hbox(12)
	var title := _section("Achievements" + ("   %d to claim" % ready if ready > 0 else ""))
	UIKit.expand(title)
	title_row.add_child(title)
	if ready > 1:
		var all := UIKit.button("Claim all", UIKit.GREEN, 22, 60)
		all.custom_minimum_size.x = 160
		all.pressed.connect(func() -> void:
			var got := Profile.claim_all_achievements(words)
			if got.count > 0:
				Sfx.play("reward")
				Profile.vibrate(60)
				_say_achievement("%d achievements" % got.count, 0, got.gold)
			show_screen("profile"))
		title_row.add_child(all)
	body.add_child(title_row)
	# Ones with a reward waiting come first.
	var ids: Array = Achievements.LIST.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		return Profile.achievement_ready(a, words) > 0 and Profile.achievement_ready(b, words) == 0)
	for id in ids:
		body.add_child(_achievement_row(id, words))

	body.add_child(_section("Decks"))
	for id in DeckLibrary.all():
		var deck: Dictionary = DeckLibrary.info(id)
		var row := UIKit.card(UIKit.PANEL, Color.TRANSPARENT, 0, 16)
		var h := UIKit.hbox(12)
		row.add_child(h)
		var name_label := UIKit.label(deck.name, 24)
		UIKit.expand(name_label)
		h.add_child(name_label)
		h.add_child(UIKit.label("%d/%d words" % [_learned_count(id), _words_of(id).size()], 20, UIKit.TEXT_DIM))
		body.add_child(row)

	body.add_child(_section("Recent runs"))
	if Profile.history.is_empty():
		body.add_child(UIKit.label("No runs yet. Press Play!", 22, UIKit.TEXT_DIM))
	for run in Profile.history:
		body.add_child(_run_row(run))


## One achievement: its badge, the next goal with a progress bar, and a
## Claim button once the goal is reached.
func _achievement_row(id: String, words: int) -> PanelContainer:
	var a: Dictionary = Achievements.LIST[id]
	var claimed := Profile.achievement_claimed(id)
	var value := Profile.achievement_stat(a.stat, words)
	var ready := Profile.achievement_ready(id, words) > 0
	var color: Color = a.color
	var c := UIKit.card(UIKit.PANEL.lerp(color, 0.18) if ready else UIKit.PANEL, color if ready else Color.TRANSPARENT, 3 if ready else 0, 14)
	var h := UIKit.hbox(14)
	c.add_child(h)

	# The badge shows how many tiers you have claimed.
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(76, 76)
	badge.add_theme_stylebox_override("panel", UIKit.style(color if claimed > 0 else color.darkened(0.6), 38,
		color.lightened(0.35) if claimed > 0 else color.darkened(0.3), 3, 0))
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tier_label := UIKit.label(_roman(claimed) if claimed > 0 else "-", 28, Color.WHITE)
	tier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tier_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tier_label.add_theme_color_override("font_outline_color", color.darkened(0.5))
	tier_label.add_theme_constant_override("outline_size", 6)
	badge.add_child(tier_label)
	h.add_child(badge)

	var mid := UIKit.vbox(4)
	UIKit.expand(mid)
	mid.add_child(UIKit.label(a.name, 26, color.lightened(0.4)))
	mid.add_child(UIKit.label(Achievements.text(id, claimed), 20, Color(1, 1, 1, 0.85), true))
	var goal := Achievements.goal(id, claimed)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 14
	bar.max_value = goal
	bar.value = mini(value, goal)
	bar.add_theme_stylebox_override("background", UIKit.style(Color(0, 0, 0, 0.35), 7, Color.TRANSPARENT, 0, 0))
	bar.add_theme_stylebox_override("fill", UIKit.style(color, 7, Color.TRANSPARENT, 0, 0))
	mid.add_child(bar)
	mid.add_child(UIKit.label("%s / %s" % [GameData.short(value), GameData.short(goal)], 18, UIKit.TEXT_DIM))
	h.add_child(mid)

	var gold := Achievements.reward(claimed, Profile.level)
	if ready:
		var claim := UIKit.button("Claim\n+%s" % GameData.short(gold), UIKit.GREEN, 22, 84)
		claim.custom_minimum_size.x = 140
		claim.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		claim.pressed.connect(func() -> void:
			var paid := Profile.claim_achievement(id, words)
			if paid > 0:
				Sfx.play("reward")
				Profile.vibrate(60)
				_say_achievement(a.name, claimed + 1, paid)
			show_screen("profile"))
		h.add_child(claim)
	else:
		var prize := UIKit.vbox(2)
		prize.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var row := UIKit.hbox(6)
		row.alignment = BoxContainer.ALIGNMENT_END
		row.add_child(UIKit.coin(20))
		row.add_child(UIKit.label(GameData.short(gold), 22, UIKit.GOLD))
		prize.add_child(row)
		prize.custom_minimum_size.x = 110
		h.add_child(prize)
	return c


## A popup after claiming an achievement.
func _say_achievement(title: String, tier: int, paid: int) -> void:
	var box := _popup()
	box.add_child(_centered_label("Achievement unlocked!" if tier > 0 else "Rewards claimed!", 34, UIKit.GOLD))
	box.add_child(_centered_label(title + (" " + _roman(tier) if tier > 0 else ""), 28, Color.WHITE))
	var row := UIKit.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(UIKit.coin(34))
	row.add_child(UIKit.label("+%s gold" % GameData.short(paid), 32, UIKit.GOLD))
	box.add_child(row)
	var ok := UIKit.button("Nice!", UIKit.GREEN, 28, 80)
	ok.pressed.connect(_close_popups)
	box.add_child(ok)


## 1 -> I, 4 -> IV, 12 -> XII. Tiers past 39 just show the number.
static func _roman(n: int) -> String:
	if n <= 0 or n >= 40:
		return str(n)
	var out := ""
	for pair in [[10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]]:
		while n >= pair[0]:
			out += pair[1]
			n -= pair[0]
	return out


func _section(title: String) -> Label:
	var l := UIKit.label(title.to_upper(), 20, (TAB_COLORS.get(_screen, UIKit.BLUE) as Color).lightened(0.35))
	l.custom_minimum_size.y = 36
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return l


func _run_row(run: Dictionary) -> PanelContainer:
	var deck: Dictionary = DeckLibrary.all().get(run.deck, {"name": str(run.deck).capitalize(), "color": Color.GRAY})
	var c := UIKit.card(UIKit.PANEL, Color.TRANSPARENT, 0, 14)
	var h := UIKit.hbox(12)
	c.add_child(h)
	var stripe := ColorRect.new()
	stripe.color = deck.color
	stripe.custom_minimum_size = Vector2(6, 0)
	h.add_child(stripe)
	var left := UIKit.vbox(0)
	UIKit.expand(left)
	var answered: int = run.right + run.wrong
	if run.has("stage"):
		left.add_child(UIKit.label("Level %d   %s" % [run.stage, "Cleared" if run.cleared else "Round %d/%d" % [GameData.global_round(run.stage, run.wave), GameData.global_round(run.stage, GameData.ROUNDS_PER_LEVEL)]], 26,
			UIKit.GOLD if run.cleared else Color.WHITE))
	else:
		left.add_child(UIKit.label("Round %d   Lv %d" % [run.wave, run.level], 26))
	left.add_child(UIKit.label("%s   %s" % [deck.name, _ago(run.time)], 18, UIKit.TEXT_DIM))
	h.add_child(left)
	var right := UIKit.vbox(0)
	var acc := UIKit.label("%d%% right" % roundi(100.0 * run.right / answered) if answered > 0 else "-", 22)
	acc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(acc)
	var loot := UIKit.label("+%s gold  +%d gear" % [GameData.short(run.get("gold", 0)), run.get("loot", 0)], 20, UIKit.GOLD)
	loot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(loot)
	h.add_child(right)
	return c


static func _ago(time: float) -> String:
	var s := Time.get_unix_time_from_system() - time
	if s < 60:
		return "just now"
	if s < 3600:
		return "%d min ago" % (s / 60)
	if s < 86400:
		return "%d h ago" % (s / 3600)
	return "%d days ago" % (s / 86400)


# --- Settings -------------------------------------------------------------

func _build_settings() -> void:
	_header("Settings", "profile")
	var body := UIKit.vbox(18)
	_content.add_child(UIKit.scroller(body))
	body.add_child(UIKit.settings_rows())

	body.add_child(_section("Progress"))
	var reset := UIKit.button("Reset all progress", UIKit.RED.darkened(0.2), 24, 76)
	reset.pressed.connect(func() -> void:
		if not _reset_armed:
			_reset_armed = true
			reset.text = "Tap again to delete everything"
			return
		Profile.reset_all()
		_progress = WordProgress.new()
		show_screen("home"))
	body.add_child(reset)
	body.add_child(UIKit.label("Deletes your gold, gems, level, training, talents, gear, run history, streak, achievements and word progress. Sound and vibration settings are kept.", 18, UIKit.TEXT_DIM, true))

	body.add_child(_section("About"))
	body.add_child(UIKit.label("%s  v%s\nLearn words by fighting with them." % [
		ProjectSettings.get_setting("application/config/name"),
		ProjectSettings.get_setting("application/config/version", "0.4")], 20, UIKit.TEXT_DIM, true))
