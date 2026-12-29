extends Node

# 只有房主实例化这张桌。所有藏牌、乱数及玩家数值都在这里，界面只读公开快照。
const Base = preload("res://scenes/game/base_event_state.gd")
const C = preload("res://deck/catalog.gd")
const LAST_ROUND := 6
const MAIN := "主要动作"
const SUB := "次要动作"
const SUBSTITUTE := "次要动作（紧凑时刻表）"
const FREE := "不消耗动作"

var rng := RandomNumberGenerator.new()
var players := {}
var order := []
var initiative := {}
var piles := {}
var discards := {}
var shelf := []
var outage := -1
var traps := {}
var tea := {}
var active := []
var face_up := {}
var forms := {}
var flags := {}  # 每张实体牌的状态，独立于它所在的牌堆
var round_no := 0
var seat := 0
var turn := 0
var turns := {}
var main := 0
var sub := 0
var log_lines := []
var journal := preload("res://scenes/game/journal.gd").new()
var end_reason := "rounds"
var finished := false
var scores := {}


func setup(members: Array, selections: Dictionary, seed_value: int) -> bool:
	if not players.is_empty() or members.is_empty() or members.size() > 4:
		return false
	var choices := []
	var names := {}
	for member in members:
		var id = member.id
		var index = selections.get(id)
		if not index is int or index not in C.roles() or index in choices or names.has(id):
			return false
		choices.append(index)
		names[id] = str(member.name).replace("\n", " ").replace("\r", " ").left(48)
	rng.seed = seed_value
	var dice := range(1, 21)
	shuffle(dice)
	for id in names:
		var role: CharacterStats = C.character(selections[id])
		players[id] = {
			"id": id, "name": names[id], "role": role.name, "plane": C.BASE,
			"stats": [role.Str, role.Int, role.Wil], "limits": [role.Str, role.Int, role.Wil],
			"wallet": [10, 0, 0, 0, 0, 0, 0], "tokens": ["通讯器"], "bag": [],
			"rest_until": 0, "used": {}, "traits": {},
		}
		turns[id] = 0
		initiative[id] = dice.pop_back()
	order = players.keys()
	order.sort_custom(func(a, b): return initiative[a] > initiative[b])
	for id in order:
		say("%s · %s　d20 = %d" % [names[id], players[id].role, initiative[id]])
	for deck in C.DECKS.size():
		piles[deck] = C.cards_in(deck)
		discards[deck] = []
		if deck != C.COLLECTION:
			shuffle(piles[deck])
	refill()
	return true


func say(line: String, facts := {}) -> void:
	log_lines.append(line)
	journal.line(self, line, facts)


