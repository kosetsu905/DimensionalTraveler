extends Control

var Steam_id := 0 # steam id
var avatar: Image = null # 头像

@export var character: CharacterStats
@onready var str_label: Label = $HBoxContainer/Str
@onready var int_label: Label = $HBoxContainer/Int
@onready var wil_label: Label = $HBoxContainer/Wil


func _ready() -> void:
	Steam.avatar_loaded.connect(_on_avatar_loaded)
	if character:
		_init_from_character()


func setData(_json):
	Steam_id = _json["id"]
	$Name.text = _json["name"]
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

	$Avatar.texture = texture


func _init_from_character():
	str_label.text = "体能： %d/%d" % [character.Str_current, character.Str]
	int_label.text = "脑力： %d/%d" % [character.Int_current, character.Int]
	wil_label.text = "意志： %d/%d" % [character.Wil_current, character.Wil]
