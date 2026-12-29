extends "res://tests/link.gd"

# 完整牌序、座次与动作均由种子决定。选择动作使用独立的随机数源，不影响房主掷骰。
const FIRST := 4891
const MATCHES := 144
const LINKED := 8
var picker := RandomNumberGenerator.new()
var steps := 0
var early := 0
var used_roles := {}
var labels := {}
var total_cards := []
var current_seed := 0
var trades := 0


func run() -> void:
	for deck in C.DECKS.size():
		total_cards.append_array(C.cards_in(deck))
	total_cards.sort()
	assert(total_cards.size() == 178)
	var count := MATCHES
	var first := FIRST
	var peers_count := LINKED
	for arg in OS.get_cmdline_user_args():
		if arg == "--host-only":
			peers_count = 0
		if arg.begins_with("--matches="):
			count = int(arg.get_slice("=", 1))
		if arg.begins_with("--first="):
			first = int(arg.get_slice("=", 1))
	for offset in count:
		current_seed = first + offset
		var linked := offset < peers_count
		await simulate(linked)
		if offset % 250 == 249:
			print("Verified through seed ", current_seed)
		if offset % 50 == 49:
			await get_tree().process_frame
	assert(failures == 0)
	if count >= MATCHES:
		assert(used_roles.size() == 24 and trades > 0)
		assert(labels.has("explore") and labels.has("buy") and labels.has("interact"))
	print("Matches %d games (%d full, %d trophies), %d decisions, %d trades offered, %d roles, %d linked games, %d peer checks OK" % [
		count, count-early, early, steps, trades, used_roles.size(), mini(peers_count,count), checks])
	get_tree().quit()


func simulate(linked: bool) -> void:
	picker.seed = current_seed * 37
	var members := []
	var chosen := {}
	var pool := C.roles()
	for i in 3 + current_seed % 2:
		var who: int = [A,B,D,E][i]
		members.append({"id": who, "name": ["甲","乙","丙","丁"][i]})
		chosen[who] = pool.pop_at(picker.randi_range(0, pool.size()-1))
		used_roles[chosen[who]] = true
	var g = Session.new()
	assert(g.setup(members, chosen, current_seed))
	var order: Array = g.order.duplicate()
	var last := 21
	for id in order:
		assert(g.initiative[id] < last)
		last = g.initiative[id]
	if linked:
		open(g)
	else:
		g.play()
	while not g.finished:
		var rev: int = g.revision
		assert(rev <= 500 and g.actor in g.players, str([current_seed, rev, g.prompt]))
		assert(g.round_no in range(1,7) and g.order == order)
		assert(g.main >= 0 and g.sub >= 0)
		if g.mode == "turn":
			assert(g.actor == g.turn and g.actor == order[g.seat] and not g.resting(g.actor))
			check_table(g)
		var index := choose_index(g)
		var choice: Dictionary = g.choices[index]
		var payload := {}
		if g.mode == "turn":
			labels[choice.value.kind] = true
			if choice.value.kind == "trade":
				trades += 1
				payload = {"give":{"wallet":[1,0,0,0,0,0,0], "items":[]},
					"want":{"wallet":[0,0,0,0,0,0,0], "items":[]}}
		if linked:
			if payload:
				for key in choice.path:
					press(g.actor,key)
				var panel = games[g.actor].trade
				panel.give.numbers[0].value = 1
				assert(not panel.confirm.disabled)
				panel.confirm.pressed.emit()
				sync()
			else:
				click(g.actor,choice.path)
			if rev % 8 == 0:
				await get_tree().process_frame
		else:
			assert(g.submit(g.actor, rev, index, payload))
		steps += 1
		assert(g.revision == rev + 1, str([current_seed, g.prompt, rev, choice]))
	assert(g.mode == "end" and g.actor == 0 and g.forms.is_empty() and g.events.is_empty())
	var trophy: bool = g.end_reason == "trophy"
	assert(g.journal.current() == 0 and g.journal.entries.values().all(func(e): return e.status != "pending"))
	verify_public_records(g)
	if trophy:
		assert(g.round_no >= 4)
		early += 1
	else:
		assert(g.round_no == 6 and g.turns.values().min() == 6 and g.turns.values().max() == 6)
	check_table(g)
	var scores := {}
	for id in order:
		scores[id] = expected_score(g.players[id])
	assert(g.scores == scores and g.winners == order.filter(func(id): return scores[id] == scores.values().max()))
	if linked:
		close_all()
		await get_tree().process_frame
	else:
		g.free()


