extends ColorRect

# 使用游戏画布的逻辑尺寸。长内容只在中间区域滚动，关闭键与底部操作始终可见。
const UI = preload("res://scenes/game/display.gd")

signal dismissed

var paper := PanelContainer.new()
var title: Label
var close_button: Button
var scroll := ScrollContainer.new()
var body := VBoxContainer.new()
var footer := HBoxContainer.new()
var width := 624
var _return_focus: WeakRef
var _queued := false


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color("251c15a6")
	mouse_force_pass_scroll_events = false
	paper.theme_type_variation = &"Sheet"
	add_child(paper)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	paper.add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	title = UI.caption(top, "", 28, UI.RED)
	close_button = UI.button(top, "关闭", dismissed.emit, true, UI.MUTED)
	close_button.custom_minimum_size.x = 92
	close_button.size_flags_horizontal = SIZE_SHRINK_END
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.follow_focus = true
	column.add_child(scroll)
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	scroll.add_child(body)
	footer.add_theme_constant_override("separation", 16)
	column.add_child(footer)
	body.minimum_size_changed.connect(_schedule)
	column.minimum_size_changed.connect(_schedule)
	resized.connect(_schedule)


func prepare(heading: String, close_label := "关闭", panel_width := 624) -> void:
	width = panel_width
	title.text = heading
	title.tooltip_text = heading
	title.max_lines_visible = 2
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	close_button.text = close_label
	close_button.custom_minimum_size.x = maxi(92, close_label.length() * 21 + 24)
	UI.clear(body)
	UI.clear(footer)
	scroll.scroll_vertical = 0


func present(focus: Control = null) -> void:
	if not visible:
		var previous := get_viewport().gui_get_focus_owner()
		_return_focus = weakref(previous) if previous else null
	footer.visible = footer.get_child_count() > 0
	show()
	_schedule()
	if focus:
		focus.grab_focus()
	else:
		close_button.grab_focus()


func _schedule() -> void:
	if visible and not _queued:
		_queued = true
		_arrange.call_deferred()


func _arrange() -> void:
	_queued = false
	if not visible:
		return
	var height := paper.get_combined_minimum_size().y + body.get_combined_minimum_size().y
	paper.size = Vector2(minf(width, size.x - 64), minf(size.y - 60, height + 4))
	paper.position = ((size - paper.size) / 2).round()


func close() -> void:
	if not visible:
		return
	hide()
	var previous = _return_focus.get_ref() if _return_focus else null
	if previous and previous.is_visible_in_tree() and previous.focus_mode != FOCUS_NONE:
		previous.grab_focus()
	_return_focus = null


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		dismissed.emit()
	else:
		var forward := event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_right")
		var previous := event.is_action_pressed("ui_focus_prev") or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left")
		if not forward and not previous:
			return
		var items := find_children("*", "Button", true, false).filter(
			func(b): return b.is_visible_in_tree() and not b.disabled)
		var index := items.find(get_viewport().gui_get_focus_owner())
		var direction := 1 if forward else -1
		items[posmod(index + direction, items.size())].grab_focus()
		get_viewport().set_input_as_handled()
