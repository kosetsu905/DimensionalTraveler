extends RefCounted

const C = preload("res://deck/catalog.gd")
const EQUIPMENT := {"高强度外骨骼": 0, "智慧头饰": 1, "坚定项链": 2}


static func stat_bonus(g, id: int, stat: int, delta: int) -> void:
	var p = g.players[id]
	p.limits[stat] += delta
	g.say("%s　%s上限 %+d" % [p.name, C.STATS[stat], delta])
	g.adjust(id, stat, delta)


static func take(g, id: int, card: int) -> void:
	var p = g.players[id]
	assert(card in p.bag)
	p.bag.erase(card)
	g.flags.erase(card)
	var name_ := C.title(card)
	if EQUIPMENT.has(name_):
		stat_bonus(g, id, EQUIPMENT[name_], -3)


static func receive(g, id: int, card: int) -> void:
	var name_ := C.title(card)
	if EQUIPMENT.has(name_):
		stat_bonus(g, id, EQUIPMENT[name_], 3)
	elif name_ == "礼物包装盒":
		await g.drop(id, card)
		await g.Market.free_pick(g, id, name_, 1)


static func start_turn(g, id: int) -> void:
	var p = g.players[id]
	if g.has_item(id, "微型刷石机") and p.plane == C.WILD:
		if await g.ask(id, "微型刷石机", [g.option("原石 +1", true), g.option("跳过", false)]):
			g.resource(id, 1, 1)


static func end_turn(g, id: int) -> void:
	for card in g.players[id].bag.duplicate():
		if C.title(card) == "彩票超级大奖":
			await g.drop(id, card)
		elif C.title(card) == "生长的结晶":
			g.say("生长的结晶")
			if g.roll(1, 6) == 6:
				await g.drop(id, card)
				g.resource(id, 2, 1)
