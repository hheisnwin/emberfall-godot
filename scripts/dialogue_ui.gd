class_name DialogueUI
extends CanvasLayer
## Bottom-of-screen dialogue box. Main feeds it lines from an NPC
## (VillageNPC.get_dialogue_lines) and it emits dialogue_finished when
## the player advances past the last line, so Main can open a shop or
## hand control back to the player. Reused for every NPC added later.

signal dialogue_finished(target: Node)

var _speaker_label: Label
var _text_label: Label
var _continue_button: Button
var _lines: Array = []
var _index := 0
var _target: Node = null
var _ignore_until_release := false

func _ready() -> void:
	layer = 10
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -400
	panel.offset_right = 400
	panel.offset_top = -218
	panel.offset_bottom = -22
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.add_theme_stylebox_override("panel", UiStyle.panel_style())
	root.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	_speaker_label = UiStyle.make_label("", 20, UiStyle.GOLD)
	vbox.add_child(_speaker_label)

	_text_label = UiStyle.make_label("", 17)
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.custom_minimum_size = Vector2(760, 62)
	vbox.add_child(_text_label)

	var row := HBoxContainer.new()
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_continue_button = UiStyle.make_button("Continue  [E]", 15)
	_continue_button.pressed.connect(advance)
	row.add_child(_continue_button)
	vbox.add_child(row)

func start_dialogue(speaker: String, lines: Array, target: Node = null) -> void:
	_speaker_label.text = speaker
	_lines = lines.duplicate()
	_target = target
	_index = 0
	_ignore_until_release = true
	visible = true
	_show_line()
	_continue_button.grab_focus()

func advance() -> void:
	if not visible:
		return
	if _index < _lines.size() - 1:
		_index += 1
		_show_line()
	else:
		visible = false
		var t := _target
		_target = null
		dialogue_finished.emit(t)

func _show_line() -> void:
	if _lines.is_empty():
		_text_label.text = ""
		return
	_text_label.text = str(_lines[_index])
	_continue_button.text = "Finish  [E]" if _index >= _lines.size() - 1 else "Continue  [E]"

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _ignore_until_release:
		if event is InputEventKey:
			var k := event as InputEventKey
			if k.physical_keycode == KEY_E and not k.pressed:
				_ignore_until_release = false
		return
	if event.is_action_pressed("ui_accept"):
		advance()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var k2 := event as InputEventKey
		if k2.pressed and not k2.echo and k2.physical_keycode == KEY_E:
			advance()
			get_viewport().set_input_as_handled()
