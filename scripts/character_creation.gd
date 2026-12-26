class_name CharacterCreationUI
extends CanvasLayer
## Full character-creation screen: name, class (Warrior/Ranger/Mage),
## per-class weapon choice, hair style, skin/hair/outfit/accent colours
## and a height slider. Every change emits preview_changed so Main can
## apply it instantly to the 3D character standing in the village.
## The character data itself lives in CharacterConfig.

signal preview_changed(config: Dictionary)
signal started(config: Dictionary)
signal turntable_toggled(enabled: bool)

var _name_edit: LineEdit
var _class_desc: Label
var _weapon_option: OptionButton
var _weapon_desc: Label
var _hair_option: OptionButton
var _skin_picker: ColorPickerButton
var _hair_picker: ColorPickerButton
var _outfit_picker: ColorPickerButton
var _accent_picker: ColorPickerButton
var _height_slider: HSlider
var _height_value: Label
var _class_id := "warrior"

func _ready() -> void:
	layer = 20
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	# Title
	var title := UiStyle.make_label("⚔  CREATE YOUR CHARACTER  ⚔", 30, UiStyle.GOLD)
	title.anchor_right = 1.0
	title.offset_top = 16
	title.offset_bottom = 58
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)

	# Left control panel
	var panel := PanelContainer.new()
	panel.anchor_left = 0.0
	panel.anchor_top = 0.0
	panel.anchor_right = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 18
	panel.offset_top = 74
	panel.offset_right = 452
	panel.offset_bottom = -18
	panel.add_theme_stylebox_override("panel", UiStyle.panel_style())
	root.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(vbox)

	_add_section(vbox, "Hero name")
	_name_edit = LineEdit.new()
	_name_edit.text = "Aria"
	_name_edit.placeholder_text = "Enter your hero's name..."
	_name_edit.custom_minimum_size = Vector2(0, 36)
	_name_edit.add_theme_color_override("font_color", UiStyle.CREAM)
	_name_edit.add_theme_color_override("placeholder_font_color", Color(0.7, 0.63, 0.5))
	_name_edit.add_theme_font_size_override("font_size", 17)
	_name_edit.text_changed.connect(func(_t: String) -> void: _emit_preview())
	vbox.add_child(_name_edit)

	_add_section(vbox, "Class")
	var class_row := HBoxContainer.new()
	class_row.add_theme_constant_override("separation", 8)
	vbox.add_child(class_row)
	var group := ButtonGroup.new()
	for cid in CharacterConfig.get_class_ids():
		var b := UiStyle.make_button(CharacterConfig.get_class_name(cid), 16)
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.button_pressed = cid == "warrior"
		b.pressed.connect(_on_class_selected.bind(cid))
		class_row.add_child(b)
	_class_desc = UiStyle.make_label("", 14, Color(0.82, 0.74, 0.58))
	_class_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_class_desc.custom_minimum_size = Vector2(0, 44)
	vbox.add_child(_class_desc)

	_add_section(vbox, "Starting weapon")
	_weapon_option = _make_option(vbox)
	_weapon_option.item_selected.connect(func(_i: int) -> void: _on_weapon_selected())
	_weapon_desc = UiStyle.make_label("", 14, Color(0.82, 0.74, 0.58))
	_weapon_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_weapon_desc.custom_minimum_size = Vector2(0, 40)
	vbox.add_child(_weapon_desc)

	_add_section(vbox, "Hair style")
	_hair_option = _make_option(vbox)
	var hair_styles := CharacterConfig.get_hair_styles()
	for hid in hair_styles.keys():
		_hair_option.add_item(hair_styles[hid])
		_hair_option.set_item_metadata(_hair_option.item_count - 1, hid)
	_hair_option.item_selected.connect(func(_i: int) -> void: _emit_preview())

	_add_section(vbox, "Appearance")
	var defaults := CharacterConfig.default_config("warrior")
	_skin_picker = _add_color_row(vbox, "Skin tone", defaults["skin_color"])
	_hair_picker = _add_color_row(vbox, "Hair colour", defaults["hair_color"])
	_outfit_picker = _add_color_row(vbox, "Outfit", defaults["outfit_color"])
	_accent_picker = _add_color_row(vbox, "Accent", defaults["accent_color"])

	_add_section(vbox, "Height")
	var height_row := HBoxContainer.new()
	height_row.add_theme_constant_override("separation", 10)
	vbox.add_child(height_row)
	_height_slider = HSlider.new()
	_height_slider.min_value = 0.90
	_height_slider.max_value = 1.12
	_height_slider.step = 0.01
	_height_slider.value = 1.0
	_height_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_height_slider.value_changed.connect(func(v: float) -> void:
		_height_value.text = "%d%%" % int(round(v * 100.0))
		_emit_preview())
	height_row.add_child(_height_slider)
	_height_value = UiStyle.make_label("100%", 15)
	height_row.add_child(_height_value)

	var turntable_box := CheckBox.new()
	turntable_box.text = "Slow turntable preview (right-drag to orbit)"
	turntable_box.button_pressed = true
	turntable_box.add_theme_color_override("font_color", UiStyle.CREAM)
	turntable_box.add_theme_font_size_override("font_size", 14)
	turntable_box.toggled.connect(func(on: bool) -> void: turntable_toggled.emit(on))
	vbox.add_child(turntable_box)

	var start_btn := UiStyle.make_button("▶   Start Adventure", 20)
	start_btn.custom_minimum_size = Vector2(0, 48)
	start_btn.pressed.connect(_on_start_pressed)
	col.add_child(start_btn)

	# Controls hint, bottom-right (away from the character preview)
	var hint_panel := PanelContainer.new()
	hint_panel.anchor_left = 1.0
	hint_panel.anchor_right = 1.0
	hint_panel.anchor_top = 1.0
	hint_panel.anchor_bottom = 1.0
	hint_panel.offset_left = -348
	hint_panel.offset_right = -18
	hint_panel.offset_top = -104
	hint_panel.offset_bottom = -18
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_panel.add_theme_stylebox_override("panel", UiStyle.panel_style())
	root.add_child(hint_panel)
	var hint := UiStyle.make_label("WASD move · Mouse orbit · Shift sprint\nSpace jump · E talk · Wheel zoom\nRight-drag orbits in menus", 13, Color(0.82, 0.74, 0.58))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_panel.add_child(hint)

	_refresh_class_ui("warrior")

