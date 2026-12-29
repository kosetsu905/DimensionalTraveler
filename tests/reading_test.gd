extends "res://tests/link.gd"


func run() -> void:
	for reader in [A, B]:
		var g = desk()
		var other := B if reader == A else A
		g.order = [other, reader]
		g.shelf = [5620, 4910, 4960]
		g.piles[C.SHOP] = [5621]
		open(g)
		var game = games[reader]
		var shop = game.get_node("Shop")
		var item = game.get_node("Item")
		game._on_check_shop_button_pressed()
		assert(shop.visible and shop.shown == g.shelf)
		click_move(g, "rest", 0)
		assert(shop.visible and shop.shown == g.shelf)
		click_move(g, "buy", [5620, C.quotes(5620, false)[0]])
		assert(shop.visible and shop.shown == [4910,4960,5621])
		assert("已离架" in shop.get_node("Title").text)
		game._back()
		var snapshot = g.view()
		game._on_check_item_button_pressed(other)
		assert(item.visible and item.player_id == other)
		assert(g.view() == snapshot)
		click_move(g, "end")
		assert(item.visible and item.player_id == other)
		game._back()
		game._on_deck_button_pressed()
		var scroll = item.get_node("ScrollContainer")
		for i in 4:
			await get_tree().process_frame
		scroll.scroll_vertical = 160
		assert(scroll.scroll_vertical == 160)
		click_move(g, "end")
		for i in 4:
			await get_tree().process_frame
		assert(item.visible and item.player_id == 0 and scroll.scroll_vertical == 160)
		game._back()
		click_move(g, "rest", 1)
		assert(not item.visible and not shop.visible)
		close_all()
	assert(failures == 0)
	print("Reading stays open across purchases, turns, role and pile updates OK")
	get_tree().quit()
