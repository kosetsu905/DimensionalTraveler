extends Control

@export var shop_deck: CardPile
@export var wild_deck: CardPile
@export var tech_deck: CardPile
@export var myst_deck: CardPile
@export var base_deck: CardPile

@onready var scroll_container = $Log
@onready var log_container = $Log/VBoxContainer

const CHARACTER_STATS_ITEM = preload("res://Item/CharacterStatsItem.tscn")
const PlaneType = CharacterStats.PlaneType
const MAIN := "主要动作"
const SUB := "次要动作"
const DESTINATIONS := {
	"传送自然位面": PlaneType.WILDLANDS,
	"传送科技位面": PlaneType.TECHNO,
	"传送神秘位面": PlaneType.MYSTIC,
}

enum Phase { SETUP, WAITING_FOR_EVENT, ACTION, CHOICE, FINISHED, SYNC_ERROR }

var network := Steamworks
var player_characters := {}
var player_items := {}
var base_events := BaseEventState.new()
var phase := Phase.SETUP
var turn_order := []
var turn := 1                # 全员各完成一次回合才进入下一轮
var current_turn_index := 0
var current_player := 0
var main_action_cnt := 0
var sub_action_cnt := 0
var _names := {}
var _exploration := {}
var _discard := {}
var _reshuffle_rng := RandomNumberGenerator.new()
var _before_setup: Array[Dictionary] = []
var _pending_steps := {}     # (轮次，座次，操作序号) -> 尚未执行的操作
var _next_step := 0
var _draining := false
var _failed_options := {}
var event_now: EventCardStats
var selected_action := ""
var pay_option: Dictionary = {}
var _shop_slot := -1
var _pages: Array[Dictionary] = []


func _back_button(menu: Control) -> void:
	var button := Button.new()
	button.name = "Back"
	button.text = "返回  ·  Esc"
	button.add_theme_font_size_override("font_size", 22)
	button.pressed.connect(_back)
	menu.add_child(button)


func _remember(page: Callable) -> void:
	_pages.append({"show": page, "action": selected_action, "slot": _shop_slot, "payment": pay_option})


func _back() -> void:
	for overlay in [$Item, $Shop]:
		if overlay.visible:
			overlay.hide()
			return
	if phase != Phase.ACTION or not is_my_turn():
		return
	if _pages.is_empty():
		show_action_menu()
		return
	var last := _pages.pop_back() as Dictionary
	_hide_menus()
	selected_action = last.action
	_shop_slot = last.slot
	pay_option = last.payment
	last.show.call()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()


func _ready() -> void:
	for menu in [$CostMenu, $RestMenu, $TeleportMenu]:
		_back_button(menu)
	_hide_menus()
	$BaseEvents.visibility_changed.connect(_layout_log)
	$BaseEvents.visible = false
	_layout_log()
	var bar: VScrollBar = scroll_container.get_v_scroll_bar()
	bar.changed.connect(_scroll_to_latest)
	bar.value_changed.connect(_remember_scroll)
	$RoundLabel.text = "准备对局"
	for item in $RoomMember/VBoxContainer.get_children():
		item.queue_free()
	for member in network.lobby_members:
		var id: int = member.id
		var character := CharacterStats.from_dict(network.selected_characters[id].duplicate(true))
		character.Str_current = character.Str
		character.Int_current = character.Int
		character.Wil_current = character.Wil
		player_characters[id] = character
		player_items[id] = []
		_names[id] = member.name
		add_log("%s 选择了角色 %s (%d/%d/%d)" % [member.name, character.name, character.Str, character.Int, character.Wil])
		var ins = CHARACTER_STATS_ITEM.instantiate()
		$RoomMember/VBoxContainer.add_child(ins)
		ins.setData(member)
		ins.character = character
		character.stats_changed.connect(ins.update_from_character)
		ins._init_from_character()
		ins.check_item_pressed.connect(_on_check_item_button_pressed)

	$Shop.purchase_done.connect(_on_shop_purchase_done)
	$Item.use_item_done.connect(_on_use_item_done)
	var is_host := network.match_host == network.STEAM_ID
	var error := base_events.setup(base_deck, is_host)
	if not error.is_empty():
		_sync_error(error)
		return
	# 对局中只改动副本的顺序和张数，下一局仍能取到完整的 .tres。
	shop_deck = _copy_deck(shop_deck)
	_exploration = {
		PlaneType.WILDLANDS: _copy_deck(wild_deck),
		PlaneType.TECHNO: _copy_deck(tech_deck),
		PlaneType.MYSTIC: _copy_deck(myst_deck),
	}
	for plane in _exploration:
		_discard[plane] = CardPile.new()
	network.match_message.connect(_on_match_message)
	network.flush_match_messages()
	if is_host:
		_send_setup()


