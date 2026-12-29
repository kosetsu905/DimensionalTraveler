extends RefCounted

const C = preload("res://deck/catalog.gd")
const Trade = preload("res://scenes/game/trade.gd")
const MAIN := "主要动作"
const SUB := "次要动作"
const BOTH := [SUB, MAIN]


# 路径的每一级都只影响本地导航。最后一级明确列出动作，哪怕只剩一个选项。
static func add(g, out: Array, path: Array, kind: String, arg = null, costs := BOTH, hint := "", ok := true) -> void:
	var alternatives := costs.duplicate()
	if MAIN in costs and SUB not in costs and g.sub > 0 and g.enabled("紧凑时刻表") and not g.players[g.turn].used.has("紧凑时刻表"):
		alternatives.append(g.SUBSTITUTE)
	for cost in alternatives:
		if (cost == MAIN and g.main == 0) or (cost == SUB and g.sub == 0):
			continue
		out.append(g.option(path + [cost], {"kind": kind, "arg": arg, "cost": cost}, hint, ok))


# 只公开界面需要的字段。目标下标与费用属于房主的这一次选择。
static func public_move(move: Dictionary) -> Dictionary:
	var info := {"action": move.kind, "cost": move.get("cost", "")}
	var arg = move.get("arg")
	match move.kind:
		"trade":
			info.partner = arg
		"buy":
			info.merge({"zone": "shelf", "entity": arg[0], "price": arg[1]})
		"item", "treasure", "tool", "deck", "vote":
			info.zone = "bag"
			info.entity = arg if arg is int else arg[0]
			if move.kind == "vote":
				info.target = arg[1]
			elif move.kind == "treasure" and C.title(arg[0]) == "后悔药":
				info.target = arg[1]
			elif move.kind == "deck" and C.title(arg[0]) == "回溯立方":
				info.target = arg[1]
		"skill":
			if arg[0] in ["return", "salvage", "alchemy"]:
				info.action = arg[0]
				info.zone = {"return":"shelf", "salvage":"discard", "alchemy":"bag"}[arg[0]]
				info.entity = arg[1]
				if arg[0] == "return":
					info.compensation = arg[2]
	return info


static func label(g, id: int) -> String:
	var p = g.players[id]
	return "%s · %s" % [p.name, p.role]


static func card_label(id: int) -> String:
	if C.card(id).copies == 1:
		return C.title(id)
	var ordinal := id % 10 + 1
	if id / 10 == 618:
		ordinal += 2
	return "%s（%d）" % [C.title(id), ordinal]


static func moves(g) -> Array:
	var out := []
	var id: int = g.turn
	var p = g.players[id]
	var base: bool = p.plane == C.BASE
	if base:
		for plane in [C.WILD, C.TECH, C.MYST]:
			add(g, out, ["传送", C.PLANES[plane]], "travel", plane)
		purchase_options(g, out, id)
		for stat in 3:
			add(g, out, ["休息", C.STATS[stat] + " +5"], "rest", stat, BOTH, "恢复至多 5 点，不超过上限")
	else:
		if g.has_token(id, "通讯器") and g.outage != g.round_no:
			add(g, out, ["传送", "返回休息位面"], "travel", C.BASE, BOTH, "消耗通讯器")
		var can_sub: bool = p.role == "潜入者" and not g.has_token(id, "通讯器")
		add(g, out, ["探索"], "explore", null, BOTH if can_sub else [MAIN], "公开并结算当前位面的事件")
	if not g.has_token(id, "通讯器"):
		if base:
			add(g, out, ["充能"], "charge")
		elif p.role == "冒险家":
			add(g, out, ["技能", "异地充能"], "charge")
	for other in g.order:
		if Trade.reachable(g, id, other):
			add(g, out, ["交易", label(g, other)], "trade", other, BOTH, "下一步填写报价。对方同意后才会扣除动作。")
	for card in p.bag:
		item_options(g, out, id, card)
		g.Market.options(g, out, id, card)
		g.Decks.options(g, out, id, card)
		g.Inventory.options(g, out, id, card)
	if g.Explore.Myst.craftable(g,id):
		add(g, out, ["合成旅人的记忆"], "craft", null, BOTH, "弃置旅人之花、旅人之歌和旅人之剑，换取计 300 分的旅人的记忆。")
	g.Interact.options(g,out,id)
	g.DeckSkills.options(g, out, id)
	g.Economy.options(g, out, id)
	g.Base.options(g, out, id)
	out.append(g.option("回合结束", {"kind": "end"}))
	return out


