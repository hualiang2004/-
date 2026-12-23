class_name TouchUi
extends RefCounted
## 生成界面控件，并把手指位置翻译成按钮点击。
## 不用 Godot 自带的 Button，因为它只认第一根手指，边走边按会失灵。

const BUTTON_COLOR := Color(0.055, 0.075, 0.094, 0.62)
const ACTIVE_COLOR := Color(0.80, 0.86, 0.92, 0.34)
const GOOD_COLOR := Color(0.24, 0.46, 0.27, 0.88)
const DIM_TEXT := Color(0.72, 0.75, 0.78)

## 可按的面板 -> 按下时调用的函数。
var _actions: Dictionary[Control, Callable] = {}


## 触发手指位置上的按钮，返回是否按到了按钮。看不见的按钮不响应。
func press_at(at: Vector2) -> bool:
	for panel in _actions:
		if panel.is_visible_in_tree() and panel.get_global_rect().has_point(at):
			Sounds.play("tap", -12.0)
			_actions[panel].call()
			return true
	return false


## area 是相对锚点的位置和大小。返回按钮上的文字，它的父节点就是按钮面板。
func add_button(
		parent: Control, preset: Control.LayoutPreset, area: Rect2, action: Callable,
		font_size := 44) -> Label:
	var panel := add_panel(parent, preset, area, BUTTON_COLOR, 16)
	_actions[panel] = action
	# 按钮和底部的格子一样，下边一条白线。
	var style: StyleBoxFlat = panel.get_theme_stylebox("panel")
	style.border_color = Color(UiTheme.LINE, 0.5)
	style.border_width_bottom = 2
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
	style.set_corner_radius_all(mini(corner, UiTheme.CORNER))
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
	label.add_theme_constant_override("outline_size", 7)
	label.add_theme_color_override("font_outline_color", UiTheme.SHADOW)


## 文字为空时隐藏整个按钮。
static func set_button(label: Label, text: String) -> void:
	label.text = text
	label.get_parent().visible = text != ""


static func highlight(label: Label, active: bool) -> void:
	tint(label.get_parent(), ACTIVE_COLOR if active else BUTTON_COLOR)
	var style: StyleBoxFlat = label.get_parent().get_theme_stylebox("panel")
	style.border_color = Color.WHITE if active else Color(UiTheme.LINE, 0.5)
	style.border_width_bottom = 4 if active else 2


## 和 HUD 上的按钮同一套样子：主要的是白底黑字，会丢东西的是红线红字，其余是深色加白线。
static func set_look(label: Label, look: TouchButton.Look, enabled := true) -> void:
	var primary := look == TouchButton.Look.PRIMARY
	var danger := look == TouchButton.Look.DANGER
	var panel: Panel = label.get_parent()
	tint(panel, Color(UiTheme.TEXT, 0.92) if primary else BUTTON_COLOR)
	var style: StyleBoxFlat = panel.get_theme_stylebox("panel")
	style.border_color = UiTheme.DANGER if danger else Color(UiTheme.LINE, 0.5)
	label.add_theme_color_override("font_color", UiTheme.DARK if primary else (UiTheme.DANGER.lightened(0.45) if danger else UiTheme.TEXT))
	panel.modulate.a = 1.0 if enabled else 0.45


static func tint(panel: Panel, color: Color) -> void:
	var style: StyleBoxFlat = panel.get_theme_stylebox("panel")
	style.bg_color = color


## 从图标集里取一张图。没有这张图时留空。
static func add_icon(parent: Control, area: Rect2) -> TextureRect:
	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(icon)
	anchor(icon, Control.PRESET_TOP_LEFT, area)
	return icon


static func anchor(control: Control, preset: Control.LayoutPreset, area: Rect2) -> void:
	control.set_anchors_preset(preset)
	control.offset_left = area.position.x
	control.offset_top = area.position.y
	control.offset_right = area.end.x
	control.offset_bottom = area.end.y
