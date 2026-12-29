extends RefCounted

const C = preload("res://deck/catalog.gd")


static func optional_explore(g, id: int) -> void:
	await g.settle()
	if g.resting(id) or not g.Decks.drawable(g, g.players[id].plane):
		return
	var again = await g.ask(id, "錾纹陶片", [g.option("额外探索", true), g.option("结束本次探索", false)])
	if again and not g.finished:
		await g.explore(id)


static func choose_heal(g, id: int) -> void:
	var options := []
	for stat in 3:
		options.append(g.option(C.STATS[stat] + " +1d6", stat))
	options.append(g.option("不恢复", -1))
	var chosen: int = await g.ask(id, "漆黑的山洞", options)
	if chosen >= 0:
		g.adjust(id, chosen, g.roll(1,6))


static func camp(g, id: int) -> void:
	var kind: int = await g.ask(id, "安全的营地", [
		g.option("原石 +1", 1), g.option("通货 +2d6", 0)])
	g.award(id, kind, 1 if kind == 1 else g.roll(2,6))
