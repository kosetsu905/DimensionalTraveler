class_name EventCardOption
extends Resource

@export_multiline var text: String
@export var text_includes_effects := false
@export var conditions: Array[EventCardCondition]

enum StatType{STR_CURRENT, INT_CURRENT, WIL_CURRENT, NONE}
@export var stat_check: StatType = StatType.NONE
@export var second_check: StatType = StatType.NONE
@export var any_condition := false
@export var required_token := ""
@export var keep_token := false
@export var currency_cost := 0
@export var dust_cost := 0
@export var retry_with_will := false

@export var success_effects: Array[EventCardEffect]
@export var fail_effects: Array[EventCardEffect]


func get_stat_check_name() -> String:
	match stat_check:
		StatType.STR_CURRENT:
			return "体能※"
		StatType.INT_CURRENT:
			return "脑力※"
		StatType.WIL_CURRENT:
			return "意志※"
	return ""


func _to_string() -> String:
	if text_includes_effects:
		return text
	var _text := ""
	var _strings: PackedStringArray = []
	for condition in conditions:
		_strings.append(condition._to_string())
	if stat_check != StatType.NONE:
		_strings.append(get_stat_check_name())
	if not _strings.is_empty():
		_text += "（" + "且".join(_strings) + "）"
	_text += text.strip_edges()
	if not fail_effects.is_empty():
		_text += "成功则"
	_strings.clear()
	for effect in success_effects:
		_strings.append(effect._to_string())
	_text += "， ".join(_strings)
	if not fail_effects.is_empty():
		_strings.clear()
		for effect in fail_effects:
			_strings.append(effect._to_string())
		_text += "。失败则" + "， ".join(_strings)
	_text += "。"
	return _text


func meet_condition(stats: CharacterStats) -> bool:
	for condition in conditions:
		if not condition.meet_condition(stats):
			return false
	return true


func check_success(roll: int, stats: CharacterStats) -> bool:
	match stat_check:
		StatType.STR_CURRENT:
			return stats.Str_current >= roll
		StatType.INT_CURRENT:
			return stats.Int_current >= roll
		StatType.WIL_CURRENT:
			return stats.Wil_current >= roll
	return false
