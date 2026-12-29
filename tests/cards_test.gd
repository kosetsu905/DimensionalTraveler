extends "res://tests/link.gd"


func run() -> void:
	var g = desk()
	g.shelf = [4910, 5620, 4960]
	g.players[A].wallet[0] = 8
	for c in g.shelf + [5470,5471,6180,6181,6182]:
		g.piles[C.SHOP].erase(c)
	for deck in C.DECKS.size():
		var card: int = g.piles[deck].pop_back()
		g.discard(card)
	g.discards[C.SHOP] += [5470,5471,6180,6181,6182]
	open(g)
	var v = games[A].state
	assert(not v.has("rng") and not v.has("piles"))
	var blocked := false
	for o in v.choices:
		assert(not o.has("value") and o.has("action"))
		if o.action == "buy" and o.entity == 4910:
			assert(not o.enabled and "通货 ×2" in o.reason and "原石 ×1" in o.reason)
			assert(o.price == [10,1,0,0,0,0,0] and o.zone == "shelf")
			assert(not g.submit(A, v.revision, v.choices.find(o)))
			blocked = true
	assert(blocked)
	var before = g.view()
	for id in [A,B]:
		var game = games[id]
		var page = game.get_node("Item")
		game._on_deck_button_pressed()
		for deck in C.DECKS.size():
			var button = page.cards.get_child(deck).find_children("*", "Button", true, false)[0]
			assert(button.get_meta("deck") == deck and not button.disabled)
			button.pressed.emit()
			assert(page.deck_index == deck and page.cards.get_child_count() == g.discards[deck].size())
			var seen := []
			for panel in page.cards.get_children():
				var card = panel.get_meta("entity")
				assert(card in g.discards[deck] and card not in seen)
				var lines: Array = panel.find_children("*", "Label", true, false).map(func(n): return n.text)
				assert(g.Actions.card_label(card) in lines and C.description(card) in lines)
				if C.card(card).flavor:
					assert(C.card(card).flavor in lines)
				seen.append(card)
			game._back()
			assert(page.visible and page.deck_index < 0)
		page.get_node("BackToGameButton").pressed.emit()
		assert(not page.visible and g.view() == before)
	close_all()
	print("Cards 7 discard piles, public faces, 5 distinct disks and missing costs OK")
	get_tree().quit()
