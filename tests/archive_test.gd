extends "res://tests/link.gd"

const Records = preload("res://scenes/game/record_text.gd")


func tagged(root: Control, tag: String, value: int) -> Button:
	for b in root.find_children("*","Button",true,false):
		if b.get_meta(tag,-999) == value:
			return b
	return null


func run() -> void:
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var g = desk()
	g.piles[C.BASE] = []
	g.players[A].plane = C.WILD
	for c in [5420,6130,5470]:
		give(g,A,c)
	top(g,C.WILD,2100)
	top(g,C.WILD,2220)
	top(g,C.WILD,1390)
	open(g)
	var viewer = games[B]
	var logbook = viewer.get_node("Log")
	var book = viewer.archive
	click_move(g,"deck",[5420,C.WILD])
	click_value(g,2100)
	click_value(g,"与恐龙相遇B")
	assert(g.discards[C.WILD] == [1390,2220,2100])
	viewer._on_deck_button_pressed()
	var item = viewer.get_node("Item")
	await tap(tagged(item,"deck",C.WILD))
	await tap(tagged(item,"history",1390))
	assert(book.visible and book.pages.back().id == 1390)
	var discard: Dictionary = g.journal.find(1390,"discard").back()
	assert(discard.status == "unused")
	await tap(book.close_button)
	assert(item.visible and item.deck_index == C.WILD)
	viewer._back()
	viewer._back()
	click_move(g,"end")
	click_move(g,"end")
	click_move(g,"deck",[6130,1390])
	click_value(g,"坠落的陨石B")
	var event: Dictionary = g.journal.find(1390,"event").back()
	assert(event.round == 2 and event.changes)
	var serial := Records.root(viewer,event.id)
	var row: Control = logbook.rows[serial]
	await tap(row.get_child(0))
	assert(logbook.expanded.has(serial) and games[A].get_node("Log").expanded.is_empty())
	assert("坠落的陨石" in row.get_child(1).text and "实际变化" in row.get_child(1).text)
	logbook.scroll_vertical = int(row.position.y) - 12
	await capture("journal")
	var offset: int = logbook.scroll_vertical
	assert(not logbook.follow)
	for i in 110:
		g.say("旅途记事  %d" % i)
	click_move(g,"end")
	click_move(g,"end")
	click_move(g,"deck",[5470,C.WILD])
	await settle_layout()
	assert(g.discards[C.WILD].is_empty() and logbook.unread.size() >= 110)
	assert(logbook.scroll_vertical == offset and logbook.expanded.has(serial))
	assert(logbook.latest.visible and "回到最新" in logbook.latest.text)
	var returned: Dictionary = g.journal.find(1390,"return").back()
	assert(returned.round == 3 and book.by_card[1390] == [discard.id,event.id,returned.id])
	assert(not returned.has("position") and not returned.has("index"))
	await tap(logbook.latest)
	assert(logbook.follow and logbook.unread.is_empty() and not logbook.latest.visible)
	var edge: int = logbook.scroll_vertical
	var point: Vector2 = logbook.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	get_viewport().push_input(motion,true)
	for pressed in [true,false]:
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.position = point
		wheel.pressed = pressed
		get_viewport().push_input(wheel,true)
	await settle_layout()
	assert(not logbook.follow and logbook.scroll_vertical < edge and logbook.latest.visible)
	await tap(logbook.latest)
	await tap(viewer.get_node("Journal"))
	assert(book.visible and book.pages.back().mode == "round")
	await tap(tagged(book.footer,"round",1))
	await tap(tagged(book.body,"history",1390))
	assert(book.pages.back().mode == "card" and book.pages.back().id == 1390)
	var labels: String = "\n".join(book.body.find_children("*","Label",true,false).map(func(b): return b.text))
	assert(C.description(1390) in labels)
	assert("未触发" in tagged(book.body,"record",discard.id).text)
	assert("第 3 轮" in tagged(book.body,"record",returned.id).text)
	await capture("archive")
	await tap(tagged(book.body,"record",event.id))
	assert(book.pages.back().mode == "record" and book.pages.back().id == serial)
	await tap(book.close_button)
	assert(book.pages.back().mode == "card")
	var before: int = book.scroll.scroll_vertical
	click_move(g,"end")
	await settle_layout()
	assert(book.visible and book.scroll.scroll_vertical == before)
	await tap(book.close_button)
	assert(book.pages.back().mode == "round" and book.pages.back().id == 1)
	await tap(book.close_button)
	assert(not book.visible)
	while not g.finished:
		click_move(g,"end")
	await tap(viewer.get_node("Journal"))
	await tap(tagged(book.footer,"round",1))
	assert(tagged(book.body,"history",1390) and book.by_card[1390].size() == 3)
	close_all()
	g = desk()
	open(g)
	assert(not games[B].archive.by_card.has(1390) and games[B].get_node("Log").expanded.is_empty())
	close_all()
	assert(failures == 0)
	print("Archive 3 rounds, predict/replay/recycle, independent reading, 110+ unseen and final review OK")
	get_tree().quit()
