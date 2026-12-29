extends "res://scenes/card_ui/dialog.gd"

const Records = preload("res://scenes/game/record_text.gd")
const Face = preload("res://scenes/card_ui/face.gd")
const C = preload("res://deck/catalog.gd")
const PER_PAGE := 18

var game
var pages := []
var _serial := 0
var _restoring := false
var by_card := {}


func _ready() -> void:
	super()
	game = get_parent()
	game.records_changed.connect(_updated)
	dismissed.connect(back)


func _updated(updates: Dictionary) -> void:
	for id in updates:
		var entry: Dictionary = game.history.entries[id]
		if entry.card > 0:
			if not by_card.has(entry.card):
				by_card[entry.card] = []
			if not id in by_card[entry.card]:
				by_card[entry.card].append(id)
	for sheet in [game.get_node("Shop"),game.get_node("Item")]:
		if sheet.reading:
			sheet.sync_history_links()
	if visible and pages:
		var p: Dictionary = pages.back()
		if p.mode == "card" and not updates.keys().any(func(id): return game.history.entries[id].card == p.id):
			return
		if p.mode == "record" and not updates.keys().any(func(id): return Records.root(game,id) == p.id):
			return
		if not _restoring:
			p.offset = scroll.scroll_vertical
		_paint(false)


func _visit(mode: String, id: int) -> void:
	if visible and pages:
		pages.back().offset = scroll.scroll_vertical
	else:
		pages.clear()
	pages.append({"mode":mode, "id":id, "offset":0, "page":0})
	_paint(true)


func overview(round_no := -1) -> void:
	_visit("round", round_no)


func inspect_card(card: int) -> void:
	_visit("card",card)


func inspect_record(id: int) -> void:
	_visit("record",Records.root(game,id))


func back() -> void:
	_serial += 1
	pages.pop_back()
	if pages:
		_paint(true)
	else:
		close()


func _switch(n: int) -> void:
	pages.pop_back()
	overview(n)


func _turn(n: int) -> void:
	pages.back().page = n
	pages.back().offset = 0
	_paint(true)


func _paint(refocus: bool) -> void:
	var p: Dictionary = pages.back()
	var heading := "本局记录"
	match p.mode:
		"round":
			heading += "  /  " + ("全部轮次" if p.id < 0 else Records.round_label(p.id))
		"card":
			heading += "  /  " + Face.Actions.card_label(p.id)
		"record":
			heading += "  /  完整过程  #%d" % p.id
	prepare(heading, "返回" if pages.size() > 1 else "关闭", 940)
	match p.mode:
		"round": _rounds(p)
		"card": _card(p.id)
		"record": _record(p.id)
	if game.history.cursor < game.history.goal:
		UI.caption(body, "仍有记录正在同步…", 18, UI.MUTED)
	if refocus:
		present()
	else:
		footer.visible = footer.get_child_count() > 0
		_schedule()
	_serial += 1
	_restoring = true
	_restore_scroll.call_deferred(_serial, p.offset)


func _restore_scroll(serial: int, value: int) -> void:
	await get_tree().process_frame
	if visible and serial == _serial:
		scroll.scroll_vertical = value
		_restoring = false


func _rounds(p: Dictionary) -> void:
	for n in range(-1,game.state.round + 1):
		var title_ := "全部" if n < 0 else Records.round_label(n)
		var b := UI.button(footer,title_,_switch.bind(n),true,UI.RED if p.id == n else UI.GREEN)
		b.set_meta("round",n)
	var ids := []
	for e in game.history.entries.values():
		if (p.id < 0 or p.id == e.round) and (e.card > 0 or not e.parent):
			ids.append(e.id)
	var count := maxi(1,ceili(float(ids.size())/PER_PAGE))
	var nav := HBoxContainer.new()
	body.add_child(nav)
	if p.page > 0:
		UI.button(nav, "上一页", _turn.bind(p.page-1))
	var legend := UI.caption(nav, "%d 条记录  ·  第 %d / %d 页" % [ids.size(),p.page+1,count],17,UI.MUTED)
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if p.page < count-1:
		UI.button(nav, "下一页", _turn.bind(p.page+1))
	for id in ids.slice(p.page*PER_PAGE,(p.page+1)*PER_PAGE):
		var e: Dictionary = game.history.entries[id]
		var prefix := "%s  ·  #%d  " % [Records.round_label(e.round),id]
		if e.kind == "info":
			UI.caption(body,prefix + e.title,17,UI.MUTED)
			continue
		var row := HBoxContainer.new()
		body.add_child(row)
		var b := Records.row(row,prefix + Records.summary(game,e),inspect_record.bind(id))
		b.set_meta("record",id)
		if e.card > 0:
			_link(row,e.card,"牌面与记录")


func _link(parent: Control, card: int, title_: String) -> void:
	var button := UI.button(parent,title_,inspect_card.bind(card))
	button.set_meta("history",card)
	if parent is HBoxContainer:
		button.custom_minimum_size.x = 142
		button.size_flags_horizontal = SIZE_SHRINK_END


func _card(card: int) -> void:
	var rows: Array = by_card.get(card,[])
	var zone := "实体 #%d" % card
	if card in game.state.active:
		zone += "  ·  当前生效"
	elif card in game.state.discards[C.card(card).deck]:
		zone += "  ·  当前弃牌"
	Face.show_card(body,card,zone).get_parent().custom_minimum_size.y = 0
	UI.caption(body,"公开经过  ·  %d 条" % rows.size(),22,UI.RED)
	for id in rows:
		var e: Dictionary = game.history.entries[id]
		var row := HBoxContainer.new()
		body.add_child(row)
		var title_ := "%s  ·  #%d  %s  ·  %s" % [Records.round_label(e.round),id,Records.label(game,e),Records.phase(e)]
		var b := Records.row(row,title_ + "  ›  完整过程",inspect_record.bind(id))
		b.set_meta("record",id)
		if e.parent:
			var origin: Dictionary = game.history.entries[e.parent]
			UI.caption(body,"来自 " + Records.label(game,origin),17,UI.MUTED)
		if e.title and e.title not in ["获得","交易获得","购买","使用道具","使用宝物"]:
			UI.caption(body,e.title,17,UI.MUTED)
		if e.changes:
			UI.caption(body,Records.changes(game,e),18,UI.GREEN)
		elif e.kind in ["event","passive"] and e.status == "done":
			UI.caption(body,"属性与持有物无变化",17,UI.MUTED)


func _record(id: int) -> void:
	Records.write(body,game,game.history.entries[id])
	var seen := {}
	for e in Records.family(game,id):
		if e.card > 0 and not seen.has(e.card):
			seen[e.card] = true
			_link(body,e.card,"牌面与记录  ·  " + Face.Actions.card_label(e.card))
