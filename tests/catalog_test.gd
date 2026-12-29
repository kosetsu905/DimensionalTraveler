extends Node

const C = preload("res://deck/catalog.gd")
const Table = preload("res://scenes/game/table.gd")
const MEMBERS = [{"id": 41, "name": "一"}, {"id": 72, "name": "二"}, {"id": 83, "name": "三"}, {"id": 96, "name": "四"}]


# 由原稿的段落号、名称、份数和选项数提取。价格按通货、自然、科技、神秘排序。
# 此表仅用于测试，不参与游戏组牌。
const ORIGINAL_ROLES := {
	2: ["蓝眼员工", [8, 12, 4]],
	6: ["红衣员工", [5, 7, 12]],
	10: ["黄毛员工", [12, 3, 9]],
	14: ["冒险家", [8, 8, 8]],
	19: ["盗宝者", [5, 5, 4]],
	24: ["贵族小姐", [4, 8, 7]],
	29: ["徒步者", [8, 3, 5]],
	34: ["商人", [5, 8, 5]],
	39: ["猎人", [6, 6, 3]],
	44: ["预言家", [1, 9, 8]],
	49: ["钟表匠", [4, 7, 7]],
	54: ["窥视者", [5, 4, 9]],
	59: ["分配师", [5, 7, 6]],
	64: ["拾荒者", [9, 6, 5]],
	69: ["狂战士", [8, 4, 4]],
	74: ["熊孩子", [6, 5, 7]],
	79: ["黑客", [3, 10, 3]],
	84: ["潜入者", [5, 6, 5]],
	89: ["炼金术士", [4, 6, 8]],
	94: ["轮回者", [3, 5, 7]],
	99: ["机械猫娘", [6, 9, 7]],
	104: ["野营家", [8, 6, 5]],
	109: ["镜中人", [3, 3, 3]],
	114: ["魔术师", [5, 8, 7]],
	119: ["绵羊", [4, 2, 3]],
}
const ORIGINAL_PILES := [
	{  # 基地
		704: ["物流网络优化", 1],
		708: ["大航海时代", 1],
		712: ["穿梭机普及化", 1],
		716: ["紧急传送", 1],
		720: ["清仓大甩卖", 1],
		724: ["休闲时光", 1],
		728: ["放松香氛", 1],
		732: ["紧凑时刻表", 1],
		736: ["商业区扩建", 1],
		740: ["灾害追踪系统", 1],
		745: ["奖金发放", 2],
		749: ["宝物盲盒", 2],
		753: ["商店大派送", 2],
	},
	{  # 自然
		126: ["文明的废墟", 1, 2],
		132: ["神秘图腾", 1, 3],
		139: ["坠落的陨石", 1, 2],
		145: ["深海的珍珠", 1, 2],
		151: ["鼹鼠的馈赠", 1, 3],
		158: ["錾纹陶片", 1, 3],
		165: ["黑潮", 1, 3],
		172: ["猛犸象墓场", 1, 3],
		179: ["光中的精灵", 1, 3],
		186: ["穿越时空的旅人", 1, 1],
		191: ["来自基地的讯息", 1, 1],
		196: ["基地选举", 1, 3],
		204: ["漆黑的山洞", 2, 2],
		210: ["与恐龙相遇", 2, 2],
		216: ["安全的营地", 2, 2],
		222: ["海上风暴", 2, 2],
		228: ["神奇的树洞", 2, 3],
		235: ["位面休息站", 2, 3],
	},
	{  # 科技
		244: ["位面监视器", 1, 2],
		250: ["虫洞", 1, 2],
		256: ["时空乱流", 1, 3],
		263: ["外星人方碑", 1, 2],
		269: ["秘密暗网", 1, 3],
		276: ["赛博管理中心", 1, 3],
		283: ["异星垃圾场", 1, 3],
		290: ["环宇交响乐团", 1, 3],
		297: ["爷爷的古董店", 1, 3],
		304: ["穿越时空的旅人", 1, 1],
		309: ["来自基地的讯息", 1, 1],
		314: ["基地选举", 1, 3],
		322: ["黑客攻击", 2, 3],
		329: ["机械废墟回收", 2, 3],
		336: ["星际走私者", 2, 3],
		343: ["反重力赛车", 2, 3],
		350: ["秘密集会", 2, 3],
		357: ["位面休息站", 2, 3],
	},
	{  # 神秘
		366: ["与古神的交易", 1, 2],
		372: ["无人的房间", 1, 2],
		378: ["混沌法阵", 1, 3],
		385: ["幽灵集市", 1, 3],
		392: ["哭泣的少女", 1, 3],
		399: ["猎杀魔女之人", 1, 3],
		406: ["黑袍巫师的商店", 1, 4],
		414: ["黑湖", 1, 3],
		421: ["天使的庇佑", 1, 3],
		428: ["穿越时空的旅人", 1, 1],
		433: ["来自基地的讯息", 1, 1],
		438: ["基地选举", 1, 3],
		446: ["异界避难所", 2, 2],
		452: ["女巫占卜", 2, 2],
		458: ["魔典的诱惑", 2, 4],
		466: ["鲜血祭坛", 2, 3],
		473: ["魔女的委托", 2, 4],
		481: ["位面休息站", 2, 3],
	},
	{  # 商店
		491: ["额外联络器-α", 1, "通货×10 + 原石×1"],
		496: ["额外联络器-β", 1, "通货×10 + 芯片×2"],
		501: ["额外联络器-γ", 1, "通货×10 + 魔尘×5"],
		506: ["额外联络器-ζ", 1, "通货×15"],
		511: ["货物打包袋", 1, "通货×7"],
		516: ["信号干扰器", 1, "通货×6"],
		521: ["绿色毒气瓶", 1, "通货×5 / 魔尘×1"],
		526: ["怪味红茶", 1, "通货×6"],
		532: ["魔法宝石", 2, "魔尘×10"],
		537: ["生长的结晶", 2, "通货×10"],
		542: ["分支预测机", 2, "芯片×2 / 通货×8"],
		547: ["重置U盘", 2, "芯片×1 / 通货×4"],
		552: ["位面吸引胶囊", 2, "奥术水晶×1 / 能源核心×1 / 通货×10"],
		557: ["关键选票", 2, "通货×12"],
		562: ["运动饮料", 2, "通货×4"],
		567: ["十个胡桃", 2, "通货×4"],
		572: ["速溶咖啡", 2, "通货×4"],
		577: ["蓝牛功能饮料", 2, "通货×8"],
		582: ["捕兽陷阱", 2, "通货×8 / 原石×1"],
		588: ["资源虹吸器", 3, "通货×5"],
		593: ["空间口袋", 3, "魔尘×4 / 通货×8"],
		598: ["迟刻怀表", 3, "通货×3 / 原石×1 / 芯片×1 / 魔尘×1"],
		603: ["护身符", 3, "通货×8"],
		608: ["万花筒", 3, "通货×6 / 魔尘×2"],
		613: ["回溯立方", 3, "通货×8 + 原石×1 / 通货×8 + 芯片×1 / 通货×8 + 魔尘×3"],
		618: ["重置U盘", 3, "芯片×1 / 通货×4"],
		623: ["礼物包装盒", 3, "通货×4"],
		629: ["穿梭加速机", 4, "通货×5"],
		634: ["彩票超级大奖", 4, "通货×10"],
	},
	{  # 宝物
		641: ["智慧头饰", 1],
		645: ["高强度外骨骼", 1],
		649: ["坚定项链", 1],
		653: ["微型刷石机", 1],
		657: ["安卓之心", 1],
		661: ["彗星的拖尾", 1],
		665: ["易碎星星", 1],
		669: ["胜利者奖杯", 1],
		673: ["蜥蜴尾巴", 1],
		677: ["贤者十字架", 1],
		681: ["后悔药", 1],
		685: ["任意门", 1],
		690: ["七色水晶", 2],
		694: ["储物戒指", 2],
		698: ["高利贷款单", 2],
	},
	{  # 藏品
		801: ["受诅咒的黄金手环", 1],
		802: ["受诅咒的钱袋", 1],
		803: ["受诅咒的透镜", 1],
		804: ["受诅咒的佩刀", 1],
		805: ["乐团指挥棒", 1],
		806: ["象牙硬币", 1],
		807: ["旅人之花", 1],
		808: ["旅人之歌", 1],
		809: ["旅人之剑", 1],
		810: ["旅人的记忆", 1],
	},
]


