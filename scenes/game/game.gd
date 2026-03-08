extends Control

@onready var log_container = $Log/VBoxContainer


func _ready():
	randomize()

	if Steam.getLobbyOwner(Steamworks.lobby_id) == Steamworks.STEAM_ID:
		start_roll()


func start_roll():

	var players = Steamworks.lobby_members
	var available_rolls = []

	for i in range(1, 21):
		available_rolls.append(i)

	available_rolls.shuffle()

	for i in range(players.size()):
		var steam_id = players[i]["id"]
		var roll = available_rolls[i]

		Steamworks._node_rpc_sync(self, "receive_roll", [steam_id, roll])


var roll_results := {}

func receive_roll(steam_id:int, roll:int):

	roll_results[steam_id] = roll

	var steam_name = Steam.getFriendPersonaName(steam_id)

	show_roll(steam_name, roll)


func show_roll(steam_name:String, roll:int):

	var label = Label.new()
	label.text = "%s roll了 d20 : %d" % [steam_name, roll]
	label.add_theme_font_size_override("font_size", 22)

	log_container.add_child(label)
