class_name ThreatMarks
extends Control
## 刚刚是谁打中了车、人或护栏：在画面里的头顶一个小红标，在画面外的用箭头指方向。
## 红底是打车和打人，深蓝底黄边是啃护栏。只画不接手指，打中后慢慢变淡。

## 最多同时几个箭头。
const MOST := 4
## 两个方向差多少度以内合成一个箭头。
const MERGE_DEGREES := 28.0

## 箭头沿着屏幕边缘排成一圈，离边这么远。上面让开状态和任务，左下、右下的角让开摇杆和按键。
const _SIDE := 70.0
const _TOP := 300.0
const _BOTTOM := 230.0
const _STICK := Vector2(390, 370)
const _KEYS := 760.0
const _ARROW := 30.0
const _MARK := 15.0


## 一个打中东西的敌人。
class Hit:
	## 从画面中心看，它在哪个方向，画面外的用这个。
	var way := Vector2.ZERO
	## 头顶在屏幕上的位置，只有 seen 时有效。
	var at := Vector2.ZERO
	var seen := false
	var fence := false
	## 刚打中是 1，慢慢降到 0。
	var fresh := 1.0


var _arrows: Array[Hit] = []
var _marks: Array[Hit] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_hits(hits: Array[Hit]) -> void:
	if hits.is_empty() and _arrows.is_empty() and _marks.is_empty():
		return
	_marks = hits.filter(func(hit: Hit) -> bool: return hit.seen)
	_arrows = merge(hits.filter(func(hit: Hit) -> bool: return not hit.seen))
	queue_redraw()


func arrows() -> Array[Hit]:
	return _arrows


func marks() -> Array[Hit]:
	return _marks


## 方向相近的合成一个：方向取平均，最近一次打中的说了算；混着打车和啃护栏的算打车。只留最新的几个。
static func merge(hits: Array[Hit]) -> Array[Hit]:
	var sorted := hits.duplicate()
	sorted.sort_custom(func(a: Hit, b: Hit) -> bool: return a.fresh > b.fresh)
	var merged: Array[Hit] = []
	for hit: Hit in sorted:
		var way := hit.way.normalized()
		var near := merged.filter(func(other: Hit) -> bool: return absf(other.way.angle_to(way)) < deg_to_rad(MERGE_DEGREES))
		if near.is_empty():
			var arrow := Hit.new()
			arrow.way = way * hit.fresh
			arrow.fence = hit.fence
			arrow.fresh = hit.fresh
			merged.append(arrow)
		else:
			near[0].way += way * hit.fresh
			near[0].fence = near[0].fence and hit.fence
	return merged.slice(0, MOST)


## 箭头画在哪里：从屏幕中间朝那个方向走，碰到那一圈为止。
func arrow_spot(way: Vector2) -> Vector2:
	var middle := size * 0.5
	var far := middle + way.normalized() * size.length()
	var low := size.y - _STICK.y
	var edge := PackedVector2Array([Vector2(_SIDE, _TOP), Vector2(size.x - _SIDE, _TOP), Vector2(size.x - _SIDE, low),
		Vector2(size.x - _KEYS, low), Vector2(size.x - _KEYS, size.y - _BOTTOM), Vector2(_STICK.x, size.y - _BOTTOM),
		Vector2(_STICK.x, low), Vector2(_SIDE, low)])
	for i in edge.size():
		var hit: Variant = Geometry2D.segment_intersects_segment(middle, far, edge[i], edge[(i + 1) % edge.size()])
		if hit != null:
			return hit
	return middle


func _draw() -> void:
	for hit in _marks:
		# 倒三角，尖朝下指着头顶。
		var tip := hit.at - Vector2(0, 16)
		var grow := _MARK * _pop(hit.fresh)
		_shape(PackedVector2Array([tip, tip + Vector2(-grow, -grow * 1.5), tip + Vector2(grow, -grow * 1.5)]), hit)
	for hit in _arrows:
		var way := hit.way.normalized()
		var across := way.orthogonal()
		var grow := _ARROW * _pop(hit.fresh)
		var tip := arrow_spot(way) + way * grow * 0.6
		_shape(PackedVector2Array([tip, tip - way * grow * 1.15 + across * grow, tip - way * grow * 0.7, tip - way * grow * 1.15 - across * grow]), hit)


## 和路牌一个样子：深蓝底边，里面红底白边，啃护栏的是深蓝底黄边。
func _shape(points: PackedVector2Array, hit: Hit) -> void:
	var clear := clampf(hit.fresh * 1.3, 0.0, 1.0)
	var ring := points.duplicate()
	ring.append_array([points[0], points[1]])
	draw_polyline(ring, Color(UiTheme.INK, 0.75 * clear), 11.0, true)
	draw_colored_polygon(points, Color(UiTheme.INK if hit.fence else UiTheme.DANGER, clear))
	draw_polyline(ring, Color(UiTheme.ACCENT if hit.fence else Color("ffe9e4"), clear), 4.0 if hit.fence else 3.0, true)


## 刚打中的一瞬间放大一点。
static func _pop(fresh: float) -> float:
	return 1.0 + 0.35 * clampf((fresh - 0.85) / 0.15, 0.0, 1.0)
