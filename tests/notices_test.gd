extends "res://tests/link.gd"


func run() -> void:
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	await giveaway()
	await friend_notice()
	await later()
	assert(failures == 0)
	print("Notices grouped gifts, waiting, private dismissal, reaction priority, replay and original receipts OK")
	get_tree().quit()


func words(view: Control) -> String:
	return "\n".join(view.find_children("*","Label",true,false).map(func(n): return n.text))


func giveaway() -> void:
	var g = desk()
	give(g,A,5260)
	give(g,B,6030)
	g.piles[C.BASE] = [7450,7530]
	g.piles[C.SHOP] = [5670,6230,5620,6231]
	g.shelf = [5621,5720,5770]
	open(g)
	var a = games[A].notices
	var b = games[B].notices
	for i in 2:
		click_move(g,"end")
	assert(g.prompt == "礼物包装盒" and g.actor == A)
	assert(not a.visible and not b.visible and not b.brief.visible)
	click_value(g,5621)
	assert(g.prompt == "礼物包装盒" and g.actor == B)
	assert(a.awards.is_empty() and b.awards.is_empty() and not a.brief.visible)
	click_value(g,5720)
	var id: int = g.journal.find(7530,"base")[0].id
	assert(a.showing == id and b.showing == id and a.visible and b.visible)
	assert(a.awards == [id] and b.awards == [id])
	assert(words(a.body) == words(b.body))
	for card in [7530,6230,5621,5720]:
		assert(C.description(card) in words(b.body))
	assert("获得后已弃置" in words(b.body) and "来自 礼物包装盒" in words(b.body))
	await capture("giveaway")
	var rev: int = g.revision
	a.close_button.pressed.emit()
	assert(g.revision == rev and b.visible and a.awards.is_empty() and not peers[A].outbox)
	for game in games.values():
		game.records_changed.emit({id:true})
		game.records_changed.emit({id:false})
	assert(not a.visible and b.awards == [id])
	b.scroll.scroll_vertical = 86
	var offset: int = b.scroll.scroll_vertical
	assert(offset == 86)
	click_move(g,"tool",[5260,B])
	assert(g.actor == B and games[B].response.visible and not b.visible and b.showing == id)
	await tap(route(games[B].response,0))
	sync()
	await settle_layout()
	assert(b.visible and b.showing == id and b.scroll.scroll_vertical == offset)
	assert(g.actor == A and 6030 in g.discards[C.SHOP])
	# 第二张奖励到达时，第一张仍留在乙的屏幕上。甲无需等待乙读完。
	g.reveal_base()
	click_move(g,"rest",1)
	assert(b.showing == id and b.awards.size() == 2 and a.awards.size() == 1)
	assert("另有 1 条" in b.title.text and b.footer.get_child(1).text == "下一条")
	assert(games[B].rows[B].changes.visible and "通货 +20" in games[B].rows[B].changes.text)
	await tap(b.close_button)
	assert(b.visible and b.showing == a.showing and b.showing != id)
	assert("通货 +20" in words(b.body))
	await tap(b.footer.get_child(0))
	assert(games[B].archive.visible and not b.visible)
	await tap(games[B].archive.close_button)
	assert(b.visible and not games[B].archive.visible)
	await tap(b.close_button)
	assert(not b.visible and a.visible and not peers[B].outbox)
	close_all()


func friend_notice() -> void:
	var g = desk()
	g.shelf = [5620,5670,5720]
	g.piles[C.SHOP] = [5981]
	open(g)
	var observer = games[B]
	var note = observer.notices
	var shop = observer.get_node("Shop")
	await tap(observer.get_node("CheckShopButton"))
	click_move(g,"buy",[5620,C.quotes(5620,false)[0]])
	await settle_layout()
	assert(shop.visible and not note.visible and note.brief.visible)
	assert("甲" in note.brief.text and C.title(5620) in note.brief.text)
	assert(not note.brief.get_global_rect().intersects(shop.get_node("BackToGameButton").get_global_rect()))
	await capture("friend")
	var receipt: int = note.friends.front()
	click_move(g,"item",5620)
	assert(5620 in g.discards[C.SHOP] and shop.visible)
	await tap(note.brief)
	assert(note.visible and shop.visible and note.showing == receipt)
	assert(C.description(5620) in words(note) and "甲" in words(note) and "通货" in words(note))
	await tap(note.close_button)
	assert(not note.visible and shop.visible and not note.brief.visible)
	close_all()


func later() -> void:
	var g = desk()
	g.piles[C.BASE] = [7450]
	open(g)
	var viewer = games[B]
	var note = viewer.notices
	click_move(g,"end")
	viewer._on_deck_button_pressed()
	move(g,"end")
	sync()
	assert(viewer.get_node("Item").visible and note.brief.visible and not note.visible)
	viewer._back()
	assert(note.visible and note.awards.size() == 1)
	await tap(note.close_button)
	assert(not note.visible and note.awards.is_empty())
	close_all()
