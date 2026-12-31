class_name KeyGroup
extends RefCounted
## 一起挪、一起放大的一组按键，例如“放下”和它上面的“转 15°”。照 TouchLayout 摆，没调过就和场景里一样。
## 组里的控件都直接挂在铺满 HUD 的容器下面，坐标和 HUD 的一样。

var id := ""
var title := ""
## 第一个带头，位置按它算。
var nodes: Array[Control] = []

## 按带头那个的哪一点算位置：正中间是 0.5。会往左上长的容器用右下角，字变多了也不跑。
var _grip := Vector2.ONE * 0.5
var _shift := Vector2.ZERO
var _busy := false


static func make(key: String, text: String, list: Array[Control], grip := Vector2.ONE * 0.5) -> KeyGroup:
	var group := KeyGroup.new()
	group.id = key
	group.title = text
	group.nodes = list
	group._grip = grip
	return group


## area 是 HUD 的大小。
func apply(layout: TouchLayout, area: Vector2) -> void:
	# 四条边是一条一条挪的，挪到一半大小会变，又会叫到这里来。
	if _busy:
		return
	_busy = true
	var home := _home(area)
	var large := layout.size_of(id)
	var at := home
	if layout.is_moved(id) or large != 1.0:
		large = _fitting(large, area)
		at = layout.spot(id, home, area)
		at += TouchLayout.pull_in(_box(home, at, large), area)
	var step := at - home - _shift
	_shift += step
	for node in nodes:
		if step != Vector2.ZERO:
			node.offset_left += step.x
			node.offset_right += step.x
			node.offset_top += step.y
			node.offset_bottom += step.y
		node.scale = Vector2.ONE * large
		node.pivot_offset = at - node.position
	_busy = false


## 现在占着哪一块，HUD 坐标。
func box(area: Vector2) -> Rect2:
	var home := _home(area)
	return _box(home, home + _shift, nodes[0].scale.x)


## 和另一组压在一起了。圆键按圆算，围着攻击键排的几个只是方框的角搭着，不算压。
func presses(other: KeyGroup, area: Vector2) -> bool:
	var mine := box(area).grow(-6.0)
	var its := other.box(area).grow(-6.0)
	if not mine.intersects(its):
		return false
	if not (is_round() and other.is_round()):
		return true
	return mine.get_center().distance_to(its.get_center()) < (mine.size.x + its.size.x) * 0.5


## 整组就是一个圆键。
func is_round() -> bool:
	return nodes.all(func(node: Control) -> bool: return node is TouchButton and node.shape == TouchButton.Shape.ROUND)


## 抓着的那一点在哪。
func grip(area: Vector2) -> Vector2:
	return _home(area) + _shift


## 拖到 at，出了边就停在边上。
func drag_to(at: Vector2, layout: TouchLayout, area: Vector2) -> void:
	layout.move(id, at + TouchLayout.pull_in(_box(_home(area), at, nodes[0].scale.x), area), area)


## 没调过时带头那个的抓点。
func _home(area: Vector2) -> Vector2:
	var lead := nodes[0]
	return Vector2(
		lerpf(lead.anchor_left * area.x + lead.offset_left, lead.anchor_right * area.x + lead.offset_right, _grip.x),
		lerpf(lead.anchor_top * area.y + lead.offset_top, lead.anchor_bottom * area.y + lead.offset_bottom, _grip.y)) - _shift


## 抓点放在 at、放大 large 时整组占多大一块。只算按得到的，旁边的字不算。
func _box(home: Vector2, at: Vector2, large: float) -> Rect2:
	var whole := _whole()
	return Rect2(at + (whole.position - home) * large, whole.size * large)


## 没放大、没挪时占的那一块。
func _whole() -> Rect2:
	var whole := Rect2(nodes[0].position, nodes[0].size)
	for node in nodes.slice(1):
		if not node is Label and node.size.x > 0.0 and node.size.y > 0.0:
			whole = whole.merge(Rect2(node.position, node.size))
	whole.position -= _shift
	return whole


## 太宽的一排放大以后不能比屏幕还宽。
func _fitting(large: float, area: Vector2) -> float:
	var whole := _whole().size.max(Vector2.ONE)
	return minf(large, maxf(1.0, minf(area.x / whole.x, (area.y - TouchLayout.TOP) / whole.y)))
