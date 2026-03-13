extends Control

@export var shop_deck: CardPile
@export var wild_deck: CardPile
@export var tech_deck: CardPile
@export var myst_deck: CardPile
var wild_discard: CardPile = CardPile.new()
var tech_discard: CardPile = CardPile.new()
var myst_discard: CardPile = CardPile.new()

@onready var scroll_container = $Log
@onready var log_container = $Log/VBoxContainer

const CHARACTER_STATS_ITEM = preload("res://Item/CharacterStatsItem.tscn")

var player_characters := {}  # steam_id -> character_stats
var player_items := {} # steam_id -> Array[ShopCard]


func _ready():
	# 读取选角信息
	player_characters = Steamworks.selected_characters
	for steam_id in player_characters.keys():
		player_characters[steam_id] = CharacterStats.from_dict(player_characters[steam_id])
		player_characters[steam_id].Str_current = player_characters[steam_id].Str
		player_characters[steam_id].Int_current = player_characters[steam_id].Int
		player_characters[steam_id].Wil_current = player_characters[steam_id].Wil
		player_items[steam_id] = []
		add_log("%s 选择了角色 %s (%d/%d/%d)" % [Steam.getFriendPersonaName(steam_id), player_characters[steam_id].name, player_characters[steam_id].Str, player_characters[steam_id].Int, player_characters[steam_id].Wil])
	for item in $RoomMember/VBoxContainer.get_children():
		item.queue_free()
	for this_member in Steamworks.lobby_members:
		var ins = CHARACTER_STATS_ITEM.instantiate()
		$RoomMember/VBoxContainer.add_child(ins)
		ins.setData(this_member)
		ins.character = player_characters[this_member["id"]]
		if not ins.character.stats_changed.is_connected(ins.update_from_character):
			ins.character.stats_changed.connect(ins.update_from_character)
		ins._init_from_character()
		ins.check_item_pressed.connect(_on_check_item_button_pressed)
	
	$Shop.purchase_done.connect(_on_shop_purchase_done)
	$Item.use_item_done.connect(_on_use_item_done)
	randomize()

	if Steam.getLobbyOwner(Steamworks.lobby_id) == Steamworks.STEAM_ID:
		init_wild_deck()
		init_tech_deck()
		init_myst_deck()
		init_shop_deck()
		start_roll()


func init_deck(deck: CardPile, rpc_name: String):
	deck.shuffle()

	var order := []
	for card in deck.cards:
		order.append(card.id)

	Steamworks._node_rpc_sync(self, rpc_name, [order])


func sync_deck(deck: CardPile, order: Array):

	var map := {}

	for c in deck.cards:
		if not map.has(c.id):
			map[c.id] = []
		map[c.id].append(c)

	var new_cards: Array[CardStats] = []

	for id in order:
		new_cards.append(map[id].pop_front())

	deck.cards = new_cards


func init_wild_deck():
	init_deck(wild_deck, "sync_wild_deck")


func sync_wild_deck(order):
	sync_deck(wild_deck, order)


func init_tech_deck():
	init_deck(tech_deck, "sync_tech_deck")


func sync_tech_deck(order):
	sync_deck(tech_deck, order)


func init_myst_deck():
	init_deck(myst_deck, "sync_myst_deck")


func sync_myst_deck(order):
	sync_deck(myst_deck, order)


func init_shop_deck():
	init_deck(shop_deck, "sync_shop_deck")


func sync_shop_deck(order):
	sync_deck(shop_deck, order)
	init_shop()


func init_shop():

	var cards = []

	for i in range(3):
		if not shop_deck.empty():
			cards.append(shop_deck.draw_card())

	$Shop.set_cards(cards)


func start_roll():
	var players = Steamworks.lobby_members
	var available_rolls = []

	for i in range(1, 21):
		available_rolls.append(i)

	available_rolls.shuffle()

	for i in range(players.size()):
		var steam_id = players[i]["id"]
		var roll = available_rolls[i]

		Steamworks._node_rpc_sync(self, "receive_roll", [steam_id, roll])


