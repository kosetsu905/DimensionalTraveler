extends Control

@onready var h_box_container: HBoxContainer = $HBoxContainer

@onready var v_box_container: VBoxContainer = $HBoxContainer/VBoxContainer
@onready var v_box_container_2: VBoxContainer = $HBoxContainer/VBoxContainer2
@onready var v_box_container_3: VBoxContainer = $HBoxContainer/VBoxContainer3

@onready var shop_card: ShopCard = $HBoxContainer/VBoxContainer/ShopCard
@onready var shop_card_2: ShopCard = $HBoxContainer/VBoxContainer2/ShopCard2
@onready var shop_card_3: ShopCard = $HBoxContainer/VBoxContainer3/ShopCard3

@onready var buy_button_0: Button = $HBoxContainer/VBoxContainer/BuyButton0
@onready var buy_button_1: Button = $HBoxContainer/VBoxContainer2/BuyButton1
@onready var buy_button_2: Button = $HBoxContainer/VBoxContainer3/BuyButton2

@onready var back_to_game_button: Button = $BackToGameButton

signal purchase_done(card_index: int)

func _ready() -> void:
	if shop_card.shop_card:
		shop_card._init_from_shop_card()
	if shop_card_2.shop_card:
		shop_card_2._init_from_shop_card()
	if shop_card_3.shop_card:
		shop_card_3._init_from_shop_card()
	buy_button_0.pressed.connect(_on_buy_button_pressed.bind(0))
	buy_button_1.pressed.connect(_on_buy_button_pressed.bind(1))
	buy_button_2.pressed.connect(_on_buy_button_pressed.bind(2))
	

func _on_buy_button_pressed(card_index: int):
	self.visible = false
	purchase_done.emit(card_index)


func _on_back_to_game_button_pressed() -> void:
	self.visible = false
