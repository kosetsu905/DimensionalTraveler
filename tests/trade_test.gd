extends "res://tests/link.gd"

const Trade = preload("res://scenes/game/trade.gd")


func side(cash := 0, items := []) -> Dictionary:
	return {"wallet": [cash,0,0,0,0,0,0], "items": items}


func run() -> void:
	var g = desk([0,1,2])
	var a = g.players[A]
	var b = g.players[B]
	give(g,A,8060)
	give(g,B,5620)
	give(g,B,6410)
	b.limits[1] = 8
	b.stats[1] = 3
	a.wallet[1] = 5
	open(g)
	var first := find_move(g,"trade",B)
	var invalid := [
		{}, {"give":side(),"want":side()}, {"give":side(-1),"want":side()},
		{"give":side(11),"want":side()}, {"give":side(5),"want":side(0,[5620,5620])},
		{"give":side(1,[8060]),"want":side()}, {"give":side(1,["通讯器"]),"want":side()},
		{"give":side(1),"want":{"items":[], "wallet":[]}},
		{"give":side(1),"want":side(0,[5620]),"extra":1},
	]
	for data in invalid:
		assert(not g.submit(A,g.revision,first,data))
		assert(g.sub == 3 and g.actor == A and g.revision == 1)
	var ui = games[A]
	for label in g.choices[first].path:
		press(A,label)
	var panel = ui.trade
	assert(panel.visible and panel.confirm.disabled and panel.give.items.is_empty())
	panel.give.numbers[0].value = 5
	panel.give.numbers[1].value = 2
	panel.want.items[5620].button_pressed = true
	assert(not panel.confirm.disabled)
	await get_tree().process_frame
	ui._back()
	assert(not panel.visible and g.sub == 3 and g.revision == 1)
	press(A, "次要动作")
	assert(panel.visible and panel.confirm.disabled)
	panel.give.numbers[0].value = 5
	panel.give.numbers[1].value = 2
	panel.want.items[5620].button_pressed = true
	panel.want.items[6410].button_pressed = true
	if "--capture" in OS.get_cmdline_user_args():
		for id in [B,D]:
			games[id].hide()
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://.godot/trade.png")
	panel.confirm.pressed.emit()
	sync()
	assert(g.actor == B and g.turn == A and g.sub == 3 and g.mode == "trade")
	assert(not g.submit(D,g.revision,0))
	assert(not g.submit(A,g.revision,0))
	click_value(g,false)
	assert(g.actor == A and g.sub == 3 and 6410 in b.bag and b.wallet[0] == 10)
	var proposal := {"give":side(5),"want":side(0,[5620,6410])}
	proposal.give.wallet[1] = 2
	answer(g,find_move(g,"trade",B),proposal)
	sync()
	a.wallet[0] = 1
	click_value(g,true)
	assert(g.sub == 3 and g.actor == A and b.wallet[0] == 10 and 5620 in b.bag)
	a.wallet[0] = 10
	answer(g,find_move(g,"trade",B),proposal)
	sync()
	press(B,"接受交易")
	var msg = peers[B].outbox[0]
	sync()
	deliver(B,msg)
	sync()
	assert(g.actor == A and g.sub == 2)
	assert(b.wallet[0] == 15 and b.wallet[1] == 2 and b.bag.is_empty())
	assert(a.wallet[0] == 5 and a.wallet[1] == 3 and a.bag == [8060,5620,6410])
	assert(a.stats[1] == 15 and a.limits[1] == 15)
	assert(b.limits[1] == 5 and b.stats[1] == 5 and b.rest_until == 2)
	answer(g,find_move(g,"trade",B),{"give":side(1),"want":side()})
	sync()
	click_value(g,true)
	assert(b.wallet[0] == 16 and g.sub == 1)
	click_move(g,"end")
	assert(g.actor == D)
	click_move(g,"end")
	click_move(g,"end")
	assert(g.actor == D and g.round_no == 2)
	click_move(g,"end")
	click_move(g,"end")
	assert(g.actor == B and g.round_no == 3)
	click_move(g,"travel",1)
	assert(find_move(g,"trade",A) == -1)
	close_all()
	for pair in [[6410,1],[6450,0],[6490,2]]:
		g = desk([0,1])
		give(g,A,pair[0])
		var stat: int = pair[1]
		for id in [A,B]:
			g.players[id].stats[stat] = 5
			g.players[id].limits[stat] = 8
		g.play()
		answer(g,find_move(g,"trade",B),{"give":side(0,[pair[0]]),"want":side()})
		choose(g,true)
		assert(g.players[A].stats[stat] == 2 and g.players[A].limits[stat] == 5)
		assert(g.players[B].stats[stat] == 8 and g.players[B].limits[stat] == 11)
		var sent: Dictionary = g.journal.find(pair[0],"transfer")[0]
		var received: Dictionary = g.journal.find(pair[0],"gain").back()
		assert(sent.actor == A and received.actor == B and received.transferred)
		assert(sent.parent == received.parent and sent.parent > 0)
		for field in [C.STATS[stat], C.STATS[stat] + "上限"]:
			var old := 5 if field == C.STATS[stat] else 8
			assert({"who":A,"field":field,"from":old,"to":old-3} in sent.changes)
			assert({"who":B,"field":field,"from":old,"to":old+3} in received.changes)
		g.close()
		g.free()
	assert(failures == 0)
	print("Trade %d peer checks, invalid/declined/stale/duplicate, rest and 3 bonuses OK" % checks)
	get_tree().quit()
