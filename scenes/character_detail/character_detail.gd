class_name CharacterDetail
extends Control

signal choose_pressed(character_dict: Dictionary)

@export var character: CharacterStats

@onready var name_label: Label = $Name
@onready var description_label: Label = $Description
@onready var str_label: Label = $VBoxContainer/Str
@onready var int_label: Label = $VBoxContainer/Int
@onready var wil_label: Label = $VBoxContainer/Wil
@onready var choose_button: Button = $ChooseButton


func _ready() -> void:
	if character:
		_init_from_character()


func _init_from_character():
	name_label.text = character.name
	description_label.text = character.description
	str_label.text = "体能： %d" % character.Str
	int_label.text = "脑力： %d" % character.Int
	wil_label.text = "意志： %d" % character.Wil


func _on_choose_button_pressed() -> void:
	choose_pressed.emit(character.to_dict())
