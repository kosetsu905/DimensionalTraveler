extends Node

# 运行 godot --headless --path . res://tests/base_events_test.tscn
# 两个对局场景只交换序列化消息，不加入 Steam 房间，也不向真实玩家发包。
const GAME := preload("res://scenes/game/game.tscn")
const Game := preload("res://scenes/game/game.gd")
const BLUE := 101
const RED := 202
const BONUS := 1001
const LEISURE := 1002
const CLEARANCE := 1003
const AROMA := 1004
const FIXED := {
	"kind": "setup", "rolls": {BLUE: 20, RED: 1}, "shop": [3, 0, 1, 2],
	"exploration": {1: [1, 3, 2, 0, 2, 3], 2: [0, 1, 0, 1], 3: [1, 1, 0, 0]},
	"reshuffle_seed": 1122
}


class TestPeer extends "res://global/steamworks.gd":
	var outbox: Array[PackedByteArray] = []
	var fixed_setup := false

	func send_match_message(data: Dictionary) -> void:
		if fixed_setup and data.kind == "setup":
			data = FIXED.duplicate(true)
		super.send_match_message(data)

	func send_p2p_packet(_target: int, packet: Dictionary) -> void:
		outbox.append(var_to_bytes(packet))

	func deliver_to(other: TestPeer) -> void:
		while not outbox.is_empty():
			other._receive_match_message(STEAM_ID, bytes_to_var(outbox.pop_front()))


var host: Game
var guest: Game
var a: TestPeer
var b: TestPeer
var checks := 0
var failures := 0


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		get_tree().quit(1)
		return
	_run.call_deferred()


func _run() -> void:
	await _fixed_game()
	_close_pair()
	_random_game()
	_close_pair()
	_early_steps()
	_out_of_order()
	_late_aroma()
	_skips_and_finish()
	_return_paths()
	_purchases()
	_retry_choice()
	_reshuffle()
	print("Base events: %d checks, %d failures" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)


func _check(label: String, actual, expected) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		push_error("%s  预期 %s，实际 %s" % [label, expected, actual])


func _peer(id: int, fixed: bool) -> TestPeer:
	var peer := TestPeer.new()
	peer.match_host = BLUE
	peer.match_id = "test"
	peer.STEAM_ID = id
	peer.fixed_setup = fixed
	peer.lobby_members = [{"id": BLUE, "name": "蓝眼"}, {"id": RED, "name": "红衣"}]
	peer.selected_characters = {
		BLUE: preload("res://characters/BlueEyes.tres").to_dict(),
		RED: preload("res://characters/RedCloth.tres").to_dict()
	}
	return peer


func _open_pair(order: Array = [BONUS, BONUS, LEISURE, AROMA, CLEARANCE]) -> void:
	a = _peer(BLUE, not order.is_empty())
	b = _peer(RED, false)
	host = GAME.instantiate()
	guest = GAME.instantiate()
	host.network = a
	guest.network = b
	add_child(host)
	if not order.is_empty():
		host.base_events._deck.cards.clear()
		for id in order:
			host.base_events._deck.add_card(host.base_events._catalog[id])
	var initial: Dictionary = bytes_to_var(a.outbox[0])
	_check("开局不公布休息牌序", initial.data.keys(), FIXED.keys())
	a.deliver_to(b)  # 模拟客机仍在切换场景
	add_child(guest)
	_check("缓存开局消息", guest.turn_order, host.turn_order)
	_check("客机不抽牌", guest.base_events.draw_for_round(2), -1)
	_check("新局没有持续效果", guest.base_events.active.size(), 0)
	_check("休息牌堆原件保持完整", guest.base_deck.cards.size(), 5)


func _close_pair() -> void:
	host.free()
	guest.free()
	a.free()
	b.free()


