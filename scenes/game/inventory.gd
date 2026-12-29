extends RefCounted

const C = preload("res://deck/catalog.gd")
const EQUIPMENT := {"高强度外骨骼": 0, "智慧头饰": 1, "坚定项链": 2}


static func stat_bonus(g, id: int, stat: int, delta: int) -> void:
	var p = g.players[id]
	var stats = g.Forms.original(g,id)
	stats.limits[stat] += delta
	g.say("%s　%s上限 %+d" % [p.name, C.STATS[stat], delta])
	if g.forms.has(id):
		stats.stats[stat] = mini(stats.limits[stat], stats.stats[stat]+delta)
	else:
		g.adjust(id, stat, delta)


static func take(g, id: int, card: int) -> void:
	var p = g.players[id]
	assert(card in p.bag)
	p.bag.erase(card)
	g.flags.erase(card)
	var name_ := C.title(card)
	if EQUIPMENT.has(name_):
		stat_bonus(g, id, EQUIPMENT[name_], -3)
	elif name_ == "贤者十字架":
		var stats = g.Forms.original(g,id)
		stats.limits[2] -= 1
		stats.stats[2] = mini(stats.stats[2], stats.limits[2])


static func receive(g, id: int, card: int, transferred := false) -> void:
	var name_ := C.title(card)
	if EQUIPMENT.has(name_):
		stat_bonus(g, id, EQUIPMENT[name_], 3)
	elif name_ == "贤者十字架":
		g.Forms.original(g,id).limits[2] += 1
	elif name_ == "受诅咒的钱袋":
		g.check_purse(id)
	elif name_ == "乐团指挥棒":
		var stat: int = await g.choose_stat(id, name_, [0,1,2], "消耗 -1")
		g.flags[card] = {"stat": stat}
		g.say("%s 使用指挥棒保护%s" % [g.players[id].name, C.STATS[stat]])
	elif name_ == "高利贷款单":
		if not transferred:
			g.resource(id, C.MONEY, 25)
		g.flags[card] = {"due": g.turns[id] + 3}
		g.say("%s 从下个回合起，三个本人回合后需偿还 40 通货" % g.players[id].name)
	elif name_ == "胜利者奖杯":
		await trophy(g, id, card)
	elif name_ == "礼物包装盒":
		await g.drop(id, card)
		await g.Market.free_pick(g, id, name_, 1)


static func start_turn(g, id: int) -> void:
	var p = g.players[id]
	for name_ in ["受诅咒的钱袋", "贤者十字架", "微型刷石机"]:
		var card: int = g.find_card(p.bag, name_)
		if card < 0 or (name_ == "微型刷石机" and p.plane != C.WILD):
			continue
		g.journal.begin(g, "passive", card, id, "回合开始")
		var status := "done"
		match name_:
			"受诅咒的钱袋":
				g.resource(id,C.MONEY,5)
			"贤者十字架":
				g.adjust(id, 2, 1)
			"微型刷石机":
				if await g.ask(id, "微型刷石机", [g.option("原石 +1", true), g.option("跳过", false)]):
					g.resource(id, 1, 1)
				else:
					status = "skipped"
		g.journal.finish(g, status)


static func end_turn(g, id: int) -> void:
	for card in g.players[id].bag.duplicate():
		if C.title(card) == "彩票超级大奖":
			await g.drop(id, card)
		elif C.title(card) == "生长的结晶":
			g.journal.begin(g, "passive", card, id, "回合结束")
			g.say("生长的结晶")
			if g.roll(1, 6) == 6:
				await g.drop(id, card)
				g.resource(id, 2, 1)
			g.journal.finish(g)
		elif C.title(card) == "高利贷款单" and g.flags.get(card, {}).has("due"):
			if g.turns[id] >= g.flags[card].due:
				g.journal.begin(g, "passive", card, id, "到期还款")
				g.flags[card] = {"paid": true}
				g.say("%s 的高利贷款单到期" % g.players[id].name)
				g.resource(id, C.MONEY, -40)
				g.journal.finish(g)


static func trophy(g, id: int, card: int) -> void:
	if g.round_no < 4:
		return
	var choice = await g.ask(id, "胜利者奖杯", [
		g.option("立即结束对局并计分", true),
		g.option("弃置奖杯，重抽宝物", false)], "从第 4 轮起，获得奖杯必须二选一。")
	if g.finished:
		return
	if choice:
		g.say("%s 使用胜利者奖杯提前结束对局" % g.players[id].name)
		g.end_reason = "trophy"
		g.finished = true
	else:
		await g.drop(id, card)
		await g.reward(id, C.TREASURE)


static func loss(g, id: int, stat: int) -> void:
	if stat == 0:
		var star: int = g.find_card(g.players[id].bag, "易碎星星")
		if star > 0:
			await g.drop(id, star)
	elif stat == 2 and g.players[id].stats[2] <= 0:
		var cross: int = g.find_card(g.players[id].bag, "贤者十字架")
		if cross > 0:
			await g.drop(id, cross)
	if stat == 2 and g.has_item(id, "受诅咒的佩刀"):
		g.journal.begin(g, "passive", g.find_card(g.players[id].bag, "受诅咒的佩刀"), id, "失去意志")
		await g.Explore.Myst.saber(g,id)
		g.journal.finish(g)


static func options(g, out: Array, id: int, card: int) -> void:
	var p = g.players[id]
	var path := ["使用宝物", g.Actions.card_label(card)]
	var hint := C.description(card)
	match C.title(card):
		"彗星的拖尾":
			g.Actions.add(g, out, path, "treasure", [card], [g.SUB], hint)
		"后悔药":
			if not g.flags.get(card, {}).get("spent", false):
				for deck in g.Decks.PLANES:
					for c in g.discards[deck]:
						var trail := path + [C.PLANES[deck], g.Actions.card_label(c)]
						g.Actions.add(g, out, trail, "treasure", [card,c], g.Actions.BOTH, C.description(c))
		"任意门":
			for plane in C.PLANES.size():
				if p.plane == plane:
					continue
				for kind in C.BASIC:
					if p.wallet[kind] > 0:
						var to := path + [C.PLANES[plane], "支付 1 " + C.RESOURCES[kind]]
						g.Actions.add(g, out, to, "treasure", [card,plane,kind], g.Actions.BOTH, hint)


static func use(g, id: int, args: Array) -> void:
	var card: int = args[0]
	match C.title(card):
		"彗星的拖尾":
			g.resource(id, 5, 2)
			if g.players[id].plane == C.MYST and g.Decks.drawable(g, C.MYST):
				var use_it = await g.ask(id, "彗星的拖尾", [
					g.option("意志 -2，额外探索", true), g.option("结束本次使用", false)])
				if use_it and not g.finished:
					await g.hurt(id, 2, 2)
					await g.settle()
					if not g.resting(id):
						await g.explore(id)
		"后悔药":
			g.flags[card] = {"spent": true}
			await g.resolve(id, args[1])
		"任意门":
			g.resource(id, args[2], -1)
			await g.travel(id, args[1])


static func refresh_pill(g, id: int) -> void:
	var pill: int = g.find_card(g.players[id].bag, "后悔药")
	if pill > 0 and g.flags.erase(pill):
		g.journal.passive(g, pill, id, "已恢复使用次数")
		g.say("后悔药已恢复使用次数")
