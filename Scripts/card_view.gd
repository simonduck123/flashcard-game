class_name CardView
extends PanelContainer
## One card in the player's hand. Shows the word, how much attack it adds
## and its attack type, and can be dragged with a finger or the mouse.

signal dropped(card: CardView)

const CARD_SIZE := Vector2(156, 220)

## The attack types a card can have.
## percent: share of the player's attack damage dealt by each hit.
## hits: how many times one card strikes. all: true hits every enemy.
const ATTACKS := {
	"standard": {"name": "ATTACK", "info": "100% to one", "percent": 1.0, "hits": 1, "all": false, "color": Color(0.75, 0.2, 0.15)},
	"split": {"name": "SPLIT", "info": "40% to all", "percent": 0.4, "hits": 1, "all": true, "color": Color(0.15, 0.4, 0.75)},
	"combo": {"name": "COMBO", "info": "4 hits of 20%", "percent": 0.2, "hits": 4, "all": false, "color": Color(0.5, 0.25, 0.7)},
}

var data: Dictionary = {}
## Set while the card is animating or being asked about, so it can't be grabbed.
var locked := false
var _dragging := false
var _grab := Vector2.ZERO


func setup(card: Dictionary) -> CardView:
	data = card
	var attack: Dictionary = ATTACKS[card.get("type", "standard")]
	custom_minimum_size = CARD_SIZE
	size = CARD_SIZE

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.97, 0.94, 0.86)
	style.border_color = attack.color
	style.set_border_width_all(4)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(10)
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 3)
	add_theme_stylebox_override("panel", style)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	var value := _label("+%d ATK" % attack_value(), 16, Color(0.12, 0.1, 0.08, 0.75))
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(value)

	var word_text: String = card.get("word", "")
	var word := _label(word_text, 26 if word_text.length() <= 9 else 21, Color(0.12, 0.1, 0.08))
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	word.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	word.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Without a width, a wrapping label asks for a very tall card.
	word.custom_minimum_size.x = CARD_SIZE.x - 26
	box.add_child(word)

	var type_name := _label(attack.name, 20, attack.color)
	type_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(type_name)
	var info := _label(attack.info, 13, Color(0.12, 0.1, 0.08, 0.6))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(info)
	size = CARD_SIZE
	return self


## How much this card adds to the player's attack damage when answered correctly.
func attack_value() -> int:
	return data.power * data.multiplier


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and not locked:
			_dragging = true
			_grab = event.position
			move_to_front()
		elif not event.pressed and _dragging:
			_dragging = false
			dropped.emit(self)
	elif event is InputEventMouseMotion and _dragging:
		position = get_parent().get_global_transform().affine_inverse() * event.global_position - _grab


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label
