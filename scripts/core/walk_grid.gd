class_name WalkGrid
extends RefCounted
## 丧尸走路用的格子地图，一格半米，比最薄的墙加上身体宽度还小，不会穿墙。拆掉东西以后路会通。

const _CELL := 0.5
const _HALF_X := int(ZonePlan.HALF_X / _CELL)
const _HALF_Z := int(ZonePlan.HALF_Z / _CELL)
const _BODY := 0.32

var _grid := AStarGrid2D.new()
## 每格被几样东西挡着。
var _blocked: Dictionary[Vector2i, int] = {}


func _init() -> void:
	_grid.region = Rect2i(-_HALF_X, -_HALF_Z, _HALF_X * 2, _HALF_Z * 2)
	_grid.cell_size = Vector2.ONE * _CELL
	_grid.offset = Vector2.ONE * _CELL * 0.5
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()


## change 为 1 表示放上东西，-1 表示拿走。
func block(area: Rect2, change: int) -> void:
	# 格子中心在障碍里（算上身体宽度）才算挡住。
	var padded := area.grow(_BODY)
	for x in range(floori(padded.position.x / _CELL), ceili(padded.end.x / _CELL)):
		for y in range(floori(padded.position.y / _CELL), ceili(padded.end.y / _CELL)):
			var cell := Vector2i(x, y)
			if _grid.is_in_boundsv(cell) and padded.has_point(_middle(cell)):
				_blocked[cell] = _blocked.get(cell, 0) + change
				_grid.set_point_solid(cell, _blocked[cell] > 0)


## 斜着停的车也能挡路。box 是车身外框，pose 是车的位置和朝向。
func block_box(pose: Transform3D, box: AABB, change: int) -> void:
	var padded := box.grow(_BODY)
	var around := pose * padded
	var inverse := pose.affine_inverse()
	for x in range(floori(around.position.x / _CELL), ceili(around.end.x / _CELL)):
		for y in range(floori(around.position.z / _CELL), ceili(around.end.z / _CELL)):
			var cell := Vector2i(x, y)
			var middle := _middle(cell)
			var local := inverse * Vector3(middle.x, pose.origin.y, middle.y)
			if _grid.is_in_boundsv(cell) and local.x > padded.position.x and local.x < padded.end.x \
					and local.z > padded.position.z and local.z < padded.end.z:
				_blocked[cell] = _blocked.get(cell, 0) + change
				_grid.set_point_solid(cell, _blocked[cell] > 0)


func is_free(at: Vector3) -> bool:
	var cell := _cell(at)
	return _grid.is_in_boundsv(cell) and not _grid.is_point_solid(cell)


## 走过去要经过的点；到不了就尽量靠近。
func path(from: Vector3, to: Vector3) -> PackedVector2Array:
	var start := nearest_free(from)
	var end := nearest_free(to)
	return _grid.get_point_path(start, end, true)


## 从障碍里走出来时该去的位置。
func way_out(from: Vector3) -> Vector3:
	var at := _middle(nearest_free(from))
	return Vector3(at.x, 0, at.y)


## 附近最近的空格。
func nearest_free(at: Vector3) -> Vector2i:
	var center := _cell(at).clamp(_grid.region.position, _grid.region.end - Vector2i.ONE)
	for ring in 10:
		var best := center
		var best_distance := INF
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				var cell := center + Vector2i(x, y)
				if maxi(absi(x), absi(y)) != ring or not _grid.is_in_boundsv(cell) or _grid.is_point_solid(cell):
					continue
				var distance := _middle(cell).distance_squared_to(Vector2(at.x, at.z))
				if distance < best_distance:
					best = cell
					best_distance = distance
		if best_distance < INF:
			return best
	return center


static func _cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / _CELL), floori(at.z / _CELL))


static func _middle(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2.ONE * 0.5) * _CELL
