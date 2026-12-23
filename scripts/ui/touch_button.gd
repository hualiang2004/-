@tool
class_name TouchButton
extends UiTouchable
## 按钮。有图标的是一个白圈，只有字的是左边带白线的横条，另外还有格子和标签两种样子。按下就触发 pressed；要按住的（攻击、油门）用 held_changed 或 is_held()。

signal pressed
signal held_changed(on: bool)

enum Look { NORMAL, PRIMARY, GOOD, DANGER }

@export var text := "":
	set(value):
		if text != value:
			text = value
			_refresh()
## 自带的线条图标，见 UiGlyph。
@export var glyph := "":
	set(value):
		if glyph != value:
			glyph = value
			_refresh()
## 彩色图片图标，有它就不画线条图标。
@export var icon: Texture2D:
	set(value):
		if icon != value:
			icon = value
			_refresh()
@export var look := Look.NORMAL:
	set(value):
		if look != value:
			look = value
			_refresh()
@export var font_size := 30:
	set(value):
		font_size = value
		_refresh()
@export var icon_size := 48:
	set(value):
		icon_size = value
		_refresh()
## 图标在上、文字在下；关掉就左右排。
@export var stacked := true:
	set(value):
		stacked = value
		_refresh()
@export var round_shape := false:
	set(value):
		round_shape = value
		_refresh()
## 底部快捷栏的格子：方的，下边一条白线，active 时四角加直角。
@export var slot := false:
	set(value):
		slot = value
		_refresh()
## 分类标签：只有字，active 时下面一条白线。
@export var tab := false:
	set(value):
		tab = value
		_refresh()
@export var disabled := false:
	set(value):
		if disabled != value:
			disabled = value
			_refresh()
## 右上角的小字，例如数量。
@export var badge := "":
	set(value):
		if badge != value:
			badge = value
			_refresh()
## 开关类按钮打开着，例如手电筒。
@export var active := false:
	set(value):
		if active != value:
			active = value
			_refresh()
## 一亮一灭提醒玩家。
@export var urgent := false:
	set(value):
		if urgent != value:
			urgent = value
			set_process(value)
			self_modulate = Color.WHITE

var _box := BoxContainer.new()
var _picture := TextureRect.new()
var _line_icon := UiGlyph.new()
var _label := Label.new()
var _badge := Label.new()
var _finger := -1


func _init() -> void:
	super()
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 4)
	add_child(_box, false, Node.INTERNAL_MODE_FRONT)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	for part: Control in [_picture, _line_icon, _label]:
		part.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_box.add_child(part)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge.size_flags_horizontal = Control.SIZE_SHRINK_END
	_badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	add_child(_badge, false, Node.INTERNAL_MODE_FRONT)
	for part: Control in [_box, _picture, _line_icon, _label, _badge]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_process(urgent)
	_refresh()


func _process(_delta: float) -> void:
	self_modulate = Color.WHITE.lerp(Color(2.4, 1.7, 0.6), UiTheme.pulse())


func is_held() -> bool:
	return _finger >= 0


func touch_began(finger: int, _at: Vector2) -> void:
	if disabled or _finger >= 0:
		return
	_finger = finger
	_refresh()
	held_changed.emit(true)
	pressed.emit()


func touch_ended(finger: int, _cancelled: bool) -> void:
	if finger != _finger:
		return
	_finger = -1
	_refresh()
	held_changed.emit(false)


func _is_round() -> bool:
	return round_shape or stacked and (icon != null or glyph != "")


func _style(line: Color) -> StyleBoxFlat:
	if slot:
		return UiTheme.edge_box(UiTheme.GLASS, line, SIDE_BOTTOM, 3)
	if tab:
		return UiTheme.edge_box(Color.TRANSPARENT, line if active else Color.TRANSPARENT, SIDE_BOTTOM, 3)
	if _is_round():
		var ring := UiTheme.box(UiTheme.GLASS, line, roundi(minf(custom_minimum_size.x, custom_minimum_size.y) * 0.5), 4 if active else 2)
		ring.corner_detail = 16
		return ring
	return UiTheme.edge_box(Color(UiTheme.GLASS, 0.58), line, SIDE_LEFT, 5)


func _refresh() -> void:
	if not is_node_ready():
		return
	var ink := UiTheme.TEXT
	var line := UiTheme.LINE
	match look:
		Look.GOOD:
			line = UiTheme.GOOD
			ink = UiTheme.GOOD
		Look.DANGER:
			line = UiTheme.DANGER
			ink = UiTheme.DANGER.lightened(0.45)
	if active:
		line = Color.WHITE
	if tab and not active:
		ink = Color(UiTheme.DIM, 0.9)
	var style := _style(line)
	if look == Look.PRIMARY:
		style.bg_color = Color(UiTheme.TEXT, 0.92)
		ink = UiTheme.DARK
	if active and not tab:
		style.bg_color = style.bg_color.lerp(Color(1, 1, 1, 0.5), 0.4)
	if _finger >= 0:
		style.bg_color = style.bg_color.lerp(Color(1, 1, 1, 0.75), 0.35)
	style.set_content_margin_all(6)
	add_theme_stylebox_override("panel", style)
	_box.vertical = stacked
	_box.add_theme_constant_override("separation", 0 if stacked else 12)
	_picture.texture = icon
	_picture.visible = icon != null
	_picture.custom_minimum_size = Vector2.ONE * icon_size
	_line_icon.glyph = glyph
	_line_icon.visible = icon == null and glyph != ""
	_line_icon.custom_minimum_size = Vector2.ONE * icon_size
	_line_icon.color = ink
	_label.text = text
	_label.visible = text != ""
	_label.add_theme_font_size_override("font_size", font_size)
	_label.add_theme_color_override("font_color", ink)
	_label.add_theme_constant_override("outline_size", 0 if look == Look.PRIMARY else 5)
	_label.add_theme_color_override("font_outline_color", UiTheme.SHADOW)
	_badge.text = badge
	_badge.size_flags_vertical = Control.SIZE_SHRINK_END if slot else Control.SIZE_SHRINK_BEGIN
	_badge.add_theme_font_size_override("font_size", 26)
	_badge.add_theme_color_override("font_color", UiTheme.WARN if badge == "!" else UiTheme.TEXT)
	_badge.add_theme_constant_override("outline_size", 6)
	_badge.add_theme_color_override("font_outline_color", UiTheme.SHADOW)
	modulate.a = 0.45 if disabled else 1.0
	queue_redraw()


func _draw() -> void:
	if slot and active:
		UiTheme.draw_corners(self, Rect2(Vector2.ZERO, size).grow(5.0))
