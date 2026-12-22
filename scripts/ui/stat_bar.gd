@tool
class_name StatBar
extends Control
## 一条数值。平时是一个白色线条图标加数字；main 打开时是大号数字加一条细长的横条。绑定 UiData 里的一个字段。

## 对应 UiData 的字段名：fuel、hull、hp、hunger、infection。
@export var field: StringName = &"fuel"
## 生命用的大号样子。
@export var main := false
## 越高越危险，例如感染。
@export var inverted := false

var _value := 100.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_value(value: float) -> void:
	visible = value >= 0.0
	if _value != value:
		_value = value
		queue_redraw()


func _draw() -> void:
	var ratio := clampf(_value / 100.0, 0.0, 1.0)
	var ink := UiTheme.level_color(1.0 - ratio if inverted else ratio)
	if main:
		var number := str(ceili(_value))
		UiTheme.draw_text(self, Vector2(0, 32), number, 38, ink)
		var wide := get_theme_default_font().get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
		UiTheme.draw_text(self, Vector2(wide + 2, 32), "/100", 27, UiTheme.DIM)
		draw_rect(Rect2(0, size.y - 9, size.x, 7), Color(0, 0, 0, 0.42))
		draw_rect(Rect2(0, size.y - 9, size.x * ratio, 7), ink)
		return
	UiGlyph.paint(self, String(field), Rect2(0, 4, 32, 32), ink, 0.0, true)
	UiTheme.draw_text(self, Vector2(38, 30), str(ceili(_value)), 27, ink)
