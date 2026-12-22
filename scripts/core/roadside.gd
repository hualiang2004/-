class_name Roadside
extends RefCounted
## 巡航途中的路边物资：沿路均匀分布，经过时捡起来，错过就没有了。

const REACH_AHEAD := 60.0
const REACH_BEHIND := 3.0

## 每处物资离起点多少米。
var spots: Array[float] = []
var taken: Array[bool] = []
var travelled := 0.0


func _init(count: int, route_length: float) -> void:
	for i in count:
		spots.append(route_length * (i + 1) / (count + 1))
		taken.append(false)


## 相对车的 Z 坐标，负数在前方。
func offset(index: int) -> float:
	return travelled - spots[index]


## 现在够得着的那一处，没有返回 -1。
func reachable() -> int:
	for i in spots.size():
		if not taken[i] and offset(i) > -REACH_AHEAD and offset(i) < REACH_BEHIND:
			return i
	return -1
