extends ScrollContainer

const Records = preload("res://scenes/game/record_text.gd")
const UI = preload("res://scenes/game/display.gd")

@onready var game = get_parent()
@onready var latest: Button = $"../Latest"
@onready var list: VBoxContainer = $VBoxContainer
var rows := {}
var expanded := {}
var follow := true
var unread := {}


func _ready() -> void:
	var bar := get_v_scroll_bar()
	bar.changed.connect(_to_bottom)
	bar.value_changed.connect(_scroll)
	game.records_changed.connect(_update)
	latest.pressed.connect(resume)
	$"../Journal".pressed.connect(game.archive.overview)
	latest.hide()


func _to_bottom() -> void:
	if follow:
		scroll_vertical = int(get_v_scroll_bar().max_value)


func _scroll(_value: float) -> void:
	var bar := get_v_scroll_bar()
	follow = bar.value + bar.page >= bar.max_value - 1
	if follow:
		unread.clear()
	_badge()


func _badge() -> void:
	latest.visible = not follow
	latest.text = "回到最新" + ("  ·  %d" % unread.size() if unread else "")


func resume() -> void:
	follow = true
	unread.clear()
	_badge()
	_to_bottom()


func _update(updates: Dictionary) -> void:
	var roots := {}
	for id in updates:
		var key := Records.root(game,id)
		roots[key] = roots.get(key,false) or updates[id]
	for id in roots:
		if not rows.has(id):
			var row := VBoxContainer.new()
			row.set_meta("record",id)
			rows[id] = row
			list.add_child(row)
			if not follow and roots[id]:
				unread[id] = true
		_paint(id)
	_badge()
	_to_bottom.call_deferred()


func _toggle(id: int) -> void:
	if not expanded.erase(id):
		expanded[id] = true
		follow = false
	_badge()
	_paint(id)
	var button: Button = rows[id].get_child(0)
	button.grab_focus()


func _paint(id: int) -> void:
	var e: Dictionary = game.history.entries[id]
	var row: VBoxContainer = rows[id]
	UI.clear(row)
	if e.kind == "info":
		var color := UI.RED if e.title.begins_with("第 ") or e.title.ends_with("的回合") or e.title.begins_with("胜者") else UI.INK
		UI.caption(row,e.title,18,color)
		return
	var opened := expanded.has(id)
	var b := Records.row(row, ("−  " if opened else "＋  ") + Records.summary(game,e),_toggle.bind(id),opened)
	b.tooltip_text = "收起过程" if opened else "展开完整过程"
	if opened:
		Records.write(row,game,e)
		var cards := {}
		for child in Records.family(game,id):
			if child.card > 0 and not cards.has(child.card):
				cards[child.card] = true
				var name_ := Records.Actions.card_label(child.card)
				var link := UI.button(row,"查看牌面与记录  ·  " + name_,game.archive.inspect_card.bind(child.card))
				link.set_meta("history",child.card)
