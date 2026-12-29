extends "res://scenes/game/table.gd"

# 一个房主、一个待答问题。界面只提交编号，目标、费用、牌和随机结果由房主决定。
signal changed
signal answered(value)

const Interact = preload("res://characters/interaction_skills.gd")
const Forms = preload("res://characters/forms.gd")
const DeckSkills = preload("res://characters/deck_skills.gd")
const Economy = preload("res://characters/economy_skills.gd")
const Decks = preload("res://scenes/game/deck_actions.gd")
const Market = preload("res://scenes/game/market.gd")
const Inventory = preload("res://scenes/game/inventory.gd")
const Actions = preload("res://scenes/game/actions.gd")
const Explore = preload("res://scenes/game/explore.gd")
var revision := 0
var actor := 0
var prompt := ""
var detail := ""
var mode := ""
var choices := []
var events := []
var source_card := -1
var winners := []
var closing := false


func view() -> Dictionary:
	var options := []
	for o in choices:
		var shown := {"path": o.path, "enabled": o.enabled, "hint": o.hint}
		if mode == "turn":
			shown.merge(Actions.public_move(o.value))
		elif o.has("display"):
			shown.merge(o.display)
		if not o.enabled:
			shown.reason = o.hint if o.hint else "未满足牌面条件"
		options.append(shown)
	var counts := []
	for deck in C.DECKS.size():
		counts.append(piles[deck].size())
	return {
		"revision": revision, "sequence": journal.sequence, "actor": actor, "prompt": prompt, "detail": detail, "mode": mode,
		"choices": options, "players": players, "order": order, "initiative": initiative,
		"round": round_no, "turn": turn, "turns": turns, "main": main, "sub": sub, "active": active,
		"shelf": shelf, "counts": counts, "collections": piles[C.COLLECTION], "face_up": face_up,
		"outage": outage, "traps": traps, "tea": tea, "discards": discards, "flags": flags, "event": events.back().card if events else -1,
		"log": log_lines.slice(maxi(0, log_lines.size() - 100)), "log_size": log_lines.size(),
		"cause": events.back().card if events else source_card,
		"scores": scores, "winners": winners, "finished": finished, "end_reason": end_reason if finished else "",
	}.duplicate(true)


func option(path, value, hint := "", available := true) -> Dictionary:
	return {"path": path if path is Array else [path], "value": value, "hint": hint, "enabled": available}


func card_option(path, value, zone: String, action: String, entity: int, price := []) -> Dictionary:
	var o := option(path, value, C.description(entity))
	o.display = {"zone": zone, "action": action, "entity": entity, "price": price}
	return o


func ask(who: int, title: String, options: Array, description := "", kind := "choice"):
	if finished:
		return options[options.find_custom(func(o): return o.enabled)].value
	assert(actor == 0 and who in players)
	assert(options.any(func(o): return o.enabled), title)
	actor = who
	prompt = title
	mode = "cards" if kind == "choice" and options.any(func(o): return o.has("display")) else kind
	detail = description
	choices = options
	journal.waiting(who, title)
	revision += 1
	changed.emit()
	return await answered


func submit(sender: int, rev: int, index: int, payload := {}) -> bool:
	if finished or actor == 0 or sender != actor or rev != revision:
		return false
	if index < 0 or index >= choices.size() or not choices[index].enabled:
		return false
	var response = choices[index].value
	if mode == "turn" and response.kind == "trade":
		if not Actions.Trade.reachable(self, actor, response.arg):
			return false
		if not Actions.Trade.valid(players[actor], players[response.arg], payload):
			return false
		response = response.duplicate()
		response.offer = payload.duplicate(true)
	elif not payload.is_empty():
		return false
	if mode == "turn":
		if response.kind != "end":
			response = response.duplicate()
			response.route = choices[index].path
	else:
		journal.choice(actor, prompt, choices[index].path)
	actor = 0
	choices = []
	answered.emit(response)
	return true


