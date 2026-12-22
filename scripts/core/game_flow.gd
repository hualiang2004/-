class_name GameFlow
extends RefCounted
## 游戏流程的唯一状态来源。只允许合法的切换，非法调用返回 false 且不改变状态。
## 这里不碰任何画面，方便单独测试。

enum State {
	EXPLORING, ## 在区域里步行，第三人称
	IN_CAR, ## 车停着，人在车内，第一人称
	CRUISING, ## 自动巡航，人在车内，道路滚动
	BUILDING, ## 车停着，改造、布置或拼装，看不到人
	NIGHT, ## 守夜，人在车外打，车停着
}

## 没改装发动机时的巡航时长。
const CRUISE_SECONDS := 75.0
const CRUISE_SPEED := 15.0
const RAMP_SECONDS := 2.0

var state := State.IN_CAR
var zone_index := 0
var destination := 0
var cruise_elapsed := 0.0
## 这一趟的时长，出发时定下。
var cruise_seconds := CRUISE_SECONDS
var zone_count: int


func _init(total_zones: int) -> void:
	zone_count = total_zones


func try_exit_car() -> bool:
	if state != State.IN_CAR:
		return false
	state = State.EXPLORING
	return true


func try_enter_car() -> bool:
	if state != State.EXPLORING:
		return false
	state = State.IN_CAR
	return true


func try_start_building() -> bool:
	if state != State.IN_CAR:
		return false
	state = State.BUILDING
	return true


func try_finish_building() -> bool:
	if state != State.BUILDING:
		return false
	state = State.IN_CAR
	return true


func try_start_night() -> bool:
	if state != State.IN_CAR:
		return false
	state = State.NIGHT
	return true


## 天亮，或者守夜失败退回去。
func end_night() -> void:
	if state == State.NIGHT:
		state = State.IN_CAR


## 人在车外，能走动和打架。
func is_on_foot() -> bool:
	return state == State.EXPLORING or state == State.NIGHT


func try_depart(target: int, seconds := CRUISE_SECONDS) -> bool:
	if state != State.IN_CAR:
		return false
	if target < 0 or target >= zone_count or target == zone_index:
		return false
	destination = target
	cruise_elapsed = 0.0
	cruise_seconds = seconds
	state = State.CRUISING
	return true


## 推进巡航时间，返回这一步车走过的距离（米）。
func tick_cruise(delta: float) -> float:
	if state != State.CRUISING or delta <= 0.0:
		return 0.0
	var before := cruise_elapsed
	cruise_elapsed = minf(cruise_seconds, cruise_elapsed + delta)
	return _speed_at((before + cruise_elapsed) * 0.5) * (cruise_elapsed - before)


## 调试用：直接跳到减速阶段。
func skip_to_arrival() -> void:
	if state == State.CRUISING:
		cruise_elapsed = maxf(cruise_elapsed, cruise_seconds - RAMP_SECONDS)


func has_arrived() -> bool:
	return state == State.CRUISING and cruise_elapsed >= cruise_seconds


func try_arrive() -> bool:
	if not has_arrived():
		return false
	zone_index = destination
	state = State.IN_CAR
	return true


func cruise_remaining() -> float:
	return cruise_seconds - cruise_elapsed if state == State.CRUISING else 0.0


## 当前车速占全速的比例。
func speed_ratio() -> float:
	return _speed_at(cruise_elapsed) / CRUISE_SPEED if state == State.CRUISING else 0.0


## 起步和停车各用 RAMP_SECONDS 秒线性变速。
func _speed_at(elapsed: float) -> float:
	if elapsed <= 0.0 or elapsed >= cruise_seconds:
		return 0.0
	return CRUISE_SPEED * minf(1.0, minf(elapsed, cruise_seconds - elapsed) / RAMP_SECONDS)
