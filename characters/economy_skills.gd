extends RefCounted

const C = preload("res://deck/catalog.gd")


static func start(g, id: int) -> void:
	if g.players[id].role == "徒步者":
		g.adjust(id, 0, 1)


static func options(g, out: Array, id: int) -> void:
	var p = g.players[id]
	if not g.sub:
		return
	var hint: String = C.ROLES[C.role_id(p.role)].skill
	match p.role:
		"贵族小姐":
			for card in g.shelf:
				var path := ["技能", "弃置 " + g.Actions.card_label(card)]
				if p.plane == C.BASE:
					for price in C.quotes(card, g.enabled("清仓大甩卖")):
						g.Actions.add(g, out, path + ["取得 " + C.price_text(price)], "skill", ["return",card,price], [g.SUB], hint)
				var caption := "不取补偿" if p.plane == C.BASE else "在外无补偿"
				g.Actions.add(g, out, path + [caption], "skill", ["return",card,[]], [g.SUB], C.description(card))
		"徒步者":
			if not p.used.has(p.role):
				g.Actions.add(g, out, ["技能","体能 +1d2"], "skill", ["hike"], [g.SUB], hint)
		"商人":
			for kind in C.BASIC:
				var name_: String = C.RESOURCES[kind]
				if p.wallet[kind] >= 1:
					g.Actions.add(g, out, ["技能","1 %s 换 6 通货" % name_], "skill", ["sell",kind], [g.SUB], hint)
				if p.wallet[0] >= 6:
					g.Actions.add(g, out, ["技能","6 通货换 1 " + name_], "skill", ["convert",kind], [g.SUB], hint)
		"猎人":
			if p.plane == C.WILD:
				g.Actions.add(g, out, ["技能","体能 +1d2"], "skill", ["heal"], [g.SUB], hint)
				g.Actions.add(g, out, ["技能","体能 -1，原石 +1"], "skill", ["hunt"], [g.SUB], hint)
		"拾荒者":
			if not p.used.has(p.role):
				for card in g.discards[C.SHOP]:
					g.Actions.add(g, out, ["技能", "回收 " + g.Actions.card_label(card)], "skill",
						["salvage",card], [g.SUB], C.description(card))
		"炼金术士":
			if not p.used.has(p.role) and not g.piles[C.SHOP].is_empty():
				for card in g.Market.tools(g, id):
					g.Actions.add(g, out, ["技能","分解 " + g.Actions.card_label(card)], "skill",
						["alchemy",card], [g.SUB], hint)
		"机械猫娘":
			if p.plane != C.BASE:
				g.Actions.purchase_options(g, out, id, [g.SUB])


static func use(g, id: int, args: Array) -> void:
	var p = g.players[id]
	g.say("%s 使用%s的技能" % [p.name,p.role])
	match args[0]:
		"return":
			await g.Market.remove_stock(g, id, args[1])
			if p.plane == C.BASE:
				if args[2] and g.enabled("清仓大甩卖") and args[2] not in C.quotes(args[1], false):
					g.journal.passive(g, g.find_card(g.active,"清仓大甩卖"), id, "按折扣补偿 " + C.price_text(args[2]))
				for kind in args[2].size():
					g.resource(id,kind,args[2][kind])
		"hike", "heal":
			if args[0] == "hike":
				p.used[p.role] = true
			g.adjust(id,0,g.roll(1,2))
		"sell":
			g.resource(id,args[1],-1)
			g.resource(id,0,6)
		"convert":
			g.resource(id,0,-6)
			g.resource(id,args[1],1)
		"hunt":
			await g.hurt(id,0,1)
			g.resource(id,1,1)
		"salvage":
			p.used[p.role] = true
			g.discards[C.SHOP].erase(args[1])
			await g.gain(id,args[1])
		"alchemy":
			p.used[p.role] = true
			await g.drop(id,args[1])
			for i in g.roll(1,2):
				await g.reward(id,C.SHOP)
		_:
			assert(false, "未知角色技能")