var roll_results := {}   # steam_id -> roll
var turn_order := []     # 排序后的steam_id列表
var turn := 1
var current_turn_index := 0
var current_player

func receive_roll(steam_id:int, roll:int):
	roll_results[steam_id] = roll

	var steam_name = Steam.getFriendPersonaName(steam_id)

	show_roll(steam_name, "d20", roll)
	
	if roll_results.size() == Steamworks.lobby_members.size():
		setup_turn_order()


var scroll_pending := false


func _process(_delta):

	if scroll_pending:
		scroll_pending = false
		scroll_container.scroll_vertical = scroll_container.get_v_scroll_bar().max_value


func add_log(text:String):
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 22)
	label.custom_minimum_size.x = 460
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY

	log_container.add_child(label)

	scroll_pending = true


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


func setup_turn_order():
	var arr = []

	for steam_id in roll_results:
		arr.append({
			"id": steam_id,
			"roll": roll_results[steam_id]
		})

	arr.sort_custom(func(a,b): return a["roll"] > b["roll"])

	turn_order.clear()

	for item in arr:
		turn_order.append(item["id"])

	start_turn()


var main_action_cnt := 2
var sub_action_cnt := 3


func game_over():
	show_message("游戏结束！")
	$ActionMenu.visible = false
	$TeleportMenu.visible = false
	$ShoppingMenu.visible = false
	$RestMenu.visible = false
	$CostMenu.visible = false
	$ExploreMenu.visible = false
	$Shop.visible = false
	$Item.visible = false
	var winner := []
	var max_score := -1
	for steam_id in player_characters.keys():
		var steam_name := Steam.getFriendPersonaName(steam_id)
		var score: int = player_characters[steam_id].calculate_score()
		show_message("%s 的分数为 %d" % [steam_name, score])
		if score > max_score:
			max_score = score
			winner.clear()
			winner.append(steam_name)
		elif score == max_score:
			winner.append(steam_name)
	show_message("胜者是 %s" % "， ".join(winner))


func start_turn():
	if turn == 7:
		game_over()
		return
	$Shop.visible = false
	$Item.visible = false
	if current_turn_index == 0:
		show_message("现在是第 %d 回合" % turn)
	current_player = turn_order[current_turn_index]

	var steam_name = Steam.getFriendPersonaName(current_player)
	update_title()

	show_message("现在是 %s 的回合" % steam_name)
	
	if player_characters[current_player].exhausted:
		show_message("经过一回合的休整， %s 恢复了健康" % steam_name)
		player_characters[current_player].exhausted = false
		next_turn()
		return
	
	main_action_cnt = 2
	sub_action_cnt = 3
	show_action_menu()


func update_title():
	$Title.text = player_characters[current_player].get_plane_name()


func is_my_turn():
	return current_player == Steamworks.STEAM_ID


