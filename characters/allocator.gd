extends RefCounted

const C = preload("res://deck/catalog.gd")
const NONE = EventCardOption.StatType.NONE


# 选择检定、临时提高项和扣减分配后才确认。把这条路径和普通选项一起交给界面。
static func options(g, id: int, opt: EventCardOption, key: String, label: String) -> Array:
	var out := []
	if g.players[id].role != "分配师" or g.events.is_empty() or g.events.back().has("allocated"):
		return out
	var targets := []
	for stat in [opt.stat_check,opt.second_check]:
		if stat != NONE and stat not in targets:
			targets.append(stat)
	for cond in opt.conditions:
		if cond.stat_type not in targets:
			targets.append(cond.stat_type)
	for stat in targets:
		var a: int = (stat + 1) % 3
		var b: int = (stat + 2) % 3
		for n in 4:
			var delta := [0,0,0]
			delta[stat] = 3
			delta[a] = -n
			delta[b] = n-3
			if not g.Explore.eligible(g,id,opt,delta):
				continue
			var cost := "%s -%d，%s -%d" % [C.STATS[a],n,C.STATS[b],3-n]
			var path := ["分配师 · 调整属性",label,C.STATS[stat] + " 临时 +3",cost]
			out.append(g.option(path,{"key":key,"stat":stat,"delta":delta},"检定后，扣减的属性合计恢复 1d3。"))
	return out


static func shift(g, id: int, choice: Dictionary) -> void:
	var event: Dictionary = g.events.back()
	event.allocated = true
	event.shift = choice.stat
	event.loss = [0,0,0]
	for stat in 3:
		if choice.delta[stat] < 0:
			var before: int = g.players[id].stats[stat]
			await g.hurt(id, stat, -choice.delta[stat])
			event.loss[stat] = before - g.players[id].stats[stat]


static func recover(g, id: int) -> void:
	var event: Dictionary = g.events.back()
	if not event.has("shift"):
		return
	var a: int = (event.shift + 1) % 3
	var b: int = (event.shift + 2) % 3
	event.erase("shift")
	var total := mini(g.roll(1,3), event.loss[a]+event.loss[b])
	if total <= 0:
		return
	var opts := []
	for n in range(maxi(0,total-event.loss[b]), mini(total,event.loss[a])+1):
		opts.append(g.option("%s +%d，%s +%d" % [C.STATS[a],n,C.STATS[b],total-n], n))
	var first: int = opts[0].value if opts.size() == 1 else await g.ask(id,"分配师 · 分配恢复",opts)
	g.adjust(id,a,first)
	g.adjust(id,b,total-first)
