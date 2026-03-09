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
	RAW_STONE, # 原⽯
	WILD_CRYSTAL, # 荒野结晶
	DATA_CHIP, # 芯⽚
	ENERGY_CORE, # 能源核⼼
	ARCANE_DUST, # 魔尘
	ARCANE_CRYSTAL # 奥术⽔晶
}
# RESOURCE用
@export var resource_type: ResourceType
@export var amount: int

# AND / OR用
@export var children: Array[ShopCardCost]


func get_resource_name(this_resource_type: ResourceType) -> String:
	match this_resource_type:
		ResourceType.CURRENCY:
			return "通货"
		ResourceType.RAW_STONE:
			return "原⽯"
		ResourceType.WILD_CRYSTAL:
			return "荒野结晶"
		ResourceType.DATA_CHIP:
			return "芯⽚"
		ResourceType.ENERGY_CORE:
			return "能源核⼼"
		ResourceType.ARCANE_DUST:
			return "魔尘"
		ResourceType.ARCANE_CRYSTAL:
			return "奥术⽔晶"
	return ""


func cost_to_string(node: ShopCardCost) -> String:
	match node.type:
		ShopCardCost.Type.RESOURCE:
			return "%s×%d" % [get_resource_name(node.resource_type), node.amount]

		ShopCardCost.Type.AND:
			var parts := []
			for child in node.children:
				parts.append(cost_to_string(child))
			return " + ".join(parts)

		ShopCardCost.Type.OR:
			var parts := []
			for child in node.children:
				parts.append(cost_to_string(child))
			return "(" + " / ".join(parts) + ")"

	return ""
