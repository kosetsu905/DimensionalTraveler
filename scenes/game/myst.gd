extends RefCounted

const C = preload("res://deck/catalog.gd")
const Tech = preload("res://scenes/game/tech.gd")


static func cursed(cards: Array) -> Array:
	return cards.filter(func(c): return C.card(c).deck == C.COLLECTION and C.title(c).begins_with("受诅咒的"))


static func available(g, id: int, opt: EventCardOption) -> bool:
	for e in opt.success_effects:
		if e.type != EventCardEffect.Type.SPECIAL:
			continue
		match e.target:
			"elder_god": return not Tech.other_planes(g,id).is_empty()
			"draw_curse": return not cursed(g.piles[C.COLLECTION]).is_empty()
			"sell_curse": return not cursed(g.players[id].bag).is_empty()
			"sacrifice": return not g.players[id].bag.is_empty()
	return true


static func special(g, id: int, code: String) -> void:
	match code:
		"elder_god":
			var target: int = await g.ask(id, "与古神的交易", Tech.other_planes(g,id))
			await Tech.swap(g,id,target)
			await g.hurt(id, 2, 1)
			await g.hurt(target, 2, 2)
		"chaos":
			await chaos(g,id)
		"draw_curse":
			var stock := cursed(g.piles[C.COLLECTION])
			if stock:
				var selected: int = stock[g.rng.randi_range(0, stock.size()-1)]
				await g.collect(id, C.title(selected))
		"sell_curse":
			await select_drop(g, id, cursed(g.players[id].bag), "弃置一件受诅咒的藏品")
		"witch_hunter":
			var shop = await g.ask(id, "猎杀魔女之人", [g.option("魔尘 +4",false),
				g.option("抽一件道具",true,"",not g.piles[C.SHOP].is_empty())])
			if shop:
				await g.reward(id,C.SHOP)
			else:
				g.award(id,5,4)
		"gain_action":
			g.main += 1
			g.say("黑湖 · 主要动作 +1")
		"sacrifice":
			await select_drop(g, id, g.players[id].bag, "黑湖 · 选择祭品")
		"lake":
			var dust = await g.ask(id, "黑湖", [g.option("魔尘 +4",true),g.option("通货 +5",false)])
			g.award(id, 5 if dust else 0, 4 if dust else 5)
		_:
			assert(false, "未处理 " + code)


static func select_drop(g, id: int, cards: Array, title: String) -> void:
	var opts := []
	for card in cards:
		opts.append(g.card_option(g.Actions.card_label(card), card, "bag", "discard", card))
	if opts:
		var choice: int = await g.ask(id, title, opts)
		await g.drop(id, choice)


static func chaos(g, id: int) -> void:
	var plane: int = g.players[id].plane
	for other in g.order:
		if g.players[other].plane == plane:
			for card in g.Market.tools(g, other):
				await g.drop(other, card, id)
	await g.Market.clear_shelf(g, id, false)
	var pool: Array = g.discards[C.SHOP]
	var limit := mini(3, pool.size())
	for i in limit:
		var selected: int = pool.front()
		if pool.size() > limit - i:
			var options := []
			for card in pool:
				options.append(g.card_option(g.Actions.card_label(card), card, "discard", "stock", card))
			selected = await g.ask(id, "混沌法阵 · 挑选第 %d 件" % (i+1), options, "先从道具弃牌堆恢复货架，再自动补足空位。")
		pool.erase(selected)
		g.shelf.append(selected)
		g.journal.fact(g, "stock", selected, id, "混沌法阵重新上架")
		g.say("上架「%s」" % C.title(selected))
	g.refill()


static func saber(g, id: int) -> void:
	var opts := []
	for other in g.order:
		if other != id and g.players[other].plane == g.players[id].plane:
			opts.append(g.option(g.Actions.label(g,other), other))
	if opts.is_empty():
		await g.hurt(id, 0, 1)
	else:
		var victim: int = await g.ask(id, "受诅咒的佩刀", opts, "指定同位面的另一名角色，使其体能 -2。")
		await g.hurt(victim, 0, 2)


static func craftable(g, id: int) -> bool:
	return C.VOYAGE.all(func(name_): return g.has_item(id, name_)) and g.find_card(g.piles[C.COLLECTION], "旅人的记忆") > 0


static func craft(g, id: int) -> void:
	for name_ in C.VOYAGE:
		await g.drop(id,g.find_card(g.players[id].bag,name_))
	await g.collect(id,"旅人的记忆")
