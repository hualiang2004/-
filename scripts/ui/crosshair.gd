@tool
class_name Crosshair
extends Control
## 屏幕中间的轻量准星，锁住目标时变红收拢。

var locked := false:
	set(value):
		if locked != value:
			locked = value
			queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var middle := size * 0.5
	var ink := UiTheme.DANGER if locked else Color(1, 1, 1, 0.8)
	var gap := 7.0 if locked else 11.0
	draw_circle(middle, 2.5, ink, true, -1.0, true)
	for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(middle + way * gap, middle + way * (gap + 12.0), Color(0, 0, 0, 0.4), 5.0)
		draw_line(middle + way * gap, middle + way * (gap + 12.0), ink, 2.5)
