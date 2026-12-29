extends RefCounted

const ROSTER = preload("res://characters/roster.tres")
const PILES := [
	preload("res://deck/base_deck.tres"),
	preload("res://deck/wild_deck.tres"),
	preload("res://deck/tech_deck.tres"),
	preload("res://deck/myst_deck.tres"),
	preload("res://deck/shop_deck.tres"),
	preload("res://deck/treasure_deck.tres"),
	preload("res://deck/collection_deck.tres"),
]
const STAGE := 12
const BASE := 0
const WILD := 1
const TECH := 2
const MYST := 3
const SHOP := 4
const TREASURE := 5
const COLLECTION := 6
const PLANES := ["休息位面", "自然位面", "科技位面", "神秘位面"]
const DECKS := ["基地事件", "自然事件", "科技事件", "神秘事件", "道具", "宝物", "藏品"]
const STATS := ["体能", "脑力", "意志"]
const MONEY := 0
const RESOURCES := ["通货", "原石", "荒野结晶", "芯片", "能源核心", "魔尘", "奥术水晶"]
const BASIC := [1, 3, 5]
const ADVANCED := [2, 4, 6]
const VOYAGE := ["旅人之花", "旅人之歌", "旅人之剑"]


const GROUPS := {
	0: [2, 6, 10, 132, 139, 210, 222, 322, 329, 446, 458, 491, 496, 501, 506, 720, 724, 728, 745],
	5: [14, 145, 562, 567, 572, 577],
	6: [126, 172, 532, 537, 641, 645, 649, 653, 657, 690, 806],
	8: [511, 516, 521, 526, 552, 582, 588, 593, 603, 623, 634],
	9: [542, 547, 598, 608, 613, 618, 629],
	10: [661, 665, 669, 673, 677, 681, 685, 694, 698],
	11: [186, 191, 196, 235, 304, 309, 314, 357, 428, 433, 438, 481, 557, 704, 708, 712, 716, 732, 736, 740, 749, 753],
	12: [151, 158, 165, 179, 204, 216, 228, 807],
	13: [244, 250, 256, 263, 269, 276, 283, 290, 297, 336, 343, 350, 805, 808],
	14: [366, 372, 378, 385, 392, 399, 406, 414, 421, 452, 466, 473, 801, 802, 803, 804, 809, 810],
	15: [24, 29, 34, 39, 64, 89, 99],
	16: [19, 44, 49, 54, 79, 94],
	17: [59, 69, 74, 84, 104, 109, 114, 119],
}

static var ROLES := _roles()
static var CARDS := _cards()


static func phase(source: int) -> int:
	for group in GROUPS:
		if source in GROUPS[group]:
			return group
	return 0


static func _roles() -> Array:
	var list := []
	for role in ROSTER.characters:
		assert(role.id == list.size())
		list.append({
			"name": role.name, "source": role.source, "stage": phase(role.source), "skill": role.skill,
			"flavor": role.description, "stats": [role.Str, role.Int, role.Wil],
		})
	return list


# 唯一数据源为原生资源。组牌时只索引副本，不复制或修改原件。
static func _cards() -> Dictionary:
	var index := {}
	for deck in PILES.size():
		for data: CardStats in PILES[deck].cards:
			if index.has(data.source):
				assert(index[data.source].asset == data and index[data.source].deck == deck)
				index[data.source].copies += 1
				continue
			var row := {
				"asset": data, "deck": deck, "name": data.name, "flavor": data.description,
				"stage": phase(data.source), "copies": 1,
			}
			if data is EventCardStats:
				row.options = data.options.map(func(o): return str(o))
			elif data is ItemStats:
				row.effect = data.effect
			elif data is BaseEventStats:
				row.effect = data.details if data.details else data.description
			index[data.source] = row
	return index


# 副本号最后一位按原稿条目的份数从 0 起排。用整数即可在网络和牌堆间传递。
static func cards_in(deck: int, stage := STAGE) -> Array:
	var ids := []
	for key in CARDS:
		var data: Dictionary = CARDS[key]
		if data.deck == deck and data.stage <= stage:
			for copy in data.copies:
				ids.append(key * 10 + copy)
	return ids


static func valid(id: int) -> bool:
	return id > 0 and CARDS.has(id / 10) and id % 10 < CARDS[id / 10].copies


static func card(id: int) -> Dictionary:
	return CARDS[id / 10]


static func title(id: int) -> String:
	return card(id).name


static func description(id: int) -> String:
	var data := card(id)
	if not data.has("options"):
		return data.effect
	var lines := PackedStringArray()
	for i in data.options.size():
		lines.append("%s. %s" % [char(65 + i), data.options[i]])
	return "\n".join(lines)


static func role_id(role_name: String) -> int:
	for i in ROLES.size():
		if ROLES[i].name == role_name:
			return i
	return -1


static func roles(stage := STAGE) -> Array:
	var ids := []
	for i in ROLES.size():
		if ROLES[i].stage <= stage and ROLES[i].name != "绵羊":
			ids.append(i)
	return ids


static func character(index: int):
	return ROSTER.characters[index]


static func quotes(id: int, sale: bool) -> Array:
	var prices := []
	var shop: ShopCardStats = card(id).asset
	var divisor: int = card(7200).asset.amount if sale else 1
	for quote in shop.cost.get_quotes(divisor):
		var cost := [0, 0, 0, 0, 0, 0, 0]
		for kind in quote:
			cost[kind] = quote[kind]
		prices.append(cost)
	return prices


static func price_text(amounts: Array) -> String:
	var text := PackedStringArray()
	for i in amounts.size():
		if amounts[i]:
			text.append("%s×%d" % [RESOURCES[i], amounts[i]])
	return " + ".join(text) if text.size() > 0 else "免费"


static func prices(id: int, sale: bool) -> String:
	var text := PackedStringArray()
	for cost in quotes(id, sale):
		text.append(price_text(cost))
	return " / ".join(text)


static func afford(stock: Array, amounts: Array) -> bool:
	if stock.size() != amounts.size():
		return false
	for i in amounts.size():
		if not amounts[i] is int or amounts[i] < 0 or amounts[i] > stock[i]:
			return false
	return true


static func points(card_id: int) -> int:
	var asset = card(card_id).asset
	return asset.points if asset is ItemStats else 0


static func breakdown(player: Dictionary) -> Dictionary:
	var r: Array = player.wallet
	var combo := mini(int(r[3] / 2), r[4])
	var leftovers: int = r[3] - 2 * combo
	var out := {
		"通货": int(r[0] / 10), "自然": 5 * r[1] + 30 * r[2],
		"科技": 20 * combo + 3 * leftovers + 5 * (r[4] - combo),
		"神秘": r[5] * (1 + r[6]), "物品": 0,
	}
	for id in player.bag:
		out["物品"] += points(id)
		if title(id) == "安卓之心":
			out["科技"] += 2 * leftovers
	return out


static func score(player: Dictionary) -> int:
	var total := 0
	for part in breakdown(player).values():
		total += part
	return total
