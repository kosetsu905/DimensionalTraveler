extends RefCounted

const C = preload("res://deck/catalog.gd")
const Inventory = preload("res://scenes/game/inventory.gd")


static func tools(g, id: int) -> Array:
	return g.players[id].bag.filter(func(c): return C.card(c).deck == C.SHOP)


static func options(g, out: Array, id: int, card: int) -> void:
	var name_ := C.title(card)
	var path := ["使用道具", g.Actions.card_label(card)]
	var hint := C.description(card)
	var plane: int = g.players[id].plane
	match name_:
		"货物打包袋":
			if not g.shelf.is_empty():
				g.Actions.add(g, out, path, "tool", [card], [g.MAIN], hint)
		"捕兽陷阱":
			for dest in C.PLANES.size():
				g.Actions.add(g, out, path + [C.PLANES[dest]], "tool", [card,dest], g.Actions.BOTH, hint)
		"信号干扰器", "绿色毒气瓶", "怪味红茶", "位面吸引胶囊", "资源虹吸器", "空间口袋":
			for target in g.order:
				var other = g.players[target]
				var same: bool = other.plane == plane
				var route: Array = path + [g.Actions.label(g, target)]
				match name_:
					"信号干扰器":
						if g.has_token(target, "通讯器"):
							g.Actions.add(g, out, route, "tool", [card,target], g.Actions.BOTH, hint)
					"绿色毒气瓶", "怪味红茶":
						if same:
							var costs: Array = [g.SUB] if name_ == "怪味红茶" else g.Actions.BOTH
							g.Actions.add(g, out, route, "tool", [card,target], costs, hint)
					"位面吸引胶囊":
						if not same and not g.resting(target):
							g.Actions.add(g, out, route, "tool", [card,target], [g.SUB], hint)
					"资源虹吸器":
						if plane != C.BASE and other.plane == C.BASE and not g.has_item(target, "储物戒指"):
							for kind in range(1, 7):
								var count := 5 if kind in C.BASIC else 1
								if other.wallet[kind] >= count:
									var label := "%s ×%d" % [C.RESOURCES[kind], count]
									g.Actions.add(g, out, route + [label], "tool", [card,target,kind,count], [g.MAIN], hint)
					"空间口袋":
						if target != id and same and not g.has_item(target, "储物戒指"):
							for item in tools(g, target):
								g.Actions.add(g, out, route + [g.Actions.card_label(item)], "tool",
									[card,target,item], g.Actions.BOTH, C.description(item))


static func use(g, id: int, args: Array) -> void:
	var card: int = args[0]
	var target: int = args[1] if args.size() > 1 else 0
	if C.title(card) == "捕兽陷阱":
		Inventory.take(g, id, card)
		g.traps[card] = target
		g.say("%s 设置了捕兽陷阱" % C.PLANES[target])
		return
	await g.drop(id, card)
	match C.title(card):
		"货物打包袋":
			await free_pick(g, id, "货物打包袋", 2)
		"信号干扰器":
			g.clear_token(target, "通讯器")
		"绿色毒气瓶":
			await g.hurt(target, 0, 3)
			await g.hurt(target, 2, 3)
		"怪味红茶":
			await g.hurt(target, 1, 4)
		"位面吸引胶囊":
			await g.travel(target, g.players[id].plane)
		"资源虹吸器":
			g.resource(target, args[2], -args[3])
			g.resource(id, args[2], args[3])
		"空间口袋":
			g.journal.begin(g, "transfer", args[2], target, "空间口袋转给 " + g.players[id].name)
			Inventory.take(g, target, args[2])
			g.journal.finish(g)
			await g.gain(id, args[2])


static func pay(g, id: int, card: int, price: Array) -> void:
	var sale: int = g.find_card(g.active, "清仓大甩卖")
	if sale > 0 and price not in C.quotes(card, false):
		g.journal.passive(g, sale, id, "折扣购入%s，实付%s" % [C.title(card), C.price_text(price)])
	g.pay(id, price)


static func take_from_shelf(g, id: int, card: int) -> void:
	assert(card in g.shelf)
	g.shelf.erase(card)
	g.refill()
	await g.gain(id, card)


static func free_pick(g, id: int, title: String, limit: int) -> void:
	for i in limit:
		if g.shelf.is_empty() or g.finished:
			return
		var opts := []
		for c in g.shelf:
			opts.append(g.card_option(g.Actions.card_label(c), c, "shelf", "claim", c))
		if i > 0:
			opts.append(g.option("不再领取", -1))
		var choice: int = await g.ask(id, title, opts, "免费获得一件道具", "shelf")
		if choice < 0 or g.finished:
			return
		await take_from_shelf(g, id, choice)


