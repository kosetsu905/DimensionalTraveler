extends "res://tests/link.gd"


func run() -> void:
	for reward in [7280,7450,7490,7530]:
		vote(reward)
	normal_draw()
	purchase()
	outage()
	action_effects()
	election()
	await card_views()
	assert(failures == 0)
	print("Base all 16 events, 62 tools, vote/expansion/outage, %d peer checks OK" % checks)
	get_tree().quit()


func vote(card: int) -> void:
	var g = desk([0,1,2])
	assert(g.piles[0].size() == 16 and g.piles[4].size() + 3 == 62)
	g.piles[0].erase(7280)
	g.active.append(7280)
	give(g,A,5570)
	if card != 7280:
		g.piles[0].erase(card)
		g.discard(card)
	g.piles[4] = [5670,5720,5770]
	open(g)
	click_move(g,"vote",[5570,7280])
	assert(g.sub == 2 and 7280 in g.discards[C.BASE] and g.active.is_empty())
	click_value(g,card)
	if card == 7280:
		assert(g.active == [7280] and g.discards[0].is_empty())
	else:
		assert(g.active.is_empty() and g.discards[0].count(card) == 1)
	for id in g.order:
		assert(g.players[id].wallet[0] == (30 if card == 7450 else 10))
		assert(g.players[id].bag.size() == (1 if card == 7530 else 0))
	assert(g.piles[5].size() == 18)
	var actual: Dictionary = g.journal.find(card,"base").back()
	assert(not actual.revealed and actual.status == ("no_reward" if card == 7490 else "done"))
	close_all()


func normal_draw() -> void:
	var g = desk([0,1])
	g.piles[5] = [6410,6450]
	g.piles[0] = [7530,7490]
	g.piles[4] = [5670,6230,5620,6231]
	g.shelf = [5621,5720,5770]
	open(g)
	for i in 2:
		click_move(g,"end")
	assert(g.players[A].bag == [6450] and g.players[B].bag == [6410])
	for i in 2:
		click_move(g,"end")
	assert(g.turn == 0 and g.actor == A and g.prompt == "礼物包装盒")
	click_value(g,5621)
	assert(g.turn == 0 and g.actor == B and g.prompt == "礼物包装盒")
	click_value(g,5720)
	assert(g.players[B].bag == [6410,5720])
	assert(g.turn == A and g.players[A].bag == [6450,5621])
	assert(g.discards[0] == [7490,7530] and g.discards[4] == [6231,6230])
	close_all()


func purchase() -> void:
	var g = desk([0,1])
	g.players[B].plane = C.MYST
	g.players[A].wallet[0] = 40
	g.active = [7040,7200]
	g.shelf = [5620,5670,5720]
	g.piles[4] = [5621,5671,5721,5771]
	g.Base.activate(g,7360,true)
	assert(g.shelf.size() == 5)
	g.Base.remove(g,7360)
	assert(g.shelf.size() == 5)
	g.play()
	assert(find_move(g,"trade",B) >= 0)
	move(g,"buy",[5620,C.quotes(5620,true)[0]])
	choose(g,[5670,C.quotes(5670,true)[0]])
	choose(g,[5720,C.quotes(5720,true)[0]])
	assert(g.players[A].bag == [5620,5670,5720])
	assert(g.players[A].wallet[0] == 34 and g.sub == 2 and g.shelf.size() == 3)
	g.close()
	g.free()


func outage() -> void:
	var g = desk([0,1])
	for id in [A,B]:
		g.players[id].plane = C.WILD
	give(g,A,6450)
	give(g,A,5670)
	give(g,B,4910)
	g.active = [7400]
	g.piles[0] = []
	g.shelf = [5210,5260,6340]
	g.piles[4] = [5620,5671,5720]
	top(g,C.WILD,1910)
	g.play()
	move(g,"explore")
	choose(g,"来自基地的讯息A")
	var p = g.players[A]
	assert(g.outage == 1 and p.plane == 0 and p.tokens == [] and p.wallet[0] == 0)
	assert(p.bag == [6450] and g.discards[4] == [5210,5260,6340,5670])
	assert(p.stats == [10,12,3] and g.shelf.size() == 3)
	move(g,"end")
	assert(g.players[B].tokens == ["通讯器"])
	assert(find_move(g,"item",4910) == -1 and find_move(g,"travel",0) == -1)
	move(g,"end")
	move(g,"end")
	assert(g.round_no == 2 and g.sub == 2 and find_move(g,"item",4910) >= 0 and find_move(g,"travel",0) >= 0)
	g.close()
	g.free()