func _layout_log() -> void:
	$Log.offset_bottom = -202 if $BaseEvents.visible else -12


func _copy_deck(source: CardPile) -> CardPile:
	var deck := CardPile.new()
	deck.cards.assign(source.cards)
	return deck


func _shuffled_ids(deck: CardPile) -> Array:
	var order := deck.cards.map(func(card): return card.id)
	order.shuffle()
	return order


func _send_setup() -> void:
	var rolls := range(1, 21)
	rolls.shuffle()
	var results := {}
	for id in player_characters:
		results[id] = rolls.pop_back()
	var orders := {}
	for plane in _exploration:
		orders[plane] = _shuffled_ids(_exploration[plane])
	# 休息牌堆始终留在房主端。探索牌堆后续洗回用一致的种子。
	network.send_match_message({
		"kind": "setup", "rolls": results, "shop": _shuffled_ids(shop_deck),
		"exploration": orders, "reshuffle_seed": randi()
	})


func _sync_deck(deck: CardPile, order: Array) -> bool:
	if order.size() != deck.cards.size():
		return false
	var by_id := {}
	for card in deck.cards:
		if not by_id.has(card.id):
			by_id[card.id] = []
		by_id[card.id].append(card)
	var arranged: Array[CardStats] = []
	for id in order:
		if not by_id.has(id) or by_id[id].is_empty():
			return false
		arranged.append(by_id[id].pop_back())
	deck.cards = arranged
	return true


func _receive_setup(data: Dictionary) -> void:
	if not data.get("rolls") is Dictionary or not data.get("shop") is Array or not data.get("exploration") is Dictionary or not data.get("reshuffle_seed") is int:
		_sync_error("开局信息不完整")
		return
	var rolls: Dictionary = data.rolls
	if rolls.size() != player_characters.size() or not rolls.has_all(player_characters.keys()):
		_sync_error("玩家名单不一致")
		return
	var seen_rolls := {}
	for roll in rolls.values():
		if not roll is int or roll < 1 or roll > 20 or seen_rolls.has(roll):
			_sync_error("先手骰点无效")
			return
		seen_rolls[roll] = true
	for plane in _exploration:
		var order = data.exploration.get(plane)
		if not order is Array or not _sync_deck(_exploration[plane], order):
			_sync_error("探索牌堆不一致")
			return
	if not _sync_deck(shop_deck, data.shop):
		_sync_error("商店牌堆不一致")
		return
	_reshuffle_rng.seed = data.reshuffle_seed
	var cards := []
	for i in mini(3, shop_deck.cards.size()):
		cards.append(shop_deck.draw_card())
	$Shop.set_cards(cards)
	turn_order = rolls.keys()
	turn_order.sort_custom(func(a, b): return rolls[a] > rolls[b])
	for id in turn_order:
		show_roll(_names[id], "d20", rolls[id])
	for step in _before_setup:
		_queue_step(step.sender, step.data)
	_before_setup.clear()
	begin_round()


var _follow_log := true


func _scroll_to_latest() -> void:
	if _follow_log:
		scroll_container.scroll_vertical = int(scroll_container.get_v_scroll_bar().max_value)


func _remember_scroll(_value: float) -> void:
	var bar: VScrollBar = scroll_container.get_v_scroll_bar()
	_follow_log = bar.value + bar.page >= bar.max_value - 1


func add_log(text:String):
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 22)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY

	log_container.add_child(label)

	_follow_log = true
	_scroll_to_latest.call_deferred()


func show_roll(steam_name: String, dice: String, roll: int):
	add_log("%s roll了 %s = %d" % [steam_name, dice, roll])


func show_message(text:String):
	add_log(text)


func show_explore(event_card: EventCardStats):
	add_log(event_card.name)
	add_log(event_card.description)
	add_log("选择一项：")
	for i in event_card.options.size():
		var option = event_card.options[i]
		var text = char("A".unicode_at(0) + i) + ". "
		text += option._to_string()
		add_log(text)


