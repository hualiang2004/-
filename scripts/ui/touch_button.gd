@tool
class_name TouchButton
extends UiTouchable
## 按钮。按下就触发 pressed；要按住的（攻击、油门）用 held_changed 或 is_held()。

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


func _refresh() -> void:
	if not is_node_ready():
		return
	var ink: Color = UiTheme.TEXT
	var back: Color = UiTheme.PANEL
	var line: Color = UiTheme.BORDER
	match look:
		Look.PRIMARY:
			back = Color(UiTheme.WARN, 0.92)
			line = UiTheme.WARN
			ink = UiTheme.DARK
		Look.GOOD:
			line = UiTheme.SAFE
			ink = UiTheme.SAFE
		Look.DANGER:
			line = UiTheme.DANGER
			ink = Color("fca5a5")
	if active:
		line = UiTheme.WARN
		ink = UiTheme.WARN
	if _finger >= 0:
		back = back.lightened(0.25)
	var style := UiTheme.box(back, line, roundi(custom_minimum_size.x * 0.5) if round_shape else UiTheme.CORNER, 2 if active else 1)
	style.set_content_margin_all(6)
	add_theme_stylebox_override("panel", style)
	_box.vertical = stacked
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
	_badge.text = badge
	_badge.add_theme_font_size_override("font_size", 22)
	_badge.add_theme_color_override("font_color", UiTheme.WARN)
	modulate.a = 0.45 if disabled else 1.0
