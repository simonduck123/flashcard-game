extends Control
## The start menu. A bottom tab bar switches between Home (play), Decks
## (your decks, the public library and importing your own), Hero (name,
## look and gear), Profile (stats and run history) and Settings. Everything is built in code, like the rest of the game.

const RUN_SCENE := "res://Scenes/Main.tscn"
const TABS := ["home", "decks", "hero", "profile", "settings"]
const TAB_NAMES := {"home": "Play", "decks": "Decks", "hero": "Hero", "profile": "Profile", "settings": "Settings"}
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


func _ready() -> void:
	get_tree().quit_on_go_back = false
	var args := OS.get_cmdline_user_args()
	if args.has("--autoplay"):
		# Testing aid: skip the menu and play a run by itself.
		start_run.call_deferred()
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UIKit.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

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
	_nav = UIKit.hbox(10)
	column.add_child(_nav)

	for arg in args:
		if arg.begins_with("--screen="):
			_screen = arg.trim_prefix("--screen=")
		elif arg.begins_with("--slot="):
			_hero_slot = arg.trim_prefix("--slot=")
		elif arg.begins_with("--view="):
			_decks_view = arg.trim_prefix("--view=")
		elif arg.begins_with("--import="):
			# Testing aid: import a deck file straight away.
			_import_file(arg.trim_prefix("--import="))
		elif arg.begins_with("--coins="):
			# Testing aid: start with coins to try the shop.
			Profile.coins = arg.trim_prefix("--coins=").to_int()
	# On a computer you can also drop a deck file on the window.
	get_window().files_dropped.connect(func(files: PackedStringArray) -> void:
		if not files.is_empty():
			_import_file(files[0]))
	show_screen(_screen)


## The notch / status bar height on phones, in viewport pixels.
func _safe_top() -> float:
	var safe := DisplayServer.get_display_safe_area()
	var screen := DisplayServer.screen_get_size()
	if screen.y <= 0 or safe.size.y <= 0:
		return 0.0
	return safe.position.y * get_viewport_rect().size.y / screen.y


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _screen == "home":
			get_tree().quit()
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
	if screen != "decks":
		_decks_message = ""
		_remove_armed = ""
	for child in _content.get_children():
		child.queue_free()
	match screen:
		"hero":
			_build_hero()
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


func _restore_scroll(value: int) -> void:
	await get_tree().process_frame
	var found := _content.find_children("*", "ScrollContainer", true, false)
	if not found.is_empty():
		(found[0] as ScrollContainer).scroll_vertical = value


func _build_nav() -> void:
	for child in _nav.get_children():
		child.queue_free()
	for tab in TABS:
		var active: bool = tab == _screen
		var b := UIKit.button(TAB_NAMES[tab], UIKit.BLUE if active else UIKit.PANEL, 22, 80)
		UIKit.expand(b)
		b.pressed.connect(show_screen.bind(tab))
		_nav.add_child(b)


## A title row with an optional back button and the coin counter.
func _header(title: String, back := false) -> HBoxContainer:
	var row := UIKit.hbox(14)
	if back:
		var b := UIKit.button("<", UIKit.PANEL_LIGHT, 32, 72)
		b.custom_minimum_size.x = 72
		b.pressed.connect(show_screen.bind("home"))
		row.add_child(b)
	var l := UIKit.label(title, 40)
	UIKit.expand(l)
	row.add_child(l)
	row.add_child(UIKit.coin_pill(Profile.coins))
	_content.add_child(row)
	return row


