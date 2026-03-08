extends Control

const _pre = preload("res://Item/FriendItem.tscn")

var lobby_members_max := 4

var LOBBY_DATA = {
	"lobby_name": "tonny的游戏"
}


func _ready() -> void:
	# Steam.join_requested.connect(_on_lobby_join_requested)
	Steam.lobby_chat_update.connect(_on_lobby_chat_update)
	Steam.lobby_created.connect(_on_lobby_created)
	# Steam.lobby_data_update.connect(_on_lobby_data_update)
	Steam.lobby_invite.connect(_on_lobby_invite)
	Steam.lobby_joined.connect(_on_lobby_joined)
	# Steam.lobby_match_list.connect(_on_lobby_match_list)
	# Steam.lobby_message.connect(_on_lobby_message)
	# Steam.persona_state_change.connect(_on_persona_change)
	loadFriends()

# 加载好友
func loadFriends():
	var array = Steam.getUserSteamFriends()
	for friend in array:
		var ins = _pre.instantiate()
		$FriendList/VBoxContainer.add_child(ins)
		ins.setData(friend)
		ins.InviteBtnClicked.connect(_on_invite_button_clicked)

# 邀请按钮点击
func _on_invite_button_clicked(_id):
	if Steamworks.lobby_id != 0:
		Steam.inviteUserToLobby(Steamworks.lobby_id, _id)

# 创建房间
func _on_create_room_button_pressed() -> void:
	if Steamworks.lobby_id == 0:
		Steam.createLobby(Steam.LOBBY_TYPE_PUBLIC, lobby_members_max)


func _on_lobby_created(connect_: int, this_lobby_id: int) -> void:
	if connect_ == 1:
		Steamworks.lobby_id = this_lobby_id
		Steam.setLobbyJoinable(Steamworks.lobby_id, true)
		Steam.setLobbyData(Steamworks.lobby_id, "data", JSON.stringify(LOBBY_DATA, "\\t"))
		var set_relay: bool = Steam.allowP2PPacketRelay(true)
		print("Allowing Steam to be relay backup: %s" % set_relay)

# 加入房间信号
func _on_lobby_joined(this_lobby_id: int, _permissions: int, _locked: bool, response: int) -> void:
	if response == Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS:
		Steamworks.lobby_id = this_lobby_id
		get_lobby_members()
		Steamworks.make_p2p_handshake()
		$StartGameButton.visible = Steam.getLobbyOwner(Steamworks.lobby_id) == Steamworks.STEAM_ID
	else:
		print("房间加入失败")

# 获取房间内成员
func get_lobby_members() -> void:
	Steamworks.lobby_members.clear()
	for item in $RoomMember/VBoxContainer.get_children():
		item.queue_free()
	var num_of_members: int = Steam.getNumLobbyMembers(Steamworks.lobby_id)
	for this_member in range(0, num_of_members):
		# 读取房间内玩家的 Steam ID
		var member_steam_id: int = Steam.getLobbyMemberByIndex(Steamworks.lobby_id, this_member)
		# 房间内玩家的昵称
		var member_steam_name: String = Steam.getFriendPersonaName(member_steam_id)
		var obj := {"id": member_steam_id, "name": member_steam_name, "status": 1}
		Steamworks.lobby_members.append(obj)
		var ins = _pre.instantiate()
		$RoomMember/VBoxContainer.add_child(ins)
		ins.setData(obj)
		ins.invite_button.visible = false

# 房间内玩家发生变动
func _on_lobby_chat_update(_this_lobby_id: int, _change_id: int, _making_change_id: int, _chat_state: int) -> void:
	get_lobby_members()

# 玩家收到邀请
func _on_lobby_invite(_inviter: int, lobby: int, _game: int):
	_join_lobby(lobby)


func _join_lobby(_lobby_id):
	Steam.joinLobby(_lobby_id)

# 开始游戏
func _on_start_game_button_pressed() -> void:
	if Steam.getLobbyOwner(Steamworks.lobby_id) == Steamworks.STEAM_ID:
		Steamworks._node_rpc_sync(self, "start")


func start():
	get_tree().change_scene_to_file("res://scenes/choose_character/choose_character.tscn")
