class_name BaseEventState
extends RefCounted

const C = preload("res://deck/catalog.gd")
const Effect = BaseEventStats.Effect
const SOURCES := {"sail":"大航海时代", "shuttle":"穿梭机普及化", "emergency":"紧急传送"}


static func reveal(g) -> void:
	var card: int = g.draw(C.BASE)
	if card < 0:
		g.say("休息牌堆已抽空")
		return
	await activate(g, card, true)


static func activate(g, card: int, revealed: bool) -> void:
	var record: int = g.journal.begin(g, "base", card, g.turn, "翻开生效" if revealed else "关键选票")
	g.journal.entries[record].revealed = revealed
	var event: BaseEventStats = C.card(card).asset
	g.say("基地事件 · " + event.name)
	match event.effect:
		Effect.BONUS:
			for id in g.order:
				g.resource(id, C.MONEY, event.amount)
			g.discard(card)
		Effect.TREASURE_BOX, Effect.GIVEAWAY:
			g.discard(card)
			if event.effect == Effect.TREASURE_BOX and not revealed:
				g.say("本次未从休息牌堆揭示，宝物盲盒不发奖")
				g.journal.finish(g, "no_reward")
				return
			for id in g.order:
				if g.finished:
					break
				await g.reward(id, C.TREASURE if event.effect == Effect.TREASURE_BOX else C.SHOP)
		_:
			g.active.append(card)
			if event.effect == Effect.EXPANSION:
				g.refill()
			elif event.effect == Effect.LEISURE and g.turn and not g.players[g.turn].used.has("休闲时光"):
				g.sub += event.amount
				g.players[g.turn].used["休闲时光"] = true
	g.journal.finish(g)


static func amount(cards: Array, effect: int, fallback := 0) -> int:
	for card in cards:
		var event: BaseEventStats = C.card(card).asset
		if event.effect == effect:
			return event.amount
	return fallback


static func recover_at_base(g, id: int) -> void:
	var recovery := amount(g.active, Effect.AROMA)
	if recovery:
		g.journal.begin(g, "passive", g.find_card(g.active,"放松香氛"), id, "基地恢复")
		g.say("放松香氛 · " + g.players[id].name)
		for stat in 3:
			g.adjust(id, stat, recovery)
		g.journal.finish(g)


static func remove(g, card: int) -> void:
	assert(card in g.active)
	g.journal.begin(g, "discard", card, g.turn, "离开生效区")
	g.active.erase(card)
	g.discard(card)
	g.say("基地事件结束 · " + C.title(card))
	# 上限下降时现有货物保留，下一次补货才检查新上限。
	if C.title(card) == "休闲时光" and g.turn and g.sub > 0:
		g.sub -= 1
		g.players[g.turn].used.erase("休闲时光")
	g.journal.finish(g)


static func vote(g, id: int, selected: int) -> void:
	remove(g, selected)
	var opts := []
	for card in g.discards[C.BASE]:
		opts.append(g.card_option(g.Actions.card_label(card), card, "discard", "activate", card))
	var chosen: int = await g.ask(id, "关键选票", opts, "重新生效一张基地事件。刚弃置的牌也可选。")
	if not g.finished:
		g.discards[C.BASE].erase(chosen)
		await activate(g, chosen, false)


static func election(g, id: int) -> void:
	if g.active.is_empty():
		g.say("当前没有可替换的基地事件")
		return
	var options := [g.option("保留现状", -1)]
	for c in g.active:
		options.append(g.card_option("弃置 " + C.title(c), c, "active", "discard", c))
	var card: int = await g.ask(id, "基地选举", options, "可替换一张生效中的基地事件。")
	if card > 0 and not g.finished:
		remove(g, card)
		await reveal(g)


static func message(g, id: int) -> void:
	g.outage = g.round_no
	g.say("本轮剩余时间内，通讯器及额外联络器停用")
	await g.Market.clear_shelf(g, id)
	if g.enabled("灾害追踪系统"):
		g.journal.begin(g, "passive", g.find_card(g.active,"灾害追踪系统"), id)
		g.say("灾害追踪系统 · " + g.players[id].name)
		g.resource(id, C.MONEY, -g.players[id].wallet[0])
		for c in g.Market.tools(g, id):
			await g.drop(id, c)
		g.players[id].tokens.clear()
		await g.travel(id, C.BASE)
		g.journal.finish(g)


static func options(g, out: Array, id: int) -> void:
	var p = g.players[id]
	for item in p.bag:
		if C.title(item) == "关键选票":
			for c in g.active:
				var path := ["使用道具", g.Actions.card_label(item), "弃置 " + C.title(c)]
				g.Actions.add(g, out, path, "vote", [item,c], [g.SUB], C.description(item))
	if p.plane == C.BASE:
		return
	if g.enabled("大航海时代") and not p.used.has("大航海时代"):
		for a in 3:
			for b in range(a, 3):
				var label := "%s -2" % C.STATS[a] if a == b else "%s、%s 各 -1" % [C.STATS[a],C.STATS[b]]
				g.Actions.add(g, out, ["大航海时代", label], "sail", [a,b], [g.FREE], "每回合一次，额外探索")
	if g.enabled("紧急传送") and not p.used.has("紧急传送"):
		for stat in 3:
			g.Actions.add(g, out, ["紧急传送", C.STATS[stat] + " -1"], "emergency", stat, [g.FREE], "直接返航，保留通讯器")
	if g.enabled("穿梭机普及化") and p.wallet[0] >= 8:
		g.Actions.add(g, out, ["穿梭机普及化","付 8 通货探索"], "shuttle", null, [g.SUB], "支付 8 通货进行探索")


static func use(g, id: int, move: Dictionary) -> void:
	var arg = move.arg
	var p = g.players[id]
	match move.kind:
		"vote":
			await g.drop(id, arg[0])
			await vote(g, id, arg[1])
		"emergency":
			p.used["紧急传送"] = true
			await g.hurt(id, arg, 1)
			await g.settle()
			if not g.resting(id):
				await g.travel(id, C.BASE)
		"sail":
			p.used["大航海时代"] = true
			if arg[0] == arg[1]:
				await g.hurt(id, arg[0], 2)
			else:
				for stat in arg:
					await g.hurt(id, stat, 1)
			await g.settle()
			if not g.resting(id):
				await g.explore(id)
		"shuttle":
			g.resource(id, C.MONEY, -8)
			await g.explore(id)
