class_name CardPile
extends Resource

@export var cards: Array[CardStats] = []


func empty() -> bool:
	return cards.is_empty()


func draw_card() -> CardStats:
	var card = cards.pop_front()
	return card


func add_card(card: CardStats):
	cards.append(card)


func shuffle() -> void:
	cards.shuffle()


func clear() -> void:
	cards.clear()


# We need this method because of a Godot issue
# reported here:
# https://github.com/godotengine/godot/issues/74918
func duplicate_cards() -> Array[CardStats]:
	var new_array: Array[CardStats] = []
	
	for card: CardStats in cards:
		new_array.append(card.custom_duplicate())
	
	return new_array


# We need this method because of a Godot issue
# reported here:
# https://github.com/godotengine/godot/issues/74918
func custom_duplicate() -> CardPile:
	var new_card_pile := CardPile.new()
	new_card_pile.cards = duplicate_cards()
	
	return new_card_pile


func _to_string() -> String:
	var _card_strings: PackedStringArray = []
	for i in range(cards.size()):
		_card_strings.append("%s: %s" % [i+1, cards[i].name])
	return "\n".join(_card_strings)
