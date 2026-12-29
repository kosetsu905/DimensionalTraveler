extends RefCounted

const RED := Color("903621")
const INK := Color("332d26")
const MUTED := Color("665542")
const GREEN := Color("245442")
const PAPER := Color("fff9e9")
const CANVAS := Color("e7d8ba")
const RULE := Color("bfaa84")
const FAINT := Color("f1e6ce")


static func token_text(tokens: Array) -> String:
	var names := []
	for token in tokens:
		if token not in names:
			names.append(token)
	return "、".join(names.map(func(t): return t + (" ×%d" % tokens.count(t) if tokens.count(t) > 1 else "")))


static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


static func caption(parent: Control, value: String, size := 19, tone := INK) -> Label:
	var label := Label.new()
	label.text = value
	if size >= 24:
		label.theme_type_variation = &"Heading"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tone)
	parent.add_child(label)
	return label


static func style(bg: Color, pad: int, edge: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.set_content_margin_all(pad)
	box.set_corner_radius_all(2)
	box.border_color = edge
	box.border_width_left = 3 if edge.a > 0 else 0
	return box


static func button(parent: Control, value: String, callback: Callable, enabled := true, tone := GREEN) -> Button:
	var b := Button.new()
	b.text = value
	b.disabled = not enabled
	b.custom_minimum_size.y = 35
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	b.add_theme_font_size_override("font_size", 19)
	if tone == RED:
		b.theme_type_variation = &"Primary"
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


static func card(parent: Control, title: String, subtitle: String, body: String, foot := "", color := RED) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(318, 276)
	var sheet := style(PAPER, 16, color)
	sheet.set_border_width_all(1)
	sheet.border_width_top = 4
	panel.add_theme_stylebox_override("panel", sheet)
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	caption(box, title, 24, color)
	if subtitle != "":
		caption(box, subtitle, 17, MUTED)
	caption(box, body, 18).size_flags_vertical = Control.SIZE_EXPAND_FILL
	if foot != "":
		caption(box, foot, 17, GREEN)
	return box
