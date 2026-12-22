@tool
class_name StatBar
extends Control
## 一条数值：图标、名字、进度、数字画在同一格里。绑定 UiData 里的一个字段。

## 对应 UiData 的字段名：fuel、hull、hp、hunger、infection。
@export var field: StringName = &"fuel"
@export var title := "燃油"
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
	draw_style_box(UiTheme.box(), Rect2(Vector2.ZERO, size))
	if ratio > 0.0:
		draw_rect(Rect2(3, size.y - 7, (size.x - 6) * ratio, 4), ink)
	UiGlyph.paint(self, String(field), Rect2(6, 3, 22, 22), ink)
	var font := get_theme_default_font()
	var line := size.y * 0.5 + 6.0
	draw_string(font, Vector2(36, line), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UiTheme.TEXT)
	draw_string(font, Vector2(0, line), str(ceili(_value)), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 10, 22, ink)
