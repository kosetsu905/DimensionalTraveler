extends Resource
class_name ShopCardStats

@export var id: int
@export var name: String
@export var description: String
@export var cost: ShopCardCost
@export var effect: String


func get_cost_string():
	return cost.cost_to_string(cost)
