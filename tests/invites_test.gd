extends Node

class LobbyProbe extends "res://scenes/lobby/Lobby.gd":
	var attempts := []
	func loadFriends():
		pass
	func _join_lobby(lobby: int) -> void:
		attempts.append(lobby)


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	var sample := [{"id":1,"status":0},{"id":2,"status":3},{"id":3,"status":0},{"id":4,"status":1}]
	var list := LobbyProbe.online_first(sample)
	assert(list.map(func(f): return f.id) == [2,4,1,3])
	assert(sample[0].id == 1 and LobbyProbe.online_first([]) == [])
	sample[0].status = 1
	assert(LobbyProbe.online_first(sample).map(func(f): return f.id) == [1,2,4,3])
	var room = preload("res://scenes/lobby/Lobby.tscn").instantiate()
	assert(room.theme == preload("res://main_theme.tres"))
	room.set_script(LobbyProbe)
	add_child(room)
	assert(ProjectSettings.get_setting("application/config/version") in room.get_node("Version").text)
	room._on_invite_button_clicked(1)
	assert("先创建" in room.get_node("Status").text)
	var popup := room.get_node("Invite") as ConfirmationDialog
	assert(Steam.join_requested.is_connected(room._on_lobby_join_requested))
	room._on_lobby_invite(Steamworks.STEAM_ID, 77, 480)
	room._on_lobby_invite(Steamworks.STEAM_ID, 88, 480)
	assert(popup.visible and room.attempts == [] and room._pending == 77)
	popup.canceled.emit()
	room._accept()
	assert(not popup.visible and room.attempts == [])
	room._on_lobby_invite(Steamworks.STEAM_ID, 77, 480)
	popup.close_requested.emit()
	assert(room._pending == 0 and room.attempts == [])
	room._on_lobby_invite(Steamworks.STEAM_ID, 77, 480)
	popup.confirmed.emit()
	room._on_lobby_join_requested(77, 1)
	assert(room.attempts == [77] and not popup.visible)
	room._on_lobby_joined(77, 0, false, Steam.CHAT_ROOM_ENTER_RESPONSE_FULL)
	assert(not room.get_node("CreateRoomButton").disabled and "满" in room.get_node("Status").text)
	room._on_lobby_invite(Steamworks.STEAM_ID, 88, 480)
	room._on_lobby_join_requested(88, 1)
	room._on_lobby_invite(Steamworks.STEAM_ID, 88, 480)
	assert(not popup.visible and room.attempts == [77, 88])
	room._on_lobby_joined(88, 0, false, 2)
	Steamworks.lobby_id = 99
	Steamworks.lobby_members = [{"id":1}]
	room._on_invite_button_clicked(1)
	assert("已在" in room.get_node("Status").text)
	Steamworks.lobby_members.clear()
	room._on_lobby_join_requested(88, 1)
	Steamworks.lobby_id = 0
	assert(room.attempts == [77, 88])
	print("Invites and Steam friends online first OK")
	get_tree().quit()
