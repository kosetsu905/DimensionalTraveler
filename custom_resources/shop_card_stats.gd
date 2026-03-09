extends Resource
class_name ShopCardStats

@export var id: int
@export var name: String
@export var description: String
@export var cost: ShopCardCost
@export var effect: String


func get_cost_string():
	return cost.cost_to_string(cost)


func can_afford(stats: CharacterStats) -> bool:
	return cost.can_afford(stats)


func get_affordable_options(stats: CharacterStats) -> Array[Dictionary]:
	return cost.get_affordable_options(stats)
