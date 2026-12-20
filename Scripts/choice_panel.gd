class_name ChoicePanel
extends Control
## A full screen "pick one" overlay. Used for the run blessing, level up
## abilities, the new word card after each round and the end of a run.
## Each option is a big tappable tile, stacked for a portrait screen.

signal chosen(index: int)

## Set by the main script when the game plays itself for screenshots.
static var autoplay := false

var _title: Label
var _subtitle: Label
var _list: VBoxContainer
var _header: Control
var _open := false


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(UIKit.BG.darkened(0.35), 0.9)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(640, 0)
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)

	_title = SwipeCard.label("", 48, Color.WHITE)
	_title.add_theme_color_override("font_outline_color", UIKit.BG.darkened(0.5))
	_title.add_theme_constant_override("outline_size", 10)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	_subtitle = SwipeCard.label("", 22, Color(1, 1, 1, 0.65))
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.custom_minimum_size.x = 640
	box.add_child(_subtitle)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 16)
	box.add_child(_list)


## `options`: [{title, body, tag, color, (big), (note), (icon: [kind, id])}].
## The icon is a GameIcon shown in a round badge. Emits `chosen` once.
## `header`: an optional control shown above the options, such as a card.
func ask(title: String, subtitle: String, options: Array, header: Control = null) -> int:
	_title.text = title
	_title.visible = not title.is_empty()
	_subtitle.text = subtitle
	_subtitle.visible = not subtitle.is_empty()
	if _header:
		_header.queue_free()
		_header = null
	if header:
		_header = header
		_list.get_parent().add_child(header)
		_list.get_parent().move_child(header, _subtitle.get_index())
	for old in _list.get_children():
		old.queue_free()
	for i in options.size():
		_list.add_child(_make_option(options[i], i))
	visible = true
	_open = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	if autoplay:
		var pick := randi() % options.size()
		for i in options.size():
			if options[i].get("tag", "") == "FUSION":
				pick = i
		get_tree().create_timer(1.2).timeout.connect(func() -> void: _pick(pick))
	return await chosen


func _make_option(option: Dictionary, index: int) -> Control:
	var color: Color = option.get("color", Color(0.5, 0.58, 0.68))
	var tile := PanelContainer.new()
	tile.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = UIKit.PANEL.lerp(color, 0.08)
	style.border_color = color
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0, 5)
	style.set_border_width_all(3)
	style.border_width_left = 14
	style.set_corner_radius_all(18)
	style.set_content_margin_all(20)
	style.content_margin_left = 32
	tile.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 18)
	tile.add_child(row)
	var text_width := 560
	if option.has("icon"):
		var badge_size := 104.0 if option.get("big", false) else 92.0
		row.add_child(GameIcon.badge(option.icon[0], option.icon[1], color, badge_size))
		text_width -= int(badge_size) + 18
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(box)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	var title := SwipeCard.label(option.get("title", ""), 40 if option.get("big", false) else 30, Color.WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	if option.has("tag"):
		top.add_child(SwipeCard.label(option.tag, 20, color.lightened(0.3)))
	var body := SwipeCard.label(option.get("body", ""), 22, Color(1, 1, 1, 0.75))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = text_width
	box.add_child(body)
	if option.has("note"):
		var note := SwipeCard.label(option.note, 18, Color(1, 1, 1, 0.5))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size.x = text_width
		box.add_child(note)

	tile.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_pick(index))
	return tile


func _pick(index: int) -> void:
	if not _open:
		return
	_open = false
	Sfx.play("pick")
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.15)
	t.tween_callback(func() -> void:
		visible = false
		chosen.emit(index))
