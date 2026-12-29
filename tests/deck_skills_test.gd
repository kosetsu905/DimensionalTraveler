extends "res://tests/desk.gd"


func solo(role: String, plane := 1):
	var g = desk([role],16)
	g.players[A].plane = plane
	g.piles[0] = []
	return g


func run() -> void:
	assert(C.roles(16).size() == 17)
	var g = solo("盗宝者")
	g.piles[1] = [1390,1650,2220]
	g.play()
	move(g,"deck_skill",["hunt"])
	assert(g.piles[1].is_empty() and g.discards[1] == [2220,1650,1390])
	assert(find_move(g,"deck_skill") < 0 and g.main == 1)
	move(g,"explore")
	assert(g.mode == "event")
	g.close()
	g.free()
	g = solo("盗宝者")
	g.piles[1] = [2100,2280,1650]
	g.play()
	move(g,"deck_skill",["hunt"])
	assert(g.prompt == "神奇的树洞" and g.discards[1] == [1650])
	choose(g,"神奇的树洞B")
	assert(g.discards[1] == [1650,2280] and g.piles[1] == [2100])
	g.close()
	g.free()
	g = desk(["盗宝者",1],16)
	g.players[A].plane = 1
	g.players[B].plane = 1
	g.play()
	assert(find_move(g,"deck_skill") < 0)
	g.close()
	g.free()
	g = solo("预言家")
	g.piles[1] = [2161,2160,2221,1390]
	g.play()
	move(g,"explore")
	assert(g.prompt.begins_with("预言家"))
	choose(g,true)
	choose(g,"海上风暴B")
	move(g,"explore")
	assert(g.prompt == "安全的营地" and g.discards[1] == [1390,2221])
	choose(g,"安全的营地A")
	move(g,"end")
	move(g,"explore")
	assert(g.prompt.begins_with("预言家"))
	g.close()
	g.free()
	g = solo("钟表匠",0)
	g.shelf = [5980]
	g.piles[4] = [5670]
	g.play()
	move(g,"deck_skill",["mill",1])
	move(g,"deck_skill",["watch",2,5980])
	assert(g.discards[1].size() == 1 and g.discards[2].size() == 2 and g.discards[4] == [5980])
	assert(g.shelf == [5670] and g.sub == 1)
	g.close()
	g.free()
	g = solo("窥视者")
	top(g,1,1510)
	top(g,2,3500)
	top(g,3,4730)
	g.play()
	choose(g,true)
	assert(g.face_up == {1:1510,2:3500,3:4730})
	move(g,"deck_skill",["token",3500,"叛乱"])
	assert(g.has_token(A,"叛乱") and find_move(g,"deck_skill",["token",3500,"叛乱"]) < 0)
	move(g,"explore")
	choose(g,"鼹鼠的馈赠B")
	var before: int = g.piles[1].back()
	move(g,"end")
	assert(g.piles[1].back() == before and g.face_up.is_empty())
	assert(g.discards[2] == [3500] and g.discards[3] == [4730])
	choose(g,false)
	g.close()
	g.free()
	g = solo("黑客")
	give(g,A,6180)
	g.piles[1] = [2100]
	g.piles[2] = [2440]
	g.discard(1390)
	g.discard(3220)
	g.play()
	move(g,"deck",[6180,1])
	choose(g,1390)
	choose(g,"坠落的陨石B")
	assert(g.players[A].bag == [6180] and g.piles[1].count(1390) == 1 and g.discards[1].is_empty())
	move(g,"deck",[6180,2])
	assert(g.mode == "turn" and g.players[A].bag == [6180] and g.discards[2].is_empty())
	g.close()
	g.free()
	for cost in [["主要动作",-1,1],["次要动作",3,1]]:
		g = solo("轮回者",2)
		var p = g.players[A]
		p.stats[1] = 3
		p.wallet[3] = 1
		g.piles[2] = [3291,3290]
		g.play()
		move(g,"explore")
		assert(not g.choices[0].enabled)
		choose(g,"机械废墟回收C")
		choose(g,cost)
		assert(g.choices[0].enabled and g.check_value(A,1) == 5)
		choose(g,"机械废墟回收B")
		assert(p.wallet[4] == 1 and g.check_value(A,1) == 3 and g.discards[2] == [3290])
		if cost[1] >= 0:
			assert(p.wallet[3] == 1 and g.main == 1 and g.sub == 2)
			move(g,"explore")
			choose(g,"机械废墟回收C")
			assert(g.mode == "turn")
		else:
			assert(g.main == 0 and g.sub == 3)
		move(g,"end")
		move(g,"explore")
		assert(g.mode == "event")
		choose(g,"机械废墟回收C")
		assert("轮回者" in g.prompt)
		g.close()
		g.free()
	print("Deck skills 6 roles, exhaustion, replacement, face-up lifetime, reuse and replay OK")
	get_tree().quit()
