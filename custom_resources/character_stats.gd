extends Resource
class_name CharacterStats

signal stats_changed

@export var source: int
@export_multiline var skill: String
@export var id: int
@export var name: String
@export var description: String
@export var Str: int # 体能
@export var Int: int # 脑力
@export var Wil: int # 意志

var Str_current: int
var Int_current: int
var Wil_current: int

var currency: int = 10 # 通货
var raw_stone: int = 0 # 原⽯
var wild_crystal: int = 0 # 荒野结晶
var data_chip: int = 0 # 芯⽚
var energy_core: int = 0 # 能源核⼼
var arcane_dust: int = 0 # 魔尘
var arcane_crystal: int = 0 # 奥术⽔晶

enum PlaneType {SANCTUARY, WILDLANDS, TECHNO, MYSTIC}
var plane_names = {
	PlaneType.SANCTUARY: "休息位面",
	PlaneType.WILDLANDS: "自然位面",
	PlaneType.TECHNO: "科技位面",
	PlaneType.MYSTIC: "神秘位面"
}
var plane: PlaneType = PlaneType.SANCTUARY

var token := ["通讯器"]
var item := []
var exhausted: bool = false # 倒下

func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": name,
		"description": description,
		"Str": Str,
		"Int": Int,
		"Wil": Wil,
		"Str_current": Str_current,
		"Int_current": Int_current,
		"Wil_current": Wil_current,
		"currency": currency,
		"raw_stone": raw_stone,
		"wild_crystal": wild_crystal,
		"data_chip": data_chip,
		"energy_core": energy_core,
		"arcane_dust": arcane_dust,
		"arcane_crystal": arcane_crystal,
		"plane": plane,
		"token": token,
		"item": item,
		"exhausted": exhausted
	}


static func from_dict(dict: Dictionary) -> CharacterStats:
	var res = CharacterStats.new()
	res.id = dict["id"]
	res.name = dict["name"]
	res.description = dict["description"]
	res.Str = dict["Str"]
	res.Int = dict["Int"]
	res.Wil = dict["Wil"]
	res.Str_current = dict["Str_current"]
	res.Int_current = dict["Int_current"]
	res.Wil_current = dict["Wil_current"]
	res.currency = dict["currency"]
	res.raw_stone = dict["raw_stone"]
	res.wild_crystal = dict["wild_crystal"]
	res.data_chip = dict["data_chip"]
	res.energy_core = dict["energy_core"]
	res.arcane_dust = dict["arcane_dust"]
	res.arcane_crystal = dict["arcane_crystal"]
	res.plane = dict["plane"]
	res.token = dict["token"]
	res.item = dict["item"]
	res.exhausted = dict["exhausted"]
	return res


func get_plane_name() -> String:
	return plane_names[plane]


func get_token_string() -> String:
	return "， ".join(token)


func get_item_string() -> String:
	return "， ".join(item)


func set_plane(this_plane: PlaneType):
	plane = this_plane
	stats_changed.emit()


func add_token(this_token: String):
	if this_token in token:
		return
	token.append(this_token)
	stats_changed.emit()


func delete_token(this_token: String):
	token.erase(this_token)
	stats_changed.emit()


func add_item(this_item: String):
	item.append(this_item)
	stats_changed.emit()


func delete_item(this_item: String):
	item.erase(this_item)
	stats_changed.emit()


func change_str_current(amount: int):
	Str_current += amount
	if Str_current > Str:
		Str_current = Str
	stats_changed.emit()


func set_str_current(amount: int):
	Str_current = amount
	if Str_current > Str:
		Str_current = Str
	stats_changed.emit()


func change_int_current(amount: int):
	Int_current += amount
	if Int_current > Int:
		Int_current = Int
	stats_changed.emit()


func set_int_current(amount: int):
	Int_current = amount
	if Int_current > Int:
		Int_current = Int
	stats_changed.emit()


func change_wil_current(amount: int):
	Wil_current += amount
	if Wil_current > Wil:
		Wil_current = Wil
	stats_changed.emit()


func set_wil_current(amount: int):
	Wil_current = amount
	if Wil_current > Wil:
		Wil_current = Wil
	stats_changed.emit()


func change_currency(amount: int):
	currency += amount
	stats_changed.emit()


func change_raw_stone(amount: int):
	raw_stone += amount
	stats_changed.emit()


func change_wild_crystal(amount: int):
	wild_crystal += amount
	stats_changed.emit()


func change_data_chip(amount: int):
	data_chip += amount
	stats_changed.emit()


func change_energy_core(amount: int):
	energy_core += amount
	stats_changed.emit()


func change_arcane_dust(amount: int):
	arcane_dust += amount
	stats_changed.emit()


func change_arcane_crystal(amount: int):
	arcane_crystal += amount
	stats_changed.emit()


func change_resource(r: ShopCardCost.ResourceType, amount: int):
	match r:
		ShopCardCost.ResourceType.CURRENCY:
			change_currency(amount)
		ShopCardCost.ResourceType.RAW_STONE:
			change_raw_stone(amount)
		ShopCardCost.ResourceType.WILD_CRYSTAL:
			change_wild_crystal(amount)
		ShopCardCost.ResourceType.DATA_CHIP:
			change_data_chip(amount)
		ShopCardCost.ResourceType.ENERGY_CORE:
			change_energy_core(amount)
		ShopCardCost.ResourceType.ARCANE_DUST:
			change_arcane_dust(amount)
		ShopCardCost.ResourceType.ARCANE_CRYSTAL:
			change_arcane_crystal(amount)


func calculate_score() -> int:
	var score := raw_stone * 5 + wild_crystal * 30
	var combo: int = min(floori(data_chip / 2.0), energy_core)
	score += combo * 20 + (data_chip - combo * 2) * 3 + (energy_core - combo) * 5
	score += arcane_dust * (1 + arcane_crystal)
	score += floori(currency / 10.0)
	return score
