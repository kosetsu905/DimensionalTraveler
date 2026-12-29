class_name BaseEventStats
extends CardStats

enum Effect { BONUS, LEISURE, CLEARANCE, AROMA }

@export var effect: Effect
@export_range(1, 1000) var amount: int = 1