func _sync() -> void:
	b.deliver_to(a)
	a.deliver_to(b)
	_check("双方回合进度", [guest.turn, guest.current_player, guest.phase, guest._next_step],
		[host.turn, host.current_player, host.phase, host._next_step])
	_check("双方剩余动作", [guest.main_action_cnt, guest.sub_action_cnt],
		[host.main_action_cnt, host.sub_action_cnt])
	for id in [BLUE, RED]:
		_check("双方角色数值", guest.player_characters[id].to_dict(), host.player_characters[id].to_dict())
	_check("双方基地事件", guest.base_events.history, host.base_events.history)


func _press(game: Game, path: String) -> void:
	var button: Button = game.get_node(path)
	_check(path + " 可用", button.is_visible_in_tree() and not button.disabled, true)
	button.pressed.emit()
	_sync()


func _end() -> void:
	_press(host if host.current_player == BLUE else guest, "ActionMenu/EndTurnButton")


func _explore(card_name: String, option: int) -> void:
	_press(host, "ActionMenu/ExploreButton")
	_press(host, "CostMenu/MainActionButton")
	_check("探索牌", host.event_now.name, card_name)
	var button: Button = host.get_node("ExploreMenu").get_child(option)
	_check("选项可选", not button.disabled, true)
	button.pressed.emit()
	_sync()


func _fixed_game() -> void:
	_open_pair()
	var blue: CharacterStats = host.player_characters[BLUE]
	var red: CharacterStats = guest.player_characters[RED]
	_press(host, "ActionMenu/TeleportButton")
	_press(host, "TeleportMenu/TeleportTechButton")
	_press(host, "CheckShopButton")
	host._back()
	_check("查看后保留选择", host.get_node("CostMenu").visible, true)
	_press(host, "CostMenu/Back")
	_press(host, "TeleportMenu/Back")
	_check("取消传送", [host._next_step, blue.plane], [0, 0])
	_check("第一轮不翻牌", host.base_events.history.size(), 0)
	_check("初始动作", [host.main_action_cnt, host.sub_action_cnt], [2, 3])
	_check("初始货架原价", host.get_node("Shop").cards[0].cost_label.text, "花费： 通货×15")
	_press(host, "ActionMenu/TeleportButton")
	_press(host, "TeleportMenu/TeleportWildButton")
	_press(host, "CostMenu/SubActionButton")
	_explore("坠落的陨石", 0)
	_explore("海上风暴", 0)
	_check("第一轮战利品", [blue.Str_current, blue.wild_crystal, blue.raw_stone], [3, 1, 2])
	_end()
	_end()
	_check("第一张奖金", [blue.currency, red.currency], [30, 30])
	_check("奖金不进入持续栏", host.get_node("BaseEvents").visible, false)
	_explore("与恐龙相遇", 1)
	_press(host, "ActionMenu/TeleportButton")
	_press(host, "CostMenu/SubActionButton")
	_press(host, "ActionMenu/RechargeButton")
	_press(host, "CostMenu/SubActionButton")
	_press(host, "ActionMenu/TeleportButton")
	_press(host, "TeleportMenu/TeleportMystButton")
	_press(host, "CostMenu/SubActionButton")
	_explore("魔典的诱惑", 0)
	_check("第二轮动作耗尽", [host.main_action_cnt, host.sub_action_cnt], [0, 0])
	_check("第二轮状态", [blue.Str_current, blue.Wil_current, blue.raw_stone, blue.arcane_dust], [2, 2, 3, 8])
	_end()
	_end()
	_check("第二张奖金", [blue.currency, red.currency], [50, 50])
	_end()
	_end()
	_check("第四轮先手", [host.main_action_cnt, host.sub_action_cnt], [2, 4])
	_end()
	_check("第四轮后手", [guest.main_action_cnt, guest.sub_action_cnt], [2, 4])
	_end()
	_check("神秘位面不触发回合恢复", blue.Str_current, 2)
	_explore("魔典的诱惑", 0)
	_check("倒下后先结清奖励、回满意志，再触发香氛",
		[blue.arcane_dust, blue.Wil_current, blue.Str_current, blue.exhausted], [16, 4, 4, true])
	_check("倒下自动换人", host.current_player, RED)
	_end()
	_check("休整再触发香氛，直接跳过行动", [blue.Str_current, blue.exhausted, host.current_player],
		[6, false, RED])
	_check("休整者无菜单", host.get_node("ActionMenu").visible, false)
	_check("持续效果共存", host.base_events.active.size(), 3)
	await get_tree().process_frame
	await get_tree().process_frame
	var effects: GridContainer = host.get_node("BaseEvents/Content/Effects")
	_check("持续栏装下全部效果", host.get_node("BaseEvents").get_global_rect().encloses(effects.get_global_rect()) and host.get_global_rect().encloses(host.get_node("BaseEvents").get_global_rect()), true)
	_check("三行持续效果", effects.get_child_count(), 6)
	for i in 3:
		_check("生效顺序", effects.get_child(2 * i).text, ["休闲时光", "放松香氛", "清仓大甩卖"][i])
	_press(host, "CheckShopButton")
	_check("旁观查看折扣", host.get_node("Shop").cards[0].cost_label.text, "花费： 通货×7")
	_press(host, "Shop/BackToGameButton")
	_press(guest, "ActionMenu/ShoppingButton")
	var zeta: ShopCard = guest.get_node("Shop").cards[0]
	_check("折后可以购买", zeta.action_button.disabled, false)
	zeta.action_button.pressed.emit()
	_press(guest, "CostMenu/Back")
	_check("跳过唯一付款方式返回商店", guest.get_node("Shop").visible, true)
	zeta.action_button.pressed.emit()
	_check("显示次要动作上限", guest.get_node("CostMenu/SubActionButton").text, "次要动作 4/4")
	_press(guest, "CostMenu/SubActionButton")
	_check("购买后余额与动作", [red.currency, guest.sub_action_cnt], [43, 3])
	_check("补货保持折扣", "通货×5" in guest.get_node("Shop").cards[0].cost_label.text, true)
	_end()
	_check("只结算六轮", [host.turn, host.phase, host.base_events.history.size()], [6, Game.Phase.FINISHED, 5])
	_check("终局比分", [blue.calculate_score(), red.calculate_score()], [66, 4])
	for game in [host, guest]:
		_check("胜者", game.log_container.get_child(-1).text, "胜者是 蓝眼")
	print("Fixed rounds: scores %d / %d, stamina %d, currency %d" % [
		blue.calculate_score(), red.calculate_score(), blue.Str_current, red.currency])


