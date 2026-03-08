extends Node

var STEAM_ID: int = 0
var lobby_id := 0
var lobby_members := []
var selected_characters := {} # steam_id : character_stats_dict


func _ready() -> void:
	initialize_steam()


func initialize_steam() -> void:
	var initialize_response: Dictionary = Steam.steamInitEx()
	print("Did Steam initialize?: %s " % initialize_response)
	
	if initialize_response['status'] > Steam.STEAM_API_INIT_RESULT_OK:
		print("Failed to initialize Steam, shutting down: %s" % initialize_response)
		get_tree().quit()
	
	var IS_ONLINE: bool = Steam.loggedOn() # 是否在线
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
	if packet_size > 0:
		var this_packet: Dictionary = Steam.readP2PPacket(packet_size, 0)
		if this_packet.is_empty() or this_packet == null:
			print("WARNING: read an empty packet with non-zero size!")
		
		# 发送者steam id
		var packet_sender: int = this_packet['remote_steam_id']
		
		# 数据包内容
		var packet_code: PackedByteArray = this_packet['data']
		var readable_data: Dictionary = bytes_to_var(packet_code)
		print("Packet: %s" % readable_data)
		if readable_data['type'] == "rpc":
			var node := get_node(readable_data['node'])
			node.callv(readable_data['func_name'], readable_data['args'])


func _process(_delta: float) -> void:
	Steam.run_callbacks()
	read_p2p_packet()
