extends Control

const Session = preload("res://scenes/game/session.gd")
const C = preload("res://deck/catalog.gd")
const UI = preload("res://scenes/game/display.gd")
const Picker = preload("res://scenes/card_ui/picker.gd")
const MEMBER = preload("res://Item/CharacterStatsItem.tscn")

@onready var log_container: VBoxContainer = $Log/VBoxContainer
@onready var menu: VBoxContainer = $Menu/Options
@onready var effects: GridContainer = $BaseEvents/Content/Scroll/Effects
var trade := preload("res://scenes/game/trade_panel.gd").new()
@onready var response := preload("res://scenes/card_ui/dialog.gd").new()
var chooser: Picker
var pending: Button
var network := Steamworks
var table: Session
var history := preload("res://scenes/game/record_stream.gd").new()
signal records_changed(updates: Dictionary)
var state := {}
var rows := {}
var trail := []
var waiting := false
var notices := preload("res://scenes/game/notices.gd").new()
var archive := preload("res://scenes/game/archive.gd").new()


func _ready() -> void:
	add_child(trade)
	add_child(notices.brief)
	add_child(notices)
	add_child(archive)
	archive.visibility_changed.connect(_pending_indicator)
	trade.proposed.connect(_send)
	pending = UI.button(self, "有待处理的选择", _show_response, true, UI.RED)
	pending.name = "Pending"
	pending.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	pending.offset_left = -320
	pending.offset_top = -70
	pending.offset_right = -25
	pending.offset_bottom = -18
	pending.clip_text = true
	pending.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pending.hide()
	for sheet in [$Shop, $Item]:
		sheet.visibility_changed.connect(_pending_indicator)
		sheet.archive = archive
	add_child(response)
	response.visibility_changed.connect(_pending_indicator)
	response.dismissed.connect(_fold_response)
	notices.watch()
	$Shop/ScrollContainer/Cards.selected.connect(_card_selected)
	$Shop/ScrollContainer/Cards.navigated.connect(func():
		var picking: bool = $Shop.cards.selected_id > 0
		$Shop/BackToGameButton.text = "上一级  ·  Esc" if picking else "返回  ·  Esc")
	$Item.shortcut.connect(_shortcut)
	$Journal.disabled = true
	$Title.text = "位面穿越者"
	$RoundLabel.text = "同步中"
	$BaseEvents.hide()
	effects.resized.connect(_adapt_effects)
	network.match_message.connect(_receive)
	if network.STEAM_ID == network.match_host:
		if not table:
			table = Session.new()
			if not table.setup(network.lobby_members, network.selected_characters, randi()):
				$RoundLabel.text = "选角数据异常"
				table.free()
				table = null
				return
		add_child(table)
		table.changed.connect(_broadcast)
		table.play()
	network.flush_match_messages()
	if state.is_empty():
		network.send_to_host({"kind": "sync"})


func _exit_tree() -> void:
	if network.match_message.is_connected(_receive):
		network.match_message.disconnect(_receive)
	if is_instance_valid(table):
		table.close()


func _broadcast() -> void:
	var first := history.publish(table.journal)
	var data := {"kind":"state", "state":table.view()}
	if first <= history.pages.size():
		data.page = history.pages[first-1]
	network.send_match_message(data)
	for i in range(first, history.pages.size()):
		network.send_match_message({"kind":"history", "page":history.pages[i]})


func _process(_delta: float) -> void:
	if not table and history.cursor < history.goal:
		_request_history()


func _request_history() -> void:
	var request := history.request(Time.get_ticks_msec())
	if request:
		network.send_to_host(request)


func _serve_history(sender: int, data: Dictionary) -> void:
	if not table or sender not in table.players or sender == network.STEAM_ID:
		return
	if not data.get("first") is int or not data.get("last") is int:
		return
	if data.first < 1 or data.last > history.pages.size() or data.first > data.last:
		return
	for i in range(data.first - 1, mini(data.last, data.first - 1 + history.REQUEST_LIMIT)):
		network.send_match_to(sender, {"kind":"history", "page":history.pages[i], "replay":true})


