@tool
class_name SafeArea
extends Control
## 自动避开刘海、挖孔和圆角，里面的控件照常贴边摆就行。

## 就算没有刘海，也离屏幕边缘这么远。
@export var margin := Vector2(28, 20)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _notification(what: int) -> void:
	# 手机横过来换个方向，刘海会跑到另一边。
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_fit()


func _fit() -> void:
	if not is_inside_tree():
		return
	var insets := Vector4.ZERO
	if not Engine.is_editor_hint():
		insets = insets_for(Rect2(DisplayServer.get_display_safe_area()), Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size()),
			get_viewport_rect().size)
	offset_left = maxf(margin.x, insets.x)
	offset_top = maxf(margin.y, insets.y)
	offset_right = -maxf(margin.x, insets.z)
	offset_bottom = -maxf(margin.y, insets.w)


## 左、上、右、下各要让开多少，换算成界面坐标。safe 和 window 是屏幕像素。
static func insets_for(safe: Rect2, window: Rect2, view: Vector2) -> Vector4:
	if safe.size.x <= 0.0 or safe.size.y <= 0.0 or window.size.x <= 0.0 or window.size.y <= 0.0:
		return Vector4.ZERO
	var scale := view / window.size
	var low := (safe.position - window.position).max(Vector2.ZERO) * scale
	var high := (window.end - safe.end).max(Vector2.ZERO) * scale
	return Vector4(low.x, low.y, high.x, high.y)
