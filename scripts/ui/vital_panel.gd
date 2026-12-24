@tool
class_name VitalPanel
extends HBoxContainer
## 屏幕底部中间：左边是急救包、食物这些快捷格，右边是手上的武器、生命、饱食和感染。

## 开车时不显示武器和快捷格，只留数值。
@export var small := false

## 快捷格放在这里，由 HudBase.set_actions 往里放。
var quick := HBoxContainer.new()
var data: UiData

var _weapon := PanelContainer.new()
var _face := Control.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 14)
	alignment = BoxContainer.ALIGNMENT_CENTER
	quick.size_flags_vertical = Control.SIZE_SHRINK_END
	quick.add_theme_constant_override("separation", 8)
	add_child(quick)
	var column := VBoxContainer.new()
	column.size_flags_vertical = Control.SIZE_SHRINK_END
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	column.add_child(_weapon)
	_weapon.add_child(_face)
	_face.custom_minimum_size = Vector2(400, 66)
	_face.draw.connect(_draw_weapon)
	column.add_child(_bar(&"hp", Vector2(400, 34), true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	column.add_child(row)
	row.add_child(_bar(&"hunger", Vector2(192, 30)))
	row.add_child(_bar(&"infection", Vector2(192, 30)))
	for node: Control in find_children("*", "Control", true, false):
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	quick.visible = not small


func show_field(field: StringName) -> void:
	if field in [&"weapon_name", &"weapon_note", &"weapon_color", &"weapon_icon"]:
		_weapon.visible = not small and data.weapon_name != ""
		_weapon.add_theme_stylebox_override("panel", CutBox.make(Color(UiTheme.INK, 0.84), Color(UiTheme.INK, 0.6), 16.0, CutBox.Flow.RIGHT) \
			.with_edge(data.weapon_color, SIDE_BOTTOM, 5.0).pad(10, 5))
		_face.queue_redraw()


func _draw_weapon() -> void:
	if data == null:
		return
	if data.weapon_icon != null:
		# 图可能是横的，按原来的长宽比放进左边那块。
		var shape := data.weapon_icon.get_size()
		var fit := shape * minf(150.0 / shape.x, 70.0 / shape.y)
		_face.draw_texture_rect(data.weapon_icon, Rect2(Vector2(78, 33) - fit * 0.5, fit), false)
	else:
		UiGlyph.paint(_face, "hand", Rect2(50, 5, 56, 56), UiTheme.DIM)
	UiTheme.draw_text(_face, Vector2(164, 31), data.weapon_name, 31, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	UiTheme.draw_text(_face, Vector2(164, 60), data.weapon_note, 24, data.weapon_color.lightened(0.2), HORIZONTAL_ALIGNMENT_LEFT, -1, 0)


static func _bar(field: StringName, space: Vector2, main := false) -> StatBar:
	var bar := StatBar.new()
	bar.name = String(field).capitalize()
	bar.field = field
	bar.main = main
	bar.inverted = field == &"infection"
	bar.custom_minimum_size = space
	return bar
