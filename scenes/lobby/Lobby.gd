extends Control

const VERSION_KEY := "traveler_build"
const UI = preload("res://scenes/game/display.gd")
const _pre = preload("res://Item/FriendItem.tscn")

@onready var invite := preload("res://scenes/card_ui/dialog.gd").new()
var lobby_members_max := 4
var _friends := {}
var _refresh_pending := false

var LOBBY_DATA = {
	"lobby_name": "tonny的游戏"
}


func _ready() -> void:
	$Version.text = "六轮版  v" + str(ProjectSettings.get_setting("application/config/version"))
	Steam.join_requested.connect(_on_lobby_join_requested)
	invite.name = "Invite"
	add_child(invite)
	invite.dismissed.connect(_dismiss)
	Steam.lobby_chat_update.connect(_on_lobby_chat_update)
	Steam.lobby_created.connect(_on_lobby_created)
	# Steam.lobby_data_update.connect(_on_lobby_data_update)
	Steam.lobby_invite.connect(_on_lobby_invite)
	Steam.lobby_joined.connect(_on_lobby_joined)
	# Steam.lobby_match_list.connect(_on_lobby_match_list)
	# Steam.lobby_message.connect(_on_lobby_message)
	Steam.persona_state_change.connect(_on_persona_change)
	loadFriends()
	_startup_invite(OS.get_cmdline_args())


func _startup_invite(args: PackedStringArray) -> void:
	var connect_at := args.find("+connect_lobby")
	if connect_at >= 0 and connect_at + 1 < args.size():
		_on_lobby_join_requested(args[connect_at + 1].to_int(), 0)

# 两组内都保留 Steam 的原始顺序。忙碌、离开等状态与原来的邀请按钮判断一致。
static func online_first(friends: Array) -> Array:
	var online := []
	var offline := []
	for friend in friends:
		if friend.status == 0:
			offline.append(friend)
		else:
			online.append(friend)
	return online + offline


func _on_persona_change(_id: int, _flags: int) -> void:
	if not _refresh_pending:
		_refresh_pending = true
		loadFriends.call_deferred()


func loadFriends() -> void:
	_refresh_pending = false
	var ordered := online_first(Steam.getUserSteamFriends())
	var online := ordered.filter(func(friend): return friend.status != 0).size()
	$FriendsHeader.text = "Steam 好友    %d 在线" % online
	var list := $FriendList/VBoxContainer
	var seen := {}
	for index in ordered.size():
		var friend = ordered[index]
		seen[friend.id] = true
		if not _friends.has(friend.id):
			var ins = _pre.instantiate()
			list.add_child(ins)
			ins.setData(friend)
			ins.InviteBtnClicked.connect(_on_invite_button_clicked)
			_friends[friend.id] = ins
		var row = _friends[friend.id]
		row.status = friend.status
		row.get_node("Name").text = friend.name
		row.setStatus()
		if row.get_index() != index:
			list.move_child(row, index)
	for id in _friends.keys():
		if not seen.has(id):
			_friends[id].queue_free()
			_friends.erase(id)


# 邀请按钮点击
func _on_invite_button_clicked(_id):
	if Steamworks.lobby_id == 0:
		$Status.text = "请先创建或加入房间。"
		return
	if Steamworks.lobby_members.any(func(member): return member.id == _id):
		$Status.text = "这位好友已在房间内。"
		return
	if Steamworks.lobby_members.size() >= lobby_members_max:
		$Status.text = "房间已满。"
		return
	if Steam.inviteUserToLobby(Steamworks.lobby_id, _id):
		$Status.text = "已向 %s 发出邀请。" % Steam.getFriendPersonaName(_id).left(18)
	else:
		$Status.text = "邀请未发出，请稍后重试。"

# 创建房间
func _on_create_room_button_pressed() -> void:
	if _available():
		_dismiss()
		_creating = true
		$CreateRoomButton.disabled = true
		Steam.createLobby(Steam.LOBBY_TYPE_PUBLIC, lobby_members_max)


func _on_lobby_created(connect_: int, this_lobby_id: int) -> void:
	_creating = false
	if connect_ != 1:
		$CreateRoomButton.disabled = false
		$Status.text = "创建失败，请稍后再试。"
	else:
		Steamworks.lobby_id = this_lobby_id
		Steam.setLobbyData(this_lobby_id, VERSION_KEY, build_version())
		Steam.setLobbyMemberData(this_lobby_id, VERSION_KEY, build_version())
		Steam.setLobbyJoinable(Steamworks.lobby_id, true)
		Steam.setLobbyData(Steamworks.lobby_id, "data", JSON.stringify(LOBBY_DATA, "\\t"))
		var set_relay: bool = Steam.allowP2PPacketRelay(true)
		print("Allowing Steam to be relay backup: %s" % set_relay)

