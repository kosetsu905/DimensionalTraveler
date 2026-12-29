extends RefCounted

const C = preload("res://deck/catalog.gd")
const Inventory = preload("res://scenes/game/inventory.gd")


static func reachable(g, a: int, b: int) -> bool:
	if a == b or not g.players.has(a) or not g.players.has(b):
		return false
	return g.enabled("物流网络优化") or (g.players[a].plane == C.BASE and g.players[b].plane == C.BASE)


static func tradable(card: int) -> bool:
	return C.valid(card) and C.card(card).deck in [C.SHOP, C.TREASURE]


static func loan_cash(side: Dictionary) -> int:
	return 25 * side.items.filter(func(c): return C.title(c) == "高利贷款单").size()


static func valid_side(p: Dictionary, side) -> bool:
	if not side is Dictionary or side.size() != 2 or not side.get("wallet") is Array or not side.get("items") is Array:
		return false
	if not C.afford(p.wallet, side.wallet) or side.items.size() > p.bag.size():
		return false
	var seen := {}
	for card in side.items:
		if not card is int or seen.has(card) or card not in p.bag or not tradable(card):
			return false
		seen[card] = true
	return p.wallet[0] - side.wallet[0] >= loan_cash(side)


static func valid(a: Dictionary, b: Dictionary, proposal: Dictionary) -> bool:
	if proposal.size() != 2 or not valid_side(a, proposal.get("give")) or not valid_side(b, proposal.get("want")):
		return false
	return proposal.give.items.size() > 0 or proposal.want.items.size() > 0 or proposal.give.wallet != proposal.want.wallet


static func description(side: Dictionary) -> String:
	var words := []
	if side.wallet.max() > 0:
		words.append(C.price_text(side.wallet))
	for card in side.items:
		words.append(C.title(card))
	if loan_cash(side):
		words.append("随单转移 %d 通货" % loan_cash(side))
	return "、".join(words) if words else "无"


static func propose(g, sender: int, move: Dictionary) -> void:
	var target: int = move.arg
	var a = g.players[sender]
	var b = g.players[target]
	var offer: Dictionary = move.offer
	var summary := "%s 交出　%s\n%s 交出　%s" % [b.name, description(offer.want), a.name, description(offer.give)]
	var approved = await g.ask(target, "%s 提议交易" % a.name, [
		g.option("接受交易", true), g.option("拒绝交易", false)], summary, "trade")
	if g.finished:
		return
	if not approved:
		g.journal.entries[g.journal.current()].result = b.name + " 拒绝，未消耗动作"
		g.say("%s 拒绝交易，未消耗动作" % b.name)
		return
	# 所有人同意后重新验证双方的持有情况。休整者也可接受交易。
	if not reachable(g, sender, target) or not valid(a, b, offer):
		g.journal.entries[g.journal.current()].result = "条件变化，已取消"
		g.say("交易条件已变化，本次交易取消")
		return
	g.spend(move.cost)
	g.say("%s 使用%s与 %s 交易" % [a.name, move.cost, b.name])
	g.say("%s 交出 %s，%s 交出 %s" % [a.name, description(offer.give), b.name, description(offer.want)])
	# 两边先解除持有再获得，整笔交易完成后才会检查倒下。
	if a.plane != C.BASE or b.plane != C.BASE:
		g.journal.passive(g, g.find_card(g.active,"物流网络优化"), sender, "异地交易")
	for transfer in [[sender,target,offer.give],[target,sender,offer.want]]:
		for card in transfer[2].items:
			var title: String = "交给 " + g.players[transfer[1]].name
			if C.title(card) == "高利贷款单":
				title += "，随单转移 25 通货"
			g.journal.begin(g, "transfer", card, transfer[0], title)
			Inventory.take(g, transfer[0], card)
			g.journal.finish(g)
	for kind in C.RESOURCES.size():
		var delta: int = offer.want.wallet[kind] - offer.give.wallet[kind]
		if kind == C.MONEY:
			delta += loan_cash(offer.want) - loan_cash(offer.give)
		g.resource(sender, kind, delta)
		g.resource(target, kind, -delta)
	# 奖杯的选择要等其余物品和加成都转移完，提前计分也能包含整笔交易。
	var trophy_owner := 0
	var trophy := 0
	for transfer in [[sender,target,offer.give],[target,sender,offer.want]]:
		for card in transfer[2].items:
			if C.title(card) == "胜利者奖杯":
				trophy_owner = transfer[1]
				trophy = card
			else:
				await g.gain(transfer[1], card, true)
	for transfer in [[sender,offer.give],[target,offer.want]]:
		for card in transfer[1].items:
			if Inventory.EQUIPMENT.has(C.title(card)):
				await Inventory.loss(g, transfer[0], Inventory.EQUIPMENT[C.title(card)])
	if trophy_owner:
		await g.gain(trophy_owner, trophy, true)