func _read_history(data: Dictionary) -> void:
	if not data.get("page", {}) is Dictionary:
		return
	var updates := history.receive(data.get("page", {}), data.get("replay") == true)
	if updates:
		records_changed.emit(updates)
	if not table and history.cursor < history.goal and (history.waiting or not data.has("page")):
		_request_history()


func _receive(sender: int, data: Dictionary) -> void:
	match data.get("kind"):
		"input":
			if not table or not data.get("revision") is int or not data.get("index") is int:
				return
			var payload = data.get("payload", {})
			if sender not in table.players or (sender != table.actor and data.revision == table.revision):
				return
			if payload is Dictionary and table.submit(sender, data.revision, data.index, payload):
				return
			var rejection := {"kind":"rejected","to":sender,"revision":data.revision}
			if data.revision != table.revision:
				# 原状态丢失时，发回当前可用选择，记录仍按序补齐。
				rejection.state = table.view()
			if sender == network.STEAM_ID:
				_receive(sender,rejection)
			else:
				network.send_match_to(sender,rejection)
		"rejected":
			if sender != network.match_host or data.get("to") != network.STEAM_ID or data.get("revision") != state.get("revision"):
				return
			waiting = false
			var message := "报价或选项无效，请重新选择。"
			if data.has("state"):
				message = "选择已过期，已同步当前进度。"
				_receive(sender,{"kind":"state","state":data.state})
			else:
				trail.clear()
				_menu()
				if _required():
					_show_response()
			var area: Control = response.body if response.visible else menu
			var hint := UI.caption(area,message,18,UI.RED)
			area.move_child(hint,0)
		"sync":
			if table and sender in table.players:
				_broadcast()
		"history_request":
			_serve_history(sender, data)
		"history":
			if sender == network.match_host:
				_read_history(data)
		"state":
			if sender != network.match_host or not data.get("state") is Dictionary:
				return
			var newer: bool = data.state.get("revision", -1) > state.get("revision", 0)
			if newer:
				var previous: Dictionary = state.get("players",{})
				state = data.state
				history.goal = state.sequence
				waiting = false
				trail.clear()
				_refresh(previous)
			_read_history(data)


func _refresh(previous := {}) -> void:
	trade.hide()
	response.close()
	chooser = null
	for sheet in [$Shop, $Item]:
		if sheet.reading:
			sheet.refresh(_browser_state(), network.STEAM_ID)
	for id in state.order:
		var p: Dictionary = state.players[id]
		if not rows.has(id):
			var row = MEMBER.instantiate()
			rows[id] = row
			$RoomMember/VBoxContainer.add_child(row)
			row.set_player(p)
			row.check_item_pressed.connect(_on_check_item_button_pressed)
		rows[id].show_player(p, 0 if state.finished else state.turn, state.round, id == network.STEAM_ID, state.order.size() <= 2)
		rows[id].show_change(previous.get(id, {}),p)
	$Journal.disabled = false
	$Title.text = C.PLANES[state.players[network.STEAM_ID].plane]
	$RoundLabel.text = "对局结束" if state.finished else "第 %d / 6 轮" % state.round
	$TurnLabel.text = "基地事件" if not state.turn else "%s 的回合" % state.players[state.turn].name
	if state.finished:
		$TurnLabel.text = ""
	$TurnLabel.tooltip_text = $TurnLabel.text
	$ActionSummary.text = "计分明细" if state.finished else "主要动作 %d　次要动作 %d" % [state.main, state.sub]
	_show_base()
	_menu()
	_pending_indicator()
	if _required():
		_show_response()
	notices.refresh()


func _adapt_effects() -> void:
	effects.columns = clampi(int(effects.size.x / 150), 3, 5)


func _show_base() -> void:
	UI.clear(effects)
	$BaseEvents/Content/Header.text = "生效中的基地事件　·　%d" % state.active.size()
	if state.outage == state.round:
		UI.caption(effects, "本轮通讯器和额外联络器停用", 16, UI.RED)
	for card in state.active:
		var brief: String = C.card(card).asset.brief
		var b := UI.button(effects, "", _read_base.bind(card))
		b.add_theme_stylebox_override("normal", UI.style(UI.FAINT, 7, UI.RED))
		b.accessibility_name = C.title(card)
		b.custom_minimum_size.y = 106
		var text := VBoxContainer.new()
		b.add_child(text)
		text.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
		text.mouse_filter = MOUSE_FILTER_IGNORE
		UI.caption(text, C.title(card), 17, UI.RED)
		UI.caption(text, brief, 14)
		b.set_meta("entity", card)
		b.tooltip_text = C.description(card)
	$BaseEvents.visible = effects.get_child_count() > 0
	$Log.offset_bottom = -202 if $BaseEvents.visible else -14


