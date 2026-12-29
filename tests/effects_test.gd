extends "res://tests/desk.gd"


func run() -> void:
	all_copies()
	recovery()
	tea(false)
	tea(true)
	heart()
	print("Effects 178 identities, capped recovery, deferred/expired tea, Android chips and points OK")
	get_tree().quit()


func all_copies() -> void:
	var g = desk()
	g.round_no = 2
	var count := 0
	for deck in C.DECKS.size():
		for card in C.cards_in(deck):
			g.shelf.erase(card)
			g.piles[deck].erase(card)
			g.discard(card)
			var records: Array = g.journal.find(card)
			assert(records.size() == 1 and records[0].status == "unused")
			assert(records[0].discard_round == 2 and records[0].changes.is_empty())
			assert(C.description(card).length() > 0)
			count += 1
	assert(count == 178 and g.journal.current() == 0)
	g.free()


func recovery() -> void:
	var g = desk()
	g.round_no = 2
	var card: int = g.find_card(g.piles[C.BASE],"放松香氛")
	g.piles[C.BASE].erase(card)
	g.Base.activate(g,card,true)
	g.players[B].stats[0] -= 1
	g.players[B].stats[1] -= 3
	g.aroma(A)
	g.aroma(B)
	var rows: Array = g.journal.find(card,"passive")
	assert(rows.size() == 2 and rows[0].actor == A and rows[0].changes.is_empty())
	assert(rows[1].actor == B and rows[1].changes.size() == 2)
	assert(rows[1].changes[0].to - rows[1].changes[0].from == 1)
	assert(rows[1].changes[1].to - rows[1].changes[1].from == 2)
	g.free()


func tea(early: bool) -> void:
	var g = desk([0,1,2])
	g.round_no = 4
	g.Market.dispose(g,A,5260,true)
	var origin: Dictionary = g.journal.find(5260,"discard")[0]
	assert(origin.deferred_state == "scheduled" and origin.due_round == 5 and origin.changes.is_empty())
	g.start_actions(B)
	assert(g.journal.find(5260,"passive").is_empty())
	if not early:
		g.round_no = 5
		for id in g.order:
			g.start_actions(id)
		var actual: Array = g.journal.find(5260,"passive")
		assert(actual.size() == 2 and actual[0].actor == B and actual[1].actor == D)
		for row in actual:
			assert(row.round == 5 and row.origin == origin.id)
			assert(row.changes == [{"who":row.actor,"field":"次要动作","from":3,"to":2}])
	else:
		g.end_reason = "trophy"
	g.finish()
	assert(origin.deferred_state == ("expired" if early else "applied"))
	g.free()


func heart() -> void:
	var g = desk()
	g.round_no = 3
	g.start_actions(A)
	give(g,A,6570)
	g.award(A,3,4)
	g.resource(A,4,1)
	assert(g.players[A].wallet[3] == 5 and g.journal.find(6570,"passive")[0].extra == 1)
	var before: Dictionary = g.journal.entries.duplicate(true)
	for i in 3:
		g.view()
		g.Actions.moves(g)
		C.score(g.players[A])
		C.breakdown(g.players[A])
	assert(g.journal.entries == before and g.journal.find(6570,"score").is_empty())
	g.finish()
	g.finish()
	var scores: Array = g.journal.find(6570,"score")
	assert(scores.size() == 1 and scores[0].points == 86)
	assert(g.scores[A] == 1 + 20 + 3 * 5 + 80)
	g.free()