func action_effects() -> void:
	var g = desk([0])
	g.players[A].plane = 1
	g.active = [7080,7120,7160,7320]
	g.piles[0] = []
	top(g,1,2100)
	top(g,1,2220)
	top(g,1,1860)
	g.play()
	move(g,"sail",[0,1])
	choose(g,"穿越时空的旅人A")
	assert(g.main == 2 and g.sub == 3 and g.has_token(A,"旅人") and find_move(g,"sail") < 0)
	move(g,"shuttle")
	choose(g,"海上风暴A")
	assert(g.sub == 2 and g.players[A].wallet[0] == 2 and find_move(g,"shuttle") < 0)
	move(g,"explore",null,g.SUBSTITUTE)
	choose(g,"与恐龙相遇B")
	assert(g.sub == 1 and g.main == 2 and find_move(g,"explore",null,g.SUBSTITUTE) < 0)
	move(g,"emergency",1)
	assert(g.has_token(A,"通讯器") and g.players[A].plane == 0 and g.sub == 1)
	move(g,"travel",1)
	assert(find_move(g,"emergency") < 0)
	move(g,"end")
	assert(find_move(g,"emergency") >= 0 and find_move(g,"explore",null,g.SUBSTITUTE) >= 0)
	g.close()
	g.free()


func election() -> void:
	var g = desk([0])
	g.active = [7280]
	g.players[A].plane = C.TECH
	g.piles[0] = [7240]
	top(g,2,3570)
	top(g,2,3140)
	g.play()
	move(g,"explore")
	choose(g,"基地选举A")
	choose(g,7280)
	assert(g.round_no == 1 and g.sub == 4 and g.active == [7240])
	move(g,"explore")
	choose(g,"位面休息站C")
	var old: int = g.shelf[0]
	choose(g,[old,[]])
	assert(old in g.discards[4] and g.shelf.size() == 3)
	g.close()
	g.free()


func card_views() -> void:
	var g = desk()
	g.active = [7280,7200]
	g.players[A].plane = C.TECH
	g.piles[0] = [7240]
	top(g,2,3140)
	open(g)
	games[B].effects.get_child(0).pressed.emit()
	var item = games[B].get_node("Item")
	assert(item.base_id == 7280 and item.visible)
	click_move(g,"explore")
	click_value(g,"基地选举A")
	assert(games[A].response.visible and not games[B].response.visible)
	assert(games[A].chooser.area == "active" and not g.submit(B, g.revision, 1))
	assert(item.visible)
	games[B].hide()
	await capture("election")
	click_value(g,7280)
	assert(g.active == [7200,7240] and item.visible and item.base_id == 7280)
	assert(item.find_children("*","Label",true,false).any(func(c): return "已离开生效区" in c.text))
	close_all()
	g = desk(["贵族小姐",1])
	g.shelf = [5620,5670,5720]
	g.piles[4] = []
	open(g)
	click_move(g,"skill",["return",5620,C.quotes(5620,false)[0]])
	assert(g.players[A].wallet[0] == 14 and g.discards[C.SHOP] == [5620])
	close_all()
	g = desk()
	g.players[A].plane = C.MYST
	g.shelf = [5620,5670,5720]
	g.piles[4] = [5980,5981,5982]
	g.active = [7360]
	give(g,A,5210)
	top(g,C.MYST,3780)
	open(g)
	click_move(g,"explore")
	click_value(g,"混沌法阵B")
	for card in [5210,5620,5720]:
		assert(games[A].chooser.area == "discard")
		click_value(g, card)
	assert(g.shelf == [5210,5620,5720,5982,5981])
	close_all()
