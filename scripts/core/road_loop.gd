class_name RoadLoop
extends RefCounted
## 道路块的循环位置。车在原点，朝 -Z；道路朝 +Z 移动。
## 位置每帧由总里程直接算出，不做累加，所以跑多久都不会出现裂缝。

const COUNT := 7
const CHUNK_LENGTH := 40.0
const KEEP_BEHIND := 1

var distance := 0.0


func advance(meters: float) -> void:
	distance += meters


## 槽位当前代表整条路上的第几块。同一块在可见期间编号不变。
func logical_index(slot: int) -> int:
	var first := floori(distance / CHUNK_LENGTH)
	return first + posmod(slot - first, COUNT)


## 槽位中心点的 Z 坐标，负数在车前方。
func center_z(slot: int) -> float:
	return distance - (logical_index(slot) - KEEP_BEHIND + 0.5) * CHUNK_LENGTH
