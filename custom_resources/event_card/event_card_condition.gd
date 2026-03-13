class_name EventCardCondition
extends Resource

enum StatType {STR_CURRENT, INT_CURRENT, WIL_CURRENT}
@export var stat_type: StatType
enum OperatorType {GE, LE} # ">=", "<="
@export var operator: OperatorType
@export var value: int
