extends RefCounted

# 日志、牌面回看和个人奖励都从同一条公开记录读取。显示不参与游戏结算。
const C = preload("res://deck/catalog.gd")
const UI = preload("res://scenes/game/display.gd")
const Actions = preload("res://scenes/game/actions.gd")
const KINDS := {"event":"探索", "base":"基地事件", "gain":"获得", "use":"使用", "buy":"购买",
	"discard":"弃置", "passive":"触发", "score":"计分", "token":"技能", "transfer":"转交",
	"reveal":"翻开", "stock":"上架", "return":"洗回"}
const STATES := {"pending":"待选择", "done":"已结算", "unused":"未触发", "no_reward":"未再次发奖", "skipped":"已跳过"}


static func player(g, who: int) -> String:
	var value: String = g.state.players.get(who, {}).get("name","")
	return value.left(8) + "…" if value.length() > 8 else value


static func root(g, id: int) -> int:
	var records: Dictionary = g.history.entries
	while records.has(id) and records[id].parent > 0:
		id = records[id].parent
	return id


static func family(g, id: int) -> Array:
	if not g.history.entries.has(id):
		return []
	var entry: Dictionary = g.history.entries[id]
	var out := [entry]
	for s in entry.steps:
		if s.type == "child":
			out.append_array(family(g, s.id))
	return out


static func phase(e: Dictionary) -> String:
	match e.get("deferred_state", ""):
		"scheduled": return "等待第 %d 轮" % e.due_round
		"applied": return "第 %d 轮已生效" % e.due_round
		"expired": return "对局已结束，未到时机"
	return STATES.get(e.status, "已结算")


static func round_label(n: int) -> String:
	return "开局" if n == 0 else "第 %d 轮" % n


static func label(g, e: Dictionary) -> String:
	if e.kind == "info":
		return e.title
	var name_ := player(g,e.actor)
	var title: String = e.title
	if e.card > 0:
		var kind: String = KINDS.get(e.kind,"")
		if e.kind == "gain" and e.get("transferred",false):
			kind = "交易获得"
		title = kind + "「" + Actions.card_label(e.card) + "」"
	elif e.kind == "move":
		for s in e.steps:
			if s.type == "child":
				var child: Dictionary = g.history.entries.get(s.id, {})
				if child.get("kind") == "event":
					title += "「" + Actions.card_label(child.card) + "」"
					break
	return (name_ + "  " if name_ else "") + title


static func delta(d: Dictionary, detailed: bool) -> String:
	match d.field:
		"物品":
			return ("获得" if d.to else "失去") + Actions.card_label(d.card)
		"休整":
			return "休整至第 %d 轮结束" % mini(d.to, 6) if d.to else "结束休整"
		"位面":
			return C.PLANES[d.from] + " → " + C.PLANES[d.to] if detailed else "到达" + C.PLANES[d.to]
	var diff := "%s %+d" % [d.field, d.to-d.from]
	return "%s（%d → %d）" % [diff, d.from, d.to] if detailed else diff


static func changes(g, e: Dictionary, detailed := true) -> String:
	var grouped := {}
	var short := []
	for d in e.changes:
		if not detailed and d.field in ["主要动作","次要动作"] and e.kind != "passive":
			continue
		if not grouped.has(d.who):
			grouped[d.who] = []
		grouped[d.who].append(delta(d,detailed))
	if not detailed and grouped.size() > 1:
		var effects: Array = grouped.values()
		if effects.all(func(v): return v == effects.front()):
			return "%d 人各%s" % [effects.size(), "、".join(effects.front())]
	for who in grouped:
		var fields: Array = grouped[who]
		var names := player(g,who) + "  " if detailed or e.actor != who else ""
		var result := "、".join(fields if detailed else fields.slice(0, 3))
		if not detailed and fields.size() > 3:
			result += "等 %d 项" % fields.size()
		short.append(names + result)
	if not detailed and short.size() > 2:
		return short.front() + "等 %d 人" % short.size()
	return ("\n" if detailed else "  /  ").join(short)


static func summary(g, e: Dictionary) -> String:
	var title := label(g,e)
	if e.kind == "info":
		return title
	if e.status != "done" or e.has("deferred_state"):
		return title + "  ·  " + phase(e)
	if e.has("result"):
		return title + "  ·  " + e.result
	var actual := changes(g,e,false)
	if actual:
		return title + "  ·  " + actual
	if e.kind == "passive" and e.title == "基地恢复":
		return title + "  ·  已满，无需恢复"
	if e.kind in ["passive","score","transfer","discard","base"] and e.title:
		return title + "  ·  " + e.title
	if e.kind == "move":
		for s in e.steps:
			if s.type == "choice" and s.path.size() > 2:
				title += "  ·  " + s.path[1]
				break
	return title


static func lines(g, e: Dictionary, depth := 0) -> PackedStringArray:
	var output := PackedStringArray()
	var margin := "　".repeat(mini(3,depth))
	var head := "%s  ·  #%d  %s  ·  %s" % [round_label(e.round), e.id, label(g,e), phase(e)]
	output.append(margin + head)
	if e.card > 0 and e.title and e.title not in ["获得","交易获得","购买","使用道具","使用宝物"]:
		output.append(margin + e.title)
	if e.has("origin"):
		output.append(margin + "来自弃置记录 #%d" % e.origin)
	for s in e.steps:
		match s.type:
			"child":
				if g.history.entries.has(s.id):
					output.append_array(lines(g, g.history.entries[s.id], depth+1))
				else:
					output.append(margin + "正在同步后续效果…")
			"choice":
				output.append(margin + "%s  ·  %s  →  %s" % [player(g,s.actor),s.prompt," / ".join(s.path)])
			"discard":
				output.append(margin + "进入弃牌堆")
			"option":
				continue
			_:
				if s.has("text"):
					output.append(margin + s.text)
	if e.has("waiting"):
		output.append(margin + "等待 %s 选择 · %s" % [player(g,e.waiting.actor), e.waiting.prompt])
	if e.changes:
		output.append(margin + "实际变化　" + changes(g,e).replace("\n","\n" + margin + "　　　　　"))
	elif e.kind in ["passive","event"] and e.status == "done":
		output.append(margin + "属性与持有物无变化")
	return output


static func write(parent: Control, g, e: Dictionary) -> void:
	var label_ := UI.caption(parent, "\n".join(lines(g,e)), 17)
	label_.add_theme_constant_override("line_spacing",5)
	label_.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


static func row(parent: Control, value: String, callback: Callable, selected := false) -> Button:
	var b := UI.button(parent, value, callback)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", UI.RED if selected else UI.GREEN)
	b.add_theme_color_override("font_hover_color", UI.RED)
	b.add_theme_color_override("font_focus_color", UI.RED)
	b.add_theme_stylebox_override("normal", UI.style(UI.FAINT if selected else UI.PAPER, 6, UI.RED if selected else UI.RULE))
	b.add_theme_stylebox_override("hover", UI.style(UI.FAINT, 6, UI.RED))
	return b
