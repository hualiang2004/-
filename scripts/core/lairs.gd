class_name Lairs
extends RefCounted
## 丧尸巢穴的规则和数值。不碰画面，改难度只改这个文件。场上怎么演见 Lair，地方在 Nests。
## 打掉以前从不弹提示，也不标在地图上。

## 睡在洗车房里的三种，血、速度和伤害照现成的丧尸，只换名字。外形见 ActorModel。最后一个是巢穴自己。
static var KINDS: Dictionary[String, Dictionary] = {
	"washer": _like("walker", "洗车工"),
	"scrubber": _like("worker", "滚刷人"),
	"wiper": _like("runner", "擦车工"),
	"nest": {"name": "巢穴", "look": "walker", "health": 1200.0, "speed": 0.0, "damage": 0.0, "bite": 0.0, "scale": 1.0, "push": 0.0},
}

const ALL: Dictionary[String, Dictionary] = {
	"wash": {"name": "洗车房", "supplies": {"fuel": 20}},
}
const CRYSTALS := {"blue": 3}
const XP := 40

# ---- 睡着的 ----

## 手电照着脸几秒会醒，多远以内算照着。
const LIGHT_SECONDS := 1.0
const LIGHT_REACH := 9.0
## 走多快算跑，跑动多近会吵醒。
const LOUD_PACE := 3.4
const EARS := 4.0
## 传得这么远的响声，不管在哪一间全吵醒。
const LOUD := 16.0
## 醒了以后几秒站稳。
const RISE := 0.7

# ---- 巢穴 ----

## 头一回吐隔几秒，以后隔几秒，一次几只，同时最多几只在外头。
const SPIT_FIRST := 2.0
const SPIT_EVERY := 8.0
const SPIT := 2
const SPIT_LIMIT := 10
const SPIT_KINDS: Array[String] = ["washer", "wiper", "washer", "scrubber"]
## 打在巢穴上的响声传多远。
const THUD := 9.0
## 人离开这么远就慢慢回血，几秒回满。
const AWAY := 60.0
const HEAL_SECONDS := 120.0

# ---- 倒油点火 ----

const OIL := 10
const POUR_SECONDS := 2.5
const BURN_SECONDS := 20.0
const BURN_SHARE := 0.6
## 火光和响声传多远。
const FIRE_NOISE := 60.0
## 火边多近会烫着，人每秒掉多少血，丧尸身上还要烧几秒。
const FIRE_REACH := 1.1
const FIRE_HURTS := 10.0
const FIRE_STICKS := 3.0


static func _like(kind: String, title: String) -> Dictionary:
	var info := Foes.ALL[kind].duplicate()
	info["name"] = title
	return info


static func is_quiet(state: GameState, id: String) -> bool:
	return state.flags.has(id + "_quiet")


## 现在能不能倒油，不能是为什么。
static func oil_problem(state: GameState) -> String:
	return "" if state.fuel >= OIL else "燃油不够 %d 份" % OIL


static func pour(state: GameState, id: String) -> void:
	state.fuel -= OIL
	state.flags[id + "_oil"] = true


static func has_oil(state: GameState, id: String) -> bool:
	return state.flags.has(id + "_oil")


## 打掉了，返回拿到什么。
static func clear(state: GameState, id: String) -> String:
	state.flags[id + "_quiet"] = true
	state.flags.erase(id + "_oil")
	state.extra_xp += XP
	for tier: String in CRYSTALS:
		for i: int in CRYSTALS[tier]:
			state.gain_crystal(tier)
	state.gain_supplies(ALL[id]["supplies"])
	return GameState.describe_supplies(ALL[id]["supplies"])


## 天亮一回。打掉以后第二个天亮开始长草。
static func dawn(state: GameState) -> void:
	for id in ALL:
		if not is_quiet(state, id) or state.flags.has(id + "_green"):
			continue
		if state.flags.erase(id + "_dawn"):
			state.flags[id + "_green"] = true
		else:
			state.flags[id + "_dawn"] = true