func _random_game() -> void:
	_open_pair([])
	for i in 12:
		_end()
	_check("随机局正常结算", host.phase, Game.Phase.FINISHED)
	_check("持续效果不重复叠加", host.base_events.sub_action_limit(), 4)
	_check("两次奖金", host.player_characters[BLUE].currency, 50)
	_check("抽完不重洗", host.base_events.draw_for_round(7), -1)
	_check("原始牌堆未被抽空", host.base_deck.cards.size(), 5)
	print("Random rounds: ", host.base_events.history.values().map(func(card): return card.name))


func _reveal(round_no: int, id: int) -> Dictionary:
	return {"match_id": "test", "data": {"kind": "base_revealed", "round": round_no, "card_id": id}}


func _step(round_no: int, seat: int, seq: int, op: String, args := {}) -> Dictionary:
	return {"match_id": "test", "data": {"kind": "step", "round": round_no,
		"seat": seat, "seq": seq, "op": op, "args": args}}


func _action(game: Game, name: String, cost := Game.SUB) -> void:
	game._submit_step("action", {"action": name, "cost": cost})
	_sync()


func _early_steps() -> void:
	var late := _peer(RED, false)
	late.match_id = ""
	var stale := _step(1, 0, 0, "end")
	stale.match_id = "previous"
	late._receive_match_message(BLUE, stale)
	late._receive_match_message(RED, _step(1, 0, 0, "end"))
	late._receive_match_message(BLUE, _step(1, 0, 0, "action", {"action": "传送自然位面", "cost": Game.SUB}))
	late.match_id = "test"
	late._receive_match_message(BLUE, {"match_id": "test", "data": FIXED})
	var game: Game = GAME.instantiate()
	game.network = late
	add_child(game)
	_check("开局前先到的操作按本局座次校验", [game.current_player, game.sub_action_cnt,
		game.player_characters[BLUE].plane], [BLUE, 2, CharacterStats.PlaneType.WILDLANDS])
	game.free()
	late.free()


