class_name UiTheme
extends RefCounted
## 石墨加路牌黄：整页是哑光的石墨色底，面板是更深的切角板，路牌黄只给选中的东西和主按钮。颜色、底板和共用的小画法都在这里。
## 场景里的控件用 scenes/ui/wasteland_theme.tres，数值和这里一致。

const INK := Color("0b0d0f")
## 整屏页的底，四角和中间。
const BACK_LOW := Color("16181b")
const BACK_HIGH := Color("3a3f43")
const PANEL := Color(INK, 0.76)
## 按钮和小条的衬底，比 PANEL 更透。
const GLASS := Color(INK, 0.6)
const LINE := Color("aab3b7")
const BORDER := Color(LINE, 0.4)
## 路牌黄。只给选中的、当前分页的、主按钮和主线任务用。
const ACCENT := Color("ffc83a")
const ACCENT_DEEP := Color("ffb11f")
const ON_ACCENT := Color("22190a")
const TEXT := Color("f5f3ee")
const DIM := Color("b6bab9")
## 说明里的小标签。
const TAG := Color("d9cda9")
## 数值正常时就是白色，出问题才变色，扫一眼只会看见有问题的那项。
const SAFE := TEXT
const GOOD := Color("6be8a6")
const GOOD_FILL := Color("2f9e6b")
const WARN := Color("ff9f1c")
const DANGER := Color("ff5b4a")
const BAD_TEXT := Color("ff8a7c")
const XP := Color("86b8c8")
const SICK := Color("b67bff")
const SHADOW := Color(0.03, 0.034, 0.04, 0.8)
## 剪影：图片乘上它只剩一团深色。
const SHADE := Color(0.07, 0.08, 0.09, 0.92)
## 格子和卡片的底，从暗到亮。
const CELL_DARK := Color("1a1d1f")
const CELL := Color("363c40")
const CELL_LIT := Color("59636a")
const CUT := 18.0


## 深色切角面板。
static func panel(corner := CUT) -> CutBox:
	return CutBox.make(PANEL, PANEL, corner).pad(18, 12)


## 左边一道色条、往右淡出的条子，压在画面上用。
static func strip(ink := ACCENT, back := PANEL) -> CutBox:
	return CutBox.make(back, Color(back, 0.0), 0.0, CutBox.Flow.RIGHT).with_edge(ink, SIDE_LEFT, 7.0).pad(22, 8)


## 装东西的格子，ink 是品质色。
static func cell(ink: Color, picked := false) -> CutBox:
	var base := CELL_DARK.lerp(CELL, 0.6) if picked else CELL_DARK
	var box := CutBox.make(base, base.lerp(ink, 0.42 if picked else 0.26), 0.0 if picked else 20.0, CutBox.Flow.RISE)
	box.with_edge(ink, SIDE_BOTTOM, 6.0)
	box.selected = picked
	return box


## 右边的说明卡：上边一道品质色，从淡淡的品质色渐变到深色。
static func card(ink: Color) -> CutBox:
	return CutBox.make(INK.lerp(ink, 0.24), Color(INK, 0.86), 34.0).with_edge(ink, SIDE_TOP, 8.0).pad(28, 20)


## 压在画面上的字，先画一层深色边。
static func draw_text(canvas: Control, at: Vector2, text: String, font_size: int, ink: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, halo_size := 6) -> void:
	var font := canvas.get_theme_default_font()
	if halo_size > 0:
		canvas.draw_string_outline(font, at, text, align, width, font_size, halo_size, Color(SHADOW, SHADOW.a * ink.a))
	canvas.draw_string(font, at, text, align, width, font_size, ink)


static func text_width(canvas: Control, text: String, font_size: int) -> float:
	return canvas.get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## 斜着的数值条。
static func draw_bar(canvas: CanvasItem, area: Rect2, ratio: float, ink: Color, back := Color(INK, 0.75)) -> void:
	var lean := minf(area.size.y * 0.36, 14.0)
	canvas.draw_colored_polygon(slab(area.grow(2.0), lean), back)
	var full := clampf(ratio, 0.0, 1.0)
	if full > 0.0:
		var fill := area
		fill.size.x = maxf(lean + 2.0, area.size.x * full)
		canvas.draw_polygon(slab(fill, lean), PackedColorArray([ink.lightened(0.06), ink.lightened(0.06), ink, ink]))


static func slab(area: Rect2, lean: float) -> PackedVector2Array:
	return PackedVector2Array([area.position + Vector2(lean, 0), Vector2(area.end.x, area.position.y), area.end - Vector2(lean, 0), Vector2(area.position.x, area.end.y)])


## 六角螺母里写等级。lit 是已经到了的，now 是现在这级。
static func draw_nut(canvas: Control, middle: Vector2, radius: float, text: String, lit := false, now := false) -> void:
	var inner := ACCENT if now else (Color("d08b10") if lit else CELL)
	var ring := PackedVector2Array()
	var core := PackedVector2Array()
	for i in 7:
		var way := Vector2.UP.rotated(TAU * i / 6.0)
		ring.append(middle + way * radius)
		if i < 6:
			core.append(middle + way * radius * 0.76)
	canvas.draw_colored_polygon(ring.slice(0, 6), INK)
	canvas.draw_polyline(ring, ACCENT if lit or now else LINE, maxf(2.0, radius * 0.07), true)
	canvas.draw_colored_polygon(core, inner)
	var font_size := roundi(radius * (1.0 if text.length() < 2 else 0.86))
	var font := canvas.get_theme_default_font()
	var wide := text_width(canvas, text, font_size)
	var tall := font.get_ascent(font_size) - font.get_descent(font_size)
	canvas.draw_string(font, middle + Vector2(-wide * 0.5, tall * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ON_ACCENT if now else TEXT)


## 屏幕底部往上淡出的暗色，衬着一排格子。超出安全区一直铺到屏幕边。
static func fade_box() -> StyleBoxTexture:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.22, 1.0])
	ramp.colors = PackedColorArray([Color(INK, 0.0), Color(INK, 0.66), Color(INK, 0.86)])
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
	label.add_theme_constant_override("outline_size", 7)
	label.add_theme_color_override("font_outline_color", SHADOW)
	label.add_theme_constant_override("shadow_outline_size", 16)
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 0)
	label.add_theme_color_override("font_shadow_color", Color(INK, 0.3))


## 横穿屏幕中间的一条带子，两头淡出，衬着大字。
static func band_box(color: Color) -> StyleBoxTexture:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color(color, 0.0), Color(color, 0.78), Color(color, 0.78), Color(color, 0.0)])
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
