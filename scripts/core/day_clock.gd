class_name DayClock
extends RefCounted
## 时间一直在走：早上六点天亮，晚上七点天黑。白天比夜里长。不碰画面。

const DAWN := 6.0
const DUSK := 19.0
## 现实里多少秒过完一个白天、一个夜晚。
const DAY_SECONDS := 420.0
const NIGHT_SECONDS := 200.0

## 0 到 24 点。
var hour := 8.0
var day := 1


func is_night() -> bool:
	return hour >= DUSK or hour < DAWN


## 这一夜过了几成，白天是 0。
func night_progress() -> float:
	return fposmod(hour - DUSK, 24.0) / (24.0 - DUSK + DAWN) if is_night() else 0.0


## 到天黑，或者到天亮还有多少秒。
func seconds_left() -> float:
	if is_night():
		return (1.0 - night_progress()) * NIGHT_SECONDS
	return (DUSK - hour) / (DUSK - DAWN) * DAY_SECONDS


## 往前走，返回这段时间里有没有天黑（dusk）或者天亮（dawn），没有是空的。一次不能走过半天。
func tick(delta: float) -> String:
	var before := is_night()
	hour += delta * ((24.0 - DUSK + DAWN) / NIGHT_SECONDS if before else (DUSK - DAWN) / DAY_SECONDS)
	if hour >= 24.0:
		hour -= 24.0
		day += 1
	if is_night() == before:
		return ""
	return "dawn" if before else "dusk"


## 直接跳到天亮。
func skip_to_dawn() -> void:
	if hour >= DUSK:
		day += 1
	hour = DAWN


func text() -> String:
	return "第 %d 天  %02d:%02d" % [day, int(hour), int(fposmod(hour, 1.0) * 6.0) * 10]
