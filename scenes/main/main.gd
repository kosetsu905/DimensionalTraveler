extends Node2D

var player_character := {} 
# steam_id : character_id

var character_taken := {
	0: 0, # character 0 -> steam id
	1: 0,
	2: 0
}

@onready var character_detail: CharacterDetail = $HBoxContainer/CharacterDetail
@onready var character_detail_2: CharacterDetail = $HBoxContainer/CharacterDetail2
@onready var character_detail_3: CharacterDetail = $HBoxContainer/CharacterDetail3

const BLUE_EYES = preload("res://characters/BlueEyes.tres")
const RED_CLOTH = preload("res://characters/RedCloth.tres")
const YELLOW_HAIR = preload("res://characters/YellowHair.tres")


func _ready() -> void:
	character_detail.character = BLUE_EYES
	character_detail_2.character = RED_CLOTH
	character_detail_3.character = YELLOW_HAIR
	character_detail._init_from_character()
	character_detail_2._init_from_character()
	character_detail_3._init_from_character()
	
