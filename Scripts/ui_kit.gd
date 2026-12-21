class_name UIKit
extends RefCounted
## Small helpers for building the menu screens in code, so every screen
## shares the same rounded, chunky mobile look.

const BG := Color(0.1, 0.09, 0.26)
const BG_TOP := Color(0.24, 0.16, 0.5)
const PANEL := Color(0.2, 0.18, 0.42)
const PANEL_LIGHT := Color(0.32, 0.29, 0.6)
const TEXT_DIM := Color(1, 1, 1, 0.65)
const GOLD := Color(1, 0.8, 0.25)
const GREEN := Color(0.2, 0.78, 0.45)
const BLUE := Color(0.25, 0.55, 1.0)
const RED := Color(0.95, 0.25, 0.25)
const ORANGE := Color(1.0, 0.55, 0.15)
const PURPLE := Color(0.68, 0.38, 1.0)
const TEAL := Color(0.15, 0.75, 0.8)
const PINK := Color(1.0, 0.4, 0.65)


## The purple-to-navy backdrop behind every menu screen, with a few soft
## coloured blobs so it doesn't look flat.
static func background() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gradient := Gradient.new()
	gradient.set_color(0, BG_TOP)
	gradient.set_color(1, BG)
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill_from = Vector2(0.5, 0)
	tex.fill_to = Vector2(0.5, 1)
	tex.width = 8
	tex.height = 128
	var rect := TextureRect.new()
	rect.texture = tex
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rect)
	root.draw.connect(func() -> void:
		var s := root.size
		root.draw_circle(Vector2(s.x * 0.92, s.y * 0.1), 190, Color(PINK, 0.1))
		root.draw_circle(Vector2(s.x * 0.05, s.y * 0.34), 150, Color(TEAL, 0.09))
		root.draw_circle(Vector2(s.x * 0.85, s.y * 0.62), 230, Color(BLUE, 0.09))
		root.draw_circle(Vector2(s.x * 0.12, s.y * 0.88), 200, Color(PURPLE, 0.12)))
	rect.show_behind_parent = true
	return root


static func style(bg: Color, radius := 18, border := Color.TRANSPARENT, border_width := 0, padding := 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(border_width)
	s.set_content_margin_all(padding)
	return s


static func label(text: String, font_size := 24, color := Color.WHITE, wrap := false) -> Label:
	var l := SwipeCard.label(text, font_size, color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 80
	return l


## A chunky button with a darker bottom edge, like most mobile games.
static func button(text: String, color := BLUE, font_size := 28, height := 84.0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = height
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.45))
	b.pressed.connect(Sfx.play.bind("tap"))
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var c := color
		if state == "pressed":
			c = color.darkened(0.2)
		elif state == "hover":
			c = color.lightened(0.08)
		elif state == "disabled":
			c = color.darkened(0.55)
		var s := style(c, 20, Color.TRANSPARENT, 0, 12)
		s.border_width_bottom = 0 if state == "pressed" else 6
		s.border_color = c.darkened(0.35)
		b.add_theme_stylebox_override(state, s)
	return b


static func card(bg := PANEL, border := Color.TRANSPARENT, border_width := 0, padding := 20) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style(bg, 22, border, border_width, padding))
	return p


static func vbox(separation := 14) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", separation)
	return v


static func hbox(separation := 14) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", separation)
	return h


