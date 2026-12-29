extends "res://tests/desk.gd"


func run() -> void:
	var g = desk([3, 0, 1, 2])
	var p = g.players[A]
	p.tokens.clear()
	p.plane = C.WILD
	p.stats = [3, 4, 5]
	for c in [5620, 5670, 5720, 5770]:
		give(g, A, c)
	top(g, C.WILD, 1450)
	g.play()
	var snapshot: Dictionary = g.view()
	assert(not snapshot.has("piles") and not snapshot.has("rng"))
	assert(not snapshot.choices[0].has("value"))
	snapshot.players[A].stats[0] = 99
	assert(p.stats[0] == 3)
	assert(not g.submit(B, 1, 0) and not g.submit(A, 1, 0, {"roll": 10}))
	assert(not g.submit(A, 0, 0) and not g.submit(A, 1, 9999))
	assert(g.actor == A and g.revision == 1 and g.main == 2)
	move(g, "charge")
	assert(p.tokens == ["通讯器"] and g.sub == 2 and find_move(g, "charge") < 0)
	assert(not g.submit(A, 1, 0))
	move(g, "item", 5620)
	assert(p.stats[0] in range(5, 8) and p.stats.slice(1) == [4,5])
	var after: int = p.stats[0]
	move(g, "item", 5670)
	assert(p.stats[1] in range(6, 9) and p.stats[0] == after and p.stats[2] == 5)
	assert(g.sub == 0 and g.main == 2)
	move(g, "item", 5770)
	assert(g.check_value(A, 2) == 8 and p.stats[2] == 5 and p.limits == [8,8,8])
	assert(g.discards[C.SHOP] == [5620,5670,5770])
	move(g, "explore")
	assert(g.mode == "event" and g.prompt == "深海的珍珠")
	choose(g, "深海的珍珠B")
	assert(p.stats[0] == after - 1 and p.wallet[0] in range(12, 23))
	assert(g.journal.find(1450,"event")[0].steps.any(func(s): return s.type == "dice" and s.sides == 6 and s.values.size() == 2))
	assert(g.discards[C.WILD] == [1450] and g.main == 0 and g.sub == 0)
	move(g, "end")
	assert(g.check_value(A, 2) == 5)
	for i in 3:
		move(g, "end")
	assert(g.round_no == 2 and g.actor == A and g.check_value(A, 2) == 5)
	move(g, "item", 5720)
	assert(p.stats[2] in [7,8])
	finish_passes(g)
	assert(g.finished and g.round_no == 6 and g.scores.size() == 4 and g.actor == 0)
	var rev: int = g.revision
	g.finish()
	assert(g.revision == rev and not g.submit(A, rev, 0))
	g.close()
	g.free()
	g = desk([2])
	g.players[A].stats[1] = 1
	g.players[A].plane = C.TECH
	top(g, C.TECH, 3220)
	g.play()
	move(g, "explore")
	assert(not g.choices[1].enabled and not g.submit(A, g.revision, 1))
	seed_roll(g, 10)
	choose(g, "黑客攻击A")
	assert(g.mode == "event" and not g.choices[0].enabled)
	choose(g, "黑客攻击C")
	assert(g.players[A].wallet[3] == 1 and g.discards[C.TECH] == [3220])
	g.close()
	g.free()
	print("Session host choices, 4 actors, d10 retry, 2d6, 4 tools OK")
	get_tree().quit()