## A box that shows the player's character with their gear on.
func _hero_stage(height: float, char_scale: float) -> Control:
	var stage := PanelContainer.new()
	stage.custom_minimum_size.y = height
	var s := UIKit.style(Color(0.2, 0.24, 0.33), 26, Color(1, 1, 1, 0.08), 2, 0)
	stage.add_theme_stylebox_override("panel", s)
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = true
	stage.add_child(holder)
	var ground := ColorRect.new()
	ground.color = Color(0.19, 0.27, 0.2)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(ground)
	var fighter := Fighter.new().setup(Profile.player_name, 100, Profile.skin_color(), true)
	fighter.show_bars = false
	fighter.gear = Profile.equipped
	fighter.scale = Vector2(char_scale, char_scale)
	holder.add_child(fighter)
	var place := func() -> void:
		var floor_y := holder.size.y - 40.0
		fighter.position = Vector2(holder.size.x / 2 + 20 * char_scale, floor_y)
		ground.position = Vector2(0, floor_y)
		ground.size = Vector2(holder.size.x, 44)
	holder.resized.connect(place)
	place.call_deferred()
	return stage


# --- Home -----------------------------------------------------------------

func _build_home() -> void:
	var top := UIKit.hbox(14)
	var profile_button := UIKit.button("  %s" % Profile.player_name, UIKit.PANEL, 26, 72)
	profile_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	profile_button.icon = _avatar_texture()
	profile_button.pressed.connect(show_screen.bind("profile"))
	top.add_child(profile_button)
	top.add_child(UIKit.expand(Control.new()))
	top.add_child(UIKit.coin_pill(Profile.coins))
	_content.add_child(top)

	var title := UIKit.label("FLASHCARD\nHEROES", 64, Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", Color(0.85, 0.3, 0.2))
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_constant_override("line_spacing", -8)
	_content.add_child(title)

	var stage := _hero_stage(300, 2.5)
	stage.mouse_filter = Control.MOUSE_FILTER_STOP
	stage.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			show_screen("hero"))
	_content.add_child(stage)
	var hint := UIKit.label("Tap your hero to change gear", 20, UIKit.TEXT_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(hint)

	_content.add_child(UIKit.spacer())
	_content.add_child(_deck_card(Profile.deck_id, true))

	var play := UIKit.button("PLAY", UIKit.GREEN, 56, 140)
	play.pressed.connect(start_run)
	_content.add_child(play)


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
	var best := Profile.best_wave(id)
	var info := UIKit.label("%d / %d words learned     %s" % [learned, words.size(),
		"Best: wave %d" % best if best > 0 else "Not played yet"], 20, Color(1, 1, 1, 0.8))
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
	c.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			Profile.choose_deck(id)
			_say("\"%s\" is now your deck. Press Play to start." % deck.name))
	return c


func _words_of(id: String) -> Array[Dictionary]:
	if not _deck_words.has(id):
		_deck_words[id] = DeckLibrary.cards(id)
	return _deck_words[id]


## A word counts as learned after 3 right answers, with more right than wrong.
func _learned_count(id: String) -> int:
	var count := 0
	for card in _words_of(id):
		var right := _progress.stat(card.word, "right")
		if right >= 3 and right > _progress.stat(card.word, "wrong"):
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

func _build_hero() -> void:
	_header("Your Hero")
	var body := UIKit.vbox(16)
	_content.add_child(UIKit.scroller(body))
	body.add_child(_hero_stage(280, 2.3))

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
			show_screen("hero"))
		swatches.add_child(swatch)
	look_box.add_child(swatches)
	body.add_child(look)

	body.add_child(_gear_bonus_card())

	# Slot tabs, then every item for the chosen slot.
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 8)
	for slot in Equipment.SLOTS:
		var item_id: String = Profile.equipped.get(slot, "")
		var active: bool = slot == _hero_slot
		var b := UIKit.button("%s\n%s" % [Equipment.SLOT_NAMES[slot], Equipment.ITEMS[item_id].name if item_id != "" else "empty"],
			UIKit.BLUE if active else UIKit.PANEL, 17, 84)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UIKit.expand(b)
		b.pressed.connect(func() -> void:
			_hero_slot = slot
			show_screen("hero"))
		slots.add_child(b)
	body.add_child(slots)

	var ids := Equipment.ITEMS.keys().filter(func(id: String) -> bool: return Equipment.ITEMS[id].slot == _hero_slot)
	ids.sort_custom(func(a: String, b: String) -> bool: return Equipment.ITEMS[a].price < Equipment.ITEMS[b].price)
	for id in ids:
		body.add_child(_item_card(id))
	var how := UIKit.label("Earn coins in every run: more for each wave, right answer and boss.", 18, UIKit.TEXT_DIM, true)
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(how)


