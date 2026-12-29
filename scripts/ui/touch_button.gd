@tool
class_name TouchButton
extends UiTouchable
## 按钮。样子由 shape 决定，不写时自己挑：有图标的是圆键，只有字的是横条。
## 按下就触发 pressed；要按住的（攻击、油门）用 held_changed 或 is_held()。

signal pressed
signal held_changed(on: bool)

enum Look { NORMAL, PRIMARY, GOOD, DANGER }
enum Shape {
	AUTO,
	ROUND, ## 主画面右下的圆键
	BAR, ## 横条，主按钮是黄的
	SLOT, ## 装东西的格子
	CHIP, ## 分类标签，只有字，选中时下面一条亮线
	SIDE, ## 整页左侧的大分类，选中时左边一条亮线
	NAV, ## 整页顶上的分页，选中时下面一条亮线
	KIND, ## 图标排成一排的分类，选中的亮起来，上面写名字
	BARE, ## 只有图标和字，主画面右上角的菜单
	PROMPT, ## 走近东西时的提示，左边一条黄线
}

@export var shape := Shape.AUTO:
	set(value):
		shape = value
		_refresh()
@export var text := "":
	set(value):
		if text != value:
			text = value
			_refresh()
## 单色图标，见 UiGlyph。
@export var glyph := "":
	set(value):
		if glyph != value:
			glyph = value
			_refresh()
## 彩色图片图标，有它就不画单色图标。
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
		if font_size != value:
			font_size = value
			_refresh()
@export var icon_size := 48:
	set(value):
		if icon_size != value:
			icon_size = value
			_refresh()
## 图标在上、文字在下；关掉就左右排。
@export var stacked := true:
	set(value):
		stacked = value
		_refresh()
@export var disabled := false:
	set(value):
		if disabled != value:
			disabled = value
			_refresh()
## 右上角的小字，例如数量。写 ! 时是一个黄色菱形，提醒里面有新东西。
@export var badge := "":
	set(value):
		if badge != value:
			badge = value
			_refresh()
## 选中、打开着，例如手电筒和当前分页。
@export var active := false:
	set(value):
		if active != value:
			active = value
			_refresh()
## 图标和字的颜色，透明表示按样子自己挑。
@export var tint := Color.TRANSPARENT:
	set(value):
		if tint != value:
			tint = value
			_refresh()

## 整个按钮有多实，空着、用完的格子淡一点。
@export var fade := 1.0:
	set(value):
		if fade != value:
			fade = value
			_refresh()
## 格子的品质色，只有 SLOT 用。
@export var rim := UiTheme.LINE.darkened(0.3):
	set(value):
		if rim != value:
			rim = value
			_refresh()

var _box := BoxContainer.new()
var _picture := TextureRect.new()
var _mark := UiGlyph.new()
var _label := Label.new()
var _finger := -1


func _init() -> void:
	super()
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_box, false, Node.INTERNAL_MODE_FRONT)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	for part: Control in [_picture, _mark, _label]:
		part.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_box.add_child(part)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for part: Control in [_box, _picture, _mark, _label]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_refresh()


func is_held() -> bool:
	return _finger >= 0


func touch_began(finger: int, _at: Vector2) -> void:
	if disabled or _finger >= 0:
		return
	_hold(finger)
	pressed.emit()


func touch_ended(finger: int, _cancelled: bool) -> void:
	if finger == _finger:
		_hold(-1)


## 换成这根手指按着，-1 是没人按。
func _hold(finger: int) -> void:
	_finger = finger
	_refresh()
	held_changed.emit(finger >= 0)


func _kind() -> Shape:
	if shape != Shape.AUTO:
		return shape
	return Shape.ROUND if stacked and (icon != null or glyph != "") else Shape.BAR


