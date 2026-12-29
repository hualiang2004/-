@tool
class_name Plate
extends StyleBox
## 全游戏的底板：右上角切掉一块，颜色能渐变，某一条边能加粗上色。面板、格子、按钮、卡片都用它，按参数变样子。
## 选中时外面一圈亮白细框，四个角填实，再加一层淡淡的光。

enum Flow { DOWN, RIGHT }

@export var from := UiTheme.PANEL
@export var to := UiTheme.PANEL
## 渐变从哪边到哪边。
@export var flow := Flow.DOWN
@export var edge := Color.TRANSPARENT
@export var edge_side := SIDE_BOTTOM
@export var edge_width := 0.0
## 贴着里面的一圈细线。
@export var line := Color.TRANSPARENT
@export var line_width := 3.0
@export var selected := false
## 四个角里面的小折线，说明卡和面板用。
@export var ticks := Color.TRANSPARENT
## 上下两条细线。
@export var rules := Color.TRANSPARENT

static var _glow: StyleBoxFlat


static func make(top: Color, bottom: Color, direction := Flow.DOWN) -> Plate:
	var box := Plate.new()
	box.from = top
	box.to = bottom
	box.flow = direction
	return box


func with_edge(color: Color, side: Side, width: float) -> Plate:
	edge = color
	edge_side = side
	edge_width = width
	return self


func with_line(color: Color, width := 3.0) -> Plate:
	line = color
	line_width = width
	return self


## 上下各一条细线，左右敞着。
func with_rules(color: Color) -> Plate:
	rules = color
	return self


func with_ticks(color: Color) -> Plate:
	ticks = color
	return self


func pad(left: float, top: float, right := left, bottom := top) -> Plate:
	content_margin_left = left
	content_margin_top = top
	content_margin_right = right
	content_margin_bottom = bottom
	return self


static func outline(area: Rect2) -> PackedVector2Array:
	return PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])


func _draw(canvas: RID, area: Rect2) -> void:
	if area.size.x < 1.0 or area.size.y < 1.0:
		return
	var shape := outline(area)
	if from.a > 0.0 or to.a > 0.0:
		var inks := PackedColorArray()
		for point in shape:
			var at := (point - area.position) / area.size
			inks.append(from.lerp(to, at.y if flow == Flow.DOWN else at.x))
		RenderingServer.canvas_item_add_polygon(canvas, shape, inks)
	if ticks.a > 0.0:
		_draw_ticks(canvas, area.grow(-9.0))
	if rules.a > 0.0:
		RenderingServer.canvas_item_add_rect(canvas, Rect2(area.position, Vector2(area.size.x, 2)), rules)
		RenderingServer.canvas_item_add_rect(canvas, Rect2(area.position.x, area.end.y - 2.0, area.size.x, 2), rules)
	if edge_width > 0.0 and edge.a > 0.0:
		_draw_edge(canvas, area)
	if line.a > 0.0:
		var ring := outline(area.grow(-line_width * 0.5))
		ring.append(ring[0])
		RenderingServer.canvas_item_add_polyline(canvas, ring, PackedColorArray([line]), line_width, true)
	if selected:
		_draw_glow(canvas, area)


func _draw_ticks(canvas: RID, area: Rect2) -> void:
	for corner in 4:
		var way := Vector2(1 if corner in [0, 3] else -1, 1 if corner < 2 else -1)
		var at := Vector2(area.position.x if way.x > 0 else area.end.x, area.position.y if way.y > 0 else area.end.y)
		RenderingServer.canvas_item_add_polyline(canvas, PackedVector2Array([at + Vector2(way.x * 16.0, 0), at, at + Vector2(0, way.y * 16.0)]), PackedColorArray([ticks]), 2.0, true)


func _draw_edge(canvas: RID, area: Rect2) -> void:
	var strip := area
	match edge_side:
		SIDE_BOTTOM: strip = Rect2(area.position.x, area.end.y - edge_width, area.size.x, edge_width)
		SIDE_TOP: strip.size.y = edge_width
		SIDE_LEFT: strip.size.x = edge_width
		SIDE_RIGHT: strip = Rect2(area.end.x - edge_width, area.position.y, edge_width, area.size.y)
	RenderingServer.canvas_item_add_rect(canvas, strip, edge)


static func _draw_glow(canvas: RID, area: Rect2) -> void:
	if _glow == null:
		_glow = StyleBoxFlat.new()
		_glow.draw_center = false
		_glow.set_border_width_all(3)
		_glow.border_color = UiTheme.LIT
		_glow.shadow_color = Color(UiTheme.LIT, 0.34)
		_glow.shadow_size = 12
	var ring := area.grow(4.0)
	_glow.draw(canvas, ring)
	# 四个角往里各填一个小三角。
	for corner in 4:
		var way := Vector2(1 if corner in [0, 3] else -1, 1 if corner < 2 else -1)
		var at := Vector2(ring.position.x if way.x > 0 else ring.end.x, ring.position.y if way.y > 0 else ring.end.y)
		RenderingServer.canvas_item_add_polygon(canvas, PackedVector2Array([at, at + Vector2(way.x * 15.0, 0), at + Vector2(0, way.y * 15.0)]), PackedColorArray([UiTheme.LIT]))


func _get_draw_rect(area: Rect2) -> Rect2:
	return area.grow(18.0) if selected else area
