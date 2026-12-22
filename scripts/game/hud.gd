class_name Hud
extends CanvasLayer
## 走动时的界面：状态文字、按钮、摇杆、地图和黑屏。改造界面单独在 BuildPanel 里。

signal primary_pressed
signal secondary_pressed
signal tertiary_pressed
signal zone_chosen(index: int)

const _EDGE := 110.0
const _BUTTON := Vector2(330, 130)
const _WIDE_BUTTON := Vector2(760, 150)
const _TOAST_SECONDS := 4.0

@export var controls: TouchControls

var build_panel: BuildPanel

var _ui := TouchUi.new()
var _root := Control.new()
## 走动时才显示的部分；打开地图或改造界面时整体隐藏。
var _walking := Control.new()
var _map := ColorRect.new()
var _fade := ColorRect.new()
var _status: Label
var _stats: Label
var _toast: Label
var _toast_left := 0.0
## 从下往上三个按钮。
var _buttons: Array[Label] = []
var _zone_labels: Array[Label] = []
var _stick_base: Panel
var _stick_knob: Panel


func _ready() -> void:
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_walking)
	_walking.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_stick_base = _add_circle(TouchControls.STICK_RADIUS)
	_stick_knob = _add_circle(TouchControls.STICK_RADIUS * 0.4)

	_status = TouchUi.add_text(_walking, Control.PRESET_TOP_LEFT, Rect2(_EDGE, 40, 0, 0), 40)
	_stats = TouchUi.add_text(_walking, Control.PRESET_TOP_RIGHT, Rect2(-_EDGE, 40, 0, 0), 30)
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stats.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toast = TouchUi.add_text(_walking, Control.PRESET_CENTER_TOP, Rect2(0, 210, 0, 0), 38)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	for label: Label in [_status, _stats, _toast]:
		TouchUi.outline(label)

	var signals: Array[Signal] = [primary_pressed, secondary_pressed, tertiary_pressed]
	for i in signals.size():
		_buttons.append(_ui.add_button(_walking, Control.PRESET_BOTTOM_RIGHT,
			Rect2(Vector2(-_EDGE - _BUTTON.x, -90 - _BUTTON.y - i * 160), _BUTTON), signals[i].emit))

	_build_map()
	build_panel = BuildPanel.new()
	_root.add_child(build_panel)

	_root.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_fade(0.0)


func _process(delta: float) -> void:
	_walking.visible = not _map.visible and not build_panel.visible
	_toast_left -= delta
	_toast.visible = _toast_left > 0.0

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
	return _ui.press_at(at) or build_panel.press_at(at)


func set_fade(alpha: float) -> void:
	_fade.color = Color(0, 0, 0, alpha)
	_fade.visible = alpha > 0.0


func set_texts(status: String, stats: String) -> void:
	_status.text = status
	_stats.text = stats


## 屏幕上方显示几秒钟的提示，例如搜到了什么。
func show_toast(text: String) -> void:
	_toast.text = text
	_toast_left = _TOAST_SECONDS


## 从下往上三个按钮的文字，空字符串表示隐藏。
func set_buttons(primary: String, secondary := "", tertiary := "") -> void:
	TouchUi.set_button(_buttons[0], primary)
	TouchUi.set_button(_buttons[1], secondary)
	TouchUi.set_button(_buttons[2], tertiary)


func show_map(current_zone: int) -> void:
	for i in Zone.ZONES.size():
		var info := Zone.ZONES[i]
		_zone_labels[i].text = "%s%s\n%s" % [
			info["name"], "（在这里）" if i == current_zone else "", info["yields"]]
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

	var title := TouchUi.add_text(_map, Control.PRESET_CENTER, Rect2(-380, -330, 760, 100), 54)
	title.text = "去哪里？"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var zone_total := Zone.ZONES.size()
	for i in zone_total:
		_zone_labels.append(_ui.add_button(_map, Control.PRESET_CENTER,
			Rect2(Vector2(-380, -200 + i * 175), _WIDE_BUTTON), zone_chosen.emit.bind(i), 40))
	var back := _ui.add_button(_map, Control.PRESET_CENTER,
		Rect2(Vector2(-380, -200 + zone_total * 175), _WIDE_BUTTON), hide_map)
	back.text = "返回"


func _add_circle(radius: float) -> Panel:
	var circle := TouchUi.add_panel(_walking, Control.PRESET_TOP_LEFT,
		Rect2(Vector2.ZERO, Vector2.ONE * radius * 2.0), Color(1, 1, 1, 0.25), int(radius))
	circle.visible = false
	return circle
