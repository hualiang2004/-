class_name Comfort
extends RefCounted
## 玩家自己选的舒适设置，谁都能读。存在画质旁边，不跟着进度走。

const SLOWEST := 0.4
const FASTEST := 2.0
const LOOK_STEP := 0.1

## 挨打、砸中和开车颠簸时镜头震不震。
static var shaking := true

## 转视角快慢，1 是平常的速度。
static var look_speed := 1.0:
	set(value):
		look_speed = clampf(snappedf(value, LOOK_STEP), SLOWEST, FASTEST)

## 玩家自己摆的按键。
static var keys := TouchLayout.new()


## 存进设置文件的样子。
static func to_dict() -> Dictionary:
	return {"shake": shaking, "look": look_speed, "keys": keys.to_dict()}


static func load_dict(saved: Dictionary) -> void:
	shaking = saved.get("shake", true) != false
	var speed: Variant = saved.get("look")
	look_speed = speed if speed is float or speed is int else 1.0
	keys.load_dict(saved.get("keys"))
