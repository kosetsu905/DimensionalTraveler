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


static func get_resource_name(this_resource_type: ResourceType) -> String:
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


func can_afford(stats: CharacterStats) -> bool:
	match type:
		
		Type.RESOURCE:
			return get_character_resource(stats, resource_type) >= amount
		
		Type.AND:
			for child in children:
				if !child.can_afford(stats):
					return false
			return true
		
		Type.OR:
			for child in children:
				if child.can_afford(stats):
					return true
			return false
	
	return false


func get_payment_options() -> Array[Dictionary]:

	match type:
		
		Type.RESOURCE:
			return [{
				resource_type: amount
			}]
		
		
		Type.OR:
			var options: Array[Dictionary] = []
			
			for c in children:
				options.append_array(c.get_payment_options())
			
			return options
		
		
		Type.AND:
			
			var result: Array[Dictionary] = [{}]
			
			for c in children:
				
				var child_options = c.get_payment_options()
				var new_result: Array[Dictionary] = []
				
				for r in result:
					for opt in child_options:
						
						var merged: Dictionary = r.duplicate()
						
						for k in opt:
							merged[k] = merged.get(k,0) + opt[k]
						
						new_result.append(merged)
				
				result = new_result
			
			return result
	
	return []


func get_affordable_options(stats: CharacterStats) -> Array[Dictionary]:

	var options: Array[Dictionary] = get_payment_options()
	var result: Array[Dictionary] = []
	
	for opt in options:
		
		var ok := true
		
		for r in opt:
			if get_character_resource(stats, r) < opt[r]:
				ok = false
				break
		
		if ok:
			result.append(opt)
	
	return result
