class_name EventCardEffect
extends Resource

enum Type {
	STAT, # 属性
	RESOURCE, # 单一资源
	PLANE # 位面
}
@export var type: Type

# STAT用
enum StatType{STR_CURRENT, INT_CURRENT, WIL_CURRENT}
@export var stat_type: StatType

# RESOURCE用
enum ResourceType {
	CURRENCY, # 通货
	RAW_STONE, # 原⽯
	WILD_CRYSTAL, # 荒野结晶
	DATA_CHIP, # 芯⽚
	ENERGY_CORE, # 能源核⼼
	ARCANE_DUST, # 魔尘
	ARCANE_CRYSTAL # 奥术⽔晶
}
@export var resource_type: ResourceType

# STAT和RESOURCE用
@export var value: int

# PLANE用
enum PlaneType {SANCTUARY, WILDLANDS, TECHNO, MYSTIC}
var plane_names = {
	PlaneType.SANCTUARY: "休息位面",
	PlaneType.WILDLANDS: "自然位面",
	PlaneType.TECHNO: "科技位面",
	PlaneType.MYSTIC: "神秘位面"
}
@export var plane: PlaneType
