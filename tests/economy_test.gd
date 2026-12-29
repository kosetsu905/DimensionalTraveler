extends "res://tests/desk.gd"


func solo(role: String, plane := 0):
	var g = desk([role],15)
	g.players[A].plane = plane
	g.piles[0] = []
	return g


func run() -> void:
	assert(C.roles(15).size() == 11)
	for plane in [0,2]:
		var g = solo("贵族小姐",plane)
		g.shelf = [4910,5210]
		g.piles[4] = [5620]
		g.active = [7200]
		g.play()
		var price: Array = C.quotes(4910,true)[0]
		if plane == 0:
			assert(find_move(g,"skill",["return",4910,price],"主要动作") < 0)
			move(g,"skill",["return",4910,price])
			assert(g.players[A].wallet.slice(0,2) == [15,1])
			move(g,"skill",["return",5210,[0,0,0,0,0,1,0]])
			assert(g.players[A].wallet[5] == 1 and g.players[A].stats[0] == 3)
		else:
			assert(find_move(g,"skill",["return",4910,price]) < 0)
			move(g,"skill",["return",4910,[]])
			assert(g.players[A].wallet.slice(0,2) == [10,0])
		assert(4910 in g.discards[4] and 5620 in g.shelf)
		g.close()
		g.free()
	var g = solo("徒步者",3)
	var p = g.players[A]
	p.stats[0] = 2
	g.play()
	assert(p.stats[0] == 3)
	move(g,"skill",["hike"])
	assert(p.stats[0] in [4,5] and find_move(g,"skill") == -1)
	move(g,"end")
	assert(find_move(g,"skill") >= 0)
	g.close()
	g.free()
	g = solo("商人")
	p = g.players[A]
	g.play()
	assert(find_move(g,"skill",["sell",1]) < 0)
	move(g,"skill",["convert",3])
	assert(p.wallet[0] == 4 and p.wallet[3] == 1 and find_move(g,"skill",["convert",5]) < 0)
	move(g,"skill",["sell",3])
	assert(p.wallet[0] == 10 and p.wallet[3] == 0 and find_move(g,"skill",["convert",2]) < 0)
	g.close()
	g.free()
	g = solo("猎人")
	g.play()
	assert(find_move(g,"skill") < 0)
	move(g,"travel",1)
	move(g,"skill",["hunt"])
	assert(g.players[A].wallet[1] == 1 and g.players[A].stats[0] == 5)
	move(g,"skill",["heal"])
	assert(g.players[A].stats[0] == 6)
	g.close()
	g.free()
	g = solo("拾荒者")
	g.piles[4] = []
	g.shelf = []
	g.discard(5620)
	g.discard(5621)
	g.play()
	move(g,"skill",["salvage",5620])
	assert(g.players[A].bag == [5620] and g.discards[4] == [5621] and find_move(g,"skill") < 0)
	move(g,"end")
	move(g,"skill",["salvage",5621])
	assert(g.discards[4].is_empty())
	g.close()
	g.free()
	g = solo("炼金术士")
	give(g,A,5620)
	give(g,A,6900)
	g.shelf = []
	g.piles[4] = [5670,5770]
	g.play()
	assert(find_move(g,"skill",["alchemy",6900]) < 0)
	seed_roll(g,2,2)
	move(g,"skill",["alchemy",5620])
	assert(g.players[A].bag == [6900,5770,5670] and g.discards[4] == [5620])
	assert(find_move(g,"skill") < 0)
	g.close()
	g.free()
	g = solo("机械猫娘",2)
	g.shelf = [5620,5670]
	g.piles[4] = []
	g.play()
	assert(find_move(g,"buy",null,"主要动作") < 0)
	move(g,"buy",[5620,C.quotes(5620,false)[0]],"次要动作")
	assert(g.main == 2 and g.sub == 2 and g.players[A].wallet[0] == 6)
	move(g,"travel",0)
	assert(find_move(g,"buy",null,"主要动作") >= 0)
	g.close()
	g.free()
	print("Economy 7 roles, skill costs, limits, conversions and remote purchases OK")
	get_tree().quit()
