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
		verify(game.last_log, v.log_size)
		verify(game.mine(), id == v.actor)


func button(id: int, label: String) -> Button:
	for node in games[id].menu.get_children():
		if node is Button and node.text == label:
			return node
	return null


func press(id: int, label: String) -> void:
	var b := button(id, label)
	assert(b != null and not b.disabled, str([id, label, games[id].trail, games[id].state.prompt]))
	b.pressed.emit()


func click(id: int, path: Array) -> void:
	var prev: int = games[A].state.revision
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