func _add_section(parent: Container, text: String) -> void:
	parent.add_child(UiStyle.make_label(text, 18, UiStyle.GOLD))

func _make_option(parent: Container) -> OptionButton:
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(0, 36)
	o.add_theme_stylebox_override("normal", UiStyle._btn_style(Color(0.22, 0.15, 0.06, 0.95)))
	o.add_theme_stylebox_override("hover", UiStyle._btn_style(Color(0.36, 0.24, 0.09, 0.98)))
	o.add_theme_stylebox_override("pressed", UiStyle._btn_style(Color(0.55, 0.38, 0.12, 1.0)))
	o.add_theme_stylebox_override("focus", UiStyle._btn_style(Color(0, 0, 0, 0)))
	o.add_theme_color_override("font_color", UiStyle.CREAM)
	o.add_theme_font_size_override("font_size", 16)
	parent.add_child(o)
	return o

func _add_color_row(parent: Container, text: String, initial: Color) -> ColorPickerButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := UiStyle.make_label(text, 15)
	l.custom_minimum_size = Vector2(110, 0)
	row.add_child(l)
	var picker := ColorPickerButton.new()
	picker.color = initial
	picker.custom_minimum_size = Vector2(0, 34)
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.color_changed.connect(func(_c: Color) -> void: _emit_preview())
	row.add_child(picker)
	parent.add_child(row)
	return picker

func _on_class_selected(class_id: String) -> void:
	_refresh_class_ui(class_id)
	_emit_preview()

func _refresh_class_ui(class_id: String) -> void:
	_class_id = class_id
	var data := CharacterConfig.get_class_data(class_id)
	_class_desc.text = "%s — %s" % [str(data.get("tagline", "")), str(data.get("description", ""))]
	# Weapons for this class
	_weapon_option.clear()
	for wid in CharacterConfig.get_weapon_ids(class_id):
		_weapon_option.add_item(CharacterConfig.get_weapon_name(class_id, wid))
		_weapon_option.set_item_metadata(_weapon_option.item_count - 1, wid)
	if _weapon_option.item_count > 0:
		_weapon_option.select(0)
	_weapon_desc.text = CharacterConfig.get_weapon_description(class_id, str(_weapon_option.get_selected_metadata()))
	# Apply the class's default appearance to the pickers
	var defaults: Dictionary = data.get("defaults", {})
	if defaults.has("skin_color"):
		_skin_picker.color = defaults["skin_color"]
		_hair_picker.color = defaults["hair_color"]
		_outfit_picker.color = defaults["outfit_color"]
		_accent_picker.color = defaults["accent_color"]
		var wanted := str(defaults.get("hair_style", "short"))
		for i in range(_hair_option.item_count):
			if str(_hair_option.get_item_metadata(i)) == wanted:
				_hair_option.select(i)
				break

func _on_weapon_selected() -> void:
	_weapon_desc.text = CharacterConfig.get_weapon_description(_class_id, str(_weapon_option.get_selected_metadata()))
	_emit_preview()

func _emit_preview() -> void:
	preview_changed.emit(get_config())

func get_config() -> Dictionary:
	var hero_name := _name_edit.text.strip_edges()
	if hero_name == "":
		hero_name = "Hero"
	var weapon_id := ""
	if _weapon_option.item_count > 0 and _weapon_option.selected >= 0:
		weapon_id = str(_weapon_option.get_selected_metadata())
	var hair_style := "short"
	if _hair_option.selected >= 0:
		hair_style = str(_hair_option.get_item_metadata(_hair_option.selected))
	return {
		"name": hero_name,
		"class_id": _class_id,
		"weapon_id": weapon_id,
		"skin_color": _skin_picker.color,
		"hair_color": _hair_picker.color,
		"hair_style": hair_style,
		"outfit_color": _outfit_picker.color,
		"accent_color": _accent_picker.color,
		"height_scale": _height_slider.value,
	}

func _on_start_pressed() -> void:
	var cfg := get_config()
	visible = false
	started.emit(cfg)
