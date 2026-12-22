class_name GameFlow
extends RefCounted
## 游戏流程的唯一状态来源。只允许合法的切换，非法调用返回 false 且不改变状态。
## 这里不碰任何画面，方便单独测试。

enum State {
	EXPLORING, ## 在区域里步行，第三人称
	IN_CAR, ## 车停着，人在车内，第一人称
	CRUISING, ## 在公路上，道路滚动；可以自己开，也可以自动巡航
	DRIVING, ## 在区域里自己开车，第三人称
	BUILDING, ## 车停着，改造、布置或拼装，看不到人
	NIGHT, ## 守夜，人在车外打，车停着
}

## 没改装发动机时自动巡航的时长。
const CRUISE_SECONDS := 75.0
const RAMP_SECONDS := 2.0
## 两个区域之间有多少米。
const ROUTE := 1095.0
## 手动开车最快是自动巡航的几倍。
const MANUAL_BOOST := 1.6

var state := State.IN_CAR
var zone_index := 0
var destination := 0
## 这一趟开了多少米。
var travelled := 0.0
## 现在的车速，米每秒。
var speed := 0.0
## 自动巡航的车速，出发时定下。
var cruise_speed := 15.0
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


func try_start_driving() -> bool:
	if state != State.IN_CAR:
		return false
	state = State.DRIVING
	return true


## 停好车，人还在车里。
func try_park() -> bool:
	if state != State.DRIVING:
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
	travelled = 0.0
	speed = 0.0
	cruise_speed = ROUTE / (seconds - RAMP_SECONDS)
	state = State.CRUISING
	return true


## 往前开一步，返回走过的距离（米）。wanted 是想要的车速占巡航车速的几倍，
## 快到时会自己减速，所以不会冲过头。
func tick_cruise(delta: float, wanted := 1.0) -> float:
	if state != State.CRUISING or delta <= 0.0:
		return 0.0
	var pull := cruise_speed / RAMP_SECONDS
	var left := ROUTE - travelled
	var target := minf(cruise_speed * wanted, sqrt(2.0 * pull * left) + 0.5)
	# 刹车比加速快一倍。
	speed = move_toward(speed, target, pull * delta * (1.0 if target > speed else 2.0))
	var step := minf(speed * delta, left)
	travelled += step
	return step


## 撞到东西，车速只剩一部分。
func slow_down(ratio: float) -> void:
	speed *= ratio


## 调试用：直接跳到减速阶段。
func skip_to_arrival() -> void:
	if state == State.CRUISING:
		travelled = maxf(travelled, ROUTE - cruise_speed * RAMP_SECONDS * 0.5)


func has_arrived() -> bool:
	return state == State.CRUISING and travelled >= ROUTE - 0.05


func try_arrive() -> bool:
	if not has_arrived():
		return false
	zone_index = destination
	state = State.IN_CAR
	return true


## 按巡航车速还要开多少秒。
func cruise_remaining() -> float:
	return (ROUTE - travelled) / cruise_speed if state == State.CRUISING else 0.0


## 当前车速占巡航车速的比例。
func speed_ratio() -> float:
	return speed / cruise_speed if state == State.CRUISING else 0.0
