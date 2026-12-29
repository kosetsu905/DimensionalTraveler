extends CardStats
class_name ShopCardStats

@export var cost: ShopCardCost
@export var effect: String


func get_cost_string(currency_divisor := 1) -> String:
	return cost.cost_to_string(currency_divisor)


func can_afford(stats: CharacterStats, currency_divisor := 1) -> bool:
	return cost.can_afford(stats, currency_divisor)


func get_affordable_options(stats: CharacterStats, currency_divisor := 1) -> Array[Dictionary]:
	return cost.get_affordable_options(stats, currency_divisor)