static func purchase_options(g, out: Array, id: int, costs := BOTH) -> void:
	for card in g.shelf:
		var prices := C.quotes(card, g.enabled("清仓大甩卖"))
		for price in prices:
			var path := ["购买", card_label(card)]
			if prices.size() > 1:
				path.append(C.price_text(price))
			var ok := C.afford(g.players[id].wallet, price)
			var hint := "支付 " + C.price_text(price) + "\n" + C.description(card) if ok else C.shortfall(g.players[id].wallet, price)
			add(g, out, path, "buy", [card, price], costs, hint, ok)


static func item_options(g, out: Array, id: int, card: int) -> void:
	var path := ["使用道具", card_label(card)]
	var hint := C.description(card)
	match C.title(card):
		"额外联络器-α", "额外联络器-β", "额外联络器-γ", "额外联络器-ζ":
			if g.players[id].plane != C.BASE and g.outage != g.round_no:
				add(g, out, path, "item", card, BOTH, hint)
		"魔法宝石":
			add(g, out, path, "item", card, [SUB], hint)
		"运动饮料", "十个胡桃", "速溶咖啡", "蓝牛功能饮料":
			add(g, out, path, "item", card, BOTH, hint)


static func apply_move(g, move: Dictionary) -> void:
	var id: int = g.turn
	var p = g.players[id]
	var arg = move.arg
	if move.kind == "trade":
		await Trade.propose(g, id, move)
		return
	g.spend(move.cost)
	say_move(g, id, move)
	match move.kind:
		"travel":
			if arg == C.BASE:
				g.clear_token(id, "通讯器")
			await g.travel(id, arg)
		"rest":
			g.adjust(id, arg, 5)
		"charge":
			g.give_token(id, "通讯器")
		"explore":
			await g.explore(id)
		"buy":
			g.Market.pay(g, id, arg[0], arg[1])
			await g.Market.take_from_shelf(g, id, arg[0])
			if g.enabled("物流网络优化"):
				await g.Market.browse(g, id, 2)
		"vote", "sail", "shuttle", "emergency":
			await g.Base.use(g, id, move)
		"interact":
			await g.Interact.use(g,id,arg)
		"deck_skill":
			await g.DeckSkills.use(g,id,arg)
		"skill":
			await g.Economy.use(g, id, arg)
		"craft":
			await g.Explore.Myst.craft(g,id)
		"treasure":
			await g.Inventory.use(g, id, arg)
		"deck":
			await g.Decks.use(g, id, arg)
		"tool":
			await g.Market.use(g, id, arg)
		"item":
			await g.drop(id, arg)
			var stat := ["运动饮料", "十个胡桃", "速溶咖啡"].find(C.title(arg))
			if stat >= 0:
				g.adjust(id, stat, g.roll(2, 2))
			elif C.title(arg) == "魔法宝石":
				g.resource(id, 5, 10)
			elif C.title(arg) == "蓝牛功能饮料":
				p.used["蓝牛功能饮料"] = p.used.get("蓝牛功能饮料", 0) + 3
				if not p.used.has("drinks"):
					p.used.drinks = []
				p.used.drinks.append(arg)
				g.say("本回合三项检定值 +3")
			else:
				await g.travel(id, C.BASE)
		_:
			assert(false, "未知操作")


static func say_move(g, id: int, move: Dictionary) -> void:
	g.say("%s · %s" % [g.players[id].name, move.cost])