func _out_of_order() -> void:
	_open_pair()
	var go := {"action": "传送自然位面", "cost": Game.SUB}
	var old := _reveal(2, AROMA)
	old.match_id = "previous"
	b._receive_match_message(BLUE, old)
	b._receive_match_message(RED, _reveal(2, AROMA))
	b._receive_match_message(RED, _step(1, 0, 0, "end"))
	b._receive_match_message(BLUE, _step(1, 0, 1, "end"))
	_check("错发件人和未来操作均不抢先", guest.current_player, BLUE)
	b._receive_match_message(BLUE, _step(1, 0, 0, "action", go))
	_check("按序执行后换人", guest.current_player, RED)
	host._submit_step("action", go)
	host._submit_step("end")
	_sync()  # 客机再收到同样的传送和结束回合，两次操作都应忽略
	guest._submit_step("end")
	_check("未翻牌时锁定操作", [guest.phase, guest.get_node("ActionMenu").visible],
		[Game.Phase.WAITING_FOR_EVENT, false])
	_sync()
	b._receive_match_message(BLUE, _reveal(2, BONUS))
	_check("重复翻牌不重复发钱", guest.player_characters[BLUE].currency, 30)
	_check("同轮抽牌不消耗下一张", host.base_events.draw_for_round(2), BONUS)
	_check("同轮只抽一次", host.base_events._deck.cards.size(), 4)
	b._receive_match_message(BLUE, _reveal(2, AROMA))
	a._receive_match_message(BLUE, _reveal(3, 404))
	_check("同轮牌号冲突", guest.phase, Game.Phase.SYNC_ERROR)
	_check("未知牌号", host.phase, Game.Phase.SYNC_ERROR)
	_close_pair()


func _weaken_red() -> void:
	for game in [host, guest]:
		var red: CharacterStats = game.player_characters[RED]
		red.set_plane(CharacterStats.PlaneType.MYSTIC)
		red.set_str_current(2)
		red.set_wil_current(2)
		red.delete_token("通讯器")
		game.show_action_menu()


func _late_aroma() -> void:
	_open_pair([BONUS, AROMA, LEISURE, CLEARANCE, BONUS])
	_end()
	_end()
	_end()
	_weaken_red()
	_press(guest, "ActionMenu/ExploreButton")
	_press(guest, "CostMenu/MainActionButton")
	var red: CharacterStats = guest.player_characters[RED]
	# 模拟观察端先收到第三轮的翻牌和先手动作，后收到第二轮末位的选项。
	b._receive_match_message(BLUE, _reveal(3, AROMA))
	var go := {"action": "传送科技位面", "cost": Game.SUB}
	b._receive_match_message(BLUE, _step(3, 0, 0, "action", go))
	_check("不得提前启用香氛", guest.base_events.active.size(), 0)
	guest._submit_step("choice", {"index": 0, "roll": 0})
	b.deliver_to(a)
	host._submit_step("action", go)
	_sync()
	_check("香氛在倒下之后揭示", [red.Str_current, red.exhausted, red.token], [2, true, ["通讯器"]])
	_check("先手操作只扣一次", guest.sub_action_cnt, 2)
	_end()
	_check("休整时首次恢复", [red.Str_current, red.exhausted, guest.turn], [4, false, 4])
	_close_pair()


