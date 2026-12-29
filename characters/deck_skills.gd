extends RefCounted

const C = preload("res://deck/catalog.gd")
const Effect = EventCardEffect.Type


static func holds_treasure(card: int) -> bool:
	for opt in C.card(card).asset.options:
		for e in opt.success_effects + opt.fail_effects:
			if e.type == Effect.TREASURE:
				return true
	return false


static func tokens(card: int) -> Array:
	var found := []
	for opt in C.card(card).asset.options:
		for e in opt.success_effects + opt.fail_effects:
			if e.type == Effect.TOKEN and e.target not in found:
				found.append(e.target)
			if e.type == Effect.SPECIAL and e.target == "meeting":
				found.append("叛乱")
	return found


static func options(g, out: Array, id: int) -> void:
	var p = g.players[id]
	var hint: String = C.ROLES[C.role_id(p.role)].skill
	match p.role:
		"盗宝者":
			if p.plane == C.BASE or g.piles[p.plane].is_empty():
				return
			for other in g.order:
				if other != id and g.players[other].plane == p.plane:
					return
			g.Actions.add(g, out, ["技能","寻找宝物事件"], "deck_skill", ["hunt"], [g.MAIN], hint)
		"钟表匠":
			for deck in g.Decks.PLANES:
				if g.Decks.drawable(g, deck):
					g.Actions.add(g, out, ["技能","弃置牌顶",C.PLANES[deck]], "deck_skill", ["mill",deck], [g.SUB], hint)
					for c in g.shelf:
						if C.title(c) == "迟刻怀表":
							var path := ["技能","弃置商店的" + g.Actions.card_label(c), C.PLANES[deck]]
							g.Actions.add(g, out, path, "deck_skill", ["watch",deck,c], [g.SUB], hint)
		"窥视者":
			for deck in g.face_up:
				var card: int = g.face_up[deck]
				for token in tokens(card):
					if not g.has_token(id, token):
						var path := ["技能",C.PLANES[deck] + " · " + C.title(card),"获得" + token]
						g.Actions.add(g, out, path, "deck_skill", ["token",card,token], [g.SUB], hint)


static func use(g, id: int, args: Array) -> void:
	match args[0]:
		"hunt":
			var deck: int = g.players[id].plane
			# 此技能查找时绝不洗回刚刚跳过的牌。
			while not g.piles[deck].is_empty():
				var card: int = g.draw(deck,false)
				if holds_treasure(card):
					await g.resolve(id,card)
					g.discard(card, "done")
					return
				g.say("盗宝者跳过「%s」" % C.title(card))
				g.discard(card)
			g.say("本次没有找到宝物事件")
		"mill":
			g.Decks.mill(g,args[1],1)
		"watch":
			await g.Market.remove_stock(g,id,args[2])
			g.Decks.mill(g,args[1],2)
		"token":
			g.journal.begin(g, "token", args[1], id, "窥视者使用明牌")
			g.give_token(id,args[2])
			g.journal.finish(g)


static func start(g, id: int) -> void:
	var p = g.players[id]
	if p.role != "窥视者" or g.resting(id):
		return
	if await g.ask(id, "窥视者", [g.option("翻开三副探索牌堆的牌顶", true), g.option("跳过", false)],
			"回合结束时，仍在原位的这些明牌会被弃置。"):
		var revealed := {}
		for deck in g.Decks.PLANES:
			var card: int = g.Decks.reveal(g, deck)
			if card > 0:
				revealed[deck] = card
		p.used.revealed = revealed


static func end(g, id: int) -> void:
	var revealed: Dictionary = g.players[id].used.get("revealed", {})
	for deck in revealed:
		if g.face_up.get(deck) == revealed[deck]:
			g.Decks.mill(g, deck, 1)


static func redraw(g, id: int, deck: int, card: int) -> int:
	var p = g.players[id]
	if p.role == "预言家" and not p.used.has(p.role):
		var replace = await g.ask(id, "预言家 · " + C.title(card), [
			g.card_option("结算本事件", false, "draw", "resolve", card),
			g.card_option("弃置并重抽", true, "draw", "redraw", card)])
		if replace and not g.finished:
			p.used[p.role] = true
			g.discard(card)
			g.say("预言家弃置「%s」并重抽" % C.title(card))
			return g.draw(deck)
	return card


static func reset(g, id: int, deck: int) -> void:
	var p = g.players[id]
	var original: Array = g.discards[deck].duplicate()
	g.recycle(deck)
	if p.role == "黑客" and not p.used.has(p.role) and original:
		var opts := [g.option("跳过本次结算", -1)]
		for c in original:
			opts.append(g.card_option(g.Actions.card_label(c), c, "recycled", "resolve", c))
		var chosen: int = await g.ask(id, "黑客 · 结算一张刚洗回的牌", opts)
		if chosen > 0 and not g.finished:
			p.used[p.role] = true
			await g.resolve(id,chosen)


static func repeat(g, id: int, card: int) -> void:
	var p = g.players[id]
	if p.role != "轮回者" or p.used.has(p.role) or g.finished:
		return
	await g.settle()
	if g.resting(id):
		return
	var prices := []
	if g.main > 0:
		prices.append([g.MAIN,-1])
	if g.sub > 0:
		if g.enabled("紧凑时刻表") and not p.used.has("紧凑时刻表"):
			prices.append([g.SUBSTITUTE,-1])
		for kind in C.BASIC:
			if p.wallet[kind] > 0:
				prices.append([g.SUB,kind])
	if prices.is_empty():
		return
	var opts := [g.option("不再结算", [])]
	for price in prices:
		var cost: String = price[0]
		if price[1] >= 0:
			cost += " + 1 " + C.RESOURCES[price[1]]
		for stat in [0,1,2,-1]:
			var boost: String = C.STATS[stat] + "检定 +2" if stat >= 0 else "不提高检定值"
			opts.append(g.option([cost,boost], price + [stat]))
	var again: Array = await g.ask(id, "轮回者 · 再结算 " + C.title(card), opts, C.description(card))
	if again and not g.finished:
		p.used[p.role] = true
		g.spend(again[0])
		if again[1] >= 0:
			g.resource(id,again[1],-1)
		await g.resolve(id,card,again[2])
