class_name BaseEventStats
extends CardStats

enum Effect {
	BONUS, LEISURE, CLEARANCE, AROMA, LOGISTICS, SAIL, SHUTTLE, EMERGENCY,
	TIMETABLE, EXPANSION, TRACKING, TREASURE_BOX, GIVEAWAY,
}

## 对局下方显示的简短效果。完整效果和背景文字在牌堆详情中查看。
@export var brief: String
@export_multiline var details: String

@export var effect: Effect
@export_range(1, 1000) var amount: int = 1