func _skips_and_finish() -> void:
	_open_pair()
	_end()
	for game in [host, guest]:
		for character in game.player_characters.values():
			character.exhausted = true
	_end()
	_check("全员休整仍各得两次奖金", [host.turn, host.player_characters[BLUE].currency,
		host.player_characters[RED].currency], [3, 50, 50])
	for i in 7:
		_end()
	_weaken_red()
	_press(guest, "ActionMenu/ExploreButton")
	_press(guest, "CostMenu/MainActionButton")
	guest._submit_step("choice", {"index": 0, "roll": 0})
	_sync()
	var logs := host.log_container.get_child_count()
	b._receive_match_message(RED, _step(6, 1, 2, "end"))
	a._receive_match_message(BLUE, _reveal(6, BONUS))
	_check("末位倒下只结算一次", [host.phase, host.turn, host.log_container.get_child_count()],
		[Game.Phase.FINISHED, 6, logs])
	_check("无第七轮香氛", guest.player_characters[RED].Str_current, 4)
	_close_pair()


func _return_paths() -> void:
	_open_pair([AROMA, BONUS, LEISURE, CLEARANCE, BONUS])
	_end()
	for game in [host, guest]:
		var stats: CharacterStats = game.player_characters[BLUE]
		stats.set_str_current(1)
		stats.set_int_current(1)
		stats.set_wil_current(3)
		var item := preload("res://deck/shop_cards/extra_communicator_zeta.tres")
		stats.add_item(item.name)
		game.player_items[BLUE].append(item)
	_end()
	var blue: CharacterStats = host.player_characters[BLUE]
	_check("基地开局且封顶", [blue.Str_current, blue.Int_current, blue.Wil_current], [3, 3, 4])
	_action(host, "传送自然位面")
	_action(host, "传送休息位面")
	host._return_to_base(BLUE)
	_check("通讯器返航且重复设置不恢复", [blue.Str_current, blue.Int_current, blue.token], [5, 5, []])
	_action(host, "传送科技位面")
	_press(host, "ActionMenu/UseItemButton")
	host.get_node("Item").cards[0].action_button.pressed.emit()
	_sync()
	_check("唯一动作仍需确认", [host.get_node("CostMenu").visible, blue.item.size(), host.main_action_cnt], [true, 1, 2])
	var seq := host._next_step
	_press(host, "CostMenu/Back")
	_check("返回使用列表", host.get_node("Item").visible, true)
	_press(host, "Item/BackToGameButton")
	_check("取消不发消息不扣动作", [host._next_step, blue.item.size(), host.main_action_cnt], [seq, 1, 2])
	_press(host, "ActionMenu/UseItemButton")
	host.get_node("Item").cards[0].action_button.pressed.emit()
	_press(host, "CostMenu/MainActionButton")
	_check("联络器确认返航", [blue.Str_current, blue.item.size(), host.main_action_cnt], [7, 0, 1])
	_action(host, "传送神秘位面", Game.MAIN)
	var teleport := EventCardEffect.new()
	teleport.type = EventCardEffect.Type.PLANE
	teleport.plane = EventCardEffect.PlaneType.SANCTUARY
	var effects: Array[EventCardEffect] = [teleport]
	for game in [host, guest]:
		game.apply_effect(BLUE, effects)
	_check("事件返航", [blue.Str_current, blue.Int_current], [8, 9])
	_close_pair()