func _refresh() -> void:
	if not is_node_ready():
		return
	var kind := _kind()
	var primary := look == Look.PRIMARY
	var ink := UiTheme.TEXT
	if look == Look.DANGER:
		ink = UiTheme.BAD_TEXT
	elif look == Look.GOOD:
		ink = UiTheme.GOOD
	var style: StyleBox
	match kind:
		Shape.ROUND:
			style = _ring(primary)
			if active:
				ink = UiTheme.ACCENT
		Shape.SLOT:
			style = UiTheme.cell(rim, active)
		Shape.CHIP:
			style = Plate.make(Color(UiTheme.LINE, 0.0), Color(UiTheme.LINE, 0.16)).with_edge(UiTheme.LIT, SIDE_BOTTOM, 4.0) if active else Plate.make(Color(UiTheme.INK, 0.2), Color(UiTheme.INK, 0.2)).with_edge(Color(UiTheme.LINE, 0.22), SIDE_BOTTOM, 2.0)
			ink = UiTheme.TEXT if active else UiTheme.DIM
		Shape.SIDE:
			style = Plate.make(Color(UiTheme.LINE, 0.24), Color(UiTheme.LINE, 0.04), Plate.Flow.RIGHT).with_edge(UiTheme.LIT, SIDE_LEFT, 5.0) if active else Plate.make(UiTheme.GLASS, Color(UiTheme.GLASS, 0.2), Plate.Flow.RIGHT)
			ink = UiTheme.TEXT if active else UiTheme.DIM
		Shape.NAV:
			style = Plate.make(Color(UiTheme.LINE, 0.0), Color(UiTheme.LINE, 0.12 if active else 0.0))
			if active:
				style.with_edge(UiTheme.LIT, SIDE_BOTTOM, 4.0)
			ink = UiTheme.TEXT if active else UiTheme.DIM
		Shape.KIND:
			style = Plate.make(Color.TRANSPARENT, Color.TRANSPARENT).with_edge(UiTheme.LIT if active else Color(UiTheme.LINE, 0.28), SIDE_BOTTOM, 4.0 if active else 2.0)
			ink = UiTheme.LIT if active else Color(UiTheme.DIM, 0.55)
		Shape.BARE:
			style = StyleBoxEmpty.new()
		Shape.PROMPT:
			style = Plate.make(Color(UiTheme.INK, 0.74), Color(UiTheme.INK, 0.5), Plate.Flow.RIGHT).with_edge(UiTheme.ACCENT, SIDE_LEFT, 5.0)
		_:
			style = _bar(primary)
			if primary:
				ink = UiTheme.ON_ACCENT
	if tint.a > 0.0:
		ink = tint
	if _finger >= 0:
		_press_down(style)
	style.set_content_margin_all(6)
	if kind == Shape.KIND:
		style.content_margin_top = 34
	if kind == Shape.PROMPT:
		style.content_margin_left = 24
		# 右边留出“按住”那块小牌的位置。
		style.content_margin_right = 20.0 if badge == "" else UiTheme.text_width(self, badge, 26) + 56.0
	add_theme_stylebox_override("panel", style)
	_box.vertical = stacked
	_box.add_theme_constant_override("separation", -2 if stacked else 12)
	_picture.texture = icon
	_picture.visible = icon != null
	_picture.custom_minimum_size = Vector2.ONE * icon_size
	_mark.glyph = glyph
	_mark.visible = icon == null and glyph != ""
	_mark.custom_minimum_size = Vector2.ONE * icon_size
	_mark.color = UiTheme.LIT if kind == Shape.NAV and active else ink
	_mark.shadow = kind == Shape.BARE
	_label.text = text
	_label.visible = text != "" and kind != Shape.KIND
	_label.add_theme_font_size_override("font_size", font_size)
	_label.add_theme_color_override("font_color", ink)
	_label.add_theme_constant_override("outline_size", 7 if kind == Shape.BARE else 0)
	_label.add_theme_color_override("font_outline_color", UiTheme.SHADOW)
	modulate.a = 0.45 if disabled else fade
	queue_redraw()


