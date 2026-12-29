extends "res://tests/desk.gd"


func run() -> void:
	var employee: CharacterStats = preload("res://characters/BlueEyes.tres")
	var shop: ShopCardStats = preload("res://deck/shop_cards/extra_communicator_zeta.tres")
	var meteor: EventCardStats = preload("res://deck/wild_cards/fallen_meteor.tres")
	var bonus: BaseEventStats = preload("res://deck/base_cards/bonus.tres")
	assert(C.character(0) == employee)
	assert(C.card(5060).asset == shop and C.card(1390).asset == meteor)
	assert(C.card(7450).asset == bonus and C.card(7451).asset == bonus)
	var old_price := shop.cost.amount
	shop.cost.amount = 39
	assert(C.quotes(5060, true)[0][0] == 19)
	shop.cost.amount = old_price
	var p := employee.Str
	employee.Str = 16
	var g = desk([0],6)
	employee.Str = p
	assert(g.players[A].stats[0] == 16)
	var effect: EventCardEffect = meteor.options[0].success_effects[1]
	var before := effect.value
	effect.value = 9
	g.players[A].plane = 1
	top(g,C.WILD,1390)
	top(g,C.BASE,7450)
	g.play()
	move(g,"explore")
	choose(g,"坠落的陨石A")
	effect.value = before
	assert(g.players[A].wallet[2] == 9)
	var amount := bonus.amount
	bonus.amount = 37
	move(g,"end")
	bonus.amount = amount
	assert(g.players[A].wallet[0] == 47)
	g.close()
	g.free()
	for pile: CardPile in C.PILES:
		var copy := pile.custom_duplicate()
		assert(copy.cards.size() == pile.cards.size())
		copy.draw_card()
		assert(copy.cards.size() + 1 == pile.cards.size())
	print("Resources native CharacterStats, CardPile, ShopCardCost, BaseEventStats, EventCardEffect OK")
	get_tree().quit()
