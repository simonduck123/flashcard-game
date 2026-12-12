class_name Quiz
extends Control
## Multiple choice question shown when a card is played.
## Emits `finished` with whether the player picked the right translation.

signal finished(correct: bool)

var _word_label: Label
var _result_label: Label
var _options_box: VBoxContainer
var _answer := ""
var _answered := false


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
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	margin.add_child(box)

	var prompt := Label.new()
	prompt.text = "What does this mean?"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 24)
	prompt.modulate.a = 0.7
	box.add_child(prompt)

	_word_label = Label.new()
	_word_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_word_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_word_label.add_theme_font_size_override("font_size", 52)
	box.add_child(_word_label)

	_options_box = VBoxContainer.new()
	_options_box.add_theme_constant_override("separation", 12)
	box.add_child(_options_box)

	_result_label = Label.new()
	_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_label.add_theme_font_size_override("font_size", 26)
	box.add_child(_result_label)


## Shows the question. `options` must include `answer`.
func ask(word: String, answer: String, options: Array[String]) -> void:
	_answer = answer
	_answered = false
	_word_label.text = word
	_result_label.text = " "
	for old in _options_box.get_children():
		old.queue_free()
	for option in options:
		var button := Button.new()
		button.text = option
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0, 88)
		button.add_theme_font_size_override("font_size", 30)
		button.pressed.connect(pick.bind(button))
		_options_box.add_child(button)
	visible = true


func pick(button: Button) -> void:
	if _answered:
		return
	_answered = true
	var correct := button.text == _answer
	for other: Button in _options_box.get_children():
		if other.is_queued_for_deletion():
			continue
		if other.text == _answer:
			other.modulate = Color(0.45, 1.0, 0.5)
		elif other == button:
			other.modulate = Color(1.0, 0.45, 0.45)
		else:
			other.modulate.a = 0.5
	_result_label.text = "Correct!" if correct else "Not quite. No damage."
	await get_tree().create_timer(0.7 if correct else 1.5).timeout
	visible = false
	finished.emit(correct)
