class_name BaseEventStats
extends CardStats

enum Effect {
	BONUS, LEISURE, CLEARANCE, AROMA, LOGISTICS, SAIL, SHUTTLE, EMERGENCY,
	TIMETABLE, EXPANSION, TRACKING, TREASURE_BOX, GIVEAWAY,
}

@export_multiline var details: String

@export var effect: Effect
@export_range(1, 1000) var amount: int = 1
