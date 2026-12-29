extends HFlowContainer

# 同一张牌的各个支付方式、动作都是房主的不同选项。只在最后一步发出选项下标。
const UI = preload("res://scenes/game/display.gd")
const C = preload("res://deck/catalog.gd")
const Face = preload("res://scenes/card_ui/face.gd")
const ZONES := {"shelf":"货架", "draw":"本次翻开", "face":"明牌", "recycled":"刚洗回",
	"active":"生效中", "discard":"弃牌堆", "bag":"持有中"}
const LABELS := {"buy":"购买", "discard":"弃置", "claim":"免费领取", "activate":"重新生效",
	"stock":"上架", "resolve":"结算", "keep":"保留明牌", "redraw":"弃置并重抽", "recover":"取回", "take":"获得",
	"return":"弃置", "salvage":"回收", "alchemy":"分解"}

signal selected(index: int, revision: int)
signal navigated

var v := {}
var area := ""
var entries := []
var selected_id := -1
var operation := ""
var payment := []
var _serial := 0
var _sale := false
var _boxes := {}


func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	alignment = FlowContainer.ALIGNMENT_CENTER
	add_theme_constant_override("h_separation", 14)
	add_theme_constant_override("v_separation", 14)


func display(snapshot: Dictionary, zone: String, ids: Array, origin: String) -> void:
	v = snapshot
	area = zone
	entries = ids
	selected_id = -1
	operation = ""
	payment.clear()
	_sale = area == "shelf" and v.active.any(func(c): return C.title(c) == "清仓大甩卖")
	_boxes.clear()
	UI.clear(self)
	for card in ids:
		var box := Face.show_card(self, card, origin, _sale)
		var actions := VBoxContainer.new()
		actions.add_theme_constant_override("separation", 6)
		box.add_child(actions)
		_boxes[card] = actions
	_controls()


func candidates(snapshot: Dictionary) -> void:
	var ids := []
	var zone := ""
	for o in snapshot.choices:
		if o.has("entity") and o.entity not in ids:
			ids.append(o.entity)
			zone = o.zone
	display(snapshot, zone, ids, ZONES[zone])


func _controls() -> void:
	_serial += 1
	for card in _boxes:
		var box: VBoxContainer = _boxes[card]
		UI.clear(box)
		if card == selected_id:
			_confirm(box, card)
			continue
		for action in LABELS:
			var ids := Face.options(v, area, card, action)
			if ids.is_empty():
				continue
			var allowed := ids.any(func(i): return v.choices[i].enabled)
			if not allowed:
				UI.caption(box, " / ".join(_reasons(ids)), 16, UI.MUTED)
			var btn := _offer(box, LABELS[action], ids, _begin.bind(card, action),
				UI.RED if action != "discard" else UI.MUTED)
			btn.set_meta("action", action)
			btn.set_meta("entity", card)
	navigated.emit()


func _reasons(ids: Array) -> Array:
	var notes := []
	for index in ids:
		var reason: String = v.choices[index].get("reason", "")
		if reason and reason not in notes:
			notes.append(reason)
	return notes


func _offer(box: Control, label: String, ids: Array, callback: Callable, tone := UI.GREEN) -> Button:
	var enabled := ids.any(func(i): return v.choices[i].enabled)
	var btn := UI.button(box, label, _dispatch.bind(_serial, callback), enabled, tone)
	btn.set_meta("routes", ids)
	if not enabled:
		btn.tooltip_text = " / ".join(_reasons(ids))
	return btn


func _dispatch(serial: int, callback: Callable) -> void:
	if serial == _serial and is_visible_in_tree():
		callback.call()


func _begin(id: int, action: String) -> void:
	selected_id = id
	operation = action
	payment = []
	_controls()


func _prices(ids: Array) -> Array:
	var prices := []
	for i in ids:
		if v.choices[i].price not in prices:
			prices.append(v.choices[i].price)
	return prices


func _confirm(box: Control, id: int) -> void:
	var ids := Face.options(v, area, id, operation)
	var label: String = LABELS[operation]
	if operation == "buy":
		var prices := _prices(ids)
		if prices.size() > 1 and payment.is_empty():
			UI.caption(box, "选择支付方式", 17, UI.GREEN)
			for price in prices:
				var routes := ids.filter(func(i): return v.choices[i].price == price)
				var text := C.price_text(price)
				if not routes.any(func(i): return v.choices[i].enabled):
					text += "　" + " / ".join(_reasons(routes))
				_offer(box, text, routes, _pay.bind(price))
			_cancel_button(box)
			return
		var cost: Array = prices[0] if payment.is_empty() else payment
		UI.caption(box, "支付 " + C.price_text(cost), 17, UI.GREEN)
		ids = ids.filter(func(i): return v.choices[i].price == cost)
	for index in ids:
		var cost: String = v.choices[index].get("cost", "")
		var text := "确认" + label + (" · " + cost if cost else "")
		if operation == "return":
			var award: Array = v.choices[index].compensation
			text += "\n" + ("获得 " + C.price_text(award) if award else "不取补偿")
		var btn := _offer(box, text, [index], selected.emit.bind(index, v.revision), UI.RED)
		btn.set_meta("choice", index)
	_cancel_button(box)


func _cancel_button(box: Control) -> void:
	if v.mode != "turn" or operation != "buy":
		UI.button(box, "返回上一级", back, true, UI.MUTED)
	_reveal(_serial)


func _reveal(serial: int) -> void:
	await get_tree().process_frame
	if serial != _serial or not is_visible_in_tree() or not _boxes.has(selected_id):
		return
	var scroll := get_parent()
	while scroll and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	if scroll:
		scroll.ensure_control_visible(_boxes[selected_id])


func _pay(price: Array) -> void:
	payment = price.duplicate()
	_controls()


func back() -> bool:
	if selected_id < 0:
		return false
	if payment:
		payment.clear()
	else:
		selected_id = -1
		operation = ""
	_controls()
	return true