func _on_match_message(sender: int, data: Dictionary) -> void:
	if phase == Phase.FINISHED or phase == Phase.SYNC_ERROR or not player_characters.has(sender):
		return
	match data.get("kind"):
		"setup":
			if sender != network.match_host or phase != Phase.SETUP:
				return
			_receive_setup(data)
		"base_revealed":
			if sender != network.match_host:
				return
			if not data.get("round") is int or not data.get("card_id") is int:
				_sync_error("基地事件缺少轮次或编号")
				return
			var error := base_events.receive_reveal(data.round, data.card_id)
			if not error.is_empty():
				_sync_error(error)
				return
		"step":
			if phase == Phase.SETUP:
				_before_setup.append({"sender": sender, "data": data})
				return
			_queue_step(sender, data)
	_drain_messages()


func _submit_step(operation: String, args: Dictionary = {}) -> void:
	if not is_my_turn():
		return
	network.send_match_message({
		"kind": "step", "round": turn, "seat": current_turn_index, "seq": _next_step,
		"op": operation, "args": args
	})


func _queue_step(sender: int, data: Dictionary) -> void:
	if not data.get("round") is int or not data.get("seat") is int or not data.get("seq") is int:
		return
	if not data.get("args") is Dictionary or data.get("op") not in ["action", "choice", "end"]:
		return
	if data.op == "choice" and (not data.args.get("index") is int or not data.args.get("roll") is int):
		return
	if data.op == "action" and (not data.args.get("action") is String or not data.args.get("cost") is String):
		return
	if data.round < turn or data.round > BaseEventState.LAST_ROUND or data.seq < 0 or data.seq > 2147483647:
		return
	if data.seat < 0 or data.seat >= turn_order.size() or turn_order[data.seat] != sender:
		return
	var key := Vector3i(data.round, data.seat, data.seq)
	if key.x == turn and (key.y < current_turn_index or (key.y == current_turn_index and key.z < _next_step)):
		return
	if not _pending_steps.has(key):
		_pending_steps[key] = {"sender": sender, "op": data.op, "args": data.args}


# 本地发送会同步回调；连续休整、轮首翻牌都可能在一次收包中发生。
func _drain_messages() -> void:
	if _draining:
		return
	_draining = true
	while true:
		if phase == Phase.WAITING_FOR_EVENT:
			var event := base_events.resolve_round(turn, player_characters)
			if event == null:
				break
			_show_reveal(event)
			start_turn()
			continue
		if phase != Phase.ACTION and phase != Phase.CHOICE:
			break
		var key := Vector3i(turn, current_turn_index, _next_step)
		if not _pending_steps.has(key):
			break
		var step: Dictionary = _pending_steps[key]
		_pending_steps.erase(key)
		if step.sender != current_player:
			continue
		_next_step += 1
		match step.op:
			"end":
				if phase == Phase.ACTION:
					next_turn()
			"choice":
				if phase == Phase.CHOICE:
					player_explore(current_player, step.args.index, step.args.roll)
			"action":
				if phase == Phase.ACTION:
					player_action(current_player, step.args)
	_draining = false


func _hide_menus() -> void:
	for menu in [$ActionMenu, $TeleportMenu, $ShoppingMenu, $RestMenu, $CostMenu, $ExploreMenu, $Shop, $Item]:
		menu.hide()


func _sync_error(reason: String) -> void:
	phase = Phase.SYNC_ERROR
	_hide_menus()
	$RoundLabel.text = "同步异常"
	$TurnLabel.text = ""
	$ActionSummary.text = "对局已暂停"
	show_message("同步异常：" + reason)


func begin_round() -> void:
	_hide_menus()
	$RoundLabel.text = "第 %d / %d 轮" % [turn, BaseEventState.LAST_ROUND]
	show_message("第 %d 轮" % turn)
	if turn == 1:
		start_turn()
		return
	phase = Phase.WAITING_FOR_EVENT
	$TurnLabel.text = ""
	$ActionSummary.text = "等待基地事件"
	if network.STEAM_ID == network.match_host:
		var card_id := base_events.draw_for_round(turn)
		if card_id == -1:
			_sync_error("休息牌堆没有可揭示的牌")
			return
		network.send_match_message({"kind": "base_revealed", "round": turn, "card_id": card_id})


