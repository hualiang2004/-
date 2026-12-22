class_name ZoneLayout
extends RefCounted
## 由种子生成的灰盒区域：同一个种子永远得到同一张图，所以回到旧区域时布局不变。
## 车停在 (0, 0)，周围留空。

const SIZE := 300.0
const WALK_GAP := 3.0
const PARKING := Rect2(-9.0, -14.0, 18.0, 28.0)

const _EDGE_MARGIN := 8.0
const _ATTEMPTS := 60


class Block:
	var footprint: Rect2 ## 俯视占地，x 对应世界 X，y 对应世界 Z
	var height: float

	func _init(area: Rect2, block_height: float) -> void:
		footprint = area
		height = block_height


var buildings: Array[Block] = []
var rocks: Array[Block] = []
var crates: Array[Block] = []

var _random := RandomNumberGenerator.new()
var _occupied: Array[Rect2] = [PARKING]


## crate_sizes 是每个搜刮点的长宽高，crates 按同样的顺序排列。
func _init(map_seed: int, building_count: int, rock_count: int, crate_sizes: Array[Vector3]) -> void:
	_random.seed = map_seed
	_scatter(buildings, building_count, Vector3(8, 3, 8), Vector3(18, 9, 18))
	for size in crate_sizes:
		_scatter(crates, 1, size, size)
	_scatter(rocks, rock_count, Vector3(1, 0.6, 1), Vector3(3, 2, 3))


func _scatter(target: Array[Block], count: int, smallest: Vector3, largest: Vector3) -> void:
	for i in count:
		var size := Vector2(
			_random.randf_range(smallest.x, largest.x), _random.randf_range(smallest.z, largest.z))
		var height := _random.randf_range(smallest.y, largest.y)
		var limit := Vector2.ONE * (SIZE * 0.5 - _EDGE_MARGIN) - size
		for attempt in _ATTEMPTS:
			var corner := Vector2(
				_random.randf_range(-limit.x - size.x, limit.x),
				_random.randf_range(-limit.y - size.y, limit.y))
			var area := Rect2(corner, size)
			if _is_free(area):
				_occupied.append(area)
				target.append(Block.new(area, height))
				break


func _is_free(area: Rect2) -> bool:
	var padded := area.grow(WALK_GAP)
	return not _occupied.any(func(other: Rect2) -> bool: return padded.intersects(other))
