extends Control

@onready var scroll_container = $Log/ScrollContainer
@onready var log_container = $Log/ScrollContainer/VBoxContainer

const CHARACTER_STATS_ITEM = preload("res://Item/CharacterStatsItem.tscn")

var player_characters := {}  # steam_id -> character_stats


func _ready():
	# 读取选角信息
	player_characters = Steamworks.selected_characters
	for steam_id in player_characters.keys():
		player_characters[steam_id] = CharacterStats.from_dict(player_characters[steam_id])
		player_characters[steam_id].Str_current = player_characters[steam_id].Str
		player_characters[steam_id].Int_current = player_characters[steam_id].Int
		player_characters[steam_id].Wil_current = player_characters[steam_id].Wil
		add_log("%s 选择了角色 %s (%d/%d/%d)" % [Steam.getFriendPersonaName(steam_id), player_characters[steam_id].name, player_characters[steam_id].Str, player_characters[steam_id].Int, player_characters[steam_id].Wil])
	for item in $RoomMember/VBoxContainer.get_children():
		item.queue_free()
	for this_member in Steamworks.lobby_members:
		var ins = CHARACTER_STATS_ITEM.instantiate()
		$RoomMember/VBoxContainer.add_child(ins)
		ins.setData(this_member)
		ins.character = player_characters[this_member["id"]]
		ins._init_from_character()
	randomize()

	if Steam.getLobbyOwner(Steamworks.lobby_id) == Steamworks.STEAM_ID:
		start_roll()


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

func receive_roll(steam_id:int, roll:int):
	roll_results[steam_id] = roll

	var steam_name = Steam.getFriendPersonaName(steam_id)

	show_roll(steam_name, roll)
	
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

	log_container.add_child(label)

	scroll_pending = true


func show_roll(steam_name:String, roll:int):
	add_log("%s roll了 d20 = %d" % [steam_name, roll])


func show_message(text:String):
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


func start_turn():
	if current_turn_index == 0:
		show_message("现在是第 %d 回合" % turn)
	var current_player = turn_order[current_turn_index]

	var steam_name = Steam.getFriendPersonaName(current_player)
	$Title.text = player_characters[current_player].get_plane_name()

	show_message("现在是 %s 的回合" % steam_name)
	
	main_action_cnt = 2
	sub_action_cnt = 3
	show_action_menu()


func is_my_turn():
	return turn_order[current_turn_index] == Steamworks.STEAM_ID


func show_action_menu():
	$ActionMenu.visible = is_my_turn()
	$ActionMenu/TeleportButton.visible = main_action_cnt > 0 or sub_action_cnt > 0
	$ActionMenu/ShoppingButton.visible = main_action_cnt > 0 or sub_action_cnt > 0
	$ActionMenu/RestButton.visible = main_action_cnt > 0 or sub_action_cnt > 0
	$ActionMenu/RechargeButton.visible = main_action_cnt > 0 or sub_action_cnt > 0
	$CostMenu.visible = false


var selected_action = ""


func _on_teleport_button_pressed() -> void:
	selected_action = "传送"
	show_cost_menu()


func _on_shopping_button_pressed() -> void:
	selected_action = "购买"
	show_cost_menu()


func _on_rest_button_pressed() -> void:
	selected_action = "休息"
	show_cost_menu()


func _on_recharge_button_pressed() -> void:
	selected_action = "充能"
	show_cost_menu()


func show_cost_menu():
	$ActionMenu.visible = false
	$CostMenu.visible = true
	$CostMenu/MainActionButton.visible = main_action_cnt > 0
	$CostMenu/MainActionButton.text = "主要动作 %d/2" % main_action_cnt
	$CostMenu/SubActionButton.visible = sub_action_cnt > 0
	$CostMenu/SubActionButton.text = "次要动作 %d/3" % sub_action_cnt


func _on_end_turn_button_pressed() -> void:
	if not is_my_turn():
		return
	
	$ActionMenu.visible = false

	Steamworks._node_rpc_sync(self, "next_turn")


func _on_main_action_button_pressed() -> void:
	if not is_my_turn():
		return
	main_action_cnt -= 1
	Steamworks._node_rpc_sync(self, "player_action", [Steamworks.STEAM_ID, selected_action, "主要动作"])


func _on_sub_action_button_pressed() -> void:
	if not is_my_turn():
		return
	sub_action_cnt -= 1
	Steamworks._node_rpc_sync(self, "player_action", [Steamworks.STEAM_ID, selected_action, "次要动作"])


func player_action(steam_id:int, action:String, cost:String):

	var steam_name = Steam.getFriendPersonaName(steam_id)

	show_message("%s 使用 %s 进行了一次 %s" % [steam_name, cost, action])

	# 在这里写真正的游戏逻辑
	# 比如攻击、技能等

	show_action_menu()


func next_turn():
	current_turn_index += 1

	if current_turn_index >= turn_order.size():
		current_turn_index = 0   # 新一轮
		turn += 1

	start_turn()