static func spacer(height := 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = height
	if height == 0.0:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func expand(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


## A list that scrolls by dragging, for long screens on a phone.
static func scroller(content: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.scroll_deadzone = 12
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(content)
	# Screens fill the list after this call, so wait a moment before
	# letting drags through the cards they add.
	_let_drags_through.call_deferred(content)
	return s


## Cards (PanelContainers) swallow touches by default, so a swipe that
## starts on one never reaches the list and the screen won't scroll. Let
## them pass the touch on. Buttons and text fields keep their own handling.
static func _let_drags_through(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node is PanelContainer and (node as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	for child in node.get_children():
		_let_drags_through(child)


## A gold counter pill.
static func gold_pill(amount: int) -> PanelContainer:
	var p := card(Color(0, 0, 0, 0.35), GOLD, 2, 10)
	var row := hbox(8)
	row.add_child(coin(26))
	row.add_child(label(GameData.short(amount), 26, GOLD))
	p.add_child(row)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


## A gem counter pill. Gems pay for spins of the talent wheel.
static func gem_pill(amount: int) -> PanelContainer:
	var p := card(Color(0, 0, 0, 0.35), PINK, 2, 10)
	var row := hbox(8)
	row.add_child(GameIcon.make("ui", "gem", 28))
	row.add_child(label(GameData.short(amount), 26, PINK.lightened(0.2)))
	p.add_child(row)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


## Changes the number on a gold or gem pill.
static func set_pill(pill: PanelContainer, amount: int) -> void:
	(pill.get_child(0).get_child(1) as Label).text = GameData.short(amount)


static func coin(size: float) -> Panel:
	var c := Panel.new()
	c.custom_minimum_size = Vector2(size, size)
	c.add_theme_stylebox_override("panel", style(GOLD, int(size / 2), GOLD.darkened(0.3), 3, 0))
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Sound, game speed and vibration. Used by the settings screen and the
## pause menu, and saved straight away.
static func settings_rows() -> VBoxContainer:
	var box := vbox(18)

	var sound := card()
	var sound_box := vbox(8)
	sound.add_child(sound_box)
	var sound_label := label("", 26)
	sound_box.add_child(sound_label)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.value = Profile.settings.volume * 100
	slider.custom_minimum_size.y = 48
	slider.focus_mode = Control.FOCUS_NONE
	var grabber := ImageTexture.create_from_image(_circle_image(36, Color.WHITE))
	slider.add_theme_icon_override("grabber", grabber)
	slider.add_theme_icon_override("grabber_highlight", grabber)
	var track_style := style(Color(1, 1, 1, 0.15), 6, Color.TRANSPARENT, 0, 6)
	slider.add_theme_stylebox_override("slider", track_style)
	slider.add_theme_stylebox_override("grabber_area", style(BLUE, 6, Color.TRANSPARENT, 0, 6))
	slider.add_theme_stylebox_override("grabber_area_highlight", style(BLUE, 6, Color.TRANSPARENT, 0, 6))
	var show_volume := func(v: float) -> void: sound_label.text = "Sound effects   %d%%" % v
	show_volume.call(slider.value)
	slider.value_changed.connect(func(v: float) -> void:
		show_volume.call(v)
		Profile.set_setting("volume", v / 100.0))
	# Let you hear the new level when you let go.
	slider.drag_ended.connect(func(_changed: bool) -> void: Sfx.play("pick"))
	sound_box.add_child(slider)
	box.add_child(sound)

	var speeds := [1.0, 1.5, 2.0]
	var speed_names := ["Normal", "Fast", "Very fast"]
	var speed := _setting_row("Game speed", "How fast fights and cards animate.")
	var speed_button := button("", PANEL_LIGHT, 24, 64)
	speed_button.custom_minimum_size.x = 190
	var show_speed := func() -> void:
		var i := speeds.find(Profile.settings.speed)
		speed_button.text = speed_names[maxi(i, 0)]
	show_speed.call()
	speed_button.pressed.connect(func() -> void:
		var i := (speeds.find(Profile.settings.speed) + 1) % speeds.size()
		Profile.set_setting("speed", speeds[i])
		show_speed.call())
	speed.get_child(0).add_child(speed_button)
	box.add_child(speed)

	var vibe := _setting_row("Vibration", "Buzz when an enemy hits you.")
	var vibe_button := button("", PANEL_LIGHT, 24, 64)
	vibe_button.custom_minimum_size.x = 190
	var show_vibe := func() -> void:
		vibe_button.text = "On" if Profile.settings.vibration else "Off"
		vibe_button.modulate = Color.WHITE if Profile.settings.vibration else Color(1, 1, 1, 0.6)
	show_vibe.call()
	vibe_button.pressed.connect(func() -> void:
		Profile.set_setting("vibration", not Profile.settings.vibration)
		Profile.vibrate()
		show_vibe.call())
	vibe.get_child(0).add_child(vibe_button)
	box.add_child(vibe)
	return box


static func _setting_row(title: String, hint: String) -> PanelContainer:
	var row := card()
	var h := hbox(12)
	row.add_child(h)
	var text := vbox(2)
	expand(text)
	text.add_child(label(title, 26))
	text.add_child(label(hint, 18, TEXT_DIM, true))
	h.add_child(text)
	return row


static func _circle_image(size: int, color: Color) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var r := size / 2.0
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			img.set_pixel(x, y, Color(color, clampf(r - d, 0.0, 1.0)))
	return img
