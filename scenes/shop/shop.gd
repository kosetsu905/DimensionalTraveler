extends Control

@onready var h_box_container: HFlowContainer = $ScrollContainer/Cards
@onready var back_to_game_button: Button = $BackToGameButton

const SHOP_CARD = preload("res://scenes/shop_card/shop_card.tscn")

signal purchase_done(card: ShopCard)

var cards: Array[ShopCard] = []

func set_cards(card_stats: Array):
	$ScrollContainer.scroll_vertical = 0

	for c in cards:
		h_box_container.remove_child(c)
		c.queue_free()

	cards.clear()

	for stat in card_stats:

		var card: ShopCard = SHOP_CARD.instantiate()
		h_box_container.add_child(card)
		
		card.shop_card = stat
		card._init_from_shop_card()
		card.action_button.text = "购买"

		card.action_pressed.connect(_on_buy_button_pressed)

		cards.append(card)
	

func refresh_prices(currency_divisor: int) -> void:
	for card in cards:
		card.currency_divisor = currency_divisor
		card._init_from_shop_card()


func _on_buy_button_pressed(card: ShopCard):
	self.visible = false
	purchase_done.emit(card)


func _on_back_to_game_button_pressed() -> void:
	self.visible = false