func _read_base(card: int) -> void:
	if card in state.active:
		$Item.show_base(state, card)


func mine() -> bool:
	return not state.is_empty() and state.actor == network.STEAM_ID and not waiting


func _menu() -> void:
	var buy: bool = mine() and state.mode == "turn" and state.choices.any(func(o): return o.get("action") == "buy")
	$CheckShopButton.text = "购买" if buy else "查看商店"
	$CheckShopButton.theme_type_variation = &"Primary" if buy else &"Button"
	UI.clear(menu)
	$Menu.scroll_vertical = 0
	if state.finished:
		UI.caption(menu, state.prompt, 23, UI.RED)
		for id in state.order:
			UI.caption(menu, "%s　%d 分" % [state.players[id].name, state.scores[id]], 20)
			var parts := C.breakdown(state.players[id])
			UI.caption(menu, "　".join(parts.keys().map(func(k): return "%s %d" % [k, parts[k]])), 16, UI.MUTED)
		return
	if not mine():
		var heading := "等候房主确认" if waiting else "等待 %s" % state.players[state.actor].name
		UI.caption(menu, heading, 22, UI.RED)
		if state.mode != "turn":
			UI.caption(menu, state.prompt, 18)
			if state.detail:
				UI.caption(menu, state.detail, 16, UI.MUTED)
		return
	if _required():
		UI.caption(menu, "轮到你回应", 22, UI.RED)
		UI.caption(menu, state.prompt, 18)
		UI.button(menu, "继续选择", _show_response, true, UI.RED)
		UI.caption(menu, "收起后仍可查阅资料。所有玩家都在等你的选择。", 16, UI.MUTED)
		return
	_choices(menu)


func _choices(host: Control) -> void:
	var title: String = state.prompt if trail.is_empty() else "  /  ".join(trail)
	if host == menu or trail:
		UI.caption(host, title, 20, UI.RED)
	if not trail.is_empty():
		UI.button(host, "返回上一级  ·  Esc", _back, true, UI.MUTED).name = "Back"
	var groups := {}
	var depth := trail.size()
	for i in state.choices.size():
		var o: Dictionary = state.choices[i]
		if o.get("action") == "buy":
			continue
		if o.path.size() <= depth or o.path.slice(0, depth) != trail:
			continue
		var key: String = o.path[depth]
		if not groups.has(key):
			groups[key] = {"index": i if o.path.size() == depth + 1 else -1, "hint": o.hint, "enabled": false}
		if o.enabled:
			groups[key].enabled = true
			groups[key].hint = o.hint
	var notes := []
	for key in groups:
		var group: Dictionary = groups[key]
		var leaf: bool = group.index >= 0
		if leaf and group.hint and group.hint not in notes:
			UI.caption(host, group.hint, 17, UI.MUTED)
			notes.append(group.hint)
		var color := UI.RED if key == "回合结束" else UI.GREEN
		var b := UI.button(host, key, _select.bind(key, group.index, state.revision), mine() and group.enabled, color)
		if key.length() > 13:
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.tooltip_text = group.hint if depth > 0 or leaf else ""
		b.set_meta("choice", group.index)
		if leaf:
			b.set_meta("routes", [group.index])
			if b.disabled:
				b.tooltip_text = state.choices[group.index].get("reason", b.tooltip_text)


func _select(key: String, index: int, revision: int) -> void:
	if not mine() or revision != state.revision or (state.mode != "turn" and not response.visible):
		return
	if index < 0:
		trail.append(key)
		if _required():
			_show_response()
		else:
			_menu()
			_target_cards()
	elif state.choices[index].has("partner"):
		trade.open(state.players[network.STEAM_ID], state.players[state.choices[index].partner], key, index)
	else:
		_send(index)


