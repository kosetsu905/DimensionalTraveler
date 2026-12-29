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
	assert(not LobbyProbe.compatible("") and not LobbyProbe.compatible("0.18.0"))
	assert(LobbyProbe.compatible(str(ProjectSettings.get_setting("application/config/version"))))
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
	var popup = room.invite
	assert(Steam.join_requested.is_connected(room._on_lobby_join_requested))
	room._on_lobby_invite(Steamworks.STEAM_ID, 77, 480)
	room._on_lobby_invite(Steamworks.STEAM_ID, 88, 480)
	assert(popup.visible and room.attempts == [] and room._pending == 77)
	popup.footer.get_child(0).pressed.emit()
	room._accept()
	assert(not popup.visible and room.attempts == [])
	room._on_lobby_invite(Steamworks.STEAM_ID, 77, 480)
	popup.close_button.pressed.emit()
	assert(room._pending == 0 and room.attempts == [])
	room._on_lobby_invite(Steamworks.STEAM_ID, 77, 480)
	room._show_invite("探险队员与名字很长的 Steam Friend ABCDEFGHIJKLMNOPQRSTUVWXYZ")
	await _check_dialog(popup)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	get_viewport().push_input(esc)
	assert(not popup.visible and room.attempts.is_empty() and room._pending == 0)
	room._on_lobby_invite(Steamworks.STEAM_ID, 77, 480)
	popup.footer.get_child(1).pressed.emit()
	room._accept()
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
	room._startup_invite(PackedStringArray(["+connect_lobby", "91"]))
	room._on_lobby_join_requested(91, 1)
	assert(room.attempts == [77, 88, 91] and not popup.visible)
	print("Invites and Steam friends online first OK")
	get_tree().quit()


func _check_dialog(popup) -> void:
	var window := get_window()
	var capture := "--capture" in OS.get_cmdline_user_args()
	var original := window.mode
	for key in [0, KEY_F11, KEY_ENTER]:
		if key:
			if not capture:
				continue
			var event := InputEventKey.new()
			event.keycode = key
			event.alt_pressed = key == KEY_ENTER
			event.pressed = true
			window.push_input(event)
		for i in 10:
			await get_tree().process_frame
		assert(popup.visible and popup.size == get_viewport().get_visible_rect().size)
		var bounds: Rect2 = popup.paper.get_global_rect()
		assert(bounds.get_center().distance_to(popup.size / 2) <= 1, str([bounds, popup.size]))
		assert(popup.title.get_theme_font_size("font_size") >= 28)
		assert(popup.footer.get_child(0).has_focus())
		for button in popup.footer.get_children():
			assert(button.get_theme_font_size("font_size") >= 22 and bounds.encloses(button.get_global_rect()))
		assert(popup.scroll.size.y >= popup.body.size.y, str([bounds, popup.scroll.size, popup.body.size]))
		if capture:
			assert((window.mode == Window.MODE_FULLSCREEN) == (key == KEY_F11))
			print("Invite ", window.size, " panel ", bounds)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://.godot/invite%d.png" % key)
	assert(window.mode == original)