func verify_public_records(g) -> void:
	var discarded := {}
	var gained := {}
	for entry in g.journal.entries.values():
		assert(entry.round <= entry.end_round and entry.end_round <= g.round_no)
		if entry.card != -1:
			assert(C.valid(entry.card), str([current_seed,entry]))
		if entry.has("discard_round"):
			discarded[entry.card] = true
		if entry.kind == "gain":
			gained[entry.card] = true
		if entry.parent:
			assert(entry.parent < entry.id and {"type":"child","id":entry.id} in g.journal.entries[entry.parent].steps)
		for delta in entry.changes:
			assert(delta.from != delta.to and g.players.has(delta.who))
	for pile in g.discards.values():
		for c in pile:
			assert(discarded.has(c), str([current_seed,c]))
	for p in g.players.values():
		for c in p.bag:
			assert(gained.has(c))


func choose_index(g) -> int:
	var leaves := {}
	var parents := {}
	var best := -1
	var high := -1.0
	for i in g.choices.size():
		var o: Dictionary = g.choices[i]
		assert(o.path and not leaves.has(o.path) and not parents.has(o.path), str([current_seed,g.prompt,o.path]))
		leaves[o.path] = true
		for depth in range(1, o.path.size()):
			var branch: Array = o.path.slice(0, depth)
			assert(not leaves.has(branch), str([current_seed, g.prompt, branch]))
			parents[branch] = true
		if not o.enabled:
			continue
		var weight := 1.0
		if g.mode == "turn":
			var value: Dictionary = o.value
			var p: Dictionary = g.players[g.turn]
			match value.kind:
				"end":
					weight = 0.0
				"trade":
					if p.wallet[0] < 1 or picker.randf() > 0.07:
						continue
				"explore":
					weight = 5.0
				"travel":
					weight = 1.8 if p.plane == C.BASE else 0.8
				"rest":
					if p.stats[value.arg] == p.limits[value.arg]:
						continue
				"charge":
					weight = 1.6
				"buy":
					weight = 1.3
				_:
					weight = 1.8
			if value.get("cost") == g.MAIN and value.kind != "explore":
				weight *= 0.6
		var rate := weight * picker.randf()
		if rate > high:
			high = rate
			best = i
	assert(best >= 0, str([current_seed, g.prompt]))
	return best


func check_table(g) -> void:
	var cards: Array = g.active + g.shelf + g.traps.keys()
	for deck in C.DECKS.size():
		cards.append_array(g.piles[deck])
		cards.append_array(g.discards[deck])
		if g.face_up.has(deck):
			assert(not g.piles[deck].is_empty() and g.face_up[deck] == g.piles[deck].back())
	for p in g.players.values():
		cards.append_array(p.bag)
		assert(p.wallet.min() >= 0)
		for token in p.tokens:
			assert(token == "电池" or p.tokens.count(token) == 1)
		for stat in 3:
			assert(p.stats[stat] <= p.limits[stat])
			assert(g.finished or p.stats[stat] > 0, str([current_seed, g.revision, p.id, stat]))
		if g.resting(p.id):
			assert(p.plane == C.BASE)
	cards.sort()
	assert(cards == total_cards, str([current_seed, g.revision, "牌的去向不唯一"]))


# 用规则书给出的单件分数和组合增量独立复算，不调用正式计分函数。
func expected_score(p: Dictionary) -> int:
	var r: Array = p.wallet
	var sets := mini(r[3] / 2, r[4])
	var value: int = r[0] / 10 + 5*r[1] + 30*r[2] + 3*r[3] + 5*r[4] + 9*sets + r[5]*(1+r[6])
	for card in p.bag:
		match C.title(card):
			"安卓之心": value += 80 + 2*(r[3] - 2*sets)
			"易碎星星", "旅人的记忆": value += 300
			"七色水晶": value += 120
			"魔法宝石": value += 40
			"生长的结晶": value += 10
			_:
				if C.card(card).deck == C.TREASURE:
					value += 80
				elif C.card(card).deck == C.COLLECTION:
					value += 50
	return value
