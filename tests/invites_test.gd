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
	var room = preload("res://scenes/lobby/Lobby.tscn").instantiate()
	room.set_script(LobbyProbe)
	add_child(room)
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
	room._on_lobby_join_requested(88, 1)
	Steamworks.lobby_id = 0
	assert(room.attempts == [77, 88])
	print("Invites OK")
	get_tree().quit()
