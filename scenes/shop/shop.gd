extends Control

@onready var shop_card: ShopCard = $HBoxContainer/ShopCard
@onready var shop_card_2: ShopCard = $HBoxContainer/ShopCard2
@onready var shop_card_3: ShopCard = $HBoxContainer/ShopCard3

@onready var buy_button_0: Button = $BuyButton0
@onready var buy_button_1: Button = $BuyButton1
@onready var buy_button_2: Button = $BuyButton2

func _ready() -> void:
	if shop_card.shop_card:
		shop_card._init_from_shop_card()
	if shop_card_2.shop_card:
		shop_card_2._init_from_shop_card()
	if shop_card_3.shop_card:
		shop_card_3._init_from_shop_card()
	#$ChooseButton0.pressed.connect(_on_choose_button_pressed.bind(BLUE_EYES.to_dict()))
	#$ChooseButton1.pressed.connect(_on_choose_button_pressed.bind(RED_CLOTH.to_dict()))
	#$ChooseButton2.pressed.connect(_on_choose_button_pressed.bind(YELLOW_HAIR.to_dict()))
	

#func _on_choose_button_pressed(character_stats_dict):
#	Steamworks._node_rpc_sync(self, "select_character", [Steamworks.STEAM_ID, character_stats_dict])


func _on_back_to_game_button_pressed() -> void:
	self.visible = false
