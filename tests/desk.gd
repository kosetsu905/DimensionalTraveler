extends Node

# 自动化测试在房主桌上驱动同一套选择。只替换座次、牌序和随机种子。
const C = preload("res://deck/catalog.gd")
const Session = preload("res://scenes/game/session.gd")
const A := 101
const B := 202
const D := 303
const E := 404


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	assert(false)


func desk(roles := [0, 1], stage := C.STAGE, seed_value := 5):
	var g = Session.new()
	var people := []
	var chosen := {}
	for i in roles.size():
		var id: int = [A, B, D, E][i]
		people.append({"id": id, "name": ["甲", "乙", "丙", "丁"][i]})
		chosen[id] = roles[i] if roles[i] is int else C.role_id(roles[i])
	assert(g.setup(people, chosen, seed_value, stage))
	g.order = chosen.keys()
	return g


func top(g, deck: int, card: int) -> void:
	g.piles[deck].erase(card)
	g.piles[deck].append(card)


func give(g, who: int, card: int) -> void:
	g.shelf.erase(card)
	g.piles[C.card(card).deck].erase(card)
	g.discards[C.card(card).deck].erase(card)
	g.gain(who, card)


func seed_roll(g, result: int, sides := 10) -> void:
	for i in 5000:
		g.rng.seed = i
		if g.rng.randi_range(1, sides) == result:
			g.rng.seed = i
			return
	assert(false)


func find_move(g, kind: String, arg = null, cost := "") -> int:
	for i in g.choices.size():
		var o = g.choices[i]
		if o.enabled and o.value is Dictionary and o.value.get("kind") == kind:
			if arg == null or (typeof(arg) == typeof(o.value.arg) and arg == o.value.arg):
				if cost.is_empty() or cost == o.value.cost:
					return i
	return -1


func move(g, kind: String, arg = null, cost := "") -> void:
	var index := find_move(g, kind, arg, cost)
	assert(index >= 0, str([kind, arg, cost, g.prompt, g.choices]))
	answer(g, index)


func choose(g, value) -> void:
	for i in g.choices.size():
		var o = g.choices[i]
		if o.enabled and typeof(o.value) == typeof(value) and o.value == value:
			answer(g, i)
			return
	assert(false, str([value, g.prompt, g.choices]))


func answer(g, index := 0, payload := {}) -> void:
	var rev: int = g.revision
	assert(g.submit(g.actor, rev, index, payload), str([g.prompt, index, payload]))


func finish_passes(g) -> void:
	for i in 200:
		if g.finished:
			return
		if g.mode == "turn":
			move(g, "end")
		else:
			answer(g, g.choices.find_custom(func(o): return o.enabled))
	assert(false, "没有正常结束")
