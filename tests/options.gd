extends "res://tests/desk.gd"


# 每张牌每个首层选项都由正式菜单触发，满足其前置条件后走到下一次行动。
func exercise(deck: int) -> Array:
	var tested := []
	for card in C.cards_in(deck):
		if card % 10 != 0:
			continue
		var data := C.card(card)
		for index in data.options.size():
			var g = desk([0,1,2], card + index)
			var p = g.players[A]
			p.plane = deck
			p.limits = [15,15,15]
			p.stats = [12,12,12]
			p.wallet = [40,10,5,10,5,10,5]
			g.players[B].plane = C.BASE
			g.players[D].plane = deck
			give(g,A,5620)
			g.piles[4].erase(5670)
			g.shelf.erase(5670)
			g.discard(5670)
			g.refill()
			if C.title(card) == "黑袍巫师的商店" and index == 2:
				give(g,A,8010)
			var opt: EventCardOption = data.asset.options[index]
			if opt.required_token:
				g.give_token(A,opt.required_token)
			for condition in opt.conditions:
				if condition.operator == EventCardCondition.OperatorType.LE:
					p.stats[condition.stat_type] = condition.value
			top(g,deck,card)
			g.play()
			move(g,"explore")
			var key: String = data.name + char(65+index)
			assert(g.mode == "event" and g.prompt == data.name and g.choices[index].enabled,key)
			choose(g,key)
			for i in 50:
				if g.finished or g.mode == "turn":
					break
				var j: int = g.choices.find_custom(func(o): return o.enabled)
				assert(j >= 0,key)
				answer(g,j)
			assert(g.finished or (g.actor and g.mode == "turn"), key)
			assert(g.events.is_empty() and card in g.discards[deck], key)
			var events: Array = g.journal.find(card, "event")
			assert(events.any(func(e): return e.status == "done" and e.steps.any(func(s): return s.get("key") == key)), key)
			tested.append(key)
			g.close()
			g.free()
	return tested
