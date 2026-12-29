extends Node

const C = preload("res://deck/catalog.gd")
const Table = preload("res://scenes/game/table.gd")
const MEMBERS = [{"id": 41, "name": "一"}, {"id": 72, "name": "二"}, {"id": 83, "name": "三"}, {"id": 96, "name": "四"}]


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	var ids := {}
	var events := {}
	var options := 0
	assert(C.roles(18).size() == 24 and C.role_id("绵羊") not in C.roles(18))
	for deck in 7:
		var names := {}
		var group := C.cards_in(deck, 18)
		assert(group.size() == [16, 24, 24, 24, 62, 18, 10][deck])
		var rows := 0
		for id in group:
			var card := C.card(id)
			assert(C.valid(id) and not ids.has(id) and card.deck == deck)
			ids[id] = true
			if not names.has(card.name) and card.has("options"):
				rows += card.options.size()
				if not events.has(card.name):
					options += card.options.size()
					events[card.name] = card.options
				assert(events[card.name] == card.options)
			names[card.name] = names.get(card.name, 0) + 1
			if deck == C.SHOP:
				assert(not C.quotes(id, false).is_empty())
				for price in C.quotes(id, false):
					assert(price.size() == 7 and price.min() >= 0)
		assert(rows == [0, 43, 47, 49, 0, 0, 0][deck])
		assert(names.size() == [13, 18, 18, 18, 28, 15, 10][deck])
		if deck == C.SHOP:
			assert(names["重置U盘"] == 5)
	assert(not C.valid(0) and not C.valid(5472) and not C.valid(-1))
	assert(events.size() == 46 and options == 123 and ids.size() == 178)
	assert(C.quotes(6130, true).size() == 3)
	assert(C.quotes(5980, false).size() == 4)
	assert(C.quotes(5060, true)[0][0] == 7)
	assert(C.quotes(5060, false)[0][0] == 15)
	for seed_value in 20:
		var game := Table.new()
		assert(not game.setup(MEMBERS, {41: 0, 72: 1, 83: 0, 96: 3}, seed_value, 18))
		assert(game.setup(MEMBERS, {41: 0, 72: 1, 83: 2, 96: 3}, seed_value, 18))
		assert(game.shelf.size() == 3 and game.piles[C.SHOP].size() == 59)
		var previous := 21
		for id in game.order:
			assert(game.initiative[id] < previous)
			previous = game.initiative[id]
			var p: Dictionary = game.players[id]
			game.start_actions(id)
			assert(p.stats == p.limits and p.tokens == ["通讯器"] and p.wallet[0] == 10)
			assert(game.main == 2 and game.sub == 3 and p.plane == C.BASE)
			game.give_token(id, "通讯器")
			assert(p.tokens == ["通讯器"])
			p.wallet = [0, 0, 0, 7, 2, 0, 0]
			assert(C.score(p) == 49)
			p.wallet = [0, 0, 0, 0, 0, 10, 4]
			assert(C.score(p) == 50)
		for deck in 7:
			var size_before: int = game.piles[deck].size()
			for i in size_before:
				game.discard(game.draw(deck))
			assert(game.draw(deck, false) == -1)
			assert((game.draw(deck) > 0) == (deck in [1,2,3]))
		game.free()
	print("Catalog 178 cards, 123 options, 24 roles, 20 setups OK")
	get_tree().quit()
