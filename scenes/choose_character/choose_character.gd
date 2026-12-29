extends Control

var player_character := {} 
# steam_id -> character_stats_dict

var character_taken := {}
# character_id -> steam_id

@onready var container: HFlowContainer = $ScrollContainer/Cards

const CHARACTER_DETAIL = preload("res://scenes/character_detail/character_detail.tscn")

const CHARACTERS = [
	preload("res://characters/BlueEyes.tres"),
	preload("res://characters/RedCloth.tres"),
	preload("res://characters/YellowHair.tres")
]

func _ready() -> void:
	for character in CHARACTERS:
		var node: CharacterDetail = CHARACTER_DETAIL.instantiate()
		
		container.add_child(node)
		
		node.character = character
		node._init_from_character()
		
		node.choose_pressed.connect(_on_choose_button_pressed)
		
		character_taken[character.id] = 0
	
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

	for node in container.get_children():

		var char_id = node.character.id
		var steam_id = character_taken[char_id]
		var button = node.choose_button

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

	var match_id := "%s-%s-%s" % [Steamworks.lobby_id, Steamworks.STEAM_ID, Time.get_ticks_usec()]
	Steamworks._node_rpc_sync(self, "start_game", [player_character, match_id])


func start_game(char_map: Dictionary, match_id: String):
	Steamworks.begin_match(match_id, char_map)
	get_tree().change_scene_to_file("res://scenes/game/game.tscn")
