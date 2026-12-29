extends Control

const C = preload("res://deck/catalog.gd")
const CHARACTER_DETAIL = preload("res://scenes/character_detail/character_detail.tscn")

@onready var container: HFlowContainer = $ScrollContainer/Cards
var network := Steamworks
var lobby_host := 0
var members := {}
var player_character := {}
var serial := 0


func _ready() -> void:
	if network.lobby_id:
		lobby_host = Steam.getLobbyOwner(network.lobby_id)
	for member in network.lobby_members:
		members[member.id] = member.name
	for index in C.roles():
		var node: CharacterDetail = CHARACTER_DETAIL.instantiate()
		node.character = C.character(index)
		node.tooltip_text = C.ROLES[index].flavor
		container.add_child(node)
		node.choose_pressed.connect(_on_choose_button_pressed)
	refresh()
	if network.STEAM_ID != lobby_host and lobby_host != 0:
		network._node_rpc(self, "select_character", [network.STEAM_ID, -1])


func _on_choose_button_pressed(data: Dictionary) -> void:
	if lobby_host == network.STEAM_ID:
		select_character(network.STEAM_ID, data.id)
	else:
		network._node_rpc(self, "select_character", [network.STEAM_ID, data.id])


# 同时点中同一角色时，以房主收到的先后顺序为准。-1 用于场景加载后同步。
func select_character(id: int, role: int) -> void:
	if lobby_host != network.STEAM_ID or not members.has(id):
		return
	var next := player_character.duplicate()
	if role in C.roles() and not next.values().has(role):
		next[id] = role
	network._node_rpc_sync(self, "update_selection", [serial + 1, next])


func valid(roster: Dictionary) -> bool:
	var taken := []
	for id in roster:
		var index = roster[id]
		if not members.has(id) or not index is int or index not in C.roles() or index in taken:
			return false
		taken.append(index)
	return true


func update_selection(rev: int, roster: Dictionary) -> void:
	if rev <= serial or not valid(roster):
		return
	serial = rev
	player_character = roster
	refresh()


func refresh() -> void:
	for node in container.get_children():
		var who = player_character.find_key(node.character.id)
		node.choose_button.disabled = who != null
		node.choose_button.tooltip_text = "" if who == null else "已由 %s 选择" % members[who]
		node.choose_button.text = "选择" if who == null else str(members[who]).left(12)
	var ready_count := player_character.size()
	$Title.text = "选择角色　%d / %d" % [ready_count, members.size()]
	$StartGameButton.disabled = lobby_host != network.STEAM_ID or ready_count == 0 or ready_count != members.size()
	$StartGameButton.tooltip_text = "须等所有玩家选好角色" if lobby_host == network.STEAM_ID else "由房主开始游戏"
	$StartGameButton.text = "开始游戏" if lobby_host == network.STEAM_ID else "等待房主"


func _on_start_game_button_pressed() -> void:
	if lobby_host != network.STEAM_ID or $StartGameButton.disabled:
		return
	$StartGameButton.disabled = true
	var key := "%s-%s-%s" % [network.lobby_id, lobby_host, Time.get_ticks_usec()]
	network._node_rpc_sync(self, "start_game", [player_character, key])


func start_game(roster: Dictionary, key: String) -> void:
	if valid(roster) and roster.size() == members.size() and not key.is_empty():
		network.begin_match(key, roster)
		get_tree().change_scene_to_file("res://scenes/game/game.tscn")
