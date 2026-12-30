class_name Hero
extends RefCounted
## 人物的成长：打丧尸掉晶体，晶体用来升属性。不碰画面，想调成长快慢只改这个文件。

## 晶体从低到高四种，低的攒够了能合成高的。
const CRYSTALS: Dictionary[String, Dictionary] = {
	"white": {"name": "白晶", "color": Color(0.86, 0.92, 0.96)},
	"blue": {"name": "蓝晶", "color": Color(0.30, 0.66, 1.00)},
	"purple": {"name": "紫晶", "color": Color(0.72, 0.36, 1.00)},
	"gold": {"name": "金晶", "color": Color(1.00, 0.74, 0.20)},
}
const TIERS: Array[String] = ["white", "blue", "purple", "gold"]
## 几颗低级的合成一颗高级的。
const MERGE := 4

## 每种属性，step 是每级加多少。
const STATS: Dictionary[String, Dictionary] = {
	"body": {"name": "体质", "note": "生命上限 +%d", "step": 12.0},
	"power": {"name": "力量", "note": "近战伤害 +%d%%，拆东西也更快", "step": 0.05},
	"aim": {"name": "枪法", "note": "枪的伤害 +%d%%", "step": 0.08},
	"speed": {"name": "敏捷", "note": "跑得快、出手快 +%d%%", "step": 0.03},
	"will": {"name": "抵抗", "note": "被咬后的感染 -%d%%", "step": 0.07},
	"luck": {"name": "运气", "note": "晶体更多、强化时更容易升品质 +%d%%", "step": 0.06},
}
const MAX_LEVEL := 10

## 人物等级：做什么得多少经验，和每一级一共要攒多少。等级只教会武器和防具，不加属性，见 Gear。
const XP: Dictionary[String, int] = {"salvage": 2, "kill": 4, "place": 5, "step": 10}
const LEVELS: Array[int] = [0, 150, 350, 650, 1050, 1550, 2150, 2900, 3800, 4900, 6200, 7700]
## 1.9.0 及以前每级要多少，只用来认旧存档：升过的级不掉。
const OLD_LEVELS: Array[int] = [0, 100, 180, 290, 430, 560, 740, 940, 1200, 1550, 1950, 2400]
## 每升一级要哪种晶体、要几颗。
const _COSTS: Array[Array] = [
	["white", 3], ["white", 6], ["white", 10], ["blue", 3], ["blue", 6],
	["blue", 10], ["purple", 3], ["purple", 6], ["gold", 2], ["gold", 4]]

var levels: Dictionary[String, int] = {}
var crystals: Dictionary[String, int] = {}


func _init() -> void:
	for id in STATS:
		levels[id] = 0
	for tier in TIERS:
		crystals[tier] = 0


## 现在一共加了多少，例如体质三级是 36。
func bonus(stat: String) -> float:
	return STATS[stat]["step"] * levels[stat]


static func level_at(xp: int) -> int:
	return LEVELS.filter(func(needed: int) -> bool: return xp >= needed).size()


## 升下一级要什么：[晶体, 几颗]，满级返回空数组。
func cost(stat: String) -> Array:
	return _COSTS[levels[stat]] if levels[stat] < MAX_LEVEL else []


func upgrade_problem(stat: String) -> String:
	var price := cost(stat)
	if price.is_empty():
		return "已满级"
	var short: int = price[1] - crystals[price[0]]
	return "" if short <= 0 else "还缺%s %d 颗" % [CRYSTALS[price[0]]["name"], short]


func upgrade(stat: String) -> bool:
	if upgrade_problem(stat) != "":
		return false
	var price := cost(stat)
	crystals[price[0]] -= price[1]
	levels[stat] += 1
	return true


## 有没有哪一项现在就能升，给按钮上的红点用。
func can_upgrade_any() -> bool:
	return STATS.keys().any(func(stat: String) -> bool: return upgrade_problem(stat) == "")


func merge_problem(tier: String) -> String:
	if tier == TIERS[-1]:
		return "已经是最好的晶体"
	return "" if crystals[tier] >= MERGE else "攒够 %d 颗能合成一颗%s" % [MERGE, CRYSTALS[TIERS[TIERS.find(tier) + 1]]["name"]]


func merge(tier: String) -> bool:
	if merge_problem(tier) != "":
		return false
	crystals[tier] -= MERGE
	crystals[TIERS[TIERS.find(tier) + 1]] += 1
	return true


## 属性说明。level 默认是现在的等级。
func describe(stat: String, level := -1) -> String:
	var value: float = STATS[stat]["step"] * (levels[stat] if level < 0 else level)
	return STATS[stat]["note"] % roundi(value if stat == "body" else value * 100.0)


func to_dict() -> Dictionary:
	return {"levels": levels, "crystals": crystals}


func load_dict(data: Variant) -> void:
	if not data is Dictionary:
		return
	for pair: Array in [["levels", levels, MAX_LEVEL], ["crystals", crystals, 9999]]:
		var saved: Variant = data.get(pair[0])
		if saved is Dictionary:
			for id: String in pair[1]:
				pair[1][id] = clampi(int(saved.get(id, 0)), 0, pair[2])