func show_action_menu():
	$ActionMenu.visible = is_my_turn()
	if player_characters[Steamworks.STEAM_ID].plane == CharacterStats.PlaneType.SANCTUARY:
		$ActionMenu/TeleportButton.visible = main_action_cnt > 0 or sub_action_cnt > 0
		var shop_has_affordable_items = false
		for card in $Shop.cards:
			if is_instance_valid(card) and not card.is_queued_for_deletion():
				if card.can_afford(player_characters[Steamworks.STEAM_ID]):
					shop_has_affordable_items = true
					break
		$ActionMenu/ShoppingButton.visible = (main_action_cnt > 0 or sub_action_cnt > 0) and shop_has_affordable_items
		$ActionMenu/RestButton.visible = (main_action_cnt > 0 or sub_action_cnt > 0) and (player_characters[Steamworks.STEAM_ID].Str_current < player_characters[Steamworks.STEAM_ID].Str or player_characters[Steamworks.STEAM_ID].Int_current < player_characters[Steamworks.STEAM_ID].Int or player_characters[Steamworks.STEAM_ID].Wil_current < player_characters[Steamworks.STEAM_ID].Wil)
		$ActionMenu/RechargeButton.visible = (main_action_cnt > 0 or sub_action_cnt > 0) and "通讯器" not in player_characters[Steamworks.STEAM_ID].token
		$ActionMenu/ExploreButton.visible = false
		$ActionMenu/UseItemButton.visible = false
	else:
		$ActionMenu/TeleportButton.visible = (main_action_cnt > 0 or sub_action_cnt > 0) and "通讯器" in player_characters[Steamworks.STEAM_ID].token
		$ActionMenu/ShoppingButton.visible = false
		$ActionMenu/RestButton.visible = false
		$ActionMenu/RechargeButton.visible = false
		$ActionMenu/ExploreButton.visible = main_action_cnt > 0
		$ActionMenu/UseItemButton.visible = (main_action_cnt > 0 or sub_action_cnt > 0) and not player_characters[Steamworks.STEAM_ID].item.is_empty()
	$TeleportMenu.visible = false
	$ShoppingMenu.visible = false
	$RestMenu.visible = false
	$CostMenu.visible = false
	$ExploreMenu.visible = false


var selected_action = ""


func _on_teleport_button_pressed() -> void:
	selected_action = "传送"
	if player_characters[Steamworks.STEAM_ID].plane == CharacterStats.PlaneType.SANCTUARY:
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
	main_action_cnt -= 1
	Steamworks._node_rpc_sync(self, "player_action", [Steamworks.STEAM_ID, selected_action, "主要动作"])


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
	selected_action += "自然位面"
	show_cost_menu()


func _on_teleport_tech_button_pressed() -> void:
	selected_action += "科技位面"
	show_cost_menu()


func _on_teleport_myst_button_pressed() -> void:
	selected_action += "神秘位面"
	show_cost_menu()


func show_shop():

	$Shop.visible = true

	for card in $Shop.cards:

		card.action_button.visible = true
		card.action_button.disabled = not card.can_afford(player_characters[Steamworks.STEAM_ID])

	$Shop.back_to_game_button.visible = false


func _on_shop_purchase_done(card: ShopCard) -> void:

	var item: ShopCardStats = card.shop_card

	selected_action += item.name

	show_shopping_menu(item)


func show_shopping_menu(card: ShopCardStats):
	$ActionMenu.visible = false
	$TeleportMenu.visible = false
	for item in $ShoppingMenu.get_children():
		item.queue_free()
	
	var options = card.cost.get_affordable_options(player_characters[Steamworks.STEAM_ID])
	if options.size() == 1:
		pay_option = options[0]
		show_cost_menu()
		return
	
	for opt in options:

		var text = payment_option_to_string(opt)

		var button = Button.new()
		button.text = text
		button.add_theme_font_size_override("font_size", 22)
		
		button.pressed.connect(_on_pay_option.bind(opt))

		$ShoppingMenu.add_child(button)
	$ShoppingMenu.visible = true
	$RestMenu.visible = false
	$CostMenu.visible = false
	$ExploreMenu.visible = false

func payment_option_to_string(opt: Dictionary) -> String:

	var parts := []

	for r in opt:
		var r_name = ShopCardCost.get_resource_name(r)
		parts.append("%s×%d" % [r_name, opt[r]])

	return " + ".join(parts)


var pay_option: Dictionary = {}


func _on_pay_option(option: Dictionary):
	pay_option = option
	show_cost_menu()


