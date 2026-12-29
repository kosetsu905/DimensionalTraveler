extends "res://tests/link.gd"


func pair(roles: Array):
	var g = desk(roles,17)
	g.piles[0] = []
	return g


func run() -> void:
	assert(C.roles(17).size() == 24 and C.role_id("绵羊") not in C.roles(17))
	sheep()
	mirror()
	camper()
	prank()
	rage()
	infiltrate()
	allocate()
	assert(failures == 0)
	print("Interactions 24 roles, sheep priority, mirrored knockout, 7 abilities, %d peer checks OK" % checks)
	get_tree().quit()


func sheep() -> void:
	var g = pair(["魔术师","镜中人"])
	var p = g.players[B]
	p.traits.borrowed = [A]
	p.plane = 1
	top(g,1,1390)
	top(g,3,4580)
	give(g,A,5620)
	give(g,A,5670)
	open(g)
	click_move(g,"interact",["sheep",5620,B])
	assert(find_move(g,"interact") < 0 and g.players[A].bag == [5670])
	click_move(g,"end")
	assert(g.actor == B and p.stats == [4,2,3] and p.limits == [4,2,3])
	assert(p.traits.borrowed == [A] and g.piles[3].back() == 4580)
	click_move(g,"explore")
	click_value(g,"坠落的陨石A")
	assert(p.stats == [1,2,3])
	click_move(g,"end")
	assert(p.stats == [3,3,3] and p.traits.borrowed == [A])
	click_move(g,"end")
	assert(g.mode == "event" and g.prompt == "魔典的诱惑")
	click_value(g,"魔典的诱惑D")
	assert(g.actor == A and g.round_no == 3 and p.traits.borrowed == [])
	close_all()
	g = pair(["魔术师",0])
	p = g.players[B]
	give(g,A,5620)
	p.plane = 1
	top(g,1,2220)
	g.play()
	move(g,"interact",["sheep",5620,B],"主要动作")
	move(g,"end")
	move(g,"explore")
	choose(g,"海上风暴B")
	assert(p.rest_until == 2 and p.plane == 0 and p.stats == [8,12,4] and p.limits == [8,12,4])
	assert(g.actor == A and g.round_no == 2)
	g.close()
	g.free()


func mirror() -> void:
	for down in [true,false]:
		var g = pair(["镜中人",1,2])
		var p = g.players[A]
		var owner = g.players[B]
		p.plane = 1
		owner.stats[0] = 3 if down else 5
		top(g,1,1390)
		g.play()
		choose(g,B)
		assert(p.stats == owner.stats and p.limits == owner.limits)
		move(g,"explore")
		choose(g,"坠落的陨石A")
		if down:
			assert(g.actor == B and p.rest_until == 2 and owner.stats[0] == 5 and owner.rest_until == 0)
		else:
			assert(p.stats[0] == 2)
			move(g,"end")
			assert(owner.stats[0] == 2)
		assert(p.stats == [3,3,3] and p.traits.borrowed == [B])
		move(g,"end")
		move(g,"end")
		if down:
			move(g,"end")
			move(g,"end")
		assert(g.actor == A and g.choices.size() == 1 and g.choices[0].value == D)
		g.close()
		g.free()


func camper() -> void:
	var g = pair(["野营家"])
	var p = g.players[A]
	g.hurt(A,0,4)
	g.hurt(A,1,2)
	assert(p.tokens.count("电池") == 6)
	g.play()
	assert(find_move(g,"interact",["battery"]) < 0)
	move(g,"interact",["camp",0])
	assert(p.stats[0] == 8 and p.tokens.count("电池") == 0 and find_move(g,"interact") < 0)
	g.close()
	g.free()
	g = pair(["野营家"])
	g.players[A].plane = 1
	g.hurt(A,0,6)
	top(g,1,1860)
	g.play()
	move(g,"interact",["battery"])
	choose(g,"穿越时空的旅人A")
	assert(g.sub == 2 and g.main == 2 and g.has_token(A,"旅人"))
	g.close()
	g.free()


func prank() -> void:
	var g = pair(["熊孩子",0,1])
	give(g,B,5620)
	give(g,B,6900)
	give(g,D,5670)
	g.players[D].plane = 1
	open(g)
	assert(find_move(g,"interact",["prank",B,6900]) < 0 and find_move(g,"interact",["prank",D,5670]) < 0)
	click_move(g,"interact",["prank",B,5620])
	assert(g.actor == B and not g.submit(D,g.revision,1))
	click_value(g,5)
	assert(g.players[A].wallet[0] == 5 and g.players[B].wallet[0] == 15)
	assert(g.players[A].stats[0] == 5 and g.players[B].bag == [6900])
	close_all()


func rage() -> void:
	var g = pair(["狂战士"])
	var p = g.players[A]
	p.stats[1] = 2
	p.plane = 1
	top(g,1,2220)
	top(g,1,1450)
	g.play()
	move(g,"explore")
	choose(g,"深海的珍珠A")
	choose(g,true)
	assert(p.stats[1] == 1 and g.sub == 4 and "狂战士" in g.prompt)
	choose(g,true)
	assert(p.stats[0] == 8)
	move(g,"explore")
	choose(g,"海上风暴A")
	assert(p.stats[0] == 6 and g.mode == "turn")
	move(g,"end")
	assert(g.sub == 4 and not p.used.has("抵消"))
	g.close()
	g.free()


func infiltrate() -> void:
	var g = pair(["潜入者"])
	g.players[A].plane = 1
	top(g,1,2160)
	top(g,1,1390)
	g.play()
	assert(find_move(g,"explore",null,"次要动作") < 0)
	move(g,"interact",["infiltrate"])
	choose(g,"坠落的陨石B")
	assert(g.main == 2 and g.sub == 3 and g.players[A].stats[0] == 3)
	move(g,"explore",null,"次要动作")
	choose(g,"安全的营地A")
	assert(g.main == 2 and g.sub == 2 and not g.has_token(A,"通讯器"))
	g.close()
	g.free()


func allocate() -> void:
	var g = pair(["分配师"])
	var p = g.players[A]
	p.plane = 1
	top(g,1,1650)
	g.play()
	move(g,"explore")
	assert(not g.Explore.eligible(g,A,C.card(1650).asset.options[1]))
	seed_roll(g,2,3)
	choose(g,{"key":"黑潮B","stat":0,"delta":[3,-2,-1]})
	assert("分配恢复" in g.prompt)
	choose(g,1)
	assert(g.check_value(A,0) == 3 and p.stats == [3,6,6] and p.wallet[2] in [1,2])
	g.close()
	g.free()
	g = pair(["分配师"])
	g.players[A].plane = 2
	top(g,2,3220)
	g.play()
	move(g,"explore")
	var selection := {"key":"黑客攻击A","stat":1,"delta":[-2,3,-1]}
	assert(g.choices.any(func(o): return o.value is Dictionary and o.value == selection))
	g.close()
	g.free()
