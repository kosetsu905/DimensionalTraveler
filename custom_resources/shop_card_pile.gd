class_name ShopCardPile
extends Resource

@export var cards: Array[ShopCardStats] = []


func empty() -> bool:
	return cards.is_empty()


func draw_card() -> ShopCardStats:
	var card = cards.pop_front()
	return card


func add_card(card: ShopCardStats):
	cards.append(card)


func shuffle() -> void:
	cards.shuffle()


func clear() -> void:
	cards.clear()


# We need this method because of a Godot issue
# reported here:
# https://github.com/godotengine/godot/issues/74918
func duplicate_cards() -> Array[ShopCardStats]:
	var new_array: Array[ShopCardStats] = []
	
	for card: ShopCardStats in cards:
		new_array.append(card.custom_duplicate())
	
	return new_array


# We need this method because of a Godot issue
# reported here:
# https://github.com/godotengine/godot/issues/74918
func custom_duplicate() -> ShopCardPile:
	var new_card_pile := ShopCardPile.new()
	new_card_pile.cards = duplicate_cards()
	
	return new_card_pile


func _to_string() -> String:
	var _card_strings: PackedStringArray = []
	for i in range(cards.size()):
		_card_strings.append("%s: %s" % [i+1, cards[i].name])
	return "\n".join(_card_strings)
