extends RefCounted

const C = preload("res://deck/catalog.gd")


static func other_planes(g, id: int) -> Array:
	var targets := []
	for other in g.order:
		if g.players[other].plane != g.players[id].plane and not g.resting(other):
			targets.append(g.option(g.Actions.label(g,other) + " · " + C.PLANES[g.players[other].plane], other))
	return targets


static func swap(g, id: int, target: int) -> void:
	var before: int = g.players[id].plane
	await g.travel(id, g.players[target].plane)
	await g.travel(target, before)


static func monitor(g, id: int) -> void:
	var opts := other_planes(g,id)
	var target := -1
	if opts:
		opts.append(g.option("不交换，自身体能 -3", -1))
		target = await g.ask(id, "位面监视器", opts, "与目标互换位面，目标体能 -2。")
	if target < 0:
		await g.hurt(id, 0, 3)
	else:
		await swap(g,id,target)
		await g.hurt(target, 0, 2)


static func wormhole(g, id: int) -> void:
	var plane: int = g.players[id].plane
	var opts := []
	for dest in C.PLANES.size():
		if dest != plane:
			opts.append(g.option("前往" + C.PLANES[dest], dest))
	if g.Decks.drawable(g, plane):
		opts.append(g.option("原地额外探索", -1))
	var target: int = await g.ask(id, "虫洞", opts)
	if target < 0:
		await g.explore(id)
	else:
		await g.travel(id,target)


static func turbulence(g, id: int) -> void:
	var planes: Array = g.Decks.PLANES.duplicate()
	planes.erase(g.players[id].plane)
	var target: int = planes[g.rng.randi_range(0, planes.size() - 1)]
	await g.travel(id, target)
	await g.hurt(id, await g.choose_stat(id, "时空乱流", [0,2], " -1"), 1)


static func home(g) -> void:
	for other in g.order:
		await g.travel(other, C.BASE)


static func smuggle(g, id: int) -> void:
	var card: int = g.draw(C.SHOP)
	if card < 0:
		g.say("商店牌堆已抽空")
		return
	var keep = await g.ask(id, "星际走私者", [
		g.card_option("获得 " + C.title(card), true, "draw", "take", card),
		g.card_option("弃置 " + C.title(card), false, "draw", "discard", card)])
	if keep:
		await g.gain(id,card)
	else:
		await g.Market.dispose(g, id, card, true)


static func meeting(g, id: int) -> void:
	var join = await g.ask(id, "秘密集会", [
		g.option("报警　能源核心 +1、芯片 +3", false), g.option("加入　通货 +4、获得叛乱指示物", true)])
	if join:
		g.award(id, C.MONEY, 4)
		g.give_token(id, "叛乱")
	else:
		g.award(id, 4, 1)
		g.award(id, 3, 3)
