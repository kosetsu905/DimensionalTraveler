extends RefCounted

const C = preload("res://deck/catalog.gd")
const Allocator = preload("res://characters/allocator.gd")
const Myst = preload("res://scenes/game/myst.gd")
const Tech = preload("res://scenes/game/tech.gd")
const Wild = preload("res://scenes/game/wild.gd")
const Effect = EventCardEffect.Type
const NONE = EventCardOption.StatType.NONE


static func eligible(g, id: int, opt: EventCardOption, delta := [0,0,0]) -> bool:
	if not Myst.available(g,id,opt):
		return false
	var satisfied := 0
	for test: EventCardCondition in opt.conditions:
		var value: int = g.check_value(id, test.stat_type) + delta[test.stat_type]
		if test.operator == EventCardCondition.OperatorType.GE:
			var skip: bool = g.has_item(id, "旅人的记忆") or g.has_item(id, ["旅人之歌","旅人之剑","旅人之花"][test.stat_type])
			satisfied += int(value >= test.value or skip)
		else:
			satisfied += int(value <= test.value)
	if satisfied < (1 if opt.any_condition else opt.conditions.size()):
		return false
	if opt.required_token and not g.has_token(id, opt.required_token):
		return false
	var money: Array = g.players[id].wallet
	if opt.currency_cost or opt.dust_cost:
		return (opt.currency_cost > 0 and money[0] >= opt.currency_cost) or (opt.dust_cost > 0 and money[5] >= opt.dust_cost)
	return true


# 仅在玩家已经选择后记录确实用到的门槛豁免。浏览时反复计算可选项不改变历史。
static func record_bypass(g, id: int, opt: EventCardOption) -> void:
	var bypassed := {}
	for test: EventCardCondition in opt.conditions:
		var value: int = g.check_value(id, test.stat_type)
		var ge := test.operator == EventCardCondition.OperatorType.GE
		if (value >= test.value if ge else value <= test.value):
			if opt.any_condition:
				return
			continue
		if ge:
			var card: int = g.find_card(g.players[id].bag, "旅人的记忆")
			if card < 0:
				card = g.find_card(g.players[id].bag, ["旅人之歌","旅人之剑","旅人之花"][test.stat_type])
			if card > 0:
				bypassed[card] = "忽略%s ≥ %d 的条件" % [C.STATS[test.stat_type], test.value]
	for card in bypassed:
		g.journal.passive(g, card, id, bypassed[card])
		if opt.any_condition:
			break


static func options(g, id: int, card: int, failed := []) -> Array:
	var out := []
	var data := C.card(card)
	for i in data.options.size():
		var letter := char(65 + i)
		var key: String = data.name + letter
		var ok: bool = key not in failed and eligible(g, id, data.asset.options[i])
		var label: String = letter + "　" + data.options[i]
		if key not in failed:
			out.append_array(Allocator.options(g,id,data.asset.options[i],key,label))
		if not ok:
			label = ("已失败 · " if key in failed else "条件不符 · ") + label
		out.append(g.option(label, key, "", ok))
	return out


static func run(g, id: int, card: int) -> void:
	var failed := []
	var data := C.card(card)
	while true:
		var opts := options(g, id, card, failed)
		if not opts.any(func(o): return o.enabled):
			g.say("没有可执行的选项")
			return
		var selection = await g.ask(id, data.name, opts, data.flavor, "event")
		if g.finished:
			return
		var key: String = selection.key if selection is Dictionary else selection
		if selection is Dictionary:
			await Allocator.shift(g,id,selection)
		if g.finished:
			return
		var opt: EventCardOption = data.asset.options[key.unicode_at(key.length() - 1) - 65]
		record_bypass(g, id, opt)
		g.say("%s 选择 %s" % [g.players[id].name, key], {"type":"option", "key":key, "actor":id})
		g.events.back().erase("double")
		g.events.back().erase("no_advanced")
		var passed := true
		for stat in [opt.stat_check, opt.second_check]:
			if stat != NONE and not await g.random_check(id, stat):
				passed = false
				break
		await Allocator.recover(g,id)
		while not passed and opt.retry_with_will and not g.finished and g.players[id].stats.min() > 0:
			var retry = await g.ask(id, "哭泣的少女", [
				g.option("意志 -1，再检定一次", true),g.option("改选其他选项",false)])
			if not retry:
				break
			await g.hurt(id, 2, 1)
			if g.players[id].stats.min() <= 0:
				return
			passed = await g.random_check(id, opt.stat_check)
		if not passed and opt.fail_effects.is_empty():
			if g.players[id].stats.min() <= 0 or g.finished:
				return
			failed.append(key)
			continue
		if passed:
			await pay(g, id, opt)
		for effect in opt.success_effects if passed else opt.fail_effects:
			if g.finished:
				return
			await apply_effect(g, id, effect)
		return


static func pay(g, id: int, opt: EventCardOption) -> void:
	if opt.required_token and not opt.keep_token:
		g.clear_token(id, opt.required_token)
	if opt.currency_cost or opt.dust_cost:
		var costs := []
		for pair in [[0, opt.currency_cost], [5, opt.dust_cost]]:
			if pair[1] and g.players[id].wallet[pair[0]] >= pair[1]:
				costs.append(g.option("%s ×%d" % [C.RESOURCES[pair[0]], pair[1]], pair))
		var paid = await g.ask(id, "支付费用", costs) if costs.size() > 1 else costs[0].value
		g.resource(id, paid[0], -paid[1])


static func apply_effect(g, id: int, effect: EventCardEffect) -> void:
	var value: int = effect.value
	if effect.dice_count:
		value *= g.roll(effect.dice_count, effect.dice_sides)
	match effect.type:
		Effect.STAT:
			if value < 0:
				await g.hurt(id, effect.stat_type, -value)
			else:
				g.adjust(id, effect.stat_type, value)
		Effect.RESOURCE:
			g.award(id, effect.resource_type, value)
		Effect.PLANE:
			await g.travel(id, effect.plane)
		Effect.TOKEN:
			g.give_token(id, effect.target)
		Effect.CLEAR_TOKEN:
			g.clear_token(id, effect.target)
		Effect.COLLECT:
			await g.collect(id, effect.target)
		Effect.TREASURE:
			await g.reward(id, C.TREASURE)
		Effect.SPECIAL:
			match effect.target:
				"monitor": await Tech.monitor(g,id)
				"wormhole": await Tech.wormhole(g,id)
				"turbulence": await Tech.turbulence(g,id)
				"obelisk": await g.hurt(id, await g.choose_stat(id, "外星人方碑", [2,1], " -1"), 1)
				"scavenge": await g.Market.recover(g,id)
				"all_home": await Tech.home(g)
				"smuggle": await Tech.smuggle(g,id)
				"meeting": await Tech.meeting(g,id)
				"optional_explore": await Wild.optional_explore(g, id)
				"choose_heal": await Wild.choose_heal(g, id)
				"camp": await Wild.camp(g, id)
				"base_message": await g.Base.message(g, id)
				"election": await g.Base.election(g, id)
				"rest_shop": await g.Market.browse(g, id, 1, true)
				_: await Myst.special(g,id,effect.target)
