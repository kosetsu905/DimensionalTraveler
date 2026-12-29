extends Resource
class_name CardStats

## 对照原稿的段落号，跨牌堆唯一。id 仍是牌堆内部编号。
@export var source: int
@export var id: int
@export var name: String
@export var description: String


func custom_duplicate() -> CardStats:
	return duplicate(true) as CardStats