func play() -> void:
	assert(round_no == 0 and not order.is_empty())
	for number in range(1, LAST_ROUND + 1):
		if finished:
			break
		round_no = number
		turn = 0
		main = 0
		sub = 0
		say("第 %d / %d 轮" % [round_no, LAST_ROUND])
		if number > 1:
			await reveal_base()
		for position in order.size():
			seat = position
			if finished:
				break
			await take_turn(order[seat])
	if not closing:
		finish()


func take_turn(id: int) -> void:
	var p: Dictionary = players[id]
	start_actions(id)
	say("%s · %s 的回合" % [p.name, p.role])
	var act: bool = await Forms.begin(self,id)
	if finished:
		return
	update_rage(id)
	if p.plane == C.BASE:
		aroma(id)
	Economy.start(self, id)
	await Inventory.start_turn(self, id)
	await DeckSkills.start(self, id)
	if resting(id):
		say("%s 正在休整，跳过行动" % p.name)
	if not act and not finished:
		var mystery := draw(C.MYST)
		if mystery > 0:
			await resolve(id,mystery)
			discard(mystery, "done")
			if not finished:
				await settle()
	while act and not finished and not resting(id):
		var move: Dictionary = await ask(id, "选择操作", Actions.moves(self), "", "turn")
		if finished or move.kind == "end":
			break
		source_card = Actions.public_move(move).get("entity", -1)
		if Base.SOURCES.has(move.kind):
			source_card = find_card(active, Base.SOURCES[move.kind])
		var kind := "move"
		if source_card > 0:
			kind = "buy" if move.kind == "buy" else "use"
		journal.begin(self, kind, source_card, id, move.route[0])
		journal.choice(id, "选择操作", move.route)
		await Actions.apply_move(self, move)
		if not finished:
			await settle()
		journal.finish(self)
		source_card = -1
	if not finished:
		DeckSkills.end(self,id)
		await Inventory.end_turn(self, id)
		say("%s 的回合结束" % p.name)
	if forms.has(id):
		Forms.return_form(self,id)
		if not finished:
			await settle()


func finish() -> void:
	if not scores.is_empty():
		return
	finished = true
	mode = "end"
	actor = 0
	choices = []
	main = 0
	sub = 0
	detail = ""
	for causes in tea.values():
		for cause in causes:
			var origin: Dictionary = journal.entries[cause.origin]
			if origin.deferred_state == "scheduled":
				origin.deferred_state = "expired"
				journal.dirty[origin.id] = true
	say("六轮版 · 对局结束")
	var best := -1
	for id in order:
		scores[id] = C.score(players[id])
		journal.score_items(self, id)
		say("%s　%d 分" % [players[id].name, scores[id]])
		if scores[id] > best:
			best = scores[id]
			winners.clear()
		if scores[id] == best:
			winners.append(id)
	prompt = "胜者　" + "、".join(winners.map(func(id): return players[id].name))
	say(prompt)
	revision += 1
	changed.emit()


func reveal_base() -> void:
	await Base.reveal(self)


func aroma(id: int) -> void:
	Base.recover_at_base(self, id)


func resting(id: int) -> bool:
	return players[id].rest_until > 0 and players[id].rest_until >= round_no


func travel(id: int, plane: int) -> void:
	var p: Dictionary = players[id]
	if plane == p.plane or (resting(id) and plane != C.BASE):
		return
	var origin: int = p.plane
	p.plane = plane
	say("%s 抵达%s" % [p.name, C.PLANES[plane]])
	await Market.trigger_traps(self, id, origin, plane)
	if plane == C.BASE:
		aroma(id)


func choose_stat(id: int, title: String, stats: Array, suffix := "") -> int:
	var opts := []
	for stat in stats:
		opts.append(option(C.STATS[stat] + suffix, stat))
	return await ask(id, title, opts)


