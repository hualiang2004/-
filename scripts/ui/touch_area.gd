@tool
class_name TouchArea
extends UiTouchable
## 一块自己画、按下去告诉外面按在哪里的区域。画什么由外面接 draw 信号。

signal touched(at: Vector2)


func _init() -> void:
	super()
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())


func touch_began(_finger: int, at: Vector2) -> void:
	touched.emit(at)
