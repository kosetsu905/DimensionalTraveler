extends Node

signal match_message(sender: int, data: Dictionary)

var match_id := ""
var match_host := 0
var _early_messages: Array[Dictionary] = []

var STEAM_ID: int = 0
var lobby_id := 0
var lobby_members := []
var selected_characters := {} # steam_id -> deck/catalog.gd 角色序号


func _ready() -> void:
	initialize_steam()


func initialize_steam() -> void:
	var initialize_response: Dictionary = Steam.steamInitEx(
		ProjectSettings.get_setting("steam/initialization/app_id"),
		ProjectSettings.get_setting("steam/initialization/embed_callbacks")
	)
	print("Did Steam initialize?: %s " % initialize_response)
	
	if initialize_response['status'] > Steam.STEAM_API_INIT_RESULT_OK:
		print("Failed to initialize Steam, shutting down: %s" % initialize_response)
		get_tree().quit()
		return
	
	STEAM_ID = Steam.getSteamID() # Steam ID
	var IS_OWNED: bool = Steam.isSubscribed() # 是否拥有游戏
	
	if IS_OWNED == false:
		print("User does not own this game")
		get_tree().quit()

# 第一次握手
func make_p2p_handshake() -> void:
	send_p2p_packet(0, {"type": "handshake", "from": STEAM_ID})

# rpc 远程方法调用
func _node_rpc(node:Node, func_name:String, args:Array = []):
	send_p2p_packet(0, {"type": "rpc", "node": node.get_path(), "func_name": func_name, "args": args})

# 远程调用并执行本地方法
func _node_rpc_sync(node:Node, func_name:String, args:Array = []):
	_node_rpc(node, func_name, args)
	node.callv(func_name, args)

func begin_match(id: String, characters: Dictionary) -> void:
	match_id = id
	match_host = Steam.getLobbyOwner(lobby_id)
	selected_characters = characters


# 本地操作和远端消息经过同一个入口。
func send_match_message(data: Dictionary) -> void:
	var packet := {"type": "match", "match_id": match_id, "data": data}
	send_p2p_packet(0, packet)
	_receive_match_message(STEAM_ID, packet)


func send_match_to(peer: int, data: Dictionary) -> void:
	if peer == STEAM_ID or peer not in selected_characters:
		return
	send_p2p_packet(peer, {"type": "match", "match_id": match_id, "data": data})


func send_to_host(data: Dictionary) -> void:
	var packet := {"type": "match", "match_id": match_id, "data": data}
	if match_host == STEAM_ID:
		_receive_match_message(STEAM_ID, packet)
	else:
		send_p2p_packet(match_host, packet)


func _receive_match_message(sender: int, packet: Dictionary) -> void:
	if not packet.get("data") is Dictionary or not packet.get("match_id") is String:
		return
	if match_id.is_empty():
		# 其他玩家的操作可能早于房主的开局 RPC 到达第三台电脑。
		if lobby_members.any(func(member): return member.id == sender):
			_early_messages.append({"sender": sender, "packet": packet})
		return
	if packet.match_id != match_id or not selected_characters.has(sender):
		return
	if match_message.get_connections().is_empty():
		# 选角场景切换到对局场景期间，先保留已到达的消息。
		_early_messages.append({"sender": sender, "packet": packet})
	else:
		match_message.emit(sender, packet.data)


func flush_match_messages() -> void:
	var buffered := _early_messages
	_early_messages = []
	for message in buffered:
		_receive_match_message(message.sender, message.packet)


# 发送数据包
func send_p2p_packet(this_target: int, packet_data: Dictionary) -> void:
	var send_type: int = Steam.P2P_SEND_RELIABLE
	var channel: int = 0
	var this_data: PackedByteArray
	this_data.append_array(var_to_bytes(packet_data))
	if this_target == 0:
		if lobby_members.size() > 1:
			for this_member in lobby_members:
				if this_member['id'] != STEAM_ID:
					Steam.sendP2PPacket(this_member['id'], this_data, send_type, channel)
	else:
		Steam.sendP2PPacket(this_target, this_data, send_type, channel)

# 读取数据包
func read_p2p_packet() -> void:
	var packet_size: int = Steam.getAvailableP2PPacketSize(0)
	if packet_size <= 0:
		return
	var packet: Dictionary = Steam.readP2PPacket(packet_size, 0)
	if packet.is_empty():
		return
	var sender: int = packet["remote_steam_id"]
	var data = bytes_to_var(packet["data"])
	if not data is Dictionary:
		return
	match data.get("type"):
		"match":
			_receive_match_message(sender, data)
		"rpc":
			# 通用 RPC 只用于大厅和选角。对局操作必须经过轮次检查。
			var scene := get_tree().current_scene
			if not scene or data.get("node") != scene.get_path():
				return
			if not lobby_members.any(func(member): return member.id == sender):
				return
			var method = data.get("func_name")
			var args = data.get("args")
			if not method is String or not args is Array:
				return
			if method == "select_character":
				if args.size() != 2 or args[0] != sender or not args[1] is int:
					return
			elif method in ["start", "start_game", "update_selection"]:
				if sender != Steam.getLobbyOwner(lobby_id):
					return
				if method == "start" and not args.is_empty():
					return
				if method == "update_selection" and (args.size() != 2 or not args[0] is int or not args[1] is Dictionary):
					return
				if method == "start_game" and (args.size() != 2 or not args[0] is Dictionary or not args[1] is String):
					return
			else:
				return
			if scene.has_method(method):
				scene.callv(method, args)


func _process(_delta: float) -> void:
	Steam.run_callbacks()
	# 补发多页记录时仍给窗口输入和渲染留出时间。
	for i in 12:
		if Steam.getAvailableP2PPacketSize(0) <= 0:
			break
		read_p2p_packet()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_F11 or (event.alt_pressed and event.keycode == KEY_ENTER):
		var screen := get_window()
		if screen.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]:
			screen.mode = Window.MODE_WINDOWED
		else:
			screen.mode = Window.MODE_FULLSCREEN
		get_viewport().set_input_as_handled()