# 只有商店中的牌、或直接从商店牌堆抽出后弃置，才会触发商店专属效果。
static func dispose(g, by: int, card: int, from_store: bool) -> void:
	if from_store:
		g.journal.begin(g, "discard", card, by, "从商店弃置")
	g.discard(card)
	g.say("%s 弃置「%s」" % [g.players[by].name, C.title(card)])
	if C.title(card) == "彩票超级大奖":
		g.resource(by, C.MONEY, g.roll(2, 10))
	if not from_store:
		return
	var status := "done"
	match C.title(card):
		"信号干扰器":
			for id in g.order:
				g.clear_token(id, "通讯器")
		"绿色毒气瓶":
			for id in g.order:
				await g.hurt(id, 0, 1)
				await g.hurt(id, 2, 1)
		"怪味红茶":
			var next: int = g.round_no + 1
			if not g.tea.has(next):
				g.tea[next] = []
			var origin: int = g.journal.current()
			g.tea[next].append({"by":by, "card":card, "origin":origin})
			g.journal.entries[origin].due_round = next
			g.journal.entries[origin].deferred_state = "scheduled"
			g.say("下一轮除弃置者外，每人少 1 个次要动作")
		_:
			if C.title(card) != "彩票超级大奖":
				status = "unused"
	g.journal.finish(g,status)


static func remove_stock(g, by: int, card: int) -> void:
	assert(card in g.shelf)
	g.shelf.erase(card)
	g.refill()
	await dispose(g, by, card, true)


static func clear_shelf(g, by: int, refill := true) -> void:
	var original: Array = g.shelf.duplicate()
	g.shelf.clear()
	for card in original:
		await dispose(g, by, card, true)
	if refill:
		g.refill()


static func trigger_traps(g, id: int, origin: int, destination: int) -> void:
	for card in g.traps.keys():
		var plane: int = g.traps[card]
		if plane == origin or plane == destination:
			g.journal.begin(g, "passive", card, id, "触发陷阱")
			g.traps.erase(card)
			g.discard(card)
			g.say("%s 触发%s的捕兽陷阱" % [g.players[id].name, C.PLANES[plane]])
			await g.hurt(id, 0, 2)
			g.journal.finish(g)


# 普通购买确定第一件后，物流网络优化允许在补货后的货架继续选。
static func browse(g, id: int, limit: int, allow_discard := false) -> void:
	for i in limit:
		if g.shelf.is_empty() or g.finished:
			return
		var opts := []
		for card in g.shelf:
			var label: String = g.Actions.card_label(card)
			for cost in C.quotes(card, g.enabled("清仓大甩卖")):
				if C.afford(g.players[id].wallet, cost):
					opts.append(g.card_option(["购买 " + label, C.price_text(cost)], [card,cost], "shelf", "buy", card, cost))
			if allow_discard:
				opts.append(g.card_option("弃置 " + label, [card,[]], "shelf", "discard", card))
		if opts.is_empty():
			return
		if not allow_discard:
			opts.append(g.option("完成购买", []))
		var title := "位面休息站" if allow_discard else "物流网络优化 · 还可购买 %d 件" % (limit - i)
		var selection: Array = await g.ask(id, title, opts, "购买或弃置一件道具" if allow_discard else "沿用本次动作，可提前完成购买", "shelf")
		if selection.is_empty() or g.finished:
			return
		if selection[1].is_empty():
			await remove_stock(g, id, selection[0])
		else:
			g.journal.begin(g, "buy", selection[0], id, title)
			if not allow_discard:
				g.journal.passive(g, g.find_card(g.active,"物流网络优化"), id, "继续购买 " + C.title(selection[0]))
			pay(g, id, selection[0], selection[1])
			await take_from_shelf(g, id, selection[0])
			g.journal.finish(g)


static func recover(g, id: int) -> void:
	var opts := []
	for card in g.discards[C.SHOP]:
		opts.append(g.card_option(g.Actions.card_label(card), card, "discard", "recover", card))
	if opts.is_empty():
		g.say("道具弃牌堆已空")
		return
	var item: int = await g.ask(id, "从弃牌堆选择道具", opts)
	g.discards[C.SHOP].erase(item)
	await g.gain(id, item)
