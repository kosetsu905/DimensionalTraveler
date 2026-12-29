extends "res://tests/link.gd"

var total_bytes := 0
var longest := 0
var updates_seen := 0


func run() -> void:
	for count in [2, 3, 4]:
		await reordered(count)
	stale_confirmation()
	assert(failures == 0)
	print("History 2-4 peers, delayed, replay, gaps and final state, %d bytes sampled, largest packet %d OK" % [total_bytes,longest])
	get_tree().quit()


func stale_confirmation() -> void:
	var g = desk()
	g.order = [B,A]
	open(g)
	var client = games[B]
	var index := find_move(g,"rest",0)
	client._send(-1)
	sync()
	assert(not client.waiting and "无效" in client.menu.get_child(0).text)
	assert(g.sub == 3 and g.revision == 1)
	# 客机的第一次确认成功，但故意丢掉结果。过期确认必须收到最新选择，且只扣一次动作。
	move(g,"rest",0)
	peers[A].outbox.clear()
	client._send(index)
	assert(client.waiting)
	sync()
	assert("过期" in client.menu.get_child(0).text and client.mine())
	assert(g.sub == 2 and g.revision == 2 and client.history.entries == g.journal.entries)
	close_all()


func packet_size(packet: Array) -> void:
	total_bytes += packet[1].size()
	longest = maxi(longest, packet[1].size())
	if bytes_to_var(packet[1]).data.kind == "history":
		assert(packet[1].size() < 17000)


func reordered(count: int) -> void:
	var g = desk(range(count))
	g.piles[C.BASE] = []
	open(g)
	var client = games[B]
	assert(client.history.entries == g.journal.entries)
	client.records_changed.connect(func(_events): updates_seen += 1)
	var cursor: int = client.history.cursor
	var seen := updates_seen
	move(g,"rest",0)
	move(g,"rest",1)
	var first: Array = peers[A].outbox.pop_front()
	var second: Array = peers[A].outbox.pop_front()
	packet_size(first)
	packet_size(second)
	# 跳过一次状态，重复最新的状态，再收到旧快照。动作不回退，历史仍按序补齐。
	deliver(A,second)
	deliver(A,second)
	assert(client.history.cursor == cursor and client.state.revision == g.revision)
	assert(peers[B].outbox.size() == 1)
	deliver(A,first)
	assert(client.state.revision == g.revision and client.history.entries == g.journal.entries)
	sync()
	assert(updates_seen == seen + 1)
	deliver(A,first)
	assert(updates_seen == seen + 1)
	var old: Dictionary = bytes_to_var(first[1])
	old.match_id = "expired"
	old.data.page.seq = client.history.cursor + 1
	peers[B]._receive_match_message(A,old)
	games[B]._receive(B, {"kind":"history", "page":old.data.page})
	assert(client.history.waiting.is_empty())
	# 制造跨多页的公开记录，先发送末页。补发请求只发给房主，回复只发给请求者。
	for i in 140:
		g.say("公开记录 %d · " % i + "旅行者记下这一轮的经过。".repeat(4))
	move(g,"rest",2)
	var pages: Array = peers[A].outbox.duplicate()
	peers[A].outbox.clear()
	assert(pages.size() >= 3)
	for packet in pages:
		packet_size(packet)
	deliver(A,pages.back())
	deliver(A,pages.front())
	assert(client.history.cursor < client.history.goal)
	var request: Array = peers[B].outbox.pop_front()
	assert(request[0] == A)
	deliver(B,request)
	assert(peers[A].outbox and peers[A].outbox.all(func(p): return p[0] == B))
	sync()
	assert(client.history.entries == g.journal.entries)
	assert(client.history.entries.size() > 100)
	var marker: int = client.history.cursor
	# 再次接收同一批包不会增加记录或执行效果。
	var unchanged = g.view()
	for packet in pages:
		deliver(A,packet)
	assert(client.history.cursor == marker and g.view() == unchanged)
	var watchdog := 0
	while not g.finished:
		move(g,"end")
		watchdog += 1
		assert(watchdog <= 24)
		if not g.finished:
			sync()
	for packet in peers[A].outbox:
		packet_size(packet)
	# 终局状态到达，最后一页丢失。由同步请求恢复，不需要新一轮动作。
	var last: Dictionary = bytes_to_var(peers[A].outbox.front()[1])
	peers[A].outbox.clear()
	last.data.erase("page")
	deliver(A,[0,var_to_bytes(last)])
	sync()
	assert(client.state.finished and client.history.cursor == g.journal.sequence)
	for game in games.values():
		assert(game.history.entries == g.journal.entries)
		assert(game.history.entries.values().all(func(e): return not e.has("piles") and not e.has("rng")))
	close_all()
	await get_tree().process_frame
