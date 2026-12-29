class_name BaseEventState
extends RefCounted

const C = preload("res://deck/catalog.gd")
const Effect = BaseEventStats.Effect


static func reveal(g) -> void:
	var card: int = g.draw(C.BASE)
	if card < 0:
		g.say("休息牌堆已抽空")
		return
	await activate(g, card, true)


static func activate(g, card: int, _revealed: bool) -> void:
	var event: BaseEventStats = C.card(card).asset
	g.say("基地事件 · " + event.name)
	match event.effect:
		Effect.BONUS:
			for id in g.order:
				g.resource(id, C.MONEY, event.amount)
			g.discard(card)
		_:
			g.active.append(card)


static func amount(cards: Array, effect: int, fallback := 0) -> int:
	for card in cards:
		var event: BaseEventStats = C.card(card).asset
		if event.effect == effect:
			return event.amount
	return fallback


static func recover_at_base(g, id: int) -> void:
	var recovery := amount(g.active, Effect.AROMA)
	if recovery:
		g.say("放松香氛 · " + g.players[id].name)
		for stat in 3:
			g.adjust(id, stat, recovery)
