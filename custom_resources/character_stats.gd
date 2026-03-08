extends Resource
class_name CharacterStats

@export var id: int
@export var name: String
@export var description: String
@export var Str: int
@export var Int: int
@export var Wil: int

var Str_current: int
var Int_current: int
var Wil_current: int


func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": name,
		"description": description,
		"Str": Str,
		"Int": Int,
		"Wil": Wil,
		"Str_current":Str_current,
		"Int_current":Int_current,
		"Wil_current":Wil_current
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
	return res
