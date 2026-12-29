class_name ShopCard
extends Control

@export var shop_card: ShopCardStats

@onready var name_label: Label = $Content/Name
@onready var description_label: Label = $Content/Description
@onready var cost_label: Label = $Content/Cost
@onready var effect_label: Label = $Content/Effect
@onready var action_button: Button = $Content/ActionButton

var currency_divisor := 1

signal action_pressed(card: ShopCard)


func _ready() -> void:
	if shop_card:
		_init_from_shop_card()


func _init_from_shop_card():
	name_label.text = shop_card.name
	description_label.text = shop_card.description
	cost_label.text = "花费： %s" % shop_card.get_cost_string(currency_divisor)
	effect_label.text = "效果： %s" % shop_card.effect


func can_afford(stats: CharacterStats) -> bool:
	return shop_card.can_afford(stats, currency_divisor)


func get_affordable_options(stats: CharacterStats) -> Array[Dictionary]:
	return shop_card.get_affordable_options(stats, currency_divisor)


func _on_action_button_pressed() -> void:
	action_pressed.emit(self)
