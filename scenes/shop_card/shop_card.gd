class_name ShopCard
extends Control

@export var shop_card: ShopCardStats

@onready var name_label: Label = $Name
@onready var description_label: Label = $Description
@onready var cost_label: Label = $VBoxContainer/Cost
@onready var effect_label: Label = $VBoxContainer/Effect
@onready var buy_button: Button = $BuyButton

signal buy_pressed(card: ShopCard)


func _ready() -> void:
	if shop_card:
		_init_from_shop_card()


func _init_from_shop_card():
	name_label.text = shop_card.name
	description_label.text = shop_card.description
	cost_label.text = "花费： %s" % shop_card.get_cost_string()
	effect_label.text = "效果： %s" % shop_card.effect


func can_afford(stats: CharacterStats) -> bool:
	return shop_card.can_afford(stats)


func get_affordable_options(stats: CharacterStats) -> Array[Dictionary]:
	return shop_card.get_affordable_options(stats)


func _on_buy_button_pressed() -> void:
	buy_pressed.emit(self)
