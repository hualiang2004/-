@tool
class_name StickArea
extends UiTouchable
## 左下角的虚拟摇杆。按在区域里哪儿，摇杆中心就落在哪儿。
## 游戏已经有自己的摇杆时，把 passive 打开，只借它画出来。

## x 向右、y 向前，长度不超过 1，松手是零。
signal moved(direction: Vector2)

const RADIUS := 130.0

## 只显示，不接手指。
@export var passive := false

var direction := Vector2.ZERO

var _finger := -1
var _center := Vector2.ZERO
var _shown := false


func touch_began(finger: int, at: Vector2) -> void:
	if _finger >= 0:
		return
	_finger = finger
	show_at(at, Vector2.ZERO)


func touch_moved(finger: int, at: Vector2, _relative: Vector2) -> void:
	if finger != _finger:
		return
	var offset := (at - _center) / RADIUS
	show_at(_center, Vector2(offset.x, -offset.y).limit_length())
	moved.emit(direction)


func touch_ended(finger: int, _cancelled: bool) -> void:
	if finger != _finger:
		return
	_finger = -1
	rest()
	moved.emit(Vector2.ZERO)


## 中心在屏幕上哪一点，摇杆推向哪边。
func show_at(center: Vector2, push: Vector2) -> void:
	if not _shown or center != _center or push != direction:
		queue_redraw()
	_shown = true
	_center = center
	direction = push


func rest() -> void:
	if _shown:
		queue_redraw()
	_shown = false
	direction = Vector2.ZERO


func _draw() -> void:
	var middle := _center - global_position if _shown else Vector2(RADIUS + 30, size.y - RADIUS - 30)
	var fade := 1.0 if _shown else 0.6
	draw_circle(middle, RADIUS, Color(UiTheme.INK, 0.24 * fade), true, -1.0, true)
	draw_circle(middle, RADIUS, Color(UiTheme.TEXT, 0.75 * fade), false, 3.0, true)
	for i in 16:
		draw_arc(middle, RADIUS - 14.0, TAU * i / 16.0, TAU * (i + 0.5) / 16.0, 5, Color(UiTheme.TEXT, 0.3 * fade), 2.0, true)
	var knob := middle + Vector2(direction.x, -direction.y) * RADIUS
	draw_circle(knob, RADIUS * 0.46, Color(UiTheme.TEXT, 0.2 * fade), true, -1.0, true)
	draw_circle(knob, RADIUS * 0.38, Color(UiTheme.TEXT, 0.8 * fade), true, -1.0, true)