func _show_reveal(event: BaseEventStats) -> void:
	show_message("基地事件 · %s\n%s" % [event.name, event.description])
	if event.effect == BaseEventStats.Effect.BONUS:
		return
	if event.effect == BaseEventStats.Effect.CLEARANCE:
		$Shop.refresh_prices(base_events.currency_divisor())
	var title := Label.new()
	title.add_theme_color_override("font_color", Color("f6ce7a"))
	title.add_theme_font_size_override("font_size", 18)
	title.text = event.name
	var description := Label.new()
	description.add_theme_font_size_override("font_size", 18)
	description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.text = event.description
	$BaseEvents/Content/Effects.add_child(title)
	$BaseEvents/Content/Effects.add_child(description)
	$BaseEvents.show()


func game_over() -> void:
	if phase == Phase.FINISHED:
		return
	phase = Phase.FINISHED
	_pending_steps.clear()
	_hide_menus()
	$RoundLabel.text = "对局结束"
	$TurnLabel.text = ""
	$ActionSummary.text = ""
	show_message("游戏结束！")
	var winner := []
	var max_score := -1
	for steam_id in turn_order:
		var steam_name: String = _names[steam_id]
		var score: int = player_characters[steam_id].calculate_score()
		show_message("%s 的分数为 %d" % [steam_name, score])
		if score > max_score:
			max_score = score
			winner.clear()
			winner.append(steam_name)
		elif score == max_score:
			winner.append(steam_name)
	show_message("胜者是 %s" % "， ".join(winner))


func start_turn() -> void:
	_hide_menus()
	current_player = turn_order[current_turn_index]
	var character: CharacterStats = player_characters[current_player]
	var steam_name: String = _names[current_player]
	selected_action = ""
	pay_option = {}
	_shop_slot = -1
	update_title()
	$TurnLabel.text = "你的回合" if current_player == network.STEAM_ID else steam_name + " 的回合"
	show_message("现在是 %s 的回合" % steam_name)
	_apply_aroma(current_player)
	if character.exhausted:
		show_message("%s 本回合休整，跳过行动。" % steam_name)
		character.exhausted = false
		next_turn()
		return
	phase = Phase.ACTION
	main_action_cnt = 2
	sub_action_cnt = base_events.sub_action_limit()
	show_action_menu()


func next_turn() -> void:
	_next_step = 0
	current_turn_index += 1
	if current_turn_index < turn_order.size():
		start_turn()
	elif turn == BaseEventState.LAST_ROUND:
		game_over()
	else:
		current_turn_index = 0
		turn += 1
		begin_round()


func _apply_aroma(id: int) -> void:
	var delta := base_events.recover_at_base(player_characters[id])
	if delta == Vector3i.ZERO:
		return
	var changes: PackedStringArray = []
	for i in 3:
		if delta[i] > 0:
			changes.append("%s +%d" % [["体能", "脑力", "意志"][i], delta[i]])
	show_message("放松香氛 · %s %s" % [_names[id], "，".join(changes)])


func _update_actions() -> void:
	$ActionSummary.text = "主要动作 %d/2    次要动作 %d/%d" % [main_action_cnt, sub_action_cnt, base_events.sub_action_limit()]


func update_title() -> void:
	$Title.text = player_characters[current_player].get_plane_name()


func is_my_turn() -> bool:
	return (phase == Phase.ACTION or phase == Phase.CHOICE) and current_player == network.STEAM_ID


func show_action_menu() -> void:
	_pages.clear()
	selected_action = ""
	pay_option = {}
	_shop_slot = -1
	_update_actions()
	for menu in [$TeleportMenu, $ShoppingMenu, $RestMenu, $CostMenu, $ExploreMenu]:
		menu.hide()
	$ActionMenu.visible = is_my_turn() and phase == Phase.ACTION
	if not $ActionMenu.visible:
		return
	var character: CharacterStats = player_characters[current_player]
	var at_base := character.plane == PlaneType.SANCTUARY
	var can_act := main_action_cnt > 0 or sub_action_cnt > 0
	$ActionMenu/TeleportButton.visible = can_act and (at_base or "通讯器" in character.token)
	$ActionMenu/ShoppingButton.visible = can_act and at_base and $Shop.cards.any(
		func(card): return card.can_afford(character)
	)
	$ActionMenu/RestButton.visible = can_act and at_base and (
		character.Str_current < character.Str or character.Int_current < character.Int or character.Wil_current < character.Wil
	)
	$ActionMenu/RechargeButton.visible = can_act and at_base and "通讯器" not in character.token
	$ActionMenu/ExploreButton.visible = not at_base and main_action_cnt > 0
	$ActionMenu/UseItemButton.visible = can_act and not at_base and not player_items[current_player].is_empty()


