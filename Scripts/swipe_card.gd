class_name SwipeCard
extends Control
## The big card in the middle of the screen. Shows the question for one of
## the player's word cards. Swipe it left or right toward the answer you
## think is right (or tap one of the answer buttons below it).

signal swiped(side: int)

const CARD_SIZE := Vector2(470, 330)
## How far the card must be dragged sideways to count as an answer.
const SWIPE_DISTANCE := 110.0

var data: Dictionary = {}
var locked := true
var _dragging := false
var _drag_start := Vector2.ZERO
var _home := Vector2.ZERO
var _glow: Panel


## `question`: {prompt, text}. Builds the card's look from its type.
func setup(card: Dictionary, question: Dictionary) -> SwipeCard:
	data = card
	var type: Dictionary = GameData.CARD_TYPES[card.type]
	size = CARD_SIZE
	custom_minimum_size = CARD_SIZE
	pivot_offset = Vector2(CARD_SIZE.x / 2, CARD_SIZE.y * 1.4)
	mouse_filter = Control.MOUSE_FILTER_STOP

	add_child(make_panel(type.color, Color(0.98, 0.95, 0.88)))

	# A big faded picture of the card's power behind the word.
	var mark := GameIcon.make("card", card.type, 210)
	mark.modulate.a = 0.13
	mark.position = (CARD_SIZE - mark.size) / 2 + Vector2(0, 18)
	add_child(mark)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	add_child(margin)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(box)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	top.add_theme_constant_override("separation", 8)
	top.add_child(GameIcon.make("card", card.type, 52))
	var badge := label(type.name, 22, type.color)
	badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(badge)
	top.add_child(label(power_text(card), 20, Color(0.55, 0.42, 0.1)))

	var prompt := label(question.prompt, 20, Color(0.15, 0.12, 0.1, 0.55))
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(prompt)

	var text: String = question.text
	var word := label(text, 50 if text.length() <= 12 else (38 if text.length() <= 22 else 28), Color(0.12, 0.1, 0.08))
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	word.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	word.size_flags_vertical = Control.SIZE_EXPAND_FILL
	word.custom_minimum_size.x = CARD_SIZE.x - 50
	box.add_child(word)

	# Tints the card toward the side it is being dragged to.
	_glow = Panel.new()
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	var glow_style := StyleBoxFlat.new()
	glow_style.bg_color = Color(1, 1, 1, 0.0)
	glow_style.set_corner_radius_all(22)
	glow_style.set_border_width_all(8)
	glow_style.border_color = Color.WHITE
	_glow.add_theme_stylebox_override("panel", glow_style)
	_glow.modulate.a = 0.0
	add_child(_glow)
	return self


static func power_text(card: Dictionary) -> String:
	var text := "Lv %d" % card.get("power", 1)
	if card.get("multiplier", 1) > 1:
		text += "  x%d" % card.multiplier
	return text


static func make_panel(border: Color, fill: Color) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(7)
	style.set_corner_radius_all(22)
	style.shadow_color = Color(0, 0, 0, 0.4)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0, 5)
	panel.add_theme_stylebox_override("panel", style)
	return panel


func set_home(pos: Vector2) -> void:
	_home = pos
	if not _dragging:
		position = pos
		rotation = 0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and not locked:
			_dragging = true
			_drag_start = event.global_position
		elif not event.pressed and _dragging:
			_dragging = false
			var offset := position.x - _home.x
			if absf(offset) >= SWIPE_DISTANCE:
				swiped.emit(signi(int(offset)))
			else:
				_snap_back()
	elif event is InputEventMouseMotion and _dragging:
		var offset: float = event.global_position.x - _drag_start.x
		position = _home + Vector2(offset, absf(offset) * 0.08)
		rotation = offset / 1400.0
		_glow.modulate.a = clampf(absf(offset) / SWIPE_DISTANCE, 0.0, 1.0) * 0.8
		_glow.self_modulate = Color(0.3, 0.6, 1.0) if offset < 0 else Color(1.0, 0.6, 0.2)


func _snap_back() -> void:
	var t := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.set_parallel(true)
	t.tween_property(self, "position", _home, 0.25)
	t.tween_property(self, "rotation", 0.0, 0.25)
	t.tween_property(_glow, "modulate:a", 0.0, 0.2)


## Throws the card off toward `side`, then frees it.
func fly_out(side: int, correct: bool) -> void:
	locked = true
	_dragging = false
	_glow.self_modulate = Color(0.3, 1.0, 0.4) if correct else Color(1.0, 0.25, 0.25)
	_glow.modulate.a = 1.0
	var t := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.set_parallel(true)
	if correct:
		# Right answers fly up toward the fight.
		t.tween_property(self, "position", _home + Vector2(side * 120, -520), 0.32)
		t.tween_property(self, "scale", Vector2(0.4, 0.4), 0.32)
	else:
		t.tween_property(self, "position", _home + Vector2(side * 700, 140), 0.35)
		t.tween_property(self, "rotation", side * 0.6, 0.35)
	t.tween_property(self, "modulate:a", 0.0, 0.35)
	t.chain().tween_callback(queue_free)


static func label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l
