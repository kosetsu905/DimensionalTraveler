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


func record(vp: SubViewport, stem: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args():
		return
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var picture := vp.get_texture().get_image()
	assert(picture.get_size() == vp.size)
	assert(picture.save_png("res://.godot/" + stem + ".png") == OK)
	print("Rendered ", stem, " ", picture.get_size())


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
	for i in 4:
		peer.lobby_members.append({"id": 101+i, "name": ["落雪", "超长名字测试abcdefghijklmn", "飞白", "长技能检查"][i]})
		peer.selected_characters[101+i] = [0,1,2,Game.C.role_id("黑客")][i]
	var game: Game = preload("res://scenes/game/game.tscn").instantiate()
	assert(game.theme == preload("res://main_theme.tres"))
	assert(game.theme.default_font_size >= 18)
	assert(game.theme.get_color("font_color", "Label").srgb_to_linear().get_luminance() < 0.15)
	for part in ["normal", "hover", "pressed", "focus", "disabled"]:
		assert(game.theme.has_stylebox(part, "Button"))
	game.network = peer
	game.table = Game.Session.new()
	assert(game.table.setup(peer.lobby_members, peer.selected_characters, 42))
	game.table.order = [101,102,103,104]
	game.table.players[104].bag = [5620, 6410, 5470, 6180]
	game.table.players[104].traits.borrowed = [101]
	game.table.flags[5470] = {"retained":true}
	game.table.active = [7240, 7280, 7200]
	game.table.say("你在穿梭中遇到了一名传说级的前辈，她交给你一枚信物，告诉你迷茫的时候可以带着这枚信物寻找她的朋友，随后她便消失在无尽的时空之中。")
	vp.add_child(game)
	game._shortcut(["传送", "自然位面"])
	var logbox: ScrollContainer = game.get_node("Log")
	var actors: ScrollContainer = game.get_node("RoomMember")
	var status: Control = game.get_node("BaseEvents")
	var menu: Control = game.get_node("Menu")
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
		for c in [actors, logbox, status, menu, menu.get_node("Options/Back"), status.get_node("Content/Scroll")]:
			assert(bounds.encloses(c.get_global_rect()), str([c.name, c.get_global_rect(), bounds]))
		assert(not actors.get_global_rect().intersects(logbox.get_global_rect()))
		assert(not logbox.get_global_rect().intersects(status.get_global_rect()))
		assert(not logbox.get_global_rect().intersects(menu.get_global_rect()))
		assert(menu.visible and game.trail == ["传送", "自然位面"])
		assert(game.log_container.get_child(-1).size.x <= logbox.size.x)
		var bar := logbox.get_v_scroll_bar()
		assert(bar.max_value - bar.value <= bar.page + 1, str([pixels, bar.max_value, bar.page, bar.value]))
		assert(actors.get_node("VBoxContainer").get_child_count() == 4)
		assert(not game.has_node("OwnButton"))
		assert(game.rows[101].skill.visible and "无额外技能" in game.rows[101].skill.text)
		var last = game.rows[104].check_item_button
		assert(not last.disabled and last.modulate == Color.WHITE)
		actors.ensure_control_visible(last)
		await _settle()
		assert(actors.get_global_rect().encloses(last.get_global_rect()))
		actors.scroll_vertical = 0
		await _settle()
		if pixels == SIZES[0]:
			starting_log = logbox.size
		assert(logbox.size - starting_log == Vector2(logical - SIZES[0]))
		print(pixels, " log ", logbox.size, " actors ", actors.size)
		await record(vp,"layout" if pixels == SIZES[0] else "layout-%dx%d" % [pixels.x,pixels.y])
		for header in ["Journal","CheckShopButton","DeckButton","ActionSummary","TurnLabel"]:
			assert(bounds.encloses(game.get_node(header).get_global_rect()))
		game.archive.overview()
		await _settle()
		var paper: Rect2 = game.archive.paper.get_global_rect()
		assert(bounds.encloses(paper) and paper.get_center().distance_to(bounds.get_center()) < 1)
		assert(paper.encloses(game.archive.footer.get_global_rect()))
		assert(paper.encloses(game.archive.close_button.get_global_rect()))
		game.archive.back()
		for sheet in [shop, item]:
			if sheet == shop:
				game._on_check_shop_button_pressed()
			else:
				game.rows[104].check_item_button.pressed.emit()
				assert(item.player_id == 104)
			await _settle()
			assert(sheet.get_global_rect() == bounds and sheet.visible)
			assert(sheet.get_node("Background").get_global_rect() == bounds)
			assert(bounds.encloses(sheet.get_node("BackToGameButton").get_global_rect()))
			assert(not sheet.get_node("ScrollContainer").get_global_rect().intersects(sheet.get_node("BackToGameButton").get_global_rect()))
			if pixels == SIZES[0]:
				await record(vp,sheet.name)
			if sheet == item:
				var lines := []
				for label in item.cards.find_children("*", "Label", true, false):
					lines.append(label.text)
				var body := "\n".join(lines)
				for expected in [Game.C.ROLES[Game.C.role_id("黑客")].skill, Game.C.card(5620).flavor, Game.C.description(6410), "已借用", "已用过保留机会", "终局计 80 分"]:
					assert(expected in body, expected)
				for resource in Game.C.RESOURCES:
					assert(resource in body)
				assert(item.cards.find_children("*", "Button", true, false).is_empty())
			game._back()
			assert(not sheet.visible and menu.visible)
	assert(game.state.revision == 1)
	var select := preload("res://scenes/choose_character/choose_character.tscn").instantiate()
	select.network = peer
	select.lobby_host = peer.STEAM_ID
	vp.add_child(select)
	await _settle()
	assert(select.theme == game.theme and select.theme.default_font != null)
	assert(select.container.get_child_count() == Game.C.roles().size())
	assert(select.size.x == 1152)
	for card in select.container.get_children():
		assert(card.size.x <= select.container.size.x)
		assert(card.get_global_rect().encloses(card.choose_button.get_global_rect()))
	assert(not select.get_node("ScrollContainer").get_global_rect().intersects(select.get_node("StartGameButton").get_global_rect()))
	await record(vp,"selection")
	vp.free()
	peer.free()
	print("Layout OK")
	get_tree().quit()
