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


func start_turn():
	if current_turn_index == 0:
		show_message("现在是第 %d 回合" % turn)
	var current_player = turn_order[current_turn_index]

	var steam_name = Steam.getFriendPersonaName(current_player)
	$Title.text = player_characters[current_player].get_plane_name()

	show_message("现在是 %s 的回合" % steam_name)

	update_turn_button()


func is_my_turn():
	return turn_order[current_turn_index] == Steamworks.STEAM_ID


func update_turn_button():
	if is_my_turn():
		$ActionMenu.visible = true
		# $ActionMenu/EndTurnButton.disabled = false
	else:
		$ActionMenu.visible = false
		# $ActionMenu/EndTurnButton.disabled = true


func _on_end_turn_button_pressed() -> void:
	if not is_my_turn():
		return
	
	$ActionMenu.visible = false
	# $ActionMenu/EndTurnButton.disabled = true

	Steamworks._node_rpc_sync(self, "next_turn")


func next_turn():
	current_turn_index += 1

	if current_turn_index >= turn_order.size():
		current_turn_index = 0   # 新一轮
		turn += 1

	start_turn()
