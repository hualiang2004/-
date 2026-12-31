class_name Skills
extends RefCounted
## 主角的三个技能：急闪、震开、硬撑。到了等级自己学会，都不造成伤害。不碰画面。
## 数值全在 ALL 里。太强就加长 wait，不要加伤害。

## level 几级学会，wait 冷却几秒。
## 急闪：move 秒里冲出 reach 米，蹚水只有 wade 米。冷却短到 20 秒，会躲的人打首领就太容易赢，别再减。
## 震开：at 秒脚落地，之前站着不动，整个动作 act 秒；reach 米里的退开 push 米、晕 daze 秒，大块头只停 heavy 秒，响声传 noise 米。
## 硬撑：at 秒起效，管 seconds 秒；受伤乘 hurt，走路乘 pace，近战出手快 haste；感染涨 infection，到了 sick 不能用；过后 tired 秒走路乘 slow。
const ALL: Dictionary[String, Dictionary] = {
	"dash": {"name": "急闪", "level": 4, "wait": 25.0, "move": 0.4, "reach": 3.6, "wade": 2.0},
	"stomp": {"name": "震开", "level": 8, "wait": 40.0, "at": 0.3, "act": 0.8, "reach": 3.0, "push": 4.0, "daze": 1.5, "heavy": 0.5, "noise": 15.0},
	"brace": {"name": "硬撑", "level": 11, "wait": 300.0, "at": 0.35, "act": 0.9, "seconds": 8.0, "hurt": 0.5, "pace": 1.15, "haste": 0.2,
		"infection": 15.0, "sick": 80.0, "tired": 5.0, "slow": 0.85},
}
## 震开推不动、只会停一下的，和一点用都没有的。首领、菌母和菌囊自己不吃这一套。
const HEAVY: Array[String] = ["fat", "riot", "raider_blade", "raider_bow", "raider_shield"]
const STEADY: Array[String] = ["brute", "raider_boss", "raider_miner"]

## 试玩用的开关：不在里面的当作没学会。
static var enabled: Array[String] = ["dash", "stomp", "brace"]

## 硬撑还管几秒，过后还要慢几秒。
var bracing := 0.0
var tired := 0.0
## 冷却还剩几秒，好了的不在里面。
var _left: Dictionary[String, float] = {}


## 升到这一级学会哪些技能的名字。
static func learns(level: int) -> Array[String]:
	var result: Array[String] = []
	for id: String in ALL:
		if ALL[id]["level"] == level and id in enabled:
			result.append(ALL[id]["name"])
	return result


func knows(state: GameState, id: String) -> bool:
	return id in enabled and state.hero_level() >= int(ALL[id]["level"])


func left(id: String) -> float:
	return _left.get(id, 0.0)


## 现在用不了的原因，能用是空的。人站在哪、在干什么由 Main 再查。
func problem(state: GameState, id: String) -> String:
	if not knows(state, id):
		return "人物 %d 级学会%s" % [ALL[id]["level"], ALL[id]["name"]]
	if state.is_zombie:
		return "丧尸只会用爪子"
	if id == "dash" and state.has_cart():
		return "推着手推车闪不开"
	if id == "brace" and state.infection >= ALL["brace"]["sick"]:
		return "感染太重，再硬撑就要变丧尸了"
	if left(id) > 0.0:
		return "%s还要等 %d 秒" % [ALL[id]["name"], ceili(left(id))]
	return ""


## 按下去的那一刻开始算冷却。
func start(id: String) -> void:
	_left[id] = ALL[id]["wait"]


## 硬撑起效：感染马上涨。
func brace(state: GameState) -> void:
	bracing = ALL["brace"]["seconds"]
	tired = 0.0
	state.infection = maxf(state.infection, minf(state.infection_cap(), state.infection + ALL["brace"]["infection"]))


func tick(delta: float) -> void:
	for id: String in _left.keys():
		_left[id] -= delta
		if _left[id] <= 0.0:
			_left.erase(id)
	if bracing > 0.0:
		bracing -= delta
		if bracing <= 0.0:
			bracing = 0.0
			tired = ALL["brace"]["tired"]
	else:
		tired = maxf(0.0, tired - delta)


## 倒下或者变成丧尸，硬撑当场散掉，冷却照算。
func drop() -> void:
	bracing = 0.0
	tired = 0.0


## 睡过一夜，全部恢复。
func rest() -> void:
	drop()
	_left.clear()


## 走路快慢。
func pace() -> float:
	return float(ALL["brace"]["pace"]) if bracing > 0.0 else (float(ALL["brace"]["slow"]) if tired > 0.0 else 1.0)


## 近战出手快几成。
func haste() -> float:
	return ALL["brace"]["haste"] if bracing > 0.0 else 0.0


## 防具挡完以后，还受几成的伤。
func hurt_share() -> float:
	return ALL["brace"]["hurt"] if bracing > 0.0 else 1.0


func to_dict() -> Dictionary:
	return {"left": _left, "bracing": bracing, "tired": tired}


func load_dict(data: Variant) -> void:
	if not data is Dictionary:
		return
	var saved: Variant = data.get("left")
	if saved is Dictionary:
		for id: String in ALL:
			var wait := clampf(float(saved.get(id, 0.0)), 0.0, ALL[id]["wait"])
			if wait > 0.0:
				_left[id] = wait
	bracing = clampf(float(data.get("bracing", 0.0)), 0.0, ALL["brace"]["seconds"])
	tired = clampf(float(data.get("tired", 0.0)), 0.0, ALL["brace"]["tired"])
