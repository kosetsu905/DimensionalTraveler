extends PanelContainer

const C = preload("res://deck/catalog.gd")
const UI = preload("res://scenes/game/display.gd")

signal check_item_pressed(id: int)
var changes: Label
var steam_id := 0
@onready var avatar: TextureRect = $Content/Top/Avatar
@onready var player_name: Label = $Content/Top/Identity/Player
@onready var role: Label = $Content/Top/Identity/Role
@onready var check_item_button: Button = $Content/Top/Detail
@onready var skill: Label = $Content/Skill


func _ready() -> void:
	Steam.avatar_loaded.connect(_on_avatar_loaded)
	check_item_button.pressed.connect(func(): check_item_pressed.emit(steam_id))
	for i in 3:
		UI.caption($Content/Stats, "", 15)
	skill.add_theme_color_override("font_color", UI.GREEN)
	role.add_theme_color_override("font_color", UI.MUTED)
	$Content/Bag.add_theme_color_override("font_color", UI.MUTED)
	changes = UI.caption($Content, "", 15, UI.GREEN)
	changes.hide()
	$Content.move_child(changes,$Content/Status.get_index()+1)
	avatar.hide()


func show_change(previous: Dictionary, current: Dictionary) -> void:
	changes.hide()
	if previous.is_empty():
		return
	var values := []
	for key in ["stats","limits","wallet"]:
		for i in current[key].size():
			var amount: int = current[key][i] - previous[key][i]
			if amount:
				var field: String = C.RESOURCES[i] if key == "wallet" else C.STATS[i]
				values.append("%s%s %+d" % [field,"上限" if key == "limits" else "",amount])
	if values:
		changes.text = "本次　" + "　".join(values)
		changes.add_theme_color_override("font_color", UI.RED if values.all(func(s): return "-" in s) else UI.GREEN)
		changes.show()


func set_player(p: Dictionary) -> void:
	steam_id = p.id
	player_name.tooltip_text = p.name
	if Steamworks.lobby_id != 0:
		Steam.getPlayerAvatar(Steam.AVATAR_MEDIUM, steam_id)


func _on_avatar_loaded(id, _width, buffer) -> void:
	if id != steam_id or buffer.is_empty():
		return
	var side := int(sqrt(buffer.size() / 4))
	var image := Image.create_from_data(side, side, false, Image.FORMAT_RGBA8, buffer)
	avatar.texture = ImageTexture.create_from_image(image)
	avatar.show()


func show_player(p: Dictionary, current: int, round_no: int, own: bool, pair: bool) -> void:
	var active := current == steam_id
	var card := UI.style(UI.PAPER, 10, UI.RED if active else UI.RULE)
	card.border_width_left = 4 if active else 1
	add_theme_stylebox_override("panel", card)
	player_name.text = ("行动中 · " if active else "") + ("我 · " if own else "") + p.name
	player_name.add_theme_color_override("font_color", UI.RED if active else UI.INK)
	var plane: String = "休整中" if p.rest_until >= round_no and p.rest_until else C.PLANES[p.plane]
	role.text = "%s　%s" % [p.role, plane]
	for i in 3:
		var label: Label = $Content/Stats.get_child(i)
		label.text = "%s %d/%d" % [C.STATS[i], p.stats[i], p.limits[i]]
		label.add_theme_color_override("font_color", UI.RED if p.stats[i] <= 2 else UI.INK)
	var state := "通货 %d" % p.wallet[0]
	if p.traits.has("form"):
		state += "　" + p.traits.form
	if p.traits.get("sheep_next", false):
		state += "　下回合变羊"
	if p.tokens:
		state += "　" + UI.token_text(p.tokens)
	$Content/Status.text = state
	var text: String = C.ROLES[C.role_id(p.role)].skill
	skill.text = ("技能　" + text) if text else "无额外技能"
	skill.visible = own or pair
	check_item_button.text = "详情" if skill.visible else "技能与详情"
	check_item_button.tooltip_text = "查看角色、资源、指示物和完整物品说明"
	$Content/Bag.visible = not p.bag.is_empty()
	$Content/Bag.text = "物品　" + "、".join(p.bag.map(C.title))
	$Content/Bag.tooltip_text = $Content/Bag.text
