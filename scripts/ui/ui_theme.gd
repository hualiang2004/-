class_name UiTheme
extends RefCounted
## 白线极简风的颜色和底框：没有大块底板，只有白色细线、白字和很淡的深色衬底，全游戏共用。场景里的控件用 scenes/ui/wasteland_theme.tres，数值和这里一致。

const PANEL := Color(0.055, 0.075, 0.094, 0.72)
## 按钮和格子的衬底，比 PANEL 更透。
const GLASS := Color(0.055, 0.075, 0.094, 0.42)
const BORDER := Color(1, 1, 1, 0.16)
## 按钮的圈、格子的下划线。
const LINE := Color(1, 1, 1, 0.72)
## 数值正常时就是白色，出问题才变色，扫一眼只会看见有问题的那项。
const SAFE := Color("f4f6f8")
const GOOD := Color("b9f29b")
const WARN := Color("ffc247")
const DANGER := Color("ff5a4a")
const TEXT := Color("f4f6f8")
const DIM := Color(0.92, 0.94, 0.96, 0.8)
const DARK := Color("12171c")
const SHADOW := Color(0, 0, 0, 0.5)
const CORNER := 2

const _SHADE_EDGE := 64

static var _shade: ImageTexture


## 衬底加一圈细边框。
static func box(color := PANEL, border := BORDER, corner := CORNER, line := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(line)
	style.set_corner_radius_all(corner)
	return style


## 只有一条边是白线：格子在下边，横条按钮在左边。
static func edge_box(color: Color, line: Color, side: Side, width: int) -> StyleBoxFlat:
	var style := box(color, line, 0, 0)
	style.set_border_width(side, width)
	return style


## 选中的格子四角各画一个直角。
static func draw_corners(canvas: CanvasItem, area: Rect2, ink := TEXT) -> void:
	var arm := minf(area.size.x, area.size.y) * 0.2
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		var at := area.position + area.size * corner
		var inward := Vector2.ONE - corner * 2.0
		canvas.draw_polyline(PackedVector2Array([at + Vector2(arm * inward.x, 0), at, at + Vector2(0, arm * inward.y)]), ink, 4.0)


## 压在画面上的字，先画一层淡淡的黑边。
static func draw_text(canvas: Control, at: Vector2, text: String, font_size: int, ink: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var font := canvas.get_theme_default_font()
	canvas.draw_string_outline(font, at, text, align, width, font_size, 5, SHADOW)
	canvas.draw_string(font, at, text, align, width, font_size, ink)


## 屏幕底部往上淡出的暗色，衬着一排格子。超出安全区一直铺到屏幕边。
static func fade_box() -> StyleBoxTexture:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.22, 1.0])
	ramp.colors = PackedColorArray([Color(DARK, 0.0), Color(DARK, 0.62), Color(DARK, 0.8)])
	var picture := GradientTexture2D.new()
	picture.gradient = ramp
	picture.width = 4
	picture.height = 64
	picture.fill_to = Vector2(0, 1)
	var style := StyleBoxTexture.new()
	style.texture = picture
	style.expand_margin_left = 300
	style.expand_margin_right = 300
	style.expand_margin_bottom = 80
	# 淡出的那一段放在上面，第一行字已经在暗处。
	style.expand_margin_top = 56
	style.set_content_margin_all(8)
	return style


## 压在天空、白墙上的小字：一圈深色描边，外面再一圈很淡的影子，看不出底板。
static func halo(label: Label) -> void:
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", Color(DARK, 0.85))
	label.add_theme_constant_override("shadow_outline_size", 16)
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 0)
	label.add_theme_color_override("font_shadow_color", Color(DARK, 0.3))


## 几行小字背后的一片暗色，四边淡出，不显出底板的形状。不占位置，字不会挪动。
static func shade_box() -> StyleBoxTexture:
	if _shade == null:
		var picture := Image.create_empty(_SHADE_EDGE * 2 + 1, _SHADE_EDGE * 2 + 1, false, Image.FORMAT_RGBA8)
		for x in picture.get_width():
			for y in picture.get_height():
				var away := Vector2(absi(x - _SHADE_EDGE), absi(y - _SHADE_EDGE)).length() / _SHADE_EDGE
				picture.set_pixel(x, y, Color(DARK, 0.56 * (1.0 - smoothstep(0.0, 1.0, away))))
		_shade = ImageTexture.create_from_image(picture)
	var style := StyleBoxTexture.new()
	style.texture = _shade
	style.set_texture_margin_all(_SHADE_EDGE)
	style.set_content_margin_all(0)
	style.set_expand_margin_all(_SHADE_EDGE * 0.7)
	return style


## 横穿屏幕中间的一条带子，两头淡出，衬着大字。
static func band_box(color: Color) -> StyleBoxTexture:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color(color, 0.0), Color(color, 0.72), Color(color, 0.72), Color(color, 0.0)])
	var picture := GradientTexture2D.new()
	picture.gradient = ramp
	picture.height = 4
	var style := StyleBoxTexture.new()
	style.texture = picture
	style.content_margin_left = 220
	style.content_margin_right = 220
	style.content_margin_top = 6
	style.content_margin_bottom = 8
	return style


## 越少越危险的数值该用什么颜色，ratio 是 0 到 1。
static func level_color(ratio: float) -> Color:
	if ratio < 0.25:
		return DANGER
	return WARN if ratio < 0.5 else SAFE


## 警示灯、紧急按钮一亮一灭，返回 0 到 1。
static func pulse(speed := 5.0) -> float:
	return 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * speed)
