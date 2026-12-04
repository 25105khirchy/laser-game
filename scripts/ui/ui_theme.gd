class_name UiTheme
extends RefCounted
## Thème néon sombre généré par code (grandes cibles tactiles, contraste élevé).

const C = preload("res://scripts/core/game_config.gd")


static func make() -> Theme:
	var t := Theme.new()
	t.default_font_size = 26

	var panel := _box(C.COLOR_PANEL, C.NEON_GREEN.darkened(0.4), 2, 14)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)

	t.set_stylebox("normal", "Button", _box(C.COLOR_PANEL, C.NEON_GREEN, 3, 12))
	t.set_stylebox("hover", "Button", _box(C.NEON_GREEN.darkened(0.75), C.NEON_GREEN, 3, 12))
	t.set_stylebox("pressed", "Button", _box(C.NEON_GREEN.darkened(0.5), C.NEON_GOLD, 3, 12))
	t.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), C.NEON_GOLD, 2, 12))
	t.set_stylebox("disabled", "Button", _box(C.COLOR_PANEL, C.NEON_GREEN.darkened(0.7), 2, 12))
	t.set_color("font_color", "Button", C.NEON_GREEN)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", C.NEON_GOLD)
	t.set_font_size("font_size", "Button", 30)

	t.set_stylebox("normal", "LineEdit", _box(Color("02040a"), C.NEON_CYAN, 2, 10))
	t.set_stylebox("focus", "LineEdit", _box(Color("02040a"), C.NEON_GOLD, 3, 10))
	t.set_color("font_color", "LineEdit", Color.WHITE)
	t.set_font_size("font_size", "LineEdit", 34)

	t.set_color("font_color", "Label", Color("d8fff0"))
	return t


static func _box(bg: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	s.shadow_color = Color(border, 0.25)
	s.shadow_size = 6
	return s


static func label(text: String, size := 26, color := Color("d8fff0")) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func button(text: String, min_width := 280) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_width, 72)
	return b


## Écran plein avec fond sombre + panneau centré. Renvoie la VBox du contenu.
static func screen(root: Control, min_width := 560) -> VBoxContainer:
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(C.COLOR_BG, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = min_width
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	panel.add_child(vb)
	return vb
