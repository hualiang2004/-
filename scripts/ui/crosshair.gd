@tool
class_name Crosshair
extends Control
## 屏幕中间的轻量准星，锁住目标时换成红色的四个角。

var locked := false:
	set(value):
		if locked != value:
			locked = value
			queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if locked:
		# 四个角框住目标，中间空着，看得清打的是谁。
		var arm := size.x * 0.32
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			var at := size * corner
			var inward := Vector2.ONE - corner * 2.0
			var bend := PackedVector2Array([at + Vector2(arm * inward.x, 0), at, at + Vector2(0, arm * inward.y)])
			draw_polyline(bend, Color(UiTheme.INK, 0.6), 8.0, true)
			draw_polyline(bend, UiTheme.DANGER, 4.5, true)
		return
	var middle := size * 0.5
	draw_circle(middle, 6.0, Color(UiTheme.INK, 0.5), true, -1.0, true)
	draw_circle(middle, 3.5, UiTheme.TEXT, true, -1.0, true)
