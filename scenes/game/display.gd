extends RefCounted

const GOLD := Color("f4ce85")
const LIGHT := Color("ebf2fb")
const MUTED := Color("b6c9db")
const AQUA := Color("83dbcf")


static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


static func caption(parent: Control, value: String, size := 19, tone := LIGHT) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tone)
	parent.add_child(label)
	return label


static func style(bg: Color, pad: int, edge: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.set_content_margin_all(pad)
	box.set_corner_radius_all(4)
	box.border_color = edge
	box.border_width_left = 3 if edge.a > 0 else 0
	return box


static func button(parent: Control, value: String, callback: Callable, enabled := true, tone := AQUA) -> Button:
	var b := Button.new()
	b.text = value
	b.disabled = not enabled
	b.custom_minimum_size.y = 35
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_stylebox_override("normal", style(Color("304459"), 7, tone))
	b.add_theme_stylebox_override("hover", style(Color("476781"), 7, tone))
	b.add_theme_stylebox_override("pressed", style(Color("52657a"), 7, GOLD))
	b.add_theme_stylebox_override("disabled", style(Color("28313d"), 7, Color("506175")))
	b.add_theme_color_override("font_disabled_color", Color("92a2b2"))
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


static func card(parent: Control, title: String, subtitle: String, body: String, foot := "", color := GOLD) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(318, 276)
	panel.add_theme_stylebox_override("panel", style(Color("233347"), 16, color))
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	caption(box, title, 24, color)
	if subtitle != "":
		caption(box, subtitle, 17, MUTED)
	caption(box, body, 19).size_flags_vertical = Control.SIZE_EXPAND_FILL
	if foot != "":
		caption(box, foot, 17, AQUA)
	return box
