class_name UiStyle
extends RefCounted
## Shared UI styling helpers so the creation screen, dialogue and shop
## all look like one game. Swap the palette here to re-skin every panel.

const GOLD := Color(0.92, 0.72, 0.30)
const CREAM := Color(0.96, 0.91, 0.78)
const PANEL_BG := Color(0.10, 0.07, 0.035, 0.94)

static func panel_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = PANEL_BG
	s.border_color = Color(GOLD, 0.85)
	s.set_border_width_all(2)
	s.set_corner_radius_all(14)
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.content_margin_top = 16
	s.content_margin_bottom = 16
	return s

static func _btn_style(bg: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = Color(GOLD, 0.55)
	s.set_border_width_all(1)
	s.set_corner_radius_all(9)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

static func style_button(b: Button, font_size: int = 16) -> Button:
	b.add_theme_stylebox_override("normal", _btn_style(Color(0.22, 0.15, 0.06, 0.95)))
	b.add_theme_stylebox_override("hover", _btn_style(Color(0.36, 0.24, 0.09, 0.98)))
	b.add_theme_stylebox_override("pressed", _btn_style(Color(0.55, 0.38, 0.12, 1.0)))
	b.add_theme_stylebox_override("focus", _btn_style(Color(0, 0, 0, 0)))
	b.add_theme_stylebox_override("disabled", _btn_style(Color(0.12, 0.10, 0.07, 0.8)))
	b.add_theme_color_override("font_color", CREAM)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color(0.16, 0.10, 0.02))
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.50, 0.42))
	b.add_theme_font_size_override("font_size", font_size)
	return b

static func make_button(text: String, font_size: int = 16) -> Button:
	var b := Button.new()
	b.text = text
	style_button(b, font_size)
	return b

static func style_label(l: Label, font_size: int = 16, color: Color = CREAM) -> Label:
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l

static func make_label(text: String, font_size: int = 16, color: Color = CREAM) -> Label:
	var l := Label.new()
	l.text = text
	style_label(l, font_size, color)
	return l
