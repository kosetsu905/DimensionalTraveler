extends SceneTree

var steam
var lobby := 0
var received := false
var checked := 0
var self_packet := {}
var wait_until := 0

func _initialize() -> void:
	if "--steam-self" not in OS.get_cmdline_user_args():
		print("Steam private lobby test skipped. Pass -- --steam-self to opt in.")
		quit()
		return
	check.call_deferred()

func complete(code: int, note: String) -> void:
	if lobby:
		Steam.leaveLobby(lobby)
		lobby = 0
	if code != 0:
		push_error(note)
	else:
		print(note)
	quit(code)


func on_data(sender: int, data: Dictionary) -> void:
	if sender == steam.STEAM_ID and data == self_packet:
		received = true


# 只发给当前账号，用正式收发路径逐帧核对公开状态，不向好友发包。
func round_trip(game) -> bool:
	received = false
	self_packet = {"kind":"test-local", "snapshot":game.table.view()}
	if game.history.entries != game.table.journal.entries or not game.history.pages:
		return false
	self_packet.page = game.history.pages.back()
	var packet = {"type":"match", "match_id":steam.match_id, "data":self_packet}
	steam.send_p2p_packet(steam.STEAM_ID,packet)
	wait_until = Time.get_ticks_msec() + 4500
	while not received and Time.get_ticks_msec() < wait_until:
		await process_frame
	if received:
		checked += 1
	return received


func check() -> void:
	if "--packed" in OS.get_cmdline_user_args():
		if FileAccess.file_exists("res://project.godot") or not FileAccess.file_exists("res://project.binary") or not FileAccess.file_exists("res://scenes/game/game.gd.remap"):
			complete(1, "Expected exported pack with no unpacked project")
			return
		if DirAccess.dir_exists_absolute("res://tests"):
			complete(1, "Tests must be excluded from the pack")
			return
		print("Exported game resources, no project source or tests OK")
	steam = root.get_node("Steamworks")
	if steam == null or steam.STEAM_ID == 0 or steam.lobby_id != 0:
		complete(1, "Steam not running")
		return
	change_scene_to_file("res://scenes/lobby/Lobby.tscn")
	await scene_changed
	var room = current_scene
	await process_frame
	var offline := false
	for friend in room.get_node("FriendList/VBoxContainer").get_children():
		if friend.status == 0:
			offline = true
		elif offline:
			complete(1, "Friend ordering failed")
			return
		if friend.invite_button.disabled != (friend.status == 0):
			complete(1, "Friend status failed")
			return
	print("Actual Steam friend ordering and invitation buttons OK")
	# 限私密房间、单人，不发出邀请。
	Steam.createLobby(Steam.LOBBY_TYPE_PRIVATE, 1)
	wait_until = Time.get_ticks_msec() + 15000
	while not room.get_node("StartGameButton").visible and Time.get_ticks_msec() < wait_until:
		await process_frame
	lobby = steam.lobby_id
	if lobby <= 0 or steam.lobby_members.size() != 1 or steam.lobby_members[0].id != steam.STEAM_ID or Steam.getLobbyOwner(lobby) != steam.STEAM_ID:
		complete(1, "Private lobby not ready")
		return
	Steam.setLobbyJoinable(lobby, false)
	if not room.compatible(Steam.getLobbyData(lobby,room.VERSION_KEY)) or not room.compatible(Steam.getLobbyMemberData(lobby,steam.STEAM_ID,room.VERSION_KEY)):
		complete(1, "Lobby or member version did not match")
		return
	print("Steam private lobby with one member and version metadata OK")
	room.get_node("StartGameButton").pressed.emit()
	await scene_changed
	var selection = current_scene
	if selection.container.get_child_count() != 24:
		complete(1, "Expected 24 playable characters")
		return
	selection.container.get_child(3).choose_button.pressed.emit()
	if selection.get_node("StartGameButton").disabled:
		complete(1, "Selection failed")
		return
	selection.get_node("StartGameButton").pressed.emit()
	await scene_changed
	var game = current_scene
	if game.table == null or game.state.round != 1 or not game.mine():
		complete(1, "Match not started")
		return
	print("Lobby -> character -> match OK")
	steam.match_message.connect(on_data)
	var moves := 0
	while moves < 150:
		if not await round_trip(game):
			complete(1, "Steam P2P self snapshot was not returned")
			return
		while game.notices.visible:
			game.notices.close_button.pressed.emit()
		if game.state.finished:
			break
		if not game.mine():
			complete(1, "Unexpected actor")
			return
		var hit := false
		var target := ""
		if game.state.mode == "turn":
			target = "回合结束"
			if game.state.round == 1 and moves < 3:
				# 先在基地休息，操作按钮确认后才消耗次要动作。
				target = ["休息","体能 +5","次要动作"][moves]
		elif game.state.prompt == "胜利者奖杯":
			target = "弃置奖杯，重抽宝物"
		var host = game.response.body if game.response.visible else game.menu
		for node in host.find_children("*", "Button", true, false):
			if node.is_visible_in_tree() and not node.disabled and (target.is_empty() or node.text == target):
				if target.is_empty() and not node.has_meta("routes"):
					continue
				node.pressed.emit()
				hit = true
				break
		if not hit:
			complete(1, "No action")
			return
		if moves == 2 and game.state.sub != 2:
			complete(1, "Action was not charged correctly")
			return
		moves += 1
		await process_frame
	steam.match_message.disconnect(on_data)
	print("Actual Steam self P2P snapshots checked ", checked)
	if not game.state.finished or game.state.winners != [steam.STEAM_ID] or game.state.round != 6 or checked < 10:
		complete(1, "Match end not confirmed")
		return
	complete(0, "Steam private single-account six rounds, scoring, leave OK")