func _on_teleport_button_pressed() -> void:
	selected_action = "传送"
	if player_characters[network.STEAM_ID].plane == CharacterStats.PlaneType.SANCTUARY:
		show_teleport_menu()
	else:
		selected_action += "休息位面"
		show_cost_menu()


func _on_shopping_button_pressed() -> void:
	selected_action = "购买"
	show_shop()


func _on_rest_button_pressed() -> void:
	selected_action = "休息"
	show_rest_menu()


func _on_recharge_button_pressed() -> void:
	selected_action = "充能"
	show_cost_menu()


func _on_explore_button_pressed() -> void:
	selected_action = "探索"
	show_cost_menu()


func _on_use_item_button_pressed() -> void:
	selected_action = "使用"
	show_item()


func show_teleport_menu():
	$ActionMenu.visible = false
	$TeleportMenu.visible = true
	$ShoppingMenu.visible = false
	$RestMenu.visible = false
	$CostMenu.visible = false
	$ExploreMenu.visible = false


func _on_teleport_wild_button_pressed() -> void:
	_remember(show_teleport_menu)
	selected_action += "自然位面"
	show_cost_menu()


func _on_teleport_tech_button_pressed() -> void:
	_remember(show_teleport_menu)
	selected_action += "科技位面"
	show_cost_menu()


func _on_teleport_myst_button_pressed() -> void:
	_remember(show_teleport_menu)
	selected_action += "神秘位面"
	show_cost_menu()


func show_shop():
	$ActionMenu.show()
	$Shop.refresh_prices(base_events.currency_divisor())

	$Shop.visible = true

	for card in $Shop.cards:

		card.action_button.visible = true
		card.action_button.disabled = not card.can_afford(player_characters[network.STEAM_ID])

	$Shop.back_to_game_button.visible = true


func _on_shop_purchase_done(card: ShopCard) -> void:

	var item: ShopCardStats = card.shop_card

	_remember(show_shop)
	_shop_slot = $Shop.cards.find(card)
	selected_action = "购买" + item.name

	show_shopping_menu(item)


func show_shopping_menu(card: ShopCardStats):
	$ActionMenu.visible = false
	$TeleportMenu.visible = false
	for item in $ShoppingMenu.get_children():
		$ShoppingMenu.remove_child(item)
		item.queue_free()

	var options := card.get_affordable_options(player_characters[current_player], base_events.currency_divisor())
	if options.is_empty():
		show_action_menu()
		return
	if options.size() == 1:
		pay_option = options[0]
		show_cost_menu()
		return

	for opt in options:

		var text = ShopCardCost.format_payment(opt)

		var button = Button.new()
		button.text = text
		button.add_theme_font_size_override("font_size", 22)

		button.pressed.connect(_on_pay_option.bind(opt))

		$ShoppingMenu.add_child(button)
	_back_button($ShoppingMenu)
	$ShoppingMenu.visible = true
	$RestMenu.visible = false
	$CostMenu.visible = false
	$ExploreMenu.visible = false

func _on_pay_option(option: Dictionary):
	_remember(show_shopping_menu.bind($Shop.cards[_shop_slot].shop_card))
	pay_option = option
	show_cost_menu()


