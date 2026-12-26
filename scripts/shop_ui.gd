class_name ShopUI
extends CanvasLayer
## Data-driven shop panel. VillageNPC.shop_items is an Array of
## Dictionaries: {id, name, description, price, available}.
## This step the blacksmith's stock is marked unavailable ("Coming
## Soon") while the dialogue/shop flow is experimental — when trading
## is built, flip "available" and connect purchase_attempted to the
## inventory/gold logic. Every future shop (merchant, innkeeper...)
## reuses this panel just by supplying different item data.

signal shop_closed
signal purchase_attempted(item: Dictionary)

var _title_label: Label
var _gold_label: Label
var _rows_box: VBoxContainer
var _close_button: Button

func _ready() -> void:
	layer = 11
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -290
	panel.offset_right = 290
	panel.offset_top = -240
	panel.offset_bottom = 240
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.add_theme_stylebox_override("panel", UiStyle.panel_style())
	root.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	_title_label = UiStyle.make_label("Shop", 26, UiStyle.GOLD)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title_label)

	var sub := UiStyle.make_label("Experimental shop UI — trading arrives in the next step.", 13, Color(0.78, 0.70, 0.55))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(sub)

	_gold_label = UiStyle.make_label("", 15, Color(1.0, 0.85, 0.4))
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_gold_label)

	vbox.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	_rows_box = VBoxContainer.new()
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_rows_box)

	_close_button = UiStyle.make_button("Close  [Esc]", 16)
	_close_button.pressed.connect(close_shop)
	vbox.add_child(_close_button)

func open_shop(title: String, items: Array, gold: int = -1) -> void:
	_title_label.text = title
	if gold >= 0:
		_gold_label.text = "Your gold: %d" % gold
	else:
		_gold_label.text = "Your gold: —  (economy comes in a later step)"
	for child in _rows_box.get_children():
		_rows_box.remove_child(child)
		child.free()
	if items.is_empty():
		_rows_box.add_child(UiStyle.make_label("(No stock yet — this NPC gets wares in a later step.)", 14, Color(0.75, 0.68, 0.55)))
	for item_v in items:
		var item: Dictionary = item_v
		_rows_box.add_child(_make_row(item))
		_rows_box.add_child(HSeparator.new())
	visible = true
	_close_button.grab_focus()

func close_shop() -> void:
	if not visible:
		return
	visible = false
	shop_closed.emit()

func _make_row(item: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var icon := UiStyle.make_label(_icon_for(str(item.get("id", ""))), 26)
	row.add_child(icon)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	var item_name := UiStyle.make_label(str(item.get("name", "Item")), 17, UiStyle.CREAM)
	info.add_child(item_name)
	var desc := UiStyle.make_label(str(item.get("description", "")), 13, Color(0.78, 0.70, 0.55))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(300, 0)
	info.add_child(desc)
	row.add_child(info)
	var price := int(item.get("price", 0))
	var price_label := UiStyle.make_label("%d g" % price if price > 0 else "—", 16, Color(1.0, 0.85, 0.4))
	row.add_child(price_label)
	var available := bool(item.get("available", false))
	var btn := UiStyle.make_button("Buy" if available else "Coming Soon", 14)
	btn.disabled = not available
	if available:
		btn.pressed.connect(func() -> void: purchase_attempted.emit(item))
	row.add_child(btn)
	return row

func _icon_for(item_id: String) -> String:
	if item_id.contains("sword"):
		return "🗡️"
	if item_id.contains("repair"):
		return "🔨"
	if item_id.contains("craft"):
		return "⚒️"
	if item_id.contains("potion"):
		return "🧪"
	if item_id.contains("shield"):
		return "🛡️"
	return "📦"

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode == KEY_ESCAPE:
			close_shop()
			get_viewport().set_input_as_handled()
