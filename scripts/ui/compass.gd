@tool
class_name Compass
extends Control
## 屏幕顶上的方位条，两头淡出。黄色三角指着自己的车，下面的小图标是修车铺、任务和标记。

const _NAMES: Dictionary[int, String] = {0: "北", 45: "东北", 90: "东", 135: "东南", 180: "南", 225: "西南", 270: "西", 315: "西北"}
const _MARKS: Dictionary[String, Array] = {
	"home": ["home", Color("9ad0ff")], "goal": ["place", Color("ffd24a")],
	"pin": ["place", UiTheme.GOOD], "bag": ["bag", UiTheme.DANGER]}
## 每度占多少像素。
const _SCALE := 5.4
## 白线离顶上多远。线下面留给小图标，下一行字从图标下面开始。
const _LINE_Y := 42.0
const _MARK_SIZE := 24.0
## 小图标的下沿。
const MARK_BOTTOM := _LINE_Y + 3.0 + _MARK_SIZE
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
	draw_polyline_colors(line, PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)]), 2.0)
	for degree in range(0, 360, 15):
		var away := wrapf(degree - heading, -180.0, 180.0) * _SCALE
		if absf(away) >= half:
			continue
		var ink := Color(UiTheme.TEXT, 1.0 - smoothstep(0.45, 1.0, absf(away) / half))
		if _NAMES.has(degree):
			_word(Vector2(half + away, bottom - 11.0), _NAMES[degree], 27 if degree % 90 == 0 else 22, ink)
		else:
			draw_line(Vector2(half + away, bottom - 16.0), Vector2(half + away, bottom - 4.0), Color(ink, ink.a * 0.75), 2.0)
	for id: String in bearings:
		var x := half + clampf(wrapf(bearings[id], -180.0, 180.0) * _SCALE, -half + 14.0, half - 14.0)
		UiGlyph.paint(self, _MARKS[id][0], Rect2(x - _MARK_SIZE * 0.5, bottom + 3.0, _MARK_SIZE, _MARK_SIZE), _MARKS[id][1], 0.0, true)
	if show_home:
		var at := half + clampf(wrapf(home, -180.0, 180.0) * _SCALE, -half + 14.0, half - 14.0)
		draw_rect(Rect2(at - 1.5, bottom - 6.0, 3, 8), UiTheme.WARN)
		draw_colored_polygon(PackedVector2Array([Vector2(at - 8, bottom + 11), Vector2(at + 8, bottom + 11), Vector2(at, bottom + 1)]), UiTheme.WARN)


func _word(at: Vector2, text: String, font_size: int, ink: Color) -> void:
	var font := get_theme_default_font()
	at.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color(0, 0, 0, 0.45 * ink.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
