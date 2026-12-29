class_name ShopCardCost
extends Resource

enum Type {
	RESOURCE, # 单一资源
	AND,      # 相加
	OR        # 或
}

@export var type: Type

enum ResourceType {
	CURRENCY, # 通货
	RAW_STONE, # 原石
	WILD_CRYSTAL, # 荒野结晶
	DATA_CHIP, # 芯片
	ENERGY_CORE, # 能源核心
	ARCANE_DUST, # 魔尘
	ARCANE_CRYSTAL # 奥术水晶
}
# RESOURCE用
@export var resource_type: ResourceType
@export var amount: int

# AND / OR用
# Godot 4.6.1 中自引用的导出数组会在退出时保留本脚本。展开前检查子项。
@export var children: Array[Resource]


static func get_resource_name(this_resource_type: ResourceType) -> String:
	match this_resource_type:
		ResourceType.CURRENCY:
			return "通货"
		ResourceType.RAW_STONE:
			return "原石"
		ResourceType.WILD_CRYSTAL:
			return "荒野结晶"
		ResourceType.DATA_CHIP:
			return "芯片"
		ResourceType.ENERGY_CORE:
			return "能源核心"
		ResourceType.ARCANE_DUST:
			return "魔尘"
		ResourceType.ARCANE_CRYSTAL:
			return "奥术水晶"
	return ""


static func format_payment(option: Dictionary) -> String:
	var parts: PackedStringArray = []
	for resource in option:
		parts.append("%s×%d" % [get_resource_name(resource), option[resource]])
	return " + ".join(parts)


func cost_to_string(currency_divisor := 1) -> String:
	var prices: PackedStringArray = []
	for option in get_quotes(currency_divisor):
		prices.append(format_payment(option))
	return " / ".join(prices)


func get_character_resource(stats: CharacterStats, rtype: ResourceType) -> int:
	match rtype:
		ResourceType.CURRENCY:
			return stats.currency
		ResourceType.RAW_STONE:
			return stats.raw_stone
		ResourceType.WILD_CRYSTAL:
			return stats.wild_crystal
		ResourceType.DATA_CHIP:
			return stats.data_chip
		ResourceType.ENERGY_CORE:
			return stats.energy_core
		ResourceType.ARCANE_DUST:
			return stats.arcane_dust
		ResourceType.ARCANE_CRYSTAL:
			return stats.arcane_crystal
	return 0


func can_afford(stats: CharacterStats, currency_divisor := 1) -> bool:
	return not get_affordable_options(stats, currency_divisor).is_empty()


func get_payment_options() -> Array[Dictionary]:
	if type == Type.RESOURCE:
		return [{resource_type: amount}]
	if children.is_empty() or not children.all(func(child): return child is ShopCardCost):
		return []
	var options: Array[Dictionary] = []
	if type == Type.OR:
		for child: ShopCardCost in children:
			options.append_array(child.get_payment_options())
	elif type == Type.AND:
		options.append({})
		for child: ShopCardCost in children:
			var alternatives := child.get_payment_options()
			var combinations: Array[Dictionary] = []
			for current in options:
				for alternative in alternatives:
					var merged := current.duplicate()
					for resource in alternative:
						merged[resource] = merged.get(resource, 0) + alternative[resource]
					combinations.append(merged)
			options = combinations
	return options


# 每次展开都会得到新的字典，折扣只作用于每种组合的通货总额。
func get_quotes(currency_divisor := 1) -> Array[Dictionary]:
	var options := get_payment_options()
	if currency_divisor > 1:
		for option in options:
			if option.has(ResourceType.CURRENCY):
				option[ResourceType.CURRENCY] = floori(float(option[ResourceType.CURRENCY]) / currency_divisor)
	return options


func get_affordable_options(stats: CharacterStats, currency_divisor := 1) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for option in get_quotes(currency_divisor):
		var affordable := true
		for resource in option:
			if get_character_resource(stats, resource) < option[resource]:
				affordable = false
				break
		if affordable:
			result.append(option)
	return result
