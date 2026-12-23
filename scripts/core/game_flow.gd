class_name GameFlow
extends RefCounted
## 游戏流程的唯一状态来源。只允许合法的切换，非法调用返回 false 且不改变状态。
## 这里不碰任何画面，方便单独测试。

enum State {
	EXPLORING, ## 步行，第三人称
	IN_CAR, ## 车停着，人在车内，第一人称
	CRUISING, ## 车沿着马路自己开，人在车内走动
	DRIVING, ## 自己开车，第三人称
	GUNNING, ## 车停着，人守在一座炮台后面，自己瞄准开火
	BUILDING, ## 改造、布置或拼装，看不到人
}

const _ALLOWED: Dictionary[State, Array] = {
	State.EXPLORING: [State.IN_CAR, State.DRIVING, State.BUILDING],
	State.IN_CAR: [State.EXPLORING, State.DRIVING, State.CRUISING, State.GUNNING, State.BUILDING],
	State.CRUISING: [State.IN_CAR, State.DRIVING],
	State.DRIVING: [State.IN_CAR, State.EXPLORING, State.CRUISING],
	State.GUNNING: [State.IN_CAR],
	State.BUILDING: [State.IN_CAR, State.EXPLORING],
}

var state := State.EXPLORING

## 从哪儿进的改造界面，关掉以后回到哪儿。
var _built_from := State.IN_CAR


func try_go(next: State) -> bool:
	if not next in _ALLOWED[state]:
		return false
	if next == State.BUILDING:
		_built_from = state
	state = next
	return true


func try_finish_building() -> bool:
	return state == State.BUILDING and try_go(_built_from)


## 人在车外，能走动和打架。
func is_on_foot() -> bool:
	return state == State.EXPLORING


## 车正在走。
func is_moving() -> bool:
	return state in [State.CRUISING, State.DRIVING]
