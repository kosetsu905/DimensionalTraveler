extends Control

@onready var shop_card: ShopCard = $HBoxContainer/ShopCard
@onready var shop_card_2: ShopCard = $HBoxContainer/ShopCard2
@onready var shop_card_3: ShopCard = $HBoxContainer/ShopCard3

@onready var buy_button_0: Button = $BuyButton0
@onready var buy_button_1: Button = $BuyButton1
@onready var buy_button_2: Button = $BuyButton2

@onready var back_to_game_button: Button = $BackToGameButton

signal purchase_done(card_index: int)

func _ready() -> void:
	if shop_card.shop_card:
		shop_card._init_from_shop_card()
	if shop_card_2.shop_card:
		shop_card_2._init_from_shop_card()
	if shop_card_3.shop_card:
		shop_card_3._init_from_shop_card()
	$BuyButton0.pressed.connect(_on_buy_button_pressed.bind(0))
	$BuyButton1.pressed.connect(_on_buy_button_pressed.bind(1))
	$BuyButton2.pressed.connect(_on_buy_button_pressed.bind(2))
	

func _on_buy_button_pressed(card_index: int):
	self.visible = false
	purchase_done.emit(card_index)


func _on_back_to_game_button_pressed() -> void:
	self.visible = false
