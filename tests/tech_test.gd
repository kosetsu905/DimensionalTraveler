extends "res://tests/options.gd"


func run() -> void:
	var all := exercise(C.TECH)
	assert(all.size() == 47 and C.cards_in(C.TECH).size() == 24)
	var g = desk([0])
	var p = g.players[A]
	p.plane = 2
	g.piles[0].clear()
	for c in [2760,3500,2690]:
		top(g,2,c)
	top(g,5,6570)
	g.play()
	move(g,"explore")
	choose(g,"秘密暗网A")
	assert(g.has_token(A,"地址"))
	move(g,"explore")
	choose(g,"秘密集会C")
	choose(g,true)
	assert(g.has_token(A,"叛乱") and not g.has_token(A,"地址"))
	move(g,"end")
	move(g,"explore")
	choose(g,"赛博管理中心C")
	assert(not g.has_token(A,"叛乱") and p.wallet[0] == 39 and 6570 in p.bag)
	g.close()
	g.free()
	g = desk([0])
	p = g.players[A]
	p.plane = 2
	top(g,2,2900)
	g.play()
	move(g,"explore")
	seed_roll(g,1)
	p.stats[2] = 12
	p.limits[2] = 12
	choose(g,"环宇交响乐团A")
	assert(g.prompt == "乐团指挥棒")
	choose(g,0)
	assert(g.journal.find(2900,"event")[0].steps.filter(func(s): return s.type == "dice" and s.sides == 10).size() == 2)
	g.hurt(A,0,3)
	g.hurt(A,0,1)
	assert(p.stats[0] == 5 and g.flags[8050].stat == 0)
	g.close()
	g.free()
	g = desk([0,1,2])
	p = g.players[A]
	p.plane = 2
	g.players[D].rest_until = 1
	top(g,2,2440)
	g.play()
	move(g,"explore")
	choose(g,"位面监视器A")
	assert(g.choices.size() == 2)
	choose(g,B)
	assert(p.plane == 0 and g.players[B].plane == 2 and g.players[B].stats[0] == 3)
	assert(g.players[D].plane == 0)
	g.close()
	g.free()
	for success in [true,false]:
		g = desk([0])
		p = g.players[A]
		p.plane = 2
		p.stats[2] = 1
		top(g,2,2970)
		g.give_token(A,"旅人")
		g.play()
		move(g,"explore")
		seed_roll(g,1 if success else 10)
		choose(g,"爷爷的古董店A")
		if success:
			assert(8080 in p.bag and not g.has_token(A,"旅人"))
		else:
			assert(g.has_token(A,"旅人") and g.mode == "event")
			choose(g,"爷爷的古董店B")
			assert(p.wallet[4] == 1 and p.wallet[0] == 20 and not g.has_token(A,"旅人"))
		g.close()
		g.free()
	print("Tech 18 types, 24 cards, 47 options, swap, rebellion, baton and song OK")
	get_tree().quit()