func show_rest_menu():
	if player_characters[network.STEAM_ID].Int_current == player_characters[network.STEAM_ID].Int and player_characters[network.STEAM_ID].Wil_current == player_characters[network.STEAM_ID].Wil:
		selected_action = "体能" + selected_action
		show_cost_menu()
		return

	if player_characters[network.STEAM_ID].Str_current == player_characters[network.STEAM_ID].Str and player_characters[network.STEAM_ID].Wil_current == player_characters[network.STEAM_ID].Wil:
		selected_action = "脑力" + selected_action
		show_cost_menu()
		return

	if player_characters[network.STEAM_ID].Str_current == player_characters[network.STEAM_ID].Str and player_characters[network.STEAM_ID].Int_current == player_characters[network.STEAM_ID].Int:
		selected_action = "意志" + selected_action
		show_cost_menu()
		return

	$ActionMenu.visible = false
	$TeleportMenu.visible = false
	$ShoppingMenu.visible = false
	$RestMenu.visible = true
	$RestMenu/RestStrButton.visible = player_characters[network.STEAM_ID].Str_current < player_characters[network.STEAM_ID].Str
	$RestMenu/RestIntButton.visible = player_characters[network.STEAM_ID].Int_current < player_characters[network.STEAM_ID].Int
	$RestMenu/RestWilButton.visible = player_characters[network.STEAM_ID].Wil_current < player_characters[network.STEAM_ID].Wil
	$CostMenu.visible = false
	$ExploreMenu.visible = false


func _on_rest_str_button_pressed() -> void:
	_remember(show_rest_menu)
	selected_action = "体能" + selected_action
	show_cost_menu()


func _on_rest_int_button_pressed() -> void:
	_remember(show_rest_menu)
	selected_action = "脑力" + selected_action
	show_cost_menu()


func _on_rest_wil_button_pressed() -> void:
	_remember(show_rest_menu)
	selected_action = "意志" + selected_action
	show_cost_menu()


func show_item():
	$ActionMenu.show()
	$Item.set_cards(player_items[network.STEAM_ID])
	$Item.visible = true

	for card in $Item.cards:

		card.action_button.visible = true

	$Item.back_to_game_button.visible = true


func _on_use_item_done(card: ShopCard) -> void:

	var item: ShopCardStats = card.shop_card

	_remember(show_item)
	selected_action += item.name

	show_cost_menu()


func show_cost_menu() -> void:
	_hide_menus()
	$CostMenu.show()
	$CostMenu/MainActionButton.visible = main_action_cnt > 0
	$CostMenu/SubActionButton.visible = sub_action_cnt > 0 and selected_action != "探索"
	$CostMenu/Caption.text = selected_action
	if not pay_option.is_empty():
		$CostMenu/Caption.text += "\n" + ShopCardCost.format_payment(pay_option)
	$CostMenu/MainActionButton.text = "主要动作 %d/2" % main_action_cnt
	$CostMenu/SubActionButton.text = "次要动作 %d/%d" % [sub_action_cnt, base_events.sub_action_limit()]


func _on_end_turn_button_pressed() -> void:
	if phase == Phase.ACTION:
		_submit_step("end")


func _on_main_action_button_pressed() -> void:
	_commit_action(MAIN)


func _on_sub_action_button_pressed() -> void:
	_commit_action(SUB)


func _commit_action(cost: String) -> void:
	if not is_my_turn() or phase != Phase.ACTION or not $CostMenu.visible:
		return
	var args := {"action": selected_action, "cost": cost}
	if selected_action.begins_with("购买"):
		if _shop_slot < 0 or _shop_slot >= $Shop.cards.size():
			show_action_menu()
			return
		args.slot = _shop_slot
		args.card_id = $Shop.cards[_shop_slot].shop_card.id
		args.payment = pay_option
	_submit_step("action", args)


func _can_execute(character: CharacterStats, args: Dictionary) -> bool:
	var action: String = args.get("action", "")
	var cost: String = args.get("cost", "")
	if not ((cost == MAIN and main_action_cnt > 0) or (cost == SUB and sub_action_cnt > 0)):
		return false
	if character.plane != PlaneType.SANCTUARY:
		if action == "探索":
			return cost == MAIN
		if action == "传送休息位面":
			return "通讯器" in character.token
		if action.begins_with("使用"):
			return player_items[current_player].any(func(card): return card.name == action.substr(2))
		return false
	if action.begins_with("购买"):
		if not args.get("slot") is int or not args.get("payment") is Dictionary:
			return false
		var slot: int = args.get("slot", -1)
		if slot < 0 or slot >= $Shop.cards.size():
			return false
		var item: ShopCardStats = $Shop.cards[slot].shop_card
		return item.id == args.get("card_id") and item.name == action.substr(2) and (
			args.get("payment") in item.get_affordable_options(character, base_events.currency_divisor())
		)
	match action:
		"充能":
			return "通讯器" not in character.token
		"体能休息":
			return character.Str_current < character.Str
		"脑力休息":
			return character.Int_current < character.Int
		"意志休息":
			return character.Wil_current < character.Wil
	return DESTINATIONS.has(action)


