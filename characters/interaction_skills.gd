extends RefCounted

const C = preload("res://deck/catalog.gd")


static func options(g, out: Array, id: int) -> void:
	var p = g.players[id]
	var hint: String = C.ROLES[C.role_id(p.role)].skill
	match p.role:
		"熊孩子":
			for target in g.order:
				if target == id or p.plane != g.players[target].plane:
					continue
				for c in g.Market.tools(g, target):
					var path := ["技能",g.Actions.label(g,target),"弃置 " + g.Actions.card_label(c)]
					g.Actions.add(g,out,path,"interact",["prank",target,c],[g.SUB],hint)
		"潜入者":
			if p.plane != C.BASE and g.has_token(id,"通讯器") and g.outage != g.round_no:
				g.Actions.add(g,out,["技能","弃置通讯器额外探索"],"interact",["infiltrate"],[g.FREE],hint)
		"野营家":
			if p.tokens.count("电池") >= 6:
				for stat in 3:
					g.Actions.add(g,out,["技能","支付 6 电池休息",C.STATS[stat] + " +5"],
						"interact",["camp",stat],[g.SUB],hint)
				if g.Decks.drawable(g, p.plane):
					g.Actions.add(g,out,["技能","支付 6 电池探索"],"interact",["battery"],[g.SUB],hint)
		"魔术师":
			if not p.used.has(p.role):
				for c in g.Market.tools(g, id):
					for target in g.order:
						if not g.players[target].traits.get("sheep_next",false):
							var path := ["技能","弃置 " + g.Actions.card_label(c), g.Actions.label(g,target)]
							g.Actions.add(g,out,path,"interact",["sheep",c,target],g.Actions.BOTH,hint)


static func use(g, id: int, args: Array) -> void:
	var p = g.players[id]
	match args[0]:
		"prank":
			var other: int = args[1]
			await g.drop(other,args[2],id)
			var options_ := [g.option("不反击", -1)]
			var maximum := 0 if g.has_item(id,"储物戒指") else mini(5,p.wallet[0])
			for count in range(maximum, -1, -1):
				options_.append(g.option("体能 -1，夺取 %d 通货" % count,count))
			var take: int = await g.ask(other,"反击熊孩子",options_,"可以让熊孩子失去 1 体能，并夺取至多 5 通货。","reaction")
			if take >= 0 and not g.finished:
				if g.has_item(id,"储物戒指") and p.wallet[0] > 0:
					g.journal.passive(g, g.find_card(p.bag,"储物戒指"), id, "反击时保护通货")
				await g.hurt(id,0,1)
				g.resource(id,0,-take)
				g.resource(other,0,take)
		"infiltrate":
			g.clear_token(id,"通讯器")
			await g.explore(id)
		"camp", "battery":
			for n in 6:
				p.tokens.erase("电池")
			g.say("%s 消耗 6 个电池" % p.name)
			if args[0] == "camp":
				g.adjust(id,args[1],5)
			else:
				await g.explore(id)
		"sheep":
			p.used[p.role] = true
			await g.drop(id,args[1])
			g.players[args[2]].traits.sheep_next = true
			g.say("%s 下回合变为绵羊" % g.players[args[2]].name)


static func prevent(g, id: int, stat: int, amount: int) -> bool:
	var p = g.players[id]
	if p.role != "狂战士" or p.stats[1] != 1 or id != g.turn or stat == 1 or p.used.has("抵消"):
		return false
	if await g.ask(id, "狂战士 · %s -%d" % [C.STATS[stat],amount], [
			g.option("抵消本次下降",true),g.option("保留机会",false)], "自己回合内一次。","reaction"):
		p.used["抵消"] = true
		return true
	return false


static func replace_roll(g, id: int, stat: int) -> bool:
	if g.players[id].role != "狂战士" or stat == 1:
		return false
	if await g.ask(id, "狂战士 · " + C.STATS[stat] + "检定", [
			g.option("正常检定",false), g.option("脑力 -1，跳过本次检定",true)]):
		await g.hurt(id,1,1)
		return true
	return false
