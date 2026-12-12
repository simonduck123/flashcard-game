class_name Reward
extends Control
## A panel shown between rounds with the new cards that were added to the
## deck. Also used for the game over message.

signal closed

var _title: Label
var _cards_box: HBoxContainer
var _button: Button


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(600, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.17, 0.2)
	style.border_color = Color(1, 1, 1, 0.25)
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	panel.add_child(box)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 34)
	box.add_child(_title)

	_cards_box = HBoxContainer.new()
	_cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_box.add_theme_constant_override("separation", 16)
	box.add_child(_cards_box)

	var button := Button.new()
	_button = button
	button.text = "Continue"
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 88)
	button.add_theme_font_size_override("font_size", 30)
	button.pressed.connect(close)
	box.add_child(button)


func show_cards(title: String, cards: Array[Dictionary], button_text := "Continue") -> void:
	_title.text = title
	_button.text = button_text
	for old in _cards_box.get_children():
		old.queue_free()
	for card in cards:
		var view := CardView.new().setup(card)
		view.locked = true
		_cards_box.add_child(view)
	visible = true


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()