func player_action(steam_id: int, args: Dictionary) -> void:
	var character: CharacterStats = player_characters[steam_id]
	if not _can_execute(character, args):
		show_action_menu()
		return
	var action: String = args.action
	var steam_name: String = _names[steam_id]
	if args.cost == MAIN:
		main_action_cnt -= 1
	else:
		sub_action_cnt -= 1
	_update_actions()
	show_message("%s 使用 %s 进行了 %s" % [steam_name, args.cost, action])
	if DESTINATIONS.has(action):
		character.set_plane(DESTINATIONS[action])
		update_title()
	elif action == "传送休息位面":
		character.delete_token("通讯器")
		_return_to_base(steam_id)
	elif action == "充能":
		character.add_token("通讯器")
	elif action == "体能休息":
		character.change_str_current(5)
	elif action == "脑力休息":
		character.change_int_current(5)
	elif action == "意志休息":
		character.change_wil_current(5)
	elif action.begins_with("购买"):
		_buy_item(steam_id, args.slot, args.payment)
	elif action.begins_with("使用"):
		var item_name := action.substr(2)
		for item in player_items[steam_id]:
			if item.name == item_name:
				player_items[steam_id].erase(item)
				character.delete_item(item_name)
				break
		_return_to_base(steam_id)
	elif action == "探索":
		explore_from_deck(character.plane)
		return
	show_action_menu()


func _buy_item(id: int, slot: int, payment: Dictionary) -> void:
	var card: ShopCard = $Shop.cards[slot]
	var character: CharacterStats = player_characters[id]
	for resource in payment:
		character.change_resource(resource, -payment[resource])
	show_message("%s 支付了 %s" % [_names[id], ShopCardCost.format_payment(payment)])
	character.add_item(card.shop_card.name)
	player_items[id].append(card.shop_card)
	if shop_deck.empty():
		$Shop.cards.remove_at(slot)
		card.queue_free()
	else:
		card.shop_card = shop_deck.draw_card()
	$Shop.refresh_prices(base_events.currency_divisor())


func _return_to_base(id: int) -> void:
	var character: CharacterStats = player_characters[id]
	if character.plane != PlaneType.SANCTUARY:
		character.set_plane(PlaneType.SANCTUARY)
		update_title()
		_apply_aroma(id)


func explore_from_deck(plane: int) -> void:
	var deck: CardPile = _exploration[plane]
	if deck.empty():
		var discard: CardPile = _discard[plane]
		# 各端按同一操作顺序使用房主给出的种子，洗回不与下一位玩家的消息竞争。
		while not discard.empty():
			deck.add_card(discard.cards.pop_at(_reshuffle_rng.randi_range(0, discard.cards.size() - 1)))
	if deck.empty():
		_sync_error("探索牌堆为空")
		return
	phase = Phase.CHOICE
	_failed_options.clear()
	event_now = deck.draw_card()
	show_explore(event_now)
	if is_my_turn():
		show_explore_menu(event_now)


func show_explore_menu(card: EventCardStats):
	$ActionMenu.visible = false
	$TeleportMenu.visible = false
	$ShoppingMenu.visible = false
	$RestMenu.visible = false
	$CostMenu.visible = false
	for item in $ExploreMenu.get_children():
		$ExploreMenu.remove_child(item)
		item.queue_free()

	for i in card.options.size():
		var option = card.options[i]
		var text = char("A".unicode_at(0) + i)

		var button = Button.new()
		button.text = text
		button.add_theme_font_size_override("font_size", 22)
		button.disabled = _failed_options.has(i) or not option.meet_condition(player_characters[network.STEAM_ID])
		button.pressed.connect(_on_explore_option.bind(i))

		$ExploreMenu.add_child(button)
	$ExploreMenu.visible = true


func _on_explore_option(option_id: int) -> void:
	if phase != Phase.CHOICE or not is_my_turn():
		return
	var option := event_now.options[option_id]
	var result := 0 if option.stat_check == EventCardOption.StatType.NONE else randi_range(1, 10)
	_submit_step("choice", {"index": option_id, "roll": result})


