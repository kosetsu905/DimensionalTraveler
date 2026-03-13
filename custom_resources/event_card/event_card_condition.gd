class_name EventCardCondition
extends Resource

enum StatType {STR_CURRENT, INT_CURRENT, WIL_CURRENT}
@export var stat_type: StatType
enum OperatorType {GE, LE} # ">=", "<="
@export var operator: OperatorType
@export var value: int


func _to_string() -> String:
	var stat_type_string := ""
	match stat_type:
		StatType.STR_CURRENT:
			stat_type_string = "体能"
		StatType.INT_CURRENT:
			stat_type_string = "脑力"
		StatType.WIL_CURRENT:
			stat_type_string = "意志"
	var operator_string := ""
	match operator:
		OperatorType.GE:
			operator_string = ">="
		OperatorType.LE:
			operator_string = "<="
	return stat_type_string + operator_string + str(value)
