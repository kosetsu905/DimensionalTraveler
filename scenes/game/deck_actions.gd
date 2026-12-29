extends RefCounted

const C = preload("res://deck/catalog.gd")
const PLANES := [C.WILD, C.TECH, C.MYST]


static func drawable(g, deck: int) -> bool:
	return deck in PLANES and (not g.piles[deck].is_empty() or not g.discards[deck].is_empty())


static func options(g, out: Array, id: int, card: int) -> void:
	var name_ := C.title(card)
	var label: String = g.Actions.card_label(card)
	var path := ["使用道具", label]
	var hint := C.description(card)
	var plane: int = g.players[id].plane
	match name_:
		"分支预测机":
			if drawable(g, plane):
				g.Actions.add(g, out, path, "deck", [card,plane], [g.MAIN], hint)
		"重置U盘", "迟刻怀表":
			for deck in PLANES:
				if (name_ == "重置U盘" and g.discards[deck]) or (name_ == "迟刻怀表" and drawable(g, deck)):
					g.Actions.add(g, out, path + [C.PLANES[deck]], "deck", [card,deck], [g.SUB], hint)
		"回溯立方":
			if plane != C.BASE:
				for item in g.discards[plane]:
					g.Actions.add(g, out, path + [g.Actions.card_label(item)], "deck", [card,item],
						[g.MAIN], C.description(item))
		"穿梭加速机":
			if drawable(g, plane):
				retain_options(g, out, id, path, [card,plane,"explore"], g.SUB)
		"万花筒":
			for deck in PLANES:
				if g.face_up.has(deck):
					var route := path + ["结算明牌", C.PLANES[deck] + " · " + C.title(g.face_up[deck])]
					retain_options(g, out, id, route, [card,deck,"resolve"], g.MAIN)
				elif drawable(g, deck):
					retain_options(g, out, id, path + ["翻开牌顶", C.PLANES[deck]], [card,deck,"reveal"], g.SUB)


# 只在确认使用后支付保留费用。牌的使用记录跟随实体副本。
static func retain_options(g, out: Array, id: int, path: Array, args: Array, cost: String) -> void:
	var card: int = args[0]
	var can_keep: bool = not g.flags.get(card, {}).get("retained", false)
	var keep := []
	if can_keep:
		for kind in C.BASIC:
			if g.players[id].wallet[kind] > 0:
				keep.append(kind)
	var hint := C.description(card)
	g.Actions.add(g, out, path + (["使用后弃置"] if keep else []), "deck", args + [-1], [cost], hint)
	for kind in keep:
		g.Actions.add(g, out, path + ["付 1 %s 保留" % C.RESOURCES[kind]], "deck", args + [kind], [cost], hint)


static func use(g, id: int, args: Array) -> void:
	var card: int = args[0]
	var param: int = args[1]
	var name_ := C.title(card)
	if args.size() == 4 and args[3] >= 0:
		g.resource(id, args[3], -1)
		g.flags[card] = {"retained": true}
		g.say("%s 本次保留「%s」" % [g.players[id].name, name_])
	elif name_ != "重置U盘" or g.players[id].role != "黑客":
		await g.drop(id, card)
	match name_:
		"分支预测机":
			await predict(g, id, param)
		"重置U盘":
			await g.DeckSkills.reset(g,id,param)
		"迟刻怀表":
			mill(g, param, 2)
		"回溯立方":
			await g.resolve(id, param)
		"穿梭加速机":
			await g.explore(id)
		"万花筒":
			if args[2] == "resolve":
				var target: int = g.face_up[param]
				await g.resolve(id, target)
				if g.face_up.get(param) == target and not g.finished:
					await keep_top(g, id, param)
			elif reveal(g, param) > 0:
				await keep_top(g, id, param)


static func predict(g, id: int, deck: int) -> void:
	var cards := []
	var opts := []
	for n in 3:
		var card: int = g.draw(deck)
		if card < 0:
			break
		cards.append(card)
		opts.append(g.card_option(g.Actions.card_label(card), card, "draw", "resolve", card))
	if cards.is_empty():
		return
	var chosen: int = await g.ask(id, "分支预测机", opts, "结算其中一张，其余弃置。")
	for c in cards:
		if c != chosen:
			g.discard(c)
	if not g.finished:
		await g.resolve(id, chosen)
	g.discard(chosen, "done")


static func mill(g, deck: int, count: int) -> void:
	var pending := []
	for i in count:
		var card: int = g.draw(deck)
		if card <= 0:
			break
		pending.append(card)
	for card in pending:
		g.say("弃置%s · %s" % [C.DECKS[deck], C.title(card)])
		g.discard(card)


static func reveal(g, deck: int) -> int:
	if g.piles[deck].is_empty():
		g.recycle(deck)
	if g.piles[deck].is_empty():
		return -1
	var card: int = g.piles[deck].back()
	g.face_up[deck] = card
	g.journal.fact(g, "reveal", card, g.turn, "公开牌顶")
	g.say("公开%s牌顶 · %s" % [C.DECKS[deck], C.title(card)])
	return card


static func keep_top(g, id: int, deck: int) -> void:
	var card: int = g.face_up[deck]
	var options := [g.card_option("保留明牌", false, "face", "keep", card), g.card_option("弃置此牌", true, "face", "discard", card)]
	if await g.ask(id, C.title(card), options):
		mill(g, deck, 1)
