extends Control

const C = preload("res://deck/catalog.gd")

var Steam_id := 0 # steam id
var avatar: Image = null # 头像

@export var character: CharacterStats

@onready var str_label: Label = $VBoxContainer/HBoxContainer/Str
@onready var int_label: Label = $VBoxContainer/HBoxContainer/Int
@onready var wil_label: Label = $VBoxContainer/HBoxContainer/Wil
@onready var character_name_label: Label = $VBoxContainer/HBoxContainer2/CharacterName
@onready var plane_label: Label = $VBoxContainer/HBoxContainer2/Plane
@onready var currency_label: Label = $VBoxContainer/HBoxContainer2/Currency
@onready var raw_stone_label: Label = $VBoxContainer/HBoxContainer3/RawStone
@onready var wild_crystal_label: Label = $VBoxContainer/HBoxContainer3/WildCrystal
@onready var data_chip_label: Label = $VBoxContainer/HBoxContainer3/DataChip
@onready var energy_core_label: Label = $VBoxContainer/HBoxContainer4/EnergyCore
@onready var arcane_dust_label: Label = $VBoxContainer/HBoxContainer4/ArcaneDust
@onready var arcane_crystal_label: Label = $VBoxContainer/HBoxContainer4/ArcaneCrystal
@onready var token_label: Label = $VBoxContainer/Token
@onready var item_label: Label = $VBoxContainer/Item

@onready var check_item_button: Button = $VBoxContainer2/CheckItemButton

signal check_item_pressed(id: int)


func _ready() -> void:
	Steam.avatar_loaded.connect(_on_avatar_loaded)
	if character:
		character.stats_changed.connect(update_from_character)
		_init_from_character()


func setData(_json):
	Steam_id = _json["id"]
	$VBoxContainer/HBoxContainer2/Name.text = _json["name"]
	$VBoxContainer/HBoxContainer2/Name.tooltip_text = _json["name"]
	if Steamworks.lobby_id != 0:
		Steam.getPlayerAvatar(Steam.AVATAR_MEDIUM, Steam_id)


func _on_avatar_loaded(_id, _size, buffer):
	if _id != Steam_id:
		return

	if buffer.is_empty():
		return

	var avatar_size := int(sqrt(buffer.size() / 4))

	var image := Image.create_from_data(
		avatar_size,
		avatar_size,
		false,
		Image.FORMAT_RGBA8,
		buffer
	)

	var texture := ImageTexture.create_from_image(image)

	$VBoxContainer2/Avatar.texture = texture


func _init_from_character():
	character_name_label.text = character.name
	update_from_character()


func update_from_character():
	plane_label.text = character.get_plane_name()
	currency_label.text = "通货： %d" % character.currency
	str_label.text = "体能： %d/%d" % [character.Str_current, character.Str]
	int_label.text = "脑力： %d/%d" % [character.Int_current, character.Int]
	wil_label.text = "意志： %d/%d" % [character.Wil_current, character.Wil]
	raw_stone_label.text = "原石： %d" % character.raw_stone
	wild_crystal_label.text = "荒野结晶： %d" % character.wild_crystal
	data_chip_label.text = "芯片： %d" % character.data_chip
	energy_core_label.text = "能源核心： %d" % character.energy_core
	arcane_dust_label.text = "魔尘： %d" % character.arcane_dust
	arcane_crystal_label.text = "奥术水晶： %d" % character.arcane_crystal
	token_label.text = "指示物： %s" % character.get_token_string()
	item_label.text = "道具： %s" % character.get_item_string()


func _on_check_item_button_pressed() -> void:
	check_item_pressed.emit(Steam_id)


func show_player(p: Dictionary, current: int, round_no: int) -> void:
	character_name_label.text = "绵羊" if p.traits.get("form") == "绵羊" else p.role
	character_name_label.tooltip_text = C.ROLES[C.role_id(p.role)].skill
	plane_label.text = "休整中" if p.rest_until >= round_no and p.rest_until else C.PLANES[p.plane]
	currency_label.text = "通货 %d" % p.wallet[0]
	for i in 3:
		var stat: Label = [str_label, int_label, wil_label][i]
		stat.text = "%s %d/%d" % [C.STATS[i], p.stats[i], p.limits[i]]
		stat.add_theme_color_override("font_color", Color("903621") if p.stats[i] <= 2 else Color("332d26"))
	var resources := [raw_stone_label, wild_crystal_label, data_chip_label, energy_core_label, arcane_dust_label, arcane_crystal_label]
	for i in resources.size():
		resources[i].text = "%s %d" % [C.RESOURCES[i+1], p.wallet[i+1]]
	var tokens: Array = p.tokens.filter(func(n): return n != "电池")
	if p.traits.get("sheep_next",false):
		tokens.append("下回合变羊")
	if p.traits.has("form"):
		tokens.append(p.traits.form)
	if "电池" in p.tokens:
		tokens.append("电池×%d" % p.tokens.count("电池"))
	token_label.text = "指示物　" + "、".join(tokens)
	item_label.text = "物品　" + "、".join(p.bag.map(func(card): return C.title(card)))
	check_item_button.text = "详情"
	check_item_button.theme_type_variation = &"Primary" if current == Steam_id else &"Button"
