extends "res://tests/link.gd"


func run() -> void:
	# 无窗口驱动默认提供正方形显示器，将逻辑窗口固定成最小设计尺寸来验证溢出。
	if DisplayServer.get_name() == "headless":
		get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	for prevent in [true,false]:
		var g = desk()
		g.players[B].stats[1] = 8
		g.players[B].limits[1] = 8
		give(g,A,5260)
		give(g,B,6030)
		g.shelf = [5620,5670,5720,5980,4960]
		open(g)
		var self_game = games[B]
		var shop = self_game.get_node("Shop")
		var ask = self_game.response
		await tap(self_game.get_node("CheckShopButton"))
		var scroll = shop.get_node("ScrollContainer")
		scroll.scroll_vertical = 80
		assert(shop.visible and scroll.scroll_vertical == 80, str([shop.visible, scroll.scroll_vertical]))
		click_move(g, "tool", [5260,B])
		assert(g.turn == A and g.actor == B and g.mode == "reaction")
		assert(ask.visible and shop.visible and not games[A].response.visible)
		assert(self_game.state.cause == 5260)
		var rev: int = g.revision
		await capture("response")
		assert(ask.paper.get_global_rect().get_center().distance_to(self_game.size / 2) < 1)
		# 模态面板外的「返回」被遮罩拦住。
		await tap(shop.get_node("BackToGameButton"))
		assert(shop.visible and ask.visible and g.revision == rev)
		var esc := InputEventKey.new()
		esc.keycode = KEY_ESCAPE
		esc.pressed = true
		get_viewport().push_input(esc)
		assert(shop.visible and not ask.visible and self_game.pending.visible and g.actor == B)
		assert(g.revision == rev and g.players[B].stats[1] == 8)
		await tap(self_game.pending)
		assert(ask.visible and not self_game.pending.visible)
		var decision := 0 if prevent else 1
		await tap(route(ask,decision))
		assert(self_game.waiting and not ask.visible and not self_game.pending.visible)
		self_game._card_selected(decision, rev)
		assert(peers[B].outbox.size() == 1)
		sync()
		await settle_layout()
		assert(shop.visible and scroll.scroll_vertical == 80 and not ask.visible)
		assert(g.players[B].stats[1] == (8 if prevent else 4))
		assert((6030 in g.players[B].bag) != prevent and g.actor == A)
		close_all()
	assert(failures == 0)
	print("Responses priority, pointer capture, dismiss, resume and submit once OK")
	get_tree().quit()
