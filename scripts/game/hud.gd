class_name Hud
extends CanvasLayer
## 灰盒界面：状态文字、按钮、摇杆和黑屏，全部用代码生成。
## 按钮不用 Godot 自带的 Button，因为它只认第一根手指，边走边按会失灵。

signal primary_pressed
signal secondary_pressed
signal zone_chosen(index: int)

const _EDGE := 110.0
const _BUTTON := Vector2(330, 130)
const _WIDE_BUTTON := Vector2(620, 130)

@export var controls: TouchControls

var _root := Control.new()
var _status := Label.new()
var _stats := Label.new()
var _primary: Label
var _secondary: Label
var _map := ColorRect.new()
var _fade := ColorRect.new()
var _stick_base: Panel
var _stick_knob: Panel
## 可按的面板 -> 按下时调用的函数。
var _actions: Dictionary[Control, Callable] = {}


func _ready() -> void:
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_stick_base = _add_circle(TouchControls.STICK_RADIUS)
	_stick_knob = _add_circle(TouchControls.STICK_RADIUS * 0.4)

	_add_text(_status, 40, Control.PRESET_TOP_LEFT, Vector2(_EDGE, 40))
	_add_text(_stats, 30, Control.PRESET_TOP_RIGHT, Vector2(-_EDGE, 40))
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stats.grow_horizontal = Control.GROW_DIRECTION_BEGIN

	_primary = _add_button(_root, Control.PRESET_BOTTOM_RIGHT,
		Vector2(-_EDGE - _BUTTON.x, -90 - _BUTTON.y), _BUTTON, primary_pressed.emit)
	_secondary = _add_button(_root, Control.PRESET_BOTTOM_RIGHT,
		Vector2(-_EDGE - _BUTTON.x, -250 - _BUTTON.y), _BUTTON, secondary_pressed.emit)

	_build_map()

	_root.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_fade(0.0)


func _process(_delta: float) -> void:
	var active := controls.is_stick_active()
	_stick_base.visible = active
	_stick_knob.visible = active
	if active:
		var move := controls.get_move()
		_stick_base.position = controls.stick_center - _stick_base.size * 0.5
		_stick_knob.position = controls.stick_center - _stick_knob.size * 0.5 \
			+ Vector2(move.x, -move.y) * TouchControls.STICK_RADIUS


## 触发手指位置上的按钮，返回是否按到了按钮。
func press_at(at: Vector2) -> bool:
	if _fade.visible:
		return false
	for panel in _actions:
		if panel.is_visible_in_tree() and panel.get_global_rect().has_point(at):
			if _map.visible and not _map.is_ancestor_of(panel):
				continue
			_actions[panel].call()
			return true
	return false


func set_fade(alpha: float) -> void:
	_fade.color = Color(0, 0, 0, alpha)
	_fade.visible = alpha > 0.0


func set_texts(status: String, stats: String) -> void:
	_status.text = status
	_stats.text = stats


## 文字为空时隐藏按钮。
func set_buttons(primary: String, secondary: String) -> void:
	_set_button(_primary, primary)
	_set_button(_secondary, secondary)


func show_map(current_zone: int) -> void:
	for i in Zone.ZONES.size():
		var label: Label = _map.get_node("Zone%d/Label" % i)
		label.text = Zone.ZONES[i]["name"] + ("（在这里）" if i == current_zone else "")
	_map.visible = true


func hide_map() -> void:
	_map.visible = false


func is_map_open() -> bool:
	return _map.visible


func _build_map() -> void:
	_root.add_child(_map)
	_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map.color = Color(0, 0, 0, 0.75)
	_map.visible = false

	var title := _add_button(_map, Control.PRESET_CENTER, Vector2(-310, -330), _WIDE_BUTTON, Callable())
	title.text = "去哪里？"
	title.add_theme_font_size_override("font_size", 54)
	var zone_total := Zone.ZONES.size()
	for i in zone_total:
		var label := _add_button(_map, Control.PRESET_CENTER,
			Vector2(-310, -170 + i * 160), _WIDE_BUTTON, zone_chosen.emit.bind(i))
		label.get_parent().name = "Zone%d" % i
	var back := _add_button(_map, Control.PRESET_CENTER,
		Vector2(-310, -170 + zone_total * 160), _WIDE_BUTTON, hide_map)
	back.text = "返回"


func _set_button(label: Label, text: String) -> void:
	label.text = text
	label.get_parent().visible = text != ""


## action 为空时只显示文字，不能按。
func _add_button(
		parent: Control, preset: Control.LayoutPreset, offset: Vector2, size: Vector2,
		action: Callable) -> Label:
	var panel := Panel.new()
	parent.add_child(panel)
	_anchor(panel, preset, Rect2(offset, size))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.12, 0.11, 0.85)
	style.set_corner_radius_all(16)
	panel.add_theme_stylebox_override("panel", style if action.is_valid() else StyleBoxEmpty.new())

	var label := Label.new()
	label.name = "Label"
	panel.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 44)
	if action.is_valid():
		_actions[panel] = action
	return label


func _add_text(label: Label, font_size: int, preset: Control.LayoutPreset, offset: Vector2) -> void:
	_root.add_child(label)
	_anchor(label, preset, Rect2(offset, Vector2.ZERO))
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 10)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))


## area 是相对锚点的位置和大小，锚点随屏幕比例移动。
func _anchor(control: Control, preset: Control.LayoutPreset, area: Rect2) -> void:
	control.set_anchors_preset(preset)
	control.offset_left = area.position.x
	control.offset_top = area.position.y
	control.offset_right = area.end.x
	control.offset_bottom = area.end.y


func _add_circle(radius: float) -> Panel:
	var circle := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.25)
	style.set_corner_radius_all(int(radius))
	circle.add_theme_stylebox_override("panel", style)
	circle.size = Vector2.ONE * radius * 2.0
	circle.visible = false
	_root.add_child(circle)
	return circle
