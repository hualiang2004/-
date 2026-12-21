class_name FrameStats
extends RefCounted
## 每 0.5 秒统计一次帧率和最慢一帧，并累计验收要看的数字。

const _WINDOW_SECONDS := 0.5

var fps := 0.0
var worst_ms := 0.0
var car_switches := 0
var cruise_seconds := 0.0

var _last_ticks := Time.get_ticks_usec()
var _time := 0.0
var _worst := 0.0
var _frames := 0


func tick() -> void:
	var now := Time.get_ticks_usec()
	var frame := (now - _last_ticks) / 1_000_000.0
	_last_ticks = now
	_time += frame
	_worst = maxf(_worst, frame)
	_frames += 1
	if _time < _WINDOW_SECONDS:
		return
	fps = _frames / _time
	worst_ms = _worst * 1000.0
	_time = 0.0
	_worst = 0.0
	_frames = 0


func summary() -> String:
	return "%d fps  最慢 %d 毫秒\n进出车 %d 次  巡航 %.1f 分钟" % [
		roundi(fps), roundi(worst_ms), car_switches, cruise_seconds / 60.0]