func shuffle(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var temp = list[i]
		list[i] = list[j]
		list[j] = temp


func roll(count: int, sides: int) -> int:
	var total := 0
	var results := PackedStringArray()
	var dice := []
	for i in count:
		var value := rng.randi_range(1, sides)
		results.append(str(value))
		dice.append(value)
		total += value
	say("%dd%d　%s" % [count, sides, " + ".join(results) + (" = %d" % total if count > 1 else "")],
		{"type":"dice", "sides":sides, "values":dice, "total":total})
	return total


func find_card(cards: Array, title: String) -> int:
	for id in cards:
		if C.title(id) == title:
			return id
	return -1


func has_item(id: int, title: String) -> bool:
	return find_card(players[id].bag, title) > 0


func enabled(title: String) -> bool:
	return find_card(active, title) > 0


func recycle(deck: int) -> void:
	if deck not in [C.WILD, C.TECH, C.MYST] or discards[deck].is_empty():
		return
	# 按原弃牌顺序公开流转。洗切后的位置只留在房主桌上。
	if discards[deck]:
		journal.begin(self, "recycle", -1, turn, C.DECKS[deck] + "弃牌洗回")
		for c in discards[deck]:
			journal.fact(self, "return", c, turn, "洗回" + C.DECKS[deck] + "牌堆")
		journal.finish(self)
	piles[deck].append_array(discards[deck])
	discards[deck].clear()
	face_up.erase(deck)
	shuffle(piles[deck])
	say("%s弃牌已洗回" % C.DECKS[deck])


# 牌堆末尾为顶。取走明牌时同时清除公开标记。
func draw(deck: int, allow_recycle := true) -> int:
	if piles[deck].is_empty() and allow_recycle:
		recycle(deck)
	if piles[deck].is_empty():
		return -1
	face_up.erase(deck)
	return piles[deck].pop_back()


func discard(card: int, status := "unused") -> void:
	assert(C.valid(card))
	var deck: int = C.card(card).deck
	assert(card not in discards[deck])
	discards[deck].append(card)
	journal.discard(self, card, status)
	flags.erase(card)


func refill() -> void:
	var before := shelf.size()
	var limit := 5 if enabled("商业区扩建") else 3
	while shelf.size() < limit and not piles[C.SHOP].is_empty():
		shelf.append(draw(C.SHOP))
	if shelf.size() > maxi(before, 3):
		journal.passive(self, find_card(active,"商业区扩建"), turn, "扩建货架补至 %d 件" % shelf.size())


func has_token(id: int, name_: String) -> bool:
	return name_ in players[id].tokens


func give_token(id: int, name_: String) -> void:
	if name_ != "电池" and has_token(id, name_):
		return
	players[id].tokens.append(name_)
	say("%s 获得%s" % [players[id].name, name_])


func clear_token(id: int, name_: String) -> void:
	if has_token(id, name_):
		players[id].tokens.erase(name_)
		say("%s 失去%s" % [players[id].name, name_])


func resource(id: int, kind: int, delta: int) -> void:
	var p: Dictionary = players[id]
	var amount := maxi(delta, -p.wallet[kind])
	if amount == 0:
		return
	p.wallet[kind] += amount
	say("%s　%s %+d" % [p.name, C.RESOURCES[kind], amount],
		{"type":"change", "who":id, "field":C.RESOURCES[kind], "from":p.wallet[kind]-amount, "to":p.wallet[kind]})
	if kind == C.MONEY:
		check_purse(id)


func check_purse(id: int) -> void:
	if players[id].wallet[0] > 50 and has_item(id, "受诅咒的钱袋"):
		journal.begin(self, "passive", find_card(players[id].bag,"受诅咒的钱袋"), id, "超过 50 通货")
		players[id].wallet[0] = 0
		say("%s 的通货超过 50，受诅咒的钱袋清空通货" % players[id].name)
		journal.finish(self)


func adjust(id: int, stat: int, delta: int) -> void:
	var p: Dictionary = players[id]
	var old: int = p.stats[stat]
	p.stats[stat] = mini(old + delta, p.limits[stat])
	if p.role == "野营家" and p.stats[stat] < old:
		var count: int = old - p.stats[stat]
		for i in count:
			p.tokens.append("电池")
		say("%s 获得 %d 个电池" % [p.name,count])
	if p.role == "狂战士" and id == turn and stat == 1:
		update_rage(id)
	if old != p.stats[stat]:
		say("%s　%s %+d" % [p.name, C.STATS[stat], p.stats[stat] - old],
			{"type":"change", "who":id, "field":C.STATS[stat], "from":old, "to":p.stats[stat]})


func update_rage(id: int) -> void:
	var p: Dictionary = players[id]
	if p.role != "狂战士":
		return
	if p.stats[1] == 1 and not p.used.has("狂战"):
		p.used["狂战"] = true
		sub += 1
	elif p.stats[1] != 1 and p.used.has("狂战") and sub > 0:
		sub -= 1
		p.used.erase("狂战")


func pay(id: int, price: Array) -> void:
	assert(C.afford(players[id].wallet, price))
	for kind in price.size():
		resource(id, kind, -price[kind])


func start_actions(id: int) -> void:
	turn = id
	turns[id] += 1
	main = 2
	sub = 3
	var leisure := find_card(active, "休闲时光")
	if leisure > 0:
		journal.begin(self, "passive", leisure, id, "回合开始")
		sub += Base.amount(active, Base.Effect.LEISURE)
		journal.finish(self)
	for cause in tea.get(round_no, []):
		if id != cause.by:
			var effect := journal.begin(self, "passive", cause.card, id, "商店弃置后的下一轮")
			journal.entries[effect].origin = cause.origin
			sub = maxi(0, sub - 1)
			journal.finish(self)
			journal.entries[cause.origin].deferred_state = "applied"
			journal.dirty[cause.origin] = true
	players[id].used.clear()
	if enabled("休闲时光"):
		players[id].used["休闲时光"] = true


func spend(cost: String) -> void:
	match cost:
		MAIN: main -= 1
		SUB: sub -= 1
		SUBSTITUTE:
			journal.begin(self, "passive", find_card(active,"紧凑时刻表"), turn, "以次要动作代替主要动作")
			sub -= 1
			journal.finish(self)
			players[turn].used["紧凑时刻表"] = true
		FREE: pass
		_: assert(false, "未知动作")
	assert(main >= 0 and sub >= 0)
