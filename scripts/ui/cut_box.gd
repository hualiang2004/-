@tool
class_name CutBox
extends StyleBox
## 全游戏的底板：右上角切掉一块，颜色能渐变，某一条边能加粗上色。面板、格子、按钮、卡片都用它，按参数变样子。
## 选中时外面一圈路牌黄再加一层光。

enum Flow { DOWN, RIGHT, RISE }

@export var from := UiTheme.PANEL
@export var to := UiTheme.PANEL
## 渐变从哪边到哪边。RISE 是左上到右下，格子用。
@export var flow := Flow.DOWN
## 切角多大，0 是方的。
@export var cut := 0.0
@export var edge := Color.TRANSPARENT
@export var edge_side := SIDE_BOTTOM
@export var edge_width := 0.0
## 贴着里面的一圈细线。
@export var line := Color.TRANSPARENT
@export var line_width := 3.0
@export var selected := false
## 斜条纹，只给主按钮用。
@export var striped := false

static var _glow: StyleBoxFlat


static func make(top: Color, bottom: Color, corner := 0.0, direction := Flow.DOWN) -> CutBox:
	var box := CutBox.new()
	box.from = top
	box.to = bottom
	box.cut = corner
	box.flow = direction
	return box


func with_edge(color: Color, side: Side, width: float) -> CutBox:
	edge = color
	edge_side = side
	edge_width = width
	return self


func with_line(color: Color, width := 3.0) -> CutBox:
	line = color
	line_width = width
	return self


func pad(left: float, top: float, right := left, bottom := top) -> CutBox:
	content_margin_left = left
	content_margin_top = top
	content_margin_right = right
	content_margin_bottom = bottom
	return self


func outline(area: Rect2) -> PackedVector2Array:
	var corner := minf(cut, minf(area.size.x, area.size.y) * 0.5)
	if corner <= 0.0:
		return PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
	return PackedVector2Array([area.position, Vector2(area.end.x - corner, area.position.y), Vector2(area.end.x, area.position.y + corner),
		area.end, Vector2(area.position.x, area.end.y)])


func _draw(canvas: RID, area: Rect2) -> void:
	if area.size.x < 1.0 or area.size.y < 1.0:
		return
	var shape := outline(area)
	if from.a > 0.0 or to.a > 0.0:
		var inks := PackedColorArray()
		for point in shape:
			var at := (point - area.position) / area.size
			inks.append(from.lerp(to, at.y if flow == Flow.DOWN else (at.x if flow == Flow.RIGHT else (at.x + at.y) * 0.5)))
		RenderingServer.canvas_item_add_polygon(canvas, shape, inks)
	if striped:
		_draw_stripes(canvas, area, shape)
	if edge_width > 0.0 and edge.a > 0.0:
		_draw_edge(canvas, area, shape)
	if line.a > 0.0:
		var ring := outline(area.grow(-line_width * 0.5))
		ring.append(ring[0])
		RenderingServer.canvas_item_add_polyline(canvas, ring, PackedColorArray([line]), line_width, true)
	if selected:
		_draw_glow(canvas, area)


func _draw_stripes(canvas: RID, area: Rect2, shape: PackedVector2Array) -> void:
	var step := 38.0
	var lean := area.size.y * 0.5
	var x := area.position.x - lean
	while x < area.end.x + lean:
		var band := PackedVector2Array([Vector2(x + lean, area.position.y), Vector2(x + lean + step, area.position.y),
			Vector2(x + step, area.end.y), Vector2(x, area.end.y)])
		for piece in Geometry2D.intersect_polygons(band, shape):
			RenderingServer.canvas_item_add_polygon(canvas, piece, PackedColorArray([Color(1, 1, 1, 0.17)]))
		x += step * 2.0


func _draw_edge(canvas: RID, area: Rect2, shape: PackedVector2Array) -> void:
	var strip := area
	match edge_side:
		SIDE_BOTTOM: strip = Rect2(area.position.x, area.end.y - edge_width, area.size.x, edge_width)
		SIDE_TOP: strip.size.y = edge_width
		SIDE_LEFT: strip.size.x = edge_width
		SIDE_RIGHT: strip = Rect2(area.end.x - edge_width, area.position.y, edge_width, area.size.y)
	var corners := PackedVector2Array([strip.position, Vector2(strip.end.x, strip.position.y), strip.end, Vector2(strip.position.x, strip.end.y)])
	for piece in Geometry2D.intersect_polygons(corners, shape):
		RenderingServer.canvas_item_add_polygon(canvas, piece, PackedColorArray([edge]))


static func _draw_glow(canvas: RID, area: Rect2) -> void:
	if _glow == null:
		_glow = StyleBoxFlat.new()
		_glow.draw_center = false
		_glow.set_border_width_all(5)
		_glow.border_color = UiTheme.ACCENT
		_glow.shadow_color = Color(UiTheme.ACCENT, 0.42)
		_glow.shadow_size = 12
	_glow.draw(canvas, area.grow(4.0))


func _get_draw_rect(area: Rect2) -> Rect2:
	return area.grow(18.0) if selected else area