func player_explore(steam_id: int, option_id: int, result: int) -> void:
	if option_id < 0 or option_id >= event_now.options.size() or _failed_options.has(option_id):
		return
	var option := event_now.options[option_id]
	if not option.meet_condition(player_characters[steam_id]):
		return
	var steam_name: String = _names[steam_id]
	var effects := option.success_effects
	show_message("%s 选择了 %s" % [steam_name, char("A".unicode_at(0) + option_id)])
	if option.stat_check != EventCardOption.StatType.NONE:
		if result < 1 or result > 10:
			return
		show_roll(steam_name, "d10", result)
		if option.check_success(result, player_characters[steam_id]):
			show_message("%s 通过了 %s" % [steam_name, option.get_stat_check_name()])
		else:
			show_message("%s 未通过 %s" % [steam_name, option.get_stat_check_name()])
			if option.fail_effects.is_empty():
				_failed_options[option_id] = true
				if is_my_turn():
					show_explore_menu(event_now)
				return
			effects = option.fail_effects
	var discard: CardPile = _discard[player_characters[steam_id].plane]
	var card := event_now
	event_now = null
	phase = Phase.ACTION
	var can_continue := apply_effect(steam_id, effects)
	discard.add_card(card)
	if can_continue:
		show_action_menu()
	else:
		next_turn()


func apply_effect(steam_id: int, effects: Array[EventCardEffect]) -> bool:
	var steam_name: String = _names[steam_id]
	var character: CharacterStats = player_characters[steam_id]
	var was_away := character.plane != PlaneType.SANCTUARY
	for effect in effects:
		match effect.type:
			effect.Type.STAT:
				var text := ""
				match effect.stat_type:
					effect.StatType.STR_CURRENT:
						text = "体能"
						character.change_str_current(effect.value)
					effect.StatType.INT_CURRENT:
						text = "脑力"
						character.change_int_current(effect.value)
					effect.StatType.WIL_CURRENT:
						text = "意志"
						character.change_wil_current(effect.value)
				if effect.value > 0:
					text += " 恢复了"
				else:
					text += " 减少了"
				show_message("%s %s %d" % [steam_name, text, abs(effect.value)])
			effect.Type.RESOURCE:
				var text := ""
				if effect.value > 0:
					text += "获得了"
				else:
					text += "失去了"
				show_message("%s %s %sx%d" % [steam_name, text, effect.get_resource_name(), abs(effect.value)])
				character.change_resource(effect.resource_type as ShopCardCost.ResourceType, effect.value)
			effect.Type.PLANE:
				character.set_plane(effect.plane as CharacterStats.PlaneType)
				update_title()
	if character.Str_current <= 0 or character.Int_current <= 0 or character.Wil_current <= 0:
		show_message("%s 倒下了！" % steam_name)
		character.set_plane(CharacterStats.PlaneType.SANCTUARY)
		update_title()
		if character.Str_current <= 0:
			show_message("%s 体能 恢复到了上限" % steam_name)
			character.set_str_current(character.Str)
		if character.Int_current <= 0:
			show_message("%s 脑力 恢复到了上限" % steam_name)
			character.set_int_current(character.Int)
		if character.Wil_current <= 0:
			show_message("%s 意志 恢复到了上限" % steam_name)
			character.set_wil_current(character.Wil)
		if not "通讯器" in character.token:
			show_message("%s 获得了 通讯器 指示物" % steam_name)
			character.add_token("通讯器")
		character.exhausted = true
	# 先完成倒下处理再恢复，香氛不会抵消倒下或在一次返航中重复触发。
	if was_away and character.plane == PlaneType.SANCTUARY:
		_apply_aroma(steam_id)
	return not character.exhausted


func _on_check_shop_button_pressed() -> void:

	$Shop.refresh_prices(base_events.currency_divisor())
	$Shop.visible = true

	for card in $Shop.cards:
		card.action_button.visible = false

	$Shop.back_to_game_button.visible = true


func _on_check_item_button_pressed(steam_id: int) -> void:
	$Item.set_cards(player_items[steam_id])
	$Item.visible = true

	for card in $Item.cards:
		card.action_button.visible = false

	$Item.back_to_game_button.visible = true
