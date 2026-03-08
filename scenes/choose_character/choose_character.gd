extends Control

var player_character := {} 
# steam_id : character_stats_dict

var character_taken := {
	0: 0, # character 0 -> steam id
	1: 0,
	2: 0
}

@onready var character_detail: CharacterDetail = $HBoxContainer/CharacterDetail
@onready var character_detail_2: CharacterDetail = $HBoxContainer/CharacterDetail2
@onready var character_detail_3: CharacterDetail = $HBoxContainer/CharacterDetail3

const BLUE_EYES = preload("res://characters/BlueEyes.tres")
const RED_CLOTH = preload("res://characters/RedCloth.tres")
const YELLOW_HAIR = preload("res://characters/YellowHair.tres")


func _ready() -> void:
	character_detail.character = BLUE_EYES
	character_detail_2.character = RED_CLOTH
	character_detail_3.character = YELLOW_HAIR
	character_detail._init_from_character()
	character_detail_2._init_from_character()
	character_detail_3._init_from_character()
	$ChooseButton0.pressed.connect(_on_choose_button_pressed.bind(BLUE_EYES.to_dict()))
	$ChooseButton1.pressed.connect(_on_choose_button_pressed.bind(RED_CLOTH.to_dict()))
	$ChooseButton2.pressed.connect(_on_choose_button_pressed.bind(YELLOW_HAIR.to_dict()))
	check_start_condition()
	

func _on_choose_button_pressed(character_stats_dict):
	Steamworks._node_rpc_sync(self, "select_character", [Steamworks.STEAM_ID, character_stats_dict])


func select_character(steam_id:int, character_stats_dict:Dictionary):

	# 已经被占用
	if character_taken[character_stats_dict["id"]] != 0:
		print("角色已被选择")
		return

	# 如果玩家之前选过角色
	if player_character.has(steam_id):

		var old_char = player_character[steam_id]["id"]
		character_taken[old_char] = 0

	# 更新
	player_character[steam_id] = character_stats_dict
	character_taken[character_stats_dict["id"]] = steam_id

	update_character_ui()

	check_start_condition()


func update_character_ui():

	for char_id in character_taken.keys():

		var steam_id = character_taken[char_id]
		var button = get_node("ChooseButton" + str(char_id))

		if steam_id == 0:
			button.disabled = false
			button.text = "选择"
		else:
			button.disabled = true
			button.text = Steam.getFriendPersonaName(steam_id)


func all_players_selected():

	var player_count = Steamworks.lobby_members.size()

	return player_character.size() == player_count


func check_start_condition():

	if not all_players_selected():
		$StartGameButton.disabled = true
		return

	if Steam.getLobbyOwner(Steamworks.lobby_id) == Steamworks.STEAM_ID:
		$StartGameButton.disabled = false


func _on_start_game_button_pressed():

	if Steam.getLobbyOwner(Steamworks.lobby_id) != Steamworks.STEAM_ID:
		return

	if not all_players_selected():
		print("还有玩家未选择角色")
		return

	Steamworks._node_rpc_sync(self, "start_game", [player_character])


func start_game(char_map: Dictionary):
	Steamworks.selected_characters = char_map
	get_tree().change_scene_to_file("res://scenes/game/game.tscn")
