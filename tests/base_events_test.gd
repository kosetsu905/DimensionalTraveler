extends "res://tests/link.gd"

const CLASSIC := [7200, 7280, 7240, 7451, 7450]


func run() -> void:
	fixed_game()
	await get_tree().process_frame
	return_paths()
	payment_paths()
	late_aroma()
	rest_and_finish()
	await get_tree().process_frame
	invalid_and_reordered()
	retry_reshuffle()
	await get_tree().process_frame
	four_players()
	select_roles()
	craft_cancel()
	print("Base events: %d checks, %d failures" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)


func fixed_game() -> void:
	var g = desk([0, 1])
	g.piles[C.BASE] = CLASSIC.duplicate()
	g.piles[C.WILD] = [2100, 2220, 1390]
	g.piles[C.MYST] = [4581, 4580]
	g.shelf = [5060,4910,4960]
	g.piles[C.SHOP] = [5010]
	var p = g.players[A]
	open(g)
	verify(g.active, [])
	click_move(g, "travel", 1)
	for key in ["坠落的陨石A", "海上风暴A"]:
		click_move(g, "explore")
		click_value(g, key)
	verify([p.stats[0], p.wallet[1], p.wallet[2]], [3,2,1])
	click_move(g, "end")
	click_move(g, "end")
	verify([g.round_no, p.wallet[0], g.players[B].wallet[0]], [2,30,30])
	click_move(g, "explore")
	click_value(g, "与恐龙相遇B")
	click_move(g, "travel", 0)
	click_move(g, "charge")
	click_move(g, "travel", 3)
	press(A, "探索")
	verify(button(A, "次要动作"), null)
	verify(g.main, 1)
	games[A]._back()
	verify(g.main, 1)
	click_move(g, "explore")
	click_value(g, "魔典的诱惑A")
	verify([g.main,g.sub,p.stats,p.wallet[1],p.wallet[5]], [0,0,[2,12,2],3,8])
	for i in 2:
		click_move(g, "end")
	verify([g.round_no,p.wallet[0],g.players[B].wallet[0]], [3,50,50])
	for i in 2:
		click_move(g, "end")
	verify([g.round_no,g.main,g.sub], [4,2,4])
	click_move(g, "end")
	verify([g.actor,g.main,g.sub], [B,2,4])
	click_move(g, "end")
	click_move(g, "explore")
	click_value(g, "魔典的诱惑A")
	verify([g.round_no,g.actor,p.stats,p.plane,p.wallet[5],p.rest_until], [5,B,[4,12,4],0,16,6])
	click_move(g, "end")
	verify([g.round_no,g.actor,p.stats[0]], [6,B,6])
	verify(g.active, [7240,7280,7200])
	verify(games[B].effects.get_child_count(), 3)
	verify(g.discards[0], [7450,7451])
	games[B]._on_check_shop_button_pressed()
	verify(games[B].get_node("Shop").cards.get_child_count(), 3)
	games[B]._back()
	click_move(g, "buy", [5060,[7,0,0,0,0,0,0]])
	verify(g.players[B].wallet[0], 43)
	verify(g.shelf, [4910,4960,5010])
	click_move(g, "end")
	verify(g.scores, {A:66,B:4})
	verify(g.winners, [A])
	verify(g.piles[C.BASE], [])
	close_all()


func return_paths() -> void:
	var g = desk([0,1])
	g.active = [7280,7200]
	g.shelf = [4910,4960,5010]
	g.piles[C.SHOP] = []
	var p = g.players[A]
	p.wallet[1] = 1
	p.stats[0] = 1
	open(g)
	var ui = games[A]
	for name_ in ["传送","自然位面"]:
		press(A, name_)
	ui._on_check_shop_button_pressed()
	ui._back()
	verify(ui.trail, ["传送","自然位面"])
	var event := InputEventAction.new()
	event.action = "ui_cancel"
	event.pressed = true
	ui._unhandled_input(event)
	verify(ui.trail, ["传送"])
	press(A, "返回上一级  ·  Esc")
	verify(ui.trail, [])
	verify([g.main,g.sub,p.plane], [2,3,0])
	verify(button(A, "购买"), null)
	ui.get_node("CheckShopButton").pressed.emit()
	var shop = ui.get_node("Shop")
	var disabled: int = g.choices.find_custom(func(o): return o.value.kind == "buy" and o.value.arg[0] == 4960)
	verify(route(shop, disabled).disabled, true)
	var selected := find_move(g, "buy", [4910, C.quotes(4910,true)[0]])
	route(shop, selected).pressed.emit()
	verify(route(shop, selected).get_meta("choice"), selected)
	ui._back()
	verify(shop.visible and shop.cards.selected_id == -1, true)
	ui._back()
	verify([p.wallet[0],p.wallet[1],g.sub], [10,1,3])
	click_move(g, "buy", [4910, C.quotes(4910,true)[0]])
	verify(g.shelf.size(), 2)
	verify([p.wallet[0],p.wallet[1],g.sub], [5,0,2])
	click_move(g, "travel", 1)
	click_move(g, "travel", 0)
	verify([p.stats[0],p.tokens], [5,[]])
	click_move(g, "travel", 2)
	press(A, "使用道具")
	press(A, g.Actions.card_label(4910))
	ui.rows[A].check_item_button.pressed.emit()
	ui._back()
	ui._back()
	ui._back()
	verify([p.bag,g.main,p.plane], [[4910],1,2])
	click_move(g, "item", 4910)
	verify([p.stats[0],p.bag,g.discards[C.SHOP]], [7,[],[4910]])
	close_all()


