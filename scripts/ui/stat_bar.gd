@tool
class_name StatBar
extends Control
## 一条数值，绑定 UiData 里的一个字段。main 是左上角那条粗的生命，里面写数字；其余是小图标加细条。

## 对应 UiData 的字段名：fuel、hull、hp、hunger、infection。
@export var field: StringName = &"fuel"
@export var main := false
## 越高越危险，例如感染。
@export var inverted := false

const _INKS: Dictionary[StringName, Color] = {
	&"hp": Color("3fbf83"), &"hunger": Color("ffa53a"), &"infection": UiTheme.SICK, &"hull": Color("3fbf83"), &"fuel": UiTheme.XP}

## 满的时候是多少，只管 main 里写的数字。
var most := 100.0:
	set(value):
		most = value
		queue_redraw()

var _value := 100.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_value(value: float) -> void:
	visible = value >= 0.0
	if _value != value:
		_value = value
		queue_redraw()


func ink() -> Color:
	var ratio := clampf(_value / 100.0, 0.0, 1.0)
	var alarm := UiTheme.level_color(1.0 - ratio if inverted else ratio)
	return _INKS[field] if alarm != UiTheme.DANGER else alarm


func _draw() -> void:
	var ratio := _value / 100.0
	if main:
		UiTheme.draw_bar(self, Rect2(Vector2.ZERO, size), ratio, ink())
		UiTheme.draw_text(self, Vector2(0, size.y * 0.5 + 11.0), "%d / %d" % [ceili(_value * most / 100.0 - 0.01), roundi(most)], 30, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		return
	var side := size.y
	UiGlyph.paint(self, String(field), Rect2(0, 0, side, side), UiTheme.TEXT if ink() != UiTheme.DANGER else UiTheme.DANGER, 0.0, true)
	var tall := 14.0
	UiTheme.draw_bar(self, Rect2(side + 10.0, (side - tall) * 0.5, size.x - side - 12.0, tall), ratio, ink())
