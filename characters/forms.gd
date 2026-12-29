extends RefCounted

const C = preload("res://deck/catalog.gd")


# 临时属性与角色自己的上限分开保存，换装仍作用于实际持有者。
static func original(g, id: int) -> Dictionary:
	return g.forms.get(id, g.players[id])


static func begin(g, id: int) -> bool:
	var p = g.players[id]
	if p.traits.erase("sheep_next"):
		var sheep: Dictionary = C.ROLES[C.role_id("绵羊")]
		g.forms[id] = {"stats":p.stats, "limits":p.limits}
		p.stats = sheep.stats.duplicate()
		p.limits = sheep.stats.duplicate()
		p.traits.form = "绵羊"
		g.say("%s 本回合使用绵羊的属性" % p.name)
		return true
	if p.role != "镜中人" or g.resting(id):
		return true
	var borrowed: Array = p.traits.get("borrowed", [])
	var opts := []
	for other in g.order:
		if other != id and other not in borrowed:
			var lender = g.players[other]
			opts.append(g.option(g.Actions.label(g, other), other,
				"体能 %d　脑力 %d　意志 %d" % lender.stats))
	if opts.is_empty():
		p.traits.borrowed = []
		g.say("无人可借，镜中人结算一张神秘事件后结束回合")
		return false
	var owner: int = await g.ask(id, "镜中人 · 借用属性", opts, "回合结束时归还变化后的数值。")
	if g.finished:
		return true
	var other = g.players[owner]
	borrowed.append(owner)
	p.traits.borrowed = borrowed
	g.forms[id] = {"stats":p.stats, "limits":p.limits, "owner":owner, "before":other.stats.duplicate()}
	p.stats = other.stats.duplicate()
	p.limits = other.limits.duplicate()
	p.traits.form = "借用 " + other.name
	g.say("%s 借用了 %s 的属性" % [p.name, other.name])
	return true


static func return_form(g, id: int) -> void:
	if not g.forms.has(id):
		return
	var p = g.players[id]
	var form: Dictionary = g.forms[id]
	if form.has("owner"):
		var other = g.players[form.owner]
		# 只带回实际变化，保留原主在此期间受到的其他效果。
		for stat in 3:
			var delta: int = p.stats[stat] - form.before[stat]
			other.stats[stat] = mini(other.limits[stat], other.stats[stat] + delta)
		g.say("%s 归还了 %s 的属性" % [p.name, other.name])
	p.stats = form.stats
	p.limits = form.limits
	p.traits.erase("form")
	g.forms.erase(id)
