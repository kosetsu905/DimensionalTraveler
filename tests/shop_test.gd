extends "res://tests/link.gd"


func run() -> void:
	var g = desk()
	g.shelf = [5980,5620,4960]
	g.piles[C.SHOP] = [5981,5671]
	g.players[A].wallet[1] = 1
	open(g)
	var game = games[A]
	var shop = game.get_node("Shop")
	var other = games[B]
	other._on_check_shop_button_pressed()
	assert(other.get_node("CheckShopButton").text == "查看商店")
	assert(other.get_node("Shop").cards.find_children("*", "Button", true, false).is_empty())
	other.hide()
	assert(button(A,"购买") == null)
	await tap(game.get_node("CheckShopButton"))
	var choice := find_move(g, "buy", [5980,C.quotes(5980,false)[1]], "次要动作")
	assert(shop.visible and route(shop, choice).text == "购买")
	await tap(route(shop, choice))
	await tap(route(shop, choice))
	assert(shop.cards.payment == [0,1,0,0,0,0,0])
	await tap(shop.get_node("BackToGameButton"))
	assert(shop.cards.payment.is_empty() and shop.cards.selected_id == 5980 and g.revision == 1)
	await capture("shop-prices")
	await tap(route(shop, choice))
	var revision: int = g.revision
	await tap(route(shop, choice))
	sync()
	assert(not shop.visible and g.players[A].wallet[1] == 0 and g.sub == 2)
	assert(not g.submit(A, revision, choice))
	assert(g.players[A].bag == [5980] and other.get_node("Shop").visible)
	close_all()
	g = desk()
	g.players[A].plane = C.TECH
	g.shelf = [5620,5670,5720]
	g.piles[C.SHOP] = [5981]
	top(g,C.TECH,3570)
	open(g)
	games[B].hide()
	click_move(g, "explore")
	click_value(g, "位面休息站C")
	game = games[A]
	assert(game.response.visible and not games[B].response.visible)
	await capture("shop-station")
	var buttons := []
	for b in game.chooser.find_children("*", "Button", true, false):
		if b.get_meta("entity", -1) == 5620:
			buttons.append(b.text)
	assert(buttons == ["购买", "弃置"])
	game._back()
	assert(not game.response.visible and g.mode == "shelf")
	press(A, "继续选择")
	click_value(g,[5620,[]])
	assert(g.shelf == [5670,5720,5981] and g.players[A].wallet[0] == 10)
	assert(g.journal.find(5620,"discard").back().status == "unused")
	close_all()
	g = desk()
	g.active = [7040,7200]
	g.shelf = [5620,5670,5720]
	g.piles[C.SHOP] = [5621]
	open(g)
	click_move(g,"buy",[5620,C.quotes(5620,true)[0]])
	click_value(g,[5621,C.quotes(5621,true)[0]])
	click_value(g,[])
	assert(g.players[A].wallet[0] == 6 and g.sub == 2)
	close_all()
	g = desk()
	give(g,A,5110)
	g.shelf = [5620,5670,5720]
	g.piles[C.SHOP] = []
	open(g)
	click_move(g,"tool",[5110])
	click_value(g,5620)
	click_value(g,-1)
	assert(g.players[A].bag == [5620] and g.players[A].wallet[0] == 10)
	close_all()
	assert(failures == 0)
	print("Shop pointer, cancel, prices, rest station, continued purchase and gifts OK")
	get_tree().quit()