func hurt(id: int, stat: int, amount: int) -> void:
	if players[id].role == "潜入者" and not has_token(id,"通讯器"):
		amount += 1
	var baton := find_card(players[id].bag, "乐团指挥棒")
	if baton > 0 and flags.get(baton, {}).get("stat") == stat and amount > 1:
		amount -= 1
		journal.passive(self, baton, id, C.STATS[stat] + "消耗降低 1 点")
		say("乐团指挥棒 · 消耗降低 1 点")
	if await Interact.prevent(self,id,stat,amount):
		return
	var charm := find_card(players[id].bag, "护身符")
	if amount >= 2 and charm > 0:
		var block = await ask(id, "护身符", [option("弃置护身符，防止这次减少", true), option("承受损失", false)],
			"%s 即将减少 %d 点" % [C.STATS[stat], amount], "reaction")
		if block:
			journal.begin(self, "passive", charm, id, "抵消 %d 点%s损失" % [amount,C.STATS[stat]])
			await drop(id, charm)
			journal.finish(self)
			return
	adjust(id, stat, -amount)
	await Inventory.loss(self, id, stat)


# 已确认的事件或整笔交易先结算完，再检查所有受到影响的人。
func settle() -> void:
	for id in order:
		var p: Dictionary = players[id]
		if p.stats.min() > 0:
			continue
		var tail := find_card(p.bag, "蜥蜴尾巴")
		if tail > 0 and await ask(id, "蜥蜴尾巴", [
				option("弃置尾巴，恢复归零属性", true), option("保留尾巴，正常倒下", false)]):
			journal.begin(self, "passive", tail, id, "免于倒下")
			await drop(id, tail)
			for index in 3:
				if p.stats[index] <= 0:
					p.stats[index] = p.limits[index]
			journal.finish(self)
			continue
		for stat in 3:
			if p.stats[stat] <= 0:
				p.stats[stat] = p.limits[stat]
		p.rest_until = round_no + 1
		say("%s 倒下，休整至第 %d 轮结束" % [p.name, mini(p.rest_until, LAST_ROUND)])
		give_token(id, "通讯器")
		await travel(id, C.BASE)
		for stat in 3:
			if p.stats[stat] <= 0:
				p.stats[stat] = p.limits[stat]


func check_value(id: int, stat: int) -> int:
	var boost: int = players[id].used.get("蓝牛功能饮料", 0) if id == turn else 0
	if events and events.back().player == id:
		if events.back().boost == stat:
			boost += 2
		if events.back().get("shift", -1) == stat:
			boost += 3
	return players[id].stats[stat] + boost


func random_check(id: int, stat: int) -> bool:
	if await Interact.replace_roll(self,id,stat):
		return true
	var reverse := false
	if has_item(id, "象牙硬币"):
		reverse = await ask(id, "象牙硬币 · " + C.STATS[stat] + "检定", [
			option("正常检定", false), option("反转这次结果", true)], "掷骰之前决定。反转时，原本失败会通过，原本通过会失败。")
	var value := check_value(id, stat)
	if id == turn:
		for drink in players[id].used.get("drinks", []):
			journal.passive(self, drink, id, C.STATS[stat] + "检定值 +3")
	var result := roll(1, 10)
	var original := (value >= result) != reverse
	if has_item(id, "受诅咒的透镜"):
		var again = await ask(id, "受诅咒的透镜", [
			option("保留当前骰点", false), option("额外掷一次，取较小值", true)],
			"当前骰点 %d，检定值 %d。若靠额外骰点通过，本事件不发高级资源。" % [result,value])
		if again:
			journal.begin(self, "passive", find_card(players[id].bag,"受诅咒的透镜"), id, "额外投骰")
			result = mini(result, roll(1,10))
			say("取较小骰点 %d" % result)
			journal.finish(self)
	var passed := (value >= result) != reverse
	if passed and not original and events:
		events.back().no_advanced = true
		say("透镜帮助通过，本次事件不获得高级资源")
	if reverse:
		journal.passive(self, find_card(players[id].bag,"象牙硬币"), id, "反转为" + ("通过" if passed else "失败"))
		say("象牙硬币 · 反转")
	say("%s　%s %d 对 %d　%s" % [players[id].name, C.STATS[stat], value, result, "通过" if passed else "失败"],
		{"type":"check", "actor":id, "stat":stat, "value":value, "roll":result, "reverse":reverse, "passed":passed})
	if stat == 2 and has_item(id, "受诅咒的黄金手环"):
		if passed and events:
			events.back().double = true
			journal.passive(self, find_card(players[id].bag,"受诅咒的黄金手环"), id, "意志检定通过，本选项资源翻倍")
		elif not passed:
			journal.begin(self, "passive", find_card(players[id].bag,"受诅咒的黄金手环"), id, "意志检定失败")
			await hurt(id, await choose_stat(id,"受诅咒的黄金手环",[0,1,2]," -1"), 1)
			journal.finish(self)
	return passed