func show_rest_menu():
	if player_characters[Steamworks.STEAM_ID].Int_current == player_characters[Steamworks.STEAM_ID].Int and player_characters[Steamworks.STEAM_ID].Wil_current == player_characters[Steamworks.STEAM_ID].Wil:
		selected_action = "体能" + selected_action
		show_cost_menu()
		return
	
	if player_characters[Steamworks.STEAM_ID].Str_current == player_characters[Steamworks.STEAM_ID].Str and player_characters[Steamworks.STEAM_ID].Wil_current == player_characters[Steamworks.STEAM_ID].Wil:
		selected_action = "脑力" + selected_action
		show_cost_menu()
		return
	
	if player_characters[Steamworks.STEAM_ID].Str_current == player_characters[Steamworks.STEAM_ID].Str and player_characters[Steamworks.STEAM_ID].Int_current == player_characters[Steamworks.STEAM_ID].Int:
		selected_action = "意志" + selected_action
		show_cost_menu()
		return
	
	$ActionMenu.visible = false
	$TeleportMenu.visible = false
	$ShoppingMenu.visible = false
	$RestMenu.visible = true
	$RestMenu/RestStrButton.visible = player_characters[Steamworks.STEAM_ID].Str_current < player_characters[Steamworks.STEAM_ID].Str
	$RestMenu/RestIntButton.visible = player_characters[Steamworks.STEAM_ID].Int_current < player_characters[Steamworks.STEAM_ID].Int
	$RestMenu/RestWilButton.visible = player_characters[Steamworks.STEAM_ID].Wil_current < player_characters[Steamworks.STEAM_ID].Wil
	$CostMenu.visible = false
	$ExploreMenu.visible = false


func _on_rest_str_button_pressed() -> void:
	selected_action = "体能" + selected_action
	show_cost_menu()


func _on_rest_int_button_pressed() -> void:
	selected_action = "脑力" + selected_action
	show_cost_menu()


func _on_rest_wil_button_pressed() -> void:
	selected_action = "意志" + selected_action
	show_cost_menu()


func show_item():
	$Item.set_cards(player_items[Steamworks.STEAM_ID])
	$Item.visible = true

	for card in $Item.cards:

		card.action_button.visible = true

	$Item.back_to_game_button.visible = false


func _on_use_item_done(card: ShopCard) -> void:

	var item: ShopCardStats = card.shop_card

	selected_action += item.name

	show_cost_menu()


func show_cost_menu():
	if sub_action_cnt <= 0:
		main_action_cnt -= 1
		Steamworks._node_rpc_sync(self, "player_action", [Steamworks.STEAM_ID, selected_action, "主要动作", pay_option])
		return
	
	if main_action_cnt <= 0:
		sub_action_cnt -= 1
		Steamworks._node_rpc_sync(self, "player_action", [Steamworks.STEAM_ID, selected_action, "次要动作", pay_option])
		return
	
	$ActionMenu.visible = false
	$TeleportMenu.visible = false
	$ShoppingMenu.visible = false
	$RestMenu.visible = false
	$CostMenu.visible = true
	$CostMenu/MainActionButton.visible = main_action_cnt > 0
	$CostMenu/MainActionButton.text = "主要动作 %d/2" % main_action_cnt
	$CostMenu/SubActionButton.visible = sub_action_cnt > 0
	$CostMenu/SubActionButton.text = "次要动作 %d/3" % sub_action_cnt
	$ExploreMenu.visible = false


func _on_end_turn_button_pressed() -> void:
	if not is_my_turn():
		return
	
	$ActionMenu.visible = false

	Steamworks._node_rpc_sync(self, "next_turn")


func _on_main_action_button_pressed() -> void:
	if not is_my_turn():
		return
	main_action_cnt -= 1
	Steamworks._node_rpc_sync(self, "player_action", [Steamworks.STEAM_ID, selected_action, "主要动作", pay_option])


func _on_sub_action_button_pressed() -> void:
	if not is_my_turn():
		return
	sub_action_cnt -= 1
	Steamworks._node_rpc_sync(self, "player_action", [Steamworks.STEAM_ID, selected_action, "次要动作", pay_option])


var event_now: EventCardStats


