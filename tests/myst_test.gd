extends "res://tests/options.gd"


func run() -> void:
	var all := exercise(C.MYST)
	assert(all.size() == 49 and C.cards_in(C.MYST).size() == 24)
	request_chain()
	fees()
	chaos()
	stock()
	curses()
	craft()
	print("Myst 18 types, 24 cards, 49 options, 10 collections, retries and crafting OK")
	get_tree().quit()


func request_chain() -> void:
	var g = desk([1])
	var p = g.players[A]
	p.plane = 3
	g.piles[0] = []
	top(g,5,6900)
	for c in [4731,3920,4730]:
		top(g,3,c)
	g.play()
	move(g,"explore")
	choose(g,"魔女的委托A")
	assert(g.has_token(A,"瓶子"))
	move(g,"explore")
	choose(g,"哭泣的少女B")
	assert(g.has_token(A,"泪水") and not g.has_token(A,"瓶子"))
	move(g,"end")
	move(g,"explore")
	choose(g,"魔女的委托B")
	assert(g.has_token(A,"泪水") and 6900 in p.bag and p.wallet[6] == 2)
	g.close()
	g.free()


func fees() -> void:
	for pay in [-1,0,5]:
		var g = desk([0])
		var p = g.players[A]
		p.plane = 3
		p.wallet[5] = 8
		top(g,3,3850)
		top(g,5,6900)
		g.play()
		move(g,"explore")
		seed_roll(g,10 if pay == -1 else 1)
		choose(g,"幽灵集市A")
		assert(p.wallet[5] == 8 and p.wallet[0] == 10)
		if pay == -1:
			assert(not g.choices[0].enabled)
			choose(g,"幽灵集市C")
			assert(p.wallet[5] == 8 and p.wallet[0] == 14)
		else:
			choose(g,[pay,10 if pay == 0 else 8])
			assert(p.wallet[5] == (8 if pay == 0 else 0) and p.wallet[0] == (10 if pay == 5 else 0))
			assert(6900 in p.bag)
		g.close()
		g.free()
	var g = desk([0])
	g.players[A].plane = 3
	top(g,3,3920)
	g.play()
	move(g,"explore")
	seed_roll(g,10)
	choose(g,"哭泣的少女A")
	for remaining in [3,2]:
		seed_roll(g,10)
		choose(g,true)
		assert(g.players[A].stats[2] == remaining)
	choose(g,false)
	choose(g,"哭泣的少女C")
	assert(g.players[A].wallet[5] == 3 and g.players[A].stats[2] == 2)
	var records: Array = g.journal.find(3920,"event")
	assert(records.size() == 1)
	var record: Dictionary = records[0]
	var display := preload("res://scenes/game/record_text.gd")
	var shown := {"state":g.view(),"history":g.journal}
	var summary: String = display.summary(shown,g.journal.entries[record.parent])
	assert("哭泣的少女" in summary and "意志 -2" in summary and "魔尘 +3" in summary)
	var detail: String = "\n".join(display.lines(shown,record))
	assert(detail.count("1d10") == 3 and detail.count("意志 -1") >= 2)
	assert(record.round == 1 and record.actor == A and record.status == "done")
	assert(record.changes == [{"who":A,"field":"意志","from":4,"to":2},{"who":A,"field":"魔尘","from":0,"to":3}])
	assert(record.steps.filter(func(s): return s.type == "dice" and s.values == [10]).size() == 3)
	assert(record.steps.filter(func(s): return s.type == "check" and not s.passed).size() == 3)
	assert(record.steps.filter(func(s): return s.type == "change" and s.field == "意志").size() == 2)
	assert(record.steps.filter(func(s): return s.type == "option").map(func(s): return s.key) == ["哭泣的少女A","哭泣的少女C"])
	g.close()
	g.free()


