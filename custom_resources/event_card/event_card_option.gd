class_name EventCardOption
extends Resource

@export var text: String
@export var conditions: Array[EventCardCondition]

enum StatType{STR_CURRENT, INT_CURRENT, WIL_CURRENT, NONE}
@export var stat_check: StatType

@export var success_effects: Array[EventCardEffect]
@export var fail_effects: Array[EventCardEffect]