func award(id: int, kind: int, count: int) -> void:
	var heart := find_card(players[id].bag, "安卓之心") if kind == 3 else -1
	var multiplier := 1
	if events and events.back().player == id:
		if kind in C.ADVANCED and events.back().get("no_advanced", false):
			journal.passive(self, find_card(players[id].bag,"受诅咒的透镜"), id, C.RESOURCES[kind] + "未发放")
			return
		if kind != C.MONEY and events.back().get("double", false):
			multiplier = 2
	var total := (count + int(heart > 0)) * multiplier
	resource(id, kind, total)
	if heart > 0:
		var bonus := journal.passive(self, heart, id, "额外芯片 +%d" % multiplier)
		bonus.extra = multiplier
	if multiplier > 1:
		journal.passive(self, find_card(players[id].bag,"受诅咒的黄金手环"), id,
			"%s翻倍后共获得 %d" % [C.RESOURCES[kind], total])


func explore(id: int) -> void:
	var deck: int = players[id].plane
	if deck == C.BASE:
		return
	var card := draw(deck)
	if card < 0:
		say("%s暂无可抽取的牌" % C.DECKS[deck])
		return
	card = await DeckSkills.redraw(self,id,deck,card)
	if not finished:
		await resolve(id, card)
		await DeckSkills.repeat(self,id,card)
	discard(card, "done")


func resolve(id: int, card: int, boost := -1) -> void:
	journal.begin(self, "event", card, id)
	events.append({"card": card, "player": id, "boost": boost})
	say("%s 遇到「%s」" % [players[id].name, C.title(card)])
	await Explore.run(self, id, card)
	if C.title(card) == "魔女的委托":
		Inventory.refresh_pill(self, id)
	events.pop_back()
	journal.finish(self)


func gain(id: int, card: int, transferred := false) -> void:
	if card < 0:
		return
	assert(card not in players[id].bag)
	var entry := journal.begin(self, "gain", card, id, "交易获得" if transferred else "获得")
	journal.entries[entry].transferred = transferred
	players[id].bag.append(card)
	say("%s 获得%s「%s」" % [players[id].name, C.DECKS[C.card(card).deck], C.title(card)])
	await Inventory.receive(self, id, card, transferred)
	journal.finish(self)


func reward(id: int, deck: int) -> void:
	var card := draw(deck)
	if card < 0:
		say("%s牌堆已抽空" % C.DECKS[deck])
	else:
		await gain(id, card)


func collect(id: int, title: String) -> void:
	var card := find_card(piles[C.COLLECTION], title)
	if card < 0:
		say("%s 已被领取" % title)
		return
	piles[C.COLLECTION].erase(card)
	await gain(id, card)


func drop(id: int, card: int, by := 0) -> void:
	journal.begin(self, "discard", card, id, "从持有物弃置")
	Inventory.take(self, id, card)
	if Inventory.EQUIPMENT.has(C.title(card)):
		await Inventory.loss(self, id, Inventory.EQUIPMENT[C.title(card)])
	await Market.dispose(self, by if by else id, card, false)
	journal.finish(self)


func close() -> void:
	# 关闭场景时唤醒等待中的协程，禁止再提交操作或向其他玩家广播。
	closing = true
	if actor != 0:
		finished = true
		actor = 0
		var pending = choices[choices.find_custom(func(o): return o.enabled)].value
		choices = []
		answered.emit(pending)
