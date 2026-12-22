class_name TouchUi
extends RefCounted
## 生成界面控件，并把手指位置翻译成按钮点击。
## 不用 Godot 自带的 Button，因为它只认第一根手指，边走边按会失灵。

const BUTTON_COLOR := Color(0.21, 0.20, 0.18, 0.9)
const ACTIVE_COLOR := Color(0.72, 0.38, 0.10, 0.95)
const DIM_TEXT := Color(0.62, 0.60, 0.56)

## 可按的面板 -> 按下时调用的函数。
var _actions: Dictionary[Control, Callable] = {}


## 触发手指位置上的按钮，返回是否按到了按钮。看不见的按钮不响应。
func press_at(at: Vector2) -> bool:
	for panel in _actions:
		if panel.is_visible_in_tree() and panel.get_global_rect().has_point(at):
			_actions[panel].call()
			return true
	return false


## area 是相对锚点的位置和大小。返回按钮上的文字，它的父节点就是按钮面板。
func add_button(
		parent: Control, preset: Control.LayoutPreset, area: Rect2, action: Callable,
		font_size := 44) -> Label:
	var panel := add_panel(parent, preset, area, BUTTON_COLOR, 16)
	_actions[panel] = action
	var label := Label.new()
	label.name = "Label"
	panel.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	return label


static func add_panel(
		parent: Control, preset: Control.LayoutPreset, area: Rect2, color: Color, corner: int) -> Panel:
	var panel := Panel.new()
	parent.add_child(panel)
	anchor(panel, preset, area)
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(corner)
	panel.add_theme_stylebox_override("panel", style)
	return panel


static func add_text(
		parent: Control, preset: Control.LayoutPreset, area: Rect2, font_size: int) -> Label:
	var label := Label.new()
	parent.add_child(label)
	anchor(label, preset, area)
	label.add_theme_font_size_override("font_size", font_size)
	return label


## 文字压在画面上时加描边，深浅背景都看得清。
static func outline(label: Label) -> void:
	label.add_theme_constant_override("outline_size", 10)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))


## 文字为空时隐藏整个按钮。
static func set_button(label: Label, text: String) -> void:
	label.text = text
	label.get_parent().visible = text != ""


static func highlight(label: Label, active: bool) -> void:
	var style: StyleBoxFlat = label.get_parent().get_theme_stylebox("panel")
	style.bg_color = ACTIVE_COLOR if active else BUTTON_COLOR


static func anchor(control: Control, preset: Control.LayoutPreset, area: Rect2) -> void:
	control.set_anchors_preset(preset)
	control.offset_left = area.position.x
	control.offset_top = area.position.y
	control.offset_right = area.end.x
	control.offset_bottom = area.end.y
