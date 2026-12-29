extends Control

const UI = preload("res://scenes/game/display.gd")
const Face = preload("res://scenes/card_ui/face.gd")
const C = preload("res://deck/catalog.gd")
const Actions = preload("res://scenes/game/actions.gd")

signal shortcut(path: Array)
@onready var cards = $ScrollContainer/Cards


var archive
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
	$Title.tooltip_text = title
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
	var sale: bool = v.choices.any(func(o): return o.get("action") == "buy")
	var title := ("购买" if sale else "商店") + "　·　牌堆余 %d 张" % v.counts[C.SHOP]
	$Budget.text = ("可用　" + C.price_text(v.players[v.actor].wallet)) if sale else "仅查看　·　购买需满足位面和动作条件"
	if gone:
		title += "　·　已离架 " + "、".join(gone.map(Actions.card_label))
	open(title, v, refreshing)
	# 弃置商品只通过相应的技能或事件进入。
	var stock := v.duplicate()
	stock.choices = v.choices.map(func(o): return o if o.get("action") == "buy" else {})
	cards.display(stock, "shelf", v.shelf, "货架")
	for panel in cards.get_children():
		history_link(panel.get_child(0), panel.get_meta("entity"))
	$BackToGameButton.text = "返回  ·  Esc"
	if v.shelf.is_empty():
		UI.card(cards, "已售罄", "", "商店牌堆已抽空。")


# 状态先到达、记录随后补齐时，仅增加缺少的入口，不重置阅读位置或待确认价格。
func sync_history_links() -> void:
	for panel in cards.get_children():
		var id: int = panel.get_meta("entity",-1)
		if id > 0 and archive.by_card.has(id) and not panel.has_meta("linked"):
			history_link(panel.get_child(0),id)


func history_link(box: Control, c: int) -> void:
	if archive and archive.by_card.has(c):
		box.get_parent().set_meta("linked",true)
		var b := UI.button(box,"查看记录", archive.inspect_card.bind(c))
		b.set_meta("history",c)


func add_shortcut(v: Dictionary, box: Control, c: int, category: String) -> void:
	var zone := "bag"
	for o in v.choices:
		if o.get("zone") == zone and o.get("entity") == c and o.enabled and o.path[0] == category:
			var path: Array = o.path.slice(0, 2)
			UI.button(box, category, func():
				if visible and v.revision == revision:
					dismiss()
					shortcut.emit(path))
			return


func back() -> void:
	if cards.has_method("back") and cards.back():
		return
	dismiss()


func _on_back_to_game_button_pressed() -> void:
	back()