func _gear_bonus_card() -> PanelContainer:
	var c := UIKit.card(UIKit.PANEL)
	var box := UIKit.vbox(6)
	c.add_child(box)
	box.add_child(UIKit.label("Gear bonus in every run", 22, UIKit.TEXT_DIM))
	var stats := Profile.gear_stats()
	var parts: Array[String] = []
	for key in stats:
		if stats[key] > 0:
			parts.append(Equipment.STAT_TEXT[key] % stats[key])
	var pet := Profile.pet()
	if not pet.is_empty():
		parts.append("%s: %s" % [pet.name, Equipment.pet_text(pet.pet)])
	box.add_child(UIKit.label("\n".join(PackedStringArray(parts)) if not parts.is_empty() else "Nothing equipped yet.", 22, Color.WHITE, true))
	return c


func _item_card(id: String) -> PanelContainer:
	var item: Dictionary = Equipment.ITEMS[id]
	var rarity: Dictionary = Equipment.RARITIES[item.rarity]
	var owned := Profile.owned.has(id)
	var worn: bool = Profile.equipped.get(item.slot, "") == id
	var c := UIKit.card(UIKit.PANEL, rarity.color if worn else Color(rarity.color, 0.35), 3 if worn else 2, 18)
	var row := UIKit.hbox(16)
	c.add_child(row)

	# A tiny copy of your hero wearing just this item.
	var swatch := Panel.new()
	swatch.custom_minimum_size = Vector2(92, 92)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	swatch.clip_contents = true
	swatch.add_theme_stylebox_override("panel", UIKit.style(Color(0.2, 0.24, 0.33), 16, rarity.color, 3, 0))
	var mini := Fighter.new().setup("", 1, Profile.skin_color(), true)
	mini.show_bars = false
	mini.gear = {item.slot: id}
	mini.scale = Vector2(0.72, 0.72)
	mini.position = Vector2(60 if item.slot == "pet" else 40, 84)
	swatch.add_child(mini)
	row.add_child(swatch)

	var text := UIKit.vbox(2)
	UIKit.expand(text)
	var top := UIKit.hbox(10)
	top.add_child(UIKit.label(item.name, 26))
	top.add_child(UIKit.label(rarity.name.to_upper(), 16, rarity.color))
	text.add_child(top)
	text.add_child(UIKit.label(Equipment.describe(id), 19, Color(1, 1, 1, 0.75), true))
	row.add_child(text)

	var action: Button
	if worn:
		action = UIKit.button("Remove", UIKit.PANEL_LIGHT, 20, 64)
		action.pressed.connect(func() -> void:
			Profile.unequip(item.slot)
			show_screen("hero"))
	elif owned:
		action = UIKit.button("Equip", UIKit.BLUE, 22, 64)
		action.pressed.connect(func() -> void:
			Profile.equip(id)
			show_screen("hero"))
	else:
		action = UIKit.button("%d" % item.price, UIKit.GOLD.darkened(0.25), 24, 64)
		action.icon = ImageTexture.create_from_image(UIKit._circle_image(22, UIKit.GOLD))
		action.disabled = not Profile.can_buy(id)
		action.pressed.connect(func() -> void:
			if Profile.buy(id):
				show_screen("hero"))
	action.custom_minimum_size.x = 132
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(action)
	return c


# --- Profile --------------------------------------------------------------

