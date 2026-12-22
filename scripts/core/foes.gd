class_name Foes
extends RefCounted
## 丧尸种类。改难度只改这个文件。
##
## bite 每次咬到增加的感染    push 被打退的程度    scale 体型

const ALL: Dictionary[String, Dictionary] = {
	"walker": {"name": "游荡者", "health": 45.0, "speed": 1.9, "damage": 7.0, "bite": 14.0, "push": 1.0, "scale": 1.0},
	"worker": {"name": "安全帽", "health": 75.0, "speed": 1.9, "damage": 9.0, "bite": 12.0, "push": 0.7, "scale": 1.03},
	"runner": {"name": "跑者", "health": 32.0, "speed": 3.7, "damage": 6.0, "bite": 14.0, "push": 1.2, "scale": 0.92},
	"fat": {"name": "胖子", "health": 170.0, "speed": 1.3, "damage": 16.0, "bite": 20.0, "push": 0.25, "scale": 1.35},
	"brute": {"name": "巨尸", "health": 620.0, "speed": 1.6, "damage": 26.0, "bite": 25.0, "push": 0.05, "scale": 1.9},
}


## 每守过一夜，后来的丧尸都更耐打一点。
static func toughness(nights: int) -> float:
	return 1.0 + 0.1 * mini(nights, 8)


## 守夜时第几波来哪些丧尸。同一夜每次重打都一样。
static func wave(night: int, wave_index: int, count: int, boss: bool) -> Array[String]:
	var random := RandomNumberGenerator.new()
	random.seed = hash([night, wave_index])
	var result: Array[String] = []
	for i in count:
		var roll := random.randf()
		if night >= 1 and roll < 0.12:
			result.append("fat")
		elif night >= 1 and roll < 0.35:
			result.append("runner")
		elif roll < 0.55:
			result.append("worker")
		else:
			result.append("walker")
	if boss:
		result.append("brute")
	return result