func payment_paths() -> void:
	var g = desk([0, 1])
	g.shelf = [5980]
	g.piles[C.SHOP] = []
	g.players[A].wallet[1] = 1
	open(g)
	var ui = games[A]
	ui.get_node("CheckShopButton").pressed.emit()
	var shop = ui.get_node("Shop")
	var price: Array = C.quotes(5980, false)[1]
	var index := find_move(g, "buy", [5980, price])
	route(shop, index).pressed.emit()
	route(shop, index).pressed.emit()
	verify(shop.cards.payment, price)
	ui._back()
	verify(shop.cards.payment, [])
	verify(route(shop, index).disabled, false)
	ui._back()
	ui._back()
	verify([g.revision, g.players[A].wallet, g.shelf, g.main, g.sub], [1, [10,1,0,0,0,0,0], [5980], 2, 3])
	click_move(g, "buy", [5980, price])
	verify([g.players[A].wallet, g.shelf, g.main, g.sub], [[10,0,0,0,0,0,0], [], 2, 2])
	close_all()


func late_aroma() -> void:
	var g = desk([0,1])
	g.players[B].stats[0] = 1
	top(g, 0, 7280)
	open(g)
	click_move(g,"end")
	verify(g.players[B].stats[0],1)
	click_move(g,"end")
	verify(g.players[B].stats[0],1)
	click_move(g,"end")
	verify(g.players[B].stats[0],3)
	close_all()


func rest_and_finish() -> void:
	var g = desk([0,1])
	g.piles[C.BASE] = CLASSIC.duplicate()
	g.players[A].rest_until = 6
	g.players[B].rest_until = 5
	g.players[B].stats[0] = 1
	g.players[B].plane = 1
	top(g,1,1390)
	open(g)
	verify([g.round_no,g.actor], [6,B])
	click_move(g,"explore")
	click_value(g,"坠落的陨石A")
	verify([g.finished,g.players[B].stats[0],g.players[B].plane], [true,5,0])
	close_all()
	g = desk([0,1])
	g.piles[C.BASE] = CLASSIC.duplicate()
	for id in g.order:
		g.players[id].rest_until = 6
	open(g)
	verify([g.round_no,g.finished,g.winners], [6,true,[A,B]])
	close_all()


func invalid_and_reordered() -> void:
	var g = desk([0,1])
	open(g)
	var prev: Dictionary = games[A].state
	var fake := prev.duplicate(true)
	fake.revision = 90
	games[A]._receive(B, {"kind":"state","state":fake})
	verify(games[A].state.revision, 1)
	games[B]._receive(A, {"kind":"input","revision":1,"index":1})
	verify(games[B].state.revision, 1)
	games[A]._receive(B, {"kind":"input","revision":1,"index":1})
	verify(g.revision,1)
	press(A,"回合结束")
	var old: Array = peers[A].outbox[0]
	sync()
	press(B,"回合结束")
	verify(games[B].waiting, true)
	var repeat: Array = peers[B].outbox[0]
	sync()
	deliver(B,repeat)
	deliver(A,old)
	sync()
	verify([g.round_no,g.actor,g.revision],[2,A,3])
	var packet: Dictionary = bytes_to_var(old[1])
	packet.match_id = "上一局"
	packet.data.state.revision = 5000
	peers[B]._receive_match_message(A,packet)
	verify(games[B].state.revision, 3)
	close_all()


func retry_reshuffle() -> void:
	var g = desk([2,0])
	g.players[A].stats[1] = 1
	g.players[A].plane = C.TECH
	g.piles[C.TECH] = [3220]
	open(g)
	click_move(g,"explore")
	seed_roll(g,10)
	click_value(g,"黑客攻击A")
	verify(g.choices[0].enabled, false)
	click_value(g,"黑客攻击C")
	click_move(g,"explore")
	verify([g.prompt,g.discards[C.TECH]],["黑客攻击",[]])
	click_value(g,"黑客攻击C")
	verify(g.players[A].wallet[3],2)
	close_all()


func four_players() -> void:
	var g = desk([0,1,2,3])
	g.piles[C.BASE] = CLASSIC.duplicate()
	g.players[E].plane = 1
	g.players[E].tokens.clear()
	top(g,1,1450)
	open(g)
	for i in 3:
		click_move(g,"end")
	click_move(g,"charge")
	click_move(g,"explore")
	click_value(g,"深海的珍珠B")
	assert(g.players[E].wallet[0] in range(12,23))
	for i in 21:
		click_move(g,"end")
	verify([g.finished,g.scores.size(),g.piles[0].size()],[true,4,0])
	close_all()


func select_roles() -> void:
	var peer := TestPeer.new()
	peer.STEAM_ID = A
	peer.lobby_members = [{"id":A,"name":"甲"},{"id":B,"name":"乙"}]
	var screen = preload("res://scenes/choose_character/choose_character.tscn").instantiate()
	screen.network = peer
	add_child(screen)
	screen.lobby_host = A
	screen.select_character(A,3)
	screen.select_character(B,3)
	verify(screen.player_character,{A:3})
	screen.select_character(B,C.role_id("绵羊"))
	verify(screen.player_character,{A:3})
	screen.select_character(A,2)
	screen.select_character(B,3)
	screen.update_selection(1,{A:0})
	verify(screen.player_character,{A:2,B:3})
	verify(screen.get_node("StartGameButton").disabled,false)
	screen.free()
	peer.free()


func craft_cancel() -> void:
	var g = desk([0,1,2])
	for c in [8070,8080,8090]:
		give(g,A,c)
	open(g)
	press(A,"合成旅人的记忆")
	press(A,"返回上一级  ·  Esc")
	verify([g.players[A].bag,g.revision,g.main,g.sub],[[8070,8080,8090],1,2,3])
	click_move(g,"craft",null,"主要动作")
	verify([g.players[A].bag,g.main,g.sub],[[8100],1,3])
	close_all()
