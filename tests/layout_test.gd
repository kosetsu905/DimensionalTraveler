extends Node

const Game = preload("res://scenes/game/game.gd")
const SIZES := [Vector2i(1152, 648), Vector2i(1920, 1080), Vector2i(2560, 1440),
	Vector2i(3840, 2160), Vector2i(1920, 1200), Vector2i(2560, 1080), Vector2i(1152, 648)]


class Peer extends "res://global/steamworks.gd":
	func send_p2p_packet(_target: int, _data: Dictionary) -> void:
		pass


func _ready() -> void:
	run.call_deferred()


func _settle() -> void:
	for i in 4:
		await get_tree().process_frame


func run() -> void:
	assert(get_window().content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS)
	assert(get_window().content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND)
	var vp := SubViewport.new()
	vp.size = Vector2i(1152, 648)
	vp.size_2d_override_stretch = true
	add_child(vp)
	var peer := Peer.new()
	peer.match_host = 101
	peer.STEAM_ID = 101
	peer.match_id = "layout"
	var roles := [preload("res://characters/BlueEyes.tres"), preload("res://characters/YellowHair.tres"), preload("res://characters/RedCloth.tres")]
	for i in 3:
		peer.lobby_members.append({"id": 101+i, "name": ["落雪", "超长名字测试abcdefghijklmn", "飞白"][i]})
		peer.selected_characters[101+i] = roles[i].to_dict()
	var game: Game = preload("res://scenes/game/game.tscn").instantiate()
	game.network = peer
	vp.add_child(game)
	game.turn_order = [101, 102, 103]
	game.current_player = 101
	game.start_turn()
	game._on_teleport_button_pressed()
	game._on_teleport_wild_button_pressed()
	for id in [1002, 1004, 1003]:
		game._show_reveal(game.base_events._catalog[id])
	game.add_log("你在穿梭中遇到了一名传说级的前辈，她交给你一枚信物，告诉你迷茫的时候可以带着这枚信物寻找她的朋友，随后她便消失在无尽的时空之中。")
	var logbox: ScrollContainer = game.get_node("Log")
	var actors: ScrollContainer = game.get_node("RoomMember")
	var status: Control = game.get_node("BaseEvents")
	var menu: Control = game.get_node("CostMenu")
	var shop: Control = game.get_node("Shop")
	var item: Control = game.get_node("Item")
	var starting_log: Vector2
	for pixels in SIZES:
		var scale := minf(pixels.x / 1152.0, pixels.y / 648.0)
		var logical := Vector2i((Vector2(pixels) / scale).round())
		vp.size = pixels
		vp.size_2d_override = logical
		await _settle()
		assert(game.size == Vector2(logical), str([game.size, logical]))
		var bounds := game.get_global_rect()
		for c in [actors, logbox, status, menu, menu.get_node("Back"), status.get_node("Content/Effects")]:
			assert(bounds.encloses(c.get_global_rect()), str([c.name, c.get_global_rect(), bounds]))
		assert(not actors.get_global_rect().intersects(logbox.get_global_rect()))
		assert(not logbox.get_global_rect().intersects(status.get_global_rect()))
		assert(not logbox.get_global_rect().intersects(menu.get_global_rect()))
		assert(menu.visible and game.selected_action == "传送自然位面")
		assert(game.log_container.get_child(-1).size.x <= logbox.size.x)
		var bar := logbox.get_v_scroll_bar()
		assert(bar.max_value - bar.value <= bar.page + 1, str([pixels, bar.max_value, bar.page, bar.value]))
		assert(actors.get_node("VBoxContainer").get_child_count() == 3)
		assert(actors.get_node("VBoxContainer").size.y <= actors.size.y)
		if pixels == SIZES[0]:
			starting_log = logbox.size
		assert(logbox.size - starting_log == Vector2(logical - SIZES[0]))
		print(pixels, " log ", logbox.size, " actors ", actors.size)
		if "--capture" in OS.get_cmdline_user_args() and pixels == SIZES[0]:
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("res://.godot/layout.png")
		for sheet in [shop, item]:
			if sheet == shop:
				game._on_check_shop_button_pressed()
			else:
				game._on_check_item_button_pressed(101)
			await _settle()
			assert(sheet.get_global_rect() == bounds and sheet.visible)
			assert(sheet.get_node("Background").get_global_rect() == bounds)
			assert(bounds.encloses(sheet.get_node("BackToGameButton").get_global_rect()))
			assert(not sheet.get_node("ScrollContainer").get_global_rect().intersects(sheet.get_node("BackToGameButton").get_global_rect()))
			game._back()
			assert(not sheet.visible and menu.visible)
	assert(game._next_step == 0)
	var select := preload("res://scenes/choose_character/choose_character.tscn").instantiate()
	vp.add_child(select)
	await _settle()
	assert(select.container.get_child_count() >= 3)
	assert(select.size.x == 1152)
	assert(not select.get_node("ScrollContainer").get_global_rect().intersects(select.get_node("StartGameButton").get_global_rect()))
	vp.free()
	peer.free()
	print("Layout OK")
	get_tree().quit()