func _build_profile() -> void:
	_header("Profile")
	var body := UIKit.vbox(16)
	_content.add_child(UIKit.scroller(body))

	var who := UIKit.card()
	var who_row := UIKit.hbox(18)
	who.add_child(who_row)
	var avatar := TextureRect.new()
	avatar.texture = ImageTexture.create_from_image(UIKit._circle_image(80, Profile.skin_color()))
	who_row.add_child(avatar)
	var who_text := UIKit.vbox(2)
	who_text.add_child(UIKit.label(Profile.player_name, 36))
	who_text.add_child(UIKit.label("%d runs played" % Profile.totals.runs, 22, UIKit.TEXT_DIM))
	who_row.add_child(who_text)
	body.add_child(who)

	var t: Dictionary = Profile.totals
	var answered: int = t.right + t.wrong
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	var tiles := [
		["Best wave", str(Profile.best_wave())],
		["Accuracy", "%d%%" % roundi(100.0 * t.right / answered) if answered > 0 else "-"],
		["Right answers", str(t.right)],
		["Bosses beaten", str(t.bosses)],
		["Coins earned", str(t.coins)],
		["Words learned", str(DeckLibrary.all().keys().reduce(func(sum: int, id: String) -> int: return sum + _learned_count(id), 0))],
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

	body.add_child(_section("Decks"))
	for id in DeckLibrary.all():
		var deck: Dictionary = DeckLibrary.info(id)
		var row := UIKit.card(UIKit.PANEL, Color.TRANSPARENT, 0, 16)
		var h := UIKit.hbox(12)
		row.add_child(h)
		var name_label := UIKit.label(deck.name, 24)
		UIKit.expand(name_label)
		h.add_child(name_label)
		h.add_child(UIKit.label("%d/%d words   best %d" % [_learned_count(id), _words_of(id).size(), Profile.best_wave(id)], 20, UIKit.TEXT_DIM))
		body.add_child(row)

	body.add_child(_section("Permanent perks"))
	var perk_lines: Array[String] = []
	for id in GameData.PERKS:
		var lv := _progress.perk_level(id)
		if lv > 0:
			perk_lines.append("%s %d:  %s" % [GameData.PERKS[id].name, lv, GameData.perk_text(id, lv)])
	var perks := UIKit.card(UIKit.PANEL, Color.TRANSPARENT, 0, 16)
	perks.add_child(UIKit.label("\n".join(PackedStringArray(perk_lines)) if not perk_lines.is_empty()
		else "Beat a boss (every 5th wave) to earn a perk that lasts forever.", 20, Color(1, 1, 1, 0.8), true))
	body.add_child(perks)

	body.add_child(_section("Recent runs"))
	if Profile.history.is_empty():
		body.add_child(UIKit.label("No runs yet. Press Play!", 22, UIKit.TEXT_DIM))
	for run in Profile.history:
		body.add_child(_run_row(run))


func _section(title: String) -> Label:
	var l := UIKit.label(title.to_upper(), 20, UIKit.TEXT_DIM)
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
	left.add_child(UIKit.label("Wave %d   Lv %d" % [run.wave, run.level], 26))
	left.add_child(UIKit.label("%s   %s" % [deck.name, _ago(run.time)], 18, UIKit.TEXT_DIM))
	h.add_child(left)
	var right := UIKit.vbox(0)
	var acc := UIKit.label("%d%% right" % roundi(100.0 * run.right / answered) if answered > 0 else "-", 22)
	acc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(acc)
	var coins := UIKit.label("+%d coins" % run.coins, 20, UIKit.GOLD)
	coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(coins)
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
	_header("Settings")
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
	body.add_child(UIKit.label("Deletes your coins, gear, run history, word progress and permanent perks.", 18, UIKit.TEXT_DIM, true))

	body.add_child(_section("About"))
	body.add_child(UIKit.label("%s  v%s\nLearn words by fighting with them." % [
		ProjectSettings.get_setting("application/config/name"),
		ProjectSettings.get_setting("application/config/version", "0.4")], 20, UIKit.TEXT_DIM, true))
