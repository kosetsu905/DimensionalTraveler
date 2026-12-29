extends "res://scenes/card_ui/dialog.gd"

const Records = preload("res://scenes/game/record_text.gd")
const Face = preload("res://scenes/card_ui/face.gd")
const C = preload("res://deck/catalog.gd")

var game
var brief := Button.new()
var awards := []
var friends := []
var seen := {}
var showing := 0
var _requested := false
var _base_title := ""


func watch() -> void:
	game = get_parent()
	brief.name = "Notice"
	brief.clip_text = true
	brief.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	brief.theme_type_variation = &"Primary"
	brief.add_theme_font_size_override("font_size", 17)
	brief.pressed.connect(_read)
	brief.hide()
	dismissed.connect(acknowledge)
	game.records_changed.connect(_received)
	for view in [game.response,game.archive,game.trade,game.get_node("Item"),game.get_node("Shop")]:
		view.visibility_changed.connect(refresh)


# 同批奖励在最外层结算完成时才确定。礼盒等待领取、交易中的奖杯选择都不能提前发最终通知。
func _received(updates: Dictionary) -> void:
	for id in updates:
		var e: Dictionary = game.history.entries[id]
		if e.parent or not e.round or e.status == "pending" or seen.has(id):
			continue
		seen[id] = true
		if not updates[id] or e.kind == "info":
			continue
		var events := Records.family(game,id)
		if events.any(func(r): return r.kind == "base" or (r.kind == "gain" and r.actor == game.network.STEAM_ID)):
			awards.append(id)
		elif events.any(func(r): return r.kind == "gain"):
			friends.append(id)
	refresh()


func _read() -> void:
	if not awards and not friends:
		return
	_requested = true
	refresh()


func _summary(id: int) -> String:
	var same := []
	for e in Records.family(game,id):
		if e.kind == "base":
			return "基地事件 · " + C.title(e.card)
		if e.kind == "gain":
			same.append(e)
	if same.is_empty():
		return "查看结算"
	var last: Dictionary = same.back()
	var who := "你" if last.actor == game.network.STEAM_ID else Records.player(game,last.actor)
	return who + "获得" + C.title(last.card) + ("等" if same.size() > 1 else "")


func _badge(browsing: bool) -> void:
	var turn: Label = game.get_node("TurnLabel")
	turn.offset_right = -302
	brief.hide()
	if showing or (not awards and not friends):
		return
	var urgent := not awards.is_empty()
	var id: int = awards.front() if urgent else friends.front()
	var count := awards.size() + friends.size()
	brief.text = _summary(id) + "  ·  查看" + (" (%d)" % count if count > 1 else "")
	brief.tooltip_text = brief.text
	if browsing:
		brief.set_anchors_preset(PRESET_BOTTOM_LEFT)
		brief.offset_left = 24
		brief.offset_right = 430
		brief.offset_top = -65
		brief.offset_bottom = -22
	else:
		turn.offset_right = -600
		brief.set_anchors_preset(PRESET_TOP_RIGHT)
		brief.offset_left = -585
		brief.offset_right = -269
		brief.offset_top = 12
		brief.offset_bottom = 55
	brief.show()


func refresh() -> void:
	if game.state.is_empty() or not is_inside_tree():
		return
	# 响应者保留唯一的强制选择。浏览中的玩家先看到提示，原页和滚动位置保持不动。
	if game._required() or game.response.visible or game.archive.visible or game.trade.visible:
		brief.hide()
		hide()
		return
	var browsing: bool = game.get_node("Item").visible or game.get_node("Shop").visible
	if not showing and ((_requested and (awards or friends)) or (awards and not browsing)):
		showing = awards.front() if awards else friends.front()
		_requested = false
		_render()
	elif showing and not visible:
		show()
		_schedule()
		close_button.grab_focus()
	if showing:
		_heading()
	_badge(browsing)


func _heading() -> void:
	var remaining := awards.size() - int(awards.has(showing))
	title.text = _base_title + ("  /  另有 %d 条" % remaining if remaining else "")
	footer.get_child(1).text = "下一条" if remaining else "知道了"


func _render() -> void:
	var events := Records.family(game,showing)
	var origin: Dictionary = events.front()
	var bases := events.filter(func(e): return e.kind == "base")
	var gains := events.filter(func(e): return e.kind == "gain")
	_base_title = "获得物品" if awards.has(showing) else "同行者的收获"
	if bases:
		_base_title = "基地事件  ·  " + C.title(bases.front().card)
	prepare(_base_title, "关闭", 864)
	var from := Records.label(game,origin)
	if origin.kind == "move":
		for e in events:
			if e.kind == "event":
				from = Records.label(game,e)
				break
	UI.caption(body,"%s  ·  #%d  %s" % [Records.round_label(origin.round),showing,from],17,UI.MUTED)
	if origin.changes:
		UI.caption(body,Records.changes(game,origin),20,UI.GREEN)
	for e in bases:
		var label_ := "关键选票" if not e.get("revealed",true) else "本次揭示"
		var base := Face.show_card(body, e.card, label_ + "  ·  " + Records.phase(e))
		base.get_parent().custom_minimum_size.y = 0
		if e.status == "no_reward":
			UI.caption(base,"本次未从休息牌堆揭示，未发放宝物。",18,UI.RED)
	if gains:
		var grid := GridContainer.new()
		grid.columns = mini(2,gains.size())
		grid.add_theme_constant_override("h_separation",10)
		grid.add_theme_constant_override("v_separation",10)
		body.add_child(grid)
		for e in gains:
			var held: bool = e.changes.any(func(d): return d.get("card") == e.card and d.to == 1)
			var what := "交易获得" if e.get("transferred",false) else "获得"
			var owner := Records.player(game,e.actor)
			if not held:
				what += "后已弃置"
			var box := Face.show_card(grid, e.card, owner + "  ·  " + what)
			box.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
			box.get_parent().custom_minimum_size.y = 0
			if e.parent and game.history.entries[e.parent].kind == "gain":
				var source: Dictionary = game.history.entries[e.parent]
				UI.caption(box,"来自 " + C.title(source.card),17,UI.GREEN)
	# 查看和确认都只改变本机界面，不发送对局指令。
	UI.button(footer,"查看完整过程",game.archive.inspect_record.bind(showing))
	UI.button(footer,"知道了",acknowledge,true,UI.RED)
	present()


func acknowledge() -> void:
	if not showing:
		return
	awards.erase(showing)
	friends.erase(showing)
	showing = 0
	close()
	refresh()