func compare_sources() -> void:
	assert(ORIGINAL_ROLES.size() == C.ROLES.size())
	for index in C.ROLES.size():
		var r: Dictionary = C.ROLES[index]
		assert(ORIGINAL_ROLES[r.source] == [r.name, r.stats], r.name)
		assert(C.role_id(r.name) == index)
		assert((index in C.roles()) == (r.name != "绵羊"))
		assert(r.source < 14 or not r.skill.is_empty(), r.name)
	var seen := {}
	for deck in ORIGINAL_PILES.size():
		for source in ORIGINAL_PILES[deck]:
			var row: Array = ORIGINAL_PILES[deck][source]
			assert(C.CARDS.has(source) and not seen.has(source), str(row))
			seen[source] = true
			var card: Dictionary = C.CARDS[source]
			assert([card.name, card.copies, card.deck] == [row[0], row[1], deck], str(row))
			if deck in [C.WILD, C.TECH, C.MYST]:
				assert(card.options.size() == row[2] and card.options.all(func(o): return o.length() > 0), row[0])
			else:
				assert(not card.effect.is_empty(), row[0])
			if deck == C.BASE:
				assert(card.flavor and card.asset.brief and card.asset.details and card.effect != card.flavor)
			if deck == C.SHOP:
				assert(C.prices(source*10, false) == row[2], row[0])
	assert(seen.size() == C.CARDS.size())


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	compare_sources()
	var ids := {}
	var events := {}
	var options := 0
	assert(C.roles().size() == 24 and C.role_id("绵羊") not in C.roles())
	for deck in 7:
		var names := {}
		var group := C.cards_in(deck)
		assert(group.size() == [16, 24, 24, 24, 62, 18, 10][deck])
		var rows := 0
		for id in group:
			var card := C.card(id)
			assert(C.valid(id) and not ids.has(id) and card.deck == deck)
			ids[id] = true
			if not names.has(card.name) and card.has("options"):
				rows += card.options.size()
				if not events.has(card.name):
					options += card.options.size()
					events[card.name] = card.options
				assert(events[card.name] == card.options)
			names[card.name] = names.get(card.name, 0) + 1
			if deck == C.SHOP:
				assert(not C.quotes(id, false).is_empty())
				for price in C.quotes(id, false):
					assert(price.size() == 7 and price.min() >= 0)
		assert(rows == [0, 43, 47, 49, 0, 0, 0][deck])
		assert(names.size() == [13, 18, 18, 18, 28, 15, 10][deck])
		if deck == C.SHOP:
			assert(names["重置U盘"] == 5)
	assert(not C.valid(0) and not C.valid(5472) and not C.valid(-1))
	assert(events.size() == 46 and options == 123 and ids.size() == 178)
	assert(C.quotes(6130, true).size() == 3)
	assert(C.quotes(5980, false).size() == 4)
	assert(C.quotes(5060, true)[0][0] == 7)
	assert(C.quotes(5060, false)[0][0] == 15)
	for seed_value in 20:
		var game := Table.new()
		assert(not game.setup(MEMBERS, {41: 0, 72: 1, 83: 0, 96: 3}, seed_value))
		assert(game.setup(MEMBERS, {41: 0, 72: 1, 83: 2, 96: 3}, seed_value))
		assert(game.shelf.size() == 3 and game.piles[C.SHOP].size() == 59)
		var previous := 21
		for id in game.order:
			assert(game.initiative[id] < previous)
			previous = game.initiative[id]
			var p: Dictionary = game.players[id]
			game.start_actions(id)
			assert(p.stats == p.limits and p.tokens == ["通讯器"] and p.wallet[0] == 10)
			assert(game.main == 2 and game.sub == 3 and p.plane == C.BASE)
			game.give_token(id, "通讯器")
			assert(p.tokens == ["通讯器"])
			p.wallet = [0, 0, 0, 7, 2, 0, 0]
			assert(C.score(p) == 49)
			p.wallet = [0, 0, 0, 0, 0, 10, 4]
			assert(C.score(p) == 50)
		for deck in 7:
			var size_before: int = game.piles[deck].size()
			for i in size_before:
				game.discard(game.draw(deck))
			assert(game.draw(deck, false) == -1)
			assert((game.draw(deck) > 0) == (deck in [1,2,3]))
		game.free()
	print("Catalog 121 source rows, 178 cards, 123 options, 24 roles, 20 setups OK")
	get_tree().quit()
