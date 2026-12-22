class_name WalkGrid
extends RefCounted
## 丧尸走路用的格子地图，一格 1 米。拆掉东西以后路会通。

const _HALF_X := int(ZonePlan.HALF_X)
const _HALF_Z := int(ZonePlan.HALF_Z)
const _BODY := 0.32

var _grid := AStarGrid2D.new()
## 每格被几样东西挡着。
var _blocked: Dictionary[Vector2i, int] = {}


func _init() -> void:
	_grid.region = Rect2i(-_HALF_X, -_HALF_Z, _HALF_X * 2, _HALF_Z * 2)
	_grid.cell_size = Vector2.ONE
	_grid.offset = Vector2.ONE * 0.5
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()


## change 为 1 表示放上东西，-1 表示拿走。
func block(area: Rect2, change: int) -> void:
	# 格子中心在障碍里（算上身体宽度）才算挡住。
	var padded := area.grow(_BODY)
	for x in range(floori(padded.position.x), ceili(padded.end.x)):
		for y in range(floori(padded.position.y), ceili(padded.end.y)):
			var cell := Vector2i(x, y)
			if _grid.is_in_boundsv(cell) and padded.has_point(Vector2(cell) + Vector2.ONE * 0.5):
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


## 附近最近的空格。
func nearest_free(at: Vector3) -> Vector2i:
	var center := _cell(at).clamp(_grid.region.position, _grid.region.end - Vector2i.ONE)
	for ring in 5:
		var best := center
		var best_distance := INF
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				var cell := center + Vector2i(x, y)
				if maxi(absi(x), absi(y)) != ring or not _grid.is_in_boundsv(cell) or _grid.is_point_solid(cell):
					continue
				var distance := (Vector2(cell) + Vector2.ONE * 0.5).distance_squared_to(Vector2(at.x, at.z))
				if distance < best_distance:
					best = cell
					best_distance = distance
		if best_distance < INF:
			return best
	return center


static func _cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x), floori(at.z))