func _ring(primary: bool) -> StyleBoxFlat:
	var ring := StyleBoxFlat.new()
	ring.bg_color = Color("2a2210", 0.84) if primary else Color(UiTheme.INK, 0.6)
	ring.border_color = UiTheme.ACCENT if primary or active else Color(UiTheme.LINE, 0.55)
	ring.set_border_width_all(4 if primary else (3 if active else 2))
	ring.set_corner_radius_all(roundi(minf(custom_minimum_size.x, custom_minimum_size.y) * 0.5))
	ring.corner_detail = 16
	if primary:
		ring.shadow_color = Color(UiTheme.ACCENT, 0.2)
		ring.shadow_size = 10
	return ring


func _bar(primary: bool) -> Plate:
	if primary:
		return Plate.make(UiTheme.ACCENT, UiTheme.ACCENT_DEEP).with_ticks(Color(UiTheme.ON_ACCENT, 0.45))
	var rim := Color(UiTheme.LINE, 0.5)
	if look == Look.DANGER:
		rim = Color(UiTheme.DANGER, 0.7)
	elif look == Look.GOOD or active:
		rim = UiTheme.GOOD if look == Look.GOOD else UiTheme.ACCENT
	return Plate.make(UiTheme.PANEL, UiTheme.PANEL).with_line(rim, 2.0)


func _press_down(style: StyleBox) -> void:
	if style is Plate:
		style.from = style.from.lerp(Color(1, 1, 1, maxf(style.from.a, 0.3)), 0.35)
		style.to = style.to.lerp(Color(1, 1, 1, maxf(style.to.a, 0.3)), 0.35)
	elif style is StyleBoxFlat:
		style.bg_color = style.bg_color.lerp(Color(1, 1, 1, 0.8), 0.35)


func _draw() -> void:
	var kind := _kind()
	if kind == Shape.KIND and active:
		UiTheme.draw_text(self, Vector2(-60, 26), text, font_size, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER, size.x + 120.0)
	if badge == "":
		return
	if badge == "!":
		var middle := Vector2(size.x * 0.5 + icon_size * 0.5, 14.0 if kind != Shape.NAV else size.y * 0.24)
		if kind == Shape.SIDE:
			middle = Vector2(size.x - 20.0, 20.0)
		draw_colored_polygon(_diamond(middle, 15.0), UiTheme.INK)
		draw_colored_polygon(_diamond(middle, 10.0), UiTheme.ACCENT)
		return
	var font_size_small := 26
	var wide := UiTheme.text_width(self, badge, font_size_small)
	if kind in [Shape.SLOT, Shape.CHIP]:
		UiTheme.draw_count(self, size - Vector2(4, 6), badge)
		return
	if kind == Shape.PROMPT:
		var tag := Rect2(size.x - wide - 44.0, (size.y - 44.0) * 0.5, wide + 24.0, 44.0)
		draw_rect(tag, UiTheme.ACCENT)
		UiTheme.draw_text(self, tag.position + Vector2(12, 32), badge, 26, UiTheme.ON_ACCENT, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
		return
	var box := Rect2(size.x * 0.5 + icon_size * 0.24, -6.0, maxf(34.0, wide + 14.0), 32.0)
	draw_rect(box, UiTheme.INK if kind == Shape.BARE else UiTheme.ACCENT)
	draw_string(get_theme_default_font(), box.position + Vector2((box.size.x - wide) * 0.5, 25.0), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size_small,
		UiTheme.TEXT if kind == Shape.BARE else UiTheme.ON_ACCENT)


static func _diamond(middle: Vector2, radius: float) -> PackedVector2Array:
	return PackedVector2Array([middle + Vector2(0, -radius), middle + Vector2(radius, 0), middle + Vector2(0, radius), middle + Vector2(-radius, 0)])