func _send(index: int, payload := {}) -> void:
	if not mine():
		return
	waiting = true
	response.close()
	_pending_indicator()
	_menu()
	network.send_to_host({"kind": "input", "revision": state.revision, "index": index, "payload": payload})


func _card_selected(index: int, revision: int) -> void:
	if not mine() or revision != state.revision or index < 0 or index >= state.choices.size():
		return
	if not state.choices[index].enabled:
		return
	if state.mode == "turn":
		$Shop.dismiss()
	response.close()
	_send(index)


func _required() -> bool:
	return mine() and not state.finished and state.mode != "turn"


func _pending_indicator() -> void:
	pending.visible = _required() and not response.visible and ($Shop.visible or $Item.visible or archive.visible)
	if pending.visible:
		pending.text = "待响应　" + state.prompt
		pending.tooltip_text = pending.text


func _show_response() -> void:
	if not _required():
		return
	var cards: bool = state.mode in ["shelf", "cards"]
	response.prepare(state.prompt, "收起", 1072 if cards else 700)
	var cause: int = state.get("cause", -1)
	if cause > 0 and C.title(cause) != state.prompt:
		UI.caption(response.body, "来自 " + C.title(cause), 17, UI.GREEN)
	if state.detail:
		UI.caption(response.body, state.detail, 19)
	if not cards:
		_choices(response.body)
		response.present()
		return
	if state.choices.any(func(o): return o.get("action") == "buy"):
		UI.caption(response.body, "可用　" + C.price_text(state.players[state.actor].wallet), 17, UI.GREEN)
	chooser = Picker.new()
	response.body.add_child(chooser)
	chooser.selected.connect(_card_selected)
	chooser.candidates(state)
	for i in state.choices.size():
		var o: Dictionary = state.choices[i]
		if not o.has("entity"):
			var btn := UI.button(response.footer, o.path[0], _card_selected.bind(i, state.revision), o.enabled)
			btn.set_meta("routes", [i])
	response.present()


# 使用选票、后悔药、回溯立方时先在本地选牌，保留房主下发的原下标。
func _target_cards() -> void:
	if state.mode != "turn" or not trail.size() in [1, 2]:
		return
	var local := state.duplicate()
	var routes := []
	for o in state.choices:
		var slot := {}
		if trail.size() == 1 and o.get("action") in ["return", "salvage", "alchemy"] and o.path[0] == trail[0]:
			slot = o.duplicate()
		elif o.has("target") and o.path.slice(0, 2) == trail:
			slot = o.duplicate()
			slot.entity = o.target
			slot.zone = "active" if o.action == "vote" else "discard"
			slot.action = "discard" if o.action == "vote" else "resolve"
		routes.append(slot)
	if not routes.any(func(o): return o.has("entity")):
		return
	local.choices = routes
	response.prepare(trail.back(), "返回", 1072)
	chooser = Picker.new()
	response.body.add_child(chooser)
	chooser.selected.connect(_card_selected)
	chooser.candidates(local)
	response.present()


func _fold_response() -> void:
	if chooser and chooser.back():
		return
	if _required() and trail:
		trail.pop_back()
		_show_response()
		return
	response.close()
	if state.mode == "turn" and trail:
		trail.pop_back()
		_menu()


func _shortcut(path: Array) -> void:
	if mine():
		trail = path.duplicate()
		_menu()
		_target_cards()


func _back() -> void:
	if response.visible:
		_fold_response()
		return
	if notices.visible:
		notices.acknowledge()
		return
	for overlay in [archive, trade, $Item, $Shop]:
		if overlay.visible:
			if overlay == trade:
				trade.hide()
			else:
				overlay.back()
			return
	if mine() and not trail.is_empty():
		trail.pop_back()
		_menu()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()


func _browser_state() -> Dictionary:
	var display := state.duplicate()
	if not mine() or state.mode != "turn":
		display.choices = []
	return display


func _on_check_shop_button_pressed() -> void:
	if not state.is_empty():
		$Shop.show_shop(_browser_state())


func _on_check_item_button_pressed(id: int) -> void:
	if not state.is_empty():
		$Item.row_avatar = rows[id].avatar
		$Item.show_player(_browser_state(), id, mine() and id == network.STEAM_ID)


func _on_deck_button_pressed() -> void:
	if not state.is_empty():
		$Item.show_decks(state)
