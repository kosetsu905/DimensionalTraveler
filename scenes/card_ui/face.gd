extends RefCounted

# 牌面只从本地牌库取原文。实体号贯穿货架、人物、弃牌和本局记录。
const UI = preload("res://scenes/game/display.gd")
const C = preload("res://deck/catalog.gd")
const Actions = preload("res://scenes/game/actions.gd")


static func show_card(parent: Control, id: int, zone := "", sale := false) -> VBoxContainer:
	var data := C.card(id)
	var effect := C.description(id)
	var caption: String = C.DECKS[data.deck]
	if zone:
		caption += "　·　" + zone
	var flavor: String = data.flavor if data.flavor != effect else ""
	var box := UI.card(parent, Actions.card_label(id), caption, effect, flavor,
		UI.GREEN if data.deck in [C.TREASURE, C.COLLECTION] else UI.RED)
	box.get_parent().set_meta("entity", id)
	if data.deck == C.SHOP:
		UI.caption(box, ("折后　" if sale else "售价　") + C.prices(id, sale), 17, UI.RED)
	if C.points(id):
		UI.caption(box, "终局计 %d 分" % C.points(id), 17, UI.RED)
	return box


static func options(v: Dictionary, zone: String, entity: int, action: String) -> Array:
	var result := []
	for i in v.choices.size():
		var o: Dictionary = v.choices[i]
		if o.get("zone") == zone and o.get("entity") == entity and o.get("action") == action:
			result.append(i)
	return result