func chaos() -> void:
	for expanded in [true,false]:
		var g = desk([0,1,2])
		g.players[A].plane = 3
		g.players[B].plane = 3
		give(g,A,5210)
		give(g,B,5670)
		give(g,A,6900)
		give(g,D,5720)
		g.shelf = [5620,5621,5770]
		g.piles[4] = [5980,5981,5982]
		if expanded:
			g.active = [7360]
		top(g,3,3780)
		g.play()
		move(g,"explore")
		choose(g,"混沌法阵B")
		assert(g.players[A].bag == [6900] and g.players[B].bag.is_empty() and g.players[D].bag == [5720])
		assert(g.shelf.is_empty() and g.players[A].stats[0] == 8)
		for card in [5210,5670,5770]:
			choose(g,card)
		assert(g.shelf.slice(0,3) == [5210,5670,5770] and g.discards[4] == [5620,5621])
		assert(g.shelf.size() == (5 if expanded else 3))
		g.close()
		g.free()
	var g = desk([0])
	g.shelf = [5620,5670]
	g.piles[4] = []
	g.Explore.Myst.chaos(g,A)
	assert(g.shelf == [5620,5670])
	g.free()


func stock() -> void:
	var g = desk([0,1])
	for c in [8010,8020,8030]:
		give(g,B,c)
		g.drop(B,c)
	g.give_token(A,"诅咒")
	g.players[A].plane = 3
	g.piles[0] = []
	g.piles[3] = [4060]
	g.play()
	move(g,"explore")
	choose(g,"黑袍巫师的商店B")
	assert(g.players[A].bag == [8040] and not g.has_token(A,"诅咒"))
	move(g,"explore")
	assert(not g.choices[0].enabled and g.choices[2].enabled)
	choose(g,"黑袍巫师的商店C")
	assert(g.players[A].wallet[0] == 10)
	choose(g,8040)
	assert(g.players[A].wallet[0] == 25 and g.discards[6].size() == 4)
	g.close()
	g.free()
	g = desk([0])
	g.players[A].plane = 3
	give(g,A,8060)
	top(g,3,4140)
	g.play()
	move(g,"explore")
	choose(g,"黑湖B")
	choose(g,8060)
	assert(g.has_token(A,"诅咒") and 8060 in g.discards[6] and 8060 not in g.piles[6])
	g.close()
	g.free()


func curses() -> void:
	var g = desk([0,1])
	var p = g.players[A]
	p.plane = 3
	p.wallet[0] = 45
	give(g,A,8020)
	give(g,A,8010)
	top(g,3,3780)
	g.play()
	assert(p.wallet[0] == 50)
	g.resource(A,0,1)
	assert(p.wallet[0] == 0)
	move(g,"explore")
	seed_roll(g,1)
	choose(g,"混沌法阵A")
	assert(p.wallet[6] in [2,4])
	g.close()
	g.free()
	g = desk([0,1])
	g.players[A].plane = 3
	give(g,A,8010)
	give(g,A,8040)
	top(g,3,3780)
	g.play()
	move(g,"explore")
	seed_roll(g,10)
	choose(g,"混沌法阵A")
	choose(g,2)
	assert(g.players[A].stats == [7,12,3])
	choose(g,"混沌法阵C")
	assert(g.players[A].stats == [4,12,2])
	g.close()
	g.free()
	g = desk([0,1])
	give(g,A,8030)
	give(g,A,8040)
	g.players[A].plane = 3
	g.players[B].plane = 3
	top(g,3,3780)
	g.play()
	move(g,"explore")
	seed_roll(g,10)
	choose(g,"混沌法阵A")
	seed_roll(g,1)
	choose(g,true)
	choose(g,B)
	assert(g.players[B].stats[0] == 3 and g.players[A].wallet[6] == 0)
	g.close()
	g.free()


func craft() -> void:
	var g = desk([0])
	var p = g.players[A]
	p.plane = 3
	give(g,A,8070)
	give(g,A,8080)
	g.give_token(A,"旅人")
	top(g,3,4210)
	g.play()
	move(g,"explore")
	seed_roll(g,1)
	choose(g,"天使的庇佑A")
	assert(p.bag == [8070,8080,8090] and g.main == 1 and g.sub == 3)
	assert(find_move(g,"craft",null,"次要动作") >= 0 and find_move(g,"craft",null,"主要动作") >= 0)
	move(g,"craft",null,"次要动作")
	assert(p.bag == [8100] and C.breakdown(p)["物品"] == 300 and g.discards[6] == [8070,8080,8090])
	p.stats = [1,1,1]
	for c in [1650,3780,3990,3290]:
		var o = C.card(c).asset.options[1]
		assert(g.Explore.eligible(g,A,o))
	g.close()
	g.free()
