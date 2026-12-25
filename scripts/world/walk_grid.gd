class_name WalkGrid
extends RefCounted
## 丧尸走路用的格子地图，一格半米，比最薄的墙加上身体宽度还小，不会穿墙。拆掉东西以后路会通。
## 大地图的每一格各有一张，随着格子加载和卸下；坐标全是世界坐标。

const CELL := 0.5
const _BODY := 0.32
const _WIDE := Vector2i(int(WorldMap.CELL.x / CELL), int(WorldMap.CELL.y / CELL))


## 大地图一格的格子图。可以在别的线程里先搭好。
class Patch:
	var region: Rect2i
	var grid := AStarGrid2D.new()
	## 每格被几样东西挡着。
	var blocked: Dictionary[Vector2i, int] = {}

	func _init(index: int) -> void:
		var corner := WorldMap.area(index).position / CELL
		region = Rect2i(Vector2i(corner.round()), _WIDE)
		grid.region = region
		grid.cell_size = Vector2.ONE * CELL
		grid.offset = Vector2.ONE * CELL * 0.5
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()

	## change 为 1 表示放上东西，-1 表示拿走。moving 是车和护栏占着的格子。
	func block(area: Rect2, change: int, moving: Dictionary[Vector2i, int] = {}) -> void:
		# 格子中心在障碍里（算上身体宽度）才算挡住。
		var padded := area.grow(_BODY)
		var from := Vector2i((padded.position / CELL).floor()).max(region.position)
		var to := Vector2i((padded.end / CELL).ceil()).min(region.end)
		for x in range(from.x, to.x):
			for y in range(from.y, to.y):
				var cell := Vector2i(x, y)
				if padded.has_point(WalkGrid.middle(cell)):
					blocked[cell] = blocked.get(cell, 0) + change
					grid.set_point_solid(cell, blocked[cell] > 0 or moving.get(cell, 0) > 0)


var _patches: Dictionary[int, Patch] = {}
## 车、护栏这些会挪走的东西占着的格子。
var _moving: Dictionary[Vector2i, int] = {}


func add_patch(index: int, patch: Patch) -> void:
	_patches[index] = patch
	for cell in _moving:
		if _moving[cell] > 0 and patch.region.has_point(cell):
			patch.grid.set_point_solid(cell, true)


func remove_patch(index: int) -> void:
	_patches.erase(index)


func moving() -> Dictionary[Vector2i, int]:
	return _moving


## 按世界坐标放上或拿走一样不会动的东西。
func block(area: Rect2, change: int) -> void:
	for patch: Patch in _patches.values():
		patch.block(area, change, _moving)


## 斜着停的车也能挡路。box 是车身外框，pose 是车的位置和朝向。
func block_box(pose: Transform3D, box: AABB, change: int) -> void:
	var padded := box.grow(_BODY)
	var around := pose * padded
	var inverse := pose.affine_inverse()
	var up := pose.basis.y
	for x in range(floori(around.position.x / CELL), ceili(around.end.x / CELL)):
		for y in range(floori(around.position.z / CELL), ceili(around.end.z / CELL)):
			var cell := Vector2i(x, y)
			var center := middle(cell)
			# 车歪在坡上时，沿着车底那个斜面量，不然挡住的地方会比车长出一截。
			var rise := -(up.x * (center.x - pose.origin.x) + up.z * (center.y - pose.origin.z)) / up.y
			var local := inverse * Vector3(center.x, pose.origin.y + rise, center.y)
			if local.x > padded.position.x and local.x < padded.end.x and local.z > padded.position.z and local.z < padded.end.z:
				_moving[cell] = _moving.get(cell, 0) + change
				if _moving[cell] <= 0:
					_moving.erase(cell)
				var patch := _patch_of(cell)
				if patch != null:
					patch.grid.set_point_solid(cell, patch.blocked.get(cell, 0) > 0 or _moving.has(cell))


func is_free(at: Vector3) -> bool:
	var cell := _cell(at)
	var patch := _patch_of(cell)
	return patch != null and not patch.grid.is_point_solid(cell)


## 走过去要经过的点；到不了就尽量靠近。目标在隔壁一格时先走到边界上，过去了再接着找。
func path(from: Vector3, to: Vector3) -> PackedVector2Array:
	var patch := _patch_of(_cell(from))
	if patch == null:
		return PackedVector2Array([Vector2(to.x, to.z)])
	var start := _free_in(patch, from)
	var end := _free_in(patch, to)
	var points := patch.grid.get_point_path(start, end, true)
	if not patch.region.has_point(_cell(to)) and not points.is_empty():
		# 再往外迈一步，跨过边界。
		var edge := points[-1]
		points.append(edge + (Vector2(to.x, to.z) - edge).limit_length(CELL * 2.5))
	return points


## 从障碍里走出来时该去的位置。
func way_out(from: Vector3) -> Vector3:
	var at := middle(nearest_free(from))
	return Vector3(at.x, 0, at.y)


## 附近最近的空格。
func nearest_free(at: Vector3) -> Vector2i:
	var patch := _patch_of(_cell(at))
	return _free_in(patch, at) if patch != null else _cell(at)


static func _free_in(patch: Patch, at: Vector3) -> Vector2i:
	var center := _cell(at).clamp(patch.region.position, patch.region.end - Vector2i.ONE)
	for ring in 12:
		var best := center
		var best_distance := INF
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring:
					continue
				var cell := center + Vector2i(x, y)
				if not patch.region.has_point(cell) or patch.grid.is_point_solid(cell):
					continue
				var distance := middle(cell).distance_squared_to(Vector2(at.x, at.z))
				if distance < best_distance:
					best = cell
					best_distance = distance
		if best_distance < INF:
			return best
	return center


func _patch_of(cell: Vector2i) -> Patch:
	return _patches.get(WorldMap.index_at(Vector3(cell.x + 0.5, 0, cell.y + 0.5) * CELL))


static func _cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.z / CELL))


static func middle(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2.ONE * 0.5) * CELL
