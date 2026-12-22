class_name Roadside
extends RefCounted
## 公路上的东西：路边和车道上的废品、报废车、丧尸。经过就没有了。
## 中间的车道永远畅通，所以自动巡航不会撞到东西；想多捡就得自己开过去。

enum Kind {
	SIDE, ## 路边的废品，自动巡航时也能顺手捡
	LOOT, ## 车道上的废品，自己开车撞上去就捡到
	WRECK, ## 报废车，撞上会伤车
	FOE, ## 丧尸，撞飞
}


class Thing:
	var kind: Kind
	var prop := "" ## 见 Props；丧尸则是 Foes 的编号
	var at := 0.0 ## 离起点多少米
	var x := 0.0
	var taken := false


const REACH_AHEAD := 60.0
const REACH_BEHIND := 3.0
const SIDE_X := 5.3
## 车能往两边开多远。
const HALF_ROAD := 5.0

const _LOOT := 18
const _WRECKS := 9
const _FOES := 16

var things: Array[Thing] = []
var travelled := 0.0


func _init(side_count: int, trip_seed := 0) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = trip_seed
	for i in side_count:
		_add(Kind.SIDE, Props.ROADSIDE[random.randi_range(0, Props.ROADSIDE.size() - 1)],
			GameFlow.ROUTE * (i + 1) / (side_count + 1), SIDE_X if i % 2 == 0 else -SIDE_X)
	# 其余的分成一格一格，互相不重叠。
	var kinds: Array[Kind] = []
	for pair: Array in [[Kind.LOOT, _LOOT], [Kind.WRECK, _WRECKS], [Kind.FOE, _FOES]]:
		for i: int in pair[1]:
			kinds.append(pair[0])
	for i in range(kinds.size() - 1, 0, -1):
		var other := random.randi_range(0, i)
		var kept := kinds[i]
		kinds[i] = kinds[other]
		kinds[other] = kept
	var step := (GameFlow.ROUTE - 130.0) / kinds.size()
	for i in kinds.size():
		var side := -1.0 if random.randf() < 0.5 else 1.0
		var prop: String = {
			Kind.LOOT: Props.ROADSIDE[random.randi_range(0, Props.ROADSIDE.size() - 1)],
			Kind.WRECK: "sedan" if random.randf() < 0.6 else "pickup",
			Kind.FOE: ["walker", "walker", "worker", "runner"][random.randi_range(0, 3)],
		}[kinds[i]]
		_add(kinds[i], prop, 80.0 + (i + random.randf_range(0.2, 0.8)) * step, side * random.randf_range(2.9, 3.9))


## 相对车的 Z 坐标，负数在前方。
func offset(index: int) -> float:
	return travelled - things[index].at


## 自动巡航时现在够得着的那一处，没有返回 -1。
func reachable() -> int:
	for i in things.size():
		if things[i].kind == Kind.SIDE and not things[i].taken and offset(i) > -REACH_AHEAD and offset(i) < REACH_BEHIND:
			return i
	return -1


## 车身现在碰到了哪些。x 是车的横向位置，half 是半宽，front 和 back 是车头车尾的 Z。
func touching(x: float, half: float, front: float, back: float) -> Array[int]:
	var result: Array[int] = []
	for i in things.size():
		var room := 0.9 if things[i].kind == Kind.WRECK else 0.6
		if not things[i].taken and absf(things[i].x - x) < half + room and offset(i) > front - room and offset(i) < back:
			result.append(i)
	return result


func _add(kind: Kind, prop: String, at: float, x: float) -> void:
	var thing := Thing.new()
	thing.kind = kind
	thing.prop = prop
	thing.at = at
	thing.x = x
	things.append(thing)
