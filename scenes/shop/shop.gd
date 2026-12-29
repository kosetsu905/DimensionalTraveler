extends Control

const UI = preload("res://scenes/game/display.gd")
const C = preload("res://deck/catalog.gd")
const Actions = preload("res://scenes/game/actions.gd")

signal shortcut(path: Array)
@onready var cards: HFlowContainer = $ScrollContainer/Cards


var reading := false
var revision := -1
var shown := []
var bookmark := {}
var paint_id := 0


func _remember() -> void:
	var scroll: int = $ScrollContainer.scroll_vertical
	bookmark = {"offset": scroll}
	for panel in cards.get_children():
		if panel.has_meta("entity") and panel.position.y + panel.size.y > scroll:
			bookmark.entity = panel.get_meta("entity")
			bookmark.delta = scroll - panel.position.y
			return


func _restore(serial: int) -> void:
	# 容器完成换行后再按原牌和偏移定位。后一次主动打开会取消旧定位。
	await get_tree().process_frame
	if serial != paint_id or not visible or bookmark.is_empty():
		return
	var offset: int = bookmark.offset
	for panel in cards.get_children():
		if bookmark.has("entity") and panel.get_meta("entity", -1) == bookmark.entity:
			offset = int(panel.position.y) + bookmark.delta
			break
	$ScrollContainer.scroll_vertical = offset
	bookmark.clear()


func open(title: String, v: Dictionary, refreshing := false) -> void:
	paint_id += 1
	if refreshing:
		if bookmark.is_empty():
			_remember()
		_restore.call_deferred(paint_id)
	else:
		bookmark.clear()
		$ScrollContainer.scroll_vertical = 0
	revision = v.revision
	reading = true
	$Title.text = title
	UI.clear(cards)
	show()


func dismiss() -> void:
	reading = false
	hide()


func refresh(v: Dictionary, _self_id: int) -> void:
	show_shop(v, true)


func show_shop(v: Dictionary, refreshing := false) -> void:
	var gone := shown.filter(func(c): return not v.shelf.has(c)) if refreshing else []
	shown = v.shelf.duplicate()
	var title := "商店　·　余 %d 张" % v.counts[C.SHOP]
	if gone:
		title += "　·　已离架 " + "、".join(gone.map(Actions.card_label))
	open(title, v, refreshing)
	var sale: bool = v.active.any(func(c): return C.title(c) == "清仓大甩卖")
	for c in v.shelf:
		var foot := ("折后　" if sale else "售价　") + C.prices(c, sale)
		var box := UI.card(cards, C.title(c), C.card(c).flavor, C.description(c), foot)
		box.get_parent().set_meta("entity", c)
		add_shortcut(v, box, c, "购买")
	if v.shelf.is_empty():
		UI.card(cards, "已售罄", "", "商店牌堆已抽空。")


func add_shortcut(v: Dictionary, box: Control, c: int, category: String) -> void:
	var path := [category, Actions.card_label(c)]
	for o in v.choices:
		if o.path.slice(0, 2) == path and o.enabled:
			UI.button(box, category, func():
				if visible and v.revision == revision:
					dismiss()
					shortcut.emit(path))
			return


func _on_back_to_game_button_pressed() -> void:
	dismiss()