func _purchases() -> void:
	_open_pair([CLEARANCE, LEISURE, BONUS, AROMA, BONUS])
	_end()
	_end()
	var blue: CharacterStats = host.player_characters[BLUE]
	var item: ShopCard = host.get_node("Shop").cards[0]
	var alpha: ShopCard = host.get_node("Shop").cards[1]
	for game in [host, guest]:
		game.player_characters[BLUE].change_currency(-4)
		game.show_action_menu()
	_check("六通货买不起", item.can_afford(blue), false)
	_check("无原石买不起α", alpha.can_afford(blue), false)
	_check("不可购买时隐藏入口", host.get_node("ActionMenu/ShoppingButton").visible, false)
	var purchase := {"action": "购买" + item.shop_card.name, "cost": Game.SUB,
		"card_id": 3, "slot": 0, "payment": {0: 7}}
	host._submit_step("action", purchase)
	_sync()
	_check("余额不足不扣费", [host.sub_action_cnt, blue.currency, item.shop_card.id], [3, 6, 3])
	for game in [host, guest]:
		game.player_characters[BLUE].change_currency(1)
		game.show_action_menu()
	for invalid in [{"slot": 1}, {"card_id": 0}, {"payment": {0: 1}}, {"cost": "无"}]:
		host._submit_step("action", purchase.merged(invalid, true))
		_sync()
	_check("过期货架或错误报价不收费不补货", [host.sub_action_cnt, blue.currency, item.shop_card.id], [3, 7, 3])
	_check("恰好七通货可买", item.can_afford(blue), true)
	host._submit_step("action", purchase)
	_sync()
	_check("实际扣七通货", [blue.currency, host.sub_action_cnt], [0, 2])
	for game in [host, guest]:
		game.player_characters[BLUE].change_currency(5)
		game.player_characters[BLUE].change_raw_stone(1)
		game.show_action_menu()
	_check("α混合价格", alpha.get_affordable_options(blue), [{1: 1, 0: 5}])
	_press(host, "ActionMenu/ShoppingButton")
	alpha.action_button.pressed.emit()
	_press(host, "CostMenu/SubActionButton")
	_check("混合扣费和售罄移除", [blue.currency, blue.raw_stone, host.get_node("Shop").cards.size()], [0, 0, 2])
	var five := ShopCardCost.new()
	five.amount = 5
	var either := ShopCardCost.new()
	either.type = ShopCardCost.Type.OR
	either.children.assign([five, preload("res://deck/shop_cards/extra_communicator_zeta.tres").cost])
	var both := ShopCardCost.new()
	both.type = ShopCardCost.Type.AND
	both.children.assign([five, either])
	_check("先合并再逐项取整", both.get_quotes(2), [{0: 5}, {0: 10}])
	_check("原价不变", both.get_quotes(), [{0: 10}, {0: 20}])
	_close_pair()


func _retry_choice() -> void:
	_open_pair()
	_action(host, "传送科技位面")
	for game in [host, guest]:
		game.player_characters[BLUE].set_int_current(4)
	_press(host, "ActionMenu/ExploreButton")
	_press(host, "CostMenu/MainActionButton")
	host._submit_step("choice", {"index": 0, "roll": 10})
	_sync()
	_check("检定失败允许改选", host.phase, Game.Phase.CHOICE)
	_check("失败选项禁用", host.get_node("ExploreMenu").get_child(0).disabled, true)
	host._submit_step("choice", {"index": 1, "roll": 0})
	_sync()
	_check("改选不重复扣动作", [host.main_action_cnt, host.player_characters[BLUE].data_chip], [1, 1])
	_close_pair()


func _reshuffle() -> void:
	_open_pair()
	_action(host, "传送科技位面")
	for i in 5:
		if i == 2 or i == 4:
			_end()
			_end()
		_action(host, "探索", Game.MAIN)
		_check("洗回后探索牌一致", guest.event_now.id, host.event_now.id)
		host._submit_step("choice", {"index": 1, "roll": 0})
		_sync()
	var plane := CharacterStats.PlaneType.TECHNO
	_check("两端余牌顺序一致", guest._exploration[plane].cards, host._exploration[plane].cards)
	_check("只洗回探索牌", [host._exploration[plane].cards.size(), host._discard[plane].cards.size(),
		host.base_events._deck.cards.size()], [3, 1, 3])
	_close_pair()
