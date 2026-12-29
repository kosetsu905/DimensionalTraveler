extends Control

const UI = preload("res://scenes/game/display.gd")
const C = preload("res://deck/catalog.gd")
const Actions = preload("res://scenes/game/actions.gd")

signal shortcut(path: Array)
@onready var cards: HFlowContainer = $ScrollContainer/Cards


func open(title: String) -> void:
	$Title.text = title
	UI.clear(cards)
	$ScrollContainer.scroll_vertical = 0
	show()


func show_shop(v: Dictionary) -> void:
	open("商店　·　余 %d 张" % v.counts[C.SHOP])
	var sale: bool = v.active.any(func(c): return C.title(c) == "清仓大甩卖")
	for c in v.shelf:
		var foot := ("折后　" if sale else "售价　") + C.prices(c, sale)
		var box := UI.card(cards, C.title(c), C.card(c).flavor, C.description(c), foot)
		add_shortcut(v, box, c, "购买")
	if v.shelf.is_empty():
		UI.card(cards, "已售罄", "", "商店牌堆已抽空。")


func add_shortcut(v: Dictionary, box: Control, c: int, category: String) -> void:
	var path := [category, Actions.card_label(c)]
	for o in v.choices:
		if o.path.slice(0, 2) == path and o.enabled:
			UI.button(box, category, func():
				hide()
				shortcut.emit(path))
			return


func _on_back_to_game_button_pressed() -> void:
	hide()
