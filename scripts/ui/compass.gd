@tool
class_name Compass
extends Control
## 屏幕顶上的方位条，两头淡出。下面的小圆牌是自己的车、修车铺、任务、正在做的活和标记。

const _NAMES: Dictionary[int, String] = {0: "北", 45: "东北", 90: "东", 135: "东南", 180: "南", 225: "西南", 270: "西", 315: "西北"}
const _MARKS: Dictionary[String, Array] = {
	"home": ["home", UiTheme.TAG], "goal": ["place", UiTheme.ACCENT],
	"pin": ["place", UiTheme.GOOD], "job": ["job", UiTheme.LIT], "bag": ["bag", UiTheme.DANGER]}
## 每度占多少像素。
const _SCALE := 5.0
## 白线离顶上多远。线下面留给小图标，下一行字从图标下面开始。
const _LINE_Y := 46.0
const _MARK_SIZE := 38.0
## 小图标的下沿。
const MARK_BOTTOM := _LINE_Y + 9.0 + _MARK_SIZE
const _HEIGHT := MARK_BOTTOM + 3.0

## 镜头朝哪边，0 是北，90 是东。
var heading := 0.0:
	set(value):
		if heading != value:
			heading = value
			queue_redraw()
## 车相对镜头正前方的角度。
var home := 0.0:
	set(value):
		if home != value:
			home = value
			queue_redraw()
## 其他标记：名字 -> 相对镜头正前方的角度，图案和颜色见 _MARKS。
var bearings := {}:
	set(value):
		if bearings != value:
			bearings = value
			queue_redraw()
var show_home := false:
	set(value):
		if show_home != value:
			show_home = value
			queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = _HEIGHT


func _draw() -> void:
	var half := size.x * 0.5
	var bottom := _LINE_Y
	var line := PackedVector2Array([Vector2(0, bottom), Vector2(half, bottom), Vector2(size.x, bottom)])
	draw_polyline_colors(line, PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)]), 3.0)
	for degree in range(0, 360, 15):
		var away := wrapf(degree - heading, -180.0, 180.0) * _SCALE
		if absf(away) >= half:
			continue
		var ink := Color(UiTheme.TEXT, 1.0 - smoothstep(0.45, 1.0, absf(away) / half))
		if _NAMES.has(degree):
			_word(Vector2(half + away, bottom - 11.0), _NAMES[degree], 36 if degree % 90 == 0 else 26, ink)
		else:
			draw_line(Vector2(half + away, bottom - 16.0), Vector2(half + away, bottom - 4.0), Color(ink, ink.a * 0.75), 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(half - 9, bottom + 1), Vector2(half + 9, bottom + 1), Vector2(half, bottom + 12)]), UiTheme.TEXT)
	for id: String in bearings:
		_badge(bearings[id], _MARKS[id][0], _MARKS[id][1])
	if show_home:
		_badge(home, "car", UiTheme.TEXT)


func _badge(degrees: float, glyph: String, ink: Color) -> void:
	var half := size.x * 0.5
	var radius := _MARK_SIZE * 0.5
	var middle := Vector2(half + clampf(wrapf(degrees, -180.0, 180.0) * _SCALE, -half + radius, half - radius), _LINE_Y + 9.0 + radius)
	draw_circle(middle, radius, UiTheme.INK, true, -1.0, true)
	draw_circle(middle, radius - 1.0, ink, false, 2.5, true)
	UiGlyph.paint(self, glyph, Rect2(middle - Vector2.ONE * radius * 0.62, Vector2.ONE * radius * 1.24), ink)


func _word(at: Vector2, text: String, font_size: int, ink: Color) -> void:
	var font := get_theme_default_font()
	at.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 7, Color(UiTheme.SHADOW, 0.8 * ink.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
