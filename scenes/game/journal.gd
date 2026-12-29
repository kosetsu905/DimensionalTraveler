extends RefCounted

# 只保存公开结果。每次触发有自己的编号，同一张实体牌洗回或再次使用不会覆盖旧记录。
const C = preload("res://deck/catalog.gd")

var sequence := 0
var entries := {}
var dirty := {}
var _frames := []


func current() -> int:
	return _frames.back().id if _frames else 0


func _add(g, kind: String, card: int, actor: int, title: String) -> Dictionary:
	var id := entries.size() + 1
	var parent := current()
	if parent:
		step({"type":"child", "id":id})
	var entry := {
		"id": id, "parent": parent, "card": card, "kind": kind,
		"round": g.round_no, "actor": g.turn if actor < 0 else actor,
		"title": title, "status": "pending", "steps": [], "changes": [],
	}
	entries[id] = entry
	dirty[id] = true
	return entry


func begin(g, kind: String, card := -1, actor := -1, title := "") -> int:
	var entry := _add(g, kind, card, actor, title)
	var before := {}
	for id in g.players:
		var p: Dictionary = g.players[id]
		before[id] = [p.stats.duplicate(), p.limits.duplicate(), p.wallet.duplicate(),
			p.tokens.duplicate(), p.bag.duplicate(), p.plane, p.rest_until]
	_frames.append({"id":entry.id, "before":before, "turn":g.turn, "main":g.main, "sub":g.sub})
	return entry.id


func finish(g, status := "done") -> void:
	var frame: Dictionary = _frames.pop_back()
	var entry: Dictionary = entries[frame.id]
	dirty[entry.id] = true
	entry.status = status
	entry.end_round = g.round_no
	entry.erase("waiting")
	for id in frame.before:
		_diff(entry.changes, id, frame.before[id], g.players[id])
	if frame.turn and g.turn == frame.turn:
		_change(entry.changes, g.turn, "主要动作", frame.main, g.main)
		_change(entry.changes, g.turn, "次要动作", frame.sub, g.sub)


func step(data: Dictionary) -> void:
	var id := current()
	if id:
		entries[id].steps.append(data)
		dirty[id] = true


func line(g, text: String, data := {}) -> void:
	if not current():
		var entry := _add(g, "info", -1, -1, text)
		entry.status = "done"
		entry.end_round = g.round_no
		if data:
			entry.steps.append(data)
		return
	var part: Dictionary = data if data else {"type":"note"}
	part.text = text
	step(part)


func waiting(actor: int, prompt: String) -> void:
	var id := current()
	if id:
		entries[id].waiting = {"actor":actor, "prompt":prompt}
		dirty[id] = true


func choice(actor: int, prompt: String, path: Array) -> void:
	if current():
		entries[current()].erase("waiting")
		step({"type":"choice", "actor":actor, "prompt":prompt, "path":path.duplicate()})


func fact(g, kind: String, card: int, actor: int, text: String, status := "done") -> Dictionary:
	var entry := _add(g, kind, card, actor, text)
	entry.status = status
	entry.end_round = g.round_no
	return entry


func passive(g, card: int, actor: int, text: String) -> Dictionary:
	return fact(g, "passive", card, actor, text)


func discard(g, card: int, status: String) -> void:
	var id := current()
	if id and entries[id].card == card:
		step({"type":"discard", "card":card})
		entries[id].discard_round = g.round_no
		return
	var entry := _add(g, "discard", card, -1, "")
	entry.status = status
	entry.discard_round = g.round_no
	entry.end_round = g.round_no


static func _change(out: Array, id: int, field: String, before: int, after: int) -> void:
	if before != after:
		out.append({"who":id, "field":field, "from":before, "to":after})


# 当前值和上限分别记录。未通过检定的报价、被抵消或超过上限的部分都不会算作实际得失。
static func _diff(out: Array, id: int, before: Array, p: Dictionary) -> void:
	if before[0] != p.stats or before[1] != p.limits:
		for i in 3:
			_change(out, id, C.STATS[i], before[0][i], p.stats[i])
			_change(out, id, C.STATS[i] + "上限", before[1][i], p.limits[i])
	if before[2] != p.wallet:
		for i in C.RESOURCES.size():
			_change(out, id, C.RESOURCES[i], before[2][i], p.wallet[i])
	if before[3] != p.tokens:
		var seen := {}
		for token in before[3] + p.tokens:
			if not seen.has(token):
				seen[token] = true
				_change(out, id, token, before[3].count(token), p.tokens.count(token))
	if before[4] != p.bag:
		for card in before[4]:
			if card not in p.bag:
				out.append({"who":id, "field":"物品", "card":card, "from":1, "to":0})
		for card in p.bag:
			if card not in before[4]:
				out.append({"who":id, "field":"物品", "card":card, "from":0, "to":1})
	_change(out, id, "位面", before[5], p.plane)
	_change(out, id, "休整", before[6], p.rest_until)


func score_items(g, id: int) -> void:
	var p: Dictionary = g.players[id]
	for card in p.bag:
		var points := C.points(card)
		if not points:
			continue
		var caption := "持有计 %d 分" % points
		if C.title(card) == "安卓之心":
			var extra := C.heart_bonus(p.wallet)
			caption += "，剩余芯片另加 %d 分" % extra
			points += extra
		var entry := fact(g, "score", card, id, caption)
		entry.points = points


func find(card: int, kind := "") -> Array:
	return entries.values().filter(func(e): return e.card == card and (kind.is_empty() or e.kind == kind))
