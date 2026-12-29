extends "res://scenes/shop/shop.gd"


var player_id := 0
var row_avatar: TextureRect


func refresh(v: Dictionary, self_id: int) -> void:
	if player_id:
		show_player(v, player_id, player_id == self_id, true)
	else:
		show_decks(v, true)


func show_player(v: Dictionary, id: int, can_use: bool, refreshing := false) -> void:
	player_id = id
	var p: Dictionary = v.players[id]
	open("%s　·　%s" % [p.name.left(10), p.role], v, refreshing)
	var role: Dictionary = C.ROLES[C.role_id(p.role)]
	var status := "先手点数 %d　·　%s" % [v.initiative[id], C.PLANES[p.plane]]
	if p.traits.has("form"):
		status += "\n本回合属性　" + p.traits.form
	if p.traits.get("sheep_next",false):
		status += "\n下回合变为绵羊"
	if p.traits.get("borrowed",[]):
		status += "\n已借用　" + "、".join(p.traits.borrowed.map(func(i): return v.players[i].name))
	if p.rest_until > 0 and p.rest_until >= v.round:
		status += "\n休整至第 %d 轮结束" % mini(6, p.rest_until)
	var profile := UI.card(cards, p.role, p.name, role.skill if role.skill else "无额外技能", role.flavor, UI.GREEN)
	profile.get_parent().set_meta("entity", -2)
	if row_avatar and row_avatar.texture:
		var portrait := TextureRect.new()
		portrait.texture = row_avatar.texture
		portrait.custom_minimum_size = Vector2(56, 56)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		profile.add_child(portrait)
		profile.move_child(portrait, 0)
	UI.caption(profile, status, 16, UI.MUTED)
	var stats := []
	for i in 3:
		stats.append("%s %d/%d" % [C.STATS[i], p.stats[i], p.limits[i]])
	var wallet := []
	for i in range(1, 7, 2):
		wallet.append("%s %d　%s %d" % [C.RESOURCES[i], p.wallet[i], C.RESOURCES[i+1], p.wallet[i+1]])
	var values := UI.card(cards, "随身资源", "　".join(stats), "通货 %d\n%s" % [p.wallet[0], "\n".join(wallet)],
		"指示物　" + (UI.token_text(p.tokens) if p.tokens else "无"))
	values.get_parent().set_meta("entity", -3)
	UI.caption(values, "持有物品 %d 件" % p.bag.size(), 17, UI.MUTED)
	for c in p.bag:
		var box := UI.card(cards, Actions.card_label(c), C.DECKS[C.card(c).deck], C.description(c), C.card(c).flavor)
		box.get_parent().set_meta("entity", c)
		var flag: Dictionary = v.flags.get(c, {})
		if flag.has("stat"):
			UI.caption(box, C.STATS[flag.stat] + "消耗降低 1 点", 17, UI.GREEN)
		if flag.has("due"):
			UI.caption(box, "第 %d 个本人回合结束时还款" % flag.due, 17, UI.RED)
		elif flag.get("paid"):
			UI.caption(box, "已还款", 17, UI.MUTED)
		elif flag.get("spent"):
			UI.caption(box, "已使用，等待魔女的委托", 17, UI.MUTED)
		if flag.get("retained", false):
			UI.caption(box, "已用过保留机会", 17, UI.MUTED)
		if C.title(c) == "后悔药" and not flag.get("spent", false):
			UI.caption(box, "可使用 1 次", 17, UI.GREEN)
		if C.points(c):
			UI.caption(box, "终局计 %d 分" % C.points(c), 17, UI.RED)
		if can_use:
			for action in ["使用道具", "使用宝物"]:
				add_shortcut(v, box, c, action)


func show_decks(v: Dictionary, refreshing := false) -> void:
	player_id = 0
	open("公共牌堆　·　牌顶与弃牌", v, refreshing)
	for deck in C.DECKS.size():
		var top: String = C.title(v.face_up[deck]) if v.face_up.has(deck) else "未公开"
		var pile: Array = v.discards[deck].duplicate()
		pile.reverse()
		var body := "牌顶　" + top
		if deck == C.COLLECTION:
			body = "库存　" + "、".join(v.collections.map(func(c): return C.title(c)))
		var subtitle := "剩余 %d　·　弃置 %d" % [v.counts[deck], pile.size()]
		var discarded := "、".join(pile.map(func(c): return C.title(c)))
		UI.card(cards, C.DECKS[deck], subtitle, body, discarded).get_parent().set_meta("entity", -10-deck)
	for trap in v.traps:
		UI.card(cards, "捕兽陷阱", C.PLANES[v.traps[trap]], C.description(trap))
	for c in v.active + v.face_up.values():
		UI.card(cards, C.title(c), C.DECKS[C.card(c).deck], C.description(c), C.card(c).flavor)

	for c in C.cards_in(C.COLLECTION):
		var left := 1 if c in v.collections else 0
		UI.card(cards, C.title(c), "藏品　·　余 %d 件" % left, C.description(c), "计 %d 分" % C.points(c), UI.GREEN if left else UI.MUTED)
