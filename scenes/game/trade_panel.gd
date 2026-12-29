extends PanelContainer

signal proposed(index: int, offer: Dictionary)
const UI = preload("res://scenes/game/display.gd")
const C = preload("res://deck/catalog.gd")
const Trade = preload("res://scenes/game/trade.gd")

var give := {}
var want := {}
var giver := {}
var receiver := {}
var confirm: Button
var recap: Label
var index := -1


func _ready() -> void:
	name = "Trade"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_theme_stylebox_override("panel", UI.style(UI.CANVAS, 26))
	hide()


func open(a: Dictionary, b: Dictionary, cost: String, choice: int) -> void:
	UI.clear(self)
	show()
	giver = a
	receiver = b
	index = choice
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	UI.caption(column, "与 %s 交易　·　成交后消耗 1 个%s" % [b.name, cost], 26, UI.RED)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 20)
	column.add_child(columns)
	give = _side(columns, "我交出", a)
	want = _side(columns, "对方交出", b)
	recap = UI.caption(column, "", 18)
	recap.max_lines_visible = 3
	recap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var row := HBoxContainer.new()
	column.add_child(row)
	UI.button(row, "取消  ·  Esc", hide, true, UI.MUTED)
	confirm = UI.button(row, "发出交易请求", _confirm, true, UI.RED)
	_update()


func _side(parent: Control, title: String, p: Dictionary) -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UI.style(UI.PAPER, 12))
	parent.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	UI.caption(box, title + "　·　" + p.role, 23, UI.GREEN)
	var nodes := {"numbers": [], "items": {}}
	for i in C.RESOURCES.size():
		var row := HBoxContainer.new()
		box.add_child(row)
		UI.caption(row, "%s　持有 %d" % [C.RESOURCES[i], p.wallet[i]], 18)
		var n := SpinBox.new()
		n.custom_minimum_size = Vector2(156, 36)
		n.max_value = p.wallet[i]
		n.editable = p.wallet[i] > 0
		n.get_line_edit().add_theme_font_size_override("font_size", 20)
		n.value_changed.connect(_update.unbind(1))
		row.add_child(n)
		nodes.numbers.append(n)
	for card in p.bag:
		if Trade.tradable(card):
			var check := CheckBox.new()
			check.text = preload("res://scenes/game/actions.gd").card_label(card)
			check.add_theme_font_size_override("font_size", 18)
			check.tooltip_text = C.description(card)
			check.toggled.connect(_update.unbind(1))
			nodes.items[card] = check
			box.add_child(check)
	return nodes


func _values(side: Dictionary) -> Dictionary:
	return {"wallet": side.numbers.map(func(n): return int(n.value)),
		"items": side.items.keys().filter(func(c): return side.items[c].button_pressed)}


func _update() -> void:
	if not is_instance_valid(confirm):
		return
	var data := {"give": _values(give), "want": _values(want)}
	recap.text = "我交出　%s\n我获得　%s" % [Trade.description(data.give), Trade.description(data.want)]
	recap.tooltip_text = recap.text
	confirm.disabled = not Trade.valid(giver, receiver, data)
	confirm.tooltip_text = ""
	if confirm.disabled:
		var reason := "请选择要交换的资源或物品"
		if Trade.loan_cash(data.give) or Trade.loan_cash(data.want):
			reason = "交出贷款单需另外保留每张 25 通货"
		confirm.tooltip_text = reason
		recap.text += "\n" + reason


func _confirm() -> void:
	for box in give.numbers + want.numbers:
		box.apply()
	var data := {"give": _values(give), "want": _values(want)}
	if Trade.valid(giver, receiver, data):
		hide()
		proposed.emit(index, data)
