class_name Relief
extends RefCounted
## 一格地图的高低，两米取一个点。画出来的坡面、人踩的碰撞和丧尸脚下的高度都从这一份来，所以三样对得上。
## 不碰画面，别的线程也能用。

const STEP := 2.0
## 陡过这么多度就站不住，人往下滑，丧尸绕开。
const STEEP := 42.0

var area: Rect2
var heights := PackedFloat32Array()

var _wide: int
var _deep: int


## 四周各多取一圈，边上的法线才接得上。lift 是算高度的函数，参数是世界坐标的 x、z。
func _init(space: Rect2, lift: Callable) -> void:
	area = space
	_wide = ceili(area.size.x / STEP) + 3
	_deep = ceili(area.size.y / STEP) + 3
	heights.resize(_wide * _deep)
	for y in _deep:
		for x in _wide:
			heights[y * _wide + x] = lift.call(area.position + Vector2(x - 1, y - 1) * STEP)


## 世界坐标的一点有多高。和坡面的三角形切法一致。
func at(point: Vector2) -> float:
	var local := (point - area.position) / STEP + Vector2.ONE
	var x := clampi(floori(local.x), 0, _wide - 2)
	var y := clampi(floori(local.y), 0, _deep - 2)
	var u := clampf(local.x - x, 0.0, 1.0)
	var v := clampf(local.y - y, 0.0, 1.0)
	var key := y * _wide + x
	var a := heights[key]
	var b := heights[key + 1]
	var c := heights[key + _wide + 1]
	var d := heights[key + _wide]
	if splits_ac(a, b, c, d):
		return a + (b - a) * u + (c - b) * v if u > v else a + (c - d) * u + (d - a) * v
	return a + (b - a) * u + (d - a) * v if u + v < 1.0 else c + (d - c) * (1.0 - u) + (b - c) * (1.0 - v)


## 一格沿哪条对角线切成两个三角形：沿着落差小的那条，坡面顺一些。a、b、c、d 是绕一圈的四个角。
static func splits_ac(a: float, b: float, c: float, d: float) -> bool:
	return absf(a - c) < absf(b - d)


## 高出地面的那些三角形，给物理用。平地不算，底下有一整块大地。
func faces() -> PackedVector3Array:
	var result := PackedVector3Array()
	for y in range(1, _deep - 2):
		for x in range(1, _wide - 2):
			var a := _point(x, y)
			var b := _point(x + 1, y)
			var c := _point(x + 1, y + 1)
			var d := _point(x, y + 1)
			if maxf(maxf(a.y, b.y), maxf(c.y, d.y)) <= 0.0:
				continue
			if splits_ac(a.y, b.y, c.y, d.y):
				result.append_array([a, b, c, a, c, d])
			else:
				result.append_array([a, b, d, b, c, d])
	return result


## 陡得走不上去的地方，两米一块，世界坐标。
func cliffs() -> Array[Rect2]:
	var result: Array[Rect2] = []
	var limit := tan(deg_to_rad(STEEP)) * STEP
	for y in range(1, _deep - 2):
		for x in range(1, _wide - 2):
			var key := y * _wide + x
			var a := heights[key]
			var b := heights[key + 1]
			var c := heights[key + _wide + 1]
			var d := heights[key + _wide]
			var slopes: Array[Vector2] = [Vector2(b - a, c - b), Vector2(c - d, d - a)]
			if not splits_ac(a, b, c, d):
				slopes = [Vector2(b - a, d - a), Vector2(c - d, c - b)]
			if maxf(slopes[0].length(), slopes[1].length()) > limit:
				result.append(Rect2(area.position + Vector2(x - 1, y - 1) * STEP, Vector2.ONE * STEP))
	return result


## 从 from 出发不用翻陡坡就走得到的格子，两米一格，键是 slot 给的编号。
func open_from(from: Vector2) -> Dictionary[Vector2i, bool]:
	var steep: Dictionary[Vector2i, bool] = {}
	for cliff in cliffs():
		steep[slot(cliff.get_center())] = true
	var result: Dictionary[Vector2i, bool] = {slot(from): true}
	var next: Array[Vector2i] = [slot(from)]
	var limit := Rect2i(Vector2i.ZERO, Vector2i(_wide - 3, _deep - 3))
	while not next.is_empty():
		var here: Vector2i = next.pop_back()
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var there := here + way
			if limit.has_point(there) and not steep.has(there) and not result.has(there):
				result[there] = true
				next.append(there)
	return result


func slot(point: Vector2) -> Vector2i:
	return Vector2i(((point - area.position) / STEP).floor())


func _point(x: int, y: int) -> Vector3:
	return Vector3(area.position.x + (x - 1) * STEP, heights[y * _wide + x], area.position.y + (y - 1) * STEP)