func player_action(steam_id:int, action:String, cost:String, option: Dictionary = {}):

	var steam_name = Steam.getFriendPersonaName(steam_id)

	show_message("%s 使用 %s 进行了 %s" % [steam_name, cost, action])

	if "传送" in action:
		if action == "传送休息位面":
			show_message("%s 失去了 通讯器 指示物" % steam_name)
			player_characters[steam_id].delete_token("通讯器")
			player_characters[steam_id].set_plane(CharacterStats.PlaneType.SANCTUARY)
		if action == "传送自然位面":
			player_characters[steam_id].set_plane(CharacterStats.PlaneType.WILDLANDS)
		if action == "传送科技位面":
			player_characters[steam_id].set_plane(CharacterStats.PlaneType.TECHNO)
		if action == "传送神秘位面":
			player_characters[steam_id].set_plane(CharacterStats.PlaneType.MYSTIC)
		update_title()
	
	if action == "充能":
		show_message("%s 获得了 通讯器 指示物" % steam_name)
		player_characters[steam_id].add_token("通讯器")
	
	if "休息" in action:
		if action == "体能休息":
			show_message("%s 体能 恢复了 5" % steam_name)
			player_characters[steam_id].change_str_current(5)
		if action == "脑力休息":
			show_message("%s 脑力 恢复了 5" % steam_name)
			player_characters[steam_id].change_int_current(5)
		if action == "意志休息":
			show_message("%s 意志 恢复了 5" % steam_name)
			player_characters[steam_id].change_wil_current(5)
	
	if "购买" in action:
		show_message("%s 失去了 %s" % [steam_name, payment_option_to_string(option)])
		for r in option:
			player_characters[steam_id].change_resource(r, -option[r])
		show_message("%s 获得了 %s" % [steam_name, action.substr(2)])
		player_characters[steam_id].add_item(action.substr(2))
		for card in $Shop.cards:
			if not is_instance_valid(card):
				continue
			if card.shop_card.name == action.substr(2):
				player_items[steam_id].append(card.shop_card)
				if not shop_deck.empty():
					card.shop_card = shop_deck.draw_card()
					card._init_from_shop_card()
				else:
					card.queue_free()
					$Shop.cards.erase(card)
				break
	
	if "使用" in action:
		show_message("%s 失去了 %s" % [steam_name, action.substr(2)])
		player_characters[steam_id].delete_item(action.substr(2))
		for card in $Item.cards:
			if not is_instance_valid(card):
				continue
			if card.shop_card.name == action.substr(2):
				player_items[steam_id].erase(card.shop_card)
		player_characters[steam_id].set_plane(CharacterStats.PlaneType.SANCTUARY)
		update_title()
	
	if action == "探索":

		match player_characters[steam_id].plane:

			CharacterStats.PlaneType.WILDLANDS:
				explore_from_deck(wild_deck, wild_discard, init_wild_deck)

			CharacterStats.PlaneType.TECHNO:
				explore_from_deck(tech_deck, tech_discard, init_tech_deck)

			CharacterStats.PlaneType.MYSTIC:
				explore_from_deck(myst_deck, myst_discard, init_myst_deck)
		return

	show_action_menu()


func explore_from_deck(deck: CardPile, discard: CardPile, init_func: Callable):

	event_now = deck.draw_card()
	discard.add_card(event_now)

	show_explore(event_now)

	if is_my_turn():
		show_explore_menu(event_now)

	if deck.empty():
		deck.cards.append_array(discard.cards)
		discard.clear()

		if Steam.getLobbyOwner(Steamworks.lobby_id) == Steamworks.STEAM_ID:
			init_func.call()


func show_explore_menu(card: EventCardStats):
	$ActionMenu.visible = false
	$TeleportMenu.visible = false
	$ShoppingMenu.visible = false
	$RestMenu.visible = false
	$CostMenu.visible = false
	for item in $ExploreMenu.get_children():
		item.queue_free()
	
	for i in card.options.size():
		var option = card.options[i]
		var text = char("A".unicode_at(0) + i)

		var button = Button.new()
		button.text = text
		button.add_theme_font_size_override("font_size", 22)
		button.disabled = not option.meet_condition(player_characters[Steamworks.STEAM_ID])
		button.pressed.connect(_on_explore_option.bind(i))

		$ExploreMenu.add_child(button)
	$ExploreMenu.visible = true


