extends "res://tests/desk.gd"

const GAME := preload("res://scenes/game/game.tscn")


class TestPeer extends "res://global/steamworks.gd":
	var outbox := []

	func send_p2p_packet(target: int, packet: Dictionary) -> void:
		outbox.append([target, var_to_bytes(packet)])


var games := {}
var peers := {}
var checks := 0
var failures := 0


func verify(actual, expected) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		push_error("实测 %s　预期 %s" % [actual, expected])


# 房主发布第一个快照时，客机还没到对局场景。手动投递模拟切换和乱序。
func open(g) -> void:
	var members := []
	var roster := {}
	for id in g.players:
		members.append({"id": id, "name": g.players[id].name})
		roster[id] = C.role_id(g.players[id].role)
	for id in g.players:
		var peer := TestPeer.new()
		peer.STEAM_ID = id
		peer.lobby_members = members
		peer.match_id = "six-rounds"
		peer.match_host = A
		peer.selected_characters = roster
		peers[id] = peer
		games[id] = GAME.instantiate()
		games[id].network = peer
	games[A].table = g
	add_child(games[A])
	flush()
	for id in g.players:
		if id != A:
			add_child(games[id])
			assert(games[id].table == null)
	sync()


func close_all() -> void:
	for id in games:
		games[id].free()
		peers[id].free()
	games.clear()
	peers.clear()


func deliver(from: int, packet: Array) -> void:
	for to in peers:
		if from != to and packet[0] in [0, to]:
			peers[to]._receive_match_message(from, bytes_to_var(packet[1]))


func flush() -> void:
	for i in 5:
		var sent := false
		for id in peers:
			while peers[id].outbox:
				sent = true
				deliver(id, peers[id].outbox.pop_front())
		if not sent:
			return
	assert(false)


func sync() -> void:
	flush()
	var v: Dictionary = games[A].table.view()
	for id in games:
		var game = games[id]
		verify(game.waiting, false)
		verify(game.state.has("piles"), false)
		verify(game.state.has("rng"), false)
		for key in v:
			verify(game.state[key], v[key])
		verify(game.rows.size(), games.size())
		verify(game.state.has("log"), false)
		verify(game.history.cursor, v.sequence)
		verify(game.history.entries.size(), games[A].table.journal.entries.size())
		if v.finished:
			verify(game.history.entries, games[A].table.journal.entries)
		verify(game.mine(), id == v.actor)


func button(id: int, label: String) -> Button:
	var game = games[id]
	var root = game.response.body if game.response.visible else game.menu
	for node in root.get_children():
		if node is Button and node.text == label:
			return node
	return null


func read_awards(id: int) -> void:
	while games[id].notices.visible:
		games[id].notices.close_button.pressed.emit()


func press(id: int, label: String) -> void:
	read_awards(id)
	var b := button(id, label)
	assert(b != null and not b.disabled, str([id, label, games[id].trail, games[id].state.prompt]))
	b.pressed.emit()


func settle_layout() -> void:
	for i in 5:
		await get_tree().process_frame


# 用 Viewport 分发鼠标按下和松开，遮罩、命中区域与滚动裁剪均参与测试。
func tap(control: Control) -> void:
	var scroll := control.get_parent()
	while scroll and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	await settle_layout()
	if scroll:
		scroll.ensure_control_visible(control)
		await settle_layout()
	var viewport := control.get_viewport()
	var position := control.get_global_rect().get_center()
	assert(control.is_visible_in_tree() and viewport.get_visible_rect().has_point(position), str([control, position]))
	var motion := InputEventMouseMotion.new()
	motion.position = position
	viewport.push_input(motion, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = position
		event.pressed = pressed
		viewport.push_input(event, true)
	await settle_layout()


func capture(screen: String) -> void:
	await settle_layout()
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://.godot/%s.png" % screen)


func route(root: Node, index: int) -> Button:
	for node in root.find_children("*", "Button", true, false):
		if node.is_visible_in_tree() and index in node.get_meta("routes", []):
			return node
	return null


func card_click(id: int, index: int) -> void:
	read_awards(id)
	var game = games[id]
	var revision: int = game.state.revision
	var root = game.response
	if game.state.mode == "turn" and not game.response.visible:
		root = game.get_node("Shop")
		if not root.visible:
			game.get_node("CheckShopButton").pressed.emit()
	for depth in 4:
		var b := route(root, index)
		assert(b and not b.disabled, str([id, game.state.prompt, game.state.choices[index], depth]))
		b.pressed.emit()
		if game.waiting or game.state.revision != revision:
			return
	assert(false, "未完成卡牌选择")


func click(id: int, path: Array) -> void:
	var prev: int = games[A].state.revision
	var v: Dictionary = games[id].state
	var index: int = v.choices.find_custom(func(o): return o.path == path)
	if v.mode in ["shelf", "cards"] or (index >= 0 and v.choices[index].get("action") == "buy"):
		card_click(id, index)
	elif index >= 0 and v.choices[index].get("action") in ["return", "salvage", "alchemy"]:
		press(id, path[0])
		card_click(id, index)
	elif index >= 0 and v.choices[index].has("target"):
		for key in path.slice(0, 2):
			press(id, key)
		card_click(id, index)
	else:
		for label in path:
			press(id, label)
	sync()
	verify(games[A].state.revision, prev+1)


func click_value(g, value) -> void:
	for o in g.choices:
		if o.enabled and typeof(o.value) == typeof(value) and o.value == value:
			click(g.actor, o.path)
			return
	assert(false, str([value, g.prompt]))


func click_move(g, kind: String, arg = null, cost := "") -> void:
	var i := find_move(g, kind, arg, cost)
	assert(i >= 0, str([g.actor, kind, arg, g.prompt]))
	click(g.actor, g.choices[i].path)
