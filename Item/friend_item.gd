extends Control

const UI = preload("res://scenes/game/display.gd")

var Steam_id := 0 # steam id
var status := 0 # 用户状态
var avatar: Image = null # 头像
@onready var invite_button: Button = $InviteButton

signal InviteBtnClicked(_id)


func _ready() -> void:
	Steam.avatar_loaded.connect(_on_avatar_loaded)


func setData(_json):
	Steam_id = _json["id"]
	$Name.text = _json["name"]
	status = _json["status"]
	Steam.getPlayerAvatar(Steam.AVATAR_MEDIUM, Steam_id)
	setStatus()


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


func setStatus():
	match status:
		0: $Status.text = "离线"
		_: $Status.text = "在线"
	$Status.add_theme_color_override("font_color", UI.MUTED if status == 0 else UI.GREEN)
	$Name.tooltip_text = $Name.text
	invite_button.tooltip_text = "好友离线" if status == 0 else ""
	invite_button.disabled = status == 0


func _on_invite_button_pressed() -> void:
	if status == 0:
		print("用户不在线")
	else:
		InviteBtnClicked.emit(Steam_id)
