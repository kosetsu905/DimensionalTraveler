extends ColorRect

# 页面底纹随窗口延展，不使用按分辨率缩放的背景图。
func _ready() -> void:
	color = Color("e7d8ba")
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	for y in range(0, int(size.y), 28):
		draw_line(Vector2(0, y), Vector2(size.x, y), Color("9a81521e"))
	draw_rect(Rect2(0, 0, 6, size.y), Color("903621"))
	draw_line(Vector2(10, 0), Vector2(10, size.y), Color("ae7b5d"))