# 加入房间信号
func _on_lobby_joined(this_lobby_id: int, _permissions: int, _locked: bool, response: int) -> void:
	if _joining != this_lobby_id and Steamworks.lobby_id != this_lobby_id:
		return
	_joining = 0
	if response == Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS:
		var host := Steam.getLobbyOwner(this_lobby_id)
		if host != Steamworks.STEAM_ID and not compatible(Steam.getLobbyData(this_lobby_id, VERSION_KEY)):
			Steam.leaveLobby(this_lobby_id)
			$CreateRoomButton.disabled = false
			$Status.text = "房主版本不同，请统一为 v" + build_version() + "。"
			return
		Steam.setLobbyMemberData(this_lobby_id, VERSION_KEY, build_version())
		$Status.text = "已加入房间"
		$CreateRoomButton.disabled = true
		Steamworks.lobby_id = this_lobby_id
		get_lobby_members()
		Steamworks.make_p2p_handshake()
		$StartGameButton.visible = Steam.getLobbyOwner(Steamworks.lobby_id) == Steamworks.STEAM_ID
	else:
		$CreateRoomButton.disabled = false
		$Status.text = "房间已满。" if response == Steam.CHAT_ROOM_ENTER_RESPONSE_FULL else "无法加入，房间可能已关闭或已开局。"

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
	if _this_lobby_id == Steamworks.lobby_id and Steamworks.lobby_id:
		get_lobby_members()


static func build_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version"))


static func compatible(peer_version: String) -> bool:
	return not peer_version.is_empty() and peer_version == build_version()


# 收到邀请只显示提示。Steam 好友面板的“接受”已经代表同意。
var _pending := 0
var _joining := 0
var _creating := false


func _available() -> bool:
	return not _creating and _joining == 0 and Steamworks.lobby_id == 0


func _on_lobby_invite(inviter: int, lobby: int, _game: int) -> void:
	if lobby <= 0:
		return
	if not _available():
		if Steamworks.lobby_id:
			$Status.text = "你已在房间内，未自动切换房间。"
		return
	if _pending != 0:
		if _pending != lobby:
			$Status.text = "还有其他邀请，可从 Steam 好友面板打开。"
		return
	_pending = lobby
	var friend := Steam.getFriendPersonaName(inviter)
	_show_invite(friend)


func _show_invite(friend: String) -> void:
	invite.prepare("房间邀请")
	UI.caption(invite.body, friend if not friend.is_empty() else "Steam 好友", 24, UI.GREEN)
	UI.caption(invite.body, "邀请你加入《位面穿越者》的房间。", 22)
	var reject := UI.button(invite.footer, "拒绝", _dismiss)
	var accept := UI.button(invite.footer, "加入", _accept, true, UI.RED)
	for button in [reject, accept]:
		button.custom_minimum_size.y = 50
		button.add_theme_font_size_override("font_size", 22)
	invite.present(reject)


func _dismiss() -> void:
	_pending = 0
	invite.close()


func _accept() -> void:
	_on_lobby_join_requested(_pending, 0)


func _on_lobby_join_requested(lobby: int, _friend: int) -> void:
	if lobby <= 0 or not _available():
		if Steamworks.lobby_id:
			$Status.text = "你已在房间内，未自动切换房间。"
		return
	_dismiss()
	_joining = lobby
	$CreateRoomButton.disabled = true
	$Status.text = "正在加入房间…"
	_join_lobby(lobby)


func _join_lobby(lobby: int) -> void:
	Steam.joinLobby(lobby)


# 开始游戏
func _on_start_game_button_pressed() -> void:
	if Steam.getLobbyOwner(Steamworks.lobby_id) == Steamworks.STEAM_ID:
		for member in Steamworks.lobby_members:
			var version := Steam.getLobbyMemberData(Steamworks.lobby_id, member.id, VERSION_KEY)
			if member.id != Steamworks.STEAM_ID and not compatible(version):
				$Status.text = "成员版本不同或未同步，请统一为 v" + build_version() + " 后重试。"
				return
		Steam.setLobbyJoinable(Steamworks.lobby_id, false)
		Steamworks._node_rpc_sync(self, "start")


func start():
	get_tree().change_scene_to_file("res://scenes/choose_character/choose_character.tscn")