func _on_explore_option(option_id: int):
	var option = event_now.options[option_id]
	var result := 0
	if option.stat_check != EventCardOption.StatType.NONE:
		result = randi() % 10 + 1
	Steamworks._node_rpc_sync(self, "player_explore", [Steamworks.STEAM_ID, option_id, result])


func player_explore(steam_id: int, option_id: int, result: int = 0):
	var option = event_now.options[option_id]
	var steam_name = Steam.getFriendPersonaName(steam_id)
	show_message("%s 选择了 %s" % [steam_name, char("A".unicode_at(0) + option_id)])
	if option.stat_check != EventCardOption.StatType.NONE:
		show_roll(steam_name, "d10", result)
		if option.check_success(result, player_characters[steam_id]):
			show_message("%s 通过了 %s" % [steam_name, option.get_stat_check_name()])
			if apply_effect(steam_id, option.success_effects):
				show_action_menu()
		else:
			show_message("%s 未通过 %s" % [steam_name, option.get_stat_check_name()])
			if is_my_turn() and option.fail_effects.is_empty():
				$ExploreMenu.get_child(option_id).disabled = true
				return
			if apply_effect(steam_id, option.fail_effects):
				show_action_menu()
	else:
		if apply_effect(steam_id, option.success_effects):
			show_action_menu()


func apply_effect(steam_id: int, effects: Array[EventCardEffect]) -> bool:
	var steam_name = Steam.getFriendPersonaName(steam_id)
	for effect in effects:
		match effect.type:
			effect.Type.STAT:
				var text := ""
				match effect.stat_type:
					effect.StatType.STR_CURRENT:
						text = "体能"
						player_characters[steam_id].change_str_current(effect.value)
					effect.StatType.INT_CURRENT:
						text = "脑力"
						player_characters[steam_id].change_int_current(effect.value)
					effect.StatType.WIL_CURRENT:
						text = "意志"
						player_characters[steam_id].change_wil_current(effect.value)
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
				player_characters[steam_id].change_resource(effect.resource_type, effect.value)
			effect.Type.PLANE:
				player_characters[steam_id].set_plane(effect.plane)
				update_title()
	if player_characters[steam_id].Str_current <= 0 or player_characters[steam_id].Int_current <= 0 or player_characters[steam_id].Wil_current <= 0:
		show_message("%s 倒下了！" % steam_name)
		player_characters[steam_id].set_plane(CharacterStats.PlaneType.SANCTUARY)
		update_title()
		if player_characters[steam_id].Str_current <= 0:
			show_message("%s 体能 恢复到了上限" % steam_name)
			player_characters[steam_id].set_str_current(player_characters[steam_id].Str)
		if player_characters[steam_id].Int_current <= 0:
			show_message("%s 脑力 恢复到了上限" % steam_name)
			player_characters[steam_id].set_int_current(player_characters[steam_id].Int)
		if player_characters[steam_id].Wil_current <= 0:
			show_message("%s 意志 恢复到了上限" % steam_name)
			player_characters[steam_id].set_wil_current(player_characters[steam_id].Wil)
		if not "通讯器" in player_characters[steam_id].token:
			show_message("%s 获得了 通讯器 指示物" % steam_name)
			player_characters[steam_id].add_token("通讯器")
		player_characters[steam_id].exhausted = true
		next_turn()
		return false
	return true


func next_turn():
	current_turn_index += 1

	if current_turn_index >= turn_order.size():
		current_turn_index = 0   # 新一轮
		turn += 1

	start_turn()


func _on_check_shop_button_pressed() -> void:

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
