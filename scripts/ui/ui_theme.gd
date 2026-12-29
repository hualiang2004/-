class_name UiTheme
extends RefCounted
## 透出画面的深色玻璃：整页后面是虚化压暗的游戏画面，面板和格子是半透明的黑，线很细，字是暖白。
## 选中是亮白细框，拿着穿着的是蓝底，黄色只给主按钮、主线任务和提醒。颜色、底板和共用的小画法都在这里。
## 场景里的控件用 scenes/ui/wasteland_theme.tres，数值和这里一致。

const INK := Color("0c0d0d")
const PANEL := Color(INK, 0.58)
## 按钮和小条的衬底，比 PANEL 更透。
const GLASS := Color(INK, 0.42)
const LINE := Color("ece5d0")
const BORDER := Color(LINE, 0.28)
## 暖黄。只给主线任务、进度和提醒用，按钮不用。
const ACCENT := Color("f3cf73")
const ACCENT_DEEP := Color("eec163")
## 选中的框、当前那一页的线，比字更亮的暖白。
const LIT := Color("fffbe8")
## 正拿着、穿着的那格，底是蓝的。
const HELD := Color("3d9be0")
const ON_ACCENT := Color("22190a")
const TEXT := Color("f6f1e2")
const DIM := Color("c6c2b4")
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
const CELL_DARK := Color("141515")
const CELL := Color("3b3b38")
const CELL_LIT := Color("5d5c55")


## 半透明的黑面板，四角有小折线。
static func panel() -> Plate:
	return Plate.make(PANEL, PANEL).with_ticks(Color(LINE, 0.4)).pad(18, 12)


## 左边一道色条、往右淡出的条子，压在画面上用。
static func strip(ink := ACCENT, back := Color(INK, 0.78)) -> Plate:
	return Plate.make(back, Color(back, 0.0), Plate.Flow.RIGHT).with_edge(ink, SIDE_LEFT, 4.0).pad(22, 8)


## 装东西的格子，ink 是品质色，held 是正拿着、穿着。
static func cell(ink: Color, picked := false, held := false) -> Plate:
	var box := Plate.make(Color(INK, 0.72 if picked else 0.52), Color(INK.lerp(ink, 0.14), 0.78 if picked else 0.58))
	if held:
		box = Plate.make(Color(HELD.darkened(0.3), 0.92), Color(HELD, 0.92))
	else:
		box.with_edge(Color(ink.lightened(0.15), 0.9), SIDE_BOTTOM, 3.0)
	if not picked:
		box.with_line(Color(LINE, 0.17), 2.0)
	box.selected = picked
	return box


## 空着的格子，装得下多少一眼看得出。
static func blank_cell() -> Plate:
	return Plate.make(Color(INK, 0.22), Color(INK, 0.22)).with_line(Color(LINE, 0.13), 2.0)


## 右边的说明卡：上边一道品质色，从淡淡的品质色渐变到深色。
static func card(ink: Color) -> Plate:
	return Plate.make(Color(INK.lerp(ink, 0.08), 0.6), Color(INK, 0.6)).with_rules(Color(LINE, 0.38)).pad(28, 20)


## 压在画面上的字，先画一层深色边。
static func draw_text(canvas: Control, at: Vector2, text: String, font_size: int, ink: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, halo_size := 6) -> void:
	var font := canvas.get_theme_default_font()
	if halo_size > 0:
		canvas.draw_string_outline(font, at, text, align, width, font_size, halo_size, Color(SHADOW, SHADOW.a * ink.a))
	canvas.draw_string(font, at, text, align, width, font_size, ink)


## 格子右下角的数，衬一块小黑底。corner 是格子的右下角。
static func draw_count(canvas: Control, corner: Vector2, text: String, font_size := 26) -> void:
	var wide := maxf(30.0, text_width(canvas, text, font_size) + 14.0)
	var area := Rect2(corner - Vector2(wide, font_size + 6.0), Vector2(wide, font_size + 6.0))
	canvas.draw_rect(area, Color(INK, 0.9))
	canvas.draw_rect(area.grow(-1.0), Color(LINE, 0.3), false, 2.0)
	draw_text(canvas, Vector2(area.position.x, area.end.y - 7.0), text, font_size, TEXT, HORIZONTAL_ALIGNMENT_CENTER, wide, 0)


static func text_width(canvas: Control, text: String, font_size: int) -> float:
	return canvas.get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## 数值条。
static func draw_bar(canvas: CanvasItem, area: Rect2, ratio: float, ink: Color, back := Color(INK, 0.75)) -> void:
	canvas.draw_rect(area.grow(2.0), back)
	if ratio > 0.0:
		canvas.draw_rect(Rect2(area.position, Vector2(maxf(2.0, area.size.x * minf(ratio, 1.0)), area.size.y)), ink)


static func slab(area: Rect2, lean: float) -> PackedVector2Array:
	return PackedVector2Array([area.position + Vector2(lean, 0), Vector2(area.end.x, area.position.y), area.end - Vector2(lean, 0), Vector2(area.position.x, area.end.y)])


## 六角螺母里写等级。lit 是已经到了的，now 是现在这级。
static func draw_nut(canvas: Control, middle: Vector2, radius: float, text: String, lit := false, now := false) -> void:
	var inner := ACCENT if now else (Color("8a6f35") if lit else CELL)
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


## 铺满全屏的底：后面的画面虚化压暗。给一块全屏控件当材质。
static func blurred() -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("page_back.gdshader")
	paint.set_shader_parameter("ink", INK)
	return paint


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
	style.expand_margin_top = 72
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
