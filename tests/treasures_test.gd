extends "res://tests/link.gd"


func offer(g, to: int, give_: Array, want: Array, cost := "") -> void:
	var payload := {"give":{"wallet":[0,0,0,0,0,0,0],"items":give_},
		"want":{"wallet":[0,0,0,0,0,0,0],"items":want}}
	answer(g,find_move(g,"trade",to,cost),payload)
	choose(g,true)


func run() -> void:
	loan()
	trophy()
	replay()
	passives()
	assert(failures == 0)
	print("Treasures 9 types, repayment, early victory, revival, replay and %d peer checks OK" % checks)
	get_tree().quit()


func loan() -> void:
	var g = desk([0,1])
	var a = g.players[A]
	var b = g.players[B]
	g.piles[0] = []
	g.play()
	give(g,A,6980)
	assert(a.wallet[0] == 35 and g.flags[6980].due == 4)
	for i in 3:
		move(g,"end")
	assert(g.round_no == 2 and g.actor == B)
	a.wallet[0] = 24
	var data := {"give":{"wallet":[0,0,0,0,0,0,0],"items":[]},
		"want":{"wallet":[0,0,0,0,0,0,0],"items":[6980]}}
	assert(not g.submit(B,g.revision,find_move(g,"trade",A),data))
	a.wallet[0] = 25
	data.want.wallet[0] = 1
	assert(not g.submit(B,g.revision,find_move(g,"trade",A),data))
	offer(g,A,[],[6980])
	assert(g.flags[6980].due == 5 and a.wallet[0] == 0 and b.wallet[0] == 35)
	a.wallet[0] = 80
	b.wallet[0] = 51
	move(g,"end")
	move(g,"end")
	assert(g.round_no == 3 and g.actor == B)
	b.rest_until = 4
	move(g,"end")
	move(g,"end")
	assert(g.round_no == 5 and g.actor == A and g.turns[B] == 4 and b.wallet[0] == 51)
	move(g,"end")
	move(g,"end")
	assert(g.round_no == 6 and b.wallet[0] == 11 and a.wallet[0] == 80 and g.flags[6980].paid)
	finish_passes(g)
	assert(b.wallet[0] == 11)
	g.free()
	g = desk([0])
	g.piles[0] = []
	give(g,A,6980)
	give(g,A,6981)
	assert(g.players[A].wallet[0] == 60)
	g.play()
	finish_passes(g)
	assert(g.players[A].wallet[0] == 0)
	g.free()


func trophy() -> void:
	for win in [true,false]:
		var g = desk([0,1,2])
		give(g,A,6690)
		give(g,B,6900)
		g.piles[0] = []
		top(g,C.TREASURE,6410)
		open(g)
		for i in 9:
			click_move(g,"end")
		assert(g.round_no == 4)
		var payload := {"give":{"wallet":[0,0,0,0,0,0,0],"items":[6690]},
			"want":{"wallet":[0,0,0,0,0,0,0],"items":[6900]}}
		answer(g,find_move(g,"trade",B),payload)
		sync()
		click_value(g,true)
		assert(g.prompt == "胜利者奖杯" and g.actor == B)
		click_value(g,win)
		if win:
			assert(g.round_no == 4 and g.finished and g.scores == {A:121,B:81,D:1})
			var rev: int = g.revision
			g.finish()
			assert(g.revision == rev and g.winners == [A])
		else:
			assert(not g.finished and 6690 in g.discards[5] and 6410 in g.players[B].bag)
		close_all()


func replay() -> void:
	var g = desk([0,1])
	give(g,A,6810)
	give(g,A,6850)
	g.players[A].wallet[1] = 2
	g.piles[1].erase(1390)
	g.discard(1390)
	g.play()
	move(g,"treasure",[6810,1390])
	choose(g,"坠落的陨石B")
	assert(g.flags[6810].spent and find_move(g,"treasure",[6810,1390]) < 0)
	offer(g,B,[6810],[])
	assert(not g.flags.has(6810) and g.players[A].stats[0] == 7 and g.discards[1] == [1390])
	move(g,"treasure",[6850,1,1])
	move(g,"treasure",[6850,0,1])
	assert(g.has_token(A,"通讯器") and g.players[A].plane == 0)
	move(g,"end")
	move(g,"treasure",[6810,1390])
	choose(g,"坠落的陨石B")
	assert(g.players[B].stats[0] == 4 and g.flags[6810].spent and g.discards[1] == [1390])
	top(g,3,4730)
	move(g,"travel",3)
	move(g,"explore")
	choose(g,"魔女的委托D")
	assert(not g.flags.has(6810))
	var repeats: Array = g.journal.find(1390,"event")
	assert(repeats.size() == 2 and repeats[0].actor == A and repeats[1].actor == B)
	assert(repeats[0].id != repeats[1].id and g.journal.find(6810,"passive").size() == 1)
	g.close()
	g.free()


func passives() -> void:
	var g = desk([0,1])
	var p = g.players[A]
	p.plane = 3
	give(g,A,6610)
	give(g,A,6650)
	give(g,A,6730)
	give(g,A,6770)
	give(g,A,5930)
	give(g,B,6940)
	give(g,B,5670)
	g.players[B].plane = 3
	p.stats[2] = 3
	top(g,3,4580)
	g.play()
	assert(p.stats[2] == 4 and p.limits[2] == 5)
	assert(find_move(g,"tool",[5930,B,5670]) < 0)
	assert(C.points(6650) == 300)
	move(g,"treasure",[6610])
	choose(g,true)
	choose(g,"魔典的诱惑A")
	assert(g.prompt == "蜥蜴尾巴" and 6770 in g.discards[5])
	choose(g,true)
	assert(p.wallet[5] == 10 and p.plane == 3 and p.stats[2] == 4)
	assert(not g.resting(A) and 6730 in g.discards[5])
	g.hurt(A,0,1)
	assert(6650 in g.discards[5])
	g.close()
	g.free()
