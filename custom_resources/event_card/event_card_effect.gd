class_name EventCardEffect
extends Resource

enum Type {
	STAT, # 属性
	RESOURCE, # 单一资源
	PLANE, # 位面
	TOKEN, # 获得指示物
	COLLECT, # 领取指定藏品
	TREASURE, # 抽取一件宝物
	SPECIAL, # 需要交互的特殊结算
	CLEAR_TOKEN, # 移除指示物
}
@export var type: Type

# STAT用
enum StatType{STR_CURRENT, INT_CURRENT, WIL_CURRENT}
@export var stat_type: StatType

# RESOURCE用
enum ResourceType {
	CURRENCY, # 通货
	RAW_STONE, # 原石
	WILD_CRYSTAL, # 荒野结晶
	DATA_CHIP, # 芯片
	ENERGY_CORE, # 能源核心
	ARCANE_DUST, # 魔尘
	ARCANE_CRYSTAL # 奥术水晶
}
@export var resource_type: ResourceType

# STAT和RESOURCE用
@export var value: int
## 填写骰数和面数时，value 是对骰点之和的倍率，可为负。
@export_range(0, 20) var dice_count: int
@export_range(0, 100) var dice_sides: int
## 指示物名、藏品名或特殊结算标识。
@export var target: String

# PLANE用
enum PlaneType {SANCTUARY, WILDLANDS, TECHNO, MYSTIC}
var plane_names = {
	PlaneType.SANCTUARY: "休息位面",
	PlaneType.WILDLANDS: "自然位面",
	PlaneType.TECHNO: "科技位面",
	PlaneType.MYSTIC: "神秘位面"
}
@export var plane: PlaneType


func get_resource_name() -> String:
	match resource_type:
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


func get_plane_name() -> String:
	return plane_names[plane]


func _to_string() -> String:
	match type:
		Type.STAT:
			var text = ""
			match stat_type:
				StatType.STR_CURRENT:
					text = "体能"
				StatType.INT_CURRENT:
					text = "脑力"
				StatType.WIL_CURRENT:
					text = "意志"
			if value > 0:
				text += "+"
			text += str(value)
			return text
		Type.RESOURCE:
			var text = get_resource_name()
			if value > 0:
				text += "+"
			text += str(value)
			return text
		Type.PLANE:
			return "穿梭到" + get_plane_name()
	return ""
